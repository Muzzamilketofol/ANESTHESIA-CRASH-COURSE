/**
 * Read-Only Unified MCQ Database Audit Script
 *
 * Scans:
 *   1. Cloud Firestore (`mcq_volumes`, `library_books`, `reported_errors`)
 *   2. Parent directory book folders (per-book JSON files)
 *   3. Root parsed JSON datasets (extracted, lippincott, mcgraw, etc.)
 *
 * Outputs:
 *   - scripts/audit_report.json
 *   - scripts/audit_summary.md
 *
 * Usage:
 *   node scripts/audit_database.js
 */

const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');

const ROOT_DIR = path.resolve(__dirname, '..');
const PARENT_DIR = path.resolve(ROOT_DIR, '..');
const SERVICE_ACCOUNT_PATH = path.join(PARENT_DIR, 'serviceAccountKey.json');

if (!fs.existsSync(SERVICE_ACCOUNT_PATH)) {
  console.error(`Missing serviceAccountKey.json at ${SERVICE_ACCOUNT_PATH}`);
  process.exit(1);
}

const serviceAccount = require(SERVICE_ACCOUNT_PATH);
if (!admin.apps.length) {
  admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
}
const db = admin.firestore();
db.settings({ preferRest: true });

const BOOK_FOLDERS = [
  'benington',
  'brain hall',
  'bughdad',
  'Comprehensive',
  'cyprian',
  'hozefa',
  'james',
  'rakesh',
  'ramsey',
];

const ROOT_JSON_FILES = [
  'extracted_questions.json',
  'lippincott_parsed.json',
  'mcgraw_parsed.json',
  'ch12_parsed.json',
  'ch18_21_parsed.json',
  'missing_chapters_ready.json',
];

function normalizeStem(text) {
  return String(text || '')
    .toLowerCase()
    .replace(/<[^>]*>/g, ' ')
    .replace(/^(?:q?\d+[\.\):]?\s+|a\d+\s+)/i, '')
    .replace(/[^a-z0-9]/g, '');
}

function normalizeChapter(ch) {
  return String(ch || '')
    .toLowerCase()
    .trim()
    .replace(/^chapter\s*0?/i, '')
    .trim();
}

// Exact mirror of QuizHelpers.extractOptions
function extractOptions(currentQ) {
  const options = [];
  const lowerKeysMap = {};
  for (const [key, value] of Object.entries(currentQ)) {
    lowerKeysMap[key.toLowerCase().replace(/[\s_]+/g, '')] = value;
  }

  const rawOptions = lowerKeysMap['options'] !== undefined ? lowerKeysMap['options'] : currentQ.options;

  if (Array.isArray(rawOptions)) {
    for (const e of rawOptions) {
      if (e && typeof e === 'object') {
        if (e.text !== undefined && e.text !== null) {
          const letterPrefix =
            e.letter !== undefined && e.letter !== null
              ? `${String(e.letter).trim().toUpperCase()}) `
              : '';
          options.push(`${letterPrefix}${String(e.text).trim()}`);
        } else {
          let longestString = '';
          for (const val of Object.values(e)) {
            if (String(val).trim().length > longestString.length) {
              longestString = String(val).trim();
            }
          }
          options.push(longestString);
        }
      } else if (e !== undefined && e !== null) {
        options.push(String(e).trim());
      }
    }
  } else if (rawOptions && typeof rawOptions === 'object') {
    const sortedKeys = Object.keys(rawOptions).sort();
    for (const key of sortedKeys) {
      options.push(`${key.toUpperCase()}) ${String(rawOptions[key]).trim()}`);
    }
  } else if (typeof rawOptions === 'string') {
    if (/[A-E][\)\.]/.test(rawOptions)) {
      const parts = rawOptions.split(/(?=[A-E][\)\.])/).map((s) => s.trim()).filter(Boolean);
      options.push(...parts);
    } else {
      const parts = rawOptions.split('\n').map((s) => s.trim()).filter(Boolean);
      options.push(...parts);
    }
  }

  if (options.length === 0) {
    for (const k of ['a', 'b', 'c', 'd', 'e']) {
      const val =
        lowerKeysMap[`option${k}`] ??
        lowerKeysMap[`opt${k}`] ??
        lowerKeysMap[`choice${k}`] ??
        lowerKeysMap[k];
      if (val !== undefined && val !== null && String(val).trim().length > 0) {
        options.push(String(val).trim());
      }
    }
    if (options.length === 0) {
      for (const k of ['1', '2', '3', '4', '5']) {
        const val = lowerKeysMap[`option${k}`] ?? lowerKeysMap[`choice${k}`] ?? lowerKeysMap[k];
        if (val !== undefined && val !== null && String(val).trim().length > 0) {
          options.push(String(val).trim());
        }
      }
    }
    if (options.length === 0 && Array.isArray(lowerKeysMap['choices'])) {
      for (const c of lowerKeysMap['choices']) {
        options.push(String(c).trim());
      }
    }
  }

  return options;
}

// Exact mirror of QuizHelpers.getFullCorrectAnswer (plus method metadata)
function resolveCorrectAnswer(q, options) {
  if (Array.isArray(q.options)) {
    for (const e of q.options) {
      if (e && typeof e === 'object' && String(e.isCorrect) === 'true' && e.text != null) {
        const lp = e.letter != null ? `${String(e.letter).trim().toUpperCase()}) ` : '';
        return { resolved: `${lp}${String(e.text).trim()}`, method: 'isCorrect', raw: e.text };
      }
    }
  }

  const lowerKeysMap = {};
  for (const [key, value] of Object.entries(q)) {
    lowerKeysMap[key.toLowerCase().replace(/[\s_]+/g, '')] = value;
  }

  const rawAnswer =
    lowerKeysMap['correctanswer'] ??
    lowerKeysMap['answer'] ??
    lowerKeysMap['correct'];

  if (rawAnswer === undefined || rawAnswer === null || !String(rawAnswer).trim()) {
    return { resolved: 'Unknown', method: 'MISSING', raw: null };
  }

  const cleanAnswer = String(rawAnswer).trim().toLowerCase();

  for (const opt of options) {
    if (opt.toLowerCase().trim() === cleanAnswer) {
      return { resolved: opt, method: 'EXACT', raw: String(rawAnswer) };
    }
  }

  if (/^\d+$/.test(cleanAnswer)) {
    const idx = parseInt(cleanAnswer, 10);
    if (idx >= 0 && idx < options.length) {
      return { resolved: options[idx], method: 'NUMERIC_INDEX', raw: String(rawAnswer) };
    }
  }

  let letter = '';
  if (cleanAnswer.length === 1 && /[a-e]/.test(cleanAnswer)) {
    letter = cleanAnswer;
  } else if (cleanAnswer.length === 2 && /^[a-e][\.\)]$/.test(cleanAnswer)) {
    letter = cleanAnswer[0];
  } else {
    const m = cleanAnswer.match(/(?:option|answer|correct)\s*[:\-]?\s*([a-e])\b/);
    if (m) letter = m[1];
  }

  if (letter) {
    for (const opt of options) {
      const optLow = opt.toLowerCase().trim();
      if (
        optLow.startsWith(`${letter}.`) ||
        optLow.startsWith(`${letter})`) ||
        optLow.startsWith(`${letter} `)
      ) {
        return { resolved: opt, method: 'LETTER_PREFIX', raw: String(rawAnswer) };
      }
    }
    const index = letter.charCodeAt(0) - 97;
    if (index >= 0 && index < options.length) {
      return { resolved: options[index], method: 'LETTER_INDEX', raw: String(rawAnswer) };
    }
  }

  for (const opt of options) {
    const optLow = opt.toLowerCase().trim();
    if (optLow.startsWith(`${cleanAnswer})`) || optLow.startsWith(`${cleanAnswer}.`)) {
      return { resolved: opt, method: 'PREFIX_FALLBACK', raw: String(rawAnswer) };
    }
  }

  return { resolved: String(rawAnswer), method: 'UNMATCHED', raw: String(rawAnswer) };
}

function getResolvedOptionLetter(resolved, options) {
  const idx = options.indexOf(resolved);
  if (idx >= 0) return String.fromCharCode(65 + idx);
  const m = String(resolved || '').trim().match(/^([A-Ea-e])[\.\)\s]/);
  return m ? m[1].toUpperCase() : null;
}

function checkExplanationCueMismatch(q, resolved, options) {
  const resolvedLetter = getResolvedOptionLetter(resolved, options);
  if (!resolvedLetter) return null;

  const text = [
    q.explanation || '',
    q.fullExplanation || '',
    q.correctFeedback || '',
    Array.isArray(q.keyPoints) ? q.keyPoints.join(' ') : (q.keyPoints || ''),
  ].join('\n');

  if (!text.trim()) return null;

  const patterns = [
    /(?:the\s+)?correct\s+(?:answer|option|response)\s+(?:is|:)\s*\(?([A-E])\)?(?:\b|\)|\.|,|\s)/i,
    /(?:answer|ans)\s*(?:is|:)\s*\(?([A-E])\)?(?:\b|\)|\.|,|\s)/i,
    /\boption\s*\(?([A-E])\)?\s+is\s+(?:the\s+)?correct\b/i,
    /\bmost\s+likely\s+diagnosis\s+is\s*\(?([A-E])\)?\b/i,
  ];

  for (const re of patterns) {
    const m = text.match(re);
    if (m) {
      const cueLetter = m[1].toUpperCase();
      if (cueLetter !== resolvedLetter) {
        return {
          resolvedLetter,
          cueLetter,
          cueSnippet: m[0].trim(),
        };
      }
    }
  }
  return null;
}

function loadLocalSourcesIndex() {
  const indexByStem = new Map(); // normStem -> Array<{ source, book, chapter, question, options, correctAnswer, explanation }>
  const diskSummary = {};

  function addItem(item, sourceLabel, book, chapter) {
    const qText = item.question || item.q || '';
    const stem = normalizeStem(qText);
    if (!stem) return;
    const opts = extractOptions(item);
    const caRes = resolveCorrectAnswer(item, opts);
    if (!indexByStem.has(stem)) indexByStem.set(stem, []);
    indexByStem.get(stem).push({
      source: sourceLabel,
      book,
      chapter,
      question: qText,
      options: opts,
      resolvedAnswer: caRes.resolved,
      answerMethod: caRes.method,
      explanation: item.explanation || item.fullExplanation || '',
      keyPoints: item.keyPoints || null,
    });
  }

  for (const folder of BOOK_FOLDERS) {
    const repoFolderPath = path.join(ROOT_DIR, 'source_mcqs', 'book_jsons', folder);
    const folderPath = fs.existsSync(repoFolderPath) ? repoFolderPath : path.join(PARENT_DIR, folder);
    if (!fs.existsSync(folderPath)) continue;
    const files = fs.readdirSync(folderPath).filter((f) => f.toLowerCase().endsWith('.json'));
    diskSummary[folder] = { files: files.length, total: 0, missingAns: 0, missingOpts: 0, unmatchedAns: 0 };

    for (const file of files) {
      const raw = JSON.parse(fs.readFileSync(path.join(folderPath, file), 'utf8'));
      const ch = raw.chapterTitle || file.replace(/\.json$/i, '');
      const qs = Array.isArray(raw.questions) ? raw.questions : (Array.isArray(raw) ? raw : []);
      for (const q of qs) {
        diskSummary[folder].total++;
        const opts = extractOptions(q);
        const ca = resolveCorrectAnswer(q, opts);
        if (opts.length === 0) diskSummary[folder].missingOpts++;
        if (ca.method === 'MISSING') diskSummary[folder].missingAns++;
        if (ca.method === 'UNMATCHED') diskSummary[folder].unmatchedAns++;
        addItem(q, `disk:${folder}/${file}`, folder, ch);
      }
    }
  }

  for (const jf of ROOT_JSON_FILES) {
    const jp = path.join(ROOT_DIR, jf);
    if (!fs.existsSync(jp)) continue;
    const data = JSON.parse(fs.readFileSync(jp, 'utf8'));
    const arr = Array.isArray(data) ? data : (data.questions || []);
    diskSummary[`root:${jf}`] = { files: 1, total: arr.length, missingAns: 0, missingOpts: 0, unmatchedAns: 0 };
    for (const q of arr) {
      const opts = extractOptions(q);
      const ca = resolveCorrectAnswer(q, opts);
      if (opts.length === 0) diskSummary[`root:${jf}`].missingOpts++;
      if (ca.method === 'MISSING') diskSummary[`root:${jf}`].missingAns++;
      if (ca.method === 'UNMATCHED') diskSummary[`root:${jf}`].unmatchedAns++;
      addItem(q, `root:${jf}`, jf, q.chapterSource || '');
    }
  }

  return { indexByStem, diskSummary };
}

async function runAudit() {
  console.log('Loading local JSON sources...');
  const { indexByStem, diskSummary } = loadLocalSourcesIndex();
  console.log(`Indexed ${indexByStem.size} unique question stems from local JSONs.`);

  console.log('Loading Firestore library_books...');
  const libSnap = await db.collection('library_books').get();
  const libraryBooks = {};
  const chaptersByFolder = {};
  for (const doc of libSnap.docs) {
    const d = doc.data();
    const folder = d.folder || doc.id;
    libraryBooks[doc.id] = {
      folder,
      chapters: d.chapters || [],
      isHidden: !!d.isHidden,
    };
    chaptersByFolder[folder] = chaptersByFolder[folder] || [];
    chaptersByFolder[folder].push(...(d.chapters || []));
  }

  console.log('Loading Firestore reported_errors...');
  const repSnap = await db.collection('reported_errors').get();
  const reportedErrors = repSnap.docs.map((d) => ({ id: d.id, ...d.data() }));
  const pendingReports = reportedErrors.filter((r) => r.status === 'pending');

  console.log('Auditing all Firestore mcq_volumes...');
  const volRefs = await db.collection('mcq_volumes').listDocuments();

  const report = {
    generatedAt: new Date().toISOString(),
    diskSummary,
    libraryBooks,
    reportedErrorsSummary: {
      total: reportedErrors.length,
      pending: pendingReports.length,
    },
    volumes: {},
    totals: {
      volumes: volRefs.length,
      questions: 0,
      issues: 0,
      recoverableFromDisk: 0,
    },
  };

  for (const volRef of volRefs) {
    const volId = volRef.id;
    const qSnap = await volRef.collection('questions').get();
    const docs = qSnap.docs.map((d) => ({ id: d.id, data: d.data() }));

    // Sort by masterQuestionNumber where available for swallowed-question neighbor checks
    docs.sort((a, b) => {
      const na = parseInt(a.data.masterQuestionNumber ?? '0', 10) || 0;
      const nb = parseInt(b.data.masterQuestionNumber ?? '0', 10) || 0;
      return na - nb;
    });

    const volReport = {
      totalQuestions: docs.length,
      inLibraryBooks: Object.prototype.hasOwnProperty.call(chaptersByFolder, volId),
      chapters: {},
      issueCounts: {},
      issues: [],
    };

    const seenStems = new Map();
    const validChapters = chaptersByFolder[volId] || [];

    for (let i = 0; i < docs.length; i++) {
      const { id, data } = docs[i];
      const qText = String(data.question ?? data.q ?? '').trim();
      const ch = String(data.chapterSource || 'UNDEFINED').trim();
      const opts = extractOptions(data);
      const caRes = resolveCorrectAnswer(data, opts);
      const normStem = normalizeStem(qText);

      if (!volReport.chapters[ch]) {
        volReport.chapters[ch] = { total: 0, issueQuestions: 0, issuesByType: {} };
      }
      volReport.chapters[ch].total++;
      report.totals.questions++;

      const tags = [];

      if (!qText) tags.push('EMPTY_QUESTION');
      if (opts.length === 0) tags.push('MISSING_OPTIONS');
      else if (opts.length < 3) tags.push('FEW_OPTIONS');

      if (caRes.method === 'MISSING') tags.push('MISSING_ANSWER');
      else if (caRes.method === 'UNMATCHED') tags.push('UNMATCHED_ANSWER');

      if (opts.some((o) => o.toLowerCase().includes('undefined'))) {
        tags.push('UNDEFINED_IN_OPTION');
      }

      // Swallowed question check
      let swallowed = false;
      for (const o of opts) {
        if (o.length > 220 || /\b\d{1,3}\.\s+[A-Z]/.test(o)) {
          swallowed = true;
          break;
        }
      }
      if (!swallowed && i < docs.length - 1) {
        const nextQ = String(docs[i + 1].data.question ?? '').trim();
        if (nextQ.length > 20) {
          const prefix = nextQ.slice(0, 20).trim();
          if (opts.some((o) => o.length > 60 && o.includes(prefix))) {
            swallowed = true;
          }
        }
      }
      if (swallowed) tags.push('SWALLOWED_OPTION');

      // Duplicate check
      if (normStem) {
        if (seenStems.has(normStem)) {
          tags.push('DUPLICATE_QUESTION');
        } else {
          seenStems.set(normStem, id);
        }
      }

      // Chapter mapping check
      if (validChapters.length > 0) {
        const nc = normalizeChapter(ch);
        const mapped = validChapters.some(
          (vc) =>
            String(vc).toLowerCase().trim() === ch.toLowerCase().trim() ||
            normalizeChapter(vc) === nc
        );
        if (!mapped) tags.push('UNMAPPED_CHAPTER');
      }

      // Explanation cue mismatch
      const cueMismatch = checkExplanationCueMismatch(data, caRes.resolved, opts);
      if (cueMismatch) tags.push('EXP_CUE_MISMATCH');

      // Missing image reference
      if (
        /\b(figure|diagram|ecg|tracing|shown below|pictured below|image below|following graph)\b/i.test(
          qText
        ) &&
        !data.image &&
        !data.imageUrl
      ) {
        tags.push('MISSING_IMAGE_REF');
      }

      if (tags.length > 0) {
        volReport.chapters[ch].issueQuestions++;
        report.totals.issues++;

        // Check if local JSONs have a clean match
        let diskMatch = null;
        if (normStem && indexByStem.has(normStem)) {
          const candidates = indexByStem.get(normStem);
          const clean = candidates.find(
            (c) =>
              c.options.length >= 3 &&
              c.answerMethod !== 'MISSING' &&
              c.answerMethod !== 'UNMATCHED'
          );
          if (clean) {
            diskMatch = {
              source: clean.source,
              resolvedAnswer: clean.resolvedAnswer,
              optionsCount: clean.options.length,
            };
            report.totals.recoverableFromDisk++;
          }
        }

        for (const t of tags) {
          volReport.issueCounts[t] = (volReport.issueCounts[t] || 0) + 1;
          volReport.chapters[ch].issuesByType[t] =
            (volReport.chapters[ch].issuesByType[t] || 0) + 1;
        }

        volReport.issues.push({
          docId: id,
          chapterSource: ch,
          masterQuestionNumber: data.masterQuestionNumber ?? null,
          tags,
          questionPreview: qText.slice(0, 140),
          optionsCount: opts.length,
          rawCorrectAnswer: caRes.raw,
          resolvedAnswer: caRes.resolved,
          answerMethod: caRes.method,
          cueMismatch,
          diskMatch,
        });
      }
    }

    report.volumes[volId] = volReport;
    console.log(
      `  [${volId}] ${docs.length} Qs | flagged=${volReport.issues.length} | counts=${JSON.stringify(volReport.issueCounts)}`
    );
  }

  const reportJsonPath = path.join(__dirname, 'audit_report.json');
  fs.writeFileSync(reportJsonPath, JSON.stringify(report, null, 2));

  // Build readable Markdown summary
  const lines = [];
  lines.push('# MCQ Database Audit Summary');
  lines.push('');
  lines.push(`- **Generated:** ${report.generatedAt}`);
  lines.push(`- **Total Volumes in Firestore:** ${report.totals.volumes}`);
  lines.push(`- **Total Questions Scanned:** ${report.totals.questions}`);
  lines.push(`- **Total Flagged Questions:** ${report.totals.issues}`);
  lines.push(`- **Directly Recoverable from Disk JSONs:** ${report.totals.recoverableFromDisk}`);
  lines.push(`- **Pending User Reports:** ${report.reportedErrorsSummary.pending} / ${report.reportedErrorsSummary.total}`);
  lines.push('');
  lines.push('## Volume Breakdown');
  lines.push('');
  lines.push('| Volume | Active in Library | Total Qs | Flagged Qs | Issue Breakdown |');
  lines.push('| :--- | :---: | :---: | :---: | :--- |');

  for (const [volId, vr] of Object.entries(report.volumes)) {
    const breakdown = Object.entries(vr.issueCounts)
      .map(([k, v]) => `${k}: ${v}`)
      .join(', ') || 'Clean';
    lines.push(
      `| \`${volId}\` | ${vr.inLibraryBooks ? 'Yes' : 'No (Orphan/Dup)'} | ${vr.totalQuestions} | ${vr.issues.length} | ${breakdown} |`
    );
  }

  lines.push('');
  lines.push('## Chapter Hotspots (Volumes with Issues)');
  for (const [volId, vr] of Object.entries(report.volumes)) {
    if (vr.issues.length === 0) continue;
    lines.push('');
    lines.push(`### ${volId} (${vr.issues.length} flagged)`);
    for (const [ch, cs] of Object.entries(vr.chapters).sort()) {
      if (cs.issueQuestions === 0) continue;
      const b = Object.entries(cs.issuesByType)
        .map(([k, v]) => `${k}=${v}`)
        .join(', ');
      lines.push(`- **${ch}** (${cs.issueQuestions}/${cs.total}): ${b}`);
    }
  }

  const summaryMdPath = path.join(__dirname, 'audit_summary.md');
  fs.writeFileSync(summaryMdPath, lines.join('\n'));

  console.log(`\nWrote ${reportJsonPath}`);
  console.log(`Wrote ${summaryMdPath}`);
}

runAudit()
  .then(() => process.exit(0))
  .catch((err) => {
    console.error(err);
    process.exit(1);
  });
