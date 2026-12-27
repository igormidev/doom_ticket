// The user's copy of this extension lives in Application Support. The Mac
// app atomically replaces policy.json. No listener, navigation history
// or account credential is needed to update the rules.
const dnr = chrome.declarativeNetRequest;
const ticketPage = chrome.runtime.getURL("ticket.html");
const sessionID = 1;
let queued;
let previous;
let expiryTimer;

function validSite(domain) {
  return typeof domain === "string" && domain.length <= 253 &&
    /^(?:[a-z\d](?:[a-z\d-]{0,61}[a-z\d])?\.)+[a-z][a-z\d-]{1,62}$/.test(domain);
}

async function readPolicy() {
  const result = await fetch(chrome.runtime.getURL("policy.json"), {cache: "no-store"});
  if (!result.ok) throw new Error("Missing policy");
  const data = await result.json();
  if (!Array.isArray(data.sites) || !data.sites.every(validSite) ||
      !Number.isSafeInteger(data.expires) || !Array.isArray(data.available)) {
    throw new Error("Invalid policy");
  }
  return data;
}

// DNR protects navigations. Reconcile already-open tabs too, without
// changing their URL, reading their contents or throwing away form edits.
async function reconcileTabs(oldSites, sites, unlocked, language) {
  const union = [...new Set([...oldSites, ...sites])].filter(validSite);
  if (!union.length) return;
  const tabs = await chrome.tabs.query({url: union.map(site => "*://*." + site + "/*")});
  await Promise.allSettled(tabs.map(tab => {
    if (!tab.url || !tab.id || tab.discarded) return;
    const host = new URL(tab.url).hostname.toLowerCase().replace(/\.$/, "");
    const match = sites.filter(site => host === site || host.endsWith("." + site))
      .sort((a, b) => b.length - a.length)[0];
    const cover = !unlocked && !!match;
    return chrome.scripting.executeScript({
      target: {tabId: tab.id},
      args: [host, cover, cover ? ticketPage + "?site=" + match : "", language === "pt"],
      func: (hostname, blocked, wallet, pt) => {
        if (location.hostname.toLowerCase().replace(/\.$/, "") !== hostname) return;
        // The isolated world retains only this extension's own overlay.
        const existing = globalThis.doomTicketCover;
        if (existing) {
          existing.close();
          existing.remove();
          delete globalThis.doomTicketCover;
        }
        if (!blocked) return;
        for (const media of document.querySelectorAll("video,audio")) media.pause();
        const dialog = document.createElement("dialog");
        dialog.style.cssText = "border:0;padding:0;margin:0;width:100vw;height:100vh;max-width:none;max-height:none;background:#151425;color:#fffcf0";
        const box = document.createElement("div");
        box.style.cssText = "display:grid;place-content:center;justify-items:center;gap:24px;height:100%;font:700 26px system-ui";
        box.textContent = "Doom Ticket";
        const link = document.createElement("a");
        link.textContent = pt ? "Escolher um bilhete ↗" : "Choose a ticket ↗";
        link.href = wallet;
        link.target = "_blank";
        link.rel = "noopener noreferrer";
        link.style.cssText = "font:600 17px system-ui;background:#ffc74d;color:#151425;text-decoration:none;padding:1em 1.3em;border-radius:12px";
        box.append(link);
        dialog.append(box);
        document.documentElement.append(dialog);
        globalThis.doomTicketCover = dialog;
        dialog.showModal();
      }
    });
  }));
}

async function apply() {
  let policy;
  try {
    policy = await readPolicy();
  } catch {
    // Even if the user removes the app or the policy becomes unreadable, a
    // temporary exception must not disable the previous rules indefinitely.
    await dnr.updateSessionRules({removeRuleIds: [sessionID]});
    previous = undefined;
    return {offline: true};
  }
  const {sites, expires} = policy;
  const unlocked = sites.length > 0 && expires > Date.now();
  const revision = JSON.stringify([sites, unlocked ? expires : 0, policy.language]);
  if (revision !== previous) {
    await chrome.action.setTitle({
      title: policy.language === "pt" ? "Ver o saldo de tempo disponível" : "Check available screen time"
    });
    const current = await dnr.getDynamicRules();
    const expected = sites.map((domain, index) => ({
      id: index + 1, priority: 1 + domain.split(".").length,
      action: {type: "redirect", redirect: {url: ticketPage + "?site=" + domain}},
      condition: {requestDomains: [domain], resourceTypes: ["main_frame"]}
    }));
    if (current.length !== expected.length || expected.some((rule, i) =>
      current[i].action.redirect?.url !== rule.action.redirect.url ||
      current[i].condition.requestDomains?.[0] !== rule.condition.requestDomains[0])) {
      await dnr.updateDynamicRules({removeRuleIds: current.map(r => r.id), addRules: expected});
    }
    const addRules = unlocked ? [{
      id: sessionID, priority: 1000, action: {type: "allow"},
      condition: {requestDomains: sites, resourceTypes: ["main_frame"]}
    }] : [];
    clearTimeout(expiryTimer);
    if (unlocked) {
      // The alarm survives worker suspension. For short tickets the timer
      // also checks expiry while the worker remains awake.
      await chrome.alarms.create("expiry", {when: expires});
      expiryTimer = setTimeout(refresh, Math.max(1, expires - Date.now() + 1));
    } else {
      await chrome.alarms.clear("expiry");
    }
    await dnr.updateSessionRules({removeRuleIds: [sessionID], addRules});
    const oldSites = current.flatMap(rule => rule.condition.requestDomains || []);
    await reconcileTabs(oldSites, sites, unlocked, policy.language);
    previous = revision;
  }
  return policy;
}

function refresh() {
  if (!queued) {
    queued = apply().catch(async () => {
      previous = undefined;
      await dnr.updateSessionRules({removeRuleIds: [sessionID]});
      return {offline: true};
    }).finally(() => { queued = undefined; });
  }
  return queued;
}

chrome.runtime.onMessage.addListener((message, sender, reply) => {
  if (message !== "refresh" || sender.id !== chrome.runtime.id ||
      sender.url?.split("?")[0] !== ticketPage) return false;
  refresh().then(reply, () => reply({offline: true}));
  return true;
});
chrome.action.onClicked.addListener(() => chrome.tabs.create({url: ticketPage}));
chrome.alarms.onAlarm.addListener(refresh);
chrome.windows.onFocusChanged.addListener(id => { if (id >= 0) refresh(); });
chrome.tabs.onActivated.addListener(refresh);
chrome.runtime.onInstalled.addListener(refresh);
chrome.runtime.onStartup.addListener(refresh);
chrome.alarms.get("policy").then(alarm => {
  if (!alarm) return chrome.alarms.create("policy", {periodInMinutes: 0.5});
});
refresh();
