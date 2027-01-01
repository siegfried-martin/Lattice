# Something to do on the way (draft for review)

*2027-01-01. A planning draft: nothing here is a rule yet. What's marked "the human's" is quoted or taken from what they said; the rest
is the dialogue session's proposal, for the human to change. Rule IDs are given when a part is settled and goes into `docs/spec/`.*

## The problem

The human's: "when travelling between sectors there is too much downtime for the player. The travel distance is right, they just need
something to keep them engaged." The Lattice is all right: "just driving along the lattice gives that space trucker feel." Open space
isn't: "point your ship at the target, max the speed, and play on your phone for 3 minutes or until you hear a distress beacon."

The radio (SND-6) and the channel (DLG-5) are a start. Three more kinds of thing are wanted:

1. **Hailing** other ships. "This is needed anyways as a mechanic."
2. **Events** that happen to the player alone, "particularly in empty sectors".
3. **Things to do at the controls** that pay: "they can't just be for no reason or interest will fade."

## What all of it should keep to *(proposed)*

- **It pays into something that's already in the game:** credits, scrap (MIL-31), Lattice fuel, a weapon's condition, what's on the map
  (WLD-29), who knows the player. Nothing is a game for its own sake.
- **It can be left alone.** Nothing but pirates makes the player act. A hail that isn't answered lapses, as one does now.
- **It can be put down at once.** The ship holds its course while something is open (CKP-2), and an alarm closes it.
- **It lives in the cockpit.** Each thing to do is a device on the dash with a face that says, at a glance, whether it's worth opening
  now (CKP-3). That fills the open segments.
- **A device could be something bought** *(open, C0)*. What's inside a ship now has places of its own in a loadout (MIL-39,
  `Fittings.INSIDE`), and the implementation session says a trawl, a bench or a scope put there would get its row at the outfitter,
  its price and its stock for nothing. Then a new ship has an empty dash, and fitting it out is something to work towards.
- **Nothing on screen says how** (the rule against how-to text). Each has to be learnable by trying it.
- **What's invented changes nothing** (MSN-6, ARC-6). The ships and wrecks of an event are the player's only, drawn from the place and
  the day. Money an event pays is named and measured (MSN-5).
- **Open space first.** The Lattice gets hailing, for ships going the same way, and nothing else yet.
- **Built a piece at a time, each working before the next, and balanced at the end,** as the culture round was.

## A. Hailing

The human's: "When hailing another ship you should have options to greet them, ask them about their current goal, ask for assistance
if you are under attack or are out of lattice fuel and stranded, or another way to bribe pirates."

*Adds to DLG-5; a new rule in `dialogue.md`; uses PIR-25 as it is.*

What's there already: anyone can make the player an offer with answers on 1 to 4 (`Board.hail`, which the pirates' toll uses); a ship
answered or clicked on the channel is looked for and becomes the target; what a ship would say of itself is known (`BoardFacts.of_ship`:
what it is, whose, what it carries, where it's bound).

*(proposed)*

- **How:** with a ship targeted and in earshot, **L** hails it (free in flight; the map uses it only while it's open). So does a **Hail** button on its card in the chat, beside where
  **Show on map** is for a place. The target's panel names the key only while it would work.
- **They answer, and the player's choices are on 1 to 4,** only those that would do something now:
  - **Greet them.** A line back, by who they are and their culture, which is one more place for a culture's own words to be heard (DLG-7).
  - **Ask where they're bound and why.** A true answer from a trader or a patrol (where to, with what, what they saw on the way), a
    guarded one from someone with reason, nothing from a pirate. A place they name can be clicked, as anywhere in the chat.
  - **Ask for help,** offered only when the player is under attack or out of Lattice fuel:
    - *Under attack:* a patrol comes at once (`Ambient._go_for` does this already, on its own clock). An armed ship with no duty here
      comes for a price, or for nothing if the player has standing with its faction. A trader won't, but calls it in, which brings
      the patrol sooner, and says where the nearest port is.
    - *Out of fuel:* a ship with a Lattice drive sells enough to reach the nearest station, dearer than a port would.
  - **Offer pirates money,** when it's a pirate: the toll (PIR-25), asked for by the player. Once a fight, at any point in it.
- **What they say is written as trees** (DLG-2), so it has variants and voices like the rest of the channel.
- **On the Lattice** only ships going the same way can be hailed, as only they are heard.

*(open)*

- **A1. Do the simulation's own characters help in a fight?** A patrol that's nobody in particular can be sent at once. A named
  character's ship is flown by the simulation's clock, and taking it off that for the player's sake is a bigger change (ARC-13). The
  proposal is that in the first version they answer, and call it in, but keep their course.
- **A2. Does a greeting do anything?** With one of the simulation's characters it could count a little toward what they think of the
  player (REL-3), and toward how widely the player is known (REL-7). The proposal is that it doesn't, in the first version.
- **A3. More to ask, later:** news and prices (the channel tips these already), trading ship to ship (see B, the peddler).

## B. Events in open space

The human's four: a **derelict** "that could be salvaged or be a trap and pirates come after you"; a **distress call** "from another
ship being attacked by a pirate that offers to reward you"; "a **stranded ship** that needs lattice fuel"; and "a ship asking you to
do a **mission** like send a message or escort them for the rest of their journey."

*A new rule in `missions.md` or a file of its own. Uses TRD-15, PIR-20, MIL-31, MSN-18.*

What's there already: a trader with pirates on it turns up now and then and calls on the channel, and the player can help (PIR-20);
escorting traders, as a job taken in port (TRD-15); carrying a message, as a job taken in port (MSN-18); scrap from wrecks (MIL-31).

*(proposed)* **How an event goes:** something is noticed (a hail, or something on sensors off the player's course), the player chooses,
it plays out, it pays. One at a time. None in a fight, near a planet, or in a tournament. More of them where nobody lives.

| Event | Noticed as | The choice | What it pays | What's new to build |
|---|---|---|---|---|
| Derelict *(the human's)* | a still contact off the course | go to it and take what's there | scrap, now and then a part or cargo; sometimes pirates were waiting | a wreck in open space; the ambush |
| Distress *(the human's)* | a call on the channel | go and fight | what they promised, and their faction's thanks | the promise and the payment; the rest is built |
| Stranded ship *(the human's)* | a hail | give them fuel from the tank | credits, more than the fuel's worth | giving fuel |
| A message *(the human's)* | a hail from a ship going the other way | carry it to where the player is bound anyway | a fee on landing there | the offer in flight; the job is built |
| Fly with me *(the human's)* | a hail from a trader going the same way | keep by them until they turn off | a fee when they do, more if they were set upon | the offer in flight; the escort is built |
| A signal | a faint contact a long way off the course | go and see | one of: a cache, the wrecks of a real battle (the simulation's), a hop lane's mouth, pirates' ground. The sectors round it go on the map | the signal; what's found |
| The race | a hail from a courier going the same way | a wager on who's at the gate first | the stake | the wager and the finish |
| The peddler | a hail from a trader | buy or sell ship to ship | a better price than the port's, sometimes for goods with a story | a deal in flight |
| Asks the way | a hail from a ship that's lost | tell them, if the place is on the player's map | a small fee; nothing if the player doesn't know | the question, answered from the map |
| A pod | a beacon | pick it up and land it somewhere | a reward there; now and then it's somebody with a name | a pod adrift |
| Dropped cargo | a line of contacts | follow it | the cargo, and at the end whoever dropped it, running, or whoever made them | the trail |

The last six are the dialogue session's. Its pick to build after the human's five: **the signal** (it's the one that ties to
discovering the map), **the race** (it makes the flying itself the game), and **asks the way** (cheap, and pays for having explored).

*(open)*

- **B1. Do events come to the player, or does the player find them?** The proposal is both: ships that want something hail, and
  things that just lie there (a derelict, a signal, a trail) have to be found. See the scope, under C.
- **B2. How often.** A starting figure to build to: about one in two or three minutes of open space, more in empty sectors. Tuned at
  the end.
- **B3. Can the player tell a trap?** The proposal is yes, if they look: a derelict that's bait shows something a careful look finds.
  A trap nobody could have seen is only bad luck.
- **B4. Do the pirates make the player an offer too?** A band that spares the player (PIR-9) could offer a share in a job. That's a
  road into piracy, and a bigger question than this round.

## C. Things to do at the controls

The human's: "some games will have an arcade in them to play some small mini game, and it might be a fun novelty but it sorta feels
like wasted effort." Two ideas of theirs, each with a use, and not yet a shape.

### C1. Gathering particles for scrap

The human's: "a game where the user collects space particles that turn into scrap they can sell at the next port... something kind of
like some kind of fishing mini game maybe."

*Adds to MIL-31 and CKP-3.*

*(proposed)* **The trawl.**

- **Dust is part of the world.** Each sector has more or less of it, in streaks, and most where nobody lives. Where it's thick it can
  be seen out of the window, and it's on the map once the sector is. So an empty sector is worth crossing, and a streak is worth a
  detour.
- **The device's face** shows how thick it is here: a needle. That's all the telling it needs.
- **Opened,** it's the ship from the side, towing a collector on a line.
  - Let the line out and the collector gathers faster, and the line strains more. Going faster does both too.
  - Clumps can be seen coming. A big one on a long line breaks it, and what was gathered is lost. Ease in before it, let out after.
  - What's gathered is worth more the longer it's been out without being brought in. Bringing it in banks it.
- **So it's fishing's three things:** a line under strain, a moment to time, and the greed to stay out a little longer. And the
  ship's speed is a real choice: slower is safer and later.
- **It pays scrap,** as an asteroid does (MIL-31): aboard without taking hold space, sold at the next landing at that market's price,
  lost with the ship.

*(open)* **C1a.** Scrap, or a raw material of its own that takes hold space (PRD-13)? Scrap is the human's word and is built.
**C1b.** Whether a full collector should draw pirates.

### C2. Keeping weapons in trim

The human's: "your weapons can go from -10% to +10% damage. you can get them serviced at a port for a small fee to bring them back to
0, this would replace the current daily maintenance cost for the player. But if you are good at the game... you can actually over
repair your equipment to get it up to +10% efficiency." And: "I have no idea what this game would look like. Maybe it's like a
target practice game with a turret and you are calibrating the guns? Or maybe a cleaning game."

*Changes SYS-21 for the player only; adds to MIL-33 or MIL-37, and to CKP-3. The implementation session, on where it would sit: a
condition for each weapon goes beside the part in the loadout, which the simulation keeps only as text and a worth. So wear and the
bench stay on the Godot side, and all the simulation needs is SYS-21 for the player and the port's fee.*

*(proposed)*

- **Each weapon fitted has a condition,** from -10 to +10, which is that many per cent on its damage. It goes down with firing and
  slowly with days. Above 0 it goes down faster.
- **A port sets it to 0** for a fee by the weapon's worth. The player stops paying the daily running cost (SYS-21); everyone else
  pays as before.
- **The bench, a device, can take it above 0.** Two shapes for it:
  - **Zeroing** *(the pick for guns)*. The bench throws out a target ahead and shows the gun's own sight. A group of three is fired
    and lands off the mark, by how far out the gun is. Two wheels, across and up, bring the next group in. A worn mount has play in
    it: a wheel moves the other a little, and a correction overshoots. The target drifts off, so there's time for only so many
    groups. How close and how tight the last group is sets the condition: on the mark and inside the ring is +10.
  - **Tuning** *(the pick for lasers, or for everything if one game is enough)*. A scope shows the weapon's signal against a steady
    one as a figure. Two knobs. Out of tune the figure tumbles; in tune it's a still ring. It drifts while it's worked on. The shape
    of the figure says which knob is out, so nothing needs saying.
  - Cleaning is the weakest of the three: nothing in it reads as skill.
- **Skill going up with practice** is the human's for later, and fits either: steadier wheels, slower drift.

*(open)* **C0.** Are the devices on every ship, or bought at the outfitter (MIL-39)? Bought is the proposal, with the cheapest ship
having none. **C2a.** One condition for the ship or one a weapon? One a weapon gives a reason to open the bench again. **C2b.** Does
it wear by firing, by days, or both? **C2c.** Zeroing, tuning, or both.

### C3. Two more, the dialogue session's

- **The scope.** A long-range scanner. Its face shows faint returns ahead; opened, the player works a bearing and a range to turn
  "something, north-east, a long way off" into what it is: a derelict, a streak of dust, a ship that's stranded, three ships lying
  still. It's how the things in B that don't hail are found, how a trap is told (B3), and it could put sectors on the map from
  farther off (WLD-29). Of everything here it does the most to make an empty sector somewhere to look round in.
- **Patching the hull** after a fight, at the same bench, for scrap. It gives the stretch after a fight something to do, and scrap a
  second use.

Left out on purpose: cards or dice with a passing ship. It has the right feel, but it's the arcade cabinet the human doesn't want
unless the stake and the company matter more than they would in a first version.

## A trip, with all of it *(to aim at, not a rule)*

Three minutes across an empty sector. The scope shows two returns. One is a streak of dust a little off the course: the player
turns for it, slows, and trawls for a minute. A trader going the same way hails and wants company as far as the gate; the player
takes it, and touches up the guns while they fly together. The other return, looked at again nearer, is a hull lying still, with
something small beside it that a derelict wouldn't have.

## Who builds what *(proposed, for the human to decide)*

*The implementation session has read this and says the split reads right from its side of the code. Neither session builds any of
it until the human hands it out.*

By whole feature, so each has one owner, and whatever needs the simulation or its binding goes through the implementation session.

| Part | Who | Needs from the other |
|---|---|---|
| A. Hailing | dialogue session | a way to pay another ship (binding) |
| B. Events: the frame, and the human's five | dialogue session | a wreck in open space; money named for events (MSN-5) |
| B. The signal, and what's found | implementation session | it's part of discovering the map (WLD-29) |
| C1. Dust in the world and on the map | implementation session | |
| C1. The trawl (the device) | dialogue session | where the dust is |
| C2. SYS-21 for the player, and the port's fee | implementation session | |
| C2. Condition and wear, beside each part in the loadout | implementation session | |
| C2. The bench (the device) | either | the condition to read and set |
| C3. The scope | dialogue session | what's out there, from B and C1 |

## Order *(proposed)*

1. **Hailing.** The events need ships that talk to the player, both ways.
2. **The frame for events, and the three cheapest:** distress with a reward, the stranded ship, fly with me.
3. **The derelict and the message.**
4. **Weapon condition and the bench,** alongside 1 to 3, since it's the other session's and touches nothing of theirs.
5. **Dust and the trawl.**
6. **The scope,** then the signal, the race and asks the way.
7. **Balance,** with everything in.
