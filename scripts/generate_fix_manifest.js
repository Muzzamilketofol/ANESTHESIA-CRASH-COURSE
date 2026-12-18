/**
 * generate_fix_manifest.js
 *
 * Reads scripts/audit_report.json + disk JSONs and produces:
 *   scripts/fixes_manifest.json  — machine-readable per-doc fix entries
 *   scripts/fixes_summary.md     — human-readable summary for review
 *
 * Usage:
 *   node scripts/generate_fix_manifest.js
 *
 * No Firestore writes happen here. This script is read-only.
 */

'use strict';

const fs   = require('fs');
const path = require('path');

// ─── Paths ───────────────────────────────────────────────────────────────────
const PROJECT_ROOT  = path.resolve(__dirname, '..');
const PARENT_DIR    = path.resolve(PROJECT_ROOT, '..');
const SCRIPTS_DIR   = path.join(PROJECT_ROOT, 'scripts');
const AUDIT_REPORT  = path.join(SCRIPTS_DIR, 'audit_report.json');
const MANIFEST_OUT  = path.join(SCRIPTS_DIR, 'fixes_manifest.json');
const SUMMARY_OUT   = path.join(SCRIPTS_DIR, 'fixes_summary.md');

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

// Root-level parsed JSONs (live inside the project root)
const ROOT_PARSED = {
  'extracted_questions.json'    : fs.existsSync(path.join(PROJECT_ROOT, 'extracted_questions.json'))
    ? path.join(PROJECT_ROOT, 'extracted_questions.json')
    : path.join(PARENT_DIR, 'extracted_questions.json'),
  'lippincott_parsed.json'      : path.join(PROJECT_ROOT, 'lippincott_parsed.json'),
  'mcgraw_parsed.json'          : path.join(PROJECT_ROOT, 'mcgraw_parsed.json'),
  'ch12_parsed.json'            : path.join(PROJECT_ROOT, 'ch12_parsed.json'),
  'ch18_21_parsed.json'         : path.join(PROJECT_ROOT, 'ch18_21_parsed.json'),
  'missing_chapters_ready.json' : path.join(PROJECT_ROOT, 'missing_chapters_ready.json'),
};

// ─── Helpers ─────────────────────────────────────────────────────────────────

function normalizeQ(str) {
  if (!str) return '';
  return str.toString().toLowerCase()
    .replace(/\s+/g, ' ')
    .replace(/[^\w\s]/g, '')
    .trim()
    .slice(0, 120);
}

/** Normalize an option string to remove leading "A) ", "A. ", "(A) " etc. */
function stripLabel(opt) {
  if (!opt) return '';
  return opt.toString().replace(/^[A-Ea-e][\).]\s*/, '').trim();
}

/** Determine correctAnswer string from a disk question object */
function resolveCorrectAnswer(q) {
  const opts = q.options || [];

  // isCorrect on option objects
  if (opts.length && typeof opts[0] === 'object' && opts[0] !== null) {
    const correct = opts.find(o => o.isCorrect === true || o.isCorrect === 'true');
    if (correct) return correct.text || correct.option || '';
    // If still nothing, check answer field
  }

  const raw = q.correctAnswer || q.answer || q.correct_answer || '';
  if (!raw) return '';

  // Numeric index (0-based)
  const numMatch = raw.toString().match(/^(\d+)$/);
  if (numMatch) {
    const idx = parseInt(numMatch[1], 10);
    if (Array.isArray(opts) && opts[idx] !== undefined) {
      const opt = opts[idx];
      return typeof opt === 'string' ? opt : (opt.text || opt.option || '');
    }
  }

  // Single letter A-E → find matching option
  const letterMatch = raw.toString().match(/^([A-Ea-e])$/);
  if (letterMatch) {
    const idx = letterMatch[1].toUpperCase().charCodeAt(0) - 65;
    if (Array.isArray(opts) && opts[idx] !== undefined) {
      const opt = opts[idx];
      return typeof opt === 'string' ? opt : (opt.text || opt.option || '');
    }
  }

  // If the raw value looks like a full option string starting with letter
  if (/^[A-Ea-e][).]\s/.test(raw.toString())) return raw.toString().trim();

  return raw.toString().trim();
}

/** Build a canonicalized options array (array of strings "A) text") */
function buildOptions(q) {
  const raw = q.options || [];
  if (!Array.isArray(raw) || raw.length === 0) return [];

  const labels = ['A', 'B', 'C', 'D', 'E'];
  return raw.map((opt, i) => {
    if (typeof opt === 'string') {
      // already has label?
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

/** Load all JSON files recursively from a directory */
function loadDirJsons(dir) {
  if (!fs.existsSync(dir)) return [];
  const results = [];
  for (const entry of fs.readdirSync(dir)) {
    const full = path.join(dir, entry);
    if (fs.statSync(full).isDirectory()) {
      results.push(...loadDirJsons(full));
    } else if (entry.endsWith('.json')) {
      try {
        const data = JSON.parse(fs.readFileSync(full, 'utf8'));
        results.push({ file: full, data });
      } catch (e) {
        console.warn(`  WARN: Could not parse ${full}: ${e.message}`);
      }
    }
  }
  return results;
}

/** Build a stem→question lookup from an array of question objects */
function buildStemLookup(questions, filePath) {
  const lookup = new Map();
  for (const q of questions) {
    const stem = normalizeQ(q.question || q.q || q.stem || q.text || '');
    if (!stem) continue;
    if (!lookup.has(stem)) lookup.set(stem, []);
    lookup.get(stem).push({ ...q, _sourceFile: filePath });
  }
  return lookup;
}

/** Flatten questions from a JSON data payload (array or keyed chapters) */
function flattenQuestions(data, filePath) {
  if (Array.isArray(data)) return data.map(q => ({ ...q, _sourceFile: filePath }));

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

// ─── Load everything ─────────────────────────────────────────────────────────

console.log('Loading audit report...');
const auditReport = JSON.parse(fs.readFileSync(AUDIT_REPORT, 'utf8'));

console.log('Loading disk JSONs...');
// Master stem lookup: volumeId → Map(stem → [questions])
const diskLookups = {};

for (const [volumeId, dirPath] of Object.entries(DISK_SOURCES)) {
  const files = loadDirJsons(dirPath);
  const allQ  = [];
  for (const { file, data } of files) {
    allQ.push(...flattenQuestions(data, file));
  }
  diskLookups[volumeId] = buildStemLookup(allQ, dirPath);
  console.log(`  ${volumeId}: ${allQ.length} questions from ${files.length} files`);
}

// Root parsed JSONs
const rootLookups = {};
for (const [name, fpath] of Object.entries(ROOT_PARSED)) {
  if (!fs.existsSync(fpath)) { console.warn(`  WARN: ${fpath} not found`); continue; }
  const data = JSON.parse(fs.readFileSync(fpath, 'utf8'));
  const qs   = flattenQuestions(data, fpath);
  rootLookups[name] = buildStemLookup(qs, fpath);
  console.log(`  ${name}: ${qs.length} questions`);
}

// Combined lookup for cross-volume searches (all disk sources merged)
const globalLookup = new Map();
for (const lk of [...Object.values(diskLookups), ...Object.values(rootLookups)]) {
  for (const [stem, qs] of lk) {
    if (!globalLookup.has(stem)) globalLookup.set(stem, []);
    globalLookup.get(stem).push(...qs);
  }
}
console.log(`Global lookup: ${globalLookup.size} unique stems\n`);

// ─── Generate fix entries ─────────────────────────────────────────────────────

const fixes = [];
const stats = {
  total: 0,
  UPDATE: 0,
  DELETE: 0,
  WIPE_REINSERT: 0,
  ADD_FLAG: 0,
  NEEDS_PDF_REVIEW: 0,
  NO_RECOVERY: 0,
};

// Chapters that need WIPE + REINSERT (too many duplicates + missing answers)
// These are wiped entirely and re-uploaded from disk JSONs
const WIPE_CHAPTERS = new Set([
  'brain hall::Chapter 3 Pharmacology and Pharmacokinetics of Intravenous Drugs',
  'brain hall::Chapter 4 Pharmacology and Pharmacokinetics of Volatile Anesthetics 1',
  'brain hall::Chapter 4 Pharmacology and Pharmacokinetics of Volatile Anesthetics 2',
  'brain hall::Chapter 9 Neurologic Physiology and Anesthesia',
  'brain hall::Chapter 11 Cardiovascular Physiology and Anesthesia',
]);

// Track which doc IDs have already been assigned a wipe action to avoid dupes
const wipeChaptersRecorded = new Set();

function findDiskMatch(stem, volumeId) {
  // Try volume-specific lookup first
  if (diskLookups[volumeId]) {
    const hits = diskLookups[volumeId].get(stem);
    if (hits && hits.length > 0) return hits[0];
  }
  // Try root parsed JSONs (lippincott, mcgraw have clean parsed versions)
  for (const lk of Object.values(rootLookups)) {
    const hits = lk.get(stem);
    if (hits && hits.length > 0) return hits[0];
  }
  // Global fallback
  const globalHits = globalLookup.get(stem);
  if (globalHits && globalHits.length > 0) return globalHits[0];
  return null;
}

for (const [volumeId, volumeData] of Object.entries(auditReport.volumes || {})) {
  const issues = volumeData.issues || [];
  if (issues.length === 0) continue;

  // Check if this volume is in library_books
  const inLibrary = volumeData.inLibraryBooks !== false;

  for (const issue of issues) {
    stats.total++;
    const { docId, chapterSource, masterQuestionNumber, tags, questionPreview, diskMatch, cueMismatch,
            rawCorrectAnswer, resolvedAnswer, optionsCount } = issue;

    const chapterKey = `${volumeId}::${chapterSource}`;
    const stem = normalizeQ(questionPreview);

    // ── 1. WIPE_REINSERT chapters ──────────────────────────────────────────
    if (WIPE_CHAPTERS.has(chapterKey)) {
      if (!wipeChaptersRecorded.has(chapterKey)) {
        wipeChaptersRecorded.add(chapterKey);

        // Find source file for this chapter from disk
        let sourceFile = null;
        if (diskLookups[volumeId]) {
          for (const q of diskLookups[volumeId].values()) {
            const match = q.find(x => normalizeQ(x._chapter || '') === normalizeQ(chapterSource) ||
                                      (x._sourceFile && path.basename(x._sourceFile, '.json').toLowerCase()
                                        .includes(chapterSource.toLowerCase().replace(/chapter \d+/i, '').trim().split(' ')[0].toLowerCase())));
            if (match && match._sourceFile) { sourceFile = match._sourceFile; break; }
          }
        }

        fixes.push({
          action: 'WIPE_REINSERT',
          volumeId,
          chapterSource,
          reason: `Chapter has ${issues.filter(i => i.chapterSource === chapterSource).length} flagged docs with MISSING_ANSWER/MISSING_OPTIONS/DUPLICATE issues. Full wipe + re-upload from disk JSON is cleaner.`,
          diskSourceHint: sourceFile || `See: ${DISK_SOURCES[volumeId]}`,
          inLibrary,
        });
        stats.WIPE_REINSERT++;
      }
      // Skip individual doc fixes for wipe chapters
      continue;
    }

    // ── 2. DUPLICATE_QUESTION → DELETE ────────────────────────────────────
    if (tags.includes('DUPLICATE_QUESTION') && !tags.includes('MISSING_ANSWER') && !tags.includes('MISSING_OPTIONS')) {
      fixes.push({
        action: 'DELETE',
        volumeId,
        docId,
        chapterSource,
        masterQuestionNumber,
        reason: 'Duplicate question (keep the first occurrence, delete this one)',
        inLibrary,
      });
      stats.DELETE++;
      continue;
    }

    // ── 3. MISSING_IMAGE_REF only → ADD_FLAG ──────────────────────────────
    if (tags.length === 1 && tags[0] === 'MISSING_IMAGE_REF') {
      fixes.push({
        action: 'ADD_FLAG',
        volumeId,
        docId,
        chapterSource,
        masterQuestionNumber,
        fields: { imageRequired: true },
        reason: 'Question references a figure/diagram/image but has no image asset. Flagged for future asset addition.',
        inLibrary,
      });
      stats.ADD_FLAG++;
      continue;
    }

    // ── 4. MISSING_IMAGE_REF alongside other tags — handle main issue, also add flag ──

    // ── 5. EXP_CUE_MISMATCH → flag for human review only ─────────────────
    // Most EXP_CUE_MISMATCH are false positives ("most likely diagnosis is a [condition]")
    // Only flag as NEEDS_PDF_REVIEW; do not auto-update correctAnswer.
    if (tags.includes('EXP_CUE_MISMATCH') && cueMismatch) {
      // cueMismatch: { cueLetter, resolvedLetter, cueSnippet }
      const snippet = (cueMismatch.cueSnippet || '').toLowerCase();
      // Skip false positives: "most likely diagnosis is a/an ..." or "ans is a [article]"
      const isFalsePositive = /most likely diagnosis is\s+a[n]?\s/.test(snippet) ||
                              /ans is a[n]?\s+[a-z]/.test(snippet) ||
                              snippet.endsWith(' is a') || snippet.endsWith(' is an');
      if (isFalsePositive) {
        // Not a real mismatch — skip entirely
        continue;
      }
      fixes.push({
        action: 'NEEDS_PDF_REVIEW',
        volumeId,
        docId,
        chapterSource,
        masterQuestionNumber,
        reason: `EXP_CUE_MISMATCH: Explanation cues letter "${cueMismatch.cueLetter}" but stored answer resolves to "${cueMismatch.resolvedLetter}". Snippet: "${cueMismatch.cueSnippet}". Manual verification needed.`,
        currentAnswer: resolvedAnswer,
        cueMismatch,
        requiresHumanReview: true,
        inLibrary,
      });
      stats.NEEDS_PDF_REVIEW++;
      continue;
    }

    // ── 6. UNMATCHED_ANSWER or SWALLOWED_OPTION → try disk recovery ───────
    if (tags.includes('UNMATCHED_ANSWER') || tags.includes('SWALLOWED_OPTION') ||
        tags.includes('MISSING_ANSWER') || tags.includes('MISSING_OPTIONS') ||
        tags.includes('FEW_OPTIONS') || tags.includes('DUPLICATE_QUESTION')) {

      // Try disk match (audit_report already did this for us)
      let recovery = null;
      if (diskMatch && diskMatch.optionsCount >= 2) {
        // We have a confirmed disk match from audit_report
        recovery = diskMatch;
      } else {
        // Try to find it ourselves
        const hit = findDiskMatch(stem, volumeId);
        if (hit) {
          const opts = buildOptions(hit);
          const ans  = resolveCorrectAnswer(hit);
          if (opts.length >= 2 && ans) {
            recovery = {
              source: hit._sourceFile,
              options: opts,
              resolvedAnswer: ans,
              optionsCount: opts.length,
            };
          }
        }
      }

      if (recovery && recovery.optionsCount >= 2) {
        // We can build the full correct payload
        // But we need the actual options array — if diskMatch only has summary, do a fresh lookup
        let diskQ = findDiskMatch(stem, volumeId);
        let proposedOptions  = diskQ ? buildOptions(diskQ) : null;
        let proposedAnswer   = diskQ ? resolveCorrectAnswer(diskQ) : recovery.resolvedAnswer;
        let proposedQuestion = diskQ ? (diskQ.question || diskQ.q || diskQ.stem || '') : null;
        let proposedExplanation = diskQ ? (diskQ.explanation || diskQ.exp || diskQ.explain || '') : null;

        // Validate: answer must be in options
        if (proposedOptions && proposedAnswer) {
          const answerInOptions = proposedOptions.some(o =>
            o === proposedAnswer ||
            o.includes(proposedAnswer) ||
            proposedAnswer.includes(stripLabel(o))
          );

          // If answer not found in options as full string, try to find by letter
          if (!answerInOptions && proposedAnswer) {
            const letterMatch = proposedAnswer.match(/^([A-Ea-e])[).]\s*(.+)/);
            if (letterMatch) {
              const targetLabel = letterMatch[1].toUpperCase();
              const matched = proposedOptions.find(o => o.startsWith(targetLabel + ')') || o.startsWith(targetLabel + '.'));
              if (matched) proposedAnswer = matched;
            }
          }
        }

        const fields = {};
        if (proposedOptions && proposedOptions.length >= 2) fields.options = proposedOptions;
        if (proposedAnswer)   fields.correctAnswer = proposedAnswer;
        if (proposedQuestion) fields.question = proposedQuestion;
        if (proposedExplanation) fields.explanation = proposedExplanation;

        // Also flag image if needed
        if (tags.includes('MISSING_IMAGE_REF')) fields.imageRequired = true;

        // Handle DUPLICATE alongside other issues
        if (tags.includes('DUPLICATE_QUESTION')) {
          // If it's also a duplicate, we need to decide: update or delete?
          // Update the first occurrence, delete the rest
          // audit_report marks one as the "keeper" and others as duplicates
          // We'll UPDATE with best data
        }

        if (Object.keys(fields).length > 0) {
          fixes.push({
            action: 'UPDATE',
            volumeId,
            docId,
            chapterSource,
            masterQuestionNumber,
            fields,
            originalTags: tags,
            reason: `Recovered from disk JSON: ${recovery.source || 'stem match'}`,
            confidence: 'HIGH',
            requiresHumanReview: false,
            inLibrary,
          });
          stats.UPDATE++;
          continue;
        }
      }

      // ── Cyprian Vol1 Paper 6 — no options in source ────────────────────
      if (volumeId === 'cyprian' && chapterSource.includes('Paper 6')) {
        fixes.push({
          action: 'NEEDS_PDF_REVIEW',
          volumeId,
          docId,
          chapterSource,
          masterQuestionNumber,
          reason: 'Cyprian Vol1 Paper6: source book is image-based PDF, options not extractable. Manual review needed with "1a. Answers Cyprian Mendonca Vol 1_024537.pdf".',
          inLibrary,
        });
        stats.NEEDS_PDF_REVIEW++;
        continue;
      }

      // ── benington Paper 2 — missing answers in both Firestore and disk ──
      if (volumeId === 'benington' && chapterSource.includes('Paper 2')) {
        fixes.push({
          action: 'NEEDS_PDF_REVIEW',
          volumeId,
          docId,
          chapterSource,
          masterQuestionNumber,
          reason: 'Benington Practice Paper 2: correctAnswer is empty in both Firestore and disk JSON. Source: "2015 Intensive.Care.Medicine.MCQs Steve Benington.pdf".',
          inLibrary,
        });
        stats.NEEDS_PDF_REVIEW++;
        continue;
      }

      // ── No recovery found ──────────────────────────────────────────────
      fixes.push({
        action: 'NO_RECOVERY',
        volumeId,
        docId,
        chapterSource,
        masterQuestionNumber,
        originalTags: tags,
        reason: `No disk match found for stem. Manual review needed.`,
        questionPreview,
        inLibrary,
      });
      stats.NO_RECOVERY++;
    }
  }
}

// ─── Write output ─────────────────────────────────────────────────────────────

const manifest = {
  generatedAt: new Date().toISOString(),
  stats,
  wipeChapters: Array.from(wipeChaptersRecorded),
  fixes,
};

fs.writeFileSync(MANIFEST_OUT, JSON.stringify(manifest, null, 2), 'utf8');
console.log(`\nWrote ${MANIFEST_OUT}`);

// ─── Summary markdown ──────────────────────────────────────────────────────────

function countBy(arr, key) {
  const m = {};
  for (const x of arr) {
    const v = x[key] || 'unknown';
    m[v] = (m[v] || 0) + 1;
  }
  return m;
}

const byVolume = countBy(fixes, 'volumeId');
const byAction = countBy(fixes, 'action');

let md = `# Fix Manifest Summary
Generated: ${manifest.generatedAt}

## Totals
| Action | Count |
|---|---|
${Object.entries(byAction).map(([k,v]) => `| ${k} | ${v} |`).join('\n')}
| **TOTAL** | **${fixes.length}** |

## By Volume
| Volume | Fixes |
|---|---|
${Object.entries(byVolume).sort((a,b) => b[1]-a[1]).map(([k,v]) => `| ${k} | ${v} |`).join('\n')}

## Chapters to WIPE + REINSERT
${manifest.wipeChapters.length > 0
  ? manifest.wipeChapters.map(c => `- \`${c}\``).join('\n')
  : '_None_'}

## Items Needing PDF Review
${fixes.filter(f => f.action === 'NEEDS_PDF_REVIEW').map(f =>
  `- **${f.volumeId}** / ${f.chapterSource} (doc: ${f.docId || 'chapter-level'})`
).join('\n') || '_None_'}

## Items With No Recovery Found
${fixes.filter(f => f.action === 'NO_RECOVERY').map(f =>
  `- **${f.volumeId}** / ${f.chapterSource} Q#${f.masterQuestionNumber} — "${f.questionPreview?.slice(0,80)}..."`
).join('\n') || '_None_'}

## Human Review Required (EXP_CUE_MISMATCH)
${fixes.filter(f => f.requiresHumanReview).map(f =>
  `- **${f.volumeId}** Q#${f.masterQuestionNumber}: ${f.reason}`
).join('\n') || '_None_'}

---
> Run \`node scripts/apply_fixes.js --dry-run\` to preview changes
> Run \`node scripts/apply_fixes.js --apply\` to execute
`;

fs.writeFileSync(SUMMARY_OUT, md, 'utf8');
console.log(`Wrote ${SUMMARY_OUT}`);
console.log('\nStats:', JSON.stringify(stats, null, 2));
