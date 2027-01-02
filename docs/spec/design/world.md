# World and travel (WLD)

The map, how ships move across it, who may use the Lattice, and the static geography
(cultures and regions) that politics moves across. The prototype's travel feel is
recorded in `docs/WORLD_AND_TRAVEL.md`; this file holds the rules the full game adds.

## The map

### WLD-1 The Lattice is built infrastructure `v1`

The Lattice exists and nobody questions why. It's built (roadway, lamps, docking, a
trucker's-highway feel), not a natural wormhole. Every planet wants to be on it, because
being cut off from interstellar travel and commerce is ruinous, and it sustains itself
on that incentive.

*See:* REJ-1.

### WLD-2 No combat on the Lattice or hop lanes `v1`

Nothing can attack anything on the Lattice or on a hop lane. All fighting happens in
open space.

*Why:* the Lattice is the safe road; danger lives off it.

### WLD-3 Map and scale `v1`

The map is a grid of hexagonal sectors (`docs/WORLD_AND_TRAVEL.md`). The first full
world is **10×15 sectors (150) with about 120 planets** *(2026-12-26; was 100)*, to be judged by feel; the
prototype's 4×4 map is far too small. Development worlds can be smaller (sim/worldgen
GEN-1), but tuning is judged at full v1 scale.

*(2026-12-30, the human's: built)* **A sector is about 14 km across, 20% less than it was, and the Lattice is 10% shorter,** since the
way to a neighbouring system took too long and most of the outside of a sector was empty. The Lattice shrinks less so that open space
gains on it, and it's still much the faster way. Planets, stations and rocks are as far apart within a system as they were, and ships fly at the speeds
they did. How far armies, spies, pirates and governors look is counted in days, and those were shortened to match, so they reach the same planets.

*See:* OPN-20 (how large the real map gets).

### WLD-4 Systems, groups and gates that serve places `v1`

A **system** is one to four planets in a sector, and two in three have only one *(2026-12-26, the human's: fewer systems
with several planets, so that more sectors have somebody in them)*; about a quarter of planets have one to
three moons. **A system has no more than five planets and moons in all** (`gen.max_bodies`) *(2027-01-01, the human's, on one with nine: "an overwhelming mess. The generator needs to also limit
the number of habitable entities")*: a planet has fewer moons where there isn't room. The world has as many as before, in more systems. Each **group** of nearby planets (a planet with its moons, or a cluster in
a system) has **one Lattice entrance and one exit**, beside it or a short hop-lane trip
away. The exit's boost (WLD-9) is aimed at the group it serves. *(proposed, escape
round)* The gates sit a varying stretch of open space from the holder, so every ship
using them crosses a lane where raiders can lie in wait. *(boost lane round)* Farther
out, with boost lanes to cross it (WLD-9).

### WLD-5 The gate holder is fixed and is the prize `v1`

Each group's gates are held by its **most prosperous planet or moon, chosen at world
build and never changed**. Conquest changes who governs the holder, not which planet
holds. The holder controls every other planet's way on and off the Lattice there, pays
the gate-holding tier of dues (ECO-10), and is usually the most heavily guarded planet
of its group.

### WLD-6 Fringe worlds `v1`

Some planets are off the network, reachable only by open space or hop lanes. They're at
a disadvantage, softened by natural resources in high demand (legal or contraband) or by
being pirate systems. The fringe is where lasting piracy lives (PIR-2).

*(2026-12-26, the human's: "there's basically no inhabited systems that aren't on the lattice … we need this")* **About half
of all systems are off the Lattice,** all over the map and not only at its edge, most of them a single planet. The Lattice
links the bigger ones. Apart from the enclaves and the remote planets (WLD-23, WLD-24) they belong to factions like any other.
This is what ships without a Lattice Drive are for (TRD-18). They're poorer and less happy than planets on the Lattice, but
their people stay.

### WLD-7 Service and faction stations `v1`

Service stations sit beside some interchanges and sell fuel (ECO-11). *(2026-12-28, the human's)* **Every rest stop has one:** an exit and an
entrance in a sector where nobody lives, one at least on every stretch of two or more such sectors (GEN-4). It's run by whoever holds the nearest
gate, at their price. Only the player gets on or off there; nobody in the simulation has business at one. *(later)* Faction
stations in large empty stretches of a faction's region, owned by the faction.

## Travel

### WLD-8 The Lattice Drive and Lattice fuel `v1`

Entering the Lattice takes a ship fitted with a **Lattice Drive**, which burns Lattice
fuel per distance travelled on the Lattice. Open space costs no Lattice fuel. Ships
refuel only at planets and stations. Running dry drops the ship out of the Lattice into
open space at its mapped position, with its heading and speed. *(proposed)* A small
reserve lets a ship limp rather than sit dead.

*See:* ECO-11 (fuel price), ECO-12 (tank size is a fitting choice).

### WLD-9 Exits give a boost `v1` `rendered`

Leaving by an exit ramp sends the ship out through the gate's frames with a speed boost
aimed at the destination the ramp was built to serve. The direction is fixed by the
ramp. This is what makes exits the normal way off the network.

*(2026-12-25)* **On screen there's one kind of lane, the hop lane,** whether it joins two planets or a planet and
its gate: the player sees no difference between them, so they carry one name. "Boost lane" below is the simulation's
word for one that ends at a gate, which is the kind an ambush can switch off.

*(proposed, boost lane round)* **Boost lanes, and the ambush that switches them off.**
- **A boost lane** runs each way between a gate and each planet it serves: a portal that
  throws a ship at high speed along most of the stretch, as the prototype's hop lanes do.
  A ship riding one is too fast to target, so nothing can attack it (as WLD-2).
- **A gap at each end.** The boost starts and stops a real stretch of open space short of
  the planet and of the gate (`travel.boost_gap`), flown at the ship's own speed, where it
  can be met like anywhere else. A lane too short for both gaps is all open space. The
  human: "I don't want any trip to be completely free of risk."
- **No static defences.** An armed ship holding station at the gate switches the lanes
  off just by being there, so an ambusher's first move is to go up to the gate. The
  Lattice gate itself stays open: reinforcements and other traffic still pass.
- **A dark lane is flown at a ship's own speed,** in open space, where the ambusher
  waits. A big freighter takes over a day; a merchant who meets the ambusher fights if it
  judges its defences good enough, else runs. Pirates disable what they can. The ambusher
  is manufacturing the sitting ducks it hunts, with limited time before it has to run.
- **It's dark for the player too** *(2026-12-30, confirmed by the human)*. On screen the gate's hop lanes go visibly dark, both ways: no swirl, the frames barely lit, and
  marked as dark in the view, on the map and to whoever points at one. Flying into one does nothing but say why. The player flies the stretch, and drives the raiders
  off if they can: once none holds station there, the lanes light again. Someone already riding when they go dark is carried through. Not every gate has a hop lane on screen (one
  too short isn't built), and lanes between two planets are never dark.
- **Switching the lanes off is hostile to the planet.** After a while its holder sends a
  patrol to clear the gate: a short security mission, the kind for a character early on
  the warrior path. A raider the patrol drives off gives up the ambush and makes for
  home, so beating it relights the gate even when it gets away.
- *(proposed, alarm round)* **The patrol is paid a flat fee to reopen the gate,** not by
  the day: the job ends the moment the gate is lit, and the patrol is paid if it's lit
  when it gets home. A near gate is a short job, so the fee is good pay for the time. The
  human: "that's sorta silly for this scenario since it has an exact goal of 'reopen the
  gate' and is less than a day's travel away in a lot of scenarios", and "as I think this
  is much more urgent for the planet, so maybe a flat 500 to reopen the gate would make
  sense?" The planet hears at once that its gate is dark and posts the job; if no one
  takes it in two days, it sends one of its own commanders. A patrol is its employer's
  while on the job, so the raider is hostile to it (MIL-13). The human: "The planet is
  notified right away, posts a missions, and automatically sends someone after 2 days."
- *Why:* gates sit far enough from their planets for an ambush to matter (WLD-4), but the
  player should still cross the world with relative ease. Lit lanes make the stretch quick
  and safe; danger is something a raider sets up, visibly, and a patrol can answer. The
  human: "These speed up gates can be taken over by pirates or enemy armies, this would be
  part of the act of setting up the ambush."

### WLD-10 Bailing out `v1`

The player can leave the Lattice into open space at any point, at its mapped position,
with its current heading and speed and no boost. Knowing when it pays (a station with no
exit of its own, sneaking round an exit with security scans) is earned map knowledge.
**NPCs never bail out** except when out of fuel; armies never do (MIL-8). Destinations
nobody built a ramp for (new outposts, pirate havens) are reached by bailing out or
flying.

### WLD-11 Hop lanes are open to everyone `v1`

Hop lanes are open to any ship, pirates included, so a slow freighter isn't punished for
visiting planets far from a system's exit. *(2026-12-30)* Not everywhere has one (WLD-26). Combat abuse near them is not a concern for
now. *(2026-12-30: built)* That goes for the lanes between a gate and its planets too: whoever can't pass the gate can still ride those.

## Access

### WLD-12 Gates have two keys `v1`

A ship passes a gate only if both the **Trade Authority** and the **holding planet's
faction** allow it.

- **The Authority** decides who may be on the network at all. It admits anyone whose
  standing with it is at least neutral, and refuses known (full) pirates at every
  on-ramp (PIR-11). *(open)* Whether the bar is neutral or positive (OPN-21).
- **The faction** controls the gates its planets hold. A ship needs neutral or better
  standing with the faction (its root, REL-5). Members of a faction at war with it are
  refused (DIP-6).
- *(proposed)* A pirate planet's gates are shut with the Authority's key.
- *(proposed)* A **blockaded** gate is shut to everyone but the faction that captured it
  (MIL-17).
- *(open)* Whether junction gates, which no planet holds, have only the Authority's key
  (OPN-22).

A refused player always has a legible reason, and can still bail out before the gate
and fly in, without the boost.

### WLD-13 What the two keys produce `v1`

- **Enemy forces can't exit in hostile territory.** They leave the Lattice at the
  nearest exit to their target that will let them out and cross the rest in open space,
  slowly and visibly. That's the defender's home-field advantage.
- **Fronts advance gate by gate.** Taking a holder planet flips its gates and gives the
  attacker a new exit one step deeper.
- **A pirate-held interchange is dead in both directions:** pirates can't board, and
  nobody else can exit there.
- *(proposed)* **A captured gate is a forward exit** for the captor's armies, one step
  past the defender's home-field advantage (MIL-17).
- *(proposed)* Neutral planets decide whether to let a passing army out, possibly for a
  price.

### WLD-14 Landing permission `v1`

Landing takes the planet's permission, as in Escape Velocity. Neutral or better standing
with the planet (its governor, REL-5) gets permission; below that it's refused.
Permission takes a real wait, shorter with better standing and reputation, with a
different message at each level. Landing is a safety net: the clock stops while the
player is landed (WLD-15), so a ship that gets permission can land its way out of
trouble. The wait is where the tension comes from.

## Time

### WLD-15 The clock `v1`

Game time runs at **40 real seconds per in-game day** (a value to tune). *(A minute felt slow, and 30 was tried on 2026-12-24.)*
The pace of the whole game is one number: flight, weapons and the calendar speed up together, so the balance stays. **The
clock stops while the player is landed**, so they can plan and shop without pressure. It runs on until the ship has come to rest.
*(proposed, 2026-12-25)* **The one exception is standing by:** a player with an army in port, or on guard there, can let the days go by, up to a
week at a time. It stops the moment the army moves, the job ends or an alarm goes.

*See:* TIM-1; NET-8 for a world with more than one player in it, where the clock doesn't stop for one.

## Cultures and regions

### WLD-16 Cultures are regional and static `v1`

A **culture** is a region of the map. It stays where it is whoever holds the planets.
Factions are political and move; cultures don't. ~~At the start, cultures and factions
roughly line up, and a large faction may hold several.~~

~~*(proposed, enclave round: built)* There are five. Where two regions meet, some systems hold planets of both
(`gen.mixed_share`).~~

*(culture round, 2026-12-31, the human's: built)* **There are three, and they start apart.** The human: "there will be 2 factions for each culture and at the game start a strong
divide between cultures so factions won't have multiple cultures, again at the start". No system holds planets of two, and no faction starts with planets of two. What politics does to that
afterwards is WLD-19. They are the Smaxians, the Traxians and the Flaxians, each with ships of its own (MIL-34). *(The assistant's, until the human says)* Which part of the map is whose: the
simulation's first culture is Smaxian, the second Traxian, the third Flaxian.

**The common region** is the fourth: the Trade Authority's core and the gaps between the cultures (WLD-27). Whoever lives there has no culture of the three, and what's built and sold
there is the Authority's own, which everyone flies (WLD-17).

### WLD-17 Culture decides hardware availability `v1`

Each culture has its own flavour of ships and weapons. Any market has a chance of
stocking another culture's hardware, falling off with distance from that culture's
region out to about two or three sectors. Availability is **geographic, not political**:
owning a planet doesn't spread its culture's gear to the rest of your faction. Conquest
across a cultural border gains access to that culture's gear through those planets,
which is a conquest incentive alongside wealth.

*(2026-12-31: built, for ships)* The human: "not all ships should be available everywhere. The shipyard should have only some available, more likely to be their own culture, pretty likely to
have some CTA ships, on the borders some decent chance to have ships of a different culture."

- **A yard has some of the ships there are,** each by a chance of its own that goes by whose it is and where the planet is, not whose the planet is: six in ten for its own culture's
  (`ship.stock_own`; the Authority's, in the core and the gaps), a little under half for the Authority's among the cultures (`ship.stock_common`), and about a third for another culture's
  right by its region (`ship.stock_border`), down to nothing three sectors farther off (`ship.border_reach`). *(The numbers are the assistant's.)*
- **With gaps between the cultures (WLD-27), the border is mostly the core and the gaps.** Over eight worlds every planet there is near a culture or two, and has about four of their ships at a
  time. On a culture's own planets it's the odd one, and none deep inside.
- *(2026-12-31, later the same day: replaced by WLD-28)* **The chance now goes by who a planet's people are,** not by how far off another culture's region is: a culture's ship at
  `ship.stock_own` times that culture's share of them, and the Authority's from `ship.stock_common` where none are its own up to `ship.stock_own` where all are. Deep in a culture's space
  that's what it was. At its edge the planet's own are a little rarer and a neighbour's turn up, and in the band along a border each side's are about as likely as the other's. Against
  the two bullets above: right by a border a neighbour's ship is about half as likely as it was (0.6 × its share, against a flat 0.35), and the planet's own somewhat less likely.
- **It changes:** each ship is there or not for 20 days (`ship.stock_days`), and each changes on a day of its own, so a yard never turns over all at once.
- **The same for everyone (MIL-4).** The world's characters buy from the same stock as the player. Someone after a kind of ship takes their planet's culture's own if it's there, else the
  Authority's, else a neighbour's; if there's none they do without, and look again next time.
- **A shuttle can always be had,** and so can the ship a ruined character starts again with (CHR-16).
- Pirate fleets made up by a haven (PIR-17, PIR-18), and the ships people have when the world begins, aren't bought, and don't go by stock.
- **For testing,** a button in the shipyard shows every ship there is. They still cost what they cost.
- A world without the layout (WLD-27) has everything everywhere, as before: these are `v1.toml`'s numbers, and the defaults are 1, 1 and 0.
- **Parts are in stock the same way** (MIL-37): by whose they are, with the same chances and the same 20 days.

*See:* PRD-14 (specific equipment is stocked by chance, outside the supply chain).

### WLD-18 Every character has a culture `v1`

Governors, commanders, merchants and the player each have a culture. Planets acquire
commanders of their own culture more easily, and commanders recruit ships of their own
culture more easily; the player is subject to the same effects.

### WLD-19 Culture carries loyalty `v1`

A planet is less likely to defect when more planets of its own culture are in the same
faction. *(proposed)* A commander's culture does the same for the commander.

*Consequences:* a multicultural faction has the broadest arsenal and the weakest
cohesion, so crossing a cultural border is a real decision and works against snowballing.
Faction lines drift from culture lines over time, and the mismatches are where defection
is likeliest. A faction's fleets take on its cultural makeup.

*See:* FAC-11 (how loyalty is modelled).

### WLD-20 Human Lattice technology is uniform `v1`

The Lattice is built the same way across all human factions and cultures. Variety
between regions comes from culture's ships and weapons.

*See:* REJ-5.

### WLD-21 The danger gradient emerges `v1`

Nobody authors where danger is. Near the Lattice, lawful forces arrive fast and pirates
are slow (PIR-2), so the civilised region rarely has pirates. The fringe is pirate-heavy,
less lawful and more dangerous. The player can read the gradient before entering it.

*See:* CHK-4.

### WLD-23 Pirate enclaves `v1` `proposed`

*(enclave round: built 2026-12-22)* The human: "I would like to have a few 'pirate enclaves', which are groups
of 2 to 5 pirate [planets] that are at the fringe and separated by a blank sector from any other planets."

- **A few enclaves,** each 2 to 5 pirate planets at the map's edge, with every sector around them empty.
- **Beside each, a lode:** 1 to 4 planets just past the empty ring, on the lawful side and in a faction. They're
  the only ones that mine that enclave's luxury, a different one for each. "Pirates would set up near a valuable
  and hard to defend resource of high value", and it makes up to the faction for its neighbours. *(pirate fleet round)*
  It comes out of the ground finished, with nothing to bring in, and is worth twice another luxury (PRD-19): rare, dear
  and dangerous to fetch.
- *(2026-12-30, the human's: built)* **The Lattice keeps well away from a lode:** no gate and no road within two sectors of one (`gen.lode_clear`), unless there's no other way round. The systems
  that near it are off the network, in place of others farther away. It takes one to two weeks in open space to fetch its luxury whatever you fly, so a Lattice Drive is of little
  use there and a hauler's bigger hold is. *Why:* lodes were off the network before, but with a gate in the next sector, and three quarters of what they dug up left in ships with a Lattice Drive.
- **An enclave feeds itself:** its planets make food, water and oxygen besides contraband.
- *(culture round, 2026-12-31: built)* **With the culture layout (WLD-27) the two come apart.** Each culture has one lode, at its outer edge, and a different luxury from the others'. One blank
  sector from it, on the map's edge, are a few pirates: one or two planets (`gen.lode_pirates`). The enclaves proper, 2 to 5 planets each, are at the outer ends of the gaps, with no lode
  of their own.
- **A faction may conquer one,** but it's far, and there's little there to want.

### WLD-24 Why a planet is on its own `v1` `proposed`

*(enclave round: built 2026-12-22)* Nearly every planet belongs to a faction, and most to a large one: "the kind
of war of roses/bannerlord feel I'm looking for." An independent has a reason to be:

- **it's a pirate,** where pirates are stronger than its faction (ECO-13);
- **it's remote and rich,** ~~with a luxury no one else has~~: able to pay for its defence, and a pain to attack.
  *(duty round)* Only one or two in a world (`gen.remote_rich`): the human likes rare luxuries "tied to pirate danger".
  *(quitting round: built 2026-12-23)* What it digs up is an ordinary raw, at its best, that others refine and finish. With
  a finished luxury they hoarded 10M each and had nothing to spend it on. The human: "in reality they would be colonized";
  if a raw doesn't settle them either, they go;
- **it's remote and poor,** and no one bothers with it. This is rare.

*(culture round, 2026-12-31: built)* **With the culture layout the remote planets are the independents of the gaps** (WLD-27): one system in each gap, of one to three planets
(`gen.gap_planets`), between the core and the pirates, off the Lattice, and not beside the core. *(The assistant's reading of "Independent Planets" on the human's map.)*

Anyone else who finds itself alone joins a faction (FAC-24).

### WLD-25 It all goes on near one level `v1` `proposed`

*(2026-12-30, the human's aim, the assistant's measures: built)* "The whole game plays mostly horizontally with just a little verticality; I think this is perfect." So sectors are only as tall as
they need to be: 2.4 km from floor to ceiling, against 14 km across.

- **Planets, gates and stations** stand within 150 m of the middle height, and the middles of clumps of rocks within 250 m.
- **Ships** on their way keep near it too, and go round what's in the way to the side of it, not over it. Pirates and passers-by turn up at about the player's own height.
- A hop lane may stand up to 800 m higher or lower, where there's a planet in the way.

### WLD-26 Lanes to planets off the Lattice `v1`

*(2026-12-30, the human's)* "Why don't these hops exist in non-lattice planets? They actually have way more use case there."

- **Not everywhere that could have a hop lane has one.** The human: "not every place that could have a hop should. Or the game would be called hop simulator." In a system on the Lattice six places in ten
  have one (`gen.gate_lanes`), and off it four in ten (`gen.far_lanes`). That goes for lanes between a planet and its gate, between two planets, and the ones below. A moon has its planet's lane or none.
  Where there's no lane, the way is flown.
- **A planet off the Lattice can have a hop lane,** one each way. Its far end stands a little inside the edge of the planet's sector (`gen.lane_edge`), on the straight line from the planet to the nearest system
  with a Lattice gate. Of several as near, counted from sector to sector, it's the one nearest the middle of the map.
- **It's a boost lane like a gate's** (WLD-9): as fast, with the same stretch of open space at each end. Nobody switches it off, though: there's no gate there to hold. Raiders after the planet's traffic
  wait short of its far end, in the open.
- **On screen** it's a hop lane like the rest, named for the planet one way and the system it points to the other. One that would be shorter than 1.5 km isn't built, and the way is flown.
  *(2026-12-31)* Nor is one that wouldn't save half the flying, counting the way to it and on from it. That goes for lanes between a planet and its gate, and between planets, as well.
- **Moons have none,** and use their planet's. A planet that stands close to that edge already has none.
- **Open to everyone** (WLD-11), pirates included, and enclaves have them too.

### WLD-27 The shape of the map `v1` `proposed`

*(culture round, 2026-12-31, the human's map: built)* The human drew it, "*roughly*, it will be random so there will be variants":

- **The Trade Authority's core is in the middle** (FAC-13): what's within `gen.core_radius` sectors of the map's middle, with eight planets or so of its own (`gen.core_planets`), all on the Lattice.
- **The three cultures lie round it,** each a third of the map or thereabouts (`gen.gap_wander`), turned a different way in every world.
- **A gap runs out from the core between each two,** about a sector wide (`gen.gap_width`): "a space of what looks like about 1 sector between cultures. Totally fine if this is broken." So no two
  cultures touch. Nobody lives in a gap but **independents** (WLD-24), and **pirates** at its outer end (WLD-23).
- **Each culture has its rare resource at its outer edge** (a lode, WLD-23), far from the core and off the Lattice.
- **The Lattice goes through the core.** Roads join the planets of one culture to each other, and each culture to the core. There's no road from one culture straight to another, so whoever
  goes from one to the next passes through the Authority's space. *(The assistant's reading of the map, which shows the roads fanning out from the core. It replaces the one big loop round the map,
  GEN-4: a culture big enough has a loop of its own.)* The roads keep out of the gaps where they can.
- **Two factions in each culture** (GEN-8), and the Authority in the core.
- *(2026-12-31, the human's: built)* **The map shows it.** "Probably the map needs light background coloring of region for culture similar to my jotter image but more subtle." Each
  culture's space has a wash of its colour and its name across it, the core the CTA's. The key lists them under "Whose space". Who holds a sector is a mark in the faction's colour
  inside it. Pointing at a planet says what marking it as a target does: governor, faction, culture, wealth, defences and exports. *(The assistant's)* the four colours, and that a
  culture's ground is a wash and a faction's a mark. *(Later the same day, WLD-28)* the wash goes by who the people are: it fades toward a border, with no line round the region, and
  the gaps are no longer left dark. A planet's culture is its people's, so one in a gap can have one.

*The assistant's readings, for the human to overrule:* the faction blocks on the map don't fill their cultures, and that's taken as the sketch: every lawful planet in a culture starts in one
of its two factions. The pirates are drawn only at the gaps' ends; the human: "The pirates are on the outskirts but don't need to be only grouped in the positions I have indicated. In fact they
will need to have some presence where the rare luxuries are", so a few are beside each lode as well.

*Not balanced yet.* The human: "no point in balancing until the end." How many planets each part has, how much of each culture is on the Lattice, and what the core makes are whatever the first
build gives.

*See:* GEN-2, GEN-4, GEN-8 (how it's generated); `sim/configs/v1.toml` turns it on (`gen.cultures`), and a development world keeps regions grown from seeds.

## Aliens

### WLD-28 A planet's people `v1` `proposed`

*(2026-12-31, the human's: built)* "You have culture drawn on the borders exactly, but that's not very realistic... There is still a discrete value of what the culture of a planet is,
but it has to do with whatever culture the majority of citizens have. For border planets there would be no culture with 50 percent or higher representation, so its value of culture is
None. The percentages can be static for each planet for now and the only impact they have is what ships are sold."

- **Every planet has a share of its people for each culture, and for the CTA.** They add up to all of them. A planet has its sector's.
- **A planet's culture is the one half or more of its people are,** and more than are anything else. **Where none is, it has none.**
- **Deep in a culture's space they're all that culture's.** Toward a border there are fewer of them and more of the neighbour's: half and half on the line between the two, and all one
  side's three sectors in (`ship.border_reach`).
- **Along a border between two cultures runs a band where neither has half.** The human: "It's procedurally generated, so let's say 0 to 1 sectors closer to the center of the map and 0
  to 2 sectors towards the edge" (`gen.border_band`, `gen.border_band_edge`). It's as wide as the place happens to have it, anything from nothing up to that, and the line itself
  wanders half a sector either way, so in places one culture's people run right up to the other's.
- **They're static:** they go by the map and the world's seed and never change.
- **All they do is say what a yard sells** (WLD-17). Whose ships a region builds, who starts in what, and everything else about a culture still go by whose space it is (WLD-27).
- **The map shows them:** each culture's colour is as strong as its share of the people, so it's full in the middle of its space, fades toward the edge and runs into its neighbour's,
  with no line round it. Pointing at a planet, or marking it as a target, says its culture, and who its people are where they aren't all one's ("Flaxian 47%, Smaxian 34%, CTA 15%,
  Traxian 4%").

*The assistant's, for the human to overrule:*

- **How the shares are made.** Of the two sides of the nearest border, a sector's own side has half the people on the line and all of them `ship.border_reach` sectors in, evenly between.
  Inside the band, others (the CTA's and the third culture's, whoever is nearer) make up just enough that neither side has half, and thin out to nothing by where one side has everyone.
- **The CTA's core has no band.** Its people thin out toward its edge like anyone's, but a planet in the core is always the CTA's by more than half, and one beside the core its own
  culture's. The band is for borders between two cultures.
- **A gap (WLD-27) is most of the band.** The map still has its gaps, and a gap's planets come out with no culture or, where the band is narrow or off to one side, with the nearer
  one's. In some worlds a few planets at the edge of a culture's own space have none as well. Over eight worlds 2 to 14 planets and moons of about 120 had none, and three in four of the rest
  had some of a neighbour's people.
- **It isn't stored.** It's worked out from the map when a world is made or loaded. If the shares are ever to change, they become the planet's own record.

*Not balanced.* How wide the fade is, and how much of a neighbour's ships that puts in a yard.

### WLD-29 The map is discovered `v1` `proposed`

*(2027-01-01, the human's: built)* "The map needs to be discovered... when going to a new sector for the first time, the map of sectors around will be revealed." It's the first of a round of things to do with exploring.

- **A new game's map is black.** The first time the player is in a sector, it and the sectors next to it go on the map, for good. By the Lattice counts as well as by open space.
- **Nothing shows of the rest,** not even the outlines of its sectors: no roads, gates, planets, names or colours, and pointing at it says nothing. The lists beside the map count only what's on it, too.
- **Except where a job goes.** The job they have, and any they look at from the board, is marked where it is, on the black if that's where it is.
- **What's on the map is kept with the saved game** (CHR-18). One saved before this has the whole map.

*The assistant's, for the human to overrule:*

- **What's on the map is up to date,** however long ago the player was there: who holds it, and what changes hands.
- **A place someone names on the channel isn't marked** unless it's on the map already (DLG-5). Asked about, a sector they've never been near says only that, and how far off it is.
- **A sector's job on the black has a small mark,** not a ring the size of the sector, which would be as good as its outline.
- **The first time it's opened the map shows all there is on it,** as large as it will go with the planets' names.

### WLD-22 Alien factions `later`

Not in v1. As designed so far: each is a unique species with some unique technology and
none or some human technology. They don't follow the feudal system: a hive mind with a
fixed hierarchy that can't split. Their default transport is larger-scale hop lanes; one
may be connected to the Lattice through an old alliance. They can ally with factions and
the player, and exist mainly to add danger and variety for advanced players.
