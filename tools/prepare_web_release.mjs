import { createHash } from "node:crypto";
import { createReadStream } from "node:fs";
import { copyFile, mkdir, readFile, readdir, realpath, rm, writeFile } from "node:fs/promises";
import { dirname, join } from "node:path";

const [source, output] = process.argv.slice(2);
const assetNames = (await readdir(source)).filter(name => name.startsWith("index.") && name !== "index.html").sort();
const hash = createHash("sha256");
for (const name of assetNames) {
  const fileHash = createHash("sha256");
  for await (const chunk of createReadStream(join(source, name))) {
    fileHash.update(chunk);
  }
  hash.update(name).update(fileHash.digest());
}
const release = hash.digest("hex").slice(0, 20);
const gameDirectory = join(output, "game");
const original = await readFile(join(source, "index.html"), "utf8");
const startupFailure = "}, displayFailureNotice);";
if (!original.includes("<head>") || !original.includes("engine.startGame({") ||
    original.split(startupFailure).length !== 2) {
  throw new Error("The Godot Web shell changed. Check the web startup integration.");
}
const shell = original.replace('<html lang="en">', '<html lang="ko">').replace("<head>", `<head>
    <base href="/game/${release}/">
    <link rel="manifest" href="/manifest.webmanifest">
    <meta name="theme-color" content="#191526">
    <meta name="apple-mobile-web-app-title" content="왕국의 길">
    <style>
      #status-notice.kingdom-startup-failure {
        padding: 1.25rem;
        border-color: #927347;
        background: #241f36;
        color: #fff0cf;
      }
      #kingdom-startup-message { margin: 0 0 1rem; }
      #kingdom-retry {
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
      #kingdom-retry:focus-visible { outline: 2px solid white; outline-offset: 3px; }
    </style>
    <script src="/web-cache.js"></script>`)
  .replace("engine.startGame({", "startKingdomGame(engine, {")
  .replace(startupFailure, "}, error => displayKingdomStartupFailure(error, displayFailureNotice));");

await mkdir(gameDirectory, { recursive: true });
const resolvedGameDirectory = await realpath(gameDirectory);
if (dirname(resolvedGameDirectory) !== await realpath(output)) {
  throw new Error("The generated game directory is outside the build output.");
}
const assetDirectory = join(resolvedGameDirectory, release);
await mkdir(assetDirectory, { recursive: true });
await Promise.all(assetNames.map(name => copyFile(join(source, name), join(assetDirectory, name))));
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
