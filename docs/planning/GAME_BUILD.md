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
| **2. Ships and characters** | Characters near you appear as ships, flying where the simulation says (ARC-13). The player's own character, ship and money. Hulls by class and tier, as placeholders | Follow a merchant from one planet to the next, look up who it is, and be noticed by pirates and patrols |
| **3. Living space** | Spawned traffic, patrols and pirates that match the sector (TRD-15). Landing: market, shipyard, mission board | Trade and take missions for a living, in safe space and in dangerous space |
| **4. Combat** | Simulated fleets fight on screen, and losses, prizes and pods go back. Battles in progress can be joined. Bounties, escorts and guard missions (MSN-17) | Hunt pirates, escort a merchant, join an armada's fight |
| **5. Sieges and rank** | Sieges on screen, taking planets, swearing to a governor, governing | Fight in a war, and hold a planet of your own |

Before stage 5: how a siege plays on screen (OPN-4) needs a design round.

## What the human is worried about, and when we'll know

Numbers are from eight worlds of five years (`gx`: guard round). Five years is about 30 real hours at one day a minute.

**Ship variety and speed (stages 1 and 2, then 4).** The simulation has four classes in three tiers, with small differences by culture.
That's thin for a player (OPN-28, OPN-35). Speeds are already close to the prototype's:

| | Simulation, tier 1 | Prototype | Time to cross a sector |
|---|---|---|---|
| Freighter | about 43 m/s | 40 | 6.7 minutes |
| Gunship | about 72 m/s | none | 4 minutes |
| Scout, courier | about 87 m/s | fighter 100 | 3.3 minutes |
| On the Lattice | | | 30 seconds |

**Pirate encounters (stage 3).** A world has about 84 pirates among 2,000 characters. Unnamed pirates ambush merchants about 2,200
times in five years, about two for each trader. Counting every kind of battle, wars included, the average character is in roughly one
an hour. For a player that's likely too quiet in some places, and spawned pirates are the dial that doesn't disturb the
simulation.

**Enough missions, and are they fun (stages 3 and 4).** There are plenty to take. Leaving out spying, a planet posts a new one about
every three and a half days, and most expire untaken:

| Kind | Posted a month by each planet | Taken | Failed, of those taken |
|---|---|---|---|
| Spying (two kinds) | 13.9 | 1 to 2% | 30 to 46% |
| Trading house trips | 2.6 | 21% | 13% |
| Scouting | 2.5 | 55% | 14% |
| Passengers | 1.0 | 23% | 81% |
| Guarding a sector | 1.0 | 22% | 16% |
| Couriers | 0.9 | 14% | 2% |
| Hunting pirates | 0.5 | 30% | 81% |
| Supply orders and deliveries | 0.3 | 7 to 15% | 1 to 8% |

Escort jobs, armadas and guard missions come on top. *To look at:* why four in five passenger and hunting missions fail, before a
player takes one. Whether any of them are fun only playing can tell.

**Battle length (stage 4).** Half of the simulation's battles last under 3 real seconds, and nine in ten under 15. A battle near the player
runs at its own pace and reports its result. If that turns out to matter, the simulation's battles get longer.
