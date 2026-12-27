import AudioToolbox
import Cocoa
import CoreAudio
import CoreGraphics
import Darwin
import FlutterMacOS
import IOKit.graphics
import IOKit.ps
#if canImport(ScreenCaptureKit)
import ScreenCaptureKit
#endif
import ServiceManagement

final class DesktopNativePlugin: NSObject {
    static let shared = DesktopNativePlugin()

    private var channel: FlutterMethodChannel?
    private weak var mainWindow: NSWindow?

    // Bonjour
    private var netService: NetService?

    // CPU & Network Delta Sampling
    private var prevCpuInfo: host_cpu_load_info_data_t?
    private var prevNetBytesIn: UInt64 = 0
    private var prevNetBytesOut: UInt64 = 0
    private var prevNetSampleTime: Date?

    // Drag tracking
    private var dragPoint: CGPoint = .zero

    // Tray (NSStatusBar)
    private var statusItem: NSStatusItem?
    private var trayMenu: NSMenu?
    private var statusMenuItem: NSMenuItem?
    private var endpointMenuItem: NSMenuItem?
    private var pinMenuItem: NSMenuItem?
    private var securityMenuItem: NSMenuItem?
    private var privacyMenuItem: NSMenuItem?
    private var currentPinForTray: String = ""

    private override init() {
        super.init()
    }

    func register(with registrar: FlutterPluginRegistrar, window: NSWindow) {
        self.mainWindow = window
        let ch = FlutterMethodChannel(
            name: "com.never88gone.thlbrowserios/desktop_native",
            binaryMessenger: registrar.messenger
        )
        ch.setMethodCallHandler { [weak self] call, result in
            self?.handle(call, result: result)
        }
        self.channel = ch
        setupStatusBarTray()
        registerInSystemPermissionsIfNeededOnce()
    }

    // MARK: - MethodChannel Dispatcher

    private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]

        switch call.method {
        case "getPlatformInfo":
            result(getPlatformInfo())

        case "checkPermissions":
            result(checkPermissions())

        case "requestAccessibilityPermission":
            requestAccessibilityPermission()
            result(true)

        case "requestScreenRecordingPermission":
            requestScreenRecordingPermission()
            result(true)

        case "revealAppInFinder":
            NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
            result(true)

        case "openFirewallSettings":
            if let url = URL(string: "x-apple.systempreferences:com.apple.Network-Settings.extension") {
                NSWorkspace.shared.open(url)
            }
            result(true)

        case "setAutoLaunch":
            let enabled = args["enabled"] as? Bool ?? false
            result(setAutoLaunch(enabled: enabled))

        case "startBonjour":
            let name = args["name"] as? String ?? (Host.current().localizedName ?? "Mac")
            let port = args["port"] as? Int ?? 56890
            let txt = args["txt"] as? [String: String] ?? [:]
            startBonjour(name: name, port: port, txt: txt)
            result(true)

        case "stopBonjour":
            stopBonjour()
            result(true)

        case "moveCursor":
            let dx = args["dx"] as? Double ?? 0
            let dy = args["dy"] as? Double ?? 0
            moveCursor(dx: dx, dy: dy)
            result(nil)

        case "mouseClick":
            let btn = args["button"] as? String ?? "left"
            let count = args["count"] as? Int ?? 1
            mouseClick(button: btn, count: count)
            result(nil)

        case "mouseDrag":
            let state = args["state"] as? String ?? "changed"
            let dx = args["dx"] as? Double ?? 0
            let dy = args["dy"] as? Double ?? 0
            mouseDrag(state: state, dx: dx, dy: dy)
            result(nil)

        case "mouseScroll":
            let dx = args["dx"] as? Double ?? 0
            let dy = args["dy"] as? Double ?? 0
            mouseScroll(dx: dx, dy: dy)
            result(nil)

        case "mouseZoom":
            let scale = args["scale"] as? Double ?? 1.0
            mouseZoom(scale: scale)
            result(nil)

        case "inputText":
            let text = args["text"] as? String ?? ""
            inputText(text)
            result(nil)

        case "sendKey":
            let key = args["key"] as? String ?? ""
            let modifiers = args["modifiers"] as? [String] ?? []
            sendKey(key: key, modifiers: modifiers)
            result(nil)

        case "getTelemetry":
            result(collectTelemetry())

        case "setVolume":
            let value = Float(args["value"] as? Double ?? 0.5)
            result(setSystemVolume(value))

        case "setMute":
            let muted = args["muted"] as? Bool ?? false
            result(setSystemMute(muted))

        case "setBrightness":
            let value = Float(args["value"] as? Double ?? 0.7)
            result(setMainDisplayBrightness(value))

        case "executePower":
            let action = args["action"] as? String ?? ""
            result(executePower(action: action))

        case "getClipboard":
            result(NSPasteboard.general.string(forType: .string) ?? "")

        case "setClipboard":
            let text = args["text"] as? String ?? ""
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            result(true)

        case "launchApp":
            let identifier = args["identifier"] as? String ?? ""
            result(launchApp(identifier: identifier))

        case "captureScreenFrame":
            let displayId = UInt32(args["displayId"] as? Int ?? 0)
            let maxWidth = args["maxWidth"] as? Int ?? 1280
            let quality = args["quality"] as? Int ?? 65
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let cap = self?.captureScreenFrame(displayId: displayId, maxWidth: maxWidth, quality: quality)
                DispatchQueue.main.async {
                    result(cap)
                }
            }

        case "tapScreenRatio":
            let displayId = UInt32(args["displayId"] as? Int ?? 0)
            let xr = args["xRatio"] as? Double ?? 0.5
            let yr = args["yRatio"] as? Double ?? 0.5
            let btn = args["button"] as? String ?? "left"
            let cnt = args["count"] as? Int ?? 1
            tapScreenRatio(displayId: displayId, xRatio: xr, yRatio: yr, button: btn, count: cnt)
            result(nil)

        case "updateTrayStatus":
            let count = args["connectedCount"] as? Int ?? 0
            let monitoring = args["monitoring"] as? Bool ?? false
            let paused = args["privacyPaused"] as? Bool ?? false
            let permMissing = args["permissionsMissing"] as? Bool ?? false
            let ip = args["ip"] as? String ?? "127.0.0.1"
            let port = args["port"] as? Int ?? 56890
            let pin = args["pin"] as? String ?? ""
            updateTrayStatus(
                connectedCount: count,
                monitoring: monitoring,
                privacyPaused: paused,
                permissionsMissing: permMissing,
                ip: ip,
                port: port,
                pin: pin
            )
            result(nil)

        case "restartApp":
            restartApp()
            result(true)

        case "showMainWindow":
            showMainWindow()
            result(nil)

        case "hideToTray":
            hideToTray()
            result(nil)

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - Platform Info & Permissions

    private func getPlatformInfo() -> [String: Any] {
        #if arch(arm64)
        let arch = "arm64"
        #else
        let arch = "x64"
        #endif
        let name = Host.current().localizedName ?? ProcessInfo.processInfo.hostName
        let bundleUrl = Bundle.main.bundleURL
        return [
            "os": "macos",
            "arch": arch,
            "hostName": name,
            "bundleName": bundleUrl.lastPathComponent,
            "bundlePath": bundleUrl.path,
        ]
    }

    private func checkPermissions() -> [String: Any] {
        let ax = AXIsProcessTrusted()
        let screen: Bool = {
            if #available(macOS 10.15, *) {
                return CGPreflightScreenCaptureAccess()
            }
            return true
        }()
        return [
            "accessibility": ax,
            "screenRecording": screen,
            "firewallAllowed": true,
        ]
    }

    private func registerInSystemPermissionsIfNeededOnce() {
        let key = "hsb_tcc_registered_v2_\(Bundle.main.bundleURL.lastPathComponent)"
        if UserDefaults.standard.string(forKey: key) == Bundle.main.bundleURL.path {
            return
        }
        UserDefaults.standard.set(Bundle.main.bundleURL.path, forKey: key)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            if !AXIsProcessTrusted() {
                let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
                _ = AXIsProcessTrustedWithOptions(opts)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
            if #available(macOS 10.15, *), !CGPreflightScreenCaptureAccess() {
                self?.triggerScreenCaptureRegistration()
            }
        }
    }

    private func triggerScreenCaptureRegistration() {
        if #available(macOS 10.15, *) {
            _ = CGRequestScreenCaptureAccess()
        }
        _ = CGDisplayCreateImage(CGMainDisplayID())
        #if canImport(ScreenCaptureKit)
        if #available(macOS 12.3, *) {
            SCShareableContent.getExcludingDesktopWindows(false, onScreenWindowsOnly: true) { _, _ in }
        }
        #endif
    }

    private func requestAccessibilityPermission() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                NSWorkspace.shared.open(url)
            }
        }
    }

    private func requestScreenRecordingPermission() {
        triggerScreenCaptureRegistration()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                NSWorkspace.shared.open(url)
            }
        }
    }

    private func setAutoLaunch(enabled: Bool) -> Bool {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
                return true
            } catch {
                return false
            }
        }
        return false
    }

    // MARK: - Bonjour Broadcast

    private func startBonjour(name: String, port: Int, txt: [String: String]) {
        stopBonjour()
        let service = NetService(domain: "local.", type: "_hsbdesktop._tcp.", name: name, port: Int32(port))
        var dict: [String: Data] = [:]
        for (k, v) in txt {
            if let d = v.data(using: .utf8) {
                dict[k] = d
            }
        }
        service.setTXTRecord(NetService.data(fromTXTRecord: dict))
        service.publish()
        self.netService = service
    }

    private func stopBonjour() {
        netService?.stop()
        netService = nil
    }

    // MARK: - Mouse & Touchpad Injection

    private func currentCursorLocation() -> CGPoint {
        return CGEvent(source: nil)?.location ?? CGPoint(x: 500, y: 500)
    }

    private func clampPointToDisplays(_ pt: CGPoint) -> CGPoint {
        var count: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &count)
        guard count > 0 else { return pt }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetActiveDisplayList(count, &displays, &count)

        for d in displays {
            if CGDisplayBounds(d).contains(pt) {
                return pt
            }
        }
        let mainBounds = CGDisplayBounds(CGMainDisplayID())
        let x = min(max(pt.x, mainBounds.minX), mainBounds.maxX - 1)
        let y = min(max(pt.y, mainBounds.minY), mainBounds.maxY - 1)
        return CGPoint(x: x, y: y)
    }

    private func moveCursor(dx: Double, dy: Double) {
        let cur = currentCursorLocation()
        let next = clampPointToDisplays(CGPoint(x: cur.x + dx, y: cur.y + dy))
        let ev = CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: next, mouseButton: .left)
        ev?.post(tap: .cghidEventTap)
    }

    private func mouseClick(button: String, count: Int) {
        let pos = currentCursorLocation()
        let (downType, upType, cgBtn): (CGEventType, CGEventType, CGMouseButton) = {
            switch button {
            case "right": return (.rightMouseDown, .rightMouseUp, .right)
            case "middle": return (.otherMouseDown, .otherMouseUp, .center)
            default: return (.leftMouseDown, .leftMouseUp, .left)
            }
        }()

        let clicks = max(1, min(count, 2))
        for i in 1...clicks {
            let down = CGEvent(mouseEventSource: nil, mouseType: downType, mouseCursorPosition: pos, mouseButton: cgBtn)
            down?.setIntegerValueField(.mouseEventClickState, value: Int64(i))
            down?.post(tap: .cghidEventTap)

            let up = CGEvent(mouseEventSource: nil, mouseType: upType, mouseCursorPosition: pos, mouseButton: cgBtn)
            up?.setIntegerValueField(.mouseEventClickState, value: Int64(i))
            up?.post(tap: .cghidEventTap)
        }
    }

    private func mouseDrag(state: String, dx: Double, dy: Double) {
        if state == "began" {
            dragPoint = currentCursorLocation()
            let down = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: dragPoint, mouseButton: .left)
            down?.setIntegerValueField(.mouseEventClickState, value: 1)
            down?.post(tap: .cghidEventTap)
        } else if state == "changed" {
            let base = dragPoint == .zero ? currentCursorLocation() : dragPoint
            let next = clampPointToDisplays(CGPoint(x: base.x + dx, y: base.y + dy))
            dragPoint = next
            let drag = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDragged, mouseCursorPosition: next, mouseButton: .left)
            drag?.setIntegerValueField(.mouseEventClickState, value: 1)
            drag?.post(tap: .cghidEventTap)
        } else {
            let pos = dragPoint == .zero ? currentCursorLocation() : dragPoint
            let up = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: pos, mouseButton: .left)
            up?.setIntegerValueField(.mouseEventClickState, value: 1)
            up?.post(tap: .cghidEventTap)
            dragPoint = .zero
        }
    }

    private func mouseScroll(dx: Double, dy: Double) {
        // 像素级滚轮事件 (正 dy 向下内容上滚，负 dy 向上)
        let wheelY = Int32((dy * 5.0).rounded())
        let wheelX = Int32((dx * 5.0).rounded())
        if wheelY == 0 && wheelX == 0 { return }
        let ev = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: wheelY, wheel2: wheelX, wheel3: 0)
        ev?.post(tap: .cghidEventTap)
    }

    private func mouseZoom(scale: Double) {
        if abs(scale - 1.0) < 0.02 { return }
        let key: String = scale > 1.0 ? "equal" : "minus"
        sendKey(key: key, modifiers: ["cmd"])
    }

    // MARK: - Keyboard & Text Input

    private func inputText(_ text: String) {
        guard !text.isEmpty else { return }
        let utf16 = Array(text.utf16)
        // 每批最多 20 个 UTF-16 单元，确保所有 macOS 应用完整上屏中英文
        var idx = 0
        while idx < utf16.count {
            let end = min(idx + 20, utf16.count)
            let chunk = Array(utf16[idx..<end])
            let down = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true)
            down?.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
            down?.post(tap: .cghidEventTap)

            let up = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: false)
            up?.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
            up?.post(tap: .cghidEventTap)
            idx = end
        }
    }

    private func sendKey(key: String, modifiers: [String]) {
        let lower = key.lowercased()
        if lower == "mediaplaypause" {
            postMediaKey(16) // NX_KEYTYPE_PLAY
            return
        } else if lower == "medianext" {
            postMediaKey(17) // NX_KEYTYPE_NEXT
            return
        } else if lower == "mediaprevious" {
            postMediaKey(18) // NX_KEYTYPE_PREVIOUS
            return
        }

        guard let keyCode = macKeyCode(for: lower) else {
            if modifiers.isEmpty && key.count == 1 {
                inputText(key)
            }
            return
        }

        var flags: CGEventFlags = []
        for m in modifiers {
            switch m.lowercased() {
            case "cmd", "command", "win", "meta": flags.insert(.maskCommand)
            case "ctrl", "control": flags.insert(.maskControl)
            case "alt", "option": flags.insert(.maskAlternate)
            case "shift": flags.insert(.maskShift)
            default: break
            }
        }

        let down = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true)
        down?.flags = flags
        down?.post(tap: .cghidEventTap)

        let up = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false)
        up?.flags = flags
        up?.post(tap: .cghidEventTap)
    }

    private func postMediaKey(_ keyType: Int32) {
        func send(down: Bool) {
            let flags = NSEvent.ModifierFlags(rawValue: down ? 0xa00 : 0xb00)
            let data1 = Int((keyType << 16) | (down ? 0xa << 8 : 0xb << 8))
            let ev = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: flags,
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: data1,
                data2: -1
            )
            ev?.cgEvent?.post(tap: .cghidEventTap)
        }
        send(down: true)
        send(down: false)
    }

    private func macKeyCode(for name: String) -> CGKeyCode? {
        let table: [String: CGKeyCode] = [
            "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9,
            "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17,
            "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "equal": 24, "9": 25,
            "7": 26, "minus": 27, "8": 28, "0": 29, "o": 31, "u": 32, "i": 34, "p": 35,
            "enter": 36, "return": 36, "l": 37, "j": 38, "k": 40, "n": 45, "m": 46,
            "tab": 48, "space": 49, "backspace": 51, "delete": 51, "escape": 53, "esc": 53,
            "f5": 96, "f6": 97, "f7": 98, "f3": 99, "f8": 100, "f9": 101, "f11": 103,
            "f10": 109, "f12": 111, "home": 115, "pageup": 116, "forwarddelete": 117,
            "f4": 118, "end": 119, "f2": 120, "pagedown": 121, "f1": 122,
            "left": 123, "right": 124, "down": 125, "up": 126,
        ]
        return table[name]
    }

    // MARK: - Telemetry, Displays, Audio, Brightness, Power

    private func collectTelemetry() -> [String: Any] {
        let cpu = sampleCpuUsage()
        let (memUsed, memTotal) = sampleMemoryUsage()
        let (diskFree, diskTotal) = sampleDiskUsage()
        let (netUp, netDown) = sampleNetworkSpeed()
        let (batPct, isCharging) = sampleBattery()
        let (vol, muted) = getSystemAudioState()
        let brightness = getMainDisplayBrightness()
        let activeApp = NSWorkspace.shared.frontmostApplication?.localizedName ?? "Finder"

        return [
            "cpuUsage": cpu,
            "memoryUsedBytes": memUsed,
            "memoryTotalBytes": memTotal,
            "diskFreeBytes": diskFree,
            "diskTotalBytes": diskTotal,
            "netUpBps": netUp,
            "netDownBps": netDown,
            "batteryPercent": batPct,
            "isCharging": isCharging,
            "volume": Double(vol),
            "muted": muted,
            "brightness": Double(brightness),
            "activeApp": activeApp,
            "uptimeSec": Int(ProcessInfo.processInfo.systemUptime),
            "displays": enumerateDisplays(),
            "quickApps": [
                ["id": "com.apple.Safari", "name": "Safari 浏览器"],
                ["id": "com.google.Chrome", "name": "Chrome 浏览器"],
                ["id": "com.apple.finder", "name": "访达 (Finder)"],
                ["id": "com.apple.Music", "name": "Apple Music"],
                ["id": "com.apple.iWork.Keynote", "name": "Keynote 讲演"],
                ["id": "com.apple.Terminal", "name": "终端 Terminal"],
            ],
        ]
    }

    private func sampleCpuUsage() -> Double {
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride)
        var info = host_cpu_load_info_data_t()
        let res = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, intPtr, &count)
            }
        }
        guard res == KERN_SUCCESS else { return 0.0 }
        defer { prevCpuInfo = info }
        guard let prev = prevCpuInfo else { return 0.0 }

        let user = Double(info.cpu_ticks.0 &- prev.cpu_ticks.0)
        let sys = Double(info.cpu_ticks.1 &- prev.cpu_ticks.1)
        let idle = Double(info.cpu_ticks.2 &- prev.cpu_ticks.2)
        let nice = Double(info.cpu_ticks.3 &- prev.cpu_ticks.3)
        let total = user + sys + idle + nice
        if total <= 0 { return 0.0 }
        return ((user + sys + nice) / total) * 100.0
    }

    private func sampleMemoryUsage() -> (Double, Double) {
        let total = Double(ProcessInfo.processInfo.physicalMemory)
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let res = withUnsafeMutablePointer(to: &stats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }
        guard res == KERN_SUCCESS else { return (0.0, total) }
        let pageSize = Double(vm_kernel_page_size)
        let used = Double(stats.active_count + stats.wire_count + stats.compressor_page_count) * pageSize
        return (min(used, total), total)
    }

    private func sampleDiskUsage() -> (Double, Double) {
        if let attrs = try? FileManager.default.attributesOfFileSystem(forPath: "/"),
           let free = (attrs[.systemFreeSize] as? NSNumber)?.doubleValue,
           let total = (attrs[.systemSize] as? NSNumber)?.doubleValue {
            return (free, total)
        }
        return (0.0, 0.0)
    }

    private func sampleNetworkSpeed() -> (Double, Double) {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return (0, 0) }
        defer { freeifaddrs(ifaddr) }

        var totalIn: UInt64 = 0
        var totalOut: UInt64 = 0
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let current = ptr {
            if let addr = current.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK) {
                let name = String(cString: current.pointee.ifa_name)
                if !name.hasPrefix("lo"), let data = current.pointee.ifa_data?.assumingMemoryBound(to: if_data.self) {
                    totalIn &+= UInt64(data.pointee.ifi_ibytes)
                    totalOut &+= UInt64(data.pointee.ifi_obytes)
                }
            }
            ptr = current.pointee.ifa_next
        }

        let now = Date()
        defer {
            prevNetBytesIn = totalIn
            prevNetBytesOut = totalOut
            prevNetSampleTime = now
        }
        guard let prevTime = prevNetSampleTime else { return (0, 0) }
        let dt = now.timeIntervalSince(prevTime)
        if dt <= 0.1 { return (0, 0) }
        let up = totalOut >= prevNetBytesOut ? Double(totalOut - prevNetBytesOut) / dt : 0
        let down = totalIn >= prevNetBytesIn ? Double(totalIn - prevNetBytesIn) / dt : 0
        return (up, down)
    }

    private func sampleBattery() -> (Int, Bool) {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef],
              let first = list.first,
              let desc = IOPSGetPowerSourceDescription(blob, first)?.takeUnretainedValue() as? [String: Any] else {
            return (100, true)
        }
        let cap = desc[kIOPSCurrentCapacityKey as String] as? Int ?? 100
        let charging = (desc[kIOPSPowerSourceStateKey as String] as? String) == (kIOPSACPowerValue as String)
        return (cap, charging)
    }

    // CoreAudio Default Output Device
    private func defaultOutputAudioDevice() -> AudioDeviceID {
        var deviceId = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &deviceId)
        return deviceId
    }

    private func getSystemAudioState() -> (Float, Bool) {
        let dev = defaultOutputAudioDevice()
        guard dev != kAudioObjectUnknown else { return (0.5, false) }

        var vol: Float32 = 0.5
        var size = UInt32(MemoryLayout<Float32>.size)
        var volAddr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectGetPropertyData(dev, &volAddr, 0, nil, &size, &vol)

        var mute: UInt32 = 0
        var mSize = UInt32(MemoryLayout<UInt32>.size)
        var muteAddr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectGetPropertyData(dev, &muteAddr, 0, nil, &mSize, &mute)
        return (vol, mute != 0)
    }

    private func setSystemVolume(_ value: Float) -> Bool {
        let dev = defaultOutputAudioDevice()
        guard dev != kAudioObjectUnknown else { return false }
        var vol = Float32(max(0.0, min(1.0, value)))
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectSetPropertyData(dev, &addr, 0, nil, UInt32(MemoryLayout<Float32>.size), &vol)
        return status == noErr
    }

    private func setSystemMute(_ muted: Bool) -> Bool {
        let dev = defaultOutputAudioDevice()
        guard dev != kAudioObjectUnknown else { return false }
        var val: UInt32 = muted ? 1 : 0
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectSetPropertyData(dev, &addr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &val)
        return status == noErr
    }

    private var cachedBrightness: Float = 0.75

    private func getMainDisplayBrightness() -> Float {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IODisplayConnect"), &iterator) == KERN_SUCCESS else {
            return cachedBrightness
        }
        defer { IOObjectRelease(iterator) }
        var service = IOIteratorNext(iterator)
        while service != 0 {
            defer {
                IOObjectRelease(service)
                service = IOIteratorNext(iterator)
            }
            var b: Float = cachedBrightness
            if IODisplayGetFloatParameter(service, 0, kIODisplayBrightnessKey as CFString, &b) == KERN_SUCCESS {
                cachedBrightness = max(0.0, min(1.0, b))
                return cachedBrightness
            }
        }
        return cachedBrightness
    }

    private func setMainDisplayBrightness(_ value: Float) -> Bool {
        let clamped = max(0.05, min(1.0, value))
        var iterator: io_iterator_t = 0
        var updated = false
        if IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IODisplayConnect"), &iterator) == KERN_SUCCESS {
            defer { IOObjectRelease(iterator) }
            var service = IOIteratorNext(iterator)
            while service != 0 {
                if IODisplaySetFloatParameter(service, 0, kIODisplayBrightnessKey as CFString, clamped) == KERN_SUCCESS {
                    updated = true
                }
                IOObjectRelease(service)
                service = IOIteratorNext(iterator)
            }
        }
        if updated {
            cachedBrightness = clamped
            return true
        }
        // Apple Silicon 等机型若无 IODisplayConnect，回退为步进亮度系统媒体键
        let diff = clamped - cachedBrightness
        cachedBrightness = clamped
        if abs(diff) >= 0.02 {
            postMediaKey(diff > 0 ? 2 : 3) // NX_KEYTYPE_BRIGHTNESS_UP / DOWN
        }
        return true
    }

    private func executePower(action: String) -> Bool {
        switch action {
        case "lock":
            // 触发系统原生锁屏快捷键 Control + Command + Q (无需私有框架)
            let src = CGEventSource(stateID: .hidSystemState)
            if let down = CGEvent(keyboardEventSource: src, virtualKey: 12, keyDown: true),
               let up = CGEvent(keyboardEventSource: src, virtualKey: 12, keyDown: false) {
                down.flags = [.maskControl, .maskCommand]
                up.flags = [.maskControl, .maskCommand]
                down.post(tap: .cghidEventTap)
                up.post(tap: .cghidEventTap)
                return true
            }
            return false
        case "display_sleep":
            return runAppleScript("tell application \"Finder\" to sleep") || runShell("/usr/bin/pmset", ["displaysleepnow"])
        case "sleep":
            return runAppleScript("tell application \"System Events\" to sleep") || runShell("/usr/bin/pmset", ["sleepnow"])
        case "reboot":
            return runAppleScript("tell application \"System Events\" to restart")
        case "shutdown":
            return runAppleScript("tell application \"System Events\" to shut down")
        default:
            return false
        }
    }

    private func runShell(_ launchPath: String, _ arguments: [String]) -> Bool {
        let task = Process()
        task.launchPath = launchPath
        task.arguments = arguments
        do {
            try task.run()
            return true
        } catch {
            return false
        }
    }

    private func runAppleScript(_ script: String) -> Bool {
        guard let appleScript = NSAppleScript(source: script) else { return false }
        var err: NSDictionary?
        appleScript.executeAndReturnError(&err)
        return err == nil
    }

    private func launchApp(identifier: String) -> Bool {
        let ws = NSWorkspace.shared
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        if let url = ws.urlForApplication(withBundleIdentifier: identifier) {
            ws.openApplication(at: url, configuration: config, completionHandler: nil)
            return true
        }
        let appURL = URL(fileURLWithPath: "/Applications/\(identifier).app")
        if FileManager.default.fileExists(atPath: appURL.path) {
            ws.openApplication(at: appURL, configuration: config, completionHandler: nil)
            return true
        }
        return false
    }

    // MARK: - Multi-Display Enumeration, Screen Capture & Tap Ratio

    private func enumerateDisplays() -> [[String: Any]] {
        var count: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &count)
        guard count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetActiveDisplayList(count, &ids, &count)
        let mainId = CGMainDisplayID()

        return ids.enumerated().map { idx, id in
            let bounds = CGDisplayBounds(id)
            return [
                "id": Int(id),
                "index": idx,
                "name": id == mainId ? "显示器 \(idx + 1) (主屏)" : "显示器 \(idx + 1)",
                "width": Int(bounds.width),
                "height": Int(bounds.height),
                "isMain": id == mainId,
            ]
        }
    }

    private func resolveDisplayId(_ requested: UInt32) -> CGDirectDisplayID {
        if requested == 0 {
            return CGMainDisplayID()
        }
        var count: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &count)
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetActiveDisplayList(count, &ids, &count)
        if ids.contains(requested) {
            return requested
        }
        return CGMainDisplayID()
    }

    private func captureScreenFrame(displayId: UInt32, maxWidth: Int, quality: Int) -> [String: Any]? {
        let targetId = resolveDisplayId(displayId)
        guard let cgImage = CGDisplayCreateImage(targetId) else { return nil }

        let srcW = cgImage.width
        let srcH = cgImage.height
        guard srcW > 0, srcH > 0 else { return nil }

        let targetW = min(srcW, max(320, maxWidth))
        let targetH = max(180, Int((Double(srcH) * Double(targetW) / Double(srcW)).rounded()))

        let finalImage: CGImage
        if targetW < srcW {
            guard let colorSpace = cgImage.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB),
                  let ctx = CGContext(
                      data: nil,
                      width: targetW,
                      height: targetH,
                      bitsPerComponent: 8,
                      bytesPerRow: 0,
                      space: colorSpace,
                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
                  ) else {
                return nil
            }
            ctx.interpolationQuality = .medium
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: targetW, height: targetH))
            guard let scaled = ctx.makeImage() else { return nil }
            finalImage = scaled
        } else {
            finalImage = cgImage
        }

        let bitmap = NSBitmapImageRep(cgImage: finalImage)
        let q = NSNumber(value: Float(quality) / 100.0)
        guard let jpegData = bitmap.representation(using: .jpeg, properties: [.compressionFactor: q]) else {
            return nil
        }

        return [
            "displayId": Int(targetId),
            "width": finalImage.width,
            "height": finalImage.height,
            "jpeg": FlutterStandardTypedData(bytes: jpegData),
        ]
    }

    private func tapScreenRatio(displayId: UInt32, xRatio: Double, yRatio: Double, button: String, count: Int) {
        let targetId = resolveDisplayId(displayId)
        let bounds = CGDisplayBounds(targetId)
        let targetPt = CGPoint(
            x: bounds.origin.x + bounds.size.width * xRatio,
            y: bounds.origin.y + bounds.size.height * yRatio
        )
        let move = CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: targetPt, mouseButton: .left)
        move?.post(tap: .cghidEventTap)
        usleep(12_000)
        mouseClick(button: button, count: count)
    }

    // MARK: - System Tray (NSStatusBar)

    private func setupStatusBarTray() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let btn = item.button {
            if let img = NSImage(systemSymbolName: "desktopcomputer", accessibilityDescription: "糖葫芦遥控器") {
                img.isTemplate = true
                btn.image = img
            } else {
                btn.title = "糖"
            }
            btn.toolTip = "糖葫芦遥控器"
        }

        let menu = NSMenu()
        let statusEntry = NSMenuItem(title: "状态: 局域网广播待命中", action: nil, keyEquivalent: "")
        statusEntry.isEnabled = false
        menu.addItem(statusEntry)

        let endpointEntry = NSMenuItem(title: "地址: 局域网探测中...", action: nil, keyEquivalent: "")
        endpointEntry.isEnabled = false
        menu.addItem(endpointEntry)

        let pinEntry = NSMenuItem(title: "配对码: ------（点击复制）", action: #selector(onTrayCopyPin), keyEquivalent: "")
        pinEntry.target = self
        menu.addItem(pinEntry)

        let refreshPinItem = NSMenuItem(title: "刷新 6 位动态配对码", action: #selector(onTrayRefreshPin), keyEquivalent: "")
        refreshPinItem.target = self
        menu.addItem(refreshPinItem)

        menu.addItem(NSMenuItem.separator())

        let homeItem = NSMenuItem(title: "打开主页（扫码与配对码）", action: #selector(onTrayOpenHome), keyEquivalent: "")
        homeItem.target = self
        menu.addItem(homeItem)

        let securityItem = NSMenuItem(title: "控制、安全与权限授权...", action: #selector(onTrayOpenSecurity), keyEquivalent: "")
        securityItem.target = self
        menu.addItem(securityItem)

        let aiItem = NSMenuItem(title: "AI 大模型同步设置...", action: #selector(onTrayOpenAi), keyEquivalent: "")
        aiItem.target = self
        menu.addItem(aiItem)

        let devicesItem = NSMenuItem(title: "实时遥测与设备日志...", action: #selector(onTrayOpenDevices), keyEquivalent: "")
        devicesItem.target = self
        menu.addItem(devicesItem)

        menu.addItem(NSMenuItem.separator())
        let privacyItem = NSMenuItem(title: "开启隐私暂停", action: #selector(onTrayTogglePrivacy), keyEquivalent: "")
        privacyItem.target = self
        menu.addItem(privacyItem)

        let hideItem = NSMenuItem(title: "隐藏主窗口到状态栏", action: #selector(onTrayHideWindow), keyEquivalent: "")
        hideItem.target = self
        menu.addItem(hideItem)

        menu.addItem(NSMenuItem.separator())
        let quitItem = NSMenuItem(title: "退出糖葫芦遥控器", action: #selector(onTrayQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
        self.statusItem = item
        self.trayMenu = menu
        self.statusMenuItem = statusEntry
        self.endpointMenuItem = endpointEntry
        self.pinMenuItem = pinEntry
        self.securityMenuItem = securityItem
        self.privacyMenuItem = privacyItem
    }

    private func updateTrayStatus(
        connectedCount: Int,
        monitoring: Bool,
        privacyPaused: Bool,
        permissionsMissing: Bool,
        ip: String,
        port: Int,
        pin: String
    ) {
        if let btn = statusItem?.button {
            let symbol = monitoring
                ? "eye.fill"
                : (privacyPaused
                    ? "pause.circle.fill"
                    : (connectedCount > 0 ? "antenna.radiowaves.left.and.right" : "desktopcomputer"))
            if let img = NSImage(systemSymbolName: symbol, accessibilityDescription: "糖葫芦遥控器") {
                img.isTemplate = true
                btn.image = img
            }
        }
        if privacyPaused {
            statusMenuItem?.title = "状态: 隐私暂停中"
        } else if monitoring {
            statusMenuItem?.title = "状态: 屏幕监控传输中 (\(connectedCount))"
        } else if connectedCount > 0 {
            statusMenuItem?.title = "状态: 已连接 \(connectedCount) 台设备"
        } else {
            statusMenuItem?.title = "状态: 局域网广播待命中"
        }
        endpointMenuItem?.title = "地址: \(ip):\(port)"
        currentPinForTray = pin
        let spacedPin = pin.isEmpty ? "------" : pin.map { String($0) }.joined(separator: " ")
        pinMenuItem?.title = "配对码: \(spacedPin)（点击复制）"
        securityMenuItem?.title = permissionsMissing ? "控制、安全与权限授权 [需授权]..." : "控制、安全与权限授权..."
        privacyMenuItem?.title = privacyPaused ? "恢复远程控制" : "开启隐私暂停"
    }

    @objc private func onTrayCopyPin() {
        guard !currentPinForTray.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(currentPinForTray, forType: .string)
    }

    @objc private func onTrayRefreshPin() {
        channel?.invokeMethod("onTrayAction", arguments: ["action": "refresh_pin"])
    }

    @objc private func onTrayOpenHome() {
        showMainWindow()
        channel?.invokeMethod("onTrayAction", arguments: ["action": "open_home"])
    }

    @objc private func onTrayOpenSecurity() {
        showMainWindow()
        channel?.invokeMethod("onTrayAction", arguments: ["action": "open_security"])
    }

    @objc private func onTrayOpenAi() {
        showMainWindow()
        channel?.invokeMethod("onTrayAction", arguments: ["action": "open_ai"])
    }

    @objc private func onTrayOpenDevices() {
        showMainWindow()
        channel?.invokeMethod("onTrayAction", arguments: ["action": "open_devices"])
    }

    @objc private func onTrayTogglePrivacy() {
        channel?.invokeMethod("onTrayAction", arguments: ["action": "toggle_privacy"])
    }

    @objc private func onTrayHideWindow() {
        hideToTray()
    }

    @objc private func onTrayQuit() {
        stopBonjour()
        channel?.invokeMethod("onTrayAction", arguments: ["action": "quit"])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            NSApp.terminate(nil)
        }
    }

    func cleanupBeforeTerminate() {
        stopBonjour()
    }

    private func restartApp() {
        stopBonjour()
        let bundleUrl = Bundle.main.bundleURL
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            let task = Process()
            task.launchPath = "/usr/bin/open"
            task.arguments = ["-n", bundleUrl.path]
            try? task.run()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                NSApp.terminate(nil)
            }
        }
    }

    func showMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        mainWindow?.makeKeyAndOrderFront(nil)
    }

    func hideToTray() {
        mainWindow?.orderOut(nil)
    }
}
