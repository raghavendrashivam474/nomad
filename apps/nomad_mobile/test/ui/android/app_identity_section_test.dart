import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/android_build/app_identity_settings.dart';
import 'package:nomad_mobile/ui/android/app_identity_section.dart';

void main() {
  testWidgets('AppIdentitySection renders initial settings and updates synchronized APK filename', (tester) async {
    const initial = AppIdentitySettings(
      projectId: EntityId('p-1'),
      displayName: 'Penny',
      apkFileName: 'Penny.apk',
      isSynced: true,
    );

    AppIdentitySettings? latest;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppIdentitySection(
            initialSettings: initial,
            onChanged: (updated) => latest = updated,
          ),
        ),
      ),
    );

    expect(find.text('App Identity'), findsOneWidget);
    expect(find.text('Penny'), findsOneWidget);
    expect(find.text('Penny.apk'), findsOneWidget);
    expect(find.byKey(const Key('app_identity_sync_switch')), findsOneWidget);

    // Edit display name -> APK filename should update automatically
    await tester.enterText(find.byKey(const Key('app_identity_display_name_field')), 'My Expenses');
    await tester.pumpAndSettle();

    expect(find.text('MyExpenses.apk'), findsOneWidget);
    expect(latest?.displayName, 'My Expenses');
    expect(latest?.apkFileName, 'MyExpenses.apk');
    expect(latest?.isSynced, isTrue);
  });

  testWidgets('AppIdentitySection disables sync on independent APK filename edit', (tester) async {
    const initial = AppIdentitySettings(
      projectId: EntityId('p-1'),
      displayName: 'Penny',
      apkFileName: 'Penny.apk',
      isSynced: true,
    );

    AppIdentitySettings? latest;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppIdentitySection(
            initialSettings: initial,
            onChanged: (updated) => latest = updated,
          ),
        ),
      ),
    );

    // User types into APK filename directly
    await tester.enterText(find.byKey(const Key('app_identity_apk_filename_field')), 'CustomName.apk');
    await tester.pumpAndSettle();

    expect(latest?.apkFileName, 'CustomName.apk');
    expect(latest?.isSynced, isFalse);

    // Subsequently editing display name should NOT overwrite CustomName.apk
    await tester.enterText(find.byKey(const Key('app_identity_display_name_field')), 'Penny Extra');
    await tester.pumpAndSettle();

    expect(find.text('CustomName.apk'), findsOneWidget);
    expect(latest?.displayName, 'Penny Extra');
    expect(latest?.apkFileName, 'CustomName.apk');
    expect(latest?.isSynced, isFalse);
  });

  testWidgets('AppIdentitySection displays validation errors on illegal inputs', (tester) async {
    const initial = AppIdentitySettings(
      projectId: EntityId('p-1'),
      displayName: 'Penny',
      apkFileName: 'Penny.apk',
      isSynced: false,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppIdentitySection(
            initialSettings: initial,
          ),
        ),
      ),
    );

    // Clear display name
    await tester.enterText(find.byKey(const Key('app_identity_display_name_field')), '');
    await tester.pumpAndSettle();
    expect(find.text('Application display name cannot be empty.'), findsOneWidget);

    // Invalid APK filename (no .apk)
    await tester.enterText(find.byKey(const Key('app_identity_apk_filename_field')), 'invalid_name');
    await tester.pumpAndSettle();
    expect(find.text('APK filename must end with .apk'), findsOneWidget);
  });
}
