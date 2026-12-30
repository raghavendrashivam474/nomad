import 'package:flutter_test/flutter_test.dart';
import 'package:nomad_core/nomad_core.dart';

void main() {
  group('NomadMimeTypes Tests', () {
    test('resolves standard web files correctly', () {
      expect(NomadMimeTypes.resolve('index.html'),
          equals('text/html; charset=utf-8'));
      expect(NomadMimeTypes.resolve('style.css'),
          equals('text/css; charset=utf-8'));
      expect(NomadMimeTypes.resolve('script.js'),
          equals('application/javascript; charset=utf-8'));
      expect(NomadMimeTypes.resolve('module.mjs'),
          equals('application/javascript; charset=utf-8'));
      expect(NomadMimeTypes.resolve('config.json'),
          equals('application/json; charset=utf-8'));
    });

    test('is case-insensitive', () {
      expect(NomadMimeTypes.resolve('INDEX.HTML'),
          equals('text/html; charset=utf-8'));
      expect(NomadMimeTypes.resolve('Style.Css'),
          equals('text/css; charset=utf-8'));
      expect(NomadMimeTypes.resolve('SCRIPT.JS'),
          equals('application/javascript; charset=utf-8'));
    });

    test('handles path strings correctly', () {
      expect(NomadMimeTypes.resolve('css/responsive.css'),
          equals('text/css; charset=utf-8'));
      expect(NomadMimeTypes.resolve('/assets/images/logo.png'),
          equals('image/png'));
      expect(NomadMimeTypes.resolve('C:\\\\Documents\\\\index.htm'),
          equals('text/html; charset=utf-8'));
    });

    test('resolves common image formats and assets', () {
      expect(NomadMimeTypes.resolve('icon.ico'), equals('image/x-icon'));
      expect(NomadMimeTypes.resolve('image.jpg'), equals('image/jpeg'));
      expect(NomadMimeTypes.resolve('image.jpeg'), equals('image/jpeg'));
      expect(NomadMimeTypes.resolve('image.png'), equals('image/png'));
      expect(NomadMimeTypes.resolve('vector.svg'), equals('image/svg+xml'));
      expect(NomadMimeTypes.resolve('animation.gif'), equals('image/gif'));
      expect(NomadMimeTypes.resolve('modern.webp'), equals('image/webp'));
      expect(NomadMimeTypes.resolve('notes.txt'),
          equals('text/plain; charset=utf-8'));
    });

    test('returns fallback for unknown or missing extensions', () {
      expect(NomadMimeTypes.resolve('no_extension'),
          equals('application/octet-stream'));
      expect(NomadMimeTypes.resolve('file.unknown_ext'),
          equals('application/octet-stream'));
      expect(NomadMimeTypes.resolve('.'), equals('application/octet-stream'));
      expect(NomadMimeTypes.resolve('ends_with_dot.'),
          equals('application/octet-stream'));
      expect(NomadMimeTypes.resolve(''), equals('application/octet-stream'));
    });
  });
}
