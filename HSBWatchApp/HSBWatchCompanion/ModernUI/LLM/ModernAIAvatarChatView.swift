//
//  ModernAIAvatarChatView.swift
//  HSBWatchCompanion
//
//  AI 人物头像实时语音/文字对话界面：
//  - 支持自动接收并应用 macOS/Windows 桌面宿主同步过来的大模型 API Key、模型与人设；
//  - 绘制拟人化“小葫芦”数字人物头像（自然呼吸、定期眨眼、倾听声波光环、思考旋转星轨、说话嘴型随 TTS 实时开合）；
//  - 支持单句语音/连续电话式实时语音对话、打字输入、流式增量输出与消息重播。
//

import SwiftUI
import UIKit

public struct ModernAIAvatarChatView: View {
    @StateObject private var chatService = DesktopAIAvatarChatService()
    @ObservedObject private var desktopClient = DualModeRemoteCoordinator.shared.desktopClient

    public var embeddedInDesktop: Bool = false
    public var onOpenModelCenter: (() -> Void)? = nil

    @FocusState private var isInputFocused: Bool
    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)

    public init(embeddedInDesktop: Bool = false, onOpenModelCenter: (() -> Void)? = nil) {
        self.embeddedInDesktop = embeddedInDesktop
        self.onOpenModelCenter = onOpenModelCenter
    }

    public var body: some View {
        GeometryReader { geo in
            let isWide = geo.size.width >= 600
            Group {
                if isWide {
                    HStack(spacing: 16) {
                        VStack(spacing: 12) {
                            statusTopBar
                            avatarStageCard(height: max(260, geo.size.height - 150))
                            quickPromptsRow
                        }
                        .frame(width: min(360, geo.size.width * 0.44))

                        VStack(spacing: 10) {
                            chatTranscriptCard
                            composerBar
                        }
                    }
                    .padding(14)
                } else {
                    VStack(spacing: 10) {
                        statusTopBar
                        avatarStageCard(height: embeddedInDesktop ? 196 : 228)
                        chatTranscriptCard
                        quickPromptsRow
                        composerBar
                    }
                    .padding(.horizontal, embeddedInDesktop ? 12 : 14)
                    .padding(.vertical, 8)
                }
            }
        }
        .background(DuoPalette.canvasBg.ignoresSafeArea())
        .navigationTitle(embeddedInDesktop ? "" : "\(chatService.avatarDisplayName) · 实时对话")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            chatService.refreshLlmMetadata()
            if desktopClient.isConnected {
                desktopClient.requestLlmConfigSync()
            }
        }
        .onDisappear {
            chatService.stopAllAudioAndInference()
        }
    }

    // MARK: - 顶部来源与开关栏

    private var statusTopBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Circle()
                    .fill(chatService.isUsingSyncedDesktopApi ? DuoPalette.readyGreen : DuoPalette.warmOrange)
                    .frame(width: 7, height: 7)
                VStack(alignment: .leading, spacing: 1) {
                    Text(chatService.avatarDisplayName)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(DuoPalette.textPrimary)
                        .lineLimit(1)
                    Text(sourceSubtitleText)
                        .font(.system(size: 10))
                        .foregroundColor(DuoPalette.textSecondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(DuoPalette.cardFill))
            .overlay(Capsule().stroke(DuoPalette.stroke, lineWidth: 1))

            Spacer()

            // 自动语音朗读开关
            Button {
                lightHaptic.impactOccurred()
                chatService.autoSpeakReply.toggle()
            } label: {
                Image(systemName: chatService.autoSpeakReply ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(chatService.autoSpeakReply ? DuoPalette.readyGreen : DuoPalette.textMuted)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(DuoPalette.cardElevated))
                    .overlay(Circle().stroke(DuoPalette.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("切换语音朗读")

            // 连续通话模式开关
            Button {
                lightHaptic.impactOccurred()
                chatService.continuousVoiceMode.toggle()
                if chatService.continuousVoiceMode && chatService.phase == .idle {
                    chatService.startVoiceRecognition()
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "phone.waves.left.and.right.fill")
                        .font(.system(size: 11.5))
                    Text("连续通话")
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundColor(chatService.continuousVoiceMode ? .white : DuoPalette.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(
                    Capsule().fill(chatService.continuousVoiceMode ? DuoPalette.hawthornRed : DuoPalette.cardElevated)
                )
                .overlay(Capsule().stroke(chatService.continuousVoiceMode ? DuoPalette.accentRed : DuoPalette.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)

            if let onOpenModelCenter = onOpenModelCenter {
                Button {
                    lightHaptic.impactOccurred()
                    onOpenModelCenter()
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(DuoPalette.textSecondary)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(DuoPalette.cardElevated))
                        .overlay(Circle().stroke(DuoPalette.stroke, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("AI 模型配置")
            }

            Button {
                lightHaptic.impactOccurred()
                chatService.clearConversation()
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(DuoPalette.textMuted)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(DuoPalette.cardElevated))
                    .overlay(Circle().stroke(DuoPalette.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("清空对话")
        }
    }

    private var sourceSubtitleText: String {
        if !chatService.syncedSourceHost.isEmpty {
            return "\(chatService.activeModelLabel) · 来自 \(chatService.syncedSourceHost)"
        }
        return chatService.activeModelLabel
    }

    // MARK: - 拟人数字人物舞台

    private func avatarStageCard(height: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 28/255, green: 29/255, blue: 38/255),
                            Color(red: 17/255, green: 18/255, blue: 23/255)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(stageBorderColor, lineWidth: 1.2)
                )

            TanghuluInteractiveAvatarView(
                phase: chatService.phase,
                mouthOpenness: chatService.mouthOpenness,
                micLevel: chatService.micLevel
            )
            .padding(.bottom, 34)
            .onTapGesture {
                lightHaptic.impactOccurred()
                if chatService.phase == .speaking {
                    chatService.stopAllAudioAndInference()
                } else if chatService.phase == .idle {
                    chatService.replayMessage("你好！我是\(chatService.avatarDisplayName)，请直接说话或者打字和我交流吧。")
                }
            }

            // 底部实时状态胶囊（含实时识别字幕）
            HStack(spacing: 6) {
                Circle()
                    .fill(phaseTintColor)
                    .frame(width: 7, height: 7)
                Text(phaseCaptionText)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.92))
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(Capsule().fill(Color.black.opacity(0.55)))
            .overlay(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 1))
            .padding(.bottom, 10)
        }
        .frame(height: height)
    }

    private var stageBorderColor: Color {
        switch chatService.phase {
        case .listening: return DuoPalette.readyGreen.opacity(0.65)
        case .thinking: return DuoPalette.brandBlue.opacity(0.65)
        case .speaking: return DuoPalette.accentRed.opacity(0.65)
        case .idle: return DuoPalette.stroke
        }
    }

    private var phaseTintColor: Color {
        switch chatService.phase {
        case .listening: return DuoPalette.readyGreen
        case .thinking: return DuoPalette.brandBlue
        case .speaking: return DuoPalette.hawthornRed
        case .idle: return DuoPalette.silverInactive
        }
    }

    private var phaseCaptionText: String {
        switch chatService.phase {
        case .idle:
            return "轻触头像问好 · 点击麦克风即可语音对话"
        case .listening:
            return chatService.partialTranscript.isEmpty ? "正在聆听，请说话..." : chatService.partialTranscript
        case .thinking:
            return "正在连接 \(chatService.activeModelLabel) 思考中..."
        case .speaking:
            return "正在语音回复（轻触头像可打断）"
        }
    }

    // MARK: - 对话气泡流

    private var chatTranscriptCard: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(chatService.messages) { msg in
                        chatBubble(msg)
                            .id(msg.id)
                    }
                    if let err = chatService.errorBanner, !err.isEmpty {
                        Text(err)
                            .font(.system(size: 11.5))
                            .foregroundColor(DuoPalette.warmOrange)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 10).fill(DuoPalette.warmOrange.opacity(0.12)))
                    }
                }
                .padding(12)
            }
            .onChange(of: chatService.messages.last?.text) { _ in
                if let lastId = chatService.messages.last?.id {
                    withAnimation(.easeOut(duration: 0.18)) {
                        proxy.scrollTo(lastId, anchor: .bottom)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .duoCard(cornerRadius: DuoMetrics.cardRadius)
    }

    private func chatBubble(_ msg: AvatarChatMessage) -> some View {
        HStack(alignment: .top, spacing: 8) {
            if msg.isUser { Spacer(minLength: 42) }

            VStack(alignment: msg.isUser ? .trailing : .leading, spacing: 4) {
                Text(msg.text.isEmpty ? "..." : msg.text)
                    .font(.system(size: 13.5))
                    .foregroundColor(.white)
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(msg.isUser ? DuoPalette.hawthornRed : DuoPalette.cardElevated)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(msg.isUser ? Color.clear : DuoPalette.stroke, lineWidth: 1)
                    )

                if !msg.isUser && !msg.text.isEmpty {
                    Button {
                        lightHaptic.impactOccurred()
                        chatService.replayMessage(msg.text)
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "play.circle")
                            Text("重播")
                        }
                        .font(.system(size: 10.5))
                        .foregroundColor(DuoPalette.textMuted)
                    }
                    .buttonStyle(.plain)
                }
            }

            if !msg.isUser { Spacer(minLength: 36) }
        }
    }

    // MARK: - 快捷话题与输入区

    private var quickPromptsRow: some View {
        let prompts = desktopClient.isConnected
            ? ["汇报下我的电脑运行状态", "帮我起草一封简洁的工作回复", "给我推荐三个高效办公技巧"]
            : ["你好，介绍一下你自己", "今天适合做什么效率规划？", "用轻松幽默的口吻给我讲个冷知识"]

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(prompts, id: \.self) { p in
                    Button {
                        lightHaptic.impactOccurred()
                        chatService.sendUserText(p)
                    } label: {
                        Text(p)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(DuoPalette.textSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(DuoPalette.cardElevated))
                            .overlay(Capsule().stroke(DuoPalette.stroke, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var composerBar: some View {
        HStack(spacing: 8) {
            // 实时语音对话麦克风键
            Button {
                lightHaptic.impactOccurred()
                isInputFocused = false
                chatService.toggleVoiceRecognition()
            } label: {
                ZStack {
                    Circle()
                        .fill(chatService.phase == .listening ? DuoPalette.readyGreen : DuoPalette.cardElevated)
                        .frame(width: 42, height: 42)
                    Image(systemName: chatService.phase == .listening ? "waveform" : "mic.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(chatService.phase == .listening ? .black : DuoPalette.hawthornRed)
                }
                .overlay(Circle().stroke(chatService.phase == .listening ? DuoPalette.readyGreen : DuoPalette.strokeBright, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("avatar_chat_mic_button")
            .accessibilityLabel("语音对话麦克风")

            TextField("对 \(chatService.avatarDisplayName) 说点什么...", text: $chatService.inputDraft)
                .focused($isInputFocused)
                .font(.system(size: 13.5))
                .foregroundColor(.white)
                .submitLabel(.send)
                .onSubmit {
                    let msg = chatService.inputDraft
                    isInputFocused = false
                    chatService.sendUserText(msg)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(DuoPalette.cardElevated))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(DuoPalette.stroke, lineWidth: 1))
                .accessibilityIdentifier("avatar_chat_input")

            if chatService.phase == .thinking || chatService.phase == .speaking {
                Button {
                    lightHaptic.impactOccurred()
                    chatService.stopAllAudioAndInference()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 42, height: 42)
                        .background(Circle().fill(DuoPalette.warmOrange))
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    lightHaptic.impactOccurred()
                    let msg = chatService.inputDraft
                    isInputFocused = false
                    chatService.sendUserText(msg)
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 42, height: 42)
                        .background(Circle().fill(DuoPalette.hawthornRed))
                }
                .buttonStyle(.plain)
                .disabled(chatService.inputDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(chatService.inputDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.45 : 1.0)
                .accessibilityIdentifier("avatar_chat_send_button")
            }
        }
    }
}

// MARK: - 动态拟人数字人物头像画布 (呼吸、眨眼、声波光环与实时口型)

public struct TanghuluInteractiveAvatarView: View {
    public var phase: AvatarChatPhase
    public var mouthOpenness: CGFloat
    public var micLevel: CGFloat

    public init(phase: AvatarChatPhase, mouthOpenness: CGFloat, micLevel: CGFloat) {
        self.phase = phase
        self.mouthOpenness = mouthOpenness
        self.micLevel = micLevel
    }

    public var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let breathY = sin(t * 2.1) * 3.2
            let headTilt = phase == .thinking ? sin(t * 2.4) * 5.0 : (phase == .speaking ? sin(t * 6.0) * 1.8 : 0.0)
            // 每 ~3.8 秒自然眨眼一次
            let blinkCycle = t.truncatingRemainder(dividingBy: 3.8)
            let isBlinking = blinkCycle > 3.62
            let eyeScaleY: CGFloat = isBlinking ? 0.12 : 1.0

            ZStack {
                // 1. 情绪声波外环
                haloRings(time: t)

                // 2. 糖葫芦 AI 少女/伴侣主体形象
                VStack(spacing: -6) {
                    // 头部 + 标志性双颗朱砂红糖葫芦发饰 + 无线耳麦
                    ZStack {
                        // 后发轮廓与头戴耳机圈
                        Circle()
                            .stroke(
                                LinearGradient(
                                    colors: [DuoPalette.hawthornRed, DuoPalette.brandBlue],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 4.5
                            )
                            .frame(width: 112, height: 112)
                            .offset(y: -4)

                        // 左/右耳麦罩
                        HStack(spacing: 94) {
                            earCupView(glow: phase == .listening || phase == .speaking, activeColor: phase == .listening ? DuoPalette.readyGreen : DuoPalette.hawthornRed)
                            earCupView(glow: phase == .listening || phase == .speaking, activeColor: phase == .listening ? DuoPalette.readyGreen : DuoPalette.hawthornRed)
                        }

                        // 头顶糖葫芦双红果发簪
                        HStack(spacing: 4) {
                            Circle()
                                .fill(DuoPalette.hawthornRed)
                                .frame(width: 16, height: 16)
                                .overlay(Circle().fill(Color.white.opacity(0.45)).frame(width: 4, height: 4).offset(x: -3, y: -3))
                            Circle()
                                .fill(Color(red: 245/255, green: 68/255, blue: 82/255))
                                .frame(width: 13, height: 13)
                                .overlay(Circle().fill(Color.white.opacity(0.45)).frame(width: 3, height: 3).offset(x: -2, y: -2))
                        }
                        .offset(x: 24, y: -52)
                        .rotationEffect(.degrees(16))

                        // 圆润面部底盘
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(red: 255/255, green: 237/255, blue: 227/255), Color(red: 248/255, green: 215/255, blue: 202/255)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 96, height: 96)
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.28), lineWidth: 1.5)
                            )

                        // 灵动刘海弧线
                        Path { p in
                            p.move(to: CGPoint(x: 12, y: 34))
                            p.addQuadCurve(to: CGPoint(x: 48, y: 20), control: CGPoint(x: 34, y: 12))
                            p.addQuadCurve(to: CGPoint(x: 84, y: 34), control: CGPoint(x: 62, y: 12))
                            p.addQuadCurve(to: CGPoint(x: 48, y: 4), control: CGPoint(x: 74, y: 4))
                            p.addQuadCurve(to: CGPoint(x: 12, y: 34), control: CGPoint(x: 22, y: 4))
                        }
                        .fill(Color(red: 36/255, green: 33/255, blue: 44/255))
                        .frame(width: 96, height: 96)

                        // 眼睛 + 高光 + 思考/倾听表情
                        HStack(spacing: 24) {
                            eyeView(eyeScaleY: eyeScaleY, lookOffsetX: phase == .thinking ? sin(t * 3.0) * 2.5 : 0)
                            eyeView(eyeScaleY: eyeScaleY, lookOffsetX: phase == .thinking ? sin(t * 3.0) * 2.5 : 0)
                        }
                        .offset(y: -2)

                        // 微红腮红
                        HStack(spacing: 46) {
                            Ellipse().fill(DuoPalette.hawthornRed.opacity(0.22)).frame(width: 14, height: 7)
                            Ellipse().fill(DuoPalette.hawthornRed.opacity(0.22)).frame(width: 14, height: 7)
                        }
                        .offset(y: 11)

                        // 动态口型（说话时随 TTS 音节真实张合）
                        mouthView(time: t)
                            .offset(y: 22)
                    }
                    .rotationEffect(.degrees(headTilt))

                    // 极简衣领与胸前能量标识
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [DuoPalette.hawthornRed, Color(red: 168/255, green: 24/255, blue: 42/255)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 66, height: 22)
                        .overlay(
                            Circle()
                                .fill(Color.white.opacity(0.85))
                                .frame(width: 6, height: 6)
                        )
                }
                .offset(y: breathY)
            }
        }
    }

    @ViewBuilder
    private func haloRings(time t: Double) -> some View {
        let wave: CGFloat = {
            switch phase {
            case .listening:
                return 1.0 + max(0.06, micLevel) * 0.24 + CGFloat(sin(t * 5.0)) * 0.03
            case .speaking:
                return 1.0 + max(0.05, mouthOpenness) * 0.18 + CGFloat(sin(t * 7.0)) * 0.02
            case .thinking:
                return 1.05 + CGFloat(sin(t * 3.0)) * 0.03
            case .idle:
                return 1.0 + CGFloat(sin(t * 2.0)) * 0.02
            }
        }()

        let ringColor: Color = {
            switch phase {
            case .listening: return DuoPalette.readyGreen
            case .thinking: return DuoPalette.brandBlue
            case .speaking: return DuoPalette.hawthornRed
            case .idle: return DuoPalette.hawthornRed.opacity(0.35)
            }
        }()

        ZStack {
            Circle()
                .stroke(ringColor.opacity(0.22), lineWidth: 2)
                .frame(width: 148, height: 148)
                .scaleEffect(wave * 1.06)

            Circle()
                .stroke(ringColor.opacity(phase == .idle ? 0.16 : 0.45), style: StrokeStyle(lineWidth: 2.5, dash: phase == .thinking ? [14, 10] : []))
                .frame(width: 132, height: 132)
                .scaleEffect(wave)
                .rotationEffect(.degrees(phase == .thinking ? t * 90 : 0))
        }
    }

    private func earCupView(glow: Bool, activeColor: Color) -> some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(Color(red: 40/255, green: 42/255, blue: 52/255))
            .frame(width: 12, height: 30)
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(glow ? activeColor : Color.white.opacity(0.2), lineWidth: 1.5)
            )
    }

    private func eyeView(eyeScaleY: CGFloat, lookOffsetX: CGFloat) -> some View {
        ZStack {
            Ellipse()
                .fill(Color(red: 28/255, green: 30/255, blue: 42/255))
                .frame(width: 12, height: 15)
            Circle()
                .fill(Color.white)
                .frame(width: 4.5, height: 4.5)
                .offset(x: 2 + lookOffsetX, y: -3)
        }
        .scaleEffect(x: 1.0, y: eyeScaleY)
    }

    @ViewBuilder
    private func mouthView(time t: Double) -> some View {
        if phase == .speaking {
            let liveH = max(4.0, mouthOpenness * 13.0 + CGFloat(abs(sin(t * 15.0))) * 3.0)
            Capsule()
                .fill(Color(red: 196/255, green: 46/255, blue: 62/255))
                .frame(width: 16, height: liveH)
                .overlay(Capsule().stroke(Color(red: 120/255, green: 26/255, blue: 38/255), lineWidth: 1.2))
        } else if phase == .thinking {
            Capsule()
                .fill(Color(red: 185/255, green: 80/255, blue: 86/255))
                .frame(width: 10, height: 4)
        } else if phase == .listening {
            Circle()
                .fill(Color(red: 196/255, green: 56/255, blue: 72/255))
                .frame(width: 8, height: 7)
        } else {
            // 微笑弧线
            Path { p in
                p.move(to: CGPoint(x: 0, y: 2))
                p.addQuadCurve(to: CGPoint(x: 18, y: 2), control: CGPoint(x: 9, y: 10))
            }
            .stroke(Color(red: 186/255, green: 56/255, blue: 68/255), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
            .frame(width: 18, height: 10)
        }
    }
}
