const release = new URL(self.location.href).searchParams.get("v");
const cachePrefix = "kingdom-game-";
const cacheName = cachePrefix + release;
const assetDirectory = `/game/${release}/`;

self.addEventListener("install", event => event.waitUntil(self.skipWaiting()));
self.addEventListener("activate", event => {
  event.waitUntil((async () => {
    await self.clients.claim();
    try {
      const cachesToRemove = (await caches.keys()).filter(key => key.startsWith(cachePrefix) && key !== cacheName);
      await Promise.all(cachesToRemove.map(key => caches.delete(key)));
    } catch {
      // Storage failures must not stop the game from starting.
    }
  })());
});

self.addEventListener("fetch", event => {
  const { request } = event;
  const url = new URL(request.url);
  if (request.method !== "GET" || url.origin !== self.location.origin || request.headers.has("range") ||
      ![assetDirectory + "index.pck", assetDirectory + "index.wasm"].includes(url.pathname)) return;

  const load = getGameAsset(request);
  event.respondWith(load.then(result => result.response));
  event.waitUntil(load.then(result => result.cacheWrite).catch(() => {}));
});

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
