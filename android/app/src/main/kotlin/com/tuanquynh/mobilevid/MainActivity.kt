package com.tuanquynh.mobilevid

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hosts the "mobilevid/storage" channel the file browser uses: access to
 * the shared media folders, their paths, and telling the media index about
 * files the app writes there.
 */
class MainActivity : FlutterActivity() {
    private var pendingAccess: MethodChannel.Result? = null

    /** Permissions that let the app read photos, videos and sounds. */
    private val mediaPermissions: Array<String>
        get() = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            arrayOf(
                Manifest.permission.READ_MEDIA_IMAGES,
                Manifest.permission.READ_MEDIA_VIDEO,
                Manifest.permission.READ_MEDIA_AUDIO,
            )
        } else {
            arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE)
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

    private companion object {
        const val CHANNEL = "mobilevid/storage"
        const val REQUEST_MEDIA = 4107
    }
}
