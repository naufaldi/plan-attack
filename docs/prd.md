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

A new player picks up an Android phone, chooses one of two fighters, launches from the orbital map and flies one three-minute stage with one thumb. The map shows them who is trapped and what is in the way. They meet mixed enemies from the first seconds, notice a gun upgrade, beat a two-phase boss, see the convoy escape and learn where the fleet goes next. If they lose, they are flying again one tap later.

**For:** people who like short arcade shooters, on a phone held upright, often muted.

**Original work:** Break Orbit keeps the rhythm of classic vertical shooters: waves, visible weapon upgrades, then a boss. Ships, layouts, art, sound, names and attack patterns are its own. Never trace, import or imitate DemonStar assets or levels.

## Scope

| In | Out of this MVP |
| --- | --- |
| Launch Rail, waves W1 to W9, Deadbolt | Playing stage 2 or 3. Scrap Belt is shown, never launched |
| Two fighters that differ only in how the gun fires | More fighters, different speed or hull, other loadouts |
| Gun ranks 1 to 3 from two optional cells | Shop, XP, permanent upgrades |
| Orbital map, briefing, pause, loss, clear, retry, replay | Score, best times, medals, daily missions |
| Scrap Belt reveal that lasts until the app closes | Saved unlocks |
| Final pixel art, effects, sound, two music tracks | Radio chatter, voice, cutscenes |
| Android phones, offline | iPhone build, tablets, store release |
| | Settings screen, saved data, accounts, ads |

## Story

The orbital defense network has mistaken an evacuation for a hostile launch. Its unmanned siege ship, *Deadbolt*, has clamped the only launch rail shut. Pilot Iri Vale has to open the rail before the parked transports run out of air. The network is following an old rule. It has no face and never taunts.

The fleet has two small craft and one working gun core. Iri chooses which craft gets it. The other stays docked under the lead transport with its lamps out, so whichever she flies is the only armed ship the fleet has.

- ***Latch*** is an escort, built to stop one attacker near a transport. Its gun fires one heavy shot.
- **The *Rail Sweeper*** is a maintenance craft that used to clear debris off the twin rails. It fires two light shots, one for each rail. The network shoots at its own maintenance craft too, because the rule makes no exceptions.

Skiffs belong to the network. They carry charge to the rail guns, so a cell is stolen power.

- **R22.** The picture tells the story through these six moments, and a muted player can follow it.

| Moment | What the player sees | What it means |
| --- | --- | --- |
| Choice | Two craft hang under a transport. The gun core lights only the one selected | There is one gun, and you decide who carries it |
| Launch | The chosen fighter drops away from the lit windows. The other stays docked and dark | People are waiting on you |
| W1 to W8 | Parked transports beside the rail pass by, their windows dimmer the farther you go | The air is running out |
| W9 | Lit rail coils stop where two clamps close | This is what blocks the way |
| Clamp breaks | Deadbolt tilts, the drive shows and both lane guns go dark | You have an opening |
| Clear | The other clamp springs loose, coils light from the bottom up and the lead transport overtakes the fighter, carrying the craft left behind | They got out |

- **R23.** The only story text is the briefing, shown on the orbital map: **OPEN THE RAIL. THE FLEET IS RUNNING OUT OF AIR.** It doesn't mention cells, because noticing the upgrade is part of the test. The air shortage never becomes a timer.
- **R45.** The map picture says the same thing without the text. It shows Launch Rail in the direction the player will fly: the parked transports at the bottom with their windows lit, the rail running up from them, and Deadbolt clamped across it near the top. The rail is dark where Deadbolt grips it. The break in the rail stands out most, then the convoy. **Launch** is the one strong button and works at once. All of this reads in grayscale.
  - The picture gives away no tactics. It never shows the drive, the warning stripes, the cells or the enemies in the waves.
  - After a clear, Launch Rail keeps the same picture, because launching flies the same rescue again. Only the Scrap Belt marker is added (R40).

## The first thirty seconds

The player gets one of everything the stage is about before 0:34: a target to choose, a shot to dodge, a drop to chase and enemies only the new shots can reach. If this part isn't worth a second go, a boss won't rescue it.

| Time | What the player does | What they should come away with |
| --- | --- | --- |
| Map | Looks, then taps Launch | People are stuck behind that ship |
| 0:00 | Drags, and the fighter follows | I steer, it shoots |
| 0:05 | Sees the first sentry flash, then its one shot | The flash means move |
| 0:12 | Meets the same flash above a column of scouts | I knew that one. Latch has to swing across the column. The Rail Sweeper can sit between the scouts and hit them all |
| 0:20 | Chases the skiff and catches the cell | That made my gun bigger |
| 0:30 | Watches the side shots hit scouts on both flanks | I want to see what it does next |

- **R46.** The opening offers all six rows before 0:34, in either fighter. A quick pilot can silence a sentry before it flashes, and anyone can miss the cell. The first scouts the side shots can reach arrive at 0:30 (tentative), so a player with a new gun soon has something to use it on. Nobody can lose before 0:34, because only two shots are fired and the fighter has three hull points.

These are aims. No one has played it. Three new people try this part in plain shapes [before the rest of the stage is built](implementation-plan.md#4a-fly-the-opening) (A15).

## Player flow

```mermaid
flowchart LR
  Fighter[Choose fighter] --> Map[Orbital map and briefing] -->|Launch| Launch --> Approach[W1 to W9] --> Clamps[Deadbolt: clamps] --> Drive[Deadbolt: drive]
  Drive -->|drive breaks| Victory[Convoy leaves] --> Clear[Stage 1 clear, Scrap Belt revealed]
  Approach -->|third hit| Lost[Retry]
  Clamps -->|third hit| Lost
  Drive -->|third hit| Lost
  Lost -->|Retry| Approach
  Clear -->|Replay| Approach
  Map -->|Back| Fighter
  Lost -->|Map| Map
  Clear -->|Map| Map
```

Pause can interrupt launch, any fight and the victory sequence. Resume returns to the same moment.

## Requirements

### Fighter and orbital map

- **R37.** The app opens on the fighter screen. It shows *Latch* and the *Rail Sweeper* side by side, each firing its real rank 1 gun at the same crossing scout. *Latch* is selected first. Each has one line: **ONE HEAVY SHOT. LINE IT UP.** and **TWO LIGHT SHOTS. LAND BOTH.** The choice lasts until the player changes it or the app closes.
- **R38.** The orbital map comes next. It shows Launch Rail, the briefing, **Launch** and a way back to the fighter screen. Launch Rail is the only place the player can launch.
- **R39.** The fighters differ in one way: how the forward gun fires. Latch fires one shot. The Rail Sweeper fires two parallel shots, each doing half the damage, so both landing equals Latch's one. Hull, hit area, speed, fire rate, cells, ranks and enemies are the same. The stage can be cleared at rank 1 in either.
- **R40.** The first clear reveals **SCRAP BELT** on the clear screen and the map, marked **NOT AVAILABLE YET**. It has no Launch button. The reveal lasts until the app closes.

### Flight and damage

"The fighter" means whichever craft the player chose.

- **R1.** Dragging anywhere moves the fighter by the distance dragged. Touching down never makes it jump. Only the first finger steers.
- **R2.** The gun fires by itself. Lifting the finger leaves the fighter in place and firing.
- **R3.** The fighter stays inside the flight area and above the thumb. Dragging past an edge and back responds at once.
- **R4.** The fighter has three hull points. Only its bright center can be hit. A hit costs one point, gives one second of visible immunity and never lowers gun rank.
- **R5.** Shots, lane strikes and boss walls hurt. Touching an enemy body doesn't. Every attack costs the same one hull point, whichever enemy it came from.

### Gun and cells

- **R6.** Every launch, retry and replay starts at rank 1.
- **R7.** Two marked supply skiffs each drop one hollow, spinning cell when destroyed. The cell falls straight down. Collecting it raises the gun one rank, up to 3.
- **R8.** Rank 2 adds two weaker diagonal shots. Rank 3 keeps them and doubles the forward fire. Both fighters gain the same damage at each rank. Each rank changes the pattern, the lit barrels, the sound and the **GUN** label.
- **R9.** Missing a skiff or cell costs only that upgrade. The stage can be cleared at rank 1, and enemies never change with rank.
- **R44.** Every friendly shot that lands makes a small spark where it hits. When both Sweeper shots land, the two sparks join into one larger spark. A single shot leaves one small spark on its own side, so the player can see which way to move. This must read muted and in grayscale.

### Enemies

- **R41.** Each enemy has one job, and the player can tell them apart by shape and movement.

| Enemy | Why it's here | Job in the fight | Attack | How to answer it |
| --- | --- | --- | --- | --- |
| Scout | A spotter drone that flies ahead of the guns | Gets in the way. It soaks up shots meant for the gun behind it | None | Shoot it, or shoot from another angle |
| Sentry | A picket that fires at the last place it measured | Punishes staying still | Flash and lock, then one aimed shot | Destroy it before the flash, or move after it |
| Battery | A rail discharger, controlled by Deadbolt | Closes a lane | One-second filling stripe, then a strike | Leave the stripe, then return and destroy it |
| Skiff | Carries charge to the batteries | Offers a cell | None | Chase it or let it go |
| Deadbolt | The siege ship clamping the rail | Tests both lessons: leave the lane, then find the gap | Clamp stripes, then walls of shots | Break either clamp, then hit the open drive |

- **R42.** Pressure has a ceiling. At most two armed enemies are on screen at once, and only one of them warns at a time. Destroying an armed enemy cancels any attack it hasn't fired yet.

### Waves

- **R10.** The nine waves arrive in the same order, at the same times, every run.

| Wave | Starts (tentative, except 0:00 and 1:50) | What it asks of the player |
| --- | --- | --- |
| W1 Crossing | 0:00 | Chase the crossing scouts, or turn on the sentry before it fires |
| W2 Bait | 0:09 | Draw the sentry's shot to one side, then swing back for the scouts |
| W3 First skiff | 0:20 | Destroy the skiff and catch the cell in a quiet stretch |
| W4 Flanks | 0:30 | See the side shots catch scouts while a sentry holds the middle |
| W5 Battery | 0:52 | Leave the filling stripe, then return fire |
| W6 Two batteries | 1:05 | Pick a target while the sides take turns |
| W7 Covered skiff | 1:20 | Bait the sentry away from the drop, or let the cell go |
| W8 Everything | 1:38 | Choose which threat to silence first |
| W9 Calm | 1:50 | Breathe, see the clamps close and preview the stripes safely |

- **R11.** Every attack warns first. A sentry flashes and locks its aim. A lane stripe fills for one second before it strikes.
- **R12.** No attack starts offscreen, two lane stripes never overlap in time, and every warned attack has a reachable escape at rank 1.
- **R43.** W1 mixes at least two crossing scouts with one sentry. Its only attack is that sentry's one warned shot.

### Deadbolt

- **R13. Phase 1.** Left and right clamps take turns: one second of warning, one strike, two seconds of rest. Either clamp can be damaged. Breaking one stops both lane guns, tilts the hull and exposes the drive. Both fighters can keep hitting a clamp while stepping out of its stripe.
- **R14. Phase 2.** The drive sends a wall of slow shots with one gap. Each gap is marked before its wall starts. The gap moves between walls, never during one. After each wall leaves, the drive opens for two seconds. Only an open drive takes damage, and a closed one never shows a damage flash.
- **R15.** The boss has no time limit. Each phase should last about 30 seconds at rank 1 (tentative).

### Endings and interruption

- **R16.** If the drive breaks on the same tick as the last hull point, the player wins. Only one ending can happen.
- **R17.** On a loss, hold the final hit and whatever caused it on screen for under a second, then show **Retry** and a smaller **Map**.
- **R18.** On a clear, remove every shot, play the convoy escape, then show **Stage 1 clear**, the Scrap Belt reveal, **Replay** and **Map**.
- **R19.** Retry and Replay keep the fighter, skip the map and start W1 at once with full hull, rank 1, both drops restored and nothing left over from the last run.
- **R20.** Losing focus, locking the phone, pressing Back or tapping Pause freezes everything. The player resumes on purpose, with every warning at the same point.
- **R21.** Android may close the app in the background. Reopening it shows the fighter screen with *Latch* selected and Scrap Belt hidden. Losing the run and the reveal is acceptable.

## Look

- **R24. Style.** Original pixel art seen from above, with depth made from layers. No 3D.
- **R25. Banking.** Both fighters lean into sideways movement with drawn frames. The hit area doesn't change.
- **R26. Parallax.** Stars, distant structures and the rail scroll at different speeds.
- **R27. Shadow.** Flying ships cast an offset shadow on the rail, which puts them above it.
- **R28. Explosions.** Small for scouts, larger for batteries, layered for Deadbolt. They always draw under enemy shots.
- **R29. Reading order.** Threats first, then the fighter, cells and scenery. Enemy shots are solid with a dark outline, cells are hollow, warnings are striped, friendly shots are thin. All of it must work in grayscale.
- **R30. Restraint.** No full-screen flashes and no camera shake while the player is dodging. Nothing large flashes more than three times a second.

## Sound

- **R31.** One shot sound per rank, shared by both fighters, plus hit, enemy break, sentry lock, stripe warning, cell, hull hit, clamp break, drive open, clear, loss and button.
- **R32.** One stage track and one boss track. The fighter screen and map have no music.
- **R33.** Warnings stay audible over continuous fire on a phone speaker. The stage stays fully playable muted.

## Screen and controls

- **R34.** Portrait only. The playfield is the same size on every phone, and extra height shows scenery.
- **R35.** During play the screen shows hull, **GUN 1/2/3**, **STAGE 1** and Pause. Nothing else.
- **R36.** Buttons are at least 48 dp, away from cutouts and gesture edges. Text contrast is at least 4.5:1.

## Acceptance

| ID | The MVP is accepted when | Covers |
| --- | --- | --- |
| A1 | One thumb flies the stage on a real phone. Regripping at both edges never moves the fighter | R1 to R5 |
| A2 | Collecting no cell, only the second, or both gives rank 1, 2 or 3 in either fighter, and the player can see and hear each change | R6 to R9 |
| A3 | All nine waves play in order. Each warning can be escaped at rank 1 in either fighter | R10 to R12, R42 |
| A4 | Deadbolt can be beaten from either side, at rank 1 and at rank 3, in either fighter | R13 to R15 |
| A5 | Loss, retry, clear and replay work in one sitting. Only the fighter choice and the reveal carry over | R16 to R19 |
| A6 | A call, lock or Back during a stripe warning resumes with the same time left | R20, R21 |
| A7 | In grayscale and muted, someone new can point out every threat and say who escaped | R22 to R30 |
| A8 | The stage meets the [frame-rate target](trd.md#performance) on the weakest supported phone | T12 |
| A9 | Ranks, warnings and endings can be heard on a phone speaker, and a full clear works muted | R31 to R33 |
| A10 | The HUD and buttons are readable and reachable on a short and a tall phone | R34 to R36 |
| A11 | At least four of five new players explain the cell, and at least three choose to retry or replay | Outcome |
| A12 | After flying both, at least four of five players can say how the guns differ, muted | R37, R39, R44 |
| A13 | A player gets from opening the app to flight in either fighter, and after a clear can say that Scrap Belt is next and can't be played yet | R38, R40 |
| A14 | After W1, at least four of five players can describe two enemies that behave differently | R41, R43 |
| A15 | Before the later waves and Deadbolt are built, three new players try the opening in plain shapes, muted and without help. At least two of them do each of these: avoid or silence the second sentry and name the flash as the warning, say how the guns differ after flying both, and start another go before anyone suggests it. All three steer without being told how | R1, R11, R39, R46 |
| A16 | After five seconds with the map, briefing text hidden, at least two of three new people say who is stuck and what is in the way. Checked on a plain sketch, then on the final art | R45 |

A15 comes before A11 and doesn't replace it. The opening can't be lost and ends on a single button, so it can show that people don't want another go. It can't prove that they do. A11 still needs five people who have never seen any of the game.

Three or five players is enough to find problems. It doesn't prove the game suits a wider audience.

## Decisions

Naufaldi accepted the first five with the first version of this page. He approved the two about fighters and the full loop on December 23, 2026, and asked for the last one the same day. All are fixed like everything else.

- **No score.** The first question is whether the fight is fun. To add it later, count destroyed targets at the end of a run.
- **Enemy bodies are harmless.** A thumb drags across enemies to line up shots, so every threat is a visible attack.
- **Android first.** An iPhone build needs a Mac and is separate work.
- **No settings or saved data.** Phone volume controls sound. The Scrap Belt reveal follows the same rule.
- **No radio lines.** Text would weaken the muted-story test.
- **Two fighters, one gun core.** They differ only in firing pattern, and both must clear at rank 1.
- **The full loop.** Choose a fighter, launch from the map, fight mixed waves, upgrade, beat Deadbolt, see the next destination.
- **Test the opening first.** The map works as a briefing at a glance, and new players try the first thirty seconds before anyone builds the boss or final art.

Still open:

- Whether the guns feel different enough, and whether the Rail Sweeper drags against the boss. [Step 7](implementation-plan.md#7-decide-whether-it-is-fun) sets the numbers that decide.
- Whether people want to go again after losing to Deadbolt, when a retry means two minutes of waves first. Step 7 watches for this. A checkpoint would be a scope change.
- Before any public release: whether the names *Break Orbit*, *Latch*, *Rail Sweeper* and *Deadbolt* are free to use. No search has been done.
