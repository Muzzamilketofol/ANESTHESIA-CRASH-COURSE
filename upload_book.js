const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');

const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
}
const db = admin.firestore();

async function uploadBook(jsonFile, folderName) {
  console.log(`Reading JSON from ${jsonFile}...`);
  const rawData = fs.readFileSync(jsonFile, 'utf8');
  const questions = JSON.parse(rawData);

  console.log(`Loaded ${questions.length} questions. Uploading to folder: ${folderName}`);

  const collectionRef = db.collection('mcq_volumes').doc(folderName).collection('questions');

  let count = 0;
  for (const q of questions) {
    const formattedQ = {
      question: q.question || '',
      options: q.options || [],
      correctAnswer: q.correctAnswer || '',
      explanation: q.explanation || '',
      chapterSource: q.chapterSource || 'Unknown Chapter',
      masterQuestionNumber: count
    };

    await collectionRef.add(formattedQ);
    count++;
    if (count % 50 === 0) {
        console.log(`Uploaded ${count} questions...`);
    }
  }

  console.log(`Successfully uploaded ${count} questions to ${folderName}!`);
}

async function run() {
    const args = process.argv.slice(2);
    if (args.length < 2) {
        console.log("Usage: node upload_book.js <path_to_json> <folder_name_in_firestore>");
        return;
    }
    await uploadBook(args[0], args[1]);
}

run().catch(console.error);
