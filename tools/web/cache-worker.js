const release = new URL(self.location.href).searchParams.get("v");
const cachePrefix = "kingdom-game-";
const cacheName = cachePrefix + release;
const assetDirectory = `/game/${release}/`;
const gameData = ["index.pck", "index.wasm"].map(name => assetDirectory + name);
const launchAssets = [
  ...["index.js", "web-cache.js", "index.icon.png", "index.apple-touch-icon.png",
    "index.audio.worklet.js", "index.audio.position.worklet.js"].map(name => assetDirectory + name),
  "/manifest.webmanifest", "/app-icon-192.png", "/app-icon-512.png",
];

self.addEventListener("install", event => event.waitUntil(self.skipWaiting()));
self.addEventListener("activate", event => {
  event.waitUntil((async () => {
    await self.clients.claim();
    try {
      const cachesToRemove = (await caches.keys()).filter(key => key.startsWith(cachePrefix) && key !== cacheName);
      await Promise.all(cachesToRemove.map(key => caches.delete(key)));
      await cacheLaunchPage(await fetch("/", { cache: "no-cache" }));
    } catch {
      // Storage failures must not stop the game from starting.
    }
  })());
});

self.addEventListener("fetch", event => {
  const { request } = event;
  const url = new URL(request.url);
  if (request.method !== "GET" || url.origin !== self.location.origin || request.headers.has("range")) return;

  let load;
  if (request.mode === "navigate" && url.pathname === "/") {
    load = getLaunchPage(request);
  } else if (gameData.includes(url.pathname) || launchAssets.includes(url.pathname)) {
    load = getGameAsset(request);
  } else {
    return;
  }
  event.respondWith(load.then(result => result.response));
  event.waitUntil(load.then(result => result.cacheWrite).catch(() => {}));
});

async function cacheLaunchPage(response) {
  if (!response.ok) return;
  const cache = await caches.open(cacheName);
  if (await cache.match("/")) return;
  // An older worker can receive the new deployment's shell during a visit.
  if (!(await response.clone().text()).includes(`<base href="${assetDirectory}">`)) return;
  await cache.addAll(launchAssets);
  await cache.put("/", response);
}

async function getLaunchPage(request) {
  try {
    const response = await fetch(request);
    return { response, cacheWrite: cacheLaunchPage(response.clone()) };
  } catch (error) {
    const cache = await caches.open(cacheName);
    const [page, ...files] = await Promise.all(["/", ...gameData, ...launchAssets].map(url => cache.match(url)));
    if (page && files.every(Boolean)) return { response: page };
    throw error;
  }
}

async function getGameAsset(request) {
  let cache;
  try {
    cache = await caches.open(cacheName);
    const cached = await cache.match(request);
    if (cached) return { response: cached };
  } catch {
    // A private or full browser cache should fall back to the network.
  }

  const response = await fetch(request);
  if (cache && response.status === 200) {
    const cacheWrite = cache.put(request, response.clone()).catch(() => {});
    return { response, cacheWrite };
  }
  return { response };
}
