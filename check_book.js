const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();
async function run() {
    const doc = await db.collection('library_books').doc('Anesthesia Comprehensive Review MCQs').get();
    console.log('Book data:', doc.data());
}
run().then(() => process.exit(0)).catch(e => { console.error(e); process.exit(1); });
