# Anesthesia Crash Course PWA (`szabmu_mcq_bank`) — Comprehensive AI Agent Handover Document

> **Audience:** Incoming autonomous AI agents, full-stack Flutter/Firebase engineers, and content-QA agents maintaining the **Anesthesia Crash Course** PWA and MCQ bank.  
> **Primary Local Path:** `D:\Web Apps\web test android app\szabmu_mcq_bank`  
> **Production PWA URL:** [https://anesthesiacrashcourse.web.app](https://anesthesiacrashcourse.web.app)  
> **Firebase Project ID:** `anesthesia-crash-course`  
> **Flutter / Dart (from existing build/handoff):** Flutter 3.41.9 • Dart `^3.11.5` (`pubspec.yaml`)  
> **Verified Against Actual Code:** 2026-12-18 (supersedes [APP_HANDOFF.md](./APP_HANDOFF.md), which contains several outdated claims noted in Section 11).

---

## 1. Executive Summary

**Anesthesia Crash Course** (Dart package name: `szabmu_mcq_bank`) is a Flutter-based Progressive Web App (PWA) — also scaffolded for Android, iOS, macOS, Windows, and Linux — built for postgraduate anesthesia doctors preparing for **FCPS Anesthesiology** (and related FRCA/board) exams.

### Key Architectural Pillars
- **Offline-First PWA Architecture:** Candidates can download the entire MCQ bank once from the Firebase Hosting CDN (`https://anesthesiacrashcourse.web.app/database_bundle.json`) into local Hive storage (`quiz_cache`). After download, browsing, Study Mode, Global Search, Mock Exams, and all 18 "Must Do MCQs" topic exams operate offline with zero Firestore question reads.
- **Firebase BaaS:** Firebase Authentication (Email/Password + Anonymous Guest), Cloud Firestore (library metadata, MCQ volumes, user state, spaced repetition, notebook bookmarks, error reports, announcements, config/feature flags), Firebase Hosting (static web build + CDN bundle), Firebase Storage (rules present for `/public/database_bundle.json`, though the client currently downloads from Hosting CDN instead), Firebase App Check (native mobile only — **disabled on Web**), and Firebase Cloud Functions (`functions/index.js`, `explainQuestion` Gemini proxy).
- **AI Tutor:** Dual-layer Gemini 2.5 Flash explanation generator — tries the `explainQuestion` Cloud Function proxy first, falling back to direct Gemini REST API using `config/api_keys.gemini`.
- **Email Notifications:** EmailJS REST API (`https://api.emailjs.com/api/v1.0/email/send`) called from `lib/login_screen.dart` using keys stored in `config/api_keys`.
- **Current Operating Phase:** Open Beta. All users currently receive full access (see Section 11 for hardcoded beta overrides in `login_screen.dart` and `dashboard_screen.dart`).
- **Source MCQ Preservation:** Both the core raw HTML/TXT/DOCX source files (`D:\Web Apps\web test-project`) and the 9 intermediate per-book JSON folders (`D:\Web Apps\web test android app\<book>\`) are bundled directly inside this repository under [`source_mcqs/`](./source_mcqs/) (`web_test_project/` and `book_jsons/`) so wrongly marked answers, missing options, and parsing bugs can be audited and corrected standalone.

---

## 2. Ecosystem & External Sibling Directories

This repo contains the PWA (`szabmu_mcq_bank`) plus the bundled HTML/TXT/DOCX source files. On the original developer workstation, several sibling directories live in `D:\Web Apps\web test android app\` **outside** this repository:

| Local Path (Outside Repo) | Size / Contents | Role |
| :--- | :--- | :--- |
| `..\serviceAccountKey.json` | Private key JSON | Firebase Admin SDK credentials (**NEVER commit**). Required by root Node scripts and `scripts/audit_database.js` / `scripts/apply_fixes.js`. |
| `..\package.json` & `..\node_modules\` | `firebase-admin ^13.10.0`, `pdf-parse ^2.4.5` | Node dependencies used by root scripts and `scripts/*.js` (this repo has **no** root `package.json`). |
| `..\pdf books\` | 14 PDFs (~105.0 MB) | Original textbook PDFs (e.g., Brian Hall 6th ed., Cyprian Mendonca Vol 1 & 2, Steve Benington, McGraw-Hill, Lippincott 1001, Rakesh, James, Comprehensive Board Review, etc.). Not committed due to size/copyright. |
| `..\benington\`, `..\brain hall\`, `..\bughdad\`, `..\Comprehensive\`, `..\cyprian\`, `..\hozefa\`, `..\james\`, `..\rakesh\`, `..\ramsey\` | 9 folders (87 files, 6.61 MB) | Original location of intermediate per-book JSON exports — **copied into this repo at `source_mcqs/book_jsons/`**. `scripts/audit_database.js`, `scripts/generate_fix_manifest.js`, and `scripts/apply_fixes.js` now prefer `source_mcqs/book_jsons/` first and fall back to these sibling folders. |
| `..\anesthesia_admin_web\` | React/Vite/TS web app (39 files) | Separate standalone web admin dashboard. |
| `..\szabmu_mcq_bank_admin\` | Flutter app | Separate admin app variant. |
| `..\szabmu_mcq_bank_supabase\` | Flutter app | Experimental/alternative Supabase port (matches `supabase_schema.sql`). |
| `D:\Web Apps\web test-project\` | 162 source files (~10.48 MB) | Original location of the core HTML/TXT/DOCX files — **copied into this repo at `source_mcqs/web_test_project/`**. |

> **Important Drive Note:** 55 legacy root-level scripts still hardcode `F:\Web Apps\...` or `D:\Web Apps\...` paths. On the machine verified on 2026-12-18, **drive `F:` is not mounted** (active project is on `D:`). Always check and update hardcoded paths before executing legacy scripts.

---

## 3. Repository Topology & File Index

```text
szabmu_mcq_bank/
├── AI_AGENT_HANDOVER.md          # THIS document (authoritative handover)
├── APP_HANDOFF.md                # Legacy November 2026 handoff (partially outdated)
├── README.md                     # Entry pointer to AI_AGENT_HANDOVER.md
├── pubspec.yaml                  # Flutter dependencies (SDK ^3.11.5) & asset config
├── pubspec.lock                  # Locked Dart dependencies
├── analysis_options.yaml         # Flutter lint rules
├── firebase.json                 # Hosting (anesthesiacrashcourse -> build/web), Functions, Firestore/Storage rules
├── firestore.rules               # Production Cloud Firestore security rules
├── storage.rules                 # Cloud Storage security rules
├── supabase_schema.sql           # Legacy/experimental Supabase PostgreSQL schema (not used by active PWA)
│
├── lib/                          # Flutter PWA & cross-platform source code (24 Dart files)
│   ├── main.dart                 # App entry, ThemeMode ValueNotifier, Hive/AppCheck/Firestore init, RootGuard, AuthGuard
│   ├── firebase_options.dart     # FlutterFire public client config (web, android, ios, macos, windows)
│   ├── cache_service.dart        # Hive box 'quiz_cache', db_version lazy eviction, CDN bundle downloader
│   ├── library_config.dart       # Global bookData list hydrated from Hive or Firestore 'library_books'
│   ├── onboarding_screen.dart    # 6-slide intro carousel (SharedPreferences 'has_seen_intro')
│   ├── login_screen.dart         # Email/Password auth, signup, password reset, Guest auth, EmailJS notifications
│   ├── waiting_room_screen.dart  # Shown when users/{uid}.status == 'pending' (non-anonymous)
│   ├── dashboard_screen.dart     # Home hub, BottomNav (4 tabs), book grid, paused quizzes, announcements, feature flags, GlobalSearchDelegate
│   ├── must_do_topics_screen.dart# 18 curated high-yield FCPS topic cards with keyword arrays
│   ├── quiz_screen.dart          # Core quiz engine (Study, Mock 2-pass, Global Mock, Daily Grind, Review Bank, Must-Do)
│   ├── quiz/
│   │   ├── ai_tutor_service.dart # Gemini 2.5 Flash proxy call + direct REST fallback
│   │   ├── exam_results_screen.dart # Score summary, 75% pass color threshold, incorrect filter
│   │   ├── quiz_dialogs.dart     # Error report modal -> reported_errors; early mock submit confirm
│   │   ├── quiz_helpers.dart     # Defensive multi-schema option extraction, answer resolution, matching
│   │   └── quiz_widgets.dart     # QuizTimerBadge (ValueNotifier), QuizOptionCard, QuizExplanationCard, QuizImagePreview
│   ├── notebook_screen.dart      # Saved/flagged questions from users/{uid}/flagged_questions
│   ├── analytics_screen.dart     # Exam history totals, category breakdown, bell curve (static), history reset
│   ├── planner_screen.dart       # Exam date picker, auto-generated calendar schedule, completed_chapters sync
│   ├── settings_screen.dart      # Profile card, Download Database, ThemeMode selector, Reset Progress, Admin gate, About, Logout
│   ├── about_us_screen.dart      # App info and external links (url_launcher)
│   ├── admin_screen.dart         # 6-tab Admin Console (Dashboard, Users, Library, Reports, Diagnostics, Corrections)
│   ├── diagnostics_tab.dart      # In-app Firestore integrity scanner + auto-fix staging
│   ├── web_downloader.dart       # dart:html Blob downloader (exports database_bundle.json in browser)
│   └── stub_downloader.dart      # Non-web stub throwing UnsupportedError
│
├── web/                          # PWA shell & assets
│   ├── index.html                # Meta cache-busting headers, Inter font preload, splash spinner, flutter_bootstrap.js
│   ├── manifest.json             # PWA manifest (display: standalone, icons, theme_color)
│   ├── favicon.png
│   ├── icons/                    # Icon-192, Icon-512, maskable-192, maskable-512
│   └── splash/img/               # light/dark 1x-4x splash assets
│
├── assets/                       # Bundled app assets (icon.png, background.jpg, bg_login.jpg)
├── test/
│   ├── quiz_helpers_test.dart    # Unit tests for QuizHelpers (options, answer resolution, matching)
│   └── widget_test.dart          # Unmodified Flutter counter template test (CURRENTLY BROKEN against MyApp)
│
├── functions/                    # Firebase Cloud Functions (Node 18)
│   ├── index.js                  # Callable `explainQuestion` proxy to Gemini 2.5 Flash
│   ├── package.json
│   └── package-lock.json
│
├── scripts/                      # Active MCQ Database Audit & Fix Pipeline (Nov 2026)
│   ├── audit_database.js         # Read-only scanner across Firestore + disk JSONs -> audit_report.json, audit_summary.md
│   ├── audit_semantic.py         # Semantic/coverage audit -> semantic_audit_report.json
│   ├── generate_fix_manifest.js  # Builds scripts/fixes_manifest.json + scripts/fixes_summary.md
│   ├── apply_fixes.js            # Applies fixes_manifest.json (--dry-run default, --apply writes w/ backup)
│   ├── audit_summary.md          # Latest audit summary (2026-11-26)
│   ├── audit_report.json         # Full machine-readable audit output (758 KB)
│   ├── semantic_audit_report.json# Source text coverage & swallowed option check
│   ├── fixes_summary.md          # Latest fix manifest summary (597 actions)
│   ├── fixes_manifest.json       # Staged fix operations (737 KB)
│   └── apply_log_*.json          # Dry-run logs from 2026-11-26 (BOTH dryRun: true, totalOps: 0)
│
├── source_mcqs/
│   ├── web_test_project/         # Full copy of D:\Web Apps\web test-project (162 files, ~10.48 MB)
│   │   ├── benington/            # Steve Benington HTMLs + link index (7 files)
│   │   ├── brian/                # Brian Hall chapter HTMLs + link index (26 files)
│   │   ├── bughdad/              # Bughdad ch 1–10 HTMLs + link index (11 files)
│   │   ├── comprehensive/        # Comprehensive Board Review HTMLs (26 files)
│   │   ├── cyprian/              # Cyprian Mendonca Vol 1 & 2 HTMLs (13 files)
│   │   ├── hozefa/               # Hozefa Papers A–K HTMLs (11 files)
│   │   ├── james/                # James Papers A–D (1 & 2) HTMLs (9 files)
│   │   ├── rakesh/               # Rakesh a–d, test 1–3 HTMLs (7 files)
│   │   ├── ramsey/               # Ramsey topic HTMLs + mock test (14 files)
│   │   ├── repository/           # prompts.docx, responces.docx, quiz_website.txt, start quiz*.html, comprehensive/*.txt (32 files, desktop.ini excluded)
│   │   └── *.html / *.txt / *.bat# Root legacy quiz runner HTMLs & folder scripts (6 files)
│   └── book_jsons/               # Full copy of 9 sibling per-book JSON folders (87 files, 6.61 MB)
│       └── benington/, brain hall/, bughdad/, Comprehensive/, cyprian/, hozefa/, james/, rakesh/, ramsey/
│
├── android/ ios/ linux/ macos/ windows/  # Standard Flutter platform scaffolds
│
├── generate_database_bundle.js   # Admin SDK script: exports Firestore MCQs -> build/web/database_bundle.json, deploys Hosting, bumps versions
├── bump_cache.js                 # Increments config/db_version.{version, bundle_version}
├── upload_html_quizzes.js        # Parses `const quizData = [...]` from HTML source files into Firestore (hardcoded F:\ paths)
├── apply_corrections.js, fix_*.js, patch_*.js, inspect_*.js, check_*.js, upload_*.js, *.py  # One-off data extraction, migration & repair scripts
├── extracted_questions.json, lippincott_parsed.json, mcgraw_parsed.json, ch12_parsed.json, ch18_21_parsed.json, missing_chapters_ready.json, bad_benington.json, james_a2.json, mcq_upload_template.json  # Parsed MCQ JSON artifacts
└── *_full.txt, *_sample*.txt, ch12_raw.txt, check_out.txt, test_book.txt, models.txt, output.txt  # Raw text extraction / inspection logs
```

### Files Intentionally Excluded from Git (`.gitignore`)
- `build/`, `.dart_tool/`, `.flutter-plugins-dependencies`, `.firebase/`, `.idea/`, `*.iml`
- `android/.gradle/`, `android/.kotlin/` (contains 28.4 MB `executionHistory.bin`)
- `**/ephemeral/` (Flutter plugin symlinks on Linux/macOS/Windows)
- `node_modules/`, `functions/node_modules/`
- `serviceAccountKey.json`, `**/serviceAccountKey*.json`, `*.jks`, `*.keystore`, `key.properties`, `.env`, `.env.*`
- `scripts/backup_*.json`
- `desktop.ini`, `Thumbs.db`
- **Secret-bearing scratch scripts (excluded to prevent API key leakage):** `list_models.js`, `test_gemini.js`, `test_gemini.ps1`, `test_gemini_fake.js`, `test_gemini_flash.js`, `test_gemini_pro.js`, `test_get_model.js`, `test_vertex.js` (7 of these contain a hardcoded `AQ.` Gemini/Vertex API key on disk — rotate that key immediately; see Section 11).

---

## 4. Application & PWA Architecture

### 4.1 Startup Sequence (`lib/main.dart`)
1. `WidgetsFlutterBinding.ensureInitialized()`
2. `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`
3. `CacheService.init()` — opens Hive box `quiz_cache` and triggers non-blocking `syncWithFirebase()`.
4. `if (!kIsWeb)` → activates `FirebaseAppCheck` (`AndroidProvider.playIntegrity`, `AppleProvider.deviceCheck`). **Skipped on Web.**
5. Configures Firestore persistence: `persistenceEnabled: true`, `cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED`.
6. `loadLibraryConfig()` — reads `cached_books` from Hive if present; otherwise queries Firestore `library_books` (`Source.serverAndCache`) and saves to Hive.
7. Reads `SharedPreferences('theme_mode')` into global `ValueNotifier<ThemeMode> themeNotifier` (defaults to `ThemeMode.system`).
8. Renders `RootGuard` → checks `SharedPreferences('has_seen_intro')`:
   - `false` → `OnboardingScreen` (6 slides).
   - `true` → `AuthGuard`.

### 4.2 Auth Routing (`AuthGuard` in `lib/main.dart`)
- Listens in real time to `FirebaseAuth.instance.authStateChanges()`.
- Unauthenticated → `LoginScreen`.
- Authenticated → opens a **real-time `StreamBuilder`** on `users/{uid}`:
  - Anonymous guest (`user.isAnonymous`) → `DashboardScreen`.
  - `userData['status'] == 'pending'` → `WaitingRoomScreen`.
  - Otherwise (or missing user doc) → `DashboardScreen`.

### 4.3 Dual-Theme System
- **Light Mode:** Primary `#007AFF`, scaffold `#F8F9FA`, card `#FFFFFF`, text `#0A192F`, font `Inter`.
- **Dark Mode:** Primary `#64FFDA`, scaffold `#0A192F`, card `#112240`, text `#E6F1FF`, font `Inter`.
- Switchable via both the `DashboardScreen` header toggle and `SettingsScreen` (`SegmentedButton<ThemeMode>`: Light / Dark / System), persisted in `SharedPreferences` under `'theme_mode'`.

### 4.4 Dashboard & Deferred Loading (`lib/dashboard_screen.dart`)
- Uses Dart **deferred imports** (`analytics`, `planner`, `quiz`, `notebook`) to keep initial PWA JS bundle lean.
- **Bottom Navigation Bar (4 items):**
  - `0`: Home (Announcements stream from `global_announcements`, Paused Quizzes from `progress_*` keys in `SharedPreferences`, Quick Actions gated by feature flags, Must Do MCQs, Library book grid).
  - `1`: Global Search (`GlobalSearchDelegate`) over cached Hive questions.
  - `2`: Study Planner (`planner.PlannerScreen()`).
  - `3`: Settings (`SettingsScreen()`).
- **Remote Feature Flags (`config/settings`):**
  - `daily_grind_enabled` (default `true`)
  - `mock_exam_enabled` (default `true`)
  - `search_enabled` (default `true`)
  - `notebook_enabled` (default `true`)
- **Guest Conversion Banner:** Displayed when `user.isAnonymous == true`.
- **Offline Update Banner:** Driven by `CacheService.checkForBundleUpdate()` comparing Firestore `config/db_version.bundle_version` vs local Hive `'bundle_version'`.
- **Activity Tracking:** `_updateLastSeen()` updates `users/{uid}.lastSeen` with `FieldValue.serverTimestamp()` for non-anonymous users.

### 4.5 Quiz Subsystem (`lib/quiz_screen.dart` & `lib/quiz/`)
`QuizScreen` constructor flags:
`bookTitle`, `chapterTitle`, `isMockExam`, `isGlobalMock`, `isReviewMode`, `isDailyGrind`, `preloadedQuestions`, `topicKeywords`.

| Mode | Trigger | Data Source | Behavior |
| :--- | :--- | :--- | :--- |
| **Chapter / Book Study** | `bookTitle` (+ optional `chapterTitle`) | Hive `questions_{bookTitle}` fallback to Firestore `mcq_volumes/{bookTitle}/questions` | Immediate feedback, HTML explanation (`flutter_html`), Ask AI Tutor, saves `progress_{bookTitle}_{chapterTitle}` |
| **Mock Exam** | `isMockExam: true` (often with `isGlobalMock: true`) | All cached books (if empty, fetches 2 random uncached books) | Shuffled, capped at **100 questions**, **6,000 s (100 min)** timer via isolated `QuizTimerBadge` (`ValueNotifier<int>`), 1x skip & 2-pass review (`_isSecondPass`), 75% pass color threshold in `ExamResultsScreen` |
| **Daily Grind** | `isDailyGrind: true` | `users/{uid}/spaced_repetition` where `nextReviewDate <= now` (topped up to 30 from cached pool, or 1 random uncached book) | Updates spaced-repetition schedule |
| **Review Bank (Notebook)** | `isReviewMode: true` | `users/{uid}/flagged_questions` | Reviews bookmarked questions; skips writing to `exam_history` / spaced repetition |
| **Must Do Topics** | `topicKeywords` (18 topics from `MustDoTopicsScreen`) | **Requires local Hive cache** across `bookData` (throws prompt to download database if empty) | Case-insensitive substring search over `question` and `explanation` |

#### Actual Spaced Repetition Logic (`lib/quiz_screen.dart:440–477`)
> Note: `APP_HANDOFF.md` inaccurately described this as `streak * 2 days` / `12 hours`. Actual implementation:
- **In Daily Grind (`isDailyGrind == true`):**
  - Correct → advances `interval`: `1 → 3 → 7 → 14 → 30` days; sets `nextReviewDate = now + interval days`.
  - Incorrect → resets `interval = 1`, `nextReviewDate = now + 1 day`.
- **Outside Daily Grind (non-mock, non-review):**
  - Incorrect → if not already in `users/{uid}/spaced_repetition` (matched by `question` text), inserts doc with `interval = 1`, `nextReviewDate = now + 1 day`.

#### Defensive Schema Normalizer (`lib/quiz/quiz_helpers.dart`)
- `extractOptions(q)`: handles `List<String>`, `List<Map>` (`letter`/`text`), `Map<String, dynamic>` (sorted keys), delimited `String` (`A)`/`B.` or `\n`), and legacy fields (`optiona`..`e`, `opta`..`e`, `choicea`..`e`, `a`..`e`, `1`..`5`, `choices`).
- `getFullCorrectAnswer(q, options)`: checks `isCorrect == true` on option maps, then `correctAnswer`/`answer` via direct string match, 0-based numeric index, letter prefix (`a–e`), ASCII letter-to-index, or regex prefix. Returns `'Unknown'` if unresolved.
- `isAnswerCorrect(userOption, realCorrectOption)`: lowercase, collapsed whitespace, trimmed exact match.

#### 18 Curated "Must Do" Topics (`lib/must_do_topics_screen.dart`)
1. Malignant Hyperthermia • 2. Difficult Airway • 3. Obstetric Emergencies • 4. Regional Complications • 5. Neuroanesthesia & ICP • 6. Factor VIII Deficiency • 7. One Lung Ventilation • 8. King's College Criteria • 9. Lung Resection • 10. Cardiac Risk (RCRI) • 11. Blood Transfusion & Coag • 12. Pulmonary Function Tests • 13. Acid-Base & ABG • 14. Airway Fire • 15. Neonatal Resuscitation • 16. Pain Management • 17. Regional Blocks • 18. TURP Syndrome.

### 4.6 Admin Console (`lib/admin_screen.dart` — 6 Tabs)
Gated in `SettingsScreen` by checking document existence at `admin_users/{uid}`:
1. **Dashboard:** Aggregate `.count().get()` cards (`users`, pending `reported_errors`, `mcq_volumes`) + `global_announcements` CRUD.
2. **Users:** Toggle `config/settings.auto_approve`, approve/revoke users, manage per-volume access.
3. **Library:** Upload JSON MCQ arrays (`FilePicker.pickFiles`, batches of 400 docs) + in-browser **"Generate Web Bundle"** exporter (`downloadStringAsFile` via `web_downloader.dart`).
4. **Reports:** Lists `reported_errors` with "Stage Correction".
5. **Diagnostics (`diagnostics_tab.dart`):** Scans Firestore volumes for missing options, legacy map/field schemas, missing answers, and swallowed next questions; stages auto-fixes.
6. **Corrections:** Commits staged updates + marks linked reports `'resolved'` in Firestore batches (400 ops).

---

## 5. Backend, Firestore Schema & External Integrations

### 5.1 Cloud Firestore Collections (Verified from `lib/` & `firestore.rules`)

```text
library_books/{bookId}               # read: public | write: admin
  ├── colorHex: String
  ├── folder: String                 # Maps to mcq_volumes/{volumeId}
  ├── chapters: List<String>
  └── isHidden: Boolean

mcq_volumes/{volumeId}/questions/{questionId}   # read: auth | write: admin
  ├── question: String
  ├── options: List<String|Map> | Map | String  # heterogeneous legacy schemas
  ├── correctAnswer: String          # some legacy docs use `answer` / `correct_answer` / `isCorrect`
  ├── explanation: String            # HTML/text
  ├── chapterSource: String
  └── masterQuestionNumber: Number?  # optional

users/{uid}                          # read/write: owner or admin
  ├── email, name, phone, status ("approved"|"pending"), hasManualPremium, isGuest
  ├── currentSession: String         # generated on login (currently NOT enforced on client)
  ├── exam_date: ISO8601 String, schedule: Map<date, List<chapterId>>, completed_chapters: List<String>
  ├── createdAt, lastSeen: Timestamp
  ├── exam_history/{examId}          # timestamp, examType, score, total, percentage, isMock
  ├── flagged_questions/{docId}      # full question payload
  └── spaced_repetition/{docId}      # full question payload + interval (days) + nextReviewDate (Timestamp)

reported_errors/{reportId}           # create: auth (note < 2000 chars) | read/update/delete: admin
  └── userEmail, uid, timestamp, book, chapter, question, reportNote, bookId, questionId, chapterSource, options, correctAnswer, explanation, status ("pending"|"resolved")

global_announcements/{id}            # read: auth | write: admin
  └── message, timestamp, isActive

config/db_version                    # read: public | write: admin
  └── version: Number, bundle_version: Number
config/settings                      # read: public | write: admin
  └── auto_approve, daily_grind_enabled, mock_exam_enabled, search_enabled, notebook_enabled
config/api_keys                      # read: ANY AUTH (incl. anonymous — SECURITY ISSUE) | write: admin
  └── gemini, emailjs_service_id, emailjs_template_id, emailjs_public_key

admin_users/{uid}                    # read: self only | write: false (Admin SDK only)
```

### 5.2 Offline Caching & CDN Bundle (`lib/cache_service.dart` & `generate_database_bundle.js`)
- Hive box: `quiz_cache`. Keys: `cached_books`, `questions_{volumeId}`, `db_version`, `bundle_version`.
- When `config/db_version.version > local db_version`, `syncWithFirebase()` refreshes `cached_books` and deletes `questions_*` keys (lazy reload — prevents quota spikes).
- `downloadDatabaseBundle()` performs a single unauthenticated HTTP GET to `https://anesthesiacrashcourse.web.app/database_bundle.json`, saves every volume into Hive, and updates local `bundle_version`.
- Note: `firebase.json` sets `Cache-Control: no-cache, no-store, must-revalidate` on `**/*.@(html|js)` (not `.json`) and SPA rewrite `** -> /index.html`.
- `build/web/database_bundle.json` exists locally (~10.68 MB, gitignored because it is inside `/build/`).

### 5.3 AI Tutor (`functions/index.js` & `lib/quiz/ai_tutor_service.dart`)
- Cloud Function: `explainQuestion` (`functions.https.onCall`, Node 18, `firebase-functions ^4.9.0`, `firebase-admin ^12.0.0`). Checks `context.auth`, reads `process.env.GEMINI_API_KEY` or Firestore `config/api_keys.gemini`, calls `generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent`.
- Client sends `POST https://us-central1-anesthesia-crash-course.cloudfunctions.net/explainQuestion` with `Authorization: Bearer <idToken>` and `{ data: { question, explanation } }` (10 s timeout). If unavailable or non-200, falls back to direct Gemini REST call with `config/api_keys.gemini`.

### 5.4 EmailJS (`lib/login_screen.dart:28–58`)
- Triggered on user signup. Fetches `emailjs_service_id`, `emailjs_template_id`, and `emailjs_public_key` from `config/api_keys` and posts welcome/admin notification emails via `https://api.emailjs.com/api/v1.0/email/send` (admin recipient hardcoded as `anesthesiacrashcourse@gmail.com`).

---

## 6. Core MCQ Source Documents & Error-Correction Workflow

### 6.1 Bundled Source Directory Mapping (`source_mcqs/web_test_project/`)
All files from `D:\Web Apps\web test-project` (except `desktop.ini`) are preserved inside [`source_mcqs/web_test_project/`](./source_mcqs/web_test_project/) (162 files, ~10.48 MB):

| Source Subfolder in Repo | Files | Target Firestore `mcq_volumes` ID | Notes |
| :--- | :---: | :--- | :--- |
| `source_mcqs/web_test_project/benington/` | 7 | `benington` | `vol 1 - A..C.html`, `vol 2 (green) - A..c.html`, `1. benington web.txt` |
| `source_mcqs/web_test_project/brian/` | 26 | `brain hall` | Ch 1–11 HTML parts (`ch 3 IV pharma - a/b/c.html`, `ch 4 volatile pharma 1/2.html`, `ch 9 neuro .html`, etc.) |
| `source_mcqs/web_test_project/bughdad/` | 11 | `bughdad` | `ch 1.html` – `ch 10.html` |
| `source_mcqs/web_test_project/comprehensive/` | 26 | `Comprehensive` | HTML parts (`1 - 1 webtest.html`, `1 - a/b.html`, ..., `17 - d.html`) |
| `source_mcqs/web_test_project/cyprian/` | 13 | `cyprian` | `vol 1 - 1..6.html`, `vol 2 - 1..6.html`, `cyprian web.html` |
| `source_mcqs/web_test_project/hozefa/` | 11 | `hozefa` | `A.html` – `K.html`, `1.Hozefa online.txt` |
| `source_mcqs/web_test_project/james/` | 9 | `james` | `james a-1..d-2.html`, `1. james web .html` |
| `source_mcqs/web_test_project/rakesh/` | 7 | `rakesh` | `a..d.html`, `test 1..3.html` |
| `source_mcqs/web_test_project/ramsey/` | 14 | `ramsey` | Topic HTMLs + `mock test.html` |
| `source_mcqs/web_test_project/repository/` | 32 | *(Archive / Source)* | `prompts.docx`, `responces.docx`, `quiz_website.txt`, `start quiz*.html`, `rename_files.bat`, and `comprehensive/*.txt/.html` (20/26 exact MD5 overlap with `comprehensive/`) |
| *(root of `web_test_project/`)* | 6 | *(Legacy HTML runners)* | `quiz_website.html`, `quiz_website-1.html`, `start quiz.html`, `start quiz v1.2.html`, `FolderList.txt`, `getfolders.bat` |
| *(External — NOT in repo)* | — | `lippincott`, `mcgraw_hill` | Parsed from PDFs into repo-root `lippincott_parsed.json`, `lippincott_full.txt`, `mcgraw_parsed.json`, `mcgraw_full.txt`, `ch12_*.json/txt`, `ch18_21_parsed.json` |

Most `.html` files embed quiz arrays directly as `const quizData = [...];` (see `upload_html_quizzes.js:16` for extraction pattern).

> **Note for `lippincott` & `mcgraw_hill`:** Their original PDFs live outside the repo in `D:\Web Apps\web test android app\pdf books\`, while their extracted full text (`lippincott_full.txt`, `mcgraw_full.txt`) and parsed JSONs (`lippincott_parsed.json`, `mcgraw_parsed.json`, `ch12_parsed.json`, `ch18_21_parsed.json`) **are** included at repo root.

### 6.2 Latest Audit Status (2026-11-26 — **Fixes NOT Yet Applied!**)
From [`scripts/audit_summary.md`](./scripts/audit_summary.md), [`scripts/fixes_summary.md`](./scripts/fixes_summary.md), and `scripts/apply_log_2026-11-26T*.json`:
- **Scanned:** 7,726 questions across **13 Firestore volumes** (11 active in `library_books` + 2 orphan/duplicate volumes: `Anesthesia Comprehensive Review` [233 Qs] and `Anesthesia Comprehensive Review MCQs` [1,168 Qs]).
- **Flagged:** **884 questions** (799 directly recoverable from disk JSONs; **86 / 246 pending user reports**).
- **Manifest Generated (`scripts/fixes_manifest.json`):** **597 actions** — `UPDATE: 312`, `ADD_FLAG: 137`, `DELETE: 61`, `NEEDS_PDF_REVIEW: 62`, `WIPE_REINSERT: 5`, `NO_RECOVERY: 20`.
- **CRITICAL STATUS:** Both recorded runs (`apply_log_2026-11-26T15-33-05-154Z.json` and `apply_log_2026-11-26T15-35-28-029Z.json`) have **`"dryRun": true` and `"totalOps": 0`**. The fixes have **not yet been written to Firestore**.

#### High-Priority Unresolved Hotspots
1. **`brain hall` (5 `WIPE_REINSERT` chapters):**
   - `Chapter 3 Pharmacology and Pharmacokinetics of Intravenous Drugs` (161 in Firestore vs 114 on disk; 161 missing answer, 47 dupes)
   - `Chapter 4 Pharmacology and Pharmacokinetics of Volatile Anesthetics 1` (29 vs 57 on disk; 29 missing answer)
   - `Chapter 4 Pharmacology and Pharmacokinetics of Volatile Anesthetics 2` (28 vs 57 on disk; 28 missing answer)
   - `Chapter 9 Neurologic Physiology and Anesthesia` (62 vs 62; missing options & answer)
   - `Chapter 11 Cardiovascular Physiology and Anesthesia` (87 vs 87; 8 missing image refs)
   - Verify against `source_mcqs/web_test_project/brian/` before wiping!
2. **Needs PDF / Source Review (62 items):**
   - `benington` / Practice Paper 2 (`Q213`–`Q240`) — cross-check `source_mcqs/web_test_project/benington/vol 2 (green) - *.html` and Benington PDF.
   - `cyprian` / Volume 1 Paper 6 (`Q151`–`Q180`) — cross-check `source_mcqs/web_test_project/cyprian/vol 1- 6.html` and Cyprian Vol 1 PDF.
   - **4 `EXP_CUE_MISMATCH` docs (explanation cues a different letter than stored answer!):**
     - `james` / Paper D-1 (`Q236`) — cue `"D"` vs stored `"B"`
     - `lippincott` / Ch 7 (`hlhQlvkuZl2VXEzAy5Cn`, Q#331) — cue `"A"` vs stored `"B"`
     - `lippincott` / Ch 9 (`SuzsToyRMlPs901i4PmQ`, Q#404) — cue `"A"` vs stored `"B"`
     - `lippincott` / Ch 11 (`9kmXIIaqYp8rNtS5uHdN`, Q#488) — cue `"A"` vs stored `"D"`
3. **No Recovery Found (20 items):**
   - `cyprian` / Volume 1 Paper 3 (`Q71`–`Q90`) — cross-check `source_mcqs/web_test_project/cyprian/vol 1 - 3.html`.
4. **Heavy `SWALLOWED_OPTION` Volumes:** `mcgraw_hill` (91), `lippincott` (68) — re-parse carefully from `mcgraw_full.txt` / `lippincott_full.txt` or PDFs.
5. **Orphan/Duplicate Volumes:** `Anesthesia Comprehensive Review` and `Anesthesia Comprehensive Review MCQs` are not referenced by `library_books` (use `--archive-orphans` only after confirming no app/user bookmarks depend on them).

### 6.3 Safe MCQ Correction SOP (Standard Operating Procedure)
1. Cross-check the flagged question stem, options, answer key, and explanation against `source_mcqs/web_test_project/<book>/` (or `lippincott_full.txt` / `mcgraw_full.txt` / external PDFs).
2. Run a read-only audit first: `node scripts/audit_database.js` (requires `../serviceAccountKey.json` and parent `../node_modules`).
3. Regenerate manifest if needed: `node scripts/generate_fix_manifest.js`.
4. Preview changes: `node scripts/apply_fixes.js --dry-run`.
5. Execute scoped writes (creates automatic `scripts/backup_<timestamp>.json` before writing):
   ```powershell
   node scripts/apply_fixes.js --apply --volume "<volumeId>"
   # Or skip WIPE_REINSERT until manually verified:
   node scripts/apply_fixes.js --apply --skip-wipe
   ```
6. Re-generate and deploy the offline CDN bundle, **and bump both `version` and `bundle_version`** (see Section 8) so existing PWA users invalidate Hive and pull corrected answers!
7. Re-run `node scripts/audit_database.js` to confirm error count dropped.

---

## 7. Security Findings, Verified Bugs & Technical Debt

Every item below was **verified directly in code on 2026-12-18**:

| Severity | File / Line | Finding | Recommended Fix |
| :---: | :--- | :--- | :--- |
| **CRITICAL** | Local disk (7 gitignored scripts: `list_models.js`, `test_gemini*.js`, `test_gemini.ps1`, `test_get_model.js`, `test_vertex.js`) | Hardcoded `AQ.` Gemini/Vertex API key found on disk (excluded from Git via `.gitignore`). | **Rotate/revoke key immediately** in Google Cloud / AI Studio and delete local scratch scripts once replaced. |
| **HIGH** | `firestore.rules:66–69` | `config/api_keys` allows `read: if isAuthenticated()` — **any anonymous guest** can read the Gemini API key and EmailJS credentials. | Deploy `explainQuestion` Cloud Function, move EmailJS to a Cloud Function, remove client-side direct Gemini fallback, then lock `config/api_keys` to `allow read: if false;`. |
| **HIGH** | `lib/login_screen.dart:99, 106` | `status = 'approved'` and `'hasManualPremium': true` are **hardcoded** on signup regardless of `config/settings.auto_approve` (toggle only changes which EmailJS email is sent). | Set `status = autoApprove ? 'approved' : 'pending'` and `hasManualPremium = autoApprove` when exiting beta. |
| **HIGH** | `lib/login_screen.dart:142` | Legacy hardcoded `admin@test.com` auto-approval block still present (despite `APP_HANDOFF.md` claiming removal). | Remove lines 142–149. |
| **HIGH** | `lib/dashboard_screen.dart:116–120` | `_checkGlobalPremiumAccess()` simply returns `user != null;` — ignores `auto_approve`, `hasManualPremium`, `allowedBooks`, and `admin_users`. | Implement proper entitlement check when exiting beta. |
| **MEDIUM** | `lib/main.dart:25–30` | `FirebaseAppCheck` is skipped on Web (`if (!kIsWeb)`). | Enable ReCAPTCHA v3 / Enterprise `webProvider` for PWA protection. |
| **MEDIUM** | `lib/dashboard_screen.dart:178` | Per-book offline download queries `mcq_volumes/{book['bookTitle']}` instead of `book['folder']` (fails if `bookTitle != folder`). | Change to `book['folder']`. |
| **MEDIUM** | `lib/main.dart:205` | `cloudSessionId` is read from Firestore but unused; single-session enforcement was disabled. | Either restore session mismatch sign-out or remove dead code & `SharedPreferences` ticket write. |
| **MEDIUM** | `scripts/apply_log_*.json` | All 597 fixes in `scripts/fixes_manifest.json` are **unapplied** (`dryRun: true`, `totalOps: 0`). | Review `brain hall` counts & apply carefully with backup (Section 6.3). |
| **MEDIUM** | `firebase.json` / `storage.rules` | `database_bundle.json` is publicly served via Hosting CDN without auth, while `storage.rules` requires auth for `/public/database_bundle.json`. | Align delivery mechanism with business model when exiting beta (note: public bundle exposes full MCQ bank to unauthenticated HTTP requests). |
| **LOW** | `lib/analytics_screen.dart:154, 171–179` | Peer comparison bell curve and percentile brackets (`>=80` Top 10%, `>=65` Top 30%, else Bottom 50%) are **hardcoded static values**. | Compute real aggregates via Cloud Function or clearly label as benchmark curve. |
| **LOW** | `web/index.html:18`, `web/manifest.json:6–8` | Placeholder `"A new Flutter project."` description; `manifest.json` uses `#0175C2` instead of `#007AFF`. | Update PWA metadata, theme colors, and description. |
| **LOW** | `android/app/build.gradle.kts` | Still uses `applicationId = "com.example.szabmu_mcq_bank"` and debug signing config for release builds. | Set production package ID & release keystore before Play Store release. |
| **LOW** | `test/widget_test.dart` | Default Flutter counter test (`expect(find.text('0'), findsOneWidget)`) — fails against `MyApp`. | Replace with smoke test covering `QuizHelpers` / `MustDoTopicsScreen` / theme toggle. |
| **LOW** | Root scripts (55 files) | Hardcoded `F:\` / `D:\` paths; no root `package.json` (depends on parent `../node_modules`). | Consolidate needed scripts under `scripts/` with `path.resolve(__dirname, ...)` and env vars. |
| **LOW** | `lib/web_downloader.dart` | Uses deprecated `dart:html` (consider migrating to `package:web` for Wasm readiness). | Migrate when upgrading Flutter/Web Wasm builds. |
| **LOW** | UI files across `lib/` | Multiple `Color.withOpacity(...)` calls (deprecated in newer Flutter in favor of `.withValues(alpha: ...)`). | Run `dart fix` / migrate incrementally. |

---

## 8. AI & Developer Runbook (Exact CLI Commands)

Run from repository root (`D:\Web Apps\web test android app\szabmu_mcq_bank`):

```powershell
# 1. Install Dart dependencies & run static analysis / tests
flutter pub get
flutter analyze lib
flutter test test/quiz_helpers_test.dart

# 2. Build production PWA
flutter build web --release

# 3. Deploy Hosting, Rules, or Cloud Functions
firebase deploy --only hosting --project anesthesia-crash-course
firebase deploy --only firestore:rules,storage:rules --project anesthesia-crash-course
firebase deploy --only functions --project anesthesia-crash-course

# 4. Generate & publish offline CDN database bundle + bump cache versions
# Requires ..\serviceAccountKey.json and ..\node_modules (firebase-admin)
node generate_database_bundle.js

# 5. Bump version/bundle_version only (forces Hive eviction / update banner)
node bump_cache.js

# 6. Audit & fix MCQ database (read-only audit -> manifest -> dry-run -> apply)
node scripts/audit_database.js
python scripts/audit_semantic.py
node scripts/generate_fix_manifest.js
node scripts/apply_fixes.js --dry-run
node scripts/apply_fixes.js --apply --skip-wipe
```

### Granting Super-Admin Access
1. Look up the user's UID in Firebase Authentication.
2. Create Firestore document `admin_users/{uid}` via Console or Node Admin SDK (`firestore.rules` blocks all client writes to `admin_users`).

### Discrepancies vs. Legacy `APP_HANDOFF.md`
For transparency when reading historical notes in `APP_HANDOFF.md`:
- `APP_HANDOFF.md` claimed spaced repetition uses `streak * 2 days` and `12 hours` — actual code uses `1 → 3 → 7 → 14 → 30` days (correct in Daily Grind) and `1 day` (incorrect).
- `APP_HANDOFF.md` claimed hardcoded `admin@test.com` was removed — it remains in `lib/login_screen.dart:142`.
- `APP_HANDOFF.md` claimed App Check was activated across platforms — it is skipped on Web (`!kIsWeb`).
- `APP_HANDOFF.md` omitted EmailJS, remote feature flags (`config/settings`), `analytics_screen.dart` hardcoded curve, `login_screen.dart` hardcoded beta approval, and the 2026-11-26 audit/dry-run status.

---

## 9. Recommended Next Steps (Priority Order)

1. **P0 — Rotate Exposed API Key:** Revoke the `AQ.` Gemini/Vertex key sitting in the 7 gitignored local test scripts.
2. **P0 — Secure AI Tutor & EmailJS:** Deploy `functions/index.js` (`explainQuestion`), move EmailJS server-side, remove direct client Gemini fallback, and restrict `config/api_keys` to `allow read: if false;` in `firestore.rules`.
3. **P0 — Apply Verified MCQ Fixes:** Review the 5 `brain hall` `WIPE_REINSERT` chapters, `benington` PP2 Q213–Q240, `cyprian` Vol 1 Papers 3 & 6, and the 4 `EXP_CUE_MISMATCH` docs using `source_mcqs/web_test_project/`; execute `scripts/apply_fixes.js --apply` (with auto-backup), then run `generate_database_bundle.js`.
4. **P1 — Fix Beta/Auth/Offline Bugs:** Wire `login_screen.dart` to actually honor `auto_approve`, delete the `admin@test.com` block, fix `_checkGlobalPremiumAccess()`, and change `book['bookTitle']` → `book['folder']` in `dashboard_screen.dart:178`.
5. **P1 — Clean Up Repository Scripts:** Add a root `package.json` for audit/fix tooling, replace hardcoded `F:\` / `D:\` paths with relative paths, and archive/remove redundant root one-off scripts after confirming nothing depends on them.
6. **P2 — PWA Polish, Testing & Mobile Release:** Update `web/manifest.json` and `web/index.html` metadata/colors, enable Web App Check, replace `test/widget_test.dart`, migrate `dart:html` to `package:web`, and configure Android release `applicationId` + signing.
