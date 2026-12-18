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
                           .where('chapterSource', '==', 'Chapter 3 Pharmacology and Pharmacokinetics of Intravenous Drugs')
                           .limit(2)
                           .get();
  
  if (snapshot.empty) {
      console.log("No documents found in chapter 3.");
      process.exit(0);
  }

  snapshot.forEach(doc => {
    const data = doc.data();
    console.log('ID:', doc.id);
    console.log('Q:', data.question);
    console.log('Correct:', data.correctAnswer);
    console.log('Options:', data.options);
    console.log('Explanation:', data.explanation);
    console.log('-----------------');
  });
  process.exit(0);
}

inspect().catch(console.error);
