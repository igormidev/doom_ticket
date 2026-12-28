// Isolated profile and loopback web server. No changes to any installed browser.
const { chromium } = require("playwright");
const { mkdtemp, cp, writeFile, rm, rename } = require("node:fs/promises");
const os = require("node:os");
const path = require("node:path");
const assert = require("node:assert/strict");
const http = require("node:http");
const { once } = require("node:events");

async function test() {
  const temp = await mkdtemp(path.join(os.tmpdir(), "doom-browser-"));
  const folder = path.join(temp, "Browser");
  const profile = path.join(temp, "Profile");
  const server = http.createServer((req, res) => res.end("Allowed"));
  server.listen(0, "127.0.0.1");
  await once(server, "listening");
  const testURL = name => "http://" + name + ":" + server.address().port + "/private/path?test=1";
  const start = () => chromium.launchPersistentContext(profile, {
    channel: "chromium", headless: true,
    executablePath: process.env.CHROMIUM_EXECUTABLE || undefined,
    args: ["--disable-extensions-except=" + folder, "--load-extension=" + folder,
           "--host-resolver-rules=MAP *.test 127.0.0.1", "--no-proxy-server"]
  });
  const policy = async (sites, expires = 0, language = "pt") => {
    const destination = path.join(folder, "policy.json");
    const available = [300, 300, 30, 240, 450, 750, 1350];
    await writeFile(destination + ".tmp", JSON.stringify({sites, expires, available, language}));
    await rename(destination + ".tmp", destination);
  };
  let context;
  try {
    const sites = ["video.test", "m.video.test"];
    await cp(path.resolve(__dirname, "../Browser"), folder, {recursive: true});
    await policy(sites);
    context = await start();
    const worker = context.serviceWorkers().find(item => item.url().endsWith("/worker.js")) ||
      await context.waitForEvent("serviceworker", item => item.url().endsWith("/worker.js"));
    const page = await context.newPage();
    page.setDefaultTimeout(6500);
    const sync = () => worker.evaluate(() => refresh());
    const rules = () => worker.evaluate(() => chrome.declarativeNetRequest.getDynamicRules());
    await sync();
    assert.equal((await rules()).length, 2);
    await page.goto(testURL("notvideo.test"));
    assert.equal(await page.locator("body").innerText(), "Allowed");
    await page.goto(testURL("music.video.test"));
    await page.getByText("video.test", {exact: true}).waitFor();
    assert.match(page.url(), /^chrome-extension:\/\/[a-p]+\/ticket\.html\?site=video\.test$/);
    assert.deepEqual(await page.locator(".ticket strong").allTextContents(),
                     ["Bronze", "Cobre", "Bronze", "Prata", "Ouro", "Diamante"]);
    assert.equal(await page.locator(".ticket .watermark path").count(), 6);
    assert.equal(await page.locator(".ticket small").first().textContent(), "×2");
    assert.match(await page.locator(".ticket").last().textContent(), /22 min 30 s/);
    assert.match(await page.locator(".ticket").last().getAttribute("href"), /seconds=1350&/);
    assert.match(await page.locator("#hint").textContent(), /Escolha/);
    assert.equal(await page.locator(".ticket").first().getAttribute("href"),
                 "doomtickettickets://wallet?seconds=300&site=video.test");
    console.log("PASS redirect, safe suffix matching, no private path, localized ticket options");
    await page.goto(testURL("m.video.test"));
    await page.getByText("m.video.test", {exact: true}).waitFor();
    await policy(sites, Date.now() + 4500, "en");
    await page.getByText("Your ticket is active.").waitFor();
    // Helium may reload an unpacked extension page after the policy file
    // changes. Check the resulting exception from a fresh tab.
    const unlockedPage = await context.newPage();
    await unlockedPage.goto(testURL("video.test"));
    assert.equal(await unlockedPage.locator("body").innerText(), "Allowed");
    console.log("PASS longest matching domain, dynamic policy update and live exception");
    await unlockedPage.evaluate(() => {
      const draft = document.createElement("textarea");
      draft.value = "Unsaved";
      document.body.append(draft);
    });
    await unlockedPage.getByText("Choose a ticket ↗").waitFor();
    assert.equal(await unlockedPage.locator("textarea").inputValue(), "Unsaved");
    await policy(sites, Date.now() + 3000);
    await sync();
    assert.equal(await unlockedPage.locator("dialog").count(), 0);
    assert.equal(await unlockedPage.locator("textarea").inputValue(), "Unsaved");
    console.log("PASS expiry cover and unlocking leave open drafts untouched");
    await unlockedPage.waitForTimeout(3500);
    await unlockedPage.goto(testURL("video.test"));
    await unlockedPage.getByText("video.test", {exact: true}).waitFor();
    console.log("PASS expiry without refresh from native app");
    await context.close();
    context = await start();
    const fresh = await context.newPage();
    fresh.setDefaultTimeout(9000);
    await fresh.goto(testURL("m.video.test"));
    await fresh.getByText("m.video.test", {exact: true}).waitFor({timeout: 6500});
    await rename(path.join(folder, "policy.json"), path.join(folder, "old-policy.json"));
    await fresh.waitForFunction(() => document.getElementById("hint")?.textContent.includes("settings") ||
      document.getElementById("hint")?.textContent.includes("ajustes"));
    await fresh.goto(testURL("music.video.test"));
    assert.match(fresh.url(), /ticket\.html\?site=video\.test$/);
    console.log("PASS browser rules survive unavailable policy");
    await policy([]);
    await fresh.waitForFunction(() => document.getElementById("site")?.textContent === "Sua carteira");
    await fresh.goto(testURL("video.test"));
    assert.equal(await fresh.locator("body").innerText(), "Allowed");
    console.log("PASS profile restart and reversible removal");
  } finally {
    await context?.close();
    server.close();
    await rm(temp, {recursive: true, force: true});
  }
}
test().catch(error => { console.error(error); process.exitCode = 1; });
