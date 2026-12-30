# Break Orbit: product requirements

Break Orbit is a six-chapter arcade shooter for Android and the browser. The [technical requirements](trd.md) define the simulation and deployment. The [implementation plan](implementation-plan.md) lists the playtest and release gates. The five-player test is still pending.

## The agreement

This page and the technical requirements are what Naufaldi and everyone building the game stick to.

- **Fixed:** every requirement with an ID (R, T or A), the scope table and the decisions below. Values marked † in the technical requirements are fixed too.
- **Tuning:** anything marked *tentative*. Playtests can change these without asking, as long as every fixed requirement still holds. Update the number in the technical requirements in the same pull request.
- **Changing scope or anything fixed** needs Naufaldi's agreement first. Then update the spec and every affected issue together, before building the change.
- **If documents disagree,** this page wins on what the player gets and the technical requirements win on how it works. The [design](break-orbit.md), the [build guide](development-guide.md), research and older notes give background. They never override the specs.
- **IDs are permanent.** Issues and pull requests cite them, such as "R7, T7". A new requirement takes the next free number. A dropped one stays listed as withdrawn.

## Outcome

Choose a fighter, gun and difficulty. Fly one-handed through six short missions to get five evacuation ships out of orbit and bring their escorts home. Each chapter takes about three minutes on a successful run. It has four sectors, two optional power cells and its own boss. A loss costs the current attempt. Retry takes one tap.

**For:** people who like short arcade shooters, on a phone held upright, often muted.

**Original work:** Break Orbit keeps the rhythm of classic vertical shooters: waves, visible weapon upgrades, then a boss. Ships, layouts, art, sound, names and attack patterns are its own. Never trace, import or imitate DemonStar assets or levels.

## Scope

| In | Out of this MVP |
| --- | --- |
| Launch Rail, Scrap Belt, Relay Crown, Solar Furnace, Ghost Fleet and Event Horizon, each with four sectors and a boss | A seventh stage or boss checkpoints |
| Three fighters with their own hull, top speed and two selectable gun modes | More fighters, locked fighters, mid-flight weapon changes |
| Easy, Normal and Hard, plus Daily and Endless on Launch Rail | Random spawns, a difficulty that adapts to the player |
| Four enemy subtypes, an escort skiff, anchored rail towers and drifting shootable asteroids | Spawns or attacks that scale with the fighter, gun mode or rank |
| Gun ranks 1 to 3 from two optional cells | Shop, XP, permanent upgrades |
| Orbital map, briefing, optional Field Log with a chapter-specific Threats roster, clear epilogue, pause, loss, retry, replay | Score, leaderboards, streaks |
| Local unlocks, records, medals, mastery, colors, loss tips and optional session notes | Cloud sync, uploaded play data |
| Final pixel art, sector backdrops, effects, sound, two music tracks | Radio chatter, voice, cutscenes, mid-flight story text |
| Android phones, offline | iPhone build, tablets, store release |
| A website that offers the Android test build and the same game in the browser with keyboard flight (R57, R58) | A custom domain, release signing, analytics |
| | Settings screen, saved runs, accounts, ads |

## Story

The orbital defense network has mistaken an evacuation for a hostile launch. Its unmanned siege ship, *Deadbolt*, has clamped the only launch rail shut. Pilot Iri Vale has to open the rail before the parked transports run out of air. The network is following an old rule. It has no face and never taunts.

The fleet has three small craft and one working gun core. Iri chooses which craft gets it. The other two stay docked under the lead transport with their lamps out, so whichever she flies is the only armed ship the fleet has.

- ***Latch*** is an escort, built to stop one attacker near a transport. Its gun has two modes. **Spear** fires one heavy shot. **Slug** fires a slower, harder-hitting round that breaks a scout in one hit and carries on into the next light target.
- **The *Rail Sweeper*** is a maintenance craft that used to clear debris off the twin rails. **Twin** fires two light shots, one for each rail. **Rapid** fires a fast alternating stream from one side to the other. The network shoots at its own maintenance craft too, because the rule makes no exceptions.
- ***Viper*** is a courier racer that carried medicine between the ships. It is the fastest craft and the thinnest hull. **Burst** fires four quick rounds, then waits. **Spread** fires an angled fan of three.

Spotters weave across the tracks, armored salvage barges shield the guns and twin pickets fire in pairs. The skiffs ferry power stolen from the convoy. Directive 4 has turned two kinds of mining equipment against the evacuation. Rail Turrets used to clear loose slag with a sweep of shots. Siege Towers bored holes in the Scrap Belt. Their discharges have shaken rocks loose over the rail. Large rocks split into two smaller ones under fire.

- **R22.** These six moments tell the Launch Rail story without sound. R59 carries the same signal into the next two chapters.

| Moment | What the player sees | What it means |
| --- | --- | --- |
| Choice | One craft at a time stands lit in the hangar with its gun firing. The other two hang dark behind it | There is one gun, and you decide who carries it |
| Launch | The chosen fighter drops away from the lit windows. The other two stay docked and dark | People are waiting on you |
| W1 to W8 | The dockyard gives way to relay coils, a lockdown gate and Deadbolt's clamp head. Parked transports pass by, their windows dimmer the farther you go | The air is running out, and the rail climbs toward the blockade |
| W9 | Lit rail coils stop where two clamps close | This is what blocks the way |
| Clamp breaks | Deadbolt tilts, the drive shows and both clamp guns go dark | You have an opening |
| Clear | The other clamp springs loose, coils light from the bottom up and the lead transport overtakes the fighter, carrying both craft left behind | They got out |

- **R23.** The Launch Rail briefing is **OPEN THE RAIL. THE FLEET IS RUNNING OUT OF AIR.** It doesn't mention cells, because noticing the upgrade is part of the test. Extra story lives only in the optional Field Log on the map and each chapter’s two-line dispatch. Flight has no story text. The air shortage never becomes a timer.
- **R45.** The map picture says the same thing without the text. It shows Launch Rail's four sectors in the direction the player will fly: Berth Yard at the bottom with the parked transports and their lit windows, then Capacitor Spine, Lockdown Gate and Clamp Head where Deadbolt grips the rail. The rail is dark where Deadbolt grips it. The break in the rail stands out most, then the convoy. **Launch** is the one strong button and works at once. All of this reads in grayscale.
  - The picture gives away no tactics. It never shows the drive, the charge cues, the cells or the enemies in the waves.
  - After a clear, replaying Launch Rail uses the original map. The chapter controls also let the player move on to the next mission (R40).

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

- **R46.** The opening offers all six rows before 0:34 on Normal, in every fighter. A quick pilot can silence a sentry before it flashes, and anyone can miss the cell. Two unarmed scouts take turns on the flanks after the skiff. The first matched pair still arrives at 0:30. A third sentry warns at 0:32.5 and fires at 0:33.1 unless destroyed. A parked fighter can survive the first 34 seconds on Normal, even with Viper's three hull points. Pilots who fly into scouts can lose earlier.

These are aims. No one has played it. Step 4 builds this part first, so it can be tried [in plain shapes](implementation-plan.md#4a-fly-the-opening) before the later waves and Deadbolt exist. Showing it to a few new people then is recommended, not required.

## Player flow

```mermaid
flowchart LR
  Fighter[Choose craft, gun and difficulty] --> Map[Choose a chapter]
  Fighter --> Arcade --> Mode[Daily or Endless] --> Run[Challenge flight]
  Arcade --> Extras[Colors or Playtest] --> Arcade
  Run -->|Endless lap survived| Run
  Run --> Result[Challenge result] --> Arcade
  Result -->|Retry or Replay| Run
  Map -.->|Log or sector pin| Log[Field Log] -.-> Map
  Map -->|Launch| Launch --> Approach[Four sectors] --> Boss[Chapter boss]
  Boss -->|Final hit| Victory[Escape] --> Clear[Chapter dispatch]
  Approach -->|Hull depleted| Lost[Loss]
  Boss -->|Hull depleted| Lost
  Lost -->|Retry| Approach
  Clear -->|Next chapter, after 1 to 5| Map
  Clear -->|Replay| Approach
  Map -->|Back| Fighter
  Lost -->|Map| Map
  Clear -->|Map| Map
```

Pause also freezes launch, lap cards and victory. Resume returns to the same moment. End run requires confirmation. Cancel keeps the game paused. Confirm returns to Map or Arcade without awards. Backgrounding never counts as quitting.

## Requirements

### Fighter and orbital map

- **R37.** The app opens in the hangar, titled **CHOOSE YOUR FIGHTER**. A movement hint and **How to play** guide are available immediately. The guide explains launch, steering, weapons and pause, and lets the player reduce menu motion. By default one craft fills the bay and fires its real rank 1 gun at a crossing scout in the selected mode. Large **<** and **>** controls beside its name step through Latch, Rail Sweeper and Viper, and wrap around. The other two craft wait dark in the background. Under the bay the player reads the craft's role, its strength and weakness, a firing tip and four bars (R54). Two buttons pick the gun mode and three pick the difficulty (R55). **Choose** opens the campaign map. A secondary **Arcade** button opens R68. The *Rail Sweeper* with **Twin** on **Normal** is selected first. All fighters, guns and difficulties start unlocked. The fighter, each craft's gun mode and the difficulty last until the player changes them or the app closes.
- **R38.** The orbital map first opens on the highest available chapter, Launch Rail for a fresh profile. It shows the selected chapter’s four sectors, briefing, boss and arrival times. One tap on **Launch** starts an open chapter. **Back** returns to the hangar. The Field Log and sector pins are optional.
- **R39.** The fighters differ in hull, top speed and guns (R53). Hit area, cells, ranks and side shots are the same for all three. Enemies never change with the fighter. Every fighter and mode can clear every chapter at rank 1 on every difficulty.
- **R40.** Each completed dispatch opens the next chapter in order (R59 to R66). A player cannot launch a locked chapter. Changing fighter, gun or difficulty, losing, or replaying an earlier chapter keeps earned unlocks. Chapter 6 ends the campaign.
- **R47.** Launch Rail runs through four named sectors in order: **Berth Yard** (0:00), **Capacitor Spine** (0:20), **Lockdown Gate** (1:05) and **Clamp Head** (1:50). The map and Field Log show the four names and arrival times. The map shows first contact at 1:50 and the fight at 2:00. During flight the scenery changes at those same four times to match. Later sectors darken toward Deadbolt's clamp head. All four backdrops stay darker and lower in contrast than threats, shots and cells.
- **R48.** During launch, flight and victory the HUD adds a slim Rail Progress Strip inside the status band. It shows four sector segments and a boss indicator, fills from 0:00 to 1:50 and lights the indicator at 2:00. It has no digits or countdown. It never covers a boss target, stays inside the safe area, and keeps at least 4.5:1 contrast.
- **R51.** The **Field Log** opens over the orbital map. Route lists the four sectors and arrival times. A sector pin opens Route at that sector. Craft introduces Iri Vale, the gun core, all three fighters and their modes. **Threats** shows the current chapter’s enemies together in a grid of up to 15 portraits. One tap brings up a full profile with health, damage per hit, pattern, a dodge tip and a piece of the story. HP, damage and tips follow the selected difficulty and use the same tuning as combat. The [technical spec](trd.md#field-log-and-map-actions) lists the portraits in order.
  - Keep the selected portrait across tabs. Close and Android Back dismiss the log. Reset the selection on dismissal or a screen change. Map controls under the log cannot be tapped. The log never opens in flight and stores nothing on disk.
  - All buttons and portraits must reach 48 dp at 360×640 and 360×800, including 1.25 display scale and cutouts. Text contrast must reach 4.5:1.
- **R52.** Each campaign clear delivers a short dispatch. In the first, Nell signals that she is safe. In the second, Shear’s recorder explains the cut seal. The third confirms all five transports escaped. The next three follow the rescue beyond the relay. Story text stays out of the fight.

- **R53.** Three fighters, all available from the start:

| | Latch | Rail Sweeper | Viper |
| --- | --- | --- | --- |
| Role | Heavy | Balanced | Interceptor |
| Hull points | 5 | 4 | 3 |
| Top speed | 85% | 100% | 120% |
| Guns | Spear, Slug | Twin, Rapid | Burst, Spread |
| Good at | Surviving | Crowd control | Dodging |
| Watch out for | Slow dodges | Weak bursts | Thin hull |

  The fighter follows R1, including the Event Horizon exception. Top speed only limits a fast swipe. Movement past the limit is dropped, so the fighter stops when the finger does.
- **R54.** The hangar shows four bars of five steps: **HULL**, **SPEED**, **FIREPOWER** and **COVERAGE**. Hull and speed also show their real values. Firepower counts the damage one trigger pull puts straight ahead at rank 1, so it follows the gun mode. Coverage rates how wide the mode reaches. A line under the bay gives the real damage and rate.
- **R55.** Three difficulties fly the same route, story and boss with different schedules and tuning. Normal uses the Arcade balance with the flank formations in R46 and R49.

| | Easy | Normal | Hard |
| --- | --- | --- | --- |
| Enemy and boss health | 80% | 100% | 115% |
| Enemy shot speed | 85% | 100% | 115% |
| Launch Rail attacks before 1:50 (tentative) | About 20 | 36 | About 50 |
| Warnings | Longer | As in R49 | Shorter |
| Formations | Simple | Coordinated | Aggressive |
| Rail Turret | One sweep each | Three sweeps each | Sweeps change direction each time |
| Deadbolt | Rests longer | As in R13 and R14 | Cycles faster |
| Aim for a new player | 1 to 2 tries | 2 to 4 tries | 5 to 10 tries |

  Skiffs and asteroids keep their health on every difficulty. The number of tries is an aim for playtests.
- **R56.** The game moves smoothly from one thing to the next, and the player never waits for it.
  - A dodge leans the fighter into the turn on the first tick, burns harder on the side that pushes, and leaves a short exhaust trail. Climbing lengthens the flames and falling back shortens them. The fighter itself follows R1 even in Event Horizon.
  - **<** and **>** carry one craft out of the bay and the next one in, the way the player tapped. Tapping again or turning back mid-way changes course without a jump.
  - Pages, bars, launch, Deadbolt, losses and endings move into place. Buttons and map tags appear where they will stay, and work on the first touch while the rest moves.
  - Motion never hides or fakes a threat. An enemy that has left looks powered down, warnings stay where the attack will start, and nothing flashes or shakes the whole screen.

### Flight and damage

"The fighter" means whichever craft the player chose.

- **R1.** Arrow keys steer at the selected craft’s top speed, including diagonally. Dragging anywhere moves the fighter by the distance dragged up to top speed. Only Event Horizon wells can bend an active drag (R66). No input always means no movement. Touching down never makes it jump. Only the first finger steers.
- **R2.** The gun fires automatically by default. Space stops or restarts automatic fire. Starting a steering touch restores it. Lifting the finger leaves the fighter in place and firing.
- **R3.** The fighter stays inside the flight area and above the thumb. Dragging past an edge and back responds at once.
- **R4.** The fighter has the hull points of its craft: Latch 5, Rail Sweeper 4 and Viper 3. A hit on the bright center, inner armor or nose counts. The outer wing tips and exhaust are safe to graze. A hit costs one point, gives one second of visible immunity and never lowers gun rank.
- **R5.** Shots, active beams, live flares, live relay arcs, boss wall pellets, colliding enemy bodies, wrecks, gate masts and asteroids hurt. Standard hits cost one hull point, whichever enemy they came from. The Siege Tower's heavy siege shell costs **2 hull points**, clamped at zero, and grants the same one-second (60-tick) immunity; a tick with several hits applies only the single highest damage (at most 2), never their sum. Ramming leaves the enemy intact. A continuous collision costs at most one point. Check the whole path of a drag so a quick swipe still registers a hit.

### Gun and cells

- **R6.** Every launch, retry and replay starts at rank 1.
- **R7.** Two marked supply skiffs each drop one hollow, spinning cell when destroyed. The cell falls straight down. Collecting it raises the gun one rank, up to 3.
- **R8.** The selected gun mode sets the forward fire. Rank 2 adds two weaker diagonal shots on the shared 12-tick side cycle, one damage each, in every mode. Rank 3 keeps them and doubles that mode's forward fire. Each rank and mode changes the pattern, the lit barrels, the sound and the **GUN** label.
- **R9.** Missing a skiff or cell costs only that upgrade. The stage can be cleared at rank 1 in every fighter and mode, and enemies never change with rank, fighter or mode.
- **R44.** Every friendly shot that lands makes a small spark where it hits. When both Sweeper shots land, the two sparks join into one larger spark. A single shot leaves one small spark on its own side, so the player can see which way to move. This must read muted and in grayscale.
- **R50.** Each fighter has two gun modes. Every mode except Spread lands 10 damage a second straight ahead at rank 1 and 20 at rank 3:
  - **Latch Spear:** one 2-damage shot every 12 ticks. At rank 3, two 2-damage shots.
  - **Latch Slug:** one 3-damage shot every 18 ticks. At rank 3, two 3-damage shots. A Slug round breaks a scout in one hit. It passes through the first light target it hits and can hurt one more, for two different targets at most. Bulwarks, towers and Deadbolt stop it. Each forward volley angles slightly toward a nearby target on release. Pilots still steer between lanes and aim at Deadbolt.
  - **Rail Sweeper Twin:** two 1-damage shots every 12 ticks, one on each side. At rank 3, two shots per side.
  - **Rail Sweeper Rapid:** one 1-damage shot every 6 ticks, alternating sides. At rank 3, two 1-damage shots on one side, alternating sides each volley.
  - **Viper Burst:** four 1-damage shots, 3 ticks apart, then a pause. A new burst starts every 24 ticks. At rank 3, two shots at a time.
  - **Viper Spread:** three shots at once every 15 ticks. The center shot does 2 damage and the shots 9° to each side do 1 each. At rank 3 the center doubles. Straight ahead that is 8 damage a second, then 16. A target close enough to take all three shots takes 16, then 24.
  - The mode is chosen in the hangar and stays on Retry and Replay. It cannot be changed during flight. Defaults are Spear, Twin and Burst.

### Enemies

- **R41.** Each enemy has one job, and the player can tell them apart by shape and movement.

| Enemy | Why it's here | Job in the fight | Attack | How to answer it |
| --- | --- | --- | --- | --- |
| Scout | A spotter drone that flies ahead of the guns | Gets in the way. It soaks up shots meant for the gun behind it | None | Shoot it, or shoot from another angle |
| Sentry | A picket that fires at the last place it measured | Punishes staying still | Flash from its muzzle(s) and lock, then one aimed shot. A twin-arc fires a pair that closes on the player, then a pair that opens wide | Destroy it before the flash, or take one short step after it |
| Battery | A rail discharger, controlled by Deadbolt | Threatens the column under it | A local one-second charge at its own muzzle, then a solid 40-unit beam straight down from that muzzle | Step outside the beam, then return and destroy it |
| Carriage Battery | A battery on rails | Moves the beam threat between discharges | Glides between positions, freezes on its warning tick, charges and fires from its locked muzzle | Leave the locked column, then break it |
| Rail Turret | An anchored pylon gun | Adds a swivelling 3-shot sweep | Locks a 5-degree-snapped aim within 60 degrees of straight down, charges 0.7 s, then fires its three rotated barrels one after another | Leave the center line and wait for the last lit barrel. Destroy it to cancel the rounds it hasn't fired |
| Siege Tower | An anchored heavy gun | Demands a bigger dodge; its shell costs 2 hull | Locks aim within 25 degrees, charges 1.3 s, fires one Heavy Siege Shell from its bore | Leave its line early; never trade a heavy shell for a cell |
| Small Asteroid | Scrap Belt debris shaken loose by rail discharges | Drifting solid obstacle and optional target | None; drifts on a steady vector, 1 hull on contact | Shoot it or steer clear |
| Large Asteroid | Larger drifting debris | Splits when broken; solid body | None; drifts, cracks at half health, then becomes two Small Asteroids | Break it early from a safe column or leave it alone |
| Skiff | Carries charge to the batteries | Offers a cell | None | Chase it or let it go |
| Deadbolt | The siege ship clamping the rail | Tests both lessons: leave the emitter, then find the gap | Local clamp beams from each clamp muzzle, then walls of shots with a natural gap | Break either clamp, then hit the open drive |
| Wreck | Scrap waiting to be sorted | Stops fire in both directions | Drifts across the flight path | Shelter behind it and avoid touching the hull |
| Winch | Salvage tug | Moves the cover | Lights its spool and pulls a wreck sideways | Break it during the warning or move with the wreck |
| Magpie | Cell recovery drone | Steals a loose cell | Carries it away | Shoot the carrier to free the cell |
| Shear | Sorting ship with a copy of the order | Tests cover and positioning | Sweeps a cutter across the belt, then feeds blocks into two chutes | Hide behind a slab, break both arms and shoot a block back into the hopper |
| Relay gate | Part of the old guidance network | Interrupts a crossing | Masts flash before the arc comes on | Pass between pulses or fly around a short arc |
| Echo | Repeater | Makes a second attack from a different angle | Flashes and aims at the last target another gun measured | Silence the source before the copy or move again |
| Warden | Relay escort | Protects one gun | Shields its partner | Destroy the Warden first |
| Choirmaster | Transmitter array | Tests target choice and timing | Rotates the active transmitter, then sends rings through shifting gaps | Aim at the lit transmitter, dodge on a single blink and move to the core on two |

- **R42.** Pressure has a ceiling on every difficulty. At most two armed enemies are on screen at once, and only one of them warns at a time. Destroying an armed enemy cancels any attack it hasn't fired yet. Asteroids never attack and never count as armed. At most six scheduled enemies are on screen at once; a Large Asteroid's two Small fragments replace its body and never push the active count past eight.
- **R49.** The original four subtypes and escort are joined by anchored rail towers and drifting shootable asteroids. All keep their rules in every fighter, gun mode and rank. The numbers here are for Normal. R55 lists what Easy and Hard change.
  - **Scout:** a flanking scout banks out, dives back in and peels off. It commits to its route at entry. The pair escorting the W4 twin splits symmetrically and never shoots.
  - **Weave Scout:** a scout that weaves side to side as it descends. It never shoots and has 3 health.
  - **Bulwark:** a slow, heavy scout-role blocker with 12 health. In W5, W7 and W8 it flies ahead of a gun. Ramming its hull hurts the fighter on contact like every enemy body. It soaks shots aimed through its lane.
  - **Twin-Arc Sentry:** a sentry with 14 health and two visible muzzles that alternates two volleys, always starting with a pinch. In a **pinch**, each barrel locks its own line from its muzzle to the fighter. In a **spread**, the pair locks a symmetric narrow V, 14 degrees either side of its aim line. Aim is clamped so both shots head safely down. Each volley has its own 0.6 s flash and a fresh lock, and both barrels glow during it. Destroying it during the flash fires neither shot.
  - **Carriage Battery:** a battery with 22 health, like the fixed one, that glides along the rail to a new position between its strikes. It freezes the moment its warning starts, and its charge and beam originate at its own locked muzzle. Destroying it during the warning cancels its beam.
  - **Escort Skiff:** the second skiff pauses briefly mid-rail before continuing down. It still drops its cell and is gone before W8 starts.
  - **Rail Turret:** 18 health, 38×38, bolted to a rail pylon and scrolling with the rail at 40 units/s. Its three barrels swivel in 5-degree steps within 60 degrees either side of straight down. On its warning it locks that base angle, glows at its three actual rotating muzzle points for 0.7 s, then sweeps: three 1-damage shots at 210 units/s, one barrel at a time, 10 ticks apart, from the barrel nearest the arena's side toward its center. The outer barrels point 15 degrees either side of the base. Every round keeps the lock made at the start of the charge. A barrel stays lit until it fires. Its body hurts once per continuous ram. Destroying it cancels every round it hasn't fired.
  - **Siege Tower:** 32 health, 48×48, anchored like the Rail Turret and scrolling at 40 units/s. Its single bore aims within 25 degrees of straight down, locks on its warning, charges locally for 1.3 s, then fires one **Heavy Siege Shell** (radius 9, 180 units/s, **2 damage**) from its rotated muzzle. Its body hurts once per continuous ram. Destroying it cancels the charge. A heavy shell leaves 3 hull at 1 hull with 60 ticks of immunity and breaks 2 hull or less; the loss frame names the heavy shell as the cause.
  - **Small Asteroid:** 3 health, 24×24, drifts on a steady vector, never shoots and never counts as armed. Its body costs 1 hull once per continuous ram. It tumbles through drawn frames (no runtime rotation).
  - **Large Asteroid:** 10 health, 48×44, drifts and shows cracked art at half health or less. On destruction it splits into two Small Asteroids at its sides with diverging downward drift, each placed inside x 20 to 340 with no inherited sweep. It never shoots and never counts as armed. Asteroids are cleared at 1:50 before any fragment can appear.

### Waves

- **R10.** On Launch Rail, the nine waves arrive in the same order, at the same times, every run on one difficulty. The table describes Normal. Later waves use the new subtypes.

| Wave | Starts (tentative, except 0:00 and 1:50) | What it asks of the player |
| --- | --- | --- |
| W1 Crossing | 0:00 | Chase the crossing scouts, or turn on the sentry before it fires |
| W2 Bait | 0:09 | Draw the sentry's shot to one side, then swing back for the scouts |
| W3 First skiff | 0:20 | Catch the cell while scouts enter on alternating flanks |
| W4 Flanks | 0:30 | See the side shots catch scouts, dodge the right sentry, then face the Rail Turret. A diving pair and weavers screen the twin. The large asteroid leads and the small one follows from the right |
| W5 Battery | 0:52 | Break the bulwark or shoot past its edge at the battery behind it, and leave the center column each time that battery's muzzle charges. Watch for the late weaver on the right |
| W6 Turret and carriage | 1:05 | Pick a target while the left Rail Turret's sweeps take turns with the carriage battery, whose locked muzzle beams now cross the middle, and a Large Asteroid drifts through. A scout dives in from the right before the next skiff |
| W7 Covered skiff | 1:20 | Bait the shielded twin-arc sentry away from the paused skiff drop, or let the cell go. Then break the left scout screen or dodge the twin behind it as a scout crosses from the right |
| W8 Siege gate | 1:38 | Choose which threat to silence first. A bulwark covers part of the Siege Tower, a twin-arc fires between its 2-hull shells, and a weaver and a Large Asteroid drift through. At rank 1, landing 60% of shots leaves some targets alive |
| W9 Calm | 1:50 | Breathe, see the clamps close and preview the local clamp charge safely |

- **R11.** Every attack warns first at its own emitter. A sentry tracks the fighter, locks when its muzzle starts to glow and holds that bearing through recoil. A twin-arc sentry lights both of its muzzles. Batteries, clamps, the drive and anchored towers charge locally on their own emitters, ports or housing. A tower locks its snapped base angle during its charge and keeps that aim while it keeps scrolling and fires. Every warning, shot and active beam starts from the exact visible emitter muzzle (battery beam 40 units wide, clamp beam 48 units wide), and every active beam hits exactly where it is drawn. Keep every warning on the enemy itself, with no projected paths, lanes, lane fills, outlines, hatching, arrows, connectors, safe-lane bands or gap markers.
- **R12.** No attack originates offscreen or under the HUD. Charged attacks never overlap in time: only one warning runs at once and the next starts at least 0.25 s after it, its strike or the last round of its sweep ends. Every warned attack has a reachable escape at rank 1 in every mode.
- **R43.** W1 mixes at least two crossing scouts with one sentry. Its only attack is that sentry's one warned shot.

### Deadbolt

- **R13. Phase 1.** Each clamp charges its barrel for one second, fires straight down for 15 ticks and rests for two seconds before the other clamp charges. The left beam starts at `(90, 140)` and the right at `(270, 140)`. Each is 48 units wide. Dodge the lit jaw, then return to fire at it. Breaking either clamp stops both beams, tilts the hull and exposes the drive.
- **R14. Phase 2.** The drive charges locally on its housing, then sends a wall of slow red shots with one natural gap. Players see the opening between the pellets without a marker. The gap moves between walls, never during one. After each wall leaves, the drive opens for two seconds. Only an open drive takes damage, and a closed one never shows a damage flash.
- **R15.** The boss has no time limit. Each phase should last about 30 seconds at rank 1 (tentative).

### Endings and interruption

R16 to R19 describe Campaign. Challenge results follow R68 to R70.

- **R16.** If the chapter boss falls on the same tick as the last hull point, the player wins. Only one ending can happen.
- **R17.** On a loss, hold the final hit and whatever caused it on screen for under a second, then show **Retry** and a smaller **Map**.
- **R18.** A clear removes every shot, plays the chapter ending and shows a dispatch, **Replay** and **Map**. After Chapters 1 through 5, **Next Chapter** takes the player to the next briefing. The finale offers replay without inventing another destination.
- **R19.** Retry and Replay keep the chapter, fighter, its selected gun mode and the difficulty, skip the map and start W1 at once with full hull, rank 1, both drops restored and nothing left over from the last run.
- **R20.** Losing focus, locking the phone, pressing Back or tapping Pause freezes everything. The player resumes on purpose, with every warning at the same point.
- **R21.** A cold start, tab reload or browser game restart restores local unlocks, medals and best times. The hangar resets to Rail Sweeper, Twin and Normal. A storage failure keeps play available with a visible session-only warning. Resuming from pause preserves the session.

## Look

- **R24. Style.** Original pixel art seen from above, with depth made from layers. No 3D.
- **R25. Banking.** All three fighters lean into sideways movement with drawn frames. The hit area doesn't change.
- **R26. Parallax.** Stars, distant structures and the rail scroll at different speeds.
- **R27. Shadow.** Flying ships cast an offset shadow on the rail, which puts them above it. Anchored rail towers sit on the rail and cast a tight grounded contact shadow instead, with no airborne offset.
- **R28. Explosions.** Small for scouts, larger for batteries, layered for Deadbolt. They always draw under enemy shots.
- **R29. Reading order.** Threats first, then the fighter, cells and scenery. Enemy shots are solid with a dark outline, cells are hollow, local charge cues and active beams are high-contrast, friendly shots are thin. All of it must work in grayscale.
- **R30. Restraint.** No full-screen flashes and no camera shake while the player is dodging. Nothing large flashes more than three times a second.

## Sound

- **R31.** Shot sounds follow the gun mode and rank. Spear and Twin keep the rank cues. Slug, Rapid, Burst and Spread have their own per rank, and a burst makes one four-beat sound. Add hit, enemy break, sentry lock, lane/bore charge warning, heavy shell discharge, rock shatter, cell, hull hit, clamp break, drive open, sector chime, clear, loss and button.
- **R32.** One stage track and one boss track. The fighter screen and map have no music.
- **R33.** Warnings stay audible over continuous fire on a phone speaker. The stage stays fully playable muted.

## Screen and controls

- **R34.** Portrait only. The playfield is the same size on every phone, and extra height shows scenery.
- **R35.** During play the screen shows hull, **GUN 1/2/3**, the current **Stage 1–6**, **Daily** or **Lap N**, the slim Rail Progress Strip and Pause. Nothing else.
- **R36.** Buttons are at least 48 dp, away from cutouts and gesture edges. Text contrast is at least 4.5:1.

## The campaign

- **R59.** Iri and Nell used two short blinks to signal safety while repairing berth lights. After the rail opens, Iri follows a signed copy of the evacuation order into the Scrap Belt. Nell broke its seal when she saw that only four ships were listed. Directive 4 classified the unsealed launch as an attack. Nell writes a new order with all five names. At Relay Crown, two blinks tell Iri when to strike and make room for the corrected transmission. The guards escort the convoy out. Beyond the relay, a solar corridor fails. Iri and Nell find the missing escorts and reopen the collapsing route home.
- **R60. Scrap Belt.** The player learns to use wreckage as cover before facing Shear. Cover changes which attacks connect and can also block the player’s gun. The boss rewards using the wreckage deliberately. No cell or specific loadout is required.
- **R61. Relay Crown.** The player learns to cross a gate between pulses, then reads the revolving transmitters and Choirmaster’s signal. On Normal, two weavers approach from opposite sides in turn between the first skiff and the next full gate. Movement, automatic fire and the original drag controls are enough to finish the evacuation.

- **R62. Records.** Each open chapter shows the selected difficulty’s best successful flight time and medals. The dispatch highlights improvements. Untouched means no hull damage, Fully Charged means both cells and Stock Guns means finishing at rank 1. Medals never change power or gate progress. A slower clear keeps earlier records.
- **R63. Loss feedback.** Name the lethal threat and give one concrete dodge tip. Clear the feedback on Retry.
- **R64. Solar Furnace.** Read the emitter charge, then take shelter in rotating shield shadows. Heliostat turns its shields between flares and exposes its core after discharge.
- **R65. Ghost Fleet.** Distortions reveal ships before they can ram or fire on a committed path. Distinguish the Pale Admiral’s command hull from decoys by sight alone.
- **R66. Event Horizon.** Bounded gravity bends active steering and both teams’ shots. The Anchor reverses polarity. Break its stabilizers to expose the core and bring the escorts home. Keep the speed cap and stop on release.
- **R67.** Each new chapter has four distinct sectors, a harmless preview, two optional cells, three authored schedules, original pixel art, portraits, a map, briefing, roster, victory and dispatch. Missed boss openings recur.

## Arcade and replay goals in 0.5

- **R68.** Arcade offers Daily, Endless, Colors and Playtest with a status for each. Back returns one level. Both challenges are open immediately. Show the rules, loadout and local best before Launch. Start fresh with full hull, rank 1 and both drops. Keep campaign choices, locks, story and awards untouched. Retain the loss hold, cause and tip. Offer Retry on loss, Replay on Daily clear and Arcade on either result. Never offer Next Chapter.
- **R69. Daily.** Fly Normal Launch Rail. Show the UTC date and pattern. Cycle through all six fighter/gun pairs with two authored variants over 12 days. Retry and Replay keep the original day and recipe across midnight. Reopen Daily to refresh. Keep the fastest successful time per day for the seven most recent distinct dates.
- **R70. Endless.** Take the chosen fighter and gun through alternating Launch Rail patterns. Start on Normal and stay on Hard from lap two. Carry remaining hull only. Show the next lap and hull between flights. A lethal win counts the lap and ends the run. Record completed laps, then furthest sector of the unfinished lap, only on defeat. Retry starts over.
- **R71. Mastery.** Show cumulative grade and missing goals by chapter and difficulty on the map. Show a dash before a clear, then C, B, A or S for zero through three distinct medals. A slower run can improve the grade. Highlight improvements on dispatch.
- **R72. Colors.** Stock is always available. Completing Chapters 1 and 3 earns one accent each, including earlier saves. Announce new unlocks on dispatch. Preview all three on the selected craft, label requirements and equipped choice, and remember an equipped owned color. Keep stats, outline, hit area and threat colors identical.
- **R73. Playtest.** Offer optional anonymous notes for this session only, off at startup. Explain what is recorded and lost on exit. Let players start, stop, view pages and confirm erasure in-game on either platform. Never upload or require a clipboard.
- **R74. Combat feedback.** Keep single and paired hits, armor breaks and recurring boss openings distinct when muted and audible over upgraded fire. Protect warning visibility, control and rank 1 escape routes through the attack variations in T37. Keep all art and sound provisional pending steps 7 and 8.

## Website

- **R57. One page, two ways to play.** The site opens with a fighter leaving the berth, drawn large in Break Orbit's own pixel art. **PLAY IN BROWSER** and **DOWNLOAD APK** are both visible on the first screen of a phone and a computer, and each does what it says in one press.
  - The APK is labeled a test build wherever it is offered. Its version, size, Android version, processor and permissions come from the file itself, and the page gives its SHA-256.
  - The page says what the game is, how the three fighters differ, what changes across the six chapters and their four sectors and how to install the APK. Describe both challenges, mastery, colors and the limits of local storage and session notes. It makes no claim the game can't back up.
  - Opening the page downloads neither the game nor the APK. Downloading works without JavaScript.
  - The site controls work with a keyboard. The landing page fits a 320-pixel screen and holds still when the visitor asks for less motion. The game supports touch, mouse and keyboard. Target [WCAG 2.2 AA](https://www.w3.org/TR/WCAG22/) for keyboard operation, visible focus, contrast and status messages.
- **R58. The same game in the browser.** The browser runs this Godot project, with the same rules, screens and art. Drag or use arrows to steer. In menus, arrows move focus and Enter or Space selects. Esc goes back or pauses. Esc or P resumes a paused run. Tab leaves the browser game.
  - The game starts loading as soon as the page opens and shows real progress. If it can't load or the browser can't run it, the page says so and offers **TRY AGAIN** and the APK.
  - Leaving the tab, the window or the game pauses the run (R20). Only Resume continues it.
  - Fullscreen, Restart and the way back sit outside the playfield. Explain that Restart and Exit discard the attempt. Unsaved Playtest notes disappear. Saved local records remain (R21).

## Acceptance

| ID | The MVP is accepted when | Covers |
| --- | --- | --- |
| A1 | One thumb flies the stage on a real phone. Regripping at both edges never moves the fighter | R1 to R5 |
| A2 | Collecting no cell, only the second, or both gives rank 1, 2 or 3 in every fighter and mode, and the player can see and hear each change | R6 to R9, R50 |
| A3 | All nine waves play in order. Each warning can be escaped at rank 1 in every fighter and mode, including the new subtypes | R10 to R12, R42, R49 |
| A4 | Deadbolt can be beaten from either side, at rank 1 and at rank 3, in every fighter and mode, with clamp beams firing from their own muzzles | R13 to R15, R50 |
| A5 | Loss, Retry, clear and Replay work in one sitting. The current chapter, earned unlocks and equipment selections carry over. Hull, gun rank, skiffs and boss state reset | R16 to R19 |
| A6 | A call, lock or Back during a beam or tower charge warning resumes with the same time left | R20, R21 |
| A7 | In grayscale and muted, someone new can point out every threat and say who escaped | R22 to R30 |
| A8 | The stage meets the [frame-rate target](trd.md#performance) on the weakest supported phone | T12 |
| A9 | Ranks, warnings and endings can be heard on a phone speaker, and a full clear works muted | R31 to R33 |
| A10 | The HUD and buttons are readable and reachable on a short and a tall phone | R34 to R36 |
| A11 | At least four of five new players explain the cell, and at least three choose to retry or replay | Outcome |
| A12 | After flying all three, at least four of five players can say how the craft differ, muted | R37, R39, R44 |
| A13 | Start with any of the three fighters. A first clear opens Scrap Belt and its briefing, and an earlier chapter remains available | R38, R40 |
| A14 | After W1, at least four of five players can describe two enemies that behave differently | R41, R43 |
| A15 | The opening to 0:34 can be played and retried on its own in plain shapes, in every fighter. In W2 a parked Rail Sweeper with Twin can hit all three scouts and a parked Latch with Spear can't, and a rank 2 gun's side shots reach W4's first pair | R46 |
| A16 | With the briefing text covered, the map shows the convoy, the broken rail and Deadbolt across it, in grayscale | R45 |
| A17 | The map shows four named sectors and the `~2:00` approach, and the flight backdrop changes at 0:00, 0:20, 1:05 and 1:50. Choosing a sector pin opens the log there | R47, R51 |
| A18 | The HUD shows the four-segment progress strip through every sector and lights the lock pip at 2:00 without covering Deadbolt, at both screen sizes | R48, T20 |
| A19 | All subtypes, the escort skiff, anchored towers and drifting asteroids play as described inside the T16 ceiling. A rank 1 pilot that reacts only to visible warnings and hazards reaches 2:00 unharmed in every fighter and mode | R49, T16, T21 |
| A20 | Every fighter and mode deals the forward damage in R50, displays its live preview, keeps its mode through Retry and Replay, and wins the boss at rank 1 and 3 from either side | R37, R39, R50, T22 |
| A21 | The Field Log opens from Log or a sector pin, switches tabs, blocks map actions behind it, and closes with Close or Back. It works muted and stays memory-only | R51, T23 |
| A22 | A player can follow the dispatch through five unlocks to the finale. Only a fresh profile starts with Chapters 2 through 6 locked. The simulation needs no network or storage | R40, R52, T24 |
| A23 | Every beam, sentry shot, tower shot and tower charge warns, spawns, draws and hits from its exact visible emitter muzzle with its fitted width: a battery placed at x300 strikes x300 (40-wide), wherever the stage puts its own, clamps strike from (90, 140) and (270, 140) (48-wide), twin shots leave their two muzzles, and tower shots leave their rotated pixel muzzles. No projected guides, lanes, arrows or gap markers are drawn | R11, R13, T7, T9, T19, T21 |
| A24 | Rail Turret (18 HP, 3-shot sweep) and Siege Tower (32 HP, heavy shell) scroll with the rail at 40 units/s, snap and lock aim while charging, keep firing from their current rotated muzzles, cancel attacks when destroyed, and stay inside the T16 armed/warning ceiling. Both sizes of asteroid drift and crack under fire. Only large rocks split. Neither counts as armed | R41, R42, R49, T16, T21 |
| A25 | A Siege Tower's Heavy Siege Shell (radius 9, 180 units/s, 2 damage after 1.3 s local charge) leaves a 3-hull ship at 1 hull with 60 ticks of immunity, breaks 2 or 1 hull with the lethal shell visible on the frozen frame, caps same-tick multi-hits at the single highest damage of 2, and is clearly larger and higher contrast than a standard pellet in grayscale | R5, R11, R49, T7, T9, T13 |
| A26 | Field Log > Threats shows all 15 Launch Rail tiles at once in a 5×3 grid in the specified order, with one selected detail showing live HP, damage, pattern, counter and a short story detail. Tiles meet 48 dp at 360×640 and 360×800 including 1.25 scale and cutouts, map inputs stay blocked behind the log, selection survives tab switches within an open log and resets on Close, Back or screen change | R51, T23 |
| A27 | On Normal, in every gun mode, a pilot who chases guns without dodging loses at least three hull points before 1:50. A separate test keeps that pilot alive solely to count attacks from 0:34 to 1:50. At least six attacks fire, counting each sweep once, and at most three of the nine guns break before firing. Parking after 0:34 costs at least three hull points in each of 20 sampled columns at starting ranks 1 and 2. A pilot limited to 360 units/s with a 0.2 s delay on warnings can still reach 2:00 with full hull at rank 1 and beat Deadbolt from either side | R9, R12, R46, R49, T9, T16, T21 |
| A28 | A cold start shows the Rail Sweeper, Twin and Normal. Every craft, both of its guns and all three difficulties can be reached and told apart at 360×640 and 360×800. The choice survives the map, the log, Back, launch, pause, Retry and Replay, and a restart resets it | R37, R53 to R55, T25 |
| A29 | Latch, Rail Sweeper and Viper start with 5, 4 and 3 hull points. A quick swipe moves them at no more than 85%, 100% and 120% of the same top speed in every direction. Slower drags follow the finger exactly except in active Event Horizon wells. Release always stops motion | R4, R53, T8, T25 |
| A30 | A Slug hurts at most two different light targets and never passes a bulwark, a tower or Deadbolt. Burst fires four shots and pauses. Spread fires three angled shots at once | R50, T22 |
| A31 | A pilot limited to 360 units/s with a 0.2 s delay on warnings clears the stage at rank 1 in all 18 combinations of fighter, gun mode and difficulty. Every difficulty stays inside the T16 limits, and Hard puts more pressure on that pilot than Normal, and Normal more than Easy | R42, R55, T16, T25 |
| A32 | Every craft leans on the first tick of a dodge, reverses through neighboring frames and settles level, with the drawn craft always on its hull. Switching craft follows the tapped side, can be reversed at any tick and ends on the right one after 20 fast taps. Controls hold still and work mid-change, a pause freezes all flight motion, and a new run starts clean. A recorded run plays out the same as before the motion was added | R1, R56, T26 |
| A33 | On a phone and a computer, a visitor sees both ways to play without scrolling. The downloaded APK matches the published size and SHA-256, with JavaScript off too | R57, T27 |
| A34 | In a browser, with a mouse and with touch, a player gets from the hangar through flight, loss, Retry and the map. Leaving the tab or window pauses the run until Resume. A failed load offers another try and the APK | R58, T28 |
| A35 | No locked launch works. Next, Map, Back, Retry, Replay and a loadout change preserve the right chapter and the highest unlock. The third clear completes the evacuation and the sixth ends the story | R18, R19, R21, R40, R59, T5, T15 |
| A36 | In Scrap Belt, the same attack hits in open space and stops at cover. The player can beat Shear at rank 1 with the two drops missed | R60, T31 |
| A37 | One crossing is safe while the gate is dark and damaging while live. The player can defeat Choirmaster at rank 1, and a new run starts with no live pulse or residual damage | R61, T31 |
| A38 | Both builds include the same six chapters and controls. A pull request verifies the packed site without publishing. Only a successful current build of `main` can publish automatically, to Cloudflare Pages | R57, R58, T27 to T30 |
| A39 | Fresh, returning, replay and unavailable storage flows satisfy R21. No duplicate rewards, lost bests or unlocks from debug skips, losses or interrupted victories | R21, R40, R62 |
| A40 | Records match successful simulation time and medal conditions per difficulty. The loss tip identifies the actual winning collision | R62, R63 |
| A41 | Charge is harmless, shadow edges protect correctly, safe zones move and missed core windows recur | R64 |
| A42 | Cloaked ships cannot fire or collide. Reveals and the real target in every cycle read muted | R65 |
| A43 | Zero-distance wells are safe. Both teams’ curved shots sweep, steering stays bounded and retry clears all velocity | R66 |
| A44 | All 108 rank-1 combinations clear with real damage and missed cells. Both cells are reachable, parking fails and difficulty changes pressure | R39, R55, R67 |
| A45 | Touch flow, accessibility, bounded simulation and both exported builds pass T35 before human testing | R57 to R67 |
| A46 | Old saves, locks, both endings, medal union, loss tips, Log, navigation and retries still work. Shortcuts and interrupted victories earn nothing | R18 to R21, R40, R62 to R67 |
| A47 | Daily repeats exactly, rotates on re-entry, handles midnight and clock rollback, and keeps faster records through ties and slower clears | R68, R69, T38 |
| A48 | Play beyond two laps with clean hazards and restored drops. Check lethal wins, distance ordering, quit and Retry. Neither challenge writes campaign progress | R68, R70, T36 |
| A49 | Grades reflect complementary clears per difficulty. Old saves unlock colors, forged choices fail, equipped colors survive restart and identical inputs yield identical fights | R71, R72 |
| A50 | Both stores withstand invalid data, unavailable storage, interrupted writes and sequential stale tabs. Preserve future formats and warn on session-only play | T32, T38 |
| A51 | Verify opt-in, actual cause and location, one outcome and follow-up per attempt, overflow, Stop, Clear and restart. No background quits, debug rows, saved or transmitted notes | R73, T39 |
| A52 | Preserve schedules except T37 changes. Check warning geometry, pressure, parking, both pickups, recurring openings, all 108 campaign rank 1 clears and bounded challenge pilots | A23 to A27, A44, T16, T37 |
| A53 | Inspect muted color and grayscale frames and recorded rank 3 fire. Warnings stay clear, mix stays below 0 dB and pause freezes effects and silences both buses | R74, T11, T40 |
| A54 | Exercise each page, result, confirmation, Back, focus loss and resume by touch, mouse and keyboard. No overlap, clipping or taps through overlays. Verify site loading, errors and restart | R34 to R36, R57, R58, T35 |
| A55 | Compare tick cost and peak entities on matched runs, long survival and double-shot stress. Verify phone frame budgets, APK identity and packed site limits | T12, T30, T35 |
| A56 | Observe five first-time players under step 7. Report A11 to A14, voluntary repeats, attempts per difficulty and incomplete observations separately | R73, A11 to A14 |

A15 and A16 are checked in the running game and its captures. They say the opening and map are built as described, not that people understand or enjoy them. Whether players come back is judged only by A11, with five new players.

Five players is enough to find problems. It doesn't prove the game suits a wider audience.

## Decisions

Naufaldi accepted the first five with the first version of this page. He approved the two about fighters and the full loop on December 23, 2026, and asked for the last one the same day. He also requested more variety, story and a demonstration of the time to Deadbolt. R47 to R52 describe the Stage 1 design for that request. In response to his feedback on missed Slugs and sentry clutter, R50 gives Slug limited aim correction and R11 keeps shot warnings on the guns. Later play feedback on the same day supersedes the harmless-body and tiny-center rules and the remaining projected guides: enemy bodies and active beams damage the solid hull, and every enemy warning stays local to its own emitter (R4, R5, R11, R13, R14, R29, R46, R49). On December 24, Naufaldi reported a beam firing in a different column from the gun and requested turrets, asteroids and an enemy list with patterns and damage. The two tower designs, shell damage and 15-entry layout are implementation choices for that request (R5, R11, R13, R41, R42, R49, R51, A23 to A26).

Later on December 24, Naufaldi found that enemies died too fast and their attacks were too easy to dodge, and chose the Arcade pass. Armed enemies and bulwarks after 0:34 have more health, the twin-arc pinches before it spreads, the Rail Turret sweeps, and W4 to W8 have more locks. That pass left the opening unchanged. The later flank pass adds two scouts and a third warning while keeping the two parked hits. The aim is a stage that takes most players two to four tries. That is a goal for the step 7 playtest, not something a test here can prove (R10, R12, R41, R49, A23, A24, A27).

The same day he approved a third fighter, different hulls and speeds, a new hangar and three difficulties (R53 to R55, A28 to A31). At that point Normal retained the original Arcade schedule.

On December 25 he asked for smooth motion everywhere, naming dodging and changing fighter (R56, A32). It changes only what is drawn. Rules, timings and controls are the same.

- **Three playable chapters.** On December 26, 2026, Naufaldi extended the original Launch Rail prototype through Scrap Belt and Relay Crown, with a connected story and different mechanics (R59 to R61). This replaces the locked preview after Stage 1.
- **No score.** The first question is whether the fight is fun. To add it later, count destroyed targets at the end of a run.
- **Enemy bodies and active beams are solid.** Enemy ships, shots and active beams hurt the fighter's solid central hull. Ramming costs one hull point per continuous contact and leaves the enemy intact; warnings stay local to emitters with no projected lanes, paths or gap markers.
- **Attacks come from their own muzzles.** Each charge light, shot, flash, beam and collision uses one unambiguous emitter origin and fitted beam width. A battery fires from its own x, each clamp from its own jaw, twin-arc from two barrels, and towers from their rotated barrel points. No projected guides.
- **Three difficulties.** This replaces the earlier decision to have one. The player picks Easy, Normal or Hard in the hangar. Each has its own fixed schedule. Nothing scales with the fighter, mode or rank, and nothing is random.
- **Rail defenses and debris.** Rail Turrets fire a three-shot sweep. A Siege Tower hits for two hull points with a heavy shell. Only the largest hit applies when several threats connect at once. Large asteroids split into two small ones. The Field Log gives each threat a portrait and a counter.
- **Android first.** An iPhone build needs a Mac and is separate work.
- **A website with both builds.** On December 25, 2026, Naufaldi asked for a page styled like the game where players could download the Android test build or play in a browser. On December 26 he chose Cloudflare Pages as the only automatic publishing destination. Netlify retains its earlier build.
- **Six chapters and local progression.** Version 0.4 replaces session-only unlocks and adds the rescue after the original three chapters. Save records locally without accounts or settings. Phone volume controls sound.
- **No radio lines.** Text would weaken the muted-story test.
- **Three fighters, one gun core.** This replaces the earlier decision to have two that differ only in firing pattern. They differ in hull, top speed and guns, and all must clear at rank 1.
- **The full loop.** Choose a fighter, launch from the map, fight mixed waves, upgrade, beat Deadbolt, see the next destination.
- **Build the opening first.** The map works as a briefing at a glance, and the first thirty seconds are playable in plain shapes before anyone builds the boss or final art. An early look by new people is recommended and never holds up the work.

Version 0.5 adds R68 to R74 on Android and Web. iOS and Google Play upload remain later work.

Still open:

- Whether the difficulties land where they aim: one or two tries on Easy, two to four on Normal and five to ten on Hard. Only players can answer that.
- Whether the guns feel different enough, and whether the Rail Sweeper drags against the boss. [Step 7](implementation-plan.md#7-decide-whether-it-is-fun) sets the numbers that decide.
- Whether people want to go again after losing to Deadbolt, when a retry means two minutes of waves first. Step 7 watches for this. A checkpoint would be a scope change.
- Before any public release: whether the names *Break Orbit*, *Latch*, *Rail Sweeper* and *Deadbolt* are free to use. No search has been done.
