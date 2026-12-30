import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test from 'node:test';

const site = file => readFile(new URL('../site/' + file, import.meta.url), 'utf8');
const base = 'https://break-orbit.pages.dev/';
const poster = base + 'break-orbit.png';

test('both public routes are discoverable and share one full-size card', async () => {
  const png = await readFile(new URL('../site/break-orbit.png', import.meta.url));
  assert.equal(png.subarray(0, 8).toString('hex'), '89504e470d0a1a0a');
  assert.equal(png.readUInt32BE(16), 1200);
  assert.equal(png.readUInt32BE(20), 630);
  const titles = new Set();
  for (const route of ['', 'play/']) {
    const html = await site(route + 'index.html');
    const meta = Object.fromEntries([...html.matchAll(/<meta (?:name|property)="([^"]+)" content="([^"]+)">/g)]
      .map(([, key, value]) => [key, value]));
    const title = html.match(/<title>(.+)<\/title>/)[1];
    titles.add(title);
    assert.ok(html.includes(`<link rel="canonical" href="${base + route}">`));
    assert.equal(meta.robots, 'max-image-preview:large');
    assert.equal(meta['og:url'], base + route);
    assert.equal(meta['og:image:width'], '1200');
    assert.equal(meta['og:image:height'], '630');
    assert.equal(meta['og:image:type'], 'image/png');
    assert.equal(meta['twitter:card'], 'summary_large_image');
    for (const prefix of ['og', 'twitter']) {
      assert.equal(meta[prefix + ':image'], poster);
      assert.match(meta[prefix + ':image:alt'], /Break Orbit/);
      assert.equal(meta[prefix + ':title'], title);
      assert.equal(meta[prefix + ':description'], meta.description);
    }
    assert.ok(html.includes('{{APK_PATH}}') && html.includes('{{APK_NAME}}'));
    assert.doesNotMatch(html, /download="[^"]+\.apk"/);
  }
  assert.equal(titles.size, 2);
  assert.match(await site('play/frame.html'), /name="robots" content="noindex"/);
  assert.ok((await site('robots.txt')).includes('Sitemap: ' + base + 'sitemap.xml'));
  const urls = [...(await site('sitemap.xml')).matchAll(/<loc>(.*?)<\/loc>/g)];
  assert.deepEqual(urls.map(match => match[1]), [base, base + 'play/']);
});

test('game metadata names the real entry point without preloading the game', async () => {
  const home = await site('index.html');
  const game = JSON.parse(home.match(/<script type="application\/ld\+json">([\s\S]+?)<\/script>/)[1]);
  assert.equal(game['@type'], 'VideoGame');
  assert.equal(game.softwareVersion, '{{VERSION}}');
  assert.equal(game.image, poster);
  assert.equal(game.url, base);
  assert.equal(game.potentialAction.target, base + 'play/');
  assert.match(home, /{{APK_SHA256}}/);
  assert.doesNotMatch(home, /<iframe|\.(wasm|pck)\b|(?:href|src)="(?:https?:)?\/\/[^"]+\.apk"/);
});
