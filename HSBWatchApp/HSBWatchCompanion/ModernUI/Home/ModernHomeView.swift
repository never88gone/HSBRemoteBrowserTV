//
//  ModernHomeView.swift
//  HSBWatchCompanion
//
//  纯 SwiftUI 设备中枢首页：
//  - 折叠窄屏下采用紧凑单列滚动卡片（首屏直达设备连接、遥控台与 AI 中心）；
//  - iPhone Duo 展开态 (width >= 550pt) 自动启用左右对称双栏 Bento 布局，彻底消灭右侧黑空；
//  - 完整保留 `糖葫芦遥控器`、`Apple TV 硬件终端`、`进入双栏全能遥控台`、`AI 模型中心` 等全部交互与测试标识符。
//

import SwiftUI

public struct ModernHomeView: View {
    @ObservedObject public var viewModel: ModernHomeViewModel
    @ObservedObject public var router: HSBAppRouter

    public init(viewModel: ModernHomeViewModel, router: HSBAppRouter = .shared) {
        self.viewModel = viewModel
        self.router = router
    }
    
    public var body: some View {
        ZStack {
            GeometryReader { geometry in
                let isWideDuo = geometry.size.width >= 550
                ScrollView(showsIndicators: false) {
                    if isWideDuo {
                        duoWideLayout(totalWidth: geometry.size.width)
                            .padding(.leading, DuoMetrics.outerPadding)
                            .padding(.trailing, DuoMetrics.trailingPadding)
                            .padding(.vertical, 16)
                    } else {
                        compactNarrowLayout
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)
                    }
                }
                .refreshable {
                    viewModel.startScanning()
                }
                .background(DuoPalette.canvasBg.ignoresSafeArea())
            }
            
            // AI 模型本地预热状态浮层
            if viewModel.isAIPrewarming {
                aiPrewarmingOverlay
            }
        }
        .navigationTitle(hsbL("ZE Watch", "糖葫芦遥控器"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            viewModel.onConnectSuccess = { _ in
                router.push(.remote)
            }
            viewModel.markLaunchAnimationActiveIfVisible()
            viewModel.onViewAppear()
        }
        .alert(viewModel.failureAlertTitle, isPresented: $viewModel.isFailureAlertPresented) {
            Button(hsbL("🔄 重试连接", "🔄 重试连接")) {
                if let dev = viewModel.failedDeviceForRetry {
                    viewModel.connect(to: dev)
                }
            }
            if viewModel.showsQRScannerButtonInFailureAlert {
                Button(hsbL("📷 扫码连接专属浏览器", "📷 扫码连接专属浏览器")) {
                    router.isQRScannerPresented = true
                }
            }
            Button(hsbL("好的", "好的"), role: .cancel) {}
        } message: {
            Text(viewModel.failureAlertMessage)
        }
    }
    
    // MARK: - iPhone Duo 展开态对称双栏排版（精简中枢，其余联动拆入独立子页面）
    private func duoWideLayout(totalWidth: CGFloat) -> some View {
        let colWidth = DuoMetrics.columnWidth(for: totalWidth)
        return HStack(alignment: .top, spacing: DuoMetrics.columnGap) {
            VStack(alignment: .leading, spacing: 14) {
                duoActionHubCard
                watchAndHardwareEntryCard
            }
            .frame(width: colWidth)

            discoveredDevicesCard(minHeight: 330)
                .frame(width: colWidth)
        }
    }

    // MARK: - 折叠屏窄屏紧凑单列排版（首页极简三块：快捷控制 + 设备发现 + 穿戴硬件子页面入口）
    private var compactNarrowLayout: some View {
        VStack(alignment: .leading, spacing: 14) {
            duoActionHubCard
            discoveredDevicesCard(minHeight: 220)
            watchAndHardwareEntryCard
        }
    }

    private var watchAndHardwareEntryCard: some View {
        Button {
            router.push(.watchAndHardware)
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(DuoPalette.hawthornRed.opacity(0.16))
                        .frame(width: 40, height: 40)
                    Image(systemName: "applewatch.radiowaves.left.and.right")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(DuoPalette.hawthornRed)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("穿戴联动与硬件设置")
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(DuoPalette.textPrimary)
                    Text("\(viewModel.watchStatusText) · 互动 \(viewModel.dailyActionCount)/\(viewModel.dailyTargetCount) · 大屏应用与雷达")
                        .font(.system(size: 11.5))
                        .foregroundColor(DuoPalette.textSecondary)
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(DuoPalette.textMuted)
            }
            .padding(14)
            .duoCard(cornerRadius: DuoMetrics.cardRadius)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home_watch_hardware_entry")
    }
    
    // MARK: - 全能大屏快捷控制台
    private var duoActionHubCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(hsbL("QUICK CONTROL CENTER", "全能大屏快捷控制台"))
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(DuoPalette.textMuted)
            
            Button {
                router.push(.remote)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "appletvremote.gen4.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(DuoPalette.accentRed)
                    Text("进入双栏全能遥控台")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(DuoPalette.textSecondary)
                }
                .padding(.horizontal, 16)
                .frame(height: 54)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(DuoPalette.accentRed.opacity(0.20))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(DuoPalette.accentRed.opacity(0.45), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home_remote_button")
            .accessibilityLabel("进入双栏全能遥控台")
            
            HStack(spacing: 8) {
                quickTileButton(
                    icon: "qrcode.viewfinder",
                    title: "扫码连大屏",
                    color: DuoPalette.brandBlue,
                    accessibilityId: "home_scan_button"
                ) {
                    router.isQRScannerPresented = true
                }
                
                quickTileButton(
                    icon: "person.wave.2.fill",
                    title: "AI 人物对话",
                    color: DuoPalette.hawthornRed,
                    accessibilityId: "home_avatar_chat_button"
                ) {
                    router.push(.aiAvatarChat)
                }
                
                quickTileButton(
                    icon: "cpu.fill",
                    title: "模型中心",
                    color: DuoPalette.warmOrange,
                    accessibilityId: "home_ai_center_button"
                ) {
                    router.push(.aiModelCenter)
                }
                
                quickTileButton(
                    icon: "gearshape.fill",
                    title: "系统设置",
                    color: DuoPalette.silverInactive,
                    accessibilityId: "home_settings_button"
                ) {
                    router.push(.settings)
                }
            }
        }
        .padding(16)
        .duoCard(cornerRadius: DuoMetrics.cardRadius)
    }
    
    private func quickTileButton(
        icon: String,
        title: String,
        color: Color,
        accessibilityId: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(color)
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 76)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(DuoPalette.cardElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(DuoPalette.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityId ?? title)
        .accessibilityLabel(title)
    }
    
    // MARK: - Apple TV 硬件终端与发现列表卡片
    private func discoveredDevicesCard(minHeight: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text("大屏与桌面终端")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(DuoPalette.textPrimary)
                
                if viewModel.isScanning {
                    ProgressView()
                        .scaleEffect(0.8)
                        .tint(DuoPalette.hawthornRed)
                }
                
                Spacer()
                
                Text("\(viewModel.discoveredDevices.count) 台可用")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(DuoPalette.textSecondary)

                Button {
                    viewModel.startScanning()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(DuoPalette.textSecondary)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(DuoPalette.cardElevated))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("重新扫描设备")
            }
            
            if viewModel.discoveredDevices.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "appletv.fill")
                        .font(.system(size: 32))
                        .foregroundColor(DuoPalette.textMuted)
                    Text("正在搜索周边 Apple TV、Windows / Mac 桌面宿主与大屏设备...")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundColor(DuoPalette.textSecondary)
                        .multilineTextAlignment(.center)
                    Text("请确认所有设备接入同一 Wi-Fi；也可直接点击左下「进入双栏全能遥控台」体验界面或点击右上角扫码配对。")
                        .font(.system(size: 12))
                        .foregroundColor(DuoPalette.textMuted)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 34)
            } else {
                VStack(spacing: 8) {
                    ForEach(viewModel.discoveredDevices, id: \.id) { device in
                        deviceRow(device)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
        .duoCard(cornerRadius: DuoMetrics.cardRadius)
    }
    
    private func deviceRow(_ device: HSBDiscoveredAppleTV) -> some View {
        let isConnecting = (viewModel.connectingDeviceId == device.id) || (viewModel.connectingDeviceId == nil && viewModel.connectingDeviceHost == device.host)
        return Button {
            viewModel.connect(to: device)
        } label: {
            HStack(spacing: 12) {
                let isComputer = device.isDesktopHost || device.isMacDevice
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(isComputer ? DuoPalette.brandBlue.opacity(0.16) : DuoPalette.hawthornRed.opacity(0.16))
                        .frame(width: 40, height: 40)
                    Image(systemName: device.deviceCategoryIconName)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(isComputer ? DuoPalette.brandBlue : DuoPalette.hawthornRed)
                }
                
                VStack(alignment: .leading, spacing: 3) {
                    Text(device.name)
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundColor(DuoPalette.textPrimary)
                        .lineLimit(1)
                    Text(device.displaySubtitle)
                        .font(.system(size: 12))
                        .foregroundColor(DuoPalette.textSecondary)
                        .lineLimit(1)
                }
                
                Spacer()
                
                if isConnecting {
                    ProgressView()
                        .scaleEffect(0.85)
                        .tint(.white)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(DuoPalette.textMuted)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(DuoPalette.cardElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isConnecting ? DuoPalette.hawthornRed.opacity(0.55) : DuoPalette.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("home_device_row_\(device.id)")
        .accessibilityLabel("\(device.name) \(device.displaySubtitle)")
    }
    
    private var aiPrewarmingOverlay: some View {
        VStack {
            Spacer()
            HStack(spacing: 10) {
                ProgressView()
                    .tint(.white)
                Text("正在端侧硬件加速预热 AI 大模型引擎...")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(Capsule().fill(Color.black.opacity(0.86)))
            .overlay(Capsule().stroke(DuoPalette.strokeBright, lineWidth: 1))
            .padding(.bottom, 26)
        }
    }
}

#if DEBUG
#Preview("首页设备中枢 · 折叠窄屏") {
    DuoPreviewContainer("糖葫芦遥控器", expandedDuo: false) {
        ModernHomeView(viewModel: ModernHomeViewModel(isPreviewMock: true))
    }
}

#Preview("首页设备中枢 · iPhone Duo 双栏展开") {
    DuoPreviewContainer("糖葫芦遥控器", expandedDuo: true) {
        ModernHomeView(viewModel: ModernHomeViewModel(isPreviewMock: true))
    }
}
#endif
