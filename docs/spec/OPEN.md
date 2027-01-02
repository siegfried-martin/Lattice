# Open questions (OPN)

Everything undecided, with the rules it blocks and how it gets resolved: **design** (a
planning round or a review), **tuning** (Phase A decides), or **play** (only playing can
tell). When one is settled, write the answer into the rule, delete the entry here
(leaving its number retired), and log it in `DECISIONS.md`.

The planning agent should start a round from the **design** entries.

## Design

| ID | Question | Blocks | Working default |
|---|---|---|---|
| OPN-1 | What triggers a war declaration? | DIP-4, SYS-12 | Weighted vote by tree height, from idle commanders, rich targets, believed strength, peace prosperity; against current wars and losses; scaled by risk |
| OPN-2 | Ceasefire tribute: how much, how long, who receives it | DIP-2 | To the winner's root, scaled by how badly the war went, ~3 months |
| OPN-5 | How many culture regions and starting factions at v1 scale, and the initial tree shapes | GEN-1, GEN-8, FAC-2 | 5 regions and 6 factions built (enclave round), to be judged in play; seats grown outward over the Lattice |
| OPN-6 | How the Lattice network is generated | GEN-4 | One big loop, with dead ends and smaller loops off it, and no sharp angles where roads meet |
| OPN-7 | Does tribute cascade? | FAC-6, SYS-11 | Yes (EXP-12 tests it) |
| OPN-8 | How capture drops prosperity and how it recovers | FAC-10, SYS-13 | Capture cuts happiness, stocks and a little population; recovery through ordinary economics and patronage |
| OPN-10 | Does governing skill exist? | FAC-9 | No: reputation and opinion choose governors |
| OPN-11 | How reputation is computed | REL-7 | Grows with missions completed and fleet power |
| OPN-12 | Generation details: which starter hulls, which path a new character takes, where it appears | CHR-6, SYS-18 | Armed or unarmed first-tier hull at random, at a populous lawful planet |
| OPN-13 | The player's fleet power formula | CHR-12 | — |
| OPN-16 | Escort pay timing and whether refusing a call to arms costs opinion | REL-9, REL-10 | Paid at trip end; refusal is a bad deed. *(proposed, war and fealty round)* The call to arms is now a loan request (MIL-3), and refusing it is the bad deed |
| OPN-17 | When an invasion launches and how its target is picked | MIL-9, SYS-13 | A budget option on believed value × chance of winning |
| OPN-21 | Does Lattice access need neutral or positive Authority standing? | WLD-12 | Neutral |
| OPN-22 | Do junction gates have only the Authority's key? | WLD-12 | Yes |
| OPN-24 | Escort ratio, leash distance, and whether an independent's escort job has a standing gate | TRD-8, TRD-11 | No gate |
| OPN-25 | How the player finds intercept targets and what they start with | TRD-17 | *(proposed, roles round)* Spy tracking missions (MSN-11) are one source |
| OPN-26 | The size of the area manifested around the player, and the handoff | ARC-13 | As built: fleets within 6 km, at most 60 ships |
| OPN-28 | Do lawful ships get Mk tiers? How does weight affect a ship (speed, acceleration, turn rate, fitting budget)? | MIL-16, ECO-12 | The twelve ships are the human's since 2026-12-26 (MIL-30), with their weapons and stats in `COMBAT.md`; this question stays open |
| OPN-29 | An information market: player-only, NPC too, or never | INF-15 | Deferred |
| OPN-30 | Do planets need trade deals or loans? | ECO-9 | Only if the simulation shows the need |
| OPN-31 | Do neutral planets sell armies passage? | WLD-13 | — |
| OPN-34 | Does war between the largest factions need special treatment? | DIP-1 | No; it happens when the simulation produces it |
| OPN-47 | A blockaded planet keeps its even grant (ECO-1), which REJ-16 rejected for population money. Does a blockade still bite enough through lost imports, exports and tax, or should a siege stop the grant? | ECO-1, MIL-10 | The grant is paid; a blockade bites through trade. *(Production round)* And through labour: cut off, a planet makes its own food badly and its luxuries and growth stop (PRD-7) |
| OPN-45 | Spies and pirates overlap: a faction's spy running contraband for a pirate planet would taint its own record | MSN-11, PIR-9 | Runs under a faction contract don't move the pirate relation |
| OPN-44 | Does the ship modify stealth, and by how much? | INF-14, CHR-3 | Yes, a small modifier for a covert hull |
| OPN-43 | How the player's start reaches the Lattice Drive, by both the merchant and the warrior paths | CHR-17, TRD-18, OPN-12, OPN-21 | *(2026-12-26)* *(2026-12-27)* The first shuttle hasn't one. A merchant's cheapest way to it is a lattice shuttle, a warrior's a scout (MIL-30) |
| OPN-41 | Should the war vote and invasions weigh what a war will cost in bounties (MIL-18)? | DIP-4, SYS-12, SYS-13 | Not yet: first see whether bounties draining the root bring factions to peace on their own (CHK-8) |
| OPN-39 | Should a governor's budget read net income (receipts less what it pays merchants for imports) rather than gross receipts? A big importer's budget now overstates what it can afford | SYS-5 | *(proposed, round 4: built)* Yes for the budget and tribute, less the cost of making goods too; gross stays for war, capture value, credit and rebellion (SYS-5). Needs sign-off |
| OPN-37 | What happens to a failing root with vassals: nothing, its vassals break away, or it turns pirate and frees them? | ECO-13 | Nothing (it stays as it is) |
| OPN-36 | How the player hires crew (gunners for the summoner playstyle) and what crew quality means, now academy worlds are dropped | VISION playstyles | — |
| OPN-35 | World content: how much ship and weapon variety, and what gives each culture an identity players get excited about; *(round 3)* the eight luxuries' names, placeholders for now | WLD-17, PRD-1 | A creative discussion of its own |
| OPN-48 | Lobbying: can a lord spend something to sway a conquest vote? | FAC-18 | No: opinion earned through deeds is the only lever. Later, with player politics |
| OPN-49 | When does the player build whole ships from parts, and what of a ship comes from its sections? | MIL-29, MIL-38, OPN-28 | *(2026-12-31)* Half answered: the player chooses what goes on a ship's mounts (MIL-37). The builder is planned in MIL-38, for later |
| OPN-50 | What becomes of a player's character while that player is away from a world others are playing in | NET-6 | It waits where it landed: no running costs, no job running out, nothing taken from it |
| OPN-51 | What dying means in a world shared with others, where one player can't load the save again (CHR-18) | NET-6, CHR-18 | That player alone is put back as they were when they last left port; the world isn't |
| OPN-52 | Standing by, which lets days go by for a player in port (WLD-15), with several players | NET-8, WLD-15 | Not with more than one player in the world |
| OPN-53 | What one player knows that another doesn't: sectors discovered (WLD-29), names learned by hearing (DLG-7) | NET-6, NET-11 | Each player's own |
| OPN-54 | Joining a game across the internet without opening a port | NET-12 | An address to begin with; a relay service later |

## Tuning

| ID | Question | Blocks |
|---|---|---|
| OPN-3 | Siege length and static defence strength | MIL-10, SYS-13 |
| OPN-9 | Deed sizes and how fast opinion fades | REL-3, SYS-10 |
| OPN-14 | Pod details: upgrade tiers, how hard a winner can hunt one, the out-of-range death chance | CHR-15 |
| OPN-18 | The spread rule's form, and how pressure grows on a negative treasury | ECO-8, SYS-5 |
| OPN-19 | Dues tier amounts against the advantage of holding a gate | ECO-10 |
| OPN-23 | Calibrating auto-resolved combat against rendered combat | MIL-13 (`later`) |
| OPN-32 | Danger throttling of osmosis and its floor | TRD-14 (`later`) |
| OPN-33 | Does contraband move by osmosis? | TRD-13 |
| OPN-46 | The fitness weights for each post, and the capture bonus on that scale | CHR-20, SYS-22 |

## Play

| ID | Question | Blocks |
|---|---|---|
| OPN-20 | How big the real map gets beyond v1 | WLD-3 |
| OPN-27 | Does local opinion (distributed standing) confuse players? | REL-6 |
