import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';
import 'package:nomad_mobile/portability/archive_inspection_result.dart';
import 'package:nomad_mobile/portability/nomad_project_metadata.dart';
import 'package:nomad_mobile/ui/portability/import_preview_dialog.dart';

void main() {
  Widget buildTestDialog(ArchiveInspectionResult inspection, {void Function(ImportConfirmation?)? onResult}) {
    return MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            key: const Key('open_dialog_button'),
            onPressed: () async {
              final result = await ImportPreviewDialog.show(
                context,
                inspection: inspection,
              );
              onResult?.call(result);
            },
            child: const Text('Open Dialog'),
          ),
        ),
      ),
    );
  }

  group('ImportPreviewDialog', () {
    testWidgets('renders Type A Nomad archive and allows confirmation', (tester) async {
      ImportConfirmation? confirmation;
      const metadata = NomadProjectMetadata(
        name: 'My Nomad App',
        type: ProjectType.android,
      );
      const inspection = ArchiveInspectionResult(
        isNomadArchive: true,
        nomadMetadata: metadata,
        detectedType: ProjectType.android,
        isAmbiguous: false,
        suggestedName: 'My Nomad App',
        rootPrefix: '',
        fileCount: 24,
        uncompressedByteSize: 1024 * 512, // 512 KB
      );

      await tester.pumpWidget(buildTestDialog(inspection, onResult: (res) => confirmation = res));
      await tester.tap(find.byKey(const Key('open_dialog_button')));
      await tester.pumpAndSettle();

      expect(find.text('Import Project'), findsNWidgets(2));
      expect(find.text('Verified Nomad Project metadata descriptor'), findsOneWidget);
      expect(find.text('24'), findsOneWidget);
      expect(find.text('512.0 KB'), findsOneWidget);
      expect(find.text('Nomad Format (Type A)'), findsOneWidget);

      // Edit project name
      final nameField = find.byKey(const Key('import_project_name_input'));
      expect(nameField, findsOneWidget);
      await tester.enterText(nameField, 'Renamed Nomad App');

      // Confirm
      final confirmButton = find.byKey(const Key('import_dialog_confirm_button'));
      await tester.tap(confirmButton);
      await tester.pumpAndSettle();

      expect(confirmation, isNotNull);
      expect(confirmation!.projectName, equals('Renamed Nomad App'));
      expect(confirmation!.projectType, equals(ProjectType.android));
    });

    testWidgets('renders Type B generic archive with type dropdown and allows type change', (tester) async {
      ImportConfirmation? confirmation;
      const inspection = ArchiveInspectionResult(
        isNomadArchive: false,
        detectedType: ProjectType.web,
        isAmbiguous: true,
        suggestedName: 'legacy-web-app',
        rootPrefix: 'legacy-web-app/',
        fileCount: 8,
        uncompressedByteSize: 1024 * 1024 * 2, // 2.00 MB
      );

      await tester.pumpWidget(buildTestDialog(inspection, onResult: (res) => confirmation = res));
      await tester.tap(find.byKey(const Key('open_dialog_button')));
      await tester.pumpAndSettle();

      expect(find.text('Archive structure is ambiguous. Select target type.'), findsOneWidget);
      expect(find.text('Generic ZIP (Type B)'), findsOneWidget);
      expect(find.text('legacy-web-app/'), findsOneWidget);

      // Switch type from Web to Android
      final dropdown = find.byKey(const Key('import_project_type_dropdown'));
      expect(dropdown, findsOneWidget);
      await tester.tap(dropdown);
      await tester.pumpAndSettle();

      final androidOption = find.text('Android Application').last;
      await tester.tap(androidOption);
      await tester.pumpAndSettle();

      // Confirm
      await tester.tap(find.byKey(const Key('import_dialog_confirm_button')));
      await tester.pumpAndSettle();

      expect(confirmation, isNotNull);
      expect(confirmation!.projectName, equals('legacy-web-app'));
      expect(confirmation!.projectType, equals(ProjectType.android));
    });

    testWidgets('displays security error and prevents confirmation when archive is unsafe', (tester) async {
      ImportConfirmation? confirmation;
      const inspection = ArchiveInspectionResult(
        isNomadArchive: false,
        isAmbiguous: false,
        suggestedName: 'evil-archive',
        rootPrefix: '',
        fileCount: 0,
        uncompressedByteSize: 0,
        securityError: 'Zip Slip path traversal detected: ../../../etc/passwd',
      );

      await tester.pumpWidget(buildTestDialog(inspection, onResult: (res) => confirmation = res));
      await tester.tap(find.byKey(const Key('open_dialog_button')));
      await tester.pumpAndSettle();

      expect(find.text('Archive Security Error'), findsOneWidget);
      expect(find.text('Zip Slip path traversal detected: ../../../etc/passwd'), findsOneWidget);
      expect(find.byKey(const Key('import_dialog_confirm_button')), findsNothing);

      // Cancel button should be available
      await tester.tap(find.byKey(const Key('import_dialog_cancel_button')));
      await tester.pumpAndSettle();

      expect(confirmation, isNull);
    });

    testWidgets('displays warning container when sensitive files are detected', (tester) async {
      const inspection = ArchiveInspectionResult(
        isNomadArchive: true,
        detectedType: ProjectType.web,
        isAmbiguous: false,
        suggestedName: 'secret-app',
        rootPrefix: '',
        fileCount: 12,
        uncompressedByteSize: 1024 * 64,
        warnings: [
          'Archive contains .env which may contain private secrets or API keys.',
          'Archive contains release.keystore which may contain private signing keys.',
        ],
      );

      await tester.pumpWidget(buildTestDialog(inspection));
      await tester.tap(find.byKey(const Key('open_dialog_button')));
      await tester.pumpAndSettle();

      expect(find.text('Sensitive Files Detected'), findsOneWidget);
      expect(
        find.text('• Archive contains .env which may contain private secrets or API keys.'),
        findsOneWidget,
      );
      expect(
        find.text('• Archive contains release.keystore which may contain private signing keys.'),
        findsOneWidget,
      );
    });

    testWidgets('cancelling dialog returns null', (tester) async {
      ImportConfirmation? confirmation = const ImportConfirmation(
        projectName: 'sentinel',
        projectType: ProjectType.web,
      );
      const inspection = ArchiveInspectionResult(
        isNomadArchive: true,
        detectedType: ProjectType.web,
        isAmbiguous: false,
        suggestedName: 'sample-project',
        rootPrefix: '',
        fileCount: 5,
        uncompressedByteSize: 1024,
      );

      await tester.pumpWidget(buildTestDialog(inspection, onResult: (res) => confirmation = res));
      await tester.tap(find.byKey(const Key('open_dialog_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('import_dialog_cancel_button')));
      await tester.pumpAndSettle();

      expect(confirmation, isNull);
    });
  });
}

