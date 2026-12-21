"""
Project Materializer — AL-5 / AL-10.2
Materializes an Android project into an isolated workspace from template & inputs.
Safeguards against path traversal and unsafe inputs.
"""
import os
import shutil
from typing import Dict, Any


class MaterializationError(Exception):
    pass


def safe_relpath(path_str: str) -> str:
    """Validates and normalizes relative paths, preventing traversal or absolute access."""
    if path_str.startswith(("/", "\\")) or ":" in path_str:
        raise MaterializationError(f"Unsafe file path rejected (absolute path): {path_str}")
    normalized = os.path.normpath(path_str)
    if normalized.startswith("..") or os.path.isabs(normalized) or normalized.startswith(("/", "\\")):
        raise MaterializationError(f"Unsafe file path rejected (path traversal): {path_str}")
    return normalized


def materialize_project(
    workspace_dir: str,
    template_dir: str,
    wrapper_dir: str,
    project_config: Dict[str, Any]
) -> str:
    os.makedirs(workspace_dir, exist_ok=True)
    
    project_name = project_config.get("project_name", "NomadApp")
    package_name = project_config.get("package_name", "com.nomad.app")
    version_code = str(project_config.get("version_code", 1))
    version_name = str(project_config.get("version_name", "1.0"))
    
    replacements = {
        "__PROJECT_NAME__": project_name,
        "__PACKAGE_NAME__": package_name,
        "__VERSION_CODE__": version_code,
        "__VERSION_NAME__": version_name,
    }
    
    def copy_template_file(src_rel: str, dst_rel: str):
        src_path = os.path.join(template_dir, src_rel)
        dst_path = os.path.join(workspace_dir, dst_rel)
        os.makedirs(os.path.dirname(dst_path), exist_ok=True)
        with open(src_path, "r", encoding="utf-8") as f:
            content = f.read()
        for k, v in replacements.items():
            content = content.replace(k, v)
        with open(dst_path, "w", encoding="utf-8", newline="\n") as f:
            f.write(content)

    # 1. Materialize Gradle files and Manifest from templates as baseline
    copy_template_file("settings.gradle.kts", "settings.gradle.kts")
    copy_template_file("build.gradle.kts", "build.gradle.kts")
    copy_template_file("app/build.gradle.kts", "app/build.gradle.kts")
    copy_template_file("app/src/main/AndroidManifest.xml", "app/src/main/AndroidManifest.xml")
    copy_template_file("app/src/main/res/values/strings.xml", "app/src/main/res/values/strings.xml")
    
    # 2. Materialize Gradle wrapper
    for item in ["gradlew", "gradlew.bat", "gradle"]:
        src = os.path.join(wrapper_dir, item)
        dst = os.path.join(workspace_dir, item)
        if os.path.isdir(src):
            shutil.copytree(src, dst, dirs_exist_ok=True)
        elif os.path.isfile(src):
            shutil.copy2(src, dst)
            
    # Set execution bit on gradlew for Linux
    gradlew_sh = os.path.join(workspace_dir, "gradlew")
    if os.path.isfile(gradlew_sh):
        try:
            os.chmod(gradlew_sh, 0o755)
        except Exception:
            pass

    # 3. Inject User Files or default MainActivity
    user_files = project_config.get("files", {})
    has_kotlin_source = False
    
    for rel_path, content in user_files.items():
        clean_path = safe_relpath(rel_path)
        
        # AL-10.2 Fix: If user path is already project-root relative (starts with app/ or is root file),
        # place it directly under workspace_dir. Otherwise, place under app/src/main/.
        norm_posix = clean_path.replace("\\", "/")
        if norm_posix.startswith("app/") or norm_posix in ["build.gradle.kts", "settings.gradle.kts", "gradle.properties"]:
            target_path = os.path.join(workspace_dir, clean_path)
        else:
            target_path = os.path.join(workspace_dir, "app", "src", "main", clean_path)
            
        os.makedirs(os.path.dirname(target_path), exist_ok=True)
        with open(target_path, "w", encoding="utf-8", newline="\n") as f:
            f.write(content)
            
        if clean_path.endswith(".kt") or clean_path.endswith(".java"):
            has_kotlin_source = True

    if not has_kotlin_source:
        pkg_path = package_name.replace(".", "/")
        default_act_dst = os.path.join(workspace_dir, "app", "src", "main", "java", pkg_path, "MainActivity.kt")
        os.makedirs(os.path.dirname(default_act_dst), exist_ok=True)
        with open(os.path.join(template_dir, "DefaultMainActivity.kt"), "r", encoding="utf-8") as f:
            act_code = f.read()
        for k, v in replacements.items():
            act_code = act_code.replace(k, v)
        with open(default_act_dst, "w", encoding="utf-8", newline="\n") as f:
            f.write(act_code)

    return workspace_dir