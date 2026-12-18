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
                           .get();
  
  console.log(`Found ${snapshot.size} questions for chapter 3 in Comprehensive.`);
  if (!snapshot.empty) {
     const data = snapshot.docs[0].data();
     console.log('Sample question:', data.question);
  }
  process.exit(0);
}

inspect().catch(console.error);
