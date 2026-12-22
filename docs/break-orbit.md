# Break Orbit

Your escort fighter launches from the last transport in a stalled evacuation fleet. By the time you reach the front of the convoy, the single gun you started with can be firing across three lanes. Ahead, a siege ship has bolted itself to the launch rail. Punch through its armor and watch the transports race past you into orbit.

**First playable:** One portrait stage, *Launch Rail*, from takeoff through the first boss. Aim for a three-minute clear. The [product requirements](prd.md) turn this proposal into rules to build against, the [technical requirements](trd.md) say how they work, and the [implementation plan](implementation-plan.md) sets the order. Where this page differs from those requirements, [they win](prd.md#the-agreement). The [build guide](development-guide.md) has hands-on advice. Nothing has been built or playtested yet.

## What levels up?

| Progress | How it changes | What survives a retry |
| --- | --- | --- |
| Stage | Destroy the boss to clear the stage. In a future campaign, each first clear unlocks the next numbered stage. | Future stage unlocks stay open. The prototype only offers Stage 1. |
| Weapon | Fly over a dropped power cell to raise the gun one rank, up to rank 3. | Nothing. Every launch starts at rank 1, including replays and future stage starts. |
| Opposition | As the scenery scrolls, formations get denser and familiar attacks overlap. | The same waves return in the same order, regardless of gun rank. |

No XP, shop or equipment screen. You can see the difference a pickup makes on the next shot. Miss both cells and you can still beat the boss.

## Stage 1: Launch Rail

Pilot Iri Vale flies *Latch*, a short, fork-nosed interceptor that usually rides under a transport. The orbital defense network has mistaken the evacuation for a hostile launch. Its unmanned siege ship, *Deadbolt*, clamps the rail shut. Iri's orders are to open the route before the fleet runs out of air. The oxygen shortage drives the story, not a countdown.

Start above the parked transports. Follow the twin rails past rows of lit launch coils. The lights go dark where Deadbolt grips the track. Keep the rails behind the action so the player can follow them without mistaking them for barriers.

**Flight.** Drag anywhere to move freely by the distance dragged. Lift to stay put and keep firing. Touch down again without snapping to the finger. Only the bright center of Latch takes damage. Start with three hull points. A hit costs one point and grants one second of immunity without reducing gun rank. Pause on interruption and wait for a deliberate resume.

**Firepower.** The nose gun fires straight up automatically. At rank 2 the fork tips add two weak diagonal shots that catch flanking scouts. At rank 3 a second forward barrel joins the nose gun, doubling straight-ahead fire against wide targets. Keep the side shots. Light each new barrel and change the firing sound. Show `GUN 1`, `GUN 2` or `GUN 3` separately from `STAGE 1`.

**Pickups.** Two marked supply skiffs each drop one hollow, spinning cell when destroyed. It drifts straight down and disappears offscreen. Fly through it to collect. A missed skiff or cell costs only that opportunity. The second drop still works if you missed the first. Never put a required key in a pickup.

### The approach

| Elapsed | Encounter | Decision |
| --- | --- | --- |
| 0:00–0:20 | Two staggered scout rows cross the rails. A sentry flashes, locks onto your position and fires one slow shot. | Line up a kill, then move after the flash. |
| 0:20–0:50 | The first skiff flies between the rails. Give its cell a quiet stretch, then bring scouts down both flanks. | Collect the cell and see the new side shots catch a scout. |
| 0:50–1:20 | A rail battery stripes one vertical lane for a second before striking. Alternate sides between strikes. | Leave the stripe, then move back over the battery to silence it. |
| 1:20–1:50 | A sentry covers the second skiff along the right rail. Crossing scouts screen a battery. | Bait the aimed shot away from the drop or let the cell go. |
| 1:50–2:00 | End the waves, clear remaining hazards and pickups, and show both clamps closing. Preview the stripes harmlessly. | Pick a clamp to attack first. |

### Boss: Deadbolt

1. **Break the grip.** The left and right clamps take turns marking a lane for one second, striking once and giving two seconds of recovery before the next warning. Either clamp can take damage. Break one and the hull tilts, exposing the drive between them. Both lane guns stop.
2. **Shoot through the gap.** The drive sends a slow wall of shots with a gap that shifts between volleys. Dodge through it. The drive opens for two seconds after each wall passes, then closes for the next volley. Slide back under it to land the forward shots. Repeat until the drive breaks.

Aim for about 30 seconds per phase on a typical run. Damage alone advances the fight. The third hit ends the attempt unless the drive breaks on the same tick, in which case the clear wins.

On victory, clear the bullets. The remaining clamp springs loose. Light the coils in sequence from the bottom of the screen and send the lead transport past Latch. Show **Stage 1 clear** and **Replay**. On defeat, hold the last hit on screen and offer **Retry**. Both restart at the first wave with three hull points and the single nose gun.

## Where the campaign could go

Stop the prototype at the launch. These stages explain what a clear would mean in a longer game.

| Stage | What changes | Boss and payoff |
| --- | --- | --- |
| 2. Scrap Belt | The lead transport draws fire from salvage drones. Weave between drifting hulls while sentries aim through the gaps. | Break the sorting ship *Shear* to open a path through the wreckage. Its recorder identifies the source of the false alert. |
| 3. Relay Crown | Climb the orbital antenna ring. Staggered pulses force a choice between following a safe gap and crossing for a cell. | Destroy the rotating transmitters on *Choirmaster*. The defense fleet stands down and the convoy leaves under escort. |

## Reference notes

The [archived classic DemonStar description](https://archive.org/details/DemonStar) describes 18 progressive levels, weapons and bosses. A [review of the original PC game](https://www.old-games.com/download/8877/demonstar) describes enemy waves and collecting matching power-ups to strengthen a weapon. Those are two different kinds of progress: getting farther through the campaign and gaining firepower while flying.

[Scott Host's Steam listing](https://store.steampowered.com/app/2577180/) describes the 2023 remaster, including new modes and revised gameplay. It isn't evidence for the original's exact balance. Break Orbit borrows the arcade rhythm. The two drops, rank rules, encounters and campaign above are new proposals. Design the ships, layouts, art and audio from scratch.

For mobile scope, [Sky Force](https://apps.apple.com/id/app/sky-force/id717233547) describes medals and [Phoenix 2](https://firigames.com/phoenix2) offers daily missions. Both can wait. The multi-phase fights described by [Danmaku Unlimited 3](https://doragongames.com/danmaku3/) pose a more useful first question: can someone spot the change in attack pattern on a small phone with the sound off?
