const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
const db = admin.firestore();
db.settings({ preferRest: true });

async function checkJames() {
  console.log("Fetching James MCQ Chapter A-2...");
  const snap = await db.collection('mcq_volumes').doc('james').collection('questions')
    .where('chapterSource', '>=', 'Chapter A-2')
    .where('chapterSource', '<=', 'Chapter A-2\\uf8ff')
    .get();
  
  if (snap.empty) {
    console.log("No questions found for Chapter A-2");
    
    // Just list all chapters in James to see what it's called
    const allSnap = await db.collection('mcq_volumes').doc('james').collection('questions').limit(100).get();
    const chapters = [...new Set(allSnap.docs.map(d => d.data().chapterSource))];
    console.log("Available chapters:", chapters);
    process.exit(0);
  }
  
  const questions = snap.docs.map(doc => ({ id: doc.id, ...doc.data() }));
  console.log(`Found ${questions.length} questions in Chapter A-2`);
  
  // Dump questions to analyze
  const fs = require('fs');
  fs.writeFileSync('james_a2.json', JSON.stringify(questions, null, 2));
  console.log("Dumped to james_a2.json");
  process.exit(0);
}
checkJames().catch(console.error);
