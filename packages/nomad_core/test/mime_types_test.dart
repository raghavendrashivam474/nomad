import 'package:test/test.dart';
import 'package:nomad_core/nomad_core.dart';

void main() {
  group('NomadMimeTypes.fallback', () {
    test('is application/octet-stream', () {
      expect(NomadMimeTypes.fallback, 'application/octet-stream');
    });
  });

  group('NomadMimeTypes.resolve (filename/path semantics)', () {
    test('resolves markup, style, script and data types', () {
      expect(NomadMimeTypes.resolve('index.html'), 'text/html; charset=utf-8');
      expect(NomadMimeTypes.resolve('page.htm'), 'text/html; charset=utf-8');
      expect(NomadMimeTypes.resolve('style.css'), 'text/css; charset=utf-8');
      expect(NomadMimeTypes.resolve('script.js'),
          'application/javascript; charset=utf-8');
      expect(NomadMimeTypes.resolve('module.mjs'),
          'application/javascript; charset=utf-8');
      expect(NomadMimeTypes.resolve('config.json'),
          'application/json; charset=utf-8');
      expect(NomadMimeTypes.resolve('notes.txt'), 'text/plain; charset=utf-8');
    });

    test('resolves image types', () {
      expect(NomadMimeTypes.resolve('vector.svg'), 'image/svg+xml');
      expect(NomadMimeTypes.resolve('logo.png'), 'image/png');
      expect(NomadMimeTypes.resolve('photo.jpg'), 'image/jpeg');
      expect(NomadMimeTypes.resolve('photo.jpeg'), 'image/jpeg');
      expect(NomadMimeTypes.resolve('animation.gif'), 'image/gif');
      expect(NomadMimeTypes.resolve('modern.webp'), 'image/webp');
      expect(NomadMimeTypes.resolve('icon.ico'), 'image/x-icon');
    });

    test('is case-insensitive', () {
      expect(NomadMimeTypes.resolve('INDEX.HTML'), 'text/html; charset=utf-8');
      expect(NomadMimeTypes.resolve('Style.Css'), 'text/css; charset=utf-8');
      expect(NomadMimeTypes.resolve('SCRIPT.JS'),
          'application/javascript; charset=utf-8');
    });

    test('extracts the final extension from paths', () {
      expect(NomadMimeTypes.resolve('css/responsive.css'),
          'text/css; charset=utf-8');
      expect(NomadMimeTypes.resolve('/assets/images/logo.png'), 'image/png');
      expect(NomadMimeTypes.resolve('C:\\Documents\\index.htm'),
          'text/html; charset=utf-8');
    });

    test('falls back for names without an extension', () {
      expect(NomadMimeTypes.resolve('no_extension'), NomadMimeTypes.fallback);
      // Path semantics require a dot: a bare known word is a name, not an
      // extension. This preserves the replaced resolver's behavior exactly.
      expect(NomadMimeTypes.resolve('png'), NomadMimeTypes.fallback);
    });

    test('falls back for degenerate and unknown extensions', () {
      expect(
          NomadMimeTypes.resolve('file.unknown_ext'), NomadMimeTypes.fallback);
      expect(NomadMimeTypes.resolve('.'), NomadMimeTypes.fallback);
      expect(NomadMimeTypes.resolve('ends_with_dot.'), NomadMimeTypes.fallback);
      expect(NomadMimeTypes.resolve(''), NomadMimeTypes.fallback);
    });
  });

  group('NomadMimeTypes.forExtension (bare extension semantics)', () {
    test('resolves bare extensions without a dot', () {
      expect(NomadMimeTypes.forExtension('html'), 'text/html; charset=utf-8');
      expect(NomadMimeTypes.forExtension('css'), 'text/css; charset=utf-8');
      expect(NomadMimeTypes.forExtension('js'),
          'application/javascript; charset=utf-8');
      expect(NomadMimeTypes.forExtension('png'), 'image/png');
    });

    test('covers the terminal dispatcher union entries', () {
      expect(NomadMimeTypes.forExtension('woff'), 'font/woff');
      expect(NomadMimeTypes.forExtension('woff2'), 'font/woff2');
      expect(NomadMimeTypes.forExtension('ttf'), 'font/ttf');
      expect(NomadMimeTypes.forExtension('pdf'), 'application/pdf');
      expect(NomadMimeTypes.forExtension('zip'), 'application/zip');
      expect(NomadMimeTypes.forExtension('mp3'), 'audio/mpeg');
      expect(NomadMimeTypes.forExtension('mp4'), 'video/mp4');
      expect(NomadMimeTypes.forExtension('wasm'), 'application/wasm');
    });

    test('preserves exact _guessMime parity: no whitespace trimming', () {
      // The original _guessMime did NOT trim its input. A trailing space
      // produced a cache miss and returned the fallback. This test locks
      // that behavior to prevent silent normalization drift.
      expect(NomadMimeTypes.forExtension('png '), NomadMimeTypes.fallback);
      expect(NomadMimeTypes.forExtension(' html'), NomadMimeTypes.fallback);
      expect(NomadMimeTypes.forExtension('css '), NomadMimeTypes.fallback);
    });
    test('falls back for unknown and empty extensions', () {
      expect(NomadMimeTypes.forExtension('gz'), NomadMimeTypes.fallback);
      expect(NomadMimeTypes.forExtension('exe'), NomadMimeTypes.fallback);
      expect(NomadMimeTypes.forExtension(''), NomadMimeTypes.fallback);
    });
  });
}
