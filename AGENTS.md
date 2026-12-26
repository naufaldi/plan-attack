# Plan Attack

Plan Attack is a portrait Android arcade game. [docs/prd.md](docs/prd.md) says what to build, [docs/trd.md](docs/trd.md) says how, and [docs/implementation-plan.md](docs/implementation-plan.md) sets the order. They win over any skill or general advice.

## Game runtime

The game is Godot 4.8 and GDScript only. It lives in `game/` and has no other dependency (T1 in the TRD).

Flutter is installed as a separate project tool. Never add Flutter or Dart to `game/`, and don't start a Flutter app unless Naufaldi asks for one and the specs cover it.

## Tools

Setup runs on Naufaldi's Windows desktop. Run these from the repository root:

```powershell
powershell -NoProfile -File tools\setup.ps1           # install once, about 3.5 GB to download
powershell -NoProfile -File tools\setup-android.ps1   # use this PC's Android SDK to sign APKs
powershell -NoProfile -File tools\check.ps1           # prove the install works
```

Then always use the wrappers. A bare `flutter` or `dart` on this machine is a different, shared SDK.

| Instead of | Run |
| --- | --- |
| `godot` | `tools\godot.cmd` |
| `flutter` | `tools\flutter.cmd` |
| `dart` | `tools\dart.cmd` |

In a new checkout, import the project once. Then run the TRD's test command:

```powershell
tools\godot.cmd --headless --path game --import
tools\godot.cmd --headless --path game --script res://test/run_tests.gd
```

From Git Bash, write `tools/godot.cmd`.

- **Versions:** Godot 4.8 stable with its Android templates, Flutter 3.50.4 and Java 17, pinned by checksum in `tools/setup.ps1`. To change one, update its URL and checksum there and the version in `tools/check.ps1`, move the old folder out of `.tools`, then run setup and the check.
- **Location:** everything goes into `.tools` in the main checkout. Git ignores it, and every worktree shares it.
- **Isolation:** the wrappers keep settings, caches and temporary files in `.tools`, and hide the machine's own SDKs. Never install these tools globally, edit PATH or a shell profile, or touch another project's SDK.
- **Android SDK:** use the one already installed on this PC, in `%LOCALAPPDATA%\Android\Sdk`. Never add to it, update it or accept a Google license for Naufaldi. `tools\setup-android.ps1` only points Godot at its signing tool. Godot can't start adb, so an export ends with a harmless `adb.exe kill-server` error.
- **Android builds:** the APK is signed with a debug key that Godot creates in `.tools`. Never commit a key. The key on Naufaldi's PC also signs the published APK, and installed test builds can only update to that signature, so never delete or replace it.
- **Emulator:** `tools\emulator.ps1` runs the exported arm64 APK on the `FlutterPayment_API37_2` emulator. That emulator belongs to another project, so the script starts it read-only and discards everything on close. Don't start it another way, and send any extra adb command to `-s emulator-5580` only while the script's copy is running. Ask Naufaldi before installing on a real phone.

```powershell
mkdir build -Force
tools\godot.cmd --headless --path game --export-debug Android ../build/break-orbit-debug.apk
powershell -NoProfile -File tools\emulator.ps1         # start, install and open the game
powershell -NoProfile -File tools\emulator.ps1 -Stop
```

The website offers that APK and a browser build of the same game. One command exports both and writes the finished site to `build\site`:

```powershell
powershell -NoProfile -File tools\site.ps1            # add -SkipExport to reuse the last exports
python -m http.server 8080 --bind 127.0.0.1 --directory build\site
```

The local script never publishes. GitHub Actions handles publishing in `.github/workflows/site.yml`.

- **Pull requests to `main`** run the tests and build the site with a throwaway key. They get neither production credential and publish nothing.
- **Every push to `main`, including a merge,** runs the same tests, builds with the shared test key, publishes to https://break-orbit.netlify.app/ and checks the live files. A build that is no longer the newest commit on `main` is skipped.

Merging triggers a production deployment. Get Naufaldi's approval before merging. The live check runs after publication, so a failed check leaves the new site online. For recovery, restore the previous deploy in Netlify with Naufaldi's approval. To republish a known good build when requested, run `netlify deploy --prod --no-build --dir build/site --site break-orbit`, then `node .github/netlify/check-live.mjs build/site https://break-orbit.netlify.app/`.

The Netlify tool's version is locked in `.github/netlify`. To change it, edit `package.json` there and run `npm install --package-lock-only --ignore-scripts` in that folder.

**Cloudflare Pages** hosts a second copy at [break-orbit.pages.dev](https://break-orbit.pages.dev/). Merging to `main` updates Netlify only. Pages allows up to 25 MiB per file, so `tools/cloudflare.mjs` packs `build\site` into `build\cloudflare` before publishing (T30 in the TRD). Only the deploy command publishes. The following commands run from the repository root with Wrangler 4.171.0.

```powershell
powershell -NoProfile -File tools\site.ps1 -SkipExport -CertSha256 99f27a13ad3869ea7bd212e65d4d9d96e66c4a3a0760d0e2b00ba169061700cb
node tools/cloudflare.mjs
wrangler pages dev --cwd cloudflare --ip 127.0.0.1         # try it on this PC
wrangler pages deploy --cwd cloudflare --branch main       # publish, with Naufaldi's approval
node .github/netlify/check-live.mjs build/site https://break-orbit.pages.dev/
```

Leave out `-SkipExport` when `game/` has changed since the last export. The existing Direct Upload project is `break-orbit`. Its production branch is `main`. Confirm the target before publishing. To recover, roll back to the previous deployment in the Cloudflare dashboard with Naufaldi's approval. Never commit `.wrangler/`, which holds account details.

Run the check after changing `tools/` or `.agents/skills/`. It is not part of the game's tests.

## Skills

Skills live in `.agents/skills/` and apply to this repository only. Load the one that fits the task. [.agents/SKILLS.md](.agents/SKILLS.md) lists where each came from, what was reviewed and how to update them.

Where a Godot skill disagrees with the TRD, follow the TRD:

- Rules live in `Encounter`, which touches no nodes. Signals, groups, timers and tweens are for the screen and sound only.
- Hits are resolved inside `step`, not with physics bodies or `Area2D`.
- Tests live in `game/test/`, not `tests/`.

Skills say `godot`, `flutter`, `dart` and `python3`. Use the wrappers above, and `python` on Windows.
