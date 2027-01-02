# Military (MIL)

Commanders and what they cost, how planets defend themselves, how armies form and move,
how invasions and sieges resolve, and how combat away from the player is decided.

## Commanders

### MIL-1 Commanders `v1`

A **commander** is a character with a fleet (CHR-1). Commanders aren't nodes of the
faction tree; they attach to it by a contract with a governor (REL-11). Commanders want
to grow in power and get more ships, bounded by how much money they can make.

*(proposed, roles round)* **A governor with a fleet is a commander too** (MIL-20). Titles
are derived, not roles: an **admiral** is a governor with a fleet, and a **grand
admiral** is one with vassals.

### MIL-2 The stipend `v1`

A sworn commander is paid a **stipend** by their governor. It's compensation the
commander spends on ships they own (CHR-8) and on munitions. The governor controls how
much a commander can spend; the commander decides how. **Governors set fleets' overall
objectives** (attack, defend, join an army); **commanders make the tactical decisions**
in service of them. A war costs a governor the stipends it pays out. A commander who
serves well keeps or grows their stipend.

*(proposed, war and fealty round)*
- **The stipend follows fleet power and reputation.** It grows with combat power, as
  now, and with reputation (REL-7) on a curve that levels off, so a famous veteran
  earns up to about twice an unknown's rate for the same fleet, not ten times.
  Reputation needs a real worth to the employer, or governors will hire unknowns.
  *(proposed, roles round)* It has one: it weighs in the commander post's fitness
  (CHR-20).
- **Commanders choose; nobody orders them.** A governor's objectives are posted as
  missions on its board (CHR-10): defend here, join the siege of X with a muster at Y
  by day T. The commanders it pays, and any it has borrowed (MIL-3), choose among them
  by value:
  - for: the kills (MIL-18) and spoils (MIL-19) they expect;
  - against: the expected loss of their own ships (their believed chance of losing ×
    their fleet's value) and the travel;
  - and the stipend they lose if their employer's planet falls, since capture ends
    the contracts it paid (SYS-13). This is why a commander defends its employer
    without a rule saying so.

  Declining every objective the employer posts is a small bad deed (REL-3), not a
  breach. A commander's choice is which objective to take and how to fight it, not
  whether to work.
- *Why:* every other character chooses its work (CHR-1, CHR-10); a forced mission would
  be the one exception, and a player serving as a commander can always say no.
- *(armada round: built)* **Armadas replace objectives and purses** (MIL-28). A commander on
  a planet's payroll guards it, patrols nearby sectors (MSN-6), joins armadas, and answers
  other planets' calls for help (MIL-26). It weighs an armada's wage and its share of the
  prize against the fight, and against its own planet falling while it's away. While it's
  with one, the leader pays it and its planet doesn't; it keeps its post. The purse below is
  kept for the record.
- *(proposed, tuning pass 2026-10-24)* **An objective carries a purse,** like any mission
  (MSN-2), so offering one is a strategic decision and not a weekly notice.
  - **Size:** a share of what the target is worth to the governor, paid on success and
    split by strength × days in the siege.
  - **Price:** the purse starts low and rises while that brings more commanders in, up
    to a ceiling. The budget counts the ceiling as the campaign's cost, so only targets
    worth the price are attacked.
  - **Declining an offer costs nothing,** which replaces the small bad deed above.
  - **A campaign nobody joins is abandoned,** and the planet waits a while before
    offering another.
  - **A vassal is paid the loan fee only** for the commanders who take the objective.
  - *(tuning pass, part 2)* **The purse is held from the moment it's offered,** and goes
    back to the treasury if the campaign fails. A planet can't offer more than it holds,
    the same way a mission's payout is fixed when it's taken.
  - *Why:* in stage 2 an objective paid only what a commander might pick up in kills
    and spoils. About 90% of offers were declined, each one a bad deed, and war still
    cost the governor little.

### MIL-3 Serving the liege `v1`

When a liege raises an army from its vassals, **the liege pays the stipends of the
vassals' commanders while they serve**. So the vassal isn't paying for its liege's war;
its cost is a home left less defended. The commanders want to go, because campaigns are
how a commander wins a planet (FAC-9).

*(proposed, war and fealty round)* **Serving another governor is a loan of the service
contract,** in either direction, for a duration:
- *(armada round)* **Only relief is a loan now.** Nobody borrows commanders for an attack: an
  armada hires them itself (MIL-28). The first bullet below is kept for the record.
- **A liege borrowing a vassal's commanders** sends a request: the stipend it will take
  over, a fee to the vassal (`loan.fee_months` of the stipend), the muster point and a
  deadline. The vassal grants or refuses; refusing is a bad deed (REL-10). This replaces
  the vassal's yes-or-no answer to a call to arms.
- **A vassal borrowing its liege's commanders** for relief (MIL-11) takes over their
  stipend and spends favour: the liege's opinion of it falls a little (`deed.relief_used`).
  A fee on top (`loan.relief_fee`) starts at 0.
- **What's lent is the employer, never the ships.** The commander keeps its fleet and
  its own choices (MIL-2): during the loan it picks among the borrower's objectives.
  Governors still don't own or lend hardware (CHR-8, REJ-12). *(proposed, roles round)*
  A governor's own fleet has no service contract to lend. A liege asks a governor to
  bring it with a mission instead (MSN-12).
- **The governors agree the transfer; the commander doesn't.** Its service contract
  allows it, so it isn't asked a third time. It's still free to end the contract
  (REL-8).
- **A loan ends on its own terms:** its purpose done (the army disbands, the siege
  lifts) or `loan.max_days`. The commander goes home on its own; nobody has to tell
  anyone (INF-16).

*Why:* the same deal covers both directions, makes MIL-3's payment explicit, and gives
raising an army a political cost and a courier delay: a liege with disloyal vassals
can't raise a big army quickly.

### MIL-4 What a fleet costs `v1`

- **A running cost** (CHR-9): every ship has to be maintained, crewed and refuelled
  (ECO-11).
- **Munitions** are a small, set refill cost after a battle, paid on landing at any friendly or
  neutral planet, which has as many as the fleet needs. A money sink in v1 (ECO-6).
- **Ships trickle in:** planets produce them slowly, almost magically, for recruitment,
  like Mount & Blade's units, drawn from the planet's culture (WLD-18). Buying one is a
  money sink in v1.
- **Equipment** is sold by outfitters for money, outside the economy, in v1.

*(proposed, war and fealty round)* Bounties (MIL-18) pay a commander back for what war
costs it; munitions aren't charged until bounties show whether they're needed.
*(Tuning pass, part 2: they are.* With purses, bounties and spoils, war money piled up
with commanders. Munitions are charged, kept small: about a tenth of a month's stipend a
battle.)

*(proposed, money round part 6: built)* **Ships and munitions are parts** (PRD-1,
ECO-6). A ship is worth its price in parts at their base price, a refill its cost: the
buyer pays the planet it's at for them, at that planet's price and tax, and pays the
insurance premium (CHR-21) on top. What the planet's stock lacks is rushed in at
`price.max` of the base price, a sink, so a fleet refits where parts are stocked. A
yard's sales raise its parts reserve, so it bids for more.

*(later)* Equipment comes into the supply chain (PRD-13); the player's missiles are
finite in a magazine and restock depends on a planet's stock.

### MIL-5 Planetary defence `v1`

A planet has **static defences** (guns, missiles, torpedoes that fire at any opposing
ship in range) and a **security force**.

- **Static defences** *(proposed)* scale with what the planet spends on security.
- *(proposed, round 3)* **Defence is bought in proportion to income,** not in fixed
  amounts, so a rich planet's spending is on the scale of its wealth. Money beyond a
  reserve makes a governor value defence more: in war, deep treasuries drain into fleets
  and guns. Ships destroyed and planets lost are where that money finally leaves. The
  share of income spent depends on threat, reserves and the ruler's boldness, not on how
  rich the planet is (round 3: valued by income, the richest overspent into debt).
- *(duty round: built 2026-12-23)* **Pirates are a threat too:** where they make a sector dangerous, its planets value defence
  more. They had counted only enemies at war and armies coming, so rich lodes beside an enclave hired few commanders.
- *(proposed, money round part 6: built)* **Security runs on parts.** The month's
  security spending buys parts at the planet's own price, drawn from its stock a day at
  a time; the treasury pays only to restock them. Dear parts buy less defence, and a
  planet without them lets its defence run down. A rich planet's spending on defence
  becomes income for the planets that make parts.
- **Routine patrols are procedurally generated**, not characters. The planet's patrol
  upkeep (ECO-4) is the budget line that sets how strong they are.
- **Planets may post paid security missions** for the player and NPCs. *(proposed, boost
  lane round)* Including a short one to clear an ambusher from the planet's gate (WLD-9).
- *(proposed, siege round: built)* **Static defences come in two layers:** **stations**,
  with less health and more fire, and the planet's own **planetary defences**, with more
  health and less fire. Their levels set both (MIL-25). Each fires by the health it has
  left, and is rebuilt with parts, so a planet without parts rebuilds nothing. "There's a lot I can do with this in the actual game with different weapon
  types and setups."
- A typical planet can defend itself but can't field enough force to take a defended
  neighbour alone.

*Why:* patrolling is boring for the player and not a sensible career for an NPC.

*See:* CHK-6 (defence numbers are a first-class lever).

### MIL-25 Defences are built, not rented `v1` `proposed`

*(market overhaul, stage 3: built; replaces security spending's part in MIL-5)* Stations and
planetary defences are projects (PRD-21). Their level sets their full strength, nothing
decays, and parts are needed only to repair damage. Monthly security spending covers
patrols alone.

- **Capitals start the sim with very high levels,** and planets of high-ranking lords with
  more than others. The capital's triple defences (`defence.capital`) go.
- **A pirate planet builds only defences,** at a lower rate.
- *(armada round: built)* **Walls are worth four times what they were** (`defence.per_level` 24,
  was 6), take a quarter of the parts per unit to repair, and every planet starts with five
  levels of each layer (was one). *Why:* fleets of eight ships took planets with walls of 12
  alone; hundreds of planets fell a year and the galaxy shrank.

*(proposed, as built 2026-12-25; replaces the ring of towers)* **On screen the stations are docking stations,** the human's design. Each is two
upright columns with a turning gun turret at both ends, joined by a bridge near the top and one near the bottom.

- **How many:** 2 at a planet with weak defences (stations at level 5 or under), 3 in the middle (6 to 9), 4 at a strong one (10 and over). A moon has
  one fewer. In a fresh v1 world that's about 74, 17 and 11 of 102. The richest planets have 4, though not every planet with 4 is rich.
- **Every ship docks at one,** the player's too. Only an escape pod comes down on the planet. The bay between the columns holds four large
  ships, two over two. A small bridge out from each column holds four small ones. *(2026-12-30, the human's)* Only warships, capital ships and the two
  bigger sizes of merchant ship are large: haulers and freighters, heavy or not. Shuttles, scouts, fighters and gunboats are small. ~~Anything over 9 m tall was
  large, a lattice shuttle too~~; ~~only the heavy hauler and the heavy freighter were, of the merchants~~.
- *(2026-12-26, the human's)* **Height hardly matters to a small ship docking,** as it's the hardest thing to judge from behind one. Anywhere up to 95 m over or under
  a side bridge will do, and the ship moves over its slot and then down or up into it. If a slot is taken it goes to the free one beside it.
- **If there's no free slot,** a ship tries another station, or waits off the planet. When someone's waiting, whoever has been docked longest goes down to
  the ground. A slot is kept for the player, or made for them, while they're near.
- *(2026-12-26; replaces "scenery until sieges")* **Every level of stations is two towers,** one on the side a siege comes in from and one on the
  far side. The human: "each tier of defense adds more towers. These are spaced in all directions but more vertically flat." The docking
  stations' columns are the first of them, and the rest stand alone, farther out. Every level of planetary defences is a battery on the
  ground on each side.
- *(2026-12-26, after the human flew it: "towers provide too much visual clutter")* **A tower on its own is only its turret,** a ball about
  20 m across, 820 m over the surface (600 m at a moon), each as far from the others as there's room for. *(2026-12-30, the human's: they
  tended to form a ring)* They stand up to 37° over and under the planet's middle, up from 23°, so all together they're still wider than tall. One is worth as much as a column with its two.
- *(2026-12-26, the human's)* **Batteries stay under the ground until the planet is besieged,** then come up, and go down after it.
- *(2027-01-02, the human's: built)* **The towers shoot at pirates,** siege or not, unless the planet is the pirates' own. ~~Their guns fire only in a siege.~~ They reach about 1,800 m from a
  planet's surface and 1,550 m from a moon's.
  - **Unnamed pirates (PIR-20) fly into it** after whoever they're chasing, and one crossing is shot at too.
  - **The simulation's pirates know better.** They lie in wait outside the guns' reach. They don't attack a player who's under the guns, and one that was already after the player waits outside for
    25 seconds and then gives it up. What's in their bays waits with them.
  - *(proposed)* **A named pirate going quietly about its business isn't shot at,** as nobody knows it for one: it has to be able to land with what it smuggles (PIR-12). In a fight, it is.
  - *(proposed)* **Nobody shoots back at the towers,** which can only be hurt in a siege (MIL-10). The batteries stay in the ground.
- **Nothing docked can be hurt.** Small drones fly between the ground and the
  stations, for looks only.

### MIL-6 Hiring commanders `v1` `proposed`

A governor choosing a commander weighs what they can afford, the candidate's fleet power
and their opinion of the candidate.

*(armada round: built)* **At war, a commander is also worth the planet it helps keep:** how much
it lowers the chance that the strongest armada the planet's enemies could send takes it, ×
`value.invade_months` of its income, over `value.fear_months`. The planet may spend its reserve
on this.

*(proposed, roles round; answers OPN-15)* **Commanders are an open market.** Candidates
are scored by the commander post's fitness function (CHR-20). A governor hires zero to
many, each one a budget unit funded when its value clears its cost (ECO-8), so the bar
rises as the budget tightens. Zero is a valid state, and the governor's own fleet is
the baseline (MIL-20). It decides weekly, with the budget.

### MIL-20 The governor's own fleet `v1` `proposed`

*(roles round)* A governor keeps and sails the ships it owned before taking the planet
(CHR-8). Seeded governors start with a fleet of their own (CHR-7).

- **It commands like any commander** (MIL-1, MIL-2). It sets its planet's objectives
  and may take them itself. It joins the armies it commissions (MIL-9) and takes the
  missions its liege offers (MSN-12).
- **At home, it defends.** Its fleet fights for its planet beside the commanders it pays.
- **It's paid like any commander:** the governor pays itself a stipend out of the war
  and defence share (MIL-2), and keeps its own bounties and spoils (MIL-18, MIL-19).
- **The planet's static defences and patrols stay the planet's** (MIL-5). Only the fleet
  is the governor's.
- **The fleet dies with its commander:** the governor is the last ship lost (MIL-13),
  and then its pod rolls (CHR-15). A governor who dies is succeeded (FAC-17).
- **While it's away,** its steward runs the planet (FAC-16). With no steward it stays
  home.
- *(2026-12-26)* A seeded governor starts with a warship, and one with vassals a capital ship (MIL-30).
- *(proposed, tuning pass part 3)* **It buys ships like any character** (CHR-10),
  the warrior's line, and rebuilds a lost fleet from its insurance and savings (CHR-16, CHR-21).
  *(as built)* Only an armed fleet defends: a governor or commander left with an unarmed
  hull doesn't hold its planet against a siege.

### MIL-21 A patron outfits its commanders `v1` `proposed`

*(commander path round)* **Replaced by the signing bonus (MIL-23).** The human: "I
prefer having a wage or bonus over patronage/being given a ship because it gives the
correct level of agency to reach role." The text below is kept for the record.

*(proposed, wealth round: built)* A planet's money can grow its commanders' fleets, not
only pay them. The human: "with the backing of a rich planet they should be able to
afford to hire a fleet over time… the point is to have a system that cascades smoothly."

- **Each week, the next gunboat of each commander it keeps, and of the governor's own
  fleet,** is a budget unit (SYS-5), bought at the planet's own market as parts (MIL-4):
  added while the fleet has room, else replacing its cheapest ship a tier up (SYS-8).
  The commander must be at the planet, and the planet not besieged.
- **Its cost** is the ship less the replaced hull's resale. **Its worth** is the power
  it adds, valued as a commander's power is (MIL-6: the share of income a unit of power
  is worth, × threat × hoard), less the larger stipend it then earns (MIL-2), over
  `value.outfit_months` (12).
- **It's paid only out of the spare treasury,** money beyond the planet's reserve
  (SYS-5): a hoard becomes ships, and no planet strips what it needs to run.
- **The ships are the commander's,** insured (CHR-21). One who leaves service keeps
  them, and is a stronger candidate for the next patron.
- *Why:* commanders' fleets were held to what their stipends could buy, about 20
  months for a second tier-1 gunboat, and most served 3 to 9 weeks. A rich planet's money
  could only become walls (MIL-5), which grow with money while no army does.
- *Found (4 seeds × 5 years):* about 4,000 ships bought for 500M; the world's money fell
  from 331M to 110M, the richest tenth's yearly gain from 26M to 13M; static defence
  fell by 40%. Military spending at peace rose to 27% of net income (CHK-26c's band is
  10% to 20%). On its own, with the purse budgeted at its most (MIL-9), it halved
  conquests: hoards spent on ships couldn't then hold a campaign's purse.

### MIL-22 A planet hires for the war it wants `v1` `proposed`

*(armada round)* **Retired: replaced by armadas (MIL-28).** Planets no longer pay for attacks,
so they no longer hire for them. The text below is kept for the record.

*(proposed, ambition round)* The human: "rich planets hire more fleets and actually try
to take over planets… the idea is to create a more game of thrones type setting where
everyone is trying to become more powerful."

- **A commander is worth what it would help take,** not only what it defends (MIL-6).
  Each week the budget (SYS-5) finds the planet's best target, the one with the most to
  gain once the odds are counted (MIL-9, MIL-19): an enemy at war, a pirate planet, or,
  **at peace, a planet of a neighbouring faction it would vote to fight** (DIP-4). It
  prepares for the war it wants.
- **The power that target needs is what it's worth:** a unit of power is worth the prize
  × how much it raises the chance of winning, over `value.offence_months`. So power
  counts most just below `army.min_win` and least once the odds are safe, and a planet
  stops hiring when the war it wants is won on paper.
- **Ordinary limits hold:** stipends are running costs (MIL-2), the reserve stays (SYS-5),
  and outfitting (MIL-21) grows the fleets it keeps. *(commander path round)* The
  signing bonus and the wage do now (MIL-23).
- **The commanders it's gathered vote for war** (DIP-4's idle commanders). If the
  faction won't fight, they sit idle, and the planet resents it (REL-3, FAC-19).
- **A war chest:** it counts only while its spare treasury holds `value.offence_months`
  of the stipends of the commanders it would keep for it, so only a hoard hires for war.
  *(built)*
- *Why:* the budget valued commanders only for defence, which pays less with each one
  hired. Past that point a rich planet had nothing to buy, so its money piled up: the
  richest tenth held 65% of planet money after the wealth round.
- **The war's worth isn't diminished per unit** (SYS-5's d^k): the odds already level
  off as power is added, so the k-th commander's share of the war counts in full.
  *(commander path round)*
- *Found (4 seeds × 5 years):* about 1,800 commanders a run were hired with a war in
  view, but commanders at any time rose only from 237 to 250 and the richest tenth's
  share fell only to 63%. *Corrected (commander path round):* this was first read as
  a shortage of people. It isn't, mostly. Seven of the twelve richest planets had 32
  to 54 willing candidates nearby and kept 2 to 12. The budget stopped them: it
  diminished the war's worth per unit as well as through the odds, so it counted twice.
  The other five are isolated and have nobody near to hire. About 520 characters
  couldn't be hired at all, being unarmed (MIL-23).

### MIL-23 Signing on: a bonus, then a wage `v1` `proposed`

*(proposed, commander path round; replaces MIL-21)* The human: "Maybe rich planets can
hire established commanders and poor planets can hire a character to be a commander. On
hiring there is a bonus that can be used to buy a better ship potentially and the wage
itself of being a commander will let the character buy more ships and a bigger fleet
over time… it gives the correct level of agency to reach role. This will then provide a
path up for commanders."

- **Anyone can be hired,** armed or not. An unarmed character is hired for what it will
  be, not what it is.
- **A hire is paid a signing bonus once,** in cash: the price of a gunboat where
  it is. A commander who stays isn't paid it again; one who's hired by a new governor
  is, so each move comes with a ship's worth of money.
- **The money is the commander's.** It spends it by its own rule (CHR-10). A commander's
  trade is fighting, so it buys gunboats. *(as built)* An unarmed NPC buys its first
  gunboat with it at once; an armed one adds it to its savings and buys when its rule
  says (SYS-8), which may be a better ship. The player can do as it likes.
- **In the budget** (SYS-5) an unarmed candidate is valued at the power that gunboat
  gives it, an armed one at its own. Each costs its stipend plus the bonus spread over
  `hire.bonus_months`. The bonus is paid from the treasury in full; a planet that can't
  pay it hires an armed candidate without one and passes an unarmed one over.
- **It accepts** if the stipend plus the bonus spread the same way beats what it makes
  on its own (SYS-9).
- **The bonus buys a term** of `hire.bonus_months`. The planet keeps the commander that
  long, paying it before any other spending, unless it can't pay; no other planet
  lures it away meanwhile (MIL-24). After the term it's kept or let go week by week as
  before.
- *(as built)* The first version paid the price of the hire's next gunboat. For an
  established commander that was the next tier up, up to 600k, and it cut commanders
  from 250 to 170 (milestones.md). Without a term, half of all hires were let go
  within two weeks: paying for commanders drew down the spare treasury the budget
  sizes its spending on, so it let them go and hired again later, paying a new bonus
  each time.
- *(tried, sweep round)* A 3-month term for every commander, as sworn scouts have, cut
  commanders by a third and quadrupled lures: each move paid a new bonus. Dropped
  (REJ-45).
- **From then on the wage grows its fleet** (MIL-2): the stipend is income, and the
  commander buys more gunboats with it. A governor's own fleet gets no bonus; it buys
  from its self-stipend and savings (MIL-20).
- *Why:* MIL-21 let a patron choose and buy a commander's ships. A bonus and a wage
  give the same money to the character, which decides. And 520 characters (about a
  quarter) had no way in: an unarmed character couldn't be hired and couldn't afford a
  gunboat.

### MIL-24 Rich planets outbid `v1` `proposed`

*(proposed, commander path round; builds FAC-4's "a rich rival can lure commanders
away")*

- **A planet pays the standard stipend (MIL-2) unless it must outbid.** Another
  governor's sworn commander is a candidate too: it's offered its pay ×
  `hire.lure_margin`, if that's no more than `hire.bid_max` × the stipend, and leaves
  for it with its fleet and a signing bonus (MIL-23). The budget weighs the higher pay
  like any cost, so only a planet that values the commander that much bids.
- **A lured commander keeps its higher pay** while it stays, within the same cap. Its
  old governor can lure it back the same way.
- **Not lured:** commanders on a mission, in an army, on loan (MIL-3) or serving the
  term of their bonus (MIL-23).
- *Why:* the stipend was the same per unit of power everywhere, so a commander went to
  whichever planet asked first and money bought nobody better.
- *(as built)* A first version bid every commander's pay up to half its worth to the
  planet. Every planet then paid its commanders about twice as much, which isn't
  outbidding.

## Armies

### MIL-7 Intent and action `v1`

Forces gather into **armies** before a major operation, as in Bannerlord.

- **Intent** is the strategic objective ("invade planet X"). It's set when the army
  forms, telegraphed (a scout who sees the army learns it) and hard to overturn.
- **Action** is what the army is doing now in service of it: moving, fleeing a larger
  force, refuelling, attacking a vulnerable target on the way. Actions change freely.

*Consequences:* an army's position goes stale fast but its intent stays valid (INF-5).
The muster is the earliest warning, for whoever can see deep into enemy territory. The
army's exit gate is a strong clue to its target. The player can shape an army's actions
without changing its intent: harassing it, hunting its scouts, baiting a detour.

- *(proposed)* Aborting (after losing a commander, or seeing an overwhelming defence) is
  cheap. Retargeting costs time, cohesion and the commander's reputation.
- *(proposed)* An army pursues a side target only if the delay is small relative to its
  intent.

### MIL-8 How armies move `v1`

Along the Lattice, off at the nearest exit to the target that will let them out
(WLD-13), then through open space. Armies never bail out.

### MIL-9 Invasions `v1`

*(armada round: built)* **Invasions are armadas now (MIL-28):** anyone with a fleet can lead
one, out of its own money. Two rules below still hold: invasions are only against factions at
war and pirate planets, and only at a believed chance of `army.min_win` or better. The rest
is kept for the record.

An invasion is an army **commissioned by a governor**, made of the fleets of the
commanders sworn to that governor and of the commanders of its vassals (serving under
MIL-3). In practice only governors with vassals can muster enough. Invasions happen only
against factions at war (DIP-6) and pirate planets. Whether and where to invade is a
budget decision on believed value against full cost, aftermath included (ECO-8).

*(open)* How the target is picked and when an invasion launches (OPN-17).

*(proposed, war and fealty round)* **An army is whoever joins.** The commissioner posts
the invasion as an objective with a muster point and a deadline, borrowing vassals'
commanders first if it wants them (MIL-3). Each commander it pays or has borrowed
decides whether to take it (MIL-2). At the deadline, whoever has arrived marches.
Joining a well-supported siege is attractive with no rule for it: the expected loss in
a big army is small.

*(proposed, roles round)* The commissioning governor's own fleet joins the army too
(MIL-20).

*(proposed, wealth round)* **A campaign raises its whole branch, and only for a fight it
believes it can win.**
- **It calls every planet below the commissioner in its tree,** not only its direct
  vassals (`army.branch_calls`), and reaches targets within `dip.border_days` of any of
  them. A root's campaign raises the faction. Each lender still grants or refuses its
  loan (MIL-3).
- **It's planned only at a believed chance of winning of `army.min_win` (0.5) or more,**
  for planets and gates alike. *Why:* a big prize made a hopeless campaign look worth it
  (chance × prize), so armies wasted themselves on fortresses they couldn't take.
- *Found:* conquests rose by a third (84 to 120 in 5 years), but no faction believes it
  can take the richest planets, whose walls grow with their money (MIL-5). They're left
  alone now rather than besieged in vain.

*(proposed, wealth round: built)* **A campaign is budgeted on a purse it can raise.** The
budget weighs a campaign at its stipends plus `objective.budget_purse` (0.1) of the
target's worth as its purse; the commission then sets the purse from
`objective.reward_share` up to `objective.reward_max`, as far as the treasury holds after
the week's other spending (MIL-2).
- *Why:* the budget counted the most the purse could come to (0.3 of the worth) and
  needed it in hand, so 92% of campaigns worth fighting went unfunded for want of
  money, though the commission would have offered less: a planet with a fleet but no
  hoard couldn't campaign at all.
- *Found:* at the opening purse (0.02), campaigns tripled, conquests rose by more than
  half (122 to about 195 in 5 years), and world growth fell to ×1.22; at 0.1, with outfitting,
  conquests are back to about 130 in 5 years (from 122), the richest planets fall two or
  three times a run (from under once), and growth is ×1.36.

### MIL-10 Sieges `v1`

An attacked planet fights with its **static defences and its defence fleet** (the
commanders sworn to its governor who are present, and its patrols). **Destroying both is
the attacker's victory, and it takes time.** While the siege runs, the faction sends
defenders if it has been told (MIL-11).

- *(proposed)* The siege resolves in rounds of the combat formula (MIL-13); how long the
  planet holds out is its defensive strength against the attacker's damage per round.
- *(proposed)* A planet whose commanders are away serving their liege is more exposed.
  That trade-off needs no extra rule.

- *(proposed, siege round: built)* **A siege wears defences down over days.** The
  stations go first, then the planetary defences; when both are gone the planet falls.
  Each day a layer loses a share of its full health by the attacker's strength against
  the defenders', up to `defence.pace`, so even an overwhelming army needs days and a weak
  one wears it down slowly. Defending fleets fight beside the layer under attack, and the
  two share the damage. "As siege defenses take heavy losses, the attackers' rate of loss
  will be less" follows from fire depending on health.

- *(hold round: built)* **Outmatched defenders stay under the planet's cover** rather than fighting in
  the open the moment a siege starts. They fire from there at `defence.cover_fire` of their strength,
  and take only a share of a fight's losses: `defence.cover_whole` while its defences are whole, rising to
  `defence.cover_bare` as they fall. The human: "have defenders willing to join a losing fight. Even with
  losing odds they will have the cover of natural planetary defenses."
- *(hold round: built)* **The cover only fits so many:** a fleet as strong as what the defences still
  fire (× `defence.cover_room`), and one level's worth besides. The rest of a bigger one is in the open.
- *(hold round: built)* **Once they'd win, they come out and fight,** beside the planet's own fire. When
  the last defences fall they make a stand if they'd stand at all (MIL-13), else the planet is taken.
  A fleet beaten in the open and still alive goes back under cover.

- *(2026-12-26: built)* **What a siege destroys stays destroyed.** Defences fall a level at a time. If the planet holds out,
  each level lost takes a project to put back (PRD-21). A siege that follows comes in where the last one left it open.

*(2026-12-26: built, the human's design; settles OPN-4)* **A siege near the player is fought out on screen.** The human: "The attacker goal is to
destroy a wide outward cone of towers so they can get in range to bombard the planet defenses directly. The goal of the defender is to
inflict such heavy losses that the attacker gives up and leaves."

- **The besiegers come in from one side,** and only the towers on that side have to fall.
- **Their big ships** (warships, capital ships and the like) stand off and trade missiles with the towers and with the defenders' big ships.
- **Their small ships** go in close, at the defenders' small ships and the towers, and draw the towers' guns so that the missiles get through.
- **The towers** have a turret at each end that tracks only so well. It shoots at small ships first, and at missiles when there are none in reach. They also
  fire slow, unsteered missiles at big ships.
- **The defenders' small ships** go for the besiegers' small ones first, then the big ones. Their big ships trade missiles from among the towers.
- **A badly hurt small ship goes for repairs,** if it lives to get there: the planet's at a dock, paid for by its treasury, the besiegers' aboard a
  big ship, paid for by its owner, and one from a bay back to its own ship. It's out again within half a minute. If whoever pays can't, it fights on.
- **Once the near towers are down** the big ships come in and bombard the batteries, which fire back. With those gone and nobody left
  to stand for it, the planet falls (MIL-12).
- **Whether the besiegers give up** is the simulation's own rule, asked every second.
- **The player** is on a side from the start if they serve with the besieging army, or with one helping the planet. Anyone else takes a side by
  asking or by firing, and it's remembered for that siege. The other side's ports are shut to them. Their small ship is mended
  beside a big one of their side, at their cost.
- **What's destroyed on screen is destroyed in the simulation,** at once. If the player leaves, it goes on from what's left. A player arriving
  mid-siege finds it in progress (MIL-13).
- Away from the player a siege is still the daily rounds above, with cover standing in for repairs. A siege of a gate isn't
  fought on screen yet.

### MIL-11 Calls for help and relief `v1`

A planet that learns of a threat (from its scouts, INF-9) sends couriers up the fealty
tree asking for help (INF-8). The liege sends forces back along the Lattice. **Which
vassal is helped first, when several call at once, is the liege's opinion of each
(REL-2).** A relief force that arrives fights the besiegers.

The timing race is the core of defence: the invader's open-space crawl from the nearest
allowed exit, against the defender's detection, scout return, courier run and
reinforcement travel (INF-12).

*(hold round: built)* **Whoever comes helps hold the planet** (MIL-10), so relief doesn't have to beat the
besiegers alone: it goes when it and the planet together stand a chance of a third.

*(proposed, war and fealty round)* **Relief is a loan from liege to vassal** (MIL-3): the
call for help is the request, the liege lends commanders, and their arrival is the
answer (INF-16). The vassal takes over their stipend while they serve and spends
favour. The commanders lent still choose how to fight (MIL-2), and their own stipend is
at stake in the faction's planets too.

### MIL-26 Any free commander may answer `v1` `proposed`

*(market overhaul, stage 5)* A besieged planet's call for help also reaches every free
commander of its faction who hears the news. Each weighs the pay, the danger, the distance
and its opinion of the governor. Coming is a `help_sent` deed. Staying away costs nothing:
it isn't sworn to that planet.

*(armada round: built)* **Sworn commanders and governors may answer too.** The besieged planet
hires them by the day out of its treasury, at a wage as high as it can pay for a force that
matches the besiegers (`armada.wage_min` to `armada.wage_max` × the stipend). They gather at the
nearest planet of the faction for `armada.rally_days`, or until they match the besiegers, and
sail if they stand a fair chance (a third, as for relief, MIL-11) beside what the planet has
left. A gate under attack calls the same way. The liege's relief is separate, and still comes
first up the tree.
- *Found (3 seeds, years 2 to 5):* about one call in 17 sets out. Few hear, decide and gather in time.
- *(hold round: built)* **To a planet, they go straight there,** each on its own, for as long as it's
  expected to hold out, and hold it with whoever's there (MIL-10). Only a gate's helpers gather first:
  it has nothing to hide behind. About one call in three now brings somebody.

### MIL-27 Starving a planet out `v1` `proposed`

*(market overhaul, stage 5)* An army may blockade a planet instead of storming it. It stays
out of range of the defences and stops all trade and migration, so the planet lives on
what it makes badly and can't import parts for repairs. The army loses few ships, but
pays its stipends all the while and gives relief time to come. Its leader picks whichever
looks cheaper. The planet still has to be stormed to fall; surrender is *(open)*.

### MIL-28 Armadas `v1` `proposed`

*(armada round: built; replaces MIL-9's campaigns, MIL-2's purses, MIL-22)* The human:
"Governors should lose money through military action… any fleet commander could do it.
Commander sends out a mission to escort him as an army."

- **Anyone with an armed fleet can raise one:** a governor with a steward to leave in charge, a
  sworn commander, or a free one that the planet's faction thinks no ill of. The leader sails with it.
- **The mission is "escort me", paid by the day out of the leader's own money.** The wage is a
  multiple of the stipend for the member's fleet, the least that brings in enough
  (`armada.wage_min` 1 to `armada.wage_max` 3). Governors lead most of the big ones because they
  have the money, not because a rule says so.
- *(armies round: built)* **Against an enemy, the faction's treasury pays half the wages**
  (`armada.faction_share`, FAC-23), while it has more than it owes in bounties. The leader pays the
  rest, so it still risks its own money. Against pirates the leader pays it all.
- *(armies round: built)* **A leader counts on everyone who'd take the wage** (`armada.turnout`), **and closes
  its list** at `armada.enough` × the strength it planned for. Before, leaders counted on half, saw most
  targets as too strong, and then broke up because too many came to pay.
- **Word goes out to the faction's planets.** Whoever comes in `army.muster_days` is in. The
  leader then looks again at what it can take with who came. If nothing is worth it, or it
  can't pay, everyone goes home, and it waits `armada.retry_days` before trying again. A fleet
  strong enough alone sets out at once.
- **Straight in, or the gate first.** The leader compares both plans for every target in reach:
  - *Straight in* is quicker, but help comes along the Lattice while the siege runs.
  - *The gate first* (MIL-17) shuts the Lattice to help, which must then cross open space. It
    adds a second fight, the time to take the gate, and the crawl from the gate to the planet,
    since the armada can't hop back either. All that time costs wages.
  - The planet knows at once when its gate is attacked, and calls for help (MIL-11, MIL-26).
  - Neither always wins; a test holds the simulation to it.
- **What it earns:** kills (MIL-18), plunder (MIL-19), and a bonus owed by the root for a planet
  or a gate taken (`bounty.planet_months`, `bounty.gate_months` of its income), split by strength ×
  days in the siege. A gate has no money of its own to plunder.
- *(armada round, part 2: built)* **Its people are bound to the leader until it's done paying them,**
  not until a planet falls. After a capture they stay on for one to four weeks to cover the planet
  (MIL-12). After that, or a gate's blockade, the leader looks again from where it stands: on to the
  next target, or paying everyone off there.
- *(hold round: built)* **An armada may turn back to save a planet.** Wherever it stands, or between legs
  of its trip, its leader hears of sieges of its faction's planets as the news reaches it. It goes if
  that's worth more than what it's doing: bounties on the besiegers, the bonus below, and its own planet or
  a vassal's. It needs to get there in time, and a chance of a third beside the planet's own defence. It's
  the leader's choice, never an order.
- *(hold round: built)* **Saving a planet pays what taking one does** (`bounty.planet_months`), from the
  faction, split by strength among everyone who came to help.
- *(hold round: built)* **A leader counts the armada covering a planet** among its defenders. Before, 47% of
  sieges ran into one nobody had counted.
- *(hold round: built)* **A leader short of what it hoped for can wait,** a week at a time up to
  `armada.wait_days`, while its plan is still worth it and it can pay. Half of those that stood down had
  under 70% of the strength they hoped for.
- *(2026-12-30: built)* **Joining one is a way to a planet,** as MIL-3 says, and those deciding whether to go count that. The human: "change the logic so others feel more incentivized to
  join fleets." To someone with no planet it's the chance of governing the one they take (`armada.seat_chance` × their share of the strength). To a lord it's the chance of it going to them
  (`armada.lord_chance`), which is slim. Both are set to what was measured, so nobody goes on a false hope.
- *(2026-12-30: built)* **The wage is what brings people in for where it's really going.** The leader used to ask what they'd want for its first idea, and then often went somewhere else, for which it was too little.
- **Who gets the planet** goes to the faction's vote (FAC-18), where the leader starts with a
  bonus. A leader with no planet stands for itself, and becomes its governor if it wins.
- **If the leader is lost,** the strongest fleet left takes command, and the wages. A leader who
  can't pay a day's wages breaks up the armada.
- ~~**A fleet holds up to 8 ships.**~~ *(2026-12-26)* A captain has at most 4 warships and capital ships (`fleet.max_ships`, SYS-8, MIL-30).
- *Why:* governors' own money had nowhere to go, and planets paid for wars their lords wanted.
- *Found:* see milestones.md, MS-8c.

*(proposed, as built 2026-12-25)* **The player can sign on** with an armada that's gathering, or one raised to break a blockade, at any port of
its faction that has heard of it, if their ship is armed and they're of that faction or none.

- **They're with it, not in it.** Their ship isn't in the simulation's rounds: what happens to it happens on screen (ARC-13). Its leader
  pays them by the day while they're within about half a sector, or on the Lattice when it is. They get their share of the spoils and
  the capture bonus by strength, like any member.
- **Its enemies are theirs** while they serve, and its own won't be hurt by their fire. The nearest few come to their help.
- **It gathers in a place of its own** off the planet, clear of the ground, drawn up in ranks facing the way it will go. The player's place among them
  is marked. If they stand by in port until it sets out, they're in that place, facing its way, when they take off.
- **It ends when the army does,** and they're paid off. Most armadas never set out, because too few came. Those days are still paid.
- **Walking out** before then, or five days away from it, counts as a failed job with its leader.
- **They can follow any of its ships** as they can a trader they're escorting (TRD-15).
- **During a siege** they fight in it, on its side (MIL-10).

### MIL-12 Capture `v1`

When the attacker wins a siege, the planet joins the attacking governor's tree by keep
or grant (FAC-8), gets a new governor (FAC-9), loses prosperity (FAC-10), and its gates
flip with it (WLD-13). *(proposed, round 3)* **Holding it is a choice:** the army's
commissioner weighs garrisoning the prize (the stipends, and its own home left exposed)
against the believed risk of losing it, and otherwise sends the army home. Border
planets are expected to change hands often in a war, a few times, not dozens. A pirate planet that's captured returns to its old production
(PIR-3). *(proposed, siege round: built)* It gets a tenth of its planetary defences back
(`capture.defence_kept`) and no stations; the new holder has to rebuild the rest.

*(hold round: built; replaces the stations part above)* **Half its stations and half its planetary defences'
levels survive,** rounded up, so a last level is never lost (`capture.levels_kept`). The stations left are
whole; the planetary defences still start at a tenth. The human: "the attacking fleet only comes in from one
side and destroys that half of the towers." *Why:* a planet with no walls fell again in about a day, before
any help could reach it. *(2026-12-26)* **The new holder has at least a first level of each,** even where there was none, and nothing left to repair.

*(armada round, part 3: built; replaces the choice above)* **The armada stays on for one to four
weeks while the defences are rebuilt**, whoever the planet went to:

- The human: "The fleet will stay in the area for some time (maybe 1-4 weeks dependent on the value of
  the planet captured with some random variance) to help defend as part of normal siege."
- **How long** goes by the planet's worth, its income and its gate: `capture.stay_min` for a worthless
  one, halfway to `capture.stay_max` for the usual one, give or take `capture.stay_noise`.
- **Its leader still pays it** (MIL-28), so it stays no longer than the leader can afford. A leader
  counts those wages before it raises an armada.
- **It fights any siege** beside the planet's own, and stays if it wins.
- **It catches whoever comes too late.** A fleet sent to save the planet that arrives after it has
  fallen is fought there, for the usual bounties (MIL-18), and goes home if it survives.
- The planet does the rebuilding; the armada only covers it. Nobody takes over the wages: the new
  lord might be far away.

- *(armada round, parts 3 and 4: built; to watch)* **A few planets changed hands over and over:** each
  capture halves the defence levels (PRD-21), down to none after three, and then there were no walls to
  rebuild. The armada's stay and a cheap first level of defences took captures from 719 to 217 over
  the same eight worlds (MS-8c). About a third of prizes still fell again within a month.
  *(hold round)* With half the walls left standing, one in fifty does (MS-8c).
  Keeping the levels at capture barely helped over 300 days (350 captures
  to 299), though an earlier 2.5-year trial of it looked much better.

### MIL-17 Gate attacks and blockades `v1` `proposed`

An army at war can attack an enemy's **gate** (a group's interchange) instead of a
planet. It's a cheaper objective than an invasion: it cuts the enemy's trade and
reinforcement without taking territory.

- **Defence:** the gate has static defences of its own, a share (`blockade.defence_share`)
  of what its holder's two layers give (MIL-25), so it's a little easier to take
  than the planet. Any force garrisoned at the gate fights too. The attack resolves in
  siege rounds like a planet's (MIL-10). *(armada round: built)* It's worn down at the same
  pace, a share of its full strength a day, so a gate takes days too.
- **Under attack, the gate is still the holder's:** its faction can get on and off there.
  The holder knows at once and calls for help as for a siege (MIL-11). Relief comes
  along the Lattice, so reinforcing a gate is fast.
- **Captured, it's a blockade:** a discrete state, not a gradual one, so everyone can tell
  whether they may use the gate. A blockaded gate is shut to everyone except the
  captor's faction, whose armies can use it as a forward exit (WLD-13). The holder's
  faction loses its way on and off the Lattice there.
- **Holding it:** a blockade has no static defences. The captor may leave a garrison for
  a while; a blockaded gate with nobody holding it is retaken by any force of the
  holder's faction that arrives. A garrisoned one is retaken by beating the garrison.
- **It ends** when the gate is retaken, when the two factions are no longer at war, or
  when the holder planet falls to the captor's faction (then it's the captor's gate
  anyway).
- **News:** a blockade is a fact (INF-2) that travels like any other. Merchants and fleets
  plan routes around blockaded gates they know of. One that doesn't know finds out on
  arriving at the gate along the Lattice, and replans from there.
- **Through traffic** on the road keeps moving; only getting on and off at the gate is
  shut. *(later)* Cutting a road.
- Pirates can't attack gates (PIR-2).

*Why:* wars should cost the enemy's economy without every war changing who owns the map.
Discrete states make a blockade easy to track and to see.

## Paying for war

*(proposed, war and fealty round)* War and fielding fleets should be expensive, and the
cost should fall on whoever wants the war. Today a war costs a treasury almost nothing:
military spending of every kind is about 4% of the money created, raising an army moves
no money, and a lost ship comes out of its commander's savings (MS-8, round 4). The two
rules below are how war gets paid for; munitions (MIL-4) and MIL-3's liege paying for a
whole campaign wait until these show whether war is still too cheap.

### MIL-18 Bounties for kills `v1` `proposed`

*(armada round: built)* The root also owes an armada a bonus for each planet or gate it takes, on
the same tally (MIL-28).

The **root pays a bounty** for every enemy ship a commander's fleet destroys: a share
(`bounty.share`, 12%; 25% until the duty round, 50% until FAC-23) of that ship's price. Bounties are for kills, not for taking part, and
a fleet earns for what it destroyed itself. They're tallied per commander and paid
monthly from the faction's treasury (FAC-23). A root that can't pay loses the commander's opinion,
and an unpaid commander may leave its service.

- **Who pays:** the faction, because its leadership is who wants the war. The faction tax
  is how it gets the money (FAC-21, FAC-23).
- **What it does:** peace is cheap and war is expensive, with no special rule. A long,
  active war drains the faction's treasury month by month (ECO-7, CHK-8). A commander's
  losses get paid back, and the replacement ships are a sink (MIL-4).
- **A player with no faction** *(2026-12-25: built, not yet confirmed)* is owed the same share by the side they fought for in a battle
  (ARC-13), if it's at war with the ship's owner or the ship is a pirate's. For a real pirate's ship destroyed anywhere else, whoever
  holds the sector owes it, unless they're after the player themselves. Pirates nobody knows (TRD-15) pay nothing unless there's a
  bounty on them (MSN-10).
- **Static defence isn't a kill:** guns aren't ships. Grinding down a planet is paid by
  its spoils (MIL-19).
- **Freighters earn little,** being priced low for their combat power. Raiding enemy
  shipping still pays a bit, as commerce raiding should.
- *(proposed, court round; superseded by FAC-23, which keeps the money apart)* **The root budgets for the bill it expects.** Before its
  options (SYS-5) it holds back last month's bounty bill, or what it owes if that's
  more, as it already does for the steward's pay and borrowed commanders' stipends. Its
  budget had been spending everything before payday: 85% of short paydays found the
  treasury at or below zero.
- *(proposed, court round)* **A short payday pays everyone the same share** of what
  they're owed. Each commander's grudge is `deed.bounty_unpaid` × the share unpaid, not
  a flat deed for any shortfall. Paying in order until the money ran out angered a
  median of 56 commanders per short payday.

*Why:* in Bannerlord a mercenary is paid for each war action; here the faction pays,
because the faction is the one with the war aim.

### MIL-19 Spoils of capture `v1` `proposed`

A captured planet yields **spoils**: a small sum sized by its prosperity
(`spoils.per_prosperity` × population × productivity), taken from its treasury, as much
as it holds. They're split among the army's commanders by **combat power × days in the
siege,** so a fleet that turns up at the last moment gets little. A blockade yields
none.

*(proposed, wealth round)* **A hoard is a prize.** The spoils are the prosperity sum or
`spoils.treasury_share` (0.5) of the treasury, whichever is more. And a planet's worth
as a target counts them: an invasion values it at its income over `value.invade_months`
plus its spoils (MIL-9), and the war vote counts them among the rich enemy planets near a
governor's border (DIP-4). A rich planet that can't defend itself draws attack, an
independent above all, with no faction to come to its aid. *Why:* the richest planets
were independents, and vassals far from danger, whose budgets had nothing to spend on;
the prosperity sum took about 0.4M from a 30M hoard, and invaders chose targets by
income alone. Nothing pushed back on a hoard.

*Why:* taking another people's wealth is why wars are fought. Seizing the treasury makes
it a transfer, not new money, and gives a falling planet a reason to spend before it
falls.

## Combat away from the player

### MIL-13 Off-screen combat is auto-resolved `v1`

Combat away from the player is resolved from **fleet power plus randomness**, with a
simple formula in v1 (SYS-14). It produces losses, cargo destroyed or seized, and
retreat. **Battles have duration,** so a player who arrives mid-fight finds it in
progress with the losses so far applied. **In the simulation a fleet's commander is
always the last ship destroyed;** their pod then rolls for escape (CHR-15).

*(proposed, escape round)* **Speed decides who gets away.** Small warships are fast;
capital ships and small freighters are middling; big freighters are slow. A fleet is as
fast as its slowest ship. A losing fleet that runs gets away only if it can outrun its
pursuers, so a fleet faster than every armed enemy always escapes, and a slow, loaded
freighter is usually run down and loses its ship and cargo. A fleet that can't get away
fights on. A merchant and its escort run together, at the merchant's speed.

*Why:* a merchant is a slow, fat prize. If a beaten freighter keeps its cargo, raids take
almost nothing (about 0.1% of what merchants carry in the 2026-12-11 tests), and neither
protecting merchants nor attacking them matters.

*(proposed, escape round)* **Disabled ships are prizes.** A ship that would be destroyed
is sometimes disabled instead. The winners always take it: a warship joins the fleet if
it has room, else is sold at the next port; a cargo ship is towed home with its cargo,
which is sold there, and the hull is broken up for parts. A raider with a prize breaks off and makes for home, slowed to
the prize's speed, so it can be caught in turn.

*Why:* a warship's hold is small, so a raider that could only carry off what fits took a
few percent of a freighter's load. Towing the freighter makes a beaten merchant worth a
whole load to its attacker.

*(proposed, engagement round)* **Rules of engagement.** The same rule decides whether a
fleet starts a fight and what each side does in every round of one:
- **About equal sides both fight.** Three fighters will engage a party of four.
- **Three modes.** *Attack:* full fire. *Retreat:* falling back while still shooting.
  *Rout:* no more shooting, all effort on running. A side a little outmatched retreats;
  one badly outmatched, or faster than everything chasing it, routs. An unarmed ship
  always routs.
- **Some stand longer:** fleets in their own faction's territory, and slow fleets, judged
  by their slowest ship (often the most expensive), since they couldn't get away anyway.
  Bolder commanders hold longer, as before.
- **Nobody starts a fight it wouldn't stand in,** so a lone patrol doesn't attack a
  squadron, and a raider leaves a well-escorted merchant alone.
- **A hired fleet is its employer's while on the job** (WLD-9): its employer's enemies are
  hostile to it, and it to them.
- The human: "if relatively equal strength they both fight (so even 3 fighters might engage an enemy party of 4 fighters for instance). faction aligned fleets are more likely to stay and defend a faction territory as are ships that are slower (judged by the slowest ship in each fleet since this will often be the most expensive). there are a few modes - attack, retreat which they move backwards but still try to shoot enemies, and rout where they stop attacking and only focus on running."

*(later)* Calibrate auto-resolve against rendered combat in the headless harness, so the
player's presence doesn't bias outcomes (OPN-23).

### MIL-14 A fleet without its commander `v1` `rendered`

In the rendered game, if a commander's ship goes down first, the rest of the fleet fights
on mindlessly. It's either destroyed, or wins and lingers around the battle until it
despawns when the player leaves range.

### MIL-15 Raids `v1`

A raid attacks merchants or other ships for cargo. A raider never recovers everything it
destroys or seizes, so every raid is a small money sink (ECO-5). Pirates sell loot only
to a pirate planet (PIR-5). *(proposed, escape round)* Raiders lie in wait on the lane
between a planet and its gate, where its traffic must pass. *(boost lane round)* At the
gate itself, switching its boost lanes off (WLD-9). A raider driven off in a fight gives
up and makes for home.

*(proposed, boost lane round)* **Small parties raid; big fleets blockade.** Switching a
gate's lanes off is how a small war party makes quick money. It is a losing strategy in
the end: the gate it sits beside is where reinforcements come out, and the planet's
patrol comes for it (WLD-9). A war fleet with more force should attack the gate itself
(MIL-17): a blockade, which is also the way to besiege a planet it isn't strong enough to
overwhelm at once. The human: "Small war parties can do this as a way to make quick
cash. It's ultimately a losing strategy because reinforcements come out of the gate
right next to it. Larger war fleets should target the gate itself as a blockade." The
sim already chooses this way: an army weighs each enemy planet and gate by what it would
gain against its cost and its chance to win, and a gate's lighter defence makes it the
choice of a force too weak for the planet.

### MIL-16 Mk variants `later`

Military contraband flowing into pirate production gives pirate fleets a chance of **Mk
variants**: the same ship with a more dangerous loadout, as in Escape Velocity ("that's
a Mk 4, stay away"). Illegal weapons are the pirate playstyle's gear reward. *(open)*
Whether lawful ships get Mk tiers through legal upgrades (OPN-28).

### MIL-29 Ships are built from parts `v1` `proposed`

*(2026-12-25: built, first version)* From the human's concept art (`docs/concept-art/`): the look of
the first set, with the second set's idea of making the ships themselves out of parts. The human: "you could have even less assets
potentially and build ships out of modular portions, which would be really cool if someday like we added a ship builder".

- **Sections make the hull,** in a row from bow to stern. Two that share an outline fit each other. A bigger ship of a class is
  mostly more of the same sections: a freighter and a heavy freighter are one bow and one stern with 5 and 12 holds between.
- **Mounts say what they take.** Every weapon stands on one and can be seen there, and fires from there. A mount can be left open.

  | Mount | Size | Takes |
  |---|---|---|
  | Half | 1 × 3 m | one light gun, laser or canister rack |
  | Pair | two halves side by side | one light turret or launcher |
  | Full | 2 × 6 m | one heavy gun, laser or canister rack |
  | Square | 5.8 m | one heavy turret or launcher, or a plate that splits it into smaller mounts |

- **Light and heavy:** small ships carry light weapons, half the size; haulers and warships heavy ones; freighters light turrets, which
  do half a heavy one's damage. Light guns do as much as heavy ones for now (OPN-28).
- *(2026-12-26: built)* **A shape for each line** (MIL-30), so they can be told apart far off: haulers are rows of round tanks, freighters
  rows of holds with their drive's ring round the stern, scouts needles with swept wings, fighters short and broad with stub wings and a
  tail, gunboats have a wing across the tail and a turret amidships, and warships and capital ships are blades with a tower and bays.
- *(2026-12-26, the human's)* **The shuttle is square and ugly,** "pretty obviously the starter ship": a van's cab, a crate and boxed engines.
- **The gunner sees from well above the turret,** further than is real, for a better view and field of fire. The human: "magically".
- **Only turrets turn.** They stand on the ship's back, at least 10 m apart, with nothing of the hull as high as their guns within
  their reach. Everything else points where the ship does.
- **The owner's colour** is a stripe on the hull, its engine pods or its booms. The rest is bare plating, for everyone.
- What each ship carries, and its size, stay the rules' to say (`COMBAT.md`); where the art differed, the art gave way.
- Whether players choose what goes on their mounts is OPN-49.

### MIL-30 The thirteen ships `v1` `proposed`

*(2026-12-31)* These are the Trade Authority's, sold everywhere. Each culture has its own besides (MIL-34), and what each carries is MIL-33.

*(2026-12-26, the human's design: built; the lattice shuttle 2026-12-27)* Thirteen ships in two lines of work. They replace four classes in three tiers, each with
and without a drive. Everyone starts in a shuttle.

| Line | Ships | Lattice Drive | What for |
|---|---|---|---|
| Everyone | Shuttle | no | messages and a little cargo, one gun |
| Merchant | Heavy shuttle | no | a moderate load, and a light turret besides its gun; the way to the haulers |
| Merchant | Lattice shuttle | yes | half a heavy shuttle's load, and the Lattice; the way to the freighters, and the cheapest ship to buy |
| Merchant | Hauler, heavy hauler | no | the most cargo; better armed, as pirates are more of a danger to it: a turret and a missile |
| Merchant | Freighter, heavy freighter | yes | less cargo, a lighter turret, and the Lattice |
| Warrior | Scout, advanced scout | yes | the fastest in a straight line, light guns ahead; the advanced one adds a laser. Scouting, and escorting merchants on the Lattice |
| Warrior | Fighter, gunboat | no | slower, better armed, and they turn faster. A fighter has guns and a laser, a gunboat a turret and a launcher |
| Warrior | Warship | yes | where both lines meet, a big step up in price: a turret, a launcher, and two fighters in its bay |
| Warrior | Capital ship | yes | very big and very tough: a turret with a laser, two launchers, and two gunboats in its bay. Mostly for governors with vassals, but nothing says who may have one |

- *(2026-12-27, the human's)* **The choice between more cargo and the Lattice comes with a merchant's first purchase:** a heavy shuttle or a lattice
  shuttle. The shuttle everyone starts in has no drive, so the Lattice is something to work for. ~~The shuttle had one.~~ Couriers on the
  Lattice fly lattice shuttles and scouts. A small shuttle, with or without a drive, is hard to notice (SYS-17's courier hulls).
- *(2026-12-30, the human's)* **Without a drive, a merchant's ship is fast:** a heavy shuttle, hauler and heavy hauler do 0.3, 0.275 and 0.225 sectors a day (were 0.2375, 0.175, 0.1375), the freighters
  0.1875 and 0.15 (TRD-18). A gunboat still catches them.
- *(2026-12-30, the human's)* **A freighter is easy prey:** its combat power is 0.4 and a heavy one's 0.8 (were 0.8 and 1.6), against a hauler's 1.5 and 3 (TRD-18).
- *(2026-12-27, the human's)* The gunship is now called a **gunboat**.
- **Bays:** what's in a bay flies out when a fight begins and comes back after it. An armada travels as few ships and fights as
  many, and can use the Lattice, since fighters and gunboats without a drive ride inside. To the simulation a ship and its bay are one
  strength. *(2026-12-29, the human's)* The player's stay docked until they're told to fly (MIL-32). ~~They flew out on their own.~~ Lost ones are
  replaced at the next landing.
- *(2026-12-26, the human's)* **A shuttle's hold is 50 tons** (was 150): "131 of cargo, that's more than the basic shuttle should have".
- *(2026-12-26, the human's)* **Every ship turns faster the slower it goes,** 1.6 times its rate at a standstill and 0.8 at top speed. Captains in a fight know it: they
  make a run at their foe, go on past, and slow down to come round. A small ship gets in behind another if it can, and with someone behind it slows down and comes about to face them, and
  goes by *(2027-01-02, the human's; it swerved, before)*.
  *Why:* fighters used to circle each other flat out, too fast to follow or aim at.
- **Missiles:** every ship but the shuttle has at least one, as they're the fun of the game: 1, an advanced scout 2, a gunboat 6, a
  warship 20 and a capital ship 30. ~~A warship and a capital ship had as many as they liked.~~ *(2026-12-31, the human's)* "instead of unlimited missiles the warship
  will have 20 missiles and 30 for the capital ship". Landing refills them. A besieging warship with none left comes in to where its turret reaches (MIL-10).
- *(2026-12-30, the human's)* **Freighters carry a little less,** 2,000 and 5,000 tons (were 2,400 and 6,000), and **a heavy shuttle has a light turret,** as a freighter has.
- **How a captain buys** is SYS-8: one ship until it's worth having more, so most characters fly alone.
- *(2026-12-29, the human's)* **A big warrior's ship is as good on screen as its combat power says.** A gunboat, a warship and a capital ship have a lot more hull
  than the small ones, and their turrets hit harder than a small ship's guns. Seven fighters can still beat a warship: part of what makes one strong is its unlimited
  missiles, which wear down a planet's defences (MIL-10): twenty of them now, not as many as it likes. A cargo ship's gunners are no soldiers, and miss more.
- **Each looks like what it does,** to be told apart from afar (MIL-29).
- *Why:* there were too many ships about for a player to make sense of. Fleets had grown from 1.7 ships a character at the start to
  3.5 after five years. Now it's about 1.1 throughout.
- *(later)* Ship mods, and each culture's own ships with their own flavour (OPN-35, OPN-49).

### MIL-31 Scrap from pirates' wrecks and asteroids `v1` `proposed`

*(2026-12-27, the human's aim, the assistant's rule: built)* A pirate's ship the player destroys leaves **scrap** worth taking: ship parts, worth
`player.scrap` of what the ship costs. It comes aboard by itself and takes no hold. The next planet the player lands at buys it at its own market's price,
as it does the prizes of anyone else's battles (SYS-14), so it's real parts for that planet and no money is made up. It's lost with the ship.

- A known pirate's bounty comes on top (MSN-7).
- **Asteroids have a little too.** *(2026-12-30, the human's: built)* The smallest rocks, the ones that go to dust rather than to pieces, leave about 50 credits' worth each when the
  player shoots them (`LooseRocks.SCRAP`). It's kept, sold and lost in the same way. A bigger rock has to be broken all the way down for it. Not in a tournament.
  *(2027-01-02, the human's: "the smallest size should be one size up that gets destroyed to produce scrap".)* Those are rocks of 7.5 m and under, and none is smaller than 4.5 m (EVT-7), where it was 3.5 m and under with pieces a third of that.
- *Why:* fighting off pirates on an escort paid nothing by itself.
- **A derelict's is scrap too** (EVT-2), and the rocks met under way in empty space are there for theirs (EVT-7).

### MIL-32 The player's own fleet `v1` `proposed`

*(2026-12-29, the human's aim and what it can be told to do; the rest the assistant's: built)* The player leads a fleet as any commander does (SYS-8): up to
`fleet.max_ships` ships in all, bought at a yard, flying with them.

- **At the yard** a ship is traded in for the one they fly, or added. They choose which of theirs to fly, and can sell the others.
- **It has a stance.** Defensive: it fights whoever attacks the player or it. Aggressive: it also goes for pirates and enemy factions' warships that come near.
  Pirates who leave the player alone (PIR-9) are left alone.
- **It can be told to attack a target,** and to break off. What it does is the player's doing, so setting it on someone with no quarrel has the usual price (CHR-17).
- **What's in the bays** of its warships and capital ships, the player's own included, is part of the fleet once it's out: it keeps formation, and follows the same
  stance and orders. *(The human's)* Two commands of its own: undock and dock. Docked, it's slowly mended. It docks by itself before a hop lane, the Lattice or a landing. If its ship is
  lost while it's out, it stays with the fleet until then.
- **It flies behind the player,** in pairs to either side of the way they've come and out of the camera's line, and follows that way. So it turns where the player turned, a little later, and not at the
  same moment. *(2027-01-01, the human's: "have the escort be more behind me and offset (so it's not blocking camera) and follow in reaction to me moving with a little delay")* When the player stops, it
  waits where it is.
- **Each ship flies at its own speed and no faster,** so a slow one falls behind a fast player and comes up when they wait. *(2027-01-01, the human's)* ~~It keeps up with the player whatever each
  ship's own speed, so a slow ship costs nothing on the way.~~ The top left says how far behind one is, past 1.5 km. What's been left behind takes a shorter way if there's one clear of planets.
- **It follows down a hop lane.** *(2027-01-01, the human's)* Each ship goes in when it gets there and comes out that much after the player.
- **On the Lattice** it follows in a line. Every ship needs a drive, or the gate turns the player back and names the one without.
- **At a Lattice gate, and on landing,** all of it comes along however far behind it is, for now: trouble with how it flies shouldn't keep the player from a gate. *(2027-01-01, the human's)*
- *(open)* A measure against racing far ahead of a slow cargo ship and entering a gate so that it's there at once. The human's: "this is an exploit I don't like", and it's for when flying works more
  smoothly. Landing does the same and wants the same answer.
- **The insurance is one pool** over the fleet (CHR-21), as for anyone. Ships are mended in port.
- **If the ship they fly is lost,** the pod goes with what's left of the fleet, and they take over the first of it where they land. A job is lost only with the last ship.
- MIL-14 is about other commanders' fleets. The player's fights on around the pod.

### MIL-33 Items, and what a ship is fitted with `v1` `proposed`

*(2026-12-31, the human's tables: built for the Trade Authority's thirteen ships)* What's on a ship's mounts is a list of **items**, and the ship's weapons, its missiles and what it weighs
all come from that list (`scripts/items.gd`, and each ship's fit in `scripts/hulls.gd`). The human's notes hold the tables: seventeen items and thirty ships, of which the Authority's thirteen are
MIL-30's as they stood in the game.

- **An item** has a kind (cannon, laser, missile, blocker, ram or other), a slot size, a weight, and a culture whose it is. The Authority's are sold everywhere (WLD-27).

  | Item | Kind | Slot | Weight | Whose |
  |---|---|---|---|---|
  | Light cannon | cannon | 1 | 5 | Authority |
  | Heavy cannon | cannon | 2 | 8 | Authority |
  | Standard missile | missile | 4 | 8, and 1 a round | Authority |
  | Standard blocker | blocker | 1 | 2, and 1 a round | Authority |
  | Standard laser | laser | 2 | 7 | Authority |
  | Afterburner | other | 0 | 2 | Authority |
  | Smaxian laser | laser | 2 | 6 | Smaxian |
  | Smaxian blocker | blocker | 1 | 4, and 1 a round | Smaxian |
  | Pneumatic ram | ram | 0 | 12 | Smaxian |
  | Javelin missile | missile | 4 | 5, and 1 a round | Smaxian |
  | Traxian cannon | cannon | 1 | 7 | Traxian |
  | Traxian missile | missile | 4 | 10, and 1 a round | Traxian |
  | Mine | blocker | 2 | 7, and 1 a round | Traxian |
  | Flaxian cannon | cannon | 2 | 8 | Flaxian |
  | EMP bomb | blocker | 2 | 7, and 1 a round | Flaxian |
  | Conventional bomb | blocker | 1 | 4, and 1 a round | Flaxian |
  | Flaxian missile | missile | 2 | 5, and 1 a round | Flaxian |

- **Slot size** is in half mounts (MIL-29): 1 a half, 2 a full or a pair, 4 a square.
- **Rounds weigh 1 each.** A missile or blocker that's counted weighs its launcher and 1 for each round; one with no count weighs its launcher alone. The Authority's blockers have no count.
- **A turret holds two cannons:** a light turret two light ones, a heavy turret two heavy ones.
- **What a ship is fitted with has a weight,** and the ship can carry so much: its fit and 30% more, at least 5 more, and *(the assistant's)* never less than its size allows: 15, 25, 40, 60 and 100
  for tiers 0 to 4. A bay and what's in it weigh nothing. MIL-37 is how it's changed.

  | Ship | Tier | Fitted with | Weighs | Can carry |
  |---|---|---|---|---|
  | Shuttle | 0 | light cannon, blocker | 7 | 15 |
  | Heavy shuttle | 1 | light cannon, light turret, 1 missile, blocker | 26 | 34 |
  | Lattice shuttle | 1 | light cannon, 1 missile, blocker | 16 | 25 |
  | Hauler, heavy hauler | 2, 3 | light turret, 1 missile, blocker | 21 | 40, 60 |
  | Freighter, heavy freighter | 2, 3 | light turret, 1 missile, blocker | 21 | 40, 60 |
  | Scout | 1 | 2 light cannons, 1 missile | 19 | 25 |
  | Advanced scout | 2 | 2 light cannons, laser, 2 missiles | 27 | 40 |
  | Fighter | 1 | 2 light cannons, laser, 1 missile | 26 | 34 |
  | Gunboat | 2 | heavy turret, 6 missiles, blocker | 32 | 42 |
  | Warship | 3 | heavy turret, 20 missiles, blocker; 2 fighters | 46 | 60 |
  | Capital ship | 4 | heavy turret with a laser, 2 launchers and 30 missiles, blocker; 2 gunboats | 71 | 100 |

- **No weapon behaves differently yet.** A turret's damage is still the ship's own (a gunboat's 25 a round, a warship's 40, a hauler's twice a freighter's), though the table gives them the same
  cannons; the heavy cannon, and every culture's item, is a name and a weight until its culture is built. *(open)* Whether those ships keep different turrets.
- *(open)* **The capital ship's turrets:** the human's draft table has two heavy turrets on it (weight 87); the game has one, and that's what's here.
- *(open)* The models' mounts are as they were built (MIL-29): a small ship's missile hangs from a half mount, where the table gives every standard launcher a square.

### MIL-34 Each culture's own ships `v1` `proposed`

*(2026-12-31, the human's table and concept kit: built)* Seventeen ships besides the Trade Authority's thirteen (MIL-30): seven Smaxian, three
Traxian, seven Flaxian. The human: "CTA ships get used everywhere and for now are used to fill the holes in progression because this list of ships I'm quite sure will not be the final list."

*(2026-12-31, the human's: built)* **Pirates fly the Authority's.** "I need to invent new pirate ships, for now they can use CTA ships." A pirate haven's yard has the Authority's ships, as
often as a planet has its own (`ship.stock_own`), and no culture's, whoever's space it's in (WLD-17). A pirate buying anywhere takes the Authority's, and those who start as pirates start in
them, the havens' rulers included. A ship a pirate already had, or takes as a prize, it keeps: someone who turns pirate in a war boar is a pirate in a war boar.

| Culture | Ship | Tier | Lattice Drive | In the place of | Fitted with (MIL-33) | Weighs |
|---|---|---|---|---|---|---|
| Smaxian | Piglet | 1 | no | fighter | light cannon, Smaxian laser | 11 |
| Smaxian | Warthog | 2 | no | gunboat | ram, heavy cannon, 4 javelins, Smaxian blocker, afterburner | 35 |
| Smaxian | Smaxian scout | 1 | yes | scout | light cannon, 4 javelins | 14 |
| Smaxian | Destroyer | 2 | yes | advanced scout | ram, light cannon, Smaxian blocker, afterburner | 23 |
| Smaxian | War boar | 3 | yes | warship | ram, 2 Smaxian lasers, 2 heavy cannons, 8 javelins, afterburner | 55 |
| Smaxian | Cruiser | 3 | yes | warship | heavy turret, 8 javelins, Smaxian blocker; 2 piglets | 33 |
| Smaxian | Battle command | 4 | yes | capital ship | 2 heavy turrets, 30 javelins, Smaxian blocker; 2 warthogs | 71 |
| Traxian | Weapon master | 2 | no | gunboat | 2 turrets of Traxian cannons, a mine | 36 |
| Traxian | Siege master | 2 | no | gunboat | 12 Traxian missiles, a mine | 30 |
| Traxian | Battleship | 4 | yes | capital ship | 2 turrets of Traxian cannons, a turret of 2 lasers, 30 Traxian missiles; a weapon master and a siege master | 82 |
| Flaxian | Wasp | 1 | no | fighter | 2 Flaxian cannons | 16 |
| Flaxian | Hornet | 1 | no | fighter | 2 light cannons, conventional bombs | 14 |
| Flaxian | Mantis | 2 | no | gunboat | 3 Flaxian cannons, 2 conventional bombs | 30 |
| Flaxian | Dragonfly | 3 | yes | warship | 2 light turrets, 4 EMP bombs, 8 Flaxian missiles | 44 |
| Flaxian | Light carrier | 4 | yes | capital ship | light turret, 12 Flaxian missiles; 2 wasps and 2 hornets | 27 |
| Flaxian | Heavy carrier | 4 | yes | capital ship | heavy turret, 20 Flaxian missiles; 2 dragonflies | 41 |
| Flaxian | Caterpillar | 2 | yes | lattice shuttle | nothing yet | 0 |

- **Built at home, and sold there most.** A planet's yard builds the Authority's thirteen and its own culture's ships. The core and the gaps build only the Authority's, and so does every planet of
  a world without the layout (WLD-27). It goes by where the planet is, not whose it is. *(2026-12-31, the human's)* **What's for sale is some of that,** and near another culture some of theirs
  (WLD-17).
- **Which culture is which** *(the assistant's, until the human says)*: the simulation's first culture is the Smaxians, the second the Traxians, the third the Flaxians, in the order of the
  human's table. With more than three (`gen.cultures`) they come round again.
- **The Authority's ships fill the holes.** Each of a culture's ships takes the place of one of the Authority's on the way up (SYS-8): someone buying their next ship on a Smaxian planet
  gets a piglet, if there's one in stock (WLD-17), where they'd have had a fighter, and a Traxian, who has no fighter of their own, gets the Authority's. Where a culture has two for one place (a war boar and a cruiser, a
  weapon master and a siege master, a wasp and a hornet, the two carriers), the bolder take the first and the careful the second. Seeded governors and commanders start in their culture's.
- **A ship keeps what it is** wherever it's flown or sold on: a piglet is a piglet in Flaxian space. Only buying new is tied to the place.
- **The same everywhere:** a culture's ship has one set of figures, where the Authority's vary a little by region (`ship.culture_spread`).
- **Not balanced.** Each has the combat power, hold, speed, price and crew of the Authority's ship whose place it takes, and on screen its hull points and handling, but for what follows. The human:
  "no point in balancing until the end."
- **The Smaxians are the heavily armoured ones** *(2027-01-01, the human's: "smaxians should have more hull/armor in general. the ones with rams even more")*. Their ships have about a third more hull
  than the Authority's they stand for, and the three with rams 1.6 times as much: a warthog 1,300, a destroyer 370, a war boar 6,400. An armoured bow comes with a ram (MIL-35).
- **And they cost 10% less** than those *(2027-01-01, the human's: they're "super tough to play", and a "scrapper" style should be cheaper)*.
- **The Smaxians are the fast ones, and weaker in a fight** *(2027-01-02, the human's: "faster but weaker in combat because they don't have very much range, so they use their superior speed to make up for their
  lack of range", and "piglets should be a little faster")*. Their seven ships do 1.15 times the speed of those they stand for, and gather it that much faster, in the simulation too
  (`ship.piglet.speed` and so on): a piglet goes as fast as a scout. They have 0.85 of the combat power, which is what a fight nobody sees goes by. On screen nothing but speed is
  changed, and they keep their hulls. The figures are the assistant's.
- *(open, for balancing)* On screen, one against one with the computer flying both (40 fights each), a piglet still loses to a fighter almost every time, a Smaxian scout to a scout and a war boar to a warship; but a cruiser
  (36 of 40) and a battle command (all 40) beat theirs. Those two have heavy turrets, which reach as far as anyone's, and a third more hull, so they're strong for Smaxians.
- **The Traxians are the slow ones** *(2027-01-01, the human's: "Their whole point is to be slow moving long range bombardment, that's why they get a bonus to moving backwards because they want to stay at
  range")*. Their ships do 0.7 of the speed of those they stand for, in the simulation too (`ship.weapon_master.speed` and so on). A master still backs away at twice what it does ahead (MIL-36), so about
  1.4 times a gunboat's speed: less than one with its afterburner lit.
- **The Traxians' warships have 1.3 times the combat power** of those they stand for: 13 for the two masters and 104 for the battleship *(2027-01-01, the human's, to make up for the speed)*. It's what a
  fight nobody sees goes by, and there keeping at range counts for nothing. On screen they win most duels as they are, by staying at range. Over five years in eight worlds, Traxian space won no
  more planets from the others than before.
- *(open, for balancing)* A fight nobody sees goes by combat power, which hull points don't change: there a war boar is still a warship.
- **The models are the human's culture kit** (`docs/concept-art/culture-kit`): a hull or two for each ship, and mounts, weapons and turrets shared between them, put together as the kit's
  layout says (`scripts/kit_ships.gd`, the parts in `models/culture/`). A culture reads by its shape: Smaxians heavy at the bow in plates that don't match, with tusks on those that ram;
  Traxians one armour tile repeated, the two masters fish; Flaxians smooth, with swept wings. The owner's colour is the stripe, as on any ship (MIL-29), so a captured ship still looks like
  what it is.
- **The sizes are the kit's,** which calls them proposals, but for the heavy carrier: at 104 m across it doesn't fit a station's bay (MIL-25), so it's drawn at four fifths, 83 m across
  and 187 long *(the assistant's; the other way is a wider bay)*. A culture's ship docks where the Authority's ship it stands for does.
- **A turret can stand on a ship's side or its belly:** it turns about its own mount's up. The weapon master's two are on its port face, the dragonfly's one above and one below.
- **A gun out on one flank is set to cross the ship's line.** Some Smaxian ships have their one fixed cannon well off to a side (the destroyer's is 5 m out), and fired straight ahead it
  would never hit what the ship points at. Guns that are all 2 m or more to one side fire to cross the line of flight at the target's range, or 400 m out for a player with no target. A
  pair either side of the middle, and a shuttle's gun close beside it, fire straight ahead as before.
- **Bays hold what the table says,** mixed where it says so: two wasps and two hornets, a weapon master and a siege master (MIL-30's bays, MIL-32).
- **Each culture's weapons are its own:** the Smaxians' in MIL-35, the Traxians' and the Flaxians' in MIL-36. What the table says of how a ship behaves is built for the masters, which go
  astern at twice their speed ahead (MIL-36). The rest isn't yet: the war boar as a "fast attack ship", the dragonfly that "stays back to protect carriers", the caterpillar as a "hybrid
  scout and lattice shuttle".
- *(open)* What a planet in another culture's hands builds, when politics has moved (WLD-19). For now it builds what its region does.
- *(open)* The caterpillar has no weapons in the table, and two open half mounts on the model.

### MIL-35 The Smaxians' weapons `v1` `proposed`

*(2026-12-31, the human's items table: built, not balanced)* What each does that the Authority's of its kind doesn't. The table's words are in quotes; every figure is a first guess
(`Items.ACTS`, `Combat.T`).

| Item | The table | Built as |
|---|---|---|
| Smaxian laser | "short range high damage high overheat rate" | Half the standard laser's reach (200 m), twice its damage a second, and hot twice as soon |
| Smaxian blocker | "solid blocker that blocks not only missles but also laser and cannon fire, higher velocity than standard" | Lumps of scrap, thrown 1.6 times as fast. They stop the other side's rounds and lasers as well as its missiles |
| Pneumatic ram | "large damage to enemy and minimal damage to self on contact, placed at front of ship" | 6 damage for each m/s it's closing at, to what its bow meets, and a thirtieth of that to its own ship. Its bow is armoured |
| Javelin missile | "not steerable, detonates on impact only" | Flies straight from the rack at 350 m/s. It goes off against what it hits, and hurts what's close by, as a tower's rocket does |
| Afterburner | "allows speed boost which costs lattice fuel" | 1.6 times top speed while it's lit, for 5 of a tank's 100 fuel a second |

- **The player:** a Smaxian laser and blocker are where any ship's are (right button). A javelin goes where the ship points on X, and the pilot stays at the helm: there's nothing to steer. A ram
  needs no key. The afterburner is Shift, held, and says so when there's no fuel for it.
- **A solid blocker is cover.** With no missile coming, the player's goes out ahead. Someone the computer flies throws one at a missile as with any blocker, and also at a foe within 700 m
  who has their nose on them. It stops only the other side's fire *(the assistant's: a blocker has only ever caught the other side's missiles)*.
- **A ram is the one way ships touch.** Ships otherwise pass through each other, as they always have. A ram counts when the fore part of its ship comes within a hull's breadth of another's
  at 15 m/s or more of closing speed, once every second and a half, and throws both apart. The computer's rammers don't turn aside on a run as others do: they go on in until they've hit or
  gone by, aiming at where their foe will be.
- **A ship with a ram is armoured ahead** *(2027-01-01, the human's: "it is really hard to hit anything with a ram but very rewarding when it happens... they have to face tank everything on the way")*.
  What meets it from within 50 degrees of its nose does half the harm: rounds, lasers, missiles, blasts, rocks, and another's ram (`Combat.T.ram_front`, `ram_front_deg`). From abeam or behind it's all of it. Ramming
  costs it 3% of what it does to the other, where it was 8%.
- **The computer's afterburners** are lit for the last of a run in, and to get away, for 3.5 s every 9. They aren't charged fuel.
- **A ship with an afterburner has a tank,** drive or no drive, since that's what it burns: a warthog has no Lattice Drive and a full tank *(the assistant's; the table gives the warthog an
  afterburner and no drive)*. It's filled where any ship's is.
- **The computer looses javelins** from inside 1,100 m with its nose within 10 degrees of its foe, at where the foe will be. In a siege they're aimed at what its side wants hit, as its missiles were.
- *(open)* Whether a solid blocker should stop its own side's fire too. Whether the player's own fleet (MIL-32) should ram: it doesn't yet.
- *(open, for balancing)* A ship that takes the place of one with a turret and has only fixed guns can't catch what backs away from it: a war boar loses to a gunboat.

### MIL-36 The Traxians' and the Flaxians' weapons `v1` `proposed`

*(2026-12-31, the human's items table: built, not balanced)* As MIL-35: the table's words in quotes, every figure a first guess (`Items.ACTS`, `Combat.T`).

| Item | The table | Built as |
|---|---|---|
| Traxian cannon | "slightly higher rate of fire and much higher range and velocity" | A quarter more rounds a second, 1.6 times as fast, to twice the range (3,500 m) |
| Traxian missile | "slower velocity, long burn time, large explosion radius, very high damage" | 0.7 of a missile's speed for twice as long, 2.5 times the damage, and a blast 1.8 times as wide and as hard, which hurts what's near the ship it hits |
| Mine | "smaller number of particles, second blast detonates them to blow up missiles or damage ships heavily, explodes on enemy ship contact" | Six pieces, left where they're dropped for 30 s. A piece does 200 to a ship that touches it. Set off, each goes off as a blast twice a missile's, and brings down missiles inside it |
| Flaxian cannon | "shorter range heavy damage low rate of fire" | 2.5 times the damage, 0.6 of the rounds a second, to 0.6 of the range (1,050 m) |
| Flaxian missile | "light damage, small explosion radius, fast speed" | Half the damage and half the blast, at 1.5 times the speed |
| EMP bomb | "large explosion radius on second fire, slows missiles and ships but does not do damage" | One piece, thrown as a blocker is. Set off, every ship and missile of the other side's within 160 m is slowed to 0.4 of its speed: a ship for 6 s, a missile for good. It harms nothing |
| Conventional bomb | "only explodes on contact doing heavy damage to ships or structures" | One piece, thrown as a blocker is. 400 to a ship it hits. A missile isn't stopped by it, and it can't be set off |

- **They go where a ship's blockers go** (right button): a ship has a mine or a bomb in place of its blocker, never both. A mine or a bomb goes out ahead whether or not a missile is
  coming. Where the table gives a number, they're counted, and there are no more until the ship lands: a master has one mine, a mantis two bombs, a dragonfly four EMP bombs. A hornet's
  bombs have no number.
- **Set off by firing again.** With a mine or an EMP bomb out, the right button sets off every one of the player's that's out, and throws another only once none is. Each takes its own
  press. Someone the computer flies sets its own off when a ship or a missile of the other side's is well inside it.
- **A mine or a conventional bomb goes off against any ship it touches when it's the player's,** as the player's guns hit anyone, and against those its side is fighting when it isn't.
  Neither hurts the ship that dropped it.
- **An EMP on the player** slows the ship to 0.4 of its top speed for 6 s, afterburner or none, and says so. Of those the computer flies, it slows a ship that's flying itself, in a
  fight or out of one, and not one the world is moving along its way (ARC-13) *(the assistant's: those go where the simulation says)*.
- **A mine doesn't catch missiles until it's set off;** an EMP bomb and a conventional one never do *(the assistant's reading of the table)*. A ship with one of these has nothing that
  stops a missile the way a blocker does: someone the computer flies throws its EMP at a missile coming in, to slow it.
- **The computer's:** a mine is laid when a foe within 900 m is closing; an EMP bomb or a conventional one is thrown from inside 600 m at where its foe will be.
- **The Traxian masters back away.** A weapon master and a siege master go astern at twice their speed ahead ("moves backwards at double speed"), where any other ship goes astern slowly. One
  the computer flies keeps its face to its foe, and backs away from one inside 900 m.
- **As they're built, a ship's cannons are all of one kind,** fixed guns and turrets alike. The outfitter can mix them (MIL-37). The ship's page gives the reach of a cannon that isn't standard.
- **The gunner of a ship with more than one turret fires them all** (the kit's notes, step 6), as those the computer flies always have: each from where it stands, side by side the
  way the gunner looks, or meeting at the target's distance when one is marked. A ship with one turret fires as before, so the Authority's are unchanged.
- **A turret on a ship's side can't be brought round through the ship** (step 5): the weapon master's gunner looks out from its port face, and the aim stops where the guns would tip
  into the hull, however the ship turns under it.
- *(open)* Whether a conventional bomb should hurt a tower or a battery: "ships or structures", and it hits only ships so far. Whether a mine should outlast 30 s.

### MIL-37 The outfitter: changing what's on a ship's mounts `v1` `proposed`

*(2026-12-31, the human's: "start working on the ship outfitter so the character can apply custom parts... Right now the only part that matters is gun and afterburner mount points." How it works is
the assistant's, and so is every price.)* At a shipyard the player can change what's on the mounts of any ship in their fleet.

- **A part** is an item (MIL-33) made up to stand on a mount: a light cannon, a light turret of two of them, a launcher with six missiles in it. `Fittings.PARTS` (`scripts/fittings.gd`) is the table.
- **A loadout** is which part is on each of a ship's mounts, and how many rounds. A ship's looks, its weapons, its weight and what it costs to change all come from that one list, so what's seen on a
  ship is what it fires.
- **Every ship is built with one,** and the simulation keeps only what the player has changed, as text beside the ship (`World::refits`). What a mount has means nothing to it but the money.
- **What goes where:** a mount takes parts of its size or smaller, and always what it was built with (a fighter's laser is on a half mount). A laser turret and a heavy turret with a laser go
  only on the largest ships. The masters' weapons, a battleship's and the rest stay on their mounts like anyone's, and can be taken off.
- **Every ship has a mount on its engines,** and an afterburner goes on it. One on a ship with no Lattice Drive has a tank of its own, and can be refuelled.
- **Every ship has room to grow** *(2027-01-01, the human's: "every ship with a turret should have at least 1 additional possible mount point for a turret and every ship without a turret should have at
  least 1 additional mount point for guns")*. Some were there, unused, in the Authority's sections; the cultures' are `KitShips.MORE`, on flat hull clear of what docks there. A ship variant would be the same hull
  with other things on these. `tests/outfit.gd` checks every ship has one, and can carry another gun on it.
- **A pneumatic ram is the ship's bow,** and can't be taken off or put on another.
- **One make of each thing that has a button:** missiles, lasers, and blockers or mines or bombs. Cannons of any makes go together, and each fires at its own rate and to its own range. This replaces
  MIL-36's "a cannon's kind goes with the ship".
- **A ship with a laser and a blocker throws the blocker with C,** in open space, where the right button is the laser's. C docks only on the Lattice, so it was free.
- **Weight is the limit** (MIL-33's "can carry"). It goes by what the ship was built with, and doesn't change with what's on it now.
- **The list for a mount is every part that fits it, always in the same order,** with the one that's on it lit where it stands. What this yard hasn't got is shown after the rest, as sold at other yards. *(The
  human's, on a list that moved as parts were swapped: "it just looked like it was one spot in the UI that toggled between the 2 items.")*
- **What's in stock** goes by whose part it is, with the chances and the days of ships (WLD-17). What's come off the ship during the same visit can go back on. *For testing,* the shipyard's button gives every
  part too.
- **What it costs:** the price of what's added, less half the price of what's taken off (`ship.resale`, as for a ship). A part moved from one mount to another is free. Nothing is paid until the
  player settles on the whole of it.
- **Parts go into what the ship is worth** to a yard, at the same half, so nobody gains by stripping a ship before trading it in. Insurance pays for the ship as built and not for parts added.
- **The heavy cannon fixed ahead has numbers of its own,** as OPN-49 said it would need: 1.8 times a light one's damage, at 0.7 of the rounds a second, to 1.2 times the range. That changes the
  warthog and the war boar, which have them. A turret of two keeps the damage its ship's always had.
- **Only the player does it.** Everyone else flies ships as they're built, and the simulation's own fights go by the hull's combat power, whatever's on it *(open: whether a refitted ship should count for more
  or less in a fight nobody sees)*.
- *(open)* Every price, and the heavy cannon's numbers: first guesses, to settle when the cultures are balanced.

### MIL-38 The ship builder `later` `proposed`

*(2026-12-31, the human's: "the eventual goal is to have a full custom ship builder." The plan is the assistant's.)* MIL-37 is its first half, and is built so that the rest adds to it.

- **The hull becomes part of the loadout.** A ship is drawn from a list of sections (cockpit, hull, wings, hold, engines), each with the mounts it has on it. Today that list is fixed for each
  hull. A builder lets the player change it, in the same text and on the same page.
- **Sections join end to end, as parts do on mounts.** A section has a size, and joins one of its own size or through an adapter. Taking a section off takes what's on it too.
- **What a ship is comes from its sections:** hull points, hold, speed, turning, the Lattice Drive, bays, and how much weight it can carry. Now they're the hull's own figures. This is most of the work, and needs
  the thirty ships to come out as they are when built from their own sections.
- **The simulation needs to know** what such a ship is worth in a fight and holds as cargo, where MIL-37's changes are only looks and money to it. So a built ship would be a class of its own in the save.
- **The Authority's ships and each culture's are different kits** (MIL-29, MIL-34). *(open)* Whether sections of two cultures can go on one ship.
- **Not everything goes on a mount.** *(Two that don't are built: MIL-39, which has the place for the rest.)* *(2027-01-01, the human's: "not every item is going to be slot based so that's something we will have to design around")*. What's inside the hull (armour plating, a bigger
  tank, a better engine or drive, more hold) has no place to click on. *Proposed, the assistant's:* a loadout gets a second kind of entry, by what it does and not where it is: `armour=…`, `engine=…`. They share the
  ship's weight limit with what's on the mounts, and are listed on the page under the mounts, as "Inside". Each of them changes one of the hull's own figures, which is the same work as
  sections need, so these could come first. *(open)* Which there are, and whether one is a yes or no (a tank) or an amount (tons of plate).
- *(open)* Where it's done: any shipyard, or only the rich ones.

### MIL-39 Programs: an autopilot and a gunner `v1` `proposed`

*(2027-01-01, the human's: "at the outfitter the player needs to be able to buy an autopilot and auto gunner program of various levels. They take no weight and are not seen on the outside of the ship." The names, the
prices and every figure are the assistant's.)* Two things the outfitter sells that stand on no mount. Each comes in four levels, and is the Trade Authority's.

- **What's inside a ship** is a second kind of place in a loadout (MIL-37), named for what it does and not where it is: `autopilot` and `gunner` (`Fittings.INSIDE`). Every ship has each of them, and a place takes one thing, so
  *"can't have more than 1 pilot program"* is the rule mounts have already. They're listed on the page over the mounts, as Inside, with nothing marked on the ship. What MIL-38 proposes for plating and engines would go here too.
  *(The bench was one too, until MIL-40 was dropped, and so were the trawl and the visor, until EVT-7 and EVT-8 were replaced on 2027-01-02; a saved ship that has a precision bench, a wide trawl or a better visor in it is read as though it hadn't.)*
- **Buying and selling** is as for a part: half back for the one it replaces, in stock or not by yard, half in what the ship's worth, and not insured. A program stays with its ship.

| Autopilot | Price | Speed | Finds the next enemy | Keeps missiles in view |
|---|---|---|---|---|
| Basic | 4,000 | 40% of the ship's | – | – |
| Standard | 15,000 | 60% | – | – |
| Advanced | 60,000 | 75% | yes | – |
| Expert | 200,000 | 90% | yes | yes |

- **The autopilot** *"will drive in a slow large circle around whatever is targeted and try to keep the target visible to the turret"*. The circle is about 550 m from the target's hull, or 0.6 of the range of a turret that reaches
  further or less far, and no tighter than the ship can turn. It flies a little under its target with a turret on top, a little over with one underneath, and with a turret on its side it goes round the way that keeps that side
  to the target. It goes round rocks and planets, moves along with a target that's moving, and circles a planet or a station too.
- **When it flies:** from the moment the player goes to the turret (G), until they're back at the helm (T). **F** puts it on from the helm, on any target but a ship they're escorting, which F follows (TRD-15), and takes it off at
  either. Touching the helm takes it back. With nothing targeted it holds the course and speed the ship had, as a ship with no autopilot does. It never takes the ship through a gate.
- **Finding the next enemy:** when what's targeted isn't an enemy and there's one on sensors, the nearest becomes the target. If the player has just chosen somebody else, it waits ten seconds first, so that they can be hailed (DLG-8).
- **Keeping missiles in view:** with any coming, it turns and tilts the ship so that they come in over the turret's deck. In the test, missiles fired at a gunboat from below are in its gunner's view 91% of the time with the expert, and never with the one before it.

| Gunner | Price | Aim is out by | Share of the guns' rate of fire | To get onto a new enemy |
|---|---|---|---|---|
| Basic | 3,000 | 2.2° | 35% | 2.5 s |
| Standard | 12,000 | 1.6° | 50% | 1.8 s |
| Advanced | 50,000 | 1.15° | 65% | 1.0 s |
| Expert | 160,000 | 0.8° | 80% | 0.5 s |

- **The gunner** fires the turrets whenever nobody's sitting at them: while the player flies, steers a missile, or leaves the helm to the autopilot. At G the guns are the player's and it stops.
- *"The gunner program will never fire with perfect accuracy or at full fire rate, so the player always gets to make a difference if they step in."* `tests/programs.gd` holds it to that. Against a gunboat that's weaving, the four do about 10%,
  18%, 32% and 55% of what the guns would with every round fired and on target; against a fighter, 2% to 31%.
- **Who it fires at:** enemies only. The player's target if that's one, and otherwise the nearest in range. Not at someone neutral because they're the target, nor through anyone who isn't an enemy, nor at pirates waiting for an answer (PIR-25).
- **It needs a turret,** and can't be bought for a ship without one. An autopilot can go on any ship.
- **Only the player's own ship uses them.** The rest of their fleet flies as it did.

### MIL-40 Weapons wear, and are put right `dropped`

*(2027-01-02: dropped. The human played it: "I really don't like being punished for using my weapon", both ways of working at the bench are thrown out ("we will throw out the 2 we currently have"), a game has to "seem like
something that could happen from the actual space ship", and of a weapon bonus at all: "still on the fence here but don't think it's a requirement". So nothing wears, there's no bench, and a port has nothing to see to. Out of
the game: `condition.gd`, `bench.gd`, the precision bench, the port's service and the ship page's condition. **Kept: the ship the player flies costs nothing by the day** (SYS-21, CHR-9), which the human wanted whatever became
of the rest. Still in the simulation and unused: `Refit.wear` and `port::service_weapons`, left until it's settled whether a bonus comes back in another shape; taking them out is a change to the save. What follows is the rule
as it was built on 2027-01-01, for the record.)*

*(2027-01-01, the human's: "your weapons can go from -10% to +10% damage. you can get them serviced at a port for a small fee to bring them back to 0, this would replace the current daily maintenance cost for the player. But if
you are good at the game … you can actually 'over repair' your equipment to get it up to +10% efficiency." One condition "per weapon worn by both" firing and days, "obviously firing at a higher rate of wear". Of the two ways to
work on one: "let's allow both, I want to see how they feel to play." And the bench is "on every ship as the basic version, more advanced versions can be bought at the outfitter." Every figure, both games and what the better
bench does are the assistant's, and none of it is balanced yet.)*

- **Each weapon on the ship the player flies has a condition,** from -10 to +10, which is that many per cent on its damage. A weapon here is what's aimed or burns: a cannon, a turret, a laser, a launcher. Blockers, mines, bombs,
  the ram and the afterburner have none. Each is by its mount: two cannons of one make wear apart, and each round does what its own gun is worth. Lasers burn together at what they're worth between them, and a missile
  does what the launchers are worth between them.
- **Firing wears it:** 0.004 a round, 0.03 for a second of a laser, 0.12 for a missile (shared among the launchers). The gunner program's rounds (MIL-39) wear the guns as the player's do. **Days wear it too,** 0.25 a day, by the
  simulation's clock, which stands still in port. Above 0 it wears twice as fast. Figures in `Condition.T`.
- **Only the ship that's flown.** The player's other ships don't wear and can't be worked on: they pay by the day as before (SYS-21). A ship lent for a tournament (CHR-23) is as new and stays so. Nobody else's weapons wear.
- **A port sees to them** for a fee: what's below 0 comes back to 0, and what's above is left alone. The fee is 3% of a part's price to bring it up from the bottom, in proportion, and no less than 10 credits. It's on the
  port's first page, and is paid to the port's people less the levy, as a ship's maintenance was (SYS-21). Not under siege.
- **The ship the player flies costs nothing by the day** (SYS-21). The human's: "It's unnecessarily stressful to the player to watch their money slowly go down and it's not an amount that causes them to change any behavior, in play
  testing no one likes the maintenance cost."
- **The bench** (CKP-3, F2) takes one above 0. It's a device every ship has. A weapon is picked, the worst first, and worked on one of two ways; how far off it's left says how it's left, from -10 for nowhere to the bench's best
  for as good as can be, and a weapon is never left worse than it was found. The basic bench's best is +5. It only opens under way.
  - **Zeroing.** The gun throws off the mark by 4 to 9 clicks across and up. A group of three is fired and seen on a target, and two wheels bring the next one in. Four groups. A worn mount has play in it: a wheel turned back
    takes up a click or two of slack before it moves anything, each wheel moves the other a little, and the rounds scatter more. What counts is where it throws when it's set, not where the last group fell: within three
    quarters of a click is full marks, and four and a half is none.
  - **Tuning.** The weapon's signal against a steady one, as a figure on a scope, with a knob for its pitch and one for its phase. With the pitch out the figure tumbles; with the phase out it's still, but flat; in tune it's a
    still ring. The pitch wanders while it's worked on, faster for a worn weapon, so it has to be caught and locked. Thirty seconds, and it's left as it is when they run out.
  - Either way works on any weapon, so that the two can be compared.
- **A precision bench** is a part for the bench's place inside the ship (MIL-39's Inside, `Fittings.INSIDE`): 30,000 credits, the Authority's, bought and sold as a program is. Its best is +10. The place is never empty: with
  nothing bought it reads Basic bench, and taking the better one out goes back to that.
- **What the simulation keeps** is a text beside the ship's parts (`Refit.wear`, "mount=points|part"), which it doesn't read. It goes with the ship through a save, a change of parts, and a change of which ship is flown, and is
  gone with the ship. A mount whose part has changed is as new. `tests/condition.gd` and `make tour-bench` check all of it.
- *Not built:* a condition for the fleet's other ships; skill that goes up with practice (the human's, for later); sounds for the bench.

