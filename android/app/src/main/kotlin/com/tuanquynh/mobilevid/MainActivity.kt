package com.tuanquynh.mobilevid

import android.Manifest
import android.content.ContentUris
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Hosts the "mobilevid/storage" channel the file browser uses: access to
 * the shared media folders, their paths, telling the media index about
 * files the app writes there, and deleting files.
 */
class MainActivity : FlutterActivity() {
    private var pendingAccess: MethodChannel.Result? = null
    private var pendingDelete: MethodChannel.Result? = null

    /** Permissions that let the app read photos, videos and sounds. */
    private val mediaPermissions: Array<String>
        get() = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            arrayOf(
                Manifest.permission.READ_MEDIA_IMAGES,
                Manifest.permission.READ_MEDIA_VIDEO,
                Manifest.permission.READ_MEDIA_AUDIO,
            )
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE)
        } else {
            // Android 10 and older delete and move files with this.
            arrayOf(
                Manifest.permission.READ_EXTERNAL_STORAGE,
                Manifest.permission.WRITE_EXTERNAL_STORAGE,
            )
        }

    private fun hasMediaAccess() = mediaPermissions.all {
        checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "mediaAccess" -> result.success(accessState())
                    "requestMediaAccess" -> requestAccess(result)
                    "openAppSettings" -> {
                        startActivity(
                            Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.fromParts("package", packageName, null),
                            ),
                        )
                        result.success(null)
                    }
                    "publicDirectory" -> {
                        val type = when (call.argument<String>("type")) {
                            "music" -> Environment.DIRECTORY_MUSIC
                            else -> Environment.DIRECTORY_DOWNLOADS
                        }
                        @Suppress("DEPRECATION")
                        result.success(
                            Environment.getExternalStoragePublicDirectory(type).absolutePath,
                        )
                    }
                    "storageRoot" -> {
                        @Suppress("DEPRECATION")
                        result.success(Environment.getExternalStorageDirectory().absolutePath)
                    }
                    "scanFile" -> {
                        val path = call.argument<String>("path")
                        if (path == null) {
                            result.success(null)
                        } else {
                            MediaScannerConnection.scanFile(this, arrayOf(path), null) { _, _ ->
                                runOnUiThread { result.success(null) }
                            }
                        }
                    }
                    "sdkInt" -> result.success(Build.VERSION.SDK_INT)
                    "deleteFiles" ->
                        deleteFiles(call.argument<List<String>>("paths") ?: emptyList(), result)
                    else -> result.notImplemented()
                }
            }
    }

    /** granted, denied (may ask again) or blocked (only Settings helps). */
    private fun accessState(): String = when {
        hasMediaAccess() -> "granted"
        else -> "denied"
    }

    private fun requestAccess(result: MethodChannel.Result) {
        if (hasMediaAccess()) {
            result.success("granted")
            return
        }
        pendingAccess?.success(accessState())
        pendingAccess = result
        requestPermissions(mediaPermissions, REQUEST_MEDIA)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_MEDIA) return
        val result = pendingAccess ?: return
        pendingAccess = null
        val state = when {
            hasMediaAccess() -> "granted"
            // After a refusal the system stops asking: only Settings helps.
            mediaPermissions.none { shouldShowRequestPermissionRationale(it) } -> "blocked"
            else -> "denied"
        }
        result.success(state)
    }

    /**
     * Deletes the files at [paths] for good. From Android 11 the app may
     * only delete other apps' media after the system asks the person, so
     * this shows that system dialog once for them all; it answers when the
     * dialog closes, whatever was chosen. The caller checks which are gone.
     */
    private fun deleteFiles(paths: List<String>, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            val files = MediaStore.Files.getContentUri("external")
            for (p in paths) {
                if (File(p).delete()) {
                    contentResolver.delete(files, "${MediaStore.MediaColumns.DATA}=?", arrayOf(p))
                }
            }
            result.success(null)
            return
        }
        val uris = mediaUris(paths)
        // Files the media index does not know, such as the app's own.
        for (p in paths) if (p !in uris) File(p).delete()
        if (uris.isEmpty()) {
            result.success(null)
            return
        }
        pendingDelete?.success(null)
        pendingDelete = result
        try {
            val request = MediaStore.createDeleteRequest(contentResolver, uris.values.toList())
            startIntentSenderForResult(request.intentSender, REQUEST_DELETE, null, 0, 0, 0)
        } catch (e: Exception) {
            pendingDelete = null
            result.error("delete", e.message, null)
        }
    }

    /** The media index's entries for [paths], by path. */
    private fun mediaUris(paths: List<String>): Map<String, Uri> {
        val out = mutableMapOf<String, Uri>()
        val volume = MediaStore.VOLUME_EXTERNAL
        val collections = listOf(
            MediaStore.Images.Media.getContentUri(volume),
            MediaStore.Video.Media.getContentUri(volume),
            MediaStore.Audio.Media.getContentUri(volume),
        )
        val columns = arrayOf(MediaStore.MediaColumns._ID, MediaStore.MediaColumns.DATA)
        for (collection in collections) {
            for (chunk in paths.chunked(500)) {
                val where = "${MediaStore.MediaColumns.DATA} IN (${chunk.joinToString(",") { "?" }})"
                contentResolver.query(collection, columns, where, chunk.toTypedArray(), null)
                    ?.use { c ->
                        while (c.moveToNext()) {
                            out[c.getString(1)] = ContentUris.withAppendedId(collection, c.getLong(0))
                        }
                    }
            }
        }
        return out
    }

    @Deprecated("Activity results still arrive here for intent senders.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_DELETE) return
        pendingDelete?.success(null)
        pendingDelete = null
    }

    private companion object {
        const val CHANNEL = "mobilevid/storage"
        const val REQUEST_MEDIA = 4107
        const val REQUEST_DELETE = 4108
    }
}
