# Break Orbit: build Launch Rail

Build [Stage 1](break-orbit.md) through Deadbolt and stop. A player should start with one gun, notice a stronger shot after collecting a cell, fight through tougher waves and free the convoy. A second player who misses both cells should still have a fair shot at the same ending.

Use the [product requirements](prd.md) and [technical requirements](trd.md) for the rules and wave schedule. [They win](prd.md#the-agreement) where this guide differs. The values below are examples, not measured results. Current starting values are in [one table](trd.md#starting-values), and the [implementation plan](implementation-plan.md) sets the build order and proof.

## 1. Try the flight on paper

Draw the rails on a phone-sized rectangle. Put a coin near the bottom for Latch, a skiff halfway up and two scouts near the edges. Draw a straight line up from the coin for the nose gun. Slide the coin under the skiff, remove the skiff and slide a paper cell down the rail. On contact, add two diagonal lines to the coin's firing pattern.

Try again with a sentry. Mark the coin's current position, then move a shot toward that mark. Can the pilot draw fire to one side and still reach the cell? If there's no escape, change the sentry's timing before adding more enemies.

Draw the ending beside the playfield: dark rail and stopped transports, one broken clamp and an open drive, then lit coils and a transport overtaking the fighter. Ask someone to point out the target and explain who got through without reading a caption.

## 2. Put a rough scene on a phone

Try Godot 4 and GDScript. The [first 2D game tutorial](https://docs.godotengine.org/en/stable/getting_started/first_2d_game/index.html) introduces reusable scenes for the player, enemies and status display. Start with a portrait rectangle, a triangle for Latch and a dot at its center. Save the finished art for later.

Pick a phone you can use regularly. For Android, install matching export templates, configure Android export, authorize USB debugging and mark the export preset runnable. Follow [Godot's device instructions](https://docs.godotengine.org/en/stable/tutorials/export/one-click_deploy.html). Change the dot size and run again. Record the device and engine version once you see the change.

## 3. Make movement and damage reliable

Start Latch above the thumb. Track one finger from touch down. Apply each [drag delta](https://docs.godotengine.org/en/stable/classes/class_inputeventscreendrag.html) in playfield units and keep the ship inside the arena. Forget the touch on lift or interruption. Keep automatic fire running on lift, but freeze the whole encounter when the app loses focus. Require a tap to resume.

Add a stationary square to shoot, one slow incoming bullet and three hull marks. Remove shots on impact or exit. Give enemy bullets solid outlines, friendly shots thin trails and cells hollow centers. Test in grayscale with sound off.

**Check on the phone:** Regrip at either edge without jumping. Clip a wing for no damage. Take two center hits less than a second apart and lose only one hull point. Confirm the thumb doesn't hide the next threat.

## 4. Make the second shot worth chasing

Start with one skiff and no hostile fire. Destroying the skiff releases one cell at its position. Remove the cell on collection before raising gun rank by one, capped at 3. Apply the new pattern on the next firing cycle. Leave existing shots alone.

| Rank | Fire on each cycle | Show the change |
| --- | --- | --- |
| 1 | One forward shot | Light the nose. |
| 2 | Keep the nose shot and add two weaker diagonal shots | Light both fork tips. Place scouts where the diagonals will hit. |
| 3 | Keep both diagonals and fire two forward shots | Light the second barrel. Place a wide target where both forward shots land. |

Update the gun number and sound on collection. Keep the stage number at 1. Add the second skiff and try collecting neither cell, only the second, then both. Expect ranks 1, 2 and 3 respectively. Take a hit and confirm the pattern stays the same.

## 5. Join the waves

Use [the approach table](break-orbit.md#the-approach) as the spawn list. Run the clock only during active play. Try each group alone before joining them. Scroll the rails behind the enemies. Let the sentry lock its aim before firing, and make the battery's striped warning fill for a full second. Destroying a battery cancels its pending strike.

Check the second drop with the basic gun. If the skiff leaves before a pilot who lines up immediately can destroy it, slow it down. If the cell lands in an unavoidable strike, offset the warning. Keep the same spawns for every rank.

At 1:50, stop spawning, remove wave enemies, bullets and cells, and cancel pending attacks. Spend ten seconds showing the clamps and harmless warnings. Start the fight at 2:00 with the player's current hull and gun.

## 6. Build Deadbolt one phase at a time

First, give each clamp its own health. Alternate left and right: one second of warning, one strike, two seconds of rest. Destroy either clamp to cancel both guns and expose the drive. Try each side separately. Shooting the drive early should do nothing.

Next, spawn one wall of slow shots. Move the gap between walls, never while a wall is crossing the fighter. When the wall clears the arena, open the drive for two seconds. Show the opening with retracting plates. Close them before firing again. Only an open drive takes damage.

Tune health with rank 1 first. Count how many forward shots land in a good opening. For example, if eight shots land and you want four good openings, start with 32 points of drive health at one damage per shot. Then try rank 3. If the boss dies before the player sees a gap change, adjust the health or firing rate. Aim for roughly a minute across both phases, with no timeout.

## 7. Connect the endings and reset

Resolve damage together at the end of each simulation tick. Check for a destroyed drive before checking for zero hull so a simultaneous finish awards the clear. Trigger only one ending.

- **Win:** Stop attacks, remove shots, release the second clamp and light the rails. Let the transport pass before showing **Stage 1 clear** and **Replay**.
- **Loss:** Freeze the final hit and show **Retry**.
- **Either restart:** Discard the old encounter, including pending timers and touches. Restore the parked convoy, both clamps, closed drive, two future drops, three hull points and rank 1. Start the first wave immediately.

Lose after collecting both cells, retry, win and replay. Look for stale bullets, missing drops or a rail that lights too soon. Interrupt a lane warning and check that it resumes with the same time left.

## 8. Hand over the phone

Use the smallest available phone, muted. Say “Try this flight.” Don't explain the cells. Afterward ask: “What changed your shots? What hit you? What opened the rail?” Watch whether the player deliberately goes for a drop and retries without help. If you skip ahead to show the boss, record that separately from full runs.

Log the device, build, pickups, first confusing moment, time to clear or cause of defeat, and one change to try. If a player confuses a cell with a bullet, fix its shape before adding text. If they miss the convoy leaving, hold the result screen back a little longer.

**Stop when** you've observed a full phone clear with upgraded fire and another at rank 1, and a new player can explain the pickup and the rescue. Cut music, chatter and extra formations before cutting either drop, a warning or the ending. Leave campaign unlocks, medals and a hangar out of this build.
