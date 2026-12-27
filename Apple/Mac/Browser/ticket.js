const entry = new URLSearchParams(location.search).get("site");
const $ = id => document.getElementById(id);
let previous;
let reading = false;

function render(policy) {
  const {sites = [], available = [], expires = 0, language, offline} = policy;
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
  } else if (!available.length) {
    $("hint").textContent = L("No tickets left. Complete a goal to earn screen time.",
      "Seus bilhetes acabaram. Complete uma tarefa para ganhar tempo de tela.");
  } else {
    $("hint").textContent = L("Choose a ticket, then tear it in the Mac app.",
      "Escolha um bilhete e rasgue-o no app do Mac.");
    const counts = new Map();
    for (const seconds of available) {
      if (Number.isInteger(seconds) && seconds > 0 && seconds <= 1800) {
        counts.set(seconds, (counts.get(seconds) || 0) + 1);
      }
    }
    for (const [seconds, count] of counts) {
      const link = document.createElement("a");
      link.href = "doomtickettickets://wallet?seconds=" + seconds + (domain ? "&site=" + domain : "");
      link.className = "ticket";
      const minutes = Math.floor(seconds / 60);
      const duration = [minutes ? minutes + " min" : "", seconds % 60 ? seconds % 60 + " s" : ""];
      link.textContent = duration.filter(Boolean).join(" ");
      const badge = document.createElement("small");
      badge.textContent = "×" + count;
      link.append(badge);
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
