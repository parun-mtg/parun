// Packs data as the web client reads it: bundles of records, each a key and
// its JSON minified, each of those followed by a NUL
// (Parun.Registry.Bundle), so that the engine decodes only what it asks for.
//   node script/bundle-data.js cards|rules DIR
// writes DIR's bundles of the cards or of the printings and legalities.
const fs = require("fs");
const path = require("path");
const { minify } = require("./minify-json.js");

// By code point, as Haskell orders Text, rather than by UTF-16 unit.
const order = (a, b) => Buffer.compare(Buffer.from(a), Buffer.from(b));
const sorted = (object) => Object.entries(object).sort(([a], [b]) => order(a, b));
const write = (directory, name, records) => fs.writeFileSync(path.join(directory, `${name}.bundle`), records.map(([key, json]) => `${key}\0${json}\0`).join(""));

// Four bundles (Parun.Registry.bundlePaths), each in path order: the cards
// with several faces and the variants, whose names their files are not named
// for, then the rest in three of equal count.
function cards(directory) {
  const root = "data/cards";
  const several = [];
  const rest = [];
  for (const file of fs.readdirSync(root).filter((name) => name.endsWith(".json")).sort(order)) {
    const json = minify(fs.readFileSync(path.join(root, file), "utf8"));
    const { faces, variant } = JSON.parse(json);
    (faces.length > 1 || variant ? several : rest).push([file, json]);
  }
  const slice = Math.ceil(rest.length / 3);
  write(directory, "cards-0", several);
  for (const k of [0, 1, 2]) write(directory, `cards-${k + 1}`, rest.slice(k * slice, (k + 1) * slice));
}

// Each set, its printings and who drew them by its code; the credits; each card's
// first printing by its key, as Parun.Registry.firstPrintings finds it, with the
// `others`, the sets it has an English printing in besides that printing's, if
// that is one; and its legalities.
function rules(directory) {
  const { printings, sets } = JSON.parse(fs.readFileSync("data/printings.json", "utf8"));
  const art = JSON.parse(fs.readFileSync("data/printing-art.json", "utf8"));
  const firsts = new Map();
  for (const [set, byNumber] of sorted(printings)) {
    for (const [number, { card, marks }] of sorted(byNumber)) {
      // "l" is Parun.Types.PrintingMark's ForeignLanguage.
      const english = !marks?.includes("l");
      if (!firsts.has(card)) firsts.set(card, { set, number, english });
      const first = firsts.get(card);
      if (english && !(first.english && first.set === set)) first.others = [...new Set(first.others).add(set)];
    }
  }
  for (const first of firsts.values()) delete first.english;
  const bundle = (name, object) => write(directory, name, sorted(object).map(([key, value]) => [key, JSON.stringify(value)]));
  bundle("printings", printings);
  bundle("sets", sets);
  bundle("first-printings", Object.fromEntries(firsts));
  bundle("credits", { credits: art.credits });
  bundle("printing-art", art.sets);
  bundle("legalities", JSON.parse(fs.readFileSync("data/legalities.json", "utf8")).cards);
}

const [what, directory] = process.argv.slice(2);
const bundles = { cards, rules };
if (!Object.hasOwn(bundles, what) || directory === undefined) {
  console.error("usage: node script/bundle-data.js cards|rules DIR");
  process.exit(2);
}
bundles[what](directory);
