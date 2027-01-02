# World and travel: design of record

*Written 2026-09-24 from the travel prototype this repo was rebuilt from. This
describes how the world is laid out and how moving through it works and feels.
Numbers are listed at the end as current tuning; they are not the design.*

## Open space

### Sectors

The map is the simulation's (`LatticeSim.map()`, ARC-10): sectors, planets, moons, roads and hop lanes, 10 × 15 sectors
with about 120 planets. It is a grid of **sectors**, each a hexagonal prism much wider than it is tall.
Planets, gates and ships all keep near the middle height (WLD-25).
The prisms tile the map with no gaps, so open space is one continuous volume the
player can fly anywhere in.

- There is a real **up and down**. Every ship shares one horizon, nothing rolls, and
  the top and bottom of a sector are limits you bounce off.
- Leaving the edge of the map bounces you back, as the top and bottom do.
- Sector walls show only as a faint grid when you are close, so the boundary can be
  read without cluttering the view.

### What is rendered

- **Your current sector** renders as it is.
- **Neighbouring sectors** show only their planets and moons. These are pushed further
  away along your line of sight and hazed (dimmed and
  cooled), so they read as distant. There's no push at that sector's border, and it eases in to
  2.5 times over the first 10 km out from it, so a planet is in its true place by the time you
  arrive, and never swells in a rush on the way or stops growing at the border.
- **Sectors two or more away** render nothing.
- Asteroid clusters and gates near you still show when they belong to the
  neighbouring sector, so a border never makes something beside you vanish.
- The world uses a **floating origin**: it is re-centred on the current sector as you
  cross borders, so positions stay precise anywhere on the map.

### Flying

- **Thrust with momentum.** W accelerates toward top speed, S brakes.
  With no input the ship keeps its speed. Sideways drift is damped, so turns
  stay controllable.
- **Braking stops at a standstill.** Letting go of S and pressing it again goes astern. W from
  astern goes straight through zero.
- **Acceleration is a share of top speed, and less the bigger the ship:** 45% a second for a shuttle
  down to 18% for the biggest freighter (`Hulls.ACCEL`).
- **A turn costs speed while it lasts,** up to a quarter in the hardest, and the engine brings it back when the ship
  straightens. The speed meter shows the lost part in amber, up to the speed it goes back to.
- **The mouse moves a reticle, and the ship turns toward it** at its own turn rate, which is higher the slower it goes: 1.6 times as fast
  at a standstill, 0.8 at top speed (`Hulls.agility`). Easing off is how to turn tight.
  The reticle can lead the ship only so far: it gets stiffer towards that limit. It eases to where the
  mouse puts it, most of the way in a sixth of a second (`SpaceFlight.AIM_EASE`).
- **V held turns the mouse to looking around:** the view swings round the ship, which flies on as it was. Let go, it comes back.
  In a ship with no turret, G does the same without holding anything, until T. In open space the view goes to 80° up or down, and Tab targets what's in the middle of it.
- **The camera sits higher behind a long ship** and looks down over it: from 6° for a small one to 17° from about 90 m (`Hulls`).
- **There is a climb/dive limit.** Near it the camera stops following fully, so you
  can see the ship pitched toward the limit. A pitch gauge on the HUD shows how close
  you are.
- **Hitting anything bounces you back a little and cuts your speed**: walls,
  planets, asteroids, map limits. Holding W accelerates back up.
- There are no speed-streak effects in open space. You sense motion from the things
  around you: asteroids, planets and other ships.

### Ship classes

The thirteen of MIL-30, by what they do:

- **Shuttles** are where everyone starts: small, and quick enough.
- **Scouts** are the fastest, about twice a freighter's speed.
- **Fighters and gunboats** turn the fastest, and are quicker than cargo ships.
- **Haulers and freighters** are heavy and big, 70 to 160 m long. Freighters are slow and have a Lattice Drive, haulers are faster and have more room and weapons.
- **Warships and capital ships** are 110 and 230 m long, with small craft in their bays.

A ship either has a **Lattice Drive**, which opens the Lattice, or doesn't (MIL-30). `COMBAT.md` has their weapons.

The Lattice is sized around the freighter: its lanes, tunnel and gate frames scale with
the first freighter's model (`Galaxy.ROAD_SCALE`), so a
freighter fits a gate frame with room to spare in its lane. Bigger ones are much longer and a little wider.

The intended feel: crossing between sectors in a gunboat is inconvenient, and in a
freighter it is painful. But a freighter in the Lattice covers the map far faster
than a gunboat can in open space. There is time on the Lattice, docked, to talk to
other ships or look at the map. Getting a Lattice Drive is the moment the universe
opens up.

### Systems

A **system** is a group of planets in one sector: one to four planets. About a
quarter of planets have one to three moons. Most systems sit a few kilometres from a
Lattice interchange; about half are off the network, reachable only by a long flight.

The simulation is flat, and its planets are points, some closer together than a planet is
wide. So the game gives each a size and pushes a system's planets apart, moons ring their
planet, and a gate stands at least 2.6 km from its planet's surface.

### Service stations

A few **service stations** sit in open space beside Lattice interchanges, off to the
side of the gates' runs of frames, so a ship coming off the network can put in to
refuel without a detour to a planet. They are solid, like planets. Each shows on the
HUD with its name and distance.

### Landing

**Every ship lands by docking** at one of the planet's docking stations (MIL-25), 240 m over the surface (200 m for a moon). They're the simulation's
outer defences (PRD-21): 2 to 4 round a planet, 1 to 3 round a moon, more where those are stronger. Each is two columns with a turning turret at
both ends, joined by two bridges. More turrets hang on their own much farther out, small balls well apart, two towers in all for each level of stations. The guns fire only in a siege
(`COMBAT.md`), when towers can be destroyed. A wreck stays until the planet repairs it. The stations are solid, and stop shots.

- **The bay** between the columns takes four large ships, two over two: warships, capital ships, and haulers and freighters, heavy or not.
- **The side bridges** take four small ships each, two over and two under: shuttles, scouts, fighters and gunboats.
- **Come into a free slot at under 10 m/s** and "Z - Land" shows at the bottom of the screen. Otherwise nothing does. Pressing Z anyway says why it can't be done.
- **Height hardly matters for a small ship.** Up to 95 m over or under a side bridge is near enough. It moves over its slot, then down or up into it, and
  takes the free slot beside it if the nearest is taken.
- **Others come and go all the time.** They line up in front, go in nose first, and back out. With no slot free they try another station or wait. Whoever
  has been docked longest then goes down to the ground.
- **Drones** fly between the ground and the stations. They can't be targeted.

A ship still slows close to the ground: from 100 m up (62 m for a moon) it can only sink so fast, full speed at the edge, nothing just off the
surface. Flying along or away isn't slowed. Only an escape pod sets down there. A **service station** has a zone 250 m from its hull, and Z works in it at under 10 m/s.

**Z opens the menu at once,** while the ship eases into the middle of its slot behind it. When it has come to rest
the game pauses, and the simulation's clock with it (WLD-15). Nothing can hurt the ship from the moment Z is pressed. The menu says who
holds the place, how many live there and how orderly it is:

- **Port (1):** who holds the place, and **refuel (F)**, which buys Lattice fuel at the local price. Landing repairs the ship for nothing.
- **Market (2):** what each good costs and sells for here, and the best place known to sell it, with how old that news is.
- **Shipyard (3):** the ships this yard has just now, and whose they are: some of its own culture's, some of the Trade Authority's, and near another culture a few of theirs. The old ship is
  traded in. A testing button shows every ship there is.
- **Jobs (4):** work to be had here, what it pays, whether it takes a Lattice Drive, how long your ship needs and how long you'd have. A job you'd have to hurry for is marked as a rush. One job at a time.
- **Back to the ship (Enter)** leaves it where it stopped, facing the same way, at rest.

A service station only sells fuel. The job in hand shows on the character page (U), on the map and as a yellow marker, with the Lattice exit to
take for it.

### Hop lanes

**One-way lanes between planets**, usable by any ship. Enter through the violet
gate beside one planet and you are carried to the next at high speed, then released
near it at a normal flying speed.

- They join a group's planets in a chain, and a Lattice gate with each planet it serves (WLD-9: the simulation's
  boost lanes), one lane each way, with a stretch of open space at both ends. One too short for that isn't built.
  Moons are close enough to fly to.
- A planet off the Lattice can have a pair too, from near the edge of its sector on the side of the nearest system with a gate (WLD-26). That end is named for the system: "Vega side".
- Not everywhere that could have a lane has one: six places in ten in systems on the Lattice, four in ten off it.
- The two directions run one straight over the other, 260 m apart. If one is there, so is the other.
- **Raiders at a Lattice gate switch its lanes off** (WLD-9). They look dark and can't be entered, so the stretch has to be flown. With the raiders gone they light again.
- Faint frames go by along the lane while you ride it. The camera stays behind the ship, whatever the mouse does; holding V still looks around.
- Hop lanes are what make a system a place with a local objective: getting from one
  planet to the next doesn't cost a long flight.

### Asteroids

Asteroids come in **clusters**, not an even scatter: belts around some planets, and
clumps elsewhere, dense in the middle and thinning out. Every system has some, and about half of all sectors.
They keep 800 m from planets, so the docks are clear. Each rock slowly orbits the
centre of its cluster and tumbles. Most drift at a few metres a second, one in twenty at 35 to 95 m/s,
and now and then a stray comes through a cluster near you, faster still at times. They are
solid, and they're a hazard:

- Hitting one bounces the ship like any other obstacle and **damages the hull** in
  proportion to how fast it hit. Gentle bumps do nothing. NPC ships bounce off them
  too, and combat ships take the same damage.
- One that runs into you does a little damage, more the faster and bigger it is, and
  knocks the ship aside.
- **Enough fire breaks one up** into two to four smaller ones that fly apart, and each of
  those in turn, down to dust. The smallest, 7.5 m and under, leave a little **scrap**, about 50 credits' worth, sold where you next land. None is under 4.5 m.
- They **block weapon fire**: rounds, missiles and lasers stop at the first asteroid
  in their way (and at planets, moons and stations).

## The Lattice

### What it is

The Lattice is a **wormhole highway network** that exists as its **own place**: a
scaled-down replica of the map (currently about 1/9). It is directionally accurate. Each
road runs the same way as the sectors it connects, so heading east on the Lattice
takes you east across the map.

You can't see the Lattice from open space. Only its **gates** exist in both places.
A gate sits in open space at the true position of its counterpart in the Lattice.
Your position and heading relative to the gate carry across, so going in or out is
continuous.

### Inside

- **A box-section tunnel** that opens up ahead of you into a throat and closes
  behind you. The throat is fairly close ahead; everything outside the tunnel is
  hidden.
- **Industrial, not colourful.** Steel plating with thin seams that glow faintly
  from the wormhole outside. Warm lamps set into the median every few dozen metres
  give most of the light, with a little haze down the tunnel.
- **Two carriageways side by side**, traffic on the right, two lanes each, and a
  median barrier. You can see the opposing traffic across the median but can't
  reach it.
- **No overhead signs.** They blocked the view, so navigation lives on the HUD
  instead. There's no radar on the Lattice, so its corner holds a **navigation panel**:
  the current sector and the road you're on drawn like a **subway line**. It shows
  the next few stops (exits, junctions, the end), each with its distance, and the ship
  between the last stop passed and the next. An exit is an amber dot and says "Exit"; a junction is a blue diamond with the other
  highway's number on a plate. Further stops fold into "+N more". It
  shows only the current route, so it stays the same size however big the network
  grows. The map (M) has the whole network. Within 1.5 km of a fork, **lane
  guidance** at the top of the screen shows which lanes lead where and which one
  you're in. Crossing into a new sector gets a short message.

### Two ways to travel

- **Free flight:** the same controls as open space, inside the tunnel. You're held to
  your own side of the median, inside the walls, and under a ceiling. The ceiling is
  kept below the tunnel roof, so the camera always has room above the ship.
- **Docked:** press **C** to dock to the road. The ship eases onto it and cruises at a
  fixed fraction of top speed. A / D step one lane at a time, once there's room, and the mouse looks
  around the ship. Left alone for 4 seconds, the view goes back behind it. C again undocks.

### Lattice fuel

A ship's **Lattice Drive** burns **Lattice fuel** for every kilometre travelled on the
Lattice, docked or flying. Open space costs nothing.

- The fuel bar shows the share left and roughly how far it will go. Below a fifth
  of a tank the HUD warns you.
- An entrance won't take a ship with an empty tank.
- **Running dry drops the ship out of the Lattice** into open space at its mapped
  position (the map is 10 times the Lattice's size), with its heading and speed.
- Refuel by landing at a planet or a service station.

The full game's rules are in `docs/spec/design/world.md` (WLD-8, a proposed reserve for
limping home), `economy.md` (ECO-11, fuel prices) and `piracy.md` (PIR-2, pirates who
don't use the Lattice).

### The network's shape

The roads are the simulation's network (GEN-4), laid out by `RoadNet`: about five to nine highways, numbered from the longest.

- **One big loop goes round the map,** with dead ends and smaller loops off it.
- **Where three or more roads meet, the straightest two run through** as one highway, and the others end there. They meet at wide angles.
- **A road ends** either at a junction with another or in an **exit gate**, with an entrance beside it.
- **Only the road you're on exists around you.** Each is laid out in its own space, so none shows through another's walls.
- **Crowded stretches are longer than the map says.** Interchanges and junctions stand at least 1.8 km apart on the Lattice, so there's
  room for their ramps. Directions stay true, and leaving the Lattice still puts you where the map says.

### Junctions

Traffic keeps right, so nothing turns across the oncoming carriageway. Junctions are
made of **junction gates** (blue), which exist only on the Lattice. Go through one
and you come out of its pair on the other highway.

- **From the road that runs through:** keep right onto the junction off-ramp, the same way you
  take an exit. It ends in a junction gate, and you come out at the start of the other road.
- **From the road that ends:** the carriageway ends in two junction gates side by side. The
  left lane goes through the left gate and the right lane through the right
  one. Each gate takes you to the other road in that direction, where you come out on an
  on-ramp and merge from the right.
- **What tells a junction from an exit:** the lamps and the seams of the tunnel turn blue for 1.1 km either side of a junction, and stay
  as they are at an exit. Arrows on the road lead up to every fork, amber for an exit and blue for a junction. A junction gate has the
  highway's number and direction written across it.
- **A junction isn't at an exit.** It's 1.8 km along from the nearest one, and the map shows it there.
- You come out a little past the arrival gate, with a flash as the tunnel opens up
  again, so the camera isn't left behind the gate.

An at-grade junction cut across the oncoming carriageway and the median, and showed
each road through the other's walls. A continuous interchange (a trumpet with a
flyover) would work, but in a world drawn as one tunnel around your path, ramps would
visibly branch off through the walls. The gates are the simpler version, being tried
first.

The continuous interchange isn't ruled out. An earlier idea had different factions
building their highways with different technology; that's dropped, and human highway
technology is the same everywhere (WLD-20 in `docs/spec/design/world.md`).

### Getting on and off

- **Interchanges sit beside systems.** In open space each has **one exit and one entrance**
  (WLD-4), side by side, keeping right. Both directions of the road come out of the exit, which
  points at the planet that holds the gate. The entrance has two frames, one for each direction.
- **Docked:** keep to the right lane past an exit fork to take it. After merging, the
  ship eases toward the left lane so the next exit isn't taken by accident.
- **Free flight:** fly through an exit gate, or a junction gate to change highway.
- **Entering from open space:** fly through an entrance gate. It has two lead-up frames
  on the approach side to line you up.

### The map

**M** opens the map over the game, which goes on underneath, with the ship, the job, the factions by size and the latest planets to
change hands. Only sectors the player has been in, and those next to them, are on it; the rest is black, but for where a job goes (WLD-29). The mouse wheel (or + and -) zooms, dragging moves it, and F finds the ship. It shows more the closer it is:

1. **The whole map:** the Lattice, its junctions, and the sectors where people live, coloured by who holds them.
2. **Closer:** planets and moons. Pointing at one names it and says who holds it.
3. **Closer still:** planets' names, the Lattice's exits and entrances as one mark each, and hop paths.
4. **Closest:** every gate, Lattice and hop, facing the way it faces.

**L** shows or hides the sectors' names. A sector the job is about is always named, if it's on the map. The key at the bottom right explains the marks.

## Gates in open space

All gates are rectangular frames. The side ships go in by, or come out of, swirls faintly; the back is a blank dark plate:

- **Green:** Lattice entrance (needs a Lattice Drive)
- **Amber:** Lattice exit (you come out of these)
- **Violet:** hop lane

Entrances have two lead-up frames on the approach side. Exits have none.

**On the HUD, places are small signs:** a ringed circle for a planet, a dot-like one for a moon, a frame for a gate, a cross for a service station. A name
shows when the reticle is on it, when it's targeted, or for gates and stations within 1.5 km. The job's target is a big yellow diamond with
its name, always, and so is a hop lane that goes there.

## Traffic

**Most ships you see are characters of the simulation's,** going where it says (ARC-13): merchants, couriers, scouts, patrols, armies and
pirates. They dock at planets' stations and leave from them, fly through the gates' frames, streak along hop lanes, and drive the Lattice with everyone
else, joining and leaving by the ramps their trip takes. Ships carry their faction's colour as a stripe.
**Each fleet keeps to a line of its own,** up to 800 m to the side of the straight way, so
those bound the same way don't fly in one stream. Everyone goes round planets, moons and stations. **One ship leads and the rest string
out loosely behind it:** a merchant's freighters go first and their escorts follow, along the same way and no faster than they can fly (`scripts/wake.gd`). They close up to go
in line through a gate. The simulation's battles show as two fleets circling and firing, and a ship it loses blows up.

**The others are nobody in particular** (TRD-15): traders and patrols between nearby planets and gates, and pirates who come for the
player. They have no name of their own ("Varga I trader"), go when they're out of range, and losing them changes nothing. Firing on a
lawful one still upsets its faction. How often pirates come is set at the top of `scripts/ambient.gd`.

**Put the reticle on or near a ship and its name shows beside it; Tab targets it.** With nothing there, Tab takes the ship or place nearest the
reticle, or the next nearest if that's the target already. In open space it works on planets, moons, docking and service stations, Lattice gates and hop gates
too: the panel shows who they belong to, the governor and the faction. For planets it also shows wealth against other planets, defences, and what they export most. A character is aboard one ship of their fleet; the others show as
"Escort of" them. The target panel says who it is, what it's doing, where it's bound and what it carries. The last fleet you targeted stays marked on
the Lattice, with how far ahead it is and where it gets off, and is targeted again when you come out near it.

**Ships don't pass through each other.** Each ship has a collision capsule that
fits its hull. In open space, the player bounces off another ship exactly as off a
planet, and the other ship is knocked away and recovers its course. Other ships that
overlap each other are pushed apart. On the Lattice, docked traffic keeps to its lane
and slows behind whatever is ahead, the player included. A slower ship ahead of a
docked player in their lane moves over to a free lane, or speeds up if there isn't
one. A ship in the lane a docked player is moving or merging into pulls ahead or drops back to let them in. A free-flying player is
pushed out of traffic.

Ships appear within 6 km of the player and are drawn inside sensor range (4 km, see `COMBAT.md`), at most 60 at once.

## Following a ship

**F keeps station on a ship you're escorting:** one of the traders of an escort job, or any of the armada you're with. Target it, get within 800 m
behind it, going roughly its way, and "F - Follow" shows at the bottom. The ship keeps about the place you put it in, 70 to 380 m behind.

- **It flies like a person** (`scripts/trail.gd`): it has the same throttle and stick as you, looks at the other ship once or twice a second, and lets
  itself drift. It goes round rocks and planets and makes room for others.
- **W, S or a real push of the mouse takes the helm back,** and so does F. At the turret or guiding a missile it goes on by itself.
- If the ship is lost it picks another of theirs. Once they're all in, it stops.

## Your own pages

**U shows the character, H the ship, F1 the keys.** They work in flight, with the game going on behind them, and in port. Esc or the same key closes them. K is the radio (SND-6), a small panel that leaves the rest in view.

- **Character:** money, bounties owed, jobs done, reputation, where you stand with those who know you, and the job in hand in full.
- **Ship:** a model of it, its condition, handling, weapons, fuel, hold and worth.
- **How a job went** stays on the screen for 12 seconds, whatever else is being said, and on the character page until the next one.
- **The flying screen** says something about the job only when it needs doing now: dock here, time nearly up, or you've fallen behind your army.

## Current tuning

Snapshot at the rebuild. All of this is expected to move.

Speeds and times here are the game's own. It runs at 1.5 times real speed (`Galaxy.GAME_SPEED`), so on screen a freighter does 65 m/s and
a day takes 40 seconds. The speeds the HUD shows are the ones you see.

| | Value |
|---|---|
| Sector | hex, 8 km circumradius, 2.4 km tall; 10×15 map |
| Top speed | from a heavy freighter's 35 to an advanced scout's 92 m/s; all thirteen in `COMBAT.md` (the simulation's) |
| Docked speed | 80% of the ship's top speed |
| Lattice scale | 0.1125 of the map |
| Length | from a shuttle's 12 m to a capital ship's 230 m |
| Lattice lane | 37.5 m (2 per carriageway, 10 m median) |
| Lattice tunnel | 360 m wide, 80 m tall; free-flight ceiling 60 m |
| Gate frame | Lattice 75 × 50 m, hop lane 150 × 100 m |
| Interchanges and junctions | at least 1.8 km apart along a road; ramps 400 m; bends of 1.2 km radius |
| A road's end at a junction | the tunnel closes 150 m past it |
| Gate frame runs (open space) | 2 lead-up frames before an entrance, 200 m apart (hop 260 m); none after an exit |
| Lattice traffic spacing | follows from 80 m, never closer than 20 m (end to end) |
| Hop lane | up to 600 m/s |
| Neighbour planet push-out | 1 at the border, easing to 2.5 from 10 km out |
| Planets, moons | radius 110 to 230 m (180 at most with moons); moons 40 to 80 m |
| Acceleration, share of top speed a second | shuttle 45%, scout 35%, fighter 34%, gunboat 27%, freighter 22%, heavy freighter and capital ship 18%; brakes 1.8 times as hard |
| Speed lost in the hardest turn | 25% |
| Turn rate, against each hull's own | 1.6 times at a standstill, 0.8 at top speed |
| Asteroid drift | 1–35 m/s, most near 8; one in twenty 35–95; strays 25–190 (`loose_rocks.gd`) |
| Asteroid toughness | 3 damage per metre of its radius |
| Asteroid impact damage | 1 hull per m/s of speed into the rock, above 3 m/s |
| Lattice fuel | tank 100, burning 7 per km on the Lattice: about 14 km a tank (a world has roughly 75 to 110 km of road) |
| Slowdown near the ground | from 100 m above a planet's surface, 62 m above a moon's (the distance shown is to the surface) |
| Docking stations | 240 m above a planet's surface, 200 m above a moon's; about 400 m across and 230 m tall; docking under 10 m/s |
| Moons | a quarter of planets, one to three each |

## Known rough edges

- A junction jump is a cut: the tunnel restarts from its throat on the other road.
- The world is always the same one (`Galaxy.WORLD_SEED`). There are no authored places yet.
- Hull damage to a ship is forgotten once it's out of sight.
- While landed the whole game pauses. That's intended (WLD-15 in
  `docs/spec/design/world.md`), and so is landing as a way out of a fight. The planned
  version adds landing permission with a wait that depends on standing (WLD-14).
