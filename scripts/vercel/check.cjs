// Run with Auth and Firestore emulators against a packaged build.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const api = require(path.resolve(process.argv[2],'.vercel/output/functions/api/bank.func/index.cjs'));
assert.equal(process.env.FIRESTORE_EMULATOR_HOST,'127.0.0.1:8912');
assert.equal(process.env.FIREBASE_AUTH_EMULATOR_HOST,'127.0.0.1:8913');
const auth='http://127.0.0.1:8913/identitytoolkit.googleapis.com/v1/accounts:';
const db='http://127.0.0.1:8912/v1/projects/demo-anesthesia-release/databases/(default)/documents/';
const real=fetch;
global.fetch=(url,opts)=> {
  if(url.startsWith('https://identitytoolkit.googleapis.com/'))return real(auth+'lookup?key=demo',opts);
  if(url.startsWith('https://firestore.googleapis.com/'))return real(db+url.split('/documents/')[1],opts);
  throw Error('unexpected host');
};
async function signup(email){
  const response=await real(auth+'signUp?key=demo',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({email,password:'test-password',returnSecureToken:true})});
  assert.equal(response.status,200);
  return response.json();
}
async function write(idToken,key,approved=true){
  const response=await real(db+key,{method:'PATCH',headers:{authorization:'Bearer '+idToken,'Content-Type':'application/json'},body:JSON.stringify({fields:{approved:{booleanValue:approved}}})});
  return response.status;
}
async function get(token,status,part=0){
  let bytes;
  const res={statusCode:200,setHeader(){},end(data){bytes=data}};
  await api({method:'GET',url:'/api/bank?part='+part,headers:{authorization:token?'Bearer '+token:''}},res);
  assert.equal(res.statusCode,status);
  if(status!==200)assert.equal(bytes,undefined);
  return bytes;
}
(async()=>{
 const a=await signup('faculty@example.test'), s=await signup('learner@example.test');
 const grant='mcq_volumes/_portal/access/'+s.localId;
 await get(null,401);
 await get(s.idToken,403);
 assert.equal(await write(s.idToken,'users/'+s.localId),200);
 assert.equal(await write(s.idToken,grant),403);
 assert.equal(await write(s.idToken,'admin_users/'+s.localId),403);
 assert.equal(await write(s.idToken,'mcq_volumes/_portal/edits/1'),403);
 await get(s.idToken,403);
 assert.equal(await write('owner','admin_users/'+a.localId),200);
 await get(a.idToken,200);
 assert.equal(await write(a.idToken,grant),200);
 assert.equal(await write(a.idToken,'mcq_volumes/_portal/edits/1'),200);
 const chunks=[];
 for(let i=0;i<6;i++) chunks.push(await get(s.idToken,200,i));
 assert.ok(Buffer.concat(chunks).equals(fs.readFileSync(process.argv[3])));
 assert.equal(await write(a.idToken,grant,false),200);
 await get(s.idToken,403);
 console.log('PASS: faculty, permissions, complete bank, suspension');
})().catch(e=>{console.error(e);process.exitCode=1});
