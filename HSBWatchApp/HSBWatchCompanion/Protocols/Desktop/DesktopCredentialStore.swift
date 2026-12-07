//
//  DesktopCredentialStore.swift
//  HSBWatchCompanion
//
//  持久化存储当前 iPhone 客户端唯一 ID 及已信任配对的 macOS/Windows 电脑凭证
//

import Foundation

public struct DesktopPairedRecord: Codable, Equatable {
    public let hostKey: String
    public let hostId: String
    public let deviceName: String
    public let osName: String
    public let host: String
    public let controlPort: UInt16
    public let streamPort: UInt16
    public let deviceToken: String
    public let certSha256Hex: String
    public let pairedAt: Date
}

public final class DesktopCredentialStore {
    public static let shared = DesktopCredentialStore()

    private static let clientIdKey = "HSBDesktopClientUUID_v1"
    private static let recordsKey = "HSBDesktopPairedRecords_v1"

    private init() {}

    public func clientUUID() -> String {
        if let saved = UserDefaults.standard.string(forKey: Self.clientIdKey), !saved.isEmpty {
            return saved
        }
        let fresh = UUID().uuidString
        UserDefaults.standard.set(fresh, forKey: Self.clientIdKey)
        return fresh
    }

    public func keyForHost(hostId: String?, host: String, deviceName: String) -> String {
        if let hid = hostId?.trimmingCharacters(in: .whitespacesAndNewlines), !hid.isEmpty {
            return hid
        }
        let cleanName = deviceName.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleanName.isEmpty ? host : cleanName
    }

    public func record(for key: String) -> DesktopPairedRecord? {
        return loadMap()[key]
    }

    public func hasCredentials(for key: String) -> Bool {
        return record(for: key) != nil
    }

    public func saveRecord(_ rec: DesktopPairedRecord) {
        var map = loadMap()
        map[rec.hostKey] = rec
        saveMap(map)
    }

    public func removeRecord(for key: String) {
        var map = loadMap()
        if map.removeValue(forKey: key) != nil {
            saveMap(map)
        }
    }

    public func allRecords() -> [DesktopPairedRecord] {
        return Array(loadMap().values)
    }

    private func loadMap() -> [String: DesktopPairedRecord] {
        guard let data = UserDefaults.standard.data(forKey: Self.recordsKey),
              let map = try? JSONDecoder().decode([String: DesktopPairedRecord].self, from: data) else {
            return [:]
        }
        return map
    }

    private func saveMap(_ map: [String: DesktopPairedRecord]) {
        if let data = try? JSONEncoder().encode(map) {
            UserDefaults.standard.set(data, forKey: Self.recordsKey)
        }
    }
}
