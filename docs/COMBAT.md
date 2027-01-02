# Combat: the first prototype

*Written 2026-09-24. Rebuilt from the concept alone (fly the munitions, blockers,
turrets, NPCs that are beatable), against this world's scale. Numbers live in
`Combat.T` in `scripts/combat.gd` and are all expected to move.*

## Stations

In open space the player holds one job at a time. While they're away from the helm,
the ship holds its heading and speed.

| Key | Station | What the view does |
|---|---|---|
| **T** | Pilot | chase camera behind the ship (the travel view) |
| **G** | Gunner (ships with a turret) | first person from the turret. The mouse aims every turret on the ship at once. |
| **G** | Look around (ships without one) | the camera swings round the ship with the mouse until **T**. Still at the helm: throttle, guns and missiles work as they did, and Tab targets what's in the middle of the view. |
| **X** | Missile (from any station) | chase camera behind the missile until it ends, then back to the station you fired from. From the gunner's seat it leaves the way the turret faces; from the helm, the way the ship does |

Weapons are off inside the Lattice and on hop lanes. Entering either ends a missile in
flight.

## Weapons

**Auto-cannon.** Left mouse, 2 rounds per second. Turrets fire
wherever the gunner aims, and guns fire straight ahead from the helm. Rounds
also knock down enemy missiles.

**Programs** (MIL-39). A ship can have an autopilot, which flies it in a wide circle round the target from when you go to the turret, or when you press **F** at the helm, and a gunner, which fires the turret at enemies while
you aren't at it. Both come from the outfitter, in four levels. What each can do is in `scripts/items.gd` (`ACTS`); `tests/programs.gd -- --all` prints how every ship does with every one.

**Blocker.** Right mouse at the turret. On a ship with no laser, also from the helm, aimed for you at
the nearest missile. A slow canister that opens into a cloud
of pellets after a moment. Any missile that touches a pellet is caught. It's quick
enough to put in front of an incoming missile, and slow enough that a missile you're
flying can dodge an enemy's. The cloud fills its volume unevenly, so the gaps are
worth aiming for.

A ship with both a laser and a blocker (the outfitter can make one, MIL-37) has the laser on the right button and throws the blocker with **C**,
in open space.

**Cannons of two makes** on one ship each fire at their own rate and to their own range.

**Laser.** Right mouse at the helm, held. Short range and much higher damage, straight
ahead. It builds heat while firing. At full heat it locks out until it has cooled most
of the way.

**Asteroids break apart under fire** into smaller ones, down to dust. The smallest, 7.5 m and under, leave the player a little scrap (MIL-31); none is under 4.5 m (EVT-7).

**Asteroids and other solid things block fire.** Rounds, missiles and laser beams
stop at the first asteroid, planet, moon or station in their path, so a rock field
is cover. A missile you're flying that clips a rock is lost.

**Missile.** X from any station, one in flight at a time, then a reload.

- The mouse steers: the missile turns toward the reticle at its turn rate.
- **W** boosts: faster, but it turns more slowly. Each missile has a short boost
  meter that doesn't refill.
- **S** slows the missile and lets it turn tighter.
- **A / D** dodge: a quick sideways jump. The camera takes up most of the jump at
  once and lags the rest, so you see the missile move to the side and drift back to
  centre.
- It has a fuse. When the fuse runs out, the missile ends.
- **Left click** detonates it early. Ships whose hull is inside the blast radius
  take some damage, most at the hull and less toward the edge, and always well short
  of a direct hit. It's a way to salvage a near miss.

## The thirteen ships

*The human's ladder, 2026-12-26 (MIL-30); the numbers are a draft (OPN-28).* Speed, cargo and combat power are the simulation's. The rest is
in `scripts/hulls.gd`. Guns do 20 damage a second each. A gunboat's turret does 50, a warship's 80 and a capital ship's
120. A hauler's does 20, and the light one of a freighter or a heavy shuttle 10. The laser does 60 until it overheats.

How they look is `scripts/ship_designs.gd`: each ship as a list of parts from `scripts/ship_parts.gd` (MIL-29). Shots, beams and
missiles come from the weapons on the model, except the player's own turret fire, which comes from just under the gunner's eye, well above the
turret. `tests/ship_parts.gd` checks that what a ship shows is what the table says.

*(Speeds and times in this document are the game's own; it runs at 1.5 times real speed, `Galaxy.GAME_SPEED`.)*

| | Drive | Combat (sim) | Cargo | m/s | Turn, °/s | Length | Hull | Fires | Missiles | Bay |
|---|---|---|---|---|---|---|---|---|---|---|
| Shuttle | – | 0.5 | 50 | 69 | 46 | 12 m | 110 | 1 gun | – | – |
| Heavy shuttle | – | 0.7 | 900 | 69 | 34 | 21 m | 220 | 1 gun, light turret | 1 | – |
| Lattice shuttle | yes | 0.5 | 500 | 60 | 38 | 18 m | 170 | 1 gun | 1 | – |
| Hauler | – | 1.5 | 3,500 | 63 | 20 | 69 m | 600 | turret | 1 | – |
| Heavy hauler | – | 3 | 9,000 | 52 | 13 | 139 m | 1,300 | turret | 1 | – |
| Freighter | yes | 0.4 | 2,000 | 43 | 22 | 90 m | 450 | light turret | 1 | – |
| Heavy freighter | yes | 0.8 | 5,000 | 35 | 14 | 160 m | 1,000 | light turret | 1 | – |
| Scout | yes | 2 | 20 | 87 | 40 | 19 m | 120 | 2 guns | 1 | – |
| Advanced scout | yes | 5 | 40 | 92 | 38 | 29 m | 230 | 2 guns, laser | 2 | – |
| Fighter | – | 4 | 20 | 75 | 62 | 15 m | 170 | 2 guns, laser | 1 | – |
| Gunboat | – | 10 | 40 | 66 | 50 | 30 m | 800 | turret | 6 | – |
| Warship | yes | 28 | 150 | 55 | 24 | 110 m | 4,000 | turret | no limit | 2 fighters |
| Capital ship | yes | 80 | 400 | 43 | 10 | 230 m | 15,000 | turret with a laser | no limit, 2 launchers | 2 gunboats |

- **Missiles** last until the next landing, for everyone. The bar shows how many are left.
- **Blockers:** every ship has them but scouts and fighters.
- **Bays:** a warship's fighters and a capital ship's gunboats fly out when a fight begins, and back in when it's over. The player's wait to be
  told ("Your own fleet", below). Lost ones are replaced on landing.
- **From the turret,** the right button is the laser on a capital ship, and a blocker on the rest.

## Characters who fight you

Pirates out raiding, and patrols of a faction you've crossed, attack when they think they can win, by the simulation's own rules
(ARC-13). In a fight, ships with guns make attack runs (below), ships with only turrets circle at a distance, and all use missiles
(two at most in the air at you) and blockers. They break off when the simulation says that fleet would. Pirates and patrols who are nobody in particular never do, and in a
well-ordered sector a patrol comes to deal with the pirates (`Ambient._answer`, TRD-15). It's over when you're 4.8 km apart, and nobody
sets on you again for half a game day (30 of the game's seconds).

**A run, and the turn after it** (`Combat._dogfight`). A ship turns faster the slower it goes, yours too (`Hulls.agility`). So a pilot comes in flat out, passes
about 170 m from you, flies on for 350 to 650 m, and slows to a third of its speed to come round. One that gets in behind you stays there a few seconds. One
with you behind it, within 600 m, slows to a third and comes about, one way, until it's facing you; then it makes its run and goes by. On the run in it weaves if you're aiming at it. If two slow
ships get to going round each other, it gives up and flies on to make room. `tests/duel.gd` flies ten of each kind of duel against a stand-in for the
player, and fails if the two go round and round, the foe is hardly ever in front, or a fighter with the player on its tail does anything but come about and go by.

| Fighter against fighter, before and after | Before | After |
|---|---|---|
| The other within 15° of the nose, when near | 12% of the time | 65 to 69% |
| Longest turn one way without a rest | 2,360° | 140 to 160° |
| Fights won by the stand-in within 75 s | 4 in 10 | 10 in 10 |

Fire on anyone and they fight or run, and their faction turns hostile until you land somewhere it doesn't hold. A ship you destroy is gone
from the simulation, with its cargo. A ship on a lane holds its course and shoots back. An army does too, and sends a few of its own after you, one
party at a time; they go back to it if you get away. Fleets in one of the simulation's
battles are another matter (below).

## Battles between others

A battle of the simulation's in open space is fought for real once you're within 4.5 km (ARC-13), and so is one between a passing trader
and the pirates on it (TRD-15). Each ship goes for the nearest enemy, give or take, and looks round again every few seconds. They
aim better at each other (1.4 degrees out, 1.0 from a warrior's turret, 4 from a cargo ship's) than at you (2.5), or it would never end: an even fight takes one to three minutes.

To join in, target a ship: "J - Join" shows at the bottom if you can take its side. Or open fire on the other. Your side is marked in blue and your fire doesn't hurt it.
The other side comes for you too. You're owed a bounty for what you destroy (MIL-18), shown beside your credits in port. At a planet under siege you join the siege.

## Serving with an army

The job board offers places in armadas that are gathering (MIL-28), and now and then a planet near revolt that wants guards (MSN-17). Both pay by
the day, for days you're there. In port, T stands by: the days go by until the army moves or an alarm goes.

- **With an armada,** go to where it gathers off the planet: the place is marked, and yours in its ranks is lit. Stand by in port until it sets out and you take off in
  your place, facing its way. Then fly with it. It's marked in green and on the map. Its enemies are yours, and its nearest few help you. At the planet
  you fight in its siege.
- **On guard,** raiders set on one of the planet's traders every one to two minutes while you're up. After an alarm in port they're there when you take off.

## Under a planet's guns

A planet's towers shoot at any pirates fighting within 950 m of one, about 1,800 m from the surface, unless the planet is the pirates' own (MIL-25). They're the same guns as in a siege, below, without
the missiles. Pirates who are nobody in particular chase you, or a trader, straight into them. A named pirate stops outside, and leaves if you stay under the guns for 25 seconds.

## Sieges

Come within 4.3 km of a planet under siege and it's fought out in front of you (MIL-10). Up to 20 ships of each side are out at once, and more come as those are lost.
The planet's batteries come up out of the ground as it begins. The top left shows how many towers and batteries are down on the side under attack. J takes the side of whoever you've targeted, or open fire on the other.

| | Hull | Guns | Unsteered missiles |
|---|---|---|---|
| Tower | 2,000 | two turrets, 16 a shot, 950 m, turning 42° a second | every 7 to 12 s, at big ships within 2.6 km |
| Battery | 1,600 | none | every 6 to 10 s, at big ships within 1.5 km |

- **A small ship under 35% of its hull** goes for repairs and is back out in 12 to 20 seconds. Yours is mended 8% a second within 170 m of a big ship on your side, at
  under 30 m/s. It costs up to a fifth of the ship's price.
- **How long:** in test runs with you standing by, 2 to 4 minutes at a planet with six levels of stations, longer at stronger ones.
- **Leave** and the simulation carries on from what's still standing.

The numbers are in `T` at the top of `scripts/sieges.gd`.

## Your own fleet

Up to four ships, yours included (MIL-32), bought at a yard with "Add to fleet". The top left shows each one's hull and the stance.

- **Q** changes the stance. Defensive: they fight whoever attacks you or them. Aggressive: also pirates and enemy factions' warships within 2.2 km.
- **E** with a ship targeted sends them all after it, and again breaks off. They give up on one more than 5 km away.
- **B** undocks the ships in your bays, and those of your fleet's other big ships, or calls them back to dock. Out, they do as the rest of the fleet does. Docked, they're
  mended, 4% of their hull a second.
- They fly behind you in pairs, to either side, along the way you've come: they turn where you turned, and wait when you stop. A ship slower than yours falls behind, and the top left says how far past 1.5 km.
- They come after you down a hop lane, each when it gets there. Through a Lattice gate and on landing they're with you however far behind they were (for now). On the Lattice they follow in a line, and
  they're mended in port.

The numbers are at the top of `scripts/wing.gd`.

## Tournaments

Page 6 of a planet's port (CHR-23). Three rounds of one team against another, in a ring of buoys 4.8 km across in the clearest part of the sector. Each team's combat power is
about 12, 24 and 45. You're given a ship, the better the more you've destroyed ("Combat experience", on your page). Win all three for the prize. If your ship is destroyed you
watch the rest of the round (Tab or a click for another of your team), and go on if your team wins. Stay out of the ring for 10 seconds and you're out.

`tests/tournament.gd` fights rounds with the computer flying everyone, and with `--all` says who won: a quick way to see what a change to combat does to each ship. The numbers are at
the top of `scripts/tournament.gd`. `tests/strength.gd` checks that ships are worth about their combat power against each other: a gunboat beats two fighters, and a warship is
close to three gunboats.

## Losing the ship

The ship goes up and the view goes to an escape pod (CHR-15), steered like a missile: W boosts, S slows and turns tighter, A and D dodge. It does
140 m/s, faster than any ship and slower than a missile, and has 60 hull. The nearest planet that will take you in is marked in green. Fly down
to its surface and you're down, with a plain ship waiting, or the next of your own fleet if you have one. Gates, stations and planets that are against you turn the pod away, and rocks
hurt it. If it's destroyed you go back to your last landing (CHR-18).

## Test ships (demo keys)

| Key | Ship | Behaviour |
|---|---|---|
| **P** | Target drone | Released ahead at 75% of freighter speed on a random straight line. No weapons. |
| **O** | Hostile freighter | Holds a standoff and circles. Fires one missile 10–20 s after appearing, and one blocker at the first missile you send at it. No guns. |
| **I** | Hostile fighter | Makes attack runs, goes by and comes round again. |

NPCs are deliberately beatable. Their aim wanders a few degrees off, they react late,
and enemy missiles guess: how far each one leads its target changes as it flies, and at some point on the last stretch, 60 to 240 m
out, it stops turning. A scout that breaks late is hit about one time in ten, one flying straight one in three, and a freighter nearly
always. They're drawn a little over twice their size, so they can be seen coming. Later, some NPCs will be
better or worse at particular jobs, and the same goes for hired crew.

When an enemy missile is inbound, the HUD flashes **MISSILE INBOUND** with the range
and marks the missile, so there's time to get to the turret.

## Sensors and targeting

Ships exist whether or not they're drawn. Only those within **sensor range** (4 km)
are shown on the radar and targetable. Test ships stay in play beyond it.

| Key | Does |
|---|---|
| **Tab** | the ship under the reticle or close to it, whose name shows beside it, or else the planet, station or gate there. With nothing there, the ship or place nearest the reticle, or the next nearest if that's the target already. Only ships in combat, and never the next one if it's docked. |
| **R** | in combat, the nearest enemy; otherwise the nearest ship. Press again for the second nearest, so repeated presses flip between the two closest. |

Combat means a hostile ship on sensors or an enemy missile in flight. The target gets
corner brackets in the view (an edge arrow when it's off screen) and an info panel:
name, class, stance, range, speed, closing speed, hull, and for a character whether they're aboard or it's an escort, their role, faction, where they're
bound, cargo and fleet. The target is dropped when it
leaves sensor range or is destroyed, and when the player enters the Lattice or a hop
lane or switches ship.

This is deliberately close to Escape Velocity.

## HUD

- **Speed meter (left):** speed as a share of top speed. Engine glow follows it:
  dark when stopped, brightest at full speed.
- **Status bars (bottom):** hull; missile ready or reloading, or boost and fuse while
  flying one; blocker; laser heat.
- **Radar (top right):** a top-down view of sensor range with the ship's heading
  always up, like a navigation map. Hostiles are red, other pirates orange, test drones amber, everyone
  else grey-green. Missiles show as dots, yours blue and enemies' red. The target is
  bracketed.
- **Target panel (beside the radar):** see above.
- **Hostile ships** on sensors are marked with range and a health bar.

- **What a key would do right now** shows above the bars: Z to land, J to join a side, F to follow, C to dock to the road. All the keys are on a page
  of their own (F1).

More will be added to the HUD. It isn't meant to be balanced yet.

## Sound

Fights are heard from the camera, and fade with distance; the player's own ship is heard from inside (SND-1 to SND-4). A missile fired at the player sets off
a quick two-toned alarm, then beeps that come closer together as it does. A hostile ship on the sensors gets two slow falling tones. Levels and
distances are in `scripts/sounds.gd`.

## Not decided yet

- Whether you can shoot down your own missile's blockers (you can't at the moment),
  and whether blockers hurt ships (they don't).
- Whether a missile blast hurts the player, knocks down missiles or clears blockers
  (it doesn't yet), and whether the fuse running out should detonate it too (it
  fizzles).
- Whether the radar should show height (it's flat for now) and gates. It shows planets and moons as discs of their own size, docks and service stations as small green squares, large ships (the
  ones that dock in the large slots) as bars along their heading, and small ships as dots. A ship in dock isn't shown, unless it's the target or after the player.
- Whether the target should feed the weapons, e.g. a missile reticle or a lead
  indicator.
- Whether sensor range varies by ship class.
