"""
Build Error Classifier — AL-5
Adapted from Nomad apps/nomad_mobile/lib/android_build/build_error_classifier.dart
"""

class BuildErrorCategory:
    KOTLIN_COMPILATION = "KOTLIN_COMPILATION"
    JAVA_COMPILATION = "JAVA_COMPILATION"
    RESOURCE_RESOLUTION = "RESOURCE_RESOLUTION"
    MANIFEST_MERGE = "MANIFEST_MERGE"
    DEPENDENCY_RESOLUTION = "DEPENDENCY_RESOLUTION"
    GRADLE_CONFIGURATION = "GRADLE_CONFIGURATION"
    TIMEOUT = "TIMEOUT"
    UNKNOWN = "UNKNOWN"

def classify_build_error(log_text: str) -> str:
    if not log_text:
        return BuildErrorCategory.UNKNOWN
    
    if "e: " in log_text or "Unresolved reference" in log_text or "Compilation error" in log_text:
        return BuildErrorCategory.KOTLIN_COMPILATION
    if "error: cannot find symbol" in log_text or "javac" in log_text:
        return BuildErrorCategory.JAVA_COMPILATION
    if "AAPT: error:" in log_text or "resource not found" in log_text:
        return BuildErrorCategory.RESOURCE_RESOLUTION
    if "Manifest merger failed" in log_text:
        return BuildErrorCategory.MANIFEST_MERGE
    if "Could not resolve" in log_text or "Could not find" in log_text:
        return BuildErrorCategory.DEPENDENCY_RESOLUTION
    if "A problem occurred evaluating" in log_text or "Plugin with id" in log_text:
        return BuildErrorCategory.GRADLE_CONFIGURATION
    
    return BuildErrorCategory.UNKNOWN