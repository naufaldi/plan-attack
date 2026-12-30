# Break Orbit credits and asset record

The runtime art, display font, music and sound effects in this
repository were made originally for Break Orbit. No third-party art, font,
sound, music, add-on, plugin or other external asset is included, and no
outside licence terms are claimed. The game runs offline with no network,
storage or extra permissions.

## Images (`game/art/`)

Creator: OpenAI Codex, with off-project brushes, authored for this project at
Naufaldi's request. Source: original pixel art made for Break Orbit, committed
in this repository in `game/art/`; inspired by Naufaldi's approved original
concept for this game. No image is traced, cut from, or downloaded from another
game, screenshot, video or external source. Licence: project-original work;
no third-party or external redistribution licence applies.

| File | Size (px) | Used for |
| --- | --- | --- |
| `ark.png` | 240x128 | Lead transport during launch and the convoy escape |
| `asteroids.png` | 1024×256 | Small and large ore, intact and fractured, with 16 tumble frames per row |
| `baffles.png` | 128x864 | Copper capacitor banks, shutter fans and blast pipes along the approach |
| `boss_marks.png` | 128×64 | Compact clamp and reactor portraits for the Threats grid |
| `breeches.png` | 608x32 | Sentry breech and socket in 19 ten-degree poses |
| `bursts.png` | 1024x640 | Explosion bursts: scout, sentry, skiff/battery, clamp, drive |
| `carriers.png` | 112x1024 | Parked side transports (hulls and lit-window overlay) |
| `charge.png` | 352x128 | Latch rank 2+ launcher arc and Sweeper rank 2+ side flames |
| `clamps.png` | 960x192 | Deadbolt left and right clamps: charge, strike, dark gun, wrecked |
| `core_flare.png` | 288x192 | Slug and Rapid muzzle flashes and impacts |
| `crane.png` | 192x288 | Parked left and right loading cranes |
| `crossbar.png` | 1120x72 | Deadbolt crossbar at five tilt positions |
| `drive.png` | 288x96 | Deadbolt closed cowl, revealed drive and cracked dead drive |
| `emblems.png` | 192x56 | Ringed violet planet emblem, small Scrap Belt mark, broken core |
| `enemies.png` | 320x256 | Scout, sentry idle/locked, battery charge frames and skiff |
| `fighters.png` | 560x768 | Latch and Rail Sweeper: five bank frames and dark/three-rank rows |
| `fire_modes.png` | 192x448 | Slug projectiles and alternating Rapid bolts at all ranks |
| `gantries.png` | 720x1408 | One continuous middle layer of piers, relay coils, dishes and clamp pylons |
| `gun_select.png` | 96x24 | Spear, Slug, Twin and Rapid control icons |
| `hangar.png` | 320x40 | Window strip above the hangar bay |
| `horizons.png` | 1440x1120 | Berth city, ringed planet, debris field and eclipse behind the four sectors |
| `hull.png` | 32x10 | HUD slanted hull pips, empty and full frames |
| `immune.png` | 560x192 | Hollow Latch and Rail Sweeper outlines while immune |
| `logbook.png` | 448x64 | Four sectors, pilot Iri Vale, Shear recorder and Mk-IV Gun Core |
| `mounts.png` | 192x288 | Alternate barrels and illuminated reload chambers for Latch and Rail Sweeper |
| `interceptors.png` | 320x128 | Five scout banks and two sentry housings |
| `objects.png` | 320x144 | Engine exhaust frames, spinning cell frames, enemy shot |
| `orbit.png` | 432x432 | Application icon (also the original project icon art) |
| `orbital.png` | 320x280 | Four-sector map with the five transports, broken rail and Deadbolt |
| `ordnance.png` | 192x1008 | Friendly shot frames: ion spears, rocket, lances, diagonal darts |
| `pylons.png` | 320×128 | Steel outriggers for the flank turrets and two burnt sockets |
| `rail.png` | 224x544 | Launch Rail tiles: coils unlit/lit, rails and cross ties |
| `shards.png` | 512×128 | Eight frames of small and large rock debris |
| `shutters.png` | 64x56 | Deadbolt drive shutters, left and right halves |
| `siege.png` | 160×80 | Heavy shell, charge ring and Deadbolt launch ports |
| `sparks.png` | 528x704 | Hit, joined hit, pickup, hull damage and muzzle effects |
| `stars.png` | 360x960 | Opaque deep-navy starfield layer |
| `towers.png` | 1600×128 | Three-barrel turret and heavy bore at 25 aiming angles |
| `trusses.png` | 360x1080 | Transparent distant truss layer |
| `variants.png` | 320x320 | Weaver, Bulwark, twin-arc sentry, carriage battery and escort skiff frames |

### Viper and hangar sheets

Creator: Claude Code, with an off-project brush written for this task, at
Naufaldi's request. Every pixel is drawn from shapes and palettes in that
brush. The two older craft and the scout were redrawn at double size to match
their own flight sheets. No image is traced, downloaded or taken from another
game. Licence: project-original work; no outside licence applies.

| File | Size (px) | Used for |
| --- | --- | --- |
| `hero_craft.png` | 1120x576 | The three craft at hangar size, five bank frames each |
| `hero_flame.png` | 320x96 | Hangar engine exhaust |
| `hero_mounts.png` | 384x288 | Slug, Rapid and Spread barrels at hangar size |
| `hero_scout.png` | 128x128 | The hangar demonstration target |
| `hero_shots.png` | 384x2240 | Rounds from all six guns at hangar size |
| `viper.png` | 560x384 | Viper: five bank frames, dark and three ranks |
| `viper_charge.png` | 352x64 | Viper rank 2+ side launcher charge |
| `viper_flare.png` | 288x96 | Viper impacts and muzzle flashes |
| `viper_guns.png` | 48x24 | Burst and Spread control icons |
| `viper_immune.png` | 560x96 | Hollow Viper outline while immune |
| `viper_mounts.png` | 192x144 | Spread barrels and their reload lights |
| `viper_shots.png` | 192x560 | Burst and Spread rounds, straight and angled |

### Scrap Belt and Relay Crown (`game/campaign_art.gd`)

Claude Code created these original drawings at Naufaldi's request.
The source shapes and palettes are in `game/campaign_art.gd` at commit
`4438280`. Codex rendered them once at their native resolution and packed
the results in the following PNGs. The current `campaign_art.gd` selects
regions and `campaign_view.gd` animates them. All are project-original work.

| Sheets in `game/art/` | Contents |
| --- | --- |
| `scrap.png` | Map, cover, wrecks, Winch, Magpie, Shear and recorder |
| `scrap_sky.png`, `scrap_mural.png` | Outer Drift, Breaker Lanes, Magnet Yard and Sorting Floor |
| `crown.png` | Map, Echo, Warden, gates, Choirmaster, guard ships and convoy |
| `crown_sky.png`, `crown_mural.png` | Lower Ring, Chorus Line, Signal Gate and Crown Mast |

### Solar Furnace, Ghost Fleet and Event Horizon (`game/chapters/`)

OpenAI Codex created the original sprites, maps and backdrops for these
three chapters at Naufaldi's request. The PNGs preserve the output of each
chapter's `art.gd` at `4438280`. The current files describe the regions
used by `view.gd`. All are project-original work.

| Sheets in `game/art/` | Contents |
| --- | --- |
| `solar.png`, `solar_rack.png` | Solar mirrors, Heliostat, map and scenery |
| `ghost.png`, `ghost_sky.png` | Wrecks, raiders, Pale Admiral, map and sky |
| `event.png` | Gravity wells, escorts, the Anchor and the eclipse |

## Font (`game/art/`)

| File | Creator | Source | Licence |
| --- | --- | --- | --- |
| `orbit_relay.ttf` | OpenAI Codex | Original bold square outlines for this UI, including the comma, apostrophe, plus and percent signs | Project-original font |

## Sounds (`game/audio/`)

OpenAI Codex composed and synthesized these original playtest tracks and
effects offline for Break Orbit at Naufaldi's request. No external samples, recordings
or third-party music were used. Project-original work, no external licences.

- `stage.ogg` ("Five on the Rail") is a 32-bar stereo Vorbis loop at 128 BPM.
- `boss.ogg` ("Break the Seal") is a 24-bar stereo Vorbis loop at 144 BPM.
  Both arrangements use the rising fourth from Nell's two blinks.
- Each ID below is a mono 32 kHz, 16-bit WAV file named `<id>.wav`. Godot compresses effects with QOA on import. The source recordings are unchanged.
  The two-blink cue spaces its bells 22 simulation ticks apart.

| Sound id | Trigger |
| --- | --- |
| `shot1` | Rank 1 volley |
| `shot2` | Rank 2 volley |
| `shot3` | Rank 3 volley |
| `shot_twin1` to `shot_twin3` | Twin paired barrels by rank |
| `shot_side` | Diagonals on a tick without a forward shot |
| `shot_slug1` to `shot_slug3` | Heavy breech by rank |
| `shot_rapid1` to `shot_rapid3` | Alternating pulse by rank |
| `shot_burst1` to `shot_burst3` | Four quick ticks, once for each Burst, by rank |
| `shot_spread1` to `shot_spread3` | Spread fan by rank |
| `sector_chime` | Flight crosses into the next sector |
| `hit` | Friendly shot lands |
| `hit_pair` | Two shots of the same volley group land together on one target, a short rising double strike |
| `break` | Enemy destroyed |
| `warn` | Sentry, hopper or boss starts charging |
| `warn_low` | Beam gun, turret or transmitter charges |
| `warn_heavy` | Siege Tower locks its bore |
| `fan_fire` | Turret, Echo, hopper or transmitter fires |
| `heavy_fire` | Heavy shell leaves the barrel |
| `rock_break` | An asteroid breaks apart |
| `cell` | Cell collected |
| `hull` | Fighter takes a hull hit |
| `clamp_break` | A clamp, arm or transmitter breaks |
| `drive_open` | Boss core opens (the Shear uses its own jam cue) |
| `clear` | Any boss destroyed |
| `winch` | Winch charge, pull or slab drop |
| `clank` | A shot stops on a wreck |
| `steal` | A Magpie takes a loose cell |
| `sweep` | Shear's arm starts a cutting sweep |
| `chute` | Shear marks where a block will fall |
| `jam` | A block jams Shear's hopper |
| `gate_warn` | A gate starts to light |
| `gate_live` | A gate's beam goes live |
| `echo` | An Echo starts to repeat a gun |
| `link` | A Warden's line reaches a gun |
| `shield` | A shot stops on a Warden's shield |
| `blink_one` | Choirmaster blinks once: a ring follows |
| `blink_two` | Choirmaster blinks twice: its core opens |
| `ring` | A ring of shots leaves the core |
| `loss` | Fighter lost |
| `button` | Menu button tapped |

## Website (`site/`)

The website reuses the sheets and font above. The build copies the small sheets
and extracts lossless WebP crops from the larger ones with `tools/site-art.gd`.
Claude Code made the layout, icons and other drawings for Break Orbit at
Naufaldi's request.

| File | Creator | Source | Licence |
| --- | --- | --- | --- |
| `site/break-orbit.png` | OpenAI Codex | 1200 × 630 share card composed from Break Orbit's own Rail Sweeper, scouts, rail, planets and Orbit Relay lettering | Project-original work |
| `site/web.css` | UI SDK authors | `@ui-sdk/web` 0.1.0-beta.26, `browser/web.css`, unmodified | Apache-2.0, in `site/licenses/ui-sdk.txt` |

The page also loads that version's script from jsDelivr. The browser build
contains the Godot Engine, under the MIT licence, in `site/licenses/godot.txt`.

## Other notes

- Generated Godot `.import` files and `.uid` files are engine metadata, not
  third-party assets.
- The earlier prototype `game/icon.svg` placeholder icon was removed; the
  project icon is now the original `game/art/orbit.png`.
- Internal names such as "Launch Rail" and "Deadbolt" are original project
  terminology.
