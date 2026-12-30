// Apply the optional SDK skin once the first screen can already be used.
addEventListener('load', () => { document.getElementById('ui-sdk').media = 'all'; });

// Owns everything around the game: loading, failure and size messages, and the
// buttons. The engine itself runs in frame.html.
const $ = (id) => document.getElementById(id);
let frame = $('game');
const stage = $('stage');
const confirmation = $('confirmation');
const steering = $('how').textContent;
const SLOW_AFTER = 20000;
const NO_ANSWER_AFTER = 30000;
const STALLED_AFTER = 60000;

const FAILURES = {
  graphics: ['The game screen stayed black', 'Update your browser or try another one with WebGL 2.'],
  webgl: ['This browser cannot run the game', 'It needs WebGL 2. Update your browser, turn on hardware acceleration, or play on an Android phone.'],
  load: ['The game did not load', 'The connection may have dropped. Check it, then try again.'],
  stopped: ['The game stopped', 'The browser closed its graphics. Try again to start from the hangar.'],
};

let state = 'loading';
let tooSmall = false;
let answered = false; // The current frame has said hello.
let received = 0;
let slowTimer = 0;
let giveUpTimer = 0;
let shown = -1;
let started = 0;

function show() {
  $('loading').hidden = state !== 'loading' || tooSmall;
  $('failure').hidden = state !== 'failed' || tooSmall;
  $('small').hidden = !tooSmall;
  frame.style.visibility = state === 'playing' && !tooSmall ? 'visible' : 'hidden';
}

function fail(reason) {
  if (state === 'failed') return;
  clearTimeout(slowTimer);
  clearTimeout(giveUpTimer);
  state = 'failed';
  confirmation.close();
  // The failed frame is about to go away. It can no longer report a rotation.
  tooSmall = false;
  const [title, text] = typeof reason === 'string' && Object.hasOwn(FAILURES, reason)
    ? FAILURES[reason] : FAILURES.load;
  $('failure-title').textContent = title;
  $('failure-text').textContent = text;
  frame.hidden = true;
  frame.src = 'about:blank';
  show();
  $('retry').focus({ preventScroll: true });
}

function waitForMore() {
  clearTimeout(slowTimer);
  $('slow').textContent = '';
  slowTimer = setTimeout(() => {
    $('slow').textContent = 'Still waiting for the network. You can press Restart to try again.';
  }, SLOW_AFTER);
}

/** Offers Retry and the APK unless the load moves on. A download can hang without an error. */
function giveUpLater() {
  clearTimeout(giveUpTimer);
  giveUpTimer = setTimeout(() => {
    // A hidden tab reports no progress, so its silence proves nothing.
    if (!document.hidden) fail('load');
  }, answered ? STALLED_AFTER : NO_ANSWER_AFTER);
}

function start() {
  state = 'loading';
  answered = false;
  received = 0;
  tooSmall = false;
  started = Date.now();
  shown = -1;
  $('how').textContent = steering;
  progress(0, 100);
  $('loading-title').textContent = 'Fueling up';
  waitForMore();
  giveUpLater();
  // Reusing an iframe across navigations keeps its WindowProxy. Give each
  // attempt its own source so queued messages cannot affect a later load.
  const next = frame.cloneNode(false);
  next.hidden = false;
  next.src = `frame.html?run=${Date.now()}`;
  frame.replaceWith(next);
  frame = next;
  show();
}

function progress(loaded, total) {
  // Godot reports decoded bytes. Network transfer varies by encoding and cache.
  if (!(total > 0) || !(loaded >= 0)) return;
  const percent = Math.min(100, Math.floor(100 * loaded / total));
  if (percent <= shown) return;
  shown = percent;
  const bar = $('progress');
  // Attributes survive a late SDK upgrade without shadowing its setters.
  bar.setAttribute('value', percent);
  bar.setAttribute('aria-valuenow', percent);
  bar.style.setProperty('--ready', `${percent}%`);
  $('amount').textContent = `${percent}% ready`;
  // Give slower connections a short lesson without delaying the game.
  const elapsed = Date.now() - started;
  if (elapsed < 12000 || percent < 30) return;
  if (percent >= 95) {
    $('how').textContent = steering;
    return;
  }
  const tip = elapsed >= 24000 && percent >= 65
    ? 'Catch a hollow cell when its white caps open. Hits never lower your gun rank.'
    : 'A sentry locks its aim when it flashes. Slide sideways to dodge the shot.';
  if ($('how').textContent !== tip) $('how').textContent = tip;
}

addEventListener('message', (event) => {
  if (event.source !== frame.contentWindow || event.origin !== location.origin) return;
  const { type, loaded, total, reason } = event.data ?? {};
  // Messages from a frame that failed or was replaced can still arrive.
  if (state === 'failed' || (!answered && type !== 'hello')) return;
  switch (type) {
    case 'hello':
      if (answered) return;
      answered = true;
      giveUpLater();
      break;
    case 'progress':
      if (state !== 'loading') return;
      // Only new bytes count as progress. A repeated report does not.
      if (loaded > received) {
        waitForMore();
        giveUpLater();
      }
      received = loaded;
      progress(loaded, total);
      if (total > 0 && loaded >= total) $('loading-title').textContent = 'Opening the hangar';
      break;
    case 'playing':
      if (state !== 'loading') return;
      clearTimeout(slowTimer);
      clearTimeout(giveUpTimer);
      state = 'playing';
      show();
      frame.focus({ preventScroll: true });
      break;
    case 'size':
      tooSmall = event.data.tooSmall;
      show();
      break;
    case 'failed':
      fail(reason);
      break;
  }
});

addEventListener('visibilitychange', () => {
  if (!document.hidden && state === 'loading') giveUpLater();
});

function ask(opener) {
  if (confirmation.open) return;
  const exiting = opener === $('exit');
  $('question').textContent = exiting ? 'Exit the game?' : 'Restart the game?';
  $('confirm').hidden = exiting;
  $('leave').hidden = !exiting;
  // Some browsers don't focus a tapped button. Blur the canvas to pause
  // flight and give native dialog dismissal a safe place to return focus.
  opener.focus({ preventScroll: true });
  confirmation.showModal();
  $('cancel').focus({ preventScroll: true });
}

// A held key must not activate the next control when focus moves.
addEventListener('keydown', event => {
  if (event.repeat && (event.key === 'Enter' || event.key === ' ')) event.preventDefault();
});
$('restart').addEventListener('click', event => {
  if (event.detail > 1) return;
  if (state === 'playing') ask($('restart'));
  else start();
});
$('exit').addEventListener('click', event => {
  if (state !== 'playing' || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
  event.preventDefault();
  ask($('exit'));
});
$('leave').addEventListener('click', event => {
  if (!confirmation.open || $('leave').hidden || state !== 'playing') event.preventDefault();
});
$('cancel').addEventListener('click', event => {
  if (!confirmation.open) return;
  // A second tap in the same spot would otherwise hit the uncovered canvas.
  if (event.detail > 0) {
    stage.classList.add('dismissed');
    setTimeout(() => stage.classList.remove('dismissed'), 350);
  }
  confirmation.close();
});
$('confirm').addEventListener('click', () => {
  if (!confirmation.open || $('confirm').hidden || state !== 'playing') return;
  confirmation.close();
  start();
});
$('retry').addEventListener('click', () => {
  if (state === 'failed') start();
});

const fullscreen = $('fullscreen');
if (document.fullscreenEnabled) {
  fullscreen.hidden = false;
  fullscreen.addEventListener('click', async () => {
    try {
      await stage.requestFullscreen({ navigationUI: 'hide' });
      frame.focus({ preventScroll: true });
    } catch {
      fullscreen.hidden = true;
    }
  });
}

start();
