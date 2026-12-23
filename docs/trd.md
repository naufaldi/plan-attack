# Break Orbit: technical requirements

How the first playable works. It implements the [product requirements](prd.md) in the order set by the [implementation plan](implementation-plan.md). The playable prototype covers steps 1 through 6. Release performance on phones remains unmeasured.

Both specs are [the agreement](prd.md#the-agreement). T1 to T19 are fixed, and so are values marked †. Values marked *tentative* are for playtests to tune. Changing anything fixed needs Naufaldi's agreement, plus a matching update to the spec and its issues.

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
| `Main` (`main.gd`) | Current screen, chosen fighter, reveal flag, touch ownership, pause, creating and dropping an `Encounter` | Decide damage, drops or endings |
| `Encounter` (`RefCounted`) | All run state: clock, player ship, enemies, shots, cells, Deadbolt, outcome | Touch nodes, input events, sound or wall-clock time |
| `LaunchRail` (`Resource`) | Spawn list and tuning values | Hold run state |
| `Fighter` (`Resource`), one per craft | Forward shot offsets and damage at each rank, its line of text, its art | Change hull, speed, hit area, fire rate or diagonals |
| View, HUD, audio | Drawing and playing what the encounter reports | Feed anything back into the rules |

`Encounter` is created with a `LaunchRail` and a `Fighter`, which can't change during a run. It has a small surface:

- `step(drag: Vector2)` advances one tick.
- Read-only state for the view: positions, hull, rank, phase, warning progress, outcome.
- `events`, the list of things that happened this tick, such as `cell_collected` or `clamp_broken`. Sound and one-shot effects read it.

**T4.** Runs are repeatable. `Main` calls `step` from `_physics_process` at 60 ticks a second. All durations are whole ticks. There is no randomness: the same fighter and drags give the same run.

This split makes a clean retry simple. `Main` drops the old `Encounter` and creates a new one, so no timer, shot or touch can survive. It also lets tests play a full stage without a screen. Don't use `SceneTreeTimer`, tweens or animation callbacks for rules, because they would outlive that boundary.

**T17.** A fighter only supplies a firing pattern. `Encounter` never asks which craft it is, so damage, waves, boss and endings have no per-fighter branches. Its hit events say which shots of a volley landed. The view uses that for the sparks in R44, and debug builds count it.

Overlaps are circle and rectangle checks inside `step`, not `Area2D` signals. The rules need every hit from one tick resolved together. Shots move at most 10 units a tick, less than the smallest target, so they can't skip through one.

## States

**T5.** Only the states and transitions below exist.

### Screen, owned by `Main`

| State | Leaves when | Goes to |
| --- | --- | --- |
| `FIGHTER`, where the app opens | Choose | `MAP` |
| `MAP` | Launch / Back | `LAUNCH` / `FIGHTER` |
| `LAUNCH` | Drop animation ends (2.0 s, tentative) | `PLAYING`, clock at 0:00 |
| `PLAYING` | Outcome is won / lost | `VICTORY` / `LOST` |
| `VICTORY` | Convoy sequence ends (7 s, tentative) | `CLEAR` |
| `LOST` | Retry / Map, enabled after 0.8 s (tentative) | `PLAYING` with a new encounter / `MAP` |
| `CLEAR` | Replay / Map | `PLAYING` with a new encounter / `MAP` |

Pause is a flag allowed only in `LAUNCH`, `PLAYING` and `VICTORY`. While it is set, neither the encounter nor the launch and victory animations advance.

- [`NOTIFICATION_APPLICATION_PAUSED` and `NOTIFICATION_APPLICATION_FOCUS_OUT`](https://docs.godotengine.org/en/stable/classes/class_node.html) set pause. They can both arrive, so setting it twice is harmless. Returning to the app never clears it. Only the Resume button does. On Android, Godot sends neither when the notification shade or a system dialog covers the game, so `Main` also reads the activity's window focus before each tick.
- Turn off `quit_on_go_back`. Back pauses in a pausable state. On `MAP` it returns to `FIGHTER`. On `LOST` and `CLEAR` it goes to `MAP`. If already paused, or on `FIGHTER`, it leaves the app.
- `Main` creates the encounter when Launch, Retry or Replay is tapped. During `LAUNCH` it isn't stepped, so the clock stays at 0:00.
- Choose, Launch, Retry, Replay and Map act once. The state changes on the first tap, so a second tap finds nothing to do.

**T15.** Two values outlive a run, and nothing else does.

- `Main` keeps the chosen fighter, starting with Latch, and `scrap_belt_revealed`, starting false. Entering `CLEAR` sets the flag.
- Both live in memory and are never written to disk. If Android closes the app, both return to their starting values.
- A new `Encounter` receives only the fighter. The flag changes what `CLEAR` and `MAP` draw, never the fight.
- The fighter screen draws both guns from the same `Fighter` data the fight uses, so the preview can't disagree with the game. It plays no shot sounds. [T10](#art-and-depth) says how it looks.

### Fight, owned by `Encounter`

**T6.** The fight moves forward through these phases and never back.

| Phase | Starts | Ends | Taking damage |
| --- | --- | --- | --- |
| `APPROACH` | 0:00 | 1:50 | Wave enemies |
| `CALM` | 1:50. Remove enemies, shots and cells, cancel attacks | 2:00 | Nothing |
| `CLAMPS` | 2:00 | Either clamp reaches zero | Both clamps |
| `TILT` | Clamp breaks. Cancel stripes, remove shots | 1.0 s | Nothing |
| `DRIVE` | Tilt ends | Drive reaches zero | Drive, only while open |

`DRIVE` repeats warning, wall, parting, open. The wall step ends when its last shot leaves the arena. During parting the plates start to move, but the drive still takes no damage. Outcome is `RUNNING`, `WON` or `LOST`. Once it leaves `RUNNING`, `step` does nothing.

## One tick, in order

**T7.** Every tick resolves in this order.

1. Advance the clock, change phase if due and spawn what is due.
2. Move the fighter by the drag, then clamp it to the flight area. Discard the excess so reversing responds at once.
3. Fire if due, using the fighter's pattern at the current rank. Shots in a volley are separate and can hit different targets.
4. Move everything and advance attack timers.
5. Find all overlaps from these final positions.
6. Apply damage to targets, then at most one hull point to the fighter if it isn't immune. Shots that hit are removed. During immunity they pass through.
7. Destroyed skiffs drop their cell, moved inside x 28 to 332 if needed. Destroyed batteries cancel their stripe, and destroyed sentries cancel a shot they haven't fired.
8. Collected cells are removed and raise rank. The new pattern starts with the next shot.
9. Decide the outcome: a destroyed drive wins, otherwise zero hull loses.
10. Remove anything that has left the arena.

A battery destroyed on the tick its strike lands doesn't undo that hit. The strike is gone on the next tick.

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

The order of the waves, the enemy types in each, the number of sentries, batteries and skiffs, and the 1:50 and 2:00 marks are fixed. Scout counts, entry times, attack times and positions are tentative, within [T16](#enemy-behavior).

| Player | Value |
| --- | --- |
| Start position; flight area | (180, 520); x 28 to 332, y 220 to 570 |
| Hit radius; hull; immunity | 8 units; 3†; 60 ticks† |
| Fire interval; shot speed | 12 ticks; 600 units/s |
| Diagonals, both fighters | 16° from straight up, starting 20 units left and right of center, 1 damage each |
| Cell fall speed; collect radius | 150 units/s; 26 units, starting 0.5 s after the drop |
| Where shots start | At the fighter's center height, y 0 |

| Forward shots | Latch | Rail Sweeper |
| --- | --- | --- |
| Ranks 1 and 2 | One at x 0, 2 damage | Two at x −12 and +12, 1 damage each |
| Rank 3 | Two at x −4 and +4, 2 damage each | Four at x −15, −9, +9 and +15, 1 damage each |
| Forward damage per volley | 2, then 4 at rank 3 | 2, then 4 at rank 3 |

x is measured from the fighter's center. R39 fixes the equal totals. The offsets are tentative, but keep the Sweeper's barrels less than 28 units apart. That is a scout's width, and a wider gap would let a centered scout slip between the shots.

Every target's hit box is a full rectangle, listed below as width × height, and a friendly shot counts as a point at its center. Don't shrink a box to flatter the art. A scout much narrower than 28 would slip between the Sweeper's barrels. That gives each gun its own aiming window. This table is for rank 1. "Within" is how far the fighter's center can be from the target's, and the time assumes every such shot lands.

| Target | Hit box | Health | Latch | Sweeper, both shots | Sweeper, one shot |
| --- | --- | --- | --- | --- | --- |
| Scout | 28×28 | 3 | Within 14, 0.4 s | Within 2, 0.4 s | Within 26, 0.6 s |
| Skiff | 48×48 | 8 | Within 24, 0.8 s | Within 12, 0.8 s | Within 36, 1.6 s |
| Sentry | 36×36 | 10 | Within 18, 1.0 s | Within 6, 1.0 s | Within 30, 2.0 s |
| Battery | 40×40 | 16 | Within 20, 1.6 s | Within 8, 1.6 s | Within 32, 3.2 s |
| Clamp, each | 64×80 | 160 | Within 32, 16 s | Within 20, 16 s | Within 44, 32 s |
| Drive, open time | 72×56 | 90 | Within 36, 9 s | Within 24, 9 s | Within 48, 18 s |

Scout health is 3, not 4, on purpose. Latch needs two volleys either way, but one Sweeper barrel needs three instead of four. That is what makes the Sweeper good at crossing scouts. At 4 it would match or trail Latch against every enemy.

**Sentry.** Locks aim at the start of a 0.6 s flash, then fires one shot at 240 units/s. The shot has a 5-unit hit radius, so a center 13 units off its line is safe.

**Lane stripe, shared by batteries and clamps.** [T19](#lane-warnings) says how it is drawn. Five 60-unit lanes are centered at x = 60, 120, 180, 240 and 300. A left strike uses lanes 1 to 3, a right strike 3 to 5. It takes the one nearest the fighter when the warning starts, then stays there. The warning lasts 60 ticks†, the strike 15. Deadbolt then rests 120 ticks†. A lone battery starts on the fighter's side and alternates.

**Deadbolt's parts.** Clamps are centered at (90, 100) and (270, 100), the drive at (180, 110). A stripe edge runs under each clamp, so stepping between x 82 and x 98 escapes the left clamp's stripes while every forward shot of either gun still lands. The right side mirrors it.

**Diagonals against the boss.** From the starting height, y 520, the diagonals pass well outside the part being shot. At the top edge, y 220, they pass 43 units or more to each side of center. A centered pilot still misses with both, and both can never hit the same part. A pilot at the top who drifts 8 units off the drive's center, or 11 off a clamp's, lands one, for 1 extra damage a volley. At rank 3 that is enough to break the drive in two openings instead of three. The effect fades out by about y 320. Accept it as a reward for flying close, where a wall arrives 0.9 s after its warning starts.

**Drive.** Warning 0.5 s, wall falling from y = 150 at 150 units/s (about 3.3 s), parting 0.4 s, open 120 ticks†. One cycle is 6.2 s. The gap is 80 units wide and is marked for the whole warning. From that moment the pilot has 2.9 s at y 520, or 0.9 s at y 220, to move at most 83 units from the drive's center. Its center follows a fixed loop: 180, 125, 235, 290, 180, 70. No move is over 110 units.

**Boss length on paper.** At rank 1, a clamp takes about 27 seconds if 60% of shots land. The drive breaks in the fifth opening, about 30 seconds in, if every shot in an opening lands. That needs the pilot to line up early. Shots take 0.64 s to reach the drive from y 520 and 0.14 s from y 220. The gun never stops, so a shot fired before the drive opens counts if it arrives after. At y 520 the wall passes 0.5 s before the pilot has to be lined up. That is what the parting step is for.

| Rank 1 drive phase | Shots landing per opening | Openings | Time |
| --- | --- | --- | --- |
| Lined up early, any height | 10 volleys | 5 | 30 s |
| Lines up only once it opens, y 520 | 6 to 7 volleys | 7 to 8 | 43 to 49 s |
| One Sweeper barrel, lined up early | 10 half volleys | 9 | 56 s |
| One Sweeper barrel, lines up late, y 520 | 6 to 7 half volleys | 13 to 15 | 80 to 93 s |

Rank 3 needs a third opening, at about 17 seconds, so it still sees the gap move twice.

These times hold for both fighters when both Sweeper barrels land. A pilot who lands only one barrel all fight takes twice as long on the clamp, about 53 seconds, and at least nine openings. They can still win, because the boss has no time limit. [Step 7](implementation-plan.md#7-decide-whether-it-is-fun) checks how close real players come to that.

With two minutes of approach, a rank 1 clear comes to about three minutes.

### Spawn list

Times are when things enter. An enemy that isn't destroyed leaves at the time shown. A scout **drops** straight down at the x given, or **crosses** between x 20 and x 340 at 80 units/s while it descends. Either takes 4 seconds from top to bottom.

| Wave | Entries |
| --- | --- |
| W1 | 0:00 two scouts cross, one from each side · 0:02.5 sentry x 230, flash 0:05, leaves 0:08.5 · 0:03.5 scout crosses from the right · 0:05 scout crosses from the left |
| W2 | 0:09.5 sentry x 130, flash 0:12, leaves 0:15.5 · scouts drop 0:12.5 x 80, 0:13.3 x 110, 0:14.1 x 80 |
| W3 | 0:20 skiff crosses from the left edge to the right at y 160, 40 units/s, gone by 0:30.2 · nothing else until 0:30 |
| W4 | scout pairs drop at x 95 and 265 at 0:30, 0:33, 0:41.5, 0:45.5 · 0:38 sentry x 180, flash 0:40.5, leaves 0:46 |
| W5 | 0:52 battery x 300, warnings 0:54, 0:57, 1:00, 1:03, leaves 1:04.5 · scouts 0:55.5 drops x 90, 0:57 crosses from the right, 0:59.5 drops x 120, 1:01 crosses from the left |
| W6 | 1:05 batteries x 60 and 300, leave 1:19.5 · left warnings 1:06, 1:11, 1:16 · right 1:08.5, 1:13.5 · scouts 1:06.5 drops x 180, 1:08.5 crosses from the left, 1:10.5 drops x 160, 1:12 crosses from the right, 1:14 drops x 200, 1:16 crosses from the left |
| W7 | 1:20 sentry x 120, flashes 1:22.5, 1:26.5, leaves 1:30.5 · 1:21 skiff enters at the top, x 300, straight down at 85 units/s, gone by 1:29.1 · scouts 1:26 drops x 70, 1:29 crosses from the right, 1:31 drops x 110, 1:33 crosses from the left |
| W8 | 1:38 battery x 120, warnings 1:40, 1:43.5, 1:47, leaves 1:49.5 · 1:39 sentry x 260, flashes 1:41.5, 1:45.25, leaves 1:49 · scouts 1:39.5 and 1:44 cross from the left, 1:41 and 1:45 from the right, 1:42.5 drops x 180, 1:46 drops x 200 |
| W9 | 1:50 clear the arena · 1:53 clamps close · 1:55 left and 1:57 right harmless preview stripes |

Total: 46 enemies. That is 35 scouts, 5 sentries, 4 batteries and 2 skiffs. Sentries hover at y 150 and batteries sit at y 130.

**Two timings carry the opening.** Recheck both on paper before changing them.

- **W2 shows how the guns differ.** Its scouts fall 30 units apart. A Rail Sweeper anywhere from x 84 to 106 hits all three without moving, and unless it sits within a unit or so of the middle it can sidestep the sentry's shot without leaving that range. Latch has to swing, because no single position reaches both columns. Bring the columns within 28 units and Latch can park too. Spread them past 52 and the Sweeper can't.
- **W4's first pair shows the upgrade.** A pilot who starts firing at the skiff at about 0:21 to 0:22 from y 520 catches the cell at about 0:25. These scouts arrive five seconds later. Much later than that and the player has a new gun with nothing to shoot. From the starting position, the side shots reach both scouts at about 0:32 in either fighter.

## Enemy behavior

**T16.** Every wave stays inside these limits, whatever playtests change.

- At most six enemies on screen, two of them armed.
- One warning at a time. The next starts at least 0.25 s after the last warning, or the strike that follows it, has ended.
- A sentry flashes no sooner than 2.5 s after it enters. A battery settles in 1.0 s and doesn't warn before that.
- An enemy enters from an edge and can be hit once its center is inside the arena.
- Scouts and skiffs never attack.
- Neither rank nor fighter changes a spawn, a health value or an attack.

This budget is worked out from the spawn list and health table. Update it when they change.

| Wave | Length | Scouts, sentries, batteries, skiffs | Total health | Share of rank 1 fire needed | Most on screen | Warned attacks |
| --- | --- | --- | --- | --- | --- | --- |
| W1 | 9 s | 4, 1, 0, 0 | 22 | 24% | 4 | 1 shot |
| W2 | 11 s | 3, 1, 0, 0 | 19 | 17% | 4 | 1 shot |
| W3 | 10 s | 0, 0, 0, 1 | 8 | 8% | 1 | None |
| W4 | 22 s | 8, 1, 0, 0 | 34 | 15% | 4 | 1 shot |
| W5 | 13 s | 4, 0, 1, 0 | 28 | 22% | 3 | 4 stripes |
| W6 | 15 s | 6, 0, 2, 0 | 50 | 33% | 5 | 5 stripes |
| W7 | 18 s | 4, 1, 0, 1 | 30 | 17% | 4 | 2 shots |
| W8 | 12 s | 6, 1, 1, 0 | 44 | 37% | 6 | 3 stripes, 2 shots |
| W1 to W8 | 110 s | 35, 5, 4, 2 | 235 | 21% | 6 | 12 stripes, 7 shots |

"Share of rank 1 fire needed" is the wave's health divided by 10 damage a second over its length. If 60% of shots land, W8 takes 61% of the time available. The last two columns assume nothing is destroyed. An untouched W3 skiff is still leaving for the first 0.2 seconds of W4, and W4 is counted without it. Pressure peaks in W6 and W8, with rests in W3 and W9.

## Art and depth

**T10.** Art never changes the rules.

- Every sprite is original pixel art, drawn by hand in 2D. The game contains no 3D scene, model, camera or live light. Don't trace, import or generate art from another game or a reference video. Rendering sprites from an offline 3D model would need Naufaldi's agreement first.
- Draw at one art pixel per unit. Don't rotate, flip or scale sprites at runtime. Draw the frames instead.
- Back to front: stars, distant structures, rail and parked transports, ship shadows, stripes, enemies, explosions, friendly shots, the fighter, cells, enemy shots, HUD.
- Background layers scroll at 0.1, 0.4 and 1.0 of rail speed (tentative) and never affect the rules.
- Each fighter has five banking frames chosen from sideways speed, with separate lit-barrel art for each rank. Its shadow is the same silhouette at a fixed offset.
- Tell the fighters apart by outline, not color. Latch is short with a forked nose. The Sweeper is blunt with two barrels set apart. Both show the same bright center, because the hit area is the same.
- Approximate sizes in units: each fighter 56, scout 28, sentry 36, battery 40, skiff 48, cell 24, enemy shot 10, clamp 64×80, drive 72×56 (tentative).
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

**T19.** A lane warning shows where the strike lands and how much time is left, without color or sound. [Step 4b](implementation-plan.md#4b-join-the-rest) builds it in plain shapes, and step 9 only restyles it.

| Part | What it shows | Drawing |
| --- | --- | --- |
| Outline | Where. Complete from the first tick | Light line with a dark outer edge, inside the exact 60-unit lane, from the gun to the bottom of the arena |
| Hatching | Danger, not yet landed | Diagonal lines, 2 units wide and 12 apart (tentative), across the whole lane from the first tick. The scenery shows between them |
| Fill | Time left | A flat mid-tone under the hatching. It grows from the gun toward the bottom, with a bright line along its leading edge. Full means the strike lands |
| Strike | It hurts now | Hatching gone. The whole lane is solid and lighter than the fill for the strike's 15 ticks, then gone |

- The fill's length is elapsed warning ticks divided by 60, read from `Encounter`. It never runs on its own timer or animation, so a pause freezes it. A canceled warning disappears on that tick.
- Nothing in a warning blinks, pulses or slides except the fill's edge. The strike appears once and doesn't flicker (R30).
- Hatching always means danger. The drive's gap marker is never hatched, because the gap is the safe place.
- Stripes keep their place in the drawing order, so enemies, the fighter and enemy shots stay visible over them.
- The fill grows downward (tentative). A thumb may hide its last stretch, so check that on the phone.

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
| Only one Sweeper shot hits | It does its 1 damage. The other flies on | 3 |
| Two shots reach a target with 1 health left | One kill and one drop. Both shots are removed | 3 |
| Sentry destroyed during its flash | It never fires. A shot already in the air continues | 4 |
| Choose or Launch tapped twice | One screen change, one run | 6 |
| Thumb lands during the launch drop and stays down | It steers from 0:00 with no jump | 6 |
| Finger stays on Launch or Retry after the tap | It never steers. The player touches again | 4, 6 |
| Changing fighter from the map after a run | The next launch uses the new fighter at rank 1. Scrap Belt stays as it was | 6 |
| Two hits on one tick, or within a second | One hull point lost | 2 |
| Drag far past an edge, then reverse | The fighter moves back at once | 2 |
| Second finger lands or first lifts | No jump, no takeover | 2 |
| Pause during a warning, twice, or by call and lock together | One pause. Same ticks left on resume | 2, 4 |
| Skiff destroyed at the arena edge | Cell drops inside x 28 to 332, where it can be reached | 3 |
| Skiff destroyed right in front of the fighter | The cell shows for 0.5 s before it can be collected | 3 |
| Cell collected and hull hit on one tick | Both apply | 3 |
| Cell or attack still active at 1:50 | Removed, no upgrade, no damage | 4 |
| Battery destroyed mid-warning | Its strike never lands | 4 |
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
- **One flow test** loads the real `Main` scene and sends touch events and lifecycle notifications: choose, launch, lose, retry, clear, replay, map.
- **Both fighters.** Tests about damage, aim, or beating a wave or boss run once per fighter. Tests about hull, pause and endings run with one, because those rules are shared.
- **Screens** are inspected in the running game at 360×640 and 360×800.
- **Readability captures** come from the running game at both sizes, in color and in grayscale. Look at them at phone size, not zoomed in. They pass when every row does.
- **Phone checks** cover what tests can't: thumb feel, readability, sound, heat and frame rate.

| Capture | Passes in grayscale when | From step |
| --- | --- | --- |
| Lane warning at ticks 15 and 45, with rank 3 fire crossing it | The lane's edges are clear, and someone shown both can say which strikes sooner | 4b |
| The same lane during its strike | It can't be mistaken for a full warning | 4b |
| Enemy shot and cell over the rail, a stripe and an explosion | The shot reads first and the cell looks hollow | 9 |
| Drive wall with its gap marked | The gap reads as safe, not as another warning | 5 |
| Each fighter, level and fully banked both ways, over the lightest and darkest scenery | Its outline and bright center stand out, and light and shadow keep their direction | 8, 9 |
| Fighter screen with each craft selected | The outlines differ and the selected one is obvious | 6, again in 9 |
| HUD over the lightest scenery, and with Deadbolt on screen | Text is sharp, meets 4.5:1 and covers no clamp or drive | 5, again in 9 |

Outlines of enemy shots, cells, warnings and the fighter's bright center need at least 3:1 contrast with what is next to them. Either the light part or its dark edge can provide it. That matches [WCAG's level for graphics](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html). If one fails, darken the scenery before changing the threat. These checks prepare for A7. They don't replace asking someone new.

**T18.** The opening check runs in a debug build of the real game, so nothing made for it is thrown away.

- One debug shortcut starts at W1 with the fighter picked by the debug switch. At 0:34 it stops stepping, waits as long as `LOST` does, then shows **Retry**. Retry creates a new encounter, exactly as in the finished game.
- It prints each event with its tick: first drag, sentry flash, hull hit, each enemy destroyed, cell collected, and Retry. That gives the observer times without a stopwatch.
- The shortcut and the log are absent from release builds, like the other debug shortcuts.

The repository has no CI. The command above is the gate until one exists.
