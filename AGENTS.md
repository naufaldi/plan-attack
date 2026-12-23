# Plan Attack

Plan Attack is a portrait Android arcade game. [docs/prd.md](docs/prd.md) says what to build, [docs/trd.md](docs/trd.md) says how, and [docs/implementation-plan.md](docs/implementation-plan.md) sets the order. They win over any skill or general advice.

## Game runtime

The game is Godot 4.8 and GDScript only. It will live in `game/` and has no other dependency (T1 in the TRD).

Flutter is installed as a separate project tool. Never add Flutter or Dart to `game/`, and don't start a Flutter app unless Naufaldi asks for one and the specs cover it.

## Tools

Setup runs on Naufaldi's Windows desktop. Run these from the repository root:

```powershell
powershell -NoProfile -File tools\setup.ps1   # install once, about 2 GB to download
powershell -NoProfile -File tools\check.ps1   # prove the install works
```

Then always use the wrappers. A bare `flutter` or `dart` on this machine is a different, shared SDK.

| Instead of | Run |
| --- | --- |
| `godot` | `tools\godot.cmd` |
| `flutter` | `tools\flutter.cmd` |
| `dart` | `tools\dart.cmd` |

For example, the test command in the TRD becomes:

```powershell
tools\godot.cmd --headless --path game --script res://test/run_tests.gd
```

From Git Bash, write `tools/godot.cmd`.

- **Versions:** Godot 4.8 stable and Flutter 3.50.4, pinned by checksum in `tools/setup.ps1`. To change one, update its URL and checksum there and the version in `tools/check.ps1`, move the old folder out of `.tools`, then run setup and the check.
- **Location:** everything goes into `.tools` in the main checkout. Git ignores it, and every worktree shares it.
- **Isolation:** the wrappers keep settings, caches and temporary files in `.tools`, and hide the machine's own SDKs. Never install these tools globally, edit PATH or a shell profile, or touch another project's SDK.
- **Android is not set up.** The wrappers hide the Android SDK and Java, and no export templates are installed. Step 1 of the plan needs them. Google's SDK licenses are Naufaldi's to accept.

Run the check after changing `tools/` or `.agents/skills/`. It is not part of the game's tests.

## Skills

Skills live in `.agents/skills/` and apply to this repository only. Load the one that fits the task. [.agents/SKILLS.md](.agents/SKILLS.md) lists where each came from, what was reviewed and how to update them.

Where a Godot skill disagrees with the TRD, follow the TRD:

- Rules live in `Encounter`, which touches no nodes. Signals, groups, timers and tweens are for the screen and sound only.
- Hits are resolved inside `step`, not with physics bodies or `Area2D`.
- Tests live in `game/test/`, not `tests/`.

Skills say `godot`, `flutter`, `dart` and `python3`. Use the wrappers above, and `python` on Windows.
