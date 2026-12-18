const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();
async function run() {
    const snap = await db.collection('library_books').get();
    snap.docs.forEach(doc => {
        let title = doc.data().bookTitle || doc.id;
        if (title.toLowerCase().includes('comprehensive')) {
            console.log(doc.id, '->', doc.data().folder);
        }
    });
}
run().then(() => process.exit(0)).catch(e => { console.error(e); process.exit(1); });
