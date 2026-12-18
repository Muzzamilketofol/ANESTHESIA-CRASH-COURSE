const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();
async function run() {
    const lib = await db.collection('library_books').get();
    lib.docs.forEach(d => {
        console.log(d.id, d.data().chapters);
    });
}
run().then(() => process.exit(0)).catch(e => { console.error(e); process.exit(1); });
