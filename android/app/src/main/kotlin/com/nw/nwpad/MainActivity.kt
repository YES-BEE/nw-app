package com.nw.nwpad

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.nfc.NfcAdapter
import android.nfc.NfcManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    private val nfcAdapter: NfcAdapter? by lazy {
        (getSystemService(Context.NFC_SERVICE) as? NfcManager)?.defaultAdapter
    }

    private val nfcIntent: PendingIntent by lazy {
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
        PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            flags,
        )
    }

    override fun onResume() {
        super.onResume()
        // Reader mode handles active scans. Foreground dispatch catches tags
        // after it stops, so a tag still in range cannot open a system viewer.
        nfcAdapter?.enableForegroundDispatch(this, nfcIntent, null, null)
    }

    override fun onPause() {
        // Release ownership before the activity leaves the foreground.
        nfcAdapter?.disableForegroundDispatch(this)
        super.onPause()
    }

    override fun onNewIntent(intent: Intent) {
        when (intent.action) {
            NfcAdapter.ACTION_TAG_DISCOVERED,
            NfcAdapter.ACTION_TECH_DISCOVERED,
            NfcAdapter.ACTION_NDEF_DISCOVERED -> return
        }
        super.onNewIntent(intent)
    }
}
