// The web client's service worker: keeps the content-addressed files
// (script/build-web.sh names each by a hash of its contents) once fetched,
// so a later visit loads the engine without downloading it again, and asks
// the network first for the page itself, so a new build is picked up.
const store = "parun";
const addressed = /-[0-9a-f]{16}(\.[a-z]+)$/;

self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (event) => event.waitUntil(self.clients.claim()));

self.addEventListener("fetch", (event) => {
  const url = new URL(event.request.url);
  if (event.request.method !== "GET" || url.origin !== location.origin) return;
  // The page's look for a newer build (page.js), which no kept copy answers.
  if (event.request.cache === "no-store") return;
  event.respondWith(addressed.test(url.pathname) ? kept(event, event.request) : fresh(event.request));
});

// The page asks for a file to be kept that it fetched before this worker ran,
// the engine's module on a first visit (page.js): read again from the browser's
// own cache where that holds it.
self.addEventListener("message", (event) => {
  const request = new Request(event.data.keep, { cache: "force-cache" });
  if (addressed.test(new URL(request.url).pathname)) event.waitUntil(kept(event, request));
});

// A content-addressed file never changes, so a kept copy is always right;
// keeping a new one drops the older builds' copies of the same file. It is
// answered as it downloads, so the module compiles meanwhile.
async function kept(event, request) {
  const cache = await caches.open(store);
  const hit = await cache.match(request);
  if (hit) return hit;
  const response = await fetch(request);
  if (response.ok) event.waitUntil(keep(cache, request, response.clone()));
  return response;
}
async function keep(cache, request, response) {
  const { pathname } = new URL(request.url);
  const stem = pathname.replace(addressed, "$1");
  for (const old of await cache.keys()) {
    const path = new URL(old.url).pathname;
    if (path !== pathname && path.replace(addressed, "$1") === stem) await cache.delete(old);
  }
  await cache.put(request, response);
}

// Anything else from the network, a kept copy only when offline.
async function fresh(request) {
  const cache = await caches.open(store);
  try {
    const response = await fetch(request);
    if (response.ok) await cache.put(request, response.clone());
    return response;
  } catch (problem) {
    const hit = await cache.match(request);
    if (hit) return hit;
    throw problem;
  }
}
