# Would you take a second flight?

Break Orbit already has six chapters. The next design question fits in the first 34 seconds of Launch Rail. **Can a new pilot see an attack coming, choose between dodging and chasing a pickup, then think of one thing to try next?** Watch for a second attempt before asking for feedback.

This is a plan for the 0.5 beta. No player results have been collected for this report. Use the [game requirements](prd.md#acceptance) and [step 7](implementation-plan.md#7-decide-whether-it-is-fun) to decide what passes.

## How to build a game around one decision

1. **Start with a feeling.** Write down what the player should be able to say. Here it’s “I saw that gun light up. I got out of the way.” Work backwards to the visible action and the rule that makes it possible. [Hunicke, LeBlanc and Zubek’s MDA framework](https://users.cs.northwestern.edu/~hunicke/MDA.pdf) connects rules, the behavior they produce and the experience a player has.
2. **Make the shortest playable version.** A fighter, a target, one charging gun and one pickup are enough to test steering, danger and reward. Put it on a phone. Try to slip past the shot, then deliberately get hit. In Break Orbit, use the [existing opening check](development-guide.md#check-the-opening-early) for development. Give new players the normal game.
3. **Give the player a reason to take a risk.** Auto-fire leaves one thumb free to steer. Moving under a target improves aim and can put the ship in danger. A cell makes the gun visibly stronger. The player can also choose to pass it up. In four studies, [Ryan, Rigby and Przybylski](https://selfdeterminationtheory.org/wp-content/uploads/2020/10/2006_RyanRigbyPrzybylski_MandE.pdf) linked enjoyment to feeling capable and having meaningful choices. Check whether pilots notice both options.
4. **Show what the action changed.** Keep one hit, a paired hit and an armor break distinct. A bright effect that hides the next warning costs the pilot a decision. [Kao and colleagues](https://people.csail.mit.edu/dkao/pdf/3613904.3642656.pdf) found that tying feedback to success mattered and that too much feedback could obscure the connection. In a muted run, look for a change of heading when a barrel glows. Check warning shapes and timing in grayscale, too. [Xbox’s guidance on sensory cues](https://learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/103) explains why multiple cues help.
5. **Let the player test a theory immediately.** After a hit, show which enemy did it and one thing to try. Keep Retry in reach. A useful sign is a pilot dodging the next volley differently without coaching. If understanding stalls, change one cue, replay the identical encounter, then try it with new people.
6. **Expand a rule once people understand it.** A beam teaches the player to move. Scrap Belt lets them block one with a wreck. Solar Furnace makes the safe shadow move. That change in what the pilot does gives each chapter a purpose. For future ideas, prototype one encounter first and check what the new choice adds.

## What to watch in Break Orbit

The times below are opportunities on Normal, measured from the first controllable tick. A pilot can destroy a threat early or miss a pickup. Record what actually appeared.

| Moment | What to watch | First change to test if it fails |
| --- | --- | --- |
| Hangar to launch | Where did the first press land? Did the pilot expect to steer by dragging? | Shorten the first confusing label. Time startup separately from choosing. |
| 0:05 and 0:12 | Does the pilot anticipate the next shot after seeing the first muzzle flash? Can they describe crossing scouts and an aiming sentry? | Check contrast at the gun on a muted phone. If the cue is visible but too late, test the first warning’s timing. |
| Around 0:20 | Did the pilot see the cell before catching it? Did they leave safety on purpose? | If nobody sees it, check where the skiff drops it. If they see it and decline, ask why. |
| Around 0:30 | Do they link the new side shots to the pickup? | Compare matched rank 1 and rank 2 shots against the flank scouts. Make the change easier to see before changing damage. |
| First loss | Can they point to the threat? What do they do when it returns? | If they repeat the tip but miss the warning again, inspect the live cue. If they saw the threat but could not steer out, check drag and collision first. |
| Deadbolt, after 2:00 | Do pilots who lose here start another flight? When does the approach start to feel slow? | Check the lethal attack, then time quiet gaps. Keep the two minutes of waves intact until there is evidence of a pacing problem. |
| First clear | What do they think happened to the convoy? Can they open Scrap Belt and still find Launch Rail? | Inspect what the ending shows while muted, then the dispatch and map. Track help separately. |

A large [three-game tutorial experiment](https://grail.cs.washington.edu/projects/game-abtesting/chi2012/) found an engagement benefit in the most complex game and no significant improvement in the two simpler ones. Test what a pilot learns in flight. If they open a guide, record that before scoring unaided recall.

## What changed in this beta

Some loss tips referred to a marked lane even though the game warns at the muzzle. A projectile could also lose the identity of the twin sentry or moving battery that fired it. The game now retains the variant on the attack. The result shows the threat’s Field Log picture, elapsed flight time, sector or boss, and an action the player can take. Campaign, Daily and Endless use the same report. Retry clears it.

With the default Rail Sweeper on Normal, a stationary Launch Rail run in the test build lost its last hull point to a Rail Turret at tick 2,359. The report read **0:39 / Capacitor Spine** and **Stay wide for all three shots.** This is a repeatable check of the report. An actual player may choose a different route, avoid the volley or lose sooner. No damage, spawn, speed or difficulty value was tuned for this change.

## Keep the first five people unspoiled

Run this group separately from the public beta. Recruit five people who have never seen the game, including its website and trailer. A slow web load can show a pickup tip. Naufaldi runs the [full handover](development-guide.md#8-hand-over-the-phone) on the smallest available Android phone with a fresh test profile per person and sound off.

- Say only **“Try this flight.”** Record the first hesitation, loadout, pickup behavior and result. Keep the device in the player’s hands.
- When the first result controls appear, wait silently for 20 seconds. Record the first action and delay. Let a voluntary repeat finish. Count Retry or Replay at most once per person. Keep a map start, Next Chapter, prompted play and an assisted skip separate.
- Start with **“Talk me through that.”** After open recall, use the handover questions. Follow a loss with **“What would you do differently?”** Record the player’s own words and whether they acted on the idea. A copied line from the report alone leaves understanding uncertain.
- Have them try the other two craft muted. Ask how all three felt different. Track a real first clear, the Scrap Belt briefing and access to Launch Rail separately from any assistance. Continue with the story and chapter checks in the handover when reached.
- Ask before enabling **Arcade → Playtest**. It starts off. Only the latest 20 individual attempts remain in memory. Stop, review together, flag missing rows, clear and confirm the empty view with recording off before handover. Use a number per participant. Keep names and contact details out of the notes.

[Steve Bromley’s playtest guidance](https://gamesuserresearch.com/choose-the-right-playtest-method/) distinguishes counting events from understanding why they happened. Report both the count and one observed example. Five sessions guide a design decision. They cannot establish a population retention rate.

| Decision from the PRD | Observed | Required evidence |
| --- | --- | --- |
| A11, discovering an upgrade | __ / 5 | At least 4 say collecting a cell upgrades their gun |
| A11, another run | __ / 5 | At least 3 choose Retry or Replay without prompting |
| A12, fighter choice | __ / 5 | At least 4 distinguish all three after flying them muted |
| A13, first clear | __ reached, __ missed, __ assisted, __ unknown | A real clear opens Scrap Belt and its briefing while Launch Rail stays playable. Record all five outcomes |
| A14, reading enemies | __ / 5 | At least 4 describe two different opening enemy behaviors |
| A56, completeness | __ / 5 | Report first-time observations, repeats, attempts per difficulty and missing evidence separately |

For each difficulty, list who tried it, attempts to first clear and who stopped first. Easy 1–2, Normal 2–4 and Hard 5–10 are tentative targets. For losses after 2:00, report how many started another run out of how many lost that late. Keep map starts separate. Hold incomplete checks open. If a target is missed, choose the earliest observed reason, change one thing and repeat with fresh players.

## Sharing the beta

Use the [public landing page](https://break-orbit.pages.dev/) once the deployed version, screenshots and card pass the checks below. Keep the following invitations away from the first-time group.

**For a public post**

> Five ships are trapped. Your sister’s on one of them.
>
> Pick a fighter and see if you can get past Deadbolt. Play the free Break Orbit beta in your browser or on Android.
>
> https://break-orbit.pages.dev/
>
> After your first run, tell me where you got stuck and what you tried next.

**For a friend**

> Can you beat my time against Deadbolt? Open Arcade, then Daily. We get the same fighter and gun until midnight UTC.
>
> https://break-orbit.pages.dev/#daily

The Daily link opens the challenge instructions and today’s loadout. Compare times yourselves. The link carries no score, save, query parameters or Playtest notes. On phones the share button opens the system sheet where supported. Other browsers can copy the link or select it manually. [MDN covers Web Share](https://developer.mozilla.org/en-US/docs/Web/API/Navigator/share) and [clipboard permissions](https://developer.mozilla.org/en-US/docs/Web/API/Clipboard/writeText).

## Check before posting

1. Confirm the [Site workflow](https://github.com/naufaldi/plan-attack/actions/workflows/site.yml) finished publication and the live check for the intended version. A successful package still needs a successful deployment. The GitHub environment `cloudflare-production` supplies the account ID and API token to Publish. If the token is missing, the owner can restore the account-scoped [Pages Edit token](https://developers.cloudflare.com/pages/how-to/use-direct-upload-with-continuous-integration/) in [environment secrets](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets#creating-secrets-for-an-environment). Keep it out of files and messages. Follow [T29](trd.md#website) for release and recovery.
2. Open Home and [Play](https://break-orbit.pages.dev/play/) on a phone. Check the version, APK facts, first flight and Retry. Open the link in a fresh browser, then disable JavaScript and verify the APK link and chapter previews. Compare Daily on the page and in the hangar on the same UTC day.
3. Check both raw HTML responses for distinct titles, descriptions and self-canonicals. Google can rewrite [titles](https://developers.google.com/search/docs/appearance/title-link) and [snippets](https://developers.google.com/search/docs/appearance/snippet). The [sitemap](https://break-orbit.pages.dev/sitemap.xml) lists only Home and Play. Keep the engine frame marked `noindex`. Check [robots.txt](https://break-orbit.pages.dev/robots.txt) for the sitemap line after any [Cloudflare-managed prefix](https://developers.cloudflare.com/bots/additional-configurations/managed-robots-txt/).
4. Open the [1200 × 630 PNG](https://break-orbit.pages.dev/break-orbit.png) directly, then paste the landing link in an unsent message on the target app. Check the title, crop, alt text where exposed and destination. The [Open Graph protocol](https://ogp.me/) describes the card metadata. A stale preview can outlive a deployment.
5. Keep [VideoGame metadata](https://schema.org/VideoGame) tied to the actual build, platforms, screenshot and Play URL. Google’s [software app feature](https://developers.google.com/search/docs/appearance/structured-data/software-app) has separate eligibility rules. Avoid invented ratings and ranking claims. Use only a verified deployment for public posts.
