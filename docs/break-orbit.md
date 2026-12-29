# Break Orbit

Five transports wait under Rail 01. Their windows are going dark one deck at a time. Iri Vale can arm one fighter. Her sister Nell is aboard Sable-4, and the only signal getting through is a cabin lamp blinking twice.

**Play the campaign.** Pick a fighter, gun mode and difficulty, then launch from the orbital map. The first three chapters follow the five transports out of danger. The last three send Iri back for the escorts. Each flight has four named sectors and a boss. A clean run takes about three minutes per chapter. [Play in a browser](https://break-orbit.pages.dev/play/) or [download the Android test build](https://break-orbit.pages.dev/#install-title). Check the version on the site for the published chapter count. See the [game rules](prd.md), [technical requirements](trd.md) and [build guide](development-guide.md) for implementation details.

## What levels up?

| Progress | How it changes | What survives a retry |
| --- | --- | --- |
| Chapter | Finish the victory sequence on any difficulty. The dispatch opens the next chapter. | Choose any open chapter. The map starts at the furthest one you reached. |
| Records | Beat your best flight time or earn another medal. | A slower run keeps your faster time. Each chapter has separate records for Easy, Normal and Hard. |
| Weapon | Pick one of two gun modes in the hangar. Fly over a dropped power cell to raise the gun one rank, up to rank 3. | The gun mode stays selected. Every launch starts at rank 1, including retries, replays and the next chapter. |
| Opposition | Ships screen the guns bolted to the rail. Broken ore drifts through the shooting lanes. The Siege Tower can take two hull points with one shell. | The same waves return in the same order on each difficulty, regardless of fighter, gun rank or mode. |

**Try a different run.** Finish at rank 1 for **Stock Guns**, then replay and collect both cells for **Fully Charged**. Finish with full hull for **Untouched**. Medals accumulate across clears. They never change your firepower or lock a route. On a loss, the screen names the threat that hit you and gives a dodge tip.

The game saves completed chapters, medals and best times locally. The browser and Android app keep separate records. Restarting returns you to the hangar with Rail Sweeper, Twin and Normal selected. A flight in progress ends. A **Session Only** warning means new records may be lost when you close or reload the game.

## Stage 1: Launch Rail

### The route and map

Launch Rail climbs through four named sectors toward Deadbolt. The map is a picture of the problem and the journey: lit transports wait at the bottom in Berth Yard, the rail runs past Capacitor Spine and Lockdown Gate, and Deadbolt is clamped across Clamp Head with the coils dark in its grip. It points the way the player will fly, so when the sector scenery reaches Deadbolt at the end of the approach, the player already knows what it is. How to beat the ship stays a surprise.

Sector arrival times are 0:00 Berth Yard, 0:20 Capacitor Spine, 1:05 Lockdown Gate and 1:50 Clamp Head, with Deadbolt active at 2:00. Each pin shows its flight time. The map distinguishes first contact at 1:50 from the first harmful warning at 2:00. From the Launch tap, add two seconds for the drop. During flight a slim four-segment progress strip in the HUD status band shows the ship moving toward a Deadbolt lock pip, which lights at 2:00. There are no countdown digits.

**Launch** always takes one tap on an open route. Tap **Field Log** or one of the four sector pins to inspect the route before takeoff. After the first clear, **Next Chapter** takes you to Scrap Belt.

### Two blinks

Iri Vale and her sister Nell used to fix the berth lights. When the radios cut out, one of them would flash a cabin lamp twice. It meant **safe**. Nell sends that signal from Sable-4 just before Iri drops. During the escape, the same cabin flashes twice as the ship passes. Iri answers with her wing lights. No dialogue interrupts flight.

### Field Log

The Field Log lives only on the orbital map. It has three tabs and never opens during flight.

| Tab | What it tells you |
| --- | --- |
| Route | The four sectors with their arrival times and short notes on what waits there. A sector pin opens this tab with that sector selected. |
| Craft | Pilot Iri Vale, the single Mk-IV Gun Core, the two craft left docked, and what each gun mode does. |
| Threats | Tap a chapter portrait to see its health, damage, attack pattern, counter and place in the evacuation story. |

Route notes:
- `0:00 · BERTH YARD`: Five transports wait with their lamps on. Nell signals from a cabin aboard Sable-4 and Iri drops away.
- `0:20 · CAPACITOR SPINE`: Exposed relay coils feed the launch rail. Supply skiffs siphon civilian charge here to arm the upper batteries.
- `1:05 · LOCKDOWN GATE`: The evacuation order has lost its seal. Under Directive 4, the old defense grid now treats all five transports as hostile. A carriage battery slides into place under the relay dishes.
- `1:50 · CLAMP HEAD`: Deadbolt grips the terminus with twin hydraulic jaws. Beyond its clamps the rail coils run dark.

Craft notes:
- Pilot Iri Vale has one working Mk-IV Gun Core. The two craft left behind stay docked dark under Ark Sable-4.
- Latch: Harbor Escort #07. Built to stop boarders near transport hulls. Modes: Spear (steady heavy beam) or Slug (slow high-impact breech that breaks scouts in one hit).
- Rail Sweeper: Maintenance Rig #14. Built to clear slag off the twin rails. Directive 4 fires on it anyway. Modes: Twin (paired parallel rails) or Rapid (alternating high-cadence stream).
- Viper: Courier Racer #22. Built to run medicine between moving ships. Fast, with a thin hull. Modes: Burst (four quick rounds, then a pause) or Spread (an angled fan of three).

Threat notes:
- Scout and Weaver: Unarmed spotter drones that crowd firing lanes. Their bodies hurt on contact. Weavers bank across two rails to break target lock.
- Bulwark: Heavy unarmed salvage barge repurposed as a moving shield ahead of defense guns. Its hull hurts on contact.
- Sentry and Twin-Arc: Automated pickets. A single bright muzzle marks a standard picket. Two muzzles close on your last fix with the first pair, then open into a narrow V with the next. Their bodies hurt on contact.
- Battery and Carriage: Rail dischargers under Deadbolt's relay. They charge locally at the gun, then fire straight down from the same barrel. Carriage units slide along the gantry between strikes, locking down before discharge.
- The supply skiff and its escort haul stolen coil charge. Break them for power cells.
- Directive 4 took over the mining mounts when the evacuation order lost its seal. The Rail Turret still sweeps its three bores one after another, the way it cleared loose slag. The Siege Tower once punched a path through the Scrap Belt. It now turns that heavy shell on the convoy.
- Rail discharges have shaken loose two sizes of asteroid. Hot cracks spread through the big ones. Shoot one early and let its two fragments drift apart.
- Deadbolt grips Rail 01 with two clamps. Each jaw fires down from its own barrel. After either jaw breaks, a row of launch ports feeds the walls of pellets that guard the drive.

Deadbolt’s clamps come loose, but the defense fleet is still tracking the convoy. A signal leads Iri to Shear, the sorting ship that logged the last signed evacuation order.

### One gun, three craft

Pilot Iri Vale has one working gun core and three hulls to bolt it into. The two she leaves behind hang dark under the lead transport and go wherever the fleet goes.

| Craft | What it was built for | Modes | How it feels |
| --- | --- | --- | --- |
| *Latch*, a short, fork-nosed escort | Stopping one attacker near a transport | **Spear:** one heavy shot every 12 ticks. **Slug:** one 3-damage shot every 18 ticks, two barrels at rank 3 | Spear follows a target and finishes it. Slug trades speed for one-hit scout kills, and its round carries on into the next light target. Latch is slow and has five hull points |
| *Rail Sweeper*, a blunt maintenance craft | Clearing debris off the twin rails | **Twin:** two light shots, one for each rail, every 12 ticks. **Rapid:** one 1-damage shot every 6 ticks, alternating sides | Twin holds a position and lets scouts cross both lines. Rapid paints a steady stream side to side. It has four hull points and average speed |
| *Viper*, a needle-nosed courier racer | Running medicine between moving ships | **Burst:** four 1-damage shots in a row, then a pause. **Spread:** a fan of three shots every 15 ticks | Burst rewards lining up before you fire. Spread covers the flanks and hits hardest up close. Viper is the fastest craft and has three hull points |

Hit area and upgrades are the same for all three. Drag moves every craft by the same distance. Top speed only limits a fast swipe. The hangar opens on the Rail Sweeper with Twin and Normal selected. It shows one craft at a time, firing its real gun, with four bars for hull, speed, firepower and coverage. The gun choice is remembered per craft and stays on Retry and Replay.

**Difficulty.** Easy, Normal and Hard fly the same route and story. Easy has fewer guns, longer warnings and more rest between Deadbolt's attacks. Normal is the arcade challenge. Hard sends tighter formations, faster shots and turrets that change the direction of their sweep. The [technical requirements](trd.md#fighters-difficulty-and-the-hangar) list the numbers.

Every mode shares the same rank 2 side shots on a 12-tick cycle and doubles forward fire at rank 3.

The story explains the difference and the enemies. The network shoots at its own maintenance craft because the rule makes no exceptions. Batteries are the rail's old debris dischargers, turned on people. Skiffs feed them charge, so every cell is stolen power.

### The rail

The orbital defense network has mistaken the evacuation for a hostile launch. Its unmanned siege ship, *Deadbolt*, clamps the rail shut. Iri's orders are to open the route before the fleet runs out of air. The oxygen shortage gives Iri a reason to hurry. The game has no oxygen timer.

Start above the parked transports in Berth Yard. Follow the twin rails past the capacitor coils of Capacitor Spine and the armored baffles of Lockdown Gate. The lights go dark where Deadbolt grips Clamp Head. Keep the rails behind the action so the player can follow them without mistaking them for barriers. Docked transports pass in the first sectors, their windows dimmer as the air runs low.

**Flight.** Drag anywhere to move freely by the distance dragged. Lift to stay put and keep firing. Touch down again without snapping to the finger. Protect your bright core, inner armor and nose. Grazes on the wing tips or exhaust are safe. Start with five hull points in Latch, four in the Rail Sweeper or three in Viper. A heavy shell costs two points. Other hits cost one. The strongest hit in a tick applies once and grants one second of immunity without reducing gun rank. Ramming an enemy hurts only you and costs one point per continuous contact while the enemy stays intact. Watch the guns light up, dodge the live beams and steer between the falling pellets. Pause on interruption and wait for a deliberate resume.

**Firepower.** The gun fires automatically. Slug can angle a few degrees at launch to catch a nearby attacker. Steer to switch lanes or line up a boss part. At rank 2 every mode adds two weak diagonal shots that catch flanking scouts. At rank 3 the forward fire doubles for that mode: Latch Spear gains a second heavy barrel, Latch Slug fires two 3-damage barrels, Sweeper Twin pairs each bank, Sweeper Rapid fires two-shot banks on alternating sides, Viper Burst fires in pairs and Viper Spread doubles its center. Keep the side shots. Light each new barrel and change the firing sound. Show `GUN 1`, `GUN 2` or `GUN 3` separately from `STAGE 1`.

**Pickups.** Two marked supply skiffs each drop one hollow, spinning cell when destroyed. It drifts straight down and disappears offscreen. Fly through it to collect. A missed skiff or cell costs only that opportunity. The second drop still works if you missed the first. Never put a required key in a pickup.

### The approach

| Elapsed | Encounter | Decision |
| --- | --- | --- |
| 0:00–0:20 | Scouts cross from both sides while a sentry settles above them, flashes, locks onto your position and fires one slow shot. A second sentry then covers a column of scouts. | Chase the scouts or silence the sentry. Next, bait its shot away and swing back. |
| 0:20–0:52 | Two scouts bank in from alternate sides as a skiff crosses the rails. A sentry on the right covers two more pairs. A Rail Turret sweeps three times, then two diving scouts split around a twin sentry. Weavers and tumbling ore follow. | Catch the cell. Let the side shots clear the scouts as you dodge the right sentry. Wait for the turret's last barrel, then sidestep each twin flash. Leave room for the rock fragments to separate. |
| 0:52–1:20 | A bulwark shields a battery that fires down the center. At Lockdown Gate the next beam gun slides across the middle on its carriage, taking turns with a turret on the left. | Break the shield or shoot past its edge. Stay clear of the glowing barrel, then move under it to fire back. |
| 1:20–1:50 | A shielded twin sentry covers the second skiff as it pauses. A scout drops in front of the next twin on the left while another crosses from the right. The Siege Tower arrives at 1:38 behind a bulwark, followed by a twin sentry and a large asteroid. | Decide whether to chase the last cell, then break through the scout on the left or dodge the volley. Dodge the heavy shell first. A direct hit costs two hull points. |
| 1:50–2:00 | End the waves, clear remaining hazards and pickups, and show both clamps closing. Preview the clamp charge and local discharge harmlessly. | Pick a clamp to attack first. |

On Normal the approach has 51 scheduled enemies and obstacles. At most two armed enemies are on screen. Only one gun attacks at a time, with at least a quarter second between the last shot of one attack and the next warning. A large asteroid releases two smaller rocks only when shot apart. The [stage table](trd.md#enemy-behavior) gives the schedule, health budget and peak counts.

### Boss: Deadbolt

1. **Break the grip.** The left and right clamps take turns charging locally for one second, firing one solid beam straight down from the lit jaw, and giving two seconds of recovery before the next charge. Either clamp can take damage. Break one and the hull tilts, exposing the drive between them. Both guns stop.
2. **Shoot through the gap.** The drive charges locally on its housing, then sends a slow wall of red shots with one natural gap that shifts between walls. Read the gap from the falling pellets and dodge through it. The drive opens for two seconds after each wall passes, then closes for the next volley. Slide back under it to land the forward shots. Repeat until the drive breaks.

Aim for about 30 seconds per phase on a typical run. Damage alone advances the fight. Losing the last hull point ends the attempt unless the drive breaks on the same tick, in which case the clear wins. Unarmed enemy bodies are solid too: ramming one hurts only you and leaves it intact.

On victory, clear the bullets. The remaining clamp springs loose. Light the coils in sequence from the bottom of the screen and send the lead transport past you with the other two craft still aboard. Show **Stage 1 clear**, then the two-line epilogue dispatch:

- `TWO BLINKS FROM SABLE-4.`
- `NELL IS SAFE. IRI BLINKS BACK.`

**Next Chapter** takes Iri to the wrecks. **Replay** starts another attempt with the same loadout. **Map** lets the player choose a route or return to the hangar. On defeat, **Retry** starts the same chapter with full hull and a rank 1 gun.

## Stage 2: Scrap Belt

Shear once sorted derelict ships into salvage lanes. Its recorder kept the last signed evacuation order. Now its cutters are turning toward the convoy.

| Sector | What changes for Iri |
| --- | --- |
| Outer Drift, 0:00 | Steer behind a drifting wreck to block a shot. Slip out from cover to fire back. |
| Breaker Lanes, 0:20 | A Magpie races you to the skiff’s cell. Shoot the thief before it carries the cell out of reach. |
| Magnet Yard, 1:05 | A Winch hauls your cover sideways. Shoot its lit spool before the pull, or follow the wreck to stay behind it. |
| Sorting Floor, 1:50 | Shear lowers its arms over the belt. Watch the rehearsal before the cutting beam goes live at 2:00. |

### Shear

Keep the slab between your fighter and the cutter as it sweeps. Move out to take down each arm. Once both break, slip under a falling block and let your gun drive it back up the chute. While the hopper is jammed, line up with its exposed core. Another block arrives after a miss.

### The fifth name

The order is genuine. Iri counts the ships on it twice. Four names. No Sable-4.

Nell broke the seal before the fleet could leave without her ship. She expected a delay and a recount. Instead, Directive 4 flagged every launch as hostile. Opening the rail got the transports moving, but the relay is still broadcasting the alert.

## Stage 3: Relay Crown

A new order comes through from Nell. This one names all five ships. Iri needs a gap in Choirmaster’s broadcast to send it to the guards before the convoy arrives.

| Sector | What changes for Iri |
| --- | --- |
| Lower Ring, 0:00 | Wait for the arc to go dark before crossing the gate. Holding position is sometimes the best dodge. |
| Chorus Line, 0:20 | An Echo copies another gun’s shot. Silence the source, or dodge twice as you cross for the cell. |
| Signal Gate, 1:05 | Take out the Warden protecting the gun. Time the crossing while the gate goes dark. |
| Crown Mast, 1:50 | Three transmitters circle Choirmaster. Track the one lighting up before the fight begins at 2:00. |

### Choirmaster

Line up with the lit transmitter. Each one you break makes the rest spin faster. Once all three are down, a single blink warns of a ring of shots. Steer through the gap, then look for it in a different place on the next ring. Two short blinks are the signal Iri and Nell used when they repaired the berth lights together. The core is opening. Slip through the last ring as you line up your shot.

### All five

Iri sends the new order as the array falls silent. For the first time since launch, the guard ships turn their guns away from the transports. Two flashes come from Sable-4. A guard ship answers. Then another. Iri counts five transports crossing the ring under escort.

All five transports make port. The berths for their escorts stay dark.

## Stage 4: Solar Furnace

At **Ember Dock**, watch the lamp fill. In **Flare Array** and **Shadow Arc**, follow the turning shield and keep your entire hull in its shadow when the light breaks through. The Cinders dive in pairs, so leave room to slide past the second one.

In **Sun Chamber**, Heliostat has to open its core to cool after each flare. Move under the bright diamond and fire. Missed the opening? Get back into the shadow for the next one.

Nell finds the morning log. The escorts came through this way.

## Stage 5: Ghost Fleet

Watch for ripples in **Quiet Reach**. A ripple cannot hit you. Once the ship appears, it commits to a dive. Move across its nose and let it pass. In **Echo Line** and **Veil Gate**, a Corsair can send a dart down the same path first.

At **Flagship Bay**, the Pale Admiral projects two hollow copies. Follow the three prongs on the real ship. Dodge the fan of darts, then aim at the open diamond. The next cycle can put the Admiral in a different berth.

As the jammer cuts out, Nell recognizes two blinks. The escorts are still alive.

## Stage 6: Event Horizon

In **Drift Rim**, try a short drag near a gravity well, then lift to hold your position. The well bends both sides’ shots. In **Well Field** and **Tidal Path**, watch where your rounds land and adjust as the wells cross.

At **Anchor Core**, break both stabilizers. The Anchor reverses the pull after firing, so check the direction of the arrows around each well before you line up with the exposed core.

The escorts flash twice on their way in. Nell switches off the beacon. For the first time in years, the sisters walk home together.

**Replay** starts Event Horizon again from Drift Rim with your current loadout. **Map** lets you chase a time or a missing medal on any of the six routes.

## Reference notes

The [archived classic DemonStar description](https://archive.org/details/DemonStar) describes 18 progressive levels, weapons and bosses. A [review of the original PC game](https://www.old-games.com/download/8877/demonstar) describes enemy waves and collecting matching power-ups to strengthen a weapon. Those are two different kinds of progress: getting farther through the campaign and gaining firepower while flying.

[Scott Host's Steam listing](https://store.steampowered.com/app/2577180/) describes the 2023 remaster, including new modes and revised gameplay. It isn't evidence for the original's exact balance. Break Orbit borrows the arcade rhythm. The three craft, drops, rank rules, encounters and campaign above are its own. Design the ships, layouts, art and audio from scratch.

For mobile scope, [Sky Force](https://apps.apple.com/id/app/sky-force/id717233547) describes medals and [Phoenix 2](https://firigames.com/phoenix2) offers daily missions. Both can wait. The multi-phase fights described by [Danmaku Unlimited 3](https://doragongames.com/danmaku3/) pose a more useful first question: can someone spot the change in attack pattern on a small phone with the sound off?
