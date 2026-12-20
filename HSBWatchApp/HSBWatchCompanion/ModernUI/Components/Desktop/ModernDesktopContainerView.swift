//
//  ModernDesktopContainerView.swift
//  HSBWatchCompanion
//
//  桌面宿主专属控制主容器（Windows & macOS）：
//  顶栏（返回 / 主机在线状态与 OS 标志 / 断开）+ 4 个独立专业情景 Tab：
//  0: 触控板 | 1: 遥控器 | 2: 控制面板 | 3: 屏幕监控器
//

import SwiftUI
import UIKit

public struct ModernDesktopContainerView: View {
    @ObservedObject public var client: DesktopHostClient
    public var isWideDuo: Bool = false
    public var onToggleKeyboard: (() -> Void)?
    public var onDismiss: (() -> Void)?

    @State private var selectedTab: Int = 0
    @State private var noticeBanner: String? = nil

    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)

    public init(
        client: DesktopHostClient = DualModeRemoteCoordinator.shared.desktopClient,
        isWideDuo: Bool = false,
        onToggleKeyboard: (() -> Void)? = nil,
        onDismiss: (() -> Void)? = nil
    ) {
        self.client = client
        self.isWideDuo = isWideDuo
        self.onToggleKeyboard = onToggleKeyboard
        self.onDismiss = onDismiss
    }

    public var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 10) {
                topStatusBar

                Picker("桌面控制模式", selection: $selectedTab) {
                    Text("触控").tag(0)
                    Text("遥控").tag(1)
                    Text("面板").tag(2)
                    Text("监控").tag(3)
                    Text("对话").tag(4)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("desktop_mode_picker")
                .padding(.horizontal, 16)

                Group {
                    switch selectedTab {
                    case 0:
                        ModernDesktopTrackpadView(client: client, onToggleKeyboard: onToggleKeyboard)
                    case 1:
                        ModernDesktopRemoteView(client: client, isWideDuo: isWideDuo)
                    case 2:
                        ModernDesktopControlCenterView(client: client, isWideDuo: isWideDuo)
                    case 3:
                        ModernDesktopMonitorView(client: client)
                    default:
                        ModernAIAvatarChatView(embeddedInDesktop: true)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .onDisappear {
                client.stopMonitor()
            }
            .onChange(of: selectedTab) { newVal in
                if newVal != 3 {
                    client.stopMonitor()
                }
            }
            .onChange(of: client.lastActionNotice) { msg in
                guard let m = msg, !m.isEmpty else { return }
                noticeBanner = m
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                    if noticeBanner == m {
                        noticeBanner = nil
                    }
                }
            }

            if let banner = noticeBanner {
                Text(banner)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(DuoPalette.cardElevated.opacity(0.96)))
                    .overlay(Capsule().stroke(DuoPalette.warmOrange.opacity(0.65), lineWidth: 1))
                    .padding(.top, 98)
                    .allowsHitTesting(false)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }

    private var topStatusBar: some View {
        let isMac = client.currentOSName.lowercased() == "macos"
        let hostName = (client.currentDeviceName?.isEmpty == false) ? client.currentDeviceName! : "电脑桌面"
        let isPaused = client.permissions.privacyPaused
        let dotColor: Color = !client.isConnected ? DuoPalette.accentRed : (isPaused ? DuoPalette.warmOrange : DuoPalette.readyGreen)
        let statusStr: String = !client.isConnected ? "未连接" : (isPaused ? "电脑隐私暂停中" : "\(isMac ? "macOS" : "Windows") 宿主已连接")

        return HStack(spacing: 10) {
            Button {
                lightHaptic.impactOccurred()
                client.stopMonitor()
                onDismiss?()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(DuoPalette.textPrimary)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(DuoPalette.cardElevated))
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityIdentifier("desktop_back_button")
            .accessibilityLabel("返回首页")

            HStack(spacing: 8) {
                Image(systemName: isMac ? "laptopcomputer" : "pc")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(DuoPalette.accentRed)
                VStack(alignment: .leading, spacing: 1) {
                    Text(hostName)
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundColor(DuoPalette.textPrimary)
                        .lineLimit(1)
                    HStack(spacing: 5) {
                        Circle().fill(dotColor).frame(width: 6, height: 6)
                        Text(statusStr)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(dotColor)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(DuoPalette.cardFill))
            .overlay(Capsule().stroke(DuoPalette.stroke, lineWidth: 1))

            Spacer()

            Button {
                lightHaptic.impactOccurred()
                DualModeRemoteCoordinator.shared.disconnectAll()
                onDismiss?()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(DuoPalette.textSecondary)
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityIdentifier("desktop_disconnect_button")
            .accessibilityLabel("断开桌面连接")
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
    }
}
