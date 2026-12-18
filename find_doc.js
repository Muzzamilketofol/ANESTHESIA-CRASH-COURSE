const admin = require('firebase-admin');

const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();

async function run() {
    let found = 0;
    const volumes = await db.collection('mcq_volumes').get();
    for (let vol of volumes.docs) {
        let qSnap = await db.collection('mcq_volumes').doc(vol.id).collection('questions').get();
        for (let doc of qSnap.docs) {
            let data = doc.data();
            if (data.question && data.question.includes("1° C decrease in body temperature")) {
                console.log(`Found in: ${vol.id}/questions/${doc.id}`);
                console.log(JSON.stringify(data, null, 2));
                found++;
            }
        }
        
        let cSnap = await db.collection('mcq_volumes').doc(vol.id).collection('chapters').get();
        for (let cDoc of cSnap.docs) {
            let cqSnap = await cDoc.ref.collection('questions').get();
            for (let doc of cqSnap.docs) {
                let data = doc.data();
                if (data.question && data.question.includes("1° C decrease in body temperature")) {
                    console.log(`Found in: ${vol.id}/chapters/${cDoc.id}/questions/${doc.id}`);
                    console.log(JSON.stringify(data, null, 2));
                    found++;
                }
            }
        }
    }
    console.log(`Total found: ${found}`);
}
run().catch(console.error);
