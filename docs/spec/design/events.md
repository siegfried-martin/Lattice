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

### EVT-7 Rocks on the way `v1` `rendered`

*(2027-01-02, the human's, having played the trawl and the visor that were EVT-7 and EVT-8 until then: "OK I was wrong about this approach. Unfortunate but sometimes you have to learn through trying. The mini games feel
unnatural and forced. But we can preserve some of the principles because we already have elements of the game that do what we need. I think if there are periodic small sized space rocks (so the player can shoot for scrap) and
speed ups (without have to use some other mode to access them) it will be the easiest … both the small asteroids and mini portals should spawn fairly close to your current direction of travel so they don't force the player to
veer off course. The events are still more distance and that's fine." And of rocks anywhere: "we need the space rocks to not have the current smallest size and the smallest size should be one size up that gets destroyed to
produce scrap". The assistant's: every figure. None of it is balanced yet.)*

**What's done under way is done with the ship itself** *(the human's, above; it holds for EVT-8 and whatever comes after)*: flying it and firing its guns, in the view the player already has. Nothing under way opens a
window, puts the player in another mode or needs a device of its own. What's kept of what a game played under way had to be *(2027-01-02, earlier, the human's)*: "very low stakes/low stress", something that "could happen
from the actual space ship", and for something: a game "for no reason" is a novelty that fades.

- **Now and then there are a few small rocks ahead,** out in empty space: one to three of them, the first after thirty seconds under way and then every 50 to 110 seconds of the game's clock (which runs at one and a half
  times real time), for as long as the ship's moving. None while it stands still, none in a tournament, and none among the asteroids, which have their own.
- **They're near the way the ship is going and not in it:** the first twelve seconds ahead at the ship's speed, or 1.5 km if that's further, the rest up to a few hundred metres beyond it, and each 60 to 170 m off the ship's
  line, to any side. So each is a few degrees off the nose: a shot without turning off course, and nothing to run into by flying straight on. They hardly move, 2.5 m/s at the most.
- **Only in empty space:** none is put within 1.5 km of a planet, a moon or a station, or within 800 m of a cluster of asteroids.
- **Each is small enough to go to dust,** 5.5 to 7.5 m, so a few rounds break it and there's scrap in it for the player, as there is in any rock that small (MIL-31): about 50 credits' worth, sold at the next landing.
- **No rock is smaller than 4.5 m,** anywhere: not a piece of a broken one, nor one in a cluster. A rock of 7.5 m or under doesn't come to pieces: it's gone, and it's those the player's fire finds scrap in. *(Was: nothing
  under 3.5 m came to pieces, and pieces could be a third of that.)*
- They're `LooseRocks`' (`ahead()`, tuning in `LooseRocks.AHEAD`), as strays and pieces are, and gone once they're 4.5 km behind. They aren't on the radar or the map.
- `tests/rocks.gd` holds it to this: a lot is one to three rocks, ahead, each within its distance of the ship's way and under 8 degrees off its course; each goes to dust under a cannon with no pieces, with scrap for the
  player and none for anyone else; none is put near a planet or a cluster; none comes to a ship standing still or in a tournament, the first comes after the wait and the next after another; and no piece of a rock, and no
  rock in any cluster, is under the least size.
- *Not built:* sounds of their own (a rock's breaking is heard as any is); rocks on the Lattice. *Replaced, 2027-01-02:* dust and the trawl. Dust was fields of motes met under way, and before that streaks that were part of
  the world and on the map; the trawl was a device every ship had (F3), a bucket thrown astern on a line from a view of the ship from above, for the gold pieces drifting by, with a wide trawl at the outfitter. The human
  designed the trawl, played it, and dropped it with the words above. `dust.gd`, `trawl.gd`, the wide trawl and the trawl's place inside a ship are gone.

### EVT-8 Slipstreams `v1` `rendered`

*(2027-01-02, the human's, with the words under EVT-7: "speed ups (without have to use some other mode to access them)", "mini portals" that "spawn fairly close to your current direction of travel"; and of how they look, the
rips of cracks that were there before: "I also thing the lighting doesn't quite work, maybe we could use the same texture that we use for the lattice portals but instead of having a rectangle around it just an morphing
circular shape to show that it's "while lattice energy" or something" (read here as wild Lattice energy). Kept from the human's earlier words for it: "not in an exact straight line, so you have to steer a little but it will still obviously speed you up on
your current path", and that there are one to three. The assistant's: every figure. None of it is balanced yet.)*

- **Now and then wild Lattice energy breaks through ahead of the ship,** out in empty space: a lot of one to three small portals, the first forty seconds after the ship's under way and then 60 to 120 seconds of the game's
  clock after the last lot was gone. Half the lots are of one, a third of two, a sixth of three. None while the ship stands still. Nothing's done to get them.
- **They're ahead, along the way the ship is going just then.** The first is 900 m on, or twelve seconds at the ship's speed if that's further; each of the rest is 600 m beyond the last, or seven seconds. Each is 70 to
  150 m to one side of the ship's line, more often the other side from the one before, and up to 40 m over or under it. That's further off than a portal is wide, so none is flown through by flying straight on, and never
  more than 10 degrees off the ship's course, so each takes a little steering and none takes the ship off its way.
- **Only in empty space:** none opens within 1.2 km of a planet, a moon or a station, or behind one; with something in the way there are fewer, or none, and the ship is asked again ten seconds on.
- **A portal** is the swirl of the Lattice's own gates, in the green of the gates onto it, in a round shape 120 m across whose edge won't keep still; it has no frame and no line round it, and is seen through. It stays
  two minutes, or until it's 400 m behind the ship.
- **A ship that flies within 60 m of a portal's middle is carried faster:** three tenths of its speed for each, up to three, for 22 seconds after the last. The portal is gone, and there's a flash of its colour. The speed
  comes and goes over a second or so, and the speed meter reads over 100%. Landing, the Lattice and a gate end it.
- It works in a fight, so a slow ship has a way to run, if there's a lot ahead just then.
- **Nothing is explained on screen.**
- `slip.gd` keeps what's open and what's carrying the ship, and shows the portals; Main gives the ship its speed (`SpaceFlight.stream`). Tuning in `Slip.T`.
- `tests/slip.gd` holds it to this: a lot opens as many as it should, ahead, each further on, each off the ship's way by more than a portal's width and under 10 degrees off its course, further on for a faster ship; none
  near a planet or behind one; none for a ship standing still; the first after the wait, one lot at a time, and the next after another wait; one flown past is gone; each flown through carries the ship faster, once, up to
  the most, and it wears off.
- *Not built:* the player's own fleet being carried with them (it falls behind and catches up); portals on the radar; sounds; anything on the Lattice. *Replaced, 2027-01-02:* the visor (F2): knots scattered through space
  that came and went, seen only through it, one shot on a forty-second wait at one of them to open rips ahead, and better visors at the outfitter that opened more. Before that, knots in fields where one set off the next.
  The human played both and dropped the shot with the words under EVT-7. The visor, its parts and its place inside a ship are gone.

*Not yet:* the signal, the race and a ship that asks the way (`docs/planning/TRAVEL.md`); anything on the Lattice. *Put aside, 2027-01-02:* games played under way in a window or a mode of their own, all of them: the trawl and the visor, which were built and played (EVT-7, EVT-8), and the others the assistant offered (a chain burst for Lattice fuel, a probe slung round moons, a sorter for scrap, a break shot at rocks). *Open, for the human:* every figure, at the balance pass that
ends the round; whether a message should have a day it's wanted by; whether bait should sometimes be somebody with a name.
