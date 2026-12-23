# Plan Attack

Plan Attack is a portrait Android arcade game. [docs/prd.md](docs/prd.md) says what to build, [docs/trd.md](docs/trd.md) says how, and [docs/implementation-plan.md](docs/implementation-plan.md) sets the order. They win over any skill or general advice.

## Game runtime

The game is Godot 4.8 and GDScript only. It lives in `game/` and has no other dependency (T1 in the TRD).

Flutter is installed as a separate project tool. Never add Flutter or Dart to `game/`, and don't start a Flutter app unless Naufaldi asks for one and the specs cover it.

## Tools

Setup runs on Naufaldi's Windows desktop. Run these from the repository root:

```powershell
powershell -NoProfile -File tools\setup.ps1   # install once, about 3.5 GB to download
powershell -NoProfile -File tools\check.ps1   # prove the install works
```

Then always use the wrappers. A bare `flutter` or `dart` on this machine is a different, shared SDK.

| Instead of | Run |
| --- | --- |
| `godot` | `tools\godot.cmd` |
| `flutter` | `tools\flutter.cmd` |
| `dart` | `tools\dart.cmd` |
| `adb` | `tools\adb.cmd` |

In a new checkout, import the project once. Then run the TRD's test command:

```powershell
tools\godot.cmd --headless --path game --import
tools\godot.cmd --headless --path game --script res://test/run_tests.gd
```

From Git Bash, write `tools/godot.cmd`.

- **Versions:** Godot 4.8 stable with its Android templates, Flutter 3.50.4 and Java 17, pinned by checksum in `tools/setup.ps1`. To change one, update its URL and checksum there and the version in `tools/check.ps1`, move the old folder out of `.tools`, then run setup and the check.
- **Location:** everything goes into `.tools` in the main checkout. Git ignores it, and every worktree shares it.
- **Isolation:** the wrappers keep settings, caches and temporary files in `.tools`, and hide the machine's own SDKs. Never install these tools globally, edit PATH or a shell profile, or touch another project's SDK.
- **One exception, adb:** on Windows, adb always finds its key in the real user profile, `.android/adbkey`, and creates it if missing. No setting moves it. So `tools\adb.cmd` shows a phone the same identity as any other adb on this PC. Never delete, copy or print that key. The wrappers do give adb its own server port, so they don't stop the machine's own adb server.
- **Android SDK:** `tools\setup-android.ps1` installs the Google packages Godot needs. Only Naufaldi runs it, because it asks him to accept Google's license. Don't answer it for him or copy an SDK from elsewhere on the machine.
- **Android builds:** the APK is signed with a debug key that Godot creates in `.tools`. Never commit a key. Ask before installing on a phone.

```powershell
mkdir build -Force
tools\godot.cmd --headless --path game --export-debug Android ../build/break-orbit-debug.apk
tools\adb.cmd install -r build\break-orbit-debug.apk
```

Run the check after changing `tools/` or `.agents/skills/`. It is not part of the game's tests.

## Skills

Skills live in `.agents/skills/` and apply to this repository only. Load the one that fits the task. [.agents/SKILLS.md](.agents/SKILLS.md) lists where each came from, what was reviewed and how to update them.

Where a Godot skill disagrees with the TRD, follow the TRD:

- Rules live in `Encounter`, which touches no nodes. Signals, groups, timers and tweens are for the screen and sound only.
- Hits are resolved inside `step`, not with physics bodies or `Area2D`.
- Tests live in `game/test/`, not `tests/`.

Skills say `godot`, `flutter`, `dart` and `python3`. Use the wrappers above, and `python` on Windows.
