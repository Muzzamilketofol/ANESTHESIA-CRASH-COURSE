const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();
async function run() {
    const qs = await db.collection('mcq_volumes').doc('Anesthesia Comprehensive Review MCQs').collection('questions').get();
    console.log('Total questions: ' + qs.docs.length);
    let sources = new Set();
    qs.docs.forEach(d => {
        let cs = d.data().chapterSource;
        if (cs) {
            sources.add(cs.toString().trim());
        } else {
            sources.add('UNDEFINED');
        }
    });
    console.log('Distinct chapterSources:', Array.from(sources).sort());
}
run().then(() => process.exit(0)).catch(e => { console.error(e); process.exit(1); });
