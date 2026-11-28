package com.criph.portal

import android.app.Activity
import android.content.Intent
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Hardware only. Authentication, card ownership and authorization stay in Supabase. */
class NfcReaderChannel(private val activity: Activity, messenger: BinaryMessenger) : NfcAdapter.ReaderCallback {
    private val adapter = NfcAdapter.getDefaultAdapter(activity)
    private val channel = MethodChannel(messenger, "criph/nfc")
    @Volatile private var reading = false
    @Volatile private var scanId = 0L

    init {
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "status" -> result.success(mapOf("available" to (adapter != null), "enabled" to (adapter?.isEnabled == true)))
                    "start" -> {
                        if (adapter == null) result.error("NO_NFC", "Este celular no tiene lector NFC.", null)
                        else if (!adapter.isEnabled) result.error("NFC_OFF", "Activa NFC en los ajustes del celular.", null)
                        else {
                            scanId = (call.argument<Number>("scanId") ?: 0).toLong()
                            reading = true
                            adapter.enableReaderMode(activity, this,
                                NfcAdapter.FLAG_READER_NFC_A or NfcAdapter.FLAG_READER_NFC_B or
                                NfcAdapter.FLAG_READER_NFC_F or NfcAdapter.FLAG_READER_NFC_V or
                                NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK, null)
                            result.success(null)
                        }
                    }
                    "stop" -> { stop(); result.success(null) }
                    "openSettings" -> { activity.startActivity(Intent(Settings.ACTION_NFC_SETTINGS)); result.success(null) }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                stop()
                result.error("NFC_READER", "No se pudo iniciar el lector. Vuelve a intentarlo.", null)
            }
        }
    }

    fun stop() {
        reading = false
        scanId++
        try { adapter?.disableReaderMode(activity) } catch (_: Exception) { }
    }

    override fun onTagDiscovered(tag: Tag) {
        if (!reading) return
        val session = scanId
        val uid = tag.id.joinToString("") { "%02X".format(it.toInt() and 0xFF) }
        activity.runOnUiThread {
            if (reading && session == scanId) {
                reading = false
                adapter?.disableReaderMode(activity)
                channel.invokeMethod("tag", mapOf("scanId" to session, "uid" to uid))
            }
        }
    }

    fun dispose() { stop(); channel.setMethodCallHandler(null) }
}
