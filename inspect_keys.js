const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}

const db = admin.firestore();

async function inspect() {
  const snapshot = await db.collection('mcq_volumes')
                           .doc('Anesthesia Comprehensive Review')
                           .collection('questions')
                           .limit(2)
                           .get();

  snapshot.forEach(doc => {
    console.log('ID:', doc.id);
    console.log('Data keys:', Object.keys(doc.data()));
    console.log('Correct Answer:', doc.data().correctAnswer);
    console.log('Answer:', doc.data().answer);
    console.log('-----------------');
  });
  process.exit(0);
}

inspect().catch(console.error);
