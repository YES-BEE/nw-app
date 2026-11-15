package com.nw.nwpad

import android.content.Context
import android.nfc.NfcAdapter
import android.nfc.NfcManager
import android.view.HapticFeedbackConstants
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val nfcAdapter: NfcAdapter? by lazy {
        (getSystemService(Context.NFC_SERVICE) as? NfcManager)?.defaultAdapter
    }

    @Volatile private var pendingScan: MethodChannel.Result? = null
    private var readerChannel: MethodChannel? = null
    private var foreground = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        readerChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "nw_pad/nfc_reader",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "scan" -> {
                        val adapter = nfcAdapter
                        when {
                            adapter == null -> result.error("unsupported", "NFC unavailable", null)
                            !foreground -> result.error("inactive", "Activity is not resumed", null)
                            !adapter.isEnabled -> result.error("disabled", "NFC is disabled", null)
                            pendingScan != null -> result.error("busy", "Scan already active", null)
                            else -> {
                                // Reapply after NFC has been toggled in device settings.
                                pendingScan = result
                                try {
                                    enableReader()
                                } catch (error: RuntimeException) {
                                    pendingScan = null
                                    result.error("reader_failed", "Unable to start NFC reader", null)
                                }
                            }
                        }
                    }
                    "cancelScan" -> {
                        cancelPendingScan()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun cancelPendingScan() {
        val result = pendingScan
        pendingScan = null
        result?.success(null)
    }

    private fun enableReader() {
        val flags = NfcAdapter.FLAG_READER_NFC_A or
            NfcAdapter.FLAG_READER_NFC_B or
            NfcAdapter.FLAG_READER_NFC_F or
            NfcAdapter.FLAG_READER_NFC_V or
            NfcAdapter.FLAG_READER_NFC_BARCODE or
            NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK or
            NfcAdapter.FLAG_READER_NO_PLATFORM_SOUNDS
        nfcAdapter?.enableReaderMode(this, { tag ->
            val detectedFor = pendingScan
            runOnUiThread {
                // Discard idle/repeated detections without releasing reader mode.
                val result = pendingScan
                if (foreground && result != null && result === detectedFor) {
                    pendingScan = null
                    window.decorView.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
                    result.success(tag.id)
                }
            }
        }, flags, null)
    }

    override fun onResume() {
        super.onResume()
        foreground = true
        // One reader owns NFC for the entire foreground lifetime. There is no
        // switch back to system NDEF/URL dispatch when a scan finishes.
        enableReader()
    }

    override fun onPause() {
        foreground = false
        cancelPendingScan()
        nfcAdapter?.disableReaderMode(this)
        super.onPause()
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        cancelPendingScan()
        readerChannel?.setMethodCallHandler(null)
        readerChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
