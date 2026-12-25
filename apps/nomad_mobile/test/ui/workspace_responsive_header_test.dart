import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/android_build/android_build_controller.dart';
import 'package:nomad_mobile/android_build/build_result.dart';
import 'package:nomad_mobile/android_build/providers/build_environment_state.dart';
import 'package:nomad_mobile/android_build/providers/build_provider.dart';
import 'package:nomad_mobile/ui/workspace_view.dart';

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
  Future<void> moveNode(EntityId nodeId, EntityId? newParentId) async {
    final existing = _nodes[nodeId];
    if (existing != null) {
      _nodes[nodeId] = existing.copyWith(parentId: newParentId);
    }
  }

  @override
  Future<void> renameNode(EntityId nodeId, String newName) async {
    final existing = _nodes[nodeId];
    if (existing != null) {
      _nodes[nodeId] = existing.copyWith(name: newName);
    }
  }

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

class _FakeBuildEnvironmentState extends ChangeNotifier implements BuildEnvironmentState {
  BuildProviderType _active = BuildProviderType.localServer;

  @override
  BuildProviderType get activeProvider => _active;

  set activeProvider(BuildProviderType val) {
    _active = val;
    notifyListeners();
  }

  @override
  bool get isSaving => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBuildController extends ChangeNotifier implements AndroidBuildController {
  bool _busy = false;

  @override
  bool get isBusy => _busy;

  @override
  BuildResult? get lastResult => null;

  @override
  BuildProviderType? get activeBuildProviderType => null;

  void setBusy(bool value) {
    _busy = value;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeWorkspaceRepo workspaceRepo;
  late _FakeContentRepo contentRepo;
  late Project androidProject;
  late _FakeBuildEnvironmentState envState;
  late _FakeBuildController buildController;

  setUp(() {
    workspaceRepo = _FakeWorkspaceRepo();
    contentRepo = _FakeContentRepo();
    androidProject = Project(
      id: const EntityId('proj_android_1'),
      name: 'Very Long Android Project Name That Needs Ellipsis Truncation in Workspace Header',
      type: ProjectType.android,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    envState = _FakeBuildEnvironmentState();
    buildController = _FakeBuildController();
  });

  Widget buildTestWidget({required Size surfaceSize}) {
    return MediaQuery(
      data: MediaQueryData(size: surfaceSize),
      child: MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: surfaceSize.width,
            height: surfaceSize.height,
            child: WorkspaceView(
              project: androidProject,
              workspaceRepository: workspaceRepo,
              contentRepository: contentRepo,
              environmentState: envState,
              buildController: buildController,
            ),
          ),
        ),
      ),
    );
  }

  group('Workspace Responsive Header Tests', () {
    testWidgets('renders all actions directly on wide screen (800px width)', (tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(buildTestWidget(surfaceSize: const Size(800, 600)));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('environment_quick_switch_chip')), findsOneWidget);
      expect(find.text('Local Win'), findsOneWidget);
      expect(find.byKey(const Key('build_apk_button')), findsOneWidget);
      expect(find.byKey(const Key('build_history_button')), findsOneWidget);
      expect(find.byKey(const Key('add_folder_button')), findsOneWidget);
      expect(find.byKey(const Key('add_file_button')), findsOneWidget);
      expect(find.byKey(const Key('workspace_overflow_menu')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('condenses header without overflow on compact screen (360px width)', (tester) async {
      tester.view.physicalSize = const Size(360, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(buildTestWidget(surfaceSize: const Size(360, 600)));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('environment_quick_switch_chip')), findsOneWidget);
      expect(find.text('Win'), findsOneWidget);
      expect(find.byKey(const Key('build_apk_button')), findsOneWidget);
      expect(find.byKey(const Key('add_file_button')), findsOneWidget);
      expect(find.byKey(const Key('workspace_overflow_menu')), findsOneWidget);

      // Primary actions preserved on compact screen
      expect(find.byKey(const Key('add_folder_button')), findsOneWidget);

      // Secondary actions folded into overflow menu
      expect(find.byKey(const Key('build_history_button')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('condenses chip label on ultra-compact screen (280px width)', (tester) async {
      tester.view.physicalSize = const Size(280, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(buildTestWidget(surfaceSize: const Size(280, 600)));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('environment_quick_switch_chip')), findsOneWidget);
      expect(find.text('W'), findsOneWidget);
      expect(find.byKey(const Key('build_apk_button')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('locks environment quick switch chip while build is in progress', (tester) async {
      tester.view.physicalSize = const Size(600, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(buildTestWidget(surfaceSize: const Size(600, 600)));
      await tester.pumpAndSettle();

      final chipFinder = find.byKey(const Key('environment_quick_switch_chip'));
      expect(chipFinder, findsOneWidget);
      final ActionChip initialChip = tester.widget(chipFinder);
      expect(initialChip.onPressed, isNotNull);

      // Trigger build busy
      buildController.setBusy(true);
      await tester.pump();

      final ActionChip busyChip = tester.widget(chipFinder);
      expect(busyChip.onPressed, isNull);

      // End build busy
      buildController.setBusy(false);
      await tester.pumpAndSettle();

      final ActionChip releasedChip = tester.widget(chipFinder);
      expect(releasedChip.onPressed, isNotNull);
    });
  });
}