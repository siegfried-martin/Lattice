# Diplomacy (DIP)

How factions go to war and make peace. Modelled on Mount & Blade.

### DIP-1 Three states between factions `v1`

Every pair of **neighbouring factions** is in one of three states: **war**, **peace** or
**ceasefire**. The state is held between the factions' leadership (their roots, FAC-2)
and applies to every member. Factions that don't border each other are at peace unless
something puts them in contact. *(proposed)* "Neighbouring" means some planet of one is
within a set Lattice or sector distance of a planet of the other.

### DIP-2 Ceasefire `v1`

A ceasefire follows a war. **The loser of the last war pays tribute to the winner** for a
period (about three months to start), and **no war can be declared between them** while
it lasts. When it ends the factions are at peace.

- *(proposed)* The tribute goes to the winner's root, and its size follows how badly the
  war was going for the loser.

*See:* OPN-2.

### DIP-3 Suing for peace `v1`

A faction that sees it is doing poorly **sues for peace and offers tribute**. Being in
several wars at once is a common reason, but it isn't hardcoded: several wars just make
each one go worse.

- *(proposed)* "Doing poorly" is judged from the root's own beliefs: planets and fleets
  lost, the treasury draining, and **weariness**, which grows with every month at war.
  The number of wars isn't a term of its own.
- *(proposed)* The winner accepts when the tribute offered is worth more than its
  believed value of continuing: what it has been taking, or what it hoped to take when
  the war began, whichever is more. That hope fades as the war drags on without
  results.
- *(proposed)* The winner hears no offer until its armies could have reached the front
  (`dip.min_war_days`), so a war is fought before it's settled.
- *(proposed, peace round: built; replaces the three above except the first month)*
  **Peace has a price on each side.** The human: "There is always a cost at which either
  side would accept peace. For the defenders that's a positive cost initially (paying the
  other side), and for the attacker that's a very high negative cost." After the first
  month the two sides talk about once a week, at random times, and make peace when the
  prices meet. Each side's price moves with:
  - **strength:** the weaker side pays, the stronger wants paid; a second war splits a
    side's strength;
  - **the vote:** the declarer wants paid, more after a strong vote. The side declared on
    never wanted the war, so it has no vote term;
  - **time:** every month at war, each side gives way a little;
  - **results:** planets, fleets and sieges lost push a side to pay. What the enemy lost
    counts half, so heavy fighting wears both sides down;
  - **planets taken** keep the taker fighting, an effect that halves every two months, so
    a war that's winning ground goes on and a stalled one wears out.

- *(2026-12-29: built)* **Where the player leads a side,** it's theirs to say whether there's peace, and on what terms their steward may make it (CHR-25).
- *(proposed, market overhaul, stage 5)* **Weariness comes from the economy.** Most of the
  monthly term gives way to the income lost since the war began and to how empty the war
  chest is (which replaces debt). A small monthly term stays, so stalemates end.
- *(armies round: built)* **Nobody talks peace while an armada is out.** While either side has one
  gathering, sailing or fighting against the other, there are no talks between them. One that is only
  covering what it took (MIL-12) doesn't count. Before, 28% of the armadas raised against an enemy were
  called off by a peace made over their heads.
- *(faction treasury: built)* **How empty the faction's treasury is** (FAC-23) pushes it to pay, and a
  ceasefire is paid from one faction's treasury to the other's.
- *(proposed, market overhaul, stage 5)* **A ceasefire's payment is a share of the payer's
  income,** taken as it's earned, so it can always be paid.

### DIP-4 Declaring war `v1` `proposed`

Either faction can declare war during peace. What triggers it is not settled. The
working proposal is **a vote among the faction's governors, weighted by height in the
tree** (a governor's weight grows with the size of the branch under them). Each
governor's vote comes from what they know and feel:

- **for war:** idle commanders wanting campaigns (that's how commanders win planets), rich
  enemy planets near their own border (*(proposed, wealth round)* their treasuries count
  too, as the spoils they'd yield, MIL-19), believed strength over the target, prosperity
  built up during peace, and *(proposed)* money piled up beyond a reserve, which a war
  spends;
- **against:** wars already being fought, recent losses;
- scaled by the governor's risk tolerance (CHR-4).

*(faction treasury: built)* **The money that votes on war is the faction's** (FAC-23), since it pays the
bounties. Short of full it counts against a war, and past full for one, whoever's voting. What a governor
holds of its own no longer counts, but one with more than `dip.chest_months` of what hiring a fleet
like its own costs is restless at peace (FAC-19).

*(hold round: built)* **A lord votes for a war it has something to gain from.** It looks at the enemy's planets
as it would before raising an armada (MIL-28): could it take this one, with the people who'd come and the
money it has saved, and would it be worth the wages? Those that pass count in full. The rest count a little,
for raiding, if it has commanders to spare (`dip.raid_worth`). The human: "lords should vote for war if they
have enough saved up that they think they will have a chance of expanding their vassals through conquest or can
make money by raiding."
- **Strength, a full treasury, growth and idle commanders only make it keener** on a war it has a reason for,
  in proportion to what it could gain. By themselves they're no reason.
- *Why:* 62% of the wars nobody fought were a big faction declaring on a single planet, behind full walls or too
  poor to be worth taking. Being twenty times stronger was enough to carry the vote.

*(per-planet round: built 2026-12-23)* **Strength is counted per planet, not for the whole faction**
(`dip.strength_per_planet`). A giant's fleets and walls are spread over all it holds, so a small faction no longer
sees it as hopeless, and it no longer sees every small faction as easy. The human: "Can we just have them calculate
power per planet instead of overall power? The coordinated wars are going to be a pain to support correctly."

*(enclave round: built 2026-12-22)* **Lords are readier to vote for war** (`dip.declare_threshold` 0.3, from 1). With hardly
any lone planets left to pick on, almost every war is between large factions, which is what the human wants more of.

*(proposed, court round)* A planet's steward votes with `vote.steward_share` of its
planet's weight, by the same arithmetic scaled by its own risk tolerance (FAC-18).

*(proposed, ambition round)* **The leader can overrule the vote** either way (FAC-19). A
lord that wanted war, with commanders idle or money piled up, resents a faction that
stays at peace, and resents an overrule more (REL-3).

Border governors have the most at stake both ways: they gain most from a war and are hit
first.

*(proposed)* **Pacing:** with several neighbours each, a faction is at war a little more
than half the time, and a war lasts one to three game months (half an hour to an hour and a half of real time,
WLD-15). CHK-8 holds the simulation to it.

*See:* OPN-1.

### DIP-5 Declarations travel physically `v1` `proposed`

News of a war or a ceasefire reaches each planet by courier (INF-8), like any other fact.
A remote planet can be attacked before it hears war was declared, and a fleet can fight a
battle after a ceasefire it hasn't heard of.

### DIP-6 What war changes `v1`

Between factions at war:

- **trade stops:** faction merchants don't trade with the enemy's planets, merchants in
  transit there turn for home, and osmosis stops (TRD-6, TRD-13);
- **gates are closed** to members of the enemy faction (WLD-12);
- **ships are hostile:** scouts, merchants and fleets of the enemy faction are fair
  targets, and attacking them isn't piracy (PIR-11);
- **invasions are possible** (MIL-9).

### DIP-7 Outside diplomacy `v1`

The **pirate faction** is permanently hostile to everyone outside it (PIR-1). The **Trade
Authority** is never at war with anyone (FAC-13). Neither takes part in war, peace or
ceasefire.

### DIP-8 A giant draws its rivals `v1` `proposed`

*(giant round: built)* The human: "It's an ok ending but not in 5 years, maybe 30+ years. Maybe joint wars would be the
fix, or just factions are slightly more likely to declare wars against larger factions and slightly less against
smaller factions if a much larger one exists… these corrections can be very slight."

- **When one faction is clearly stronger than the next** (`dip.giant_ratio`, 1.1 times), every other faction's lords lean toward war
  with it and away from war with each other, more so the further ahead it is, by up to `dip.w_giant`.
- **It's a reason of its own,** whatever a lord could win, unlike strength and money (DIP-4).
- **The giant leans neither way:** it has no one to fear.
- **No alliances:** its rivals fall on it together because each has the same reason to. Lords of different factions don't
  join each other's armadas; the human: "It's too complex if one declares a ceasefire. And it would look weird to the
  player." Nor do they count each other's strength when they vote.
- **Which faction is the giant** still goes by whole strength, not strength per planet (DIP-4).

*See:* CHK-30b.
