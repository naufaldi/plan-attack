# Break Orbit development guide

The [campaign](break-orbit.md) starts at Launch Rail. Clear Deadbolt to open Scrap Belt, then defeat Shear to reach Relay Crown. The three missions use the same touch controls and gun core. Each has its own route, hazards and two-phase boss.

Use the [product requirements](prd.md) and [technical requirements](trd.md) for the rules and wave schedule. [They win](prd.md#the-agreement) where this guide differs. The values below are examples, not measured results. Current starting values are in [one table](trd.md#starting-values), and the [implementation plan](implementation-plan.md) sets the build order and proof.

## Play the prototype

[Play on Cloudflare](https://break-orbit.pages.dev/play/) or [download the Android test APK](https://break-orbit.pages.dev/#install-title). Drag with a finger or a held mouse button. The Android build runs offline after installation. Both builds keep chapter unlocks in memory. Closing the app, restarting the browser game or reloading the page starts a new session.

GitHub Actions publishes only to [Cloudflare Pages](https://break-orbit.pages.dev/) after a successful push to `main`, including a merge. A pull request builds and checks the complete site with a throwaway key. It cannot publish. The [Netlify address](https://break-orbit.netlify.app/) still serves the older single-stage build. Use the [Cloudflare commands](../AGENTS.md#tools) for a local rehearsal or an approved manual release.

After the [project setup](../AGENTS.md#tools), run these commands from the repository root. Import once in a fresh checkout.

```powershell
tools\godot.cmd --headless --path game --import
tools\godot.cmd --path game
```

In the hangar, use **<** and **>** to change craft, pick one of its two guns and a difficulty, press **Continue**, then **Launch**. The bay fires the gun you picked. On the map, **Field Log** or a sector pin opens the optional Field Log. On **Threats**, tap a portrait for health, damage and a dodge tip. Closing the log resets the selection. Drag with one finger or the left mouse button on Windows. The gun fires automatically. A new touch starts a new drag without moving the ship. Use **Pause** and **Resume** to stop and continue.

After a clear, use **Next Chapter** for the next briefing, **Replay** to repeat that flight or **Map** to return to route selection. Retry after a loss keeps the chapter and loadout. Every new flight restores hull, starts the gun at rank 1 and puts both supply skiffs back on the route.

| Mission | First thing to check | Boss |
| --- | --- | --- |
| Launch Rail | A sentry aims where you were when it flashed. | Break either of Deadbolt’s clamps, then thread the gap. |
| Scrap Belt | Let a wreck block an attack. Move off its edge to return fire. | Use cover during Shear’s sweep. Feed scrap into the hopper. |
| Relay Crown | Read the gate lights. Cross between pulses. | Track Choirmaster’s lit transmitter. Watch for the two-blink opening. |

For a short debug session, run one of these instead of the second command.

```powershell
tools\godot.cmd --path game -- --opening --fighter=sweeper --mode=alt
tools\godot.cmd --path game -- --chapter=2
tools\godot.cmd --path game -- --chapter=3 --boss --fighter=viper --rank=3 --mode=alt --difficulty=hard
```

`--chapter=2` preselects Scrap Belt and unlocks it for that debug session. Choose a fighter and continue to the map. With `--boss`, the game opens directly on the selected boss. Chapter numbers run from 1 to 3.

**F4** runs the 34-second opening of Launch Rail. **F3** starts the selected boss. **F6** cycles Deadbolt, Shear and Choirmaster. **F1** cycles the debug fighter, **F2** the boss rank and **F5** the difficulty. The switches take `--fighter=latch|sweeper|viper`, `--difficulty=easy|normal|hard`, and `--mode=alt` for the second gun. The opening always starts at rank 1. The debug console reports how many forward volleys hit Deadbolt with the Sweeper and how many landed both banks.

To run the tests faster, start four copies at once, each with its own part. `--only=` runs the tests whose name contains the text.

```powershell
tools\godot.cmd --headless --path game --script res://test/run_tests.gd -- --shard=1/4
tools\godot.cmd --headless --path game --script res://test/run_tests.gd -- --only=hangar
```

To build the offline Android APK, create the output folder and export with the project wrapper.

```powershell
New-Item -ItemType Directory -Force build
tools\godot.cmd --headless --path game --export-debug Android ../build/break-orbit-debug.apk
```

For T3 testing on this PC, check the shared emulator is free first. Run `powershell -NoProfile -File tools\emulator.ps1 -Panel` to boot the disposable read-only copy and install the APK. Open that running copy in the Device panel, launch Break Orbit there, and shut the copy down through the panel after the check.

## 1. Try the flight on paper

Draw the rails on a phone-sized rectangle. Put a coin near the bottom for Latch, a skiff halfway up and two scouts near the edges. Draw a straight line up from the coin for the nose gun. Slide the coin under the skiff, remove the skiff and slide a paper cell down the rail. On contact, add two diagonal lines to the coin's firing pattern.

Swap in a second coin for the Rail Sweeper and draw two parallel lines, as far apart as the rails you drew. Slide a scout sideways across both coins' lines. Then park each coin under a wide clamp. The Sweeper should touch the scout for longer, and you should see how far off center it can sit before one line misses the clamp.

Try again with a sentry. Mark the coin's current position, then move a shot toward that mark. Can the pilot draw fire to one side and still reach the cell? If there's no escape, change the sentry's timing before adding more enemies.

Draw the ending beside the playfield: dark rail and stopped transports, one broken clamp and an open drive, then lit coils and a transport overtaking the fighter with the other craft aboard. Ask someone to point out the target and explain who got through without reading a caption.

## 2. Put a rough scene on a phone

Try Godot 4 and GDScript. The [first 2D game tutorial](https://docs.godotengine.org/en/stable/getting_started/first_2d_game/index.html) introduces reusable scenes for the player, enemies and status display. Start with a portrait rectangle, a triangle for the fighter and a dot at its center. Save the finished art for later.

Pick a phone you can use regularly. For Android, install matching export templates, configure Android export, authorize USB debugging and mark the export preset runnable. Follow [Godot's device instructions](https://docs.godotengine.org/en/stable/tutorials/export/one-click_deploy.html). Change the dot size and run again. Record the device and engine version once you see the change.

## 3. Make movement and damage reliable

Start the fighter above the thumb. Track one finger from touch down. Apply each [drag delta](https://docs.godotengine.org/en/stable/classes/class_inputeventscreendrag.html) in playfield units and keep the ship inside the arena. Forget the touch on lift or interruption. Keep automatic fire running on lift, but freeze the whole encounter when the app loses focus. Require a tap to resume.

Add a stationary square to shoot, one slow incoming bullet and three hull marks. Remove shots on impact or exit. Give enemy bullets solid outlines, friendly shots thin trails and cells hollow centers. Test in grayscale with sound off.

**Check on the phone:** Regrip at either edge without jumping. Graze an outer wing tip safely. Ram a scout and check that the collision costs one point even while you overlap. Swipe through a live shot and confirm that the hit registers. Take two normal hits less than a second apart and lose only one hull point. Take a heavy shell at full hull and check that it costs exactly two points. Confirm the thumb doesn't hide the next threat.

## 4. Make the second shot worth chasing

Start with one skiff and no hostile fire. Destroying the skiff releases one cell at its position. Remove the cell on collection before raising gun rank by one, capped at 3. Apply the new pattern on the next firing cycle. Leave existing shots alone.

| Rank | Fire on each cycle | Show the change |
| --- | --- | --- |
| 1 | Spear: one 2-damage shot every 12 ticks. Slug: one 3-damage shot every 18 ticks. Twin: two 1-damage shots every 12 ticks. Rapid: one 1-damage shot every 6 ticks, alternating sides. Burst: four 1-damage shots 3 ticks apart every 24 ticks. Spread: a 2-damage center and two 1-damage sides every 15 ticks | Light the active barrels, or both rail barrels. |
| 2 | Keep the forward fire and add two weaker diagonal shots on the shared 12-tick side cycle | Light the side barrels. Place scouts where the diagonals will hit. |
| 3 | Keep both diagonals and double the selected mode's forward fire: Spear two heavy shots, Slug two 3-damage shots, Twin a pair per bank, Rapid two-shot banks alternating sides, Burst pairs, Spread two center shots | Light the extra barrels. Place a wide target where all the forward shots land. |

Keep each mode's pattern in the `Fighter` resource, not in separate ship code. Share the forward/data helpers between the fighter-screen preview and `Encounter` so the preview can't drift from the fight. Show a small spark for every shot that lands, so a Sweeper pilot can see when only one barrel is hitting. Keep diagonal volleys on the 12-tick clock in every mode even when forward fire runs at 6 or 18 ticks. Track Rapid's side parity on the encounter, not the view.

Update the gun number and sound on collection. Keep the stage number at 1. Add the second skiff and try collecting neither cell, only the second, then both. Expect ranks 1, 2 and 3 respectively. Take a hit and confirm the pattern stays the same. Repeat with the other fighters and both modes. Try a cell pickup on a Rapid volley boundary and confirm the next volley is clean.

## 5. Join the waves

Use the [spawn list](trd.md#spawn-list), not the summary in the design. Keep every change inside the [enemy limits](trd.md#enemy-behavior). Run the clock only during active play. Try each group alone before joining them. In W1, check that a quick Latch pilot can destroy the sentry before it flashes, and that a slow one still has room to step aside. Scroll the rails behind the enemies. Light the sentry gun when it locks its aim. Charge the battery at its own muzzle for one second. Draw the beam only while it can hurt the fighter. Destroying a battery cancels its pending strike.

Check the second drop with both basic guns. If the skiff leaves before a pilot who lines up immediately can destroy it, slow it down. If the cell lands in an unavoidable strike, offset the warning. Keep the same spawns for every rank.

At 1:50, stop spawning, remove wave enemies, bullets and cells, and cancel pending attacks. Spend ten seconds showing the clamps and harmless warnings. Start the fight at 2:00 with the player's current hull and gun.

Add the four subtypes as variants on the existing base kinds so counts and T16 ceilings stay in one budget. Keep the W1 to W3 entries and W4's first two pairs unchanged. Twin-arc sentries store two aim directions at flash start, light both guns without drawing the paths and fire those same stored directions. The first volley aims each barrel at the fighter, the next spreads around it, and so on in turn. Clamp each angle so both shots point down at lane edges, and clamp the base angle before spreading it so that pair stays symmetric. Carriage batteries lock their x on the warning tick, hold still through warning and strike, then glide on. Give the W7 escort skiff a short pause that still leaves time to break it, collect the cell and clear the screen before 1:38. Put sector boundaries and names in `LaunchRail`, not in the view. Emit a `sector_entered` event only on the boundary ticks and have `sfx.gd` play the chime from that event.

### Match each attack to its gun

Keep the charge light, firing flash and bullet on the same port. Record the release ticks of a twin sentry and a Rail Turret. The twin should show two origins on one tick. The turret should show three, one after another, with the barrels still to fire staying lit. On the Siege Tower, the bright ring marks a heavy shell. Check one hit from full hull and one with only two points left.

Fly down one side as the center battery in W5 fires. The beam should drop directly from its barrel and leave the player unharmed. Move under the gun during a later strike to check the damage area. Repeat for the carriage after it stops. Each boss jaw also fires straight down. Draw only a local glow before discharge.

Break a large asteroid over clear space. Check that the cracks appear first, then two small rocks start where it broke and split to either side. The pieces can be shot or dodged. All remaining debris leaves at 1:50.

### Check the opening early

This is recommended, not required. The best time is once W1 to W3 and the first scouts of W4 work. One or two people are better than none. If nobody is available, write down that it wasn't checked and keep building. Use plain shapes, the debug opening build and a muted phone. Pick people who have never seen the game, and don't use them again for the full run in section 8. Don't tell them what comes later.

1. Show the map picture for five seconds, then put it away. Ask: “What's going on there? What do you think you'd have to do?” Don't correct the answer.
2. Set the fighter yourself. Start the first and third person in Latch and the second in the Rail Sweeper. Hand over the phone and say only “Try this flight.”
3. Say nothing while they play. If they ask what to do, say “Whatever you think.”
4. When **Retry** appears, stay quiet for twenty seconds. Don't look at the button. Write down what they do.
5. Then ask: “Talk me through that.” After they finish: “How did you know when to move?” and “Did your ship stay the same the whole time?”
6. Switch the fighter and say “Try this one.” Afterwards ask: “What was that one like?” Only if they don't compare the two, ask “Same or different?” and note that you had to.

| Write down | Because |
| --- | --- |
| When they first drag, and whether they try tapping first | Nothing on screen explains steering |
| Hit or missed by the 0:05 shot, then by the 0:12 shot | Missing the second one after seeing the first suggests they learned it. Standing somewhere else by luck doesn't, so check it against what they say |
| Whether they aim at scouts or drift through them | Unarmed scouts may feel pointless |
| When they get the cell, and what they do until 0:30 | The quiet stretch may be too long |
| Another go before you speak, after you speak, or none | Only the first counts |
| Their own words for the flash, the cell and each gun | Later screens can use them |

Write what happened, not what you think they felt. A second go here is a hint, because the practice run ends at 0:34 with Retry as the only button. A pilot who rams several ships can still lose earlier. Compare the notes with the [table in step 4a](implementation-plan.md#4a-fly-the-opening), change one thing and test again.

## 6. Build Deadbolt one phase at a time

First, give each clamp its own health. Alternate left and right: one second of warning, one strike, two seconds of rest. Destroy either clamp to cancel both guns and expose the drive. Try each side separately. Shooting the drive early should do nothing.

Light the closed drive housing. After half a second, release slow red shots from its launch ports. Show the same ports across the entire rack so the opening is only visible once the shots leave. Let the player find the gap between pellets. Move it only between walls. When the wall clears the arena, open the drive for two seconds. Show the opening with retracting plates. Close them before firing again. Only an open drive takes damage.

Tune health with rank 1 first, in every fighter. Count how many forward shots land in a good opening. The Sweeper needs both barrels on target to keep up, so also try it off center and see how long the fight gets. Then try rank 3. If the boss dies before the player sees a gap change, adjust the health or firing rate. Aim for roughly a minute across both phases, with no timeout.

## 7. Connect the endings and reset

Resolve damage together at the end of each simulation tick. Check for a defeated boss before zero hull so a simultaneous finish awards the clear. Trigger only one ending.

- **Before launch:** Show the selected fighter firing its selected gun in the hangar, with the difficulty picked, then the map with its four-sector picture, the briefing, **Launch**, **Back**, **Field Log** and sector pins. The optional log opens over the map on Route, Craft or Threats. A sector pin opens Route on that sector. Close and Back return to the map, and the log never lets a tap through to Launch or Back behind it. Back on the plain map returns to the fighters.
- **During flight:** Keep the four-sector backdrop changes and HUD progress strip driven by encounter state. The strip fills over 0:00 to 1:50 and lights the lock pip at 2:00.
- **Win.** Stop attacks and remove shots. On Launch Rail, release the remaining clamp, light the rail and let the transport pass. Show the current dispatch. Only Chapters 1 and 2 have a next chapter.
- **Loss:** Freeze the final hit and show **Retry** and **Map**.
- **Restart.** Drop the old encounter, including pending attacks and touches. Start this chapter with its own encounter, full hull, both drops and rank 1. Keep the chosen craft, gun and difficulty.

Lose after collecting both cells, retry, win and replay. Check for leftover projectiles, live gates, missing drops or a boss already taking damage. Pause a warning and confirm that it has the same time left on Resume. Open the log from a sector pin and confirm the controls behind it stay inactive. After all three clears, change the fighter and replay an earlier chapter. A cold start should restore the initial selection and locks.

## 8. Hand over the phone

Use the smallest available phone, muted. Pick people who have never seen the game, including the opening check. Say “Try this flight.” Don't explain the cells or the guns. After the first run, stay quiet for twenty seconds and see whether they play again. A second run you suggested doesn't count.

Then ask “Talk me through that,” and let them finish before asking anything narrower. Follow with: “What hit you, and could you see it coming? Did your ship change, and what did that? What did the first enemies do? What opened the rail? Where next?” Finally ask them to fly the other fighter and say what it was like. Watch whether the player deliberately goes for a drop and retries without help. If you skip ahead to show the boss, record that separately from full runs.

Log the device, build, fighter, pickups, first confusing moment, time to clear or time and cause of defeat, and one change to try. If a player confuses a cell with a bullet, fix its shape before adding text. If they miss the convoy leaving, hold the result screen back a little longer.

**Stop when** you've observed a full phone clear with upgraded fire and another at rank 1 in each fighter, and a new player can explain the pickup and the rescue. Cut music, chatter and extra formations before cutting either fighter's gun, either drop, a warning or the ending. Leave saved unlocks, medals and a hangar out of this build.
