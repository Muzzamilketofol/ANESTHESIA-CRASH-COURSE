const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");
const vm = require("node:vm");

const source = fs.readFileSync(path.join(__dirname, "..", "index.js"), "utf8");

function loadFunctions(enabled = true) {
  const requests = [];
  const registrations = new Set();
  const handlers = {};

  class HttpsError extends Error {
    constructor(code, message) {
      super(message);
      this.code = code;
    }
  }

  const firestore = Object.assign(() => ({
    collection: () => ({ doc: (uid) => uid }),
    runTransaction: (callback) => callback({
      get: async (uid) => ({ exists: registrations.has(uid) }),
      create: (uid) => registrations.add(uid),
    }),
  }), {
    FieldValue: { serverTimestamp: () => "mock-timestamp" },
  });

  const modules = {
    "firebase-functions/v1": {
      https: { HttpsError },
      logger: { warn() {}, error() {} },
      runWith: (options) => ({
        https: { onCall: (handler) => ({ handler, options }) },
        firestore: {
          document: (document) => ({
            onCreate: (handler) => ({ handler, document, options }),
          }),
        },
      }),
    },
    "firebase-admin": {
      initializeApp() {},
      firestore,
      auth: () => ({
        getUser: async () => ({
          email: "account@example.test",
          providerData: [{ providerId: "password" }],
        }),
      }),
    },
  };

  vm.runInNewContext(source, {
    exports: handlers,
    require: (name) => modules[name],
    process: { env: {
      ENABLE_AI_TUTOR: String(enabled),
      ENABLE_REGISTRATION_EMAIL: String(enabled),
      GEMINI_API_KEY: "mock-gemini-secret",
      EMAILJS_CONFIG: JSON.stringify({
        serviceId: "mock-service",
        templateId: "mock-template",
        publicKey: "mock-public",
        privateKey: "mock-private",
        adminEmail: "admin@example.test",
      }),
    } },
    AbortSignal,
    fetch: async (url, options) => {
      requests.push({ url, ...options, body: JSON.parse(options.body) });
      return {
        ok: true,
        json: async () => ({
          candidates: [{ content: { parts: [{ text: "Mock explanation" }] } }],
        }),
      };
    },
  });
  return { handlers, requests };
}

test("AI tutor rejects unauthenticated and oversized requests before contacting Gemini", async () => {
  const { handlers, requests } = loadFunctions();
  const explain = handlers.explainQuestion.handler;
  await assert.rejects(explain({ question: "Example" }, {}), { code: "unauthenticated" });
  await assert.rejects(explain({ question: "x".repeat(12001) }, { auth: { uid: "student" } }), {
    code: "invalid-argument",
  });
  assert.equal(requests.length, 0);
});

test("AI tutor sends its Secret Manager key in a server-only header", async () => {
  const { handlers, requests } = loadFunctions();
  const result = await handlers.explainQuestion.handler(
    { question: "Example question" },
    { auth: { uid: "student" } },
  );
  assert.equal(result.explanation, "Mock explanation");
  assert.equal(requests.length, 1);
  assert.equal(requests[0].headers["x-goog-api-key"], "mock-gemini-secret");
  assert.doesNotMatch(requests[0].url, /mock-gemini-secret/);
  assert.doesNotMatch(JSON.stringify(result), /mock-gemini-secret/);
});

test("registration emails use Firebase Auth and a configured admin address", async () => {
  const { handlers, requests } = loadFunctions();
  const notify = handlers.sendRegistrationEmail.handler;
  const event = { params: { uid: "new-student" } };
  const profile = { data: () => ({
    name: "<img>",
    email: "untrusted@example.test",
    status: "approved",
  }) };
  await notify(profile, event);
  await notify(profile, event);
  await notify({ data: () => ({ isGuest: true }) }, { params: { uid: "guest" } });

  assert.equal(requests.length, 2);
  assert.deepEqual(requests.map((request) => request.body.template_params.to_email),
    ["admin@example.test", "account@example.test"]);
  assert.equal(requests[0].body.accessToken, "mock-private");
  assert.match(requests[0].body.template_params.message_html, /&lt;img&gt;/);
  assert.doesNotMatch(requests[0].body.template_params.message_html, /<img>/);
});

test("Spark defaults do not contact external providers", async () => {
  const { handlers, requests } = loadFunctions(false);
  await handlers.sendRegistrationEmail.handler({ data: () => ({ name: "Example" }) }, { params: { uid: "test" } });
  await assert.rejects(handlers.explainQuestion.handler({ question: "Test" }, { auth: { uid: "test" } }),
    { code: "failed-precondition" });
  assert.equal(requests.length, 0);
});
