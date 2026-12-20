package com.nomadlab.nomad_mobile

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.webkit.MimeTypeMap
import androidx.activity.result.ActivityResultLauncher
import androidx.activity.result.contract.ActivityResultContracts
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
        private const val CHANNEL = "com.nomadlab.nomad_mobile/artifact_delivery"
        private const val PROVIDER_AUTHORITY = "com.nomadlab.nomad_mobile.fileprovider"
        private const val ARTIFACT_DIR = "nomad_builds"
        private const val BUFFER_SIZE = 8192
    }

    private var methodChannel: MethodChannel? = null
    private var exportLauncher: ActivityResultLauncher<Intent>? = null
    private var installLauncher: ActivityResultLauncher<Intent>? = null
    private var pendingExportSource: File? = null
    private var pendingExportResult: MethodChannel.Result? = null
    private var pendingInstallResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Register activity result launchers before any lifecycle use
        exportLauncher = registerForActivityResult(
            ActivityResultContracts.StartActivityForResult()
        ) { result ->
            handleExportResult(result.resultCode, result.data)
        }

        installLauncher = registerForActivityResult(
            ActivityResultContracts.StartActivityForResult()
        ) { result ->
            handleInstallResult(result.resultCode)
        }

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

    // ─── Path Security Validation (§2.3) ─────────────────────

    /**
     * Validates that [filePath] is inside the permitted artifact directory,
     * is a regular existing file, and returns the canonical File object.
     * Returns null if validation fails.
     */
    private fun validateArtifactPath(filePath: String): File? {
        val file = File(filePath)
        if (!file.exists() || !file.isFile) return null

        val canonicalPath = try {
            file.canonicalPath
        } catch (e: IOException) {
            return null
        }

        // Build the expected artifact directory prefix
        val artifactDir = File(cacheDir, ARTIFACT_DIR)
        val artifactDirPath = try {
            artifactDir.canonicalPath
        } catch (e: IOException) {
            return null
        }

        if (!canonicalPath.startsWith(artifactDirPath)) {
            android.util.Log.w("ArtifactBridge", "Rejected path outside artifact dir: ")
            return null
        }

        if (file.length() == 0L) {
            android.util.Log.w("ArtifactBridge", "Rejected empty artifact: ")
            return null
        }

        return file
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
            exportLauncher?.launch(intent)
        } catch (e: Exception) {
            pendingExportSource = null
            pendingExportResult = null
            result.error("EXPORT_LAUNCH_FAILED", "Failed to launch document picker: ", null)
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
            } ?: throw IOException("Failed to open output stream for URI: ")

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
                "message" to "Export failed: "
            ))
        } catch (e: Exception) {
            result?.success(mapOf(
                "success" to false,
                "cancelled" to false,
                "message" to "Unexpected error during export: "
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
            result.error("URI_FAILED", "Cannot create content URI for file: ", null)
            return
        }

        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(contentUri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }

        pendingInstallResult = result

        try {
            installLauncher?.launch(intent)
        } catch (e: Exception) {
            pendingInstallResult = null
            result.error("INSTALL_LAUNCH_FAILED", "Failed to launch installer: ", null)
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
            result.error("URI_FAILED", "Cannot create content URI: ", null)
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
                "message" to "No application available to handle sharing: "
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
                data = Uri.parse("package:")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.error("SETTINGS_FAILED", "Could not open settings: ", null)
        }
    }
}
