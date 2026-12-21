import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/android_build/artifact_manager.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late ArtifactManager manager;
  const projectId = EntityId('proj-123');

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('artifact_test_');
    manager = ArtifactManager(baseDirectory: tempDir, maxRetainedPerProject: 3);
  });

  tearDown(() async {
    ArtifactManager.setProductionBaseDirectory(null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('stores, lists and limits retained APK artifacts', () async {
    // Create fake source APKs
    final srcDir = await Directory.systemTemp.createTemp('src_apk_');
    final srcFiles = <File>[];
    for (var i = 0; i < 5; i++) {
      final f = File(p.join(srcDir.path, 'source_$i.apk'));
      await f.writeAsString('APK-CONTENT-$i');
      srcFiles.add(f);
    }

    try {
      // Store 5 artifacts sequentially
      for (var i = 0; i < 5; i++) {
        await manager.storeArtifact(
          projectId: projectId,
          sourceApkPath: srcFiles[i].path,
        );
        // Ensure microsecond timestamp uniqueness
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }

      final list = await manager.listArtifacts(projectId);
      expect(list.length, equals(3), reason: 'Should retain at most 3 artifacts');

      // Check newest-first ordering
      expect(
        list[0].modifiedAt.isAfter(list[1].modifiedAt) ||
            list[0].modifiedAt.isAtSameMomentAs(list[1].modifiedAt),
        isTrue,
      );

      final latest = await manager.getLatestArtifact(projectId);
      expect(latest, isNotNull);
      expect(latest!.filePath, equals(list.first.filePath));

      // Clear project artifacts
      await manager.clearProjectArtifacts(projectId);
      final emptyList = await manager.listArtifacts(projectId);
      expect(emptyList, isEmpty);
    } finally {
      if (await srcDir.exists()) {
        await srcDir.delete(recursive: true);
      }
    }
  });

  test('deleteArtifact removes a specific artifact file', () async {
    final srcDir = await Directory.systemTemp.createTemp('src_del_');
    final src = File(p.join(srcDir.path, 'app.apk'))..writeAsStringSync('DATA');

    try {
      final artifact = await manager.storeArtifact(
        projectId: projectId,
        sourceApkPath: src.path,
      );

      expect(await File(artifact.filePath).exists(), isTrue);

      final deleted = await manager.deleteArtifact(
        projectId: projectId,
        filePath: artifact.filePath,
      );
      expect(deleted, isTrue);
      expect(await File(artifact.filePath).exists(), isFalse);

      final list = await manager.listArtifacts(projectId);
      expect(list, isEmpty);
    } finally {
      if (await srcDir.exists()) {
        await srcDir.delete(recursive: true);
      }
    }
  });

  test('deleteArtifact returns false for non-existent file', () async {
    final fakePath = p.join(manager.getProjectDir(projectId).path, 'app-debug-999.apk');
    final deleted = await manager.deleteArtifact(
      projectId: projectId,
      filePath: fakePath,
    );
    expect(deleted, isFalse);
  });

  test('deleteArtifact rejects path outside project directory', () async {
    final outsideFile = p.join(tempDir.path, 'other_project', 'evil.apk');
    expect(
      () => manager.deleteArtifact(
        projectId: projectId,
        filePath: outsideFile,
      ),
      throwsArgumentError,
    );
  });

  group('ArtifactManager storage alignment & factory tests', () {
    test('default constructor uses productionBaseDirectory when configured', () {
      final customDir = Directory(p.join(tempDir.path, 'custom_nomad_builds'));
      ArtifactManager.setProductionBaseDirectory(customDir);

      final instance = ArtifactManager();
      expect(instance.baseDirectory.path, equals(customDir.path));
    });

    test('explicit baseDirectory overrides global productionBaseDirectory', () {
      final globalDir = Directory(p.join(tempDir.path, 'global_builds'));
      final localDir = Directory(p.join(tempDir.path, 'local_builds'));
      ArtifactManager.setProductionBaseDirectory(globalDir);

      final instance = ArtifactManager(baseDirectory: localDir);
      expect(instance.baseDirectory.path, equals(localDir.path));
    });

    test('productionBaseDirectory can be reset to null', () {
      ArtifactManager.setProductionBaseDirectory(tempDir);
      expect(ArtifactManager.productionBaseDirectory, isNotNull);

      ArtifactManager.setProductionBaseDirectory(null);
      expect(ArtifactManager.productionBaseDirectory, isNull);
    });
  });
}

