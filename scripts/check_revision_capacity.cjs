// Local integration exercise only. Never sends requests to a configured Firebase project.
const assert = require("node:assert/strict");
const { randomUUID } = require("node:crypto");
const { performance } = require("node:perf_hooks");
assert.equal(process.env.FIRESTORE_EMULATOR_HOST, "127.0.0.1:8912");
assert.equal(process.env.FIREBASE_AUTH_EMULATOR_HOST, "127.0.0.1:8913");
const auth = "http://127.0.0.1:8913/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo";
const root = "http://127.0.0.1:8912/v1/projects/demo-anesthesia-release/databases/(default)/documents/";
const prefix = randomUUID();
const users = 800;
let completed = 0;
const headers = (token) => ({Authorization: "Bearer " + token, "Content-Type": "application/json"});
const accounts = [];
async function request(url, init, status = 200) {
  const response = await fetch(url, {...init, redirect: "error"});
  const data = await response.json();
  assert.equal(response.status, status, data.error?.message);
  return data;
}
async function exercise(i) {
  const {idToken, localId} = await request(auth, {method:"POST",
    headers: {"Content-Type": "application/json"},
    body: JSON.stringify({email: prefix + "-" + i + "@example.test", password: randomUUID(), returnSecureToken: true})});
  const h = headers(idToken);
  const path = root + "users/" + localId + "/revision_backups/test-device";
  const summary = JSON.stringify({history:[{id:prefix,score:i%30,total:30,skipped:0}],saved:[],schedule:{},exam:null});
  await request(path, {method:"PATCH", headers:h, body:JSON.stringify({fields:{
    updated:{timestampValue:new Date().toISOString()},summary:{stringValue:summary}}})});
  const result = await request(path,{headers:h});
  assert.equal(result.fields.summary.stringValue, summary);
  accounts.push({h,path});
  completed++;
}
(async()=>{
  const started=performance.now();
  const parallel=20;
  await Promise.all(Array.from({length:parallel},async(_,n)=>{
    for(let i=n;i<users;i+=parallel)await exercise(i);
  }));
  assert.equal(completed,users);
  await request(accounts[0].path,{headers:accounts[1].h},403);
  console.log(JSON.stringify({emulatedUsers:completed,parallel,elapsedSeconds:Math.round((performance.now()-started)/1000),crossUserRead:"denied"}));
})().catch((error)=>{console.error(error);process.exitCode=1;});
