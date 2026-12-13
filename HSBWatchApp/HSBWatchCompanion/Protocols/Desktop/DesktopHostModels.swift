//
//  DesktopHostModels.swift
//  HSBWatchCompanion
//
//  桌面宿主 (macOS & Windows) 遥测、权限、显示器与监控档位数据模型
//

import Foundation

public struct DesktopDisplayInfo: Identifiable, Equatable {
    public let id: Int
    public let index: Int
    public let name: String
    public let width: Int
    public let height: Int
    public let isMain: Bool

    public init(id: Int, index: Int, name: String, width: Int, height: Int, isMain: Bool) {
        self.id = id
        self.index = index
        self.name = name
        self.width = width
        self.height = height
        self.isMain = isMain
    }

    public static func from(dict: [String: Any]) -> DesktopDisplayInfo? {
        let id = (dict["id"] as? NSNumber)?.intValue ?? 0
        let index = (dict["index"] as? NSNumber)?.intValue ?? 0
        let name = dict["name"] as? String ?? "显示器 \(index + 1)"
        let width = (dict["width"] as? NSNumber)?.intValue ?? 1920
        let height = (dict["height"] as? NSNumber)?.intValue ?? 1080
        let isMain = (dict["isMain"] as? Bool) ?? (index == 0)
        return DesktopDisplayInfo(id: id, index: index, name: name, width: width, height: height, isMain: isMain)
    }
}

public struct DesktopQuickApp: Identifiable, Equatable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

public struct DesktopHostPermissions: Equatable {
    public var allowMonitor: Bool = true
    public var allowMonitorTouch: Bool = false
    public var allowPowerDangerous: Bool = false
    public var privacyPaused: Bool = false

    public init(
        allowMonitor: Bool = true,
        allowMonitorTouch: Bool = false,
        allowPowerDangerous: Bool = false,
        privacyPaused: Bool = false
    ) {
        self.allowMonitor = allowMonitor
        self.allowMonitorTouch = allowMonitorTouch
        self.allowPowerDangerous = allowPowerDangerous
        self.privacyPaused = privacyPaused
    }

    public static func from(dict: [String: Any]) -> DesktopHostPermissions {
        return DesktopHostPermissions(
            allowMonitor: dict["allowMonitor"] as? Bool ?? true,
            allowMonitorTouch: dict["allowMonitorTouch"] as? Bool ?? false,
            allowPowerDangerous: dict["allowPowerDangerous"] as? Bool ?? false,
            privacyPaused: dict["privacyPaused"] as? Bool ?? false
        )
    }
}

public struct DesktopHostTelemetry: Equatable {
    public var cpuUsage: Double = 0
    public var memoryUsedBytes: Double = 0
    public var memoryTotalBytes: Double = 1
    public var diskFreeBytes: Double = 0
    public var diskTotalBytes: Double = 1
    public var netUpBps: Double = 0
    public var netDownBps: Double = 0
    public var batteryPercent: Int = 100
    public var isCharging: Bool = true
    public var volume: Double = 0.5
    public var muted: Bool = false
    public var brightness: Double = 0.75
    public var activeApp: String = ""
    public var uptimeSec: Int = 0
    public var displays: [DesktopDisplayInfo] = []
    public var quickApps: [DesktopQuickApp] = []

    public init() {}

    public var memoryRatio: Double {
        guard memoryTotalBytes > 0 else { return 0 }
        return min(max(memoryUsedBytes / memoryTotalBytes, 0), 1)
    }

    public var diskUsedRatio: Double {
        guard diskTotalBytes > 0 else { return 0 }
        return min(max((diskTotalBytes - diskFreeBytes) / diskTotalBytes, 0), 1)
    }

    public mutating func update(from dict: [String: Any]) {
        if let v = (dict["cpuUsage"] as? NSNumber)?.doubleValue { cpuUsage = v }
        if let v = (dict["memoryUsedBytes"] as? NSNumber)?.doubleValue { memoryUsedBytes = v }
        if let v = (dict["memoryTotalBytes"] as? NSNumber)?.doubleValue { memoryTotalBytes = v }
        if let v = (dict["diskFreeBytes"] as? NSNumber)?.doubleValue { diskFreeBytes = v }
        if let v = (dict["diskTotalBytes"] as? NSNumber)?.doubleValue { diskTotalBytes = v }
        if let v = (dict["netUpBps"] as? NSNumber)?.doubleValue { netUpBps = v }
        if let v = (dict["netDownBps"] as? NSNumber)?.doubleValue { netDownBps = v }
        if let v = (dict["batteryPercent"] as? NSNumber)?.intValue { batteryPercent = v }
        if let v = dict["isCharging"] as? Bool { isCharging = v }
        if let v = (dict["volume"] as? NSNumber)?.doubleValue { volume = v }
        if let v = dict["muted"] as? Bool { muted = v }
        if let v = (dict["brightness"] as? NSNumber)?.doubleValue { brightness = v }
        if let v = dict["activeApp"] as? String { activeApp = v }
        if let v = (dict["uptimeSec"] as? NSNumber)?.intValue { uptimeSec = v }
        if let rawDisplays = dict["displays"] as? [[String: Any]] {
            displays = rawDisplays.compactMap(DesktopDisplayInfo.from(dict:))
        }
        if let rawApps = dict["quickApps"] as? [[String: Any]] {
            quickApps = rawApps.compactMap { item in
                guard let id = item["id"] as? String, let name = item["name"] as? String else { return nil }
                return DesktopQuickApp(id: id, name: name)
            }
        }
    }
}

public enum DesktopMonitorQualityPreset: String, CaseIterable, Identifiable {
    case eco = "eco"
    case balanced = "balanced"
    case hd = "hd"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .eco: return "省流 480p·5fps"
        case .balanced: return "均衡 720p·15fps"
        case .hd: return "高清 1080p·24fps"
        }
    }

    public var maxWidth: Int {
        switch self {
        case .eco: return 640
        case .balanced: return 1280
        case .hd: return 1920
        }
    }

    public var fps: Int {
        switch self {
        case .eco: return 5
        case .balanced: return 15
        case .hd: return 24
        }
    }

    public var quality: Int {
        switch self {
        case .eco: return 55
        case .balanced: return 68
        case .hd: return 78
        }
    }
}

public struct DesktopSyncedLlmConfig: Codable, Equatable {
    public var enabled: Bool
    public var providerId: String
    public var endpoint: String
    public var apiKey: String
    public var model: String
    public var avatarName: String
    public var systemPrompt: String
    public var syncedFromHostName: String
    public var updatedAt: String

    public init(
        enabled: Bool = false,
        providerId: String = "deepseek",
        endpoint: String = "",
        apiKey: String = "",
        model: String = "",
        avatarName: String = "小葫芦",
        systemPrompt: String = "你是糖葫芦智能助手“小葫芦”，性格开朗友好、回答简洁清晰，适合语音对话交流。",
        syncedFromHostName: String = "",
        updatedAt: String = ""
    ) {
        self.enabled = enabled
        self.providerId = providerId
        self.endpoint = endpoint
        self.apiKey = apiKey
        self.model = model
        self.avatarName = avatarName
        self.systemPrompt = systemPrompt
        self.syncedFromHostName = syncedFromHostName
        self.updatedAt = updatedAt
    }

    public var isReadyForChat: Bool {
        let ep = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        let md = model.trimmingCharacters(in: .whitespacesAndNewlines)
        let ak = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        return enabled && !ep.isEmpty && !md.isEmpty && (!ak.isEmpty || providerId == "ollama" || ep.contains("11434"))
    }

    public static func from(dict: [String: Any], hostName: String) -> DesktopSyncedLlmConfig? {
        let enabled = dict["enabled"] as? Bool ?? false
        let providerId = (dict["providerId"] as? String ?? "deepseek").trimmingCharacters(in: .whitespacesAndNewlines)
        let endpoint = (dict["endpoint"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let apiKey = (dict["apiKey"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let model = (dict["model"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let avatarName = (dict["avatarName"] as? String ?? "小葫芦").trimmingCharacters(in: .whitespacesAndNewlines)
        let systemPrompt = (dict["systemPrompt"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let updatedAt = dict["updatedAt"] as? String ?? ""
        return DesktopSyncedLlmConfig(
            enabled: enabled,
            providerId: providerId.isEmpty ? "custom" : providerId,
            endpoint: endpoint,
            apiKey: apiKey,
            model: model,
            avatarName: avatarName.isEmpty ? "小葫芦" : avatarName,
            systemPrompt: systemPrompt.isEmpty
                ? "你是糖葫芦智能助手“小葫芦”，性格开朗友好、回答简洁清晰，适合语音对话交流。"
                : systemPrompt,
            syncedFromHostName: hostName,
            updatedAt: updatedAt
        )
    }
}
