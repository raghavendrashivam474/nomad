import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import 'archive_inspection_result.dart';
import 'archive_security_validator.dart';
import 'nomad_project_metadata.dart';

/// Service responsible for safe inspection, validation, extraction, and persistence
/// of Web and Android ZIP archives into Nomad workspaces.
class ArchiveImporter {
  final ProjectRepository projectRepository;
  final WorkspaceRepository workspaceRepository;
  final FileContentRepository contentRepository;

  ArchiveImporter({
    required this.projectRepository,
    required this.workspaceRepository,
    required this.contentRepository,
  });

  /// Inspects an untrusted ZIP byte array without writing to permanent storage.
  ///
  /// Detects project type, root enclosing folder, file counts, uncompressed size,
  /// and any security anomalies or sensitive file warnings.
  ArchiveInspectionResult inspectArchive(
    List<int> bytes, {
    String? fallbackName,
  }) {
    Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes, verify: true);
    } catch (e) {
      return ArchiveInspectionResult(
        isNomadArchive: false,
        isAmbiguous: true,
        suggestedName: fallbackName ?? 'Imported Project',
        rootPrefix: '',
        fileCount: 0,
        uncompressedByteSize: 0,
        securityError: 'Corrupt or unsupported ZIP archive format: $e',
      );
    }

    // 1. Run full security validation
    final securityViolation = ArchiveSecurityValidator.validateArchive(archive);
    if (securityViolation != null) {
      return ArchiveInspectionResult(
        isNomadArchive: false,
        isAmbiguous: true,
        suggestedName: fallbackName ?? 'Imported Project',
        rootPrefix: '',
        fileCount: archive.length,
        uncompressedByteSize: 0,
        securityError: securityViolation,
      );
    }

    // 2. Index entries and scan for root directory prefix and metadata
    final cleanEntries = <String>[];
    final warnings = <String>[];
    int totalUncompressed = 0;
    ArchiveFile? metadataFile;

    for (final file in archive) {
      if (!file.isFile) continue;
      final cleanPath = ArchiveSecurityValidator.sanitizeEntryPath(file.name);
      if (cleanPath == null) continue;

      cleanEntries.add(cleanPath);
      totalUncompressed += file.size;

      // Check for sensitive files
      if (ArchiveSecurityValidator.isSensitiveFile(cleanPath)) {
        warnings.add('Potentially sensitive file detected: $cleanPath');
      }

      // Check for nomad-project.json
      if (p.basename(cleanPath).toLowerCase() == NomadProjectMetadata.fileName) {
        metadataFile = file;
      }
    }

    if (cleanEntries.isEmpty) {
      return ArchiveInspectionResult(
        isNomadArchive: false,
        isAmbiguous: true,
        suggestedName: fallbackName ?? 'Empty Project',
        rootPrefix: '',
        fileCount: 0,
        uncompressedByteSize: 0,
        securityError: 'Archive does not contain any valid files.',
      );
    }

    // 3. Detect common root folder prefix (e.g. 'my-app/src/...' -> 'my-app/')
    String detectedRootPrefix = _detectCommonRootPrefix(cleanEntries);

    // 4. Try parsing Type A Nomad Metadata
    NomadProjectMetadata? nomadMeta;
    if (metadataFile != null) {
      try {
        final contentStr = utf8.decode(metadataFile.content as List<int>);
        nomadMeta = NomadProjectMetadata.tryParse(contentStr);
      } catch (_) {
        // Invalid or corrupt metadata, fallback to Type B ordinary detection
      }
    }

    if (nomadMeta != null) {
      return ArchiveInspectionResult(
        isNomadArchive: true,
        nomadMetadata: nomadMeta,
        detectedType: nomadMeta.type,
        isAmbiguous: false,
        suggestedName: nomadMeta.name,
        rootPrefix: detectedRootPrefix,
        fileCount: cleanEntries.length,
        uncompressedByteSize: totalUncompressed,
        warnings: warnings,
      );
    }

    // 5. Type B: Ordinary ZIP heuristics
    final strippedEntries = cleanEntries.map((e) {
      if (detectedRootPrefix.isNotEmpty && e.startsWith(detectedRootPrefix)) {
        return e.substring(detectedRootPrefix.length);
      }
      return e;
    }).toList();

    final detectedType = _detectProjectTypeFromFiles(strippedEntries);
    final isAmbiguous = detectedType == null;

    String suggestedName = fallbackName ?? 'Imported Project';
    if (detectedRootPrefix.isNotEmpty) {
      final folderName = detectedRootPrefix.replaceAll('/', '');
      if (folderName.trim().isNotEmpty) {
        suggestedName = folderName;
      }
    }

    return ArchiveInspectionResult(
      isNomadArchive: false,
      detectedType: detectedType,
      isAmbiguous: isAmbiguous,
      suggestedName: suggestedName,
      rootPrefix: detectedRootPrefix,
      fileCount: cleanEntries.length,
      uncompressedByteSize: totalUncompressed,
      warnings: warnings,
    );
  }

  /// Extracts and imports the project into SQLite and the Nomad filesystem.
  ///
  /// Guarantees atomic all-or-nothing rollback on any validation or persistence failure.
  Future<Project> importProject({
    required List<int> bytes,
    required String projectName,
    required ProjectType projectType,
    String rootPrefix = '',
  }) async {
    final cleanName = projectName.trim();
    if (cleanName.isEmpty) {
      throw const ContractViolationException('Project name cannot be empty');
    }

    Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes, verify: true);
    } catch (e) {
      throw DomainException('Failed to decode ZIP archive', cause: e);
    }

    final securityViolation = ArchiveSecurityValidator.validateArchive(archive);
    if (securityViolation != null) {
      throw DomainException('Archive rejected: $securityViolation');
    }

    final now = DateTime.now();
    final projectId = EntityId(const Uuid().v4());
    final newProject = Project(
      id: projectId,
      name: cleanName,
      type: projectType,
      createdAt: now,
      updatedAt: now,
    );

    // Save project record first
    await projectRepository.saveProject(newProject);

    try {
      // 1. Filter and normalize entries
      final entriesToExtract = <String, ArchiveFile>{};
      final dirPaths = <String>{};

      for (final file in archive) {
        if (!file.isFile) continue;
        final cleanPath = ArchiveSecurityValidator.sanitizeEntryPath(file.name);
        if (cleanPath == null) continue;

        // Skip metadata file from being extracted as a workspace code file
        if (p.basename(cleanPath) == NomadProjectMetadata.fileName) {
          continue;
        }

        // Strip root prefix if present
        String relativePath = cleanPath;
        if (rootPrefix.isNotEmpty && relativePath.startsWith(rootPrefix)) {
          relativePath = relativePath.substring(rootPrefix.length);
        }
        if (relativePath.isEmpty) continue;

        entriesToExtract[relativePath] = file;

        // Collect directory paths
        final parts = relativePath.split('/');
        for (var i = 1; i < parts.length; i++) {
          dirPaths.add(parts.sublist(0, i).join('/'));
        }
      }

      if (entriesToExtract.isEmpty) {
        throw const DomainException('Archive contains no importable project files.');
      }

      // 2. Sort directories by depth to ensure parent folders are created before children
      final sortedDirs = dirPaths.toList()
        ..sort((a, b) => a.split('/').length.compareTo(b.split('/').length));

      final dirNodeIds = <String, EntityId>{};
      for (final dirPath in sortedDirs) {
        final parts = dirPath.split('/');
        final dirName = parts.last;
        final parentPath =
            parts.length > 1 ? parts.sublist(0, parts.length - 1).join('/') : null;
        final parentId = parentPath != null ? dirNodeIds[parentPath] : null;

        final folderNode = FileNode(
          id: EntityId(const Uuid().v4()),
          projectId: projectId,
          parentId: parentId,
          name: dirName,
          type: FileNodeType.folder,
          createdAt: now,
          updatedAt: now,
        );

        await workspaceRepository.createNode(folderNode);
        dirNodeIds[dirPath] = folderNode.id;
      }

      // 3. Create file nodes and write their raw content
      for (final entry in entriesToExtract.entries) {
        final relPath = entry.key;
        final archiveFile = entry.value;

        final parts = relPath.split('/');
        final fileName = parts.last;
        final parentPath =
            parts.length > 1 ? parts.sublist(0, parts.length - 1).join('/') : null;
        final parentId = parentPath != null ? dirNodeIds[parentPath] : null;

        final fileNode = FileNode(
          id: EntityId(const Uuid().v4()),
          projectId: projectId,
          parentId: parentId,
          name: fileName,
          type: FileNodeType.file,
          createdAt: now,
          updatedAt: now,
        );

        await workspaceRepository.createNode(fileNode);

        final rawBytes = archiveFile.content as List<int>;
        await contentRepository.writeFileBytes(projectId, fileNode.id, rawBytes);
      }

      return newProject;
    } catch (e) {
      // ATOMIC ROLLBACK: Purge all created files and database rows
      try {
        await projectRepository.deleteProject(projectId);
        await workspaceRepository.deleteAllNodesForProject(projectId);
        await contentRepository.deleteAllContentForProject(projectId);
      } catch (_) {
        // Ignore secondary rollback exceptions
      }
      throw DomainException('Project import failed: $e', cause: e);
    }
  }

  /// Detects whether all entries share a single root folder prefix.
  static String _detectCommonRootPrefix(List<String> paths) {
    if (paths.isEmpty) return '';
    final firstSlash = paths.first.indexOf('/');
    if (firstSlash <= 0) return '';

    final candidatePrefix = paths.first.substring(0, firstSlash + 1);
    for (final path in paths) {
      if (!path.startsWith(candidatePrefix)) {
        return '';
      }
    }
    return candidatePrefix;
  }

  /// Heuristically identifies project type for Type B ordinary archives.
  static ProjectType? _detectProjectTypeFromFiles(List<String> relativePaths) {
    bool hasHtml = false;
    bool hasGradle = false;
    bool hasManifest = false;

    for (final path in relativePaths) {
      final base = p.basename(path).toLowerCase();
      if (base == 'index.html' || base == 'index.htm') {
        hasHtml = true;
      }
      if (base == 'build.gradle' ||
          base == 'build.gradle.kts' ||
          base == 'settings.gradle' ||
          base == 'settings.gradle.kts') {
        hasGradle = true;
      }
      if (base == 'androidmanifest.xml') {
        hasManifest = true;
      }
    }

    if (hasGradle && hasManifest) {
      return ProjectType.android;
    }
    if (hasHtml && !hasGradle) {
      return ProjectType.web;
    }

    // Default heuristics if partially matching
    if (hasGradle) return ProjectType.android;
    if (hasHtml) return ProjectType.web;

    return null; // Ambiguous
  }
}
