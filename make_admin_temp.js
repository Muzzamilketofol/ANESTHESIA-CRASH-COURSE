const admin = require('firebase-admin');
const serviceAccount = require('F:\\Web Apps\\web test android app\\serviceAccountKey.json');

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}

const db = admin.firestore();
const emailToFind = 'admin@test.com';

async function makeAdmin() {
  try {
    // We can just use Firebase Auth to get the user by email
    const userRecord = await admin.auth().getUserByEmail(emailToFind);
    const uid = userRecord.uid;
    console.log(`Found user: ${uid} for email ${emailToFind}`);

    // Add to admin_users collection
    await db.collection('admin_users').doc(uid).set({
      role: 'admin',
      grantedAt: admin.firestore.FieldValue.serverTimestamp()
    });

    console.log(`Successfully granted admin privileges to UID: ${uid}`);
  } catch (error) {
    if (error.code === 'auth/user-not-found') {
      console.log(`User ${emailToFind} does not exist in Firebase Auth.`);
    } else {
      console.error('Error granting admin privileges:', error);
    }
  }
}

makeAdmin().then(() => process.exit(0)).catch(e => { console.error(e); process.exit(1); });
