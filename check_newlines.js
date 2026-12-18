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
                           .doc('Comprehensive')
                           .collection('questions')
                           .get();
  
  let countWithNewline = 0;
  snapshot.forEach(doc => {
    const data = doc.data();
    if (data.explanation && data.explanation.includes('\\n')) {
       countWithNewline++;
       if (countWithNewline === 1) {
          console.log('Sample explanation with \\n:', data.explanation.substring(0, 200));
       }
    }
  });
  console.log('Total docs with literal \\n:', countWithNewline);
  process.exit(0);
}

inspect().catch(console.error);
