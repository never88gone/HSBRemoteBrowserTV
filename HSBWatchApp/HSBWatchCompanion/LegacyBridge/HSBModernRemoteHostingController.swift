//
//  HSBModernRemoteHostingController.swift
//  HSBWatchCompanion
//

import UIKit
import SwiftUI
import Network

public final class HSBModernRemoteHostingController: UIHostingController<ModernRemoteContainerView> {
    
    public init() {
        super.init(rootView: ModernRemoteContainerView())
    }
    
    @MainActor required dynamic init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    public override func viewDidLoad() {
        super.viewDidLoad()
        self.title = "智能遥控器"
        self.view.backgroundColor = .clear
        
        let isRoot = (self.navigationController?.viewControllers.first == self)
        let hasSystemBack = (self.navigationController?.viewControllers.count ?? 0) > 1
        if !isRoot && !hasSystemBack && self.navigationItem.leftBarButtonItem == nil {
            let backItem = UIBarButtonItem(
                image: UIImage(systemName: "chevron.left"),
                style: .plain,
                target: self,
                action: #selector(didTapBackButton)
            )
            self.navigationItem.leftBarButtonItem = backItem
        }
        
        let keyboardItem = UIBarButtonItem(
            image: UIImage(systemName: "keyboard"),
            style: .plain,
            target: self,
            action: #selector(didTapKeyboardToggle)
        )
        let scanItem = UIBarButtonItem(
            image: UIImage(systemName: "qrcode.viewfinder"),
            style: .plain,
            target: self,
            action: #selector(didTapScanQRCode)
        )
        keyboardItem.accessibilityIdentifier = "nav_keyboard_button"
        keyboardItem.accessibilityLabel = "打字输入"
        scanItem.accessibilityIdentifier = "nav_scan_button"
        scanItem.accessibilityLabel = "扫码连接大屏"
        self.navigationItem.rightBarButtonItems = [keyboardItem, scanItem]
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(didTapBackButton),
            name: Notification.Name("HSBExitRemotePageNotification"),
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(didTapScanQRCode),
            name: Notification.Name("HSBOpenQRCodeScannerNotification"),
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleTrackpadFullScreenChanged(_:)),
            name: Notification.Name("HSBTrackpadFullScreenChangedNotification"),
            object: nil
        )
    }
    
    @objc private func handleTrackpadFullScreenChanged(_ note: Notification) {
        let isFull = (note.userInfo?["isFullScreen"] as? Bool) ?? false
        let shouldHide = isFull || DualModeRemoteCoordinator.shared.isCurrentTargetMac
        self.navigationController?.setNavigationBarHidden(shouldHide, animated: true)
    }
    
    @objc private func didTapBackButton() {
        let popBlock = { [weak self] in
            guard let self = self else { return }
            self.navigationController?.setNavigationBarHidden(false, animated: true)
            self.navigationController?.popViewController(animated: true)
        }
        if Thread.isMainThread {
            popBlock()
        } else {
            DispatchQueue.main.async(execute: popBlock)
        }
    }
    
    @objc private func didTapKeyboardToggle() {
        NotificationCenter.default.post(name: Notification.Name("HSBToggleRemoteKeyboardNotification"), object: nil)
    }
    
    @objc private func didTapScanQRCode() {
        let scanner = HSBQRCodeScannerViewController()
        scanner.delegate = self
        scanner.modalPresentationStyle = .fullScreen
        self.present(scanner, animated: true)
    }
    
    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        self.hidesBottomBarWhenPushed = true
        // 沉浸式全屏遥控操作台：由 SwiftUI 内部托管一体化流线型顶栏（含返回、双模状态与打字），完全隐藏系统导航栏避免右侧悬浮冲突
        self.navigationController?.setNavigationBarHidden(true, animated: animated)
    }
    
    public override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // 禁用侧滑返回手势，防止用户在触控板、画板或遥控按键上滑动时误触发页面退出
        self.navigationController?.interactivePopGestureRecognizer?.isEnabled = false
        self.navigationController?.setNavigationBarHidden(true, animated: false)
        DualModeRemoteCoordinator.shared.startAutoDiscoveryAndConnect()
    }
    
    public override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // 离开遥控器页面时恢复系统导航栏与边缘返回手势
        self.navigationController?.setNavigationBarHidden(false, animated: animated)
        self.navigationController?.interactivePopGestureRecognizer?.isEnabled = true
    }
}

@objc public final class HSBModernRemoteBridge: NSObject {
    
    @objc @MainActor public static func startAutoDiscoveryAndConnect() {
        DualModeRemoteCoordinator.shared.startAutoDiscoveryAndConnect()
    }
    
    @objc @MainActor public static func createModernRemoteViewController() -> UIViewController {
        return HSBModernRemoteHostingController()
    }
    
    @objc @MainActor public static func setCurrentTargetDevice(_ device: HSBDiscoveredAppleTV?) {
        if let dev = device {
            DualModeRemoteCoordinator.shared.setCurrentTarget(device: dev)
            if dev.isMacDevice {
                DualModeRemoteCoordinator.shared.currentMode = .nativeOnly
            }
        }
    }
    
    @objc @MainActor public static func connectWithHost(_ host: String, port: Int, deviceName: String) {
        if !DualModeRemoteCoordinator.shared.nativeClient.isConnected {
            DualModeRemoteCoordinator.shared.currentMode = .nativeOnly
            DualModeRemoteCoordinator.shared.connectToNative(host: host, deviceName: deviceName)
        }
        let targetPort: UInt16 = port > 0 ? UInt16(port) : HSBRemoteConstants.screenDefaultPort
        let screenEndpoint = nw_endpoint_create_host(host, "\(targetPort)")
        HSBTVOSConnectionManager.shared().connect(to: screenEndpoint, deviceName: deviceName)
    }
    
    @objc(clearCredentialsForDevice:) @MainActor public static func clearCredentials(for deviceName: String) {
        DualModeRemoteCoordinator.shared.clearNativeCredentials(for: deviceName)
    }
    
    @objc @MainActor public static func connectToDiscoveredDevice(_ device: HSBDiscoveredAppleTV) {
        connectToDiscoveredDevice(device, timeout: 6.0, completion: nil)
    }
    
    @objc @MainActor public static func connectToDiscoveredDevice(
        _ device: HSBDiscoveredAppleTV,
        timeout: TimeInterval = 15.0,
        completion: ((Bool, String?) -> Void)? = nil
    ) {
        // 1. 如果已连通当前目标设备（严格按设备类型和 host 校验），直接主线程完成
        if DualModeRemoteCoordinator.shared.isConnected(to: device) {
            DispatchQueue.main.async {
                completion?(true, nil)
            }
            return
        }
        
        // 方案 A：针对免装软件的 macOS 隔空播放设备直连，进行真实服务探活与就绪
        if !device.isDesktopHost && device.isMacDevice {
            DualModeRemoteCoordinator.shared.setCurrentTarget(device: device)
            MacMediaCommandDispatcher.verifyAirPlayReceiverService(host: device.host) { isOnline in
                DispatchQueue.main.async {
                    NSLog("[MacRemote] AirPlay Receiver check to Mac %@ (host: %@) result: %d", device.name, device.host, isOnline)
                    if isOnline {
                        // 真实校验：只有当前系统音频确实投送至该 Mac 时，才判定为已连接；
                        // 未投送音频时，设置好目标设备，但如实返回未投送提示，绝不谎报已连接
                        let isRouted = MacMediaCommandDispatcher.isConnectedToTarget(deviceName: device.name)
                        if isRouted {
                            completion?(true, nil)
                        } else {
                            completion?(false, "目标 Mac 接收器已就绪。请在遥控页面顶部点击【投送】图标并选择 “\(device.name)” 建立音频投送。")
                        }
                    } else {
                        DualModeRemoteCoordinator.shared.disconnectAll()
                        completion?(false, "目标 Mac 未开启系统自带的【隔空播放接收器】功能。请在 Mac 打开【系统设置】->【通用】->【隔空播放与接力】并开启。")
                    }
                }
            }
            return
        }
        
        // 方案 B：针对仅运行糖葫芦大屏的 Android TV (非原生系统服务) 直连
        if device.isAndroidTV && !device.isNativeAndroidTV {
            DualModeRemoteCoordinator.shared.setCurrentTarget(device: device)
            let targetPort = device.port > 0 ? Int(device.port) : Int(HSBRemoteConstants.screenDefaultPort)
            let screenEndpoint = device.rawEndpoint ?? nw_endpoint_create_host(device.host, "\(targetPort)")
            HSBTVOSConnectionManager.shared().connect(to: screenEndpoint, deviceName: device.name, tvID: device.id)
            
            var hasCompleted = false
            var timeoutItem: DispatchWorkItem?
            var obsToken: NSObjectProtocol?
            let lock = NSLock()
            
            let finish = { (success: Bool, errorMsg: String?) in
                lock.lock()
                guard !hasCompleted else {
                    lock.unlock()
                    return
                }
                hasCompleted = true
                lock.unlock()
                
                if let obs = obsToken {
                    NotificationCenter.default.removeObserver(obs)
                }
                timeoutItem?.cancel()
                timeoutItem = nil
                
                DispatchQueue.main.async {
                    completion?(success, errorMsg)
                }
            }
            
            if DualModeRemoteCoordinator.shared.isConnected(to: device) {
                finish(true, nil)
                return
            }
            
            obsToken = NotificationCenter.default.addObserver(
                forName: .HSBTVOSConnectionState,
                object: nil,
                queue: .main
            ) { note in
                if DualModeRemoteCoordinator.shared.isConnected(to: device) {
                    finish(true, nil)
                    return
                }
                // 未配对被立即取消时无需干等 15 秒，直接返回提示引导扫码
                if let stateRaw = (note.userInfo?[HSBConnectionStateKeyState] as? NSNumber)?.intValue,
                   stateRaw == Int(nw_connection_state_cancelled.rawValue),
                   let msg = note.userInfo?[HSBConnectionStateKeyMessage] as? String,
                   msg.contains("二维码") {
                    finish(false, msg)
                }
            }
            
            let item = DispatchWorkItem {
                if DualModeRemoteCoordinator.shared.isConnected(to: device) {
                    finish(true, nil)
                } else {
                    finish(false, "连接 Android TV 失败：未能与目标建立握手，请检查网络设置。")
                }
            }
            timeoutItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + timeout, execute: item)
            return
        }
        
        var hasCompleted = false
        var observerTokens: [NSObjectProtocol] = []
        var isPairingPhase = false
        var timeoutWorkItem: DispatchWorkItem?
        let lock = NSLock()
        
        let finish = { (success: Bool, errorMsg: String?) in
            lock.lock()
            if hasCompleted {
                lock.unlock()
                return
            }
            hasCompleted = true
            lock.unlock()
            
            for token in observerTokens {
                NotificationCenter.default.removeObserver(token)
            }
            observerTokens.removeAll()
            timeoutWorkItem?.cancel()
            timeoutWorkItem = nil
            
            DispatchQueue.main.async {
                completion?(success, errorMsg)
            }
        }
        
        let isTargetReady: () -> Bool = {
            let coord = DualModeRemoteCoordinator.shared
            if coord.isConnected(to: device) {
                return true
            }
            if !device.isDesktopHost && !device.isMacDevice && device.isBrowserApp {
                return coord.isActiveTargetScreenConnected
            }
            return false
        }
        
        let startPairingTimeout = {
            guard !isPairingPhase else { return }
            isPairingPhase = true
            Log.companion.report("Bridge: Native pairing initiated, extending timeout to 90s for user PIN entry")
            timeoutWorkItem?.cancel()
            let pairingItem = DispatchWorkItem {
                if isTargetReady() {
                    finish(true, nil)
                } else {
                    finish(false, "配对超时：未在规定时间内输入电视屏幕上的配对码。")
                }
            }
            timeoutWorkItem = pairingItem
            DispatchQueue.main.asyncAfter(deadline: .now() + 90.0, execute: pairingItem)
        }
        
        // 2. 监听大屏握手成功通知（仅在非桌面端且匹配当前设备时生效）
        let token1 = NotificationCenter.default.addObserver(
            forName: .HSBTVOSConnectionState,
            object: nil,
            queue: .main
        ) { _ in
            if !device.isDesktopHost && !device.isMacDevice && DualModeRemoteCoordinator.shared.isActiveTargetScreenConnected {
                finish(true, nil)
            }
        }
        observerTokens.append(token1)
        
        // 3. 监听原生状态变迁通知 (Desktop / Apple TV / 原生 Android TV)
        let token2 = NotificationCenter.default.addObserver(
            forName: Notification.Name("HSBConnectionStateDidChangeNotification"),
            object: nil,
            queue: .main
        ) { note in
            if let state = note.userInfo?["state"] as? HSBConnectionState {
                switch state {
                case .ready:
                    if isTargetReady() {
                        finish(true, nil)
                    }
                case .pairing:
                    startPairingTimeout()
                case .failed(let err):
                    if !isTargetReady() {
                        finish(false, "连接失败: \(err)")
                    }
                default:
                    break
                }
            }
        }
        observerTokens.append(token2)
        
        // 4. 监听 PIN 码请求通知，确保在收到 PIN 提示时立即进入配对超时延展
        let token3 = NotificationCenter.default.addObserver(
            forName: Notification.Name("HSBAppleTVNativePINRequiredNotification"),
            object: nil,
            queue: .main
        ) { _ in
            startPairingTimeout()
        }
        observerTokens.append(token3)
        
        // 5. 超时保底处理（常规探测放宽至 15 秒，如遇待配对则放宽给用户输入 PIN 码时间）
        let initialTimeoutItem = DispatchWorkItem {
            if isPairingPhase || DualModeRemoteCoordinator.shared.isAnyNativePairing {
                Log.companion.report("Bridge: Native pairing in progress, skipping initial timeout")
                return
            }
            
            if isTargetReady() {
                finish(true, nil)
            } else {
                finish(false, "连接超时：未能连接至 \(device.name)。\n请确认电视已开机亮屏，并在同一 Wi-Fi 网络。")
            }
        }
        timeoutWorkItem = initialTimeoutItem
        DispatchQueue.main.asyncAfter(deadline: .now() + timeout, execute: initialTimeoutItem)
        
        // 5. 触发原生通道连接与待机唤醒
        DualModeRemoteCoordinator.shared.setCurrentTarget(device: device)
        if device.isDesktopHost {
            let ctrlPort = device.desktopPort > 0 ? device.desktopPort : HSBRemoteConstants.desktopDefaultControlPort
            let strmPort = device.desktopStreamPort > 0 ? device.desktopStreamPort : HSBRemoteConstants.desktopDefaultStreamPort
            DualModeRemoteCoordinator.shared.connectToDesktopHost(
                host: device.host,
                controlPort: ctrlPort,
                streamPort: strmPort,
                deviceName: device.name,
                osName: device.desktopOS ?? "desktop",
                hostId: device.desktopHostId,
                expectedFingerprint: device.desktopCertFingerprint
            )
        } else if device.isNativeAndroidTV {
            DualModeRemoteCoordinator.shared.currentMode = device.isBrowserApp ? .dual : .nativeOnly
            let androidPort = device.androidRemotePort > 0 ? device.androidRemotePort : HSBRemoteConstants.androidTVDefaultPort
            DualModeRemoteCoordinator.shared.connectToAndroidNative(host: device.host, deviceName: device.name, port: androidPort)
            if device.isBrowserApp {
                let screenEndpoint = nw_endpoint_create_host(device.host, "\(HSBRemoteConstants.screenDefaultPort)")
                HSBTVOSConnectionManager.shared().connect(to: screenEndpoint, deviceName: device.name, tvID: device.id)
            }
        } else {
            DualModeRemoteCoordinator.shared.currentMode = .nativeOnly
            let nativePort = device.port > 0 ? device.port : 49152
            DualModeRemoteCoordinator.shared.connectToNative(host: device.host, deviceName: device.name, port: nativePort)
            DualModeRemoteCoordinator.shared.wakeDevice(host: device.host, completion: nil)
            
            // 6. 仅在目标为 Apple TV 时在后台尝试连接伴随大屏端服务 (56789)
            if !device.isMacDevice {
                let screenEndpoint = nw_endpoint_create_host(device.host, "\(HSBRemoteConstants.screenDefaultPort)")
                HSBTVOSConnectionManager.shared().connect(to: screenEndpoint, deviceName: device.name)
            }
        }
    }
    
    @objc @MainActor public static func submitNativePIN(_ pin: String, completion: ((Bool) -> Void)? = nil) {
        DualModeRemoteCoordinator.shared.submitNativePIN(pin, completion: completion)
    }
    
    @objc @MainActor public static var isLaunchAnimationActive: Bool = false
    @objc @MainActor private static weak var currentLaunchHostingVC: UIViewController?
    @objc @MainActor private static var hasFinishedOrDismissed: Bool = false
    
    @objc @MainActor public static func dismissLaunchAnimationIfNeeded(completion: (() -> Void)? = nil) {
        guard isLaunchAnimationActive, let hosting = currentLaunchHostingVC, !hasFinishedOrDismissed else {
            isLaunchAnimationActive = false
            currentLaunchHostingVC = nil
            completion?()
            return
        }
        isLaunchAnimationActive = false
        hasFinishedOrDismissed = true
        currentLaunchHostingVC = nil
        hosting.dismiss(animated: false) {
            completion?()
            NotificationCenter.default.post(name: Notification.Name("HSBLaunchAnimationDidFinishNotification"), object: nil)
        }
    }
    
    @objc @MainActor public static func reopenNativePINAlertIfNeeded() {
        DualModeRemoteCoordinator.shared.reopenNativePINAlertIfNeeded()
    }
    
    @objc(showLaunchEntranceAnimationOn:)
    @MainActor public static func showLaunchEntranceAnimation(on parent: UIViewController) {
        showLaunchEntranceAnimation(on: parent, completion: nil)
    }
    
    @objc(showLaunchEntranceAnimationOn:completion:)
    @MainActor public static func showLaunchEntranceAnimation(on parent: UIViewController, completion: (() -> Void)? = nil) {
        isLaunchAnimationActive = true
        hasFinishedOrDismissed = false
        weak var weakHosting: UIViewController?
        let animView = TanghuluLaunchAnimationView {
            guard !hasFinishedOrDismissed else {
                NSLog("[LaunchAnim] Animation already finished or dismissed, skipping duplicate action")
                return
            }
            hasFinishedOrDismissed = true
            isLaunchAnimationActive = false
            currentLaunchHostingVC = nil
            
            if HSBNativePINAlertPresenter.shared.isPresenting ||
               (weakHosting?.presentedViewController is UIAlertController) {
                NSLog("[LaunchAnim] Alert is currently active on view, skip dismissing to prevent closing alert")
                completion?()
                NotificationCenter.default.post(name: Notification.Name("HSBLaunchAnimationDidFinishNotification"), object: nil)
                return
            }
            
            weakHosting?.dismiss(animated: true) {
                completion?()
                NotificationCenter.default.post(name: Notification.Name("HSBLaunchAnimationDidFinishNotification"), object: nil)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    DualModeRemoteCoordinator.shared.reopenNativePINAlertIfNeeded()
                }
            }
        }
        let hosting = UIHostingController(rootView: animView)
        weakHosting = hosting
        currentLaunchHostingVC = hosting
        hosting.view.backgroundColor = UIColor(red: 34.0 / 255.0, green: 34.0 / 255.0, blue: 34.0 / 255.0, alpha: 1.0)
        hosting.modalPresentationStyle = .overFullScreen
        hosting.modalTransitionStyle = .crossDissolve
        parent.present(hosting, animated: false, completion: nil)
    }
    
    @objc @MainActor public static func isUnifiedConnected() -> Bool {
        let coord = DualModeRemoteCoordinator.shared
        if coord.isCurrentTargetDesktopHost {
            return coord.desktopClient.isConnected
        }
        if coord.isCurrentTargetMac {
            return MacMediaCommandDispatcher.isConnectedToTarget(deviceName: coord.currentTargetDeviceName)
        }
        if coord.isCurrentTargetNativeAndroidTV {
            return coord.androidClient.isConnected || coord.isActiveTargetScreenConnected
        }
        if coord.isCurrentTargetAndroidTV {
            return coord.isActiveTargetScreenConnected
        }
        return coord.nativeClient.isConnected || coord.isActiveTargetScreenConnected
    }
    
    @objc @MainActor public static func disconnectUnified() {
        DualModeRemoteCoordinator.shared.disconnectAll()
    }
    
    @objc @MainActor public static func syncLegacyLLMTranslation(requestId: String, result: String) {
        DualModeRemoteCoordinator.shared.screenClient.send(
            command: .translationResult(requestId: requestId, result: result)
        )
    }
    
    @objc @MainActor public static func sendCommandNamed(_ keyName: String) {
        let coordinator = DualModeRemoteCoordinator.shared
        let name = keyName.lowercased()
        switch name {
        case "up":
            coordinator.sendDPad(direction: .up, action: .tap)
        case "down":
            coordinator.sendDPad(direction: .down, action: .tap)
        case "left":
            coordinator.sendDPad(direction: .left, action: .tap)
        case "right":
            coordinator.sendDPad(direction: .right, action: .tap)
        case "select", "enter", "ok":
            coordinator.sendSelect(action: .tap)
        case "menu", "back":
            coordinator.sendSystemKey(.menu)
        case "home":
            coordinator.sendSystemKey(.home)
        case "play", "pause", "playpause":
            coordinator.sendSystemKey(.playPause)
        case "forward", "seek_forward":
            coordinator.sendDPad(direction: .right, action: .tap)
        case "backward", "seek_backward":
            coordinator.sendDPad(direction: .left, action: .tap)
        case "volume_up":
            coordinator.sendSystemKey(.volumeUp)
        case "volume_down":
            coordinator.sendSystemKey(.volumeDown)
        case "mute":
            coordinator.sendSystemKey(.mute)
        default:
            break
        }
    }
}

// MARK: - HSBQRCodeScannerDelegate
extension HSBModernRemoteHostingController: HSBQRCodeScannerDelegate {
    public func qrCodeScanner(_ scanner: HSBQRCodeScannerViewController, didScanPairingURL url: URL) {
        scanner.dismiss(animated: true) {
            DualModeRemoteCoordinator.shared.handleScannedPairingURL(url)
        }
    }
    
    public func qrCodeScannerDidCancel(_ scanner: HSBQRCodeScannerViewController) {
        scanner.dismiss(animated: true, completion: nil)
    }
}
