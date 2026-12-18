const admin = require('firebase-admin');
const fs = require('fs');

const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();

async function runPatch() {
   console.log("Loading extracted_questions.json...");
   const rawData = fs.readFileSync('extracted_questions.json');
   const extractedQuestions = JSON.parse(rawData);
   
   console.log(`Loaded ${extractedQuestions.length} extracted questions.`);
   
   // Clean up and normalize extracted questions for matching
   const questionMap = new Map();
   for (let q of extractedQuestions) {
       if (q.question) {
           let cleanQ = q.question.toLowerCase().replace(/[^a-z0-9]/g, '');
           questionMap.set(cleanQ, q);
       }
   }
   
   console.log("Fetching questions from Firestore...");
   const volumeIds = [
       'Brian Hall', 'Comprehensive', 'Cyprian', 'Elisha', 
       'Fawad', 'Nida', 'Pinnacle', 'Pramod', 'Qbook', 'Rabia', 'brian_hall', 'comprehensive', 'cyprian', 'elisha'
   ];
   
   let missingCount = 0;
   let matchedCount = 0;
   
   let batch = db.batch();
   let batchCount = 0;
   let batches = [];
   
   for (let volId of volumeIds) {
       // Check direct 'questions' subcollection
       let qSnap = await db.collection('mcq_volumes').doc(volId).collection('questions').get();
       let allDocs = [...qSnap.docs];
       
       // Check 'chapters' -> 'questions' subcollection
       let cSnap = await db.collection('mcq_volumes').doc(volId).collection('chapters').get();
       for (let cDoc of cSnap.docs) {
           let cqSnap = await cDoc.ref.collection('questions').get();
           allDocs = allDocs.concat(cqSnap.docs);
       }
       console.log(`Volume ${volId} has ${allDocs.length} total questions`);

       
       for (let doc of allDocs) {
           const data = doc.data();
           
           let hasOptions = false;
           if (data.options && Array.isArray(data.options) && data.options.length > 0) hasOptions = true;
           for (let k of Object.keys(data)) {
               if (k !== 'options' && (k.toLowerCase().includes('option') || k.toLowerCase() === 'a' || k.toLowerCase() === 'b')) {
                   hasOptions = true;
               }
           }
           
           if (!hasOptions) {
               missingCount++;
               if (data.question) {
                   let cleanQ = data.question.toLowerCase().replace(/[^a-z0-9]/g, '');
                   let htmlQ = questionMap.get(cleanQ);
                   if (htmlQ && htmlQ.options && htmlQ.options.length > 0) {
                       matchedCount++;
                       let updates = {
                           options: htmlQ.options,
                           correctAnswer: htmlQ.correctAnswer
                       };
                       
                       batch.update(doc.ref, updates);
                       batchCount++;
                       
                       if (batchCount >= 400) {
                           batches.push(batch.commit());
                           batch = db.batch();
                           batchCount = 0;
                       }
                   } else {
                       if (missingCount - matchedCount <= 3) {
                           console.log(`Failed to match: ${data.question}`);
                           console.log(`Cleaned: ${cleanQ}`);
                       }
                   }
               }
           }
       }
   }
   
   console.log(`Found ${missingCount} questions in DB missing options.`);
   console.log(`Successfully matched ${matchedCount} of them with original HTML.`);
   
   if (batchCount > 0) {
       batches.push(batch.commit());
   }
   
   if (batches.length > 0) {
       console.log("Committing updates to Firebase...");
       await Promise.all(batches);
       console.log("Firebase Database Patch complete!");
   } else {
       console.log("No updates were required.");
   }
}

runPatch().catch(console.error);
