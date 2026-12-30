// Exercise the actual Guard web server in an isolated browser without extensions,
// Apple events, live network destinations, accounts, or writes to system settings.
const { chromium } = require("playwright");
const { mkdtemp, rm } = require("node:fs/promises");
const { spawn, execFileSync } = require("node:child_process");
const { createInterface } = require("node:readline");
const { once } = require("node:events");
const net = require("node:net");
const os = require("node:os");
const path = require("node:path");
const assert = require("node:assert/strict");

async function request(url, headers = [], target = url.pathname, method = "GET") {
  const client = net.connect(Number(url.port), "127.0.0.1");
  const reply = [];
  client.setTimeout(4000, () => client.destroy(new Error("Guard connection hung")));
  client.on("data", part => reply.push(part));
  const data = [method + " " + target + " HTTP/1.1", ...headers, "", ""].join("\r\n");
  // A header may arrive in a subsequent packet.
  client.write(data.slice(0, 5));
  client.write(data.slice(5));
  await once(client, "close");
  return Buffer.concat(reply).toString("utf8");
}

async function test() {
  const temp = await mkdtemp(path.join(os.tmpdir(), "doom-wallet-"));
  const root = path.resolve(__dirname, "../../..");
  const fixture = path.join(temp, "fixture");
  let child, context;
  try {
    execFileSync("swiftc", [
      "-swift-version", "5", "-warnings-as-errors", "Apple/Mac/BrowserPolicy.swift",
      "Apple/Mac/FocusPolicy.swift", "Apple/Guard/WalletServer.swift",
      "Apple/Guard/Tests/WalletFixture.swift", "-o", fixture
    ], { cwd: root, stdio: "inherit" });
    child = spawn(fixture, [path.join(root, "Apple/Mac/Browser")], { stdio: ["pipe", "pipe", "inherit"] });
    const lines = createInterface({ input: child.stdout })[Symbol.asyncIterator]();
    const configure = async changes => {
      const policy = {
        sites: ["video.test", "other.test"], available: [180, 300, 300, 600, 900, 1800],
        bonusSeconds: 89, language: "pt", expires: 0, ...changes
      };
      child.stdin.write(JSON.stringify(policy) + "\n");
      const { value, done } = await lines.next();
      assert(!done, "Fixture quit unexpectedly");
      return new URL(value);
    };
    const target = await configure();
    assert.equal(target.hostname, "127.0.0.1");
    assert.match(target.pathname, /^\/[0-9A-F-]{36}\/ticket\.html$/);
    const api = new URL("wallet.json", target);
    const header = "Host: " + target.host;
    const reply = await request(api, [header]);
    assert.match(reply, /^HTTP\/1.1 200 OK/);
    assert.match(reply, /Cache-Control: private, no-store/);
    assert.match(reply, /frame-ancestors 'none'/);
    assert.match(reply, /Referrer-Policy: no-referrer/);
    assert(!reply.includes("other.test"));
    const json = raw => JSON.parse(raw.split("\r\n\r\n")[1]);
    const snapshot = json(reply);
    assert.equal(snapshot.site, "video.test");
    assert.match(snapshot.revision, /^[A-F0-9-]{36}$/);
    const redeem = new URL("redeem", target);
    const origin = "Origin: " + target.origin;
    const same = "Sec-Fetch-Site: same-origin";
    const revision = "X-Doom-Revision: " + snapshot.revision;
    const choice = "X-Doom-Ticket: 300";
    const submit = headers => request(redeem, headers, redeem.pathname, "POST");
    for (const headers of [
      [header, origin, same, revision],
      [header, origin, same, choice],
      [header, origin, revision, choice],
      [header, same, revision, choice],
      [header, origin, same, revision, choice, choice],
      [header, origin, same, revision, choice, "Content-Length: 1"],
      [header, origin, same, revision, "X-Doom-Ticket: 0"],
      [header, origin, same, revision, "X-Doom-Ticket: 253402300800"],
      [header, origin, same, revision, "X-Doom-Ticket: bonus:-1"],
      [header, origin, "Sec-Fetch-Site: cross-site", revision, choice],
      [header, "Origin: https://hostile.test", same, revision, choice]
    ]) assert.match(await submit(headers), /^HTTP\/1.1 404/);
    assert.equal(json(await submit([header, origin, same, revision, "X-Doom-Ticket: 1"])).error, "stale");
    assert.equal(json(await submit([header, origin, same, revision, "X-Doom-Ticket: 1801"])).error, "stale");
    assert.deepEqual(json(await request(api, [header])), snapshot);
    for (const args of [
      [[]], [["Host: hostile.test"]], [[header, header]], [[header, "Origin: https://hostile.test"]],
      [[header, "Sec-Fetch-Site: cross-site"]], [[header, "Transfer-Encoding: chunked"]],
      [[header], "/wallet.json"], [[header], "/unknown/wallet.json"], [[header], api.pathname + "?site=evil.test"],
      [[header], api.pathname.replace("wallet.json", "../policy.json")], [[header], api.pathname, "POST"]
    ]) {
      const denied = await request(api, ...args);
      assert.match(denied, /^HTTP\/1.1 404/);
      assert(!denied.includes("video.test"));
    }
    console.log("PASS strict loopback wallet, allowed methods, headers, origin and isolated site capabilities");

    context = await chromium.launchPersistentContext(path.join(temp, "Profile"), {
      channel: "chromium", headless: true,
      executablePath: process.env.CHROMIUM_EXECUTABLE || undefined,
      args: ["--disable-extensions", "--host-resolver-rules=MAP *.test ~NOTFOUND", "--no-proxy-server"]
    });
    context.setDefaultTimeout(8000);
    const page = await context.newPage();
    const errors = [];
    page.on("pageerror", error => errors.push(error));
    await page.goto(target.href);
    await page.getByText("video.test", {exact: true}).waitFor();
    assert.deepEqual(await page.locator(".ticket strong").allTextContents(),
      ["Tempo bônus", "Cobre", "Bronze", "Prata", "Ouro", "Diamante"]);
    assert.equal(await page.locator(".ticket .watermark path").count(), 6);
    assert.equal(await page.locator(".ticket small").nth(2).textContent(), "×2");
    assert.equal(await page.locator("a[href]").count(), 0);
    assert.match(await page.locator("#hint").textContent(), /Escolha/);
    const posts = [];
    page.on("request", req => {
      if (req.method() === "POST") posts.push(req);
    });
    if (process.env.DOOM_BROWSER_SCREENSHOT) {
      await page.screenshot({ path: process.env.DOOM_BROWSER_SCREENSHOT, fullPage: true });
    }
    const bronze = page.locator("#tickets .ticket").filter({hasText: "Bronze"});
    const tear = page.locator("#tear");
    await bronze.click();
    await page.getByRole("button", {name: "Rasgar"}).waitFor();
    assert.equal(await page.locator("#preview .ticket").count(), 2);
    assert(await page.locator("#tickets").isHidden());
    if (process.env.DOOM_BROWSER_PREVIEW) {
      await page.evaluate(() => Promise.all(document.getAnimations().map(a => a.finished)));
      await page.screenshot({ path: process.env.DOOM_BROWSER_PREVIEW, fullPage: true });
    }
    await tear.evaluate(button => button.click()); // untrusted script
    await page.keyboard.press("Escape");
    assert(await bronze.isVisible());
    await bronze.click();
    await page.locator("#back").click();
    assert.equal(posts.length, 0);
    await page.reload();
    await page.getByText("video.test", {exact: true}).waitFor();
    await page.setViewportSize({ width: 320, height: 650 });
    const fits = () => page.evaluate(() => document.documentElement.scrollWidth <= innerWidth);
    assert(await fits());
    await bronze.click();
    assert(await fits());
    await configure({ bonusSeconds: 59, language: "en", available: [270] });
    await page.getByText("Collect 1 min to use").waitFor();
    assert(await page.locator(".bonus").isDisabled());
    assert(await tear.isHidden());
    assert.match(await page.locator("#notice").textContent(), /balance changed/);
    assert.match(await page.locator("button.ticket:enabled").textContent(), /Bronze4 min 30 s/);
    const changed = json(await request(api, [header]));
    assert.equal(json(await submit([header, origin, same, revision, choice])).error, "stale");
    assert.equal(json(await submit([header, origin, same, "X-Doom-Revision: " + changed.revision,
      "X-Doom-Ticket: bonus:59"])).error, "bonus_minimum");
    await configure({ available: [], bonusSeconds: null });
    await page.getByText("Conclua uma tarefa ou hábito", { exact: false }).waitFor();
    assert.equal(await page.locator(".ticket").count(), 0);
    console.log("PASS preview, cancel, stale selection, bonus threshold, localization, 320px & empty state");

    await configure();
    await page.setViewportSize({ width: 1200, height: 800 });
    const current = json(await request(api, [header]));
    await page.route(redeem.href, route => route.fulfill({ json: { ...current, error: "offline" } }), { times: 1 });
    await bronze.click();
    await tear.click();
    await page.locator("#notice").filter({ hasText: "Servidor indisponível" }).waitFor();
    assert.equal(page.url(), target.href);
    assert.equal(posts.length, 1);
    assert.equal(json(await request(api, [header])).expires, 0);

    const other = await context.newPage();
    other.on("pageerror", error => errors.push(error));
    await other.goto(target.href);
    await other.locator("#tickets .ticket").first().waitFor();
    await page.bringToFront();
    await page.route("https://video.test/", route => route.fulfill({ body: "Allowed", contentType: "text/plain" }));
    await bronze.click();
    await tear.dblclick();
    await page.getByText("Allowed").waitFor();
    assert.equal(page.url(), "https://video.test/");
    assert.equal(posts.length, 2);
    assert.equal(posts[1].url(), redeem.href);
    assert.equal(posts[1].headers()["x-doom-ticket"], "300");
    assert.equal(posts[1].postData(), null);
    const after = json(await request(api, [header]));
    assert.deepEqual(after.available, [180, 300, 600, 900, 1800]);
    assert.equal(after.bonusSeconds, 89);
    assert(after.expires > Date.now());
    const replay = "X-Doom-Revision: " + posts[1].headers()["x-doom-revision"];
    assert.equal(json(await submit([header, origin, same, replay, choice])).error, "stale");
    assert.equal(json(await submit([header, origin, same, "X-Doom-Revision: " + after.revision, choice])).error,
      "active_ticket");
    await other.bringToFront();
    await other.getByText("Tempo restante").waitFor();
    assert.equal(other.url(), target.href);
    assert.equal(await other.locator("#visit").getAttribute("href"), "https://video.test/");
    assert.match(await other.locator("#remaining").textContent(), /^[1-8]$/);
    assert.equal(await other.locator("#remaining").evaluate(el => el.style.color), "rgb(255, 98, 107)");
    console.log("PASS failure recovery, double click spends once, no replay, only successful tab returns");

    await configure({ expires: Date.now() + 200000, language: "en" });
    await other.getByText("Time left").waitFor();
    assert.match(await other.locator("#remaining").textContent(), /^3:(19|20)$/);
    await configure({ expires: Date.now() + 1352000, language: "en" });
    await other.waitForFunction(() => document.getElementById("remaining").style.color === "rgb(112, 224, 255)");
    await configure({ expires: Date.now() + 1600, language: "en" });
    await other.getByText("Site blocked").waitFor();
    await configure({ language: "en" });
    await other.reload();
    await other.emulateMedia({reducedMotion: "reduce"});
    await other.route("https://video.test/", route => route.fulfill({ body: "Allowed", contentType: "text/plain" }));
    await other.locator("#tickets .bonus").click();
    await other.getByRole("button", {name: "Tear ticket"}).click();
    await other.getByText("Allowed").waitFor();
    const bonus = json(await request(api, [header]));
    assert.equal(bonus.bonusSeconds, undefined);
    assert.deepEqual(bonus.available, snapshot.available);
    await configure({ available: [3240], bonusSeconds: 1, bonusPaused: true });
    await other.goto(target.href);
    await other.locator("#tickets .ticket").filter({hasText: "54 min"}).click();
    await other.getByRole("button", {name: "Rasgar"}).click();
    await other.getByText("Allowed").waitFor();
    const forged = json(await request(api, [header]));
    assert.deepEqual(forged.available, []);
    assert.equal(forged.bonusPaused, true);
    await configure({ available: [], bonusSeconds: 1, bonusPaused: true });
    await other.goto(target.href);
    await other.getByText("Pausado", {exact: true}).waitFor();
    assert.match(await other.locator("#hint").textContent(), /Escolha/);
    await other.locator("#tickets .bonus").click();
    await other.getByRole("button", {name: "Retomar"}).click();
    await other.getByText("Allowed").waitFor();
    const resumed = json(await request(api, [header]));
    assert.equal(resumed.bonusSeconds, undefined);
    assert.equal(resumed.bonusPaused, undefined);
    console.log("PASS forged 54-minute ticket and explicit one-second bonus resume");
    await configure({language: "en", expires: Date.now() + 8000});
    await other.goto(target.href);
    await other.getByText("Time left").waitFor();
    await configure({ sites: [] });
    await other.getByText(/Guard/).waitFor();
    assert.equal(await other.locator(".ticket").count(), 0);
    assert.notEqual((await configure()).href, target.href);
    assert.match(await request(api, [header]), /^HTTP\/1.1 404/);
    assert.deepEqual(errors, []);
    console.log("PASS timer, color, expiry, bonus redemption, reduced motion & invalidated old link");
  } finally {
    child?.stdin.end();
    await context?.close();
    await rm(temp, {recursive: true, force: true});
  }
}
test().catch(error => { console.error(error); process.exitCode = 1; });
