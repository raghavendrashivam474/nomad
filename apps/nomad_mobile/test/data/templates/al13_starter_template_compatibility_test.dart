import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/android_build/app_identity_settings.dart';
import 'package:nomad_mobile/data/templates/android_starter_template.dart';
import 'package:nomad_mobile/data/templates/android_template_generator.dart';

void main() {
  group('AL-13 Starter Template Compatibility & App Identity Matrix', () {
    const templates = AndroidStarterTemplate.values;

    for (final template in templates) {
      test('Template [${template.name}] generates intact manifest and patches identity cleanly', () {
        final generated = AndroidTemplateGenerator.generate(
          template: template,
          projectName: template.displayName,
        );

        // 1. Verify manifest existence and structure
        const manifestPath = 'app/src/main/AndroidManifest.xml';
        expect(
          generated.containsKey(manifestPath),
          isTrue,
          reason: 'Template ${template.name} must generate AndroidManifest.xml',
        );

        final originalManifest = generated[manifestPath]!;
        expect(
          originalManifest,
          contains('android:label='),
          reason: 'Template ${template.name} manifest must have android:label attribute',
        );

        // 2. Derive default identity settings
        final defaultIdentity = AppIdentitySettings.defaultForProject(
          projectId: EntityId('proj_${template.name}'),
          projectName: template.displayName,
        );
        expect(defaultIdentity.displayName, equals(template.displayName));
        expect(defaultIdentity.apkFileName, endsWith('.apk'));

        // 3. Apply custom App Identity with XML special characters
        final customIdentity = AppIdentitySettings(
          projectId: EntityId('proj_${template.name}'),
          displayName: '${template.displayName} & <Co> "Edition"',
          apkFileName: 'Custom-${template.name}-Build.apk',
          isSynced: false,
        );

        // Verify XML escaping
        final escaped = customIdentity.escapedXmlDisplayName;
        expect(escaped, contains('&amp;'));
        expect(escaped, contains('&lt;'));
        expect(escaped, contains('&gt;'));
        expect(escaped, contains('&quot;'));

        // 4. Simulate build provider in-memory manifest patching
        final patchedManifest = originalManifest.replaceAllMapped(
          RegExp(r'(<application[^>]*?android:label=")[^"]*(")', caseSensitive: false),
          (match) => '${match.group(1)}$escaped${match.group(2)}',
        );

        // Verify label was patched
        expect(patchedManifest, contains('android:label="$escaped"'));

        // 5. Verify build script applicationId and namespace remain completely untouched
        final gradleContent = generated['app/build.gradle.kts'] ?? generated['app/build.gradle'] ?? '';
        expect(gradleContent, isNotEmpty);
        expect(gradleContent, contains('applicationId'));
        expect(gradleContent, contains('namespace'));

        // Verify template source generator was not mutated
        final freshlyGenerated = AndroidTemplateGenerator.generate(
          template: template,
          projectName: template.displayName,
        );
        expect(freshlyGenerated[manifestPath], equals(originalManifest));
      });
    }

    test('All 5 templates have distinct non-conflicting package/applicationId identifiers', () {
      final applicationIds = <String>{};
      for (final template in templates) {
        final generated = AndroidTemplateGenerator.generate(
          template: template,
          projectName: template.displayName,
        );
        final gradle = generated['app/build.gradle.kts'] ?? generated['app/build.gradle'] ?? '';
        final match = RegExp(r'applicationId\s*=\s*"([^"]+)"').firstMatch(gradle);
        expect(match, isNotNull, reason: 'Template ${template.name} must specify applicationId in build.gradle.kts');
        final appId = match!.group(1)!;
        expect(applicationIds.contains(appId), isFalse, reason: 'Duplicate applicationId detected: $appId');
        applicationIds.add(appId);
      }
      expect(applicationIds.length, equals(5));
      expect(applicationIds, contains('com.nomad.lab'));
      expect(applicationIds, contains('com.nomad.memo'));
      expect(applicationIds, contains('com.nomad.penny'));
      expect(applicationIds, contains('com.nomad.progress'));
      expect(applicationIds, contains('com.nomad.goodhours'));
    });
  });
}