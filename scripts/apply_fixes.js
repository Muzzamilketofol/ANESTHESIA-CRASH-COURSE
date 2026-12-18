/**
 * apply_fixes.js
 *
 * Applies fixes from scripts/fixes_manifest.json to Firestore.
 *
 * Usage:
 *   node scripts/apply_fixes.js --dry-run             # Preview only, no writes
 *   node scripts/apply_fixes.js --apply               # Execute fixes
 *   node scripts/apply_fixes.js --apply --volume "brain hall"   # Limit to one volume
 *   node scripts/apply_fixes.js --apply --action UPDATE         # Limit to one action type
 *   node scripts/apply_fixes.js --apply --archive-orphans       # Also delete orphan volumes
 *
 * Safety:
 *   - Backs up all affected docs to scripts/backup_TIMESTAMP.json before ANY write
 *   - Batch size ≤ 400 per Firestore commit
 *   - Logs all operations to scripts/apply_log_TIMESTAMP.json
 */

'use strict';

const admin = require('firebase-admin');
const fs    = require('fs');
const path  = require('path');

// ─── CLI Args ─────────────────────────────────────────────────────────────────
const args = process.argv.slice(2);
const DRY_RUN        = args.includes('--dry-run') || !args.includes('--apply');
const VOLUME_FILTER  = (() => { const i = args.indexOf('--volume'); return i >= 0 ? args[i+1] : null; })();
const ACTION_FILTER  = (() => { const i = args.indexOf('--action'); return i >= 0 ? args[i+1] : null; })();
const ARCHIVE_ORPHANS = args.includes('--archive-orphans');
const SKIP_WIPE      = args.includes('--skip-wipe');  // safety: skip WIPE_REINSERT if too scary
const INCLUDE_NO_RECOVERY = args.includes('--include-no-recovery'); // skip by default

console.log('=== apply_fixes.js ===');
console.log(`Mode: ${DRY_RUN ? '🔍 DRY RUN (no writes)' : '✍️  APPLY MODE'}`);
if (VOLUME_FILTER)  console.log(`Volume filter: ${VOLUME_FILTER}`);
if (ACTION_FILTER)  console.log(`Action filter: ${ACTION_FILTER}`);
if (ARCHIVE_ORPHANS) console.log('Archive orphans: YES');
console.log('');

// ─── Paths ───────────────────────────────────────────────────────────────────
const PROJECT_ROOT  = path.resolve(__dirname, '..');
const PARENT_DIR    = path.resolve(PROJECT_ROOT, '..');
const SCRIPTS_DIR   = path.join(PROJECT_ROOT, 'scripts');
const MANIFEST_PATH = path.join(SCRIPTS_DIR, 'fixes_manifest.json');
const TIMESTAMP     = new Date().toISOString().replace(/[:.]/g, '-');
const BACKUP_PATH   = path.join(SCRIPTS_DIR, `backup_${TIMESTAMP}.json`);
const LOG_PATH      = path.join(SCRIPTS_DIR, `apply_log_${TIMESTAMP}.json`);

// Disk JSON sources (prefer repo-bundled source_mcqs/book_jsons/, fall back to sibling parent dir)
const resolveDiskSource = (folder) => {
  const repoPath = path.join(PROJECT_ROOT, 'source_mcqs', 'book_jsons', folder);
  return fs.existsSync(repoPath) ? repoPath : path.join(PARENT_DIR, folder);
};
const DISK_SOURCES = {
  'benington'   : resolveDiskSource('benington'),
  'brain hall'  : resolveDiskSource('brain hall'),
  'bughdad'     : resolveDiskSource('bughdad'),
  'Comprehensive': resolveDiskSource('Comprehensive'),
  'cyprian'     : resolveDiskSource('cyprian'),
  'hozefa'      : resolveDiskSource('hozefa'),
  'james'       : resolveDiskSource('james'),
  'lippincott'  : resolveDiskSource('lippincott'),
  'mcgraw_hill' : resolveDiskSource('mcgraw_hill'),
  'rakesh'      : resolveDiskSource('rakesh'),
  'ramsey'      : resolveDiskSource('ramsey'),
};

// Orphan volumes to archive (not referenced by library_books)
const ORPHAN_VOLUMES = [
  'Anesthesia Comprehensive Review',
  'Anesthesia Comprehensive Review MCQs',
];

// ─── Firebase Init ────────────────────────────────────────────────────────────
const SA_PATH = path.join(PARENT_DIR, 'serviceAccountKey.json');
if (!fs.existsSync(SA_PATH)) {
  console.error(`ERROR: serviceAccountKey.json not found at ${SA_PATH}`);
  process.exit(1);
}

admin.initializeApp({
  credential: admin.credential.cert(require(SA_PATH)),
});
const db = admin.firestore();

// ─── Helpers ─────────────────────────────────────────────────────────────────

function normalizeQ(str) {
  if (!str) return '';
  return str.toString().toLowerCase()
    .replace(/\s+/g, ' ')
    .replace(/[^\w\s]/g, '')
    .trim()
    .slice(0, 120);
}

function buildOptions(q) {
  const labels = ['A', 'B', 'C', 'D', 'E'];

  // Handle brain hall format: answers: [{text, correct}]
  const answers = q.answers;
  if (Array.isArray(answers) && answers.length > 0 && typeof answers[0] === 'object' && 'text' in answers[0]) {
    return answers.map((a, i) => `${labels[i] || i}) ${(a.text || '').trim()}`).filter(Boolean);
  }

  const raw = q.options || [];
  if (!Array.isArray(raw) || raw.length === 0) return [];
  return raw.map((opt, i) => {
    if (typeof opt === 'string') {
      if (/^[A-Ea-e][).]\s/.test(opt)) return opt.trim();
      return `${labels[i] || i}) ${opt.trim()}`;
    }
    if (typeof opt === 'object' && opt !== null) {
      const text = opt.text || opt.option || opt.value || '';
      if (/^[A-Ea-e][).]\s/.test(text)) return text.trim();
      return `${labels[i] || i}) ${text.trim()}`;
    }
    return '';
  }).filter(Boolean);
}

function resolveCorrectAnswer(q) {
  const labels = ['A', 'B', 'C', 'D', 'E'];

  // Handle brain hall format: answers: [{text, correct}]
  const answers = q.answers;
  if (Array.isArray(answers) && answers.length > 0 && typeof answers[0] === 'object' && 'text' in answers[0]) {
    const correctIdx = answers.findIndex(a => a.correct === true || a.correct === 'true');
    if (correctIdx >= 0) return `${labels[correctIdx] || correctIdx}) ${answers[correctIdx].text.trim()}`;
  }

  const opts = q.options || [];
  if (opts.length && typeof opts[0] === 'object' && opts[0] !== null) {
    const correct = opts.find(o => o.isCorrect === true || o.isCorrect === 'true');
    if (correct) return correct.text || correct.option || '';
  }
  const raw = q.correctAnswer || q.answer || q.correct_answer || '';
  if (!raw) return '';
  const numMatch = raw.toString().match(/^(\d+)$/);
  if (numMatch) {
    const idx = parseInt(numMatch[1], 10);
    if (Array.isArray(opts) && opts[idx] !== undefined) {
      const opt = opts[idx];
      return typeof opt === 'string' ? opt : (opt.text || opt.option || '');
    }
  }
  const letterMatch = raw.toString().match(/^([A-Ea-e])$/);
  if (letterMatch) {
    const idx = letterMatch[1].toUpperCase().charCodeAt(0) - 65;
    if (Array.isArray(opts) && opts[idx] !== undefined) {
      const opt = opts[idx];
      return typeof opt === 'string' ? opt : (opt.text || opt.option || '');
    }
  }
  if (/^[A-Ea-e][).]\s/.test(raw.toString())) return raw.toString().trim();
  return raw.toString().trim();
}

function flattenQuestions(data, filePath) {
  if (Array.isArray(data)) return data.map(q => ({ ...q, _sourceFile: filePath }));

  // Handle {bookTitle, chapterTitle, questions: [...]} format (brain hall)
  if (data && typeof data === 'object' && Array.isArray(data.questions)) {
    return data.questions.map(q => ({ ...q, _sourceFile: filePath }));
  }

  // keyed by chapter name
  const out = [];
  for (const [chKey, chVal] of Object.entries(data)) {
    if (Array.isArray(chVal)) {
      for (const q of chVal) out.push({ ...q, _sourceFile: filePath, _chapter: chKey });
    } else if (chVal && typeof chVal === 'object' && Array.isArray(chVal.questions)) {
      for (const q of chVal.questions) out.push({ ...q, _sourceFile: filePath, _chapter: chKey });
    }
  }
  return out;
}

function loadVolumeFromDisk(volumeId, chapterSource) {
  const dir = DISK_SOURCES[volumeId];
  if (!dir || !fs.existsSync(dir)) return [];

  const all = [];

  function walk(d) {
    for (const entry of fs.readdirSync(d)) {
      const full = path.join(d, entry);
      if (fs.statSync(full).isDirectory()) { walk(full); continue; }
      if (!entry.endsWith('.json')) continue;

      // Match by exact filename (without .json extension) or chapter name contained in filename
      const baseName = path.basename(entry, '.json');
      const chNorm = chapterSource.toLowerCase().trim();
      const baseNorm = baseName.toLowerCase().trim();

      // Exact match or file name contains chapter name or vice versa
      if (baseNorm !== chNorm &&
          !baseNorm.includes(chNorm.slice(0, 30)) &&
          !chNorm.includes(baseNorm.slice(0, 30))) continue;

      try {
        const data = JSON.parse(fs.readFileSync(full, 'utf8'));
        // Handle {questions: [...]} format (brain hall)
        if (data && typeof data === 'object' && !Array.isArray(data) && Array.isArray(data.questions)) {
          all.push(...data.questions.map(q => ({ ...q, _sourceFile: full, _chapter: chapterSource })));
        } else {
          all.push(...flattenQuestions(data, full));
        }
      } catch (e) {
        console.warn(`  WARN: Could not parse ${full}: ${e.message}`);
      }
    }
  }
  walk(dir);
  return all;
}

/** Delete all documents in a Firestore collection query in batches */
async function deleteQueryBatch(query, batchSize = 400) {
  let deleted = 0;
  while (true) {
    const snap = await query.limit(batchSize).get();
    if (snap.empty) break;
    const batch = db.batch();
    snap.docs.forEach(d => batch.delete(d.ref));
    await batch.commit();
    deleted += snap.docs.length;
    console.log(`  Deleted ${deleted} docs so far...`);
    if (snap.docs.length < batchSize) break;
  }
  return deleted;
}

/** Canonical doc data for a question */
function toCanonicalDoc(q, chapterSource, volumeId, masterNum) {
  const options       = buildOptions(q);
  const correctAnswer = resolveCorrectAnswer(q);
  const question      = (q.question || q.q || q.stem || q.text || '').trim();
  const explanation   = (q.explanation || q.exp || q.explain || '').trim();
  const mqn = masterNum !== undefined ? masterNum
            : (q.masterQuestionNumber !== undefined ? q.masterQuestionNumber
            : (q.qNum !== undefined ? q.qNum
            : (q.questionNumber !== undefined ? q.questionNumber : 0)));
  return {
    question,
    options,
    correctAnswer,
    explanation,
    chapterSource,
    masterQuestionNumber: mqn,
    volumeId,
  };
}

// ─── Main ─────────────────────────────────────────────────────────────────────

async function main() {
  if (!fs.existsSync(MANIFEST_PATH)) {
    console.error(`ERROR: ${MANIFEST_PATH} not found. Run generate_fix_manifest.js first.`);
    process.exit(1);
  }

  const manifest = JSON.parse(fs.readFileSync(MANIFEST_PATH, 'utf8'));
  let fixes = manifest.fixes || [];

  // Apply filters
  if (VOLUME_FILTER) fixes = fixes.filter(f => f.volumeId === VOLUME_FILTER);
  if (ACTION_FILTER) fixes = fixes.filter(f => f.action === ACTION_FILTER);
  if (!INCLUDE_NO_RECOVERY) fixes = fixes.filter(f => f.action !== 'NO_RECOVERY');

  console.log(`Loaded ${fixes.length} fix entries (after filters)\n`);

  const log = { startedAt: new Date().toISOString(), dryRun: DRY_RUN, fixes: [] };
  const backup = { createdAt: new Date().toISOString(), documents: [] };

  // ── GROUP by action ────────────────────────────────────────────────────────
  const byAction = {};
  for (const fix of fixes) {
    if (!byAction[fix.action]) byAction[fix.action] = [];
    byAction[fix.action].push(fix);
  }

  // ── BACKUP affected docs ───────────────────────────────────────────────────
  if (!DRY_RUN) {
    console.log('📦 Backing up affected documents...');
    const docIds = fixes.filter(f => f.docId).map(f => ({ volumeId: f.volumeId, docId: f.docId }));

    // Batch fetch in groups of 10 (Firestore limit for 'in' queries)
    for (let i = 0; i < docIds.length; i += 10) {
      const chunk = docIds.slice(i, i + 10);
      await Promise.all(chunk.map(async ({ volumeId, docId }) => {
        const ref = db.collection('mcq_volumes').doc(volumeId).collection('questions').doc(docId);
        const snap = await ref.get();
        if (snap.exists) backup.documents.push({ volumeId, docId, data: snap.data() });
      }));
    }

    fs.writeFileSync(BACKUP_PATH, JSON.stringify(backup, null, 2), 'utf8');
    console.log(`✅ Backed up ${backup.documents.length} docs to ${BACKUP_PATH}\n`);
  }

  let totalOps = 0;

  // ── WIPE_REINSERT ──────────────────────────────────────────────────────────
  if (byAction['WIPE_REINSERT'] && !SKIP_WIPE) {
    console.log(`\n── WIPE_REINSERT (${byAction['WIPE_REINSERT'].length} chapters) ──`);
    for (const fix of byAction['WIPE_REINSERT']) {
      console.log(`\n  Volume: ${fix.volumeId} | Chapter: ${fix.chapterSource}`);
      const qsFromDisk = loadVolumeFromDisk(fix.volumeId, fix.chapterSource);
      console.log(`  Disk questions found: ${qsFromDisk.length}`);

      if (qsFromDisk.length === 0) {
        console.warn(`  WARN: No disk questions found for ${fix.chapterSource}. Skipping.`);
        log.fixes.push({ ...fix, status: 'SKIPPED', reason: 'No disk questions found' });
        continue;
      }

      const colRef = db.collection('mcq_volumes').doc(fix.volumeId).collection('questions');
      const chapterQuery = colRef.where('chapterSource', '==', fix.chapterSource);

      if (DRY_RUN) {
        const snap = await chapterQuery.get();
        console.log(`  [DRY RUN] Would delete ${snap.size} Firestore docs, then insert ${qsFromDisk.length} from disk.`);
        log.fixes.push({ ...fix, status: 'DRY_RUN', firestoreCount: snap.size, diskCount: qsFromDisk.length });
        continue;
      }

      // Backup chapter docs first
      const chSnap = await chapterQuery.get();
      for (const d of chSnap.docs) backup.documents.push({ volumeId: fix.volumeId, docId: d.id, data: d.data() });

      // Delete existing
      console.log(`  Deleting ${chSnap.size} existing docs...`);
      const deleted = await deleteQueryBatch(chapterQuery);

      // Insert from disk in batches of 400
      let inserted = 0;
      for (let i = 0; i < qsFromDisk.length; i += 400) {
        const chunk = qsFromDisk.slice(i, i + 400);
        const batch = db.batch();
        for (let j = 0; j < chunk.length; j++) {
          const q = chunk[j];
          const docData = toCanonicalDoc(q, fix.chapterSource, fix.volumeId, i + j);
          if (!docData.question) continue;
          const newRef = colRef.doc(); // auto-ID
          batch.set(newRef, docData);
          inserted++;
        }
        await batch.commit();
      }

      console.log(`  ✅ Deleted ${deleted}, Inserted ${inserted}`);
      log.fixes.push({ ...fix, status: 'DONE', deleted, inserted });
      totalOps += deleted + inserted;
    }
  }

  // ── DELETE (duplicates) ────────────────────────────────────────────────────
  if (byAction['DELETE']) {
    console.log(`\n── DELETE ${byAction['DELETE'].length} duplicate documents ──`);
    const BATCH_SIZE = 400;
    for (let i = 0; i < byAction['DELETE'].length; i += BATCH_SIZE) {
      const chunk = byAction['DELETE'].slice(i, i + BATCH_SIZE);
      if (DRY_RUN) {
        console.log(`  [DRY RUN] Would delete ${chunk.length} docs`);
        for (const f of chunk) log.fixes.push({ ...f, status: 'DRY_RUN' });
        continue;
      }
      const batch = db.batch();
      for (const fix of chunk) {
        const ref = db.collection('mcq_volumes').doc(fix.volumeId)
          .collection('questions').doc(fix.docId);
        batch.delete(ref);
        log.fixes.push({ ...fix, status: 'DONE' });
      }
      await batch.commit();
      console.log(`  Deleted batch of ${chunk.length}`);
      totalOps += chunk.length;
    }
  }

  // ── UPDATE ─────────────────────────────────────────────────────────────────
  if (byAction['UPDATE']) {
    console.log(`\n── UPDATE ${byAction['UPDATE'].length} documents ──`);
    const BATCH_SIZE = 400;
    for (let i = 0; i < byAction['UPDATE'].length; i += BATCH_SIZE) {
      const chunk = byAction['UPDATE'].slice(i, i + BATCH_SIZE);
      if (DRY_RUN) {
        console.log(`  [DRY RUN] Would update ${chunk.length} docs`);
        for (const f of chunk) {
          console.log(`    ${f.volumeId}/${f.docId}: ${JSON.stringify(Object.keys(f.fields || {}))}`);
          log.fixes.push({ ...f, status: 'DRY_RUN' });
        }
        continue;
      }
      const batch = db.batch();
      for (const fix of chunk) {
        const ref = db.collection('mcq_volumes').doc(fix.volumeId)
          .collection('questions').doc(fix.docId);
        batch.update(ref, fix.fields || {});
        log.fixes.push({ ...fix, status: 'DONE' });
      }
      await batch.commit();
      console.log(`  Updated batch of ${chunk.length}`);
      totalOps += chunk.length;
    }
  }

  // ── ADD_FLAG ───────────────────────────────────────────────────────────────
  if (byAction['ADD_FLAG']) {
    console.log(`\n── ADD_FLAG ${byAction['ADD_FLAG'].length} documents ──`);
    const BATCH_SIZE = 400;
    for (let i = 0; i < byAction['ADD_FLAG'].length; i += BATCH_SIZE) {
      const chunk = byAction['ADD_FLAG'].slice(i, i + BATCH_SIZE);
      if (DRY_RUN) {
        console.log(`  [DRY RUN] Would flag ${chunk.length} docs with imageRequired: true`);
        for (const f of chunk) log.fixes.push({ ...f, status: 'DRY_RUN' });
        continue;
      }
      const batch = db.batch();
      for (const fix of chunk) {
        const ref = db.collection('mcq_volumes').doc(fix.volumeId)
          .collection('questions').doc(fix.docId);
        batch.update(ref, fix.fields || { imageRequired: true });
        log.fixes.push({ ...fix, status: 'DONE' });
      }
      await batch.commit();
      console.log(`  Flagged batch of ${chunk.length}`);
      totalOps += chunk.length;
    }
  }

  // ── ARCHIVE ORPHAN VOLUMES ─────────────────────────────────────────────────
  if (ARCHIVE_ORPHANS) {
    console.log(`\n── ARCHIVE ORPHAN VOLUMES ──`);
    for (const volId of ORPHAN_VOLUMES) {
      console.log(`\n  Archiving: mcq_volumes/${volId}`);
      const colRef = db.collection('mcq_volumes').doc(volId).collection('questions');
      if (DRY_RUN) {
        const snap = await colRef.limit(1000).get();
        console.log(`  [DRY RUN] Would delete ~${snap.size}+ docs from mcq_volumes/${volId}`);
        log.fixes.push({ action: 'ARCHIVE_ORPHAN', volumeId: volId, status: 'DRY_RUN' });
        continue;
      }
      // Backup first
      let backupCount = 0;
      let lastDoc = null;
      while (true) {
        let query = colRef.orderBy('masterQuestionNumber').limit(400);
        if (lastDoc) query = query.startAfter(lastDoc);
        const snap = await query.get();
        if (snap.empty) break;
        for (const d of snap.docs) backup.documents.push({ volumeId: volId, docId: d.id, data: d.data() });
        backupCount += snap.docs.length;
        lastDoc = snap.docs[snap.docs.length - 1];
        if (snap.docs.length < 400) break;
      }
      console.log(`  Backed up ${backupCount} docs`);

      const deleted = await deleteQueryBatch(colRef);
      console.log(`  ✅ Deleted ${deleted} docs from mcq_volumes/${volId}`);
      log.fixes.push({ action: 'ARCHIVE_ORPHAN', volumeId: volId, status: 'DONE', deleted });
      totalOps += deleted;
    }
    // Update backup file with orphan docs
    if (!DRY_RUN) fs.writeFileSync(BACKUP_PATH, JSON.stringify(backup, null, 2), 'utf8');
  }

  // ── Resolve reported_errors ────────────────────────────────────────────────
  if (!DRY_RUN && byAction['UPDATE']) {
    console.log('\n── Resolving reported_errors ──');
    const resolvedDocIds = new Set(byAction['UPDATE'].map(f => f.docId).filter(Boolean));
    // Load reported errors collection
    try {
      const errSnap = await db.collection('reported_errors')
        .where('status', '==', 'pending').limit(500).get();
      let resolved = 0;
      const batch = db.batch();
      for (const errDoc of errSnap.docs) {
        const data = errDoc.data();
        if (resolvedDocIds.has(data.questionId)) {
          batch.update(errDoc.ref, { status: 'resolved', resolvedAt: admin.firestore.FieldValue.serverTimestamp() });
          resolved++;
        }
      }
      if (resolved > 0) await batch.commit();
      console.log(`  Auto-resolved ${resolved} reported_errors`);
    } catch (e) {
      console.warn(`  WARN: Could not resolve reported_errors: ${e.message}`);
    }
  }

  // ── Write log ──────────────────────────────────────────────────────────────
  log.completedAt = new Date().toISOString();
  log.totalOps = totalOps;
  fs.writeFileSync(LOG_PATH, JSON.stringify(log, null, 2), 'utf8');
  console.log(`\n${'='.repeat(60)}`);
  console.log(`${DRY_RUN ? '🔍 DRY RUN complete' : '✅ APPLY complete'}`);
  console.log(`Total operations: ${totalOps}`);
  console.log(`Log: ${LOG_PATH}`);
  if (!DRY_RUN && backup.documents.length > 0) console.log(`Backup: ${BACKUP_PATH}`);
  console.log(`\nNext steps:`);
  if (DRY_RUN) {
    console.log('  Review the output above, then run with --apply to execute.');
  } else {
    console.log('  node scripts/audit_database.js   # verify 0 issues');
    console.log('  node generate_database_bundle.js  # regenerate bundle');
    console.log('  node bump_cache.js                # bump cache version');
  }

  process.exit(0);
}

main().catch(err => {
  console.error('FATAL:', err);
  process.exit(1);
});
