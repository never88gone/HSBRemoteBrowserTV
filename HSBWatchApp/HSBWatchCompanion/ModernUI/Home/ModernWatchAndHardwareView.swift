//
//  ModernWatchAndHardwareView.swift
//  HSBWatchCompanion
//
//  独立子页面：穿戴设备运动同步、Apple TV 硬件直连、今日互动目标、大屏协同应用矩阵与 mDNS 雷达发现设置。
//  从首页拆分而来，保持首页纯粹聚焦设备连接与主控入口。
//

import SwiftUI

public struct ModernWatchAndHardwareView: View {
    @ObservedObject public var viewModel: ModernHomeViewModel
    @ObservedObject public var router: HSBAppRouter

    @State private var showingTargetEditor: Bool = false
    @State private var targetGoalDraft: String = "100"

    public init(viewModel: ModernHomeViewModel, router: HSBAppRouter = .shared) {
        self.viewModel = viewModel
        self.router = router
    }

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                foregroundHintBanner
                statusCardsStack
                sensorAndLinkageCard
                ecosystemLaunchGridCard
                mdnsDiscoveryCard
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .background(DuoPalette.canvasBg.ignoresSafeArea())
        .navigationTitle("穿戴联动与硬件中枢")
        .navigationBarTitleDisplayMode(.inline)
        .alert("设定每日交互目标", isPresented: $showingTargetEditor) {
            TextField("例如：100", text: $targetGoalDraft)
                .keyboardType(.numberPad)
            Button("保存目标") {
                if let val = Int(targetGoalDraft), val > 0 {
                    viewModel.setTargetGoal(val)
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("记录每天手表手势与伴侣交互的活跃度目标。")
        }
    }

    private var foregroundHintBanner: some View {
        Text(hsbL("Keep this app open while using your Watch.", "在使用手表遥控时保持此应用在前台运行"))
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(DuoPalette.textSecondary)
            .padding(.horizontal, 4)
    }

    private var statusCardsStack: some View {
        VStack(spacing: 10) {
            statusToggleCard(
                title: hsbL(" WATCH SYNC ENGINE", " 穿戴设备运动同步引擎"),
                value: viewModel.watchStatusText,
                valueColor: DuoPalette.textPrimary,
                isOn: $viewModel.watchSyncEnabled
            )

            statusToggleCard(
                title: hsbL(" APPLE TV HARDWARE LINK", " Apple TV 硬件设备直连"),
                value: viewModel.tvStatusText,
                valueColor: viewModel.tvStatusColor,
                isOn: $viewModel.tvScanEnabled
            ) {
                if HSBModernRemoteBridge.isUnifiedConnected() {
                    router.push(.remote)
                } else {
                    router.activeGuideType = .system
                }
            }

            Button {
                targetGoalDraft = "\(viewModel.dailyTargetCount)"
                showingTargetEditor = true
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(hsbL("LATEST DETECTED ACTION", "最终判定体感动作"))
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(DuoPalette.textMuted)
                        Spacer()
                        Text("今日步数 \(viewModel.dailySteps) · 互动 \(viewModel.dailyActionCount)/\(viewModel.dailyTargetCount)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(DuoPalette.hawthornRed)
                    }

                    Text(viewModel.actionLogText)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(DuoPalette.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(14)
                .duoCard(cornerRadius: DuoMetrics.innerCardRadius)
            }
            .buttonStyle(.plain)
        }
    }

    private func statusToggleCard(
        title: String,
        value: String,
        valueColor: Color,
        isOn: Binding<Bool>,
        onTapCard: (() -> Void)? = nil
    ) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(DuoPalette.textMuted)
                Text(value)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(valueColor)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture {
                onTapCard?()
            }

            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(DuoPalette.hawthornRed)
        }
        .padding(14)
        .duoCard(cornerRadius: DuoMetrics.innerCardRadius)
    }

    private var sensorAndLinkageCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Apple Watch 智能手势与感知", systemImage: "applewatch.radiowaves.left.and.right")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(DuoPalette.textPrimary)
                Spacer()
                HStack(spacing: 4) {
                    Circle()
                        .fill(DuoPalette.readyGreen)
                        .frame(width: 6, height: 6)
                    Text("实时协同中")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(DuoPalette.readyGreen)
                }
            }

            HStack(spacing: 8) {
                sensorMetricBox(title: "手势延迟", value: "< 5ms", tint: DuoPalette.readyGreen, isMonospaced: true)
                sensorMetricBox(title: "信令协议", value: "WCSession", tint: DuoPalette.brandBlue, isMonospaced: true)
                sensorMetricBox(title: "大屏联动", value: "全功能", tint: DuoPalette.warmOrange, isMonospaced: false)
            }

            Text("支持通过手表数码表冠平滑换台、抬腕双击确认、轻微晃动刷新大屏。")
                .font(.system(size: 11))
                .foregroundColor(DuoPalette.textSecondary)
                .lineLimit(2)
        }
        .padding(14)
        .duoCard(cornerRadius: DuoMetrics.cardRadius)
    }

    private func sensorMetricBox(title: String, value: String, tint: Color, isMonospaced: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(DuoPalette.textMuted)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: isMonospaced ? .monospaced : .rounded))
                .foregroundColor(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .duoCard(cornerRadius: 12, fill: DuoPalette.cardElevated)
    }

    private var ecosystemLaunchGridCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("大屏协同应用矩阵", systemImage: "sparkles.tv.fill")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(DuoPalette.textPrimary)
                Spacer()
                Text("一键直通")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(DuoPalette.accentRed)
            }

            HStack(spacing: 8) {
                ForEach(TanghuluAppCatalog.ecosystemApps) { app in
                    Button {
                        DualModeRemoteCoordinator.shared.launchApp(bundleID: app.bundleID, url: app.url)
                        NotificationCenter.default.post(name: Notification.Name("HSBSwitchRemoteTabNotification"), object: nil, userInfo: ["tab": app.targetMode])
                        router.push(.remote)
                    } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(app.accentColor.opacity(0.18))
                                    .frame(width: 40, height: 40)
                                Image(systemName: app.iconName)
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundColor(app.accentColor)
                            }
                            Text(app.name.replacingOccurrences(of: "糖葫芦", with: ""))
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundColor(DuoPalette.textPrimary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .duoCard(cornerRadius: DuoMetrics.compactCardRadius, fill: DuoPalette.cardElevated)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .duoCard(cornerRadius: DuoMetrics.cardRadius)
    }

    private var mdnsDiscoveryCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "dot.radiowaves.left.and.right")
                .font(.system(size: 22, weight: .semibold))
                .foregroundColor(DuoPalette.readyGreen)

            VStack(alignment: .leading, spacing: 3) {
                Text("mDNS 零配置自动雷达发现")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(DuoPalette.textPrimary)
                Text("支持 Apple TV、Windows / Mac 桌面宿主（遥控/触控/监控）及糖葫芦 TV/Browser。")
                    .font(.system(size: 11.5))
                    .foregroundColor(DuoPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()

            Button {
                viewModel.startScanning()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 36, height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.white.opacity(0.08))
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("重新扫描设备")
        }
        .padding(14)
        .duoCard(cornerRadius: DuoMetrics.innerCardRadius)
    }
}
