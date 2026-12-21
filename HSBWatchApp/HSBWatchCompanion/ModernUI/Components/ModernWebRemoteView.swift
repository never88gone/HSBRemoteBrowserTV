//
//  ModernWebRemoteView.swift
//  HSBWatchCompanion
//
//  一体化全能触控遥控台：
//  融合高精度触控板、Apple TV / Android TV 原生系统遥控按键（桌面/返回/确定/音量/静音/播放控制/电源/键盘）
//  与浏览器专有导航控制岛；弹窗或退回桌面时自动与系统焦点/原生手势无缝衔接，亦可一键手动锁定系统模式。
//

import SwiftUI
import Combine

public struct ModernWebRemoteView: View {
    public var isWideDuo: Bool = false
    @State private var isFullScreenTrackpad: Bool = false
    @State private var isSystemOverride: Bool = DualModeRemoteCoordinator.shared.isTouchpadSystemOverride
    @State private var isAwakeAndConnected: Bool = DualModeRemoteCoordinator.shared.isAnyNativeConnected && !DualModeRemoteCoordinator.shared.isSleeping

    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)
    private let mediumHaptic = UIImpactFeedbackGenerator(style: .medium)
    private let statusTimer = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()

    public init(isWideDuo: Bool = false) {
        self.isWideDuo = isWideDuo
    }

    public var body: some View {
        Group {
            if isWideDuo && !isFullScreenTrackpad {
                wideDuoBody
            } else {
                compactBody
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("HSBTouchpadRouteModeDidChangeNotification"))) { _ in
            isSystemOverride = DualModeRemoteCoordinator.shared.isTouchpadSystemOverride
        }
        .onReceive(statusTimer) { _ in
            let awake = DualModeRemoteCoordinator.shared.isAnyNativeConnected && !DualModeRemoteCoordinator.shared.isSleeping
            if awake != isAwakeAndConnected {
                isAwakeAndConnected = awake
            }
            let override = DualModeRemoteCoordinator.shared.isTouchpadSystemOverride
            if override != isSystemOverride {
                isSystemOverride = override
            }
        }
    }

    // MARK: - 窄屏 / 折叠外屏 / 全屏一体化布局

    private var compactBody: some View {
        VStack(spacing: isFullScreenTrackpad ? 8 : 10) {
            if !isFullScreenTrackpad {
                modeSwitchStrip
                    .padding(.horizontal, 16)
            }

            ZStack(alignment: .bottom) {
                touchpadView

                if isFullScreenTrackpad {
                    VStack(spacing: 8) {
                        modeSwitchStrip
                        fullscreenQuickSystemBar
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                }
            }
            .padding(.horizontal, isFullScreenTrackpad ? 8 : 16)

            // 系统遥控 + 浏览器全功能一体化控制底座
            if !isFullScreenTrackpad {
                VStack(spacing: 8) {
                    // 1. 系统核心操控行：返回 / 桌面 / 确定 / 播放·暂停 / 键盘
                    HStack(spacing: 8) {
                        systemControlChip(
                            icon: "arrow.uturn.backward",
                            title: "返回",
                            identifier: "touchpad_sys_menu_button",
                            action: {
                                DualModeRemoteCoordinator.shared.sendSystemKey(.menu)
                            },
                            onLongPress: {
                                DualModeRemoteCoordinator.shared.sendLongPressKey(.menu)
                            }
                        )
                        systemControlChip(
                            icon: "house.fill",
                            title: "桌面",
                            identifier: "touchpad_sys_home_button",
                            action: {
                                DualModeRemoteCoordinator.shared.sendSystemKey(.home)
                            },
                            onLongPress: {
                                DualModeRemoteCoordinator.shared.sendLongPressKey(.home)
                            }
                        )
                        systemControlChip(
                            icon: "dot.circle.fill",
                            title: "确定",
                            tint: .tanghuluBrandBlue,
                            highlighted: true,
                            identifier: "touchpad_sys_ok_button",
                            action: {
                                DualModeRemoteCoordinator.shared.sendSelect(action: .tap)
                            },
                            onLongPress: {
                                DualModeRemoteCoordinator.shared.sendLongPressSelect()
                            }
                        )
                        systemControlChip(
                            icon: "playpause.fill",
                            title: "播放",
                            identifier: "touchpad_sys_play_button",
                            action: {
                                DualModeRemoteCoordinator.shared.sendSystemKey(.playPause)
                            },
                            onLongPress: {
                                DualModeRemoteCoordinator.shared.sendLongPressKey(.playPause)
                            }
                        )
                        systemControlChip(
                            icon: "keyboard",
                            title: "输入",
                            identifier: "touchpad_sys_keyboard_button",
                            action: {
                                NotificationCenter.default.post(name: NSNotification.Name("HSBToggleRemoteKeyboardNotification"), object: nil)
                            }
                        )
                    }

                    // 2. 媒体步进与硬件音量/电源行：快退 / 音量- / 静音 / 音量+ / 快进 / 待机
                    HStack(spacing: 6) {
                        compactUtilityButton(icon: "gobackward.10", identifier: "touchpad_sys_rewind_button", label: "快退10秒") {
                            DualModeRemoteCoordinator.shared.sendMediaControl(.seekRelative, value: -10.0)
                        }
                        compactUtilityButton(icon: "speaker.minus.fill", identifier: "touchpad_sys_voldown_button", label: "音量减") {
                            DualModeRemoteCoordinator.shared.sendSystemKey(.volumeDown)
                        }
                        compactUtilityButton(icon: "speaker.slash.fill", identifier: "touchpad_sys_mute_button", label: "静音") {
                            DualModeRemoteCoordinator.shared.sendSystemKey(.mute)
                        }
                        compactUtilityButton(icon: "speaker.plus.fill", identifier: "touchpad_sys_volup_button", label: "音量加") {
                            DualModeRemoteCoordinator.shared.sendSystemKey(.volumeUp)
                        }
                        compactUtilityButton(icon: "goforward.10", identifier: "touchpad_sys_forward_button", label: "快进10秒") {
                            DualModeRemoteCoordinator.shared.sendMediaControl(.seekRelative, value: 10.0)
                        }
                        compactUtilityButton(
                            icon: "power",
                            tint: isAwakeAndConnected ? nil : .green,
                            identifier: "touchpad_sys_power_button",
                            label: isAwakeAndConnected ? "待机" : "开机"
                        ) {
                            DualModeRemoteCoordinator.shared.sendSystemKey(.power)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                isAwakeAndConnected = DualModeRemoteCoordinator.shared.isAnyNativeConnected && !DualModeRemoteCoordinator.shared.isSleeping
                            }
                        }
                    }

                    // 3. 浏览器专有工具栏（保留既有 UI 自动化标识）
                    HStack(spacing: 8) {
                        webNavRow
                    }
                }
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color(UIColor.secondarySystemBackground).opacity(0.68))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Color.white.opacity(0.08), lineWidth: 1)
                        )
                )
                .padding(.horizontal, 16)
                .padding(.bottom, 6)
            }
        }
    }

    // MARK: - 展开态双栏零空白布局

    private var wideDuoBody: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                modeSwitchStrip
                Spacer()
            }

            touchpadView
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack(alignment: .top, spacing: DuoMetrics.columnGap) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Label("全能系统 + 网页触控台", systemImage: "safari.fill")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundColor(DuoPalette.textPrimary)
                        Spacer()
                        Text("弹窗自动切焦点 · 桌面直接接管")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(DuoPalette.brandBlue)
                    }

                    // 系统核心与音量控制行
                    HStack(spacing: 8) {
                        systemControlChip(icon: "arrow.uturn.backward", title: "返回", identifier: "touchpad_sys_menu_button") {
                            DualModeRemoteCoordinator.shared.sendSystemKey(.menu)
                        } onLongPress: {
                            DualModeRemoteCoordinator.shared.sendLongPressKey(.menu)
                        }
                        systemControlChip(icon: "house.fill", title: "桌面", identifier: "touchpad_sys_home_button") {
                            DualModeRemoteCoordinator.shared.sendSystemKey(.home)
                        } onLongPress: {
                            DualModeRemoteCoordinator.shared.sendLongPressKey(.home)
                        }
                        systemControlChip(icon: "playpause.fill", title: "播放", identifier: "touchpad_sys_play_button") {
                            DualModeRemoteCoordinator.shared.sendSystemKey(.playPause)
                        } onLongPress: {
                            DualModeRemoteCoordinator.shared.sendLongPressKey(.playPause)
                        }
                        systemControlChip(icon: "speaker.minus.fill", title: "音量-", identifier: "touchpad_sys_voldown_button") {
                            DualModeRemoteCoordinator.shared.sendSystemKey(.volumeDown)
                        }
                        systemControlChip(icon: "speaker.slash.fill", title: "静音", identifier: "touchpad_sys_mute_button") {
                            DualModeRemoteCoordinator.shared.sendSystemKey(.mute)
                        }
                        systemControlChip(icon: "speaker.plus.fill", title: "音量+", identifier: "touchpad_sys_volup_button") {
                            DualModeRemoteCoordinator.shared.sendSystemKey(.volumeUp)
                        }
                    }

                    HStack(spacing: 10) {
                        webNavRow
                    }
                    .frame(maxHeight: .infinity)
                }
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .duoCard(cornerRadius: DuoMetrics.cardRadius)

                // 右下 L 型让位区：向左侧收缩让出侧边栏
                HStack(spacing: 0) {
                    VStack(spacing: 8) {
                        Button {
                            lightHaptic.impactOccurred()
                            NotificationCenter.default.post(name: NSNotification.Name("HSBToggleRemoteKeyboardNotification"), object: nil)
                        } label: {
                            HStack(spacing: 10) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(DuoPalette.brandBlue.opacity(0.18))
                                        .frame(width: 36, height: 36)
                                    Image(systemName: "magnifyingglass")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundColor(DuoPalette.brandBlue)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("输入网址或搜索词")
                                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                        .foregroundColor(DuoPalette.textPrimary)
                                        .lineLimit(1)
                                    Text("呼出文本输入向大屏键入")
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundColor(DuoPalette.textSecondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 10)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .duoCard(cornerRadius: DuoMetrics.innerCardRadius, fill: DuoPalette.cardElevated)
                        }
                        .buttonStyle(.plain)

                        Button {
                            lightHaptic.impactOccurred()
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                isFullScreenTrackpad = true
                            }
                            NotificationCenter.default.post(
                                name: Notification.Name("HSBTrackpadFullScreenChangedNotification"),
                                object: nil,
                                userInfo: ["isFullScreen": true]
                            )
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "arrow.up.left.and.arrow.down.right")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(DuoPalette.accentRed)
                                Text("切换全景无界触控板")
                                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                    .foregroundColor(DuoPalette.textPrimary)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 12)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .duoCard(cornerRadius: 13, fill: DuoPalette.cardElevated)
                        }
                        .buttonStyle(.plain)

                        Button {
                            lightHaptic.impactOccurred()
                            DualModeRemoteCoordinator.shared.sendSelect(action: .tap)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "return")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(DuoPalette.readyGreen)
                                Text("发送确定 / 确认焦点")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundColor(DuoPalette.textPrimary)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 12)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .duoCard(cornerRadius: 13, fill: DuoPalette.readyGreen.opacity(0.14), stroke: DuoPalette.readyGreen.opacity(0.3))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .duoCard(cornerRadius: DuoMetrics.cardRadius)

                    Spacer()
                        .frame(width: DuoMetrics.sidebarReserveWidth - DuoMetrics.trailingPadding)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(height: 224)
        }
    }

    // MARK: - 模式状态与手动切换条

    private var modeSwitchStrip: some View {
        let screenConnected = DualModeRemoteCoordinator.shared.isActiveTargetScreenConnected
        let isUsingSystemRoute = isSystemOverride || !screenConnected

        return HStack(spacing: 8) {
            Circle()
                .fill(isUsingSystemRoute ? Color.orange : Color.green)
                .frame(width: 7, height: 7)

            Text(isUsingSystemRoute ? "系统焦点模式 · 操控桌面 / 弹窗 / 第三方应用" : "智能融合模式 · 网页光标 / 弹窗与首页自动切焦点")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(.secondary)
                .lineLimit(1)

            Spacer(minLength: 4)

            if screenConnected {
                Button {
                    mediumHaptic.impactOccurred()
                    let nextOverride = !isSystemOverride
                    DualModeRemoteCoordinator.shared.setTouchpadSystemOverride(nextOverride)
                    isSystemOverride = nextOverride
                } label: {
                    Text(isSystemOverride ? "切回网页" : "切系统遥控")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundColor(isSystemOverride ? .white : .tanghuluBrandBlue)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(isSystemOverride ? Color.orange : Color.tanghuluBrandBlue.opacity(0.14))
                        )
                }
                .buttonStyle(PlainButtonStyle())
                .accessibilityIdentifier("touchpad_route_toggle_button")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(UIColor.secondarySystemBackground).opacity(0.72))
        )
    }

    private var fullscreenQuickSystemBar: some View {
        HStack(spacing: 10) {
            fullscreenMiniButton(icon: "arrow.uturn.backward", title: "返回") {
                DualModeRemoteCoordinator.shared.sendSystemKey(.menu)
            }
            fullscreenMiniButton(icon: "dot.circle.fill", title: "确定", isAccent: true) {
                DualModeRemoteCoordinator.shared.sendSelect(action: .tap)
            }
            fullscreenMiniButton(icon: "playpause.fill", title: "播放") {
                DualModeRemoteCoordinator.shared.sendSystemKey(.playPause)
            }
            fullscreenMiniButton(icon: "house.fill", title: "桌面") {
                DualModeRemoteCoordinator.shared.sendSystemKey(.home)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().stroke(Color.white.opacity(0.16), lineWidth: 1))
        )
    }

    // MARK: - 触控板核心实例

    private var touchpadView: some View {
        let isUsingSystemRoute = isSystemOverride || !DualModeRemoteCoordinator.shared.isActiveTargetScreenConnected
        let hint = isUsingSystemRoute
            ? "单指滑动切换焦点 · 触控轻点确认 · 双指点返回"
            : "单指滑动光标/切焦点 · 触控轻点确认 · 双指滚动或返回"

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
            }
        )
        .accessibilityIdentifier("web_touchpad_surface")
    }

    // MARK: - 子组件构建器

    @ViewBuilder
    private var webNavRow: some View {
        webNavButton(icon: "chevron.backward", title: "后退", identifier: "web_back_button") {
            DualModeRemoteCoordinator.shared.sendPageAction(.back)
        }
        webNavButton(icon: "chevron.forward", title: "前进", identifier: "web_forward_button") {
            DualModeRemoteCoordinator.shared.sendPageAction(.forward)
        }
        webNavButton(icon: "arrow.clockwise", title: "刷新", identifier: "web_reload_button") {
            DualModeRemoteCoordinator.shared.sendPageAction(.reload)
        }
        webNavButton(icon: "globe", title: "主页", identifier: "web_home_button") {
            DualModeRemoteCoordinator.shared.sendPageAction(.home)
        }
        webNavButton(icon: "plus.magnifyingglass", title: "放大", identifier: "web_zoom_button") {
            DualModeRemoteCoordinator.shared.sendZoom(scale: 1.25)
        }
    }

    @ViewBuilder
    private func systemControlChip(
        icon: String,
        title: String,
        tint: Color? = nil,
        highlighted: Bool = false,
        identifier: String,
        action: @escaping () -> Void,
        onLongPress: (() -> Void)? = nil
    ) -> some View {
        Button(action: {
            lightHaptic.impactOccurred()
            action()
        }) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
            }
            .foregroundColor(highlighted ? .white : (tint ?? (isWideDuo ? DuoPalette.textPrimary : .primary)))
            .frame(maxWidth: .infinity, minHeight: isWideDuo ? 46 : 42)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(highlighted ? Color.tanghuluBrandBlue : (isWideDuo ? DuoPalette.cardElevated : Color(UIColor.tertiarySystemBackground)))
            )
        }
        .buttonStyle(PlainButtonStyle())
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.6).onEnded { _ in
                if let onLongPress = onLongPress {
                    mediumHaptic.impactOccurred()
                    onLongPress()
                }
            }
        )
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(title)
    }

    @ViewBuilder
    private func compactUtilityButton(
        icon: String,
        tint: Color? = nil,
        identifier: String,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: {
            lightHaptic.impactOccurred()
            action()
        }) {
            Image(systemName: icon)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundColor(tint ?? (isWideDuo ? DuoPalette.textPrimary : .primary))
                .frame(maxWidth: .infinity, minHeight: 34)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(isWideDuo ? DuoPalette.cardElevated : Color(UIColor.tertiarySystemBackground))
                )
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private func fullscreenMiniButton(
        icon: String,
        title: String,
        isAccent: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: {
            lightHaptic.impactOccurred()
            action()
        }) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .bold))
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(isAccent ? Color.tanghuluBrandBlue : Color.white.opacity(0.16))
            )
        }
        .buttonStyle(PlainButtonStyle())
    }

    @ViewBuilder
    private func webNavButton(icon: String, title: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: {
            lightHaptic.impactOccurred()
            action()
        }) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: isWideDuo ? 17 : 14.5, weight: .semibold))
                Text(title)
                    .font(.system(size: isWideDuo ? 11 : 10, weight: .semibold, design: .rounded))
            }
            .frame(maxWidth: .infinity, minHeight: isWideDuo ? 54 : 38)
            .background(isWideDuo ? DuoPalette.cardElevated : Color(UIColor.tertiarySystemBackground))
            .foregroundColor(isWideDuo ? DuoPalette.textPrimary : .primary)
            .cornerRadius(10)
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(title)
    }
}

#if DEBUG
#Preview("全能触控遥控台 · 折叠窄屏") {
    DuoPreviewContainer(expandedDuo: false) {
        ModernWebRemoteView(isWideDuo: false)
    }
}

#Preview("全能触控遥控台 · iPhone Duo 双栏") {
    DuoPreviewContainer(expandedDuo: true) {
        ModernWebRemoteView(isWideDuo: true)
            .padding(18)
    }
}
#endif
