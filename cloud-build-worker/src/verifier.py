"""
Artifact Verifier — AL-5
Validates produced APK, ensures non-zero size, and computes SHA-256.
"""
import os
import hashlib
from typing import Optional, Dict, Any

class ArtifactVerificationError(Exception):
    pass

def find_debug_apk(build_dir: str) -> Optional[str]:
    apk_search_path = os.path.join(build_dir, "app", "build", "outputs", "apk", "debug")
    if not os.path.isdir(apk_search_path):
        return None
    for f in os.listdir(apk_search_path):
        if f.endswith(".apk") and not f.endswith("-unaligned.apk"):
            return os.path.join(apk_search_path, f)
    return None

def verify_and_hash_apk(apk_path: str) -> Dict[str, Any]:
    if not os.path.isfile(apk_path):
        raise ArtifactVerificationError(f"APK file not found: {apk_path}")
    
    size_bytes = os.path.getsize(apk_path)
    if size_bytes == 0:
        raise ArtifactVerificationError(f"APK file is empty (0 bytes): {apk_path}")
    
    sha256 = hashlib.sha256()
    with open(apk_path, "rb") as f:
        while chunk := f.read(65536):
            sha256.update(chunk)
            
    return {
        "filename": os.path.basename(apk_path),
        "size_bytes": size_bytes,
        "sha256": sha256.hexdigest(),
        "path": os.path.abspath(apk_path)
    }