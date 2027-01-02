# Several players (NET)

A few friends in one world: who decides what happens, what each player's own game does, and the first thing built, a tournament between players. Who builds which part, and in what
order, is `docs/planning/MULTIPLAYER_BUILD.md`.

Built so far *(2027-01-02)*: the menu (NET-12), and the tournament between players (NET-13) with what it stands on (NET-2, NET-3, NET-9, NET-10). All of it is decided as wanted; NET-14 alone is for later. What's tagged `proposed` is the assistant's and not yet signed off.

### NET-1 A few players share one world

*(2027-01-02)* The human's: "make this game multiplayer for let's say 4 users", and why now: "I have friends asking about pvp."

- It's for people who know each other: about four, who've agreed to play together. Nothing here is proof against a player who wants to cheat (NET-3, NET-10), and it would have to be
  before strangers could play.
- Each player is a character of their own (NET-6), in the one world the simulation runs. They can fly together, apart, or against each other.
- The first thing built is a tournament between players (NET-13), and the rest of the game follows it.

**As built, so far** *(2027-01-02)*. The whole game has a server of its own (`world_server.gd`, what the game is with `--server --world`): the one simulation running, the one
world in flight with nothing drawn (`space_world.decide`), and whoever's joined flying in it. Each who joins is a character (NET-6), by the name they came by, in the ship
that character has, above the planet a game starts from. What's round each of them is there for them (NET-7), `CombatServer` decides what's fought, and what a player's game
asks of the simulation is answered for their character and nobody else's (NET-5: `["sim", ask / act / so, ticket, method, args]`, and what's so of them sent when it changes).
`tests/world.gd` is a server and two players who join it, with no game behind either.

**What a ship is, in the world** (`world_combat.gd`, `world_seen.gd`). In a tournament a ship's team says all there is to say of it. In the world the server says of each
its colour, its fleet, whether it's a pirate, and which players it's after and which it's with, as lists of characters, since that differs by who's looking; and says it again when
it changes. A player's game finds itself in those lists. A siege's towers and batteries are told of as what stays where it is, with no ship to build. A game that's joined the
world decides nothing in the space world: its `update` draws.

**A player's game in it** (`guest.gd`, which `main.gd` has when it's joined a world and not otherwise). It makes the server's map from its number and runs no simulation: what's so of the
player, the day and who holds what are read from what the server sends (`Galaxy.mine`, `Main._book`). They fly their character's ship, see and fight what's about, and when the
ship's lost wait where they were until the server puts them somewhere (`["placed", at]`). Every gate says that it can't be used in a shared world yet.

They dock as they would alone, and it's the port's pages once the server's agreed. The game isn't stopped behind them, so a page is drawn again as prices and stock change, though not oftener
than every second and a half, and at once for what the player's done or is waiting to read. What a server hasn't got yet isn't offered: days going by in port, tournaments, a second ship for a
fleet. Someone who comes back is in port where they last were, and leaves from off its first dock.

**What anyone can see of the world** (`known.gd`). A joined game's own simulation is the world as it began, and the server's has gone on: after its first 540 days some planets have another number
of docks, and a good many another holder. So the server says, to whoever joins and again when it changes, how each planet's defences are and whether it's besieged, who governs it, what it sells,
how rich it is, and which gates have raiders at them: `["known", …]`. `Galaxy` reads that in a shared world, and its own simulation otherwise.

**Into port and out** (NET-3, NET-8). A player's game says when they've docked (`["land", planet]`), and it's taken if their ship's anywhere near that planet's docks and
they aren't besieging it. What was after them lets go, a message they carried there is handed over, the simulation settles what landing settles, and they're out of the
world in flight: `["landed", planet, what was settled, what was brought]`. The clock goes on. What's so of them is still sent when it changes, and what their pages ask is
answered as it is in flight. `["leave"]` puts them back where they put in, in the ship their character has by then: `["placed", at]`. A station is the same with
nothing to settle: `["berth", station]`, and `["landed", -1, {}, [], station]`. Refuelling and answering a lord's orders are on the link's lists (NET-5), so a game that's
joined can do them in port.

Not yet, on the server: the Lattice, a player's own fleet, the channel (NET-11) and so what's found under way, which asks the player things; who's sent what
(everyone's sent everything); and anything kept when the server stops. Letting days go by in port isn't offered with a server (OPN-52).

- *(proposed)* A character waits for whoever went by that name, for as long as the server's up (OPN-50). They come back in port, at the planet it last put in at, and not
  flying. Two who come by one name are two characters.
- *(proposed, until OPN-51's answered)* A player whose ship is lost is flying again in a few seconds, in the same ship, and it costs them nothing.

### NET-2 A server decides, and each player's game draws `rendered`

*(2027-01-02)* The human's: "We need a server that can determine the actions and positions of everything and the client just renders it."

- **The server** is a program that is nobody's game. It runs the simulation (NET-5) and everything that flies: who's near which player, where every other ship goes and what it does,
  what a shot that isn't a player's hits, which rocks break, what's found under way, what's said (NET-11).
- **A player's game, the client,** draws what the server says is there. Its own are the cockpit and the instruments, the map, the radio and the music, the sounds, and the pages in
  port, which ask the server for what they show and for what the player does there (NET-5).
- The one thing a client decides about the world is its own ship (NET-3) and what its own shots hit (NET-10).
- The server can run on one of the players' machines beside their game, or on a machine of its own. Either way every player is a client, that one too.

*Why:* players who are apart each have an area of their own around them, and players who meet share one. With one player's game deciding for everyone, that game's speed and its
leaving would be everyone's; with each game deciding for its own area, two of them would be flying the same fleet when they met (REJ-49).

*See:* ARC-13, which says what the game does with the world near a player. Under this rule that's the server's to do, near every player.

### NET-3 A player flies their own ship `rendered` `proposed`

*(2027-01-02, the assistant's)* A client flies its own ship as it does now and tells the server where it is. The server takes its word.

*Why:* if the server decided where a player's own ship was, everything the player did at the controls would wait for the answer to come back, and hiding that wait (guessing ahead,
then correcting) is the hardest part of a game like this to get right. Among friends nobody gains by lying about where they are. It's the first thing to change if strangers ever play
(NET-1).

### NET-4 One game: playing alone goes through the server too `rendered`

*(2027-01-02)* The human's: "once the server model is built that should run everything otherwise we are maintaining 2 different games."

- Playing alone is a server on the player's own machine with one client. There's no second way for the game to run.
- *(proposed)* A server with one player can stop the clock when that player lands, as now (WLD-15). With more than one it can't (NET-8).
- Until the whole game runs this way, the tournament between players (NET-13) is the only part that does, and the rest is as it is today.

### NET-5 One simulation, on the server `rendered`

*(2027-01-02)* The human's, of every client running a copy of the simulation and only the commands being shared: "Having 4 local copies of the sim seems like an antipattern."

- The simulation runs once, on the server. What flies, which is the server's too (NET-2), goes on reading and writing it directly, as the game does today: who's about, taking a fleet
  over for a fight and handing it back, what was lost (ARC-13).
- A client has no simulation. What it needs of one comes from the server, and it's of three kinds:

  | Kind | For example | How it reaches the client |
  |---|---|---|
  | What the player does | buying and selling, taking a job, changing a ship's parts, hiring, declaring war | Sent to the server, which answers whether it was done, and why not if it wasn't |
  | What a page in port shows | the market, the yard, a job's terms, standing with a faction | Asked for when the page opens, and sent again when it changes |
  | What's shown in flight | the player's character, their job and their orders, the clock, the map and whose each sector is | Sent by the server as it changes; the client keeps the latest |

- *(proposed)* On a client, what stands where the simulation stands today has the same names for the same things, so that a page is written once: what it reads comes from what the
  server last sent, and what it does waits for the server's answer. Playing alone it's the same page, with the server next door (NET-4).

**As built** *(2027-01-02)*: `SimLink` (`scripts/sim_link.gd`), held as `Galaxy.mine`. The pages in port, the map, the status pages and the channel's monitor go through it and no longer through the
simulation. No network is under it yet: that's B7.

- **A method for each thing, named and typed as the simulation's,** so a page reads `Galaxy.mine.market()` and does `await Galaxy.mine.buy(good, qty, most)`. Alone, both are the simulation's own at once.
- **What's read with nothing said but whose it is** (the player, their job, seat, faction, the market, the yard's list, the board: 23 of them) comes from a server together, as it last was. A page that's just
  been opened waits for it (`fresh`) before it draws.
- **What's read of something in particular** (a character, a planet, an area, who's travelling: 9) is asked for and kept, and is empty until it comes. The link says when something has changed (`came`), and a
  page that's open draws itself again.
- **What's done** (35) is sent and waited for, one thing at a time. While one's waiting the page takes no presses, so two quick ones don't buy twice; an answer that comes after the page was shut changes
  nothing; and if the server goes, whatever was waiting comes back as refused.
- **It's the list of what a player's game may ask a server for at all.** Anything not on it is refused there (giving money, loading a save, moving the clock), and so is anything said the wrong way: how many
  things, of what kind, no number that isn't finite. The server's side is `SimLink.serve`, over `call_for` (NET-6).
- **To try a page as a server's player would have it:** `TOUR_ARGS=--far` on a tour answers everything six frames late and through bytes, with the simulation next door after all.
- **A page that's open is drawn again when something it showed has changed, and not for the clock,** which goes on all the time (NET-8); and not while a mouse button's down, since a
  button made again between press and release loses the click. The outfitter's drawn again the same way. While a port's page waits for what's so there, nothing of the last port's is shown.
- **Still the page's word:** what a refit costs is worked out by the page and sent. A server should work it out itself from the parts; until it does, a player's game could name its own price.

*See:* ARC-4, ARC-5. The simulation stays one world on one thread; the only new thing about it is NET-6.

### NET-6 Each player is one more character

CHR-17 holds for every player: each is one character in the simulation, with no rule of its own. Today the world has one such character; it will have one for each player.

- Everything the game asks or tells the simulation about "the player" says which.
- The world is saved with all of them in it, and it's the server's save (CHR-18).
- The human's: players can't hire other players into their own fleet.
- *(open)* What becomes of a player's character while that player is away (OPN-50), and what dying means in a world that can't be loaded again for one player (OPN-51).

### NET-7 One world in flight, with several players in it `rendered` `proposed`

*(2027-01-02, the assistant's)* Today everything that flies is worked out around one ship. On the server it's worked out around each player's, in one world:

- Ships, rocks, stations and everything else appear near any player and go when no player is near. A fleet two players can see is one fleet, flown once.
- What's put ahead of a player in particular (something to find, rocks and portals on their way, pirates who want paying, whoever they've hailed: EVT-1, EVT-7, EVT-8, PIR-25, DLG-8)
  is for that player, and is there for anyone else who's near enough to see it.
- A fight the simulation hands over (ARC-13) is handed to the server once, whichever player is near, and handed back when none is.

**As built, so far.** The space world keeps who's flying in it (`space_world.flyers`, each with the player's character, where they are, how fast and whether they're among
rocks; `Flyers` has the questions asked of the list: who's nearest a place, how far off, whether any is within a distance). A game by itself has one, made each frame from
what main says. What works from the list and no longer from one place:

- the loose rocks (`loose_rocks.gd`): a stray comes by each player who's among rocks and a lot is put ahead of each who's under way (EVT-7), on a count of their own; a rock
  goes when it's far from all of them;
- a planet's guns (`planet_guns.gd`): they look about them when anybody is near enough to see;
- the docks (`docks.gd`): a planet's ships are out, its towers turn and its drones fly for whoever's nearest, and every player's ship has its slot taken and one kept for it
  (`docks.players`);
- slipstreams (`slip.gd`): a lot opens ahead of each player on a wait of their own, a portal carries whoever flies through it, whoever it opened for, and each is carried
  for as long as their own last (`Slip.riders`). One who's stopped flying isn't carried any more.

- the ships that are nobody in particular (`ambient.gd`): each player has who turns up for them (a group's `for`), counted against their own limit, and their own account of
  where they are, when pirates last tried it, the traders they're seeing in, the pirate they're after and the planet they're guarding. A group's flown once, and it's gone
  when nobody's near it;
- the simulation's own fleets (`fleets.gd`): whoever's about any player is here, once, nearest first. A fleet that goes for a player, or comes to help one, is after that one
  or helping that one (its `for`), and breaks off by where that one is. Whether a player can be attacked, the army they're with and the pirate they're hunting are each
  player's own;
- sieges (`sieges.gd`): one's fought here while any player is near, and handed back when none is;
- what's found under way (`events.gd`, EVT-1): each player has their own, ahead of their own way and on their own wait, and the messages they're carrying. It's there for
  anyone who comes by, and it's over when its own player says so or leaves it;
- pirates who'd sooner be paid (`toll.gd`, PIR-25) ask the player they've set on, who alone can answer, and the peace it buys is that player's;
- hailing (`hails.gd`, DLG-8): whoever a player has hailed is talking to that player.

**What's one player's is read through one marker.** `space_world.whose` says which player is being seen to just now: -1 for this game's own, as it is whenever nobody's
said. Ambient's and Fleets' names for what's a player's own (`job`, `convoy`, `area`, `active`, `serving`, ...) read that player's record (`seat()`), so a game by itself runs
the code it always ran, and a server sets the marker as it goes round those flying. What they ask the simulation for one player goes through `Galaxy.ask(who, ...)`, which is
the plain call for this game's own player and `call_for` (NET-6) for another.

**Who's after whom, in a fight** *(2027-01-02)*. In a tournament the sides are two teams. In the whole game a player's ship has a side of its own that says which character they are
(`who`), and a side that's after a player says which (`on`, from `Combat.after_player(by, who)`), besides anyone else it's fighting. On a server (`CombatServer`):

- a ship that's after one player goes for that one and hurts no other, and `quarry_of(side)` and `ship_of(who)` say where they are;
- a player's fire hits whatever it meets but their own ship, as it does in a game by itself. *(proposed)* That's another player's ship too, friend or not, and one's blockers stop the other's missiles;
- whose hit or kill it was, the ship's crew is asked for that player: the marker's set to them while it is, and the side it's given has `player` true;
- `say` and `tell` go to the player being seen to, and to everyone if nobody is. Which player is whose game is `peers`, for the server's script to keep.

What flies says which player, so that a server can: a group of Ambient's is after whoever it turned up for, a fleet whoever it went for or was sent after (`Fleets._for`), and a
battle's or a siege's ships whoever joined the other side (its `by`). A siege's guns and ships find the player who's against them through `quarry_of`, and a pirate that's drawn
off a trader goes for whoever drew it.

- *Whether a player's fighting* (`Ambient.fighting()`, which keeps pirates, finds and the lair off them) is their own groups, the fleets that are after them or with them, and
  a battle or siege between others only if they're the nearest to it. Someone else's fight far off isn't theirs.
- *The side taken in a siege* is remembered for the player who took it, for when they come back.
- *A kill in a battle or a siege* is put to the simulation for the player whose it was, with the side they took there, or none if it was another player who took one.

**Not yet:**

- *A battle or a siege has one side that a player's joined,* and whose that is (`by`). Players on both sides of one needs the simulation to settle it for each of them.
- *What's said to one player still goes to the one channel there is* (`board.hail`, `board.say`): which player hears it is the channel's to say, on a server (NET-11).
- *A group that one player turned up and another fires on* still goes for the first: it's after whoever it's `for`.
- *The player's own fleet* (`wing.gd`) is one player's still. It's Combat's as much as its own: its side, who it hunts and what it's been told to attack.

### NET-8 The clock doesn't stop for one player `rendered`

*(2027-01-02)* The human's: "the game couldn't pause at a dock", and of jobs: "maybe there's a race condition with missions or something because these can be taken by NPCs also."

- With more than one player the clock runs whoever's landed, and WLD-15's stop on landing is for a player alone (NET-4).
- A page in port is looking at a world that moves. A job can go to somebody else, and a price can change, between the page being drawn and the player choosing. There's no race in it:
  the server does what it's asked in the order it's asked (ARC-5), so whoever asks second is told it's gone, and the page shows what's so now.
- *(open)* Standing by, which lets days go by (WLD-15), with several players: OPN-52.

### NET-9 What's sent `rendered` `proposed`

*(2027-01-02, the assistant's, from the human's: "Otherwise it's just position and velocity data of maybe a few dozen ships")*

- **Ships:** where each one near a player is, how it's turned and how fast it's going, several times a second. A client draws them a moment behind, so that they move smoothly between
  one report and the next.
- **Shots:** that one was fired, by whom, with what and which way. Each client flies it from there. What it hit is the server's to say, or the shooter's for a player's own (NET-10).
  A missile is sent as a ship is.
- **Rocks:** a cluster's are made from the world's seed on every machine, and only which have broken is sent. A piece of one, or a stray, is sent as a ship is.
- **What's only seen:** flashes, sparks, dust and sound are made by each client from what it's told has happened.
- How many rocks a machine can draw at once is a question apart from this, and the human expects to lower it anyway: "I thought this was going to be necessary anyways."

**As built, for a fight** *(2027-01-02)*. Places are in the world's own coordinates, and times are the server's clock in the game's seconds. Who a thing is, is the server's number for it.

| What | From | How often | What's in it |
|---|---|---|---|
| **Where everything is** (`Wire.state`) | server to all | 20 a second, and one that's lost isn't sent again | For each ship: its number, share of hull left, place, way it points, speed each way, and if they apply where its turret points and where its laser ends. About 30 to 50 bytes. For each missile: number, place, way, speed |
| **A player's own** (`Wire.report`) | client to server | 30 a second, the same | The same of their ship, and of the missiles they have out |
| **Shots** (`Wire.shots`) | server to all; a player's from their client, and passed on | each step they're fired in, not sent again | For each round: the number of the ship that fired it (-1 if it was no ship), from where, how fast each way, how long it lasts, its harm. Every client flies it from there and it stops on what it meets, which is only to be seen |
| **What's happened** | server to all, or to one | as it happens, and always gets there, in order | `ship` (one's in the fight: its number, hull and parts, name, team, which player's, place, hull left, whether it's out of a bay, and anything more a server has to say of it: nothing, in a tournament; said again for a ship that's there already, it's how it's to be taken from now on), `gone` (and whether destroyed), `missile`, `missile_end`, `blocker` (these two with the number of the ship whose it is, and where each piece of a blocker goes), `set_off`, `ram`; to one player `hurt` (how much, and what's left), `slowed`, `shoved`; to one or to all `message` and `news` (words to show); and `ready`, `go`, `over` |
| **What a player did** | client to server | as it happens, and always gets there | `hit` (whose ship, with what, how much, which way), `hurt` (they ran into something), `launched`, `missile_end`, `shot_down`, `threw`, `set_off`, `bay` |

- **On the server a player's ship is one more in `Combat.ships`,** marked with whose it is (`peer`) and moved by what their client says. So the computer's ships find it, fire at it and are hit by it through the
  same code as each other. `Combat._player` isn't used there.
- **On a client** the player's own ship is what it always was, and everyone else's are in `Combat.ships`, put where the server had them a tenth of a second ago. So sensors, sights, radar and sounds don't know the
  difference.
- **Hull is the server's figure**, for a player's ship too.
- **Whose side a shot's on** is that of the ship that fired it, as that client has the ship, and stays so once the ship's gone.
- A missile or a blocker is numbered by whoever let it go: the player's place times 4096, and a count. 0 is the server's place.
- **Who's asked:** `Net.decides()` (a server, or a game by itself) and `Net.draws()` (a player's game, or one by itself); `Net.server()` and `Net.client()` for what's only one's. `Combat.draws` is the same for what's
  made to be looked at: on a server everything's worked out and no node's built to show it.
- The server steps 60 times a second of real time, and a client takes the server's game speed on joining. Both have to be the same version: what's sent (`Net.VERSION`) and the simulation's figures are compared, and
  one that differs is turned away.
- **Not sent yet:** rocks that break. The ring is put where there are none.

### NET-10 A player's own shots hit what that player saw `rendered`

*(2027-01-02)* Every player sees the others a moment late (NET-9). A shot judged against where its target really was by then would miss what looked like a certain hit. So the shooter's
client flies its own shots against what it shows and says what they hit, and the server checks only that it could be so: the weapon, its reach and how often it fires. The human's:
"favor the shooter is the simpler and people understand for casual games it's fine".

- *As built:* a hit is taken if the two are on different sides, near enough for that weapon with some room to spare, and not more than a third over what the ship's guns or laser could have done in the last few
  seconds. A missile has to be there, or have just gone off there. One that fails isn't done, and nobody's told.
- The cost is to whoever's hit: now and then just after they thought they were clear.
- Ships the computer flies are the server's throughout, what their shots hit too.

### NET-11 What's said is said once, and heard by whoever's near `rendered`

*(2027-01-02)* The human's: "the characters would get messages from whatever ships are in their bubble. This seems the cleanest to me".

- The server runs the channel (DLG-5). A line is said once, by a ship, and every player in earshot of that ship gets it. Players flying together hear the same talk, and players apart
  don't.
- What's addressed to one player (a hail answered, pirates who want paying, a call for help) is asked of that player alone: the answers are theirs, and so is what's said over their
  view. *(proposed)* Others in earshot hear it as talk.
- *(proposed)* A line that depends on who the player is (DLG-3) is judged for one player in earshot, the one it's addressed to.
- *(proposed)* Players are ships in each other's earshot, so what one says on the channel the others near them hear, and those far off don't.

**As built** (`channel.gd`, `board.gd`, `world_server.gd`; `tests/channel.gd`). The server has a board for each player (DLG-5 as it is, run where they're flying), kept while
the server's up, so nobody's told a thing twice for having been away. What's said on one is said on every other whose player is in earshot of whoever said it: somebody on that
player's channel too, or for a voice that's no ship and for the player themselves, a player within the channel's range of the first. It's said once: a board that overhears
something counts it as told and heard, holds its own talk back while the other's goes on, and drops the same thing if it was about to say it. What a player says, the others
hear under their name. Who's waiting on a player is said to that player alone.

- What a joined game is sent: `["said", who, colour, text, kind, rich, link, by]` for each line it hears, `["asks", {asks, wants, left, talking, hailing}]` when who's waiting on
  them changes, and `["pin", planet, sector, words]` for a place somebody named. It sends `["say", n]` to answer. Its own board runs no talk: it shows what it's sent.
- Hailing (DLG-8): `["hail", ship, {attacked, dry, room, quote}]`. Whether they're under attack and what their tank would take is their game's to say (NET-3); who answers,
  what's asked for it and what's paid is the server's. `["refused", "hail", why]` if nobody does, and `["fuelled", amount]` when fuel's put aboard. A ship's said to be
  somebody to hail or not with the rest of what it is (NET-1).
- Pirates who'd sooner be paid (PIR-25) ask whoever they're after, on that player's board, and are answered the same way.
- A player isn't somebody the channel speaks for: their character is left out of who's about.
- Not yet: what's found under way (EVT-1), which needs the player's ship's state as it goes and not only when they hail; the Lattice; a name on the channel picking out its
  ship in a joined game; what's been told kept when the server stops. A board reads no news of planets changing hands on a server (it's the map's, which a server hasn't).
- *(proposed)* A line that depends on who the player is is judged for the player on whose board it's said, which is whoever's talk it was first: the others hear it as said.

### NET-12 A menu to start from `rendered`

*(2027-01-02)* The human's: "we would need a main menu for the game to actually let players join and start."

- The game opens on a menu: a new world, the saved one (CHR-18), and with other players a shared world (NET-1) or a tournament (NET-13), each to hold or to join.
- *(proposed)* Holding one starts a server on that player's machine and joins it. Joining asks for the address of whoever's holding it. That's enough at home, or across the internet
  with a port opened; anything easier is OPN-54.
- It says what each choice is and no more (the rule for the whole game: no how-to instructions on screen).
- *(built 2027-01-02)* A new world and the saved one. The world is made once it's chosen, so one that isn't wanted isn't.
- *(built 2027-01-02)* A tournament, to hold or to join. The name a player goes by and the address they last joined are kept. Whoever started the server holds the tournament, whoever gets
  to it first, and if they leave it's the next player's. The server stops once everyone's gone. It listens on port 24650 (UDP), which is the one to open for players across the internet.
- *(built 2027-01-02)* A shared world, the same way. The first one held on a computer is made first, which takes a minute or so, and is kept for next time as it began: nothing that
  happened in it is, yet. Joining goes straight into it, and whichever page an address is typed on, what's there is what's joined.

### NET-13 A tournament between players `rendered`

*(2027-01-02)* The human's, of where to start: "a tournament mode using the existing tournament rules but letting multiple players join. This is a good limited initial test of
multiplayer. Then we build out the full game." It's the first thing built, and it's player against player from the start: "Players can choose which team to join in the setup ui".

**Setting it up.** One screen that everyone who's joined sees the same, the human's: "each player gets a drop down for the ship they play as and the host can add NPC ships to either
team and select their ships as well with the same drop down. I think this will be easiest to start with and then we can add rules or mechanics later if needed".

- Two teams. Each player chooses theirs, and their ship.
- Whoever's holding it adds ships for the computer to fly to either team, chooses each one's ship, and starts the fight.
- Nothing makes the teams even: that's for whoever's holding it. *(proposed)* Each team's combat power is shown under it, so that it can be seen.
- *(proposed)* The ships to choose from are all thirty (MIL-30, MIL-34), each as it comes from the yard.

**The fight** is CHR-23's, in its ring:

- The teams start in line, apart, and fight until one has nobody left.
- A ship outside the ring has a short while to come back, counted for each player by themselves.
- A player whose ship is lost watches the rest. Nobody comes back during a fight.
- *(proposed)* One fight, then back to the screen with the teams and ships as they were, to go again or change them.

**What isn't CHR-23's:** no draw of even teams, no three rounds, no ship by experience, and nothing won but the fight. There's no simulation under it: nobody in it is a character.

**It's built the way the whole game will run** (NET-2): a server runs the fight and each client draws it, even though a ring could be done with less. *Why:* it's the test of that, and
a tournament in the full game (CHR-23) can then run on the same thing.

*(built 2027-01-02)* As above. Up to eight players, and twelve ships of the computer's. A ship's combat power is beside its name in the list. A player who joins while a fight's on waits
for it to end. A player who leaves one is out of it, and it goes on without them.

### NET-14 Two players in one ship `later`

*(2027-01-02)* The human's: "it might also be neat for a ship that has a turret to have coop where one player pilots and the other one is the gunner."

Wanted, and not first. It needs what nothing else here does, the human's: "Other than restricting the ships a player can have to ships with turrets, there's complex logic for joining
and dropping a game." With a character for each player (NET-6) it's one player going aboard another's ship and leaving it again, and what becomes of their own ship meanwhile.

*See:* MIL-39, the program that works the turret when nobody does: a second player would be in its place.
