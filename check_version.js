const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();
async function run() {
    const doc = await db.collection('config').doc('db_version').get();
    console.log('db_version:', doc.data());
}
run().then(() => process.exit(0)).catch(e => { console.error(e); process.exit(1); });
