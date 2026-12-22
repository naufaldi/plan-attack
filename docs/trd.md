# Break Orbit: technical requirements

How the first playable works. It implements the [product requirements](prd.md) in the order set by the [implementation plan](implementation-plan.md). Nothing here has been built or measured.

Both specs are [the agreement](prd.md#the-agreement). T1 to T14 are fixed, and so are values marked †. Values marked *tentative* are for playtests to tune. Changing anything fixed needs Naufaldi's agreement, plus a matching update to the spec and its issues.

## Stack

**T1.** Use this stack and no other dependency.

| Choice | Decision | Why |
| --- | --- | --- |
| Engine | Godot 4.8 stable, GDScript | [Current stable release](https://godotengine.org/download/archive/). Take 4.8.x patches, but no feature upgrade during the MVP |
| Location | `game/` in this repository | Keeps the project apart from `docs/` |
| Renderer | Compatibility, also set for mobile | Godot suggests it for [2D and the widest hardware range](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html). The mobile default is a different renderer |
| Add-ons | None | The game needs none. The GUT test add-on [lists no Godot 4.8 release](https://github.com/bitwes/Gut) |
| Android | arm64, Android 7.0 (API 24) or later, debug APK over USB | API 24 is [Godot 4.8's minimum](https://github.com/godotengine/godot/blob/4.8-stable/platform/android/java/app/config.gradle). Which old phones run it well is unknown |
| Network, storage, permissions | None | The MVP is offline and saves nothing |

## Screen

**T2.** Every phone gets the same arena.

- Base size 360×640, portrait. That is 2× on a 720-pixel-wide phone, 3× on 1080 and 4× on 1440.
- Stretch mode `canvas_items`, aspect `expand`, [scale mode `integer`](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html), default texture filter *Nearest*. Sprites keep even pixels while Latch can move in single screen pixels. Godot recommends `viewport` mode for pixel art, but that would move Latch in steps of two to four screen pixels.
- The 360×640 arena is centered in the visible area. Spawns, movement limits and removal use arena coordinates, so a tall phone shows more scenery and no extra warning.
- Integer scaling can leave a black margin on unusual widths. Step 1 checks this on the real phone.
- Place the HUD inside [`get_display_safe_area()`](https://docs.godotengine.org/en/stable/classes/class_displayserver.html), converted from screen pixels to viewport units.
- Phones narrower than 720 pixels, tablets and landscape are unsupported.

## Structure

**T3.** One object owns the rules. The screen only shows them.

| Part | Owns | Must not |
| --- | --- | --- |
| `Main` (`main.gd`) | Current screen, touch ownership, pause, creating and dropping an `Encounter` | Decide damage, drops or endings |
| `Encounter` (`RefCounted`) | All run state: clock, Latch, enemies, shots, cells, Deadbolt, outcome | Touch nodes, input events, sound or wall-clock time |
| `LaunchRail` (`Resource`) | Spawn list and tuning values | Hold run state |
| View, HUD, audio | Drawing and playing what the encounter reports | Feed anything back into the rules |

`Encounter` has a small surface:

- `step(drag: Vector2)` advances one tick.
- Read-only state for the view: positions, hull, rank, phase, warning progress, outcome.
- `events`, the list of things that happened this tick, such as `cell_collected` or `clamp_broken`. Sound and one-shot effects read it.

**T4.** Runs are repeatable. `Main` calls `step` from `_physics_process` at 60 ticks a second. All durations are whole ticks. There is no randomness: the same drags give the same run.

This split makes a clean retry simple. `Main` drops the old `Encounter` and creates a new one, so no timer, shot or touch can survive. It also lets tests play a full stage without a screen. Don't use `SceneTreeTimer`, tweens or animation callbacks for rules, because they would outlive that boundary.

Overlaps are circle and rectangle checks inside `step`, not `Area2D` signals. The rules need every hit from one tick resolved together. Shots move at most 10 units a tick, less than the smallest target, so they can't skip through one.

## States

**T5.** Only the states and transitions below exist.

### Screen, owned by `Main`

| State | Leaves when | Goes to |
| --- | --- | --- |
| `READY` | Tap | `LAUNCH` |
| `LAUNCH` | Drop animation ends (2.0 s, tentative) | `PLAYING`, clock at 0:00 |
| `PLAYING` | Outcome is won / lost | `VICTORY` / `LOST` |
| `VICTORY` | Convoy sequence ends (7 s, tentative) | `CLEAR` |
| `LOST` | Retry, enabled after 0.8 s (tentative) | `PLAYING` with a new encounter |
| `CLEAR` | Replay | `PLAYING` with a new encounter |

Pause is a flag allowed only in `LAUNCH`, `PLAYING` and `VICTORY`. While it is set, neither the encounter nor the launch and victory animations advance.

- [`NOTIFICATION_APPLICATION_PAUSED` and `NOTIFICATION_APPLICATION_FOCUS_OUT`](https://docs.godotengine.org/en/stable/classes/class_node.html) set pause. They can both arrive, so setting it twice is harmless. Returning to the app never clears it. Only the Resume button does.
- Turn off `quit_on_go_back`. Back pauses in a pausable state. If already paused, or on any other screen, it leaves the app.
- Retry and Replay act once. The state changes on the first tap, so a second tap finds nothing to do.

### Fight, owned by `Encounter`

**T6.** The fight moves forward through these phases and never back.

| Phase | Starts | Ends | Taking damage |
| --- | --- | --- | --- |
| `APPROACH` | 0:00 | 1:50 | Wave enemies |
| `CALM` | 1:50. Remove enemies, shots and cells, cancel attacks | 2:00 | Nothing |
| `CLAMPS` | 2:00 | Either clamp reaches zero | Both clamps |
| `TILT` | Clamp breaks. Cancel stripes, remove shots | 1.0 s | Nothing |
| `DRIVE` | Tilt ends | Drive reaches zero | Drive, only while open |

`DRIVE` repeats closed, warning, wall, open. The wall step ends when its last shot leaves the arena. Outcome is `RUNNING`, `WON` or `LOST`. Once it leaves `RUNNING`, `step` does nothing.

## One tick, in order

**T7.** Every tick resolves in this order.

1. Advance the clock, change phase if due and spawn what is due.
2. Move Latch by the drag, then clamp it to the flight area. Discard the excess so reversing responds at once.
3. Fire if due, using the current rank.
4. Move everything and advance attack timers.
5. Find all overlaps from these final positions.
6. Apply damage to targets, then at most one hull point to Latch if it isn't immune. Shots that hit are removed. During immunity they pass through.
7. Destroyed skiffs drop their cell. Destroyed batteries cancel their stripe.
8. Collected cells are removed and raise rank. The new pattern starts with the next shot.
9. Decide the outcome: a destroyed drive wins, otherwise zero hull loses.
10. Remove anything that has left the arena.

A battery destroyed on the tick its strike lands doesn't undo that hit. The strike is gone on the next tick.

## Input

**T8.** One finger steers, and nothing else moves Latch.

- `Main` remembers the index of the first finger down and ignores the rest. It adds up that finger's [`InputEventScreenDrag.relative`](https://docs.godotengine.org/en/stable/classes/class_inputeventscreendrag.html), which is already in viewport units, and passes the sum to the next `step`.
- Lift, pause and any new encounter forget the finger and the unused drag. If a second finger is still down, it doesn't take over. The player touches again.
- A touch that starts on Pause never steers. Check this by position, because the button consumes an emulated mouse event and not the touch itself.
- Drag gain is 1.0†, because R1 moves Latch by the distance dragged. Start with no smoothing (tentative) and add some only if a thumb on a real phone shows a problem.
- Turn on `agile_event_flushing` (Android). Leave physics interpolation off for Latch, since it delays movement. Use it for other objects only if a 120 Hz phone shows shaking.

## Starting values

**T9.** Tuning values live in the `LaunchRail` resource and match this section. Every number here is **tentative** unless marked †. Earlier research notes disagree on some of them. This section replaces those notes.

The order of the waves, what each one contains and the 1:50 and 2:00 marks are fixed. Exact entry times and positions are tentative.

Damage is in whole points: a forward shot does 2, a diagonal 1.

| Player | Value |
| --- | --- |
| Start position; flight area | (180, 520); x 28 to 332, y 220 to 570 |
| Hit radius; hull; immunity | 8 units; 3†; 60 ticks† |
| Fire interval; shot speed | 12 ticks; 600 units/s |
| Diagonal angle | 16° from straight up |
| Cell fall speed; collect radius | 150 units/s; 26 units |

| Target | Health | Rank 1 time to destroy, every shot landing |
| --- | --- | --- |
| Scout | 4 | 0.4 s |
| Skiff | 8 | 0.8 s |
| Sentry | 10 | 1.0 s |
| Battery | 16 | 1.6 s |
| Clamp, each | 160 | 16 s |
| Drive | 90 | 9 s of open time |

**Sentry.** Locks aim at the start of a 0.6 s flash, then fires one shot at 240 units/s.

**Lane stripe, shared by batteries and clamps.** Five 60-unit lanes are centered at x = 60, 120, 180, 240 and 300. A left strike uses lanes 1 to 3, a right strike 3 to 5. It takes the one nearest Latch when the warning starts, then stays there. The warning lasts 60 ticks†, the strike 15. Deadbolt then rests 120 ticks†. A lone battery starts on Latch's side and alternates.

**Drive.** Closed 0.4 s, warning 0.5 s, wall falling from y = 150 at 150 units/s (about 3.3 s), open 120 ticks†. The gap is 80 units wide. Its center follows a fixed loop: 180, 125, 235, 290, 180, 70. No move is over 110 units.

**Boss length on paper.** At rank 1, a clamp takes about 27 seconds if 60% of shots land. The drive breaks in the fifth opening, about 30 seconds in, if every shot in an opening lands. Rank 3 needs a third opening, at about 17 seconds, so it still sees the gap move twice. With two minutes of approach, a rank 1 clear comes to about three minutes.

### Spawn list

Times are when things enter. An enemy that isn't destroyed leaves at the time shown.

| Wave | Entries |
| --- | --- |
| W1 | 0:00 scouts x 120, 240 · 0:02.5 scouts x 80, 280 |
| W2 | 0:09 sentry x 230, flash 0:11.2, leaves 0:15.5 · 0:13.5 scout x 80 |
| W3 | 0:20 skiff crosses x 80 to 280 at y 210, 50 units/s · nothing else until 0:34 |
| W4 | 0:34 scouts x 105, 255 · 0:38 scouts x 95, 265 · 0:39 sentry x 180, flash 0:41.5, leaves 0:46.5 |
| W5 | 0:52 battery x 300, warnings 0:54, 0:57, 1:00, 1:03, leaves 1:04.5 · scouts 0:57 x 90, 1:01 x 250 |
| W6 | 1:05 batteries x 60 and 300, leave 1:19.5 · left warnings 1:06, 1:11, 1:16 · right 1:08.5, 1:13.5 · scouts 1:08 x 180, 1:12 x 160, 1:16 x 200 |
| W7 | 1:20 skiff x 300, y 120 to 470 at 85 units/s · 1:22 sentry x 120, flashes 1:23.5, 1:27.5, leaves 1:32 · scouts 1:26 x 70, 1:31 x 110 |
| W8 | 1:38 battery x 120, warnings 1:40, 1:43.5, 1:47, leaves 1:49.5 · 1:39.5 sentry x 260, flashes 1:41, 1:45, leaves 1:49 · scouts 1:40 x 70 to 290, 1:43 x 290 to 70, 1:46 x 230 to 140 |
| W9 | 1:50 clear the arena · 1:53 clamps close · 1:55 left and 1:57 right harmless preview stripes |

Total: 19 scouts, 4 sentries, 4 batteries, 2 skiffs. Sentries hover at y 150 and batteries sit at y 130. Scouts take about four seconds to cross.

## Art and depth

**T10.** Art never changes the rules.

- Draw at one art pixel per unit. Don't rotate or scale sprites at runtime. Draw the frames instead.
- Back to front: stars, distant structures, rail and parked transports, ship shadows, stripes, enemies, explosions, friendly shots, Latch, cells, enemy shots, HUD.
- Background layers scroll at 0.1, 0.4 and 1.0 of rail speed (tentative) and never affect the rules.
- Latch has five banking frames chosen from sideways speed, with separate lit-barrel art for each rank. The shadow is the same silhouette at a fixed offset.
- Approximate sizes in units: Latch 56, scout 28, sentry 36, battery 40, skiff 48, cell 24, enemy shot 10, clamp 64×80, drive 72×56 (tentative).
- Keep one shared palette of about 32 colors. Record every image, sound and font in `game/CREDITS.md` with its creator, source and license.

## Audio

**T11.** Sound follows the rules and never drives them.

- Short effects as WAV, music as Ogg Vorbis. Use separate Music and Effects buses, with the main output peaking below 0 dB.
- Effects start from `events`, never from animation. Limit repeated shot sounds to a few voices so warnings stay audible.
- Pause stops both buses. The boss track starts at 2:00, and a new encounter restarts the stage track.

## Performance

**T12.** The release build holds this target.

- Target 60 frames a second on the weakest supported phone, in a release build.
- Pass: over three full runs, fewer than 1% of frames take longer than 33 ms, with no visible stall when Deadbolt appears. After 15 minutes of play, the last run still passes.
- Check once with a stress scene holding twice the most shots seen in a real run.
- If it fails, profile first. Cut particles and background layers before anything else. Never cut warning time or change the rules.

## Edge cases

**T13.** Each case ends as listed.

| Case | Expected | Step |
| --- | --- | --- |
| Two hits on one tick, or within a second | One hull point lost | 2 |
| Drag far past an edge, then reverse | Latch moves back at once | 2 |
| Second finger lands or first lifts | No jump, no takeover | 2 |
| Pause during a warning, twice, or by call and lock together | One pause. Same ticks left on resume | 2, 4 |
| Skiff destroyed at the arena edge | Cell drops there and can still be reached | 3 |
| Cell collected and hull hit on one tick | Both apply | 3 |
| Cell or attack still active at 1:50 | Removed, no upgrade, no damage | 4 |
| Battery destroyed mid-warning | Its strike never lands | 4 |
| Both clamps reach zero on one tick | One phase change. The left counts as broken, the right stays shut until victory | 5 |
| Shooting the drive in phase 1 or while closed | No damage, no damage flash | 5 |
| Drive and last hull point on one tick | Win | 5, 6 |
| Retry or Replay tapped twice | One new run | 6 |
| Pause or Back during the victory sequence | Freezes, then finishes on Resume | 6 |
| App closed by Android | Opens at the briefing | 6 |

Accounts, permissions, network failure and hostile input don't apply. The game takes only touches and reads only files it ships with.

## Checks

**T14.** One command runs all tests and exits nonzero on failure:

```sh
godot --headless --path game --script res://test/run_tests.gd
```

- **Rule tests** drive `Encounter` through `step` and read its public state. Expected values are literals from the PRD or this page, not read from the tuning resource. A test about a tentative value passes its own small stage data, so tuning doesn't break it.
- **One flow test** loads the real `Main` scene and sends touch events and lifecycle notifications: launch, lose, retry, clear, replay.
- **Screens** are inspected in the running game at 360×640 and 360×800.
- **Phone checks** cover what tests can't: thumb feel, readability, sound, heat and frame rate.

The repository has no CI. The command above is the gate until one exists.
