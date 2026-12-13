//
//  AvatarChatPreferences.swift
//  HSBWatchCompanion
//
//  AI 人物对话的持久化存储（聊天历史、动作回执）与个性化配置（TTS 音色、语速、主题皮肤、语音控电脑开关）。
//

import AVFoundation
import Combine
import Foundation
import SwiftUI

public struct AvatarExecutedAction: Identifiable, Equatable, Codable {
    public let id: UUID
    public let icon: String
    public let title: String
    public let detail: String
    public let succeeded: Bool

    public init(
        id: UUID = UUID(),
        icon: String,
        title: String,
        detail: String,
        succeeded: Bool = true
    ) {
        self.id = id
        self.icon = icon
        self.title = title
        self.detail = detail
        self.succeeded = succeeded
    }
}

public struct AvatarChatMessage: Identifiable, Equatable, Codable {
    public let id: UUID
    public let isUser: Bool
    public var text: String
    public let timestamp: Date
    public var executedActions: [AvatarExecutedAction]

    public init(
        id: UUID = UUID(),
        isUser: Bool,
        text: String,
        timestamp: Date = Date(),
        executedActions: [AvatarExecutedAction] = []
    ) {
        self.id = id
        self.isUser = isUser
        self.text = text
        self.timestamp = timestamp
        self.executedActions = executedActions
    }
}

public enum AvatarPersonaTheme: String, CaseIterable, Codable, Identifiable {
    case tanghuluRed
    case oceanBlue
    case mintGreen
    case nebulaPurple

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .tanghuluRed: return "糖葫芦红"
        case .oceanBlue: return "晴空海蓝"
        case .mintGreen: return "清新薄荷"
        case .nebulaPurple: return "极光幻紫"
        }
    }

    public var primaryColor: Color {
        switch self {
        case .tanghuluRed: return DuoPalette.hawthornRed
        case .oceanBlue: return DuoPalette.brandBlue
        case .mintGreen: return DuoPalette.readyGreen
        case .nebulaPurple: return DuoPalette.brandPurple
        }
    }

    public var secondaryColor: Color {
        switch self {
        case .tanghuluRed: return DuoPalette.brandBlue
        case .oceanBlue: return DuoPalette.brandPurple
        case .mintGreen: return Color(red: 56/255, green: 189/255, blue: 248/255)
        case .nebulaPurple: return DuoPalette.hawthornRed
        }
    }

    public var collarBottomColor: Color {
        switch self {
        case .tanghuluRed: return Color(red: 168/255, green: 24/255, blue: 42/255)
        case .oceanBlue: return Color(red: 24/255, green: 84/255, blue: 178/255)
        case .mintGreen: return Color(red: 22/255, green: 138/255, blue: 86/255)
        case .nebulaPurple: return Color(red: 98/255, green: 42/255, blue: 165/255)
        }
    }
}

public struct AvatarVoiceOption: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let language: String

    public static let autoIdentifier = "auto"
}

@MainActor
public final class AvatarChatPreferences: ObservableObject {
    public static let shared = AvatarChatPreferences()

    private static let prefsKey = "HSBDesktopAvatarChatPrefs_v1"
    private static let historyFileName = "avatar_chat_history_v1.json"

    public struct StoredPrefs: Codable {
        public var selectedVoiceIdentifier: String = AvatarVoiceOption.autoIdentifier
        public var speechRate: Float = 0.52
        public var speechPitch: Float = 1.08
        public var autoSpeakReply: Bool = true
        public var allowVoiceControlDesktop: Bool = true
        public var avatarTheme: AvatarPersonaTheme = .tanghuluRed
        public var customNickname: String = ""
        public var extraPersonaPrompt: String = ""
    }

    @Published public var selectedVoiceIdentifier: String = AvatarVoiceOption.autoIdentifier {
        didSet { persistPrefs() }
    }
    @Published public var speechRate: Float = 0.52 {
        didSet { persistPrefs() }
    }
    @Published public var speechPitch: Float = 1.08 {
        didSet { persistPrefs() }
    }
    @Published public var autoSpeakReply: Bool = true {
        didSet { persistPrefs() }
    }
    @Published public var allowVoiceControlDesktop: Bool = true {
        didSet { persistPrefs() }
    }
    @Published public var avatarTheme: AvatarPersonaTheme = .tanghuluRed {
        didSet { persistPrefs() }
    }
    @Published public var customNickname: String = "" {
        didSet { persistPrefs() }
    }
    @Published public var extraPersonaPrompt: String = "" {
        didSet { persistPrefs() }
    }

    private var isBootstrapping: Bool = true

    private init() {
        loadPrefs()
        isBootstrapping = false
    }

    // MARK: - 系统语音音色列举

    public func availableVoices() -> [AvatarVoiceOption] {
        var list: [AvatarVoiceOption] = [
            AvatarVoiceOption(
                id: AvatarVoiceOption.autoIdentifier,
                title: "智能自动匹配（推荐）",
                subtitle: "根据回复中英文自动选择清晰人声",
                language: "zh-CN"
            )
        ]

        let all = AVSpeechSynthesisVoice.speechVoices()
        let chinese = all
            .filter { $0.language.hasPrefix("zh") }
            .sorted { a, b in
                if a.quality.rawValue != b.quality.rawValue {
                    return a.quality.rawValue > b.quality.rawValue
                }
                return a.name < b.name
            }

        for v in chinese {
            let qualityLabel: String = {
                switch v.quality {
                case .enhanced: return "增强音质"
                case .premium: return "臻彩音质"
                default: return "标准音质"
                }
            }()
            list.append(AvatarVoiceOption(
                id: v.identifier,
                title: v.name,
                subtitle: "\(v.language) · \(qualityLabel)",
                language: v.language
            ))
        }

        return list
    }

    public func resolveVoice(for text: String) -> AVSpeechSynthesisVoice? {
        let hasChinese = text.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) }
        if selectedVoiceIdentifier != AvatarVoiceOption.autoIdentifier,
           let chosen = AVSpeechSynthesisVoice(identifier: selectedVoiceIdentifier) {
            if hasChinese || !chosen.language.hasPrefix("zh") {
                return chosen
            }
        }
        return AVSpeechSynthesisVoice(language: hasChinese ? "zh-CN" : "en-US")
    }

    // MARK: - 偏好持久化

    private func loadPrefs() {
        guard let data = UserDefaults.standard.data(forKey: Self.prefsKey),
              let p = try? JSONDecoder().decode(StoredPrefs.self, from: data) else {
            return
        }
        selectedVoiceIdentifier = p.selectedVoiceIdentifier
        speechRate = min(max(p.speechRate, 0.35), 0.65)
        speechPitch = min(max(p.speechPitch, 0.8), 1.3)
        autoSpeakReply = p.autoSpeakReply
        allowVoiceControlDesktop = p.allowVoiceControlDesktop
        avatarTheme = p.avatarTheme
        customNickname = p.customNickname
        extraPersonaPrompt = p.extraPersonaPrompt
    }

    private func persistPrefs() {
        guard !isBootstrapping else { return }
        let p = StoredPrefs(
            selectedVoiceIdentifier: selectedVoiceIdentifier,
            speechRate: speechRate,
            speechPitch: speechPitch,
            autoSpeakReply: autoSpeakReply,
            allowVoiceControlDesktop: allowVoiceControlDesktop,
            avatarTheme: avatarTheme,
            customNickname: customNickname,
            extraPersonaPrompt: extraPersonaPrompt
        )
        if let data = try? JSONEncoder().encode(p) {
            UserDefaults.standard.set(data, forKey: Self.prefsKey)
        }
    }

    // MARK: - 聊天记录磁盘持久化（最近 40 条）

    private var historyURL: URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(Self.historyFileName)
    }

    public func loadHistory() -> [AvatarChatMessage] {
        guard let url = historyURL,
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([AvatarChatMessage].self, from: data) else {
            return []
        }
        return Array(decoded.suffix(40))
    }

    public func saveHistory(_ messages: [AvatarChatMessage]) {
        guard let url = historyURL else { return }
        let trimmed = Array(messages.suffix(40))
        if let data = try? JSONEncoder().encode(trimmed) {
            try? data.write(to: url, options: .atomic)
        }
    }

    public func clearHistory() {
        guard let url = historyURL else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
