// Parun as an engine for Manabrew (https://github.com/witchesofthehill/manabrew),
// speaking its protocol: load() mounts the cards and starts the wasm module,
// and each method of the Game it resolves to answers at once
// (Parun.Web.Manabrew.Host). A tab or a Web Worker loads it once.
import { ConsoleStdout, File, OpenFile, PreopenDirectory, WASI } from "./browser_wasi_shim/index.js";
import { gunzip, merge, untar } from "./data.js";
import jsffi from "./ghc_wasm_jsffi.js";

const files = {
  wasm: new URL("./parun.wasm", import.meta.url),
  data: new URL("./data.bin", import.meta.url),
};

// `get` fetches a file by its URL, as fetch does.
export default async function load({ wasm = files.wasm, data = files.data, get = fetch } = {}) {
  const compiling = get(wasm).then(async (response) => {
    if (!response.ok) throw new Error(`${wasm}: ${response.status}`);
    return WebAssembly.compile(await response.arrayBuffer());
  });
  const [module, bytes] = await Promise.all([compiling, get(data).then(gunzip)]);
  const mounted = new PreopenDirectory("/data", new Map());
  merge(mounted.dir, untar(bytes));
  const wasi = new WASI([], [], [
    new OpenFile(new File([])),
    ConsoleStdout.lineBuffered((line) => console.log(line)),
    ConsoleStdout.lineBuffered((line) => console.warn(line)),
    mounted,
  ], { debug: false });
  const exports = {};
  const instance = await WebAssembly.instantiate(module, {
    ghc_wasm_jsffi: jsffi(exports),
    wasi_snapshot_preview1: wasi.wasiImport,
  });
  Object.assign(exports, instance.exports);
  wasi.initialize(instance);
  return new Game(await instance.exports.manabrew());
}

export class Game {
  #caller;
  #reading = false;
  constructor(caller) {
    this.#caller = caller;
  }
  #call(method, ...args) {
    const { throws, value } = JSON.parse(this.#caller(method, JSON.stringify(args)));
    if (throws !== undefined) throw new Error(throws);
    return value;
  }
  // Reads the card pool between other calls, a slice at a time, so that the
  // first prompt to name a card doesn't wait for all of it.
  #readAhead() {
    if (this.#reading) return;
    this.#reading = true;
    const slice = () => {
      if (this.#call("ahead")) setTimeout(slice);
    };
    setTimeout(slice);
  }
  manabrewProtocolVersion() {
    return 7;
  }
  registerManabrewDeckSources(decks) {
    return this.#call("register", decks);
  }
  validateManabrewMatchConfig(config) {
    return this.#call("validate", config);
  }
  startManabrewMatch(config) {
    const started = this.#call("start", config);
    this.#readAhead();
    return started;
  }
  manabrewView(viewer = null) {
    return this.#call("view", viewer);
  }
  manabrewPublicState() {
    return this.#call("view", null).state;
  }
  manabrewRespond(player, promptId, output) {
    return this.#call("respond", player, promptId, output);
  }
  manabrewApplyDirective(player, directive) {
    return this.#call("direct", player, directive);
  }
}
