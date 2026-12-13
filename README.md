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

## Multiplayer testing on one machine

Every window can auto-join with a role using flags after `--`:

| Flag | Meaning |
|---|---|
| `--host` | Host a game on this instance |
| `--join[=addr]` | Join a host (default 127.0.0.1) |
| `--port=N` | Port (default 24680) |
| `--name=X`, `--color=#hex` | Player name and fur color |
| `--autoready` | Ready up as soon as you're in the lobby |
| `--solo` | Skip the menu and open the playground alone |
| `--bot` | A bot plays for this window: Hero bot in dungeons (walks the main path, smashes eggs, fights, opens chests), Boss bot as Boss (springs traps on visible Heroes, drops eggs) |
| `--seed=N` | Dungeon seed |
| `--boss` | Crown this window's player in the next match (testing) |
| `--autostart=N` | Host starts a match once N players are in and ready |
| `--quick` | Short Crowning and Boss Prep, for testing |
| `--level=dungeon` | With `--solo`, open a generated dungeon instead of the playground |
| `--debug` | Show the debug overlay from the start (F3 toggles it) |

In the editor use **Debug → Customize Run Instances**, set 3–6 instances, and give the first `--host --name=Host` and the rest `--join --autoready --name=P2` and so on.

From a terminal, `tools/net_smoke.sh 6` starts 1 host and 5 clients headless, has one Fuzzy grab and throw another and bonk a third, then checks every client sees the same positions.

## Playing a match

Host, pick **Match** in the lobby, choose a crown mode (rotate, random, volunteers, underdog) and press Start. The crown roulette picks a Boss, who flies off and takes over the **Overseer** view while the Heroes wait in the Start room for Boss Prep.

| Boss control | Key |
|---|---|
| Pan / fast pan | WASD / hold Shift, or middle-drag |
| Zoom | Mouse wheel |
| Whole dungeon | Tab |
| Spring a trap | Left-click its icon |
| React on every Hero's Boss Portrait | Z X C R G H |

| Pick an egg / drop it | 1–6, then click a floor spot at least 3 m from every Hero (too close and it fizzles, refunded) |

Heroes bonk eggs to smash them (Brute eggs take three hits), or grab and throw them. Monsters drop coins. Spend coins at the **Wandering Shop**, the biomechanical beast that follows the group with Hexa the witch on its back: walk up and press grab. It sells tier 1 weapons (Sword, Dagger, Bow) and tier 2 weapons (Heavy Crossbow, Repeater Crossbow). Tier 3 weapons are only in chests around the dungeon (press grab at a chest): lock-on **Rocket Pods** on your shoulder (a red reticle shows the lock), the **Machine Gun** and **Minigun** (hold Bonk to keep firing) and the **Shotgun**. Ranged weapons fire with Bonk, gently auto-aim at whatever is straight ahead, fly through teammates, and run out of ammo. Rocket blasts hurt monsters, eggs and the Boss, and just shove Heroes. Rooms also spawn monsters on their own ahead of the group.

**Boss Perks**: during Boss Prep the Boss is offered three perks (keys 7, 8, 9): faster traps, longer trap sight, extra eggs, a Golden Egg, extra hearts in the Throne Room, or more Doom Clock. No pick means a random one.

**More trouble**: Arrow Walls shoot down a lane, Slime Spill slows, Bounce Pads fling, and Cage Drops trap Heroes until someone bonks the cage four times. Spitter eggs hatch ranged Spitters; the rare Golden Egg hatches a big Chonk but bursts into coins if smashed. Puzzle rooms hold a locked vault: pull two levers together, stand on every pressure plate, balance the scale, or climb to the high ledge. Each dungeon gets a look from its seed (The Old Keep, Frost Caverns or Mushroom Hollow).

Heroes are only visible to the Boss near ready traps or while making noise (sprinting, jumping, bonking, throwing). Where the Boss is looking, Heroes see a ghostly eye.

### Friends, voice and looks

- **Voice chat**: push to talk (B) by default, or an open mic, picked in the menu. Heroes hear each other in 3D, muffled through walls. While overseeing, the Boss talks over the dungeon **PA** (deeper, with echo; also on V), and only hears the Heroes it can see. Ghosts whisper. With **Voice gives away your position** on (host's lobby toggle), loud talking or laughing reveals you to the Boss.
- **Emotes**: tap T to wave, or hold T and press 1–6 (wave, laugh, taunt, dance, sob, heart). Laughing is loud.
- **Looks**: fur color, pattern, eyes and hat in the menu, saved on this computer.
- **Steam**: lobbies, invites and relay play are built but need the GodotSteam plugin and an App ID. See [docs/STEAM.md](docs/STEAM.md). Until then, host or join by IP.
- **Party Points** show next to names in the lobby.

### The Run, the Throne Room and Results

- **Doom Clock** (top centre): 10 to 13 minutes depending on the number of Heroes. If it hits zero, the Boss wins.
- **Gizmo rack** in the Start room: one Gizmo per Hero, a different spread each match. Use with F. **Cork** freezes an egg's hatch timer. **Lantern** lights up nearby eggs and monsters for the team. **Brolly** blocks spit from the front and slows your fall. **Pogo** gives super jumps. **Hush Hat** makes you silent to the Boss. **Smoke Puff** drops a cloud the Boss can't see into.
- **Ping** with Q or the middle mouse button.
- **Downed** at 0 hearts. A teammate revives you by holding grab next to you. If nobody comes before the bleed-out timer ends, you become a **ghost**.
- **Ghosts** can't use items. They float around collecting glowing energy orbs that only ghosts can see. Bonk casts a healing spell: one heart on the hurt teammate in front of you, for 2 energy. The Campfire brings ghosts back once a living Hero reaches it.
- **Wipe**: if every Hero is down or a ghost, the Boss wins.
- **Throne Gate**: it only opens when two Heroes (or every living Hero, if fewer) push it together.
- **Throne Room**: when a living Hero walks in, the Boss drops into the room in person as a big crowned Fuzzy, in third person. Bonk the Boss to 0 hearts to win.
- **The Boss in person** (Throne Room): right mouse or E = **Crown Toss** (a boomerang crown), F = **Royal Stomp** (a telegraphed shockwave), Q = **Decree** (No Jumping, No Running, or Keep Moving; Heroes who break it get zapped), 1–6 = throw a saved egg into the arena, hold Tab and flick the mouse = spring an arena trap. At half health the Boss throws a **Tantrum**: faster, abilities recharge quicker, and arena traps go off on their own.
- **Results** shows the winner, awards (Egg Smasher, Field Medic, Royal Pain and others) and Party Points. The host picks Rematch or Lobby. Each match writes a JSON log to `user://match_logs/`.

### Look and sound (placeholders)

Everything is generated in code, so there are no art or audio files yet: shell-texture fur on every Fuzzy, procedural waddle, lean, hop, breathing and ghost float, hit-stop and cartoon stars on hits, fluffier puffs, crowning confetti, a rounded UI theme, and wall dressing per dungeon theme (torches, icicles, glowing mushrooms). Sounds come from a tiny synthesizer (`Synth`, `Sfx`): every trap has its own telegraph warble so you learn traps by ear. Music has four layers that come in as the Doom Clock runs down, and in the Throne Room each Boss gets their own **Boss Anthem**. Real art and audio can replace these one piece at a time.

### Settings

**Settings** is in the main menu, and in the pause menu during a match (Esc, or Start on a gamepad; the match keeps running). It covers graphics (fullscreen, V-Sync, fur, shadows, 3D resolution, frame cap), audio (master, effects, music, voice chat), voice (mic mode and input device), controls (mouse sensitivity, invert Y, rebinding every main action) and accessibility (screen shake, flashing effects, text size, hold or toggle sprint). Everything applies immediately and is saved to `user://settings.cfg`. **Leave match** in the pause menu takes you back to the main menu. If the host leaves, everyone goes back to the menu with a message. If the Boss quits during the Run, the Heroes win; if the Boss quits before the Run, everyone goes back to the lobby.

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
| `tools/net_smoke.sh [N] [throw\|dungeon\|match\|eggs\|full]` | N-instance headless network test on localhost (grab/throw/bonk, dungeon layout hashes, a Phase 4 match round trip, eggs/monsters/coins/shop/chests, or `full`: a whole match with bots, revive, ghost heal, Campfire, Throne Gate, Throne Room, Results and a rematch; `voice`: Boss PA, a loud Hero heard in 3D and spotted by the Boss) |
| `tools/build_room_kit.gd` | Rebuilds the gray-box room scenes and their `RoomDef`s from `RoomKit.SPECS` |
| `tools/setup_input_map.gd` | Rewrites the input map in `project.godot` from one readable table |
| `tools/release.sh` | Local release build: checks, a `.pck` that is smoke-booted, and Windows/Linux exports when templates are installed. See [docs/RELEASE.md](docs/RELEASE.md) |
| `tools/analyze_logs.gd` | Reads `user://match_logs/` and prints win rates per Hero count with tuning hints: `godot --headless --path . --script res://tools/analyze_logs.gd` |
| `tools/generate_data.gd` | Writes default tuning `.tres` files into `data/` (never overwrites unless `--force`) |

## Tuning

Every gameplay number lives in a Resource under `data/`. Change the `.tres` (or edit it in the Godot inspector), not the code.

## Layout

See §2.8 of the development plan.
