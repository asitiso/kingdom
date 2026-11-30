import { createHash } from "node:crypto";
import { createReadStream } from "node:fs";
import { copyFile, mkdir, readFile, readdir, realpath, rm, writeFile } from "node:fs/promises";
import { dirname, join } from "node:path";

const [source, output] = process.argv.slice(2);
const assetNames = (await readdir(source)).filter(name => name.startsWith("index.") && name !== "index.html").sort();
const originalEngine = await readFile(join(source, "index.js"), "utf8");
// Let a failed response body reject the package read and reach Godot's retry loop.
const streamCompletion = /(onloadprogress\(reader, controller\)\.then\(function \(\) \{\r?\n\s+controller\.close\(\);\r?\n\s+\})\);/g;
if ([...originalEngine.matchAll(streamCompletion)].length !== 1) {
  throw new Error("The Godot Web downloader changed. Check the response stream error handling.");
}
const engine = originalEngine.replace(streamCompletion, "$1, error => controller.error(error));");
const hash = createHash("sha256");
for (const name of assetNames) {
  const fileHash = createHash("sha256");
  if (name === "index.js") {
    fileHash.update(engine);
  } else {
    for await (const chunk of createReadStream(join(source, name))) {
      fileHash.update(chunk);
    }
  }
  hash.update(name).update(fileHash.digest());
}
const release = hash.digest("hex").slice(0, 20);
const gameDirectory = join(output, "game");
const original = await readFile(join(source, "index.html"), "utf8");
const startupFailure = "}, displayFailureNotice);";
const splashSource = 'src="index.png"';
const progressElement = '<progress id="status-progress"></progress>';
const progressDisplay = "statusProgress.style.display";
const progressCallback = "'onProgress': function (current, total) {";
const shellMarkers = [
  "<head>", "engine.startGame({", splashSource, progressElement, progressDisplay, progressCallback, startupFailure,
];
if (shellMarkers.some(marker => original.split(marker).length !== 2)) {
  throw new Error("The Godot Web shell changed. Check the web startup integration.");
}
const shell = original.replace('<html lang="en">', '<html lang="ko">').replace("<head>", `<head>
    <base href="/game/${release}/">
    <link rel="manifest" href="/manifest.webmanifest">
    <meta name="theme-color" content="#191526">
    <meta name="apple-mobile-web-app-title" content="왕국의 길">
    <style>
      body #status { background: #191526; }
      #status > #status-splash {
        width: clamp(5rem, 24vmin, 9rem);
        height: auto;
        border-radius: 1rem;
      }
      @media (max-height: 450px) {
        #status > #status-splash { top: 10%; bottom: auto; }
      }
      #kingdom-progress {
        display: none;
        position: absolute;
        bottom: 8%;
        width: min(82%, 26rem);
        box-sizing: border-box;
        padding: 0.8rem 1rem;
        border: 1px solid #927347;
        border-radius: 0.5rem;
        background: #241f36;
        color: #fff0cf;
        font: 600 1rem system-ui, sans-serif;
        text-align: center;
      }
      #kingdom-progress-text { margin: 0 0 0.5rem; font-variant-numeric: tabular-nums; }
      #kingdom-progress #status-progress {
        display: block;
        position: static;
        width: 100%;
        height: 0.65rem;
        accent-color: #f0c477;
      }
      #status-notice.kingdom-startup-failure {
        padding: 1.25rem;
        border-color: #927347;
        background: #241f36;
        color: #fff0cf;
      }
      #kingdom-startup-message { margin: 0 0 1rem; }
      #kingdom-loading-delay p { margin: 0.75rem 0 0.5rem; }
      #kingdom-retry, .kingdom-retry {
        min-height: 48px;
        padding: 0.5rem 1.25rem;
        border: 1px solid #f1d18c;
        border-radius: 0.5rem;
        background: #f0c477;
        color: #241c31;
        font: inherit;
        font-weight: bold;
        cursor: pointer;
      }
      #kingdom-retry:focus-visible, .kingdom-retry:focus-visible {
        outline: 2px solid white;
        outline-offset: 3px;
      }
    </style>
    <script src="/web-cache.js"></script>`)
  .replace(splashSource, 'src="/app-icon-192.png"')
  .replace(progressElement, `<div id="kingdom-progress">
      <p id="kingdom-progress-text">다운로드 준비 중</p>
      <progress id="status-progress" aria-label="게임 데이터 다운로드"></progress>
      <div id="kingdom-loading-delay" hidden>
        <p id="kingdom-loading-delay-message">게임 로딩이 지연되고 있습니다.</p>
        <button type="button" class="kingdom-retry" aria-describedby="kingdom-loading-delay-message">다시 시도</button>
      </div>
    </div>`)
  .replace(progressDisplay, "statusProgress.parentElement.style.display")
  .replace(progressCallback, `${progressCallback}\n\t\t\t\treportKingdomStartupProgress(current, total);`)
  .replace("engine.startGame({", "startKingdomGame(engine, {")
  .replace(startupFailure, "}, error => displayKingdomStartupFailure(error, displayFailureNotice));");

await mkdir(gameDirectory, { recursive: true });
const resolvedGameDirectory = await realpath(gameDirectory);
if (dirname(resolvedGameDirectory) !== await realpath(output)) {
  throw new Error("The generated game directory is outside the build output.");
}
const assetDirectory = join(resolvedGameDirectory, release);
await mkdir(assetDirectory, { recursive: true });
await Promise.all(assetNames.map(name => name === "index.js"
  ? writeFile(join(assetDirectory, name), engine)
  : copyFile(join(source, name), join(assetDirectory, name))));
const webFiles = ["web-cache.js", "cache-worker.js", "manifest.webmanifest", "app-icon-512.png"];
await Promise.all(webFiles.map(name => copyFile(join("tools", "web", name), join(output, name))));
await copyFile(join(source, "index.icon.png"), join(output, "app-icon-192.png"));
await writeFile(join(output, "index.html"), shell);

// Remove older generated files when building repeatedly in the same workspace.
for (const entry of await readdir(resolvedGameDirectory, { withFileTypes: true })) {
  if (!entry.isDirectory() || !/^[a-f0-9]{20}$/.test(entry.name) || entry.name === release) continue;
  const oldRelease = await realpath(join(resolvedGameDirectory, entry.name));
  if (dirname(oldRelease) !== resolvedGameDirectory) {
    throw new Error("A previous Web release is outside the generated game directory.");
  }
  await rm(oldRelease, { recursive: true });
}
await Promise.all(assetNames.map(name => rm(join(output, name), { force: true })));
