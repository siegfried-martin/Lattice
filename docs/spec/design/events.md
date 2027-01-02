# Things found under way (EVT)

What turns up in open space to give the player something to do between one place and the next: something to go and look at, or somebody
who wants something of them.

### EVT-1 Something turns up `v1` `rendered`

*(2027-01-01)* The human's: open space between sectors is "point your ship at the target, max the speed, and play on your phone for 3 minutes". So: "player only events,
particularly in empty sectors. this could be a derelict ship that could be salvaged or be a trap and pirates come after you. It could be a procedurally generated distress call
from another ship being attacked by a pirate that offers to reward you or a stranded ship that needs lattice fuel. it could be a ship asking you to do a mission like send a message
or escort them for the rest of their journey." And how they're met: "found. but it will show on radar so it should be easy to find for the player as long as they are in range."

- **Now and then, in open space, something is put ahead of the player:** a little beyond their sensors and off their course to one side, so that it comes onto the radar as they
  fly on. About every two and a half minutes, and twice as often in a sector with nothing in it.
- **One at a time,** and none while there's a fight, within 6 km of a planet, in a pod, in a tournament or while someone's waiting on the player's answer.
- **It shows.** Its ship is a contact like any other, in gold, with a ring round it on the radar.
- **It can be left alone.** Nothing here makes the player act. Flown past, it's gone after a minute and a half out of sight.
- **A ship that wants something calls** when the player is within 2.2 km, on the channel, and the answer is on 1 to 4. What it says is a tree (`dialogue/events.json`, `"kind":
  "hail"`, `"on": "event.…"`). Let pass, it can be hailed (DLG-8) and asks again.
- **It's the player's only, and changes nothing it isn't seen to** (MSN-6). Its ships are nobody in particular (TRD-15), there while the player can see them. Nobody else meets
  one, and the simulation doesn't know it happened, but for the money.
- **What it pays is free money** (MSN-5): nobody the simulation knows is paying. It's named here, every figure in `Events.T`, and counted with the other free money
  (`ledger.free_money`, through `stage::earn`). Scrap is scrap (MIL-31), and fuel given is out of the player's tank.

The assistant's: every figure, how it's placed, that it's gold on the radar, and that a ship calls rather than waits to be hailed.

### EVT-2 A derelict `v1` `rendered`

The human's: "player finds abandoned ship and gets scrap for going to it, then they have a choice to open a lockbox that will give them credits but might be trapped."

- A ship adrift, with no power and no answer. **Reaching it pays scrap,** 200 to 600 credits' worth (MIL-31), and risks nothing.
- **Then there's a lockbox,** which is asked about on the channel: open it, or leave it. Let pass, it's asked again by hailing the wreck while the player is by it.
- **Opened, it holds 300 to 1,200 credits, or it's bait** (35%): pirates, as strong as they come here, 1.4 km off and coming. They don't ask to be paid.
- So the risk is a choice the player sees, not something hidden in the wreck.

### EVT-3 A call for help, with a reward `v1` `rendered`

- A trader, with pirates on it once the player is within 3.6 km (PIR-20, as any trader set upon). It calls, and **promises 300 to 900 credits** to whoever drives them off.
- **Paid when the pirates are gone and the player had a hand in it** (one of them fell to the player), with the thanks a trader's planet gives anyway (REL-3, TRD-16).
- Saying "I'm coming" is a promise and no more. Nothing is paid for saying it, and nothing's lost by not going.
- If the pirates are paid off by the trader, or it dies, or somebody else sees to them, there's no reward.

### EVT-4 A stranded ship `v1` `rendered`

- A ship with a Lattice Drive and a dry tank, adrift. It calls, and **offers six times what the fuel would cost at the nearest port, 200 credits at the least,** for a fifth of
  the player's tank.
- The player can only agree if they have a drive and that much fuel. Given, it's out of their tank, the money's theirs, and the ship gets under way.

### EVT-5 Fly with me `v1` `rendered`

- A trader going the player's way, a little ahead. It calls, and **offers 45 credits a kilometre for company for the next 9 km** on its heading, paid when it turns off.
- The player keeps within 1.5 km. Farther than that for 25 seconds, and they've left it behind: nothing's paid.
- **Pirates may come on the way** (40%). Then the fee is doubled, and the distance waits while there's a fight. If the trader's lost, nothing's paid.
- It isn't the escort job taken in port (TRD-15), which goes all the way to a planet and pays on landing there: this one is met by chance and over in a minute or two.

### EVT-6 A message `v1` `rendered`

- A courier going the other way. It calls, and asks the player to **carry a message to the port they're making for:** where their job takes them, or a place they've marked, or
  whatever planet is dead ahead. There's none of these to meet if the player isn't making for anywhere.
- **The port pays 150 to 400 credits when they land there.** It keeps with the game (CHR-18), and there's no day it has to be in by.
- It isn't the Authority's message job (MSN-18), which is taken in port and has an errand's terms.

### EVT-7 Dust, and the trawl `v1` `rendered`

*(2027-01-01, the human's: "a game where the user collects space particles that turn into scrap they can sell at the next port … something kind of like some kind of fishing mini game maybe", and it's scrap and not a cargo of
its own: "if we don't do scrap then we will need to support having multiple types of cargo. let's just do scrap for now". The trawl is "on every ship as the basic version, more advanced versions can be bought at the outfitter.
So if someone wants to living out their fishing for space dust fantasy where they make money from it to buy better a better collector to fish faster they can". Where the dust is, how the trawl works and every figure are the
assistant's, and none of it is balanced yet.)*

- **Dust is part of the world.** It lies in streaks, 4 to 11 km long and about a kilometre and a half across, thickest along the middle. A sector where nobody lives has two or three; one with a planet in it has one or none,
  and thinner. Where they are depends only on the world's number, so they're where they were last time (`Dust.streaks`).
- **It's seen.** Out of the window, as gold motes going by, thicker as the dust is. On the map, each streak of a sector that's been discovered (WLD-29), and a word for the sector: a little dust, dust, thick dust.
- **The trawl** (CKP-3, F3) is a device every ship has: a collector towed on a line. Its face has a needle for the dust here, and with the line out, what's in the collector and how the line's bearing. Opened, it's the ship
  from the side, with a button to let the line out and one to bring it in (the wheel does both).
  - **More line gathers faster,** and strains more. **More speed** does both too: standing still gathers nothing. The thickest dust at top speed with all the line out is 4 credits of scrap a second.
  - **What's gathered comes in faster the longer the collector's been out,** up to twice as fast after a minute.
  - **Clumps** come now and then, and are seen coming for three and a half seconds, red if they're too big for the line as it is. One that's too big parts the line: what was in the collector is lost, and a new line takes
    eight seconds to rig. Caught, a clump is worth up to 60 credits, and more on more line. Ease in before it, let out after.
  - **A full collector weighs on the line:** past 400 credits aboard, all the line at top speed is more than it bears.
  - **Bringing the collector all the way in** puts what's in it aboard, as scrap (MIL-31): it takes no hold, the next port buys it, and it's lost with the ship.
- **It works with nobody at it.** Put away with the line out, it gathers. With more than about half the line out it parts at the first big clump; with less than 45% out nothing can part it, even at top speed with a full collector (the most a line bears is 2.2 times how much of it is out), so a short line left alone is safe and slow. Landing, or going onto the Lattice or through a gate, brings the collector in and what's in it aboard. Only in open
  space, and not in a lent ship.
- **A wide trawl** is a part for the trawl's place inside the ship (MIL-39's Inside): 25,000 credits, gathers twice as fast on the same line. The place is never empty: with nothing bought it reads Basic trawl.
- `tests/trawl.gd` holds it to this: nothing for nothing; more line, more speed and thicker dust each gather more; someone who eases in before each clump and banks now and then brings home about 4,000 credits in ten minutes of
  the thickest dust, and someone who lets it all out and leaves it brings home nothing. `make tour-trawl` flies it.
- *Not built:* dust on the Lattice; a full collector drawing pirates; sounds.
- *Open, for the balance pass:* a line left at 45% for ten minutes of the thickest dust at top speed brings home about 3,800 credits with nobody at it, against about 4,000 worked with care, and more than the careful way with a wide trawl (7,570 to 7,180). Measured on `Trawl.Run` alone; in the game the ship also has to be kept in the streak.

*Not yet:* the signal, the race and a ship that asks the way (`docs/planning/TRAVEL.md`); anything on the Lattice. *Open, for the human:* every figure, at the balance pass that
ends the round; whether a message should have a day it's wanted by; whether bait should sometimes be somebody with a name.
