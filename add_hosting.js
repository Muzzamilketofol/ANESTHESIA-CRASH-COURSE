const fs = require('fs');
const file = 'F:\\\\Web Apps\\\\web test android app\\\\szabmu_mcq_bank\\\\firebase.json';
const data = JSON.parse(fs.readFileSync(file, 'utf8'));
data.hosting = {
  public: "build/web",
  ignore: [
    "firebase.json",
    "**/.*",
    "**/node_modules/**"
  ],
  rewrites: [
    {
      source: "**",
      destination: "/index.html"
    }
  ]
};
fs.writeFileSync(file, JSON.stringify(data, null, 2));
console.log('Added hosting config to firebase.json');
