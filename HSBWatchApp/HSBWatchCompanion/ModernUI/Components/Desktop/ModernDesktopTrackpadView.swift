//
//  ModernDesktopTrackpadView.swift
//  HSBWatchCompanion
//
//  电脑端高精度无线触控板：复用 ModernTouchpadView (5.5x + 8阶惯性)，
//  外加桌面修饰快捷键条、物理三键及无线键盘直通按钮。
//

import SwiftUI
import UIKit

public struct ModernDesktopTrackpadView: View {
    @ObservedObject public var client: DesktopHostClient
    public var onToggleKeyboard: (() -> Void)?

    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)
    private let mediumHaptic = UIImpactFeedbackGenerator(style: .medium)

    public init(client: DesktopHostClient, onToggleKeyboard: (() -> Void)? = nil) {
        self.client = client
        self.onToggleKeyboard = onToggleKeyboard
    }

    public var body: some View {
        VStack(spacing: 10) {
            // 1. 桌面高频快捷组合键横排
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    shortcutChip(icon: "escape", title: "Esc") { client.sendKey("escape") }
                    shortcutChip(icon: "arrow.right.to.line", title: "Tab") { client.sendKey("tab") }
                    shortcutChip(icon: "arrow.uturn.backward", title: "撤销") { client.sendRemoteAction("undo") }
                    shortcutChip(icon: "doc.on.doc", title: "复制") { client.sendRemoteAction("copy") }
                    shortcutChip(icon: "doc.on.clipboard", title: "粘贴") { client.sendRemoteAction("paste") }
                    shortcutChip(icon: "camera.viewfinder", title: "截屏") { client.sendRemoteAction("screenshot") }
                }
                .padding(.horizontal, 16)
            }

            // 2. 高精度手势触控主区域
            ModernTouchpadView(
                onPan: { dx, dy in
                    client.sendCursorMove(dx: dx, dy: dy)
                },
                onTap: { mode, _ in
                    if mode == 2 {
                        client.sendMouseClick(button: "left", count: 2)
                    } else if mode == 3 {
                        client.sendMouseClick(button: "right", count: 1)
                    } else {
                        client.sendMouseClick(button: "left", count: 1)
                    }
                },
                onLongPress: { _ in
                    client.sendMouseClick(button: "right", count: 1)
                },
                onScroll: { dx, dy in
                    client.sendMouseScroll(dx: dx, dy: dy)
                },
                onDrag: { state, dx, dy in
                    client.sendMouseDrag(state: state, dx: dx, dy: dy)
                },
                onZoom: { scale in
                    client.sendMouseZoom(scale: scale)
                }
            )
            .padding(.horizontal, 14)

            // 3. 物理鼠标左右中键 + 无线键盘呼出栏
            HStack(spacing: 10) {
                mouseButton(title: "左键", icon: "computermouse.fill") {
                    lightHaptic.impactOccurred()
                    client.sendMouseClick(button: "left", count: 1)
                }
                mouseButton(title: "中键", icon: "circle.grid.2x1.left.filled") {
                    lightHaptic.impactOccurred()
                    client.sendMouseClick(button: "middle", count: 1)
                }
                mouseButton(title: "右键", icon: "menubar.rectangle") {
                    mediumHaptic.impactOccurred()
                    client.sendMouseClick(button: "right", count: 1)
                }
                Button {
                    lightHaptic.impactOccurred()
                    onToggleKeyboard?()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "keyboard")
                            .font(.system(size: 14, weight: .semibold))
                        Text("键盘")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(DuoPalette.hawthornRed)
                    )
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 4)
        }
    }

    @ViewBuilder
    private func shortcutChip(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button {
            lightHaptic.impactOccurred()
            action()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .semibold))
                Text(title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
            }
            .foregroundColor(DuoPalette.textPrimary)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(DuoPalette.cardElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(DuoPalette.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }

    @ViewBuilder
    private func mouseButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 12.5, weight: .medium))
                Text(title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
            }
            .foregroundColor(DuoPalette.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(DuoPalette.cardFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(DuoPalette.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}
