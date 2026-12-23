# Break Orbit: implementation plan

Eleven steps from an empty project to a finished Stage 1. Build what the [product requirements](prd.md) ask for, the way the [technical requirements](trd.md) describe. Those two are [the agreement](prd.md#the-agreement). This page only sets order and proof. The [build guide](development-guide.md) has the hands-on advice for each part. Nothing has been built yet.

Steps 1 to 6 use plain shapes. Step 7 decides whether the fight is fun. Only then does anyone draw final art.

```mermaid
flowchart LR
  S1[1 Phone] --> S2[2 Flight] --> S3[3 Cells] --> S4[4 Waves] --> S5[5 Deadbolt] --> S6[6 Endings] --> S7{7 Fun?}
  S7 --> S8[8 Ten seconds] --> S9[9 Art] --> S11[11 Handover]
  S8 --> S10[10 Sound] --> S11
```

Only steps 9 and 10 can run side by side. Before step 1, try the [paper flight](development-guide.md#1-try-the-flight-on-paper). It takes a few coins and can change the plan for free.

## Rules for every step

- **Done** means the listed result was seen in the running game, the test command passes, and the change is merged through a pull request.
- Write the step's tests with the behavior, one per outcome listed. Extend an existing test before adding another. Where the result depends on damage or aim, run it once per fighter. Also cover the [edge cases](trd.md#edge-cases) (T13) marked with that step's number.
- Every step that changes the screen shows inspected before and after captures at 360×640 and 360×800, same moment and steps. The previous build is the before. A new screen has none, so say that.
- Every step that changes screens or flow gets one independent review of the exact diff and its evidence. The reviewer checks only the gaps and doesn't rerun valid proof.
- An agent can build, test, capture and export. Checks marked **Phone** need a person's hand on a real device. Until they happen, report them as not verified.
- Each issue cites the requirement IDs it delivers. Work that no ID covers is a scope change: get Naufaldi's agreement, then update the spec and the issue before building it.
- If a check fails, fix that step before starting the next.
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
- Given two center hits under a second apart, then hull drops from 3 to 2. A wing hit costs nothing.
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

**Result:** the two-minute approach plays the same way every time and is fair with either basic gun. Covers R10 to R12, R41 to R43, T9 and T16.

**Build:** the spawn list, scouts, sentries, batteries, lane stripes, the scrolling rail and the W9 calm. Build and try each wave alone first. **Needs:** 3.

**Proof**
- Stepping through 1:50 produces the listed entries at the listed times, the same at rank 1 and rank 3 and in both fighters.
- W1 shows crossing scouts and a sentry together. A sentry destroyed before or during its flash never fires.
- At no tick are more than six enemies or two armed enemies present, and no two warnings overlap, when nothing is destroyed.
- A battery destroyed mid-warning never strikes. A pause mid-warning resumes with the same ticks left.
- At 1:50 no enemy, shot, cell or stripe remains, and the previews do no damage.
- In each fighter, a scripted rank 1 run that dodges only after warnings reaches 2:00 without losing hull.
- **Phone:** one recorded run from W1 to W9 at rank 1 in each fighter.

### 5. Build Deadbolt

**Result:** a two-phase boss that can be read without sound and beaten from either side in either fighter. Covers R13 to R16, T6 and T7.

**Build:** clamps first, then the tilt, then the wall and drive. Add debug-only shortcuts for "start at boss" and "rank 1/2/3", absent from release builds. **Needs:** 4, for its stripes.

**Proof**
- Breaking the left clamp and breaking the right each stop both guns and expose the drive.
- Hits on the drive in phase 1, or while it is closed, leave its health unchanged.
- The gap stays put while a wall is falling and has moved by the next one.
- When the drive and the last hull point go on one tick, the outcome is a win.
- Scripted rank 1 and rank 3 fights end in a win in both fighters. Record the four lengths, and the shots landing in each opening from y 220 and y 520, against the TRD's paper numbers.
- A scripted Sweeper that lands only one barrel still wins at rank 1. Record its length.
- Captures cover both clamp warnings, the tilt, the wall, and the drive open and closed.

### 6. Connect the endings

**Result:** a complete game loop, from choosing a fighter to seeing the next destination, with a clean restart. Covers R16 to R21, R23, R37, R38, R40, T5 and T15. This is the riskiest step, because old state can leak into a new run.

**Build:** fighter screen with live previews, orbital map with the briefing, launch, loss hold, Retry, the convoy sequence, Stage 1 clear with the Scrap Belt reveal, Replay, Map, Back handling. **Needs:** 5.

**Proof**
- The flow test chooses the Rail Sweeper, then plays launch, both cells, loss, retry, win and replay in the real scene. After each restart it finds the Sweeper, hull 3, rank 1, both skiffs due, the clock at 0:00 and no leftover shot, stripe or touch.
- From the clear screen, Map then Latch then Launch starts a rank 1 Latch run. Scrap Belt is still revealed and tapping it launches nothing.
- A fresh start of the app shows Latch selected and Scrap Belt hidden.
- Double taps on Launch, Retry and Replay start one run.
- Pausing the convoy sequence and resuming still reaches Stage 1 clear.
- A verifier separate from the builder accepts the evidence.
- **Phone:** choose, lose, retry, clear, replay and return to the map in one sitting. Take a call mid-warning and press Back on every screen.

### 7. Decide whether it is fun

**Result:** a written go or no-go, based on people playing. Covers A11 to A14. **Needs:** 6.

**Do:** hand the phone to five new players, one at a time, using the [handover script](development-guide.md#8-hand-over-the-phone). Naufaldi runs this step. Don't explain the cells or the guns. Let each player choose a fighter, and note which. Record whether they retry or replay before you ask for anything. Then ask them to fly the other fighter.

| What happens | Next |
| --- | --- |
| Four explain the cell and three choose another run | Step 8 |
| Players blame the controls | Back to step 2 |
| Players can't say what hit them | Fix the warnings in step 4 or 5 |
| Players understand it but stop after one run | Tune wave timing or gun feel, not art. New waves or attacks are a scope change |

These are the open questions about two fighters and the new enemy schedule. The thresholds are tentative. Five players can point to a problem but can't prove balance.

| Question | Good enough | If not |
| --- | --- | --- |
| Can players feel the difference? | Four of five describe it after flying both, muted | Make the two trails and hit sparks easier to see, then retest. The barrels can't go much wider. If that fails, bring Naufaldi the looks-only option |
| Can Sweeper pilots line up both barrels? | For four of five, at least 60% of the volleys that hit Deadbolt land both shots. The debug build counts them | Make the joined spark clearer, then narrow the barrels toward ±8 |
| Does the Sweeper drag against Deadbolt? | At the same rank, a player's Sweeper boss time is at most 1.25 times their Latch time, for most players who reach the end in both | Same as above. Don't change boss health for one fighter |
| Does the drive phase drag? | The middle rank 1 time is 45 seconds or less in each fighter | Speed the wall up toward 180 units/s and recheck the dodge. Keep drive health above 80, or rank 3 skips its third opening |
| Is each gap marked early enough? | At most one wall in five hits the player | Mark the gap earlier, while the drive is still open |
| Do the two drops read? | Four of five see the first cell before collecting it. Three of five meet the second sentry's flash while going for the second cell | Move the skiff or the flash, not the health |
| Is one fighter plainly safer? | On average, hull lost before 2:00 differs by at most one point between fighters | Check which attack caused it, then tune that warning |
| Is the choice real? | When asked which they'd fly next, players don't all name the same one | Improve the preview before touching the guns. First picks don't count, because Latch is preselected |
| Is W1 too much at once? | At most one of five loses hull in W1, and four describe two enemies | Delay the first flash, then slow the shot |
| Do unarmed scouts matter? | Three of five shoot at them on purpose | Move their paths across the guns. Giving scouts an attack is a scope change |
| Do the new screens slow players down? | Most reach flight within 20 seconds of opening the app | Shorten the text and transitions |

**Proof:** notes per player with fighter, pickups, first confusion, cause of defeat or clear time, and whether they played again. Also record a full clear at rank 1 and one with upgrades in each fighter. Save the tuned values in the project and update the TRD table to match.

## Part two: make it look and sound finished

### 8. Finish ten seconds

**Result:** the first skiff scene looks and sounds final, so the style is settled before the rest is drawn. Covers R24 to R30 for that scene, and T10.

**Build:** final Latch with banking and three gun states, the Rail Sweeper level and at rank 1 so both outlines are settled together, a scout, skiff, cell, shots, small explosion, shadow, three background layers and their sounds. **Needs:** 7.

**Proof**
- Before and after captures of the same seconds, in color and grayscale. Someone who hasn't seen it points out every threat.
- A grayscale capture of both fighters side by side. Someone new can tell them apart and point to the same bright center on each.
- A short recording shows banking, parallax and the upgrade.
- Existing tests pass unchanged, because art can't alter the rules.
- **Naufaldi approves the look** before step 9.

### 9. Draw the rest

**Result:** all of Launch Rail in the approved style, with the convoy story readable on mute. Covers R22, R24 to R30 and the look of R37, R38 and R40.

**Build:** the Rail Sweeper's banking and gun states, fighter screen, orbital map, sentry, battery, Deadbolt with tilt and drive plates, rail, transports with dimming windows, larger explosions, convoy sequence carrying the unchosen craft, HUD and result screens. **Needs:** 8.

**Proof**
- Before and after captures of the fighter screen, the map before and after the reveal, every wave, both boss phases, loss and clear.
- A recording of the ending with each fighter. The other craft is visible on the transport. A muted viewer who hasn't played says who escaped.
- No large flash repeats more than three times a second. Enemy shots stay visible over every explosion.
- `game/CREDITS.md` lists every image and font.

### 10. Add the sound

**Result:** ranks, warnings and endings can be heard, and nothing depends on hearing them. Covers R31 to R33 and T11.

**Build:** the PRD's sound list, stage and boss tracks, two buses. **Needs:** 8.

**Proof**
- **Phone:** the sentry and stripe warnings are audible over either fighter's rank 3 fire on the speaker. Pause silences everything. Unplugging headphones and playing another app's music don't break the run.
- One full clear with the phone muted.
- `game/CREDITS.md` lists every sound.

### 11. Prove it on phones and hand over

**Result:** Stage 1 is finished on real devices. Covers A1 to A10, the final check of A11 to A14, and T12. **Needs:** 9 and 10.

**Do:** test a release build on the weakest Android phone available and on a recent tall one, 120 Hz if possible. Fix what fails.

**Proof**
- The [performance checks](trd.md#performance) pass on the weaker phone, with the numbers recorded.
- On both phones: a clear, a loss, a call mid-warning, a lock, Back, and HUD clear of the cutout.
- In each fighter, one full clear at rank 1 and one with upgrades on the final build. The debug shortcuts are gone.
- Each acceptance line A1 to A14 has a link to its evidence or is listed as not met.

Stop there. If time runs short, propose cuts to Naufaldi in this order: music, extra scouts, background layers. Each cut is a spec change. Never propose cutting the second fighter's gun, the mixed opening, a cell, a warning, the rank 1 clear, retry or the convoy ending.

## Risks

| Risk | First sign | Response |
| --- | --- | --- |
| Drag feels late or shaky on a real phone | Step 2 | Try agile input and interpolation settings before any smoothing |
| Rank 1 is unfair in one fighter | Scripted run in step 4, players in step 7 | Widen the escape or slow the attack before cutting health |
| Sweeper pilots land one barrel and don't know why | Boss lengths in step 5, players in step 7 | Show hit sparks per shot, then narrow the barrels. Paper worst case is twice as long |
| Two fighters double the art | Step 8 | Reuse sizes, hit area, shadow method and sounds. Finish the Sweeper only after the style is approved |
| Rank 3 skips the boss | Fight lengths in step 5 | Raise drive health |
| Pixel art hides threats | Grayscale capture in step 8 | Darken the scenery, not the shots |
| No phone or testers available | Step 1 or 7 | Say so and hold that gate. An emulator can't judge feel |

## Not decided yet

- Which phones Naufaldi has. Step 1 records the first, and step 11 needs a weaker or taller one.
- Which pixel-art editor to use. Any that exports PNG works, so choose at step 8.
