package com.nomadlab.nomad_mobile

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.IOException

class MainActivity : FlutterActivity() {
    companion object {
        private const val TAG = "ArtifactDeliveryBridge"
        private const val CHANNEL = "com.nomadlab.nomad_mobile/artifact_delivery"
        internal const val PROVIDER_AUTHORITY = "com.nomadlab.nomad_mobile.fileprovider"
        internal const val ARTIFACT_DIR = ArtifactPathValidator.ARTIFACT_DIR
        private const val BUFFER_SIZE = 8192

        private const val REQUEST_CODE_EXPORT = 1001
        private const val REQUEST_CODE_INSTALL = 1002

        /**
         * Backward-compatible delegation to [ArtifactPathValidator.validateArtifactPath].
         */
        internal fun validateArtifactPath(artifactRootDir: File, filePath: String): File? {
            return ArtifactPathValidator.validateArtifactPath(artifactRootDir, filePath)
        }
    }

    private var methodChannel: MethodChannel? = null
    private var pendingExportSource: File? = null
    private var pendingExportResult: MethodChannel.Result? = null
    private var pendingInstallResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        methodChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        )
        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "exportArtifact" -> handleExportArtifact(call, result)
                "installPackage" -> handleInstallPackage(call, result)
                "shareArtifact" -> handleShareArtifact(call, result)
                "canRequestPackageInstalls" -> handleCanRequestInstalls(result)
                "openInstallPermissionSettings" -> handleOpenInstallSettings(result)
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            REQUEST_CODE_EXPORT -> handleExportResult(resultCode, data)
            REQUEST_CODE_INSTALL -> handleInstallResult(resultCode)
        }
    }

    // ─── Path Security Validation (§2.3, AL10.1.2) ───────────

    /**
     * Instance wrapper delegating to companion validator with the app cacheDir.
     */
    internal fun validateArtifactPath(filePath: String): File? {
        val artifactDir = File(cacheDir, ARTIFACT_DIR)
        if (!artifactDir.exists()) {
            artifactDir.mkdirs()
        }
        val validated = ArtifactPathValidator.validateArtifactPath(artifactDir, filePath)
        if (validated == null) {
            Log.w(TAG, "Rejected invalid or out-of-bounds artifact path: $filePath")
        }
        return validated
    }

    // ─── Export (SAF ACTION_CREATE_DOCUMENT) ─────────────────

    private fun handleExportArtifact(call: MethodCall, result: MethodChannel.Result) {
        val sourcePath = call.argument<String>("sourcePath")
        val suggestedName = call.argument<String>("suggestedName") ?: "app.apk"

        if (sourcePath == null) {
            result.error("INVALID_ARG", "sourcePath is required", null)
            return
        }

        val sourceFile = validateArtifactPath(sourcePath)
        if (sourceFile == null) {
            result.error(
                "INVALID_PATH",
                "Source file is not a valid artifact or is outside the permitted directory.",
                null
            )
            return
        }

        pendingExportSource = sourceFile
        pendingExportResult = result

        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/vnd.android.package-archive"
            putExtra(Intent.EXTRA_TITLE, suggestedName)
        }

        try {
            startActivityForResult(intent, REQUEST_CODE_EXPORT)
        } catch (e: Exception) {
            pendingExportSource = null
            pendingExportResult = null
            result.error("EXPORT_LAUNCH_FAILED", "Failed to launch document picker: ${e.message}", null)
        }
    }

    private fun handleExportResult(resultCode: Int, data: Intent?) {
        val sourceFile = pendingExportSource
        val result = pendingExportResult

        pendingExportSource = null
        pendingExportResult = null

        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            // User cancelled or no URI returned
            result?.success(mapOf(
                "success" to false,
                "cancelled" to (resultCode == Activity.RESULT_CANCELED),
                "message" to if (resultCode == Activity.RESULT_CANCELED) "Export cancelled by user." else "No destination selected."
            ))
            return
        }

        val destUri: Uri = data.data!!

        try {
            val resolver = contentResolver
            resolver.openOutputStream(destUri)?.use { output ->
                FileInputStream(sourceFile).use { input ->
                    val buffer = ByteArray(BUFFER_SIZE)
                    var bytesRead: Int
                    while (input.read(buffer).also { bytesRead = it } != -1) {
                        output.write(buffer, 0, bytesRead)
                    }
                    output.flush()
                }
            } ?: throw IOException("Failed to open output stream for URI: $destUri")

            result?.success(mapOf(
                "success" to true,
                "cancelled" to false,
                "message" to "Export completed successfully.",
                "destinationUri" to destUri.toString()
            ))
        } catch (e: IOException) {
            // Clean up partial file on failure
            try { contentResolver.delete(destUri, null, null) } catch (_: Exception) {}
            result?.success(mapOf(
                "success" to false,
                "cancelled" to false,
                "message" to "Export failed: ${e.message}"
            ))
        } catch (e: Exception) {
            result?.success(mapOf(
                "success" to false,
                "cancelled" to false,
                "message" to "Unexpected error during export: ${e.message}"
            ))
        }
    }

    // ─── Native Install (ACTION_VIEW with content URI) ────────

    private fun handleInstallPackage(call: MethodCall, result: MethodChannel.Result) {
        val filePath = call.argument<String>("filePath")
        if (filePath == null) {
            result.error("INVALID_ARG", "filePath is required", null)
            return
        }

        val file = validateArtifactPath(filePath)
        if (file == null) {
            result.error("INVALID_PATH", "File is not a valid artifact.", null)
            return
        }

        // Check install permission (Android 8.0+)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            if (!packageManager.canRequestPackageInstalls()) {
                result.success(mapOf(
                    "launched" to false,
                    "requiresPermission" to true,
                    "message" to "Installation from unknown sources is not permitted."
                ))
                return
            }
        }

        val contentUri: Uri = try {
            FileProvider.getUriForFile(this, PROVIDER_AUTHORITY, file)
        } catch (e: IllegalArgumentException) {
            result.error("URI_FAILED", "Cannot create content URI for file: ${e.message}", null)
            return
        }

        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(contentUri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }

        pendingInstallResult = result

        try {
            startActivityForResult(intent, REQUEST_CODE_INSTALL)
        } catch (e: Exception) {
            pendingInstallResult = null
            result.error("INSTALL_LAUNCH_FAILED", "Failed to launch installer: ${e.message}", null)
        }
    }

    private fun handleInstallResult(resultCode: Int) {
        val result = pendingInstallResult
        pendingInstallResult = null

        // Per §2.4: We report ONLY what we know — the intent was launched.
        // We do NOT claim installation succeeded.
        result?.success(mapOf(
            "launched" to true,
            "requiresPermission" to false,
            "cancelled" to (resultCode == Activity.RESULT_CANCELED),
            "message" to if (resultCode == Activity.RESULT_CANCELED)
                "Installer was cancelled. The artifact remains available."
            else
                "Installer launched. Installation outcome is determined by the system."
        ))
    }

    // ─── Native Share (ACTION_SEND with content URI) ─────────

    private fun handleShareArtifact(call: MethodCall, result: MethodChannel.Result) {
        val filePath = call.argument<String>("filePath")
        val title = call.argument<String>("title") ?: "Share APK"

        if (filePath == null) {
            result.error("INVALID_ARG", "filePath is required", null)
            return
        }

        val file = validateArtifactPath(filePath)
        if (file == null) {
            result.error("INVALID_PATH", "File is not a valid artifact.", null)
            return
        }

        val contentUri: Uri = try {
            FileProvider.getUriForFile(this, PROVIDER_AUTHORITY, file)
        } catch (e: IllegalArgumentException) {
            result.error("URI_FAILED", "Cannot create content URI: ${e.message}", null)
            return
        }

        val shareIntent = Intent(Intent.ACTION_SEND).apply {
            type = "application/vnd.android.package-archive"
            putExtra(Intent.EXTRA_STREAM, contentUri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }

        val chooser = Intent.createChooser(shareIntent, title).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }

        try {
            startActivity(chooser)
            result.success(mapOf(
                "launched" to true,
                "message" to "Share sheet opened."
            ))
        } catch (e: Exception) {
            result.success(mapOf(
                "launched" to false,
                "message" to "No application available to handle sharing: ${e.message}"
            ))
        }
    }

    // ─── Install Permission Helpers ──────────────────────────

    private fun handleCanRequestInstalls(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            result.success(packageManager.canRequestPackageInstalls())
        } else {
            result.success(true) // Pre-Android-8.0 doesn't require this permission
        }
    }

    private fun handleOpenInstallSettings(result: MethodChannel.Result) {
        try {
            val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                data = Uri.parse("package:$packageName")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.error("SETTINGS_FAILED", "Could not open settings: ${e.message}", null)
        }
    }
}
