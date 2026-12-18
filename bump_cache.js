const admin = require('firebase-admin');
const serviceAccount = require('../serviceAccountKey.json');
admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
const db = admin.firestore();
db.settings({ preferRest: true });

async function bumpCache() {
  console.log("Bumping cache version...");
  const ref = db.collection('config').doc('db_version');
  await ref.set({
    version: admin.firestore.FieldValue.increment(1),
    bundle_version: admin.firestore.FieldValue.increment(1),
  }, { merge: true });
  console.log("Cache version bumped successfully!");
  process.exit(0);
}
bumpCache().catch(console.error);
