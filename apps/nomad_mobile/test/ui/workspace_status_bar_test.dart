import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/android_build/android_build_controller.dart';
import 'package:nomad_mobile/android_build/artifact_manager.dart';
import 'package:nomad_mobile/android_build/build_result.dart';
import 'package:nomad_mobile/android_build/providers/build_environment_state.dart';
import 'package:nomad_mobile/android_build/providers/build_provider.dart';
import 'package:nomad_mobile/ui/workspace_status_bar.dart';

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
  Future<void> setActiveProvider(BuildProviderType provider) async {
    _active = provider;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBuildController extends ChangeNotifier implements AndroidBuildController {
  bool _busy = false;
  BuildResult? _lastResult;

  @override
  bool get isBusy => _busy;

  @override
  BuildResult? get lastResult => _lastResult;

  @override
  ArtifactManager get artifactManager => ArtifactManager();

  @override
  BuildProviderType? get activeBuildProviderType => null;

  void setBusy(bool value) {
    _busy = value;
    notifyListeners();
  }

  void setLastResult(BuildResult? result) {
    _lastResult = result;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Project androidProject;
  late Project webProject;
  late _FakeBuildEnvironmentState envState;
  late _FakeBuildController buildController;

  setUp(() {
    androidProject = Project(
      id: const EntityId('proj_android_sb'),
      name: 'Android Test Project',
      type: ProjectType.android,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    webProject = Project(
      id: const EntityId('proj_web_sb'),
      name: 'Web Test Project',
      type: ProjectType.web,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    envState = _FakeBuildEnvironmentState();
    buildController = _FakeBuildController();
  });

  Widget buildTestWidget({
    required Project project,
    VoidCallback? onTriggerBuild,
    VoidCallback? onOpenDiagnostics,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: WorkspaceStatusBar(
          project: project,
          buildController: buildController,
          environmentState: envState,
          onTriggerBuild: onTriggerBuild,
          onOpenDiagnostics: onOpenDiagnostics,
        ),
      ),
    );
  }

  group('WorkspaceStatusBar Widget Tests', () {
    testWidgets('renders nothing for non-Android project', (tester) async {
      await tester.pumpWidget(buildTestWidget(project: webProject));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('environment_quick_switch_chip')), findsNothing);
      expect(find.byKey(const Key('build_apk_button')), findsNothing);
    });

    testWidgets('renders environment chip, Build APK, and History for Android project', (tester) async {
      bool buildTriggered = false;

      await tester.pumpWidget(buildTestWidget(
        project: androidProject,
        onTriggerBuild: () => buildTriggered = true,
      ));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('environment_quick_switch_chip')), findsOneWidget);
      expect(find.text('Local Windows'), findsOneWidget);

      final buildBtnFinder = find.byKey(const Key('build_apk_button'));
      expect(buildBtnFinder, findsOneWidget);
      expect(find.byKey(const Key('build_history_button')), findsOneWidget);
      // Diagnostics hidden when lastResult is null
      expect(find.byKey(const Key('build_diagnostics_button')), findsNothing);

      await tester.tap(buildBtnFinder);
      await tester.pump();
      expect(buildTriggered, isTrue);
    });

    testWidgets('displays Cloud label when active provider is remoteRunner', (tester) async {
      envState.activeProvider = BuildProviderType.remoteRunner;

      await tester.pumpWidget(buildTestWidget(project: androidProject));
      await tester.pumpAndSettle();

      expect(find.text('Cloud'), findsOneWidget);
      expect(find.text('Local Windows'), findsNothing);
    });

    testWidgets('displays Building APK spinner and locks environment chip when busy', (tester) async {
      await tester.pumpWidget(buildTestWidget(project: androidProject));
      await tester.pumpAndSettle();

      final chipFinder = find.byKey(const Key('environment_quick_switch_chip'));
      expect(tester.widget<ActionChip>(chipFinder).onPressed, isNotNull);

      buildController.setBusy(true);
      await tester.pump();

      expect(find.text('Building APK…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byKey(const Key('build_apk_button')), findsNothing);
      expect(tester.widget<ActionChip>(chipFinder).onPressed, isNull);
    });

    testWidgets('displays Diagnostics button when lastResult exists and invokes callback', (tester) async {
      bool diagnosticsOpened = false;
      buildController.setLastResult(const BuildResult(
        status: BuildStatus.failure,
        log: 'Compilation failed at task :app:compileDebugJavaWithJavac',
        duration: Duration(seconds: 4),
        errorMessage: 'Build compilation failed',
      ));

      await tester.pumpWidget(buildTestWidget(
        project: androidProject,
        onOpenDiagnostics: () => diagnosticsOpened = true,
      ));
      await tester.pumpAndSettle();

      final diagBtn = find.byKey(const Key('build_diagnostics_button'));
      expect(diagBtn, findsOneWidget);

      await tester.tap(diagBtn);
      await tester.pump();
      expect(diagnosticsOpened, isTrue);
    });
  });
}