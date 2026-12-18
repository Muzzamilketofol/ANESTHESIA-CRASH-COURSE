const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();

async function run() {
    console.log('--- library_books ---');
    const lib = await db.collection('library_books').doc('Comprehensive').get();
    if(lib.exists) {
       console.log('Chapters configured:', lib.data().chapters);
    } else {
       console.log('Document Comprehensive not found in library_books');
    }

    console.log('\n--- mcq_volumes / Comprehensive / questions ---');
    const qs = await db.collection('mcq_volumes').doc('Comprehensive').collection('questions').get();
    console.log('Total questions found in flat structure: ' + qs.docs.length);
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
