import AVFoundation
import Flutter
import MediaPlayer
import Network
import Photos
import Speech
import UIKit
import WatchConnectivity

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  let bridge = HSBNativeBridge()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    bridge.recordDeepLink(url.absoluteString)
    return super.application(app, open: url, options: options)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "HSBNativeBridge") {
      bridge.attach(messenger: registrar.messenger())
    }
  }
}

final class HSBNativeBridge: NSObject, WCSessionDelegate {
  private static let methodChannelName = "com.nevergone.hsbremote/native"
  private static let discoveryChannelName = "com.nevergone.hsbremote/discovery_events"
  private static let pskChannelName = "com.nevergone.hsbremote/psk_socket_events"
  private static let watchChannelName = "com.nevergone.hsbremote/watch_events"

  private var discoverySink: FlutterEventSink?
  private var pskSink: FlutterEventSink?
  private var watchSink: FlutterEventSink?

  private let netQueue = DispatchQueue(label: "com.nevergone.hsbremote.ios.net", qos: .userInitiated)
  private var browsers: [NWBrowser] = []
  private var pskConnection: NWConnection?
  private var pendingDeepLink: String?
  private let speechSynthesizer = AVSpeechSynthesizer()
  private let audioEngine = AVAudioEngine()
  private var recognitionTask: SFSpeechRecognitionTask?

  func recordDeepLink(_ urlString: String) {
    pendingDeepLink = urlString
  }

  func attach(messenger: FlutterBinaryMessenger) {
    if WCSession.isSupported() {
      let session = WCSession.default
      session.delegate = self
      session.activate()
    }

    let methodChannel = FlutterMethodChannel(name: Self.methodChannelName, binaryMessenger: messenger)
    methodChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleMethodCall(call, result: result)
    }

    let discoveryChannel = FlutterEventChannel(name: Self.discoveryChannelName, binaryMessenger: messenger)
    discoveryChannel.setStreamHandler(SimpleStreamHandler(
      onListen: { [weak self] sink in self?.discoverySink = sink },
      onCancel: { [weak self] in self?.discoverySink = nil }
    ))

    let pskChannel = FlutterEventChannel(name: Self.pskChannelName, binaryMessenger: messenger)
    pskChannel.setStreamHandler(SimpleStreamHandler(
      onListen: { [weak self] sink in self?.pskSink = sink },
      onCancel: { [weak self] in self?.pskSink = nil }
    ))

    let watchChannel = FlutterEventChannel(name: Self.watchChannelName, binaryMessenger: messenger)
    watchChannel.setStreamHandler(SimpleStreamHandler(
      onListen: { [weak self] sink in self?.watchSink = sink },
      onCancel: { [weak self] in self?.watchSink = nil }
    ))
  }

  private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "startDiscovery":
      let types = (args?["serviceTypes"] as? [String]) ?? []
      startDiscovery(types: types)
      result(true)
    case "stopDiscovery":
      stopDiscovery()
      result(nil)
    case "connectPskSocket":
      guard let host = args?["host"] as? String,
            let port = args?["port"] as? Int,
            let identity = args?["identity"] as? String,
            let pskTyped = args?["pskKey"] as? FlutterStandardTypedData,
            !host.isEmpty, pskTyped.data.count == 32 else {
        result(false)
        return
      }
      connectPskSocket(host: host, port: UInt16(port), identity: identity, pskKey: pskTyped.data)
      result(true)
    case "sendPskData":
      if let typed = args?["data"] as? FlutterStandardTypedData {
        sendPskData(typed.data)
        result(true)
      } else {
        result(false)
      }
    case "disconnectPskSocket":
      disconnectPskSocket()
      result(nil)
    case "haptic":
      let style = (args?["style"] as? String) ?? "light"
      triggerHaptic(style: style)
      result(nil)
    case "getWatchStatus":
      if WCSession.isSupported() {
        let s = WCSession.default
        result([
          "supported": true,
          "paired": s.isPaired,
          "reachable": s.isReachable,
        ])
      } else {
        result(["supported": false, "paired": false, "reachable": false])
      }
    case "getAirPlayRouteStatus":
      let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
      if let airPlay = outputs.first(where: { $0.portType == .airPlay }) {
        result(["active": true, "outputName": airPlay.portName])
      } else {
        result(["active": false, "outputName": ""])
      }
    case "dispatchMacMediaCommand":
      let action = (args?["action"] as? String) ?? ""
      dispatchMacMedia(action: action)
      result(true)
    case "saveImageToPhotos":
      if let typed = args?["bytes"] as? FlutterStandardTypedData,
         let image = UIImage(data: typed.data) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
          if status == .authorized || status == .limited {
            UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
            DispatchQueue.main.async { result(true) }
          } else {
            DispatchQueue.main.async { result(false) }
          }
        }
      } else {
        result(false)
      }
    case "getInitialDeepLink":
      result(pendingDeepLink)
      pendingDeepLink = nil
    case "getDeviceName":
      result(UIDevice.current.name)
    case "speakText":
      let text = (args?["text"] as? String) ?? ""
      let lang = (args?["language"] as? String) ?? "zh-CN"
      if !text.isEmpty {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: lang)
        speechSynthesizer.stopSpeaking(at: .immediate)
        speechSynthesizer.speak(utterance)
      }
      result(true)
    case "stopSpeaking":
      speechSynthesizer.stopSpeaking(at: .immediate)
      result(nil)
    case "recognizeSpeechOnce":
      let lang = (args?["language"] as? String) ?? "zh-CN"
      recognizeSpeechOnce(language: lang, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func startDiscovery(types: [String]) {
    stopDiscovery()
    for rawType in types {
      let params = NWParameters()
      params.includePeerToPeer = true
      let browser = NWBrowser(for: .bonjourWithTXTRecord(type: rawType, domain: nil), using: params)
      browser.browseResultsChangedHandler = { [weak self] results, changes in
        guard let self = self else { return }
        for change in changes {
          switch change {
          case .added(let item), .changed(_, let item, _):
            self.emitFoundResult(item, serviceType: rawType)
          case .removed(let item):
            if case let .service(name, _, _, _) = item.endpoint {
              DispatchQueue.main.async {
                self.discoverySink?([
                  "event": "lost",
                  "serviceType": rawType,
                  "name": name,
                ])
              }
            }
          default:
            break
          }
        }
      }
      browser.start(queue: netQueue)
      browsers.append(browser)
    }
  }

  private func emitFoundResult(_ result: NWBrowser.Result, serviceType: String) {
    guard case let .service(name, _, _, _) = result.endpoint else { return }
    var txt: [String: String] = [:]
    if case let .bonjour(record) = result.metadata {
      for (k, v) in record.dictionary {
        txt[k] = v
      }
    }
    let conn = NWConnection(to: result.endpoint, using: .tcp)
    conn.stateUpdateHandler = { [weak self] state in
      guard let self = self else { return }
      if case .ready = state {
        var hostStr = ""
        var portNum = 0
        if let remote = conn.currentPath?.remoteEndpoint,
           case let .hostPort(host, port) = remote {
          hostStr = "\(host)".components(separatedBy: "%").first ?? "\(host)"
          portNum = Int(port.rawValue)
        }
        conn.cancel()
        if !hostStr.isEmpty {
          DispatchQueue.main.async {
            self.discoverySink?([
              "event": "found",
              "serviceType": serviceType,
              "name": name,
              "host": hostStr,
              "port": portNum,
              "txt": txt,
            ])
          }
        }
      } else if case .failed = state {
        conn.cancel()
      }
    }
    conn.start(queue: netQueue)
  }

  private func stopDiscovery() {
    for b in browsers {
      b.cancel()
    }
    browsers.removeAll()
  }

  private func connectPskSocket(host: String, port: UInt16, identity: String, pskKey: Data) {
    disconnectPskSocket()
    guard let nwPort = NWEndpoint.Port(rawValue: port) else { return }
    let endpoint = NWEndpoint.hostPort(host: NWEndpoint.Host(host), port: nwPort)

    let tlsOptions = NWProtocolTLS.Options()
    let secOptions = tlsOptions.securityProtocolOptions
    sec_protocol_options_set_min_tls_protocol_version(secOptions, .TLSv12)
    sec_protocol_options_set_max_tls_protocol_version(secOptions, .TLSv12)

    let keyBytes = [UInt8](pskKey)
    let keyDispatch = keyBytes.withUnsafeBytes { DispatchData(bytes: $0) }
    let idBytes = [UInt8](identity.utf8)
    let idDispatch = idBytes.withUnsafeBytes { DispatchData(bytes: $0) }
    sec_protocol_options_add_pre_shared_key(secOptions, keyDispatch as __DispatchData, idDispatch as __DispatchData)

    let tcpOptions = NWProtocolTCP.Options()
    tcpOptions.enableKeepalive = true
    tcpOptions.keepaliveIdle = 15
    tcpOptions.keepaliveInterval = 5
    tcpOptions.keepaliveCount = 3

    let params = NWParameters(tls: tlsOptions, tcp: tcpOptions)
    params.includePeerToPeer = true

    let conn = NWConnection(to: endpoint, using: params)
    pskConnection = conn

    conn.stateUpdateHandler = { [weak self, weak conn] state in
      guard let self = self, let conn = conn else { return }
      // 忽略已被新连接替换的旧连接回调，避免误触发 closed 重连死循环
      guard self.pskConnection === conn else { return }
      NSLog("[HSB_PSK] state -> %@", "\(state)")
      DispatchQueue.main.async {
        self.pskSink?(["type": "log", "message": "state -> \(state)"])
      }
      switch state {
      case .ready:
        DispatchQueue.main.async {
          guard self.pskConnection === conn else { return }
          self.pskSink?(["type": "ready"])
        }
        self.receiveLoop(on: conn)
      case .waiting(let error):
        NSLog("[HSB_PSK] waiting -> %@", error.localizedDescription)
      case .failed(let error):
        NSLog("[HSB_PSK] failed -> %@", error.localizedDescription)
        DispatchQueue.main.async {
          guard self.pskConnection === conn else { return }
          self.pskSink?(["type": "error", "message": error.localizedDescription])
        }
      case .cancelled:
        DispatchQueue.main.async {
          guard self.pskConnection === conn else { return }
          self.pskSink?(["type": "closed"])
        }
      default:
        break
      }
    }
    conn.start(queue: netQueue)
  }

  private func receiveLoop(on conn: NWConnection) {
    conn.receive(minimumIncompleteLength: 1, maximumLength: 16384) { [weak self, weak conn] data, _, isComplete, error in
      guard let self = self, let conn = conn else { return }
      guard self.pskConnection === conn else { return }
      if let data = data, !data.isEmpty {
        DispatchQueue.main.async {
          guard self.pskConnection === conn else { return }
          self.pskSink?([
            "type": "data",
            "bytes": FlutterStandardTypedData(bytes: data),
          ])
        }
      }
      if isComplete || error != nil {
        NSLog("[HSB_PSK] receive ended isComplete=%d error=%@", isComplete ? 1 : 0, error?.localizedDescription ?? "nil")
        DispatchQueue.main.async {
          guard self.pskConnection === conn else { return }
          self.pskSink?(["type": "closed"])
        }
        return
      }
      self.receiveLoop(on: conn)
    }
  }

  private func sendPskData(_ data: Data) {
    guard let conn = pskConnection else { return }
    conn.send(content: data, completion: .contentProcessed { _ in })
  }

  private func disconnectPskSocket() {
    let old = pskConnection
    pskConnection = nil
    old?.cancel()
  }

  private func triggerHaptic(style: String) {
    switch style {
    case "heavy":
      UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
    case "medium":
      UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    case "selection":
      UISelectionFeedbackGenerator().selectionChanged()
    default:
      UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
  }

  private func dispatchMacMedia(action: String) {
    let player = MPMusicPlayerController.systemMusicPlayer
    switch action {
    case "play_pause", "play", "pause":
      if player.playbackState == .playing { player.pause() } else { player.play() }
    case "next":
      player.skipToNextItem()
    case "previous":
      player.skipToPreviousItem()
    case "forward":
      player.currentPlaybackTime = max(0, player.currentPlaybackTime + 10)
    case "backward":
      player.currentPlaybackTime = max(0, player.currentPlaybackTime - 10)
    case "volume_up", "volume_down", "mute":
      let volumeView = MPVolumeView()
      if let slider = volumeView.subviews.first(where: { $0 is UISlider }) as? UISlider {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.01) {
          switch action {
          case "volume_up": slider.value = min(1, slider.value + 0.06)
          case "volume_down": slider.value = max(0, slider.value - 0.06)
          case "mute": slider.value = slider.value > 0 ? 0 : 0.5
          default: break
          }
        }
      }
    default:
      break
    }
  }

  private func recognizeSpeechOnce(language: String, result: @escaping FlutterResult) {
    SFSpeechRecognizer.requestAuthorization { [weak self] authStatus in
      guard let self = self, authStatus == .authorized else {
        DispatchQueue.main.async { result(nil) }
        return
      }
      AVAudioSession.sharedInstance().requestRecordPermission { granted in
        guard granted else {
          DispatchQueue.main.async { result(nil) }
          return
        }
        DispatchQueue.main.async {
          self.recognitionTask?.cancel()
          self.recognitionTask = nil
          let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language))
          guard let recognizer = recognizer, recognizer.isAvailable else {
            result(nil)
            return
          }
          let request = SFSpeechAudioBufferRecognitionRequest()
          request.shouldReportPartialResults = false
          let inputNode = self.audioEngine.inputNode
          let format = inputNode.outputFormat(forBus: 0)
          inputNode.removeTap(onBus: 0)
          inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
          }
          var finished = false
          let finish: (String?) -> Void = { text in
            guard !finished else { return }
            finished = true
            self.audioEngine.stop()
            inputNode.removeTap(onBus: 0)
            self.recognitionTask?.cancel()
            self.recognitionTask = nil
            result(text)
          }
          self.recognitionTask = recognizer.recognitionTask(with: request) { recResult, error in
            if let recResult = recResult, recResult.isFinal {
              finish(recResult.bestTranscription.formattedString)
            } else if error != nil {
              finish(nil)
            }
          }
          do {
            try AVAudioSession.sharedInstance().setCategory(.record, mode: .measurement, options: .duckOthers)
            try AVAudioSession.sharedInstance().setActive(true, options: .notifyOthersOnDeactivation)
            self.audioEngine.prepare()
            try self.audioEngine.start()
          } catch {
            finish(nil)
          }
          DispatchQueue.main.asyncAfter(deadline: .now() + 8.0) {
            request.endAudio()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
              finish(nil)
            }
          }
        }
      }
    }
  }

  // MARK: - WCSessionDelegate
  func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
  func sessionDidBecomeInactive(_ session: WCSession) {}
  func sessionDidDeactivate(_ session: WCSession) { session.activate() }
  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
    DispatchQueue.main.async { [weak self] in
      self?.watchSink?(message)
    }
  }
}

private final class SimpleStreamHandler: NSObject, FlutterStreamHandler {
  private let listenHandler: (@escaping FlutterEventSink) -> Void
  private let cancelHandler: () -> Void

  init(onListen: @escaping (@escaping FlutterEventSink) -> Void, onCancel: @escaping () -> Void) {
    self.listenHandler = onListen
    self.cancelHandler = onCancel
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    listenHandler(events)
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    cancelHandler()
    return nil
  }
}
