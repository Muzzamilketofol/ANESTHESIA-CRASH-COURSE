const admin = require('firebase-admin');
const fs = require('fs');

const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
}
const db = admin.firestore();

function extractQuizData(filePath) {
  try {
    const content = fs.readFileSync(filePath, 'utf8');
    const match = content.match(/const quizData = (\[.*?\]);/s);
    if (match) {
      const data = eval(`(${match[1]})`);
      return data;
    }
  } catch (e) {
    console.error('Error reading/parsing', filePath, e.message);
  }
  return null;
}

const targetFiles = [
  { file: 'F:\\\\Web Apps\\\\web test-project\\\\brian\\\\ch 3 IV pharma - a.html', folder: 'Anesthesia Comprehensive Review', chapter: 'Chapter 3 Pharmacology and Pharmacokinetics of Intravenous Drugs' },
  { file: 'F:\\\\Web Apps\\\\web test-project\\\\brian\\\\ch 3 IV pharma - b.html', folder: 'Anesthesia Comprehensive Review', chapter: 'Chapter 3 Pharmacology and Pharmacokinetics of Intravenous Drugs' },
  { file: 'F:\\\\Web Apps\\\\web test-project\\\\brian\\\\ch 3 IV pharma - c.html', folder: 'Anesthesia Comprehensive Review', chapter: 'Chapter 3 Pharmacology and Pharmacokinetics of Intravenous Drugs' },
  { file: 'F:\\\\Web Apps\\\\web test-project\\\\brian\\\\ch 4 volatile pharma 1.html', folder: 'Anesthesia Comprehensive Review', chapter: 'Chapter 4 Pharmacology and Pharmacokinetics of Volatile Anesthetics 1' },
  { file: 'F:\\\\Web Apps\\\\web test-project\\\\brian\\\\ch 4 volatile pharma 2.html', folder: 'Anesthesia Comprehensive Review', chapter: 'Chapter 4 Pharmacology and Pharmacokinetics of Volatile Anesthetics 2' },
  { file: 'F:\\\\Web Apps\\\\web test-project\\\\brian\\\\ch 9 neuro .html', folder: 'Anesthesia Comprehensive Review', chapter: 'Chapter 9 Neurologic Physiology and Anesthesia' }
];

async function run() {
  const clearedChapters = {};

  for (const target of targetFiles) {
    console.log(`Processing ${target.file} for ${target.folder} -> ${target.chapter}...`);
    const quizData = extractQuizData(target.file);
    if (!quizData) {
      console.error(`Failed to extract data from ${target.file}`);
      continue;
    }

    const collectionRef = db.collection('mcq_volumes').doc(target.folder).collection('questions');
    const chapterKey = `${target.folder}_${target.chapter}`;
    
    if (!clearedChapters[chapterKey]) {
      console.log(`Clearing existing questions for ${target.folder} -> ${target.chapter}...`);
      const existingSnap = await collectionRef.where('chapterSource', '==', target.chapter).get();
      const batch = db.batch();
      existingSnap.docs.forEach(doc => batch.delete(doc.ref));
      await batch.commit();
      clearedChapters[chapterKey] = true;
    }

    let count = 0;
    let batch = db.batch();
    for (const q of quizData) {
      let optionsArray = [];
      let correctAnswerText = q.answer || q.correctAnswer || '';
      
      if (q.options && !Array.isArray(q.options)) {
        for (const [key, value] of Object.entries(q.options)) {
          optionsArray.push({ letter: key, text: value });
          if (key === correctAnswerText || key + ')' === correctAnswerText) {
              correctAnswerText = `${key}) ${value}`;
          } else if (value === correctAnswerText) {
              correctAnswerText = `${key}) ${value}`;
          }
        }
      } else if (Array.isArray(q.options)) {
        let charCode = 65;
        for (const opt of q.options) {
            const letter = String.fromCharCode(charCode++);
            optionsArray.push({ letter: letter, text: opt });
            if (opt === correctAnswerText) {
                correctAnswerText = `${letter}) ${opt}`;
            }
        }
      }

      let explanationText = q.explanation || '';
      if (q.keyPoints && Array.isArray(q.keyPoints)) {
         explanationText += '<br><br>Key Points:<br>' + q.keyPoints.join('<br>');
      }

      const formattedQ = {
        question: q.question || '',
        options: optionsArray,
        correctAnswer: correctAnswerText,
        explanation: explanationText,
        chapterSource: target.chapter,
        masterQuestionNumber: q.questionNumber || count
      };

      const docRef = collectionRef.doc();
      batch.set(docRef, formattedQ);
      count++;
      
      if (count > 0 && count % 400 === 0) {
          await batch.commit();
          batch = db.batch();
      }
    }
    if (count % 400 !== 0) {
        await batch.commit();
    }
    console.log(`Inserted ${count} questions for ${target.folder} -> ${target.chapter}`);
  }
  
  console.log('All done!');
  process.exit(0);
}

run().catch(e => { console.error(e); process.exit(1); });
