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

function displayKingdomStartupFailure(error, displayFailureNotice) {
  displayFailureNotice(error);
  const notice = document.getElementById("status-notice");
  document.getElementById("status-splash").hidden = true;
  notice.classList.add("kingdom-startup-failure");
  const message = document.createElement("p");
  message.id = "kingdom-startup-message";
  message.textContent = "게임을 불러오지 못했습니다.";
  const retry = document.createElement("button");
  retry.type = "button";
  retry.id = "kingdom-retry";
  retry.textContent = "다시 시도";
  retry.setAttribute("aria-describedby", message.id);
  retry.addEventListener("click", () => location.reload());
  notice.replaceChildren(message, retry);
  retry.focus();
}
