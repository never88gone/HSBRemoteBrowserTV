//
//  DualModeRemoteCoordinator.swift
//  HSBWatchCompanion
//

import Foundation
import CoreGraphics
import Network

@MainActor
public final class DualModeRemoteCoordinator: NSObject, DualModeRemoteCoordinatorProtocol {
    public static let shared = DualModeRemoteCoordinator()
    
    public weak var delegate: DualModeRemoteCoordinatorDelegate?
    
    public let screenClient = HSBBrowserProtocolClient()
    public let nativeClient = AppleTVNativeClient()
    public let androidClient = AndroidTVNativeClient()
    public let desktopClient = DesktopHostClient()
    public let stateMachine = HSBConnectionStateMachine()
    public private(set) lazy var router = RemoteCommandRouter(coordinator: self)
    
    // 纯原生通道单连接模式 (Single Unified Native Connection)
    public var currentMode: HSBRemoteMode = .nativeOnly
    
    // 当前目标设备类型与上下文
    public var isCurrentTargetMac: Bool = false
    public var isCurrentTargetDesktopHost: Bool = false
    public var currentTargetDesktopOS: String = "desktop"
    public var isCurrentTargetAndroidTV: Bool = false
    public var isCurrentTargetNativeAndroidTV: Bool = false
    public var currentTargetDeviceName: String = ""
    public var currentTargetHost: String = ""
    
    public var isAnyNativeConnected: Bool {
        return nativeClient.isConnected || androidClient.isConnected || desktopClient.isConnected
    }
    
    public var isAnyNativePairing: Bool {
        return nativeClient.isPairing || androidClient.isPairing || desktopClient.isPairing
    }
    
    public var isAnyNativeConnecting: Bool {
        return nativeClient.isConnecting || androidClient.isConnecting || desktopClient.isConnecting
    }
    
    private var isSwitchingTarget: Bool = false
    
    /// 判断旧 56789 大屏连接是否确实对应指定的目标设备
    public func isMatchingLegacyScreenTarget(name: String, host: String) -> Bool {
        guard !isCurrentTargetMac, !isCurrentTargetDesktopHost else { return false }
        let legacyMgr = HSBTVOSConnectionManager.shared()
        guard legacyMgr.isConnected else { return false }
        let cleanLegacyName = (legacyMgr.deviceName ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let cleanTargetName = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !cleanLegacyName.isEmpty && !cleanTargetName.isEmpty {
            if cleanLegacyName == cleanTargetName || cleanLegacyName.contains(cleanTargetName) || cleanTargetName.contains(cleanLegacyName) {
                return true
            }
        }
        if let ep = legacyMgr.currentEndpoint, !host.isEmpty {
            if nw_endpoint_get_type(ep) == nw_endpoint_type_host {
                let epHost = String(cString: nw_endpoint_get_hostname(ep))
                if epHost == host { return true }
            }
        }
        return cleanTargetName.isEmpty && host.isEmpty
    }
    
    /// 当前目标（非桌面/非Mac）的大屏 56789 通道是否确实连通
    public var isActiveTargetScreenConnected: Bool {
        guard !isCurrentTargetMac, !isCurrentTargetDesktopHost else { return false }
        if screenClient.hasDirectConnection {
            return true
        }
        return isMatchingLegacyScreenTarget(name: currentTargetDeviceName, host: currentTargetHost)
    }
    
    /// 当前是否正在进行或已建立大屏 56789 通道（扫码配对握手/重连期间禁止被后台缓存电视抢占）
    public var isScreenPairingOrConnected: Bool {
        guard !isCurrentTargetMac, !isCurrentTargetDesktopHost else { return false }
        let legacyMgr = HSBTVOSConnectionManager.shared()
        return isActiveTargetScreenConnected || legacyMgr.isConnected || legacyMgr.isPairingInProgress || legacyMgr.isReconnecting
    }
    
    /// 统一精准判断当前是否已经连上指定设备
    public func isConnected(to device: HSBDiscoveredAppleTV) -> Bool {
        if device.isDesktopHost {
            return isCurrentTargetDesktopHost &&
                   desktopClient.isConnected &&
                   desktopClient.currentHost == device.host
        }
        if device.isMacDevice {
            return isCurrentTargetMac &&
                   !isCurrentTargetDesktopHost &&
                   MacMediaCommandDispatcher.isConnectedToTarget(deviceName: device.name)
        }
        if device.isNativeAndroidTV {
            return isCurrentTargetNativeAndroidTV &&
                   !isCurrentTargetDesktopHost &&
                   !isCurrentTargetMac &&
                   androidClient.isConnected &&
                   androidClient.currentHost == device.host
        }
        if device.isAndroidTV {
            return isCurrentTargetAndroidTV &&
                   !isCurrentTargetNativeAndroidTV &&
                   !isCurrentTargetDesktopHost &&
                   !isCurrentTargetMac &&
                   (screenClient.hasDirectConnection || isMatchingLegacyScreenTarget(name: device.name, host: device.host))
        }
        return !isCurrentTargetDesktopHost &&
               !isCurrentTargetMac &&
               !isCurrentTargetAndroidTV &&
               nativeClient.isConnected &&
               nativeClient.currentHost == device.host
    }
    
    private func disconnectStaleChannels(
        disconnectDesktop: Bool,
        disconnectAppleNative: Bool,
        disconnectAndroidNative: Bool,
        disconnectScreen: Bool,
        nextTargetName: String = "",
        nextTargetHost: String = ""
    ) {
        isSwitchingTarget = true
        defer { isSwitchingTarget = false }
        
        HSBAppleTVDiscovery.shared.removeObserver(observerId: "coordinator")
        HSBAppleTVDiscovery.shared.removeObserver(observerId: "remoteContainer")
        
        if disconnectDesktop && (desktopClient.isConnected || desktopClient.isPairing || desktopClient.currentHost != nil) {
            desktopClient.disconnect(userInitiated: true)
        }
        if disconnectAppleNative && (nativeClient.isConnected || nativeClient.isPairing || nativeClient.currentHost != nil) {
            nativeClient.disconnect(userInitiated: true)
        }
        if disconnectAndroidNative && (androidClient.isConnected || androidClient.isPairing || androidClient.currentHost != nil) {
            androidClient.disconnect(userInitiated: true)
        }
        if disconnectScreen {
            screenClient.disconnect()
            let legacyMgr = HSBTVOSConnectionManager.shared()
            if legacyMgr.isConnected || legacyMgr.isReconnecting {
                let matchesNext = !nextTargetHost.isEmpty && isMatchingLegacyScreenTarget(name: nextTargetName, host: nextTargetHost)
                if !matchesNext {
                    legacyMgr.disconnect()
                }
            }
        }
    }
    
    public func setCurrentTarget(device: HSBDiscoveredAppleTV) {
        let hostChanged = !currentTargetHost.isEmpty && currentTargetHost != device.host
        
        if device.isDesktopHost {
            disconnectStaleChannels(
                disconnectDesktop: desktopClient.isConnected && desktopClient.currentHost != device.host,
                disconnectAppleNative: true,
                disconnectAndroidNative: true,
                disconnectScreen: true
            )
            self.isCurrentTargetDesktopHost = true
            self.currentTargetDesktopOS = device.desktopOS ?? "desktop"
            self.isCurrentTargetMac = false
            self.isCurrentTargetAndroidTV = false
            self.isCurrentTargetNativeAndroidTV = false
            self.currentTargetDeviceName = device.name
            self.currentTargetHost = device.host
            self.currentMode = .nativeOnly
            self.stateMachine.handle(event: .requestConnect(deviceName: device.name, mode: .nativeOnly))
        } else if device.isMacDevice {
            disconnectStaleChannels(
                disconnectDesktop: true,
                disconnectAppleNative: true,
                disconnectAndroidNative: true,
                disconnectScreen: true
            )
            self.isCurrentTargetDesktopHost = false
            self.currentTargetDesktopOS = "desktop"
            self.isCurrentTargetMac = true
            self.isCurrentTargetAndroidTV = false
            self.isCurrentTargetNativeAndroidTV = false
            self.currentTargetDeviceName = device.name
            self.currentTargetHost = device.host
            MacMediaCommandDispatcher.currentTargetHost = device.host
            MacMediaCommandDispatcher.currentTargetDeviceName = device.name
            MacMediaCommandDispatcher.setupRouteObserverIfNeeded()
            self.currentMode = .nativeOnly
            
            // 真实校验：只有当前系统音频路由确实输出到该 Mac 时才为 ready，否则为等待隔空投送状态
            let isRouted = MacMediaCommandDispatcher.isConnectedToTarget(deviceName: device.name)
            if isRouted {
                self.stateMachine.handle(event: .socketConnected(deviceName: device.name, mode: .nativeOnly))
                NotificationCenter.default.post(
                    name: Notification.Name("HSBConnectionStateDidChangeNotification"),
                    object: self,
                    userInfo: ["state": HSBConnectionState.ready(deviceName: device.name, mode: .nativeOnly)]
                )
            } else {
                self.stateMachine.handle(event: .requestDisconnect(reason: "Waiting for AirPlay connection"))
                NotificationCenter.default.post(
                    name: Notification.Name("HSBConnectionStateDidChangeNotification"),
                    object: self,
                    userInfo: ["state": HSBConnectionState.disconnected]
                )
            }
        } else if device.isNativeAndroidTV {
            disconnectStaleChannels(
                disconnectDesktop: true,
                disconnectAppleNative: true,
                disconnectAndroidNative: androidClient.isConnected && androidClient.currentHost != device.host,
                disconnectScreen: hostChanged || !device.isBrowserApp,
                nextTargetName: device.name,
                nextTargetHost: device.host
            )
            self.isCurrentTargetDesktopHost = false
            self.currentTargetDesktopOS = "desktop"
            self.isCurrentTargetMac = false
            self.isCurrentTargetAndroidTV = true
            self.isCurrentTargetNativeAndroidTV = true
            self.currentTargetDeviceName = device.name
            self.currentTargetHost = device.host
            self.currentMode = device.isBrowserApp ? .dual : .nativeOnly
            self.stateMachine.handle(event: .requestConnect(deviceName: device.name, mode: self.currentMode))
        } else if device.isAndroidTV {
            disconnectStaleChannels(
                disconnectDesktop: true,
                disconnectAppleNative: true,
                disconnectAndroidNative: true,
                disconnectScreen: hostChanged,
                nextTargetName: device.name,
                nextTargetHost: device.host
            )
            self.isCurrentTargetDesktopHost = false
            self.currentTargetDesktopOS = "desktop"
            self.isCurrentTargetMac = false
            self.isCurrentTargetAndroidTV = true
            self.isCurrentTargetNativeAndroidTV = false
            self.currentTargetDeviceName = device.name
            self.currentTargetHost = device.host
            self.currentMode = .screenOnly
            self.stateMachine.handle(event: .requestConnect(deviceName: device.name, mode: .screenOnly))
        } else {
            disconnectStaleChannels(
                disconnectDesktop: true,
                disconnectAppleNative: nativeClient.isConnected && nativeClient.currentHost != device.host,
                disconnectAndroidNative: true,
                disconnectScreen: hostChanged,
                nextTargetName: device.name,
                nextTargetHost: device.host
            )
            self.isCurrentTargetDesktopHost = false
            self.currentTargetDesktopOS = "desktop"
            self.isCurrentTargetMac = false
            self.isCurrentTargetAndroidTV = false
            self.isCurrentTargetNativeAndroidTV = false
            self.currentTargetDeviceName = device.name
            self.currentTargetHost = device.host
            self.currentMode = device.isBrowserApp ? .dual : .nativeOnly
            self.stateMachine.handle(event: .requestConnect(deviceName: device.name, mode: self.currentMode))
        }
    }
    
    public var currentState: HSBConnectionState {
        return stateMachine.currentState
    }
    
    private var pendingPINCompletion: ((String) -> Void)?
    private var pendingPINDeviceName: String?
    private var pendingPINIsAndroidTV: Bool = false
    private var pendingPINIsDesktopHost: Bool = false
    
    public override init() {
        super.init()
        screenClient.delegate = self
        nativeClient.delegate = self
        androidClient.delegate = self
        desktopClient.delegate = self
        stateMachine.delegate = self
        
        setupUnifiedConnectionObserver()
    }
    
    // MARK: - Unified Connection Lifecycle & Bonding
    private func setupUnifiedConnectionObserver() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleUnifiedConnectionStateChanged(_:)),
            name: .HSBTVOSConnectionState,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAirPlayRouteChangeNotification),
            name: MacMediaCommandDispatcher.airPlayRouteChangeNotification,
            object: nil
        )
        
        let legacyMgr = HSBTVOSConnectionManager.shared()
        if legacyMgr.isConnected {
            let deviceName = legacyMgr.deviceName ?? "Apple TV"
            self.stateMachine.handle(event: .requestConnect(deviceName: deviceName, mode: self.currentMode))
            self.stateMachine.handle(event: .socketConnected(deviceName: deviceName, mode: self.currentMode))
        }
    }
    
    @objc private func handleUnifiedConnectionStateChanged(_ note: Notification) {
        guard !isCurrentTargetMac, !isCurrentTargetDesktopHost, !isSwitchingTarget else {
            return
        }
        let legacyMgr = HSBTVOSConnectionManager.shared()
        let deviceName = legacyMgr.deviceName ?? (currentTargetDeviceName.isEmpty ? "TV" : currentTargetDeviceName)
        
        if legacyMgr.isConnected {
            // 若当前已锁定其它明确不同的设备目标且正在尝试或已连通该目标，不让旧 56789 后台重连反客为主
            if !currentTargetHost.isEmpty && !isMatchingLegacyScreenTarget(name: currentTargetDeviceName, host: currentTargetHost) {
                return
            }
            let connectedPlatform = ((note.userInfo?["platform"] as? String) ?? legacyMgr.connectedPlatform ?? "").lowercased()
            let isAndroidScreen = connectedPlatform == "android" || connectedPlatform == "android_tv"
            if isAndroidScreen {
                self.isCurrentTargetAndroidTV = true
                if !androidClient.isConnected {
                    self.isCurrentTargetNativeAndroidTV = false
                }
            }
            if isAnyNativeConnected {
                self.currentMode = .dual
            } else if self.isCurrentTargetAndroidTV && !self.isCurrentTargetNativeAndroidTV {
                self.currentMode = .screenOnly
            } else if isAndroidScreen {
                self.currentMode = .screenOnly
            } else {
                self.currentMode = .dual
            }
            self.stateMachine.handle(event: .socketConnected(deviceName: deviceName, mode: self.currentMode))
            
            // 自动并发连接/唤醒 Native 系统通道（严格区分平台：Android TV 浏览器不误敲 Apple TV 49152 端口）
            if !self.isAnyNativeConnected {
                var host = currentTargetHost.isEmpty ? "" : currentTargetHost
                if let ep = legacyMgr.currentEndpoint {
                    if nw_endpoint_get_type(ep) == nw_endpoint_type_host {
                        host = String(cString: nw_endpoint_get_hostname(ep))
                    } else if nw_endpoint_get_type(ep) == nw_endpoint_type_bonjour_service && host.isEmpty {
                        host = "\(String(cString: nw_endpoint_get_bonjour_service_name(ep))).local"
                    }
                }
                if !host.isEmpty {
                    if self.isCurrentTargetNativeAndroidTV {
                        self.connectToAndroidNative(host: host, deviceName: deviceName)
                    } else if !self.isCurrentTargetAndroidTV && !isAndroidScreen {
                        self.connectToNative(host: host, deviceName: deviceName)
                    }
                }
            }
        } else {
            if currentMode == .screenOnly || !isAnyNativeConnected {
                self.stateMachine.handle(event: .requestDisconnect(reason: "Unified display disconnected"))
            }
        }
    }
    
    @objc private func handleAirPlayRouteChangeNotification() {
        guard isCurrentTargetMac else { return }
        let isConnected = MacMediaCommandDispatcher.isConnectedToTarget(deviceName: currentTargetDeviceName)
        NSLog("[DualMode] AirPlay route update for Mac: isConnected=%d", isConnected ? 1 : 0)
        if isConnected {
            self.stateMachine.handle(event: .socketConnected(deviceName: currentTargetDeviceName, mode: .nativeOnly))
            NotificationCenter.default.post(
                name: Notification.Name("HSBConnectionStateDidChangeNotification"),
                object: self,
                userInfo: ["state": HSBConnectionState.ready(deviceName: currentTargetDeviceName, mode: .nativeOnly)]
            )
        } else {
            self.stateMachine.handle(event: .requestDisconnect(reason: "AirPlay disconnected"))
            NotificationCenter.default.post(
                name: Notification.Name("HSBConnectionStateDidChangeNotification"),
                object: self,
                userInfo: ["state": HSBConnectionState.disconnected]
            )
        }
    }
    
    /// 统一连接入口：单次触发，双模静默聚合
    public func unifiedConnect(endpoint: nw_endpoint_t, deviceName: String) {
        let legacyMgr = HSBTVOSConnectionManager.shared()
        legacyMgr.connect(to: endpoint, deviceName: deviceName)
        
        var host = "apple-tv.local"
        var port: UInt16 = 49152
        if nw_endpoint_get_type(endpoint) == nw_endpoint_type_host {
            host = String(cString: nw_endpoint_get_hostname(endpoint))
            let p = nw_endpoint_get_port(endpoint)
            if p > 0 { port = p }
        } else if nw_endpoint_get_type(endpoint) == nw_endpoint_type_bonjour_service {
            host = "\(String(cString: nw_endpoint_get_bonjour_service_name(endpoint))).local"
        }
        connectToNative(host: host, deviceName: deviceName, port: port)
    }
    
    public func connectToScreen(endpoint: nw_endpoint_t, deviceName: String) {
        stateMachine.handle(event: .requestConnect(deviceName: deviceName, mode: currentMode))
        screenClient.connect(to: endpoint, deviceName: deviceName)
    }
    
    public func connectToNative(host: String, deviceName: String, port: UInt16 = 49152) {
        nativeClient.connect(host: host, deviceName: deviceName, port: port)
    }
    
    public func connectToAndroidNative(host: String, deviceName: String, port: UInt16 = 6466) {
        androidClient.connect(host: host, deviceName: deviceName, port: port)
    }
    
    public func connectToDesktopHost(
        host: String,
        controlPort: UInt16 = HSBRemoteConstants.desktopDefaultControlPort,
        streamPort: UInt16 = HSBRemoteConstants.desktopDefaultStreamPort,
        deviceName: String,
        osName: String = "desktop",
        hostId: String? = nil,
        qrPIN: String? = nil,
        expectedFingerprint: String? = nil
    ) {
        disconnectStaleChannels(
            disconnectDesktop: desktopClient.isConnected && desktopClient.currentHost != host,
            disconnectAppleNative: true,
            disconnectAndroidNative: true,
            disconnectScreen: true
        )
        self.isCurrentTargetDesktopHost = true
        self.isCurrentTargetMac = false
        self.isCurrentTargetAndroidTV = false
        self.isCurrentTargetNativeAndroidTV = false
        self.currentTargetDeviceName = deviceName
        self.currentTargetHost = host
        self.currentTargetDesktopOS = osName
        self.currentMode = .nativeOnly
        self.stateMachine.handle(event: .requestConnect(deviceName: deviceName, mode: .nativeOnly))
        desktopClient.connect(
            host: host,
            controlPort: controlPort,
            streamPort: streamPort,
            deviceName: deviceName,
            osName: osName,
            hostId: hostId,
            qrPIN: qrPIN,
            expectedFingerprint: expectedFingerprint
        )
    }
    
    public func handleScannedPairingURL(_ url: URL) {
        guard url.scheme?.lowercased() == "hsbremote" else { return }
        if url.host?.lowercased() == "desktop" {
            let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
            let items = comps?.queryItems ?? []
            func q(_ k: String) -> String? { items.first(where: { $0.name == k })?.value }
            guard let host = q("host"), !host.isEmpty else { return }
            let port = UInt16(q("port") ?? "") ?? HSBRemoteConstants.desktopDefaultControlPort
            let sPort = UInt16(q("streamPort") ?? "") ?? HSBRemoteConstants.desktopDefaultStreamPort
            let name = q("name") ?? "电脑桌面"
            let os = q("os") ?? "desktop"
            let hostId = q("id")
            let pin = q("pin")
            let fp = q("fp")
            connectToDesktopHost(
                host: host,
                controlPort: port,
                streamPort: sPort,
                deviceName: name,
                osName: os,
                hostId: hostId,
                qrPIN: pin,
                expectedFingerprint: fp
            )
            NotificationCenter.default.post(
                name: Notification.Name("HSBDesktopQRConnectedNotification"),
                object: self,
                userInfo: ["name": name, "host": host]
            )
            return
        }
        let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let items = comps?.queryItems ?? []
        let scannedHost = items.first(where: { $0.name == "host" })?.value ?? ""
        let scannedName = items.first(where: { $0.name == "name" })?.value ?? ""
        let scannedPlatform = (items.first(where: { $0.name == "platform" })?.value ?? "").lowercased()
        let matchedDiscovered = HSBAppleTVDiscovery.shared.discoveredDevices.first(where: {
            !$0.isDesktopHost && !$0.isMacDevice && !scannedHost.isEmpty && $0.host == scannedHost
        })
        let isScannedAndroidTV = scannedPlatform == "android"
            || scannedPlatform == "android_tv"
            || (matchedDiscovered?.isAndroidTV == true)
            || scannedName.lowercased().contains("android")
        let isScannedNativeAndroidTV = isScannedAndroidTV && (matchedDiscovered?.isNativeAndroidTV == true)
        
        disconnectStaleChannels(
            disconnectDesktop: true,
            disconnectAppleNative: isScannedAndroidTV || (!scannedHost.isEmpty && nativeClient.currentHost != scannedHost),
            disconnectAndroidNative: !isScannedAndroidTV || (!scannedHost.isEmpty && androidClient.currentHost != scannedHost),
            disconnectScreen: true,
            nextTargetName: scannedName,
            nextTargetHost: scannedHost
        )
        self.isCurrentTargetDesktopHost = false
        self.isCurrentTargetMac = false
        self.isCurrentTargetAndroidTV = isScannedAndroidTV
        self.isCurrentTargetNativeAndroidTV = isScannedNativeAndroidTV
        self.currentMode = isScannedAndroidTV ? (isScannedNativeAndroidTV ? .dual : .screenOnly) : .dual
        if !scannedHost.isEmpty {
            self.currentTargetHost = scannedHost
        }
        if !scannedName.isEmpty {
            self.currentTargetDeviceName = scannedName
        }
        HSBTVOSConnectionManager.shared().connect(toPairingURL: url)
    }
    
    // MARK: - Auto Discovery & Quick Reconnect
    @MainActor
    public func startAutoDiscoveryAndConnect() {
        guard !isCurrentTargetMac, !isCurrentTargetDesktopHost else {
            return
        }
        guard !isAnyNativeConnected, !isAnyNativePairing, !isAnyNativeConnecting else {
            return
        }
        guard !isScreenPairingOrConnected else {
            NSLog("[DualMode] Active screen channel locked on %@ (%@); skipping unrelated LAN TV auto-connect.", currentTargetDeviceName, currentTargetHost)
            return
        }
        
        // 1. 如果有上次成功连接的 IP 与名字，且已有配对凭据，先尝试快速重连
        if let lastHost = UserDefaults.standard.string(forKey: "HSBLastConnectedTVHost"),
           let lastName = UserDefaults.standard.string(forKey: "HSBLastConnectedTVName") {
            let lastIsAndroid = UserDefaults.standard.bool(forKey: "HSBLastConnectedTVIsAndroid")
            let cachedPort = UInt16(UserDefaults.standard.integer(forKey: "HSBLastConnectedTVPort"))
            if lastIsAndroid, androidClient.certificateManager.isPaired(deviceKey: lastName) {
                NSLog("[DualMode] Quick reconnecting to cached Android TV: %@ at %@", lastName, lastHost)
                currentTargetDeviceName = lastName
                currentTargetHost = lastHost
                isCurrentTargetAndroidTV = true
                isCurrentTargetNativeAndroidTV = true
                let p = cachedPort > 0 ? cachedPort : HSBRemoteConstants.androidTVDefaultPort
                connectToAndroidNative(host: lastHost, deviceName: lastName, port: p)
            } else if !lastIsAndroid, nativeClient.credentialStore.hasCredentials(for: lastName) {
                NSLog("[DualMode] Quick reconnecting to cached Apple TV: %@ at %@", lastName, lastHost)
                currentTargetDeviceName = lastName
                currentTargetHost = lastHost
                let p = cachedPort > 0 ? cachedPort : 49152
                connectToNative(host: lastHost, deviceName: lastName, port: p)
            }
        }
        
        // 2. 同时启动局域网 Bonjour 硬件扫描，供设备列表选择
        NSLog("[DualMode] Starting TV Bonjour hardware scan...")
        HSBAppleTVDiscovery.shared.startScanning(observerId: "coordinator") { [weak self] devices in
            guard let self = self else { return }
            guard !self.isCurrentTargetMac, !self.isCurrentTargetDesktopHost else { return }
            guard !self.isAnyNativeConnected, !self.isAnyNativePairing, !self.isAnyNativeConnecting else { return }
            guard !self.isScreenPairingOrConnected else { return }
            
            let tvCandidates = devices.filter { !$0.isMacDevice && !$0.isDesktopHost }
            // 仅对已配对过的设备自动恢复连接
            if let pairedApple = tvCandidates.first(where: { $0.isNativeAppleTV && self.nativeClient.credentialStore.hasCredentials(for: $0.name) }) {
                NSLog("[DualMode] Auto-reconnecting to paired Apple TV: %@", pairedApple.name)
                self.setCurrentTarget(device: pairedApple)
                self.connectToNative(host: pairedApple.host, deviceName: pairedApple.name, port: pairedApple.port)
            } else if let pairedAndroid = tvCandidates.first(where: { $0.isNativeAndroidTV && self.androidClient.certificateManager.isPaired(deviceKey: $0.name) }) {
                NSLog("[DualMode] Auto-reconnecting to paired Android TV: %@", pairedAndroid.name)
                self.setCurrentTarget(device: pairedAndroid)
                let targetPort = pairedAndroid.androidRemotePort > 0 ? pairedAndroid.androidRemotePort : HSBRemoteConstants.androidTVDefaultPort
                self.connectToAndroidNative(host: pairedAndroid.host, deviceName: pairedAndroid.name, port: targetPort)
            }
        }
    }
    
    public func disconnectAll() {
        screenClient.disconnect()
        nativeClient.disconnect(userInitiated: true)
        androidClient.disconnect(userInitiated: true)
        desktopClient.disconnect(userInitiated: true)
        let legacyMgr = HSBTVOSConnectionManager.shared()
        if legacyMgr.isConnected {
            legacyMgr.disconnect()
        }
        self.isCurrentTargetMac = false
        self.isCurrentTargetDesktopHost = false
        self.isCurrentTargetAndroidTV = false
        self.isCurrentTargetNativeAndroidTV = false
        self.currentTargetDeviceName = ""
        self.currentTargetHost = ""
        stateMachine.handle(event: .requestDisconnect(reason: "User requested disconnect"))
    }
    
    // MARK: - Router Delegated Remote Commands
    public func sendDPad(direction: DPadDirection, action: KeyAction = .tap) {
        router.sendDPad(direction: direction, action: action)
    }
    
    public func sendSelect(action: KeyAction = .tap) {
        router.sendSelect(action: action)
    }
    
    public var isTouchpadSystemOverride: Bool {
        router.isTouchpadSystemOverride
    }

    public func setTouchpadSystemOverride(_ enabled: Bool) {
        router.setTouchpadSystemOverride(enabled)
    }

    public func sendCursorPan(dx: CGFloat, dy: CGFloat) {
        router.sendCursorPan(dx: dx, dy: dy)
    }

    public func endCursorPanSession() {
        router.endCursorPanSession()
    }
    
    public func sendTap(mode: Int = 1, point: CGPoint? = nil) {
        router.sendTap(mode: mode, point: point)
    }
    
    public func sendScroll(dx: CGFloat, dy: CGFloat) {
        router.sendScroll(dx: dx, dy: dy)
    }
    
    public func sendDrag(state: DragState, dx: CGFloat, dy: CGFloat) {
        router.sendDrag(state: state, dx: dx, dy: dy)
    }
    
    public func sendZoom(scale: CGFloat) {
        router.sendZoom(scale: scale)
    }
    
    public func sendTextInput(text: String, isAtomicReplace: Bool = false) {
        router.sendTextInput(text: text, isAtomicReplace: isAtomicReplace)
    }
    
    public func sendKeyCommand(key: SpecialKey) {
        router.sendKeyCommand(key: key)
    }
    
    public func sendSystemKey(_ key: SystemKey) {
        router.sendSystemKey(key, action: .tap)
    }
    
    public func sendSystemKey(_ key: SystemKey, action: KeyAction) {
        router.sendSystemKey(key, action: action)
    }
    
    public func sendLongPressKey(_ key: SystemKey, duration: TimeInterval = 0.8) {
        router.sendLongPressKey(key, duration: duration)
    }
    
    public func sendLongPressSelect(duration: TimeInterval = 0.8) {
        router.sendLongPressSelect(duration: duration)
    }

    public func sendBrowserMenu() {
        router.sendBrowserMenu()
    }

    public func sendCursorModePicker() {
        router.sendCursorModePicker()
    }
    
    public var isSleeping: Bool {
        if androidClient.isConnected {
            return !androidClient.isTVOn
        }
        return nativeClient.isSleeping
    }
    
    public func wakeAndConnect(completion: ((Bool) -> Void)? = nil) {
        if isCurrentTargetNativeAndroidTV || androidClient.isConnected {
            if androidClient.isConnected {
                androidClient.sendKey(.wakeup)
                completion?(true)
            } else if !currentTargetHost.isEmpty {
                connectToAndroidNative(host: currentTargetHost, deviceName: currentTargetDeviceName)
                completion?(true)
            } else {
                completion?(false)
            }
            return
        }
        nativeClient.wakeAndConnect(completion: completion)
    }
    
    public func wakeDevice(host: String, completion: ((Bool) -> Void)? = nil) {
        if isCurrentTargetNativeAndroidTV {
            if androidClient.isConnected {
                androidClient.sendKey(.wakeup)
            }
            completion?(true)
            return
        }
        nativeClient.wakeDevice(host: host, completion: completion)
    }
    
    public func sendPageAction(_ action: PageAction) {
        router.sendPageAction(action)
    }
    
    public func executeJavaScript(_ script: String, completion: ((Result<String, Error>) -> Void)? = nil) {
        screenClient.send(command: .executeJS(script: script)) { success in
            if success {
                completion?(.success("dispatched"))
            } else {
                completion?(.failure(NSError(domain: "DualModeCoordinator", code: -1, userInfo: [NSLocalizedDescriptionKey: "Execute JS failed"])))
            }
        }
    }
    
    public func sendMediaControl(_ action: MediaAction, value: Double? = nil) {
        if androidClient.isConnected && !isActiveTargetScreenConnected {
            androidClient.sendMediaAction(action, value: value)
            return
        }
        screenClient.send(command: .media(action: action, value: value))
    }
    
    public func launchApp(bundleID: String, url: String? = nil, completion: ((Bool) -> Void)? = nil) {
        let isSelfScreenApp = bundleID.localizedCaseInsensitiveContains("hsbtvbrowser")
            || bundleID.localizedCaseInsensitiveContains("thltv")
            || bundleID.localizedCaseInsensitiveContains("thlbrowser")
            || bundleID.localizedCaseInsensitiveContains("thlpdf")
        router.setTouchpadSystemOverride(!isSelfScreenApp)
        if nativeClient.isConnected {
            nativeClient.launchApp(bundleID: bundleID, url: url) { success in
                DispatchQueue.main.async {
                    if success {
                        NotificationCenter.default.post(
                            name: Notification.Name("HSBAppLaunchedNotification"),
                            object: bundleID
                        )
                    }
                    completion?(success)
                }
            }
        } else if androidClient.isConnected {
            let targetLink = (url != nil && !url!.isEmpty) ? url! : bundleID
            androidClient.sendLaunchApp(appLink: targetLink) { success in
                DispatchQueue.main.async {
                    if success {
                        NotificationCenter.default.post(
                            name: Notification.Name("HSBAppLaunchedNotification"),
                            object: bundleID
                        )
                    }
                    completion?(success)
                }
            }
        } else if HSBTVOSConnectionManager.shared().isConnected {
            if let u = url, !u.isEmpty {
                HSBTVOSConnectionManager.shared().sendSimulateAction(.openUrl, withParams: ["url": u])
            }
            NotificationCenter.default.post(
                name: Notification.Name("HSBAppLaunchedNotification"),
                object: bundleID
            )
            completion?(true)
        } else {
            completion?(false)
        }
    }
    
    public func submitNativePIN(_ pin: String, completion: ((Bool) -> Void)? = nil) {
        if desktopClient.isPairing || pendingPINIsDesktopHost {
            desktopClient.submitPIN(pin) { [weak self] success in
                if success {
                    self?.stateMachine.handle(event: .pairingSucceeded)
                }
                completion?(success)
            }
            return
        }
        if androidClient.isPairing || pendingPINIsAndroidTV {
            androidClient.submitPIN(pin) { [weak self] success in
                if success {
                    self?.stateMachine.handle(event: .pairingSucceeded)
                }
                completion?(success)
            }
            return
        }
        nativeClient.submitPIN(pin) { [weak self] success in
            if success {
                self?.stateMachine.handle(event: .pairingSucceeded)
            }
            completion?(success)
        }
    }
    
    @objc public func clearNativeCredentials(for deviceName: String) {
        nativeClient.clearCredentials(for: deviceName)
        androidClient.clearCredentials(for: deviceName)
        desktopClient.clearCredentials(for: deviceName)
    }
}

// MARK: - Delegates
extension DualModeRemoteCoordinator: HSBBrowserProtocolClientDelegate {
    public func browserClient(_ client: HSBBrowserProtocolClient, didChangeState state: HSBConnectionState) {
        guard !isSwitchingTarget, !isCurrentTargetDesktopHost, !isCurrentTargetMac else { return }
        switch state {
        case .ready(let name, let mode):
            let targetMode = self.isAnyNativeConnected ? .dual : mode
            stateMachine.handle(event: .socketConnected(deviceName: name, mode: targetMode))
        case .failed(let err):
            if currentMode == .dual && isAnyNativeConnected {
                let name = nativeClient.currentDeviceName ?? androidClient.currentDeviceName ?? "TV"
                stateMachine.handle(event: .socketConnected(deviceName: name, mode: .nativeOnly))
            } else {
                stateMachine.handle(event: .connectionLost(error: err))
            }
        case .disconnected:
            if currentMode == .dual && isAnyNativeConnected {
                let name = nativeClient.currentDeviceName ?? androidClient.currentDeviceName ?? "TV"
                stateMachine.handle(event: .socketConnected(deviceName: name, mode: .nativeOnly))
            } else if currentMode == .screenOnly || !isAnyNativeConnected {
                stateMachine.handle(event: .requestDisconnect(reason: "Disconnected"))
            }
        case .connecting(let name, let mode):
            stateMachine.handle(event: .requestConnect(deviceName: name, mode: mode))
        default:
            break
        }
    }
    
    public func browserClient(_ client: HSBBrowserProtocolClient, didReceiveMessage message: [String: Any]) {
        HSBTVOSInboundDispatcher.dispatchPayload(message, from: HSBTVOSConnectionManager.shared())
        delegate?.coordinator(self, didReceiveScreenMessage: message)
    }
}

extension DualModeRemoteCoordinator {
    fileprivate enum NativeSourceKind {
        case appleTV
        case androidTV
        case desktopHost
    }

    fileprivate func handleNativeClientStateChange(_ state: HSBConnectionState, host: String?, source: NativeSourceKind) {
        guard !isSwitchingTarget else { return }
        switch source {
        case .desktopHost:
            guard isCurrentTargetDesktopHost else { return }
        case .androidTV:
            guard isCurrentTargetNativeAndroidTV, !isCurrentTargetDesktopHost, !isCurrentTargetMac else { return }
        case .appleTV:
            guard !isCurrentTargetDesktopHost, !isCurrentTargetMac, !isCurrentTargetAndroidTV else { return }
        }
        if let eventHost = host, !eventHost.isEmpty, !currentTargetHost.isEmpty, eventHost != currentTargetHost {
            return
        }
        
        let isAndroid = (source == .androidTV)
        if currentMode == .nativeOnly || currentMode == .dual {
            switch state {
            case .ready(let name, _):
                if !self.isCurrentTargetDesktopHost {
                    UserDefaults.standard.set(name, forKey: "HSBLastConnectedTVName")
                    UserDefaults.standard.set(isAndroid, forKey: "HSBLastConnectedTVIsAndroid")
                    if let h = host {
                        UserDefaults.standard.set(h, forKey: "HSBLastConnectedTVHost")
                    }
                    let connectedPort = Int(isAndroid ? androidClient.currentControlPort : nativeClient.currentPort)
                    if connectedPort > 0 {
                        UserDefaults.standard.set(connectedPort, forKey: "HSBLastConnectedTVPort")
                    }
                }
                self.currentTargetDeviceName = name
                let targetMode: HSBRemoteMode = (!isCurrentTargetDesktopHost && currentMode == .dual && isActiveTargetScreenConnected) ? .dual : .nativeOnly
                stateMachine.handle(event: .socketConnected(deviceName: name, mode: targetMode))
                delegate?.coordinator(self, didChangeState: .ready(deviceName: name, mode: targetMode))
                NotificationCenter.default.post(
                    name: Notification.Name("HSBConnectionStateDidChangeNotification"),
                    object: self,
                    userInfo: ["state": HSBConnectionState.ready(deviceName: name, mode: targetMode)]
                )
            case .pairing(_, let pinNeeded):
                stateMachine.handle(event: .pairingRequired(pinNeeded: pinNeeded))
            case .failed(let err):
                if currentMode == .nativeOnly || !isActiveTargetScreenConnected {
                    stateMachine.handle(event: .connectionLost(error: err))
                }
            case .disconnected:
                if currentMode == .nativeOnly || !isActiveTargetScreenConnected {
                    stateMachine.handle(event: .requestDisconnect(reason: "Native disconnected"))
                }
            case .connecting(let name, let mode):
                stateMachine.handle(event: .requestConnect(deviceName: name, mode: mode))
            default:
                break
            }
        }
    }
    
    fileprivate func presentNativePINPrompt(deviceName: String, isAndroidTV: Bool, isDesktopHost: Bool = false, completion: @escaping (String) -> Void) {
        self.pendingPINCompletion = completion
        self.pendingPINDeviceName = deviceName
        self.pendingPINIsAndroidTV = isAndroidTV
        self.pendingPINIsDesktopHost = isDesktopHost
        
        DispatchQueue.main.async {
            HSBNativePINAlertPresenter.shared.presentPINAlert(deviceName: deviceName, isAndroidTV: isAndroidTV, isDesktopHost: isDesktopHost) { [weak self] pin in
                NSLog("[TV_CONNECT] PIN entered (android=%d, desktop=%d): %@, submitting to client", isAndroidTV ? 1 : 0, isDesktopHost ? 1 : 0, pin)
                self?.pendingPINCompletion = nil
                self?.pendingPINDeviceName = nil
                self?.pendingPINIsAndroidTV = false
                self?.pendingPINIsDesktopHost = false
                completion(pin)
            }
        }
        
        NotificationCenter.default.post(
            name: Notification.Name("HSBAppleTVNativePINRequiredNotification"),
            object: self,
            userInfo: ["name": deviceName, "isAndroidTV": isAndroidTV, "isDesktopHost": isDesktopHost]
        )
    }
    
    @MainActor
    public func reopenNativePINAlertIfNeeded() {
        guard let completion = pendingPINCompletion else {
            NSLog("[DualMode] No pending PIN completion to reopen")
            return
        }
        let isAndroid = pendingPINIsAndroidTV
        let isDesktop = pendingPINIsDesktopHost
        let name = pendingPINDeviceName ?? (isDesktop ? "电脑桌面" : (isAndroid ? "Android TV" : "Apple TV"))
        NSLog("[DualMode] Reopening native PIN alert for %@ (android=%d, desktop=%d)", name, isAndroid ? 1 : 0, isDesktop ? 1 : 0)
        HSBNativePINAlertPresenter.shared.presentPINAlert(deviceName: name, isAndroidTV: isAndroid, isDesktopHost: isDesktop) { [weak self] pin in
            self?.pendingPINCompletion = nil
            self?.pendingPINDeviceName = nil
            self?.pendingPINIsAndroidTV = false
            self?.pendingPINIsDesktopHost = false
            completion(pin)
        }
    }
}

extension DualModeRemoteCoordinator: AppleTVNativeClientDelegate {
    public func nativeClient(_ client: AppleTVNativeClient, didChangeState state: HSBConnectionState) {
        NSLog("[DualMode] nativeClient didChangeState: %@", "\(state)")
        handleNativeClientStateChange(state, host: client.currentHost, source: .appleTV)
    }

    public func nativeClient(_ client: AppleTVNativeClient, didRequirePINCompletion completion: @escaping (String) -> Void) {
        let fallback = currentTargetDeviceName.isEmpty ? "Apple TV" : currentTargetDeviceName
        let name = client.currentDeviceName ?? fallback
        NSLog("[ATV_CONNECT] Native PIN required for %@. Presenting PIN alert directly from Swift...", name)
        presentNativePINPrompt(deviceName: name, isAndroidTV: false, completion: completion)
    }
}

extension DualModeRemoteCoordinator: AndroidTVNativeClientDelegate {
    public func androidClient(_ client: AndroidTVNativeClient, didChangeState state: HSBConnectionState) {
        NSLog("[DualMode] androidClient didChangeState: %@", "\(state)")
        handleNativeClientStateChange(state, host: client.currentHost, source: .androidTV)
    }
    
    public func androidClient(_ client: AndroidTVNativeClient, didRequirePINCompletion completion: @escaping (String) -> Void) {
        let fallback = currentTargetDeviceName.isEmpty ? "Android TV" : currentTargetDeviceName
        let name = client.currentDeviceName ?? fallback
        NSLog("[AndroidTV_CONNECT] Native PIN required for %@. Presenting hex PIN alert...", name)
        presentNativePINPrompt(deviceName: name, isAndroidTV: true, completion: completion)
    }
}

extension DualModeRemoteCoordinator: DesktopHostClientDelegate {
    public func desktopClient(_ client: DesktopHostClient, didChangeState state: HSBConnectionState) {
        NSLog("[DualMode] desktopClient didChangeState: %@", "\(state)")
        handleNativeClientStateChange(state, host: client.currentHost, source: .desktopHost)
    }
    
    public func desktopClient(_ client: DesktopHostClient, didRequirePINCompletion completion: @escaping (String) -> Void) {
        let fallback = currentTargetDeviceName.isEmpty ? "电脑桌面" : currentTargetDeviceName
        let name = client.currentDeviceName ?? fallback
        NSLog("[Desktop_CONNECT] 6-digit PIN required for %@. Presenting Desktop PIN alert...", name)
        presentNativePINPrompt(deviceName: name, isAndroidTV: false, isDesktopHost: true, completion: completion)
    }
}

extension DualModeRemoteCoordinator: HSBConnectionStateMachineDelegate {
    public func stateMachine(_ sm: HSBConnectionStateMachine, didTransitionTo state: HSBConnectionState) {
        delegate?.coordinator(self, didChangeState: state)
        NotificationCenter.default.post(
            name: Notification.Name("HSBConnectionStateDidChangeNotification"),
            object: self,
            userInfo: ["state": state]
        )
    }
}
