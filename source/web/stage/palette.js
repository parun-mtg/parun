// The five colors, colorless and gold: as light, as a card's frame (light to
// dark) and as ink on it.
export const colors = {
  W: { name: "White", light: 0xffe9a8, frame: ["#f3ead0", "#b9a774"], ink: "#2b2413" },
  U: { name: "Blue", light: 0x4fb4ff, frame: ["#7fc0ea", "#1d527f"], ink: "#08182a" },
  B: { name: "Black", light: 0xb266ff, frame: ["#8d7f95", "#2c2432"], ink: "#120c16" },
  R: { name: "Red", light: 0xff6a2e, frame: ["#ee9069", "#8c2a17"], ink: "#260a04" },
  G: { name: "Green", light: 0x6be36b, frame: ["#93c383", "#22532e"], ink: "#0a1d0d" },
  C: { name: "Colorless", light: 0xcfd8e6, frame: ["#c3c9d1", "#5b6470"], ink: "#14181d" },
  M: { name: "Gold", light: 0xffcc55, frame: ["#eed27f", "#8d6a1c"], ink: "#2a1e05" },
};
// The palette key of a card's colors, a land's being those it makes.
export function keyOf(card) {
  const letters = card.types?.includes("Land") ? made(card) : card.color || "";
  return letters.length === 0 ? "C" : letters.length === 1 ? letters : "M";
}
function made(card) {
  const basics = { Plains: "W", Island: "U", Swamp: "B", Mountain: "R", Forest: "G" };
  const found = new Set(card.subtypes.map((type) => basics[type]).filter(Boolean));
  for (const line of (card.text ?? "").matchAll(/Add ([^.]*)/g)) for (const [, letter] of line[1].matchAll(/\{([WUBRG])\}/g)) found.add(letter);
  return [...found].join("");
}

// The mana symbols' shapes in a 32 by 32 box, those of the web client's page
// (index.html).
export const shapes = {
  W: [new Path2D("M16 4.5L18.41 10.18L24.13 7.87L21.82 13.59L27.5 16L21.82 18.41L24.13 24.13L18.41 21.82L16 27.5L13.59 21.82L7.87 24.13L10.18 18.41L4.5 16L10.18 13.59L7.87 7.87L13.59 10.18Z")],
  U: [new Path2D("M5 12.5q2.75-4 5.5 0t5.5 0t5.5 0t5.5 0M5 20.5q2.75-4 5.5 0t5.5 0t5.5 0t5.5 0"), 3.4],
  B: [new Path2D("M14.87 5.5A10.5 10.5 0 1 0 24.95 19.36A8.6 8.6 0 0 1 14.87 5.5Z")],
  R: [
    new Path2D(
      "M15.2 4.5c1 4.2 4.6 5.9 6.6 9.6c.9-1.3 1-2.9.7-4.4c2.9 2.6 4.5 6.2 4.5 9.3c0 5.2-4.6 8.5-10.4 8.5S6.2 24.2 6.2 19.2c0-3.3 1.8-5.6 3.6-7.6c.1 1.6.7 2.9 1.9 3.7c-.4-4.4 1.3-7.9 3.5-10.8Zm.9 11.4c-2.5 2.4-3.9 4.4-3.9 6.5c0 2 1.7 3.3 3.9 3.3s3.9-1.3 3.9-3.3c0-2.1-1.4-4.1-3.9-6.5Z",
    ),
  ],
  G: [new Path2D("M7.5 25.5C6.6 14.8 13.4 6.6 26 6c.8 12.6-7 19.6-17.4 19.6l-2.4 2.4-1.4-1.4ZM9.6 24.3l1.2 1.1C16.4 19.6 19.9 15 22.4 9.6c-4 3.9-8.4 8.5-12.8 14.7Z")],
  C: [new Path2D("M16 5.5L25.09 10.75L25.09 21.25L16 26.5L6.91 21.25L6.91 10.75ZM10.8 13L10.8 19L16 22L21.2 19L21.2 13L16 10Z")],
  T: [new Path2D("M8.3 22.7A8 8 0 1 1 22 17M17.6 15.4H26.4L22 21.6Z"), 3.2],
};
const discs = { W: "#f7efd2", U: "#a9d6f2", B: "#b9adc0", R: "#f3a684", G: "#a3cf9c" };

// Draws a mana symbol, the text between its braces, in a box of this size.
export function symbol(ctx, text, x, y, size) {
  ctx.save();
  ctx.translate(x, y);
  ctx.scale(size / 32, size / 32);
  ctx.fillStyle = "rgba(0,0,0,.45)";
  disc(ctx, 16, 17.6, 15.5);
  const halves = text.split("/").filter((half) => half !== "P");
  ctx.fillStyle = discs[halves[0]] ?? "#cdc8c0";
  disc(ctx, 16, 16, 15.5);
  if (halves.length > 1) {
    ctx.fillStyle = discs[halves[1]] ?? "#cdc8c0";
    ctx.beginPath();
    ctx.arc(16, 16, 15.5, -Math.PI / 4, (Math.PI * 3) / 4);
    ctx.fill();
  }
  ctx.fillStyle = ctx.strokeStyle = "#17130f";
  const glyph = halves.length === 1 && shapes[text];
  if (glyph) {
    const [path, stroke] = glyph;
    if (stroke) {
      ctx.lineWidth = stroke;
      ctx.lineCap = "round";
      ctx.stroke(path);
    } else ctx.fill(path, "evenodd");
  } else {
    ctx.font = `700 ${text.length > 2 ? 13 : 23}px ${sans}`;
    ctx.textAlign = "center";
    ctx.textBaseline = "middle";
    ctx.fillText(text, 16, 17.5);
  }
  ctx.restore();
}
function disc(ctx, x, y, r) {
  ctx.beginPath();
  ctx.arc(x, y, r, 0, 7);
  ctx.fill();
}
export const symbolsIn = (cost) => [...(cost ?? "").matchAll(/\{([^}]+)\}/g)].map((found) => found[1]);

export const serif = '"Palatino Linotype", Palatino, "Book Antiqua", "URW Palladio L", P052, Charter, "Bitstream Charter", Georgia, serif';
export const sans = 'Inter, "Avenir Next", "Segoe UI", system-ui, sans-serif';
