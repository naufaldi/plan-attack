# Break Orbit: product requirements

What the first playable must do for the person holding the phone. The [technical requirements](trd.md) say how it works, and the [implementation plan](implementation-plan.md) gives the build order. Nothing has been built or playtested.

## The agreement

This page and the technical requirements are what Naufaldi and everyone building the game stick to.

- **Fixed:** every requirement with an ID (R, T or A), the scope table and the decisions below. Values marked † in the technical requirements are fixed too.
- **Tuning:** anything marked *tentative*. Playtests can change these without asking, as long as every fixed requirement still holds. Update the number in the technical requirements in the same pull request.
- **Changing scope or anything fixed** needs Naufaldi's agreement first. Then update the spec and every affected issue together, before building the change.
- **If documents disagree,** this page wins on what the player gets and the technical requirements win on how it works. The [design](break-orbit.md), the [build guide](development-guide.md), research and older notes give background. They never override the specs.
- **IDs are permanent.** Issues and pull requests cite them, such as "R7, T7". A new requirement takes the next free number. A dropped one stays listed as withdrawn.

## Outcome

A new player picks up an Android phone, flies one three-minute stage with one thumb, notices a gun upgrade, beats a two-phase boss and sees the convoy escape. If they lose, they are flying again one tap later.

**For:** people who like short arcade shooters, on a phone held upright, often muted.

**Original work:** Break Orbit keeps the rhythm of classic vertical shooters: waves, visible weapon upgrades, then a boss. Ships, layouts, art, sound, names and attack patterns are its own. Never trace, import or imitate DemonStar assets or levels.

## Scope

| In | Out of this MVP |
| --- | --- |
| Launch Rail, waves W1 to W9, Deadbolt | Stages 2 and 3, stage select |
| Gun ranks 1 to 3 from two optional cells | Shop, XP, loadouts, permanent upgrades |
| Briefing, pause, loss, clear, retry, replay | Score, best times, medals, daily missions |
| Final pixel art, effects, sound, two music tracks | Radio chatter, voice, cutscenes |
| Android phones, offline | iPhone build, tablets, store release |
| | Settings screen, saved data, accounts, ads |

## Story

The orbital defense network has mistaken an evacuation for a hostile launch. Its unmanned siege ship, *Deadbolt*, has clamped the only launch rail shut. Pilot Iri Vale flies *Latch*, the last armed escort. She has to open the rail before the parked transports run out of air. The network is following an old rule. It has no face and never taunts.

- **R22.** The picture tells the story through these five moments, and a muted player can follow it.

| Moment | What the player sees | What it means |
| --- | --- | --- |
| Launch | Latch drops from under a parked transport with lit windows | People are waiting on you |
| W1 to W8 | Parked transports beside the rail pass by, their windows dimmer the farther you go | The air is running out |
| W9 | Lit rail coils stop where two clamps close | This is what blocks the way |
| Clamp breaks | Deadbolt tilts, the drive shows and both lane guns go dark | You have an opening |
| Clear | The other clamp springs loose, coils light from the bottom up and a transport overtakes Latch | They got out |

- **R23.** The only story text is the briefing, shown when the app opens: **OPEN THE RAIL. THE FLEET IS RUNNING OUT OF AIR.** It doesn't mention cells, because noticing the upgrade is part of the test. The air shortage never becomes a timer.

## Player flow

```mermaid
flowchart LR
  Ready[Briefing] -->|tap| Launch --> Approach[W1 to W9] --> Clamps[Deadbolt: clamps] --> Drive[Deadbolt: drive]
  Drive -->|drive breaks| Victory[Convoy leaves] --> Clear[Stage 1 clear]
  Approach -->|third hit| Lost[Retry]
  Clamps -->|third hit| Lost
  Drive -->|third hit| Lost
  Lost -->|Retry| Approach
  Clear -->|Replay| Approach
```

Pause can interrupt launch, any fight and the victory sequence. Resume returns to the same moment.

## Requirements

### Flight and damage

- **R1.** Dragging anywhere moves Latch by the distance dragged. Touching down never makes it jump. Only the first finger steers.
- **R2.** The gun fires by itself. Lifting the finger leaves Latch in place and firing.
- **R3.** Latch stays inside the flight area and above the thumb. Dragging past an edge and back responds at once.
- **R4.** Latch has three hull points. Only its bright center can be hit. A hit costs one point, gives one second of visible immunity and never lowers gun rank.
- **R5.** Shots, lane strikes and boss walls hurt. Touching an enemy body doesn't.

### Gun and cells

- **R6.** Every launch, retry and replay starts at rank 1.
- **R7.** Two marked supply skiffs each drop one hollow, spinning cell when destroyed. The cell falls straight down. Collecting it raises the gun one rank, up to 3.
- **R8.** Rank 2 adds two weaker diagonal shots. Rank 3 keeps them and doubles the forward shot. Each rank changes the pattern, the lit barrels, the sound and the **GUN** label.
- **R9.** Missing a skiff or cell costs only that upgrade. The stage can be cleared at rank 1, and enemies never change with rank.

### Waves

- **R10.** The nine waves arrive in the same order, at the same times, every run.

| Wave | Starts (tentative, except 0:00 and 1:50) | What it asks of the player |
| --- | --- | --- |
| W1 Twin rows | 0:00 | Line up shots on four scouts |
| W2 First sentry | 0:09 | Move after the flash |
| W3 First skiff | 0:20 | Destroy the skiff and catch the cell in a quiet stretch |
| W4 Flanks | 0:34 | See the side shots catch scouts |
| W5 Battery | 0:52 | Leave the filling stripe, then return fire |
| W6 Two batteries | 1:05 | Pick a target while the sides take turns |
| W7 Covered skiff | 1:20 | Bait the sentry away from the drop, or let the cell go |
| W8 Everything | 1:38 | Choose which threat to silence first |
| W9 Calm | 1:50 | Breathe, see the clamps close and preview the stripes safely |

- **R11.** Every attack warns first. A sentry flashes and locks its aim. A lane stripe fills for one second before it strikes.
- **R12.** No attack starts offscreen, two lane stripes never overlap in time, and every warned attack has a reachable escape at rank 1.

### Deadbolt

- **R13. Phase 1.** Left and right clamps take turns: one second of warning, one strike, two seconds of rest. Either clamp can be damaged. Breaking one stops both lane guns, tilts the hull and exposes the drive.
- **R14. Phase 2.** The drive sends a wall of slow shots with one gap. The gap moves between walls, never during one. After each wall leaves, the drive opens for two seconds. Only an open drive takes damage, and a closed one never shows a damage flash.
- **R15.** The boss has no time limit. Each phase should last about 30 seconds at rank 1 (tentative).

### Endings and interruption

- **R16.** If the drive breaks on the same tick as the last hull point, the player wins. Only one ending can happen.
- **R17.** On a loss, hold the final hit and whatever caused it on screen for under a second, then show **Retry**.
- **R18.** On a clear, remove every shot, play the convoy escape, then show **Stage 1 clear** and **Replay**.
- **R19.** Retry and Replay skip the briefing and start W1 at once with full hull, rank 1, both drops restored and nothing left over from the last run.
- **R20.** Losing focus, locking the phone, pressing Back or tapping Pause freezes everything. The player resumes on purpose, with every warning at the same point.
- **R21.** Android may close the app in the background. Reopening it shows the briefing. Losing the run is acceptable.

## Look

- **R24. Style.** Original pixel art seen from above, with depth made from layers. No 3D.
- **R25. Banking.** Latch leans into sideways movement with drawn frames. The hit area doesn't change.
- **R26. Parallax.** Stars, distant structures and the rail scroll at different speeds.
- **R27. Shadow.** Flying ships cast an offset shadow on the rail, which puts them above it.
- **R28. Explosions.** Small for scouts, larger for batteries, layered for Deadbolt. They always draw under enemy shots.
- **R29. Reading order.** Threats first, then Latch, cells and scenery. Enemy shots are solid with a dark outline, cells are hollow, warnings are striped, friendly shots are thin. All of it must work in grayscale.
- **R30. Restraint.** No full-screen flashes and no camera shake while the player is dodging. Nothing large flashes more than three times a second.

## Sound

- **R31.** One shot sound per rank, plus hit, enemy break, sentry lock, stripe warning, cell, hull hit, clamp break, drive open, clear, loss and button.
- **R32.** One stage track and one boss track.
- **R33.** Warnings stay audible over continuous fire on a phone speaker. The stage stays fully playable muted.

## Screen and controls

- **R34.** Portrait only. The playfield is the same size on every phone, and extra height shows scenery.
- **R35.** During play the screen shows hull, **GUN 1/2/3**, **STAGE 1** and Pause. Nothing else.
- **R36.** Buttons are at least 48 dp, away from cutouts and gesture edges. Text contrast is at least 4.5:1.

## Acceptance

| ID | The MVP is accepted when | Covers |
| --- | --- | --- |
| A1 | One thumb flies the stage on a real phone. Regripping at both edges never moves Latch | R1 to R5 |
| A2 | Collecting no cell, only the second, or both gives rank 1, 2 or 3, and the player can see and hear each change | R6 to R9 |
| A3 | All nine waves play in order. Each warning can be escaped at rank 1 | R10 to R12 |
| A4 | Deadbolt can be beaten from either side, at rank 1 and at rank 3 | R13 to R15 |
| A5 | Loss, retry, clear and replay work in one sitting with nothing carried over | R16 to R19 |
| A6 | A call, lock or Back during a stripe warning resumes with the same time left | R20, R21 |
| A7 | In grayscale and muted, someone new can point out every threat and say who escaped | R22 to R30 |
| A8 | The stage meets the [frame-rate target](trd.md#performance) on the weakest supported phone | T12 |
| A9 | Ranks, warnings and endings can be heard on a phone speaker, and a full clear works muted | R31 to R33 |
| A10 | The HUD and buttons are readable and reachable on a short and a tall phone | R34 to R36 |
| A11 | At least four of five new players explain the cell, and at least three choose to retry or replay | Outcome |

Five players is enough to find problems. It doesn't prove the game suits a wider audience.

## Decisions

These settle points the design left open. They were chosen while writing this page, so Naufaldi should object now if one is wrong. Once accepted, they are fixed like everything else.

- **ASSUMPTION: no score.** The design has none, and the first question is whether the fight is fun. To add it later, count destroyed targets at the end of a run.
- **ASSUMPTION: enemy bodies are harmless.** A thumb drags across enemies to line up shots, so every threat should be a visible attack. To undo, treat bodies as another hull-damage source.
- **ASSUMPTION: Android first.** The build guide starts there. An iPhone build needs a Mac and is separate work.
- **ASSUMPTION: no settings or saved data.** One stage has nothing to unlock. Phone volume controls sound.
- **ASSUMPTION: no radio lines.** The build guide cuts chatter first, and text would weaken the muted-story test.
- **Open before any public release:** whether the names *Break Orbit*, *Latch* and *Deadbolt* are free to use. No search has been done.
