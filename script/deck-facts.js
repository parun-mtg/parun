// Has a built web client work out the facts of the decks it ships
// (Parun.Browser.DeckFacts), as it would in a browser on every visit:
//   node script/deck-facts.js SITE FILE
// runs SITE's module over SITE's own cards, rules and decks, before
// script/build-web.sh names its files by their hashes, and writes FILE.
const fs = require("fs");
const path = require("path");
const { pathToFileURL } = require("url");
const { gunzipSync } = require("zlib");

const [site, file] = process.argv.slice(2);
if (file === undefined) {
  console.error("usage: node script/deck-facts.js SITE FILE");
  process.exit(2);
}
const load = (name) => import(pathToFileURL(path.resolve(site, name)));

async function main() {
  const { ConsoleStdout, File, OpenFile, PreopenDirectory, WASI } = await load("browser_wasi_shim/index.js");
  const { merge, untar } = await load("data.js");
  const { default: jsffi } = await load("ghc_wasm_jsffi.js");
  const mounted = new PreopenDirectory("/data", new Map());
  for (const chunk of ["cards-0", "cards-1", "cards-2", "cards-3", "rules", "decks"]) {
    merge(mounted.dir, untar(new Uint8Array(gunzipSync(fs.readFileSync(path.join(site, `${chunk}.tar.gz`))))));
  }
  const line = () => ConsoleStdout.lineBuffered((said) => console.error(said));
  const wasi = new WASI([], [], [new OpenFile(new File([])), line(), line(), mounted], { debug: false });
  const exports = {};
  const module = await WebAssembly.compile(fs.readFileSync(path.join(site, "parun.wasm")));
  const instance = await WebAssembly.instantiate(module, { ghc_wasm_jsffi: jsffi(exports), wasi_snapshot_preview1: wasi.wasiImport });
  Object.assign(exports, instance.exports);
  wasi.initialize(instance);
  const facts = await instance.exports.deckFacts();
  if (facts === "") throw new Error("no deck has facts");
  fs.writeFileSync(file, facts);
}

main().then(
  () => process.exit(0),
  (problem) => {
    console.error(problem);
    process.exit(1);
  },
);
