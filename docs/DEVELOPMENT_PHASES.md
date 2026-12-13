# Party Dungeon

## Development Plan · v0.3

Companion to [GAME_DESIGN.md](GAME_DESIGN.md). Section numbers like "GDD §8" point there.

**v0.3 changes:** the game is third person throughout (Heroes, and the Boss in the Throne Room; the Overseer view stays top-down). Added weapon chests, coins dropped by monsters, naturally spawning monsters alongside the Boss's eggs, and the Wandering Shop: an invincible biomechanical beast that follows the Heroes with a witch shopkeeper riding it, selling tier 1 and 2 weapons for coins. Tier 3 weapons only come from chests.

| | |
|---|---|
| **Engine** | Godot 4.7.1 stable, 3D, Forward+ renderer |
| **Language** | GDScript recommended (C# .NET build is a valid alternative; decide before Phase 0) |
| **Physics** | Jolt (built into Godot since 4.4) |
| **Networking** | Godot high-level multiplayer · ENet for development · Steam via GodotSteam for release |
| **Source control** | Git, with CI builds on tagged releases |

---

## 1. Guiding Principles

- **Find the fun in gray-box.** No final art until the First Playable proves the core loop works.
- **Network from day one.** Multiplayer lands in Phase 2, and every system after it is built networked. Retrofitting networking is how multiplayer projects die.
- **Every number lives in data.** Trap cooldowns, egg counts and Boss health sit in Godot Resource files (`.tres`), never hard-coded, so balancing is editing, not programming.
- **Always testable alone.** Multi-instance runs plus Hero and Boss bots mean one developer can test a full 6-player match.
- **Playtest on a schedule.** Real friends, real matches, starting at Phase 2.

---

## 2. Architecture

### 2.1 Match state machine

The host owns the match state and broadcasts every transition.

```
LOBBY → CROWNING → BOSS_PREP → RUN → THRONE → RESULTS
          ↑                                     │
          └──────────── rematch ────────────────┘
```

Each state is its own script with `enter()` and `exit()`, so adding a phase later doesn't touch the others.

### 2.2 Authority map

Host-authoritative listen server: one player hosts, no dedicated server.

| Thing | Owner | How it syncs |
|---|---|---|
| Hero movement | That Hero's client | `MultiplayerSynchronizer`, unreliable, ~20 Hz |
| Health, downed, ghost state | Host | Synchronizer, on change |
| Knockback, throws, launches | Host decides | RPC with the impulse, sent to the owning client, which applies it |
| Traps | Host | Boss sends a request RPC → host validates → host broadcasts "fire" |
| Eggs and monsters | Host | `MultiplayerSpawner` + Synchronizer |
| Boss camera / Gaze | Boss client | Synchronizer to all, ~5 Hz |
| Boss Sight | Host | Host computes which Heroes are visible, sends only to the Boss |
| Match state, Doom Clock | Host | RPC on change; clients count down locally |
| Dungeon layout | Every client, from the seed | Only the seed travels over the network |
| Voice | Each speaker's client | Steam voice packets, peer to peer |

**Why clients own their own movement:** it feels instant and responsive, and cheating isn't a real concern in a game played with friends. The catch is that anything that moves a Hero (logs, throws, Bounce Pads) has to be sent as an impulse to that Hero's owner, never applied by the host directly.

### 2.3 Autoloads

| Autoload | Job |
|---|---|
| `Net` | Create ENet or Steam peers, connect and disconnect, player registry |
| `Game` | Match state machine, roles, Crown rotation, Doom Clock, Party Points |
| `Tuning` | Loads the tuning Resources and the scaling table |
| `Voice` | Capture, send, playback, audio buses, loudness for noise detection |
| `Events` | Global signal bus |

### 2.4 Data Resources

| Resource | Holds |
|---|---|
| `FuzzyStats` | Speeds, jump, hearts, revive and bleed-out times |
| `TrapDef` | Telegraph time, cooldown, damage, knockback, sight radius |
| `EggDef` / `MonsterDef` | Hatch time, HP, speed, attacks, coin drops |
| `WeaponDef` | Tier (1–3), shop price, damage, reach, swing time, knockback, durability, chest weight |
| `ShopDef` | The Wandering Shop: tiers sold, follow distance, speed, catch-up distance |
| `SpawnTable` | Natural monster spawns per zone: monster weights, interval, cap |
| `GizmoDef` | Effect, duration, uses |
| `BossPerkDef` | Modifier type and amount |
| `RoomDef` | Room scene, tags, weight, zone |
| `ScalingTable` | Per-Hero-count rooms, branches, chests, eggs, natural spawn cap, Boss health, clock (GDD §12) |

### 2.5 Dungeon generation

1. Host picks a seed and sends it to every client.
2. Each client creates its own `RandomNumberGenerator` with that seed.
3. **Main path:** Start → Zone 1 rooms → Campfire → Zone 2 rooms → Throne Gate → Throne Room. Rooms are picked from weighted pools by tag and attached at matching door sockets. Overlaps are checked with bounding-box math; on failure, back up and retry.
4. **Branches:** from Junction rooms, add 1–3 room dead ends that finish in a Treasure Nook.
5. Seal every unused doorway with a wall piece.
6. **Populate:** assign trap types to sockets within each room's budget, then place loot and weapon chests (one in every Treasure Nook, plus a few in other rooms).
7. Bake the navigation mesh at runtime for monsters and bots.
8. **Verify:** each client sends a hash of its layout to the host. A mismatch logs a desync error with the seed, which makes generator bugs easy to reproduce.

**Determinism rules:**

- Never use the global random functions (`randf()`, `randi()`) inside the generator. Only the seeded instance.
- Keep room pools sorted by resource path so every machine iterates them in the same order.
- Never use physics queries during generation; use pure bounding-box math.
- Change generator behavior only with a version bump, so old seeds remain reproducible in bug reports.

### 2.6 Voice

- Capture and send with GodotSteam's voice functions; play each speaker's stream through an `AudioStreamPlayer3D` attached to their Fuzzy.
- **Audio buses:** Proximity (3D falloff plus a low-pass filter when a wall is between speaker and listener), Boss PA (2D with reverb and a slight pitch drop), Ghost (whisper filter).
- **Noise detection:** each speaker's client measures its own mic loudness and sends a small number to the host, which feeds Boss Sight (GDD §8.2).
- **Boss hearing:** the host tells each client which Heroes the Boss can currently see; only those voice streams play for the Boss.

### 2.7 Scene tree

```
Main
├── World
│   ├── Dungeon            # generated room instances
│   ├── NavigationRegion3D
│   ├── Players            # MultiplayerSpawner
│   ├── Monsters           # MultiplayerSpawner
│   └── Eggs               # MultiplayerSpawner
├── HeroCamera
├── OverseerCamera
└── UI
    ├── HeroHUD            # hearts, Gizmo, Boss Portrait, Doom Clock
    ├── BossHUD            # egg hotbar, trap overlay, perks
    └── Results
```

### 2.8 Project structure

```
party-dungeon/
├── addons/                # GodotSteam and other plugins
├── assets/                # models, textures, audio, shaders
├── data/                  # .tres tuning Resources
├── scenes/
│   ├── fuzzy/             # Fuzzy, Hero and Boss forms
│   ├── boss/              # Overseer camera, Gaze, Boss HUD
│   ├── dungeon/
│   │   ├── rooms/         # room kit scenes
│   │   └── generator/
│   ├── traps/
│   ├── eggs/
│   ├── monsters/
│   ├── gizmos/
│   └── ui/                # lobby, HUDs, results
├── scripts/
│   ├── autoload/          # Net, Game, Tuning, Voice, Events
│   ├── states/            # match state machine
│   └── bots/              # Hero bot, Boss bot
├── tests/
└── docs/                  # GAME_DESIGN.md, DEVELOPMENT_PHASES.md
```

### 2.9 Developer tooling

- **Multi-instance runs:** Godot's *Debug → Customize Run Instances* launches 3–6 windows at once. Command-line flags (`--host`, `--join`, `--boss`, `--seed=1234`) let each window auto-join with a role.
- **Hero bots:** walk the main path on the navmesh, bonk eggs in range, revive teammates. Lets you test the Boss alone.
- **Boss bot:** springs traps when Heroes are in range and drops eggs on a timer. Lets you test the Heroes alone.
- **Debug overlay:** seed, layout hash, match state, ping, who owns what.
- **Cheat console:** give eggs, skip to Throne Room, set the clock, force the Boss.
- **Match log:** one JSON file per match with duration, winner, eggs used and smashed, downs by cause, and the room reached at a wipe. This feeds balancing.

---

## 3. Phases

Sizes are rough side-project effort: **S** a weekend or two, **M** a few weeks, **L** a month or more.

### Phase 0 — Project Setup · S

**Goal:** an empty project anyone can clone and run.

- Godot 4.7.1 project, Git repo with a `.gitignore` for `.godot/`
- Folder structure from §2.8; autoload stubs
- Jolt physics enabled; input map for Heroes and Boss (GDD §16)
- Placeholder Fuzzy: a 1.32 m capsule with googly eyes
- Docs committed to `docs/`

**Done when:** the project opens cleanly and a placeholder Fuzzy stands in a test room.

### Phase 1 — The Fuzzy · M

**Goal:** moving a Fuzzy around is already fun, alone, before anything else exists.

- `CharacterBody3D` controller: walk, sprint with stamina, jump
- Third-person camera with wall collision
- Third-person camera only: no first-person mode anywhere in the game
- Bonk with hitbox and knockback
- Grab & Throw (props for now; teammates come in Phase 2)
- 3 hearts, hurt flash, tumble and brief ragdoll on big hits, get-up shake
- Downed state with slow crawl
- Gray-box playground: ramps, gaps, a swinging log, a bounce pad
- `FuzzyStats` Resource driving every number

**Done when:** running around the playground and getting launched by the log makes you laugh.

### Phase 2 — Multiplayer Foundation · M

**Goal:** 3–6 Fuzzies bonking and throwing each other in the same room.

- `Net` autoload: host, join by IP, clean disconnect handling
- Lobby: player list, fur color picker, ready-up, host Start button
- `MultiplayerSpawner` for players; each client controls only its own Fuzzy
- `MultiplayerSynchronizer` for movement, animation state and hearts
- Impulse RPC for knockback; networked Grab & Throw of teammates
- Name tags
- Multi-instance launch flags (§2.9)

**Done when:** 6 local windows join a lobby, start, and throw each other off ledges with no rubber-banding.

**Playtest:** first session with friends over LAN or IP, just the playground.

### Phase 3 — Procedural Dungeon · L

**Goal:** a new dungeon every match, identical for every player.

- Gray-box room kit: Start, Corridor, Hall, Junction, Gauntlet, Puzzle Room, Treasure Nook, Campfire, Throne Gate, Throne Room (GDD §9)
- Each room marks door sockets, trap sockets and egg zones with `Marker3D` / `Area3D` nodes
- `RoomDef` Resources and weighted pools
- Weapon chest spots in the room kit; the generator places chests
- Generator as in §2.5: main path, branches, sealing, population, navmesh bake
- Seed RPC and layout-hash verification
- Debug overlay with seed and a regenerate key
- Automated test: generate 500 seeds and check every room is reachable

**Done when:** 500 seeds in a row produce valid, connected dungeons, and every client's layout hash matches.

### Phase 4 — The Crowning and the Overseer · L

**Goal:** one player is crowned in front of everyone and can start ruining their friends' day.

- Match state machine (§2.1) up through `RUN`
- The Crowning, gray-box version: crown roulette, banner, Boss flies off (GDD §4); all four selection modes
- Overseer camera: pan, zoom, full-dungeon view, trap overlay
- The Gaze: Boss camera focus syncs to all clients; ghostly eye in the watched room
- Boss Sight: host-side visibility from ready traps, monsters and eggs, plus action noise; last-known-position markers
- `TrapDef` and the trap base class: telegraph → fire → cooldown, all host-authoritative
- First 3 traps: Spike Floor, Swinging Log, Trapdoor
- Boss HUD: click a socket to fire, cooldown rings
- Hero HUD: Boss Portrait with reaction emotes
- Dungeon décor tinted to the Boss's fur color

**Done when:** a crowned Boss watches Heroes through the Overseer view, fakes them out with the Gaze, and springs a perfectly timed log.

### Phase 5 — Eggs and Monsters · L

**Goal:** the Boss's limited eggs create real decisions, and Heroes have real counterplay.

- Egg inventory and hotbar; supply from the `ScalingTable`
- Placement rules: any egg zone, 3 m from every Hero; a too-close drop fizzles and refunds the egg
- Wobble and hatch timer; bonk to smash, Grab & Throw, Cork
- Monster base: `NavigationAgent3D` plus a state machine (idle → chase → attack → stagger)
- First 2 monsters: Biter and Brute
- Natural spawns: rooms spawn monsters on their own from a `SpawnTable`, separate from the Boss's eggs and capped per Hero count
- Monsters drop coins; Heroes pick them up
- The Wandering Shop: an invincible biomechanical beast follows the Hero group, with the witch shopkeeper riding on top. Heroes spend coins there on tier 1 and tier 2 weapons
- Weapon chests (placed randomly by the generator) hold tier 3 weapons, which can't be bought; a weapon replaces the Bonk until it breaks
- Spawned and synced through `MultiplayerSpawner`
- Hero bots and Boss bot (§2.9)

**Done when:** the Boss drops an egg behind the group, someone yells, and the Heroes either smash it in time or fight what hatches with the weapon they just pulled from a chest.

### Weapon tiers and projectiles (v0.3, Kyle) · S

Built between Phase 6 and Phase 7.

- Tier 1 (shop): swords, daggers, bows. Tier 2 (shop): heavy crossbows. Tier 3 (chests only): lock-on shoulder rocket pods, machine guns, shotguns, a minigun.
- Host-authoritative projectiles: the owner asks to fire, the host rate-limits, spends ammo, picks the lock-on target and resolves every hit; every peer flies a cosmetic copy.
- No friendly fire: shots pass through Heroes; rocket blasts only shove them.

### Phase 6 — Match Loop: First Playable 🎯 · M

**Goal:** a complete match from Crowning to Results. This is the go / no-go milestone.

- Boss Prep phase: 30 s, opening eggs, starting Gizmo rack (Cork and Lantern only for now)
- Downed → revive → bleed-out → ghost; ghost pings
- Ghosts can't use items. They collect energy orbs only ghosts can see and spend the energy on small healing spells (+1 heart on a living Hero) (v0.3)
- Campfire that revives ghosts
- Doom Clock with the collapse ending
- Throne Gate (2-Hero push)
- Basic Throne Room: Boss switches to third-person control with extra health and Bonk only
- Win / loss detection on the host (GDD §11)
- Results screen with 2–3 awards; rematch with the crown passing on
- Match log (§2.9)

**Done when:** a group of friends plays three matches in a row and asks for a fourth.

**Playtest:** this is the big one. Record the sessions; note every laugh, every complaint and every moment the Boss sits doing nothing.

### Phase 7 — The Throne Room · M

**Goal:** the finale is the part players talk about.

- Boss abilities: Crown Toss, Royal Stomp, Decree (GDD §10)
- Saved eggs carry into the arena
- Arena trap sockets with a radial trigger menu
- Tantrum phase at half health
- Boss health bar, gate-opening cinematic, victory and defeat moments

**Done when:** playtesters argue about whether saving eggs for the finale is the right play.

### Phase 8 — Friendslop Layer · L

**Goal:** easy to play with friends anywhere, and hilarious to listen to.

- GodotSteam integration: Steam lobbies, friend invites, join from friends list, relay networking (no port forwarding)
- Proximity voice with wall muffling
- Dungeon PA for the Boss; ghost whispers
- Voice loudness feeding Boss Sight; Boss hearing limited to visible Heroes
- Lobby toggle: "Voice gives away your position"
- Emotes, pings, the Boss's reaction emotes on the portrait
- Full awards list and Party Points
- Cosmetics: fur colors, patterns, eyes, hats

**Done when:** friends in different houses join through Steam, the Boss trash-talks over the PA, and someone gets caught because they laughed too loud.

### Phase 9 — Content and Balance · L

**Goal:** enough variety that no two matches feel the same.

- Remaining traps: Arrow Wall, Slime Spill, Bounce Pad, Cage Drop
- Spitter and Golden Egg / Chonk
- Remaining Gizmos: Brolly, Pogo, Hush Hat, Smoke Puff
- More weapons, and tuning chest and coin numbers
- Boss Perks
- All co-op puzzle types: Two-Fuzzy Lever, Pressure Plates, Scale Bridge, High Ledge
- 3+ variants per room type, then a second dungeon theme
- Tune the `ScalingTable` against match-log data

**Done when:** Boss win rate lands between 40% and 55% at every player count, and nobody can name a "solved" strategy.

**Built (PR 11):** all of the above. Rooms have 3 variants per type (22 room defs). The second (and third) theme is a seeded recolour. Win-rate tuning needs real match logs: play matches, then run `tools/analyze_logs.gd` and adjust `data/scaling.tres`.

### Phase 10 — Art, Audio and Juice · L

**Goal:** it looks and sounds as cute as it plays.

- Final Fuzzy model, shell-fur shader, full animation set (idle, run, jump, bonk, grab, throw, tumble, downed, ghost, emotes)
- Final Crowning sequence
- Dungeon art for the room kit and themes, Boss-color décor system
- Fluff-puff and star hit effects, screen shake, hit-stop
- Unique sound and glow for every trap telegraph; music layers tied to the Doom Clock; Boss Anthems
- Final UI art: lobby, HUDs, Overseer interface, results

**Done when:** any 30 seconds of gameplay could be a trailer clip.

**Built (PR 12), as code-generated placeholders:** shell fur shader, procedural animation (lean, waddle, hop, breathe, ghost float, emote wiggle on top of the existing squash, tumble and downed poses), hit-stop and star bursts, fluff puffs, crowning confetti and sting, theme wall dressing, UI theme, synthesized SFX with a unique telegraph per trap, layered Doom Clock music and per-Boss anthems. Still needs real artists and a composer for the "final" versions.

### Phase 11 — Release · M

**Goal:** ship it.

- Settings: graphics, audio, mic and voice, keybinds, accessibility (GDD §18)
- Clean handling when the host leaves (at minimum: return everyone to the menu with a message)
- Export presets: Windows first, then Linux / Steam Deck
- CI builds on every tag
- Steam page, trailer, Steam Playtest
- Closed playtest → open playtest → launch

**Done when:** it's on Steam.

**Built (PR 13):** settings and the settings menu, pause menu with Leave, host and Boss leaving handled, Windows and Linux export presets, `tools/release.sh` (local, with an exported-pack smoke boot), a disabled tag-build workflow stub in `ci/` (no Actions minutes), version 0.11.0. The Steam page, trailer, playtests and launch need Kyle: see [RELEASE.md](RELEASE.md).

---

## 4. Milestones

| Milestone | After phase | What it proves |
|---|---|---|
| Fun to move | 1 | The Fuzzy feels good |
| Networked sandbox | 2 | The multiplayer architecture works |
| First Playable | 6 | The 1-vs-many loop is fun. Go / no-go. |
| Vertical Slice | 8 | Real online play with friends over Steam |
| Content Complete | 9 | Enough variety to sell |
| Launch | 11 | Shipped |

---

## 5. Playtest Plan

**When:** end of Phases 2, 5 and 6, then every two weeks.

**Watch for:**

- Does the Crowning get a reaction?
- Does the Boss ever sit with nothing to do?
- Do Heroes understand what killed them?
- Do people sneak and whisper, or just run?
- Who wants to be Boss next, and why?

**Targets from the match log:**

| Metric | Target |
|---|---|
| Match length | 10–15 min |
| Boss win rate (per player count) | 40–55% |
| Eggs smashed before hatching | 30–50% |
| Longest stretch with no Boss action | Under 20 s |
| Time until the first Hero goes down | Over 2 min |

---

## 6. Risks and Mitigations

| Risk | Mitigation |
|---|---|
| Networking complexity | In by Phase 2; clients own only their own movement; host owns everything else |
| Boss is bored | Cooldown-based traps, the Gaze, PA trash talk; track idle time in the match log |
| Boss is too strong or too weak | Every number in data Resources; tune by player count from match logs |
| Heroes feel cheated by traps | Mandatory telegraphs; "what got me" shown on the downed screen |
| Generator desyncs or broken layouts | Seeded RNG rules, layout hash check, 500-seed reachability test |
| Voice chat is hard to get right | Build it in Phase 8 on top of working gameplay; action-based noise works without it |
| Scope creep | First Playable is the real gate; nothing from Phases 9–10 starts before it |
