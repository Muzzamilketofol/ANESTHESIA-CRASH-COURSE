const assert = require("node:assert/strict");

(async () => {
  const firestoreHost = process.env.FIRESTORE_EMULATOR_HOST;
  const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
  assert.equal(firestoreHost, "127.0.0.1:8912");
  assert.equal(authHost, "127.0.0.1:8913");
  const authUrl = "http://" + authHost + "/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake-emulator-key";
  const documents = "http://" + firestoreHost + "/v1/projects/demo-anesthesia-release/databases/(default)/documents";

  async function signUp(fields) {
    const response = await fetch(authUrl, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ ...fields, returnSecureToken: true }),
    });
    assert.equal(response.status, 200);
    return (await response.json()).idToken;
  }

  const guest = await signUp({});
  const student = await signUp({ email: "student@example.test", password: "test-only-password" });
  const header = (token) => ({ Authorization: "Bearer " + token, "Content-Type": "application/json" });
  const fixture = JSON.stringify({ fields: { marker: { stringValue: "emulator-fixture" } } });
  assert.equal((await fetch(documents + "/config/api_keys", {
    method: "PATCH", headers: header("owner"), body: fixture,
  })).status, 200);
  assert.equal((await fetch(documents + "/config/settings", {
    method: "PATCH", headers: header("owner"), body: fixture,
  })).status, 200);

  for (const token of [guest, student]) {
    const headers = header(token);
    assert.equal((await fetch(documents + "/config/api_keys", { headers })).status, 403);
    assert.equal((await fetch(documents + "/config/api_keys", {
      method: "PATCH", headers, body: fixture,
    })).status, 403);
    assert.equal((await fetch(documents + "/config/settings", { headers })).status, 200);
  }
  console.log("Firestore emulator verified guest and email/password users cannot read or change config/api_keys and can still read config/settings.");
})().catch((error) => { console.error(error); process.exitCode = 1; });
