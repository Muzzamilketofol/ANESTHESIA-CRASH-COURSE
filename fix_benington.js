const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
const db = admin.firestore();
db.settings({ preferRest: true });

async function fixBenington() {
  console.log("Fetching bad questions...");
  const snap = await db.collection('mcq_volumes').doc('benington').collection('questions')
    .where('chapterSource', '==', 'Practice Paper 2')
    .get();
  
  const batch = db.batch();
  let count = 0;
  
  const letters = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];
  
  snap.docs.forEach(doc => {
    const q = doc.data();
    let needsUpdate = false;
    let newOptions = [];
    
    // Check if options are an array and contain 'undefined'
    if (q.options && Array.isArray(q.options)) {
      if (q.options.some(o => typeof o === 'string' && o.includes('undefined'))) {
        newOptions = q.options.map((o, idx) => {
          if (typeof o === 'string' && o.includes('undefined)')) {
            return { letter: letters[idx], text: o.replace('undefined)', '').trim() };
          }
          return { letter: letters[idx], text: o };
        });
        needsUpdate = true;
      }
    }
    
    let newCorrectAnswer = q.correctAnswer;
    
    if (needsUpdate) {
      const updateData = { options: newOptions };
      if (!newCorrectAnswer) updateData.correctAnswer = ""; // Leave blank for admin panel to fix if missing
      batch.update(doc.ref, updateData);
      count++;
    }
  });
  
  if (count > 0) {
    await batch.commit();
    console.log(`Successfully fixed ${count} questions in Benington Practice Paper 2.`);
  } else {
    console.log("No bad questions found to fix.");
  }
  process.exit(0);
}

fixBenington().catch(console.error);
