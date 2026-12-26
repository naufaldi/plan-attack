// Checks that the public site serves the build in a folder made by tools\site.ps1.
//   node tools/check-live.mjs <site folder> <site address>
// Tries for a few minutes, because a new deploy can take a moment to reach every server.
import { createHash } from 'node:crypto';
import { readFile, readdir } from 'node:fs/promises';
import path from 'node:path';

const TRIES = 6;
const WAIT_MS = 10_000;
const REQUEST_MS = 60_000;

const [folder, address] = process.argv.slice(2);
if (!folder || !address) {
  console.error('Usage: node tools/check-live.mjs <site folder> <site address>');
  process.exit(2);
}

const sha256 = (bytes) => createHash('sha256').update(bytes).digest('hex');
const local = (name) => readFile(path.join(folder, name));

async function onlyEntry(dir) {
  const names = await readdir(path.join(folder, dir));
  if (names.length !== 1) throw new Error(`${dir} should hold one entry, not ${names.length}`);
  return names[0];
}

async function get(name) {
  const response = await fetch(new URL(name, address), {
    cache: 'no-store',
    signal: AbortSignal.timeout(REQUEST_MS),
  });
  if (response.status !== 200) throw new Error(`${name || 'home page'} answered ${response.status}`);
  return { headers: response.headers, bytes: Buffer.from(await response.arrayBuffer()) };
}

async function expectText(name, text) {
  if (!(await get(name)).bytes.includes(text)) throw new Error(`${name || 'home page'} does not mention ${text}`);
}

async function expectFile(name) {
  const { headers, bytes } = await get(name);
  const wanted = sha256(await local(name));
  if (sha256(bytes) !== wanted) throw new Error(`${name} is not this build's file, SHA-256 ${wanted}`);
  return headers;
}

const apk = `downloads/${await onlyEntry('downloads')}`;
const game = `play/game/${await onlyEntry('play/game')}`;
const apkSha = sha256(await local(apk));

async function check() {
  const files = await readdir(path.join(folder, game));
  const [wasm] = await Promise.all([
    expectFile(`${game}/index.wasm`),
    ...files.filter((name) => name !== 'index.wasm').map((name) => expectFile(`${game}/${name}`)),
    expectFile(apk),
    expectText('', apkSha),
    expectText('play/', path.basename(apk)),
    expectText('play/frame.html', `${path.basename(game)}/index.js`),
  ]);
  const type = wasm.get('content-type');
  const encoding = wasm.get('content-encoding');
  if (type !== 'application/wasm') throw new Error(`index.wasm arrives as ${type}`);
  if (!['br', 'gzip', 'zstd'].includes(encoding)) throw new Error('index.wasm is not compressed');
  console.log(`index.wasm: ${type}, ${encoding}`);
}

for (let attempt = 1; ; attempt++) {
  try {
    await check();
    console.log(`${address} serves this build. APK SHA-256 ${apkSha}`);
    break;
  } catch (error) {
    console.error(`Try ${attempt} of ${TRIES}: ${error.message}`);
    if (attempt === TRIES) process.exit(1);
    await new Promise((resolve) => setTimeout(resolve, WAIT_MS));
  }
}
