//
//  HSBAppleTVDiscovery.swift
//  HSBWatchCompanion
//
//  基于 Apple TV 局域网 Bonjour 发现与过滤架构。
//  支持 _companion-link._tcp、_airplay._tcp 与 _thltv._tcp 多通道并发扫描、TXT 记录解析与端口敲门唤醒。
//

import Foundation
import Network
import os.log
import Darwin

private let log = Logger(subsystem: "com.never88gone.thlbrowserios", category: "AppleTVDiscovery")

/// 发现的局域网大屏与 Apple TV 设备模型 (兼容 Objective-C 与 Swift)
@objc public final class HSBDiscoveredAppleTV: NSObject {
    @objc public let id: String
    @objc public let name: String
    @objc public let host: String
    @objc public let port: UInt16
    @objc public let modelName: String?
    @objc public let isNativeAppleTV: Bool
    @objc public let isBrowserApp: Bool
    @objc public let isNativeAndroidTV: Bool
    @objc public let androidRemotePort: UInt16
    @objc public let isDesktopHost: Bool
    @objc public let desktopOS: String?
    @objc public let desktopPort: UInt16
    @objc public let desktopStreamPort: UInt16
    @objc public let desktopHostId: String?
    @objc public let desktopCertFingerprint: String?
    @objc public let rawEndpoint: nw_endpoint_t?
    
    @objc public init(
        id: String,
        name: String,
        host: String,
        port: UInt16,
        modelName: String?,
        isNativeAppleTV: Bool,
        isBrowserApp: Bool,
        isNativeAndroidTV: Bool = false,
        androidRemotePort: UInt16 = 0,
        isDesktopHost: Bool = false,
        desktopOS: String? = nil,
        desktopPort: UInt16 = 0,
        desktopStreamPort: UInt16 = 0,
        desktopHostId: String? = nil,
        desktopCertFingerprint: String? = nil,
        rawEndpoint: nw_endpoint_t? = nil
    ) {
        self.id = id
        self.name = name
        self.host = host
        self.port = port
        self.modelName = modelName
        self.isNativeAppleTV = isNativeAppleTV
        self.isBrowserApp = isBrowserApp
        self.isNativeAndroidTV = isNativeAndroidTV
        self.androidRemotePort = androidRemotePort
        self.isDesktopHost = isDesktopHost
        self.desktopOS = desktopOS
        self.desktopPort = desktopPort
        self.desktopStreamPort = desktopStreamPort
        self.desktopHostId = desktopHostId
        self.desktopCertFingerprint = desktopCertFingerprint
        self.rawEndpoint = rawEndpoint
        super.init()
    }
    
    @objc public var isDualMode: Bool {
        return (isNativeAppleTV || isNativeAndroidTV) && isBrowserApp
    }
    
    @objc public var isAndroidTV: Bool {
        if isDesktopHost {
            return false
        }
        if isNativeAndroidTV {
            return true
        }
        if isNativeAppleTV {
            return false
        }
        let lowerModel = (modelName ?? "").lowercased()
        let lowerName = name.lowercased()
        return lowerModel.contains("android") || lowerName.contains("android") || isBrowserApp
    }
    
    @objc public var isMacDevice: Bool {
        if isDesktopHost || isNativeAppleTV || isNativeAndroidTV {
            return false
        }
        let lowerModel = (modelName ?? "").lowercased()
        let lowerName = name.lowercased()
        return lowerModel.contains("mac") || lowerName.contains("mac")
    }
    
    @objc public var deviceCategoryIconName: String {
        if isDesktopHost {
            if (desktopOS ?? "").lowercased() == "windows" {
                return "pc"
            }
            let lower = (modelName ?? name).lowercased()
            return lower.contains("book") ? "laptopcomputer" : "desktopcomputer"
        }
        if isAndroidTV {
            return "tv.and.mediabox"
        }
        if isMacDevice {
            let lower = (modelName ?? "").lowercased()
            if lower.contains("book") {
                return "laptopcomputer"
            }
            return "desktopcomputer"
        }
        return "appletv.fill"
    }
    
    @objc public var displaySubtitle: String {
        if isDesktopHost {
            let isWin = (desktopOS ?? "").lowercased() == "windows"
            let label = isWin ? "Windows" : "macOS"
            return "\(label) 桌面宿主就绪 · 遥控 / 触控板 / 控制面板 / 监控器"
        }
        if isNativeAndroidTV && isBrowserApp {
            return "Android TV · 原生系统 & 糖葫芦双模就绪"
        }
        if isNativeAndroidTV {
            if let model = modelName, !model.isEmpty, model != "Android TV" {
                return "Android TV (\(model)) · 系统原生遥控就绪"
            }
            return "Android TV · 系统原生遥控就绪"
        }
        if isAndroidTV {
            return "Android TV · 糖葫芦大屏专属遥控就绪"
        }
        if isMacDevice {
            let trimmedModel = (modelName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedModel.isEmpty && !trimmedModel.lowercased().contains("appletv") {
                return "macOS (\(trimmedModel)) · 原生隔空播放媒体控制"
            }
            return "macOS · 原生隔空播放媒体控制"
        }
        if let model = modelName, !model.isEmpty {
            return "Apple TV (\(model)) · 系统原生硬件就绪"
        }
        return "Apple TV · 系统原生硬件就绪"
    }
}

/// 局域网 Apple TV 自动发现引擎 (原生 Bonjour 发现与过滤架构)
@objc public final class HSBAppleTVDiscovery: NSObject {
    @objc public static let shared = HSBAppleTVDiscovery()
    @objc public static let devicesDidChangeNotification = Notification.Name("HSBAppleTVDiscoveryDevicesDidChangeNotification")
    
    private var companionBrowser: NetServiceBrowser?
    private var androidRemoteBrowser: NetServiceBrowser?
    private var desktopHostBrowser: NetServiceBrowser?
    private var thlTVBrowser: NetServiceBrowser?
    private var thlNWBrowser: NWBrowser?
    private let nwQueue = DispatchQueue(label: "com.never88gone.thlbrowserios.nwdiscovery", qos: .userInitiated)
    
    private enum ServiceKind {
        case companion
        case thlTV
        case androidRemote
        case desktopHost
    }

    private var services: [String: NetService] = [:]
    private var deviceMap: [String: HSBDiscoveredAppleTV] = [:]
    private var serviceDeviceRegistry: [String: (deviceKey: String, kind: ServiceKind)] = [:]
    
    private let discoveryLock = NSRecursiveLock()
    private var observers: [String: ([HSBDiscoveredAppleTV]) -> Void] = [:]
    
    @objc public private(set) var isScanning: Bool = false
    @objc public var discoveredDevices: [HSBDiscoveredAppleTV] {
        discoveryLock.lock()
        defer { discoveryLock.unlock() }
        return Array(deviceMap.values).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
    
    private override init() {
        super.init()
    }
    
    // MARK: - Public Discovery APIs
    
    @objc(startScanningWithOnChange:)
    public func startScanning(onChange: @escaping ([HSBDiscoveredAppleTV]) -> Void) {
        startScanning(observerId: "default", onChange: onChange)
    }
    
    /// 注册独立观察者 ID 并按需启动硬件发现，避免多个模块互相覆盖回调或重复清空已有扫描成果
    public func startScanning(observerId: String, onChange: @escaping ([HSBDiscoveredAppleTV]) -> Void) {
        discoveryLock.lock()
        observers[observerId] = onChange
        let alreadyRunning = isScanning && companionBrowser != nil && androidRemoteBrowser != nil && desktopHostBrowser != nil && thlNWBrowser != nil
        let snapshot = Array(deviceMap.values).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        if !alreadyRunning {
            isScanning = true
        }
        discoveryLock.unlock()
        
        if alreadyRunning {
            DispatchQueue.main.async {
                onChange(snapshot)
            }
            return
        }
        
        beginBrowsingServices(clearExisting: true)
    }
    
    private func beginBrowsingServices(clearExisting: Bool) {
        companionBrowser?.stop()
        companionBrowser = nil
        androidRemoteBrowser?.stop()
        androidRemoteBrowser = nil
        desktopHostBrowser?.stop()
        desktopHostBrowser = nil
        thlNWBrowser?.cancel()
        thlNWBrowser = nil
        thlTVBrowser?.stop()
        thlTVBrowser = nil
        
        if clearExisting {
            discoveryLock.lock()
            deviceMap.removeAll()
            services.removeAll()
            serviceDeviceRegistry.removeAll()
            discoveryLock.unlock()
        }
        
        log.info("Starting TV & Desktop Bonjour discovery (_companion-link, _androidtvremote2, _hsbdesktop & _thltv)...")
        
        // 1. 扫描 糖葫芦大屏 (Android TV 及大屏浏览器专属 Bonjour 通道) - 使用现代 Network.framework NWBrowser
        startThlNWBrowser()
        
        let startOnMain = {
            // 2. 扫描 Apple TV 与 Mac 硬件 Companion Link 协议通道
            let cBrowser = NetServiceBrowser()
            cBrowser.delegate = self
            cBrowser.schedule(in: .main, forMode: .common)
            cBrowser.searchForServices(ofType: "_companion-link._tcp.", inDomain: "local.")
            self.companionBrowser = cBrowser
            
            // 3. 扫描纯原生 Android TV / Google TV 系统遥控服务 (_androidtvremote2._tcp)
            let aBrowser = NetServiceBrowser()
            aBrowser.delegate = self
            aBrowser.schedule(in: .main, forMode: .common)
            aBrowser.searchForServices(ofType: "_androidtvremote2._tcp.", inDomain: "local.")
            self.androidRemoteBrowser = aBrowser

            // 4. 扫描 Windows / macOS 糖葫芦桌面宿主 (_hsbdesktop._tcp)
            let dBrowser = NetServiceBrowser()
            dBrowser.delegate = self
            dBrowser.schedule(in: .main, forMode: .common)
            dBrowser.searchForServices(ofType: "_hsbdesktop._tcp.", inDomain: "local.")
            self.desktopHostBrowser = dBrowser
        }
        
        if Thread.isMainThread {
            startOnMain()
        } else {
            DispatchQueue.main.async(execute: startOnMain)
        }
    }
    
    // MARK: - Modern Network.framework Discovery for Android TV & Web Screen
    
    private func startThlNWBrowser() {
        let descriptor = NWBrowser.Descriptor.bonjour(type: "_thltv._tcp", domain: nil)
        let parameters = NWParameters()
        parameters.includePeerToPeer = true
        parameters.prohibitedInterfaceTypes = [.cellular]
        
        let nwBrowser = NWBrowser(for: descriptor, using: parameters)
        nwBrowser.browseResultsChangedHandler = { [weak self] (results, changes) in
            self?.handleNWBrowserResults(results: results, changes: changes)
        }
        nwBrowser.stateUpdateHandler = { state in
            NSLog("[NWBrowser_THL] State changed: %@", "\(state)")
        }
        nwBrowser.start(queue: nwQueue)
        self.thlNWBrowser = nwBrowser
        
        // 主动探活本地开发与模拟器设备，保障本地 Android TV 模拟器 100% 出现并可直接遥控
        probeLocalCandidates()
    }
    
    private func probeLocalCandidates() {
        #if targetEnvironment(simulator)
        let localHosts = ["10.0.2.15", "127.0.0.1"]
        let port: UInt16 = 56789
        for host in localHosts {
            Self.probeTCPConnection(host: host, port: port, timeout: 0.6) { [weak self] isOnline in
                guard let self = self, isOnline else { return }
                let cleanName = "糖葫芦TV"
                let cEndpoint = nw_endpoint_create_host(host, "\(port)")
                let device = HSBDiscoveredAppleTV(
                    id: "Local_\(cleanName)",
                    name: cleanName,
                    host: host,
                    port: port,
                    modelName: "Android TV",
                    isNativeAppleTV: false,
                    isBrowserApp: true,
                    rawEndpoint: cEndpoint
                )
                self.discoveryLock.lock()
                if self.deviceMap[cleanName] == nil {
                    self.deviceMap[cleanName] = device
                    self.serviceDeviceRegistry["local_\(host)"] = (deviceKey: cleanName, kind: .thlTV)
                }
                self.discoveryLock.unlock()
                NSLog("[LocalProbe_THL] Active local Android TV found at %@:%d", host, port)
                self.notifyChange()
            }
        }
        #endif
    }
    
    private func handleNWBrowserResults(results: Set<NWBrowser.Result>, changes: Set<NWBrowser.Result.Change>) {
        for change in changes {
            if case let .removed(res) = change {
                if case let .service(name, type, _, _) = res.endpoint {
                    let cleanName = Self.normalizedServiceBaseName(name)
                    let serviceKey = "nw:\(name).\(type)"
                    handleServiceRemoved(serviceKey: serviceKey, fallbackBaseName: cleanName)
                }
            }
        }
        
        for result in results {
            guard case let .service(name, type, _, _) = result.endpoint else { continue }
            let cleanName = Self.normalizedServiceBaseName(name)
            let serviceKey = "nw:\(name).\(type)"
            
            var txtDict: [String: String] = [:]
            if case let .bonjour(txtRecord) = result.metadata {
                txtDict = txtRecord.dictionary
            }
            
            let candidateIP = txtDict["ip"] ?? txtDict["host"]
            let portStr = txtDict["port"] ?? "56789"
            let port = UInt16(portStr) ?? 56789
            let model = txtDict["model"] ?? (txtDict["deviceType"] == "android_tv" ? "Android TV" : "TV")
            let txtDeviceId = txtDict["id"]?.trimmingCharacters(in: .whitespacesAndNewlines)
            
            probeAndRegisterNWDevice(
                endpoint: result.endpoint,
                serviceKey: serviceKey,
                cleanName: cleanName,
                candidateIP: candidateIP,
                port: port,
                modelName: model,
                preferredId: (txtDeviceId?.isEmpty == false) ? txtDeviceId : nil
            )
        }
    }
    
    private func probeAndRegisterNWDevice(
        endpoint: NWEndpoint,
        serviceKey: String,
        cleanName: String,
        candidateIP: String?,
        port: UInt16,
        modelName: String,
        preferredId: String? = nil
    ) {
        let probe = NWConnection(to: endpoint, using: .tcp)
        let queue = DispatchQueue(label: "com.tanghulu.nwprobe.\(cleanName)", qos: .userInitiated)
        let lock = NSLock()
        var completed = false
        
        let finish = { [weak self] (success: Bool, resolvedHost: String?) in
            lock.lock()
            guard !completed else {
                lock.unlock()
                return
            }
            completed = true
            lock.unlock()
            
            let extractedHost = success ? Self.extractRemoteIPAddress(from: probe) : nil
            probe.cancel()
            
            guard let self = self, success else { return }
            let finalHost = extractedHost ?? resolvedHost ?? candidateIP
            guard let validHost = finalHost?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !validHost.isEmpty,
                  Self.isAcceptableDiscoveredHost(validHost) else {
                NSLog("[NWBrowser_THL] Skipped device %@: no usable LAN host resolved (candidate=%@)", cleanName, candidateIP ?? "nil")
                return
            }
            
            var bonjourEndpoint: nw_endpoint_t? = nil
            if !Self.isNumericIPv4(validHost),
               case let .service(svcName, svcType, svcDomain, _) = endpoint {
                bonjourEndpoint = nw_endpoint_create_bonjour_service(svcName, svcType, svcDomain)
            }
            
            self.upsertAndroidDevice(
                cleanName: cleanName,
                host: validHost,
                browserPort: port,
                androidRemotePort: nil,
                modelName: modelName,
                serviceKey: serviceKey,
                preferredRawEndpoint: bonjourEndpoint,
                preferredId: preferredId
            )
            
            NSLog("[NWBrowser_THL] Successfully discovered & probed Android TV: %@ at %@:%d", cleanName, validHost, port)
        }
        
        probe.stateUpdateHandler = { state in
            switch state {
            case .ready:
                finish(true, candidateIP)
            case .failed, .cancelled:
                if let ip = candidateIP?.trimmingCharacters(in: .whitespacesAndNewlines), !ip.isEmpty {
                    Self.probeTCPConnection(host: ip, port: port, timeout: 0.8) { ok in
                        if ok {
                            finish(true, ip)
                        } else {
                            #if targetEnvironment(simulator)
                            // 仅模拟器调试降级尝试 127.0.0.1 探活（应对本地 adb forward 调试场景）
                            Self.probeTCPConnection(host: "127.0.0.1", port: port, timeout: 0.5) { localOk in
                                finish(localOk, localOk ? "127.0.0.1" : nil)
                            }
                            #else
                            finish(false, nil)
                            #endif
                        }
                    }
                } else {
                    finish(false, nil)
                }
            default:
                break
            }
        }
        
        probe.start(queue: queue)
        queue.asyncAfter(deadline: .now() + 1.2) {
            finish(false, nil)
        }
    }
    
    @objc public func refresh() {
        discoveryLock.lock()
        let activeServices = Array(services.values)
        isScanning = true
        deviceMap.removeAll()
        discoveryLock.unlock()
        notifyChange()
        
        for service in activeServices {
            service.resolve(withTimeout: 5.0)
        }
        
        beginBrowsingServices(clearExisting: true)
    }
    
    public func removeObserver(observerId: String) {
        discoveryLock.lock()
        observers.removeValue(forKey: observerId)
        discoveryLock.unlock()
    }
    
    @objc public func stopScanning() {
        companionBrowser?.stop()
        companionBrowser = nil
        androidRemoteBrowser?.stop()
        androidRemoteBrowser = nil
        desktopHostBrowser?.stop()
        desktopHostBrowser = nil
        thlNWBrowser?.cancel()
        thlNWBrowser = nil
        thlTVBrowser?.stop()
        thlTVBrowser = nil
        
        discoveryLock.lock()
        isScanning = false
        discoveryLock.unlock()
        
        log.info("TV & Hardware Bonjour discovery stopped.")
    }
    
    /// 使用标准 TCP 参数（非空协议栈）快速非阻塞探测指定主机端口连通性
    public static func probeTCPConnection(
        host: String,
        port: UInt16,
        timeout: TimeInterval,
        completion: @escaping (Bool) -> Void
    ) {
        guard let nwPort = NWEndpoint.Port(rawValue: port) else {
            completion(false)
            return
        }
        let conn = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: .tcp)
        let probeQueue = DispatchQueue(label: "com.tanghulu.tcp.probe.\(host).\(port)", qos: .userInitiated)
        let lock = NSLock()
        var finished = false

        let done: (Bool) -> Void = { success in
            lock.lock()
            let shouldComplete = !finished
            if shouldComplete {
                finished = true
            }
            lock.unlock()
            guard shouldComplete else { return }
            conn.cancel()
            completion(success)
        }

        conn.stateUpdateHandler = { state in
            switch state {
            case .ready:
                done(true)
            case .failed, .cancelled:
                done(false)
            default:
                break
            }
        }
        conn.start(queue: probeQueue)
        probeQueue.asyncAfter(deadline: .now() + timeout) {
            done(false)
        }
    }
    
    // MARK: - Port Knocking Wakeup (深度休眠唤醒)
    
    /// 向 Apple TV 的常用唤醒端口发起短暂 TCP 握手，触发局域网 Sleep Proxy 唤醒
    @objc public func wakeDevice(host: String, completion: ((Bool) -> Void)? = nil) {
        let knockPorts: [UInt16] = [3689, 7000, 49152, 49153]
        let group = DispatchGroup()
        let lock = NSLock()
        var atLeastOne = false
        
        for port in knockPorts {
            group.enter()
            Self.probeTCPConnection(host: host, port: port, timeout: 0.5) { success in
                if success {
                    lock.lock()
                    atLeastOne = true
                    lock.unlock()
                }
                group.leave()
            }
        }
        
        group.notify(queue: .main) {
            completion?(atLeastOne)
        }
    }
    
    // MARK: - Internal Resolution & Filtering (核心过滤算法)
    
    // MARK: - Host & Service Name Helpers

    public static func normalizedServiceBaseName(_ rawName: String) -> String {
        var clean = rawName
        if let range = clean.range(of: " (") {
            clean = String(clean[..<range.lowerBound])
        }
        return clean.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func extractRemoteIPAddress(from connection: NWConnection) -> String? {
        guard let remote = connection.currentPath?.remoteEndpoint else { return nil }
        if case let .hostPort(host, _) = remote {
            switch host {
            case .ipv4(let addr):
                return stripZoneSuffix("\(addr)")
            case .ipv6(let addr):
                return stripZoneSuffix("\(addr)")
            case .name(let name, _):
                let clean = stripZoneSuffix(name)
                return clean.isEmpty ? nil : clean
            @unknown default:
                return nil
            }
        }
        return nil
    }

    private static func stripZoneSuffix(_ host: String) -> String {
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        if let pct = trimmed.firstIndex(of: "%") {
            return String(trimmed[..<pct])
        }
        return trimmed
    }

    public static func isAcceptableDiscoveredHost(_ host: String) -> Bool {
        let clean = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, clean != "0.0.0.0", clean != "::" else { return false }
        #if !targetEnvironment(simulator)
        if clean == "10.0.2.15" || clean == "127.0.0.1" || clean == "::1" {
            return false
        }
        #endif
        return true
    }

    public static func isNumericIPv4(_ host: String) -> Bool {
        var addr = in_addr()
        return inet_pton(AF_INET, host, &addr) == 1
    }

    fileprivate func processResolved(_ service: NetService) {
        let serviceType = service.type
        let serviceName = service.name
        let serviceKey = "\(serviceName).\(serviceType)"
        NSLog("[BONJOUR_TRACE] didResolve name=%@, type=%@", serviceName, serviceType)
        
        let isCompanion = serviceType.contains("_companion-link")
        let isThlTV = serviceType.contains("_thltv")
        let isAndroidRemote = serviceType.contains("_androidtvremote2")
        let isDesktopHostSvc = serviceType.contains("_hsbdesktop")
        
        // 核心原生架构：支持 Apple TV 物理硬件 (_companion-link)、原生 Android TV (_androidtvremote2)、桌面宿主 (_hsbdesktop) 与 糖葫芦大屏 (_thltv)
        guard isCompanion || isThlTV || isAndroidRemote || isDesktopHostSvc else {
            return
        }
        
        let cleanName = Self.normalizedServiceBaseName(serviceName)
        
        var props: [String: String] = [:]
        if let txtData = service.txtRecordData(), !txtData.isEmpty {
            let txtDict = NetService.dictionary(fromTXTRecord: txtData)
            for (key, value) in txtDict {
                if let str = String(data: value, encoding: .utf8) {
                    props[key] = str
                }
            }
        }
        
        // 处理主机名与端口：优先从 Bonjour 解析出的 sockaddr 数据中提取真实 IPv4 数字地址，避免 mDNS 寻址失败
        var bestIPv4: String? = nil
        var fallbackIPv4: String? = nil
        if let addresses = service.addresses {
            for addrData in addresses {
                addrData.withUnsafeBytes { rawPtr in
                    guard let sa = rawPtr.baseAddress?.assumingMemoryBound(to: sockaddr.self) else { return }
                    if sa.pointee.sa_family == sa_family_t(AF_INET) {
                        let sin = rawPtr.baseAddress!.assumingMemoryBound(to: sockaddr_in.self)
                        var ipBuf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                        var sinAddr = sin.pointee.sin_addr
                        if inet_ntop(AF_INET, &sinAddr, &ipBuf, socklen_t(INET_ADDRSTRLEN)) != nil {
                            let ip = String(cString: ipBuf)
                            if ip.starts(with: "192.168.") || ip.starts(with: "10.") || ip.starts(with: "172.") {
                                bestIPv4 = ip
                            } else if !ip.starts(with: "198.18.") && !ip.starts(with: "169.254.") && !ip.starts(with: "127.") {
                                if bestIPv4 == nil { bestIPv4 = ip }
                            } else {
                                if fallbackIPv4 == nil { fallbackIPv4 = ip }
                            }
                        }
                    }
                }
            }
        }
        let resolvedIPv4 = bestIPv4 ?? fallbackIPv4
        
        var host = resolvedIPv4 ?? service.hostName ?? "\(serviceName).local"
        if host.hasSuffix(".") {
            host = String(host.dropLast())
        }
        // 若 host 包含中文或空格，安全过滤以确保 URLComponents 可用
        if host.contains(" ") || host.range(of: "\\p{Han}", options: .regularExpression) != nil {
            if let hn = service.hostName, !hn.isEmpty {
                host = hn.hasSuffix(".") ? String(hn.dropLast()) : hn
            }
        }
        
        // 分支 1：如果是 糖葫芦大屏 (_thltv)
        if isThlTV {
            let port = service.port > 0 ? UInt16(service.port) : 56789
            let model = props["model"] ?? (props["deviceType"] == "android_tv" ? "Android TV" : "TV")
            let txtDeviceId = props["id"]?.trimmingCharacters(in: .whitespacesAndNewlines)
            
            // 真实物理探活：只有端口 56789 真实处于监听并可握手状态的大屏，才允许展示给用户，杜绝假设备与幽灵设备
            Self.probeTCPConnection(host: host, port: port, timeout: 0.8) { [weak self] isReachable in
                guard let self = self else { return }
                guard isReachable else {
                    NSLog("[BONJOUR_TRACE] Filtered out unreachable TV: %@ at %@:%d", cleanName, host, port)
                    self.discoveryLock.lock()
                    let removed = self.deviceMap.removeValue(forKey: (txtDeviceId?.isEmpty == false) ? txtDeviceId! : cleanName) != nil
                    self.discoveryLock.unlock()
                    if removed {
                        self.notifyChange()
                    }
                    return
                }
                
                self.upsertAndroidDevice(
                    cleanName: cleanName,
                    host: host,
                    browserPort: port,
                    androidRemotePort: nil,
                    modelName: model,
                    serviceKey: serviceKey,
                    preferredId: (txtDeviceId?.isEmpty == false) ? txtDeviceId : nil
                )
            }
            return
        }
        
        // 分支 1B：如果是纯原生 Android TV / Google TV 系统服务 (_androidtvremote2._tcp)
        if isAndroidRemote {
            let port = service.port > 0 ? UInt16(service.port) : HSBRemoteConstants.androidTVDefaultPort
            let model = props["md"] ?? props["model"] ?? "Android TV"
            
            // 真实物理探活 6466 控制端口，确保该 Android TV 当前确实在线可连
            Self.probeTCPConnection(host: host, port: port, timeout: 0.8) { [weak self] isReachable in
                guard let self = self else { return }
                guard isReachable else {
                    NSLog("[BONJOUR_TRACE] Filtered out unreachable Native Android TV: %@ at %@:%d", cleanName, host, port)
                    return
                }
                
                NSLog("[BONJOUR_TRACE] Discovered Native Android TV: %@ at %@:%d (model=%@)", cleanName, host, port, model)
                self.upsertAndroidDevice(
                    cleanName: cleanName,
                    host: host,
                    browserPort: nil,
                    androidRemotePort: port,
                    modelName: model,
                    serviceKey: serviceKey
                )
            }
            return
        }
        
        // 分支 1C：如果是糖葫芦跨平台桌面宿主 (Windows / macOS: _hsbdesktop._tcp)
        if isDesktopHostSvc {
            let port = service.port > 0 ? UInt16(service.port) : HSBRemoteConstants.desktopDefaultControlPort
            let sPort = UInt16(props["streamPort"] ?? "") ?? HSBRemoteConstants.desktopDefaultStreamPort
            let osName = (props["os"] ?? "desktop").lowercased()
            let hostId = props["hostId"]
            let fp = props["fp"]
            let friendlyName = (props["name"]?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                ? props["name"]!
                : cleanName
            
            Self.probeTCPConnection(host: host, port: port, timeout: 0.9) { [weak self] isReachable in
                guard let self = self else { return }
                guard isReachable else {
                    NSLog("[BONJOUR_TRACE] Filtered out unreachable Desktop Host: %@ at %@:%d", friendlyName, host, port)
                    return
                }
                NSLog("[BONJOUR_TRACE] Discovered Desktop Host (%@): %@ at %@:%d (streamPort=%d)", osName, friendlyName, host, port, sPort)
                self.upsertDesktopHostDevice(
                    cleanName: friendlyName,
                    host: host,
                    controlPort: port,
                    streamPort: sPort,
                    osName: osName,
                    hostId: hostId,
                    certFingerprint: fp,
                    serviceKey: serviceKey
                )
            }
            return
        }
        
        // 分支 2：如果是 Apple TV 或 Mac 隔空播放设备 (_companion-link)
        let rawModelName = props["rpMd"] ?? props["model"]
        let flagStr = props["rpFl"] ?? "0x0"
        let flags = UInt64(flagStr.replacingOccurrences(of: "0x", with: ""), radix: 16) ?? 0
        
        log.info("Resolved Companion: \(serviceName) model=\(rawModelName ?? "nil") flags=0x\(String(flags, radix: 16))")
        NSLog("[BONJOUR_TRACE] Companion flags=0x%llx, model=%@ for %@", flags, rawModelName ?? "nil", serviceName)
        
        let isDeviceMac: Bool = {
            let lowerM = (rawModelName ?? "").lowercased()
            let lowerN = cleanName.lowercased()
            return lowerM.contains("mac") || lowerN.contains("mac")
        }()
        let isAppleTV = !isDeviceMac && ((flags & 0x4000 != 0) || (rawModelName != nil && rawModelName!.contains("AppleTV")))
        
        guard isAppleTV || isDeviceMac else {
            discoveryLock.lock()
            deviceMap.removeValue(forKey: cleanName)
            serviceDeviceRegistry.removeValue(forKey: serviceKey)
            discoveryLock.unlock()
            notifyChange()
            log.info("Filtered out unsupported companion device: \(serviceName)")
            NSLog("[BONJOUR_TRACE] Filtered out unsupported: %@", serviceName)
            return
        }
        
        // Mac 上常有副服务把 rpMd 报为 AppleTV14,1，若已判定为 Mac 则过滤失真的 AppleTV 型号名
        let sanitizedModelName: String? = {
            guard let m = rawModelName, !m.isEmpty else { return isDeviceMac ? "Mac" : nil }
            if isDeviceMac && m.lowercased().contains("appletv") {
                return "Mac"
            }
            return m
        }()
        
        let port = service.port > 0 ? UInt16(service.port) : 49152
        
        NSLog("[ATV_CONNECT] Bonjour resolved: %@ -> host=%@ (IPv4=%@, hostName=%@), port=%d (raw=%d), addrs=%d",
              cleanName, host, resolvedIPv4 ?? "nil", service.hostName ?? "nil", Int(port), Int(service.port), service.addresses?.count ?? 0)
        
        discoveryLock.lock()
        defer { discoveryLock.unlock() }
        
        // 若同一台 Mac 已存在桌面宿主卡片，不降级覆盖，保留更强的桌面宿主身份
        if isDeviceMac, let existing = deviceMap.values.first(where: { $0.isDesktopHost && ($0.host == host || $0.name.caseInsensitiveCompare(cleanName) == .orderedSame) }) {
            NSLog("[BONJOUR_TRACE] Keeping upgraded Desktop Host card for Mac %@ (%@)", existing.name, host)
            return
        }
        
        // 多实例 companion 合并：已有有效内网 IPv4 时不让退化为 .local 的次实例覆盖
        if let existing = deviceMap[cleanName],
           Self.isNumericIPv4(existing.host),
           !Self.isNumericIPv4(host) {
            serviceDeviceRegistry[serviceKey] = (deviceKey: cleanName, kind: .companion)
            return
        }
        
        let endpoint = nw_endpoint_create_host(host, "\(port)")
        
        let device = HSBDiscoveredAppleTV(
            id: cleanName,
            name: cleanName,
            host: host,
            port: port,
            modelName: sanitizedModelName,
            isNativeAppleTV: !isDeviceMac,
            isBrowserApp: false,
            rawEndpoint: endpoint
        )
        
        deviceMap[cleanName] = device
        serviceDeviceRegistry[serviceKey] = (deviceKey: cleanName, kind: .companion)
        notifyChange()
    }
    
    /// 统一注册或升级同一台 Mac/Windows 为完整桌面宿主设备 (去重掉降级的 Mac AirPlay 卡片)
    func upsertDesktopHostDevice(
        cleanName: String,
        host: String,
        controlPort: UInt16,
        streamPort: UInt16,
        osName: String,
        hostId: String?,
        certFingerprint: String?,
        serviceKey: String? = nil
    ) {
        discoveryLock.lock()
        let keyId = (hostId?.isEmpty == false) ? "desktop_\(hostId!)" : "desktop_\(cleanName)"
        let duplicateKeys = deviceMap.compactMap { key, dev -> String? in
            if !dev.isDesktopHost && dev.isMacDevice && (dev.host == host || dev.name.caseInsensitiveCompare(cleanName) == .orderedSame) {
                return key
            }
            return nil
        }
        for k in duplicateKeys {
            deviceMap.removeValue(forKey: k)
        }
        
        let endpoint = nw_endpoint_create_host(host, "\(controlPort)")
        let device = HSBDiscoveredAppleTV(
            id: keyId,
            name: cleanName,
            host: host,
            port: controlPort,
            modelName: osName == "windows" ? "Windows PC" : "Mac Desktop",
            isNativeAppleTV: false,
            isBrowserApp: false,
            isNativeAndroidTV: false,
            androidRemotePort: 0,
            isDesktopHost: true,
            desktopOS: osName,
            desktopPort: controlPort,
            desktopStreamPort: streamPort,
            desktopHostId: hostId,
            desktopCertFingerprint: certFingerprint,
            rawEndpoint: endpoint
        )
        deviceMap[keyId] = device
        if let sk = serviceKey {
            serviceDeviceRegistry[sk] = (deviceKey: keyId, kind: .desktopHost)
        }
        discoveryLock.unlock()
        notifyChange()
    }
    
    /// 统一注册或聚合同一 Android TV 上的糖葫芦大屏服务 (_thltv) 与系统原生遥控服务 (_androidtvremote2)
    func upsertAndroidDevice(
        cleanName: String,
        host: String,
        browserPort: UInt16?,
        androidRemotePort: UInt16?,
        modelName: String,
        serviceKey: String? = nil,
        preferredRawEndpoint: nw_endpoint_t? = nil,
        preferredId: String? = nil
    ) {
        discoveryLock.lock()
        let existingPair = deviceMap.first { key, dev in
            guard !dev.isMacDevice && !dev.isNativeAppleTV && !dev.isDesktopHost else { return false }
            if let pid = preferredId, !pid.isEmpty, dev.id == pid { return true }
            if !host.isEmpty && dev.host == host { return true }
            // 仅当未提供不同 IP 时才按名称回退匹配，避免两台不同 IP 的 "糖葫芦TV" 被误合并
            return host.isEmpty && key == cleanName
        }
        
        var finalName = cleanName
        var finalId = (preferredId?.isEmpty == false) ? preferredId! : cleanName
        var finalModel = modelName
        var finalBrowserPort = browserPort
        var finalAndroidPort = androidRemotePort
        var oldKeyToRemove: String? = nil
        
        if let (oldKey, existing) = existingPair {
            oldKeyToRemove = oldKey
            if (preferredId == nil || preferredId?.isEmpty == true) && !existing.id.isEmpty {
                finalId = existing.id
            }
            if existing.isBrowserApp && finalBrowserPort == nil {
                finalBrowserPort = existing.port > 0 ? existing.port : HSBRemoteConstants.screenDefaultPort
            }
            if existing.isNativeAndroidTV && finalAndroidPort == nil {
                finalAndroidPort = existing.androidRemotePort > 0 ? existing.androidRemotePort : HSBRemoteConstants.androidTVDefaultPort
            }
            // 原生硬件广播的名称通常比 "糖葫芦TV" 更具辨识度（如客厅小米电视、SONY BRAVIA）
            if androidRemotePort == nil && existing.isNativeAndroidTV && existing.name != "糖葫芦TV" {
                finalName = existing.name
            } else if cleanName == "糖葫芦TV" && existing.name != "糖葫芦TV" {
                finalName = existing.name
            }
            if let existingModel = existing.modelName, !existingModel.isEmpty, existingModel != "Android TV" {
                finalModel = existingModel
            }
        }
        
        let targetKey = (preferredId?.isEmpty == false) ? preferredId! : finalId
        if let oldKey = oldKeyToRemove, oldKey != targetKey {
            deviceMap.removeValue(forKey: oldKey)
            for (sk, entry) in serviceDeviceRegistry where entry.deviceKey == oldKey {
                serviceDeviceRegistry[sk] = (deviceKey: targetKey, kind: entry.kind)
            }
        }
        
        let hasBrowser = finalBrowserPort != nil
        let hasNativeAndroid = finalAndroidPort != nil
        let primaryPort = finalBrowserPort ?? finalAndroidPort ?? HSBRemoteConstants.androidTVDefaultPort
        let endpoint = preferredRawEndpoint ?? nw_endpoint_create_host(host, "\(primaryPort)")
        
        let merged = HSBDiscoveredAppleTV(
            id: finalId,
            name: finalName,
            host: host,
            port: primaryPort,
            modelName: finalModel,
            isNativeAppleTV: false,
            isBrowserApp: hasBrowser,
            isNativeAndroidTV: hasNativeAndroid,
            androidRemotePort: finalAndroidPort ?? 0,
            rawEndpoint: endpoint
        )
        deviceMap[targetKey] = merged
        if let sk = serviceKey {
            let kind: ServiceKind = (androidRemotePort != nil) ? .androidRemote : .thlTV
            serviceDeviceRegistry[sk] = (deviceKey: targetKey, kind: kind)
        }
        discoveryLock.unlock()
        notifyChange()
    }

    /// 精确处理服务下线事件：根据 serviceDeviceRegistry 追踪映射移除或降级能力，避免幽灵设备残留
    func handleServiceRemoved(serviceKey: String, fallbackBaseName: String) {
        discoveryLock.lock()
        var didModify = false
        if let removedEntry = serviceDeviceRegistry.removeValue(forKey: serviceKey) {
            let deviceKey = removedEntry.deviceKey
            let remainingKinds = serviceDeviceRegistry.values
                .filter { $0.deviceKey == deviceKey }
                .map { $0.kind }
            
            if remainingKinds.isEmpty {
                didModify = (deviceMap.removeValue(forKey: deviceKey) != nil)
            } else if let existing = deviceMap[deviceKey], !existing.isDesktopHost && !existing.isNativeAppleTV && !existing.isMacDevice {
                let stillHasBrowser = remainingKinds.contains(.thlTV)
                let stillHasAndroid = remainingKinds.contains(.androidRemote)
                if existing.isBrowserApp != stillHasBrowser || existing.isNativeAndroidTV != stillHasAndroid {
                    let downgraded = HSBDiscoveredAppleTV(
                        id: existing.id,
                        name: existing.name,
                        host: existing.host,
                        port: stillHasBrowser ? existing.port : existing.androidRemotePort,
                        modelName: existing.modelName,
                        isNativeAppleTV: false,
                        isBrowserApp: stillHasBrowser,
                        isNativeAndroidTV: stillHasAndroid,
                        androidRemotePort: stillHasAndroid ? existing.androidRemotePort : 0,
                        rawEndpoint: existing.rawEndpoint
                    )
                    deviceMap[deviceKey] = downgraded
                    didModify = true
                }
            }
        } else {
            let remainingForName = services.values.filter {
                Self.normalizedServiceBaseName($0.name) == fallbackBaseName
            }
            if remainingForName.isEmpty {
                if deviceMap.removeValue(forKey: fallbackBaseName) != nil {
                    didModify = true
                }
                let fallbackDesktopKey = "desktop_\(fallbackBaseName)"
                if deviceMap.removeValue(forKey: fallbackDesktopKey) != nil {
                    didModify = true
                }
            }
        }
        discoveryLock.unlock()
        
        if didModify {
            notifyChange()
        }
    }
    
    fileprivate func notifyChange() {
        discoveryLock.lock()
        let current = Array(deviceMap.values).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        let handlers = Array(observers.values)
        discoveryLock.unlock()
        
        let names = current.map { "\($0.name) (\($0.modelName ?? "nil"))" }.joined(separator: ", ")
        NSLog("[BONJOUR_TRACE] notifyChange: %d devices: %@", current.count, names)
        DispatchQueue.main.async {
            for handler in handlers {
                handler(current)
            }
            NotificationCenter.default.post(name: HSBAppleTVDiscovery.devicesDidChangeNotification, object: current)
        }
    }
}

// MARK: - NetServiceBrowserDelegate & NetServiceDelegate

extension HSBAppleTVDiscovery: NetServiceBrowserDelegate {
    public func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        log.info("Found Bonjour service: \(service.name) (\(service.type))")
        discoveryLock.lock()
        let key = "\(service.name).\(service.type)"
        services[key] = service
        discoveryLock.unlock()
        
        service.delegate = self
        service.schedule(in: .main, forMode: .common)
        service.resolve(withTimeout: 5.0)
    }
    
    public func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        log.info("Removed Bonjour service: \(service.name) (\(service.type))")
        let key = "\(service.name).\(service.type)"
        discoveryLock.lock()
        services.removeValue(forKey: key)
        discoveryLock.unlock()
        
        let cleanName = Self.normalizedServiceBaseName(service.name)
        handleServiceRemoved(serviceKey: key, fallbackBaseName: cleanName)
    }
}

extension HSBAppleTVDiscovery: NetServiceDelegate {
    public func netServiceDidResolveAddress(_ sender: NetService) {
        processResolved(sender)
    }
    
    public func netService(_ sender: NetService, didUpdateTXTRecord data: Data) {
        processResolved(sender)
    }
    
    public func netService(_ sender: NetService, didNotResolve errorDict: [String: NSNumber]) {
        log.warning("Failed to resolve \(sender.name): \(errorDict)")
    }
}
