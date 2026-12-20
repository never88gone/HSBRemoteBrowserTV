//
//  ModernIPTVRemotePanel.swift
//  HSBWatchCompanion
//

import SwiftUI

public struct ModernIPTVRemotePanel: View {
    public let isConnected: Bool
    public var isWideDuo: Bool = false
    @State private var currentSelectedSource: String = ""
    
    public init(isConnected: Bool, isWideDuo: Bool = false) {
        self.isConnected = isConnected
        self.isWideDuo = isWideDuo
    }
    
    public var body: some View {
        ModernIPTVControlView(
            isConnected: isConnected,
            isWideDuo: isWideDuo,
            onAction: { action in
                handleAction(action)
            },
            onPlayChannel: { name, channelId in
                handlePlayChannel(name: name, channelId: channelId, source: currentSelectedSource)
            },
            onRequestCatalog: { query, group, offset, limit, source, requestId in
                currentSelectedSource = source
                sendScreenPayload([
                    HSBRemotePayloadKeyAction: HSBRemoteSimulateAction.iptvChannels.rawValue,
                    "request": "catalog",
                    "query": query,
                    "group": group,
                    "offset": offset,
                    "limit": limit,
                    "source": source,
                    HSBRemotePayloadKeyRequestId: requestId
                ])
            },
            onFavoriteChange: { channelId, shouldFavorite in
                sendScreenPayload([
                    HSBRemotePayloadKeyAction: shouldFavorite
                        ? HSBRemoteSimulateAction.iptvAddFavorite.rawValue
                        : HSBRemoteSimulateAction.iptvDeleteFavorite.rawValue,
                    HSBRemotePayloadKeyId: channelId
                ])
            },
            onImportSource: { name, url, epgURL, requestId in
                var payload: [String: Any] = [
                    HSBRemotePayloadKeyAction: HSBRemoteSimulateAction.iptvImportSource.rawValue,
                    HSBRemotePayloadKeyName: name,
                    HSBRemotePayloadKeyUrl: url,
                    HSBRemotePayloadKeyRequestId: requestId
                ]
                if let epgURL, !epgURL.isEmpty { payload["epgURL"] = epgURL }
                sendScreenPayload(payload)
            },
            onImportEPG: { sourceName, url, requestId in
                sendScreenPayload([
                    HSBRemotePayloadKeyAction: HSBRemoteSimulateAction.iptvImportEPG.rawValue,
                    HSBRemotePayloadKeyUrl: url,
                    "sourceName": sourceName,
                    HSBRemotePayloadKeyRequestId: requestId
                ])
            },
            onImportFile: { type, name, data, requestId in
                handleImportFile(type: type, name: name, data: data, requestId: requestId)
            },
            onRequestSources: {
                sendScreenAction(.iptvGetSources)
            },
            onDeleteSource: { name in
                sendScreenAction(.iptvDeleteSource, params: [
                    HSBRemotePayloadKeyName: name
                ])
            },
            onRefreshSource: { name, requestId in
                sendScreenAction(.iptvRefreshSource, params: [
                    HSBRemotePayloadKeyName: name,
                    HSBRemotePayloadKeyRequestId: requestId
                ])
            },
            onConfirmSourceRefresh: { requestId, approved in
                sendScreenAction(.iptvRefreshSource, params: [
                    HSBRemotePayloadKeyRequestId: requestId,
                    "confirmRefresh": approved
                ])
            },
            onEPGBindingRequest: { request in
                var payload: [String: Any] = [
                    HSBRemotePayloadKeyAction: HSBRemoteSimulateAction.iptvImportEPG.rawValue,
                    "operation": request.operation,
                    "sourceName": request.sourceName,
                    HSBRemotePayloadKeyRequestId: request.requestID,
                    "query": request.query,
                    "offset": request.offset,
                    "limit": request.limit
                ]
                if let channelID = request.channelID { payload["channelID"] = channelID }
                if let epgChannelID = request.epgChannelID { payload["epgChannelID"] = epgChannelID }
                if let mode = request.mode { payload["mode"] = mode }
                sendScreenPayload(payload)
            },
            onConfirmPlaylistImport: { requestId, approved, includeEPG in
                sendScreenPayload([
                    HSBRemotePayloadKeyAction: HSBRemoteSimulateAction.iptvImportSource.rawValue,
                    HSBRemotePayloadKeyRequestId: requestId,
                    "confirmImport": approved,
                    "includeEPG": includeEPG
                ])
            }
        )
    }
    
    private var isScreenChannelActive: Bool {
        HSBTVOSConnectionManager.shared().isConnected || DualModeRemoteCoordinator.shared.screenClient.hasDirectConnection
    }
    
    private func sendScreenAction(_ action: HSBRemoteSimulateAction, params: [String: Any]? = nil) {
        var payload: [String: Any] = [HSBRemotePayloadKeyAction: action.rawValue]
        if let params {
            for (k, v) in params { payload[k] = v }
        }
        sendScreenPayload(payload)
    }
    
    private func sendScreenPayload(_ payload: [String: Any]) {
        if HSBTVOSConnectionManager.shared().isConnected {
            HSBTVOSConnectionManager.shared().sendPayload(payload)
        } else if DualModeRemoteCoordinator.shared.screenClient.hasDirectConnection {
            DualModeRemoteCoordinator.shared.screenClient.send(command: .raw(payload: payload))
        }
    }
    
    private func handleAction(_ action: HSBRemoteSimulateAction) {
        if isScreenChannelActive {
            sendScreenAction(action)
            return
        }
        switch action {
        case .up:
            DualModeRemoteCoordinator.shared.sendDPad(direction: .up, action: .tap)
        case .down:
            DualModeRemoteCoordinator.shared.sendDPad(direction: .down, action: .tap)
        case .left:
            DualModeRemoteCoordinator.shared.sendDPad(direction: .left, action: .tap)
        case .right:
            DualModeRemoteCoordinator.shared.sendDPad(direction: .right, action: .tap)
        case .select:
            DualModeRemoteCoordinator.shared.sendSelect(action: .tap)
        case .volumeUp:
            DualModeRemoteCoordinator.shared.sendSystemKey(.volumeUp)
        case .volumeDown:
            DualModeRemoteCoordinator.shared.sendSystemKey(.volumeDown)
        case .toggleMute:
            DualModeRemoteCoordinator.shared.sendSystemKey(.mute)
        case .play, .pause:
            DualModeRemoteCoordinator.shared.sendSystemKey(.playPause)
        case .menu:
            DualModeRemoteCoordinator.shared.sendSystemKey(.menu)
        case .channelUp:
            DualModeRemoteCoordinator.shared.sendDPad(direction: .up, action: .tap)
        case .channelDown:
            DualModeRemoteCoordinator.shared.sendDPad(direction: .down, action: .tap)
        default:
            break
        }
    }
    
    private func handlePlayChannel(name: String, channelId: String, source: String) {
        if isScreenChannelActive {
            var payload: [String: Any] = [
                HSBRemotePayloadKeyAction: HSBRemoteSimulateAction.iptvPlayChannel.rawValue,
                HSBRemotePayloadKeyChannel: name,
                HSBRemotePayloadKeyId: channelId
            ]
            if !source.isEmpty {
                payload["source"] = source
            }
            if !channelId.isEmpty && channelId == name && Int(channelId) != nil {
                payload[HSBRemotePayloadKeyDigit] = channelId
            }
            sendScreenPayload(payload)
            return
        }
        let encodedName = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? name
        let url = "thliptv://play?id=\(channelId)&name=\(encodedName)"
        DualModeRemoteCoordinator.shared.launchApp(bundleID: "com.nevergone.huluge.iptv", url: url)
    }
    
    private func handleImportFile(type: String, name: String, data: Data, requestId: String) {
        guard !data.isEmpty else { return }
        let chunkSize = 128 * 1024
        let chunkCount = (data.count + chunkSize - 1) / chunkSize
        Task.detached(priority: .userInitiated) {
            for index in 0..<chunkCount {
                let connected = await MainActor.run {
                    HSBTVOSConnectionManager.shared().isConnected || DualModeRemoteCoordinator.shared.screenClient.hasDirectConnection
                }
                guard connected else {
                    await MainActor.run {
                        NotificationCenter.default.post(
                            name: .HSBIPTVImportResultUpdated,
                            object: nil,
                            userInfo: [
                                HSBRemotePayloadKeyRequestId: requestId,
                                "success": false,
                                HSBRemotePayloadKeyMessage: "文件传输中断：与电视大屏连接已断开。"
                            ]
                        )
                    }
                    return
                }
                let lower = index * chunkSize
                let upper = min(lower + chunkSize, data.count)
                let chunk = data.subdata(in: lower..<upper).base64EncodedString()
                await MainActor.run {
                    let payload: [String: Any] = [
                        HSBRemotePayloadKeyAction: HSBRemoteSimulateAction.iptvFileChunk.rawValue,
                        HSBRemotePayloadKeyRequestId: requestId,
                        "fileType": type,
                        HSBRemotePayloadKeyName: name,
                        "index": index,
                        "chunkCount": chunkCount,
                        "data": chunk
                    ]
                    if HSBTVOSConnectionManager.shared().isConnected {
                        HSBTVOSConnectionManager.shared().sendPayload(payload)
                    } else if DualModeRemoteCoordinator.shared.screenClient.hasDirectConnection {
                        DualModeRemoteCoordinator.shared.screenClient.send(command: .raw(payload: payload))
                    }
                }
                try? await Task.sleep(for: .milliseconds(12))
            }
        }
    }
}

#if DEBUG
#Preview("IPTV 协议绑定控制面板 · iPhone Duo") {
    DuoPreviewContainer(expandedDuo: true) {
        ModernIPTVRemotePanel(isConnected: true, isWideDuo: true)
            .padding(18)
    }
}
#endif
