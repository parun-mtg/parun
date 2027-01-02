// The stage's engine, in a Web Worker: the web client's wasm module, started
// by its other door (Parun.Browser.Stage) to play one match at a time. The
// page sends where its files are, since only the page's own HTML knows what
// script/build-web.sh named them.
let hear;
const greeted = new Promise((resolve) => {
  hear = resolve;
});
let answer = null;
let player = null;
onmessage = ({ data }) => {
  if (data.files) hear(data.files);
  else if (data.play) play(data.play);
  else if (data.answer) {
    answer?.(JSON.stringify(data.answer));
    answer = null;
  }
};
const say = (type, value) => postMessage({ type, value });

globalThis.parunScene = (json) => say("scene", JSON.parse(json));
globalThis.parunAsk = (json) =>
  new Promise((resolve) => {
    answer = resolve;
    say("ask", JSON.parse(json));
  });

async function play(config) {
  try {
    say("over", JSON.parse(await player(JSON.stringify(config))));
  } catch (error) {
    say("failed", String(error.message ?? error));
  }
}

async function start() {
  const files = await greeted;
  const [{ ConsoleStdout, File, OpenFile, PreopenDirectory, WASI }, { gunzip, merge, untar }, { default: jsffi }] = await Promise.all([import(files.shim), import(files.data), import(files.glue)]);
  const steps = files.chunks.length + 2;
  let done = 0;
  const step = () => say("progress", ++done / steps);
  const mounted = new PreopenDirectory("/data", new Map());
  const text = (path) => new TextDecoder().decode(path.split("/").reduce((at, name) => at.contents.get(name), mounted.dir).data);
  const [module] = await Promise.all([
    WebAssembly.compileStreaming(fetch(files.wasm)).finally(step),
    ...files.chunks.map(async (url, i) => {
      const response = await fetch(url);
      if (!response.ok) throw new Error(`${url}: ${response.status}`);
      merge(mounted.dir, untar(await gunzip(response)));
      // The decks come first, so their art can be asked for meanwhile.
      if (i === 0) say("decks", Object.fromEntries(files.decks.map((path) => [path, text(`decks/${path}.txt`)])));
      step();
    }),
  ]);
  // As the web client's engine collects (source/web/engine.js).
  const wasi = new WASI(
    ["parun", "+RTS", "-c", "-F1.3", "-RTS"],
    [],
    [new OpenFile(new File([])), ConsoleStdout.lineBuffered((line) => console.log(line)), ConsoleStdout.lineBuffered((line) => console.warn(line)), mounted],
    { debug: false },
  );
  const exports = {};
  const instance = await WebAssembly.instantiate(module, { ghc_wasm_jsffi: jsffi(exports), wasi_snapshot_preview1: wasi.wasiImport });
  Object.assign(exports, instance.exports);
  wasi.initialize(instance);
  player = await instance.exports.stage();
  step();
  say("ready");
}
start().catch((error) => say("failed", String(error.message ?? error)));
