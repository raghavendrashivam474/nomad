import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/portability/nomad_project_metadata.dart';
import 'package:nomad_mobile/portability/project_archive_service.dart';

class _InMemoryProjectRepo implements ProjectRepository {
  final Map<String, Project> projects = {};
  @override
  Future<List<Project>> getAllProjects() async => projects.values.toList();
  @override
  Future<Project?> getProjectById(EntityId id) async => projects[id.value];
  @override
  Future<void> saveProject(Project project) async =>
      projects[project.id.value] = project;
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
    return utf8.decode(contents[key] ?? []);
  }
  @override
  Future<void> writeFile(
    EntityId projectId,
    EntityId fileNodeId,
    String content,
  ) async {
    await writeFileBytes(projectId, fileNodeId, utf8.encode(content));
  }
  @override
  Future<List<int>> readFileBytes(EntityId projectId, EntityId fileNodeId) async {
    final key = '${projectId.value}/${fileNodeId.value}';
    return List<int>.from(contents[key] ?? const []);
  }
  @override
  Future<void> writeFileBytes(
    EntityId projectId,
    EntityId fileNodeId,
    List<int> bytes,
  ) async {
    final key = '${projectId.value}/${fileNodeId.value}';
    contents[key] = List<int>.from(bytes);
  }
  @override
  Future<void> deleteContent(EntityId projectId, EntityId fileNodeId) async {
    contents.remove('${projectId.value}/${fileNodeId.value}');
  }
  @override
  Future<void> deleteAllContentForProject(EntityId projectId) async {
    contents.removeWhere((k, _) => k.startsWith('${projectId.value}/'));
  }
}

List<int> _buildSampleNomadZip(String name, ProjectType type, String fileName, String content) {
  final archive = Archive();
  final metadata = NomadProjectMetadata(name: name, type: type);
  archive.addFile(
    ArchiveFile.string(NomadProjectMetadata.fileName, metadata.toFormattedJson()),
  );
  archive.addFile(ArchiveFile.string(fileName, content));
  return ZipEncoder().encode(archive) ?? [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channelName = 'com.nomadlab.nomad_mobile/artifact_delivery';
  const channel = MethodChannel(channelName);

  late _InMemoryProjectRepo projectRepo;
  late _InMemoryWorkspaceRepo workspaceRepo;
  late _InMemoryContentRepo contentRepo;
  late ProjectArchiveService service;
  late Directory tempDir;

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  Future<void> seedProjectFiles(Project project) async {
    final node = FileNode(
      id: EntityId('node-${project.id.value}'),
      projectId: project.id,
      name: 'index.html',
      type: FileNodeType.file,
      parentId: null,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await workspaceRepo.createNode(node);
    await contentRepo.writeFile(project.id, node.id, '<h1>Nomad</h1>');
  }

  setUp(() async {
    projectRepo = _InMemoryProjectRepo();
    workspaceRepo = _InMemoryWorkspaceRepo();
    contentRepo = _InMemoryContentRepo();
    service = ProjectArchiveService(
      projectRepository: projectRepo,
      workspaceRepository: workspaceRepo,
      fileContentRepository: contentRepo,
      channel: channel,
    );
    tempDir = await Directory.systemTemp.createTemp('nomad_archive_service_test_');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      if (call.method == 'getTemporaryDirectory') {
        return tempDir.path;
      }
      return null;
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('ProjectArchiveService', () {
    test('pickAndInspectArchive returns null when user cancels picker', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'pickZipArchive') {
          return {'cancelled': true};
        }
        return null;
      });

      final staged = await service.pickAndInspectArchive();
      expect(staged, isNull);
    });

    test('pickAndInspectArchive stages valid ZIP and executeImport creates project and cleans temp file', () async {
      final zipBytes = _buildSampleNomadZip(
        'Imported Web',
        ProjectType.web,
        'index.html',
        '<h1>Hello Nomad</h1>',
      );
      final zipFile = File('${tempDir.path}/imported_web.nomad.zip');
      await zipFile.writeAsBytes(zipBytes, flush: true);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'pickZipArchive') {
          return {
            'filePath': zipFile.path,
            'fileName': 'imported_web.nomad.zip',
          };
        }
        return null;
      });

      final staged = await service.pickAndInspectArchive();
      expect(staged, isNotNull);
      expect(staged!.inspection.isNomadArchive, isTrue);
      expect(staged.inspection.isValid, isTrue);
      expect(staged.inspection.suggestedName, equals('Imported Web'));

      final project = await service.executeImport(
        staged: staged,
        projectType: ProjectType.web,
        projectName: 'Imported Web Copy',
      );

      expect(project.name, equals('Imported Web Copy'));
      expect(project.type, equals(ProjectType.web));
      expect(projectRepo.projects.length, equals(1));
      expect(await zipFile.exists(), isFalse); // temp file cleaned up
    });

    test('pickAndInspectArchive surfaces security error without importing', () async {
      final archive = Archive();
      archive.addFile(ArchiveFile.string('../evil.txt', 'bad'));
      final zipBytes = ZipEncoder().encode(archive) ?? [];
      final zipFile = File('${tempDir.path}/evil.zip');
      await zipFile.writeAsBytes(zipBytes, flush: true);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'pickZipArchive') {
          return {
            'filePath': zipFile.path,
            'fileName': 'evil.zip',
          };
        }
        return null;
      });

      final staged = await service.pickAndInspectArchive();
      expect(staged, isNotNull);
      expect(staged!.inspection.isValid, isFalse);
      expect(staged.inspection.securityError, isNotNull);

      service.discardStagedArchive(staged);
      expect(await zipFile.exists(), isFalse);
    });

    test('exportProject invokes SAF exportZipArchive and returns success', () async {
      final project = Project(
        id: const EntityId('proj-export'),
        name: 'Export Demo',
        type: ProjectType.web,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await projectRepo.saveProject(project);
      final node = FileNode(
        id: const EntityId('node-export-index'),
        projectId: project.id,
        name: 'index.html',
        type: FileNodeType.file,
        parentId: null,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await workspaceRepo.createNode(node);
      await contentRepo.writeFile(project.id, node.id, '<h1>Export</h1>');

      String? capturedSuggestedName;
      String? capturedSourcePath;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'exportZipArchive') {
          final args = Map<dynamic, dynamic>.from(call.arguments as Map);
          capturedSuggestedName = args['suggestedName'] as String?;
          capturedSourcePath = args['sourcePath'] as String?;
          expect(await File(capturedSourcePath!).exists(), isTrue);
          return {
            'success': true,
            'cancelled': false,
            'message': 'Saved archive',
            'destinationUri': 'content://downloads/export_demo.nomad.zip',
          };
        }
        return null;
      });

      final result = await service.exportProject(project);
      expect(result.success, isTrue);
      expect(result.cancelled, isFalse);
      expect(result.destinationUri, equals('content://downloads/export_demo.nomad.zip'));
      expect(capturedSuggestedName, equals('Export_Demo.nomad.zip'));
      // Temporary export file should be cleaned up after export
      expect(await File(capturedSourcePath!).exists(), isFalse);
    });

    test('exportProject handles user cancellation cleanly', () async {
      final project = Project(
        id: const EntityId('proj-cancel'),
        name: 'Cancel Demo',
        type: ProjectType.web,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await projectRepo.saveProject(project);
      await seedProjectFiles(project);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'exportZipArchive') {
          return {'success': false, 'cancelled': true, 'message': 'Cancelled'};
        }
        return null;
      });

      final result = await service.exportProject(project);
      expect(result.success, isFalse);
      expect(result.cancelled, isTrue);
    });

    test('shareProject invokes native shareZipArchive and returns launched status', () async {
      final project = Project(
        id: const EntityId('proj-share'),
        name: 'Share Demo',
        type: ProjectType.web,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await projectRepo.saveProject(project);
      await seedProjectFiles(project);

      String? capturedTitle;
      String? capturedFilePath;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'shareZipArchive') {
          final args = Map<dynamic, dynamic>.from(call.arguments as Map);
          capturedTitle = args['title'] as String?;
          capturedFilePath = args['filePath'] as String?;
          expect(await File(capturedFilePath!).exists(), isTrue);
          return {'launched': true, 'message': 'Shared'};
        }
        return null;
      });

      final result = await service.shareProject(project);
      expect(result.launched, isTrue);
      expect(capturedTitle, equals('Share Share Demo'));
      expect(capturedFilePath, isNotNull);
    });

    test('exportProject handles PlatformException gracefully', () async {
      final project = Project(
        id: const EntityId('proj-error'),
        name: 'Error Demo',
        type: ProjectType.web,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await projectRepo.saveProject(project);
      await seedProjectFiles(project);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'IO_ERROR', message: 'Disk full');
      });

      final result = await service.exportProject(project);
      expect(result.success, isFalse);
      expect(result.cancelled, isFalse);
      expect(result.message, equals('Disk full'));
    });
  });
}
