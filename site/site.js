// Apply the optional SDK skin once the first screen can already be used.
addEventListener('load', () => { document.getElementById('ui-sdk').media = 'all'; });

// The page works without this file. It only adds the Copy button.
const box = document.querySelector('.copy');
const checksum = document.getElementById('checksum');
const status = document.getElementById('copied');

box.hidden = false;
document.getElementById('copy').addEventListener('click', async () => {
  try {
    await navigator.clipboard.writeText(checksum.textContent);
    status.textContent = 'Copied';
  } catch {
    getSelection().selectAllChildren(checksum);
    status.textContent = 'Selected. Copy it from here.';
  }
});
