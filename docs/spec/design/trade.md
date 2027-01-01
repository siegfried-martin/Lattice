# Trade (TRD)

Who moves goods: merchant characters, the background osmosis, and the player. How
merchants plan trips and hire escorts, what the player sees around them, and the trade
missions that come out of it.

## Principles

- The world feels alive: space near the player is busy with ships doing things that
  make sense.
- The economy is visible: busy routes, escorted freighters, quiet space.
- Economic warfare has targets: hurting a faction's trade means attacking something
  real.
- Don't simulate what nobody can see or feel.

## Who moves goods

### TRD-1 Merchants, osmosis and the player `v1`

Goods move three ways: **merchant characters** (independent and faction merchants), the
background **osmosis** (TRD-13), and the **player**. Planets don't run merchant fleets of
their own.

*See:* REJ-25 (planet merchant fleets).

### TRD-2 Price is the only motivator `v1`

A governor who wants a good lets its price rise, and merchants come. Governments don't
hire traders for tasks or match convoys with escorts.

*(proposed, roles round)* **One narrow exception:** a governor or root may top up the
margin on a delivery to a planet in its tree that can't bid its price up enough to pull
supply, because it's poor, starved or blockaded (MSN-8). Held until tribute relief
(FAC-15) has been measured.

*(proposed, tuning pass part 7)* **Supply orders** (MSN-15) replace that exception: a
planet short of life support sends its price, by courier, to a producer's board, where
merchants weigh the delivery as a trip. Price still decides; the order takes it to
merchants who wouldn't otherwise have looked.

*See:* REJ-26 (the planet as matchmaker, narrowed by MSN-8 and then MSN-15), MSN-1.

## Merchants

### TRD-3 Faction merchants `v1`

**Only a faction's root pays merchants a salary**, because the root has the widest span
of planets. It's a contract (REL-8).

- **The merchant gets the faction's information:** faction governors share with it when
  it lands at their planets (INF-4).
- **The faction gets in-faction trade:** a faction merchant only runs trips that start
  and end at a faction planet, in three shapes:
  1. **inside:** a single trip between two faction planets;
  2. **out and back:** a faction planet to an outside planet not at war with the faction,
     and back, carrying cargo both ways;
  3. **triangle:** a faction planet to outside planet X, then outside planet Y, then home,
     trading at each stop.

  It picks the best trip among the three shapes, with no extra weighting.
- **The salary is the root's lever:** the information is the main attraction, so it can
  be modest, and the root raises or lowers it to get more or fewer merchants. Tribute
  flowing up pays for it (FAC-6).
- Because they work in their faction's territory, faction merchants are **targetable by
  the faction's enemies**. That's where economic warfare's targets come from (TRD-7).

*Consequence:* faction planets buy or sell at each end of every trip, and merchants coming
home from outside bring outside prices into the faction's information. More merchants
mean better information, which attracts more merchants.

### TRD-4 Independent merchants `v1`

An independent merchant makes **single trips** (buy at A, sell at B) from its own
information. If it can't find a good trade, it moves to a nearby system and looks there.

*(proposed, supply-chain round part 4: built)* **It also goes to fetch.** It weighs a trip
to B, with whatever sells there or an empty hold, together with the load it would carry on
from B, and sets off if the two together pay best. It commits only to B, and decides again
there with B's real prices in front of it. A delivery order (MSN-15) counts its onward
load the same way. *Found:* buying only where it stood, nobody went for the fringe's
exotics (a raw removed in the deposit round, PRD-19): they sat at the price floor there and at the ceiling where they were refined.
**And it weighs every market it knows,** not the 12 nearest: the fringe was never among
them.

*(proposed, tuning pass part 5: built)* **Any character with nothing worth doing for a
day moves on** (`merchant.wander_after_days`, 1): to a lawful planet within
`merchant.wander_days` (3) of it by its own travel time, not besieged or at war with its
faction, busier planets likelier, so long as the fuel puts it in no debt: off the
Lattice fuel costs nothing, so even an indebted shuttle can go. Before, it moved only to look at prices more
than `merchant.stale_days` old, and kept its cautious reserve doing it. Most of what idle
time remains is the day in port before it moves on. *(tuning pass part 6)* The bottom
rung doesn't wander: it's posted an errand instead (MSN-14), and moves on paid.

### TRD-5 Who can run what `v1`

Independent single-trip trade is open to **everyone except pirates**. Faction trips need
the faction's merchant contract.

### TRD-6 War stops trade `v1`

Faction merchants don't trade with planets of a faction they're at war with, merchants in
transit there turn for home when war breaks out, and osmosis stops between warring
factions (TRD-13). Independents, and characters on spy missions (MSN-11), may still
cross a war line.

### TRD-7 Economic damage comes from killing merchants `v1`

Killing a merchant destroys the cargo and the ships, which the merchant has to buy again
(or can't, and drops a rung), and raises everyone's belief about the risk in that sector
(TRD-16). Fewer merchants then choose that route, and trade there drops. No extra system
is needed.

*See:* CHK-15 (the merchant-kill test).

## Escorts

### TRD-8 Merchants hire their own escorts `v1`

- **Only merchants who can afford it hire escorts;** poorer ones take the risk.
- **The escort is a private contract** between two characters (REL-8). No planet or
  governor is involved.
- **Hired for one trip, never on retainer,** and the job covers every leg of the trip.
  *(proposed, commander path round)* **Except by a merchant whose trade needs one
  always** (TRD-19).
- **For a faction merchant's trip,** the job is open to characters in good standing with
  that faction. *(proposed)* An independent merchant's has no standing gate.
- **It's the second rung of the warrior path** (CHR-11).

### TRD-19 A guard on retainer `v1` `proposed`

*(proposed, commander path round)* The human: "Not all merchants can afford it. But
wealthy merchants with slow large ships moving a lot of freight can afford the overhead
and it's worth protecting their investment."

- **At the end of a trip, a merchant keeps its escort on** if what it paid escorts over
  the last month is more than the escort's wage: the commander's stipend for its power
  (MIL-2), about half the per-trip rate (`escort.rate`) for a month at sea. Big, slow,
  rich loads through risky space spend that much; small or safe ones don't.
- **It must afford it:** the wage for `escort.retainer_months` above its reserve
  (CHR-10).
- **The guard accepts** if the wage beats what it makes elsewhere (its month's earnings
  less this trip's pay), as a commander weighs a stipend (SYS-9).
- **The guard goes on every trip** and waits in port with the merchant, paid daily a
  share of its monthly wage. Either side can end it (REL-8). The merchant ends it at a
  trip's end when what it would have paid escorts trip by trip over the last month
  falls below the wage, or it can't pay a month of it above its reserve, and at once
  if it stops trading (it governs, stewards, serves, turns pirate or joins an army).
- *(as built)* A guard isn't a commander candidate while it guards, and shops for
  ships each time its merchant docks.
- **It's a step on the warrior path** (CHR-11): steady pay to buy gunboats with, and a
  record, between escorting and commanding.
- *Why:* escorts were per trip so nobody paid one to sit idle while ships had no
  running costs. Ships have running costs now (CHR-9), and a guard earns its keep on a
  merchant that's always at sea.

### TRD-9 When a merchant hires `v1`

The map carries a **risk number per sector** (TRD-16). A merchant sums its believed risk
over the open-space sectors on its route (the Lattice is safe) and weighs it against the
cargo's value and the price of an escort. A cheap load through safe space never bothers;
a rich load through pirate-adjacent space does. Wealth only decides whether the merchant
can make the offer. *(proposed)* The comparison runs for every trip, so hiring, hiring a
stronger escort and going without are one decision.

*Consequence:* bad information makes bad decisions, which is wanted. Joining a faction
gets you its risk beliefs; killing a faction's scouts degrades its merchants' choices.

### TRD-10 How the offer reaches an escort `v1`

- **The merchant broadcasts the offer over comms** to anyone in sensor range along the
  whole route, Lattice included. The player can accept or decline.
- **NPCs in range** accept by fit and pay (CHR-10). Warrior characters don't wait at
  planets; they travel and take what they come across.
- **A merchant who loses an escort keeps trading** and posts a new offer for the legs
  that remain. A merchant alone in dangerous space is likelier to be picked up than one
  in a quiet core system, which is emergent.

### TRD-11 Escort doctrine `v1` `rendered`

Defend the merchant and drive threats off, but don't pursue an enemy that runs. Escorts
stay on a leash. *(open)* Leash distance and escort ratio (OPN-24).

### TRD-12 Escorted merchants are a sight `v1` `rendered`

A rich merchant's escorted freighters are large and visible: six cargo ships and four
gunboats in a line on the Lattice tell you someone is backing that trade. NPC loading and
unloading takes time. *(proposed)* A scan names the merchant and their faction.

### TRD-20 The trading house `v1` `proposed`

*(market overhaul, stage 4: built)* A planet with a trading house (PRD-21) charters ships. Its
steward compares the prices the planet knows and picks the trip with the best profit after
the fee, sending out a surplus or fetching what's short. The treasury buys the cargo, keeps
the profit and bears the loss if the ship is lost. The charter goes on the mission board
for any captain with the hold, for a fee from its size, distance and risk; the captain
hires its own escorts (TRD-8). The ship brings back what home needs most, if that pays.
One charter at a time a level, and never the life support its own people need. A captain who
can't sell the load at a profit tries other known markets on the way home, and the steward
marks down what trips promise by what past ones brought. *(2026-12-26)* A charter is as big as the trip can bear, up to a heavy
hauler's hold, and a ship without a Lattice Drive may take it, with the time to go through open space. *(later)*
Captains who steal the cargo.

## Background trade

### TRD-13 Osmosis `v1`

A **slow trickle of goods** between nearby markets keeps any market from becoming a
complete desert. It isn't done by characters, and most goods are moved by merchants.

- The flow is **proportional to the difference in amounts** (one market's surplus against
  another's shortage), reacts instantly, falls off with travel time and is faster along
  the Lattice.
- **It closes only part of a gap,** leaving margin for merchants and the player.
- **It runs as real market trades,** buying at the source and selling at the destination,
  with the transaction tax. ~~The independent traders' margin vanishes, a small sink.~~
  *(proposed, money round: built)* **The margin is split between the two planets:** each
  trade settles halfway between the source's ask and the destination's bid, so osmosis
  moves money and sinks none. It was 19% of all sinks, nearly as much as the grant
  could spare, and the small traders it stands for live on those planets.
- **It stops between factions at war.** It doesn't react to raids, by design.
- *(proposed)* Contraband moves by osmosis too, at a smaller rate (OPN-33).

### TRD-14 Danger throttling `later`

Osmosis slows through dangerous space, scaled by piracy, war and patrol coverage, with a
**floor rather than a cutoff** so war can't choke the whole trade economy (OPN-32).

### TRD-15 Ambient ships `v1` `rendered`

Within the player's detection range, non-persisted ships of all kinds are **spawned from
the region and events,** as in Escape Velocity. They aren't backed by simulation state.

- **Spawn events** fire by chance near the player, at the edge of radar. The chance
  depends on the area's population and activity; the number, size and faction of ships
  come from regional strength.
- **Ambient traders match the flow:** direction, density and cargo reflect what's really
  moving on that route.
- **Regional piracy** is read from the risk number (TRD-16).
- **Persistence on contact:** an ambient ship stays real while the player interacts with
  it, and is promoted to a character only if something lasting happens (hired, or
  escaping with a grudge). Otherwise it despawns out of range.
- **Killing one doesn't touch the global economy,** but suspicion and opinion apply as
  normal, so it isn't free money.

*(proposed, 2026-12-24: built)* What the first version spawns (`scripts/ambient.gd`):

- **Traders, couriers and patrols** between planets and gates near the player, more where more people live. They carry what the
  planet they left makes. Patrols are of whoever holds the sector. *(2026-12-25)* More come and go at a planet's docks while the player's near.
- **Pirates that attack the player:** 0.5 times an hour of flying where there's no risk, and 6 more for each point of the sector's
  risk. It's much less often with an empty hold, and never if the pirates spare them (PIR-9) or would lose (SYS-14). One number turns
  it all up or down (`PIRATES`).
- **Traders with pirates already on them** *(2026-12-25)*: a fifth of freighters for each point of the sector's risk. The two fight it out, and
  the player can take either side. If they drive the pirates off, the governor of the planet the trader is from thinks better of them (REL-3), and the
  sector is a little safer (TRD-16). Nobody pays.
- **The law comes for pirates** *(2026-12-26, the human's: "I would expect a bustling system … to eliminate pirates pretty quickly")*.
  Where a lawful faction holds the sector, a patrol answers any attack, on a trader or on the player, by pirates here or by a pirate
  character's fleet. It comes out of the nearest dock, or turns aside if it was passing, 1.6 times as strong as the pirates. The more
  people live near and the better their order, the sooner it's there: 6 to 15 seconds in the best policed space, never in nobody's.
  There are up to 60% fewer attacks there to begin with (`Ambient.law`).
- **Nobodies fight to the death** *(2026-12-26, the human's: "frustrating watching a pirate run away")*: pirates and patrols without a
  name never break off. Running is for characters, by the simulation's rules (SYS-14), and for traders.
- **Traders who want an escort** *(2026-12-25: built, not yet confirmed)* put it on the job board: one to three slow freighters bound through
  open space for a planet a third of a sector width to 2 away, where the worst risk on the way is 0.2 or more. *(2026-12-31, the human's, after
  finding none off the Lattice: "we should have some more escort missions even if they are procedurally generated")* **To or from a planet off
  the Lattice some always do,** whatever the risk: it counts as 0.3 at least (`kLoneRisk`), and a planet off it has up to three at a time, where others have two. They wait off the
  planet, set off when the player joins them, and are set upon one to four times, more the longer and riskier the way. Paid at the far end, in
  proportion to how many get there *(2026-12-26)* and never needing a Lattice Drive: a patrol's daily pay (`security.pay`) for the days it takes, times 0.5 plus the risk. Leave them for long, or land
  somewhere else, and the job's lost. It's free money, as a fare is (MSN-5). The simulation's own merchants want an escort (TRD-8) too rarely
  to make a job of it: at any time, none to two in a whole world.
- **An escort isn't lost without a word** *(2026-12-26, after the human lost one without knowing how)*. The traders slow down for an escort who falls
  behind, and nobody gives up on them while there's fighting. The pirates see to the escort first, unless the traders are much nearer, and turn on
  whoever shoots at them. The marker shows the worst hurt trader's hull. How it ended stays on the screen for a while, and on the character page.
- **Following them** *(2026-12-25: built)*: close behind a trader they're escorting, and with it targeted, the player can have their ship keep station on it.
  It keeps roughly the distance and heading, no better than a person would. Touching the helm ends it; going to the turret doesn't.
- **On a patrol job** the pirates come four times as often, and in numbers that think they can win.
- **Nobody's space isn't empty** *(2026-12-30, the human's: "there should be more procedurally generated ships in non-inhabited sectors including pirates … the
  world doesn't feel dangerous at all")*. Two kinds of ship are about anywhere at all:
  - **Those passing through:** traders and couriers a long way from anywhere, crossing from one planet to another up to 4 sector widths off, 0.6 a minute.
  - **Pirates on the prowl:** bands who go about openly, 0.4 a minute where there's no law at all. With law there are fewer, by the square of what's missing
    (`Ambient.lawless`), and with risk there are more. Six in ten are one ship, a scout or a fighter; the rest are up to five fighters strong. They're on the
    radar from 4 km. Most of them take an interest in whoever comes within 2.3 km: a trader they can take, or the player, if they think they can win (SYS-14)
    and it's worth the split. An empty hold is only worth it to one on its own. They leave alone whoever they spare (PIR-9), and anyone near a lawful planet.
  - Measured in a new game, a game hour of sitting still with an empty hold: in nobody's space 40 traders where there were 4, 24 bands of pirates where there was
    one every two hours, and 6 attacks on the player where there was one in three hours. By the first planet, 1.5 attacks where there was one in ten hours.
- They're at least a scout strong, which is more than an unnamed pirate is in a quiet sector (PIR-20).
- Being hired, or escaping with a grudge, isn't built.

### TRD-16 One risk number `v1`

Each sector has one **risk** value: the truth that drives ambient pirate spawns
(TRD-15), and that every character's per-sector risk belief approximates (INF-6). It
rises with pirate presence and raids, and falls with Authority mercenary contracts
(FAC-14) and the player clearing pirates. *(proposed, roles round)* Time spent hunting
spawned bounties counts as patrol time in the sector; the spawned kills themselves
don't (MSN-6).

### TRD-18 Merchant ship profiles `v1` `proposed`

*(roles round)* Three merchant profiles. To begin with, the simulation needs only two
attributes: whether a ship has a Lattice Drive, and whether it's armoured.

| Profile | Typical use |
|---|---|
| Lattice Drive, unarmoured | safe trade on or near the Lattice |
| No drive, unarmoured | short trades away from the Lattice |
| No drive, armoured | runs through contested space |

The Lattice Drive costs cargo space or speed. Speed matters to a merchant, because a
faster ship reacts to market information sooner and needs less escorting. Heavy cargo is
still the main income, so merchants fly the slowest hulls. How weight affects a ship is
OPN-28. Culture variants are `later`.

*(2026-12-26, the human's ships: built)* **The ship says whether it has a drive** (MIL-30). ~~Every class came with and without.~~ A
merchant picks one of two lines *(2026-12-27)* with its first purchase: a heavy shuttle and then haulers, with more cargo and weapons and no drive, or a lattice
shuttle and then freighters, with a drive. Its cargo ships are all of one line, and it goes over to the other when what a fleet there would earn a day says so (SYS-8).
What follows was written before that, and holds unless struck out.

- *(2026-12-30, the human's)* **Pirates are worse for a freighter than for a hauler,** so that freighters keep to the Lattice and leave the last leg to haulers. It's slow in open space, so it's run down surer; its
  turret is lighter still, half the combat power it had (MIL-30); and pirates seldom offer a sure catch terms (PIR-25). Merchants know it: they weigh the ship they fly, not just the road (SYS-7). There's no rule that says freighters
  are timid.
- **A fleet rides the Lattice only if every ship has a drive.** Without, it flies open
  space and hop lanes, as pirates do (PIR-2): slower, but it burns no fuel, since fuel is
  burned on the Lattice.
- **Where it goes comes from what it can reach, not a preference.** Its trips, missions
  and explorations are timed and costed by the routes it can fly, so a hull without a
  drive works the open space around it, and one with a drive drifts to the Lattice
  because its trips there score better a day. No rule steers either.
- ~~**Without a drive it takes only passenger runs** (MSN-13), which are open-space hops;
  courier runs and the rest need a drive.~~
- *(2026-12-28: built)* **Work is local if the Lattice is no help with it:** open space takes no more than a quarter longer than the
  quickest way there is (`missions::local`). Anyone may take local work, characters too: a lord's messages to a vassal nearby and a look
  at prices nearby no longer need a drive. The rest of the couriers' and price scouts' work does. The board says which is which.
- *(2026-12-26: built)* **An army or armada goes by the Lattice if any of it can,** and those without a drive stay behind; an armada whose
  leader rides the Lattice signs on only others who do. An escort has to be able to go the way its merchant does.
- ~~**Bought ships all still have drives.** For now a hull without one is only the free hull
  of the ruined (CHR-16); who would buy one is the rest of TRD-18.~~
- *(proposed, economy round: built)* **The hauler holds more than the freighter** ~~by a third, by half since 2026-12-26~~, by three quarters since 2026-12-30. A lawful
  merchant buying one weighs it against the one with a drive, or against keeping its fleet if that's
  all it can afford, by what each fleet would earn a day from the markets around it (SYS-8).
  No rule says who flies one: haulers suit short bulk trades such as life support, and
  merchants who find that work buy them.
- *(2026-12-30, the human's: built in the simulation)* **The hauler is the faster ship too,** by about half in open space. "Non-lattice ships don't need to be bigger than lattice ships (I mean it
  doesn't hurt), they need to be faster." Off the Lattice nothing with a hold keeps up with it, and on the Lattice nothing without a drive keeps up with a freighter, so each has its own stretch, and goods should change
  hands where they meet. That merchants fly the slowest hulls, above, is now true of freighters only.
- *(not yet)* Risk along a route without the Lattice still reads the reference route's
  sectors.

## Missions for the player

### TRD-17 Trade-related missions `v1`

- **Escort** a merchant for pay, through comms offers in range (TRD-10).
- **Raid** a merchant for loot, or to wage economic war on its faction.
- **Trade around** a big merchant, since its arrival is about to move prices.
- **Intercept** a particular merchant: time-sensitive, worked out from sightings and
  reports to predict where it will be (INF-2). *(open)* How the player finds targets and
  what they start with (OPN-25). *(proposed, roles round)* Spy tracking missions are one
  source (MSN-11).

Merchants are attacked **in open space**; a meeting on the Lattice in a third faction's
territory is rare enough to ignore.
