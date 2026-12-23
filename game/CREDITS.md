# Break Orbit credits and asset record

All runtime art, the display font and the placeholder sound effects in this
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
| `bursts.png` | 1024x640 | Explosion bursts: scout, sentry, skiff/battery, clamp, drive |
| `carriers.png` | 112x1024 | Parked side transports (hulls and lit-window overlay) |
| `charge.png` | 352x128 | Latch rank 2+ launcher arc and Sweeper rank 2+ side flames |
| `clamps.png` | 960x192 | Deadbolt left and right clamps: charge, strike, dark gun, wrecked |
| `crane.png` | 192x288 | Parked left and right loading cranes |
| `crossbar.png` | 1120x72 | Deadbolt crossbar at five tilt positions |
| `drive.png` | 288x96 | Deadbolt closed cowl, revealed drive and cracked dead drive |
| `emblems.png` | 192x56 | Ringed violet planet emblem, small Scrap Belt mark, broken core |
| `enemies.png` | 320x256 | Scout, sentry idle/locked, battery charge frames and skiff |
| `fighters.png` | 560x768 | Latch and Rail Sweeper: five bank frames and dark/three-rank rows |
| `hangar.png` | 320x40 | Fighter-screen hangar window bay, selected and dim frames |
| `hull.png` | 32x10 | HUD slanted hull pips, empty and full frames |
| `immune.png` | 560x192 | Hollow Latch and Rail Sweeper outlines while immune |
| `objects.png` | 320x144 | Engine exhaust frames, spinning cell frames, enemy shot |
| `orbit.png` | 432x432 | Application icon (also the original project icon art) |
| `orbital.png` | 320x280 | Orbital map illustration of Launch Rail and Deadbolt |
| `ordnance.png` | 192x1008 | Friendly shot frames: ion spears, rocket, lances, diagonal darts |
| `rail.png` | 224x544 | Launch Rail tiles: coils unlit/lit, rails and cross ties |
| `shutters.png` | 64x56 | Deadbolt drive shutters, left and right halves |
| `sparks.png` | 528x704 | Hit, joined hit, pickup, hull damage and muzzle effects |
| `stars.png` | 360x960 | Opaque deep-navy starfield layer |
| `trusses.png` | 360x1080 | Transparent distant truss layer |

## Font (`game/art/`)

| File | Creator | Source | Licence |
| --- | --- | --- | --- |
| `orbit_relay.ttf` | OpenAI Codex, authored for this project at Naufaldi's request | Original outline bold square display face built from original glyphs for this UI; saved as an outline TTF in `game/art/` | Project-original font; no third-party font or outside licence terms apply |

## Sounds (`game/sfx.gd`)

All current sounds are original placeholder tones synthesized in code at
runtime (22050 Hz, 16-bit mono sine waves built in `_build_stream`). There are
no audio sample files, recordings or music tracks yet; the separate audio
production step will replace these. Creator: prototype code in this
repository. Source: `game/sfx.gd`. Licence: project-original procedural
placeholders; no external recordings or licences apply.

| Sound id | Trigger |
| --- | --- |
| `shot1` | Rank 1 volley |
| `shot2` | Rank 2 volley |
| `shot3` | Rank 3 volley |
| `hit` | Friendly shot lands |
| `break` | Enemy destroyed |
| `warn` | Sentry flash starts |
| `warn_low` | Harmful lane warning starts |
| `cell` | Cell collected |
| `hull` | Fighter takes a hull hit |
| `clamp_break` | Deadbolt clamp breaks |
| `drive_open` | Deadbolt drive opens |
| `clear` | Drive destroyed |
| `loss` | Fighter lost |
| `button` | Menu button tapped |

## Other notes

- Generated Godot `.import` files and `.uid` files are engine metadata, not
  third-party assets.
- The earlier prototype `game/icon.svg` placeholder icon was removed; the
  project icon is now the original `game/art/orbit.png`.
- Internal names such as "Launch Rail" and "Deadbolt" are original project
  terminology.
