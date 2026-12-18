const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();

async function run() {
    const qs = await db.collection('mcq_volumes').doc('Comprehensive').collection('questions').get();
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
        if (count > 400) {
            console.log('Too many for one batch, chunking');
            // simple chunking
            let chunks = [];
            let currentChunk = db.batch();
            let c = 0;
            qs.docs.forEach(d => {
                let cs = d.data().chapterSource;
                if (cs && typeof cs === 'string' && cs.includes('-')) {
                    let fixed = cs.replace('-', '').trim();
                    currentChunk.update(d.ref, { chapterSource: fixed });
                    c++;
                    if (c % 400 === 0) {
                        chunks.push(currentChunk);
                        currentChunk = db.batch();
                    }
                }
            });
            chunks.push(currentChunk);
            for (let chunk of chunks) {
                await chunk.commit();
            }
        } else {
            await batch.commit();
        }
        console.log('Updated ' + count + ' questions to fix chapterSource names in Comprehensive.');
    } else {
        console.log('No questions needed fixing.');
    }
}
run().then(() => process.exit(0)).catch(e => { console.error(e); process.exit(1); });
