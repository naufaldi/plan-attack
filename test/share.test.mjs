import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { runInNewContext } from 'node:vm';

const origin = 'https://break-orbit.pages.dev/';
const html = readFileSync(new URL('../site/index.html', import.meta.url), 'utf8');
const script = readFileSync(new URL('../site/site.js', import.meta.url), 'utf8');
const dayMs = 86400000;

// Keep the native share sheet, clipboard, and UTC clock inside the test.
function landing(navigator) {
  let now = dayMs - 1;
  const timers = new Map();
  class Element {
    hidden = true;
    textContent = '';
    listeners = {};
    addEventListener(name, fn) { this.listeners[name] = fn; }
    setAttribute(name, value) { this[name] = value; }
    click() { return this.listeners.click(); }
    focus() { document.activeElement?.listeners.blur?.(); document.activeElement = this; }
    select() { this.selected = true; }
    closest() { return { querySelector: () => this.box }; }
  }
  const elements = new Map([...html.matchAll(/\bid="([^"]+)"/g)].map(m => [m[1], new Element()]));
  const get = id => elements.get(id);
  const dailyButton = new Element();
  const status = new Element();
  const field = new Element();
  dailyButton.box = { querySelector: selector => selector === 'input' ? field : status };
  get('share').box = { querySelector: selector => get(selector === 'input' ? 'share-url' : 'share-status') };
  const labels = { time: {}, '.pad': {}, '.loadout': {}, '.pattern': {} };
  const rotation = Array.from({ length: 12 }, (_, slot) => ({
    index: slot % 3, fighter: 'Ship ' + slot, gun: 'Gun ' + slot, pattern: 'Pattern ' + slot,
  }));
  const flight = {
    dataset: { rotation: JSON.stringify(rotation) },
    querySelector: selector => labels[selector],
  };
  const classes = new Set();
  const document = Object.assign(new Element(), {
    hidden: false,
    body: { classList: { toggle(name) {
      if (classes.delete(name)) return false;
      classes.add(name);
      return true;
    } } },
    getElementById: get,
    querySelector(selector) {
      return {
        '.copy': new Element(), 'link[rel="canonical"]': { href: origin },
        '[data-rotation]': flight, '#daily [data-share]': dailyButton,
      }[selector];
    },
  });
  runInNewContext(script, {
    navigator, document, addEventListener() {},
    Date: class extends Date { static now() { return now; } },
    setTimeout(fn, ms) { timers.set(fn, ms); return fn; },
    clearTimeout(fn) { timers.delete(fn); },
    getSelection: () => ({ selectAllChildren: node => node.select() }),
  });
  return { get, document, classes, dailyButton, labels, timers, setNow: value => { now = value; } };
}

test('share sends the canonical invitation and cancelling leaves the clipboard alone', async () => {
  for (const cancel of [false, true]) {
    const shared = [];
    const copied = [];
    const { get } = landing({
      async share(data) {
        shared.push(data);
        if (cancel) throw new DOMException('Cancel', 'AbortError');
      },
      clipboard: { writeText: value => copied.push(value) },
    });
    await get('share').click();
    assert.equal(shared.length, 1);
    assert.equal(shared[0].url, origin);
    assert.equal(shared[0].title, 'Break Orbit');
    assert.equal(copied.length, 0);
    assert.equal(get('share-url').hidden, true);
    assert.equal(get('share-status').textContent, '');
  }
});

test('without usable native sharing, copy only the public link', async () => {
  for (const share of [undefined, async () => { throw new Error('Unavailable'); }]) {
    const copied = [];
    const { get } = landing({ share, clipboard: { writeText: value => copied.push(value) } });
    await get('share').click();
    assert.deepEqual(copied, [origin]);
    assert.match(get('share-status').textContent, /copied/);
    get('checksum').textContent = '0123456789';
    await get('copy').click();
    assert.deepEqual(copied, [origin, '0123456789']);
  }
});

test('clipboard denial selects text for manual copy and Escape returns to Share', async () => {
  const { get, document } = landing({ clipboard: { async writeText() { throw new Error('Denied'); } } });
  await get('share').click();
  const field = get('share-url');
  assert.equal(field.hidden, false);
  assert.equal(field.value, origin);
  assert.equal(document.activeElement, field);
  assert.equal(field.selected, true);
  field.listeners.keydown({ key: 'Escape' });
  assert.equal(document.activeElement, get('share'));
  assert.equal(field.hidden, true);
  await get('copy').click();
  assert.equal(get('checksum').selected, true);
});

test('the animation control describes its next action', () => {
  const { get, classes } = landing({});
  const motion = get('motion');
  assert.equal(motion.hidden, false);
  motion.click();
  assert.equal(classes.has('paused'), true);
  assert.equal(motion['aria-label'], 'Resume animation');
  motion.click();
  assert.equal(classes.has('paused'), false);
  assert.equal(motion['aria-label'], 'Pause animation');
});

test('the public Daily card updates at UTC midnight and when a suspended page returns', async () => {
  const shared = [];
  const { labels, document, dailyButton, timers, setNow } = landing({ share: data => shared.push(data) });
  assert.equal(labels.time.dateTime, '1970-01-01');
  assert.equal(labels['.loadout'].textContent, 'Ship 0 / Gun 0');
  assert.equal([...timers.values()][0], 1);
  for (let day = 1; day <= 12; day++) {
    setNow(day * dayMs);
    [...timers.keys()][0]();
    const slot = day % 12;
    assert.equal(labels['.loadout'].textContent, 'Ship ' + slot + ' / Gun ' + slot);
    assert.equal(labels['.pattern'].textContent, 'Pattern ' + slot);
    assert.equal(labels['.pad'].className, 'pad ' + ['latch', 'sweeper', 'viper'][slot % 3]);
    assert.deepEqual([...timers.values()], [dayMs]);
  }
  setNow(16 * dayMs);
  document.listeners.visibilitychange();
  assert.equal(labels.time.dateTime, '1970-01-17');
  await dailyButton.click();
  assert.equal(shared[0].url, origin + '#daily');
  assert.match(shared[0].text, /1970-01-17 UTC/);
  assert.deepEqual(Object.keys(shared[0]).sort(), ['text', 'title', 'url']);
});

test('the Daily clipboard fallback opens the rules without loading a game', async () => {
  const links = [];
  const { dailyButton } = landing({ clipboard: { writeText: value => links.push(value) } });
  await dailyButton.click();
  assert.deepEqual(links, [origin + '#daily']);
});
