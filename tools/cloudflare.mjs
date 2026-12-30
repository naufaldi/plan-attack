// Packs build/site for Cloudflare Pages into build/cloudflare. It publishes nothing.
//   node tools/cloudflare.mjs
//
// Precompress the game once per build. Store the APK in parts under the 25 MiB limit.
import { createHash } from 'node:crypto';
import { copyFile, lstat, mkdir, readFile, readdir, rm, stat, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { brotliCompressSync, brotliDecompressSync, gunzipSync, gzipSync } from 'node:zlib';

const MIB = 1024 * 1024;
const MAX_FILE = 25 * MIB;
const PART = 20 * MIB;
const YEAR = 'public, max-age=31536000, immutable';
const PUBLIC = new Set(['.html', '.css', '.js', '.png', '.webp', '.xml', '.ttf', '.txt', '.pck', '.wasm', '.apk']);

const repo = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const site = path.join(repo, 'build', 'site');
const out = path.join(repo, 'build', 'cloudflare');
const source = (name) => path.join(repo, 'cloudflare', name);
const sha256 = (bytes) => createHash('sha256').update(bytes).digest('hex');

async function write(name, bytes) {
  const file = path.join(out, name);
  await mkdir(path.dirname(file), { recursive: true });
  await writeFile(file, bytes);
}

/** The one name that matches. A second build in the folder means it is stale. */
function only(names, pattern) {
  const found = names.filter((name) => pattern.test(name));
  if (found.length !== 1) throw new Error(`Expected one file like ${pattern}, found ${found.length}`);
  return found[0];
}

async function pack() {
  const names = [];
  for (const entry of await readdir(site, { recursive: true, withFileTypes: true })) {
    if (entry.isDirectory()) continue;
    const name = path.relative(site, path.join(entry.parentPath, entry.name)).replaceAll('\\', '/');
    if (!entry.isFile() || /(^|\/)\./.test(name) || (name !== '_headers' && !PUBLIC.has(path.extname(name)))) {
      throw new Error(`${name} should not be published`);
    }
    names.push(name);
  }
  const apk = only(names, /\.apk$/);
  const wasm = only(names, /\.wasm$/);
  const pack = only(names, /\.pck$/);
  if (!/^index-[0-9a-f]{12}\.pck$/.test(path.basename(pack)) || path.dirname(pack) !== path.dirname(wasm)) {
    throw new Error('Expected one versioned game pack alongside the runtime');
  }
  if (!/^downloads\/[0-9A-Za-z.-]+\.apk$/.test(apk) || !/^play\/game\/[0-9a-f]{8}\/index\.wasm$/.test(wasm)) {
    throw new Error('Unexpected APK or game path. Rebuild the site with tools/site.ps1.');
  }
  for (const file of ['_headers', 'index.html', 'play/index.html', 'play/frame.html',
    'break-orbit.png', 'robots.txt', 'sitemap.xml',
    wasm.replace(/\.wasm$/, '.js')]) {
    if (!names.includes(file)) throw new Error(`Missing ${file}. Rebuild the site with tools/site.ps1.`);
  }

  for (const name of names) {
    if (name === apk || name === wasm || name === pack) continue;
    await mkdir(path.dirname(path.join(out, name)), { recursive: true });
    await copyFile(path.join(site, name), path.join(out, name));
  }

  const files = {};
  /** Stores one large file, then reads it back to prove it is unchanged. */
  async function store(name, chunks, unpack, encoding = 'raw') {
    const parts = chunks.map((_, i) => `/_parts/${path.basename(name)}.${encoding}.${i + 1}`);
    for (const [i, part] of parts.entries()) await write(part, chunks[i]);
    const saved = Buffer.concat(await Promise.all(parts.map((part) => readFile(path.join(out, part)))));
    if (sha256(unpack(saved)) !== sha256(await readFile(path.join(site, name)))) {
      throw new Error(`${name} changed while it was packed`);
    }
    console.log(`${name} (${encoding}): ${saved.length} bytes`);
    return { parts, length: saved.length };
  }

  for (const name of [wasm, pack]) {
    const bytes = await readFile(path.join(site, name));
    files[`/${name}`] = {
      headers: {
        'Content-Type': name === wasm ? 'application/wasm' : 'application/octet-stream',
        'Cache-Control': `${YEAR}, no-transform`,
        Vary: 'Accept-Encoding',
      },
      br: await store(name, [brotliCompressSync(bytes)], brotliDecompressSync, 'br'),
      gzip: await store(name, [gzipSync(bytes, { level: 9 })], gunzipSync, 'gzip'),
      length: bytes.length,
    };
  }

  const bytes = await readFile(path.join(site, apk));
  const chunks = [];
  for (let at = 0; at < bytes.length; at += PART) chunks.push(bytes.subarray(at, at + PART));
  files[`/${apk}`] = {
    ...await store(apk, chunks, saved => saved),
    headers: {
      'Content-Type': 'application/vnd.android.package-archive',
      'Content-Disposition': `attachment; filename="${path.basename(apk)}"`,
      'Cache-Control': `${YEAR}, no-transform`,
    },
  };

  const worker = await readFile(source('worker.js'), 'utf8');
  const slot = 'const FILES = {};';
  if (worker.split(slot).length !== 2) throw new Error(`worker.js needs one line "${slot}"`);
  await write('_worker.js', worker.replace(slot, () => `const FILES = ${JSON.stringify(files, null, 2)};`));
  // Without a 404 page, Pages answers every wrong address with the home page.
  await copyFile(source('404.html'), path.join(out, '404.html'));
  const include = ['/downloads/*', '/_parts/*', `/${wasm}`, `/${pack}`];
  await write('_routes.json', JSON.stringify({ version: 1, include, exclude: [] }, null, 2));

  for (const entry of await readdir(out, { recursive: true, withFileTypes: true })) {
    const file = path.join(entry.parentPath, entry.name);
    if (entry.isFile() && (await stat(file)).size > MAX_FILE) throw new Error(`${file} is over 25 MiB`);
  }
}

// Refuse junctions before replacing generated files, as tools/site.ps1 does.
for (const folder of [path.dirname(out), site, out]) {
  const info = await lstat(folder).catch((error) => {
    if (error.code !== 'ENOENT' || folder !== out) throw error;
  });
  if (info && (!info.isDirectory() || info.isSymbolicLink())) {
    throw new Error(`Expected a local build directory at ${folder}`);
  }
}
await rm(out, { recursive: true, force: true });
try {
  await pack();
  console.log(`cloudflare: ${out}`);
} catch (error) {
  // A half-finished folder must never be published.
  await rm(out, { recursive: true, force: true });
  console.error(`Not packed: ${error.message}`);
  process.exit(1);
}
