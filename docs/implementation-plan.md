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
- Write the step's tests with the behavior, one per outcome listed. Extend an existing test before adding another. Also cover the [edge cases](trd.md#edge-cases) (T13) marked with that step's number.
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

**Result:** one thumb controls the ship reliably, and an interruption costs nothing. Covers R1 to R5, R20, R35, R36 and T8.

**Build:** drag, flight limits, automatic fire, one target, one slow enemy shot, hull, immunity, Pause and Resume, HUD. **Needs:** 1.

**Proof**
- Given Latch at rest, when a finger lands anywhere and lifts, then Latch hasn't moved and is still firing.
- Given Latch at an edge, when a drag goes 100 units past it and 10 back, then Latch moves 10 back.
- Given two center hits under a second apart, then hull drops from 3 to 2. A wing hit costs nothing.
- Given the app loses focus with a shot in flight, when it returns, then nothing has moved until Resume.
- **Phone:** regrip at both edges, dodge with the thumb below the ship, then lock and unlock.

### 3. Collect the cells

**Result:** a player sees the gun grow and can ignore it safely. Covers R6 to R9.

**Build:** two skiffs, cells, three fire patterns, the GUN label, placeholder sounds. **Needs:** 2.

**Proof**
- Collecting neither cell, only the second, or both ends at rank 1, 2 or 3.
- A cell collected between shots changes the next shot and leaves those in flight alone. A hull hit leaves rank alone.
- Captures show all three patterns and a cell beside an enemy shot, in color and grayscale.

### 4. Join the nine waves

**Result:** the two-minute approach plays the same way every time and is fair with the basic gun. Covers R10 to R12 and T9.

**Build:** the spawn list, scouts, sentries, batteries, lane stripes, the scrolling rail and the W9 calm. Build and try each wave alone first. **Needs:** 3.

**Proof**
- Stepping through 1:50 produces the listed entries at the listed times, the same at rank 1 and rank 3.
- A battery destroyed mid-warning never strikes. A pause mid-warning resumes with the same ticks left.
- At 1:50 no enemy, shot, cell or stripe remains, and the previews do no damage.
- A scripted rank 1 run that dodges only after warnings reaches 2:00 without losing hull.
- **Phone:** one recorded run from W1 to W9 at rank 1.

### 5. Build Deadbolt

**Result:** a two-phase boss that can be read without sound and beaten from either side. Covers R13 to R16, T6 and T7.

**Build:** clamps first, then the tilt, then the wall and drive. Add debug-only shortcuts for "start at boss" and "rank 1/2/3", absent from release builds. **Needs:** 4, for its stripes.

**Proof**
- Breaking the left clamp and breaking the right each stop both guns and expose the drive.
- Hits on the drive in phase 1, or while it is closed, leave its health unchanged.
- The gap stays put while a wall is falling and has moved by the next one.
- When the drive and the last hull point go on one tick, the outcome is a win.
- Scripted rank 1 and rank 3 fights both end in a win. Record their lengths against the TRD's paper numbers.
- Captures cover both clamp warnings, the tilt, the wall, and the drive open and closed.

### 6. Connect the endings

**Result:** a complete game loop with a clean restart. Covers R16 to R21, R23 and T5. This is the riskiest step, because old state can leak into a new run.

**Build:** briefing, launch, loss hold, Retry, the convoy sequence, Stage 1 clear, Replay, Back handling. **Needs:** 5.

**Proof**
- The flow test plays launch, both cells, loss, retry, win and replay in the real scene. After each restart it finds hull 3, rank 1, both skiffs due, the clock at 0:00 and no leftover shot, stripe or touch.
- Double taps on Retry and Replay start one run.
- Pausing the convoy sequence and resuming still reaches Stage 1 clear.
- A verifier separate from the builder accepts the evidence.
- **Phone:** lose, retry, clear and replay in one sitting. Take a call mid-warning and press Back on every screen.

### 7. Decide whether it is fun

**Result:** a written go or no-go, based on people playing. Covers A11. **Needs:** 6.

**Do:** hand the phone to five new players, one at a time, using the [handover script](development-guide.md#8-hand-over-the-phone). Naufaldi runs this step. Don't explain the cells.

| What happens | Next |
| --- | --- |
| Four explain the cell and three choose another run | Step 8 |
| Players blame the controls | Back to step 2 |
| Players can't say what hit them | Fix the warnings in step 4 or 5 |
| Players understand it but stop after one run | Tune wave timing or gun feel, not art. New waves or attacks are a scope change |

**Proof:** notes per player with pickups, first confusion, cause of defeat or clear time, and whether they played again. Also record one full clear at rank 1 and one with upgrades. Save the tuned values in the project and update the TRD table to match.

## Part two: make it look and sound finished

### 8. Finish ten seconds

**Result:** the first skiff scene looks and sounds final, so the style is settled before the rest is drawn. Covers R24 to R30 for that scene, and T10.

**Build:** final Latch with banking and three gun states, a scout, skiff, cell, shots, small explosion, shadow, three background layers and their sounds. **Needs:** 7.

**Proof**
- Before and after captures of the same seconds, in color and grayscale. Someone who hasn't seen it points out every threat.
- A short recording shows banking, parallax and the upgrade.
- Existing tests pass unchanged, because art can't alter the rules.
- **Naufaldi approves the look** before step 9.

### 9. Draw the rest

**Result:** all of Launch Rail in the approved style, with the convoy story readable on mute. Covers R22 and R24 to R30.

**Build:** sentry, battery, Deadbolt with tilt and drive plates, rail, transports with dimming windows, larger explosions, convoy sequence, HUD and result screens. **Needs:** 8.

**Proof**
- Before and after captures of every wave, both boss phases, loss and clear.
- A recording of the ending. A muted viewer who hasn't played says who escaped.
- No large flash repeats more than three times a second. Enemy shots stay visible over every explosion.
- `game/CREDITS.md` lists every image and font.

### 10. Add the sound

**Result:** ranks, warnings and endings can be heard, and nothing depends on hearing them. Covers R31 to R33 and T11.

**Build:** the PRD's sound list, stage and boss tracks, two buses. **Needs:** 8.

**Proof**
- **Phone:** the sentry and stripe warnings are audible over rank 3 fire on the speaker. Pause silences everything. Unplugging headphones and playing another app's music don't break the run.
- One full clear with the phone muted.
- `game/CREDITS.md` lists every sound.

### 11. Prove it on phones and hand over

**Result:** Stage 1 is finished on real devices. Covers A1 to A10 and T12. **Needs:** 9 and 10.

**Do:** test a release build on the weakest Android phone available and on a recent tall one, 120 Hz if possible. Fix what fails.

**Proof**
- The [performance checks](trd.md#performance) pass on the weaker phone, with the numbers recorded.
- On both phones: a clear, a loss, a call mid-warning, a lock, Back, and HUD clear of the cutout.
- One full clear at rank 1 and one with upgrades on the final build. The debug shortcuts are gone.
- Each acceptance line A1 to A11 has a link to its evidence or is listed as not met.

Stop there. If time runs short, propose cuts to Naufaldi in this order: music, extra scouts, background layers. Each cut is a spec change. Never propose cutting a cell, a warning, the rank 1 clear, retry or the convoy ending.

## Risks

| Risk | First sign | Response |
| --- | --- | --- |
| Drag feels late or shaky on a real phone | Step 2 | Try agile input and interpolation settings before any smoothing |
| Rank 1 is unfair | Scripted run in step 4, players in step 7 | Widen the escape or slow the attack before cutting health |
| Rank 3 skips the boss | Fight lengths in step 5 | Raise drive health |
| Pixel art hides threats | Grayscale capture in step 8 | Darken the scenery, not the shots |
| No phone or testers available | Step 1 or 7 | Say so and hold that gate. An emulator can't judge feel |

## Not decided yet

- Which phones Naufaldi has. Step 1 records the first, and step 11 needs a weaker or taller one.
- Which pixel-art editor to use. Any that exports PNG works, so choose at step 8.
