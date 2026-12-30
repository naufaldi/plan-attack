// Apply the optional SDK skin once the first screen can already be used.
addEventListener('load', () => { document.getElementById('ui-sdk').media = 'all'; });

// Both ways to play and the chapter previews work without JavaScript.
const motion = document.getElementById('motion');
motion.hidden = false;
motion.addEventListener('click', () => {
  const paused = document.body.classList.toggle('paused');
  motion.title = paused ? 'Resume animation' : 'Pause animation';
  motion.setAttribute('aria-label', motion.title);
});

// The link never contains a query, saved record, or Playtest data.
const home = document.querySelector('link[rel="canonical"]').href;
function enableShare(button, suffix, message) {
  const box = button.closest('.utilities, .challenge').querySelector('.share-result');
  const status = box.querySelector('[role="status"]');
  const url = box.querySelector('input');
  url.value = home + suffix;
  let timeout;

  function dismiss() {
    clearTimeout(timeout);
    status.textContent = '';
    url.hidden = true;
  }

  button.hidden = false;
  button.addEventListener('click', async () => {
    dismiss();
    if (navigator.share) {
      try {
        await navigator.share({ title: 'Break Orbit', text: message(), url: url.value });
        return;
      } catch (error) {
        if (error.name === 'AbortError') return;
      }
    }
    try {
      await navigator.clipboard.writeText(url.value);
      status.textContent = suffix ? 'Daily link copied' : 'Beta link copied';
      timeout = setTimeout(dismiss, 3000);
    } catch {
      status.textContent = 'Copy this link to share the flight.';
      url.hidden = false;
      url.focus();
      url.select();
    }
  });
  url.addEventListener('keydown', event => {
    if (event.key === 'Escape') button.focus();
  });
  url.addEventListener('blur', dismiss);
}

enableShare(document.getElementById('share'), '', () => 'Can you get past Deadbolt? Play the free Break Orbit beta.');

const checksum = document.getElementById('checksum');
const copied = document.getElementById('copied');
document.querySelector('.copy').hidden = false;
document.getElementById('copy').addEventListener('click', async () => {
  try {
    await navigator.clipboard.writeText(checksum.textContent);
    copied.textContent = 'Checksum copied';
  } catch {
    getSelection().selectAllChildren(checksum);
    copied.textContent = 'Selected. Copy it from here.';
  }
});

// Godot supplies the full repeating sequence. A resumed tab may have missed midnight.
const flight = document.querySelector('[data-rotation]');
const rotation = JSON.parse(flight.dataset.rotation);
const dayMs = 86400000;
let rollover;
function showDaily() {
  const now = Date.now();
  const day = Math.floor(now / dayMs);
  const { index, fighter, gun, pattern } = rotation[day % rotation.length];
  const date = new Date(now).toISOString().slice(0, 10);
  const time = flight.querySelector('time');
  time.dateTime = date;
  time.textContent = date + ' UTC';
  flight.querySelector('.pad').className = 'pad ' + ['latch', 'sweeper', 'viper'][index];
  flight.querySelector('.loadout').textContent = fighter + ' / ' + gun;
  flight.querySelector('.pattern').textContent = pattern;
  flight.hidden = false;
  clearTimeout(rollover);
  rollover = setTimeout(showDaily, dayMs - now % dayMs);
  return date;
}

showDaily();
addEventListener('pageshow', showDaily);
document.addEventListener('visibilitychange', () => {
  if (!document.hidden) showDaily();
});
enableShare(document.querySelector('#daily [data-share]'), '#daily',
  () => 'Who can beat Deadbolt faster? Open Arcade in Break Orbit and choose Daily for ' + showDaily() + ' UTC.');
