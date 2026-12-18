const admin = require('firebase-admin');
const serviceAccount = require('../serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
}
const db = admin.firestore();

async function fixQuizzes() {
  console.log("Starting script to fix Cyprian and Benington quizzes...");
  
  // 1. Fix Cyprian
  console.log("Fetching Cyprian questions...");
  const cyprianSnap = await db.collection('mcq_volumes').doc('cyprian').collection('questions').get();
  
  let cyprianBatch = db.batch();
  let cyprianCount = 0;
  let cyprianBatches = [];
  
  cyprianSnap.docs.forEach(doc => {
    const q = doc.data();
    let needsUpdate = false;
    const updateData = {};

    if (!q.correctAnswer && q.answer && Array.isArray(q.options)) {
      const letter = q.answer.toLowerCase().trim();
      const map = { 'a': 0, 'b': 1, 'c': 2, 'd': 3, 'e': 4, 'f': 5, 'g': 6 };
      if (map[letter] !== undefined && q.options.length > map[letter]) {
        updateData.correctAnswer = q.options[map[letter]];
        updateData.answer = admin.firestore.FieldValue.delete();
        needsUpdate = true;
      }
    }
    
    if (needsUpdate) {
      cyprianBatch.update(doc.ref, updateData);
      cyprianCount++;
      if (cyprianCount % 400 === 0) {
        cyprianBatches.push(cyprianBatch);
        cyprianBatch = db.batch();
      }
    }
  });
  cyprianBatches.push(cyprianBatch);
  
  for (let b of cyprianBatches) {
      await b.commit();
  }
  console.log(`Successfully fixed ${cyprianCount} questions in Cyprian.`);

  // 2. Fix Benington
  console.log("Fetching Benington questions...");
  const beningtonSnap = await db.collection('mcq_volumes').doc('benington').collection('questions').get();
  
  let beningtonBatch = db.batch();
  let beningtonCount = 0;
  let beningtonBatches = [];

  beningtonSnap.docs.forEach(doc => {
    const q = doc.data();
    let needsUpdate = false;
    const updateData = {};
    let optionsArray = q.options;

    // Fix object options
    if (q.options && !Array.isArray(q.options) && typeof q.options === 'object') {
      const keys = Object.keys(q.options).sort();
      optionsArray = keys.map(k => `${k}. ${q.options[k]}`);
      updateData.options = optionsArray;
      needsUpdate = true;
    }

    // Fix missing correctAnswer
    if (!q.correctAnswer && (q.correct || q.answer) && Array.isArray(optionsArray)) {
      const letterSource = (q.correct || q.answer).toLowerCase().trim();
      const match = optionsArray.find(opt => {
        const lowerOpt = opt.toLowerCase();
        return lowerOpt.startsWith(letterSource + ".") || lowerOpt.startsWith(letterSource + ")") || lowerOpt.startsWith(letterSource + " ");
      });
      
      if (match) {
        updateData.correctAnswer = match;
        if (q.correct) updateData.correct = admin.firestore.FieldValue.delete();
        if (q.answer) updateData.answer = admin.firestore.FieldValue.delete();
        needsUpdate = true;
      } else {
        const map = { 'a': 0, 'b': 1, 'c': 2, 'd': 3, 'e': 4, 'f': 5, 'g': 6 };
        if (map[letterSource] !== undefined && optionsArray.length > map[letterSource]) {
          updateData.correctAnswer = optionsArray[map[letterSource]];
          if (q.correct) updateData.correct = admin.firestore.FieldValue.delete();
          if (q.answer) updateData.answer = admin.firestore.FieldValue.delete();
          needsUpdate = true;
        }
      }
    }

    if (needsUpdate) {
      beningtonBatch.update(doc.ref, updateData);
      beningtonCount++;
      if (beningtonCount % 400 === 0) {
        beningtonBatches.push(beningtonBatch);
        beningtonBatch = db.batch();
      }
    }
  });
  beningtonBatches.push(beningtonBatch);
  
  for (let b of beningtonBatches) {
      await b.commit();
  }
  console.log(`Successfully fixed ${beningtonCount} questions in Benington.`);
  
  process.exit(0);
}

fixQuizzes().catch(console.error);
