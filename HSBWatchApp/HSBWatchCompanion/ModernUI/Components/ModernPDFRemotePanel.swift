//
//  ModernPDFRemotePanel.swift
//  HSBWatchCompanion
//

import SwiftUI

public struct ModernPDFRemotePanel: View {
    public var isConnected: Bool?
    public var isWideDuo: Bool = false
    
    public init(isConnected: Bool? = nil, isWideDuo: Bool = false) {
        self.isConnected = isConnected
        self.isWideDuo = isWideDuo
    }
    
    public var body: some View {
        let resolvedConnected = isConnected ?? DualModeRemoteCoordinator.shared.isActiveTargetScreenConnected
        ModernPDFControlView(
            isConnected: resolvedConnected,
            isWideDuo: isWideDuo,
            onPageChange: { isNext in
                let coord = DualModeRemoteCoordinator.shared
                if coord.isCurrentTargetDesktopHost {
                    coord.desktopClient.sendKey(isNext ? "right" : "left")
                } else if HSBTVOSConnectionManager.shared().isConnected {
                    HSBTVOSConnectionManager.shared().sendSimulateAction(isNext ? .right : .left)
                } else if coord.screenClient.hasDirectConnection {
                    coord.screenClient.send(command: .button(action: isNext ? "right" : "left"))
                } else {
                    coord.sendDPad(direction: isNext ? .right : .left, action: .tap)
                }
            },
            onJumpPage: { isFirst in
                let coord = DualModeRemoteCoordinator.shared
                if coord.isCurrentTargetDesktopHost {
                    coord.desktopClient.sendKey(isFirst ? "home" : "end")
                } else {
                    // 绝不将首尾页跳转错映射为 tvOS Home/Menu（否则会退出 App 或退出 PDF 页）
                    sendPDFScreenPayload([
                        HSBRemotePayloadKeyAction: HSBRemoteSimulateAction.pdfDraw.rawValue,
                        HSBRemotePayloadKeyType: isFirst ? "first_page" : "last_page"
                    ])
                }
            },
            onDrawAction: { type, point, color, width, isLaser in
                sendPDFScreenPayload([
                    HSBRemotePayloadKeyAction: HSBRemoteSimulateAction.pdfDraw.rawValue,
                    HSBRemotePayloadKeyType: type,
                    HSBRemotePayloadKeyX: Double(point.x),
                    HSBRemotePayloadKeyY: Double(point.y),
                    HSBRemotePayloadKeyColor: color,
                    HSBRemotePayloadKeyWidth: Double(width),
                    "mode": isLaser ? "laser" : "pen"
                ])
            },
            onClear: {
                sendPDFScreenPayload([
                    HSBRemotePayloadKeyAction: HSBRemoteSimulateAction.pdfDraw.rawValue,
                    HSBRemotePayloadKeyType: HSBRemoteDrawTypeClear
                ])
            },
            onUndo: {
                sendPDFScreenPayload([
                    HSBRemotePayloadKeyAction: HSBRemoteSimulateAction.pdfDraw.rawValue,
                    HSBRemotePayloadKeyType: HSBRemoteDrawTypeUndo
                ])
            }
        )
    }
    
    private func sendPDFScreenPayload(_ payload: [String: Any]) {
        if HSBTVOSConnectionManager.shared().isConnected {
            HSBTVOSConnectionManager.shared().sendPayload(payload)
        } else if DualModeRemoteCoordinator.shared.screenClient.hasDirectConnection {
            DualModeRemoteCoordinator.shared.screenClient.send(command: .raw(payload: payload))
        }
    }
}

#if DEBUG
#Preview("PDF 远程协同主面板 · iPhone Duo") {
    DuoPreviewContainer(expandedDuo: true) {
        ModernPDFRemotePanel(isWideDuo: true)
            .padding(18)
    }
}
#endif
