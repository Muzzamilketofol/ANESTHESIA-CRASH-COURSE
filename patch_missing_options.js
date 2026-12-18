const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');
const serviceAccount = require('F:\\\\Web Apps\\\\web test android app\\\\serviceAccountKey.json');

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount)
  });
}
const db = admin.firestore();

function extractArrayFromHTML(htmlContent) {
    let array = [];
    try {
        let match = htmlContent.match(/const\s+(?:quizData|questions|mcqData)\s*=\s*(\[\s*\{[\s\S]*?\}\s*\])\s*;/);
        if (match) {
            let fn = new Function('return ' + match[1] + ';');
            array = fn();
        }
    } catch (e) {
       console.error("Error parsing JS array.");
    }
    return array;
}

function getAllHtmlFiles(dirPath, arrayOfFiles) {
  const files = fs.readdirSync(dirPath);
  arrayOfFiles = arrayOfFiles || [];
  files.forEach(function(file) {
    if (fs.statSync(dirPath + "/" + file).isDirectory()) {
      arrayOfFiles = getAllHtmlFiles(dirPath + "/" + file, arrayOfFiles);
    } else {
      if (file.endsWith('.html')) {
          arrayOfFiles.push(path.join(dirPath, "/", file));
      }
    }
  });
  return arrayOfFiles;
}

async function runPatch() {
   const htmlFiles = getAllHtmlFiles('F:\\\\Web Apps\\\\web test-project');
   
   let htmlQuestions = [];
   for (let file of htmlFiles) {
       const content = fs.readFileSync(file, 'utf8');
       const parsedArray = extractArrayFromHTML(content);
       if (parsedArray && parsedArray.length > 0) {
           htmlQuestions = htmlQuestions.concat(parsedArray);
       }
   }
   console.log(`Extracted a total of ${htmlQuestions.length} questions from HTML files.`);
   
   let cleanQuestions = htmlQuestions.map(q => {
       let formattedOptions = [];
       let correctAnswer = '';
       if (q.answers && Array.isArray(q.answers)) {
           let letters = ['A', 'B', 'C', 'D', 'E', 'F'];
           q.answers.forEach((ans, idx) => {
               let optStr = `${letters[idx]}) ${ans.text}`;
               formattedOptions.push(optStr);
               if (ans.correct) correctAnswer = optStr;
           });
       } else if (q.options) {
           if (Array.isArray(q.options)) {
               formattedOptions = q.options;
               correctAnswer = q.answer || q.correctAnswer || '';
           } else {
               for (let key in q.options) {
                   let optStr = `${key}) ${q.options[key]}`;
                   formattedOptions.push(optStr);
                   if ((q.answer || q.correctAnswer || '').trim() === key.trim()) {
                       correctAnswer = optStr;
                   }
               }
               if (!correctAnswer) correctAnswer = q.answer || q.correctAnswer || '';
           }
       }
       return {
           question: q.question,
           options: formattedOptions,
           correctAnswer: correctAnswer,
           explanation: q.explanation || q.keyPoints || ''
       };
   });
   
   fs.writeFileSync('extracted_questions.json', JSON.stringify(cleanQuestions, null, 2));
   console.log("Successfully saved to extracted_questions.json");
}

runPatch().catch(console.error);
