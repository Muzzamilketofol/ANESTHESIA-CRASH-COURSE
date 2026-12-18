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
                           .doc('Brian Hall')
                           .collection('questions')
                           .get();
  
  if (snapshot.empty) {
      console.log("No documents found!");
      process.exit(0);
  }

  snapshot.forEach(doc => {
    const data = doc.data();
    if (data.chapterSource && data.chapterSource.toString().includes('9')) {
       console.log('Found Chapter 9 doc:', doc.id);
       console.log(JSON.stringify(data, null, 2));
    }
  });
  process.exit(0);
}

inspect().catch(console.error);
