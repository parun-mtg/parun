// Card faces drawn on canvases: the whole card, for a hand and the stack, and
// the tile a permanent is on the table.
import { artOf } from "./art.js";
import { colors, keyOf, sans, serif, symbol, symbolsIn } from "./palette.js";

export const full = { width: 512, height: 716 };
export const tile = { width: 448, height: 416 };

function rounded(ctx, x, y, w, h, r) {
  ctx.beginPath();
  ctx.roundRect(x, y, w, h, r);
}
function cover(ctx, image, x, y, w, h) {
  const [iw, ih] = [image.naturalWidth || image.width, image.naturalHeight || image.height];
  const scale = Math.max(w / iw, h / ih);
  ctx.drawImage(image, (iw - w / scale) / 2, (ih - h / scale) / 3, w / scale, h / scale, x, y, w, h);
}
// The largest font of these sizes that fits the text in the width.
function fitted(ctx, text, width, from, to, font) {
  let size = from;
  do ctx.font = font(size);
  while (ctx.measureText(text).width > width && --size > to);
}
function frame(ctx, key, w, h, radius) {
  const [light, dark] = colors[key].frame;
  ctx.fillStyle = "#0d0b10";
  rounded(ctx, 0, 0, w, h, radius);
  ctx.fill();
  const fill = ctx.createLinearGradient(0, 0, w * 0.6, h);
  fill.addColorStop(0, light);
  fill.addColorStop(0.45, dark);
  fill.addColorStop(1, light);
  ctx.fillStyle = fill;
  rounded(ctx, 12, 12, w - 24, h - 24, radius - 8);
  ctx.fill();
}
function plate(ctx, key, x, y, w, h) {
  const [light, dark] = colors[key].frame;
  const fill = ctx.createLinearGradient(0, y, 0, y + h);
  fill.addColorStop(0, "#fffdf6");
  fill.addColorStop(0.2, light);
  fill.addColorStop(1, key === "B" ? "#a497ad" : light);
  ctx.shadowColor = "rgba(0,0,0,.6)";
  ctx.shadowBlur = 8;
  ctx.shadowOffsetY = 3;
  ctx.fillStyle = fill;
  rounded(ctx, x, y, w, h, h / 2.6);
  ctx.fill();
  ctx.shadowColor = "transparent";
  ctx.strokeStyle = dark;
  ctx.lineWidth = 2.5;
  ctx.stroke();
}
export const typeLine = (card) => [[...card.supertypes, ...card.types].join(" "), card.subtypes.join(" ")].filter(Boolean).join(" \u2014 ");

// A text's words and symbols, broken into lines of this width.
function wrapped(ctx, text, width, size) {
  const lines = [];
  for (const paragraph of text.split("\n")) {
    let line = [];
    let used = 0;
    const space = ctx.measureText(" ").width;
    for (const word of paragraph.split(" ")) {
      const parts = word.split(/(\{[^}]+\})/).filter(Boolean);
      const long = parts.reduce((sum, part) => sum + (part[0] === "{" ? size * 0.95 : ctx.measureText(part).width), 0);
      if (used + long > width && line.length) {
        lines.push({ line });
        line = [];
        used = 0;
      }
      line.push({ parts, at: used });
      used += long + space;
    }
    lines.push({ line, last: true });
  }
  return lines;
}
function rules(ctx, text, x, y, w, h) {
  let size = 29;
  let lines;
  let height;
  do {
    size -= 1;
    ctx.font = `500 ${size}px ${serif}`;
    lines = wrapped(ctx, text, w, size);
    height = lines.reduce((sum, { last }) => sum + size * (last ? 1.5 : 1.16), 0);
  } while (height > h && size > 12);
  let at = y + (h - height) / 2 + size;
  ctx.textAlign = "left";
  ctx.textBaseline = "alphabetic";
  for (const { line, last } of lines) {
    for (const word of line) {
      let along = x + word.at;
      for (const part of word.parts)
        if (part[0] === "{") {
          symbol(ctx, part.slice(1, -1), along, at - size * 0.79, size * 0.88);
          along += size * 0.95;
        } else {
          ctx.fillText(part, along, at);
          along += ctx.measureText(part).width;
        }
    }
    at += size * (last ? 1.5 : 1.16);
  }
}
// How a creature's size reads: bigger or smaller than its card says, or hurt.
function sizeColor(card) {
  if (card.damage > 0) return "#ff7d66";
  const counters = (card.counters.P1P1 ?? 0) - (card.counters.M1M1 ?? 0);
  return counters > 0 ? "#8dff9a" : counters < 0 ? "#ff9d8a" : "#fff";
}
function badge(ctx, text, x, y, w, h, key, ink = "#fff") {
  const [light, dark] = colors[key].frame;
  ctx.shadowColor = "rgba(0,0,0,.8)";
  ctx.shadowBlur = 14;
  ctx.fillStyle = "#15121a";
  rounded(ctx, x, y, w, h, h / 2.4);
  ctx.fill();
  ctx.shadowColor = "transparent";
  const edge = ctx.createLinearGradient(0, y, 0, y + h);
  edge.addColorStop(0, light);
  edge.addColorStop(1, dark);
  ctx.strokeStyle = edge;
  ctx.lineWidth = h * 0.09;
  ctx.stroke();
  ctx.fillStyle = ink;
  fitted(ctx, text, w * 0.8, h * 0.74, 10, (size) => `800 ${size}px ${sans}`);
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  ctx.fillText(text, x + w / 2, y + h * 0.54);
}

// The whole card.
export function drawFull(canvas, card, changed) {
  canvas.width = full.width;
  canvas.height = full.height;
  const ctx = canvas.getContext("2d");
  const key = keyOf(card);
  const { image, artist } = artOf(card, changed);
  frame(ctx, key, full.width, full.height, 30);
  ctx.save();
  rounded(ctx, 30, 62, 452, 340, 8);
  ctx.clip();
  cover(ctx, image, 30, 62, 452, 340);
  ctx.restore();
  ctx.strokeStyle = "rgba(0,0,0,.75)";
  ctx.lineWidth = 4;
  ctx.stroke();
  plate(ctx, key, 22, 24, 468, 52);
  const cost = symbolsIn(card.manaCost);
  cost.forEach((text, i) => symbol(ctx, text, 478 - (cost.length - i) * 33, 34, 31));
  ctx.fillStyle = "#15110c";
  ctx.textAlign = "left";
  ctx.textBaseline = "middle";
  fitted(ctx, card.identity.name, 438 - cost.length * 33, 31, 14, (size) => `700 ${size}px ${serif}`);
  ctx.fillText(card.identity.name, 40, 51);
  ctx.fillStyle = key === "B" ? "#d9d1dc" : "#f8f3e6";
  rounded(ctx, 30, 434, 452, 226, 8);
  ctx.fill();
  ctx.strokeStyle = colors[key].frame[1];
  ctx.lineWidth = 3;
  ctx.stroke();
  plate(ctx, key, 22, 394, 468, 46);
  ctx.fillStyle = "#15110c";
  ctx.textAlign = "left";
  ctx.textBaseline = "middle";
  const line = typeLine(card);
  fitted(ctx, line, 436, 25, 12, (size) => `700 ${size}px ${serif}`);
  ctx.fillText(line, 40, 418);
  const basic = card.supertypes.includes("Basic") && card.types.includes("Land");
  if (basic) {
    ctx.globalAlpha = 0.9;
    symbol(ctx, key, 190, 480, 132);
    ctx.globalAlpha = 1;
  } else {
    ctx.fillStyle = "#1b1611";
    rules(ctx, card.text ?? "", 48, 448, 416, card.power === null ? 200 : 180);
  }
  if (card.power !== null) badge(ctx, `${card.power}/${card.toughness}`, 358, 628, 130, 62, key, sizeColor(card));
  // Scryfall asks that an art crop be shown with its artist and owner.
  ctx.fillStyle = "rgba(255,255,255,.85)";
  ctx.font = `600 14px ${sans}`;
  ctx.textAlign = "left";
  ctx.shadowColor = "#000";
  ctx.shadowBlur = 4;
  ctx.fillText(artist ? `Illus. ${artist} \u00b7 \u2122 & \u00a9 Wizards of the Coast` : "", 34, 681, 316);
  ctx.shadowColor = "transparent";
}

const marks = {
  Flying: "M4 20C10 8 20 5 29 5C26 9 24 11 20 12C23 12 24 12 26 12C22 17 18 18 15 18C17 19 18 19 20 19C15 24 9 25 4 27Z",
  "First strike": "M6 27L9 20L23 4L28 4L28 9L12 23ZM5 19L13 27",
  "Double strike": "M4 26L8 20L18 6L22 6L21 10L11 23ZM13 28L17 22L26 9L29 9L29 13L20 25Z",
  Deathtouch: "M16 4C8 4 5 9 5 15C5 19 8 21 10 22L10 27L22 27L22 22C24 21 27 19 27 15C27 9 24 4 16 4ZM11 13L14 16L11 18L9 16ZM21 13L23 16L21 18L18 16Z",
  Lifelink: "M16 27C7 20 4 16 4 11C4 7 7 5 10 5C13 5 15 7 16 9C17 7 19 5 22 5C25 5 28 7 28 11C28 16 25 20 16 27Z",
  Trample: "M6 6L16 16L26 6L26 14L16 24L6 14ZM6 17L16 27L26 17L26 20L16 30L6 20Z",
  Vigilance: "M2 16C7 8 25 8 30 16C25 24 7 24 2 16ZM16 11A5 5 0 1 0 16 21A5 5 0 1 0 16 11Z",
  Haste: "M4 9L18 9L16 13L2 13ZM8 15L30 15L27 19L6 19ZM4 21L20 21L18 25L2 25Z",
  Reach: "M15 29L15 10L8 16L8 11L16 3L24 11L24 16L17 10L17 29Z",
  Menace: "M4 5L13 12L16 9L19 12L28 5L25 20L16 28L7 20ZM10 16L15 19L12 21ZM22 16L17 19L20 21Z",
  Defender: "M16 3L27 7L27 16C27 23 22 27 16 30C10 27 5 23 5 16L5 7Z",
  Hexproof: "M16 3L27 9L27 23L16 29L5 23L5 9ZM16 8L9 12L9 20L16 24L23 20L23 12Z",
  Indestructible: "M16 2L20 12L30 12L22 19L25 29L16 23L7 29L10 19L2 12L12 12Z",
  Flash: "M18 2L6 18L14 18L12 30L26 12L18 12Z",
};
const paths = new Map(Object.entries(marks).map(([name, path]) => [name, new Path2D(path)]));

// A permanent's tile: its art, name, keywords, counters and size.
export function drawTile(canvas, card, changed) {
  canvas.width = tile.width;
  canvas.height = tile.height;
  const ctx = canvas.getContext("2d");
  const key = keyOf(card);
  const { image } = artOf(card, changed);
  frame(ctx, key, tile.width, tile.height, 34);
  ctx.save();
  rounded(ctx, 22, 22, 404, 372, 20);
  ctx.clip();
  cover(ctx, image, 22, 22, 404, 372);
  const shade = ctx.createLinearGradient(0, 22, 0, 394);
  shade.addColorStop(0, "rgba(5,3,8,.82)");
  shade.addColorStop(0.24, "rgba(5,3,8,0)");
  shade.addColorStop(0.66, "rgba(5,3,8,0)");
  shade.addColorStop(1, "rgba(5,3,8,.7)");
  ctx.fillStyle = shade;
  ctx.fillRect(0, 0, 448, 416);
  ctx.restore();
  ctx.strokeStyle = "rgba(0,0,0,.7)";
  ctx.lineWidth = 4;
  ctx.stroke();
  ctx.fillStyle = "#fff";
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  fitted(ctx, card.identity.name, 384, 36, 20, (size) => `700 ${size}px ${serif}`);
  ctx.shadowColor = "#000";
  ctx.shadowBlur = 8;
  ctx.fillText(card.identity.name, 224, 53);
  ctx.shadowColor = "transparent";
  card.keywords
    .filter((word) => paths.has(word))
    .slice(0, 4)
    .forEach((word, i) => {
      ctx.save();
      ctx.translate(34 + i * 58, 330);
      ctx.fillStyle = "rgba(12,9,16,.82)";
      rounded(ctx, 0, 0, 52, 52, 14);
      ctx.fill();
      ctx.translate(9, 8);
      ctx.scale(1.08, 1.08);
      ctx.fillStyle = "#ffe7a8";
      ctx.fill(paths.get(word), "evenodd");
      ctx.restore();
    });
  Object.entries(card.counters)
    .slice(0, 3)
    .forEach(([kind, count], i) => {
      const words = { P1P1: `+${count}/+${count}`, M1M1: `\u2212${count}/\u2212${count}` };
      badge(ctx, words[kind] ?? `${count} ${kind.toLowerCase()}`, 300, 86 + i * 50, 122, 42, kind === "M1M1" ? "B" : "G");
    });
  if (card.power !== null) {
    const left = card.toughness - card.damage;
    badge(ctx, `${card.power}/${card.damage > 0 ? left : card.toughness}`, 288, 322, 144, 76, key, sizeColor(card));
  } else if (card.counters.LOYALTY) badge(ctx, `${card.counters.LOYALTY}`, 340, 322, 92, 76, key);
}

// The back every card shares: Parun's ring and lambda.
export function drawBack(canvas) {
  canvas.width = full.width;
  canvas.height = full.height;
  const ctx = canvas.getContext("2d");
  ctx.fillStyle = "#0d0b10";
  rounded(ctx, 0, 0, 512, 716, 30);
  ctx.fill();
  const fill = ctx.createRadialGradient(256, 358, 20, 256, 358, 430);
  fill.addColorStop(0, "#8a5bd6");
  fill.addColorStop(0.5, "#3d2470");
  fill.addColorStop(1, "#150c2b");
  ctx.fillStyle = fill;
  rounded(ctx, 16, 16, 480, 684, 22);
  ctx.fill();
  ctx.save();
  ctx.clip();
  ctx.strokeStyle = "rgba(226,201,255,.13)";
  ctx.lineWidth = 2;
  for (let i = 0; i < 48; i++) {
    ctx.beginPath();
    for (let r = 120; r < 460; r += 8) ctx.lineTo(256 + r * Math.cos(i * 0.131 + r * 0.006), 358 + r * Math.sin(i * 0.131 + r * 0.006));
    ctx.stroke();
  }
  ctx.restore();
  ctx.strokeStyle = "#d9b45f";
  ctx.lineWidth = 5;
  rounded(ctx, 34, 34, 444, 648, 14);
  ctx.stroke();
  ctx.lineWidth = 1.5;
  rounded(ctx, 44, 44, 424, 628, 10);
  ctx.stroke();
  // The logo's shapes (icon.svg), about its middle.
  ctx.shadowColor = "#d7b3ff";
  ctx.shadowBlur = 34;
  ctx.fillStyle = ctx.strokeStyle = "#fff";
  ctx.translate(256, 358);
  ctx.scale(1.3, 1.3);
  ctx.translate(-128, -128);
  ctx.lineWidth = 26;
  ctx.beginPath();
  ctx.arc(128, 128, 84, 0, 7);
  ctx.stroke();
  for (const path of logo) ctx.fill(path);
}
const logo = ["M61.6 16L94.4 16L194.4 240L161.6 240Z", "M140.4 136.4L94.2 204.9L69.3 188.1L115.6 119.6Z"].map((path) => new Path2D(path));
