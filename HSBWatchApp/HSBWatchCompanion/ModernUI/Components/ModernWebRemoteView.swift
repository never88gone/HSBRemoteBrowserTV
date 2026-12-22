//
//  ModernWebRemoteView.swift
//  HSBWatchCompanion
//
//  极简 MacBook 式触控板：
//  一块超大触控板通过多指手势搞定网页与焦点操作（单指光标/焦点、轻点确认、长按拖拽、
//  双指滚动、双指轻点返回、双指捏合缩放、三指右/左滑后退前进、三指上滑回桌面、三指下滑开菜单、三指轻点播放/暂停）。
//  底部仅直接保留 1 行 5 个网页常用键（后退 / 前进 / 刷新 / 主页 / 菜单），无「更多」弹窗，
//  硬件系统按键（音量、电源、桌面、播放等）统一归属「系统」页面。
//

import SwiftUI
import Combine

public struct ModernWebRemoteView: View {
    public var isWideDuo: Bool = false
    @State private var isFullScreenTrackpad: Bool = false
    @State private var isSystemOverride: Bool = DualModeRemoteCoordinator.shared.isTouchpadSystemOverride

    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)
    private let mediumHaptic = UIImpactFeedbackGenerator(style: .medium)
    private let statusTimer = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()

    public init(isWideDuo: Bool = false) {
        self.isWideDuo = isWideDuo
    }

    public var body: some View {
        VStack(spacing: isFullScreenTrackpad ? 0 : 10) {
            // 超大纯净触控板主体（内置左上角极简模式圆点徽章 + 右上角全屏按钮）
            ZStack(alignment: .topLeading) {
                touchpadView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                compactRouteBadge
                    .padding(.top, 10)
                    .padding(.leading, 12)
            }
            .padding(.horizontal, isFullScreenTrackpad ? 8 : (isWideDuo ? 0 : 16))
            .padding(.top, isFullScreenTrackpad ? 4 : 2)

            // 非全屏时底部仅保留 1 行 5 个网页直达键（后退 / 前进 / 刷新 / 主页 / 菜单）
            if !isFullScreenTrackpad {
                minimalWebDock
                    .padding(.horizontal, isWideDuo ? 0 : 16)
                    .padding(.bottom, 6)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("HSBTouchpadRouteModeDidChangeNotification"))) { _ in
            isSystemOverride = DualModeRemoteCoordinator.shared.isTouchpadSystemOverride
        }
        .onReceive(statusTimer) { _ in
            let override = DualModeRemoteCoordinator.shared.isTouchpadSystemOverride
            if override != isSystemOverride {
                isSystemOverride = override
            }
        }
    }

    // MARK: - 左上角极简模式徽章（轻点直接切换智能/系统路由）

    private var compactRouteBadge: some View {
        let screenConnected = DualModeRemoteCoordinator.shared.isActiveTargetScreenConnected
        let isUsingSystemRoute = isSystemOverride || !screenConnected

        return Button {
            guard screenConnected else { return }
            mediumHaptic.impactOccurred()
            let nextOverride = !isSystemOverride
            DualModeRemoteCoordinator.shared.setTouchpadSystemOverride(nextOverride)
            isSystemOverride = nextOverride
        } label: {
            HStack(spacing: 5) {
                Circle()
                    .fill(isUsingSystemRoute ? Color.orange : Color.green)
                    .frame(width: 7, height: 7)
                Text(isUsingSystemRoute ? "系统" : "智能")
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.92))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(Color.black.opacity(0.42))
                    .overlay(
                        Capsule().stroke(Color.white.opacity(0.16), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityIdentifier("touchpad_route_toggle_button")
        .accessibilityLabel(isUsingSystemRoute ? "当前系统焦点模式，轻点切换" : "当前智能融合模式，轻点切换系统遥控")
    }

    // MARK: - 底部极简 5 键网页工具条（后退 / 前进 / 刷新 / 主页 / 菜单）

    private var minimalWebDock: some View {
        HStack(spacing: 8) {
            webDockButton(icon: "chevron.backward", title: "后退", identifier: "web_back_button") {
                DualModeRemoteCoordinator.shared.sendPageAction(.back)
            }
            webDockButton(icon: "chevron.forward", title: "前进", identifier: "web_forward_button") {
                DualModeRemoteCoordinator.shared.sendPageAction(.forward)
            }
            webDockButton(icon: "arrow.clockwise", title: "刷新", identifier: "web_reload_button") {
                DualModeRemoteCoordinator.shared.sendPageAction(.reload)
            }
            webDockButton(icon: "globe", title: "主页", identifier: "web_home_button") {
                DualModeRemoteCoordinator.shared.sendPageAction(.home)
            }
            webDockButton(icon: "line.3.horizontal", title: "菜单", identifier: "web_menu_button") {
                DualModeRemoteCoordinator.shared.sendBrowserMenu()
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(UIColor.secondarySystemBackground).opacity(0.76))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                )
        )
    }

    // MARK: - 触控板核心实例（接通全部 MacBook 式多指手势）

    private var touchpadView: some View {
        let isUsingSystemRoute = isSystemOverride || !DualModeRemoteCoordinator.shared.isActiveTargetScreenConnected
        let hint = isUsingSystemRoute
            ? "单指滑焦点 · 轻点确认 · 双指轻点返回\n三指上滑回桌面 · 三指轻点播放"
            : "单指光标 · 双指滚动 / 轻点返回\n三指左右切页 · 上滑桌面 · 下滑菜单"

        return ModernTouchpadView(
            isFullScreen: $isFullScreenTrackpad,
            sensitivityProfile: .browserPrecision,
            idleHintText: hint,
            onPan: { dx, dy in
                DualModeRemoteCoordinator.shared.sendCursorPan(dx: dx, dy: dy)
            },
            onPanEnded: {
                DualModeRemoteCoordinator.shared.endCursorPanSession()
            },
            onTap: { mode, pt in
                DualModeRemoteCoordinator.shared.sendTap(mode: mode, point: pt)
            },
            onLongPress: { _ in
                if isUsingSystemRoute {
                    DualModeRemoteCoordinator.shared.sendLongPressSelect()
                }
            },
            onScroll: { dx, dy in
                DualModeRemoteCoordinator.shared.sendScroll(dx: dx, dy: dy)
            },
            onDrag: { state, dx, dy in
                if !isUsingSystemRoute {
                    DualModeRemoteCoordinator.shared.sendDrag(state: state, dx: dx, dy: dy)
                }
            },
            onZoom: { scale in
                DualModeRemoteCoordinator.shared.sendZoom(scale: scale)
            },
            onThreeFingerSwipe: { direction in
                switch direction {
                case .right:
                    DualModeRemoteCoordinator.shared.sendPageAction(.back)
                case .left:
                    DualModeRemoteCoordinator.shared.sendPageAction(.forward)
                case .up:
                    DualModeRemoteCoordinator.shared.sendSystemKey(.home)
                case .down:
                    DualModeRemoteCoordinator.shared.sendBrowserMenu()
                }
            },
            onThreeFingerTap: {
                DualModeRemoteCoordinator.shared.sendSystemKey(.playPause)
            }
        )
    }

    @ViewBuilder
    private func webDockButton(
        icon: String,
        title: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            lightHaptic.impactOccurred()
            action()
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: isWideDuo ? 16 : 15, weight: .semibold))
                Text(title)
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .lineLimit(1)
            }
            .foregroundColor(isWideDuo ? DuoPalette.textPrimary : .primary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(isWideDuo ? DuoPalette.cardElevated : Color(UIColor.tertiarySystemBackground).opacity(0.9))
            )
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(title)
    }
}

#if DEBUG
#Preview("极简 MacBook 触控板 · 折叠窄屏") {
    DuoPreviewContainer(expandedDuo: false) {
        ModernWebRemoteView(isWideDuo: false)
    }
}

#Preview("极简 MacBook 触控板 · iPhone Duo 双栏") {
    DuoPreviewContainer(expandedDuo: true) {
        ModernWebRemoteView(isWideDuo: true)
            .padding(18)
    }
}
#endif
