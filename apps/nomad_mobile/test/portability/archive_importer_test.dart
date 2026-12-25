import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/portability/archive_importer.dart';

class _InMemoryProjectRepo implements ProjectRepository {
  final Map<String, Project> projects = {};

  @override
  Future<List<Project>> getAllProjects() async => projects.values.toList();

  @override
  Future<Project?> getProjectById(EntityId id) async => projects[id.value];

  @override
  Future<void> saveProject(Project project) async => projects[project.id.value] = project;

  @override
  Future<void> deleteProject(EntityId id) async => projects.remove(id.value);
}

class _InMemoryWorkspaceRepo implements WorkspaceRepository {
  final Map<String, FileNode> nodes = {};

  @override
  Future<List<FileNode>> getNodesForProject(EntityId projectId) async =>
      nodes.values.where((n) => n.projectId == projectId).toList();

  @override
  Future<FileNode?> getNodeById(EntityId id) async => nodes[id.value];

  @override
  Future<void> createNode(FileNode node) async => nodes[node.id.value] = node;

  @override
  Future<void> renameNode(EntityId id, String newName) async {
    final existing = nodes[id.value];
    if (existing != null) {
      nodes[id.value] = existing.copyWith(name: newName);
    }
  }

  @override
  Future<void> moveNode(EntityId id, EntityId? newParentId) async {}

  @override
  Future<void> deleteNode(EntityId id) async => nodes.remove(id.value);

  @override
  Future<void> deleteAllNodesForProject(EntityId projectId) async {
    nodes.removeWhere((_, n) => n.projectId == projectId);
  }
}

class _InMemoryContentRepo implements FileContentRepository {
  final Map<String, List<int>> contents = {};

  @override
  Future<String> readFile(EntityId projectId, EntityId fileNodeId) async {
    final key = '${projectId.value}/${fileNodeId.value}';
    final bytes = contents[key] ?? [];
    return utf8.decode(bytes);
  }

  @override
  Future<void> writeFile(EntityId projectId, EntityId fileNodeId, String content) async {
    await writeFileBytes(projectId, fileNodeId, utf8.encode(content));
  }

  @override
  Future<List<int>> readFileBytes(EntityId projectId, EntityId fileNodeId) async {
    final key = '${projectId.value}/${fileNodeId.value}';
    return contents[key] ?? [];
  }

  @override
  Future<void> writeFileBytes(EntityId projectId, EntityId fileNodeId, List<int> bytes) async {
    final key = '${projectId.value}/${fileNodeId.value}';
    contents[key] = bytes;
  }

  @override
  Future<void> deleteContent(EntityId projectId, EntityId fileNodeId) async {
    final key = '${projectId.value}/${fileNodeId.value}';
    contents.remove(key);
  }

  @override
  Future<void> deleteAllContentForProject(EntityId projectId) async {
    contents.removeWhere((k, _) => k.startsWith('${projectId.value}/'));
  }
}

List<int> _buildZip(Map<String, String> files) {
  final archive = Archive();
  for (final entry in files.entries) {
    final bytes = utf8.encode(entry.value);
    archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
  }
  return ZipEncoder().encode(archive)!;
}

void main() {
  late _InMemoryProjectRepo projectRepo;
  late _InMemoryWorkspaceRepo workspaceRepo;
  late _InMemoryContentRepo contentRepo;
  late ArchiveImporter importer;

  setUp(() {
    projectRepo = _InMemoryProjectRepo();
    workspaceRepo = _InMemoryWorkspaceRepo();
    contentRepo = _InMemoryContentRepo();
    importer = ArchiveImporter(
      projectRepository: projectRepo,
      workspaceRepository: workspaceRepo,
      contentRepository: contentRepo,
    );
  });

  group('ArchiveImporter - Inspection', () {
    test('identifies Type A Nomad Web archive', () {
      final zip = _buildZip({
        'nomad-project.json': jsonEncode({
          'format': 'nomad-project',
          'formatVersion': 1,
          'project': {'name': 'Web Lab App', 'type': 'web'},
        }),
        'index.html': '<h1>Hello</h1>',
        'style.css': 'body { color: red; }',
      });

      final result = importer.inspectArchive(zip);
      expect(result.isNomadArchive, isTrue);
      expect(result.detectedType, equals(ProjectType.web));
      expect(result.suggestedName, equals('Web Lab App'));
      expect(result.fileCount, equals(3));
      expect(result.isValid, isTrue);
    });

    test('identifies Type B Ordinary Web archive with enclosing directory', () {
      final zip = _buildZip({
        'my-site/index.html': '<h1>Welcome</h1>',
        'my-site/css/main.css': 'h1 { font-size: 24px; }',
      });

      final result = importer.inspectArchive(zip);
      expect(result.isNomadArchive, isFalse);
      expect(result.detectedType, equals(ProjectType.web));
      expect(result.suggestedName, equals('my-site'));
      expect(result.rootPrefix, equals('my-site/'));
      expect(result.fileCount, equals(2));
      expect(result.isValid, isTrue);
    });

    test('identifies Type B Ordinary Android archive', () {
      final zip = _buildZip({
        'build.gradle': '// gradle',
        'settings.gradle': '// settings',
        'app/src/main/AndroidManifest.xml': '<manifest />',
        'app/src/main/java/MainActivity.kt': 'class MainActivity',
      });

      final result = importer.inspectArchive(zip);
      expect(result.isNomadArchive, isFalse);
      expect(result.detectedType, equals(ProjectType.android));
      expect(result.fileCount, equals(4));
      expect(result.isValid, isTrue);
    });

    test('flags sensitive files as non-fatal warnings', () {
      final zip = _buildZip({
        'index.html': '<h1>Hello</h1>',
        '.env': 'API_SECRET=12345',
        'keys/release.keystore': 'binarykeystoredata',
      });

      final result = importer.inspectArchive(zip);
      expect(result.warnings.length, equals(2));
      expect(result.warnings.any((w) => w.contains('.env')), isTrue);
      expect(result.warnings.any((w) => w.contains('release.keystore')), isTrue);
      expect(result.isValid, isTrue);
    });

    test('blocks Zip Slip traversal attack', () {
      final archive = Archive();
      final bytes = utf8.encode('evil');
      archive.addFile(ArchiveFile('../../../../etc/passwd', bytes.length, bytes));
      final zip = ZipEncoder().encode(archive)!;

      final result = importer.inspectArchive(zip);
      expect(result.isValid, isFalse);
      expect(result.securityError, contains('Zip Slip blocked'));
    });
  });

  group('ArchiveImporter - Extraction & Persistence', () {
    test('successfully imports Web project with folder hierarchy', () async {
      final zip = _buildZip({
        'index.html': '<h1>Hello</h1>',
        'css/style.css': 'body { background: black; }',
        'js/app.js': 'console.log("Nomad");',
      });

      final project = await importer.importProject(
        bytes: zip,
        projectName: 'Imported Web Project',
        projectType: ProjectType.web,
      );

      expect(project.name, equals('Imported Web Project'));
      expect(project.type, equals(ProjectType.web));

      final savedProject = await projectRepo.getProjectById(project.id);
      expect(savedProject, isNotNull);

      final nodes = await workspaceRepo.getNodesForProject(project.id);
      expect(nodes.length, equals(5)); // index.html, css (folder), style.css, js (folder), app.js

      final cssFolder = nodes.firstWhere((n) => n.name == 'css' && n.isFolder);
      final styleFile = nodes.firstWhere((n) => n.name == 'style.css' && n.isFile);
      expect(styleFile.parentId, equals(cssFolder.id));

      final styleContent = await contentRepo.readFile(project.id, styleFile.id);
      expect(styleContent, equals('body { background: black; }'));
    });

    test('rolls back completely if persistence encounters failure', () async {
      final zip = _buildZip({'index.html': '<h1>Hello</h1>'});

      // Simulate failure by passing empty invalid project name
      expect(
        () => importer.importProject(
          bytes: zip,
          projectName: '   ',
          projectType: ProjectType.web,
        ),
        throwsA(isA<ContractViolationException>()),
      );

      final allProjects = await projectRepo.getAllProjects();
      expect(allProjects, isEmpty);
    });
  });
}
