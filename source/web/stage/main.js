// The stage: a match of Magic in 3D against Parun's search bot, a demo beside
// the web client (source/web/index.html), whose engine it shares.
import * as THREE from "three";
import { prefetch, artOf } from "./art.js";
import { isMuted, mute, play as sound } from "./audio.js";
import { createEffects } from "./fx.js";
import { createHud } from "./hud.js";
import { colors } from "./palette.js";
import { createPrompts } from "./prompts.js";
import { createTable, foe, you } from "./table.js";
import { element, everyFrame, pace, wait } from "./util.js";
import { createStage } from "./world.js";

const query = new URLSearchParams(location.search);
// The decks offered, each with the card on its cover.
const decks = [
  { path: "sets/ddc/divine", name: "Divine", key: "W", cover: "Akroma, Angel of Wrath", line: "Angels above, prayers below" },
  { path: "sets/anb/azure-skies", name: "Azure Skies", key: "U", cover: "Riddlemaster Sphinx", line: "Own the air, win the race" },
  { path: "sets/ddc/demonic", name: "Demonic", key: "B", cover: "Lord of the Pit", line: "Power, at a price" },
  { path: "sets/anb/destructive-firepower", name: "Firepower", key: "R", cover: "Shivan Dragon", line: "Burn first, ask later" },
  { path: "sets/anb/forests-might", name: "Forest’s Might", key: "G", cover: "Gargos, Vicious Watcher", line: "Bigger. Then bigger again" },
  { path: "sets/ddg/dragons", name: "Dragons", key: "R", cover: "Bogardan Hellkite", line: "Hold on until they land" },
  { path: "sets/dd1/goblins", name: "Goblins", key: "R", cover: "Siege-Gang Commander", line: "There is always another" },
  { path: "sets/dd1/elves", name: "Elves", key: "G", cover: "Ambush Commander", line: "The forest fights with you" },
];
const levels = [
  ["easy", "Apprentice"],
  ["medium", "Mage"],
  ["hard", "Archmage"],
];

const kept = (name, otherwise) => localStorage.getItem(`parun-stage-${name}`) ?? otherwise;
const keep = (name, value) => localStorage.setItem(`parun-stage-${name}`, value);

const stage = createStage(document.getElementById("stage"));
const fx = createEffects(stage);
const hud = createHud(document.getElementById("hud"));
const table = createTable(stage, fx);
const options = { control: false, ending: null };
const prompts = createPrompts(stage, table, hud, options);
const menu = document.getElementById("menu");
pace.rate = Number(query.get("pace") ?? 1);

const engine = new Worker(new URL(parunFiles.engine, document.baseURI), { type: "module" });
engine.postMessage({ files: { ...parunFiles.inside, decks: decks.map((deck) => deck.path) } });
let lists = null;
const ready = new Promise((resolve, reject) => {
  const bar = document.getElementById("loading");
  const heard = {
    progress: (value) => bar.style.setProperty("--done", value),
    decks(value) {
      lists = value;
      prefetch(decks.map((deck) => deck.cover));
    },
    ready() {
      menu.classList.add("ready");
      resolve();
    },
    failed(problem) {
      bar.replaceChildren(element("span", "", `The engine failed: ${problem}`));
      reject(new Error(problem));
    },
  };
  engine.addEventListener("message", ({ data: { type, value } }) => heard[type]?.(value));
});
ready.catch((problem) => console.error(problem));

// The menu.
let mine = decks.find((deck) => deck.path === kept("deck")) ?? decks[3];
let theirs = decks.find((deck) => deck.path === kept("foe")) ?? null;
let level = kept("level", "medium");
const opposing = () => theirs ?? decks.filter((deck) => deck !== mine)[Math.floor(Math.random() * (decks.length - 1))];

function cover(deck) {
  const credit = element("i", "");
  const canvas = element("canvas", "");
  canvas.width = 400;
  canvas.height = 292;
  const draw = () => {
    const { image, artist } = artOf({ identity: { name: deck.cover }, types: ["Creature"], subtypes: [], color: deck.key }, draw);
    canvas.getContext("2d").drawImage(image, 0, 0, 400, 292);
    credit.textContent = artist ? `Art: ${artist}` : "";
  };
  draw();
  return [canvas, credit];
}
function shelf(title, chosen, choose, extra = []) {
  const row = element("div", "shelf");
  const buttons = [...extra, ...decks].map((deck) => {
    const button = element("button", "deck", ...(deck ? [...cover(deck), element("strong", "", deck.name), element("small", "", deck.line)] : [element("span", "any", "?"), element("strong", "", "Anyone"), element("small", "", "Let the stage decide")]));
    button.type = "button";
    if (deck) button.style.setProperty("--tint", `#${colors[deck.key].light.toString(16).padStart(6, "0")}`);
    button.onclick = () => {
      sound("click");
      choose(deck);
      mark();
    };
    return [deck, button];
  });
  const mark = () => {
    for (const [deck, button] of buttons) button.classList.toggle("picked", deck === chosen());
  };
  mark();
  row.append(...buttons.map(([, button]) => button));
  return element("section", "", element("h2", "", title), row);
}
function dress() {
  stage.land("mine", mine.key);
  stage.land("theirs", (theirs ?? decks[0]).key);
  fx.ambient.mine = mine.key;
  fx.ambient.theirs = (theirs ?? decks[0]).key;
  table.crystals[you].color(mine.key);
  table.crystals[foe].color((theirs ?? decks[0]).key);
}
const skill = element("div", "levels");
for (const [name, title] of levels) {
  const button = hud.button(title, name === level ? "picked" : "", () => {
    level = name;
    keep("level", name);
    for (const other of skill.children) other.classList.toggle("picked", other === button);
  });
  skill.append(button);
}
const begin = hud.button("Play", "begin", () => match());
document.getElementById("choices").append(
  shelf(
    "Your deck",
    () => mine,
    (deck) => {
      mine = deck;
      keep("deck", deck.path);
      dress();
    },
  ),
  shelf(
    "Your opponent",
    () => theirs,
    (deck) => {
      theirs = deck;
      keep("foe", deck?.path ?? "");
      dress();
    },
    [null],
  ),
  element("div", "start", skill, begin),
);
dress();
table.reveal(false);
// The camera drifts around the table while the menu is up.
let drifting = true;
let drift = 0;
everyFrame((delta) => {
  if (!drifting) return;
  drift += delta * 0.07;
  stage.look.eye.set(Math.sin(drift) * 9, 6.4 + Math.sin(drift * 1.7) * 0.8, 13.5 + Math.cos(drift) * 2);
  stage.look.aim.set(0, 2.1, 0);
});

// A match, from the decks chosen to its end.
let playing = false;
let conceding = false;
async function match() {
  if (playing) return;
  playing = true;
  const against = opposing();
  menu.classList.add("gone");
  document.body.classList.add("waiting");
  await ready;
  document.body.classList.remove("waiting");
  const named = (path) =>
    lists[path]
      .split("\n")
      .map((line) => line.match(/^\d+ (.+)$/)?.[1])
      .filter(Boolean);
  prefetch([...named(mine.path), ...named(against.path)]);
  stage.land("theirs", against.key);
  fx.ambient.theirs = against.key;
  table.crystals[foe].color(against.key);
  table.clear();
  table.reveal(true);
  Object.assign(options, { control: false, ending: null });
  conceding = false;
  controls();
  drifting = false;
  sound("turn");
  hud.banner(`${mine.name} against ${against.name}`, "versus", 2600);
  await stage.glide(2.2, stage.seats);
  document.body.classList.add("playing");

  let turn = null;
  let line = Promise.resolve();
  const ended = new Promise((resolve, reject) => {
    const show = {
      async scene(scene) {
        const before = table.view?.stack.map((item) => item.id) ?? [];
        hud.write(scene.log);
        await table.play(scene);
        const { view } = scene;
        hud.step(view.step, view.activePlayerId === you);
        if (view.turn !== turn && view.turn > 0 && view.step !== "") {
          turn = view.turn;
          if (options.ending !== turn) options.ending = null;
          const yours = view.activePlayerId === you;
          if (yours) sound("turn");
          await hud.banner(yours ? "Your turn" : "Opponent’s turn", yours ? "yours" : "theirs");
        }
        // What the opponent plays is held up long enough to read.
        const played = view.stack.filter((item) => item.controllerId === foe && !before.includes(item.id));
        if (played.length) await wait(1.1);
      },
      async ask(asked) {
        const output = conceding ? null : await prompts.ask(asked);
        engine.postMessage({ answer: output ? { control: options.control, output } : { concede: true } });
        hud.thinking(true);
      },
      async over(result) {
        resolve(result);
      },
      async failed(problem) {
        reject(new Error(problem));
      },
    };
    const hear = ({ data: { type, value } }) => {
      hud.thinking(false);
      line = line.then(() => show[type]?.(value)).catch(reject);
      if (type === "over" || type === "failed") engine.removeEventListener("message", hear);
    };
    engine.addEventListener("message", hear);
  });
  engine.postMessage({ play: { names: ["You", against.name], decks: [lists[mine.path], lists[against.path]], known: decks.map((deck) => lists[deck.path]), level, control: false } });
  try {
    const result = await ended;
    // The engine stops at a concession, its winner not worked out (CR 104.2a).
    await ending(conceding ? { winner: foe } : result);
  } catch (problem) {
    console.error(problem);
    finish("The stage went dark", String(problem.message));
  }
}

async function ending(result) {
  hud.ask("");
  hud.close();
  hud.thinking(false);
  document.body.classList.remove("playing");
  if (result.problems || result.stopped) return finish("The stage went dark", result.stopped ?? result.problems.join(" "));
  const won = result.winner === you;
  if (result.winner) {
    const loser = table.crystals[won ? foe : you];
    loser.show(Math.min(loser.life, 0));
    await wait(0.5);
    loser.shatter();
    sound("shatter");
    stage.shake(1);
    stage.split(1);
    fx.burst(loser.position, colors[loser.key].light, { count: 500, speed: 11, big: 0.13, life: 1.8 });
    fx.slam(loser.position, colors[loser.key].light, 2);
    if (!won) stage.grey(0.75);
    await wait(1.3);
  }
  sound(won ? "victory" : "defeat");
  finish(result.winner ? (won ? "Victory" : "Defeat") : "A draw", "", won ? "won" : "lost");
}
function finish(title, note, kind = "") {
  hud.banner(title, `ending ${kind}`, 0);
  const again = (act) => async () => {
    hud.unbanner();
    hud.ask("");
    stage.grey(0);
    playing = false;
    act();
  };
  hud.ask(note, [
    ["Play again", again(match), "main"],
    [
      "Change decks",
      again(() => {
        table.clear();
        table.reveal(false);
        drifting = true;
        dress();
        menu.classList.remove("gone");
      }),
    ],
  ]);
}

// The corner's switches.
function controls() {
  const bar = document.getElementById("controls");
  const toggle = (on, off, is, change) => {
    const button = hud.button("", "", () => {
      change();
      write();
    });
    const write = () => {
      button.textContent = is() ? on : off;
      button.classList.toggle("picked", is());
    };
    write();
    return button;
  };
  bar.replaceChildren(
    toggle(
      "Full control",
      "Full control",
      () => options.control,
      () => {
        options.control = !options.control;
        options.ending = null;
      },
    ),
    hud.button("Log", "", hud.toggleLog),
    toggle(
      "Sound off",
      "Sound on",
      isMuted,
      () => mute(!isMuted()),
    ),
    hud.button("Concede", "", () => {
      if (!document.body.classList.contains("playing")) return;
      conceding = true;
      prompts.concede();
    }),
  );
}
if (query.has("play")) match();
// For a look around from the browser's console.
globalThis.parunStage = { stage, table, fx, hud, prompts, options, THREE };
