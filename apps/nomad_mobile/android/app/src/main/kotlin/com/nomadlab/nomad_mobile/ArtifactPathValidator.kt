package com.nomadlab.nomad_mobile

import java.io.File
import java.io.IOException

object ArtifactPathValidator {
    const val ARTIFACT_DIR = "nomad_builds"

    /**
     * Validates that [filePath] resolves to a regular existing canonical file inside [artifactRootDir].
     * Rejects traversal, sibling directories with similar prefixes, directories, and empty files.
     * Returns the validated canonical [File], or null if validation fails.
     */
    fun validateArtifactPath(artifactRootDir: File, filePath: String): File? {
        val file = File(filePath)
        if (!file.exists() || !file.isFile || file.length() == 0L) {
            return null
        }

        val canonicalFile = try {
            file.canonicalFile
        } catch (e: IOException) {
            return null
        }

        val canonicalRoot = try {
            artifactRootDir.canonicalFile
        } catch (e: IOException) {
            return null
        }

        val rootPath = canonicalRoot.path
        val filePathCanonical = canonicalFile.path
        val requiredPrefix = rootPath + File.separator

        if (!filePathCanonical.startsWith(requiredPrefix)) {
            return null
        }

        if (!canonicalFile.isFile) {
            return null
        }

        return canonicalFile
    }
}
