# Tunables (TUN)

Every config key the simulation reads (ARC-7), with its meaning and a starting value.
Starting values are guesses to be replaced by Phase A tuning; when one changes, update it
here. Units: money is credits, time is game days unless noted, population is in
thousands.

## Clock and cadence (TIM)

| Key | Meaning | Start |
|---|---|---|
| `time.real_seconds_per_day` | Rendered clock (WLD-15) | 60 |
| `time.space_step_minutes` | Open-space kinematic step (TIM-6) | 60 |
| `time.battle_round_hours` | Battle round length (SYS-14) | 1 |
| `time.labour_days`, `time.budget_days`, `time.diplomacy_days` | Cadences (TIM-3) | 7 |
| `time.payment_days` | Monthly payments | 30 |

## Debug

| Key | Meaning | Start |
|---|---|---|
| `debug.pings` | Records that fire at random intervals, to exercise the queue, RNG and saves (scaffolding, MS-1) | 0 |

## Goods and prices (PRD, SYS-1 to SYS-4)

Per-good keys are written `good.<name>.<key>` in config, for example
`good.food.base_price`. The goods are food, water and oxygen (life support); metals,
silicates, carbon, volatiles, rare_earths and lattice_ore (raws); alloys,
ceramics, polymers, chemicals, circuits, fibres, resonators and essences (components);
fuel; wine, spice, silk, tea, perfume, glassware, crystal and amber (luxuries); parts
(materiel); and stims (contraband). All the names are placeholders (OPN-35); the chain is
PRD-13. Luxuries have no `consumption` key (they use `happy.need`); parts'
`consumption` is the use a planet holds a reserve for per thousand people whatever it
uses. Only goods made from inputs have an `input` key. Keys with a tier in brackets are
written as separate keys (`prod.eff_high`).

*Round 3 (SYS-1, SYS-3, PRD-4, PRD-5), proposed and built:* the `happy.*` keys replace
`pop.happiness_drain`, `pop.starve_happiness`, `pop.p_base`, `pop.p_happy`,
`lux.consumption`, `lux.variety_min`, `lux.variety_bonus` and `good.happiness`, which
are gone.

| Key | Meaning | Start |
|---|---|---|
| `good.base_price[g]` | Price at reserve | life support 10, raws 12, components 21, fuel 8, luxuries 30 *(pirate fleet round: the mined ones 60, PRD-19)*, parts 20, contraband 60 |
| `good.reserve_days[g]` | Reserve target in days of consumption (raws, components, fuel: of use plus sales, SYS-3) | life support 30, raws, components, fuel and luxuries 15, parts 30, contraband 15 |
| `good.k[g]` | Price exponent (steeper is more sensitive) | life support 1.5, the rest 1.0 |
| `good.consumption[g]` | Per thousand people per day; for parts and fuel, the use a reserve is held for whatever is used | life support 1.0 each; parts 0.05; fuel 0.005; contraband 0.2; raws and components 0 |
| `good.yield[g]` | Output per unit of labour, against life support's (SYS-2) *(proposed, round 3: at 1, then 1/3, luxuries glutted)* *(production round: a fifth of before per worker, against `prod.labour_per_capita` 25, life support's kept)* *(supply-chain round: at base price a high maker earns about `prod.idle_earn` after its inputs, extraction twice that; raws at 1/6 starved the chain; luxuries were 1/15 and 2/15, parts 0.2, made from labour alone)* *(part 4: the chain's × 0.6, a slight shortage at each layer, PRD-13)* | life support 1, raws 0.2, exotics 0.4, components 0.4/3, fuel 0.6, luxuries 0.4/3, parts 0.24, contraband 0.2 *(deposit round: exotics 0.4, removed)* |
| `good.input[g]` | Of each input, per unit made (PRD-13) *(proposed, supply-chain round; at 1 a luxury took 7 units of freight and raws weren't carried)* | components, fuel and luxuries 0.5, parts 0.2 |
| `good.potency[g]` | Luxuries only: a full use counts this many full uses toward growth  (PRD-2), and it's used up sooner (`lux.prefer`); what it's worth is its base price ~~and a planet holds this many times the reserve of it~~ *(amber round, experimental: amber, made from exotics twice over, at 3 tests whether the economy pulls on the fringe's exotics)* *(pirate fleet round: the mined four count as two, PRD-19)* | 1; amber, perfume, crystal, glassware 2 |
| `good.deposits[g]` | Luxuries only: above 0, the luxury is mined at this many deposits in the world, from nothing else, in one step, and made nowhere else; 0, crafted from components (PRD-19) *(proposed, deposit round: swept 1, 2, 4, 6 mined × 1 to 4 deposits; more mined and fewer deposits cost people, −26% at 6 × 1)* | amber, perfume, crystal 2; the rest 0 *(quitting round: glassware too before)* |
| `price.min`, `price.max` | Clamp on price ÷ base | 0.2, 5 |
| `price.spread` | Ask–bid spread | 0.06 |
| `price.chunk` | Trade chunk as share of reserve | 0.05 |
| `price.bands` | Player bands of price ÷ base | <0.6 very low, <0.9 low, <1.2 normal, <2 high, else very high |
| `econ.tax` | Transaction tax, on merchants only (ECO-3) | 0.05 |
| `econ.mined_duty` | PRD-19: more on a mined luxury where it's mined, paid by whoever buys it there, to that planet's treasury *(proposed, duty round)* | 0.15 |
| `econ.levy` | The production tax: the treasury's share of what citizens make beyond their inputs and life support (ECO-18) *(price round: was 0.25)* | 0.15 |
| `econ.levy_min`, `econ.levy_max`, `econ.tax_max` | What the player can set those two taxes to at a planet they govern; trade can be let off (CHR-24) *(proposed, 2026-12-29)* | 0.05, 0.3, 0.15 |
| `econ.money_close_days` | New money closes 1 ÷ this of the gap to the starting money per head a day (ECO-1) | 30 |
| `econ.money_days` | Citizens' prices are at base when they hold this many days of a normal day's use, in money (PRD-10) *(price round)* | 30 |
| `price.sell_floor` | Share of its reserve below which a planet won't sell a life-support good to traders or osmosis (ECO-2) *(money round)* | 0.5 |
| `price.export_share`, `price.maker_reserve` | PRD-10: a maker asks at least this share of the mean price it knows at other markets for each of its three goods; and holds a reserve of each smaller by up to this, all of it at a high tier *(proposed, wealth round: a floor at 0.5 halved luxury trade, 0.3 cut it 15%)* | 0.2, 0.5 |
| `price.mined_share`, `price.mined_days` | PRD-19: the same least share for a luxury mined at a deposit; and the days of full output unsold at which its makers start to make less, none at twice that *(proposed, pirate fleet round)* | 0.35, 10 |
| `pop.growth_rate` | Daily growth of a happy planet (SYS-1) | 0.0005 |
| `pop.shrink_rate` | Daily shrink at total shortfall | 0.002 |
| `pop.full_happy` | Happiness at which growth is full; there's none at neutral or below (PRD-2) *(price round; replaces `pop.full_lux`, 3: the same luxuries give this happiness)* | 0.45 |
| `lux.eat_share` | Share of their luxuries citizens use up a day (PRD-20) *(proposed, market overhaul)* | 0.05 |
| `lux.prefer` | The better luxuries go first: each is used up at a rate in proportion to its potency to this power, as much in all; 0, all alike (PRD-20) *(2026-12-30)* | 0 (v1: 1) |
| `lux.normal` | A normal day's use of each luxury, as a share of its full use; the stock that keeps it up is worth the base price (PRD-10) *(price round)* | 0.5 |
| `lux.first_own`, `lux.first_all` | How soon a luxury's worth stops climbing as it runs out, and as all of them do: smaller is dearer when empty (PRD-10) *(price round)* | 0.3, 0.1 |
| `lux.fed_fill` | Share of its life-support reserve below which a planet starts to value luxuries less (PRD-10) *(price round)* | 0.5 |
| `pop.crowding` | Thousands of people at which crowding costs `civil.crowd` of order (PRD-2, PRD-22); 0 off *(price round: was 4,000, and cost food and growth. Swept 4,000, 8,000 and 16,000, 3 seeds × 2 years: at 4,000 capitals of 10M or more sat at −0.8 to −1.4, at 16,000 near neutral)* | 8,000 |
| `pop.growth_factor_min`, `_max` | Governor growth factor range (PRD-3) | 0.5, 1.5 |
| `pop.contraband_window` | Days in the contraband average | 30 |
| `happy.need` | Each luxury's full use, per thousand per day | 0.1 |
| `happy.base` | Target happiness with no luxuries | −0.3 |
| `happy.lux` | Target happiness per luxury, × ln(1 + use ÷ need) | 0.25 |
| `happy.contraband` | The same for contraband, more than a legal luxury (PRD-6) | 0.5 |
| `happy.hunger` | Target happiness lost at total life-support shortfall | 1 |
| `happy.settle_days` | Days for happiness to close most of the gap to its target | 30 |
| `happy.scale` | Happiness at which effects are about three quarters of their full size | 0.5 |
| `happy.p_up`, `happy.p_down` | Productivity's ceiling and floor: 1 + up, 1 − down | 0.3, 0.2 |
| `civil.base` | What order settles toward with nothing raising or lowering it (PRD-22) *(proposed, order round)* | 0.85 |
| `civil.settle_days` | Days for order to close most of the gap to its target *(proposed, order round)* | 120 |
| `civil.floor` | The least a planet makes, as a share of normal, however low its order and happiness; it takes 0.6 to feed itself with no gift for it *(proposed, order round)* | 0.65 |
| `civil.risk`, `civil.contraband`, `civil.enemies` | Order lost to its sector's risk ρ, × ρ ÷ (ρ + 1); per unit of recent contraband per thousand (replaces `pop.contraband_penalty`); and to an enemy planet within `dip.border_days` *(proposed, order round)* | 0.2, 4, 0.05 |
| `civil.size`, `civil.size_free` | Order lost for each planet its faction holds past this many *(proposed, order round; stand round: was 0.004)* | 0.006, 10 |
| `civil.crowd` | Order lost at `pop.crowding` people, × log₂(1 + (N ÷ crowding)²) (PRD-2); replaces `happy.crowd` *(proposed, order round)* | 0.25 |
| `civil.grow_none`, `civil.grow_full` | Order at which a population stops growing, and from which it grows in full (PRD-2) *(proposed, order round)* | 0.5, 0.8 |
| `civil.defence`, `civil.defence_levels` | Order won or lost by its defences, at most; none at this many levels of each kind *(proposed, order round)* | 0.1, 5 |
| `civil.fleet`, `civil.fleet_half` | Order fleets there bring at most, and the combat power that brings half *(proposed, order round)* | 0.15, 20 |
| `civil.culture` | Order from a leader of its own culture *(proposed, order round)* | 0.05 |
| `civil.revolt_below`, `civil.revolt` | Order below which a planet may revolt, and the weekly chance at none (ECO-13); replace `pirate.flip_scale` and the rest *(proposed, order round)* *(revolt was 0.2 until 2026-12-23)* | 0.4, 0.6 |
| `civil.levy` | Order lost for each unit of production tax above `econ.levy`, and won below it (ECO-18) *(proposed, 2026-12-29)* | 1 |
| `civil.garrison` | Combat power of the fleets there, per million people, that stops a revolt; less makes it rarer in proportion; 0: they don't (ECO-13) *(proposed, garrison round)* | 15 |
| `civil.guard_min`, `civil.guard_max` | The days a planet near revolt is held by the fleets sent or hired for it, at least and at most; a most of 0: none are (MSN-17) *(proposed, guard round)* | 14, 60 |
| `prod.eff[tier]`, `prod.eff_floor` | Output per worker for a planet's three drawn goods by tier, and for every other life-support good; parts from scratch at the floor through the whole chain; a refiner's or manufacturer's goods of its tier at the floor plus its skill (PRD-7, PRD-16, PRD-18, SYS-2) *(proposed, production round; replaced `prod.cost[tier]` and `prod.cost_contraband`, round 4's cost of a unit, 0.3, 0.5, 0.8 and 0.1 × base)* | high 1, medium 0.6, low 0.35; floor 0.2 |
| `prod.labour_per_capita` | Output per thousand at share 1, efficiency 1, P 1 *(Phase A round 1: 8, was 3.5; round 4: 5; production round: 25)* | 25 |
| `prod.labour_shift` | Share of the gap to the target split closed each week (PRD-9) *(production round; was a share of all labour moved, 0.05)* | 0.2 |
| `prod.labour_sharpness` | Labour heads to each good in proportion to its earnings to this power (PRD-9, SYS-2) *(proposed, production round)* | 4 |
| `prod.idle_earn` | What leisure is worth to a worker, on the scale of price × yield × efficiency: below it labour idles (PRD-9) *(proposed, production round; 2 until the supply-chain round part 4)* | 0.5 |
| `prod.floor_days` | Life-support stock, in days of use, below which its labour covers the use at once (PRD-9) *(proposed, production round)* | 10 |
| `prod.retool_rate` | Share of the gap to its labour's split a refiner's or manufacturer's skill closes each `time.labour_days` (PRD-16, SYS-2) *(proposed, supply-chain round part 3)* | 0.02 |
| `prod.skill_budget` | The least skill above the floor a refiner or manufacturer has in all; 2.4 is three goods at high (PRD-16, SYS-2) *(proposed, supply-chain round part 4)* | 2.4 |
| `prod.sales_share` | A maker prices its raws, components and fuel against this share of its full output; a user holds inputs for at least this share of its full output of what they make (SYS-3) *(proposed, supply-chain round; a user's inputs held for its labour alone shrank its market until no load was worth carrying)* | 0.25 |
| `event.drought_p`, `event.drought_days` | Drought chance per producer per day, length | 0.0005, 30 |
| `event.bumper_p`, `event.bumper_days`, `event.bumper_mult` | Bumper harvest | 0.0005, 15, 1.3 |
| `event.drought_mult` | A drought's food output, × (SYS-4) *(proposed, production round; was a tier down)* | 0.5 |
| `event.festival_p`, `event.festival_days`, `event.festival_mult` | Festival | 0.0005, 14, 1.5 |
| `event.region_drought_p` | Regional drought per region per day | 0.0002 |

## Money (ECO, SYS-5)

| Key | Meaning | Start |
|---|---|---|
| `econ.op_per_capita` | Planet operating cost per thousand a month (ECO-4) *(price round: none for now; was 100)* | 0 |
| `dues.access`, `dues.gate` | Authority dues per month (ECO-10) | 500, 1,500 |
| `dues.hop` | And more for a planet with a hop lane (ECO-10). Not balanced; `v1.toml` has 150 | 0 |
| `authority.maintenance` | Share of dues spent on the network (a sink) | 0.6 |
| `authority.clear_days` | Length of a clearing contract | 30 |
| `authority.risk_post`, `authority.pay`, `authority.contracts`, `authority.opinion_per_job` | A sector this risky near the network gets a clearing contract, at this pay a day, at most this many a week; the Authority's opinion of a mercenary who completes one rises by this *(proposed, MS-6)* | 0.3, 300, 3, 5 |
| `budget.diminishing` | Value multiplier per further unit of one option | 0.6 |
| `fuel.burn` | Units of fuel a ship burns per sector width of Lattice travel (ECO-11, SYS-21; a sector width is about 1.6 km of the game's Lattice) *(supply-chain round part 2: was credits at a fixed local price, 1; 0.3 at base price 8 costs about what that did)* *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 0.27 |
| `fuel.emergency` | Fuel a planet hasn't got comes from the Authority's depot at this × base price, a sink (ECO-11) *(proposed, supply-chain round part 2)* | 5 |
| ~~`fuel.base`, `fuel.fringe`, `fuel.fringe_mult`~~ | ~~A fixed fuel price by distance from a seat (GEN-7)~~ *(supply-chain round part 2: gone; fuel is a good)* | ~~2, 1.0, 1.5~~ |
| `value.defence`, `value.power_ref` | A fleet of `power_ref` combat power is worth `defence` of the governor's monthly income per month (SYS-5) *(proposed, MS-4)* | 0.01, 10 |
| `value.outfit_months` | *Removed in the commander path round,* with MIL-21: was the months a gunboat a patron bought its commander paid back over (wealth round: 2, 4 and 12 tried; 12) | — |
| `value.patronage_months` | Patronage is worth this many months of the tribute it keeps flowing (SYS-5) *(proposed, MS-4)* | 12 |
| `yard.reach_days` | ECO-6: how far a yard sends for parts, in days' travel *(proposed, 2026-12-29)* *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 13.5 |
| `yard.keep` | The share of its reserve of parts a planet keeps back from other planets' yards *(proposed, 2026-12-29)* | 0.25 |
| `yard.handling`, `yard.carriage` | What bringing a unit of parts costs, as shares of its base price: once, and for each day's travel *(proposed, 2026-12-29)* | 0.1, 0.03 |

## Travel (TIM-4)

Reference speeds for planning and osmosis, in sector widths per game day (neighbouring
sector centres are 1 apart). Ship variants bring their own open-space speeds (MS-3).
*(proposed, MS-2)*

| Key | Meaning | Start |
|---|---|---|
| `travel.lattice_speed` | On the Lattice *(proposed, from 2 on 2026-12-25: the game's Lattice is twice as long and ships no faster)* *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 1.11 |
| `travel.space_speed` | In open space (a freighter) *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 0.1875 |
| `travel.hop_days` | One hop lane | 0.25 |
| `travel.boost_speed` | A gate's boost lane, whatever the ship; 0: no lanes (WLD-9) *(proposed, boost lane round)* *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 2.5 |
| `travel.boost_gap` | Open space flown at each end of a boost lane, sector widths: no trip is free of risk (WLD-9) *(proposed, boost lane round)* *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 0.025 |

## Trade (TRD, SYS-6, SYS-7)

| Key | Meaning | Start |
|---|---|---|
| `osmosis.range_days` | Markets this close exchange *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 2.7 |
| `osmosis.rate` | Daily share of the fill gap moved *(proposed, round 4; was 0.01, SYS-6; boost lane round: 0.2 → 0.15, to leave merchants more)* | 0.15 |
| `osmosis.falloff` | Travel-time falloff | 2 |
| `osmosis.max_close` | Most of a gap osmosis may close | 0.5 |
| `merchant.candidates` | Nearest known planets a trip is planned among; 0 for every one it knows (SYS-7) *(supply-chain round part 4; 12 before)* | 0 |
| `merchant.min_score` | Profit per day below which a merchant moves on | 50 |
| `merchant.loss_rate` | Expected cargo loss per unit of risk, for escorts, missions and the Authority's board; a merchant's own trips go by `merchant.meet_rate` since 2026-12-30 | 0.1 |
| `merchant.threat_ref` | Threat scale for escort protection | 5 |
| `merchant.meet_rate` | How often a merchant counts on being set on, per unit of risk on its way (SYS-7) *(2026-12-30, as measured)* | 0.2 |
| `merchant.info_value` | Value of faction information per month | 300 |
| `merchant.salary` | Monthly salary every root offers its merchants until the budget model sets it (MS-4) *(proposed, MS-3)* | 600 |
| `merchant.per_planet` | Salaried merchants a root wants per faction planet *(proposed, MS-3)* | 1 |
| `merchant.stale_days` | Prices older than this send an idle merchant to look again (TRD-4) *(proposed, MS-3)* | 30 |
| `merchant.price_fade` | A merchant counts on this much less of a believed sale price per day of its age, compounding; 0 takes old prices at face value (SYS-7) *(proposed, merchant fixes)* | 0.01 |
| `merchant.guess_fetch` | The share of a guessed sale price a merchant counts on, for a market it has no news of; 0 no guesses. The guess is fitted weekly: the log of each good's price against days from its nearest maker (INF-5, SYS-7) *(guess round, experimental)* | 0 |
| `merchant.choice_band` | A merchant picks among its trips paying within this share of its best, drawn in proportion to what each pays over the band's bottom; 0 always the best (SYS-7) *(guess round, experimental)* | 0 |
| `merchant.drop_days` | A load bigger than its market will take at a price that pays goes on to the known market this near it paying most; at the first stop it sells only while that pays at least what the next would; 0 none (SYS-7) *(proposed, economy round)* | 1 |
| `merchant.weigh_days` | A merchant saving for a hull with a drive, having weighed a hauler and kept saving, weighs it again after this many days (SYS-8) *(proposed, economy round)* | 0 |
| `merchant.ship_markets` | A ship is weighed by the best trips from here and from this many of the known markets nearest here, each counting the days to get there (SYS-8) *(proposed, economy round)* | 6 |
| `merchant.wander_after_days`, `merchant.wander_days` | A day with nothing worth doing, and a character moves on to a planet this near by its own travel time, weighted by population (TRD-4) *(proposed, tuning pass part 5)* | 1, 3 |
| `merchant.dock_hours` | Time at each stop, loading and unloading (TRD-12) *(proposed, MS-3)* | 6 |

## Characters and contracts (CHR, REL, SYS-8 to SYS-11, SYS-18)

| Key | Meaning | Start |
|---|---|---|
| `char.target` | Target character count | dev 500, v1 2,000 |
| `char.spawn_per_day` | Most new characters a day | 3 |
| `char.risk_dist` | Risk tolerance distribution (built in, not a key) | uniform 0–1 |
| `char.start_wealth` | New character's money | 2,000 |
| `char.start_standing` | A new character's standing with the faction it's born in (REL-5) *(proposed, tuning pass part 5)* | 15 |
| `char.warriors` | Share of characters, the boldest, who take the warrior's line from their shuttle; the rest are merchants (MIL-30) *(2026-12-26; was `char.start_armed_p`)* | 0.5 |
| `char.broke_days` | Days below zero before broke | 14 |
| `fleet.maintenance` | A ship's upkeep for maintenance, as a share of its price a year (CHR-9, SYS-21) *(proposed, tuning pass part 2; replaces `fleet.run_cost[tier]`, 5, 15, 40 a day)*. Not for the ship the player flies (MIL-40) | 0.1 |
| `fleet.crew_wage` | A ship's crew cost per hand per day (CHR-9, SYS-21) *(proposed, tuning pass part 2)* *(economy round: 0, was 1)* | 0 |
| `fleet.upkeep_to_port` | A ship's maintenance is paid to the planet its fleet is at, or last landed at, instead of sunk (SYS-21) *(proposed, economy round)* | true |
| `fleet.munitions_per_power` | Refill after a battle per combat power still in it, paid at the next planet that isn't hostile (MIL-4) *(tuning pass part 2: charged; was 100, never charged)* | 30 |
| `fleet.mend` | Mending a ship from a wreck in the middle of a siege, as a share of its price (MIL-10) *(proposed, 2026-12-26)* | 0.2 |
| `fleet.max_ships` | Most warships and capital ships in one character's fleet (SYS-8) *(2026-12-26, was 8 of anything)* | 4 |
| `ship.<class>.combat`, `.cargo`, `.speed`, `.price` | Each of the thirteen ships (MIL-30). Whether it has a drive is part of the class *(2026-12-26; speeds up by a quarter on 2026-12-30, for smaller sectors: the same in m/s; freighters' holds were 2,400 and 6,000, and the heavy shuttle's combat 0.5, until then; the three without a drive then made faster, from 0.2375, 0.175 and 0.1375; freighters' combat was 0.8 and 1.6)* | shuttle 0.5, 50, 0.3, 8,000; heavy_shuttle 0.7, 900, 0.3, 15,000; lattice_shuttle 0.5, 500, 0.2625, 11,000; hauler 1.5, 3,500, 0.275, 40,000; heavy_hauler 3, 9,000, 0.225, 100,000; freighter 0.4, 2,000, 0.1875, 45,000; heavy_freighter 0.8, 5,000, 0.15, 115,000; scout 2, 20, 0.375, 14,000; advanced_scout 5, 40, 0.4, 40,000; fighter 4, 20, 0.325, 18,000; gunboat 10, 40, 0.2875, 50,000; warship 28, 150, 0.2375, 180,000; capital 80, 400, 0.1875, 580,000 |
| `ship.<class>.crew` | Average crew of each, for upkeep (CHR-9) | 2, 3, 2, 5, 9, 4, 8, 2, 4, 2, 12, 45, 140, in the order above |
| `ship.<class>.*` for the cultures' seventeen (MIL-34) | piglet, warthog, smaxian_scout, destroyer, war_boar, cruiser, battle_command; weapon_master, siege_master, battleship; wasp, hornet, mantis, dragonfly, light_carrier, heavy_carrier, caterpillar. Not balanced yet: each has the figures of the Authority's ship whose place it takes *(2026-12-31)*, but the Traxians' speeds, which are 0.7 of them, and combat power, which is 1.3, and the Smaxians' prices, which are 0.9 *(2027-01-01, the human's)*, speeds, which are 1.15, and combat power, which is 0.85 *(2027-01-02, the human's)* | weapon_master.speed and siege_master.speed 0.2, battleship.speed 0.13; weapon_master.combat and siege_master.combat 13, battleship.combat 104; the Smaxians' prices 16,200, 45,000, 12,600, 36,000, 162,000, 162,000 and 522,000, speeds 0.374, 0.331, 0.431, 0.46, 0.273, 0.273 and 0.216, and combat power 3.4, 8.5, 1.7, 4.25, 23.8, 23.8 and 68; the rest as fighter, gunboat, scout, advanced_scout, warship, warship, capital; gunboat, gunboat, capital; fighter, fighter, gunboat, warship, capital, capital, lattice_shuttle |
| `player.start_wealth` | What the player begins with, where any other new character has `char.start_wealth` (CHR-6) *(2026-12-31, the human's)* | 10,000 |
| `player.relief` | What the player is given when the ship they fly is destroyed, besides the insurance; free money (CHR-16) *(2026-12-31, the human's)* | 5,000 |
| `player.pay` | What the player is paid for work, times what anyone else would be; the difference is free money (MSN-5) *(2026-12-27)* | 2 |
| `player.scrap` | Parts the player gets from a pirate's ship they destroy, as a share of its price (MIL-31) *(2026-12-27)* | 0.05 |
| `player.order_days` | Days the player has to answer their lord's orders (CHR-22) *(proposed, 2026-12-29)* | 5 |
| `player.order_rest` | Least days between one order and the next (CHR-22) *(proposed, 2026-12-29)* | 25 |
| `player.refusal` | What turning down an order costs that isn't their lord's own business, as a share of one that is (CHR-22) *(proposed, 2026-12-29)* | 0.34 |
| `player.dismissed_at` | Their lord's opinion of the player below which they're let go (CHR-22) *(proposed, 2026-12-29)* | -20 |
| `player.stand` | How strong the player's vote on a war is, in `dip.declare_threshold` (CHR-24) *(proposed, 2026-12-29)* | 3 |
| `player.council_days` | How long the lords of a faction the player leads wait for their word on a war (CHR-25) *(proposed, 2026-12-29)* | 14 |
| `player.tourney_ticket` | What a tournament's prize comes to for each thousand people of the planet (CHR-23) *(proposed, 2026-12-29)* | 3 |
| `player.tourney_days` | Days before a planet holds another (CHR-23) *(proposed, 2026-12-29)* | 5 |
| `player.prowess_step` | Combat power the player has to have destroyed for the second-worst ship of their team; 4 times that for the third, 9 for the fourth (CHR-23) *(proposed, 2026-12-29)* | 10 |
| `ship.culture_spread` | Each culture's variant of a class within ± this *(proposed, MS-3)* | 0.15 |
| `ship.stock_own` | The chance that a yard has a culture's ship in stock where the people are all that culture's; elsewhere it's this times the culture's share of them (WLD-17, WLD-28) | 1; v1 0.6 |
| `ship.stock_common` | The same for the Authority's ships where none of the people are its own, rising to `ship.stock_own` where all are (WLD-17, WLD-28) | 1; v1 0.45 |
| `ship.stock_border` | Above 0, people live over a border and a sector's people are mixed near one (WLD-28); at 0 every sector is all its own. It was the chance of a neighbour's ship right by its region, and the figure itself no longer counts: the share does *(2026-12-31)* | 0; v1 0.35 |
| `ship.border_reach` | Sectors from a border at which the people are all one culture's (WLD-28). It was how far a neighbour's ships were sold *(2026-12-31)* | 3 |
| `ship.stock_days` | Days a ship stays in stock, or out of it, before it's drawn again (WLD-17) *(proposed, 2026-12-31)* | 20 |
| `ship.resale` | Share of the price a sold ship returns *(proposed, MS-3)* | 0.5 |
| `ship.insurance_premium` | Added to a new ship's price as its insurance, sunk with the price (CHR-21) *(proposed, tuning pass part 3)* | 0.3 |
| `ship.insurance_payout` | Share of a destroyed ship's price paid to its owner, as free money (CHR-21, MSN-5) *(proposed, tuning pass part 3; was 0.5 until the galaxy run)* | 0.35 |
| `mission.pay_growth` | Pay growth per day unfilled | 0.05 |
| `mission.expiry_days` | Mission lifetime | 30 |
| `mission.courier_pay`, `mission.scout_pay` | Base pay per day of the expected round trip *(proposed, MS-3)*; `scout_pay` now only the root's trade scouting (sweep round) | 150, 300 |
| `mission.courier_standing` | Standing with the faction a courier run needs (REL-5) *(proposed, tuning pass part 5)* | 10 |
| `mission.deadline_mult` | A taken mission's deadline, in multiples of its reference days, if it's taken as soon as it's posted (MSN-3) *(proposed, roles round: built)* | 3 |
| `mission.rush_age`, `mission.rush_mult`, `mission.rush_scout` | The share of its time on the board after which a mission is a rush; a rush's deadline in multiples of its reference days, and a border sweep's (MSN-3) *(rush round)* | 0.5, 1.25, 0.7 |
| `passenger.fare` | A passenger run's pay per day of the one-way trip, as free money (MSN-13, MSN-5) *(proposed, tuning pass part 3; 2026-12-26, was 50)* | 40 |
| `passenger.rush_age` | As `mission.rush_age`, for passenger runs (MSN-3, MSN-16) *(2026-12-26)* | 0.8 |
| `passenger.per_planet`, `passenger.max_days`, `passenger.expiry_days` | Passenger runs each lawful planet keeps posted, their farthest destination in open-space travel days (part 5), and how long one stays posted (MSN-13) *(proposed, tuning pass part 3)* | 2, 4, 7 |
| `passenger.wait_min_days`, `passenger.wait_max_days` | How long a lawful bottom-rung character with nothing to do waits, drawn uniformly, before its planet posts it an errand (MSN-14) *(proposed, tuning pass part 6)* | 0.5, 2 |
| `migrate.share`, `migrate.patience`, `migrate.load`, `migrate.per_ton` | People who give up on a miserable planet a week, the most waiting at once (shares), and thousands a run asks for and a ton carries (MSN-16) *(proposed, market overhaul; `per_ton` 2026-12-26, was 0.005, as a shuttle's hold is a third of what it was)* | 0.01, 0.05, 2, 0.015 |
| `migrate.max_days`, `migrate.margin` | How far they go, and how much happier it has to look (MSN-16) | 8, 0.1 |
| `house.least` | The hold a charter asks for, or half its load if that's less: a smaller ship takes part of the load for part of the fee (TRD-20) *(2026-12-26)* | 400 |
| `house.hold`, `house.stake`, `house.min_profit` | The most tons a charter carries *(2026-12-26; was 800)*, the most of the treasury beyond a month's costs in one, and the least it has to promise (TRD-20) *(proposed, market overhaul)* | 9,000, 0.25, 100 |
| `house.fee_day`, `house.fee_ton` | The captain's fee: a day, and a day a ton, × (1 + risk) (TRD-20) | 60, 0.1 |
| `house.stops`, `house.detour`, `house.learn` | Markets a captain tries before turning for home, days out of its way for one, and how far a trip moves what the steward expects of a promise (TRD-20) | 3, 5, 0.2 |
| `order.trigger_fill` | A lawful planet orders a life-support good when its stock plus what's on order falls below this share of its reserve; 0 turns orders off (MSN-15) *(proposed, tuning pass part 7)* | 0.6 |
| `order.courier_pay` | A supply order's courier leg: pay per day of the one-way trip, from the issuer's treasury (MSN-15) *(proposed, tuning pass part 7)* | 50 |
| `order.price_share` | The fixed price an order offers a unit, as a share of the planet's own price when it orders; the planet takes the risk that the market moves (MSN-15) *(proposed, tuning pass part 7)* | 0.5 |
| `order.courier_wait_days` | Untaken this many days past the trip's own days, an order reaches the producer anyway (MSN-15) *(proposed, tuning pass part 7)* | 3 |
| `order.supply_days` | How long a delivery stays posted at the producer before it's given up (MSN-15) *(proposed, tuning pass part 7)* | 30 |
| `board.enabled` | The Authority's board is on (MSN-7, SYS-23); EXP-14 switches it off *(proposed, board round)* | true |
| `board.cut`, `board.rush_cut` | The Authority's share of the spread it expects on a load, and on a rush; the rest is the carrier's fee *(proposed, board round)* | 0.25, 0.1 |
| `board.rush_fill`, `board.rush_deadline`, `board.rush_opinion` | Life support believed below this share of reserve is a rush; its deadline in multiples of the reference days; the Authority's opinion of a carrier it trusts with one *(proposed, board round)* | 0.5, 1.5, 2 |
| `board.first_slip`, `board.learn`, `board.forget_days` | The share by which its sales fall short of its prices before it has learnt; each load's weight in what it learns; how long that takes to fade *(proposed, board round)* | 0.1, 0.005, 60 |
| `board.stale_days` | It allows for as much slippage again for each of these its prices are old *(proposed, board round)* | 10 |
| `board.load_share` | The most of its treasury, less fees owed, that it puts into one load *(proposed, board round)* | 0.1 |
| `board.capital` | Kept for loads, at sea or in hand, before it pays for patrols and bounties *(proposed, board round)* | 200,000 |
| `board.opinion` | Its opinion of a carrier rises by this per load delivered *(proposed, board round)* | 1 |
| `hunt.enabled`, `hunt.risk_post`, `hunt.risk_max` | Bounties on spawned pirates are on (MSN-10, SYS-23); the sector risk one is posted at; where pay and targets stop rising with risk *(proposed, board round)* | true, 0.5, 3 |
| `hunt.pay`, `hunt.days`, `hunt.kills` | Pay per kill × the sector's risk; days on station per kill; the most kills on one bounty *(proposed, board round)* | 800, 3, 3 |
| `hunt.power`, `hunt.odds` | Each target's combat power × the sector's risk; a taker needs this many times it *(proposed, board round)* | 1, 1.5 |
| `hunt.named_share`, `hunt.named_power`, `hunt.named_pay`, `hunt.named_opinion` | The share of bounties that are one named pirate; its power and pay, × the usual; the issuer's opinion of a hunter it offers one to *(proposed, board round)* | 0.2, 3, 5, 5 |
| `hunt.range` | Sector widths from a lawful planet to the unheld sectors the Authority posts for *(proposed, board round)* | 2 |
| `hunt.fleet_risk`, `hunt.fleet_days`, `hunt.fleet_share` | PIR-23: the sector risk at which a faction has a real pirate fleet hunted down; how many days ago it may have last raided there; the pay, as a share of what its ships cost *(proposed, pirate fleet round; quitting round: was 1, 30, 0.1)* | 0.5, 30, 0.25 |
| `hunt.reach_days`, `hunt.track`, `hunt.find` | Days of open space from which commanders join the party; how near, in sector widths, it must be to be found, and the chance a day *(proposed, pirate fleet round; quitting round: reach was 10)* *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 16, 2, 0.3 |
| `skill.gain`, `skill.max`, `skill.bonus` | Skill per mission, cap, pay weighting | 1, 20, 0.02 |
| `spend.threshold_base`, `spend.threshold_risk` | Wealth over ship price before buying: `base − risk × this` | 2, 1 |
| `spend.reserve_months` | Running costs kept back by the cautious | 3 × (1 − risk) |
| `hire.range_days`, `hire.stipend_per_power` | Hiring reach, stipend per combat power per month *(proposed, from 5 on 2026-12-25: the same planets as before, on a Lattice half as fast)* *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 8.1, 300 |
| `hire.missed_months` | Paydays running a commander goes unpaid before leaving (ECO-19) *(proposed, market overhaul)* | 2 |
| `hire.w_power`, `hire.w_opinion`, `hire.w_culture` | *Removed in the roles round:* replaced by the commander fitness weights (`fit.commander.*`) | — |
| `hire.bonus_months` | MIL-23: a hire's signing bonus, a tier-1 gunboat's price, is spread over this many months in the budget, and buys a term of service as long; 0 pays none, and only the armed can be hired *(proposed, commander path round)* | 12 |
| `hire.lure_margin`, `hire.bid_max` | MIL-24: another governor's commander is offered its pay × `lure_margin` (0: nobody is lured), never more than `bid_max` × the stipend *(proposed, commander path round)* | 1.25, 2 |
| `hire.rep_mult`, `hire.rep_half` | A stipend rises by up to `rep_mult` with reputation, half of it at `rep_half` (MIL-2) *(proposed, war and fealty round: built)*. `rep_half` also halves fitness's reputation term (roles round) | 1, 10 |
| `loan.relief_fee` | A vassal borrowing its liege's commanders for relief pays this many months of their stipends on top (MIL-11) *(proposed, war and fealty round: built)* | 0 |
| `loan.max_days` | Longest a loan runs if its purpose doesn't end it first (MIL-3) *(proposed, war and fealty round: built)* | 60 |
| `armada.enabled` | MIL-28: characters raise and join armadas, and besieged planets hire help (MIL-26) *(proposed, armada round)* | true |
| `armada.wage_min`, `armada.wage_max` | A member's daily wage as a multiple of its stipend: the least and the most a leader offers (MIL-28) *(proposed)* | 1, 3 |
| `armada.seat_chance`, `armada.lord_chance` | MIL-28: the chance a member reckons it has of the planet it helps take, over its share of the strength: of governing it, for one with none; of it going to them, for a lord *(proposed, 2026-12-30, as measured)* | 2, 0.1 |
| `armada.turnout` | Of the fleets a leader expects to take its wage, the share it counts on *(proposed; was 0.5)* | 1 |
| `armada.enough` | An armada takes no more members at this many times the strength it planned for (MIL-28) *(proposed, armies round)* | 1.25 |
| `armada.faction_share` | Of an armada's wages against an enemy, the part its faction's treasury pays (MIL-28, FAC-23) *(proposed, armies round)* | 0.5 |
| `armada.reach_days` | Targets within this of the muster, by the reference route *(proposed, from 8 on 2026-12-25: the same planets as before, on a Lattice half as fast)* *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 12.2 |
| `armada.wait_days` | How much longer a leader short of its hoped-for strength keeps its call open, a week at a time (MIL-28) *(proposed, hold round)* | 14 |
| `armada.rally_days` | Those who answer a besieged gate gather for this long (MIL-26) *(proposed; planets too, until the hold round)* | 3 |
| `armada.retry_days`, `armada.look_days` | The wait after an armada that came to nothing, and between looks for a target to raise one against *(proposed)* | 28, 7 |
| `armada.stake_months` | Months of stipend a commander counts on losing if the planet it serves at falls (SYS-9) *(proposed; was `objective.stake_months`)* | 3 |
| `relief.shortfall`, `relief.income_share`, `relief.capture_months` | Need tests for asking tribute relief: life-support shortfall at least this; net income per head below this share of the median lawful planet's *(enclave round, was 200 per thousand a month)*; captured within this many months (FAC-15) *(proposed, war and fealty round: built)*. `capture_months` also limits patronage to rebuilding (FAC-7) | 0.1, 0.5, 6 |
| `fit.<post>.power`, `.trade`, `.rep`, `.opinion`, `.culture` | Fitness weights per post (CHR-20, SYS-22) *(proposed, roles round: built)* | governor 1, 0, 1, 1, 0.5; steward 0, 1, 1, 1, 0.5; commander 1, 0, 0.5, 0.5, 0.5 |
| `fit.cargo_half` | Cargo at which the trade term of fitness is half (SYS-22) *(proposed, roles round: built)* | 400 |
| `fit.select` | CHR-20: the ability, 0 to 1, the richest planets want in a governor; a planet at `share.usual` wants half that *(proposed, 2026-12-29)* | 0.5 |
| `steward.salary_share` | A steward's monthly salary as a share of the planet's monthly net income (FAC-16) *(proposed, roles round: built; replaced by `share.steward` in the court round)* | 0.02 |
| `share.governor`, `share.steward` | FAC-21: a governor's and a steward's own monthly share of the planet's net income, tribute received included *(proposed, court round; armada round, governor was 0.05)* | 0.15, 0.02 |
| `share.usual`, `share.curve`, `share.most` | FAC-21: the monthly net income at which those shares are exact, the power of the income that pay goes by above and below it (1: in proportion), and the most the two may take together *(proposed, 2026-12-29)* | 100,000, 0.5, 0.4 |
| `steward.enabled` | Governors appoint stewards (FAC-16); off for EXP-13 *(proposed, roles round: built)* | true |
| `relief.rate`, `relief.clear_weeks` | The tribute rate granted on relief, and the weeks passing no test before it ends (FAC-15) *(proposed, war and fealty round: built)* | 0.05, 8 |
| `rel.fade` | Weekly share of opinion lost toward rest | 0.03 |
| `rel.culture_rest` | Rest shift from culture share | 20 |
| `rel.recent_deeds` | Deeds kept per relationship for the UI (REL-12) *(proposed, MS-4)* | 3 |
| `deed.<kind>` | Opinion change per deed (REL-3), as `deed.help_sent` and so on | help sent +15, help missed −20, planet granted +25, patronage +10, tax above the norm −25 (× the gap ÷ room, a month; *tax round, was tribute raised −10*), passed over −10, call answered +10, call refused −15, border held +5, job done +5, attacked −30, tax below the norm +12.5 (likewise; *was tribute lowered +5*). *(proposed, war and fealty round: built)* Call answered and call refused apply to loan requests (MIL-3); relief used −5, relief granted +10, relief refused −15, objective declined −3 (unused since the tuning pass: declining is free), bounty unpaid −10. *(proposed, roles round: built)* Mission failed −10 (MSN-3). *(proposed, tuning pass part 5)* Faction job +10: a planet's job done, or a passenger run, to the faction's root (REL-5); +3 left standing too thin to read. *(proposed, ambition round)* Vote lost −10 × the planet's income against the capturer's, up to 2 (FAC-18); overruled −15 × want, up to 1; kept at peace −0.5 a week × want (FAC-19) |
| `vote.took_bonus`, `vote.self_bonus` | FAC-18: a voter's score for the lord whose army took the planet, and for itself in place of an opinion *(proposed, ambition round)* | 0.5, 0.5 |
| `vote.w_danger` | FAC-18: a candidate's score is lowered by this × the ambition the planet would give it (FAC-20) *(proposed, ambition round)* | 1 |
| `vote.overrule_cost` | FAC-19: the leader overrules when its gain × (0.5 + risk) beats this × the branch-weighted want of the lords it goes against *(proposed, ambition round)*. At 1, leaders forced about 70 wars a run and vetoed 80, and factions split (28 roots against 15) | 3 |
| `vote.veto_days`, `vote.veto_grudge` | FAC-19: a vetoed war isn't voted on again for this long, and a lord kept from it resents the peace this many times more *(proposed, ambition round)* | 90, 2 |
| `vote.steward_share` | FAC-18, DIP-4: a steward's share of its planet's weight in the faction's votes *(proposed, court round)* | 0.33 |
| `court.gift_months` | REL-13: a gift costs at least this many months of the receiver's own income *(proposed, court round)* | 1 |
| `court.trace` | REL-14: the chance a rumour is traced to its sender on arrival *(proposed, court round)* | 0.25 |
| `court.reserve_months` | REL-15: a steward spends on politics only from savings above this many months of its own income *(proposed, court round)* | 3 |
| `deed.gift`, `deed.rumour`, `deed.slander` | REL-13, REL-14: a gift, a rumour about a rival, and a traced rumour, each about the giver, the rival and the sender *(proposed, court round)* | +10, −15, −30 |
| `deed.pay_missed` | A stipend not paid in full, × the share missing (ECO-19) *(proposed, market overhaul)* | −10 |
| `deed.forsworn` | A vassal left it: its old lord's and leader's opinion of the governor (FAC-11) *(proposed, enclave round)* | −40 |
| `vote.enabled` | FAC-18, FAC-19: false, the capturer keeps every conquest and the leader never overrules *(proposed, ambition round)* | true |
| `ambition.share_floor`, `ambition.opinion_scale` | FAC-20: ambition is ((share − floor) / (0.5 − floor))² above the floor × exp(−opinion / scale) × (0.5 + risk), share being the branch's part of the faction's power *(proposed, ambition round)* | 0.3, 25 |
| `ambition.rebel_scale` | FAC-20: a lord's weekly chance of rebelling is this × its ambition; 0 off. 0.002 gave about 24 rebellions a run *(proposed, ambition round part 3)* | 0.0002 |
| `fealty.cascade` | Tribute cascades (FAC-6) | true |
| `fealty.tribute_norm`, `fealty.faction_norm` | The customary tribute and faction tax: where rates start, and what opinion measures a rate against (FAC-6, FAC-21) *(proposed, tax round; replace `fealty.tribute_rate` 0.25 and `fealty.faction_tax` 0; the faction's was 0.1 until its treasury, FAC-23)* | 0.15, 0.15 |
| `fealty.rate_step`, `fealty.rate_min`, `fealty.rate_max` | How far a collector moves a rate in a month, and its bounds (FAC-6, FAC-21) | 0.05, 0, 0.5 |
| `fealty.safe_opinion`, `fealty.foresight_months` | A collector raises a rate only while it foresees the payer's opinion of it, this many months on, at least this (SYS-11) *(proposed, tax round; replaces `fealty.raise_opinion`)* | −15, 12 |
| `fealty.full_months` | A faction's treasury is full at this many months of its tax at the norm: what the tax, the war vote and the price of peace weigh it against (FAC-23, SYS-11) *(proposed, faction treasury)* | 6 |
| `fealty.risk_share` | A root raises the faction tax only with at most this share of its members' income at members it foresees below `fealty.safe_opinion` (SYS-11) *(proposed, tax round)* | 0.1 |
| `fealty.room_floor` | The least share of income a planet is taken to have left when a rate is weighed against its norm (SYS-11) *(proposed, tax round)* | 0.1 |
| `fealty.defect_opinion`, `fealty.defect_weeks` | Defection threshold and duration | −30, 8 |
| `fealty.threat_days`, `fealty.rival_opinion` | How near a faction counts as a neighbour, and the least it and a newcomer may think of each other (FAC-11) *(proposed; enclave round, from 20)* *(proposed, from 10 on 2026-12-25: the same planets as before, on a Lattice half as fast)* *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 13, −10 |
| `fealty.alone_share`, `fealty.w_protect` | A branch stands alone with this share of the strongest neighbour's strength; what a faction's strength is worth to a newcomer, in opinion (FAC-11) *(proposed, enclave round)* | 0.3, 20 |
| `fealty.petition_planets`, `fealty.petition_p` | The largest faction that asks to join another, and its weekly chance (FAC-24) *(proposed, enclave round)* | 4, 0.1 |
| `fealty.w_favor`, `fealty.capture_bonus` | Keep-or-grant and governor choice weights. *(proposed, roles round: built)* The capture bonus is added to fitness (SYS-22), whose terms run about 0 to 1, so it's 0.3 (it was 30 on the old reputation + opinion score) | 1, 0.3 |
| `pod.death_p` | Out-of-range pod death chance *(duty round: was 0.05, and two characters in three died in five years)* | 0.01 |

## War (DIP, MIL, SYS-12 to SYS-14)

| Key | Meaning | Start |
|---|---|---|
| `dip.neighbour_days` | Travel days within which factions border *(proposed, from 3 on 2026-12-25: the same planets as before, on a Lattice half as fast)* *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 4.7 |
| `dip.w_idle`, `dip.w_targets`, `dip.w_strength`, `dip.w_peace`, `dip.w_wars`, `dip.w_losses` | War vote weights *(proposed; Phase A round 1, from 0.2, 0.3, 1, 0.5, 1.5, 0.5; hold round, targets from 0.05)* | 0.1, 0.15, 0.1, 0.5, 1.5, 0.5 |
| `dip.vote_means`, `dip.raid_worth` | A lord's vote counts the enemy planets it could take, by its own reckoning of an armada, and its other reasons only as far as there's something to gain; the raiding of those near it counts at this share of their income (DIP-4) *(proposed, hold round)* | true, 0.1 |
| `dip.strength_per_planet` | A war vote compares strength per planet, not the whole faction's (DIP-4) *(proposed, per-planet round)* | true |
| `dip.w_giant`, `dip.giant_ratio` | How far a faction much stronger than the next draws the others' votes to it and away from each other, and how many times as strong it must be; full at twice that (DIP-8) *(proposed, giant round)* | 0.3, 1.1 |
| `dip.border_days`, `dip.declare_threshold` | War vote reach and threshold *(threshold proposed; enclave round, from 1; hold round, from 1.5)* *(proposed, from 5 on 2026-12-25: the same planets as before, on a Lattice half as fast)* *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 8.1, 0.3 |
| `dip.w_treasury` | How full the faction's treasury is votes on war: × (fill − 1), up to `budget.hoard_cap` (DIP-4, FAC-23) *(proposed, faction treasury; was a governor's own money, 0.3)* | 1 |
| `dip.chest_months` | A governor with more money of its own than this many months' hire of a fleet like its own is restless at peace (FAC-19) | 3 |
| `dip.talk_days` | Days between peace talks, × 0.5 to 1.5 (DIP-3) *(proposed, peace round)* | 7 |
| `dip.price_strength`, `dip.price_demand`, `dip.price_vote`, `dip.price_drift` | The price of peace (SYS-12): being outmatched, the declarer's demand, its vote, and a month at war *(proposed, peace round; with the next two, replace `dip.s_*`, `dip.sue_threshold`, `dip.hope_*` and `dip.tribute_rate`)* | 0.3, 0.2, 0.05, 0.06 |
| `dip.price_planets`, `dip.price_power`, `dip.price_sieges`, `dip.price_empty`, `dip.gain_weight` | The price's results: shares of planets and power lost and planets besieged, how empty the faction's treasury is (FAC-23), and how much the enemy's losses count *(proposed, peace round)* | 1, 0.4, 0.2, 0.3, 0.5 |
| `dip.price_taken`, `dip.taken_halflife_months` | Planets taken keep the taker fighting, halving this often *(proposed, peace round)* | 2, 2 |
| `dip.min_war_days` | No peace talks before this (DIP-3) *(proposed, round 2)* | 30 |
| `dip.ceasefire_days` | A ceasefire's length (DIP-2) | 90 |
| `army.muster_days`, `army.detour_ratio` | Muster timeout, detour budget | 14, 0.15 |
| `army.min_win` | MIL-9: a campaign is planned only at this believed chance of winning or more *(proposed, wealth round)* | 0.5 |
| `combat.lethality` | Power lost per round per enemy power | 0.05 |
| `combat.noise` | Randomness per round | 0.3 |
| `combat.retreat_base`, `combat.retreat_risk` | Army decisions and bounty hunts: hold while own ÷ enemy is at least `base − risk × this` | 0.6, 0.4 |
| `combat.retreat_loss`, `combat.cargo_destroyed` | What a defeat is estimated to cost (and a hunter's retreat loss), cargo destroyed | 0.2, 0.3 |
| `combat.stand`, `combat.stand_risk` | Rules of engagement: a side attacks while own ÷ enemy is at least `stand − stand_risk × (risk − 0.5)`, less the bonuses below (SYS-14) *(proposed, engagement round)* | 0.7, 0.4 |
| `combat.rout` | Below the stand point less `stand − rout`, a side routs (SYS-14) *(proposed, engagement round)* | 0.4 |
| `combat.home_bonus`, `combat.slow_bonus` | Taken off the stand point in its own faction's space; and `slow_bonus × (1 − chance of getting away)` (SYS-14) *(proposed, engagement round)* | 0.15, 0.3 |
| `combat.retreat_fire`, `combat.retreat_escape` | A retreating side fires at this share, and gets away at this share of its chance (SYS-14) *(proposed, engagement round)* | 0.5, 0.5 |
| `combat.escape_power` | A retreating fleet gets away with (its speed ÷ its fastest armed pursuer's)^this, at most 1 (SYS-14) *(proposed, escape round)* | 3 |
| `combat.disable_p` | Chance a ship removed in battle is disabled instead, a prize for the winners (SYS-14) *(proposed, escape round)* | 0.5 |
| `defence.per_level`, `defence.repair_parts` | Defence a level of either layer gives, and parts a unit of health takes to repair (MIL-25) *(proposed, market overhaul; armada round, was 6, 50)* | 24, 12.5 |
| `defence.regen` | Share of a layer's full health rebuilt a day, when not besieged, as far as its parts reach *(proposed, MS-5; parts since the siege round)* | 0.05 |
| `defence.station_health`, `defence.station_fire` | The stations' health and fire per unit (MIL-5) *(proposed, siege round)* | 1, 1.5 |
| `defence.planet_health`, `defence.planet_fire` | The planetary defences' health and fire per unit (MIL-5) *(proposed, siege round)* | 2, 0.25 |
| `defence.pace` | Most of a layer's full health a siege takes a day, at overwhelming odds (MIL-10) *(proposed, siege round)* | 0.25 |
| `defence.cover_whole`, `defence.cover_bare` | Share of a fight's losses that fleets holding a besieged planet take, with its defences whole and with none left (MIL-10) *(proposed, hold round)* | 0.25, 0.5 |
| `defence.cover_fire`, `defence.cover_room` | Share of their strength they fire from under cover; the fleet strength that fits, × what the defences fire (MIL-10) *(proposed, hold round)* | 0.5, 1 |
| `project.defence_first`, `project.defence_step` | Work in a first level of stations or planetary defences at the free rate, and this much more for each level after (PRD-21, MIL-25) *(armada round, part 4; was as below)* | 30, 270 |
| `project.repair` | Work in putting back a level of defences that a siege destroyed, at the free rate (PRD-21, MIL-10) *(proposed, 2026-12-26)* | 60 |
| `project.first_days`, `project.step`, `project.max_speed` | Work in an economic project's first level at the free rate, × this for each level after, and the most free rates it builds at (PRD-21) *(proposed, market overhaul)* | 180, 1.5, 10 |
| `project.parts`, `project.share`, `project.drawdown_months` | Parts a paid day of work takes, the share of income after bills and upkeep put in, and the months over which treasury beyond the reserve goes in too (PRD-21) *(armada round, share was 0.3)* | 50, 1, 3 |
| `project.industry`, `project.works` | Productivity a level of industry gives, and joy from the same luxuries a level of public works (PRD-21) *(industry was 0.02)* | 0.03, 0.05 |
| `project.constabulary` | Order a level gives (PRD-21, PRD-22) *(proposed, order round)* | 0.02 |
| `project.train`, `project.train_max`, `project.train_labour` | Efficiency a new capability adds at the floor, its ceiling, and the share of labour it's reckoned on (PRD-21) | 0.12, 0.6, 0.25 |
| `project.abundant_price`, `project.abundant_days` | An input is abundant at this share of base price within this many days (PRD-21) | 0.6, 5 |
| `project.pirate_rate` | A pirate planet's rate of work (MIL-25) | 0.5 |
| `project.start`, `project.start_vassal`, `project.start_lord_max`, `project.start_capital` | Defence levels at the start: anyone's, more for each vassal, the most for a lord, a capital's (MIL-25) | 5, 2, 10, 16 |
| `budget.hoard`, `budget.reserve_months`, `budget.hoard_cap` | The reserve is `reserve_months` of net income, tribute received included; money beyond it raises defence values by up to hoard × cap, and the war vote, prices and the war chest read it (SYS-5, DIP-4, PRD-10) *(proposed, round 3; the reserve in months of net income since the reserve round, 6 of running costs before)* | 1, 4, 3 |
| `budget.keep_months` | SYS-5: defence under threat (tier 2) may spend the treasury less this many months, × 2 (1 − risk tolerance), of the planet's running costs *(proposed, court round)* | 1 |
| `budget.drawdown_months` | Upkeep and growth (tiers 3 and 4) come out of income after bills plus (treasury − reserve) over this many months: spare money drawn down, or a shortfall refilled; the budget also sizes and values its options on income plus spare treasury over this many months; 0, income only (SYS-5) *(proposed, money round; refill since the reserve round)* | 12 |
| `budget.savings_months`, `budget.war_drawdown_months` | At peace a planet saves this many months of net income before it grows; at war it spends what's above its reserve over this many months (SYS-5) *(proposed, wealth round)* | 12, 3 |
| `value.blockade_months`, `value.retake_months` | Blockading an enemy's gate, and retaking one's own, are worth this many months of the income of the planets it serves (MIL-17) *(proposed, round 2)* | 8, 8 |
| `blockade.enabled`, `blockade.defence_share`, `blockade.hold_days` | Gate attacks on or off; a gate's static defence against its holder's; how long the captor's army garrisons it (MIL-17) *(proposed, round 2)* | true, 0.7, 30 |
| `value.war_mult`, `value.border_mult` | Defence is worth `1 + war_mult` at war, `+ border_mult` with an enemy planet within `dip.border_days` *(proposed, MS-5)* | 2, 1 |
| `value.pirate_mult` | And `+ pirate_mult` × its sector's believed risk, up to `hunt.risk_max`, from `hunt.fleet_risk` up (MIL-5, PIR-23) *(proposed, duty round)* | 0.5 |
| `value.security_unit` | Policing is bought in units of this much a month *(proposed, MS-5; static defence used it until round 3)* | 1,000 |
| `value.invade_months`, `value.gate_months`, `value.aftermath_months` | A planet taken is worth this many months of its income, more for a gate holder, less rebuilding *(proposed; round 2 raised aftermath from 2)* | 12, 6, 8 |
| `value.fear_months` | MIL-6: at war, a commander is worth the planet it helps keep, over this many months *(proposed, armada round)* | 6 |
| `value.protect` | Keep or grant: protection cost per day of travel from the keeper *(proposed, MS-5; from 0.1 on 2026-12-25, for a Lattice half as fast)* *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 0.067 |
| `capture.happiness_drop`, `capture.stock_loss`, `capture.pop_loss` | Capture effects (FAC-10): happiness lost (round 3: subtracted, was a share), stock and population shares lost | 0.4, 0.5, 0.05 |
| `capture.order` | What a captured planet's order falls to, unless it's lower already (FAC-10, PRD-22) *(proposed, garrison round; was `capture.order_kept`, a share of it)* | 0.25 |
| `capture.stay_min`, `capture.stay_max` | Days an armada stays on to cover a planet it took: the least, for a worthless one, and the most; the usual planet is halfway. A most of 0: it doesn't stay (MIL-12) *(armada round, part 3; replaces `capture.hold_days`)* | 7, 28 |
| `capture.stay_noise` | That stay is up to this share longer or shorter, within the two above (MIL-12) *(armada round, part 3)* | 0.25 |
| `capture.defence_kept` | Share of its full planetary defences a captured planet gets back (MIL-12) *(proposed, siege round)* | 0.1 |
| `capture.levels_kept` | Share of its stations' and planetary defences' levels a captured planet keeps, rounded up (PRD-21, MIL-12) *(proposed, market overhaul; stations since the hold round)* | 0.5 |
| `bounty.share` | The root pays this share of an enemy ship's price to the commander whose fleet destroyed it (MIL-18) *(proposed, war and fealty round: built)* *(duty round: was 0.25, and a third went unpaid)* | 0.12 |
| `bounty.planet_months`, `bounty.gate_months` | The root owes an armada this many months of the income of a planet it takes, or of the planets a gate serves (MIL-28) *(proposed, armada round)* | 0.5, 0.25 |
| `spoils.per_prosperity` | A captured planet yields this × population × productivity from its treasury, split by power × days in the siege (MIL-19). About half a month of a typical planet's gross income *(proposed, war and fealty round: built)* | 400 |
| `spoils.treasury_share` | Or this share of a captured planet's treasury, if more (MIL-19); targets and the war vote count the spoils *(proposed, wealth round)* | 0.5 |

## Information, piracy, suspicion (INF, PIR, SYS-15 to SYS-17, SYS-19)

| Key | Meaning | Start |
|---|---|---|
| `courier.interval_days`, `courier.run_cost` | Automated courier cadence and cost | 7, 50 |
| `courier.mission_share` | Share of runs posted as courier missions instead (INF-8) *(proposed, MS-3)* | 0.25 |
| `scout.min_combat`, `scout.stale_days` | Combat power a scout mission needs; a root scouts outside markets it hasn't heard of for this long *(proposed, MS-3)* | 1, 60 |
| `knowledge.memory_days` | A price fact older than this is forgotten, weekly (INF-5); 0 keeps them all *(proposed, economy round)* | 60 |
| `space.detect_range` | Detection range in open space, sector widths (the rendered 4 km) *(proposed, MS-3)* *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 0.3125 |
| `space.meet_cooldown_hours` | A character shares in open space at most this often *(proposed, MS-3)*; a spy is exposed to enemy ships at most this often (SYS-17) | 6 |
| `scout.threat_days` | Threat range that triggers scouting | 7 |
| `scout.system_broadcast` | A sighting is known at once across the faction's planets in the system, and to its members docked there (INF-8) *(proposed, broadcast round)* | true |
| `scout.sweep_pay` | A border scout's pay per sector width of its whole sweep, found or not (INF-9) *(proposed, sweep round; rush round: was 1000)* | 750 |
| `scout.sworn_share`, `scout.term_months` | A sworn scout's own sweeps pay this share of `scout.sweep_pay`; its minimum term in months (INF-9) *(proposed, sweep round)* | 0.5, 3 |
| `scout.sweep_reach` | A sweep's sectors are the two enemy-held ones nearest, with centres within this many sector widths (INF-9) *(proposed, sweep round)* | 3 |
| `risk.window`, `risk.presence`, `risk.clear` | Risk average and weights (SYS-19); presence is per hostile ship-day, clear per patrol day | 30, 0.2, 0.5 |
| `risk.ambush`, `risk.slip` | Chance a day × the sector's risk that unnamed pirates set on a loaded ship, and the chance a round to get away for one of `travel.space_speed`; others by speed, as `combat.escape_power` (PIR-20) *(proposed, enclave round)* | 0.01, 0.3 |
| `space.engage_p`, `space.evade` | Chance an hour a hostile in range is engaged; the share of it a faster quarry escapes, × its speed edge. Rolled per step so the step size doesn't change them *(proposed, MS-5; per hour since the economy round)* | 0.984375, 0.07 |
| `raid.enabled`, `raid.share`, `raid.days`, `raid.standoff` | Raiding at war: on (EXP-1 switches it off), the weekly chance a spare commander is sent, days held, distance short of the enemy planet in sector widths *(proposed, MS-5; escape round: only off the network, else it waits on the planet's gate lane; boost lane round: at the gate)* *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | true, 0.3, 10, 0.1875 |
| `raid.seat`, `raid.seat_share` | EXP-1, CHK-15: the faction founded at this starting seat (index into the seats of power, GEN-8; `planets.csv` gives each seat's index) raids at `seat_share` instead of `raid.share`; -1 none *(proposed, economy round)* | -1, 0 |
| `escort.rate` | What an escort asks per combat power per day of the trip *(proposed, MS-5)* | 20 |
| `escort.retainer_months` | TRD-19: a merchant keeps a guard on retainer only with this many months of its wage (a commander's stipend) above its reserve; 0 never *(proposed, commander path round)* | 3 |
| `security.risk_post`, `security.days`, `security.pay` | A planet whose sector's believed risk passes this posts a patrol of this many days, at this pay a day *(proposed, MS-5)* | 0.5, 10, 200 |
| `security.alarm_hours`, `security.alarm_days` | A gate dark this long gets a patrol from its holder, which waits at the gate at most this many days (WLD-9) *(proposed, boost lane round; alarm round: at once, was 12 h)* | 0, 3 |
| `security.alarm_send_days` | An alarm untaken this long: the holder sends its strongest sworn commander at home (WLD-9) *(proposed, alarm round)* | 2 |
| `security.alarm_pay` | The flat fee to reopen a dark gate, paid if it's lit when the patrol is home (WLD-9) *(proposed, alarm round)* | 500 |
| `pirate.habit`, `pirate.habit_days` | Demand a full contraband habit adds, in full uses, and how long it takes to build or fade (PRD-6) *(proposed, market overhaul)* | 1, 180 |
| `pirate.cost_mult` | Pirate planet operating cost multiplier | 0.3 |
| `pirate.turn_all` | EXP-9's switch: every broke commander who knows a pirate planet turns pirate, instead of by `pirate.turn_min_risk` and `pirate.turn_p` | false |
| `pirate.turn_min_risk`, `pirate.turn_p` | PIR-4: only a character this bold or bolder is ever tempted; it turns with chance `turn_p` × risk tolerance, weighed once a broke spell *(proposed, tuning pass part 4; was risk tolerance, rolled daily)* | 0.5, 0.5 |
| `pirate.fall`, `pirate.fall_min` | PIR-17: a fall is worth (credits + fleet) below 1 − `fall` of a peak of at least `fall_min` *(proposed, pirate round)* | 0.6, 100,000 |
| `pirate.fall_p` | PIR-17: × risk tolerance, the one chance a fall gives to turn pirate, for those at least `pirate.turn_min_risk` bold *(proposed, pirate round)* | 0.3 |
| `pirate.outfit` | PIR-17: the gunboats a haven gives a fallen recruit, worth this share of its peak, free (PIR-18) *(proposed, pirate round)* | 0.5 |
| `pirate.attack_odds` | PIR-16, *experimental*: a pirate attacks only prey (with its escort) whose combat is at most its own ÷ this; 0 attacks anyone below neutral *(pirate round: 1 tripled the pirate population and cut pirate deaths by two thirds; off pending the human)* | 0 |
| `pirate.stand` | Taken off a pirate's stand point once it's in a fight, so it stands against worse odds (SYS-14, PIR-16) *(proposed, stand round)* | 0.35 |
| `pirate.refit_days` | PIR-18: days each ship of a beaten pirate's fleet takes to replace, one at a time *(quitting round; was 2 for the whole fleet)* | 7 |
| `pirate.rich_targets` | PIR-16: raid targets weighted by the planet's income rather than its population *(proposed, wealth round)* | true |
| `pirate.range_days` | How far pirates go raiding, in days of open space at the reference speed *(proposed, MS-6)* *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 16 |
| `pirate.commanders` | Pirate commanders at each starting pirate planet (GEN-9) *(proposed, MS-6)* | 2 |
| `space.engage_cooldown_hours` | After a fight in open space, neither side is engaged again for this long *(proposed, MS-6)* | 12 |
| `pirate.salary` | Pirate stipend ÷ lawful stipend | 0.6 |
| `pirate.need_fill`, `pirate.surplus_fill` | Fills that trigger pirate missions | 0.5, 1.2 |
| `pirate.smuggler_risk` | Risk tolerance above which NPCs smuggle | 0.7 |
| `pirate.contraband_price`, `pirate.demand_cap` | What a lawful population pays with none put by *(smuggler round: falls to 0 as it fills up)*, and demand cap | base × 1.5, 0.3 per thousand |
| `pirate.home`, `pirate.patrol`, `pirate.raid`, `pirate.patrol_range` | PIR-22: how a haven's commanders split their weeks, by weight, hunger adding to raids; and how far they patrol, in sector widths *(proposed, pirate fleet round; was `raid.share` a week raiding)* | 0.4, 0.3, 0.3, 1.5 |
| `pirate.fleet_spend` | PIR-22: the share of its treasury above its reserve a haven puts into its commanders' ships a week *(proposed, pirate fleet round)* | 0.1 |
| `pirate.refit_cost` | PIR-18: the share of a lost ship's price its haven pays, from money above its reserve, to give it back; 0 free *(pirate fleet round; was free)* | 1 |
| `pirate.stash_days`, `pirate.merchants`, `pirate.dump` | How many days of contraband people put by (PRD-6); whether bold independent merchants trade in it, and the least they sell it for, × base (PIR-21) *(proposed, smuggler round)* | 15, true, 0.25 |
| `pirel.accept`, `pirel.success`, `pirel.fail`, `pirel.rest`, `pirel.fade` | Pirate relation (PIR-9) | to 0, +15, to −50, −50, 0.02 |
| `pirate.legal_bonus` | A legal-goods run's pay per unit delivered, on top of the sale *(proposed, MS-6)* | 5 |
| `pirate.tribute_cargo`, `pirate.tribute_ships` | What pirates ask to leave a ship alone: these shares of its cargo at base prices and of its ships' price (PIR-25) *(proposed, 2026-12-30)* | 0.04, 0.01 |
| `pirate.tribute_days` | And how many days that buys; 0: they don't ask *(the human's: a week)* | 7 |
| `pirate.tribute_sure` | × the chance that they have it if it runs: how often they attack without asking (PIR-25) *(2026-12-30)* | 1 |
| `sus.detect`, `sus.war`, `sus.police_per_unit` | A planet's detection = detect × (1 + police_per_unit per `value.security_unit` of monthly policing + war when at war) *(proposed, court round; replaces `sus.inspect_base` 0.05)* | 0.05, 0.5, 0.5 |
| `sus.ship` | Detection by a ship of the faction a spy is spying on, met in open space (SYS-17) *(proposed, court round)* | 0.03 |
| `sus.pirate` | Suspicion per point of pirate relation above neutral, at each exposure (SYS-17) *(proposed, court round; was 0.2 on the old meter)* | 0.0005 |
| ~~`sus.find_base`, `sus.scale`, `sus.contraband`, `sus.trade`, `sus.caught`, `sus.fade`~~ | Removed with the per-faction meter in the court round (SYS-17) | |
| `sus.police_effect` | Budget value of policing: × the share of income contraband costs *(proposed, MS-6)* | 2 |
| `sus.no_trade`, `sus.muster` | Suspicion for a spy that bought nothing for cover, and for one lingering where an army is forming (INF-14) *(proposed, court round; were 15 and 10 on the old meter)* | 0.05, 0.05 |
| `sus.lattice` | Chance the Authority finds contraband on a ship boarding the Lattice, less its stealth; once a trip (PIR-14) *(proposed, giant round)* | 0.08 |
| `stealth.gain`, `stealth.max`, `stealth.hull` | INF-14: stealth grows by gain × (1 − stealth ÷ max) with each exposure survived; a fleet of courier hulls adds hull (OPN-44) *(proposed, court round)* | 0.005, 0.03, 0.01 |
| `spy.enabled` | EXP-4's switch | true |
| `spy.range_days`, `spy.pay`, `spy.copy_mult` | How far a spy job reaches; its pay a day of the round trip, and × copy_mult to copy data (SYS-17) *(proposed, court round; replaces `spy.salary` 500 and `spy.value` 0.005)* *(proposed, from 10 on 2026-12-25: the same planets as before, on a Lattice half as fast)* *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 13, 50, 2 |
| `spy.share` | The payer's monthly spy allowance at war, of its own income, × threat × (1 − risk ÷ 2) (SYS-17) *(proposed, court round; replaces the weekly chance of 1 − risk)* | 0.1 |
| `deed.caught` | Opinion change when a governor's inspection catches someone (INF-14) *(proposed, MS-6)* | −20 |

## World generation (GEN)

| Key | Meaning | Start |
|---|---|---|
| `gen.width`, `gen.height` | Map size | dev 6×8, v1 10×15 |
| `gen.planets` | Target planet count *(2026-12-26; v1 was 100)* | dev 30, v1 120 |
| `gen.system_sizes` | How often a system has one planet, two, three, four (WLD-4) *(2026-12-26)* | dev 1, 1, 1, 1; v1 0.65, 0.23, 0.09, 0.03 |
| `gen.regions`, `gen.seats` | Culture regions, seats of power | dev 3 and 3 |
| `gen.fringe_share` | Share of systems off the network, enclaves and their like included *(2026-12-26; v1 was 0.15)* | dev 0.15, v1 0.5 |
| `gen.fringe_random` | How much chance there is in which, against 1 for the map's edge and 0.5 for a region border *(2026-12-26)* | dev 0.5, v1 1.5 |
| `gen.fringe_small` | How much less likely each of its planets makes it *(2026-12-26)* | dev 0, v1 0.3 |
| `gen.lattice_ring` | The fewest interchanges for the Lattice to have its big loop (GEN-4) | 6 |
| `gen.lattice_loops` | Shortcuts at most, as a share of interchanges *(2026-12-26; was 0.3, extra edges beyond a spanning tree)* | 0.15 |
| `gen.lattice_detour` | How many times longer a stretch of the big loop may get to take in one more interchange | 1.4 |
| `gen.lattice_angle` | The least angle two roads meet at, degrees, where there's a choice | 55 |
| `gen.gate_distance`, `gen.gate_spread` | A group's gate from its holder: median in sector widths, log-normal spread (WLD-4) *(proposed, escape round; was beside it; boost lane round: 0.2, was 0.08)* *(2026-12-30, for sectors 20% smaller and a Lattice 10% shorter)* | 0.25, 0.5 |
| `gen.min_producers` | Producers at medium or better per life-support good per region | 2 |
| `gen.min_chain_producers` | Producers at any tier of each raw across its home regions and of each refined and manufactured good across the world (PRD-8) *(proposed, supply-chain round: a development world hasn't the slots for 2 at medium)* | 1 |
| `gen.role_extract`, `gen.role_refine`, `gen.role_make` | Each role's share of the world's people, relative to each other, the fringe's extractors counted (PRD-17, GEN-6) *(proposed, supply-chain round; 0.4, 0.3, 0.3 of each region's network planets until part 4)* *(deposit round: makers halved, so with four luxuries mined the makers left earn the most a head, PRD-17)* | 1, 1, 0.5 |
| `gen.independent_share`, `gen.pirate_planets` | Starting independents and pirate planets | 0.1, 2 |
| `gen.enclaves`, `gen.enclave_min`, `gen.enclave_max` | Pirate enclaves and the planets in each (WLD-23) *(proposed, enclave round)* | 0 (v1: 3), 2, 5 |
| `gen.lode_min`, `gen.lode_max` | Planets in the lode beside each (WLD-23) *(proposed, enclave round)* | 1, 4 |
| `gen.lane_edge` | How far inside its sector's edge the lane to a planet off the Lattice starts, sector widths (WLD-26); 0, no such lanes *(2026-12-30)* | 0 (v1: 0.08) |
| `gen.gate_lanes`, `gen.far_lanes` | How many of the places that could have a hop lane do: in systems on the Lattice, and off it (WLD-26) *(2026-12-30, the human's)* | 1, 1 (v1: 0.6, 0.4) |
| `gen.lode_clear` | Sector widths round a lode that the Lattice keeps out of, where it can (WLD-23); 0, it doesn't *(2026-12-30)* | 0 (v1: 2) |
| `gen.remotes`, `gen.remote_pop` | Lone remote planets, and a poor one's people against a planet's (WLD-24) *(proposed, enclave round)* | 0 (v1: 3), 0.3 |
| `gen.remote_rich` | One to this many of the remotes, drawn, mine a raw at their best and keep all their people (WLD-24); 0, none *(quitting round; was a luxury no enclave has)* | 2 |
| `gen.mixed_share` | Systems beside another region that hold both cultures (WLD-16) *(proposed, enclave round)*; not with `gen.cultures` | 0 (v1: ~~0.4~~ 0) |
| `gen.cultures` | Cultures round the Authority's core (WLD-27, GEN-2); `gen.regions` is then one more. 0: regions grown from seeds *(culture round)* | 0 (v1: 3) |
| `gen.core_radius` | Sector widths from the map's middle that are the core (WLD-27) | 1.6 |
| `gen.gap_width`, `gen.gap_wander` | How wide the gap between two cultures is, sector widths, and how many degrees either way its line is off an even share (WLD-27) | 1, 12 |
| `gen.border_band`, `gen.border_band_edge` | Along a border between two cultures, the most sectors across that the band is where neither has half the people (WLD-28): by the map's middle, and at its rim. From place to place it's anything from nothing up to that. The human's figures *(2026-12-31)* | 1, 2 |
| `gen.core_planets` | Planets in the core, moons included, at the least (WLD-27) | 8 |
| `gen.gap_planets` | An independent system in a gap has one to this many planets (WLD-24) | 3 |
| `gen.lode_pirates` | The pirates beside a culture's lode have one to this many planets; 0, none (WLD-23) | 2 |
| `gen.commanders_per_income` | Starting combat power sworn to a governor per credit of its planet's monthly income (GEN-9) *(proposed, MS-4)* | 0.00001 |
| `gen.established` | Share of the bottom rung that starts with a fleet (GEN-9) *(rush round)* | 0 (v1: 0.35) |
| `gen.established_class` | What they fly, relative to each other, in the order of `ship.<class>` *(rush round; thirteen since 2026-12-27)* | 0, 2, 2, 4, 2, 4, 2, 2, 1, 2, 2, 0.5, 0 |
| `gen.commander_warships` | Seeded commanders who start in a warship, not a gunboat (MIL-30) *(2026-12-26; replaces `gen.governor_ships`)* | 0.25 |
| `gen.start_treasury`, `gen.warmup_days` | Starting treasury, credits per thousand people *(price round)*; warm-up | 300, 180 |
| `gen.moon_share` | Share of planets with one to three moons (WLD-4) | 0.25 |
| `gen.max_bodies` | The most planets and moons in one system (WLD-4) *(2027-01-01, the human's; the number the assistant's)* | 16, which is no limit (v1: 5) |
| `gen.split_planets` | Planets in a system that make it two groups (GEN-3) *(proposed, MS-2)* | 4 |
| `gen.pop_median` | Median starting population, thousands (GEN-3) *(proposed, MS-2)* | 1,000 |
| `gen.pop_spread`, `gen.region_pop_spread` | Log-normal spread per planet and per region *(proposed, MS-2)* | 0.8, 0.3 |
| `gen.moon_pop` | A moon's population against a planet's *(proposed, MS-2)* | 0.3 |
| `gen.start_happiness` | Starting happiness (GEN-10) *(proposed, MS-2; round 3: 0, neutral, was 0.5)* | 0 |
| `gen.weight_spread`, `gen.favour_mult` | Region production weights `1 ± spread`, and the multiplier for a region's favoured life-support good and its home luxuries (GEN-6) *(proposed, MS-2)* | 0.5, 3 |
| `gen.home_regions`, `gen.away`, `gen.fringe_ls_mult` | Home regions per regional raw; a raw's weight away from home; fringe planets' weight for life support (GEN-6) *(proposed, round 3, for the luxuries: a fringe luxury weight of 5, with life support at 1, starved most fringe planets to a tenth)* *(supply-chain round: were `gen.lux_home_regions`, `gen.lux_away`, `gen.fringe_lux_mult`)* *(deposit round: `gen.fringe_raw_mult` 2, the fringe's weight for exotics, removed with them)* | 2, 0.1, 3 |
