# Where the skills come from

These are unmodified copies, read in full before they were added on 23 December 2026. No setup step downloads or updates them.

| Skills | Source | Commit | License |
| --- | --- | --- | --- |
| `godot-export`, `godot-gdscript`, `godot-gdscript-headless-testing`, `godot-nodes-scenes`, `godot-resources`, `godot-signals-groups`, `godot-ui-control` | [gamedev-skills/awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/2edd54a2af7234030770e862b155057df79988be/skills/godot), a community project | `2edd54a2af7234030770e862b155057df79988be` | [Apache 2.0](licenses/awesome-gamedev-agent-skills-LICENSE), [notice](licenses/awesome-gamedev-agent-skills-NOTICE) |
| `dart-run-static-analysis`, `flutter-add-widget-test`, `flutter-apply-architecture-best-practices`, `flutter-build-responsive-layout`, `flutter-fix-layout-issues` | [flutter/agent-plugins](https://github.com/flutter/agent-plugins/tree/4525385100af3536abbe04230bcf2fea265ae56d/skills), the Flutter team | `4525385100af3536abbe04230bcf2fea265ae56d` | [BSD 3-Clause](licenses/flutter-agent-plugins-LICENSE) |

## Review

- The Godot skills target 4.8. Their two scripts, `check_scripts_compile.gd` and `check_godot_project.py`, only read project files and print results. Neither uses the network or starts another program.
- The Flutter skills are text only.
- `godot-2d-movement` and `godot-physics` were left out. They teach `CharacterBody2D` and physics areas, and the [TRD](../docs/trd.md#structure) resolves movement and hits inside `Encounter`.
- The 3D, C#, multiplayer and tilemap skills were left out because the game uses none of those.
- Some skills link to others that are not installed. Ignore those links.

## Updating

Read the new version in full, copy the folder without edits, then update the commit above and run `tools\check.ps1`. The folder's git tree ID should match the source:

```sh
git rev-parse HEAD:.agents/skills/godot-gdscript
```
