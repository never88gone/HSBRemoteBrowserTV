//
//  ModernDesktopRemoteView.swift
//  HSBWatchCompanion
//
//  电脑端远场遥控器：多媒体与音量控制、PPT/Keynote 演讲翻页、浏览器与窗口管理快捷宏。
//

import SwiftUI
import UIKit

public struct ModernDesktopRemoteView: View {
    @ObservedObject public var client: DesktopHostClient
    public var isWideDuo: Bool = false

    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)
    private let mediumHaptic = UIImpactFeedbackGenerator(style: .medium)

    public init(client: DesktopHostClient, isWideDuo: Bool = false) {
        self.client = client
        self.isWideDuo = isWideDuo
    }

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                if isWideDuo {
                    HStack(alignment: .top, spacing: 16) {
                        VStack(spacing: 14) {
                            mediaCard
                            navigationPadCard
                        }
                        .frame(maxWidth: .infinity)

                        VStack(spacing: 14) {
                            presentationCard
                            windowAndBrowserMacrosCard
                        }
                        .frame(maxWidth: .infinity)
                    }
                } else {
                    mediaCard
                    navigationPadCard
                    presentationCard
                    windowAndBrowserMacrosCard
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
    }

    private var mediaCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("多媒体与音量控制", systemImage: "music.note.tv.fill")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(DuoPalette.textPrimary)
                Spacer()
                Text("\(Int((client.telemetry.volume * 100).rounded()))%")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(client.telemetry.muted ? DuoPalette.warmOrange : DuoPalette.readyGreen)
            }

            HStack(spacing: 10) {
                remoteButton(icon: "backward.end.fill", label: "上一曲") { client.sendRemoteAction("prev") }
                remoteButton(icon: "playpause.fill", label: "播放/暂停", highlighted: true) { client.sendRemoteAction("play_pause") }
                remoteButton(icon: "forward.end.fill", label: "下一曲") { client.sendRemoteAction("next") }
            }

            HStack(spacing: 10) {
                remoteButton(icon: "speaker.wave.1.fill", label: "音量-") { client.sendRemoteAction("vol_down") }
                remoteButton(
                    icon: client.telemetry.muted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                    label: client.telemetry.muted ? "取消静音" : "静音"
                ) { client.sendRemoteAction("mute") }
                remoteButton(icon: "speaker.wave.3.fill", label: "音量+") { client.sendRemoteAction("vol_up") }
            }
        }
        .padding(14)
        .duoCard(cornerRadius: 20)
    }

    private var navigationPadCard: some View {
        VStack(spacing: 10) {
            HStack {
                Label("方向导航与确认", systemImage: "dpad.fill")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(DuoPalette.textPrimary)
                Spacer()
                HStack(spacing: 8) {
                    miniPill("Esc") { client.sendKey("escape") }
                    miniPill("Space") { client.sendKey("space") }
                    miniPill("退格") { client.sendKey("backspace") }
                }
            }

            VStack(spacing: 8) {
                dpadButton(icon: "chevron.up", width: 84, height: 42) { client.sendKey("up") }
                HStack(spacing: 8) {
                    dpadButton(icon: "chevron.left", width: 70, height: 48) { client.sendKey("left") }
                    Button {
                        mediumHaptic.impactOccurred()
                        client.sendKey("enter")
                    } label: {
                        Text("Enter")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .frame(width: 84, height: 48)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(DuoPalette.hawthornRed))
                    }
                    .buttonStyle(PlainButtonStyle())
                    dpadButton(icon: "chevron.right", width: 70, height: 48) { client.sendKey("right") }
                }
                dpadButton(icon: "chevron.down", width: 84, height: 42) { client.sendKey("down") }
            }
        }
        .padding(14)
        .duoCard(cornerRadius: 20)
    }

    private var presentationCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("PPT / Keynote 演示翻页", systemImage: "play.rectangle.on.rectangle.fill")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(DuoPalette.textPrimary)

            HStack(spacing: 10) {
                remoteButton(icon: "arrow.left.circle.fill", label: "上一页") { client.sendRemoteAction("slide_prev") }
                remoteButton(icon: "arrow.right.circle.fill", label: "下一页", highlighted: true) { client.sendRemoteAction("slide_next") }
            }
            HStack(spacing: 10) {
                remoteButton(icon: "play.display", label: "开始放映") { client.sendRemoteAction("slide_start") }
                remoteButton(icon: "rectangle.fill", label: "黑屏暂停") { client.sendRemoteAction("slide_black") }
            }
        }
        .padding(14)
        .duoCard(cornerRadius: 20)
    }

    private var windowAndBrowserMacrosCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("窗口与浏览器快捷指令", systemImage: "macwindow.on.rectangle")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(DuoPalette.textPrimary)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                macroTile(icon: "chevron.backward", label: "网页后退") { client.sendRemoteAction("browser_back") }
                macroTile(icon: "chevron.forward", label: "网页前进") { client.sendRemoteAction("browser_forward") }
                macroTile(icon: "arrow.clockwise", label: "刷新页面") { client.sendRemoteAction("browser_refresh") }
                macroTile(icon: "square.stack.3d.up", label: "切换窗口") { client.sendRemoteAction("switch_window") }
                macroTile(icon: "menubar.dock.rectangle", label: "显示桌面") { client.sendRemoteAction("show_desktop") }
                macroTile(icon: "xmark.square", label: "关闭标签") { client.sendRemoteAction("close_tab") }
            }
        }
        .padding(14)
        .duoCard(cornerRadius: 20)
    }

    @ViewBuilder
    private func remoteButton(icon: String, label: String, highlighted: Bool = false, action: @escaping () -> Void) -> some View {
        Button {
            (highlighted ? mediumHaptic : lightHaptic).impactOccurred()
            action()
        } label: {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                Text(label)
                    .font(.system(size: 11.5, weight: .medium, design: .rounded))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(highlighted ? DuoPalette.hawthornRed : DuoPalette.cardElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(highlighted ? Color.clear : DuoPalette.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }

    @ViewBuilder
    private func dpadButton(icon: String, width: CGFloat, height: CGFloat, action: @escaping () -> Void) -> some View {
        Button {
            lightHaptic.impactOccurred()
            action()
        } label: {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(DuoPalette.textPrimary)
                .frame(width: width, height: height)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(DuoPalette.cardElevated))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(DuoPalette.stroke, lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
    }

    @ViewBuilder
    private func miniPill(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            lightHaptic.impactOccurred()
            action()
        } label: {
            Text(title)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundColor(DuoPalette.textSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Capsule().fill(DuoPalette.cardElevated))
        }
        .buttonStyle(PlainButtonStyle())
    }

    @ViewBuilder
    private func macroTile(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button {
            lightHaptic.impactOccurred()
            action()
        } label: {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(DuoPalette.brandBlue)
                Text(label)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(DuoPalette.textPrimary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(DuoPalette.cardElevated))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(DuoPalette.stroke, lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
    }
}
