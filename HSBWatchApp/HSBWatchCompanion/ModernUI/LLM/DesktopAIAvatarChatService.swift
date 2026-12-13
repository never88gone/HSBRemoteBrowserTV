//
//  DesktopAIAvatarChatService.swift
//  HSBWatchCompanion
//
//  驱动“糖葫芦 AI 数字人物实时对话”的核心引擎：
//  1. 自动读取 Mac/Windows 桌面端安全同步过来的大模型 API Key/模型/人设（亦可兼容本地 AI 模型中心自定义/内置模型）；
//  2. 原生 URLSession SSE 真流式多轮对话（实时增量输出并按句读流式送入语音合成）；
//  3. 原生 SFSpeechRecognizer + AVAudioEngine 实时语音采集转写与声压波形采样；
//  4. AVSpeechSynthesizer 语音播报及口型同步信号 (mouthOpenness 0~1)，支持连续通话打断与重启监听。
//

import AVFoundation
import Combine
import Foundation
import Speech
import SwiftUI

public enum AvatarChatPhase: Equatable {
    case idle
    case listening
    case thinking
    case speaking
}

public struct AvatarChatMessage: Identifiable, Equatable {
    public let id: UUID
    public let isUser: Bool
    public var text: String
    public let timestamp: Date

    public init(id: UUID = UUID(), isUser: Bool, text: String, timestamp: Date = Date()) {
        self.id = id
        self.isUser = isUser
        self.text = text
        self.timestamp = timestamp
    }
}

@MainActor
public final class DesktopAIAvatarChatService: NSObject, ObservableObject {
    @Published public var phase: AvatarChatPhase = .idle
    @Published public var messages: [AvatarChatMessage] = []
    @Published public var partialTranscript: String = ""
    @Published public var inputDraft: String = ""
    @Published public var mouthOpenness: CGFloat = 0.0
    @Published public var micLevel: CGFloat = 0.0
    @Published public var autoSpeakReply: Bool = true
    @Published public var continuousVoiceMode: Bool = false
    @Published public var errorBanner: String?
    @Published public var activeModelLabel: String = ""
    @Published public var avatarDisplayName: String = "小葫芦"
    @Published public var syncedSourceHost: String = ""
    @Published public var isUsingSyncedDesktopApi: Bool = false

    private let synthesizer = AVSpeechSynthesizer()
    private var speechRecognizer: SFSpeechRecognizer? = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var audioEngine: AVAudioEngine?

    private var streamTask: Task<Void, Never>?
    private var mouthDriverTimer: Timer?
    private var pendingSpeakCursor: String.Index?
    private var currentAssistantMessageId: UUID?
    private var silenceCommitWorkItem: DispatchWorkItem?
    private var cancellables = Set<AnyCancellable>()

    public override init() {
        super.init()
        synthesizer.delegate = self
        refreshLlmMetadata()

        NotificationCenter.default.publisher(for: Notification.Name("HSBDesktopLLMConfigSyncedNotification"))
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshLlmMetadata()
            }
            .store(in: &cancellables)
    }

    public func refreshLlmMetadata() {
        let synced = DualModeRemoteCoordinator.shared.desktopClient.syncedLlmConfig
            ?? DesktopCredentialStore.shared.loadSyncedLlmConfig()
        let useCustom = HSBLocalLLMManager.useCustomAPI()
        let customModel = HSBLocalLLMManager.customAPIModel() ?? ""
        let customEndpoint = HSBLocalLLMManager.customAPIEndpoint() ?? ""

        if let s = synced, s.isReadyForChat {
            avatarDisplayName = s.avatarName
            syncedSourceHost = s.syncedFromHostName
            activeModelLabel = s.model
            isUsingSyncedDesktopApi = true
        } else if useCustom, !customEndpoint.isEmpty, !customModel.isEmpty {
            avatarDisplayName = synced?.avatarName ?? "小葫芦"
            syncedSourceHost = ""
            activeModelLabel = customModel
            isUsingSyncedDesktopApi = true
        } else {
            avatarDisplayName = "小葫芦"
            syncedSourceHost = ""
            activeModelLabel = HSBLocalLLMManager.shared().currentEngineDisplayName
            isUsingSyncedDesktopApi = false
        }

        if messages.isEmpty {
            let intro = isUsingSyncedDesktopApi
                ? "你好！我已经连上 \(activeModelLabel) 大脑啦，点击底部麦克风或打字，随时和我实时聊天～"
                : "你好呀！我是\(avatarDisplayName)。在 macOS 桌面端配置好大模型 API Key 后会自动同步给我，现在也可以直接和我对话！"
            messages.append(AvatarChatMessage(isUser: false, text: intro))
        }
    }

    public func clearConversation() {
        stopAllAudioAndInference()
        messages.removeAll()
        refreshLlmMetadata()
    }

    public func stopAllAudioAndInference() {
        streamTask?.cancel()
        streamTask = nil
        stopVoiceRecognition(commitIfNotEmpty: false)
        synthesizer.stopSpeaking(at: .immediate)
        stopMouthDriver()
        phase = .idle
    }

    // MARK: - 发送文字对话 (真实流式 SSE)

    public func sendUserText(_ rawText: String) {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        errorBanner = nil
        inputDraft = ""
        partialTranscript = ""
        streamTask?.cancel()
        synthesizer.stopSpeaking(at: .immediate)
        stopMouthDriver()

        messages.append(AvatarChatMessage(isUser: true, text: text))
        let replyId = UUID()
        currentAssistantMessageId = replyId
        messages.append(AvatarChatMessage(id: replyId, isUser: false, text: ""))
        pendingSpeakCursor = nil
        phase = .thinking

        let historySnapshot = messages.dropLast()
        let synced = DualModeRemoteCoordinator.shared.desktopClient.syncedLlmConfig
            ?? DesktopCredentialStore.shared.loadSyncedLlmConfig()

        // 决定调用凭证（桌面同步配置优先，其次本地自定义 API，最后降级到本地端侧大模型）
        let endpoint: String
        let apiKey: String
        let model: String
        let baseSystemPrompt: String
        let canCallOpenAI: Bool

        if let s = synced, s.isReadyForChat {
            endpoint = s.endpoint
            apiKey = s.apiKey
            model = s.model
            baseSystemPrompt = s.systemPrompt
            canCallOpenAI = true
        } else if HSBLocalLLMManager.useCustomAPI(),
                  !(HSBLocalLLMManager.customAPIEndpoint() ?? "").isEmpty,
                  !(HSBLocalLLMManager.customAPIModel() ?? "").isEmpty {
            endpoint = HSBLocalLLMManager.customAPIEndpoint() ?? ""
            apiKey = HSBLocalLLMManager.customAPIKey() ?? ""
            model = HSBLocalLLMManager.customAPIModel() ?? ""
            baseSystemPrompt = "你是糖葫芦智能助手“\(avatarDisplayName)”，性格开朗友好、回答简洁自然，适合实时语音播报。"
            canCallOpenAI = true
        } else {
            endpoint = ""
            apiKey = ""
            model = ""
            baseSystemPrompt = "你是糖葫芦智能助手“\(avatarDisplayName)”，请用简洁自然、口语化的中文回复用户。"
            canCallOpenAI = false
        }

        // 若正连接着电脑桌面，注入轻量的实时环境上下文让回复更贴心
        var fullSystemPrompt = baseSystemPrompt
        let desk = DualModeRemoteCoordinator.shared.desktopClient
        if desk.isConnected {
            let memPct = Int((desk.telemetry.memoryRatio * 100).rounded())
            fullSystemPrompt += "\n[当前已连接电脑环境: \(desk.currentDeviceName ?? "电脑") (\(desk.currentOSName)), CPU \(Int(desk.telemetry.cpuUsage.rounded()))%, 内存占用 \(memPct)%, 当前前台窗口 \(desk.telemetry.activeApp)]"
        }

        guard canCallOpenAI else {
            runFallbackLocalEngine(userText: text, systemPrompt: fullSystemPrompt, replyId: replyId)
            return
        }

        streamTask = Task { [weak self] in
            guard let self = self else { return }
            await self.executeOpenAISSEStream(
                endpoint: endpoint,
                apiKey: apiKey,
                model: model,
                systemPrompt: fullSystemPrompt,
                history: Array(historySnapshot),
                replyId: replyId
            )
            self.streamTask = nil
            if !self.synthesizer.isSpeaking && (self.phase == .thinking || self.phase == .speaking) {
                self.onAllSpeechCompleted()
            }
        }
    }

    private func executeOpenAISSEStream(
        endpoint: String,
        apiKey: String,
        model: String,
        systemPrompt: String,
        history: [AvatarChatMessage],
        replyId: UUID
    ) async {
        var urlStr = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        if !urlStr.hasSuffix("/chat/completions") {
            urlStr = urlStr.hasSuffix("/") ? "\(urlStr)chat/completions" : "\(urlStr)/chat/completions"
        }
        guard let url = URL(string: urlStr) else {
            applyStreamFailure(replyId: replyId, error: "大模型 API Endpoint 格式无效：\(endpoint)")
            return
        }

        var chatMessages: [[String: String]] = [
            ["role": "system", "content": systemPrompt]
        ]
        // 携带最近 10 条历史对话保持多轮上下文连贯
        for msg in history.suffix(10) {
            chatMessages.append([
                "role": msg.isUser ? "user" : "assistant",
                "content": msg.text
            ])
        }

        let bodyObj: [String: Any] = [
            "model": model,
            "messages": chatMessages,
            "temperature": 0.7,
            "stream": true
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 45
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        if !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try? JSONSerialization.data(withJSONObject: bodyObj, options: [])

        do {
            let (bytes, response) = try await URLSession.shared.bytes(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                var errBody = ""
                for try await line in bytes.lines {
                    errBody += line
                    if errBody.count > 260 { break }
                }
                applyStreamFailure(replyId: replyId, error: "API 错误 (HTTP \(http.statusCode))：\(errBody)")
                return
            }

            var accumulated = ""
            var nonSseBuffer = ""
            for try await rawLine in bytes.lines {
                try Task.checkCancellation()
                let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
                if line.isEmpty { continue }

                if line.hasPrefix("data:") {
                    let payload = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                    if payload == "[DONE]" { break }
                    guard let jsonData = payload.data(using: .utf8),
                          let obj = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
                          let choices = obj["choices"] as? [[String: Any]],
                          let first = choices.first else {
                        continue
                    }
                    if let delta = first["delta"] as? [String: Any],
                       let piece = delta["content"] as? String, !piece.isEmpty {
                        accumulated += piece
                        updateAssistantStreamText(replyId: replyId, text: accumulated, finished: false)
                    } else if let msg = first["message"] as? [String: Any],
                              let piece = msg["content"] as? String, !piece.isEmpty {
                        accumulated += piece
                        updateAssistantStreamText(replyId: replyId, text: accumulated, finished: false)
                    }
                } else {
                    nonSseBuffer += line
                }
            }

            // 兼容某些不返回 SSE 而返回完整 JSON 的网关
            if accumulated.isEmpty, !nonSseBuffer.isEmpty,
               let jsonData = nonSseBuffer.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
               let choices = obj["choices"] as? [[String: Any]],
               let msg = choices.first?["message"] as? [String: Any],
               let content = msg["content"] as? String {
                accumulated = content
            }

            if accumulated.isEmpty {
                applyStreamFailure(replyId: replyId, error: "大模型未返回有效文本内容，请检查模型名与 API Key")
            } else {
                updateAssistantStreamText(replyId: replyId, text: accumulated, finished: true)
            }
        } catch is CancellationError {
            return
        } catch {
            applyStreamFailure(replyId: replyId, error: "请求大模型失败：\(error.localizedDescription)")
        }
    }

    private func runFallbackLocalEngine(userText: String, systemPrompt: String, replyId: UUID) {
        HSBLocalLLMManager.shared().processMessage(userText, systemPrompt: systemPrompt, type: 3) { [weak self] resp, finished in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                self.updateAssistantStreamText(replyId: replyId, text: resp, finished: finished)
            }
        }
    }

    private func updateAssistantStreamText(replyId: UUID, text: String, finished: Bool) {
        guard let idx = messages.firstIndex(where: { $0.id == replyId }) else { return }
        messages[idx].text = text

        if autoSpeakReply {
            flushPendingSpeech(from: text, forceFlushRemaining: finished)
        } else if finished {
            phase = .idle
        }
    }

    private func applyStreamFailure(replyId: UUID, error: String) {
        errorBanner = error
        if let idx = messages.firstIndex(where: { $0.id == replyId }), messages[idx].text.isEmpty {
            messages[idx].text = "抱歉，请求遇到了一点问题：\(error)"
        }
        phase = .idle
    }

    // MARK: - 流式断句语音合成 (AVSpeechSynthesizer) & 口型驱动

    private func flushPendingSpeech(from fullText: String, forceFlushRemaining: Bool) {
        let start = pendingSpeakCursor ?? fullText.startIndex
        guard start <= fullText.endIndex else { return }
        let remaining = String(fullText[start...])
        guard !remaining.isEmpty else {
            if forceFlushRemaining && !synthesizer.isSpeaking {
                onAllSpeechCompleted()
            }
            return
        }

        let delimiters: Set<Character> = ["。", "！", "？", "；", "\n", ".", "!", "?", ";"]
        var scanIdx = remaining.startIndex
        var consumedOffset = 0
        var lastBoundaryOffset = -1
        for (offset, ch) in remaining.enumerated() {
            if delimiters.contains(ch) {
                lastBoundaryOffset = offset
            }
            scanIdx = remaining.index(after: scanIdx)
        }

        if forceFlushRemaining {
            let chunk = remaining.trimmingCharacters(in: .whitespacesAndNewlines)
            pendingSpeakCursor = fullText.endIndex
            if !chunk.isEmpty {
                enqueueUtterance(chunk)
            } else if !synthesizer.isSpeaking {
                onAllSpeechCompleted()
            }
            return
        }

        if lastBoundaryOffset >= 0 {
            consumedOffset = lastBoundaryOffset + 1
            let cutIndex = remaining.index(remaining.startIndex, offsetBy: consumedOffset)
            let chunk = String(remaining[..<cutIndex]).trimmingCharacters(in: .whitespacesAndNewlines)
            pendingSpeakCursor = fullText.index(start, offsetBy: consumedOffset)
            if !chunk.isEmpty {
                enqueueUtterance(chunk)
            }
        }
    }

    private func enqueueUtterance(_ text: String) {
        configurePlaybackAudioSession()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: containsChinese(text) ? "zh-CN" : "en-US")
        utterance.rate = 0.52
        utterance.pitchMultiplier = 1.08
        phase = .speaking
        startMouthDriver()
        synthesizer.speak(utterance)
    }

    public func replayMessage(_ text: String) {
        synthesizer.stopSpeaking(at: .immediate)
        enqueueUtterance(text)
    }

    private func containsChinese(_ s: String) -> Bool {
        return s.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) }
    }

    private func configurePlaybackAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker, .allowBluetooth])
        try? session.setActive(true, options: [])
    }

    private func startMouthDriver() {
        guard mouthDriverTimer == nil else { return }
        mouthDriverTimer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                if self.phase == .speaking {
                    self.mouthOpenness = max(0.08, self.mouthOpenness * 0.72)
                } else {
                    self.mouthOpenness = 0.0
                }
            }
        }
    }

    private func stopMouthDriver() {
        mouthDriverTimer?.invalidate()
        mouthDriverTimer = nil
        mouthOpenness = 0.0
    }

    private func onAllSpeechCompleted() {
        stopMouthDriver()
        if phase == .speaking || phase == .thinking {
            phase = .idle
        }
        if continuousVoiceMode && !synthesizer.isSpeaking {
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 300_000_000)
                if self?.continuousVoiceMode == true && self?.phase == .idle {
                    self?.startVoiceRecognition()
                }
            }
        }
    }

    // MARK: - 实时语音识别 (SFSpeechRecognizer + AVAudioEngine)

    public func toggleVoiceRecognition() {
        if phase == .listening {
            stopVoiceRecognition(commitIfNotEmpty: true)
        } else {
            startVoiceRecognition()
        }
    }

    public func startVoiceRecognition() {
        errorBanner = nil
        synthesizer.stopSpeaking(at: .immediate)
        stopMouthDriver()

        SFSpeechRecognizer.requestAuthorization { [weak self] authStatus in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                guard authStatus == .authorized else {
                    self.errorBanner = "请在系统设置中授予语音识别权限，也可使用文字输入实时对话"
                    self.phase = .idle
                    return
                }
                if #available(iOS 17.0, *) {
                    AVAudioApplication.requestRecordPermission { [weak self] micGranted in
                        Task { @MainActor [weak self] in
                            guard let self = self else { return }
                            guard micGranted else {
                                self.errorBanner = "请在系统设置中授予麦克风权限"
                                self.phase = .idle
                                return
                            }
                            self.beginAudioEngineCapture()
                        }
                    }
                } else {
                    AVAudioSession.sharedInstance().requestRecordPermission { [weak self] micGranted in
                        Task { @MainActor [weak self] in
                            guard let self = self else { return }
                            guard micGranted else {
                                self.errorBanner = "请在系统设置中授予麦克风权限"
                                self.phase = .idle
                                return
                            }
                            self.beginAudioEngineCapture()
                        }
                    }
                }
            }
        }
    }

    private func beginAudioEngineCapture() {
        stopVoiceRecognition(commitIfNotEmpty: false)

        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            errorBanner = "系统语音识别服务暂不可用（模拟器或离线环境可直接使用文字输入）"
            phase = .idle
            return
        }

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            errorBanner = "音频会话启动失败：\(error.localizedDescription)"
            phase = .idle
            return
        }

        let engine = AVAudioEngine()
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        self.audioEngine = engine
        self.recognitionRequest = req
        self.partialTranscript = ""
        self.phase = .listening

        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            req.append(buffer)
            if let ch = buffer.floatChannelData?[0] {
                let n = Int(buffer.frameLength)
                var sum: Float = 0
                for i in 0..<n { sum += ch[i] * ch[i] }
                let rms = n > 0 ? sqrt(sum / Float(n)) : 0
                let normalized = CGFloat(min(1.0, max(0.0, rms * 14.0)))
                Task { @MainActor [weak self] in
                    self?.micLevel = normalized
                }
            }
        }

        engine.prepare()
        do {
            try engine.start()
        } catch {
            stopVoiceRecognition(commitIfNotEmpty: false)
            errorBanner = "无法启动麦克风采集：\(error.localizedDescription)"
            return
        }

        recognitionTask = recognizer.recognitionTask(with: req) { [weak self] result, error in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                if let res = result {
                    self.partialTranscript = res.bestTranscription.formattedString
                    self.scheduleAutoCommitAfterSilence()
                    if res.isFinal {
                        self.stopVoiceRecognition(commitIfNotEmpty: true)
                    }
                }
                if error != nil && self.phase == .listening {
                    self.stopVoiceRecognition(commitIfNotEmpty: !self.partialTranscript.isEmpty)
                }
            }
        }
    }

    private func scheduleAutoCommitAfterSilence() {
        silenceCommitWorkItem?.cancel()
        guard continuousVoiceMode else { return }
        let item = DispatchWorkItem { [weak self] in
            guard let self = self, self.phase == .listening else { return }
            self.stopVoiceRecognition(commitIfNotEmpty: true)
        }
        silenceCommitWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4, execute: item)
    }

    public func stopVoiceRecognition(commitIfNotEmpty: Bool) {
        silenceCommitWorkItem?.cancel()
        silenceCommitWorkItem = nil

        audioEngine?.stop()
        audioEngine?.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()

        audioEngine = nil
        recognitionRequest = nil
        recognitionTask = nil
        micLevel = 0.0

        let spoken = partialTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        partialTranscript = ""

        if commitIfNotEmpty && !spoken.isEmpty {
            sendUserText(spoken)
        } else if phase == .listening {
            phase = .idle
        }
    }
}

extension DesktopAIAvatarChatService: AVSpeechSynthesizerDelegate {
    nonisolated public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString characterRange: NSRange, utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            self.phase = .speaking
            self.mouthOpenness = CGFloat.random(in: 0.45...0.95)
        }
    }

    nonisolated public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            if !synthesizer.isSpeaking && self.streamTask == nil {
                self.onAllSpeechCompleted()
            } else if !synthesizer.isSpeaking {
                // 等待可能还在生成结尾的 SSE 流收尾
                self.mouthOpenness = 0.0
            }
        }
    }
}
