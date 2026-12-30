import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { runInNewContext } from 'node:vm';

const script = readFileSync(new URL('../site/play/frame.js', import.meta.url), 'utf8');

// Exercise the real startup sequence with synthetic canvas copies and a manual clock.
async function startup(samples, { hidden = false, focused = true, preserved = true, localStorage, onStart, listeners = {} } = {}) {
  const messages = [];
  const timers = [];
  let reads = 0;
  const canvas = {
    style: {},
    getContext: () => ({ getContextAttributes: () => ({ preserveDrawingBuffer: preserved }) }),
  };
  const context = {
    fillRect() {},
    drawImage(source, x, y, width, height) {
      assert.equal(source, canvas);
      this.end = width * height * 4;
    },
    getImageData(x, y, width, height) {
      const sample = samples[reads++];
      if (sample === 'denied') throw new Error('Readback blocked');
      const data = new Uint8ClampedArray(width * height * 4).fill(255);
      for (let i = 0; i < this.end; i += 4) data.set([0, 0, 0, 255], i);
      if (sample === 'color') data[this.end - 2] = 1;
      if (sample === 'transparent') data[3] = 0;
      if (sample === 'masked') {
        for (let i = this.end; i < data.length; i += 4) data.set([0, 0, 0, 255], i);
      }
      return { data };
    },
  };
  const window = {};
  runInNewContext(script, {
    window, localStorage, location: { origin: 'https://game.test' },
    innerWidth: 360, innerHeight: 640, devicePixelRatio: 1,
    parent: { postMessage: message => messages.push(message.reason ?? message.type) },
    document: {
      body: { dataset: { game: 'v1/index', pack: 'v1/index-012345abcdef.pck', wasm: '100', pck: '22' } },
      getElementById: () => canvas, addEventListener() {},
      hidden, hasFocus: () => focused,
      createElement: () => ({ getContext: () => samples[0] === 'unsupported' ? null : context }),
    },
    Engine: class {
      constructor(options) {
        assert.equal(options.mainPack, 'v1/index-012345abcdef.pck');
        assert.equal(options.fileSizes[options.mainPack], 22);
        assert.equal(options.fileSizes[options.executable + '.wasm'], 100);
      }
      static getMissingFeatures() { return []; }
      startGame() { onStart?.(window.BreakOrbitProgress, window.BreakOrbitArcade); }
    },
    addEventListener(type, callback) { listeners[type] = callback; }, requestAnimationFrame: callback => callback(),
    setTimeout: callback => timers.push(callback),
  });
  await Promise.resolve();
  assert.deepEqual(messages, ['hello', 'size', 'playing']);
  for (let i = 0; i < 3 && timers.length; i++) timers.shift()();
  assert.equal(timers.length, 0);
  Object.assign(listeners, { canvas, page: window.breakOrbitPage });
  return { reads, result: messages.at(-1) };
}

test('progress at engine startup survives a new frame and rejects invalid writes', async () => {
  const data = new Map();
  const localStorage = {
    getItem: key => data.get(key) ?? null,
    setItem: (key, value) => data.set(key, value),
  };
  let progress;
  const start = () => startup(['color'], { localStorage, onStart: api => { progress = api; } });
  await start();
  assert.equal(progress.read(), '');
  const limit = 'x'.repeat(4096);
  assert.equal(progress.write(limit), true);
  for (const invalid of [null, {}, 42, limit + 'x']) assert.equal(progress.write(invalid), false);
  await start();
  assert.equal(progress.read(), limit);
  data.set('break-orbit.progress', limit + 'x');
  assert.equal(progress.read(), '!');
  assert.equal(data.get('break-orbit.progress'), limit + 'x');
});

test('Arcade frames share only the bounded companion key and leave campaign v1 alone', async () => {
  const old = '{"version":1,"chapters_cleared":0,"records":[]}';
  const data = new Map([['break-orbit.progress', old]]);
  const localStorage = {
    getItem: key => data.get(key) ?? null,
    setItem: (key, value) => data.set(key, value),
  };
  const frames = [];
  const onStart = (progress, arcade) => {
    assert.equal(progress.read(), old);
    frames.push(arcade);
  };
  await startup(['color'], { localStorage, onStart });
  assert.equal(frames[0].read(), '');
  const limit = 'x'.repeat(4096);
  assert.equal(frames[0].write(limit), true);
  await startup(['color'], { localStorage, onStart });
  assert.equal(frames[1].read(), limit);
  for (const invalid of [null, {}, 42, '', limit + 'x', 'é', '\0']) {
    assert.equal(frames[1].write(invalid), false);
  }
  assert.equal(frames[0].read(), limit);
  assert.equal(frames[1].write('{"version":2}'), true);
  assert.equal(frames[0].read(), '{"version":2}');
  for (const invalid of ['', limit + 'x', 'é', '\0']) {
    data.set('break-orbit.arcade', invalid);
    assert.equal(frames[0].read(), '!');
    assert.equal(data.get('break-orbit.arcade'), invalid);
  }
  assert.equal(data.get('break-orbit.progress'), old);
});

test('blocked storage signals session-only play without interrupting startup', async () => {
  let progress;
  const blocked = () => { throw new Error('Storage denied'); };
  await startup(['color'], {
    localStorage: { getItem: blocked, setItem: blocked },
    onStart: (api, arcade) => {
      progress = api;
      assert.equal(arcade.read(), null);
      assert.equal(arcade.write('{}'), false);
    },
  });
  assert.equal(progress.read(), null);
  assert.equal(progress.write('{}'), false);
});

test('persistent opaque black reports graphics failure after three startup samples', async () => {
  assert.deepEqual(await startup(['black', 'black', 'black']), { reads: 3, result: 'graphics' });
});

test('a healthy or late first picture ends checks immediately', async () => {
  assert.deepEqual(await startup(['color']), { reads: 1, result: 'playing' });
  assert.deepEqual(await startup(['black', 'black', 'color']), { reads: 3, result: 'playing' });
});

test('inconclusive readback and inactive frames leave the game alone', async () => {
  for (const sample of ['transparent', 'denied', 'masked']) {
    assert.deepEqual(await startup([sample]), { reads: 1, result: 'playing' });
  }
  assert.deepEqual(await startup(['unsupported']), { reads: 0, result: 'playing' });
  for (const options of [{ hidden: true }, { focused: false }, { preserved: false }]) {
    assert.deepEqual(await startup([], options), { reads: 0, result: 'playing' });
  }
});

test('only game keys reach the focused canvas, including release after a modifier', async () => {
  const listeners = {};
  await startup(['color'], { listeners });
  const { canvas, page } = listeners;
  function reachesGame(key, extra = {}, type = 'keydown') {
    let forwarded = true;
    listeners[type]({ key, target: canvas, stopImmediatePropagation() { forwarded = false; }, ...extra });
    return forwarded;
  }
  for (const key of ['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'Enter', ' ', 'Escape', 'p', 'P']) {
    assert.equal(reachesGame(key), true);
    assert.equal(reachesGame(key, {}, 'keyup'), true);
    assert.equal(reachesGame(key, { target: {} }), false);
  }
  for (const key of ['Tab', 'F3', 'F5', 'Home', 'End', '+', 'a']) assert.equal(reachesGame(key), false);
  assert.equal(reachesGame('ArrowLeft', { altKey: true }), false);
  assert.equal(reachesGame('ArrowLeft', { altKey: true }, 'keyup'), true);
  assert.equal(reachesGame('p', { ctrlKey: true }), false);
  assert.equal(reachesGame('p', { metaKey: true }), false);
  assert.equal(reachesGame('Enter', { isComposing: true }), false);
  page.announce('Hangar. Choose button.');
  assert.equal(canvas.textContent, 'Hangar. Choose button.');
});
