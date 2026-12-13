//
//  DesktopAIAvatarChatService.swift
//  HSBWatchCompanion
//
//  驱动“糖葫芦 AI 数字人物实时对话”的核心引擎：
//  1. 自动读取 Mac/Windows 桌面端安全同步过来的大模型 API Key/模型/人设（亦可兼容本地 AI 模型中心自定义/内置模型）；
//  2. 原生 URLSession SSE 真流式多轮对话 + OpenAI `tools` Function Calling 真操控电脑/电视大屏；
//  3. 本地对话历史 JSON 持久化 + 系统 TTS 音色/语速/音调/主题偏好实时生效；
//  4. 原生 SFSpeechRecognizer + AVAudioEngine 实时语音采集转写与声压波形采样，TTS 断句播报同步嘴型张合。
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

@MainActor
public final class DesktopAIAvatarChatService: NSObject, ObservableObject {
    @Published public var phase: AvatarChatPhase = .idle
    @Published public var messages: [AvatarChatMessage] = []
    @Published public var partialTranscript: String = ""
    @Published public var inputDraft: String = ""
    @Published public var mouthOpenness: CGFloat = 0.0
    @Published public var micLevel: CGFloat = 0.0
    @Published public var autoSpeakReply: Bool = true {
        didSet {
            if preferences.autoSpeakReply != autoSpeakReply {
                preferences.autoSpeakReply = autoSpeakReply
            }
        }
    }
    @Published public var continuousVoiceMode: Bool = false
    @Published public var errorBanner: String?
    @Published public var activeModelLabel: String = ""
    @Published public var avatarDisplayName: String = "小葫芦"
    @Published public var syncedSourceHost: String = ""
    @Published public var isUsingSyncedDesktopApi: Bool = false

    public let preferences = AvatarChatPreferences.shared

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

    private struct StreamToolCallBuffer {
        var id: String = ""
        var name: String = ""
        var arguments: String = ""
    }

    public override init() {
        super.init()
        synthesizer.delegate = self
        self.autoSpeakReply = preferences.autoSpeakReply
        self.messages = preferences.loadHistory()
        refreshLlmMetadata()

        NotificationCenter.default.publisher(for: Notification.Name("HSBDesktopLLMConfigSyncedNotification"))
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshLlmMetadata()
            }
            .store(in: &cancellables)

        preferences.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self = self else { return }
                if self.autoSpeakReply != self.preferences.autoSpeakReply {
                    self.autoSpeakReply = self.preferences.autoSpeakReply
                }
                self.refreshDisplayNameFromPrefs()
            }
            .store(in: &cancellables)
    }

    public func refreshLlmMetadata() {
        let synced = DualModeRemoteCoordinator.shared.desktopClient.syncedLlmConfig
            ?? DesktopCredentialStore.shared.loadSyncedLlmConfig()
        let useCustom = HSBLocalLLMManager.useCustomAPI()
        let customModel = HSBLocalLLMManager.customAPIModel()
        let customEndpoint = HSBLocalLLMManager.customAPIEndpoint()

        if let s = synced, s.isReadyForChat {
            avatarDisplayName = resolveEffectiveNickname(defaultName: s.avatarName)
            syncedSourceHost = s.syncedFromHostName
            activeModelLabel = s.model
            isUsingSyncedDesktopApi = true
        } else if useCustom, !customEndpoint.isEmpty, !customModel.isEmpty {
            avatarDisplayName = resolveEffectiveNickname(defaultName: synced?.avatarName ?? "小葫芦")
            syncedSourceHost = ""
            activeModelLabel = customModel
            isUsingSyncedDesktopApi = true
        } else {
            avatarDisplayName = resolveEffectiveNickname(defaultName: "小葫芦")
            syncedSourceHost = ""
            activeModelLabel = HSBLocalLLMManager.shared().currentEngineDisplayName
            isUsingSyncedDesktopApi = false
        }

        if messages.isEmpty {
            let intro = isUsingSyncedDesktopApi
                ? "你好！我已经连上 \(activeModelLabel) 大脑啦。你可以和我聊天，也可以直接语音让我帮你调节电脑音量、打开应用或控制电视大屏～"
                : "你好呀！我是\(avatarDisplayName)。在 macOS 桌面端配置好大模型 API Key 后会自动同步给我；即使未配置也可以先体验语音控电脑与端侧对话！"
            messages.append(AvatarChatMessage(isUser: false, text: intro))
            preferences.saveHistory(messages)
        }
    }

    private func refreshDisplayNameFromPrefs() {
        let synced = DualModeRemoteCoordinator.shared.desktopClient.syncedLlmConfig
            ?? DesktopCredentialStore.shared.loadSyncedLlmConfig()
        let baseName = (synced?.avatarName.isEmpty == false) ? (synced?.avatarName ?? "小葫芦") : "小葫芦"
        avatarDisplayName = resolveEffectiveNickname(defaultName: baseName)
    }

    private func resolveEffectiveNickname(defaultName: String) -> String {
        let custom = preferences.customNickname.trimmingCharacters(in: .whitespacesAndNewlines)
        return custom.isEmpty ? defaultName : custom
    }

    public func clearConversation() {
        stopAllAudioAndInference()
        messages.removeAll()
        preferences.clearHistory()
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

    // MARK: - 发送文字对话 (真实流式 SSE + Function Calling 工具执行)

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
        preferences.saveHistory(messages)

        let historySnapshot = messages.dropLast()
        let synced = DualModeRemoteCoordinator.shared.desktopClient.syncedLlmConfig
            ?? DesktopCredentialStore.shared.loadSyncedLlmConfig()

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
                  !HSBLocalLLMManager.customAPIEndpoint().isEmpty,
                  !HSBLocalLLMManager.customAPIModel().isEmpty {
            endpoint = HSBLocalLLMManager.customAPIEndpoint()
            apiKey = HSBLocalLLMManager.customAPIKey()
            model = HSBLocalLLMManager.customAPIModel()
            baseSystemPrompt = "你是糖葫芦智能助手“\(avatarDisplayName)”，性格开朗友好、回答简洁自然，适合实时语音播报。"
            canCallOpenAI = true
        } else {
            endpoint = ""
            apiKey = ""
            model = ""
            baseSystemPrompt = "你是糖葫芦智能助手“\(avatarDisplayName)”，请用简洁自然、口语化的中文回复用户。"
            canCallOpenAI = false
        }

        var fullSystemPrompt = baseSystemPrompt
        let extra = preferences.extraPersonaPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        if !extra.isEmpty {
            fullSystemPrompt += "\n[用户自定义人设要求]: \(extra)"
        }

        let coordinator = DualModeRemoteCoordinator.shared
        let desk = coordinator.desktopClient
        let hasTv = coordinator.nativeClient.isConnected ||
            coordinator.androidClient.isConnected ||
            coordinator.screenClient.isConnected ||
            HSBTVOSConnectionManager.shared().isConnected

        if desk.isConnected {
            let memPct = Int((desk.telemetry.memoryRatio * 100).rounded())
            let volPct = Int((desk.telemetry.volume * 100).rounded())
            let appNames = desk.telemetry.quickApps.map { $0.name }.joined(separator: "、")
            fullSystemPrompt += "\n[当前已连接电脑环境: \(desk.currentDeviceName ?? "电脑") (\(desk.currentOSName)), CPU \(Int(desk.telemetry.cpuUsage.rounded()))%, 内存 \(memPct)%, 系统音量 \(desk.telemetry.muted ? "静音" : "\(volPct)%"), 前台窗口 \(desk.telemetry.activeApp)"
            if !appNames.isEmpty {
                fullSystemPrompt += ", 快捷应用: \(appNames)"
            }
            fullSystemPrompt += "]"
            if preferences.allowVoiceControlDesktop {
                fullSystemPrompt += "\n当用户请求调整音量、亮度、播放/暂停、打开软件、输入文本、读写剪贴板、锁屏/熄屏或查询电脑状态时，请直接调用提供的工具执行真实操作，然后用简洁口语化的中文向用户汇报执行结果。"
            }
        }

        guard canCallOpenAI else {
            if let shortcut = DesktopAIActionExecutor.tryOfflineControlShortcut(for: text) {
                attachActions(shortcut.badges, to: replyId)
                updateAssistantStreamText(replyId: replyId, text: shortcut.reply, finished: true)
                return
            }
            runFallbackLocalEngine(userText: text, systemPrompt: fullSystemPrompt, replyId: replyId)
            return
        }

        let toolsPayload: [[String: Any]] = {
            let canControlDesktop = desk.isConnected && preferences.allowVoiceControlDesktop
            let canReadStatus = desk.isConnected
            if canControlDesktop || canReadStatus || hasTv {
                return DesktopAIActionExecutor.openAIToolsPayload(
                    desktopConnected: desk.isConnected,
                    tvConnected: hasTv
                )
            }
            return []
        }()

        streamTask = Task { [weak self] in
            guard let self = self else { return }
            await self.executeOpenAISSEConversationLoop(
                endpoint: endpoint,
                apiKey: apiKey,
                model: model,
                systemPrompt: fullSystemPrompt,
                history: Array(historySnapshot),
                tools: toolsPayload,
                userInputForFallback: text,
                replyId: replyId
            )
            self.streamTask = nil
            self.preferences.saveHistory(self.messages)
            if !self.synthesizer.isSpeaking && (self.phase == .thinking || self.phase == .speaking) {
                self.onAllSpeechCompleted()
            }
        }
    }

    private func executeOpenAISSEConversationLoop(
        endpoint: String,
        apiKey: String,
        model: String,
        systemPrompt: String,
        history: [AvatarChatMessage],
        tools: [[String: Any]],
        userInputForFallback: String,
        replyId: UUID
    ) async {
        var apiMessages: [[String: Any]] = [
            ["role": "system", "content": systemPrompt]
        ]
        for msg in history.suffix(10) where !msg.text.isEmpty {
            apiMessages.append([
                "role": msg.isUser ? "user" : "assistant",
                "content": msg.text
            ])
        }

        var includeTools = !tools.isEmpty
        var maxToolRounds = 3

        while maxToolRounds > 0 {
            maxToolRounds -= 1
            let outcome = await runSingleSSERequest(
                endpoint: endpoint,
                apiKey: apiKey,
                model: model,
                messagesPayload: apiMessages,
                tools: includeTools ? tools : [],
                replyId: replyId
            )

            switch outcome {
            case .toolsUnsupportedHttp400:
                // 若目标网关/模型不支持 OpenAI tools 参数，剥离 tools 重试一次纯文本，并用轻规则补齐桌面直控
                includeTools = false
                if let shortcut = DesktopAIActionExecutor.tryOfflineControlShortcut(for: userInputForFallback) {
                    attachActions(shortcut.badges, to: replyId)
                }
                continue

            case .toolCalls(let assistantContent, let calls):
                var assistantToolCallsJSON: [[String: Any]] = []
                var toolResponseMessages: [[String: Any]] = []
                var badges: [AvatarExecutedAction] = []

                for call in calls {
                    assistantToolCallsJSON.append([
                        "id": call.id,
                        "type": "function",
                        "function": [
                            "name": call.name,
                            "arguments": call.arguments
                        ]
                    ])
                    let exec = DesktopAIActionExecutor.executeToolCall(
                        name: call.name,
                        argumentsJSON: call.arguments
                    )
                    badges.append(exec.badge)
                    toolResponseMessages.append([
                        "role": "tool",
                        "tool_call_id": call.id,
                        "content": exec.toolResult
                    ])
                }

                attachActions(badges, to: replyId)
                apiMessages.append([
                    "role": "assistant",
                    "content": assistantContent ?? NSNull(),
                    "tool_calls": assistantToolCallsJSON
                ])
                apiMessages.append(contentsOf: toolResponseMessages)
                // 工具调用后继续发下一轮 SSE，让大模型自然语言汇报最终控制结果
                continue

            case .textCompleted(let finalText):
                updateAssistantStreamText(replyId: replyId, text: finalText, finished: true)
                return

            case .failed(let errorMsg):
                applyStreamFailure(replyId: replyId, error: errorMsg)
                return

            case .cancelled:
                return
            }
        }

        applyStreamFailure(replyId: replyId, error: "工具调用轮次已达上限，请重试。")
    }

    private enum SSERoundOutcome {
        case textCompleted(String)
        case toolCalls(assistantContent: String?, calls: [StreamToolCallBuffer])
        case toolsUnsupportedHttp400
        case failed(String)
        case cancelled
    }

    private func runSingleSSERequest(
        endpoint: String,
        apiKey: String,
        model: String,
        messagesPayload: [[String: Any]],
        tools: [[String: Any]],
        replyId: UUID
    ) async -> SSERoundOutcome {
        var urlStr = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        if !urlStr.hasSuffix("/chat/completions") {
            urlStr = urlStr.hasSuffix("/") ? "\(urlStr)chat/completions" : "\(urlStr)/chat/completions"
        }
        guard let url = URL(string: urlStr) else {
            return .failed("大模型 API Endpoint 格式无效：\(endpoint)")
        }

        var bodyObj: [String: Any] = [
            "model": model,
            "messages": messagesPayload,
            "temperature": 0.7,
            "stream": true
        ]
        if !tools.isEmpty {
            bodyObj["tools"] = tools
            bodyObj["tool_choice"] = "auto"
        }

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
                    if errBody.count > 320 { break }
                }
                if http.statusCode == 400 && !tools.isEmpty &&
                    (errBody.localizedCaseInsensitiveContains("tool") || errBody.localizedCaseInsensitiveContains("function")) {
                    return .toolsUnsupportedHttp400
                }
                return .failed("API 错误 (HTTP \(http.statusCode))：\(errBody)")
            }

            var accumulated = ""
            var nonSseBuffer = ""
            var toolCallDict: [Int: StreamToolCallBuffer] = [:]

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

                    if let delta = first["delta"] as? [String: Any] {
                        if let piece = delta["content"] as? String, !piece.isEmpty {
                            accumulated += piece
                            updateAssistantStreamText(replyId: replyId, text: accumulated, finished: false)
                        }
                        if let deltaTools = delta["tool_calls"] as? [[String: Any]] {
                            mergeToolCallChunks(deltaTools, into: &toolCallDict)
                        }
                    } else if let msg = first["message"] as? [String: Any] {
                        if let piece = msg["content"] as? String, !piece.isEmpty {
                            accumulated += piece
                            updateAssistantStreamText(replyId: replyId, text: accumulated, finished: false)
                        }
                        if let msgTools = msg["tool_calls"] as? [[String: Any]] {
                            mergeToolCallChunks(msgTools, into: &toolCallDict)
                        }
                    }
                } else {
                    nonSseBuffer += line
                }
            }

            // 兼容非 SSE 直接返回单包 JSON
            if accumulated.isEmpty && toolCallDict.isEmpty, !nonSseBuffer.isEmpty,
               let jsonData = nonSseBuffer.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
               let choices = obj["choices"] as? [[String: Any]],
               let msg = choices.first?["message"] as? [String: Any] {
                if let content = msg["content"] as? String {
                    accumulated = content
                }
                if let msgTools = msg["tool_calls"] as? [[String: Any]] {
                    mergeToolCallChunks(msgTools, into: &toolCallDict)
                }
            }

            if !toolCallDict.isEmpty {
                let ordered = toolCallDict.keys.sorted().compactMap { key -> StreamToolCallBuffer? in
                    var buf = toolCallDict[key]!
                    if buf.id.isEmpty { buf.id = "call_\(UUID().uuidString.prefix(8))" }
                    return buf.name.isEmpty ? nil : buf
                }
                if !ordered.isEmpty {
                    return .toolCalls(
                        assistantContent: accumulated.isEmpty ? nil : accumulated,
                        calls: ordered
                    )
                }
            }

            if accumulated.isEmpty {
                return .failed("大模型未返回有效文本内容，请检查模型名与 API Key")
            }
            return .textCompleted(accumulated)
        } catch is CancellationError {
            return .cancelled
        } catch {
            return .failed("请求大模型失败：\(error.localizedDescription)")
        }
    }

    private func mergeToolCallChunks(_ chunks: [[String: Any]], into dict: inout [Int: StreamToolCallBuffer]) {
        for (fallbackIndex, item) in chunks.enumerated() {
            let index = (item["index"] as? Int) ?? fallbackIndex
            var buf = dict[index] ?? StreamToolCallBuffer()
            if let id = item["id"] as? String, !id.isEmpty {
                buf.id = id
            }
            if let fn = item["function"] as? [String: Any] {
                if let name = fn["name"] as? String, !name.isEmpty {
                    buf.name += name
                }
                if let args = fn["arguments"] as? String, !args.isEmpty {
                    buf.arguments += args
                }
            }
            dict[index] = buf
        }
    }

    private func attachActions(_ newBadges: [AvatarExecutedAction], to replyId: UUID) {
        guard !newBadges.isEmpty,
              let idx = messages.firstIndex(where: { $0.id == replyId }) else { return }
        messages[idx].executedActions.append(contentsOf: newBadges)
        preferences.saveHistory(messages)
    }

    private func runFallbackLocalEngine(userText: String, systemPrompt: String, replyId: UUID) {
        HSBLocalLLMManager.shared().processMessage(userText, systemPrompt: systemPrompt, type: 3) { [weak self] resp, finished in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                self.updateAssistantStreamText(replyId: replyId, text: resp, finished: finished)
                if finished {
                    self.preferences.saveHistory(self.messages)
                }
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
        preferences.saveHistory(messages)
    }

    // MARK: - 流式断句语音合成 (AVSpeechSynthesizer) & 音色/口型驱动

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
        var consumedOffset = 0
        var lastBoundaryOffset = -1
        for (offset, ch) in remaining.enumerated() {
            if delimiters.contains(ch) {
                lastBoundaryOffset = offset
            }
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
        utterance.voice = preferences.resolveVoice(for: text)
        utterance.rate = preferences.speechRate
        utterance.pitchMultiplier = preferences.speechPitch
        phase = .speaking
        startMouthDriver()
        synthesizer.speak(utterance)
    }

    public func replayMessage(_ text: String) {
        synthesizer.stopSpeaking(at: .immediate)
        enqueueUtterance(text)
    }

    public func previewSelectedVoice() {
        replayMessage("你好，我是\(avatarDisplayName)，很高兴为您实时语音控制电脑。")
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
                self.mouthOpenness = 0.0
            }
        }
    }
}
