const admin = require('firebase-admin');
const serviceAccount = require('F:\\Web Apps\\web test android app\\serviceAccountKey.json');

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}

const db = admin.firestore();

async function listUsers() {
  const usersSnapshot = await db.collection('users').limit(10).get();
  usersSnapshot.forEach(doc => {
    console.log(doc.id, '=>', doc.data().email);
  });
}

listUsers().then(() => process.exit(0)).catch(e => { console.error(e); process.exit(1); });
