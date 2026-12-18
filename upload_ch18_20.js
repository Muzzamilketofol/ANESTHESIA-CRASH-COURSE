const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();
const fs = require('fs');

async function run() {
    const questions = JSON.parse(fs.readFileSync('ch18_21_parsed.json', 'utf-8'));
    const collectionRef = db.collection('mcq_volumes').doc('Anesthesia Comprehensive Review MCQs').collection('questions');
    
    let batch = db.batch();
    let count = 0;
    
    for (let q of questions) {
        if (q.chapterSource === '21') continue;
        let docRef = collectionRef.doc();
        batch.set(docRef, q);
        count++;
        
        if (count % 400 === 0) {
            await batch.commit();
            batch = db.batch();
        }
    }
    
    if (count % 400 !== 0) {
        await batch.commit();
    }
    
    console.log('Successfully uploaded ' + count + ' questions for Chapters 18-20.');
}

run().then(() => process.exit(0)).catch(e => { console.error(e); process.exit(1); });
