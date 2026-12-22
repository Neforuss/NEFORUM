package org.neforum.neforum_app

import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Parcelable
import android.os.Build
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.security.MessageDigest
import java.util.UUID
import java.util.concurrent.Executor

class IncomingShareChannel(private val context: Context) {
    fun register(messenger: BinaryMessenger) {
        outgoing = MethodChannel(messenger, NAME)
        outgoing?.setMethodCallHandler { call, result -> handle(call, result) }
    }

    fun handle(intent: Intent?, io: Executor, main: android.os.Handler) {
        if (intent == null) return
        val action = intent.action
        if (action != Intent.ACTION_SEND && action != Intent.ACTION_SEND_MULTIPLE) return
        val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
            ?: intent.getStringExtra(Intent.EXTRA_TEXT)
        val uris = mutableListOf<Uri>()
        if (action == Intent.ACTION_SEND) {
            val uri = intent.getParcelableExtra<Parcelable>(Intent.EXTRA_STREAM) as? Uri
            if (uri != null) uris.add(uri)
        } else {
            val values = intent.getParcelableArrayListExtra<Parcelable>(Intent.EXTRA_STREAM)
            if (values != null) for (value in values) (value as? Uri)?.let { uris.add(it) }
        }
        if (text.isNullOrEmpty() && uris.isEmpty()) return
        val fingerprint = fingerprint(text, uris)
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val last = prefs.getLong("seen.$fingerprint", 0L)
        if (last != 0L && System.currentTimeMillis() - last < 30_000L) {
            intent.action = null
            intent.removeExtra(Intent.EXTRA_TEXT)
            intent.removeExtra(Intent.EXTRA_STREAM)
            return
        }
        prefs.edit().putLong("seen.$fingerprint", System.currentTimeMillis()).apply()
        io.execute {
            val files = mutableListOf<Map<String, String>>()
            val skipped = mutableListOf<String>()
            for (uri in uris) {
                if (uri.scheme != "content") {
                    uriName(uri)?.let { skipped.add(it) }
                    continue
                }
                if (uri.authority == HandoffFileProvider.authority(context)) {
                    uriName(uri)?.let { skipped.add(it) }
                    continue
                }
                val resolver = context.contentResolver
                val mime = resolver.getType(uri) ?: intent.type
                if (mime == null || (!mime.startsWith("image/") && !mime.startsWith("video/"))) {
                    uriName(uri, resolver)?.let { skipped.add(it) }
                    continue
                }
                try {
                    val name = safeName(uriName(uri, resolver), mime)
                    val incoming = File(File(context.filesDir, "incoming_shares").apply { mkdirs() }, name)
                    resolver.openInputStream(uri)?.use { input ->
                        FileOutputStream(incoming).use { output -> input.copyTo(output) }
                    } ?: throw java.io.FileNotFoundException(uri.toString())
                    files.add(mapOf(
                        "path" to incoming.absolutePath,
                        "mimeType" to mime,
                        "fileName" to name
                    ))
                } catch (_: Exception) {
                    uriName(uri, resolver)?.let { skipped.add(it) }
                }
            }
            val map = buildMap<String, Any?> {
                put("shareId", shareId)
                if (!text.isNullOrEmpty()) put("text", text)
                put("files", files)
                put("skippedFiles", skipped)
            }
            synchronized(queueLock) {
                pending[shareId] = map
                queue.add(shareId)
            }
            main.post {
                outgoing?.invokeMethod("incoming", map)
                intent.action = null
                intent.removeExtra(Intent.EXTRA_TEXT)
                intent.removeExtra(Intent.EXTRA_STREAM)
            }
        }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "acknowledge") {
            val shareId = call.arguments as? String
            if (shareId != null) {
                synchronized(queueLock) {
                    queue.remove(shareId)
                    pending.remove(shareId)
                }
            }
            result.success(null)
            return
        }
        if (call.method != "takePending") {
            result.notImplemented()
            return
        }
        val shareId = synchronized(queueLock) {
            if (queue.isEmpty()) null else queue.removeAt(0)
        }
        val map = shareId?.let { synchronized(queueLock) { pending.remove(it) } }
        result.success(map)
    }

    private fun uriName(uri: Uri, resolver: ContentResolver? = null): String? {
        if (resolver != null) {
            resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (index >= 0) return cursor.getString(index)
                }
            }
        }
        return uri.lastPathSegment
    }

    private fun safeName(given: String?, mime: String?): String {
        var name = given?.replace(Regex("[\\\\/\\u0000]"), "_")?.trim()?.take(180)
        if (name.isNullOrEmpty() || name == "." || name == "..") {
            val ext = extension(mime)
            name = "shared-${UUID.randomUUID()}.$ext"
        } else {
            val ext = extension(mime)
            val dot = name.lastIndexOf('.')
            if (dot < 0 && ext.isNotEmpty()) name = "$name.$ext"
        }
        return name
    }

    private fun extension(mime: String?): String = when {
        mime?.startsWith("image/jpeg") == true -> "jpg"
        mime?.startsWith("image/png") == true -> "png"
        mime?.startsWith("image/gif") == true -> "gif"
        mime?.startsWith("image/webp") == true -> "webp"
        mime?.startsWith("video/mp4") == true -> "mp4"
        mime?.startsWith("video/webm") == true -> "webm"
        mime?.startsWith("video/") == true -> "video"
        mime?.startsWith("image/") == true -> "image"
        else -> "file"
    }

    companion object {
        const val NAME = "neforum/incoming_share"
        private const val PREFS = "neforum.incoming_share"
        private val queueLock = Any()
        private val queue = mutableListOf<String>()
        private val pending = mutableMapOf<String, Map<String, Any?>>()
        private var outgoing: MethodChannel? = null

        private fun fingerprint(text: String?, uris: List<Uri>): String {
            val value = listOf(text ?: "", uris.joinToString("|") { it.toString() }).joinToString("\n")
            val digest = MessageDigest.getInstance("SHA-256").digest(value.toByteArray(Charsets.UTF_8))
            return digest.joinToString("") { "%02x".format(it) }
        }
    }
}
