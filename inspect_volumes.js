const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}

const db = admin.firestore();

async function inspectBrainHall() {
  const snap = await db.collection('mcq_volumes').doc('brain hall').collection('questions').get();
  
  let foundCh3 = 0;
  let foundCh4 = 0;
  let foundCh9 = 0;
  
  snap.forEach(doc => {
    const text = (doc.data().question || '') + '\n' + (doc.data().explanation || '');
    if (text.toLowerCase().includes('chapter 3')) foundCh3++;
    if (text.toLowerCase().includes('chapter 4')) foundCh4++;
    if (text.toLowerCase().includes('chapter 9')) foundCh9++;
  });
  
  console.log(`Found mentions: Ch3=${foundCh3}, Ch4=${foundCh4}, Ch9=${foundCh9}`);
  process.exit(0);
}
inspectBrainHall().catch(console.error);
