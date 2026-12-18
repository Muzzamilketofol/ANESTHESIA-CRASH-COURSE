const admin = require('firebase-admin');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}

const db = admin.firestore();

async function migrate() {
  const destCollection = db.collection('mcq_volumes').doc('Comprehensive').collection('questions');
  const srcCollection = db.collection('mcq_volumes').doc('Anesthesia Comprehensive Review').collection('questions');

  // 1. Delete old 3, 4, 9 from Comprehensive
  for (let ch of ['3', '4', '9']) {
    const oldDocs = await destCollection.where('chapterSource', '==', ch).get();
    let batch = db.batch();
    oldDocs.forEach(doc => batch.delete(doc.ref));
    await batch.commit();
    console.log(`Deleted ${oldDocs.size} old questions for chapter ${ch} from Comprehensive`);
  }

  // 2. Copy from src to dest with new chapterSource
  const mapping = {
    'Chapter 3 Pharmacology and Pharmacokinetics of Intravenous Drugs': '3',
    'Chapter 4 Pharmacology and Pharmacokinetics of Volatile Anesthetics 1': '4',
    'Chapter 4 Pharmacology and Pharmacokinetics of Volatile Anesthetics 2': '4',
    'Chapter 9 Neurologic Physiology and Anesthesia': '9'
  };

  let totalCopied = 0;
  for (let [longName, shortName] of Object.entries(mapping)) {
     const srcDocs = await srcCollection.where('chapterSource', '==', longName).get();
     if(srcDocs.empty) continue;
     
     let batch = db.batch();
     srcDocs.forEach(doc => {
       let data = doc.data();
       data.chapterSource = shortName;
       batch.set(destCollection.doc(), data);
       totalCopied++;
     });
     await batch.commit();
     console.log(`Copied ${srcDocs.size} docs from ${longName} to chapter ${shortName}`);
  }

  console.log(`Successfully migrated ${totalCopied} questions.`);
  process.exit(0);
}

migrate().catch(console.error);
