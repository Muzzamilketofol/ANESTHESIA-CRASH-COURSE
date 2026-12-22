# Anesthesia Crash Course · Antigravity deployment handover

**Prepared 22 December 2026 · FCPS II Anaesthesiology · Pakistan · GitHub edition**
**Start here** · [Download the encrypted deployment kit](./ACC-Antigravity.zip). Use 7-Zip or another AES-256 ZIP reader. Ask the owner for the archive password through a private channel. Extract the files outside the repository and run `python acc_release.py verify` from the extracted folder. Keep the password and extracted files out of Git. The original handover inside the archive is part of the verified manifest, so leave that copy unchanged.

The encrypted ZIP has SHA-256 `bf2d0305d9271a53d711e40795afb847627eb65e8ba508f29b452d91a53e8231`.

This folder is on `main`. The application source is on the release branch linked below. Branch comparisons in this document describe the state before this handover folder was added. Check the current heads and deployed configuration before acting.

**Release baseline** [3799dee498b969bacbd37fc3870a2d504d110b0f](https://github.com/Muzzamilketofol/ANESTHESIA-CRASH-COURSE/commit/3799dee498b969bacbd37fc3870a2d504d110b0f) on [codex/pwa-release-review](https://github.com/Muzzamilketofol/ANESTHESIA-CRASH-COURSE/tree/codex/pwa-release-review).

The protected app and its reviewed bank are built. Permanent deployment, production access controls and sign-in verification remain open. GitHub access alone can recover the code. The encrypted ZIP contains the reviewed data and prebuilt release. The public repository has older source material and a two-question demo.

## 1. Paste this task into Google Antigravity or your coding CLI

> Read ANTIGRAVITY_HANDOVER.md completely. Work from its private extracted kit and the canonical GitHub repository. Prepare the protected FCPS II PWA for the owner's permanent Vercel project, using the existing Firebase project for identity and data. Preserve desktop work. Compare remote heads with the pinned release. Verify the exact bank, replay the corrections locally, run the tests and check the current Firebase rules and admin setup. Inspect whether the temporary project was claimed before creating anything. Use the prebuilt fast path for the exact release or rebuild from verified source for changes. Use Firebase UID-based administration. Keep private materials out of Git and static Hosting.
>
> Within my deployment authorization, complete all safe steps, verify the intended account and project, record rollback targets, stage the release without moving production traffic, test permissions with real authorized test accounts and promote only after the release gates pass. Avoid unrelated production changes, data migrations, billing changes and bulk approvals. Resolve missing CLI sessions through normal sign-in. If you need my choice of account, admin UID, rights confirmation or access, ask once for the missing items together and continue independent work. Never request secrets in chat. If a gate fails, give me the exact blocker and retain the tested candidate. Report the permanent URL, commit, tests, rules version, admin path, observations and rollback instructions. Do not claim production success from an HTTP 200 or emulator results alone.

This is an operator brief. Follow the owner's current scope. If asked only to inspect or plan, run local checks and withhold live changes. If asked for specific fixes, make them in a separate working branch, test, and rebuild. The bundled JavaScript stays fixed at the release SHA.

### Navigation

| Need | Go to |
|---|---|
| What is actually live, and what is missing? | 2–3 |
| One-session deployment from Windows | 4–7 |
| Protected build from source and existing CI | 8 |
| How the app, data and login checks work | 9–10 |
| Question history, figures and safe corrections | 11 |
| Acceptance tests, capacity, incidents and rollback | 12–15 |
| Complete GitHub change history and filenames | Appendix A |

## 2. State of the project

| Item | Verified state and next action |
|---|---|
| Source | Public [Muzzamilketofol/ANESTHESIA-CRASH-COURSE](https://github.com/Muzzamilketofol/ANESTHESIA-CRASH-COURSE), GitHub repo ID `1502312447`. Use the capitalization shown. The Flutter package name is `szabmu_mcq_bank` and the app still identifies as `1.0.0+1`. Track the Git commit and bank hash for this release. |
| Default branch | `main` was `c828831b22b4ee3d78883f4191a2982b1292ef10`. It received a workflow only. Building the default branch directly misses the redesigned app. |
| Protected release | `codex/pwa-release-review` was `3799dee498b969bacbd37fc3870a2d504d110b0f`. GitHub showed six commits ahead and one behind main. The two workflow copies are byte-identical at this point. Compare again before merging. |
| CI | [Run 51025597118](https://github.com/Muzzamilketofol/ANESTHESIA-CRASH-COURSE/actions/runs/51025597118) succeeded for the release push. It tested and built the synthetic emulator artifact. No automatic full-bank Vercel job was added. |
| Vercel | The protected build was uploaded temporarily with CLI 69.7.0. The original identifier and temporary URL are in the private copy. Verify owner, team, project, alias and claim status through the signed-in dashboard before deploying. |
| Previous demos | Earlier guest and sample builds used local import and lacked the production admin flow. Use the protected build to verify sign-in. |
| Firebase | The web and server config point at project `anesthesia-crash-course` (number `55173170969`), default Firestore database, Firebase Auth email/password. Legacy Hosting site ID `anesthesiacrashcourse` at `https://anesthesiacrashcourse.web.app` is independent. Its currently served edition is unverified. |
| Production | No live Firestore rules deployment, bulk question migration, administrator creation, Firebase Auth change, function rollout or key rotation was confirmed in this work. Read live state. The owner's existing admin UID has not been provided or verified. |
| Data | 6,325 records across 11 volumes, 124 figure-bearing records, 0 held and 0 invalid in the reviewed snapshot. Corrections affect 1,343 original records. All counts refer to the included edition before later live overlays. Source coverage and current clinical guidance still need faculty oversight. |

**Three separate sign-ins matter.** The Vercel owner account controls hosting. Firebase or Google Cloud operator access controls rules and administrator provisioning. A Firebase Authentication email/password account signs into the app. No default app administrator password was created. GitHub, Vercel and app passwords are independent. A Vercel deployment-protection screen can appear before the app's own login.

## 3. Inputs and one-time checks

1. Extract `ACC-Antigravity.zip` to a short **private path outside Git**, for example `D:\ACC\kit`. The Markdown, `acc_release.py`, `SHA256SUMS`, `snapshot` and `review` should be together. If all you have is the Markdown, request the private ZIP from the owner. If you already have the exact reviewed JSON, use the source rebuild in section 8. Never substitute old book JSONs or `scripts/preview_bank.json`.
2. Preserve the owner's existing checkout and private PDF collection. Use a fresh clone to avoid inherited Windows ownership problems. The original private copy describes the historical paths.
3. Verify rights to distribute the books and illustrations to the intended learners. Keep raw sources, complete bank, release ZIP, audit files, student data and service credentials private. Give the agent a local path, with access limited to the working folder. Avoid pasting private content into prompts or attaching it to public CI. The kit has no passwords, service account, Vercel session or administrator token. Its Firebase web SDK identifier is public client configuration.
4. Check owner-approved **Vercel team slug and project ID**, **Firebase operator access**, **existing admin UID** and availability of controlled test accounts. If unclear, resolve these before changing the affected resource. No need to start from scratch if the owner already claimed the project.
5. Verify prior credential revocation with an authorized operator. See section 14. Production rollout requires a review of active rules and older data paths.

### Kit contents

| Path | Purpose |
|---|---|
| `acc_release.py` | Python standard-library verifier, private extraction, optional emulator checks and public route comparison. Never invokes a deployment. |
| `SHA256SUMS` | Per-file integrity list for transfer. Compare the whole ZIP with the owner-provided hash where available. Keep the extracted originals unchanged. |
| `snapshot/config.json`, `snapshot/static/` | Vercel Build Output API v3 configuration and 31 release files. Only `static` is intended for web asset delivery. |
| `snapshot/functions/api/bank.func/` | Server function, runtime metadata including hidden `.vc-config.json`, Firebase client settings and six private binary parts. Do not serve this folder as static files. |
| `review/baseline.json`, `review/patch-fields.json` | Historical source export and ordered change fields. The helper reconstructs exact patch values from the reviewed bank to avoid storing images twice. `patch-fields.json` alone is not an import file. |
| `review/Clinical-review.csv`, `FCPS-changes.csv`, `Lippincott-audit.csv`, `Lippincott-coverage-gaps.csv`, `validation.json` | Eight approved items, cumulative field changes, printed page mapping, coverage backlog and machine verification. All five are under `review/`. |

## 4. Fast path on Windows

Use PowerShell 7, Git, Python 3.10+ with `python` on PATH, Node 22 with npm, Java 21, Firebase CLI 14.27.0 and Vercel CLI 69.7.0. The included release can be extracted with Python alone. Flutter is needed for rebuilding or rerunning the Flutter tests. Local checks here used Linux, Python 3.12, Node 24.22.3, Java 21 and the pinned CLIs. CI and the server function target Node 22. Windows command examples were reviewed, with execution tested on Linux.

If a CLI is missing, install the pinned version through npm in a trusted tool directory or use the existing managed installation. For example, `npm install --global firebase-tools@14.27.0 vercel@69.7.0`. Check PATH and `--version`. The emulator may download a Java archive on first run. Keep ports 8912 and 8913 free. Prefer a clean terminal, with no inherited Firebase emulator addresses or Vercel project overrides for real deployments.

Run the following blocks in sequence in one PowerShell session. Change the two path settings as needed. Each run uses new folders. If a command fails, fix it before moving on.

```powershell
$ErrorActionPreference = 'Stop'
function Invoke-CheckedCommand($Program) {
    & $Program @args
    if ($LASTEXITCODE -ne 0) { throw "$Program failed with exit code $LASTEXITCODE" }
}
$Kit = (Resolve-Path 'D:\ACC\kit').Path
$Base = 'D:\ACC'
$Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$Repo = Join-Path $Base "source-$Stamp"
$Run = Join-Path $Base "private-$Stamp"
$Upload = Join-Path $Run 'upload'
$Bank = Join-Path $Run 'FCPS-reviewed.json'
$Helper = Join-Path $Kit 'acc_release.py'
$Sha = '3799dee498b969bacbd37fc3870a2d504d110b0f'
$Remote = 'https://github.com/Muzzamilketofol/ANESTHESIA-CRASH-COURSE.git'
$Branch = 'codex/pwa-release-review'
$Project = 'anesthesia-crash-course'
Invoke-CheckedCommand python $Helper verify
Invoke-CheckedCommand git ls-remote $Remote refs/heads/main "refs/heads/$Branch"
Invoke-CheckedCommand git clone --branch $Branch $Remote $Repo
Invoke-CheckedCommand git -C $Repo status --short --branch
Invoke-CheckedCommand git -C $Repo log --oneline --left-right "origin/main...origin/$Branch"
if ((git -C $Repo rev-parse HEAD).Trim() -ne $Sha) {
    throw 'Remote branch moved. Compare the new work before using the pinned snapshot.'
}
Invoke-CheckedCommand python $Helper prepare --out $Run --repo $Repo --emulators
Invoke-CheckedCommand node (Join-Path $Repo 'functions/test/index.test.js')
Get-FileHash -Algorithm SHA256 $Bank
```

If the tip moved, inspect `git diff --stat <pinned-sha> origin/codex/pwa-release-review`. For a clean historical verification, from the cloned repository use `git worktree add --detach <new-path> <pinned-sha>` and point `$Repo` there. Build newer approved changes from their own checkout. Never reset the user's existing workspace.

The helper checks all manifest hashes, 6,325 unique volume/ID pairs, the cumulative correction replay and exact bank bytes. It copies the deployment into `$Upload\.vercel\output` and produces `FCPS-reviewed.json`, `baseline.json` and `FCPS-corrections.json` **beside** `upload`. With `--emulators` it copies the pinned rules and tests to a disposable local workspace, uses project `demo-anesthesia-release` and checks the packaged handler and Firestore policy. This switch requires a clean tracked source tree at the pinned commit. `python acc_release.py prepare --out <new-private-folder>` alone is an offline extraction option. It skips the emulator tests.

**Upload boundary** Use only the generated `upload` directory with `--prebuilt`. Keep its siblings out of deployments. Never run a general static server in the kit, the parent folder, `snapshot` or `.vercel/output`. The protected data is part of the server function. Copying the entire output into Hosting or a public bucket would disclose the bank.

## 5. Verify Firebase before sending users to the app

**A Vercel preview shares the production backend.** The packaged UI and `bank.func/firebase.json` both select `anesthesia-crash-course`. A new Vercel URL does not isolate Firestore. Use the emulators for write tests. For a separate protected staging project, build both halves against the same staging project as described in section 8. Never test by editing real student accounts or publishing fictitious edits to the live bank.

### Identity, access and rules

1. In the [Firebase console](https://console.firebase.google.com/project/anesthesia-crash-course/overview), check the operator identity, project number, default database, current Auth providers, actual Web App config, App Check enforcement, authorized domains and API key restrictions. Run `firebase login:list` and `firebase projects:list`. Use interactive `firebase login` only if needed. CLI authorization to deploy rules is distinct from Admin SDK credentials. Avoid long-lived exported keys.
2. Capture the currently deployed Firestore rules and their release ID or timestamp from Rules history or the Firebase Rules API. Store a private rollback copy. Compare with `firestore.rules` in the vetted checkout. Preserve remote additions. Review broad or overlapping match blocks because Firestore grants access if **any** matching rule allows it. Check other active apps sharing the database. Back up documents you intend to change. Keep backups outside Git and outside the deployment folder.
3. Verify the old secret incident and alternate paths in section 14. Confirm access controls in an isolated environment. If the authorized task includes a rules update, deploy only the reviewed rules to the verified project from the repository root. If the current production rules are already correct, record evidence and avoid a redundant deployment. If the current rules differ, use a reconciled working copy and retest first.

```powershell
Set-Location $Repo
Invoke-CheckedCommand firebase login:list
Invoke-CheckedCommand firebase projects:list
# Only after reviewing the live diff, confirming the target and saving rollback rules
Invoke-CheckedCommand firebase deploy --only firestore:rules --project $Project
```

A bare `firebase deploy` can also change Hosting, functions and Storage. Keep those out of a rules-only update. Confirm the deployed ruleset in the console and repeat permission checks. CLI emulators do not prove what is active remotely.

4. Enable Email/Password authentication if required and authorized. Use a real owner-controlled app account. Resolve its exact UID in **Authentication → Users**, confirm identity and that the account is enabled. Ask for the owner's verified UID or registered email only if it is missing. Use the app's password reset for recovery. No password belongs in this file.
5. Confirm `admin_users/{exactFirebaseAuthUid}` exists in the default database for the owner. If absent, create **only** the confirmed owner's document through a trusted operator console or appropriately authorized Admin SDK. A conventional record has `role` equal to `admin` and a grant timestamp. Its **existence** is the privilege check. A `false` field does not revoke it. Do not run `grant_admin.js`, `make_admin_temp.js` or similarly named historical scripts blindly. Never grant privileges from the first user, matching name, editable profile email, URL parameter, environment flag or client-side role.
6. Sign out and back in or reopen Settings. Verify **Settings → Admin console → Access / MCQs / Reports**. The student account must lack that entry. For each learner, confirm UID against Auth and approve through **Access**. Registration is pending by default. Legacy `status=approved` and `hasManualPremium` alone cannot open the protected build. Plan an explicit, reviewed transition for existing learners to prevent a lockout. No bulk migration occurred.
7. When the stable domain is known, check its exact hostname in Firebase Authentication settings for required flows and password-reset redirects. Add only controlled domains if needed. Test sign-in and the server download separately. The handler uses Identity Toolkit server-to-server with the Firebase web key. Browser-only referrer restrictions, incompatible App Check settings or disabled APIs can break this even when the web UI signs in. Diagnose using redacted status codes. Use a properly scoped separate server config if needed. Avoid weakening other keys or enforcement globally.

## 6. Deploy to the correct Vercel account

1. Use `vercel whoami`, `vercel teams ls` and `vercel project ls --scope <team-slug>`. If needed, use `vercel login` with the owner completing the official login. Do not ask them to paste a token. Find the target by project ID and scope. Inspect the claimed deployment first. If the exact release already runs at a permanent owner-controlled domain with passing checks, skip redeployment. If no project exists, create an empty project in the intended scope using the approved project name, then capture its ID. Avoid linking the public repository to an automatic static deploy.
2. Record the existing production URL, domain aliases, current successful deployment ID, project settings and rollback path. Confirm which domain learners should use. Check the project's deployment protection, region and usage plan. No team slug, project ID or permanent custom hostname can be inferred from the temporary release.
3. For this exact release, change into `$Upload`. It should contain only `.vercel/output` before linking. Use an **existing** project ID. The deliberately unset environment values below prevent accidental deployment to an arbitrary team. Populate them locally from the verified account. Check for stale `VERCEL_ORG_ID` or `VERCEL_PROJECT_ID` overrides.

```powershell
$Scope = $env:ACC_VERCEL_SCOPE
$ProjectId = $env:ACC_VERCEL_PROJECT_ID
if (!$Scope -or !$ProjectId -or !$ProjectId.StartsWith('prj_')) {
    throw 'Resolve the owner-approved scope and existing Vercel project ID first.'
}
Set-Location $Upload
Invoke-CheckedCommand vercel whoami
Invoke-CheckedCommand vercel project ls --scope $Scope
Invoke-CheckedCommand vercel link --yes --scope $Scope --project $ProjectId
$Linked = Get-Content -Raw '.vercel/project.json' | ConvertFrom-Json
if ($Linked.projectId -ne $ProjectId) { throw 'Unexpected project link' }
$Linked | Select-Object projectId, orgId, projectName
# Confirm orgId also matches the intended owner. Inspect the file list before sending it.
Invoke-CheckedCommand vercel deploy --prebuilt --dry --scope $Scope
# Create a production-target candidate without moving aliases
Invoke-CheckedCommand vercel deploy --prebuilt --prod --skip-domain --scope $Scope --yes
```

If a project enforces an additional login, use the owner's normal authorized Vercel session. Keep deployment protection in place during controlled testing. The Firebase login is separate. `--skip-domain` defers alias promotion. It does not guarantee privacy or prevent access to production data. Do not use `--temporary` for a permanent release. Do not run `vercel build` over this handcrafted Build Output API directory. The handler already includes the client Firebase identifiers and runtime code. No Admin SDK JSON, Gemini key or EmailJS secret is needed on Vercel for this bank.

## 7. Verify, promote and report

Use the exact HTTPS origin printed by Vercel. If the signed-in owner has a previously claimed exact deployment, verify it in the same way. For the bundled release the checker expects exact file hashes. For changed builds regenerate the expected file set from the new output and check those hashes instead.

```powershell
$Candidate = $env:ACC_CANDIDATE_ORIGIN
if (!$Candidate) { throw 'Set the candidate origin from the Vercel output' }
Invoke-CheckedCommand vercel inspect $Candidate --scope $Scope
Invoke-CheckedCommand python $Helper smoke $Candidate
```

The script uses unauthenticated HTTPS GETs. A Vercel login wall, edge rewrite or a different build can cause a mismatch. Identify the cause. For protected previews, run equivalent checks within the authorized preview session and confirm that the underlying app endpoint rejects requests lacking Firebase identity. Never treat a Vercel login page as a tested MCQ login.

**Before promotion** pass section 12, confirm the correct administrator and learner workflow, assess the alternate data paths, and agree on the audience. For a controlled pilot, keep access restricted. If any requirement for live use is unverified, keep the candidate with no domain change and report the unresolved gate. A full release needs a capacity decision and faculty sign-off for the intended use.

```powershell
# Only after candidate acceptance, in the linked upload directory
Invoke-CheckedCommand vercel promote $Candidate --scope $Scope --yes
$Live = $env:ACC_PRODUCTION_ORIGIN
if (!$Live) { throw 'Read the actual assigned domain from the project' }
Invoke-CheckedCommand vercel inspect $Live --scope $Scope
Invoke-CheckedCommand python $Helper smoke $Live
```

Repeat login, library, one MCQ and admin visibility on the final domain. Browser caches and IndexedDB are origin-specific. Opening a different domain typically requires a fresh login and download. Local study data from a temporary address does not automatically follow the alias.

## 8. Build from source for any code change

From the repository root use **Flutter 3.41.9**, bundled Dart **3.11.5**, committed `pubspec.lock`, Node 22, Python 3.10+, Java 21 and Firebase CLI. Run Python normally, without `-O`, because the existing packer uses assertions. On Windows use UTF-8 mode. Start with a clean dedicated checkout to exclude stale demo artifacts. Keep the full JSON outside the checkout. The following works independently of the release helper if `$Bank` is the separately verified JSON, `$Repo` is the correct source checkout, and `$Base`, `$Stamp` and the checked-command function have been set.

```powershell
Set-Location $Repo
$env:PYTHONUTF8 = '1'
$env:REVIEWED_BANK_PATH = $Bank
$Rebuilt = Join-Path $Base "rebuilt-$Stamp"
if (Test-Path $Rebuilt) { throw 'Select a fresh external output folder' }
Invoke-CheckedCommand flutter --version
Invoke-CheckedCommand flutter pub get --enforce-lockfile
Invoke-CheckedCommand dart scripts/verify_reviewed_bank.dart $Bank
Invoke-CheckedCommand flutter test --no-pub --dart-define=PROTECTED_BANK=true
Invoke-CheckedCommand node functions/test/index.test.js
Invoke-CheckedCommand flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define=PROTECTED_BANK=true
Invoke-CheckedCommand python scripts/package_web.py build/web
Invoke-CheckedCommand python scripts/vercel/pack.py $Rebuilt $Bank
$Upload = $Rebuilt
```

Run `flutter analyze lib` separately and record outstanding diagnostics and regressions. The repo has existing lint findings. The mock Node tests load the backend source with stubs. If editing actual Cloud Functions, restore dependencies via `npm --prefix functions ci` and run separate integration tests. The protected app does not depend on deploying Functions.

For the rebuilt output, start fresh local emulators in terminal A from the same checkout using `firebase emulators:start --project demo-anesthesia-release --only auth,firestore`. In terminal B, from the same checkout, set `$Rebuilt` and `$Bank` to the external absolute paths, then run the following. Stop the emulators when done. These emulator environment variables belong only in the test terminal.

```powershell
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8912'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:8913'
node scripts/vercel/check.cjs "$Rebuilt" "$Bank"
if ($LASTEXITCODE -ne 0) { throw 'Protected handler integration failed' }
node scripts/check_rules.cjs
if ($LASTEXITCODE -ne 0) { throw 'Firestore rules regression' }
```

`scripts/vercel/check.cjs` routes handler requests to emulators. Its administrator fixture and seeded records must remain confined to the demo project. Use an empty emulator for each run. Run a separate clean emulator for `node scripts/check_revision_capacity.cjs` if evaluating backups. Do not send the synthetic 800-account exercise to production.

### Build modes that are easy to confuse

| Mode | Command or location | What it produces |
|---|---|---|
| Protected Vercel | `PROTECTED_BANK=true` plus worker and Vercel packaging above | Real login, grants, full bank through `/api/bank`, editor and activity monitoring. |
| Local demo | `LOCAL_EMULATORS=true`, build into `build/demo`, run `python scripts/package_web.py build/demo` | Local Auth and Firestore. `scripts/check_offline.cjs` with Playwright/Chromium exercises this flow. An optional private import and `CHECK_ALL_FIGURES=1` cover image stations. |
| GitHub push | `.github/workflows/pwa-test.yml` on the review branch | Tests and a seven-day artifact with two synthetic MCQs. The artifact points at local emulators by default. |
| Manual GitHub staging | Actions → PWA test build → Run workflow on `main` with publish enabled | Checks out the review branch. Uses `FIREBASE_STAGING_WEB_CONFIG` plus environment `firebase-staging` and secret `FIREBASE_STAGING_SERVICE_ACCOUNT`. Seven-day Firebase Hosting channel `pwa-test`. No rules deployment. See `PREVIEW.md`. |
| Legacy/default | Plain Flutter build, `BANK_URL` or Firebase Hosting workflow | Guest/local import or old bundle behavior. The Hosting predeploy hook expects a separate `database_bundle.json`. Never use this path to distribute the private Vercel release. |

**Important staging mismatch.** `scripts/prepare_preview.py` supplies staging settings to the Flutter client. `scripts/vercel/pack.py` separately extracts the default web config from `lib/firebase_options.dart`. Combining staging Dart flags with the current packer would pair different Firebase projects. Before isolated protected staging, make the packer accept the same validated client config, emit only the intended project ID and web key in the function, verify both targets and reject unintended production fallback. Do not mix local-emulator flags with the production function.

The service worker is generated after each build. `web/flutter_bootstrap.js` registers `study-worker.js`, `scripts/package_web.py` calculates the release hashes, and `scripts/study-worker.js` caches only allowlisted application files and selected Firebase modules. The packager checks FlutterFire JS 12.14.0 and local CanvasKit. Retest the asset list, generated JS and startup after dependency upgrades. The private bank is stored separately in Hive. A working offline shell does not establish offline permission to enter the protected app.

## 9. Architecture and development map

| Start here | Behavior to preserve |
|---|---|
| `lib/main.dart`, `lib/firebase_options.dart`, `lib/onboarding_screen.dart`, `lib/login_screen.dart` | Firebase bootstrap, demo/staging settings, Hive initialization, text scale/theme, onboarding, AuthGuard, reset password and credential forms. Protected mode hides guest login and sets new registrations pending. |
| `lib/portal.dart`, `lib/settings_screen.dart`, `lib/portal_admin.dart` | Server-confirmed app entry, admin visibility, grants, editor, reports. `lib/admin_screen.dart` and `lib/diagnostics_tab.dart` are the legacy console, on a separate code path. |
| `lib/cache_service.dart`, `lib/library_config.dart` | Hive `quiz_cache`, catalogue and per-volume JSON, installation, index invalidation, protected downloads, overlays and unprotected imports. Guards against omitted books, missing or duplicate IDs, bad embedded images and older editions. |
| `lib/learning.dart`, `lib/study_store.dart` | Question identity and deduplication, topic classification, study records, due intervals, mock generation, revision-safe drafts, backups and restore. |
| `lib/dashboard_screen.dart`, `lib/study_home.dart`, `lib/study_theme.dart` | Today, Practice, Progress, Library and adaptive phone/tablet presentation. Local Inter font, light/dark themes, study artwork and responsive navigation. |
| `lib/analytics_screen.dart`, `lib/planner_screen.dart`, `lib/notebook_screen.dart`, `lib/must_do_topics_screen.dart` | Weak-area feedback, chapter recommendations, Pakistani calendar scheduling, saved questions and topic practice. |
| `lib/quiz_screen.dart`, `lib/quiz/quiz_widgets.dart`, `lib/quiz/quiz_dialogs.dart`, `lib/quiz/exam_results_screen.dart` | Timed and untimed sessions, confidence, submit/review, zoomable figures, error reporting, skips and retries. |
| `lib/quiz/quiz_helpers.dart`, `lib/quiz/bank_requirements.dart` | Legacy formats, option extraction, answer matching, scoped revision, paper and figure guards. These are safety-critical for MCQ correctness. |
| `scripts/vercel/index.cjs`, `pack.py`, `check.cjs` under `scripts/vercel/` | Private server endpoint, Build Output API packaging and isolated access tests. |
| `functions/index.js`, `functions/test/index.test.js`, `lib/quiz/ai_tutor_service.dart` | Optional Firebase backend integrations. The core quiz does not require an AI service. |
| `web/`, `scripts/package_web.py`, `scripts/study-worker.js` | Manifest, loader, cache integrity, local CanvasKit and offline app resources. |

### Student experience and scoring

- Intended audience is physicians preparing for Pakistan's FCPS II anaesthesia exit exam, often revising briefly between shifts. Keep useful work near the first screen, readable at high text scale and low friction on compact Android phones and tablets. Preserve draft recovery, dark mode, enlarged figures and clear explanation/answer states.
- Today provides 5, 15, 30 or 60 minute sessions and pending drafts. Timing estimates adapt to recent pace. Practice includes timed mocks, due questions, numerical items, image stations, revised questions and focused drills. Mock timing is for practice. Avoid presenting it as official CPSP exam policy or pass prediction.
- `QuestionIndex` identifies questions with JSON-encoded `[volumeId, id]`. Indexing excludes ineligible records and deduplicates equivalent groups for practice. Different graphs can matter even when wording matches. A content revision invalidates incompatible attempts/drafts. Preserve original IDs, types, spelling, case, spaces and option order.
- `RevisionPlan` uses up to 20 recent distinct first attempts per topic. A stable label requires at least 10 questions and two sessions. Below 60% gives priority revision, below 70% reinforcement, below 85% developing, and 85% or above strong. Two confident recent mistakes can trigger focus early. Chapter ranking weights missed items and topic coverage. Explicit `clinicalTopic` overrides heuristic tagging. Delayed recall is separate from immediate retries. Skips do not count as answered evidence.
- `StudyStore` keeps detailed attempts, pending quizzes, schedule and history local to the UID. It coalesces backup attempts after eight seconds and limits normal clients to six attempts per device and UID per Pakistan calendar day. Backups cap JSON at 180,000 bytes with up to 20 summaries, bookmarks, schedule and exam date. Restore reads the newest device snapshot. Detailed attempts, full drafts and every device's history are not backed up. Avoid clearing browser data to fix a UI issue without preserving progress.

## 10. Authentication, API and administrator behavior

### Request lifecycle

1. Firebase Auth supplies the UID. `PortalHome` listens to admin membership and that UID's grant with metadata changes. A cached role alone is insufficient. Server-confirmed admin membership or an approved grant allows loading. Pending or suspended learners can still authenticate and see the waiting room.
2. If the managed cache is absent, the client collects the current user's Firebase ID token and requests six same-origin GETs, `/api/bank?part=0` through `part=5`, with a bearer header. A part is at most 4,000,000 bytes. The final part is 2,861,623 bytes in this edition. Requests may run in parallel. Each has a two-minute client timeout.
3. The Node handler calls Firebase Identity Toolkit `accounts:lookup` and checks email, disabled state and UID format. It then reads the grant through Firestore REST with the user's token, falling back to the user's own admin document. This is why deployed rules matter. It has no hardcoded admin override. It does not currently require Firebase email verification. Only a trusted administrator should approve identities.
4. The client joins the parts in order, imports the bank into Hive, sets `managed_release` to `clinical-1`, and fetches changes. Subsequent starts reuse the downloaded bank and check overlays from the server. `lastStudyOpen` is an optional client-triggered timestamp after successful loading.
5. The editor updates the overlay document in a transaction. It compares the prior version with `editVersion`, stores updated stem, existing choice slots, selected full correct answer, explanation and version, and can resolve a linked report in the same transaction. It reloads the local index. Other learners get the changes on connected reload. There is no live push to an already open quiz and no automatic write-back into the book source, GitHub or the distributed bytes.
6. The delta query uses `updatedAt >= edit_watermark` in milliseconds. It can reread the newest change. A compensating edit with a later version is the safe normal rollback. Deleting a patch does not undo values already merged into local storage. Before changing base data, review old patches, update the managed edition marker consistently, reset the overlay watermark on reinstall, and test upgrades. The row marker `clinical-review-1` has a different purpose.

### Firestore contract at the pinned commit

| Document or collection | Access and purpose |
|---|---|
| `admin_users/{uid}` | A user can read their own role record. Client writes are denied. Trusted operators provision it. Any existing record grants admin privileges. |
| `mcq_volumes/_portal/access/{uid}` | User can get their own document. Admins list/write. Fields include `approved` boolean and `changedAt`. Student self-approval is denied. A grant switch cannot remove an admin role. |
| `mcq_volumes/_portal/edits/{encodedId}` | Admin writes, authorized readers. Document key is base64url of UTF-8 JSON `[volumeId,id]` using the app's Dart implementation. Preserve padding. Contains `volume`, `id`, `version`, `patch` including `editVersion`, and `updatedAt`. |
| `users/{uid}` | Owner or admin profile read/write. Email, name, phone, legacy status and activity can be client-supplied. Never trust them for role checks. Verify UIDs through Auth before approving. |
| `users/{uid}/revision_backups/{device}` | A small recovery snapshot. The current rules also cover legacy user subcollections. |
| `reported_errors/{id}` | Authenticated creation, report note length below 2,000 characters. Admin read/update/delete. Queue filters `status=pending` and links `bookId` plus `questionId`. Malformed historical reports can be unmatched. |
| `config/api_keys` | All client access denied in source rules. Check the live rules. |
| `config/settings`, `config/db_version`, `library_books/*` | Public reads and admin writes in source. Store no secrets here. The older version flag alone does not replace the protected base edition. |
| `mcq_volumes/{otherBook}/questions/*` | Legacy signed-in read and admin write. Review separately for access by suspended, pending or anonymous accounts. |
| `global_announcements/*` | Signed-in reads and admin writes. Other dashboards may still depend on this path. |

### What the owner can monitor and change

- **Access** lists non-guest profile rows, search by UID or profile email, grant counts, recent library opens by Pakistan date, last open time and approve/suspend controls. These signals come from the client. They cannot establish a tamper-proof login history or current online headcount.
- **MCQs** searches the locally indexed approved bank by source ID, stem, topic or chapter. It edits text, existing options, correct selection and explanation and displays embedded figures. Preserve option labels, especially non-consecutive source letters. New IDs, figure replacement, adding/removing choices, reclassifying topics or restoring held records require an editorial/data change beyond this form.
- **Reports** lists pending submissions and opens matched items for editing and resolution. Unmatched reports need manual identity reconciliation. The console has no comprehensive revision history or one-click undo.
- **Suspension** removes portal access after the client receives the update and blocks future protected downloads. It does not disable the Firebase Auth account, revoke every existing session or erase downloaded data. Disabling accounts or revoking refresh tokens would require a trusted privileged service or console with its own audit and explicit owner scope. Never ship Admin SDK credentials in the PWA.
- **Connectivity** is required for a server-confirmed role and fresh overlays. Current logic can return to the waiting room when a listener becomes cache-only. Do not promise protected offline cold starts. Separate connection errors from suspension in a future release. Owner and faculty must decide whether bounded offline access is compatible with revocation expectations.

## 11. Question bank and clinical history

### Fixed release fingerprint

| File produced by `prepare` | Bytes | SHA-256 |
|---|---:|---|
| `FCPS-reviewed.json` | 22,861,623 | `1eb53af17b7419da5a2ddaa0b183a8fc6fdd8f1405c86bdb93ea029e3164b2df` |
| `baseline.json` | 10,675,455 | `fae9abd6368dace67c09ab85149e6f755049a0a199a63af3975758b5775cef64` |
| `FCPS-corrections.json` | 13,425,108 | `21d43ba718547f16d83c34b280d4ce22c795b00c1fffe96cf8202ff488325b26` |

The baseline comes from a historical hosted export. Obtain a fresh production backup before any migration. The reviewed bank is a JSON object mapping volume keys to row arrays. “Changed” counts distinct records with one or more changed fields. It includes cleanup, explanations, answers and images. It does not count wrong answers alone.

| Exact volume key | Questions | Figure records | Changed |
|---|---:|---:|---:|
| `Comprehensive` | 1,168 | 5 | 7 |
| `brain hall` | 926 | 16 | 293 |
| `bughdad` | 300 | 5 | 11 |
| `cyprian` | 360 | 14 | 24 |
| `hozefa` | 300 | 0 | 2 |
| `james` | 299 | 0 | 0 |
| `lippincott` | 905 | 10 | 884 |
| `mcgraw_hill` | 1,317 | 71 | 86 |
| `rakesh` | 210 | 0 | 4 |
| `ramsey` | 300 | 0 | 1 |
| `benington` | 240 | 3 | 31 |
| **Total** | **6,325** | **124** | **1,343** |

Earlier figure review decoded 85 distinct files. Duplicate-aware practice produced 122 image stations. Several questions use the same graphic. PDF-only explanation artwork and all missing book entries were never guaranteed. Keep data URIs and `figureSource` with the appropriate question.

### Eight owner-approved replacements

Use the complete revised stem, choices, rationale and answer together. Each carries `revision=clinical-review-1`. The code holds older versions out of practice. The earlier README's pending Rakesh note applies to the previous edition. The review CSV includes the rationale and available references.

| Book | Master | Exact ID | Revised key |
|---|---:|---|---|
| Lippincott | 241 | `UIpvmTRrfphbuiCWTcq6` | A |
| Lippincott | 688 | `yP1EKVKzDhTA046iiztx` | D |
| Lippincott | 712 | `dvdGM645ufyBE72BWOR0` | C |
| Cyprian | 137 | `Q137` | D |
| Cyprian | 231 | `Q231` | B |
| Rakesh | 47 | `Q47` | B |
| Rakesh | 58 | `Q58` | D |
| Rakesh | 134 | `Q134` | D |

**Lippincott.** The review mapped all 905 app records to distinct printed questions in the supplied 429-page copy. It retained 902 with editorial repairs and replaced three. The work separated appended choices and neighboring cases, restored shared histories and gestational detail, repaired tables and trimmed unrelated explanation material. All ten existing illustrated records were addressed, masters 118, 141, 163, 180, 181, 183, 429, 508, 568 and 569. Master 688 changed from C to D. Master 712 retains letter C with changed clinical content. Some printed choices are intentionally non-consecutive. There are **97 additional numbered key entries** without separate app records. Reconcile the coverage CSV against the latest export and PDFs before adding IDs.

**Cyprian and McGraw-Hill.** The prior comparison covered 360 Cyprian entries, 14 graphics, transcription/unit and truncated stem repairs, and revised keys. The nine McGraw-Hill rows with masters 543–551 were realigned to paper 1 questions 1–9 and seven keys changed. The 71 illustrated McGraw-Hill questions received key checks. Other book coverage varies. Legacy comparison flagged 537 records, including 477 Lippincott differences, often because it uses old extractions and ignores figures. Investigate against the source before considering a reversal.

### Future reconciliation

For a normal protected deployment, the packaged edition plus overlays is sufficient. There is **no mandatory bulk Firestore import**. For an authorized content migration or fresh edition, first export live volume rows with document IDs, current portal edits including versions/timestamps, pending reports and relevant version config. Retain untouched private backups and a tested rollback procedure. Reconcile the base and overlays separately, so old patches cannot silently override a new base. From the repository root, with a real private base export in `current.json` and a new output path, run:

```powershell
$Current = Join-Path $Run 'current.json'
$CandidateBank = Join-Path $Run 'candidate.json'
Invoke-CheckedCommand python scripts/reconcile_bank.py (Join-Path $Run 'baseline.json') (Join-Path $Run 'FCPS-corrections.json') $Current $CandidateBank
Invoke-CheckedCommand dart scripts/verify_reviewed_bank.dart $CandidateBank
Invoke-CheckedCommand dart scripts/audit_bundle.dart $CandidateBank
```

The reconciler checks the baseline hash, preserves additions, recognizes already-applied changes, and refuses missing or conflicting records. It writes a new file only. Only `image`, `keyPoints` and `examPoints` are eligible removals in that tool. Audit findings require clinician/source review. If changing counts, file length, chunking or revision guards, update the client, handler, packer, tests and version marker in concert. The current packer asserts exactly 11 volumes, 6,325 records and more than 20,000,000 through 24,000,000 bytes. Tests also pin IDs and totals.

The separate November 2026 `scripts/fixes_manifest.json` contains **597 proposals** including 61 deletions and five wipe/reinsert operations. Both `scripts/apply_log_2026-11-26T*.json` files were dry runs with zero executed operations. Do not apply that historical list wholesale or add 597 to 1,343. Avoid root upload/delete utilities, `Run_Hard_Delete.bat`, `hard_delete_users.js`, `generate_database_bundle.js`, privilege scripts and old cache bumpers unless independently reviewed and specifically authorized.

## 12. Test evidence and release checklist

| Evidence | Scope |
|---|---|
| 34 Flutter tests passed on the pinned protected checkout | The ordinary run has 33 tests. Setting `REVIEWED_BANK_PATH` activates the full-bank test, which checks storage, approved answers, figures and mock creation. |
| 4 Node tests passed | Stubbed backend authentication, AI key handling, configured signup behavior and disabled external providers. |
| Private bank verification | 6,325 eligible, 11 volumes, 124 illustrated, zero invalid or held. Original bytes match the six parts. Replaying 1,343 cumulative corrections reproduces the same data structure. These are structural checks. |
| Local Auth and Firestore | The packaged endpoint denied missing and unapproved identity, refused student grant/role/edit writes, allowed an admin and an approved learner, reassembled the exact six-part bank and denied a suspended learner. Guest and password users were denied reads/writes of `config/api_keys`. |
| Temporary Vercel | 31 public files matched locally stored bytes. Anonymous part 0 returned 401, invalid part 7 returned 400, `/database_bundle.json` and `/api/bank/part0` returned 404. No valid production learner or faculty session was used. |
| Earlier phone and tablet checks | The separate private guest build at 390 × 844 and 900 × 1024 loaded all records and scored the eight revised questions 8/8 offline. Earlier tests traversed 122 image stations. Repeat on the actual protected build. |
| Earlier capacity exercise | 800 synthetic accounts with concurrency 20 in a local emulator. Tested a backup read/write and cross-user denial. It did not simulate 800 concurrent production downloads, clinical correctness or a whole exam day. |

### Acceptance sequence before broad rollout

Use two isolated browser profiles or devices. Record only redacted results. For modifying tests use an isolated backend or approved test records. Do not seed production with test content.

- [ ] Verify current team, project IDs, branch, bank hash, rollback target, live rules, separate legacy hosts and permission to distribute. Verify production Vercel access is appropriate for ordinary learners.
- [ ] Signed out or invalid identity cannot download the bank. Pending learner sees the waiting room. Student cannot change their grant, role or edits, or open administration. A profile status change cannot elevate privileges.
- [ ] Owner signs in with Firebase credentials. Settings shows the three-tab console. Verify sample UID against Authentication, approve that controlled account and observe access without a reinstall. A profile should exist for every account that needs to appear in Access.
- [ ] On a clean browser profile an approved learner downloads all six parts automatically. Confirm 11 books, 6,325 available and 124 illustrated before any new holds. No manual JSON upload. Check an image on phone and tablet with tap, zoom and rotation. Reopen the app and check that unchanged bank bytes are reused.
- [ ] Play all eight revised questions. Verify unique scoring, explanations and option labels. Check a timed mock, a skipped item, resume after an interruption, weak-topic drill, recommended chapter, confidence, bookmark, text scaling, dark mode and backup recovery.
- [ ] Submit a report, link it to the correct volume and document and edit on isolated staging. Ensure a stale concurrent save fails, the report resolves with the successful transaction, and a second client receives the correction after refresh. Check that an incompatible draft is not scored against changed options. Restore the intended content.
- [ ] Suspend the learner during an active session and verify the app closes protected views and new requests fail. Verify admin removal separately with a secondary controlled test admin and preserve the owner's access. Test sign-out and account switching on a shared device.
- [ ] Test installed Android Chrome, iPhone Safari, iPad and Android tablet where available. Include small 320–390 px widths, landscape, 200% text, slow or interrupted mobile networks, full browser restart, low storage, update with an existing cache, and reconnection after a failed part. Record the protected offline limitation explicitly.
- [ ] Check production metrics after a small cohort. Verify key revocation, costs, transfer, privacy and support contact before expanding enrollment.

## 13. Performance and the 500–800 learner goal

The design avoids a Firestore fetch per question. Questions, search, grading and detailed attempts are local. This reduces traffic, but the protected edition adds authorization and synchronization costs.

| Planning input | 500 learners | 800 learners |
|---|---:|---:|
| First installs of the raw 22,861,623-byte bank | 11.43 GB | 18.29 GB |
| Serverless requests for one cold bank each | 3,000 | 4,800 |
| Normal backup attempt budget per day, one device each | 3,000 | 4,800 |
| Additional activity writes at one successful load each | 500 | 800 |

These are estimates in decimal units. Actual transfer depends on compression, retry rate, reinstallations and caches. The app shell and functions, lookup traffic, rule-dependent reads, admin listeners, reports, user registrations, overlays, multi-device use and backups need separate measurement. Vercel handles protected bank traffic. Firestore and Auth are still metered by Firebase. Check the actual plans and permitted use with [Firestore quotas](https://firebase.google.com/docs/firestore/quotas), [Firebase Auth limits](https://firebase.google.com/docs/auth/limits) and [Vercel limits](https://vercel.com/docs/limits). A free-tier guarantee would require live measurements.

- Instrument first usable question, bank load time, failed parts, browser memory, 401/403/429/5xx rates, grant-to-access latency, rule-denied requests and backup failures without logging student answers or tokens.
- Each initial bank load uses six identity lookups and ordinarily six grant reads, with possible fallback role reads and rules costs. The Access tab currently subscribes to complete users and grants collections and filters locally. Repeated admin opens can dominate reads. Add pagination, bounded queries, indexed lookup and refreshable aggregates before frequent monitoring.
- Avoid fan-out writes on every answer. Test representative concurrency in an approved staging environment. Start with faculty and a small cohort, then expand while checking dashboards. Keep rollback and a support channel available. Do not auto-upgrade the plan.

## 14. Immediate follow-ups and development priorities

**Before release**

1. Review credential rotation and ensure the locally managed Gemini/Vertex keys have been secured. Verify revocation in the issuing account, inspect usage and billing, rotate where still required, remove hardcoding and scan local files and public Git history privately for other reused material. The Firebase web key identifies a client. It is separate from a private Gemini key or service account. Never log secret contents.
2. Check the actual deployed `config/api_keys` rule. The source version denies client access. Confirm legacy builds no longer depend on readable secrets and move any remaining server secrets to managed storage. Review legacy downloads at the Firebase Hosting site, `storage.rules` for `public/database_bundle.json`, non-portal Firestore books and existing book sources in the public GitHub repo. Some paths still allow all authenticated users, including guests. Plan compatibility changes and rights review before closing or removing anything. The Vercel route alone cannot secure those copies.
3. Verify production admin membership, account recovery, live rules, current learner eligibility, ownership of Vercel, distribution rights and review of medical material by qualified faculty. Confirm any sensitive production change against the current owner instructions.

**First engineering changes after the release baseline**

- Improve the login/waiting-room experience. Explain pending approval, suspension, lost connection, stale access and failed downloads separately. Provide retry and progress. Remove any protected-mode hint telling learners to import JSON manually. Handle an Auth account that exists with a missing profile after registration fails. Require verified identities for approval and monitor policy with trustworthy audit records.
- Make correction history durable. Preserve prior and new values, editor UID, server timestamp, reason, reference, review status and rollback. Add a second reviewer for high-impact clinical changes, an unmatched-report resolution flow and a controlled path for replacing figures, adding options or withdrawing outdated items. Protect rollback against stale writers. Restrict edit payloads and write shapes in rules.
- Have faculty validate topic tagging, duplicate groups, chapter suggestions and mocks against current Pakistan guidance. Prioritize unanswered reports and Lippincott coverage. Keep the source edition and page mapping. Plan licensed new records separately from corrections.
- Make the bank release identifier and digest part of a versioned manifest. Ensure browser-side validation and atomic upgrades, an explicit failure/retry strategy and cache isolation on shared devices. Test whether one invalid overlay can prevent loading. Decide a policy for offline access and sign-out retention before promising it.
- Reduce admin listener cost, verify tablet layouts for the new console, add protected end-to-end tests for a true staging backend, and design a private deployment workflow only once branch policy, required reviewers, protected storage and secret scope are agreed. Keep reviewed datasets out of public artifacts.
- After changes, create a review branch from the current verified application lineage and submit a focused PR. Reconcile `main`'s separate workflow commit and update any hardcoded checkout refs before switching CI or production to main. Do not force-push, overwrite a newer deployment, or assume the old handover docs describe today's code.

**Optional backend integrations**

`functions/index.js` uses Node 22. The `explainQuestion` callable requires auth, `ENABLE_AI_TUTOR=true` and Secret Manager `GEMINI_API_KEY`. The `sendRegistrationEmail` Firestore creation trigger expects `ENABLE_REGISTRATION_EMAIL=true` and secret `EMAILJS_CONFIG` with `serviceId`, `templateId`, `publicKey`, `privateKey` and `adminEmail`. It checks Auth and records a registration event to avoid duplicate delivery. It uses the creation profile status and does not implement a later portal-approval email. Review anonymous access, quotas, abuse protection, user consent, billing, retries and templates before activation. The current core study flow can remain independent of these services.

## 15. Troubleshooting, rollback and completion

| Symptom | First checks |
|---|---|
| Only two questions, or a guest button | Confirm the release SHA, host, `PROTECTED_BANK=true`, compiled output and the server endpoint. Check if an older service worker still controls the tab. Use a fresh browser profile before deleting data. |
| Account pending after approval | Confirm UID, Firebase project, exact `_portal/access` document and boolean type, Firestore read permissions, listener connectivity and pending local writes. Check whether only the legacy profile was updated. |
| No admin console | Check exact Firebase UID, server-readable `admin_users/{uid}` existence, fresh Settings view, Auth provider and app build. Local profile flags never grant this role. |
| HTTP 400 / 401 / 403 | Check GET part 0–5, valid ID token, project alignment, identity API restrictions, disabled/anonymous identity, approved grant, role and actual rules. A failure to read the grant can also look like denial. Never print tokens. |
| API 404, HTML or 503 | Check project linking, `--prebuilt`, route and hidden function metadata. Confirm all six files are in the server directory and inspect redacted runtime logs. Rule out an edge login redirect. |
| Bank installed but edits missing | Compare exact volume and ID, version, edit eligibility, server timestamp and watermark. Test a connected reload. Check both cached and clean browsers. Do not delete overlays as an undo strategy. |
| Smoke hash mismatch | Check Vercel protection, HTML injection, redirects or newer build. Use the exact checker only against the supplied edition. Investigate before promoting. |

**Rollback procedure**

1. If the candidate is still unpromoted, leave the current aliases unchanged. Retain the failed ID and diagnostic evidence privately.
2. After promotion, from the linked upload directory, inspect the previously recorded working deployment. Use `vercel rollback <previous-deployment-id-or-url> --scope <verified-team>` where supported, or promote the previously tested known-good deployment under the owner's rollback plan. If there is no previous release, restrict new access and keep the pilot paused. Verify the resulting alias, sign-in and bank access.
3. Roll back Firebase policies separately using a reviewed secure rules snapshot, with the explicit project and rules-only command. Never reinstate a known credential exposure. Recover changed grants from the private backup. Restore assessment content with a new compensating version. Vercel rollback does not restore Firestore or device caches.
4. Recheck a clean device and a previously installed PWA after reload. Preserve forensic records without private payloads. Report what was reverted, what remains and how to resume.

**Final response requested from the receiving agent**

Provide the verified production and candidate URLs, deployment IDs, Git SHA and branch, bank hash and counts, deployed rules revision, verified admin route, student approval and suspension results, test evidence, any unverified areas and rollback target. Distinguish a prepared artifact, an uploaded candidate and a promoted production release. List the exact remaining owner action only where required. No tokens, passwords, service-account keys, full UIDs, student details or claim links in public reports.

## Appendix A. GitHub change ledger

The common ancestor is `097df474e9d5f241dbab47f538f14d433189d954`. At the handover, the review branch differs from that ancestor in **63 paths, 7,313 additions and 4,270 deletions**. Relative to the main tree, it differs in 62 paths because both branches already have the workflow. [Compare the branches](https://github.com/Muzzamilketofol/ANESTHESIA-CRASH-COURSE/compare/main...codex/pwa-release-review). Use immutable commit links below for historical evidence.

| Short SHA | Change and purpose |
|---|---|
| `72be857` | Redesigned onboarding, sign-in, study navigation, settings, responsive quiz components, visual assets, typography and PWA shell. Added offline worker creation, caching and bundle checks, source audit/reconciliation scripts, Firebase secret restrictions and server-side integration tests. |
| `f166396` | Introduced staging-only Firebase web configuration validation, synthetic questions and preview instructions. |
| `348836a` | Added pinned GitHub Actions test and optional Firebase staging workflow on the review branch. |
| `c828831` | Mirrored that workflow onto main so manual dispatch works. This is the separate main-only commit. |
| `c898b2e` | Added the local study store, FCPS revision engine, analytics, adaptive recommendations, planner, revised quiz and results flows, recovery, figure handling, safety holds, private import, Spark defaults, capacity tests and documentation. |
| `245916f` | Enabled the eight owner-approved revised questions, added a focused set, tightened eligibility for older versions, and added test data checks. Actual medical content remains in the private edition. |
| `3799dee` | Added protected mode, approval listener, activity timestamps, role-gated console, searchable MCQ editor, report resolution, Firestore grant/edit policy, authenticated Vercel bank serving, packaging, emulator tests and runbook. |

Earlier `AI_AGENT_HANDOVER.md`, `APP_HANDOFF.md` and transferred desktop notes describe historical components. For the protected route, prefer the pinned source, `scripts/vercel/README.md`, the verified release inputs and this handover. `REVISION.md` documents study logic and earlier import mode. `PREVIEW.md` documents synthetic staging. Only the encrypted release and this guide were added to main. The application branch remains pinned as described above.

### File-by-file history

The following ledger is generated from each commit's actual diff. A means added, M means modified, D means deleted and R means renamed. A path can appear in multiple commits. Use `git show <sha> -- <path>` for the patch and `git diff 097df47 3799dee -- <path>` for the net change.

<!-- ledger -->

#### [72be857](https://github.com/Muzzamilketofol/ANESTHESIA-CRASH-COURSE/commit/72be857d04ef2304b8ebb1225790fea02d0238d5) · 35 paths

`72be857d04ef2304b8ebb1225790fea02d0238d5`

```text
M  README.md
A  assets/study-room.webp
M  firebase.json
M  firestore.rules
A  fonts/Inter-OFL.txt
A  fonts/Inter.ttf
M  functions/index.js
M  functions/package-lock.json
M  functions/package.json
A  functions/test/index.test.js
M  lib/cache_service.dart
M  lib/dashboard_screen.dart
M  lib/login_screen.dart
M  lib/main.dart
M  lib/onboarding_screen.dart
M  lib/quiz/ai_tutor_service.dart
M  lib/quiz/quiz_helpers.dart
M  lib/quiz/quiz_widgets.dart
M  lib/quiz_screen.dart
M  lib/settings_screen.dart
A  lib/study_home.dart
A  lib/study_theme.dart
M  pubspec.yaml
A  scripts/audit_bundle.dart
A  scripts/check_offline.cjs
A  scripts/check_rules.cjs
A  scripts/package_web.py
A  scripts/reconcile_bank.py
A  scripts/study-worker.js
A  test/cache_service_test.dart
M  test/quiz_helpers_test.dart
M  test/widget_test.dart
A  web/flutter_bootstrap.js
M  web/index.html
M  web/manifest.json
```

#### [f166396](https://github.com/Muzzamilketofol/ANESTHESIA-CRASH-COURSE/commit/f16639606ee5b1113b0d576b8c7ffa76f74e6b94) · 4 paths

`f16639606ee5b1113b0d576b8c7ffa76f74e6b94`

```text
A  PREVIEW.md
M  lib/main.dart
A  scripts/prepare_preview.py
A  scripts/preview_bank.json
```

#### [348836a](https://github.com/Muzzamilketofol/ANESTHESIA-CRASH-COURSE/commit/348836a07ce18f1ce856de9b7ba1b593f73652b7) · 1 path

`348836a07ce18f1ce856de9b7ba1b593f73652b7`

```text
A  .github/workflows/pwa-test.yml
```

#### [c828831](https://github.com/Muzzamilketofol/ANESTHESIA-CRASH-COURSE/commit/c828831b22b4ee3d78883f4191a2982b1292ef10) · 1 path · main only

`c828831b22b4ee3d78883f4191a2982b1292ef10`

```text
A  .github/workflows/pwa-test.yml
```

#### [c898b2e](https://github.com/Muzzamilketofol/ANESTHESIA-CRASH-COURSE/commit/c898b2e92b3e46a51f4cb7b3dedc5893b19ee810) · 32 paths

`c898b2e92b3e46a51f4cb7b3dedc5893b19ee810`

```text
M  .gitignore
M  README.md
A  REVISION.md
M  functions/index.js
M  functions/test/index.test.js
M  lib/admin_screen.dart
M  lib/analytics_screen.dart
M  lib/cache_service.dart
M  lib/dashboard_screen.dart
A  lib/learning.dart
M  lib/library_config.dart
M  lib/login_screen.dart
M  lib/main.dart
M  lib/must_do_topics_screen.dart
M  lib/notebook_screen.dart
M  lib/planner_screen.dart
A  lib/quiz/bank_requirements.dart
M  lib/quiz/exam_results_screen.dart
M  lib/quiz/quiz_dialogs.dart
M  lib/quiz/quiz_helpers.dart
M  lib/quiz/quiz_widgets.dart
M  lib/quiz_screen.dart
M  lib/settings_screen.dart
M  lib/study_home.dart
A  lib/study_store.dart
M  lib/waiting_room_screen.dart
M  lib/web_downloader.dart
M  scripts/check_offline.cjs
A  scripts/check_revision_capacity.cjs
M  scripts/reconcile_bank.py
A  scripts/verify_reviewed_bank.dart
A  test/learning_test.dart
```

#### [245916f](https://github.com/Muzzamilketofol/ANESTHESIA-CRASH-COURSE/commit/245916fcf3ecf2b4e9a3f373abff957bd2002bcf) · 7 paths

`245916fcf3ecf2b4e9a3f373abff957bd2002bcf`

```text
M  REVISION.md
M  lib/cache_service.dart
M  lib/dashboard_screen.dart
M  lib/quiz/bank_requirements.dart
M  lib/quiz/quiz_helpers.dart
M  test/cache_service_test.dart
M  test/learning_test.dart
```

#### [3799dee](https://github.com/Muzzamilketofol/ANESTHESIA-CRASH-COURSE/commit/3799dee498b969bacbd37fc3870a2d504d110b0f) · 11 paths

`3799dee498b969bacbd37fc3870a2d504d110b0f`

```text
M  firestore.rules
M  lib/cache_service.dart
M  lib/login_screen.dart
M  lib/main.dart
A  lib/portal.dart
A  lib/portal_admin.dart
M  lib/settings_screen.dart
A  scripts/vercel/README.md
A  scripts/vercel/check.cjs
A  scripts/vercel/index.cjs
A  scripts/vercel/pack.py
```
