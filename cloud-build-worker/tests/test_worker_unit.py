"""
Unit Tests for Nomad Cloud Build Worker — AL-5 / AL-10.2
"""
import os
import sys
import shutil
import tempfile
import unittest

# Ensure cloud-build-worker root is in sys.path
BASE_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
if BASE_DIR not in sys.path:
    sys.path.insert(0, BASE_DIR)

from src.error_classifier import classify_build_error, BuildErrorCategory
from src.verifier import verify_and_hash_apk, ArtifactVerificationError
from src.materializer import safe_relpath, MaterializationError, materialize_project


class TestErrorClassifier(unittest.TestCase):
    def test_kotlin_error(self):
        log = "e: /path/Main.kt: (10, 5): Unresolved reference: foo"
        self.assertEqual(classify_build_error(log), BuildErrorCategory.KOTLIN_COMPILATION)

    def test_java_error(self):
        log = "error: cannot find symbol\n  symbol:   class SomeClass"
        self.assertEqual(classify_build_error(log), BuildErrorCategory.JAVA_COMPILATION)

    def test_manifest_error(self):
        log = "Manifest merger failed with multiple errors"
        self.assertEqual(classify_build_error(log), BuildErrorCategory.MANIFEST_MERGE)

    def test_resource_error(self):
        log = "AAPT: error: resource not found: @string/missing_str"
        self.assertEqual(classify_build_error(log), BuildErrorCategory.RESOURCE_RESOLUTION)

    def test_unknown_error(self):
        self.assertEqual(classify_build_error("Random unclassified error"), BuildErrorCategory.UNKNOWN)


class TestMaterializer(unittest.TestCase):
    def setUp(self):
        self.test_ws = tempfile.mkdtemp()
        self.template_dir = os.path.join(BASE_DIR, "templates", "android")
        self.wrapper_dir = os.path.join(BASE_DIR, "templates", "gradle_wrapper")

    def tearDown(self):
        shutil.rmtree(self.test_ws, ignore_errors=True)

    def test_path_traversal_rejection(self):
        with self.assertRaises(MaterializationError):
            safe_relpath("../../etc/passwd")

    def test_absolute_path_rejection(self):
        with self.assertRaises(MaterializationError):
            safe_relpath("/root/test.txt")

    def test_safe_relpath(self):
        self.assertEqual(safe_relpath("java/com/App.kt"), os.path.normpath("java/com/App.kt"))

    def test_root_relative_materialization_path(self):
        """AL-10.2: Verifies files keyed with app/src/main/... are not nested into app/src/main/app/src/main/..."""
        payload = {
            "project_name": "TestApp",
            "package_name": "com.nomad.test",
            "files": {
                "app/src/main/java/com/nomad/test/MainActivity.kt": "// Kotlin code",
                "app/build.gradle.kts": "// custom app build",
                "settings.gradle.kts": "// custom settings",
            }
        }
        materialize_project(self.test_ws, self.template_dir, self.wrapper_dir, payload)
        
        expected_kt = os.path.join(self.test_ws, "app", "src", "main", "java", "com", "nomad", "test", "MainActivity.kt")
        nested_bug_kt = os.path.join(self.test_ws, "app", "src", "main", "app", "src", "main", "java", "com", "nomad", "test", "MainActivity.kt")
        
        self.assertTrue(os.path.isfile(expected_kt), f"Expected MainActivity at {expected_kt}")
        self.assertFalse(os.path.exists(nested_bug_kt), f"Bug: Nested duplicate path found at {nested_bug_kt}")


class TestVerifier(unittest.TestCase):
    def setUp(self):
        self.test_dir = tempfile.mkdtemp()

    def tearDown(self):
        shutil.rmtree(self.test_dir, ignore_errors=True)

    def test_missing_apk_rejection(self):
        missing_apk = os.path.join(self.test_dir, "nonexistent.apk")
        with self.assertRaises(ArtifactVerificationError):
            verify_and_hash_apk(missing_apk)

    def test_empty_apk_rejection(self):
        empty_apk = os.path.join(self.test_dir, "empty.apk")
        with open(empty_apk, "wb") as f:
            pass
        with self.assertRaises(ArtifactVerificationError):
            verify_and_hash_apk(empty_apk)

    def test_valid_apk_hash(self):
        valid_apk = os.path.join(self.test_dir, "app-debug.apk")
        with open(valid_apk, "wb") as f:
            f.write(b"PK\x03\x04test_apk_payload_data")
        res = verify_and_hash_apk(valid_apk)
        self.assertEqual(res["filename"], "app-debug.apk")
        self.assertGreater(res["size_bytes"], 0)
        self.assertEqual(len(res["sha256"]), 64)


if __name__ == "__main__":
    unittest.main()
