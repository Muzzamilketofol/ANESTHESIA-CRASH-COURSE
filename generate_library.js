const fs = require('fs');
const path = require('path');

// THE FIX: This tells the script to look ONE FOLDER UP from where it is sitting!
const rootDir = path.join(__dirname, '..');
console.log(`\n🔍 STARTING SCAN IN: ${rootDir}`);
console.log(`------------------------------------------------`);

const items = fs.readdirSync(rootDir, { withFileTypes: true });

let dartCode = '    final List<Map<String, dynamic>> bookLibrary = [\n';
let colorIndex = 0;
let totalBooksFound = 0;

const uiColors = [
  'Colors.blue.shade800', 'Colors.teal.shade700', 'Colors.red.shade800',
  'Colors.indigo.shade700', 'Colors.purple.shade700', 'Colors.orange.shade800'
];

for (const item of items) {
  // Check if it's a folder, and ignore our Flutter app and system folders
  if (item.isDirectory() && !item.name.startsWith('.') && item.name !== 'node_modules' && item.name !== 'szabmu_mcq_bank') {
    console.log(`\n📁 OPENING FOLDER: ${item.name}`);
    const folderPath = path.join(rootDir, item.name);
    const files = fs.readdirSync(folderPath);
    
    let chapters = [];
    let cleanBookTitle = item.name; 
    
    for (const file of files) {
      if (file.toLowerCase().endsWith('.json')) {
        console.log(`   📄 Found Chapter: ${file}`);
        try {
          const filePath = path.join(folderPath, file);
          const rawData = fs.readFileSync(filePath, 'utf8');
          const jsonObject = JSON.parse(rawData);
          
          if (jsonObject.chapterTitle) {
            chapters.push(jsonObject.chapterTitle);
          } else {
            chapters.push(file.replace(/\.json$/i, ''));
          }
          
          if (jsonObject.bookTitle) {
            cleanBookTitle = jsonObject.bookTitle;
          }
        } catch (e) {
          console.log(`   ⚠️ Warning: Could not read properties of ${file}, using filename instead.`);
          chapters.push(file.replace(/\.json$/i, ''));
        }
      }
    }
    
    if (chapters.length > 0) {
      totalBooksFound++;
      const selectedColor = uiColors[colorIndex % uiColors.length];
      colorIndex++;
      
      dartCode += '      {\n';
      dartCode += `        'bookTitle': '${cleanBookTitle}',\n`;
      dartCode += `        'folder': '${item.name}',\n`;
      dartCode += `        'color': ${selectedColor},\n`;
      dartCode += "        'chapters': [\n";
      
      for (const chapter of chapters) {
        dartCode += `          '${chapter}',\n`;
      }
      
      dartCode += '        ]\n';
      dartCode += '      },\n';
    } else {
        console.log(`   ❌ No .json files found inside ${item.name}. Skipping.`);
    }
  }
}

dartCode += '    ];';

console.log(`\n✅ SCAN COMPLETE. Found ${totalBooksFound} valid book folders.`);
if (totalBooksFound > 0) {
    console.log("\n=================== COPY EVERYTHING BELOW THIS LINE ===================\n");
    console.log(dartCode);
    console.log("\n=======================================================================\n");
} else {
    console.log("\n🛑 ERROR: No books were found in the parent directory!");
}