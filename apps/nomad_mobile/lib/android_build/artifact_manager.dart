import 'dart:io';

import 'package:nomad_core/nomad_core.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Represents an existing APK artifact stored on the host filesystem.
class ApkArtifact {
  final EntityId projectId;
  final String filePath;
  final int byteSize;
  final DateTime modifiedAt;

  const ApkArtifact({
    required this.projectId,
    required this.filePath,
    required this.byteSize,
    required this.modifiedAt,
  });

  String get fileName => p.basename(filePath);

  /// Human-friendly file size formatted in megabytes or kilobytes.
  String get formattedSize {
    if (byteSize < 1024 * 1024) {
      return '${(byteSize / 1024).toStringAsFixed(1)} KB';
    }
    return '${(byteSize / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

/// Manages build artifact persistence, indexing, and cleanup outside the SQLite workspace.
class ArtifactManager {
  static Directory? _productionBaseDirectory;
  final Directory baseDirectory;
  final int maxRetainedPerProject;

  /// Default constructor with optional [baseDirectory] injection.
  /// If [baseDirectory] is omitted, uses the configured production directory
  /// or falls back to system temporary directory with 'nomad_builds'.
  ArtifactManager({
    Directory? baseDirectory,
    this.maxRetainedPerProject = 3,
  }) : baseDirectory = baseDirectory ??
            _productionBaseDirectory ??
            Directory(p.join(Directory.systemTemp.path, 'nomad_builds'));

  /// Asynchronous factory resolving Android's true cache directory via [getTemporaryDirectory].
  /// Sets the global production base directory so any subsequent default instances
  /// also resolve to cacheDir/nomad_builds.
  static Future<ArtifactManager> create({
    int maxRetainedPerProject = 3,
  }) async {
    final baseDir = await resolveProductionDirectory();
    return ArtifactManager(
      baseDirectory: baseDir,
      maxRetainedPerProject: maxRetainedPerProject,
    );
  }

  /// Resolves the canonical production artifact root directory (`cacheDir/nomad_builds`)
  /// using path_provider's [getTemporaryDirectory].
  static Future<Directory> resolveProductionDirectory() async {
    final tempDir = await getTemporaryDirectory();
    final dir = Directory(p.join(tempDir.path, 'nomad_builds'));
    _productionBaseDirectory = dir;
    return dir;
  }

  /// Explicitly sets the production base directory override (used in testing or app init).
  static void setProductionBaseDirectory(Directory? directory) {
    _productionBaseDirectory = directory;
  }

  /// Gets the currently configured production base directory, if resolved.
  static Directory? get productionBaseDirectory => _productionBaseDirectory;

  /// Returns the target directory for a project's artifacts.
  Directory getProjectDir(EntityId projectId) {
    return Directory(p.join(baseDirectory.path, projectId.value));
  }

  /// Copies an APK produced by Gradle into the project's artifact directory,
  /// prunes older builds beyond [maxRetainedPerProject], and returns the new [ApkArtifact].
  ///
  /// If [customFileName] is provided:
  /// - Must end with `.apk`.
  /// - Must not contain path separators (`/`, `\`) or traversal elements (`..`).
  /// - If an existing artifact with this name exists, it is renamed with a timestamp
  ///   suffix to preserve build history before storing the new file.
  Future<ApkArtifact> storeArtifact({
    required EntityId projectId,
    required String sourceApkPath,
    String? customFileName,
  }) async {
    final sourceFile = File(sourceApkPath);
    if (!await sourceFile.exists()) {
      throw FileSystemException('Source APK not found', sourceApkPath);
    }
    final projectDir = getProjectDir(projectId);
    await projectDir.create(recursive: true);

    String destFileName;
    if (customFileName != null && customFileName.trim().isNotEmpty) {
      final trimmed = customFileName.trim();
      if (trimmed.contains('/') ||
          trimmed.contains(r'\') ||
          trimmed.contains('..') ||
          p.basename(trimmed) != trimmed) {
        throw ArgumentError('Illegal path characters in customFileName: $customFileName');
      }
      if (!trimmed.toLowerCase().endsWith('.apk')) {
        throw ArgumentError('customFileName must end with .apk');
      }

      // If an artifact with this exact name already exists, archive it with its modification timestamp
      final targetFile = File(p.join(projectDir.path, trimmed));
      if (await targetFile.exists()) {
        final stat = await targetFile.stat();
        final archiveTimestamp = stat.modified.microsecondsSinceEpoch;
        final baseName = trimmed.substring(0, trimmed.length - 4);
        final archiveName = '$baseName-$archiveTimestamp.apk';
        final archiveFile = File(p.join(projectDir.path, archiveName));
        if (!await archiveFile.exists()) {
          await targetFile.rename(archiveFile.path);
        } else {
          await targetFile.delete();
        }
      }

      destFileName = trimmed;
    } else {
      final timestamp = DateTime.now().microsecondsSinceEpoch;
      destFileName = 'app-debug-$timestamp.apk';
    }

    final destPath = p.join(projectDir.path, destFileName);
    await sourceFile.copy(destPath);
    final stat = await File(destPath).stat();

    // Prune older artifacts
    await pruneOldArtifacts(projectId);

    return ApkArtifact(
      projectId: projectId,
      filePath: destPath,
      byteSize: stat.size,
      modifiedAt: stat.modified,
    );
  }

  /// Lists all stored artifacts for [projectId], sorted newest first.
  Future<List<ApkArtifact>> listArtifacts(EntityId projectId) async {
    final projectDir = getProjectDir(projectId);
    if (!await projectDir.exists()) return [];

    final artifacts = <ApkArtifact>[];
    await for (final entity in projectDir.list(followLinks: false)) {
      if (entity is File && entity.path.endsWith('.apk')) {
        final stat = await entity.stat();
        artifacts.add(ApkArtifact(
          projectId: projectId,
          filePath: entity.path,
          byteSize: stat.size,
          modifiedAt: stat.modified,
        ));
      }
    }

    // Sort by modification time descending; if equal, sort by path name descending
    artifacts.sort((a, b) {
      final comp = b.modifiedAt.compareTo(a.modifiedAt);
      if (comp != 0) return comp;
      return b.filePath.compareTo(a.filePath);
    });

    return artifacts;
  }

  /// Gets the most recent artifact for [projectId], or null if none exist.
  Future<ApkArtifact?> getLatestArtifact(EntityId projectId) async {
    final list = await listArtifacts(projectId);
    return list.isNotEmpty ? list.first : null;
  }

  /// Retains at most [maxRetainedPerProject] artifacts, deleting the oldest.
  Future<void> pruneOldArtifacts(EntityId projectId) async {
    final list = await listArtifacts(projectId);
    if (list.length > maxRetainedPerProject) {
      for (var i = maxRetainedPerProject; i < list.length; i++) {
        final file = File(list[i].filePath);
        if (await file.exists()) {
          await file.delete();
        }
      }
    }
  }

  /// Deletes all artifacts stored for [projectId].
  Future<void> clearProjectArtifacts(EntityId projectId) async {
    final projectDir = getProjectDir(projectId);
    if (await projectDir.exists()) {
      await projectDir.delete(recursive: true);
    }
  }

  /// Deletes a single artifact file, validating that it belongs to the
  /// project's artifact directory. Returns true if the file was deleted.
  /// Throws [ArgumentError] if the path is outside the project's directory.
  Future<bool> deleteArtifact({
    required EntityId projectId,
    required String filePath,
  }) async {
    final projectDir = getProjectDir(projectId);
    final projectDirPath = projectDir.path;
    final file = File(filePath);

    // Validate path ownership: the file must be inside the project's artifact dir
    if (!p.isWithin(projectDirPath, filePath) &&
        p.normalize(filePath) != p.normalize(projectDirPath)) {
      throw ArgumentError(
        'Cannot delete artifact outside project directory. '
        'Expected within: $projectDirPath, Got: $filePath',
      );
    }

    if (!await file.exists()) return false;
    await file.delete();
    return true;
  }
}
