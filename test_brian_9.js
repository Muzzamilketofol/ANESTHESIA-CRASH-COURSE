const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();

async function run() {
    const qSnap = await db.collection('mcq_volumes').doc('Brian Hall').collection('questions').get();
    let c = 0;
    for (let doc of qSnap.docs) {
        const data = doc.data();
        if (data.chapterSource && data.chapterSource.toString().includes('9')) {
            console.log(JSON.stringify(data, null, 2));
            c++;
            if (c >= 2) break;
        }
    }
}
run().catch(console.error);
