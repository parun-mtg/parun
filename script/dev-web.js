// The server behind script/dev-web.sh, which runs it: builds the web client,
// serves it, and as its source changes rebuilds what the change reaches and
// has the page swap its style sheet or reload.
const { spawn } = require("child_process");
const fs = require("fs");
const http = require("http");
const path = require("path");
const { shardOf } = require("./scenario-shards.js");

const site = "dist-dev-web";
const port = Number(process.env.PORT ?? 8080);

// The parts (script/dev-web.sh) a changed file goes into.
const chunks = {
  boosters: "boosters",
  cards: "cards",
  decks: "decks",
  formats: "decks",
  "legalities.json": "rules",
  "printed-texts.json": "printed",
  "printings.json": "rules",
  puzzles: "decks",
  "scenario-manifest.json": "scenarios",
  "sticker-sheets": "rules",
};
function partsOf(file) {
  // An editor's lock and backup files.
  if (/^[.#]|~$/.test(path.basename(file))) return [];
  const [top, ...rest] = file.split("/");
  if (file === "parun.cabal") return ["page", "wasm"];
  if (/^cabal\.(wasm\.)?project(\.local)?$/.test(file)) return ["wasm"];
  if (top === "source") {
    if (file.endsWith(".hs")) return ["wasm"];
    if (file === "source/web/style.css") return ["style"];
    return rest[0] === "web" && /\.(css|html|js|png|svg|webmanifest)$/.test(file) && rest[1] !== "manabrew.js" ? ["page"] : [];
  }
  if (top !== "data") return [];
  if (rest[0] === "scenarios") return file.endsWith(".json") ? ["scenarios", `scenarios-${shardOf(rest.slice(1).join("/").slice(0, -".json".length))}`] : [];
  return Object.hasOwn(chunks, rest[0]) ? [chunks[rest[0]]] : [];
}

// What each open page is told, and compares with what it has: `version` moves
// for it to reload, `style` for it to swap the style sheet, and `problem`
// names what last failed to build.
let version = Date.now();
let style = 0;
let lanes = [];
const pages = new Set();
function state() {
  const failed = lanes.flatMap((lane) => [...lane.failed]);
  return JSON.stringify({ version, style, problem: failed.length > 0 ? `Not rebuilt: ${failed.join(", ")}. The terminal says why.` : "" });
}
const tell = (page) => page.write(`data: ${state()}\n\n`);

const run = (parts) =>
  new Promise((resolve) => {
    const child = spawn("script/dev-web.sh", parts, { stdio: "inherit" });
    child.on("error", () => resolve(false));
    child.on("exit", (code) => resolve(code === 0));
  });

// An editor may be saving it: its next change copies it then.
function putStyle() {
  try {
    fs.copyFileSync("source/web/style.css", `${site}/style.css`);
  } catch (problem) {
    if (problem.code !== "ENOENT") throw problem;
  }
}

// Builds one set of parts at a time, those that change meanwhile together
// after it, and those that failed again with the next.
function lane() {
  const waiting = new Set();
  const failed = new Set();
  let running = false;
  const build = async (parts) => {
    for (const part of parts) waiting.add(part);
    if (running) return;
    running = true;
    while (waiting.size > 0) {
      const now = [...new Set([...waiting, ...failed])];
      waiting.clear();
      const began = Date.now();
      console.log(`Building ${now.join(", ")}`);
      const built = await run(now);
      for (const part of now) {
        if (built) failed.delete(part);
        else failed.add(part);
      }
      // The page's part copied it too, maybe before its last change.
      if (built && now.includes("page")) putStyle();
      if (built) version++;
      console.log(`${built ? "Built" : "FAILED:"} ${now.join(", ")} in ${((Date.now() - began) / 1000).toFixed(1)} s`);
      for (const page of pages) tell(page);
    }
    running = false;
  };
  return { build, failed };
}
// The wasm module has a lane of its own, so nothing waits on it.
const wasmLane = lane();
const quickLane = lane();
lanes = [quickLane, wasmLane];
function build(parts) {
  const quick = parts.filter((part) => part !== "wasm");
  return Promise.all([quick.length > 0 && quickLane.build(quick), quick.length < parts.length && wasmLane.build(["wasm"])]);
}

// Changed parts gather until none has changed for a moment, so several saves
// at once cause one build.
const changed = new Set();
let settling;
function settle() {
  const parts = [...changed];
  changed.clear();
  if (parts.includes("style")) {
    putStyle();
    style++;
    for (const page of pages) tell(page);
  }
  build(parts.filter((part) => part !== "style"));
}
function change(file) {
  const parts = partsOf(file);
  if (parts.length === 0) return;
  for (const part of parts) changed.add(part);
  clearTimeout(settling);
  settling = setTimeout(settle, 200);
}

// Watches each directory rather than the tree: on Linux Node's recursive watch
// takes an inotify watch for each file, and data/ holds tens of thousands.
const watched = new Map();
function watch(directory, found) {
  const watcher = fs.watch(directory, (event, name) => {
    if (name === null) return;
    const file = path.posix.join(directory, name);
    // Made, moved or deleted: a directory of that name before is not this one.
    if (event === "rename") unwatch(file);
    if (!fs.statSync(file, { throwIfNoEntry: false })?.isDirectory()) change(file);
    else if (!watched.has(file)) {
      try {
        watch(file, change);
      } catch (problem) {
        // Deleted again meanwhile.
        if (problem.code !== "ENOENT") throw problem;
      }
    }
  });
  watcher.on("error", () => unwatch(directory));
  watched.set(directory, watcher);
  for (const entry of fs.readdirSync(directory, { withFileTypes: true })) {
    const file = path.posix.join(directory, entry.name);
    if (entry.isDirectory()) watch(file, found);
    // In a directory made since: a file may have come before the watch.
    else found?.(file);
  }
}
function unwatch(directory) {
  watched.get(directory)?.close();
  watched.delete(directory);
}

// Added to the page's head as it is served, so nothing for development goes
// into source/web: no service worker keeps the site, and the page follows
// what tell sends.
function client(mine) {
  if ("serviceWorker" in navigator) {
    navigator.serviceWorker.getRegistrations().then((kept) => kept.forEach((worker) => worker.unregister()));
    navigator.serviceWorker.register = () => new Promise(() => {});
  }
  const notice = document.createElement("p");
  notice.setAttribute("role", "status");
  notice.style.cssText = "position: fixed; inset: auto auto 0 0; z-index: 2147483647; margin: 0; padding: 0.25em 0.75em; background: #b00020; color: #fff; font: 14px sans-serif; pointer-events: none";
  new EventSource("./dev-events").onmessage = ({ data }) => {
    const now = JSON.parse(data);
    if (now.version !== mine.version) {
      location.reload();
      return;
    }
    if (now.style !== mine.style) {
      mine.style = now.style;
      const old = document.querySelectorAll('link[href*="/style.css"]');
      // The stage has a style sheet of its own, whose change reloads it.
      if (old.length === 0) return;
      const fresh = old[0].cloneNode();
      fresh.href = `./style.css?${now.style}`;
      // The old one stays until the new one has loaded, so the page never
      // shows without a style.
      fresh.onload = () => old.forEach((link) => link.remove());
      old[0].after(fresh);
    }
    notice.textContent = now.problem;
    if (now.problem) document.documentElement.append(notice);
    else notice.remove();
  };
}

const types = {
  ".css": "text/css",
  ".gz": "application/gzip",
  ".html": "text/html",
  ".js": "text/javascript",
  ".png": "image/png",
  ".svg": "image/svg+xml",
  ".wasm": "application/wasm",
  ".webmanifest": "application/manifest+json",
};
const server = http.createServer((request, response) => {
  const { pathname } = new URL(request.url, "http://localhost");
  const headers = { "Cache-Control": "no-store" };
  if (pathname === "/dev-events") {
    response.writeHead(200, { ...headers, "Content-Type": "text/event-stream" });
    pages.add(response);
    response.on("close", () => pages.delete(response));
    tell(response);
    return;
  }
  // A URL's path holds no "..", and none of the site's files needs decoding.
  const file = path.join(site, pathname === "/" ? "index.html" : pathname);
  headers["Content-Type"] = types[path.extname(file)] ?? "application/octet-stream";
  if (["/", "/index.html", "/stage.html"].includes(pathname)) {
    fs.readFile(file, "utf8", (problem, html) => {
      if (problem) return response.writeHead(404, headers).end();
      response.writeHead(200, headers).end(html.replace("<head>", () => `<head><script>(${client})(${JSON.stringify({ version, style })})</script>`));
    });
    return;
  }
  const stream = fs.createReadStream(file);
  stream.on("open", () => response.writeHead(200, headers));
  stream.on("error", () => (response.headersSent ? response.destroy() : response.writeHead(404, headers).end()));
  stream.pipe(response);
});
server.on("error", (problem) => {
  console.error(`${problem.message}; PORT picks another port`);
  process.exit(1);
});
// This machine alone, claimed before the build so a taken port fails at once.
server.listen(port, "127.0.0.1", async () => {
  fs.mkdirSync(site, { recursive: true });
  // Watched first, so a change during the first build is not missed.
  for (const directory of ["source", "data"]) watch(directory);
  // The root's own files, without its other directories.
  fs.watch(".", (_, name) => name !== null && change(name));
  await build(["page", "wasm", ...new Set(Object.values(chunks)), "shards"]);
  console.log(`Serving http://localhost:${port}/`);
});
