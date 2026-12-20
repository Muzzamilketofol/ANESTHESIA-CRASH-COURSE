const { chromium } = require("playwright");
const { createReadStream } = require("node:fs");
const { mkdir, stat, readFile } = require("node:fs/promises");
const { createServer } = require("node:http");
const path = require("node:path");

const builtApp = path.resolve("build/demo");
const captures = path.resolve("build/offline-check");
const mime = {
  ".html": "text/html",
  ".js": "text/javascript",
  ".wasm": "application/wasm",
  ".json": "application/json",
  ".png": "image/png",
  ".webp": "image/webp",
};


async function seedDemo() {
  if (process.env.FIRESTORE_EMULATOR_HOST !== "127.0.0.1:8912") {
    throw new Error("The preview requires its localhost Firestore emulator.");
  }
  const root = "http://127.0.0.1:8912/v1/projects/demo-anesthesia-release/databases/(default)/documents";
  const fixtures = {
    "library_books/Brain Hall": { folder: { stringValue: "brain hall" }, chapters: { arrayValue: { values: [{stringValue:"Cardiovascular Physiology"}] } } },
    "config/db_version": { version: { integerValue: "0" }, bundle_version: { integerValue: "0" } },
  };
  for (const [document, fields] of Object.entries(fixtures)) {
    const response = await fetch(root + "/" + document, {
      method: "PATCH",
      headers: { Authorization: "Bearer owner", "Content-Type": "application/json" },
      body: JSON.stringify({ fields }),
    });
    if (!response.ok) throw new Error("Failed to seed the emulator: HTTP " + response.status);
  }
}

async function main() {
  let simulateBadRelease = false;
  await seedDemo();
  await mkdir(captures, { recursive: true });
  const server = createServer(async (request, response) => {
    const pathname = new URL(request.url, "http://localhost").pathname;
    if (simulateBadRelease && pathname === "/study-worker.js") {
      const worker = await readFile(path.join(builtApp, "study-worker.js"), "utf8");
      response.writeHead(200, {"Content-Type": "text/javascript"});
      response.end(worker.replace(/const revision = "[^"]+"/, 'const revision = "broken"')
        .replace('"index.html":', '"missing.html":'));
      return;
    }
    if (pathname === "/database_bundle.json") {
      response.writeHead(200, {"Content-Type":"application/json"});
      response.end(JSON.stringify({"brain hall":[1,2].map(i => ({
        id: "fixture"+i, chapterSource:"Cardiovascular Physiology", masterQuestionNumber:i,
        question:"What does ECG stand for?", options:["Electrocardiogram","Other"],
        correctAnswer:"Electrocardiogram", explanation:"An ECG records electrical activity."
      }))}));
      return;
    }
    const file = path.join(builtApp, pathname === "/" ? "index.html" : pathname);
    try {
      const info = await stat(file);
      response.writeHead(200, {
        "Content-Type": mime[path.extname(file)] ?? "application/octet-stream",
        "Content-Length": info.size,
      });
      createReadStream(file).pipe(response);
    } catch {
      response.writeHead(404).end();
    }
  });
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  let browser;
  try {
    const proxy = process.env.HTTPS_PROXY || process.env.https_proxy;
    browser = await chromium.launch({
      executablePath: process.env.CHROMIUM_PATH || (process.platform === "linux" ? "/usr/bin/chromium" : undefined),
      headless: true,
      args: ["--no-sandbox"],
      ...(proxy ? { proxy: { server: proxy, bypass: "localhost,127.0.0.1" } } : {}),
    });
    const url = "http://127.0.0.1:" + server.address().port;
    for (const [name, width, height] of [
      ["phone", 390, 844],
      ["tablet", 768, 1024],

    ]) {
      const context = await browser.newContext({
        viewport: { width, height },
        colorScheme: "light",
        hasTouch: true,
      });
      try {
        let page = await context.newPage();
        page.on("console", msg => {if (msg.type()==="error") console.log(msg.text().slice(0,220))});
        page.on("pageerror", (error) => console.log(name, "page error", error.message));
        page.setDefaultTimeout(20000);
        await page.goto(url);
        await page.addStyleTag({content: ".firebase-emulator-warning { display: none !important; }"});
        await page.locator("flt-semantics-placeholder").first().dispatchEvent("click", {}, { timeout: 30000 });
        const skip = page.getByRole("button", { name: "Skip intro" });
        await skip.waitFor();
        await page.screenshot({ path: path.join(captures, name + "-onboarding.png") });
        await page.getByRole("button", { name: "Next", exact: true }).click();
        await page.getByText("Study by Chapter", { exact: true }).waitFor();
        await skip.click();
        const guest = page.getByRole("button", { name: "Continue as guest" });
        await guest.waitFor();
        await page.screenshot({ path: path.join(captures, name + "-sign-in.png") });
        await guest.click();
        await page.getByText("Study dashboard", { exact: true }).waitFor();
        await page.getByRole("button", { name: /Daily review/ }).waitFor();
        await page.waitForTimeout(350);
        await page.screenshot({ path: path.join(captures, name + "-study-dashboard.png") });
        await page.getByRole("tab",{name:"Settings"}).click();

        await page.getByRole("button", { name: /Download question bank/ }).click();
        await page.getByText(/Question bank downloaded/).first().waitFor();
        await page.waitForFunction(() => !!navigator.serviceWorker.controller);
        console.log(name, "installed", await page.evaluate(() => caches.keys()));
        if (name === "phone") {
          simulateBadRelease = true;
          await page.evaluate(async () => {
            const registration = await navigator.serviceWorker.ready;
            const finished = new Promise((resolve, reject) => {
              const timeout = setTimeout(() => reject(new Error("No update detected")), 30000);
              registration.addEventListener("updatefound", () => {
                const incoming = registration.installing;
                incoming.addEventListener("statechange", () => {
                  if (incoming.state === "redundant") {
                    clearTimeout(timeout);
                    resolve();
                  } else if (incoming.state === "installed") {
                    reject(new Error("Incomplete release installed"));
                  }
                });
              }, { once: true });
            });
            await registration.update();
            await finished;
          });
          simulateBadRelease = false;
          console.log("Incomplete release rejected");
        }
        await page.close();
        await context.setOffline(true);
        page = await context.newPage();
        page.on("pageerror",e=>console.log(e.message));
        page.setDefaultTimeout(25000);
        await page.goto(url);
        await page.addStyleTag({content: ".firebase-emulator-warning { display: none !important; }"});
        await page.locator("flt-semantics-placeholder").first().dispatchEvent("click");
        await page.getByText("Study dashboard", {exact:true}).waitFor();
        console.log(name, "offline dashboard");
          await page.mouse.move(width*0.5,height*0.6); await page.mouse.wheel(0,500); await page.waitForTimeout(400); await page.getByRole("button", { name: /Brain Hall/ }).click();
          await page.getByRole("button", { name: /Cardiovascular Physiology/ }).click();
          await page.getByText("Question 1 of 2", { exact: true }).waitFor();
          await page.getByText("Report question", { exact: true }).waitFor();
          await page.screenshot({ path: path.join(captures, name+"-quiz.png") });
          await page.waitForTimeout(500);
          await page.getByText(/Electrocardiogram/).first().click();
          await page.waitForTimeout(650);
          await page.screenshot({ path: path.join(captures, name+"-answer.png") });
          await page.getByRole("group", { name: /Explanation An ECG records/ }).waitFor();
          await page.getByRole("button", { name: "Next question" }).click();
          await page.getByText("Question 2 of 2", { exact: true }).waitFor();
        console.log(name, width, height, "passed");
      } finally {
        await context.close();
      }
    }
  } finally {
    await browser?.close();
    server.close();
  }
}
main().catch((error) => { console.error(error); process.exitCode = 1; });
