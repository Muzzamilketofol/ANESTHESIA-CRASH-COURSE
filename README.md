# Anesthesia Crash Course (`szabmu_mcq_bank`)

Flutter Progressive Web App (PWA) and cross-platform FCPS Anesthesiology MCQ bank backed by Firebase (Auth, Firestore, Hosting CDN, Cloud Functions) with Hive storage for downloaded questions.

- **Live PWA:** https://anesthesiacrashcourse.web.app
- **Firebase Project:** `anesthesia-crash-course`
- **AI Agent / Developer Handover:** See [AI_AGENT_HANDOVER.md](./AI_AGENT_HANDOVER.md) for the complete architecture, database schema, security findings, runbook, and MCQ error-correction workflow.
- **Core Source MCQ Files:** Located in [`source_mcqs/`](./source_mcqs/) (`web_test_project/` copied from `D:\Web Apps\web test-project`, and `book_jsons/` copied from the 9 sibling per-book JSON folders) for auditing and correcting any wrongly marked answers.
- **MCQ Audit & Fix Pipeline:** See [`scripts/audit_summary.md`](./scripts/audit_summary.md) and [`scripts/fixes_summary.md`](./scripts/fixes_summary.md).

See [FCPS II revision and bank verification](REVISION.md) for the latest workflow, Spark estimates, review holds and offline checks.

## Quick Start

```powershell
flutter pub get
flutter analyze lib
flutter test
flutter build web --release --no-web-resources-cdn
python scripts/package_web.py
```


## Release checks

The web build needs the generated offline worker. The Hosting predeploy hook also checks for the separate question bank in `build/web/database_bundle.json`. Rebuild the worker after each Flutter build. First use requires connectivity to install the app and download questions. Sign-in and optional account backups require connectivity.

### Local verification

Use Flutter 3.41.9, Python 3, Node 22, Firebase CLI, Java for Firestore, Playwright and Chromium. Run the following from the repository root with the local Auth and Firestore emulators started in a separate terminal using `firebase emulators:start --project demo-anesthesia-release --only auth,firestore`. Use a fresh emulator for the rules test.

```powershell
flutter build web --release --no-web-resources-cdn --dart-define=LOCAL_EMULATORS=true -o build/demo
python scripts/package_web.py build/demo
$env:FIRESTORE_EMULATOR_HOST = "127.0.0.1:8912"
$env:FIREBASE_AUTH_EMULATOR_HOST = "127.0.0.1:8913"
node scripts/check_rules.cjs
node scripts/check_offline.cjs
node functions/test/index.test.js
```

The browser test uses a synthetic two-question bank and stores screenshots in `build/offline-check`. It simulates a broken release, closes the study tab, blocks networking, then opens a quiz, checks the explanation and advances. Also test a fully terminated installed PWA in airplane mode on iOS and Android, including a signed-in account and an update with existing downloads.

### Question bank and backend

Use the Admin bundle export for a current snapshot. Run `python scripts/reconcile_bank.py baseline.json corrections.json current.json candidate.json` with the reviewed baseline and corrections from the release review. This writes a new file only, rejects conflicts, and preserves additions. Inspect pending reports and run `dart scripts/audit_bundle.dart candidate.json`. Rakesh Q47, Q58 and Q134 are temporarily hidden from quizzes pending clinical review. Preserve their IDs. Keep reviewed data separate from Hosting until the live records, rollback backup and matching bundle version have been verified. The historical fixes manifest includes destructive operations.

Use an isolated Firebase staging project with its own web configuration, Hosting site and secrets. The default web configuration and site in this repository point to production. Revoke the exposed credential. If opting into the separate server integrations, provision GEMINI_API_KEY and EMAILJS_CONFIG in Secret Manager. EmailJS requires serviceId, templateId, publicKey, privateKey and adminEmail. Test the authenticated tutor, signup delivery and denied access to config/api_keys on staging before production. Keep all private keys outside Git.
