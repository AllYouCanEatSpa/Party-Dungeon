# Releasing Party Dungeon

Everything here runs on your own machine. There are no GitHub Actions in this repo, on purpose.

## Build

```sh
tools/release.sh            # full checks, then build/<version>/: PartyDungeon.pck plus Windows and Linux builds
tools/release.sh --pack     # just the .pck (no export templates needed)
tools/release.sh --no-check # skip tools/check.sh
```

- The version comes from `application/config/version` in `project.godot` (now `0.11.0`). Bump it before tagging, then `git tag v0.11.0`.
- The script exports a `.pck` and boots it headless into a solo dungeon. If the exported game logs any error, the build fails.
- Windows and Linux executables need Godot's export templates for exactly Godot 4.7.1. In the editor, use **Editor > Manage Export Templates > Download and Install**. Without templates the script skips those two and you still get the `.pck`, which runs with any Godot 4.7.1 binary: `godot --main-pack PartyDungeon.pck`.
- Presets live in `export_presets.cfg`: "Windows Desktop" (x86_64) and "Linux" (x86_64, also for Steam Deck, with the `steamdeck` feature tag).
- `editor/export/convert_text_resources_to_binary` is off. With it on, Godot 4.7.1 exported every room's `tags` as empty, so no dungeon could be generated. A test guards this setting.

## CI on tags (disabled)

`ci/release-on-tag.yml.disabled` is a ready workflow that runs `tools/release.sh` on every `v*` tag. It is **not** active: GitHub only runs files in `.github/workflows/`. Copy it there only if you decide to spend Actions minutes.

## Still needs Kyle

These can't be done from code:

1. **Steamworks**: App ID, depots and the GodotSteam plugin (see [STEAM.md](STEAM.md)). Then upload `build/<version>/` with SteamPipe.
2. **Store page**: capsule art, screenshots, description, tags, a trailer. The placeholder art and audio from Phase 10 are fine for a Playtest but not for the store.
3. **Real art and audio**: the Fuzzy model and animations, room art, the final UI, the SFX and music. Each one swaps out a code-generated placeholder (`shaders/fur_shell.gdshader`, `Sfx.RECIPES`, `Music`, `UiTheme`, `DungeonTheme`).
4. **Playtests**: Steam Playtest, closed and then open. After every session run `godot --headless --path . --script res://tools/analyze_logs.gd` on the host's `user://match_logs/` and tune `data/scaling_table.tres` toward a 40 to 55% Boss win rate.
5. **Windows code signing** (optional, avoids SmartScreen warnings).
