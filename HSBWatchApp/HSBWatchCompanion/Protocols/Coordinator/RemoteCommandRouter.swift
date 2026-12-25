//
//  RemoteCommandRouter.swift
//  HSBWatchCompanion
//

import Foundation
import CoreGraphics

@MainActor
public final class RemoteCommandRouter {
    private unowned let coordinator: DualModeRemoteCoordinator
    
    public init(coordinator: DualModeRemoteCoordinator) {
        self.coordinator = coordinator
    }
    
    private var screenClient: HSBBrowserProtocolClient { coordinator.screenClient }
    private var nativeClient: AppleTVNativeClient { coordinator.nativeClient }
    private var androidClient: AndroidTVNativeClient { coordinator.androidClient }
    private var desktopClient: DesktopHostClient { coordinator.desktopClient }
    private var currentMode: HSBRemoteMode { coordinator.currentMode }
    private var isCurrentTargetMac: Bool { coordinator.isCurrentTargetMac }
    private var isCurrentTargetDesktopHost: Bool { coordinator.isCurrentTargetDesktopHost }
    private var isDirectScreenConnected: Bool { screenClient.hasDirectConnection }
    private var isLegacyScreenConnected: Bool {
        coordinator.isMatchingLegacyScreenTarget(name: coordinator.currentTargetDeviceName, host: coordinator.currentTargetHost)
    }
    private var isAnyScreenConnected: Bool { isDirectScreenConnected || isLegacyScreenConnected }
    
    // 原生 Android TV 触控板滑动导航累加器（无大屏光标时提供 Google TV 风格滑动切焦点）
    private var androidSwipeAccumX: CGFloat = 0
    private var androidSwipeAccumY: CGFloat = 0
    private var androidLastSwipeAt: Date = .distantPast
    
    // 系统遥控模式锁定与原生 Apple TV 触控会话状态
    public private(set) var isTouchpadSystemOverride: Bool = false
    private var nativeTouchSessionActive: Bool = false
    private var nativeTouchPoint: CGPoint = CGPoint(x: HSBRemoteConstants.virtualCenter.x, y: HSBRemoteConstants.virtualCenter.y)
    private var nativeScrollAccumX: CGFloat = 0
    private var nativeScrollAccumY: CGFloat = 0
    private var nativeScrollLastAt: Date = .distantPast
    
    private var shouldRouteTouchpadToScreen: Bool {
        isAnyScreenConnected && !isTouchpadSystemOverride
    }
    
    public func setTouchpadSystemOverride(_ enabled: Bool) {
        if isTouchpadSystemOverride == enabled { return }
        if enabled {
            endCursorPanSession()
        }
        isTouchpadSystemOverride = enabled
        NotificationCenter.default.post(
            name: Notification.Name("HSBTouchpadRouteModeDidChangeNotification"),
            object: coordinator,
            userInfo: ["systemOverride": enabled]
        )
    }
    
    // MARK: - D-pad & Select
    public func sendDPad(direction: DPadDirection, action: KeyAction = .tap) {
        if isCurrentTargetDesktopHost {
            if action == .tap || action == .press {
                let k: String = {
                    switch direction {
                    case .up: return "up"
                    case .down: return "down"
                    case .left: return "left"
                    case .right: return "right"
                    }
                }()
                desktopClient.sendKey(k)
            }
            return
        }
        if isCurrentTargetMac {
            switch direction {
            case .left:
                MacMediaCommandDispatcher.dispatchCommand("backward")
            case .right:
                MacMediaCommandDispatcher.dispatchCommand("forward")
            case .up:
                MacMediaCommandDispatcher.dispatchCommand("volume_up")
            case .down:
                MacMediaCommandDispatcher.dispatchCommand("volume_down")
            }
            return
        }
        if isLegacyScreenConnected && !isTouchpadSystemOverride && action == .tap {
            let simAction: HSBRemoteSimulateAction = {
                switch direction {
                case .up: return .up
                case .down: return .down
                case .left: return .left
                case .right: return .right
                }
            }()
            HSBTVOSConnectionManager.shared().sendSimulateAction(simAction)
        }
        if isTouchpadSystemOverride {
            if androidClient.isConnected {
                androidClient.sendDPad(direction: direction, action: action)
                return
            } else if nativeClient.isConnected {
                let sysKey: SystemKey = {
                    switch direction {
                    case .up: return .up
                    case .down: return .down
                    case .left: return .left
                    case .right: return .right
                    }
                }()
                nativeClient.sendSystemKey(sysKey, action: action)
                return
            }
        }
        switch currentMode {
        case .screenOnly:
            if isDirectScreenConnected {
                screenClient.send(command: .button(action: direction.actionName))
            }
        case .nativeOnly:
            if androidClient.isConnected {
                androidClient.sendDPad(direction: direction, action: action)
            } else {
                let sysKey: SystemKey = {
                    switch direction {
                    case .up: return .up
                    case .down: return .down
                    case .left: return .left
                    case .right: return .right
                    }
                }()
                nativeClient.sendSystemKey(sysKey, action: action)
            }
        case .dual:
            if isDirectScreenConnected {
                screenClient.send(command: .button(action: direction.actionName))
            } else if !isLegacyScreenConnected {
                if androidClient.isConnected {
                    androidClient.sendDPad(direction: direction, action: action)
                } else {
                    let sysKey: SystemKey = {
                        switch direction {
                        case .up: return .up
                        case .down: return .down
                        case .left: return .left
                        case .right: return .right
                        }
                    }()
                    nativeClient.sendSystemKey(sysKey, action: action)
                }
            }
        }
    }
    
    public func sendSelect(action: KeyAction = .tap) {
        if isCurrentTargetDesktopHost {
            if action == .tap || action == .press {
                desktopClient.sendKey("enter")
            }
            return
        }
        if isCurrentTargetMac {
            MacMediaCommandDispatcher.dispatchCommand("play_pause")
            return
        }
        if isTouchpadSystemOverride {
            if androidClient.isConnected {
                androidClient.sendSelect(action: action)
                return
            } else if nativeClient.isConnected {
                nativeClient.sendSystemKey(.select, action: action)
                return
            }
        }
        if action == .press || action == .release {
            if androidClient.isConnected {
                androidClient.sendSelect(action: action)
                return
            } else if nativeClient.isConnected {
                nativeClient.sendSystemKey(.select, action: action)
                return
            }
        }
        if isLegacyScreenConnected && action == .tap {
            HSBTVOSConnectionManager.shared().sendSimulateAction(.select)
            if currentMode != .nativeOnly {
                return
            }
        }
        if currentMode == .nativeOnly {
            if androidClient.isConnected {
                androidClient.sendSelect(action: action)
            } else {
                nativeClient.sendSystemKey(.select, action: action)
            }
        } else {
            if isDirectScreenConnected {
                screenClient.send(command: .button(action: "select"))
            } else if !isLegacyScreenConnected && currentMode == .dual {
                if androidClient.isConnected {
                    androidClient.sendSelect(action: action)
                } else {
                    nativeClient.sendSystemKey(.select, action: action)
                }
            }
        }
    }
    
    // MARK: - Touchpad & Cursor
    public func sendCursorPan(dx: CGFloat, dy: CGFloat) {
        if isCurrentTargetDesktopHost {
            desktopClient.sendCursorMove(dx: dx, dy: dy)
            return
        }
        if isCurrentTargetMac { return }
        let legacyMgr = HSBTVOSConnectionManager.shared()
        // 大屏浏览通道未锁定系统接管时：发 mac_pan（tvOS 端会在弹窗或非网页界面自动转成焦点切换）
        if shouldRouteTouchpadToScreen {
            if isDirectScreenConnected {
                screenClient.send(command: .pan(dx: dx, dy: dy))
            } else if isLegacyScreenConnected {
                let scaledDx = dx * HSBRemoteConstants.browserCursorScale
                let scaledDy = dy * HSBRemoteConstants.browserCursorScale
                legacyMgr.sendPayload([
                    "action": "mac_pan",
                    "dx": scaledDx,
                    "dy": scaledDy
                ])
            }
            return
        }
        // 原生 Android TV 触控滑动 -> D-Pad 焦点切换
        if androidClient.isConnected {
            let now = Date()
            if now.timeIntervalSince(androidLastSwipeAt) > 0.35 {
                androidSwipeAccumX = 0
                androidSwipeAccumY = 0
            }
            androidLastSwipeAt = now
            androidSwipeAccumX += dx
            androidSwipeAccumY += dy
            let threshold: CGFloat = 42.0
            if abs(androidSwipeAccumX) >= threshold || abs(androidSwipeAccumY) >= threshold {
                if abs(androidSwipeAccumX) > abs(androidSwipeAccumY) {
                    androidClient.sendDPad(direction: androidSwipeAccumX > 0 ? .right : .left, action: .tap)
                } else {
                    androidClient.sendDPad(direction: androidSwipeAccumY > 0 ? .down : .up, action: .tap)
                }
                androidSwipeAccumX = 0
                androidSwipeAccumY = 0
            }
            return
        }
        // 原生 Apple TV 触控流（tvOS 主屏 / 系统设置 / 第三方 App / 系统级弹窗）：
        // 严格按照 Companion Touch 生命周期发送 phase 1(Began) -> 3(Moved) -> 4(Ended) + _touchStop
        if nativeClient.isConnected {
            let gain: CGFloat = 2.8
            if !nativeTouchSessionActive {
                nativeTouchPoint = HSBRemoteConstants.virtualCenter
                nativeTouchSessionActive = true
                nativeClient.sendTouchEvent(phase: 1, point: nativeTouchPoint)
            }
            let nextX = nativeTouchPoint.x + dx * gain
            let nextY = nativeTouchPoint.y + dy * gain
            if nextX < 10.0 || nextX > 990.0 || nextY < 10.0 || nextY > 990.0 {
                // 到达边界先抬手再回中续滑，支持连续大跨度滚动
                nativeClient.sendTouchEvent(phase: 4, point: nativeTouchPoint)
                nativeClient.sendTouchStop()
                nativeTouchPoint = HSBRemoteConstants.virtualCenter
                nativeClient.sendTouchEvent(phase: 1, point: nativeTouchPoint)
                nativeTouchPoint = CGPoint(
                    x: min(990.0, max(10.0, nativeTouchPoint.x + dx * gain)),
                    y: min(990.0, max(10.0, nativeTouchPoint.y + dy * gain))
                )
            } else {
                nativeTouchPoint = CGPoint(x: nextX, y: nextY)
            }
            nativeClient.sendTouchEvent(phase: 3, point: nativeTouchPoint)
        }
    }
    
    public func endCursorPanSession() {
        guard nativeTouchSessionActive else { return }
        nativeTouchSessionActive = false
        guard nativeClient.isConnected else { return }
        nativeClient.sendTouchEvent(phase: 4, point: nativeTouchPoint)
        nativeClient.sendTouchStop()
    }
    
    public func sendTap(mode: Int = 1, point: CGPoint? = nil) {
        if isCurrentTargetDesktopHost {
            if mode == 2 {
                desktopClient.sendMouseClick(button: "left", count: 2)
            } else if mode == 3 {
                desktopClient.sendMouseClick(button: "right", count: 1)
            } else {
                desktopClient.sendMouseClick(button: "left", count: 1)
            }
            return
        }
        if isCurrentTargetMac { return }
        let legacyMgr = HSBTVOSConnectionManager.shared()
        if shouldRouteTouchpadToScreen {
            if isDirectScreenConnected {
                screenClient.send(command: .tap(mode: mode, point: point))
            } else if isLegacyScreenConnected {
                var dict: [String: Any] = ["action": "mac_tap", "mode": mode]
                if let pt = point {
                    dict["x"] = Double(pt.x)
                    dict["y"] = Double(pt.y)
                }
                legacyMgr.sendPayload(dict)
            }
            return
        }
        if androidClient.isConnected {
            if mode == 2 || mode == 3 {
                androidClient.sendKey(.back)
            } else {
                androidClient.sendSelect(action: .tap)
            }
            return
        }
        if nativeClient.isConnected {
            // 原生系统遥控：单指轻点确认 Select，双指轻点返回 Menu
            if mode == 3 {
                nativeClient.sendSystemKey(.menu, action: .tap)
            } else {
                nativeClient.sendSystemKey(.select, action: .tap)
            }
        }
    }
    
    public func sendScroll(dx: CGFloat, dy: CGFloat) {
        if isCurrentTargetDesktopHost {
            desktopClient.sendMouseScroll(dx: dx, dy: dy)
            return
        }
        if isCurrentTargetMac { return }
        let legacyMgr = HSBTVOSConnectionManager.shared()
        if shouldRouteTouchpadToScreen {
            if isDirectScreenConnected {
                screenClient.send(command: .scroll(dx: dx, dy: dy))
            } else if isLegacyScreenConnected {
                let scaledDx = dx * HSBRemoteConstants.browserScrollScale
                let scaledDy = dy * HSBRemoteConstants.browserScrollScale
                legacyMgr.sendPayload([
                    "action": "mac_scroll",
                    "dx": scaledDx,
                    "dy": scaledDy
                ])
            }
            return
        }
        if androidClient.isConnected {
            let threshold: CGFloat = 50.0
            androidSwipeAccumX += dx
            androidSwipeAccumY += dy
            if abs(androidSwipeAccumY) >= threshold {
                androidClient.sendDPad(direction: androidSwipeAccumY > 0 ? .down : .up, action: .tap)
                androidSwipeAccumY = 0
                androidSwipeAccumX = 0
            } else if abs(androidSwipeAccumX) >= threshold {
                androidClient.sendDPad(direction: androidSwipeAccumX > 0 ? .right : .left, action: .tap)
                androidSwipeAccumX = 0
                androidSwipeAccumY = 0
            }
        } else if nativeClient.isConnected {
            let now = Date()
            if now.timeIntervalSince(nativeScrollLastAt) > 0.35 {
                nativeScrollAccumX = 0
                nativeScrollAccumY = 0
            }
            nativeScrollLastAt = now
            nativeScrollAccumX += dx
            nativeScrollAccumY += dy
            let threshold: CGFloat = 32.0
            if abs(nativeScrollAccumY) >= threshold {
                nativeClient.sendSystemKey(nativeScrollAccumY > 0 ? .down : .up, action: .tap)
                nativeScrollAccumX = 0
                nativeScrollAccumY = 0
            } else if abs(nativeScrollAccumX) >= threshold {
                nativeClient.sendSystemKey(nativeScrollAccumX > 0 ? .right : .left, action: .tap)
                nativeScrollAccumX = 0
                nativeScrollAccumY = 0
            }
        }
    }
    
    public func sendDrag(state: DragState, dx: CGFloat, dy: CGFloat) {
        if isCurrentTargetDesktopHost {
            desktopClient.sendMouseDrag(state: state, dx: dx, dy: dy)
            return
        }
        let legacyMgr = HSBTVOSConnectionManager.shared()
        if isDirectScreenConnected {
            screenClient.send(command: .drag(state: state, dx: dx, dy: dy))
        } else if isLegacyScreenConnected {
            legacyMgr.sendPayload([
                "action": "mac_drag",
                "state": state.stringValue,
                "dx": Double(dx),
                "dy": Double(dy)
            ])
        }
    }
    
    public func sendZoom(scale: CGFloat) {
        if isCurrentTargetDesktopHost {
            desktopClient.sendMouseZoom(scale: scale)
            return
        }
        let legacyMgr = HSBTVOSConnectionManager.shared()
        if isDirectScreenConnected {
            screenClient.send(command: .zoom(scale: scale))
        } else if isLegacyScreenConnected {
            legacyMgr.sendPayload(["action": "zoom", "scale": Double(scale)])
        }
    }
    
    private func jsonStringLiteral(_ text: String) -> String {
        if let data = try? JSONSerialization.data(withJSONObject: [text], options: []),
           let arrStr = String(data: data, encoding: .utf8),
           arrStr.count >= 2 {
            return String(arrStr.dropFirst().dropLast())
        }
        let escaped = text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: "\r", with: "\\r")
        return "\"\(escaped)\""
    }
    
    // MARK: - Text Input
    public func sendTextInput(text: String, isAtomicReplace: Bool = false) {
        if isCurrentTargetDesktopHost {
            desktopClient.sendText(text)
            return
        }
        if isCurrentTargetMac { return }
        if androidClient.isConnected && !isAnyScreenConnected {
            androidClient.sendText(text)
            return
        }
        let literal = jsonStringLiteral(text)
        if isAtomicReplace {
            let script = "if (document.activeElement && 'value' in document.activeElement) { document.activeElement.value = \(literal); document.activeElement.dispatchEvent(new Event('input', {bubbles:true})); }"
            coordinator.executeJavaScript(script, completion: nil)
        } else {
            let script = "if (document.activeElement) { document.execCommand('insertText', false, \(literal)); }"
            coordinator.executeJavaScript(script, completion: nil)
        }
    }
    
    public func sendKeyCommand(key: SpecialKey) {
        if isCurrentTargetDesktopHost {
            switch key {
            case .enter: desktopClient.sendKey("enter")
            case .backspace: desktopClient.sendKey("backspace")
            case .escape: desktopClient.sendKey("escape")
            case .space: desktopClient.sendKey("space")
            }
            return
        }
        if isCurrentTargetMac {
            switch key {
            case .enter, .space:
                MacMediaCommandDispatcher.dispatchCommand("play_pause")
            case .escape:
                MacMediaCommandDispatcher.dispatchCommand("mute")
            case .backspace:
                break
            }
            return
        }
        if androidClient.isConnected && (currentMode == .nativeOnly || !isAnyScreenConnected) {
            androidClient.sendSpecialKey(key)
            return
        }
        if currentMode == .nativeOnly {
            switch key {
            case .enter:
                nativeClient.sendSystemKey(.select)
            case .escape:
                nativeClient.sendSystemKey(.menu)
            case .backspace, .space:
                break
            }
        } else {
            switch key {
            case .backspace:
                let script = "if (document.activeElement) { document.execCommand('delete'); }"
                coordinator.executeJavaScript(script, completion: nil)
            case .enter:
                screenClient.send(command: .button(action: "select"))
            case .escape:
                screenClient.send(command: .button(action: "menu"))
            case .space:
                sendTextInput(text: " ")
            }
        }
    }
    
    // MARK: - System Keys (全量支持短按、长按按下/释放动作)
    public func sendSystemKey(_ key: SystemKey, action: KeyAction = .tap) {
        if isCurrentTargetDesktopHost {
            guard action == .tap || action == .press else { return }
            switch key {
            case .home: desktopClient.sendRemoteAction("show_desktop")
            case .menu: desktopClient.sendKey("escape")
            case .volumeUp: desktopClient.sendRemoteAction("vol_up")
            case .volumeDown: desktopClient.sendRemoteAction("vol_down")
            case .mute: desktopClient.sendRemoteAction("mute")
            case .playPause: desktopClient.sendRemoteAction("play_pause")
            case .up: desktopClient.sendKey("up")
            case .down: desktopClient.sendKey("down")
            case .left: desktopClient.sendKey("left")
            case .right: desktopClient.sendKey("right")
            case .select: desktopClient.sendKey("enter")
            case .power: desktopClient.sendPowerAction("lock")
            }
            return
        }
        if isCurrentTargetMac {
            switch key {
            case .home:
                MacMediaCommandDispatcher.dispatchCommand("home")
            case .menu:
                MacMediaCommandDispatcher.dispatchCommand("back")
            case .volumeUp:
                MacMediaCommandDispatcher.dispatchCommand("volume_up")
            case .volumeDown:
                MacMediaCommandDispatcher.dispatchCommand("volume_down")
            case .mute:
                MacMediaCommandDispatcher.dispatchCommand("mute")
            case .playPause:
                MacMediaCommandDispatcher.dispatchCommand("play_pause")
            case .up:
                MacMediaCommandDispatcher.dispatchCommand("up")
            case .down:
                MacMediaCommandDispatcher.dispatchCommand("down")
            case .left:
                MacMediaCommandDispatcher.dispatchCommand("left")
            case .right:
                MacMediaCommandDispatcher.dispatchCommand("right")
            case .select:
                MacMediaCommandDispatcher.dispatchCommand("select")
            case .power:
                MacMediaCommandDispatcher.dispatchCommand("mute")
            }
            return
        }
        if isLegacyScreenConnected && action == .tap {
            switch key {
            case .home:
                // 系统桌面 Home 键不发往网页主页，交由下方原生系统通道回电视桌面
                break
            case .menu:
                if !isTouchpadSystemOverride {
                    HSBTVOSConnectionManager.shared().sendSimulateAction(.menu)
                }
            case .volumeUp:
                HSBTVOSConnectionManager.shared().sendSimulateAction(.volumeUp)
            case .volumeDown:
                HSBTVOSConnectionManager.shared().sendSimulateAction(.volumeDown)
            case .mute:
                HSBTVOSConnectionManager.shared().sendSimulateAction(.toggleMute)
            case .playPause:
                HSBTVOSConnectionManager.shared().sendSimulateAction(.play)
            default:
                break
            }
        }
        
        // 若连接着原生 Android TV，直接优先透传原生系统指令（支持完整短按与长按）
        if androidClient.isConnected {
            let shouldUseAndroidNative: Bool = {
                if currentMode == .nativeOnly || !isAnyScreenConnected {
                    return true
                }
                // 在双模中，硬件音量、静音、电源始终交由 Android TV 系统底层协议执行
                switch key {
                case .volumeUp, .volumeDown, .mute, .power:
                    return true
                default:
                    return false
                }
            }()
            if shouldUseAndroidNative {
                if key == .home {
                    setTouchpadSystemOverride(true)
                }
                androidClient.sendSystemKey(key, action: action)
                return
            }
        }
        
        switch key {
        case .home:
            if nativeClient.isConnected {
                setTouchpadSystemOverride(true)
                nativeClient.sendSystemKey(.home, action: action)
            } else if isAnyScreenConnected && currentMode == .screenOnly {
                if action == .tap {
                    screenClient.send(command: .pageAction(action: .home))
                }
            } else if currentMode != .screenOnly {
                nativeClient.sendSystemKey(.home, action: action)
            } else {
                screenClient.send(command: .pageAction(action: .home))
            }
        case .menu:
            if isTouchpadSystemOverride && nativeClient.isConnected {
                nativeClient.sendSystemKey(.menu, action: action)
            } else if currentMode == .screenOnly || (isAnyScreenConnected && !nativeClient.isConnected) {
                if action == .tap {
                    screenClient.send(command: .button(action: "menu"))
                }
            } else {
                nativeClient.sendSystemKey(.menu, action: action)
            }
        case .volumeUp:
            if currentMode == .nativeOnly || (nativeClient.isConnected && !isAnyScreenConnected) {
                nativeClient.sendSystemKey(.volumeUp, action: action)
            } else {
                screenClient.send(command: .volume(action: "volume_up", value: nil))
            }
        case .volumeDown:
            if currentMode == .nativeOnly || (nativeClient.isConnected && !isAnyScreenConnected) {
                nativeClient.sendSystemKey(.volumeDown, action: action)
            } else {
                screenClient.send(command: .volume(action: "volume_down", value: nil))
            }
        case .mute:
            if currentMode == .nativeOnly || (nativeClient.isConnected && !isAnyScreenConnected) {
                nativeClient.sendMRPMuteToggle()
            } else {
                screenClient.send(command: .volume(action: "toggle_mute", value: nil))
            }
        case .power:
            nativeClient.sendSystemKey(.power, action: action)
        case .playPause:
            if currentMode == .screenOnly || (isAnyScreenConnected && !nativeClient.isConnected) {
                if action == .tap {
                    screenClient.send(command: .media(action: .play, value: nil))
                }
            } else {
                nativeClient.sendSystemKey(.playPause, action: action)
            }
        case .up:
            if isAnyScreenConnected && !nativeClient.isConnected {
                if action == .tap { screenClient.send(command: .button(action: "up")) }
            } else {
                nativeClient.sendSystemKey(.up, action: action)
            }
        case .down:
            if isAnyScreenConnected && !nativeClient.isConnected {
                if action == .tap { screenClient.send(command: .button(action: "down")) }
            } else {
                nativeClient.sendSystemKey(.down, action: action)
            }
        case .left:
            if isAnyScreenConnected && !nativeClient.isConnected {
                if action == .tap { screenClient.send(command: .button(action: "left")) }
            } else {
                nativeClient.sendSystemKey(.left, action: action)
            }
        case .right:
            if isAnyScreenConnected && !nativeClient.isConnected {
                if action == .tap { screenClient.send(command: .button(action: "right")) }
            } else {
                nativeClient.sendSystemKey(.right, action: action)
            }
        case .select:
            if isAnyScreenConnected && !nativeClient.isConnected {
                if action == .tap { screenClient.send(command: .button(action: "select")) }
            } else {
                nativeClient.sendSystemKey(.select, action: action)
            }
        }
    }
    
    /// 发送系统按键真实长按手势（按下并持续 duration 秒后自动松开，tvOS 原生支持长按响应）
    public func sendLongPressKey(_ key: SystemKey, duration: TimeInterval = 0.8) {
        if key == .playPause && shouldRouteTouchpadToScreen {
            if isDirectScreenConnected {
                screenClient.send(command: .raw(payload: ["action": "open_player"]))
                return
            } else if isLegacyScreenConnected {
                HSBTVOSConnectionManager.shared().sendPayload(["action": "open_player"])
                return
            }
        }
        sendSystemKey(key, action: .press)
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
            self?.sendSystemKey(key, action: .release)
        }
    }
    
    /// 发送确定/OK 键真实长按手势（呼出上下文菜单、编辑模式）
    public func sendLongPressSelect(duration: TimeInterval = 0.8) {
        sendSelect(action: .press)
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
            self?.sendSelect(action: .release)
        }
    }
    
    // MARK: - Screen Browser Actions
    public func sendPageAction(_ action: PageAction) {
        if isAnyScreenConnected {
            setTouchpadSystemOverride(false)
        }
        let legacyMgr = HSBTVOSConnectionManager.shared()
        // 核心修复：严格单发大屏导航命令，绝不同时通过直连与 legacy 发送两次
        if isDirectScreenConnected {
            screenClient.send(command: .pageAction(action: action))
        } else if isLegacyScreenConnected {
            switch action {
            case .back:
                legacyMgr.sendSimulateAction(.pageBack)
            case .forward:
                legacyMgr.sendSimulateAction(.pageForward)
            case .reload:
                legacyMgr.sendSimulateAction(.pageReload)
            case .home:
                legacyMgr.sendSimulateAction(.pageHome)
            }
        } else if androidClient.isConnected {
            switch action {
            case .back:
                androidClient.sendKey(.back)
            case .forward:
                androidClient.sendDPad(direction: .right, action: .tap)
            case .reload:
                androidClient.sendKey(.refresh)
            case .home:
                androidClient.sendKey(.home)
            }
        } else {
            // 降级：仅在大屏通道未连接时，转译为系统按键
            switch action {
            case .back:
                nativeClient.sendSystemKey(.menu)
            case .forward:
                sendDPad(direction: .right, action: .tap)
            case .reload:
                sendSelect(action: .tap)
            case .home:
                nativeClient.sendSystemKey(.home)
            }
        }
    }
    
    /// 打开糖葫芦浏览器菜单（首页展开侧边栏：输入网址/搜索/扫码；网页打开高级菜单：翻译/字号/分辨率/UA/清缓存/退出）
    public func sendBrowserMenu() {
        if isDirectScreenConnected {
            screenClient.send(command: .raw(payload: ["action": "show_menu"]))
        } else if isLegacyScreenConnected {
            HSBTVOSConnectionManager.shared().sendPayload(["action": "show_menu"])
        } else if androidClient.isConnected {
            androidClient.sendSystemKey(.playPause, action: .tap)
        } else if nativeClient.isConnected {
            nativeClient.sendSystemKey(.playPause, action: .tap)
        }
    }
    
    /// 打开糖葫芦浏览器光标模式选择器（点击 / 滚动 / 触控 / 拖拽 / 强力点击 / 原生点击）
    public func sendCursorModePicker() {
        if isDirectScreenConnected {
            screenClient.send(command: .raw(payload: ["action": "cursor_mode"]))
        } else if isLegacyScreenConnected {
            HSBTVOSConnectionManager.shared().sendPayload(["action": "cursor_mode"])
        }
    }
}
