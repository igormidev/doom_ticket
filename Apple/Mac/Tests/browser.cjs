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
    assert.equal(JSON.parse(reply.split("\r\n\r\n")[1]).site, "video.test");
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
    assert.equal(await page.locator(".ticket").nth(2).getAttribute("href"),
      "doomtickettickets://wallet?seconds=300&site=video.test");
    assert.equal(await page.locator(".bonus").getAttribute("href"),
      "doomtickettickets://wallet?seconds=89&bonus=1&site=video.test");
    assert.match(await page.locator("#hint").textContent(), /Escolha/);
    if (process.env.DOOM_BROWSER_SCREENSHOT) {
      await page.screenshot({ path: process.env.DOOM_BROWSER_SCREENSHOT, fullPage: true });
    }
    await page.reload();
    await page.getByText("video.test", {exact: true}).waitFor();
    await page.setViewportSize({ width: 320, height: 650 });
    assert(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
    await configure({ bonusSeconds: 59, language: "en", available: [270] });
    await page.getByText("Collect 1 min to use").waitFor();
    assert.equal(await page.locator(".bonus").getAttribute("href"), null);
    assert.match(await page.locator("a.ticket").textContent(), /Bronze4 min 30 s/);
    await configure({ available: [], bonusSeconds: null });
    await page.getByText("Conclua uma tarefa ou hábito", { exact: false }).waitFor();
    assert.equal(await page.locator(".ticket").count(), 0);
    console.log("PASS manual reload, tickets, threshold, localization, 320px & empty state");

    const other = await context.newPage();
    await other.goto(target.href);
    await configure();
    await other.locator("a.ticket").first().waitFor();
    await page.bringToFront();
    // Prevent dispatch to the real OS after the app's own trusted click handler.
    await page.evaluate(() => window.addEventListener("click", e => e.preventDefault()));
    await page.route("https://video.test/", route => route.fulfill({ body: "Allowed", contentType: "text/plain" }));
    await page.locator("a.ticket").first().click();
    assert.equal(page.url(), target.href);
    assert.equal((await configure({ expires: Date.now() + 4500, language: "en" })).href, target.href);
    await page.getByText("Allowed").waitFor();
    assert.equal(page.url(), "https://video.test/");
    await other.bringToFront();
    await other.getByText("Your ticket is active.").waitFor();
    assert.equal(other.url(), target.href);
    assert.equal(await other.locator("#wallet").getAttribute("href"), "https://video.test/");
    await other.getByText("Site blocked").waitFor();
    await configure({ sites: [] });
    await other.getByText(/ajustes|settings/).waitFor();
    assert.equal(await other.locator(".ticket").count(), 0);
    assert.notEqual((await configure()).href, target.href);
    assert.match(await request(api, [header]), /^HTTP\/1.1 404/);
    assert.deepEqual(errors, []);
    console.log("PASS only clicked tab returns on active grant, natural expiry & removal invalidates old link");
  } finally {
    child?.stdin.end();
    await context?.close();
    await rm(temp, {recursive: true, force: true});
  }
}
test().catch(error => { console.error(error); process.exitCode = 1; });
