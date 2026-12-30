import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test from 'node:test';
import { brotliCompressSync, gzipSync } from 'node:zlib';

// Run the real Pages worker with a tiny pair of precompressed responses.
const name = '/play/game/11223344/index.wasm';
const bytes = Buffer.from('small test payload');
const parts = { br: brotliCompressSync(bytes), gzip: gzipSync(bytes) };
const descriptor = coding => ({ parts: ['/_parts/' + coding], length: parts[coding].length });
const files = {
  [name]: { headers: { 'Content-Type': 'application/wasm', Vary: 'Accept-Encoding' },
    br: descriptor('br'), gzip: descriptor('gzip'), length: bytes.length },
};
const source = await readFile(new URL('../cloudflare/worker.js', import.meta.url), 'utf8');
const code = source.replace('const FILES = {};', 'const FILES = ' + JSON.stringify(files) + ';');
const worker = (await import('data:text/javascript;base64,' + Buffer.from(code).toString('base64'))).default;

function request(accept, { method = 'GET', path = name, original, missing } = {}) {
  const req = new Request('https://game.test' + path, { method, headers: { 'Accept-Encoding': accept } });
  if (original !== undefined) req.cf = { clientAcceptEncoding: original };
  const assets = { fetch(part) {
    if (missing) return new Response('asset missing', { status: 404 });
    assert.equal(part.method, method);
    const data = parts[new URL(part.url).pathname.split('/').pop()];
    assert.ok(data);
    return new Response(method === 'HEAD' ? null : data);
  } };
  return worker.fetch(req, { ASSETS: assets });
}

test('the original browser header wins and disabled encodings stay disabled', async () => {
  for (const [accept, original, expected] of [
    ['gzip, deflate, br, zstd', undefined, 'br'],
    ['gzip, br', 'gzip', 'gzip'],
    ['br;q=0.25, gzip;q=0.7', undefined, 'gzip'],
    ['GZIP, BR;q=0', undefined, 'gzip'],
    ['*', '', null],
    ['br, gzip', 'br;q=0,gzip;q=0', null],
    ['identity', undefined, null],
  ]) {
    const reply = await request(accept, { original });
    assert.equal(reply.status, 200);
    assert.equal(reply.headers.get('content-encoding'), expected);
    assert.equal(reply.headers.get('vary'), 'Accept-Encoding');
    assert.equal(reply.headers.get('content-type'), 'application/wasm');
    const body = Buffer.from(await reply.arrayBuffer());
    assert.equal(reply.headers.get('content-length'), String(body.length));
    assert.deepEqual(body, parts[expected] ?? bytes);
  }
});

test('HEAD has the selected length, private parts and missing downloads stay unavailable', async () => {
  const head = await request('br', { method: 'HEAD' });
  assert.equal(head.status, 200);
  assert.equal(head.body, null);
  assert.equal(head.headers.get('content-length'), String(parts.br.length));
  for (const [options, status] of [
    [{ path: '/_parts/br' }, 404], [{ path: name + '.old' }, 404],
    [{ method: 'POST' }, 405], [{ missing: true }, 502],
  ]) {
    const reply = await request('gzip', options);
    assert.equal(reply.status, status);
    assert.equal(reply.headers.get('cache-control'), 'no-store');
    assert.equal(reply.headers.get('x-content-type-options'), 'nosniff');
  }
});
