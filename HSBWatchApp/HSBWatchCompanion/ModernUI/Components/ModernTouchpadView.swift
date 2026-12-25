//
//  ModernTouchpadView.swift
//  HSBWatchCompanion
//
//  基于 UIKit 高精度手势引擎实现的现代化仿 MacBook 触控板。
//  精准分离：单指滑动光标 (onPan)、双指无级滚动页面 (onScroll / mac_scroll)、
//  单指轻点 (单击)、双指轻点 (返回/右键)、双指捏合缩放 (onZoom)、
//  三指轻扫 (后退/前进/回桌面/展开菜单)、三指轻点 (播放/暂停) 与物理惯性平滑衰减。
//

import SwiftUI
import UIKit

/// 触控板灵敏度档位，区分桌面标准模式与大屏浏览器精密阻尼模式。
public enum TouchpadSensitivityProfile: Sendable, Equatable {
    case standard
    case browserPrecision
}

/// 触控板运动曲线与惯性参数计算器（纯函数实现，便于精确调校与测试验证）。
public enum TouchpadMotionShaper {
    public enum AxisKind: Sendable {
        case pan
        case scroll
    }

    public struct InertiaConfig: Sendable, Equatable {
        public let speedThreshold: CGFloat
        public let velocityScale: CGFloat
        public let totalSteps: Int
        public let stepDecay: CGFloat

        public init(speedThreshold: CGFloat, velocityScale: CGFloat, totalSteps: Int, stepDecay: CGFloat) {
            self.speedThreshold = speedThreshold
            self.velocityScale = velocityScale
            self.totalSteps = totalSteps
            self.stepDecay = stepDecay
        }
    }

    /// 对单帧手势增量应用灵敏度与非线性速度响应曲线。
    public static func shapeDelta(
        dx: CGFloat,
        dy: CGFloat,
        kind: AxisKind,
        profile: TouchpadSensitivityProfile
    ) -> (CGFloat, CGFloat) {
        guard profile == .browserPrecision else {
            return (dx, dy)
        }
        let magnitude = hypot(dx, dy)
        guard magnitude > 0 else {
            return (0, 0)
        }
        let gain: CGFloat
        switch kind {
        case .pan:
            if magnitude <= 2.5 {
                gain = 0.62
            } else if magnitude <= 12.0 {
                let ratio = (magnitude - 2.5) / 9.5
                gain = 0.62 + ratio * (1.00 - 0.62)
            } else {
                gain = min(1.38, 1.00 + (magnitude - 12.0) * 0.025)
            }
        case .scroll:
            if magnitude <= 10.0 {
                gain = 0.68
            } else {
                gain = min(0.95, 0.68 + (magnitude - 10.0) * 0.015)
            }
        }
        return (dx * gain, dy * gain)
    }

    /// 返回不同场景与手势类型对应的抬手惯性衰减参数。
    public static func inertiaConfig(
        isTwoFinger: Bool,
        profile: TouchpadSensitivityProfile
    ) -> InertiaConfig {
        switch profile {
        case .standard:
            return InertiaConfig(
                speedThreshold: 100.0,
                velocityScale: 0.35,
                totalSteps: 8,
                stepDecay: 0.85
            )
        case .browserPrecision:
            if isTwoFinger {
                return InertiaConfig(
                    speedThreshold: 280.0,
                    velocityScale: 0.14,
                    totalSteps: 5,
                    stepDecay: 0.78
                )
            }
            return InertiaConfig(
                speedThreshold: 260.0,
                velocityScale: 0.18,
                totalSteps: 6,
                stepDecay: 0.80
            )
        }
    }
}

/// 三指轻扫方向（对齐 MacBook 触控板多指导航手势）
public enum TouchpadThreeFingerSwipeDirection: Sendable, Equatable {
    case left
    case right
    case up
    case down
}

public struct ModernTouchpadView: View {
    public var isFullScreen: Binding<Bool>?
    public var sensitivityProfile: TouchpadSensitivityProfile
    public var idleHintText: String?
    public var onPan: ((CGFloat, CGFloat) -> Void)?
    public var onPanEnded: (() -> Void)?
    public var onTap: ((Int, CGPoint?) -> Void)?
    public var onLongPress: ((CGPoint) -> Void)?
    public var onScroll: ((CGFloat, CGFloat) -> Void)?
    public var onDrag: ((DragState, CGFloat, CGFloat) -> Void)?
    public var onZoom: ((CGFloat) -> Void)?
    public var onThreeFingerSwipe: ((TouchpadThreeFingerSwipeDirection) -> Void)?
    public var onThreeFingerTap: (() -> Void)?
    
    // 虚拟 1000x1000 空间坐标
    @State private var virtualX: CGFloat = 500.0
    @State private var virtualY: CGFloat = 500.0
    
    // 惯性滑动状态
    @State private var velocityX: CGFloat = 0.0
    @State private var velocityY: CGFloat = 0.0
    @State private var isInTwoFingerScroll: Bool = false
    @State private var isDraggingActive: Bool = false
    @State private var inertiaTimer: Timer? = nil
    @State private var lastTouchLocation: CGPoint? = nil
    @State private var isTouching: Bool = false
    @State private var transientHudText: String? = nil
    @State private var transientHudIcon: String? = nil
    @State private var hudDismissWorkItem: DispatchWorkItem? = nil
    
    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)
    private let mediumHaptic = UIImpactFeedbackGenerator(style: .medium)
    private let heavyHaptic = UIImpactFeedbackGenerator(style: .heavy)
    
    public init(
        isFullScreen: Binding<Bool>? = nil,
        sensitivityProfile: TouchpadSensitivityProfile = .standard,
        idleHintText: String? = nil,
        onPan: ((CGFloat, CGFloat) -> Void)? = nil,
        onPanEnded: (() -> Void)? = nil,
        onTap: ((Int, CGPoint?) -> Void)? = nil,
        onLongPress: ((CGPoint) -> Void)? = nil,
        onScroll: ((CGFloat, CGFloat) -> Void)? = nil,
        onDrag: ((DragState, CGFloat, CGFloat) -> Void)? = nil,
        onZoom: ((CGFloat) -> Void)? = nil,
        onThreeFingerSwipe: ((TouchpadThreeFingerSwipeDirection) -> Void)? = nil,
        onThreeFingerTap: (() -> Void)? = nil
    ) {
        self.isFullScreen = isFullScreen
        self.sensitivityProfile = sensitivityProfile
        self.idleHintText = idleHintText
        self.onPan = onPan
        self.onPanEnded = onPanEnded
        self.onTap = onTap
        self.onLongPress = onLongPress
        self.onScroll = onScroll
        self.onDrag = onDrag
        self.onZoom = onZoom
        self.onThreeFingerSwipe = onThreeFingerSwipe
        self.onThreeFingerTap = onThreeFingerTap
    }
    
    public var body: some View {
        GeometryReader { geometry in
            ZStack {
                // 触控板背景底盘
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color(UIColor.secondarySystemBackground),
                                Color(UIColor.tertiarySystemBackground)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(Color.white.opacity(0.12), lineWidth: 1.5)
                    )
                    .shadow(color: Color.black.opacity(0.15), radius: 12, x: 0, y: 6)
                
                // 触控微操视觉参考线与手势瞬间浮层反馈 (HUD)
                VStack(spacing: 8) {
                    if let hudText = transientHudText {
                        HStack(spacing: 6) {
                            if let icon = transientHudIcon {
                                Image(systemName: icon)
                                    .font(.system(size: 14, weight: .bold))
                            }
                            Text(hudText)
                                .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(Color.black.opacity(0.62))
                                .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 1))
                        )
                        .transition(.scale(scale: 0.88).combined(with: .opacity))
                    } else {
                        Image(systemName: isInTwoFingerScroll ? "arrow.up.and.down" : "cursorarrow.motionlines")
                            .font(.system(size: 28, weight: .light))
                            .foregroundColor(isInTwoFingerScroll ? Color.accentColor : Color.primary.opacity(0.32))
                            .animation(.easeInOut(duration: 0.15), value: isInTwoFingerScroll)
                        
                        Text(touchpadStatusText)
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundColor(isInTwoFingerScroll ? Color.accentColor : Color.primary.opacity(0.4))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                    }
                }
                .animation(.spring(response: 0.24, dampingFraction: 0.82), value: transientHudText)
                
                // 触控点动态指示器
                if isTouching, let loc = lastTouchLocation {
                    Circle()
                        .fill((isDraggingActive ? Color.orange : (isInTwoFingerScroll ? Color.green : Color.accentColor)).opacity(0.35))
                        .frame(width: isDraggingActive ? 48 : (isInTwoFingerScroll ? 44 : 36), height: isDraggingActive ? 48 : (isInTwoFingerScroll ? 44 : 36))
                        .position(loc)
                        .transition(.scale.combined(with: .opacity))
                }
                
                // UIKit 高精度多指手势识别层
                NativeTouchpadGestureOverlay(
                    onOneFingerPan: { dx, dy in
                        handleOneFingerPan(dx: dx, dy: dy)
                    },
                    onTwoFingerPan: { dx, dy in
                        handleTwoFingerPan(dx: dx, dy: dy)
                    },
                    onPanEnded: { location, vx, vy, isTwoFinger in
                        handlePanEnded(location: location, vx: vx, vy: vy, isTwoFinger: isTwoFinger)
                    },
                    onOneFingerTap: { pt in
                        lightHaptic.impactOccurred()
                        onTap?(1, pt)
                    },
                    onTwoFingerTap: { pt in
                        lightHaptic.impactOccurred()
                        showTransientHud("返回", icon: "arrow.uturn.backward")
                        onTap?(3, pt)
                    },
                    onThreeFingerSwipe: { direction in
                        mediumHaptic.impactOccurred()
                        switch direction {
                        case .right:
                            showTransientHud("网页后退", icon: "chevron.backward")
                        case .left:
                            showTransientHud("网页前进", icon: "chevron.forward")
                        case .up:
                            showTransientHud("回到桌面", icon: "house.fill")
                        case .down:
                            showTransientHud("展开菜单", icon: "line.3.horizontal")
                        }
                        onThreeFingerSwipe?(direction)
                    },
                    onThreeFingerTap: {
                        mediumHaptic.impactOccurred()
                        showTransientHud("播放 / 暂停", icon: "playpause.fill")
                        onThreeFingerTap?()
                    },
                    onLongPress: { pt in
                        if let onLongPress = onLongPress {
                            onLongPress(pt)
                        } else {
                            DualModeRemoteCoordinator.shared.sendLongPressSelect()
                        }
                    },
                    onDrag: { state, dx, dy in
                        if state == .began {
                            isDraggingActive = true
                            heavyHaptic.prepare()
                            heavyHaptic.impactOccurred()
                        } else if state == .ended {
                            isDraggingActive = false
                            lightHaptic.impactOccurred()
                        }
                        if let onDrag = onDrag {
                            onDrag(state, dx, dy)
                        } else {
                            DualModeRemoteCoordinator.shared.sendDrag(state: state, dx: dx, dy: dy)
                        }
                    },
                    onZoom: { scale in
                        onZoom?(scale)
                    },
                    onTouchStateChanged: { touching, loc in
                        let wasTouching = self.isTouching
                        self.isTouching = touching
                        self.lastTouchLocation = loc
                        if touching && !wasTouching {
                            stopInertia()
                            lightHaptic.prepare()
                        } else if !touching {
                            self.isInTwoFingerScroll = false
                            self.isDraggingActive = false
                        }
                    }
                )
                .accessibilityIdentifier("web_touchpad_surface")
                
                // 右上角全屏触控切换按钮 (置于手势层上方，确保点击即刻触发全屏/退出全屏)
                if let fullScreenBinding = isFullScreen {
                    VStack {
                        HStack {
                            Spacer()
                            Button(action: {
                                mediumHaptic.impactOccurred()
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                    fullScreenBinding.wrappedValue.toggle()
                                }
                                NotificationCenter.default.post(
                                    name: Notification.Name("HSBTrackpadFullScreenChangedNotification"),
                                    object: nil,
                                    userInfo: ["isFullScreen": fullScreenBinding.wrappedValue]
                                )
                            }) {
                                HStack(spacing: 4) {
                                    Image(systemName: fullScreenBinding.wrappedValue ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                                        .font(.system(size: 11, weight: .bold))
                                    Text(fullScreenBinding.wrappedValue ? "退出全屏" : "全屏")
                                        .font(.system(size: 11.5, weight: .semibold))
                                }
                                .foregroundColor(.white.opacity(0.92))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .fill(fullScreenBinding.wrappedValue ? Color(red: 224.0 / 255.0, green: 36.0 / 255.0, blue: 56.0 / 255.0).opacity(0.88) : Color.black.opacity(0.45))
                                        .overlay(
                                            Capsule().stroke(Color.white.opacity(0.18), lineWidth: 1)
                                        )
                                )
                            }
                            .accessibilityIdentifier(fullScreenBinding.wrappedValue ? "mac_exit_fullscreen_trackpad_button" : "mac_fullscreen_trackpad_button")
                            .accessibilityLabel(fullScreenBinding.wrappedValue ? "退出全屏" : "全屏触控")
                        }
                        .padding(.top, 10)
                        .padding(.trailing, 12)
                        Spacer()
                    }
                }
            }
        }
    }
    
    private var touchpadStatusText: String {
        if isDraggingActive {
            return "🎯 拖拽锁定中 · 滑动以拖动"
        } else if isInTwoFingerScroll {
            return "双指无级滚动中"
        } else if isTouching {
            return "单指光标微操中"
        } else {
            return idleHintText ?? "单指滑动光标 · 轻点确认 · 双指滚动或返回"
        }
    }
    
    // MARK: - Handlers
    private func handleOneFingerPan(dx: CGFloat, dy: CGFloat) {
        isInTwoFingerScroll = false
        let (shapedDx, shapedDy) = TouchpadMotionShaper.shapeDelta(
            dx: dx,
            dy: dy,
            kind: .pan,
            profile: sensitivityProfile
        )
        virtualX += shapedDx
        virtualY += shapedDy
        if virtualX < 0 || virtualX > 1000 || virtualY < 0 || virtualY > 1000 {
            virtualX = 500.0
            virtualY = 500.0
        }
        onPan?(shapedDx, shapedDy)
    }
    
    private func handleTwoFingerPan(dx: CGFloat, dy: CGFloat) {
        isInTwoFingerScroll = true
        let (shapedDx, shapedDy) = TouchpadMotionShaper.shapeDelta(
            dx: dx,
            dy: dy,
            kind: .scroll,
            profile: sensitivityProfile
        )
        // 修正滚动方向：双指下滑(dy>0)驱动大屏页面向下滚动(scrollBy 0, +dy)；双指上滑(dy<0)向上滚动
        // 双指右滑(dx>0)向右滚动；双指左滑(dx<0)向左滚动，与大屏视野和遥控直觉完全保持同向一致
        onScroll?(shapedDx, shapedDy)
    }
    
    private func handlePanEnded(location: CGPoint, vx: CGFloat, vy: CGFloat, isTwoFinger: Bool) {
        isTouching = false
        lastTouchLocation = nil
        velocityX = vx
        velocityY = vy
        
        let config = TouchpadMotionShaper.inertiaConfig(isTwoFinger: isTwoFinger, profile: sensitivityProfile)
        let speed = hypot(vx, vy)
        if speed > config.speedThreshold {
            // 抬手触发二次缓出惯性平滑滑动（浏览器模式提高阈值并收敛冲量，防止微操飘移）
            startQuadEaseOutInertia(isTwoFinger: isTwoFinger, config: config)
        } else {
            onPanEnded?()
        }
        isInTwoFingerScroll = false
    }
    
    // MARK: - 二次缓出惯性滑动算法 (Quad Ease-Out Glide)
    private func startQuadEaseOutInertia(isTwoFinger: Bool, config: TouchpadMotionShaper.InertiaConfig) {
        stopInertia()
        
        var step = 0
        let totalSteps = config.totalSteps
        var currentVx = velocityX * config.velocityScale
        var currentVy = velocityY * config.velocityScale
        
        inertiaTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { timer in
            step += 1
            if step > totalSteps || (abs(currentVx) < 1.0 && abs(currentVy) < 1.0) {
                timer.invalidate()
                inertiaTimer = nil
                onPanEnded?()
                return
            }
            
            let t = CGFloat(step) / CGFloat(totalSteps)
            let decay = 1.0 - t * t
            let stepDx = (currentVx / 60.0) * decay
            let stepDy = (currentVy / 60.0) * decay
            
            if isTwoFinger {
                onScroll?(stepDx, stepDy)
            } else {
                onPan?(stepDx, stepDy)
            }
            
            currentVx *= config.stepDecay
            currentVy *= config.stepDecay
        }
    }
    
    private func showTransientHud(_ text: String, icon: String? = nil) {
        hudDismissWorkItem?.cancel()
        transientHudIcon = icon
        transientHudText = text
        let work = DispatchWorkItem {
            transientHudText = nil
            transientHudIcon = nil
        }
        hudDismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.72, execute: work)
    }
    
    private func stopInertia() {
        let wasRunning = inertiaTimer != nil
        inertiaTimer?.invalidate()
        inertiaTimer = nil
        velocityX = 0
        velocityY = 0
        if wasRunning {
            onPanEnded?()
        }
    }
}

// MARK: - UIKit 多指手势识别封装
private struct NativeTouchpadGestureOverlay: UIViewRepresentable {
    var onOneFingerPan: (CGFloat, CGFloat) -> Void
    var onTwoFingerPan: (CGFloat, CGFloat) -> Void
    var onPanEnded: (CGPoint, CGFloat, CGFloat, Bool) -> Void
    var onOneFingerTap: (CGPoint) -> Void
    var onTwoFingerTap: (CGPoint) -> Void
    var onThreeFingerSwipe: ((TouchpadThreeFingerSwipeDirection) -> Void)?
    var onThreeFingerTap: (() -> Void)?
    var onLongPress: (CGPoint) -> Void
    var onDrag: ((DragState, CGFloat, CGFloat) -> Void)?
    var onZoom: (CGFloat) -> Void
    var onTouchStateChanged: (Bool, CGPoint?) -> Void
    
    func makeUIView(context: Context) -> UIView {
        let view = TouchpadOverlayUIView()
        view.backgroundColor = .clear
        view.coordinator = context.coordinator
        
        // 1. 单指移动平移手势
        let oneFingerPan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleOneFingerPan(_:)))
        oneFingerPan.minimumNumberOfTouches = 1
        oneFingerPan.maximumNumberOfTouches = 1
        oneFingerPan.delegate = context.coordinator
        view.addGestureRecognizer(oneFingerPan)
        
        // 2. 双指滚动平移手势
        let twoFingerPan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTwoFingerPan(_:)))
        twoFingerPan.minimumNumberOfTouches = 2
        twoFingerPan.maximumNumberOfTouches = 2
        twoFingerPan.delegate = context.coordinator
        view.addGestureRecognizer(twoFingerPan)
        
        // 3. 单指轻点
        let singleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleSingleTap(_:)))
        singleTap.numberOfTapsRequired = 1
        singleTap.numberOfTouchesRequired = 1
        singleTap.delegate = context.coordinator
        singleTap.require(toFail: oneFingerPan)
        view.addGestureRecognizer(singleTap)
        
        // 4. 双指轻点 (右键)
        let twoFingerTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTwoFingerTap(_:)))
        twoFingerTap.numberOfTapsRequired = 1
        twoFingerTap.numberOfTouchesRequired = 2
        twoFingerTap.delegate = context.coordinator
        twoFingerTap.require(toFail: twoFingerPan)
        view.addGestureRecognizer(twoFingerTap)
        
        // 5. 缩放手势
        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePinch(_:)))
        pinch.delegate = context.coordinator
        view.addGestureRecognizer(pinch)
        
        // 6. 单指长按与拖拽 (0.35s 快速触觉响应，放宽 allowableMovement 避免长按抖动导致进入拖拽失败)
        let longPress = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleLongPress(_:)))
        longPress.minimumPressDuration = 0.35
        longPress.allowableMovement = 16.0
        longPress.numberOfTouchesRequired = 1
        longPress.delegate = context.coordinator
        view.addGestureRecognizer(longPress)
        
        // 7. 三指轻扫（MacBook 风格多指手势：右滑后退 / 左滑前进 / 上滑回桌面 / 下滑开菜单）
        let threeSwipeConfigs: [(UISwipeGestureRecognizer.Direction, Selector)] = [
            (.left, #selector(Coordinator.handleThreeFingerSwipeLeft(_:))),
            (.right, #selector(Coordinator.handleThreeFingerSwipeRight(_:))),
            (.up, #selector(Coordinator.handleThreeFingerSwipeUp(_:))),
            (.down, #selector(Coordinator.handleThreeFingerSwipeDown(_:)))
        ]
        var threeSwipes: [UISwipeGestureRecognizer] = []
        for (direction, selector) in threeSwipeConfigs {
            let swipe = UISwipeGestureRecognizer(target: context.coordinator, action: selector)
            swipe.numberOfTouchesRequired = 3
            swipe.direction = direction
            swipe.delegate = context.coordinator
            view.addGestureRecognizer(swipe)
            threeSwipes.append(swipe)
        }
        
        // 8. 三指轻点（播放 / 暂停）
        let threeFingerTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleThreeFingerTap(_:)))
        threeFingerTap.numberOfTapsRequired = 1
        threeFingerTap.numberOfTouchesRequired = 3
        threeFingerTap.delegate = context.coordinator
        for swipe in threeSwipes {
            threeFingerTap.require(toFail: swipe)
        }
        view.addGestureRecognizer(threeFingerTap)
        
        return view
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.parent = self
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }
    
    class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: NativeTouchpadGestureOverlay
        var isLongPressDragging: Bool = false
        var lastDragLocation: CGPoint? = nil
        
        init(parent: NativeTouchpadGestureOverlay) {
            self.parent = parent
        }
        
        @objc func handleOneFingerPan(_ recognizer: UIPanGestureRecognizer) {
            if isLongPressDragging { return }
            guard let view = recognizer.view else { return }
            let loc = recognizer.location(in: view)
            
            switch recognizer.state {
            case .began:
                let initial = recognizer.translation(in: view)
                recognizer.setTranslation(.zero, in: view)
                parent.onTouchStateChanged(true, loc)
                if abs(initial.x) > 0.1 || abs(initial.y) > 0.1 {
                    parent.onOneFingerPan(initial.x, initial.y)
                }
            case .changed:
                let translation = recognizer.translation(in: view)
                recognizer.setTranslation(.zero, in: view)
                parent.onTouchStateChanged(true, loc)
                parent.onOneFingerPan(translation.x, translation.y)
            case .ended, .cancelled:
                let velocity = recognizer.velocity(in: view)
                parent.onPanEnded(loc, velocity.x, velocity.y, false)
            default:
                break
            }
        }
        
        @objc func handleTwoFingerPan(_ recognizer: UIPanGestureRecognizer) {
            if recognizer.numberOfTouches > 2 { return }
            guard let view = recognizer.view else { return }
            let loc = recognizer.location(in: view)
            
            switch recognizer.state {
            case .began:
                recognizer.setTranslation(.zero, in: view)
                parent.onTouchStateChanged(true, loc)
            case .changed:
                let translation = recognizer.translation(in: view)
                recognizer.setTranslation(.zero, in: view)
                parent.onTouchStateChanged(true, loc)
                parent.onTwoFingerPan(translation.x, translation.y)
            case .ended, .cancelled:
                let velocity = recognizer.velocity(in: view)
                parent.onPanEnded(loc, velocity.x, velocity.y, true)
            default:
                break
            }
        }
        
        @objc func handleSingleTap(_ recognizer: UITapGestureRecognizer) {
            guard let view = recognizer.view else { return }
            let loc = recognizer.location(in: view)
            parent.onOneFingerTap(loc)
        }
        
        @objc func handleTwoFingerTap(_ recognizer: UITapGestureRecognizer) {
            guard let view = recognizer.view else { return }
            let loc = recognizer.location(in: view)
            parent.onTwoFingerTap(loc)
        }
        
        @objc func handleThreeFingerSwipeLeft(_ recognizer: UISwipeGestureRecognizer) {
            guard recognizer.state == .ended else { return }
            parent.onThreeFingerSwipe?(.left)
        }
        
        @objc func handleThreeFingerSwipeRight(_ recognizer: UISwipeGestureRecognizer) {
            guard recognizer.state == .ended else { return }
            parent.onThreeFingerSwipe?(.right)
        }
        
        @objc func handleThreeFingerSwipeUp(_ recognizer: UISwipeGestureRecognizer) {
            guard recognizer.state == .ended else { return }
            parent.onThreeFingerSwipe?(.up)
        }
        
        @objc func handleThreeFingerSwipeDown(_ recognizer: UISwipeGestureRecognizer) {
            guard recognizer.state == .ended else { return }
            parent.onThreeFingerSwipe?(.down)
        }
        
        @objc func handleThreeFingerTap(_ recognizer: UITapGestureRecognizer) {
            guard recognizer.state == .ended else { return }
            parent.onThreeFingerTap?()
        }
        
        @objc func handleLongPress(_ recognizer: UILongPressGestureRecognizer) {
            guard let view = recognizer.view else { return }
            let loc = recognizer.location(in: view)
            
            switch recognizer.state {
            case .began:
                isLongPressDragging = true
                lastDragLocation = loc
                parent.onTouchStateChanged(true, loc)
                parent.onLongPress(loc)
                parent.onDrag?(.began, 0, 0)
            case .changed:
                guard isLongPressDragging, let last = lastDragLocation else { return }
                let dx = loc.x - last.x
                let dy = loc.y - last.y
                lastDragLocation = loc
                parent.onTouchStateChanged(true, loc)
                parent.onDrag?(.changed, dx, dy)
            case .ended, .cancelled:
                if isLongPressDragging {
                    isLongPressDragging = false
                    lastDragLocation = nil
                    parent.onTouchStateChanged(false, nil)
                    parent.onDrag?(.ended, 0, 0)
                }
            default:
                break
            }
        }
        
        @objc func handlePinch(_ recognizer: UIPinchGestureRecognizer) {
            if recognizer.state == .changed {
                parent.onZoom(recognizer.scale)
                recognizer.scale = 1.0
            }
        }
        
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            if gestureRecognizer is UIPinchGestureRecognizer || otherGestureRecognizer is UIPinchGestureRecognizer {
                return true
            }
            // 允许单指长按拖拽与单指平移共存（handleOneFingerPan 内已通过 isLongPressDragging 自动让权），
            // 防止用户长按微颤时被 pan 提前抢断导致无法触发滑块拖拽锁定
            if (gestureRecognizer is UILongPressGestureRecognizer && otherGestureRecognizer is UIPanGestureRecognizer) ||
               (gestureRecognizer is UIPanGestureRecognizer && otherGestureRecognizer is UILongPressGestureRecognizer) {
                return true
            }
            return false
        }
    }
}

private class TouchpadOverlayUIView: UIView {
    weak var coordinator: NativeTouchpadGestureOverlay.Coordinator?
}

#if DEBUG
#Preview("Apple Glass 触控板") {
    ZStack {
        DuoPalette.canvasBg.ignoresSafeArea()
        ModernTouchpadView()
            .frame(height: 320)
            .padding(16)
    }
    .preferredColorScheme(.dark)
}
#endif
