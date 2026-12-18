# Anesthesia Crash Course (`szabmu_mcq_bank`)

Flutter Progressive Web App (PWA) and cross-platform FCPS Anesthesiology MCQ bank backed by Firebase (Auth, Firestore, Hosting CDN, Cloud Functions) with 100% offline Hive caching.

- **Live PWA:** https://anesthesiacrashcourse.web.app
- **Firebase Project:** `anesthesia-crash-course`
- **AI Agent / Developer Handover:** See [AI_AGENT_HANDOVER.md](./AI_AGENT_HANDOVER.md) for the complete architecture, database schema, security findings, runbook, and MCQ error-correction workflow.
- **Core Source MCQ Files:** Located in [`source_mcqs/`](./source_mcqs/) (`web_test_project/` copied from `D:\Web Apps\web test-project`, and `book_jsons/` copied from the 9 sibling per-book JSON folders) for auditing and correcting any wrongly marked answers.
- **MCQ Audit & Fix Pipeline:** See [`scripts/audit_summary.md`](./scripts/audit_summary.md) and [`scripts/fixes_summary.md`](./scripts/fixes_summary.md).

## Quick Start

```powershell
flutter pub get
flutter analyze lib
flutter test test/quiz_helpers_test.dart
flutter build web --release
```

