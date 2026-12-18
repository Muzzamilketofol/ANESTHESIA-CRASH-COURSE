const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}

const db = admin.firestore();

async function patchAll() {
  const snapshot = await db.collection('mcq_volumes')
                           .doc('Comprehensive')
                           .collection('questions')
                           .get();

  let count = 0;
  // Firestore batches support up to 500 ops
  let batches = [];
  let batch = db.batch();
  let batchCount = 0;

  snapshot.forEach(doc => {
    let data = doc.data();
    let updated = false;
    let updates = {};

    // Fix correctAnswer
    if (!data.correctAnswer && data.answer) {
      updates.correctAnswer = data.answer;
      updated = true;
    }

    // Fix explanation newlines
    if (data.explanation && data.explanation.includes('\\n')) {
      updates.explanation = data.explanation.replace(/\\n/g, '<br>');
      updated = true;
    }

    // Append keyPoints if they exist and are not already in explanation
    let currentExp = updates.explanation || data.explanation || '';
    if (data.keyPoints && Array.isArray(data.keyPoints) && data.keyPoints.length > 0) {
      if (!currentExp.includes('Key Points')) {
        let keyPointsFormatted = '<br><br><b>Key Points:</b><br>';
        data.keyPoints.forEach(kp => {
          keyPointsFormatted += `• ${kp}<br>`;
        });
        updates.explanation = currentExp + keyPointsFormatted;
        updated = true;
      }
    }

    if (updated) {
      batch.update(doc.ref, updates);
      count++;
      batchCount++;
      if (batchCount === 400) {
        batches.push(batch.commit());
        batch = db.batch();
        batchCount = 0;
      }
    }
  });

  if (batchCount > 0) {
    batches.push(batch.commit());
  }

  await Promise.all(batches);

  console.log(`Successfully patched ${count} questions in Comprehensive volume!`);
  process.exit(0);
}

patchAll().catch(console.error);
