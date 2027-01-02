# Characters (CHR)

What a character is, what it owns, how characters are made, how careers work, what
happens when a character loses, and how the player fits in. Relationships and contracts
are in `relationships.md`.

## The model

### CHR-1 One kind of entity, many roles `v1`

There is one kind of entity, the **character**. Governor, steward, commander, merchant,
spy, scout, courier, escort, mercenary, smuggler, pirate and the player are **roles** a
character holds: a current contract or status (REL-8), which changes. A career is a path
through contracts, not a change of entity; the same character, with the same ships,
wealth, skills and relationships, carries across every step.

**Ambient ships are not characters** (TRD-15). They're spawned, never persisted, and
promoted to a character only when something lasting happens.

*Why:* it's the only model where the player's rulebook and the simulation's agree.

### CHR-2 What every character has `v1`

- **Ships and wealth,** personally owned (CHR-8).
- **A culture** (WLD-18).
- **Skills,** which accrue from the missions taken (CHR-10).
- **Relationships:** an opinion of other characters, and theirs of it (REL-2).
- **Reputation** (REL-7).
- **Two fleet power ratings,** combat and trade (CHR-12).
- **One personality trait, risk tolerance** (CHR-4).
- **Its own information** (INF-2), which is what it acts on.
- **Long-term goals that stay fixed, and short-term actions** that change with what it
  currently knows, where it is, and how far away things are. A governor's goals come
  from personality and position; a commander's from their governor's objective and their
  own ambition. Armies follow the same rule as a force (MIL-7).

  *(proposed)* **Goals and decisions are separate, and a decision never replans a
  goal.** A goal is what a character is trying to do: make this trade, take this
  mission, join this siege. It's planned when the character lands, is idle or is told
  something (an event), and it's the expensive part. A decision is a reaction on the
  way, such as running from a pirate while making the trade. It's taken on the
  open-space step (TIM-6), which finds the few ships close enough for something to
  happen, and it's cheap. A decision changes what the ship is doing (flee, divert);
  if it breaks the goal (cargo lost, a route now believed dangerous), it schedules the
  goal to be replanned through the event queue rather than replanning on the spot.
  *Why:* frequent decisions stay cheap and expensive goals stay rare, in the
  simulation and in the rendered game, where nearby ships decide every frame.

### CHR-3 No classes `v1`

There are no classes and no personality types dividing merchants from warriors. **The
ship decides which missions a character can do:** combat hardpoints against cargo
capacity. A mixed loadout takes both small deliveries and escort jobs because the
hardware allows it.

*(proposed, roles round)* A ship's profile also has **stealth** and **detection**
(INF-14), and whether it carries a Lattice Drive or armour (TRD-18).

### CHR-4 Risk tolerance is the one personality trait `v1`

Each character has one trait, **risk tolerance**, from conservative to aggressive. It is
the only personality input anywhere in the design. It governs:

- save-or-spend decisions (CHR-10);
- how a broke commander chooses between piracy and downsizing (PIR-4, experimental);
- a governor's growth factor (PRD-3);
- how concentrated a ruler's spending is (ECO-8);
- a governor's lean in a war vote (DIP-4, proposed).

It does **not** govern mission choice, which is fit and pay (CHR-10).

*(proposed, roles round)* **A planet's decisions read the trait of whoever makes them**
(FAC-16):

- **the governor:** how much goes to war and defence against everything else, and how
  that share is spent (commanders, security, policing, invasions); tribute rates and
  relief; objectives; war votes; swearing fealty and defecting;
- **the steward:** everything else, including growth (PRD-3), patronage, a root's
  merchant salaries, mission top-ups (MSN-8), and how concentrated that spending is. *(court round)*
  Spy missions are the steward's too, paid from its own money (FAC-16).

*Why:* one trait players learn to read, reused everywhere, instead of a trait per
decision. A greed trait was considered and not needed.

## Where characters come from

### CHR-5 Random generation, no families `v1`

Characters are generated at random. There are no births, families or heirs. A **target
population** keeps the world stocked: new characters are generated when the count falls
below it. A dead character is gone, replaced by this flow.

### CHR-6 New characters start at the bottom `v1`

A new character is low-level and independent, with no standing, no relationships and
low reputation. *(proposed)* They own a shuttle (MIL-30) rather than waiting to be
hired. *(2026-12-26, the human: "everyone starts with the crappy shuttle that has 1 cannon")* Everything above is earned by climbing. There are no academies or other special
entry points.

*See:* OPN-12 (which hulls, which path a spawn takes, where it appears).

### CHR-7 The starting world is seeded `v1` `proposed`

Planets have governors from the first tick, so the starting world is generated with
characters already in the higher roles. After that, only the bottom rung is generated.

*See:* GEN-9.

## Ownership and costs

### CHR-8 Every character owns their ships and wealth `v1`

Governors and factions **don't own or lend out fleet hardware**. A commander's stipend
(MIL-2) is compensation they spend on ships they own. Promotion never confiscates
anything. *(proposed, roles round)* A governor's own fleet is its personal property, not
the planet's; the planet's static defences and patrols are the planet's (MIL-20).

*Why:* governor-owned fleets suit a pure simulation but break the player fantasy of
building, modding and capturing ships (REJ-12). The cost is that a governor has no hold
over a commander's hardware, so the relationship carries loyalty (REL-3).

### CHR-9 Running costs `v1`

Fleets have a **running cost**, low enough that NPCs don't go bankrupt easily
between jobs. Fuel is part of it (ECO-11). The other costs are one-offs: buying ships
and equipment, and the set munitions refill after a battle (MIL-4). The running cost's
job is to tie fleet size to income, not to punish waiting.

*(2027-01-01, MIL-40)* The ship the player flies has no running cost. *(2027-01-02: its weapons were to wear instead, and that's dropped; this stays.)*
The rest of their fleet costs what anyone's does.

*(proposed, tuning pass part 2)* **Keeping a fleet is the larger spend.** Every ship
has to be maintained, crewed and refuelled. Crews aren't tracked person by person: each
class has an average crew, scaled by tier. Upkeep is sized so that a sworn commander's
stipend covers its fleet with a margin at peace, and its profit comes from war. Munitions
stay a small spend.

*(proposed, economy round)* **For NPCs, maintenance is bought from the port and crews are
free** (SYS-21), so a fleet's upkeep feeds the planets it uses. Hiring and paying a crew
stays a real cost for the player (OPN-36), to be settled when the player's side is built.

*Why:* with purses, bounties and spoils, war money moved from treasuries to commanders
and stayed there. A cheap fleet gave them nothing to spend it on.

*See:* REJ-13 (no running cost at all), CHK-18.

## Careers

### CHR-10 Choosing work and spending money `v1`

- **A character picks a mission by fit and pay:** loadout fit, skill and payout. No
  personality.
- **Skills accrue from the missions taken,** which reinforces a path.
- **Unfilled missions pay more the longer they sit,** so characters drift toward
  unpopular work without a scheduler. Missions may expire.
- **When a character has saved enough, they spend it:** upgrade their ship or buy
  another. The choice weighs skills, which missions have been paying, and risk tolerance
  (CHR-4).
- **Reputation and fleet power unlock better missions,** which feeds income and skill.
- *(proposed, roles round)* **Every mission follows one primitive** (MSN-2): an
  issuer, a target, a payout fixed when taken, a deadline and a gate. Failing one,
  abandoning it included, is a bad deed with the issuer (MSN-3).
- *(proposed, war and fealty round)* **A governor's war objectives are missions too**
  (MIL-2): defend here, join this siege. Their pay is what a commander expects from
  kills and spoils (MIL-18, MIL-19), less what it expects to lose. Expected loss is
  value, not personality, so risk tolerance still doesn't govern the choice (CHR-4).
  *(proposed, tuning pass part 3)* What it expects to lose is net of insurance (CHR-21).

### CHR-11 Paths, not a ladder `v1` `proposed`

*(proposed, roles round; replaces "the ladder")* **Paths describe what a ship and the
market tend to produce. They aren't ladders:** no path has to lead anywhere, and none is
gated behind another. A merchant who runs dangerous routes with its own fleet may drift
into commanding or governing; nothing names that route.

| Path | Typical first jobs | Typical ship | Tends toward |
|---|---|---|---|
| Merchant | courier runs, single trips, Authority board missions (MSN-7) | a cargo hull, with or without a Lattice Drive (TRD-18) | rich merchant; steward; commander or governor with a fleet of its own |
| Warrior | scouting, bounties, escorts (MSN-10) | an armed hull | escort, commander, governor |
| Spy | covert deliveries, smuggling, tracking (MSN-11) | a small, fast, low-profile hull | spy for factions, smuggler, steward |

Every job comes from the same mission primitive (MSN-2), and every post is filled by the
same fitness function (CHR-20). Planet-level courier and scout missions are open to
anyone; faction-level ones need membership (INF-10). A courier who buys a gunboat starts
taking scout missions. The ships of each path are MIL-30.

### CHR-12 Fleet power: combat and trade `v1`

A character has **two ratings: combat power and trade (cargo) power**, both derived from
data that already exists (the ship and its loadout), not authored per ship.

- **NPCs read a static value per preset ship variant.** Illustratively, a baseline
  Valkyrie reads combat 4, its heavy-weapons variant 4.5, a Dragon one tier up 6; an
  Argonaut cargo ship reads low combat and high trade.
- **The player's rating is computed live** from their actual build, so it moves as they
  mod the ship, and is a progression number they can watch. *(open)* The formula (OPN-13).
- **One number space,** so the same gates read either: an escort contract can require a
  minimum combat power, a freight contract a minimum trade power, and a governor hiring a
  commander looks at both.

### CHR-13 NPCs fly preset variants `v1`

NPCs only fly preset variants drawn from their culture's catalogue (a Valkyrie, its
heavy-weapons variant, its armoured variant). Piece-by-piece customisation is
player-only.

*Why:* it keeps a couple of thousand NPCs cheap to generate and reason about, and keeps
the modding fantasy where it's felt.

## Losing

### CHR-14 No capture, ever `v1`

Prisoners, ransom, exchange and captivity are not in the game, in any version.

*See:* REJ-10.

### CHR-15 Escape pods `v1`

When a ship is destroyed, its pilot launches an **escape pod** that flies like a missile:
guided and fast, with no warhead and no fuse. It reuses the missile flight model. *(2026-12-25)* It goes at a speed
between the fastest ship's and a missile's, so only a missile can catch it, and it can't enter the Lattice.

- **In rendered range** the pod is a real object and can be shot down, which is the
  chance of death. For the player it's a skill moment: ride the pod to the nearest
  friendly or neutral planet. A planet that's against them turns the pod away, a pirates' one too unless they're on terms (PIR-9).
- **Out of range** it's a low-percentage roll for death.
- **Pods can be upgraded** (faster, more armoured) as equipment.
- An escaped character is safe at the nearest friendly or neutral planet and carries on.

Fights stay frequent and deaths rare, so the player meets the same characters over time.
Escape odds are tuned organically (pod speed, personalities) rather than by special
rules.

*See:* OPN-14 (pod details).

### CHR-16 Losing a fleet `v1`

- **Any contract that needed the fleet ends automatically.** No disgrace or demotion:
  the job no longer exists.
- **Standing, reputation, relationships and skills stay.** Only ships and cargo lost in
  the fight are gone.
- **Rehiring is the market.** A governor choosing a commander weighs affordability, fleet
  power and their relationship with the candidate (CHR-20). A commander who saved can
  rebuild fast and is rehired quickly; one who gambled everything starts smaller. The
  game doesn't referee saving against spending.
- *(proposed, tuning pass part 3)* **A lost fleet is rebuilt from its insurance and
  savings** (CHR-21): the biggest ship of the work it did that it can afford with a
  margin (MIL-30), else a shuttle. Losing everything costs about one tier,
  so a fall from the top takes several losses close together, and a character who keeps
  earning climbs back. Governors rebuild their own fleets the same way (MIL-20).
- *(proposed, tuning pass part 3)* **A ruined character starts over at the bottom.** A
  character with no ship and not enough for any hull gets the hull a new character gets
  (CHR-6), a shuttle, uninsured, and keeps its standing, reputation,
  relationships and skills. *(tuning pass part 4)* A pirate gets a fighter instead,
  to raid in (PIR-16).
- *(2026-12-26: built)* **There is one free hull again:** the shuttle, or a pirate's fighter. The table below is dropped.
  *(2026-12-27)* The shuttle has no drive again (MIL-30). It flies passengers and small loads until it's paid for something better, and where open space
  doesn't lead anywhere it's a lattice shuttle that's given.
- *(proposed, tuning pass part 5; dropped 2026-12-26)* **The free hull follows who it was,** all tier 1 and
  uninsured. Standing wins over the record:

  | Who | Free hull | Its work |
  |---|---|---|
  | A pirate | scout, no drive | raiding (PIR-16) |
  | Trusted by a faction: standing (REL-5) at least `ship.trusted_opinion` (25), with the faction of the planet it's at or its own | courier with a Lattice Drive | courier runs on the Lattice |
  | A merchant record: lifetime trade and courier margin at least `ship.merchant_record` (50,000) | small freighter, no drive | small trades off the Lattice |
  | Anyone else | shuttle: a courier without a drive (TRD-18) | passenger runs (MSN-13) |

  Standing kept is worth something at the bottom, and a trusted character climbs back
  faster than a nobody. New characters still start in a courier with a drive (CHR-6).
- *(proposed, tuning pass part 4)* **Bankruptcy is the same restart.** A character broke
  for `char.broke_days` that doesn't turn pirate (PIR-4) sells ships, smallest first,
  until it's solvent. Still in debt with one hull left, it's bankrupt: that hull is sold
  unless it's already the bottom rung's, what it still owes is written off (ECO-13), and
  it starts over on the bottom rung at zero. *(Fixed: it used to keep its last hull and
  sit in debt for good, running costs deepening it, unable to afford to go anywhere. By
  year 5 that was a fifth of all characters.)* *(tuning pass part 6)* The clock is
  checked at every landing as well as in port at the daily tick. *(Fixed: a character
  always on the move, docking only between ticks, dodged it for months, its debt
  growing into the thousands, until it lost its ship and landed in a pod.)*
- *(proposed, tuning pass part 6)* **A free hull can always leave the planet it's given
  at.** Where open space doesn't get out (no lawful planet within `passenger.max_days` of
  open space, or for a pirate no pirate planet open space reaches at all), a hull from
  the ladder that would have no Lattice Drive gets one, and bankruptcy swaps a hull
  without a drive for it. *(Fixed: a shuttle given there could never leave, and a pirate
  scout landed by its pod at a lawful planet sat there for years, never raiding.)*
- *(proposed, tuning pass part 4)* **The bottom rung keeps no reserve.** A character with
  one tier-1 hull and nothing to do here goes to look at another market even when it
  can't spare the cautious reserve (SYS-21): idling costs it the same running costs as
  looking for work. *(tuning pass part 6)* But it takes on no debt for the fuel: in debt,
  it looks only where the fuel is free, in open space. *(Fixed: a character in debt can't
  buy cargo, so it found nothing, explored again across the Lattice on credit, and sank
  deeper.)* The bottom rung's work is courier runs, passenger runs
  (MSN-13), errands (MSN-14) and small trades. A ship without a Lattice Drive (TRD-18) suits it better,
  so it doesn't compete with real merchants, once those ships are built. Until then the
  free courier has a drive.
- *(as built)* **No ship is sold at a planet under siege,** and a free hull isn't given
  there either. A character with no ship waits where it is until it has one. *(Fixed:
  a shipless character used to fly off exploring.)*

### CHR-21 Insurance in the price `v1` `proposed`

*(tuning pass part 3)* **Every ship bought new comes insured.** The buyer pays its price
and a premium (`ship.insurance_premium`, 30%). If the ship is destroyed, the owner is paid
part of its price (`ship.insurance_payout`, 35%), to spend with its savings on the next
ship (CHR-16).

- *(galaxy run, 2026-12-22)* **The payout is about what the premiums cover.** At 50% it paid out far
  more than it took in, over half of all the growth in money. It is also the main lever on how
  evenly roles and power are spread among characters, since it sets what fighting costs, so it's
  expected to move again as other rules change.

- **No insurer is simulated.** The premium is sunk with the price, and the payout is free
  money (MSN-5), named, tunable and tracked as its own flow. A real insurer lives off
  claims that never come and invests premiums meanwhile; the simulation has neither, and
  its job is the game, not the economics of insurance. If a payout higher than any real
  insurer would offer is better for the game (no premium and 80%, say), the tunables say
  so.
- **Cover belongs to the character, not to each hull:** one sum, raised by what's bought
  and lowered by what's paid out or sold, so payouts never exceed the cover bought.
  Selling a ship ends its cover, with no refund.
- **The free hull a new or ruined character gets is uninsured** (CHR-6, CHR-16). That's
  the floor. Ships seeded at world generation are insured.
- **Insurance lowers what fighting costs, not how dangerous it is.** A commander weighing
  an objective counts the ships it could lose less what their insurance would pay
  (CHR-10, MIL-2). Combat can be frequent, and a loss is a setback rather than ruin.
  Defenders running for the Lattice is the other tool for that.
- `later` **Different plans at purchase,** chosen by risk tolerance (CHR-4): a cheaper
  premium with a smaller payout, or none.

*Why:* with combat frequent and every defeat a destroyed ship, losing was too often
ruinous. Tune 2 ended with about 1,000 characters shipless and broke.

## The player

### CHR-17 The player is one more character `v1`

The player follows every rule here, with no special information or access. They
**start as a neutral trader**: neutral standing with the Trade Authority and a small ship
**without a Lattice Drive**. Getting one is the moment the universe opens up. The roles
open to them are the roles open to everyone: trader, courier, scout, smuggler, spy,
escort, mercenary, sworn commander, governor, pirate. A player governor who leaves fealty
becomes the root of their own faction, by the same rule as any governor (FAC-2, FAC-11).

*(proposed, roles round)* **The one exception is the steward,** which is NPC-only in v1
(FAC-16). Time stops while the player is at a planet, so a player steward would have
nothing to do. A player steward is `later`.

*(proposed, 2026-12-25)* **Nobody signs the player on without asking:** no governor hires them, no merchant takes them as an escort, and
they're given no planet or post they didn't ask for. *(2026-12-29: built)* They can ask for both (CHR-22, CHR-24).

*(proposed, 2026-12-25: built)* **They have pages of their own:** the character (credits, bounties owed, reputation, the job in hand, and where they stand
with governors, stewards and pirates) and the ship (hull, handling, weapons, hold, fuel and worth). The flying screen says nothing about the
job unless something has to be done about it at once.

`open` How the start reaches the Lattice Drive (OPN-43). Both the merchant and the
warrior paths should reach it by their own work. The warrior's escort jobs need a drive
for Lattice merchants, and a merchant's choice between a drive and a ship without one is
a real fitting decision (TRD-18).

*(proposed, 2026-12-24)* The player's character decides nothing for itself, but pays running costs like anyone (SYS-21) and buys fuel
(ECO-11). **Firing on someone who had no quarrel with them makes that ship's faction hostile,** and its patrols attack, until the
player lands somewhere the faction doesn't hold. That's the rule for a caught spy (SYS-17). Firing on a pirate loses any favour with
them (PIR-9). *For testing, not design:* the player starts in a freighter with a drive, and can change hull for nothing.

*(proposed, 2026-12-24: built)* **The player lives by the same rules at a planet and in space** (`port.hpp`):

- They trade at the market's prices, one good at a time, and hear of prices elsewhere as a merchant does. *(2027-01-01, the human's: built)* They can dump what's in the hold in any port, for
  nothing, to take something else on: not a job's cargo, which goes back when they give the job up.
- They buy hulls at the yard's price, insurance included, with the old hull traded in.
- They take one job at a time from the board, and are turned down for the reasons anyone is. Not on their board yet: hunting real
  fleets, escorts, guard duty, spying and smuggling.
- *(2027-01-01, the human's: built)* **They start off the Lattice,** "so not in the middle of the map or CTA territory": at a planet no gate serves, in a culture's own space, at least three sectors from the CTA's. Of
  those it's one picked by the world's number from the quiet ones with at least three other planets near enough for a ship without a drive to trade with and work for (that part is the assistant's), where a world has any.
  Their culture is that planet's, so their first ship is too.
- *(2026-12-31, the human's)* **They start with more, and get more back:** 10,000 credits to begin with, where anyone else has 2,000 (`player.start_wealth`), and 5,000 each time the ship they fly is
  destroyed, whatever the insurance pays (`player.relief`). The first climb took too long. Losing another ship of their fleet pays only its insurance.
- **A lost ship** takes its cargo and the job with it. The insurance pays (CHR-21) at once, and the free hull (CHR-16) is waiting where
  the pod lands (CHR-15). Whoever was after them can still shoot at the pod, but nobody new sets on it. *As built:* 140 m/s, against 87
  for the fastest ship and 200 for a missile; a boost takes it to a missile's speed for 4 seconds in all; it has 60 hull, where a missile
  does 150; and it's down once a fifth of the way into a landing zone.

*See:* NET-6: with several players, each is one such character.

### CHR-18 Death and saving `v1`

If the player's pod is shot down, they die and reload. The penalty of death is the
reload; pod upgrades and careful play lower the risk. The game **autosaves when the
player lands** at a planet, as in Escape Velocity. *(2026-12-25: built)* It saves again as they leave, with what they've bought. There's one
saved game. *(2026-12-27)* The game opens on a menu (NET-12): a new world, or the saved game, which opens in that port. `make resume` goes straight to the saved one.
"Start over" on the port's page begins again in the same world.

### CHR-19 Named characters and static casting `proposed`

Named merchants are characters like any other. Replacing procedurally generated
characters with hand-made static ones, so the player meets authored personalities, is an
idea to try; it may be too hard to manage.

### CHR-22 The player in a governor's service `v1` `proposed`

*(2026-12-29, the human's aim; the rest the assistant's: built)* The player can swear to a governor as one of its commanders (REL-8). They ask, in port, and
nobody asks them (CHR-17).

- **The governor weighs them as it does anyone** (CHR-20, MIL-6): what they'd add to its defence against what they cost. It says no if it can't pay or has
  enough commanders, and never takes someone it dislikes or whose faction is after them. It must hold the pay for as long as an unpaid commander stays (ECO-19).
- **They get the stipend and signing bonus** (MIL-2, MIL-23) for the fleet they have. The faction's enemies are theirs. They still go where they like and take what jobs they like.
- **Now and then they're given orders:** to help a planet of the faction's under siege, their lord's first, or to join an armada or a guard that's gathering.
  Word takes the time news takes (INF-8), they're only asked to go where they can get to, and they've `player.order_days` to answer.
- **They can turn it down.** That costs their lord's opinion, as a refused call to arms does (REL-3), by `player.refusal` of it if it wasn't the lord's own business. Not answering, or
  saying yes and not coming, is the same. Below `player.dismissed_at` they're let go.
- **They can leave** when they like, and owe back what's left of the bonus over `hire.bonus_months`. What they can't pay costs opinion.
- A governor doesn't count on the player staying near when it weighs unrest (PRD-22), and never puts them in a post they didn't ask for.

### CHR-23 Tournaments `v1` `proposed`

*(2026-12-29, a playtester's idea; teams of equal strength, three rounds, a ship by experience are the human's, the rest the assistant's; 2026-12-30, the human's: a team can win without the player: built)*
A planet holds tournaments the player can enter in port. They're for fun and money, and a place to try out how ships fight.

- **Three rounds.** In each, two teams of three to five warriors' ships (MIL-30) fight until one has none left. Both are drawn anew for the round and come to about the same
  combat power, more each round. They have the same big ships, a gunboat or more, and differ in the small ones.
- **The player gets a ship of their team's by their combat experience:** the combat power of all the ships they and their fleet have destroyed, in tournaments too. With none it's the worst.
  The next one up takes `player.prowess_step`, the one after that four times as much, then nine.
- **If the player's ship is destroyed, their team fights on without them,** with whatever was out of the ship's bay. They watch from behind one of the team, and can go from one to the
  next. If the team wins they've won the round, and have a ship again for the next one. They've lost the tournament once nobody in their team is left.
- **They've also lost it** if they stay out of the ring for 10 seconds, or leave port between rounds.
- **Nothing in it is real but the prize:** the ships are lent, nobody's hurt, and no time passes. Their own ship and fleet wait in port.
- **The crowd pays the prize** out of its own money (ECO-17), `player.tourney_ticket` for each thousand people, to whoever wins all three rounds.
- **A planet holds the next one** `player.tourney_days` after the player entered the last, however that went. Pirates hold none, nor does a planet under siege or with too few people.
- *(later, the human's)* Much more of this once there are cultures (WLD-18).

*See:* NET-13, a tournament between players: this ring and this fight, with the teams and ships chosen by whoever's in it.

### CHR-24 The player governs a planet `v1` `proposed`

*(2026-12-29. The human's: they're given a planet, or win the vote for one they helped take; they set its taxes, defences and projects and hire its commanders;
they govern only while they're there, and a steward keeps to standing orders while they're away. The rest is the assistant's: built)*

- **They have to have asked** (CHR-17). In port they can let it be known that they'd take a planet, and take it back. Then they're weighed like anyone (CHR-20):
  by the lord they serve, when a planet of its loses its governor (FAC-17), and by whoever leads an armada they've joined, for the planet it takes. The faction's vote
  comes first, as always (FAC-18): it says which lord gets a conquest, and that lord says who governs it.
- **Governing ends their service** to a lord (CHR-22), not their job or their place in an armada. They can go on working.
- **Only while they're at the planet** can they:
  - set its two taxes: on what it makes, `econ.levy_min` to `econ.levy_max` (ECO-18), and on trade, up to `econ.tax_max` (ECO-3);
  - hire commanders and let them go, and say whether the steward does so too or only they do;
  - order up to six projects (PRD-21), and put the one being built aside for the next, which keeps its work;
  - give the planet up. Whoever would choose its next governor does.
- **They hear how it is wherever they are,** and of a siege once the news could have reached them.
- **A steward is found at once,** and does the rest as anywhere (FAC-16): the money, the vassals' tribute, and more projects when the player's are done. Without one, nobody hires,
  and nothing is built that they didn't order.
- **They vote** *(2026-12-29, the human's)*. The faction votes every week whether they're there or not, so at home they say how they'd vote and that stands: for or against a war with each neighbour
  (DIP-4), and which lord should get what the faction takes (FAC-18). A war they've no view on is left to the others. A conquest they want for themselves
  unless they've said otherwise. It counts by the size of their branch, and their steward still votes its own share.
- **Nothing else political is done in their name:** no petition, defection, rebellion or campaign. Those are theirs to do (CHR-25).
- **They're paid the governor's share** (FAC-21), times `player.pay`, each month. Their own fleet isn't on the planet's payroll.
- **They can lose it.** A capture takes it from them (FAC-8), and so does a revolt (ECO-13). A commander whose ship is destroyed leaves (CHR-16), and if the player keeps
  the hiring to themselves nobody is replaced until they're back.

*Measured (2026-12-29, four v1-size worlds):* a planet opens to a new governor nearly only by being taken, 7 to 20 times a year among 120, so an armada is the way to one. A player in a
warship who was with the armada got the planet in about 6 of 10 captures with some reputation and 3 of 10 with none, a gunboat in 5 of 10, a fighter in 2 of 10. So nothing was added to help them.

### CHR-25 A faction of their own `v1` `proposed`

*(2026-12-29. The human's: rank's third step, to leave fealty, take vassals, and make war and peace. The rest is the assistant's: built)*

What any lord or leader can do, the player does by hand, on the same rules. All of it at their own planet, but for talking to another governor, which is done at that governor's.

- **Leaving their lord.** They break away with everyone who answers to them, and the old faction goes to war with them at once, as with any rebel (FAC-20). Or they take their planet over to another lord who'd have
  them: near enough (`fealty.threat_days`), not at war with them, and with a leader who doesn't think ill of them. Either way their old lord and leader remember it (FAC-11).
- **Vassals.** Small factions and unhappy planets come over by themselves, as to anyone (FAC-11, FAC-24). The player can also ask a governor in person. It says yes if by its own reckoning it would leave
  its lord, or can't stand alone, and the player's faction suits it best; else it says why not. A **gift** improves its opinion (REL-13), one a month.
- **War.** When they lead, nobody goes to war without their word. Their lords vote as always (DIP-4). If the vote is for war they wait `player.council_days` for an answer, and silence is a no. Going against
  the vote, either way, is overruling it (FAC-19).
- **Peace.** After the first month, and while neither side has a fleet out, an enemy names its terms: midway between the two sides' prices (DIP-3), or as much as it would give where the two don't meet.
  They take it or leave it. Their steward has a standing order for while they're away: never, only if they'd be paid, or on any terms.
- **Sending a fleet** (MIL-28), as a lord or a leader. They pick a planet of an enemy's, or a pirate one they know of. The strongest commander they have at home leads, others join for the pay, and the
  player goes along if they've nothing else on, so their own ships count. They pay the wages out of their own money, less the faction's part against an enemy. It
  goes for that planet or for nothing, and comes home after. They may try it at one chance in three, as a relief force does; other leaders want an even one.
- **What it takes** goes by the faction's vote (FAC-18), with the player first in line as the one who took it. As leader they can want it for someone in particular, which overrules the vote.
- **Tribute, the faction tax and its treasury** stay with their steward, by the usual rules (FAC-6, FAC-21, FAC-23).
- **If they lose the planet,** a fleet they've sent breaks up, and what they'd said is forgotten.

*Measured (2026-12-29, six v1-size worlds at day 300):* with the player in a warship, one in five of the lords with a commander at home had somewhere they could send a fleet. Of 24 sent, 11 gathered enough to
set out and 5 took their planet. Other leaders' fleets set out three times in ten. They count on free traders, who seldom come, so the player's estimate counts only governors and sworn commanders.

## Choosing for posts

### CHR-20 One fitness function for every post `v1` `proposed`

*(roles round)* Whoever fills a post scores the candidates with **one fitness function**,
on data that already exists, with weights for each post:

| Post | Chooser | Leans on |
|---|---|---|
| Governor | the liege, the capturing keeper (FAC-8, FAC-9) or the succession (FAC-17) | combat power, reputation, opinion |
| Steward | the governor | trade power, reputation, opinion |
| Commander | the governor | combat power, affordability, opinion |

- **The inputs** are the two power ratings (CHR-12), reputation (REL-7), the chooser's
  opinion of the candidate (REL-2), shared culture (WLD-18), and for commanders, what the
  stipend costs (MIL-2). The weights are Phase A tuning.
- **Opinion carries real weight, and power and reputation have diminishing returns,** or
  the biggest fleet or the richest merchant wins every post.
- *(2026-12-29: built)* **A richer planet is more selective about its governor.** It passes over anyone whose fleet and reputation don't come up to its bar, which rises with its income to
  `fit.select`, as long as somebody it knows does. If nobody does, it takes the best there is. The human's; see FAC-21.
- **Governor and steward are single seats:** the best fit takes it. **Commanders are an
  open market:** a governor hires zero to many, each when its value clears its cost in
  the budget (MIL-6). Zero is a valid state.
- **Risk tolerance isn't an input** (CHR-4).

*Answers:* OPN-15 (how a governor weighs hiring) and OPN-40 (what reputation is worth to
an employer: it weighs in every pick).

