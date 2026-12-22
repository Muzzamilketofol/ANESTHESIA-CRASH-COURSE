# FCPS II revision build

The public workflow packages two sample questions. Use **Settings → Import reviewed bank** to install the private JSON on one device. Extract ZIPs first. A local import replaces the device’s question cache. It does not update Firebase or other users. Older downloads omit corrections, and an import cannot resume a draft if its answer choices or key have changed.

## Approved clinical revisions

**Practice → Revised questions** opens the eight replacements in the approved bank. The app checks the revision on the affected IDs, so older versions stay out of practice. The original IDs remain unchanged. On an existing installation, import the updated JSON and confirm that **Library** shows 6,325 available questions across 11 books. A draft that depends on an older question or answer may need to be restarted.

## How to try it

1. Open **Today**. Choose 5, 15, 30 or 60 minutes, or resume an unfinished set. The pace estimate uses the median of recent per-question times after five attempts.
2. In **Practice**, try timed sets, numerical questions, image stations, high-yield topics and viva prompts. Tap a figure to open it and pinch to zoom. Timed practice uses one minute per question and a fixed deadline. The paper stays hidden from grading until submission. Short banks offer a shorter paper. These are practice settings, without a claim of official CPSP timing, weightings or pass prediction.
3. Use **Progress** after completing a set. Topic ratings use up to 20 distinct first attempts and require 10 questions across two sessions. Two confident mistakes or a rating below 70% can trigger focused practice. A typical drill mixes three mistakes and five unseen items when available. Recall is tracked separately when retried at least 24 hours later. Skips appear in the summary and retry list. Only answered items enter topic ratings.
4. Use **Library** for books, chapters and bookmarks. Search works locally. **Settings** adjusts text size, reports backup state and provides recovery options. **Study planner** uses Pakistan calendar dates and adapts daily review in the final week.

Topic tags supplied by editors override keyword estimates. Suggested chapters favour chapters with missed items and good topic coverage. Faculty should validate topic labels, the practice blueprint, repeated cases and older clinical recommendations before release. Study history uses volume, ID and a content revision. Old cloud results and bookmarks remain available on demand. Legacy unscoped device drafts are not automatically migrated.

## Private bank workflow

Keep the original export, corrected file, PDFs and patch outside Git. Check that your app has distribution rights for all text and figures. Avoid publishing those files through a public preview.

```powershell
python scripts/reconcile_bank.py baseline.json FCPS-corrections.json current.json candidate.json
dart scripts/verify_reviewed_bank.dart candidate.json
dart scripts/audit_bundle.dart candidate.json
```

The first command uses a current admin export. Reconciliation stops on a changed record and preserves new items. Only the obsolete external image field or stale study notes can be removed. Verification checks scoring, IDs, missing figures and review holds. The legacy audit compares older source copies, so investigate differences in the original PDF before considering a reversal. Clearing a hold requires a verified source, a revised row and an update to any corresponding guard in `lib/quiz/quiz_helpers.dart`. Replace an obsolete figure link with a verified embedded PNG or JPEG. Include a stable `figureSource` and increment the row revision after a correction.

## Spark usage and testing

* Answers, unfinished sessions, detailed performance, search and recommendation calculations stay local. There are no Firestore question scans in the study flow. The guest session is device only. Signing out of a guest session can make that progress inaccessible.
* A signed-in device coalesces changes into up to six backup attempts per Pakistan calendar day. One document per device holds bookmarks, schedule, exam date and up to 20 summaries. Detailed attempts are excluded. A pending backup may wait for the next change, app start or manual retry. Clearing browser data can lose local progress. Reset clears the current local profile only.
* At 800 daily learners with one device each, the backup budget allows 4,800 writes per day. Additional devices, signups, manual reports, administration and Firestore listeners consume separate quotas. The device limit assumes normal clients and intact local storage. It is not server-side rate limiting. Monitor actual usage and error rates. See [Firestore quotas](https://firebase.google.com/docs/firestore/quotas) and [Hosting usage](https://firebase.google.com/docs/hosting/usage-quotas-pricing).
* A rough gzip estimate for the emulator web assets and this review bank is 4.94 MB plus 11.36 MB per cold install. At 800 cold installs this is about 13 GB before retries or updates. You can host the PWA on a separate static host with HTTPS and keep Firebase Auth and Firestore. For a separately hosted, authorised download, pass `--dart-define=BANK_URL=https://example.org/database_bundle.json` and configure CORS for the app origin. Do not bake credentials into the URL. Local import avoids serving the bank from Firebase. The Firebase Hosting predeploy check still requires a bank file. Use the sample bank in public previews.
* The study flow does not require paid Cloud Functions, Gemini, custom email or Firebase Storage. Server integrations are opt-in using `ENABLE_AI_TUTOR=true` or `ENABLE_REGISTRATION_EMAIL=true` in a configured Functions environment. Existing deployed services and credentials must be managed separately. The quiz does not invoke AI.

After starting the local emulators as in the README, running `node scripts/check_revision_capacity.cjs` creates 800 synthetic accounts with concurrency 20 on localhost, checks one backup write and read per account and checks cross-account access denial. This tests emulator behaviour only. Run in a disposable emulator without data export.

Set `REVIEWED_BANK_PATH` to a private complete JSON file to exercise the import test in Flutter and the browser. With that variable set, `node scripts/check_offline.cjs` tests offline figures instead of the synthetic quiz. Set `CHECK_ALL_FIGURES=1` to traverse the deduplicated image stations. Keep the local screenshots private. Test standalone iOS and Android installs, address faculty review and resolve pending reports before any production rollout.
