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
    let batch = db.batch();
    let count = 0;
    
    qs.docs.forEach(d => {
        let cs = d.data().chapterSource;
        if (cs && typeof cs === 'string' && cs.includes('-')) {
            let fixed = cs.replace('-', '').trim();
            batch.update(d.ref, { chapterSource: fixed });
            count++;
        }
    });
    
    if (count > 0) {
        if (count > 500) {
            console.log('Too many for one batch, please chunk');
            process.exit(1);
        }
        await batch.commit();
        console.log('Updated ' + count + ' questions to fix chapterSource names.');
    } else {
        console.log('No questions needed fixing.');
    }
}
run().then(() => process.exit(0)).catch(e => { console.error(e); process.exit(1); });
