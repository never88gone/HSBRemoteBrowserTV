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
