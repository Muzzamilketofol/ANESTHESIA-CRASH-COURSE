const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
const db = admin.firestore();
db.settings({ preferRest: true });

async function fixJamesAnswers() {
  console.log("Fetching James MCQ Chapter A-2...");
  const snap = await db.collection('mcq_volumes').doc('james').collection('questions')
    .where('chapterSource', '==', 'Paper A-2')
    .get();
  
  let count = 0;
  const batch = db.batch();

  snap.docs.forEach(doc => {
    const q = doc.data();
    if (!q.correctAnswer && q.options && Array.isArray(q.options)) {
      const correctOpt = q.options.find(o => o.isCorrect === true);
      if (correctOpt) {
        let answerText = correctOpt.text || correctOpt.letter || "";
        if (answerText) {
          batch.update(doc.ref, { correctAnswer: answerText });
          count++;
        }
      }
    }
  });

  if (count > 0) {
    await batch.commit();
    console.log(`Successfully fixed ${count} missing correctAnswers in James Paper A-2.`);
  } else {
    console.log("No missing correct answers found to fix.");
  }
  process.exit(0);
}

fixJamesAnswers().catch(console.error);
