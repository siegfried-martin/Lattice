# Systems (SYS)

Each system's state, step and starting formulas, citing the design rules it implements.
Every constant is a tunable (`tunables.md`); names in `code` are config keys. Where the
design leaves a mechanism open, the formula here is a working default and is tagged
`proposed`.

Notation: `N` population, `H` happiness (signed, 0 neutral; SYS-1), `P` productivity, `g` a good, `p` a
planet, `c` a character. Rates are per game day unless noted.

## Economy

### SYS-1 Population and consumption `v1`

*Implements:* PRD-2, PRD-3, PRD-4, PRD-5, ECO-1. *Cadence:* daily.

*(proposed, price round: built)* **The day in two purses** (ECO-17, ECO-18, PRD-20),
replacing the free meal, the grant, the variety rules and appetite below:

1. What's made goes into the citizens' stock and its inputs come out of it. Nobody pays: it's
   theirs already.
2. They eat life support from the stock, up to need.
3. Production tax = `econ.levy` × max(0, what they made − its inputs − the life support they
   ate), each at today's price, and never more than the money they have.
4. `lux.eat_share` of the luxury stock is used. Joy = Σ potency × ln(1 + used ÷ need).
5. Happiness settles toward `happy.base` + `happy.lux` × joy − hunger (PRD-4).
6. Growth = `pop.growth_rate` × clamp(H ÷ `pop.full_happy`, 0, 1) × clamp((order − `civil.grow_none`) ÷
   (`civil.grow_full` − `civil.grow_none`), 0, 1) × the governor's factor. A
   shortfall of life support shrinks the population instead. Unhappy people leave by ship.

7. Order settles, and productivity follows (below).

New money goes to the citizens, per head, once a day (ECO-1).

*(order round: built)* **Order** (PRD-22), daily; ρ is the sector's risk, C recent contraband per thousand, F the faction's
planets, D what its defences fire now and D₅ what `civil.defence_levels` of each would, W the combat power of the fleets
holding it, governor's and garrisoning armies' included:

```
O*  = civil.base − civil.risk × ρ ÷ (ρ + 1) − civil.contraband × C
      − civil.enemies if an enemy planet is within dip.border_days
      − civil.size × max(0, F − civil.size_free) − civil.crowd × log2(1 + (N ÷ pop.crowding)²)
      + civil.defence × (2D ÷ (D + D₅) − 1) + civil.fleet × W ÷ (W + civil.fleet_half)
      + civil.culture if the leader is of its culture + project.constabulary × level          clamped to 0 to 1
O  += (O* − O) ÷ civil.settle_days
P   = max(civil.floor, F(H) × industry × O)
capture   O  = min(O, capture.order)
```

- A pirate planet's leaves out risk, enemies, size and culture.
- **What order is worth to a governor** a month, for its budget (each commander's marginal W, SYS-5) and its projects: the
  levy it adds, and `value.invade_months` of the planet's income × the revolts a month it saves. A commander also counts the
  revolts its fleet holds down by being there *(garrison round)*, and while a planet may revolt its commanders are paid for as under
  threat (tier 2).

*(proposed, round 3: built)* Happiness is signed, 0 neutral, with no clamp (PRD-4).

*(proposed, money round: built)* The population eats from the stock and pays nothing
(ECO-2); new money is the grant (ECO-1).

- Productivity scales output (SYS-2); it doesn't scale money.
- Income (the credit limit's and the budget's, SYS-3, SYS-5) is the grant plus sales to
  traders plus the tax; the starting income estimate is the grant.
- *Sizing:* in part 7's runs population spending created about 4.2M a day across about
  102 planets, close to what sinks took, so `econ.grant` starts at 40,000.
- *Before the money round,* the population had a budget of `N × econ.wage × P`, new
  money, and bought life support, contraband and luxuries at the ask within it.

*(proposed, money round part 6; gone since the price round)* The grant was per head, and size
wasted life support. The growth and need lines below are the record of that.

```
treasury  += econ.grant + econ.grant_per_capita × N  daily, new money (ECO-1; part 6: per head)
need_g     = N × good.consumption[g] × (1 + (N / pop.crowding)²)   for food, water, oxygen (part 6)
eat_g      = min(stock_g, need_g)                     no budget, no price
shortfall  = max over life support of (1 − eat_g / need_g)

if shortfall > 0:   N −= N × pop.shrink_rate × shortfall
else:               lux    = min(1, Σ_l use_l / lux_need / pop.full_lux)       (production round)
                    net    = lux − (N / pop.crowding)²
                    N += N × pop.growth_rate × max(net, −1) × (growth_factor × G(H) if net > 0, else 1)

pirate     eat_stims = min(stock, N × consumption × craving(H), pirate.demand_cap × N)

lux_need   = happy.need × N                           per luxury
fill_l     = stock_l / reserve_l
use_l      = min(stock_l, lux_need × min(fill_l, lux.max_fill) × event.festival_mult^festivals
                          / (1 + happy.sated × max(0, H)))

H*         = happy.base
             + Σ_l happy.lux × ln(1 + use_l / lux_need)            each luxury its own curve
             + happy.contraband × ln(1 + contraband_eaten / lux_need)
             − happy.hunger × min(shortfall, 1)
H         += (H* − H) / happy.settle_days                          daily, no clamp
capture    H −= capture.happiness_drop                             a shock, then recovery

u(H)       = tanh(|H| / happy.scale)                               0 to 1, diminishing
F(H)       = 1 + happy.p_up × u(H) for H ≥ 0;  1 − happy.p_down × u(H) for H < 0
G(H)       = 1 + happy.g_up × u(H) for H ≥ 0;  max(0, 1 − happy.g_down × u(H)) for H < 0
C          = EMA over pop.contraband_window days of contraband eaten / N
P          = F(H) × max(0, 1 − pop.contraband_penalty × C)         until the order round
```

- **The floor:** at the bottom, F = 1 − `happy.p_down`. *Before the money round* it
  was set so a planet could just buy its life support at reserve prices (`econ.wage` ×
  F ≥ Σ consumption × base price); now it only scales output.
- **Starting values** put a planet with no luxuries a little unhappy (`happy.base`
  −0.3, F ≈ 0.89) and one with full use of three luxuries a little happy (about +0.2).
  Variety costs because each luxury must be made or imported.
- A lawful population's contraband comes from smugglers, not the market (SYS-16).
- `growth_factor` is `pop.growth_factor_min` + risk tolerance × (`max` − `min`) for the
  governor (PRD-3).
- *Tuning constraint* (PRD-6): at steady state, the productivity a population loses to
  contraband must exceed what its extra happiness gains.
- *As built:*
  - A planet's day runs production (SYS-2) first, then the grant, then eating, then
    growth, happiness and productivity.
  - *(production round; replaced by growth from happiness, price round)* **Growth followed luxuries eaten** (PRD-2):
    `pop.growth_rate` is the most a day can add, at `pop.full_lux` full luxury uses, and
    the waste of size is taken off it, so a crowded planet without enough luxuries loses
    people at up to the same rate. *Before:* growth followed the scarcest life-support
    good's excess over its reserve, clamped to 1 at `pop.full_excess`.
  - *(proposed, round 4)* **Full growth at half a reserve's surplus** (`pop.full_excess`
    0.5; it was a whole reserve). Once making goods costs money (SYS-2), a stock settles
    where its bid meets the cheapest producer's cost: life support rests at 0.6 to 0.8 ×
    base, 15% to 40% over reserve. Measured against a whole reserve, almost no planet
    grew, so nothing replaced what war took.
  - *Round 3, found in the runs:* the network's median settles at +0.5 to +0.7
    (F ≈ 1.23) and the fringe's anywhere from −0.7 to +0.4 depending on the world;
    about 5% of planet-samples sit near either end (round 2: 67%).
- *Before round 3:* happiness was a share from 0 to 1. Each day added each luxury's
  `good.happiness` per unit and a variety bonus, and took off a fixed drain and a hunger
  term; P was `pop.p_base + pop.p_happy × H`. At full use the gain and the drain were
  nearly equal, so planets piled up at 0 (55% of samples) and 1 (33%).

### SYS-2 Production and labour `v1`

*Implements:* PRD-7, PRD-9. *Cadence:* output daily, labour weekly.

*(proposed, supply-chain round)* Implements PRD-13, PRD-17, PRD-18 too.

```
inputs(g)  = the goods g is made from (PRD-13); each unit takes good.input[g] of each
eff_g      = as below for the three goods drawn, life support and contraband
             parts, not drawn: prod.eff_floor ÷ (good.yield[parts] × L_parts)   from scratch, no inputs
             any other good with inputs, or raw, not drawn: 0
L_g        = 1 ÷ good.yield[g] + Σ_i good.input[g] × L_i       labour a unit takes through
                                                               the whole chain at high
made_g     = N × prod.labour_per_capita × share_g × good.yield[g] × eff_g × P
             drawn with inputs: × min(1, min_i stock_i ÷ (good.input[g] × made_g))
stock_i   −= good.input[g] × made_g                             inputs used up (PRD-12)

weekly:    cost_g   = Σ_i good.input[g] × max(price_i, base_i × wealth × (reserve_i ÷ stock_i)^k_i)
                                                               the planet's own prices, no
                                                               ceiling (part 4)
           earn_g   = max(0, worth_g − cost_g) × good.yield[g] × eff_g     drawn with inputs
                      worth_g × good.yield[g] × eff_g                       otherwise
```

- **Yields** *(part 4: all × 0.6, PRD-13)*: at base price, inputs paid at base, a high
  maker earns raws 12 × 0.2 = 2.4, components (21 − 2 × 0.5 × 12) × 0.4/3 =
  1.2, luxuries (30 − 2 × 0.5 × 21) × 0.4/3 = 1.2, fuel (8 − 0.5 × 12) × 0.6 = 1.2, parts
  (20 − 3 × 0.2 × 21) × 0.24 = 1.8, against `prod.idle_earn` 0.5. A luxury takes 7.5 + 7.5 +
  5 = 20 worker-days.
- **From scratch:** parts take L = 4.2 + 3 × 0.2 × (7.5 + 2 × 0.5 × 5) = 11.7 worker-days
  through the chain, so a planet at the floor makes 0.2 ÷ 11.7 a worker and earns 0.34 at
  base price.
- **Trades are bounded** (SYS-3, SYS-6): a trade or osmosis walks the price in chunks of
  `price.chunk` × reserve, but at most 200 of them. *Found:* a chain good whose labour
  has left keeps a tiny reserve beside its stock, and osmosis between two such planets
  never finished a day.

*(proposed, production round: built)*

```
eff_g      = prod.eff_high, _medium, _low       for the three goods drawn (GEN-6)
             prod.eff_floor                      any other life-support good, and parts
             0                                   any other luxury; contraband unless pirate
             pirate planet: contraband at prod.eff_high, luxuries 0
             × event.bumper_mult per bumper, × event.drought_mult per drought (SYS-4)
made_g     = N × prod.labour_per_capita × share_g × good.yield[g] × eff_g × P
stock_g   += made_g                              no money changes hands (PRD-7)

weekly:    worth_g  = base_g × wealth × min(price.max, (reserve_g / stock_g)^k_g)   no floor
           earn_g   = worth_g × good.yield[g] × eff_g
           target_g = earn_g^s / (Σ_h earn_h^s + prod.idle_earn^s)                  s = prod.labour_sharpness
           share_g += prod.labour_shift × (target_g − share_g)                      idle = 1 − Σ share
           cover:   a life-support good under prod.floor_days of use gets at once
                    share_g ≥ use_g / (made_g at share 1); the rest from the idle, then from
                    the other goods in proportion
```

*(proposed, supply-chain round part 3: built)* **Retooling** (PRD-16). A refiner's or
manufacturer's goods of its tier aren't drawn slots: it makes every one of them, each at
the floor plus its skill in it.

```
eff_g      = prod.eff_floor + skill_g                    g of a refiner's or manufacturer's tier
skill_g    at world build: its tier's efficiency − prod.eff_floor for a drawn good, else 0;
           if Σ < prod.skill_budget, the rest goes to the drawn goods up to high, then
           evenly to the tier's others (part 4)
B          = Σ_tier skill_g                              fixed
weekly, after labour:
  target_g = B × share_g / Σ_tier share_h, none above prod.eff_high − prod.eff_floor,
             the excess shared again (by skill where none is worked)
  skill_g += prod.retool_rate × (target_g − skill_g)     no labour on its tier: no change
specialty_g = skill_g / (prod.eff_high − prod.eff_floor) its sales reserve and maker cut (SYS-3, PRD-10)
input price: one it holds no reserve for is reckoned at its base price
```

- **The floor is the way in.** A good at the floor earns a fifth of what one at high does,
  so labour goes to it in earnest only when it's dear. That labour teaches the skill, and the budget leaves the goods neglected.
- **No lock-out:** without the floor a planet could only move skill among goods it
  already made. Skill tracks labour, and labour tracks the margin times efficiency, so a
  good it is best at keeps its labour while it pays at all, and loses it when its price
  falls toward its inputs' cost.
- **An input with no reserve at base:** with no reserve its price is the minimum, which
  would make every floor good look profitable; at the maximum none would ever start.
- A manufacturer makes parts from components like its other goods, and so no longer from
  scratch: cut off from components it makes none (PRD-18).

- **One rule for make or buy** (PRD-9): a good the planet is short of is dear at home, so
  labour moves to it; one it buys fills its stock and frees labour for what it makes
  well.
- **Worth has no floor.** At `price.min` a specialist's earnings still match leisure, and
  with labour at half the stock grew without end (the first run: life support at 2.8M a
  day against 0.8M eaten). Without the floor a glut keeps pushing labour away.
- **Idleness stops a glut.** Without it, planets with no luxury to make put their labour
  into life support whatever it fetched (the first run: food at 0.24 × base everywhere,
  life support's trade down from 70k to 4k a day). At `prod.idle_earn` 2 (0.5 since
  the supply-chain round's part 4), a high-tier
  luxury and life support at the floor efficiency are worth working down to their base
  price, a life-support specialist down to `price.min`.
- **Capacity:** `prod.labour_per_capita` 25 (5 before). Life support's yield stays 1, so
  a planet at the floor feeds itself with about 60% of its labour at base consumption,
  and a specialist feeds 25 times its own size. The other yields are a fifth of before
  per worker, so a specialist at high makes what a slot made before: luxuries 1/15
  (2/15 fringe; they were 1/6 and 1/3 against 5, so a little more), parts 0.2 (0.5),
  contraband 0.2 (1).
- **Self-supply:** `world.ls_home` counts life support eaten the same day where it was
  made, so its share of all life support eaten is how much a planet feeds itself.

*Before the production round:* each planet made only its three goods, and efficiency was
the cost of a unit.

*(proposed, round 4: built)*

```
cost_g     = good.base_price[g] × prod.cost[tier_g + event_shift_g]     per unit made
             contraband: good.base_price × prod.cost_contraband
made_g     = N × prod.labour_per_capita × share_g × good.yield[g] × P
             if bid_g ≥ cost_g at the planet's own market, else 0 (the slot idles)
stock_g   += made_g
treasury  −= made_g × cost_g                  before the money round: a sink (ECO-5), paid daily

weekly:    margin_g = (bid_g − cost_g) × good.yield[g]
           move prod.labour_shift of total labour from the lowest-margin good to the
           highest-margin good (shares stay ≥ 0 and sum to 1)
```

- *(proposed, money round: built)* **The cost isn't paid** (PRD-7): it only decides
  whether a slot works. `world.production_cost` still counts what was made, at cost.
- **Efficiency is cost:** `prod.efficiency_*` go; every tier makes the same per worker.
  An event's tier shift moves the cost a tier (a drought up, a bumper harvest down);
  above high the cost is high's ÷ `event.bumper_mult`, below low it's 1 × base.
- **Capacity:** `prod.labour_per_capita` 5 (it was 8). Labour gathered on high-tier
  slots before, so effective output per worker was nearer 8 than the 5 the tiers'
  average suggested; but with idle slots, capacity isn't what binds (8 changed little in
  the runs), and 5 keeps it from glutting.
- **The floor:** a glut drives the bid down until the dear producers idle, so prices
  settle at the cost of the cheapest producers in reach rather than at `price.min`,
  which stays as a guard. *Found in round 4:* life support's median rests at 0.55 to
  0.65 × base, luxuries at 1.0 to 1.2; 0.004% of planet-good samples are at
  `price.min` (round 3: 11%).
- **Money:** making goods sinks about 40% of the money the population creates. With
  `econ.op_per_capita` at 300 too, 55% of planets ended in debt; it's 250 now. The
  budget reads net income (SYS-5). `good.yield` and `happy.p_down` stay as they were.
- **Growth and distribution** needed changes elsewhere: growth is full at half a
  reserve's surplus (SYS-1), and osmosis carries most life support (SYS-6).
- **Pay:** the cost leaves the world (materials and equipment used up). Paying it to the
  population as wages was considered and not taken: wages would be spent, which is new
  money again (ECO-1), and wouldn't sink anything.
- *As built:* the cost is a ledger line (`world.production_cost`, part of
  `world.money_sunk`). A pirate planet's stims slot costs `prod.cost_contraband`
  whatever its tier.

*Before round 4:*

```
eff_g      = prod.efficiency[tier_g + event_shift_g]       high 1.0, medium 0.6, low 0.3
output_g   = N × prod.labour_per_capita × share_g × eff_g × good.yield[g] × P    added to stock_g

weekly:    score_g = bid_price_g × eff_g × good.yield[g]   at the planet's own market
```

Local price is the right signal: if merchants buy a good away, its stock falls and its
price rises; if it gluts, the price falls and labour moves off it.

*(proposed, round 3)* **`good.yield`** is output per unit of labour against life
support's: a regional luxury takes six times the labour, a fringe luxury three times.
At a yield of 1 a luxury, three times the price of food, paid more per worker even with
both at the price floor, so labour piled into luxuries and every luxury market glutted
at 0.2× base. The score uses the yield, so labour weighs what a worker makes, not what a
unit sells for.

*As built:* ties go to the first good in the planet's list, and no labour moves when
all three score the same. `eff_g` above high is high × `event.bumper_mult` (SYS-4); below
low it is low × low ÷ medium *(proposed)*.

### SYS-3 Markets and prices `v1`

*Implements:* PRD-10, ECO-3. *Cadence:* recomputed on every trade and daily.

*(proposed, price round: built)* **Citizens buy and sell** (ECO-17): they pay merchants and
take what buyers pay, and the transaction tax goes to the treasury. When their money runs out
they stop buying. There's no credit, and no till. The price (PRD-10):

```
level     = citizens ÷ (N × econ.money_days × a normal day's use per head at base prices)
fed       = clamp(min over life support of stock ÷ (lux.fed_fill × reserve), 0.01, 1)
normal    = lux.normal × happy.need × N ÷ lux.eat_share       of each luxury; 8 × normal of them all
worth(own, all) = sqrt( (1 + a) n ÷ (own + a n)  ×  (1 + b) 8n ÷ (all + b 8n) )
            n = normal, a = lux.first_own, b = lux.first_all
luxury    = base × level × fed × worth
the rest  = base × level × clamp((reserve ÷ stock)^k, price.min, price.max)
```

- `level` multiplies every price a planet posts, so it can't be traded against itself. The
  clamp is on what's inside it: a poor planet's prices go below `price.min` × base.
- Leisure's worth (`prod.idle_earn`) scales with `level` too, so labour isn't priced out of work
  by a shortage of money.
- News of a market carries its `level` (INF-3), which a merchant uses to guess the prices of
  what it hasn't seen there.
- **Inputs, fuel and parts** follow their stock against what makers, ships and governors use.
  No price is capped at what an input makes; labour leaves work that doesn't pay (SYS-2).

The block and bullets below are the record of what it replaced, except the spread, the tax,
slippage, the reserves of everything but luxuries, and the bands.

```
reserve_g  = good.reserve_days[g] × N × good.consumption[g]
             (luxuries: reference consumption at full fill; contraband: pirate markets only)
price_g    = good.base_price[g] × clamp((reserve_g / max(stock_g, ε))^good.k[g],
                                         price.min, price.max)
ask_g      = price_g × (1 + price.spread / 2)     the planet sells
bid_g      = price_g × (1 − price.spread / 2)     the planet buys
trader pays ask × (1 + tax) and receives bid × (1 − tax); tax goes to the treasury
```

- **Slippage:** a trade executes in chunks of `price.chunk` × reserve, recomputing the
  price after each, so a big delivery walks the price.
- **The planet buys with its treasury.** A planet whose treasury is below its credit
  limit (`econ.credit_limit` × monthly income) stops buying.
- *(proposed, money round: built)* **Life support before luxuries** (ECO-8): luxuries
  have a credit limit of their own, `econ.luxury_credit` (0: a planet buys them only out
  of a treasury in the black). A planet short of money keeps buying food, water and
  oxygen on credit after it has stopped buying wine. Osmosis follows the same limits.
- Lawful markets don't trade contraband (PIR-14).
- **Bands for the player** (`price.bands`) are a view of `price_g / base_price`.
- *(proposed, money round: built)* **Wealth** (PRD-10) multiplies every price the
  planet posts, bid and ask alike, so there is no gap to trade against itself:

  ```
  W          = min(price.wealth_max, 1 + price.wealth × ln(max(1, treasury / reserve)))
  price_g    = good.base_price[g] × W × clamp(…)      as above
  ```

  Money under the reserve (SYS-5, the same one the war vote reads, DIP-4) changes
  nothing; a broke planet is limited by its credit instead. The cost of
  making a good (SYS-2) doesn't move, so a rich planet's producers clear it on more of
  their slots.
- *(proposed, money round part 6: built)* **Parts** (PRD-1): their reserve is
  `good.parts.reserve_days` × (N × `good.parts.consumption` + parts used a day), the
  daily use a running average over `time.payment_days` of what security, ships and
  refills asked of the planet, met or not. Like luxuries they're bought only out of a
  treasury in the black (`econ.luxury_credit`). Pirate planets post legal-goods runs for
  them as for life support (PIR-3).
- *(proposed, money round part 6: built)* **Life support's reserve** holds days of use
  with the waste of size (SYS-1): `good.reserve_days` × N × consumption × (1 + (N ÷
  `pop.crowding`)²).
- *(proposed, round 3: built)* **A luxury's reserve** is `good.reserve_days` ×
  `happy.need` × N × (1 + `happy.want` × u(H) when H < 0): an unhappy planet stocks
  more, so it bids more at the same stock (PRD-10).
- *As built:* monthly income for the credit limit is a running average of daily income over
  `time.payment_days`, started at the grant (ECO-1). `price.bands` waits for the binding to be connected.
- *(proposed, supply-chain round)* **Inputs and makers' stock** (PRD-13):

  ```
  reserve_g  = good.reserve_days[g] × (use_g + sell_g)        raws and components
                                                              (fuel: SYS-21)
  use_g      = Σ_o drawn, with g an input: good.input[o] × N × prod.labour_per_capita
                 × share_o × good.yield[o] × eff_o × P        what its labour would use
  sell_g     = prod.sales_share × N × prod.labour_per_capita × good.yield[g] × eff_g × P
                                                              if drawn, else 0
  ```

  A planet that neither uses nor makes a good holds none and won't buy it. A maker with
  no labour on a good yet reads its inputs at `price.min` (no reserve), so labour can
  start. Inputs are bought on credit like life support (`econ.credit_limit`): they are
  what its income is made from.

### SYS-4 World events `v1`

*Implements:* PRD-11. *Cadence:* daily roll.

| Event | Chance | Effect | Length |
|---|---|---|---|
| Drought (planet) | `event.drought_p` per planet with food among its three | food output × `event.drought_mult` | `event.drought_days` |
| Bumper harvest (planet) | `event.bumper_p` per good of its three | that good's output × `event.bumper_mult` | `event.bumper_days` |
| Festival (planet) | `event.festival_p` | luxury consumption × `event.festival_mult` | `event.festival_days` |
| Regional drought | `event.region_drought_p` per region | drought on every food producer in the region | `event.drought_days` |

*As built:* bumper harvests roll per good a planet makes. Events don't stack: a planet
under a drought (its own or its region's) gets no second drought, a good under a bumper
harvest no second one, and a planet in a festival no second festival. Each event is a
record (MOD-10) that schedules its own end, which undoes its effect.

*(proposed, production round: built)* Events act on output again (SYS-2), through the
planet's shift for the good: × `event.bumper_mult` per bumper, × `event.drought_mult` per
drought. *(Round 4)* A tier was a cost of making the good: a drought moved the food
slot's cost a tier up, a bumper harvest a tier down.

### SYS-5 Treasury and the governor's budget `v1`

*Implements:* ECO-3, ECO-4, ECO-8, MIL-5, PIR-15. *Cadence:* income daily, payments
monthly, decisions weekly.

*(proposed, market overhaul stage 1: built)* **No credit** (ECO-19). Net income is the levy,
the transaction tax and taxes from vassals, less taxes paid. Under threat, defence may
commit what the treasury holds less `budget.keep_months` of costs × 2 (1 − risk) and bills,
or the month's income after bills if that's more. Patronage is gone. Each month's bills are
paid in ECO-19's order until the treasury is empty.

```
income     = sales to population + sales and purchases taxed + tribute received
costs      = econ.op_base + econ.op_per_capita × N + patrol_upkeep + policing
             + stipends + tribute paid + dues (+ merchant salaries, roots only)
             + patronage given + mission pay + automated courier runs
             + goods bought from traders + the cost of making goods (SYS-2, round 4)
treasury  += income − costs     (may go negative, ECO-8)

net income = income − goods bought from traders − the cost of making goods   (round 4)
```

*(proposed, round 4: built; answers OPN-39)* **Two incomes.** Gross income (receipts) is
what a planet is worth to others: it sizes the war vote's targets, capture value, the
credit limit and the debt that drives rebellion (SYS-12, SYS-13, SYS-16). Net income is
what a governor can afford: the budget sizes its units and values from it, and tribute
is paid on it (SYS-11). Both are running averages over `time.payment_days`.
- *Why:* once making goods cost money (SYS-2), about 40% of gross receipts went straight
  back out. A budget sized on gross bought security it couldn't pay for: 55% to 80% of
  planets ended in the red, debt drove rebellion, and flips ran at 15% to 20% of planets
  a year.
- *Why not net for everything:* a planet's net income can be near zero, and the war
  vote divides by its own income. On net, the vote's targets term averaged 390 against
  0.3 on gross, and factions declared 8 to 9 wars a year.

*In MS-2:* income is sales to the population and to osmosis, plus the tax on osmosis
trades; costs are operating costs, paid monthly, staggered by planet. The rest arrive
with the systems that pay them.

**The budget model** *(proposed)*, one routine for every spender (ECO-8):

1. List options, each with a believed value per period and a cost: hire or keep a
   commander, raise or cut patrols, policing, patronage to a vassal, post missions,
   change a vassal's tribute rate, commission an invasion (SYS-13).
2. Available = treasury + credit line, scaled by risk tolerance
   (`budget.credit_risk`).
3. Fund options in order of value ÷ cost, with each further unit in the same option
   worth `budget.diminishing` times the last, until money runs out. Risk tolerance
   lowers the diminishing rate (bold rulers concentrate).
4. A negative treasury adds a pressure term to every cost, growing with days in the red
   (`budget.debt_pressure`).

*(proposed, court round)* **A reserve and the bills it expects.** Available money is
less `budget.keep_months` (1) months of the planet's costs, so a ruler no longer commits
its whole treasury and credit line to monthly pay. The obligations taken off first are
now the governor's and steward's shares (FAC-21), the stipends of borrowed commanders,
and nothing for bounties, which the faction's treasury pays (FAC-23).

*(proposed, reserve round: built)* **A reserve, and spending in tiers.** Each planet
aims to keep a reserve and ranks what it spends on:

```
reserve = budget.reserve_months (4) × monthly net income, tribute received included
bills   = the governor's and steward's shares + borrowed stipends
          (taxes are off its income already; ceasefires and bounties are the faction's, FAC-23)
stock   = treasury + credit line − budget.keep_months × running costs − bills
flow    = net income − running costs (ECO-4) − bills + (treasury − reserve) / budget.drawdown_months
```

(`stock` is the money available before this round, with tribute and ceasefire
payments now counted among the bills.)

- **Tier 1, running costs and bills:** never cut. Commanders serving their signing term (MIL-23) are paid
  next, out of `stock`.
- **Tier 2, defence under threat** (threat > 1): the commanders it has, the governor's
  own fleet and static defence, funded out of `stock`, which includes the credit line.
  It's cut only in debt.
- **Tier 3, upkeep at peace:** the same units with no threat, funded out of `flow`.
  Above the reserve, `flow` draws spare money down. Below it, `flow` is less than
  income and the shortfall refills the reserve, so upkeep is trimmed least valuable
  first as the treasury falls.
- **Tier 4, growth:** new hires, policing, invasions and patronage. Only when the
  treasury is above the reserve. Their monthly cost comes out of `flow`. One-off
  payments (signing bonuses, a campaign's cost and purse, patronage) come out of money
  above the reserve only.
- Within a tier, units are funded best value per cost first, as before. A tier's
  spending counts against the next one's limit.
- **Everything that read "money beyond the reserve"** now reads this reserve instead of
  `budget.reserve_months` (6) of running costs: hoard (MIL-5), means, the war chest
  (MIL-22), the war vote's treasury term (DIP-4) and prices (PRD-10).
- *Why:* the human: "I expect any decent sized faction to have a decent reserve…
  Why don't they have a reserve and if they start drawing from it to reduce non critical
  expenditures." Before this, monthly commitments were checked against the treasury
  stock, so savings became payroll. Root treasuries held a median of 0.79 months of
  income (0.22 for factions of 10 or more planets), vassals about none, and 42% of
  planets ended the run in debt.

*(proposed, wealth and tax rounds: built)* **Saving for war.**
- **At peace** a planet saves toward `budget.savings_months` (12) months of net income.
  Growth (tier 4), hoard and means read that target instead of the reserve.
- **At war** it keeps only the reserve, spends what's above it over
  `budget.war_drawdown_months` (3), and pays for campaigns out of `stock` as tier 2, like
  defence under threat.
- **Saving holds back growth only:** upkeep refills a shortfall below the reserve, not
  below the savings target. `flow`'s last term is (treasury − reserve) below the reserve,
  the money above the target over it, and 0 between.
- **Tribute is no longer a bill:** taxes leave income daily (SYS-11).
- *Found:* campaigns came only from money above the reserve, and capitals sat below it in
  about 85% of war weeks, so only 10% of wars between factions saw a planet besieged.
  With all three rounds in it's 48%.

Starting value heuristics for options are in `tunables.md` under `value.*`. They're the
first thing Phase A tunes.

*(proposed, round 3: built)*
- ~~Static defence is bought as a monthly budget line.~~ *(market overhaul, stage 3: built)*
  **It's a project (PRD-21, MIL-25),** with the rest of what a treasury builds:
  - **Weekly, with nothing under way,** the governor takes the project with the most worth a
    month ÷ days of work. A defence level is worth what a commander of the same power is,
    × 2 × (1 − risk tolerance); industry, the levy it adds; public works, the levy from
    happier people over two years' growth; a capability, the levy on the margin known prices
    show, if every input is known at `project.abundant_price` of base within
    `project.abundant_days`; a trading house, its best known charter's profit, halved for
    each house level.
  - **Work a level:** for the economic ones, `project.first_days` × `project.step`^level ×
    millions of people. *(armada round, part 4: built)* For defences, `project.defence_first` +
    `project.defence_step` × level.
  - **The steward** puts in `project.share` of the month's income after bills and upkeep,
    plus spare treasury; at war, only into defences.
  - **Daily,** 1 of work free, and 1 more for each `project.parts` bought, up to
    `project.max_speed`. Nothing under siege.
- **Reserves:** every defence unit's value (commanders and security) is ×
  (1 + `budget.hoard` × clamp(treasury ÷ reserve − 1, 0, `budget.hoard_cap`)), with the
  reserve as above (reserve round; before it, `budget.reserve_months` of running costs). The war vote's treasury term (SYS-12) uses the same reserve and
  cap, which moved from `dip.*` to `budget.*`.
- *(duty round: built)* For its own defence and defence projects, + `value.pirate_mult` × the sector's believed risk where that's
  `hunt.fleet_risk` or more.
- **Threat** is the factor 1 + `value.war_mult` at war + `value.border_mult` with an
  enemy planet within `dip.border_days` or an enemy army seen coming, as the governor
  believes; SYS-13's hold decision uses it too.

*(proposed, money round part 6: built)* **The budget spends spare money** (ECO-8).
Options are sized and valued on the planet's means, not net income alone; credit stays a
line on income:

```
means = net income + max(0, treasury − reserve) / budget.drawdown_months
```

Security units, commander values, policing and spies read `means` where they read
income. *Found:* at `drawdown_months` 12, military spending doubled (15% to 33% of net
income at peace) and planets' money fell by a third, but with security a sink the
hoard only moved into it; parts (MIL-5) are what turn it into income for producers.

*(proposed, war and fealty round: built)*
- **Patronage is only for rebuilding:** the option exists for a vassal in the red that was
  captured within `relief.capture_months` (FAC-7). A poor vassal asks for tribute relief
  instead (SYS-11).
- **Tribute relief** is an option the liege weighs when a request arrives (FAC-15):
  cost = (the vassal's rate − `relief.rate`) × its monthly net income × `relief.clear_weeks`
  ÷ 4 (the least relief can last); value = the vassal's last tribute ×
  `value.patronage_months` × (1 + `fealty.w_favor` × favor ÷ 100), as patronage is
  valued. Granted if value ≥ cost and money allows.
- **Obligations paid before options:** bounties owed (MIL-18) are paid from the faction's
  treasury (FAC-23) at its root's monthly payment. A borrower pays the stipends of commanders it has
  borrowed, and the loan fee when the loan starts (MIL-3).
- *As built (stage 2):*
  - **Capture is dated** on the planet, so patronage and the need test can read it.
  - **Tribute relief isn't in the weekly funding order.** The liege decides when the
    request arrives (SYS-11). "Money allows" means its treasury plus its credit line
    covers the cost.
  - **Obligations come first:** before funding any unit, the budget's money loses the
    steward's salary and the stipends of borrowed commanders.
  - **Bounties are paid** at the root's monthly payment, and in part when the faction's
    treasury runs short.
  - **A commander unit is valued** with the stipend's reputation factor (SYS-9).
*(proposed, roles round: built)* **Two deciders, one budget** (CHR-4, FAC-16). Each
unit falls off at `budget.diminishing ^ (1 − risk ÷ 2)` with the risk of whoever decides
its line:
- **the governor's lines:** commanders (its own fleet's stipend among them, MIL-20),
  security, policing, spies, invasions and garrisons, tribute relief and loans. The credit
  line (`budget.credit_risk`) reads the governor's risk too;
- **the steward's lines:** patronage, merchant salaries, missions it posts (trade
  scouting, couriers, top-ups), and the growth factor (PRD-3).

How much goes to war and defence is how far the governor's valuations carry its lines
against the steward's in the one funding order. The steward's salary is paid before
units, as an operating cost. A planet with no steward uses the governor's risk
throughout.
- *As built:* of the steward's lines only patronage is a budget option yet; merchant
  salaries stay a fixed offer and missions are posted by rule. A vacant seat (FAC-17)
  runs its budget with the steward's risk for every line and funds no invasion; with no
  steward it doesn't run at all, and the dead governor's commanders keep their contracts
  and pay until the successor takes them over.

*As built (MS-4):*
- **When:** weekly per governor.
- **Units:** costs and values are per month. Monthly income is the planet's daily income
  average × `time.payment_days`.
- **Options:**
  - **Commanders.** Each sworn or candidate commander is a unit, costing its stipend
    and worth `value.defence` × income × its combat power ÷ `value.power_ref`. Value and
    stipend both scale with power, so how many are funded depends on income, not fleet
    size. Sworn commanders come first, so they aren't churned.
    *(proposed, ambition round: built)* **And worth the war it wants** (MIL-22): with
    `armies::wanted`'s target T (the enemy, known pirate planet or, at peace, planet of
    a neighbouring faction whose `planet_vote` passes `dip.declare_threshold`, in reach,
    where all its people's power P raises `odds(B + P, D) − odds(B, D)` × T's capture
    value the most; B half its branch's ready power, D T's defence and commanders at
    home), each unit in order adds `gain × (odds(A + p, D) − odds(A, D)) ÷
    value.offence_months` × its reputation factor, A growing by each unit's power p,
    while the spare treasury still holds `value.offence_months` × its stipend. A
    funded unit's chest comes off the spare treasury. *(commander path round)* This
    worth isn't diminished by d^k: the odds already level off.
    *(proposed, commander path round: built)* **Signing bonuses and outbidding**
    (MIL-23, MIL-24): a candidate's unit costs its pay plus `chars::gunboat_price` ÷
    `hire.bonus_months`; an unarmed one is valued at the power of the gunboat it would
    buy (`next_ship`). The bonus comes out of the treasury in full; if the treasury
    can't pay it, an armed candidate is weighed without one and an unarmed one is
    skipped. Another governor's sworn commander is a candidate at pay ×
    `hire.lure_margin`, dropped if that passes `hire.bid_max` × its stipend; a kept
    commander's pay is max(stipend, min(its pay, `bid_max` × stipend)). A commander
    within `hire.bonus_months` of its contract's start is paid as an obligation before
    the options are weighed, and isn't a lure candidate.
  - **Patronage** to each vassal in the red. A unit is a month of the vassal's operating
    costs, worth the vassal's last tribute × `value.patronage_months` ×
    (1 + `fealty.w_favor` × favor ÷ 100), up to clearing the deficit.
- **Funding:** units are funded best value per cost first, while value covers cost and
  money lasts. Each further unit of an option is worth `budget.diminishing ^ (1 − risk
  ÷ 2)` times the last, so the boldest ruler's units fall off at the square root of the
  cautious one's rate.
- **Commanders not funded are let go.** A funded candidate gets an offer of
  `hire.stipend_per_power` × combat power, and takes it if that beats its running
  average of earnings.
- **Later options:** patrols, policing, missions and invasions join with MS-5 and MS-6.
  Merchant salaries stay a fixed offer for now.

### SYS-6 Osmosis `v1`

*Implements:* TRD-13. *Cadence:* daily.

For each pair of markets within `osmosis.range_days` of each other, not at war, and each
lawful good:

```
fill_p     = stock_g / reserve_g at each market
gap        = fill_i − fill_j
flow       = osmosis.rate × gap × min(reserve_i, reserve_j) × exp(−travel_days / osmosis.falloff)
             capped at osmosis.max_close × the amount that would equalise the two fills
```

The flow executes as a buy at the source and a sell at the destination at market
prices with tax, while the destination's taxed bid covers the source's taxed ask.
~~The trader's margin is removed (a sink, ECO-5).~~ *(proposed, money round: built)* Each
chunk settles at the midpoint of the two, so the destination pays what the source
receives and the margin is split between them (TRD-13). `world.osmosis_margin` still
counts it. Lattice travel time
uses the Lattice graph, so connected markets exchange faster. *(proposed, boost lane
round)* `osmosis.rate` 0.15 (was 0.2): the quick boost lanes evened out prices and cut a
merchant's net by a third, so background trade gives way a little.

*(proposed, round 4)* **`osmosis.rate` 0.2** (was 0.01). With round 3's glut, osmosis
moved about 0.8 of the world's life-support need a year and merchants 0.18. Once stocks
rest near reserve (SYS-2) the gaps are small: osmosis fell to 0.2 of the need, and
merchants had to carry 0.87 of it. In a war world merchant trips fell by 60%, importers
went short, the scarcest life-support price on network planets sat at about 2 × base,
and populations shrank by about 15% a year. Osmosis stands for the trade too small to be
characters, so it carries the bulk again.

*As built:*
- Travel days are the reference times of TIM-4, the slower direction of the pair.
- The trade runs in chunks of `price.chunk` × the smaller reserve and stops when the
  sale at the destination no longer covers the purchase at the source, or the
  destination is past its credit limit. *(proposed)* Without that stop, a flow across a
  small gap would pay out more than it took in and create money, against ECO-1.
- Pairs are visited in a fixed order (lower planet ID first), goods in good order.

## Characters and trade

### SYS-7 Merchants `v1`

*Implements:* TRD-3, TRD-4, TRD-8, TRD-9, TRD-10. *Cadence:* on arrival or when idle.

**Choosing a trip.** From its own facts, a merchant considers every planet it knows
*(supply-chain round part 4; the 12 nearest before)*, or the `merchant.candidates` nearest by
travel time if that's above 0:

```
leg_profit(A→B, g) = q × (believed bid_B,g × (1 − tax_B) − ask_A,g × (1 + tax_A))
                     q = min(cargo capacity, amount before slippage eats the margin)
trip_value         = Σ legs of best leg_profit − fuel − running cost × days − risk_cost
risk_cost          = cargo value × Σ open-space sector believed risk × merchant.loss_rate      # until 2026-12-30: below
score              = trip_value / days
```

*(2026-12-30: built)* **What it counts on pirates costing it** goes by the ship it flies, along the way that ship would take, with or without the Lattice:

```
risk    = Σ believed risk of the open-space sectors on its way
caught  = (1 − slip) × threat / (own combat, escort included + threat)          threat = merchant.threat_ref × risk
slip    = risk.slip × (own speed / travel.space_speed) ^ combat.escape_power, at most 0.95
met     = risk × merchant.meet_rate × the share of the trip no tribute paid already covers
asked   = 1 − pirate.tribute_sure × caught
lost    = 1 − exp(−met × (1 − asked) × caught)
paid    = met × asked, at most one for each pirate.tribute_days (PIR-25)
risk_cost = (1.5 − risk tolerance) × [ cargo's cost × (lost + paid × pirate.tribute_cargo)
          + ships' price × (lost × (1 − ship.insurance_payout) + paid × pirate.tribute_ships) ]
```

`merchant.meet_rate` is as measured: about one loaded trip in ten to or from a mined luxury is set on, at a risk of about 0.45. The Authority's own reckoning (SYS-23) and the escort decision keep `merchant.loss_rate`.

- **Independent:** single trips from where it is. If no trip scores above
  `merchant.min_score`, move to a nearby system and look again. *(proposed, supply-chain
  round part 4: built)* Or a trip to fetch (TRD-4): here → B → C, or back here, scored over
  both legs, the first perhaps empty; it sets off for B only and plans again there.
- **Passing over** *(part 4)*: a pair of legs is worked out only if it could beat the best
  trip so far with each load at its first unit's margin, no slippage and no risk. The
  choice is the same as from working out every one.
- **Faction merchant:** the best trip among the three shapes (TRD-3), all starting and
  ending at a faction planet, outside planets not at war with the faction. Triangles are
  searched over the candidate set only.
- **Plans use believed prices** and can disappoint when they land.
- *(proposed, money round: built)* **A market seen not buying a good** (past its credit
  for it, SYS-3) is remembered so, and a plan values a sale there at nothing. Before,
  merchants carried luxuries to planets that wouldn't buy them and sat on the cargo.
- *(proposed, merchant fixes: built)* **An old price counts for less** (INF-5): a plan values
  a sale at the believed price × exp(−`merchant.price_fade` × days since it was seen). Only
  sales are marked down, not what a load would cost there. The Authority's board marks its
  own prices down by what it has learnt instead (SYS-23).
- *(proposed, economy round: built)* **Old prices are forgotten** (INF-5): weekly, each
  character drops price facts older than `knowledge.memory_days`. Kept forever, by the
  third year half a merchant's facts were over 180 days old and nearly worthless, yet each
  plan still pictured every market it had ever heard of: the markets a plan looked at grew
  from 26 to 91, and a run slowed to half speed. Forgetting changed trade little.

**Escort decision** (per trip):

```
expected_loss(e) = cargo value × route risk × merchant.loss_rate × (1 − protection(e))
hire the escort e that maximises expected_loss(none) − expected_loss(e) − price(e),
if positive
protection(e)    = escort combat / (escort combat + merchant.threat_ref × route risk)
```

The offer is broadcast to characters in detection range (TIM-6) along the route; NPCs
accept by SYS-8. Paid at trip end (REL-9).

*As built (MS-3):*
- Candidates are ranked by the reference travel times; trip days and fuel use the
  merchant's own fleet speed along the reference route.
- A leg's quantity is found in eight slices of the most it can carry or afford, adding
  slices while the next one still pays at the source's walked ask and the destination's
  walked bid. The destination's reserve is read back off the believed price and stock.
  *(proposed, economy round: built)* A slice is taken only if its last unit still pays,
  and valued at the mean of its first and last units' prices: with big holds, checking the
  first unit alone carried loads far past the margin. A market seen empty is pictured
  with the reserve a planet of its size holds (`market::reserve`); it was four of the
  merchant's own loads, so a bigger hold pictured a deeper market.
- *(proposed, economy round: built)* **A load can be sold at two markets**
  (`merchant.drop_days`): when the destination won't take it all at a price that pays, a
  plan may sell the rest at the known market within `drop_days` of it paying most for the
  good, each slice going to whichever pays more. At the first stop it sells only while the
  price there is at least what the next stop would pay by belief.
- Cargo already aboard (left unsold) is sold first, on a single leg.
- Each stop takes `merchant.dock_hours`. On arrival the merchant sells everything aboard
  at whatever the market pays: plans can disappoint.
- A faction merchant away from its faction plans a leg home. Triangles return to the
  planet they started from.
- No trip at `merchant.min_score` or better sends it to the nearest market it hasn't seen
  for `merchant.stale_days` (TRD-4), if it can afford the fuel and keep its reserve;
  otherwise it waits a day.
- **Risk** *(MS-5)*: route risk is the believed risk of the open-space sectors on the
  reference route (both ends of each open-space leg).
  - Each slice of a leg costs its purchase price × (1 + route risk × `merchant.loss_rate`).
  - Cargo carried to a sale is charged the same.
- **Escorts** *(MS-5)*:
  - At each stop, a merchant with cargo and no escort weighs the armed characters idle at
    that planet by the escort formula, over the rest of its trip.
  - The price asked is `escort.rate` × combat power × trip days. The chosen escort
    accepts, which stands in for fit and pay (CHR-10).
  - The escort travels with the merchant and fights beside it. It's paid at the trip's
    end (REL-9), with a skill point and a `job_done` deed, or let go unpaid if the
    merchant loses its fleet.
  - *(proposed, commander path round: built)* **A guard on retainer** (TRD-19):
    `escort_worth` sums the escort prices a merchant pays, or would pay with its guard
    along, decaying by 1 ÷ `time.payment_days` a day like earnings. At a trip's end, a
    per-trip escort is kept on when `escort_worth` > its wage (`budget::stipend`), the
    merchant holds `escort.retainer_months` × the wage above its reserve, and the wage
    beats the escort's month's earnings less this trip's pay. The contract becomes a
    standing escort contract, paid daily; it ends at a trip's end when `escort_worth`
    falls below the wage or the merchant can't pay a month above its reserve.
  - The broadcast along the route (TRD-10) is the planet where the merchant stands.
- *(experimental, guess round: built, off)* Two switches, both 0 by default:
  - `merchant.choice_band`: a merchant picks among its trips paying within this share of
    its best, more likely the more they pay.
  - `merchant.guess_fetch`: a market with no news is guessed from a weekly fit of each
    good's log price against days to its nearest maker (INF-5's map knowledge); a guessed
    sale counts at this share, and only in choosing where to go.
  *Found (runs/guess):* neither moved trade's checks (CHK-7, CHK-14). The guess at 0.6
  brought merchants to fringe worlds with no news (0 to 10–90 visits each), but goods
  carried fell 26% and bankruptcies rose eightfold, likely because never-seen sectors are
  believed safe. The main network's unvisited planets were bankrupt, past their credit
  limit (ECO-8), a money problem rather than one of information.

### SYS-8 Missions and careers `v1`

*Implements:* CHR-10, CHR-11, INF-10, INF-11. *Cadence:* on posting; on idle.

- **Posting:** governors post courier, scout and security missions from the budget
  (SYS-5); pirate planets post smuggling and legal-goods runs (SYS-16); merchants post
  escort offers (SYS-7). Faction-level missions are posted by being carried on a courier
  run (SYS-15).
- **Pay grows while unfilled:** `pay = base × (1 + mission.pay_growth × days_waiting)`,
  expiring after `mission.expiry_days`.
- **Choosing:** an idle character takes the available mission it meets the requirements
  for with the best `pay / days × (1 + skill.bonus × skill_kind)`.
- **Skill:** +`skill.gain` per mission of a kind completed, capped at `skill.max`.
- **Spending:** when `wealth > spend.threshold(risk) × price of next ship`, buy it or
  upgrade. Conservative characters keep `spend.reserve_months` of running costs back.
  What to buy follows the missions that have paid best recently: more combat or more
  cargo.
- *(proposed, economy round: built)* **A freighter with a drive or a hauler** (TRD-18): a
  lawful buyer weighs each fleet a purchase would leave it by what it would earn a day,
  the mean over here and the `merchant.ship_markets` known markets nearest here of the
  best trip from each, divided by that trip's days plus the days to get there. A market
  the fleet can't reach counts as nothing. If only the hauler is affordable, it's weighed
  against keeping the fleet it has. Judging by the next trip alone, nearly every merchant
  bought a hauler when it first left the free courier, lost the Lattice and its luxury
  trade, and often went bankrupt.
  A merchant that kept its fleet that way can be made to weigh again only after
  `merchant.weigh_days` (default 0: at every stop). Weighing at every stop costs about 5%
  of a run, but a week's wait cut hauler fleets by 14–17% on every seed: with one draw a
  week instead of one per stop, a saving merchant less often catches a stop where the
  hauler happens to look better. The tuned economy was balanced with every stop, so that
  stays the default.

*As built (MS-3):*
- **Posting:**
  - Courier missions are runs from a liege to a vassal, which `courier.mission_share` of
    the time are posted instead of automated; an untaken one goes automated when it
    expires.
  - Scout missions are a root's weekly trade scouting of the nearest outside market it
    hasn't heard of for `scout.stale_days`. *(proposed)* These are posted as planet-level
    missions at the root's own planet, open to anyone with `scout.min_combat`. In
    peacetime there are no other members to take faction-level work.
  - Base pay is `mission.courier_pay` or `mission.scout_pay` per day of the reference
    round trip.
- **Missions are round trips:**
  - A courier carries the poster's facts out and the target governor's facts back.
  - A scout observes every market in the target's system and brings them back.
  - Pay comes from the poster's treasury on return, then the contract ends (REL-8).
- **Choosing:** a character sees the board where it is. Score = pay ÷ days ×
  (1 + `skill.bonus` × skill) − running cost − fuel per day, compared with its best trade
  score. Ties go to the mission.
- *(mission fixes: built)* **And less the ships it expects to lose** (MSN-3), over the days of the trip, except for patrols, hunts and sweeps:
  `price of its ships × (1 − ship.insurance_payout) × (1 − exp(−risk × merchant.loss_rate × days)) × T ÷ (its combat power + T)`,
  with risk the sum it believes for the sectors on its own way (open space without a Lattice Drive) and T = `merchant.threat_ref` × risk.
  An errand goes only to a planet where that's under the fare.
- **Reputation** grows by 1 per mission completed (REL-7, OPN-11's working default).
- **Spending:**
  - *(2026-12-26, the human's rules: built)* **What it buys next** (MIL-30). It replaces the two bullets below.
    - **A merchant** has no more cargo ships than the tier of its best one: 1 heavy or lattice shuttle, 2 haulers or freighters, 3 heavy ones. A new
      ship is of that tier, and is bought only when all are of it; until then it trades the smaller ones up. With room for another, the
      cautious (risk under 0.5) buy it first and the bold go for a bigger one first.
    - **A warrior** flies one ship, traded up, until that's a warship. Then it buys a second warship, makes one of them a capital ship, buys
      another warship and so on, up to `fleet.max_ships`. It starts as a fighter, or as a scout if that's its work (INF-9) or its nature.
    - What it had for other work goes in part payment. All of it is still under the threshold and reserve below.
  - The focus is cargo or combat, whichever of the running averages of trade and courier
    earnings against scout and combat earnings is higher. The next ship is a freighter
    or a gunboat of that culture.
  - It's added at the best tier owned while the fleet has fewer ships than the captain wants;
    past that it replaces the cheapest ship one tier up, which is sold at `ship.resale`.
    *(rush round: built)* A merchant wants from `spend.fleet_min` (the boldest) to `fleet.max_ships` (the most cautious), and once
    every ship is of the top tier, up to `fleet.max_ships`. A governor, a pirate and anyone buying gunboats want `fleet.max_ships`.
    Before, everyone filled a fleet of eight with small ships before buying a bigger one.
  - *(fixed, tuning pass part 2)* **With no ship left** (CHR-16), it buys the biggest ship
    of its focus under the same threshold, or else a shuttle if it can pay for one. Until
    this fix a character that lost its last ship never bought another; about half of all
    characters ended runs with none.
  - *(proposed, tuning pass part 3: built)* **Insurance in the price** (CHR-21): a
    ship costs `price × (1 + ship.insurance_premium)`, all sunk as `ships_bought`, and
    adds `price × ship.insurance_payout` to the character's `cover`. A destroyed ship pays
    `min(cover, price × ship.insurance_payout)` into its owner's wealth, as free money
    (`money.insurance_paid`); a sold or replaced ship lowers `cover` by the same, with no
    refund. Ships seeded at generation are insured; spawned hulls aren't.
  - *(proposed, tuning pass part 3: built)* **The rebuild** with no ship left looks for
    the highest tier of the focus class whose cost is under its wealth over
    `spend.threshold`, then any tier-1 hull of the focus, then a courier. **With not
    even that** it's given a tier-1 courier with no cover (`chars.free_hulls`). Nothing
    is bought at a planet under siege. A governor buys too, always gunboats (MIL-20).
  - *(proposed, tuning pass part 3: built)* **Passenger runs** (MSN-13): posted weekly
    with the planet's other missions, one way, no issuer and no contract. Taken only by
    a character with one tier-1 ship; scored on the one-way trip. The fare is paid on
    landing at the destination (`money.passenger_fares`, part of `world.free_money`).
- **Broke** (`char.broke_days` below zero): sell ships, cheapest first, until solvent,
  keeping the last hull. Turning pirate instead arrives in MS-6.

*(proposed, roles round: built)* **The mission primitive** (MSN-2, MSN-3):
- **A taken mission has a deadline:** taken + `mission.deadline_mult` × its reference
  days. *(rush round: built)* The multiple falls evenly while the mission waits, to `mission.rush_mult` (`mission.rush_scout` for a
  border sweep) once it has waited `mission.rush_age` of the time it's posted for. An idle character passes over one whose days, in its
  own ships, are more than that. A border scout whose time runs out on the way makes for the nearest port that will have it.
- **Failed:** the deadline passes, the taker's contract ends without completing it (it
  quit, was hired elsewhere, turned pirate, or lost the fleet the job needed, CHR-16),
  or the cargo is lost. That's `deed.mission_failed`, the issuer's opinion of the taker.
  No pay; reputation unchanged. The issuer ending it (its planet captured, say) isn't a
  failure.
- **Per issuer** (MSN-4), the ledger counts spend, completions and failures for each kind
  of issuer: governors, roots, the Authority, pirate planets.
- **Arrived since, with their own rounds:** spies for hire (the court round), the
  Authority's board, spawned bounties and the tiers gated on an issuer's opinion (SYS-23).
- *As built:*
  - **Reference days** are the round trip by reference travel, plus the time on station
    for a patrol or sortie, at least a day. A pirate run's route isn't known when it's
    taken, so its reference is `mission.expiry_days`.
  - **Failure** comes from the deadline, losing the fleet (whether or not the pilot
    survives) and turning pirate. Nothing else can end a taker's contract early yet:
    hiring and salaries pass over characters on a mission.
  - **The bad deed** is the poster's opinion for governors and roots, the Authority's
    opinion for its contracts, and the pirate relation for a pirate run (PIR-10, as
    before). A failed smuggling run dumps its contraband.
  - **The ledger** counts taken, done, failed and paid per issuer kind (MOD-12).
  - **Escort contracts** (TRD-8) aren't mission records yet, so the failure rule doesn't
    reach them.

*(market overhaul, stage 4: built)* **Migrants and charters.**

- **Migrants (MSN-16):** weekly, `migrate.share` × misery of an unhappy planet's people join
  those waiting, up to `migrate.patience` of them. Up to `passenger.per_planet` runs of
  `migrate.load` thousand are posted to the known planet within `migrate.max_days` with the
  best happiness as last seen, its crowding included, if it beats home by `migrate.margin`. A hold takes `migrate.per_ton` a ton.
- **Charters (TRD-20):** weekly, a planet with fewer charters out than house levels posts
  the trip with the best profit a day after the fee, out with one good and back with
  another, spending at most `house.stake` of its treasury beyond a month's costs. The fee is
  `days × (house.fee_day + house.fee_ton × tons) × (1 + risk)`. Profit is the promise ×
  the house's yield − the fee; the yield moves `house.learn` of the way to result ÷ promise
  after each trip. A load that won't sell for what it cost is tried at up to `house.stops`
  markets within `house.detour` days of the way home. Open charters are planned afresh weekly. A captain with a smaller hold
  carries less for less. Money aboard is in nobody's purse until it lands
  (`Ledger::in_transit`).

### SYS-9 Contracts and hiring `v1` `proposed`

*Implements:* REL-8, MIL-2, MIL-6, TRD-3. *Cadence:* weekly with the budget.

- **Commander service:** a governor hiring considers commanders it knows of without a
  service contract, within `hire.range_days`:
  `score = hire.w_power × combat power + hire.w_opinion × opinion + hire.w_culture × same culture`,
  against the stipend asked (`hire.stipend_per_power` × combat power). The best
  affordable candidate gets an offer, and accepts if it beats their current income.
- **Faction merchant salary:** the root sets a salary; an independent merchant in the
  faction's territory accepts when salary + `merchant.info_value` exceeds its estimate of
  what the trip-shape constraint costs it. It quits when that flips.
  *As built (MS-3):*
  - Every root offers `merchant.salary` until the budget model sets it (MS-4), to
    `merchant.per_planet` merchants per faction planet. It pays monthly from its
    treasury.
  - The cost of the constraint is the merchant's best independent score less its best
    faction score, from its own facts.
  - A character weighs a salary at most once a payment period.
- **Ending:** either side ends a contract when it stops paying for them (REL-8). Losing
  the fleet ends service contracts automatically (CHR-16).

*As built (MS-4):*
- **Candidates:** armed characters at planets within `hire.range_days` (reference
  travel), not on a mission, with no service or salary contract. They're known because
  they're near.
- **Sworn commanders** go to their governor's planet and serve there; in peacetime the
  objective is home defence. They're paid monthly, and their stipend follows their
  combat power each week.

*(proposed, war and fealty round: built)*
- **Stipend** (MIL-2):
  ```
  stipend = hire.stipend_per_power × combat power × (1 + hire.rep_mult × rep ÷ (rep + hire.rep_half))
  ```
  The budget values a commander unit by the same reputation factor, so reputation moves
  money; who gets hired follows fitness, where reputation weighs too (SYS-22).
- **Loans** (MIL-3): a contract record between two governors: lender, borrower, the
  service contracts lent, the fee, the purpose (an army, a siege, a threat), the deadline
  for the commanders to arrive, and the end (`loan.max_days`, or the purpose done). While
  it runs, the service contract's employer is the borrower: it pays the stipend and its
  board is the one the commander chooses from. When it ends, the employer reverts and
  the commander's next decision takes it home.
  - A liege's request to a vassal carries the stipends, a fee of `loan.fee_months` ×
    their monthly total, the muster point and the deadline (`army.muster_days`). The
    vassal grants if the fee covers its home's lost defence (the `exposed` term of
    SYS-13's hold decision) or its opinion of the liege is at least 0, as the call to
    arms is answered now, and lends its commanders at their posts.
  - A vassal's call for help is a request the other way, with `loan.relief_fee` (0) and
    no choice for the borrower but to pay the stipends.
- *(proposed, roles round: built)* **Candidates are scored by fitness** (CHR-20, SYS-22)
  with the commander weights, in place of the `hire.w_*` score, which is gone. A
  governor's own fleet is a commander unit in its own budget (MIL-20). Stewards aren't
  candidates.
- **Choosing objectives** (MIL-2, CHR-10): objectives are missions of the existing
  `Command` kind, posted on the employer's board and carried by courier to commanders
  away from it. A commander scores each as missions are scored, with pay = expected
  bounties + expected spoils share − expected losses (its fleet's value × its believed
  chance of losing × `combat.retreat_loss`, about), plus, for defending its employer's
  planet, the stipend it would lose if the planet fell × the chance its being there
  prevents that. It takes the best if it beats its other work; declining every
  objective for a budget week is `deed.objective_declined`.
- *As built (stage 2):*
  - **A loan moves the service contract's employer** to the borrower's governor; lender
    and borrower are planets. At the end the contract goes back to the lender planet's
    governor, or ends if that planet is no longer of the borrower's faction. The
    borrower pays the stipends, but borrowed commanders aren't in its budget's options:
    it neither hires nor lets them go.
  - **Requests go only to vassals with someone at their posts** (`ready()`), by courier
    at reference Lattice travel. A request that arrives after the army has marched does
    nothing. The `exposed` term is counted over `loan.max_days`. A vacant vassal
    refuses.
  - **A vassal's own fleet comes with the loan** when its governor can sail (MIL-20). It
    chooses as the commanders do. Missions between governors (MSN-12) aren't built.
  - **The liege records answered or refused** when the army marches (every request
    answered and everyone called arrived) or at the deadline, by whether any of the
    vassal's fleets reached the muster.
  - **Objectives are offered directly,** with no board record: once, to the commanders
    at the muster when the army is raised and to each lent commander when its loan
    starts. Commanders away from the muster aren't asked. The commissioner's own fleet
    always joins, and a relief goes as ordered. `objective.choose = false` (EXP-15)
    makes everyone join, as before.
  - **The score:** the attack is the larger of the power the commissioner counted on
    (its own, plus half of its vassals') and the army so far plus this commander.
    Expected kills are the prices of the target's ready fleets; spoils are MIL-19's. The
    fuel cost is to the muster and back from the target. Staying is worth the stipend ×
    `objective.stake_months` × the fall in its post's chance of falling to the armies
    that post has seen coming within `scout.threat_days`. It joins when joining beats
    both staying and 0. When neither is above 0, that's `deed.objective_declined` with
    its employer. *(Tuning pass: no deed; declining is free.)*
  - **A gate pays no spoils,** so its objective pays only the bounties for its guards.
  - **A lent commander that declines** serves at the borrower's planet until the loan
    ends. *(Tuning pass: it isn't lent at all.)*
- *(proposed, tuning pass 2026-10-24: built)* **The purse** (MIL-2):
  - **The plan's gain** is the target's capture value, or a gate's blockade or retake
    value, before the chance of winning.
  - **The budget's invasion unit** costs the stipends over the campaign plus
    `objective.reward_max` × the plan's value, the most the purse can cost by its chance
    of being paid.
  - **The price rises in one sitting.** At commission, the purse is
    `objective.reward_share` × gain, raised by `objective.reward_step` until as many of
    the commanders at home join as would at its ceiling: `objective.reward_max` × gain,
    or the home treasury if that's less *(part 2)*. Commanders lent later
    are offered the purse as it stands. A commander's join value adds P(win) × its
    share of power × the purse.
  - **Payment** is on success (a planet or gate taken, a gate taken back). It's split by
    power × days in the siege, as the spoils are, or by power with no siege, and counts
    as military spending when it's paid.
  - *(part 2)* **Held when offered.** The purse leaves the home treasury when the army is
    raised and is held with the army. If the army disbands without winning, it goes back
    to the home planet's treasury, whoever holds the planet by then. Held purses count in
    the world's money (`money.purses_now`).
  - **No takers:** a campaign that ends with nobody in it sets the planet's next campaign
    to `objective.retry_days` later.
  - **Loans:** a vassal lends only the commanders that take the objective, and is paid
    the fee for them alone. If it grants but none take it, its courier says so, and the
    liege records neither answer nor refusal.
  - **No walking away yet:** no path lets a commander leave an army it has joined, so
    MSN-3's failure deed has nothing to apply to.
  - **With `objective.choose` off** there's no purse, and the budget doesn't count one.

### SYS-10 Relationships `v1`

*Implements:* REL-2, REL-3. *Cadence:* deeds on events; fade weekly.

```
opinion in [−100, 100]
on a deed:  opinion += deed.<kind>          values in tunables.md
weekly:     opinion += (rest − opinion) × rel.fade
rest        = 0, or for a vassal's opinion of its liege:
              rel.culture_rest × (share of faction planets of the vassal's culture − 0.5)
```

Each character stores its last few deeds per relationship for the UI (REL-12).

*As built (MS-4):*
- **Storage:** opinions are a sorted list per holder. The weekly fade is applied lazily,
  as `(1 − rel.fade)` to the power of the weeks since the opinion last changed, whenever
  it's read or moved. The same thing as a weekly pass, without one.
- **Deeds in use so far:** patronage, tribute raised and lowered, and job done (a
  mission's poster about its taker). The rest arrive with war and piracy.

### SYS-11 Fealty, tribute, patronage and defection `v1`

*Implements:* FAC-5 to FAC-12, FAC-21. *Cadence:* taxes daily *(tax round; was monthly)*;
rates and tax opinion monthly; checks weekly.

```
base         = own net income since yesterday + loss carried (≤ 0)
faction tax  = root's faction_rate × max(0, base), the root's own too        → the faction's treasury (FAC-23)
tribute_paid = tribute_rate × max(0, base − faction tax
                                     + tribute received if fealty.cascade)  → the liege
```

*(proposed, tax round: built)*
- **Both leave the payer's treasury and income at once.** Tribute counts as the collector's
  income; the faction tax is no planet's (FAC-23). What's below 0 is carried to the next day.
- **Opinion, monthly:** toward each collector, a deed of (rate − norm) ÷ room ×
  `deed.tax_high` above the norm, or (norm − rate) ÷ room × `deed.tax_low` below it. Room
  is the share of income left after running costs and the other tax, at least
  `fealty.room_floor`. None for tribute on relief (FAC-15).
- **A liege sets each vassal's rate monthly,** by at most `fealty.rate_step`. It foresees
  the vassal's opinion `fealty.foresight_months` on, with the month's deed repeated and
  fading (SYS-10): up a step if the higher rate would leave it at `fealty.safe_opinion` or
  better, down a step if the present rate won't.
- **A root sets the faction's rate monthly:** by its faction's treasury (FAC-23). Its fill is
  (what it holds − bounties owed) ÷ (`fealty.full_months` × `fealty.faction_norm` × the faction's own
  net income a month). At peace the rate goes toward `fealty.faction_norm` below 1, toward
  `fealty.rate_min` from 1; at war up a step below 1. It raises only if at most `fealty.risk_share` of its members' income is at
  members it foresees below `fealty.safe_opinion`, and cuts when more is.
- *Found (8 seeds × 3 years):* without that last check, roots at war, which spend down to
  their reserve by design, raised the tax every month and defections went from about 110
  to 1,080. With it, defections are 242, the faction rate never leaves its norm, and
  wealth still isn't at the top: capitals hold a median 893k, mid lieges 1.35M.
- *Found (wars off, rates frozen, 8 seeds × 5 years):* the capital's take rises almost
  in line with the rate all the way to 50%, so a low tax is never an investment. Money
  left with a planet has nothing productive to buy. The market overhaul answers that.

- **Patronage** is money paid into the vassal's treasury. It needs no special rebuilding
  rule: with money the planet buys life support and luxuries, keeps patrols and recovers
  (FAC-7). It's a deed (`deed.patronage`).
- **Defection** *(proposed)*: weekly, if a governor's opinion of its liege has been below
  `fealty.defect_opinion` for `fealty.defect_weeks` weeks and an alternative exists, it
  defects. *(enclave round: built)* **Independence** if its branch's power ≥ `fealty.alone_share` × that of the
  strongest lawful faction with a planet within `fealty.threat_days`; else the best **rival** there, stronger than
  it, not at war with its own faction, whose leader's opinion of its governor, and its of the leader, are both at
  least `fealty.rival_opinion`:
  `score = both opinions + rel.culture_rest × share of the faction's planets of its culture + fealty.w_protect × power ÷ the strongest's`.
  Its new liege is that faction's planet with the highest (its opinion of the governor − days away), at least
  `fealty.rival_opinion`. With neither, it stays. Its old liege and root each take `deed.forsworn` against it.
- **Petition** *(enclave round: built; FAC-24)*: weekly, a root of at most `fealty.petition_planets` planets, none
  besieged, that can't stand alone joins the best rival with chance `fealty.petition_p` (`world.joins`).
- **Keep or grant** *(proposed)*, at the governor G whose army took the planet:
  `keep = income share kept − protection cost(G's travel time to the planet)`;
  `grant to V = fealty.w_favor × opinion of V + protection value(V's travel time) − income given up`.
  The highest wins; a grant recurses at V.
- **Choosing the governor** *(proposed)*: candidates the keeper knows (its commanders and
  characters with a contract in its tree), scored
  `rep + opinion + fealty.capture_bonus if they led the capture`.
  *(proposed, roles round: built)* Scored by the governor post's fitness (SYS-22), plus
  `fealty.capture_bonus` for the commander who led the capture. The pool is SYS-22's.
  *As built:* a winner from the keeper's own commanders travels to its new planet; only
  the army's members are placed there at once.

*As built (MS-4; tribute's schedule and the liege's tools replaced in the tax round):*
- **Tribute:**
  - It's paid at the vassal's monthly payment, on its own income since the last payment
    (sales and tax) plus, with the cascade, the tribute it received. *(proposed, round
    4)* Own income is net: less goods bought from traders and the cost of making goods
    (SYS-5).
  - Received tribute counts as the liege's income for its credit limit.
  - Starting rates are `fealty.tribute_rate`; a planet that swears fealty later starts
    there too.
- **The liege's tools** *(proposed)*: weekly, for each vassal:
  - in the red, it raises tribute by `fealty.rate_step` on vassals at least
    `fealty.raise_opinion` loyal (a bad deed);
  - it lowers tribute for vassals below half `fealty.defect_opinion` (a good deed,
    `deed.tribute_lowered`).
- **Defection:**
  - A rival is a root within `fealty.threat_days` (reference travel) whose governor
    thinks better of the defector than `fealty.rival_opinion`; the defector picks the
    one that thinks best of it.
  - Otherwise it goes independent. With no armies before MS-5, nothing threatens it.
- **Keep or grant and choosing a governor** arrive with capture (MS-5).

*(proposed, war and fealty round: built)* **Tribute relief** (FAC-15):
- **Asking:** at its weekly check, a vassal whose rate is above `relief.rate` and that
  passes a need test (life-support shortfall ≥ `relief.shortfall`; monthly net income
  per head below `relief.income_share` × the median lawful planet's; captured within `relief.capture_months`)
  sends a request by courier, unless one is pending. A request is pending until its
  answer arrives or its deadline (the reference round trip plus a budget week) passes.
- **Answering:** the liege weighs it when the courier arrives (SYS-5). Granting is
  `deed.relief_granted` and sets the rate to `relief.rate`, effective when the answer
  reaches the vassal; refusing is `deed.relief_refused`.
- **Ending:** relief is a term both sides hold (INF-16). Once the vassal has passed no
  test for `relief.clear_weeks`, its rate returns to what it was before, with no deed.
- **The liege's own tools** (raising tribute in the red, lowering it for disloyal
  vassals) work as before, but a vassal on relief isn't raised.
- *As built (stage 2):*
  - **Who asks:** only a vassal whose seat isn't vacant.
  - **The tests read** the day's life-support shortfall, which is stored on the planet,
    and monthly net income (the daily average × `time.payment_days`) per thousand.
  - **The liege answers either way,** and its answer travels back by courier. A liege
    with a vacant seat refuses.
  - **Swearing to another liege** drops any relief or pending request.

*(proposed, ambition round part 3: built)* **Ambition** (FAC-20): weekly, after the
defection check, never in the warm-up, and only while the seat is filled, a lord rebels
with probability

```
ambition.rebel_scale × ramp(s) × exp(−opinion / ambition.opinion_scale) × (0.5 + risk tolerance)
ramp(s) = ((s − ambition.share_floor) / (0.5 − ambition.share_floor))² above the floor, else 0
```

where s is its branch's share of the faction's combat power (static defence and sworn
commanders) and opinion is its governor's of its liege or its leader, whichever is lower.
Drawn from the events stream. It ends as a failing planet's secession does (SYS-16): a
root with its branch, or alone, its old root at war with it. `world.secessions` counts
both causes, `world.ambition_rebellions` only this one.

### SYS-12 Diplomacy `v1` `proposed`

*Implements:* DIP-1 to DIP-5. *Cadence:* weekly per root.

**War vote**, between peaceful neighbours, using each governor's own beliefs:

```
weight      = 1 + planets in the governor's branch
vote        = (dip.w_idle × idle combat power under them
             + dip.w_targets × what it could win or raid (below) ÷ its own planet's income
             + dip.w_strength × (own strength per planet / target's strength per planet − 1)
             + dip.w_peace × prosperity growth since the last war
             + dip.w_treasury × clamp(the faction treasury's fill (SYS-11) − 1, −1, budget.hoard_cap)
             ± dip.w_giant × lead   (+ against the strongest lawful faction, − against others; 0 for it; DIP-8)
             − dip.w_wars × wars ongoing − dip.w_losses × recent losses)
             × (0.5 + risk tolerance);  every term but w_targets' and w_giant's × keen (below) when it's above 0
declare if Σ weight × vote / Σ weight > dip.declare_threshold
```

*(hold round: built)* `armadas::winnable`: the enemy planets this lord could take straight in, needing a fleet, a
steward to leave in charge (FAC-16) and money past its reserve. Alone, or with a quarter, half, three quarters or
all of the fleets free to come at the least wage, the approach has to pass the tests an armada does (SYS-13):
value above 0, P(win) at least `army.min_win`, wages it can pay. Each counts its income + its spoils ÷
`value.invade_months`. With 2 or more commanders, `dip.raid_worth` × the income of enemy planets within
`dip.border_days` is added. Then keen = min(1, that total ÷ its own planet's income). `dip.vote_means` off: every
planet near counts in full and keen is 1, as before.
Strength per planet is a faction's combat power (static defence and sworn commanders) ÷ its planets;
`dip.strength_per_planet` off: the whole faction's, as before.
`lead = clamp((its power ÷ the next strongest's − dip.giant_ratio) ÷ dip.giant_ratio, 0, 1)`, not scaled by keen.

**The price of peace** *(proposed, peace round: built)*, each side's, as a share of the payer's
monthly income paid each month of the ceasefire; below 0, what it wants paid:

```
price = dip.price_strength × (1 − 2 × own share of the two sides' power)
      − (declarer only) (dip.price_demand + dip.price_vote × ln(support ÷ dip.declare_threshold))
      + dip.price_drift × months at war
      + dip.price_planets × planets lost + dip.price_power × power lost
      + dip.price_sieges × planets besieged + dip.price_empty × max(0, 1 − the faction treasury's fill)
      − dip.gain_weight × (dip.price_power × enemy power lost + dip.price_sieges × enemy planets besieged)
      − dip.price_taken × planets taken × 0.5 ^ (months since ÷ dip.taken_halflife_months)
peace when the two prices add to 0 or more; the payer pays half their difference
```

- **Power** is each side's at the declaration, split over its wars by its enemies' power
  now. **Losses** are shares of what the side had at the declaration, at most 1 (*found:*
  uncapped, a side that hired a fleet mid-war and lost it had lost thousands of times
  what it started with).
- **Talks** start after `dip.min_war_days`, then come every 0.5 to 1.5 ×
  `dip.talk_days`, from the diplomacy stream.
- *Found (8 seeds × 3 years):* wars ending in a ceasefire last a median of about 52 days;
  109 where the declarer took a planet. Taking a root ends a war at once.
- *Found, before the faction's treasury (FAC-23) paid it:* the deal is sized on the whole faction's
  income but the root paid it alone, so 87% of what was owed went unpaid.

**Suing for peace** *(replaced by the price of peace)*:

```
war_score  = − dip.s_planets × planets lost share − dip.s_power × fleet power lost share
             − dip.s_treasury × treasury trend − dip.s_months × months at war
if war_score < −dip.sue_threshold: offer tribute = dip.tribute_rate × severity × income
                                   per month, for dip.ceasefire_days
no offer is heard before dip.min_war_days
winner accepts if offer ≥ max(taken, hope)
  taken = planets taken a month × the loser's average planet income × value.invade_months ÷ 12
  hope  = dip.hope_share × hoped × winner's share of the two sides' power
          × 0.5 ^ (months at war ÷ dip.hope_halflife_months)
  hoped = the loser's monthly income within dip.border_days of the winner, at the declaration
```

Declarations, acceptances and ceasefire ends are facts that travel by courier (DIP-5).

*As built (MS-5):*
- **When:** weekly per root, and no declarations during the warm-up (GEN-10).
- **News travels (DIP-5):**
  - War, ceasefire and peace are facts. Both roots know at once; everyone else hears by
    courier and sharing.
  - These act on what they've heard: governors' budgets (defence threat, invasions, raids,
    war scouting), faction merchants' plans, and raiders and patrols choosing whom to
    engage.
  - These use the truth: osmosis, gates, and the vote itself.
- **Neighbours:** two factions border when any planet of one is within
  `dip.neighbour_days` of a planet of the other.
- **The vote's terms** *(proposed)*:
  - idle = the governor's commanders at their posts ÷ `value.power_ref`;
  - targets = the enemy's income within `dip.border_days` ÷ the governor's own income;
  - strength = faction power (commanders and static defence) ÷ the target's, − 1;
  - peace = faction income ÷ its income when the last war with this target ended, − 1;
  - treasury months = the governor's treasury ÷ its monthly operating costs;
  - wars = wars now;
  - losses = planets lost in them.
  Strength and wealth are read from the world, not beliefs, until facts carry them.
- **Suing** *(proposed)*:
  - The score uses the shares of planets and power lost since the war began, the
    treasury below zero against monthly income, and months at war.
  - The offer is `dip.tribute_rate` × min(severity, 3) × income a month.
  - The winner accepts by the formula above. Power is read from the world.
  - *Phase A round 2:* before it, the score also counted wars at once (`dip.s_wars`) and
    the winner valued only what it had taken. A faction in three wars sued at once, and
    with nothing taken yet any offer was accepted, so the median war lasted 7 days.
- **A ceasefire** stands down armies sent between the two. When it ends, peace records
  each side's income for the next vote.
- *(proposed, tuning pass part 2: built)* **Tribute is paid from what the paying
  faction's treasury holds,** as bounties are. What it can't pay is recorded
  (`world.ceasefire_unpaid`) and dropped. Before, the root paid in full whatever it held:
  in seed 7 of part 2's first run, ceasefires moved 5.6 billion in five years (fealty
  tribute: 0.4 billion), and the payers ended billions in debt. The offer is sized from
  the whole faction's gross income, but the root alone pays it; that's left for the
  human (DECISIONS 2026-10-25).
- **Roots changing:**
  - Relations are kept between roots.
  - A new root (defection, or an heir) forgets anything left from an earlier time as a
    root.
  - The heir of a captured root inherits its wars (MOD-5).


## War

### SYS-13 Armies, invasions, sieges and capture `v1`

*Implements:* MIL-7 to MIL-12, FAC-10. *Cadence:* events; siege rounds daily.

- *(armada round: built)* **Armadas (MIL-28) replace commissioning,** here and in "As built"
  below. A character deciding what to do (`armadas::campaign`) first weighs every muster and call
  for help it has heard of, then, once every `armada.look_days`, one of its own:
  - It counts on `armada.turnout` of the fleets that could reach the muster in time, sorted by
    the wage each would ask, and tries a dozen sizes from the cheapest up.
  - *(armies round: built)* The wages in `value` below, and the money it needs, are what's left after
    the faction's part: min(`armada.faction_share` × the wages, the faction's treasury − bounties owed).
    Each day `armadas::pay_day` draws that part first. Nobody joins once the fleets there and on the way
    reach `armada.enough` × the planned power.
  - *(hold round: built)* At the deadline, with nothing worth its present strength but something still
    worth the planned one, it calls again and waits 7 more days (`armadas::wait`), up to `armada.wait_days`.
  - *(hold round: built)* `armadas::turn_back`, daily for an armada standing somewhere and at each leg's end,
    for each siege of its faction's planets it has had time to hear of, within `armada.reach_days`:

    ```
    value = P × (its share × (bounties on the besiegers' ships + bounty.planet_months × income) + stake)
            − its wages − (1 − P) × net loss × cover
    P     = odds(A + the planet's defences + those holding it, besiegers), at least 1/3
    stake = the planet's worth if the leader governs it, × its tribute rate if it's a vassal's
    ```

    It goes if that beats what's left to gain from what it's doing, it can pay, and the trip is
    shorter than the siege has left.
  - *(part 3: built)* After a capture, `armadas::stay` (MIL-12) keeps it there for
    (`capture.stay_min` + (`stay_max` − `stay_min`) × V ÷ (V + the mean V of all planets)) ×
    uniform(1 ± `capture.stay_noise`) days, held within the two, and no more than its leader can
    pay; V is income × (`value.invade_months` + `gate_months` for a gate's holder).
  - *(part 2: built)* After that stay, or a gate's blockade, `armadas::carry_on` weighs the same
    targets from where the armada stands, by its leader's own facts. None, and it's paid off.
  - For every target within `armada.reach_days`, straight in or gate first:

    ```
    value  = P(win) × gain − wage × (days + P(win) × its stay) − (1 − P(win)) × net loss of its fleet
    P(win) = odds(A, D + relief that arrives before the siege ends);  gate first: the product of both fights
    gain   = its prize + its share by strength of the plunder and the root's bonus
    ```

    A lord's prize is `value.invade_months` (+ `gate_months` − `aftermath_months`) of the
    planet's income; for anyone else, the governor's share of `invade_months`.
  - It needs value above 0, P(win) at least `army.min_win`, and money for the wages.
  - A member joins if wage + share of the prize − expected loss − fuel beats its post (its planet's
    risk of falling) and what it gives up a day.
- **Commissioning** *(proposed)*: an invasion is a budget option (SYS-5) for governors at
  war or facing a pirate planet:
  `value = believed (target income + gate value + culture access) × P(win) − stipends × expected days − aftermath`,
  `P(win)` from believed strength against believed defence (static defence + known
  defenders).
- **Muster:** the commissioner calls its commanders and its vassals' commanders by
  courier. Each joins or refuses (a deed). The army departs when assembled or after
  `army.muster_days`.
- **Movement:** TIM-4, at the slowest member's speed, intent fixed, actions re-decided on
  events (fleeing a larger force, picking off a target within `army.detour_ratio` of the
  remaining trip).
- **Siege:** on arrival, battle with defenders present (SYS-14), with static defence
  adding power to the defender. Once no defending ships remain, daily rounds reduce
  static defence by attacker damage while it keeps firing back. **Static defence at zero
  and no defenders is capture.** A relief force that arrives joins as a new battle.
- *(tuning pass part 3: built)* **Defenders who come home mid-siege.** Only armed fleets
  count as defenders (`ready()`). With static defence at zero, defenders at home strong
  enough to stand by the retreat rule (SYS-14) are fought, and the battle's end resumes
  the siege. Weaker ones can't stop the capture, because a retreat at home leaves them
  there. Before, a rebuilt governor at home held its planet forever: nothing attacked it,
  and sieges ran over 1,000 days while the shipless piled up there.
- *(proposed, siege round: built)* **Two layers** (MIL-5, MIL-10). A level of
  either gives `defence.per_level` (MIL-25), at `defence.station_health` a unit for
  stations and `defence.planet_health` for the planet's own. A layer's fire is
  its health × `defence.station_fire` or `defence.planet_fire`. A day of siege takes

  ```
  full health × defence.pace × attack ÷ (attack + defenders' fire) × noise
  ```

  off the stations, then the planetary defences; full health is what the layer had when
  the siege began, if more than spending keeps up now. In a battle at the planet the
  layer under attack fires beside the ships, and the ships take their share of the blow.
  Not besieged, a layer regains `defence.regen` of full a day × the share of the day's
  parts it got, and one above what spending keeps up falls by as much. A gate's static
  defence stays one pool (MIL-17).
  - *(2026-12-26: built)* **Levels destroyed** (MIL-10). As a layer falls past a whole level's health, that level is down (`Planet.down`), and
    it regains health only up to what the levels still standing give. When a siege fails, `projects::after_siege` puts aside an
    economic project and has the planet choose again; a repair is `project.repair` of work. Capture clears them.
  - *(hold round: built)* **Cover** (MIL-10). `armies::holders`: those at home, and the members of any army of
    the faction covering the planet, helping it or gathering there. Each day, and whenever someone
    arrives, they sortie if odds(their power + the layer's fire, attack) is at least `army.min_win`.
    Otherwise, a day of siege:

    ```
    fire on the besiegers = layer fire + defence.cover_fire × F
    their losses          = combat.lethality × attack × F ÷ (F + layer fire) × cover
    cover                 = c × u + (1 − c),  c = min(1, room ÷ F),  room = defence.cover_room × both layers' fire + defence.per_level
                            u from defence.cover_whole (all standing) to defence.cover_bare (none)
    ```

    Damage too small to take a ship carries over to the next day, for both sides; it used to be lost.
  - *Found (8 seeds × 3 years), `defence.pace` 1 / 0.25 / 0.1 / 0.05:* median days to
    capture 2.1 / 5.2 / 11 / 14 (1.1 before), captured 78 / 66 / 55 / 52% (79%). Far
    planets are relieved most: the army's long approach through open space is seen.
- **Capture** *(proposed)*: the planet's happiness − `capture.happiness_drop` *(round 3;
  was × (1 − `capture.happiness_loss`))*,
  stocks × (1 − `capture.stock_loss`), population × (1 − `capture.pop_loss`); then keep
  or grant (SYS-11). Prosperity, `N × P`, falls with it and recovers through ordinary
  economics.

*As built (MS-5, part 1):*
- **Commissioning:** an invasion is a budget option for a governor whose faction is at
  war. It is one unit for the best enemy planet within `dip.border_days`:
  - value = P(win) × the target's monthly income × (`value.invade_months`, plus
    `value.gate_months` for a gate holder, less `value.aftermath_months`) *(proposed,
    wealth round)* plus its spoils (MIL-19);
  - cost = the stipends of the commanders it would use over about two weeks plus travel;
  - P(win) = A² ÷ (A² + D²), where A is its own commanders at their posts plus half its
    vassals', and D is the target's static defence plus its sworn commanders at home.
  One campaign at a time.
- **Muster:** a vassal answers the call if its opinion of the liege is at least 0, a
  deed either way. Its commanders leave after the courier's travel time, go to the
  commissioner's planet and join. The army leaves when everyone called has arrived, or
  after `army.muster_days` without the stragglers.
- **Moving:** the army moves as one, on the route for its faction (gates of enemies
  shut, WLD-13), at its slowest member's speed. Each fleet pays its own fuel. Armies
  don't fight on the way yet.
- **Siege:**
  - On arrival, the defender's commanders at home fight with the static defence beside
    them; the static defence takes no damage while ships remain.
  - Then daily rounds trade damage between the army and the static defence. The army
    retreats by SYS-14's rule.
  - Static defence at zero with no defenders is capture. A battle at the planet pauses
    the siege.
- **Calls for help:**
  - A siege sends a call to the planet's liege, arriving after the reference travel time.
  - The liege sends its own commanders at home as relief when P(win) against the
    besiegers is at least a third (a deed, `help_sent`). Otherwise the call is a missed
    deed and goes on up the tree.
  - Relief fights the besiegers beside the planet's defence. A lifted siege is a
    `border_held` deed for the planet's governor.
  - A liege answers calls in the order they arrive, not by favour yet.
- **Warnings ahead of the siege:**
  - A governor that learns from a sighting that an army it believes hostile means to take
    its planet warns its liege by courier.
  - A liege that learns its vassal is threatened decides at once. Relief goes on the same
    test as a siege's call, and garrisons the planet until the threat passes or
    `army.muster_days` go by.
  - A garrison there when the siege starts fights beside the defenders.
- **Capture:**
  - The deposed governor stays as an ordinary character; contracts it paid end.
  - The planet's vassals stay with the old faction: under its liege, or, if it was the
    root, under its most populous vassal, which becomes the root and inherits the wars.
  - Keep or grant runs from the commissioner. The keeper chooses the new governor from
    the army and its own commanders.
  - Its security spending restarts at zero, so a fresh conquest is weakly held.
  - *(proposed, round 2)* The conquering army garrisons it for `capture.hold_days`, then
    goes home. Without it, a planet could change hands 19 times in three years.
  - *(armada round, part 3: built)* The one above and the one below are replaced by
    `armadas::stay` (MIL-12). Relief arriving at a planet that has fallen fights the armada
    staying there and the planet's defenders, then goes home.
  - *(proposed, round 3: built)* **Garrisoning is a choice** (MIL-12). At
    capture the commissioner compares:
    - hold: value = P(loss) × the planet's capture value (SYS-13's gain), with
      P(loss) = E² ÷ (E² + A²), E the enemy power it believes is within
      `dip.border_days` and A the army's;
    - cost = the army's stipends over `capture.hold_days`, plus the defence value its
      home loses meanwhile (`value.defence` × home income × the army's power ÷
      `value.power_ref` × threat, for the same time).
    It holds if the value is larger, and goes home otherwise; moving on to a next target
    is the next budget week's decision.
  - *As built:* E is the power of the commanders at home on planets hostile to the
    army's faction within `dip.border_days` of the prize, read from the world as
    invasions read defence. In the round 3 runs about 30% of conquests were held.

*(proposed, war and fealty round: built)*
- **Mustering by joining** (MIL-9): a funded invasion first sends loan requests to the
  vassals whose commanders it wants (SYS-9), then posts the invasion as an objective on
  its board with the muster deadline. The commanders it pays and has borrowed each
  decide whether to join (SYS-9's objective score). At the deadline the army marches
  with whoever is there; with nobody, it's abandoned.
- **Relief by loan** (MIL-11): the siege's call for help is a loan request to the liege.
  The liege decides as now (P(win) ≥ a third), lends the commanders at home, and they
  travel as now; the vassal pays their stipends from the day they arrive and the liege
  records `deed.relief_used`. The liege's other tests (warnings, garrisons) work the
  same way.
- **Spoils** (MIL-19), at capture:
  ```
  spoils   = min(T, max(spoils.per_prosperity × N × P, spoils.treasury_share × T)),  T = max(0, treasury)
             taken from the captured planet (proposed, wealth round: the share of a hoard)
  share_i  = Σ over siege days of member i's combat power, ÷ the same for the whole army
  ```
  Days count from when a member joined the siege (the army's arrival, or later for one
  that joined later) to the capture.
- **Commissioning is unchanged** for now: its counted cost is still the stipends over
  the campaign. Whether the war vote and invasions should weigh expected bounties is
  OPN-41.
- *As built (stage 2):*
  - **The army marches early** once every request is answered and everyone called has
    arrived.
  - **A relief's loan starts when it sets out,** not when it arrives. Its fee and
    `deed.relief_used` come then too, for every relief, warnings' included. A gate
    holder relieving its own gate lends nothing.
  - **Days in the siege are counted** at each daily siege round, so the hours of its
    opening battle don't count. A planet taken on the first day is split by power at the
    time. Only the army's members at the capture share; the dead get nothing.

*As built (round 2): gate attacks and blockades* (MIL-17) *(proposed)*:
- **State:** every Lattice node has a gate record: static defence, the attack it's under,
  its captor (the planet whose army took it; its faction holds the blockade), when, and
  the army garrisoning it. The holder's day rebuilds the defence toward
  `blockade.defence_share` × `defence.per_spend` × the holder's security spending, unless
  attacked or blockaded.
- **Commissioning:** the invasion option also scores gates within `dip.border_days`:
  - an enemy's open gate: value = P(win) × the monthly income of the planets it serves ×
    `value.blockade_months`, with D its static defence plus any of its faction's armies
    garrisoning it;
  - its own faction's gate blockaded by an enemy, as its governor has heard: value with
    `value.retake_months`, D the captor's garrison.
  The best of planets and gates is the one unit. The army's target is the gate's holder,
  for sightings and warnings, and its objective the gate.
- **Moving:** armies and characters plan around gates blockaded by another faction as
  their facts say (an army by its commissioner's facts); a blockade by their own
  faction opens the gate to them, even an enemy's. One that arrives on or off the
  Lattice at a gate blockaded against it learns it and replans from there: along the
  Lattice if it was riding it, through open space if it was about to board.
- **The attack:** any of the holder's faction's armies garrisoning the gate fight first,
  a battle at the gate. Then daily rounds against the gate's static defence, as for a
  planet. The holder calls for help an hour in: it answers first, with its own
  commanders, then the call goes up the tree. Relief that finds the gate under attack
  fights the besiegers; one that finds it untouched garrisons it for `army.muster_days`.
- **Capture:** static defence at zero is a blockade. The army garrisons the gate for
  `blockade.hold_days`, then goes home. The captor's army and commissioner, and everyone
  at the planets the gate serves, learn it at once; others by sharing and couriers.
- **Retaking:** an army of the holder's faction arriving at a blockaded gate retakes it at
  once if nobody holds it, or fights the garrison and retakes it by winning.
- **Lifting:** the holder's weekly check lifts a blockade once the captor's faction and the
  holder are no longer hostile (peace, a ceasefire, the holder now the captor's own), or
  the captor turned pirate.
- **Trade:** osmosis between a planet the blockaded gate serves and any partner its
  reference route reaches along the Lattice stops.
- **Not yet:** merchants don't weigh a blockade's detour when picking a destination,
  only on the way.

### SYS-14 Combat resolution `v1`

*Implements:* MIL-13, CHR-15. *Cadence:* battle rounds hourly.

```
S_side     = Σ combat power of the side's ships (+ static defence for a planet)
each round, each side loses combat power:
           loss = combat.lethality × S_enemy × uniform(1 − combat.noise, 1 + combat.noise)
           removed as whole ships, weakest first, the commander's flagship last
retreat when S_own < combat.retreat_ratio(risk) × S_enemy   (bolder holds longer)
           a retreating side loses combat.retreat_loss of what remains
escape     each retreating fleet gets away with
           p = min(1, v_fleet / v_pursuer) ^ combat.escape_power
           v_pursuer = the fastest armed fleet on the other side
           one that doesn't get away stays in the battle and tries again next round
```

*(proposed, engagement round: built)* **Rules of engagement** replace the retreat line and
the retreat loss above, for battles. At the start of each round each side picks a stance:

```
p_away  = min(1, v_slowest_own / v_fastest_armed_enemy) ^ combat.escape_power   (1 if none)
point   = combat.stand − combat.stand_risk × (risk − 0.5)
          − combat.home_bonus     if in its own faction's space
          − pirate.stand          if it's a pirate already in the fight (PIR-16)
          − combat.slow_bonus × (1 − p_away)
ratio   = S_own / S_enemy
attack  if ratio ≥ point                                   fires in full
rout    if ratio < point − (combat.stand − combat.rout),   no fire; gets away with p_away
        or it's faster than every armed enemy, or unarmed
retreat otherwise                                          fires at combat.retreat_fire;
                                                           gets away with p_away × combat.retreat_escape
```

- **Risk** is the side's strongest fleet's risk tolerance. **Own space:** the battle is at
  one of its faction's planets, or nearer one than any other planet.
- **Getting away** is rolled per fleet as in the escape round, after the round's fire, by
  each fleet's own speed. A side that isn't attacking doesn't pursue, so two sides that
  both want out part. A planet's static defence always fires and never runs.
- **Starting a fight:** a raider, a patrol or a pirate engages only if its own stance
  against the quarry and its escort would be attack (pirates also keep
  `pirate.attack_odds`, PIR-16).
- **Hired patrols** (WLD-9, alarm round): a Security contract makes its holder a member of
  its employer's faction for the job (not an Authority one), and taking it tells the
  patrol whom its employer is at war with. A patrol engages a raider hostile to it either
  way, so one that switched off its employer's gate is an enemy before news of the war
  arrives.
- `combat.retreat_base`, `combat.retreat_risk` and `combat.retreat_loss` still drive army
  decisions (holding a siege, MIL-10), bounty hunts against invented pirates (MSN-10),
  and commanders' estimates of what a defeat costs.

- **Pods:** each destroyed character's pod dies with probability `pod.death_p` (CHR-15).
  *As built (MS-5):* a surviving pod lands at the nearest planet whose faction isn't at
  war with the pilot's, and every contract that needed the fleet ends (CHR-16).
- **Cargo:** a destroyed merchant's cargo is destroyed with share `combat.cargo_destroyed`;
  a raiding winner takes up to its capacity from the rest; the remainder is lost (a sink,
  MIL-15).
- *(later)* Calibrate `combat.lethality` and `combat.noise` against rendered combat
  (OPN-23).

*As built (MS-5):*
- **Damage:** damage below a ship's combat power carries over to the next round.
  Zero-power ships go at the first damage.
- **Retreat:** the side's risk tolerance is its strongest fleet's. A retreating side
  pays `combat.retreat_loss` of its remaining power as damage, then leaves.
- *(proposed, escape round: built)* **Escape (MIL-13):** a retreating side's fleets roll
  one by one, in the side's order. The retreat loss falls only on those that got away;
  the rest stay in the battle, and if none are left the other side wins. A merchant and
  its escort roll once, at the slower's speed. Static defence doesn't pursue, so a fleet
  facing only a planet's defence always gets away. A bounty hunter's fight with an
  invented pirate (MSN-10) has no pursuer speed and is unchanged. A character with no
  ships has nothing to catch and always gets away. The ledger counts `escapes` and
  `run_down` (fleets caught, per round).
- *Fixed (escape round):* an escort whose merchant was lost in the fight used to be left
  in open space for good, with no route and nothing to wake it. After the fight, or once
  it gets away, it goes back to the planet it last landed at.
- *(proposed, escape round: built)* **Disabled ships (MIL-13, MIL-15):** a ship removed
  in a battle is disabled instead with `combat.disable_p` (0.5). It counts as lost to its
  owner (insurance, kills) as before. A fleet whose last ship is disabled keeps all its
  cargo aboard: none of it is destroyed. At the battle's end each of the losers' disabled
  ships joins the first winner with ships; the winners' own are wrecks. A warship or scout
  stays in the fleet if it has room (`fleet.max_ships`), else is sold for parts at the next
  port like a cargo hull. A freighter or
  courier adds its hold, so the winner can take the cargo, and is broken up at the next
  port once the cargo is sold: `ship.resale` of its worth in parts, sold into that market
  (counted as produced). A raider with a prize gives up its hold and heads home.
- *(escape round)* **Loot at home:** a war raider sells its loot at home; what home won't
  buy goes on one merchant's trip to wherever it fetches most, then it returns to its
  post. A pirate sells only at its pirate planet (PIR-5), and what that won't take is lost.
- *Fixed (escape round):* a leg's hold (`wait`) was never counted when the leg started, so
  raiders, patrols, scouting sorties and bounty hunters never held station: each touched
  its waiting point and turned for home at once. It counts now.
- *Speeds (escape round):* tier-1 speeds are courier 0.3, scout 0.3, gunboat 0.25,
  freighter 0.15, and `ship.tier_speed` 0.8 makes each tier up a fifth slower: a
  tier-3 gunboat (a capital ship) 0.16, a tier-3 freighter 0.096. The courier stays fast;
  it carries little. *(2026-12-26)* Each of the thirteen ships has its own now (tunables.md), 0.11 to 0.32.
- **Static defence** never retreats; the planet's defenders can.
- **Accounting:** losses go into the war ledger, and destroyed cargo into the goods
  ledger.

*(proposed, war and fealty round: built)* **Kills** (MIL-18): each round, the ships a
side destroys are credited to its members by their share of the side's combat power
that round; static defence's share credits nobody. Each credited kill adds `bounty.share`
× the ship's price to the member's tally with its root, if the two sides' factions are at
war (a pirate counts as at war with everyone). The faction's treasury (FAC-23) pays the tallies at its root's monthly
payment; what it can't pay is `deed.bounty_unpaid` for each commander owed and stays
owed. Pirates and characters with no faction earn no bounties; pirates live on loot
(MIL-15).
- *As built (stage 2):*
  - **Shares are taken at the round's start,** so a fleet destroyed in the same round
    still gets its credit.
  - **Retreat losses are kills** for the side being retreated from.
  - **The victim's faction is read** before its contracts end.
  - **Tallies are kept per root** and paid after stipends, in part when money runs short.
    A creditor that died or turned pirate is dropped.
  - **Tallies move with the root** (SYS-13, FAC-17); a faction that's gone drops them.

## Information

### SYS-15 Facts, sharing, couriers and scouts `v1`

*Implements:* INF-2 to INF-12. *Cadence:* events.

- **Observing:** landing at a market records its prices and stock; a detection (TIM-6)
  records a sighting; visiting a sector records its risk.
- **Sharing:** landing at a planet of your faction (as member or contract holder) merges
  facts with its governor; members who detect each other in open space merge too. Merge
  keeps the newer of each subject (INF-4).
- **Automated couriers:** every governor with vassals schedules a run to each direct
  vassal every `courier.interval_days` (shorter with more spend). The arrival event merges
  facts both ways and delivers orders, missions and requests. A run costs
  `courier.run_cost` (a sink).
- **Calls for help:** a governor that learns of a threat sends an immediate courier to its
  liege, who decides relief by the budget model, ordered by opinion (MIL-11). Relief
  orders travel by courier too.
- *(proposed, war and fealty round: built)* **Requests and deadlines** (INF-16):
  every request (a loan, tribute relief, a call for help) carries a deadline, which is
  a scheduled event at the sender; at it the sender acts on what it has. No exchange
  waits for a reply, and none is resent.
  - *As built (stage 2):*
    - **A loan request's deadline** is the army's muster deadline.
    - **A relief request's deadline** is the courier's round trip plus a budget week,
      checked at the vassal's weekly decision.
    - **A call for help** is as before: it passes up the tree, with no deadline.
    - **Blockades don't stop messages yet.**
- **Scouts:** a planet posts a scout mission when it believes a threat within
  `scout.threat_days` or is a border planet at war; a root posts faction scouting. The
  scout flies to the target, records sightings, and its facts merge with the poster's on
  return.

*As built (MS-5):*
- **Facts beyond prices:** risk per sector, seen at each leg's end in open space and at
  each planet; war and peace states; sightings of armies with their power and intent.
- **Sightings:** anyone who comes within range of an army records one (INF-9: sightings
  aren't private). A scout on a mission also puts it in the packet it carries home.
- **Threat scouting:** a border planet at war (a believed enemy planet within
  `dip.border_days`) posts a scout mission toward the nearest enemy planet. It's flown as a
  sortie (no landing), holding half a day off the target.
  *(proposed, sweep round: built)* Now a sweep: the two sectors holding believed-enemy
  planets nearest its planet (sector centre within `scout.sweep_reach`, 3 sector widths),
  flown planet → nearer sector's centre → the other's → planet in open space, with no
  stop; one sector if only one is in reach. Its target is the nearest enemy planet. Pay is
  `scout.sweep_pay` (1000) per sector width of the whole loop, fixed when posted (it still
  grows on the board), found or not. The deadline counts the loop at
  `travel.space_speed`; a character weighs it at its own fleet's speed, with no fuel, and
  a hull without a Lattice Drive may fly it. On seeing an army of a faction at war with its
  planet's root, before its last leg, it drops the rest of the loop for a straight leg
  home. Measured: `world.scout_news` (enemy armies brought home), `world.sweeps_cut`.
  The root's trade scouting is unchanged.
  *(proposed, sweep round: built)* **A sworn scout:** a scout contract paid by the period
  (`scout` kind, period a month), so it counts as its employer's faction (a one-job border
  scout contract counts too, while on its sweep). The weekly budget (SYS-5), after
  commanders: a planet that believes it's at war with none hires the fastest armed
  candidate (SYS-9's list, not a commander, no cargo) whose stipend fits the month's money
  left and who takes it: the stipend for its fleet's power (MIL-2), plus
  `scout.sworn_share` × `scout.sweep_pay` × its speed × a month of sweeping, must beat its
  earnings. It serves `scout.term_months` (3); after that it's let go at peace or with the
  treasury in debt, else its pay follows its fleet. Paid with the stipends. Between sweeps
  it serves at home like a commander: it defends (among the planet's ready fleets, not marching), may
  be sent on an alarm, isn't raided out, lent or mustered, and buys scout ships. Each
  week, if it's home, it takes the sweep on the board, else one planned with no reach
  limit, at `scout.sworn_share` of the pay; when it isn't, the board gets one within
  reach. Measured: `world.scouts_hired`, `world.scouts_released`, `world.sworn_sweeps`.
- **After every merge** into a governor (courier, mission return, a member landing), its
  sightings are checked for threats (SYS-13).

*As built (MS-3):*
- **Facts:** facts are prices only, one per market: every lawful good's price and stock
  at the time seen. Sightings, risk and diplomatic states arrive with the systems that
  use them (MS-5, MS-6).
- **Members:** a member is a governor in the faction, or the holder of a standing
  contract with one of its governors. One-job contracts don't count.
- **A governor** observes its own market whenever it shares.
- **Automated runs:** a run is due for every sworn planet every
  `courier.interval_days`, staggered. It takes the reference travel time each way and
  carries a copy of the facts.
- **Open space:** members merge at most every `space.meet_cooldown_hours`.

### SYS-16 Piracy `v1`

*Implements:* PIR-1 to PIR-16, ECO-13. *Cadence:* events and daily.

*(proposed, market overhaul stage 1: built)* Smugglers are paid from the citizens' purse.

*(order round: built)* **Weekly, each lawful planet with a governor,** after the warm-up (ECO-13), with order O:

```
p = civil.revolt × ((civil.revolt_below − O) ÷ civil.revolt_below)²     0 at civil.revolt_below and above
    × clamp(1 − W ÷ (civil.garrison × N ÷ 1000), 0, 1)                  W the fleets there, N in thousands
```

Drawn from the events stream. With no vassals, and where the power of the pirate planets within `pirate.range_days` of open
space is above that of its own faction's other planets there, it turns pirate. Otherwise it becomes a root with its branch and its
old root declares war on it; a root does nothing. `world.revolts` counts both. It replaces the comparison of lawful and pirate
income (`pirate.flip_scale`, `pirate.legal_kept`, `pirate.smuggle_days`, `pirate.need_support`).

*(guard round: built)* **Guards** (MSN-17), weekly for a planet with p above 0 before any fleets, not under siege. What it lacks is

```
short = civil.garrison × N ÷ 1000 − the fleets of its governor and sworn commanders in no army − guards there or on their way
days  = clamp(civil.settle_days × ln((O* − O) ÷ (O* − civil.revolt_below)), civil.guard_min, civil.guard_max)     O* with the garrison there
```

- Over `scout.min_combat`, a `GuardCall` event reaches its liege after the trip; a root's own planet goes straight to the mission. The
  liege sends an army marked `guard` from those ready to march, at their usual pay, and posts what's still short.
- The mission is an army marked `guard`, mustering at the planet until its days are up, which counts as holding it (SYS-13). Free characters
  hear and weigh it as they do an armada (SYS-9), over the days left, with no enemy and no prize. Its wage is the lowest at which
  those within `armada.reach_days` who'd come add up to `short`, or `armada.wage_max` if they don't, capped by what the payer has
  after a month's costs and by the chance of losing the planet in those days × `value.invade_months` of its income (× the tribute
  rate for a liege). Under `armada.wage_min` there's none. Pay is × `short` ÷ their power if that's more.
- A commander weighing any armada adds stipend × `armada.stake_months` × what its staying takes off the chance of a revolt while it's away.

**The habit** (PRD-6) is a running average of use ÷
a full use over `pirate.habit_days`; it adds `pirate.habit` × itself to the craving.

*Until stage 2:*


- *(proposed, round 3: built)* **A planet fails with a weekly chance,**
  `p = rebel.scale × (u(H)^rebel.power for H < 0 + rebel.w_debt × clamp(debt ÷ (pirate.flip_debt × monthly income), 0, 1))`,
  drawn from the events stream, warm-up included. Hunger acts through H. *(proposed,
  round 4)* Debt counts in months of gross income (`pirate.flip_debt` 1), not of
  operating costs (it was 3): with making goods costing money, operating costs no longer
  measure what a planet turns over. *Before round
  3:* a planet failed after `pirate.flip_days` in deficit with a debt past
  `pirate.flip_debt` months, or after `rebel.days` unhappy and starving.
- **A failing planet with no vassals turns pirate.** It leaves its faction, its labour
  moves wholly to contraband, its costs drop to `pirate.cost_mult`, dues stop.
- *(proposed, round 2)* **A failing planet with vassals secedes:** it becomes a root with
  its branch, forgets any relations from an earlier time as a root, stops paying
  tribute, and its old root declares war on it. A failing root with vassals does
  nothing (OPN-37).
- **A commander goes broke** when wealth stays below zero for `char.broke_days`. Then,
  if it knows a pirate planet: with probability `pirate.turn_p(risk)` it travels there
  (running costs suspended), renounces and is hired at `pirate.salary`; otherwise it
  sells ships until solvent (EXP-9 compares). *(proposed, tuning pass part 4)* Weighed
  once a broke spell, on its first day past `char.broke_days`; the chance is
  `pirate.turn_p` × risk for risk ≥ `pirate.turn_min_risk`, else 0. Debt is written off
  on renouncing (ECO-13).
- *(proposed, tuning pass part 4)* **A pirate with nothing better raids on its own**
  (PIR-16): from a pirate planet, a sortie toward a lawful planet within
  `pirate.range_days`, weighted by population, drawn from the characters stream; from
  anywhere else, back to the nearest pirate planet it knows. A pirate's bottom-rung hull
  is a tier-1 scout and its rebuild class is the gunboat.
- *(proposed, tuning pass part 4)* **Bankruptcy** (CHR-16): selling ships ends the broke
  spell either way. Still in debt with one hull, the hull is sold unless it's the bottom
  rung's (a tier-1 courier, or a pirate's scout), the debt is written off as
  `money_created`, and the character starts at zero. The turn is weighed at the first
  planet past `char.broke_days`, so one in transit waits to land.
- **Raiding:** a pirate commander picks the sector maximising
  `Σ believed merchant traffic × cargo value at its home pirate planet's prices × detection chance`
  within range, patrols it, attacks merchants it detects, and returns to sell loot.
- **Pirate missions:** a pirate planet posts legal-goods runs when a life-support fill
  is below `pirate.need_fill`, and smuggling runs when contraband fill is above
  `pirate.surplus_fill`. Pirates offer them to independents with risk tolerance above
  `pirate.smuggler_risk` on contact, and hail the player (PIR-10).
- **Selling contraband in lawful space:** a smuggler landing at a lawful planet faces an
  inspection roll (SYS-17). If not caught, it sells to the population at
  `pirate.contraband_price` × demand, where
  `demand = N × good.consumption[contraband] × (1 − s(H)) ÷ 2`, saturating at
  `pirate.demand_cap`, where s(H) is u(H) signed like H *(round 3: the signed form of
  the old `(1 − H)`: 1 when miserable, ½ at neutral, toward 0 when content)*. New money (ECO-1), untaxed.
- **The pirate relation** moves by `pirel.accept`, `pirel.success`, `pirel.fail` and fades
  toward `pirel.rest` (hostile) at `pirel.fade` per week.

*As built (MS-6, part 1):*
- **The pirate faction:**
  - Pirate planets and full pirates form one faction with no root.
  - They take no part in diplomacy, are hostile to everyone outside them, and have no
    osmosis with lawful markets.
  - Full pirates route without the Lattice; a pirate planet's gates are shut to everyone.
- **Turning pirate:**
  - The check is weekly.
  - The flipped planet's governor turns with it, and contracts it paid end.
  - Its vassals become roots at peace. Its contraband takes its first slot at high
    efficiency, with all its labour, and labour doesn't shift.
  - Its forgiven debt counts as money created (ECO-13).
  - Governors within `dip.neighbour_days` see it happen; others hear. Landing shows every
    planet in that system.
- **A pirate planet:**
  - Its population buys contraband from its own market, right after life support.
  - Its budget buys only static defence. It keeps every commander who joins, at
    `pirate.salary` of the stipend (proposed).
  - It can be invaded by any governor who knows of it. Capture restores its old goods
    and destroys its contraband.
  - No invasions during the warm-up (GEN-10).
- **Broke commanders:**
  - They go to the nearest pirate planet they know of, with chance equal to their risk
    tolerance (all of them under `pirate.turn_all`).
  - They ride the Lattice as lawful until they arrive, renounce every contract, and are
    hired.
- **Pirate raids** *(proposed)*:
  - Weekly, each pirate commander at home stays, patrols or raids, by weights `pirate.home`, `pirate.patrol` and
    `pirate.raid` × (1 + the planet's worst life-support shortfall) *(pirate fleet round: built; PIR-22)*. A patrol holds
    `raid.days` at the middle of a sector within `pirate.patrol_range` of the haven's. Before that the haven buys the next gunboat
    for each, the weakest first, from `pirate.fleet_spend` × what its treasury holds above its reserve.
  - *(quitting round: built)* A pirate worth less than the fleet it's known by waits at a pirate planet for one ship at a time,
    `pirate.refit_days` each, paid for when ordered: its haven orders the cheapest it's missing from money above its reserve, else
    it buys the next gunboat itself. It isn't sent out meanwhile. With no ship and none to be had, and no siege on, it gives up:
    no contracts, the pirate relation at rest, the nearest lawful planet, and the bottom rung (PIR-24, CHR-16).
  - A pirate at its haven with no contract is hired again if the payroll with it is within the budget's means (SYS-5).
  - The target is a lawful planet within `pirate.range_days` of open space, weighted by
    income (`pirate.rich_targets`), which stands in for believed traffic.
  - They attack anyone below neutral with them (PIR-9) and sell loot only at home
    (PIR-5).
*As built (MS-6, part 2):*
- **Runs:**
  - Weekly, a pirate planet posts a legal-goods run for each life-support good under
    `pirate.need_fill`, sized back to its reserve, and a smuggling run for its contraband
    surplus over `pirate.surplus_fill`.
  - On contact, a pirate offers its home's best run to an independent with risk
    tolerance above `pirate.smuggler_risk`. That sets the pirate relation to neutral at
    least, and the run is taken when the character is next free with an empty hold.
    *(giant round: built)* No pirate attacks it while it's on the run, however far the relation fades.
- **Smuggling:**
  - At the haven, the smuggler buys contraband from its market (PIR-6). It takes it to
    the most populous lawful market it knows, discounted by distance.
  - It sells to the population, whose daily wish is `N × consumption × (1 − s(H)) ÷ 2` (SYS-16), capped at
    `pirate.demand_cap` per thousand. *(smuggler round: built)* They hold up to `full = wish × pirate.stash_days` in
    the planet's stock and use `stock ÷ pirate.stash_days` a day. With `room = full − stock`, the price is
    `pirate.contraband_price × base × room ÷ full`, falling as they buy.
  - The money is population spending (ECO-1), untaxed. What doesn't sell goes on to the
    next market, or overboard.
- *(smuggler round: built)* **Merchants** (PIR-21, `pirate.merchants`): an independent with risk tolerance above
  `pirate.smuggler_risk` adds to the trips it weighs (SYS-7), for each pirate planet it has news of and each lawful
  market it knows:
  - here → pirate planet, with the lawful load that pays best there, if any → market, with contraband. At a pirate
    planet, or with some aboard, straight to the market.
  - `profit = sale down the price above × (1 − chance caught) − what it cost`, the chance being
    `1 − (1 − landing)(1 − Lattice)`: `sus.detect` − its stealth + `sus.pirate` × relation, and `sus.lattice` − its stealth.
  - What each street pays and has room for, and what each pirate planet asks and holds, are part of a market's price fact.
  - It sells none below `pirate.dump` × base, and takes the rest elsewhere. Loading raises its pirate relation by
    `pirel.success` (`world.merchant_runs`).
- *(giant round: built)* **On the Lattice:** the first time in a trip that a ship boards with contraband, the
  Authority finds it with chance `sus.lattice` − its stealth: confiscated, and `deed.caught` with the Authority.
- **Legal goods:** the runner buys at the cheapest lawful source it knows, sells into the
  haven's market, and gets `pirate.legal_bonus` a unit from the haven.
- **The relation:** success raises it by `pirel.success`; failure or being caught drops it
  to `pirel.fail`. No contract: a run isn't a commander's contract, so it doesn't make
  the runner a full pirate (PIR-11).

### SYS-17 Suspicion and spies `v1`

*Implements:* INF-13, INF-14, MSN-11, PIR-15. *Cadence:* events; spy jobs weekly.

*(proposed, court round: replaces the per-faction meter and salaried spies)*

```
detection(planet) = sus.detect × (1 + sus.police_per_unit × policing ÷ value.security_unit
                                  + sus.war when its faction is at war)
stealth(c)        = c.stealth + stealth.hull if every ship it flies is a courier hull
exposure          = max(0, detection − stealth(c)) + extras
c.suspicion      += exposure;   caught with chance min(1, c.suspicion)
survived          → c.stealth += stealth.gain × (1 − c.stealth ÷ stealth.max)
```

- **An exposure is where there's something to find:** landing at a lawful planet with
  contraband aboard; a spy landing at the planet it was sent to, and again while it
  copies its data; a spy in open space meeting a ship of the faction it's spying on
  (detection `sus.ship`), at most once per `space.meet_cooldown_hours`, as members who
  meet share news at most that often (SYS-15).
- **Extras:** `sus.pirate` per point of pirate relation above neutral, `sus.no_trade`
  for a spy that bought nothing for cover, `sus.muster` for one lingering where an army
  is forming.
- **Suspicion is per trip:** it resets to 0 on any landing that isn't an exposure.
- **Caught with contraband:** it's confiscated and the governor there takes the `caught`
  deed.
- **A spy caught:** the job fails (MSN-3), the governor there takes the `caught` deed,
  the spy is **flagged hostile** to that faction, and the planet's commanders at home
  attack it. A flagged character is fair game for that faction's patrols and raiders
  until it lands somewhere it isn't exposed.
- **Policing** is a budget option for planets whose population buys contraband. Its
  units are worth the share of income contraband costs in productivity ×
  `sus.police_effect`; spend is a monthly sink.
- **Not yet:** the Authority's inspections on the Lattice; a lasting suspicion stat, if
  spies never fail (INF-14).

**Spy jobs (MSN-11):**
- **Who pays:** the planet's steward, from its own money (FAC-16), or its governor from
  its share when there's no steward.
- **How much:** monthly, before it spends at court, a lawful planet whose information
  says its faction is at war sets its payer a **spy allowance**:

  ```
  allowance = spy.share × threat × (1 − risk ÷ 2) × the payer's own income
  ```

  `threat` is the budget's (SYS-5): 1 + `value.war_mult` at war, + `value.border_mult`
  with an enemy within `dip.border_days`. A cautious payer spends all of it, a bold one
  half and keeps the rest for court (REL-15). At peace it's 0, and what's left at the
  month's end lapses.
- **When:** weekly, against the believed-enemy planets within `spy.range_days` whose
  markets the planet has heard of least recently, one job per target not already on
  its board or under way, as many as what's left of the allowance covers. All of them
  can be open at once.
- **Defence comes first:** spy pay can come from the payer's nest egg, below
  `court.reserve_months` of its own income; its court spending can't touch what's left
  of the allowance.
- **The target:** a target with vassals of its own gets a **copy data** job, any other
  a **landing**.
- **Pay:** `spy.pay` a day of the round trip, × `spy.copy_mult` to copy data. It
  leaves the payer's money and the allowance when posted and doesn't grow while open;
  it comes back to both if the job expires or fails.
- **Who takes it:** an independent with a hold and a Lattice Drive, by the usual offer
  score, its smuggling skill counting. The one-job contract is secret: to everyone
  else it's still an independent trader, with neutral standing and the Lattice open to
  it.
- **At the target:** it buys for home as cover, and records every army there as a
  sighting with its intent. Then the landing's exposure. To copy data it then takes the
  planet's information, everything its governor knows, and faces a second exposure.
- **Home:** it sells its cover cargo, the planet takes its news and checks it for
  threats (SYS-13), and it's paid.


- **Spies** *(proposed)*: a spy holds a **secret** contract with its planet, so to others
  it reads as an independent and keeps neutral standing (and Lattice access). It travels
  to enemy planets, records what it sees there (musters, prices), and returns to report.
  Caught: attacked, contraband confiscated, opinion down.

## Population of characters and the world

### SYS-18 Characters: generation and death `v1`

*Implements:* CHR-5, CHR-6, CHR-15. *Cadence:* daily.

If the living character count is below `char.target`, spawn up to `char.spawn_per_day`
at random lawful planets weighted by population, with the planet's culture, risk
tolerance drawn from `char.risk_dist`, wealth `char.start_wealth` and a shuttle. `char.warriors` of them take the warrior's
line from there and the rest the merchant's (MIL-30). Characters die only by pod roll (SYS-14).
*(proposed, roles round: built)* That includes governors now (MIL-20); a governor's
death starts a succession (SYS-22). *As built:* a governor's pod makes for its own
planet, and a governor without a fleet governs on at home; it doesn't buy ships.

*As built (MS-3):* the armed hull is a scout and the unarmed one a courier, of the
planet's culture. A new character knows its own planet's market. The starting world
fills `char.target` the same way (GEN-9).

### SYS-19 Risk `v1`

*(pirate fleet round: built)* A pirate serving at its haven counts as a hostile day in that sector each day (PIR-22).

*Implements:* TRD-16, INF-6. *Cadence:* daily.

```
risk_s = EMA over risk.window days of (raids in s + risk.presence × pirate ship-days in s)
         − risk.clear × Authority mercenary days in s, floored at 0
```

*(enclave round: built)* **Unnamed pirates** (PIR-20): each open-space step, a loaded lawful ship below neutral with
the pirates, not in a fight within `space.engage_cooldown_hours`, is ambushed with chance
`1 − exp(−risk.ambush × risk_s × step)`, by `hunt.power × min(risk_s, hunt.risk_max)`. SYS-14's rounds at once, the escort
beside it, with chance `slip` a round to get away *(2026-12-30: by its speed, SYS-7; `risk.slip` whatever the ship before)*. `1 − combat.cargo_destroyed` of the cargo lost goes into the stock of the
nearest pirate planet within `pirate.range_days`. Nothing is added to `risk` (`world.ambushes`, `_beaten`, `_lost`, `world.ambush_loot`).

*(2026-12-30: built)* **Tribute** (PIR-25): where pirates would start a fight with a ship in open space (SYS-14), or unnamed ones ambush it, it pays instead if
`fee × (0.5 + risk tolerance) < P(lost) × (cargo's cost + ships' price − insurance)`, with
`fee = pirate.tribute_cargo × cargo at base prices + pirate.tribute_ships × ships' price`. `P(lost)` is 0 if it would stand and fight, and otherwise 1 − its
chance to get away; for an ambush, 1 − `slip`, if its side is the weaker. *(2026-12-30)* But with chance `pirate.tribute_sure × P(lost)` they attack without asking. Pirates then spare it for `pirate.tribute_days`. Paying a named pirate counts as a raid for `risk_s`,
as the fight would have (`world.tributes`, `world.tribute_paid`).

The truth is exposed to the rendered game for ambient spawns (TRD-15). Characters observe
it on visit and share it as a fact.

*As built (MS-5):*
- **Inputs:** raids are engagements started by raiders. Hostile ship-days are raiders'
  time in open space (pirates join in MS-6). Patrol days stand in for the Authority's
  mercenaries (MS-6) with planets' security patrols.
- **Raids** *(proposed)*:
  - Each week at war, every commander at home but one is sent with chance `raid.share`
    toward the nearest believed-enemy planet within `dip.border_days`.
  - It holds `raid.standoff` short of the planet for `raid.days`, engaging members of
    believed-enemy factions that come in range, then goes home. *(escape round)* A planet
    on the network is watched from halfway along its gate lane instead, and patrols hold
    there too; the hold only began to count in the escape round (SYS-14). *(boost lane
    round)* At the gate itself now, where it switches the boost lanes off (below).
  - Loot: the winner takes cargo up to its capacity after `combat.cargo_destroyed`; the
    rest is lost. A raider sells its loot at home. *(escape round)* A disabled cargo ship
    brings its hold and all its cargo (SYS-14).
- **Security missions** (MIL-5) *(proposed)*:
  - A planet whose believed sector risk passes `security.risk_post` posts one: a patrol
    over its own space for `security.days`, at `security.pay` a day.
  - The patroller engages raiders of factions it believes hostile, and counts as clearing
    while out.
- *(proposed, boost lane round: built)* **Boost lanes (WLD-9):**
  - Each on-network group's interchange is joined to each planet of the group by a boost
    lane each way. A trip along it is three legs: `travel.boost_gap` (0.02 sector widths)
    of open space at the fleet's own speed, a `Boost` leg at `travel.boost_speed` (2, the
    Lattice's speed) whatever the ship, and the gap again. The gaps are open space like
    any other, so a ship can be met there and no trip is free of risk; the boost leg
    isn't, so nothing on it meets anything. A lane shorter than both gaps is one open-space
    leg. Every part carries its gate (`Leg::gate`). Routing costs a lane as its gaps at
    `travel.space_speed` plus the rest boosted. No fuel. *(2026-12-30)* Ships without a Lattice
    Drive and pirates use them too, though not the gates (WLD-11). `travel.boost_speed` 0: no lanes,
    and no gate goes dark.
  - *(2026-12-30)* **A planet off the network has one of its own** (WLD-26, GEN-5), the same three legs, to a
    `Mouth`: a node on no road. It never goes dark.
  - *(2026-12-30)* **Not every planet has its lane** (WLD-26, GEN-5): one without is flown to and from its gate, as when dark.
  - **Dark:** each space step, a gate is dark while a raider (a pirate, or a member of a
    faction at war with the holder's) holds station within `space.detect_range` of it,
    and lit once none does. Passing ships don't switch it off. A boost leg started while
    its gate is dark is flown as open space at the fleet's own speed. A leg already
    under way finishes as it began.
  - **The alarm:** a gate dark `security.alarm_hours` (*alarm round:* 0, at once; was 12)
    gets a security mission from its holder (once per darkness). Untaken after
    `security.alarm_send_days` (2), the holder sends its strongest sworn commander at
    home on it, unpaid beyond its stipend (`world.alarms_sent`). *(alarm round)* It pays a flat `security.alarm_pay`
    (500), which doesn't grow while it waits on the board. The patrol waits at the gate
    at most `security.alarm_days` (3). When the gate lights, the alarm comes off the board
    and a patrol out on it heads home. Home with the gate lit, it's paid; still dark, it
    has failed. A character weighs the job by the trip it is: out to the gate at its own
    speed, an hour there, and back by the relit lane. Ordinary patrols hold at the gate too, riding the lanes there
    when lit.
  - Raiders and patrols wait at the gate itself. A merchant that meets the raider fights
    or runs by the combat rules (SYS-14); one that escapes carries on along its route. A
    raider that retreats from a fight gives up its hold and heads home (as a raider with
    a prize does), so a patrol that beats it relights the gate.
    Routes count the sectors of their boost legs toward believed risk, since a lane can
    go dark.
  - Measured: `world.gates_dark` (times), `world.dark_days` (gate-days),
    `world.dark_legs` (legs flown dark), `world.alarms`.
- *(proposed, roles round; built in the board round)* A character hunting a spawned bounty
  (MSN-6, SYS-23) counts as patrol days in its sector while there, like a security patrol.
  Its kills of spawned targets don't enter `risk`.

### SYS-20 The Trade Authority `v1`

*Implements:* FAC-13, FAC-14, ECO-10. *Cadence:* monthly.

Collects `dues.access` from every lawful planet and `dues.gate` from gate holders, and *(2026-12-31)* `dues.hop` from every
lawful planet with a hop lane (`governor::dues_owed`).
*As built (MS-4):* each planet pays at its monthly payment; gate holders are the holders
of on-network groups.

*As built (MS-6):*
- **Clearing contracts:** weekly, the Authority posts up to `authority.contracts` of
  them, for the riskiest sectors (above `authority.risk_post`) that hold an on-network
  lawful planet, while its treasury covers them.
- **A contract** is a patrol from that planet of `authority.clear_days`, paid from the
  Authority's treasury. Completing one raises the Authority's opinion of the mercenary.
- *(pirate fleet round: built)* **Real fleets** (PIR-23): each sector remembers the last pirate to start a raid there. When
  the bounty planet of a sector at `hunt.fleet_risk` or more has its week, its root sends the nearest sworn commanders at
  home, within `hunt.reach_days`, till their power is `hunt.odds` × the best fleet the pirate is known by, one hunt a pirate a
  faction. On station, `1 − exp(−hunt.find × days)` finds a quarry within `hunt.track`, and the party diverts to
  it. The encounter joins everyone in the party within `space.detect_range` on one side. Its fleet destroyed, all are paid at home;
  else each gets the share of the fleet's worth that the party destroyed; with none destroyed the job fails. *(mission fixes: built)* The party
  meets at the nearest member's planet, and each waits there for the slowest's days to the sector less its own. A find counts only if those on
  station would stand against it (SYS-14), and they set off for it timed the same way. Spawned named pirates remain (SYS-23).
- *(Board round: built)* Contracts and bounties are paid for only from what it has beyond
  `board.capital`, where loads at sea count as capital and fees owed don't (SYS-23).
Spends `authority.maintenance` of income (a sink); the surplus funds mercenary contracts:
hunting known pirate commanders and clearing the highest-risk sectors near the Lattice
for `authority.clear_days`. Its opinion of a character rises with contracts completed and
falls with unprovoked attacks; full pirates are refused regardless.

### SYS-21 Fleet running costs `v1`

*Implements:* CHR-9, ECO-11. *Cadence:* daily; fuel at Lattice entry.

```
running cost/day = Σ ships fleet.run_cost[tier]       (suspended while travelling to turn pirate)
fuel             = Lattice distance × fuel.burn × fuel price at the last refuelling planet
```

*(proposed, supply-chain round part 2: built)* **Fuel is a good** (ECO-11):

```
units  = Lattice distance × fuel.burn × ships                 fuel.burn 0.3 units per sector width
paid   = units from the stock at ask × (1 + tax), to the planet's treasury
       + what the stock lacks × fuel.emergency × base          a sink
reserve_fuel = good.reserve_days × (N × good.fuel.consumption + fuel_use + sell_fuel)
fuel_use     += (fuel asked for today − fuel_use) / time.payment_days
```

Plans quote the ask at today's stock and ignore the walk of the price: a tank is small
against the reserve. Armies' fleets each buy their own.

Munitions after a battle cost `fleet.munitions_per_power` × combat power used, at the next
friendly or neutral landing (MIL-4).

*As built (MS-3):* running costs are charged daily. Fuel is charged per Lattice transit at
entry, at the fuel price of the planet where the fleet last landed, for every ship.

*(2027-01-01, MIL-40)* **The ship the player flies costs nothing by the day.** In `daily()`, for the player only, the first ship's
upkeep is left out of the running cost, and its price out of the value the port's share is reckoned on. Their other ships pay as
everyone's do. In its place a port is paid for seeing to that ship's weapons (`port::service_weapons`), a fee the game reckons: it
counts as a running cost, and goes to the port's people less the levy when `fleet.upkeep_to_port` is on, and is sunk when it isn't.
*(2027-01-02: the game no longer calls it, nor writes `Refit.wear`: MIL-40 is dropped. Both are still here, unused.)*

*(proposed, tuning pass part 2: built)* **Upkeep by class.** `fleet.run_cost[tier]`
is replaced by what keeping a ship costs, with no crew tracked one by one:

```
upkeep/day per ship = price × fleet.maintenance / 365
                    + ship.<class>.crew × fleet.crew_wage
```

- **Sized so service pays at peace:** a gunboat's upkeep is about 56% to 60% of its base
  stipend at every tier, so a sworn commander keeps a margin and war is where it profits.
  A freighter's is about what it was.
- **Munitions** are owed at the end of a battle by every fleet still in it, at
  `fleet.munitions_per_power` × its combat power then, and paid the next time it lands or
  decides at a planet that isn't hostile: not an enemy's, and pirate with pirate. A
  commander weighing an objective counts one battle's refill as a cost (SYS-9).
- **Both are sinks** (ECO-6): `world.running_costs` and `world.munitions`.
  *(proposed, money round part 6: built)* Munitions no longer: a refill is
  `munitions ÷ good.parts.base_price` parts, bought at the planet's ask and tax and paid
  to it, and only parts it lacks are a sink, at `price.max` × base (`money.parts_paid`,
  `money.parts_rushed`). Ships the same: their price in parts plus the insurance premium
  (MIL-4).
  *(2026-12-29: built)* An order for parts is filled a step at a time from whichever planet is cheapest just then, its ask and tax plus
  `good.parts.base_price` × (`yard.handling` + `yard.carriage` × days), each source's price climbing as its stock falls (`yards::order`). The planet itself has no carriage. What's left when all of them have run
  down to `yard.keep` of their reserve, or cost as much, is rushed (`money.parts_brought`, `money.parts_carriage`).
- *(proposed, tuning pass part 3: built)* **A commander weighing an objective** counts its
  expected loss as `worth × combat.retreat_loss` less what its cover would pay for it
  (CHR-21).
- *(proposed, economy round: built)* **Maintenance is paid to a port, and crews cost
  nothing for now.** A ship's maintenance goes to the planet its fleet is at, or last
  landed at, as income (`fleet.upkeep_to_port`), and `fleet.crew_wage` is 0. Character
  upkeep was a pure sink of about 29M a year. With it paid to planets, treasuries rose
  24% and wars fell 10% (3 years, 8 seeds). Crews stay a cost for the player (OPN-36).

## Governing

### SYS-22 Governors, stewards and succession `v1` `proposed`

*Implements:* CHR-20, FAC-9, FAC-16, FAC-17, MIL-6, MIL-20. *Cadence:* weekly with the
budget; succession on a death. *(roles round: built, stage 1 of MS-8's roles and war
round; see "As built" at the end)*

**Fitness** (CHR-20), for a candidate c and a post (governor, steward or commander),
with each term in about 0 to 1:

```
fit = fit.<post>.power   × combat ÷ (combat + value.power_ref)
    + fit.<post>.trade   × cargo ÷ (cargo + fit.cargo_half)
    + fit.<post>.rep     × rep ÷ (rep + hire.rep_half)
    + fit.<post>.opinion × chooser's opinion of c ÷ 100
    + fit.<post>.culture × (same culture as the planet ? 1 : 0)
```

Power, cargo and reputation level off, so the biggest fleet or the richest merchant
doesn't win every post. *(2026-12-29: built)* A planet with a month's net income of n wants an ability of `fit.select` × n ÷ (n + `share.usual`) in its governor, where ability is the mean of the
power and reputation terms. Candidates below it are passed over if anyone in the pool, or the wider one, clears it. For a commander, the budget weighs the stipend against value
(SYS-5); fitness orders the candidates.

**The pool for a seat** is the chooser's sworn commanders, the planet's steward and, at
capture, the army that took it. If that's empty, the pool is any character within
`hire.range_days` of the planet that governs nothing. If there's still nobody, a
character is generated there, as the starting world is seeded (CHR-7), because every
planet always has a governor (FAC-1).

**The steward** (FAC-16):
- **Appointed** at the governor's weekly budget when the seat is empty. Candidates are
  characters within `hire.range_days` that govern nothing, hold no service, salary or
  steward contract, and aren't pirates or on a mission. The best steward fit gets an
  offer of `steward.salary_share` × monthly net income. It accepts if that beats its
  running average of earnings, as a hire does (SYS-5), then goes to the planet and stays
  docked there. Its ships stay its own and idle.
- **Paid** monthly with the operating costs. It weighs the salary against its best trade
  score once a payment period, as a faction merchant does (SYS-9), and quits when the
  trade wins.
- **The planet's information** is whoever is in charge at the planet: the governor at
  home, otherwise the steward. Each is the other's sharing partner, and they share when
  the governor lands home (INF-4). Couriers and requests for the governor reach the
  planet and are answered there by the same formulas, from the planet's information.
- **The steward's contract ends** when its governor is deposed or dies. A dead
  governor's steward is first offered the seat (below), and otherwise stays on for the
  successor.

**The player's planet** (CHR-24) *(2026-12-29: built)*:
- The player is in the pool for a seat only if they've asked (`World::seeks_seat`), and at a capture only if they're with the army. `roles::seat` gives them the planet with those
  sworn to its last governor, puts its taxes back to the usual, and appoints a steward at once.
- The planet holds the standing orders: `levy_rate`, `tax_rate`, `by_hand` and `plan`. With `by_hand`, or no steward, the weekly budget (SYS-5) keeps everyone it has until they
  go unpaid, and hires nobody. `projects::choose` takes from `plan` first, but for a siege's damage.
- The weekly politics skip them: defection, petition, rebellion, campaigns and votes. Relief is still asked for.
- `World::fall` holds the planet they last lost, and how.

**The governor's fleet** (MIL-20):
- **Seeded governors** start with a warship of their culture, those with vassals with a capital ship. Seeded commanders
  start with a gunboat, or a warship (`gen.commander_warships`).
- **At home,** its ships count in the planet's defence (`ready()`), whatever the budget.
- **Sailing:** a governor with a steward who is at the planet joins the armies it
  commissions and answers its liege's calls with its own fleet, as its commanders do. A
  funded self-stipend is the commander unit for its own fleet. With the war and fealty
  round, it chooses objectives as commanders do (SYS-9). Without a steward it stays home.
- **Its decisions while away** read the planet's information (the steward's) and the
  governor's risk. Knowing it's away, the planet doesn't commission a second campaign.

**Succession** (FAC-17), when a governor dies:
- **Meanwhile** the steward runs the budget, and the planet commissions nothing:
  no invasions, raids or new objectives.
- **A vassal planet:** the liege learns after twice the reference Lattice travel
  between the two planets (a courier's round trip, INF-8). At its next weekly decision
  it chooses from the pool with the governor weights, and the steward is in the pool.
- **A root:** its steward becomes the governor at once, and so the root, keeping the
  wars (as SYS-13's heir does). With no steward, the vassal whose governor has the
  highest opinion of the dead root becomes the root, as at capture (SYS-13), and chooses
  the dead root's successor from its own pool, keeping the planet under itself. A root
  with no vassals and no steward takes the best governor fit among its own commanders,
  or else the fallback pool above.
- **Opinions carry over:** the vassals' opinion of the new root is their opinion of that
  character, with no reset.

*As built (roles round, stage 1):*
- **Steward offers go down the fitness order** until one accepts, rather than to the best
  fit alone, which might refuse every week. Candidates must also be between jobs: at a
  planet, idle, trading or exploring, with an empty hold and no escort (EXP-13 turns
  stewards off with `steward.enabled`).
- **Planet records:** the steward, the governor's self-stipend (a monthly amount, not a
  contract), and when a seat fell vacant and when its chooser can fill it. The character
  records the planet it stewards and, for CHK-27, whether it earned mostly from cargo or
  combat work when it took its post.
- **A dead governor holds the seat** until its successor comes, so its contracts as
  employer (commanders, steward, spies, merchants), the missions it posted, the armies it
  raised and its facts pass to the successor. While vacant, the planet doesn't adjust
  tribute, check defection, raid or post missions.
- **The planet's information** is the governor's facts at home, else the steward's. They
  share when the governor leaves with an army and when it lands home.
- **Seeded governors** also start with `char.start_wealth`, counted as spawned money; a
  generated successor is seeded the same way.
- **The fallback pool** leaves out characters in an army, a fight, on a mission, escorting,
  turning pirate or spying, and matches the planet's pirate status.
- **Stage 2 built governors choosing objectives:** a commissioner's own fleet always
  joins its army, and a vassal's comes with the loan and chooses (SYS-9).
- **Not built:** missions between governors (MSN-12).

### SYS-23 The Authority's board and spawned bounties `v1` `proposed`

*Implements:* MSN-3, MSN-6, MSN-7, MSN-10. *Cadence:* loads when a merchant decides; depots
daily; bounties weekly. *(Board round: built 2026-12-08.)*

**The store:** each planet's computer holds a price fact per planet and the sector risks
(MOD-14). All start with the opening day's prices. An independent that has ever taken a load
reports its own facts into the computer where it lands, and again after trading there; the
newer of each is kept. A load taken moves the price that computer believes at its destination
along the price curve, as if already sold, until a newer report replaces it.

*(Board round)* Every merchant, carrier or not, now looks at a market again after trading, so
it leaves knowing the price its own trade made (INF-3).

**A load,** for an independent with an empty hold at a lawful planet, to each lawful planet
in the computer:

```
stake  = board.load_share × (treasury − fees owed)              the most it puts into one load
stale  = 1 + age of the price / board.stale_days
fetch  = 1 − slip × stale                                       no offer at 0 or below
spread = the best load's profit (SYS-7's slices) within the hold and the stake,
         buying at the real price here, selling at fetch × the believed price there,
         less believed route risk × merchant.loss_rate × cost
fee    = spread × (1 − cut)        cut = board.cut, or board.rush_cut for a rush
```

- **The carrier scores it as a trip** whose first leg makes the fee, with its own onward load
  (TRD-4). It must be able to make the deadline: `mission.deadline_mult` × the reference days,
  or `board.rush_deadline` × for a rush.
- **A rush** is a life-support good at a planet believed below `board.rush_fill` of its
  reserve, for a carrier the Authority thinks at least `board.rush_opinion` of.
- **Slip** is what it has learnt: `slipped / staked`, two averages that move by `board.learn` a
  load, of `believed sale − real sale` and `believed sale × stale`. A depot's later sales come
  off `slipped`. It starts at `board.first_slip` and fades back to it over
  `board.forget_days`, so an Authority that has stopped offering tries again.
- **Delivered:** the Authority sells, pays the fee, and its opinion of the carrier rises by
  `board.opinion`; it counts as a completed mission (REL-7). What the planet can't buy goes to
  the depot, which sells daily. A price fact notes the goods a depot there still holds, and
  the board offers no more of them to that planet. Merchants' own plans ignore the note
  *(merchant fixes)*.
- **An escort** for a load is worth what the carrier itself stands to lose: the fee (TRD-8).
- **Records:** a load is a mission (MOD-9) only from when it's taken. Settled ones are reused.

**A bounty** on spawned pirates, weekly, for a sector at `hunt.risk_post` or above with none
standing and nobody patrolling or hunting there:

```
r     = min(risk, hunt.risk_max)
kills = ceil(risk), 1 to hunt.kills          a named pirate (chance hunt.named_share): 1
power = hunt.power × r                       × hunt.named_power
pay   = hunt.pay × r × kills                 hunt.pay × r × hunt.named_pay
taker = combat power ≥ hunt.odds × power     and the issuer's opinion ≥ hunt.named_opinion
```

- **In a sector with a lawful planet** its root is the issuer. The lowest-numbered lawful
  planet there posts it, on that planet's believed risk, and the pay joins what the root owes
  for kills (MIL-18).
- **In any other sector** the Authority is, riskiest first, at the nearest lawful planet within
  `hunt.range`, while it can pay. It reads the true risk, as its clearing contracts do.
- **The hunt:** open space to the middle of the sector, `hunt.days` there per kill (a named
  pirate takes as long as a full bounty), then home. It's patrol time (SYS-19), and real
  pirates can be met. The spawned fights are fought as it leaves, one after another, by SYS-14's
  rounds. Damage and losses to the hunter are real; there's no loot.
- **Scored** like any mission, less munitions and the ships the expected damage (about kills ×
  power² / own power) would take, weakest first, net of insurance.

