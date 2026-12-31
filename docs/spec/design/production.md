# Production, population and prices (PRD)

What goods exist in v1, what populations need, how planets make goods, and how prices
form. The formulas are in `sim/systems.md` (SYS-1 to SYS-4).

## Goods

### PRD-1 The v1 goods `v1`

- **Life support:** food, water, oxygen.
- **Luxuries:** *(proposed, round 3; was three)* **eight goods**. Six are regional: each is
  made mainly in a couple of culture regions. Two are fringe goods, made mainly on
  fringe worlds, a reason for a distant planet to be settled at all (WLD-6). What they
  are is flavour; the names are placeholders (OPN-35).
- **Contraband:** one good, a luxury that gives more happiness and carries a
  productivity penalty (PRD-6).
- *(proposed, money round part 6: built)* **Parts:** one materiel good, never eaten.
  Ships and munitions are bought as parts (MIL-4), and planetary security draws on them
  (MIL-5). A planet holds a reserve of the parts it uses, plus a little per head
  (`good.parts.consumption`), so a planet that spends on defence or sells ships bids for
  them. At least `gen.min_producers` planets in the world make parts at medium or better
  (PRD-8). Parts are bought only out of a treasury in the black, like luxuries (ECO-8).
  *(proposed, production round: built)* Every planet can make parts, most at the floor
  efficiency (PRD-7), so a planet cut off from the specialists arms itself dearly.

*(proposed, supply-chain round)* **Raws, components and fuel** join them (PRD-13): seven
raw materials, eight components and fuel. Luxuries and parts are made from components,
and parts can also be made from scratch, dearly (PRD-18).

*Why:* the smallest list that exercises shortages, comparative advantage, luxuries and
smuggling. *(Round 3)* Three luxuries were too few: nearly every planet made one, so
they were glutted everywhere and no luxury trade was worth running.

## Population

### PRD-2 Life support holds and grows a population `v1`

A planet's population has a **size** and a **happiness**. Size sets how much it consumes
and how much labour it has.

- A population needs **all three life-support goods to stay.**
- *(order round: built 2026-12-23)* **Crowding costs order, not happiness, and that's what caps a population.** The bigger a
  planet the harder it is to govern, and growth slows and stops as its order falls (PRD-22). Growth still needs
  happiness. The human: "we can use this for population cap instead of current mechanic. Large planet population can be
  a reason for loss of order as well."
- *(proposed, price round: built; replaces "size wastes life support" and the growth rules
  below; the crowding half replaced by the rule above)* **Growth follows happiness, and crowding lowers happiness.** Luxuries make people
  happy, happy people have children, and the bigger a planet is the more luxuries it takes to
  keep it happy. So it stops growing at the size its luxuries can please. An unhappy planet
  doesn't grow, and its people leave by ship (MSN-16). Everyone eats the same wherever they
  live. The human: "crowding should decrease happiness instead so it balances growth. This is
  an artifact of the old way before planets could produce all their life support needs."
- *(proposed, production round: built)* **Luxuries grow it.** Growth follows the
  luxuries the population ate that day, full at `pop.full_lux` full uses (PRD-4). Life
  support keeps a population; luxuries grow it. "Growth is entirely dependent on luxury
  goods, assuming a planet is not starving." Before, growth followed the excess of the
  scarcest life-support good over its reserve; once every planet can feed itself
  (PRD-7), that would grow every planet alike.
- *(proposed, wealth round: built)* **Variety grows it.** No one luxury counts for more
  than `pop.lux_good_max` (0.6) of a full use toward growth, so full growth takes five
  luxuries at full use; one local glut can't carry a planet. The human: "we need to
  increase the variety bonus for luxuries significantly." World growth over 5 years fell
  from ×1.49 to ×1.39. *Found:* it doesn't make the makers of a scarce luxury rich: a
  planet sells at its own glutted price and the margin goes to the merchants.
- *(proposed, wealth round: built)* **Variety is rewarded and monotony punished.** A
  planet counts the kinds of luxury it eats (at `pop.variety_min`, 0.2 of a full use,
  averaged over a month). Its growth's luxury term is × (1 + `pop.variety_bonus` (0.25) ×
  (kinds − `pop.variety_ref` (6.5))), at least 0: eight kinds grow it more than a third
  faster, three kinds barely at all. The human: "increase luxury variety bonus combined
  with penalizing lack of variety to keep the net result similar but encourage trade and
  wealth of planets with rare resources." The reference sits where the growth comes
  from: diverse planets eat 6 to 8 kinds (centred on 5, growth rose to ×1.65).
- **A population missing any of the three slowly shrinks.** Never a sudden die-off.
- *(proposed)* **Hunger hurts happiness:** a shortfall pulls happiness down, and a
  miserable population has fewer children and leaves. It's low order that brings revolt (PRD-22, ECO-13).
- *(proposed, money round part 6: built)* **Size wastes life support.** Each head uses
  (1 + (N ÷ `pop.crowding`)²) times the base consumption: small planets barely, big ones
  a lot. A crowded planet needs more food per person and its growth stops where production and imports can't keep up. "I
  will need another mechanic to show waste with large populations so they don't grow
  infinitely." This answers OPN-38 (retired) in another form: use per head rises rather
  than output per head falling.
- *(proposed, production round: built)* **And it wants more luxuries.** Growth is the
  luxury term less (N ÷ `pop.crowding`)², so a crowded planet needs more luxuries to
  keep growing, and loses people slowly when it can't get them. A well-supplied planet
  levels off near `pop.crowding`; a poorly supplied one smaller. *Why:* once life
  support is cheap and idle labour can always make more, the waste of life support no
  longer binds; and luxury supply grows with the population that makes it, so growth
  from luxuries alone never stops.
- *(proposed, round 3)* **Happiness scales growth:** unhappiness slows growth, more the
  unhappier, with diminishing effect. Happiness above neutral may speed it a little
  (off to start).
- *(experimental, amber round: built, 1 by default)* **A luxury's potency**
  (`good.<lux>.potency`): a full use of it counts as that many toward growth, and a planet
  holds that many times its reserve of it, so it bids for it as it values it. *Found:* at
  3, amber was carried two and a half times as much.

*Consequence:* each planet settles at the size its own production plus imports can feed.
Merchants literally keep populations alive, a blockade shrinks a planet slowly, and a
peaceful trade network grows everyone. A planet that loses trade loses its export
income and the tax as well as goods. *(proposed, money round: built)* With the even
grant (ECO-1), a shrinking planet keeps its income and has fewer mouths, so it recovers;
a growing one has more to feed and run from the same grant.

### PRD-3 The governor's growth factor `v1`

Each governor sets a **growth factor** that scales growth. Fast growth eats reserves, so
it makes shortages, overshoot and shrinkage likelier: the factor trades growth against
safety. It comes from the governor's risk tolerance (CHR-4).

### PRD-4 Luxuries and happiness `v1`

*(proposed, round 3)* **Happiness is a signed scale with 0 as neutral,** not a share
from 0 to 1, and it has no hard caps.

- **It settles toward a level.** Each planet has a target happiness, set by what its
  people get: luxuries push it up, hunger and the lack of comforts pull it down.
  Happiness moves a little toward that target each day, so a planet's mood follows
  its conditions with a lag instead of drifting to an extreme. Shocks (a capture) knock
  it down directly; it recovers toward the target.
- **Each luxury has diminishing returns of its own,** so the tenth unit of one luxury is
  worth less than the first of another. Variety pays without a separate bonus.
- **Life without luxuries is mildly unhappy:** the target sits below neutral with
  none, which is the degradation that keeps luxuries in demand.
- **Consumption** of each luxury rises with how much surplus stock there is, and falls as
  the population gets happier: a contented population buys less, so its rate of
  consumption slows.

*Why:* the old rule added each day's luxury happiness and subtracted a fixed drain.
At full use the two were nearly equal, so a small difference compounded and planets
piled up at 0 or 1, with hardly any in between.

### PRD-20 The household stockpile `v1` `proposed`

*(market overhaul, stage 1; replaces PRD-2's variety rules and PRD-4's appetite)* The
human: "have a stockpile of luxuries that gets consumed and makes them more happy the more
variety in the stockpile."

- *(price round: built)* **There's one stockpile,** the citizens', for every good. The
  market's separate stock goes (ECO-17). How full it is sets the price (PRD-10).
- **Citizens use up a fixed share of their luxuries a day** (`lux.eat_share`), more in a
  festival. The stockpile carries them between shiploads, so a missed delivery is felt slowly.
- *(2026-12-30, the human's)* **The better ones go first:** "I would rather eat beluga caviar than salmon roe, so the caviar gets consumed first." A mined luxury counts as two (PRD-19), and is used up twice as fast as a crafted one
  people hold as much of (`lux.prefer`). They use as much in all as before.
- **Each luxury has its own diminishing curve** toward happiness, so variety pays without a
  rule of its own.
- *(price round)* **Every luxury is worth the same** to citizens who hold the same of it, but a mined one counts as two (PRD-19). A
  rare one costs more only because it's rare, or takes more work to make.
- **Growth follows the happiness it brings** (PRD-2).

### PRD-5 Productivity `v1`

Happiness raises productivity, which scales output (PRD-7). *(proposed, money round:
built)* Before the money round it also scaled the population's purchasing power, which
went with the grant (ECO-1).

*(proposed, round 3)* **Neutral happiness is 1× productivity.** Above it productivity
rises toward a ceiling, and below it falls toward a floor, both with diminishing
returns: the first steps away from neutral count most.

- **The floor is the poverty floor:** a miserable planet can still just about feed itself
  at ordinary prices, with little left for luxuries. It's hard to climb out of, but it
  isn't a death spiral. Poor planets differ in how poor they are.
- What pulls a poor planet back up: cheap exports that draw merchants, its liege's
  patronage, labour shifting to what sells, and recovery toward its target once fed.
  *(money round part 6)* A stronger stabiliser, the waste of size, is built (PRD-2).
  *(production round)* And no planet starves for want of the knack: it can always feed
  itself, dearly (PRD-7).

### PRD-6 Contraband `v1`

Contraband raises happiness more than legal luxuries but **lowers productivity by more
than that happiness would have raised it**. *(order round: built)* It does so through **order** (PRD-22), in place of a
penalty of its own.

- **The population wants it:** it's the cheapest happiness there is. An unhappy
  population wants it more.
- **The governor hates it:** the point of a happy population is productivity.
- *(proposed, round 4)* **It's cheap to make** (PRD-7): what it costs is the risk of
  dealing in it. *(proposed, production round: built)* A pirate planet makes it at high
  efficiency, and a lawful one not at all.
- **It's bought from smugglers, untaxed,** so the treasury gets nothing, and the money
  leaves lawful space for the pirates who made it (PIR-6).
- *(proposed)* Contraband demand saturates, so a planet doesn't reach the bottom too
  fast.

The spiral (unhappy → more contraband → lower productivity → lower income → fewer legal
luxuries → more unhappy) has **piracy as its exit,** not a hard floor (ECO-13). Pirate
planets pay the same productivity cost for their own use. *(proposed, round 3)*
Happiness's own effect on productivity has a floor (PRD-5); contraband's penalty comes on
top of it, and happiness itself can keep falling.

*(smuggler round: built)* **People put some by.** They'd hold `pirate.stash_days` of what they want, and pay less the more
they have, so one planet's street fills up and a smuggler looks for another. They use a share of it a day. A smuggler
used to sell one day's wish at a time, always at the top price, and hop from planet to planet with the rest.

*(proposed, market overhaul, stage 2: built)* **It's habit-forming.** Use builds a habit that
raises demand, and fades over about six months (`pirate.habit_days`).

*Tuning target:* net positive for a population, net negative for its governor.

*See:* PIR-14, PIR-15, CHK-10, REJ-22.

## Production

*(proposed, market overhaul)* **Citizens pay for it** out of their own purse (stage 1), so a
smuggler's sale makes no new money. The share they spend on it grows with their
unhappiness and with a **habit** that buying builds and that fades over about six months
(stage 2), in place of a pirate planet's fixed craving.

### PRD-7 Every planet can make what it needs; three goods it makes well `v1`

*(proposed, production round: built)* **Every planet has an efficiency for every good:**
how much a worker makes of it. Output is population × labour share × efficiency ×
productivity; the planet owns it and it goes into the planet's market.

- **Three goods it's good at,** drawn at world build at high, medium and low
  (`prod.eff_high`, `_medium`, `_low`: 1, 0.6, 0.35).
- **Every other life-support good and parts at the floor** (`prod.eff_floor`, 0.2): any
  planet can feed and arm itself, at a fifth of a specialist's output per worker. "All
  planets can produce everything (sort of)… Planets should essentially never be starving
  though because they can always produce their life support resources, just at
  significantly reduced efficiency."
- **Any other luxury not at all.** A luxury is made only where it's drawn, so luxuries
  have to be carried.
- **Contraband only on a pirate planet,** at high, and a pirate planet makes no
  luxuries (PIR-3).
- **Drawn partly regionally:** neighbouring planets tend to share strengths (a farming
  region, a water region). That's what makes long hauls pay and gives regions identity.
- *(proposed, round 3)* **A luxury takes more labour than life support,** in proportion
  to its worth: a worker makes fewer bottles of wine than bushels of grain. Fringe
  luxuries take less than regional ones, so a fringe world has something worth selling.
- *(proposed, round 3)* **Fringe worlds draw more of their own life support** (GEN-6).
- **Making goods costs no money:** the workers' labour makes them (money round). A
  citizen's own food costs the planet nothing, and everything it sells to traders is
  income.

*Why:* comparative advantage from geography, without starvation as the price of a bad
draw. A planet that buys the food it makes badly frees its workers for what it makes
well (PRD-9): "As a planet, buying life support goods that you are inefficient at making
on the market increases your stockpile, allowing you to adjust and divert more
resources to what you produce efficiently according to what you believe the market will
buy." A blockade bites without starving anyone: the planet's workers go back to making
food badly, its luxuries stop, and it stops growing (OPN-47). War has a plain cost: the
labour that makes parts doesn't make luxuries.

*History.* Each planet made only its three goods. Round 3 had efficiency multiply output
and production free, and every market glutted at the price floor. Round 4 made each
unit cost money, efficiency setting that cost, and a slot idle when its bid didn't cover
it. The money round made the cost a threshold rather than a payment. The production
round drops the cost: idle labour (PRD-9) now stops a glut, and efficiency is output
again.

### PRD-8 Redundancy comes from geography `v1`

At world build, every good has **at least two or three producers per culture region**.
*(proposed, round 3)* That holds for life support. A luxury is guaranteed producers only
across its home regions together, and a fringe luxury across the fringe, so luxuries
have to be carried. *(proposed, money round part 6)* Parts are guaranteed across the
whole world. *(production round)* Every planet can make life support and parts at the
floor (PRD-7), so for them the guarantee is of specialists, the cheap source that trade
carries; for luxuries it is still of any supply at all.
*(proposed, supply-chain round)* The chain's goods have a guarantee of their own,
`gen.min_chain_producers` makers at any tier: each raw across its home regions, every
refined and manufactured good across the world (GEN-6). *(proposed, deposit round)* A
mined luxury has exactly its deposits instead (PRD-19).
The guarantee is per region, not per faction, because factions move and regions don't. A
faction can still lose a good by losing territory; that's the cost of losing it.

### PRD-9 Labour shifts toward what pays `v1`

A planet splits its labour across the goods it can make and **shifts it slowly toward
what pays**. *(proposed, production round: built)*

- **What a worker earns on a good** is its output × the good's worth at the planet:
  its price from the planet's own stock, without the price floor, so a glut beyond it
  still tells labour to leave.
- **Labour spreads in proportion to earnings^`prod.labour_sharpness`** (4). Workers
  differ, so most labour goes to what pays most and some to the rest; nothing jumps
  all at once from one good to another.
- **Leisure competes.** Idleness draws labour as if it earned `prod.idle_earn` (0.5; 2
  before the supply-chain round's part 4). Below
  that a good isn't worth making, so a glut stops its producers, the worst first. That
  sets each planet's floor from its own efficiency: a specialist makes food down to the
  bottom of the price range, a planet without the knack only near base price. Between
  them, merchants carry it.
- **It moves `prod.labour_shift` of the way each week** (0.2) toward that split.
- **Life support is covered first.** A life-support good under `prod.floor_days` (10) of
  use gets at once the labour that makes a day's use, from the idle and then from the
  other goods. No planet starves while its people can work.
- **Every good it needs competes on price.** A short good is dear, which pulls labour;
  a planet that buys its food fills its stock, the price falls, and labour moves to what
  it makes well. Stockpiles become a price signal, not a queue.

*(proposed, price round)* **This is what pulls a price back to its cost.** Scarcity sets a
price today; when a good pays more for a day's work than the others, workers move to it until
it doesn't. Nothing caps how many can
move to food: the worst planet feeds itself with about 60% of its workers.

*Why:* a queue ("fill life support first, then sell the rest") leaves no shortage for
merchants to fill: nobody would import food, so nobody would carry it and nobody would
specialise. One rule, earnings at the planet's own price, does both jobs.

*History:* before, the planet moved a fixed share of labour from its worst-paying of
three goods to its best each week, by margin over a unit cost (round 4).

*(later)* Building facilities for a fourth good, and governors investing to raise
efficiency (PRD-16).

## Prices

### PRD-10 Price comes from what citizens have and can pay `v1`

*(proposed, price round: built; replaces price from stock against a reserve, below)* **A
price is what the next unit is worth to the citizens, times how much money they have.**

- **What it's worth falls the more they hold of it,** and the more they hold of every other
  luxury. So a luxury running low is dear when there are few others, and less so among plenty.
- **It scales with their money per head.** With the same stockpile, half the money pays half
  the price. A planet that can't pay posts low prices, so it no longer looks like the best
  trade on the map.
- **An empty shelf has a highest price,** what the first unit is worth, instead of a price that
  runs to infinity and has to be capped.
- **Life support is worth almost anything when short and little once there's enough,** and is
  bought before luxuries.
- **Inputs, fuel and parts** aren't eaten, so they're priced by the stock against what makers,
  ships and governors use, times the citizens' money. If an input costs more than what it
  makes is worth, its makers' labour moves to something else.
- **What stays:** the price moves as you trade, a small spread, merchants pay the transaction
  tax (ECO-3), life support has a floor merchants can't buy below (ECO-2), and the player sees
  bands.

*Tried on toy planets first:* 10, 20 and 40 luxuries a day per 100 people sold at 3.45, 2.00
and 1.09, against 4, 2 and 1 for spending over supply. A luxury wholly gone went from 2 to 14
with the others gone too, 5 with them normal and 3 with them plentiful. Two planets good at
different luxuries went from 0.88 against 2.82 to 0.96 against 1.16, each with 15% more
luxuries. A weak planet losing 30% of its tax to another settled at half its money, still fed.

The rest of this rule is the record of the curve it replaces.

Each good at each market has a **reserve target**: a number of days of the planet's own
consumption (longer for life support than for luxuries). **Price rises smoothly as stock
falls below the reserve and falls as stock rises above it.** Out of stock means a very
high price.

- **Life-support prices are more sensitive** to reserves than luxuries.
- **A spread:** the planet sells a little above the curve and buys a little below it,
  plus the transaction tax (ECO-3).
- **The price moves as you trade:** selling 200 tons walks the price down as you go.
- **Market depth follows from population:** the reserve scales with consumption, so a
  small colony floods quickly and a capital absorbs a lot.
- *(proposed, wealth round: built)* **A planet short of variety wants more luxuries,**
  its luxury reserves up to `happy.variety_want` (1) higher as its kinds fall below
  `pop.variety_ref`, so the kinds it lacks are carried to it.
- *(proposed, wealth round: built)* **A maker weighs what its good is worth elsewhere
  against what it would sell for.** The human: "a planet balances what it believes
  something is worth vs what it would be willing to sell at", and "maybe a planet should
  also be willing to sell more stockpile or require less stockpile if it knows it can
  efficiently produce a good."
  - **It won't sell below `price.export_share` (0.2) of the mean price it knows at other
    markets** (INF-3), for each of its three goods. The floor also steers its labour
    (PRD-9), so what's dear elsewhere is made more here.
  - **It holds a smaller reserve of what it makes well:** smaller by up to
    `price.maker_reserve` (0.5), all of it at a high tier and in proportion below, so it
    sells more of its stock before its price rises. What it eats still follows its own
    need, not the smaller reserve.
  - *Why:* amber's four makers sold it at about 17 against 109 elsewhere, crystal's at
    17 against 150. Their low local price pulled their labour off it, the galaxy stayed
    short, and the margin went to the carriers.
  - *Found (4 seeds × 5 years):* a floor at 0.5 lifted the makers but halved the
    luxuries merchants carried, as their margin went to the makers and prices elsewhere
    rose with the shortage, raising the floor again. The smaller reserve alone carried
    38% more. Together, at 0.2 and 0.5: 24% more carried, crystal at its makers 17 to
    23, and its makers earn what an average planet does a head, where they earned less.
    A besieged maker of life support now runs short sooner, holding less of it.
- *(proposed, round 3)* **An unhappy planet wants more luxuries.** Its governor raises
  its luxury reserve targets as happiness falls below neutral, so at the same stock it
  offers merchants more. The planet has one money supply and one decision-maker: the
  treasury pays merchants, fleets and everything else, and the governor weighs them.
- *(proposed, money round: built)* **A rich planet pays more.** Money beyond what the
  planet keeps back raises every price it posts, on a curve with a ceiling. Merchants
  bring goods to planets that can pay, and its own producers make more at the higher
  bid. That's how spare money becomes food, luxuries and growth (ECO-1). "Small planets
  that have excess cash and nowhere to spend it should offer missions or just higher
  prices for goods, because they have more money and can offer more for luxuries and
  life support." Supply orders (MSN-15) pay the planet's price, so they rise with it.
  - *Why:* under the even grant, small and remote planets piled up money (a median 480
    months of running costs) because a price read stock alone. A rich small planet bid
    no more than a broke one.
  - The planet's exports cost more too, so merchants buy elsewhere. Cheap goods come from
    planets that make more than they keep.
- **The player sees bands** ("very high", "high", …) over a smooth curve underneath.

*Why:* the X-series model: simple, stable and readable, and the amount and the price are
the same fact, which is what the information economy needs. Discrete levels make every
merchant see the same jump at once and pile onto the same trade (REJ-23). Agent auctions
are harder to tune and read, and beliefs already give the emergence (REJ-24).

### PRD-11 Events keep prices moving `v1`

Price-from-stock settles into a steady state in peacetime, which would flatten the
information economy. **Events** stop that:

- **supply shocks:** a drought cuts a food world's output of food (× `event.drought_mult`)
  for 30 days; a bumper harvest raises one of its goods (× `event.bumper_mult`);
  *(proposed, production round: built)* both act on output, as efficiency does again
  (PRD-7);
- **demand shocks:** a festival raises luxury consumption for a few weeks;
- **regional shocks:** a drought across a farming region, so long hauls from the next
  region suddenly pay.

*(later)* Events become news that travels as facts, so a merchant who hears first can
trade ahead of the price.

*See:* CHK-14.

### PRD-12 Consumption is the goods sink `v1`

What's consumed is gone, so demand never runs out. Life support holds and grows
populations, luxuries keep them happy, contraband makes them happy and unproductive.

## The full supply chain

### PRD-13 Supply chains `v1` `proposed`

*(proposed, supply-chain round)* The human: "A supply chain gives us our missing link,
will be going in at some point, and fundamentally changes our economic model. So it's
pointless to balance the version we have." Idle labour (58% in the reserve round's runs)
had nothing to sell, because demand stopped at what populations eat. A chain gives
labour work at every tier, and makes scarce luxuries the open-ended demand.

- **Three tiers, wide not deep:** raw → component → manufactured.
  - **Raw** (extracted): metals, silicates, carbon, volatiles, rare earths and Lattice
    ore. *(deposit round: exotics, the fringe-only raw, removed for mined luxuries,
    PRD-19.)*
  - **Components** (refined), two raws each: alloys (metals, carbon), ceramics
    (silicates, metals), polymers (carbon, volatiles), chemicals (volatiles, rare earths),
    circuits (rare earths, silicates), fibres (carbon, silicates), resonators (metals,
    rare earths), essences (silicates, volatiles) *(deposit round: resonators and
    essences were made from exotics)*. **Fuel** is refined from Lattice ore alone
    (ECO-11).
  - **Manufactured,** two components each: the eight luxuries, wine (chemicals,
    ceramics), spice (chemicals, polymers), silk (fibres, chemicals), tea (fibres,
    ceramics), perfume (essences, polymers), glassware (ceramics, alloys), crystal
    (resonators, circuits), amber (essences, resonators) *(a mined luxury takes
    nothing, PRD-19)*; and **parts** from three
    (alloys, circuits, polymers).
  - Raws cross over a lot (each reaches about six finished goods), components a little
    (each feeds two or three). The names are placeholders (OPN-35); the counts are a
    first pass for the simulation to adjust.
- **Inputs are hard:** a unit made takes `good.<g>.input` of each input (half a unit for
  most, 0.2 for parts), and a maker with no inputs makes nothing. *Found:* at a whole
  unit of each, with raws worth 4, a luxury took seven units of freight and merchants
  carried luxuries and components but not raws; half units and raws worth 12 keep the
  value per unit carried up.
- **Life support has no chain.** Food, water and oxygen are made from labour alone as
  before (PRD-7): "planets having to balance 3 key resources but no depth of supply chain
  so planets don't starve." Contraband too, on pirate planets (PRD-6).
- **What a worker earns is the margin:** the output's worth less what its inputs cost at
  the planet's own prices, × yield × efficiency (PRD-9). Labour goes where there's a
  margin, not just a price. *(proposed, part 4: built)* **An input running out has no
  price ceiling** for labour's reckoning, as a glut has no floor: workers leave a good they
  have no inputs for and make one they have. *Found:* with the ceiling, a luxury at
  `price.max` looked worth making from an empty store, and a third of the refiners' and
  manufacturers' labour stood waiting, counted as at work.
- **The planet buys its inputs** out of its treasury from traders, like food, and holds a
  reserve of them: `good.<g>.reserve_days` of what its labour would use, and at least
  `prod.sales_share` of what its full labour would. A maker whose inputs run short finds
  them dear, so its margin falls and its labour drifts away until merchants bring more.
  *Found:* held for its labour alone, a dear input pulled labour off, the reserve shrank,
  and the market looked too shallow for a merchant's load: refiners paid twice base for
  raws that sat at their extractors for five years.
- **A maker prices its own stock** against a sales reserve, `good.<g>.reserve_days` ×
  `prod.sales_share` of what it could make with all its labour, for raws, components
  and fuel, which it doesn't consume itself. Its stock piling up beyond that tells its
  labour to leave.
- **A slight shortage at each layer** *(proposed, part 4: built)*. The human: "I want to
  prevent vertical monopolies so probably just having a slight shortage at each layer is
  the easiest solution." With the roles even in people (PRD-17), the chain's yields are cut
  together until each tier makes a little less than the next could use: inputs sit a
  little above base where they're used, every tier's workers are wanted, and no tier has
  a glut for another to corner. A luxury takes 20 worker-days. *Found:* loading the labour
  onto extraction instead left manufacturers in debt, buying dear inputs, and others making
  parts from scratch; cutting only the raws' yield lowered output and idled as many.
- **Yields** *(parts 1 to 3; part 4 cut them to 0.6 and leisure to a quarter)*: at base
  prices a high-efficiency refiner or manufacturer earns about
  `prod.idle_earn` after its inputs, so a glut stops at base; an extractor earns twice
  that, because every tier's carriers take a cut of the price. *Found:* with extraction
  at leisure's pay, raws sat at three quarters of base where they were mined, extractors
  idled, luxuries stayed at `price.max` everywhere and populations shrank. A luxury
  takes 12 worker-days, spread over three planets in about the roles' shares.
- **Final demand:** populations eat luxuries (PRD-4), fleets and defence use parts
  (MIL-4, MIL-5), ships burn fuel (ECO-11). Raws and components are used up as inputs
  (PRD-12).
- Facilities, substitution, fuel cells and pirate facilities wait (PRD-16 and later).

### PRD-17 Planets specialise in a tier `v1` `proposed`

*(proposed, supply-chain round)* "There should be extraction (produces raw materials),
refining (produces components), and manufacturers (produces actual goods). Planets will
specialize in 1 of these 3."

- **Each lawful planet has a role,** dealt at world build: extractor, refiner or
  manufacturer, in the shares `gen.role_extract`, `gen.role_refine`, `gen.role_make`.
  *(proposed, part 4: built)* **The shares are equal, and of people, not planets,** the
  fringe's extractors counted, and every region has all three. The human: "Can we just
  change the balance of each role to equal?" (0.4, 0.3, 0.3 of each region's planets
  before: with the fringe, extractors were about 40% of the people, and mining took 4% of
  the world's labour.) Fringe planets are extractors: their raws, and the deposits found
  there first (PRD-19), are why a distant world is settled at all (WLD-6).
  *(proposed, deposit round)* `gen.role_make` is half the others': with four luxuries
  mined, manufacturers were the poorest role per head, and fewer of them earn the most
  again (manufacturers 94 a head against extractors' 51 and refiners' 55 at two mined;
  83, 61, 60 at four).
- **Its three drawn goods** (PRD-7) come from its role's tier and life support, at least
  one from its tier.
- **Extractors' materials are fixed** with the region: each raw has home regions
  (`gen.home_regions`); deposits are dealt to extractors (PRD-19). Refiners and manufacturers draw near
  evenly; what they make well changes over time (PRD-16).
- A pirate planet keeps its role's raws and components but makes no luxuries (PIR-3).

### PRD-18 Parts from scratch `v1` `proposed`

*(proposed, supply-chain round)* "Ship parts can be made by anyone very inefficiently or a
small number of planets efficiently to a surplus amount that can be traded."

- **A planet that doesn't make parts well can make them from labour alone,** doing every
  step of the chain itself at `prod.eff_floor`: a worker makes `prod.eff_floor` ÷ the
  labour a unit takes through the whole chain at high efficiency. No inputs.
- At base price that earns a worker 0.34 against leisure's 0.5 (a parts unit takes 11.7
  worker-days through the chain), so a planet makes its own parts when they're dear and
  its workers have little better to do, as when it's cut off.
- Specialists (manufacturers with parts among their goods) make them from components and
  sell the surplus.
- *(proposed, supply-chain round part 3)* Every manufacturer makes parts from components,
  at the floor plus its skill (PRD-16), so none makes them from scratch; extractors and
  refiners do.

### PRD-19 Rare luxuries are mined `v1` `proposed`

*(proposed, deposit round)* The human: "the only tradable resource [should] be what is
mined. You can consider this as one step to extract and produce a resource. The rich
worlds of course should be war targets, and liege lords that have them should spend more
resources defending them because they have higher tax revenue. Their higher income should
also afford them better fleets."

- **Some luxuries are mined, not crafted:** `good.<lux>.deposits` above zero makes a
  luxury come only from that many deposits in the world, extracted and finished in one
  step. Defaults: amber, perfume and crystal at 2 deposits each; wine, spice,
  silk and tea are crafted from components as before (PRD-13). *(quitting round: built 2026-12-23)* Glassware is crafted
  again: one mined luxury for each of the three enclaves, and none left over for a lone planet (WLD-24).
- *(pirate fleet round: built 2026-12-23)* **Nothing is brought in:** it's dug up finished. ~~Perfume takes volatiles and
  glassware silicates.~~ Glassware's lode made none for want of silicates. No other planet can make it, at any efficiency:
  a manufacturer can't retool to it (PRD-16), and no planet makes it at the floor.
- **Deposits go to extractors, the fringe first,** one per planet, in its high slot
  (GEN-6): a distant world is worth settling for what only it has (WLD-6).
- **Exotics are gone.** The fringe-only raw that fed resonators and essences sat at the
  price floor where it was mined and at the ceiling where it was used; the deposit takes
  its place as what makes the fringe rich.
- *Found (runs/dep, 3 years × 8 seeds against all crafted):*
  - Deposit worlds are the richest in the world: 82 to 198 a head, against 55 to 82 by
    role. A mined luxury sells near 5× base with one deposit and about 2× with three or
    four.
  - Merchants carry 40% to 300% more luxuries, rising with how many are mined; their
    profit is up 19% to 52%. More mined luxuries and fewer deposits cost people: six
    mined at one deposit each, −26%; four at two, −8% (−6% with fewer manufacturers).
  - Rich worlds are attacked *less*, not more (income against marches, Spearman about
    −0.2). They buy 1.5 to 3× the static defence, hire more commanders and pay more
    tribute: attackers want them and can't afford them. The human: "Rich worlds defend
    themselves well … actual war targets are opportunistic, and this is a sign of the
    simulation working well."
  - Pirate raids fell 25% to 57% and battles 40% to 49% from four mined upward
    (untraced).

- *(pirate fleet round: built 2026-12-23)* **A mined luxury is dear.** The human wants "a rare and expensive but dangerous
  commodity".
  - **It counts as two luxuries** (`good.potency` 2), the human's call: it cheers as much as two kinds held in the same
    amount, on the planet that digs it up as on any other. **Its base price is 60, twice a crafted luxury's.**
  - *(duty round: built 2026-12-23)* **Whoever buys it where it's mined pays a duty** (`econ.mined_duty`, 15%) to that planet's
    treasury. The human: "It will allow them to pay for defensive fleets and keep the resource supply constrained which helps
    keep the price high."
  - **Its base price stays 60.** At 90 and 120, one faction passed 50 planets in five and three worlds of six, and
    ordinary planets earned a tenth to a fifth less.
  - **Its makers ask at least `price.mined_share` (0.35) of what it fetches elsewhere** (PRD-10), since no one else has it.
  - **They make less rather than sell for less:** output falls once `price.mined_days` (10) of all they could make is unsold,
    and stops at twice that.
  - **They keep for themselves only what they'd want at that price;** the rest waits for merchants.
  - *Found:* asking more without holding back drove 60% of a lode's labour to dig what no one bought. Its people used it up
    and paid the levy (ECO-18) on it at the full price until they had no money at all. And asking more isn't
    enough by itself: people spend about the same on a luxury whatever it costs, so at half the price elsewhere a lode earned
    less than at a third.

### PRD-21 Projects `v1` `proposed`

*(market overhaul, stage 3: built)* What a treasury buys at peace. A planet builds **one project at
a time**, in levels:

| Project | A level gives |
|---|---|
| Stations, planetary defences | health and fire (MIL-25) |
| Industry | about 3% productivity *(was 2%)* |
| Public works | more happiness from the same luxuries |
| New capability | 12 points of efficiency *(was 10)* in one good it makes badly, with diminishing returns from 0.2 toward a ceiling of 0.6. Never raw extraction |
| Trading house | one charter at a time (TRD-20) |
| Constabulary *(order round: built)* | 2 points of order (PRD-22) |

- **The governor picks the project; the steward decides how much money goes into it.** A
  new capability is prompted by a raw or refined input that known prices show is abundant
  nearby. *(2026-12-29)* The player orders theirs, and the steward picks when there are none left (CHR-24).
- *(armada round: built)* **Projects are what a treasury is for:** all income after bills and
  upkeep, and the treasury beyond its reserve over `project.drawdown_months`, at war as at
  peace. If most planets reach tier 5 on most projects, another use for the money is needed.
- **Every planet builds a little for free:** a low flat rate of work a day, about six
  months for a first level. Tax money buys more, up to ten times that.
- **The money buys materials,** mostly parts, from the planet's own market, so it goes back
  to the citizens.
- **Each level of an economic project costs about 1.5 times the last,** and more on a bigger planet.
- *(armada round, part 4: built)* **Defences go up in a straight line** from a cheap first level,
  the same on every planet: 30 days of work at the free rate, then 270 more for each level after.
  So a planet with none has some up within a couple of weeks, before the armada covering it leaves
  (MIL-12), and a sixth level costs about what it did.
- *(2026-12-26: built)* **Repairs are projects too,** the human's rule. After a siege that failed, each level of stations or planetary defences
  it destroyed takes one to put back, 60 days of work at the free rate (`project.repair`). An economic project under way is put aside for
  it, and keeps its work.
- **No upkeep,** for now. Trying one for big defences is *(open)*.
- **Capture** destroys unfinished work, halves the levels of its stations and planetary defences, rounded up
  *(hold round; stations were all lost)*, and takes one level off the rest.

*Why:* lower taxes should let a realm grow, and for that money needs something productive
to do.

### PRD-22 Order `v1` `proposed`

*(order round: built 2026-12-23)* The human: "Let's have an Order stat that has a number from 0-1 (or in game shows as a
percent) and is a multiplier on production. we can actually do a lot with this… A ton of other games have this mechanic
and I can see why, it's very useful and intuitive."

Every planet has an **order** from 0 to 1, shown as a percentage. **What it makes is multiplied by it.** It moves slowly
toward a level set by what's happening there, most of the way in about four months.

| Lowers it | Raises it |
|---|---|
| Being captured: it drops at once to 25%, unless it's lower already (FAC-10) | A fleet there: the governor's, its commanders' or an army's |
| Danger: the pirate risk of its sector (PIR-20) | A constabulary, a project (PRD-21) |
| Contraband use (PRD-6) | A leader of its own culture |
| A large faction: each planet it holds past ten, everywhere in it | Strong defences |
| A large population (PRD-2) | |
| An enemy planet near, a little | |
| Weak defences, a little | |
| A production tax above the usual (ECO-18) *(2026-12-29)* | One below it |

- **Low order brings revolt,** which happiness never does (ECO-13). *Why:* unhappiness corrects itself, since unhappy people
  leave and those left want fewer luxuries.
- **Production never falls below a floor,** `civil.floor` of normal (65%), however low order and happiness are together. A
  planet with no gift for life support needs 60% to feed itself, so none starves by it. The human: "we will need a cap on
  production loss to ensure planets don't starve."
- **So conquest costs before it pays.** A new planet makes little, and may revolt, until its order comes back. A fleet kept there
  brings it back sooner, and that's a fleet not fighting elsewhere. Governors count order when they hire commanders.
- *(garrison round: built 2026-12-23)* **A strong enough garrison stops a revolt** (ECO-13), and what's enough grows with the
  population. So a conquest can be held from the first day, and leaving it early is a gamble.
- **And size has a price.** The human: "I think what we need is a way for military strength to not scale as fast as faction
  size."
- **A pirate planet has order too,** without the parts about factions, or the danger, which is its own doing. Its people use a lot
  of contraband.
- `later` **A leader of another culture lowers it,** once culture means more.

*See:* ECO-13, FAC-10, DIP-8.

### PRD-14 Commodities and the catalogue `v1`

Military goods exist at two scales. **Commodities** (guns, turrets, hulls in general) are
trade goods in the full supply chain (`later`). **The catalogue** (the specific blue
laser a player fits) is too specific for the supply chain: markets stock it **by random
chance, weighted by distance from the culture that makes it** (WLD-17). *(proposed,
later)* Weight the chance by local supply of the parent commodity, if catalogues feel
static.

### PRD-15 Specialist worlds `later`

Every culture has one or more planets expert at ships, at guns and at missiles. That's
where its hardware comes from, and they're prizes in war.

### PRD-16 Facilities and investment `later`

*(proposed, supply-chain round: part 3, built)* **Refiners and manufacturers retool.** A refiner or
manufacturer has an efficiency for every good of its tier, summing to a fixed budget.
Efficiency follows labour slowly: a good it keeps making gets better, one it neglects
decays, and the total stays the same. So a planet moves toward what pays over months,
slow enough not to cycle. Extractors don't retool. The rates are tunables of part 3.

*As built (SYS-2):* every good of its tier is made at `prod.eff_floor` plus its skill in
it. The skill budget is what its drawn goods of its tier had above the floor, and moves
`prod.retool_rate` (0.02) of the way a week toward its labour's split, none above high:
about a year to move most of the way. The floor is how a planet starts on a good that
has turned dear, as life support and parts from scratch work (PRD-7, PRD-18).

*(proposed, supply-chain round part 4: built)* **Each is good at several goods.** The
human: "We can also let the other 2 roles specialize in multiple components/goods." Every
refiner and manufacturer has a skill budget of at least `prod.skill_budget` (2.4, three
goods at high), however many of its three drawn goods were life support: first to the
goods of its tier it drew, up to high, then evenly over the tier's others. *Found:* on
the drawn goods alone a manufacturer spread its skill over every luxury and worked at a
third of high.

*(later)* A planet with a suitable resource can build facilities to make a new good when it stays
scarce long enough, and governors can invest to raise efficiency. Native producers stay
better than converted ones. Damped against the cobweb cycle: the price signal must hold
for a while, switching is slow and costly, and a conversion in progress counts against
the signal others see.
