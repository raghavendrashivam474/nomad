import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:path/path.dart' as p;

import 'nomad_project_metadata.dart';

/// Result of preparing an exportable project snapshot.
class ExportSnapshotResult {
  final List<int> zipBytes;
  final int fileCount;
  final int totalBytes;
  final List<String> warnings;

  const ExportSnapshotResult({
    required this.zipBytes,
    required this.fileCount,
    required this.totalBytes,
    this.warnings = const [],
  });
}

/// Service responsible for producing clean, validated, portable ZIP archives
/// of Nomad projects with metadata and exclusion policies.
class ArchiveExporter {
  final WorkspaceRepository workspaceRepository;
  final FileContentRepository contentRepository;

  ArchiveExporter({
    required this.workspaceRepository,
    required this.contentRepository,
  });

  /// Directories and patterns to strictly exclude from export archives.
  static final List<RegExp> exclusionPatterns = [
    RegExp(r'(^|/)\.git(/|$)', caseSensitive: false),
    RegExp(r'(^|/)node_modules(/|$)', caseSensitive: false),
    RegExp(r'(^|/)\.gradle(/|$)', caseSensitive: false),
    RegExp(r'(^|/)build(/|$)', caseSensitive: false),
    RegExp(r'(^|/)\.dart_tool(/|$)', caseSensitive: false),
    RegExp(r'(^|/)\.idea(/|$)', caseSensitive: false),
    RegExp(r'\.(apk|aab|pyc|class)$', caseSensitive: false),
  ];

  /// Checks if a logical path is excluded by the export policy.
  static bool isExcludedPath(String relativePath) {
    // Gradle wrapper files must NEVER be excluded even if under gradle/
    if (relativePath == 'gradlew' ||
        relativePath == 'gradlew.bat' ||
        relativePath.startsWith('gradle/wrapper/')) {
      return false;
    }

    for (final pattern in exclusionPatterns) {
      if (pattern.hasMatch(relativePath)) {
        return true;
      }
    }
    return false;
  }

  /// Exports [project] into a portable ZIP archive byte array.
  ///
  /// Injects `nomad-project.json` at root and excludes generated/git artifacts.
  Future<ExportSnapshotResult> exportProject(Project project) async {
    final nodes = await workspaceRepository.getNodesForProject(project.id);
    if (nodes.isEmpty) {
      throw const DomainException('Cannot export empty project (no workspace nodes found).');
    }

    // 1. Build lookup: nodeId -> FileNode
    final nodeMap = <EntityId, FileNode>{};
    for (final node in nodes) {
      nodeMap[node.id] = node;
    }

    // 2. Resolve relative logical path for each node
    String resolvePath(FileNode node) {
      final segments = <String>[];
      FileNode? current = node;
      while (current != null) {
        segments.insert(0, current.name);
        current = current.parentId != null ? nodeMap[current.parentId] : null;
      }
      return segments.join('/');
    }

    final archive = Archive();
    final warnings = <String>[];
    int totalBytes = 0;
    int exportedFileCount = 0;

    // 3. Add nomad-project.json metadata at archive root
    final metadata = NomadProjectMetadata(
      name: project.name,
      type: project.type,
      entryPoint: project.type == ProjectType.web ? 'index.html' : null,
    );
    final metaBytes = utf8.encode(metadata.toFormattedJson());
    archive.addFile(
      ArchiveFile(NomadProjectMetadata.fileName, metaBytes.length, metaBytes),
    );
    totalBytes += metaBytes.length;

    // 4. Enumerate file nodes and write contents
    for (final node in nodes) {
      if (node.isFolder) continue; // Folders are represented implicitly by file paths

      final relPath = resolvePath(node);
      if (isExcludedPath(relPath)) {
        continue;
      }

      // Check for sensitive files to warn user
      if (p.basename(relPath).startsWith('.env') ||
          relPath.endsWith('.keystore') ||
          relPath.endsWith('.jks')) {
        warnings.add('Exported archive contains sensitive file: $relPath');
      }

      final bytes = await contentRepository.readFileBytes(project.id, node.id);
      archive.addFile(ArchiveFile(relPath, bytes.length, bytes));

      totalBytes += bytes.length;
      exportedFileCount++;
    }

    // 5. Encode archive to ZIP
    final zipBytes = ZipEncoder().encode(archive);
    if (zipBytes == null) {
      throw const DomainException('Failed to compress project files into ZIP archive.');
    }

    return ExportSnapshotResult(
      zipBytes: zipBytes,
      fileCount: exportedFileCount,
      totalBytes: totalBytes,
      warnings: warnings,
    );
  }
}
