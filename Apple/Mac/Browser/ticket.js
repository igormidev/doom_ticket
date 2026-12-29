let entry;
let requestedAt;
const $ = id => document.getElementById(id);
let previous;
let reading = false;

// Same midpoint boundaries, palettes and 64-unit hallmarks as TicketMetal.swift.
const metals = [
  {below: 240, en: "Copper", pt: "Cobre", color: "#ff9973",
   path: "M32 4L56 17V45L32 59L8 45V17ZM8 17L32 31L56 17M32 31V59M19 17L32 11L45 17L32 24ZM16 29V40L24 45M41 39L48 35"},
  {below: 450, en: "Bronze", pt: "Bronze", color: "#dba66b",
   path: "M21 37L12 58L24 54L29 60L34 42M43 37L52 58L40 54L35 60L32 50" +
         "M32 4A19 19 0 1 1 32 42A19 19 0 1 1 32 4ZM32 12L35 19L43 20L37 26L39 33L32 29L25 33L27 26L21 20L29 19Z"},
  {below: 750, en: "Silver", pt: "Prata", color: "#c7d1e8",
   path: "M36 7C19 26 35 48 57 40C45 73 -12 45 36 7ZM48 6L51 15L59 18L51 21L48 30L45 21L37 18L45 15ZM18 5V13M14 9H22"},
  {below: 1350, en: "Gold", pt: "Ouro", color: "#ffc94d",
   path: "M32 18A14 14 0 1 1 32 46A14 14 0 1 1 32 18Z" + Array.from({length: 16}, (_, i) => {
     const angle = Math.PI * i / 8;
     const point = r => [32 + r * Math.cos(angle), 32 + r * Math.sin(angle)].join(" ");
     return "M" + point(20) + "L" + point(i % 2 ? 24 : 29);
   }).join("")},
  {below: Infinity, en: "Diamond", pt: "Diamante", color: "#70e0ff",
   path: "M5 24L17 9H47L59 24L32 57L5 24H59M17 9L21 24L32 57L43 24L47 9M21 24L32 9L43 24"}
];

function hallmark(metal) {
  const ns = "http://www.w3.org/2000/svg";
  const svg = document.createElementNS(ns, "svg");
  const path = document.createElementNS(ns, "path");
  svg.setAttribute("viewBox", "0 0 64 64");
  svg.setAttribute("aria-hidden", "true");
  path.setAttribute("d", metal.path);
  svg.append(path);
  return svg;
}

const amethyst = {
  en: "Bonus time", pt: "Tempo bônus",
  path: "M32 3L51 20V44L32 61L13 44V20ZM13 20L25 24H39L51 20M13 44L25 40H39L51 44M32 3L25 24V40L32 61L39 40V24Z"
};

// The Guard supplies the configured site. Never accept a destination from
// query parameters or spend a ticket from this page.
function configuredSite(entry) {
  if (typeof entry !== "string") return null;
  if (!/^[a-z0-9.-]+$/.test(entry) || !entry.includes(".")) return null;
  try {
    return new URL("https://" + entry).hostname === entry ? entry : null;
  } catch { return null; }
}

function walletLink(site, seconds, bonus) {
  const url = new URL("doomtickettickets://wallet");
  if (seconds) url.searchParams.set("seconds", seconds);
  if (bonus) url.searchParams.set("bonus", "1");
  if (site) url.searchParams.set("site", site);
  return url.href;
}

function ticket(site, seconds, count, bonus, L) {
  const ready = !bonus || seconds >= 60;
  const item = document.createElement(ready ? "a" : "div");
  if (ready) item.href = walletLink(site, seconds, bonus);
  item.className = bonus ? "ticket bonus" : "ticket";
  const metal = bonus ? amethyst : metals.find(item => seconds < item.below);
  if (!bonus) item.style.setProperty("--metal", metal.color);
  const mark = hallmark(metal);
  const watermark = mark.cloneNode(true);
  watermark.classList.add("watermark");
  const label = document.createElement("span");
  const name = document.createElement("strong");
  name.textContent = L(metal.en, metal.pt);
  const minutes = Math.floor(seconds / 60);
  const duration = [minutes ? minutes + " min" : "", seconds % 60 ? seconds % 60 + " s" : ""];
  label.append(name, seconds ? duration.filter(Boolean).join(" ") : "< 1 s");
  if (!ready) {
    const note = document.createElement("em");
    note.textContent = L("Collect 1 min to use", "Junte 1 min para usar");
    label.append(note);
  }
  const badge = document.createElement("small");
  badge.textContent = "×" + count;
  item.append(mark, label, watermark, badge);
  return item;
}

// Keep only a short-lived gesture timestamp in this tab. Other
// blocked tabs must not all reopen (and possibly start playing) on redemption.
document.addEventListener("click", event => {
  const link = event.target.closest("a");
  if (event.isTrusted && !event.defaultPrevented && !event.metaKey && !event.ctrlKey &&
      !event.shiftKey && link?.protocol === "doomtickettickets:" && entry) {
    requestedAt = Date.now();
  }
});

function render(policy) {
  const {available = [], bonusSeconds, expires, language, offline} = policy;
  const site = configuredSite(policy.site);
  entry = site;
  const active = !offline && Number.isSafeInteger(expires) && expires > Date.now();
  const pt = language === "pt" || (!language && navigator.language.startsWith("pt"));
  const L = (en, br) => pt ? br : en;
  const revision = JSON.stringify([site, active, pt, offline, available, bonusSeconds]);
  if (revision === previous) return;
  previous = revision;

  const destination = site && active ? "https://" + site + "/" : null;
  if (destination && requestedAt) {
    const age = Date.now() - requestedAt;
    requestedAt = null;
    if (age >= 0 && age < 120000) {
      location.replace(destination);
      return;
    }
  }

  document.documentElement.lang = pt ? "pt-BR" : "en";
  $("site").textContent = site || L("Your wallet", "Sua carteira");
  $("blocked").hidden = !site || active;
  $("reason").textContent = L("Site blocked", "Site bloqueado");
  document.title = (site || $("site").textContent) + " · Doom Ticket";
  $("tickets").replaceChildren();
  $("wallet").href = destination || walletLink(site);
  $("wallet").textContent = (destination ? L("Visit website", "Visitar site")
    : L("Open Doom Ticket", "Abrir Doom Ticket")) + " ↗";
  $("caption").textContent = !offline && !active
    ? L("Balance from the last Mac sync.", "Saldo da última sincronização no Mac.") : "";

  if (offline) {
    $("hint").textContent = L("Can’t read the Mac settings. Open Doom Ticket to sync again.",
      "Não foi possível ler os ajustes do Mac. Abra o Doom Ticket para sincronizar.");
    return;
  }
  if (active) {
    $("hint").textContent = L("Your ticket is active.", "Seu bilhete está ativo.");
    return;
  }

  const counts = new Map();
  for (const seconds of available) {
    if (Number.isInteger(seconds) && seconds > 0 && seconds <= 1800) {
      counts.set(seconds, (counts.get(seconds) || 0) + 1);
    }
  }
  const bonus = Number.isSafeInteger(bonusSeconds) && bonusSeconds >= 0;
  const usable = counts.size > 0 || (bonus && bonusSeconds >= 60);
  $("hint").textContent = usable
    ? L("Choose a ticket and tear it in the Mac app to unlock.",
      "Escolha um bilhete e rasgue-o no Mac para liberar o acesso.")
    : L("Complete a task or habit to earn screen time.",
      "Conclua uma tarefa ou hábito para ganhar tempo de tela.");
  if (bonus) $("tickets").append(ticket(site, bonusSeconds, 1, true, L));
  for (const [seconds, count] of counts) {
    $("tickets").append(ticket(site, seconds, count, false, L));
  }
}

async function update() {
  if (reading || document.hidden) return;
  reading = true;
  try {
    const reply = await fetch("wallet.json", {
      mode: "same-origin", credentials: "omit", cache: "no-store", redirect: "error",
      signal: AbortSignal.timeout(3000)
    });
    if (!reply.ok) throw new Error("Unavailable");
    render(await reply.json());
  }
  catch { render({offline: true}); }
  finally { reading = false; }
}
document.addEventListener("visibilitychange", update);
window.addEventListener("pageshow", update);
setInterval(update, 1000);
update();
