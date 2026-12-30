import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { runInNewContext } from 'node:vm';

const script = readFileSync(new URL('../site/play/play.js', import.meta.url), 'utf8');

// Run the page's event handlers without downloading Godot. Count navigations
// even when two attempts set the same URL within one millisecond.
function page() {
  const events = new EventTarget();
  const elements = new Map();
  const get = id => elements.get(id);
  let loads = 0;
  let time = 0;
  class Element extends EventTarget {
    constructor(id) { super(); this.id = id; }
    style = { setProperty(key, value) { this[key] = value; } };
    contentWindow = {};
    attributes = new Map();
    getAttribute(key) { return this.attributes.get(key); }
    setAttribute(key, value) { this.attributes.set(key, String(value)); }
    set src(url) { if (url.startsWith('frame.html')) loads++; }
    cloneNode() { return new Element(this.id); }
    replaceWith(next) { elements.set(this.id, next); }
    click() { return this.dispatchEvent(new Event('click', { cancelable: true })); }
    focus() { document.activeElement = this; }
    showModal() { this.open = true; }
    close() { this.open = false; }
  }
  const html = readFileSync(new URL('../site/play/index.html', import.meta.url), 'utf8');
  for (const [, id] of html.matchAll(/\bid="([^"]+)"/g)) elements.set(id, new Element(id));
  get('how').textContent = html.match(/<p id="how">([^<]+)<\/p>/)[1];
  const document = { getElementById: get };
  const location = { origin: 'https://game.test' };
  runInNewContext(script, {
    document, location, addEventListener: events.addEventListener.bind(events),
    setTimeout() {}, clearTimeout() {}, Date: { now: () => time },
  });
  function tell(type, source = get('game').contentWindow, origin = location.origin, reason) {
    const data = typeof type === 'string' ? { type, reason } : type;
    events.dispatchEvent(Object.assign(new Event('message'), { source, origin, data }));
  }
  return { get, tell, loads: () => loads, document, advance(ms) { time += ms; } };
}

test('download reports measured progress without the SDK, teaches on slow loads and resets on retry', () => {
  const { get, tell, advance } = page();
  const report = loaded => tell({ type: 'progress', total: 1024, loaded });
  const bar = get('progress');
  const basic = get('how').textContent;
  tell('hello');
  report(511);
  assert.equal(get('how').textContent, basic);
  assert.equal(get('amount').textContent, '49% ready');
  assert.equal(bar.style['--ready'], '49%');
  assert.equal(bar.getAttribute('aria-valuenow'), '49');
  report(0);
  assert.equal(bar.getAttribute('value'), '49');
  advance(13000);
  report(512);
  assert.match(get('how').textContent, /sentry/);
  advance(30000);
  report(760);
  assert.match(get('how').textContent, /cell/);
  get('restart').click();
  assert.equal(get('how').textContent, basic);
  assert.equal(bar.style['--ready'], '0%');
  tell('hello');
  report(1024);
  assert.equal(bar.getAttribute('value'), '100');
  assert.equal(get('loading-title').textContent, 'Opening the hangar');
  tell('playing');
  assert.equal(get('loading').hidden, true);
});

test('Cancel keeps the live frame and confirmation replaces it once', () => {
  const { get, tell, loads, document } = page();
  tell('hello');
  tell('playing');
  const game = get('game');
  get('restart').click();
  assert.equal(get('question').textContent, 'Restart the game?');
  assert.equal(get('leave').hidden, true);
  assert.equal(get('confirm').hidden, false);
  assert.equal(loads(), 1);
  assert.equal(document.activeElement, get('cancel'));
  get('cancel').click();
  assert.equal(get('game'), game);
  assert.equal(loads(), 1);
  assert.equal(get('exit').click(), false);
  assert.equal(get('question').textContent, 'Exit the game?');
  assert.equal(get('confirm').hidden, true);
  assert.equal(get('leave').hidden, false);
  get('confirm').click();
  assert.equal(loads(), 1);
  get('cancel').click();
  get('restart').click();
  get('confirm').click();
  get('confirm').click();
  assert.equal(loads(), 2);
  assert.notEqual(get('game'), game);
});

test('only the active game can interrupt confirmation, then retry loads directly', () => {
  const { get, tell, loads, document } = page();
  const old = get('game').contentWindow;
  get('restart').click();
  assert.equal(loads(), 2);
  tell('hello');
  tell('playing');
  get('restart').click();
  tell('failed', old);
  tell('failed', undefined, 'https://other.test');
  assert.equal(get('confirmation').open, true);
  tell('failed', undefined, undefined, 'graphics');
  assert.equal(get('failure').hidden, false);
  assert.match(get('failure-title').textContent, /black/);
  assert.equal(get('confirmation').open, false);
  assert.equal(document.activeElement, get('retry'));
  get('confirm').click();
  assert.equal(loads(), 2);
  get('retry').click();
  assert.equal(loads(), 3);
});
