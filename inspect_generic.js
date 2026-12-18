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
                           .limit(5)
                           .get();
  
  if (snapshot.empty) {
      console.log("No documents found!");
      process.exit(0);
  }

  snapshot.forEach(doc => {
    const data = doc.data();
    console.log('ID:', doc.id);
    console.log('Chapter:', data.chapterSource);
    console.log('Correct:', data.correctAnswer);
    console.log('Explanation Snippet:', data.explanation ? data.explanation.substring(0, 100) : null);
    console.log('-----------------');
  });
  process.exit(0);
}

inspect().catch(console.error);
