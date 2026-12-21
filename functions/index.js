const functions = require("firebase-functions/v1");
const admin = require("firebase-admin");

admin.initializeApp();

const HttpsError = functions.https.HttpsError;

exports.explainQuestion = functions
  .runWith({ secrets: ["GEMINI_API_KEY"] })
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new HttpsError("unauthenticated", "Sign in to use AI Tutor.");
    }

    const question = data?.question;
    const explanation = data?.explanation ?? "";
    if (typeof question !== "string" || !question.trim() || question.length > 12000 ||
        typeof explanation !== "string" || explanation.length > 16000) {
      throw new HttpsError("invalid-argument", "Supply a question and an optional explanation within the length limits.");
    }
    const apiKey = process.env.ENABLE_AI_TUTOR === "true" && process.env.GEMINI_API_KEY;
    if (!apiKey) {
      throw new HttpsError("failed-precondition", "AI Tutor is unavailable.");
    }

    const prompt = `You are an expert anesthesiology mentor helping a doctor prepare for the FCPS Anesthesiology exam.
Explain why the correct answer is right and why each remaining option is incorrect. Use concise bullets.
End with two or three high-yield facts under "FCPS Exam Pearls".

Question: ${question}
Provided explanation: ${explanation || "None"}`;

    try {
      const response = await fetch(
        "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent",
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "x-goog-api-key": apiKey,
          },
          body: JSON.stringify({ contents: [{ parts: [{ text: prompt }] }] }),
          signal: AbortSignal.timeout(18000),
        },
      );
      if (!response.ok) {
        functions.logger.warn("Gemini request failed", { status: response.status });
        throw new HttpsError("unavailable", "AI Tutor is temporarily unavailable.");
      }
      const result = await response.json();
      const text = result.candidates?.[0]?.content?.parts
        ?.filter((part) => typeof part.text === "string")
        .map((part) => part.text)
        .join("\n")
        .trim();
      if (!text) {
        throw new HttpsError("unavailable", "AI Tutor returned no explanation.");
      }
      return { explanation: text };
    } catch (error) {
      if (error instanceof HttpsError) throw error;
      functions.logger.warn("Gemini request could not complete", { name: error.name });
      throw new HttpsError("unavailable", "AI Tutor is temporarily unavailable.");
    }
  });

const htmlCharacters = { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" };

function escapeHtml(value) {
  return String(value ?? "").slice(0, 254).replace(/[&<>"']/g, (char) => htmlCharacters[char]);
}

async function sendEmail(config, recipient, subject, html) {
  const response = await fetch("https://api.emailjs.com/api/v1.0/email/send", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      service_id: config.serviceId,
      template_id: config.templateId,
      user_id: config.publicKey,
      accessToken: config.privateKey,
      template_params: { to_email: recipient, subject, message_html: html },
    }),
    signal: AbortSignal.timeout(10000),
  });
  if (!response.ok) {
    throw new Error(`EmailJS returned HTTP ${response.status}`);
  }
}

exports.sendRegistrationEmail = functions
  .runWith({ secrets: ["EMAILJS_CONFIG"] })
  .firestore.document("users/{uid}")
  .onCreate(async (snapshot, context) => {
    if (process.env.ENABLE_REGISTRATION_EMAIL !== "true") return;
    const profile = snapshot.data();
    const { uid } = context.params;
    if (profile.isGuest === true || !profile.name) return;

    const account = await admin.auth().getUser(uid);
    if (!account.email || account.providerData.length === 0) return;
    const config = JSON.parse(process.env.EMAILJS_CONFIG || "{}");
    if (!config.serviceId || !config.templateId || !config.publicKey ||
        !config.privateKey || !config.adminEmail) {
      functions.logger.error("Registration email configuration is incomplete.");
      return;
    }

    const record = admin.firestore().collection("registration_email_events").doc(uid);
    const shouldSend = await admin.firestore().runTransaction(async (transaction) => {
      if ((await transaction.get(record)).exists) return false;
      transaction.create(record, {
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      return true;
    });
    if (!shouldSend) return;

    const approved = profile.status === "approved";
    const adminMessage = [
      "A new user registered in Anesthesia Crash Course.",
      `<b>Name:</b> ${escapeHtml(profile.name)}`,
      `<b>Email:</b> ${escapeHtml(account.email)}`,
      `<b>Phone:</b> ${escapeHtml(profile.phone)}`,
      `<b>User ID:</b> ${escapeHtml(uid)}`,
      approved ? "Account access has been granted." : "Please review their access in the admin panel.",
    ].join("<br>");
    const deliveries = [
      sendEmail(config, config.adminEmail, "New Anesthesia Crash Course registration", adminMessage),
    ];
    if (approved) {
      deliveries.push(sendEmail(
        config,
        account.email,
        "Welcome to Anesthesia Crash Course",
        "Your account has been approved. You now have access to the question bank.",
      ));
    }
    const results = await Promise.allSettled(deliveries);
    for (const result of results) {
      if (result.status === "rejected") {
        functions.logger.error("A registration email could not be sent", { uid });
      }
    }
  });
