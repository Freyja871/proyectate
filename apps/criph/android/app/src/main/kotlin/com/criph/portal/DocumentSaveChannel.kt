package com.criph.portal

import android.app.Activity
import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/** Saves only a document explicitly selected by the user. No storage permission. */
class DocumentSaveChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "criph/documents")
    private val writer = Executors.newSingleThreadExecutor()
    private var pending: MethodChannel.Result? = null
    private var contents: ByteArray? = null
    private val requestCode = 4351

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method != "save") result.notImplemented()
            else if (pending != null) result.error("BUSY", "Ya hay un archivo en preparación.", null)
            else {
                val bytes = call.argument<ByteArray>("bytes")
                val name = call.argument<String>("name")?.substringAfterLast('/')?.substringAfterLast('\\')
                if (bytes == null || name.isNullOrBlank()) result.error("DOCUMENT", "El archivo no es válido.", null)
                else {
                    pending = result
                    contents = bytes
                    try {
                        val mime = call.argument<String>("mime") ?: "application/octet-stream"
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE)
                            .setType(mime).putExtra(Intent.EXTRA_TITLE, name)
                        activity.startActivityForResult(intent, requestCode)
                    } catch (_: Exception) { finish(false) }
                }
            }
        }
    }

    fun onActivityResult(request: Int, result: Int, data: Intent?): Boolean {
        if (request != requestCode) return false
        val uri = data?.data
        val bytes = contents
        if (result != Activity.RESULT_OK || uri == null || bytes == null) finish(false)
        else writer.execute {
            try {
                val stream = activity.contentResolver.openOutputStream(uri, "w")
                    ?: throw IllegalStateException("Document unavailable")
                stream.use { it.write(bytes) }
                activity.runOnUiThread { finish(true) }
            } catch (_: Exception) {
                activity.runOnUiThread {
                    pending?.error("DOCUMENT", "No se pudo guardar el documento.", null)
                    pending = null; contents = null
                }
            }
        }
        return true
    }

    private fun finish(saved: Boolean) { pending?.success(saved); pending = null; contents = null }
    fun dispose() { finish(false); writer.shutdown(); channel.setMethodCallHandler(null) }
}
