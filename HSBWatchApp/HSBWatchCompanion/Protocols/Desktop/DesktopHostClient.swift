//
//  DesktopHostClient.swift
//  HSBWatchCompanion
//
//  与跨平台 Flutter 桌面宿主 (macOS & Windows) 通信的加密双通道客户端：
//  1. 控制与遥测通道：TLS + WebSocket (60~120Hz 光标/键盘 + 1Hz 系统遥测)
//  2. 屏幕监控流通道：TLS + Raw TCP 20字节 'HSBF' 二进制帧流 (严格按需启停)
//

import Combine
import CryptoKit
import Foundation
import Network
import Security
import UIKit

public protocol DesktopHostClientDelegate: AnyObject {
    func desktopClient(_ client: DesktopHostClient, didChangeState state: HSBConnectionState)
    func desktopClient(_ client: DesktopHostClient, didRequirePINCompletion completion: @escaping (String) -> Void)
}

@MainActor
public final class DesktopHostClient: NSObject, ObservableObject {
    public weak var delegate: DesktopHostClientDelegate?

    @Published public private(set) var isConnected: Bool = false
    @Published public private(set) var isConnecting: Bool = false
    @Published public private(set) var isPairing: Bool = false
    @Published public private(set) var currentHost: String?
    @Published public private(set) var currentDeviceName: String?
    @Published public private(set) var currentOSName: String = "desktop"
    @Published public private(set) var currentControlPort: UInt16 = HSBRemoteConstants.desktopDefaultControlPort
    @Published public private(set) var currentStreamPort: UInt16 = HSBRemoteConstants.desktopDefaultStreamPort
    @Published public private(set) var telemetry = DesktopHostTelemetry()
    @Published public private(set) var permissions = DesktopHostPermissions()
    @Published public private(set) var latestClipboardText: String = ""
    @Published public private(set) var lastActionNotice: String?
    @Published public private(set) var syncedLlmConfig: DesktopSyncedLlmConfig?

    // 监控器画面实时状态
    @Published public private(set) var isMonitoring: Bool = false
    @Published public private(set) var currentMonitorImage: UIImage?
    @Published public private(set) var currentMonitorResolution: String = ""
    @Published public private(set) var measuredMonitorFPS: Int = 0
    @Published public var selectedDisplayId: Int = 0
    @Published public var selectedQualityPreset: DesktopMonitorQualityPreset = .balanced

    private let netQueue = DispatchQueue(label: "com.never88gone.thlbrowserios.desktop.net", qos: .userInitiated)
    private let credentialStore = DesktopCredentialStore.shared

    private var controlConn: NWConnection?
    private var streamConn: NWConnection?
    private var streamBuffer = Data()
    private var streamHandshakeDone: Bool = false

    private var epoch: Int = 0
    private var activeHostId: String?
    private var activeToken: String?
    private var serverCertSha256: String = ""
    private var expectedPinFingerprint: String?
    private var pendingQRPin: String?
    private var userInitiatedDisconnect: Bool = false

    private var heartbeatTimer: DispatchSourceTimer?
    private var connectTimeoutItem: DispatchWorkItem?
    private var fpsFrameCounter: Int = 0
    private var fpsLastTick: Date = Date()

    public override init() {
        super.init()
        self.syncedLlmConfig = credentialStore.loadSyncedLlmConfig()
    }

    // MARK: - Connection Lifecycle

    public func connect(
        host: String,
        controlPort: UInt16 = HSBRemoteConstants.desktopDefaultControlPort,
        streamPort: UInt16 = HSBRemoteConstants.desktopDefaultStreamPort,
        deviceName: String,
        osName: String = "desktop",
        hostId: String? = nil,
        qrPIN: String? = nil,
        expectedFingerprint: String? = nil
    ) {
        let ctrlPort = controlPort > 0 ? controlPort : HSBRemoteConstants.desktopDefaultControlPort
        let strmPort = streamPort > 0 ? streamPort : HSBRemoteConstants.desktopDefaultStreamPort

        if isConnected && currentHost == host && currentControlPort == ctrlPort && (qrPIN ?? "").isEmpty {
            delegate?.desktopClient(self, didChangeState: .ready(deviceName: deviceName, mode: .nativeOnly))
            return
        }
        if isPairing && currentHost == host && currentControlPort == ctrlPort && (qrPIN ?? "").isEmpty {
            delegate?.desktopClient(self, didChangeState: .pairing(deviceName: deviceName, pinNeeded: true))
            return
        }
        if isConnecting && currentHost == host && currentControlPort == ctrlPort && (qrPIN ?? "").isEmpty {
            return
        }

        cleanupState(userInitiated: false)

        userInitiatedDisconnect = false
        currentHost = host
        currentDeviceName = deviceName
        currentOSName = osName
        currentControlPort = ctrlPort
        currentStreamPort = strmPort
        isConnecting = true
        activeHostId = hostId
        pendingQRPin = qrPIN?.trimmingCharacters(in: .whitespacesAndNewlines)
        expectedPinFingerprint = expectedFingerprint?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        epoch &+= 1
        let curEpoch = epoch

        let key = credentialStore.keyForHost(hostId: hostId, host: host, deviceName: deviceName)
        if let saved = credentialStore.record(for: key) {
            activeToken = saved.deviceToken
            if expectedPinFingerprint == nil || expectedPinFingerprint!.isEmpty {
                expectedPinFingerprint = saved.certSha256Hex
            }
        } else {
            activeToken = nil
        }

        delegate?.desktopClient(self, didChangeState: .connecting(deviceName: deviceName, mode: .nativeOnly))
        startControlWebSocket(host: host, port: ctrlPort, deviceName: deviceName, curEpoch: curEpoch)
    }

    public func disconnect(userInitiated: Bool = true) {
        cleanupState(userInitiated: userInitiated)
        delegate?.desktopClient(self, didChangeState: .disconnected)
    }

    public func clearCredentials(for key: String) {
        credentialStore.removeRecord(for: key)
        if activeHostId == key || currentDeviceName == key || currentHost == key {
            disconnect(userInitiated: true)
        }
    }

    public func submitPIN(_ pin: String, completion: ((Bool) -> Void)? = nil) {
        let clean = pin.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            disconnect(userInitiated: true)
            completion?(false)
            return
        }
        if controlConn == nil, let host = currentHost, !host.isEmpty {
            pendingQRPin = clean
            isPairing = true
            let curEpoch = epoch
            startControlWebSocket(
                host: host,
                port: currentControlPort,
                deviceName: currentDeviceName ?? "电脑桌面",
                curEpoch: curEpoch
            )
            completion?(true)
            return
        }
        guard controlConn != nil else {
            completion?(false)
            return
        }
        sendControlJSON([
            "type": "pair",
            "clientId": credentialStore.clientUUID(),
            "deviceName": UIDevice.current.name,
            "pin": clean
        ])
        completion?(true)
    }

    private func cleanupState(userInitiated: Bool) {
        userInitiatedDisconnect = userInitiated
        epoch &+= 1

        connectTimeoutItem?.cancel()
        connectTimeoutItem = nil
        heartbeatTimer?.cancel()
        heartbeatTimer = nil

        let cConn = controlConn
        controlConn = nil
        let sConn = streamConn
        streamConn = nil

        netQueue.async {
            cConn?.cancel()
            sConn?.cancel()
        }

        streamBuffer.removeAll(keepingCapacity: false)
        streamHandshakeDone = false
        isConnected = false
        isConnecting = false
        isPairing = false
        isMonitoring = false
        currentMonitorImage = nil
        currentMonitorResolution = ""
        measuredMonitorFPS = 0
    }

    // MARK: - TLS Helpers

    private func makeTLSParameters(enableWebSocket: Bool, curEpoch: Int) -> NWParameters {
        let tlsOptions = NWProtocolTLS.Options()
        let sec = tlsOptions.securityProtocolOptions
        sec_protocol_options_set_min_tls_protocol_version(sec, .TLSv12)

        let pinnedFP = expectedPinFingerprint
        sec_protocol_options_set_verify_block(sec, { [weak self] _, secTrust, completionHandler in
            let trust = sec_trust_copy_ref(secTrust).takeRetainedValue()
            var leaf: SecCertificate?
            if let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate], let first = chain.first {
                leaf = first
            } else if let first = SecTrustGetCertificateAtIndex(trust, 0) {
                leaf = first
            }
            guard let cert = leaf else {
                completionHandler(false)
                return
            }
            let der = SecCertificateCopyData(cert) as Data
            let sha = SHA256.hash(data: der).map { String(format: "%02x", $0) }.joined()
            if let expected = pinnedFP, !expected.isEmpty {
                let matches = sha.hasPrefix(expected) || expected.hasPrefix(sha)
                if !matches {
                    NSLog("[DesktopClient] TLS fingerprint mismatch! expected=%@ got=%@", expected, sha)
                    completionHandler(false)
                    return
                }
            }
            Task { @MainActor [weak self] in
                guard let self = self, curEpoch == self.epoch else { return }
                self.serverCertSha256 = sha
            }
            completionHandler(true)
        }, netQueue)

        let tcpOptions = NWProtocolTCP.Options()
        tcpOptions.connectionTimeout = 8
        tcpOptions.noDelay = true

        let params = NWParameters(tls: tlsOptions, tcp: tcpOptions)
        params.includePeerToPeer = true
        if enableWebSocket {
            let wsOptions = NWProtocolWebSocket.Options(.version13)
            wsOptions.autoReplyPing = true
            wsOptions.maximumMessageSize = 1024 * 1024
            params.defaultProtocolStack.applicationProtocols.insert(wsOptions, at: 0)
        }
        return params
    }

    // MARK: - Control WebSocket (NWConnection + NWProtocolWebSocket)

    private func startControlWebSocket(host: String, port: UInt16, deviceName: String, curEpoch: Int) {
        guard let nwPort = NWEndpoint.Port(rawValue: port) else {
            delegate?.desktopClient(self, didChangeState: .failed(error: "无效桌面控制端口 \(port)"))
            return
        }

        // NWEndpoint.url 明确携带 wss://host:port/ws，让 NWProtocolWebSocket 自动发出标准 HTTP Upgrade
        let params = makeTLSParameters(enableWebSocket: true, curEpoch: curEpoch)
        let conn: NWConnection
        if let wsURL = URL(string: "wss://\(host):\(port)/ws") {
            conn = NWConnection(to: .url(wsURL), using: params)
        } else {
            conn = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: params)
        }
        self.controlConn = conn

        let timeout = DispatchWorkItem { [weak self] in
            guard let self = self, curEpoch == self.epoch, !self.isConnected, !self.isPairing else { return }
            self.cleanupState(userInitiated: false)
            self.delegate?.desktopClient(self, didChangeState: .failed(error: "连接电脑超时，请确认桌面端正在运行且在同一 Wi-Fi"))
        }
        connectTimeoutItem = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 9.0, execute: timeout)

        conn.stateUpdateHandler = { [weak self] state in
            Task { @MainActor [weak self] in
                guard let self = self, curEpoch == self.epoch else { return }
                switch state {
                case .ready:
                    NSLog("[DesktopClient] Control WSS ready on %@:%d", host, port)
                    self.startControlReceiveLoop(conn: conn, curEpoch: curEpoch)
                    self.sendInitialAuth()
                case .failed(let err):
                    NSLog("[DesktopClient] Control WSS failed: %@", "\(err)")
                    self.cleanupState(userInitiated: false)
                    self.delegate?.desktopClient(self, didChangeState: .failed(error: err.localizedDescription))
                case .cancelled:
                    break
                default:
                    break
                }
            }
        }
        conn.start(queue: netQueue)
    }

    private func sendInitialAuth() {
        let clientID = credentialStore.clientUUID()
        let phoneName = UIDevice.current.name
        if let pin = pendingQRPin, !pin.isEmpty {
            pendingQRPin = nil
            isPairing = true
            sendControlJSON([
                "type": "pair",
                "clientId": clientID,
                "deviceName": phoneName,
                "pin": pin
            ])
        } else if let token = activeToken, !token.isEmpty {
            sendControlJSON([
                "type": "auth",
                "clientId": clientID,
                "deviceName": phoneName,
                "deviceToken": token
            ])
        } else {
            promptForPIN()
        }
    }

    private func promptForPIN() {
        isConnecting = false
        isPairing = true
        connectTimeoutItem?.cancel()
        connectTimeoutItem = nil
        let name = currentDeviceName ?? "电脑桌面"
        delegate?.desktopClient(self, didChangeState: .pairing(deviceName: name, pinNeeded: true))
        delegate?.desktopClient(self) { [weak self] enteredPin in
            self?.submitPIN(enteredPin)
        }
    }

    nonisolated private func startControlReceiveLoop(conn: NWConnection, curEpoch: Int) {
        conn.receiveMessage { [weak self] data, context, isComplete, error in
            guard let self = self else { return }
            let wsMeta = context?.protocolMetadata(definition: NWProtocolWebSocket.definition) as? NWProtocolWebSocket.Metadata
            if let data = data, !data.isEmpty, wsMeta?.opcode != .close {
                Task { @MainActor [weak self] in
                    guard let self = self, curEpoch == self.epoch else { return }
                    self.handleControlMessageData(data)
                }
            }
            if let error = error {
                Task { @MainActor [weak self] in
                    guard let self = self, curEpoch == self.epoch else { return }
                    if !self.userInitiatedDisconnect {
                        self.cleanupState(userInitiated: false)
                        self.delegate?.desktopClient(self, didChangeState: .failed(error: error.localizedDescription))
                    }
                }
                return
            }
            if wsMeta?.opcode == .close || (isComplete && (data == nil || data!.isEmpty) && wsMeta == nil) {
                Task { @MainActor [weak self] in
                    guard let self = self, curEpoch == self.epoch else { return }
                    if !self.userInitiatedDisconnect {
                        self.cleanupState(userInitiated: false)
                        self.delegate?.desktopClient(self, didChangeState: .disconnected)
                    }
                }
                return
            }
            self.netQueue.async {
                self.startControlReceiveLoop(conn: conn, curEpoch: curEpoch)
            }
        }
    }

    private func handleControlMessageData(_ data: Data) {
        guard let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
              let type = json["type"] as? String else { return }

        switch type {
        case "auth_ok":
            connectTimeoutItem?.cancel()
            connectTimeoutItem = nil
            isConnecting = false
            isPairing = false
            isConnected = true

            if let hostInfo = json["hostInfo"] as? [String: Any] {
                if let hid = hostInfo["hostId"] as? String, !hid.isEmpty { activeHostId = hid }
                if let hname = hostInfo["hostName"] as? String, !hname.isEmpty { currentDeviceName = hname }
                if let os = hostInfo["os"] as? String, !os.isEmpty { currentOSName = os }
                if let sp = (hostInfo["streamPort"] as? NSNumber)?.uint16Value, sp > 0 { currentStreamPort = sp }
            }
            if let permDict = json["permissions"] as? [String: Any] {
                permissions = DesktopHostPermissions.from(dict: permDict)
            }
            if let telDict = json["telemetry"] as? [String: Any] {
                telemetry.update(from: telDict)
                if selectedDisplayId == 0, let main = telemetry.displays.first(where: { $0.isMain }) ?? telemetry.displays.first {
                    selectedDisplayId = main.id
                }
            }

            if let issued = json["deviceToken"] as? String, !issued.isEmpty {
                activeToken = issued
                let key = credentialStore.keyForHost(
                    hostId: activeHostId,
                    host: currentHost ?? "",
                    deviceName: currentDeviceName ?? ""
                )
                let rec = DesktopPairedRecord(
                    hostKey: key,
                    hostId: activeHostId ?? key,
                    deviceName: currentDeviceName ?? "Desktop",
                    osName: currentOSName,
                    host: currentHost ?? "",
                    controlPort: currentControlPort,
                    streamPort: currentStreamPort,
                    deviceToken: issued,
                    certSha256Hex: serverCertSha256,
                    pairedAt: Date()
                )
                credentialStore.saveRecord(rec)
            }

            startHeartbeat()
            let devName = currentDeviceName ?? "Desktop"
            if let llmDict = json["llmConfig"] as? [String: Any] {
                applyIncomingLlmConfig(llmDict, hostName: devName, notifyNotice: false)
            }
            delegate?.desktopClient(self, didChangeState: .ready(deviceName: devName, mode: .nativeOnly))

        case "auth_required":
            // 旧 token 失效，清除并弹出 PIN 弹窗重新绑定
            let key = credentialStore.keyForHost(
                hostId: activeHostId,
                host: currentHost ?? "",
                deviceName: currentDeviceName ?? ""
            )
            credentialStore.removeRecord(for: key)
            activeToken = nil
            promptForPIN()

        case "auth_failed":
            let reason = json["reason"] as? String ?? "电脑端配对验证失败"
            cleanupState(userInitiated: false)
            delegate?.desktopClient(self, didChangeState: .failed(error: reason))

        case "telemetry":
            telemetry.update(from: json)

        case "permissions_changed":
            if let permDict = json["permissions"] as? [String: Any] {
                permissions = DesktopHostPermissions.from(dict: permDict)
                if permissions.privacyPaused || !permissions.allowMonitor {
                    stopMonitor()
                }
            }

        case "clipboard_data":
            let text = json["text"] as? String ?? ""
            latestClipboardText = text
            if !text.isEmpty {
                UIPasteboard.general.string = text
                lastActionNotice = "已读取电脑剪贴板并写入手机剪贴板"
            } else {
                lastActionNotice = "电脑剪贴板当前为空"
            }

        case "action_result":
            let msg = json["message"] as? String ?? ""
            if !msg.isEmpty {
                lastActionNotice = msg
            }

        case "llm_config_sync":
            if let cfgDict = json["config"] as? [String: Any] {
                let sourceHost = (json["hostName"] as? String) ?? currentDeviceName ?? "电脑桌面"
                applyIncomingLlmConfig(cfgDict, hostName: sourceHost, notifyNotice: true)
            }

        case "revoked":
            let key = credentialStore.keyForHost(
                hostId: activeHostId,
                host: currentHost ?? "",
                deviceName: currentDeviceName ?? ""
            )
            credentialStore.removeRecord(for: key)
            cleanupState(userInitiated: false)
            delegate?.desktopClient(self, didChangeState: .failed(error: "电脑端已移除当前手机授权，请重新扫码配对"))

        default:
            break
        }
    }

    public func requestLlmConfigSync() {
        guard isConnected else { return }
        sendControlJSON(["type": "llm.getConfig"])
    }

    private func applyIncomingLlmConfig(_ dict: [String: Any], hostName: String, notifyNotice: Bool) {
        guard let parsed = DesktopSyncedLlmConfig.from(dict: dict, hostName: hostName) else { return }
        syncedLlmConfig = parsed
        credentialStore.saveSyncedLlmConfig(parsed)
        NotificationCenter.default.post(
            name: Notification.Name("HSBDesktopLLMConfigSyncedNotification"),
            object: self,
            userInfo: ["config": parsed]
        )
        if notifyNotice {
            lastActionNotice = parsed.enabled
                ? "已同步 \(hostName) 大模型配置（\(parsed.model)）"
                : "电脑端已暂停大模型配置同步"
        }
    }

    private func sendControlJSON(_ dict: [String: Any]) {
        guard let conn = controlConn,
              let data = try? JSONSerialization.data(withJSONObject: dict, options: []) else { return }
        let meta = NWProtocolWebSocket.Metadata(opcode: .text)
        let ctx = NWConnection.ContentContext(identifier: "ws_text", metadata: [meta])
        netQueue.async {
            conn.send(content: data, contentContext: ctx, isComplete: true, completion: .contentProcessed { _ in })
        }
    }

    private func startHeartbeat() {
        heartbeatTimer?.cancel()
        let t = DispatchSource.makeTimerSource(queue: .main)
        t.schedule(deadline: .now() + 5.0, repeating: 5.0)
        t.setEventHandler { [weak self] in
            guard let self = self, self.isConnected else { return }
            self.sendControlJSON(["type": "ping", "ts": Int(Date().timeIntervalSince1970 * 1000)])
        }
        t.resume()
        heartbeatTimer = t
    }

    // MARK: - Outbound Remote / Trackpad / Control Center Commands

    public func sendCursorMove(dx: CGFloat, dy: CGFloat) {
        guard isConnected else { return }
        sendControlJSON([
            "type": "cursor.move",
            "dx": Double(dx * HSBRemoteConstants.cursorScale * 0.48),
            "dy": Double(dy * HSBRemoteConstants.cursorScale * 0.48)
        ])
    }

    public func sendMouseClick(button: String = "left", count: Int = 1) {
        guard isConnected else { return }
        sendControlJSON(["type": "mouse.click", "button": button, "count": count])
    }

    public func sendMouseDrag(state: DragState, dx: CGFloat, dy: CGFloat) {
        guard isConnected else { return }
        sendControlJSON([
            "type": "mouse.drag",
            "state": state.stringValue,
            "dx": Double(dx * HSBRemoteConstants.cursorScale * 0.48),
            "dy": Double(dy * HSBRemoteConstants.cursorScale * 0.48)
        ])
    }

    public func sendMouseScroll(dx: CGFloat, dy: CGFloat) {
        guard isConnected else { return }
        sendControlJSON([
            "type": "mouse.scroll",
            "dx": Double(dx),
            "dy": Double(dy)
        ])
    }

    public func sendMouseZoom(scale: CGFloat) {
        guard isConnected else { return }
        sendControlJSON(["type": "mouse.zoom", "scale": Double(scale)])
    }

    public func sendText(_ text: String) {
        guard isConnected, !text.isEmpty else { return }
        sendControlJSON(["type": "keyboard.text", "text": text])
    }

    public func sendKey(_ key: String, modifiers: [String] = []) {
        guard isConnected, !key.isEmpty else { return }
        sendControlJSON(["type": "keyboard.key", "key": key, "modifiers": modifiers])
    }

    public func sendRemoteAction(_ action: String) {
        guard isConnected, !action.isEmpty else { return }
        sendControlJSON(["type": "remote.action", "action": action])
    }

    public func setVolume(_ value: Double) {
        guard isConnected else { return }
        telemetry.volume = min(max(value, 0), 1)
        sendControlJSON(["type": "system.setVolume", "value": telemetry.volume])
    }

    public func setMute(_ muted: Bool) {
        guard isConnected else { return }
        telemetry.muted = muted
        sendControlJSON(["type": "system.setMute", "muted": muted])
    }

    public func setBrightness(_ value: Double) {
        guard isConnected else { return }
        telemetry.brightness = min(max(value, 0.05), 1)
        sendControlJSON(["type": "system.setBrightness", "value": telemetry.brightness])
    }

    public func sendPowerAction(_ action: String) {
        guard isConnected else { return }
        sendControlJSON(["type": "system.power", "action": action])
    }

    public func requestClipboardFromHost() {
        guard isConnected else { return }
        sendControlJSON(["type": "system.clipboardGet"])
    }

    public func sendClipboardToHost(_ text: String) {
        guard isConnected else { return }
        sendControlJSON(["type": "system.clipboardSet", "text": text])
    }

    public func launchApp(identifier: String) {
        guard isConnected else { return }
        sendControlJSON(["type": "system.launchApp", "identifier": identifier])
    }

    // MARK: - Live Screen Monitor Channel (On-Demand TLS Binary Stream)

    public func startMonitor(displayId: Int? = nil, preset: DesktopMonitorQualityPreset? = nil) {
        guard isConnected, let host = currentHost else { return }
        if let d = displayId { selectedDisplayId = d }
        if let p = preset { selectedQualityPreset = p }

        isMonitoring = true
        let curEpoch = epoch

        if streamConn == nil || !streamHandshakeDone {
            openStreamConnection(host: host, port: currentStreamPort, curEpoch: curEpoch)
        } else {
            sendMonitorStartControl()
        }
    }

    public func updateMonitorSubscription() {
        guard isConnected, isMonitoring else { return }
        sendMonitorStartControl()
    }

    public func stopMonitor() {
        guard isMonitoring || streamConn != nil else { return }
        isMonitoring = false
        measuredMonitorFPS = 0
        if isConnected {
            sendControlJSON(["type": "monitor.stop"])
        }
        let sConn = streamConn
        streamConn = nil
        streamHandshakeDone = false
        streamBuffer.removeAll(keepingCapacity: false)
        netQueue.async {
            sConn?.cancel()
        }
    }

    public func tapMonitor(xRatio: Double, yRatio: Double, button: String = "left", count: Int = 1) {
        guard isConnected else { return }
        sendControlJSON([
            "type": "monitor.tap",
            "displayId": selectedDisplayId,
            "xRatio": min(max(xRatio, 0), 1),
            "yRatio": min(max(yRatio, 0), 1),
            "button": button,
            "count": count
        ])
    }

    private func sendMonitorStartControl() {
        sendControlJSON([
            "type": "monitor.start",
            "displayId": selectedDisplayId,
            "width": selectedQualityPreset.maxWidth,
            "fps": selectedQualityPreset.fps,
            "quality": selectedQualityPreset.quality
        ])
    }

    private func openStreamConnection(host: String, port: UInt16, curEpoch: Int) {
        guard let nwPort = NWEndpoint.Port(rawValue: port) else { return }
        streamConn?.cancel()
        streamBuffer.removeAll(keepingCapacity: false)
        streamHandshakeDone = false

        let params = makeTLSParameters(enableWebSocket: false, curEpoch: curEpoch)
        let conn = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: params)
        self.streamConn = conn

        conn.stateUpdateHandler = { [weak self] state in
            Task { @MainActor [weak self] in
                guard let self = self, curEpoch == self.epoch, self.isMonitoring else { return }
                if case .ready = state {
                    self.startStreamReceiveLoop(conn: conn, curEpoch: curEpoch)
                    let authPayload: [String: Any] = [
                        "clientId": self.credentialStore.clientUUID(),
                        "deviceToken": self.activeToken ?? ""
                    ]
                    if let d = try? JSONSerialization.data(withJSONObject: authPayload, options: []) {
                        var line = d
                        line.append(0x0A)
                        self.netQueue.async {
                            conn.send(content: line, completion: .contentProcessed { _ in })
                        }
                    }
                }
            }
        }
        conn.start(queue: netQueue)
    }

    nonisolated private func startStreamReceiveLoop(conn: NWConnection, curEpoch: Int) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 262144) { [weak self] data, _, isComplete, error in
            guard let self = self else { return }
            if let data = data, !data.isEmpty {
                Task { @MainActor [weak self] in
                    guard let self = self, curEpoch == self.epoch else { return }
                    self.streamBuffer.append(data)
                    self.drainStreamBuffer()
                }
            }
            if error != nil || isComplete {
                Task { @MainActor [weak self] in
                    guard let self = self, curEpoch == self.epoch else { return }
                    self.streamHandshakeDone = false
                    self.streamConn = nil
                }
                return
            }
            self.netQueue.async {
                self.startStreamReceiveLoop(conn: conn, curEpoch: curEpoch)
            }
        }
    }

    private func drainStreamBuffer() {
        if !streamHandshakeDone {
            guard let nl = streamBuffer.firstIndex(of: 0x0A) else { return }
            let lineData = Data(streamBuffer[streamBuffer.startIndex..<nl])
            streamBuffer.removeSubrange(streamBuffer.startIndex...nl)
            if let json = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
               (json["ok"] as? Bool) == true {
                streamHandshakeDone = true
                if isMonitoring {
                    sendMonitorStartControl()
                }
            } else {
                stopMonitor()
                return
            }
        }

        // 解析 20 字节 'HSBF' 二进制头 + JPEG Payload
        while streamBuffer.count >= 20 {
            let s = streamBuffer.startIndex
            guard streamBuffer[s] == 0x48,
                  streamBuffer[s + 1] == 0x53,
                  streamBuffer[s + 2] == 0x42,
                  streamBuffer[s + 3] == 0x46 else {
                // 帧同步保护
                streamBuffer.removeFirst()
                continue
            }

            let width = (Int(streamBuffer[s + 8]) << 8) | Int(streamBuffer[s + 9])
            let height = (Int(streamBuffer[s + 10]) << 8) | Int(streamBuffer[s + 11])
            let payloadLen = (Int(streamBuffer[s + 12]) << 24)
                | (Int(streamBuffer[s + 13]) << 16)
                | (Int(streamBuffer[s + 14]) << 8)
                | Int(streamBuffer[s + 15])

            guard payloadLen > 0 && payloadLen < 8 * 1024 * 1024 else {
                streamBuffer.removeFirst(4)
                continue
            }
            guard streamBuffer.count >= 20 + payloadLen else {
                break
            }

            let payloadStart = s + 20
            let payloadEnd = payloadStart + payloadLen
            let jpegData = Data(streamBuffer[payloadStart..<payloadEnd])
            streamBuffer.removeSubrange(s..<payloadEnd)

            if let img = UIImage(data: jpegData) {
                currentMonitorImage = img
                currentMonitorResolution = "\(width)×\(height)"
                fpsFrameCounter += 1
                let now = Date()
                let elapsed = now.timeIntervalSince(fpsLastTick)
                if elapsed >= 1.0 {
                    measuredMonitorFPS = Int((Double(fpsFrameCounter) / elapsed).rounded())
                    fpsFrameCounter = 0
                    fpsLastTick = now
                }
            }
        }
    }
}
