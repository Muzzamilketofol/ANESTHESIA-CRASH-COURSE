const admin = require('firebase-admin');
const fs = require('fs');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
}
const db = admin.firestore();
db.settings({ preferRest: true });

async function dumpBad() {
  const snap = await db.collection('mcq_volumes').doc('benington').collection('questions')
    .where('chapterSource', '==', 'Practice Paper 2')
    .get();
  
  const questions = snap.docs.map(doc => ({ id: doc.id, ...doc.data() }));
  questions.sort((a, b) => (a.masterQuestionNumber || 0) - (b.masterQuestionNumber || 0));
  
  const badQuestions = questions.filter(q => {
    let ops = [];
    if (q.options && Array.isArray(q.options)) ops = q.options;
    else if (q.options) ops = Object.values(q.options).map(v => typeof v === 'object' ? v.text : v);
    return !q.correctAnswer || ops.some(o => typeof o === 'string' && o.includes('undefined'));
  });
  
  fs.writeFileSync('bad_benington.json', JSON.stringify(badQuestions, null, 2));
  console.log(`Dumped ${badQuestions.length} to bad_benington.json`);
  process.exit(0);
}
dumpBad().catch(console.error);
