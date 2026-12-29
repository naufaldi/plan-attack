// Runs the exported game. Loads no outside script. Talks only to play.js.
const canvas = document.getElementById('canvas');
const { game, wasm, pck } = document.body.dataset;
const tell = (message) => parent.postMessage(message, location.origin);

const BASE = [360, 640]; // The game's base size (T2).
const MIN_HEIGHT = 480; // Below this the menus no longer fit a thumb.
const MAX_SCALE = 4;

// HUD reads pixelRatio to size touch areas (T28).
const page = { pixelRatio: 1 };
window.breakOrbitPage = page;

// ProgressStore validates the JSON. Keep missing, oversized and unavailable
// storage distinct so the game can warn without overwriting unknown data.
const progressKey = 'break-orbit.progress';
const maxProgressLength = 4096;
window.BreakOrbitProgress = {
  read() {
    try {
      const value = localStorage.getItem(progressKey);
      if (value === null) return '';
      return value.length > maxProgressLength ? '!' : value;
    } catch {
      return null;
    }
  },
  write(value) {
    if (typeof value !== 'string' || value.length > maxProgressLength) return false;
    try {
      localStorage.setItem(progressKey, value);
      return true;
    } catch {
      return false;
    }
  },
};

// ArcadeStore validates the schema and merges records before writing. Limit
// the bridge to one independent key and one byte per character.
const arcadeKey = 'break-orbit.arcade';
const arcadeText = value => typeof value === 'string' && value.length > 0
  && value.length <= 4096 && !/[^\x01-\x7f]/.test(value);
window.BreakOrbitArcade = {
  read() {
    try {
      const value = localStorage.getItem(arcadeKey);
      if (value === null) return '';
      return arcadeText(value) ? value : '!';
    } catch {
      return null;
    }
  },
  write(value) {
    if (!arcadeText(value)) return false;
    try {
      localStorage.setItem(arcadeKey, value);
      return true;
    } catch {
      return false;
    }
  },
};

let last = '';

/** Sizes the canvas so the engine's scale stays a whole number (T28). */
function fit() {
  const ratio = devicePixelRatio || 1;
  const wide = innerWidth * ratio;
  const tall = innerHeight * ratio;
  if (wide < 1 || tall < 1) return;
  const exact = Math.min(wide / BASE[0], tall / BASE[1]);
  const whole = Math.max(1, Math.floor(exact + 0.001));
  const scale = Math.min(MAX_SCALE, whole / exact >= (whole > 1 ? 0.85 : 0.97) ? whole : Math.ceil(exact - 0.001));
  // Text drawn at 1x looks soft when stretched, so only a near-exact fit stays there.
  // The shorter side must land on the scale exactly, or the engine adds a black margin.
  const grow = scale / exact;
  const size = [Math.ceil(wide * grow - 0.001), Math.ceil(tall * grow - 0.001)];
  page.pixelRatio = ratio * grow;
  canvas.style.imageRendering = Math.abs(grow - 1) < 0.01 ? 'pixelated' : 'auto';
  if (canvas.width !== size[0]) canvas.width = size[0];
  if (canvas.height !== size[1]) canvas.height = size[1];

  const tooSmall = innerHeight < MIN_HEIGHT;
  if (tooSmall) canvas.blur();
  const report = String(tooSmall);
  if (report !== last) tell({ type: 'size', tooSmall });
  last = report;
}

// The game uses no keys. Hidden from the engine, Tab and the browser's own
// shortcuts keep working.
for (const type of ['keydown', 'keyup']) addEventListener(type, (event) => event.stopImmediatePropagation(), true);

// The engine pauses when the canvas loses focus. Not every browser moves focus
// when the tab hides or the window loses it.
addEventListener('blur', () => canvas.blur());
document.addEventListener('visibilitychange', () => document.hidden && canvas.blur());
addEventListener('focus', () => canvas.focus({ preventScroll: true }));
addEventListener('pointerdown', () => canvas.focus({ preventScroll: true }), true);

// Replaces the engine's alert box.
addEventListener('webglcontextlost', (event) => {
  event.stopImmediatePropagation();
  event.preventDefault();
  tell({ type: 'failed', reason: 'stopped' });
}, true);

// Engine.init never rejects when its download fails or drops, so catch it here.
let loading = true;
addEventListener('unhandledrejection', () => loading && tell({ type: 'failed', reason: 'load' }));

// WebGL can keep issuing draws while the browser presents only black.
// The hangar always has color. Only trust a preserved, visible game surface.
function checkPicture(remaining) {
  try {
    if (document.hidden || !document.hasFocus() || innerHeight < MIN_HEIGHT || !innerWidth) return;
    if (!canvas.getContext('webgl2')?.getContextAttributes()?.preserveDrawingBuffer) return;
    const copy = document.createElement('canvas');
    copy.width = 8;
    copy.height = 9;
    const ctx = copy.getContext('2d', { willReadFrequently: true });
    if (!ctx) return;
    // A white control row rules out readbacks masked to solid black.
    ctx.fillStyle = '#fff';
    ctx.fillRect(0, 8, 8, 1);
    ctx.drawImage(canvas, 0, 0, 8, 8);
    const { data } = ctx.getImageData(0, 0, 8, 9);
    if (!data.subarray(8 * 8 * 4).every(value => value === 255)) return;
    for (let i = 0; i < 8 * 8 * 4; i += 4) {
      if (data[i] || data[i + 1] || data[i + 2] || data[i + 3] !== 255) return;
    }
  } catch {
    // Privacy settings can block canvas reads even when the game is visible.
    return;
  }
  if (remaining > 1) setTimeout(() => checkPicture(remaining - 1), 1000);
  else tell({ type: 'failed', reason: 'graphics' });
}

async function run() {
  tell({ type: 'hello' });
  if (typeof Engine === 'undefined') return tell({ type: 'failed', reason: 'load' });
  if (Engine.getMissingFeatures({ threads: false }).length) return tell({ type: 'failed', reason: 'webgl' });
  addEventListener('resize', fit);
  fit();
  const engine = new Engine({
    canvas,
    canvasResizePolicy: 0,
    executable: game,
    mainPack: `${game}.pck`,
    fileSizes: { [`${game}.wasm`]: Number(wasm), [`${game}.pck`]: Number(pck) },
    focusCanvas: true,
    args: [],
    gdextensionLibs: [],
    onExit: () => tell({ type: 'failed', reason: 'stopped' }),
  });
  try {
    await engine.startGame({ onProgress: (loaded, total) => tell({ type: 'progress', loaded, total }) });
    loading = false;
    // Two frames, so the hangar is on screen before the loading panel leaves.
    requestAnimationFrame(() => requestAnimationFrame(() => {
      tell({ type: 'playing' });
      setTimeout(() => checkPicture(3), 1000);
    }));
  } catch (error) {
    console.error(error);
    tell({ type: 'failed', reason: 'load' });
  }
}
run();
