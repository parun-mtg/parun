// The web client's engine, in a Web Worker: runs the wasm module and so the
// game, sending each view's patches to the page (page.js) and taking the
// page's events back. Parun's data directory is mounted at /data, empty at
// first and filled in memory chunk by chunk as each downloads.
import { ConsoleStdout, File, OpenFile, PreopenDirectory, WASI } from "./browser_wasi_shim/index.js";
import { gunzip, merge, unmerge, untar } from "./data.js";
import jsffi from "./ghc_wasm_jsffi.js";

// What Haskell calls (Parun.Browser): patches go to the page, and the page's
// events come to the function the engine listens with.
let dispatch = null;
globalThis.parunApply = (json) => {
  if (!started) {
    started = true;
    phase("started");
  }
  postMessage({ patches: json });
};
globalThis.parunListen = (listener) => {
  dispatch = listener;
};
// An event dropped (Parun.Browser.dispatch) clears the page's busy look.
globalThis.parunDropped = () => postMessage({ dropped: true });
// The page's first message holds the decks it saved (page.js), mounted
// before the deck list is read, and the game in progress it kept, read
// before the engine starts; every other is an event, with the version of
// the view it was made on, none from the page's own chrome. The wasm module
// comes the same way, compiled by the page (index.html), with its file's name;
// the data, which would only slow its download, is fetched from then on.
let moduleCompiled;
const moduleArrived = new Promise((resolve) => {
  moduleCompiled = resolve;
});
let savedDecks;
const savedArrived = new Promise((resolve) => {
  savedDecks = resolve;
});
onmessage = ({ data }) => {
  if ("saved" in data) savedDecks(data);
  else if ("module" in data) {
    moduleCompiled(data);
    fetchMore();
  } else if ("linked" in data) {
    linked.push(JSON.stringify(data.linked));
    globalThis.parunWake?.();
  } else dispatch?.(data.type, String(data.version ?? ""), data.path, data.value);
};

// The data channels to other browsers live on the page (page.js), since a
// worker has no RTCPeerConnection: Haskell asks for each step through
// parunLink, and what each channel says (Parun.Browser.Linked) waits here,
// a line of JSON each, until Haskell takes it.
let linked = [];
globalThis.parunTakeLinks = () => {
  const taken = linked.join("\n");
  linked = [];
  return taken;
};
globalThis.parunLink = (op) => postMessage({ link: op });
// Another page's build is not this one's (Parun.Web.Link.drift): said in a
// notice of the page's.
globalThis.parunWarn = (text) => postMessage({ warning: text });

// The game in progress is kept by the page (Parun.Browser.keepGame) to pick
// up after a reload, as parunKeptGame.
globalThis.parunKeepGame = (op) => postMessage({ game: op });

// The screen shown, as its query (Parun.Browser.locate), goes to the page's
// address bar, a new entry of its history if pushed.
globalThis.parunLocate = (search, push) => postMessage({ locate: { search, push } });

// The games this browser finished (Parun.Browser.keepPlayed), each a
// summary line and its scenario file by its key, in IndexedDB rather than
// localStorage: a scenario runs to tens of kilobytes, and the saved decks
// share localStorage's few megabytes. All are read once, before the engine
// starts, and held here.
const playedStore = "played";
const playedDb = new Promise((resolve, reject) => {
  const opening = indexedDB.open("parun", 1);
  opening.onupgradeneeded = () => opening.result.createObjectStore(playedStore);
  opening.onsuccess = () => resolve(opening.result);
  opening.onerror = () => reject(opening.error);
});
const playedRead = playedDb
  .then(
    (db) =>
      new Promise((resolve, reject) => {
        const kept = new Map();
        const walk = db.transaction(playedStore).objectStore(playedStore).openCursor();
        walk.onsuccess = () => {
          const at = walk.result;
          if (!at) resolve(kept);
          else {
            kept.set(at.key, at.value);
            at.continue();
          }
        };
        walk.onerror = () => reject(walk.error);
      }),
  )
  .catch((problem) => {
    console.warn(problem);
    return new Map();
  });
function changePlayed(change) {
  playedDb
    .then((db) => {
      const writing = db.transaction(playedStore, "readwrite");
      writing.onerror = () => console.warn(writing.error);
      change(writing.objectStore(playedStore));
    })
    .catch((problem) => console.warn(problem));
}
let played = new Map();
// Each game's key and summary, a tab between them, a line each.
globalThis.parunPlayed = () => Array.from(played, ([key, game]) => `${key}\t${game.summary}`).join("\n");
globalThis.parunPlayedScenario = (key) => played.get(key)?.scenario ?? "";
globalThis.parunKeepPlayed = (key, summary, scenario) => {
  played.set(key, { summary, scenario });
  changePlayed((store) => store.put({ summary, scenario }, key));
};
// A file to save (Parun.Browser.download) goes to the page, since a worker
// has no document to save it from.
globalThis.parunDownload = (name, text) => postMessage({ download: { name, text } });
globalThis.parunForgetPlayed = (key) => {
  played.delete(key);
  changePlayed((store) => store.delete(key));
};
// Every game, those another tab kept since this one loaded too.
globalThis.parunClearPlayed = () => {
  played.clear();
  changePlayed((store) => store.clear());
};

// Each load phase's time goes to the page.
let started = false;
let mark = performance.now();
function phase(name) {
  const now = performance.now();
  postMessage({ phase: `${name} in ${Math.round(now - mark)} ms` });
  mark = now;
}

const query = new URLSearchParams(location.search);
// The engine starts on an empty /data.
const mounted = new PreopenDirectory("/data", new Map());

// Saved decks (Parun.Browser.saveDeck) live at decks/saved/<slug>.txt,
// written and deleted here and kept by the page.
function savedTree(decks) {
  const files = new Map(Object.entries(decks).map(([slug, text]) => [`${slug}.txt`, new File(new TextEncoder().encode(text))]));
  return new Map([["decks", new Map([["saved", files]])]]);
}
globalThis.parunSave = (slug, text) => {
  merge(mounted.dir, savedTree({ [slug]: text }));
  postMessage({ save: { slug, text } });
};
// Your name (Parun.Browser.keepName), kept by the page.
globalThis.parunKeepName = (name) => postMessage({ name });
// The event in progress (Parun.Browser.keepEvent), likewise, to pick up on a
// later visit as parunKeptEvent.
globalThis.parunKeepEvent = (event) => postMessage({ event });
globalThis.parunForget = (slug) => {
  mounted.dir.contents.get("decks")?.contents.get("saved")?.contents.delete(`${slug}.txt`);
  postMessage({ forget: slug });
};

// The data's chunks (script/build-web.sh), fetched two at a time in this
// order once the module has arrived, each merged into /data and then named
// to Haskell (Parun.Browser.nextInput), a failed one with a leading "!". The
// scenarios' list and shards, the printed texts and the boosters are fetched
// only when Haskell asks for them (parunWant), as a replay and a card's sheet
// do. script/build-web.sh lists the shards, "scenarios-0" and on.
const urls = {
  decks: "./decks.tar.gz",
  "cards-0": "./cards-0.tar.gz",
  "cards-1": "./cards-1.tar.gz",
  "cards-2": "./cards-2.tar.gz",
  "cards-3": "./cards-3.tar.gz",
  rules: "./rules.tar.gz",
  scenarios: "./scenarios.tar.gz",
  // @SHARDS@
  printed: "./printed.tar.gz",
  boosters: "./boosters.tar.gz",
};
const queue = ["decks", "cards-0", "cards-1", "cards-2", "cards-3", "rules"];
const asked = new Set(queue);
let arrivals = [];
globalThis.parunTakeArrivals = () => {
  const taken = arrivals.join("\n");
  arrivals = [];
  return taken;
};
// A chunk Haskell needs now goes to the front of the queue.
globalThis.parunWant = (name) => {
  if (!(name in urls)) return;
  if (asked.has(name)) {
    const at = queue.indexOf(name);
    if (at > 0) queue.unshift(...queue.splice(at, 1));
  } else {
    asked.add(name);
    queue.unshift(name);
  }
  fetchMore();
};
// A shard's files are remembered until Haskell is done with them
// (Parun.Web.Loading.release), then taken out of /data; wanted again, it is
// fetched again.
const shards = new Map();
globalThis.parunRelease = (name) => {
  if (!shards.has(name)) return;
  unmerge(mounted.dir, shards.get(name));
  mounted.listing = undefined;
  shards.delete(name);
  asked.delete(name);
};
// Two at once, so one downloads while the other waits for its first byte.
let fetching = 0;
function fetchMore() {
  while (fetching < 2 && queue.length > 0) fetchAll();
}
async function fetchAll() {
  fetching++;
  while (queue.length > 0) {
    const name = queue.shift();
    try {
      const tree = untar(await gunzip(await fetch(urls[name])));
      merge(mounted.dir, tree);
      if (name.startsWith("scenarios-")) shards.set(name, tree);
      if (name === "decks") merge(mounted.dir, savedTree((await savedArrived).saved));
      // The root's listing, if read, is read afresh.
      mounted.listing = undefined;
      phase(name);
      arrivals.push(name);
    } catch (problem) {
      console.warn(problem);
      arrivals.push(`!${name}`);
      // Its sheet offers another try (Parun.Web.Printed).
      if (name === "printed") asked.delete(name);
    }
    globalThis.parunWake?.();
  }
  fetching--;
}

// A page's memory grows to the heap's peak and never shrinks, and iOS ends a
// page that takes too much. GHC's collector by default lets the heap
// double before it collects all of it, then copies what lives beside it:
// compacted in place once a third larger, it peaks at about half that. The
// runtime reads its options here, as -with-rtsopts does nothing with
// -no-hs-main.
const collecting = ["parun", "+RTS", "-c", "-F1.3", "-RTS"];

// The page's own query, naming its screen (Parun.Web.Route), goes in as
// parun_query, the auto-pass level the page kept (page.js) as parun_level,
// your name the page kept as parun_name, and a host's code from a link to
// join its game as parun_offer. The page's version
// and the engine's file, which script/build-web.sh names by its hash, are the
// build this page tells another it plays with (Parun.Web.Link).
const { module, file: engineFile } = await moduleArrived;
const passed = ["level", "name", "query", "offer"].filter((key) => query.has(key)).map((key) => `parun_${key}=${query.get(key)}`);
const wasi = new WASI(collecting, [`parun_build=${query.get("version")}/${engineFile.slice(2)}`, ...passed], [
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
phase("compiled");
wasi.initialize(instance);
globalThis.parunKeptGame = (await savedArrived).game ?? "";
globalThis.parunKeptEvent = (await savedArrived).event ?? "";
played = await playedRead;
// The game runs inside start, waiting on the page between answers.
// An exception Haskell does not catch rejects start's promise; the page says so.
instance.exports.start().catch((error) => postMessage({ phase: `engine failed: ${error.message}` }));
