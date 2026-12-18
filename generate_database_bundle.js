const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');
const { execSync } = require('child_process');

const serviceAccount = require('../serviceAccountKey.json');
if (!admin.apps.length) {
  admin.initializeApp({ 
      credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();
db.settings({ preferRest: true });

async function generateBundle() {
  console.log('Generating database bundle...');
  const bundle = {};

  const booksSnap = await db.collection('library_books').get();
  let totalQuestions = 0;

  for (const doc of booksSnap.docs) {
    const bookData = doc.data();
    const volumeId = bookData.folder || doc.id;
    console.log(`Fetching questions for volume: ${volumeId}`);
    const questionsSnap = await db.collection('mcq_volumes').doc(volumeId).collection('questions').get();
    
    const questions = [];
    questionsSnap.forEach(qDoc => {
      const qData = qDoc.data();
      qData.id = qDoc.id; // ensure ID is retained
      questions.push(qData);
      totalQuestions++;
    });

    bundle[volumeId] = questions;
  }

  console.log(`Successfully bundled ${totalQuestions} questions across ${booksSnap.size} volumes.`);
  
  const bundleJson = JSON.stringify(bundle);
  
  // Ensure the build/web directory exists
  const webDirPath = path.join(__dirname, 'build', 'web');
  if (!fs.existsSync(webDirPath)) {
      fs.mkdirSync(webDirPath, { recursive: true });
  }

  const destFilePath = path.join(webDirPath, 'database_bundle.json');
  fs.writeFileSync(destFilePath, bundleJson);
  console.log(`Saved bundle to ${destFilePath}`);

  console.log('Deploying to Firebase Hosting...');
  try {
      execSync('firebase deploy --only hosting --project anesthesia-crash-course', { stdio: 'inherit' });
      console.log('Successfully deployed bundle to Firebase Hosting: https://anesthesiacrashcourse.web.app/database_bundle.json');
      
      // Bump the bundle_version in Firestore
      console.log('Updating bundle_version in Firestore...');
      const configRef = db.collection('config').doc('db_version');
      const doc = await configRef.get();
      let newVersion = 1;
      if (doc.exists && doc.data().bundle_version) {
          newVersion = doc.data().bundle_version + 1;
      }
      await configRef.set({ 
          bundle_version: newVersion,
          version: admin.firestore.FieldValue.increment(1)
      }, { merge: true });
      console.log(`Successfully bumped bundle_version to ${newVersion} and incremented version.`);

  } catch (error) {
      console.error('Error deploying to hosting:', error);
  }
}

generateBundle().catch(console.error);
