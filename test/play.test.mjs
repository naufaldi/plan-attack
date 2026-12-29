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
  class Element extends EventTarget {
    constructor(id) { super(); this.id = id; }
    style = {};
    contentWindow = {};
    getAttribute() { return '1024'; }
    setAttribute() {}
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
  const document = { getElementById: get };
  const location = { origin: 'https://game.test' };
  runInNewContext(script, {
    document, location, addEventListener: events.addEventListener.bind(events),
    setTimeout() {}, clearTimeout() {},
  });
  function tell(type, source = get('game').contentWindow, origin = location.origin, reason) {
    events.dispatchEvent(Object.assign(new Event('message'), { source, origin, data: { type, reason } }));
  }
  return { get, tell, loads: () => loads, document };
}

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
