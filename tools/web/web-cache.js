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
  const delayNotice = document.getElementById("kingdom-loading-delay");
  if (!delayNotice) return engine.startGame(options);
  delayNotice.querySelector("button").addEventListener("click", () => location.reload());
  let lastReceived = 0;
  let lastProgressAt = performance.now();
  const delayTimer = setInterval(() => {
    if (delayNotice.hidden && performance.now() - lastProgressAt >= 20_000) {
      delayNotice.hidden = false;
    }
  }, 1000);

  try {
    return await engine.startGame({
      ...options,
      onProgress(current, total) {
        if (current !== lastReceived) {
          lastReceived = current;
          lastProgressAt = performance.now();
          if (!delayNotice.hidden) delayNotice.hidden = true;
        }
        options.onProgress(current, total);
      },
    });
  } finally {
    clearInterval(delayTimer);
  }
}

function reportKingdomStartupProgress(current, total) {
  const label = document.getElementById("kingdom-progress-text");
  let message = "게임 데이터 받는 중";
  if (total > 0) {
    message = current >= total
      ? "게임 시작 준비 중"
      : `${message} ${Math.floor(current / total * 100)}%`;
  }
  if (label.textContent !== message) label.textContent = message;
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
