// The web client's page: applies the patches the engine sends and reports
// each event's path back (Parun.Web.Wire). The engine runs in a Web Worker
// (engine.js), so the page stays responsive while it works. The view's root
// is #app's only child, and paths count from it.
const root = document.getElementById("app");
const events = ["click", "input", "change"];
const engineUrl = new URL("./engine.js", import.meta.url);
// The query names the screen to open (Parun.Web.Route), which the engine
// reads once as its query's "query".
if (location.search) engineUrl.searchParams.set("query", location.search);
// A host's link (Parun.Web.Link) carries its code as its fragment, which the
// engine reads once as its query's "offer", and names the join screen for
// its game's stage as its query (Parun.Browser.linkHost).
const offered = location.hash.slice(1);
if (offered) engineUrl.searchParams.set("offer", offered);
// The auto-pass level last chosen (Parun.Web.Stops) starts the game.
const level = localStorage.getItem("parun-level");
if (level !== null) engineUrl.searchParams.set("level", level);
// Your name last chosen (Parun.Browser.keepName) names your seat.
const named = localStorage.getItem("parun-name");
if (named) engineUrl.searchParams.set("name", named);
// The build's version (script/web-parts.sh), told another player's page.
const version = document.getElementById("version").textContent;
engineUrl.searchParams.set("version", version);
const engine = new Worker(engineUrl, { type: "module" });
// The decks saved in this browser go to the engine first (engine.js), each
// kept as parun-deck:<slug>, with the game in progress kept as parun-game
// (Parun.Web.Link.saved), unless a link joins another browser's game.
const deckKey = "parun-deck:";
const gameKey = "parun-game";
engine.postMessage({ saved: Object.fromEntries(Object.keys(localStorage).filter((key) => key.startsWith(deckKey)).map((key) => [key.slice(deckKey.length), localStorage.getItem(key)])), game: offered ? "" : (localStorage.getItem(gameKey) ?? ""), event: localStorage.getItem("parun-event") ?? "" });
// Safari runs WebAssembly far slower outside a secure context (#8419), and
// plain http from a network address is not one.
if (!isSecureContext) document.getElementById("insecure").hidden = false;
// The engine's functions end in WebAssembly tail calls (flake.nix): this is the
// least module with one, a function that return_calls itself.
const tailCalling = new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 1, 4, 1, 96, 0, 0, 3, 2, 1, 0, 10, 6, 1, 4, 0, 18, 0, 11]);
if (!WebAssembly.validate(tailCalling)) document.getElementById("outdated").hidden = false;
// Once fetched, the engine is kept for later visits (sw.js).
if ("serviceWorker" in navigator && isSecureContext) navigator.serviceWorker.register("./sw.js").catch((problem) => console.warn(problem));

// The engine's load phases go to the console, and the loading screen says once
// the engine has arrived. A failure is said as it is, and stops the ring.
function note(line) {
  console.log(line);
  if (line.startsWith("compiled ")) {
    const doing = document.querySelector(".splash .load-progress p");
    if (doing) doing.textContent = "Starting the engine\u2026";
  } else if (line.startsWith("engine failed: ")) {
    const phase = document.getElementById("phase");
    if (phase) phase.textContent = line;
    document.querySelector(".splash .loading-ring")?.classList.add("stopped");
  }
}
// The module index.html compiles goes to the engine, and then to the service
// worker to keep, which was not yet running to do so on a first visit.
parunModule.compiled.then(
  (module) => {
    engine.postMessage({ module, file: parunModule.file });
    navigator.serviceWorker?.ready.then(({ active }) => active.postMessage({ keep: new URL(parunModule.file, location).href }));
  },
  (error) => note(`engine failed: ${error.message}`),
);

// A notice over the page until dismissed, with a button for what it asks, if
// anything; one saying the same is replaced.
const notices = document.getElementById("notices");
function notify(text, action) {
  for (const old of notices.children) if (old.firstChild.textContent === text) old.remove();
  const notice = document.createElement("div");
  const said = document.createElement("p");
  said.textContent = text;
  const dismiss = document.createElement("button");
  dismiss.type = "button";
  dismiss.textContent = "Dismiss";
  dismiss.addEventListener("click", () => notice.remove());
  notice.append(said, ...(action ? [action] : []), dismiss);
  notices.append(notice);
  return notice;
}
// A page left open, an installed app's above all, looks for a newer build as
// it loads, as it comes back into sight and hourly: version.txt, beside the
// page, says the version now served. One that cannot be read says nothing,
// and each newer one is told of once.
let newest = version;
function newer(a, b) {
  const [xs, ys] = [a, b].map((v) => v.split(".").map(Number));
  const at = xs.findIndex((x, i) => x !== (ys[i] ?? -1));
  return at >= 0 && xs[at] > (ys[at] ?? -1);
}
let offer = null;
async function lookForNewer() {
  try {
    const response = await fetch("./version.txt", { cache: "no-store" });
    const served = (await response.text()).trim();
    if (!response.ok || !/^\d+(\.\d+)*$/.test(served) || !newer(served, newest)) return;
    newest = served;
  } catch {
    return;
  }
  const reload = document.createElement("button");
  reload.type = "button";
  reload.className = "primary";
  reload.textContent = "Reload";
  offer?.remove();
  offer = notify("A newer version of Parun is out.", reload);
  const said = offer.querySelector("p");
  let warned = false;
  reload.addEventListener("click", async () => {
    // A game another build played is not picked up (Parun.Web.Link.unsaved),
    // and one with another page loses its connection.
    if (!warned && (localStorage.getItem(gameKey) !== null || links.size > 0)) {
      warned = true;
      said.textContent = "Reloading now loses the game in progress.";
      reload.textContent = "Reload anyway";
      return;
    }
    reload.disabled = true;
    // The page itself afresh, past the browser's cache and the service
    // worker's (sw.js), which the reload may otherwise read.
    await fetch(location.pathname, { cache: "reload" }).catch((problem) => console.warn(problem));
    location.reload();
  });
}
lookForNewer();
setInterval(lookForNewer, 60 * 60 * 1000);
document.addEventListener("visibilitychange", () => {
  if (!document.hidden) lookForNewer();
});

// The settings menu: theme (the system's unless one is picked), card size
// and motion, each kept and applied as an attribute of the page's root. It
// opens from the game's turn bar (data-settings), else from its own button.
const settingsButton = document.getElementById("settings-button");
const settings = document.getElementById("settings");
const dark = matchMedia("(prefers-color-scheme: dark)");
const systemTheme = () => (dark.matches ? "dark" : "light");
const chosen = { theme: localStorage.getItem("parun-theme") ?? "system", density: document.documentElement.dataset.density, motion: document.documentElement.dataset.motion, notify: localStorage.getItem("parun-notify") === "on" && "Notification" in window && Notification.permission === "granted" ? "on" : "off" };
for (const [name, value] of Object.entries(chosen)) {
  const input = settings.querySelector(`input[name="${name}"][value="${value}"]`);
  if (input) input.checked = true;
}
settings.addEventListener("change", async ({ target }) => {
  // The focus follows the choice a click makes, as the arrow keys move it,
  // so the ring never marks a choice but the one made (Safari leaves the
  // focus where it was on a click).
  target.focus();
  if (target.name === "notify") {
    // Turning notifications on asks the browser's permission, once.
    const allowed = target.value === "on" && "Notification" in window && (Notification.permission === "granted" || (await Notification.requestPermission()) === "granted");
    localStorage.setItem("parun-notify", allowed ? "on" : "off");
    settings.querySelector(`input[name="notify"][value="${allowed ? "on" : "off"}"]`).checked = true;
  } else if (target.name === "theme") {
    if (target.value === "system") localStorage.removeItem("parun-theme");
    else localStorage.setItem("parun-theme", target.value);
    document.documentElement.dataset.theme = target.value === "system" ? systemTheme() : target.value;
  } else {
    localStorage.setItem(`parun-${target.name}`, target.value);
    document.documentElement.dataset[target.name] = target.value;
  }
});
dark.addEventListener("change", () => {
  if (localStorage.getItem("parun-theme") === null) document.documentElement.dataset.theme = systemTheme();
});
// The button the menu opens from: the turn bar's during a game.
function gear() {
  return root.querySelector("[data-settings]") ?? settingsButton;
}
// Ties the menu to the button it opens from, which a patch may have
// replaced, and offers Concede during a game: enabled where the view gives
// the turn bar's button a "concede" event, while the seat has priority.
function syncSettings() {
  const from = gear();
  for (const button of new Set([settingsButton, from])) button.setAttribute("aria-expanded", String(!settings.hidden && button === from));
  if (from === settingsButton) settings.removeAttribute("style");
  else {
    const box = from.getBoundingClientRect();
    settings.style.position = "fixed";
    settings.style.top = `${box.bottom + 6}px`;
    settings.style.right = `${document.documentElement.clientWidth - box.right}px`;
    settings.style.bottom = "auto";
  }
  const conceding = root.querySelector("[data-concede]");
  const playing = root.querySelector("main.game:not(.replay)") !== null;
  leave.hidden = !playing;
  leaveButton.disabled = root.querySelector("[data-home]") === null;
  document.getElementById("table-item").hidden = root.querySelector("[data-table]") === null;
  // A spectator (Parun.Web.Spectator) has no seat to concede, and holds up no
  // one unless this page hosts the game.
  const watching = root.querySelector("main.spectating") !== null;
  const goesOn = root.querySelector("main.spectating:not(.hosting)") !== null;
  document.getElementById("leave-waits").hidden = goesOn;
  document.getElementById("leave-goes-on").hidden = !goesOn;
  concede.hidden = !playing || watching;
  concedeButton.disabled = conceding === null;
  document.getElementById("concede-why").hidden = conceding !== null;
  if (settings.hidden || conceding === null) askConcede(false);
}
function openSettings(open) {
  settings.hidden = !open;
  syncSettings();
  if (open) settings.querySelector("input:checked")?.focus();
}
settingsButton.addEventListener("click", () => openSettings(settings.hidden));
document.addEventListener("click", (event) => {
  if (!settings.hidden && !event.target.closest(".chrome, [data-settings]")) openSettings(false);
  // A click in the card sheet, or on something the page just removed (the
  // sheet's close button), leaves the log as it was.
  if (!event.target.isConnected || event.target.closest?.(".sheet-backdrop")) return;
  for (const open of root.querySelectorAll("details.auto-pass[open], details.log[open]")) if (!(open.closest(".turn-now") ?? open).contains(event.target)) open.open = false;
  // The phases, beside the turn that is the log's button, open it too.
  const log = event.target.closest?.(".turn-now")?.querySelector("details.log");
  if (log && !log.contains(event.target)) log.open = !log.open;
  // So does the sheet beside a card, but a control's click keeps it.
  if (inspecting.matches && !event.target.closest("button, summary, input, select, textarea, a, label, dialog, .chrome")) openSheet()?.querySelector("button.close")?.click();
});
// The log opens below the turn bar (style.css's .log-panel).
root.addEventListener(
  "toggle",
  (event) => {
    if (!event.target.matches?.("details.log") || !event.target.open) return;
    const bar = root.querySelector(".turn-bar");
    if (bar) root.style.setProperty("--log-top", `${Math.max(0, bar.getBoundingClientRect().bottom)}px`);
    else root.style.removeProperty("--log-top");
  },
  true,
);
document.addEventListener("keydown", (event) => {
  if (event.key === "Escape" && !settings.hidden) {
    event.preventDefault();
    openSettings(false);
    gear().focus();
  }
});
// Leaving for the home screen goes through the turn bar's menu button,
// which carries the game's "home" event while the seat is asked.
// This event, "table" and "concede" come from the menu, outside the view, so
// carry no version.
const leave = settings.querySelector(".leave");
const leaveButton = document.getElementById("leave-button");
function goes(button, type) {
  button.addEventListener("click", () => {
    const leaving = root.querySelector(`[data-${type}]`);
    if (leaving === null) return;
    openSettings(false);
    document.body.classList.add("busy");
    engine.postMessage({ type, path: pathOf(leaving), value: "" });
  });
}
goes(leaveButton, "home");
goes(document.getElementById("table-button"), "table");
// Conceding asks first, in the menu: the button gives way to the question
// and its own Concede and Cancel.
const concede = settings.querySelector(".concede");
const concedeButton = document.getElementById("concede-button");
const concedeConfirm = document.getElementById("concede-confirm");
function askConcede(open) {
  concedeConfirm.hidden = !open;
  concedeButton.hidden = open;
}
concedeButton.addEventListener("click", () => {
  if (root.querySelector("[data-concede]") === null) return;
  askConcede(true);
  document.getElementById("concede-no").focus();
});
document.getElementById("concede-no").addEventListener("click", () => {
  askConcede(false);
  concedeButton.focus();
});
document.getElementById("concede-yes").addEventListener("click", () => {
  const conceding = root.querySelector("[data-concede]");
  openSettings(false);
  if (conceding === null) return;
  document.body.classList.add("busy");
  engine.postMessage({ type: "concede", path: pathOf(conceding), value: "" });
});

const svgNamespace = "http://www.w3.org/2000/svg";

// The elements built by the patch being applied that ask, as they arrive,
// for the focus (data-focus) or to be scrolled into view (data-reveal).
let arrived = [];

// Writes a prop. An input's value and checkedness stop following their
// attributes once the user has touched the control, so those go in as DOM
// properties too, and only when they differ, to leave a caret where it is.
// A pile the view holds open (Parun.Web.Board's opening) is afterwards as
// the player left it: open if it was before and they have not closed it.
const heldOpen = new WeakMap();
function setProp(element, name, value) {
  if (name === "open" && element.tagName === "DETAILS") heldOpen.set(element, element.open);
  element.setAttribute(name, value);
  if (name === "value" && ["INPUT", "TEXTAREA", "SELECT"].includes(element.tagName)) {
    if (!typedOver(element, value) && element.value !== value) element.value = value;
  } else if ((name === "checked" && element.tagName === "INPUT") || (name === "selected" && element.tagName === "OPTION")) {
    if (!element[name]) element[name] = true;
  }
}

// Removes a prop, with the property that setProp wrote beside it.
function removeProp(element, name) {
  const stays = name === "open" && element.tagName === "DETAILS" && element.open && heldOpen.get(element);
  element.removeAttribute(name);
  if (stays) element.open = true;
  if (name === "value" && ["INPUT", "TEXTAREA"].includes(element.tagName)) {
    if (element.value !== "") element.value = "";
  } else if ((name === "checked" && element.tagName === "INPUT") || (name === "selected" && element.tagName === "OPTION")) {
    if (element[name]) element[name] = false;
  }
}

// A node and its children; an svg and everything in it in SVG's namespace.
function build(node, svg = false) {
  if ("text" in node) return document.createTextNode(node.text);
  const inSvg = svg || node.tag === "svg";
  const element = inSvg ? document.createElementNS(svgNamespace, node.tag) : document.createElement(node.tag);
  for (const [name, value] of node.props) setProp(element, name, value);
  if (element.hasAttribute("data-focus") || element.hasAttribute("data-reveal")) arrived.push(element);
  for (const child of node.children) element.append(build(child, inSvg));
  return element;
}

// Whether a new child of this element belongs in SVG's namespace.
function inSvg(parent) {
  return parent?.namespaceURI === svgNamespace;
}

function at(path) {
  let node = root.firstChild;
  for (const index of path) node = node.childNodes[index];
  return node;
}

// Each seat's life as the page shows it, by seat.
function lives() {
  return new Map(Array.from(root.querySelectorAll("[data-seat-life]"), (box) => [box.dataset.seatLife, Number(box.textContent)]));
}

// A life total that changed floats its difference up from the total. A
// screen with no totals (the hand-off) takes away those still floating.
function floatChanges(before) {
  if (root.querySelector("[data-seat-life]") === null) for (const delta of document.querySelectorAll(".float-delta")) delta.remove();
  for (const box of root.querySelectorAll("[data-seat-life]")) {
    const was = before.get(box.dataset.seatLife);
    const now = Number(box.textContent);
    if (was === undefined || was === now) continue;
    const rect = (centre(box) ? box : (tabOf(box.dataset.seatLife) ?? box)).getBoundingClientRect();
    const delta = document.createElement("div");
    delta.className = `float-delta ${now > was ? "gain" : "loss"}`;
    delta.textContent = `${now > was ? "+" : "\u2212"}${Math.abs(now - was)}`;
    delta.setAttribute("aria-hidden", "true");
    delta.style.left = `${rect.left + rect.width / 2}px`;
    delta.style.top = `${rect.top}px`;
    document.body.append(delta);
    delta.addEventListener("animationend", () => delta.remove());
    setTimeout(() => delta.remove(), 2000);
  }
}

// While the page is out of sight, a decision waiting for the player marks
// the tab's title, and notifies where the player turned that on.
const title = document.title;
let told = false;
function announce() {
  const prompt = root.querySelector(".prompt");
  const waiting = prompt !== null && prompt.querySelector(".waiting") === null && prompt.querySelector("button") !== null;
  if (!document.hidden || !waiting || told) return;
  told = true;
  document.title = `\u25CF Your turn \u00B7 ${title}`;
  if (localStorage.getItem("parun-notify") === "on" && "Notification" in window && Notification.permission === "granted") {
    const heading = prompt.querySelector("h2")?.textContent ?? "It's your decision.";
    new Notification("Parun", { body: heading, icon: "./icon.png", tag: "parun-turn" });
  }
}
document.addEventListener("visibilitychange", () => {
  if (!document.hidden) {
    told = false;
    document.title = title;
  }
});

// The version of the view the page shows (Parun.Web.Wire), sent with each
// event made on it, so the engine finds the element it was made on (Parun.Web.Wire.eventAt).
let shownVersion = 0;

// Whether a line typed ("change") waits for its answer, and whether a button
// tapped since does too, as one tapped straight from the box it was typed in:
// the engine answers each in turn, so the first answer leaves the button busy.
let typedWaits = false;
let tapWaits = false;

// An event answered: the page no longer busy, with no button left pending,
// unless a tap still waits.
function idle() {
  typedWaits = false;
  if (tapWaits) {
    tapWaits = false;
    return;
  }
  document.body.classList.remove("busy");
  for (const pending of root.querySelectorAll('button[aria-busy="true"]')) pending.removeAttribute("aria-busy");
}

// A tile a view moves slides from where it was (FLIP): its centre before
// the patches, against its centre after, played back on `translate` over
// the lift it has (a hand's playable tile). The keyed patches keep a tile's
// node while it stays in its zone. One that changes zones is a new node,
// whose data-from names the objects it was (Parun.Web.Card.objectData): it
// slides from where the first of those still shown was, over the board,
// morphing from its size as a ghost of each old tile flies into its own (a
// meld's cards into the one permanent; a melded permanent into each card it
// splits into, each its own ghost), or grows from
// the zone chip whose data-gave names it (Parun.Web.Card.traffic). One
// with neither enters instead (style.css's enter). A tile that leaves for a
// zone chip's data-took flies there as a ghost, a copy outside the view's
// paths (at), and fades. A move between two chips, a tile at neither end,
// flies as a card back from the chip whose data-gave names what it made to
// the one whose data-got does. A group (a pile, or a permanent and its
// attachments) slides as one: a tapped pile turns as a group, and a tile's
// translate inside it would run along the turn.
const slideMotion = matchMedia("(prefers-reduced-motion: no-preference)");
const slideTiles = ".table .group, .table .card:not(.group > .card), .table .stack-item, .hand-cards > .card";
const slides = new WeakMap();
// Weight: a move starts fast and settles (style.css's --settle), a card
// landing on the battlefield carries a little past and back, its size and
// fade settling without it (an overshoot there squashes it), a ghost
// gathers speed into its chip, and a longer trip takes longer, within
// bounds.
const settle = "cubic-bezier(0.2, 0.8, 0.2, 1)";
const landing = "cubic-bezier(0.3, 1.15, 0.55, 1)";
const gather = "cubic-bezier(0.5, 0, 0.8, 0.4)";
function travel(dx, dy, shortest, longest) {
  return Math.round(Math.min(longest, shortest + Math.hypot(dx, dy) * 0.3));
}

// An element's centre, none where it is not rendered: a closed pile's
// tiles keep a box under content-visibility.
function centre(element) {
  if (element.checkVisibility?.() === false) return null;
  const rect = element.getBoundingClientRect();
  if (rect.width === 0 && rect.height === 0) return null;
  return { x: rect.left + rect.width / 2, y: rect.top + rect.height / 2 };
}

// The chip whose list (data-took or data-gave) names the object.
function chipNaming(list, object) {
  return root.firstChild?.querySelector?.(`[${list}~="${object}"]`) ?? null;
}

// Each slidable tile's centre, each shown object's tile by its id, and the
// objects the chips' data-gave name.
function tilePlaces() {
  const tiles = new Map();
  const objects = new Map();
  const gave = new Set();
  if (!slideMotion.matches || document.hidden) return { tiles, objects, gave };
  for (const tile of root.querySelectorAll(slideTiles)) {
    const place = centre(tile);
    if (place) tiles.set(tile, place);
  }
  for (const element of root.querySelectorAll("[data-object]")) {
    const place = centre(element);
    if (place) objects.set(element.dataset.object, { element, place, width: element.offsetWidth, height: element.offsetHeight });
  }
  for (const chip of root.querySelectorAll("[data-gave]")) for (const id of chip.dataset.gave.split(" ")) gave.add(id);
  return { tiles, objects, gave };
}

function slide({ tiles, objects, gave }) {
  if (objects.size === 0) return;
  const kept = [];
  const moved = [];
  // A new tile's object, slid as the tile: from the objects it was, else
  // from the chip that gave it.
  const arrive = (tile, object) => {
    if (!object || objects.has(object.dataset.object)) return;
    const was = (object.dataset.from?.split(" ") ?? []).flatMap((id) => objects.get(id) ?? []);
    if (was.length > 0) {
      moved.push([tile, was[0].place, object, "tile", was]);
      return;
    }
    const chip = chipNaming("data-gave", object.dataset.object);
    const place = chip && centre(chip);
    if (place) moved.push([tile, place, object, "chip"]);
  };
  for (const tile of root.querySelectorAll(slideTiles)) {
    if (!tiles.has(tile)) {
      arrive(tile, tile.matches("[data-object]") ? tile : tile.querySelector(":scope > [data-object]"));
      continue;
    }
    kept.push([tile, tiles.get(tile), tile, null]);
    // An attachment arriving under a host that stays slides by itself.
    if (tile.matches(".group")) for (const rider of tile.querySelectorAll(":scope > .card + .card")) arrive(rider, rider);
  }
  for (const [tile] of kept) slides.get(tile)?.cancel();
  const moves = [];
  for (const [tile, was, object, across, old] of [...kept, ...moved]) {
    const now = centre(object);
    if (!now) continue;
    const dx = was.x - now.x;
    const dy = was.y - now.y;
    // Still where it was, and so is every other tile it was.
    const still = (place) => Math.abs(place.x - now.x) < 1 && Math.abs(place.y - now.y) < 1;
    if (still(was) && (across !== "tile" || old.every((source) => still(source.place)))) continue;
    const lift = getComputedStyle(tile).translate;
    const [x = "0px", y = "0px"] = lift === "none" ? [] : lift.split(" ");
    moves.push([tile, x, y, dx, dy, across, old, now, object]);
  }
  for (const [tile, x, y, dx, dy, across, old, now, object] of moves) {
    const duration = across ? travel(dx, dy, 260, 460) : travel(dx, dy, 140, 320);
    const easing = across && tile.closest(".battlefield") ? landing : settle;
    if (across) for (const entrance of tile.getAnimations({ subtree: true })) if (entrance.animationName === "enter") entrance.cancel();
    const from = { translate: `calc(${x} + ${dx}px) calc(${y} + ${dy}px)` };
    const to = { translate: `${x} ${y}` };
    if (across) from.zIndex = to.zIndex = 10;
    if (across === "chip") from.scale = "0.3";
    if (across === "tile") {
      const width = object.offsetWidth;
      const height = object.offsetHeight;
      if (width > 0 && height > 0) {
        from.scale = `${old[0].width / width} ${old[0].height / height}`;
        from.opacity = 0;
        to.scale = "1";
        to.opacity = 1;
        for (const source of old) fly(source.element, source.place, source.width, source.height, now, { scale: `${width / source.width} ${height / source.height}`, duration, easing: settle });
      }
    }
    // The position on its own easing; the size and the fade on settle.
    const { scale: fromScale, opacity: fromOpacity, ...fromPlace } = from;
    const { scale: toScale, opacity: toOpacity, ...toPlace } = to;
    slides.set(tile, tile.animate([fromPlace, toPlace], { duration, easing }));
    if (fromScale !== undefined || fromOpacity !== undefined) {
      const shape = (scale, opacity) => ({ ...(scale !== undefined && { scale }), ...(opacity !== undefined && { opacity }) });
      tile.animate([shape(fromScale, fromOpacity), shape(toScale ?? "1", toOpacity ?? 1)], { duration, easing: settle });
    }
  }
  // A tile gone for a zone chip, its object no tile's data-from, flies to
  // the chip.
  const landed = new Set(Array.from(root.querySelectorAll("[data-from]"), (element) => element.dataset.from.split(" ")).flat());
  for (const [id, { element, place, width, height }] of objects) {
    if (element.isConnected || landed.has(id) || !element.matches(".card, .stack-item")) continue;
    const chip = chipNaming("data-took", id);
    const target = chip && centre(chip);
    if (target) fly(element, place, width, height, target, { scale: "0.3", duration: travel(target.x - place.x, target.y - place.y, 220, 380), easing: gather });
  }
  // A move new since the last view between two chips, its object shown at
  // neither end (a hidden zone, or a closed pile), flies from chip to chip,
  // each card a beat after the last so a batch reads as its count.
  const shown = (id) => {
    const element = root.querySelector(`[data-object="${id}"]`);
    return element !== null && centre(element) !== null;
  };
  let beat = 0;
  for (const receiver of root.querySelectorAll("[data-got]")) {
    const took = receiver.dataset.took?.split(" ") ?? [];
    receiver.dataset.got.split(" ").forEach((id, i) => {
      if (gave.has(id) || objects.has(took[i]) || shown(id)) return;
      const giver = chipNaming("data-gave", id);
      const from = giver && centre(giver);
      const to = centre(receiver);
      if (!from || !to) return;
      flyBack(from, to, Math.min(beat, 8) * 70);
      beat += 1;
    });
  }
}

// A card back flying from one chip's centre to another's, growing on the
// way and shrinking into the target, after the delay given.
function flyBack(from, to, delay) {
  const ghost = document.createElement("button");
  ghost.className = "card back ghost";
  ghost.setAttribute("aria-hidden", "true");
  ghost.tabIndex = -1;
  ghost.inert = true;
  Object.assign(ghost.style, { left: "0", top: "0", opacity: "0" });
  root.append(ghost);
  const width = ghost.offsetWidth;
  const height = ghost.offsetHeight;
  Object.assign(ghost.style, { left: `${from.x - width / 2}px`, top: `${from.y - height / 2}px` });
  const dx = to.x - from.x;
  const dy = to.y - from.y;
  const flight = ghost.animate(
    [
      { translate: "0 0", scale: "0.3", opacity: 0 },
      { offset: 0.2, opacity: 1 },
      { offset: 0.5, scale: "0.6" },
      { offset: 0.8, opacity: 1 },
      { translate: `${dx}px ${dy}px`, scale: "0.3", opacity: 0 },
    ],
    { duration: travel(dx, dy, 300, 520), delay, easing: settle, fill: "backwards" },
  );
  flight.finished.then(
    () => ghost.remove(),
    () => ghost.remove(),
  );
}

// A ghost of the tile flying from its place to the target, scaled there
// and faded out, in the time and the easing given.
function fly(element, place, width, height, target, { scale, duration, easing }) {
  const ghost = element.cloneNode(true);
  for (const tagged of [ghost, ...ghost.querySelectorAll("[data-object]")]) {
    tagged.removeAttribute("data-object");
    tagged.removeAttribute("data-from");
  }
  ghost.classList.add("ghost");
  ghost.setAttribute("aria-hidden", "true");
  ghost.inert = true;
  Object.assign(ghost.style, { left: `${place.x - width / 2}px`, top: `${place.y - height / 2}px`, width: `${width}px`, height: `${height}px` });
  root.append(ghost);
  const dx = target.x - place.x;
  const dy = target.y - place.y;
  const flight = ghost.animate(
    [
      { translate: "0 0", scale: "1", opacity: 1 },
      { translate: `${dx}px ${dy}px`, scale, opacity: 0 },
    ],
    { duration, easing },
  );
  flight.finished.then(
    () => ghost.remove(),
    () => ghost.remove(),
  );
}

// Arrows from each tile to what it targets, attacks or blocks
// (Parun.Web.Card.objectData), and dashed ones to what a question's picks
// so far would have it do (Parun.Web.Card.proposing), drawn over the board
// in a layer outside the view's paths (at), and redrawn while the board
// moves: through each view's slides, and on a scroll or a resize.
const pointerKinds = [
  ["data-targets", "target", false],
  ["data-attacks", "attack", false],
  ["data-blocks", "block", false],
  ["data-proposed-targets", "target", true],
  ["data-proposed-attacks", "attack", true],
  ["data-proposed-blocks", "block", true],
];
let pointerLayer = null;
let pointersUntil = 0;
let pointerFrame = 0;

// Several opponents on a narrow screen show one at a time, by its tab
// (Parun.Web.Board's seatTabs; style.css). The one shown stays, by its seat,
// until its tab is not there, another is tapped, or a question or an attack
// newly comes to another and not to it.
let shownSeat = null;
let seatsAsked = [];
function showSeat() {
  const tabs = Array.from(root.querySelectorAll("[data-seat-tab]"));
  if (tabs.length === 0) return;
  const asked = tabs.filter((tab) => tab.matches(".asked, .fighting")).map((tab) => tab.dataset.seatTab);
  const fresh = asked.find((seat) => !seatsAsked.includes(seat));
  seatsAsked = asked;
  if (fresh !== undefined && !asked.includes(shownSeat)) shownSeat = fresh;
  if (!tabs.some((tab) => tab.dataset.seatTab === shownSeat)) shownSeat = tabs[0].dataset.seatTab;
  for (const tab of tabs) tab.setAttribute("aria-selected", String(tab.dataset.seatTab === shownSeat));
  for (const seat of root.querySelectorAll(".opponents > .seat")) seat.toggleAttribute("data-shown", seatOf(seat) === shownSeat);
}

// The player whose side of the table the element is on.
function seatOf(element) {
  return element.closest(".seat")?.querySelector("[data-seat-life]")?.dataset.seatLife;
}

// The tab standing in for a seat it hides, where tabs show.
function tabOf(seat) {
  const tab = seat === undefined ? null : root.querySelector(`[data-seat-tab="${seat}"]`);
  return tab && centre(tab) ? tab : null;
}

// What a token names, shown: an object's tile, or the pile it is hidden
// in, or a seat by its name and life, or the tab of the seat it is on.
function pointerEnd(token) {
  const scope = root.firstChild;
  if (!scope?.querySelector) return null;
  const element = token.startsWith("p") ? scope.querySelector(`[data-seat-life="${token.slice(1)}"]`)?.closest(".who") : scope.querySelector(`[data-object="${token}"]`);
  if (!element) return tabOf(token.startsWith("p") ? token.slice(1) : undefined);
  if (centre(element)) return element;
  const pile = element.closest("details")?.querySelector(":scope > summary");
  return pile && centre(pile) ? pile : tabOf(seatOf(element));
}

// The part of an element its clipping ancestors (any overflow but visible,
// such as a scrolled stack lane or battlefield) and the viewport leave in
// view: its rect clamped into each one's padding box, so a part scrolled
// out collapses onto the edge nearest it. Also the innermost such ancestor,
// and whether nothing of the element was left in view.
function shownRect(element) {
  const rect = element.getBoundingClientRect();
  let [left, top, right, bottom] = [rect.left, rect.top, rect.right, rect.bottom];
  let clipper = null;
  const clip = (x0, y0, x1, y1, clipsX, clipsY) => {
    if (clipsX) [left, right] = [Math.min(Math.max(left, x0), x1), Math.min(Math.max(right, x0), x1)];
    if (clipsY) [top, bottom] = [Math.min(Math.max(top, y0), y1), Math.min(Math.max(bottom, y0), y1)];
  };
  for (let box = element.parentElement; box && box !== document.body && box !== document.documentElement; box = box.parentElement) {
    const style = getComputedStyle(box);
    if (style.display === "contents") continue;
    const clipsX = style.overflowX !== "visible";
    const clipsY = style.overflowY !== "visible";
    if (clipsX || clipsY) {
      const outer = box.getBoundingClientRect();
      const x0 = outer.left + box.clientLeft;
      const y0 = outer.top + box.clientTop;
      clip(x0, y0, x0 + box.clientWidth, y0 + box.clientHeight, clipsX, clipsY);
      clipper ??= box;
    }
    // A fixed box escapes the clipping of the boxes it sits in.
    if (style.position === "fixed") break;
  }
  clip(0, 0, innerWidth, innerHeight, true, true);
  const hidden = (right - left) * (bottom - top) === 0 && rect.width * rect.height > 0;
  return { rect: new DOMRect(left, top, right - left, bottom - top), clipper, hidden };
}

// Where the line from the rect's centre toward the point leaves the rect.
function rectEdge(rect, toward) {
  const x = rect.left + rect.width / 2;
  const y = rect.top + rect.height / 2;
  const dx = toward.x - x;
  const dy = toward.y - y;
  const t = Math.min(dx === 0 ? 1 : rect.width / 2 / Math.abs(dx), dy === 0 ? 1 : rect.height / 2 / Math.abs(dy), 1);
  return { x: x + dx * t, y: y + dy * t };
}

function pointerLayerFor() {
  if (pointerLayer?.isConnected) return pointerLayer;
  pointerLayer = document.createElementNS(svgNamespace, "svg");
  pointerLayer.classList.add("pointers");
  pointerLayer.setAttribute("aria-hidden", "true");
  const defs = document.createElementNS(svgNamespace, "defs");
  for (const kind of new Set(pointerKinds.map(([, kind]) => kind))) {
    const marker = document.createElementNS(svgNamespace, "marker");
    for (const [name, value] of Object.entries({ id: `pointer-${kind}`, class: kind, viewBox: "0 0 10 10", refX: "8", refY: "5", markerWidth: "4", markerHeight: "4", orient: "auto-start-reverse" })) marker.setAttribute(name, value);
    const head = document.createElementNS(svgNamespace, "path");
    head.setAttribute("d", "M0 0L10 5L0 10Z");
    marker.append(head);
    defs.append(marker);
  }
  pointerLayer.append(defs);
  root.append(pointerLayer);
  return pointerLayer;
}

function drawPointers() {
  const scope = root.firstChild;
  const lines = [];
  if (scope?.querySelectorAll) {
    for (const [attribute, kind, proposed] of pointerKinds) {
      for (const source of scope.querySelectorAll(`[${attribute}]`)) {
        const start = centre(source) ? source : tabOf(seatOf(source));
        if (!start) continue;
        const from = shownRect(start);
        for (const token of source.getAttribute(attribute).split(" ")) {
          const end = pointerEnd(token);
          if (end && end !== start) lines.push([kind, proposed, from, shownRect(end)]);
        }
      }
    }
  }
  if (lines.length === 0) {
    pointerLayer?.remove();
    pointerLayer = null;
    return;
  }
  const layer = pointerLayerFor();
  for (const old of layer.querySelectorAll(":scope > path")) old.remove();
  for (const [kind, proposed, source, end] of lines) {
    const [from, to] = [source.rect, end.rect];
    const toCentre = { x: to.left + to.width / 2, y: to.top + to.height / 2 };
    const fromCentre = { x: from.left + from.width / 2, y: from.top + from.height / 2 };
    // Both ends scrolled out past the same edge: nothing of it is in view.
    if (source.hidden && end.hidden && Math.hypot(toCentre.x - fromCentre.x, toCentre.y - fromCentre.y) < 24) continue;
    let a;
    let b;
    let c;
    if (source.clipper !== null && source.clipper === end.clipper && Math.min(from.right, to.right) - Math.max(from.left, to.left) > 0) {
      // Tiles in one column of one scrolled list (the stack): a loop out
      // past their sides, on the side with room, rather than a short line
      // across the tiles between them. The curve bulges half its control
      // point's reach, so a narrow screen's loop stays on it.
      const [leftmost, rightmost] = [Math.min(from.left, to.left), Math.max(from.right, to.right)];
      const right = innerWidth - rightmost >= leftmost;
      const room = right ? innerWidth - rightmost : leftmost;
      a = { x: right ? from.right : from.left, y: fromCentre.y };
      b = { x: right ? to.right : to.left, y: toCentre.y };
      const reach = Math.max(8, Math.min(64, Math.max(32, Math.abs(b.y - a.y) / 2), 2 * (room - 4)));
      c = { x: right ? rightmost + reach : leftmost - reach, y: (a.y + b.y) / 2 };
    } else {
      a = rectEdge(from, toCentre);
      b = rectEdge(to, fromCentre);
      // A gentle bow, to one side of the straight line.
      const bow = 0.18;
      c = { x: (a.x + b.x) / 2 - (b.y - a.y) * bow, y: (a.y + b.y) / 2 + (b.x - a.x) * bow };
    }
    const path = document.createElementNS(svgNamespace, "path");
    path.setAttribute("class", proposed ? `${kind} proposed` : kind);
    path.setAttribute("d", `M${a.x} ${a.y}Q${c.x} ${c.y} ${b.x} ${b.y}`);
    path.setAttribute("marker-end", `url(#pointer-${kind})`);
    layer.append(path);
  }
}

// Redraws the arrows every frame for a while (a view's slides), then once.
function followPointers(milliseconds) {
  pointersUntil = Math.max(pointersUntil, performance.now() + milliseconds);
  if (pointerFrame) return;
  const step = () => {
    drawPointers();
    pointerFrame = performance.now() < pointersUntil ? requestAnimationFrame(step) : 0;
  };
  pointerFrame = requestAnimationFrame(step);
}
addEventListener("resize", () => followPointers(0));
addEventListener("scroll", () => followPointers(0), { capture: true, passive: true });

function apply(json) {
  idle();
  const { version, patches } = JSON.parse(json);
  shownVersion = version;
  const places = tilePlaces();
  const hadSheet = root.querySelector(".sheet-backdrop:not(.peek) .sheet") !== null;
  const before = lives();
  const docked = dockHeight();
  const focused = document.activeElement;
  // Where in a sheet the focus is, which its tabs coming with the printed
  // texts would otherwise take.
  const held = [".sheet-actions button", "button.close"].find((part) => focused?.matches?.(`.sheet ${part}`));
  arrived = [];
  unkey();
  for (const patch of patches) {
    const node = at(patch.path);
    switch (patch.op) {
      case "replace":
        node.replaceWith(build(patch.node, inSvg(node.parentNode)));
        break;
      case "set":
        setProp(node, patch.name, patch.value);
        break;
      case "remove":
        removeProp(node, patch.name);
        break;
      case "append":
        node.append(...patch.nodes.map((child) => build(child, inSvg(node))));
        break;
      case "truncate":
        while (node.childNodes.length > patch.count) node.lastChild.remove();
        break;
      case "arrange": {
        const current = Array.from(node.childNodes);
        node.replaceChildren(...patch.sources.map((source) => ("kept" in source ? current[source.kept] : build(source.node, inSvg(node)))));
        // A box typed in that moved with its keyed section is typed in still.
        if (focused?.isConnected && focused !== document.activeElement && focused.matches("input, textarea")) focused.focus({ preventScroll: true });
        break;
      }
      default:
        throw new Error(`unknown patch ${patch.op}`);
    }
  }
  holdDock(docked);
  showSeat();
  foldFeet();
  syncSheet();
  // A preview the view no longer shows previews again when its card is next
  // focused.
  if (root.querySelector(".sheet-backdrop.peek") === null) peeking = null;
  castPending();
  placePeek();
  placeSheet();
  syncSettings();
  floatChanges(before);
  announce();
  rekey();
  playOn();
  tickClocks();
  slide(places);
  followPointers(400);
  for (const element of arrived) {
    if (!element.isConnected) continue;
    if (element.hasAttribute("data-reveal")) element.scrollIntoView({ block: "nearest", behavior: "smooth" });
    if (element.hasAttribute("data-focus")) element.focus({ preventScroll: element.hasAttribute("data-reveal") });
  }
  arrived = [];
  // A sheet that just opened takes the focus, on its first action, but not on
  // always passing for an ability (Parun.Web.Question's sheetFor); closed,
  // it gives the focus back to the card that had it.
  const sheet = openSheet();
  if (sheet && !hadSheet) {
    returnTo = focused?.matches?.(".card, .stack-item, [data-read], .read") ? focused : null;
    sheet.querySelector(".sheet-actions button:not(.yielding), button.close")?.focus({ preventScroll: true });
  } else if (sheet && held && !document.activeElement?.matches(`.sheet ${held}`)) {
    sheet.querySelector(held)?.focus({ preventScroll: true });
  } else if (!sheet && hadSheet) {
    if (returnTo?.isConnected) returnTo.focus({ preventScroll: true });
    returnTo = null;
  }
}

// A tile's foot (Parun.Web.Card's tile) keeps to one line: the badges it has
// no room for, last first, are held back (data-folded) and counted after the
// rest (style.css's data-more). One left alone is cut short (data-tight)
// before it goes too. Every foot is measured, then every one changed, so a
// board of them lays out once for each badge held back.
function fold(feet) {
  const measured = Array.from(feet, (foot) => ({ foot, badges: Array.from(foot.querySelectorAll(":scope > .badge")), held: 0 })).filter(({ badges }) => badges.length > 0);
  for (const { foot, badges } of measured) {
    foot.removeAttribute("data-more");
    foot.removeAttribute("data-tight");
    for (const badge of badges) badge.removeAttribute("data-folded");
  }
  let over = measured;
  for (;;) {
    over = over.filter(({ foot, badges, held }) => held < badges.length && foot.scrollWidth > foot.clientWidth);
    if (over.length === 0) return;
    for (const entry of over) {
      const { foot, badges } = entry;
      if (entry.held === badges.length - 1 && !foot.hasAttribute("data-tight")) {
        foot.setAttribute("data-tight", "");
        continue;
      }
      foot.removeAttribute("data-tight");
      entry.held += 1;
      badges[badges.length - entry.held].setAttribute("data-folded", "");
      foot.setAttribute("data-more", entry.held);
    }
  }
}
// A foot folds again when its width changes: the window's or the cards' size,
// or a pile or a seat hidden until now.
const footWidths = new ResizeObserver((entries) => fold(entries.map(({ target }) => target)));
const feetWatched = new WeakSet();
function foldFeet() {
  const feet = root.querySelectorAll(".card > .tile-foot");
  fold(feet);
  for (const foot of feet) {
    if (feetWatched.has(foot)) continue;
    feetWatched.add(foot);
    footWidths.observe(foot);
  }
}

// A running clock (Parun.Web.Clock) counts down to its data-ends, in
// milliseconds since the epoch, between the views the engine sends; a part
// second counts whole, as the engine shows it.
function tickClocks() {
  for (const clock of root.querySelectorAll(".clock[data-ends]")) {
    const left = Math.ceil(Math.max(0, Number(clock.dataset.ends) - Date.now()) / 1000);
    const time = clock.querySelector(".clock-time");
    const shown = `${Math.floor(left / 60)}:${String(left % 60).padStart(2, "0")}`;
    if (time !== null && time.textContent !== shown) time.textContent = shown;
    clock.classList.toggle("low", left < 60);
  }
}
setInterval(tickClocks, 250);

// A replay playing by itself (Parun.Web.Replay's "autoplaying") presses its
// next step a second after each position shows, holding while a card is
// open over the table; the engine stops it at the end.
const playInterval = 1000;
let playTimer = null;
function playOn() {
  clearTimeout(playTimer);
  playTimer = null;
  if (root.querySelector("main.replay.autoplaying") === null) return;
  playTimer = setTimeout(() => {
    playTimer = null;
    if (openSheet()) return;
    root.querySelector('main.replay.autoplaying .step-buttons button[aria-label="Next position"]:not(:disabled)')?.click();
  }, playInterval);
}

// While the game goes on without the seat (Parun.Web.Question.watching), the
// dock keeps the height it had, so on a phone the hand and board above it hold
// still through a pass of many steps; the next question sizes it afresh.
function dock() {
  return root.querySelector("main.game > .side");
}

function dockHeight() {
  return dock()?.getBoundingClientRect().height ?? 0;
}

function holdDock(height) {
  const side = dock();
  if (!side) return;
  if (side.querySelector(".prompt .waiting")) side.style.minHeight = `${height}px`;
  else side.style.removeProperty("min-height");
}

// The child indices from the view's root to the node, dotted; null outside it.
function pathOf(target) {
  const path = [];
  for (let node = target; node !== root.firstChild; node = node.parentNode) {
    if (node === root || node === null) return null;
    path.unshift(Array.prototype.indexOf.call(node.parentNode.childNodes, node));
  }
  return path.join(".");
}

// Typing faster than the engine answers: one letter is sent at a time, and the
// box typed in since is sent as it then stands once that one is answered. Sent
// each at once, they are answered out of order, and an answer to an early one
// would take back the letters after it (setProp). A line dropped unanswered
// (Parun.Browser.flush) holds the next back no longer than this.
const typedWait = 1000;
let typingWaits = 0;
let typedSince = null;
// The box last sent, and what it held each time it was, one box after another.
let sentBox = null;
let sentValues = [];
function awaitTyped(box) {
  sentValues = box === sentBox ? [...sentValues, box.value] : [box.value];
  sentBox = box;
  clearTimeout(typingWaits);
  typingWaits = setTimeout(answerTyped, typedWait);
}
function answerTyped() {
  const box = typedSince;
  if (sendTyped()) awaitTyped(box);
  else {
    clearTimeout(typingWaits);
    typingWaits = 0;
  }
}

// Whether this value is only what the box being typed in held some letters ago,
// as a view drawn on the way to the answer shows.
function typedOver(box, value) {
  return box === typedSince || (box === sentBox && box === document.activeElement && sentValues.slice(0, -1).includes(value));
}

// Sends the box typed in since, if any, before anything after it.
function sendTyped() {
  const box = typedSince;
  typedSince = null;
  const path = box && pathOf(box);
  if (!path) return false;
  engine.postMessage({ type: "input", version: shownVersion, path, value: box.value });
  return true;
}

for (const type of events) {
  root.addEventListener(type, (event) => {
    const path = pathOf(event.target);
    if (path === null) return;
    // The turn bar's settings button opens the menu, the page's own.
    if (type === "click" && event.target.closest("[data-settings]")) {
      openSettings(settings.hidden);
      return;
    }
    // So does which opponent's side shows.
    const tab = type === "click" ? event.target.closest("[data-seat-tab]") : null;
    if (tab) {
      shownSeat = tab.dataset.seatTab;
      showSeat();
      followPointers(0);
      return;
    }
    // A Copy button copies its box (Parun.Web.Element's copyable); the
    // engine has nothing to do with it.
    const copying = type === "click" ? event.target.closest("[data-copy]") : null;
    if (copying) {
      copy(copying);
      return;
    }
    // An auto-pass setting tapped is kept for the next game; a preset closes
    // the menu.
    const chosen = type === "click" ? event.target.closest("[data-level]") : null;
    if (chosen) {
      localStorage.setItem("parun-level", chosen.dataset.level);
      if (chosen.closest(".presets")) chosen.closest("details.auto-pass").open = false;
    }
    // A tap shows the page busy until the engine next patches it, and a
    // button that answers (data-pending) pending: style.css words it, so the
    // view the engine diffs against (Parun.Browser.render) stays the page's.
    const tapped = type === "click" ? event.target.closest("button") : null;
    if (type === "change") typedWaits = true;
    if (tapped) {
      // So does a way to pass, in the same menu, but not an ability cleared
      // from those always passed for.
      if (!chosen && !tapped.closest(".yields") && tapped.closest("details.auto-pass")) tapped.closest("details.auto-pass").open = false;
      tapWaits = typedWaits;
      document.body.classList.add("busy");
      if (tapped.hasAttribute("data-pending")) tapped.setAttribute("aria-busy", "true");
    }
    // A file chosen is sent as its text (Parun.Web.Replay's MkImportFile),
    // the box cleared so choosing it again sends it again.
    if (type === "change" && event.target.matches?.('input[type="file"]')) {
      const file = event.target.files?.[0];
      event.target.value = "";
      const version = shownVersion;
      if (file) file.text().then((text) => engine.postMessage({ type, version, path, value: text }));
      return;
    }
    if (type === "input" && typingWaits) {
      if (typedSince !== event.target) sendTyped();
      typedSince = event.target;
      return;
    }
    sendTyped();
    if (type === "input") awaitTyped(event.target);
    engine.postMessage({ type, version: shownVersion, path, value: String(event.target.value ?? "") });
    // A typed line is sent once; the box is ready for the next. A filter
    // (an "input" handler) keeps what is typed.
    if (type === "change" && event.target.dataset.clear !== undefined) event.target.value = "";
  });
}

// Enter in a box naming a button (data-enter) presses it, as a form's
// submit button would.
root.addEventListener("keydown", (event) => {
  if (event.key !== "Enter" || event.isComposing || !event.target.matches?.("[data-enter]")) return;
  const button = document.getElementById(event.target.dataset.enter);
  if (button === null || button.disabled) return;
  event.preventDefault();
  button.click();
});

// A read-only box (a link or code to send) is selected whole when focused
// or tapped, so one copy takes all of it; selecting on the click too keeps
// Safari, which clears a selection made on focus, from dropping it.
for (const type of ["focusin", "click"]) {
  root.addEventListener(type, (event) => {
    if (event.target.matches?.("input[readonly], textarea[readonly]")) event.target.select();
  });
}

// Copies the box a Copy button names, and says so on the button for a
// moment; where the clipboard is refused, the box is left selected.
async function copy(button) {
  const box = document.getElementById(button.dataset.copy);
  if (box === null) return;
  box.select();
  try {
    await navigator.clipboard.writeText(box.value);
  } catch {
    if (!document.execCommand("copy")) return;
  }
  button.dataset.copied = "";
  setTimeout(() => delete button.dataset.copied, 1500);
}

// What previews: a card, or a prompt's option that stands for one
// (Parun.Web.Question's withReader).
const previewed = ".card, .stack-item, [data-read]";
// A pointer resting on one (a mouse, not a finger) previews its sheet
// almost at once, and leaving the card ends the preview (Parun.Web.Card's
// "peek" and "unpeek"). Where the sheet of the card tapped opens beside it
// (placeSheet), a card the keyboard focuses previews too, until the focus
// leaves the cards.
const hovering = matchMedia("(hover: hover) and (pointer: fine)");
const inspecting = matchMedia("(min-width: 600px) and (min-height: 521px)");
let resting = null;
let peeking = null;
// Where the pointer last was on the card previewed (placePeek); null for a
// card focused.
let pointer = null;
function peek(card, at) {
  if (!card.isConnected || drag !== null || root.querySelector(".sheet-backdrop:not(.peek)")) return;
  const path = pathOf(card);
  if (path === null) return;
  peeking = card;
  pointer = at;
  engine.postMessage({ type: "peek", version: shownVersion, path, value: "" });
}
// Any card's "unpeek" ends the preview, so it skips the version check.
function unpeek(card) {
  peeking = null;
  const path = pathOf(card);
  if (path !== null) engine.postMessage({ type: "unpeek", path, value: "" });
}
// Ends whatever preview shows, through its card or, where a patch replaced
// that, any card; whether one showed.
function endPeek() {
  if (root.querySelector(".sheet-backdrop.peek") === null) {
    peeking = null;
    return false;
  }
  const from = peeking?.isConnected ? peeking : cards()[0];
  if (from) unpeek(from);
  else peeking = null;
  return true;
}
root.addEventListener("pointerover", (event) => {
  const card = event.target.closest?.(previewed);
  if (!hovering.matches || event.pointerType === "touch" || !card || card === resting) return;
  resting = card;
  const at = { x: event.clientX, y: event.clientY };
  // A moment, so a pointer sweeping across the hand previews less of it.
  setTimeout(() => {
    if (resting === card) peek(card, at);
  }, 60);
});
root.addEventListener("pointermove", (event) => {
  if (peeking === null || pointer === null || !peeking.contains(event.target)) return;
  pointer = { x: event.clientX, y: event.clientY };
  placePeek();
});
root.addEventListener("pointerout", (event) => {
  const card = event.target.closest?.(previewed);
  if (!card || card.contains(event.relatedTarget)) return;
  if (resting === card) resting = null;
  // The card previewed, or the one a patch put in its place.
  if (pointer !== null && (peeking === card || (peeking !== null && !peeking.isConnected))) unpeek(card);
});
// A press elsewhere, or a pointer the browser takes over (a long press, a
// drag), ends a preview; a tap on the card opens its sheet in its place.
root.addEventListener("pointerdown", (event) => {
  if (pointer !== null && !peeking?.contains(event.target)) endPeek();
});
root.addEventListener("pointercancel", () => {
  if (pointer !== null) endPeek();
});
// The pointer's preview sat beside where the pointer was before the window
// changed size.
window.addEventListener("resize", () => {
  if (pointer !== null) endPeek();
});
root.addEventListener("focusin", (event) => {
  const card = event.target.closest?.(previewed);
  if (inspecting.matches && card && card !== peeking && !card.closest(".sheet-backdrop") && event.target.matches(":focus-visible")) peek(card, null);
});
root.addEventListener("focusout", (event) => {
  const card = event.target.closest?.(previewed);
  if (card && peeking === card && pointer === null && !event.relatedTarget?.closest?.(previewed)) unpeek(card);
});

// The words a reminder explains (Parun.Web.Mana's oracle) show it while
// focused (style.css). A pointer resting on them shows it too, until it leaves
// the whole text, so no line moves under it on its way to the next.
const reminding = ".oracle, .card-reading, .pack-card";
root.addEventListener("pointerover", (event) => {
  if (event.pointerType !== "touch") event.target.closest?.(".reminded")?.classList.add("shown");
});
root.addEventListener("pointerout", (event) => {
  const text = event.target.closest?.(reminding);
  if (!text || text.contains(event.relatedTarget)) return;
  for (const words of text.querySelectorAll(".reminded.shown")) words.classList.remove("shown");
});
// A tap focuses them, and one elsewhere ends that, which Safari leaves undone.
document.addEventListener("click", (event) => {
  const words = event.target.closest?.(".reminded[tabindex]");
  if (words) words.focus({ preventScroll: true });
  else if (document.activeElement?.matches(".reminded") && event.detail > 0) document.activeElement.blur();
});

// A long press on one (a finger can't rest on it) or a right click
// opens its sheet without what a tap does (Parun.Web.Card's "read", on what
// is marked data-read), so a card a prompt picks is read before it is
// picked; the click ending the press is dropped, wherever the sheet put it.
const holdTime = 450;
const holdSlop = 10;
// The press under way: where it began, and its timer.
let hold = null;
let dropClick = false;
function readCard(card) {
  const path = card.isConnected ? pathOf(card) : null;
  if (path === null) return;
  endPeek();
  anchorTo(card);
  engine.postMessage({ type: "read", version: shownVersion, path, value: "" });
}
function letGo() {
  if (hold === null) return;
  clearTimeout(hold.timer);
  hold = null;
}
root.addEventListener("pointerdown", (event) => {
  letGo();
  const card = event.target.closest?.("[data-read]");
  if (event.pointerType === "mouse" || !card || card.closest(".sheet-backdrop")) return;
  const timer = setTimeout(() => {
    hold = null;
    dropClick = true;
    readCard(card);
  }, holdTime);
  hold = { id: event.pointerId, x: event.clientX, y: event.clientY, timer };
});
root.addEventListener("pointermove", (event) => {
  if (hold !== null && event.pointerId === hold.id && Math.hypot(event.clientX - hold.x, event.clientY - hold.y) > holdSlop) letGo();
});
for (const type of ["pointerup", "pointercancel"]) {
  root.addEventListener(type, (event) => {
    if (hold !== null && event.pointerId === hold.id) letGo();
    // A browser that sends no click after a long press drops none later.
    if (dropClick) setTimeout(() => (dropClick = false), 400);
  });
}
root.addEventListener(
  "click",
  (event) => {
    if (!dropClick) return;
    dropClick = false;
    event.preventDefault();
    event.stopImmediatePropagation();
  },
  true,
);
// A long press some browsers end in a context menu, and a right click.
root.addEventListener("contextmenu", (event) => {
  const card = event.target.closest?.("[data-read]");
  if (!card || card.closest(".sheet-backdrop")) return;
  event.preventDefault();
  // The press's timer read it already.
  if (dropClick) return;
  if (hold !== null) dropClick = true;
  letGo();
  readCard(card);
});

// A card in hand is played by a double tap or by dragging it onto the table
// (Parun.Web.Card's "cast", on a tile marked data-cast). One you can use
// but that has no one play opens its sheet, which has its buttons.
const doubleTime = 400;
let lastTap = { object: null, time: 0 };
// The card a double tap plays once the page has caught up with its first tap,
// whose answer makes this view stale.
let casting = null;
function cardFor(object) {
  return root.querySelector(`.hand .card[data-object="${object}"]`);
}
function castCard(card) {
  const path = pathOf(card);
  if (path === null) return;
  endPeek();
  document.body.classList.add("busy");
  engine.postMessage({ type: "cast", version: shownVersion, path, value: "" });
}
function castPending() {
  if (casting === null) return;
  const card = cardFor(casting);
  casting = null;
  if (card?.hasAttribute("data-cast")) castCard(card);
}
root.addEventListener(
  "click",
  (event) => {
    const card = event.target.closest?.(".hand .card[data-cast]");
    const object = card?.dataset.object ?? null;
    const again = object !== null && object === lastTap.object && event.timeStamp - lastTap.time < doubleTime;
    lastTap = { object: again ? null : object, time: event.timeStamp };
    // A keyboard's click is no tap, and a phone's sheet covers the card.
    if (!again || event.detail === 0 || !inspecting.matches) return;
    event.preventDefault();
    event.stopImmediatePropagation();
    if (document.body.classList.contains("busy")) casting = object;
    else castCard(card);
  },
  true,
);

// The drag under way: the card pressed, its object, where, and once it has
// moved far enough to be one, its copy under the pointer.
const dragSlop = 8;
// How far a drop on the table must be from the press, so a slip at the
// hand's edge, or a hand that moves under it, plays nothing.
const dropReach = 48;
let drag = null;
function overTable(event) {
  if (Math.hypot(event.clientX - drag.x, event.clientY - drag.y) < dropReach) return false;
  return Boolean(document.elementFromPoint(event.clientX, event.clientY)?.closest(".play-area"));
}
function endDrag() {
  if (drag === null) return;
  drag.copy?.remove();
  cardFor(drag.object)?.classList.remove("dragged");
  root.querySelector(".play-area")?.classList.remove("dropping");
  document.body.classList.remove("dragging");
  drag = null;
}
root.addEventListener("pointerdown", (event) => {
  endDrag();
  const card = event.target.closest?.(".hand .card.playable");
  if (!card || !event.isPrimary || event.button !== 0) return;
  drag = { id: event.pointerId, object: card.dataset.object, x: event.clientX, y: event.clientY, copy: null };
});
document.addEventListener("pointermove", (event) => {
  if (drag === null || event.pointerId !== drag.id) return;
  // The button let go outside the window.
  if (event.pointerType === "mouse" && event.buttons === 0) return endDrag();
  const [dx, dy] = [event.clientX - drag.x, event.clientY - drag.y];
  if (drag.copy === null) {
    if (Math.hypot(dx, dy) < dragSlop) return;
    const card = cardFor(drag.object);
    if (card === null) return endDrag();
    letGo();
    endPeek();
    const box = card.getBoundingClientRect();
    drag.copy = card.cloneNode(true);
    for (const name of ["data-object", "data-read", "data-cast"]) drag.copy.removeAttribute(name);
    drag.copy.classList.add("drag-copy");
    drag.copy.setAttribute("aria-hidden", "true");
    Object.assign(drag.copy.style, { left: `${box.left}px`, top: `${box.top}px`, width: `${box.width}px`, height: `${box.height}px` });
    root.append(drag.copy);
    document.body.classList.add("dragging");
  }
  // A patch may have drawn the card and the table afresh.
  cardFor(drag.object)?.classList.add("dragged");
  drag.copy.style.transform = `translate(${dx}px, ${dy}px)`;
  root.querySelector(".play-area")?.classList.toggle("dropping", overTable(event));
});
document.addEventListener("pointerup", (event) => {
  if (drag === null || event.pointerId !== drag.id) return;
  const { object, copy } = drag;
  const dropped = copy !== null && overTable(event);
  endDrag();
  if (copy === null) return;
  // The click ending the drag, if the browser sends one, is no tap.
  dropClick = true;
  setTimeout(() => (dropClick = false), 0);
  const card = cardFor(object);
  if (!dropped || !card?.classList.contains("playable")) return;
  if (card.hasAttribute("data-cast")) castCard(card);
  else readCard(card);
});
document.addEventListener("pointercancel", endDrag);
window.addEventListener("blur", endDrag);

// The open card sheet where it is a dialog over the table, as on a phone,
// rather than beside its card; only then does it take the keys from the
// prompt.
function modalSheet() {
  return inspecting.matches ? null : openSheet();
}
function syncSheet() {
  const backdrop = root.querySelector(".sheet-backdrop:not(.peek)");
  if (backdrop === null) return;
  if (inspecting.matches) backdrop.removeAttribute("aria-modal");
  else backdrop.setAttribute("aria-modal", "true");
}
// A focused card's preview, which only that width allows, ends when the
// window narrows.
inspecting.addEventListener("change", () => {
  syncSheet();
  placeSheet();
  if (inspecting.matches || peeking === null || pointer !== null) return;
  endPeek();
});

// A preview sits beside the pointer, as a tooltip would, or beside the card
// focused: to its right where it fits, else to its left, level with it as
// far as the window allows.
function placePeek() {
  const sheet = root.querySelector(".sheet-backdrop.peek .sheet");
  if (!sheet || !peeking?.isConnected) return;
  const at = pointer === null ? peeking.getBoundingClientRect() : { left: pointer.x, right: pointer.x, top: pointer.y, width: 0, height: 0 };
  const { width, height } = stack(sheet);
  const box = sheet.getBoundingClientRect();
  const left = beside(at, box.width, width, pointer === null ? gap : 2 * gap);
  const level = pointer === null ? at.top + at.height / 2 - box.height / 2 : at.top - 2 * gap;
  put(sheet, left, Math.max(gap, Math.min(height - gap - box.height, level)));
}
// What a sheet beside a card or the pointer keeps from it and the window.
const gap = 12;
// Stacks a card's faces, side by side (style.css's .faced), where the row is
// wider than the window, whose size it gives.
function stack(sheet) {
  const { clientWidth: width, clientHeight: height } = document.documentElement;
  const faces = sheet.querySelector(".faces");
  if (faces !== null) {
    sheet.classList.remove("stacked");
    const style = getComputedStyle(sheet);
    const row = faces.scrollWidth + parseFloat(style.paddingLeft) + parseFloat(style.paddingRight);
    if (row > width - 2 * gap) sheet.classList.add("stacked");
  }
  return { width, height };
}
// The left of a box this wide to the right of `at` where it fits, else to
// its left, else over it.
function beside(at, wide, width, off) {
  if (at.right + off + wide <= width - gap) return at.right + off;
  if (at.left - off - wide >= gap) return at.left - off - wide;
  return Math.max(gap, Math.min(width - gap - wide, at.left + at.width / 2 - wide / 2));
}
function put(sheet, left, top) {
  sheet.style.position = "fixed";
  sheet.style.margin = "0";
  sheet.style.left = `${left}px`;
  sheet.style.top = `${top}px`;
}

// What opened the sheet: the card or the log's link, the object it is, and
// where it last was, for one no longer drawn.
let anchor = null;
function anchorTo(element) {
  anchor = { element, object: element.dataset.object, at: element.getBoundingClientRect(), hand: element.closest(".hand") !== null };
}
root.addEventListener(
  "click",
  (event) => {
    const opener = event.target.closest?.(".reads, .log-card");
    if (opener && !opener.closest(".sheet-backdrop")) anchorTo(opener);
  },
  true,
);
// The sheet of the card tapped, where the window has room for it beside the
// card (inspecting): above a card in hand, else to a card's side, clear of
// the prompt. On a phone style.css places it.
function placeSheet() {
  const sheet = openSheet();
  if (!sheet) return;
  sheet.style.removeProperty("max-height");
  if (!inspecting.matches) {
    for (const name of ["position", "margin", "left", "top"]) sheet.style.removeProperty(name);
    return;
  }
  const view = stack(sheet);
  if (anchor !== null) {
    if (!anchor.element.isConnected && anchor.object) anchor.element = cards().find((card) => card.dataset.object === anchor.object) ?? anchor.element;
    if (anchor.element.isConnected && anchor.element.getClientRects().length > 0) {
      anchor.at = anchor.element.getBoundingClientRect();
      anchor.hand = anchor.element.closest(".hand") !== null;
    }
  }
  const box = sheet.getBoundingClientRect();
  if (anchor === null) {
    const top = Math.max(gap, (view.height - box.height) / 2);
    put(sheet, (view.width - box.width) / 2, top);
    within(sheet, top);
    return;
  }
  const { at, hand } = anchor;
  const prompt = root.querySelector(".side")?.getBoundingClientRect();
  const place = (width, height) => {
    const middle = at.left + at.width / 2 - box.width / 2;
    if (hand) return [Math.max(gap, Math.min(width - gap - box.width, middle)), Math.max(gap, Math.min(height, at.top) - gap - box.height)];
    return [beside(at, box.width, width, gap), Math.max(gap, Math.min(height - gap - box.height, at.top + at.height / 2 - box.height / 2))];
  };
  const clear = ([left, top]) => !prompt || left + box.width <= prompt.left || left >= prompt.right || top + box.height <= prompt.top || top >= prompt.bottom;
  // Over the prompt only where it fits neither above it nor beside it.
  const spots = [place(view.width, view.height)];
  if (prompt) spots.push(place(view.width, prompt.top), place(prompt.left, view.height));
  const spot = spots.find(clear) ?? spots[0];
  put(sheet, ...spot);
  within(sheet, spot[1]);
}
// Keeps a sheet placed this far down in the window as a reminder shown makes
// it taller: it scrolls instead.
function within(sheet, top) {
  sheet.style.maxHeight = `min(72dvh, calc(100dvh - ${top + gap}px))`;
}
window.addEventListener("resize", placeSheet);
document.addEventListener("scroll", (event) => openSheet()?.contains(event.target) || placeSheet(), { capture: true, passive: true });

// The keyboard, which the shortcuts list (#keys, opened by ?) spells out:
// Enter or Space presses the prompt's main button, a digit the button
// numbered for it, a letter the button the view gave that key
// (aria-keyshortcuts: A attacks with all, E ends the turn), the arrows step
// through the cards, L opens or closes the log, and Escape closes the card
// sheet. None fires while typing in a box or with a menu open.
const shortcuts = document.getElementById("keys");
document.getElementById("keys-button").addEventListener("click", () => {
  openSettings(false);
  shortcuts.showModal();
});
// A click outside the list closes it, as Escape does.
shortcuts.addEventListener("click", (event) => {
  const box = shortcuts.getBoundingClientRect();
  if (event.clientX < box.left || event.clientX > box.right || event.clientY < box.top || event.clientY > box.bottom) shortcuts.close();
});
// The buttons' keys show while Alt is held, and pressing one then works as
// it does alone.
function showKeys(on) {
  document.documentElement.classList.toggle("show-keys", on);
}
document.addEventListener("keydown", (event) => showKeys(event.altKey && !event.metaKey && !event.ctrlKey));
document.addEventListener("keyup", (event) => showKeys(event.altKey && !event.metaKey && !event.ctrlKey));
window.addEventListener("blur", () => showKeys(false));
// The key a press means, as though Alt were not held (Alt+A types "\u00e5"
// on a Mac).
function pressed(event) {
  if (!event.altKey) return event.key;
  if (event.code.startsWith("Key")) return event.code.slice(3).toLowerCase();
  if (event.code.startsWith("Digit")) return event.code.slice(5);
  return event.key;
}
// Marks a key page.js gave, so unkey takes back only those.
const given = "data-key-given";
let returnTo = null;

function openSheet() {
  return root.querySelector(".sheet-backdrop:not(.peek) .sheet");
}

function mainButton() {
  return root.querySelector(".prompt button.primary:not(:disabled), .handoff button.primary, .drafting button.pick:not(:disabled), .lobby-start button.start:not(.ready, :disabled)");
}

// Takes back the keys rekey gave, leaving the page as the engine built it,
// which its patches are paths into.
function unkey() {
  for (const button of root.querySelectorAll(`[${given}]`)) {
    button.removeAttribute(given);
    button.removeAttribute("aria-keyshortcuts");
  }
}

// Gives the main button Enter, then numbers 1 to 9 and 0 the buttons an open
// card sheet offers, then, unless it is over the table, the prompt's: in the order
// shown, but the main button, any with a key of the view's, the damage
// rows' amounts, cards' tiles, the buttons reading a card and the menu
// beside Pass. A prompt's numbers follow its own
// buttons, so the same kind of prompt numbers alike; a meaning that recurs
// has its letter.
function rekey() {
  const give = (button, key) => {
    button.setAttribute("aria-keyshortcuts", key);
    button.setAttribute(given, "");
  };
  const sheet = modalSheet();
  const main = sheet ? null : mainButton();
  if (main && !main.hasAttribute("aria-keyshortcuts")) give(main, "Enter");
  const candidates = [...root.querySelectorAll(".sheet-backdrop:not(.peek) .sheet-actions button"), ...(sheet ? [] : root.querySelectorAll(".prompt button"))];
  const numbered = Array.from(candidates).filter((button) => button !== main && !button.disabled && !button.hasAttribute("aria-keyshortcuts") && !button.closest(".segmented, .stepper, .auto-pass") && !button.matches(".card, .read"));
  // Buttons that are numbers themselves (choosing X) each take their own digit.
  if (numbered.length > 0 && numbered.every((button) => /^\d+$/.test(button.textContent))) {
    for (const button of numbered) if (/^\d$/.test(button.textContent)) give(button, button.textContent);
  } else numbered.slice(0, 10).forEach((button, i) => give(button, String((i + 1) % 10)));
}

// The cards on the screen, the stack's included, in the order shown.
function cards() {
  return Array.from(root.querySelectorAll(".card, .stack-item, [data-choose]")).filter((card) => card.getClientRects().length > 0 && !card.closest(".sheet-backdrop"));
}

// The card nearest `from` in a direction, nearer across counting double;
// from anything but a card, the first card in hand, else the first shown.
function nearest(from, dx, dy) {
  const all = cards();
  if (!all.includes(from)) return all.find((card) => card.closest(".hand")) ?? all[0] ?? null;
  const centre = (box) => [box.left + box.width / 2, box.top + box.height / 2];
  const [fx, fy] = centre(from.getBoundingClientRect());
  let best = null;
  let bestScore = Infinity;
  for (const card of all) {
    const [cx, cy] = centre(card.getBoundingClientRect());
    const along = (cx - fx) * dx + (cy - fy) * dy;
    const across = Math.abs(dx !== 0 ? cy - fy : cx - fx);
    if (along < 1) continue;
    const score = along + 2 * across;
    if (score < bestScore) {
      best = card;
      bestScore = score;
    }
  }
  return best;
}

const arrows = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] };

document.addEventListener("keydown", (event) => {
  if (event.defaultPrevented || event.metaKey || event.ctrlKey) return;
  if (!settings.hidden || shortcuts.open) return;
  const key = pressed(event);
  const sheet = modalSheet();
  if (key === "Escape") {
    if (drag !== null) return endDrag();
    const levels = root.querySelector("details.auto-pass[open], details.log[open]");
    if (endPeek()) return;
    if (levels && !root.querySelector(".sheet-backdrop:not(.peek) .sheet")) {
      levels.open = false;
      levels.querySelector("summary").focus();
    } else root.querySelector(".sheet button.close")?.click();
    return;
  }
  // Tab stays within an open card sheet over the table, as within any dialog.
  if (key === "Tab" && sheet) {
    const stops = Array.from(sheet.querySelectorAll("button, .reminded"));
    const first = stops[0];
    const last = stops[stops.length - 1];
    if (event.shiftKey && document.activeElement === first) {
      event.preventDefault();
      last.focus();
    } else if (!event.shiftKey && document.activeElement === last) {
      event.preventDefault();
      first.focus();
    } else if (!sheet.contains(document.activeElement)) {
      event.preventDefault();
      first.focus();
    }
    return;
  }
  const target = event.target;
  const typing = target instanceof Element && (target.matches("input, textarea, select") || target.isContentEditable);
  if (typing) return;
  if (key === "Enter" || key === " ") {
    // A focused button or summary takes its own Enter, and the words of a
    // reminder, shown by the focus, drop it.
    // (Safari has no HTMLSummaryElement.)
    const onButton = target instanceof Element && target.matches("button, summary, .reminded");
    const main = onButton || sheet ? null : mainButton();
    if (main) {
      event.preventDefault();
      main.click();
    }
    return;
  }
  if (key === "?") {
    event.preventDefault();
    shortcuts.showModal();
    return;
  }
  if (sheet === null && key in arrows) {
    const next = nearest(target, ...arrows[key]);
    if (next) {
      event.preventDefault();
      next.focus();
      // A draft's card (Parun.Web.Drafting) is selected as it is moved to.
      // Selecting one twice changes nothing, so it skips the version check: no
      // press of several is lost.
      if (next.hasAttribute("data-choose")) engine.postMessage({ type: "choose", path: pathOf(next), value: "" });
    }
    return;
  }
  if (sheet === null && key.toUpperCase() === "L") {
    const log = root.querySelector("details.log");
    if (log) log.open = !log.open;
    return;
  }
  if (key.length !== 1) return;
  const letter = key.toUpperCase();
  const button = Array.from(root.querySelectorAll(sheet ? ".sheet button[aria-keyshortcuts]" : ".sheet button[aria-keyshortcuts], .prompt button[aria-keyshortcuts]")).find((b) => !b.disabled && b.getAttribute("aria-keyshortcuts") === letter);
  if (button) {
    event.preventDefault();
    button.click();
  }
});

engine.onmessage = ({ data }) => {
  if ("patches" in data) {
    apply(data.patches);
    answerTyped();
  } else if ("dropped" in data) {
    idle();
    answerTyped();
  } else if ("phase" in data) note(data.phase);
  else if ("save" in data) localStorage.setItem(deckKey + data.save.slug, data.save.text);
  else if ("forget" in data) localStorage.removeItem(deckKey + data.forget);
  else if ("name" in data) {
    if (data.name) localStorage.setItem("parun-name", data.name);
    else localStorage.removeItem("parun-name");
  }
  else if ("event" in data) {
    if (data.event) localStorage.setItem("parun-event", data.event);
    else localStorage.removeItem("parun-event");
  }
  else if ("link" in data) linkStep(data.link);
  else if ("warning" in data) notify(data.warning);
  else if ("game" in data) keepGame(data.game);
  else if ("locate" in data) locate(data.locate);
  else if ("download" in data) download(data.download);
};
// A file the engine hands over (Parun.Browser.download), saved to the
// player's device under its name.
function download({ name, text }) {
  const url = URL.createObjectURL(new Blob([text], { type: "application/json" }));
  const link = document.createElement("a");
  link.href = url;
  link.download = name;
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 0);
}
// The engine names each screen it shows by a query (Parun.Web.Route), which
// the address bar shows; back and forward load the page afresh at the query
// they reach, since the engine opens a screen only from its start. A move
// within the page that keeps the query (a fragment's) is left alone. The
// join screen's queries (Parun.Web.Route's MkJoin) keep the fragment carrying
// the host's code, so a reload there makes a fresh reply to it; every other
// screen's drops it.
const joining = new Set(["?join", "?seated", "?rejoin", "?spectate"]);
let located = location.search;
function locate({ search, push }) {
  located = search;
  const url = location.pathname + search + (joining.has(search) ? location.hash : "");
  if (url === location.pathname + location.search + location.hash) return;
  if (push) history.pushState(null, "", url);
  else history.replaceState(null, "", url);
}
addEventListener("popstate", () => {
  if (location.search !== located) location.reload();
});
// A host's link pasted over the address changes only its fragment, so the
// page loads afresh to read its code.
addEventListener("hashchange", () => {
  if (location.hash.length > 1) location.reload();
});
// The game in progress: its first line once it starts, each step's line (a
// reply, or a seat handed to a bot: Parun.Web.Link.savedStep) added as it is
// made, and all of it forgotten once it is over. A step with no game kept to
// add to is dropped, and a game that cannot be kept whole (storage full,
// say) is forgotten, since a step missing would replay another game. The clock running (Parun.Web.Link.savedRunning) is
// held until the next step, and added last, stamped, as the page hides or
// unloads (stampRunning), for a reload to charge its seat the time it ran.
let running = null;
function keepGame({ start, step, retract, running: clock }) {
  if (clock !== undefined) {
    running = clock;
    return;
  }
  running = null;
  try {
    const kept = localStorage.getItem(gameKey);
    if (start !== undefined) localStorage.setItem(gameKey, start);
    else if (step !== undefined) {
      if (kept !== null) localStorage.setItem(gameKey, `${unstamped(kept)}\n${step}`);
    } else if (retract !== undefined) {
      // The last reply's line taken back (Parun.Browser.retractReply), a
      // seat handed over since staying so: the game's own line, first, is
      // never a reply's.
      const lines = kept === null ? [] : unstamped(kept).split("\n");
      const last = lines.findLastIndex((line) => !line.startsWith('{"handover"'));
      if (last > 0) {
        lines.splice(last, 1);
        localStorage.setItem(gameKey, lines.join("\n"));
      }
    } else localStorage.removeItem(gameKey);
  } catch (problem) {
    console.warn(problem);
    try {
      localStorage.removeItem(gameKey);
    } catch (again) {
      console.warn(again);
    }
  }
}
// The game kept without a running clock's line, which is only ever last.
function unstamped(kept) {
  const last = kept.lastIndexOf("\n");
  return kept.startsWith('{"running"', last + 1) ? kept.slice(0, last) : kept;
}
function stampRunning() {
  if (running === null) return;
  try {
    const kept = localStorage.getItem(gameKey);
    const line = JSON.parse(running);
    line.running.left = Date.now();
    if (kept !== null) localStorage.setItem(gameKey, `${unstamped(kept)}\n${JSON.stringify(line)}`);
  } catch (problem) {
    console.warn(problem);
  }
}
addEventListener("pagehide", stampRunning);
addEventListener("visibilitychange", () => {
  if (document.visibilityState === "hidden") stampRunning();
});
engine.onerror = (error) => note(`engine failed: ${error.message}`);

// Seats played from another browser (Parun.Web.Link): one peer connection
// and one reliable, ordered data channel each, by the engine's number for
// it (Parun.Browser.linkHost). Two codes, swapped by hand, connect them: the
// host's offer, as a link, and the guest's reply. Each is a session
// description, packed (`pack`) once ICE gathering is done, so one code goes
// each way. Only the STUN server sees either page.
const links = new Map();
const iceServers = [{ urls: "stun:stun.l.google.com:19302" }];
// A line goes in pieces small enough for every browser's channel, each
// marked with whether more of the line follows.
const piece = 16000;
// An open channel sends an empty "~" piece every `beat` ms, and one that
// hears nothing for `silence` ms is dropped. A browser can leave a dead
// connection `disconnected` with its channel open, its page never told; the
// other page's channel then falls silent, so both pages see the drop.
const beat = 5000;
const silence = 30000;
function linked(seat, kind, text = "") {
  engine.postMessage({ linked: { seat, kind, text } });
}
// What a code carries, in the order it carries it: the format's version,
// the DTLS role and fingerprint hash, the ICE credentials six bits a
// character, the fingerprint, and each candidate of component 1. The rest of
// the description is the same on every page and rebuilt (`described`).
const format = 1;
const alphabet = "0123456789abcdefghjkmnpqrstvwxyz";
const iceChars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
const roles = ["actpass", "active", "passive"];
const hashes = [
  ["sha-256", 32],
  ["sha-1", 20],
  ["sha-384", 48],
  ["sha-512", 64],
];
const kinds = ["host", "srflx", "prflx", "relay"];
const transports = ["udp", "tcp active", "tcp passive", "tcp so"];
const uuidHost = /^([0-9a-f]{8})-([0-9a-f]{4})-([0-9a-f]{4})-([0-9a-f]{4})-([0-9a-f]{12})\.local$/;
// An IPv6 address's eight groups, or null for any other text.
function groupsOf(address) {
  if (!/^[0-9a-f:]+$/i.test(address)) return null;
  const halves = address.split("::");
  if (halves.length > 2) return null;
  const [head, tail] = halves.map((half) => (half === "" ? [] : half.split(":")));
  const gap = 8 - head.length - (tail?.length ?? 0);
  if (tail === undefined ? gap !== 0 : gap < 1) return null;
  const groups = [...head, ...Array(tail === undefined ? 0 : gap).fill("0"), ...(tail ?? [])];
  return groups.every((group) => group.length >= 1 && group.length <= 4) ? groups.map((group) => parseInt(group, 16)) : null;
}
// A session description as a code: Crockford's base32 of a bit string, so
// a code is letters and digits only, read in either case.
function pack(description) {
  const lines = description.sdp.split(/\r?\n/);
  const value = (name) => lines.find((line) => line.startsWith(`a=${name}:`))?.slice(name.length + 3);
  const [hashName, print = ""] = (value("fingerprint") ?? "").split(" ");
  const role = roles.indexOf(value("setup"));
  const hash = hashes.findIndex(([name]) => name === hashName);
  const fingerprint = print.split(":").map((pair) => parseInt(pair, 16));
  const credentials = [value("ice-ufrag") ?? "", value("ice-pwd") ?? ""];
  const unpackable = value("mid") !== "0" || (value("sctp-port") ?? "5000") !== "5000" || role < 0 || (role === 0) !== (description.type === "offer") || hash < 0 || fingerprint.length !== hashes[hash][1] || fingerprint.some(Number.isNaN) || credentials.some((text) => text.length === 0 || text.length > 255 || [...text].some((c) => !iceChars.includes(c)));
  if (unpackable) throw new Error(`a session description no code carries: ${description.sdp}`);
  const digits = [];
  let held = 0;
  let width = 0;
  const put = (number, bits) => {
    for (let at = bits - 1; at >= 0; at -= 1) {
      held = held * 2 + (Math.floor(number / 2 ** at) % 2);
      width += 1;
      if (width === 5) {
        digits.push(alphabet[held]);
        held = 0;
        width = 0;
      }
    }
  };
  put(format, 4);
  put(role, 2);
  put(hash, 2);
  for (const text of credentials) put(text.length, 8);
  for (const text of credentials) for (const c of text) put(iceChars.indexOf(c), 6);
  for (const byte of fingerprint) put(byte, 8);
  for (const line of lines) {
    const [, component, protocol, , address, port, , kindName, ...rest] = line.startsWith("a=candidate:") ? line.split(" ") : [];
    const tcpType = rest[rest.indexOf("tcptype") + 1];
    const transport = transports.indexOf(protocol?.toLowerCase() === "udp" ? "udp" : `tcp ${tcpType}`);
    const kind = kinds.indexOf(kindName);
    if (component !== "1" || transport < 0 || kind < 0) continue;
    const groups = groupsOf(address);
    const uuid = address.match(uuidHost);
    const name = new TextEncoder().encode(address);
    const form = /^(25[0-5]|2[0-4]\d|1?\d?\d)(\.(25[0-5]|2[0-4]\d|1?\d?\d)){3}$/.test(address) ? 0 : groups ? 1 : uuid ? 2 : name.length <= 255 ? 3 : -1;
    if (form < 0) continue;
    put(kind, 2);
    put(transport, 2);
    put(form, 2);
    if (form === 0) for (const part of address.split(".")) put(Number(part), 8);
    else if (form === 1) for (const group of groups) put(group, 16);
    else if (form === 2) for (const pair of uuid.slice(1).join("").match(/../g)) put(parseInt(pair, 16), 8);
    else {
      put(name.length, 8);
      for (const byte of name) put(byte, 8);
    }
    put(Number(port), 16);
  }
  if (width > 0) put(0, 5 - width);
  return digits.join("");
}
// A code's session description; whatever is not a letter or digit is
// skipped, as a chat app's mangling.
function unpack(code) {
  const digits = [...code.toLowerCase().replace(/[^0-9a-z]/g, "").replaceAll("o", "0").replace(/[il]/g, "1")].map((c) => alphabet.indexOf(c));
  if (digits.includes(-1)) throw new Error(`not a code: ${code}`);
  let at = 0;
  const take = (bits) => {
    let number = 0;
    for (let end = at + bits; at < end; at += 1) {
      if (at >= digits.length * 5) throw new Error(`a code cut short: ${code}`);
      number = number * 2 + (Math.floor(digits[Math.floor(at / 5)] / 2 ** (4 - (at % 5))) % 2);
    }
    return number;
  };
  if (take(4) !== format) throw new Error(`a code from another build: ${code}`);
  const role = roles[take(2)];
  const [hashName, hashBytes] = hashes[take(2)];
  if (role === undefined) throw new Error(`not a code: ${code}`);
  const lengths = [take(8), take(8)];
  const [ufrag, pwd] = lengths.map((length) => Array.from({ length }, () => iceChars[take(6)]).join(""));
  const fingerprint = Array.from({ length: hashBytes }, () => take(8).toString(16).toUpperCase().padStart(2, "0")).join(":");
  const candidates = [];
  // A candidate takes more than 8 bits, and the padding fewer.
  while (digits.length * 5 - at >= 8) {
    const kind = kinds[take(2)];
    const [protocol, tcpType] = transports[take(2)].split(" ");
    const form = take(2);
    const bytes = (length) => Array.from({ length }, () => take(8));
    const address = [() => bytes(4).join("."), () => Array.from({ length: 8 }, () => take(16).toString(16)).join(":"), () => `${bytes(16).map((byte) => byte.toString(16).padStart(2, "0")).join("").replace(/^(.{8})(.{4})(.{4})(.{4})/, "$1-$2-$3-$4-")}.local`, () => new TextDecoder().decode(new Uint8Array(bytes(take(8))))][form]();
    const port = take(16);
    // A candidate's priority, not carried, ranks host over reflexive over
    // relayed, then UDP over TCP, then the order sent (RFC 8445 5.1.2).
    const preference = { host: 126, prflx: 110, srflx: 100, relay: 0 }[kind] * 2 ** 24 + ((protocol === "udp" ? 32768 : 0) + 32767 - candidates.length) * 256 + 255;
    candidates.push(`a=candidate:${candidates.length + 1} 1 ${protocol} ${preference} ${address} ${port} typ ${kind}${kind === "host" ? "" : " raddr 0.0.0.0 rport 0"}${tcpType ? ` tcptype ${tcpType}` : ""}`);
  }
  return { type: role === "actpass" ? "offer" : "answer", sdp: described({ ufrag, pwd, hashName, fingerprint, role, candidates }) };
}
// The session description every page makes for its one data channel, with
// what a code carries put in.
function described({ ufrag, pwd, hashName, fingerprint, role, candidates }) {
  return [
    "v=0",
    "o=- 1 1 IN IP4 0.0.0.0",
    "s=-",
    "t=0 0",
    "a=group:BUNDLE 0",
    "m=application 9 UDP/DTLS/SCTP webrtc-datachannel",
    "c=IN IP4 0.0.0.0",
    `a=ice-ufrag:${ufrag}`,
    `a=ice-pwd:${pwd}`,
    "a=ice-options:trickle",
    `a=fingerprint:${hashName} ${fingerprint}`,
    `a=setup:${role}`,
    "a=mid:0",
    "a=sctp-port:5000",
    ...candidates,
    "a=end-of-candidates",
    "",
  ].join("\r\n");
}
function gathered(connection) {
  return new Promise((resolve) => {
    const done = () => connection.iceGatheringState === "complete" && resolve();
    connection.addEventListener("icegatheringstatechange", done);
    done();
  });
}
// A link's channel says only while it is the seat's current one; a dropped
// or silent connection closes it, and only a new link, its codes swapped by
// hand again (Parun.Web.Rejoin), reconnects.
function listen(seat, link, channel) {
  const current = () => links.get(seat) === link;
  let partial = "";
  let heard = Date.now();
  let begun = false;
  link.channel = channel;
  // A joining page's channel can be open as it arrives and say so again.
  const begin = () => {
    if (begun) return;
    begun = true;
    heard = Date.now();
    const beating = setInterval(() => {
      if (!current() || channel.readyState !== "open") clearInterval(beating);
      else if (Date.now() - heard > silence) drop(seat, link);
      else channel.send("~");
    }, beat);
    linked(seat, "open");
  };
  channel.onopen = () => current() && begin();
  channel.onmessage = ({ data }) => {
    heard = Date.now();
    if (data[0] === "~") return;
    partial += data.slice(1);
    if (data[0] === "." && current()) {
      linked(seat, "message", partial);
      partial = "";
    }
  };
  channel.onclose = () => current() && drop(seat, link);
  if (channel.readyState === "open") begin();
}
function drop(seat, link) {
  links.delete(seat);
  link.channel?.close();
  link.connection.close();
  linked(seat, "closed");
}
function opened(seat) {
  const old = links.get(seat);
  if (old) {
    links.delete(seat);
    old.channel?.close();
    old.connection.close();
  }
  const link = { connection: new RTCPeerConnection({ iceServers }), channel: null };
  links.set(seat, link);
  link.connection.addEventListener("connectionstatechange", () => {
    if (["failed", "closed"].includes(link.connection.connectionState) && links.get(seat) === link) drop(seat, link);
  });
  return link;
}
async function linkStep(step) {
  const { op, seat } = step;
  try {
    if (op === "host") {
      const link = opened(seat);
      listen(seat, link, link.connection.createDataChannel("parun", { ordered: true }));
      await link.connection.setLocalDescription(await link.connection.createOffer());
      await gathered(link.connection);
      const url = new URL(location.pathname, location.origin);
      url.search = step.query;
      url.hash = pack(link.connection.localDescription);
      if (links.get(seat) === link) linked(seat, "offer", url.href);
    } else if (op === "accept") {
      await links.get(seat)?.connection.setRemoteDescription(unpack(step.code));
    } else if (op === "join") {
      const link = opened(seat);
      link.connection.addEventListener("datachannel", ({ channel }) => listen(seat, link, channel));
      await link.connection.setRemoteDescription(unpack(step.code));
      await link.connection.setLocalDescription(await link.connection.createAnswer());
      await gathered(link.connection);
      if (links.get(seat) === link) linked(seat, "reply", pack(link.connection.localDescription));
    } else if (op === "send") {
      const channel = links.get(seat)?.channel;
      if (channel?.readyState === "open") for (let at = 0; at < step.text.length || at === 0; at += piece) channel.send((at + piece >= step.text.length ? "." : "+") + step.text.slice(at, at + piece));
    } else if (op === "close") {
      const link = links.get(seat);
      if (link) {
        links.delete(seat);
        link.channel?.close();
        // Later, so that what was just sent, why the game ended say, arrives.
        setTimeout(() => link.connection.close(), 5000);
      }
    }
  } catch (problem) {
    // A code that does not read, say, ends the link.
    console.warn(problem);
    const link = links.get(seat);
    if (link) drop(seat, link);
    else linked(seat, "closed");
  }
}
// Leaving the page ends every link at once, so the other side stops.
addEventListener("pagehide", () => {
  for (const link of links.values()) {
    link.channel?.close();
    link.connection.close();
  }
});
