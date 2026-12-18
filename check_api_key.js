const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}

const db = admin.firestore();

async function checkKey() {
  try {
    const snap = await db.collection('config').doc('api_keys').get();
    if (!snap.exists) {
      console.log('Document config/api_keys DOES NOT EXIST.');
    } else {
      console.log('Document exists. Data:', snap.data());
    }
  } catch (e) {
    console.error('Error fetching:', e);
  }
  process.exit(0);
}

checkKey();
