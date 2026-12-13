//
//  DesktopAIActionExecutor.swift
//  HSBWatchCompanion
//
//  AI 人物控制工具 Schema 与真实执行引擎：
//  - 支持标准 OpenAI Function Calling (`tools`)，让大模型在对话中真实操控电脑与电视大屏；
//  - 所有操作严格遵循设备连接状态、桌面安全开关与「允许语音控电脑」权限；
//  - 关机/重启/睡眠高危动作严禁 AI 直接静默执行，仅返回安全提醒引导用户前往控制面板确认。
//

import Foundation
import UIKit

@MainActor
public enum DesktopAIActionExecutor {

    // MARK: - OpenAI Tools JSON Schema

    public static func openAIToolsPayload(desktopConnected: Bool, tvConnected: Bool) -> [[String: Any]] {
        var tools: [[String: Any]] = []

        if desktopConnected {
            tools.append(contentsOf: [
                makeTool(
                    name: "get_desktop_status",
                    description: "读取当前已连接电脑的真实实时运行状态：主机名、操作系统、CPU占用、内存已用/总容量、磁盘空闲、当前主音量、亮度、电池、当前前台应用以及常用可启动软件列表。",
                    properties: [:],
                    required: []
                ),
                makeTool(
                    name: "control_desktop_remote",
                    description: "执行电脑多媒体、音量微调、PPT 演示翻页、浏览器导航或窗口快捷键宏动作。",
                    properties: [
                        "action": [
                            "type": "string",
                            "description": "具体动作名称",
                            "enum": [
                                "play_pause", "next", "prev",
                                "vol_up", "vol_down", "mute",
                                "slide_prev", "slide_next", "slide_start", "slide_black",
                                "browser_back", "browser_forward", "browser_refresh", "close_tab",
                                "switch_window", "show_desktop", "fullscreen", "screenshot",
                                "copy", "paste", "undo"
                            ]
                        ]
                    ],
                    required: ["action"]
                ),
                makeTool(
                    name: "set_desktop_volume",
                    description: "精准设置电脑的系统主音量百分比或开启/关闭静音。",
                    properties: [
                        "percent": [
                            "type": "integer",
                            "description": "目标音量百分比，范围 0 到 100（可选）"
                        ],
                        "muted": [
                            "type": "boolean",
                            "description": "是否静音：true 静音，false 取消静音（可选）"
                        ]
                    ],
                    required: []
                ),
                makeTool(
                    name: "set_desktop_brightness",
                    description: "调节电脑屏幕亮度百分比。",
                    properties: [
                        "percent": [
                            "type": "integer",
                            "description": "目标屏幕亮度百分比，范围 5 到 100"
                        ]
                    ],
                    required: ["percent"]
                ),
                makeTool(
                    name: "launch_desktop_app",
                    description: "在已连接的电脑上打开或切至前台运行指定应用程序（支持常见中英文名称或 Bundle ID，如 Safari、Google Chrome、微信、访达、终端、Xcode、Music 等）。",
                    properties: [
                        "app_name_or_id": [
                            "type": "string",
                            "description": "应用程序名称或标识符，例如 Safari、Chrome、WeChat、Finder、Terminal、Music"
                        ]
                    ],
                    required: ["app_name_or_id"]
                ),
                makeTool(
                    name: "type_text_on_desktop",
                    description: "把指定文本直接键入电脑当前光标焦点的输入框中（支持中文），可选在输入后按下回车或发送指定按键。",
                    properties: [
                        "text": [
                            "type": "string",
                            "description": "要输入到电脑的文本内容"
                        ],
                        "press_enter": [
                            "type": "boolean",
                            "description": "是否在输入完毕后按回车键，默认 false"
                        ]
                    ],
                    required: ["text"]
                ),
                makeTool(
                    name: "sync_desktop_clipboard",
                    description: "在手机与电脑之间双向同步剪贴板。",
                    properties: [
                        "direction": [
                            "type": "string",
                            "enum": ["to_desktop", "from_desktop"],
                            "description": "to_desktop 把手机剪贴板发往电脑；from_desktop 读取电脑剪贴板内容"
                        ]
                    ],
                    required: ["direction"]
                ),
                makeTool(
                    name: "control_desktop_screen",
                    description: "安全屏幕控制：仅支持锁定屏幕 (lock) 或关闭显示器省电息屏 (display_sleep)。禁止通过语音静默关机或重启。",
                    properties: [
                        "action": [
                            "type": "string",
                            "enum": ["lock", "display_sleep"],
                            "description": "lock 锁定电脑屏幕；display_sleep 仅熄灭显示器"
                        ]
                    ],
                    required: ["action"]
                )
            ])
        }

        if tvConnected {
            tools.append(
                makeTool(
                    name: "control_tv_remote",
                    description: "遥控当前连接的 Apple TV、Android TV 或糖葫芦大屏电视。",
                    properties: [
                        "action": [
                            "type": "string",
                            "enum": [
                                "up", "down", "left", "right",
                                "select", "home", "back",
                                "play_pause", "vol_up", "vol_down", "mute"
                            ],
                            "description": "电视遥控按键名称"
                        ]
                    ],
                    required: ["action"]
                )
            )
        }

        return tools
    }

    private static func makeTool(
        name: String,
        description: String,
        properties: [String: Any],
        required: [String]
    ) -> [String: Any] {
        return [
            "type": "function",
            "function": [
                "name": name,
                "description": description,
                "parameters": [
                    "type": "object",
                    "properties": properties,
                    "required": required
                ]
            ]
        ]
    }

    // MARK: - Tool Execution

    public static func executeToolCall(
        name: String,
        argumentsJSON: String
    ) -> (toolResult: String, badge: AvatarExecutedAction) {
        let args = parseArgs(argumentsJSON)
        let coordinator = DualModeRemoteCoordinator.shared
        let desk = coordinator.desktopClient
        let prefs = AvatarChatPreferences.shared

        // 电视控制不受“允许语音控电脑”开关影响，单独检查电视连接状态
        if name == "control_tv_remote" {
            let act = (args["action"] as? String ?? "").lowercased()
            return executeTvRemote(action: act, coordinator: coordinator)
        }

        // 只读状态查询允许直接读取真实遥测数据
        if name == "get_desktop_status" {
            guard desk.isConnected else {
                let badge = AvatarExecutedAction(icon: "desktopcomputer.trianglebadge.exclamationmark", title: "电脑未连接", detail: "请先在首页连接桌面宿主", succeeded: false)
                return ("{\"ok\":false,\"error\":\"当前尚未连接到任何电脑桌面宿主\"}", badge)
            }
            return buildDesktopStatusResult(desk: desk)
        }

        guard prefs.allowVoiceControlDesktop else {
            let badge = AvatarExecutedAction(icon: "hand.raised.fill", title: "语音控电脑已关闭", detail: "可在右上角设置开启控制权限", succeeded: false)
            return ("{\"ok\":false,\"error\":\"用户已在人物对话设置中关闭“允许 AI 语音控电脑”开关，请友善提示用户如需要可在右上角设置中开启。\"}", badge)
        }

        guard desk.isConnected else {
            let badge = AvatarExecutedAction(icon: "desktopcomputer.trianglebadge.exclamationmark", title: "电脑未连接", detail: "未连接桌面宿主，无法执行 \(name)", succeeded: false)
            return ("{\"ok\":false,\"error\":\"当前没有已连接的 macOS 或 Windows 桌面宿主，无法执行此电脑操作。\"}", badge)
        }

        if desk.permissions.privacyPaused {
            let badge = AvatarExecutedAction(icon: "pause.circle.fill", title: "电脑处于隐私暂停态", detail: "请在电脑端恢复远程控制", succeeded: false)
            return ("{\"ok\":false,\"error\":\"电脑桌面端当前开启了隐私暂停模式，所有遥控动作已挂起。\"}", badge)
        }

        switch name {
        case "control_desktop_remote":
            let act = (args["action"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !act.isEmpty else {
                return ("{\"ok\":false,\"error\":\"缺少 action 参数\"}", AvatarExecutedAction(icon: "exclamationmark.triangle", title: "指令参数缺失", detail: "未指定具体动作", succeeded: false))
            }
            desk.sendRemoteAction(act)
            let label = humanReadableRemoteAction(act)
            let badge = AvatarExecutedAction(icon: iconForRemoteAction(act), title: label, detail: "已下发到 \(desk.currentDeviceName ?? "电脑")", succeeded: true)
            return ("{\"ok\":true,\"executed\":\"\(act)\",\"label\":\"\(label)\"}", badge)

        case "set_desktop_volume":
            var details: [String] = []
            if let muted = args["muted"] as? Bool {
                desk.setMute(muted)
                details.append(muted ? "已静音" : "已取消静音")
            }
            if let rawPercent = args["percent"] as? Int ?? (args["percent"] as? Double).map({ Int($0.rounded()) }) {
                let clamped = min(max(rawPercent, 0), 100)
                desk.setVolume(Double(clamped) / 100.0)
                details.append("音量 \(clamped)%")
            }
            if details.isEmpty {
                return ("{\"ok\":false,\"error\":\"未提供 percent 或 muted 参数\"}", AvatarExecutedAction(icon: "speaker.slash", title: "音量参数无效", detail: "请提供音量百分比或静音状态", succeeded: false))
            }
            let summary = details.joined(separator: " · ")
            let badge = AvatarExecutedAction(icon: "speaker.wave.2.fill", title: summary, detail: desk.currentDeviceName ?? "电脑系统音量", succeeded: true)
            return ("{\"ok\":true,\"volumePercent\":\(Int((desk.telemetry.volume * 100).rounded())),\"muted\":\(desk.telemetry.muted)}", badge)

        case "set_desktop_brightness":
            let rawPercent = args["percent"] as? Int ?? (args["percent"] as? Double).map({ Int($0.rounded()) }) ?? 70
            let clamped = min(max(rawPercent, 5), 100)
            desk.setBrightness(Double(clamped) / 100.0)
            let badge = AvatarExecutedAction(icon: "sun.max.fill", title: "亮度设为 \(clamped)%", detail: desk.currentDeviceName ?? "电脑屏幕亮度", succeeded: true)
            return ("{\"ok\":true,\"brightnessPercent\":\(clamped)}", badge)

        case "launch_desktop_app":
            let rawApp = (args["app_name_or_id"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !rawApp.isEmpty else {
                return ("{\"ok\":false,\"error\":\"未提供要打开的应用名称\"}", AvatarExecutedAction(icon: "app.dashed", title: "缺少应用名", detail: "请说明需要打开的应用名称", succeeded: false))
            }
            let resolved = resolveAppIdentifier(rawApp, quickApps: desk.telemetry.quickApps, osName: desk.currentOSName)
            desk.launchApp(identifier: resolved.identifier)
            let badge = AvatarExecutedAction(icon: "app.badge.checkmark", title: "打开 \(resolved.displayName)", detail: resolved.identifier, succeeded: true)
            return ("{\"ok\":true,\"launchedName\":\"\(resolved.displayName)\",\"identifier\":\"\(resolved.identifier)\"}", badge)

        case "type_text_on_desktop":
            let text = args["text"] as? String ?? ""
            let pressEnter = args["press_enter"] as? Bool ?? false
            guard !text.isEmpty else {
                return ("{\"ok\":false,\"error\":\"输入文本为空\"}", AvatarExecutedAction(icon: "keyboard", title: "文本为空", detail: "没有需要输入的文字", succeeded: false))
            }
            desk.sendText(text)
            if pressEnter {
                desk.sendKey("enter")
            }
            let preview = text.count > 16 ? String(text.prefix(16)) + "…" : text
            let badge = AvatarExecutedAction(icon: "keyboard.fill", title: pressEnter ? "输入并回车" : "已输入文本", detail: preview, succeeded: true)
            return ("{\"ok\":true,\"typedLength\":\(text.count),\"pressEnter\":\(pressEnter)}", badge)

        case "sync_desktop_clipboard":
            let dir = (args["direction"] as? String ?? "to_desktop").lowercased()
            if dir == "from_desktop" {
                desk.requestClipboardFromHost()
                let cached = desk.latestClipboardText
                let badge = AvatarExecutedAction(icon: "doc.on.clipboard", title: "已请求读取电脑剪贴板", detail: cached.isEmpty ? "结果将实时同步到手机" : String(cached.prefix(24)), succeeded: true)
                return ("{\"ok\":true,\"requested\":true,\"recentCachedClipboard\":\(jsonQuoted(cached))}", badge)
            } else {
                let pasteText = UIPasteboard.general.string ?? ""
                guard !pasteText.isEmpty else {
                    let badge = AvatarExecutedAction(icon: "doc.on.clipboard", title: "手机剪贴板为空", detail: "未检测到可发送文本", succeeded: false)
                    return ("{\"ok\":false,\"error\":\"当前手机剪贴板没有文本内容\"}", badge)
                }
                desk.sendClipboardToHost(pasteText)
                let badge = AvatarExecutedAction(icon: "arrow.up.doc.fill", title: "已发送剪贴板到电脑", detail: "\(pasteText.count) 个字符", succeeded: true)
                return ("{\"ok\":true,\"sentCharacters\":\(pasteText.count)}", badge)
            }

        case "control_desktop_screen":
            let act = (args["action"] as? String ?? "").lowercased()
            guard act == "lock" || act == "display_sleep" else {
                let badge = AvatarExecutedAction(icon: "shield.lefthalf.filled", title: "高危电源已拦截", detail: "请到控制面板页手动二次确认", succeeded: false)
                return ("{\"ok\":false,\"error\":\"为保证设备安全，关机/重启/睡眠不能通过语音静默触发，请提示用户前往「面板」Tab 点击按钮并二次确认。\"}", badge)
            }
            desk.sendPowerAction(act)
            let label = act == "lock" ? "锁定电脑屏幕" : "熄灭电脑显示器"
            let badge = AvatarExecutedAction(icon: act == "lock" ? "lock.fill" : "moon.zzz.fill", title: label, detail: desk.currentDeviceName ?? "电脑屏幕", succeeded: true)
            return ("{\"ok\":true,\"powerAction\":\"\(act)\",\"label\":\"\(label)\"}", badge)

        default:
            let badge = AvatarExecutedAction(icon: "questionmark.circle", title: "未知工具 \(name)", detail: "暂不支持此控制操作", succeeded: false)
            return ("{\"ok\":false,\"error\":\"未知工具名: \(name)\"}", badge)
        }
    }

    // MARK: - 端侧无在线 API 时的直觉控制兜底（仅当使用本地基础引擎或网关不支持 tools 时）

    public static func tryOfflineControlShortcut(for rawInput: String) -> (reply: String, badges: [AvatarExecutedAction])? {
        let text = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = text.lowercased()
        let desk = DualModeRemoteCoordinator.shared.desktopClient
        let prefs = AvatarChatPreferences.shared

        guard desk.isConnected else { return nil }

        // 状态询问
        if (lower.contains("电脑") || lower.contains("mac") || lower.contains("系统")) &&
            (lower.contains("状态") || lower.contains("cpu") || lower.contains("内存") || lower.contains("运行情况")) {
            let (jsonStr, badge) = buildDesktopStatusResult(desk: desk)
            let memPct = Int((desk.telemetry.memoryRatio * 100).rounded())
            let memUsedGB = desk.telemetry.memoryUsedBytes / 1_073_741_824.0
            let memTotalGB = desk.telemetry.memoryTotalBytes / 1_073_741_824.0
            let volPct = Int((desk.telemetry.volume * 100).rounded())
            let summary = "当前连接的电脑是「\(desk.currentDeviceName ?? "电脑")」，CPU 占用 \(Int(desk.telemetry.cpuUsage.rounded()))%，内存占用 \(memPct)%（\(String(format: "%.1f", memUsedGB))/\(String(format: "%.1f", memTotalGB)) GB），系统音量 \(desk.telemetry.muted ? "已静音" : "\(volPct)%")，当前前台窗口是「\(desk.telemetry.activeApp)」。"
            _ = jsonStr
            return (summary, [badge])
        }

        guard prefs.allowVoiceControlDesktop else { return nil }

        // 明确高危词拦截提示
        if lower.contains("关机") || lower.contains("重启电脑") || lower.contains("重新启动电脑") {
            let badge = AvatarExecutedAction(icon: "shield.lefthalf.filled", title: "高危操作安全提示", detail: "请切换到「面板」Tab 手动确认", succeeded: false)
            return ("为防止误操作丢失工作进度，关机和重启需要在「面板」页面手动点击并二次确认哦。", [badge])
        }

        // 精确百分比音量调节
        if lower.contains("音量") || lower.contains("声音") {
            if lower.contains("静音") && !lower.contains("取消") {
                let res = executeToolCall(name: "set_desktop_volume", argumentsJSON: "{\"muted\":true}")
                return ("好的，已帮你将电脑声音设为静音。", [res.badge])
            }
            if let pct = extractPercentage(from: text) {
                let res = executeToolCall(name: "set_desktop_volume", argumentsJSON: "{\"percent\":\(pct),\"muted\":false}")
                return ("好的，已经将电脑主音量调整到 \(pct)%。", [res.badge])
            }
            if lower.contains("调大") || lower.contains("大一点") || lower.contains("高一点") || lower.contains("加") {
                let res = executeToolCall(name: "control_desktop_remote", argumentsJSON: "{\"action\":\"vol_up\"}")
                return ("已帮你调高电脑音量。", [res.badge])
            }
            if lower.contains("调小") || lower.contains("小一点") || lower.contains("低一点") || lower.contains("减") {
                let res = executeToolCall(name: "control_desktop_remote", argumentsJSON: "{\"action\":\"vol_down\"}")
                return ("已帮你调低电脑音量。", [res.badge])
            }
        }

        if lower.contains("取消静音") {
            let res = executeToolCall(name: "set_desktop_volume", argumentsJSON: "{\"muted\":false}")
            return ("好的，已取消电脑静音。", [res.badge])
        }

        // 亮度
        if lower.contains("亮度"), let pct = extractPercentage(from: text) {
            let res = executeToolCall(name: "set_desktop_brightness", argumentsJSON: "{\"percent\":\(pct)}")
            return ("好的，已经把电脑屏幕亮度调节到 \(pct)%。", [res.badge])
        }

        // 媒体播控
        if lower == "暂停" || lower == "播放" || lower.contains("播放或暂停") || lower.contains("暂停音乐") || lower.contains("暂停播放") {
            let res = executeToolCall(name: "control_desktop_remote", argumentsJSON: "{\"action\":\"play_pause\"}")
            return ("已为你切换电脑媒体播放/暂停状态。", [res.badge])
        }
        if lower.contains("下一首") || lower.contains("下一曲") {
            let res = executeToolCall(name: "control_desktop_remote", argumentsJSON: "{\"action\":\"next\"}")
            return ("已切到下一首。", [res.badge])
        }
        if lower.contains("上一首") || lower.contains("上一曲") {
            let res = executeToolCall(name: "control_desktop_remote", argumentsJSON: "{\"action\":\"prev\"}")
            return ("已切回上一首。", [res.badge])
        }

        // 锁屏 / 息屏 / 截屏
        if lower.contains("锁屏") || lower.contains("锁定屏幕") || lower.contains("锁定电脑") {
            let res = executeToolCall(name: "control_desktop_screen", argumentsJSON: "{\"action\":\"lock\"}")
            return ("好的，已锁定电脑屏幕。", [res.badge])
        }
        if lower.contains("熄屏") || lower.contains("息屏") || lower.contains("关闭显示器") {
            let res = executeToolCall(name: "control_desktop_screen", argumentsJSON: "{\"action\":\"display_sleep\"}")
            return ("好的，已帮你熄灭电脑屏幕省电。", [res.badge])
        }
        if lower.contains("截图") || lower.contains("截屏") {
            let res = executeToolCall(name: "control_desktop_remote", argumentsJSON: "{\"action\":\"screenshot\"}")
            return ("已触发电脑桌面截屏。", [res.badge])
        }

        // 打开常用应用：如 "打开Safari" / "打开 Chrome" / "帮我启动微信"
        for prefix in ["帮我打开", "请打开", "打开", "启动"] {
            if let range = text.range(of: prefix), range.upperBound < text.endIndex {
                let target = String(text[range.upperBound...])
                    .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters))
                if !target.isEmpty && target.count <= 24 {
                    let argData = try? JSONSerialization.data(withJSONObject: ["app_name_or_id": target])
                    let argStr = argData.flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
                    let res = executeToolCall(name: "launch_desktop_app", argumentsJSON: argStr)
                    return ("好的，正在电脑上为你打开「\(target)」。", [res.badge])
                }
            }
        }

        return nil
    }

    // MARK: - Helpers

    private static func buildDesktopStatusResult(desk: DesktopHostClient) -> (String, AvatarExecutedAction) {
        let t = desk.telemetry
        let memPct = Int((t.memoryRatio * 100).rounded())
        let memUsedGB = t.memoryUsedBytes / 1_073_741_824.0
        let memTotalGB = t.memoryTotalBytes / 1_073_741_824.0
        let diskFreeGB = t.diskFreeBytes / 1_073_741_824.0
        let volPct = Int((t.volume * 100).rounded())
        let brightPct = Int((t.brightness * 100).rounded())
        let appsDesc = t.quickApps.map { "\($0.name)(\($0.id))" }.joined(separator: ", ")

        let payload: [String: Any] = [
            "ok": true,
            "deviceName": desk.currentDeviceName ?? "电脑",
            "os": desk.currentOSName,
            "cpuUsagePercent": Int(t.cpuUsage.rounded()),
            "memoryUsedGB": Double(String(format: "%.2f", memUsedGB)) ?? memUsedGB,
            "memoryTotalGB": Double(String(format: "%.2f", memTotalGB)) ?? memTotalGB,
            "memoryPercent": memPct,
            "diskFreeGB": Int(diskFreeGB.rounded()),
            "volumePercent": volPct,
            "muted": t.muted,
            "brightnessPercent": brightPct,
            "batteryPercent": t.batteryPercent,
            "isCharging": t.isCharging,
            "activeApp": t.activeApp,
            "quickApps": appsDesc
        ]
        let jsonStr = (try? JSONSerialization.data(withJSONObject: payload))
            .flatMap { String(data: $0, encoding: .utf8) } ?? "{\"ok\":true}"
        let badge = AvatarExecutedAction(
            icon: "cpu.fill",
            title: "已读取电脑遥测",
            detail: "CPU \(Int(t.cpuUsage.rounded()))% · 内存 \(memPct)% · \(t.activeApp)",
            succeeded: true
        )
        return (jsonStr, badge)
    }

    private static func executeTvRemote(action: String, coordinator: DualModeRemoteCoordinator) -> (String, AvatarExecutedAction) {
        let router = coordinator.router
        let hasTv = coordinator.nativeClient.isConnected ||
            coordinator.androidClient.isConnected ||
            coordinator.screenClient.isConnected ||
            HSBTVOSConnectionManager.shared().isConnected
        guard hasTv else {
            let badge = AvatarExecutedAction(icon: "tv.slash", title: "大屏未连接", detail: "当前未连接到 Apple TV / Android TV", succeeded: false)
            return ("{\"ok\":false,\"error\":\"当前未连接到 Apple TV 或 Android TV 设备，请先在首页连接对应大屏。\"}", badge)
        }

        switch action {
        case "up": router.sendDPad(direction: .up)
        case "down": router.sendDPad(direction: .down)
        case "left": router.sendDPad(direction: .left)
        case "right": router.sendDPad(direction: .right)
        case "select": router.sendSelect()
        case "home": router.sendSystemKey(.home)
        case "back": router.sendSystemKey(.menu)
        case "play_pause": router.sendSystemKey(.playPause)
        case "vol_up": router.sendSystemKey(.volumeUp)
        case "vol_down": router.sendSystemKey(.volumeDown)
        case "mute": router.sendSystemKey(.mute)
        default:
            let badge = AvatarExecutedAction(icon: "tv", title: "不支持的电视指令", detail: action, succeeded: false)
            return ("{\"ok\":false,\"error\":\"不支持的电视遥控指令 \(action)\"}", badge)
        }

        let badge = AvatarExecutedAction(icon: "tv.fill", title: "大屏遥控: \(action)", detail: coordinator.currentTargetDeviceName.isEmpty ? "电视大屏" : coordinator.currentTargetDeviceName, succeeded: true)
        return ("{\"ok\":true,\"tvAction\":\"\(action)\"}", badge)
    }

    private static func resolveAppIdentifier(_ query: String, quickApps: [DesktopQuickApp], osName: String) -> (displayName: String, identifier: String) {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = q.lowercased()

        // 1. 优先匹配桌面主动上报的常用应用清单
        if let exact = quickApps.first(where: { $0.name.localizedCaseInsensitiveCompare(q) == .orderedSame || $0.id.localizedCaseInsensitiveCompare(q) == .orderedSame }) {
            return (exact.name, exact.id)
        }
        if let fuzzy = quickApps.first(where: { $0.name.localizedCaseInsensitiveContains(q) || lower.contains($0.name.lowercased()) }) {
            return (fuzzy.name, fuzzy.id)
        }

        // 2. 内置常见应用别称映射（兼顾 macOS 与 Windows）
        let isMac = osName.lowercased() == "macos" || osName.lowercased() == "desktop"
        let aliasTable: [(keys: [String], macId: String, winId: String, label: String)] = [
            (["safari", "浏览器"], "com.apple.Safari", "msedge", "Safari"),
            (["chrome", "谷歌", "google chrome"], "com.google.Chrome", "chrome", "Google Chrome"),
            (["edge"], "com.microsoft.edgemac", "msedge", "Microsoft Edge"),
            (["finder", "访达", "文件", "资源管理器"], "com.apple.finder", "explorer", "访达 / 文件"),
            (["wechat", "微信"], "com.tencent.xinWeChat", "WeChat", "微信"),
            (["terminal", "终端", "命令行"], "com.apple.Terminal", "cmd", "终端"),
            (["iterm", "iterm2"], "com.googlecode.iterm2", "wt", "iTerm2"),
            (["music", "音乐", "apple music"], "com.apple.Music", "spotify", "音乐"),
            (["netease", "网易云"], "com.netease.163music", "cloudmusic", "网易云音乐"),
            (["qq音乐", "qqmusic"], "com.tencent.QQMusicMac", "QQMusic", "QQ 音乐"),
            (["vscode", "vs code", "code"], "com.microsoft.VSCode", "code", "VS Code"),
            (["xcode"], "com.apple.dt.Xcode", "devenv", "Xcode"),
            (["notes", "备忘录", "记事本"], "com.apple.Notes", "notepad", "备忘录"),
            (["settings", "设置", "系统设置"], "com.apple.systempreferences", "ms-settings:", "系统设置")
        ]

        for entry in aliasTable {
            if entry.keys.contains(where: { lower.contains($0) }) {
                return (entry.label, isMac ? entry.macId : entry.winId)
            }
        }

        return (q, q)
    }

    private static func humanReadableRemoteAction(_ action: String) -> String {
        switch action {
        case "play_pause": return "切换播放 / 暂停"
        case "next": return "切换下一首"
        case "prev": return "切换上一首"
        case "vol_up": return "调高电脑音量"
        case "vol_down": return "调低电脑音量"
        case "mute": return "切换电脑静音"
        case "slide_prev": return "演示上一页"
        case "slide_next": return "演示下一页"
        case "slide_start": return "开始全屏放映"
        case "slide_black": return "黑屏暂停放映"
        case "browser_back": return "浏览器后退"
        case "browser_forward": return "浏览器前进"
        case "browser_refresh": return "刷新当前网页"
        case "close_tab": return "关闭当前标签页"
        case "switch_window": return "切换窗口"
        case "show_desktop": return "显示桌面"
        case "fullscreen": return "切换全屏"
        case "screenshot": return "触发桌面截屏"
        case "copy": return "执行复制快捷键"
        case "paste": return "执行粘贴快捷键"
        case "undo": return "执行撤销快捷键"
        default: return "执行桌面控制 \(action)"
        }
    }

    private static func iconForRemoteAction(_ action: String) -> String {
        switch action {
        case "play_pause", "next", "prev": return "playpause.fill"
        case "vol_up", "vol_down", "mute": return "speaker.wave.2.fill"
        case "slide_prev", "slide_next", "slide_start", "slide_black": return "play.display"
        case "browser_back", "browser_forward", "browser_refresh", "close_tab": return "safari.fill"
        case "screenshot": return "camera.viewfinder"
        default: return "bolt.fill"
        }
    }

    private static func parseArgs(_ json: String) -> [String: Any] {
        guard let data = json.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [:]
        }
        return dict
    }

    private static func extractPercentage(from text: String) -> Int? {
        let pattern = "(\\d{1,3})\\s*(%|％)?"
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text),
              let value = Int(text[range]) else {
            return nil
        }
        return min(max(value, 0), 100)
    }

    private static func jsonQuoted(_ s: String) -> String {
        guard let d = try? JSONSerialization.data(withJSONObject: [s]),
              let arr = String(data: d, encoding: .utf8),
              arr.count >= 2 else { return "\"\"" }
        return String(arr.dropFirst().dropLast())
    }
}
