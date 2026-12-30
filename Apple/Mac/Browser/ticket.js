const $ = id => document.getElementById(id);
let view;
let selection;
let busy = false;
let reading;
let pt = navigator.language.startsWith("pt");
const L = (en, br) => pt ? br : en;
const local = { mode: "same-origin", credentials: "omit", cache: "no-store", redirect: "error" };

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
// query parameters, form input or a server-supplied redirect.
function configuredSite(entry) {
  if (typeof entry !== "string") return null;
  if (!/^[a-z0-9.-]+$/.test(entry) || !entry.includes(".")) return null;
  try {
    return new URL("https://" + entry).hostname === entry ? entry : null;
  } catch { return null; }
}

function metalFor(seconds) {
  return metals.find(item => seconds < item.below);
}

function ticket(seconds, count, bonus, preview = false) {
  const resume = bonus && view.canResume;
  const ready = !bonus || resume || seconds >= 60;
  const item = document.createElement(preview ? "div" : "button");
  if (!preview) {
    item.type = "button";
    item.disabled = !ready || !view.revision;
    item.addEventListener("click", () => choose(item, seconds, bonus));
  }
  item.className = bonus ? "ticket bonus" : "ticket";
  const metal = bonus ? amethyst : metalFor(seconds);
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
  if (!ready || resume) {
    const note = document.createElement("em");
    note.textContent = resume ? L("Paused", "Pausado")
      : L("Collect 1 min to use", "Junte 1 min para usar");
    label.append(note);
  }
  const badge = document.createElement("small");
  if (!preview) badge.textContent = "×" + count;
  item.append(mark, label, watermark, badge);
  return item;
}

function choose(button, seconds, bonus) {
  if (busy || selection || !view.revision || button.disabled) return;
  selection = { button, seconds, bonus, revision: view.revision, site: view.site };
  const main = ticket(seconds, 1, bonus, true);
  const stub = main.cloneNode(true);
  stub.setAttribute("aria-hidden", "true");
  $("preview").replaceChildren(main, stub);
  $("notice").textContent = "";
  const resume = bonus && view.canResume;
  $("hint").textContent = resume
    ? L("Continue with your remaining bonus time.", "Continue com o tempo bônus que restou.")
    : L("Time starts as soon as you tear.", "O tempo começa ao rasgar.");
  $("back").textContent = L("Back", "Voltar");
  $("tear").textContent = resume ? L("Resume", "Retomar") : L("Tear ticket", "Rasgar");
  $("tickets").hidden = true;
  $("confirm").hidden = false;
  $("back").focus();
}

function closePreview() {
  const button = selection?.button;
  selection = null;
  $("preview").replaceChildren();
  $("preview").classList.remove("torn");
  $("confirm").hidden = true;
  $("tickets").hidden = false;
  $("hint").textContent = view?.hint || "";
  button?.focus({ preventScroll: true });
}

function message(code) {
  switch (code) {
    case "unauthorized": return L("Sign in to Doom Ticket again.", "Entre novamente no Doom Ticket.");
    case "stale": return L("Your balance changed. Choose again.", "O saldo mudou. Escolha de novo.");
    case "busy": return L("A ticket is being processed.", "Um bilhete está sendo processado.");
    case "active_ticket": return L("A ticket is already active.", "Um bilhete já está ativo.");
    case "bonus_minimum": return L("Collect 1 min of bonus time.", "Junte 1 min de tempo bônus.");
    case "expired_ticket": return L("This ticket expired. Choose another.", "Este bilhete venceu. Escolha outro.");
    case "network": return L("Couldn’t confirm website access. Check the timer.",
      "Não foi possível confirmar o acesso. Confira o contador.");
    case "offline": return L("Can’t reach the server. Check your connection.",
      "Servidor indisponível. Confira sua conexão.");
    default: return L("Can’t reach the Guard. Reload the blocked site.",
      "O Guard não respondeu. Recarregue o site bloqueado.");
  }
}

function clock(expires) {
  const seconds = Math.ceil((expires - Date.now()) / 1000);
  const time = seconds < 60 ? String(seconds)
    : Math.floor(seconds / 60) + ":" + String(seconds % 60).padStart(2, "0");
  $("remaining").textContent = time;
  $("remaining").style.color = seconds < 240 ? "#ff626b" : metalFor(seconds).color;
  document.title = time + " · " + view.site + " · Doom Ticket";
}

function active(policy) {
  return Number.isSafeInteger(policy.expires) && policy.expires > Date.now();
}

function render(policy) {
  const site = configuredSite(policy.site);
  const {available = [], bonusSeconds, bonusPaused, expires, revision, language, error} = policy;
  const running = site && !error && active(policy);
  const key = JSON.stringify([site, running, available, bonusSeconds, bonusPaused, revision, language, error]);
  if (view?.key === key) {
    if (running) clock(expires);
    return;
  }
  const changed = selection != null;
  closePreview();
  pt = language ? language === "pt" : pt;
  view = { site, key, revision, canResume: bonusPaused === true && bonusSeconds > 0 };
  document.documentElement.lang = pt ? "pt-BR" : "en";
  $("site").textContent = site || L("Your wallet", "Sua carteira");
  document.title = $("site").textContent + " · Doom Ticket";
  $("blocked").hidden = !site || running;
  $("reason").textContent = L("Site blocked", "Site bloqueado");
  $("tickets").replaceChildren();
  $("lease").hidden = !running;
  $("visit").removeAttribute("href");
  $("notice").textContent = "";

  if (running) {
    $("hint").textContent = L("Time left", "Tempo restante");
    $("visit").href = "https://" + site + "/";
    $("visit").textContent = L("Visit website", "Visitar site") + " ↗";
    clock(expires);
    return;
  }
  if (!site || error || !revision) {
    $("hint").textContent = message(error);
    return;
  }
  const counts = new Map();
  for (const seconds of available) {
    if (Number.isSafeInteger(seconds) && seconds > 0) {
      counts.set(seconds, (counts.get(seconds) || 0) + 1);
    }
  }
  const bonus = Number.isSafeInteger(bonusSeconds) && bonusSeconds >= 0;
  view.hint = counts.size || (bonus && (bonusSeconds >= 60 || view.canResume))
    ? L("Choose a ticket to continue.", "Escolha um bilhete para continuar.")
    : L("Complete a task or habit to earn screen time.",
      "Conclua uma tarefa ou hábito para ganhar tempo de tela.");
  $("hint").textContent = view.hint;
  if (bonus) $("tickets").append(ticket(bonusSeconds, 1, true));
  for (const [seconds, count] of counts) $("tickets").append(ticket(seconds, count, false));
  if (changed) $("notice").textContent = message("stale");
}

// Only this explicit gesture can spend. Polls from this tab or another tab
// may show an active timer but must never navigate on their own.
async function tear(event) {
  if (!event.isTrusted || busy || !selection || document.hidden) return;
  const { seconds, bonus, site, revision } = selection;
  busy = true;
  reading?.abort();
  $("back").disabled = $("tear").disabled = true;
  $("tear").textContent = L("Unlocking…", "Liberando…");
  try {
    const reply = await fetch("redeem", {
      ...local, method: "POST",
      headers: { "X-Doom-Revision": revision, "X-Doom-Ticket": (bonus ? "bonus:" : "") + seconds },
      signal: AbortSignal.timeout(25000)
    });
    if (!reply.ok) throw new Error();
    const result = await reply.json();
    if (result.error || result.site !== site || !active(result)) {
      closePreview();
      if (result.site === site && !active(result)) render({ ...result, error: undefined });
      $("notice").textContent = message(result.error);
      return;
    }
    $("preview").classList.add("torn");
    $("tear").textContent = L("Unlocked", "Liberado");
    await Promise.allSettled($("preview").getAnimations({subtree: true}).map(a => a.finished));
    if (!document.hidden && active(result)) location.replace("https://" + site + "/");
    closePreview();
    render(result);
  } catch {
    closePreview();
    $("notice").textContent = message("network");
  } finally {
    busy = false;
    $("back").disabled = $("tear").disabled = false;
  }
}

async function update() {
  if (reading || busy || document.hidden) return;
  reading = new AbortController();
  try {
    const reply = await fetch("wallet.json", {
      ...local, signal: AbortSignal.any([reading.signal, AbortSignal.timeout(3000)])
    });
    if (!reply.ok) throw new Error();
    const result = await reply.json();
    if (!reading.signal.aborted) render(result);
  } catch {
    if (!reading.signal.aborted) render({ error: "unavailable" });
  } finally { reading = null; }
}

$("back").addEventListener("click", closePreview);
$("tear").addEventListener("click", tear);
document.addEventListener("keydown", event => {
  if (event.key === "Escape" && selection && !busy) closePreview();
});
document.addEventListener("visibilitychange", update);
window.addEventListener("pageshow", update);
setInterval(update, 1000);
update();
