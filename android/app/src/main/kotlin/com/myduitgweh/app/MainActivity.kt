package com.myduitgweh.app

import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private val mainThread = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Dipanggil dari lib/core/services/download_folder.dart
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "myduitgweh/unduhan")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "didukung" -> result.success(DownloadCopies.isSupported)
                    "simpan" -> saveDownloadCopy(call, result)
                    else -> result.notImplemented()
                }
            }
    }

    /** Menulis di luar thread utama agar layar tidak membeku. */
    private fun saveDownloadCopy(call: MethodCall, result: MethodChannel.Result) {
        worker.execute {
            val problem = try {
                DownloadCopies.save(
                    contentResolver,
                    day = call.argument<String>("hari")!!,
                    time = call.argument<String>("jam")!!,
                    content = call.argument<String>("isi")!!.toByteArray(),
                )
                null
            } catch (e: Exception) {
                e.message ?: e.toString()
            }
            mainThread.post {
                if (problem == null) result.success(null) else result.error("gagal", problem, null)
            }
        }
    }

    override fun onDestroy() {
        // Penulisan yang sedang berjalan tetap diselesaikan
        worker.shutdown()
        super.onDestroy()
    }
}
