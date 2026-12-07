//
//  ModernDesktopControlCenterView.swift
//  HSBWatchCompanion
//
//  电脑控制面板：1Hz 真实硬件遥测仪表盘 (CPU/内存/磁盘/网速/电池/前台窗口)、
//  主音量与亮度调节滑块、安全电源控制(高危需二次确认)、双向剪贴板及常用软件快捷启动。
//

import SwiftUI
import UIKit

private enum DangerousPowerConfirm: Identifiable {
    case sleep
    case reboot
    case shutdown

    var id: String { actionKey }

    var actionKey: String {
        switch self {
        case .sleep: return "sleep"
        case .reboot: return "reboot"
        case .shutdown: return "shutdown"
        }
    }

    var title: String {
        switch self {
        case .sleep: return "确认让电脑进入睡眠？"
        case .reboot: return "确认立即重启电脑？"
        case .shutdown: return "确认立即关闭电脑？"
        }
    }

    var message: String {
        switch self {
        case .sleep: return "进入睡眠后桌面宿主会暂停响应，唤醒后可继续使用。"
        case .reboot: return "重启过程中所有未保存的文件可能丢失，确定继续吗？"
        case .shutdown: return "关机后电脑将彻底离线，请确认无未保存的重要任务。"
        }
    }
}

public struct ModernDesktopControlCenterView: View {
    @ObservedObject public var client: DesktopHostClient
    public var isWideDuo: Bool = false

    @State private var volumeDraft: Double = 0.5
    @State private var brightnessDraft: Double = 0.75
    @State private var isDraggingVolume: Bool = false
    @State private var isDraggingBrightness: Bool = false
    @State private var pendingDangerConfirm: DangerousPowerConfirm? = nil

    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)
    private let heavyHaptic = UIImpactFeedbackGenerator(style: .heavy)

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
                            telemetryDashboardCard
                            slidersCard
                        }
                        .frame(maxWidth: .infinity)

                        VStack(spacing: 14) {
                            powerControlCard
                            clipboardAndAppsCard
                        }
                        .frame(maxWidth: .infinity)
                    }
                } else {
                    telemetryDashboardCard
                    slidersCard
                    powerControlCard
                    clipboardAndAppsCard
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .onAppear {
            volumeDraft = client.telemetry.volume
            brightnessDraft = client.telemetry.brightness
        }
        .onChange(of: client.telemetry.volume) { v in
            if !isDraggingVolume { volumeDraft = v }
        }
        .onChange(of: client.telemetry.brightness) { b in
            if !isDraggingBrightness { brightnessDraft = b }
        }
        .alert(item: $pendingDangerConfirm) { item in
            Alert(
                title: Text(item.title),
                message: Text(item.message),
                primaryButton: .destructive(Text("确认执行")) {
                    heavyHaptic.impactOccurred()
                    client.sendPowerAction(item.actionKey)
                },
                secondaryButton: .cancel(Text("取消"))
            )
        }
    }

    private var telemetryDashboardCard: some View {
        let t = client.telemetry
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("实时硬件遥测", systemImage: "cpu.fill")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(DuoPalette.textPrimary)
                Spacer()
                Text(t.isCharging ? "⚡️ \(t.batteryPercent)%" : "🔋 \(t.batteryPercent)%")
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundColor(t.batteryPercent <= 20 ? DuoPalette.accentRed : DuoPalette.readyGreen)
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                metricBox(
                    title: "CPU 负载",
                    value: String(format: "%.1f%%", t.cpuUsage),
                    progress: min(max(t.cpuUsage / 100.0, 0), 1),
                    tint: DuoPalette.brandBlue
                )
                metricBox(
                    title: "内存 (\(Int((t.memoryRatio * 100).rounded()))%)",
                    value: "\(formatGB(t.memoryUsedBytes)) / \(formatGB(t.memoryTotalBytes))",
                    progress: t.memoryRatio,
                    tint: DuoPalette.warmOrange
                )
                metricBox(
                    title: "主磁盘剩余",
                    value: formatGB(t.diskFreeBytes),
                    progress: t.diskUsedRatio,
                    tint: DuoPalette.readyGreen
                )
                metricBox(
                    title: "实时网络",
                    value: "↓\(formatRate(t.netDownBps)) ↑\(formatRate(t.netUpBps))",
                    progress: nil,
                    tint: DuoPalette.hawthornRed
                )
            }

            HStack(spacing: 8) {
                Image(systemName: "macwindow")
                    .font(.system(size: 12))
                    .foregroundColor(DuoPalette.textSecondary)
                Text("当前前台应用：\(t.activeApp.isEmpty ? "桌面" : t.activeApp)")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(DuoPalette.textPrimary)
                    .lineLimit(1)
                Spacer()
                Text("运行时长 \(formatUptime(t.uptimeSec))")
                    .font(.system(size: 11))
                    .foregroundColor(DuoPalette.textSecondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(DuoPalette.cardElevated))
        }
        .padding(14)
        .duoCard(cornerRadius: 20)
    }

    private var slidersCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("音频与显示控制", systemImage: "slider.horizontal.3")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(DuoPalette.textPrimary)
                Spacer()
                Button {
                    lightHaptic.impactOccurred()
                    client.setMute(!client.telemetry.muted)
                } label: {
                    Text(client.telemetry.muted ? "已静音 · 点击恢复" : "一键静音")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(client.telemetry.muted ? DuoPalette.accentRed : DuoPalette.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(DuoPalette.cardElevated))
                }
                .buttonStyle(PlainButtonStyle())
            }

            HStack(spacing: 10) {
                Image(systemName: client.telemetry.muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .foregroundColor(DuoPalette.readyGreen)
                    .frame(width: 22)
                Slider(
                    value: $volumeDraft,
                    in: 0...1,
                    onEditingChanged: { editing in
                        isDraggingVolume = editing
                        if !editing {
                            client.setVolume(volumeDraft)
                        }
                    }
                )
                .tint(DuoPalette.readyGreen)
                Text("\(Int((volumeDraft * 100).rounded()))%")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundColor(DuoPalette.textSecondary)
                    .frame(width: 40, alignment: .trailing)
            }

            HStack(spacing: 10) {
                Image(systemName: "sun.max.fill")
                    .foregroundColor(DuoPalette.brightYellow)
                    .frame(width: 22)
                Slider(
                    value: $brightnessDraft,
                    in: 0.05...1,
                    onEditingChanged: { editing in
                        isDraggingBrightness = editing
                        if !editing {
                            client.setBrightness(brightnessDraft)
                        }
                    }
                )
                .tint(DuoPalette.brightYellow)
                Text("\(Int((brightnessDraft * 100).rounded()))%")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundColor(DuoPalette.textSecondary)
                    .frame(width: 40, alignment: .trailing)
            }
        }
        .padding(14)
        .duoCard(cornerRadius: 20)
    }

    private var powerControlCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("电源与屏幕管控", systemImage: "power.circle.fill")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(DuoPalette.textPrimary)
                Spacer()
                Text(client.permissions.allowPowerDangerous ? "高危电源已放行" : "高危关机需桌面授权")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(client.permissions.allowPowerDangerous ? DuoPalette.readyGreen : DuoPalette.warmOrange)
            }

            HStack(spacing: 8) {
                powerButton(icon: "lock.fill", label: "锁屏", tint: DuoPalette.brandBlue) {
                    lightHaptic.impactOccurred()
                    client.sendPowerAction("lock")
                }
                powerButton(icon: "moon.zzz.fill", label: "熄屏", tint: DuoPalette.textPrimary) {
                    lightHaptic.impactOccurred()
                    client.sendPowerAction("display_sleep")
                }
                powerButton(icon: "powersleep", label: "睡眠", tint: DuoPalette.warmOrange) {
                    pendingDangerConfirm = .sleep
                }
                powerButton(icon: "arrow.triangle.2.circlepath", label: "重启", tint: DuoPalette.warmOrange) {
                    pendingDangerConfirm = .reboot
                }
                powerButton(icon: "power", label: "关机", tint: DuoPalette.accentRed) {
                    pendingDangerConfirm = .shutdown
                }
            }
        }
        .padding(14)
        .duoCard(cornerRadius: 20)
    }

    private var clipboardAndAppsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("剪贴板同步与常用应用", systemImage: "doc.on.clipboard.fill")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(DuoPalette.textPrimary)

            HStack(spacing: 10) {
                Button {
                    lightHaptic.impactOccurred()
                    if let txt = UIPasteboard.general.string, !txt.isEmpty {
                        client.sendClipboardToHost(txt)
                    } else {
                        client.sendRemoteAction("clipboard_empty_hint")
                    }
                } label: {
                    Label("发送手机剪贴板", systemImage: "arrow.up.doc")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(DuoPalette.brandBlue))
                }
                .buttonStyle(PlainButtonStyle())

                Button {
                    lightHaptic.impactOccurred()
                    client.requestClipboardFromHost()
                } label: {
                    Label("拉取电脑剪贴板", systemImage: "arrow.down.doc")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(DuoPalette.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(DuoPalette.cardElevated))
                        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(DuoPalette.stroke, lineWidth: 1))
                }
                .buttonStyle(PlainButtonStyle())
            }

            if !client.telemetry.quickApps.isEmpty {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(client.telemetry.quickApps) { app in
                        Button {
                            lightHaptic.impactOccurred()
                            client.launchApp(identifier: app.id)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "app.badge.checkmark")
                                    .font(.system(size: 13))
                                    .foregroundColor(DuoPalette.accentRed)
                                Text(app.name)
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundColor(DuoPalette.textPrimary)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 36)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(DuoPalette.cardElevated))
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
        }
        .padding(14)
        .duoCard(cornerRadius: 20)
    }

    @ViewBuilder
    private func metricBox(title: String, value: String, progress: Double?, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(DuoPalette.textSecondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(DuoPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            if let prog = progress {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.08)).frame(height: 4)
                        Capsule().fill(tint).frame(width: max(4, g.size.width * prog), height: 4)
                    }
                }
                .frame(height: 4)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(DuoPalette.cardElevated))
    }

    @ViewBuilder
    private func powerButton(icon: String, label: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(tint)
                Text(label)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(DuoPalette.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(DuoPalette.cardElevated))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(DuoPalette.stroke, lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func formatGB(_ bytes: Double) -> String {
        String(format: "%.1fG", bytes / (1024 * 1024 * 1024))
    }

    private func formatRate(_ bps: Double) -> String {
        if bps >= 1024 * 1024 {
            return String(format: "%.1fM/s", bps / (1024 * 1024))
        }
        return String(format: "%.0fK/s", bps / 1024)
    }

    private func formatUptime(_ sec: Int) -> String {
        let h = sec / 3600
        let m = (sec % 3600) / 60
        return "\(h)h\(m)m"
    }
}
