//
//  ModernRemoteCoordinatorObservable.swift
//  HSBWatchCompanion
//

import SwiftUI
import Combine

@MainActor
final class CoordinatorObservable: ObservableObject, DualModeRemoteCoordinatorDelegate, RemoteTextInputManagerDelegate, HSBBonjourDiscoveryDelegate {
    @Published var state: HSBConnectionState = .disconnected
    @Published var isHSBBrowserConnected: Bool = false
    @Published var isHSBBrowserReconnecting: Bool = false
    @Published var browserDeviceName: String = ""
    @Published var isNativeConnected: Bool = false
    @Published var isTargetMac: Bool = false
    @Published var isTargetDesktopHost: Bool = false
    @Published var targetDesktopOS: String = "desktop"
    @Published var targetDeviceName: String = "Mac"
    @Published var nearbyDiscoveredBrowserTV: String? = nil
    
    private let coordinator: DualModeRemoteCoordinator
    private let bonjourDiscovery = HSBBonjourDiscovery()
    
    init(coordinator: DualModeRemoteCoordinator) {
        self.coordinator = coordinator
        coordinator.delegate = self
        
        syncStates()
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleTVOSConnectionNotification(_:)),
            name: .HSBTVOSConnectionState,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleConnectionStateNotification(_:)),
            name: Notification.Name("HSBConnectionStateDidChangeNotification"),
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleRefreshScreenChannelNotification),
            name: Notification.Name("HSBRefreshScreenChannelNotification"),
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDisconnectScreenChannelNotification),
            name: Notification.Name("HSBDisconnectScreenChannelNotification"),
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleForgetScreenChannelNotification),
            name: Notification.Name("HSBForgetScreenChannelNotification"),
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAirPlayRouteChangeNotification),
            name: MacMediaCommandDispatcher.airPlayRouteChangeNotification,
            object: nil
        )
        
        bonjourDiscovery.delegate = self
        bonjourDiscovery.startDiscovery()
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
        bonjourDiscovery.delegate = nil
        bonjourDiscovery.cancelDiscoverySync()
    }
    
    /// 统一从协调器与各协议客户端聚合同步发布状态，杜绝各回调之间判断逻辑不一致
    private func syncStates(overrideState: HSBConnectionState? = nil) {
        self.state = overrideState ?? coordinator.currentState
        self.isTargetDesktopHost = coordinator.isCurrentTargetDesktopHost
        self.targetDesktopOS = coordinator.currentTargetDesktopOS
        self.isTargetMac = coordinator.isCurrentTargetMac && !coordinator.isCurrentTargetDesktopHost
        
        if !coordinator.currentTargetDeviceName.isEmpty {
            self.targetDeviceName = coordinator.currentTargetDeviceName
        } else {
            self.targetDeviceName = coordinator.isCurrentTargetDesktopHost ? "电脑桌面" : "Mac"
        }
        
        if coordinator.isCurrentTargetDesktopHost {
            self.isHSBBrowserConnected = false
            self.isHSBBrowserReconnecting = false
            self.browserDeviceName = ""
            self.isNativeConnected = coordinator.desktopClient.isConnected
        } else if coordinator.isCurrentTargetMac {
            self.isHSBBrowserConnected = false
            self.isHSBBrowserReconnecting = false
            self.browserDeviceName = ""
            self.isNativeConnected = MacMediaCommandDispatcher.isConnectedToTarget(deviceName: coordinator.currentTargetDeviceName)
        } else {
            let legacyMgr = HSBTVOSConnectionManager.shared()
            let screenActive = coordinator.isActiveTargetScreenConnected
            self.isHSBBrowserConnected = screenActive
            self.isHSBBrowserReconnecting = !screenActive && legacyMgr.isReconnecting
            self.browserDeviceName = screenActive ? (legacyMgr.deviceName ?? coordinator.screenClient.currentDeviceName ?? "") : ""
            
            if coordinator.isCurrentTargetNativeAndroidTV {
                self.isNativeConnected = coordinator.androidClient.isConnected
            } else if coordinator.isCurrentTargetAndroidTV {
                self.isNativeConnected = false
            } else {
                self.isNativeConnected = coordinator.nativeClient.isConnected
            }
        }
    }
    
    @objc private func handleConnectionStateNotification(_ note: Notification) {
        let notifiedState = note.userInfo?["state"] as? HSBConnectionState
        DispatchQueue.main.async {
            self.syncStates(overrideState: notifiedState)
        }
    }
    
    @objc private func handleTVOSConnectionNotification(_ note: Notification) {
        DispatchQueue.main.async {
            self.syncStates()
        }
    }
    
    func coordinator(_ coordinator: DualModeRemoteCoordinator, didChangeState state: HSBConnectionState) {
        DispatchQueue.main.async {
            self.syncStates(overrideState: state)
        }
    }
    
    // MARK: - HSBBonjourDiscoveryDelegate (局域网大屏在线状态感知)
    
    nonisolated func bonjourDiscovery(_ discovery: HSBBonjourDiscovery, didFind device: HSBDiscoveredDevice) {
        Task { @MainActor in
            self.nearbyDiscoveredBrowserTV = device.name
            guard !self.coordinator.isCurrentTargetDesktopHost, !self.coordinator.isCurrentTargetMac else {
                return
            }
            let legacyMgr = HSBTVOSConnectionManager.shared()
            if !legacyMgr.isConnected && !legacyMgr.isReconnecting {
                let records = HSBTVOSConnectionManager.pairedTVRecords()
                if !records.isEmpty {
                    let matchedRecord = records.reversed().first(where: { rec in
                        let recTVID = rec["tvID"] ?? ""
                        let recName = rec["name"] ?? ""
                        if !recTVID.isEmpty && recTVID == device.id { return true }
                        return !recName.isEmpty && recName.caseInsensitiveCompare(device.name) == .orderedSame
                    })
                    guard let matched = matchedRecord else { return }
                    let targetName = self.coordinator.currentTargetDeviceName
                    if !targetName.isEmpty &&
                       targetName.caseInsensitiveCompare(device.name) != .orderedSame &&
                       !targetName.lowercased().contains(device.name.lowercased()) {
                        return
                    }
                    if case .service(let name, let type, let domain, _) = device.endpoint {
                        let cEndpoint = nw_endpoint_create_bonjour_service(name, type, domain)
                        legacyMgr.connect(to: cEndpoint, deviceName: device.name, tvID: matched["tvID"])
                    }
                }
            }
        }
    }
    
    nonisolated func bonjourDiscovery(_ discovery: HSBBonjourDiscovery, didLose device: HSBDiscoveredDevice) {
        Task { @MainActor in
            if self.nearbyDiscoveredBrowserTV == device.name {
                self.nearbyDiscoveredBrowserTV = nil
            }
        }
    }
    
    // MARK: - Screen Channel Controls (大屏状态控制核心操作)
    
    /// 刷新并测试当前大屏通道
    func refreshBrowserChannel() {
        let legacyMgr = HSBTVOSConnectionManager.shared()
        if legacyMgr.isConnected {
            legacyMgr.handleAppWillEnterForeground()
        } else {
            legacyMgr.triggerImmediateReconnect()
        }
    }
    
    /// 主动断开大屏应用连接
    func disconnectBrowserChannel() {
        HSBTVOSConnectionManager.shared().disconnect()
        coordinator.screenClient.disconnect()
        self.isHSBBrowserConnected = false
        self.isHSBBrowserReconnecting = false
        self.browserDeviceName = ""
    }
    
    /// 清除配对记录并准备重新扫码
    func forgetPairedBrowserAndRescan() {
        let legacyMgr = HSBTVOSConnectionManager.shared()
        legacyMgr.clearPairedTVRecords()
        coordinator.screenClient.disconnect()
        self.isHSBBrowserConnected = false
        self.isHSBBrowserReconnecting = false
        self.browserDeviceName = ""
        NotificationCenter.default.post(name: Notification.Name("HSBOpenQRCodeScannerNotification"), object: nil)
    }
    
    @objc private func handleRefreshScreenChannelNotification() {
        Task { @MainActor in
            self.refreshBrowserChannel()
        }
    }
    
    @objc private func handleDisconnectScreenChannelNotification() {
        Task { @MainActor in
            self.disconnectBrowserChannel()
        }
    }
    
    @objc private func handleForgetScreenChannelNotification() {
        Task { @MainActor in
            self.forgetPairedBrowserAndRescan()
        }
    }
    
    @objc private func handleAirPlayRouteChangeNotification() {
        Task { @MainActor in
            guard self.coordinator.isCurrentTargetMac else { return }
            self.syncStates()
        }
    }
    
    func coordinator(_ coordinator: DualModeRemoteCoordinator, didReceiveScreenMessage message: [String: Any]) {
        // 接收消息处理
    }
    
    func textInputManager(_ manager: RemoteTextInputManager, didProduceRTIPayload data: Data) {
        // Native RTI 同步
    }
    
    func textInputManager(_ manager: RemoteTextInputManager, didFallbackToScript script: String) {
        coordinator.executeJavaScript(script, completion: nil)
    }
}

extension Color {
    /// 糖葫芦官方新版图标同源朱砂红 (#E02438)
    public static let tanghuluAccentRed = Color(red: 224.0 / 255.0, green: 36.0 / 255.0, blue: 56.0 / 255.0)
    /// 兼容旧命名，映射至新版朱砂红
    public static let tanghuluBrandBlue = tanghuluAccentRed
    
    /// 深炭黑沉浸背景渐变
    public static let auroraBackgroundGradient = LinearGradient(
        gradient: Gradient(colors: [
            Color(red: 37.0 / 255.0, green: 38.0 / 255.0, blue: 43.0 / 255.0),
            Color(red: 28.0 / 255.0, green: 29.0 / 255.0, blue: 33.0 / 255.0),
            Color(red: 20.0 / 255.0, green: 20.0 / 255.0, blue: 22.0 / 255.0)
        ]),
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}
