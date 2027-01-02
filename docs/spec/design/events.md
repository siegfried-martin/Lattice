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
So if someone wants to living out their fishing for space dust fantasy where they make money from it to buy better a better collector to fish faster they can".)*

*(2027-01-02, the human's, after playing the first trawl, a line let out and eased in before clumps: "there will be a top down view of the actual ship you are driving so it seems like it's coming to your ship. the ship will be
closer to the right side of the screen. debris will randomly float by on either side and behind the ship. Most of this debris will be black, and some will be gold. when the player holds down the mouse somewhere behind the ship,
a power meter goes up slowly, and letting go shoots out the trawler on a line. as it comes back automatically the bucket will naturally catch whatever it catches. black is worth nothing, and black can fill up the trawler which
has space enough only for a few pieces of debris (very small at first but this is an upgrade at the outfitter). if the trawler comes back with a gold piece of debris some scrap is earned. The scrap will have a natural small
'drift' velocity but otherwise move by according to the speed of the ship. most of space will still be empty, so the player is encouraged to go at full speed just so they can see as many gold pieces of debris as possible."
The assistant's: that the throw goes the way the mouse is and as far as it was held for, that the bucket takes things only on its way back, that there's more gold where the dust is, and every figure. None of it is balanced
yet.)*

**What a game played under way has to be** *(2027-01-02, the human's; it holds for EVT-8 and whatever comes after)*: "a real time timing element and be very low stakes/low stress. the difficulty should partly be based in timing
and partly in complexity that is hard to predict but still deterministic", with Peggle as the model: "a lot of 'ooh' moments when it hits a block you weren't expecting because there's no way you could have predicted it but the
player can tell it's not random so it feels like you are skilled". It "must seem like something that could happen from the actual space ship". And it has to be for something: a game "for no reason" is a novelty that fades.

- **Dust is found, as things under way are** (EVT-1). *(2027-01-02, the human's, having flown through the first of it, which was streaks fixed by the world's number, two or three to an empty sector and drawn on the map:
  "first there are too many, also in my short play test they were near asteroid fields. What I would like instead is for random dust mote fields to exist in empty space similar to events. when flying through them the player
  will see the dust motes in space but not nearly in the concentration you have done, and there will be a higher chance of both gold and black dust motes in these areas. When in one of these areas, the button to bring up the
  trawler glows (not flashes like a warning just makes it a little more obvious)". The assistant's: that a field is put on the player's way and not to one side of it, since nothing shows it from a distance; that it isn't
  on the map or the radar; and every figure.)*
  - **A field** is round, 1.2 to 2.2 km from its middle to its edge, thickest at its middle and thinning to nothing at its edge.
  - **One at a time, put ahead of the player:** its near edge 2.2 to 3.6 km on, its middle no further off their course than about half its width, so that flying on goes through it. It's gone once the player is 5 km beyond
    its edge, and the next is about 6 minutes of the game's clock later (4 of the player's, at the speed the game runs), or half that in a sector with nothing in it. The first is after a minute and a half of flying. None
    for a ship that's standing still.
  - **Only in empty space:** no part of one is within 5 km of a planet, a moon or a station, or within 1.5 km of a cluster of asteroids. Where there's no room for one ahead, there's none until there is.
  - **It's seen** out of the window, as a few gold motes going by: about one in seven of what there was. Not on the map, and not on the radar.
  - **The trawl's button glows** while the player's in one: a steady gold light round it and on its rim, and nothing that moves (CKP-3).
- **The trawl** (CKP-3, F3) is a device every ship has: a bucket thrown out astern on a line. Opened, it's the ship itself from above, its nose to the right and near the right of the glass, and what's drifting by.
  - **What goes by** comes into sight ahead, to one side of the ship or the other, and goes astern at the ship's own speed, but for a small drift of its own (up to 11 m/s, any way). Standing still, nothing new comes. Most of
    it is black and worth nothing. Some is gold, worth 25 to 90 credits of scrap by its size.
  - **How much there is goes by the distance flown,** so a faster ship sees more of it in a minute: a black piece every 220 m and a gold one every 2.5 km out of the dust, and in the thickest dust a black one every 110 m and a
    gold one every 450 m. Most of what's in sight at any time is nothing at all.
  - **The throw.** Holding the mouse down astern of the ship builds it, over 1.8 seconds, on a meter at the stern; letting go makes it, toward where the mouse is then, 110 m at the least and 720 m at the most, and no
    further than is in sight. While it builds, a line shows which way it would go and how far.
  - **The bucket goes out shut, and comes back open and slowly,** straight to the stern: what's in its way then, it takes, the furthest first. So a throw is at where a piece will be by then, not where it is.
    It leaves the ship at 700 m/s and slows as the line pays out, to 280 m/s where the throw ends, so the longest takes about a second and a half; it comes back at 250 m/s. *(2027-01-02, the human's, having played it: it
    "shoots out a little too fast and looks a little too cartoony". It was 950 m/s all the way, and drawn as a thick arc. Now it's drawn as a net: a hoop across its mouth, the mesh narrowing to its tail, two bridles to
    the line, drawn in on its way out and spread open on its way back; and what drifts by is rock with faces, lit from one side.)*
  - **It holds two pieces,** whatever they are, and once it's full it takes no more: two black ones met before the gold one leave the gold where it was.
  - **Home, the gold in it is aboard,** as scrap (MIL-31): it takes no hold, the next port buys it, and it's lost with the ship. The black is thrown away. One throw at a time.
- **Putting it away** brings the bucket in at once with what's in it, and so does landing, or going onto the Lattice or through a gate. Nothing goes by while it's shut: what's there when it's opened again is new. Only in open
  space.
- **A wide trawl** is a part for the trawl's place inside the ship (MIL-39's Inside): 25,000 credits, and its bucket holds four. The place is never empty: with nothing bought it reads Basic trawl.
- `tests/trawl.gd` holds it to this: a field is put ahead and on the player's way, clear of every planet, station and cluster, one at a time, and is gone once it's left behind; nothing goes by a ship that's still, and more gold does in the dust and at speed; a piece goes by at the ship's speed; the bucket takes nothing on its way out, and no more than it holds;
  and over ten minutes in the thickest dust at 90 m/s, a throw aimed at where a gold piece will be brings home about 3,900 credits, one thrown anywhere astern about 950, and a wide trawl about 4,300. `make tour-trawl` flies it.
- *Not built:* dust on the Lattice; sounds. *Replaced, 2027-01-02:* dust as streaks that were part of the world and on the map (`Dust.streaks`); the first trawl, a line that strained with its length and the ship's speed, clumps to ease in before, and a collector that gathered with nobody at it.

### EVT-8 Slipstreams `v1` `rendered`

*(2027-01-02, the human's: "there is a special type of gun that can be shot on a long cooldown where a successful shot speeds up the ship for a time", seen through "a visor that comes with the gun and lets you see some kind of
object that when you hit it in front of you creates a 'slip stream' that speeds up the ship". Then: "The gun lets you hit something that opens up multiple slip streams which just look like small ripples in space. Then as the
pilot you still need to drive through them (they won't all be in a direct line in front of you) which alleviates the boredom of driving because you are driving at a target. It's fine to have this be an escape utility against
pirates … if you don't feel like paying and you have a shuttle right now you are basically a sitting duck, so you have some agency. the button can only be clicked when a certain distance from planets. we don't need to explain
this the player will understand. so to be clear hitting the button puts on the visor and lets you look around with a reticle LIKE a gunner but not in the actual gunner position, so once you make your shot you are still in the
pilot position." And: "The slip stream minigame won't have a UI window, but esc still takes the player out of the game if they want to save their shot.")*

*(2027-01-02, later, the human's, having played the first of it, in which knots stood in fields and one set off the next: "Instead of the grouping mechanic they should phase in and out and you have to find one and click on
it. When activated it enables slip streams further ahead but not in an exact straight line, so you have to steer a little but it will still obviously speed you up on your current path. further upgrades will increase the amount
of slip stream portals that get opened in front of you, at the start it will be 1-3. after firing your shot it should automatically return you to normal pilot mode and exit the game. the ripples themselves also look a little
too cartoony, instead of concentric circles maybe random lines jutting out from the center like a rip in space?" The assistant's: that how many a knot opens is the knot's own and seen on it, that the ones which open more
are there for less of the time, that a miss is a shot all the same, the two better visors, and every figure. None of it is balanced yet.)*

- **Knots** are scattered through open space, one to three to every square of it 1.6 km across, within 220 m of the plane. Nothing shows them but the visor. Where they are depends only on the world's number
  (`Slip.knots`); none is within 1.2 km of a planet, a moon or a station.
- **A knot comes and goes,** each to a beat of its own: every 7 to 13 seconds it fades in over half a second, stays, and fades out, and between times there's nothing of it to see or to hit.
- **A knot opens one rip, two or three:** half of them one, a third two, a sixth three. It's seen on it, as that many lines through its middle. The ones that open more are there for less of the time: 3.6 seconds each time
  for one, 2.4 for two, 1.4 for three.
- **The visor** (CKP-3, F2) goes on where the ship is 1.2 km or more from any planet, moon or station, in open space, at the helm, with a shot to take. Its button in the frame is lit when it would, and nothing says why when it
  wouldn't. With it on, the glass is tinted and the view is from over the ship and closer in; the mouse looks round with a crosshair, as a gunner's does, and the ship flies on as it was. The player is still the pilot: the
  throttle works, and the guns don't fire. Every knot within 4.2 km that's there just now shows, and the one under the crosshair has corners round it.
- **One shot.** The left button takes it, and it's there at once: the knot under the crosshair, if it's there, within 45 m of its middle or 0.8 degrees for one far off. Hit or miss, the next shot is 40 seconds off, and
  **the visor comes off a third of a second later,** by itself, with the player at the helm as they were. (With the button kept down it waits for that to be let go, or the guns would fire.)
- **Esc, or F2 again, takes the visor off** with the shot not taken, and it's kept. It comes off, too, wherever one isn't worn: landing, the Lattice, the turret, the pod, or a window opened.
- **A knot that's hit opens its rips ahead of the ship,** along the way it's going just then. The first is 700 m on, or ten seconds at the ship's top speed if that's further; each of the rest 600 m beyond the last, or eight
  seconds. Each is 130 to 280 m to one side of the ship's way, more often than not the other side from the one before, and up to 60 m over or under it: so none is reached by flying straight on, and all of them by steering a
  little. Where they are goes by the knot and by how many shots there have been, so it can't be told beforehand and isn't chance. Like the visor, rips are for empty space *(the human's, 2027-01-02)*: none opens within 1.2 km of a planet, a moon or a station, or behind a planet or a moon, nor any beyond one that can't. With no room for even
  the first, the shot is kept, and the screen says why. The knot is back after two
  minutes.
- **A rip** is seen without the visor: cracks going out from its middle every which way, each its own length and none of them straight, about 280 m across. It stays two minutes.
- **Flown through, a rip carries the ship faster:** 30% of its speed for each one, up to five, for 22 seconds after the last. The speed comes and goes by a quarter of the ship's top speed a second. A rip is gone once it's
  flown through, which is within 110 m of its middle.
- **A better visor** is a part for the visor's place inside the ship (MIL-39's Inside): a survey visor, 20,000 credits, opens one more rip from any knot (two to four), and a pathfinder visor, 60,000, two more (three to
  five). The place is never empty: with nothing bought it reads Basic visor.
- **It works in a fight,** and is a way out of one. It isn't the afterburner (MIL-35), and the two multiply. Landing, the Lattice and a gate end it.
- **Nothing is explained on screen.** The button is dark when it wouldn't work; the crosshair and the tint say the visor's on.
- `tests/slip.gd` holds it to this: the knots are where they were and clear of every body; each comes and goes to its beat, and the ones that open more are there less; a shot hits a knot only while it's there, and either way
  there's the wait; a hit opens what the knot gives, ahead, each further on and none on the ship's line, the same from the same start, further off for a faster ship, and more with a better visor; each rip flown through
  carries the ship faster, up to the most, once each, and it wears off. `make tour-slip` flies it.
- *Not built:* the player's own fleet being carried with them (it falls behind and catches up); rips on the radar; sounds; anything on the Lattice. *Replaced, 2027-01-02:* knots standing in fields and going round, one that
  had gone off setting off those within reach, a bolt that took time to arrive, a rip of rings where each knot had been, and a visor that stayed on until the field had finished.

*Not yet:* the signal, the race and a ship that asks the way (`docs/planning/TRAVEL.md`); anything on the Lattice. *Put aside, 2027-01-02:* the other games the assistant offered (a chain burst for Lattice fuel, a probe slung round moons, a sorter for scrap, a break shot at rocks): the human took the chain into EVT-8 and left the rest, the probe because "it takes the player minutes to get to a new planet so watching a probe do it in seconds might feel disappointing". *Open, for the human:* every figure, at the balance pass that
ends the round; whether a message should have a day it's wanted by; whether bait should sometimes be somebody with a name.
