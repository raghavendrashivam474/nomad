import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/portability/archive_exporter.dart';
import 'package:nomad_mobile/portability/archive_importer.dart';
import 'package:nomad_mobile/portability/nomad_project_metadata.dart';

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
  Future<void> renameNode(EntityId id, String newName) async {}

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

void main() {
  late _InMemoryWorkspaceRepo workspaceRepo;
  late _InMemoryContentRepo contentRepo;
  late _InMemoryProjectRepo projectRepo;
  late ArchiveExporter exporter;
  late ArchiveImporter importer;

  setUp(() {
    workspaceRepo = _InMemoryWorkspaceRepo();
    contentRepo = _InMemoryContentRepo();
    projectRepo = _InMemoryProjectRepo();
    exporter = ArchiveExporter(
      workspaceRepository: workspaceRepo,
      contentRepository: contentRepo,
    );
    importer = ArchiveImporter(
      projectRepository: projectRepo,
      workspaceRepository: workspaceRepo,
      contentRepository: contentRepo,
    );
  });

  group('ArchiveExporter - Web Project', () {
    test('exports Web project with nomad-project.json metadata', () async {
      const projectId = EntityId('proj-web');
      final now = DateTime.now();
      final project = Project(
        id: projectId,
        name: 'My Web App',
        type: ProjectType.web,
        createdAt: now,
        updatedAt: now,
      );

      final indexNode = FileNode(
        id: const EntityId('node-index'),
        projectId: projectId,
        name: 'index.html',
        type: FileNodeType.file,
        createdAt: now,
        updatedAt: now,
      );
      await workspaceRepo.createNode(indexNode);
      await contentRepo.writeFile(projectId, indexNode.id, '<h1>Hello World</h1>');

      final result = await exporter.exportProject(project);
      expect(result.fileCount, equals(1));
      expect(result.zipBytes.isNotEmpty, isTrue);

      // Verify ZIP contents
      final archive = ZipDecoder().decodeBytes(result.zipBytes);
      final metaFile = archive.firstWhere((f) => f.name == NomadProjectMetadata.fileName);
      final meta = NomadProjectMetadata.tryParse(utf8.decode(metaFile.content as List<int>));
      expect(meta, isNotNull);
      expect(meta!.name, equals('My Web App'));
      expect(meta.type, equals(ProjectType.web));
      expect(meta.entryPoint, equals('index.html'));

      final indexFile = archive.firstWhere((f) => f.name == 'index.html');
      expect(utf8.decode(indexFile.content as List<int>), equals('<h1>Hello World</h1>'));
    });
  });

  group('ArchiveExporter - Android & Exclusions', () {
    test('excludes .git and build/ but strictly preserves gradle wrapper', () async {
      const projectId = EntityId('proj-android');
      final now = DateTime.now();
      final project = Project(
        id: projectId,
        name: 'Android Counter',
        type: ProjectType.android,
        createdAt: now,
        updatedAt: now,
      );

      // Create gradle/wrapper directory & files
      final gradleDir = FileNode(
        id: const EntityId('dir-gradle'),
        projectId: projectId,
        name: 'gradle',
        type: FileNodeType.folder,
        createdAt: now,
        updatedAt: now,
      );
      final wrapperDir = FileNode(
        id: const EntityId('dir-wrapper'),
        projectId: projectId,
        parentId: gradleDir.id,
        name: 'wrapper',
        type: FileNodeType.folder,
        createdAt: now,
        updatedAt: now,
      );
      await workspaceRepo.createNode(gradleDir);
      await workspaceRepo.createNode(wrapperDir);

      final wrapperProps = FileNode(
        id: const EntityId('file-props'),
        projectId: projectId,
        parentId: wrapperDir.id,
        name: 'gradle-wrapper.properties',
        type: FileNodeType.file,
        createdAt: now,
        updatedAt: now,
      );
      await workspaceRepo.createNode(wrapperProps);
      await contentRepo.writeFile(projectId, wrapperProps.id, 'distributionUrl=...');

      // Excluded: .git/config
      final gitDir = FileNode(
        id: const EntityId('dir-git'),
        projectId: projectId,
        name: '.git',
        type: FileNodeType.folder,
        createdAt: now,
        updatedAt: now,
      );
      final gitConfig = FileNode(
        id: const EntityId('file-git-config'),
        projectId: projectId,
        parentId: gitDir.id,
        name: 'config',
        type: FileNodeType.file,
        createdAt: now,
        updatedAt: now,
      );
      await workspaceRepo.createNode(gitDir);
      await workspaceRepo.createNode(gitConfig);
      await contentRepo.writeFile(projectId, gitConfig.id, '[core]');

      // Excluded: build/output.apk
      final buildDir = FileNode(
        id: const EntityId('dir-build'),
        projectId: projectId,
        name: 'build',
        type: FileNodeType.folder,
        createdAt: now,
        updatedAt: now,
      );
      final apkFile = FileNode(
        id: const EntityId('file-apk'),
        projectId: projectId,
        parentId: buildDir.id,
        name: 'app-release.apk',
        type: FileNodeType.file,
        createdAt: now,
        updatedAt: now,
      );
      await workspaceRepo.createNode(buildDir);
      await workspaceRepo.createNode(apkFile);
      await contentRepo.writeFile(projectId, apkFile.id, 'binary');

      final result = await exporter.exportProject(project);
      final archive = ZipDecoder().decodeBytes(result.zipBytes);
      final fileNames = archive.map((f) => f.name).toList();

      expect(fileNames, contains('gradle/wrapper/gradle-wrapper.properties'));
      expect(fileNames.any((n) => n.contains('.git')), isFalse);
      expect(fileNames.any((n) => n.contains('build/')), isFalse);
      expect(fileNames.any((n) => n.endsWith('.apk')), isFalse);
    });
  });

  group('ArchiveExporter - Round-Trip Portability', () {
    test('round-trip export -> import preserves project structure and content', () async {
      const origProjId = EntityId('proj-orig');
      final now = DateTime.now();
      final origProject = Project(
        id: origProjId,
        name: 'Portfolio Site',
        type: ProjectType.web,
        createdAt: now,
        updatedAt: now,
      );

      final indexNode = FileNode(
        id: const EntityId('node-index'),
        projectId: origProjId,
        name: 'index.html',
        type: FileNodeType.file,
        createdAt: now,
        updatedAt: now,
      );
      await workspaceRepo.createNode(indexNode);
      await contentRepo.writeFile(origProjId, indexNode.id, '<p>Original</p>');

      // Export
      final exportRes = await exporter.exportProject(origProject);

      // Re-import with a new name
      final importedProject = await importer.importProject(
        bytes: exportRes.zipBytes,
        projectName: 'Portfolio Site Reimported',
        projectType: ProjectType.web,
      );

      expect(importedProject.name, equals('Portfolio Site Reimported'));
      expect(importedProject.type, equals(ProjectType.web));
      expect(importedProject.id, isNot(equals(origProjId)));

      final importedNodes = await workspaceRepo.getNodesForProject(importedProject.id);
      expect(importedNodes.length, equals(1));
      expect(importedNodes.first.name, equals('index.html'));

      final importedContent =
          await contentRepo.readFile(importedProject.id, importedNodes.first.id);
      expect(importedContent, equals('<p>Original</p>'));
    });
  });
}
