# Rain Thief: how to build Empty Cup

Start with a sheet of paper. Draw a plane below a tug, a cloud on a cable and dry fields underneath. Now draw what changes when the player wins. If the only difference is a missing enemy, draw the water reaching the fields.

That pair of pictures sets the scope of the first playable version. **One thumb flies one mission, breaks one tug’s winch and brings rain back to the terraces.** Stop there. The point of this build is to find out whether the player enjoys switching shots by moving and understands what they saved.

## Decisions and open questions

- **Keep:** portrait play, automatic fire, a choice between sweeping and holding a lane, a visible rescue, a loss and an immediate retry.
- **Try first:** roughly three minutes for a successful run, including about a minute for the boss. All timings, damage rules and tool choices below are proposals. No phone testing has established that they work.
- **Cut first if time runs short:** optional rings, score, radio, music and extra formations. Leave out upgrades, accounts, medals, a world map and subsequent missions. Never cut the warning before a strike or the payoff after the winch breaks.

Follow the steps in order. Steps 1–4 need no engine. Take the rough build to a phone in step 5, well before investing in finished art.

## 1. Decide what the player should feel

Write a sentence a player might say after a close call: “I wanted to stay lined up for one more shot, but I saw the lane light up and got out.” Underline the decision: **stay or move?**

Make a paper trial. Slide a coin across the drawing to represent the plane. Place three targets side by side, then arrange them in a column. Tell a friend that sideways movement spreads fire and holding a lane shoots through targets. Mark a danger lane while they line up.

**Done when:** the friend can show when they'd sweep, when they'd settle and why they'd give up a good shot. If staying put always wins, change the target layout before adding more weapons.

## 2. Turn the world into three pictures

Use that decision to decide which pieces of the story belong on screen. **Lore** is what stays true about the world. **Story** is what changes on this flight.

Write a short note for yourself: Sari used to tow clouds for the Water Office. Now she flies a patched crop duster, *Minnow*, over her family's rice terraces. The capital's seawater plant failed, so the Office is diverting the monsoon. A charged cable keeps a cloud from raining. Once released, the cloud rains where it drifts. Sari can free this one over the fields. She can't make new water.

Draw three panels using the same cable and the same field pattern throughout:

| Beat | What to show | What the player should infer |
| --- | --- | --- |
| Expectation | Bimo, Sari’s little brother, sets out a tin measuring cup. A dark cloud passes. The cup stays dry. | The rain is overdue. |
| Pursuit | A taut, glowing cable leads from the cloud past the village to the tug. Its arms guard a central winch. | Follow the cable. Break what's pulling it. |
| Release | The winch breaks. The cable goes slack, the cloud lingers and water runs down the furrows. | The flight brought water back. |

Keep the plant failure in your notes. The player can act without knowing the Office's motives. [Artist Hideyuki Katou’s translated interview](https://shmuplations.com/rayforce/) describes building toward a destination specified in an early story draft. Here the cable gives the route a destination. [Harvey Smith and Matthias Worch’s GDC session](https://www.gdcvault.com/play/1012647/what-happened-here-environmental) describes how surroundings can react to player actions. That's why the fields change only after the winch breaks.

**Done when:** someone looking at the silent panels in order can point to the cause of the drought on this flight, the target and the beneficiary. If they think the cloud is the enemy, make the tow connection clearer.

## 3. Write the rules on one card

Use the paper trial and panels to specify what each action costs. A **lane** is an imaginary vertical strip of sky, not a fixed track. The plane can move freely.

| Action | Feedback | Reason to choose it |
| --- | --- | --- |
| Sweep sideways | Three shots fan outward. | Cover a row while dodging. |
| Stay within half a plane width horizontally for 0.4 seconds | Wing lights close together. One piercing shot travels up the lane. | Hit a column through its front target. Moving vertically keeps this shot. |
| Leave a marked lane before the strike | The strike passes beside the plane. | Stay alive even if the move breaks focus. |

Both shot types can hurt every exposed target. Start with three hits per attempt and one second of protection after a hit. Only the marked center of *Minnow* takes damage. A wing clipping a shot should feel like a narrow escape.

**Done when:** you can use the card to settle a disagreement on paper. For instance, a vertical dodge during a warning preserves focus, but it won't save you from a strike covering the whole lane.

## 4. Sketch the art and sound cues

Make a phone-sized mock-up of the busiest moment on the card. Put muted terraces and water behind the action. Give enemy shots a solid, bright outline and friendly fire a thin trail. Show a warning as a striped strip that fills before it fires. Keep the plane’s center dot visible against both dry and wet ground.

Pair the closing wing lights with a rising note, the lane warning with a ticking sound and the winch break with a metal snap followed by rain. Record rough sounds or use simple tones. Save the loudest rain for after danger ends.

**Done when:** with audio muted and the image in grayscale, a viewer can distinguish the vulnerable dot, an incoming shot, a warning and a safe gap. Fix shape and contrast before adding effects.

## 5. Pick tools by getting a blank scene onto a phone

No existing game engine or build system in this repository dictates the choice. For a first attempt, try **Godot 4 with GDScript**. Its [first 2D game tutorial](https://docs.godotengine.org/en/stable/getting_started/first_2d_game/index.html) separates the player, enemy, main scene and status display. Those are useful pieces here. If you're new to programming, follow the prerequisites on that page first.

Pick the phone you can borrow or use regularly. For Android, install matching export templates, set up Android export, mark the export preset runnable and authorize USB debugging on your device. Follow [Godot’s device run instructions](https://docs.godotengine.org/en/stable/tutorials/export/one-click_deploy.html). A scene is a reusable collection of game objects. Start with one portrait scene containing a dot that moves when dragged.

**Done when:** you can change the dot's size, run the new build on the phone and see the change. Record the engine version, device and steps. If you can't get a build onto that device, resolve the toolchain or choose a reachable target now.

## 6. Build the smallest playable room

Use plain shapes in place of art. This rough version is the **greybox**. Draw *Minnow* as a triangle with a small circle for its vulnerable center. Add a square target, automatic shots and one slow enemy shot. Let targets disappear on destruction. Remove shots that leave the screen.

First make a shot hit a stationary square. Then move the triangle and add the hit counter and temporary protection. Finally add a quick reset. Leave scrolling off until you can tell whether the shapes actually touch.

**Done when:** a wing overlap costs nothing, a center hit costs one hit, overlapping shots during protection don't drain the rest and a reset restores a clean room.

## 7. Tune one-thumb flight before writing waves

Use the greybox on the phone. Start *Minnow* above the usual thumb position. Drag anywhere to move by the distance dragged. Touching down sets a starting point without teleporting the plane. Lift to leave it firing in place, then touch down elsewhere to regain reach. Keep the plane inside the play area.

Apply the shot card from step 3. Try a row and a column again. If tiny corrections keep reopening the fan, widen the horizontal tolerance before adding a button. If the same swipe feels different across screen sizes, check how you convert drag distance into playfield units. [Godot’s drag reference](https://docs.godotengine.org/en/stable/classes/class_inputeventscreendrag.html) distinguishes scaled movement from raw screen movement.

**Done when:** a player can switch patterns deliberately, dodge vertically without losing focus and lift and regrip near either edge without jumping. Check both hands. If a thumb hides threats, raise the flight area.

## 8. Teach the boss fight in short waves

Once movement is dependable, make a list of timed groups of enemies. Start with each group alone, then join them with a scrolling background. These are pacing targets for a first draft.

| Elapsed | Encounter | What to watch |
| --- | --- | --- |
| 0:00–0:20 | Two staggered rows of unarmed drones, then a warned, slow aimed shot. | Does the player sweep, then dodge? |
| 0:20–0:50 | A thick target in front of a column. | Can they see a focused shot hit the drones behind it? |
| 0:50–1:20 | Alternate marked lane strikes beside a second column. | Do they leave the marked strip and settle in the gap? |
| 1:20–1:50 | A crossing formation and a launcher that stops firing when destroyed. | Do they chase the row or line up on the launcher? |
| 1:50–2:00 | Clear stray shots. Follow the cable to the tug and preview its lane markings harmlessly. | Can they find the first safe lane? |

**Done when:** each attack has a visible warning and a reachable escape. If a player loses a hit as the tug appears, check for leftover shots before reducing difficulty.

## 9. Make the tug test the same choice

Build the fight in two parts. Use the warning, gap and focused shot the player already knows.

1. **Arms.** Alternate the two arms. Each marks a lane for one second, strikes, then rests for two seconds. Leave room to escape. Breaking either arm stops its attack and exposes the winch, the boss's core.
2. **Winch.** Send slow volleys with a moving gap. Give the player a two-second opening to line up and fire at the winch between volleys. Start by keeping the surviving arm quiet during openings. Repeat until the winch breaks or the plane takes its third hit.

Aim for about 30 seconds per part. Damage triggers the change, never the clock. If parking in one spot wins, shift the gap between volleys. If a player reaches the gap but can't fire a focused shot, lengthen the opening before lowering the winch's health.

**Done when:** breaking either arm works, waiting a minute doesn't automatically win and a player can point out when it was safe to hold still.

## 10. Finish both endings and the restart

Connect the fight to the panels from step 2. On victory, stop attacks, clear bullets and show the slack cable and water reaching the terraces before offering replay. On the third hit, freeze the action so the player can see what struck them and offer retry. Pick a rule for simultaneous final hits, for example award the rescue if the winch broke on that tick.

Restart from the first wave at full strength. Reset the plane, shot mode, timers, enemies, bullets, boss arms, winch and dry fields. Skip repeated exposition. If the app loses focus mid-flight, pause and wait for a deliberate resume.

**Done when:** you can lose, retry, win and replay without a stale bullet, a missing arm or rain falling early. Interrupt an attack and confirm it waits for resume.

## 11. Hand over the phone

Give a new player the smallest phone available, muted. Say “Try this flight” and watch without explaining the weapon. After the attempt, ask “What changed your shots?”, “What hit you?” and “What did breaking the winch do?” Ask them to demonstrate a switch on the next try. If they didn't reach the tug, let them try the fight separately and record that shortcut.

Keep one line per attempt: **device and build / first confusing moment / what the player did or said / one change to try**. For example, if someone dodges every stripe but never notices focus, amplify the wing lights and repeat the same column. Change one thing at a time so you know what helped.

**Stop at one boss.** The first playable has answered its question when a new player can deliberately change shots, explain a hit, retry unassisted and connect the winch to the rain, and you've observed a full clear on a phone. If any part fails, revisit that step. Another mission won't answer it.
