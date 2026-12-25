package com.nomadlab.nomad_mobile

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.OpenableColumns
import android.provider.Settings
import android.util.Log
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.IOException
import java.util.UUID

class MainActivity : FlutterActivity() {

    companion object {
        private const val TAG = "ArtifactDeliveryBridge"
        private const val CHANNEL = "com.nomadlab.nomad_mobile/artifact_delivery"
        internal const val PROVIDER_AUTHORITY = "com.nomadlab.nomad_mobile.fileprovider"
        internal const val ARTIFACT_DIR = ArtifactPathValidator.ARTIFACT_DIR
        internal const val EXPORTS_DIR = "nomad_exports"
        internal const val IMPORTS_DIR = "nomad_imports"
        private const val BUFFER_SIZE = 8192

        private const val REQUEST_CODE_EXPORT = 1001
        private const val REQUEST_CODE_INSTALL = 1002
        private const val REQUEST_CODE_PICK_ZIP = 1003
        private const val REQUEST_CODE_EXPORT_ZIP = 1004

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
    private var pendingPickZipResult: MethodChannel.Result? = null
    private var pendingExportZipSource: File? = null
    private var pendingExportZipResult: MethodChannel.Result? = null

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
                // AL-14 Portability Channels
                "pickZipArchive" -> handlePickZipArchive(result)
                "exportZipArchive" -> handleExportZipArchive(call, result)
                "shareZipArchive" -> handleShareZipArchive(call, result)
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
            REQUEST_CODE_PICK_ZIP -> handlePickZipResult(resultCode, data)
            REQUEST_CODE_EXPORT_ZIP -> handleExportZipResult(resultCode, data)
        }
    }

    // ─── Path Security Validation (§2.3, AL10.1.2) ───────────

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

    internal fun validateExportZipPath(filePath: String): File? {
        val exportsDir = File(cacheDir, EXPORTS_DIR)
        if (!exportsDir.exists()) {
            exportsDir.mkdirs()
        }
        val file = File(filePath)
        if (!file.exists() || !file.isFile || file.length() == 0L) {
            return null
        }
        val canonicalFile = try { file.canonicalFile } catch (_: IOException) { return null }
        val canonicalRoot = try { exportsDir.canonicalFile } catch (_: IOException) { return null }
        if (!canonicalFile.path.startsWith(canonicalRoot.path + File.separator)) {
            return null
        }
        return canonicalFile
    }

    // ─── Export APK (SAF ACTION_CREATE_DOCUMENT) ──────────────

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
            }
            result?.success(mapOf(
                "success" to true,
                "cancelled" to false,
                "message" to "Artifact exported successfully.",
                "destinationUri" to destUri.toString()
            ))
        } catch (e: Exception) {
            result?.success(mapOf(
                "success" to false,
                "cancelled" to false,
                "message" to "Failed to write export file: ${e.message}"
            ))
        }
    }

    // ─── AL-14: ZIP Archive Pick (SAF ACTION_OPEN_DOCUMENT) ──

    private fun handlePickZipArchive(result: MethodChannel.Result) {
        pendingPickZipResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf(
                "application/zip",
                "application/x-zip-compressed",
                "application/octet-stream"
            ))
        }

        try {
            startActivityForResult(intent, REQUEST_CODE_PICK_ZIP)
        } catch (e: Exception) {
            pendingPickZipResult = null
            result.error("PICK_LAUNCH_FAILED", "Failed to open document picker: ${e.message}", null)
        }
    }

    private fun handlePickZipResult(resultCode: Int, data: Intent?) {
        val result = pendingPickZipResult
        pendingPickZipResult = null

        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            result?.success(mapOf(
                "success" to false,
                "cancelled" to (resultCode == Activity.RESULT_CANCELED),
                "message" to if (resultCode == Activity.RESULT_CANCELED) "Import cancelled by user." else "No file selected."
            ))
            return
        }

        val sourceUri: Uri = data.data!!
        try {
            val importsDir = File(cacheDir, IMPORTS_DIR)
            if (!importsDir.exists()) {
                importsDir.mkdirs()
            }

            var displayName = "imported_project.zip"
            contentResolver.query(sourceUri, null, null, null, null)?.use { cursor ->
                val nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (nameIndex != -1 && cursor.moveToFirst()) {
                    val name = cursor.getString(nameIndex)
                    if (!name.isNullOrBlank()) {
                        displayName = name
                    }
                }
            }

            val stagingFile = File(importsDir, "${UUID.randomUUID()}.zip")
            contentResolver.openInputStream(sourceUri)?.use { input ->
                FileOutputStream(stagingFile).use { output ->
                    val buffer = ByteArray(BUFFER_SIZE)
                    var bytesRead: Int
                    while (input.read(buffer).also { bytesRead = it } != -1) {
                        output.write(buffer, 0, bytesRead)
                    }
                    output.flush()
                }
            }

            result?.success(mapOf(
                "success" to true,
                "cancelled" to false,
                "filePath" to stagingFile.absolutePath,
                "fileName" to displayName,
                "message" to "Archive staged successfully."
            ))
        } catch (e: Exception) {
            result?.success(mapOf(
                "success" to false,
                "cancelled" to false,
                "message" to "Failed to read selected archive: ${e.message}"
            ))
        }
    }

    // ─── AL-14: ZIP Archive Export (SAF ACTION_CREATE_DOCUMENT)

    private fun handleExportZipArchive(call: MethodCall, result: MethodChannel.Result) {
        val sourcePath = call.argument<String>("sourcePath")
        val suggestedName = call.argument<String>("suggestedName") ?: "project.zip"

        if (sourcePath == null) {
            result.error("INVALID_ARG", "sourcePath is required", null)
            return
        }

        val sourceFile = validateExportZipPath(sourcePath)
        if (sourceFile == null) {
            result.error("INVALID_PATH", "Source ZIP is outside permitted export directory.", null)
            return
        }

        pendingExportZipSource = sourceFile
        pendingExportZipResult = result

        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/zip"
            putExtra(Intent.EXTRA_TITLE, suggestedName)
        }

        try {
            startActivityForResult(intent, REQUEST_CODE_EXPORT_ZIP)
        } catch (e: Exception) {
            pendingExportZipSource = null
            pendingExportZipResult = null
            result.error("EXPORT_LAUNCH_FAILED", "Failed to launch document creator: ${e.message}", null)
        }
    }

    private fun handleExportZipResult(resultCode: Int, data: Intent?) {
        val sourceFile = pendingExportZipSource
        val result = pendingExportZipResult

        pendingExportZipSource = null
        pendingExportZipResult = null

        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            result?.success(mapOf(
                "success" to false,
                "cancelled" to (resultCode == Activity.RESULT_CANCELED),
                "message" to if (resultCode == Activity.RESULT_CANCELED) "Export cancelled by user." else "No destination selected."
            ))
            return
        }

        val destUri: Uri = data.data!!
        try {
            contentResolver.openOutputStream(destUri)?.use { output ->
                FileInputStream(sourceFile).use { input ->
                    val buffer = ByteArray(BUFFER_SIZE)
                    var bytesRead: Int
                    while (input.read(buffer).also { bytesRead = it } != -1) {
                        output.write(buffer, 0, bytesRead)
                    }
                    output.flush()
                }
            }
            result?.success(mapOf(
                "success" to true,
                "cancelled" to false,
                "message" to "Project ZIP exported successfully.",
                "destinationUri" to destUri.toString()
            ))
        } catch (e: Exception) {
            result?.success(mapOf(
                "success" to false,
                "cancelled" to false,
                "message" to "Failed to write project ZIP: ${e.message}"
            ))
        }
    }

    // ─── AL-14: ZIP Archive Share (ACTION_SEND with FileProvider)

    private fun handleShareZipArchive(call: MethodCall, result: MethodChannel.Result) {
        val filePath = call.argument<String>("filePath")
        val title = call.argument<String>("title") ?: "Share Project ZIP"

        if (filePath == null) {
            result.error("INVALID_ARG", "filePath is required", null)
            return
        }

        val file = validateExportZipPath(filePath)
        if (file == null) {
            result.error("INVALID_PATH", "File is not in permitted exports directory.", null)
            return
        }

        val contentUri: Uri = try {
            FileProvider.getUriForFile(this, PROVIDER_AUTHORITY, file)
        } catch (e: IllegalArgumentException) {
            result.error("URI_FAILED", "Cannot create content URI: ${e.message}", null)
            return
        }

        val shareIntent = Intent(Intent.ACTION_SEND).apply {
            type = "application/zip"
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
                "message" to "No app available to handle ZIP sharing: ${e.message}"
            ))
        }
    }

    // ─── Install APK (ACTION_VIEW Intent) ────────────────────

    private fun handleInstallPackage(call: MethodCall, result: MethodChannel.Result) {
        val filePath = call.argument<String>("filePath")
        if (filePath == null) {
            result.error("INVALID_ARG", "filePath is required", null)
            return
        }

        val file = validateArtifactPath(filePath)
        if (file == null) {
            result.error("INVALID_PATH", "File is not a valid artifact or is outside the permitted directory.", null)
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            if (!packageManager.canRequestPackageInstalls()) {
                result.success(mapOf(
                    "launched" to false,
                    "requiresPermission" to true,
                    "cancelled" to false,
                    "message" to "App does not have permission to install packages from unknown sources."
                ))
                return
            }
        }

        val contentUri: Uri = try {
            FileProvider.getUriForFile(this, PROVIDER_AUTHORITY, file)
        } catch (e: IllegalArgumentException) {
            result.error("URI_FAILED", "Cannot create content URI: ${e.message}", null)
            return
        }

        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(contentUri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }

        try {
            startActivity(intent)
            result.success(mapOf(
                "launched" to true,
                "requiresPermission" to false,
                "cancelled" to false,
                "message" to "Package installer launched."
            ))
        } catch (e: Exception) {
            result.success(mapOf(
                "launched" to false,
                "requiresPermission" to false,
                "cancelled" to false,
                "message" to "Failed to launch installer: ${e.message}"
            ))
        }
    }

    private fun handleInstallResult(resultCode: Int) {
        val result = pendingInstallResult
        pendingInstallResult = null
        result?.success(mapOf(
            "launched" to true,
            "requiresPermission" to false,
            "cancelled" to (resultCode == Activity.RESULT_CANCELED),
            "message" to "Installer launched."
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
            result.success(true)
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
