const fs = require('fs');
let ch12 = JSON.parse(fs.readFileSync('ch12_parsed.json', 'utf-8'));
let ch18_21 = JSON.parse(fs.readFileSync('ch18_21_parsed.json', 'utf-8'));
let combined = ch12.concat(ch18_21.filter(q => q.chapterSource !== '21'));
fs.writeFileSync('missing_chapters_ready.json', JSON.stringify(combined, null, 2));
console.log('Combined ' + combined.length + ' questions into missing_chapters_ready.json');
