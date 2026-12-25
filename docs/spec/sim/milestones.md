# Milestones (MS)

The build order. Every milestone is built headless with tests, and each lands on a
development-size world (GEN-1). **Nothing is judged until all of them run** (SIM-2): the
runner's metrics exist from MS-2 to catch bugs, not to tune.

### MS-1 Skeleton and toolchain `v1`

CMake core library, runner, doctest with sanitizers, config loading, the event queue and
clock (TIM-1, TIM-2), metrics output, versioned saves, and a minimal godot-cpp binding
(`advance`, a snapshot) loaded by the Godot project to prove the toolchain (ARC-4).

*Done 2026-10-18.* The world has no systems yet: a daily cadence event and the
`debug.pings` scaffolding exercise the queue, the RNG streams and saves. Tests cover
event order, RNG streams, config errors, save round trips and rejection, determinism,
and that splitting an advance changes nothing.

### MS-2 World and economy `v1`

World generation (GEN-1 to GEN-7), population, production, labour, markets and prices,
events, treasuries and operating costs, osmosis (SYS-1 to SYS-6). Planets with no
characters yet: osmosis is the only trade.

*Built 2026-10-18.* World generation makes the map, regions, systems, groups, the
Lattice, hop lanes, what planets make, the seats of power (for fuel prices) and fuel
prices; each planet runs its daily economy, weekly labour shift and monthly costs; world
events and osmosis run daily. The runner writes the map and per-planet, per-good and
world series. Tests cover every generation promise over many seeds at both sizes, the
SYS-1 to SYS-6 formulas, and that money and goods add up over a year (MOD-12).

*Found:* with the starting values the world can't feed itself, so populations shrink
from the first day. A thousand people need 3 units of life support a day; at most they
make `prod.labour_per_capita` × productivity, 3.5 × 0.9 ≈ 3.2, and only if all their
labour is at high efficiency. Prices then climb to `price.max`, happiness falls to 0
and productivity to `pop.p_base`. Planets missing a life-support good live on osmosis
alone. Not tuned here: merchants (MS-3) change the picture, and tuning waits for Phase A
(SIM-2).

### MS-3 Characters, movement, information and trade `v1`

Characters and generation (SYS-18), ship variants, running costs and fuel (SYS-21),
Lattice transit and open-space movement with encounters (TIM-4 to TIM-6), facts and
sharing (SYS-15), independent and faction merchants (SYS-7), missions and careers
(SYS-8), contracts (SYS-9), automated couriers.

*Built 2026-10-18.*
- **What runs:** characters spawn toward `char.target` and generate ship catalogues
  (MOD-1). They move along routes over open space, the Lattice and hop lanes, paying
  fuel and running costs. They observe markets and share facts within their faction.
- **Work:** they trade as independents or salaried faction merchants (all three trip
  shapes), take courier and scout missions, buy ships with their savings, and sell them
  when broke. Automated couriers carry facts down and up the fealty trees.
- **Moved in:** fealty trees (GEN-8) and governors (part of GEN-9) came forward from
  MS-4, because faction merchants, sharing and couriers need them.
- **Moved out:** escorts and sightings move to MS-5, where risk and armies first exist.
- **Speed:** a v1-size world with 2,000 characters runs a year in about 7 s.
- **Found:** merchants move more life support than the planets make (goods change hands
  more than once) but can't fix MS-2's structural shortage: populations still shrink
  under the starting values. With `prod.labour_per_capita` at 7 a world settles at about
  60% of its start. Happiness then flips between 0 and 1 across planets: the happiness,
  productivity and budget loop reinforces itself. Both are for Phase A.

### MS-4 Politics `v1`

Fealty trees and starting factions (GEN-8, GEN-9), relationships and deeds (SYS-10),
tribute, patronage and defection (SYS-11), the governor's budget model (SYS-5), the Trade
Authority and dues (SYS-20).

*Built 2026-10-18.*
- **What runs:**
  - opinions with deeds and fade;
  - tribute with the cascade;
  - the liege's tribute tools;
  - defection to a rival or to independence;
  - the weekly budget over commanders and patronage;
  - commander hiring and stipends;
  - starting commanders sworn to every governor (GEN-9);
  - Authority dues.
- **Not yet:** keep-or-grant and choosing a governor need capture (MS-5).
- **Seen in a peaceful run:**
  - tribute flows up the trees and patronage reaches vassals in the red;
  - loyalty rises with patronage;
  - commanders follow income: hired when governors are rich and let go as populations
    (and incomes) shrink under the starting values;
  - nobody defects: only war deeds push opinion that low.

### MS-5 War `v1`

Diplomacy (SYS-12), combat resolution (SYS-14), escorts, armies, invasions, sieges,
calls for help, relief and capture with keep-or-grant (SYS-13), scouts, planetary
defence and security missions, risk (SYS-19).

*Part 1 built 2026-10-18.*
- **What runs:**
  - diplomacy: the war vote, suing for peace, ceasefire tribute, and what war changes
    (osmosis, faction trade, gates);
  - battles in rounds, with pods;
  - static defence bought through the budget;
  - invasions as a budget option, with muster, siege, calls for help and relief;
  - capture with keep-or-grant and a new governor.
- **Tests caught two bugs:**
  - a merchant re-planning the same doomed trip within one instant;
  - leftover cargo relabelled as a new good.
  A sanitizer run caught a contract ended twice.
- **Seen:**
  - In development worlds, conquest is fast: under the starting values one or two
    factions remain after two to three years, and populations collapse as before.
  - A v1 world keeps five factions after three years, with reliefs breaking about one
    siege in seven.
  - CHK-1 and CHK-6 are for Phase A.
*Part 2 built 2026-10-18.*
- **What runs:**
  - risk per sector, with beliefs;
  - raids at war, engaging in open space, with loot;
  - escorts hired by the expected-loss formula;
  - threat scouting sorties; sightings, warnings and garrisons;
  - security patrols;
  - war and peace travelling as facts (DIP-5).
- **Bug caught:** an optimised ASan run caught an army replanning from mid-flight when a
  garrison's time ran out during a battle.
- **Seen in five development years:** about 800 raids, 6,000 escorts hired, 300 warnings,
  17 garrisons and 27 reliefs.

### MS-6 Piracy and suspicion `v1`

Pirate planets and flips, broke commanders, raiding and loot, pirate missions and
smugglers, the pirate relation, contraband in lawful markets, policing and suspicion
(SYS-16, SYS-17).

*Part 1 built 2026-10-18.*
- **What runs:**
  - pirate planets: flips, contraband production, low costs, no dues, recapture;
  - starting pirate planets with crews;
  - the pirate faction's hostility, and its exclusion from the Lattice;
  - pirate raids, loot sold at home;
  - broke commanders turning pirate;
  - the pirate relation;
  - Authority clearing contracts.
- **Changed while building:**
  - Pirate planets were made known: flips are seen nearby, and a landing shows the whole
    system. Otherwise no broke commander could ever find one.
  - Pirates were given raiding reach (`pirate.range_days` 20); at 6 days of open space
    few havens had a target.
  - An engagement cooldown was added: a raider holding station had re-engaged hundreds
    of times.
  - Invasions wait out the warm-up, like declarations.
- **Seen over five development years:** pirates take hold in some seeds, not others. In
  seed 3 one fringe haven persists, with 14 broke commanders joining it and 50 pirate
  sorties.
*Part 2 built 2026-10-18.*
- **What runs:**
  - pirate missions (smuggling and legal goods), offered on contact to bold independents;
  - contraband sold untaxed to lawful populations, with its productivity cost;
  - suspicion and inspections, with confiscation;
  - policing as a budget option.
- **Seen in seed 3 over five years:** about 400 offers, 67 legal-goods and 15 smuggling
  runs, 4,400 units of contraband reaching lawful populations, and 4 smugglers caught.

### MS-7 Spies `v1`

Spies (INF-13, SYS-17). Last because suspicion already exists for smuggling, so a spy
only adds the role and what it can learn behind enemy lines.

*Built 2026-10-18.*
- **What runs:**
  - spies hired through the budget at war, on secret contracts;
  - rounds to enemy markets with cover trades;
  - sightings of armies forming, which reach home and raise warnings;
  - blown covers, with an attack;
  - EXP-4's switch.
- **Seen in seed 1 over five years:** spies saw about 320 musters, and warnings and
  garrisons rose with them. Hiring churns as budgets move: about 5,300 hires for about
  100 posts, and 680 caught.

### MS-8 Full scale and Phase A `v1`

v1-size worlds, the parallel experiment harness (many worlds across cores), plotting,
and tuning until the checks pass (`checks.md`).

*In progress (2026-10-18).*
- **Built:**
  - the harness (`sim/tools/experiment.py`: seeds and config variants across cores);
  - the checks (`sim/tools/checks.py`, with proposed bands);
  - an HTML report with charts (`sim/tools/report.py`).
  The tools use only the standard library.
- **Bugs caught:**
  - a fealty cycle: a planet that defected to its besieger was captured anyway, so its
    keeper ended up beneath it, and the war vote looped forever;
  - a partly written CSV broke the checks script.
- **Round 1** (v1 size, 8 seeds, 5 years), against the baseline:
  - `prod.labour_per_capita` 3.5 → 8: the world couldn't feed itself;
  - war-vote weights cut (strength 1 → 0.1, targets 0.3 → 0.05, idle 0.2 → 0.1,
    threshold 1 → 1.5): the unbounded strength ratio had every faction declaring on
    every smaller neighbour.

  | | Baseline | Round 1 |
  |---|---|---|
  | Population, end over start | 7% | 116% |
  | Planets changing hands a year | 139% | 26% |
  | War declarations per faction a year | 19 | 2.8 |
  | Pirate flips a year | 12% | 1.6% |
- **Still failing:**
  - money grows about 40% a year (CHK-7);
  - some war is on most of the time (CHK-8);
  - pirates and smugglers are now scarce, because they came from collapse (CHK-10,
    CHK-23, CHK-24);
  - fringe planets grow slower than the network (CHK-11).
- **Coupled:** raising operating costs fixes money growth but sets off flips and wars.
  The next round needs a view on which outcomes are intended.
- **Round 2** (design changes agreed with the human, then tuning; v1 size, 8 seeds, 5
  years):
  - design: war pacing (weariness, the winner's hope, money votes for war), hunger and
    rebellion (pirate or secession), and gate blockades (DIP-3, DIP-4, ECO-13, MIL-17);
  - tuning: `value.aftermath_months` 2 → 8, `defence.per_spend` 0.005 → 0.01,
    `value.blockade_months` 8, `rebel.shortfall` 0.5 and `rebel.days` 90, and the
    conqueror garrisoning its prize (`capture.hold_days` 30);
  - bug caught: in scoring gates, a flag shadowed the army's attack power, so every gate
    looked unwinnable.

  | | Round 1 | Round 2 |
  |---|---|---|
  | Population, end over start | 116% | 95% |
  | Planets changing hands a year | 26% | 22% |
  | Each faction's time at war | n/a | 62% |
  | Median war | 7 days | 71 days |
  | War declarations per faction a year | 2.8 | 2.9 |
  | Blockades per faction a year | n/a | 3.7 |
  | Pirate flips a year | 1.6% | 5.9% |
  | Pirate-planet time on the fringe | 47% | 93% |
  | Pirates, share of characters | 0.6% | 1.6% |
  | Money supply growth a year | 1.39 | 1.34 |
- **Still failing after round 2:**
  - money growth (CHK-7). It's structural: a planet keeps what its own population pays
    for its own goods, about 79% of that spending; operating costs take about 21% and
    the budget spends about 1%, because defence units are fixed amounts (1,000 credits)
    against incomes near 1.4 million a month. Higher operating costs push poor planets
    into failure while rich ones keep piling up;
  - planets changing hands (CHK-6, 22% against at most 20%) and pirate flips (CHK-9,
    5.9% against at most 5%), each passing on a quarter of seeds;
  - fringe growth (CHK-11, 0.40), price dispersion (CHK-14, 0.67), and smuggling, which
    runs in three-year runs but fades to almost nothing over five (CHK-10, CHK-24).
- **Found after round 2:**
  - **A poverty trap in the constants.** Purchasing power is `econ.wage` 40 × P a day per
    thousand, with P from 0.6 (unhappy) to 1.2. Life support at reserve prices costs 30
    (3 goods × 1.0 × 10). At P 0.6 a planet can't feed itself, so it starves and stays
    unhappy: 55% of planet-samples sat at happiness 0 and 33% at 1.
  - **A knife edge:** at full luxury use, daily joy (0.5 × 0.02) equals the drain (0.01).
  - **A luxury glut:** about 90% of planets make one of the three luxuries, and luxury
    prices sit at the floor (0.2 × base) nearly everywhere, fringe included.
  - Under ECO-1, more luxury buying creates money rather than sinking it; luxury trade
    moves money from consumers' treasuries to merchants and producers. The sinks are
    military, fuel and ships.
- **Round 3 plan** (agreed with the human 2026-10-18; spec written, not built), on
  branch `feat/sim-round-3`, in this order:
  1. **Happiness and productivity** (PRD-4, PRD-5, PRD-2, SYS-1): signed H with 0
     neutral, settling toward a target, per-luxury log returns, consumption falling as
     H rises, F(H) and G(H) through tanh with the productivity floor, capture as a drop
     of `capture.happiness_drop`, `gen.start_happiness` 0. Contraband demand's
     `(1 − H)` becomes u of unhappiness (SYS-16). Retire the old `pop.*` and `lux.*`
     keys. Check Planet fields (happiness's meaning changes; the save version bumps).
  2. **Eight luxuries** (PRD-1, PRD-8, GEN-6): six regional (wine, spice, silk, tea,
     perfume, glassware: placeholders) and two fringe (crystal, amber: placeholders).
     `Good` and `kLuxuries` grow; `goods` defaults, the market, osmosis, facts' price
     arrays and the save follow. GEN-6's regional weights and repair rule as written.
     Luxury reserves rise with unhappiness (`happy.want`, SYS-3).
  3. **Rebellion as a weekly chance** (ECO-13, SYS-16): `rebel.scale`, `rebel.power`,
     `rebel.w_debt` replace `rebel.happiness`, `rebel.shortfall`, `rebel.days` and the
     deficit counter's role in failure (Planet.unrest_days goes).
  4. **Garrisoning as a choice** (MIL-12, SYS-13): hold or go home at capture.
  5. **Defence sized to income, and reserves** (MIL-5, SYS-5): `value.security_share`,
     `budget.hoard`; move `dip.reserve_months` and `dip.treasury_cap` to `budget.*`.
     Retune `defence.per_spend`.
  6. **Checks** (`checks.py`): CHK-6 band 0.05 to 0.4 and CHK-6c (the most-traded
     planet's captures a year, at most 2, from `planet.captured` events); CHK-7 as
     second-half growth at most 1.1 and median treasury months levelling off; CHK-12c
     (happiness at the ends at most 20% of planet-days; fringe median below the
     network's, above the floor). The runner may need series for treasury months or F.
  7. **Run round 3** (v1, 8 seeds, 5 years), compare with round 2, tune, report.
- **Round 3, built** (`feat/sim-round-3`): steps 1 to 6 as planned, then tuning on 4 seeds
  over 3 years, then the round 3 run (v1, 8 seeds, 5 years). What the runs found, and
  what changed (DECISIONS):
  - First run: luxuries glutted (made 10 times faster than used, every price at the
    floor), so the network sat near the happiness ceiling and fringe planets starved.
    Fixed by a per-good `good.yield` (regional luxuries 1/6, fringe 1/3) and fringe
    planets weighting life support × 3 (`gen.fringe_ls_mult`).
  - Rich planets overspent on security into debt (a unit's value grew as income
    squared), and debt drove rebellions on happy network planets. Fixed by valuing a
    unit at `value.security_ratio` × its cost × threat × reserves.
  - `rebel.scale` 0.007.

  | Measure | Round 2 | Round 3 |
  |---|---|---|
  | Each faction's time at war | 62% | 64% |
  | Median war | 71 days | 66 days |
  | Planets changing hands a year | 22% | 42% |
  | Most-traded planet's captures a year | 1.9 | 2.3 |
  | Conquests held by their army | all | about 30% |
  | Blockades per faction a year | 3.7 | 1.9 |
  | Pirate flips a year | 5.9% | 6.8% |
  | Secessions a year | 0.8% | 2.0% |
  | Pirate-planet time on the fringe | 93% | 68% |
  | Money growth a year, second half | 1.17 | 1.05 |
  | Median treasury months, end over halfway | 1.12 | 0.93 |
  | Population, end over start | 95% | 126% |
  | Happiness samples near either end | 67% | 5% |
  | Median happiness, network and fringe | (0 to 1 scale) | +0.5 to +0.7; fringe −0.7 to +0.4 by world |
  | Luxury prices, median over base | 0.2 (the floor) | 0.8 to 1.4; fringe 2.4 to 3.6 |
  | Life-support prices, median over base | | 0.24 (near the floor) |
  | Contraband reaching lawful populations a year | 0 | 465 |

  16 of 31 checks pass on every seed (round 2 under the same checks: 17, its happiness
  checks read on its 0-to-1 scale). Newly passing: CHK-8, CHK-12c, CHK-23. Newly
  failing on some seeds: CHK-6 (0.42, band to 0.4), CHK-8b, CHK-12b, CHK-20b.
- **Still failing after round 3:**
  - Life support is overproduced: its prices sit near the floor everywhere, and price
    dispersion (CHK-14, 1.16) comes from that floor against the cap at planets that
    lack a good. Lowering `prod.labour_per_capita` eases it but starves the fringe.
  - The fringe still shrinks against the network over five years (CHK-11, 0.33), and a
    third of pirate-planet time is on the network (CHK-4, 68%): network planets that
    rebel are mostly fresh conquests (the capture shock) or in debt.
  - Flips (CHK-9, 6.8%), the most-traded planet (CHK-6c, 2.3), the price index (CHK-7b,
    1.6, inflation in some worlds), smuggling runs (CHK-24, 0.4).
  - Budgets read gross income (market receipts), not net of imports, so a big
    importer's budget overstates what it can afford (OPN-39).
- **Round 4** (agreed with the human 2026-10-18; built on branch `feat/sim-round-4`):
  the cost of making goods (PRD-7, ECO-5, SYS-2) replaces efficiency as output; slots
  idle when their bid doesn't cover their cost; labour moves by margin (PRD-9); events
  move a slot's cost a tier (SYS-4); CHK-14c. What the runs found, and what changed
  (DECISIONS):
  - With only that and `prod.labour_per_capita` 5, the world fell apart in two years:
    population to 0.54, flips 21% of planets a year. Three causes, fixed in turn:
  - **Debt.** About 40% of gross receipts now go on making goods, but budgets were
    sized on gross and tribute paid on it: 55% to 80% of planets ended in the red, and
    debt drove rebellion. The budget and tribute now read net income (OPN-39, SYS-5);
    war, capture value, credit and rebellion keep gross, because on net the war vote's
    targets term blew up (factions declared 8 to 9 wars a year). Rebellion counts debt
    in months of income (`pirate.flip_debt` 1). `econ.op_per_capita` 250.
  - **Growth.** Stocks rest where the bid meets the cost, 15% to 40% over reserve, so
    almost nothing grew against a whole reserve and nothing replaced war's losses.
    `pop.full_excess` 0.5.
  - **Distribution.** Merchants carried 87% of life support (round 3: 18%, with osmosis
    carrying the glut). In war their trips fell 60% and importers went short.
    `osmosis.rate` 0.2 (0.05 and 0.1 left populations falling over five years).

  | Measure | Round 3 | Round 4 |
  |---|---|---|
  | Each faction's time at war | 64% | 46% |
  | War declarations per faction a year | 3.7 | 3.0 |
  | Median war | 66 days | 49 days |
  | Planets changing hands a year | 42% | 33% |
  | Most-traded planet's captures a year | 2.3 | 2.9 |
  | Conquests held by their army | about 30% | about 40% |
  | Blockades per faction a year | 1.9 | 4.7 |
  | Pirate flips a year | 6.8% | 5.5% |
  | Secessions a year | 2.0% | 0.6% |
  | Pirate-planet time on the fringe | 68% | 96% |
  | Money growth a year, second half | 1.05 | 1.26 |
  | Price index, end over start | 1.6 | 1.23 |
  | Population, end over start | 126% | 94% |
  | Life-support prices, median over base | 0.24 (near the floor) | 0.55 to 0.65 |
  | Luxury prices, median over base | 0.8 to 1.4 | 1.0 to 1.2 |
  | Prices at `price.min` (CHK-14c) | 11% | under 0.01% |
  | Price dispersion (CHK-14) | 1.16 | 0.95 |
  | Merchant profit per trip | 1,510 | 116 |
  | Characters idle | 5% | 23% |
  | Pirates, share of characters | 1.6% | 15% |

  22 of 32 checks pass on every seed (round 3: 16). Newly passing on every seed: CHK-4,
  CHK-7b, CHK-8b, CHK-12, CHK-12b, CHK-14c, CHK-20b. Newly failing: CHK-17b and CHK-23.
- **Still failing after round 4:**
  - **Merchants are squeezed.** With prices resting on costs and osmosis carrying the
    bulk, a trip earns a tenth of what it did; a quarter of characters sit idle
    (CHK-17b) and the broke turn pirate, 15% of characters (CHK-23, band to 10%).
    Lower osmosis didn't fix it (11% to 16% pirates at 0.05 to 0.2) and let
    populations fall. This is the next thing to design: what merchants are for, once
    a glut no longer hands them margins.
  - **Money** grows 1.26 a year in the second half (CHK-7, 25% of seeds pass): debts
    written off when planets flip count as money created (ECO-13), and a few worlds
    create far more than they sink in their last years.
  - **The fringe** still shrinks against the network (CHK-11, 0.29): in some worlds
    its life support costs 2 to 5 × base and it loses most of its people.
  - Price dispersion (CHK-14, 0.95, band to 0.6), war share (CHK-8, 0.46 against 0.5
    to 0.8), flips (CHK-9, 5.5% against 5%), the most-traded planet (CHK-6c, 2.9),
    smuggling runs (CHK-24, 75% of seeds).
- **Where round 4's money goes** (eight seeds, second half, share of money created):
  making goods 45%, operating costs about 24%, the osmosis margin 15%, patronage 7.7%,
  tribute 4.5%, static defence 3.0%, ships bought 0.9%, stipends 0.3%, ship running
  costs and fuel 0.2%. Military spending of every kind is about 4%; raising an army
  moves no money; patronage paid down is 1.3 to 2.7 times tribute paid up; an invasion's
  counted value is on the order of a thousand times its counted cost. War can't drain a
  treasury, so CHK-8's cycle can't happen.
- **Where a run's time goes** (one v1 world, a year, profiled 2026-10-19): character
  decisions are about 60% of it, merchants planning trips most of that; the open-space
  step 18%. One function, `curve_at` (a merchant's believed price curve, with a `pow`
  per call), is 34% on its own and could be computed once per fact; weighing a salary
  plans the best trip twice. Sweeps already use every core, one seed each, so threads
  inside a world wouldn't make them faster; cheaper decisions would. No action yet
  (TIM-8 holds: about 15 seconds a year).

**Now: the roles and war round** *(roles designed 2026-10-22 and built 2026-10-24 as
stage 1; war and fealty money designed 2026-10-19 and built 2026-10-24 as stage 2; tuning
next)*. Governors who sail change who defends, who dies and who
decides, so they're built before any more balancing. Two building stages, then tuning
once, against targets written down first (CHK-26 to CHK-29):

*Stage 1, roles: the model.*
1. **One fitness function** for governors, stewards and commanders (CHR-20, SYS-22),
   replacing the hiring score and the governor score.
2. **Stewards** (FAC-16): appointed, paid, holding the planet's information while the
   governor is away; **one budget, two deciders** (CHR-4, SYS-5).
3. **Governors' own fleets** (MIL-20): seeded governors get ships; at home they defend;
   with a steward they join the armies they commission and answer calls.
4. **Succession** (FAC-17): governor and root deaths.
5. **The mission rules** (MSN-3): deadlines, failure and abandonment as a bad deed, and
   spend tracked per issuer.

Then check the world still runs and that round 4's checks haven't regressed, before
stage 2.

*Stage 1 results (built 2026-10-24; v1 config, 8 seeds, 5 years, against main at 7ec7152
on the same seeds; no tuning yet):*
- **It runs, and every seat stays filled.** 0.4 to 2.8 governors die a year; a vacant
  seat waits 5 days on median (CHK-29), and no run ends with one empty. Successions cost
  no defections within three months (CHK-29b). About 13 of 101 governors are away with
  their fleets at any time. Speed is unchanged (CHK-25).
- **Round 4's checks:** 20 of 32 pass on every seed, against 21 on main. Better: CHK-6
  (captures in band, 62% of seeds to 100%), CHK-8b (75% to 100%), CHK-9 (pirate flips,
  12% to 75%), CHK-17b (idle characters 23% to 16%, 12% to 88% of seeds) and CHK-24.
  Worse, each now failing on one or two seeds: CHK-4 (pirate planets on the fringe, 0.96
  to 0.72 of pirate-planet time), CHK-7c (treasury months, 0.73 to 0.56) and CHK-7b
  (price index, 1.23 to 1.33). Battles a year doubled (510 to 960), as every planet now
  has a governor's fleet to fight for it; deaths per battle fell. Pirates are 14% of
  characters (15%). Merchant profit per trip doubled (116 to 234).
- **The new checks:** CHK-27 passes on 75% of seeds (13% of governors came from trade);
  57% of stewards came from combat work (CHK-27b); 5% of missions fail (CHK-28).
  CHK-28b fails on 75% of seeds: two-thirds of pirate runs fail, nearly all through the
  failure paths they always had (nothing to load, caught on landing), which are only now
  counted. Governors' and roots' missions fail 3% to 4% of the time.
- **For tuning: stewards churn.** About 82 planets have a steward at any time, but 313 are
  appointed and 282 quit a year, so a tenure is about three months: at
  `steward.salary_share` 0.02 of net income, trade beats the salary at the first monthly
  check. Their pay, 8.1 million a year, is nearly twice every commander's stipend
  together (4.5 million), and is the likeliest cause of CHK-7c's lower treasuries.

*Stage 2, war and fealty money (designed 2026-10-19):*
1. **Bounties for kills,** paid by the root (MIL-18), and **spoils of capture** split by
   power × days in the siege (MIL-19).
2. **Fleet loans** in both directions (MIL-3, MIL-11), replacing the automatic call to
   arms; **commanders choose their objectives** as missions (MIL-2, MIL-9), governors
   with fleets among them (MIL-20), behind a config flag so a run with and without shows
   what autonomy alone does.
3. **Tribute relief requests** on fixed need tests (FAC-15), with **patronage narrowed**
   to rebuilding captured planets (FAC-7).
4. **Reputation in stipends** (MIL-2).
5. **Messages go one way** (INF-16): requests carry deadlines and defaults.

Watch: CHK-26's bands, the root's treasury at war (CHK-8), money growth (CHK-7), time
at war, captures, desertions (objectives declined), relief granted and refused,
governors killed and successions (CHK-29), and where governors and stewards came from
(CHK-27). Munitions (MIL-4) and MIL-3's liege paying for a whole campaign wait until
bounties show whether war is still too cheap.

*Stage 2 results (built 2026-10-24; v1 config, 8 seeds, 5 years, against stage 1 on the
same seeds; no tuning yet). EXP-15 is the same build with `objective.choose` off:*
- **It runs, and more checks pass.** 27 of 43 pass on every seed (stage 1: 24; EXP-15:
  26). Of round 4's 32, 22 pass on every seed (stage 1: 20).
  - Newly passing: CHK-7 (money growth 1.18 to 0.95 a year, 38% of seeds to 100%), CHK-7c
    and CHK-8 (time at war 0.48 to 0.66). CHK-6c is at 88% of seeds (from 25%).
  - Worse: CHK-9 (pirate flips 0.038 to 0.086 of planets a year, 75% of seeds to 0%),
    CHK-7b (price index 1.33 to 1.62, 75% to 38%), CHK-23 (pirates 14% to 16% of
    characters) and CHK-11 (the fringe, 0.29 to 0.18).
  - Speed holds: 14 days a second.
- **CHK-26 is nowhere near its bands yet.** These are the targets the tuning pass is for:

  | | Built | Band |
  |---|---|---|
  | Tribute paid up | 11.6% at peace, 11.5% at war | 20% to 30% |
  | Military | 11.7% at peace, 19.9% at war | 10% to 20%, 40% to 60% |
  | Patronage | 2.1% | under 5% |

  Patronage fell from 77 million a year to 7 million, now that it only goes to rebuilding.
  Tribute fell with it, from 53 million to 34 million a year: lieges raise tribute only
  when in the red, and they no longer go into the red paying patronage.
- **Bounties:** 4.7 million owed a year, 3.8 million paid. Roots end owing 4.6 million,
  about 1,500 unpaid tallies a year, each a bad deed.
  - Spoils are 2.2 million a year.
  - Stipends doubled (4.5 to 9.6 million a year), now with reputation in them; the
    split of that rise isn't measured.
  - Military spending of every kind is still well under tribute plus security.
- **Commanders mostly decline.** 4,700 objectives are declined a year, against 520 taken
  and 25 stays at home for defence. Each decline is `deed.objective_declined`, so mean
  loyalty fell from 7.6 to 1.9.
  - Captures fell from 29 a year to 20, and blockades from 3.9 a year per faction to 1.0.
  - Battles rose to 1,400 a year and deaths per battle halved; why isn't measured yet.
  - EXP-15 (everyone joins) has 37 captures, 5.2 blockades per faction, money growth of
    1.3 a year and patronage at 8% (more captured planets to rebuild).
- **Loans:** 320 a year, and 230 requests refused.
  - The fees, 3.9 million a year, are paid even for commanders who then decline, so a
    liege pays to borrow fleets that stay at its planet. With everyone joining (EXP-15)
    there are 75 loans a year and 0.3 million in fees.
  - Relief loans: 28 a year.
- **Tribute relief:** 62 requests a year, 33 granted, 24 refused; about 18 planets are on
  relief at any time.
- **For tuning:**
  - **Tribute:** `fealty.tribute_rate`, and when a liege raises it.
  - **What an objective pays against its risk:** `bounty.share`, `spoils.per_prosperity`
    and `combat.retreat_loss` in the expected loss. With them goes whether a gate's
    objective should be worth anything to a commander.
  - **The loan fee:** charged before anyone chooses. It could be charged only for those
    who join, which would be a rule change.
  - **What roots can afford** in bounties.
  - **Stewards' churn,** from stage 1.

*Tuning pass, part 1 (2026-10-24):* objectives with purses and tribute at 0.25 (DECISIONS).
Two runs, 8 seeds × 5 years:

| | Stage 2 | Purse from 10% to 50% | Purse from 2% to 30% (kept) | Band |
|---|---|---|---|---|
| Tribute, peace and war | 11.6%, 11.5% | 20.4%, 19.0% | 19.3%, 18.2% | 20% to 30% |
| Military, peace and war | 11.7%, 19.9% | 26.7%, 74.8% | 18.1%, 36.7% | 10% to 20%, 40% to 60% |
| Patronage | 2.1% | 3.8% | 6.5% | under 5% |
| Objectives declined, taken, a year | 4,700, 520 | 16, 860 | 40, 1,070 | |
| Purses paid a year | — | 178 million | 49 million | |
| Captures a year | 20 | 17 | 22 | |
| Planets' treasuries at the end, median | 168 million | −575 million | −13 million | |
| Characters' wealth at the end, median | 92 million | 902 million | 273 million | |
| Seeds whose planets end net in debt | 0 of 8 | 7 | 4 | |

- **CHK-26 is close** with the purse from 2% to 30%: tribute is just under 20%, and
  military at war just under 40%.
- **But the war money doesn't leave.**
  - Purses, bounties and spoils move money from treasuries to commanders. Commanders
    have nothing to spend it on beyond ships, and their fleets are capped.
  - Their wealth grows from about 20 million to 270 million, while half the worlds'
    planets end net in debt.
  - In one seed the world's total money goes negative.
  - Planets can promise purses and owe bounties they can't pay: the purse is paid from
    whatever the treasury holds, months after the campaign was funded.
- **CHK-7c's band misses this.** It passes a negative ratio, a median treasury that ends
  in debt.
- *Open, for the human:* a sink on the commanders' side (munitions, MIL-4, held back
  until bounties showed whether war was too cheap), and whether a purse must be held in
  escrow when it's offered, so a planet can't promise what it can't pay.

*Tuning pass, part 2 (2026-10-25): what a fleet costs.* The human's answer: a small
spend for munitions and a larger one for keeping the fleet, since every ship has to be
maintained, crewed and refuelled. Crews aren't tracked person by person: each class has
an average crew, scaled by tier (CHR-9, MIL-4, SYS-21). The purse is held when it's
offered (MIL-2). Targets, written before the run:

- **Upkeep:** a sworn gunship's upkeep is 50% to 70% of its base stipend at every tier,
  so service still pays at peace and the profit is in war. Merchants' upkeep stays about
  where it was.
- **Munitions** after a battle are about a tenth of a month's base stipend.
- **Characters' wealth levels off:** at the end of year 5 it's at most 1.5 times what it
  was at the end of year 2 (tune 2: 2.6 to 3.4 times).
- **No planet promises what it can't pay:** no seed's planets end net in debt, and the
  world's money stays positive on every seed.
- **CHK-26 holds:** no band that passed before fails.
- **A lost fleet is rebuilt (CHR-16):** at most 5% of characters have no ship at the end.
  Tune 2 left about half with none, because a character who lost its last ship could
  never buy another: a bug, fixed in this part.

The first run found the debt wasn't the purses. **Ceasefire tribute** (DIP-2) was paid
by the loser's root alone, at up to 30% of its whole faction's gross monthly income,
whatever its treasury held. In seed 7 it moved 5.6 billion in five years, against 0.4
billion of fealty tribute, and left its payers billions in debt, which then funded the
winners' spending. It's now paid only from what the payer holds, like bounties (SYS-12).
Results, 8 seeds × 5 years:

| | Tune 2 | Part 2 | Part 2, fleets of 8 | Target |
|---|---|---|---|---|
| Characters' wealth, year 5 over year 2, median | 2.9 | 1.39 (2 seeds over 1.5) | 1.37 (1 over) | ≤ 1.5 |
| Characters' wealth at the end, median | 273 million | 96 million | 73 million | |
| Planets in debt at the end, total, worst seed | −3.6 billion | −228 million | | |
| Most indebted planet, worst seed | −2.5 billion | −91 million | | |
| Seeds whose planets end net in debt (CHK-7d) | 4 of 8 | 3 | 3 | 0 |
| Ceasefire tribute paid, unpaid, a year | not measured | 44 million, 234 million | | |
| Upkeep, munitions a year | 6.9 million, 0 | 16.0 million, 1.1 million | 16.8, 1.4 | |
| Purses held, paid, a year | —, 49 million | 81 million, 11 million | 104, 10 | |
| Tribute, peace and war | 19.3%, 18.2% | 20.7%, 21.1% | 21.4%, 20.6% | 20% to 30% |
| Military, peace and war | 18.1%, 36.7% | 13.1%, 22.7% | 15.7%, 22.8% | 10% to 20%, 40% to 60% |
| Patronage | 6.5% | 1.7% | 1.5% | under 5% |
| Planets changing hands a year, share | 0.22 | 0.14 | 0.16 | |
| Characters with no ship at the end | about 1,000 | 974 | 1,054 | ≤ 100 |
| Checks passing on every seed | 26 of 44 | 27 | 26 | |

- **Met:** upkeep and munitions at their sizes; characters' wealth levels off at the
  median; tribute and patronage are in their bands, and military at peace on every seed.
- **Not met:**
  - **Debt is small now but not gone.** About half the planets end slightly below zero
    (median −0.1 million), as in tune 2, so CHK-7c fails. Those are poor planets living
    at zero, an economy question older than this round.
  - **Military at war fell to 23%.** Treasuries can no longer overdraw into war, so wars
    are leaner: fewer captures, fewer blockades.
  - **Ceasefire offers are mostly unpayable:** 234 million a year owed and not paid. How
    they're sized (from the whole faction's gross income, paid by the root alone) is for
    the human.
  - **Shipless characters stay at about 1,000.** Seed 1 saw about 900 rebuilds, but most of the
    rest are ruined: in seed 7 of the first run, 811 of 932 hold under a courier's 8,000 (median 1,650;
    a new character starts with 2,000). They fill the population and stop new characters
    from spawning. What a ruined character does is for the human. Governors who lose
    their fleet never buy another either.
  - **Idle characters rose to 20%** (CHK-17b fails on half the seeds): rebuilt couriers
    with little to do.
- **Fleets of 8** (`fleet.max_ships`) sink a little more into ships but change little
  else, so the cap stays at 4.

*Tuning pass, part 3 (2026-11-24): insurance and the bottom rung.* The human's answer
to the shipless and ruined characters: a ruined character starts over in the cheapest
hull, with bottom-rung work (courier runs, passenger runs, small trades), and a character
at the top falls a peg at a time, not all at once. Insurance is built into a ship's price
(CHR-21): 30% premium, 50% of the price paid out if it's destroyed, the payout free money
(MSN-5). Insurance also lowers what fighting costs, so combat can stay frequent. Passenger
runs (MSN-13) are new free-money work for a character with one tier-1 hull. Governors
rebuy their fleets (MIL-20). Targets, written before the run:

- **Shipless characters at the end:** at most 100 (part 2: 974).
- **Idle characters** under 15% (CHK-17b; part 2: 20%).
- **Characters' wealth levels off:** year 5 over year 2 still at most 1.5.
- **Free money** small against the economy: under 10% of ship spending.
- **Fewer objectives declined** than part 2.
- **CHK-26 holds:** no band that passed on every seed fails.

The first run (shipless 241, idle 24%) turned up two bugs, each exposed by fleets now
being rebuilt:
- **A shipless character at a besieged planet flew off exploring** with no ship. It now
  waits for the siege to end.
- **Sieges never ended** once a governor rebuilt at home: nothing attacked a fleet that
  came home mid-siege, and a weaker one that retreated stayed at home, "ready" again the
  next round. One siege passed 1,150 days, with 650 stranded characters at the planet.
  Now a defender strong enough to stand is fought, and a weaker one can't block the
  capture (SYS-13).

Results, 8 seeds × 5 years:

| | Part 2 | Part 3 | Part 3, 4 passenger runs a planet | Target |
|---|---|---|---|---|
| Characters with no ship at the end, median | 974 | 38 | 34 | ≤ 100 |
| Free hulls given a year | — | 412 | 348 | |
| Characters idle, CHK-17b (seeds passing) | 20.5% (4 of 8) | 20.5% (2) | | < 15% |
| Idle at the end, median | 19.5% | 27.8% | 28.9% | |
| Characters' wealth, year 5 over year 2, median | 1.30 | 1.11 | 1.08 | ≤ 1.5 |
| Insurance paid, premiums, a year | — | 14.6 million, 16.0 million | 13.3, 15.6 | |
| Passenger fares a year (runs) | — | 0.8 million (6,300) | 1.4 million (11,400) | |
| Free money, share of ship spending | 0 | 24% gross; about 0 net of premiums | | < 10% |
| Objectives declined, share | 8.2% | 5.6% | 4.4% | fewer |
| Planets changing hands a year, share | 0.14 | 0.20 | | |
| Battles a year; deaths per battle | 1,910; 0.013 | 1,540; 0.029 | | |
| Tribute, peace and war | 20.7%, 21.1% | 19.6%, 19.1% | | 20% to 30% |
| Military, peace and war | 13.1%, 22.7% | 13.8%, 21.6% | | 10% to 20%, 40% to 60% |
| Seeds whose planets end net in debt (CHK-7d) | 3 of 8 | 1 | | 0 |
| Checks passing on every seed | 27 of 44 | 28 | 28 | |

- **Met:**
  - **Shipless characters fall from 974 to 38.** What's left are mostly stewards, who
    stay at their planet, and characters waiting out a siege.
  - **Wealth levels off;** objectives are declined less; planets in debt fall to one
    seed.
  - **Insurance pays for itself in money terms:** premiums (16.0 million a year) are a
    little more than payouts (14.6 million). The free money is gross; net, it's about
    nothing.
- **Not met:**
  - **Idle characters rose.** The ruined now have ships, but many find nothing worth
    doing. Doubling passenger runs didn't help, so it isn't a shortage of runs. The
    merchant squeeze from round 4 is the likelier cause, for the Authority's board
    (MSN-7).
  - **Tribute slipped just under its band** (19.6%, 19.1% against 20%), and CHK-26c
    fails one seed it passed before. Military at war is still about 22% against 40% to
    60%.
  - **Deaths per battle doubled** (0.013 to 0.029), still well inside CHK-20b. Sieges
    that end are deadlier than sieges that never do.
- **Not built:** a faction's courier work gated on its opinion of the character (the
  human's "courier if good faction relation"); planet-level couriers stay open to anyone.
  The free hull has a Lattice Drive until ships without one exist (TRD-18).
- **Passenger runs stay at 2 a planet;** 4 changed nothing that matters.

*Tuning pass, part 4 (2026-11-25): pirates and bankruptcy.* Breaking down part 3's idle
characters by why they were idle found the cause: at the end, 17% of all characters were
pirates sitting at a haven for 90+ days, in debt. A broke commander rolled its risk
tolerance every day it stayed broke, so nearly every one who knew a pirate planet turned
within weeks; the haven hired it, couldn't afford it at the next budget, and let it go;
and a pirate with no salary had no work it was allowed to take, couldn't afford to move,
and never fought, so it never died. Pirates were 31% of characters by year 5 (CHK-23:
1% to 10%). The human's direction: piracy is terminal and rare enough to be a story arc;
a pirate raids until destroyed, rebuilds in a free fighter and raids again until it dies,
at the ordinary pod death chance, since it loses often; a lucky one can still get rich;
many characters never turn (PIR-4, PIR-16).

Built: the turn weighed once a broke spell, only for the bold (`pirate.turn_min_risk`
0.5, chance `pirate.turn_p` 0.5 × risk); debts written off on renouncing; freelance
raiding; a free tier-1 scout as a pirate's bottom rung, gunships to rebuild with. The
first run fixed the pirates and moved the trap: the broke who no longer turned kept their
last hull and sat in debt, 22% of characters by the end. So, also built: **bankruptcy**
(CHR-16): still in debt with one hull, it's swapped for the bottom rung's and the debt
written off; and the bottom rung looks for work without keeping a reserve. A legal-goods
run taken at the haven with nowhere known to buy the good crashed the dev build once
bottom-rung characters started taking them; it now fails.

Results, 8 seeds × 5 years:

| | Part 3 | Part 4 | Part 4, `pirate.turn_p` 1 | Target |
|---|---|---|---|---|
| Characters idle, CHK-17b (seeds passing) | 20.5% (2 of 8) | 12.2% (8) | 12.4% (8) | ≤ 20% |
| Idle at the end, median | 27.8% | 13.1% | | |
| Trading, mean | 25.7% | 32.8% | | |
| Pirates, CHK-23 (seeds passing) | 15.3% (1 of 8) | 0.9% (2) | 1.1% (5) | 1% to 10% |
| Pirates at the end, median | 618 | 46 | 47 | |
| Turning pirate a year | 122 | 14 | 20 | rare |
| Pirate lifespan after turning, median days | — (3 in 4 never died) | 102 | 94 | |
| Pirate raids a year (freelance) | 142 | 297 (284) | 416 (385) | |
| Bankruptcies a year; debt written off a year | — | 98; 14,000 | 76; 10,000 | |
| Free hulls a year | 412 | 564 | 765 | |
| Battles a year; deaths per battle | 1,540; 0.029 | 1,830; 0.030 | 2,240; 0.028 | |
| Smuggling runs a year (CHK-24) | 12.7 | 5.5 | 13.3 | ≥ 1 |
| Worst issuer's failed share (CHK-28b) | 0.61 | 0.75 | | ≤ 0.5 |
| Checks passing on every seed | 28 of 44 | 30 | 29 | |

- **Met:** idleness passes CHK-17b on every seed for the first time, and trading is up
  by a third. Pirates are a flow: they turn rarely, raid twice as often as all of part
  3's pirates did, and die about three months in. Debt written off is small, about a
  seventh of what new characters bring in.
- **Not met:** pirates sit at the floor of CHK-23. The stock is set by how fast pirates
  die more than by how many turn: doubling `pirate.turn_p` adds a tenth. Whether the band
  or the pirates should move is the human's call.
- **Pirate missions fail more** (CHK-28b, already failing in part 3): more bold
  independents now take pirate runs, and a run that can't be done fails instead of
  pretending to finish. Pirate missions are their own job.
- **Fewer pirates offer fewer smuggling runs** (CHK-24 still passes, CHK-10 halves).

*Tuning pass, part 5 (2026-11-25): ships without a Lattice Drive, and standing.* The
human's direction: a ruined character's free hull follows who it was, standing winning
over a merchant record (CHR-16); a ship without a drive keeps off the Lattice and one
with a drive drifts to it, with no preference rule (TRD-18); and standing is seeded so a
character keeps working for its faction and builds more (REL-5).

Built: every class with and without a drive (no drive: 70% of the price, 125% of the
cargo); routes, trip times and fuel by what the fleet can fly, from a second, open-space
travel table; passenger runs as open-space hops, the only missions a hull without a
drive can take; the free-hull ladder (pirate scout; courier with a drive for the
trusted; small freighter without one for a merchant record; else a shuttle); a shuttle
owner's first purchase is the same hull with a drive. Standing: a new character is born
with 15 in its faction; a planet's job or a passenger run also raises the faction root's
opinion (`deed.faction_job`); courier runs need 10.

What the runs turned up:
- **Standing barely existed.** Measured directly, nearly every character's best opinion
  from any governor in its faction was 0 to 5, so the trusted rung never fired (0 a
  year). Seeding alone didn't hold: 15 fades below 10 in about 13 weeks, during the
  warm-up.
- **A shuttle owner had money but no way up:** its upgrade was a freighter it couldn't
  afford, never the courier it could. Fixed by buying the same hull with a drive first.
- **The passenger supply is the shuttle rung's ceiling:** about 9,300 runs a year, all
  taken.
- **`deed.faction_job` decides whether the loop runs** (4 seeds): at +3, 6% of
  characters clear the courier gate and 0.7% the trusted rung; at +10, 21% and 7.7%,
  and 100 trusted free hulls a year. A slower fade (1% a week) got 18% and 2.6% but moves
  every opinion in the game, so +10 it is.

Results, 8 seeds × 5 years:

| | Part 4 | Part 5 |
|---|---|---|
| Characters idle, CHK-17b (seeds passing) | 12.2% (8 of 8) | 10.9% (8) |
| Clearing the courier gate; the trusted rung, mean | — | 20.8%; 7.3% |
| Free hulls a year: scout, courier with a drive, freighter, shuttle | 564 (no ladder) | 171, 94, 65, 391 |
| Lawful fleets without a drive, end | — | 20% |
| Bankruptcies a year | 98 | 123 |
| Exploring, mean | 11.8% | 19.7% |
| Checks passing on every seed | 30 of 44 | 29 |

- **Met:** the ladder runs, standing is a number that moves, and a trusted character
  climbs back on the Lattice.
- **Not met:** a fifth of lawful fleets end without a drive, and bankruptcies are up a
  quarter: the shuttle rung is crowded and capped by the passenger supply. Scaling
  passenger runs with the shuttles waiting is the next lever, if the human wants it.
- **Exploring is up** because a fleet without a drive is slow in open space, so looking
  for work takes longer. It reads as busy, not idle.
- **CHK-8 fails one seed** (war share), noise-sized; CHK-7d now passes every seed.
- **Not built:** route risk for a fleet without a drive still reads the reference route's
  sectors. Bought ships all have drives; who would buy one without is the rest of
  TRD-18.

*Part 5, then: moving on after a day (TRD-4).* The human: 10% idle isn't terrible, and a
character that finds nothing for a day should go to a nearby planet, which also makes
the world feel alive. Built as TRD-4 already said: within 3 days of travel, busier
planets likelier, so long as the fuel puts it in no debt. A breakdown of who's idle afterwards: of
10.9%, 9.1 points are characters in port for under a day, between jobs; solvent
characters idle a day or more are 0.2%. About 770 moves a year. Idle stays at 11.0%;
checks passing on every seed are 29 of 44 (CHK-8 fails one seed). A first version
required the fuel to be paid from savings, which held every indebted shuttle in port
though its fuel off the Lattice is nothing; it now goes so long as the fuel adds no
debt.

**Bankruptcies swing widely by seed** (48 to 726 a year within one run; 67 to 352 in the
last), but across part 5's runs the median has climbed from part 4's 98 to about 170, 8%
of characters a year. The likeliest cause is the crowded shuttle rung (passenger runs are
its only work and all are taken). Worth its own look. *(Looked at in part 6, below.)*

*Tuning pass, part 6 (2026-11-26): bankruptcy, and errands (MSN-14).* A diagnostic
logged every bankruptcy with what put the character in debt. **The cause, in layers:**

1. **A part 4 rule leaked.** The bottom rung explored without a reserve, so in debt it
   kept exploring across the Lattice on credit: it can't buy cargo in debt, found no
   trade, and explored again. The broke clock ran only for characters docked at the daily
   tick, and these were almost always in transit: at day 180 on seed 6, about 380 lawful
   characters (19%) had been in debt 15 days or more, every one in transit. Debts grew
   for months, into the thousands, and were written off when the ship was finally lost
   and the pod landed (over half of all bankruptcies were characters with no ship).
2. **Under it, too little work for the bottom rung.** Closing the leak alone doubled the
   count: 70% became debts under 100, the same jobless characters going bankrupt every
   ~16 days (bankruptcy leaves them at exactly zero; a day's upkeep puts them back in
   debt).
3. **Traps where a character can't leave:** planets open space doesn't get out of
   (the Lattice the only way, and no fuel money in debt); shuttles without a drive given
   at those planets; lawful characters whose pod landed at a pirate planet; pirate
   scouts without a drive landed at a lawful planet with no open-space route to a pirate
   planet (one sat there for years, bankrupt 117 times, never raiding).

**The human's rule:** after a random 12 to 48 hours with nothing, a bottom-rung
character's planet posts it a free-money errand to a nearby planet (MSN-14), which
mirrors the player's experience: a board is never empty. Built with the fixes: the
bottom rung explores only with money in hand; the broke clock runs at landing too;
errands go by the Lattice (fare covering fuel) or to the nearest reachable lawful
planet where open space doesn't get out, and pirate planets post them for the lawful;
a free hull can always leave (a drive where needed; bankruptcy swaps a driveless hull).
A goods-conservation test's tolerance was relative to the net change; it's now
relative to the goods that flowed (the residual was 5e-8 on 6 million).

| | Part 5 | Part 6 |
|---|---|---|
| Bankruptcies a year (median of 8 seeds) | 171 | 134 |
| Range over seeds, 5 years | 335 to 1,755 | 438 to 1,150 |
| Characters gone bankrupt, a year | — | 65 (3%) |
| Debt written off a year | 81k | 15k |
| Errands a year | — | 2,359 |
| Passenger runs a year (with errands) | 9,079 | 11,293 |
| Idle | 11.0% | 11.9% |
| Pirates, mean (end) | 1.1% (2.0%) | 1.4% (2.8%) |
| Turned pirate a year | 12 | 16 |
| Checks passing on every seed | 29 of 44 | 28 (CHK-23 now passes; CHK-8, 8b, 27 lose one seed each) |

What's left: pirates are about a third of bankruptcies (raiding until destroyed, by
design); spies, governors and stewards in debt the rest.

*Tuning pass, part 7 (2026-11-26): life support on the fringe, and supply orders
(MSN-15).* At wage 40 life support took a median 37% of a Lattice planet's budget and
177% of a fringe planet's. Raising `econ.wage` (80, 120; not yet chosen, the human's
call) brings that to 13% and 47%, but the fringe still shrank. **Why:** the fringe does
make life support (93% of fringe planets make at least one of the three, 47% two or
more) and sits on a surplus of what it makes (a median 0.66 of base), but a good it
doesn't make costs 3.6 times base, 31% of the time at the cap. Of 158 fringe shortages
sampled, 150 had no surplus within osmosis's 3 days. Merchants plan among the 12 nearest
planets they know (TRD-4); no Lattice planet (0 of 252) has a fringe planet among its 12
nearest, so no merchant ever weighed the trip, at any price. **The human's design:** a
short planet sends an order by courier mission to the nearest surplus it has heard of
(untaken, it arrives anyway), and the producer posts the delivery for merchants to weigh
as a trip (MSN-15).

**What the wage is.** `econ.wage` is a population's purchasing power, per thousand a day,
times productivity: created from nothing, the same on every planet, and money only when
spent on goods in stock (life support first, then luxuries, whose buying scales with how
full their stock is). Across the world, populations spent 32 a thousand a day at wage 40
(about two thirds of it) and 34.5 at wage 120 (about a quarter). Tripling the wage added
8% to real spending. It matters only where life support is dear, which is on the poor
fringe. **A confound, fixed:** the starting world sized each planet's income, and from it
the starting commanders, the first credit limit and budgets, as if the whole wage were
spent. At 120 that meant three times the starting military. The starting income is now
what the population would spend with its markets at reserve, within its wage
(`economy::init_state`). At wage 40 nothing changes; the runs below all use it.

One variable at a time: the wage alone, then orders at the planet's full price, then at
half of it (`order.price_share` 0.5, the human's call: "they shouldn't advertise the full
price they will pay at that moment, but reduced significantly. The planet is taking the
risk"). 8 seeds, 5 years, medians.

| | Wage 40 | Wage 120 | + orders, full price | + orders, half price |
|---|---|---|---|---|
| Fringe population, end over start | 0.20 | 0.26 | 0.59 | **0.54** |
| Fringe happiness | −0.44 | 0.11 | 0.23 | 0.23 |
| Fringe life-support share, median (p90) | 177% (510%) | 46% (104%) | 43% (96%) | 41% (113%) |
| Lattice life-support share, median | 37% | 13% | 12% | 13% |
| Fringe treasury, months of costs | −0.23 | 33 | 11 | 30 |
| Fringe growth over the network's (CHK-11) | 0.27 | 0.28 | 0.45 | 0.42 |
| Orders a year (carried, arrived untaken) | — | — | 219 (135, 57) | 192 (96, 65) |
| Deliveries a year (units, price over base) | — | — | 2,746 (1.72M, 4.0) | 1,804 (0.80M, 2.0) |
| Errands a year | 2,359 | 603 | 189 | 276 |
| Checks passing on every seed | 28 of 44 | 27 | 28 | 32 |

- **The wage alone barely moves the fringe** (0.20 to 0.26): planets can buy food now,
  but no one brings the goods they don't make.
- **Orders double what the fringe keeps.** At full price the fringe paid about 4 times
  base a unit and its treasury fell from 33 months of costs to 11; at half price it pays
  about 2 times base, keeps 30 months, and still keeps most of the gain (0.54). Fewer
  units move (merchants take fewer deliveries at the lower price), so it reads as the
  planet getting the goods it needs rather than a windfall for the producers.
- **Couriers carry about half of the orders at half price** (about two thirds at full),
  and errands fall, since the courier legs are paid work for the bottom rung.
- **Checks:** 32 of 44 at half price, against 27 for the wage alone. Several of the
  differences are one seed either way (CHK-4, CHK-6b, CHK-26c, CHK-27); CHK-7c, CHK-8 and
  CHK-8b pass on every seed in all three wage-120 runs. Pirates stay under the CHK-23
  floor at wage 120 (about 0.9% of characters, floor 1%), as at part 6's wage sweep.
- **Still open:** the fringe still halves; the wage is a flat income that doesn't come
  from what a planet makes or sells, and most of it goes unspent; and whether there are
  enough merchants overall (the human's question).

**The money round** *(built, ECO-1, ECO-2, SYS-1).* The population eats from the stock,
and new money is an even grant of 40,000 a planet a day, with a life-support sell floor
of half a reserve. 8 seeds × 5 years against part 7 (`init120-on`):

- **Money in matches part 7's** (4.1M a day against 4.2M), but sinks fall to 3.0M:
  making goods costs less as fewer are made. Treasuries together end at 2.1B, against
  0.3B, and the money supply grows 28% a year (CHK-7).
- **The brake on size works, hard.** World population ends at 0.76 of its start,
  against 1.21. It falls over the first two to three years and then holds steady
  (CHK-12b cv 0.014). The 90th-percentile planet is 1,400 thousand against 2,900, and
  the largest is 2,300 against 7,400. A quarter of the biggest third are in debt; almost
  none of the smallest third are.
- **The small planets' spare money doesn't buy growth.** The smallest third sit on a
  median 480 months of running costs and hold 64% of all money. A planet's bid reads its
  stock against its reserve and never its treasury, and growth comes only from stock
  above reserve. So a rich small planet bids no more than a broke one, and its money
  sits. The balance the design counts on ("small planets will use their excess money to
  buy more food and luxuries and grow") has no channel yet.
- **Trade halves:** merchant profit per trip falls from 184 to 57 (CHK-14b), and goods
  traded halve. An importer's income is now the grant plus its exports, so its credit
  limit (two months of income) is far smaller than its old population spending gave it.
- **Pirates rise** to 1.9% of characters (CHK-23 floor 1%; part 7 0.99%), with battles up
  79%. Pirate planets get the grant too.
- **The floor does nothing measurable:** a run with `price.sell_floor` 0 lands within
  noise of it.

**A rich planet pays more** *(built, PRD-10).* Spare money raises every price a planet
posts (`price.wealth` 0.25, up to `price.wealth_max` 2). Against the grant alone:

- World population ends at 0.85 of its start (0.76), the fringe grows 0.70 as fast as
  the network (0.49), and merchant profit per trip is 80 (57). Prices end 21% higher.
- Small planets still hold a median 350 months of costs, at the 2× ceiling. A small
  planet costs about 40,000 a month to run and gets 40,000 a day.

**The grant sets the size of the world** (with the wealth bid). Population, end over
start: 0.85 at 40,000, 0.47 at 20,000, and 0.14 at 10,000, where the world collapses into
piracy (369 planets turned). A thousand people cost their planet about 23 a day: 14.5
to make what they eat (PRD-7, a sink) and 8 to run (ECO-4). Nothing pays that back now
that people don't buy, so world population settles near (grant × planets − fixed sinks)
/ 23. That gives about 90,000 at 40,000 and 50,000 at 20,000, as run. Geography only
divides the total: size still follows the Lattice, the fringe and big neighbours at
every grant. More output per head doesn't help, since each unit costs the same to make
however many people make it. That fits high-tier slots giving no edge in size.

**Making goods is free in money** *(built, PRD-7).* The unit cost still decides whether
a slot works, but the treasury pays nothing. With the wealth bid, against the grant at
40,000, 20,000 and 10,000:

- **The world grows again at 40,000:** population ends at 1.35 of its start (part 7:
  1.21; the paid cost: 0.85). The 90th-percentile planet is 2,700 thousand and the
  largest 5,600. Merchant profit per trip is back to 149, and pirates are 1.2% of
  characters, just over the CHK-23 floor.
- **The grant still sets the size:** 1.35, 0.89 and 0.43 of start. Total money isn't the
  limit, since money in beats money out at every grant (supply +21% a year). Where it
  sits is the limit. The smallest third hold a median 390 months of costs at 40,000, and
  a fifth to a third of the biggest planets are in debt. Their credit limit, two months
  of an income that is mostly the grant, stops them importing.
- **Why it pools:** a small planet's buying is bounded by its own population, and the
  grant isn't. At 2× the wealth bid is at its ceiling and still can't spend it. Trade
  doesn't return the money either: a planet sells where goods are cheap and buys where
  they're dear, so planets as a whole lose the merchants' margin, which ends in ships and
  fuel.
- **Geography:** size still follows the Lattice (−0.39), the fringe (−0.28) and big
  neighbours (+0.18); treasury still runs the other way. High-tier slots still give no
  edge in size (−0.14).
- **A steeper wealth bid** (`price.wealth` 0.5 up to 4×; 1 up to 5×) barely helps. The
  smallest third's hoard falls from 390 to 350 and 255 months, and world population
  holds at 1.35. Merchants pocket the difference: profit per trip rises from 149 to 222
  and 313, and pirates fall under the CHK-23 floor at the steepest (0.8%). Higher prices
  move money to whoever carries the goods, not into a small planet's growth. The
  defaults stay at 0.25 and 2.

*(Money round, part 4: life support before luxuries.)* The human: "Planets are not
reacting to their internal conditions well enough … hoarding money should not be
acceptable." One variable at a time from the defaults, 8 seeds × 5 years:

| Change | World pop, end/start | Smallest third, months of costs | Biggest third in debt | Growth/yr, small/big |
|---|---|---|---|---|
| Defaults | 1.36 | 390 | 22% | 14% / 14% |
| 3 faction merchants per planet | 1.37 | 396 | 13% | 16% / 15% |
| `happy.g_up` 1 | 2.2 | 169 | 32% | 19% / 31% |
| Life support yield 2 | 1.35 | 396 | 35% | 17% / 18% |
| `prod.labour_per_capita` 10 | 1.37 | 375 | 28% | 15% / 18% |

- **Every planet grows at the same capped rate, whatever its money**, so money buys no
  growth. Only `happy.g_up` (luxuries speed growth) moved the hoard, and it grew the
  world 2.2×.
- **More output makes it worse:** each planet is more self-sufficient, goods are cheaper,
  and big planets earn less from their exports.
- **More faction merchants only relabel** characters: `char.target` caps them, and trips
  and cargo stay where they were. 3,000 characters left the hoard where it was.
- **Osmosis carries about three quarters of all goods** (320,000 a day against
  merchants' 95,000), and its margin is the biggest sink after running costs. Fuel is
  4,000 a day against a grant of 4.1 million.
- **Life support before luxuries** (`econ.luxury_credit` 0) and **merchants seeing a
  market that won't buy** (SYS-7): profit a trip 142 to 453, supply deliveries doubled,
  failed missions 7.9% to 3.7%, the hoard 424 to 350 months, pirates 1.3% to 0.4% of
  characters (under CHK-23). The rule without the second change cut merchants'
  life-support trade by two thirds.
- **Fixed:** a planet turning pirate left its supply deliveries takeable past expiry,
  which could run the clock backwards in release builds; fixing it alone moved little.

*(Money round, part 5: the grant against the economy.)* Per day in the last year: output
at local prices 5.3 million, merchant trade 3.3 million, the grant 4.1 million; sunk,
planets' running costs 1.26 million (22% of output), the osmosis margin 0.57 million,
military, ships and fuel about 1.2 million; about 1 million a day piles up. Most money
runs grant to planet to sink; trade between planets is the side stream, so a big
planet's buying power is mostly the same flat grant.
- **Osmosis splits its margin** (TRD-13): sinks 3.0 to 2.5 million a day, world
  population 1.42 to 1.57, the biggest third in debt 25% to 15%, planets' treasuries 3.0
  to 3.8 billion, the smallest third's hoard 350 to 380 months, fringe growth over the
  network's 0.56 to 0.43 (CHK-11). Next: running costs and the grant cut together.
- *Grant sweep at `op_per_capita` 50:* grants of 5k, 10k and 15k gave world population
  0.93, 1.37 and 1.46, money growing 13% to 19% a year, the smallest third holding 54 to
  600 months, the biggest third in debt 53% to 29%. Scale wasn't the root: a flat grant
  gives every planet the same money however many people it has.

*(Money round, part 6: spending, parts and a grant per head.)* At defaults, military
spending was about 1.26 million a day, half of all sinks: planets' security 709k, ships
bought by characters 442k, fleet running costs 92k, all paid to nobody (ECO-6). Built,
in three steps (8 seeds, 5 years each):

| Run | New / sunk a day | Planets' money | Pop end/start | Small third, months | Military at peace | Flips a year |
|---|---|---|---|---|---|---|
| osmosis-split (part 5) | 4.07M / 2.51M | 3.8B | 1.57 | 380 | 15% | 1.2% |
| drawdown12: the budget spends spare treasury | 4.07M / 3.52M | 2.5B | 1.54 | 266 | 33% | 1.2% |
| parts, security at base price | 4.02M / 1.33M | 5.9B | n/a | n/a | n/a | n/a |
| parts2-flat: security at the planet's price | 4.04M / 0.96M | 6.3B | 1.03 | 756 | 44% | 0.6% |
| per head 20, linear crowding 5,000 | 1.39M / 0.70M | 1.8B | 0.74 | 142 | 37% | 4.9% |
| per head 10, squared crowding 8,000 | 0.98M / 0.96M | 0.25B | 0.91 | in the red | 17% | 13% |
| flat 4k + per head 7, crowding 8,000 | 1.09M / 0.92M | 0.46B | 0.96 | 30 | 19% | 6.0% |
| flat 4k + per head 7, crowding off | 1.25M / 1.11M | 0.44B | 1.29 | 20 | 18% | 7.0% |
| **part6: flat 4k + per head 7, crowding 15,000** | 1.21M / 1.08M | 0.46B | 1.11 | 23 | 18% | 6.5% |

- **Parts at base price ran dry:** security asked for 153k parts a day against 44k made,
  every market sat at the ceiling and none were traded. Priced at the planet's own
  price, demand falls as parts get dear, and the market clears near base (median 17 to
  22 against 20) with 16k to 25k a day carried by merchants.
- **Parts pull labour from luxuries.** With the old grant the hoards drove security to
  3.4 million a day; at 3.6 times base, parts paid better per worker than anything,
  luxury output fell from 82k to 30k a day, happiness and productivity followed, and
  population stopped growing. Military goods compete with growth for real labour now.
- **Grant per head alone starved small planets:** their grant barely covered operating
  costs, which have a flat base, so they shrank and got less. A small flat part fixes it.
- **Crowding:** linear at 5,000 wasted a fifth of all life support; squared at 8,000 it
  held the biggest planets near 3,000 thousand, below where several start; at 15,000 it
  costs under 1% of life support and holds the biggest third to 10% a year against 15%
  with none. Doubling parts' yield changed little.
- **At part6:** money no longer piles up (planets' money 0.46 billion against 3.8), the
  hoard is gone (the smallest third 23 months against 380, the biggest 4), big planets
  get the bigger grants, and military spending is in CHK-26's band at peace (18%). Parts
  paid to planets for ships and refills: 234k a day; rushed parts sunk: 11k.
  *Out of band:* pirate flips 6.5% a year (CHK-9, at most 5%), blockades 0.41 a faction
  a year (CHK-6b, at least 0.5); planets changing hands rose from 6% to 19% a year (in
  band). World population 1.11 against 1.57: the economy now spends real labour on war.

*(Production round: every planet can make what it needs.)* The human's idea: every
planet has an efficiency for every good, never zero for life support and parts; labour
follows what pays; growth comes from luxuries (PRD-2, PRD-7, PRD-9). Built in steps,
4 seeds × 5 years each unless marked (life support's traded and made a day, last year):

| Run | Pop end/start | LS made / traded | Food price, median | LS self-supplied | Flips (4 seeds) |
|---|---|---|---|---|---|
| part6 (8 seeds) | 1.11 | 350k / 70k | 7.5 | n/a | 33.5 |
| efficiencies, softmax on bid | 2.06 | 2.79M / 4k | 2.4 | 49% | 9 |
| + idle labour (`prod.idle_earn` 2) | 2.09 | 1.53M / 38k | 2.6 | 46% | 13 |
| + worth without the price floor | 1.94 | 746k / 69k | 2.8 | 47% | 18 |
| + crowding takes from growth, 15,000 | 1.88 | 732k / 73k | 2.8 | 43% | 17.5 |

- **Without idleness** a planet with no luxury to make put its labour into life support
  whatever it fetched: food at 0.24 × base everywhere and life support's trade gone.
- **At the price floor** a specialist's earnings tied with leisure, so half its labour
  stayed and its stock grew without end. Labour reads worth without the floor now.
- **Growth from luxuries alone never stops:** idle labour works luxuries whenever they're
  dear, so supply grows with the population and luxuries per head stay full. With the
  waste of size taken from growth, a well-supplied planet levels off at about
  `pop.crowding`. Over 10 years (4 seeds): world population × start, and the biggest
  planet at the end (it starts near 7,900):

| `pop.crowding` | Year 5 | Year 10 | Last year's growth | Biggest at the end |
|---|---|---|---|---|
| 3,000 | 1.37 | 1.76 | 4.5% | 2,993 |
| 4,000 | 1.50 | 2.05 | 5.4% | 3,949 |
| 5,000 | 1.58 | 2.33 | 6% | 4,867 |
| 8,000, `pop.full_lux` 6 | 1.42 | 2.04 | 6.5% | 5,477 |
| 8,000, `pop.growth_rate` 0.00025 | 1.31 | 1.72 | 5.5% | 6,199 |

- **At defaults (`pop.crowding` 4,000), 8 seeds × 5 years, against part6:** 33 of 44
  checks pass on every seed (31). Pirate flips 6.5% to 2.7% a year (CHK-9 back in band);
  fringe growth over the network's 0.65 to 1.05 (CHK-11 passes); blockades 0.41 to 0.50
  (CHK-6b at its edge); world population 1.11 to 1.51 (CHK-12 allows 1.5; 9% in the last
  year); money created 1.53M a day against 1.46M sunk (1.22M and 1.08M), planets' money
  0.39 billion, the smallest third 24 months. About 41% of life support is eaten where it
  was made; 64k a day is traded (70k). Median labour: 17% on life support, 16% on
  luxuries, 1% on parts, the rest idle. Military spending at peace 14%, at war 31%
  (CHK-26d wants 40% to 60%; it was 34%). Pirates 0.5% of characters (CHK-23 wants 1%;
  0.8%). Game speed 11.5 days a second.
- **Open:** crowding is a ceiling for every planet alike, so the big starting worlds
  shrink to it and the biggest third ends much the same size. A ceiling per planet
  (habitability, say) would keep capitals big; that's a design choice.

*(Pirate round: the fallen turn pirate.)* PIR-17, CHK-14d and CHK-26d's floor. Runs: 4
seeds × 5 years, `runs/pirates/`.

| | Before | Falls (PIR-17) | + attack odds 1 | + attack odds 2 |
|---|---|---|---|---|
| Pirates, share of characters (CHK-23 wants 1%) | 0.60% | 0.68% | 1.44% | 1.58% |
| Ships per pirate | 1.26 | 1.26 | 1.24 | 1.36 |
| Pirates with 2+ ships | 19% | 20% | 15% | 21% |
| Pirate deaths in 5 years | 85 | 90 | 24 | 31 |
| Haven treasury, median | 5.8M | 0.14M | 3.3M | 3.9M |
| Blockades a year per faction (CHK-6b) | 0.86 | 0.65 | 0.88 | 0.45 |

- **Pirates were nearly all single ships because they lose nearly every fight,** not only
  because they turn broke: they attack anyone below neutral whatever the odds. An
  outfitted pirate lost its fleet within 30 to 50 days and was podded about 18 times in
  its life.
- **Falls add about 47 pirates a seed in 5 years;** about 29 reached their haven and were
  outfitted, with 1.8 gunships each. Outfits cost the havens 1.6M a seed and left most
  near zero.
- **Picking prey** (attack odds) keeps pirates alive and havens solvent, but fleets still
  don't grow. Off by default: it softens PIR-16's "pirates lose a lot of fights".

*(Pirate fleets round: a pirate keeps its fleet.)* PIR-18, attack odds still off. Runs: 4
seeds × 5 years, `runs/pirates/refit`, against the falls run above.

| | Falls (PIR-17) | Kept fleets (PIR-18) |
|---|---|---|
| Pirates, share of characters (CHK-23 wants 1%) | 0.68% | 1.18% (passes) |
| Ships per pirate | 1.26 | 2.93 |
| Pirates with 2+ ships | 20% | 77% |
| Days a pirate lives, median | 116 | 320 |
| Times it came back with its fleet, median (max) | 0 | 7.5 (61) |
| Pirate deaths in 5 years | 90 | 38 |
| Haven treasury, median | 0.14M | 3.3M |
| Battles a year | 2,980 | 6,420 |
| Life support traded, share of eaten (CHK-14d) | 9.5% | 8.6% |
| Merchant profit a trip (CHK-14b) | 178 | 209 |

- **Pirates are now fleets and recurring characters.** Bigger fleets win more, so they
  die less often; a quarter of them came back 16 times or more. 37 of 45 checks pass on
  every seed (36 before); CHK-23 is the new one.
- **Trade holds up:** twice the battles cost a little life-support trade, and the profit
  a trip rose (fewer, richer trips). Fewer broke commanders turned (48 a seed, was 80).

*(Wealth round: hoards are prizes.)* MIL-19, MIL-9, MIL-3, PIR-16, PRD-2. Runs: 4 seeds ×
5 years, `runs/rich/`, each row adding to the one before.

| | Kept fleets | + hoards are prizes | + branch campaigns, min win | + rich raid targets | + variety (0.6) |
|---|---|---|---|---|---|
| Richest 10%, share of planet money | 50% | 49% | 49% | 49% | 50% |
| Their gain a year, second half, millions | 41 | 47 | 31 | 27 | 35 |
| Sieges aimed at the richest 10% | 12% | 26% | 0.4% | 0.9% | 0.4% |
| Captures in 5 years | 87 | 84 | 120 | 112 | 127 |
| World population, 5 years | 1.49× | 1.49× | 1.48× | 1.47× | 1.39× |
| Checks passing every seed | 37 | 37 | 36 | 36 | 36 |

- **Why the richest don't fall:** a war is many small campaigns, each one governor's
  commanders (3 to 4 of them) and a few borrowed. A rich planet's walls (MIL-5) grow
  with its money, about 170 combat power at mid-run and 500 by year 5 against 60 to 80
  elsewhere, while a campaign is 30 to 60. Attackers won most battles against its
  commanders, then retreated from the walls on the siege's first day.
- **Prizes alone made it worse:** chance × prize made hopeless sieges look worth it, and
  blockades fell (CHK-6b 0.48). The minimum win chance stops that; branch campaigns
  conquer more, so hoards gain a quarter to a third less, but no faction attacks the
  richest planets.
- **Why a hoard grows:** a budget's spending grows with the log of its money (each unit
  worth less than the last) while income is linear, except walls, which are bought in
  units of its means.
- **Regressions:** CHK-27 (governors from trade) 0.18 to 0.07, since conquerors install
  their commanders; CHK-23 (pirates) about 1%, failing on two seeds.
- **Variety, rewarded and punished** (`runs/variety/`): centred on 5 kinds growth rose to
  ×1.65, since diverse small planets, eating 6 to 8 kinds, carry it; centred on 6.5 it
  was ×1.40, on 7 ×1.32. As defaults: growth ×1.38, the richest tenth's share 45% (was
  50%), their gain 26M a year (was 35M); 36 checks pass every seed; CHK-27 at 0.02 now
  fails every seed.
- **Rare luxuries don't pay their makers:** amber has 4 makers and crystal 7, against
  about 20 for the others, and they sell for 2 to 3 times as much, but the makers sell
  at their own need (amber 17 against 109 elsewhere, crystal 17 against 150), and earn
  no more a head than anyone.
- **Does it cascade?** (`runs/cascade/`, the human: "any character can become a fleet
  commander… an independent planet could become a faction… campaigns or armadas could
  also be started by high ranking lords"):
  - **Politically, yes.** Of 1,776 armies in 4 seeds × 5 years, 72% were raised by
    vassals, 16% by faction roots and 12% by lone independents; lone independents made
    75 of 477 captures, each one making a faction. Vassals declared 8 of 1,278 wars
    (secessions); wars are declared by roots, campaigns by anyone.
  - **Fleets didn't grow with backing:** commanders served a median 3 to 9 weeks, and a
    second tier-1 gunship (30,000) cost about 20 months of a tier-1 stipend (1,500).
    MIL-21 answers it.
  - **Campaigns were blocked by money, not odds:** of the campaigns planned, 92% had
    value over cost and went unfunded because the budget wanted the largest purse in
    hand. With outfitting it was 96%. MIL-9's budgeted purse answers it.
  - **Gaps left:** a commander candidate needs combat power of `scout.min_combat` (1),
    so a merchant with one freighter (0.5) can't be hired; and commander fitness counts
    fleet power, reputation (from missions and escorts), opinion and culture, but no
    record of battles fought or won.
- **The cascade round, as defaults** (outfitting 12 months, purse 0.1, maker floor 0.2,
  maker reserve 0.5), against the variety round's defaults:

  | | Variety round | Cascade round |
  |---|---|---|
  | World money, year 5 | 331M | 110M |
  | Richest tenth's gain a year | 26M | 13M |
  | Richest tenth's share of planet money | 45% | 65% |
  | Captures in 5 years | 122 | 129 |
  | Captures of the richest tenth | 0.5 | 2.5 |
  | World growth, 5 years | ×1.38 | ×1.36 |
  | Luxuries carried by merchants, share of eaten | 0.86 | 1.16 |
  | Static defence | 18,500 | 11,400 |
  | Checks passing every seed | 36 | 32 |

  The richest tenth's share rose because everyone else spends their spare money on
  ships and campaigns. Newly failing on some seeds: CHK-4 (pirate planets on the
  fringe), CHK-7b (price index), CHK-8b (war declarations), CHK-9 (pirate flips),
  CHK-26 (tribute at peace), and CHK-26c (military at peace, 27% against 10–20%: the
  outfitting the round asked for). Newly passing on every seed: CHK-6b and CHK-8;
  CHK-27 (governors from trade) rose from 2% to 7%.
- **The ambition round, part 1: a planet hires for the war it wants** (MIL-22,
  `value.offence_months`), 4 seeds × 5 years against the cascade round's defaults:

  | `value.offence_months` | 0 (off) | 3 | 6 | 12 |
  |---|---|---|---|---|
  | Commanders hired with a war in view, a run | 0 | 3,280 | 1,760 | 900 |
  | Commanders at any time | 237 | | 250 | |
  | Richest tenth's share of planet money | 65% | 63% | 63% | 65% |
  | Richest tenth's gain a year | 13.1M | 9.9M | 10.5M | 11.7M |
  | World money, year 5 | 110M | 88M | 90M | 103M |
  | Captures in 5 years | 129 | 120 | 116 | 114 |
  | Checks passing every seed | 32 | 35 | 35 | |

  6 is the default. Newly passing on every seed: CHK-7b, CHK-8b, CHK-9, CHK-26 and
  CHK-26b; military at peace (CHK-26c) fell from 27% to 25%. Newly failing on some:
  CHK-12d, CHK-26d, and CHK-27 (governors from trade, 7% to 2%).
  - **Finding, corrected:** commanders rose only from about 237 to 250 of 2,000
    characters; war hires mostly churned. This was first written up as a shortage of
    people. A closer look (seed 1, year 3) says otherwise. Seven of the twelve richest
    planets had 78 to 140 candidates within reach, 32 to 54 of them willing, and kept
    2 to 12 commanders: the budget diminished the war's worth per unit (d^k) on top of
    the odds' own levelling off. Five are isolated, with 0 to 6 candidates. Of the
    characters without a post, about 940 were armed and 520 unarmed, and the unarmed
    couldn't be hired at all. The commander path round answers both.

- **The commander path round** (MIL-22 fix, MIL-23, MIL-24, TRD-19), 4 seeds × 5
  years. Each column adds one change to the one before; part 1 (offence 6, MIL-21
  outfitting) is the baseline:

  | | Part 1 | War worth counted once, no outfitting | + bonus and term | + luring | + guards on retainer (defaults) |
  |---|---|---|---|---|---|
  | Commanders at year 5 | 217 | 536 | 571 | 544 | 580 |
  | Hires a run | 7,800 | 14,500 | 8,600 | 9,300 | 9,300 |
  | Signing bonuses paid a run | — | — | 6,100 (252M) | 6,500 | 6,500 (265M) |
  | Lures a run | — | — | — | 1,200 | 1,700 |
  | Guards kept on retainer a run | — | — | — | — | 430 |
  | Per-trip escorts a run | 200,000 | 129,000 | 64,000 | 71,000 | 59,000 |
  | Captures in 5 years | 116 | 190 | 131 | 123 | 122 |
  | Battles a run | 8,500 | 13,700 | 21,700 | 20,100 | 19,100 |
  | Richest tenth's share of planet money | 63% | 57% | 57% | 61% | 61% |
  | Planet money, year 5 | 90M | 253M | 174M | 173M | 171M |
  | Checks passing every seed | 35 | 34 | | | 33 |

  - **Counting the war's worth once is the big lever:** commanders 217 → 536,
    captures 116 → 190.
  - **The signing bonus without a term burned money** (first build, not in the
    table): half of all hires were let go within two weeks, as paying for commanders
    drew down the spare treasury the budget sizes spending on, and each rehire paid a
    new bonus; commanders fell to 330, and to 180 with luring (12,000 lures a run).
    With the term, a rich planet's commanders serve a median 175 to 365 days (14 to 35
    before).
  - **About 900 unarmed characters a run are armed by their bonus** and become
    commanders; about 2,000 different characters are hired in a run, nearly everyone.
  - **Per-trip escorts fell by 70%:** the armed characters who escorted are now
    commanders and guards.
  - **Newly failing on some seeds:** CHK-8 (time at war), CHK-8b, CHK-14d, CHK-26 and
    CHK-26b, each by a little. Military spending at peace (CHK-26c) is 27% against
    10–20%, as before. **Newly passing on every seed:** CHK-4 (pirate planets on the
    fringe) and CHK-12d.
  - A 6-month term instead of 12: 547 commanders, 2,500 lures, captures the same,
    richest tenth's share 55%.

- **The ambition round, part 2: the conquest vote and the leader's overrule** (FAC-18,
  FAC-19), 8 seeds × 5 years, against the same build with `vote.enabled` false:

  | | Vote off | Vote on |
  |---|---|---|
  | Captures | 128 | 138 |
  | Conquests the faction voted on | — | 118 |
  | …given to a lord other than the capturer | — | 32 (about a quarter) |
  | Conquest overrules | — | 0 to 1 |
  | War vetoes / wars forced by the leader | — | 32 / 10 |
  | Lords' weeks resenting the peace | — | 1,000 |
  | Wars declared | 312 | 514 |
  | Defections | 31 | 42 |
  | Factions at the end | 16 | 22 |
  | Biggest faction's share of planets, most seen | 28% | 31% |
  | Checks passing every seed | 29 | 29 |

  - **The vote, not the overrule or the resentment, splits factions:** with the
    overrule off and the weekly resentment at 0, defections and wars rose about as
    much (4 seeds each). Why isn't yet known.
  - **More factions mean more wars;** declarations a year per faction (CHK-8b) were
    already above the band (5.4 against 2 to 5) and are now 6.2. Time at war is about
    the same.
  - `vote.overrule_cost` 1 forced 68 wars and vetoed 82 a run, and left 28 factions; 3
    is the default.

- **The court round (next, not built):** who gets rich, and what they spend it on.
  Built together and then tested together, at the human's request:
  - **Money:** a governor's and a steward's own shares of income (FAC-21); the budget's
    reserve, and a root holding back the bounty bill it expects (SYS-5, MIL-18); short
    paydays shared out, with grudges scaled to the shortfall (MIL-18); the vassal with
    the biggest branch as heir (FAC-17).
  - **The court:** stewards vote (FAC-18, DIP-4); gifts and rumours (REL-13, REL-14),
    sent by stewards after a seat (REL-15).
  - **Spies** (SYS-17, MSN-11, INF-14): spy missions paid from the steward's purse
    replace salaried spies, and stealth against detection, counted per trip, replaces
    the per-faction meter for spies and smugglers alike. The human: "reaching
    stability with incomplete mechanics is only a tiny bit helpful… some will
    necessarily throw things off like having more competing priorities for money for
    stewards. So we need to implement the full set of spy mechanics." EXP-4 is no
    longer run first. After the first run (C1: 2,300 enemy landings a run against
    81,000), spying is paid from a monthly allowance at war, set before court spending
    (SYS-17).
  - **Why:** splitting traced to unpaid bounties. With the unpaid-bounty grudge off,
    defections fell from 25 to 1.5 a run. Leaders were broke in 29% of months
    (factions of 10+ planets) and ranked in the middle of all characters by wealth,
    while stewards were the richest class.
  - **What to measure:** leaders and their seats richest, and lords directly under the
    leader next; broke months; defections and factions at the end; gifts and rumours
    a year, how many get traced, and how many stewards become governors; spy jobs a
    year and how many fail, confiscations against the round before.

- **The reserve round (built, 2026-12-06):** a reserve of `budget.reserve_months` (4)
  months of net income and spending in tiers (SYS-5). R1 against C3, 8 seeds, 5 years:

  | | C3 | R1 |
  |---|---|---|
  | Wars | 684 | 481 |
  | Captures | 125 | 68 |
  | Defections | 55 | 30 |
  | Factions at the end | 17.6 | 15.6 |
  | Commanders hired | 6,140 | 2,870 |
  | Money in existence at the end | 80M | 145M |
  | Planets in debt at the end | 42% | 36% |
  | Root treasuries, median months of net income | 0.79 | 0.99 |
  | Roots of 10+ planets | 0.22 | 0.02 |
  | Vassals | 0.00 | 0.05 |

  - **The reserve doesn't fill:** running costs, now measured (`world.planet_costs`), take
    77% of planets' net income; shares take 8% and ceasefire tribute 10%, which leaves
    about 5%. Most planets sit below the reserve, so they don't grow, and spend from
    savings only under threat. More surplus is the economy round's job.

- **The supply-chain round, part 1 (built, 2026-12-06):** raws, components and roles
  (PRD-13, PRD-17, PRD-18, SYS-2, SYS-3, GEN-6). P1 against R1, 8 seeds, 5 years, a year:

  | | R1 | P1 |
  |---|---|---|
  | Population, ×5 years | 1.41 | 1.15 |
  | Luxuries eaten | 14.0M | 6.5M |
  | Parts used | 9.6M | 4.3M |
  | Merchants' trade profit | 43M | 71M |
  | Ships bought | 116M | 164M |
  | Running costs | 399M | 342M |
  | Captures in 5 years | 68 | 94 |
  | Labour idle | 55% | 44% |
  | Labour on life support | 20% | 26% |

  - **Found and fixed on the way:** merchants hauled chain goods to planets that don't
    buy them (a fact now marks a good with no reserve as refused); osmosis on a tiny
    reserve never finished (trades take at most 200 chunks); a user's inputs held for its
    labour alone made a shallow market no merchant served (now at least
    `prod.sales_share` of its capacity); extraction paid only leisure at base, so raws
    sat below base at their mines and luxuries at `price.max` everywhere (raw yields
    doubled); at a whole unit of each input a luxury took seven units of freight (now
    half units).
  - **Where it stands:** prices propagate down the chain (metals 4 at the mine, 6.5 where
    refined; alloys 20 and 39; luxuries about 50 at their makers against 30 base), the
    money moves to traders and war, and luxuries are scarce. Life support's share of
    labour rose, as luxuries cost more to buy; the chain takes 21% of labour and parts
    9%. Runs take twice as long (28 goods).
  - `world.price_index` and `good.price_cv` now count only markets that hold the good;
    P1's figures above don't use them.

- **The supply-chain round, parts 2 and 3 (built, 2026-12-06):** fuel as a good (ECO-11),
  then refiners and manufacturers retooling (PRD-16). 8 seeds, 5 years, a year:

  | | P1 | F1 (fuel) | T1 (retooling) |
  |---|---|---|---|
  | Population, ×5 years | 1.15 | 1.12 | 1.19 |
  | Luxuries eaten | 6.5M | 6.4M | 6.6M |
  | Parts used | 4.3M | 4.4M | 5.1M |
  | Merchants' trade profit | 71M | 80M | 66M |
  | Ships bought | 164M | 183M | 180M |
  | Fuel paid | 1.17M (sunk) | 0.78M | 0.64M |
  | Captures in 5 years | 94 | 99 | 111 |
  | Labour idle | 44% | 42% | 37% |
  | Labour on luxuries | 8% | 10% | 14% |
  | Merchants' cargo capacity | 1.03M | 0.96M | 0.91M |

  - **Fuel finds its own geography:** at the end of F1 its median price was 3.6 on the
    network and 8.4 on the fringe (base 8), and 5% of planets were dry, which is what
    GEN-7's fixed prices imposed. In T1 30% of fuel money went to the Authority's depot:
    departure points run dry. Fuel is cheap where it's refined (3.5).
  - **Retooling moves:** a manufacturer's median skill moved 53% in five years, and is
    spread over 2.7 goods; refiners' 21%, 84% of their labour on goods they're skilled
    in. 13% of manufacturers' labour is on goods at the floor.
  - **Carrying is the chain's limit:** raws sell at a third of base at the mine and 0.6
    to 1.2 × base where used; components at base where refined and 2 to 3 × where used.
    Luxury labour rose by half while luxuries eaten rose 4%, so manufacturers are short
    of components. The merchant fleet's capacity keeps shrinking.
  - Runs: precomputing which goods use each input made a day 36% faster, with the same
    state hash.

- **The supply-chain round, part 4 (built, 2026-12-07):** equal roles, several goods each,
  a slight shortage at each layer, merchants who fetch (PRD-13, PRD-16, PRD-17, TRD-4). 8
  seeds, 5 years, a year:

  | | T1 | K (yields × 0.7) | L (× 0.6, the default) |
  |---|---|---|---|
  | Labour idle, at the end | 38% | 11% | 10% |
  | Refiners' / manufacturers' output, of what their labour could make | 64% / 56% | 98% / 99% | 98% / 99% |
  | Luxuries eaten | 6.6M | 18.9M | 16.7M |
  | Parts used | 5.1M | 11.8M | 10.0M |
  | Population, ×5 years | 1.19 | 1.63 | 1.61 |
  | Merchants' trade profit | 66M | 95M | 103M |
  | Merchants' cargo capacity | 0.91M | 1.72M | 1.57M |
  | Dearer input where used, × base: refiners / manufacturers | 1.2 / 2.3 | 1.1 / 1.0 | 1.4 / 1.3 |
  | Life support made, of what's eaten, last year | 1.05 | 1.14 | 1.14 |
  | Manufacturers in debt | 37% | 44% | 41% |
  | Captures in 5 years | 111 | 72 | 64 |
  | Checks passing on every seed | 28 of 45 | 24 | 28 |

  - **T1's idle figure was too low:** about four in ten of the workers on components and
    luxuries had no inputs and made nothing.
  - **Equal roles alone made it worse** (4 seeds: luxuries 7.1M to 5.3M, manufacturers at
    25% of what their labour could make). The chain was blocked, not only lopsided: raws at
    0.4 × base at the mine and at the ceiling where used, exotics worst. Four in five of
    the starved makers had the money to buy.
  - **What each step added** (4 seeds, luxuries a year): equal roles 5.3M; fetching and
    labour leaving empty stores 8.1M; every known market weighed 10.3M; `prod.idle_earn` 1
    15.3M; `prod.skill_budget` 2.4 19.6M, with 31% idle and prices at or under base. Then
    yields and leisure were set for a slight shortage.
  - **Rejected:** labour moved from manufacturing onto extraction (60% to 68% of
    manufacturers in debt, parts made from scratch); raws' yield alone cut (less made, as
    many idle).
  - **Still open:** life support made beyond need is idleness by another name, about 5% of
    labour in the last year, while stores grow to 330 days of use. Exotics still sit at
    0.2 × base on the fringe (1.8 where used). Population growth is over CHK-12's 1.5, war
    declarations over CHK-8b's band (6.5 against T1's 4.8), and less life support is
    traded (CHK-14d).
  - **Speed:** weighing every market halved the days a second (CHK-25, in K and L). Picturing
    each market once a decision and skipping powers of 1 made a day 40% shorter, with the
    same state hash.

- **The ambition round, part 3: a strong lord may rebel** (FAC-20, built 2026-12-07), 8
  seeds × 5 years, means:

  | `ambition.rebel_scale` | 0 (off) | 0.0002 (default) | 0.002 |
  |---|---|---|---|
  | Ambition rebellions a run (range) | 0 | 3.3 (1 to 5) | 24 (15 to 35) |
  | Secessions, both causes | 3.3 | 6.9 | 28 |
  | Defections | 37 | 42 | 28 |
  | Wars declared | 735 | 878 | 1,291 |
  | Captures | 67 | 73 | 69 |
  | Factions at the end, lone planets included | 25 | 29 | 40 |
  | Biggest faction's share of planets, most seen (median) | 25% | 27% | 25% |

  - **Rebels usually win their freedom:** of the 17 at the default followed for a year, 12
    were still independent, 4 under another lord and 1 back under its old leader. A
    faction that loses half its power to a rebel can't retake it.
  - **Many come from small factions:** 11 of the 27 (default) left a faction of five
    planets or fewer, where one planet often holds nearly all the power.
  - **Wars rose by a fifth** against no rebellion, further over CHK-8b's band (7.5 against
    2 to 5; 6.5 without). Each rebel is a new neighbour for everyone to vote on.

- **The board round: the Authority's board and bounties on spawned pirates** (MSN-7, MSN-10,
  SYS-23, built 2026-12-08), 8 seeds × 5 years. Bounties are on in both new columns; "before"
  is the ambition round's default. Medians from `checks.py`, means where marked:

  | | Before | Board off (EXP-14) | Board on |
  |---|---|---|---|
  | Checks passing on every seed | 29 of 50 | 29 | 29 |
  | Life support traded, share of eaten (CHK-14d, band 3%) | 1.5% | 1.4% | 4.9% |
  | Merchant profit a trip, the board's fees included (CHK-14b) | 459 | 522 | 327 |
  | Merchant profit a year, mean | 103M | 111M | 89M |
  | Characters between jobs (CHK-17b's old measure) | 8.7% | 8.7% | 9.1% |
  | Price dispersion (CHK-14) | 0.80 | 0.79 | 0.80 |
  | Battles a year, mean (median) | 7,100 (8,150) | 6,800 (7,120) | 5,400 (3,570) |
  | The Authority's clearing contracts a year, mean | 93 | 83 | 110 |
  | Bounties completed a year, mean: roots', the Authority's | – | 61, 1 | 54, 8 |
  | The Authority's treasury, second half, mean | 42,000 | 31,000 | 249,000 |

  - **The board works and about breaks even.** 9,800 loads a year, 5% of goods traded, 0.4%
    failed. It sells for 59.8M what cost 47.7M and pays 11.8M in fees, keeping 5% of the cut it
    means to (CHK-28c; one seed just under zero). A fifth of its sales come late, from depots.
  - **It didn't ease the merchant squeeze,** which it was meant to (MS-8). Merchants made less
    in 7 of 8 seeds, mostly because the board competes with them (the merchant fixes, below).
    The idle row says nothing about work: it counts merchants unloading.
  - **More life support moves,** the one check it clearly helps (6 of 8 seeds in band, from 2).
  - **Fewer battles in 6 of 8 seeds,** nearly all raids. The Authority can pay for more
    patrols, which would explain it, but seeds differ fivefold and that wasn't tested apart.
  - **Rush loads are rare,** 10 a year, none on two seeds.
  - **Most bounties go untaken:** about 60 done of 320 posted a year.
  - **How the quotes got there:** splitting the spread its prices showed lost money before
    fees, and so did a learnt share of that spread. What worked was discounting the sale price
    by learnt slippage, depots for what a planet can't afford yet, merchants seeing the price
    their own trade left, and counting fees owed.
  - **Speed:** the board costs about a tenth (12 days a second against 13, one seed for a year,
    run alone). CHK-25 still fails with or without it.
  - **Seen on the way, for the balancing pass:** a merchant takes a market it saw empty to be
    four loads deep at the top price, and can lose a fortune when others fill it first (SYS-7).

- **The merchant fixes** (SYS-7, SYS-23, CHK-17b, built 2026-12-08). The human, on the board
  round's numbers: "idle time should go down with more missions. Please investigate."
  - **Idle was measured wrongly.** About 80% of "idle" characters were merchants docked for
    `merchant.dock_hours` after a trip, so the figure rose with trade. CHK-17b now counts
    only those with nothing to do.
  - **The profit drop was real, and mostly competition.** In 3-year runs (8 seeds) merchants
    lost 28M a year of their own trade to the board and got 10M back in fees. Safer space
    probably adds to it, by drawing in more merchants; that was too noisy to size.
  - **Two faults found on the way, both fixed:** a depot's unsold goods made merchants think
    the planet wasn't buying; and merchants took prices at face value that were 53 days old
    on average, so 48% of their sales lost money (44% with both fixes, 3-year runs).

  8 seeds × 5 years, means; "before" is the board round above:

  | | Before, board off | Before, board on | Fixed, board off | Fixed, board on |
  |---|---|---|---|---|
  | Merchant profit a year, fees included | 111M | 89M | 118M | 99M |
  | Board fees a year | – | 11.8M | – | 15.3M |
  | Goods traded a year | 63M | 85M | 55M | 67M |
  | Bankruptcies a year | 24 | 14 | 8 | 5 |
  | Characters with nothing to do (CHK-17b) | – | – | 0.50% | 0.47% |
  | Characters trading | 826 | 894 | 943 | 1,001 |
  | Commanders | 416 | 380 | 330 | 294 |
  | Wars declared a year | 153 | 170 | 183 | 190 |
  | Captures a year | 13.1 | 12.7 | 13.5 | 13.7 |
  | Life support traded (CHK-14d, band 3%), seeds passing | 2.5%, 2 | 4.8%, 6 | 2.9%, 4 | 5.6%, 7 |
  | The Authority's margin kept over its cut (CHK-28c), seeds passing | – | 5%, 7 | – | 11%, 8 |

  - **Clear with the board on, before to fixed:** less reselling (goods traded down on 8 of 8
    seeds), fewer commanders (8 of 8) and more characters trading (6 of 8). Bankruptcies fell
    on 6 of 8.
  - **Not clear:** merchant profit, up 9M but on only 5 of 8 seeds.
  - **The board still costs merchants 19M a year,** 16%, on every seed. The 3-year runs had
    said 10M.
  - **Trading draws people from fighting.** Captures didn't change. Wars may have risen
    (6 of 8 seeds with the board on, 7 of 8 with it off), further over CHK-8b's band (7.7 a
    faction a year against 2 to 5; 7.3 before).
  - **Checks:** 29 of 50 pass on every seed, as before. Speed is the same.

- **The economy round** (SYS-7, SYS-8, SYS-21, TRD-18, INF-5, TIM-6; built 2026-12-09 to
  2026-12-11; DECISIONS.md). The goal: characters carry real weight in trade, so raids
  and war against merchants matter. 8 seeds × 3 years, means, against the merchant fixes
  (9e7816b):

  | | Before | After |
  |---|---|---|
  | Checks passing on every seed | 29 of 50 (5-year runs) | 35 of 50 |
  | Osmosis's share of goods moved | 75% | 69% |
  | Goods carried by merchants a year | 55M | 78M |
  | Life support carried by merchants | 7.3M | 23.9M |
  | Luxuries carried by merchants | 12.6M | 9.2M |
  | Merchant profit a year | 100M | 120M |
  | Planet treasuries, mean | 81M | 104M |
  | Wars a year | 151 | 108 |
  | Bankruptcies a year | 4 | 14 |
  | Escort jobs | 47,000 | 22,000 |
  | Pirate raids a year | 285 | 418 |
  | Fleets without a drive | 63 | 673 |

  - **Haulers took over short bulk trade** and lost the Lattice's luxury runs. Judging by the
    next trip alone, nearly every merchant bought one and many went bankrupt; weighing by
    the markets around fixed most of that, but bankruptcies are still triple, untraced.
  - **Forgetting** kept plans to the 26 markets they looked at in year one, not 91 by year
    three, and changed trade little.
  - **Speed:** the hourly step, O3 with LTO and the path cache took a 3-year run from 214 s
    to 175 s (16 at once); CHK-25 passes at 7 days a second. The step moved economy counts
    within ±3% and military ones within seed noise.
  - **Still open:** the money supply grows a third a year (CHK-7), into characters' wealth;
    a third of planet-good prices sit at the floor (CHK-14c); wars over CHK-8b's band;
    blockades rare (CHK-6b); merchants hardly carry the supply chain's raws and components;
    and whether merchants matter at 69% osmosis, which the protection, piracy and raid
    tests decide next.

**Later rounds from the roles design,** one area each:
- ~~The Authority's board (MSN-7)~~: built in the board round, above.
- ~~Spies~~: moved into the court round. EXP-4 still decides whether they earn their
  place.
- ~~Spawned bounties (MSN-6, MSN-10)~~: built in the board round, above.
- ~~Delivery top-ups (MSN-8)~~: replaced by supply orders (MSN-15, part 7).

**Discussed, not decided: the economy after this round.** Starvation and merchants'
margins point at the same causes. In round 4 a full ration of life support would take
about a third of the median planet's budget (US households spend about a tenth on food),
and the poorest tenth would need 2 to 3 times their whole budget, so they starve on
price, not on stock; about 38% of purchasing power goes unspent, because luxury buying
is capped by how full the market is; and growth eats every surplus. Levers discussed,
for a later round with its own targets: life support cheap enough to be 10% to 15% of the
budget; a price curve steep only below the reserve; growth that follows happiness up to
a capacity per planet instead of food surplus; luxuries bought from whatever budget is
left. Governors capping population was discussed and set aside as not market driven.

### MS-8b The market overhaul `v1` `proposed`

Built in stages; 1 to 4 are built, and judged together (stage 5 separately):

1. **Money:** ECO-1, ECO-17 to ECO-19, PRD-20, merchants that meet a market short of cash.
2. **Piracy:** the contraband habit (PRD-6) and the governor's choice (ECO-13, PIR-19).
3. **Projects:** PRD-21, MIL-25, starting levels.
4. **Movement:** MSN-16, TRD-20.
5. **Politics and war:** FAC-22, ECO-20, DIP-3, MIL-26, MIL-27.

**The price round** *(steps 1 and 2 built, 3 next; before stage 5)* rewrites stage 1's core: ECO-1, ECO-4, ECO-17,
ECO-18, PRD-10, PRD-20. In steps, each working before the next:

1. **One planet:** the town example (a price that follows supply, then returns to the labour cost).
2. **Two planets:** trade narrows price gaps, and a planet that overbuys sees its prices fall.
3. **The galaxy:** merchants, projects, piracy and war retuned.

*Steps 1 and 2, as built* (`sim/tests/test_prices.cpp`): half, once and twice a normal supply
of luxuries sell at 1.8, 1 and 0.55 of base. A luxury that runs short draws labour and comes
back to its old price. Half the money, half the price. Two planets with a gap in wine trade
until it no longer covers the spread and tax, and the buyer's prices end lower.

*First look at the galaxy (one v1 world, a year; not yet the 8-seed comparison):* citizens'
money falls from 183M to 112M while characters' rises from 4M to 63M. The biggest capitals run
out of money altogether.

- **Crowding ruined the big capitals** (PRD-2): at 4,000 a planet of 12.6M needed 3.3 times its
  own labour to feed itself. It now costs happiness instead. In nine 2-year worlds no planet
  goes short of food at the end of either year.
- **Most characters aren't hoarding.** They start with almost no money and save for the next
  ship. In three 5-year worlds citizens' money falls by about 40% until year 2 or 3, then
  recovers (to 80%, 85% and 70% of the start), while fleets grow from about 28M to 460M to 620M.
- **Open: the top of the ladder is too low** (CHR-16, MIL-20). Four tier-3 ships is all anyone
  can own (`fleet.max_ships`). By year 5, 150 to 450 of 2,000 characters have that, 29 to 41 of
  100 governors among them, and only their savings keep growing. A governor's own money can't
  go into an invasion; only the treasury's does.

Done when the peace sweep (wars off, rates frozen) shows the capital's take peaking at a
tax below the ceiling, and the 20 to 30 defections tribute causes there with its opinion
deeds at 0 are explained.

### MS-8c Armadas `v1` `proposed`

*Built (MIL-28, MIL-26); not yet the 8-seed comparison.* Three v1 worlds:

| Years 1 to 5 | seed 1 | seed 2 | seed 3 |
|---|---|---|---|
| Planets captured | 4, 108, 205, 193, 180 | 0, 8, 149, 266, 215 | 18, 118, 267, 321, 311 |
| Armadas raised by governors | 28, 140, 136, 118, 119 | 3, 25, 142, 234, 344 | 41, 152, 194, 252, 268 |
| By everyone else | 40, 418, 670, 456, 417 | 1, 31, 535, 633, 506 | 56, 339, 702, 549, 447 |
| Population, millions | 160, 177, 189, 201, 215 | 118, 135, 144, 152, 162 | 167, 182, 185, 186, 195 |
| Governors' own money, median, thousands | 81, 114, 178, 145, 150 | 89, 75, 88, 96, 117 | 69, 81, 132, 201, 230 |
| Planets with four projects at tier 5 | 0, 0, 1, 1, 1 | 0, 0, 2, 3, 3 | 0, 0, 0, 2, 1 |

- **Governors can afford armadas** at a 15% share, and 64 to 87 of 100 have a steward and can sail.
- **Projects take the treasury,** 46M to 119M a year, and aren't running out.
- **Straight in is chosen about 60 times as often as the gate first.** Neither always wins
  (`tests/test_armadas.cpp`).
- **War levels off around year 3 or 4, on a few planets.** Over the second and third years of six
  worlds, 83 to 93 of 100 planets never fell, and a handful fell 10 to 35 times each. Before
  armadas, 43 to 67 planets fell a year.
- **Rallies rarely set out:** about one call in 17. Six days to gather instead of three made no
  clear difference.

*Part 2: built (MIL-28, MIL-12, PRD-21).* Armadas stay together after a capture; industry gives 3% a
level and a new capability 12 points. Three v1 worlds from the same saves at day 540, 300 days:

| Prize, after the capture | captures | fell again within 7 days | within 30 |
|---|---|---|---|
| The armada stayed | 125 | 9% | 55% |
| It was paid off | 190 | 32% | 78% |
| It went on to another target | 35 | 31% | 86% |

- **Holding works while it lasts.** It isn't enough yet: over 400 days in four worlds from the start,
  558 planets fell without part 2 and 549 with it, up in two worlds and down in two.
- **The next taker meets no walls:** a median of none, a fleet of about 10 power, and it brings 37 to 71.
- **The biggest armadas (300+ power) already pick richer planets:** 167k a month on average
  against 89k for the rest, and 23% of theirs had fallen in the last month against 75%.
- What the bigger project steps do to the gap between border and heartland needs a longer run.

*Part 3: built (MIL-12).* An armada stays one to four weeks to cover what it took. Eight v1 worlds,
two years each:

| | captures | fell again within 7 days | within 28 | within 60 |
|---|---|---|---|---|
| Part 2: its leader weighs a week at a time | 719 | 23% | 68% | 82% |
| No stay at all | 1,146 | 40% | 80% | 91% |
| Part 3 | 358 | 15% | 59% | 76% |

- **Half the captures, and it's the stay that does it.** Fewer in seven of the eight worlds.
- **The usual stay is 12 days,** 5 to 19 for most: the planets fought over are poor, and one in ten or
  more is cut short of a week by what its leader can pay.
- **Late relief is caught** 17 times in 358 captures.
- **The walls aren't up when it leaves.** Repairs take about three weeks, but only up to the levels
  the planet has, and half have none. For the 39 that got a new level
  before falling again it took 44 days at the median, and only about four planets in ten choose defences first. So most prizes that fall
  again (212 of 260) fall after the armada has gone.

*Part 4: built (PRD-21).* Defence levels cost 30 days of work, then so many more for each level, not 180
and × 1.5. The same eight worlds, two years each:

| | captures | fell again within 28 days | within 60 | first new level, median | economic projects done |
|---|---|---|---|---|---|
| Part 3 | 358 | 59% | 76% | 44 days | 4,186 |
| **30, + 270 a level** (kept) | 217 | 37% | 54% | 11 days | 4,019 |
| 30, + 150 a level | 136 | 28% | 49% | 12 days | 3,637 |

- **A first level is up before the armada leaves** 84 times in 187 captures; it never was before.
- **Nobody runs away with it:** a straight line makes high levels far cheaper than before, but the
  strongest capital went from 16 levels to 17 in two years.
- The gentler line calms war further, at the cost of 13% of the economic projects.

**The galaxy run after part 4:** eight v1 worlds, five years each. Medians of the eight, except where
a row says all together:

| | start | year 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|---|
| Population, millions | 110 | 129 | 150 | 172 | 195 | 214 |
| Price index | 0.86 | 0.70 | 0.76 | 0.76 | 0.77 | 0.72 |
| Money, millions | 173 | 204 | 245 | 297 | 349 | 414 |
| Captures that year, all together | | 45 | 179 | 385 | 449 | 464 |
| Fell again within 28 days | | 22% | 40% | 49% | 53% | 51% |
| Capitals, average | 7.6 | 8.3 | 10.3 | 13.5 | 14.4 | 14.4 |
| Mid lieges, average | 18.4 | 17.0 | 14.9 | 9.5 | 8.8 | 7.8 |
| Planets with no lord and no vassal (pirates included), average | 21.8 | 22.9 | 24.6 | 30.1 | 33.0 | 34.0 |

- **The economy holds.** Growth slows from 17% a year to 10%, prices stay level after the first year,
  and no kind of planet runs out of money. 5 to 20 planets in 100 have four projects at tier 5.
- **The heartland outgrows the border.** Planets that never fell doubled in population (709k to
  1,592k); those that fell 8 times or more shrank (1,041k to 777k).
- **Insurance prints money** (CHR-21). A premium is 30% of a ship's price and a payout 50%, and most ships
  are lost in the end. It paid out 105M to 194M more than it took in per world, over half of all the
  growth in money. Money per head rose 7% to 39%, so ECO-1's grant to citizens stopped in most worlds.
- **Two years flattered part 4.** Captures level off only in year 4, on a few planets: the top five
  take 35% to 79% of a world's captures, and one fell 41 times.
- **Big factions break up.** 383 planets left their lord uncaptured, nearly all for independence.
  In the year before, each had been taxed above the norm 7.9 times and left with an unpaid bounty
  5.7 times, by that lord: capitals at war can't pay for the kills (MIL-18) and raise taxes.

**Insurance at 35%, and why wars take nothing (2026-12-22).** The same eight worlds, five years each:

| | payout 50% | payout 35% | 35%, and `dip.price_empty` 0 (an experiment, not kept) |
|---|---|---|---|
| Premiums against payouts, median world, millions | 387 / 528 | 305 / 302 | 297 / 291 |
| Money at the end, median, millions | 414 | 362 | 358 |
| Population at the end, median, millions | 214 | 229 | 226 |
| Captures, all together | 1,522 | 856 | 944 |
| Of those with a year left to run, held a year | 9% | 12% | 9% |
| Defections | 383 | 332 | 351 |
| Commanders, median, year 2 / end | 181 / 76 | 124 / 69 | 107 / 69 |
| Characters trading, median, end | 832 | 979 | 912 |
| War length, median days | 34 | 34 | 57 |
| Wars that took nothing | 89% | 94% | 92% |

- **Insurance now breaks even** (CHR-21), and there's less war with it.
- **Wars end at the first talk.** At 50%, 92% were settled there, just past `dip.min_war_days`. How empty
  the capital's treasury is (`dip.price_empty`) shortens them: without it a war lasts 57 days, but
  planets are taken and held no more often. So length alone isn't what's missing.
- **Armadas go for wreckage.** At 50%, 81% of sieges were at planets captured in the last 180 days; two
  in three of those captured in the last 30 had no defences at all. 560 of 806 planets never fell.
- **The faction's treasury is its capital's,** one pot with the planet's own. It pays the bounties
  (MIL-18) and the capital's projects. At 35%, the median capital held 62% of its reserve in year 1 and about 20%
  from year 3.

**The faction's treasury (FAC-23, 2026-12-22).** The same eight worlds, five years each. Before is
insurance at 35%, above:

| | Before | Built (tax 15%, bounty 25%) | Tried: `dip.w_treasury` 3 |
|---|---|---|---|
| Bounties paid, of those owed | 78% | 80% | 75% |
| Median faction's treasury, year 1 / year 5, against full | none | 1.05 / 1.18 | 1.09 / 1.23 |
| Faction-samples under a quarter full, year 5 | | 35% | 39% |
| Defections | 332 | 155 | 215 |
| Capitals / mid lieges at the end, average | 13.8 / 8.9 | 11.0 / 12.6 | 12.2 / 9.8 |
| Population at the end, median, millions | 229 | 238 | 234 |
| Captures, all together | 856 | 330 | 454 |
| Of those with a year left to run, held a year | 12% | 19% | 7% |
| Wars / took nothing | 5,375 / 94% | 5,889 / 97% | 13,149 / 99% |
| Characters trading, one day at the end, median | 979 | 644 | 942 |

- **Four worlds each of four settings first:** tax 10% or 15%, bounty 50% or 25%. At 10% and 50% the median
  treasury was empty by year 5 and 56% of bounties were paid.
- **Factions hold together better.** Defections more than halved, and there are more mid lieges.
- **There's less conquest, not more.** *Found (worlds 1 to 4):* in 79% of wars nobody raises an armada at
  all, 68% before. The governors vote for the war, but a war is only fought if someone with a fleet and
  money finds a target worth it, and nothing ties the two together.
- **Money doesn't yet limit how many wars there are.** A vote that weighs it more only makes full
  factions declare more.
- *Open:* what ties a declared war to an armada (next); armadas going for undefended wreckage.

**Declared wars get fought (MIL-28, DIP-3, 2026-12-22).** *Found first,* in factions at war: 44% of armed
fleet strength sat at home, free to fight; 21% was with an army. Of what sat at home, 44% saw every
target as too strong, 29% found none worth the wages, 11% had none in reach and 9% couldn't pay. 28% of
the armadas raised against an enemy were called off by peace. Built: a full turnout and a closed list, half
the wages from the faction, and no talks while an armada is out. Eight worlds, five years:

| | Before | Built |
|---|---|---|
| Captures, all together | 330 | 1,349 |
| Of those with a year left to run, held a year | 19% (49) | 8% (99) |
| Fell again within 28 days | 37% | 63% |
| Wars / took nothing | 5,889 / 97% | 4,860 / 94% |
| Wars ended with an armada raised in them, and their median length in days | 865, 37 | 1,075, 49 |
| Bounties paid, of those owed | 80% | 74% |
| Defections | 155 | 281 |
| Capitals / mid lieges at the end, average | 11.0 / 12.6 | 11.9 / 11.1 |
| Population at the end, median, millions | 238 | 234 |

- **83% of sieges are at planets captured in the last 60 days,** and 58% at planets with no walls standing.
- **A planet with no walls falls in about a day;** one with walls in about nine. Help takes three days just to
  gather (`armada.rally_days`), so for a planet without walls it can't come in time.
- **Leaders don't count an armada covering a planet** (MIL-12): `armies::ready` leaves out anyone with an army.
  47% of sieges were at a covered planet, and 81% of those were beaten off, most within hours.
- **In 81% of sieges the besieged side had an armada of its own out,** in 53% one under way somewhere else.
- *Open then:* walls after a capture, help that can come in time, armadas turning back to defend, and wars
  nobody fights. See below.

**Captured planets hold (MIL-10, MIL-12, MIL-28, DIP-4, 2026-12-22).** The same eight worlds, five years.
"Sieges" is everything but the last two changes: a leader waiting for more to join, and the vote by a lord's
own means.

| | Before | Sieges | All built |
|---|---|---|---|
| Captures, all together | 1,349 | 494 | 510 |
| Different planets taken, summed over the worlds | 137 | 223 | 244 |
| Held 28 days | 37% | 99% | 98% |
| Of those with a year left to run, held a year | 8% (99) | 49% (192) | 57% (234) |
| Sieges / ended in capture | 3,362 / 40% | 657 / 75% | 662 / 77% |
| Strength a besieger lost, median: relieved / won | 59% / 0% | 87% / 10% | 87% / 9% |
| Wars | 5,951 | 7,138 | 3,406 |
| Of those ended, no armada raised in them | 78% | 81% | 70% |
| Defections | 281 | 389 | 308 |
| Bounties paid, of those owed | 74% | 71% | 78% |
| Capitals / mid lieges / leaf vassals / independents at the end, average | 11.9 / 11.1 / 37.4 / 40.4 | 14.8 / 9.8 / 40.0 / 36.3 | 11.9 / 12.0 / 45.9 / 31.0 |
| Characters trading, one day at the end, median | 489 | 675 | 926 |

- **The few border planets that traded back and forth are gone:** fewer captures, over many more planets.
- **Every planet has walls now,** so a siege that ends in capture takes about 11 days.
- **Help is still thin:** 725 calls brought somebody 219 times, 63 relief fleets and returning armadas arrived,
  and 37 armadas turned back. When a siege starts, the besieged side seldom has an armada out: 52 of 231
  sieges in the first two years.
- **Three sieges in four succeed,** because leaders now pick ones they can win. A beaten one is a disaster.
- *Open then:* 70% of wars still see no armada; see below.

**Lords vote only for wars they could win something in (DIP-4, 2026-12-22).** *Found first,* asking every would-be
leader each week what it saw in the enemy (8 worlds, 2 years, 490 wars nobody fought): 62% were a faction of five or
more planets declaring on a single one. The declarer's best-placed leader saw every target as too strong in 37% and
not worth the wages in 32%; in 12% it preferred another enemy, and in 13% money was the trouble. The weakest target
typically had 250 of defence, whole walls. Being twenty times stronger carried the vote by itself. Eight worlds,
five years:

| | Before | Built (bar 1) | Tried: bar 0.5 |
|---|---|---|---|
| Wars | 3,406 | 1,031 | 2,413 |
| Of those ended, no armada raised in them | 70% (1,592) | 20% (136) | 26% (483) |
| Captures, all together | 510 | 531 | 635 |
| Of those with a year left to run, held a year | 57% (234) | 42% (180) | 28% (135) |
| Sieges / ended in capture | 662 / 77% | 812 / 65% | 1,021 / 62% |
| Reliefs and returning armadas that arrived | 69 | 134 | 159 |
| Factions of 2 or more planets, share of the time at war | 62% | 41% | 55% |
| Faction-samples with a treasury under a quarter full | 37% | 22% | 30% |
| Bounties paid, of those owed | 78% | 74% | 68% |
| Defections | 308 | 299 | 419 |
| Capitals / mid lieges / leaf vassals / independents at the end, average | 11.9 / 12.0 / 45.9 / 31.0 | 11.6 / 10.0 / 42.0 / 37.1 | 12.0 / 7.9 / 35.9 / 45.0 |

- **More of the wars are contested,** so more sieges are relieved and fewer prizes last a year.
- *To watch:* CHK-8's band is at war 50 to 80% of the time; this is 41%, though factions of five or more planets are
  at 57%. The knob is `dip.declare_threshold`.

**A few large factions and pirate enclaves (WLD-23, WLD-24, FAC-11, FAC-24, PIR-20, 2026-12-22).** Eight worlds, five years:

| | Before | Built |
|---|---|---|
| Lawful single planets at the end, average | 33 | 2.9, nearly all remote |
| Factions of 2 to 4 / of 5 or more | 8.1 / 3.5 | 0.2 / 4.4 |
| Biggest faction in each world | 11 to 46 | 17, 21, 30, 37, 39, 49, 72, 84 |
| Large factions, share of the time at war | 56% | 67% |
| Large factions, at war with another large one | 28% | 65% |
| Wars declared between large factions | 65 | 213 |
| Typical length of one, in days | 134 | 117 |
| Ended wars with no armada raised in them | 20% | 2 of 135 |
| Captures / held a year | 531 / 42% | 497 / 35% |
| Planets that left their lord / of those, to stand alone | 299 / 293 | 525 / 45 |
| Vassals paying the relief rate or less | 97% | 27% |

- *Found:* the need test for relief (FAC-15) was a fixed 200 per thousand a month from an older economy, where the median
  planet now nets about 50. So 94% of vassals were on or asking for relief for good, and refusals were behind 71% of
  defections. Against the median, defections in the first 18 months fell from 178 to 74. Lords then had less for armadas and
  large factions' time at war fell from 52% to 25%, which the lower bar for a vote more than makes up.
- *Open:* in two worlds of eight one faction ends with most of the map (72 and 84 planets of about 100). About as many
  planets change sides by leaving as by conquest. Smuggling is a tenth of what it was, since enclaves are far from
  their customers.

**Safe passage for smugglers, and the giant's pull (PIR-10, PIR-14, DIP-8, 2026-12-23).** Eight worlds, five years:

| | Old map | Enclaves | Now |
|---|---|---|---|
| Contraband smuggled, a world | 57,000 | 5,600 | 123,000 |
| Smuggling runs finished, a world | 173 | 102 | 394 |
| Runs ended by losing the ship | 58% | 86% | 6% |
| Runs to supply pirate planets, finished, a world | 454 | 175 | 1,295 |

- About 35% of smuggling runs are caught, nine in ten of those on landing, not on the Lattice.
- *Open:* pirate planets make far more contraband than leaves (2.6 million a world, 1.8 million of it still in stock).
  Each offers one run at a time. A finished one already pays several times what ordinary trade does.

| Biggest faction | No pull | `dip.w_giant` 0.3 | 0.6 |
|---|---|---|---|
| Average size at the end, planets | 42 | 39 | 49 |
| Average size over the five years | 31 | 33 | 34 |
| With a giant about: wars declared on it, in all | 41 | 66 | 65 |
| Planets a year it takes / loses in war | 6.2 / 1.5 | 6.1 / 2.2 | 6.6 / 2.5 |

- *Found:* the pull brings the wars but doesn't shrink giants; the differences in size are within the noise. With it, rivals
  raise 57 armadas a year against the giant and it raises 50, but 9% of theirs reach a siege against 19% of its own: an
  armada gathers from one faction only, so rivals at war with the same giant fall short one at a time.
- Over all 40 worlds run, 9 end with a faction of more than 60 planets.

**Merchants who smuggle, and an earlier pull (PIR-21, PRD-6, DIP-8, 2026-12-23).** Eight worlds, five years, `dip.giant_ratio` 1.1
in both:

| Per world | Without | Merchants smuggle |
|---|---|---|
| Contraband smuggled | 129,000 | 4,050,000 |
| Characters who smuggled as merchants / their runs | 0 | 746 / 9,360 |
| Smugglers' profit against all trade's | 10M / 744M | 126M / 829M |
| Caught | 235 | 2,574 |
| Pirates at the end / raids they made | 71 / 2,800 | 192 / 6,400 |
| Median enclave treasury | 3,000 | 261,000 |
| Median ordinary planet's net income a month | 2,610 | 2,150 |
| Its people / productivity | 1,607 / 1.28 | 1,472 / 1.26 |
| Captures, all eight worlds | 457 | 356 |

- About 86 planets a world are sold to; the ten biggest buyers take 61%. One sale in 27 has an escort beside it.
- *Giants:* with the pull from 1.1, none of 24 worlds (0.3, 0.5, and 0.3 with smugglers) ends with a faction above 56
  planets; 9 of the 40 before had one above 60. Not run past five years.
- *Open:* enclaves pile up money. Fewer captures: whether raids or poorer lords are behind it isn't known.

**Pirate fleets, hunts and dear lodes (PIR-22, PIR-23, PRD-19, 2026-12-23).** Eight worlds, five years; "refit" is
`pirate.refit_cost`, the share of a lost ship's price the haven pays to replace it:

| Per world | Before | Built (refit 0) | Refit 0.25 | Refit 1 |
|---|---|---|---|---|
| Risk 0 / 1 / 2 / 3 / 4 sectors from an enclave | 1.40 / 1.30 / 2.04 / 0.47 / 0.18 | 2.28 / 0.86 / 1.77 / 0.38 / 0.13 | 2.41 / 0.69 / 1.38 / 0.37 / 0.17 | 2.42 / 0.74 / 1.61 / 0.38 / 0.15 |
| Pirate raids, freelance among them | 6,413, 5,030 | 4,945, 2,909 | 4,717, 1,700 | 4,822, 1,805 |
| Patrols | 0 | 1,702 | 2,429 | 2,418 |
| Pirates / their ships at the end | 192 / 1,574 | 196 / 1,632 | 175 / 856 | 186 / 946 |
| Hunting parties / fleets caught | 0 / 0 | 84 / 19 | 155 / 20 | 179 / 21 |
| Median enclave treasury | 266,000 | 11,000 | 13,000 | 17,000 |
| Contraband smuggled | 4.05M | 3.49M | 3.37M | 3.37M |
| All trade's profit | 829M | 1,162M | 1,195M | 1,191M |
| Captures, all eight worlds | 356 | 411 | 368 | 488 |

- *Lodes:* the median uncaptured lode nets 7,500 in the first year against an ordinary planet's 1,700, and 3,000 against 1,800 in
  the fifth (before: 4,000 and 3,200). The risk there rises from 0.35 to 3.0 over the same years, and work on the luxury falls
  from 25% of labour to 4%. With a refit price the fifth year holds at 4,200 to 4,800. That the risk causes the fall is likely, not
  shown.
- *Giants:* over 16 worlds the biggest faction averages 35 planets, 37 before; the largest is 54, 65 before.
- *Settled by the human:* havens pay in full, and a mined luxury counts as two (`good.potency` 2). Against refit 1 alone, over eight
  worlds: the uncaptured lodes' fifth year nets 4,600 (4,200) at happiness 0.47 (0.21), the world's people number 237,000 (209,000),
  and 3.40M contraband is smuggled (3.37M). They still fall from 8,900 in the first year.
- *Fear of danger is part of why lodes fade:* with `merchant.loss_rate` 0 the fifth year nets 5,700, work on the luxury is 15% of labour
  (6%) and its price elsewhere 37 (62). Most of the fall is still there, and the biggest faction averages 58 planets (40).
- *Open:* at most about one hunting party in four catches its fleet. The three remote planets a world, mostly rich ones, hold
  a mean treasury of 7.7M with nothing to spend it on.

**Duty, bounties and pods (PRD-19, MIL-5, MIL-18, CHR-15, WLD-24, 2026-12-23).** Six worlds, five years, by the mined luxuries' base price,
all with the duty:

| Per world | Before | 60 (kept) | 90 | 120 |
|---|---|---|---|---|
| Biggest faction, mean and largest | 37, 48 | 34, 47 | 54, 70 | 50, 84 |
| Median uncaptured lode's income, first and fifth year | 8,000, 5,100 | 10,100, 3,100 | 15,000, 5,900 | 18,300, 9,500 |
| Median ordinary planet's income, fifth year | 1,990 | 1,840 | 1,720 | 1,550 |
| Characters who died, of 2,000 | 1,309 | 310 | 301 | 253 |
| Share of bounties paid | 67% | 87% | 92% | 90% |
| Changed sides / captured | 79 / 60 | 60 / 100 | 42 / 73 | 64 / 78 |
| Pirates, end of first / fifth year | 49 / 192 | 57 / 241 | 54 / 232 | 50 / 213 |

- *Switching sides:* 17% of planets beside a rival switch within 300 days, 6% of those in the interior. But on the border too, governors
  who switch have been left 1.8 bounties unpaid in eight months and those who stay 0.05.
- *Lodes fade as pirates multiply:* pirates quadruple in five years, and the luxury gets dearer elsewhere while its makers sell
  less. Lodes far from the people earn less from the start but fade no faster.
- *At 120, with and without the duty:* the fifth year nets 9,500 against 7,500, and the risk there is 2.5 against 4.5.
- *Open:* pirates' numbers never level off, and with fewer dying they grow faster. The remote rich hoard more than before.

**Pirates who give up (PIR-24, PIR-18, PIR-23, WLD-24, 2026-12-23).** Five years. "Before" is the duty round at 60, six worlds; the others
ten worlds each, with the hunts as built and as they were (`hunt.fleet_risk` 1, `fleet_share` 0.1, `reach_days` 10):

| Per world | Before | Built | Built, old hunts |
|---|---|---|---|
| Pirates, end of first / third / fifth year | 57 / 169 / 241 | 28 / 53 / 61 | 29 / 64 / 77 |
| Pirates who gave up | - | 225 | 205 |
| Pirate sorties begun as raids | 5,960 | 1,320 | 1,740 |
| Hunting parties / fleets caught | 125 / 10 | 173 / 22 | 80 / 18 |
| Risk at an enclave / beside a lode, late | 3.1 / 3.1 | 1.1 / 0.5 | 1.3 / 0.9 |
| Median uncaptured lode's income, first and fifth year | 10,900, 3,100 | 9,600, 7,300 | 9,400, 6,800 |
| Median ordinary planet's income, fifth year | 1,380 | 1,990 | 1,730 |
| Remote planets' mean treasury | 9.4M | 35,000 | 54,000 |
| Characters who died, of 2,000 | 310 | 160 | 204 |
| Share of bounties paid | 87% | 86% | 88% |
| Biggest faction, mean and largest | 34, 47 | 51, 86 | 55, 89 |

- *Before this,* a pirate that lost its fleet rebuilt from its own savings 72 times in 100, took the free scout 27, and was given a ship by
  its haven under once. The free scout is what kept them all pirates.
- *About a quarter of those who give up turn pirate again,* some 300 days later.
- *Hunts* mostly find too little: more parties go out for a few more fleets.
- *Open: giants are back.* Seven of the twenty worlds end with a faction of 69 to 89 planets; the largest in the twelve worlds of
  the two sets before was 48. The biggest faction's size goes with its share of the lodes (correlation 0.7 to 0.9), as it did when the
  luxury was priced at 90 and 120, so rich lodes are the likely cause; a giant also conquers lodes, so it isn't shown.
- *Timing:* twenty worlds at once take 498 s, 25 s a world, against 27 s with sixteen and 29 s with twelve. These worlds have fewer battles.

**Strength per planet (DIP-4, 2026-12-23).** Eight worlds, five years. "Before" is seeds 1 to 8 of the round above; the new
runner with `dip.strength_per_planet` off gave the same events over the first 100 days:

| Per world | Before | Per planet (built) | Per planet, `dip.w_strength` 0.3 |
|---|---|---|---|
| Biggest faction at the end, mean and largest | 51, 86 | 52, 77 | 53, 83 |
| Average size over the five years | 31 | 34 | 31 |
| Wars declared on it / by it | 13.9 / 5.5 | 14.2 / 4.8 | 15.8 / 5.9 |
| Wars, in all | 45 | 41 | 46 |
| Planets captured | 88 | 101 | 90 |
| Changed sides | 72 | 63 | 64 |

- *No difference that shows.* At 0.1 being hopelessly outmatched only ever took 0.1 off a vote that needs 0.3; what a lord could take decides it.
- *More enemies don't stop a giant.* Over these three sets and the old-hunts one, a faction of 25 planets or more, by its enemies at once:

| Enemies at once | Share of the time | Planets the enemies hold | Takes a year | Loses a year |
|---|---|---|---|---|
| 1 | 42% | 14 | 9.4 | 1.5 |
| 2 | 29% | 25 | 12.7 | 3.2 |
| 3 or more | 22% | 38 | 12.9 | 6.8 |

- *Its attacks get through and its enemies' don't:* 38 to 45% of its armadas reach a siege, and 18 to 25% of those sent against it.
  Once at a siege both take the planet about seven times in ten. Its armadas set out with 1.4 to 1.6 times the power.
- *It grows by conquest first:* net of losses, about 26 planets a world by capture and 14 by planets changing sides. Planets that
  change sides go to it no more often than its size would suggest.

**Order (PRD-22, ECO-13, 2026-12-23).** Eight worlds, five years, seeds 1 to 8. "Before" is the per-planet round above:

| Per world | Before | Order (built) | `civil.size` doubled, 0.008 |
|---|---|---|---|
| Biggest faction at the end, mean and largest | 52, 77 | 35, 57 | 35, 67 |
| Time with a faction of 25 planets or more | 70% | 55% | 67% |
| Planets captured | 101 | 129 | 98 |
| Revolts, of them to piracy | - | 51, 20 | 46, 18 |
| Changed sides | 63 | 69 | 61 |
| Contraband smuggled | 3.0M | 4.4M | 4.3M |
| Pirates at the end | 67 | 97 | 99 |
| World population | 218,000 | 200,000 | 190,000 |
| Median ordinary planet's income, fifth year | 1,950 | 1,500 | 1,360 |

- *Giants:* four sets of runs before this ended with the biggest faction averaging 50 to 55 planets; both of these end at 35. Doubling the
  cost of size adds nothing, so the rest of order does it.
- *Median order* of an ordinary planet is 87% in the first year, 79% in the third and 72% in the fifth. By its faction's size in planets: 83% at 10 to
  24, 76% at 25 to 49, 66% at 50 or more. An enclave's falls to 3%: its people use so much contraband. It still makes 65% of normal.
- *A captured planet* (109 kept a year) goes from 80% order to about 27%, 54% after three to six months and 66% after nine to twelve. What it makes
  a head falls from 1.01 to 0.65 of normal at once. Its production tax is 30% to 35% lower for six months and 20% lower at the end of the year;
  before order it didn't fall at all.
- *Open: a revolving door.* 393 of 408 revolts come within 180 days of a capture, the median after 15 days. Two in three are followed by another
  capture, the median 26 days later, and five planets a world make up nearly two thirds of the revolts. Each capture takes three quarters of what order is
  left, so a planet taken twice has nearly none. One was captured 28 times.
- *Revolts grow* from 12 in the first year to 137 in the fifth, over the eight worlds.

**Garrisons (ECO-13, PRD-22, 2026-12-23).** Eight worlds, five years, seeds 1 to 8. "Before" is the order round above:

| Per world | Before | Capture sets order to 25% | And garrisons (built) |
|---|---|---|---|
| Revolts, of them to piracy | 51, 20 | 12.5, 5.4 | 1.6, 0.1 |
| Planets captured | 129 | 84 | 88 |
| Biggest faction at the end, mean and largest | 35, 57 | 41, 87 | 43, 68 |
| Time with a faction of 25 planets or more | 55% | 67% | 50% |
| Changed sides | 69 | 61 | 69 |
| Pirates at the end | 97 | 82 | 81 |
| Characters who died | 203 | 173 | 161 |
| World population | 200,000 | 197,000 | 200,000 |
| Median ordinary planet's income, fifth year | 1,500 | 1,370 | 1,470 |

- *The revolving door is shut.* With garrisons no planet revolts more than twice in five years. With the capture rule alone one still did 16 times.
- *Giants:* four sets of eight worlds with the capture rule average 41, 43, 45 and 46 planets, so the order round's 35 doesn't hold.
  It was 52 before order.
- *A captured planet* still costs: order 26% at once, 49% after three months, 60% after six, 67% after a year.
- *A few planets still change hands often* by war alone, one of them 20 times.
- *Asking for more doesn't bring more revolts.* At 15, 50 and 100 combat power per million people there were 13, 35 and 15 over the eight
  worlds, 24%, 42% and 27% of what the same planets would have had with no fleets.
- *What keeps revolts rare is the chance itself.* A planet at risk has about 1% a week, so a captured one left with no fleet
  revolts about one time in ten before its order is back over 40%. `civil.revolt` is the number to move, not `civil.garrison`.

**Likelier revolts (ECO-13, 2026-12-23).** Eight worlds, five years, seeds 1 to 8, by `civil.revolt`:

| Per world | 0.2 (before) | 0.6 (built) | 1.0 |
|---|---|---|---|
| Revolts, of them to piracy | 1.6, 0.1 | 9.0, 4.9 | 10.6, 5.4 |
| Revolts in each world | 0 to 4 | 1, 3, 4, 4, 8, 8, 14, 30 | 2, 3, 3, 5, 7, 9, 16, 40 |
| Planets captured | 88 | 101 | 93 |
| Biggest faction at the end, mean and largest | 43, 68 | 39, 70 | 50, 69 |
| Pirates at the end | 81 | 90 | 81 |
| World population | 200,000 | 198,000 | 200,000 |

- *Leaving a conquest is what loses it:* 31 of the 72 revolts at 0.6 had almost no fleet there, under 2 combat power.
- *Giants:* six sets of eight worlds since the capture rule average 39 to 50 planets, 44 overall.
- *Open: planets nobody can hold.* Seven planets make 39 of the 72 revolts. Contraband costs them 40 points of order (18 for a planet that
  revolts once or twice), so the order they settle toward is about 14% and it never comes back.

**Guards for restless planets (MSN-17, ECO-13, 2026-12-23).** Eight worlds, five years, seeds 1 to 8. "Before" is `civil.revolt` 0.6 above:

| Per world | Before | Guards (built) | And `civil.garrison` 40 |
|---|---|---|---|
| Revolts, of them to piracy | 9.0, 4.9 | 2.9, 1.0 | 2.6, 0.8 |
| Most revolts by one planet, any world | 9 | 3 | 2 |
| Revolts with almost no fleet there, all worlds | 31 of 72 | 4 of 23 | 0 of 21 |
| Fleets sent by lieges | - | 52 | 92 |
| Missions, and fleets that came | - | 34, 95 | 60, 257 |
| Missions nobody came to | - | 9% | 6% |
| Pay for them | - | 490,000 | 1,770,000 |
| Planets captured | 101 | 89 | 88 |
| Biggest faction at the end, mean and largest | 39, 70 | 40, 69 | 41, 75 |
| Pirates at the end | 90 | 84 | 79 |

- *The planets nobody could hold are held.* Of what planets at risk would have had with no fleets there, 31% of the revolts happen, from 81%.
- *It's cheap:* under 1% of what armadas pay (67 million a world). The median mission asks for 15 combat power for 47 days at the lowest
  wage, and the liege pays for one in four.
- *It doesn't hold back war:* as many wars at once, and giants the same size.
- *Asking for more* costs over three times as much and stops hardly any more revolts, so `civil.garrison` stays 15.

**Mission fixes (MSN-3, PIR-23, 2026-12-24).** Eight worlds, five years, seeds 1 to 8. "Before" is the guard round:

| Per world | Before | After |
|---|---|---|
| Hunts done, failed | 155, 722 | 234, 526 |
| Pirate fleets destroyed by hunters | 19 | 19 |
| Migrants moved, lost (thousands) | 173, 99 | 16, 2 |
| Last-resort errands | 1,147 | 33 |
| Characters idle | 178 | 129 |
| Raids on ships | 27,400 | 22,600 |
| Character deaths | 184 | 157 |
| Planets captured | 89 | 95 |
| Wars at once | 3.5 | 2.9 |
| Biggest faction at the end, mean and largest | 40, 69 | 52, 93 |
| Population (thousands) | 200,100 | 192,700 |

- *Migration nearly stops:* the planets people want to leave are mostly the ones ships won't risk flying to.
- *Watch the giants.* By world they were 53, 69, 22, 29, 34, 29, 23, 60 and are 26, 56, 93, 23, 54, 71, 69, 20. That spread is wide enough for the rise to
  be chance, but one world is nearly all one faction. `civil.size` is the dial.

**Pirates that stand, and the price of size (PIR-23, PRD-22, 2026-12-24).** Eight worlds, five years, seeds 1 to 8. "Before" is the mission fixes:

| Per world | Before | Stand, `civil.size` 0.006 (built) | Stand, 0.009 |
|---|---|---|---|
| Pirate fleets destroyed by hunters | 19 | 38 | 39 |
| Hunts of all kinds that succeed | 31% | 38% | 40% |
| Pirates at the end | 81 | 52 | 50 |
| Raids on ships | 22,600 | 20,600 | 19,700 |
| Character deaths | 157 | 129 | 119 |
| Biggest faction at the end, mean and largest | 52, 93 | 39, 56 | 42, 72 |
| Planets captured | 95 | 84 | 70 |
| Wars at once | 2.9 | 3.4 | 3.3 |
| Revolts, all worlds | 18 | 14 | 15 |

- *The biggest faction varies so much by world* (20 to 93, 23 to 56, 24 to 72) that these means are only a rough guide.
- *Fewer pirates still raid nearly as much,* 9% less.

### MS-9 Phase B `v1`

The experiments (`experiments.md`), and the spec changes that follow from them.

After MS-9 the roadmap continues with connecting the simulation to the rendered game
(ARC-10, ARC-13).
