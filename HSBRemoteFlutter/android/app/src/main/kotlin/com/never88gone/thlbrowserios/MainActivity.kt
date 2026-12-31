package com.never88gone.thlbrowserios

import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.MediaStore
import android.speech.RecognizerIntent
import android.speech.tts.TextToSpeech
import io.flutter.embedding.android.FlutterActivity
import java.util.Locale
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.bouncycastle.tls.BasicTlsPSKIdentity
import org.bouncycastle.tls.CipherSuite
import org.bouncycastle.tls.PSKTlsClient
import org.bouncycastle.tls.ProtocolVersion
import org.bouncycastle.tls.TlsClientProtocol
import org.bouncycastle.tls.TlsPSKIdentity
import org.bouncycastle.tls.crypto.impl.bc.BcTlsCrypto
import java.io.InputStream
import java.io.OutputStream
import java.net.InetSocketAddress
import java.net.Socket
import java.nio.charset.StandardCharsets
import java.security.SecureRandom
import java.util.ArrayDeque
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicLong

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "com.nevergone.hsbremote/native"
        private const val DISCOVERY_CHANNEL = "com.nevergone.hsbremote/discovery_events"
        private const val PSK_CHANNEL = "com.nevergone.hsbremote/psk_socket_events"
        private const val WATCH_CHANNEL = "com.nevergone.hsbremote/watch_events"
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val ioExecutor = Executors.newCachedThreadPool()

    private var discoverySink: EventChannel.EventSink? = null
    private var pskSink: EventChannel.EventSink? = null
    private var watchSink: EventChannel.EventSink? = null

    private var nsdManager: NsdManager? = null
    private var multicastLock: WifiManager.MulticastLock? = null
    private val discoveryListeners = mutableListOf<NsdManager.DiscoveryListener>()
    private val resolveQueue = ArrayDeque<Pair<NsdServiceInfo, String>>()
    @Volatile private var isResolvingService = false

    private val pskGeneration = AtomicLong(0L)
    @Volatile private var pskSocket: Socket? = null
    @Volatile private var pskTlsProtocol: TlsClientProtocol? = null
    @Volatile private var pskOutputStream: OutputStream? = null
    @Volatile private var pskRunning = false

    private var initialDeepLink: String? = null
    private var tts: TextToSpeech? = null
    private var pendingSpeechResult: MethodChannel.Result? = null
    private val speechRequestCode = 9412

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        initialDeepLink = intent?.dataString

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, DISCOVERY_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    discoverySink = events
                }

                override fun onCancel(arguments: Any?) {
                    discoverySink = null
                }
            })

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, PSK_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    pskSink = events
                }

                override fun onCancel(arguments: Any?) {
                    pskSink = null
                }
            })

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, WATCH_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    watchSink = events
                }

                override fun onCancel(arguments: Any?) {
                    watchSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler(::handleMethodCall)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.dataString?.let { initialDeepLink = it }
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "startDiscovery" -> {
                @Suppress("UNCHECKED_CAST")
                val types = call.argument<List<String>>("serviceTypes") ?: emptyList()
                startDiscovery(types)
                result.success(true)
            }
            "stopDiscovery" -> {
                stopDiscovery()
                result.success(null)
            }
            "connectPskSocket" -> {
                val host = call.argument<String>("host") ?: ""
                val port = call.argument<Int>("port") ?: 56789
                val identity = call.argument<String>("identity") ?: "hsb_remote"
                val pskKey = call.argument<ByteArray>("pskKey") ?: ByteArray(0)
                if (host.isEmpty() || pskKey.size != 32) {
                    result.success(false)
                    return
                }
                connectPskSocket(host, port, identity, pskKey)
                result.success(true)
            }
            "sendPskData" -> {
                val data = call.argument<ByteArray>("data") ?: ByteArray(0)
                sendPskData(data)
                result.success(true)
            }
            "disconnectPskSocket" -> {
                disconnectPskSocket()
                result.success(null)
            }
            "haptic" -> {
                triggerHaptic(call.argument<String>("style") ?: "light")
                result.success(null)
            }
            "getWatchStatus" -> {
                result.success(mapOf("supported" to false, "paired" to false, "reachable" to false))
            }
            "getAirPlayRouteStatus" -> {
                result.success(mapOf("active" to false, "outputName" to ""))
            }
            "dispatchMacMediaCommand" -> {
                result.success(false)
            }
            "saveImageToPhotos" -> {
                val bytes = call.argument<ByteArray>("bytes")
                if (bytes != null) {
                    result.success(saveImageToGallery(bytes))
                } else {
                    result.success(false)
                }
            }
            "getInitialDeepLink" -> {
                result.success(initialDeepLink)
                initialDeepLink = null
            }
            "getDeviceName" -> {
                result.success("${Build.MANUFACTURER} ${Build.MODEL}".trim())
            }
            "speakText" -> {
                val text = call.argument<String>("text") ?: ""
                val lang = call.argument<String>("language") ?: "zh-CN"
                speakText(text, lang)
                result.success(true)
            }
            "stopSpeaking" -> {
                tts?.stop()
                result.success(null)
            }
            "recognizeSpeechOnce" -> {
                val lang = call.argument<String>("language") ?: "zh-CN"
                startVoiceRecognition(lang, result)
            }
            else -> result.notImplemented()
        }
    }

    private fun startDiscovery(serviceTypes: List<String>) {
        stopDiscovery()
        try {
            val wifi = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
            if (wifi != null && multicastLock == null) {
                multicastLock = wifi.createMulticastLock("hsb_remote_mdns").apply {
                    setReferenceCounted(false)
                    acquire()
                }
            }
            val manager = getSystemService(Context.NSD_SERVICE) as? NsdManager ?: return
            nsdManager = manager

            for (rawType in serviceTypes) {
                val type = if (rawType.endsWith(".")) rawType else "$rawType."
                val listener = object : NsdManager.DiscoveryListener {
                    override fun onDiscoveryStarted(regType: String) {}
                    override fun onServiceFound(service: NsdServiceInfo) {
                        resolveService(manager, service, rawType)
                    }
                    override fun onServiceLost(service: NsdServiceInfo) {
                        mainHandler.post {
                            discoverySink?.success(
                                mapOf(
                                    "event" to "lost",
                                    "serviceType" to rawType,
                                    "name" to (service.serviceName ?: "")
                                )
                            )
                        }
                    }
                    override fun onDiscoveryStopped(serviceType: String) {}
                    override fun onStartDiscoveryFailed(serviceType: String, errorCode: Int) {}
                    override fun onStopDiscoveryFailed(serviceType: String, errorCode: Int) {}
                }
                discoveryListeners.add(listener)
                try {
                    manager.discoverServices(type, NsdManager.PROTOCOL_DNS_SD, listener)
                } catch (_: Exception) {
                }
            }
        } catch (_: Exception) {
        }
    }

    private fun resolveService(manager: NsdManager, service: NsdServiceInfo, rawType: String) {
        synchronized(resolveQueue) {
            resolveQueue.addLast(service to rawType)
            if (isResolvingService) return
            isResolvingService = true
        }
        resolveNextService(manager)
    }

    @Suppress("DEPRECATION")
    private fun resolveNextService(manager: NsdManager) {
        val next = synchronized(resolveQueue) {
            if (resolveQueue.isEmpty()) {
                isResolvingService = false
                return
            }
            resolveQueue.removeFirst()
        }
        val (service, rawType) = next
        try {
            manager.resolveService(service, object : NsdManager.ResolveListener {
                override fun onResolveFailed(serviceInfo: NsdServiceInfo, errorCode: Int) {
                    resolveNextService(manager)
                }

                override fun onServiceResolved(info: NsdServiceInfo) {
                    val host = info.host?.hostAddress
                    if (host != null) {
                        val txt = mutableMapOf<String, String>()
                        info.attributes?.forEach { (k, v) ->
                            if (v != null) {
                                txt[k] = String(v, StandardCharsets.UTF_8)
                            }
                        }
                        val payload = mapOf(
                            "event" to "found",
                            "serviceType" to rawType,
                            "name" to (info.serviceName ?: host),
                            "host" to host,
                            "port" to info.port,
                            "txt" to txt
                        )
                        mainHandler.post {
                            discoverySink?.success(payload)
                        }
                    }
                    resolveNextService(manager)
                }
            })
        } catch (_: Exception) {
            resolveNextService(manager)
        }
    }

    private fun stopDiscovery() {
        val manager = nsdManager
        if (manager != null) {
            for (listener in discoveryListeners) {
                try {
                    manager.stopServiceDiscovery(listener)
                } catch (_: Exception) {
                }
            }
        }
        discoveryListeners.clear()
        synchronized(resolveQueue) {
            resolveQueue.clear()
            isResolvingService = false
        }
        try {
            multicastLock?.takeIf { it.isHeld }?.release()
        } catch (_: Exception) {
        }
        multicastLock = null
    }

    private fun emitPskLog(message: String) {
        mainHandler.post {
            pskSink?.success(mapOf("type" to "log", "message" to message))
        }
    }

    private fun connectPskSocket(host: String, port: Int, identity: String, pskKey: ByteArray) {
        val gen = pskGeneration.incrementAndGet()
        closePskResources()
        pskRunning = true
        ioExecutor.execute {
            var localSocket: Socket? = null
            var localProtocol: TlsClientProtocol? = null
            try {
                emitPskLog("Connecting TLS 1.2 PSK to $host:$port (id=$identity, gen=$gen)")
                val rawSocket = Socket()
                rawSocket.tcpNoDelay = true
                rawSocket.keepAlive = true
                rawSocket.connect(InetSocketAddress(host, port), 6000)
                if (pskGeneration.get() != gen) {
                    try { rawSocket.close() } catch (_: Exception) {}
                    return@execute
                }
                localSocket = rawSocket
                pskSocket = rawSocket

                val crypto = BcTlsCrypto(SecureRandom())
                val pskIdentity: TlsPSKIdentity = BasicTlsPSKIdentity(
                    identity.toByteArray(StandardCharsets.UTF_8),
                    pskKey
                )
                val client = object : PSKTlsClient(crypto, pskIdentity) {
                    override fun getSupportedVersions(): Array<ProtocolVersion> {
                        return arrayOf(ProtocolVersion.TLSv12)
                    }

                    override fun getSupportedCipherSuites(): IntArray {
                        // 优先纯 TLS_PSK_* 套件，精准对齐 Android TV AndroidPskTlsServer
                        return intArrayOf(
                            CipherSuite.TLS_PSK_WITH_AES_128_GCM_SHA256,
                            CipherSuite.TLS_PSK_WITH_AES_256_GCM_SHA384,
                            CipherSuite.TLS_PSK_WITH_AES_128_CBC_SHA256,
                            CipherSuite.TLS_PSK_WITH_AES_256_CBC_SHA384,
                            CipherSuite.TLS_PSK_WITH_AES_128_CBC_SHA,
                            CipherSuite.TLS_PSK_WITH_AES_256_CBC_SHA,
                            CipherSuite.TLS_ECDHE_PSK_WITH_AES_128_CBC_SHA256,
                            CipherSuite.TLS_ECDHE_PSK_WITH_AES_256_CBC_SHA384
                        )
                    }
                }

                val protocol = TlsClientProtocol(rawSocket.getInputStream(), rawSocket.getOutputStream())
                localProtocol = protocol
                protocol.connect(client)
                if (pskGeneration.get() != gen) {
                    try { protocol.close() } catch (_: Exception) {}
                    try { rawSocket.close() } catch (_: Exception) {}
                    return@execute
                }
                pskTlsProtocol = protocol
                val input: InputStream = protocol.inputStream
                pskOutputStream = protocol.outputStream

                emitPskLog("TLS 1.2 PSK handshake succeeded (gen=$gen)")
                mainHandler.post {
                    if (pskGeneration.get() == gen) {
                        pskSink?.success(mapOf("type" to "ready"))
                    }
                }

                val buffer = ByteArray(8192)
                while (pskRunning && pskGeneration.get() == gen) {
                    val read = input.read(buffer)
                    if (read <= 0) break
                    val chunk = buffer.copyOf(read)
                    mainHandler.post {
                        if (pskGeneration.get() == gen) {
                            pskSink?.success(mapOf("type" to "data", "bytes" to chunk))
                        }
                    }
                }
            } catch (e: Exception) {
                if (pskGeneration.get() == gen) {
                    emitPskLog("TLS-PSK error (gen=$gen): ${e.message}")
                    mainHandler.post {
                        if (pskGeneration.get() == gen) {
                            pskSink?.success(mapOf("type" to "error", "message" to (e.message ?: "TLS-PSK error")))
                        }
                    }
                }
            } finally {
                try { localProtocol?.close() } catch (_: Exception) {}
                try { localSocket?.close() } catch (_: Exception) {}
                if (pskGeneration.get() == gen) {
                    val wasRunning = pskRunning
                    pskRunning = false
                    pskTlsProtocol = null
                    pskOutputStream = null
                    pskSocket = null
                    if (wasRunning) {
                        mainHandler.post {
                            if (pskGeneration.get() == gen) {
                                pskSink?.success(mapOf("type" to "closed"))
                            }
                        }
                    }
                }
            }
        }
    }

    private fun sendPskData(data: ByteArray) {
        val gen = pskGeneration.get()
        val out = pskOutputStream ?: return
        ioExecutor.execute {
            if (pskGeneration.get() != gen) return@execute
            try {
                synchronized(out) {
                    out.write(data)
                    out.flush()
                }
            } catch (e: Exception) {
                if (pskGeneration.get() == gen) {
                    mainHandler.post {
                        if (pskGeneration.get() == gen) {
                            pskSink?.success(mapOf("type" to "error", "message" to (e.message ?: "Send failed")))
                        }
                    }
                }
            }
        }
    }

    private fun disconnectPskSocket() {
        pskGeneration.incrementAndGet()
        pskRunning = false
        closePskResources()
    }

    private fun closePskResources() {
        try {
            pskTlsProtocol?.close()
        } catch (_: Exception) {
        }
        pskTlsProtocol = null
        pskOutputStream = null
        try {
            pskSocket?.close()
        } catch (_: Exception) {
        }
        pskSocket = null
    }

    private fun triggerHaptic(style: String) {
        val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
        if (vibrator == null || !vibrator.hasVibrator()) return
        val ms = when (style) {
            "heavy" -> 35L
            "medium" -> 22L
            "selection" -> 8L
            else -> 14L
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrator.vibrate(VibrationEffect.createOneShot(ms, VibrationEffect.DEFAULT_AMPLITUDE))
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(ms)
        }
    }

    private fun saveImageToGallery(bytes: ByteArray): Boolean {
        return try {
            val filename = "HSBDesktop_${System.currentTimeMillis()}.jpg"
            val values = ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, filename)
                put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/HSBRemote")
                }
            }
            val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values) ?: return false
            contentResolver.openOutputStream(uri)?.use { it.write(bytes) } ?: return false
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun speakText(text: String, languageTag: String) {
        if (text.isBlank()) return
        val locale = Locale.forLanguageTag(languageTag)
        val existing = tts
        if (existing != null) {
            existing.language = locale
            existing.speak(text, TextToSpeech.QUEUE_FLUSH, null, "hsb_${System.currentTimeMillis()}")
            return
        }
        tts = TextToSpeech(this) { status ->
            if (status == TextToSpeech.SUCCESS) {
                tts?.language = locale
                tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "hsb_${System.currentTimeMillis()}")
            }
        }
    }

    private fun startVoiceRecognition(languageTag: String, result: MethodChannel.Result) {
        try {
            pendingSpeechResult?.success(null)
            pendingSpeechResult = result
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, languageTag)
                putExtra(RecognizerIntent.EXTRA_PROMPT, "请说话…")
            }
            @Suppress("DEPRECATION")
            startActivityForResult(intent, speechRequestCode)
        } catch (_: Exception) {
            pendingSpeechResult = null
            result.success(null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == speechRequestCode) {
            val res = pendingSpeechResult
            pendingSpeechResult = null
            val matches = data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
            res?.success(matches?.firstOrNull())
        }
    }

    override fun onDestroy() {
        tts?.stop()
        tts?.shutdown()
        tts = null
        stopDiscovery()
        disconnectPskSocket()
        ioExecutor.shutdownNow()
        super.onDestroy()
    }
}
