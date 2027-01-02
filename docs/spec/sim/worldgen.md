# World generation (GEN)

The simulation generates the world in C++ (ARC-10) from a seed and a config. The output
is stored in saves (ARC-9), so a world is never regenerated to load it.

### GEN-1 Sizes `v1`

| | Development | v1 |
|---|---|---|
| Map | about 6×8 sectors | 10×15 sectors (WLD-3) |
| Planets | about 30 | about 120 |
| Culture regions | 3 | ~~5~~ 3, and the common region *(culture round, WLD-27)* |
| Starting factions | 3 | 6, two in each culture, and the Authority's *(culture round)* |
| Characters (target) | about 500 | about 2,000 |

Both are config, so any size in between can be run. Verdicts are taken at v1 size
(SIM-2). The config defaults build a development world; `sim/configs/v1.toml` sets the
v1 sizes.

*(proposed)* The planet count includes moons: every planet and moon is a settled market,
as in the prototype's body count. That gives about 8 systems in a development world and
52 to 60 in a v1 world *(2026-12-26; was 30 to 35)*.

### GEN-2 Sectors and regions `v1` `proposed`

A hex grid of the configured size. Culture regions are contiguous: pick one seed sector
per region spread far apart, then grow regions outward by alternating steps (a
breadth-first fill) so they come out roughly equal and compact. Each region draws its
culture and production weights (GEN-6).

*As built:* odd rows sit half a sector east, and neighbouring sector centres are one
unit apart; every distance in the simulation is in these sector widths. Seeds are
chosen by farthest-point sampling from a random first sector; regions take turns
claiming the oldest unclaimed sector on their frontier.

*(culture round, 2026-12-31: built)* **The culture layout** (WLD-27), with `gen.cultures`:

- The **core** is every sector within `gen.core_radius` of the map's middle.
- A **line** runs out from the middle between each two cultures: an even share of the circle apart, all turned by one random angle, each a little off (`gen.gap_wander`). A sector within half
  `gen.gap_width` of a line is in that **gap**.
- The core and the gaps are the **common region**, the last (`gen.regions` is `gen.cultures` + 1). Every other sector belongs to the culture between the two lines it lies between. Two
  sectors either side of a gap are more than a sector apart, so no two cultures touch.
- A regional raw's homes are drawn among the cultures only.

Then, before anything else is placed: each culture's **lode**, in the sector of its own within one of the map's edge that's furthest from the middle, with some chance in it; a few **pirates**
on the edge, one blank sector from the lode; an **enclave** on the edge at the outer end of each gap; and an **independent** system in each gap, not beside the core. The core gets systems until it
has `gen.core_planets` planets (a planet more in the emptiest of them if it runs out of sectors), and the cultures take turns for the rest. Nothing else is put in a gap. A core system is never off
the network, and a culture's border isn't a reason to be.

### GEN-3 Systems and planets `v1` `proposed`

Place systems in sectors with a density that varies (some sectors empty), one to four
planets each, a quarter with one to three moons (WLD-4). Each system is one group, or a
large system splits into two. Planets get a starting population drawn per region.
Mark **fringe** systems: about one in six in a development world and half in a v1 one, placed toward the map's edges and
region borders with chance in it, left off the network (WLD-6).

*As built:*
- At most one system per sector. Sectors are weighted by a random density smoothed
  over each sector's neighbours and cubed, so systems crowd in some stretches and leave
  others empty.
- Regions take turns placing systems, the region with the fewest planets first, so
  each region has enough planets for GEN-6's producer guarantee.
- Population is `gen.pop_median` × the region's scale (log-normal,
  `gen.region_pop_spread`) × the planet's own draw (log-normal, `gen.pop_spread`); a
  moon gets `gen.moon_pop` of that.
- A system with `gen.split_planets` planets or more is two groups, its inner and outer
  halves; moons go with their planet.
- Fringe systems are the top `gen.fringe_share` by a score of closeness to the map's
  edge (within two sectors), a region border in the sector, and a random part
  (`gen.fringe_random`), less `gen.fringe_small` for each planet. At least two systems stay on the network.
- `gen.system_sizes` weighs how many planets a system has *(2026-12-26)*. In v1 that makes 27 to 30 systems off the network,
  15 to 21 of them ordinary ones.
- Hop lanes join each moon to its planet and a group's planets in a chain by orbit.

*(proposed, enclave round: built)* **Placed sites** (WLD-23, WLD-24), before the ordinary systems and off the network:
- `gen.enclaves` enclaves at the map's edge, far from one another: `gen.enclave_min` to `gen.enclave_max` planets,
  in two neighbouring systems when more than three. Every sector around them stays empty.
- For each, a lode of `gen.lode_min` to `gen.lode_max` planets in a sector just past that ring, on the side with more
  map behind it. *(2026-12-30)* Systems within `gen.lode_clear` sector widths of one are off the network before any others, and roads go round there at eight times the cost.
- `gen.remotes` single planets with empty sectors around them, within one sector of the edge. One to `gen.remote_rich` of them,
  drawn, mine a raw other than Lattice ore, drawn too, in their high slot *(quitting round; was a luxury no lode has)*.
- They have no moons. When there are any, no other system is off the network unless `gen.fringe_share` asks for more.
- **Mixed systems** (WLD-16): in a sector beside another region, with chance `gen.mixed_share`, every second planet and
  its moons are of that region's culture, and draw their goods by its weights.

A development world has none of these by default; `sim/configs/v1.toml` asks for 3 enclaves and 3 remotes.

### GEN-4 The Lattice network `v1` `open`

A generated network connecting every non-fringe group's interchange. *(2026-12-26, the human's rule: built; replaces a spanning
tree with a few extra edges)* **One big loop goes round the map,** and the rest hangs off it: dead ends and smaller loops.

*(culture round, 2026-12-31: built)* **With the culture layout (WLD-27) there's no loop round the map.** Each culture is planned as below on its own: a loop if it has `gen.lattice_ring`
interchanges, the rest joined to it, shortcuts inside it. Then each is joined to the core by the shortest road that fits, and a second only where a shortcut would be worth it. A road keeps to the
regions of its two ends and the common one, and costs more in a gap. So the only way from one culture to another is through a stop in the Authority's space.

1. **The loop** is the outline of the interchanges, turning no corner sharper than 75°. Then it's drawn in to others near it, one at a
   time, while a stretch gets no more than `gen.lattice_detour` times longer. `gen.lattice_ring` is the fewest interchanges a map needs to have one.
2. **Everyone else** joins by the shortest road that crosses no other and meets none at less than `gen.lattice_angle`.
3. **Shortcuts,** a share `gen.lattice_loops` of the interchanges, at most, go where the way round is longest for the distance, and at least 2.5 times the straight line.

*(2026-12-28, the human's: "drop skirting along the edge of sectors so much and definitively identify when it's going into an inhabited
sector and when not")* **A road is in a sector or it isn't.** The loop, the dead ends and the shortcuts above say who is joined to whom; each
join then goes from sector to neighbouring sector, with a stop near the middle of every one it enters:

- **Where anyone on the network lives,** an exit for each group. A road never goes through an inhabited sector without one.
- **Where nobody lives,** only a bend in the road, or a **rest stop:** an exit and an entrance beside a service station (WLD-7). One stands wherever
  roads meet, and on every stretch of two or more empty sectors, so there are never more than two in a row without an exit.

Roads go round a system off the network. If there's no way round, it's on the network after all. Joins going the same way share a road.

Roads meet at wide angles because a junction where they're nearly side by side can't be drawn or driven. Only where nothing else will
connect an interchange may an angle be smaller. Where three or more roads meet, insert a junction.
The rendered Lattice has to draw whatever this makes (right-hand traffic, junction gates,
`docs/WORLD_AND_TRAVEL.md`), which is GDScript work when the binding is connected.

*As built:* each on-network group's interchange sits `gen.gate_distance` (median 0.2
sector widths, about 3 km rendered, log-normal with `gen.gate_spread` 0.5) from its
holder, in a random direction (escape round; it was beside it, 0.03, so a raider near a
planet saw its whole approach; 0.08 until the boost lane round, WLD-9). *(2026-12-28)* It keeps within 0.28 sector widths of the sector's middle, and of the places it could stand it takes one where
the roads meet at wide angles. Roads never cross; edges are straight lines between stops, which is
what keeps the Lattice directionally accurate (aligning roads to hex directions is left
to the rendered layout). An interchange where three or more roads would meet gets a
junction at the same position: the roads move to the junction, and the interchange
hangs off it by a zero-length link, so no interchange has more than two roads.

*See:* OPN-6.

### GEN-5 Gates and holders `v1`

*(2026-12-30: built)* **The mouths of the lanes to planets off the network** (WLD-26) are placed after the roads, one for each planet with no gate that isn't a moon: on the line to the nearest
system with one (distance between the middles of their sectors, then the one nearest the map's middle), `gen.lane_edge` short of the sector's side. A lane that would be under 0.12 sector widths is left out.
Each place that could have a lane then has one with chance `gen.gate_lanes` in a group with a gate and `gen.far_lanes` in one without: planet to gate (`Group.lanes`), planet to planet, and mouths. They're drawn from a copy of the
stream, so that the rest of the world is the same whatever the chances.

Each on-network group gets an interchange. Its holder is the group's most prosperous
planet at build (largest starting `N × P`), fixed forever (WLD-5).

### GEN-6 What planets make `v1` `proposed`

Each region has weights over the v1 goods (a farming region favours food). Each planet
draws **three distinct goods** by those weights and assigns them high, medium and low
efficiency at random (PRD-7). Then repair: every good must have at least
`gen.min_producers` producers per region at medium or better (PRD-8); swap draws until it
holds. Contraband is never drawn for a lawful planet. *(proposed, production round:
built)* The three are what it makes well: it can make every other life-support good and
parts at the floor efficiency, and no other luxury (PRD-7).

*(proposed, round 3: built)* **Luxuries are regional:**
- Each of the six regional luxuries has `gen.lux_home_regions` home regions, spread so
  every region is home to about two. A region's weight for a luxury it isn't home to
  is × `gen.lux_away`; for one it is, × `gen.favour_mult`.
- The two fringe luxuries have weight × `gen.lux_away` on network planets, and fringe
  planets weight them × `gen.fringe_lux_mult`.
- *(proposed, round 3)* **Fringe planets weight life support × `gen.fringe_ls_mult`:**
  far from trade, settlements grow their own. With a fringe luxury weight of 5 and life
  support at 1, most fringe planets made one life-support good or none, no merchant
  reached them, and they lost about 90% of their people in three years.
- The repair guarantees life support in every region, each regional luxury across its
  home regions together, and each fringe luxury across the fringe as a whole.
- *(proposed, money round part 6: built)* **Parts** (PRD-1) weigh about 1 in every
  region, like any lawful good, and are guaranteed across the whole world. *Found:* with
  one more need, a small development world's fringe could run out of spare slots, so the
  repair may now **borrow** a slot from a good whose every need covers more planets than
  the short one's, and runs up to four passes, the next repairing what was borrowed.

*(proposed, supply-chain round)* **Roles and raws** (PRD-17):
- Fringe planets are extractors. *(part 4: built)* Each region's network planets, in random
  order, go one by one to the role furthest short of its share (`gen.role_extract`,
  `gen.role_refine`, `gen.role_make`, equal) of the people dealt so far, less what the
  fringe already extracts; the count runs on from region to region. A region's first three
  take the three roles, so every region has every tier
  and its home raws have extractors. (Parts 1 to 3 dealt shares of each region's planets.) *Found:* drawn by weight across the world, a
  development world could have the fringe fill the extractors' share and leave a raw's
  home regions none.
- Its three goods are drawn from its tier and life support. The first is of its tier: an
  extractor's by the region's weights, a refiner's or manufacturer's the good of its
  tier drawn least so far, so each has makers.
- **Raws are regional** in place of luxuries: each raw has `gen.home_regions`
  homes, spread as the regional luxuries were (× `gen.favour_mult` at home, ×
  `gen.away` elsewhere). *(deposit round: exotics, weighted to the fringe by
  `gen.fringe_raw_mult`, removed.)* Components and manufactured goods weigh about 1
  everywhere. `gen.lux_home_regions`, `gen.lux_away` and `gen.fringe_lux_mult` are
  renamed accordingly.
- The repair guarantees `gen.min_producers` at medium or better of each life-support good
  in every region, and `gen.min_chain_producers` at any tier of each raw across its home
  regions, and every component, fuel, crafted luxury and parts across the world.
- *(proposed, deposit round)* **Deposits** (PRD-19): each mined luxury's
  `good.<lux>.deposits` go to extractors, the fringe's shuffled first and then the
  network's, one per planet, into the high slot; the planet's tier good moves to its
  second slot. A mined luxury, and a component no crafted good uses, isn't drawn and
  isn't needed by the repair, and no slot is borrowed for one. A slot is moved only to a good the planet's role allows, and a planet keeps
  at least one good of its tier. *Found:* a 30-planet development world has about nine
  refiners for nine refined goods, too few slots for two each at medium.

*As built:* a region's weights are `1 ± gen.weight_spread` per lawful good, with one
favoured life-support good × `gen.favour_mult` (before round 3 the favoured good could be
any lawful good). The repair works through a list of needs, each a good and a set of
planets (a region, a luxury's home regions, or the fringe). It takes a medium-or-better
slot from a good that every need it counts toward has more than enough of: it either
swaps tiers with the short good where the planet already makes it at low, or replaces
that slot's good. Neither creates a new shortfall, so the repair always ends. On a
development world (three regions) a luxury's guarantee can't hold per home region: a
region of seven fringe planets has fourteen medium-or-better slots against eighteen
needs, which is why it holds across the home regions together.

*(proposed, enclave round: built)* **Sites:** each lode mines one luxury, dealt at random from those with deposits, on all
its planets, and no one else gets that one. What's left goes as above, never to a remote. A remote without
its raw (WLD-24) has `gen.remote_pop` of a planet's people. Enclave planets make the three life supports, each best at a
different one, and count toward no guarantee.

### GEN-7 Fuel prices `v1`

*(proposed, supply-chain round part 2: built)* Replaced: fuel is a good with a market
price (ECO-11), and worldgen sets no fuel price. The seats of power are still chosen,
for GEN-8. What it was:

Each planet's fuel price is `fuel.base × (1 + fuel.fringe × distance in Lattice hops
from the nearest seat of power, normalised)`, higher again for fringe planets (ECO-11).

*As built:* hops are counted between interchanges (a junction's link is free) and
normalised by the largest in the world. A fringe planet counts the hops of its nearest
interchange plus one, and its price is multiplied by `fuel.fringe_mult`
*(proposed)*. The seats of power are chosen in MS-2 for this, by GEN-8's rule: the most
populous on-network planet first, then each next one by population share × distance
share from the seats already chosen, in a region without a seat while one remains.

### GEN-8 Factions `v1` `proposed`

Pick the configured number of **seats of power**: high-population on-network planets far
apart, each in a different region where possible (FAC-2). Grow each tree outward over the
Lattice graph: each planet swears to a nearby planet one step closer to a seat, so trees
have depth (a seat, regional lords, their vassals). Leave a share `gen.independent_share`
of planets independent (their own roots), and start a few fringe planets as pirate
planets (`gen.pirate_planets`) so the pirate faction exists from the first tick. All
factions start at peace.

*As built (MS-3, ahead of MS-4 because merchants and couriers need factions):*
- Seats are gate holders.
- A breadth-first search over the Lattice from the seats' interchanges gives each
  interchange the next one toward its seat. A group's holder swears to the holder there;
  the group's other planets swear to their holder. An off-network group's holder swears
  to the holder of the nearest on-network group.
- Independents are drawn from planets with no vassals, so trees stay whole.
- *(enclave round)* With enclaves, their planets are the starting pirates and `gen.pirate_planets` isn't used. Enclaves
  and remotes swear to no one; `sim/configs/v1.toml` sets `gen.independent_share` to 0.
- *(MS-6)* Pirate planets: `gen.pirate_planets` fringe planets with no vassals, each turned
  pirate with `pirate.commanders` pirate commanders (one gunboat each). They are seeded
  after the lawful commanders and before the bottom rung, inside `char.target`.

- *(culture round, 2026-12-31: built)* **With the culture layout** (WLD-27) the seats are shared out among the cultures: each goes to the culture with the fewest so far, and there to a big gate
  holder far from the seats already chosen. With six seats that's two in each. The Authority's seat comes last: the most populous gate holder in the core. Trees are grown inside a region only:
  a culture's planets swear toward one of its own two seats, the core's toward the Authority's, and a lode's to the nearest group on the network of its own culture. The independents and the
  pirates swear to no one.

### GEN-9 Starting characters `v1` `proposed`

- A governor for every planet (CHR-7), with reputation scaled by tree height.
- Commanders under contract to each governor, with fleet power proportional to the
  planet's income (`gen.commanders_per_income`).
- Faction merchants for each root and independent merchants spread by population.
- A few pirate commanders at each pirate planet.
- The rest of `char.target` as bottom-rung characters (CHR-6).

Risk tolerance for all from `char.risk_dist`.

*As built (MS-4):* each governor starts with commanders sworn to it: characters with one
first-tier gunboat each, enough that their combat power reaches
`gen.commanders_per_income` × the planet's monthly income, at the full stipend.

*(rush round: built)* **`gen.established` of the bottom rung have been at it for years:** they start with one to three ships of
one class and tier (a lone courier or scout), insured, and the running costs they'd keep back. A third of the freighter captains have
a gunboat along.

*As built (MS-3):* governors and the bottom rung, placed by population. A governor's risk
tolerance sets its planet's growth factor (PRD-3). Commanders, faction merchants and
pirates wait for their milestones; faction merchants are hired from the bottom rung by
salary (SYS-9).

### GEN-10 Starting state and warm-up `v1` `proposed`

Stocks start at their reserve targets, treasuries at `gen.start_treasury` a
thousand people, citizens' money where prices are at base (PRD-10), and opinions at their resting points. A run first simulates `gen.warmup_days`
with war declarations disabled, so markets and labour settle, and measurement starts
after it. *(proposed)* Rebellions still happen, and a secession's war with them (ECO-13):
that war is no vote.

*As built:* labour starts split equally across a planet's three goods, happiness at
`gen.start_happiness`, and each planet's income average at what its population would
spend with its whole budget. The runner runs the warm-up unmeasured on a new world
(`--observe-warmup` measures it too).

**In the game** *(built)* a world is run on to day 540, half a minute's work or more, before the player arrives in it. So that they
seldom wait for it, up to **three** worlds are made ready while they play, one after another on a thread that works a quarter of the
time, some minutes each, and a new game takes one. One that's half made when the game is closed is gone on with the next time. A new
build of the game keeps them, unless the save version, the config (its defaults too: a ship's speed, say) or the map its number gives is another; a world asked for by its
number, and the tests' world, are always the build's own.
