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

async function get(name, coding) {
  const response = await fetch(new URL(name, address), {
    cache: 'no-store',
    headers: coding ? { 'Accept-Encoding': coding } : {},
    signal: AbortSignal.timeout(REQUEST_MS),
  });
  if (response.status !== 200) throw new Error(`${name || 'home page'} answered ${response.status}`);
  return { headers: response.headers, bytes: Buffer.from(await response.arrayBuffer()) };
}

async function expectText(name, ...texts) {
  const { bytes } = await get(name);
  for (const text of texts) {
    if (!bytes.includes(text)) throw new Error(`${name || 'home page'} does not mention ${text}`);
  }
}

async function expectFile(name, coding) {
  const { headers, bytes } = await get(name, coding);
  const wanted = sha256(await local(name));
  if (sha256(bytes) !== wanted) throw new Error(`${name} is not this build's file, SHA-256 ${wanted}`);
  return headers;
}

const apk = `downloads/${await onlyEntry('downloads')}`;
const game = `play/game/${await onlyEntry('play/game')}`;
const apkSha = sha256(await local(apk));
const home = 'https://break-orbit.pages.dev/';

// Cloudflare can prepend its managed directives. The complete rules we shipped
// must still be present, including the sitemap, with Windows or Unix newlines.
async function checkRobots() {
  const { bytes } = await get('robots.txt');
  const normalize = data => data.toString('utf8').replaceAll('\r\n', '\n').trimEnd();
  const rules = normalize(await local('robots.txt'));
  const live = normalize(bytes);
  if (!rules.includes(`Sitemap: ${home}sitemap.xml`) || !(live === rules || live.endsWith('\n' + rules))) {
    throw new Error('robots.txt is missing this build’s rules or sitemap');
  }
}

function checkPage(route, ...markers) {
  return expectText(route, ...markers,
    `<link rel="canonical" href="${home}${route}">`,
    `<meta property="og:url" content="${home}${route}">`,
    `<meta property="og:image" content="${home}break-orbit.png">`,
    '<meta name="twitter:card" content="summary_large_image">');
}

async function checkGameFile(name, type, coding) {
  const headers = await expectFile(`${game}/${name}`, coding);
  const actual = headers.get('content-type');
  const encoding = headers.get('content-encoding');
  if (actual !== type) throw new Error(`${name} arrives as ${actual}`);
  if (coding ? encoding !== coding : !['br', 'gzip', 'zstd'].includes(encoding)) {
    throw new Error(`${name} expected ${coding || 'compression'}, got ${encoding}`);
  }
  if (!headers.get('cache-control')?.includes('immutable')) throw new Error(`${name} is missing immutable caching`);
  console.log(`${name}: ${type}, ${encoding}`);
}

async function check() {
  const files = await readdir(path.join(folder, game));
  const packs = files.filter(name => name.endsWith('.pck'));
  if (packs.length !== 1) throw new Error('Expected exactly one game pack');
  const [pack] = packs;
  const shots = await readdir(path.join(folder, 'flight'));
  const localPages = ['localhost', '127.0.0.1', '[::1]'].includes(new URL(address).hostname);
  const codings = localPages ? ['br', 'gzip'] : [undefined];
  const [card, sitemap] = await Promise.all([
    expectFile('break-orbit.png'),
    expectFile('sitemap.xml'),
    checkRobots(),
    ...shots.map(name => expectFile(`flight/${name}`)),
    ...codings.map(coding => checkGameFile('index.wasm', 'application/wasm', coding)),
    ...codings.map(coding => checkGameFile(pack, 'application/octet-stream', coding)),
    ...files.filter(name => name !== 'index.wasm' && name !== pack).map(name => expectFile(`${game}/${name}`)),
    expectFile(apk),
    checkPage('', apkSha, path.basename(apk), 'application/ld+json', 'data-rotation="['),
    checkPage('play/', path.basename(apk)),
    expectText('play/frame.html', `${path.basename(game)}/index.js`, `${path.basename(game)}/${pack}`,
      '<meta name="robots" content="noindex">'),
  ]);
  if (card.get('content-type') !== 'image/png') throw new Error('The social card must be a PNG');
  if (!sitemap.get('content-type')?.startsWith('application/xml')) throw new Error('The sitemap must be XML');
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
