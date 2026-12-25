package com.myduitgweh.app

import android.app.Activity
import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.widget.Toast
import java.io.File
import java.io.IOException
import kotlin.concurrent.thread

/**
 * Menerima berkas cadangan dari menu Bagikan atau Buka Dengan di aplikasi lain.
 *
 * Berkasnya hanya disalin ke folder sementara, lalu aplikasi dibuka. Isinya baru
 * diperiksa dan ditawarkan oleh lib/core/services/incoming_backup.dart, setelah
 * pengguna melewati kunci PIN.
 */
class ReceiveBackupActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Berkas dari Drive bisa perlu diunduh dulu, jadi tidak di thread utama
        thread {
            val problem = try {
                copyToCache(sharedFile())
                null
            } catch (e: Exception) {
                e.message ?: e.toString()
            }
            runOnUiThread {
                if (problem == null) {
                    openApp()
                } else {
                    val message = "Cadangan tidak bisa dibuka: $problem"
                    Toast.makeText(this, message, Toast.LENGTH_LONG).show()
                }
                finish()
            }
        }
    }

    private fun sharedFile(): Uri {
        val uri = when {
            intent.action == Intent.ACTION_VIEW -> intent.data
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU ->
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            else -> @Suppress("DEPRECATION") intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
        }
        // Alamat file:// bisa menunjuk ke berkas pribadi aplikasi ini sendiri
        if (uri == null || uri.scheme != ContentResolver.SCHEME_CONTENT) {
            throw IOException("tidak ada berkas")
        }
        return uri
    }

    private fun copyToCache(source: Uri) {
        val temp = File(cacheDir, "$FILE_NAME.tmp")
        try {
            contentResolver.openInputStream(source)!!.use { input ->
                temp.outputStream().use { output ->
                    val buffer = ByteArray(64 * 1024)
                    var total = 0L
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        total += count
                        if (total > MAX_BYTES) throw IOException("berkasnya terlalu besar")
                        output.write(buffer, 0, count)
                    }
                }
            }
            if (!temp.renameTo(File(cacheDir, FILE_NAME))) throw IOException("gagal menyalin berkas")
        } finally {
            temp.delete()
        }
    }

    /** Sama seperti mengetuk ikon aplikasi, jadi layar yang sudah terbuka dipakai lagi. */
    private fun openApp() {
        startActivity(
            Intent(this, MainActivity::class.java)
                .setAction(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }

    private companion object {
        const val FILE_NAME = "cadangan_masuk"
        const val MAX_BYTES = 50L * 1024 * 1024
    }
}
