import 'android_starter_template.dart';
import 'android_template.dart';
import 'android_template_config.dart';
import 'starters/memo_starter.dart';
import 'starters/penny_starter.dart';
import 'starters/progress_starter.dart';

/// Dispatches Android project generation based on the selected starter
/// template.
///
/// [AndroidStarterTemplate.counter] delegates to the unchanged AL-11
/// [AndroidTemplateConfig] so the default starter remains byte-identical
/// to the previous release. Every other template produces a complete,
/// self-contained Android application that shares only the Gradle and
/// Manifest infrastructure from [AndroidTemplate.files].
///
/// Note: starter templates add `material-icons-core` to their app module
/// (version resolved by the existing Compose BOM — no new version pins).
/// The Counter project is untouched and does not include this dependency.
class AndroidTemplateGenerator {
  const AndroidTemplateGenerator._();

  /// Package namespace for each starter template.
  static const Map<AndroidStarterTemplate, String> _packageNames = {
    AndroidStarterTemplate.counter: 'com.nomad.lab',
    AndroidStarterTemplate.memo: 'com.nomad.memo',
    AndroidStarterTemplate.penny: 'com.nomad.penny',
    AndroidStarterTemplate.progress: 'com.nomad.progress',
    AndroidStarterTemplate.goodHours: 'com.nomad.goodhours',
  };

  /// Generates the complete project file map for [template].
  ///
  /// [projectName] customizes the app label, Gradle root project name,
  /// and (for Counter) the greeting text.
  static Map<String, String> generate({
    required AndroidStarterTemplate template,
    required String projectName,
  }) {
    switch (template) {
      case AndroidStarterTemplate.counter:
        return AndroidTemplateConfig(
          appName: projectName,
          greetingText: projectName,
          includeCounterComponent: true,
        ).generateFiles();

      case AndroidStarterTemplate.memo:
        return _generateStarterProject(
          packageName: _packageNames[AndroidStarterTemplate.memo]!,
          projectName: projectName,
          kotlinFiles: MemoStarter.kotlinFiles,
        );

      case AndroidStarterTemplate.penny:
        return _generateStarterProject(
          packageName: _packageNames[AndroidStarterTemplate.penny]!,
          projectName: projectName,
          kotlinFiles: PennyStarter.kotlinFiles,
        );

      case AndroidStarterTemplate.progress:
        return _generateStarterProject(
          packageName: _packageNames[AndroidStarterTemplate.progress]!,
          projectName: projectName,
          kotlinFiles: ProgressStarter.kotlinFiles,
        );

      case AndroidStarterTemplate.goodHours:
        return _generateStarterProject(
          packageName: _packageNames[AndroidStarterTemplate.goodHours]!,
          projectName: projectName,
          kotlinFiles: _goodHoursPlaceholderFiles(),
        );
    }
  }

  /// Builds a starter project from the shared infrastructure plus the
  /// template's own Kotlin sources.
  static Map<String, String> _generateStarterProject({
    required String packageName,
    required String projectName,
    required Map<String, String> kotlinFiles,
  }) {
    final files = Map<String, String>.from(AndroidTemplate.files);

    // The starter provides its own MainActivity and application sources.
    files.remove('app/src/main/java/com/nomad/lab/MainActivity.kt');

    // Root project name.
    final safeName = projectName.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '');
    files['settings.gradle.kts'] = files['settings.gradle.kts']!
        .replaceAll(
            'NomadAndroidLab', safeName.isEmpty ? 'NomadApp' : safeName);

    // Module namespace / application id.
    files['app/build.gradle.kts'] = files['app/build.gradle.kts']!
        .replaceAll(
            'namespace = "com.nomad.lab"', 'namespace = "$packageName"')
        .replaceAll(
            'applicationId = "com.nomad.lab"', 'applicationId = "$packageName"')
        .replaceAll(
          'debugImplementation("androidx.compose.ui:ui-tooling")',
          'debugImplementation("androidx.compose.ui:ui-tooling")\n'
              '    implementation("androidx.compose.material:material-icons-core")',
        );

    // App label.
    files['app/src/main/AndroidManifest.xml'] =
        files['app/src/main/AndroidManifest.xml']!
            .replaceAll('android:label="Nomad Android Lab"',
                'android:label="$projectName"');

    // Template Kotlin sources under the template package directory.
    final packagePath = packageName.replaceAll('.', '/');
    for (final entry in kotlinFiles.entries) {
      files['app/src/main/java/$packagePath/${entry.key}'] = entry.value;
    }
    return files;
  }

  // ── Placeholders for templates implemented in later blocks ──────

  static Map<String, String> _pennyPlaceholderFiles() =>
      {'MainActivity.kt': _placeholder('com.nomad.penny', 'Penny')};

  static Map<String, String> _progressPlaceholderFiles() =>
      {'MainActivity.kt': _placeholder('com.nomad.progress', 'Progress')};

  static Map<String, String> _goodHoursPlaceholderFiles() =>
      {'MainActivity.kt': _placeholder('com.nomad.goodhours', 'GoodHours')};

  static String _placeholder(String packageName, String label) => '''
package $packageName

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme {
                Surface(modifier = Modifier.fillMaxSize()) {
                    Box(
                        modifier = Modifier.fillMaxSize(),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(text = "$label — starter under construction")
                    }
                }
            }
        }
    }
}
''';
}


