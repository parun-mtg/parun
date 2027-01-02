// Card art: Scryfall's art crops, asked for by card name alone, a deck at a
// time, and a picture painted from the name until one comes or where none does.
import { colors, keyOf } from "./palette.js";
import { seeded } from "./util.js";

const api = "https://api.scryfall.com";
// By card name: { image, artist, waiting }.
const known = new Map();
// Whether to ask Scryfall at all: ?art=painted plays without it.
const painted = new URLSearchParams(location.search).get("art") === "painted";

function entry(name) {
  if (!known.has(name)) known.set(name, { image: null, artist: null, asked: false, waiting: new Set() });
  return known.get(name);
}
function arrived(name, source, artist) {
  const at = entry(name);
  const image = new Image();
  image.crossOrigin = "anonymous";
  image.onload = () => {
    at.image = image;
    at.artist = artist;
    for (const told of at.waiting) told();
    at.waiting.clear();
  };
  image.src = source;
}
const frontOf = (name) => name.split(" // ")[0];

// Every request goes one at a time, spaced as Scryfall asks, and is tried again
// if refused: it throttles whoever asks too fast.
let line = Promise.resolve();
const pause = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
function ask(path, options) {
  const asked = line.then(async () => {
    for (let again = 0; ; again++) {
      await pause(120 + again * 2500);
      try {
        const response = await fetch(api + path, { ...options, headers: { ...options?.headers, Accept: "application/json" } });
        if (response.ok) return (await response.json()).data;
        if (response.status === 404) return [];
        throw new Error(`Scryfall: ${response.status}`);
      } catch (problem) {
        if (again === 3) {
          console.warn(problem);
          return [];
        }
      }
    }
  });
  line = asked;
  return asked;
}

// Asks for these cards' art, each name once, with any others asked for in the
// same breath, in the batches Scryfall takes.
let wanted = [];
export function prefetch(names) {
  if (painted) return;
  const waiting = wanted.length > 0;
  for (const name of new Set(names.map(frontOf))) {
    if (entry(name).asked) continue;
    entry(name).asked = true;
    wanted.push(name);
  }
  if (!waiting && wanted.length > 0) setTimeout(collect, 30);
}
async function collect() {
  const names = wanted;
  wanted = [];
  for (let at = 0; at < names.length; at += 75) {
    const body = JSON.stringify({ identifiers: names.slice(at, at + 75).map((name) => ({ name })) });
    for (const card of await ask("/cards/collection", { method: "POST", headers: { "Content-Type": "application/json" }, body })) {
      const front = card.image_uris ? card : card.card_faces?.[0];
      if (front?.image_uris) arrived(frontOf(card.name), front.image_uris.art_crop, front.artist ?? card.artist);
    }
  }
}

// A token is in no deck list, so its art is asked for as it is first seen.
async function askToken(name) {
  const at = entry(name);
  if (at.asked || painted) return;
  at.asked = true;
  // CR 111.4: the engine's name for it ends in "Token", Scryfall's does not.
  const query = encodeURIComponent(`!"${name.replace(/ Token$/, "")}" is:token`);
  const card = (await ask(`/cards/search?q=${query}&unique=art`)).find((found) => found.image_uris);
  if (card) arrived(name, card.image_uris.art_crop, card.artist);
}

// A card's art now, and `changed` called once better comes.
export function artOf(card, changed) {
  const name = frontOf(card.identity.name);
  const at = entry(name);
  if (!at.image) {
    if (card.identity.isToken) askToken(name);
    else if (!at.asked) prefetch([name]);
    at.waiting.add(changed);
  }
  return { image: at.image ?? paint(card), artist: at.artist };
}

// A stand-in: a sky, ranges of hills and a sigil, in the card's color.
const paintings = new Map();
function paint(card) {
  const name = card.identity.name;
  if (paintings.has(name)) return paintings.get(name);
  const canvas = document.createElement("canvas");
  canvas.width = 512;
  canvas.height = 374;
  const ctx = canvas.getContext("2d");
  const next = seeded(name);
  const [light, dark] = colors[keyOf(card)].frame;
  const glow = `#${colors[keyOf(card)].light.toString(16).padStart(6, "0")}`;
  const sky = ctx.createLinearGradient(0, 0, 0, 374);
  sky.addColorStop(0, "#0b0a14");
  sky.addColorStop(0.65, dark);
  sky.addColorStop(1, light);
  ctx.fillStyle = sky;
  ctx.fillRect(0, 0, 512, 374);
  const [x, y] = [130 + next() * 252, 90 + next() * 90];
  const sun = ctx.createRadialGradient(x, y, 4, x, y, 190);
  sun.addColorStop(0, "#fff");
  sun.addColorStop(0.15, glow);
  sun.addColorStop(1, "transparent");
  ctx.globalCompositeOperation = "screen";
  ctx.fillStyle = sun;
  ctx.fillRect(0, 0, 512, 374);
  for (let i = 0; i < 60; i++) {
    ctx.globalAlpha = next() * 0.7;
    ctx.fillStyle = "#fff";
    ctx.fillRect(next() * 512, next() * 220, 1.6, 1.6);
  }
  ctx.globalCompositeOperation = "source-over";
  const creature = card.types.includes("Creature");
  ctx.globalAlpha = 0.9;
  ctx.strokeStyle = glow;
  ctx.lineWidth = 3;
  const points = 3 + Math.floor(next() * 6);
  for (let ring = 0; ring < 3; ring++) {
    ctx.beginPath();
    for (let i = 0; i <= points * 2; i++) {
      const r = (creature ? 86 : 70) * (1 - ring * 0.27) * (i % 2 ? 0.45 + next() * 0.05 : 1);
      const turn = (i / points) * Math.PI + ring * 0.4;
      ctx.lineTo(x + r * Math.sin(turn), y + r * Math.cos(turn));
    }
    ctx.stroke();
  }
  ctx.globalAlpha = 1;
  for (let range = 0; range < 4; range++) {
    const phase = next() * 9;
    const rough = 0.012 + next() * 0.02;
    ctx.beginPath();
    ctx.moveTo(0, 374);
    for (let at = 0; at <= 512; at += 6) ctx.lineTo(at, 220 + range * 42 - Math.abs(Math.sin(at * rough + phase)) * 52 - Math.sin(at * 0.07 + phase) * 6);
    ctx.lineTo(512, 374);
    ctx.fillStyle = `rgba(8,7,13,${0.35 + range * 0.18})`;
    ctx.fill();
  }
  paintings.set(name, canvas);
  return canvas;
}
