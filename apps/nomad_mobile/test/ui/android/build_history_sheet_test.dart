import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/android_build/artifact_delivery_service.dart';
import 'package:nomad_mobile/android_build/artifact_manager.dart';
import 'package:nomad_mobile/ui/android/build_history_sheet.dart';
import 'package:path/path.dart' as p;

class FakeArtifactDeliveryService implements ArtifactDeliveryService {
  final List<String> exportCalls = [];
  final List<String> installCalls = [];
  final List<String> shareCalls = [];

  @override
  Future<ExportResult> exportArtifact(String sourcePath, {String? suggestedName}) async {
    exportCalls.add(sourcePath);
    return const ExportResult(success: true, cancelled: false, message: 'Exported');
  }

  @override
  Future<InstallResult> installPackage(String filePath) async {
    installCalls.add(filePath);
    return const InstallResult(launched: true, requiresPermission: false, cancelled: false, message: 'Launched');
  }

  @override
  Future<ShareResult> shareArtifact(String filePath, {String? title}) async {
    shareCalls.add(filePath);
    return const ShareResult(launched: true, message: 'Shared');
  }

  @override
  Future<bool> canRequestPackageInstalls() async => true;

  @override
  Future<bool> openInstallPermissionSettings() async => true;
}

Future<void> settleRealIo(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 40));
    });
    await tester.pump(const Duration(milliseconds: 50));
  }
}
void main() {
  late Directory tempDir;
  late ArtifactManager manager;
  late FakeArtifactDeliveryService delivery;
  const testProjectId = EntityId('test-history-proj');

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('nomad_history_test_');
    manager = ArtifactManager(baseDirectory: tempDir, maxRetainedPerProject: 3);
    delivery = FakeArtifactDeliveryService();
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets('renders empty state when no artifacts exist', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BuildHistorySheet(
            projectId: testProjectId,
            artifactManager: manager,
            deliveryService: delivery,
          ),
        ),
      ),
    );

    await settleRealIo(tester);

    expect(find.text('Build History & Artifacts'), findsOneWidget);
    expect(find.text('No build artifacts yet'), findsOneWidget);
  });

  testWidgets('renders artifacts and triggers install, export, share, delete', (tester) async {
    // Create a dummy APK
    late dynamic artifact;
    late Directory dummyApkDir;
    await tester.runAsync(() async {
      dummyApkDir = await Directory.systemTemp.createTemp('dummy_apk_');
      final dummyApk = File(p.join(dummyApkDir.path, 'app-debug.apk'));
      await dummyApk.writeAsString('FAKE_APK_CONTENT');
      artifact = await manager.storeArtifact(
        projectId: testProjectId,
        sourceApkPath: dummyApk.path,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BuildHistorySheet(
            projectId: testProjectId,
            projectName: 'My Test App',
            artifactManager: manager,
            deliveryService: delivery,
          ),
        ),
      ),
    );

    await settleRealIo(tester);

    expect(find.text('No build artifacts yet'), findsNothing);
    expect(find.text(artifact.fileName), findsOneWidget);
    expect(find.text('LATEST'), findsOneWidget);

    // Tap Install
    await tester.tap(find.byKey(Key('install_btn_${artifact.fileName}')));
    await settleRealIo(tester);
    expect(delivery.installCalls, hasLength(1));

    // Tap Export
    await tester.tap(find.byKey(Key('export_btn_${artifact.fileName}')));
    await settleRealIo(tester);
    expect(delivery.exportCalls, hasLength(1));

    // Tap Share
    await tester.tap(find.byKey(Key('share_btn_${artifact.fileName}')));
    await settleRealIo(tester);
    expect(delivery.shareCalls, hasLength(1));

    // Tap Delete -> shows dialog -> confirm
    await tester.tap(find.byKey(Key('delete_btn_${artifact.fileName}')));
    await settleRealIo(tester);

    expect(find.text('Delete Build Artifact?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm_delete_button')));
    await settleRealIo(tester);

    // After deletion, list should be empty
    expect(find.text('No build artifacts yet'), findsOneWidget);

    await tester.runAsync(() async {
      if (await dummyApkDir.exists()) {
        await dummyApkDir.delete(recursive: true);
      }
    });
  });
}
