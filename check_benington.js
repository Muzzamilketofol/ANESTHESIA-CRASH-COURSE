const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
const db = admin.firestore();
db.settings({ preferRest: true });

async function checkBenington() {
  const snap = await db.collection('mcq_volumes').doc('benington').collection('questions')
    .where('chapterSource', '==', 'Practice Paper 2')
    .get();
  
  const questions = snap.docs.map(doc => ({ id: doc.id, ...doc.data() }));
  
  // Sort by masterQuestionNumber if it exists, otherwise leave as is
  questions.sort((a, b) => (a.masterQuestionNumber || 0) - (b.masterQuestionNumber || 0));
  
  console.log(`Total questions in Practice Paper 2: ${questions.length}`);
  
  const badQuestions = questions.filter(q => {
    if (!q.correctAnswer) return true;
    let ops = [];
    if (q.options && Array.isArray(q.options)) ops = q.options;
    else if (q.options) ops = Object.values(q.options).map(v => typeof v === 'object' ? v.text : v);
    return ops.some(o => typeof o === 'string' && o.includes('undefined'));
  });
  
  console.log(`Found ${badQuestions.length} bad questions.`);
  if (badQuestions.length > 0) {
    console.log(JSON.stringify(badQuestions.slice(0, 3), null, 2));
  }
  process.exit(0);
}
checkBenington().catch(console.error);
