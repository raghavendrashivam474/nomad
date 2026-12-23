import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/android_build/artifact_manager.dart';

void main() {
  late Directory tempDir;
  late ArtifactManager manager;
  const projectId = EntityId('proj-custom-test');

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('nomad_art_test_');
    manager = ArtifactManager(baseDirectory: tempDir, maxRetainedPerProject: 3);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<File> createDummyApk([String name = 'source.apk']) async {
    final file = File('${tempDir.path}/$name');
    await file.writeAsBytes([0x50, 0x4B, 0x03, 0x04, 0x00, 0x01]);
    return file;
  }

  test('stores artifact with custom APK filename', () async {
    final dummy = await createDummyApk();
    final artifact = await manager.storeArtifact(
      projectId: projectId,
      sourceApkPath: dummy.path,
      customFileName: 'MyExpenses.apk',
    );

    expect(artifact.fileName, equals('MyExpenses.apk'));
    expect(File(artifact.filePath).existsSync(), isTrue);

    final latest = await manager.getLatestArtifact(projectId);
    expect(latest?.fileName, equals('MyExpenses.apk'));
  });

  test('preserves build history when storing successive builds with same custom filename', () async {
    final dummy1 = await createDummyApk('source1.apk');
    await manager.storeArtifact(
      projectId: projectId,
      sourceApkPath: dummy1.path,
      customFileName: 'Penny.apk',
    );

    // Sleep briefly so timestamps differ
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final dummy2 = await createDummyApk('source2.apk');
    final artifact2 = await manager.storeArtifact(
      projectId: projectId,
      sourceApkPath: dummy2.path,
      customFileName: 'Penny.apk',
    );

    expect(artifact2.fileName, equals('Penny.apk'));

    // Both builds exist in history
    final history = await manager.listArtifacts(projectId);
    expect(history.length, equals(2));
    expect(history.first.fileName, equals('Penny.apk'));
    expect(history.last.fileName, startsWith('Penny-'));
  });

  test('rejects path traversal and invalid extensions in customFileName', () async {
    final dummy = await createDummyApk();

    expect(
      manager.storeArtifact(
        projectId: projectId,
        sourceApkPath: dummy.path,
        customFileName: '../escape.apk',
      ),
      throwsArgumentError,
    );

    expect(
      manager.storeArtifact(
        projectId: projectId,
        sourceApkPath: dummy.path,
        customFileName: 'invalid.zip',
      ),
      throwsArgumentError,
    );

    expect(
      manager.storeArtifact(
        projectId: projectId,
        sourceApkPath: dummy.path,
        customFileName: 'subdir/test.apk',
      ),
      throwsArgumentError,
    );
  });
}
