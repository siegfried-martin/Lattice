# Data model (MOD)

Every record the simulation stores, with its main fields. Records live in vectors
indexed by integer ID (ARC-2). Derived values (a planet's faction, a fleet's power) are
computed, not stored, unless noted. Field lists are the v1 minimum; add fields as systems
need them, and note them here.

### MOD-1 Static world data `v1`

Generated once (GEN) and never changed by the simulation.

| Record | Fields |
|---|---|
| **Sector** | hex coordinates, centre, culture region, its system (at most one); neighbours are computed |
| **Region** | culture (its index), seed sector, production weights per lawful good, the regional luxuries it's home to *(round 3)*, population scale |
| **System** | sector, centre, fringe flag, planets and moons |
| **Group** | system, member planets, holder planet (WLD-5), interchange node (if on the network) |
| **Lattice node** | interchange or junction, position, the group an interchange serves, edges |
| **Lattice edge** | two nodes, length (sets transit time) |
| **Hop lane** | two planets, length |
| **Seats of power** | the planets chosen as seats (GEN-8) |
| **Ship variant** | culture, class (the thirteen of MIL-30 and the cultures' seventeen of MIL-34), combat power, trade power (cargo, tons), speed in open space, Lattice Drive (yes/no), price; every culture has every class as a record, and which of them its yards build is MIL-34. Names wait for the content round (OPN-35) |
| **Good** | kind (life support, luxury, contraband), base price, reserve days, price exponent, consumption per capita, yield *(round 3; the happiness value went, `happy.*` replaces it)* |

Goods are a fixed list in code (food, water, oxygen; wine, spice, silk; stims, the
names flavour); their numbers are config (`good.<name>.*`), not stored records.

**Derived, not saved:** reference travel times between planets (TIM-4), the osmosis
pairs (SYS-6) and each region's planets are rebuilt from the map after generation and
after loading.

### MOD-2 Planet `v1`

| Field | Notes |
|---|---|
| sector, region, system, group, moon of, position | static |
| culture | static (WLD-16): its region |
| fringe | static: off the network (WLD-6) |
| governor | character ID (FAC-1) |
| steward | character ID, or none (FAC-16) *(proposed, roles round: built)* |
| governor's stipend | *(roles round: built)* the budget's monthly pay for the governor's own fleet, 0 when not funded (MIL-20) |
| vacant since, succession due | *(roles round: built)* when its governor died, and when the chooser can fill the seat (FAC-17) |
| bounties owed | *(war and fealty round: built)* at a root: what it owes each commander for kills (MIL-18); *(court round)* and what it owed at its last payday, the bill its budget holds back |
| captured at | *(war and fealty round: built)* when it was last captured, for patronage and the need test (FAC-7, FAC-15) |
| life-support shortfall | *(war and fealty round: built)* the day's, 0 to 1, for the need test (FAC-15) |
| tribute relief | *(war and fealty round: built)* the rate to return to while on relief, a pending request's deadline, and when it last passed a need test (FAC-15) |
| military and patronage paid this month | *(war and fealty round: built)* for CHK-26 |
| population, happiness | PRD-2, PRD-4; *(round 3)* happiness is signed, 0 neutral (SYS-1) |
| order | PRD-22; 0 to 1 (SYS-1) |
| prosperity | derived index, stored for capture effects (FAC-10, SYS-13) |
| stock per good | the citizens' (ECO-17) |
| goods made | three goods, each with base efficiency tier (high, medium, low); *(round 4)* the tier sets the cost of making it (SYS-2) |
| role | *(proposed, supply-chain round)* extractor, refiner or manufacturer: which tier of the chain its three goods come from, with life support (PRD-17) |
| skill per good | *(proposed, supply-chain round part 3)* a refiner's or manufacturer's efficiency above the floor in each good of its tier, a fixed budget that follows its labour (PRD-16) |
| fuel asked today, fuel use | *(proposed, supply-chain round part 2)* fuel ships bought here, and its average a day, which sizes the fuel reserve (ECO-11); replaces the fixed fuel price |
| efficiency modifiers | tier shift per good made, and festivals running, from active events (PRD-11) |
| labour share per good made | PRD-9 |
| productivity, contraband average | SYS-1 |
| treasury, citizens | the two purses: the governor's and the people's; neither goes below zero (ECO-17, ECO-19) |
| income average, income today | gross, for the credit limit (SYS-3); *(round 4)* and net of goods paid for, for the budget (SYS-5) |
| tax rate | ECO-3 |
| tribute rate | set by its liege (FAC-6) |
| own income and tribute received since the last settlement, loss carried | for daily taxes (FAC-6, FAC-21) *(tax round; were monthly)* |
| own income, tribute received, tribute paid, faction tax paid | a month's worth of each, averaged daily *(tax round)* |
| faction rate | as a root, the faction tax its members pay (FAC-21) *(tax round)* |
| low since | when its governor's opinion of the liege fell below the defection threshold (FAC-11) |
| growth factor | from governor's risk tolerance (PRD-3); *(proposed, roles round: built)* from the steward's, when there is one |
| patrol upkeep, policing spend | ECO-4, PIR-15 |
| stations, planetary defences | health now; the maximum follows from their levels (MIL-25) *(siege round; was one static defence)* |
| project levels, project, its good, work, monthly money | what it has built and is building (PRD-21) *(market overhaul)* |
| trained | efficiency new capabilities have added, per good (PRD-21) |
| habit | how used its people are to contraband, 0 to 1 (PRD-6) |
| joy, waiting, charters | yesterday's luxuries before public works; people at the port (MSN-16); its trading house's trips out, and what they bring against what they promise (TRD-20) |
| ~~fuel price~~ | ~~fixed at world build (ECO-11)~~ *(supply-chain round part 2: fuel is a good)* |
| liege | the planet whose governor this one's is sworn to, or none for a root; fealty is kept per planet because governor and planet are one to one (FAC-1) |
| pirate | flag, plus the goods-made set to restore on recapture (PIR-3); *as built*, also the tiers, and the contraband its population bought today |
| deficit days | days in deficit, for the budget's debt pressure (SYS-5); *(round 3)* no longer a rebellion counter, and the unrest counter is gone (SYS-16) |
| mission board | list of mission IDs posted here |

### MOD-3 Character `v1`

| Field | Notes |
|---|---|
| name, culture, alive | |
| risk tolerance | 0–1 (CHR-4) |
| wealth | credits (CHR-8) |
| ships | list of variant IDs; the first is the flagship |
| location | at planet, in Lattice transit (edge path, depart and arrive times), or in open space (sector, offset, velocity) (TIM-5, TIM-6) |
| skills | per mission kind: courier, scout, trade, escort, command, smuggle (CHR-10) |
| reputation | REL-7 |
| contracts | contract IDs held (REL-8) |
| opinions | sparse map: other character ID → opinion value, plus recent deeds for the UI (REL-2) |
| facts | the character's information (MOD-8) |
| pirate status | none, full pirate (PIR-11); *as built*, also the pirate planet it's heading to when turning (PIR-4) and its last fight in open space |
| suspicion | *(court round)* this trip's, one number, reset by a landing that isn't an exposure (INF-14, SYS-17); and a pirate run offered on contact (PIR-13). Was a fading meter per faction |
| flagged | *(court round)* the faction a caught spy is hostile to until it lands unexposed (SYS-17) |
| goal, action | current long-term goal and short-term action (CHR-2) |
| stewards | *(proposed, roles round: built)* the planet it stewards, if any (FAC-16) |
| path | *(roles round: built)* whether it earned mostly from cargo or combat work when it last took a post, for CHK-27 |
| stealth | *(court round: built)* a rating that grows with exposures survived (INF-14) |
| broke since | for running out of money (PIR-4) |
| munitions | *(proposed, tuning pass part 2: built)* the refill it owes since its last battle, paid on landing (MIL-4) |

*As built (MS-3)*, also: the planet it's at, the planet where it last landed (and
refuelled), its route and current leg, what it governs, its mission, cargo (one good,
quantity, cost), its trip's remaining stops and profit so far, running averages of cargo
and combat earnings (SYS-8), missions completed, when it last shared in open space, and
when it last weighed a salary. Opinions, suspicion and pirate status arrive with their
systems.

The pirate faction's shared opinion of each character (PIR-9) and the Authority's
opinion (FAC-14) are stored as two fields on the character.

### MOD-4 Contract `v1`

| Field | Notes |
|---|---|
| kind | fealty (governor to governor), service (commander to governor), merchant salary, escort, courier, scout, security, mercenary task, pirate hire; *(proposed, roles round: built)* steward (governor to steward) |
| parties | employer, employee |
| pay | amount and schedule (per period, or on completion) |
| mission | the mission a one-job contract carries out |
| terms | trip, target or region, deadline |
| start time | |
| loan | *(war and fealty round: built)* the loan it's lent under, if any: its employer is then the borrower (MIL-3) |

Ending a contract removes it from both parties (REL-8).

*(war and fealty round: built)* **Loan** (MIL-3, MIL-11, REL-8): the lender's and the
borrower's planets, its purpose (an army), the service contracts lent, the fee paid at the
start, the start time, whether it's a relief, and an alive flag. It ends with its army or
after `loan.max_days`.

### MOD-5 Faction relations `v1`

Factions aren't stored (FAC-2); a planet's faction is its root, found by walking up the
tree (cache per tick). Between each pair of neighbouring roots:

| Field | Notes |
|---|---|
| state | war, peace, ceasefire (DIP-1) |
| since | start time |
| ceasefire terms | payer, payee, amount per period, end time (DIP-2) |
| war ledger | planets and fleet power lost by each side since the war began, and the enemy income near each side's border at the declaration, for suing for peace (DIP-3) |

When a root changes (defection, capture of the root's planet), relations carry over to
the new root *(proposed)*: the breakaway starts at peace with everyone except the pirates.

*As built (MS-5):* relations are records between two root planets; a pair with no
record is at peace. A record also keeps when the last war ended and each side's income
then (for the war vote), and each side's planets and power at the war's start (for
suing).

### MOD-6 Army `v1`

| Field | Notes |
|---|---|
| commissioner | an armada's leader, who sails with it (MIL-28), or the governor who sent relief |
| sponsor | who pays an armada and says where it goes, if that isn't its leader: the player (CHR-25) |
| members | commander IDs |
| intent | target planet (MIL-7), or a gate (MIL-17) with its holder as the target |
| action | muster, move, besiege, retreat, disband |
| location | as a character's, moving at the slowest member's speed |
| called | commanders on their way to the muster; also its home planet, whether it is a relief, its battle and siege (MS-5) |
| next | *(armada round: built)* the planet to storm once its gate falls (MIL-28) |
| wage, hoped power | *(armada round: built)* what members are paid, as a multiple of their stipend, by the leader or, for a rally, the besieged planet (MIL-26); and the power its leader counts on (SYS-9) |

### MOD-7 Siege and battle `v1`

| Record | Fields |
|---|---|
| **Battle** | location, sides (character IDs per side), start time, rounds fought, losses so far (MIL-13) |
| **Siege** | planet, attacking army, start time, remaining static defence, defenders present (MIL-10) |
| **Gate** *(proposed, round 2)* | per Lattice node: static defence, the attack it's under, captor, since, garrison (MIL-17) |

*As built (MS-5):* a battle keeps each side's characters, armies, damage carried over
and power lost, and whether side 1 has the planet's static defence. The static defence is
kept on the planet with its levels (MOD-2). A siege keeps whether its call
for help has gone out and whether it was relieved. *(war and fealty round: built)* It
also keeps each attacker's combat power × days in the siege, for the spoils (MIL-19).

### MOD-8 Fact `v1`

A fact is `(subject, value, observed time)`. *(Round 2: also each gate's captor, MIL-17.)*
*As built (MS-5):* prices per market, risk
per sector, the state between two roots, and the latest sighting of each army (position,
target, faction, power), and whether a planet is a pirate planet (MS-6). Each is a sorted
list merged newest-wins. Subjects in v1:

| Subject | Value |
|---|---|
| price and stock of good g at planet p | price, stock; whether the planet wasn't buying it (SYS-7), and whether the Authority's depot there held some (SYS-23); how happy its people looked (MSN-16, ECO-13) |
| risk of sector s | risk |
| sighting of character or army x | sector, offset, time; army intent if seen |
| state between roots a and b | war, peace, ceasefire |
| pirate planet p | exists, location |
| threat to planet p | the army sighted, for calls for help |

*(proposed)* Storage: each character holds a small sorted vector of facts keyed by
subject; governors and merchants hold full price tables for the planets they know, about
100 planets × 7 goods. At 2,000 characters that's about 1.4 million price entries if
everyone held everything; in practice merchants and governors do, and most others hold
little. Sharing is a merge of two sorted vectors keeping the newer of each key (INF-4).

### MOD-9 Mission `v1`

| Field | Notes |
|---|---|
| kind | courier, scout, security, smuggling, legal goods, trade delivery; *as built*, a pirate run also names its good and quantity; *(market overhaul)* a charter, its return good and the money aboard (TRD-20); a migrant run, its people and their money (MSN-16) |
| level | planet or faction (INF-10) |
| poster | governor ID (or pirate planet) |
| at | planet where it's posted |
| target | planet, sector or region |
| pay | grows the longer it sits (CHR-10) |
| requirements | minimum combat or trade power, faction membership |
| posted, expires | times |
| state, taker, agreed pay, leg | open, taken, done or expired; the pay is fixed when taken; outbound or returning; *(proposed, roles round: built)* also failed, with a deadline set when taken (MSN-3) |
| packet | the facts a courier or scout carries |
| *(board round: built)* the Authority's load | good, quantity, cost a unit, the sale its quote believed in and how stale that was (SYS-23) |
| *(board round: built)* a bounty | sector, kills, the targets' power, whether it's a named pirate (SYS-23) |

### MOD-10 World event `v1`

`(kind, planets or region, good, efficiency or consumption change, start, end)` for
PRD-11. *As built:* kind, region (regional events), the planets it affects, the good,
start, end and an alive flag; the change follows from the kind (SYS-4). Ended events
keep their slot (ARC-2).

### MOD-11 The scheduled-event queue `v1`

| Field | Notes |
|---|---|
| time | game seconds (TIM-1) |
| phase | scheduled, cadence or kinematic: the order among events at the same time (TIM-2) |
| sequence number | assigned on push; breaks the remaining ties, so the order is total |
| kind | what to run |
| record ID | the record it concerns, or none |
| period | above zero: rescheduled this far ahead after it runs (cadences, TIM-3) |
| payload | two integers, their meaning set by the kind |

Ordered by time, then phase, then sequence number (TIM-2).

### MOD-12 World ledger `v1`

Cumulative world totals kept for the checks (CHK-7): money created (population spending,
ECO-1), money sunk (operating costs and every other sink; *(round 4 to the money round)* the cost of making goods and the osmosis margin),
goods produced and consumed per good, osmosis volume and margin. *(proposed, roles round:
built)* Missions taken, completed, failed and paid per kind of issuer (governor, root,
Authority, pirate planet; MSN-4); stewards appointed and quit, their pay, successions,
governors killed, and days seats stood empty. *(war and fealty round: built)* Bounties
owed, paid and left unpaid; spoils; loans, refusals and fees; tribute relief asked,
granted, refused and ended; objectives taken, declined and passed over for home; and,
for CHK-26, lawful planets' monthly net income, military and patronage paid, and
vassals' net income and tribute, each split by their faction's state that month. *(Tuning
pass part 2: built)* Purses held and given back, and munitions bought. Any free money a mission creates is its own flow
(MSN-5). The total of all money
held, counting the purses held with armies, always equals the starting total plus money created minus money sunk; a test holds
the simulation to it.

### MOD-13 Automated courier run `v1`

A scheduled transit, not a ship (INF-8): from and to planets (the liege's and the
vassal's), whether it is returning, and the copy of the facts it carries. Runs that have
ended keep their slot with `alive = false` (ARC-2).

### MOD-14 The Trade Authority `v1`

Not a fealty tree and holds no planets (FAC-13): a treasury fed by dues, less what it
spends on the network. Its opinion of each character is a field on the character
(MOD-3). *(Board round: built)* For its board (MSN-7, SYS-23): each planet's store of prices
and sector risks, each planet's depot of unsold goods, what its loads at sea cost and the
fees owed on them, and the two averages its slippage is learnt from. A character also records
whether it has ever carried for the Authority.

### MOD-15 Sector risk `v1`

Per sector (SYS-19): the risk now, and what feeds today's update: raids, hostile
ship-days and patrol days. The truth that characters' risk facts approximate.

### MOD-16 Player `v1`

*(2027-01-02)* Whoever's playing (NET-6), in the order they joined: none in a world nobody plays. Each is a character like any other
(CHR-17, MOD-3) and what the world keeps for that player alone: the scrap they have off pirates' wrecks (MIL-31), the combat power of all
they've destroyed (CHR-23), what they've changed on each of their ships (MIL-37), what their lord asks of them and when the last such
matter closed (CHR-22), whether they've said they'd take a planet and the last one they lost (CHR-24), and what they've said as a lord or
a leader (CHR-24, CHR-25). *As built:* the world had one of these, loose among its own fields; now it has a list of them. *(2027-01-02, later)* Everything the
game asks or tells the simulation about a player says which: every function of `stage.hpp` and `port.hpp` that's a player's takes that
player's character, and does nothing, or answers as for nobody, for anyone who isn't one. `stage::join` adds a player, and
`stage::start_over` gives one a new character. Inside, whatever counted "the player" with an army, in a vote or for a prize counts each
player who's there. The binding's methods are for the first player, as one game by itself needs, unless they're called through `call_for(player, method, args)`,
which is how a server says whose each is. `add_player` is one more player, and `players` the list of them.
