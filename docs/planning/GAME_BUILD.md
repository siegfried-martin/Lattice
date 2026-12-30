# Building the game on the simulation (draft for review)

*Draft, 2026-12-23. Not authoritative until reviewed (`README.md` here).*

## The idea

**The simulation is the real game, and the player sees a small part of it up close.** What happens around the player should
run much as the simulation would have run it. It won't match perfectly, and it doesn't have to: a battle that takes three times as
long on screen is fine. The human's example: in Bannerlord a battle the player starts takes no time at all in the world, and it plays
fine.

The first version uses placeholder assets and shows every part of the simulation working. Then the feel is worked on, and the
simulation is changed to follow the game.

## Rules for every stage

1. **The simulation decides, the game acts it out.** Who goes where and why is the simulation's. Flying and shooting are the game's.
2. **It goes both ways from the start.** A ship destroyed on screen is gone from the simulation, with its cargo, in the same stage
   that first shows ships.
3. **The player is a character** (CHR-17), with no special rules, from the stage that first shows ships.
4. **No fine balancing until the feel is settled.** Batches of worlds only check that a change hasn't broken anything. The
   one-mechanic-at-a-time experiments (MS-9) wait.
5. Each stage ends with something the human can fly.

## Stages

| | What gets built | What you can try at the end |
|---|---|---|
| **1. The map** | The game reads sectors, planets, Lattice, gates and hop lanes from the simulation, in place of the 4×4 test map (ARC-10). A map screen. The clock runs while flying and stops on landing (WLD-15) | Fly and take the Lattice across a whole generated world, land anywhere, and watch planets change hands on the map |
| **2. Ships and characters** | Characters near you appear as ships, flying where the simulation says (ARC-13). The player's own character, ship and money. The simulation's four classes in three tiers as placeholders, with weapons and stats | Follow a merchant from one planet to the next, look up who it is, and be noticed by pirates and patrols |
| **3. Living space** | Spawned traffic, patrols and pirates that match the sector (TRD-15). Landing: market, shipyard, mission board | Trade and take missions for a living, in safe space and in dangerous space |
| **4. Combat** | Simulated fleets fight on screen, and losses, prizes and pods go back. Battles in progress can be joined. Bounties, escorts and guard missions (MSN-17) | Hunt pirates, escort a merchant, join an armada's fight |
| **5. Sieges** | Sieges on screen, and taking planets | Fight in a war |
| **6a. Sworn commander** | Swearing to a governor, orders, leading a fleet of your own (CHR-22, MIL-32) | Fight a faction's wars with your own ships |
| **6b. Governor** | Holding a planet: its budget, its steward, its defence. Only while you're there; a steward keeps to standing orders | Run a planet |
| **6c. Your own faction** | Leaving fealty, vassals, war and peace | Build a faction |

*Beside the stages (2026-12-29):* tournaments, a first version (CHR-23).

*Stage 1 is built (2026-12-24).* It also has lanes from gates to planets (WLD-9). Gates never go dark on screen yet.

*Stage 2 is built (2026-12-24).* The hulls' weapons and stats are a draft for the human to change (`COMBAT.md`). Not there yet:
pay for destroying ships, joining the simulation's battles, and armies turning on you (they only shoot back).

*Stage 3 is built (2026-12-24).* A port has a market, a shipyard and a job board, and spawned traders, patrols and pirates fly near the
player (TRD-15). Jobs: couriers, scouting, patrols, passengers, orders, deliveries, the Authority's loads, bounties on spawned pirates,
and trading-house trips. Left for stage 4: jobs against real fleets, escorts and guard duty. Later: contraband, spying, flying the pod.

*Stage 4 is built (2026-12-25), but for battles at planets.* Built: flying the escape pod, saving (CHR-15, CHR-18), battles in open space fought on screen and joined
(ARC-13), traders in trouble (TRD-15), pay for ships destroyed (MIL-18), hunts of real pirate fleets
(PIR-23) escorting traders (TRD-15), guard duty (MSN-17), armies that send ships after the player (ARC-13), and signing on with an armada (MIL-28).

*Stage 5 is built (2026-12-26):* sieges of planets, on either side (MIL-10). Sieges of gates aren't on screen yet.

*Stage 6 is built (2026-12-29).* Governing is CHR-24, and a faction of your own CHR-25.

## What the human is worried about, and when we'll know

Numbers are from eight worlds of five years (`gx`: guard round). Five years is about 30 real hours at one day a minute.
*(Since 2026-12-25 the game runs 1.5 times as fast, WLD-15: divide every real time below by 1.5, and multiply the speeds.)*

**Ships (stages 1 and 2, then 4).** *(2026-12-26: the simulation and the game now have the twelve ships of MIL-30.)* The first build used four classes in three tiers, and left out the cultures'
differences and any further variety (the human: "it's not necessary to see if the mechanics fit the sim"). What it did need was
weapons and stats for those twelve hulls (OPN-28), drafted in `COMBAT.md`. Speeds are already close to the prototype's:

| | Simulation, tier 1 | Prototype | Time to cross a sector |
|---|---|---|---|
| Freighter | about 43 m/s | 40 | 6.7 minutes |
| Gunship | about 72 m/s | none | 4 minutes |
| Scout, courier | about 87 m/s | fighter 100 | 3.3 minutes |
| On the Lattice | | | 30 seconds |

**Pirate encounters (stage 3).** There are two different things here:

- *Attacks in open space.* Pirates, enemy raiders and unnamed pirates together attack the average trader about once in every two or three
  real hours, safe and dangerous places averaged. (An earlier draft said twice in 30 hours. That was the unnamed pirates alone.)
- *Shutting a gate's boost lanes* (WLD-9), which leaves ships to cross that stretch slowly. It happens about 480 times a world in five
  years, once every four real minutes somewhere in the world. Nothing can be attacked on the Lattice or in a lit boost lane.

Spawned pirates are the dial for more, since they don't disturb the simulation.

**Enough missions, and are they fun (stages 3 and 4).** There are plenty to take. Leaving out spying, a planet posts a new one about
every three and a half days, and most expire untaken:

| Kind | Posted a month by each planet | Taken | Failed, of those taken |
|---|---|---|---|
| Spying (two kinds) | 13.9 | 1 to 2% | 30 to 46% |
| Trading house trips | 2.6 | 21% | 13% |
| Scouting | 2.5 | 55% | 14% |
| Passengers | 1.0 | 23% | 81% (now 3%) |
| Guarding a sector | 1.0 | 22% | 16% |
| Couriers | 0.9 | 14% | 2% |
| Hunting pirates | 0.5 | 30% | 81% (now 62%) |
| Supply orders and deliveries | 0.3 | 7 to 15% | 1 to 8% |

Escort jobs, armadas and guard missions come on top. Whether any of them are fun only playing can tell.

*Why passengers and hunts failed, and what changed (2026-12-24, MSN-3, PIR-23):*

- **Passenger ships were destroyed,** nearly all by pirates on a few routes beside pirate planets, because a character choosing a mission
  didn't weigh the danger. Now it does: 3% are lost, from about 70%.
- **Hunts for a real pirate fleet didn't gather.** Hunters met it one at a time and held off. Now they meet first, pirates
  stand and fight, and the pay goes by the damage done. Hunts of all kinds succeed 38% of the time, from 18%.
- **Bounties on spawned pirates were fine:** 135 of 148 succeeded.

**Battle length (stage 4).** Half of the simulation's battles last under 3 real seconds, and nine in ten under 15. A battle near the player
runs at its own pace and reports its result. If that turns out to matter, the simulation's battles get longer.
