package ir.zoomx.zoomx

import android.content.Intent
import android.net.VpnService
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private companion object {
        const val CHANNEL = "zoomx/vpn"
        const val EVENTS = "zoomx/vpn/events"
        const val REQ_VPN = 4711
    }

    private var pendingConfig: String? = null
    private var pendingCore: String = "singBox"
    private var pendingMtu: Int = 1500
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val config = call.argument<String>("config") ?: ""
                    val core = call.argument<String>("core") ?: "singBox"
                    val mtu = call.argument<Int>("mtu") ?: 1500
                    if (config.isEmpty()) {
                        result.success(mapOf("status" to "error", "message" to "تنظیمات هسته خالی است."))
                        return@setMethodCallHandler
                    }
                    startSession(config, core, mtu, result)
                }
                "stop" -> {
                    ZoomXVpnService.stopSession(this)
                    result.success(null)
                }
                "status" -> result.success(ZoomXVpnService.statusMap())
                "engineInfo" -> result.success(ZoomXVpnService.engineInfo(this))
                "ruleSets" -> result.success(ZoomXVpnService.prepareRuleSets(this))
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, EVENTS).setStreamHandler(ZoomXVpnService.eventStreamHandler)
    }

    private fun startSession(config: String, core: String, mtu: Int, result: MethodChannel.Result) {
        val prepareIntent: Intent? = VpnService.prepare(this)
        if (prepareIntent != null) {
            pendingConfig = config
            pendingCore = core
            pendingMtu = mtu
            pendingResult?.success(mapOf("status" to "superseded", "message" to ""))
            pendingResult = result
            startActivityForResult(prepareIntent, REQ_VPN)
            return
        }
        val error = ZoomXVpnService.startSession(this, config, core, mtu)
        result.success(
            mapOf(
                "status" to if (error == null) "starting" else "error",
                "message" to (error ?: ""),
            ),
        )
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQ_VPN) return
        val callback = pendingResult
        val config = pendingConfig
        pendingResult = null
        pendingConfig = null
        if (callback == null) return
        if (resultCode != RESULT_OK || config == null) {
            callback.success(mapOf("status" to "error", "message" to "اجازهٔ ساخت VPN داده نشد."))
            return
        }
        val error = ZoomXVpnService.startSession(this, config, pendingCore, pendingMtu)
        callback.success(
            mapOf(
                "status" to if (error == null) "starting" else "error",
                "message" to (error ?: ""),
            ),
        )
    }
}
