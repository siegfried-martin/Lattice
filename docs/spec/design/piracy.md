# Piracy and contraband (PIR)

The pirate faction, pirate planets, how commanders and the player become pirates or
smugglers, and how lawful space polices contraband.

## The pirate faction

### PIR-1 One collective pirate faction, an anarchy `v1`

All pirates belong to **one pirate faction**, hostile to everyone outside it. It's an
**anarchy**: pirates don't attack each other, but they don't coordinate either. There's
no hierarchy, no root and no couriers. It takes no part in diplomacy (DIP-7).

### PIR-2 Pirates are slow and live on the fringe `v1`

Full pirates **can't use the Lattice**: the Authority refuses them (WLD-12), so they have
no Lattice fuel and move everything through open space. That makes them weak near the
highways, where lawful forces arrive fast and no ally can reinforce a pirate planet along
the Lattice. **Pirate planets near the Lattice don't last.** On the fringe the
disadvantage fades and their black market gives them the edge, so the only
self-sustaining piracy is there.

*See:* WLD-21, CHK-4.

## Pirate planets

### PIR-3 How pirate planets work `v1`

- **A planet turns pirate when it revolts in pirate country** (ECO-13, PRD-22) *(order round; was when its governor judged it
  paid better)*, joining the pirate faction. *(proposed)* Only a planet with no vassals does.
- **It produces only contraband** (PRD-1), with its whole labour on it, and **switches
  back to its old production when it's recaptured**. *(proposed, production round:
  built)* It makes contraband at high efficiency and no luxuries; its life support and
  parts it can still make as any planet can (PRD-7), so its labour splits between them
  by price like a lawful planet's (PRD-9). Recaptured, it stops making contraband.
- **~~All its life support comes from missions and raids~~,** *(production round)* What
  it can't make cheaply comes from missions and raids, so a hungry pirate planet raids
  more.
- **It offers two kinds of mission,** commissioned locally to whoever is there: smuggling
  runs to offload contraband, and legal-goods runs to bring it food, water and oxygen.
- **It sells fuel** (ECO-11).
- **It has a low cost base** and pays no dues (ECO-14).
- **It doesn't redeem itself.** It returns to lawful space only by being captured
  (MIL-12).

### PIR-19 A pirate planet's economy `v1` `proposed`

*(market overhaul)* It has the same two purses (ECO-17) and the same new money per head
(ECO-1). Contraband is an ordinary good there: citizens make it, sell it to the market and
pay the levy on it. Smugglers are its merchants. It pays no liege, faction or dues, and
builds only defences, slowly (MIL-25). *(pirate fleet round)* The rest goes on its fleets (PIR-22).

### PIR-4 Commanders who go broke `v1`

A commander who runs out of money **travels to a pirate planet they know of, renounces
their allegiances and is hired** by it.

- **Running costs are suspended on the way.** They stay lawful until they renounce, so
  they can still ride the Lattice for most of the trip.
- **They pick from what they know** (INF-2). A commander who knows no pirate planet goes
  broke the ordinary way.
- `experimental` **Risk tolerance decides** between piracy (aggressive) and downsizing by
  selling ships (conservative), compared in headless runs against every broke commander
  turning pirate (EXP-9). Keep whichever produces a better pirate population.
- *(proposed, tuning pass part 4)* **Turning is rare, and a story beat.** It's weighed
  once a broke spell, on the first day past `char.broke_days`, not every day it stays
  broke. Only a character at least `pirate.turn_min_risk` bold is ever tempted, and then
  with chance `pirate.turn_p` × its risk tolerance; everyone else goes down the lawful
  bottom rung (CHR-16). Many characters never turn. *(Fixed: the daily roll made nearly
  every broke commander who knew a pirate planet turn within a couple of weeks.)*
- ~~**Piracy is terminal.** There is no way back (PIR-7); a pirate's story ends when it dies (PIR-16).~~
  *(quitting round)* A pirate with nothing left gives it up (PIR-24).
- *(proposed, tuning pass part 4)* **Its debts stay behind** when it renounces: written off
  (ECO-13), so it starts its pirate life at zero rather than deeper than the lawful
  bottom rung.

### PIR-5 Pay and loot `v1`

- *(PIR-22)* **A haven keeps on whom it can pay.**
- **Pirate planets pay a lower salary** than lawful planets pay their commanders.
- **Loot is sold to the pirate planet's market,** the only place a pirate can sell, at its
  prices. **The planet's prices steer what pirates raid:** if food is short there, food
  sells high, and pirates go after food freighters.
- Raids take **cargo only**. *(later)* Stealing credits, which needs the cash merchants
  carry to be modelled.

### PIR-6 The money loop `v1`

1. Lawful populations buy contraband from smugglers, untaxed (PRD-6).
2. Smugglers sell to and buy from the pirate planet.
3. The pirate planet pays stipends and buys loot.

The pirate economy is funded by real flows, not from nowhere.

### PIR-7 No redemption for ships `v1`

A pirate ship must be destroyed. Its commander escapes in a pod (CHR-15) and rebuilds,
as a pirate or through normal channels. Old opinions of them fade toward neutral over
time (REL-3). *(quitting round)* What ends a pirate short of death is losing everything (PIR-24). *(later)* A pardon.

### PIR-8 Pirates raid; they don't invade `v1`

Pirates attack ships and never capture planets. *(proposed)* If too few commanders go
broke to keep a healthy pirate population, a procedural top-up of named pirates is the
fallback; the headless numbers decide whether it's needed.

## The pirate relation

### PIR-16 Raid until destroyed `v1` `proposed`

*(tuning pass part 4)* **A pirate's work is raiding.** A pirate takes a mission if one is
offered, sells what's in its hold, and otherwise goes out raiding on its own from the
pirate planet it's at, choosing targets as a pirate planet's dispatch does (lawful
planets within `pirate.range_days`, weighted by population; *(proposed, wealth round)*
by income, `pirate.rich_targets`, so rich trade draws pirates, an isolated rich planet
above all). One away from the fringe,
landed by a pod say, heads back to the nearest pirate planet it knows first. A salaried
pirate is still sent out by its planet (PIR-3); a pirate the planet can't afford to keep
raids anyway.

- **The cycle is raid until destroyed, then again until dead.** Raiding draws patrols
  and stronger lawful forces, so pirates lose fights often. Each loss is the ordinary
  pod roll (CHR-15, `pod.death_p`), with no extra danger for pirates: they die young
  because they lose a lot, like bandits in Bannerlord.
- **The bottom rung for a pirate is a fighter.** A pirate with no ship and too little for
  one gets a free tier-1 scout, uninsured (CHR-16), so it can raid straight away. A
  pirate rebuilds and upgrades with gunboats (SYS-8). *(PIR-18)* Rebuilding is now its
  haven's gift: the scout only for a pirate with no fleet to be given back.
  *(quitting round)* No scout any more: a pirate with no fleet, and no one to pay for a gunboat, gives up (PIR-24).
- **A pirate can still get rich.** Loot sold at the pirate market builds savings, savings
  buy a bigger fleet, and a bigger fleet wins more often and lasts longer.
- Pirates are a flow, not a stock: they turn, raid and die, and the population top-up
  (SYS-18) replaces them with new lawful characters.

- `experimental` *(pirate round)* **Picking prey** (`pirate.attack_odds`, off): a pirate
  attacks only what its own combat beats by these odds, counting the quarry's escort.
  At 1 the pirate population tripled (CHK-23 passed, 1.4% of characters) and pirate deaths
  fell by two thirds, but fleets stayed small (1.24 ships each). It softens "pirates lose
  a lot of fights", so it's the human's call.

*Why:* a pirate with no salary used to sit at its haven forever, in debt, with no work it
was allowed to take. By year 5 nearly a third of all characters were idle pirates
(CHK-17b, CHK-23).

### PIR-17 The fallen turn pirate, and their haven arms them `v1` `proposed`

*(pirate round)* **A character who has fallen far may turn pirate, and arrives with a
fleet.** A disgraced captain gets a chance to feel powerful again.

- **Worth is credits plus the fleet**, at what its ships cost new. Each character remembers
  its peak.
- **A fall** is worth below 1 − `pirate.fall` (0.6) of a peak of at least
  `pirate.fall_min` (100,000, a few gunboats' worth). A lost fleet, a lost cargo or a
  long decline all count.
- **It's weighed once a fall**, at a planet with a hull, with chance `pirate.fall_p` (0.3)
  × risk tolerance. Only the bold are tempted, as in PIR-4 (`pirate.turn_min_risk`). It
  needs to know a pirate planet (INF-2). Whether it goes or not, what's left becomes the
  new peak, so it has to climb and fall again to be tempted again.
- **The haven outfits it.** On joining, the haven gives it gunboats of its own culture
  worth up to `pirate.outfit` (0.5) × that peak: as many of one tier as fit the fleet,
  the tier with the most combat. ~~Ships are parts (MIL-4): the haven uses its own parts
  first and pays the parts' base price for the rest from its treasury, a sink.~~
  *(2026-12-26: built)* That's now the biggest ship of the warrior's line it stretches to, and once that's a warship or better, more
  warships beside it (MIL-30).
  *(PIR-18)* The outfit is free: pirate fleets are made up. *(Paid for, it nearly emptied
  the havens: about 1.6M a seed in five years, the median haven's treasury down from
  5.8M to 0.14M.)*
- **Governors don't fall this way** (posts aren't counted in worth yet). Broke commanders
  still turn as in PIR-4, without an outfit.

*Why:* pirates were nearly all single ships (1.26 ships each, 81% with one, in the
production round's runs), because they turn broke and die often. Falls bring in
commanders who were somebody, with fleets to match, and more variety among pirates.

### PIR-18 A pirate keeps its fleet; pirate fleets are made up `v1` `proposed`

*(pirate fleets round)* **Pirates sit partly outside the economy: they're there to be a
threat to traders.** A beaten pirate that survives comes back with the same fleet, so a
player who works one stretch of space keeps meeting the same pirate and learns to know
its fleet as a threat.

- **A pirate has a haven,** the pirate planet it joined (or the next one it lands at if
  its haven is retaken), and is **known by a fleet**: the most valuable it has had.
- **Its pod makes for its haven** (as a governor's does for home, CHR-15), ~~and after two days the haven gives it back
  the ships it's missing~~ where its fleet is rebuilt.
- *(quitting round: built 2026-12-23)* **Rebuilding takes time.** The human: "It should take some time." Ships come one at a
  time, `pirate.refit_days` (7) each, paid for when they're ordered: by the haven while it can, else from the pirate's own
  loot. It stays home meanwhile, and goes out again once it's rebuilt or no one can pay for more. One that limps home with
  part of its fleet does the same. If its haven falls first, the ship on order is lost.
- *(pirate fleet round: built 2026-12-23)* **The haven pays for them,** at the full price (`pirate.refit_cost`, 1), from what it
  holds above its reserve; ~~they were free~~. It buys the cheapest first, and the rest wait till it can pay. So hunting a fleet
  down hurts (PIR-23), and a poor enclave has fewer ships.
- **Its fleet costs nothing to run:** no running costs (SYS-21) and no munitions bill
  (MIL-4). It's never sold to pay a debt; a pirate's debt is written off (ECO-13).
- **It still grows with its loot.** *(quitting round)* This is where most of its ships come from: seven beaten pirates in ten
  used to rebuild from their own savings, the rest from the free scout, and fewer than one in a hundred from their haven.
  Savings buy gunboats at the haven (SYS-8), and the
  bigger fleet becomes the one it's known by.
- **Death is unchanged:** each loss is still the ordinary pod roll (`pod.death_p`), so
  pirates still die by losing often (PIR-16), just with the same fleet each time.
- *(later)* Non-persistent pirates spawned for the player's encounters, and heavily
  modded ship variants to make a one-ship pirate memorable.

*Why:* pirates lost their fleets within 30 to 50 days and rebuilt in single scouts, so
1.26 ships a pirate and 81% with one, however they arrived (PIR-17).

### PIR-20 Unnamed pirates `v1` `proposed`

*(enclave round: built 2026-12-22)* The human: "successful pirate activity in a sector will increase that sector's
pirate risk which might destroy a merchant even if there are no pirate characters present."

- **A loaded ship crossing a risky sector may be set on** by pirates who aren't characters, with a chance a day that
  grows with the sector's risk (`risk.ambush`), and as strong as those a bounty there is posted for (MSN-10).
- **It drives them off, gets away, or is lost.** Its escort fights beside it (TRD-8).
- **What they take turns up at the nearest pirate planet** in reach, which uses it like any goods (PIR-5).
- **They don't add to the risk,** or it would feed itself. Only real pirates raise it, and patrols lower it.
- They leave alone anyone the pirates are neutral to (PIR-9), or who's on a run for them (PIR-10).
- *(2026-12-28: built, on screen)* **Round a planet of their own they come and go,** and within seconds of the player coming near a band is on its way to
  them: one that's about, or one out of the docks, strong enough to try it. Another follows a minute or so after. The same people are left alone.

### PIR-22 A haven keeps a fleet `v1` `proposed`

*(pirate fleet round: built 2026-12-23)* The human: "Pirate fleets will do a mix of staying home to defend. Patrolling
nearby sectors, and going into actual faction territory to raid."

- **A haven pays its pirates while it can.** One that lost its fleet, and its contract with it (CHR-16), is taken back on
  when it's home again (PIR-18), at the pirate stipend (PIR-5), as long as the haven's income and spare money cover the
  whole payroll. Those it can't pay raid on their own (PIR-16).
- **It buys them bigger fleets:** `pirate.fleet_spend` (0.1) of its spare money a week, the weakest fleet first. A pirate is
  known by the bigger fleet from then on.
- **Each week each of them stays home, patrols or raids** (`pirate.home` 0.4, `pirate.patrol` 0.3, `pirate.raid` 0.3). A hungry
  haven raids more (PIR-3).
  - **Home:** it defends the haven if it's attacked, and its being there makes the haven's sector dangerous.
  - **Patrol:** the haven's own sector or one next to it, attacking whoever a raider would.
  - **Raid:** a lawful planet in reach, the richer the likelier (PIR-16). The lodes beside an enclave (WLD-23) are rich and
    near, so they draw a good share, and not all.
- **So space grows more dangerous toward an enclave,** and is worst at the havens themselves.

### PIR-23 Hunting a pirate fleet down `v1` `proposed`

*(pirate fleet round: built 2026-12-23)* The human: "Bounties are paid by the faction for destroying fleets and if pirate
incursions are bad there can be a mission to hunt and destroy a fleet."

- **Every pirate ship destroyed earns its bounty** from the destroyer's faction, as an enemy's does (MIL-18).
- **Where raids are bad** (risk of `hunt.fleet_risk` or more), the faction wants the last pirate that raided there. It's a
  real one, with the fleet it's known by (PIR-18), not an invented one (MSN-10).
- *(quitting round: built 2026-12-23)* **More of them, and better paid.** The human: "we may need to have more or higher paying
  missions to destroy a pirate fleet." A fleet is wanted from the risk any bounty is posted at (0.5, was 1), for 0.25 of
  what it's worth (was 0.1), and commanders come from twice as far (`hunt.reach_days` 20, was 10), since most hunts found
  too few near enough.
- **The faction sends a party:** its commanders at home nearest the place, as many as it takes to be `hunt.odds` (1.5) times
  as strong together. A planet under siege, or with an army seen coming, keeps its own.
- **With too few to send, it posts a bounty** for any one hunter strong enough alone. That's the player's way in.
- **They go to where it raided and ask around.** When they learn where it is, within `hunt.track` (2) sector widths, they go
  there together, and set on it together. It may slip away or not be found.
- *(mission fixes: built 2026-12-24)* **They meet first,** at the planet of the one nearest, and leave it so as to arrive together.
  They go after it only when those there would stand against it.
- *(stand round: built 2026-12-24)* **They're paid by the damage they do.** The share of the fleet's worth they destroyed is the share of the
  pay they get, on top of the bounty for each ship. Destroying it all pays in full. The human, about half pay for driving it off: "That's
  the lamest mission ever. Let's have pirate fleets more likely to stand and fight and payments can be awarded for damages / number of
  ships killed."
- *(2026-12-25: built, not yet confirmed)* **The player can hunt any fleet the faction wants,** from any of its planets, alone or
  while its party is out: a fleet is far stronger than one ship, so nobody would send them for it otherwise. They're paid back there for
  what they destroy themselves, whenever they choose to stop, within 60 days. They hear where it is when they land, or once a day in
  space, if it's within `hunt.track` of them. If someone else finishes it, the hunt's off, with no hard feelings.
  *(2027-01-01, the human's: "30 days travel is too far to be listed")* One more than 15 days there and back in the ship they're in isn't on the board (`kHuntTrip`).
- **Pirates stand and fight** against odds they'd never pick themselves (`pirate.stand`). Badly enough outgunned, they still run.
- **Its destruction pays** `hunt.fleet_share` of what the fleet is worth, from the faction (FAC-23), shared by strength.

*Why a party:* the median pirate fleet is about four times as strong as the median lawful commander's.

### PIR-24 A pirate with nothing left gives it up `v1` `proposed`

*(quitting round: built 2026-12-23)* The human: "this would be like a death condition. I think that's fair."

- **When:** it has lost its whole fleet, its haven can't pay for even one ship of it, and its own loot won't buy a gunboat.
  Losing its haven to the law while it has no ship does it too.
- **What happens:** it stops being a pirate and goes to the nearest lawful planet, where it starts over like anyone ruined
  (CHR-16). It's no longer owed a fleet, and pirates are no friends of its.
- **So rich havens stay dangerous and poor ones shrink,** and destroying a fleet can take a pirate out
  for good.
- It may turn again like anyone else, if it falls or goes broke again and is bold enough (PIR-4, PIR-17).

*Why:* few pirates die, and none ever stopped, so their numbers quadrupled in five years. Most of the danger to the lodes'
trade came from that.

### PIR-9 One pirate relation `v1`

The pirate faction keeps **one shared opinion of each character**: the exception to
standing being a root's opinion (REL-5). It does two jobs at once:

- **neutral or better, and pirates don't attack you;**
- **the higher it is, the more lawful inspections flag you** through suspicion (INF-14).
  *(proposed, roles round)* It adds to each exposure (INF-14).

Its resting point toward outsiders is **hostile**, and it **decays slowly** toward it, so a
former smuggler drifts back to being attacked by pirates and unsuspected by the law. One
pirate mission never buys permanent safety.

*Why:* protection from pirates always comes with suspicion, so there's no free pass.

### PIR-10 The player's way in `v1`

1. A pirate **hails the player** with a smuggling or cargo mission. Declining means that
   pirate attacks, as it would have anyway.
2. **Accepting sets the pirate relation to neutral,** so pirates don't attack. *(giant round: built)* **Every pirate
   knows who is flying a run for them,** and leaves them alone for as long as it lasts, though the relation fades
   meanwhile. The human: "all pirates magically know other pirates and don't attack each other… it makes things a
   lot simpler." The same goes for unnamed pirates (PIR-20).
3. **Failing the mission or running out of time** makes the player a pirate enemy again.
4. **Succeeding raises the pirate relation.**

### PIR-11 Full pirates `v1` `proposed`

A character becomes a **full pirate** by an unprovoked attack on a non-pirate ship (not
counting the enemies of their own faction in a war, DIP-6), or by taking a pirate
commander contract. Only full status carries no redemption (PIR-7) and refusal from the
Lattice (WLD-12). In v1, full status is known to everyone at once rather than spreading
as information.

### PIR-12 Smugglers are the disguised pirates `v1`

A character with a good pirate relation who has never become a full pirate is a
**smuggler**. They can use the Lattice; suspicion is their risk of being caught. This is
the "pirate disguised as a neutral merchant" of the drafts. *(proposed, roles round)*
A smuggler's risk is the same per-trip suspicion as a spy's (INF-14).

### PIR-13 NPC smugglers `v1`

Independent merchants with a high risk tolerance take smuggling and legal-goods runs
under the same mechanic: pirates offer runs on contact, with the same relation and the
same decay. The hail is just how the offer reaches the player.

*Why:* if only the player smuggles, the money loop runs on one person.

### PIR-21 Merchants who smuggle `v1` `proposed`

*(smuggler round: built)* The human: "Maybe actual merchants need to turn pirate? We need there to be real distribution
within the games mechanics. It would be pretty cool to have a merchant ship with escorts and it's actually a smuggler."

- **A bold independent merchant weighs contraband like any other trade** (TRD-2, TRD-4), against everything else it could
  carry: out to a pirate planet, with a lawful load if one pays there, and back with contraband to whichever market
  pays best. No one has to hire it.
- **It's an ordinary merchant to look at.** It trades lawful goods when they pay better, hires escorts as any merchant
  does (TRD-8), and uses the Lattice.
- **It counts the chance of being caught,** as far as it can know it: once boarding the Lattice, once on landing (PIR-14).
- **Pirates leave it alone while it trades with them,** and each deal raises its pirate relation, which makes it more
  suspect in lawful space (PIR-9). It isn't a full pirate (PIR-11).
- **Faction merchants don't:** their employer wouldn't have it.
- Pirates' own runs (PIR-13) go on beside it, and are the way in for the player (PIR-10).

### PIR-25 Pirates would sooner be paid `v1`

*(2026-12-30, the human's: built)* Carrying goods through dangerous space wasn't worth the risk, and traders in pirate country sat there and were
picked off one by one. So when pirates catch a ship, it can pay to be left alone. The aim: the luxuries sought after are at the edge of the
map, and a trader who pays its way there might still earn more than one who keeps to the Lattice.

- **They ask for** a small share of what its cargo is worth and of its ships' price (`pirate.tribute_cargo`, `pirate.tribute_ships`). Whoever is short of
  credits pays the rest in cargo, unless they carry it for someone else. They ask nothing of someone who couldn't pay.
- **It buys a week** (`pirate.tribute_days`) in which no pirate attacks them, whoever was paid.
- **The money is real:** it goes to the pirate who asked, or for pirates who are nobody in particular (PIR-20) to the nearest haven, as their loot does.
- **Merchants weigh it.** One that would stand and fight, does. Otherwise it pays if that's less than what it stands to lose, times the chance of being run
  down; the bolder it is, the less it will pay. ~~Planning a trip, no merchant counts on pirates costing it more than tribute would.~~
- *(2026-12-30)* **They'd sooner have a sure thing whole.** The likelier they are to run a ship down, the more often they attack without asking (`pirate.tribute_sure`). So a slow freighter is seldom offered
  a price, and a hauler, which might get away, more often. Planning a trip, a merchant reckons on both (SYS-7).
- **The player** is asked over the channel (DLG-5), and answers there. The pirates hold their fire and keep by them meanwhile. Refused, fired on or left
  waiting, they attack. Firing on any pirate afterwards ends the peace. *(2026-12-31)* Paying one lot calls off any others who were attacking already, and the demand goes if their ship is destroyed.
  *(2027-01-01)* The player can ask first: a pirate who's hailed (DLG-8) names the same price, for the same quiet.
- **It doesn't cover trouble one looks for:** they don't ask someone on patrol, after a bounty, with an army, seeing traders through, or on a job that's dangerous
  because somebody wants it stopped (MSN-19), and a week already paid for doesn't keep them off those either.

*Open:* *(written before haulers were made fast, TRD-18)* paid or not, the outer luxuries don't yet earn as much as a good run on the Lattice (DECISIONS, 2026-12-30).

## Contraband in lawful space

### PIR-14 One list for lawful space `v1`

A single list of illegal goods applies to all lawful space, enforced by the Authority on
the Lattice and by planets at their markets, through suspicion (INF-14). Lawful planets
never want illegal goods for their own militaries.

*(giant round: built)* **On the Lattice it's one look a trip,** as the ship first boards, however far it goes, with a
small chance of being caught (`sus.lattice`), less for a stealthy smuggler. Caught, it loses the cargo and the
Authority thinks less of it.

### PIR-15 Policing is a governor's choice `v1`

Policing is a planetary expense, paid through the security force (MIL-5). It cuts
contraband inflow and costs the treasury. *(proposed)* What it buys is **inspection
intensity**, the suspicion system's dial (INF-14). *(proposed, roles round)* That dial
is the planet's detection stat. Policing is the governor's decision (CHR-4). A governor can keep the population
happy with legal luxuries, run a police state, or live with low productivity; governors
land in different places, so smuggling routes shift as governors change.

*See:* CHK-10.
