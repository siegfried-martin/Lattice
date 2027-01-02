# Architecture (ARC)

How the simulation is built and how it talks to Godot. Chosen on 2026-10-18 after
researching Rust (gdext), C++ (godot-cpp), compiled Python and staying in GDScript.

### ARC-1 C++20 core with no engine types `v1`

The simulation core is **plain C++20 and the standard library**, with no Godot types,
built with **CMake as a static library**. It knows nothing about rendering.

*Why:* godot-cpp is the official binding and the toolchains are mature on Windows, the
main ship target. Typed GDScript is roughly 40–100× slower for this kind of work. gdext
(Rust) is 0.x with breaking changes and few shipped games (REJ-27).

### ARC-2 Records are integer IDs in vectors `v1`

Every record (MOD) lives in a vector and is referred to by an integer ID, never by
pointer. *(proposed)* IDs are never reused within a world, so a stale ID in a fact or an
event can't silently point at a new record; a dead record keeps its slot with an
`alive = false` flag.

### ARC-3 Runner and tests link the core `v1`

- A **headless command-line runner** loads a config and a seed (or a save), runs N days
  and writes metrics (ARC-8).
- **doctest** unit tests link the same library. On Linux, tests run under **ASan and
  UBSan**.
- `make check` builds the core with sanitizers and runs its tests (`make sim-test`),
  builds the binding (`make gdext`), and runs the Godot checks, including one that
  loads the binding (`tests/sim_binding.gd`). `make sim-release` builds the optimised
  runner for real runs.

### ARC-4 The Godot binding is thin `v1`

A **GDExtension built with godot-cpp v10** (10.0.0, a git submodule at
`gdext/godot-cpp`), targeting `api_version` 4.7 (extensions are forward-compatible
across 4.x minors), wraps the core as the class `LatticeSim`:

- **in:** `advance(dt)` and player commands (CHR-17);
- **out:** per-frame bulk reads as packed arrays (for example, the ships in the current
  sector with IDs, positions and types), event-driven UI reads as a Dictionary, and an
  event list since the last call;
- **the simulation never calls the engine.**

The binding is built in MS-1 to prove the toolchain (`start`, `advance`, `snapshot`),
and connected properly to the rendered game after tuning.

*Note:* Godot 4.7 crashes on exit in the session that first discovers a godot-cpp
extension (seen with `--import` and the editor; a plain C extension doesn't trigger it).
`make gdext` therefore registers the extension in `.godot/extension_list.cfg` itself,
so Godot loads it at startup instead. Open the editor after `make gdext`, not before.

*Note:* on Windows a loaded extension's PDB is locked under the debugger, hot reload is
flaky, and new classes need an editor restart. Plan for restarts.

### ARC-5 One world, one thread, deterministic `v1`

A world runs on one thread. **Given the same seed, config and command log on the same
platform, it produces the same result.** Parallelism comes from running many worlds at
once (one per core) for experiments (EXP).

### ARC-6 Determinism rules `v1`

- **Iterate only vectors or `std::map`.** Never iterate an `unordered_map` (lookups are
  fine).
- **No fast-math** compiler flags.
- **Random numbers:** a standard engine (`std::mt19937_64`), *(proposed)* one stream per
  system seeded from the world seed, so adding a draw in one system doesn't shift every other.
  New streams are appended, never inserted. The distributions (uniform real, uniform
  integer, chance) are written in the core rather than taken from `<random>`, whose
  distributions differ between standard libraries. Maths library functions (`exp`,
  `pow`) can still differ across platforms, so ARC-5 promises reproduction on the same
  platform only.
- **No FMA contraction** (`-ffp-contract=off`), so the runner, the tests and the binding,
  built with different optimisation levels, compute the same results and can load each
  other's saves.
- **Event ties** break by a sequence number (TIM-2).

### ARC-7 Config `v1`

Every tunable (`tunables.md`) is read from a **config file loaded at startup** (TOML or
JSON), with the defaults in `tunables.md`. A run's config is written into its metrics
output so results are reproducible. Experiment switches (EXP) are config too.

### ARC-8 Metrics `v1`

The runner writes **CSV**: one row per day (or per N days) per tracked series (per
planet, per faction, world totals), plus an event log. *As built:* `series.csv` (day,
series, id, value), `events.csv` (day, kind, id, detail), and the generated map
(`sectors.csv`, `planets.csv`, `lattice_nodes.csv`, `lattice_edges.csv`). Series are
named `planet.*`, `good.*` (id is the good) and `world.*` (id −1). A **Python script** plots runs and
compares experiment groups. The series are listed by check (`checks.md`).

### ARC-9 Saves `v1`

**Versioned binary from day one.** A save holds the whole world, including the generated
map, not a seed to regenerate it from.

- Layout: a magic string, the format version, the payload, and a hash of the payload,
  so truncated and corrupt files are rejected.
- The version is bumped whenever the layout of the world changes, and a build reads
  only its own version. Saves made during development are disposable.
- Config is stored by key, so adding a tunable doesn't need a version bump; a key
  missing from an old save takes its default.
- Each record lists its saved fields once, in a `fields()` function beside its
  definition (`model.hpp`); the writer and the reader both walk that list. Indices in a
  loaded save are checked against the records they point at, so a bad save is rejected
  rather than read out of bounds. Derived tables (MOD-1) are rebuilt after loading.

### ARC-10 World generation lives in C++ `v1`

The simulation generates the world (`worldgen.md`). The rendered game reads the map from
the simulation through the binding, replacing `scripts/galaxy.gd`'s generation, when
the binding is connected.

*As built (2026-12-24):* `LatticeSim.map()` returns the whole layout and `owners()` who holds each planet. The
hex grid is the prototype's: one sector width is `Galaxy.SQRT3 × Galaxy.HEX_R`, about 13.9 km. `galaxy.gd`
builds the rendered world from it, and `road_net.gd` the roads; `tests/world_map.gd` checks eight worlds. The library exports only its
entry point (`gdext/exports.map`): otherwise its C++ standard library mixes with the graphics driver's, and it crashes.

### ARC-11 Toolchain `v1`

- **Linux (now):** `build-essential cmake ninja-build ccache` (installed 2026-10-18).
  Everything builds with **CMake and Ninja**, the binding included: godot-cpp v10
  supports CMake alongside SCons, with the same `api_version` targeting, so one build
  system covers the core, the tests, the runner and the binding, and ccache works
  throughout. SCons isn't needed. Dependencies are vendored in `sim/third_party`:
  doctest 2.5.3 and toml++ 3.4.0.
- **Windows (later):** GitHub Actions jobs for Linux and Windows; MinGW cross-compiling
  or VS Build Tools. Official Godot builds use MinGW.

### ARC-12 Code layout `v1` `proposed`

```
sim/                    C++ core (static library), runner and tests
  CMakeLists.txt        presets: dev (Debug, ASan and UBSan), release
  include/lattice/      public headers: World, Config, the event queue, RNG, saves
  src/core/             the clock, queue, config, saves and world loop
  src/<area>/           one directory per area of systems (SYS): gen/ (world
                        generation), economy/ (SYS-1 to SYS-5), trade/ (osmosis,
                        merchants), chars/ (characters, ships, movement, contracts,
                        missions), info/ (facts, couriers), politics/ (fealty);
                        internal headers live beside their sources
  configs/              ready-made configs, such as v1.toml (the v1 world size)
  runner/               headless CLI, lattice-run
  tests/                doctest
  third_party/          vendored doctest and toml++
gdext/                  the Godot binding (CMake), links the core
  godot-cpp/            submodule, 10.0.0
  src/
bin/lattice.gdextension the extension file Godot loads; the built libraries land next
                        to it and aren't committed
tests/sim_binding.gd    loads the binding from Godot (make check)
```

`sim/` and `gdext/` carry a `.gdignore`, so the Godot editor doesn't scan them.
Python plotting (ARC-8) goes in `sim/tools/` when it's written (MS-8).

### ARC-13 Handing entities to the rendered world `v1`

The simulation stays authoritative. The area around the player (current sector plus
neighbours) is a view that reads simulation entities, runs real physics and combat, and
writes results back: damage, lost cargo, deaths, positions. "One brain, two bodies": the
same decision logic drives rendered steering near the player and cheap kinematics away
from it, so handing an entity over is spawning it where it already is. *(open)* The size
of the manifested area and the handoff details (OPN-26).

*(proposed, as built 2026-12-24)* `lattice/stage.hpp` is the whole of what the game does with the world:

- **Who's about.** Everyone under way within about a sector of the player, with the leg they're on. The game draws those within 6 km
  (at most 60 ships, nearest first), flying a path between the same two places the leg joins.
- **Time.** Progress along the path comes from the simulation's clock. Where the way is longer on screen, because planets are drawn
  farther apart or a road is stretched, the leg takes longer (`retime`), so nobody flies faster than their hull can. It applies only to
  fleets the player can see.
- **How they fly it** *(2027-01-01: built)* (`scripts/wake.gd`). Each ship is flown along the path by its own helm: its turning, its acceleration and its top speed. The simulation says where the fleet
  should be, and a ship that's late makes it up at no more than 1.12 times its top speed, or falls behind. The rest of a fleet follow the same path behind the one who leads, each at its own distance
  back and to the side. The human's: "I would rather have them be distant than zooming across the sector randomly". One that's far off its path, out of a dock or a fight, goes round planets and
  moons to get back to it. When the simulation's fleet has arrived, the ships on screen fly the rest of the way before they dock or leave.
- **Fights with the player.** An NPC sets on the player by the rules it follows with anyone (SYS-14, PIR-9): it's raiding or
  patrolling, hostile, and strong enough. The game takes that fleet over (`take`), flies it while the simulation says whether it fights
  or runs, and hands it back where it is (`release`).
- **Losses.** A ship destroyed on screen goes at once, with the cargo the rest can't hold. The last one takes the fleet with it.
- **Battles of the simulation's** *(2026-12-25: built)* in open space are fought out on screen once the player is within 4.5 km
  (`take_battle`). Their hourly rounds stop, the game flies both sides, and each side stands or runs by the simulation's own rule
  (SYS-14). A ship destroyed there is gone, and its bounty goes to whoever destroyed it (MIL-18). It ends when one side has nobody left,
  and prizes and loot follow as usual, though nothing is disabled on screen. If the player leaves, the rounds go on from what's left. It may
  take much longer than the simulation would have: half of its battles last under 3 real seconds.
- **Joining one.** The player fires on one side, or asks to join the other. Their ship counts for it when each side weighs its chances. The
  side they fight has a quarrel with them as if they'd fired on it at any other time (SYS-17). If theirs wins, everyone left on it
  thinks better of them (REL-3), or if it's the pirates, they do (PIR-9).
- **Armies** *(2026-12-25: built)* are shown wherever they are: gathering, on the way, at a gate, or round a planet they're besieging or holding.
  One hostile to the player holds its course and sends out as few of its members as should be enough (`army_sends`), one party at a time.
  They're taken over like any fleet, stay in the army, and go back to it.
- **In port** *(2026-12-25: built)*: the ships of everyone the simulation has at a planet (`in_port`) are docked at its stations (MIL-25), as far as there's room.
- **An army the player serves with** (MIL-28, MSN-17) doesn't have them as a member. The game reports where they are (`place`), and pay, desertion
  and the end of the job follow from that.
- **Sieges** *(2026-12-26: built)*: the game takes over a siege the player comes near (`take_siege`), and any battle there becomes part of it. The daily
  rounds stop. Ships, towers and batteries destroyed on screen go back at once (`siege_ship_lost`, `defence_lost`), and so does what repairs
  cost (`mended`). The game asks every second whether it's over (`siege_over`), which weighs the besiegers against what's left as a daily round would.
  `release_siege` hands it back as it stands. A battle at a planet with no siege is only shown.
- **The player** is left out of the simulation's own encounters: the game acts theirs out.

*See:* NET-2 and NET-7: with several players, all of the above is done by a server, near each of them, and not by any player's own game.
