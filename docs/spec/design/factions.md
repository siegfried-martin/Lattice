# Factions and fealty (FAC)

Who holds planets, how factions form and hold together, the deal between a liege and a
vassal, what happens to a conquered planet, and the Trade Authority.

## Governors and factions

### FAC-1 Every planet is a state with its own governor `v1`

Every planet is its own state, run by a **governor**. It has an economy (ECO-2), its own
defences (MIL-5), and the commanders who hold contracts with its governor. **Every planet
always has its own governor,** and no character governs two planets.

### FAC-2 A faction is a fealty tree `v1`

A governor gains power by getting other governors to swear fealty to them.

- Every governor has at most one **liege**. The structure is a forest of fealty trees.
- **A faction is a root governor and everything under them.** It isn't stored
  separately. When a vassal breaks fealty, their own vassals stay sworn to them, so a new
  faction exists: the rebel and their branch.
- Standing with a faction is standing with its root (REL-5).
- *(2026-12-31, the human's: built)* **A faction goes by its leader's name,** the governor at its root: "Owners of planets are governors... you name the faction by the planet at the root, it
  should be by the faction leader which is the governor at the root." On the map, in a planet's details, on the channel and everywhere a faction is named it's "Anse Varro", "Anse Varro's
  faction" or "Anse Varro's patrol", and it changes when its leader does. The Authority's is the CTA (FAC-13) and the pirates are the pirates. Between governors it goes by its planet.
- The game starts with a few **seats of power**: powerful planets far apart, each the
  root of a large tree. That is an initial condition, not an invariant; factions split,
  merge and form.

*See:* GEN-8, OPN-5 (how many seats).

### FAC-3 What governors want `v1`

Governors want military power: to defend themselves, to gain standing with their liege,
and to launch invasions. So they hire the most powerful commanders they can afford,
through the budget model (ECO-8).

### FAC-4 Wealth is the root of military power `v1`

Force comes from commanders, and commanders go to whoever pays. A typical planet can't
support enough commanders to conquer a defended neighbour. A very rich or lucky one can,
which is one way a new faction starts. Starving a planet's trade starves its ability to
keep commanders: economic warfare is real warfare. A rich rival can lure commanders
away.

## The fealty deal

### FAC-5 Services down, obligations up `v1`

**The liege provides:**
- **protection:** reinforcements along the Lattice when the vassal is attacked (MIL-11);
- **patronage:** investment when the vassal needs it (FAC-7);
- **intelligence:** the faction's shared information (INF-4);
- **trade:** the faction's merchants, who trade at the vassal's markets (TRD-3).

**The vassal owes:**
- **tribute:** a share of its income passed up to its liege (FAC-6);
- **military service:** its commanders join when the liege raises an army, with the liege
  paying their stipends while they serve (MIL-3); *(proposed, war and fealty round)* by
  lending their service contracts when the liege asks, for a fee, refusing at a cost in
  favour;
- **the liege's wars:** a vassal is at war when its faction is, which cuts its trade with
  the enemy and exposes its merchants. Border planets pay most of this cost.

*Why:* without a deal there's nothing to be loyal or disloyal about.

### FAC-6 Tribute `v1`

A vassal pays its liege a share of its income on a regular schedule. **The liege sets
each vassal's tribute rate,** a budget lever: high tribute funds wars and raises the
chance of defection (raising it is a bad deed, REL-3); low tribute keeps vassals loyal
and leaves the liege poorer. Tribute is how the root gets the money to pay faction
merchants (TRD-3) and fund wars.

- **Cascade** *(proposed)*: each governor pays tribute on what it receives from its own
  vassals as well as its own income, so the root's share of a planet shrinks with depth.
  Without a cascade, granting a planet gives away all its income and lieges would rarely
  grant.
- *(proposed, war and fealty round)* **Tribute is meant to be high.** It's what pays the
  root's bounties (MIL-18). The target is 20% to 30% of a vassal's net income (CHK-26);
  in round 4 it was 3% to 6% of the money created, and patronage paid down was 1.3 to
  2.7 times the tribute paid up.
- *(proposed, tax round: built)* **Taxes are instant.** They come off a planet's income
  each day, so it budgets on what it keeps and a tax can never put it in debt. A day's
  loss is carried until income covers it.
- *(proposed, tax round: built)* **There's a customary rate,** a norm every governor
  thinks fair: 15% for tribute (`fealty.tribute_norm`), 15% for the faction tax (FAC-21; 10% until it had a
  treasury to fill, FAC-23).
  Each month a vassal's governor thinks worse of a collector that takes more than the
  norm and better of one that takes less, at half the strength. What counts is the extra
  tax against what the planet has left to live on, so a rich planet minds less.
- *(proposed, tax round: built)* **A liege takes all that loyalty allows.** It raises each
  vassal's rate while it foresees that vassal staying loyal enough a year on, and eases
  off once it doesn't. "At every level the liege sets the tax rate to make the most money
  for themselves."

*See:* OPN-7, ECO-9.

### FAC-15 Asking for tribute relief `v1` `proposed`

A poor or starving vassal can **ask its liege for a lower tribute rate.** It may ask
only when it meets a **fixed need test**, set in config, that anyone can check:
- its population is short of life support (`relief.shortfall`);
- its net income per head is below `relief.income_share` (half) of the median lawful planet's *(enclave round; was a
  fixed 200 per thousand a month, set for an older economy: 94% of vassals counted as poor, so nearly all paid
  5% tribute for good, and the refusals drove most defections)*; or
- it was captured within `relief.capture_months`.

The liege decides through its budget (ECO-8), weighing the tribute it gives up against
the vassal's loyalty and later recovery. **Granting** sets the rate to `relief.rate` and
is a good deed; **refusing** is a bad deed, so a refusal moves the vassal toward
defection (FAC-11). **Relief ends** when the vassal has passed no test for
`relief.clear_weeks`, and the rate returns to where it was.

- **Why the need is fixed:** if any vassal could ask, every vassal would, and a refusal
  would be a cost the liege couldn't avoid. A fixed test makes asking a real claim.
- It is how developing planets get subsidised: a liege pays for a vassal's growth in
  tribute it doesn't collect, not in money it hands over (FAC-7).

### FAC-22 Resentment of taxes builds `v1` `proposed`

*(market overhaul, stage 5; replaces FAC-6's flat monthly deed)* A vassal's grievance grows
each month by how far the rate is above the norm, and halves every three months. One month
of high tax is mostly forgiven; a standing one is felt more each month, until it levels
off. A rate below the norm builds goodwill the same way. *Why:* "if the capital needs to
raise for a month to make up for war losses… that's OK… but if it stretches longer then
they start getting more upset."

### FAC-7 Patronage `v1`

*(market overhaul: removed. Lieges help with lower rates (FAC-15) and the capital with a
grant (ECO-20).)*

Patronage is a liege's **upfront investment in a vassal planet**, repaid later by higher
tribute. Its main use is rebuilding a newly conquered planet whose economy is wrecked.

- It's risky: the planet can be retaken before it pays off, or its governor can defect
  with the rebuilt planet.
- It's also a service, so it raises the vassal's opinion of the liege (REL-3), which
  partly offsets the defection risk.
- A liege can invest by paying money, or by setting a low tribute rate for a while (a
  grace period).
- The liege's opinion of each vassal (favor) decides who gets patronage.
- *(proposed, war and fealty round)* **Patronage is for rebuilding captured planets,**
  not for bailing out any vassal in debt. A poor vassal asks for tribute relief instead
  (FAC-15). In round 4 the budget paid patronage to every vassal in the red, and more
  money flowed down the tree than up it.

## Conquest

### FAC-8 Keep or grant `v1`

*(proposed, ambition round)* The faction first votes on which lord receives the planet
(FAC-18). The rule below then runs from the lord who wins it, not always from the lord
whose army took it. *(armada round: built)* When a leader with no planet wins the vote, it
governs the prize itself, and this rule, run from the root, decides only whose vassal it is.

When a governor's army takes a planet, that governor either:

- **keeps it:** installs a new governor directly under themselves, who pays tribute to
  them; or
- **grants it** to one of their vassals, who faces the same choice.

The choice moves down the tree until someone keeps it. A governor with no vassals has to
keep it.

- **Keeping** brings tribute straight to you, and the planet's loyalty is to you, but
  it's one more direct vassal to protect.
- **Granting** rewards a vassal and strengthens them, but a stronger vassal could defect
  with a bigger branch, and you give up some or all of the income (FAC-6).
- **Geography decides a lot on its own.** Protection is worth less from far away, so a
  distant conquest next to one of your vassals is more loyal under that vassal. Trees
  grow along geographic lines without a rule for it.
- A vassal next to the planet who sees it kept or given elsewhere may feel passed over
  (REL-3).

### FAC-9 Choosing the new governor `v1`

Mount & Blade style: **the governor who keeps the planet chooses its new governor** from
existing characters with good standing and reputation, with **extra weight for the
commander who led the capture**. So a commander's chance of becoming governor depends on
how far down the tree the planet travels. There is no pool of standing politicians.

*(proposed, roles round)* The choice is the governor post's fitness function (CHR-20),
with the capture bonus on top. Stewards now exist (FAC-16), and a steward is a
candidate for any seat its chooser fills.

*(open)* Whether "governing skill" weighs in. Skills come from missions, and a candidate
has never governed; it could be generated with the character, or reputation and
relationship could carry the choice alone (leaning that way).

*See:* REJ-8 (reversed), REJ-9, OPN-10, FAC-17.

### FAC-18 The faction votes on a conquest `v1` `proposed`

*(proposed, ambition round)* The human: "the faction government decides who gets a
planet after conquest with a higher probability going to the lord that took it. this is
what bannerlord does, there's a vote and using relations to garner support… that way a
faction government can prevent 1 lord from becoming too powerful, but that lord might
get resentful if they are not getting planets they take."

- **Candidates:** the lord whose army took it, the lords who sent commanders to that
  army (MIL-3), and the faction's leader. *(armada round: built)* "The lord who took it" is the
  armada's leader, planet or not (MIL-28). Its bonus is why it usually wins.
  *(2026-12-30: built)* A lord who came with it is a candidate too, not only one who sent commanders. The leader has all of the bonus, and the others a part of it, by the share of the
  strength that came from them. The same goes for the player, when they've signed on with one (MIL-28).
- **Voters:** every lord in the faction, weighted by the size of their branch, as in
  the war vote (DIP-4). The leader's vote counts most.
  *(proposed, court round)* **A planet's steward votes too,** with
  `vote.steward_share` (a third) of its planet's weight; the governor casts the rest,
  or all of it when there's no steward. A steward scores the candidates by its own
  opinions, so its own governor gets no self bonus from it. A vote is the steward
  post's big prize, besides the chance of a planet, and it makes stewards worth
  courting (REL-13).
- **Each voter scores each candidate** from what it knows and feels:
  - its opinion of the candidate (REL-2), so earned relations win votes;
  - a bonus if the candidate's army took the planet;
  - how near the candidate is to the planet, since protection from far away is worth
    less (FAC-8);
  - itself, if it's a candidate;
  - **against a candidate the planet would make dangerous:** the chance that
    candidate would rebel (FAC-20) once it holds the planet. A faction holds back a lord
    who's growing too strong by the same arithmetic that makes it strong, not by a
    special rule.
- **The winner receives the planet** and keeps or grants it down its own branch
  (FAC-8). Its new governor is chosen as FAC-9 says.
- **The lord whose army took it and loses the vote** thinks less of the winner and of
  the leader, more the more the planet was worth (REL-3).
- *(later)* Lobbying: spending something to sway a vote. Opinion earned through deeds
  is the only lever for now.
- *(as built, ambition round part 2)* Each voter's score for a candidate is
  `vote.took_bonus` for the capturer, less `value.protect` × its travel days to the
  planet, plus `vote.self_bonus` for itself or else `fealty.w_favor` × opinion / 100, less
  `vote.w_danger` × the candidate's ambition with the planet (FAC-20; never the root's).
  What the planet adds to a branch's power is the faction's power per unit of income ×
  the planet's income. The vote is read from the world, not from beliefs, as the war
  vote is (DIP-4). The capturer's resentment is `deed.vote_lost` × the planet's income
  against its own, up to 2. `vote.enabled` false turns the vote and the overrule off.

### FAC-19 The leader can overrule `v1` `proposed`

*(proposed, ambition round)* The human: "the leader can override the vote, it creates a
nice tension and cause for resentment. also a rich planet that has nowhere to spend it
and wants war but is getting outvoted or overruled is also a source of resentment."

- **The faction's leader can overrule either vote:** who receives a conquest (FAC-18),
  and whether to declare war (DIP-4), either way.
- **It overrules when its own choice is worth more to it than the loyalty it costs:**
  each lord who backed the losing side thinks less of the leader, by how much it wanted
  the outcome. Being overruled costs more opinion than being outvoted. Risk tolerance
  (CHR-4) scales how readily a leader does it.
- **Resentment from war:** a lord that wanted a war, with commanders sitting idle or
  money piled up past its reserve (MIL-22, DIP-4), thinks less of its leader each week
  the faction stays at peace, more if the leader overruled a vote for it.
- Resentment lowers opinion, and low opinion of the leader drives rebellion (FAC-20)
  and defection (FAC-11).
- *(proposed, court round)* A steward on the losing side is a voter like any lord, and
  resents being overruled in the same way.
- *(as built, ambition round part 2)* **The arithmetic.** On a conquest, the leader's gain
  is its score for its own choice less its score for the vote's, × (0.5 + risk
  tolerance). The cost is `vote.overrule_cost` × the sum over the other lords of their
  branch's share of the vote × their want, clamp(score for the vote's choice − score for
  the leader's, 0, 1). On a war, a lord's want is how far its vote is past the threshold
  on its side, in thresholds, up to 1, and the leader's gain is its own want for the
  other side × (0.5 + risk tolerance). The leader overrules when gain > cost; each
  overruled lord takes `deed.overruled` × its want.
- *(as built)* **A veto holds** for `vote.veto_days` (90): no vote on that war until then,
  so the leader isn't overruling the same vote every week.
- *(as built)* **Kept at peace:** each week a faction is at war with no one, a lord whose
  vote against some neighbour passed the threshold, with commanders idle or a hoard,
  takes `deed.kept_at_peace` × its want, × `vote.veto_grudge` (2) while a veto on that
  war stands. A week the faction declares a war, nobody resents the peace.

### FAC-10 Capture costs prosperity `v1` `proposed`

Taking a planet **drops its prosperity**, so every conquest starts with a rebuilding
decision. A long siege does more damage on top. Prosperity recovers slowly on its own
and faster with patronage, and tribute follows prosperity, so the payback is visible.

*(order round: built 2026-12-23)* **It costs order most of all** (PRD-22): a captured planet's order falls to 25%
(`capture.order`) *(garrison round; was a quarter of what it had, so a planet taken twice had nearly none)*, so it makes far less and may revolt for months, unless a fleet stays to settle it. The human: "when a planet
is first taken over it should be an economic liability… Expanding should have a cost in other words with a long term benefit."
*Found before it:* a captured planet earned 18% more in its first month than before, and as much as ever after.

*See:* OPN-8, SYS-13.

## Stewards and succession

### FAC-16 The steward `v1` `proposed`

*(roles round; reverses REJ-8)* A governor appoints a **steward** to run its planet's
economy. It's a contract (REL-8) that either side can end, and the governor picks by the
steward post's fitness function (CHR-20). The steward is an NPC-only role in v1
(CHR-17). *(2026-12-29: built)* The player's steward runs their planet by standing orders while they're away (CHR-24).

- **The steward decides the economy:** everything that isn't war, defence or politics
  (CHR-4). The governor decides how much goes to war and defence, how that share is spent,
  and the politics.
- **The steward runs the planet while the governor sails** (MIL-20). It holds the
  planet's information and receives its messages, and answers requests by the rules
  the governor would use (INF-16), with its own beliefs. The governor and steward share
  what they know when the governor comes home (INF-4). No rule keeps a governor at home
  during a siege; leaving is the governor's risk-tolerance call.
- **It has to be worth taking:** a salary from the planet's budget (an operating cost,
  ECO-4), and the faction's information (INF-4). That makes stewarding a way up for
  merchants and spies, who bring trade and information skills to it.
  *(proposed, court round)* The salary is a share of the planet's income, smaller than
  the governor's (FAC-21), and the post carries a vote in the faction's decisions
  (FAC-18, DIP-4).
- *(proposed, court round)* **The steward pays for the planet's spy missions from its
  own money** (MSN-11), out of the same purse as its politics (REL-13 to REL-15). It
  holds the planet's information, and its share of the income gives it a stake in the
  planet's safety. The human: "save for their eventual governor promotion and fleet,
  spend on gifts to get the promotion, spend on rumors to prevent others from getting
  the promotion, or defend their current planet so they don't lose everything and help
  with the war effort which may give the faction the new planet for them to take over."
  At war it sets aside a monthly allowance for spies, bigger the greater the threat and
  the more cautious the steward, before it spends at court, and can dip into its nest
  egg for it: a bold steward keeps more for court, but its planet is never left blind.
  A planet with no steward pays from its governor's share. Built with the court
  (SYS-17).
- **A planet with no steward** is run by its governor, which then stays home.

*Why:* a governor who commands a fleet needs someone to run the planet while it's away,
and the economy gets a decision-maker of its own.

### FAC-17 Succession `v1` `proposed`

*(roles round)* A governor can die now that governors sail (MIL-20, CHR-15).

- **A governor dies:** the steward runs the budget meanwhile, with no new objectives
  posted. The liege (the governor above the planet in the tree) chooses the successor by
  the governor post's fitness function (CHR-20), and the steward is a candidate.
- **A root dies:** **the steward of the root's planet becomes its governor,** and so the
  root (FAC-2). The root appointed it, so the faction goes to someone the root trusted.
  The vassals' opinion of the new root starts from their opinion of that character, so a
  succession is a natural moment for defection (FAC-11), with no extra rule.
- **No steward:** a vassal planet's liege chooses as above. At a root, the vassal whose
  governor thought best of the old root becomes the root, as when a root's planet is
  captured (SYS-13), and chooses the dead root's successor under itself. A root with no
  vassals is succeeded by the best fit among its own commanders.
- **Capture isn't death:** a captured planet's governor is deposed and the planet goes
  through keep or grant (FAC-8). The steward's contract ends with the deposed governor's.
- *(proposed, court round)* **The heir is the vassal with the biggest branch.** When a
  root's planet is captured (SYS-13), or a root dies with no steward, the root's direct
  vassal with the most planets below it in the tree becomes the root. The one with the
  highest net income, tribute received included, breaks a tie. It used to be the most
  populous or the most loyal. The human: "governor with the most number of vassals, tie
  breaker to richest I guess in that unlikely event." The strongest branch takes over
  whole, and its seat already collects the most tribute (FAC-21).

### FAC-21 Personal shares of income `v1` `proposed`

*(proposed, court round)* The human: "Leaders of factions should be the wealthiest
characters in the game… The subjects of faction leads should be the second wealthiest
class of people." On stewards: "Maybe it does make sense for them to pay for spy and
messenger missions and get a smaller portion of planet income?"

*(armada round: built)* The governor's share is 15% (was 5%): its own money now pays for armadas
(MIL-28). The human: "We might have to increase the share of money the governor gets."

- *(2026-12-29: built)* **A richer planet pays its governor more, but not in proportion.** The human: "It's fine if richer planets pay more but they should be more selective. And the
  current variance… seems very high." A planet with `share.usual` of net income a month pays `share.governor` of it. Above and below that the pay goes by the square root
  (`share.curve`), so four times the income pays twice as much, and the rest stays in the treasury. The steward's share goes the same way. The two together never
  take more than `share.most`. Who gets the richer planets is CHR-20's.
- **A governor takes `share.governor` (5%) of its planet's monthly net income** as its
  own money, and **its steward takes `share.steward` (2%)**. Both are obligations, paid
  before the budget's options (SYS-5). The steward's share is its old salary, kept at
  2% because it pays for spying as well as politics: in the ambition round's runs,
  salaried spies cost about 0.5% of all planets' net income.
- **Net income counts tribute received** (SYS-5), so the share grows up the tree. The
  leader's seat collects the most tribute, which makes the leader the richest character
  and its direct vassals the next richest class, with no special rule for leaders.
- **What they spend it on:** ships, for a governor that sails (MIL-20); politics
  (REL-13, REL-14); a steward's spy missions (FAC-16); and savings to bring to a seat
  they inherit (FAC-17).
- *Why:* at the end of three runs, leaders ranked in the middle of all characters by
  personal wealth, and stewards ranked at the top. A seat paid its governor nothing,
  and a steward's 2% piled up with nothing to spend it on.
- *(as built, ambition round)* `fealty.faction_tax`, a share of every vassal's own
  income paid straight to the root, is in the code at 0. At 5% to 20% it made leaders
  richer, but they spent the money before payday, so splitting barely changed. It's
  removed if the court round's runs don't need it.
- *(proposed, tax round: built)* **The faction tax is on.** Every member pays its root one
  rate, the same for the whole faction, taken before tribute (FAC-6). The human: "I like a
  separate faction tax as well as the liege tax. The faction has separate expenses like
  bounties and merchants." The root sets it from the faction's treasury (FAC-23, which
  says how), and raises it only while few of its members would turn disloyal over it.
  `fealty.faction_norm` replaces `fealty.faction_tax`.

### FAC-23 The faction's treasury `v1` `proposed`

*(built 2026-12-22)* The human: "The faction Treasury is considered the war chest because it pays
bounties. This is what should dictate wars not planet treasuries." And: "the taxes they raise directly
through their vassals and planets pay for personal armies and the faction tax pays for bounties and
grants."

- **A faction has a treasury of its own,** apart from its capital's. The faction tax (FAC-21) goes into
  it and nothing else does, but for what an enemy pays for peace (DIP-2).
- **Every planet pays the faction tax, the capital included,** at the one rate. "The capital planet
  would pay the same faction tax, that makes sense." A planet alone is a faction of one, and saves for
  its wars the same way.
- **It pays for what the faction owes:** bounties and capture bonuses (MIL-18, MIL-28), what it pays
  for peace, half the wages of armadas against an enemy (MIL-28), and grants once they're built (ECO-20). The capital can't spend it on projects, and its own
  treasury doesn't make up what's short.
- **A capital's own taxes and its vassals' tribute** (FAC-6) stay with the capital, as any liege's do.
- **It decides war and peace:** how full it is votes for or against war (DIP-4), and moves the price of
  peace (DIP-3). Full is `fealty.full_months` of the faction's tax at the norm, and what it owes comes
  off first.
- **It sets the tax:** up a step a month at war while it isn't full; at peace the norm until it's full,
  then down a step a month, since there's nothing to save for.
- **It goes where the faction goes:** to a new capital when the old one falls, and to the faction a root
  joins. A planet that breaks away takes none of it. When a faction's last planet falls, or its capital
  turns pirate, the money is in that planet's treasury, and so part of the spoils.

## Holding together

### FAC-11 Defection `v1`

A governor breaks fealty when **their opinion of their liege has been low for a
sustained period and a better alternative exists**: independence (when nothing nearby
threatens them) or a rival liege. The vassals sworn to the defector stay with them, and
each can defect in turn by the same rule.

- Shared culture keeps opinion up (WLD-19). *(proposed)* The share of the faction's
  planets that are the vassal's culture raises the resting point of the vassal's opinion
  of its liege.
- Leaving costs the protection, patronage and place in the tree that the deal gave. Its
  old liege owes it nothing now; whether the liege then attacks is ordinary war
  behaviour, not a punishment rule.

*(enclave round: built 2026-12-22)* **Where it goes:**
- **Independence only if it can stand alone:** its branch has at least `fealty.alone_share` (0.3) of the strength
  of the strongest faction within `fealty.threat_days`, or no faction is that near. The rule above always said
  "when nothing nearby threatens them", but no one checked, and 293 of 299 went alone.
- **Else to the faction near it that suits it best:** what it and that faction's leader think of each other,
  shared culture, and strength to protect it. It serves the lord there it likes best, never one it dislikes.
- **Else it stays,** and grumbles.
- **They remember.** Its old lord and its old leader think much less of its governor (`deed.forsworn`), so it isn't
  soon welcome back.
- **Grudges are people's, not planets'.** A new governor starts afresh, and so does the count of weeks.

*Why:* the damping (low for a while, plus a real alternative) keeps defection an
individual event, not a cascade.

*See:* CHK-1, FAC-20.

### FAC-20 A strong lord may rebel `v1` `proposed`

*(proposed, ambition round)* The human: "if a lord thinks their contribution to a
faction is close to or over 50%, they can rebel. a rebellion will create a new faction
and automatically put them at war with each other. this should be a pretty rare event…
between 0 and 5 times in the 5 year simulation, but it should be able to happen." And:
"I like your solution with chance of rebellion reflecting military power."

- **Rebellion has two causes.** Revolt (ECO-13) comes from low order *(order round; was misery and debt)*; ambition
  comes from strength. Both end the same way: the rebel breaks away with its branch as
  a new faction, and its old faction **declares war on it at once**. Unlike a failing
  planet, an ambitious lord with no vassals doesn't turn pirate; it rebels alone.
- **Strength is military power,** as the lord believes it (INF-1): the power sworn to
  its branch against the power of the rest of the faction. The chance is nothing well
  below half, and grows as the branch nears or passes it.
- **It's a weekly chance,** raised by low opinion of its leader or its liege, whichever
  is lower, and by risk tolerance (CHR-4). A loyal lord with half the faction's power
  stays; a resentful, bold one goes.
- *As built:* strength and opinion are read from the world, not from beliefs, as the war
  vote reads them (SYS-12). A planet whose governor's seat is vacant doesn't rebel.
- **Rare by design:** 0 to 5 ambition rebellions in a five-year run (CHK-30).
- *Why:* about 4 lords at any time already hold branches with half their faction's
  income (factions grow as chains), so strength alone would be far too common. Opinion,
  which the votes and overrules move (FAC-18, FAC-19), decides who acts.

### FAC-24 The small join the strong `v1` `proposed`

*(enclave round: built 2026-12-22)* A faction of at most `fealty.petition_planets` (4) planets that can't stand
alone (FAC-11) asks to join the one near it that suits it best, by the same reckoning, with chance
`fealty.petition_p` a week. Its treasury and the bounties it owes go with it; its wars and truces end. Not while
one of its planets is under siege. Remote planets have no strong neighbour, so they stay out of it.

*See:* WLD-24.

### FAC-12 The liege's tools `v1`

To keep a wavering vassal, the liege can send help, grant patronage or lower tribute.
Risk tolerance and the budget model decide how a ruler handles it.

## The Trade Authority

### FAC-13 A limited faction with a fixed ruleset `v1`

The **Trade Authority** runs the Lattice. It isn't a fealty tree, holds no planets and
doesn't play politics. It's never at war with any faction (DIP-7). It cares about dues and
pirates.

*(culture round, 2026-12-31, the human's)* **It has a home: the core, in the middle of the map** (WLD-27). In full it's the Central Trade Authority. The human: "The CTA portion in the middle acts
kinda like a faction. The lattice goes through it and this is the faction that receives payment for using lattice gates and hops, but they don't declare wars and don't take territory. Factions
don't declare war on them, except the pirates which are in a perpetual war with them." Its ships are the ones everyone flies (WLD-17).

- *Built:* the core and its planets, under a seat of the Authority's own, the last of the seats (GEN-8).
- *(2026-12-31: built)* **It fights no faction.** It holds no war vote, no faction can vote for war on it or declare one, and the player's realm page says why: "The CTA is at war with
  no one". ~~Not built yet.~~
- **It takes nothing.** It raises no armada, so it besieges no one, a pirate planet included: it hires hunters, as before (FAC-14). No planet can swear to it, by defecting, by petition
  (FAC-24) or at the player's invitation, and the player can't swear to it.
- **It loses nothing but to pirates' raids.** Its planets don't defect, revolt, secede or turn pirate, whatever their governors think of it. *(The assistant's reading: "don't take territory"
  says only that it doesn't grow. Keeping what it has is so that the middle of the map, where every culture's roads meet, stays the one fixed point, FAC-14.)*
- *(2026-12-31, from review)* **The player is held to the same when one of its planets is theirs** (CHR-24, CHR-25). They can't take the planet to another faction or break away with it: "The
  CTA's worlds swear to no one else". Leading it, they're offered no war, and none can be forced on its lords. Nor can they send a fleet at a planet, a pirate one included: "The CTA takes no planet".
- **Pirates are at war with it for good** as they are with everyone (DIP-7): they raid its space and its ships, and its hunters go after them.
- *(2026-12-31, the human's: built)* **The player can't govern one of its planets.** "No, players can only govern other planets. CTA acts more like a static entity and doesn't engage in
  politics really other than hunting pirates and shutting down gates if the owner doesn't pay." However they stand with its lords, a seat of its that falls empty goes to somebody else
  (CHR-17, CHR-24), and a player who serves one of them and asks for a planet is told: "The CTA gives its planets to none but its own". The world's own characters govern them as before,
  and do nothing with them that the rules above don't allow. *(The testing key that seats the player where they've landed still does, there too: the rules above hold them.)*
- *(2026-12-31, the human's)* **It's called the CTA**, as a faction and as a culture: "CTA should be called as CTA for faction and culture name." Everything on screen and on the channel says
  CTA. These pages go on calling it the Authority.
- *(2026-12-31, the human's)* **Payment is the planets' dues**, not a toll on ships: a planet pays for access, a gate holder for its gates, and a planet with a hop lane a little more (ECO-10).
- *(open, not built)* **Shutting a gate whose holder doesn't pay.** The human names it as one of the two things the CTA does. Today dues that can't be paid are only counted
  (`money.dues_unpaid`), and ECO-10 says a holder "pays the higher tier or becomes a pirate planet", with no lawful closed gate between. Which it's to be is the human's to say.

### FAC-14 What the Authority does `v1`

- It collects **two-tier dues** from every lawful planet (ECO-10).
- It spends them on **maintaining the network** (a sink, ECO-5), and uses the surplus to
  **hire mercenaries** to hunt specific pirates and keep stretches of the network clear.
  Those contracts are a main source of player missions and lower regional piracy
  (TRD-16).
- It holds the network key of every gate (WLD-12) and keeps its own opinion of each
  character, which is that character's Authority standing.
- *(proposed, roles round)* It runs a **mission board** at every planet (MSN-7), and its
  cut of those deliveries is income beside dues. Its mercenary contracts are where
  bounties in unclaimed space come from (MSN-10). *(Board round: both built.)*
- Its income stays close to steady and drops only when planets go pirate.

*Why:* the one fixed point in a moving world.

*See:* CHK-3.
