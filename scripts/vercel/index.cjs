// No service account. Both Firebase endpoints check the caller's ID token.
const {readFileSync} = require('node:fs');
const {join} = require('node:path');
const {apiKey,projectId} = require('./firebase.json');
const base = 'https://firestore.googleapis.com/v1/projects/'+projectId+'/databases/(default)/documents/';
module.exports = async (req,res) => {
  res.setHeader('Cache-Control','private, no-store');
  res.setHeader('X-Content-Type-Options','nosniff');
  const fail = code => {res.statusCode=code; res.end()};
  const part = new URL(req.url,'https://localhost').searchParams.get('part');
  if(req.method !== 'GET' || !/^[0-5]$/.test(part)) return fail(400);
  const authorization = req.headers.authorization || '';
  if(!/^Bearer [\w.-]+$/.test(authorization)) return fail(401);
  try {
    const lookup = await fetch('https://identitytoolkit.googleapis.com/v1/accounts:lookup?key='+apiKey,{
      method:'POST',headers:{'content-type':'application/json'},
      body:JSON.stringify({idToken:authorization.slice(7)})
    });
    if(!lookup.ok) return fail(401);
    const user = (await lookup.json()).users?.[0];
    if(!user?.email || user.disabled || !/^[\w-]{1,128}$/.test(user.localId)) return fail(403);
    const read = path => fetch(base+path+user.localId,{headers:{authorization}});
    const grant = await read('mcq_volumes/_portal/access/');
    if(!grant.ok || (await grant.json()).fields?.approved?.booleanValue !== true){
      if(!(await read('admin_users/')).ok) return fail(403);
    }
    const bytes = readFileSync(join(__dirname,'part'+part));
    res.setHeader('Content-Type','application/octet-stream');
    res.end(bytes);
  } catch {fail(503)}
};
