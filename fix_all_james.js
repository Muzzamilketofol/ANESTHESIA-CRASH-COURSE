const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
const db = admin.firestore();
db.settings({ preferRest: true });

async function fixAllJamesAnswers() {
  console.log("Fetching James MCQ...");
  const snap = await db.collection('mcq_volumes').doc('james').collection('questions').get();
  
  let count = 0;
  let batch = db.batch();
  let batchCount = 0;

  for (const doc of snap.docs) {
    const q = doc.data();
    if (!q.correctAnswer && q.options && Array.isArray(q.options)) {
      const correctOpt = q.options.find(o => o.isCorrect === true);
      if (correctOpt) {
        let answerText = correctOpt.text || correctOpt.letter || "";
        if (answerText) {
          batch.update(doc.ref, { correctAnswer: answerText });
          count++;
          batchCount++;
          
          if (batchCount >= 500) {
            await batch.commit();
            console.log(`Committed ${batchCount} updates...`);
            batch = db.batch();
            batchCount = 0;
          }
        }
      }
    }
  }

  if (batchCount > 0) {
    await batch.commit();
  }
  
  console.log(`Successfully fixed ${count} missing correctAnswers in James MCQ.`);
  process.exit(0);
}

fixAllJamesAnswers().catch(console.error);
