const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();

async function run() {
    const qSnap = await db.collection('mcq_volumes').doc('Comprehensive').collection('chapters').doc('Chapter 9').collection('questions').get();
    console.log(`Found ${qSnap.docs.length} questions in Comprehensive Chapter 9`);
    let missingCount = 0;
    for (let doc of qSnap.docs) {
        const data = doc.data();
        let hasOptions = false;
        if (data.options && Array.isArray(data.options) && data.options.length > 0) hasOptions = true;
        for (let k of Object.keys(data)) {
            if (k !== 'options' && (k.toLowerCase().includes('option') || k.toLowerCase() === 'a' || k.toLowerCase() === 'b')) {
                hasOptions = true;
            }
        }
        if (!hasOptions) missingCount++;
    }
    console.log(`Missing options in Comprehensive Chapter 9: ${missingCount}`);
}
run().catch(console.error);
