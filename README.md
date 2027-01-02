# Lattice

A space sandbox set in a living simulation: factions at war over territory, a real
economy moving real goods, and named characters whose fleets persist whether or not
you're watching. Play it your way, as a trader, explorer, mercenary, fleet commander
or casual pilot, and the world responds. Its signature is combat where you **fly the
missile** yourself, and **the Lattice**, a wormhole highway network that makes a vast
map reachable.

Rebuilt on 2026-09-24 from a travel prototype that got the speed and scale of space
right. The earlier build (working title Missile Rider / TerminalGuidance) is kept at
tag `legacy-v1`.

## Run

Godot 4.7 (`godot` on your PATH).

```
make run        # play: it opens on a menu, for a new world, the saved one, a world shared with other players or a tournament between them (SEED=5 goes straight to a particular one: it prints its number)
make resume     # straight to the saved world, at the last landing
make check      # simulation tests, the binding, then every script and both worlds headless
make tour       # scripted fly-through with screenshots
make tour-combat  # scripted combat run with screenshots
make tour-jct   # free flight through junction gates both ways
make tour-living  # trading, the yard, jobs, spawned pirates and a bounty
make tour-land  # landing, refuelling, moons, asteroid hits, running out of fuel
```

The simulation (`sim/`, C++) needs `build-essential cmake ninja-build ccache` and the
godot-cpp submodule (`git submodule update --init`). `make gdext` builds the binding
into `bin/`, which isn't in git. `make run` and `make resume` do that themselves whenever it's missing or out of date;
run it yourself after a pull if you start the game or the editor any other way.

## Controls

| | |
|---|---|
| Mouse | aim (the ship, the turret or the missile) |
| V | held, look around with the mouse |
| W / S | thrust / brake; on a missile, boost / slow-and-turn |
| T / G / X | pilot / turret, or look around in a ship without one / fire a missile (from any station) |
| Left / right mouse | turrets / blocker at the turret; guns / laser (or blocker) at the helm; left detonates a missile you're flying |
| A / D | missile dodge; change lane while docked |
| P / O / I | release a target drone / hostile freighter / hostile gunboat (testing) |
| Tab | target the ship under the reticle, or the one nearest it |
| Z | land, in a free slot at a docking station or close to a service station |
| R | nearest enemy in combat, otherwise nearest ship; again for the second nearest |
| Numpad * | a million credits (testing) |
| C | dock to / undock from the road, on the Lattice |
| M | the map: wheel zooms, drag moves, L names the sectors, F finds your ship, N shows every ship under way (testing) |
| 1 to 4, F, Enter | port, market, shipyard, jobs; refuel; back to the ship, on the landing menu |
| Esc | release the mouse |

Fly through a **green** frame to enter the Lattice (with a Lattice Drive), an **amber** one
to leave it, a **blue** one to change highway at a junction, and a **violet** one to
ride a hop lane. Docked, keep right to take a ramp; where a road ends at another, the left lane
goes left. Fly slowly into a free slot at a docking station, or close to a service station, and press Z to land and refuel; the
Lattice burns fuel, and running dry drops you back into open space.

## Documents

| | |
|---|---|
| `docs/VISION.md` | what the game is, the playstyles it supports, how it gets built |
| `docs/WORLD_AND_TRAVEL.md` | the world's layout and how travel works and feels (design of record) |
| `sounds/README.md` | where the sounds are from, and how to swap one |
| `docs/COMBAT.md` | the combat prototype: stations, weapons, enemies |
| `docs/ROADMAP.md` | what comes next, in order |
| `docs/BRIEF.md` | code-free summary of all of the above, for brainstorming outside the repo |
| `CLAUDE.md` | working notes for AI-assisted sessions |
