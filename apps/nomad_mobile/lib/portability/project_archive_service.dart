import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:nomad_core/nomad_core.dart';
import '../android_build/artifact_delivery_service.dart';
import 'archive_exporter.dart';
import 'archive_importer.dart';
import 'archive_inspection_result.dart';

/// Staged archive awaiting user confirmation from inspection dialog.
class StagedArchive {
  final String filePath;
  final String fileName;
  final List<int> bytes;
  final ArchiveInspectionResult inspection;

  const StagedArchive({
    required this.filePath,
    required this.fileName,
    required this.bytes,
    required this.inspection,
  });
}

/// Service orchestrating archive export, native file picking, pre-import
/// inspection, and archive import.
class ProjectArchiveService {
  final ProjectRepository projectRepository;
  final WorkspaceRepository workspaceRepository;
  final FileContentRepository fileContentRepository;
  final MethodChannel channel;

  final ArchiveImporter _importer;
  final ArchiveExporter _exporter;

  static const MethodChannel _defaultChannel =
      MethodChannel('com.nomadlab.nomad_mobile/artifact_delivery');

  ProjectArchiveService({
    required this.projectRepository,
    required this.workspaceRepository,
    required this.fileContentRepository,
    MethodChannel? channel,
  })  : channel = channel ?? _defaultChannel,
        _importer = ArchiveImporter(
          projectRepository: projectRepository,
          workspaceRepository: workspaceRepository,
          contentRepository: fileContentRepository,
        ),
        _exporter = ArchiveExporter(
          workspaceRepository: workspaceRepository,
          contentRepository: fileContentRepository,
        );

  /// Prompts user to pick a ZIP archive using the platform file picker,
  /// copies it to a safe cache directory, and inspects its contents.
  ///
  /// Returns null if the user cancelled the file picker.
  Future<StagedArchive?> pickAndInspectArchive() async {
    final result = await channel.invokeMethod<Map<dynamic, dynamic>>('pickZipArchive');
    if (result == null || result['cancelled'] == true) {
      return null;
    }

    final filePath = result['filePath'] as String?;
    final fileName = (result['fileName'] as String?) ?? 'archive.zip';

    if (filePath == null || filePath.isEmpty) {
      throw const FormatException('No file path returned from file picker');
    }

    final file = File(filePath);
    if (!await file.exists()) {
      throw FileSystemException('Picked archive file does not exist', filePath);
    }

    final bytes = await file.readAsBytes();
    final inspection = _importer.inspectArchive(bytes, fallbackName: fileName);

    return StagedArchive(
      filePath: filePath,
      fileName: fileName,
      bytes: bytes,
      inspection: inspection,
    );
  }

  /// Executes import for a previously staged archive after user preview/confirmation.
  ///
  /// Cleans up the staged temporary file after extraction.
  Future<Project> executeImport({
    required StagedArchive staged,
    required ProjectType projectType,
    required String projectName,
  }) async {
    try {
      final project = await _importer.importProject(
        bytes: staged.bytes,
        projectName: projectName,
        projectType: projectType,
        rootPrefix: staged.inspection.rootPrefix,
      );
      return project;
    } finally {
      _safelyDeleteTempFile(staged.filePath);
    }
  }

  /// Discards a staged archive and cleans up temporary disk storage.
  void discardStagedArchive(StagedArchive staged) {
    _safelyDeleteTempFile(staged.filePath);
  }

  /// Exports a project to a temporary ZIP archive and triggers SAF creation.
  Future<ExportResult> exportProject(
    Project project, {
    String? suggestedName,
  }) async {
    final snapshot = await _exporter.exportProject(project);

    final cacheDir = await _getExportsDirectory();
    final sanitizedProjectName = project.name.replaceAll(RegExp(r'[^\w\.-]'), '_');
    final defaultFileName = '$sanitizedProjectName.nomad.zip';
    final actualSuggestedName = suggestedName ?? defaultFileName;

    final tempFile = File(p.join(cacheDir.path, '${DateTime.now().millisecondsSinceEpoch}_$defaultFileName'));
    await tempFile.writeAsBytes(snapshot.zipBytes, flush: true);

    try {
      final result = await channel.invokeMethod<Map<dynamic, dynamic>>(
        'exportZipArchive',
        {
          'sourcePath': tempFile.path,
          'suggestedName': actualSuggestedName,
        },
      );

      return ExportResult(
        success: result?['success'] as bool? ?? false,
        cancelled: result?['cancelled'] as bool? ?? false,
        message: result?['message'] as String? ?? 'Unknown result',
        destinationUri: result?['destinationUri'] as String?,
      );
    } on PlatformException catch (e) {
      return ExportResult(
        success: false,
        cancelled: false,
        message: e.message ?? 'Platform error during export',
      );
    } catch (e) {
      return ExportResult(
        success: false,
        cancelled: false,
        message: 'Unexpected error: $e',
      );
    } finally {
      // Temporary cache file can be cleaned up after SAF copy completes.
      _safelyDeleteTempFile(tempFile.path);
    }
  }

  /// Exports a project and invokes the native Android share sheet.
  Future<ShareResult> shareProject(Project project, {String? title}) async {
    final snapshot = await _exporter.exportProject(project);

    final cacheDir = await _getExportsDirectory();
    final sanitizedProjectName = project.name.replaceAll(RegExp(r'[^\w\.-]'), '_');
    final fileName = '$sanitizedProjectName.nomad.zip';

    final tempFile = File(p.join(cacheDir.path, fileName));
    await tempFile.writeAsBytes(snapshot.zipBytes, flush: true);

    try {
      final result = await channel.invokeMethod<Map<dynamic, dynamic>>(
        'shareZipArchive',
        {
          'filePath': tempFile.path,
          'title': title ?? 'Share ${project.name}',
        },
      );

      return ShareResult(
        launched: result?['launched'] as bool? ?? false,
        message: result?['message'] as String? ?? 'Unknown result',
      );
    } on PlatformException catch (e) {
      return ShareResult(
        launched: false,
        message: e.message ?? 'Platform error during share',
      );
    } catch (e) {
      return ShareResult(
        launched: false,
        message: 'Unexpected error: $e',
      );
    }
  }

  Future<Directory> _getExportsDirectory() async {
    final cacheDir = await getTemporaryDirectory();
    final exportsDir = Directory(p.join(cacheDir.path, 'nomad_exports'));
    if (!await exportsDir.exists()) {
      await exportsDir.create(recursive: true);
    }
    return exportsDir;
  }

  void _safelyDeleteTempFile(String path) {
    try {
      final file = File(path);
      if (file.existsSync()) {
        file.deleteSync();
      }
    } catch (_) {
      // Best-effort cleanup
    }
  }
}
