const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();
async function run() {
    const snap = await db.collection('mcq_volumes').doc('Comprehensive').collection('questions').where('chapterSource', '==', '12').get();
    console.log('Chapter 12 count in Comprehensive:', snap.size);
}
run().then(() => process.exit(0)).catch(e => { console.error(e); process.exit(1); });
