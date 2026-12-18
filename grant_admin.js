const admin = require('firebase-admin');
// const serviceAccount = require('./path/to/serviceAccountKey.json');

// admin.initializeApp({
//   credential: admin.credential.cert(serviceAccount)
// });

async function grantAdmin(uid) {
  try {
    await admin.firestore().collection('admin_users').doc(uid).set({
      role: 'admin',
      grantedAt: admin.firestore.FieldValue.serverTimestamp()
    });
    console.log(`Successfully granted admin privileges to UID: ${uid}`);
  } catch (error) {
    console.error('Error granting admin privileges:', error);
  }
}

// Example usage:
// grantAdmin('USER_UID_HERE');
