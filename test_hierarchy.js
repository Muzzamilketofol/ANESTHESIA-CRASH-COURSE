const admin = require('firebase-admin');

const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();

async function run() {
    let vols = await db.collection('mcq_volumes').get();
    console.log(`mcq_volumes has ${vols.docs.length} docs`);
    for (let v of vols.docs) {
        console.log(`- ${v.id}`);
        let qs = await db.collection('mcq_volumes').doc(v.id).collection('questions').get();
        console.log(`  -> questions: ${qs.docs.length} docs`);
    }
}

run().catch(console.error);
