# Protected Vercel build

Use the reviewed 6,325-question file outside the checkout. This deployment uses the Firebase web configuration in lib/firebase_options.dart. Enable Email/Password authentication and verify Firestore rules before inviting students. Never publish the input file, the function directory as static content, or a service account key.

From the repository root with Flutter 3.41.9 and a new output directory outside the checkout:

```sh
flutter pub get --enforce-lockfile
flutter test --dart-define=PROTECTED_BANK=true
dart scripts/verify_reviewed_bank.dart "$BANK"
flutter build web --release --no-web-resources-cdn --dart-define=PROTECTED_BANK=true
python3 scripts/package_web.py build/web
python3 scripts/vercel/pack.py "$OUTPUT" "$BANK"
```

Test with fresh Firebase emulators using project demo-anesthesia-release, Firestore port 8912, Auth port 8913, and the repository rules. Run `node scripts/vercel/check.cjs "$OUTPUT" "$BANK"` inside emulators:exec. Deploy only from the output directory with `vercel deploy --prebuilt` after linking the intended project. The separate GitHub PWA test workflow still uses synthetic data.

## Administration

Use a trusted Firebase console to confirm the administrator's Authentication UID and corresponding admin_users/{uid} document. Document existence confers full administrator rights. Never identify admins from email strings or user-editable profiles. Removing a grant does not remove an administrator role.

In Settings → Admin console, verify each UID against Firebase Authentication before approving the account. This build requires an explicit grant in mcq_volumes/_portal/access/{uid} for every non-admin, including existing students. Profile status and legacy premium flags do not grant access. Suspension blocks new protected downloads and the connected app. It cannot revoke copies already saved on devices or disable Firebase Authentication itself. Startup requires an online access check. Counts use client-reported library opens, not verified login logs.

MCQ changes use versioned transactions in mcq_volumes/_portal/edits. The original bank is preserved. Students receive edits on the next connected reload. When replacing the base edition, change managed_release in CacheService and review the patches for compatibility. Do not delete edit documents as a rollback. Publish a compensating correction.

Before rollout, verify with real admin, student and suspended accounts. Check Firebase API restrictions, authorized domains, project rules and access to any older public bundle separately. Vercel deployment does not publish Firestore rules or change Firebase authentication settings.
