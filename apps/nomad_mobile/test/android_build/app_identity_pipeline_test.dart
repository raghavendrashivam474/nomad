import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/android_build/android_build_controller.dart';
import 'package:nomad_mobile/android_build/app_identity_settings.dart';
import 'package:nomad_mobile/android_build/artifact_manager.dart';
import 'package:nomad_mobile/android_build/build_result.dart';
import 'package:nomad_mobile/android_build/providers/build_provider.dart';

class MockPipelineProvider implements BuildProvider {
  BuildRequest? capturedRequest;

  @override
  Future<BuildCapabilities> getCapabilities() async {
    return const BuildCapabilities(
      providerType: BuildProviderType.hostLocal,
      providerName: 'Mock Host',
      isAvailable: true,
    );
  }

  @override
  Future<BuildResult> build(BuildRequest request) async {
    capturedRequest = request;
    return const BuildResult(
      status: BuildStatus.success,
      duration: Duration(milliseconds: 100),
      apkPath: '/dummy/path/app.apk',
      log: 'Mock compilation successful',
    );
  }

  @override
  void cancel() {}
}

void main() {
  test('dynamic XML manifest label replacement preserves package ID and attributes', () {
    const rawManifest = '''
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    package="com.example.counterdemo">
    <application
        android:label="Counter Demo"
        android:name="android.app.Application"
        android:icon="@mipmap/ic_launcher">
        <activity
            android:name=".MainActivity"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
    </application>
</manifest>
''';

    final settings = AppIdentitySettings.defaultForProject(
      projectId: const EntityId('proj-1'),
      projectName: 'Rock & Roll <Studio> "Pro"',
    );

    final label = settings.escapedXmlDisplayName;
    final patched = rawManifest.replaceAllMapped(
      RegExp(r'(<application[^>]*?android:label=")[^"]*(")', caseSensitive: false),
      (match) => '${match.group(1)}$label${match.group(2)}',
    );

    // Verify package attribute is untouched
    expect(patched, contains('package="com.example.counterdemo"'));
    // Verify icon and name are untouched
    expect(patched, contains('android:icon="@mipmap/ic_launcher"'));
    expect(patched, contains('android:name="android.app.Application"'));
    // Verify escaped XML label is inserted cleanly
    expect(
      patched,
      contains('android:label="Rock &amp; Roll &lt;Studio&gt; &quot;Pro&quot;"'),
    );
  });

  test('AndroidBuildController forwards AppIdentitySettings into BuildRequest', () async {
    final mockProvider = MockPipelineProvider();
    final controller = AndroidBuildController(
      provider: mockProvider,
      artifactManager: ArtifactManager(baseDirectory: Directory.systemTemp),
    );

    const settings = AppIdentitySettings(
      projectId: EntityId('proj-abc'),
      displayName: 'My Custom App',
      apkFileName: 'MyCustomApp.apk',
      isSynced: false,
    );

    final result = await controller.startBuild(
      const EntityId('proj-abc'),
      targetProviderType: BuildProviderType.remoteRunner,
      identitySettings: settings,
    );

    expect(result.status, equals(BuildStatus.success));
    expect(mockProvider.capturedRequest, isNotNull);
    expect(mockProvider.capturedRequest!.targetProviderType, equals(BuildProviderType.remoteRunner));
    expect(mockProvider.capturedRequest!.identitySettings, equals(settings));
    expect(mockProvider.capturedRequest!.identitySettings?.apkFileName, equals('MyCustomApp.apk'));
  });
}


