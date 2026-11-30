const release = new URL(self.location.href).searchParams.get("v");
const cachePrefix = "kingdom-game-";
const cacheName = cachePrefix + release;
const assetDirectory = `/game/${release}/`;
const gameFiles = ["index.pck", "index.wasm"];
const launchFiles = ["index.js", "web-cache.js", "index.icon.png", "index.apple-touch-icon.png",
  "index.audio.worklet.js", "index.audio.position.worklet.js"];
const sharedFiles = ["/manifest.webmanifest", "/app-icon-192.png", "/app-icon-512.png"];
const launchAssets = [
  ...launchFiles.map(name => assetDirectory + name),
  ...sharedFiles,
];
const versionedFiles = [...gameFiles, ...launchFiles];

self.addEventListener("install", event => event.waitUntil(self.skipWaiting()));
self.addEventListener("activate", event => {
  event.waitUntil((async () => {
    await self.clients.claim();
    try {
      await caches.open(cacheName);
      await pruneOldCaches();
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
  const gameAsset = /^\/game\/([a-f0-9]{20})\/([^/]+)$/.exec(url.pathname);
  if (request.mode === "navigate" && url.pathname === "/") {
    load = getLaunchPage(request);
  } else if (sharedFiles.includes(url.pathname)) {
    load = getSharedAsset(request);
  } else if (gameAsset && versionedFiles.includes(gameAsset[2])) {
    load = gameAsset[1] === release
      ? getGameAsset(request, gameFiles.includes(gameAsset[2]))
      : getPreviousAsset(request, gameAsset[1]);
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
  await pruneOldCaches();
}

async function getLaunchPage(request) {
  try {
    const response = await fetch(request);
    return { response, cacheWrite: cacheLaunchPage(response.clone()) };
  } catch {
    try {
      for (const name of [cacheName, ...await previousCacheNames()]) {
        const page = await completeLaunchPage(name);
        if (page) return { response: page };
      }
    } catch {
      // Show the same recovery action if the browser cannot read its cache.
    }
    return { response: offlineLaunchNotice() };
  }
}

function offlineLaunchNotice() {
  return new Response(`<!doctype html>
<html lang="ko">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>잊혀진 왕국의 길</title>
<style>
  body { margin: 0; padding: 1rem; box-sizing: border-box; min-height: 100vh;
    display: grid; place-items: center; background: #191526; color: #fff0cf;
    font: 1rem/1.55 system-ui, sans-serif; word-break: keep-all; }
  main { box-sizing: border-box; width: min(100%, 28rem); padding: 1.5rem;
    border: 1px solid #927347; border-radius: .75rem; background: #241f36; }
  h1 { margin: 0; font-size: 1.35rem; }
  p { margin: .65rem 0 1.15rem; }
  a { display: inline-grid; place-items: center; min-height: 48px; padding: 0 1.25rem;
    border-radius: .5rem; background: #f0c477; color: #241c31; font-weight: bold;
    text-decoration: none; }
  a:focus-visible { outline: 2px solid white; outline-offset: 3px; }
</style>
<main>
  <h1>인터넷 연결이 필요합니다</h1>
  <p>게임 다운로드를 마치면 오프라인에서도 열 수 있습니다.</p>
  <a href="/">다시 시도</a>
</main>
</html>`, {
    status: 503,
    headers: { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store" },
  });
}

async function previousCacheNames() {
  const names = (await caches.keys()).filter(name => name.startsWith(cachePrefix));
  const currentIndex = names.indexOf(cacheName);
  return (currentIndex === -1 ? names : names.slice(0, currentIndex)).reverse();
}

async function completeLaunchPage(name) {
  const page = await caches.match("/", { cacheName: name });
  if (!page) return;
  const directory = `/game/${name.slice(cachePrefix.length)}/`;
  const files = [...versionedFiles.map(file => directory + file), ...sharedFiles];
  const cached = await Promise.all(files.map(url => caches.match(url, { cacheName: name })));
  if (cached.every(Boolean)) return page;
}

async function pruneOldCaches() {
  const previous = await previousCacheNames();
  if (!previous.length) return;
  let keep;
  if (!await completeLaunchPage(cacheName)) {
    for (const name of previous) {
      if (await completeLaunchPage(name)) {
        keep = name;
        break;
      }
    }
  }
  await Promise.all(previous.filter(name => name !== keep).map(name => caches.delete(name)));
}

async function getSharedAsset(request) {
  try {
    return await getGameAsset(request);
  } catch (error) {
    for (const name of await previousCacheNames()) {
      const cached = await caches.match(request, { cacheName: name });
      if (cached) return { response: cached };
    }
    throw error;
  }
}

async function getPreviousAsset(request, version) {
  let cached;
  try {
    cached = await caches.match(request, { cacheName: cachePrefix + version });
  } catch {
    // Cross-version requests still work online if browser storage is unavailable.
  }
  return { response: cached || await fetch(request) };
}

async function getGameAsset(request, isGameData = false) {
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
    const cacheWrite = cache.put(request, response.clone()).then(() => {
      if (isGameData) return pruneOldCaches();
    }).catch(() => {});
    return { response, cacheWrite };
  }
  return { response };
}
