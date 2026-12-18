const admin = require('firebase-admin');

const serviceAccount = require('./serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
}
const db = admin.firestore();
const auth = admin.auth();

async function runGarbageCollection() {
  console.log("==========================================");
  console.log("🔥 Starting Hard Delete Garbage Collection...");
  console.log("==========================================");
  try {
    const snapshot = await db.collection('users').where('status', '==', 'hard_deleted').get();
    
    if (snapshot.empty) {
      console.log("\n✅ No users flagged for hard deletion found.");
      console.log("==========================================\n");
      return;
    }

    console.log(`\n⚠️ Found ${snapshot.size} users flagged for hard deletion. Proceeding...`);

    let successCount = 0;
    let failCount = 0;

    for (const doc of snapshot.docs) {
      const uid = doc.id;
      const userData = doc.data();
      const email = userData.email || 'Unknown Email';
      
      console.log(`\nProcessing deletion for: ${email} (UID: ${uid})`);
      
      try {
        // 1. Delete the Auth User
        await auth.deleteUser(uid);
        console.log(`  -> Successfully deleted from Firebase Authentication.`);
        
        // 2. Delete the Firestore Document
        await doc.reference.delete();
        console.log(`  -> Successfully deleted Firestore document.`);
        
        successCount++;
      } catch (err) {
        if (err.code === 'auth/user-not-found') {
          console.log(`  -> User not found in Auth (already deleted). Removing Firestore document...`);
          await doc.reference.delete();
          successCount++;
        } else {
          console.error(`  -> ❌ FAILED to delete user ${uid}:`, err);
          failCount++;
        }
      }
    }
    
    console.log(`\n==========================================`);
    console.log(`🎉 Garbage Collection Complete!`);
    console.log(`✅ Successfully hard deleted: ${successCount} users.`);
    if (failCount > 0) console.log(`❌ Failed to delete: ${failCount} users.`);
    console.log(`==========================================\n`);

  } catch (error) {
    console.error("Fatal Error during garbage collection:", error);
  }
}

runGarbageCollection();
