import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_mobile/android_build/providers/build_provider.dart';
import 'package:nomad_mobile/data/repositories/build_settings_repository.dart';
import 'package:nomad_mobile/ui/android/build_environment_selector.dart';

class _FakeRepository extends BuildSettingsRepository {
  BuildProviderType? saved;
  _FakeRepository([this.saved]);

  @override
  Future<BuildProviderType?> getSelectedEnvironment() async => saved;

  @override
  Future<void> saveSelectedEnvironment(BuildProviderType type) async {
    saved = type;
  }
}

void main() {
  Future<void> pump(
    WidgetTester tester,
    _FakeRepository repository,
    Set<BuildProviderType> available,
  ) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: BuildEnvironmentSelector(
            repository: repository,
            probe: (type) async => BuildCapabilities(
              providerType: type,
              providerName: type.name,
              isAvailable: available.contains(type),
              unavailableReason: 'offline',
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('persists an available selection', (tester) async {
    final repository = _FakeRepository();
    await pump(tester, repository, {BuildProviderType.remoteRunner});
    await tester.tap(find.byKey(const ValueKey('build_env_remoteRunner')));
    await tester.pumpAndSettle();
    expect(repository.saved, BuildProviderType.remoteRunner);
  });

  testWidgets('blocks unavailable targets and shows the reason',
      (tester) async {
    final repository = _FakeRepository();
    await pump(tester, repository, {BuildProviderType.remoteRunner});
    await tester.tap(find.byKey(const ValueKey('build_env_hostLocal')));
    await tester.pumpAndSettle();
    expect(repository.saved, isNull);
    expect(find.text('Unavailable: offline'), findsNWidgets(2));
  });

  testWidgets('keeps an offline saved target and warns', (tester) async {
    final repository = _FakeRepository(BuildProviderType.hostLocal);
    await pump(tester, repository, {BuildProviderType.remoteRunner});
    expect(repository.saved, BuildProviderType.hostLocal);
    expect(find.byKey(const ValueKey('build_env_warning')), findsOneWidget);
  });
}