const admin = require('firebase-admin');
const fs = require('fs');

const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
}
const db = admin.firestore();

const JSON_FILE = './lippincott_parsed.json';
const FOLDER_NAME = 'lippincott'; // This will be the document ID in mcq_volumes

async function uploadLippincott() {
  console.log(`Reading JSON from ${JSON_FILE}...`);
  const rawData = fs.readFileSync(JSON_FILE, 'utf8');
  const questions = JSON.parse(rawData);

  console.log(`Loaded ${questions.length} questions. Uploading to folder: ${FOLDER_NAME}`);

  const collectionRef = db.collection('mcq_volumes').doc(FOLDER_NAME).collection('questions');

  let count = 0;
  for (const q of questions) {
    const formattedQ = {
      question: q.question || '',
      options: q.options || [],
      correctAnswer: q.correctAnswer || '',
      explanation: q.explanation || '',
      chapterSource: q.chapterSource || 'Chapter 1 Perioperative Evaluation and Management',
      masterQuestionNumber: count
    };

    await collectionRef.add(formattedQ);
    count++;
    if (count % 50 === 0) {
        console.log(`Uploaded ${count} questions...`);
    }
  }

  console.log(`Successfully uploaded ${count} questions to ${FOLDER_NAME}!`);
}

uploadLippincott().catch(console.error);
