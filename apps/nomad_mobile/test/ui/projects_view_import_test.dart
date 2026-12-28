import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/portability/archive_inspection_result.dart';
import 'package:nomad_mobile/portability/project_archive_service.dart';
import 'package:nomad_mobile/ui/projects_view.dart';

class _FakeProjectRepo implements ProjectRepository {
  final Map<String, Project> _projects = {};

  @override
  Future<List<Project>> getAllProjects() async => _projects.values.toList();

  @override
  Future<Project?> getProjectById(EntityId id) async => _projects[id.value];

  @override
  Future<void> saveProject(Project project) async {
    _projects[project.id.value] = project;
  }

  @override
  Future<void> deleteProject(EntityId id) async {
    _projects.remove(id.value);
  }
}

class _FakeWorkspaceRepo implements WorkspaceRepository {
  final Map<EntityId, FileNode> _nodes = {};

  @override
  Future<List<FileNode>> getNodesForProject(EntityId projectId) async =>
      _nodes.values.where((n) => n.projectId == projectId).toList();

  @override
  Future<FileNode> createNode(FileNode node) async {
    _nodes[node.id] = node;
    return node;
  }

  @override
  Future<FileNode?> getNodeById(EntityId nodeId) async => _nodes[nodeId];

  @override
  Future<void> moveNode(EntityId nodeId, EntityId? newParentId) async {}

  @override
  Future<void> renameNode(EntityId nodeId, String newName) async {}

  @override
  Future<void> deleteNode(EntityId nodeId) async => _nodes.remove(nodeId);

  @override
  Future<void> deleteAllNodesForProject(EntityId projectId) async =>
      _nodes.removeWhere((_, n) => n.projectId == projectId);
}

class _FakeContentRepo implements FileContentRepository {
  @override
  Future<String> readFile(EntityId projectId, EntityId fileId) async => '';

  @override
  Future<List<int>> readFileBytes(EntityId projectId, EntityId fileId) async => [];

  @override
  Future<void> writeFile(EntityId projectId, EntityId fileId, String content) async {}

  @override
  Future<void> writeFileBytes(EntityId projectId, EntityId fileId, List<int> bytes) async {}

  @override
  Future<void> deleteContent(EntityId projectId, EntityId fileId) async {}

  @override
  Future<void> deleteAllContentForProject(EntityId projectId) async {}
}

class _FakeArchiveService extends ProjectArchiveService {
  StagedArchive? stagedToReturn;
  Project? projectToReturn;
  int pickCallCount = 0;
  int importCallCount = 0;

  _FakeArchiveService()
      : super(
          projectRepository: _FakeProjectRepo(),
          workspaceRepository: _FakeWorkspaceRepo(),
          fileContentRepository: _FakeContentRepo(),
        );

  @override
  Future<StagedArchive?> pickAndInspectArchive() async {
    pickCallCount++;
    return stagedToReturn;
  }

  @override
  Future<Project> executeImport({
    required StagedArchive staged,
    required ProjectType projectType,
    required String projectName,
  }) async {
    importCallCount++;
    final proj = projectToReturn ??
        Project(
          id: const EntityId('imported_proj_1'),
          name: projectName,
          type: projectType,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
    return proj;
  }

  @override
  void discardStagedArchive(StagedArchive staged) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeProjectRepo projectRepo;
  late _FakeWorkspaceRepo workspaceRepo;
  late _FakeContentRepo contentRepo;
  late _FakeArchiveService archiveService;

  setUp(() {
    projectRepo = _FakeProjectRepo();
    workspaceRepo = _FakeWorkspaceRepo();
    contentRepo = _FakeContentRepo();
    archiveService = _FakeArchiveService();
  });

  Widget buildTestWidget({void Function(Project)? onProjectSelected}) {
    return MaterialApp(
      home: ProjectsView(
        repository: projectRepo,
        workspaceRepository: workspaceRepo,
        contentRepository: contentRepo,
        archiveService: archiveService,
        onProjectSelected: onProjectSelected,
      ),
    );
  }

  StagedArchive createSampleStagedArchive({
    String projectName = 'Sample Imported App',
    ProjectType? detectedType = ProjectType.web,
  }) {
    return StagedArchive(
      filePath: '/tmp/sample.zip',
      fileName: 'sample.zip',
      bytes: [0x50, 0x4B, 0x03, 0x04],
      inspection: ArchiveInspectionResult(
        isNomadArchive: true,
        detectedType: detectedType,
        isAmbiguous: false,
        suggestedName: projectName,
        rootPrefix: '',
        fileCount: 5,
        uncompressedByteSize: 2048,
      ),
    );
  }

  group('ProjectsView Import ZIP Integration Tests (Workstream B & C)', () {
    testWidgets('renders import buttons in both AppBar and Empty State', (tester) async {
      await tester.pumpWidget(buildTestWidget());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('import_project_button')), findsOneWidget);
      expect(find.byKey(const Key('import_empty_state_button')), findsOneWidget);
    });

    testWidgets('C5 Flow: Stays on Projects when user declines opening project', (tester) async {
      final staged = createSampleStagedArchive(projectName: 'My Web App');
      final importedProject = Project(
        id: const EntityId('imported_web_1'),
        name: 'My Web App',
        type: ProjectType.web,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      archiveService.stagedToReturn = staged;
      archiveService.projectToReturn = importedProject;

      Project? selectedProject;
      await tester.pumpWidget(buildTestWidget(
        onProjectSelected: (p) => selectedProject = p,
      ));
      await tester.pumpAndSettle();

      // Save into repo so _loadProjects finds it
      await projectRepo.saveProject(importedProject);

      // Tap AppBar import button
      await tester.tap(find.byKey(const Key('import_project_button')));
      await tester.pumpAndSettle();

      // Import preview confirmation dialog is shown
      expect(find.byKey(const Key('import_dialog_confirm_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('import_dialog_confirm_button')));
      await tester.pumpAndSettle();

      // C5 Success dialog is shown
      expect(find.byKey(const Key('import_success_dialog')), findsOneWidget);
      expect(find.text('Imported "My Web App" successfully.'), findsOneWidget);

      // User taps "Stay on Projects"
      await tester.tap(find.byKey(const Key('import_success_stay_button')));
      await tester.pumpAndSettle();

      // Verify user stayed on ProjectsView and did not navigate
      expect(selectedProject, isNull);
      expect(find.byKey(const Key('project_item_My Web App')), findsOneWidget);
    });

    testWidgets('C5 Flow: Navigates to project when user clicks "Open Project"', (tester) async {
      final staged = createSampleStagedArchive(projectName: 'Awesome Android Tool', detectedType: ProjectType.android);
      final importedProject = Project(
        id: const EntityId('imported_android_1'),
        name: 'Awesome Android Tool',
        type: ProjectType.android,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      archiveService.stagedToReturn = staged;
      archiveService.projectToReturn = importedProject;

      Project? selectedProject;
      await tester.pumpWidget(buildTestWidget(
        onProjectSelected: (p) => selectedProject = p,
      ));
      await tester.pumpAndSettle();

      await projectRepo.saveProject(importedProject);

      // Tap Empty State import button
      await tester.tap(find.byKey(const Key('import_empty_state_button')));
      await tester.pumpAndSettle();

      // Confirm preview dialog
      expect(find.byKey(const Key('import_dialog_confirm_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('import_dialog_confirm_button')));
      await tester.pumpAndSettle();

      // Tap "Open Project"
      expect(find.byKey(const Key('import_success_dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('import_success_open_project_button')));
      await tester.pumpAndSettle();

      // Verify onProjectSelected was invoked with the imported project
      expect(selectedProject, isNotNull);
      expect(selectedProject!.id.value, equals('imported_android_1'));
      expect(selectedProject!.name, equals('Awesome Android Tool'));
    });
  });
}