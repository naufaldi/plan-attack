# Break Orbit before and after

This local comparison starts from the 0.5 Android and browser candidate in `4438280`. It keeps all six chapters, all challenges, both music tracks and the same controls. The 100% speed target means completing **at least twice as much work in the same time**. For a fixed task that means half the elapsed time. Cold Play takes 52.1% less time, equivalent to a 108.9% increase in startup speed. Simulation throughput increased by 206.5%. These results measure the wait to play and the cost of the game rules. The frame tests below measure rendering separately.

| Measure | Before | After | Change |
| --- | ---: | ---: | ---: |
| Slow 3G, open Play to a visible hangar | 265.744 s | 127.196 s | 2.09× faster |
| Slow 3G, repeat visit to Play | 4.525 s | 3.668 s | 18.9% less time |
| Slow 3G, home first contentful paint | 1.408 s | 0.684 s | 2.06× faster |
| Slow 3G, home largest contentful paint | 11.176 s | 2.236 s | 5.00× faster |
| First screen on home, first-party body bytes | 496,050 B | 86,334 B | 82.6% less |
| Home after scrolling through all six chapters | 496,050 B | 170,703 B | 65.6% less |
| Cold Play through engine download, first-party body bytes | 13,088,682 B | 6,208,675 B | 52.6% less |
| Uncompressed WebAssembly | 32,012,415 B | 11,856,662 B | 63.0% less |
| Uncompressed game pack | 3,322,244 B | 2,529,148 B | 23.9% less |
| Arm64 debug APK | 30,758,015 B | 30,109,031 B | 2.1% less |
| Six approaches, 39,600 simulation ticks | 3.861 s | 1.260 s | 3.07× throughput |
| Game GDScript outside tests | 13,623 lines | 12,317 lines | 1,306 fewer |
| Audited source including tests, site, tools and workflow | 26,991 lines | 26,405 lines | 586 fewer |

The APK uses a local test signature. It cannot update the published APK signed on the owner's machine. Its SHA-256 is `10baff963b7399f9b419f4527882985f0b81356e6c7902303454149d313b965c`. The browser and app use separate local saves. No production deployment or phone installation was part of this test.

## What changes during play

![Before and after at the same four Launch Rail ticks, showing the sentry, shot, recovering fighter and pickup](combat-comparison.png)

The sentry glow grows at the actual muzzle. The short taper behind a fired round shows its last movement, including a bend from gravity. Live shots draw over every trail. Wall gaps stay clear. The fighter fills from the engines up as the 60 immunity ticks run out. A loose cell opens its caps over the 30-tick collection delay. White caps and side grips signal that it can be collected. Carried cargo keeps the caps closed.

The comparison uses Rail Sweeper, Twin, Normal, Launch Rail, no drag, counting simulation ticks after launch. The crops above are 2× views of the 360 × 640 capture. The same moments were checked at 360 × 800 and in grayscale. All cues read existing gameplay state. Damage, eligibility, gun timing, drag speed, warning durations, scoring and progression keep their previous rules.

## What the tests measured

### Browser

Chromium 154 on Linux, 360 × 800 CSS pixels at device pixel ratio 2, Wrangler 4.171.0 on loopback. A proxy shared 400 kbit/s across the first-party responses and added 400 ms per request. A fresh port gave every cold navigation a new origin. This tests slow delivery with normal desktop CPU speed. It excludes HTTP headers and the independently cached jsDelivr SDK. Its six script responses accounted for another 28,420 encoded bytes in the resource entries on home, all served from cache. Real radio conditions, browser caches, CPU, CDN encoding and server latency vary.

- Play timings began at navigation and ended at the frame's `playing` message, sent after Godot started and two animation frames elapsed. The hangar was visually checked. Body totals include redirects and the first-party page, loader, artwork, engine and pack. Two late audio worklet requests add up to 3,356 bytes on a cold visit. The local server delivered gzip WebAssembly and Brotli game data on the new build.
- A repeat visit to the third origin reused the loader, WebAssembly and pack from cache in both versions. Three visits with a fresh query each took 4525, 4640, 4452 ms before and 3784, 3668, 3613 ms after. The initial requests fell from 75,656 B to 49,280 B, excluding late worklets.
- Home measurements use buffered Paint Timing and Largest Contentful Paint entries before any interaction. First-screen totals end before scrolling. Scroll totals include the offscreen artwork. Opening home requests no game or APK.
- Cold Play in ms went from 266853, 265744, 265185 to 127196, 127125, 127652. Home first contentful paint in ms went from 1648, 1408, 1408 to 684, 684, 732. Home largest contentful paint in ms went from 11488, 11176, 11156 to 2244, 2232, 2236. The table uses the median for each set. A prior round with the same engine and game pack, before regenerating the local APK, took 127513, 128079 and 127619 ms from Play to the hangar.
- A separate server interruption produced the recoverable error screen. Restoring service and pressing **Try again** opened the hangar. This interrupted transfer and retry are outside the cold samples.
- In a separate update check, Chromium opened the rebuilt site at a previously used origin in 4,016 ms. The server sent the pages and small assets again. No requests reached the server for the cached engine, loader or game pack. This reused 6.16 MB of data.
- Forcing WebGL context loss also exposed the recovery control and a retry reopened the hangar. The Android download with scripts disabled matched the exported APK byte for byte. In the throttled browser, drag, pause, canceling Exit, Resume, loss and Retry worked. Retry reset hull and gun rank.

### Simulation and frames

The same Godot 4.8 stable editor ran both snapshots on the same x86-64 AMD EPYC Linux VM. Each sample advances six Normal stages for 6,600 ticks each. A rank 3 Rail Sweeper uses a repeated horizontal drag and extra test hull so that damage cannot shorten a sample. The timed loop calls `Encounter.step` once per input. It excludes stage setup, drawing and input decisions. Both versions must match the six expected outcomes. Three alternating process pairs each discarded a warm-up and timed seven samples. The table uses the median of 21 samples per version. Median scene load through ready was 338 ms before and 221 ms after over three fresh processes.

The desktop check rendered the first 1,800 ticks of Launch Rail after a hangar, map and launch warm-up. It used the Compatibility renderer at 360 × 640, capped at 60 FPS with VSync off, dummy audio and four Mesa llvmpipe worker threads on a six-vCPU affinity mask. Each snapshot ran three times. Every flight ended on tick 1,800 with two hull points, rank 2 and next volley 151.

| Desktop measure | Before | After |
| --- | ---: | ---: |
| Median FPS, normal flight | 60.00 | 60.00 |
| Median of run p95 values for `Main.advance_tick` | 613 µs | 478 µs |
| Normal frames over 33 ms | 0 / 5,400 | 12 / 5,400 |
| Median FPS, 84-shot stress scene | 59.57 | 60.00 |
| Stress frames over 33 ms | 73 / 5,400 | 84 / 5,400 |

With cell collection enabled, 18 bounded Launch Rail pilots peaked at 42 simultaneous projectiles. The synthetic stress test submitted 60 friendly and 24 hostile rounds every tick and kept that load visible after collision resolution. Frame times varied significantly, with 83 of the 84 slow frames concentrated in one run. Both stress totals exceed 1%. The desktop test gives no evidence of doubled FPS or of meeting the T12 phone target.

Chromium used SwiftShader software WebGL with a 720 × 1488 game canvas. Three 12-second samples of `requestAnimationFrame` in the game frame, starting 3.3 seconds after Launch without steering, gave 18.6, 20.4, 16.7 callbacks/s before and 23.7, 20.5, 14.8 after. The medians were 18.6 and 20.5. This measures callback timing, including browser scheduling. Actual GPU frame presentation can differ. The virtual machine remained slow in this configuration.

A second pass compared 100,000 relative shot paths against the previous box intersection test, including stationary shots, corners and edge-aligned paths. All agreed. The full suite also exercises 108 ordinary rank 1 pilot combinations. A separate diagnostic replay runs 108 rank 3 combinations through as many as 10,200 ticks with extra hull. The per-flight hashes include every tick's ship position, hull, rank, phase, immunity, live entity counts and events. All 108 matched the baseline. This is regression evidence for those inputs. Other inputs and device performance still need testing.

### Source counts and assets

Counts use physical lines including comments and blank lines. The game count covers `game/**/*.gd` except `game/test/`. The wider count adds GDScript and Node tests, the site's and Worker's own HTML, CSS, JS, XML and text, project scripts and profiles under `tools/` and the site workflow. It excludes vendored SDK code, licenses, documentation, generated builds, engine metadata and binary assets. The reduction includes replacing runtime drawing recipes with 11 original sprite sheets and sharing the file handling for the two save formats. Campaign bests still merge across copies. For Arcade colors, the synchronous browser copy still takes priority over an older file. The [credits](../game/CREDITS.md) identify their source.

Godot imports the 50 WAV effects with lossy QOA. Decoding the originals and imports through `AudioStreamPlayback` found matching lengths and sample counts for every cue. Their audio payloads fell from 843,228 to 171,784 bytes. The source WAVs and two looping Vorbis tracks are unchanged. A phone speaker check remains open.

On the standard 360 × 640 Launch Rail view, the clear color replaces the full-screen background rectangle and the opaque sky hides a second full-screen star layer. Skipping those two draws avoids covering 460,800 pixel positions each frame. Trimmed truss and shot rectangles also avoid transparent padding. Comparing the same build with and without the drawing optimization showed identical pixels in 66 captures at 360 × 640 and 360 × 800 plus 48 more on tall, wide and high-density views. The extra captures include all six gun modes and sky transitions.

## Reproduce the measurements

Use two separate checkouts with the same Godot version. Import both projects first. The benchmark lives in the new checkout so it can also run against the older project. From the new checkout on Windows, set `$previous` to the baseline's `game` folder.

```powershell
$bench = (Resolve-Path game\test\benchmark.gd).Path
tools\godot.cmd --headless --path $previous --import
tools\godot.cmd --headless --path game --import
tools\godot.cmd --headless --path game --script res://test/run_tests.gd
tools\godot.cmd --headless --path $previous --script $bench
tools\godot.cmd --headless --path game --script $bench
tools\godot.cmd --headless --path $previous --script $bench -- --traces > before.txt
tools\godot.cmd --headless --path game --script $bench -- --traces > after.txt
Compare-Object (Get-Content before.txt) (Get-Content after.txt) -SyncWindow 0
```

Run the rendered test with a display. It expects exactly 1,800 flight ticks, two hull points, rank 2 and a next volley number of 151. Each run takes about 33 seconds at the 60 FPS cap.

```powershell
$draw = "--audio-driver", "Dummy", "--disable-vsync", "--max-fps", "60", "--rendering-method", "gl_compatibility", "--resolution", "360x640"
tools\godot.cmd --path $previous @draw --script $bench -- --frames
tools\godot.cmd --path game @draw --script $bench -- --frames
```

For the smaller web runtime, CI runs `bash tools/web-template.sh` on x86-64 Linux. The build needs Python 3.11–3.13 with pip, Java, curl, tar and a C++ build environment. It uses pinned Godot 4.8 source, Emscripten 6.0.12, SCons and the checked-in class profile. It writes four files to `build/web-runtime`. A clean rebuild reproduced the engine SHA-256 `57736e8eaa2303457e78785cbc347c3c2e1620dd0f4b6387c310e924139c84a5`. Changes to the game renew the pack hash independently of the engine. Keep the node IDs that Godot writes to both scenes. Without them the exporter generated new IDs on every build. With them three exports, including one from a clean application of the patch, produced the same game pack SHA-256 `59c17722fc1f2f3fefcd886f61dbddc45d92e1e21e75c6b702574ae1014cdae2`. If a new feature needs a disabled engine class or module, update the profile or build script and check it in the browser.

For a matching local site, put the runtime artifact in `build/web-runtime` in the Windows checkout before building. Without it, a stock local export still works but downloads the larger engine. Use each version's own site and packaging scripts. The following commands are for the new build. The local server and proxy each need a terminal.

```powershell
powershell -NoProfile -File tools\site.ps1 -WebRuntime build\web-runtime
node --test test/*.test.mjs
node tools/cloudflare.mjs
wrangler pages dev --cwd cloudflare --ip 127.0.0.1 --port 8788
node tools/check-live.mjs build/site http://127.0.0.1:8788/
node tools/slow-3g.mjs 8801 8788
```

Open `http://127.0.0.1:8801/play/` and run this in the outer page console during the download. The timestamp is relative to navigation. Use a fresh proxy port for each cold visit. The proxy logs milliseconds since it started, the path and the response body size.

```js
addEventListener('message', event => {
  if (event.origin === location.origin && event.source === document.querySelector('#game').contentWindow &&
      event.data?.type === 'playing') console.log('Hangar ready in ms', performance.now());
});
```

For home, visit `/` on another fresh port. Record the last buffered largest-contentful-paint entry and the first-contentful-paint entry before scrolling. Sum the body sizes once for the top of the page and again after scrolling to the end. To verify the preview, inspect the [1200 × 630 image](../site/break-orbit.png), the home and Play metadata, the two sitemap entries and the noindex engine frame.

## Search and link previews

Home and Play now have distinct titles, descriptions, canonicals, Open Graph and large X cards. Home supplies structured `VideoGame` metadata including a link to Play. Only the two public pages appear in the sitemap. The engine frame has `noindex`. The [share card](../site/break-orbit.png) uses original game art and does not download during a normal visit. The metadata points at `https://break-orbit.pages.dev/` for the next authorized deployment.

## Verification and limits

After applying the binary patch to a clean copy of `4438280`, the full game run passed 24,490 checks with zero failures or errors. All 13 Node tests passed. Local checks also cover the Android debug export, its v2 and v3 signatures, the Web release pack, the compiled runtime in Chromium, packed Pages responses, temporary saves and the rules suite. The desktop measurements do not certify Android frame rate or battery use. T12 needs three full flights, the double-shot stress scene and the 15-minute release test on a supported phone. The Android emulator, physical device play, audio judgment, Safari, the five-player test, independent review, owner art approval, hosted CI and live social crawlers are unverified. The Linux export logged the expected unavailable adb cleanup and the template’s existing `aapt2` themed-icon warning. The Windows machine setup check stopped at the missing Flutter installation in the Linux VM. No Flutter code is needed by the game.

The local workflow linter, actionlint 1.7.12, flagged the existing `queue: max` key in the deployment job. It found no other issues. [GitHub’s concurrency documentation](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idconcurrency) supports it with `cancel-in-progress` set to `false`. The production queue is unchanged.
