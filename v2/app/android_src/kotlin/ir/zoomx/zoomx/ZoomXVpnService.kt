package ir.zoomx.zoomx

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.system.Os
import android.system.OsConstants
import io.flutter.plugin.common.EventChannel
import java.io.File
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.Socket
import java.net.URL
import java.util.concurrent.TimeUnit

/**
 * Real VpnService backed by the bundled proxy engines.
 *
 * Data path: TUN fd (from VpnService) -> tun2socks bridge -> local SOCKS5
 * inbound of sing-box/xray -> user's outbound. Both engines are plain binaries
 * shipped in jniLibs and executed from `nativeLibraryDir`.
 */
class ZoomXVpnService : VpnService() {
    companion object {
        private const val ACTION_START = "ir.zoomx.zoomx.action.START"
        private const val ACTION_STOP = "ir.zoomx.zoomx.action.STOP"
        private const val CHANNEL_ID = "zoomx_vpn"
        private const val NOTIFICATION_ID = 4101
        private const val SOCKS_PORT = 2080
        private const val CLASH_PORT = 9090
        private const val XRAY_API_PORT = 10085

        private val RULE_SET_FILES = listOf(
            "geoip-ir.srs",
            "geosite-ir.srs",
            "geosite-category-ads-all.srs",
        )

        @Volatile
        private var sink: EventChannel.EventSink? = null

        @Volatile
        private var instance: ZoomXVpnService? = null

        private val mainHandler = Handler(Looper.getMainLooper())

        val eventStreamHandler = object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                sink = events
            }

            override fun onCancel(arguments: Any?) {
                sink = null
            }
        }

        fun emit(payload: Map<String, Any?>) {
            mainHandler.post { runCatching { sink?.success(payload) } }
        }

        fun emitState(state: String, message: String = "") {
            emit(mapOf("type" to "state", "state" to state, "message" to message))
        }

        fun statusMap(): Map<String, Any?> =
            mapOf("status" to if (instance?.running == true) "connected" else "stopped")

        fun startSession(context: Context, config: String, core: String, mtu: Int): String? {
            return try {
                val dir = File(context.filesDir, "zoomx").apply { mkdirs() }
                val configFile = File(dir, "config.json")
                configFile.writeText(config)
                val intent = Intent(context, ZoomXVpnService::class.java)
                    .setAction(ACTION_START)
                    .putExtra("configPath", configFile.absolutePath)
                    .putExtra("core", core)
                    .putExtra("mtu", mtu)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
                null
            } catch (error: Throwable) {
                "اجرای سرویس VPN ممکن نشد: ${error.message}"
            }
        }

        fun stopSession(context: Context) {
            runCatching {
                context.startService(Intent(context, ZoomXVpnService::class.java).setAction(ACTION_STOP))
            }
            instance?.let { service ->
                mainHandler.post { service.shutdown("اتصال قطع شد.") }
            }
        }

        fun engineInfo(context: Context): Map<String, Any?> {
            val nativeDir = context.applicationInfo.nativeLibraryDir
            val singBox = File(nativeDir, "libsingbox.so")
            val xray = File(nativeDir, "libxray.so")
            val bridge = File(nativeDir, "libtun2socks.so")
            return mapOf(
                "abi" to Build.SUPPORTED_ABIS.joinToString(","),
                "singBox" to singBox.exists(),
                "xray" to xray.exists(),
                "bridge" to bridge.exists(),
                "singBoxVersion" to if (singBox.exists()) versionOf(singBox, "version") else "",
                "xrayVersion" to if (xray.exists()) versionOf(xray, "version") else "",
            )
        }

        /**
         * Copies the sing-box rule-sets that ship inside the APK into app storage.
         * They used to be downloaded at start-up, which aborted the whole core on
         * networks where raw.githubusercontent.com is blocked.
         *
         * Returns the directory holding them, or null when they are unavailable.
         */
        fun prepareRuleSets(context: Context): String? = try {
            val dir = File(context.filesDir, "rulesets").apply { mkdirs() }
            for (name in RULE_SET_FILES) {
                val target = File(dir, name)
                if (target.exists() && target.length() > 0L) continue
                context.assets.open("flutter_assets/assets/rulesets/$name").use { input ->
                    target.outputStream().use { output -> input.copyTo(output) }
                }
            }
            dir.absolutePath
        } catch (error: Throwable) {
            null
        }

        private fun versionOf(binary: File, vararg args: String): String = try {
            val builder = ProcessBuilder(listOf(binary.absolutePath) + args)
            builder.redirectErrorStream(true)
            val process = builder.start()
            val text = process.inputStream.bufferedReader().use { it.readText() }
            process.waitFor()
            Regex("\\d+\\.\\d+\\.\\d+").find(text)?.value ?: ""
        } catch (error: Throwable) {
            ""
        }
    }

    private var tun: ParcelFileDescriptor? = null
    private var coreProcess: Process? = null
    private var bridgeProcess: Process? = null
    private var statsThread: Thread? = null

    @Volatile
    private var lastBridgeLine: String = ""

    @Volatile
    private var running = false

    private var coreLabel = "sing-box"

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                shutdown("اتصال قطع شد.")
                return START_NOT_STICKY
            }
            ACTION_START -> {
                val configPath = intent.getStringExtra("configPath")
                coreLabel = if (intent.getStringExtra("core") == "xray") "Xray" else "sing-box"
                val mtu = intent.getIntExtra("mtu", 1500)
                // Automatic mode restarts the session to move to a faster server.
                // The old core has to release port 2080 before the new one binds,
                // so the running processes are stopped (and waited for) first.
                val restarting = running
                startForeground(NOTIFICATION_ID, buildNotification(if (restarting) "در حال تغییر سرور…" else "در حال اتصال…"))
                if (configPath == null) {
                    emitState("error", "فایل تنظیمات هسته پیدا نشد.")
                    shutdown("")
                    return START_NOT_STICKY
                }
                if (restarting) {
                    emitState("connecting", "تغییر سرور…")
                    stopProcesses()
                }
                Thread { connect(configPath, intent.getStringExtra("core") ?: "singBox", mtu) }.start()
            }
            else -> return START_NOT_STICKY
        }
        return START_STICKY
    }

    private fun connect(configPath: String, core: String, mtu: Int) {
        try {
            instance = this
            running = true
            emitState("connecting", "ساخت رابط VPN…")

            val descriptor = establishTun(mtu)
                ?: throw IllegalStateException("ساخت رابط VPN ممکن نشد (اجازه یا محدودیت سیستم).")
            tun = descriptor

            val nativeDir = applicationInfo.nativeLibraryDir
            val coreBinary = File(nativeDir, if (core == "xray") "libxray.so" else "libsingbox.so")
            if (!coreBinary.exists()) {
                throw IllegalStateException("هستهٔ $coreLabel در این APK موجود نیست.")
            }
            val bridgeBinary = File(nativeDir, "libtun2socks.so")
            if (!bridgeBinary.exists()) {
                throw IllegalStateException("پل tun2socks در این APK موجود نیست.")
            }

            emitState("connecting", "اجرای هستهٔ $coreLabel…")
            val workDir = File(filesDir, "zoomx").apply { mkdirs() }
            val coreCommand = if (core == "xray") {
                listOf(coreBinary.absolutePath, "run", "-c", configPath)
            } else {
                listOf(coreBinary.absolutePath, "run", "-c", configPath, "-D", workDir.absolutePath)
            }
            val builder = ProcessBuilder(coreCommand)
            builder.directory(workDir)
            builder.redirectErrorStream(true)
            val coreProc = builder.start()
            coreProcess = coreProc
            pipe(coreProc.inputStream, false)

            if (!waitForPort(coreProc, SOCKS_PORT, 20000)) {
                throw IllegalStateException("هستهٔ $coreLabel در زمان مقرر بالا نیامد (تنظیمات یا شبکه).")
            }

            emitState("connecting", "راه‌اندازی پل tun2socks…")
            lastBridgeLine = ""
            val bridgeProc = startBridge(descriptor, bridgeBinary, workDir, mtu)
            bridgeProcess = bridgeProc
            pipe(bridgeProc.inputStream, true)

            val bridgeDeadline = System.currentTimeMillis() + 4000
            while (bridgeProc.isAlive && System.currentTimeMillis() < bridgeDeadline) {
                Thread.sleep(150)
            }
            if (!bridgeProc.isAlive) {
                val detail = lastBridgeLine.ifBlank { "بدون پیام خطا" }
                throw IllegalStateException("پل tun2socks بالا نیامد: $detail")
            }

            startStats(core)
            emitState("connected", "اتصال برقرار شد.")
            updateNotification("متصل · $coreLabel")
        } catch (error: Throwable) {
            emitState("error", error.message ?: "خطای نامشخص در راه‌اندازی تونل.")
            shutdownInternal()
        }
    }

    private fun establishTun(mtu: Int): ParcelFileDescriptor? {
        val builder = Builder()
            .setSession("ZoomX")
            .setMtu(mtu)
            .addAddress("10.111.222.1", 30)
            .addRoute("0.0.0.0", 0)
            .addDnsServer("1.1.1.1")
            .addDnsServer("8.8.8.8")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            builder.setMetered(false)
        }
        runCatching { builder.addDisallowedApplication(packageName) }
        return builder.establish()
    }

    /**
     * Hands the TUN descriptor to tun2socks.
     *
     * Android starts child processes through libcore, which closes every
     * descriptor above 2 before exec. A plain `--device fd://<number>` therefore
     * reached the bridge as a dead descriptor and tun2socks died with
     * `SetNonblock(...) failed: bad file descriptor`. stdin is the only
     * descriptor that survives the exec, so the TUN fd is moved onto fd 0 for
     * the spawn and /dev/null is put back immediately afterwards.
     */
    private fun startBridge(
        descriptor: ParcelFileDescriptor,
        bridgeBinary: File,
        workDir: File,
        mtu: Int,
    ): Process {
        Os.dup2(descriptor.fileDescriptor, 0)
        val command = listOf(
            bridgeBinary.absolutePath,
            "--device",
            "fd://0",
            "--proxy",
            "socks5://127.0.0.1:$SOCKS_PORT",
            "--loglevel",
            "info",
            "--mtu",
            mtu.toString(),
            "--udp-timeout",
            "5m",
        )
        val builder = ProcessBuilder(command)
        builder.directory(workDir)
        builder.redirectInput(ProcessBuilder.Redirect.INHERIT)
        builder.redirectErrorStream(true)
        try {
            return builder.start()
        } finally {
            restoreStdin()
        }
    }

    private fun restoreStdin() {
        runCatching {
            val devNull = Os.open("/dev/null", OsConstants.O_RDONLY, 0)
            try {
                Os.dup2(devNull, 0)
            } finally {
                Os.close(devNull)
            }
        }
    }

    private fun waitForPort(process: Process, port: Int, timeoutMs: Int): Boolean {
        val deadline = System.currentTimeMillis() + timeoutMs
        while (System.currentTimeMillis() < deadline) {
            if (!process.isAlive) return false
            try {
                Socket("127.0.0.1", port).use { return true }
            } catch (_: Throwable) {
                Thread.sleep(300)
            }
        }
        return false
    }

    private fun pipe(stream: InputStream, fromBridge: Boolean) {
        Thread {
            runCatching {
                stream.bufferedReader().forEachLine { line ->
                    if (line.isNotBlank()) {
                        if (fromBridge) lastBridgeLine = line
                        emit(mapOf("type" to "log", "line" to if (fromBridge) "[tun2socks] $line" else line))
                    }
                }
            }
        }.also { thread ->
            thread.isDaemon = true
            thread.start()
        }
    }

    private fun startStats(core: String) {
        statsThread = Thread {
            var lastUp = 0L
            var lastDown = 0L
            var totalUp = 0L
            var totalDown = 0L
            while (running) {
                try {
                    val sample = if (core == "xray") xrayStats() else singBoxStats()
                    val up = sample.first
                    val down = sample.second
                    if (up >= lastUp) totalUp += up - lastUp
                    if (down >= lastDown) totalDown += down - lastDown
                    lastUp = up
                    lastDown = down
                    if (totalUp > 0 || totalDown > 0) {
                        emit(mapOf("type" to "stats", "up" to totalUp, "down" to totalDown))
                    }
                } catch (_: Throwable) {
                    // Core may still be starting; retry on the next tick.
                }
                try {
                    Thread.sleep(2000)
                } catch (_: InterruptedException) {
                    return@Thread
                }
            }
        }.also { thread ->
            thread.isDaemon = true
            thread.start()
        }
    }

    private fun singBoxStats(): Pair<Long, Long> {
        val connection = URL("http://127.0.0.1:$CLASH_PORT/traffic").openConnection() as HttpURLConnection
        connection.connectTimeout = 1500
        connection.readTimeout = 1500
        connection.requestMethod = "GET"
        val body = try {
            connection.inputStream.bufferedReader().use { it.readText() }
        } finally {
            connection.disconnect()
        }
        val up = Regex("\"up\"\\s*:\\s*(\\d+)").find(body)?.groupValues?.get(1)?.toLongOrNull() ?: 0L
        val down = Regex("\"down\"\\s*:\\s*(\\d+)").find(body)?.groupValues?.get(1)?.toLongOrNull() ?: 0L
        return up to down
    }

    private fun xrayStats(): Pair<Long, Long> {
        val binary = File(applicationInfo.nativeLibraryDir, "libxray.so")
        val builder = ProcessBuilder(
            binary.absolutePath,
            "api",
            "statsquery",
            "--server=127.0.0.1:$XRAY_API_PORT",
            "-pattern",
            "",
        )
        builder.redirectErrorStream(true)
        val process = builder.start()
        val text = process.inputStream.bufferedReader().use { it.readText() }
        process.waitFor()
        return sumTraffic(text, "uplink") to sumTraffic(text, "downlink")
    }

    private fun sumTraffic(payload: String, direction: String): Long {
        val regex = Regex(
            "\"name\"\\s*:\\s*\"[^\"]*traffic>>>$direction\"[\\s\\S]{0,160}?\"(?:value|stat)\"\\s*:\\s*\"?(\\d+)",
        )
        return regex.findAll(payload).sumOf { it.groupValues[1].toLong() }
    }

    private fun shutdown(message: String) {
        shutdownInternal()
        if (message.isNotEmpty()) emitState("stopped", message)
    }

    private fun shutdownInternal() {
        stopProcesses()
        instance = null
        runCatching { stopForeground(true) }
        runCatching { stopSelf() }
    }

    /**
     * Stops the tunnel processes but keeps the foreground service alive, so a
     * new session can take over the same ports without a visible disconnect.
     */
    private fun stopProcesses() {
        running = false
        runCatching { statsThread?.interrupt() }
        statsThread = null
        val bridge = bridgeProcess
        bridgeProcess = null
        runCatching { bridge?.destroy() }
        runCatching { bridge?.waitFor(1500, TimeUnit.MILLISECONDS) }
        val core = coreProcess
        coreProcess = null
        runCatching { core?.destroy() }
        runCatching { core?.waitFor(2000, TimeUnit.MILLISECONDS) }
        runCatching { tun?.close() }
        tun = null
    }

    override fun onRevoke() {
        shutdown("دسترسی VPN توسط سیستم لغو شد.")
        super.onRevoke()
    }

    override fun onDestroy() {
        shutdownInternal()
        super.onDestroy()
    }

    private fun buildNotification(text: String): Notification {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(CHANNEL_ID, "وضعیت اتصال", NotificationManager.IMPORTANCE_LOW)
            channel.setShowBadge(false)
            manager.createNotificationChannel(channel)
        }
        val openIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setContentTitle("ZoomX")
            .setContentText(text)
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setOngoing(true)
            .setContentIntent(openIntent)
            .build()
    }

    private fun updateNotification(text: String) {
        runCatching {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.notify(NOTIFICATION_ID, buildNotification(text))
        }
    }
}
