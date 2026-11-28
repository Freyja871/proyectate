package com.criph.portal

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var documents: DocumentSaveChannel? = null
    private var nfc: NfcReaderChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (BuildConfig.PATIENT_EDITION) {
            nfc = NfcReaderChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        }
        documents = DocumentSaveChannel(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (documents?.onActivityResult(requestCode, resultCode, data) != true) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun onPause() {
        nfc?.stop()
        super.onPause()
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        documents?.dispose()
        documents = null
        nfc?.dispose()
        nfc = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
