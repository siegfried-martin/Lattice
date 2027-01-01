# Economy: money (ECO)

Where money enters and leaves the world, what planets earn and spend, how spending
decisions are made, and why planets turn pirate. Goods, population and prices are in
`production.md`; who moves goods is in `trade.md`.

## Principles

- The simulation is authoritative: goods exist on real ships, and markets move because
  real cargo arrives or doesn't.
- Wealth is the root of military power (FAC-4), so the economy decides who can fight.
- Economic warfare is real warfare: killing a planet's trade hurts it through the value
  lost, not an artificial penalty.
- Every playstyle works on its own; a merchant who never fires a shot can grow powerful.
- The player never has to memorise the supply chain. They see its effects: prices,
  shortages, missions.

## Money in

### ECO-1 New money is an even grant to every planet `v1`

*(proposed, price round: built; supersedes the grants below)* **New money goes to the
citizens, per head** (into the markets' tills before the price round). The world keeps about
the same money per head: each day a thirtieth of what's missing is paid out by population
(`econ.money_close_days`). So a growing world gets more, what the sinks drain is
replaced, and nothing is printed while there's enough. No planet's government is paid
for existing.

*(proposed, money round part 6: built)* **New money is mostly a grant per head,**
`econ.grant_per_capita` a thousand people a day, plus a small flat part per planet
(`econ.grant`). With no flat part a small planet's grant barely covered its operating
costs, which have a flat base: it couldn't pay for food, shrank, and got less, and 13% of
planets a year turned pirate. A big planet has more people, each making more than it eats, so
it has more to spend. "I would expect large planets to still have more buying power …
not because of economies of scale but just simply through having more people." Growth
is no longer braked by the grant but by the waste of size (PRD-2): a crowded planet's
people use more life support each, so it settles at the size its production and
imports can feed. The even grant below is superseded; its reasoning is kept as the
record.

*(proposed, money round: built)* **New money is an even grant to every planet,** the
same amount each day whatever its size (`econ.grant`), paid to the treasury. The
population doesn't buy anything: it consumes from the state's own stock (ECO-2), so
there is no wage and no purchasing power. *Before the money round,* each population had
purchasing power scaled by its size and productivity, which became money only when it
bought goods.

- **Why even, not per person:** a grant that doesn't grow with a planet is inefficiency
  at scale. A big planet pays more to make its own food and to run (ECO-4) from the same
  grant, so a rich planet can't grow without limit; a small one spends its spare money
  on food and luxuries and grows. "Even per planet is still correct … Small planets will
  use their excess money to buy more food and luxuries and grow more, which provides our
  balancing mechanic."
- **Why not per person:** money tied to headcount gave a starving planet no relief, since
  its money fell as fast as its need. Now a planet that shrinks keeps its grant and has
  fewer mouths.
- **Why a grant at all:** sinks drain money (ECO-5), so without a source the total only
  falls. A central bank would overcomplicate it for little gain.
- **What stays:** smugglers' sales to the population are still new money (PRD-6), and
  missions' free money stays the named exception below.
- *Open (OPN-47):* a blockaded planet keeps its grant, which REJ-16 rejected for
  population money.

*(proposed, roles round)* **Named exceptions for missions** (MSN-5): a mission may create
free money when that's a small fix and reworking the model would be a big one. Each is a
named tunable, its own metric flow and a line in `DECISIONS.md`. Starting wealth for new
characters is the precedent (SYS-18).

### ECO-2 Every planet is a state trader `v1`

*(proposed, price round; supersedes this rule)* The citizens own the goods and the money and
trade them themselves: see ECO-17. To the player it's still the planet's trade goods screen. The floor on life support stays.

The governor decides what the planet produces (PRD-9) and owns the output. Sales of the
planet's own production go to its treasury. There are no private producers or shop
owners. **Every other trader (merchants and the player) buys from and sells to the
state;** contraband, sold by smugglers straight to the population, is the exception
(PRD-6). To the player this is the planet's trade goods screen.

*(proposed, money round: built)* **The population eats from the state's
stock,** the same pool merchants buy from; it doesn't buy. A planet earns from its
exports, the tax and its grant (ECO-1), and pays for imports, making goods and running.
A broke planet starves because it can't pay merchants for food, not because its people
can't afford it. "If there's a reason we need to represent the citizen as a separate
consumer outside of the planet market let me know but I don't see it." There wasn't one.

- **A floor on life support:** the planet won't sell a life-support good to traders
  below `price.sell_floor` of its reserve, so a merchant can't empty it at any price.
  Osmosis (SYS-6) stops there too.

*See:* REJ-18.

### ECO-3 The transaction tax `v1`

The governor taxes other traders' transactions at the planet's market, sales and
purchases alike. A planet's income is its own sales, plus that tax, plus tribute from its
vassals (FAC-6).

*Consequence:* a planet whose merchants stop coming loses three ways at once: its exports
pile up and their price falls, the goods its population wants stop arriving, and its tax
base shrinks.

*(proposed, market overhaul; kept in the price round)* **It stays beside the production tax**
(ECO-18), small and fixed at 5% *(2026-12-29: up to 15% where the player governs, CHR-24)*, paid to the treasury by merchants only. It's kept small
because it works like extra shipping cost and stops the trips barely worth making. It's the governor's income from trade passing through, so holding a
hub pays. Setting it per planet is `later`.

### ECO-17 Two purses `v1` `proposed`

*(price round: built; replaces the three purses of the market overhaul)* A planet's money
is in two purses, and each has an owner who wants something. **A market is where owners
trade, not an owner itself.**

- **Citizens** own what they make, one stockpile of every good, and their own money. They eat
  from the stockpile, sell from it and buy into it.
- **The treasury** is the governor's: the production tax (ECO-18), the transaction tax (ECO-3)
  and taxes from vassals (FAC-6, FAC-21) come in; bills (ECO-19), projects, defence and war go
  out. Parts are bought from the citizens, so that money stays on the planet.

**How they trade:**
- **Merchants and the governor buy from the citizens and sell to them,** at the price in
  PRD-10. The money goes straight to or from the citizens.
- **What citizens make for themselves needs no sale:** it goes into their stockpile.
- **A trade deficit corrects itself.** A planet that buys more than it sells runs low on
  money, so its prices fall: imports slow and its own goods look cheap. There are no loans.
- **The first merchant to arrive gets the better price.** Each unit sold adds to the stockpile
  and takes from the citizens' money, so the price falls as they sell. Nobody sees a planet's
  money; its prices are what tell a merchant it's poor.

*Why:* the market had its own cash and nobody owned it. It kept the margin of every trade with
no one to spend it, and needed a discount, a money injection and payment on the dock to give
it back. With its cash unlimited the margin still piled up there, and the world shrank from
118 to 91 million people in five years (REJ-46).

### ECO-18 The production tax `v1` `proposed`

*(price round: built; replaces the levy on what citizens sold)* Each day the treasury takes
15% (`econ.levy`) of the **surplus** citizens make: the value of the day's output at the
planet's own prices, less the inputs used and the life support they need.

- **It needs no sale,** so goods eaten at home and goods exported are taxed alike and the tax
  doesn't discourage trade. Paid in credits, it pushes a planet to export: whatever part of
  it leaves for the liege and the faction has to be earned back.
- **It can't starve anyone,** and it takes only money citizens have. Nothing is owed (ECO-19).
- **A governor gains from trade:** exporting raises the price of what the planet is good at,
  and so the value taxed.
- **Why 15%:** 25% less the running costs that went (ECO-4) would be about 10%. The human:
  "Governors do more exciting things with money than citizens like projects and merchants and
  fleets and war."
- *(2026-12-29: built)* **The player sets it at a planet they govern** (CHR-24), from 5% to 30%. Each point above the usual 15% costs a point of order, and each below brings one
  (PRD-22, `civil.levy`). A new governor starts at the usual.
- *(later)* Other governors set it from the planet's needs.

## Money out

### ECO-4 Planets have operating costs `v1`

*(proposed, price round: built)* **No base operating cost for now.** It pressed governors
toward piracy, but turning pirate is now a comparison of incomes (ECO-13), and it paid nobody
for anything. It took about 65% of the levy and was about 85% of all money sunk. Patrols and
policing, which a governor chooses, are still paid for. It would make sense again if crews
were characters who could spend it. The rest of this rule is the record.

Planets pay to exist: base operating costs and patrol and policing upkeep (MIL-5,
PIR-15). *(proposed, market overhaul,
stage 1)* They're purely per head, so a small planet's levy covers them.
These are **larger than Authority dues**. Their purpose is pressure on
governors: a governor has to keep making money, or the planet drifts toward piracy
(ECO-13). *(proposed)* Operating costs scale with population, so the pressure comes from
margin, not size; flat costs would make small planets always go pirate and big ones never.
*(proposed, roles round)* The steward's salary is an operating cost (FAC-16). *(court
round)* It's now a share of income, as the governor's own share is (FAC-21).

### ECO-5 Sinks `v1`

The economy needs sinks or money piles up. **Operating costs are the baseline sink,** in
peace and war alike; *(proposed, round 4)* **the cost of making goods** (PRD-7) is the
other, and the one that scales with trade: money is created as goods are bought and sunk
as they're made; **war is the amplifier**, raising patrol costs and destroying fleets
that must be replaced; **raids are a small sink of their own** (MIL-15).
*(proposed, money round: built)* Making goods no longer sinks money (PRD-7); the grant
(ECO-1) is sized against operating costs, fleets and ships.

| True sinks (paid to nobody) | Circulates (moves money, removes none) |
|---|---|
| Planet operating costs and patrol and policing upkeep | Tribute, patronage, ceasefire tribute |
| ~~*(proposed, round 4)* The cost of making goods (PRD-7)~~ *(money round: a threshold, not paid)* | |
| Fleet running costs *(economy round: maintenance paid to the port, crews free; see SYS-21)*; ~~fuel~~ *(supply-chain round: fuel is a good, paid to the planet; only the emergency depot's is a sink)* (ECO-11) | Stipends and merchant salaries |
| Equipment (ECO-6); ~~munitions refills, recruited ships~~ *(money round part 6: parts, paid to the planet)* | Trade between characters and the state, ships and munitions included |
| *(money round part 6)* Parts a yard lacked, rushed in at `price.max`; insurance premiums | *(money round part 6)* Static defence: parts drawn from the planet's own stock |
| Authority dues spent on network maintenance | Pirate hire pay and loot sales |
| Raid losses; ~~the osmosis margin (TRD-13)~~ *(money round: split between the planets)* | Contraband sales (lawful population to smuggler to pirate planet) |
| | *(proposed)* Bounties (root to commander, MIL-18), spoils (captured planet to its captors, MIL-19), loan fees (MIL-3) |

*(proposed, war and fealty round)* Bounties and spoils move money, but they end in ships
bought to replace those lost, which is a sink: treasury to commander to shipyard.

Destroying goods isn't a money sink: the money that paid for them has already moved on
(REJ-21).

*(proposed, price round)* With no base operating costs (ECO-4) the sinks are much smaller, and
so is the new money that replaces them (ECO-1).

*See:* CHK-7.

### ECO-6 What the economy didn't make is paid to nobody `v1`

*(proposed, money round part 6: built)* **Ships, munitions and static defence are made
of parts** (PRD-1), a good planets make and merchants trade. A character buys a ship's
or a refill's parts from the planet it's at, at that planet's price, and the money goes
to its treasury; what the stock lacks is rushed in at `price.max` of the base price, a
sink. A planet's security draws parts from its own stock (MIL-5). The human: "it will be
another dump and create something other than growth as economic activity." The worry
below, border planets growing rich refitting fleets, is met by where parts are made:
producers in the interior are paid, and a front without a parts maker imports them.
Equipment stays paid to nobody; *(supply-chain round)* fuel is now a good (ECO-11).

*(2026-12-29: built)* **A yard sources its parts,** so a ship costs much the same from one yard to the next. The human: "some places are 5 times more expensive than
others… way too much variance in price for a commodity that characters wouldn't mind going elsewhere to purchase", though "it's fine to have a little variance, it was fun to
shop around." No planet holds the parts for a big hull, so nearly all of one was rushed in at five times the base price. Now the yard buys the cheapest next parts from its own stock and
from every planet within `yard.reach_days`, at their price and the carriage. Whoever sells is paid, and keeps `yard.keep` of its reserve; the carriage is a sink. It
buys nothing from enemies, pirates or planets under siege, or by the Lattice past a blockaded gate. Only what nobody has is rushed. Munitions are bought the same way.

In v1, munitions refills, recruited ships, equipment and fuel aren't produced by the
economy, so the money spent on them is a sink. If a planet were paid, it would earn money
for something that cost it nothing, and border planets, which ought to be poorest, would
grow rich refilling the fleets fighting there. When these come into the economy
(`later`), the payment goes to the planet that made them.

### ECO-7 The peace and war cycle `v1`

In peace, ships, weapons and munitions accumulate and treasuries fill, which makes war
attractive. War consumes them, treasuries drain through stipends, and peace starts to
look better. This is an outcome to check for, not a rule.

*(proposed, war and fealty round)* Round 4 couldn't produce it: a war cost a treasury
almost nothing. Bounties paid by the root (MIL-18) are what drains it now.

*See:* DIP-4, CHK-8.

## Spending decisions

### ECO-8 Every spending decision is a budget decision `v1`

Whether to retake a planet, subsidise one, defend one or launch a raid is decided on
**believed value**, **full cost** and **what's available**, by **one decision model for
every spender** (governors, lieges, roots, commanders, merchants).

- **Full cost includes the aftermath:** retaking a planet costs the campaign plus
  rebuilding it.
- **The winner can't take everything.** An explicit spread rule stops the top
  opportunity starving all others; risk tolerance sets how concentrated spending is (a
  bold ruler goes all-in, a cautious one spreads thin). *(open)* Diminishing returns per
  opportunity, or a cap on any one item's share (OPN-18).
- **Speculative spending is allowed,** so **treasuries can go negative**, with pressure
  that grows the longer they stay there (OPN-18).
- **Value is subjective:** shaped by risk tolerance, relationships and possibly stale
  information (INF-2).
- *(proposed, money round part 6: built)* **Spare money is spent.** A planet's budget
  sizes and values its options on its means: net income plus its treasury beyond
  its reserve, spread over `budget.drawdown_months` (SYS-5). "Hoarding
  money should not be acceptable."
- *(proposed, reserve round: built)* **A reserve, and what's cut first.** A planet keeps
  a reserve of some months of its net income. Below it, it stops growing (no new
  commanders, campaigns or patronage) and refills the reserve from income; peacetime
  upkeep is trimmed as the treasury falls; defence under threat is cut only in debt
  (SYS-5). "Unless a faction is on the verge of annihilation I expect any decent sized
  faction to have a decent reserve."
- *(proposed, money round: built)* **Life support comes before luxuries.** A planet in
  the red stops buying luxuries but keeps buying life support on credit, to its credit
  limit; merchants who see it stop carry it food instead (SYS-3, SYS-7). "They should
  also prefer life support over luxuries."
- *(proposed, roles round)* **A planet's budget has two deciders:** the governor sets
  how much goes to war and defence and how it's spent; the steward spends the rest. Each
  line reads its decider's risk tolerance (CHR-4, FAC-16).

### ECO-19 No debt `v1` `proposed`

*(market overhaul, stage 1)* **No purse goes below zero:** not a planet's, not a
character's, not the player's. There's no lending. (MIL-3 lends commanders, not money.)

- **A short treasury pays its bills in order** until it's empty: the Authority's dues,
  running costs, commanders' and scouts' stipends, the steward, policing, the governor's
  own share. Taxes aren't bills; they come off income as it arrives (FAC-6).
- **Unpaid commanders leave** after a second missed month (`hire.missed_months`), and
  think less of the governor for each.
- **Campaigns are paid up front** from the war chest. A bold governor lets the chest run
  lower; it can't borrow.
- **A character who can't pay** sells ships, smallest first, and with one left drops to the
  bottom rung at zero (CHR-16). Nothing is written off.

*Why not debt:* the best case is who you owe, and a negative balance has no lender.
Writing it off printed money.

### ECO-20 A poor planet petitions the capital `v1` `proposed`

*(market overhaul, stage 5)* Lieges help by asking for less (FAC-15). When that isn't
enough, the steward petitions the capital for a grant to the planet's citizens.

- **When:** the levy is at its ceiling or the treasury can't cover a month's costs, at most
  one petition a week.
- **How:** a messenger carries it, with the planet's figures, straight to the capital (an
  exception to INF-8's hop by hop); the reply comes back the same way and releases the
  money. A messenger is safe on the Lattice and can be lost at a blockaded gate or in open
  space. If it's lost nothing is paid, and no money is lost.
- **The capital weighs** the tax the planet has paid, its people, its place, its loyalty,
  and whether the faction's treasury (FAC-23), which pays, can spare it. A grant is a `help_sent` deed, a refusal
  `help_missed`.

## Money within a faction

### ECO-9 How money moves inside a faction `v1`

- **Tribute** flows up (FAC-6).
- ~~**Patronage** flows down (FAC-7).~~ *(market overhaul: rate cuts and the capital's grant, ECO-20)*
- **Stipends** for vassal commanders serving the liege flow down (MIL-3).
- **Merchant salaries** flow out from the root (TRD-3).
- *(later)* Loans with interest, only if the above and negative treasuries aren't enough.
- *(proposed)* Trade deals between planets for large standing flows, only if the
  simulation shows planets need them.

Well-run factions can reabsorb a struggling planet; badly run ones leave it failing,
which is intended.

## The Trade Authority's dues

### ECO-10 Two tiers, and it's binary `v1`

- **Network access:** a planet pays for its own ships to travel the Lattice.
- **Gate holding:** a planet that holds gates (WLD-5) also pays for the right to control
  entry and exit there.

*(2026-12-31, the human's: built)* **A hop lane costs a little more.** "It's not like a usage toll. I think there is a fee from the planet to CTA for the use of the lattice gate... also make
a much smaller fee for having a hop." A lawful planet with a hop lane, to another planet, to a moon or to its gate (WLD-9, WLD-11), pays `dues.hop` a month with the rest. It isn't a third
tier as gate holding is: the gate's dues are its holder's alone, and every planet with a lane pays this, once, however many lanes it has. *(The assistant's)* the figure, 150 in the
game's world (`v1.toml`), a tenth of a gate's, and none where a config doesn't say; and that it's per planet and not per lane. Most planets have a lane (three in five of those that
could, by a gate), so most pay it.

*(proposed, roles round)* The Authority also earns its cut of the deliveries on its
board (MSN-7).

A gate holder pays the higher tier or becomes a pirate planet. There's no lawful middle
state of an unpaid, closed interchange, because the player couldn't tell it from a pirate
one. *(open)* Tier amounts against the trade advantage of holding a gate (OPN-19).

*See:* REJ-19.

## Fuel

### ECO-11 Fuel is a good `v1` `proposed`

*(proposed, supply-chain round: part 2, built)* The human: "we might as well build in the fuel
economy for the same reason, it will change the market significantly (in this case tying
logistics and information economy to the real economy)… Lattice fuel has extraction and
refinement only."

- **Fuel is refined from Lattice ore** (PRD-13) by refiners, and sold at planet markets
  like any good. The money goes to the planet that sells it, not out of the world.
- **Every planet stocks it:** its reserve is `good.fuel.reserve_days` × (N ×
  `good.fuel.consumption` + the fuel ships ask for there a day, averaged over a month,
  met or not), and a refiner of it holds for its sales too. So merchants carry fuel
  everywhere, and a blockaded system runs dry and dear. Pirate planets sell it too.
- **A ship buys fuel where it sets off onto the Lattice,** at that planet's ask, for the
  length of the trip × `fuel.burn` × its ships. Plans read the same price.
- **No ship is stranded:** what the stock can't supply is bought at `fuel.emergency` ×
  base price from the Authority's depot, and that money leaves the world (ECO-5).
- **Fuel is a small cost:** "Pick a low number that sounds ok and tweak if the whole game
  becomes a fuel war." *As built:* `fuel.burn` 0.3 units per sector width per ship, which
  at base price costs about what the fixed price did; measured, then tuned.
- Fuel cells and fuel as a refining input wait (PRD-13, later). Carrying fuel as cargo is
  trade like any good; filling a ship's tank still costs no cargo space (ECO-12).

*History:* in v1 to the reserve round fuel was a fixed local price set at world build,
cheap in the core and dear on the fringe, and the money was a sink. *Why it was:*
"everyone needs fuel, so as a good it would drive the whole trade network and every fuel
rule change would ripple through everything." That's now the point.

### ECO-12 Capacity costs weight; contents don't `v1`

Fuel tank and missile magazine size are fitting choices that cost weight like any other
fitting. **Filling them costs nothing in weight or space:** fuel and munitions never
compete with cargo. Buying a missile must never mean dropping cargo.

*(open)* How weight affects a ship (OPN-28).

## Turning pirate

### ECO-13 Piracy is an economic outcome `v1`

*(order round: built 2026-12-23; replaces the governor's comparison of incomes below)* **A planet revolts when its order is
low** (PRD-22). The human: "low order is the driving stat that causes planets to rebel or go pirate. I've actually thought
for a while that using happiness for this didn't make a ton of sense."

- **Below 40% order** (`civil.revolt_below`) there's a chance each week, larger the lower it is.
- *(garrison round: built 2026-12-23)* **Fleets there hold it down.** With `civil.garrison` combat power for each million people there's
  no revolt, and with less it's rarer in proportion. The governor's own fleet, its commanders' and an army's garrison all count. A
  governor whose planet may revolt pays more to keep commanders.
- *(guard round: built 2026-12-23)* **One without enough asks its liege for a fleet,** and failing that posts a mission to hold it (MSN-17).
- **In pirate country a planet with no vassals turns pirate:** where the pirate planets in reach of open space are stronger than
  its own faction's planets there.
- **Elsewhere it breaks away,** with its vassals, and its old faction declares war on it at once. So does a lord with vassals in
  pirate country.
- **A capital can only turn pirate:** it has no one to break away from (OPN-37).
- Two other ways out stay as they were: a governor who dislikes its lord changes sides (FAC-11), and a strong lord may rebel
  (FAC-20).

*(proposed, market overhaul, stage 2; superseded)* **A governor turns
pirate when it pays better.** The human: "contraband makes planets happier but less
productive and is untaxed commerce. The problem with just using unhappiness is that an
unhappy planet will just lose population… If a governor is broke he can just cut services."

- **Lawful income:** the levy and transaction tax on legal trade, less taxes to liege and
  faction, dues and running costs.
- **Pirate income:** the same levy and tax on its contraband trade, with no taxes or dues
  and low costs (ECO-14), and most of its legal trade gone with the Lattice.
- **The weekly chance** grows with how much better piracy looks and with the governor's
  boldness, and shrinks with its opinion of its liege.
- **A planet with vassals** no longer secedes from failure, only through a lord's ambition
  (FAC-20).

- *(enclave round: built 2026-12-22)* **Only in pirate country:** the pirate planets within `pirate.range_days` of open
  space must be stronger than its own faction's planets there. The human: "an area with better pirate support than
  faction support."

So rich trading planets have too much to lose, and poor, heavily taxed ones near a haven
are likeliest. *Watch:* each new pirate planet can supply its neighbours.

A planet whose income can't cover its operating costs drifts toward piracy, and
eventually renounces its faction and the Authority to join the pirate faction (PIR-3).

*(proposed)* **Failure has two causes and two outcomes.** A planet fails when it has
been in deficit long enough, or when its population has been hungry and miserable long
enough (PRD-2); isolation from the Lattice shows up as hunger before it shows up in the
treasury. *(proposed, round 3)* Failure is **a chance each week, not a deadline:** it
grows as happiness goes further below neutral and as debt deepens, under one scale factor
for tuning. A failing planet **rebels**:

- **with no vassals, it turns pirate** (PIR-3);
- **with vassals, it secedes** as an independent faction, taking its branch, and its old
  faction **declares war on it** at once. A small rebel faction against its old root is
  meant to be unlikely to last.
- *(open)* A failing root with vassals has no one to rebel against (OPN-37).
- *(proposed, ambition round)* Failure is one of two causes of rebellion; the other is
  a strong lord's ambition (FAC-20), which ends the same way.

Nothing at world generation decides where piracy lives: planets far from the Lattice
go hungry first, so they rebel first.

- *(proposed)* **Damped like defection:** a treasury buffer, plus a deficit that must
  persist for a while before a governor turns, keeps it an individual or regional event
  rather than a map-wide wave when a war cuts a trade route.
- **Levers short of rebellion:** buying legal luxuries, spending on policing, cutting
  patrols.
- **Debt a planet leaves behind when it turns pirate is ignored.**

### ECO-14 Pirate planets have a low cost base `v1`

A pirate planet has much lower operating costs and pays no dues, so a new one has a
decent chance to prosper despite a weak economy and no Lattice access. Strategic ones
usually get retaken; lasting ones gather where nobody cares to take them back, on the
fringe. **Flips near the Lattice are short.**

*(proposed, price round)* With no base operating costs anywhere (ECO-4), its edge is no dues
and no taxes to a liege or faction.

*See:* REJ-20.

### ECO-15 Repeated collapse is intended `v1`

A faction at war on two fronts prioritises one; a planet on the other border, drained by
raids, turns pirate; the faction retakes it but doesn't invest, and it falls back. Places
that collapsed recently are likeliest to collapse again. This is realistic and wanted.

*See:* CHK-9.

## The merchant playstyle

### ECO-16 No caravan cap `v1`

Bannerlord caps caravan play because a bigger caravan is slower. Lattice doesn't: a
player commanding large freighters can start to move markets, and that's intended. Size
costs speed in open space, but the Lattice is fast either way. Hiring other ships is open
to any character who can afford it.
