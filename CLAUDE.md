# Working notes for AI-assisted sessions

Read `docs/VISION.md` first. It is the intent everything else serves.

## The prototype and the plan

- `docs/spec/` is the source of truth for the full game: `design/` holds the rules and
  `sim/` the simulation spec. Every rule has a stable ID (`FAC-8`, `SYS-3`); cite IDs in
  code comments, tests and commits. Start from `docs/spec/README.md`, which indexes
  everything and explains the tags (`v1`, `later`, `proposed`, `open`, …).
- `docs/planning/` holds the planning agent's ideation drafts, which aren't
  authoritative. Once a round is settled, write its decisions into `docs/spec/` with IDs,
  log them in `docs/spec/DECISIONS.md`, and delete the drafts. See
  `docs/planning/README.md`.
- The other files directly in `docs/` describe the current prototype (POC) and the brief.
  The POC existed to prove out the feel of travel and combat. Its conveniences (unlimited
  missiles, starting in a freighter, the small fixed 4×4 map) are
  testing scaffolding, not design.
- Don't read a POC shortcut as a design decision, and don't propose prototyping systems
  whose feel isn't in question (a market screen, say) ahead of the plan.

## Several players

- The game is being made to run for a few players at once (NET-1 to NET-14, `docs/spec/design/multiplayer.md`): a server decides what happens and each player's game draws it. Who's building which
  part, and which files each agent says something about before changing, is `docs/planning/MULTIPLAYER_BUILD.md`. Read both before work that touches how the game starts, `combat.gd`, `main.gd`, the binding, or
  anything worked out around "the player".
- New code should keep what it decides apart from what it draws, and shouldn't take for granted that there's one player.

## Rules for the whole game

- **No how-to instructions on screen.** The player learns by watching others do it. Say what a key does only when it would work, and why when it doesn't.

## Engine

- Godot **4.7**, GDScript. Write Godot 4 APIs only: `Node3D` not `Spatial`, `await`
  not `yield`, `@export`, `instantiate()`, `Callable`-based `connect`.
- When unsure of an API, check the engine's own reference (`godot --doctool <dir>`
  dumps it) rather than recalling it.
- After adding a new `class_name`, run `godot --headless --path . --import` once so
  the class cache picks it up.

## How the code is organised

- **Scenes are shells.** Each `.tscn` is a root node plus a script, and everything is
  built in code. Nothing that matters should only be findable by opening a scene in
  the editor.
- `scripts/galaxy.gd` (autoload `Galaxy`) owns the running simulation (`Galaxy.sim`) and builds
  the world layout from its map: sectors, systems, bodies, gates, hop lanes, plus
  asteroid clusters and stations. It also keeps which sectors the player has discovered (`seen`, WLD-29): whatever draws a map asks it. `scripts/road_net.gd` (`Galaxy.net`) lays out the Lattice's
  roads, ramps and junctions. Both worlds read from them.
- `scripts/main.gd` owns the ship, the camera and the HUD, and swaps between the open
  space world (`space_world.gd`) and the Lattice (`highway_world.gd`). In code the
  Lattice is still called the highway.
- Several players (NET): `net.gd` (autoload `Net`) says whether this is a server, a player's game that's joined one, or a game by itself (`Net.decides()`, `Net.draws()`), and everything sent goes through it; `wire.gd` is what's in it (NET-9).
  `combat_server.gd` and `combat_client.gd` are `Combat` as a server runs it, with nothing drawn, and as a joined player's game shows it. There a side says which player it's after (`on`) and a player's own says who they are (`who`): ask `quarry_of(side)`, not `Combat.YOU`. `fight_server.gd` is what the game is with `--server`, and `world_server.gd` with `--server --world`: the whole game, with everyone who's joined flying in the one world, landing and leaving (NET-1; `tests/world.gd` joins two). What a ship is there is `world_combat.gd` on the server and `world_seen.gd` in a joined game, which the space world picks. `guest.gd` is a player's game that's joined it: main has one (`guest`) only then, and reads what's the player's through `_book()`. `known.gd` is what anyone can see of the world there: ask `Galaxy.siege_of`, `governor_of` and the like for what's shown, never `Galaxy.sim`, which in a joined game is the world on its first day (`Galaxy.afar`). `bout.gd` is a tournament's round as a joined player has it,
  and `setup_screen.gd` is where one's set up (NET-13), which the menu opens once a game has joined.
- Flight: `space_flight.gd` (free flight, both worlds) and `highway_drive.gd` (docked).
- Ships: `hulls.gd` is the simulation's thirty ships (MIL-30, MIL-34) as ships to fly, and says their size, what's fitted (`items.gd`, MIL-33), missiles and bays. The cultures' seventeen are put together by
  `kit_ships.gd` from the part models in `models/culture/` and the layout beside them (from `docs/concept-art/culture-kit`). For the Authority's thirteen, `ship_designs.gd` lists the parts each is made of,
  `fittings.gd` is what goes on a ship's mounts (MIL-37): the parts, where each stands, what it weighs and costs, and a loadout as text; a hull with other parts on it is `Hulls.of(cls, parts)`. What's inside and on no mount is there too (`INSIDE`, MIL-39).
  `ship_parts.gd` draws the parts (MIL-29), `ship_kit.gd` is the geometry under them, `ship_mesh.gd` makes the nodes. `fleets.gd` (child of the space
  world) shows the simulation's characters near the player, flying where it says (ARC-13), and hands fights back and forth
  through `sim/include/lattice/stage.hpp`. `highway_world.gd` does the same on the Lattice.
  `ambient.gd` spawns the ships that are nobody in particular (TRD-15), and has the dial for how often pirates attack.
- `docking_station.gd`: what a planet's docking stations are like (MIL-25): shape, slots, how many and where. `docks.gd` (child of the space world)
  runs them: who's in which slot, coming, going and waiting, and the drones. It also shows the towers, batteries and wrecks.
- `planet_guns.gd` (child of the space world): a planet's towers shooting at pirates outside a siege (MIL-25): who's fair game, and how far the guns reach, which the named pirates in `fleets.gd` ask. The turrets themselves are `Sieges.turret`.
- `sieges.gd` (child of the space world): a siege near the player, fought out on screen (MIL-10); tuning in `Sieges.T`. It gives `fleets.gd`'s ships their
  orders, and `combat.gd` the towers and batteries as things to hit.
- `flyers.gd`: who's flying in the space world (NET-7), as it keeps them in `space_world.flyers`: one for a game by itself. What's decided there asks the list (who's nearest, whether anybody's within a distance) and not main: the loose rocks, the
  planet guns, the docks and the slipstreams (`Slip.riders`, with `slip.level`, `mult` and `held` this game's own ship's) do so far. A test hands them a list of its own.
  What's one player's own in `ambient.gd` and `fleets.gd` (`job`, `convoy`, `area`, `active`, `serving`, ...) is kept for each (`seat()`), and those names read whoever `space_world.whose` says is being seen to: -1, this game's own player, unless a server has said
  another. A group or fleet that's after a player says which (`for`). `events.gd`, `toll.gd` and `hails.gd` keep theirs the same way (`now`, `asked`, `with`). What's asked of the simulation for one player goes through `Galaxy.ask(who, ...)`.
- `loose_rocks.gd` (child of the space world): rocks that aren't in a cluster, the pieces of broken ones and strays. The clusters are `space_world.gd`'s, and what
  breaks one is `rock_hit()`.
- `wake.gd`: how a ship follows a way, one laid by whoever it's behind or one planned beforehand, at its own speed and turning. The player's fleet, the simulation's and the ambient ships all fly by it.
- `wing.gd` (child of the space world): the player's own fleet (MIL-32): formation, stance, orders to attack, what's in its bays, the Lattice.
- `tournament.gd` (child of main): tournaments (CHR-23): the draw, the ring, a round. Main puts the player there and back (`fight_round`, `_round_over`). `spectator.gd`: watching the rest of one.
- `status_menu.gd`: the player's own pages, character (U), ship (H) and keys (F1). A new key goes in its `CONTROLS`. `trail.gd`: following a ship (F). `autopilot.gd`, `gunner.gd`: the programs that fly the player's ship and fire its turret when they don't (MIL-39).
- Landed: `landing_menu.gd` (port, market, yard, jobs, governor, tournament), over `sim/include/lattice/port.hpp`; `outfitter.gd` is the page for changing a ship's parts (MIL-37); `jobs.gd` puts jobs into words. `seat_page.gd` is the governor's page when
  the planet is the player's own (CHR-24), and `realm_page.gd` its faction, its fleets and what another governor says to them (CHR-25).
- Starting: `boot.gd` (the main scene) opens on the menu (`start_menu.gd`, NET-12), gets the world that's chosen ready, then opens `main.tscn`; `worlds.gd` says which, and makes the next three in the background (GEN-10). There's no world in `Galaxy`
  until the menu's answered (`Galaxy.make`). `make resume` goes straight to the saved one, `make run SEED=5` to a particular one; tests and tours have no menu, and always have seed 1.
- The player's own side of the simulation (NET-5): `sim_link.gd`, as `Galaxy.mine`. A page, the map or an instrument reads and does what's the player's through it, never through `Galaxy.sim`: `Galaxy.mine.market()`,
  `await Galaxy.mine.buy(…)`. What's done is always awaited, and what follows the await checks the page is still open. Something new that a page needs goes in its list (`SO`, `ASKED` or `ACTS`) with a method of
  the same name; `tests/sim_link.gd` holds the list to the binding. `TOUR_ARGS=--far` tours a page with every answer late. What flies (under the space world) still uses `Galaxy.sim`.
- Saving: `saves.gd`, the one autosave: the simulation's save and a small file beside it (CHR-18). The tours don't touch it.
- `toll.gd` (child of the space world): pirates who'd sooner be paid (PIR-25): what they say, the wait for an answer (`Board.hail`), and the peace it buys.
- The cockpit: `cockpit.gd` (on main's layer) is the frame all round the screen in flight (CKP-1), which houses the HUD's instruments where `hud.gd` says they are (`places()`), the devices fitted on it, and whichever is open in the middle of the
  screen (CKP-2). `device.gd` is what a device is: its face on the dash, and the screen it shows opened. A new one is a script like `comms.gd` or `radio.gd`, a `cockpit.fit()` in `main.gd`, and a row in CKP-3. Anything else that opens from the cockpit
  is a `cockpit.part()` there: a section of the HUD or a button, with its name and key (CKP-4); a button up the side of the frame has a symbol too, and can be a device's face (`Device.stands`). What opens, opens out of its place: `Cockpit.unfold()`.
- Events (EVT-1): `events.gd` (child of the space world) puts something ahead of the player now and then and runs it: a derelict, a call for help, a stranded ship, a trader who wants company, a message. Its ships are Ambient's,
  its figures are in `Events.T`, what its ships say is `dialogue/events.json`, and what they pay goes through `Galaxy.sim.earn`. A new kind goes in its `KINDS`, `start()` and `_run()`, a tree `on` `event.<kind>`, and a rule in `events.md`.
- Rocks on the way (EVT-7): `loose_rocks.gd` puts a few small rocks ahead of the player now and then in empty space, near the way they're going (`ahead()`, tuning in `LooseRocks.AHEAD`), to be shot for their scrap,
  and says how small a rock can be (`LEAST`, `DUST`): a cluster's too. It's compiled before there's a Galaxy to ask (a test names it), so it asks the space world what's near.
- Slipstreams (EVT-8): `slip.gd` (child of the space world) opens a lot of portals ahead of the player now and then in empty space (`start()`), keeps what's open and what's carrying the ship (`step()`, which draws nothing),
  and shows the portals: the gates' swirl in a round shape. Main gives the ship its speed (`SpaceFlight.stream`). Tuning in `Slip.T`.
  The space world sits at minus its centre, so a child of it is placed in the world's own coordinates.
- What's done under way is done with the ship itself, flying and firing, in the view the player has: no window, mode or device for it. That's written down with EVT-7, with what was tried: read it before proposing a game.
- Hailing (DLG-8): `hails.gd` (child of the space world) is L on a target: what's so of them and of the player, and what's done when a node of `dialogue/hail.json` says `"do": {"act": …}`. Whoever's hailed answers for
  themselves: `hailed()` and `help()` in `ambient.gd` and `fleets.gd`. Paying pirates is `Toll.settle`.
- Talk: `board.gd` (child of main's layer) is the channel (DLG-5): who's in earshot, what's said, the player's answers. It draws nothing: `comms.gd` is its monitor on the dash, and opened (Y) everything said, with the names in it to click. Whoever's waiting on the player in particular is said over the view as well (`Board.wants`, `Hud.ask`). With several players a server has a board for each, and `channel.gd` says a line to every one in earshot (NET-11): what asks a player something finds theirs with `Board.of`, and a joined game's board only shows what it's sent. `dialogue.gd` reads and checks the trees in `dialogue/`
  (DLG-2; `dialogue/README.md` for writing them), and `board_facts.gd` says what's so (DLG-3), over `sim/include/lattice/talk.hpp`. It only reads the world. A new fact goes in `Dialogue.VOCAB`,
  `board_facts.gd` and the DLG-3 table.
- Sound: `sounds.gd` (child of main) plays everything: what `Combat.heard` reports, what `main.gd` calls for (`sounds.mine("gate")`), and the engine, speed
  and alarms from `main._for_sounds()`. A new sound goes in its `KINDS` and the file in `sounds/`, then `--import`. You can't hear it: `TOUR_ARGS=--record` on a tour saves a WAV to measure.
- Music: `music.gd` (child of main, not in tours) plays whatever is in `music/` and `music/fma/`, shuffled. What's in `fma/` is other people's: never alter the files, and credit each (`music/fma/CREDITS.md`).
  `radio.gd` is the radio on the dash: what's playing, and opened (K) back, on and dislike, and what played before (SND-6). Dislikes are in `user://radio.json`, the player's own: a test sets `Music.kept` to another file first.
- Combat: `combat.gd` (child of the space world, world coordinates; tuning in `Combat.T`).
  `main.gd` owns the player's station (pilot / turret / missile) and applies combat events.

## The simulation

- `sim/` is the C++20 core (`docs/spec/sim/`), with no Godot types; `gdext/` is the
  thin binding, which builds into `bin/`. Both build with CMake and Ninja.
- `make sim-test` builds and runs the tests; `make sim-release` builds the runner,
  `sim/build/release/lattice-run --help`. The default config is a development world;
  `--config sim/configs/v1.toml` runs a v1-size one.
- Phase A: `sim/tools/experiment.py` runs seeds and variants in parallel,
  `sim/tools/checks.py` scores them against `checks.md`, `sim/tools/report.py` draws them.
  Keep runs out of the repo (`runs/` is ignored).
- Keep it deterministic (ARC-5, ARC-6): iterate only vectors or `std::map`, draw random
  numbers from the system's own stream, and schedule through the event queue.
- A new record field or event kind changes the save layout: add it to the record's
  `fields()` list (and to the save's reference checks for an event kind), and bump
  `kSaveVersion`. A new tunable goes in `Config`, `for_each_field`, `validate` and
  `tunables.md`.
- `make run` and `make resume` build the binding first. Run `make gdext` yourself before opening the editor on a fresh checkout, and before
  a tour or a test after a pull (ARC-4).

## Checking your work

- The two tests that start a server (`tests/net.gd`, `tests/world.gd`) are on fixed ports: with another checkout testing on the same machine, set `LATTICE_PORT` to move them.
- `make check` must pass before anything is called done. It runs the simulation's tests
  under ASan and UBSan, builds the Godot binding, loads it from Godot, and runs the
  project headless. The first run compiles godot-cpp, which takes a few minutes.
- For anything visual, run `make tour` (or `make tour-hop`, `make tour-edge`, `make tour-combat`, `make tour-jct`, `make tour-collide`, `make tour-land`, `make tour-rough`, `make tour-map`, `make tour-discover`, `make tour-port-map`, `make tour-ships`, `make tour-living`, `make tour-law`, `make tour-haul`, `make tour-battle`, `make tour-work`, `make tour-army`, `make tour-dock`, `make tour-follow`, `make tour-pod`, `make tour-bays`, `make tour-smaxian`, `make tour-arms`, `make tour-siege`, `make tour-wing`, `make tour-tournament`, `make tour-governor`, `make tour-faction`, `make tour-board`, `make tour-hail`, `make tour-events`, `make tour-way`, `make tour-answer`, `make tour-toll`, `make tour-look`, `make tour-wild`, `make tour-radio`, `make tour-models`, `make tour-outfit`, `make tour-programs`, `make tour-guns`, `make tour-menu`) and look at the
  screenshots before asking the human to. They land in
  `~/.local/share/godot/app_userdata/Lattice/tour/`. The tour turns vsync off, so it
  keeps running while its window is hidden. It runs in a small window in the corner of the last
  monitor: start tours through `make`, never full size on someone's screen (`TOUR_SIZE=1600x900` if they agree to it).
- Feel verdicts belong to the human. Build it and show it; don't report on how it
  feels.

## Git

- A feature goes on a branch, `feat/…`, and merges through a PR. A patch is pushed straight to `main`.
- Update `docs/` in the same change when a design decision changes: the rule in
  `docs/spec/`, plus a line in `docs/spec/DECISIONS.md`.
  `docs/BRIEF.md` is the code-free summary the human uses for brainstorming; keep it current too.
