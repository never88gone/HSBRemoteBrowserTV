//
//  ModernDesktopMonitorView.swift
//  HSBWatchCompanion
//
//  电脑屏幕实时监控器：
//  - 严格按需拉流（仅在此面板显示时推流，离开即刻停流降耗）；
//  - 支持多显示器切换、画质帧率档位切换（省流 480p / 均衡 720p / 高清 1080p）；
//  - 支持双指捏合放大查看细节、可选启用「直触点击电脑桌面」以及一键保存高清截图至相册。
//

import SwiftUI
import UIKit

public struct ModernDesktopMonitorView: View {
    @ObservedObject public var client: DesktopHostClient

    @State private var directTouchEnabled: Bool = false
    @State private var zoomScale: CGFloat = 1.0
    @State private var lastMagnification: CGFloat = 1.0
    @State private var saveFeedbackText: String? = nil

    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)

    public init(client: DesktopHostClient) {
        self.client = client
    }

    public var body: some View {
        VStack(spacing: 10) {
            // 1. 顶部多屏切换与画质控制条
            HStack(spacing: 8) {
                if !client.telemetry.displays.isEmpty {
                    Menu {
                        ForEach(client.telemetry.displays) { d in
                            Button {
                                client.selectedDisplayId = d.id
                                client.startMonitor(displayId: d.id, preset: client.selectedQualityPreset)
                            } label: {
                                Label(
                                    "\(d.name) (\(d.width)×\(d.height))",
                                    systemImage: client.selectedDisplayId == d.id ? "checkmark.circle.fill" : "display"
                                )
                            }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "display.2")
                            Text(currentDisplayName)
                                .lineLimit(1)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 10))
                        }
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundColor(DuoPalette.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(DuoPalette.cardElevated))
                    }
                }

                Menu {
                    ForEach(DesktopMonitorQualityPreset.allCases) { preset in
                        Button {
                            client.selectedQualityPreset = preset
                            client.updateMonitorSubscription()
                        } label: {
                            Label(
                                preset.title,
                                systemImage: client.selectedQualityPreset == preset ? "checkmark.circle.fill" : "slider.horizontal.3"
                            )
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "speedometer")
                        Text(client.selectedQualityPreset.title)
                    }
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundColor(DuoPalette.brandBlue)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(DuoPalette.cardElevated))
                }

                Spacer()

                HStack(spacing: 4) {
                    Circle()
                        .fill(client.isMonitoring ? DuoPalette.readyGreen : DuoPalette.warmOrange)
                        .frame(width: 6, height: 6)
                    Text("\(client.measuredMonitorFPS) FPS")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(DuoPalette.textSecondary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Capsule().fill(DuoPalette.cardFill))
            }
            .padding(.horizontal, 14)

            // 2. 实时画面渲染视口
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.black.opacity(0.65))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(DuoPalette.stroke, lineWidth: 1)
                    )

                if !client.permissions.allowMonitor {
                    VStack(spacing: 10) {
                        Image(systemName: "eye.slash.fill")
                            .font(.system(size: 32))
                            .foregroundColor(DuoPalette.warmOrange)
                        Text("电脑端已关闭屏幕监控开关")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(DuoPalette.textPrimary)
                        Text("请在电脑「糖葫芦遥控器」窗口中打开“允许手机端查看屏幕监控画面”")
                            .font(.system(size: 12))
                            .foregroundColor(DuoPalette.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                } else if client.permissions.privacyPaused {
                    VStack(spacing: 10) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 32))
                            .foregroundColor(DuoPalette.warmOrange)
                        Text("电脑端处于“隐私暂停”状态")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(DuoPalette.textPrimary)
                    }
                } else if let img = client.currentMonitorImage {
                    GeometryReader { geo in
                        let fittedRect = computeAspectFitRect(imageSize: img.size, containerSize: geo.size)
                        Image(uiImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: geo.size.width, height: geo.size.height)
                            .scaleEffect(zoomScale)
                            .gesture(
                                MagnificationGesture()
                                    .onChanged { val in
                                        let delta = val / lastMagnification
                                        lastMagnification = val
                                        zoomScale = min(max(zoomScale * delta, 1.0), 3.5)
                                    }
                                    .onEnded { _ in
                                        lastMagnification = 1.0
                                    }
                            )
                            .contentShape(Rectangle())
                            .onTapGesture(count: 2) { loc in
                                if directTouchEnabled && client.permissions.allowMonitorTouch {
                                    handleTapInFittedRect(loc: loc, fittedRect: fittedRect, count: 2)
                                } else {
                                    withAnimation(.spring(response: 0.25)) {
                                        zoomScale = zoomScale > 1.1 ? 1.0 : 2.0
                                    }
                                }
                            }
                            .onTapGesture(count: 1) { loc in
                                guard directTouchEnabled else { return }
                                handleTapInFittedRect(loc: loc, fittedRect: fittedRect, count: 1)
                            }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                } else {
                    VStack(spacing: 10) {
                        ProgressView()
                            .tint(DuoPalette.accentRed)
                        Text("正在建立安全画面流 (\(client.currentOSName == "macos" ? "macOS" : "Windows"))...")
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundColor(DuoPalette.textSecondary)
                    }
                }

                if let msg = saveFeedbackText {
                    VStack {
                        Spacer()
                        Text(msg)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.black.opacity(0.75)))
                            .padding(.bottom, 12)
                    }
                }
            }
            .padding(.horizontal, 14)

            // 3. 底部模式切换与截图工具条
            HStack(spacing: 10) {
                Button {
                    lightHaptic.impactOccurred()
                    directTouchEnabled.toggle()
                    if directTouchEnabled && !client.permissions.allowMonitorTouch {
                        saveFeedbackText = "提示：请同时在电脑端开启“允许监控画面直接点击”"
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                            saveFeedbackText = nil
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: directTouchEnabled ? "hand.tap.fill" : "eye.fill")
                        Text(directTouchEnabled ? "直接触控点击：开" : "仅查看模式（防误触）")
                    }
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundColor(directTouchEnabled ? .white : DuoPalette.textPrimary)
                    .padding(.horizontal, 14)
                    .frame(height: 42)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(directTouchEnabled ? DuoPalette.hawthornRed : DuoPalette.cardElevated)
                    )
                }
                .buttonStyle(PlainButtonStyle())

                Spacer()

                if zoomScale > 1.05 {
                    Button {
                        withAnimation { zoomScale = 1.0 }
                    } label: {
                        Text("还原 1x")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(DuoPalette.textSecondary)
                            .padding(.horizontal, 10)
                            .frame(height: 42)
                            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(DuoPalette.cardElevated))
                    }
                    .buttonStyle(PlainButtonStyle())
                }

                Button {
                    lightHaptic.impactOccurred()
                    if let img = client.currentMonitorImage {
                        UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
                        saveFeedbackText = "✅ 已保存高清桌面快照到手机相册"
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                            saveFeedbackText = nil
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "camera.fill")
                        Text("快照")
                    }
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundColor(DuoPalette.textPrimary)
                    .padding(.horizontal, 14)
                    .frame(height: 42)
                    .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(DuoPalette.cardElevated))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(DuoPalette.stroke, lineWidth: 1))
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 6)
        }
        .onAppear {
            client.startMonitor()
        }
        .onDisappear {
            client.stopMonitor()
        }
    }

    private var currentDisplayName: String {
        client.telemetry.displays.first(where: { $0.id == client.selectedDisplayId })?.name ?? "主显示器"
    }

    private func computeAspectFitRect(imageSize: CGSize, containerSize: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0, containerSize.width > 0, containerSize.height > 0 else {
            return CGRect(origin: .zero, size: containerSize)
        }
        let scale = min(containerSize.width / imageSize.width, containerSize.height / imageSize.height)
        let w = imageSize.width * scale
        let h = imageSize.height * scale
        let x = (containerSize.width - w) / 2.0
        let y = (containerSize.height - h) / 2.0
        return CGRect(x: x, y: y, width: w, height: h)
    }

    private func handleTapInFittedRect(loc: CGPoint, fittedRect: CGRect, count: Int) {
        guard fittedRect.width > 0, fittedRect.height > 0, fittedRect.contains(loc) else { return }
        let xr = Double((loc.x - fittedRect.minX) / fittedRect.width)
        let yr = Double((loc.y - fittedRect.minY) / fittedRect.height)
        lightHaptic.impactOccurred()
        client.tapMonitor(xRatio: xr, yRatio: yr, button: "left", count: count)
    }
}
