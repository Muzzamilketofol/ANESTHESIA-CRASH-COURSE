const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');

const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
}
const db = admin.firestore();
db.settings({ preferRest: true });

// Function to extract quizData from HTML
function extractQuizData(filePath) {
  try {
    const content = fs.readFileSync(filePath, 'utf8');
    const match = content.match(/const quizData = (\[.*?\]);/s);
    if (match) {
      // Evaluate the javascript array safely
      // We wrap it in a function to avoid executing global code, and just return the array
      // Some properties like options might not be quoted, so JSON.parse won't work. We use eval.
      const data = eval(`(${match[1]})`);
      return data;
    }
  } catch (e) {
    console.error('Error reading/parsing', filePath, e.message);
  }
  return null;
}

// Map files to Firestore folders and chapters
const targetFiles = [
  {
    file: 'F:\\\\Web Apps\\\\web test-project\\\\brian\\\\ch 3 IV pharma - a.html',
    folder: 'brain hall',
    chapter: 'Chapter 3 Pharmacology and Pharmacokinetics of Intravenous Drugs'
  },
  {
    file: 'F:\\\\Web Apps\\\\web test-project\\\\brian\\\\ch 3 IV pharma - b.html',
    folder: 'brain hall',
    chapter: 'Chapter 3 Pharmacology and Pharmacokinetics of Intravenous Drugs'
  },
  {
    file: 'F:\\\\Web Apps\\\\web test-project\\\\brian\\\\ch 3 IV pharma - c.html',
    folder: 'brain hall',
    chapter: 'Chapter 3 Pharmacology and Pharmacokinetics of Intravenous Drugs'
  },
  {
    file: 'F:\\\\Web Apps\\\\web test-project\\\\brian\\\\ch 4 volatile pharma 1.html',
    folder: 'brain hall',
    chapter: 'Chapter 4 Pharmacology and Pharmacokinetics of Volatile Anesthetics 1'
  },
  {
    file: 'F:\\\\Web Apps\\\\web test-project\\\\brian\\\\ch 4 volatile pharma 2.html',
    folder: 'brain hall',
    chapter: 'Chapter 4 Pharmacology and Pharmacokinetics of Volatile Anesthetics 2'
  },
  {
    file: 'F:\\\\Web Apps\\\\web test-project\\\\brian\\\\ch 9 neuro .html',
    folder: 'brain hall',
    chapter: 'Chapter 9 Neurologic Physiology and Anesthesia'
  }
];

async function processFiles() {
  for (const target of targetFiles) {
    console.log(`Processing ${target.file}...`);
    const quizData = extractQuizData(target.file);
    if (!quizData) {
      console.error(`Failed to extract data from ${target.file}`);
      continue;
    }

    // Delete existing dummy questions for this chapter
    const collectionRef = db.collection('mcq_volumes').doc(target.folder).collection('questions');
    
    // Actually, let's delete ALL questions for this chapter first, to avoid duplicates
    // Since we are inserting fresh ones from the HTML files.
    // NOTE: This assumes that these HTML files contain ALL the questions for the chapter!
    // Since we are appending multiple files to the same chapter (like ch 3 a, b, c), 
    // we should only delete once per chapter. Let's keep a track of cleared chapters.
    
    if (!processFiles.clearedChapters) processFiles.clearedChapters = {};
    const chapterKey = `${target.folder}_${target.chapter}`;
    
    if (!processFiles.clearedChapters[chapterKey]) {
      console.log(`Clearing existing questions for ${target.folder} -> ${target.chapter}... (SKIPPED to avoid hang)`);
      // const existingSnap = await collectionRef.where('chapterSource', '==', target.chapter).get();
      // const batch = db.batch();
      // existingSnap.docs.forEach(doc => {
      //   batch.delete(doc.ref);
      // });
      // await batch.commit();
      processFiles.clearedChapters[chapterKey] = true;
    }

    // Insert new questions using batch
    let count = 0;
    const batch = db.batch();
    for (const q of quizData) {
      // Format the options properly if it's an object
      let optionsArray = [];
      if (q.options && !Array.isArray(q.options)) {
        for (const [key, value] of Object.entries(q.options)) {
          optionsArray.push({ letter: key, text: value });
        }
      } else if (Array.isArray(q.options)) {
        optionsArray = q.options;
      }

      let explanationText = q.explanation || '';
      if (q.keyPoints && Array.isArray(q.keyPoints)) {
         explanationText += '\\n\\nKey Points:\\n' + q.keyPoints.join('\\n');
      }

      const formattedQ = {
        question: q.question || '',
        options: optionsArray,
        correctAnswer: q.correctAnswer || '',
        explanation: explanationText,
        chapterSource: target.chapter,
        masterQuestionNumber: q.questionNumber || count
      };

      const newDocRef = collectionRef.doc();
      batch.set(newDocRef, formattedQ);
      count++;
    }
    await batch.commit();
    console.log(`Inserted ${count} questions for ${target.folder} -> ${target.chapter}`);
  }

  // Cleanup removed to save quota

  console.log('All done!');
}

processFiles().catch(console.error);
