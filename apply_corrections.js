const admin = require('firebase-admin');
const fs = require('fs');

// Initialize Firebase Admin
const serviceAccount = require('./serviceAccountKey.json');
admin.initializeApp({
  credential: admin.credential.cert(serviceAccount)
});

const db = admin.firestore();

// Path to the exported corrections.json from your HTML tool
const correctionsPath = 'C:\\Users\\Muzzamil\\.gemini\\antigravity\\brain\\76af6d1a-c8bc-4af6-ab32-7b3a404caec9\\corrections.json';

async function applyCorrections() {
    if (!fs.existsSync(correctionsPath)) {
        console.error("❌ corrections.json not found! Please export it from the HTML Review Tool first.");
        process.exit(1);
    }

    const corrections = JSON.parse(fs.readFileSync(correctionsPath, 'utf8'));
    console.log(`🚀 Starting Zero-Downtime Deployment for ${corrections.length} corrections...`);

    let successCount = 0;
    let notFoundCount = 0;

    for (let i = 0; i < corrections.length; i++) {
        const item = corrections[i];
        
        // We query the comprehensive collection for the original text
        // (Assuming all your books are inside the 'comprehensive' collection)
        const snapshot = await db.collection('comprehensive')
            .where('question', '==', item.originalText)
            .get();

        if (snapshot.empty) {
            console.warn(`⚠️ Warning: Document not found for original text: "${item.originalText.substring(0, 30)}..."`);
            notFoundCount++;
            continue;
        }

        // Apply in-place update for zero downtime
        const batch = db.batch();
        snapshot.docs.forEach(doc => {
            batch.update(doc.ref, { 
                question: item.correctedText 
                // Note: If you have image URLs mapped later, you can add them here:
                // imageUrl: "https://firebasestorage..." 
            });
        });

        await batch.commit();
        successCount++;
        console.log(`✅ Updated [${i+1}/${corrections.length}]: "${item.correctedText.substring(0, 40)}..."`);
    }

    console.log("\n==================================");
    console.log("🎉 Deployment Complete!");
    console.log(`Total Corrections Pushed: ${successCount}`);
    console.log(`Documents Not Found (Or Already Updated): ${notFoundCount}`);
    console.log("==================================");
}

applyCorrections().catch(console.error);
