# Break Orbit: technical requirements

How the first playable works. It implements the [product requirements](prd.md) in the order set by the [implementation plan](implementation-plan.md). The playable prototype covers steps 1 through 6. Release performance on phones remains unmeasured.

Both specs are [the agreement](prd.md#the-agreement). T1 to T24 are fixed, and so are values marked †. Values marked *tentative* are for playtests to tune. Changing anything fixed needs Naufaldi's agreement, plus a matching update to the spec and its issues.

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
- Stretch mode `canvas_items`, aspect `expand`, [scale mode `integer`](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html), default texture filter *Nearest*. Sprites keep even pixels while the fighter can move in single screen pixels. Godot recommends `viewport` mode for pixel art, but that would move the fighter in steps of two to four screen pixels.
- The 360×640 arena is centered in the visible area. Spawns, movement limits and removal use arena coordinates, so a tall phone shows more scenery and no extra warning.
- Integer scaling can leave a black margin on unusual widths. Step 1 checks this on the real phone.
- Draw HUD, button and map text with a smooth font at screen resolution, not on the pixel grid. Place it on whole screen pixels so its edges stay sharp.
- HUD text keeps R36's contrast over whatever scrolls behind it. Give it a solid dark plate or outline instead of relying on dark scenery. The HUD never covers Deadbolt's clamps or drive.
- Place the HUD inside [`get_display_safe_area()`](https://docs.godotengine.org/en/stable/classes/class_displayserver.html), converted from screen pixels to viewport units.
- Phones narrower than 720 pixels, tablets and landscape are unsupported.

## Structure

**T3.** One object owns the rules. The screen only shows them.

| Part | Owns | Must not |
| --- | --- | --- |
| `Main` (`main.gd`) | Current screen, chosen fighter, gun mode per fighter, reveal flag, Field Log overlay state, touch ownership, pause, creating and dropping an `Encounter` | Decide damage, drops or endings |
| `Encounter` (`RefCounted`) | All run state: clock, player ship, gun mode, enemies, shots, cells, Deadbolt, outcome | Touch nodes, input events, sound or wall-clock time |
| `LaunchRail` (`Resource`) | Spawn list, tuning values, sector boundaries and names | Hold run state |
| `Fighter` (`Resource`), one per craft | Forward shot offsets and damage at each rank and mode, mode names and forward cadence, its line of text, its art | Change hull, speed, hit area, diagonals or outcomes |
| View, HUD, audio | Drawing and playing what the encounter reports | Feed anything back into the rules |

`Encounter` is created with a `LaunchRail`, a `Fighter` and an optional gun mode (0 or 1, default 0), which can't change during a run. It has a small surface:

- `step(drag: Vector2)` advances one tick.
- Read-only state for the view: positions, hull, rank, gun mode, phase, sector index, warning progress, outcome.
- `events`, the list of things that happened this tick, such as `cell_collected`, `sector_entered`, `volley_fired` or `clamp_broken`. Sound and one-shot effects read it.

**T4.** Runs are repeatable. `Main` calls `step` from `_physics_process` at 60 ticks a second. All durations are whole ticks. There is no randomness: the same fighter and drags give the same run.

This split makes a clean retry simple. `Main` drops the old `Encounter` and creates a new one, so no timer, shot or touch can survive. It also lets tests play a full stage without a screen. Don't use `SceneTreeTimer`, tweens or animation callbacks for rules, because they would outlive that boundary.

**T17.** A fighter only supplies a firing pattern. `Encounter` never asks which craft it is, so damage, waves, boss, endings and the shared solid hull capsule have no per-fighter branches. The selected gun mode picks a row of the same `Fighter` data. It never changes hull, hit area, spawns, enemy health or attack timing. Its hit events say which shots of a volley landed. The view uses that for the sparks in R44, and debug builds count it.

Overlaps are circle, capsule and rectangle checks inside `step`, not `Area2D` signals. The rules need every hit from one tick resolved together. The fighter, enemy bodies and enemy shots are swept over relative motion from their previous positions, so a fast drag cannot skip a threat. Friendly shots move at most 10 units a tick, less than the smallest target, so they can't skip through one.

## States

**T5.** Only the states and transitions below exist.

### Screen, owned by `Main`

| State | Leaves when | Goes to |
| --- | --- | --- |
| `FIGHTER`, where the app opens | Choose / mode toggle | `MAP` / stays, switching that craft's gun mode |
| `MAP` | Launch / Back / Log / sector pin | `LAUNCH` / `FIGHTER` / opens Field Log overlay |
| `LAUNCH` | Drop animation ends (2.0 s, tentative) | `PLAYING`, clock at 0:00 |
| `PLAYING` | Outcome is won / lost | `VICTORY` / `LOST` |
| `VICTORY` | Convoy sequence ends (7 s, tentative) | `CLEAR` |
| `LOST` | Retry / Map, enabled after 0.8 s (tentative) | `PLAYING` with a new encounter / `MAP` |
| `CLEAR` | Replay / Map | `PLAYING` with a new encounter / `MAP` |

Pause is a flag allowed only in `LAUNCH`, `PLAYING` and `VICTORY`. While it is set, neither the encounter nor the launch and victory animations advance.

`MAP` also has a Field Log overlay state: `log_open`, `log_tab` (0 Route, 1 Craft, 2 Threats) and `log_sector` (0 to 3). It is not a `Screen`. While it is open, only log tab, close and sector actions act. Launch, Back and map touches behind the overlay do nothing. Close or Android Back shuts the overlay back to `MAP`. Entering `MAP`, `FIGHTER` or a new run clears the overlay.

- [`NOTIFICATION_APPLICATION_PAUSED` and `NOTIFICATION_APPLICATION_FOCUS_OUT`](https://docs.godotengine.org/en/stable/classes/class_node.html) set pause. They can both arrive, so setting it twice is harmless. Returning to the app never clears it. Only the Resume button does. On Android, Godot sends neither when the notification shade or a system dialog covers the game, so `Main` also reads the activity's window focus before each tick.
- Turn off `quit_on_go_back`. Back pauses in a pausable state. On `MAP` it returns to `FIGHTER`. On `LOST` and `CLEAR` it goes to `MAP`. If already paused, or on `FIGHTER`, it leaves the app.
- `Main` creates the encounter when Launch, Retry or Replay is tapped, using the chosen fighter and its selected gun mode. During `LAUNCH` it isn't stepped, so the clock stays at 0:00.
- Choose, Launch, Retry, Replay and Map act once. The state changes on the first tap, so a second tap finds nothing to do.
- On `MAP` with the Field Log open, Back closes the log instead of leaving the map. Log actions are ignored on every other screen.
- Debug-only flags and keys stay gated behind `OS.is_debug_build()`. The debug boss route starts in Clamp Head (sector 3) at 2:00 with the chosen mode.

**T15.** Three values outlive a run, and nothing else does.

- `Main` keeps the chosen fighter, starting with Latch, each fighter's selected gun mode, starting with 0, and `scrap_belt_revealed`, starting false. Choosing a fighter loads that craft's mode. The mode toggle changes only the selected craft's mode.
- All three live in memory and are never written to disk. If Android closes the app, they return to their starting values.
- A new `Encounter` receives only the fighter and its selected mode. The reveal flag changes what `CLEAR`, `MAP` and the Field Log draw, never the fight.
- The fighter screen draws both guns from the same `Fighter` data the fight uses, including the selected mode, so the preview can't disagree with the game. It plays no shot sounds. [T10](#art-and-depth) says how it looks.

### Fight, owned by `Encounter`

**T6.** The fight moves forward through these phases and never back.

| Phase | Starts | Ends | Taking damage |
| --- | --- | --- | --- |
| `APPROACH` | 0:00 | 1:50 | Wave enemies |
| `CALM` | 1:50. Remove enemies, shots and cells, cancel attacks | 2:00 | Nothing |
| `CLAMPS` | 2:00 | Either clamp reaches zero | Both clamps |
| `TILT` | Clamp breaks. Cancel lane beams, remove shots | 1.0 s | Nothing |
| `DRIVE` | Tilt ends | Drive reaches zero | Drive, only while open |

`DRIVE` repeats warning, wall, parting, open. The wall step ends when its last shot leaves the arena. During parting the plates start to move, but the drive still takes no damage. Outcome is `RUNNING`, `WON` or `LOST`. Once it leaves `RUNNING`, `step` does nothing.

## One tick, in order

**T7.** Every tick resolves in this order. Both fighters use a vertical capsule. Its two circles each have a radius of 15 units (`hit_radius`). The lower circle sits on the bright core and the upper one sits 14 units above it (`nose_offset`). One hull point is lost at most per tick.

1. Advance the clock, change phase if due and spawn what is due.
2. Record `prev_ship`, move the fighter by the drag, then clamp it to the flight area. Discard the excess so reversing responds at once. The swept path is `prev_ship` to the clamped `ship`.
3. Fire if due. Forward shots follow the selected mode's table and interval. Diagonal shots fire on the shared 12-tick cycle once rank is at least 2. If both are due, they form one volley and one event. Shots in a volley are separate and can hit different targets. A cell collected on this tick changes the next shot, not this one.
4. Record `prev_position` on existing enemy shots and enemies, then move everything and advance attack timers. Newly spawned enemies and newly fired sentry shots start with `prev_position = position` (never a sweep from the origin); wall shots start at `(x, 150)` and sweep from there. At flash end each sentry fires the directions locked in its flash. A twin-arc sentry fires both shots in one tick.
5. Find overlaps over the relative motion from `prev_position` to the final position against the fighter's solid hull capsule: hull segment from `ship` to `ship + (0, -nose_offset)` with radius `hit_radius`. This is a swept check, so a fast drag cannot tunnel through a shot, body, active beam or wall row; clamp the fighter before sweeping.
6. Apply damage to targets, then at most one hull point to the fighter if it isn't immune. Shots that hit are removed. During immunity overlapping shots pass (`passing = true`), bodies stay in contact and beams are ignored, each with a small local immune reaction; no hull is lost. Enemy body contact counts once per continuous ram until separation, including a contact that began under immunity; a fresh contact outside immunity hurts again. Contact with a destroyed enemy never hurts.
7. Destroyed skiffs drop their cell, moved inside x 28 to 332 if needed. Destroyed batteries cancel their lane beam, and destroyed sentries cancel any shots they haven't fired, including both twin-arc shots.
8. Collected cells are removed and raise rank. The new pattern starts with the next shot.
9. Decide the outcome: a destroyed drive wins even on a tick that spends the last hull point, otherwise zero hull loses. A terminal outcome blocks all later steps, so no phantom hit occurs.
10. Remove anything that has left the arena. On a loss, keep the colliding enemy that caused it visible for the hold.

A battery destroyed on the tick its strike lands doesn't undo that hit. The strike is gone on the next tick. Contact and immunity state reset on a fresh `Encounter`, so Retry and Replay carry no leftover.

## Input

**T8.** One finger steers, and nothing else moves the fighter.

- `Main` remembers the index of the first finger down and ignores the rest. It adds up that finger's [`InputEventScreenDrag.relative`](https://docs.godotengine.org/en/stable/classes/class_inputeventscreendrag.html), which is already in viewport units, and passes the sum to the next `step`.
- Lift, pause and any new encounter forget the finger and the unused drag. If a second finger is still down, it doesn't take over. The player touches again.
- A thumb that lands during the launch drop steers from 0:00 without lifting, because its encounter already exists. Drag made before 0:00 is discarded. The touch that pressed Launch, Retry or Replay never steers.
- A touch that starts on Pause never steers. Check this by position, because the button consumes an emulated mouse event and not the touch itself.
- Drag gain is 1.0†, because R1 moves the fighter by the distance dragged. Start with no smoothing (tentative) and add some only if a thumb on a real phone shows a problem.
- Turn on `agile_event_flushing` (Android). Leave physics interpolation off for the fighter, since it delays movement. Use it for other objects only if a 120 Hz phone shows shaking.

## Starting values

**T9.** Tuning values live in the `LaunchRail` resource and match this section. Every number here is **tentative** unless marked †. Earlier research notes disagree on some of them. This section replaces those notes.

The order of the waves, the enemy roles in each, the number of sentries, batteries and skiffs, the subtype variants, and the 1:50 and 2:00 marks are fixed. Scout counts, subtype placement, entry times, attack times and positions are tentative, within [T16](#enemy-behavior).

| Player | Value |
| --- | --- |
| Start position; flight area | (180, 520); x 28 to 332, y 220 to 570 |
| Hit radius; nose offset; hull; immunity | 15 units solid hull; 14 units nose extension above the core; 3†; 60 ticks† |
| Forward fire interval | 12 ticks for Spear and Twin, 18 for Slug, 6 for Rapid |
| Diagonal side cycle, shot speed | 12 ticks, 600 units/s |
| Diagonals, all modes, rank 2+ | 16° from straight up, starting 20 units left and right of center, 1 damage each |
| Cell fall speed; collect radius | 150 units/s; 26 units, starting 0.5 s after the drop |
| Where shots start | At the fighter's center height, y 0 |

| Forward shots | Ranks 1 and 2 | Rank 3 | Spark groups |
| --- | --- | --- | --- |
| Latch, Spear | One at x 0, 2 damage | Two at x −4 and +4, 2 damage each | 0, then 0 and 1 |
| Latch, Slug | One at x 0, 3 damage | Two at x −5 and +5, 3 damage each | 0, then 0 and 1 |
| Rail Sweeper, Twin | Two at x −12 and +12, 1 damage each | Four at x −15, −9, +9 and +15, 1 damage each | 0 left bank, 1 right bank |
| Rail Sweeper, Rapid | One at x −10 or +10, alternating each volley, 1 damage | Two on one side, alternating each volley: x −14 and −8, then +8 and +14, 1 damage each | 0 left bank, 1 right bank |

Forward damage per volley is 2 at ranks 1 and 2 and 4 at rank 3 for Spear and Twin. It is 3 then 6 for Slug, and 1 then 2 for Rapid. Every mode lands 10 damage a second at ranks 1 and 2 and 20 at rank 3. Spear and Twin keep the original tables. Rapid alternates side each forward volley. Its first volley uses the left side, and parity resets on every new encounter. x is measured from the fighter's center. The offsets are tentative.

| Target | Hit box | Health | Spear | Slug | Twin, both | Twin, one | Rapid, both sides |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Scout | 28×28 | 3 | Within 14, 0.4 s | Within 14, 0.2 s | Within 2, 0.4 s | Within 26, 0.6 s | Within 4, 0.4 s |
| Skiff | 48×48 | 8 | Within 24, 0.8 s | Within 24, 0.8 s | Within 12, 0.8 s | Within 36, 1.6 s | Within 14, 0.9 s |
| Sentry | 36×36 | 10 | Within 18, 1.0 s | Within 18, 1.1 s | Within 6, 1.0 s | Within 30, 2.0 s | Within 8, 1.1 s |
| Battery | 40×40 | 16 | Within 20, 1.6 s | Within 20, 1.7 s | Within 8, 1.6 s | Within 32, 3.2 s | Within 10, 1.7 s |
| Clamp, each | 64×80 | 160 | Within 32, 16 s | Within 32, 16.1 s | Within 20, 16 s | Within 44, 32 s | Within 22, 16.1 s |
| Drive, open time | 72×56 | 90 | Within 36, 9 s | Within 36, 8.9 s | Within 24, 9 s | Within 48, 18 s | Within 26, 9.1 s |

Every target's hit box is a full rectangle, listed as width × height, and a friendly shot counts as a point at its center. Don't shrink a box to flatter the art. The table gives the straight-ahead hit window at rank 1. The Slug launch correction in T22 can land shots from farther off center on the approach. "Within" is how far the fighter's center can be from the target's. Rapid only keeps both sides on target inside its narrow "within" window. Outside it, one side hits at half the forward rate, like Twin with one barrel. Rank 3 doubles forward damage in every mode. A scout much narrower than 28 would slip between the Twin barrels. That gives each gun its own aiming window.

Scout health is 3, not 4, on purpose. Spear needs two volleys and Twin's single barrel needs three hits instead of four. Slug breaks a scout in one hit. At 4 health Twin would match or trail every other mode against a scout.

**Sentry.** Locks aim at the start of a 0.6 s flash, then fires one shot at 240 units/s. The shot has a 5-unit radius against the fighter's solid hull capsule, so its center must be strictly under 20 units from the capsule to hit; 20 or more is a safe cosmetic graze. A twin-arc sentry locks its base angle within 70° of straight down, then stores two directions 14° either side of that base. One gun lights on a standard sentry and two on a twin during the 0.6 s flash. Show no projected trajectory. Both twin shots leave at the end with the same speed and radius. Both locked directions always have a downward component.

**Enemy bodies.** Every living enemy body is solid. Its rectangle (`size`, centered on `position`) swept against the fighter's capsule over relative motion costs one hull point on contact, once per continuous ram until separation. Ramming never damages the enemy. A body destroyed by friendly fire on that tick cannot hurt the fighter that tick. A contact that begins while immune is marked as already used and does not hurt later in the same contact.

**Lane beam, shared by batteries and clamps.** [T19](#lane-warnings) says how it is drawn. Five 60-unit lanes are centered at x = 60, 120, 180, 240 and 300. A left strike uses lanes 1 to 3, a right strike 3 to 5. It takes the one nearest the fighter when the warning starts, then stays there. The warning is a one-second local charge on the emitter only, with no projected lane. The strike lasts 15 ticks as a solid high-contrast beam from the emitter top to the arena bottom. It hits when the fighter's solid hull overlaps the beam: horizontal distance from the lane center is strictly under `lane_width / 2 + hit_radius` (45 units). Deadbolt then rests 120 ticks†. A lone battery starts on the fighter's side and alternates.

**Deadbolt's parts.** Clamps are centered at (90, 100) and (270, 100), the drive at (180, 110). With the solid hull, a left clamp escape keeps all forward barrels on the 64-wide clamp at x <= 75 or x >= 105 inside [58, 122]: escape x 74..75 or 105..106, which keeps Rail Sweeper's ±15 barrels inside the clamp. The right clamp mirrors it at x <= 255 or x >= 285 inside [238, 302].

**Diagonals against the boss.** From the starting height, y 520, the diagonals pass well outside the part being shot. At the top edge, y 220, they pass 43 units or more to each side of center. A centered pilot still misses with both, and both can never hit the same part. A pilot at the top who drifts 8 units off the drive's center, or 11 off a clamp's, lands one, for 1 extra damage a volley. At rank 3 that is enough to break the drive in two openings instead of three. The effect fades out by about y 320. Accept it as a reward for flying close, where a pellet can touch the nose about 0.73 s after the drive lights up.

**Drive.** Warning 0.5 s with a local charge glow on the drive housing only, then a wall spawns at y = 150 and falls at 150 units/s (about 3.3 s), parting 0.4 s, open 120 ticks†. One cycle is 6.2 s. The wall keeps an 80-unit gap with exclusion `drive_gap_width / 2 + hit_radius + enemy_shot_radius` = 60 from the gap center, leaving red pellets on both sides for every gap center and a clear navigable opening of at least 80 units. The gap is never marked; read it from the falling red pellets. The gap center follows a fixed loop 180, 125, 235, 290, 180, 70, frozen during one wall. The farthest gap center is 110 units from the drive. At y 520 a centered pellet reaches the nose about 2.23 s after the row first appears. At y 220 that margin falls to about 0.23 s. A close pilot can use the half-second charge to drop back before reading the opening.

**Boss length on paper.** All four modes land the same forward damage a second. At rank 1, a clamp takes about 27 seconds if 60% of rounds land, in any mode. The drive breaks in the fifth opening, about 30 seconds in, if every shot in an opening lands. That needs the pilot to line up early. Shots take 0.64 s to reach the drive from y 520 and 0.14 s from y 220. The gun never stops, so a shot fired before the drive opens counts if it arrives after. At y 520 the wall passes 0.5 s before the pilot has to be lined up. That is what the parting step is for. Slug and Rapid fire at different intervals, so they land a different count of volleys for the same damage.

| Rank 1 drive phase | Damage landing per opening | Openings | Time |
| --- | --- | --- | --- |
| Lined up early, any mode | 20 | 5 | 30 s |
| Lines up only once it opens, y 520 | 12 to 14 | 7 to 8 | 43 to 49 s |
| One side only, lined up early | 10 | 9 | 56 s |
| One side only, lines up late, y 520 | 6 to 7 | 13 to 15 | 80 to 93 s |

Rank 3 needs a third opening, at about 17 seconds, in every mode, so it still sees the gap move twice.

"One side only" means one Sweeper barrel or one Rapid side landing all fight. Such a pilot takes twice as long on the clamp, about 53 seconds, and at least nine openings. They can still win, because the boss has no time limit. [Step 7](implementation-plan.md#7-decide-whether-it-is-fun) checks how close real players come to that.

With two minutes of approach, a rank 1 clear comes to about three minutes.

### Spawn list

Times are when things enter. An enemy that isn't destroyed leaves at the time shown. A scout **drops** straight down at the x given, or **crosses** between x 20 and x 340 at 80 units/s while it descends. Either takes 4 seconds from top to bottom. A weave scout enters at x and moves side to side 40 units either side of it, one full swing every 90 ticks, while dropping at 160 units/s. A bulwark drops at 60 units/s. Variant rules are in [T21](#enemy-subtypes).

| Wave | Entries |
| --- | --- |
| W1 | 0:00 two scouts cross, one from each side · 0:02.5 sentry x 230, flash 0:05, leaves 0:08.5 · 0:03.5 scout crosses from the right · 0:05 scout crosses from the left |
| W2 | 0:09.5 sentry x 130, flash 0:12, leaves 0:15.5 · scouts drop 0:12.5 x 80, 0:13.3 x 110, 0:14.1 x 80 |
| W3 | 0:20 skiff crosses from the left edge to the right at y 160, 40 units/s, gone by 0:30.2 · nothing else until 0:30 |
| W4 | 0:30 and 0:33 scout pairs drop at x 95 and 265 · 0:38 twin-arc sentry x 180, flash 0:40.5, leaves 0:46 · 0:41.5 and 0:45.5 weave scout pairs drop at x 95 and 265 |
| W5 | 0:52 battery x 300, warnings 0:54, 0:57, 1:00, 1:03, leaves 1:04.5 · 0:55.5 bulwark drops x 110 · 0:57 scout crosses from the right · 0:59.5 scout drops x 120 · 1:01 weave scout drops x 95 |
| W6 | 1:05 batteries x 60 and 300, leave 1:19.5 · left warnings 1:06, 1:11, 1:16 · right carriage warnings 1:08.5 and 1:13.5 at x 240 then x 300 · scouts 1:06.5 drop x 180, 1:08.5 cross from the left, 1:12 cross from the right, 1:16 cross from the left · weave scouts 1:10.5 drop x 160 and 1:14 drop x 200 |
| W7 | 1:20 twin-arc sentry x 120, flashes 1:22.5, 1:26.5, leaves 1:30.5 · 1:21 escort skiff enters at the top, x 300, straight down at 85 units/s, pauses 60 ticks at y 221.1 then continues, gone 1:30.1 · 1:26 bulwark drops x 90 · 1:29 scout crosses from the right · 1:31 weave scout drops x 110 · 1:33 scout crosses from the left |
| W8 | 1:38 carriage battery x 120, warnings 1:40, 1:43.5, 1:47 at x 120, 180, 120, leaves 1:49.5 · 1:39 twin-arc sentry x 260, flashes 1:41.5, 1:45.25, leaves 1:49 · 1:39.5 and 1:44 scouts cross from the left · 1:41 scout crosses from the right · 1:42.5 bulwark drops x 180 · 1:45 weave scout drops x 265 · 1:46 weave scout drops x 200 |
| W9 | 1:50 clear the arena · 1:53 clamps close · 1:55 left and 1:57 right harmless local clamp previews |

Total: 46 enemies. That is 35 scout-role, 5 sentry-role, 4 battery-role and 2 skiff-role. By subtype: 22 scouts, 10 weave scouts, 3 bulwarks, 2 sentries, 3 twin-arc sentries, 2 batteries, 2 carriage batteries, 1 skiff and 1 escort skiff. Sentries hover at y 150 and batteries sit at y 130.

**Two timings carry the opening.** Recheck both on paper before changing them.

- **W2 shows how the guns differ.** Its scouts fall 30 units apart. A Rail Sweeper anywhere from x 84 to 106 hits all three without moving, and unless it sits within a unit or so of the middle it can sidestep the sentry's shot without leaving that range. Latch has to swing, because no single position reaches both columns. Bring the columns within 28 units and Latch can park too. Spread them past 52 and the Sweeper can't.
- **W4's first pair shows the upgrade.** A pilot who starts firing at the skiff at about 0:21 to 0:22 from y 520 catches the cell at about 0:25. These scouts arrive five seconds later. Much later than that and the player has a new gun with nothing to shoot. From the starting position, the side shots reach both scouts at about 0:32 in either fighter.

## Enemy behavior

**T16.** Every wave stays inside these limits, whatever playtests change.

- At most six enemies on screen, two of them armed.
- One warning at a time. The next starts at least 0.25 s after the last warning, or the strike that follows it, has ended.
- A sentry flashes no sooner than 2.5 s after it enters. A battery settles in 1.0 s and doesn't warn before that.
- An enemy enters from an edge and can be hit once its center is inside the arena.
- Scouts, skiffs and their variants never attack. A twin-arc flash counts as one warning.
- Neither rank, fighter nor gun mode changes a spawn, a health value or an attack.

This budget is worked out from the spawn list and health table. Update it when they change.

| Wave | Length | Scouts, sentries, batteries, skiffs | Total health | Share of rank 1 fire needed | Most on screen | Warned attacks |
| --- | --- | --- | --- | --- | --- | --- |
| W1 | 9 s | 4, 1, 0, 0 | 22 | 24% | 4 | 1 shot |
| W2 | 11 s | 3, 1, 0, 0 | 19 | 17% | 4 | 1 shot |
| W3 | 10 s | 0, 0, 0, 1 | 8 | 8% | 1 | None |
| W4 | 22 s | 8, 1, 0, 0 | 34 | 15% | 4 | 1 V-shot |
| W5 | 13 s | 4, 0, 1, 0 | 31 | 24% | 4 | 4 lane beams |
| W6 | 15 s | 6, 0, 2, 0 | 50 | 33% | 5 | 5 lane beams |
| W7 | 18 s | 4, 1, 0, 1 | 33 | 18% | 4 | 2 V-shots |
| W8 | 12 s | 6, 1, 1, 0 | 47 | 39% | 6 | 3 lane beams, 2 V-shots |
| W1 to W8 | 110 s | 35, 5, 4, 2 | 244 | 22% | 6 | 12 lane beams, 7 sentry flashes |

"Share of rank 1 fire needed" is the wave's health divided by 10 damage a second over its length. If 60% of shots land, W8 takes 65% of the time available. The last two columns assume nothing is destroyed. An untouched W3 skiff is still leaving for the first 0.2 seconds of W4, and W4 is counted without it. Pressure peaks in W6 and W8, with rests in W3 and W9. W7 reaches four on screen because the sentry, paused skiff, bulwark and scout overlap briefly.

## Art and depth

**T10.** Art never changes the rules.

- Every sprite is original pixel art, drawn by hand in 2D. The game contains no 3D scene, model, camera or live light. Don't trace, import or generate art from another game or a reference video. Rendering sprites from an offline 3D model would need Naufaldi's agreement first.
- Draw at one art pixel per unit. Don't rotate, flip or scale sprites at runtime. Draw the frames instead.
- Back to front: stars, distant structures, rail and parked transports, ship shadows, active beams, enemies, explosions, friendly shots, the fighter, cells, enemy shots, HUD.
- Background layers scroll at 0.1, 0.4 and 1.0 of rail speed (tentative) and never affect the rules.
- Each fighter has five banking frames chosen from sideways speed, with separate lit-barrel art for each rank. Its shadow is the same silhouette at a fixed offset.
- Tell the fighters apart by outline, not color. Latch is short with a forked nose. The Sweeper is blunt with two barrels set apart. Both share the same bright center and solid-hull capsule.
- Approximate sizes in units: each fighter 56, scout 28, weave scout 28, bulwark 48×40, sentry 36, twin-arc sentry 36, battery 40, carriage battery 40, skiff 48, escort skiff 48, cell 24, enemy shot 10, clamp 64×80, drive 72×56 (tentative).
- Each gun mode has its own ordnance row. Slug uses a heavy core, Rapid uses alternating pulse bolts, Spear and Twin keep the original thin shots. Muzzles use the offsets and flags in the `volley_fired` event.
- Keep one shared palette of about 32 colors. Record every image, sound and font in `game/CREDITS.md` with its creator, source and license.

Depth comes from four drawn cues, the same on every object:

| Cue | Rule |
| --- | --- |
| Light | From the upper left. Top faces are lightest, and lower and right edges are darkest. A banked or mirrored part is lit again by hand, because a flipped sprite would move the light |
| Thickness | Ships, clamps and rail parts show a dark side edge, 2 to 4 units wide (tentative), along the bottom and right when level |
| Shadow | One flat dark tone with hard edges, falling down and to the right. It matches the frame being shown and appears only on the rail and transports, not on empty space. A bigger offset means higher up: scouts 6 right and 8 down, fighters 8 and 12, Deadbolt's hull 12 and 18 (tentative). A closed clamp's shadow touches the rail, because the clamp does |
| Banking | Both wings get narrower as the craft leans, and the rising side shows its hull edge. Leaning left turns the top toward the light, so it gets lighter. Leaning right makes it darker. The bright center stays in the same place in all five frames |

- Dither only large, dark scenery. Never dither ships, shots, cells or warnings. If it shimmers while scrolling on the phone, use flat tones.
- Scenery stays darker and lower in contrast than anything the player has to read. Lit windows and rail coils are the exceptions, and they stay small.
- **Fighter screen.** Show both craft at game size, using the level frame, rank 1 barrels, light and shadow from the fight, over a plain dark background. Each has its one line from R37 and no stat table. The selected craft has a lit gun core and a frame around it. The other one's lamps are out, but its outline still reads and its gun still fires in the preview. **Choose** is the one strong button.

### Lane warnings

**T19.** Enemy attacks warn at their own emitters only. No pre-strike lane fill, outline, hatching, chevron, safe-lane band, bracket, pip or gap marker is drawn.

| Part | What it shows | Drawing |
| --- | --- | --- |
| Local charge | Warning before a battery, clamp or drive fires | A small bright cross glow with a dark backing at the emitter mouth or housing, growing steadily with elapsed warning ticks; the emitter's charge sprite frames stay; no lane is previewed |
| Active beam | It hurts now | Only during the 15 strike ticks, a solid high-contrast beam fills the exact 60-unit lane from the emitter top (y 140 clamp, y 150 battery) to the arena bottom, with a dark edge for grayscale contrast, then disappears |
| Harmless preview | Calm rehearsal at 1:55 and 1:57 | Local clamp charge glow and a local discharge glint only; no lane beam or projected strike |
| Sentry / twin-arc | Warning | Existing local muzzle light(s), one or two; no trajectory line |
| Drive wall | Warning and falling wall | Local drive-housing charge glow during warning; then solid red pellets with their natural empty gap only, no band, brackets, chevrons or pip |

- Use elapsed encounter ticks divided by `stripe_warning_ticks` for a battery or clamp and `drive_warning_ticks` for the drive. It never runs on its own timer or animation, so a pause freezes it. A canceled warning disappears on that tick.
- Nothing in a warning blinks, pulses or slides; the local glow grows steadily with elapsed ticks and the active beam appears once (R30). The harmless preview beams are never drawn.
- Keep active beams in their existing drawing order under enemies, the fighter and enemy shots so threats stay readable.
- On a loss, the lethal active beam stays visible as the frozen causal hazard through the hold, including after its battery or clamp is canceled.
- Live shots stay solid red with dark outlines. A blocked hit produces one small pale glint while the fighter is shielded. A spent pellet continues as dim debris. A beam that cost a hull point only shows the damage spark for that strike.

### Route sectors and progress

**T20.** Launch Rail runs through four sectors. `LaunchRail` owns their boundary ticks, names and display labels.

| Sector | Name | Starts | Label |
| --- | --- | --- | --- |
| 0 | BERTH YARD | tick 0 | 0:00 |
| 1 | CAPACITOR SPINE | tick 1200 | 0:20 |
| 2 | LOCKDOWN GATE | tick 3900 | 1:05 |
| 3 | CLAMP HEAD | tick 6600 | 1:50 |

- `Encounter.sector_index()` reads `ticks` and returns 0 to 3 by those boundaries. In the debug boss route, where `calm_tick <= 0`, it returns 3 from tick 0.
- On ticks 1200, 3900 and 6600 only, `Encounter` appends `sector_entered` with `sector`, `name` and `tick`. It never repeats an event on later ticks, and the debug boss route emits none. `clamps_started` stays at 2:00 (tick 7200).
- The flight view swaps its backdrop at `sector_index()` changes. Each sector uses the existing three parallax layers at 0.1, 0.4 and 1.0 of rail speed, with darker, lower-contrast scenery than every threat, shot and cell. Backdrop changes are view-only and read no new state into the rules.
- The HUD Rail Progress Strip sits in the status band and reads `encounter.ticks`, `sector_index()` and `stage.sector_ticks`. The fill runs from 0:00 to 1:50 (`calm_tick`). The Deadbolt lock pip lights at 2:00. The strip shows no digits and never draws over the clamps or drive.

### Enemy subtypes

**T21.** Every enemy has the same four `kind` values as before and a `variant` StringName. Variants use the same base role, count and spawn tick. `enemy_entered` and `enemy_destroyed` events include `variant`.

| Variant | Base kind | Health | Size | Motion | Attack |
| --- | --- | --- | --- | --- | --- |
| empty | scout | 3 | 28×28 | drop or cross | none |
| `weaver` | scout | 3 | 28×28 | drop at 160 units/s, x = entry x + 40 sin(2π · move_ticks / 90) | none |
| `bulwark` | scout | 6 | 48×40 | drop at 60 units/s | none |
| empty | sentry | 10 | 36×36 | hover at y 150 | one locked shot |
| `twin_sentry` | sentry | 10 | 36×36 | hover at y 150 | two locked shots |
| empty | battery | 16 | 40×40 | hover at y 130 | local charge, then lane beam |
| `carriage_battery` | battery | 16 | 40×40 | hover y, glide x at 60 units/s between warnings | local charge, then lane beam |
| empty | skiff | 8 | 48×48 | cross or straight down | none |
| `escort` | skiff | 8 | 48×48 | straight down 85 units/s with one 60-tick pause at y 221.1 | none |

`LaunchRail` holds the subtype tuning: `weaver_amplitude` 40, `weaver_period_ticks` 90, `bulwark_health` 6, `bulwark_size` 48×40, `bulwark_speed` 60, `twin_spread_deg` 14, `twin_aim_limit_deg` 70, `carriage_speed` 60, `escort_pause_y` 220 and `escort_pause_ticks` 60. Spawn entries add `variant` and, for a carriage battery, `rail_xs`.

- **Weave:** a drop-motion scout variant. Its `move_ticks` starts at 0 on entry. It leaves at y 640 like a drop scout.
- **Bulwark:** heavier health and size, slower drop. It uses the normal front-most target hit rule, so it soaks shots that reach it first. Its body hurts the fighter on contact like every other enemy body.
- **Twin-arc sentry:** on its flash tick it stores a base aim direction. The base angle is `atan2(dx, dy)` from straight down, clamped to ±70°. It stores two `lock_directions` at base angle minus and plus 14° (`twin_spread_deg`, `twin_aim_limit_deg` in `LaunchRail`). Both stay in `enemy.lock_directions` and `enemy.lock_direction` holds the clamped base for the whole 36-tick flash. `Encounter.sentry_aim_directions(enemy)` returns the locked directions while flashing. `sentry_flash` carries `directions`, `twin` and `fires_tick`. At flash end both shots spawn in one tick at 240 units/s with radius 5 and the locked directions. `sentry_fired` carries `directions` and `count`. Destroying the sentry during the flash cancels both shots.
- **Carriage battery:** a battery variant. Its spawn entry carries `rail_xs`, one x for each warning. Before a warning it glides at 60 units/s toward the next target x and stops there. On its warning tick it locks x at its current position, sets `rail_lock_until` to warning start plus 75 ticks, and its local charge uses the normal lane-beam rule. It stays put through warning and strike and resumes gliding on tick `rail_lock_until`. Destroying it cancels its lane attack and stops it.
- **Escort skiff:** a skiff-down variant. It moves at 85 units/s from its entry y and holds for 60 ticks on the first move tick where free fall reaches at least `escort_pause_y` (y 220, held at y 221.083 on move tick 173). Then it continues down. W7's escort leaves at tick 5405 (1:30.08), before W8. Its cell drop and collection follow the normal skiff rules.
- Warning and firing use the same stored `lock_directions`. Never recompute aim at fire time.
- Every enemy kind and variant body is solid against the fighter's hull capsule: contact costs one hull point once per continuous ram until separation, while the enemy stays intact.
- The subtype additions keep T16: at most six enemies, two armed, one warning at a time, 15 ticks between warnings, and one twin flash counts as one warned attack.

### Gun modes

**T22.** `Fighter` owns both gun modes. Mode 0 is default and keeps the original `rank1`, `rank2` and `rank3` fields and `forward_shots(gun_rank)` behavior. Mode 1 adds `alt_rank1`, `alt_rank2`, `alt_rank3` for its first forward volley and `alt_rank1_b`, `alt_rank2_b`, `alt_rank3_b` for its next volley when the mode alternates. Empty `_b` tables mean the mode repeats the first table. `mode_ids`, `mode_titles`, `forward_intervals` (one value per mode) complete the data.

| Field or method | Meaning |
| --- | --- |
| `mode_count()` | 2 for both craft |
| `mode_title(mode)` | SPEAR / SLUG for Latch, TWIN / RAPID for Rail Sweeper |
| `mode_id(mode)` | `spear`, `slug`, `twin`, `rapid` |
| `forward_interval(mode)` | 12 for Spear and Twin, 18 for Slug, 6 for Rapid |
| `forward_shots(rank, mode = 0, parity = 0)` | PackedVector3Array of (x offset, damage, group) |
| `alternates_forward(mode)` | true for Rapid, false for the others |
| `aim_width(mode)` | Maximum horizontal correction at launch, 36 units for Slug, zero for all other modes |

- `Encounter.new(stage, fighter, gun_mode = 0)` clamps `gun_mode` to 0 or 1 and stores it on `encounter.gun_mode`. It never changes during a run.
- Forward fire is due when `(ticks - 1) % fighter.forward_interval(gun_mode) == 0`. Diagonal fire is due when rank is at least 2 and `(ticks - 1) % stage.fire_interval == 0`. `stage.fire_interval` stays 12 for every mode.
- If either is due, `Encounter` opens one volley id and one `volley_fired` event. The event carries `volley`, `rank`, `count`, `mode`, `style` (the mode id), `forward`, `diagonal`, `forward_offsets`, `diagonal_offsets` and `offsets`. `offsets` holds every shot fired on that tick in slot order. A tick where both are due has both flags true and still one event.
- On release, Slug checks visible approach enemies in front of the fighter. Pick the nearest reachable one within 36 horizontal units of the firing axis. Lead straight crossings by their travel during flight. Angle the whole forward volley at most 8° from vertical, preserving speed and barrel spacing. Keep the vector fixed until impact. Use normal point collisions. No correction for Deadbolt, other modes or diagonals.
- A hit briefly lights the damaged hull alongside the existing spark. Empty space never produces an impact.
- Diagonals are unchanged for every mode: 1 damage, 16° from straight up, starting at x −20 and +20, velocity 600 units/s, groups −1 and −2. A diagonal-only tick opens a new volley id without forward shots.
- When the mode alternates, `Encounter` toggles its forward parity after each forward volley, starting at parity 0. Collecting a cell does not reset parity. A new encounter starts at parity 0.
- `Main.gun_mode` holds the selected craft's mode (0 or 1). `Main` keeps one remembered mode per fighter, starting at 0. Selecting a card loads that craft's mode. The `mode` action on `FIGHTER` toggles it. Launch, Retry and Replay pass the kept mode to the new `Encounter`.
- Rule tests assert equal forward damage over time at every rank, the 12-tick diagonal cycle in every mode, parity after a cell pickup and on a new encounter, and all four modes at rank 1 and 3 from both boss sides.

### Field Log and map actions

**T23.** `Main` owns the overlay state passed to the menu through `HUD.refresh`. `HUD` adds `gun_mode`, `other_mode` (the other craft’s stored preview), `log_open`, `log_tab` and `log_sector` to the dictionary passed to `Menu.update(state)`. `Menu` never feeds state back into rules.

| Screen and state | Action | Result |
| --- | --- | --- |
| `FIGHTER` | `card_0`, `card_1` | Select craft and load its remembered `gun_mode` |
| `FIGHTER` | `mode` | Toggle selected craft's `gun_mode` between 0 and 1 and remember it |
| `MAP`, log closed | `log` | Open log on tab 0, sector 0 |
| `MAP`, log closed | `sector_0` to `sector_3` | Open log on tab 0 with that sector selected |
| `MAP`, log closed | `launch`, `back` | Unchanged |
| `MAP`, log open | `route`, `craft`, `threats` | Set tab 0, 1, 2 |
| `MAP`, log open | `close` | Close log and clear tab and sector |
| `MAP`, log open | any other action | Ignored, including `launch`, `back` and pins |
| `MAP`, log open | Android Back | Close log, stay on `MAP` |

- Entering `MAP`, `FIGHTER` or a new run clears `log_open`, `log_tab` and `log_sector`.
- `launch` does nothing while the log is open, even if called directly.
- `Menu` layout owns hit rects and overlay drawing. While the log is open it returns only log actions, so map controls behind it get no touch. Buttons meet 48 dp, text meets 4.5:1, and all log copy fits 360 px width.
- The log has no state on disk and never opens outside `MAP`.

### Clear epilogue and audio cues

**T24.** Entering `CLEAR` sets `scrap_belt_revealed` as before. `CLEAR` draws the Scrap Belt card and the two-line epilogue dispatch from [break-orbit.md](break-orbit.md). The `MAP` Field Log shows the locked Scrap Belt teaser in its Route tab only while `scrap_belt_revealed` is true. A fresh app start clears it.

Sound cues added to the procedural `sfx.gd` placeholders keep the same event-driven path:

| Event | Cue id | When |
| --- | --- | --- |
| `volley_fired` with style `spear` | `shot1`, `shot2`, `shot3` | By rank, as before |
| `volley_fired` with style `twin` | `shot_twin1`, `shot_twin2`, `shot_twin3` | By rank |
| `volley_fired` with `forward` false | `shot_side` | Only the diagonal pair fired, so skip the forward cue |
| `volley_fired` with style `slug` | `shot_slug1`, `shot_slug2`, `shot_slug3` | By rank |
| `volley_fired` with style `rapid` | `shot_rapid1`, `shot_rapid2`, `shot_rapid3` | By rank |
| `sector_entered` | `sector_chime` | Only at ticks 1200, 3900, 6600 |
| `sentry_flash` | `warn` (existing) | Per flash, one for twin-arc |

New shot cues stay below the warning level in amplitude. The route chime is brief and softer than warnings. Neither feeds back into rules.

## Audio

**T11.** Sound follows the rules and never drives them.

- Short effects as WAV, music as Ogg Vorbis. Use separate Music and Effects buses, with the main output peaking below 0 dB.
- Effects start from `events`, never from animation. Limit repeated shot sounds to a few voices so warnings stay audible. Shot cues follow the gun mode and rank, and the route chime follows `sector_entered` as listed in T24.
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
| Only one Sweeper shot hits | It does its 1 damage. The other flies on | 3 |
| Two shots reach a target with 1 health left | One kill and one drop. Both shots are removed | 3 |
| Sentry destroyed during its flash | It never fires. A shot already in the air continues | 4 |
| Choose or Launch tapped twice | One screen change, one run | 6 |
| Thumb lands during the launch drop and stays down | It steers from 0:00 with no jump | 6 |
| Finger stays on Launch or Retry after the tap | It never steers. The player touches again | 4, 6 |
| Changing fighter from the map after a run | The next launch uses the new fighter at rank 1. Scrap Belt stays as it was | 6 |
| Two hits on one tick, or within a second | One hull point lost | 2 |
| Fast drag across a shot, body, wall row or active beam | Swept contact costs one hull point | 2 |
| Overlap while immune | No hull lost; shot passes, continuous body contact counts once; local immune glint shows | 2 |
| One continuous enemy body contact, including one begun while immune | One hull point at most until separation; a fresh contact outside immunity hurts again | 2 |
| Drag far past an edge, then reverse | The fighter moves back at once | 2 |
| Second finger lands or first lifts | No jump, no takeover | 2 |
| Pause during a warning, twice, or by call and lock together | One pause. Same ticks left on resume | 2, 4 |
| Skiff destroyed at the arena edge | Cell drops inside x 28 to 332, where it can be reached | 3 |
| Skiff destroyed right in front of the fighter | The cell shows for 0.5 s before it can be collected | 3 |
| Cell collected and hull hit on one tick | Both apply | 3 |
| Cell or attack still active at 1:50 | Removed, no upgrade, no damage | 4 |
| Battery destroyed mid-warning | Its strike never lands | 4 |
| Carriage battery destroyed mid-warning | Lane beam canceled, no strike, no further movement | 4 |
| Twin-arc sentry destroyed during flash | Neither shot fires and both lights disappear | 4, 5 |
| Twin-arc sentry at a lane edge | Base aim clamped to 70° from down, pair stays symmetric ±14°, both directions point down | 4, 5 |
| Twin-arc sentry lock and fire | Warning directions equal both spawned shot velocities, one fire tick | 4, 5 |
| Bulwark takes damage | 6 health, dies on 6 damage; its body hurts the fighter once per continuous ram | 3, 4 |
| Slug 3-damage hit on 1 health | One kill, one drop, no extra effect | 3 |
| Rapid cell pickup mid-alternation | Next scheduled volley uses new rank, parity continues | 3 |
| Rapid after Retry or Replay | Parity resets to the left side | 3, 6 |
| Escort skiff pause | Holds 60 ticks at y 221.1, resumes, cell drops and can be collected, gone before W8 | 4 |
| Sector boundary tick | `sector_entered` and chime once at 1200, 3900, 6600 only | 4, 5 |
| Sector boundary while paused | Encounter frozen, no chime until resume reaches the tick | 2, 4 |
| Debug boss shortcut | Sector index 3 (Clamp Head) from tick 0, no route chime | 5 |
| Log open, tap Launch or Back behind it | Nothing happens, stays on `MAP` with log open | 6 |
| Close or Back with log open | Log closes to `MAP`, map actions work again | 6 |
| Fresh map or new run | Log closed, Route tab, sector 0 | 6 |
| Mode selected, then Retry or Replay | Same craft and mode, parity reset, rank 1 | 3, 6 |
| Log opened before first clear | No Scrap Belt teaser in Route | 6 |
| Log opened after clear, then fresh app start | Teaser shown until app closes, then hidden | 6 |
| Both clamps reach zero on one tick | One phase change. The left counts as broken, the right stays shut until victory | 5 |
| Shooting the drive in phase 1 or while closed | No damage, no damage flash | 5 |
| Drive and last hull point on one tick | Win | 5, 6 |
| Retry or Replay tapped twice | One new run | 6 |
| Pause or Back during the victory sequence | Freezes, then finishes on Resume | 6 |
| App closed by Android | Opens at the fighter screen, Latch selected, Scrap Belt hidden | 6 |

Accounts, permissions, network failure and hostile input don't apply. The game takes only touches and reads only files it ships with.

## Checks

**T14.** One command runs all tests and exits nonzero on failure:

```sh
godot --headless --path game --script res://test/run_tests.gd
```

- **Rule tests** drive `Encounter` through `step` and read its public state. Expected values are literals from the PRD or this page, not read from the tuning resource. A test about a tentative value passes its own small stage data, so tuning doesn't break it.
- **One flow test** loads the real `Main` scene and sends touch events and lifecycle notifications: choose, mode toggle, log open, tabs, close and Back, launch, lose, retry, clear, replay, map.
- **Both fighters and modes.** Tests about damage, aim, or beating a wave or boss run once per fighter and gun mode. Tests about hull, pause and endings run with one, because those rules are shared.
- **Screens** are inspected in the running game at 360×640 and 360×800.
- **Readability captures** come from the running game at both sizes, in color and in grayscale. Look at them at phone size, not zoomed in. They pass when every row does.
- **Phone checks** cover what tests can't: thumb feel, readability, sound, heat and frame rate.

| Capture | Passes in grayscale when | From step |
| --- | --- | --- |
| Lane warning at ticks 15 and 45, with rank 3 fire crossing it | The local emitter charge is unmistakable and no lane is projected | 4b |
| The same lane during its strike | The solid active beam can't be mistaken for a warning | 4b |
| Enemy shot and cell over the rail, an active beam and an explosion | The shot reads first and the cell looks hollow | 9 |
| Drive wall with its natural gap | The gap reads as safe from the red pellets themselves, not as another warning | 5 |
| Each fighter, level and fully banked both ways, over the lightest and darkest scenery | Its outline and bright center stand out, and light and shadow keep their direction | 8, 9 |
| Fighter screen with each craft selected and each mode shown | The outlines differ, the mode switch is clear and the selected one is obvious | 6, again in 9 |
| HUD over the lightest scenery, and with Deadbolt on screen | Text is sharp, meets 4.5:1, covers no clamp or drive, and the progress strip reads across all four sectors | 5, again in 9 |
| Four sector backdrops with the new subtypes and twin-arc muzzle flashes | Threats, lit barrels, shots and cells read first over every sector | 6, again in 9 |
| Field Log tabs and selected sector pin | Active tab, selected sector and Close stay clear, with text at 4.5:1 | 6, again in 9 |
| Clear epilogue and post-clear map teaser | Dispatch, Scrap Belt card and log teaser read muted | 6, again in 9 |

Outlines of enemy shots, cells, local charge cues, active beams and the fighter's bright center need at least 3:1 contrast with what is next to them. Either the light part or its dark edge can provide it. That matches [WCAG's level for graphics](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html). If one fails, darken the scenery before changing the threat. These checks prepare for A7. They don't replace asking someone new.

**T18.** The opening check runs in a debug build of the real game, so nothing made for it is thrown away.

- One debug shortcut starts at W1 with the fighter picked by the debug switch. At 0:34 it stops stepping, waits as long as `LOST` does, then shows **Retry**. Retry creates a new encounter, exactly as in the finished game.
- It prints each event with its tick: first drag, sentry flash, hull hit, each enemy destroyed, cell collected, and Retry. That gives the observer times without a stopwatch.
- The shortcut and the log are absent from release builds, like the other debug shortcuts.

The repository has no CI. The command above is the gate until one exists.
