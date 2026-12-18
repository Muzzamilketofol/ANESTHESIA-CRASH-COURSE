const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');

const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
}
const db = admin.firestore();

async function registerBook(jsonFile, folderName, bookTitle, colorHex) {
  console.log(`Reading JSON from ${jsonFile}...`);
  const rawData = fs.readFileSync(jsonFile, 'utf8');
  const questions = JSON.parse(rawData);

  // Extract unique chapters
  const chaptersSet = new Set();
  for (const q of questions) {
    if (q.chapterSource) {
      chaptersSet.add(q.chapterSource);
    }
  }
  const chapters = Array.from(chaptersSet);
  console.log(`Extracted ${chapters.length} unique chapters for ${bookTitle}.`);

  const bookData = {
    folder: folderName,
    colorHex: colorHex,
    chapters: chapters
  };

  console.log(`Setting library_books document for: ${bookTitle}`);
  await db.collection('library_books').doc(bookTitle).set(bookData);
  console.log(`Successfully registered ${bookTitle} in library_books.`);
}

async function run() {
    await registerBook(
        'lippincott_parsed.json', 
        'lippincott', 
        'Lippincott s Anesthesia Review', 
        '#FF5733'
    );
    
    await registerBook(
        'mcgraw_parsed.json', 
        'mcgraw_hill', 
        'McGraw-Hill Specialty Board Review', 
        '#3357FF'
    );
    
    console.log('Incrementing db_version to trigger cache refresh on clients...');
    const dbVersionRef = db.collection('config').doc('db_version');
    await db.runTransaction(async (transaction) => {
        const doc = await transaction.get(dbVersionRef);
        let newVersion = 1;
        if (doc.exists && doc.data().version) {
            newVersion = doc.data().version + 1;
        }
        transaction.set(dbVersionRef, { version: newVersion }, { merge: true });
        console.log(`db_version updated to ${newVersion}`);
    });
}

run().catch(console.error);
