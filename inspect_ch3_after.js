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
                           .where('chapterSource', '==', '3')
                           .limit(1)
                           .get();
  
  if (!snapshot.empty) {
     const data = snapshot.docs[0].data();
     console.log('Sample question:', data.question);
     console.log('Correct Answer:', data.correctAnswer);
     console.log('Explanation Snippet:', data.explanation.substring(0, 300));
  }
  process.exit(0);
}

inspect().catch(console.error);
