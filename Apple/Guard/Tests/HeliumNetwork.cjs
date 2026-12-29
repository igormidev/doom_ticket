// Opt-in live check. Keep the host overrides inside a disposable Helium
// instance. Do not use cookies, credentials or a user's browser profile.
const { chromium } = require('playwright');
const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');

async function check() {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'guard-dns-'));
  let browser;
  try {
    const main = path.join(directory, 'main.swift');
    fs.writeFileSync(main, 'print(FocusPolicy.networkDomains(["youtube.com"]).joined(separator: ","))');
    const policy = path.join(directory, 'domains');
    execFileSync('swiftc', [path.resolve(__dirname, '../../Mac/FocusPolicy.swift'), main, '-o', policy]);
    const domains = execFileSync(policy, {encoding: 'utf8'}).trim().split(',');
    const rules = domains.map(name => 'MAP ' + name + ' ~NOTFOUND').join(', ');
    browser = await chromium.launch({
      executablePath: process.env.CHROMIUM_EXECUTABLE || '/Applications/Helium.app/Contents/MacOS/Helium',
      headless: false, // The Music site rejects the headless user agent.
      args: ['--mute-audio', '--disable-extensions', '--no-proxy-server', '--host-resolver-rules=' + rules]
    });
    const ctx = await browser.newContext();
    const page = await ctx.newPage();
    for (const host of ['youtube.com', 'www.youtube.com', 'm.youtube.com', 'youtu.be', 'www.youtube-nocookie.com']) {
      await assert.rejects(page.goto('https://' + host, {timeout: 9000}), /ERR_NAME_NOT_RESOLVED/);
    }
    console.log('PASS Helium prevented network access to five YouTube hosts with isolated resolver rules');
    const music = await ctx.newPage();
    await music.route('**/*', route => {
      const request = route.request();
      if (['media', 'image'].includes(request.resourceType()) ||
          new URL(request.url()).hostname.endsWith('.googlevideo.com')) return route.abort();
      return route.continue();
    });
    // Helium can restart the first navigation of a fresh profile.
    const visit = () => music.goto('https://music.youtube.com/', {waitUntil: 'commit', timeout: 30000});
    const response = await visit().catch(error => {
      if (!error.message.includes('ERR_ABORTED')) throw error;
      return visit();
    });
    assert.equal(new URL(music.url()).hostname, 'music.youtube.com');
    assert.equal(response.status(), 200);
    await music.waitForLoadState('domcontentloaded');
    await music.locator('ytmusic-app').first().waitFor({state:'attached', timeout: 10000});
    console.log('PASS live Music homepage loads in the same isolated Helium session');
    if (process.env.DOOM_TEST_PODCAST) {
      const id = process.env.DOOM_TEST_PODCAST;
      assert.match(id, /^[A-Za-z0-9_-]{11}$/);
      await music.unrouteAll();
      await music.goto('https://music.youtube.com/watch?v=' + id, {waitUntil: 'domcontentloaded'});
      const player = music.locator('video').first();
      await player.waitFor({state:'attached'});
      await music.waitForFunction(() => document.querySelector('video')?.readyState >= 2);
      const start = await player.evaluate(async el => {
        el.muted = true;
        await el.play();
        return el.currentTime;
      });
      await page.bringToFront();
      for (const host of ['www.youtube.com', 'm.youtube.com', 'youtu.be']) {
        await assert.rejects(page.goto('https://' + host), /ERR_NAME_NOT_RESOLVED/);
      }
      await music.waitForFunction(initial => {
        const el = document.querySelector('video');
        return el && !el.paused && !el.error && el.currentTime >= initial + 4;
      }, start, {timeout: 15000});
      assert.equal(new URL(music.url()).hostname, 'music.youtube.com');
      console.log('PASS podcast playback progressed for 4s while YouTube navigation was blocked');
    }
  } finally {
    await browser?.close();
    fs.rmSync(directory, {recursive:true, force:true});
  }
}
check().catch(error => { console.error(error.message); process.exitCode = 1; });
