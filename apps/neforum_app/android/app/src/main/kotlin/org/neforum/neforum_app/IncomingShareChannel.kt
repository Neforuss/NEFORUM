package org.neforum.neforum_app

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors

/**
 * "neforum/incoming_share" (lib/platform/incoming_share.dart): what other apps
 * shared to NEFORUM. Each share waits in [pending] until Dart takes it with
 * "takePending", so it arrives once, whether NEFORUM was running or not.
 * "available" only says that there is something to take.
 */
object IncomingShareChannel {
    const val NAME = "neforum/incoming_share"
    private const val FOLDER = "incoming_shares"
    private const val KEEP_MS = 24 * 60 * 60 * 1000L
    private const val MAX_FILES = 50

    private val main = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()

    // Both on the main thread only.
    private val pending = ArrayDeque<Map<String, Any?>>()
    private var channel: MethodChannel? = null

    fun register(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, NAME).apply {
            setMethodCallHandler { call, result ->
                if (call.method == "takePending") result.success(pending.removeFirstOrNull()) else result.notImplemented()
            }
        }
    }

    /** Copies what [intent] shares into NEFORUM's own storage. [done] runs on the main thread. */
    fun receive(context: Context, intent: Intent?, done: () -> Unit) {
        val text = intent?.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.takeIf { it.isNotBlank() }
        val uris = urisOf(intent)
        if (text == null && uris.isEmpty()) {
            done()
            return
        }
        val given = intent?.type
        io.execute {
            val root = File(context.filesDir, FOLDER)
            deleteOld(root)
            // A folder for each file: two photos may have the same name.
            val folder = File(root, UUID.randomUUID().toString())
            val files = ArrayList<Map<String, String>>()
            val skipped = ArrayList<String>()
            for ((index, uri) in uris.withIndex()) {
                val name = nameOf(context, uri)
                val file = if (index < MAX_FILES) copy(context, uri, name, given, File(folder, "$index")) else null
                if (file != null) files.add(file) else skipped.add(name ?: "a file")
            }
            main.post {
                pending.addLast(mapOf("text" to text, "files" to files, "skippedFiles" to skipped))
                channel?.invokeMethod("available", null)
                done()
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun urisOf(intent: Intent?): List<Uri> = if (intent == null) emptyList() else try {
        when (intent.action) {
            Intent.ACTION_SEND -> listOfNotNull(intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM))
            Intent.ACTION_SEND_MULTIPLE -> intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)?.filterNotNull() ?: emptyList()
            else -> emptyList()
        }
    } catch (e: RuntimeException) {
        emptyList() // Another app may put anything in its extras.
    }

    /**
     * The file at [uri] in [folder], or null when it is not a photo or video
     * NEFORUM may read. Only content:// addresses of other apps: any app can
     * share to NEFORUM, and must not get at NEFORUM's own files through it.
     */
    private fun copy(context: Context, uri: Uri, name: String?, given: String?, folder: File): Map<String, String>? {
        if (uri.scheme != "content" || uri.authority?.startsWith(context.packageName) == true) return null
        return try {
            val mime = context.contentResolver.getType(uri) ?: given ?: return null
            if (!mime.startsWith("image/") && !mime.startsWith("video/")) return null
            folder.mkdirs()
            val file = File(folder, safeName(name, mime))
            val input = context.contentResolver.openInputStream(uri) ?: return null
            input.use { from -> file.outputStream().use { to -> from.copyTo(to) } }
            mapOf("path" to file.absolutePath, "mimeType" to mime, "fileName" to file.name)
        } catch (e: Exception) {
            folder.deleteRecursively() // Gone, refused, or no room left.
            null
        }
    }

    private fun nameOf(context: Context, uri: Uri): String? = try {
        context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) cursor.getString(0) else null
        }
    } catch (e: Exception) {
        null
    }

    private fun safeName(given: String?, mime: String): String {
        val name = given?.replace(Regex("[^\\p{L}\\p{N} ._()-]"), "_")?.trim(' ', '.')?.takeLast(120)
        val extension = MimeTypeMap.getSingleton().getExtensionFromMimeType(mime) ?: mime.substringAfter('/')
        if (name.isNullOrEmpty()) return "Shared file.$extension"
        return if (name.contains('.')) name else "$name.$extension"
    }

    /** Copies Dart never took (NEFORUM was closed first). */
    private fun deleteOld(root: File) {
        val before = System.currentTimeMillis() - KEEP_MS
        root.listFiles()?.forEach { if (it.lastModified() < before) it.deleteRecursively() }
    }
}
