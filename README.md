# Party Dungeon

A 1-vs-many party dungeon crawler for 3–6 friends. One player is crowned **Boss** and watches the dungeon from above, springing traps and dropping eggs. Everyone else is a **Hero** Fuzzy trying to reach the Throne Room before the Doom Clock runs out.

- Development plan: [docs/DEVELOPMENT_PHASES.md](docs/DEVELOPMENT_PHASES.md)
- Game design: `docs/GAME_DESIGN.md` (not in the repo yet; "GDD §" references in the plan point there)

## Requirements

- [Godot 4.7.1 stable](https://godotengine.org/download) (standard build, GDScript)
- Physics: Jolt (built in, already selected in `project.godot`)

## Running

Open the folder in Godot and press **F5**, or from a terminal:

```sh
godot --path .
```

## Checks

Everything runs locally. There are deliberately **no GitHub Actions workflows** in this repo.

```sh
tools/check.sh            # import + tests + boot the main scene headless
godot --headless --fixed-fps 60 --path . res://tests/test_runner.tscn                     # tests only
godot --headless --fixed-fps 60 --path . res://tests/test_runner.tscn -- --filter=phase0  # some tests
```

## Tools

| Script | What it does |
|---|---|
| `tools/check.sh` | Local CI: import, tests, smoke-boot |
| `tools/setup_input_map.gd` | Rewrites the input map in `project.godot` from one readable table |
| `tools/generate_data.gd` | Writes default tuning `.tres` files into `data/` (never overwrites unless `--force`) |

## Tuning

Every gameplay number lives in a Resource under `data/`. Change the `.tres` (or edit it in the Godot inspector), not the code.

## Layout

See §2.8 of the development plan.
