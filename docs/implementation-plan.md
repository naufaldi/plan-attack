# Break Orbit: implementation plan

The [product requirements](prd.md) and [technical requirements](trd.md) define the [agreement](prd.md#the-agreement). This plan lists the build order and what to check. The [development guide](development-guide.md) gives the commands. Steps 1 through 6f cover Launch Rail, the hangar and combat. Steps 6g through 6j cover both exports and Cloudflare Pages. Step 6k completed the evacuation. Steps 6l through 6n extend it to six chapters. Step 6o adds Arcade and provisional combat polish. The five-player test in step 7 is still open.

Steps 1 to 6 use plain shapes. Step 4 starts with the first thirty seconds, so they can be tried before the later waves and the boss exist. Step 7 decides whether the whole fight is fun. Only then does anyone draw final art.

```mermaid
flowchart LR
  S1[1 Phone] --> S2[2 Flight] --> S3[3 Cells] --> S4a[4a Opening] --> S4[4b Waves] --> S5[5 Deadbolt] --> S6[6 Endings] --> P[6l Progress] --> C[6m Rescue] --> V[6n Acceptance] --> O[6o Arcade] --> S7{7 Fun?}
  S7 --> S8[8 Ten seconds] --> S9[9 Art] --> S11[11 Handover]
  S8 --> S10[10 Sound] --> S11
```

The chapters in 6m can run in parallel after the shared interfaces are stable. Steps 9 and 10 can also run side by side. Before step 1, try the [paper flight](development-guide.md#1-try-the-flight-on-paper). It takes a few coins and can change the plan for free.

## Rules for every step

- **Done** means the listed result was seen in the running game, the test command passes, and the change is merged through a pull request.
- Write the step's tests with the behavior, one per outcome listed. Extend an existing test before adding another. Where the result depends on damage or aim, run it once per fighter. Also cover the [edge cases](trd.md#edge-cases) (T13) marked with that step's number.
- Every step that changes the screen shows inspected before and after captures at 360×640 and 360×800, same moment and steps. The previous build is the before. A new screen has none, so say that.
- Every step that changes screens or flow gets one independent review of the exact diff and its evidence. The reviewer checks only the gaps and doesn't rerun valid proof.
- An agent can build, test, capture and export. Checks marked **Phone** need a person's hand on a real device. Until they happen, report them as not verified.
- Each issue cites the requirement IDs it delivers. Work that no ID covers is a scope change: get Naufaldi's agreement, then update the spec and the issue before building it.
- If a check fails, fix that step before starting the next.
- Someone can see the game for the first time only once. Keep a list of who has seen what. Nobody who saw the opening, a build or a video of the game counts as a new player in step 7.
- Tune only tentative values, in this order: warning clarity, escape room, timing, speed, health. Change one value per test round.

## Part one: is it fun?

### 1. Run on a phone

**Result:** a portrait scene with a triangle opens on an Android phone, and a change shows up after a rebuild. Covers R34 and T1 to T4, T14.

**Build:** `game/` project with the TRD's screen, renderer and Android settings, `Main`, an `Encounter` that only counts ticks, the test command and a debug export preset. **Needs:** nothing.

**Proof**
- The test command passes with a tick test and exits nonzero when a test is broken on purpose.
- Captures at both sizes show the same arena, with extra scenery on the taller one.
- **Phone:** the scene fills the screen upright. Record the model, Android version and any black margin.

### 2. Fly, get hit, pause

**Result:** one thumb controls the ship reliably, and an interruption costs nothing. Covers R1 to R5, R20, R35, R36 and T8. Use Latch's rank 1 gun. Flight and damage are the same for both fighters, so nothing here needs repeating.

**Build:** drag, flight limits, automatic fire, one target, one slow enemy shot, hull, immunity, Pause and Resume, HUD. **Needs:** 1.

**Proof**
- Given Latch at rest, when a finger lands anywhere and lifts, then Latch hasn't moved and is still firing.
- Given Latch at an edge, when a drag goes 100 units past it and 10 back, then Latch moves 10 back.
- Given two solid-hull hits under a second apart, then hull drops from 3 to 2. A graze outside the solid hull, on the outer wing tips or exhaust, costs nothing.
- Given the app loses focus with a shot in flight, when it returns, then nothing has moved until Resume.
- **Phone:** regrip at both edges, dodge with the thumb below the ship, then lock and unlock.

### 3. Collect the cells

**Result:** a player sees either gun grow and can ignore it safely. Covers R6 to R9, R39, R44 and T17.

**Build:** two `Fighter` resources, two skiffs, cells, three fire patterns for each fighter, the GUN label, the single and joined hit sparks, placeholder sounds. Add a debug-only fighter switch, absent from release builds. The real choice arrives in step 6. **Needs:** 2.

**Proof**
- In either fighter, collecting neither cell, only the second, or both ends at rank 1, 2 or 3.
- Against a clamp-sized target at rank 1, a centered Sweeper and a centered Latch do equal damage. A Sweeper with one barrel on target does half.
- Against a scout-sized target 20 units off center, the Sweeper destroys it in three volleys and Latch misses.
- A skiff destroyed at the top edge of the flight area leaves a cell that shows for half a second before it can be collected.
- Captures show the joined spark and each single spark, in color and grayscale.
- A cell collected between shots changes the next shot and leaves those in flight alone. A hull hit leaves rank alone.
- Captures show all three patterns of both fighters and a cell beside an enemy shot, in color and grayscale.

### 4. Join the nine waves

Build this in two parts. The opening needs only scouts, one sentry at a time and the skiff from step 3, so it is the earliest point where a new player's reaction tells us something useful.

#### 4a. Fly the opening

**Result:** the first thirty seconds can be played and retried on their own in plain shapes, in either fighter. Covers R43, R46, T18, A15 and a sketch of R45.

**Build:** W1 to W3 and the first two scout pairs of W4, scouts, the sentry, the scrolling rail, and the debug opening build with its Retry. Add one still map picture in grayscale shapes at 360×640, with no text. It isn't the map screen, which comes in step 6. **Needs:** 3.

**Proof**
- W1 shows crossing scouts and a sentry together. A sentry destroyed before or during its flash never fires.
- Parked at x 95, y 520 through W2 with hits ignored, the Sweeper with Twin destroys all three scouts and Latch with Spear destroys none. Slug can correct its launch angle under T22.
- A rank 2 fighter parked at the starting position destroys both scouts of W4's first pair with its side shots before 0:34, in either fighter.
- Retry at 0:34 starts at W1 with the same fighter, hull 3, rank 1, the skiff due and nothing left over. The finger that tapped Retry doesn't steer.
- The map sketch shows the convoy, the broken rail and Deadbolt without any text.
- Notes from the early check below, or a list of what it would have shown, marked not verified.

**Recommended early check.** Before starting on Deadbolt, let up to three new people try the opening, using the [opening script](development-guide.md#check-the-opening-early). It is cheap now and expensive after the boss is built. It isn't a gate. If nobody is available, record each question below as not verified and carry on with step 4b. Step 7 still asks five new players about the whole stage.

The opening cannot be ended by the parked start through 0:34 and ends on a single button; a pilot who deliberately rams an opening scout can now lose earlier. Someone who puts the phone down has told us something. Someone who taps Retry hasn't proved they'd come back. If a check does turn up a problem, change one thing from this table.

| Watch for | Encouraging sign | If not, change this first | Then this |
| --- | --- | --- | --- |
| Do they know what the map is about? | Most say people are stuck and a ship is in the way | Make the break in the rail bigger and darken everything else | Move the convoy closer to the rail. Don't add words |
| Can they steer? | Everyone moves on purpose before the first shot lands, at about 0:07 | Check for lost touches (T8) | Bring Naufaldi a drag hint. It is new screen text, so it's a scope change |
| Do they learn the flash? | Most avoid or silence the W2 sentry and say the flash is the warning. If someone destroyed both sentries before they flashed, judge their next run | Brighten the muzzle as the shot charges | Lengthen the flash to 0.8 s, then slow the shot |
| Do the guns feel different? | Most describe it after flying both, without the words from the fighter screen | Make the trails and hit sparks clearer | Adjust W2's columns within [their limits](trd.md#spawn-list) |
| Do they notice the upgrade? | Most say their gun changed and what caused it | Make the cell and the new barrels clearer | Slow the skiff, or bring W4's first pair closer to the pickup |
| Do they lose interest? | Most start again before anyone speaks. Weak evidence, for the reason above | Ask why, then fix the reason. If they were bored, close the gap where they stopped steering. If they felt cheated, fix that warning | Shorten the opening's quiet moments. Don't reach for art |

A change to the map or the first dodge needs someone new to judge it. The same people can judge changes to gun feel. An agent or Naufaldi playing it is useful, but it isn't a new player's reaction, so don't record it as one.

#### 4b. Join the rest

**Result:** the two-minute approach plays the same way every time and is fair with either basic gun. Covers R10 to R12, R41 to R43, T9 and T16.

**Build:** the rest of the spawn list, batteries, local charge and lane-beam attacks and the W9 calm, added to the opening from 4a. Build and try each wave alone first. **Needs:** 4a.

**Proof**
- Stepping through 1:50 produces the listed entries at the listed times, the same at rank 1 and rank 3 and in both fighters.
- At no tick are more than six enemies or two armed enemies present, and no two warnings overlap, when nothing is destroyed.
- A battery destroyed mid-warning never strikes. A pause mid-warning resumes with the same ticks left.
- At 1:50 no enemy, shot, cell or lane stripe remains, and the previews do no damage and stay local to the clamps.
- In each fighter, a scripted rank 1 run that avoids enemy bodies and reacts after warnings reaches 2:00 without losing hull. Fast drags across shots, bodies or active beams cannot tunnel; one continuous ram costs one hull point; a parked opening survives to 0:34 while a deliberate crash can lose earlier.
- **Phone:** one recorded run from W1 to W9 at rank 1 in each fighter.

### 5. Build Deadbolt

**Result:** a two-phase boss that can be read without sound and beaten from either side in either fighter. Covers R13 to R16, T6 and T7.

**Build:** clamps first, then the tilt, then the wall and drive. Add debug-only shortcuts for "start at boss" and "rank 1/2/3", absent from release builds. **Needs:** 4, for its lane beams.

**Proof**
- Breaking the left clamp and breaking the right each stop both guns and expose the drive.
- Hits on the drive in phase 1, or while it is closed, leave its health unchanged.
- The gap stays put while a wall is falling and has moved by the next one. The drive warning is local to its housing; the wall gap is read from the red pellets, leaves pellets on both sides for all six gap centers, and keeps at least an 80-unit clear path.
- When the drive and the last hull point go on one tick, the outcome is a win. Both fighters and all four modes win from either side at ranks 1 and 3; a scripted one-barrel Sweeper still wins at rank 1.
- Scripted rank 1 and rank 3 fights end in a win in both fighters. Record the four lengths, and the shots landing in each opening from y 220 and y 520, against the TRD's paper numbers.
- A scripted Sweeper that lands only one barrel still wins at rank 1. Record its length.
- Captures cover both clamp warnings, the tilt, the wall, and the drive open and closed.

### 6. Connect the endings

**Result:** a complete game loop, from choosing a fighter to seeing the next destination, with a clean restart. Covers R16 to R21, R23, R37, R38, R40, R45, T5 and T15. This is the riskiest step, because old state can leak into a new run.

**Build.** The hangar, briefing, launch, loss hold, Retry, the convoy sequence, Chapter 1 clear, Replay, Map and Back handling. Step 6k replaces the original Scrap Belt preview with a playable route. Requires step 5.

**Proof**
- The flow test chooses the Rail Sweeper, then plays launch, both cells, loss, retry, win and replay in the real scene. After each restart it finds the Sweeper, hull 3, rank 1, both skiffs due, the clock at 0:00 and no leftover shot, lane attack or touch.
- After clearing Launch Rail, return to the hangar, pick Latch and launch again. The gun starts at rank 1 and Scrap Belt stays open.
- A cold start selects Rail Sweeper with Twin on Normal. Only Launch Rail is open.
- Double taps on Launch, Retry and Replay start one run.
- A thumb put down during the launch drop steers from 0:00 with no jump. A finger left on Launch doesn't.
- The convoy, the broken rail and Deadbolt remain readable in grayscale with the text covered. Replay uses the same picture.
- Captures of the fighter screen show Latch landing one hit and the Sweeper landing two smaller ones on the same scout.
- Pausing the convoy sequence and resuming still reaches Stage 1 clear.
- A verifier separate from the builder accepts the evidence.
- **Phone:** choose, lose, retry, clear, replay and return to the map in one sitting. Take a call mid-warning and press Back on every screen.

### 6b. Expand Stage 1 variety and lore

**Result:** Stage 1 offers four named route sectors, four enemy subtypes with an escort skiff, two gun modes per fighter, an unobtrusive boss progress strip, an optional Field Log and a clear epilogue. Covers R47 to R52 and T20 to T24. Stage 1 stays the only playable stage. **Needs:** 6. Art and sound work can overlap 8 to 10 once the style is approved.

**Build:** sector data, boundaries and backdrops in `LaunchRail` and the views, subtype variants in the spawn list and `Encounter`, `Fighter` mode tables and the `Encounter` firing schedule, `Main` and `HUD` state for gun mode and the Field Log overlay, HUD progress strip, epilogue copy, original sprites and ordnance, and procedural cues for alternate modes and sector changes.

**Proof:**
- Step 6c revises the later waves, and step 6d replaces that schedule. Every fighter, rank and mode uses the same scheduled entries (44 when 6c was built). W1, W2, the first skiff and the first two pairs of W4 keep their original timings.
- Pressure ceilings and warning spacing hold across W1 to W8 when nothing is destroyed, including twin-arc flashes and carriage warnings.
- Each subtype behaves as T21 says. Twin-arc aim is symmetric, stays pointed down and matches its fired shots. Destroying a twin-arc sentry mid-flash fires neither shot. Destroying a carriage battery mid-warning cancels its lane beam. The W7 escort pauses, drops a collectible cell and is gone before W8.
- All four modes deal 10 DPS at rank 1 and 20 at rank 3. Diagonal volleys keep their 12-tick cycle in every mode. Scripted rank 1 and 3 boss fights win from both sides in all four modes. A rank 1 pilot that avoids enemy bodies and reacts after warnings reaches 2:00 unharmed in all four.
- Enemy warnings stay local to their emitters: no projected lane fill, outline, hatching, safe-lane band, brackets, pip or gap marker is drawn. Harmless calm previews stay local to the clamps, active beams appear only during damage, and immune overlaps show a local glint.
- `sector_index()` and `sector_entered` follow ticks 1200, 3900 and 6600. The debug boss route starts in Clamp Head. The progress strip stays clear of Deadbolt and cutouts at 360×640 and 360×800.
- The flow test toggles a mode, opens the log from Log and a sector pin, switches tabs, closes with Close and Back, then launches. Map actions behind the log do nothing. Retry and Replay keep fighter and mode.
- Clear shows the epilogue and opens Scrap Belt for this session. A fresh start resets the unlock.
- Captures cover the map, Field Log tabs, sector backdrops, new subtypes, alternate mode patterns, progress strip, clear and chapter selection at both viewports in color and grayscale.

### 6c. Mounted guns, asteroids and the Threats roster

**Result:** every Stage 1 attack warns, spawns, draws and hits from its own visible emitter muzzle with fitted beam width; anchored Rail Turrets and a Siege Tower add rotated patterns and a fair 2-hull heavy shell; Small and Large Asteroids drift, crack and split; and Field Log > Threats becomes one illustrated 15-tile selectable roster with live stats. Covers R5, R11, R13, R27, R31, R41, R42, R49, R51, A23 to A26 and T7, T9, T10, T13, T16, T19, T21, T23, T24. **Needs:** 6b.

**Build** the new gun positions, beam widths, tower movement, shell damage and asteroid splits in `LaunchRail` and `Encounter`. Fit W4–W8 into T16. Use a test pilot that reacts to visible hazards. Connect those same gun positions to the pixel art and sounds. Give each threat a portrait, stats and a counter in the Field Log. Export the signed Android debug build.

**Proof:**
- Docs match `LaunchRail` literals and the actual final W1–W8 schedule. At 6c that was 44 scheduled entries, 270 health and 19 warnings, with a scheduled peak of 6. Step 6d supersedes these numbers.
- Every battery, carriage battery, clamp, sentry, twin-arc sentry, Rail Turret and Siege Tower warns, spawns, draws and hits from `enemy_muzzles` / `clamp_muzzle` with fitted widths 40 and 48; zero projected aim lines, lanes, arrows, connectors or gap markers. A battery at x300 strikes x300, clamps strike from (90, 140) and (270, 140), twin shots leave their two muzzles, and tower shots leave rounded rotated pixel muzzles.
- The towers scroll at 40 units/s, turn in 5° steps and lock their aim through release. Breaking one cancels its charge. At full hull a heavy shell leaves one point and 60 ticks of immunity. At one or two points the loss frame retains the shell. Simultaneous hits cost at most two. Verify that the shell stands out in grayscale.
- Both asteroid sizes drift and crack at half health. Destroying a large one spawns two small ones with `prev_position = position`. Neither size fires. All debris clears at 1:50.
- T16 pressure tests with true final stage data pass in every fighter and mode; the flank pass in 6d supersedes the original W3 and W4a counts. A rank 1 warning-only pilot reaches 2:00 with 3/3 hull in all four modes; Deadbolt is beaten at ranks 1 and 3 from both clamp sides in all four modes under muzzle-aligned clamp beams, and a one-barrel Sweeper still wins legitimately from a beam-safe position.
- Field Log > Threats shows the 5×3 grid in the decided order with one labeled live-stat detail, no PREV/NEXT, selection kept across tab switches and reset on Close/Back/screen change, tiles ≥48 dp at 360×640 and 360×800 including 1.25 scale and cutouts, and all map inputs blocked behind the log.
- Inspect desktop captures at 360×640 and 360×800 in color and grayscale and check the signed debug APK in the Android emulator. Credit each new sheet and sound cue.

### 6d. Arcade pass

**Result:** from 0:34 to 1:50 the guns live long enough to shoot, and their shots make the player move, while the opening stays as gentle as it was. Covers A27, with R10, R12, R41, R49, A23 and A24 and T7, T9, T13, T16, T19, T21 and T24. **Needs:** 6c.

**Build:** in `LaunchRail`, the new health values, `twin_sentry_health`, the 15° sweep and its 10-tick gap, and the W4 to W8 spawn list. In `Encounter`, the pinch before each spread and the one-barrel-at-a-time sweep. In the view, lamps that stay on until their barrel fires, drawn above every enemy body. Update the Field Log copy. Add `test/bounded_pilot.gd`, a pilot with a speed limit and a reaction delay that reads only what is on screen.

**Proof:**
- The schedule matches T9: 51 entries, 373 health and 37 warnings at the listed ticks, the same in every fighter, mode and rank. At most six scheduled and two armed. Each warning starts at least 15 ticks after the last round, beam or shell before it.
- Keep W1, W2, the skiff and both W4 drop pairs. The two new flanks keep the collecting hunter's W3 lull within three seconds. The third sentry fires at 1986 in all six parked runs, with only two hits through 2040. Check the mirrored dive alongside the twin at tick 2591, locked aim through recoil and HUD spacing at safe width 320.
- In every mode, the pilot that chases guns without dodging loses at least three hull points before 1:50. Count attacks separately over the full approach as described in A27. Check parking at 20 positions across the arena from 0:34, starting at rank 1 or 2.
- In all four modes, the bounded pilot reaches 2:00 with full hull at rank 1 and wins from either clamp. Catching both cells, it reaches 2:00 at rank 3 with full hull. None of these runs edits hull, health, rank or position.
- Destroying a turret mid-sweep or a twin-arc mid-flash cancels what it hasn't fired. Pause, Retry and a loss mid-sweep leave nothing behind.
- Captures at 360×640 and 360×800, in color and grayscale, show both twin volleys, the unfired lamps, and the lit gun behind each bulwark.

The two to four tries goal is for step 7. If a value has to move, change one at a time in the order given there.

### 6e. Third fighter, difficulty and the hangar

**Result:** a player compares three craft in a live hangar, picks one of its two guns and one of three difficulties, and that choice holds from the map to Replay. Covers R53 to R55 and A28 to A31, with T25. **Needs:** 6d.

**Build:**
- `Fighter` owns hull, top speed, burst, angle and pierce values. Add Viper with Burst and Spread. Slug passes through one light target.
- `Encounter` limits a swipe to the craft's top speed and never saves the rest.
- `Difficulty` builds a fresh `LaunchRail` for each run. Normal is step 6d's stage, value for value. Easy and Hard have their own schedules.
- The hangar bay runs a small `Encounter`, so it shows the real gun. The HUD shows up to five pips.

**Proof:**
- Rule fixtures from earlier steps use a three-hull craft with no speed limit, so one drag can place it. New tests cover the real hull and speed of each craft.
- A swipe in 16 directions stops at 8.5, 10 or 12 units a tick. A small drag is exact, and nothing coasts.
- Burst timing, the Spread fan and the Slug's second target are tested tick by tick, including pause and Retry.
- Playing Hard, Easy, then Normal in one session leaves Normal unchanged: 51 entries, 373 health, 37 warnings. All three schedules stay inside T16.
- All 18 combinations of craft, gun and difficulty reach 2:00 at rank 1 with the bounded pilot and beat Deadbolt through either clamp.
- Hits taken without dodging, and the movement needed to dodge, both rise from Easy to Normal to Hard.
- Captures at 360×640 and 360×800 cover the hangar, map, Field Log, HUD, launch, flight, victory and loss.

### 6f. Motion

**Result:** dodging, changing fighter and every page, launch, boss and ending move smoothly, and the rules don't notice. Covers R56 and A32, with T26. **Needs:** 6e.

**Build:**
- `motion.gd` holds the curves, spring, glider and flight lean. `ArenaView`, `HUD` and `MenuView` step them from `Main.advance_tick()`.
- The hangar becomes a turntable that follows the tapped side. Selection marks, bars and pages glide.
- Flames, exhaust and lean answer all directions. Leaving enemies power down and clear the view. Deadbolt arrives, its rack slides in and its shutters slam.

**Check:**
- A tick-by-tick record of ship, hull, rank, phase, outcome and shots is identical before and after on all three difficulties.
- `--only=test_motion_` covers lean, engines, switching, reversing, touch areas, pause, reset, launch, leaving enemies and Deadbolt's arrival.
- Strips of consecutive moments at 360×640 and 360×800, plus two recorded clips, are looked at by eye. Settled screens match the ones from 6e except where the motion pass lists a change.
- Frame times on a phone are still part of T12.

### 6g. Download site

**Result:** a visitor sees the game, and can get the Android test build from a static site. Covers R57 and A33, with T27. **Needs:** 6e.

**Build.** Use `site/`, `tools/site.ps1` and the credits for the game art and UI SDK. The landing page introduces all three flights, their four sectors and the limits of the test build.

**Proof:**
- The download through the page has the size and SHA-256 the page shows, with JavaScript on, off, and with the CDN blocked.
- A wrong APK, a missing file and a leftover token each stop the build.
- Captures from 320 pixels wide to ultrawide. Keyboard focus, contrast, 200% zoom and reduced motion are checked in the running page.

### 6h. Play in the browser

**Result:** the same game runs in a browser from the hangar to Retry. Covers R58 and A34, with T28. **Needs:** 6g.

**Build:** the `Web` preset, the pause and touch-size changes in `game/`, and the play page.

**Proof:**
- The interruption tests also send the window's focus notification and stop on the same tick.
- One run with a mouse and one with touch reach flight, loss, Retry and the map. One tap makes one step in the hangar.
- Hiding the tab, leaving the window and pressing a page button each pause the run.
- A blocked download and a browser without WebGL 2 each show their message and the APK.
- **Phone:** open the site in a phone's own browser. Speed, heat and sound there are unknown until then.

### 6i. Publish to Cloudflare after a merge

A successful push to `main`, including a merge, publishes that commit’s browser build and APK to [Cloudflare Pages](https://break-orbit.pages.dev/). T29 describes the jobs and credentials. The existing Netlify site receives no updates.

Use `.github/workflows/site.yml`, the locked Wrangler package in `.github/cloudflare`, `tools/check-live.mjs` and the certificate check in `tools/site.ps1`.

**Proof:**
- A pull request runs the tests and Windows exports, then verifies the Pages package on Linux using a loopback server. The deploy job is skipped.
- A wrong certificate or damaged package stops publication. Neither signing nor Cloudflare credentials reach the pull request or the packaging job.
- **First merge:** the run's live check passes, and the APK still has the known certificate.
- **Later:** repeating an older `main` run after a newer one publishes nothing.

### 6j. Package the game for Pages

The complete site runs on Cloudflare, including both files that exceed the per-file limit. Follow T30. Start with the web game and APK from steps 6g and 6h.

`tools/cloudflare.mjs` prepares the Pages directory. The worker in `cloudflare/` returns the compressed engine and streams the signed APK from its parts. The deploy job uses the checked package directly.

**Proof:**
- Packing the same build twice gives identical files. A disallowed file type, second APK or missing engine file stops it.
- On this PC and on the live address, `check-live.mjs` passes. The APK and `index.wasm` answer GET and HEAD with the right headers, 404 for a wrong name and 405 for POST.
- **First publish:** one browser run on the live address goes from loading to the hangar and into flight, and one press downloads the APK.

### 6k. Finish the evacuation (completed, session rules superseded by 6l)

Expand the stage loop into three playable chapters. R59 to R61 and A35 to A38 cover the story, rules and delivery. Keep the Launch Rail combat schedule intact.

1. Make chapter choice and the highest unlock session state. Test a locked launch, both unlocks, switching craft, replaying an earlier stage, retrying the current one and the final clear.
2. Teach cover in Scrap Belt before a player needs it against Shear. Test the same attack in the open and behind a wreck. Verify a missed opportunity cannot leave the boss invulnerable forever.
3. Teach the relay gate rhythm before Choirmaster. Test dark crossings and live contacts, including a fast swipe. Check that a player can read the final signal with sound muted.
4. Tie the map, log, four sector pictures, HUD number, ending and replay to the same chapter. Inspect 360×640 and 360×800. A portrait change or a button under a log must never launch the wrong mission.
5. Check each boss with rank 1 guns across all three craft, both gun modes and all three difficulties. Verify the public site offers the same campaign for browser play and Android. Simulated clears establish reachability. Step 7 covers human play.


### 6l. Add local progression and replay goals

Preserve all three evacuation chapters and their 54 rank-1 clears while extracting stage, rule and presentation interfaces. Add local unlocks, best times, medals and actionable loss feedback (A39, A40). Test fresh and persisted profiles, invalid and future formats, backup recovery, unavailable writes, stale tabs, duplicate actions and interrupted victories.

### 6m. Bring the escorts home

Build Solar Furnace, Ghost Fleet and Event Horizon against the shared interfaces. Each must pass its mechanic checks (A41 to A43), 18 rank-1 pilots and both pickup routes. Register completed chapters and their suites in order. Connect the map, Field Log, HUD, dispatch, ending and site copy. Preserve the Chapter 3 evacuation.

### 6n. Verify the six-chapter campaign

Gate version 0.4 (Android code 4) on A35 to A45 and T35. Import, run the default headless suite, export both games, pack and check the site. Inspect real touch flow, persistence, accessibility and performance. Obtain independent review before delivery. Keep publishing and human playtesting separate.

### 6o. Build and check the 0.5 candidate

Target Android code 5 and Web. Keep six campaign chapters. The Arcade pass in 6d describes earlier combat balance. R68 to R74 and T36 to T40 define the new work. Preserve prior gates. Only T37 permits changes to earlier campaign schedules and their baseline counts.

1. Freeze the requirements and shared interfaces. Capture matching baseline screens, tick cost, peak entities and approach gaps before edits. Exercise v1 fixtures and isolate test saves.
2. Build deterministic challenges, records, notes, provisional feedback and menus in parallel. Integrate rules and storage before Main transitions. Exercise real scene input, injected dates, lap boundaries, invalid saves, blocked storage and interruption cases (A46 to A51).
3. Run the default suite including T35 pilots and affected challenge combinations at the same reaction and speed limits. Play through a lap transition. Compare repeated laps, real warning paths and matched performance. Inspect grayscale, mute and a short recording for timing and mix (A52, A53, A55).
4. Export both builds, verify APK metadata and check the packed site. Exercise A54 at T35 sizes, including slow or failed load, restart, saved records, notes and explicit resume. Get independent review of the integrated changes and evidence.

List missing checks in the review PR. A technical candidate leaves A56, real phone feel, T12 release measurements, speaker checks and owner art approval open until observed. Keep iOS and Google Play upload for later. A review PR does not authorize merge or deployment.

### 7. Decide whether it is fun

**Result.** Record whether to proceed to final production after watching new players. Cover A11 to A14 and observe the transitions in A35 to A37 after the initial run.

**Do:** hand the phone to five people who have never seen any of the game, one at a time, using the [handover script](development-guide.md#8-hand-over-the-phone). Naufaldi runs this step. Don't explain the cells or the guns. Let each player choose a fighter, and note which. Record whether they retry or replay before you ask for anything, and how far into the stage they were when they lost. If someone starts another run through the map instead, note it separately and don't count it for A11. Wait silently for 20 seconds at the first result before asking questions. After open recall, have them fly both remaining craft muted.

| What happens | Next |
| --- | --- |
| Four of five explain the cell and three of five voluntarily Retry or Replay (A11) | Check A12 to A14 before step 8 |
| Players blame the controls | Back to step 2 |
| Players can't say what hit them | Fix the warnings in step 4 or 5 |
| Players understand it but stop after one run | Tune wave timing or gun feel, not art. New waves or attacks are a scope change |

Check that a first clear with any craft opens Scrap Belt and its briefing while Launch Rail stays available (A13). Record all five unlocks separately from assisted skips. Use the [PRD](prd.md) thresholds for A11, A12 and A14. Other tuning signals below are tentative. Change one thing at a time. Candidate art and audio remain provisional until their steps pass.

| Question | Good enough | If not |
| --- | --- | --- |
| Can players feel the difference? | Four of five distinguish all three after flying them muted (A12) | Check gun trails, hit sparks and movement, then retest |
| Can Sweeper pilots line up both barrels? | For four of five, at least 60% of the volleys that hit Deadbolt land both shots. The debug build counts them | Make the joined spark clearer, then narrow the barrels toward ±8 |
| Does the Sweeper drag against Deadbolt? | At the same rank, a player's Sweeper boss time is at most 1.25 times their Latch time, for most players who reach the end in both | Same as above. Don't change boss health for one fighter |
| Does the drive phase drag? | The middle rank 1 time is 45 seconds or less in each fighter | Speed the wall up toward 180 units/s and recheck the dodge. Keep drive health above 80, or rank 3 skips its third opening |
| Is the gap readable from the pellets soon enough? | At most one wall in five hits the player | Check pellet contrast, then extend the wall's fall |
| Do the two drops read? | Four of five see the first cell before collecting it. Three of five meet the second sentry's flash while going for the second cell | Move the skiff or the flash, not the health |
| Is one fighter plainly safer? | On average, hull lost before 2:00 differs by at most one point between fighters | Check which attack caused it, then tune that warning |
| Is the choice real? | When asked which they'd fly next, players don't all name the same one | Improve the preview before touching the guns. First picks don't count, because Rail Sweeper is preselected |
| Is W1 too much at once? | At most one of five loses hull in W1, and four of five describe two different enemy behaviors (A14) | Delay the first flash, then slow the shot |
| Do unarmed scouts matter? | Three of five shoot at them on purpose | Move their paths across the guns. Giving scouts an attack is a scope change |
| Is two minutes of waves too long a road back to the boss? | At least half of the players who lose after 2:00 start another run | Fix what killed them, then tighten the quiet stretches in the waves. A checkpoint is a scope change to bring to Naufaldi |
| Can players switch craft? | Anyone who asks to switch gets there through the map without help | Make the way back clearer on the map. A direct switch on the end screens is a scope change |
| Do the new screens slow players down? | Most reach flight within 20 seconds of opening the app | Shorten the text and transitions |

**Proof:** notes per player with fighter, pickups, first confusion, cause of defeat or clear time, and whether they played again. Also record a full clear at rank 1 and one with upgrades in each fighter. Save the tuned values in the project and update the TRD table to match.

## Part two: make it look and sound finished

### 8. Finish ten seconds

**Result:** the first skiff scene looks and sounds final, so the style is settled before the rest is drawn. Covers R24 to R30 for that scene, and T10.

**Build:** final Latch with banking and three gun states, Rail Sweeper and Viper level and at rank 1 so all three outlines are settled together, a scout, skiff, cell, shots, small explosion, shadow, three background layers and their sounds. **Needs:** 7.

**Proof**
- Before and after captures of the same seconds, in color and grayscale. Someone who hasn't seen it points out every threat.
- A grayscale capture of all three fighters side by side. Someone new can tell them apart and point to the same bright center on each.
- A short recording shows banking, parallax and the upgrade.
- Existing tests pass unchanged, because art can't alter the rules.
- **Naufaldi approves the look** before step 9.

### 9. Draw the rest

**Result:** all of Launch Rail in the approved style, with the convoy story readable on mute. Covers R22, R24 to R30, the look of R37, R38, R40 and R45, and A16.

**Build:** banking and gun states for Rail Sweeper and Viper, fighter screen, orbital map, sentry, battery, Deadbolt with tilt and drive plates, rail, transports with dimming windows, larger explosions, convoy sequence carrying both unchosen craft, HUD and result screens. Add the four sector backdrops, new subtype sprites, alternate gun ordnance and Field Log art from step 6b. **Needs:** 8.

**Proof**
- Compare the fighter screen, each map, wave and boss phase, loss, the five unlocks and the final clear.
- Grayscale captures of the final map with its text covered show the convoy, the broken rail and Deadbolt.
- A recording of the ending with each fighter. Both unchosen craft are visible on the transport. A muted viewer who hasn't played says who escaped.
- No large flash repeats more than three times a second. Enemy shots stay visible over every explosion.
- `game/CREDITS.md` lists every image and font.

### 10. Add the sound

**Result:** ranks, warnings and endings can be heard, and nothing depends on hearing them. Covers R31 to R33 and T11.

**Build:** the PRD's sound list, stage and boss tracks, two buses. Add the mode shot cues and sector chime from step 6b. **Needs:** 8.

**Proof**
- **Phone:** the sentry and lane charge warnings are audible over rank 3 fire in each craft and mode on the speaker. Pause silences everything. Unplugging headphones and playing another app's music don't break the run.
- One full clear with the phone muted.
- `game/CREDITS.md` lists every sound.

### 11. Prove it on phones and hand over

**Result:** The six-chapter game and Arcade are checked on real devices. Include A1 to A56 and T12. **Needs:** 9 and 10.

**Do:** follow the [phone checks](development-guide.md#9-check-the-candidate-on-phones) with an authorized release build on the weakest supported Android phone and on a recent tall one, 120 Hz if possible. Fix what fails.

**Proof**
- The [performance checks](trd.md#performance) pass on the weaker phone, with the numbers recorded.
- On both phones: a clear, a loss, a call mid-warning, a lock, Back, and HUD clear of the cutout.
- In each fighter, one full clear at rank 1 and one with upgrades on the final build. The debug shortcuts are gone.
- Each acceptance line A1 to A56 has a link to its evidence or is listed as not met.

Stop there. If time runs short, propose cuts to Naufaldi in this order: music, extra scouts, background layers. Each cut is a spec change. Never propose cutting any fighter's gun, the mixed opening, a cell, a warning, the rank 1 clear, retry or the convoy ending.

## Risks

| Risk | First sign | Response |
| --- | --- | --- |
| Drag feels late or shaky on a real phone | Step 2 | Try agile input and interpolation settings before any smoothing |
| The opening doesn't make anyone want another go | Early check in step 4a if people are available, otherwise step 7 | Fix the reason they give, in the order listed there |
| Rank 1 is unfair in one fighter | Scripted run in step 4, players in step 7 | Widen the escape or slow the attack before cutting health |
| Sweeper pilots land one barrel and don't know why | Boss lengths in step 5, players in step 7 | Show hit sparks per shot, then narrow the barrels. Paper worst case is twice as long |
| Three fighters increase the artwork | Step 8 | Reuse sizes, hit area, shadow method and sounds. Finish the Sweeper and Viper only after the style is approved |
| Rank 3 skips the boss | Fight lengths in step 5 | Review opening timing and damage within T37. Keep health fixed |
| Pixel art hides threats | Grayscale capture in step 8 | Darken the scenery, not the shots |
| No phone or testers available | Step 1 or 7 | Say so and hold that gate. An emulator can't judge feel |

## Not decided yet

- Which phones Naufaldi has. Step 1 records the first, and step 11 needs a weaker or taller one.
- Which pixel-art editor to use. Any that exports PNG works, so choose at step 8.
