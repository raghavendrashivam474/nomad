import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'android_build/artifact_manager.dart';
import 'app/nomad_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  } else {
    // Eagerly resolve and align artifact base directory with Android cacheDir
    try {
      await ArtifactManager.resolveProductionDirectory();
    } catch (e) {
      debugPrint('Warning: Could not eagerly resolve artifact production directory: $e');
    }
  }
  runApp(const NomadApp());
}
