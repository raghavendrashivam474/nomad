# AL-14 · Archive Format Specification

---

## 1. Type A — Nomad Project Archive (`nomad-project.json`)

Nomad archives include a root-level descriptor:

```json
{
  "format": "nomad-project",
  "formatVersion": 1,
  "project": {
    "name": "My Portfolio",
    "type": "web",
    "entryPoint": "index.html"
  }
}

```

### Fields:

* `format`: Constant `"nomad-project"`.
* `formatVersion`: Integer (`1`).
* `project.name`: Default display name for the imported project.
* `project.type`: `"web"` or `"android"`.
* `project.entryPoint`: Optional entry point path (e.g. `"index.html"`).

---

## 2. Type B — Ordinary ZIP Archive

An archive created outside Nomad without `nomad-project.json`.

### Detection Heuristics:

* **Web Project**:
* Contains `index.html` or `index.htm` at root or project subfolder.
* Supporting CSS/JS/images.


* **Android Project**:
* Contains `build.gradle`, `build.gradle.kts`, or `settings.gradle`.
* Contains `AndroidManifest.xml` or `app/src/main/AndroidManifest.xml`.
* Contains Kotlin/Java source files.



---

## 3. Ambiguous Archives

* If neither or both heuristics match with high confidence, an **Import Preview Dialog** is presented to let the user select Web or Android.
* If the archive fails structural validation for the chosen type, import is cleanly rejected.