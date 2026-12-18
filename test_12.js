const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();
async function run() {
    const snap = await db.collection('mcq_volumes').doc('Comprehensive').collection('questions').where('chapterSource', '==', '12').limit(1).get();
    if (!snap.empty) {
        console.log('Found question in chapter 12:', snap.docs[0].data());
    } else {
        console.log('NO questions found for chapter 12!');
    }
}
run().then(() => process.exit(0)).catch(e => { console.error(e); process.exit(1); });
