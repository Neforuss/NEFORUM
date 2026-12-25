package org.neforum.neforum_app

import android.app.Activity
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * "neforum/clipboard" on Android (lib/platform/clipboard_media.dart): puts a
 * hand-off photo on the clipboard, so it can be pasted into another app that
 * takes pasted pictures. The PNG is written to NEFORUM's cache (replacing the
 * previous one) and the clipboard holds its HandoffFileProvider address;
 * Android lets the app that pastes it read it. Answers true when it is on
 * the clipboard. "readImage" gives the copied photos to "Paste photo".
 */
class ClipboardChannel(private val activity: Activity) {
    private val io = Executors.newSingleThreadExecutor()

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, NAME).setMethodCallHandler { call, result -> handle(call, result) }
    }

    companion object {
        const val NAME = "neforum/clipboard"
        private const val MAX_PHOTOS = 20
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "copyImage" -> copyImage(call, result)
            "copyHtml" -> copyHtml(call, result)
            "readImage" -> readImage(result)
            else -> result.notImplemented()
        }
    }

    /** 1.4.4: articles. Formatted text with its words as plain text. */
    private fun copyHtml(call: MethodCall, result: MethodChannel.Result) {
        val html = call.argument<String>("html") ?: ""
        val text = call.argument<String>("text") ?: ""
        if (html.isEmpty() && text.isEmpty()) {
            result.success(false)
            return
        }
        try {
            val clipboard = activity.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
            val clip = if (html.isEmpty()) ClipData.newPlainText("Text", text) else ClipData.newHtmlText("Text", text, html)
            clipboard.setPrimaryClip(clip)
            result.success(true)
        } catch (e: Exception) {
            result.success(false)
        }
    }

    /** The photos on the clipboard, up to 20, or null when there are none. */
    private fun readImage(result: MethodChannel.Result) {
        val clip = try {
            (activity.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager).primaryClip
        } catch (e: Exception) {
            null
        }
        val uris = if (clip == null) emptyList() else (0 until clip.itemCount).mapNotNull { clip.getItemAt(it).uri }
        if (uris.isEmpty()) {
            result.success(null)
            return
        }
        io.execute {
            val photos = ArrayList<Map<String, Any>>()
            for (uri in uris) {
                if (photos.size == MAX_PHOTOS) break
                // Only what another app shares: a file:// address on the
                // clipboard could name one of NEFORUM's own files.
                if (uri.scheme != "content") continue
                try {
                    val mime = activity.contentResolver.getType(uri) ?: continue
                    if (!mime.startsWith("image/")) continue
                    val bytes = activity.contentResolver.openInputStream(uri)?.use { it.readBytes() } ?: continue
                    if (bytes.isNotEmpty()) photos.add(mapOf("bytes" to bytes, "mime" to mime))
                } catch (e: Exception) {
                    // Gone, or the app that copied it no longer shares it.
                } catch (e: OutOfMemoryError) {
                    break
                }
            }
            activity.runOnUiThread { result.success(if (photos.isEmpty()) null else mapOf("photos" to photos)) }
        }
    }

    private fun copyImage(call: MethodCall, result: MethodChannel.Result) {
        val png = call.argument<ByteArray>("png")
        if (png == null || png.isEmpty()) {
            result.success(false)
            return
        }
        io.execute {
            val file = try {
                val folder = File(activity.cacheDir, "clipboard").apply { mkdirs() }
                folder.listFiles()?.forEach { it.delete() }
                File(folder, "photo-${System.currentTimeMillis()}.png").apply { writeBytes(png) }
            } catch (e: Exception) {
                null
            }
            activity.runOnUiThread {
                if (file == null) {
                    result.success(false)
                    return@runOnUiThread
                }
                try {
                    val clipboard = activity.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                    val uri = HandoffFileProvider.uriFor(activity, file)
                    clipboard.setPrimaryClip(ClipData.newUri(activity.contentResolver, "Photo", uri))
                    result.success(true)
                } catch (e: Exception) {
                    result.success(false)
                }
            }
        }
    }
}
