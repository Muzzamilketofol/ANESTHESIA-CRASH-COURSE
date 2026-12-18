const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();

async function run() {
    const docRef = db.collection('library_books').doc('Anesthesia Comprehensive Review MCQs');
    const doc = await docRef.get();
    if (doc.exists) {
        let chapters = doc.data().chapters || [];
        for (let c of ['18', '19', '20']) {
            if (!chapters.includes(c)) {
                chapters.push(c);
            }
        }
        await docRef.update({ chapters: chapters });
        console.log('Updated chapters list in library_books: ', chapters);
    }
}

run().then(() => process.exit(0)).catch(e => { console.error(e); process.exit(1); });
