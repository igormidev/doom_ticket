const entry = new URLSearchParams(location.search).get("site");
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

function render(policy) {
  const {sites = [], available = [], bonusSeconds, expires = 0, language, offline} = policy;
  const bonus = Number.isSafeInteger(bonusSeconds) && bonusSeconds >= 0;
  const pt = language === "pt" || (!language && navigator.language.startsWith("pt"));
  document.documentElement.lang = pt ? "pt-BR" : "en";
  const L = (en, br) => pt ? br : en;
  const domain = sites.includes(entry) ? entry : null;
  const open = !!domain && expires > Date.now();
  const revision = JSON.stringify([policy, open]);
  if (revision === previous) return;
  previous = revision;
  $("site").textContent = domain || L("Your wallet", "Sua carteira");
  $("tickets").replaceChildren();
  $("wallet").href = open ? "https://" + domain : "doomtickettickets://wallet" +
    (domain ? "?site=" + domain : "");
  $("wallet").textContent = (open ? L("Visit website", "Visitar site")
    : L("Open Doom Ticket", "Abrir Doom Ticket")) + " ↗";
  $("caption").textContent = L("Local copy · Open the Mac app to sync your balance.",
    "Cópia local · Abra o app no Mac para atualizar seu saldo.");
  if (offline) {
    $("hint").textContent = L("Can't read your settings. Prepare the extension again in Doom Ticket.",
      "Não foi possível ler os ajustes. Prepare a extensão de novo no Doom Ticket.");
  } else if (open) {
    $("hint").textContent = L("Your ticket is active.", "Seu bilhete está ativo.");
  } else if (!available.length && !bonus) {
    $("hint").textContent = L("No tickets left. Complete a task or habit to earn screen time.",
      "Seus bilhetes acabaram. Conclua uma tarefa ou hábito para ganhar tempo de tela.");
  } else {
    $("hint").textContent = L("Choose a ticket, then tear it in the Mac app.",
      "Escolha um bilhete e rasgue-o no app do Mac.");
    const counts = new Map();
    for (const seconds of available) {
      if (Number.isInteger(seconds) && seconds > 0 && seconds <= 1800) {
        counts.set(seconds, (counts.get(seconds) || 0) + 1);
      }
    }
    const choices = [...counts];
    if (bonus) choices.unshift([bonusSeconds, 1, true]);
    for (const [seconds, count, amethyst] of choices) {
      const link = document.createElement("a");
      link.href = "doomtickettickets://wallet?seconds=" + seconds + (amethyst ? "&bonus=1" : "") + (domain ? "&site=" + domain : "");
      link.className = "ticket";
      const metal = amethyst ? {en: "Bonus time", pt: "Tempo bônus", color: "#b885ff",
        path: "M32 3L51 20V44L32 61L13 44V20ZM13 20L25 24H39L51 20M13 44L25 40H39L51 44M32 3L25 24V40L32 61L39 40V24Z"}
        : metals.find(item => seconds < item.below);
      link.style.setProperty("--metal", metal.color);
      const mark = hallmark(metal);
      const watermark = mark.cloneNode(true);
      watermark.classList.add("watermark");
      const label = document.createElement("span");
      const name = document.createElement("strong");
      name.textContent = L(metal.en, metal.pt);
      const minutes = Math.floor(seconds / 60);
      const duration = [minutes ? minutes + " min" : "", seconds % 60 ? seconds % 60 + " s" : ""];
      label.append(name, seconds ? duration.filter(Boolean).join(" ") : "< 1 s");
      const badge = document.createElement("small");
      badge.textContent = "×" + count;
      link.append(mark, label, watermark, badge);
      $("tickets").append(link);
    }
  }
}

async function update() {
  if (reading || document.hidden) return;
  reading = true;
  try { render(await chrome.runtime.sendMessage("refresh")); }
  catch { render({offline: true}); }
  finally { reading = false; }
}
document.addEventListener("visibilitychange", update);
setInterval(update, 1000);
update();
