# Break Orbit: technical requirements

The [product requirements](prd.md) define the campaign. This document describes the six chapters, their shared deterministic simulation, Android and web exports, and Cloudflare publishing. See the [implementation plan](implementation-plan.md) for test and playtest gates. Release performance on phones remains unmeasured.

Both specs are [the agreement](prd.md#the-agreement). T1 to T40 are fixed, and so are values marked †. Values marked *tentative* are for playtests to tune. Changing anything fixed needs Naufaldi's agreement, plus a matching update to the spec and its issues.

## Stack

**T1.** The game uses this stack and no other dependency. The website is separate (T27).

| Choice | Decision | Why |
| --- | --- | --- |
| Engine | Godot 4.8 stable, GDScript | [Current stable release](https://godotengine.org/download/archive/). Take 4.8.x patches, but no feature upgrade during the MVP |
| Location | `game/` in this repository | Keeps the project apart from `docs/` |
| Renderer | Compatibility, also set for mobile | Godot suggests it for [2D and the widest hardware range](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html). The mobile default is a different renderer |
| Add-ons | None | The game needs none. The GUT test add-on [lists no Godot 4.8 release](https://github.com/bitwes/Gut) |
| Android | arm64, Android 7.0 (API 24) or later, signed test APK from the site or over USB | API 24 is [Godot 4.8's minimum](https://github.com/godotengine/godot/blob/4.8-stable/platform/android/java/app/config.gradle). Which old phones run it well is unknown |
| Network, storage, permissions | Local user data only | Offline play, no extra permissions or network dependency |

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
| `Main` (`main.gd`) | Current screen, chosen fighter, gun mode per fighter, difficulty, selected chapter and highest unlocked chapter, Field Log overlay state, touch ownership, pause, creating and dropping an `Encounter` | Decide damage, drops or endings |
| `Encounter` (`RefCounted`) | All run state: clock, player ship, gun mode, enemies, shots, cells, Deadbolt or a chapter boss, outcome | Touch nodes, input events, sound or wall-clock time |
| `LaunchRail` and chapter data (`Resource`) | Spawn list, tuning values, sector boundaries and names | Hold run state |
| `Difficulty` (`Resource`), one per level | Health and shot speed percentages, warning, rest and boss timings, and which schedule to fly. `build_stage(chapter)` returns a fresh stage ([T25](#fighters-difficulty-and-the-hangar)) | Change a shared resource or know the fighter |
| `Fighter` (`Resource`), one per craft | Hull points, top speed, forward shot offsets, angles and damage at each rank and mode, cadence, piercing, mode names, hangar text and ratings, its art | Change hit area, diagonals, enemies or outcomes |
| View, HUD, audio | Drawing and playing what the encounter reports | Feed anything back into the rules |

`Encounter` is created with a `LaunchRail`, a `Fighter` and an optional gun mode (0 or 1, default 0), which can't change during a run. It has a small surface:

- `step(drag: Vector2, firing := true)` advances one tick.
- Read-only state for the view: positions, hull, rank, gun mode, phase, sector index, warning progress, outcome. Emitter origins come from `enemy_muzzles(enemy)` and `clamp_muzzle(index)`; towers expose their locked base angle as `enemy.aim_angle` (radians relative to straight down, positive to the right, snapped to 5 degrees).
- `events`, the list of things that happened this tick, such as `cell_collected`, `sector_entered`, `volley_fired`, `sentry_flash`, `sentry_fired`, `stripe_warning`, `stripe_strike`, `turret_charge`, `turret_fired`, `asteroid_split`, `hull_hit` or `clamp_broken`. Sound and one-shot effects read it. Emitter events carry their actual origin points (`muzzles` where more than one).

**T4.** Runs are repeatable. `Main` calls `step` from `_physics_process` at 60 ticks a second. All durations are whole ticks. There is no randomness: the same chapter, loadout, difficulty and drags give the same run.

This split makes a clean retry simple. `Main` drops the old `Encounter` and creates a new one, so no timer, shot or touch can survive. It also lets tests play a full stage without a screen. Don't use `SceneTreeTimer`, tweens or animation callbacks for rules, because they would outlive that boundary.

**T17.** A fighter only supplies a firing pattern. `Encounter` never asks which craft it is, so damage, waves, boss, endings and the shared solid hull capsule have no per-fighter branches. Hull points and top speed are numbers it reads once from the `Fighter`. The selected gun mode picks a row of the same data. It never changes hull, hit area, spawns, enemy health or attack timing. Its hit events say which shots of a volley landed. The view uses that for the sparks in R44, and debug builds count it.

Overlaps are circle, capsule and rectangle checks inside `step`, not `Area2D` signals. The rules need every hit from one tick resolved together. The fighter, enemy bodies and enemy shots are swept over relative motion from their previous positions, so a fast drag cannot skip a threat. Friendly shots move at most 10 units a tick, less than the smallest target, so they can't skip through one.

## States

**T5.** Load records before hangar input. Entering campaign CLEAR once commits a valid clear (T32). The table describes Campaign. T36 extends it for Arcade.

### Screen, owned by `Main`

| State | Leaves when | Goes to |
| --- | --- | --- |
| `FIGHTER`, the hangar, where the app opens | Choose / any selector | `MAP` / stays, changing the craft, its gun mode or the difficulty |
| `MAP` | Step through chapters / Launch / Back / Log or sector pin | `MAP` with a new briefing / `LAUNCH` for an open chapter / `FIGHTER` / Field Log overlay |
| `LAUNCH` | Drop animation ends (2.0 s, tentative) | `PLAYING`, clock at 0:00 |
| `PLAYING` | Outcome is won / lost | `VICTORY` / `LOST` |
| `VICTORY` | Convoy sequence ends (7 s, tentative) | `CLEAR` |
| `LOST` | Retry / Map, enabled after 0.8 s (tentative) | `PLAYING` with a new encounter / `MAP` |
| `CLEAR` | Next chapter / Replay / Map | `MAP` on the next chapter when one exists / `PLAYING` with a fresh encounter on this chapter / `MAP` |

Pause applies during `LAUNCH`, `PLAYING`, `VICTORY` and lap cards. While it is set, neither the encounter nor the launch and victory animations advance.

`MAP` owns a Field Log overlay with `log_open`, `log_tab` (0 Route, 1 Craft, 2 Threats), `log_sector` (0 to 3) and `log_threat`, a `StringName` that defaults to `&"foe_scout"`. Tab changes keep the selected threat. Only the tabs, portraits and Close accept touches while the overlay is open. Close or Android Back returns to the map and resets the selection.

- [`NOTIFICATION_APPLICATION_PAUSED` and `NOTIFICATION_APPLICATION_FOCUS_OUT`](https://docs.godotengine.org/en/stable/classes/class_node.html) set pause. They can both arrive, so setting it twice is harmless. Returning to the app never clears it. Only the Resume button does. On Android, Godot sends neither when the notification shade or a system dialog covers the game, so `Main` also reads the activity's window focus before each tick.
- Turn off `quit_on_go_back`. Back pauses in a pausable state. On `MAP` it returns to `FIGHTER`. On results it returns to Map or Arcade. On pause it must never silently end a run. Back dismisses a confirmation before any underlying action. On `FIGHTER` it leaves the app.
- `Main` creates the encounter when Launch, Retry or Replay is tapped, using the chosen fighter and its selected gun mode. During `LAUNCH` it isn't stepped, so the clock stays at 0:00.
- Choose, Launch, Retry, Next Chapter, Replay and Map act once. The state changes on the first tap, so a second tap finds nothing to do.
- On `MAP` with the Field Log open, Back closes the log instead of leaving the map. Log actions are ignored on every other screen.
- Debug-only flags and keys stay gated behind `OS.is_debug_build()`. The debug boss route starts in the selected chapter’s last sector with the chosen mode.

**T15.** Loadout and navigation live in `Main`. Earned progress lives in `Progress`. Every launch creates new combat state.

- A cold start selects Rail Sweeper, Twin, Normal and the highest open chapter. A missing save opens only Launch Rail. Each fighter keeps its own gun selection.
- A clear opens at most the next chapter. Replaying an earlier one cannot reduce the highest unlock. The map and the launch handler both respect the lock. Changing the loadout keeps the player’s progress.
- Retry and Replay rebuild the same chapter from the run’s difficulty. Both keep the fighter and mode and start at rank 1 with full hull. Stored session choices never change combat tuning. T32 owns campaign records and T38 owns Arcade records.
- The hangar draws the selected gun from the same `Fighter` data the fight uses, including the selected mode, so the preview can't disagree with the game. It plays no shot sounds. [T10](#art-and-depth) says how it looks.

### Fight, owned by `Encounter`

**T6.** The approach and calm are common to all chapters. The table below follows Launch Rail through Deadbolt. In the other chapters a separate boss fight follows the calm (T31).

| Phase | Starts | Ends | Taking damage |
| --- | --- | --- | --- |
| `APPROACH` | 0:00 | 1:50 | Wave enemies |
| `CALM` | 1:50. Remove enemies, shots and cells, cancel attacks | 2:00 | Nothing |
| `CLAMPS` | 2:00 | Either clamp reaches zero | Both clamps |
| `TILT` | Clamp breaks. Cancel beams, remove shots | 1.0 s | Nothing |
| `DRIVE` | Tilt ends | Drive reaches zero | Drive, only while open |

`DRIVE` repeats warning, wall, parting, open. The wall step ends when its last shot leaves the arena. During parting the plates start to move, but the drive still takes no damage. Outcome is `RUNNING`, `WON` or `LOST`. Once it leaves `RUNNING`, `step` does nothing.

## One tick, in order

**T7.** Every tick resolves in this order. All fighters use a vertical capsule. Its two circles each have a radius of 15 units (`hit_radius`). The lower circle sits on the bright core and the upper one sits 14 units above it (`nose_offset`). At most one hull hit applies per tick, including a two-point shell.

1. Advance the clock, change phase if due and spawn what is due.
2. Record `prev_ship`, apply T34 to active steering, limit the length of the drag to the craft's top speed ([T25](#fighters-difficulty-and-the-hangar)), move the fighter by it, then clamp it to the flight area. Discard the excess so reversing responds at once. The swept path is `prev_ship` to the clamped `ship`.
3. Fire if due and firing is enabled. Suppressed volleys are skipped without shifting the schedule. Forward shots follow the selected mode's table and interval. Diagonal shots fire on the shared 12-tick cycle once rank is at least 2. If both are due, they form one volley and one event. Shots in a volley are separate and can hit different targets. A cell collected on this tick changes the next shot, not this one.
4. Record `prev_position` on existing enemy shots, enemies and shots; move everything and advance attack timers. Newly spawned enemies, newly fired sentry shots and newly fired tower shots start with `prev_position = position` (never a sweep from the origin); wall shots start at `(x, 150)` and sweep from there. At flash end each sentry fires its locked directions from its actual muzzle points (`(0, +22)` or twin `(-12, +21)` and `(+12, +21)`). A twin-arc sentry fires both shots in one tick. Anchored towers scroll every tick and emit `turret_charge` on their charge-start tick from their current rotated muzzles with locked `aim_angle` and directions. A Siege Tower fires its shell at charge end. A Rail Turret fires its first barrel at charge end and the other two 10 and 20 ticks later. Every round leaves its barrel's current muzzle point at that same locked aim. Batteries and clamps lock their emitter muzzle on warning start; a carriage battery holds x through warning and strike. In later chapters, the boss moves before testing shots against cover. A shot that strikes a wreck, falling block or mast stops there. Hitting a loose block applies lift.
5. Find overlaps over the relative motion from `prev_position` to the final position against the fighter's solid hull capsule: hull segment from `ship` to `ship + (0, -nose_offset)` with radius `hit_radius`. Friendly hits use each target's full rectangle, front-most first by target y. A Slug skips a target it already hit. Beams use the stripe's `width` (40 battery, 48 clamp) from its emitter muzzle to the arena bottom, clipped by cover. Shear’s beam uses the same visible rectangles. Enemy shots use their own radius. Bodies use each enemy rectangle; asteroids and towers share the same body sweep. This is a swept check, so a fast drag cannot tunnel through a shot, body, active beam or wall row; clamp the fighter before sweeping.
6. Apply damage to targets, then at most one hull hit to the fighter if it isn't immune. Every hazard on the tick is considered: shots, continuous body contacts, live gate arcs, striking harmful beams and chapter hazards. Their damages are 1 except the Siege Tower's `heavy_shell` shot, which is 2. On a non-immune tick apply only the single highest damage (clamp 1..2, never a sum) to hull, clamped at zero, and set 60 ticks of immunity. Ties keep the earlier hazard in shot, body, beam, chapter hazard order. Capture the winning source in `last_damage_source` only when damage applies. Resolve its name and countermeasure from authored keys. All non-passing shots that overlapped are removed. `hull_hit` carries `hull`, `cause` (the shot `kind`, `body`, `gate` or `stripe`), `at`, `damage`, optional `enemy_id` for body contact, and on a lethal hit `lethal_stripe` or `lethal_shot` so the loss frame cleanly identifies its cause. During immunity overlapping shots pass (`passing = true`), bodies stay in contact and beams are ignored, each with a small local immune reaction; no hull is lost, and a beam that hit this strike is marked so the following immune tick shows no block. Enemy body contact counts once per continuous ram until separation, including a contact that began under immunity; a fresh contact outside immunity hurts again. Contact with a destroyed enemy never hurts.
7. Destroyed skiffs drop their cell, moved inside x 28 to 332 if needed. Destroyed batteries cancel their emitter beam, and destroyed sentries cancel any shots they haven't fired, including both twin-arc shots. Destroyed towers cancel their charge and every round they haven't fired. A round released on the same tick still flies. A destroyed Large Asteroid splits into two Small Asteroids at `position + (-14, 0)` and `position + (+14, 0)` with x clamped to 20..340, `prev_position = position` (no origin sweep) and drift `(parent.vx - 38, max(parent.vy + 45, 110))` and `(parent.vx + 38, max(parent.vy + 45, 110))`. It emits `asteroid_split`; fragments are live from the next tick's step 4 movement. A Large Asteroid removed by CALM at 1:50 never splits.
8. Resolve pickups before any Magpie can take the same cell. Defeating a carrier returns its cell to play. Collected cells are removed and raise rank. The new pattern starts with the next shot.
9. Decide the outcome. Breaking the drive or either later boss’s core wins even on a tick that spends the last hull point. Otherwise zero hull loses. A terminal outcome blocks all later steps, so no phantom hit occurs.
10. Remove anything that has left the arena. On a loss, keep the colliding enemy that caused it visible for the hold. The lethal beam or shot is held through the `hull_hit` effect reference and clears on Retry/Replay.

A battery destroyed on the tick its strike lands doesn't undo that hit. The strike is gone on the next tick. Contact and immunity state reset on a fresh `Encounter`, so Retry and Replay carry no leftover.

## Input

**T8.** One finger or the arrow keys steer. Wells can modify active steering only.

- Main combines held arrow directions, normalizes diagonals and passes one tick of movement at fighter speed to the same step as dragging. A tap between ticks moves once. A steering finger takes priority. Pause, focus loss and encounter changes discard held directions.
- Space toggles continuous fire during launch or play. Attacks start enabled. The HUD shows OFF while stopped. A new steering touch restores automatic fire.
- Keyboard focus follows the active menu’s controls, skips unavailable actions and defaults to Cancel on confirmations. Arrow keys navigate, Enter and Space activate, and Esc returns or pauses. P also pauses or resumes. Ignore key repeat. The hangar guide offers reduced menu motion.

- `Main` remembers the index of the first finger down and ignores the rest. It adds up that finger's [`InputEventScreenDrag.relative`](https://docs.godotengine.org/en/stable/classes/class_inputeventscreendrag.html), which is already in viewport units, and passes the sum to the next `step`.
- Lift, pause and any new encounter forget the finger and the unused drag. If a second finger is still down, it doesn't take over. The player touches again.
- A thumb that lands during the launch drop steers from 0:00 without lifting, because its encounter already exists. Drag made before 0:00 is discarded. The touch that pressed Launch, Retry or Replay never steers.
- A touch that starts on Pause never steers. Check this by position, because the button consumes an emulated mouse event and not the touch itself.
- Drag gain is 1.0†, because R1 moves the fighter by the distance dragged. Top speed limits it. T34 is the only exception to exact displacement. The part of a swipe past the limit is dropped in the same tick and never replayed later. Start with no smoothing (tentative) and add some only if a thumb on a real phone shows a problem.
- Turn on `agile_event_flushing` (Android). Leave physics interpolation off for the fighter, since it delays movement. Use it for other objects only if a 120 Hz phone shows shaking.

## Starting values

**T9.** Tuning values live in the `LaunchRail` resource and match this section, which describes Normal. [T25](#fighters-difficulty-and-the-hangar) lists what Easy and Hard change. Every number here is **tentative** unless marked †. Earlier research notes disagree on some of them. This section replaces those notes.

The order of the waves, the enemy roles in each, the number of sentries (seven on Normal), batteries (two) and skiffs (two), the subtype variants, and the 1:50 and 2:00 marks are fixed. Scout counts, subtype placement, entry times, attack times and positions are tentative, within [T16](#enemy-behavior).

| Player | Value |
| --- | --- |
| Start position; flight area | (180, 520); x 28 to 332, y 220 to 570 |
| Hit radius; nose offset; hull; immunity | 15 units solid hull; 14 units nose extension above the core; Latch 5, Rail Sweeper 4, Viper 3; 60 ticks† |
| Top speed, 100% | 600 units/s, 10 a tick. Latch 510, Rail Sweeper 600, Viper 720 |
| Forward fire interval | 12 ticks for Spear and Twin, 18 for Slug, 6 for Rapid, 15 for Spread. Burst fires on ticks 0, 3, 6 and 9 of every 24 |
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
| Viper, Burst | One at x 0, 1 damage, four times a burst | Two at x −5 and +5, 1 damage each, four times a burst | 0, then 0 and 1 |
| Viper, Spread | x 0, 2 damage straight up; x −6 and +6, 1 damage each, 9° outward | The center becomes two at x −4 and +4, 2 damage each | 0 center, 1 left, 2 right |

Forward damage per volley is 2 at ranks 1 and 2 and 4 at rank 3 for Spear and Twin. It is 3 then 6 for Slug, 1 then 2 for Rapid, and 4 then 8 for a whole Burst. Those five modes land 10 damage a second at ranks 1 and 2 and 20 at rank 3. Spread lands 8 then 16 with its center alone, and 16 then 24 with the sides on target too. The sides reach a clamp from about 170 units below it and spread past it from farther away. Spear and Twin keep the original tables. Rapid alternates side each forward volley. Its first volley uses the left side, and parity resets on every new encounter. x is measured from the fighter's center. The offsets are tentative.

| Target | Hit box | Health | Spear | Slug | Twin, both | Twin, one | Rapid, both sides |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Scout | 28×28 | 3 | Within 14, 0.4 s | Within 14, 0.2 s | Within 2, 0.4 s | Within 26, 0.6 s | Within 4, 0.4 s |
| Skiff | 48×48 | 8 | Within 24, 0.8 s | Within 24, 0.8 s | Within 12, 0.8 s | Within 36, 1.6 s | Within 14, 0.9 s |
| Sentry | 36×36 | 10 | Within 18, 1.0 s | Within 18, 1.1 s | Within 6, 1.0 s | Within 30, 2.0 s | Within 8, 1.1 s |
| Twin-arc sentry | 36×36 | 14 | Within 18, 1.4 s | Within 18, 1.4 s | Within 6, 1.4 s | Within 30, 2.8 s | Within 8, 1.5 s |
| Battery | 40×40 | 22 | Within 20, 2.2 s | Within 20, 2.3 s | Within 8, 2.2 s | Within 32, 4.4 s | Within 10, 2.3 s |
| Clamp, each | 64×80 | 160 | Within 32, 16 s | Within 32, 16.1 s | Within 20, 16 s | Within 44, 32 s | Within 22, 16.1 s |
| Drive, open time | 72×56 | 90 | Within 36, 9 s | Within 36, 8.9 s | Within 24, 9 s | Within 48, 18 s | Within 26, 9.1 s |

Every target's hit box is a full rectangle, listed as width × height, and a friendly shot counts as a point at its center. Don't shrink a box to flatter the art. The table gives the straight-ahead hit window at rank 1. The Slug launch correction in T22 can land shots from farther off center on the approach. "Within" is how far the fighter's center can be from the target's. Rapid only keeps both sides on target inside its narrow "within" window. Outside it, one side hits at half the forward rate, like Twin with one barrel. Rank 3 doubles forward damage in every mode. A scout much narrower than 28 would slip between the Twin barrels. That gives each gun its own aiming window.

Scout health is 3, not 4, on purpose. Spear needs two volleys and Twin's single barrel needs three hits instead of four. Slug breaks a scout in one hit. At 4 health Twin would match or trail every other mode against a scout.

| Gun and obstacle tuning (`LaunchRail`) | Value |
| --- | --- |
| `battery_beam_width`, `clamp_beam_width` | 40.0, 48.0 |
| `rail_speed` | 40.0 units/s (2/3 unit per tick) |
| Rail Turret: `rail_turret_health`, `rail_turret_size`, `rail_turret_charge_ticks`, `rail_turret_burst_gap_ticks` | 18, 38×38, 42 ticks, 10 ticks |
| Rail Turret: `rail_turret_shot_speed`, `rail_turret_spread_deg`, `rail_turret_aim_limit_deg`, `turret_aim_snap_deg` | 210.0, 15.0°, 60.0°, 5.0° |
| Rail Turret offsets `rail_turret_barrel_offsets` | (−10, 16), (0, 18), (10, 16) |
| Siege Tower: `siege_health`, `siege_size`, `siege_charge_ticks` | 32, 48×48, 78 ticks |
| Siege Tower: `siege_shot_speed`, `siege_aim_limit_deg`, `heavy_shell_radius`, `heavy_shell_damage` | 180.0, 25.0°, 9.0, 2 |
| Siege offset `siege_barrel_offsets` | (0, 22) |
| Sentry health `sentry_health`; twin `twin_sentry_health` | 10; 14 |
| Sentry muzzle `sentry_muzzle_offset`; twin `twin_muzzle_offsets` | (0, 22); (−12, 21), (12, 21) |
| Small Asteroid: `small_asteroid_health`, `small_asteroid_size` | 3, 24×24 |
| Large Asteroid: `large_asteroid_health`, `large_asteroid_size` | 10, 48×44 |
| Split: `asteroid_split_dx`, `asteroid_split_dvx`, `asteroid_split_dvy_add`, `asteroid_split_min_vy` | 14.0, 38.0, 45.0, 110.0 |
| Split x bounds `asteroid_split_x_min`, `asteroid_split_x_max` | 20.0, 340.0 |

**Sentry.** Locks aim at the start of a 0.6 s flash, then fires one shot at 240 units/s. The standard muzzle is `enemy.position + (0, +22)`; the lock direction is `normalize(ship - muzzle)` at flash start and never recomputed. The shot spawns at that muzzle with `prev_position = position`. It has a 5-unit radius against the fighter's solid hull capsule, so its center must be strictly under 20 units from the capsule to hit; 20 or more is a safe cosmetic graze. A twin-arc sentry has muzzles `(-12, +21)` and `(+12, +21)` and alternates two volleys, each with its own flash and a fresh lock. Its first, third and later odd flashes are a **pinch**: each barrel stores the direction from its own muzzle to the ship, clamped to 70° from straight down. Its even flashes are a **spread**: it locks its base angle from `enemy.position` to the ship within 70° of straight down, then stores two directions 14° either side of that base (left muzzle uses base −14°, right muzzle base +14°). Each shot spawns at its own muzzle. One muzzle lights on a standard sentry and two on a twin during the 0.6 s flash. Show no projected trajectory. Both twin shots leave at the end with the same speed and radius. Both locked directions always have a downward component. `enemy_muzzles(enemy)` is the single source for these points; `sentry_flash` and `sentry_fired` carry `muzzles` and `directions` with `at` equal to the first muzzle.

**Enemy bodies.** Every living enemy body is solid. Its rectangle (`size`, centered on `position`) swept against the fighter's capsule over relative motion costs one hull point on contact, once per continuous ram until separation. Ramming never damages the enemy. A body destroyed by friendly fire on that tick cannot hurt the fighter that tick. A contact that begins while immune is marked as already used and does not hurt later in the same contact. Towers and asteroids share this rule.

**Emitter beams, batteries and clamps.** [T19](#emitter-warnings-and-beams) says how they are drawn. There are no lane slots and no ship-side lane picking. A battery's muzzle is `enemy_muzzles(enemy)[0] = enemy.position + (0, size.y / 2)`; its warning locks that emitter point, charges locally for one second, then if still alive strikes for 15 ticks as a solid vertical beam from `top = muzzle.y` to the arena bottom at `center_x = muzzle.x` with `width = battery_beam_width = 40.0`. A carriage battery glides along its `rail_xs`, locks its current x on the warning tick for warning + strike (`rail_lock_until = start + 75`), charges and fires at that same locked muzzle, then resumes gliding. A clamp's muzzle is `clamp_muzzle(index)`: left `(90, 140)`, right `(270, 140)`; its beam uses `clamp_beam_width = 48.0` from that muzzle. `LaneStripe.width` stores the fitted width and drives both the drawn beam and the swept hit test. A beam hits when the fighter's solid hull overlaps it: horizontal distance from `center_x` is strictly under `width / 2 + hit_radius` (35 units for battery, 39 for clamp) over the swept path. A battery or clamp destroyed mid-warning cancels its stripe; a battery destroyed on the strike tick does not undo that tick's hit. Deadbolt then rests 120 ticks†. The harmless CALM previews use the same clamp muzzles at `(90, 140)` and `(270, 140)` and width 48 with `harmful = false`.

**Anchored towers.** Both tower kinds use `kind = &"turret"`, scroll straight down at `rail_speed = 40.0` units/s (2/3 unit per tick) with `move = &"rail_anchor"`, and keep their x. `variant = &""` is the Rail Turret: 18 health, 38×38, `rail_turret_charge_ticks = 42` (0.7 s), three barrels at offsets `(-10, 16)`, `(0, 18)`, `(10, 16)`, shot speed 210 units/s, 15° spread, a sweep of one round every `rail_turret_burst_gap_ticks = 10`, aim limit ±60°, shot `kind = &"turret"`, damage 1. `variant = &"siege_tower"` is the Siege Tower: 32 health, 48×48, `siege_charge_ticks = 78` (1.3 s), one bore at `(0, 22)`, shot speed 180 units/s, aim limit ±25°, `kind = &"heavy_shell"`, radius `heavy_shell_radius = 9.0`, damage `heavy_shell_damage = 2`. During the last 36 ticks before charging, the head turns toward the fighter by one frame every two ticks. On its warning tick a tower computes the desired angle `atan2(ship.x - position.x, ship.y - position.y)` (radians relative to straight down, positive to the right), snaps to the nearest multiple of `turret_aim_snap_deg = 5.0` degrees, clamps it to the variant limit, and stores it in `enemy.aim_angle`. It stores `lock_directions` for its barrels: rail turret at `aim_angle + (-15°, 0°, +15°)` (one per offset) and siege tower at `[aim_angle]`; `lock_direction` holds the base direction. While charging, `enemy.charging = true` and `charge_start_tick` is set. `enemy_muzzles(enemy)` rotates each variant's offsets by `-aim_angle` (`offset.rotated(-aim_angle)`), rounds the rotated offset to pixels with `Vector2.round()`, and adds it to the tower's current `position`. Charge glow, `turret_charge`, fired shots and `turret_fired` all use those live points at the current moving position: the tower keeps scrolling during charge and fire while its `aim_angle` and directions stay locked. At charge end `burst_left` becomes the number of barrels and the first one fires. `burst_tick` holds the tick of the next round. `unfired_barrels(enemy)` is the only source of the order: from the right barrel to the left when the turret is right of x 180, otherwise left to right, so the sweep always runs from the arena's side toward its center. Each round spawns at its barrel's live muzzle with `prev_position = position`, velocity `lock_directions[barrel] * speed`, its radius and damage. The head neither turns nor starts a new charge until the last round is out. Destroying a tower mid-charge or mid-sweep cancels every round it hasn't fired. `turret_charge` carries `enemy_id`, `kind`, `variant`, `at` (first muzzle), all `muzzles` and `directions`, `fires_tick` for the first round and `charge_ticks`. `turret_fired` is sent once per round with one muzzle and one direction, `count` 1, `damage`, `index` (its place in the sweep) and `barrel`.

**Drift asteroids.** `kind = &"asteroid"`, `variant = &"small"` (3 health, 24×24) or `&"large"` (10 health, 48×44), `move = &"drift"`. Spawn entries carry `vx` and `vy` in units/s; position is `entry + Vector2(vx, vy) * move_ticks / 60` with no steering. They never attack and never count as armed. A Large Asteroid shows cracked art at `health * 2 <= max_health`; on friendly destruction it splits into two Small Asteroids as T7 step 7 describes. Asteroids leave when their center leaves the arena. Friendly shots pick the front-most overlapping target by `position.y` as before, so asteroids share normal target priority.

**Deadbolt's parts.** Clamps are centered at (90, 100) and (270, 100), the drive at (180, 110). Clamp muzzles are at (90, 140) and (270, 140). With the 48-wide beams, the left clamp's dangerous corridor is horizontal distance under 39 from x 90: x 52..128. Escape is x ≤ 51 or x ≥ 129 inside the flight area [28, 332]; the right clamp mirrors it at x ≤ 231 or x ≥ 309 around x 270. A swept drag across an active beam still hits. A Rail Sweeper landing one barrel can sit at x 46 (right barrel at 58 hits the left clamp [58, 122]) or x 314 (left barrel at 302 hits the right clamp [238, 302]), both outside the beam corridor.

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

Times are when things enter. An enemy that isn't destroyed leaves at the time shown. A scout **drops** straight down at the x given, or **crosses** between x 20 and x 340 at 80 units/s while it descends. Either takes 4 seconds from top to bottom. A weave scout enters at x and moves side to side 40 units either side of it, one full swing every 90 ticks, while dropping at 160 units/s. A bulwark drops at 60 units/s. Towers enter above the top edge at y −19 (Rail Turret) or y −24 (Siege Tower) at x and scroll down at 40 units/s with `move = &"rail_anchor"`. Asteroids enter at (x, y) with `move = &"drift"` and their `vx`, `vy` in units/s. Variant rules are in [T21](#enemy-subtypes). W1, W2, the skiff and W4's two drops keep their original timing. A flank uses the committed path in T21.

| Wave | Entries |
| --- | --- |
| W1 | 0:00 two scouts cross, one from each side · 0:02.5 sentry x 230, flash 0:05, leaves 0:08.5 · 0:03.5 scout crosses from the right · 0:05 scout crosses from the left |
| W2 | 0:09.5 sentry x 130, flash 0:12, leaves 0:15.5 · scouts drop 0:12.5 x 80, 0:13.3 x 110, 0:14.1 x 80 |
| W3 | 0:20 skiff crosses from the left edge to the right at y 160, 40 units/s, gone by 0:30.2 · flanks at ticks 1370 (x 244) and 1590 (x 116) |
| W4 | 0:30 and 0:33 scout pairs drop at x 95 and 265 · 0:30 sentry x 332 flashes 0:32.5, fires 0:33.1 and leaves tick 2099 · 0:35 Rail Turret x 292, y −19, charges 0:36.5, 0:39 and 0:41.25 · 0:41 flanks x 116 and 244 split around a twin-arc sentry x 180, which flashes 0:42.6, 0:44.4 and 0:46.25, leaves 0:47.2 · 0:41.5 weave scouts drop x 95 and 265 · 0:45.5 Large Asteroid x 105, y −22, drift (14, 72) · 0:49 Small Asteroid x 265, y −12, drift (−26, 125) |
| W5 | 0:52 bulwark drops x 180 · 0:53.2 fixed battery x 180, y 130, warnings 0:54.4, 0:56.7, 0:58.9, 1:01.2 and 1:03.2, leaves 1:04.5 · 0:57.5 Small Asteroid x 295, y −12, drift (−28, 120) · 0:59.5 scout drops x 120 · 1:02 weave scout drops x 265 |
| W6 | 1:05 left Rail Turret x 68, y −19, charges 1:06.5, 1:09.4 and 1:12.3 · 1:05 carriage battery x 300, y 130, `rail_xs` 240, 180, 120, 180, 235, warnings 1:07.8, 1:10.75, 1:13.7, 1:16 and 1:18.2, leaves 1:19.5 · 1:06.5 scout drops x 180 · 1:10.5 Large Asteroid x 180, y −22, drift (8, 70) · 1:12 scout crosses from the right · 1:14 weave scout drops x 200 · tick 4630 scout flanks from x 244 |
| W7 | 1:20 bulwark drops x 120 · 1:21 escort skiff enters at the top, x 300, straight down at 85 units/s, pauses 60 ticks at y 221.1 then continues, gone 1:30.1 · 1:21.5 twin-arc sentry x 120, flashes 1:23, 1:24.8, 1:26.7 and 1:28.5, leaves 1:30.5 · 1:28.5 Small Asteroid x 185, y −12, drift (20, 125) · 1:30 scout drops at x 30 and another crosses from the right · 1:30.5 twin-arc sentry x 30, flashes 1:32, 1:33.75 and 1:35.4, leaves 1:36.7 · 1:32 (tick 5520) Small Asteroid x 110, y −12, drift (24, 120), leaves before W8 |
| W8 | 1:38 Siege Tower x 136, y −24, charges 1:39.3, 1:41.8, 1:44.3 and 1:46.8 · 1:38.4 bulwark drops x 156, which leaves x 112 to 132 of the tower open · 1:39.4 twin-arc sentry x 260, flashes 1:40.9, 1:43.4, 1:45.9 and 1:48.4, leaves 1:49.3 · 1:39.5 scout crosses from the left · 1:41.5 Large Asteroid x 205, y −22, drift (−14, 72) · 1:46 weave scout drops x 265 |
| W9 | 1:50 clear the arena including asteroids and fragments · 1:53 clamps close · 1:55 left `(90, 140)` and 1:57 right `(270, 140)` harmless local clamp previews |

| Attack | Warning ticks on Normal |
| --- | --- |
| Sentry | 300, 720, 1950 |
| Twin-arc sentry | 2555, 2665, 2775, 4980, 5090, 5200, 5310, 5520, 5625, 5725, 6055, 6205, 6355, 6505 |
| Tower | 2190, 2340, 2475, 3990, 4165, 4340, 5960, 6110, 6260, 6410 |
| Battery | 3265, 3400, 3535, 3670, 3790, 4070, 4245, 4420, 4560, 4690 |

Total: 51 scheduled enemies. By base kind: 30 scout-role, 7 sentry-role, 2 battery-role, 2 skiff-role, 3 turret-role and 7 asteroid-role. By subtype: 22 plain scouts (five flank passes), 5 weave scouts, 3 bulwarks, 3 sentries, 4 twin-arc sentries, 1 battery, 1 carriage battery, 1 skiff, 1 escort skiff, 2 Rail Turrets, 1 Siege Tower, 4 Small Asteroids and 3 Large Asteroids. Sentries hover at y 150 and batteries sit at y 130; Large Asteroid destruction adds two Small fragments not in the spawn count.

**Two timings carry the opening.** Recheck both on paper before changing them.

- **W2 shows how the guns differ.** Its scouts fall 30 units apart. A Rail Sweeper anywhere from x 84 to 106 hits all three without moving, and unless it sits within a unit or so of the middle it can sidestep the sentry's shot without leaving that range. Latch has to swing, because no single position reaches both columns. Bring the columns within 28 units and Latch can park too. Spread them past 52 and the Sweeper can't.
- **W4's first pair shows the upgrade.** A pilot who starts firing at the skiff at about 0:21 to 0:22 from y 520 catches the cell at about 0:25. These scouts arrive five seconds later. Much later than that and the player has a new gun with nothing to shoot. From the starting position, the side shots reach both scouts at about 0:32 in either fighter.

## Enemy behavior

**T16.** Every wave on every difficulty stays inside these limits, whatever playtests change.

- At most six scheduled enemies on screen, two of them armed (including new gun or winch types). A Large Asteroid split replaces one body with two Small fragments; even then active bodies stay within eight, and the real Stage 1 schedule peaks at six total (W4 at tick 2490 and W7 at tick 5400).
- One warning at a time. A warning is a sentry flash, a harmful battery/clamp stripe, or a tower charge. The next warning starts at least 0.25 s (15 ticks) after the previous warning, the strike that follows it or the last round of its sweep.
- A plain sentry flashes no sooner than 2.5 s (150 ticks) after it enters, and a twin-arc no sooner than 1.5 s (90 ticks). Both settle in 1.0 s. A battery settles in 1.0 s and doesn't warn before that. A tower settles at least 1.0 s before its first charge (90 ticks in W4 and W6, 80 in W8), and its charge-start muzzle points are on screen, inside the arena and clear of the HUD band and Pause button. No attack originates offscreen or under the HUD.
- An enemy enters from an edge and can be hit once its center is inside the arena.
- Scouts, skiffs, asteroids and their variants never attack. A twin-arc flash counts as one warning; a tower charge and its sweep count as one attack window; a battery warning and its strike count as one attack window.
- Only the selected chapter and difficulty determine a wave’s schedule and tuning. The player’s fighter, gun and rank never change it.

This budget is for Launch Rail on Normal and is worked out from the spawn list and health table. Update it when they change.

| Wave | Length | Scouts, sentries, batteries, skiffs, turrets, asteroids | Total health | Share of rank 1 fire needed | Most scheduled on screen | Warned attacks |
| --- | --- | --- | --- | --- | --- | --- |
| W1 | 9 s | 4, 1, 0, 0, 0, 0 | 22 | 24% | 4 | 1 shot |
| W2 | 11 s | 3, 1, 0, 0, 0, 0 | 19 | 17% | 4 | 1 shot |
| W3 | 10 s | 2, 0, 0, 1, 0, 0 | 14 | 14% | 2 | None |
| W4 | 22 s | 8, 2, 0, 0, 1, 2 | 79 | 36% | 6 | 1 shot, 3 sweeps, 3 twin volleys |
| W5 | 13 s | 3, 0, 1, 0, 0, 1 | 43 | 33% | 5 | 5 beams |
| W6 | 15 s | 4, 0, 1, 0, 1, 1 | 62 | 41% | 5 | 3 sweeps, 5 beams |
| W7 | 18 s | 3, 2, 0, 1, 0, 2 | 60 | 33% | 6 | 7 twin volleys |
| W8 | 12 s | 3, 1, 0, 0, 1, 1 | 74 | 62% | 5 | 4 heavy shells, 4 twin volleys |
| W1 to W8 | 110 s | 30, 7, 2, 2, 3, 7 | 373 | 34% | 6 | 4 heavy shells, 6 sweeps, 10 beams, 17 sentry flashes (37 warnings) |

"Share of rank 1 fire needed" is the wave's health divided by 10 damage a second over its length. If 60% of shots land, clearing all of W8 would take 103% of the time available, so a rank 1 pilot chooses a target and survives the rest. The last two columns assume nothing is destroyed. An untouched W3 skiff is still leaving for the first 0.2 seconds of W4. Pressure builds from W4 and peaks in W8, with rests in W3 and W9. W4 reaches six when both weavers join the turret, twin and flanks. Both flanks leave before the rocks enter. W7 reaches six on screen at tick 5400, when the two closing scouts join the bulwark, the escort, the first twin-arc and a Small Asteroid. W5, W6 and W8 reach five, and a split replaces its Large Asteroid with two Small fragments (net +1). No Large Asteroid is present in W7, so the real peak stays six; synthetic cases may reach eight.

## Art and depth

**T10.** Art never changes the rules.

- Every sprite is original pixel art, drawn by hand in 2D. The game contains no 3D scene, model, camera or live light. Don't trace, import or generate art from another game or a reference video. Rendering sprites from an offline 3D model would need Naufaldi's agreement first.
- Draw at one art pixel per unit. Don't rotate, flip or scale sprites at runtime. Draw the frames instead.
- Back to front: stars, distant structures, rail and parked transports, ship shadows and grounded tower shadows, active beams, enemies, explosions, friendly shots, the fighter, cells, enemy shots, HUD.
- Background layers scroll at 0.1, 0.4 and 1.0 of rail speed (tentative) and never affect the rules.
- Use the viewport clear color for empty space. Skip a covered star layer only while the opaque Launch Rail sky fills the view. Keep the stars behind the sky on tall displays. Tests check the sky's opacity and that trimmed truss and projectile frames retain all painted pixels.
- The five banks in `interceptors.png` follow the scout's lateral displacement. Its two other frames carry the standard and twin sockets. `breeches.png` has 19 poses in 10-degree steps. Each fighter has five banking frames. [T26](#motion) picks one from sideways speed. Each has separate lit-barrel art for each rank. Its shadow is the same silhouette at a fixed offset.
- Tell the fighters apart by outline, not color. Latch is short with a forked nose. The Sweeper is blunt with two barrels set apart. Viper is a narrow dart with a needle nose and forward-swept wings. All share the same bright center and solid-hull capsule.
- Approximate sizes in units: each fighter 56, scout 28, weave scout 28, bulwark 48×40, sentry 36, twin-arc sentry 36, battery 40, carriage battery 40, skiff 48, escort skiff 48, cell 24, enemy shot 10, heavy siege shell 18 (radius 9), clamp 64×80, drive 72×56, Rail Turret 38, Siege Tower 48, Small Asteroid 24, Large Asteroid 48×44 (tentative).
- `towers.png` has two rows of 25 five-degree angles. A Rail Turret sits on a steel outrigger and a Siege Tower sits on the track. Each casts a tight two-pixel contact shadow. `pylons.png` supplies the outriggers and burnt sockets that scroll away after a kill. `siege.png` holds the pulsing shell, overcharge rings and launch ports under the drive.
- Each asteroid size has 16 tumble frames and a second, cracked row for half health or less in `asteroids.png`. `shards.png` supplies the shatter bursts. `boss_marks.png` gives each boss target its own portrait in the Field Log. Record original sheets and sound cues in `game/CREDITS.md`.
- Each gun mode has its own ordnance row. Slug uses a heavy core, Rapid uses alternating pulse bolts, Burst uses short violet darts, Spread uses angled violet blades, and Spear and Twin keep the original thin shots. Muzzles use the offsets and flags in the `volley_fired` event.
- Keep one shared palette of about 32 colors. Record every image, sound and font in `game/CREDITS.md` with its creator, source and license.

Depth comes from four drawn cues, the same on every object:

| Cue | Rule |
| --- | --- |
| Light | From the upper left. Top faces are lightest, and lower and right edges are darkest. A banked or mirrored part is lit again by hand, because a flipped sprite would move the light |
| Thickness | Ships, clamps and rail parts show a dark side edge, 2 to 4 units wide (tentative), along the bottom and right when level |
| Shadow | One flat dark tone with hard edges, falling down and to the right. It matches the frame being shown and appears only on the rail and transports, not on empty space. A bigger offset means higher up: scouts 6 right and 8 down, fighters 8 and 12, Deadbolt's hull 12 and 18 (tentative). A closed clamp's shadow touches the rail, because the clamp does. Anchored Rail Turrets and Siege Towers sit on the rail: their shadow is a tight grounded contact shadow with no airborne offset |
| Banking | Both wings get narrower as the craft leans, and the rising side shows its hull edge. Leaning left turns the top toward the light, so it gets lighter. Leaning right makes it darker. The bright center stays in the same place in all five frames |

- Dither only large, dark scenery. Never dither ships, shots, cells or warnings. If it shimmers while scrolling on the phone, use flat tones.
- Scenery stays darker and lower in contrast than anything the player has to read. Lit windows and rail coils are the exceptions, and they stay small.
- **Hangar.** [T25](#fighters-difficulty-and-the-hangar) says how it looks. Its large craft is drawn frames at one art pixel per unit, like everything else.

### Emitter warnings and beams

**T19.** Enemy attacks warn at their own emitters only. No pre-strike lane fill, outline, hatching, chevron, safe-lane band, bracket, connector, arrow, pip or gap marker is drawn. The single source for each origin is `Encounter.enemy_muzzles(enemy)` / `Encounter.clamp_muzzle(index)`; the renderer uses those same points and `LaneStripe.width` for every charge light, shot, flash, beam rectangle and collision.

| Part | What it shows | Drawing |
| --- | --- | --- |
| Local charge | Warning before a battery, clamp or drive fires | A small bright cross glow with a dark backing at the emitter muzzle or housing, growing steadily with elapsed warning ticks; battery charge at `enemy_muzzles(enemy)[0]`, clamp charge at `clamp_muzzle(index)`, drive charge on its housing; the emitter's charge sprite frames stay; no lane or path is previewed |
| Active beam | It hurts now | Only during the 15 strike ticks, a solid high-contrast beam fills `Rect2(stripe.center_x - stripe.width/2, stripe.top, stripe.width, arena_bottom - stripe.top)` with a dark edge for grayscale contrast, then disappears. Width is 40 for batteries and 48 for clamps; top is the emitter muzzle (y 150 battery, y 140 clamp) |
| Harmless preview | Calm rehearsal at 1:55 and 1:57 | Local clamp charge glow and local discharge glint at `(90, 140)` and `(270, 140)` only; no beam is drawn |
| Sentry / twin-arc | Warning | Local muzzle light(s) at the actual muzzle(s): `(0, +22)` or `(-12, +21)` and `(+12, +21)`; one or two dark-edged lights, no trajectory line. The breech turns behind the fixed socket. Four heat steps use at most two 9x9 local shader draws. The projectile keeps the exact unrounded bearing. Kick the metal back two pixels on release, then one, and settle on tick seven. Reacquire through tick 20. Hits brighten the struck hull for four ticks |
| Rail Turret / Siege Tower | Charge and fire | Pick the frame from `enemy.aim_angle`. A flash on each of the three barrels or a ring and glow on the heavy bore grows over `enemy.charge_total` ticks. During a sweep, the barrels in `unfired_barrels(enemy)` stay fully lit and each goes out as it fires. Anchor the lights to `enemy_muzzles(enemy)` as the gun travels. No projected paths or fan cones |
| Asteroid | Damaged | Both sizes show cracks when `health * 2 <= max_health`. Only a large rock splits. A burst of chips marks the break |
| Heavy Siege Shell | In flight | Distinct larger dark-outlined crimson/white shell frame (radius 9), visibly larger and higher contrast than a standard 10-unit pellet in grayscale |
| Drive wall | Warning and falling wall | Local drive-housing charge glow during warning; then solid red pellets with their natural empty gap only, no band, brackets, chevrons or pip |

- Use elapsed encounter ticks divided by `stripe_warning_ticks` for a battery or clamp, the variant charge ticks for a tower, and `drive_warning_ticks` for the drive. It never runs on its own timer or animation, so a pause freezes it. A canceled warning disappears on that tick.
- Nothing in a warning blinks, pulses or slides; the local glow grows steadily with elapsed ticks and the active beam appears once (R30). The harmless preview beams are never drawn.
- Draw every enemy's muzzle light after all enemy bodies, so a bulwark flying ahead of a gun never hides its warning.
- Keep active beams in their existing drawing order under enemies, the fighter and enemy shots so threats stay readable.
- On a loss, the lethal active beam stays visible as the frozen causal hazard through the hold, including after its battery or clamp is canceled, using the `hull_hit.lethal_stripe` reference. A lethal shot stays visible the same way using `hull_hit.lethal_shot` (heavy shell, turret shot, sentry shot or wall pellet) and its frozen `at`, then clears on Retry/Replay.
- Sentry shots and battery beams carry their emitter variant even after the gun leaves. Use the winning collision to select the Field Log portrait, threat name and dodge tip. Keep the event kind and hit geometry unchanged. The result uses elapsed simulation time, including completed Endless laps, and the sector or boss from that attempt.
- Live shots stay solid red with dark outlines. Short trails use the previous step and draw behind all live shots. Wall rows have no trails. The sentry glow advances in four steps at the muzzle. A blocked hit produces one small pale glint while the fighter is shielded. A spent pellet continues as dim debris. A beam that cost a hull point only shows the damage spark for that strike.
- Events carry the coordinates used for drawing and collision. `sentry_flash` and `sentry_fired` carry `at` and `muzzles` plus `directions`; `turret_charge` carries `enemy_id`, `kind`, `variant`, `at`, `muzzles` and `directions` for every barrel; `turret_fired` carries the same fields for the one barrel that fired, with `count` 1, `index` and `barrel`; `stripe_warning`/`stripe_strike` carry `center_x`, `top` and `width`; `hull_hit` carries `cause`, `at`, `damage` and lethal reference on the last hull point; `asteroid_split` carries the parent `enemy_id`, `at` and the two fragment positions/velocities.

### Route sectors and progress

**T20.** Each chapter supplies four sector names and labels at the same boundaries. These are the Launch Rail labels. T31 lists the other routes.

| Sector | Name | Starts | Label |
| --- | --- | --- | --- |
| 0 | BERTH YARD | tick 0 | 0:00 |
| 1 | CAPACITOR SPINE | tick 1200 | 0:20 |
| 2 | LOCKDOWN GATE | tick 3900 | 1:05 |
| 3 | CLAMP HEAD | tick 6600 | 1:50 |

- `Encounter.sector_index()` reads `ticks` and returns 0 to 3 by those boundaries. In the debug boss route, where `calm_tick <= 0`, it returns 3 from tick 0.
- On ticks 1200, 3900 and 6600 only, `Encounter` appends `sector_entered` with `sector`, `name` and `tick`. It never repeats an event on later ticks, and the debug boss route emits none. For Deadbolt, `clamps_started` stays at 2:00 (tick 7200).
- The flight view swaps its backdrop at `sector_index()` changes. Each sector uses the existing three parallax layers at 0.1, 0.4 and 1.0 of rail speed, with darker, lower-contrast scenery than every threat, shot and cell. Backdrop changes are view-only and read no new state into the rules.
- The HUD Rail Progress Strip sits in the status band and reads `encounter.ticks`, `sector_index()` and `stage.sector_ticks`. The fill runs from 0:00 to 1:50 (`calm_tick`). The boss indicator lights at 2:00. The strip shows no digits and never draws over a boss target.

### Enemy subtypes

**T21.** Every Launch Rail enemy has a `kind` (`scout`, `sentry`, `battery`, `skiff`, `turret`, `asteroid`) and a `variant` StringName. The original variants keep their base role, and the new kinds add anchored towers and drifting asteroids. `enemy_entered` and `enemy_destroyed` events include `kind` and `variant`.

| Variant | Base kind | Health | Size | Motion | Attack |
| --- | --- | --- | --- | --- | --- |
| empty | scout | 3 | 28×28 | drop, cross or flank | none |
| `weaver` | scout | 3 | 28×28 | drop at 160 units/s, x = entry x + 40 sin(2π · move_ticks / 90) | none |
| `bulwark` | scout | 12 | 48×40 | drop at 60 units/s | none |
| empty | sentry | 10 | 36×36 | hover at y 150 | one locked shot from muzzle (0, +22) |
| `twin_sentry` | sentry | 14 | 36×36 | hover at y 150 | two locked shots from muzzles (−12, +21), (+12, +21); a pinch, then a spread, alternating |
| empty | battery | 22 | 40×40 | hover at y 130 | local charge then 40-wide emitter beam |
| `carriage_battery` | battery | 22 | 40×40 | hover y, glide x at 60 units/s between warnings | local charge then 40-wide locked-emitter beam |
| empty | skiff | 8 | 48×48 | cross or straight down | none |
| `escort` | skiff | 8 | 48×48 | straight down 85 units/s with one 60-tick pause at y 221.1 | none |
| empty | turret | 18 | 38×38 | `rail_anchor` down at 40 units/s | 42-tick charge, then a 3-shot sweep from three rotated barrels, 10 ticks apart, `kind = &"turret"` shots (1 damage) |
| `siege_tower` | turret | 32 | 48×48 | `rail_anchor` down at 40 units/s | 78-tick charge, 1 Heavy Siege Shell from rotated bore, `kind = &"heavy_shell"` (radius 9, 2 damage) |
| `small` | asteroid | 3 | 24×24 | `drift` by `(vx, vy)`, no attack | none |
| `large` | asteroid | 10 | 48×44 | `drift` by `(vx, vy)`, cracks at ≤50% HP, splits into 2 small on friendly kill | none |

`LaunchRail` holds the subtype tuning: `weaver_amplitude` 40, `weaver_period_ticks` 90, `bulwark_health` 12, `twin_sentry_health` 14, `bulwark_size` 48×40, `bulwark_speed` 60, `twin_spread_deg` 14, `twin_aim_limit_deg` 70, `carriage_speed` 60, `escort_pause_y` 220, `escort_pause_ticks` 60, plus the gun and obstacle tuning table in T9 (`battery_beam_width` 40, `clamp_beam_width` 48, `rail_speed` 40, tower health/size/charge/speed/aim/offset values, asteroid health/size/split values, `sentry_muzzle_offset` and `twin_muzzle_offsets`). Spawn entries add `variant`; carriage battery entries add `rail_xs`; tower entries add `warnings`; asteroid entries add `vx` and `vy`.

- **Weave:** a drop-motion scout variant. Its `move_ticks` starts at 0 on entry. It leaves at y 640 like a drop scout.
- **Bulwark:** heavier health and size, slower drop. It uses the normal front-most target hit rule, so it soaks shots that reach it first. Its body hurts the fighter on contact like every other enemy body.
- **Flank:** `move = &"flank"` starts on the top edge. Measure x from the nearer side. Ease from entry x to 38 by age 60, to entry x + 16 by 142, then toward -32 by 214 with smoothstep on each leg. Remove on crossing the edge. Descent starts at 120 units/s and accelerates uniformly from age 70 to 150 to reach 280 units/s. Body contact uses the swept segment.
- **Sentry / twin-arc sentry:** ease to the hover height over 60 ticks with smoothstep. Before lock, track the next pinch, spread or single bearing. Both drawing and `enemy_muzzles` read each socket from `sentry_muzzle`. Muzzles come from `Encounter.enemy_muzzles(enemy)` (`(0, +22)` for a standard sentry; `(-12, +21)` and `(+12, +21)` for a twin, in that order). A standard sentry locks one direction from its muzzle to the ship at flash start. A twin-arc sentry locks its base angle `atan2(ship.x - position.x, ship.y - position.y)` clamped to ±70° (`twin_aim_limit_deg` in `LaunchRail`). When `next_flash` is even at flash start, before it advances, the volley is a pinch: each of the two `lock_directions` runs from its own muzzle to the ship, clamped to the same limit. Otherwise it is a spread at base −14° and base +14° (`twin_spread_deg`). Directions are paired with left and right muzzles. `enemy.lock_direction` holds the clamped base direction and `enemy.aim_angle` records the base angle in radians. `Encounter.sentry_aim_directions(enemy)` returns the locked directions while flashing. `sentry_flash` carries `at` (first muzzle), `muzzles`, `directions`, `twin` and `fires_tick`. At flash end each shot spawns at its own muzzle with `prev_position = position`, speed 240 units/s, radius 5 and the locked direction. `sentry_fired` carries `at`, `muzzles`, `directions` and `count`. Destroying the sentry during the flash cancels all its shots.
- **Battery / carriage battery:** a battery's muzzle is `enemy.position + (0, size.y / 2)` = `(x, y + 20)`; its warning locks `center_x` and `top` at that muzzle and its beam width is `battery_beam_width` 40. A carriage battery's spawn entry carries `rail_xs`, one x for each warning. Before a warning it glides at 60 units/s toward the next target x and stops there. On its warning tick it locks x at its current position, sets `rail_lock_until` to warning start plus 75 ticks (60 warning + 15 strike), charges and fires at that locked muzzle, stays put through warning and strike, and resumes gliding on tick `rail_lock_until`. Destroying it cancels its beam and stops it.
- **Rail Turret / Siege Tower:** both use `move = &"rail_anchor"`, scrolling down at 40 units/s at fixed x. On each warning tick from `warnings` they lock a snapped `aim_angle` and `lock_directions`, emit `turret_charge` on that tick with current `muzzles`, keep scrolling and charging, and from charge end fire from their current rotated pixel muzzles with the stored directions, emitting `turret_fired` for each round. Rail Turret: 3 muzzles, 3 directions base −15°/base/base +15°, 42-tick charge, rounds at charge end +0, +10 and +20 from the outer barrel inward, 210 units/s, radius 5, kind `turret`, damage 1. Siege Tower: 1 muzzle, 1 direction base, 78-tick charge, 180 units/s, radius `heavy_shell_radius` 9, kind `heavy_shell`, damage `heavy_shell_damage` 2. `enemy.charging`, `charge_start_tick`, `charge_total`, `burst_left`, `burst_tick`, `aim_angle`, `lock_directions` stay readable for drawing and tests. Destroying a tower clears `charging` and `burst_left` and cancels the rest of the attack. Event fields are listed in T19.
- **Asteroids:** `move = &"drift"`, `enemy.drift = Vector2(vx, vy)` in units/s, position = start + drift × `move_ticks` / 60. They never attack and never count as armed. Large cracks at `health * 2 <= max_health`. On friendly destruction a Large splits into two Small Asteroids per T7 step 7 (x clamped to 20..340, `prev_position = position`, no inherited motion, `asteroid_split` event); fragments are ordinary `asteroid`/`small` enemies. Asteroids leave when their center exits the arena. They are cleared by CALM and never split after it.
- **Escort skiff:** a skiff-down variant. It moves at 85 units/s from its entry y and holds for 60 ticks on the first move tick where free fall reaches at least `escort_pause_y` (y 220, held at y 221.083 on move tick 173). Then it continues down. W7's escort leaves at tick 5405 (1:30.08), before W8. Its cell drop and collection follow the normal skiff rules.
- Store `lock_directions` at charge start. On release, keep those directions and evaluate each muzzle at the current position of its gun. A moving turret travels during its charge.
- Every enemy kind and variant body is solid against the fighter's hull capsule: contact costs one hull point once per continuous ram until separation, while the enemy stays intact.
- The subtype and arsenal additions keep T16: at most six scheduled enemies, two armed, one warning at a time, 15 ticks from the last round, beam or shell to the next warning, and one twin flash or one sweep counts as one warned attack. Real-stage peak remains six including split fragments.

### Gun modes

**T22.** `Fighter` owns both gun modes of its craft. Mode 0 is default and keeps the original `rank1`, `rank2` and `rank3` fields and `forward_shots(gun_rank)` behavior. Mode 1 adds `alt_rank1`, `alt_rank2`, `alt_rank3` for its first forward volley and `alt_rank1_b`, `alt_rank2_b`, `alt_rank3_b` for its next volley when the mode alternates. Empty `_b` tables mean the mode repeats the first table. `mode_ids`, `mode_titles`, `forward_intervals` (one value per mode) complete the data.

| Field or method | Meaning |
| --- | --- |
| `mode_count()` | 2 for every craft |
| `mode_title(mode)` | SPEAR / SLUG for Latch, TWIN / RAPID for Rail Sweeper, BURST / SPREAD for Viper |
| `mode_id(mode)` | `spear`, `slug`, `twin`, `rapid`, `burst`, `spread` |
| `forward_interval(mode)` | 12 for Spear and Twin, 18 for Slug, 6 for Rapid, 24 for Burst, 15 for Spread |
| `burst_round(mode, age)` | Which round of a trigger pull is due `age` ticks into the run, or −1. Burst has four, 3 ticks apart. Every other mode has one |
| `forward_angles(rank, mode)` | Degrees from straight up for each forward shot. Empty means straight up. Spread uses 0, −9 and +9 |
| `pierce_count(mode)` | How many more light targets a round can hit. 1 for Slug, 0 for the rest |
| `forward_shots(rank, mode = 0, parity = 0)` | PackedVector3Array of (x offset, damage, group) |
| `alternates_forward(mode)` | true for Rapid, false for the others |
| `aim_width(mode)` | Maximum horizontal correction at launch, 36 units for Slug, zero for all other modes |

- `Encounter.new(stage, fighter, gun_mode = 0)` clamps `gun_mode` to 0 or 1 and stores it on `encounter.gun_mode`. It never changes during a run.
- Forward fire is due when `fighter.burst_round(gun_mode, ticks - 1) >= 0`. It depends only on the clock, so nothing is left pending after a pause or a new run. Diagonal fire is due when rank is at least 2 and `(ticks - 1) % stage.fire_interval == 0`. `stage.fire_interval` stays 12 for every mode.
- If either is due, `Encounter` opens one volley id and one `volley_fired` event. The event carries `volley`, `rank`, `count`, `mode`, `style` (the mode id), `forward`, `diagonal`, `forward_offsets`, `diagonal_offsets` and `offsets`. `burst_index` is the round within the trigger pull. `offsets` holds every shot fired on that tick in slot order. A tick where both are due has both flags true and still one event.
- On release, Slug checks visible approach enemies in front of the fighter. Pick the nearest reachable one within 36 horizontal units of the firing axis. Lead straight crossings by their travel during flight. Angle the whole forward volley at most 8° from vertical, preserving speed and barrel spacing. Keep the vector fixed until impact. Use normal point collisions. No correction for Deadbolt, other modes or diagonals.
- A Slug round stays in flight after its first light target and remembers it by id, so it can't hit it twice. Its second target, or any bulwark, turret, tower or Deadbolt part, stops it. Each hit does the full 3 damage. A round overlapping two targets on one tick hits the front one first and the other on the next tick.
- A hit briefly lights the damaged hull alongside the existing spark. Empty space never produces an impact.
- Diagonals are unchanged for every mode: 1 damage, 16° from straight up, starting at x −20 and +20, velocity 600 units/s, groups −1 and −2. A diagonal-only tick opens a new volley id without forward shots.
- When the mode alternates, `Encounter` toggles its forward parity after each forward volley, starting at parity 0. Collecting a cell does not reset parity. A new encounter starts at parity 0.
- `Main.gun_mode` holds the selected craft's mode (0 or 1). `Main` keeps one remembered mode per fighter, starting at 0. Selecting a card loads that craft's mode. The `mode` action on `FIGHTER` toggles it. Launch, Retry and Replay pass the kept mode to the new `Encounter`.
- Rule tests assert equal forward damage over time at every rank, the 12-tick diagonal cycle in every mode, parity after a cell pickup and on a new encounter, and all six modes at rank 1 and 3 from both boss sides.

### Field Log and map actions

**T23.** `Main` passes the chapter, its unlock state, the selected gun modes and `log_open`, `log_tab`, `log_sector`, `log_threat` to the menu through `HUD.refresh`. The selected `StringName` is both a menu action and a key in `FieldLog.THREATS`. Browsing the log never alters the combat rules.

| Screen and state | Action | Result |
| --- | --- | --- |
| `FIGHTER` | `prev`, `next` | Step to the craft on either side, wrapping around, and load its remembered `gun_mode` |
| `FIGHTER` | `mode_0`, `mode_1` | Set and remember the selected craft's `gun_mode`. Tapping the lit one changes nothing |
| `FIGHTER` | `easy`, `normal`, `hard` | Set the difficulty |
| `FIGHTER` | `choose` | Go to `MAP` |
| `MAP`, log closed | `log` | Open log on tab 0, sector 0, Scout selected |
| `MAP`, log closed | `sector_0` to `sector_3` | Open log on tab 0 with that sector selected, Scout selected |
| `MAP`, log closed | Change chapter | Update the map, route pins, briefing, chapter boss and roster |
| `MAP`, log closed | `launch`, `back` | Enter an unlocked chapter or return to the hangar |
| `MAP`, log open | `route`, `craft`, `threats` | Set tab 0, 1, 2; keep `log_threat` |
| `MAP`, log open on Threats | A `foe_*` key in `FieldLog.THREATS` | Show the matching profile. Ignore unknown keys |
| `MAP`, log open | `close` | Close log and clear tab, sector and threat selection |
| `MAP`, log open | any other action | Ignored, including `launch`, `back`, pins and tile actions on other tabs |
| `MAP`, log open | Android Back | Close log, stay on `MAP`, reset threat selection |

- Entering `MAP`, `FIGHTER` or a new run clears `log_open`, `log_tab`, `log_sector` and resets `log_threat` to `&"foe_scout"`. Close and Back do the same.
- The selected chapter’s portraits fit in one 5×3 grid at the supported sizes. On Launch Rail, the top row holds Scout, Weaver, Bulwark, Supply Skiff and Escort Skiff. The middle row holds Sentry, Twin Arc, Battery, Carriage and Rail Turret. The bottom row holds Siege Tower, Small Asteroid, Large Asteroid, Deadbolt Clamp and Deadbolt Drive.
- Scrap Belt lists Scout, Weaver, Supply Skiff, Escort Skiff, Sentry, Twin Arc, Battery, Small Asteroid, Large Asteroid, Wreck, Winch, Magpie, Shear Cutter and Shear Hopper.
- Relay Crown lists Scout, Weaver, Supply Skiff, Escort Skiff, Sentry, Twin Arc, Small Asteroid, Rail Turret, Carriage, Siege Tower, Echo, Warden, Relay Gate, Transmitter and Choirmaster.
- Select a portrait to read its name, role, health, damage per hit, pattern, dodge tip and story below the grid. `threat_stats` reads HP from the selected difficulty's `LaunchRail` and damage from `STANDARD_DAMAGE` or `heavy_shell_damage`.
- Each tile hit rect is at least 48 dp at 360×640 and 360×800, including 1.25 display scale and a cutout safe area, with no overlap against neighbors, tab buttons, Close or map controls behind the overlay. Detail copy fits 360 px width at ≥4.5:1 contrast.
- `launch` does nothing while the log is open, even if called directly.
- `Menu` layout owns hit rects and overlay drawing. While the log is open it returns only log actions, so map controls behind it get no touch. Buttons meet 48 dp, text meets 4.5:1, and all log copy fits 360 px width.
- The log has no state on disk, no persistence, and never opens outside `MAP`.

### Fighters, difficulty and the hangar

**T25.** Hull, speed and difficulty are data. `Encounter` reads them once and has no branch for a craft or a level.

- `Fighter.max_hull` sets the starting hull. `Fighter.speed_percent` scales `LaunchRail.top_speed` (600 units/s at 100%). `Encounter.speed_limit()` returns the result in units a tick: 8.5, 10 and 12. Step 2 shortens a longer displacement after any well adjustment to that length and keeps its direction, so a diagonal is no faster than a straight line. The slowest craft is still faster than the 360 units/s test pilot.
- `game/difficulties/` holds `easy.tres`, `normal.tres` and `hard.tres`. `Difficulty.build_stage(chapter)` creates a new stage and changes only that copy. `launch_rail.tres` is never written to.
- Health is `max(1, round(base × percent / 100))` for scouts, sentries, batteries, bulwarks, towers, Winches, Magpies, Echoes, Wardens and the original three bosses. Skiffs and asteroids don't change. Shot speeds use their own percentage.

| Tuning, in ticks unless noted | Easy | Normal | Hard |
| --- | --- | --- | --- |
| Health; shot speed | 80%; 85% | 100%; 100% | 115%; 115% |
| Sentry flash | 48 | 36 | 30 |
| Rail Turret charge; Siege Tower charge | 54; 96 | 42; 78 | 36; 66 |
| Beam warning, batteries and clamps | 75 | 60 | 50 |
| Clamp rest | 165 | 120 | 84 |
| Drive warning; parting; open | 45; 30; 160 | 30; 24; 120 | 26; 20; 100 |
| Rail Turret sweep | Side to center, once per turret | Side to center | Side to center, then center to side |

- `LaunchRail.stage_spawns(level)` holds Launch Rail’s three schedules (tentative). They share sector times, both skiffs, the 1:50 calm and the 2:00 fight. Easy has 35 entries and 20 warnings. It adds a shallow outside pass at tick 1490 (x 280), with a solo Rail Turret warning at 2190. Normal is the list in T9. Hard has 54 entries and 47 warnings. It keeps the 1260 and 1400 crossings, follows up at 1580 (x 130) and adds weavers, a second round of flashes from the early sentries and a fourth turn for the first turret and twin-arc, and pairs W5's battery with a twin-arc.
- On Launch Rail the first attack comes at 0:05 or later on every level. `ScrapBelt` and `RelayCrown` each provide three schedules through `schedule(level)`. They keep the same sector times, both supply drops and the harmless preview. The first relay gate demonstrates its pulse above the starting position.
- `Main` builds the stage when a run starts and keeps the level the run used, so changing the hangar later can't touch a run or its Retry.

The hangar is a tall bay over a control panel:

| Part | What it shows |
| --- | --- |
| Bay | The selected craft at double size in its own drawn frames, engines lit, tilting through its five bank frames. Its real rank 1 volley flies up from it at a crossing scout. The other two craft hang dark at game size behind it |
| Name row | **<**, the craft's name and role, **>**. Three small marks show which of the three it is |
| Bars | HULL, SPEED, FIREPOWER and COVERAGE, five steps each, with the value beside them |
| Selectors | Two gun buttons with icons, then EASY, NORMAL and HARD. The chosen one has a filled plate, a bright edge and a tab, so it reads without color |
| **Choose** / **Arcade** | Primary map action and secondary Arcade action |

- Every control reaches 48 dp at 360×640 and 360×800, including 1.25 display scale and cutouts. Nothing overlaps.
- The map repeats the craft, gun and difficulty before Launch.

### Motion

**T26.** Motion belongs to the view. `Main.advance_tick()` moves it once per unpaused tick, after the rules, and nothing reads it back.

- `motion.gd` holds the shared parts: easing curves, a spring, a glider for selection marks, and `Flight`, which turns distance already moved into lean, throttle and exhaust. There are no tweens, timers or `_process` callbacks, so a pause freezes the picture and the same drags always draw the same frames.
- Anything the player can interrupt starts again from the value on screen, never from its beginning.
- During `PLAYING` and `LOST` the craft is drawn at `encounter.ship`. Motion never smooths, delays or offsets it (T8).
- Sprites still follow T10. Lean steps through the drawn frames one neighbor at a time. A longer flame repeats the straight rows of its neck. Large moves are positions, not scaling or rotation.
- Touch areas take their final place on the tick a page changes, and every button, tab, tile, map tag and the bay frame is drawn there from that tick. A page fades up while its copy slides 10 to 14 units into place. Markers and light may travel past a control or across its face, but the face stays put. A press lowers only its top edge.

| Motion | Ticks (tentative) |
| --- | --- |
| Lean: first frame; full; level again after letting go | 1; 2 or 3; about 16 |
| Change of craft | Settled within 15 ticks of a single tap or a reversal |
| Gun mount seats | 6 |
| Page or panel; log tab or profile; selection mark | 9; 8; 8 |
| Enemy leaving; one drifting off the side or bottom | 24; until it clears the view |
| Deadbolt slides onto the rail during the calm | 90, seated 210 before the first rehearsal |
| Clamp rack in; shutters slam after a wall | 24; 5 |
| Iri flies out after the convoy | The last 64 of 420 |

- Launch stays 120 ticks, the loss hold 48 and victory 420. The craft settles on the exact start before the clock runs.
- An enemy that leaves without `enemy_destroyed` powers down and drifts out under every live threat. Its picture has no light or hit area. The view only draws enemies that have already spawned, so taller screens give no extra warning (T2).
- Exhaust, splinters (at most 48) and leaving enemies are cleared by `enter_screen()`. Victory keeps the lean so the craft can settle, and a loss holds the last picture.

### Clear epilogue and audio cues

**T24.** `CLEAR` records the new unlock and shows the chapter’s dispatch. The [mission notes](break-orbit.md) explain the two-blink signal. Chapter 3 accounts for all five ships. Chapter 6 ends the rescue without Next. All open chapters remain replayable.

Sound cues added to the procedural `sfx.gd` placeholders keep the same event-driven path:

| Event | Cue id | When |
| --- | --- | --- |
| `volley_fired` with style `spear` | `shot1`, `shot2`, `shot3` | By rank, as before |
| `volley_fired` with style `twin` | `shot_twin1`, `shot_twin2`, `shot_twin3` | By rank |
| `volley_fired` with `forward` false | `shot_side` | Only the diagonal pair fired, so skip the forward cue |
| `volley_fired` with style `slug` | `shot_slug1`, `shot_slug2`, `shot_slug3` | By rank |
| `volley_fired` with style `rapid` | `shot_rapid1`, `shot_rapid2`, `shot_rapid3` | By rank |
| `volley_fired` with style `burst` | `shot_burst1`, `shot_burst2`, `shot_burst3` | By rank, once at `burst_index` 0. The cue has four beats |
| `volley_fired` with style `spread` | `shot_spread1`, `shot_spread2`, `shot_spread3` | By rank |
| `sector_entered` | `sector_chime` | Only at ticks 1200, 3900, 6600 |
| `sentry_flash` | `warn` (existing) | Per flash, one for twin-arc |
| `turret_charge` | `warn_low` (rail turret), `warn_heavy` (Siege Tower) | On charge start tick; `warn_heavy` is a low-pitched two-step heavy bore charge |
| `turret_fired` | `fan_fire` (Rail Turret), `heavy_fire` (Siege Tower) | A short metallic burst once per round of the sweep, or a low boom for a heavy shell |
| `enemy_destroyed` with `kind == &"asteroid"` | `rock_break` | Short shatter sound in place of the regular explosion |

New shot cues stay below the warning level in amplitude; `warn_heavy` stays audible over fire. The route chime is brief and softer than warnings. Neither feeds back into rules.

## Website

**T27.** The site is static files, built by one command from this repository.

- `site/` holds plain HTML, CSS and JavaScript with no package manager. `tools\site.ps1` exports the APK and the web game from the same checkout, then writes the finished site to `build/site/`. Git ignores it.
- The script reads the APK's facts with `aapt2` and checks its signature with `apksigner`. It fills them into the page as escaped text. It stops on a wrong package name, a missing file or link, a leftover token, or a local path or key in the output.
- Build the site art from the game originals. `tools/site-art.gd` extracts only the frames the page uses from larger sheets as lossless WebP. Small images stay as PNG. Render sprites at whole-number CSS scales with `image-rendering: pixelated`. The two public pages inline the display font and their styles so the first screen can paint before optional SDK assets arrive. The home page hashes its inline CSS into the content security policy.
- Interface parts come from UI SDK for the web, pinned to one version. `site/web.css` is its unmodified stylesheet. Its script loads from the pinned CDN address with an integrity hash. Links and buttons still work if that script never arrives.
- Keep navigation and file links relative. Canonicals, Open Graph, large social cards, game metadata and the sitemap identify the public Cloudflare URLs. Only the home and Play pages belong in the sitemap. The engine frame stays out of search. The 1200 × 630 social image is separate from the page art.
- The six chapter previews use lossless 360 × 640 captures from the game. A native radio group selects a chapter even with scripts blocked. Defer the images until the gallery is near the viewport.
- `tools/site-art.gd` exports one cycle of `RunSpec.daily` with the game’s fighter, gun and pattern labels. The page selects the UTC day and refreshes after midnight or tab suspension. Share only the canonical home URL or its `#daily` section. The invitation includes no save, score, attempt or query string.
- Give the engine files a shared directory named from their combined hash. Name the game pack from its own hash so game-only changes can reuse the cached engine. Save every scene node's `unique_id` so exporting the same game again preserves the pack address. Keep the APK hash in the download name.
- A policy in each page limits scripts to the site and the pinned UI SDK path. The play page also allows inline styles, because UI SDK's progress bar sets its width with one. The frame that runs the game loads no outside script. `site/_headers` sets file types, caching and framing rules for static Cloudflare Pages responses. T30 covers the three streamed files.
- GitHub Actions builds the game on Windows, then checks the Pages package on Linux before publishing (T29). The legacy Netlify site remains on its existing build.

**T28.** The browser build is a second export of the same project.

- The `Web` preset exports a release build without threads, so the host needs no cross-origin isolation headers. Debug keys and flags are absent, as in any release build. The game needs WebGL 2.
- `site/play/index.html` owns the loading, error and too-small messages and the buttons. `site/play/frame.html` runs the engine in a same-origin frame, so page controls never share a script or a layer with the game.
- **Size.** The page sets the canvas size (`canvasResizePolicy` 0), so T2's whole-number scaling still holds. The game renders at a whole-number scale and the browser fits the picture to the frame. That scale is the largest one that fits, or the next one up when the largest would fill less than 85% of the frame, or 97% at a scale of 1. A canvas that isn't an exact multiple of the base size would get a black margin.
- **Touch size.** `HUD` reads how many canvas pixels make one CSS pixel from the frame, and treats a CSS pixel as 1 dp.
- **Text.** Bundle all marks used by the game in Orbit Relay, including the comma, apostrophe, plus and percent signs. No platform font is required.
- **Progress.** Pass the versioned pack and its exact byte size alongside the engine size to Godot. Report the percentage of decoded bytes, since neither the network encoding nor the cache state is known in advance. Use real progress for the stall timer even when the displayed integer has not changed. On slow loads, show brief flight tips. Never delay the first playable frame.
- **Input.** `emulate_touch_from_mouse` is on for the web, so a held mouse button is the steering finger. The frame forwards only game keys on the canvas. Tab and browser shortcuts stay native. A polite live region reports menu focus, selections, hull and weapon changes. The browser’s reduced motion preference sets the initial menu motion setting.
- **Pause.** `Main` also pauses on `NOTIFICATION_WM_WINDOW_FOCUS_OUT`, because the web build never sends `APPLICATION_FOCUS_OUT`. When the tab hides, the window loses focus or the frame gets too small, the frame takes focus off the canvas, which sends that notification.
- **Session controls.** Once the game starts, Restart and Exit ask before discarding the attempt and unsaved notes, and preserve stored progress. Cancel and Escape leave the same game paused until Resume. During loading or after a failure, retry immediately. Each load gets a fresh frame so messages from an earlier attempt cannot replace the new game.
- **Graphics recovery.** A WebGL 2 context can start and still display a black screen. A visible, focused frame checks a tiny local copy of the game at startup. A picture with color ends the check. Three opaque black samples a second apart show Try again and the APK link. Hidden, unreadable or inconclusive samples leave the game alone. No pixels leave the page.
- **Sound** starts with the player's first press, as browsers require.
- T12's target is for phones and stays unmeasured there. Report browser measurements with the computer they came from.

**T29.** `.github/workflows/site.yml` tests, builds and publishes the site on GitHub Actions.

- **Web runtime.** Build a single-threaded Godot 4.8 release template on Linux with `tools/web-template.sh`. Cache only the four runtime files, keyed by that script and `tools/web-profile.json`. Keep GDScript, WebGL 2, JavaScriptBridge, text, textures and audio. The [build notes](performance.md) explain the optional local setup. The Windows export supplies the game pack in both cases.
- **Pull requests to `main`** run the four test shards and export both builds on Windows with a throwaway signing key. The plain site artifact lasts one day. No production secrets are shared with a pull request. It cannot publish.
- **Pushes to `main`** perform the same build with the shared test key. This includes merges. The signing step checks the known certificate with `tools/site.ps1 -CertSha256` so existing app installs can update. The signing job removes its temporary key even after failure.
- **Packing** runs on Ubuntu for both events. Run `node --test test/*.test.mjs`, pack the plain site artifact with `node tools/cloudflare.mjs`, serve it on loopback with Wrangler and check it with `node tools/check-live.mjs build/site http://127.0.0.1:8788/`. This job receives no deployment environment or production credential. On a push, the two site artifacts are kept for seven days.
- **Credentials.** Only `main` can use either production environment. The Android key lives in `android-test-signing` as `ANDROID_DEBUG_KEYSTORE_BASE64`. The publish command alone receives `CLOUDFLARE_ACCOUNT_ID` and `CLOUDFLARE_API_TOKEN` from `cloudflare-production`. Use a [Pages Edit token](https://developers.cloudflare.com/pages/how-to/use-direct-upload-with-continuous-integration/) limited to the account that owns the project.
- **Publication.** After waiting for the deployment lock, the job checks the latest commit on `main`. A stale run skips publication. A current run publishes the exact packed artifact the Linux job checked. No production upload runs after a failed test, export, signature or packaging check.
- **Live check.** Compare the APK, game files, chapter previews, social image, sitemap and page references with the site artifact. Verify both canonicals, the engine frame’s `noindex` and the complete robots rules after any Cloudflare-managed prefix. Verify compression, immutable caching and correct media types for WebAssembly and game data. Test both encodings on loopback. A failed check after upload leaves the new site online. With approval, restore a known good deployment in the Pages dashboard. For expired artifacts, rerun the entire workflow.
- **Pinned tools.** The workflow pins actions by commit. The lockfile in `.github/cloudflare` pins Wrangler and its dependencies. Installation scripts stay disabled.

**T30.** [Break Orbit](https://break-orbit.pages.dev/) is a Cloudflare Pages Direct Upload project named `break-orbit`. Cloudflare is the only automatic destination. The [local build and recovery commands](../AGENTS.md#tools) use the same project.

- **Packing.** [Pages limits individual files to 25 MiB](https://developers.cloudflare.com/pages/platform/limits/). `tools/cloudflare.mjs` copies `build/site/` to `build/cloudflare/`, stores both Brotli and gzip forms of the engine and game pack, and splits the APK into 20 MiB parts. It decodes and hashes each form to verify it against the original. It stops on an oversized part, an unexpected file type or a duplicate APK or game.
- **Serving.** `cloudflare/worker.js` streams the APK and both compressed game files at their public addresses with the same media types and caching as `site/_headers`. Select the preferred supported encoding using the original browser header. Send `Vary: Accept-Encoding` and stream an uncompressed response from gzip when required. Serve GET and HEAD, return 405 for other methods and 404 for wrong names and direct access to stored parts. Cloudflare serves the remaining static files.
- **Headers.** `_headers` doesn't apply to the Worker's answers, so `worker.js` repeats the security headers. Change both together.
- **Addresses.** Pages redirects `/play/frame.html` to `/play/frame` and keeps the query. `cloudflare/404.html` is needed because Pages otherwise answers every wrong address with the home page.
- **Limits.** An interrupted APK download starts again, because range requests get the whole file. The free plan allows 100,000 Worker requests a day across the account. Past that, the APK and the game stop loading. The stored parts hold only public bytes and aren't secret.

## Campaign rules

**T31.** The six chapters share the same simulation clock and play area. Each chapter owns its route, schedule and boss. Selection happens before launch. Never change a live encounter’s chapter.

| Tick | Launch Rail | Scrap Belt | Relay Crown |
| --- | --- | --- | --- |
| 0 | Berth Yard | Outer Drift | Lower Ring |
| 1,200 | Capacitor Spine | Breaker Lanes | Chorus Line |
| 3,900 | Lockdown Gate | Magnet Yard | Signal Gate |
| 6,600 | Clamp Head | Sorting Floor | Crown Mast |
| 7,200 | Deadbolt | Shear | Choirmaster |

On Normal, Relay Crown stages two Chorus Line weavers at ticks 1630 (x 270) and 2270 (x 75). Both use the standard weave drop. The first full gate in this sector enters at tick 2460.

Preserve these route boundaries through T37 tuning. Each flight builds a fresh catalog stage for the chosen difficulty. The UI counts chapters from 1, the simulation from 0. The following starting values are tentative. Timing uses 60 ticks per second.

| Mechanic | Normal | Difficulty adjustment |
| --- | --- | --- |
| Winch and Magpie | 16 and 5 hull. The Winch charges for 54 ticks | Health and charge |
| Shear | Each arm has 75 hull. The core has 80. A jam lasts 240 ticks | Health, sweep speed, warning and recovery |
| Gate | Warn for 45 ticks, live for 45 | Warning only |
| Echo and Warden | 14 and 10 hull. The Echo flashes for 42 ticks | Health and flash |
| Choirmaster | Three transmitters with 30 hull each. The 75-hull core opens for 150 ticks | Health, transmitter charge, rest and shot speed, ring speed and spacing |

The health and speed factors follow T25. Warnings and rests listed in `Difficulty.PACE_FIELDS` use 128%, 100% and 84% on Easy, Normal and Hard. A jam and the final opening each last the same time on all three levels.

- **Cover.** The same wreck that intercepts fire must truncate the beam the player sees. Resolve it before damaging the ship. A beam warning is harmless. Shear’s first phase tests cover, and its second phase turns scrap into an opening. No dropped cell is required to damage the boss.
- **Timing.** A gate damages the fighter only while energized. Crossing a live section between ticks must still count. The view reads phase and light state from the simulation. The active transmitter can take damage during its charge and cooldown. All others are immune. Two blinks announce the final opening.
- **Salvage craft.** A Winch charges a sideways pull on a wreck. Destroying the Winch during the warning cancels the pull. A Magpie can take a loose cell and climb away with it. Destroying the carrier returns the cell to play. The original two skiffs remain the only sources of rank upgrades.
- **Relay craft.** An Echo repeats an aimed volley from its own muzzle after a separate warning. A Warden protects a linked gun. Breaking the link by destroying the Warden makes the gun vulnerable again.
- **Boss rules.** `Encounter` creates one `BossFight` for the calm and keeps it for the fight. `BossShear` and `BossChoirmaster` own their current step and expose targets, damage and movement to the same tick that resolves the approach. A new stage and encounter are built on every retry. Neither boss uses a scene node, wall clock or tween to decide a hit.
- **Boundaries.** The approach ends at tick 6,600. Remove hazards and pickups before previewing the boss. The preview cannot damage anything. A defeated boss wins on a simultaneous lethal hit. Pause freezes every phase. A fresh run inherits no hazard, timer, picked-up cell or boss health.

### Local records and chapter extensions

**T32.** Store bounded versioned JSON under `user://`. Validate types, ranges and schema before use. Recover from malformed, truncated or oversized data via a previous valid copy. Write through a temporary file and keep a recoverable backup. Preserve unknown newer formats. Return explicit status on load and save. Keep usable progress in memory on failure and warn the player. Inject memory storage before Main loads in tests.

Record only a legitimate completed dispatch on entry to CLEAR. Exclude shortcuts, losses and interrupted endings. Merge highest completion by maximum, positive successful simulation ticks by minimum and medal bits by union for each chapter and difficulty. Never persist loadouts, live attempts or input. Exercise stale same-origin tabs and document platform limits. Local player-controlled records carry no anti-cheat guarantee.

**T33.** Keep stable catalog IDs 0 through 5. Build a fresh stage, apply difficulty before generating its schedule, and create per-run rules and a BossFight. Keep chapter data, portraits and drawing separate from simulation. Chapter rules run only at T7 boundaries and never own nodes or independent clocks. Use T31 sector ticks for Solar Furnace, Ghost Fleet and Event Horizon, with Heliostat, Pale Admiral and The Anchor at tick 7200. Cap active emitters, cloaked ships, wells and projectiles within T16. Cache art outside flight and retain no unbounded history.

**T34.** In Event Horizon, cap combined well acceleration, handle zero separation without division and apply steering only to nonzero input. Clamp speed and arena position after adjustment. Never carry steering into release or retry. Sweep both projectile teams between successive positions along curved paths. Maintain reachable firing lanes through polarity changes.

**T35.** Version 0.4 used Android version code 4. Version 0.5 uses code 5 with the same package identity and adds A46 to A56. Check A39 to A45 and the technical portions of A46 to A55 on integrated builds before step 7. Track T12 release hardware separately and use step 7 for A56. Run all 108 rank-1 pilots at up to 360 units/s with 0.2 s reaction, without damage overrides. Compare peak entities and tick cost with the original routes. Retain T12 phone and double-shot gates. Inspect running Web and Android saves across reload and process restart, fresh and returning maps, locks, records, loss tips, medals, logs, warning/live states, boss openings and finale. Exercise double taps, Back, pause, foreground, Retry and Replay. Check 360×640 and 360×800, large text, cutouts, grayscale, mute, 48 dp targets, 4.5:1 text and 3:1 critical graphics. Inspect site loading and errors at 390 and 1280 px. Verify the packed site under existing publishing rules.

## Arcade and combat changes in 0.5

**T36. Navigation and attempts.** Main owns the active attempt separately from hangar choices. Open Arcade from the hangar, then a challenge detail, Colors or Playtest. Route input only to the front page. Back unwinds one page. Reject duplicate actions and stale results. Pause offers Resume and End run with separate Cancel and Confirm targets. Clear drag, timers, effects, sound and obsolete result state on transitions. Only Campaign may reach story, progress or debug unlock paths.

- Freeze mode, route, loadout and recipe at launch. Use an injectable system UTC day on Daily entry, display YYYY-MM-DD UTC and pin the versioned 12-day rotation through Retry and Replay. Show the drive breaking for 90 ticks on Daily victory, then show time and best. Neither challenge uses the campaign convoy or dispatch. Hold a loss for 48 ticks before enabling actions.
- For Endless, count each win once. At positive hull show a pausable lap card, then create a fresh encounter under R70. At zero hull end immediately with the lap counted. Compare completed laps first, then current sector 1 to 4 or boss 5, with zero for no unfinished lap. Ignore elapsed time. Save only on legitimate defeat. End run awards nothing, including during victory.

**T37. Attack variations.** Keep T7 as the only simulation clock. Apply challenge presets to fresh difficulty builds, never shared resources. Vary post-opening twin spread and Deadbolt gap order while retaining the first centered gap, the 80-unit minimum opening and reachable spacing. Keep all campaign schedules except these specific changes:

- Only fill measured approach gaps in Launch Rail and Relay Crown after onboarding. Preserve R46 through 0:34, introductory gates, sector times, both pickup paths, encounter limits and previews. Update affected tentative schedules and counts alongside tuning. Earlier counts describe the baseline until revised.
- Change Heliostat’s shield sweep after two openings. Vary the Pale Admiral’s fan width and change the Anchor’s fan as arms break. Commit the attack geometry at warning and use it through firing. Preserve warning and attack cadence, safe width floors, recurring openings, T34 steering and rank 1 viability. No health increases or extra simultaneous threats. Check T16 on every schedule, including fragments, with one warning and at least 15 ticks of separation.

**T38. Records.** Keep the three-field campaign v1 schema and Web bridge unchanged. Derive grades from medal bits and ownership from legitimate campaign completion. Use a separate companion file and fixed Web key for Daily bests, Endless distance and equipped accent. Inject memory stores for tests. Validate exact versioned schema, bounded finite integers, unique days, allowed colors and ASCII JSON up to 4096 bytes. Fall back to stock for unverifiable ownership.

Apply T32 recovery and status rules independently. Verify temporary writes and backups before replacement. Preserve unreadable or newer records. Merge latest before comparing or announcing improvements. Minimize positive ticks per day, retain the latest seven dates in date order and maximize distance. Older clock rollbacks may be session-only. Only explicit equip changes the latest choice. Warn separately on failed durability. No per-tick I/O, trusted clock, cross-device sync or atomic simultaneous-tab guarantee.

**T39. Session notes.** Keep bounded totals and the last 20 terminal attempts in memory. Disclose truncation. Snapshot mode, chapter or lap, difficulty, craft, gun, sector or boss, elapsed simulation ticks, outcome and, for losses, lethal source and clamped 3×3 arena cell. Finish once on loss, eligible clear or confirmed abandonment. Count Endless once across laps. Attach Retry, Replay or return to the prior result before starting another. Distinguish map returns, quits and finishes. Exclude debug runs, interrupted awards and focus changes. Stop preserves the view. Confirmed Clear disables and erases. Restart discards everything. No identifiers, timestamps, paths, free text, input samples, automatic logs, persistence or transfers.

**T40. Presentation.** Use read-only accents and capped local effects driven by events. Keep T10 original art, T19 warning geometry and T26 motion. Distinguish impacts and openings by shape. Prioritize warnings and shots over debris. No hit stop, hitbox displacement or large flashes above three per second. Reuse three shot, four warning and five effects voices under T11. Credit new assets.

Use the encounter clock for feedback. The hollow hull fills from engines to nose over the existing immunity window. A loose cell opens its caps over the collection delay and gains white caps and side grips when collectible. Carried cargo keeps its caps closed. Neither cue changes an input, collision or deadline. Decode the chapter sheets before flight.

Keep the T2 arena centered. Use safe-area pages with 12-unit side padding and 8-unit button gaps. Page long text and trim preview space before shrinking controls. Show selection without relying on hue. Bound lap labels in the stage slot. Check maximum counters, empty summaries and locked colors under T35.

## Audio

**T11.** Sound follows the rules and never drives them.

- Import the original short WAV effects as QOA and keep the music as Ogg Vorbis. Use separate Music and Effects buses, with the main output peaking below 0 dB.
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
| Changing fighter from the map after a run | The next launch uses the new fighter at rank 1. Open chapters remain available | 6 |
| Two standard hits on one tick, or within a second | One hull point lost; both hitting shots are removed | 2 |
| Same-tick heavy shell + standard hit/body/beam | One hull hit with the single highest damage (2), never 3; all hitting shots removed | 2 |
| Swipe faster than the top speed, then stop | The fighter covers the limit each tick, drops the rest and stops with the finger | 6e |
| Slug overlaps two light targets, or one target for several ticks | Two hits on two targets at most, one each | 6e |
| Slug hits a bulwark, tower or Deadbolt | It stops there | 6e |
| Pause or Retry in the middle of a burst | Resumes at the same round. A new run starts with a full burst | 6e |
| Easy, Normal or Hard after any other in one session | Each run reads its own values. The shared resources never change | 6e |
| Hangar arrow tapped quickly many times | One step per tap, wrapping around | 6e |
| Heavy shell from 3 hull / 2 hull / 1 hull | 3→1 hull with 60 ticks immunity / 0 hull LOST / 0 hull LOST; loss frame cause is `heavy_shell` with the lethal shot held | 2, 5 |
| Heavy shell while immune | No hull loss; shell is marked passing and shows one local immune glint | 2 |
| Battery at x300 fires | Warning, charge light, active beam and collision all use `center_x = 300`, `top = 150`, `width = 40`; no lane snapping | 4 |
| Clamp beams | Left uses muzzle (90, 140), right (270, 140), `width = 48`; escape is x ≤ 51 or ≥ 129 (left), x ≤ 231 or ≥ 309 (right); crossing an active beam is swept | 4, 5 |
| Carriage battery warning | Locks x on warning tick, beam uses that locked muzzle and width 40, stays put through strike, resumes on strike end tick | 4 |
| Twin-arc sentry muzzles | Two shots spawn at (-12,+21) and (+12,+21) from `enemy_muzzles`, `prev_position = position`, velocities equal flash directions | 4, 5 |
| Tower aim snap and lock | Base angle snapped to 5° within ±60° (rail) or ±25° (siege), locked through charge and fire while tower scrolls; muzzles and directions reuse that lock | 4, 5 |
| Turret or Siege destroyed mid-charge | No `turret_fired`, no shots, charge light disappears | 4 |
| Rail Turret destroyed mid-sweep | Rounds already out keep flying, the remaining ones never fire, and every lamp goes out | 6d |
| Pause mid-sweep or mid-pinch | Resumes with the same ticks left to each round and the same locked directions | 6d |
| Retry after a loss mid-sweep | A clean W1 with no rounds, lamps or pending barrels | 6d |
| Rail Turret shots | 3 shots, kind `turret`, speed 210, radius 5, damage 1, directions base -15/0/+15, one every 10 ticks from the 3 live rotated rounded muzzles, outer barrel first | 4, 5, 6d |
| Large Asteroid cracks | Cracked art shown at health ≤ 5 of 10; no rule change until destroyed | 3, 4 |
| Large Asteroid destroyed | Splits into 2 Small (3 HP) at `pos ± (14, 0)`, x clamped 20..340, `prev_position = position`, drift `(vx ± 38, max(vy+45,110))`; `asteroid_split` event; parent body removed; net +1 body | 3, 4 |
| Large Asteroid destroyed at 1:50 CALM | CALM clears enemies before any fragment can remain; no split fragments in the new arena | 4 |
| Asteroid or Large Asteroid shot overlap | Front-most target by y takes the hit as before; asteroid has normal priority | 3 |
| Tower / asteroid body contact | Solid like every enemy: 1 hull once per continuous ram, enemy intact; asteroids never shoot/count armed | 4 |
| Any charged attack first warning | Muzzle origins are on screen, inside arena and clear of HUD/Pause; plain sentry ≥150 ticks, twin-arc ≥90 ticks, battery ≥60 ticks, tower ≥60 ticks after entry | 4, 5 |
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
| Carriage battery destroyed mid-warning | Emitter beam canceled, no strike, no further movement | 4 |
| Twin-arc sentry destroyed during flash | Neither shot fires and both lights disappear | 4, 5 |
| Twin-arc sentry at a lane edge | Pinch: each line clamped to 70° from down. Spread: base aim clamped to 70°, pair symmetric ±14°. Every direction points down, each shot from its own muzzle | 4, 5, 6d |
| Twin-arc sentry lock and fire | Warning `muzzles`/directions equal spawned shot origins/velocities, one fire tick | 4, 5 |
| Bulwark takes damage | 12 health, dies on 12 damage; its body hurts the fighter once per continuous ram | 3, 4 |
| Slug 3-damage hit on 1 health | One kill, one drop, no extra effect | 3 |
| Rapid cell pickup mid-alternation | Next scheduled volley uses new rank, parity continues | 3 |
| Rapid after Retry or Replay | Parity resets to the left side | 3, 6 |
| Escort skiff pause | Holds 60 ticks at y 221.1, resumes, cell drops and can be collected, gone before W8 | 4 |
| Sector boundary tick | `sector_entered` and chime once at 1200, 3900, 6600 only | 4, 5 |
| Sector boundary while paused | Encounter frozen, no chime until resume reaches the tick | 2, 4 |
| Debug boss shortcut | Sector index 3 of the selected chapter from tick 0, no route chime | 5 |
| Log open, tap Launch or Back behind it | Nothing happens, stays on `MAP` with log open | 6 |
| Close or Back with log open | Log closes to `MAP`, map actions work again | 6 |
| Fresh map or new run | Log closed, Route tab, sector 0, Scout selected | 6 |
| Threats tile selected, switch tabs, return | Same tile remains selected within the open log; one tap per tile, no PREV/NEXT | 6 |
| Threats tile selected, Close/Back/screen change | `log_threat` resets to `&"foe_scout"` | 6 |
| Mode selected, then Retry or Replay | Same craft and mode, parity reset, rank 1 | 3, 6 |
| Map or log opened before a clear | Locked chapters cannot be launched, even through a stale touch | 6k |
| Chapter cleared, then app restarted | Restore the highest unlock, medals and records, or warn when storage is unavailable | 6l |
| Both clamps reach zero on one tick | One phase change. The left counts as broken, the right stays shut until victory | 5 |
| Shooting the drive in phase 1 or while closed | No damage, no damage flash | 5 |
| Drive and last hull point on one tick | Win | 5, 6 |
| Retry or Replay tapped twice | One new run | 6 |
| Pause or Back during the victory sequence | Freezes, then finishes on Resume | 6 |
| App closed by Android | Opens in the hangar with the Rail Sweeper, Twin and Normal, only Launch Rail open | 6, 6e |

Accounts, permissions, network failure and hostile input don't apply. The game takes only touches and reads only files it ships with.

## Checks

**T14.** One command runs all tests and exits nonzero on failure:

```sh
godot --headless --path game --script res://test/run_tests.gd
```

- **Rule tests** drive `Encounter` through `step` and read its public state. Expected values are literals from the PRD or this page, not read from the tuning resource. A test about a tentative value passes its own small stage data, so tuning doesn't break it.
- **One flow test** loads the real `Main` scene and sends touch events and lifecycle notifications: choose, mode toggle, log open, tabs, close and Back, launch, lose, retry, clear, replay, map.
- **Every fighter and mode.** Tests about damage, aim, or beating a wave or boss run once per fighter and gun mode. Tests about hull, pause and endings run with one, because those rules are shared.
- **Motion** tests step the real `Main` and read what the view would draw: frames, positions and touch areas. They also check that nothing drawn for effect outlives a run.
- **Screens** are inspected in the running game at 360×640 and 360×800.
- **Readability captures** come from the running game at both sizes, in color and in grayscale. Look at them at phone size, not zoomed in. They pass when every row does.
- **Phone checks** cover what tests can't: thumb feel, readability, sound, heat and frame rate.

| Capture | Passes in grayscale when | From step |
| --- | --- | --- |
| Emitter warning at ticks 15 and 45, with rank 3 fire crossing it | The local emitter charge is unmistakable and no lane is projected | 4b |
| The same battery or clamp during its strike, and a battery at x300 beside the right carriage | Each beam drops straight from its own muzzle with fitted width (40 battery, 48 clamp); no lane fill or connector | 4b, 6c |
| Rail Turret and Siege Tower charging and firing over Lockdown Gate | Rotated ports, locked aim, the unfired barrels of a sweep / heavy bore and grounded contact shadows read first; Heavy Siege Shell is clearly larger and higher contrast than a standard pellet | 6c |
| A bulwark ahead of a charging gun in W5, W7 and W8, and both volleys of a twin-arc | The gun's lit muzzles read in front of the shield, and the pinch and the spread look different in flight | 6d |
| Small and Large Asteroids intact, cracked and split | Drift, cracked fissure, two clean Small fragments and rocky shatter read in grayscale; asteroids never look like armed emitters | 6c |
| Field Log > Threats in each chapter at both heights | All portraits, including 15 on Launch Rail, and the selected tile read, detail stats match live tuning, tap areas clear cutouts and neighbors at 1.25 scale | 6c |
| Enemy shot and cell over the rail, an active beam and an explosion | The shot reads first and the cell looks hollow | 9 |
| Drive wall with its natural gap | The gap reads as safe from the red pellets themselves, not as another warning | 5 |
| Each fighter, level and fully banked both ways, over the lightest and darkest scenery | Its outline and bright center stand out, and light and shadow keep their direction | 8, 9 |
| Hangar with each craft, each mode and each difficulty | The outlines differ, and the selected mode and difficulty are obvious without color | 6e, again in 9 |
| HUD over the lightest scenery, and with Deadbolt on screen | Text is sharp, meets 4.5:1, covers no clamp or drive, and the progress strip reads across all four sectors | 5, again in 9 |
| Four sector backdrops with the new subtypes and twin-arc muzzle flashes | Threats, lit barrels, shots and cells read first over every sector | 6, again in 9 |
| Field Log tabs and selected sector pin | Active tab, selected sector and Close stay clear, with text at 4.5:1 | 6, again in 9 |
| Dispatch and map after each clear | Two-blink payoff and progression remain legible with sound off. The last clear has no next chapter | 6k, again in 9 |

Outlines of enemy shots, cells, local charge cues, active beams and the fighter's bright center need at least 3:1 contrast with what is next to them. Either the light part or its dark edge can provide it. That matches [WCAG's level for graphics](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html). If one fails, darken the scenery before changing the threat. These checks prepare for A7. They don't replace asking someone new.

**T18.** The opening check runs in a debug build of the real game, so nothing made for it is thrown away.

- One debug shortcut starts at W1 with the fighter picked by the debug switch. At 0:34 it stops stepping, waits as long as `LOST` does, then shows **Retry**. Retry creates a new encounter, exactly as in the finished game.
- It prints each event with its tick: first drag, sentry flash, hull hit, each enemy destroyed, cell collected, and Retry. That gives the observer times without a stopwatch.
- The shortcut and the log are absent from release builds, like the other debug shortcuts.

GitHub Actions runs the whole suite on every pull request to `main` and every push to it, in four parallel parts (T29). The command above is the same gate on a PC.
