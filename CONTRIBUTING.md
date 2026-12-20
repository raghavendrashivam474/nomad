# Contributing to Nomad

Thank you for contributing to Nomad — the mobile-first development lab.

---

## 1. Golden Rules for Development

1. **Build the Smallest Clean Foundation:** Do not implement speculative architecture or unearned capabilities. Build only what is scoped for the active task or sprint.
2. **Strict Module Boundaries:**
   - `packages/nomad_core`: Pure Dart domain primitives and contracts only. Zero Flutter UI dependencies.
   - `apps/nomad_mobile`: Presentation layer, responsive viewports, and local client device integration.
   - `cloud-build-worker`: Self-contained Android APK compiler environment and manifest materializer.
   - `cloud-build-api`: Asynchronous FastAPI build orchestration and artifact delivery service.
3. **Contract-Driven Design:** Inter-capability communication occurs strictly through explicit domain contracts and versioned APIs.
4. **Document Architectural Changes:** Any structural or boundary change requires an Architecture Decision Record (ADR) in `docs/adr/` or the phase-specific decision directory.
5. **Pre-Implementation Safety:** Always run `git status` and inspect existing code before modifying. Never run destructive Git commands.

---

## 2. Development Workflow

### Prerequisites
- **Mobile / Core**: Dart SDK `>= 3.0.0`, Flutter SDK (stable channel), Android SDK / build tools.
- **Cloud Build Subsystems**: Python `>= 3.11`, `pytest`, Docker (optional, for containerized worker validation).

### Working on `nomad_core` (Pure Dart)
```bash
cd packages/nomad_core
dart pub get
dart analyze --fatal-infos
dart test
dart format .
```

### Working on `nomad_mobile` (Flutter)
```bash
cd apps/nomad_mobile
flutter pub get
flutter analyze --fatal-infos
flutter test
flutter format .
flutter run
```

### Working on `cloud-build-worker` (Python)
```bash
cd cloud-build-worker
python -m venv .venv
source .venv/bin/activate  # Or .venv\Scripts\Activate.ps1 on Windows
pip install -r requirements.txt
pytest
```

### Working on `cloud-build-api` (FastAPI)
```bash
cd cloud-build-api
python -m venv .venv
source .venv/bin/activate  # Or .venv\Scripts\Activate.ps1 on Windows
pip install -r requirements.txt
pytest
uvicorn src.main:app --host 0.0.0.0 --port 8088 --reload
```

---

## 3. Pull Request & Commit Checklist
Before submitting changes or committing:

- [ ] Dart code is formatted (`dart format .`).
- [ ] Static analysis passes with zero issues (`dart analyze` / `flutter analyze`).
- [ ] All Dart/Flutter tests pass (`dart test` / `flutter test`).
- [ ] Python tests pass across all cloud build subsystems (`pytest` in `cloud-build-worker` and `cloud-build-api`).
- [ ] Any architectural modification includes an ADR in `docs/adr/`.
- [ ] No speculative folders or unneeded dependencies were introduced.