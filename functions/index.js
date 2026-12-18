const functions = require("firebase-functions");
const admin = require("firebase-admin");
const https = require("https");

admin.initializeApp();

/**
 * Callable Cloud Function: explainQuestion
 * Proxies Gemini AI requests so that the Gemini API Key is never exposed to client browsers or apps.
 * Requires the caller to be an authenticated Firebase user.
 */
exports.explainQuestion = functions.https.onCall(async (data, context) => {
  // 1. Verify caller is authenticated
  if (!context.auth) {
    throw new functions.https.HttpsError(
      "unauthenticated",
      "User must be authenticated to use the AI Tutor."
    );
  }

  const question = data.question;
  const explanation = data.explanation || "None";

  if (!question) {
    throw new functions.https.HttpsError(
      "invalid-argument",
      "The 'question' argument is required."
    );
  }

  // 2. Fetch Gemini API key securely from Firestore config/api_keys or environment variable
  let apiKey = process.env.GEMINI_API_KEY;
  if (!apiKey) {
    try {
      const configSnap = await admin.firestore().collection("config").doc("api_keys").get();
      apiKey = configSnap.data()?.gemini;
    } catch (e) {
      console.error("Error reading config/api_keys doc from Firestore:", e);
    }
  }

  if (!apiKey || apiKey === "YOUR_API_KEY_HERE") {
    throw new functions.https.HttpsError(
      "failed-precondition",
      "Gemini API key is not configured on the server."
    );
  }

  // 3. Construct the prompt
  const prompt = `You are an expert anesthesiology mentor guiding an individual doctor preparing for their FCPS Anesthesiology exam. 

Please explain this medical question clearly and concisely in a highly professional tone. Format your response using clean bullet points. Break down exactly why the correct answer is right, and briefly explain why the other options are incorrect.

At the end of your response, provide a section titled "FCPS Exam Pearls" containing 2 to 3 high-yield, easily memorizable facts related to this topic.

Do not use emojis, unnecessary text formatting, or conversational filler. Do not end the response by prompting the user or asking if they have more questions.

Question: ${question}
Provided Explanation: ${explanation}
`;

  // 4. Call Gemini 2.5 Flash API via REST
  const postData = JSON.stringify({
    contents: [
      {
        parts: [{ text: prompt }]
      }
    ]
  });

  const options = {
    hostname: "generativelanguage.googleapis.com",
    path: `/v1beta/models/gemini-2.5-flash:generateContent?key=${apiKey}`,
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "Content-Length": Buffer.byteLength(postData)
    }
  };

  return new Promise((resolve, reject) => {
    const req = https.request(options, (res) => {
      let body = "";
      res.on("data", (chunk) => (body += chunk));
      res.on("end", () => {
        try {
          const parsed = JSON.parse(body);
          if (res.statusCode !== 200) {
            console.error("Gemini API error payload:", body);
            reject(
              new functions.https.HttpsError(
                "internal",
                `Gemini API error: ${parsed.error?.message || body}`
              )
            );
            return;
          }

          let responseText = "Sorry, the AI could not generate an explanation.";
          if (parsed.candidates && parsed.candidates.length > 0) {
            responseText = parsed.candidates[0].content.parts[0].text;
          }
          resolve({ explanation: responseText });
        } catch (err) {
          console.error("Error parsing response body:", err, body);
          reject(new functions.https.HttpsError("internal", "Failed to parse Gemini response"));
        }
      });
    });

    req.on("error", (e) => {
      console.error("Network error calling Gemini API:", e);
      reject(new functions.https.HttpsError("internal", `HTTP request failed: ${e.message}`));
    });

    req.write(postData);
    req.end();
  });
});
