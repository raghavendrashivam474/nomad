import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_mobile/android_build/artifact_delivery_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.nomadlab.nomad_mobile/artifact_delivery');
  late AndroidArtifactDeliveryService service;
  final log = <MethodCall>[];

  setUp(() {
    log.clear();
    service = AndroidArtifactDeliveryService();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      log.add(call);
      switch (call.method) {
        case 'exportArtifact':
          return {
            'success': true,
            'cancelled': false,
            'message': 'Export completed successfully.',
            'destinationUri': 'content://downloads/test.apk',
          };
        case 'installPackage':
          return {
            'launched': true,
            'requiresPermission': false,
            'cancelled': false,
            'message': 'Installer launched.',
          };
        case 'shareArtifact':
          return {'launched': true, 'message': 'Share sheet opened.'};
        case 'canRequestPackageInstalls':
          return true;
        case 'openInstallPermissionSettings':
          return true;
        default:
          return null;
      }
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('exportArtifact', () {
    test('sends correct arguments and parses success result', () async {
      final result = await service.exportArtifact(
        '/data/cache/nomad_builds/proj1/app-debug.apk',
        suggestedName: 'my-app.apk',
      );

      expect(log, hasLength(1));
      expect(log.first.method, 'exportArtifact');
      expect(log.first.arguments['sourcePath'],
          '/data/cache/nomad_builds/proj1/app-debug.apk');
      expect(log.first.arguments['suggestedName'], 'my-app.apk');

      expect(result.success, isTrue);
      expect(result.cancelled, isFalse);
      expect(result.destinationUri, 'content://downloads/test.apk');
    });

    test('handles PlatformException gracefully', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        throw PlatformException(
          code: 'INVALID_PATH',
          message: 'Source file is not a valid artifact.',
        );
      });

      final result = await service.exportArtifact('/bad/path.apk');
      expect(result.success, isFalse);
      expect(result.cancelled, isFalse);
      expect(result.message, contains('not a valid artifact'));
    });

    test('handles user cancellation', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        return {
          'success': false,
          'cancelled': true,
          'message': 'Export cancelled by user.',
        };
      });

      final result = await service.exportArtifact('/valid/path.apk');
      expect(result.success, isFalse);
      expect(result.cancelled, isTrue);
    });
  });

  group('installPackage', () {
    test('sends filePath and parses launch result', () async {
      final result = await service.installPackage('/cache/nomad_builds/proj/app.apk');

      expect(log, hasLength(1));
      expect(log.first.method, 'installPackage');
      expect(log.first.arguments['filePath'], '/cache/nomad_builds/proj/app.apk');

      expect(result.launched, isTrue);
      expect(result.requiresPermission, isFalse);
      expect(result.cancelled, isFalse);
    });

    test('handles permission requirement', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        return {
          'launched': false,
          'requiresPermission': true,
          'cancelled': false,
          'message': 'Installation from unknown sources is not permitted.',
        };
      });

      final result = await service.installPackage('/cache/nomad_builds/proj/app.apk');
      expect(result.launched, isFalse);
      expect(result.requiresPermission, isTrue);
    });

    test('handles PlatformException', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        throw PlatformException(code: 'URI_FAILED', message: 'Cannot create URI');
      });

      final result = await service.installPackage('/bad/path.apk');
      expect(result.launched, isFalse);
      expect(result.message, contains('Cannot create URI'));
    });
  });

  group('shareArtifact', () {
    test('sends filePath and title, parses result', () async {
      final result = await service.shareArtifact(
        '/cache/nomad_builds/proj/app.apk',
        title: 'Share My App',
      );

      expect(log, hasLength(1));
      expect(log.first.method, 'shareArtifact');
      expect(log.first.arguments['title'], 'Share My App');
      expect(result.launched, isTrue);
    });

    test('handles no compatible app', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        return {'launched': false, 'message': 'No application available'};
      });

      final result = await service.shareArtifact('/cache/app.apk');
      expect(result.launched, isFalse);
      expect(result.message, contains('No application available'));
    });
  });

  group('canRequestPackageInstalls', () {
    test('returns true when permitted', () async {
      expect(await service.canRequestPackageInstalls(), isTrue);
    });

    test('returns false on exception', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        throw PlatformException(code: 'ERROR');
      });
      expect(await service.canRequestPackageInstalls(), isFalse);
    });
  });

  group('openInstallPermissionSettings', () {
    test('returns true on success', () async {
      expect(await service.openInstallPermissionSettings(), isTrue);
    });

    test('returns false on failure', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        throw PlatformException(code: 'SETTINGS_FAILED');
      });
      expect(await service.openInstallPermissionSettings(), isFalse);
    });
  });
}
