async function startKingdomGame(engine, options) {
  if ("serviceWorker" in navigator && "caches" in window) {
    const release = new URL(document.baseURI).pathname.split("/")[2];
    const workerUrl = new URL(`/cache-worker.js?v=${release}`, location.origin).href;
    let timer;
    let onControllerChange;
    try {
      const controllerReady = new Promise(resolve => {
        onControllerChange = () => {
          if (navigator.serviceWorker.controller?.scriptURL === workerUrl) resolve();
        };
        navigator.serviceWorker.addEventListener("controllerchange", onControllerChange);
        onControllerChange();
      });
      const registered = navigator.serviceWorker.register(workerUrl);
      await Promise.race([
        Promise.all([registered, controllerReady]),
        new Promise(resolve => { timer = setTimeout(resolve, 1500); }),
      ]);
    } catch {
      // Browsers that block service workers can still load the game normally.
    } finally {
      clearTimeout(timer);
      navigator.serviceWorker.removeEventListener("controllerchange", onControllerChange);
    }
  }
  return engine.startGame(options);
}
