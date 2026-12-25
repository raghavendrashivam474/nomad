# AL-14 · Security Model & Archive Validation

---

## 1. Threat Matrix & Defense Strategy

| Threat | Risk | Enforcement Mechanism |
| :--- | :--- | :--- |
| **Zip Slip** (Path Traversal) | Malicious paths like `../../../../etc/passwd` escaping staging dir | Normalize all entry paths with `path.normalize()`. Reject any entry containing `..` segments, absolute paths (`/path` or `C:\path`), or null bytes. |
| **Zip Bomb** (Decompression Explosion) | Extremely high compression ratio causing Out Of Memory | Enforce max compression ratio of **100:1**. Enforce maximum total expanded size of **150 MB**. |
| **Excessive Entries** | Exhausting SQLite / filesystem handles | Enforce max **5,000 files** per archive. |
| **Oversized Single File** | Memory exhaustion during read | Enforce max **25 MB** per single file. |
| **Deep Directory Nesting** | Stack overflow / path limit issues | Enforce max directory depth of **16 levels**. |
| **Symbolic Links** | Arbitrary file read/overwrite | Reject symbolic links and hard links. |
| **Secret File Warning** | Accidental leak of `.env`, keystores, credentials | Flag `.env`, `*.keystore`, `*.jks`, `id_rsa` in the Import Preview with a warning banner. Do not execute or silently discard. |
| **Code Execution** | Untrusted code execution during import | Zero execution policy: No scripts, Gradle daemons, or WebViews are invoked during import/preview. |