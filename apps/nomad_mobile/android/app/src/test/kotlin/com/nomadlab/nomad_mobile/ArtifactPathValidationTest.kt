package com.nomadlab.nomad_mobile

import org.junit.Assert.*
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File

class ArtifactPathValidationTest {

    @get:Rule
    val tempFolder = TemporaryFolder()

    private lateinit var cacheDir: File
    private lateinit var artifactRootDir: File

    @Before
    fun setUp() {
        cacheDir = tempFolder.newFolder("mock_cache")
        artifactRootDir = File(cacheDir, ArtifactPathValidator.ARTIFACT_DIR).apply { mkdirs() }
    }

    // ─── Test Group A: Valid Artifact Paths ──────────────────────────────

    @Test
    fun testValidArtifactInProjectSubdirectoryIsAccepted() {
        val projectDir = File(artifactRootDir, "proj-123").apply { mkdirs() }
        val apkFile = File(projectDir, "app-debug-12345.apk").apply {
            writeBytes(byteArrayOf(0x50, 0x4B, 0x03, 0x04, 0x00)) // valid non-empty APK header
        }

        val result = ArtifactPathValidator.validateArtifactPath(artifactRootDir, apkFile.absolutePath)
        assertNotNull("Valid artifact inside project directory must be accepted", result)
        assertEquals(apkFile.canonicalFile, result)
    }

    @Test
    fun testValidArtifactDirectlyInArtifactRootIsAccepted() {
        val apkFile = File(artifactRootDir, "root-artifact.apk").apply {
            writeText("dummy-apk-content")
        }

        val result = ArtifactPathValidator.validateArtifactPath(artifactRootDir, apkFile.absolutePath)
        assertNotNull("Valid artifact directly under artifact root must be accepted", result)
        assertEquals(apkFile.canonicalFile, result)
    }

    // ─── Test Group B: Traversal Rejection ────────────────────────────────

    @Test
    fun testParentDirectoryTraversalIsRejected() {
        val outsideFile = File(cacheDir, "outside.apk").apply {
            writeText("outside-content")
        }
        val traversalPath = File(artifactRootDir, "../outside.apk").absolutePath

        val result = ArtifactPathValidator.validateArtifactPath(artifactRootDir, traversalPath)
        assertNull("Path traversing outside artifact root must be rejected", result)
    }

    @Test
    fun testSystemRootTraversalIsRejected() {
        val traversalPath = File(artifactRootDir, "../../../../../etc/hosts").absolutePath
        val result = ArtifactPathValidator.validateArtifactPath(artifactRootDir, traversalPath)
        assertNull("System path traversal must be rejected", result)
    }

    // ─── Test Group C: Similar-Name Sibling Rejection (Prefix Weakness) ──

    @Test
    fun testSiblingDirectoryWithSimilarNamePrefixIsRejected() {
        val siblingDir = File(cacheDir, "nomad_builds_backup").apply { mkdirs() }
        val siblingApk = File(siblingDir, "stolen.apk").apply {
            writeText("malicious-or-backup-content")
        }

        val result = ArtifactPathValidator.validateArtifactPath(artifactRootDir, siblingApk.absolutePath)
        assertNull(
            "Sibling directory sharing string prefix ('nomad_builds_backup') must be rejected",
            result
        )
    }

    @Test
    fun testSiblingDirectoryWithTrailingDotPrefixIsRejected() {
        val siblingDir = File(cacheDir, "nomad_builds.bak").apply { mkdirs() }
        val siblingApk = File(siblingDir, "app.apk").apply {
            writeText("backup-content")
        }

        val result = ArtifactPathValidator.validateArtifactPath(artifactRootDir, siblingApk.absolutePath)
        assertNull("Sibling directory with dot extension must be rejected", result)
    }

    // ─── Test Group D: Invalid Artifacts ─────────────────────────────────

    @Test
    fun testMissingFileIsRejected() {
        val nonExistent = File(artifactRootDir, "proj-123/missing.apk").absolutePath
        val result = ArtifactPathValidator.validateArtifactPath(artifactRootDir, nonExistent)
        assertNull("Non-existent file path must be rejected", result)
    }

    @Test
    fun testDirectoryInputIsRejected() {
        val subDir = File(artifactRootDir, "proj-123").apply { mkdirs() }
        val result = ArtifactPathValidator.validateArtifactPath(artifactRootDir, subDir.absolutePath)
        assertNull("Directory path passed as artifact must be rejected", result)
    }

    @Test
    fun testArtifactRootItselfIsRejected() {
        val result = ArtifactPathValidator.validateArtifactPath(artifactRootDir, artifactRootDir.absolutePath)
        assertNull("Artifact root directory itself must be rejected", result)
    }

    @Test
    fun testEmptyFileIsRejected() {
        val emptyApk = File(artifactRootDir, "empty.apk").apply {
            createNewFile()
        }
        val result = ArtifactPathValidator.validateArtifactPath(artifactRootDir, emptyApk.absolutePath)
        assertNull("Zero-byte file must be rejected", result)
    }
}
