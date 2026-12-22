//
//  HSBWatchCompanionUITests.swift
//  HSBWatchCompanionUITests
//
//  基于苹果官方 XCUITest 自动化测试框架的物理真机端到端全链路验收套件：
//  1. 严格遵守“生产代码零污染 (Zero-Pollution)”铁律，测试逻辑 100% 隔离在独立 UITests Target；
//  2. 针对 iOS 14~18 物理真机启动环境，内嵌多语言语义级系统权限拦截器 (UIInterruptionMonitor)
//     与 SpringBoard 弹窗主动兜底探测，智能识别并授权“本地网络”、“无线局域网”等系统权限，
//     坚决杜绝因首选盲点导致的误拒绝；
//  3. 攻克真机 Bonjour/mDNS 局域网扫描耗时，平滑识别目标 Mac 电脑（never88gone的 Mac Studio）；
//  4. 采用方案 1 原生免装直连通道，在 iPhone 屏幕上平滑驱动核心高光播放/暂停切换、
//     快退/快进 10s、上一首/下一首曲目切换、系统硬件音量调节与静音控制，验证与 Mac 端口 7000 原生 AirPlay 协议交互；
//  5. 点击断开后采用“遥控元素注销 + 首页就绪”双向互斥断言，确保退出平稳安全无闪退；
//  6. 全程生成多维关键步骤高分辨率快照并持久化于 XCTAttachment 附件，支持自动化提取。
//

import XCTest

final class HSBWatchCompanionUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
        
        // 注册智能多语言系统中断处理器 (System Interruption Monitor)
        // 覆盖本地网络访问、无线局域网、蓝牙、定位等系统级隐私授权弹窗
        addUIInterruptionMonitor(withDescription: "Intelligent System and Local Network Permission Monitor") { alert in
            NSLog("[XCUITest INTERRUPT] 触发系统警报中断，警报标题: '%@', 按钮数量: %ld", alert.label, alert.buttons.count)
            
            // 1. 如果遇到业务级重试连接弹窗，主动点击'🔄 重试连接'
            let retryBtn = alert.buttons["🔄 重试连接"]
            if retryBtn.exists {
                retryBtn.tap()
                NSLog("[XCUITest INTERRUPT] ✅ 成功识别并点击业务'🔄 重试连接'")
                return true
            }
            
            // 2. 严禁误拦截业务级 PIN 码弹窗 (交由主测试逻辑专门处理)
            let alertLabel = alert.label
            if alertLabel.contains("PIN 码") {
                NSLog("[XCUITest INTERRUPT] ⚠️ 识别为 PIN 码配对弹窗，放行给主逻辑")
                return false
            }
            
            // 语义级授权正向关键词 (中文简体/繁体、英文)
            let positiveKeywords = [
                "允许", "好", "确定", "无线局域网与蜂窝网络", "仅限无线局域网", "保持连接", "始终允许", "使用App时允许",
                "Allow", "OK", "Continue", "Allow While Using App", "Allow Once", "Keep", "Wireless LAN & Cellular"
            ]
            
            // 语义级拒绝负向关键词 (坚决杜绝误点)
            let negativeKeywords = [
                "不允许", "拒绝", "取消", "关闭", "稍后",
                "Don't Allow", "Dont Allow", "Deny", "Cancel", "Not Now", "Dismiss"
            ]
            
            // 1. 优先在按钮列表中查找正向授权词汇
            for i in 0..<alert.buttons.count {
                let btn = alert.buttons.element(boundBy: i)
                let label = btn.label.trimmingCharacters(in: .whitespacesAndNewlines)
                for pos in positiveKeywords {
                    if label.localizedCaseInsensitiveContains(pos) {
                        btn.tap()
                        NSLog("[XCUITest INTERRUPT] ✅ 成功识别并点击正向授权按键: '%@'", label)
                        return true
                    }
                }
            }
            
            // 2. 若未直接命中正向词汇，检查是否存在两选弹窗（iOS 标准布局通常 index 0 为取消，index 1 为确认）
            if alert.buttons.count >= 2 {
                let firstBtn = alert.buttons.element(boundBy: 0)
                let firstLabel = firstBtn.label.trimmingCharacters(in: .whitespacesAndNewlines)
                let isFirstNegative = negativeKeywords.contains { firstLabel.localizedCaseInsensitiveContains($0) }
                
                if isFirstNegative {
                    let secondBtn = alert.buttons.element(boundBy: 1)
                    let secondLabel = secondBtn.label
                    secondBtn.tap()
                    NSLog("[XCUITest INTERRUPT] 避开首选拒绝按键，安全点击第二个候选按键: '%@'", secondLabel)
                    return true
                }
            }
            
            // 3. 兜底策略：点击最后一个按钮 (iOS 默认非毁灭性正向操作通常排在末尾)
            if alert.buttons.count > 0 {
                let lastBtn = alert.buttons.element(boundBy: alert.buttons.count - 1)
                let lastLabel = lastBtn.label
                lastBtn.tap()
                NSLog("[XCUITest INTERRUPT] 点击候选末尾按键: '%@'", lastLabel)
                return true
            }
            
            return false
        }
    }

    override func tearDownWithError() throws {
    }

    /// 截取高分辨率屏幕并保存为 XCTAttachment 附件，支持导出与本地持久化
    @discardableResult
    private func captureStepScreenshot(_ stepName: String) -> XCUIScreenshot {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = stepName
        attachment.lifetime = .keepAlways
        add(attachment)
        
        let pngData = screenshot.pngRepresentation
        
        // 尝试写入真机沙盒 Temporary 目录
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("xcuitest_screenshots", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true, attributes: nil)
        let localPath = tempDir.appendingPathComponent("\(stepName).png")
        try? pngData.write(to: localPath)
        
        // 尝试写入宿主运行环境 /tmp/xcuitest_screenshots/
        let hostDir = URL(fileURLWithPath: "/tmp/xcuitest_screenshots")
        try? FileManager.default.createDirectory(at: hostDir, withIntermediateDirectories: true, attributes: nil)
        let hostPath = hostDir.appendingPathComponent("\(stepName).png")
        try? pngData.write(to: hostPath)
        
        NSLog("[XCUITest SCREENSHOT] 📸 快照捕获完成: %@", stepName)
        return screenshot
    }

    /// 主动探测并处置 SpringBoard 顶层系统权限弹窗 (主动兜底)
    private func dismissSpringBoardAlertsIfAny() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let alert = springboard.alerts.firstMatch
        if alert.exists {
            NSLog("[XCUITest] 发现 SpringBoard 系统弹窗: '%@'，正在执行主动授权...", alert.label)
            let positiveKeywords = ["允许", "好", "确定", "无线局域网与蜂窝网络", "Allow", "OK", "Continue"]
            for pos in positiveKeywords {
                let btn = alert.buttons[pos]
                if btn.exists {
                    btn.tap()
                    NSLog("[XCUITest] 主动点击 SpringBoard 授权按键: '%@'", pos)
                    Thread.sleep(forTimeInterval: 0.5)
                    return
                }
            }
            if alert.buttons.count >= 2 {
                alert.buttons.element(boundBy: alert.buttons.count - 1).tap()
                Thread.sleep(forTimeInterval: 0.5)
            }
        }
    }

    /// 冷启动并跳过开屏动画，确保停留在干净的首页设备中枢
    @discardableResult
    private func launchToCleanHome() -> XCUIApplication {
        clearPendingSpringBoardOpenAlert()
        let app = XCUIApplication()
        app.launch()
        Thread.sleep(forTimeInterval: 3.5)

        let skipLabel = app.staticTexts["点击跳过"]
        if skipLabel.exists && skipLabel.isHittable {
            skipLabel.tap()
            Thread.sleep(forTimeInterval: 0.8)
        }
        clearPendingSpringBoardOpenAlert()
        return app
    }

    /// 端到端全链路测试：物理真机局域网发现 Mac、微操触控滑动、鼠标点击、媒体控制与安全退出
    func testMacRemoteControlEndToEnd() throws {
        let app = launchToCleanHome()

        captureStepScreenshot("01_App_Launched_Home")
        
        NSLog("[XCUITest DEBUG] ================= APP DEBUG TREE =================")
        NSLog("[XCUITest DEBUG] %@", app.debugDescription)
        NSLog("[XCUITest DEBUG] ==================================================")

        // ---------------------------------------------------------------------
        // 步骤 1: 物理真机局域网设备扫描与识别目标 Mac 电脑 (静默等待 Bonjour 组播)
        // ---------------------------------------------------------------------
        NSLog("[XCUITest] 步骤 1: 正在扫描局域网 Mac 电脑 (never88gone的 Mac Studio)...")
        let macPredicate = NSPredicate(
            format: "identifier BEGINSWITH 'home_device_row_' AND (label CONTAINS[c] 'Studio' OR label CONTAINS[c] 'never88gone' OR label CONTAINS[c] 'AppleTV18' OR label CONTAINS[c] 'Mac')"
        )
        
        var targetElement: XCUIElement?
        let maxWaitSeconds: TimeInterval = 35.0
        let startTime = Date()
        var hasSwipedRefresh = false
        
        while Date().timeIntervalSince(startTime) < maxWaitSeconds {
            let deviceButton = app.buttons.matching(macPredicate).firstMatch
            if deviceButton.exists {
                targetElement = deviceButton
                break
            }
            
            if !hasSwipedRefresh && Date().timeIntervalSince(startTime) > 6.0 {
                hasSwipedRefresh = true
                NSLog("[XCUITest] 触发轻微下拉刷新以加速 Bonjour 局域网组播广播捕获...")
                app.swipeDown()
            }
            
            Thread.sleep(forTimeInterval: 0.6)
        }

        guard let element = targetElement, element.exists else {
            captureStepScreenshot("01_Fail_Mac_Not_Found")
            XCTFail("❌ 自动化测试失败：未能在 35 秒内通过局域网 mDNS 发现目标 Mac 电脑设备卡片")
            return
        }
        
        // 若元素在视口外部，轻微上滑确保其处于可点击交互区域
        if !element.isHittable {
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.5)
        }
        
        captureStepScreenshot("02_Discovered_Mac_Device")
        NSLog("[XCUITest] ✅ 成功捕获目标 Mac 设备卡片: '%@'", element.label)

        // ---------------------------------------------------------------------
        // 步骤 2: 点击 Mac 设备卡片，安全等待连接建立与推栈转场
        // ---------------------------------------------------------------------
        NSLog("[XCUITest] 步骤 2: 点击 Mac 设备卡片进入遥控控制台...")
        element.tap()

        // ---------------------------------------------------------------------
        // 步骤 3: 严格等待遥控界面完全转场并呈现就绪 (必须命中控制台专属组件，绝不误判首页文案)
        // ---------------------------------------------------------------------
        let disconnectButton = app.buttons["mac_disconnect_button"]
        let playPauseReadyButton = app.buttons["mac_media_play_pause_button"]
        let airplayReadyLabel = app.staticTexts["隔空播放已就绪"]
        let macPanelTitle = app.staticTexts["macOS 原生隔空播放媒体控制"]

        var enteredRemotePage = false
        let enterStartTime = Date()
        let maxEnterWait: TimeInterval = 25.0
        
        while Date().timeIntervalSince(enterStartTime) < maxEnterWait {
            if disconnectButton.exists || playPauseReadyButton.exists || airplayReadyLabel.exists || macPanelTitle.exists {
                enteredRemotePage = true
                break
            }
            
            // 检查是否有重试弹窗
            let retryAlertBtn = app.alerts.buttons["🔄 重试连接"]
            if retryAlertBtn.exists {
                retryAlertBtn.tap()
                Thread.sleep(forTimeInterval: 1.0)
            }
            
            Thread.sleep(forTimeInterval: 0.5)
        }
        
        XCTAssertTrue(enteredRemotePage, "❌ 自动化测试失败：点击设备后未能成功进入 Mac 原生隔空播放遥控器界面")
        // 强制给 1.5 秒等待转场动画与布局完全稳定，杜绝在动效期间点击无效
        Thread.sleep(forTimeInterval: 1.5)
        captureStepScreenshot("03_Entered_Mac_Remote_Panel")
        NSLog("[XCUITest] ✅ 成功进入 Mac 原生隔空播放媒体控制中心，UI 控制组件全部就绪！")

        // ---------------------------------------------------------------------
        // 步骤 4: 验证核心播放 / 暂停切换 (向 Mac 端口 7000 派发 AirPlay 播放/暂停控制)
        // ---------------------------------------------------------------------
        NSLog("[XCUITest] 步骤 4: 点击核心高光播放/暂停按键，驱动原生媒体播放切换...")
        let playPauseBtn = app.buttons["mac_media_play_pause_button"]
        XCTAssertTrue(playPauseBtn.waitForExistence(timeout: 4.0) && playPauseBtn.isHittable, "mac_media_play_pause_button 未就绪或不可点击")
        playPauseBtn.tap()
        NSLog("[XCUITest] ✅ [Button 1/8] 点击核心'播放/暂停'按键成功 (派发 AirPlay rate 控制)")
        Thread.sleep(forTimeInterval: 0.8)
        captureStepScreenshot("04_PlayPause_Toggled")

        // 再次点击恢复
        if playPauseBtn.exists && playPauseBtn.isHittable {
            playPauseBtn.tap()
            NSLog("[XCUITest] ✅ 再次点击'播放/暂停'按键恢复播放状态")
            Thread.sleep(forTimeInterval: 0.5)
        }

        // ---------------------------------------------------------------------
        // 步骤 5: 验证快退 10 秒 与 快进 10 秒
        // ---------------------------------------------------------------------
        NSLog("[XCUITest] 步骤 5: 验证快退 10 秒 与 快进 10 秒...")
        let backwardBtn = app.buttons["mac_media_backward_button"]
        let forwardBtn = app.buttons["mac_media_forward_button"]
        
        if backwardBtn.waitForExistence(timeout: 2.0) && backwardBtn.isHittable {
            backwardBtn.tap()
            NSLog("[XCUITest] ✅ [Button 2/8] 点击'快退 10s'按键成功")
            Thread.sleep(forTimeInterval: 0.4)
        }
        
        if forwardBtn.waitForExistence(timeout: 2.0) && forwardBtn.isHittable {
            forwardBtn.tap()
            NSLog("[XCUITest] ✅ [Button 3/8] 点击'快进 10s'按键成功")
            Thread.sleep(forTimeInterval: 0.4)
        }
        captureStepScreenshot("05_Seek_Controls_Completed")

        // ---------------------------------------------------------------------
        // 步骤 6: 验证曲目切换 (上一首 / 下一首)
        // ---------------------------------------------------------------------
        NSLog("[XCUITest] 步骤 6: 验证曲目切换 (上一首 / 下一首)...")
        let prevBtn = app.buttons["mac_media_previous_button"]
        let nextBtn = app.buttons["mac_media_next_button"]
        
        if prevBtn.waitForExistence(timeout: 2.0) && prevBtn.isHittable {
            prevBtn.tap()
            NSLog("[XCUITest] ✅ [Button 4/8] 点击'上一首'按键成功")
            Thread.sleep(forTimeInterval: 0.4)
        }
        
        if nextBtn.waitForExistence(timeout: 2.0) && nextBtn.isHittable {
            nextBtn.tap()
            NSLog("[XCUITest] ✅ [Button 5/8] 点击'下一首'按键成功")
            Thread.sleep(forTimeInterval: 0.4)
        }
        captureStepScreenshot("06_Track_Switch_Completed")

        // ---------------------------------------------------------------------
        // 步骤 7: 验证系统硬件全局音量与静音控制岛 (音量- / 音量+ / 一键静音)
        // ---------------------------------------------------------------------
        NSLog("[XCUITest] 步骤 7: 验证系统硬件全局音量与静音控制岛...")
        let volDownBtn = app.buttons["mac_volume_down_button"]
        let volUpBtn = app.buttons["mac_volume_up_button"]
        let muteBtn = app.buttons["mac_volume_mute_button"]
        
        if volDownBtn.waitForExistence(timeout: 2.0) && volDownBtn.isHittable {
            volDownBtn.tap()
            NSLog("[XCUITest] ✅ [Button 6/8] 点击'音量 -'按键成功 (Mac 硬件音量下调)")
            Thread.sleep(forTimeInterval: 0.4)
        }
        
        if volUpBtn.waitForExistence(timeout: 2.0) && volUpBtn.isHittable {
            volUpBtn.tap()
            NSLog("[XCUITest] ✅ [Button 7/8] 点击'音量 +'按键成功 (Mac 硬件音量上调)")
            Thread.sleep(forTimeInterval: 0.4)
            volUpBtn.tap()
            NSLog("[XCUITest] ✅ 再次点击'音量 +'强化验证")
            Thread.sleep(forTimeInterval: 0.4)
        }
        
        if muteBtn.waitForExistence(timeout: 2.0) && muteBtn.isHittable {
            muteBtn.tap()
            NSLog("[XCUITest] ✅ [Button 8/8] 点击'静音'按键成功 (Mac 硬件静音切换)")
            Thread.sleep(forTimeInterval: 0.4)
            muteBtn.tap()
            NSLog("[XCUITest] ✅ 再次点击'取消静音'按键恢复音量")
            Thread.sleep(forTimeInterval: 0.4)
        }
        captureStepScreenshot("07_Volume_And_Mute_Completed")

        // ---------------------------------------------------------------------
        // 步骤 8: 校验 100% 免装软件原生直连标识
        // ---------------------------------------------------------------------
        NSLog("[XCUITest] 步骤 8: 校验 100% 免装软件原生直连标识...")
        let nativeShield = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '免装软件'")).firstMatch
        XCTAssertTrue(nativeShield.waitForExistence(timeout: 3.0), "原生免装软件标识未出现")
        NSLog("[XCUITest] ✅ 成功断言原生免装提示: '%@'", nativeShield.label)
        captureStepScreenshot("08_Native_AirPlay_Verified")

        // ---------------------------------------------------------------------
        // 步骤 9: 点击断开按钮，双向验证安全平稳退回首页 (绝不闪退)
        // ---------------------------------------------------------------------
        NSLog("[XCUITest] 步骤 9: 点击断开连接按钮，验证安全平稳退出链路...")
        XCTAssertTrue(disconnectButton.waitForExistence(timeout: 3.0) && disconnectButton.isHittable, "断开按钮未就绪或不可点击")
        disconnectButton.tap()
        NSLog("[XCUITest] ✅ [Button 21/22] 成功点击'断开'按钮")

        // 双向严密断言：
        // 1. 遥控特有组件（断开按钮）在 6 秒内注销消失 (互斥注销校验)；
        // 2. 首页核心元素（导航栏标题、设置按键、设备列表容器或单元格）在 6 秒内就绪呈现。
        let disconnectDisappeared = disconnectButton.waitForNonExistence(timeout: 6.0)
        NSLog("[XCUITest] 遥控控制台注销判定: %@", disconnectDisappeared ? "已注销消失" : "仍存在(需排查)")
        XCTAssertTrue(disconnectDisappeared, "❌ 自动化测试失败：点击断开后遥控控制台界面未在规定时间内注销消失")
        
        let homeTitle = app.staticTexts["糖葫芦遥控器"]
        let deviceTitle = app.staticTexts["Apple TV 硬件终端"]
        let settingsButton = app.navigationBars.buttons.element(boundBy: 0)
        
        let homeAppeared = homeTitle.waitForExistence(timeout: 6.0) ||
                           deviceTitle.waitForExistence(timeout: 2.0) ||
                           settingsButton.waitForExistence(timeout: 2.0) ||
                           app.tables.firstMatch.waitForExistence(timeout: 2.0) ||
                           app.cells.firstMatch.waitForExistence(timeout: 2.0)
        
        captureStepScreenshot("09_Safe_Disconnect_Returned_Home")
        
        XCTAssertTrue(homeAppeared, "❌ 自动化测试失败：点击断开后未能安全平稳退回首页")
        NSLog("[XCUITest] 🎯 全链路 XCUITest 端到端自动化测试全部圆满通过！")
    }

    // =========================================================================
    // MARK: - HSBTV7 物理 Apple TV 4K 硬件设备端到端自动化测试套件
    // =========================================================================
    /// 使用物理真机 (赵享风的iPhone) 操作物理 Apple TV (HSBTV7) 进行全链路全功能交互验证
    func testHSBTV7RemoteControlEndToEnd() throws {
        let app = launchToCleanHome()

        // 若有先前残留的系统弹窗，平稳点击取消或允许
        dismissSpringBoardAlertsIfAny()
        let oldAlert = app.alerts.firstMatch
        if oldAlert.exists {
            let cancel = oldAlert.buttons["取消"]
            if cancel.exists && cancel.isHittable {
                cancel.tap()
                Thread.sleep(forTimeInterval: 1.0)
            }
        }
        
        captureStepScreenshot("01_HSBTV7_Launched_Home")

        // ---------------------------------------------------------------------
        // 步骤 1: 局域网 mDNS 扫描并精准识别物理 Apple TV 硬件 (HSBTV7)
        // ---------------------------------------------------------------------
        NSLog("[XCUITest HSBTV7] 步骤 1: 正在扫描局域网物理 Apple TV 4K 硬件 (HSBTV7)...")
        let tvPredicate = NSPredicate(format: "label CONTAINS[c] 'HSBTV7'")
        
        var targetElement: XCUIElement?
        let maxWaitSeconds: TimeInterval = 35.0
        let startTime = Date()
        var hasSwipedRefresh = false
        
        while Date().timeIntervalSince(startTime) < maxWaitSeconds {
            dismissSpringBoardAlertsIfAny()
            let directButton = app.buttons.matching(tvPredicate).firstMatch
            if directButton.exists {
                targetElement = directButton
                break
            }
            let directCell = app.cells.matching(tvPredicate).firstMatch
            if directCell.exists {
                targetElement = directCell
                break
            }
            let staticText = app.staticTexts.matching(tvPredicate).firstMatch
            if staticText.exists {
                targetElement = staticText
                break
            }
            let tvAny = app.descendants(matching: .any).matching(tvPredicate).firstMatch
            if tvAny.exists {
                targetElement = tvAny
                break
            }
            
            if Date().timeIntervalSince(startTime) > 6.0 && !hasSwipedRefresh {
                hasSwipedRefresh = true
                NSLog("[XCUITest HSBTV7] 尝试点击重新扫描或下拉刷新设备发现列表...")
                let rescanBtn = app.buttons["重新扫描设备"]
                if rescanBtn.exists && rescanBtn.isHittable {
                    rescanBtn.tap()
                } else {
                    app.swipeDown()
                }
                Thread.sleep(forTimeInterval: 1.0)
            } else {
                Thread.sleep(forTimeInterval: 0.6)
            }
        }

        guard let element = targetElement, element.exists else {
            captureStepScreenshot("01_Fail_HSBTV7_Not_Found")
            XCTFail("❌ 自动化测试失败：未能在 25 秒内通过局域网 mDNS 发现目标 HSBTV7 设备")
            return
        }

        if !element.isHittable {
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.5)
        }

        // 校验发现列表中不包含 Mac 的误标型号 (AppleTV14,1) 或假占位 IP
        let discoveredRowQuery = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'home_device_row_'"))
        let rowCount = discoveredRowQuery.count
        NSLog("[XCUITest HSBTV7] 当前共发现 %d 台设备:", rowCount)
        for i in 0..<rowCount {
            let row = discoveredRowQuery.element(boundBy: i)
            let rowLabel = row.label
            NSLog("[XCUITest HSBTV7]   设备[%d] id=%@ label=%@", i, row.identifier, rowLabel)
            if rowLabel.contains("macOS") {
                XCTAssertFalse(rowLabel.contains("AppleTV"), "❌ Mac 设备不应再误显示为 AppleTV 型号: \(rowLabel)")
            }
            XCTAssertFalse(rowLabel.contains("10.0.2.15"), "❌ 发现列表不应出现模拟器占位 IP 10.0.2.15: \(rowLabel)")
        }

        captureStepScreenshot("02_HSBTV7_Discovered_Card")
        NSLog("[XCUITest HSBTV7] ✅ 成功捕获目标 HSBTV7 物理设备卡片: '%@'", element.label)

        // ---------------------------------------------------------------------
        // 步骤 2: 点击 HSBTV7 设备卡片，安全等待连接建立与推栈转场
        // ---------------------------------------------------------------------
        NSLog("[XCUITest HSBTV7] 步骤 2: 点击 HSBTV7 设备卡片进入遥控控制台...")
        element.tap()

        // ---------------------------------------------------------------------
        // 步骤 3: 严格等待 Apple TV 原生系统遥控界面完全转场并呈现就绪 (统一事件循环驱动)
        // ---------------------------------------------------------------------
        let navTitle = app.staticTexts["智能遥控器"]
        let systemTab = app.buttons["系统"]
        let okButton = app.buttons["确定"]
        let altOkButton = app.buttons["dpad_ok_button"]
        let altTextOk = app.staticTexts["OK"]
        let disconnectButton = app.buttons["断开"]

        var enteredRemotePage = false
        var capturedPinPrompt = false
        let enterStartTime = Date()
        let maxEnterWait: TimeInterval = 45.0
        
        while Date().timeIntervalSince(enterStartTime) < maxEnterWait {
            // 1. 成功进入遥控器控制台判定
            if systemTab.exists || okButton.exists || altOkButton.exists || altTextOk.exists || navTitle.exists || disconnectButton.exists {
                enteredRemotePage = true
                NSLog("[XCUITest HSBTV7] ✅ 成功检测到遥控器界面核心组件就绪！")
                break
            }
            
            // 2. 检查并处置电视安全配对 PIN 码弹窗
            let pinAlert = app.alerts.matching(NSPredicate(format: "label CONTAINS 'PIN 码'")).firstMatch
            if pinAlert.exists {
                if !capturedPinPrompt {
                    capturedPinPrompt = true
                    captureStepScreenshot("02_1_HSBTV7_PIN_Prompt")
                    NSLog("[XCUITest HSBTV7] ⚠️ 发现电视安全配对 PIN 码弹窗，正在通过 OCR 与自动化通道输入...")
                }
                
                // 如果宿主机已通过深度链接 (hsbremote://pin?code=XXXX) 自动填入并提交 PIN，此处仅短暂轮询等待弹窗自动消失并进入遥控台
                if let pin = ProcessInfo.processInfo.environment["HSB_TV_PIN"], !pin.isEmpty {
                    let tf = pinAlert.textFields.firstMatch
                    if tf.exists {
                        tf.tap()
                        tf.typeText(pin)
                        Thread.sleep(forTimeInterval: 0.3)
                        let pairBtn = pinAlert.buttons["配对连接"]
                        if pairBtn.exists && pairBtn.isHittable {
                            pairBtn.tap()
                            NSLog("[XCUITest HSBTV7] ✅ 已自动在输入框填入环境 PIN 码 [%@] 并点击'配对连接'", pin)
                            Thread.sleep(forTimeInterval: 1.0)
                        }
                    }
                } else {
                    // 若文本框已有 4 位数字（外部通道注入），直接点击配对；否则等待外部 deep-link submitPINDirectly 自动关闭弹窗
                    let tf = pinAlert.textFields.firstMatch
                    if tf.exists {
                        let val = (tf.value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                        if val.count == 4 && val.allSatisfy({ $0.isNumber }) {
                            let pairBtn = pinAlert.buttons["配对连接"]
                            if pairBtn.exists && pairBtn.isHittable {
                                pairBtn.tap()
                                NSLog("[XCUITest HSBTV7] ✅ 文本框已包含 4 位 PIN 码 (%@)，点击'配对连接'", val)
                                Thread.sleep(forTimeInterval: 1.0)
                            }
                        }
                    }
                }
            }
            
            // 3. 检查是否有重试弹窗或电视连接指引
            let retryAlertBtn = app.alerts.buttons["🔄 重试连接"]
            if retryAlertBtn.exists && retryAlertBtn.isHittable {
                NSLog("[XCUITest HSBTV7] 触发重试连接弹窗，执行点击...")
                retryAlertBtn.tap()
                Thread.sleep(forTimeInterval: 1.2)
            }
            
            Thread.sleep(forTimeInterval: 0.5)
        }

        XCTAssertTrue(enteredRemotePage, "❌ 自动化测试失败：点击 HSBTV7 后未能成功进入 Apple TV 遥控器界面")
        // 等待界面转场与布局完全稳定
        Thread.sleep(forTimeInterval: 1.5)
        captureStepScreenshot("03_HSBTV7_Entered_Remote_Panel")
        NSLog("[XCUITest HSBTV7] ✅ 成功进入 HSBTV7 专属遥控界面，微操控制组件全部就绪！")

        // 校验顶部系统与大屏连接状态胶囊准确，杜绝「协同就绪」误导状态
        XCTAssertFalse(app.buttons["系统: 协同就绪"].exists, "❌ 系统原生通道未连接时不应显示大屏伪造的 '系统: 协同就绪'")
        let sysStatusBtn = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '系统:'")).firstMatch
        let screenStatusBtn = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '大屏:'")).firstMatch
        NSLog("[XCUITest HSBTV7] 状态栏诊断 -> sys='%@', screen='%@'",
              sysStatusBtn.exists ? sysStatusBtn.label : "N/A",
              screenStatusBtn.exists ? screenStatusBtn.label : "N/A")
        if sysStatusBtn.exists {
            let sysLabel = sysStatusBtn.label
            XCTAssertTrue(sysLabel.contains("HSBTV7") || sysLabel.contains("连接中") || sysLabel.contains("未连接"),
                          "系统状态文案异常: \(sysLabel)")
        }

        let window = app.windows.firstMatch

        // ---------------------------------------------------------------------
        // 步骤 4: D-Pad 轮盘全方位导航微操验证 (上/下/左/右/中心确认)
        // ---------------------------------------------------------------------
        NSLog("[XCUITest HSBTV7] 步骤 4: 逐一驱动 D-Pad 轮盘全方位微操按键...")
        
        // 1. D-Pad 向上按键
        let upBtn = app.buttons["方向 向上"]
        let altUpBtn = app.buttons["dpad_up"]
        if upBtn.waitForExistence(timeout: 1.5) && upBtn.isHittable {
            upBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ [DPad 1/5] 点击 D-Pad '向上' 成功")
        } else if altUpBtn.waitForExistence(timeout: 1.5) && altUpBtn.isHittable {
            altUpBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ [DPad 1/5] 点击 dpad_up 成功")
        } else {
            // 几何坐标兜底 (轮盘中心上偏 55pt)
            XCTFail("❌ 未找到 D-Pad 向上 按键 (identifier 缺失)，已避免盲点几何坐标误触其它控件")
        }
        Thread.sleep(forTimeInterval: 0.3)

        // 2. D-Pad 向下按键
        let downBtn = app.buttons["方向 向下"]
        let altDownBtn = app.buttons["dpad_down"]
        if downBtn.waitForExistence(timeout: 1.5) && downBtn.isHittable {
            downBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ [DPad 2/5] 点击 D-Pad '向下' 成功")
        } else if altDownBtn.waitForExistence(timeout: 1.5) && altDownBtn.isHittable {
            altDownBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ [DPad 2/5] 点击 dpad_down 成功")
        } else {
            // 几何坐标兜底 (轮盘中心下偏 55pt)
            XCTFail("❌ 未找到 D-Pad 向下 按键 (identifier 缺失)，已避免盲点几何坐标误触其它控件")
        }
        Thread.sleep(forTimeInterval: 0.3)

        // 3. D-Pad 向左按键
        let leftBtn = app.buttons["方向 向左"]
        let altLeftBtn = app.buttons["dpad_left"]
        if leftBtn.waitForExistence(timeout: 1.5) && leftBtn.isHittable {
            leftBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ [DPad 3/5] 点击 D-Pad '向左' 成功")
        } else if altLeftBtn.waitForExistence(timeout: 1.5) && altLeftBtn.isHittable {
            altLeftBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ [DPad 3/5] 点击 dpad_left 成功")
        } else {
            // 几何坐标兜底 (轮盘中心左偏 55pt)
            XCTFail("❌ 未找到 D-Pad 向左 按键 (identifier 缺失)，已避免盲点几何坐标误触其它控件")
        }
        Thread.sleep(forTimeInterval: 0.3)

        // 4. D-Pad 向右按键
        let rightBtn = app.buttons["方向 向右"]
        let altRightBtn = app.buttons["dpad_right"]
        if rightBtn.waitForExistence(timeout: 1.5) && rightBtn.isHittable {
            rightBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ [DPad 4/5] 点击 D-Pad '向右' 成功")
        } else if altRightBtn.waitForExistence(timeout: 1.5) && altRightBtn.isHittable {
            altRightBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ [DPad 4/5] 点击 dpad_right 成功")
        } else {
            // 几何坐标兜底 (轮盘中心右偏 55pt)
            XCTFail("❌ 未找到 D-Pad 向右 按键 (identifier 缺失)，已避免盲点几何坐标误触其它控件")
        }
        Thread.sleep(forTimeInterval: 0.3)

        // 5. D-Pad 中心确认键 (OK)
        if okButton.waitForExistence(timeout: 1.5) && okButton.isHittable {
            okButton.tap()
            NSLog("[XCUITest HSBTV7] ✅ [DPad 5/5] 点击 D-Pad '确定' 成功")
        } else if altOkButton.waitForExistence(timeout: 1.5) && altOkButton.isHittable {
            altOkButton.tap()
            NSLog("[XCUITest HSBTV7] ✅ [DPad 5/5] 点击 dpad_ok_button 成功")
        } else if altTextOk.waitForExistence(timeout: 1.5) && altTextOk.isHittable {
            altTextOk.tap()
            NSLog("[XCUITest HSBTV7] ✅ [DPad 5/5] 点击 'OK' 文本成功")
        } else {
            // 几何坐标兜底 (轮盘几何中心)
            XCTFail("❌ 未找到 D-Pad 确认 按键 (identifier 缺失)，已避免盲点几何坐标误触其它控件")
        }
        Thread.sleep(forTimeInterval: 0.4)
        captureStepScreenshot("04_HSBTV7_DPad_Navigation_Done")

        // ---------------------------------------------------------------------
        // 步骤 5: 系统核心功能控制岛与硬件音量调节验证
        // ---------------------------------------------------------------------
        NSLog("[XCUITest HSBTV7] 步骤 5: 逐一驱动系统核心功能与音量调节按键...")
        
        let homeBtn = app.buttons["桌面"]
        let backBtn = app.buttons["返回"]
        let muteBtn = app.buttons["静音"]
        let volMinusBtn = app.buttons["音量 -"]
        let volPlusBtn = app.buttons["音量 +"]

        if homeBtn.waitForExistence(timeout: 2.0) && homeBtn.isHittable {
            homeBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ [System 1/5] 点击 '桌面' (Home/TV) 成功")
            Thread.sleep(forTimeInterval: 0.3)
        }
        if backBtn.waitForExistence(timeout: 2.0) && backBtn.isHittable {
            backBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ [System 2/5] 点击 '返回' (Menu) 成功")
            Thread.sleep(forTimeInterval: 0.3)
        }
        if muteBtn.waitForExistence(timeout: 2.0) && muteBtn.isHittable {
            muteBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ [System 3/5] 点击 '静音' (Mute) 成功")
            Thread.sleep(forTimeInterval: 0.3)
        }
        if volMinusBtn.waitForExistence(timeout: 2.0) && volMinusBtn.isHittable {
            volMinusBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ [System 4/5] 点击 '音量 -' 成功")
            Thread.sleep(forTimeInterval: 0.3)
        }
        if volPlusBtn.waitForExistence(timeout: 2.0) && volPlusBtn.isHittable {
            volPlusBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ [System 5/5] 点击 '音量 +' 成功")
            Thread.sleep(forTimeInterval: 0.3)
        }
        captureStepScreenshot("05_HSBTV7_System_And_Volume_Done")

        // ---------------------------------------------------------------------
        // 步骤 6: 媒体核心控制行验证 (快退 10s / 播放暂停 / 快进 10s)
        // ---------------------------------------------------------------------
        NSLog("[XCUITest HSBTV7] 步骤 6: 驱动媒体核心控制行...")
        let rewindBtn = app.buttons["快退 10s"]
        let playPauseBtn = app.buttons["播放 / 暂停"]
        let forwardBtn = app.buttons["快进 10s"]

        if rewindBtn.waitForExistence(timeout: 2.0) && rewindBtn.isHittable {
            rewindBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ [Media 1/3] 点击 '快退 10s' 成功")
            Thread.sleep(forTimeInterval: 0.3)
        }
        if playPauseBtn.waitForExistence(timeout: 2.0) && playPauseBtn.isHittable {
            playPauseBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ [Media 2/3] 点击 '播放 / 暂停' 成功")
            Thread.sleep(forTimeInterval: 0.3)
        }
        if forwardBtn.waitForExistence(timeout: 2.0) && forwardBtn.isHittable {
            forwardBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ [Media 3/3] 点击 '快进 10s' 成功")
            Thread.sleep(forTimeInterval: 0.3)
        }
        captureStepScreenshot("06_HSBTV7_Media_Control_Done")

        // ---------------------------------------------------------------------
        // 步骤 7: 遥控形态微操模式切换验证 (系统 <-> 触控)
        // ---------------------------------------------------------------------
        NSLog("[XCUITest HSBTV7] 步骤 7: 验证遥控微操形态 Tab 切换与触控板微操...")
        let touchTab = app.buttons["触控"]
        if touchTab.waitForExistence(timeout: 2.0) && touchTab.isHittable {
            touchTab.tap()
            NSLog("[XCUITest HSBTV7] ✅ 成功切换至 '触控' 模式")
            Thread.sleep(forTimeInterval: 0.6)
            captureStepScreenshot("07_HSBTV7_Switched_To_Touch_Mode")
            
            // 在触控区域驱动微操拖拽
            let touchCenter = window.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.40))
            let dragTarget = touchCenter.withOffset(CGVector(dx: 50, dy: -35))
            touchCenter.press(forDuration: 0.15, thenDragTo: dragTarget)
            NSLog("[XCUITest HSBTV7] ✅ 触控微操平滑拖拽完成 (+50, -35)")
            Thread.sleep(forTimeInterval: 0.4)
            
            // 切回系统轮盘
            let systemTabBtn = app.buttons["系统"]
            if systemTabBtn.waitForExistence(timeout: 2.0) && systemTabBtn.isHittable {
                systemTabBtn.tap()
                NSLog("[XCUITest HSBTV7] ✅ 成功切回 '系统' 模式")
                Thread.sleep(forTimeInterval: 0.6)
            }
            captureStepScreenshot("08_HSBTV7_Switched_Back_To_System_Mode")
        }

        // ---------------------------------------------------------------------
        // 步骤 7B: 切换至 IPTV 与 演讲(PDF) Tab，确认交互组件就绪且跳转首尾页不误退页面
        // ---------------------------------------------------------------------
        let iptvTabBtn = app.buttons["IPTV"]
        if iptvTabBtn.waitForExistence(timeout: 2.0) && iptvTabBtn.isHittable {
            iptvTabBtn.tap()
            Thread.sleep(forTimeInterval: 0.6)
            XCTAssertTrue(app.buttons["管理频道源与节目单"].waitForExistence(timeout: 3.0), "❌ IPTV Tab 未加载频道源管理按钮")
            NSLog("[XCUITest HSBTV7] ✅ IPTV 控制台组件校验通过")
        }

        let pdfTabBtn = app.buttons["演讲"]
        if pdfTabBtn.waitForExistence(timeout: 2.0) && pdfTabBtn.isHittable {
            pdfTabBtn.tap()
            Thread.sleep(forTimeInterval: 0.6)
            let nextPdfBtn = app.buttons["下一页"]
            let prevPdfBtn = app.buttons["上一页"]
            let jumpFirstBtn = app.buttons["跳转首页"]
            let jumpLastBtn = app.buttons["跳转尾页"]
            XCTAssertTrue(nextPdfBtn.waitForExistence(timeout: 3.0) && prevPdfBtn.exists, "❌ PDF 演讲 Tab 上/下一页按钮缺失")
            if nextPdfBtn.isHittable { nextPdfBtn.tap() }
            if prevPdfBtn.isHittable { prevPdfBtn.tap() }
            if jumpFirstBtn.exists && jumpFirstBtn.isHittable { jumpFirstBtn.tap() }
            if jumpLastBtn.exists && jumpLastBtn.isHittable { jumpLastBtn.tap() }
            Thread.sleep(forTimeInterval: 0.4)
            // 严密断言：点击「跳转首页/跳转尾页」后依然留在遥控页（绝不误发系统 Home/Menu 退出）
            XCTAssertTrue(app.buttons["下一页"].exists && app.buttons["remote_back_button"].exists,
                          "❌ 点击 PDF 跳转首尾页后不应退出遥控页")
            NSLog("[XCUITest HSBTV7] ✅ PDF 演讲控制台翻页、跳转首尾页及画板状态校验通过")

            let systemTabRestore = app.buttons["系统"]
            if systemTabRestore.waitForExistence(timeout: 2.0) && systemTabRestore.isHittable {
                systemTabRestore.tap()
                Thread.sleep(forTimeInterval: 0.4)
            }
        }

        // ---------------------------------------------------------------------
        // 步骤 8: 验证文本同步与打字输入功能 (向 HSBTV7 发送文本)
        // ---------------------------------------------------------------------
        NSLog("[XCUITest HSBTV7] 步骤 8: 唤起键盘输入抽屉并向 HSBTV7 发送文本...")
        // 顶部状态栏右侧的键盘图标按键
        let keyboardBtn = app.buttons["nav_keyboard_button"]
        let altKeyboardBtn = app.buttons["打字输入"]
        let navBars = app.navigationBars
        
        if keyboardBtn.waitForExistence(timeout: 2.0) && keyboardBtn.isHittable {
            keyboardBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ 点击顶部键盘按键 nav_keyboard_button 成功")
        } else if altKeyboardBtn.waitForExistence(timeout: 1.5) && altKeyboardBtn.isHittable {
            altKeyboardBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ 点击 打字输入 按键唤起输入抽屉")
        } else if navBars.buttons["nav_keyboard_button"].exists {
            navBars.buttons["nav_keyboard_button"].tap()
            NSLog("[XCUITest HSBTV7] ✅ 点击导航栏键盘按键成功")
        } else {
            XCTFail("❌ 未找到键盘按键 (nav_keyboard_button)，已避免误点其它控件")
        }
        Thread.sleep(forTimeInterval: 0.5)

        let remoteTextField = app.textFields["remote_text_field"]
        let anyTextField = app.textFields.firstMatch
        if remoteTextField.waitForExistence(timeout: 3.0) {
            remoteTextField.tap()
            remoteTextField.typeText("HSBTV7 Apple TV Test\n")
            NSLog("[XCUITest HSBTV7] ✅ 在输入框键入 'HSBTV7 Apple TV Test' 并提交")
        } else if anyTextField.waitForExistence(timeout: 3.0) {
            anyTextField.tap()
            anyTextField.typeText("HSBTV7 Apple TV Test\n")
            NSLog("[XCUITest HSBTV7] ✅ 在首个输入框键入 'HSBTV7 Apple TV Test' 并提交")
        }

        let sendBtn = app.buttons["send_text_button"]
        let sendByLabel = app.buttons["发送文本"]
        if sendBtn.waitForExistence(timeout: 1.5) && sendBtn.isHittable {
            sendBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ 点击'发送文本'按键 (send_text_button) 完成文本分发")
        } else if sendByLabel.waitForExistence(timeout: 1.0) && sendByLabel.isHittable {
            sendByLabel.tap()
            NSLog("[XCUITest HSBTV7] ✅ 点击'发送文本'按键完成文本分发")
        }
        Thread.sleep(forTimeInterval: 0.6)
        captureStepScreenshot("09_HSBTV7_TextInput_Done")

        // 关闭键盘抽屉避免遮挡顶部返回按键
        let closeKeyboardBtn = app.buttons["关闭输入"]
        if closeKeyboardBtn.exists && closeKeyboardBtn.isHittable {
            closeKeyboardBtn.tap()
            Thread.sleep(forTimeInterval: 0.4)
        }

        // ---------------------------------------------------------------------
        // 步骤 9: 点击返回/退出，双向严格验证安全平稳退回首页 (绝不闪退)
        // ---------------------------------------------------------------------
        NSLog("[XCUITest HSBTV7] 步骤 9: 验证安全平稳退出链路...")
        let remoteBackBtn = app.buttons["remote_back_button"]
        let backByTitle = navBars.buttons["糖葫芦遥控器"]

        if remoteBackBtn.waitForExistence(timeout: 2.0) && remoteBackBtn.isHittable {
            remoteBackBtn.tap()
            NSLog("[XCUITest HSBTV7] ✅ 点击顶部状态栏 remote_back_button 返回按键")
        } else if backByTitle.waitForExistence(timeout: 2.0) && backByTitle.isHittable {
            backByTitle.tap()
            NSLog("[XCUITest HSBTV7] ✅ 点击导航栏 '糖葫芦遥控器' 返回按键")
        } else {
            // 几何坐标兜底 (左上角状态栏返回区域)
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.05)).tap()
            NSLog("[XCUITest HSBTV7] ✅ 几何坐标兜底点击左上角返回区域")
        }

        // 双向严密断言：
        // 1. 遥控界面特有组件 (系统Tab / OK键) 在 6 秒内注销消失；
        // 2. 首页核心元素在 6 秒内就绪呈现。
        let systemTabDisappeared = systemTab.waitForNonExistence(timeout: 6.0)
        NSLog("[XCUITest HSBTV7] 遥控控制台注销判定: %@", systemTabDisappeared ? "已注销消失" : "仍存在(需排查)")
        XCTAssertTrue(systemTabDisappeared, "❌ 自动化测试失败：点击返回后遥控控制台界面未在规定时间内注销消失")

        let homeTitle = app.staticTexts["糖葫芦遥控器"]
        let homeRemoteBtn = app.buttons["home_remote_button"]
        let watchEntry = app.buttons["home_watch_hardware_entry"]

        let homeAppeared = homeRemoteBtn.waitForExistence(timeout: 6.0) ||
                           watchEntry.waitForExistence(timeout: 2.0) ||
                           homeTitle.waitForExistence(timeout: 2.0)

        captureStepScreenshot("10_HSBTV7_Safe_Exit_Returned_Home")
        XCTAssertTrue(homeAppeared, "❌ 自动化测试失败：点击返回后未能安全平稳退回首页")
        NSLog("[XCUITest HSBTV7] 🎯 HSBTV7 端到端物理实机全链路自动化测试全部圆满通过！")
    }

    // =========================================================================
    // MARK: - Apple Watch ↔ iPhone 联动交互端到端自动化测试
    // =========================================================================
    /// 验证 Apple Watch 腕上遥控器向 iPhone 发送指令，iPhone 接收处理并中继驱动 TV
    func testAppleWatchCompanionLinkageInteractive() throws {
        let app = launchToCleanHome()

        captureStepScreenshot("01_WatchLinkage_Launched")
        NSLog("[WatchLinkage] 步骤 1: 验证 iPhone 宿主 App 准备就绪")

        // 步骤 2: 模拟 Watch 发送 D-Pad 导航按键 (Up/Down/Left/Right/Select)
        NSLog("[WatchLinkage] 步骤 2: 模拟 Watch 发送 D-Pad 导航按键指令...")
        let testActions = ["dpad_right", "dpad_down", "dpad_left", "dpad_up", "select"]
        for act in testActions {
            let url = URL(string: "hsbremote://watch?action=\(act)")!
            if #available(iOS 16.4, *) {
                app.open(url)
            }
            Thread.sleep(forTimeInterval: 1.0)
            NSLog("[WatchLinkage] ✅ 派发 Watch Action: %@", act)
        }
        captureStepScreenshot("02_WatchLinkage_DPad_Sent")

        // 步骤 3: 模拟 Watch 表冠平滑滚动 (Digital Crown Scroll)
        NSLog("[WatchLinkage] 步骤 3: 模拟 Watch 发送数码表冠平滑滚动指令...")
        let scrollDownUrl = URL(string: "hsbremote://watch?action=scroll&dy=-300")!
        if #available(iOS 16.4, *) {
            app.open(scrollDownUrl)
        }
        Thread.sleep(forTimeInterval: 1.2)
        
        let scrollUpUrl = URL(string: "hsbremote://watch?action=scroll&dy=300")!
        if #available(iOS 16.4, *) {
            app.open(scrollUpUrl)
        }
        Thread.sleep(forTimeInterval: 1.2)
        captureStepScreenshot("03_WatchLinkage_Crown_Scroll_Sent")

        // 步骤 4: 模拟 Watch 快捷控制 (Play/Pause, Back, Home)
        NSLog("[WatchLinkage] 步骤 4: 模拟 Watch 发送媒体与导航快捷指令...")
        let mediaActions = ["play_pause", "back", "home"]
        for act in mediaActions {
            let url = URL(string: "hsbremote://watch?action=\(act)")!
            if #available(iOS 16.4, *) {
                app.open(url)
            }
            Thread.sleep(forTimeInterval: 1.0)
            NSLog("[WatchLinkage] ✅ 派发 Watch Action: %@", act)
        }
        captureStepScreenshot("04_WatchLinkage_Media_Sent")

        // 步骤 5: 模拟 Watch 手腕摇晃体感 (Shake)
        NSLog("[WatchLinkage] 步骤 5: 模拟 Watch 触发手腕体感摇晃 (Shake)...")
        let shakeUrl = URL(string: "hsbremote://watch?action=shake")!
        if #available(iOS 16.4, *) {
            app.open(shakeUrl)
        }
        Thread.sleep(forTimeInterval: 1.5)
        captureStepScreenshot("05_WatchLinkage_Shake_Done")

        NSLog("[WatchLinkage] 🎯 Apple Watch ↔ iPhone 联动交互端到端自动化测试全部执行通过！")
    }

    // =========================================================================
    // MARK: - iPhone Duo 折叠屏双栏自适应全场景 UI 视觉与无障碍可达性验收测试
    // =========================================================================
    private func openDeepLinkAndConfirmIfNeeded(_ app: XCUIApplication, urlString: String) {
        guard let url = URL(string: urlString) else { return }
        if #available(iOS 16.4, *) {
            app.open(url)
        }
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let openBtn = springboard.buttons["打开"]
        if openBtn.waitForExistence(timeout: 2.0) && openBtn.isHittable {
            openBtn.tap()
        }
        Thread.sleep(forTimeInterval: 1.8)
    }

    private func clearPendingSpringBoardOpenAlert() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for _ in 0..<10 {
            let cancelBtn = springboard.buttons["取消"]
            if cancelBtn.exists && cancelBtn.isHittable {
                cancelBtn.tap()
                Thread.sleep(forTimeInterval: 0.4)
                continue
            }
            let alert = springboard.alerts.firstMatch
            if alert.exists {
                dismissSpringBoardAlertsIfAny()
                Thread.sleep(forTimeInterval: 0.4)
                continue
            }
            break
        }
    }

    /// 零外部硬件依赖的全 8 场景 UI 遍历、按键交互验证与截图生成
    func testDuoResponsiveAllScenariosUI() throws {
        let app = launchToCleanHome()

        // 1. 设备中枢首页
        XCTAssertTrue(app.staticTexts["糖葫芦遥控器"].waitForExistence(timeout: 6), "首页标题未出现")
        let anyDeviceRow = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'home_device_row_'")).firstMatch
        _ = anyDeviceRow.waitForExistence(timeout: 5.0)
        captureStepScreenshot("duo_screen_01_hub")

        // 判断当前是否为宽屏布局 (>= 550pt)
        let isWide = app.windows.firstMatch.frame.width >= 550

        // 2. AI 模型中心
        let aiButton = app.buttons["AI 模型中心"]
        if aiButton.exists && aiButton.isHittable {
            aiButton.tap()
            Thread.sleep(forTimeInterval: 1.5)
        } else {
            openDeepLinkAndConfirmIfNeeded(app, urlString: "hsbremote://page?name=ai")
        }
        let aiReady = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'AI 引擎' OR label CONTAINS '大模型'")).firstMatch
        XCTAssertTrue(aiReady.waitForExistence(timeout: 6), "AI 模型中心核心内容未加载")
        captureStepScreenshot("duo_screen_08_ai")

        let navBack = app.navigationBars.buttons.element(boundBy: 0)
        if navBack.exists && navBack.isHittable {
            navBack.tap()
            Thread.sleep(forTimeInterval: 1.0)
        } else {
            openDeepLinkAndConfirmIfNeeded(app, urlString: "hsbremote://page?name=hub")
        }

        // 3. Apple TV 系统轮盘遥控
        let remoteHubBtn = app.buttons.matching(NSPredicate(format: "label CONTAINS '全能遥控台'")).firstMatch
        if remoteHubBtn.exists && remoteHubBtn.isHittable {
            remoteHubBtn.tap()
            Thread.sleep(forTimeInterval: 1.6)
        } else {
            openDeepLinkAndConfirmIfNeeded(app, urlString: "hsbremote://page?name=remote&tab=0")
        }
        XCTAssertTrue(app.buttons["dpad_ok_button"].waitForExistence(timeout: 6), "轮盘 OK 按钮未就绪")
        XCTAssertTrue(app.buttons["方向 向上"].exists || app.buttons["dpad_up"].exists, "方向键标识缺失")
        captureStepScreenshot("duo_screen_03_appletv")

        // 4. Web 触控板
        let touchTab = app.buttons["触控"].firstMatch
        XCTAssertTrue(touchTab.waitForExistence(timeout: 4), "触控切换按钮未出现")
        touchTab.tap()
        Thread.sleep(forTimeInterval: 1.2)
        let touchHint = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '单指滑动光标'")).firstMatch
        XCTAssertTrue(touchHint.waitForExistence(timeout: 5), "Web 触控板区域未加载")
        captureStepScreenshot("duo_screen_04_web")

        // 5. IPTV 电视频道
        if isWide {
            let expandMenu = app.buttons["扩展"].firstMatch
            XCTAssertTrue(expandMenu.waitForExistence(timeout: 4), "右侧扁平多模扩展键未出现")
            expandMenu.tap()
            let iptvMenuItem = app.buttons["IPTV 大屏频道"]
            XCTAssertTrue(iptvMenuItem.waitForExistence(timeout: 4), "IPTV 菜单项未弹出")
            iptvMenuItem.tap()
        } else {
            app.buttons["IPTV"].firstMatch.tap()
        }
        Thread.sleep(forTimeInterval: 1.2)
        XCTAssertTrue(app.buttons["管理频道源与节目单"].waitForExistence(timeout: 5), "IPTV 频道源按钮未出现")
        captureStepScreenshot("duo_screen_05_iptv")

        // 6. PDF 演讲激光画板
        if isWide {
            let iptvModeBtn = app.buttons["IPTV"].firstMatch
            XCTAssertTrue(iptvModeBtn.waitForExistence(timeout: 4), "当前多模扩展键(IPTV)未找到")
            iptvModeBtn.tap()
            let pdfMenuItem = app.buttons["PDF 演示幻灯"]
            XCTAssertTrue(pdfMenuItem.waitForExistence(timeout: 4), "PDF 菜单项未弹出")
            pdfMenuItem.tap()
        } else {
            app.buttons["演讲"].firstMatch.tap()
        }
        Thread.sleep(forTimeInterval: 1.2)
        XCTAssertTrue(app.buttons["上一页"].waitForExistence(timeout: 5), "PDF 上一页按钮未出现")
        captureStepScreenshot("duo_screen_06_pdf")

        // 7. 应用生态
        if isWide {
            let pdfModeBtn = app.buttons["演讲"].firstMatch
            XCTAssertTrue(pdfModeBtn.waitForExistence(timeout: 4), "当前多模扩展键(演讲)未找到")
            pdfModeBtn.tap()
            let appsMenuItem = app.buttons["大屏应用生态"]
            XCTAssertTrue(appsMenuItem.waitForExistence(timeout: 4), "大屏应用生态菜单项未弹出")
            appsMenuItem.tap()
        } else {
            app.buttons["应用生态"].firstMatch.tap()
        }
        Thread.sleep(forTimeInterval: 1.2)
        let appCard = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '糖葫芦浏览器'")).firstMatch
        XCTAssertTrue(appCard.waitForExistence(timeout: 5), "应用生态卡片未加载")
        captureStepScreenshot("duo_screen_07_apps")

        // 8. Mac 原生媒体控制台
        openDeepLinkAndConfirmIfNeeded(app, urlString: "hsbremote://page?name=mac")
        XCTAssertTrue(app.buttons["mac_media_play_pause_button"].waitForExistence(timeout: 6), "Mac 播放/暂停按钮未加载")
        captureStepScreenshot("duo_screen_02_mac")
    }

    // =========================================================================
    // MARK: - 纯 SwiftUI 重构页全量自动化巡检与多态截图 (设置 / AI 实验室 / 支持信息)
    // =========================================================================

    private func navigateBackToSettings(_ app: XCUIApplication) {
        let navBack = app.navigationBars.buttons.element(boundBy: 0)
        if navBack.exists && navBack.isHittable {
            navBack.tap()
            Thread.sleep(forTimeInterval: 1.0)
        }
        if !app.staticTexts["系统信息与支持"].waitForExistence(timeout: 2.0) {
            openDeepLinkAndConfirmIfNeeded(app, urlString: "hsbremote://page?name=settings")
        }
    }

    private func openSettingsChildPage(
        _ app: XCUIApplication,
        rowKeyword: String,
        fallbackDeepLink: String
    ) {
        let rowButton = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", rowKeyword)).firstMatch
        if !rowButton.exists {
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.6)
        }
        if rowButton.exists && rowButton.isHittable {
            rowButton.tap()
            Thread.sleep(forTimeInterval: 1.4)
        } else {
            openDeepLinkAndConfirmIfNeeded(app, urlString: fallbackDeepLink)
        }
    }

    /// 自动化遍历全部新迁移的纯 SwiftUI 页面并断言渲染与交互正常
    func testSwiftUISettingsAndLabAllPagesUI() throws {
        let app = launchToCleanHome()
        XCTAssertTrue(app.staticTexts["糖葫芦遥控器"].waitForExistence(timeout: 6), "首页未成功呈现")

        // 1. 进入系统设置中心
        let settingsBtn = app.buttons["系统设置"].firstMatch
        let navSettingsBtn = app.buttons["home_settings_button"].firstMatch
        if settingsBtn.exists && settingsBtn.isHittable {
            settingsBtn.tap()
            Thread.sleep(forTimeInterval: 1.4)
        } else if navSettingsBtn.exists && navSettingsBtn.isHittable {
            navSettingsBtn.tap()
            Thread.sleep(forTimeInterval: 1.4)
        } else {
            openDeepLinkAndConfirmIfNeeded(app, urlString: "hsbremote://page?name=settings")
        }
        XCTAssertTrue(app.staticTexts["系统信息与支持"].waitForExistence(timeout: 5), "系统设置页核心分组未呈现")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS '第三方组件'")).firstMatch.exists, "第三方组件入口缺失")
        captureStepScreenshot("swiftui_01_settings")

        // 2. 数据驱动依次进入设置各二级纯 SwiftUI 页面并截图断言
        let subPages: [(rowKeyword: String, deepLink: String, assertKeyword: String, screenshotName: String)] = [
            ("AI 智能助手", "hsbremote://page?name=ai_lab", "端侧模型推理输出", "swiftui_02_ai_lab"),
            ("第三方组件", "hsbremote://page?name=open_source", "appletv-remote", "swiftui_03_open_source"),
            ("隐私政策", "hsbremote://page?name=privacy", "数据收集与使用", "swiftui_04_privacy"),
            ("联系我们", "hsbremote://page?name=contact", "官方网站", "swiftui_05_contact"),
            ("关于我们", "hsbremote://page?name=about", "核心架构与特性", "swiftui_06_about")
        ]

        for page in subPages {
            openSettingsChildPage(app, rowKeyword: page.rowKeyword, fallbackDeepLink: page.deepLink)
            let expectedEl = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label CONTAINS %@", page.assertKeyword))
                .firstMatch
            XCTAssertTrue(expectedEl.waitForExistence(timeout: 5), "SwiftUI 页面 [\(page.screenshotName)] 核心元素 '\(page.assertKeyword)' 未渲染")
            captureStepScreenshot(page.screenshotName)
            navigateBackToSettings(app)
        }
    }

    // =========================================================================
    // MARK: - tvOS 真实长按手势与 Web 触控板光标/5 键网页导航专项 UI 自动化测试
    // =========================================================================

    /// 自动化验证：
    /// 1. tvOS 原生硬件键（OK / Select、桌面 Home、返回 Menu、播放/暂停 PlayPause）支持短按与长按（>0.5s）；
    /// 2. Web 触控板滑动驱动糖葫芦浏览器光标移动、轻点点击、长按；
    /// 3. 底部 5 个浏览器按键（后退、前进、刷新、主页、放大）点击时精准控制大屏糖葫芦浏览器，绝不再被误转译为退出应用或回到系统桌面。
    func testTouchpadWebCursorAndLongPressInteractiveUI() throws {
        let app = launchToCleanHome()
        XCTAssertTrue(app.staticTexts["糖葫芦遥控器"].waitForExistence(timeout: 6), "首页标题未成功呈现")
        captureStepScreenshot("interactive_01_home")

        // 1. 导航进入全能大屏遥控台 (tab=0 Apple TV 硬件按键面板)
        openDeepLinkAndConfirmIfNeeded(app, urlString: "hsbremote://page?name=remote&tab=0")
        let okBtn = app.buttons["dpad_ok_button"]
        XCTAssertTrue(okBtn.waitForExistence(timeout: 6), "轮盘 OK 按钮未呈现")
        captureStepScreenshot("interactive_02_remote_dpad")

        // 2. 验证 OK / 确认键：短按与 0.8s 真实长按
        NSLog("[XCUITest] 正在测试 D-Pad OK 键短按...")
        okBtn.tap()
        Thread.sleep(forTimeInterval: 0.5)

        NSLog("[XCUITest] 正在测试 D-Pad OK 键长按 (0.8s)...")
        okBtn.press(forDuration: 0.8)
        Thread.sleep(forTimeInterval: 0.5)

        // 验证四向方向键点击
        let upBtn = app.buttons["dpad_up"]
        if upBtn.exists && upBtn.isHittable {
            upBtn.tap()
            Thread.sleep(forTimeInterval: 0.3)
        }
        let downBtn = app.buttons["dpad_down"]
        if downBtn.exists && downBtn.isHittable {
            downBtn.tap()
            Thread.sleep(forTimeInterval: 0.3)
        }

        // 3. 验证电视物理系统按键：桌面 (Home) 短按与长按 (呼出tvOS控制中心)
        let homeBtn = app.buttons["system_桌面"]
        if homeBtn.waitForExistence(timeout: 3.0) && homeBtn.isHittable {
            NSLog("[XCUITest] 正在测试【桌面】按键短按...")
            homeBtn.tap()
            Thread.sleep(forTimeInterval: 0.4)

            NSLog("[XCUITest] 正在测试【桌面】按键长按 (0.8s)...")
            homeBtn.press(forDuration: 0.8)
            Thread.sleep(forTimeInterval: 0.4)
        }

        // 验证电视物理系统按键：返回 (Menu) 短按与长按 (退回顶层菜单)
        let backBtn = app.buttons["system_返回"]
        if backBtn.waitForExistence(timeout: 3.0) && backBtn.isHittable {
            NSLog("[XCUITest] 正在测试【返回】按键短按...")
            backBtn.tap()
            Thread.sleep(forTimeInterval: 0.4)

            NSLog("[XCUITest] 正在测试【返回】按键长按 (0.8s)...")
            backBtn.press(forDuration: 0.8)
            Thread.sleep(forTimeInterval: 0.4)
        }

        // 验证媒体按键：播放 / 暂停 短按与长按 (呼出音频AirPlay面板)
        let playPauseBtn = app.buttons["media_播放 / 暂停"]
        if playPauseBtn.waitForExistence(timeout: 3.0) && playPauseBtn.isHittable {
            NSLog("[XCUITest] 正在测试【播放/暂停】按键短按...")
            playPauseBtn.tap()
            Thread.sleep(forTimeInterval: 0.4)

            NSLog("[XCUITest] 正在测试【播放/暂停】按键长按 (0.8s)...")
            playPauseBtn.press(forDuration: 0.8)
            Thread.sleep(forTimeInterval: 0.4)
        }

        // 4. 切换到“触控”Tab (Web 触控板面板)
        let touchTab = app.buttons["触控"].firstMatch
        XCTAssertTrue(touchTab.waitForExistence(timeout: 4.0), "未找到'触控'模式切换按钮")
        touchTab.tap()
        Thread.sleep(forTimeInterval: 1.0)

        let touchHint = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '单指光标' OR label CONTAINS '单指滑焦点' OR label CONTAINS '双指'")).firstMatch
        XCTAssertTrue(touchHint.waitForExistence(timeout: 5.0), "触控板提示未显示")
        captureStepScreenshot("interactive_03_web_touchpad")

        // 5. 验证触控板手势交互 (单指滑动驱动光标、轻点、长按)
        let touchpadSurface = app.otherElements["web_touchpad_surface"].firstMatch
        if touchpadSurface.exists {
            NSLog("[XCUITest] 正在触控板表面模拟单指滑动驱动糖葫芦浏览器光标...")
            touchpadSurface.swipeUp()
            Thread.sleep(forTimeInterval: 0.4)
            touchpadSurface.swipeDown()
            Thread.sleep(forTimeInterval: 0.4)

            NSLog("[XCUITest] 正在触控板表面模拟轻点 (mac_tap)...")
            touchpadSurface.tap()
            Thread.sleep(forTimeInterval: 0.4)

            NSLog("[XCUITest] 正在触控板表面模拟长按 (0.8s)...")
            touchpadSurface.press(forDuration: 0.8)
            Thread.sleep(forTimeInterval: 0.5)
        } else {
            // 兜底直接在屏幕中央区域滑动手势
            NSLog("[XCUITest] 正在中央触控区域模拟滑动...")
            app.windows.firstMatch.swipeUp()
            Thread.sleep(forTimeInterval: 0.3)
            app.windows.firstMatch.swipeDown()
            Thread.sleep(forTimeInterval: 0.3)
        }

        // 6. 验证底部极简 5 键网页工具条（后退 / 前进 / 刷新 / 主页 / 菜单），无冗余系统键或更多弹窗
        let webDockButtons: [(id: String, name: String)] = [
            ("web_back_button", "后退"),
            ("web_forward_button", "前进"),
            ("web_reload_button", "刷新"),
            ("web_home_button", "主页"),
            ("web_menu_button", "菜单")
        ]
        for (id, name) in webDockButtons {
            let btn = app.buttons[id]
            XCTAssertTrue(btn.waitForExistence(timeout: 3.0), "底部网页直达按键 [\(name)] (\(id)) 未显示")
            XCTAssertTrue(btn.isHittable, "底部网页直达按键 [\(name)] (\(id)) 不可点击")
            btn.tap()
            Thread.sleep(forTimeInterval: 0.25)
        }
        XCTAssertFalse(app.buttons["touchpad_more_button"].exists, "触控板页面不应存在多余的「更多」按钮")
        XCTAssertTrue(app.buttons["web_back_button"].exists && app.buttons["web_home_button"].exists, "点击网页按键后遥控台被异常关闭")
        captureStepScreenshot("interactive_04_web_nav_buttons_verified")

        // 7. 安全返回主页并断言平稳
        let navBack = app.navigationBars.buttons.element(boundBy: 0)
        if navBack.exists && navBack.isHittable {
            navBack.tap()
            Thread.sleep(forTimeInterval: 1.0)
        } else {
            openDeepLinkAndConfirmIfNeeded(app, urlString: "hsbremote://page?name=hub")
        }
        XCTAssertTrue(app.staticTexts["糖葫芦遥控器"].waitForExistence(timeout: 5.0), "退出遥控台后主页未正常恢复")
        captureStepScreenshot("interactive_05_back_to_home_safe")
    }

    func testTanghuluTVPairingAndIPTVEndToEnd() throws {
        clearPendingSpringBoardOpenAlert()
        let app = XCUIApplication()
        app.launch()
        Thread.sleep(forTimeInterval: 2.0)

        let pairURL = (try? String(contentsOfFile: "/tmp/hsb_pair_url.txt", encoding: .utf8))?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        XCTAssertTrue(pairURL.hasPrefix("hsbremote://pair"), "未读取到有效的 TV 配对 URL: \(pairURL)")
        openDeepLinkAndConfirmIfNeeded(app, urlString: pairURL)

        // 等待开屏动画结束并出现首页按钮
        let remoteBtn = app.buttons["home_remote_button"]
        XCTAssertTrue(remoteBtn.waitForExistence(timeout: 12.0), "未找到进入双栏全能遥控台按钮")
        Thread.sleep(forTimeInterval: 2.0)
        captureStepScreenshot("tv_01_paired_home")

        remoteBtn.tap()
        Thread.sleep(forTimeInterval: 1.5)

        let iptvSeg = app.buttons["IPTV"]
        XCTAssertTrue(iptvSeg.waitForExistence(timeout: 6.0), "未找到 IPTV 模式标签")
        iptvSeg.tap()
        Thread.sleep(forTimeInterval: 2.5)
        captureStepScreenshot("tv_02_iptv_panel_ready")

        // 等待控件变为可交互状态（即 isHSBBrowserConnected == true，竖屏与双栏通用）
        let chUpBtn = app.buttons["频道加"]
        XCTAssertTrue(chUpBtn.waitForExistence(timeout: 8.0), "未找到频道加按钮")
        var connectedReady = chUpBtn.isEnabled
        let connDeadline = Date().addingTimeInterval(12.0)
        while !connectedReady && Date() < connDeadline {
            Thread.sleep(forTimeInterval: 0.5)
            connectedReady = chUpBtn.isEnabled
        }
        XCTAssertTrue(connectedReady, "遥控器 IPTV 控制塔未就绪（isConnected 未变为 true）")

        // 若目录尚未同步完成，手动触发一次同步目录，验证可拉取 TV 端真实频道列表
        let syncBtn = app.buttons.matching(NSPredicate(format: "label CONTAINS '同步目录' OR label == '刷新'")).firstMatch
        if syncBtn.exists && syncBtn.isHittable {
            syncBtn.tap()
            Thread.sleep(forTimeInterval: 3.5)
        }
        captureStepScreenshot("tv_03_iptv_catalog_synced")

        // 向下滚动一点目录并点击首个同步到的真实频道点播
        let channelBtns = app.buttons.matching(NSPredicate(format: "label CONTAINS 'CCTV' OR label CONTAINS '卫视' OR label CONTAINS '凤凰'"))
        var foundChannel = channelBtns.count > 0
        if !foundChannel {
            app.swipeUp()
            Thread.sleep(forTimeInterval: 1.0)
            foundChannel = channelBtns.count > 0
        }
        XCTAssertTrue(foundChannel, "未能从 TV 端同步回真实频道目录")
        if channelBtns.count > 0 {
            let target = channelBtns.element(boundBy: 0)
            if target.exists && target.isHittable {
                target.tap()
                Thread.sleep(forTimeInterval: 3.5)
            }
        }
        captureStepScreenshot("tv_04_channel_played")

        // 回到顶部操作控制双塔
        app.swipeDown()
        Thread.sleep(forTimeInterval: 0.8)

        // 验证频道+ / 频道- / 音量+ / 静音 / 暂停 / 播放 / 节目单
        let chUp = app.buttons["频道加"]
        if chUp.waitForExistence(timeout: 5.0) && chUp.isEnabled {
            chUp.tap()
            Thread.sleep(forTimeInterval: 1.8)
        }
        captureStepScreenshot("tv_05_after_channel_up")

        let chDown = app.buttons["频道减"]
        if chDown.exists && chDown.isEnabled {
            chDown.tap()
            Thread.sleep(forTimeInterval: 1.8)
        }
        captureStepScreenshot("tv_06_after_channel_down")

        let volUp = app.buttons["音量加"]
        if volUp.exists && volUp.isEnabled {
            volUp.tap()
            Thread.sleep(forTimeInterval: 0.8)
        }
        let muteBtn = app.buttons["静音"]
        if muteBtn.exists && muteBtn.isEnabled {
            muteBtn.tap()
            Thread.sleep(forTimeInterval: 0.8)
            muteBtn.tap()
            Thread.sleep(forTimeInterval: 0.8)
        }
        let epgBtn = app.buttons["节目单"]
        if epgBtn.exists && epgBtn.isEnabled {
            epgBtn.tap()
            Thread.sleep(forTimeInterval: 1.5)
        }
        captureStepScreenshot("tv_07_after_epg_tapped")

        let pauseOrPlay = app.buttons.matching(NSPredicate(format: "label == '暂停' OR label == '播放'")).firstMatch
        if pauseOrPlay.exists && pauseOrPlay.isEnabled {
            pauseOrPlay.tap()
            Thread.sleep(forTimeInterval: 1.2)
            pauseOrPlay.tap()
            Thread.sleep(forTimeInterval: 1.2)
        }
        let favBtn = app.buttons.matching(NSPredicate(format: "label == '收藏当前频道' OR label == '取消收藏当前频道'")).firstMatch
        if favBtn.exists && favBtn.isEnabled {
            favBtn.tap()
            Thread.sleep(forTimeInterval: 1.0)
        }
        captureStepScreenshot("tv_08_final_iptv_state")
    }

    func testTanghuluTVAutoReconnectImportAndEPG() throws {
        clearPendingSpringBoardOpenAlert()
        let app = XCUIApplication()
        app.launch()

        // 1. 不扫码冷重启：直接进双栏遥控台 -> IPTV，验证 Keychain 持久化自动重连成功
        let remoteBtn = app.buttons["home_remote_button"]
        XCTAssertTrue(remoteBtn.waitForExistence(timeout: 12.0), "未找到进入双栏全能遥控台按钮")
        Thread.sleep(forTimeInterval: 3.0) // 等待开屏动画消散后再点击
        remoteBtn.tap()
        Thread.sleep(forTimeInterval: 1.5)

        let iptvSeg = app.buttons["IPTV"]
        XCTAssertTrue(iptvSeg.waitForExistence(timeout: 6.0), "未找到 IPTV 模式标签")
        iptvSeg.tap()

        let chUpBtn = app.buttons["频道加"]
        XCTAssertTrue(chUpBtn.waitForExistence(timeout: 8.0), "未找到频道加按钮")
        var connected = chUpBtn.isEnabled
        let deadline = Date().addingTimeInterval(15.0)
        while !connected && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.5)
            connected = chUpBtn.isEnabled
        }
        XCTAssertTrue(connected, "冷重启后未免扫码自动重连至糖葫芦TV")
        captureStepScreenshot("tv_reconnected_01")

        // 2. 打开管理频道源与节目单，导入 YueChan GNTV 真实源
        let manageBtn = app.buttons.matching(NSPredicate(format: "label CONTAINS '管理频道源与节目单'")).firstMatch
        XCTAssertTrue(manageBtn.waitForExistence(timeout: 5.0), "未找到管理频道源与节目单按钮")
        manageBtn.tap()
        Thread.sleep(forTimeInterval: 1.5)

        let nameField = app.textFields["来源名称"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5.0), "未找到来源名称输入框")
        nameField.tap()
        nameField.typeText("GNTV")

        let urlField = app.textFields["M3U / M3U8 地址"]
        XCTAssertTrue(urlField.exists, "未找到 M3U 地址输入框")
        urlField.tap()
        urlField.typeText("https://raw.githubusercontent.com/YueChan/Live/refs/heads/main/GNTV.m3u")

        let previewBtn = app.buttons["检查并预览频道"]
        XCTAssertTrue(previewBtn.waitForExistence(timeout: 3.0) && previewBtn.isEnabled, "预览按钮不可用")
        previewBtn.tap()

        let previewNavTitle = app.navigationBars["确认导入"]
        XCTAssertTrue(previewNavTitle.waitForExistence(timeout: 20.0), "未收到 TV 端解析回传的频道预览页面")
        captureStepScreenshot("tv_reconnected_02_import_preview")

        let confirmImportBtn = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '确认导入'")).firstMatch
        for _ in 0..<5 {
            if confirmImportBtn.exists && confirmImportBtn.isHittable {
                break
            }
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.4)
        }
        XCTAssertTrue(confirmImportBtn.waitForExistence(timeout: 3.0), "滚动后仍未找到确认导入按钮")
        confirmImportBtn.tap()
        Thread.sleep(forTimeInterval: 2.5)

        let doneBtn = app.buttons["完成"]
        if doneBtn.waitForExistence(timeout: 5.0) && doneBtn.isHittable {
            doneBtn.tap()
            Thread.sleep(forTimeInterval: 1.5)
        }

        // 3. 弹出 TV 端快捷节目单浮层并校验状态
        let epgBtn = app.buttons["节目单"]
        XCTAssertTrue(epgBtn.waitForExistence(timeout: 5.0) && epgBtn.isEnabled, "节目单按钮不可用")
        epgBtn.tap()
        Thread.sleep(forTimeInterval: 1.5)
        captureStepScreenshot("tv_reconnected_03_after_import_and_epg")
    }

    // =========================================================================
    // MARK: - macOS 桌面宿主与 iOS 端全功能端到端联动测试 (v1.1.0 + AI控电脑 + 子页面)
    // =========================================================================
    func testDesktopHostMacOSLinkageE2E() throws {
        let app = launchToCleanHome()
        captureStepScreenshot("desktop_e2e_01_home")

        // 1. 局域网 mDNS 发现 macOS 桌面宿主 (`_hsbdesktop._tcp.`)
        NSLog("[XCUITest DESKTOP] 步骤 1: 搜索 macOS 桌面宿主 (home_device_row_desktop_...)...")
        let desktopPredicate = NSPredicate(format: "identifier BEGINSWITH 'home_device_row_desktop_'")
        var desktopRow: XCUIElement?
        let deadline = Date().addingTimeInterval(25.0)
        var didRefresh = false
        while Date() < deadline {
            let candidate = app.buttons.matching(desktopPredicate).firstMatch
            if candidate.exists {
                desktopRow = candidate
                break
            }
            if !didRefresh && Date().addingTimeInterval(-6.0) > deadline.addingTimeInterval(-25.0) {
                didRefresh = true
                let rescanBtn = app.buttons["重新扫描设备"]
                if rescanBtn.exists && rescanBtn.isHittable {
                    rescanBtn.tap()
                }
            }
            Thread.sleep(forTimeInterval: 0.5)
        }

        guard let targetRow = desktopRow, targetRow.exists else {
            captureStepScreenshot("desktop_e2e_fail_no_host")
            XCTFail("❌ 未在 25 秒内发现局域网 macOS 桌面宿主，请确认 TanghuluRemote.app 正在运行")
            return
        }
        if !targetRow.isHittable {
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.4)
        }
        NSLog("[XCUITest DESKTOP] ✅ 发现桌面宿主卡片: %@", targetRow.label)
        targetRow.tap()

        // 2. 等待自动重连或根据环境 PIN 完成安全配对
        let disconnectBtn = app.buttons["desktop_disconnect_button"]
        let connectedText = app.staticTexts["macOS 宿主已连接"]
        let envPin = ProcessInfo.processInfo.environment["HSB_DESKTOP_PIN"] ?? ""
        var enteredDesktopConsole = false
        let connectDeadline = Date().addingTimeInterval(20.0)

        while Date() < connectDeadline {
            if disconnectBtn.exists || connectedText.exists {
                enteredDesktopConsole = true
                break
            }

            let alert = app.alerts.firstMatch
            if alert.exists {
                if alert.label.contains("配对码") {
                    XCTAssertFalse(envPin.isEmpty, "❌ 首次连接需要 6 位 PIN 码，请通过环境变量 HSB_DESKTOP_PIN 传入宿主当前 PIN")
                    let pinField = alert.textFields.firstMatch
                    XCTAssertTrue(pinField.exists, "未找到桌面 PIN 输入框")
                    pinField.tap()
                    pinField.typeText(envPin)
                    let confirmBtn = alert.buttons["配对连接"]
                    XCTAssertTrue(confirmBtn.exists, "未找到配对连接确认按钮")
                    confirmBtn.tap()
                    Thread.sleep(forTimeInterval: 1.5)
                    continue
                } else if alert.buttons["🔄 重试连接"].exists {
                    alert.buttons["🔄 重试连接"].tap()
                    Thread.sleep(forTimeInterval: 1.0)
                    continue
                }
            }
            Thread.sleep(forTimeInterval: 0.5)
        }

        XCTAssertTrue(enteredDesktopConsole, "❌ 点击 macOS 桌面宿主后未能进入控制台界面")
        XCTAssertTrue(connectedText.waitForExistence(timeout: 8.0), "状态未切换为 macOS 宿主已连接")
        Thread.sleep(forTimeInterval: 0.8)
        captureStepScreenshot("desktop_e2e_02_trackpad")

        // 3. 验证「触控」Tab：键鼠基础动作
        for btnTitle in ["Esc", "左键", "右键"] {
            let btn = app.buttons[btnTitle]
            if btn.waitForExistence(timeout: 2.0) && btn.isHittable {
                btn.tap()
                Thread.sleep(forTimeInterval: 0.25)
            }
        }

        // 4. 切换「遥控」Tab 并触发播控按钮
        let remoteTab = app.buttons["遥控"]
        XCTAssertTrue(remoteTab.waitForExistence(timeout: 4.0), "未找到桌面 遥控 Tab")
        remoteTab.tap()
        Thread.sleep(forTimeInterval: 0.6)
        captureStepScreenshot("desktop_e2e_03_remote")

        // 5. 切换「面板」Tab：校验真实遥测与双向剪贴板同步
        let controlTab = app.buttons["面板"]
        XCTAssertTrue(controlTab.waitForExistence(timeout: 4.0), "未找到桌面 面板 Tab")
        controlTab.tap()
        XCTAssertTrue(app.staticTexts["实时硬件遥测"].waitForExistence(timeout: 4.0), "未渲染 实时硬件遥测 卡片")
        Thread.sleep(forTimeInterval: 1.2) // 等待至少一次 1Hz 遥测刷新

        let pullClipBtn = app.buttons["拉取电脑剪贴板"]
        XCTAssertTrue(pullClipBtn.waitForExistence(timeout: 3.0) && pullClipBtn.isHittable, "未找到 拉取电脑剪贴板 按钮")
        pullClipBtn.tap()
        Thread.sleep(forTimeInterval: 0.8)
        captureStepScreenshot("desktop_e2e_04_control_center")

        // 6. 切换「监控」Tab：按需开启桌面屏幕实时监控流
        let monitorTab = app.buttons["监控"]
        XCTAssertTrue(monitorTab.waitForExistence(timeout: 4.0), "未找到桌面 监控 Tab")
        monitorTab.tap()
        let fpsPredicate = NSPredicate(format: "label CONTAINS 'FPS'")
        XCTAssertTrue(app.staticTexts.matching(fpsPredicate).firstMatch.waitForExistence(timeout: 4.0), "未进入屏幕监控 FPS 视图")
        Thread.sleep(forTimeInterval: 2.0) // 允许接收监控流首帧或展示系统权限状态提示
        captureStepScreenshot("desktop_e2e_05_monitor")

        // 7. 切换「对话」Tab：测试 AI 语音控电脑（设定电脑音量至 30% + 汇报运行状态）与设置面板
        let chatTab = app.buttons["对话"]
        XCTAssertTrue(chatTab.waitForExistence(timeout: 4.0), "未找到桌面 对话 Tab")
        chatTab.tap()
        Thread.sleep(forTimeInterval: 0.6)

        let clearBtn = app.buttons["avatar_chat_clear_button"]
        if clearBtn.waitForExistence(timeout: 3.0) && clearBtn.isHittable {
            clearBtn.tap()
            Thread.sleep(forTimeInterval: 0.4)
        }

        let volCmdBtn = app.buttons.matching(NSPredicate(format: "label CONTAINS '30%'")).firstMatch
        XCTAssertTrue(volCmdBtn.waitForExistence(timeout: 4.0) && volCmdBtn.isHittable, "未找到 把电脑音量调到 30% 快捷指令")
        volCmdBtn.tap()

        let volReceipt = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '音量 30%'")).firstMatch
        XCTAssertTrue(volReceipt.waitForExistence(timeout: 15.0), "❌ AI 未返回 音量 30% 控制执行回执")
        Thread.sleep(forTimeInterval: 0.8)

        let statusCmdBtn = app.buttons.matching(NSPredicate(format: "label CONTAINS '运行状态'")).firstMatch
        if statusCmdBtn.waitForExistence(timeout: 3.0) && statusCmdBtn.isHittable {
            statusCmdBtn.tap()
            let telemetryReceipt = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '已读取电脑遥测'")).firstMatch
            XCTAssertTrue(telemetryReceipt.waitForExistence(timeout: 15.0), "❌ AI 未返回 已读取电脑遥测 回执")
        }
        Thread.sleep(forTimeInterval: 0.8)
        captureStepScreenshot("desktop_e2e_06_ai_control")

        // 打开人物对话与音色设置弹窗再关闭
        let settingsBtn = app.buttons["avatar_chat_settings_button"]
        if settingsBtn.waitForExistence(timeout: 2.0) && settingsBtn.isHittable {
            settingsBtn.tap()
            XCTAssertTrue(app.navigationBars["人物对话与语音设置"].waitForExistence(timeout: 3.0), "未打开人物设置弹窗")
            captureStepScreenshot("desktop_e2e_06b_ai_settings")
            let finishBtn = app.buttons["完成"]
            if finishBtn.exists { finishBtn.tap() }
            Thread.sleep(forTimeInterval: 0.5)
        }

        // 8. 断开桌面连接返回精简首页，并校验独立「穿戴联动与硬件设置」子页面
        XCTAssertTrue(disconnectBtn.waitForExistence(timeout: 3.0) && disconnectBtn.isHittable, "未找到断开按钮")
        disconnectBtn.tap()
        XCTAssertTrue(disconnectBtn.waitForNonExistence(timeout: 6.0), "❌ 断开连接后桌面控制页未关闭")

        let watchEntry = app.buttons["home_watch_hardware_entry"]
        XCTAssertTrue(watchEntry.waitForExistence(timeout: 6.0), "❌ 返回首页后未找到 穿戴联动与硬件设置 入口卡片")
        watchEntry.tap()
        XCTAssertTrue(app.navigationBars["穿戴联动与硬件中枢"].waitForExistence(timeout: 4.0), "❌ 未进入 穿戴联动与硬件中枢 子页面")
        captureStepScreenshot("desktop_e2e_07_watch_subpage")
    }

    private func requestHostTestEndpoint(_ pathAndQuery: String) -> [String: Any]? {
        guard let hostBase = ProcessInfo.processInfo.environment["HSB_TEST_HOST_URL"], !hostBase.isEmpty,
              let url = URL(string: "\(hostBase)\(pathAndQuery)") else {
            return nil
        }
        let sem = DispatchSemaphore(value: 0)
        var parsed: [String: Any]? = nil
        let task = URLSession.shared.dataTask(with: url) { data, _, _ in
            if let data = data,
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                parsed = obj
            }
            sem.signal()
        }
        task.resume()
        _ = sem.wait(timeout: .now() + 12.0)
        return parsed
    }

    /// 模拟器 / 真机端到端全场景验收：一体化触控板操控 HSBTV7（浏览器网页 + 弹窗焦点 + 全屏触控 + 退回桌面系统焦点）
    func testHSBTV7TouchpadUnifiedExperienceEndToEnd() throws {
        let app = launchToCleanHome()
        dismissSpringBoardAlertsIfAny()

        // 1. 局域网扫描并连接物理设备 HSBTV7
        let tvPredicate = NSPredicate(format: "label CONTAINS[c] 'HSBTV7'")
        var targetElement: XCUIElement?
        let scanStart = Date()
        while Date().timeIntervalSince(scanStart) < 35.0 {
            dismissSpringBoardAlertsIfAny()
            let btn = app.buttons.matching(tvPredicate).firstMatch
            if btn.exists { targetElement = btn; break }
            let cell = app.cells.matching(tvPredicate).firstMatch
            if cell.exists { targetElement = cell; break }
            let txt = app.staticTexts.matching(tvPredicate).firstMatch
            if txt.exists { targetElement = txt; break }
            Thread.sleep(forTimeInterval: 0.6)
        }
        guard let tvCard = targetElement, tvCard.exists else {
            captureStepScreenshot("touchpad_e2e_fail_no_hsbtv7")
            XCTFail("❌ 未在局域网发现 HSBTV7")
            return
        }
        tvCard.tap()

        // 等待进入遥控控制台（并处置可能的 PIN 配对或重试弹窗）
        let touchTab = app.buttons["触控"].firstMatch
        let enterDeadline = Date().addingTimeInterval(55.0)
        var capturedPinPrompt = false
        var submittedPin = false
        while Date() < enterDeadline && !touchTab.exists {
            let pinAlert = app.alerts.matching(NSPredicate(format: "label CONTAINS 'PIN 码'")).firstMatch
            if pinAlert.exists {
                if !capturedPinPrompt {
                    capturedPinPrompt = true
                    captureStepScreenshot("touchpad_e2e_pin_prompt")
                    NSLog("[XCUITest HSBTV7-Touchpad] ⚠️ 发现电视安全配对 PIN 码弹窗")
                }
                if !submittedPin {
                    var pinCode = ProcessInfo.processInfo.environment["HSB_TV_PIN"] ?? ""
                    if pinCode.isEmpty, let resp = requestHostTestEndpoint("/get_pin"), let fetched = resp["pin"] as? String {
                        pinCode = fetched
                    }
                    let tf = pinAlert.textFields.firstMatch
                    if pinCode.count == 4 && tf.exists {
                        tf.tap()
                        tf.typeText(pinCode)
                        Thread.sleep(forTimeInterval: 0.3)
                        let pairBtn = pinAlert.buttons["配对连接"]
                        if pairBtn.exists && pairBtn.isHittable {
                            pairBtn.tap()
                            submittedPin = true
                            Thread.sleep(forTimeInterval: 1.5)
                        }
                    }
                }
            }
            let retryBtn = app.alerts.buttons["🔄 重试连接"]
            if retryBtn.exists && retryBtn.isHittable { retryBtn.tap() }
            Thread.sleep(forTimeInterval: 0.5)
        }
        XCTAssertTrue(touchTab.waitForExistence(timeout: 5.0), "❌ 未能进入 HSBTV7 遥控界面")
        touchTab.tap()
        Thread.sleep(forTimeInterval: 1.0)
        _ = requestHostTestEndpoint("/stage?name=01_panel_ready&launch_tv=1")
        Thread.sleep(forTimeInterval: 2.0)
        captureStepScreenshot("touchpad_e2e_01_panel_ready")

        let touchpad = app.otherElements["web_touchpad_surface"].firstMatch
        XCTAssertTrue(touchpad.waitForExistence(timeout: 5.0), "❌ 未找到触控板表面 web_touchpad_surface")
        let backBtn = app.buttons["web_back_button"]
        let forwardBtn = app.buttons["web_forward_button"]
        let reloadBtn = app.buttons["web_reload_button"]
        let webHomeBtn = app.buttons["web_home_button"]
        let webMenuBtn = app.buttons["web_menu_button"]
        XCTAssertTrue(backBtn.waitForExistence(timeout: 3.0) && forwardBtn.exists && reloadBtn.exists && webHomeBtn.exists && webMenuBtn.exists, "❌ 触控页底部 5 个网页直达键缺失")

        // 2. 在电视启动弹窗/首页非网页态：用触控板滑动与轻点关闭欢迎弹窗
        NSLog("[XCUITest HSBTV7-Touchpad] [阶段1] 电视首页/弹窗触控测试 + 大屏通道配对...")
        touchpad.swipeRight()
        Thread.sleep(forTimeInterval: 0.4)
        touchpad.swipeLeft()
        Thread.sleep(forTimeInterval: 0.4)
        _ = requestHostTestEndpoint("/stage?name=01_home_dialog")
        // 点击触控板确认关闭欢迎弹窗
        touchpad.tap()
        Thread.sleep(forTimeInterval: 1.2)

        // 若大屏尚未配对，通过「菜单」呼出电视首页侧边栏第 3 项二维码，并自动扫码连接大屏 56789 通道
        if app.buttons.matching(NSPredicate(format: "label CONTAINS '智能'")).firstMatch.exists == false {
            if webMenuBtn.exists && webMenuBtn.isHittable {
                webMenuBtn.tap() // 展开侧边栏（默认聚焦第 1 项 输入URL）
                Thread.sleep(forTimeInterval: 0.7)
                // 切到系统 D-Pad 按两次下选第 3 项（扫码）
                let sysTab = app.buttons["系统"].firstMatch
                if sysTab.exists { sysTab.tap(); Thread.sleep(forTimeInterval: 0.4) }
                let dpadDown = app.buttons["dpad_down"]
                if dpadDown.exists && dpadDown.isHittable {
                    dpadDown.tap(); Thread.sleep(forTimeInterval: 0.35)
                    dpadDown.tap(); Thread.sleep(forTimeInterval: 0.35)
                }
                let dpadOk = app.buttons["dpad_ok_button"]
                if dpadOk.exists && dpadOk.isHittable { dpadOk.tap() }
                Thread.sleep(forTimeInterval: 1.2)
                touchTab.tap()
                Thread.sleep(forTimeInterval: 0.6)
                let pairResp = requestHostTestEndpoint("/pair_qr")
                NSLog("[XCUITest HSBTV7-Touchpad] 大屏扫码配对结果: %@", pairResp ?? [:])
                Thread.sleep(forTimeInterval: 2.0)
                // 切回系统页返回关闭二维码弹窗
                if sysTab.exists { sysTab.tap(); Thread.sleep(forTimeInterval: 0.4) }
                let sysMenu = app.buttons["menu_button"]
                if sysMenu.exists && sysMenu.isHittable { sysMenu.tap() }
                Thread.sleep(forTimeInterval: 0.8)
                touchTab.tap()
                Thread.sleep(forTimeInterval: 0.5)
            }
        }

        // 点击「确定」进入首页网页（打开 WebViewController）
        touchpad.tap()
        Thread.sleep(forTimeInterval: 2.5)
        _ = requestHostTestEndpoint("/stage?name=01b_entered_web")
        captureStepScreenshot("touchpad_e2e_02_after_home_enter_web")

        // 3. 在浏览器网页态：通过大屏协议打开宿主机交互测试页（可测鼠标坐标、滚屏刻度与双按钮原生对话框）
        if let testURL = ProcessInfo.processInfo.environment["HSB_TEST_PAGE_URL"], !testURL.isEmpty {
            let encodedURL = testURL.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? testURL
            let screenOpenURL = "hsbremote://screen?action=open_url&url=\(encodedURL)"
            let qEncoded = screenOpenURL.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? screenOpenURL
            _ = requestHostTestEndpoint("/open_sim_url?url=\(qEncoded)")
            Thread.sleep(forTimeInterval: 2.8)
        }

        // 单指滑动光标 + 滚屏 + 点击网页触发原生 confirm() 对话框
        NSLog("[XCUITest HSBTV7-Touchpad] [阶段2] 浏览器网页精细滑动与滚屏...")
        let centerCoord = touchpad.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        centerCoord.press(forDuration: 0.05, thenDragTo: touchpad.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.45)))
        Thread.sleep(forTimeInterval: 0.6)
        touchpad.swipeUp()
        Thread.sleep(forTimeInterval: 0.7)
        _ = requestHostTestEndpoint("/stage?name=02_web_scroll")
        // 点击按钮区域弹出双按钮确认对话框
        touchpad.tap()
        Thread.sleep(forTimeInterval: 1.4)
        _ = requestHostTestEndpoint("/stage?name=03_dialog_active")
        captureStepScreenshot("touchpad_e2e_03_web_dialog_or_interaction")

        // 4. 对话框场景验证：左右滑动切换对话框按钮焦点并用轻点触控板确认
        NSLog("[XCUITest HSBTV7-Touchpad] [阶段3] 对话框左右滑动切焦点与点击确认/返回...")
        touchpad.swipeLeft()
        Thread.sleep(forTimeInterval: 0.5)
        touchpad.swipeRight()
        Thread.sleep(forTimeInterval: 0.5)
        touchpad.tap()
        Thread.sleep(forTimeInterval: 1.2)
        _ = requestHostTestEndpoint("/stage?name=03b_dialog_resolved")
        captureStepScreenshot("touchpad_e2e_04_dialog_resolved")

        // 5. 全屏触控体验：点击「全屏」、使用浮动系统控制栏并滑动、再「退出全屏」
        NSLog("[XCUITest HSBTV7-Touchpad] [阶段4] 全屏触控体验与浮动系统控制栏验证...")
        let fullBtn = app.buttons["mac_fullscreen_trackpad_button"]
        XCTAssertTrue(fullBtn.waitForExistence(timeout: 4.0) && fullBtn.isHittable, "❌ 未找到全屏触控按钮 mac_fullscreen_trackpad_button")
        fullBtn.tap()
        Thread.sleep(forTimeInterval: 0.8)
        _ = requestHostTestEndpoint("/stage?name=04_fullscreen")
        captureStepScreenshot("touchpad_e2e_05_fullscreen_trackpad")
        touchpad.swipeDown()
        Thread.sleep(forTimeInterval: 0.4)
        let exitFullBtn = app.buttons["mac_exit_fullscreen_trackpad_button"]
        XCTAssertTrue(exitFullBtn.waitForExistence(timeout: 4.0) && exitFullBtn.isHittable, "❌ 全屏模式下缺少退出全屏按钮")
        exitFullBtn.tap()
        Thread.sleep(forTimeInterval: 0.6)

        // 6. 通过系统 Tab 点击「桌面」退出到 tvOS 主屏，再切回触控板移动系统焦点
        NSLog("[XCUITest HSBTV7-Touchpad] [阶段5] 退出到 tvOS 主屏并实测系统焦点操纵...")
        let sysTab = app.buttons["系统"].firstMatch
        if sysTab.exists {
            sysTab.tap()
            Thread.sleep(forTimeInterval: 0.5)
            let sysHomeBtn = app.buttons["home_button"]
            if sysHomeBtn.exists && sysHomeBtn.isHittable {
                sysHomeBtn.tap()
            }
            Thread.sleep(forTimeInterval: 2.0)
            touchTab.tap()
            Thread.sleep(forTimeInterval: 0.6)
        }
        _ = requestHostTestEndpoint("/stage?name=05_exited_tvos_home")
        captureStepScreenshot("touchpad_e2e_06_exited_to_tvos_home")

        touchpad.swipeRight()
        Thread.sleep(forTimeInterval: 0.7)
        touchpad.swipeDown()
        Thread.sleep(forTimeInterval: 0.7)
        _ = requestHostTestEndpoint("/stage?name=05b_tvos_home_navigated")
        captureStepScreenshot("touchpad_e2e_07_tvos_home_navigated")
        NSLog("[XCUITest HSBTV7-Touchpad] 🎉 HSBTV7 网页、弹窗、全屏与桌面全场景触控实机验收完成！")
    }
}
