package com.myduitgweh.app

import android.annotation.TargetApi
import android.content.ContentResolver
import android.content.ContentUris
import android.content.ContentValues
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import java.io.IOException

/**
 * Salinan data di folder Download/MyDuitGweh, yang tetap ada walaupun aplikasi
 * dicopot. Aplikasi hanya melihat berkas buatannya sendiri, jadi berkas lain di
 * folder itu tidak pernah tersentuh.
 */
@TargetApi(Build.VERSION_CODES.Q)
object DownloadCopies {
    private const val DAYS_KEPT = 7
    private val fileName = Regex("""MyDuitGweh_Otomatis_(\d{8})_\d{6}.*\.json""")
    private val folder = "${Environment.DIRECTORY_DOWNLOADS}/MyDuitGweh/"
    private val collection: Uri
        get() = MediaStore.Downloads.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)

    /** Sebelum Android 10, folder Download butuh izin akses seluruh penyimpanan. */
    val isSupported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q

    /** Menyimpan salinan hari [day] (yyyyMMdd), menggantikan salinan hari yang sama. */
    fun save(resolver: ContentResolver, day: String, time: String, content: ByteArray) {
        val copy = resolver.insert(
            collection,
            ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, "MyDuitGweh_Otomatis_${day}_$time.json")
                put(MediaStore.MediaColumns.MIME_TYPE, "application/json")
                put(MediaStore.MediaColumns.RELATIVE_PATH, folder)
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            },
        ) ?: throw IOException("berkas tidak bisa dibuat")

        try {
            resolver.openOutputStream(copy)!!.use { it.write(content) }
            val written = resolver.openInputStream(copy)!!.use { it.readBytes() }
            if (!written.contentEquals(content)) throw IOException("berkas tidak tertulis lengkap")
            val published = ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }
            resolver.update(copy, published, null, null)
        } catch (e: Exception) {
            resolver.delete(copy, null, null)
            throw e
        }
        deleteOldCopies(resolver)
    }

    /** Menyisakan salinan terbaru setiap hari, untuk [DAYS_KEPT] hari terakhir. */
    private fun deleteOldCopies(resolver: ContentResolver) {
        val copies = mutableListOf<Pair<String, Uri>>()
        resolver.query(
            collection,
            arrayOf(MediaStore.MediaColumns._ID, MediaStore.MediaColumns.DISPLAY_NAME),
            "${MediaStore.MediaColumns.RELATIVE_PATH} = ?",
            arrayOf(folder),
            null,
        )?.use { cursor ->
            while (cursor.moveToNext()) {
                val name = cursor.getString(1)
                // Berkas yang diganti namanya oleh pengguna dibiarkan
                if (fileName.matches(name)) {
                    copies += name to ContentUris.withAppendedId(collection, cursor.getLong(0))
                }
            }
        }
        val kept = copies
            .sortedByDescending { (name) -> name }
            .distinctBy { (name) -> fileName.matchEntire(name)!!.groupValues[1] }
            .take(DAYS_KEPT)
        for ((_, uri) in copies - kept.toSet()) resolver.delete(uri, null, null)
    }
}
