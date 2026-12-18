# Anesthesia Crash Course (`szabmu_mcq_bank`) — Master AI & Developer Handoff

> [!WARNING]
> **Superseded:** This historical document contains several outdated claims (spaced repetition formula, `admin@test.com` removal, Web App Check, missing EmailJS/feature-flag docs, and missing 2026-11-26 audit status). **Read [AI_AGENT_HANDOVER.md](./AI_AGENT_HANDOVER.md) first** as the authoritative handover guide.


> **Target Audience:** Incoming Autonomous AI Agents, Lead Architects, and Flutter/Firebase Engineers.  
> **Repository Root:** `D:\Web Apps\web test android app\szabmu_mcq_bank`  
> **Service Account Location:** `D:\Web Apps\web test android app\serviceAccountKey.json`  
> **Flutter SDK:** `C:\flutter\bin\flutter.bat` (Flutter 3.41.9 • Dart 3.11.5)  
> **Production Live URL:** [https://anesthesiacrashcourse.web.app](https://anesthesiacrashcourse.web.app)  
> **Firebase Project ID:** `anesthesia-crash-course`  
> **Last Updated:** November 2026 (Beta Launch Edition)

---

## 1. Executive System Overview

The **Anesthesia Crash Course** app (internal project name: `szabmu_mcq_bank`) is an enterprise-grade medical examination preparation platform for postgraduate anesthesia doctors preparing for their **FCPS (Fellow of the College of Physicians and Surgeons Pakistan)** examinations and related licensing boards.

### Core Architecture & Business Model
- **Freemium Business Model:** Structured as a freemium platform offering free basic access with paid Premium subscriptions.
- **Active Beta Testing Phase:** The platform is currently operating in an open Beta. A global **Auto-Approve** switch in the Admin Console allows unrestricted, instant premium access for all registering users during the beta evaluation period.
- **100% Fully Offline Architecture:** To support candidates studying in hospital basements, operating suites, or on transit without cell service, the application supports downloading the entire question database (~thousands of questions) directly to local client memory. Once downloaded, all core features—including browsing, quiz taking, global keyword search, and the 18 "Must-Do" clinical topic exams—run **100% offline** with zero network latency and zero Firebase read quotas.
- **Instant Cloud Progress Synchronization:** When an active network connection is restored, quiz results, peer analytics, flagged questions (Notebook), and spaced repetition intervals sync seamlessly to Cloud Firestore.

### Core Stack
- **Client Application:** Flutter (Cross-platform Web, Android, iOS), Material 3 with an adaptive dual-theme engine.
- **Backend-as-a-Service:** Google Firebase (Cloud Firestore, Firebase Authentication, Firebase Hosting, Firebase App Check).
- **Client Caching Layer:** Hive (`hive_flutter: ^1.1.0`), Local Key-Value Box (`quiz_cache`) with JSON stringification.
- **Zero-Quota CDN Content Delivery:** Static compressed JSON database bundle hosted directly on Firebase Hosting CDN (`https://anesthesiacrashcourse.web.app/database_bundle.json`).
- **AI Tutoring Engine:** Google Gemini (`gemini-2.5-flash`) via an authenticated Firebase Cloud Function proxy (`explainQuestion`) with graceful client-side REST API fallback.
- **Data Visualizations:** `fl_chart: ^0.68.0` (Bell curve peer distributions, radar skill charts).

---

## 2. Codebase Topology & File Index

The following directory index defines the operational responsibility of each file in `lib/`:

```
lib/
├── main.dart                  # Entry point, theme definitions (Light/Dark), AuthGuard & RootGuard routing
├── dashboard_screen.dart      # Navigation hub (BottomNavigationBar), library book grid, header theme toggle, guest banner
├── quiz_screen.dart           # Core quiz orchestrator: Study Mode, Mock Exam (2-pass), Daily Grind, Must-Do integration
├── quiz/                      # Modularized Quiz Subsystem:
│   ├── ai_tutor_service.dart   # Gemini 2.5 Flash integration with Cloud Function proxy & REST fallback
│   ├── exam_results_screen.dart# Visual scoring, pass/fail threshold (75%), incorrect review filter
│   ├── quiz_dialogs.dart       # Error reporting modal with Firestore integration
│   ├── quiz_helpers.dart       # Defensive option parsing, answer normalization, regex & HTML stripping
│   └── quiz_widgets.dart       # Isolated timer badge (ValueNotifier), progress bar, animated option cards
├── cache_service.dart         # Hive client cache, DB version synchronization, CDN bundle downloader
├── library_config.dart        # Dynamic book metadata loading, color parsing, and memory cache hydration
├── login_screen.dart          # Auth flows (Email/Password, Signup, Anonymous Guest), input validation, session tickets
├── admin_screen.dart          # Tabbed admin console (Stats, Users & Beta Toggle, Library & Web Bundle Gen, Reports, Corrections)
├── diagnostics_tab.dart       # Algorithmic integrity scanner for broken options, missing keys, or empty answers
├── analytics_screen.dart      # Peer performance curve (LineChart), category breakdown (RadarChart), history reset
├── notebook_screen.dart       # User flagged/saved questions ("Review Bank"), offline-friendly study list
├── planner_screen.dart        # Exam date countdown, calendar study scheduler, Sunday mock allocations
├── must_do_topics_screen.dart # 18 curated high-yield clinical emergency topics with keyword query filtering
├── waiting_room_screen.dart   # Pending user authorization view when auto-approve is disabled
├── settings_screen.dart       # Dark/Light theme toggle, manual offline bundle download, cache wipe
├── about_us_screen.dart       # Mission statement, author credentials, support contact launchers
├── firebase_options.dart      # Firebase platform initialization configuration (Web, Android, iOS)
├── web_downloader.dart        # Conditional web implementation for file downloading (Admin JSON bundle)
└── stub_downloader.dart       # Non-web stub for file download compilation
```

---

## 3. Frontend & UI System Architecture

### 3.1 Dual-Theme Subsystem (`main.dart` & `dashboard_screen.dart`)
The application implements an adaptive Material 3 theme driven by `ValueNotifier<ThemeMode> themeNotifier`:

| Attribute | Light Mode | Dark Mode |
| :--- | :--- | :--- |
| **Primary Accent** | iOS Blue `#007AFF` | Neon Cyan `#64FFDA` |
| **Scaffold Background** | Off-White `#F8F9FA` | Deep Space Navy `#0A192F` |
| **Card / Surface** | Pure White `#FFFFFF` | Muted Navy Card `#112240` |
| **Text (onSurface)** | Midnight `#0A192F` | Soft Crisp White `#E6F1FF` |
| **Muted Text** | Charcoal Grey `#8892B0` | Slate `#8892B0` |
| **Font Family** | Google Fonts `Inter` | Google Fonts `Inter` |

> [!TIP]
> **One-Click Theme Toggle:** In addition to the options in `settings_screen.dart`, an interactive theme switcher button is placed directly in the top header of `dashboard_screen.dart` (next to the analytics icon). Tapping it instantly flips `themeNotifier.value` between `ThemeMode.dark` and `ThemeMode.light` and saves the preference to `SharedPreferences` under the key `'theme_mode'`.

### 3.2 State Routing & Guards (`main.dart`)
1. **`RootGuard`**: Checks `SharedPreferences` for `'has_seen_intro'`. If false, routes to `OnboardingScreen()` (6-slide feature walkthrough).
2. **`AuthGuard`**: Listens to `FirebaseAuth.instance.authStateChanges()` via a reactive `StreamBuilder`:
   - **Unauthenticated:** Routes to `LoginScreen()`.
   - **Anonymous Guest:** Routes directly to `DashboardScreen()` (with guest restriction banners).
   - **Authenticated User:** Fetches user document from Firestore `users/{uid}`. If `userData['status'] == 'pending'`, routes to `WaitingRoomScreen()`; otherwise routes to `DashboardScreen()`.

### 3.3 Dashboard Screen (`dashboard_screen.dart`)
- **Bottom Navigation Interceptions:**
  - Tab 0: Home view (Library grid, Daily Grind, Must-Do MCQs, Announcements).
  - Tab 1: Launches `GlobalSearchDelegate` modal search over all questions in local memory.
  - Tab 2: Asynchronously loads `PlannerScreen()` via deferred import.
  - Tab 3: Switches view to `SettingsScreen()`.
- **Guest Conversion Banner:** When `user.isAnonymous == true`, a persistent high-contrast gradient bar is rendered above the navigation bar prompting the guest to convert to a full account.
- **Paused Quizzes Section:** Reads all keys matching `progress_*_*` in `SharedPreferences` to render resumable chapter cards with percentage progress and single-tap dismissal.
- **CDN Bundle Notification Banner:** If the server reports a newer `bundle_version` in Firestore than the locally cached version, a Material Banner prompts the user to download the update.
- **Beta Mode Access Control:** `_checkGlobalPremiumAccess()` checks whether the user is an admin or if `config/settings/auto_approve` is true, enabling unrestricted book and mock exam access.

---

## 4. The Modularized Quiz Subsystem (`lib/quiz_screen.dart` & `lib/quiz/`)

The quiz engine has been refactored into modular subcomponents for maintainability, speed, and clean separation of concerns.

### 4.1 Execution Modes
1. **Study Mode (`isMockExam: false`):** Instant feedback upon tapping an option. Shows correct/incorrect styling immediately, displays rich HTML explanation, and provides an "Ask AI Tutor" button.
2. **Mock Exam (`isMockExam: true`):** 
   - 100 questions, 100-minute timed countdown (6,000 seconds).
   - **Performance-Isolated Timer (`QuizTimerBadge` in `quiz_widgets.dart`):** Uses a `ValueNotifier<int> _remainingSecondsNotifier` with `ValueListenableBuilder` to update the timer text every second without triggering full-screen widget rebuilds.
   - **Two-Pass Skip Architecture:** Questions can be skipped during the initial run. Reaching the final question prompts the user to review all skipped questions (`_isSecondPass = true`).
   - Results screen (`ExamResultsScreen` in `exam_results_screen.dart`) calculates percentage, pass/fail status against the 75% FCPS standard, and allows the student to immediately review only incorrect questions.
3. **Daily Grind (`isDailyGrind: true`):** Fetches up to 30 spaced repetition questions due today (`users/{uid}/spaced_repetition` where `nextReviewDate <= now`).
4. **Review Bank (`isReviewMode: true`):** Loads saved questions from `users/{uid}/flagged_questions`.
5. **Must-Do High-Yield Topic Quizzes (`topicKeywords != null`):** Dynamically filters all cached questions using keyword matching across both question stems and explanations.

### 4.2 Submodule Breakdown

#### A. Defensive Normalization Engine (`quiz_helpers.dart`)
Because legacy MCQ datasets originate from various OCR, PDF, and JSON sources, `QuizHelpers` implements redundant parsing algorithms:
- **`extractOptions(Map currentQ)`:** Normalizes options whether stored as `List<String>`, `List<Map>` with `text`/`letter`, Maps with keys `a, b, c, d`, raw newline-delimited strings, or legacy fields (`optiona`, `opt1`, `choicea`).
- **`getFullCorrectAnswer(Map currentQ, List options)`:** Accurately extracts the target answer whether stored as `isCorrect: true` on an option map, a numeric index, a single letter ('c'), or formatted text ("Answer: B").
- **`isAnswerCorrect(String selected, String correct)`:** Performs trimmed, lowercase, letter-stripped fuzzy comparison.

#### B. Exam Results & Review (`exam_results_screen.dart`)
- Visual score badge with circular percentage indicator.
- Pass/Fail benchmark display (75% FCPS passing score).
- Interactive filter toggle: "Show Incorrect Only" vs "Show All Questions".
- Direct integration with `exam_history` Firestore logging.

#### C. Error Reporting (`quiz_dialogs.dart`)
- Modal sheet allowing users to report ambiguous questions or outdated guidelines.
- Automatically captures current question payload, volume ID, user UID, and timestamp, posting to `reported_errors`.

#### D. UI Components (`quiz_widgets.dart`)
- `QuizTimerBadge`: Isolated timer container.
- `AnimatedContainer` option cards with animated borders on tap.
- Smooth HTML rendering for explanations and LaTeX equations.

### 4.3 Spaced Repetition Algorithm
When completing questions, the app calculates review intervals:
- **Correct Answer:** Increases consecutive correct streak; sets `nextReviewDate = now + (streak * 2 days)`.
- **Incorrect Answer:** Resets streak to 0; sets `nextReviewDate = now + 12 hours`.

---

## 5. Curated "Must-Do" High-Yield Topics Subsystem

Located at [lib/must_do_topics_screen.dart](file:///D:/Web%20Apps/web%20test%20android%20app/szabmu_mcq_bank/lib/must_do_topics_screen.dart), this module provides a 2-column grid of the 18 most critical clinical emergency and high-frequency FCPS examination topics.

### 5.1 The 18 Curated Topics & Keywords Directory

| # | Topic Title | Icon & Theme Color | Search Keywords Array |
| :--- | :--- | :--- | :--- |
| 1 | **Malignant Hyperthermia** | `Icons.whatshot_rounded`<br>`Colors.redAccent` | `'malignant hyperthermia'`, `'dantrolene'`, `'ryanodine'` |
| 2 | **Difficult Airway** | `Icons.air_rounded`<br>`Colors.orangeAccent` | `'difficult airway'`, `'cannot intubate'`, `'cormack'`, `'mallampati'` |
| 3 | **Obstetric Emergencies** | `Icons.pregnant_woman_rounded`<br>`Colors.pinkAccent` | `'preeclampsia'`, `'eclampsia'`, `'hellp'`, `'postpartum hemorrhage'`, `'placenta previa'` |
| 4 | **Regional Complications** | `Icons.healing_rounded`<br>`Colors.purpleAccent` | `'epidural hematoma'`, `'post dural puncture'`, `'pdph'`, `'high spinal'`, `'total spinal'` |
| 5 | **Neuroanesthesia & ICP** | `Icons.psychology_rounded`<br>`Colors.blueAccent` | `'icp'`, `'intracranial pressure'`, `'mannitol'`, `'cushing'` |
| 6 | **Factor VIII Deficiency** | `Icons.water_drop_rounded`<br>`Colors.red` | `'factor viii'`, `'factor 8'`, `'hemophilia a'`, `'von willebrand'` |
| 7 | **One Lung Ventilation** | `Icons.favorite_rounded`<br>`Colors.teal` | `'one lung ventilation'`, `'olv'`, `'hypoxic pulmonary vasoconstriction'`, `'hpv'` |
| 8 | **King's College Criteria** | `Icons.medical_services_rounded`<br>`Colors.amber` | `'king'`, `'kings'`, `'acute liver failure'`, `'paracetamol toxicity'` |
| 9 | **Lung Resection** | `Icons.cut_rounded`<br>`Colors.cyan` | `'lobectomy'`, `'pneumonectomy'`, `'dlco'`, `'ppo-fev1'` |
| 10 | **Cardiac Risk (RCRI)** | `Icons.monitor_heart_rounded`<br>`Colors.indigoAccent` | `'rcri'`, `'revised cardiac risk index'`, `'mets'`, `'cardiac risk'`, `'ischemic heart disease'` |
| 11 | **Blood Transfusion & Coag** | `Icons.bloodtype_rounded`<br>`Colors.red` | `'transfusion'`, `'massive transfusion'`, `'trali'`, `'taco'`, `'ffp'`, `'cryoprecipitate'`, `'teg'`, `'rotem'` |
| 12 | **Pulmonary Function Tests** | `Icons.air_rounded`<br>`Colors.lightBlueAccent` | `'pft'`, `'spirometry'`, `'flow volume loop'`, `'obstructive'`, `'restrictive'`, `'fev1'` |
| 13 | **Acid-Base & ABG** | `Icons.science_rounded`<br>`Colors.greenAccent` | `'abg'`, `'arterial blood gas'`, `'metabolic acidosis'`, `'respiratory alkalosis'`, `'anion gap'`, `'base excess'` |
| 14 | **Airway Fire** | `Icons.local_fire_department_rounded`<br>`Colors.deepOrangeAccent` | `'airway fire'`, `'laser surgery'`, `'ignition source'`, `'oxidizer'`, `'endotracheal tube fire'`, `'extinguish fire'`, `'saline'`, `'cautery'` |
| 15 | **Neonatal Resuscitation** | `Icons.child_care_rounded`<br>`Colors.pinkAccent` | `'neonatal resuscitation'`, `'nrp'`, `'apgar'`, `'newborn chest compressions'`, `'meconium aspiration'`, `'umbilical vein'`, `'newborn ventilation'`, `'fetal distress'` |
| 16 | **Pain Management** | `Icons.healing_rounded`<br>`Colors.purpleAccent` | `'pain management'`, `'pca'`, `'patient controlled analgesia'`, `'chronic pain'`, `'neuropathic pain'`, `'opioid tolerance'`, `'crps'`, `'complex regional pain syndrome'`, `'gabapentin'` |
| 17 | **Regional Blocks** | `Icons.accessibility_new_rounded`<br>`Colors.tealAccent` | `'regional block'`, `'brachial plexus'`, `'spinal anesthesia'`, `'epidural'`, `'bupivacaine'`, `'ropivacaine'`, `'local anesthetic toxicity'`, `'last'`, `'intralipid'`, `'nerve block'`, `'ultrasound guided'` |
| 18 | **TURP Syndrome** | `Icons.water_drop_rounded`<br>`Colors.blueGrey` | `'turp syndrome'`, `'transurethral resection'`, `'hyponatremia'`, `'glycine toxicity'`, `'fluid overload'`, `'visual disturbance'`, `'ammonia toxicity'`, `'irrigation fluid'` |

### 5.2 Dynamic Offline Search Engine Mechanics
When a user selects any topic in `MustDoTopicsScreen`:
1. The topic's `title` and `keywords` list are passed to `QuizScreen`.
2. `QuizScreen` queries local Hive storage (`CacheService.getCachedQuestions(b['folder'])`) across all cached books in `bookData`.
3. If no cached questions exist, the app gracefully stops and informs the candidate:
   > *"Offline Database Required! Please go to Settings -> Download Database first to use the 'Must Do MCQs' feature. We need the local database to search across thousands of questions instantly."*
4. If cached questions exist, it performs a dual-field scan matching against both `q['question']` and `q['explanation']` using case-insensitive substring checks.
5. The matching questions are instantly packaged into a dynamic, zero-latency quiz with 0 network calls and 0 Firestore reads.

---

## 6. Backend Architecture & Firestore Schema

```
Firestore Root
│
├── library_books/{bookId}
│   ├── colorHex: String ("#007AFF")
│   ├── folder: String ("Volume_1_Basic_Sciences")
│   ├── chapters: List<String>
│   └── isHidden: Boolean
│
├── mcq_volumes/{volumeId}
│   └── questions/{questionId}
│       ├── question: String
│       ├── options: List<dynamic> | Map<String, dynamic>
│       ├── correctAnswer: String
│       ├── explanation: String (HTML/Markdown supported)
│       └── chapterSource: String
│
├── users/{uid}
│   ├── email: String
│   ├── name: String
│   ├── phone: String
│   ├── status: String ("approved" | "pending")
│   ├── hasManualPremium: Boolean
│   ├── allowedBooks: List<String>
│   ├── lastSeen: ServerTimestamp
│   ├── createdAt: ServerTimestamp
│   │
│   ├── subcollection: exam_history/{examId}
│   │   ├── timestamp: ServerTimestamp
│   │   ├── score: Number
│   │   ├── totalQuestions: Number
│   │   ├── percentage: Number
│   │   └── summary: List<Map>
│   │
│   ├── subcollection: flagged_questions/{docId}
│   │   └── [Full question JSON payload]
│   │
│   └── subcollection: spaced_repetition/{docId}
│       ├── question: String
│       ├── streak: Number
│       └── nextReviewDate: Timestamp
│
├── reported_errors/{reportId}
│   ├── book: String
│   ├── question: String
│   ├── reportNote: String (< 2000 chars)
│   ├── status: String ("pending" | "resolved")
│   ├── timestamp: ServerTimestamp
│   ├── uid: String
│   └── userEmail: String
│
├── global_announcements/{announcementId}
│   ├── message: String
│   ├── timestamp: ServerTimestamp
│   └── isActive: Boolean
│
├── config/
│   ├── db_version
│   │   ├── version: Number (Cache invalidation version)
│   │   └── bundle_version: Number (CDN bundle version)
│   ├── settings
│   │   └── auto_approve: Boolean (Global Beta mode switch)
│   └── api_keys
│       └── gemini: String (Gemini API Key)
│
└── admin_users/{uid}
    └── [Document existence denotes Super-Admin privileges]
```

---

## 7. Offline Caching & Database Bundle Pipeline

### 7.1 Hive Cache Implementation (`CacheService.dart`)
- **Box Identifier:** `quiz_cache`
- **Cached Keys:**
  - `'cached_books'`: JSON string storing available library books and chapters.
  - `'questions_{volumeId}'`: JSON string storing all questions in that volume.
  - `'db_version'`: Integer of current schema version.
  - `'bundle_version'`: Integer of downloaded static bundle version.

### 7.2 Quota Protection & Lazy Cache Eviction
When `CacheService.syncWithFirebase()` detects `serverVersion > localVersion`:
1. It updates book metadata (`'cached_books'`).
2. It **deletes question keys** (`questions_*`) from local Hive storage without immediately re-downloading them over Firestore.
3. Questions are **lazily downloaded** on demand when a user opens a chapter, preventing spikes in daily read quotas.

### 7.3 Zero-Read Static CDN Database Bundle (`database_bundle.json`)
To protect the Firebase Spark Free Tier (50,000 daily read limit):
1. **In-App Bundle Generator (`admin_screen.dart`):** Admins can click "Generate Web Bundle" in the Admin Console. The client iterates through all Firestore volumes, builds a unified JSON dictionary, and triggers a browser download (`downloadStringAsFile` via [lib/web_downloader.dart](file:///D:/Web%20Apps/web%20test%20android%20app/szabmu_mcq_bank/lib/web_downloader.dart)).
2. **Node Admin Script (`generate_database_bundle.js`):** Alternatively, running `node generate_database_bundle.js` uses `serviceAccountKey.json` to pull all questions directly from Firestore and generate `build/web/database_bundle.json`.
3. **Deployment:** The bundle is placed into `web/` or `build/web/` and deployed via `firebase deploy --only hosting`.
4. **Client Download:** Users navigate to **Settings > Download Database** (`CacheService.downloadDatabaseBundle()`) to download the entire library in a single HTTP GET request via the CDN, consuming 0 Firestore reads.

---

## 8. Artificial Intelligence System (AI Tutor)

### 8.1 Dual-Layer Execution Architecture (`ai_tutor_service.dart`)
To protect API credentials while ensuring uninterrupted availability:
1. **Primary Layer (Cloud Function Proxy):** Sends an authenticated POST request with the user's Firebase ID token to:
   `https://us-central1-anesthesia-crash-course.cloudfunctions.net/explainQuestion`
2. **Fallback Layer (Direct REST):** If the Cloud Function is unreachable or not yet deployed, the service automatically falls back to invoking the Gemini REST API directly (`gemini-2.5-flash`), using the key stored in Firestore `config/api_keys/gemini`.

### 8.2 System Prompt Specification
```markdown
You are an expert anesthesiology mentor guiding an individual doctor preparing for their FCPS Anesthesiology exam. 

Please explain this medical question clearly and concisely in a highly professional tone. Format your response using clean bullet points. Break down exactly why the correct answer is right, and briefly explain why the other options are incorrect.

At the end of your response, provide a section titled "FCPS Exam Pearls" containing 2 to 3 high-yield, easily memorizable facts related to this topic.

Do not use emojis, unnecessary text formatting, or conversational filler. Do not end the response by prompting the user or asking if they have more questions.

Question: {question_text}
Provided Explanation: {explanation_text}
```

---

## 9. Security Infrastructure & Firestore Rules

The production rules file is deployed at [firestore.rules](file:///D:/Web%20Apps/web%20test%20android%20app/szabmu_mcq_bank/firestore.rules):

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    
    function isAuthenticated() {
      return request.auth != null;
    }
    function isAdmin() {
      return isAuthenticated() && exists(/databases/$(database)/documents/admin_users/$(request.auth.uid));
    }

    // Admin authorization document
    match /admin_users/{adminId} {
      allow read: if isAuthenticated() && request.auth.uid == adminId;
      allow write: if false; // Only manageable via Node Admin SDK
    }

    // User profile isolation
    match /users/{userId} {
      allow read, write: if isAuthenticated() && (request.auth.uid == userId || isAdmin());
      match /{document=**} {
        allow read, write: if isAuthenticated() && (request.auth.uid == userId || isAdmin());
      }
    }

    // Library book metadata
    match /library_books/{bookId} {
      allow read: if true; // Public catalog structure
      allow write: if isAdmin();
    }

    // MCQ Questions & Volumes
    match /mcq_volumes/{bookId} {
      allow read: if isAuthenticated();
      allow write: if isAdmin();
      match /{document=**} {
        allow read: if isAuthenticated();
        allow write: if isAdmin();
      }
    }

    // Reported question errors (validated inputs)
    match /reported_errors/{reportId} {
      allow read: if isAdmin();
      allow create: if isAuthenticated() 
        && request.resource.data.keys().hasAll(['question', 'reportNote']) 
        && request.resource.data.reportNote is string 
        && request.resource.data.reportNote.size() < 2000;
      allow update, delete: if isAdmin();
    }

    // Global broadcasts
    match /global_announcements/{announcementId} {
      allow read: if isAuthenticated();
      allow write: if isAdmin();
    }

    // Configuration documents
    match /config/db_version {
      allow read: if true;
      allow write: if isAdmin();
    }
    match /config/settings {
      allow read: if true;
      allow write: if isAdmin();
    }
    match /config/api_keys {
      allow read: if isAuthenticated();
      allow write: if isAdmin();
    }
  }
}
```

---

## 10. Admin Console & Diagnostics Subsystem

Accessible via **Settings > Admin Console** (strictly restricted to users whose `uid` exists in the `admin_users` collection).

### Tabs Breakdown:
1. **Dashboard Tab:** Live summary counters (Total Users, Pending Reports, MCQ Volumes), global announcement creator, and version bumper.
2. **Users Tab:**
   - **Beta Auto-Approve Toggle:** Switch that updates `config/settings/auto_approve`. When true, newly registered accounts are instantly approved with full premium access.
   - User list with manual approval/revocation switches and per-volume access controls.
3. **Library Tab:**
   - **Upload JSON Database:** Pick and upload raw JSON MCQ files into Firestore in atomic batches of 400 documents using `FilePicker.pickFiles()`.
   - **Generate Web Bundle Tool:** In-app static database exporter that queries all volumes and exports `database_bundle.json` for CDN deployment.
4. **Reports Tab:** Review user-submitted question errors with a "Stage Correction" button.
5. **Diagnostics Tab (`diagnostics_tab.dart`):** Automated integrity engine scanning collections for:
   - Missing or malformed options (`options.length < 2`).
   - Missing explanations.
   - Missing or unresolvable correct answers.
6. **Corrections Tab:** Staging environment where staged corrections can be verified and committed simultaneously via Firestore batches (resolves report + updates question in atomic transaction).

---

## 11. Summary of Completed Patches & Optimizations

| Target | Issue / Vulnerability | Patch Applied |
| :--- | :--- | :--- |
| **App Check** | Commented out; vulnerable to scrapers | Activated `FirebaseAppCheck` with `providerAndroid` and `providerApple`. |
| **Admin Authorization** | Hardcoded checks for `'admin@test.com'` | Replaced with Firestore `admin_users/{uid}` collection queries. |
| **API Keys Security** | Wildcard `config/{document=**}` read | Split rules into `db_version`, `settings`, and restricted `api_keys`. |
| **Catalog Access** | `library_books` required premature auth | Reverted to public read so initial app launch populates categories cleanly. |
| **Quiz Timer** | `setState()` every 1s rebuilt entire tree | Refactored to `ValueNotifier<int>` + `ValueListenableBuilder` (`QuizTimerBadge`). |
| **Light Mode Contrast** | Hardcoded `#112240` and white text | Switched to `Theme.of(context).colorScheme.onSurface` and theme-aware cards. |
| **Session Tracking** | Predictable timestamp session IDs | Upgraded to 32-character crypto-random string (`Random.secure()`). |
| **Cache Reset Mismatch** | Reset cleared `quiz_progress_`, screen saved `progress_` | Synchronized prefix to wipe all paused chapter bookmarks. |
| **Guest Banner** | Guests had no direct conversion route | Embedded persistent gradient banner above bottom navigation bar. |
| **User Activity** | Missing login timestamp | Added `_updateLastSeen()` recording `FieldValue.serverTimestamp()`. |
| **File Picker Compilation** | `FilePicker.platform.pickFiles` deprecated on Web | Updated to `FilePicker.pickFiles()` in `admin_screen.dart`. |
| **Must-Do MCQ Engine** | Local search failed to find questions across volumes | Upgraded search to scan all cached books in `quiz_cache` by keyword. |
| **Header Theme Switcher** | Required opening settings menu to toggle theme | Added interactive theme toggle icon button directly in `DashboardScreen` header. |
| **Web Bundle Generator** | Manual Node CLI was only way to build static bundle | Implemented in-browser "Generate Web Bundle" tool in Admin Console. |
| **Quiz Codebase Bloat** | Monolithic 1,300-line `quiz_screen.dart` | Extracted helper classes into modular `lib/quiz/` directory. |

---

## 12. Marketing & Distribution Campaign Specs

To maximize conversion during the Beta launch, copy assets have been compiled for medical WhatsApp groups and social channels:

### Core Value Propositions
1. **100% Fully Offline:** Candidates can download the complete question bank and study without Wi-Fi or data.
2. **18 Must-Do Clinical Emergency Topics:** Laser-focused drill mode covering notorious high-yield exam subjects (Airway Fire, Neonatal Resuscitation, Regional Blocks, TURP Syndrome, Malignant Hyperthermia, etc.).
3. **Zero-Lag Search & Practice:** Instant question retrieval powered by Hive local indexing.
4. **Night-Shift Dark Mode:** Instant header toggle for late-night hospital shifts.
5. **Beta Access Special:** Free, instant premium access via global Auto-Approve.

---

## 13. AI & Developer Runbook (CLI Commands)

All commands run from project root (`D:\Web Apps\web test android app\szabmu_mcq_bank`):

```powershell
# Analyze codebase for static analysis warnings
C:\flutter\bin\flutter.bat analyze lib

# Compile release web bundle
C:\flutter\bin\flutter.bat build web

# Deploy Firestore Security Rules
firebase deploy --only firestore:rules --project anesthesia-crash-course

# Deploy Web Application to Hosting CDN
firebase deploy --only hosting --project anesthesia-crash-course

# Full deployment (Rules + Hosting)
firebase deploy --only firestore:rules,hosting --project anesthesia-crash-course

# Generate database bundle offline using Node Admin SDK
node generate_database_bundle.js
```

### Managing Administrative Privileges
To promote a user to Super-Admin:
1. Locate their UID from the Firebase Authentication console.
2. In Cloud Firestore, create a document in `admin_users` with Document ID = `{user_uid}`.

---

## 14. Known Technical Debt & Recommended Next Steps

1. **Deploy & Enforce Cloud Function Proxy:** Finalize deployment of `explainQuestion` so direct client-side Gemini API calls can be fully decommissioned.
2. **Firestore Aggregation Queries (Implemented):** In [admin_screen.dart](file:///D:/Web%20Apps/web%20test%20android%20app/szabmu_mcq_bank/lib/admin_screen.dart), collection snapshot stream counting was replaced with Firestore `.count().get()` aggregation queries (`_StatCard`), reducing document read consumption from O(N) to O(1) reads per statistic.
3. **Flutter 3.41 Deprecation Upgrades:** Migrate remaining `Color.withOpacity(alpha)` invocations to `Color.withValues(alpha: ...)`.
