const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');
admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
const db = admin.firestore();
db.settings({ preferRest: true });

async function testWrite() {
  console.log("Writing test doc...");
  await db.collection('test').add({ test: true });
  console.log("Success!");
  process.exit(0);
}
testWrite().catch(console.error);
