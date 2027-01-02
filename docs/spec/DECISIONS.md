# Decisions

A dated log of every change to the spec, newest first, and the ideas that were rejected so
they aren't reintroduced. One line per decision; the rule holds the detail.

## Log

### 2027-01-02 · Into port in a shared world

- **NET-1, NET-8, built:** dock at a planet or a station in a world with others in it, trade, take jobs, refuel, change ships and leave, with the clock running all the while.
- The assistant's: a port's page is drawn again for changed prices every second and a half at most, so that it doesn't flicker; whoever's in port keeps the slot they're in; the server tells everyone what
  anyone could see of each planet, as the copy a joined game has is the world on its first day; a second ship isn't for sale there until a fleet can fly.

### 2027-01-02 · A world shared with other players, on the menu

- **NET-1, NET-12, the first of it that can be played:** hold a world or join one by its address, and fly and fight in it as a character of your own. Docking, the Lattice, a player's own fleet and the
  channel aren't in it yet, and the game says so where they'd be.
- The assistant's: whoever starts one waits while it's made, up to five minutes, and going back stops it; a player's game with nothing to decide reads what's so from the server alone, so nothing shown
  comes from its own copy of the simulation but the map.

### 2027-01-02 · The tournament between players, on the menu

- **NET-12, NET-13 built:** hold one or join one by its address; one screen for the teams and ships, which everyone sees; a fight; and back to the screen as it was, with who won.
- The assistant's: whoever started the server holds it even if somebody else gets there first, and it passes to the next player if they leave; at most eight players and twelve ships of the computer's; port 24650.

### 2027-01-02 · A fight between players, over the network

- **NET-2, NET-3, NET-9, NET-10, the first of it built:** a server with no window runs a fight, and the players' games fly their own ships and draw the rest. What's sent is written down under NET-9. It isn't on the
  menu until there's a screen to set it up on (NET-13).
- The assistant's: a player's ship on the server is one more of the ships there and not a case of its own, so the computer's treat players as they treat each other; others are seen a tenth of a second late; the
  server runs at its own game speed and everyone who joins takes it; a game of another version is turned away.

### 2027-01-02 · The game opens on a menu

- **NET-12, the first of it built:** a new world, or the saved one. The tournament between players joins them once it can be fought. The assistant's: a game started on a particular world (`make resume`, `make run SEED=5`) goes straight to
  it, and no world is made until one's chosen, so that the game can make whichever is wanted, the server's too (NET-9), in place of another.

### 2027-01-02 · Several players: a server decides, and a tournament between players comes first

A new file, `design/multiplayer.md` (NET-1 to NET-14). Nothing's built; who builds which part is `docs/planning/MULTIPLAYER_BUILD.md`.

- **NET-1:** the human's: "make this game multiplayer for let's say 4 users", and why now: "I have friends asking about pvp." For people who know each other; nothing in it is proof against cheating.
- **NET-2, a server decides and each player's game draws:** the human's: "We need a server that can determine the actions and positions of everything and the client just renders it." A program that's nobody's game runs the
  simulation and everything that flies. The assistant had offered less, and each was turned down: REJ-48, REJ-49.
- **NET-3** *(proposed, the assistant's)*: a player's own game flies their ship and the server takes its word, so that nothing at the controls waits for an answer.
- **NET-4, one game:** the human's: "once the server model is built that should run everything otherwise we are maintaining 2 different games." Playing alone is a server with one player.
- **NET-5, one simulation, on the server:** the human's: "Having 4 local copies of the sim seems like an antipattern." A client asks the server for what its pages and instruments show, and for what the player does.
- **NET-6:** CHR-17 for each player: one character each. The human's: players can't hire other players into their fleet.
- **NET-7** *(proposed, the assistant's)*: what flies is worked out around every player, in one world; a fleet two players can see is flown once.
- **NET-7, who's flying** *(2027-01-02, the assistant's)*: the space world keeps a list of who's flying in it, one for a game by itself, and what's decided there is decided from the list: the loose rocks, a planet's guns, the docks and slipstreams so far. A rock, a planet's ships and its guns are there while any player is near, and each player has their own count to the next rocks their own slot in dock, and their own slipstream: a portal carries whoever flies through it, whoever it opened for.
- **NET-7, what's each player's own in flight** *(2027-01-02, the assistant's)*: the ambient ships, the simulation's fleets and sieges are here for whoever's flying near, once. What was kept about "the player" (their job, who's after them, the army they're with, when pirates last tried it) is kept for each, and read through one marker on the space world that says which player is being seen to, so a game by itself runs the code it always ran. Left for later, and written under NET-7: who a ship goes for (Combat's), and players on both sides of one battle or siege (the simulation's).
- **NET-7, who's after whom in a fight** *(2027-01-02, the assistant's)*: a side in a fight can be after one player in particular and leave the others alone, and a hit or a kill is the doing of the player whose it was. *(proposed)* A player's fire hits any ship it meets, as it always has, and that's another player's too, friend or not.
- **NET-7, what's put ahead of one player** *(2027-01-02, the assistant's)*: what's found under way, pirates who want paying and whoever's been hailed are each player's own, kept and read the same way as the rest. A find is ahead of one player and there for anyone who comes by; the pirates' price is asked of the player they set on, and the peace is theirs.
- **NET-7, whose fight it is** *(2027-01-02, the assistant's, from the review of #98)*: a player's fighting when their own groups are, when a fleet's after them or with them, or when they're the nearest to a battle or siege between others; another player's fight far off doesn't keep pirates off them. The side taken in a siege is remembered per player, and a kill is put to the simulation with the side its own player took. What flies says which player it's after (`on`), for the server's Combat to find them.
- **NET-1, the whole game's server** *(2027-01-02, the assistant's)*: a second thing the game can be with `--server`, beside a tournament's: `--world` runs the simulation and the world in flight for whoever joins, each a character by the name they came by. It's built from the server's side first, with a test that joins two players who have no game behind them, so that what's decided can be checked before anything draws it. Losing a ship costs nothing and a character waits for its name until the human's said what those should be (OPN-50, OPN-51).
- **NET-1, what a ship is and putting in** *(2027-01-02, the assistant's)*: on the whole game's server a ship is said with which players it's after and which it's with, as lists, and each player's game finds itself there, so one word of a ship serves everyone. Docking is the player's game's to say (NET-3), taken if the ship's near that planet's docks; landed, a player is out of the world in flight and the clock goes on (NET-8). Somebody who comes back by their name is in port where their character last put in.
- **NET-11, the channel on a server** *(2027-01-02, the assistant's)*: a board for each player and not one for the world, since the channel is what's in earshot of one ship (DLG-5) and most of its state is what that player has been told. "Said once" is kept by passing a line to every other board in earshot of whoever said it, which then counts it as told. One board for each knot of players flying together would have said it once by construction, but players come together and part all the time, and what each has heard would have had to be split and joined with them.
- **NET-8, WLD-15:** the human's: "the game couldn't pause at a dock". With more than one player the clock runs whoever's landed. A job that's gone by the time it's asked for is refused, in the order the server was asked.
- **NET-9** *(proposed, the assistant's)*: ships sent several times a second, shots as the fact that one was fired, a cluster's rocks made from the seed on each machine and only the broken ones sent, what's only seen made
  by each client.
- **NET-10, favour the shooter:** a player's own shots hit what that player saw, and the server checks only that it could be so. The human's: "favor the shooter is the simpler and people understand for casual games it's
  fine".
- **NET-11, DLG-5:** the human's: "the characters would get messages from whatever ships are in their bubble. This seems the cleanest to me". A line is said once by the server and heard by every player in earshot.
- **NET-12:** the human's: "we would need a main menu for the game to actually let players join and start."
- **NET-13, a tournament between players, first:** the human's: "a tournament mode using the existing tournament rules but letting multiple players join. This is a good limited initial test of multiplayer. Then we build
  out the full game." Player against player from the start: "Players can choose which team to join in the setup ui", and "each player gets a drop down for the ship they play as and the host can add NPC ships to either team
  and select their ships as well with the same drop down". CHR-23's ring and its fight; not its draw, its three rounds, its ship by experience or its prize. The assistant's *(proposed)*: all thirty ships to choose from,
  each team's combat power shown, one fight and back to the screen.
- **NET-14** `later`: two players in one ship, the human's idea. Not first, the human's: "Other than restricting the ships a player can have to ships with turrets, there's complex logic for joining and dropping a game."
- **Open:** OPN-50 to OPN-54.
- **NET-6, MOD-16, the first of it built:** the world keeps a list of players where it kept one character's id and that player's things loose among its own fields. Nothing else changes: everything that meant "the
  player" means the first in the list, and each such place is marked to be told which. Two worlds run for two years each with nobody playing come out the same as before, event for event. The save's layout changes
  (version 91), so a game saved before it can't be opened.
- **NET-5, a player's own side of the simulation:** the pages in port, the map, the status pages and the channel's monitor read and do everything through `Galaxy.mine` (`SimLink`), which has the simulation's own names
  for things. Alone it's the simulation next door. What a page does is waited for (`await`), which alone takes no time. The same script is the list of what a player's game may ask a server for, and how. Chosen over
  calls by name as text (`ask("market")`): a misspelt one is found when the script's read, and the page looks as it did. Not under it yet: a network (B7), `main.gd`'s own calls, the channel (B6).
- **NET-6, peace with a player on the other side:** a player can't press peace on a faction another player leads unless that player's orders would take it; the page says "Their leader won't have it".
- **NET-6, the binding says which player:** a method of the binding that's a player's is for the first player unless it's called through `call_for(player, method, args)`, which makes it for the one named while it
  runs. So the game by itself is unchanged and never says who, and a server says who each time. Chosen over giving each of some hundred and twenty methods a last argument: there's one place that can get it wrong
  in place of a hundred and twenty, and what a client asks for arrives as a method's name and its arguments anyway (B2, B7). `add_player(planet)` is one more player and `players()` the list; `join` is still the
  first player's, or a new character for whoever it's called for.
- **NET-6, the simulation says which player:** every function of the simulation that's a player's takes the player it's for (161 of them, 125 that the game or a test calls), in place of meaning the first. Joining adds a
  player, and starting over is a call of its own. Where the simulation itself counted "the player" (with an army and on its pay day, for a share of a prize, in a faction's vote on a war or on who gets a planet, on a hunt
  that's over), it counts every player who's there. Two players in one world trade, are paid and are kept track of apart, in a test. The binding still speaks for the first player alone. Not yet: a battle or a siege with
  players on both sides, where a kill is only paid to the player whose side was reported.
- **Who builds it:** the human's: the implementation agent "work on the tournament while you work on multiplayer for the general game". Split by layer: the network and the tournament to the implementation agent, and to
  the dialogue agent what the full game needs that isn't the network.

### 2027-01-02 · No games in a window: rocks and portals on the way, and a call said over the view

- **EVT-7 and EVT-8 replaced:** the human's, having played the trawl and the visor: "I was wrong about this approach … The mini games feel unnatural and forced", and instead "periodic small sized space rocks (so the
  player can shoot for scrap) and speed ups (without have to use some other mode to access them)", both "fairly close to your current direction of travel so they don't force the player to veer off course". So the trawl,
  the dust, the visor, its knots and its shot are gone, with their three parts at the outfitter and their two places inside a ship (MIL-39), their keys (F2, F3) and their buttons up the right of the frame. EVT-7 is now a
  few small rocks put ahead of the ship now and then, near its way, each small enough to go to dust for its scrap. EVT-8 is portals that open ahead by themselves, each a little to one side, and carry the ship faster as
  before. The rule that stands over both: what's done under way is done with the ship itself. The assistant's: every figure.
- **EVT-8, how a portal looks:** the human's: "the same texture that we use for the lattice portals but instead of having a rectangle around it just an morphing circular shape". The gates' swirl in the green of the gates
  onto the Lattice, round, with an edge that moves and no line round it. The rips of cracks are gone.
- **EVT-7, MIL-31, how small a rock is:** the human's: "we need the space rocks to not have the current smallest size and the smallest size should be one size up that gets destroyed to produce scrap". No rock is under
  4.5 m, in a cluster or a piece of one, and one of 7.5 m or under goes to dust with scrap for the player; it was 3.5 m, with pieces down to a third of that. A cluster's small rocks are bigger for it.
- **DLG-5:** the human's: the chat is hard to notice in the corner, so "when there is chat that requests a response from the player the chat can be shown at the top of the screen similar to incoming missile but not in
  red". Whoever's waiting on the player in particular is said over the view, with the answers (`Board.wants`, `Hud.ask`).
- **CKP-1:** the human's: the speed and the pitch "stacked on top of each other not side by side". `Cockpit.glow` is gone with the trawl; the buttons up the side of the frame are kept and unused.
- *Rejected, so it isn't brought back:* a game played under way in a window, a mode or a device of its own. Two were built to the human's own designs and played, and both felt "unnatural and forced".

### 2027-01-02 · A fighter with you on its tail comes about

- **MIL-30, the human's:** chased by someone who didn't slow down, a fighter had "insane maneuvering": it swerved, tried to come round, found them too near and swerved again. "I think they should just slow down to turn and face the
  player and then run past the player once they are facing so they can start the jousting." So it does, whoever's behind it. The assistant's: it does so from 600 m, and gives up if the two end up going round each other.

### 2027-01-02 · Smaxians fast, and weaker in a fight

- **MIL-34:** the human's: Smaxians are "faster but weaker in combat because they don't have very much range, so they use their superior speed to make up for their lack of range", and piglets "a little faster". All seven do 1.15
  times the speed of the Authority's they stand for, in the simulation too, and have 0.85 of the combat power where nobody sees the fight. The assistant's: the figures, and that they keep the hulls they were given the day before.
- **GEN-10:** a world made ready with other figures isn't used, those the config file leaves at their defaults included. Only the file itself was looked at, so the waiting worlds would have kept the old speeds.
- A world already begun keeps the speeds it began with.

### 2027-01-02 · Dust is found under way, not part of the world

- **EVT-7:** the human's, having flown through it: "first there are too many, also in my short play test they were near asteroid fields"; fields of dust "in empty space similar to events", with motes "not nearly in the
  concentration you have done", more gold and black debris in them, and the trawl's button glowing there, "not flashes like a warning". So one field at a time is put ahead of the player, well clear of planets, stations and
  asteroids, and is gone once it's left behind. The assistant's: that it's on the player's way, since nothing shows it from a distance; that it's off the map and the radar; and every figure.
- **WLD-29, the map:** no dust on it. The streaks fixed by the world's number are gone, and the sector's word for them.
- **CKP-3:** a button up the side of the frame can glow while there's a reason to press it (`Cockpit.glow`): the trawl's does, in dust.

### 2027-01-02 · Slipstreams only in empty space

- **EVT-8:** the human's: rips, "just like the gun to fire it", "should only happen in empty space". None opens within 1.2 km of a planet, a moon or a station, which is the visor's own distance. The assistant's: with no room for
  even one, the shot is kept and the screen says why.

### 2027-01-02 · Slipstreams again, and the trawl's net

- **EVT-8, the shot replaced:** the human's, having played it: no more fields where one knot sets off the next; knots "phase in and out and you have to find one and click on it"; a hit "enables slip streams further ahead but
  not in an exact straight line, so you have to steer a little but it will still obviously speed you up on your current path"; one to three of them, and more with upgrades; the visor off by itself after the shot; and a rip
  that looks like "random lines jutting out from the center" and not rings. The assistant's: a knot's number is its own and seen on it, the ones that open more are there for less of the time, a miss is a shot all the same,
  the shot arrives at once, and every figure.
- **MIL-39, EVT-8:** the visor's place is a fourth thing inside a ship, never empty. A survey visor (20,000) opens one more rip and a pathfinder visor (60,000) two more. Up to five rips carry a ship now, where it was four.
- **EVT-7:** the human's: the bucket "shoots out a little too fast and looks a little too cartoony". It leaves at 700 m/s and slows to 280, where it was 950 all the way, and is drawn as a net on its bridles; what drifts by is
  drawn as rock with faces.

### 2027-01-02 · The trawl again, slipstreams, and no more bench

- **What a game played under way has to be** (with EVT-7): the human's, after playing the first two: a timing element in real time, "very low stakes/low stress", difficulty "partly based in timing and partly in complexity that is
  hard to predict but still deterministic" (Peggle), something that "could happen from the actual space ship", and for a reason.
- **EVT-7, the trawl replaced:** the human's design: the ship from above, black and gold pieces drifting by at its speed, the mouse held astern to build a throw, and a bucket that takes what it meets on its way back and holds
  only a few. The assistant's: the throw goes the way the mouse is, the bucket is shut on its way out, gold is commoner in the dust, and every figure. The wide trawl now holds four pieces to the basic one's two. The first trawl
  (line, strain, clumps) is gone, and with it the short line that earned with nobody at it.
- **EVT-8 (new), slipstreams:** the human's: a visor and one shot on a long wait, at something that "opens up multiple slip streams which just look like small ripples in space", which the pilot then steers through for speed;
  usable against pirates; only well away from planets, with nothing explained; from the pilot's seat, with Esc keeping the shot. The assistant's: knots in fields that go round, one setting off the next within reach (the chain
  offered as a game of its own, taken into this one), and every figure: 40 s between shots, 30% a ripple up to four, 22 s.
- **MIL-40 dropped:** the human's: "I really don't like being punished for using my weapon", both bench games thrown out, and a weapon bonus "not a requirement". Nothing wears; the bench, the precision bench and the port's
  service are gone. Kept: the ship the player flies costs nothing by the day. `Refit.wear` and `port::service_weapons` stay in the simulation, unused, until it's settled whether a bonus comes back: no change to the save.
- **CKP-1, CKP-2, CKP-3:** the human's: speed and pitch both up the left of the frame, and the games up the right as buttons with a symbol; an X at the top right of every device's window. The visor is a button and no device.
- **Put aside:** a target gallery with a gun going up and down (the human's own, withdrawn: not something that happens from the ship); of the assistant's, a probe slung round moons, a sorter for scrap and a break shot at rocks.

### 2027-01-02 · Planets shoot at pirates

- **MIL-25:** the human's: "planetary defenses should shoot at pirates if the planet is not aligned with pirates", named pirates "should know to stay a little distant", and unnamed ones "will run into the defenses chasing whoever they
  are after". The assistant's: that it's the towers, with the guns they have in a siege and no missiles; that a named pirate waits 25 seconds outside and then goes; that one who isn't fighting passes for a trader, so smugglers
  can still land; and that nobody shoots back. It's on screen only: no simulation change.

### 2027-01-02 · New games start sooner

- **GEN-10:** the human's: "slowly create background seeds while the game is running to a maximum storage of 3", on a thread that leaves the game its time. It was one, made at full speed, and every new build threw it away. The
  assistant's: a quarter of one core; that a half-made one is kept and gone on with; and that a new build keeps those that are ready, so a world's history may be from before the last change to the rules, though it goes on by the new ones.
- **Speed:** a world takes about 28% less time to make, and comes out the same to the last bit: a yard's sources are found once for several prices, ways round shut gates are kept (`Derived::detours`), and the game's library is built
  as the runner is, with O3 and link-time optimisation.
- **Put aside:** starting a world with its money already where 540 days take it, and a shorter history. The totals come nearly right in 180 days, but who's rich doesn't: of the twenty planets with the highest incomes on day 540, about
  nine are among the first twenty at the start, and fourteen by day 180.

### 2027-01-01 · Dust, and the trawl

- **EVT-7 (new):** the human's: something to gather under way that's scrap at the next port, "something kind of like some kind of fishing mini game", on every ship in a basic version with a better one to buy. The assistant's:
  that dust lies in streaks, mostly where nobody lives, fixed by the world's number; that it's seen out of the window and on the map; the trawl as a line under strain, clumps to time and the greed to stay out; F3; every figure;
  and the wide trawl (25,000, twice as fast).
- **MIL-31:** what the trawl brings aboard is scrap, through `port::salvage` as an asteroid's is. No simulation change and no new save field: where the dust is comes from the world's number.
- **MIL-39, CKP-3:** the trawl's place is a fourth thing inside a ship, and the trawl a second small device over the radio.

### 2027-01-01 · Weapons wear, and the bench

- **MIL-40 (new):** the human's: each weapon of the player's goes from -10% to +10% damage, one condition a weapon, "worn by both" firing and days; a port services them "for a small fee to bring them back to 0"; someone good
  at it can "over repair" up to +10% under way; both ways of doing that are in ("let's allow both, I want to see how they feel to play"); and the bench is "on every ship as the basic version, more advanced versions can be bought
  at the outfitter". The assistant's: every rate and the fee, both games (zeroing and tuning), that a go never leaves a weapon worse, that the basic bench stops at +5 and the precision bench (30,000) reaches +10, F2, and that
  mines and bombs have no condition.
- **SYS-21, CHR-9:** the ship the player flies costs nothing by the day. The human's, asked whether the fee replaces maintenance or all of it: "The whole cost. It's unnecessarily stressful to the player to watch their money slowly
  go down and it's not an amount that causes them to change any behavior, in play testing no one likes the maintenance cost." Their other ships "stay as now". The port's fee for weapons goes where maintenance went.
- **Save 90:** `Refit.wear`, a text the game writes and the simulation keeps with the ship. No new tunable: the rates are the game's (`Condition.T`, `Bench.T`), since no simulation run flies a bench.
- **CKP-3:** the bench is a device, and a small device goes over the others at its end of the dash.
- **MIL-39:** the bench's place is a third thing inside a ship, and is never empty.

### 2027-01-01 · Things found under way

- **EVT-1 to EVT-6 (new, `events.md`):** the human's: events for the player only, in open space and mostly in empty sectors: a derelict, a call for help with a reward, a stranded ship that needs Lattice fuel, and a ship that wants a
  message carried or company for the rest of its way. They're found, and "it will show on radar so it should be easy to find". A derelict pays scrap for going to it, and then "a choice to open a lockbox that will give them credits
  but might be trapped". The assistant's: how often and where they're put, that a ship which wants something calls at 2.2 km, what each pays, and that company is for 9 km and not to the journey's end.
- **MSN-5, a deliberate exception:** what an event pays is free money, since its ships are nobody the simulation knows. The figures are named in `Events.T`: `reward`, `lockbox`, `fuel_pay` and `fuel_least`, `run_pay` and
  `danger`, `message`. It's counted in `ledger.free_money` through `stage::earn`. No new record field or event kind, so the save is as it was.
- **DLG-8:** a ship hostile to the player that isn't a pirate answers a hail as that (from the implementation session's review). An event's ship answers by a tree `on` its event.
- **CHR-18:** messages taken are kept in the small file beside the save.

### 2027-01-01 · Hailing

- **DLG-8 (new):** the human's: travel in open space needs something to do, and the first of it is hailing a ship: greet them, ask where they're bound, ask for help when under attack or out of Lattice fuel, and another way to pay
  pirates off. "If a named character is in a position where they would be shooting pirates then they will still come for aid. otherwise you will need to hail them and pay them." The assistant's: L and the button on a ship's card;
  that a hail is a tree like any other, one question a hail; that someone unarmed calls it in; every price; and that it's open space only for now.
- **DLG-2, DLG-3:** a fifth kind of tree, `hail`, and `"do": {"act": …}` in one; the facts a hail has (`you.`, `hail.`, `speaker.armed`, `.duty`, `.drive`).
- **PIR-25:** the player can ask pirates their price before they're asked for it, and pay it for the same quiet.
- **ARC-13:** a fleet that comes to the player's help is lent to the game as one that attacks them is, and handed back as one that wasn't driven off. `stage::pay`: the player pays a character, or nobody in particular. No new record
  field or event kind, so the save is as it was.

### 2027-01-01 · An autopilot and a gunner

- **MIL-39 (new):** the human's: programs of several levels, bought at the outfitter, one that flies round the target while the player's at the turret and one that fires the turret while they aren't. They weigh nothing, don't show, and a
  ship runs one of each. A bad autopilot is slow; a good one finds new enemies and keeps missiles in view. A gunner is never perfect, so a person at the guns always adds something. The assistant's: four levels, the prices and figures,
  that the autopilot takes over by itself at G and by F from the helm, and that the gunner fires only at enemies.
- **MIL-38:** things with no mount have a place in a loadout now, by what they do. Plating, tanks and engines are still to be decided.

### 2027-01-01 · The map is discovered

The human's, as the first of some exploration mechanics: "the map needs to be discovered. When the player starts, they will start at a planet with no lattice access, so not in the middle of the map or CTA territory. When going to
a new sector for the first time, the map of sectors around will be revealed. Missions will still show a map of where the target of the mission is, but it will just be black in the map if they haven't discovered it yet." And: "I don't
even want the outline of undiscovered sectors on the map or anything else showing for undiscovered areas, other than a marker showing a destination for missions".

- **WLD-29 (new):** how it works, and what in it is the assistant's.
- **CHR-17:** where a new game starts. It was by the way into the Lattice nearest the middle of the map. Tests and tours still start there.
- **DLG-5:** places named on the channel are marked on the map only where it's been discovered: the assistant's, from the second of those.

### 2027-01-01 · The hold can be emptied

- **CHR-17:** the human's, stuck with a cargo nobody where they'd landed would buy: "I need to be able to purge my hold". They can dump it in any port, for nothing. The job board says that it offers loads only to an empty
  hold, and what's in the hold can be sold or dumped from there as well; that's the assistant's.

### 2027-01-01 · Danger pay knows the Lattice is safe

- **MSN-19:** the human's, of a load that paid well for being dangerous and went by the Lattice all the way: "danger calculations should take lattice into account as safety". The risk was the worst on the straight line between
  the two planets, whoever flew it. Now it's the worst in what the player's ship would fly in open space. That a gate's lit boost lanes are safe too, and that a look at a stranger's market isn't dangerous by the Lattice, are
  the assistant's. A scout's pay is the faction's and hasn't changed.

### 2027-01-01 · A place in the chat has a button for the map

- **DLG-5:** the human's: "clicking locations opens them in the right side panel first and then there is a button on that panel to jump to the map". The side panel came first already;
  the way to the map was a line of underlined text at the foot of it, and is now a button, **Show on map**. Somewhere that isn't on the map yet has none (WLD-29).

### 2027-01-01 · The wheel doesn't put a device away

The human's, from play: "when I use mouse wheel with any of these windows open it closes the window, making it impossible to scroll up through the chat history."

- **CKP-2:** the wheel is for the device that's open, wherever the pointer is, and is never a click off its window. A list at its end, and everything that doesn't scroll, let the
  wheel by, and it was taken for that click. The monitor goes back through what's said by it from anywhere on the screen; that part is the assistant's.

### 2027-01-01 · Escorts follow, and nobody zooms

The human's, from play: NPCs "still run into planets", escorts can't keep up with their ship, and the player's own "telepathically knows when I'm turning". How it's built is the assistant's.

- **MIL-32:** the player's fleet flies behind them and to the side, along the way they came, so it turns a little later. It goes no faster than it can, and follows down hop lanes. It kept up at any speed before, and
  went through a lane with the player.
- **MIL-32, open:** it still comes through a Lattice gate from however far behind, and down to a planet. The human wants a measure against using that, later.
- **ARC-13:** every ship of the simulation's near the player is flown by its own helm along its path. Ships were put where the clock said, so they slid sideways and made up time at any speed.
- **MIL-34:** the Traxians' warships have 1.3 times the combat power, for their speed. Smaxian ships cost 10% less. Only new worlds.

### 2027-01-01 · The cockpit goes all the way round, with a name and a key on everything

The human's, of the cockpit as first built (a dash along the bottom, the HUD's instruments as they were over it, and a line of keys): "this is close but a few more tweaks. The hotkeys should not be at
the bottom, they should be part of the cockpit UI. So next to the label in parentheses it will put the hotkey. Radio (K), Chat (Y). The items that don't have a dedicated UI should get a button like it's
inside a cockpit with the same label (hotkey). Ship (H) would be the label for a new section that contains the hull, blocker, and missile bars. The cockpit should extend all the way around so it covers
speedometer, pitch, radar, compass. The top left items look like it should have the label for Character (U). if it's doable, when opening one of these sections there should be a quick animation that
shows the menu opening from that section of the hud. Map label would make sense to me to go on the top between the compass and radar. we have a couple open segments but I think they will get filled
eventually".

- **CKP-1:** the frame goes all the way round, and every instrument at the edge of the screen is housed in it. The assistant's: the compass is across the top in both worlds, where it was at the bottom
  on the Lattice; the target's panel and the lane guide are on the glass under the frame; what's marked in the view keeps inside the frame.
- **CKP-2:** whatever opens, opens out of where it is in the cockpit, in a fifth of a second (the time is the assistant's). The window is clear of everything in the frame, so it's smaller than it was.
- **CKP-3:** the ship's section (H) and the character's (U), and buttons for the keys (F1) and the map (M). Where the keys' button goes is the assistant's.
- **CKP-4 (new):** each has its name on it and its key in brackets, and the line of keys at the bottom is gone. The assistant's: the key is there only while it would work, and a click does what the key does.

### 2027-01-01 · At most five places to live in a system

The human's, on a sector with three planets and six moons: "an overwhelming mess. The generator needs to also limit the number of habitable entities."

- **WLD-4:** a system has five planets and moons at the most (`gen.max_bodies`; the number is the assistant's). The world has as many in all, spread over more systems. Only new worlds.

### 2027-01-01 · Smaxians armoured, Traxians slow

The human's, from playing them. The figures are the assistant's, and none of it is balancing (MIL-34).

- **MIL-34:** Smaxian ships have a third more hull than the Authority's they stand for, and those with rams 1.6 times as much. Traxian ships do 0.7 of the speed, in the simulation too.
- **MIL-35:** a ship with a ram takes half the harm from ahead, and ramming costs it 3% of what it does and not 8%.
- A world already begun keeps the speeds it began with. The rest is in every world.

### 2027-01-01 · A bounty's target comes, whoever else is fighting

- **MSN-10, the assistant's:** the pirate a bounty is for waited until nobody near the player was fighting, and in some pirates' sectors someone always is. It waits half a minute at most.

### 2027-01-01 · The camera in a hop

The human's: "during hops the camera should be fixed probably". The mouse swung it round the ship, as it does docked to the road. Now it stays behind the ship. Holding V to look around still works, which is the assistant's.

### 2027-01-01 · Room on every ship for another gun

The human's, on the outfitter: "there's no mounting points other than the default so I can't add new cannons or other items. This will be especially relevant when we add ship variants."

- **MIL-37:** every ship has an open mount: for another turret if it has one, and for another gun if it hasn't. Where each goes is the assistant's. The weight a ship can carry is as it was.
- **MIL-37:** the list for a mount keeps its order and shows what other yards sell. It put the fitted part first, so two parts seemed to change places.
- **MIL-38, OPN-49:** what isn't fitted on a mount (plating, a tank, a better engine) is to be designed for. The assistant's proposal is in MIL-38; nothing's built.

### 2027-01-01 · A scout is paid what was agreed

The human's, after a scouting job: "I was promised something like 20K for this mission and it took forever. Also I saw an enemy fleet but the mission didn't tell me to return." The planet had 104 credits
when they got back, and paid that. The fix is the assistant's.

- **MSN-2, ECO-19:** a planet offers no more than it has, and sets the pay aside when a job is taken. It paid "as far as it goes" on the day before, so a poor planet promised thousands it never had.
- **INF-9:** the player has found an army when they pass it, anywhere on the way. It only counted in the middle of the sectors they were sent to, for armies in that sector.
- **TRD-15:** escorts to and from planets off the Lattice are wanted whatever the risk, and traders go up to 2 sector widths with one. The human's: "I was hoping I would be able to find an escort mission but I
  found none after visiting a few planets." In their world 10 of the 52 planets off the Lattice had one; now 49 do.
- **PIR-23:** a hunt more than 15 days there and back in the player's ship isn't on the board. The human's: "30 days travel is too far to be listed".
- No new save version: the money waits in the mission's own purse. A job taken before this is paid as before.

### 2027-01-01 · A cockpit, and devices that open in the middle

The human's, of the channel's log and the radio coming up together in one panel: "not implemented correctly but I think I did not do a good job in explaining. My vision is for the edges of the screen
to look like the inside of the cockpit, so you would be able to see a screen with the messages like on a little monitor and the radio would look like a little radio but still display the same data. On each device
(there are more planned), it open up that device in the middle like how the map opens now. I'm trying to give players something to do while they travel."

- **CKP-1 (new):** a dash along the bottom of the screen and a frame round the rest, while the player flies. The HUD's instruments are as they were, over it.
- **CKP-2 (new):** a device has a face on the dash and opens in a window in the middle of the screen, one at a time, by its key or a click on its face.
- **CKP-3 (new):** the channel's monitor (Y) and the radio (K) are the first two. They open separately, where Y or K brought up both.
- **DLG-5:** the monitor, opened, is "Global chat", with room beside that name for more. A name clicked there says what's known of who or where it is: a place's no longer opens the map at once, which is one
  more click from what's said of it.
- **SND-6:** the radio lists what played before.

### 2026-12-31 · The outfitter

The human's: "start working on the ship outfitter so the character can apply custom parts... the eventual goal is to have a full custom ship builder, so you can plan how the outfitter and attaching
pieces might need to look based on this." The rest is the assistant's.

- **MIL-37 (new):** at a shipyard the player changes what's on any of their ships' mounts: cannons, turrets, lasers, missiles, blockers and the like, and an afterburner on the engines. The limits are the mount's size
  and the weight the ship can carry. Looks, weapons and price come from one list of what's on each mount.
- **MIL-38 (new, later):** how a ship builder would grow out of it: the hull's sections go in the same list.
- **MIL-36:** cannons of two makes can be on one ship, each firing in its own way. A ship still has one make of missile, of laser, and of blocker, mine or bomb, since each has one button.
- **MIL-33:** the heavy cannon fixed ahead has numbers of its own, so the warthog and the war boar hit harder and fire slower.
- **OPN-49** is half answered. Saves are version 89.

### 2026-12-31 · A planet's people: shares of each culture, and a band with none

The human's, on seeing the cultures drawn on the map: "You have culture drawn on the borders exactly, but that's not very realistic."

- **WLD-28 (new):** every planet has a share of its people for each culture and the CTA, fixed; its culture is the one with half or more, and none where none has. "The only impact
  they have is what ships are sold."
- **The band with none:** "0 to 1 sectors closer to the center of the map and 0 to 2 sectors towards the edge", procedurally. `gen.border_band`, `gen.border_band_edge`.
- **WLD-17:** a yard's chance of a culture's ship is `ship.stock_own` times that culture's share of the people, where it went by how far off the culture's region was. Right by a border a
  neighbour's ship is about half as likely as it was, and the planet's own somewhat less. `ship.stock_border` now only says whether anyone lives over a border; `ship.border_reach` is how
  far in from one the people are all one culture's.
- **The map** fades each culture's colour by its share, and has no line round a region.
- *The assistant's:* how the shares are made from the border; that the CTA's core has no band; that the map's gaps stay as they are and are most of the band; that it isn't stored but
  worked out from the map and the seed, so no record field and no new save version. A game saved before has it too.
- *Rejected:* a share that falls off with distance from each culture's nearest sector. On a culture's own side of a border it can never fall under half, so nobody there would ever be
  of no culture (the implementation session checked it over eight worlds). And making the band by redrawing the map's gaps: that changes every world, for something that only decides
  ship stock.

### 2026-12-31 · No war to declare on the CTA

- **FAC-13, CHR-25:** the faction page offered a war with the CTA, and a vote for one, and the simulation refused it without a word. It says "The CTA is at war with no one" in their place now. No rule changes.

### 2026-12-31 · Cultures on the map, and factions by their leaders

The human's, on first playing the culture round: "I opened the map, there's no real indication of cultures."

- **WLD-27:** the map washes each culture's space, and the CTA's core, in a colour of its own, draws a line round each region, names it, and lists them in the key. *The assistant's:* the
  colours; a sector's holder becomes a mark inside it where it was the sector's whole fill, so the two don't mix.
- **FAC-2:** "It should be by the faction leader which is the governor at the root." A faction goes by its leader's name everywhere, where it went by its root planet's.
- "The map on planet hover should show the same info as targetting a planet": it does, from the same place (`Galaxy.planet_facts`), and both now say the planet's culture.
- **DLG-3:** lines that had a faction as a plural ("have taken the gate") are reworded for a person's name. `news.lord` is the planet's new governor, where it was the faction's leader,
  which the faction's name now says.

### 2026-12-31 · The gunner's missile and radar

The human's: "missile need to fire the direction the turret is facing if the player is in gun mode and the radar should move with it as well, with the ship arrow still indicating its
direction of travel." No rule changes; `docs/COMBAT.md` has it.

- A missile fired from the gunner's seat leaves the way the turret faces, a javelin too (MIL-35). From the helm it leaves the way the ship does, as before.
- In the gunner's seat the radar's up is where the turret faces, and the ship's mark in the middle turns. *The assistant's:* the mark shows where the ship's nose points, not which way
  it's drifting.

### 2026-12-31 · The CTA: its name, its dues, and who flies its ships

The human's answers to what the culture round left open.

- **FAC-13:** "CTA should be called as CTA for faction and culture name." Everything shown or said on the channel says CTA, where it said Trade Authority.
- **FAC-13:** "No, players can only govern other planets. CTA acts more like a static entity." The player is never given one of its planets, and a player serving one of its lords is told why.
- **ECO-10:** "It's not like a usage toll... also make a much smaller fee for having a hop." `dues.hop`, 150 a month in `v1.toml` from a lawful planet with a hop lane. *The assistant's:*
  the figure, and that it's per planet. It's none by default, so the development world and a game saved before this are as they were; a new game has it.
- **MIL-34, WLD-17:** "I need to invent new pirate ships, for now they can use CTA ships." A haven's yard has only the Authority's; pirates buy and start in those.
- **MIL-30:** "The idea is that the turret fits 2 guns on it." The capital ship's one turret has two heavy cannons, as built. No change.
- *Open, not built:* the CTA shutting a gate whose holder doesn't pay (FAC-13), which ECO-10 as written rules out.
- The binding tells the screen whose space each sector is and whose each planet is (`map()`: `culture`, `authority`), for the map.

### 2026-12-31 · Culture round: four small things from the review

The implementation session's, after merging the round. No rule changes.

- **MIL-35:** what a yard says a ship has names its ram and its afterburner, so a Destroyer isn't "a gun and blockers".
- **MIL-36:** a solid blocker stops a Traxian round that crosses its edge between two frames. It looked only as far out as an Authority round travels in one.
- **FAC-13:** a player governing a core planet is told why no fleet goes: "The Trade Authority takes no planet", where the page said the target was too strong.
- `tests/strength.gd` has the Destroyer beat a shuttle like the rest; its ram is built.

### 2026-12-31 · A yard doesn't have every ship

- **WLD-17, MIL-34:** the human's: "not all ships should be available everywhere. The shipyard should have only some available, more likely to be their own culture, pretty likely to have some CTA
  ships, on the borders some decent chance to have ships of a different culture." `ship.stock_own`, `ship.stock_common`, `ship.stock_border`, `ship.border_reach` and `ship.stock_days`.
- *The assistant's:* the numbers; that stock changes, a ship at a time, every 20 days; that the world's characters buy from it as the player does; and that a shuttle can always be had.
- A button in the shipyard shows every ship there is, for testing, the human's too. They still have to be paid for.
- **MIL-28:** found by the check of ways on screen, in the world this makes: an army off to keep a gate shut drew up facing the gate, and then flew to its place beside it, which can be the other way. It faces
  where it's going.

### 2026-12-31 · Culture round, step six: the Traxians' and the Flaxians' weapons

- **MIL-36 (new):** the Traxian cannon (faster, farther) and missile (slow, long, wide, hard), the mine (laid, set off by firing again), the Flaxian cannon (short, hard, slow) and missile
  (light, fast), the EMP bomb (slows, harms nothing) and the conventional bomb (on contact only) do what the human's table says, for the player and for those the computer flies. Mines and
  bombs are counted where the table gives a number. The Traxian masters go astern at twice their speed ahead. Figures are first guesses.
- *The assistant's:* a mine or a bomb takes the place of a ship's blocker; an EMP slows only ships that are flying themselves; a mine catches no missile until it's set off.

### 2026-12-31 · Culture round, step five: the Smaxians' weapons

- **MIL-35 (new):** the Smaxian laser (short, hard, hot), the solid blocker (stops rounds and lasers too), the javelin (unguided), the pneumatic ram and the afterburner (Shift) do what
  the human's table says, for the player and for those the computer flies. Figures are first guesses.
- *The assistant's:* a ship with an afterburner has a fuel tank whether it has a drive or not; a solid blocker stops only the other side's fire; a ram is the only contact between ships.

### 2026-12-31 · Culture round, step four: each culture's own ships

- **MIL-34 (new):** the seventeen ships of the human's table are classes in the simulation and ships on screen, built from the human's culture kit. A planet's yard builds the Authority's
  thirteen and its own culture's; someone buying their next ship gets the culture's own for that place where there is one, and the Authority's where there isn't.
- **WLD-16, WLD-17:** the cultures have their names. *The assistant's:* the first is Smaxian, the second Traxian, the third Flaxian, until the human says which part of the map is whose.
- **MIL-30, MIL-32:** a bay holds a list of ships, which can be mixed. **MIL-29:** a turret turns about its own mount's up, so one can stand on a ship's side.
- **Save version 88:** thirty ship classes, where there were thirteen.
- **SYS-14, ARC-13:** the stage says which of a traveller's ships is a prize in tow (`towed`). The simulation always let a captor take one through a gate; the check of ways on screen
  didn't know, and met one for the first time in this round's world.
- Not balanced, and the cultures' weapons don't behave differently yet: the Authority's stand in, each culture's own to follow. A world without `gen.cultures` has only the Authority's
  ships and comes out as it did (the same events and tables over 400 days on two seeds, and 200 days of the old v1 on two).

### 2026-12-31 · Culture round, step three: items, and what a ship is fitted with

- **MIL-33 (new):** the human's items table as data, seventeen items with a kind, a slot size, a weight and a culture; each of the thirteen ships has a fit made of them, and its guns, turrets,
  lasers, missiles and blockers are read from that fit. Rounds weigh 1 each, a turret holds two cannons, and a ship can carry its fit and 30% more.
- *The assistant's:* a ship can carry at least what its size allows (15, 25, 40, 60, 100 by tier), so that a heavy hauler doesn't come out with less room than a fighter.
- **MIL-30:** a warship has 20 missiles and a capital ship 30, the human's: "instead of unlimited missiles the warship will have 20 missiles and 30 for the capital ship". A besieging warship
  that has fired them all comes in close.
- No weapon behaves differently. Still open: whether the capital ship has one heavy turret, as in the game and here, or two, as in the draft table; whether a gunboat and a warship, or a hauler
  and a freighter, keep turrets that differ.

### 2026-12-31 · Culture round, step two: the Authority fights no one

- **FAC-13:** the core's faction is the Trade Authority's. It declares no war and none is declared on it, takes no planet and no oath, and its planets never leave it. The human: "they don't
  declare wars and don't take territory. Factions don't declare war on them, except the pirates which are in a perpetual war with them."
- *The assistant's reading:* its own planets can't defect, revolt or turn pirate either, so that the core stays whole. Before this, three years of a v1 world saw the core's faction capture a
  pirate planet and take in a defector.
- *From the implementation session's review of the PR:* a player who came to govern a core planet could swear it to another faction, was told they'd broken away when nothing had happened
  and lost their lord's regard for it, and leading the Authority was offered wars that never started. All three are refused now, with the reason on the page.
- Still open: how it's paid for gates and hops, and whether a character can govern one of its planets as their own.

### 2026-12-31 · Culture round, step one: the shape of the map

The human's map and notes for the introduction of cultures. Built a step at a time; the human: "each one of these steps is going to change the simulation logic, so building it will just be
ensuring it works without bugs or issues then moving on. no point in balancing until the end."

- **WLD-27 (new), GEN-2:** the Trade Authority's core in the middle, three cultures round it that don't touch, a gap between each two with independents in it and pirates at its outer end, and
  each culture's rare resource at its outer edge. `gen.cultures` turns it on; `v1.toml` does, and a development world keeps regions grown from seeds.
- **WLD-16:** three cultures, not five, and they start apart: no mixed systems (`gen.mixed_share` is 0 in v1), no faction with two. The core and the gaps are a fourth, common region.
- **GEN-4:** with the layout there's no loop round the map. Each culture has its own roads, and the only way from one to another is through the core. *The assistant's reading of the map.*
- **GEN-8:** two seats in each culture, and the Authority's in the core; a seat's starting tree stays in its own region.
- **WLD-23, WLD-24:** a lode for each culture with a few pirates beside it, the enclaves at the gaps' ends, and the remote planets become the gaps' independents.
- **FAC-13:** the Authority has a home, the core, and is the Central Trade Authority in full. That it fights no one but pirates isn't built yet, and how it's paid for gates and hops is open.
- **Still to come in the round:** the Authority as a faction that never fights; ships and weapons as items with slots and weights; each culture's own ships.

### 2026-12-31 · The game builds its own library before it starts

- The human's: a pull shouldn't leave the game broken. After one, the game opened onto stars with no ship, on two machines: the scripts were new and the simulation's library, which isn't in git, was old or missing.
- The assistant's: `make run` and `make resume` build the library first (ARC-4), and a game started without one that works says so instead of opening. No rule changes.

### 2026-12-31 · No more changing ship by numpad

- The human's: "we can get rid of the numpad commands to change ship. it's enough that I can give myself money if I want to try out something specific." So 1 to 9, 0, ., /, Enter, + and - on the numpad do nothing
  in flight. The million credits (numpad *) stays, and so does governing the planet you're at (numpad /, in port).

### 2026-12-31 · The player starts with more

- **CHR-6, CHR-16:** the human's: "for the player specifically the starting grind takes forever. The player should start with 10k credits and receive an extra 5k credits on death besides the insurance payment".
  `player.start_wealth` and `player.relief`. The assistant's reading: "on death" is their own ship destroyed, when the insurance pays; not another of their fleet. Nobody else in the world gets either.

### 2026-12-31 · A hop lane is worth going to, or it isn't there

- **WLD-26:** the human's, of a system on the Lattice: "a tiny hop that doesn't really go anywhere useful". It ran 1.5 km of the 4.5 between a planet and its gate, and ended by another planet. Sectors were made
  a fifth smaller (WLD-3), but a lane's ends still stand as far off the planet and the gate as they did, so most lanes to gates had come to cover less than half the way, and a few saved nothing.
- The assistant's: on screen, a lane is built only if it saves at least half the flying. Over eight worlds that leaves about 4 planets a world with a lane to their gate, where it was 10; the lanes off the Lattice are
  long, and nearly all stay. The simulation still has the short ones: over so little way it makes small difference, and a ship whose lane isn't there on screen flies the way.

### 2026-12-31 · Paying one lot of pirates calls off the rest

- **PIR-25:** a pirate of the simulation's who was already attacking the player went on with it after the player had paid somebody else, though the rule is that no pirate attacks for a week, whoever was
  paid. They break off too now. And nothing is asked of someone whose ship has just been destroyed: the demand goes with the ship. From the implementation agent's tour.

### 2026-12-31 · Talk that's worth hearing twice

- **DLG-4:** the human's, on answering a line: "I get pretty useless answers. 'how far is that?' 'not far enough'… First off I have a map, it's a pointless question for me to ask. also that answer is equally
  useless and does nothing for immersion." Every reply was gone through: one stays if it gets something the player didn't have (a price and a place, how strong against their own ship, how old the news is), or is
  the player's own voice in the talk. A question is only offered when there's an answer to it.
- **DLG-2, DLG-4:** the human's: "I would also prefer variants of responses based on world events and some randomness so not every conversation looks the same. There's probably a lot of ways for a trader to say
  'the price of x good is low on planet y'… It can be more playful too", with a trader bragging of six pirates, another who knows them doubting it, and a third: "i don't know about all those stories but all the same
  be careful, j3 is a dangerous place". "Maybe the start to the sequence could be different but the end the same, or no end." The assistant's: `start`, `then` and a reply's `go` may be lists, picked from by weight among
  what can be said; `maybe` is a speaker who joins if there's one; a reply's `text` may be several wordings; a line isn't said again until the others have been. 84 trees became 98, with 780 lines.
  `chat.pirate.*`, `war.raid.talk`, `war.gate.dark` and `war.pirate.brag` are `pirates.*` now, in `dialogue/pirates.json`.
- **DLG-1:** a traveller may brag about themselves, which isn't true as far as they know. The assistant's reading of the human's example: the place, the raid and its date stay the world's, and the tale is plainly a tale.
- **DLG-6:** an hour's flying where it's busy was written out and read. 92 of its 150 posts were the Authority and passing ships announcing raids, one for each raid in sectors that have several a day. Now a sector's raids
  are told once and again after 20 days, raids at all at most every 10, and a notice that isn't a danger waits 45 seconds after the last: 28 notices in the hour, and the rest is talk. The assistant's; the numbers are the human's to say.
- **DLG-5:** a thread used to end when anyone in it left the channel, which left the player's question unanswered when a bystander flew on. Now it's whoever speaks next, and an answer the player asked for is always given.
### 2026-12-31 · The new lanes are in the game

- **WLD-26, PRD-20:** the human's: the simulation of the three entries below is near enough to what they want, so the game draws it, and the preference for better luxuries stays mild.
- **WLD-26:** the assistant's: a lane from the edge of a sector goes by the system it points to ("Vega side"). A lane too short to be worth it isn't drawn, as before, so
  over eight worlds about 9 planets have one to their gate (it was 15) and 19 have one from the edge.
- **WLD-11:** the assistant's: ships with no Lattice Drive come to a gate for its lanes now. They go by it, and not through its frame.

### 2026-12-30 · The better luxuries go first

- **PRD-20:** the human's: people prefer the mined luxuries, and use them up first, which should make them scarce. Their price was already twice a crafted one's, but everything was used up at the same 5% a day. The assistant's: how strong. One
  twice as good goes twice as fast.
- **Found, 24 worlds a year in:** at that strength trade is as it was, within the noise. Stronger, it works against hubs: at 4 times as fast 1.0 of 3 luxuries have one, at 16 times 0.8, against 1.5, as the planet at the end of the Lattice eats
  what it would have sold on. It does the mines and the outer planets good: at 16 times, 27% more is dug up, more merchants fly haulers, and planets off the Lattice are happier.
- **Found, why the price doesn't rise farther along the Lattice:** scarcity brings more shiploads, not a wider gap. Merchants compete the gap between the hub and farther planets down to what the trip is worth to them, whatever the
  demand. So what makes a hub is how little it costs to change hands there.
- **Open:** a stronger preference, for the outer planets' sake.

### 2026-12-30 · Fewer hop lanes, and freighters easy prey

- **WLD-26, WLD-11:** the human's: not everywhere that could have a hop lane has one: 60% in systems on the Lattice, 40% off it. The assistant's: a moon goes by its planet's, and the draw doesn't change the rest of the world.
- **TRD-18, MIL-30:** the human's: ships with a Lattice Drive have less tolerance for risk and die to pirates more, which keeps them off the last leg to a luxury. The assistant's: how. A freighter's combat power is halved, a
  ship gets away from unnamed pirates by its speed (PIR-20), and pirates who are sure of a catch mostly don't offer it terms (PIR-25).
- **SYS-7:** the assistant's: a merchant weighs pirates by its own ship's speed, guns and price and by its own risk tolerance, on the way that ship would take. Before, it counted on the same small share of its cargo
  whatever it flew, never more than tribute would cost. So a freighter is wary because it has reason to be, with no rule that says so.
- **Found, the last leg:** freighters lose their whole fleet on 3.4% of loaded trips to or from a mined luxury (was 1.6%), haulers on 0.8%. Over 24 worlds a year in, haulers pick up 77% of the luxury at the mine (43% on `main`, 73%
  before this) and bring in 72% of what reaches the Lattice (30%, 63%). Freighters that do go to the mine take it far along the Lattice less often: 32% of it, was 41%.
- **Found, hubs:** 1.5 of the 3 luxuries in a world have one, against 1.2 before this and 1.0 on `main`, give or take 0.2: a small gain, not certain. The fewer lanes seem to be what helps. The freighters' handicaps don't add to it, nor
  do four times as many ambushes by unnamed pirates.
- **Found, the tax (ECO-3):** the human's: which side of a trade pays it makes no difference, and 5% each way stays, as it's what planets live on. It is: about 190,000 credits a day in a world, against 120,000 from the production
  tax. Halved, 2.0 to 2.2 of 3 luxuries have a hub and a third more is dug up, but planets take in 11% less from the two together.
- **Tried, not built, a trade agreement:** the human's idea: at the busiest way onto the Lattice for a luxury, no tax on selling it there and 10% on buying it. Over 24 worlds, about 12% more may come in, but no more of it is sold on, as
  freighters pay what haulers save. The planet takes in 11% less: what its own people use is no longer taxed. With selling untaxed and buying left at 5%, hubs go from 1.7 to 2.1 of 3 at those planets, give or take 0.2, for 9% less.
- **Found, five years in eight worlds, against `main`:** merchants' profits 7% up, ships they lost to raiders 46% up by value, planets captured 60% up (the entry below did most of both). Pirates end with 5.5 planets, not 7. Population and
  money 3% down.
- **Open:** whether to have the agreement, and what else would make freighters take a luxury on from a hub.

### 2026-12-30 · Fast haulers and lanes to the outer planets

- **MIL-30, TRD-18:** the human's: what a ship without a Lattice Drive needs isn't a bigger hold but speed. Then a trading hub should form at the last planet on the Lattice before a mined luxury: haulers bring
  it that far, and freighters, faster from there on, take it further. The assistant's: how much faster. A hauler does 0.275 sectors a day (was 0.175) and a freighter still 0.1875; a heavy hauler 0.225 (was
  0.1375); a heavy shuttle 0.3 (was 0.2375). That's just short of a pirate's gunboat. At 0.35 the haulers carry it far along the Lattice themselves.
- **WLD-26 (new):** the human's: planets off the Lattice have hop lanes too, from near the edge of their sector, on a straight line to the nearest system with a gate, ties toward the middle of the map. The
  assistant's: 0.08 of a sector inside the edge, "nearest" is by sector, one lane each way for each planet and none for its moons, and raiders don't turn them dark.
- **WLD-11:** ships without a drive, and pirates, now use the lanes between a gate and its planets, as the rule always said and the player always could.
- **Found, eight worlds, a year in:** haulers bring 65% of the mined luxury that reaches the Lattice (was 31%) and pick up 73% of it at the mine (was 42%). The best a hauler can do on it goes from about 1,150 to
  2,150 credits a day, 1,800 with a bribe paid, against 1,900 for a freighter on its usual trade. The luxuries are worth the trip at last.
- **Found, about hubs:** there's a busiest way in for each luxury, and it takes a third of what comes onto the Lattice, but that was so before. It sells on about half of what it gets, two thirds of that to ships with a
  drive. By the measure of selling on more than half, 1.4 of the 3 luxuries in a world have a hub (was 1.2).
- **Found, what holds hubs back:** ECO-3's tax. It's charged on buying and on selling, so passing through a hub costs 10% and the spread of 6%, and a freighter that goes straight to the mine
  pays none of it. With the tax halved, 2.2 of 3 have a hub, and with none 2.6, and up to two and a half times as much is dug up. The other thing is that half of all systems are off the Lattice, and haulers sell
  about two thirds of what they fetch to those: they're nearer, and pay more.
- **Found, five years in eight worlds:** merchants' profits 11% up, and ships they lost to raiders 38% up by value. Planets captured 57% up, in seven worlds of eight. Pirates end with 4.6 planets, not 7.
  Population and money the same.
- **Open:** what to do about the tax.

### 2026-12-30 · Outer luxuries away from the Lattice

- **WLD-23:** the human's: the outer luxuries should be outside the Lattice. They had no gate of their own, but there was one in the next sector, and ships with a Lattice Drive carried 75% of them. Now no gate
  or road comes within two sectors, where there's another way round. The assistant's: the distance, and that as many systems are on the network as before.
- **MIL-30:** the human's: freighters hold a little less, 2,000 and 5,000 tons (were 2,400 and 6,000), and a heavy shuttle has a light turret. The assistant's: its combat power goes from 0.5 to 0.7.
- **Found, eight worlds, a year and a half in:** the best a hauler can do on a mined luxury goes from about 900 to 1,150 credits a day, and a freighter on the same goods falls from 2,150 to 1,350. A freighter
  on its usual trade falls from 2,600 to 1,750. Ships with a drive still carry 59% of the luxury, as four merchants in five fly one.
- **Found, five years in eight worlds:** merchants' profits 5% down, wars 30% and planets captured 35%. Pirates end with 7 planets, not 5. Population and money the same.
- **Open:** the luxuries still don't beat the Lattice.

### 2026-12-30 · Paying pirates off, and smaller sectors

- **PIR-25 (new):** the human's: when pirates attack, a merchant can pay to be left alone for a week, and the player answers them over the channel. Trading off the Lattice was "brutally difficult and the risk
  isn't close to worth the reward". The assistant's: how much they ask, that it can be paid in cargo, who they don't ask, and that firing on them ends it.
- **WLD-3:** the human's: sectors 20% smaller across and the Lattice 10% shorter, so that the wait to reach a neighbouring system is shorter and the Lattice is still much the faster way. Distances within a
  system stay. The assistant's: reaches counted in days (`tunables.md`) shortened to match: measured, trips by the Lattice take 0.9 of the days they did and trips through open space 0.8.
- **MIL-25:** the human's: a planet's towers stood in a ring, and should be spread out vertically more, but still wider than tall.
- **Found, five years in eight worlds:** trade, money, raids and wars are about where they were. Ships lost to unnamed pirates fall from about 80 a world to 5. Planets held by pirates end at about 5 to 6
  instead of 9, most of that with the smaller sectors alone, and with tribute there are fewer pirate fleets: 14 to 22 instead of 34.
- **Open:** the aim of PIR-25 was that luxuries from the edge of the map, tribute paid, might earn more than trading on the Lattice. They don't yet, and the tribute isn't why: with none at all, a drive-less
  ship makes about 500 to 1,600 credits a day on them, against 1,200 to 4,800 for a freighter on a typical Lattice run. It's 16 to 25 days there and back, and other merchants keep the margin thin.

### 2026-12-30 · Engines hum

- **SND-3:** the human's: engine noise was annoying, most of all in larger ships, and like an airplane's; a low hum would be more like a spaceship. The loops cut from Kenney's sounds are replaced by
  generated hums, a big ship's engine is about 9 dB quieter and a small one's 5, and the rush of air is gone from open space.

### 2026-12-30 · Watching the rest of a round

- **CHR-23:** the human's: a player whose ship is destroyed in a tournament watches the round to its end, and goes on to the next if their team wins. Until now they were out. Leaving the ring still loses it.

### 2026-12-30 · A flatter map, and deliveries that paid nothing

- **WLD-25:** the human's: ships travel closer to the middle height, and sectors needn't be so tall. The assistant's measures: 2.4 km instead of 6, planets within 150 m of the middle instead of 700, and
  ships go round planets to the side. A few hop lanes no longer fit: 2 pairs in 12 worlds.
- **MSN-15:** the human found deliveries on the board that paid 0 credits. A planet orders nothing where the nearest seller asks as much as it's offering, and the board doesn't show a delivery that leaves
  the player next to nothing, even when something else also stops them taking it.

### 2026-12-30 · Scrap from asteroids

- **MIL-31:** the human's: shooting the smallest asteroids gives a little scrap, about 50 credits' worth. The assistant's: it's the same scrap as pirates' wrecks leave, sold at the next landing at that planet's price
  for parts, so the more of it a planet is sold the less it pays.

### 2026-12-30 · Who a planet passed to

- **DLG-3:** the human's: a notice that a planet has changed hands names the person who leads the faction it went to. Factions go by their capital's name, so it read as one planet passing to another.

### 2026-12-30 · Looking around

- **G with no turret:** the human's: it opens a look around, to see what's about without heading that way. It had only said there was no turret. The assistant's: the player keeps the helm, and what's in the middle
  of the view can be targeted, with V as well; and in open space the view goes further up and down.

### 2026-12-30 · Danger in nobody's space, and finding things

- **TRD-15:** the human's: more ships in uninhabited sectors, pirates included, since the start of the game was bland and nothing in it felt dangerous. Ships cross it from afar, and pirates prowl it openly,
  fewer the better policed a sector is. The assistant's: they're seen before they attack, they go for traders as well, and more than one of them won't trouble an empty hold.
- **WLD-9:** the human said yes to dark lanes being shut to the player as well. A notice now says there are raiders at the gate, and speaks of lanes only where there are some: it had told of dark lanes at a gate
  that has none on screen.
- **DLG-6:** the human's: no calls for help from fights too far off to reach. Only from those fought on screen.
- **DLG-6, the map:** the human couldn't find the sectors that messages name. Their names are on the map from the start (L hides them), and one that's named on the channel is marked, as planets are.
- **Sector outlines:** the human's: only the sector the player is in has its edges drawn, and not its neighbours' as well. It looked odd, but with none at all one might feel lost.
- **Radar:** the human's: planets, docks, large ships and small ones each look different, and smaller. Ships in dock are left off it: they were most of the noise.

### 2026-12-30 · Finding a ship that's been answered

- **DLG-5:** the human's: a ship the player answers on the channel is made the target, after saying "Hold on" to someone under attack with no way of telling where they were. The assistant's: one beyond the
  sensors is marked until it's near, as the channel reaches 21 km and the sensors 4; and turning someone down doesn't do it. A call for help names the caller's sector: it named the player's.

### 2026-12-30 · Haulers and freighters in the large slots

- **MIL-25:** the human's: the "two biggest classes of merchant ship" that dock in the large slots are sizes, so the hauler and the freighter go there with the heavy ones. The assistant had read it as
  only the heavy hauler and the heavy freighter.

### 2026-12-30 · Three of sitar trip-hop

- **SND-5:** the human's picks. Brought to the level of the others, and the silence at the end taken off. Nothing is taken out.
- **SND-5:** the human said yes to a three-second fade on the tracks that stopped dead: `sitar_trip_hop_010_s2` and `_s8`, and `arabic_pop_008_s6`.

### 2026-12-30 · Seven of flamenco

- **SND-5:** the human's picks, passed on by the session that makes the music: flamenco guitar over rumba, Latin house and slower hand percussion. Nothing is taken out.

### 2026-12-30 · The radio

- **SND-6:** the human's: the HUD shows the song that's playing, and a key opens a radio menu that doesn't pause the game, where the mouse skips the song or dislikes it "so it doesn't play again". The
  assistant's: the key is K; dislikes hold across games; and there's a list of them to put back from, since a slip of the mouse would otherwise be for good.

### 2026-12-30 · The channel and the radio in the middle of the screen

- **DLG-5, SND-6:** the human's: "both the radio that comes up now a little in the UI and the current messages should be able to be brought up in a larger centralized UI segment that still shows the ship
  behind it. The messages should have interactable clickable parts of text. ship name would target the ship and bring up info on it. clicking a location would open it in the map". Then: "the chat also
  needs the ability to scroll through it", and "i prefer virtual scrolling to pagination". The assistant's: Y or K opens it in flight, and the log in place on Y is gone; what's said about a ship is what
  the target's panel would say, and only while it's in earshot; a ship that was clicked is looked for as long as it's in earshot; a faction's name is its capital; a clicked planet or sector is ringed on
  the map as a named one is; the log keeps 500 posts; in port, over the map and in a tournament round, where there's no channel, the radio is still its own panel.
- **SND-6:** the human's: "radio should have a next/prev track like a normal cd player or something instead of skip track". Previous starts the track again past three seconds in, as a CD player does.
- The default font's underline is a third of a pixel thick and was drawn on about half the links. The panel's words have a copy of the font with a thicker one.

### 2026-12-30 · The channel: who's still in earshot, and the Lattice

- **DLG-5:** the human's: on the Lattice the channel is only "ships moving the same direction because the time window is too short otherwise". The assistant's: that's the player's road and
  the side of it they're on, within 2.5 sector widths; the port doesn't chat there either; and how often someone speaks still goes by everyone near, so the road keeps its pace.
- **DLG-5:** a thread ends when someone in it is off the channel, and when the player lands: it used to run on. From the review of the board.
- **DLG-5:** how often someone speaks is scaled to how many there really are near (4 to 216 in a development world, 85 at the middle): it was always at its fastest. `chat.busy` wants 150, and
  doesn't say the number. The assistant's; the pace is the human's to say.
- **DLG-6:** a planet's call for guards is told once for the planet, not once for each that answers: a port said it four times running (up to six guards at once for one planet in a
  development world). From the implementation agent's tour.

### 2026-12-30 · The board: talk while under way

- **DLG-1:** the human's: dialogue is "a tool for player engagement and nothing else". It reads the world and never writes to it. It's not a critical system: a death is something someone may mention,
  3 to 12 days after.
- **DLG-5:** the human's: it's "a message board that runs while the ship is traveling", not in port, and alerts, requests for help and notices from authorities go on it too. It's there to pass the time on a
  voyage. The assistant's: who's on the channel (real characters in earshot), one thread at a time, 1 to 4 to answer, Y for everything said lately, places named go on the map, and it's kept with the game.
- **DLG-2, DLG-3:** the format grew to fit a board. Kinds and voices, a cast so that two ships can talk, `then`, one-line trees, a fact compared with another. The fact table is what the game has now, and
  `speaker.planet` became `speaker.from`. The assistant's.
- **DLG-6:** what's announced is tied to something the simulation has, said once, and only near: within 3 sector widths, later the further off. The assistant's, to keep INF-1; the ranges are the human's to say.
- **DLG-7:** the human's: culture is how people talk, and talk is how the player learns the world, a name at a time. The assistant's: `teaches` and `heard.<name>`. Nothing uses it until cultures are named.
- **Changes of allegiance** aren't talked about yet: the simulation logs them and keeps nothing to read. A planet changing hands is. In `dialogue/WANTED.md`.

### 2026-12-30 · Three more tracks

- **SND-5:** the human's picks: three takes of Arabic pop. Turned down to the level of the others, and the silence at the end taken off. Nothing is taken out.

### 2026-12-30 · Fleets people join, the map in port, a format for dialogue

- **MIL-28:** the human: make others "feel more incentivized to join fleets", rather than have leaders count on fewer. Looking at who stayed home and why, more than half the strength that stood to gain by going
  didn't go either, so most of it wasn't incentive:
  - **A fault:** word of a fleet woke people a moment before they could have heard it. They found nothing and went back to what they were doing, for up to a week. The same went for calls to defend
    a planet and to guard one. Fixed.
  - **Another:** the wage was set for the leader's first idea of a target, and too low for the one it chose. Fixed.
  - **The incentive:** a chance at the planet, which MIL-3 always gave as the reason commanders go, and which nobody weighed.
  - **Measured over eight worlds and five years:** fleets raised that came to nothing, 56% to 37%, with a sixth fewer raised. Planets taken 105 to 167 a world, sieges 140 to 226, wars 50 to 61, revolts 6 to 7,
    population down 5%. The biggest faction holds 35% of the planets on average, from 27%, and over 45% in three worlds of the eight (none before). Not tuned: the human's to say whether that's too much. `civil.size`
    is the knob they named for it.
- **FAC-18:** a lord who came in person is a candidate for the planet, and credited by the strength they brought. The assistant's. The leader keeps the whole bonus, so other lords still get only about one in
  twenty of the planets they help take.
- **The map** opens in port (M), and shows any job on the board. The human's.
- **DLG-1 to DLG-4:** another agent writes the dialogue, in files the game will load. The human's; the format is the assistant's.

### 2026-12-29 · Rank, third step: a faction of your own; fairer prices and pay

- **CHR-24:** the player votes in their faction. The human's. The assistant's: they say how they'd vote at home and it stands, and a conquest is wanted for themselves unless they say otherwise.
- **CHR-25:** the player leaves their lord, takes vassals, and makes war and peace. The human's. The assistant's: breaking away is always war; another governor is asked in person, and answers by the rules it already
  had for changing lords; as leader nothing is declared without them, their lords wait 14 days, and silence is a no; peace on the terms of DIP-3, with a standing order for the steward; and sending a fleet, led by a
  commander of theirs, that they pay for and go along with.
- **The player may send a fleet at one chance in three,** where other leaders want an even one. At even odds, about one lord in twenty had anywhere to send one.
- **Found, and left alone (MIL-28)** *(taken up on 2026-12-30)*: seven in ten of the armadas other characters raise never set out. Their leaders count on free traders who have better things to do. Counting only the sworn and governors, as the
  player's page does, would make for fewer armadas and more that sail.
- **Tribute and the faction tax** stay with the steward. Rejected for now: pages to set them.
- **ECO-6:** a yard brings parts from other planets. The human: up to five times the price elsewhere is "way too much variance". Measured at day 200, a hull's price at its dearest yards over its cheapest (95th over
  5th percentile) went from 2.6 to 5 down to 1.3 to 1.5 for most. A capital ship was five times its list price almost everywhere, and is now about one and a half times.
- **FAC-21, CHR-20:** a richer planet pays its governor by the square root of its income, and wants a better one. The human's. What the player would be paid a month went from up to 300,000 to between about 4,000 and 88,000,
  half of it between 12,000 and 31,000.
- **Measured over eight worlds and five years,** both together: planets taken 84 to 105 a world, revolts 2 to 6, fleet strength up 22%, bankruptcies down a third; wars, population, the largest faction and the number of ships about
  the same. Parts rushed from nowhere fell by nine tenths. Left as it is: no fine balancing now.
- With no player, the galaxy runs the same with or without CHR-24's votes and CHR-25.

### 2026-12-29 · Rank, second step: governor

- **CHR-24:** the player governs a planet. The human's: given one, or by the vote for one they helped take; taxes, defences, projects and commanders; only while they're there, with a
  steward keeping to standing orders. The assistant's: they ask once, in port, and are weighed like anyone; what's in the standing orders; six projects ordered at most; giving it
  up; losing it to a capture or a revolt; no politics in their name yet.
- **ECO-18, PRD-22:** the production tax is the player's to set, and costs order when it's high, so there's something to weigh. Measured over eight months at two planets: at 5% order stayed
  at 81% and 94%, at 30% it fell to 61% and 70%, for about twice the income. Neither revolted. Other governors keep to 15%.
- **ECO-3:** the player's tax on trade goes up to 15%.
- **Nothing helps the player to a planet.** Measured, the ordinary rules give a warship with the armada the planet about half the time.
- With no player governing, the galaxy runs exactly as before.

### 2026-12-29 · Tougher big ships

- **MIL-30:** the human's: the larger ships need a fair amount more hull, a gunboat should perform to its combat power, and big ships' turrets should hit harder than small ships' guns.
  Seven fighters beating a warship is fine, as its unlimited missiles are for a planet's defences. The numbers are the assistant's: hull 420 to 800 for a gunboat, 1,500 to 4,000
  for a warship, 6,000 to 15,000 for a capital ship, and a round from the turret 10 to 25, 15 to 40 and 25 to 60. Combat powers stay.
- **Most of it was a fault.** Characters aimed a turret from the middle of its ship but fired from the turret, so a big ship's shots went by over anything small. They also didn't allow
  for their own ship's speed. Now a gunboat beats two fighters nearly always, and a warship is close to three gunboats. With the fault gone a cargo ship beat any pirate, so its gunners aim worse.
- **CHR-23:** both teams in a tournament still have the same big ships: five scouts, a gunboat's combat power, still beat one.
- **MIL-25:** only warships, capital ships, heavy haulers and heavy freighters dock in the large slots. The human's.

### 2026-12-29 · Four more tracks

- **SND-5:** the human's picks, passed on by the session that makes the music: two with nylon-string guitars and a bossa nova feel, two of indie rock. Nothing is taken out.

### 2026-12-29 · Bays in the player's fleet, and tournaments

- **MIL-32, MIL-30:** what's in the player's bays flies when it's told to, and is then one of the fleet, with the same orders. The human's, with two commands, dock and undock. One key does both.
- **CHR-23:** tournaments. A playtester's idea and the human's rules: two teams of about the same strength, a ship by combat experience, out if it's destroyed, three rounds for now.
  The ring, the prize, the wait and what counts as experience are the assistant's.
- **Both teams have the same big ships.** Measured, ship against ship with the computer flying: a gunboat (combat power 10) lost to two fighters (8) in 30 of 30 fights, and a warship
  (28) to seven fighters (28) in 30 of 30. Drawn by combat power alone, a team of gunboats always lost. Whether big ships should be stronger on screen is open. *(Settled above.)*
- **Landing rearms the ship,** as MIL-30 says. It hadn't: only changing ships did.

### 2026-12-29 · Twelve more tracks

- **SND-5:** the human's picks from their own prompts, passed on by the session that makes the music: six of electro swing, four of acoustic trip-hop and blues, and two
  earlier experiments. Nothing is taken out.

### 2026-12-29 · Rank, first step: sworn commander

- Rank comes in three steps, each playable: sworn commander, governor, a faction of one's own. The assistant's split, the human's yes.
- **MIL-32:** the player's own fleet. The human's: an aggressive or a defensive stance and orders to attack a target, and that's enough for now. The rest is the assistant's.
- **CHR-22:** serving a governor: terms, orders and what refusing costs. The human's yes to the outline; the details and numbers are the assistant's.
- **For the next step,** the human's: the player governs only while they're at the planet. A steward keeps to standing orders while they're away.
- Measured from every governor who'd take a warship, at first: all let the player go within 200 days, most because orders came too often and refusals added up, a few because
  they'd run out of money. So a governor now needs the pay in hand, orders come at least 25 days apart, and it takes more refusals. Of 20 looked at after that, 19 kept a
  commander who refused everything for 150 days.

### 2026-12-28 · Three more tracks

- **SND-5:** the human's picks, passed on by the session that makes the music: `old_world`, `hum` and `night_run` join the soundtrack. The draft menu
  themes stay in for now, as nothing was said about taking them out.
- **SND-5:** the human's: seven tracks from the Free Music Archive join it, with their licences kept to. Five are CC BY and two CC BY-ND. The assistant's:
  the files are kept as they came and only turned down as they play, and the credits are a page in the game and `music/fma/CREDITS.md`.
- **SND-5:** the human's: every track is shuffled, the draft menu themes with the rest, and more are coming.

### 2026-12-28 · After the second playtest

- **GEN-4:** the human's: roads don't run along the edges of sectors. A road is in a sector or not, and an inhabited one it enters has an exit. How they're
  laid, from sector to neighbouring sector, is the assistant's.
- **WLD-7, GEN-4:** the human's: rest stops, exits with fuel where nobody lives, above all on long empty stretches. The assistant's: never more than two empty
  sectors in a row without one, and only the player uses them.
- **TRD-18, MSN-7, MSN-13, INF-8:** the human's: work is for the Lattice or it isn't, the board says which, and there's local work for every size of ship: messages
  and small urgent loads for shuttles, large ones for big ships without a drive. The assistant's: local is where open space takes no more than a quarter longer; all the
  numbers. It holds for characters too, as an ordinary rule.
- **MSN-18:** the Trade Authority's messages. The human's: messages among the local jobs. The assistant's: that they're the Authority's, so that a newcomer
  with no standing has some. A faction's own still take standing 10 (REL-5).
- **MSN-7:** the human's: no jobs that pay almost nothing.
- **MSN-19:** the human's: some dangerous, high-paying jobs. Looking at a stranger's market keeps its high pay and is one of them.
- **PIR-20:** the human's: pirates round pirate planets, who come after you.
- On screen, the human's: a compass, in space and on the Lattice, and who's after the player shown in flight and not only on their page.
- Asteroids, the human's: they break apart under fire, their speeds vary more, some are fast, and being hit by one does a little damage. The assistant's: rocks on
  their own way now and then come through a cluster near the player.
- Fixed: asteroids were drawn standing still, while what was solid went round its cluster, so that after a minute they were hundreds of metres apart. The entry
  of 2026-12-27 about this put only their shapes right.
- Fixed: a crash. An army that found a gate garrisoned was still using a place in memory that the holder's call for help could have moved. It was there before
  this round, and took down one of the sixteen worlds looked at.
- MIL-25, the assistant's: docks stand a little farther out from the smallest moons, where three of them ran into each other. MIL-28: an army gathers where its way
  out is level, and faces the way it sets off.
- Measured over 8 worlds and five years, before and after the roads and the local work: no check moved by more than worlds differ among themselves.

### 2026-12-27 · A first soundtrack

- **SND-5:** the human's: three takes of a draft menu theme play in turn throughout the game, for now, to hear how they sit in it. How loud is the assistant's.

### 2026-12-27 · A new world each time

- **CHR-18:** the human's: playing starts in a new random world each time, so that more of them get seen; carrying on with the saved game is asked for
  (`make resume`). The assistant's: `make run SEED=5` for a particular world, to go back to one with a problem; the next world is made ready while one is played.

### 2026-12-27 · After the first outside playtest

- **MIL-30:** the human's: the shuttle everyone starts in has no Lattice Drive. A new ship, the lattice shuttle, has one: the merchant's alternative to the heavy
  shuttle and the cheapest ship to buy, so that the choice between the Lattice and more cargo comes first. Its numbers are the assistant's. A new game starts off
  a planet's docks, no longer by a way into the Lattice.
- **MIL-30:** the human's: the gunship is called a gunboat. Entries below keep the old name.
- **MSN-5:** the human's: work pays the player double and nobody else. A deliberate exception to ECO-1: free money, `player.pay`.
- **MIL-31:** the human's aim: killing pirates on an escort is worth something, without being cheesy. The assistant's rule: their wrecks' scrap, sold where the player lands.
- **WLD-9, WLD-11:** the human's: hop lanes each way are stacked. The assistant's: a pair is built whole or not at all. Before, 6 to 11 lanes a world went one way only.
- On screen, the human's: plain words in the menus and jobs; the shipyard shows by colour what can't be afforded and which ship is the player's; planets, gates and
  stations are small signs with a name only when near or pointed at, and the job's target stands out; big ships are seen from higher up; the view can be turned,
  with V or while docked to the road; a slower top speed sounds like one too, and engines less like a car's; following keeps closer to its place.
- Asteroids are solid where they're drawn. They were smaller than they looked, and a long ship's nose went into them.
- Rejected, the human's: changes to junction signs and to the map; for now, an exploration map.
- Measured over 8 worlds and five years, before and after: no check moved by more than worlds differ among themselves.

### 2026-12-26 · First sounds

- **SND-1 to SND-4:** the human's: sound effects for weapons, ships being destroyed, missiles launched and ships with hostile intent, and the ship's own speed,
  so that someone else can playtest. How each sounds is the assistant's, to be judged by ear. Music comes separately.
- The sounds are Kenney's, CC0, and what those lacked is generated (`sounds/README.md`). Godot comes with none.

### 2026-12-26 · Off the Lattice

- **WLD-3, WLD-4, WLD-6, GEN-3:** the human's: many more inhabited systems off the Lattice, fewer empty sectors, fewer systems with several
  planets. The assistant's numbers: 120 planets, two systems in three with one planet, half of all systems off the Lattice.
- **TRD-15:** the human's: a busy lawful system deals with pirates quickly, and pirates and patrols without a name fight to the death.
- **MSN-7, TRD-20:** the human's: big haulers get large loads that pay much more. Deadlines allow for open space, trading houses send
  loads up to a heavy hauler's hold and don't ask for a Lattice Drive, and bulk freight pays by the ton and the day.
- **MSN-7:** the assistant's: for a player with a big hold the Authority doesn't count the age of its prices against nearby planets. Without
  that, some worlds went months with little for a hauler; counted for no planet at all, every board was full.
- Measured on about 640 boards in each of two worlds, a heavy hauler's best cargo job, before and after: about 160 credits a day and
  750 to 850. It finds nothing to do on 2% to 7% of boards, was 31% to 39%.
- Measured over 8 worlds and five years, before and after: people 6% more, planets taken 72 and 90, sieges 97 and 124, wars 40 and 49,
  factions at the end 6 and 7, pirates 56 and 72, trading houses' runs 1,700 and 3,200. A house's run still loses its planet money on
  average, 550 credits before and 820 now. Planets off the Lattice keep their people but don't grow, and they're poorer and less happy.

### 2026-12-26 · After the first escort

- **MIL-30:** the human's: ships turn faster the slower they go, and pilots slow down to turn and speed up once they're facing. Fighters used to circle each
  other too fast to aim at. "Jousting" is fine, more of a dogfight better.
- **MIL-25:** the human's: height hardly matters when docking, and the ship moves up or down into its slot by itself.
- **MIL-30:** the human's: a shuttle carries less, 50 tons, was 150.
- **MSN-16, MSN-3:** the human's: carrying passengers pays about what cargo does and isn't always a rush, and a rush is a real one.
- **MSN-3:** the human's: the job board says which jobs take a Lattice Drive.
- **TRD-15:** what became of an escort is said plainly. The assistant's calls: traders wait for an escort who falls behind, and pirates see to the
  escort first.
- Measured over 8 worlds and five years, before and after: planets taken 76 and 66, population the same within 1%, characters who trade 974 and 1,008,
  bankruptcies 150 and 94, people moved by ship 126 and 183 thousand.

### 2026-12-26 · After flying the siege build

- **GEN-4:** the human's rule that the Lattice has one large loop, with dead ends and smaller loops, and no junctions at very sharp angles.
- **MIL-25:** the human's: towers on their own are only balls with guns, small and far apart, and batteries come out of the ground only in a siege.
- **MIL-29:** the human's: the shuttle is square and ugly, so it's plainly the starter ship. Small ships are seen from farther back, to show their size.
- Z lands, not L, so that it's in reach of the hand on WASD.
- On the map roads are straight lines again. In the Lattice the road can be seen to the end of the tunnel, and big ships ride high enough to clear it.
- For testing, the numpad has any ship and a million credits.
- Measured over 8 worlds and five years, before and after the new roads: sieges 116 and 96, planets taken 86 and 74, wars 47 and 37, factions at war 78%
  and 77% of the time. Trade, population and prices hardly moved.

### 2026-12-26 · Sieges on screen

- **MIL-10:** the human's design for how a siege plays, which settles OPN-4: big ships trade missiles with the towers from a distance, small
  ones go in close, the hurt go back for repairs, and the attackers have to open one side before they can bombard the ground.
- **MIL-10, PRD-21:** the human's rule that destroyed defences stay destroyed, and are put back by projects if the planet holds out.
- **MIL-12:** the human's standing rule that a planet's new holder gets a first level free. It now holds where there was none, too.
- **MIL-25:** each level is a tower on each side of the planet.
- **GAME_BUILD:** governing and becoming a fleet commander are a build of their own, the human's call: "this will be hard to get right first".
- Measured over 8 worlds and five years, before and after: sieges 110 and 132, planets taken 80 and 96, about 73% of sieges won in both.
- The assistant's calls: 60 days of work for a repair, a fifth of a ship's price to mend it from a wreck, small ships going back at 35% of their hull,
  how tough towers and batteries are, 20 ships of each side out at once, and mending the player's small ship beside a big one.

### 2026-12-26 · Twelve ships, and smaller fleets

The human's design, after flying through a big system and finding too many ships to make sense of.

- **MIL-30:** the twelve ships, two lines for merchants and two for warriors that meet at the warship. They replace four classes in three
  tiers. Bays let an armada travel as few ships and fight as many. Every ship but the shuttle has a missile or more;
  the human confirmed one for freighters too, though they give up the hauler's better weapons for their drive.
- **SYS-8:** the human's rules for what a captain buys next. A merchant has no more ships than its best one's tier, all alike; a
  warrior flies alone until it has a warship.
- **MIL-29:** a shape for each line of ships. The turret stays on top, and its gunner sees from well above it, both the human's word.
  Choosing mods, and each culture's own ships, are planned for later (OPN-49).
- Measured over 8 worlds and five years, before and after: 3.5 ships a character at the end, now 1.1; 7,000 ships in the world, now 2,200,
  for the same 2,000 characters. The old fleets came mostly from buying (1.7 at the start). Sieges 155 before and 110 now, planets
  taken 105 and 80, the biggest faction 57% of planets and 41%.
- The assistant's calls: the shuttle and warships have a drive; what each costs, carries and fights at; governors start with a warship, those
  with vassals a capital ship; those without a drive stay behind when an army takes the Lattice; only warships and capital ships are kept as
  prizes; a merchant's cargo ships are all of one line; one free hull for everyone who has lost theirs (CHR-16); bays open on their own;
  about half as much spawned traffic.

### 2026-12-25 · Ships built from parts

- **MIL-29:** ships are put together from sections, mounts and weapons, after the human's two sets of concept art: the first one's look and
  ships, the second one's modularity. Light weapons at half size are the human's pick.
- The assistant's calls, where the art and the rules differed: turrets stay on the ship's back, not the sides of the biggest gunship;
  freighters keep a light turret; Scout I keeps one gun, and an open mount beside it; the forward turret stands ahead of the
  launcher, so its gunner can see past it. Sizes, weapons and damage are unchanged.
- **OPN-49:** opened: choosing your own fit, and a ship builder.

### 2026-12-25 · The player's own pages, and following

- **CHR-17:** a character page with the job in hand, and a ship page, the human's idea. First versions. With them the job's text leaves the flying
  screen: it shows only what has to be done right now. The list of keys goes to a page of its own. Which keys open them (U, H, F1), what's on them, and
  that the game goes on behind them as it does behind the map, are the assistant's choices.
- **TRD-15, MIL-28:** close behind a ship they're escorting, the player can have their own keep station on it (F). The human: "slightly better if it's
  not perfect", so it flies with the player's own controls, looks only now and then, and drifts. It covers an armada the player serves with too.

### 2026-12-25 · Docking stations, and learning by watching

The human's design, with a sketch, after trying the ring of towers. It replaces the towers and the docking trial of the entry below.

- **MIL-25:** a planet's stations are docking stations with gun turrets, 2, 3 or 4 of them by the strength of its defences, and one fewer at a moon.
  The levels where the number changes, and the moons' one fewer, are the assistant's choice.
- **Every ship docks at one,** the player's and everyone else's. Nobody but an escape pod lands on the planet itself. The slowdown near the ground stays.
- **No how-to instructions on screen.** "L - Land" shows only when the ship can land. Pressed when it can't, L says why. The player learns by watching
  other ships do it, so there have to be plenty doing it: "watch other things and figure it out". It holds for the whole game.
- **MIL-28:** an armada gathers in a marked place, facing the way it will go. Standing by puts the player in it. Armadas of 50 ships may be too many to
  defend against; to be looked at with sieges (OPN-4).
- **Tab** also targets planets, moons, stations and gates. All show who holds them, their governor and faction. Planets add wealth, defences and exports.
- **Asteroids:** more than twice as many clusters, and every system has some.

### 2026-12-25 · Defence towers and docking

The human's design, after flying the landing zone: it was "way too far from the planet's surface", and "the gray edges don't really" make sense.

- **MIL-25, PRD-21:** a planet's stations are towers in a ring round it, at half the old zone's height. They mark the edge of its space.
  Placeholders until sieges (OPN-4). As many as the station level gives, never none; the numbers are the assistant's choice.
- **Landing:** the zone is a quarter as deep as it was, 100 m, and has no haze. It slows a ship as before.
- **Docking, on trial:** a ship lying broadside, close and all but still, can dock at a tower. It's the same as landing. NPCs don't do it.
- The game runs in an ordinary window filling the screen, not full screen, so it can be closed.

### 2026-12-25 · Time with an army

The last of stage 4 but sieges. The aim is the human's (`planning/GAME_BUILD.md`); how it's done is the assistant's choice, not yet confirmed.

- **MIL-28:** the player can sign on with an armada that's gathering, for its daily wage and a share of what it wins. They aren't a member of
  it: their ship fights on screen, not in the simulation's rounds.
- **MSN-17:** the player can take a planet's call for guards. Raiders come for its traders while they're there. Calls are rare, a few a year
  in most worlds.
- **WLD-15:** standing by in port, with an army or on guard, lets the days go by until something happens. The one exception to the stopped clock.
- **ARC-13:** an army hostile to the player sends out as few of its own as should be enough, one party at a time, and holds its course.
- **CHR-17:** nobody hires the player, or gives them a planet or a post, unless they ask. Governors were signing them on as commanders, which
  put them in a faction without a word.

### 2026-12-25 · Battles on screen

The aim is the human's (`planning/GAME_BUILD.md`, stage 4); how it's done is the assistant's choice, not yet confirmed.

- **ARC-13:** a battle of the simulation's in open space is fought out on screen when the player is near, and they can join either side. What's
  destroyed is destroyed. It takes one to three minutes where the simulation takes seconds.
- **MIL-18:** a player of no faction is owed for ships destroyed: by the side they fought for in a battle, or for a pirate by whoever holds the sector.
- **TRD-15:** some spawned traders have pirates on them when they turn up. Helping one earns goodwill, not money.
- **TRD-15:** escort jobs are for traders nobody knows, not the simulation's merchants, who almost never want one by their own rule (TRD-8).
- **PIR-23:** the player can hunt any pirate fleet the faction wants, whatever their strength, and is paid for what they destroy themselves.

### 2026-12-25 · The escape pod and saving

The start of stage 4. The pod is the human's specification; the numbers are the assistant's choice.

- **CHR-15:** the player flies the pod, guided as a missile is, at a speed between the fastest ship's and a missile's. The spec had "flies
  like a missile", with no number. It lands on a friendly or neutral planet, and can't use the Lattice.
- **CHR-18:** a pod shot down is death, and death goes back to the last landing. The game saves on landing at a planet and on leaving it.

### 2026-12-25 · Landing zones, rush jobs, bigger ships

From the human's second flight. The aims are theirs; numbers and how each is done are the assistant's choice.

- **Landing:** a planet has a zone round it with a light gray haze that slows a ship as it sinks. L anywhere in it opens the menu, the game
  goes on until the ship has stopped, and leaving puts you back where you were, facing the same way. Other ships land in the upper half
  of the zone, and slow and fade instead of flashing. The zone is 400 m deep, where landing used to start 55 m up, so there's time to slow.
- **MSN-3:** the time a mission allows shrinks as it waits, from 3 times a freighter's trip to 1.25 (0.7 for a border sweep), and it's a rush
  from halfway through its time on the board. The human: "a cargo ship will need to pretty much go straight there". Characters pass over
  jobs they're too slow for, and move on the moment one fails.
- **INF-9:** `scout.sweep_pay` 1000 → 750: scouting "might pay a little too much".
- **SYS-8, GEN-9:** merchants bought a fleet of eight freighter I before their first freighter II, so most named characters flew nothing else.
  Now a bold one wants a few big ships and a cautious one many small ones, and 35% of the bottom rung start with a fleet. Governors,
  pirates and anyone buying gunships still fill their fleets first.
- **Measured side effects of the three above**, 16 worlds against the same 16 without them, five years: the biggest faction holds 52% of
  planets at the end, from 38%, and about 70% or more in 7 worlds, from none. Pirates −23%, missions done −12%, trade profit −8%, population −5%;
  wars and captures unchanged. Which of the changes does it isn't known. The human: leave it until combat and sieges are in, which will change the simulation again.
- **OPN-28:** freighter II and III are 110 and 190 m long, gunship II and III 52 and 95 m, so that what's shot at isn't a speck. They handle
  as before. Shots hit the hull's real shape.
- The Lattice has two lanes each way, half as wide again as the three were. A docked ship changes lane once there's room.
- Enemy missiles guess at their target's lead and stop turning near the end: a scout flying straight is hit about 35% of the time (was 75%),
  one that turns late 10%, a freighter still about 90%.
- Tab takes the ship nearest the reticle, and names tell a character's own ship from their escorts.
- The map draws highways as curves. The game starts full screen in a borderless window.

### 2026-12-25 · A longer Lattice, and a map that zooms

The human found systems only seconds apart on the Lattice, exits too cramped to tell junctions by, and the map hard to use:

- The Lattice is a tenth of the map's size, not a twentieth, with interchanges and junctions at least 1.8 km apart. Ships go no faster,
  so trips take twice as long. That's the human's call: "even at half the speed the lattice is still incredibly faster".
- **TIM-4:** `travel.lattice_speed` 2 → 1 to match. Fuel for a trip, and how far across the map a tank goes, are unchanged.
- **DIP-1, FAC-11, MIL-11:** limits in travel days that stand for how near something is grew, to reach the same planets as before:
  `dip.neighbour_days` 3 → 5.2, `dip.border_days` 5 → 9, `armada.reach_days` 8 → 13.5, `fealty.threat_days` 10 → 15, `hire.range_days`
  5 → 9, `spy.range_days` 10 → 14.5, `value.protect` 0.1 → 0.06. Left as they were, wars halved (41 → 20 a world in five years, 8 worlds).
  With them it's 40, and battles, raids and trade are as before. Planets change hands more (65 → 102), population is 8% lower, and a
  quarter less trade is osmosis.
- A junction is where the map shows it. It used to be drawn at the nearest interchange, up to a sector from where ships met it.
- Junctions are lit blue and exits aren't; arrows on the road lead up to each. How it looks is the assistant's choice.
- The map zooms through four levels of detail, and names sectors on L.

### 2026-12-25 · Flying it: handling, gates and planets

From the human's first long flight. How each is done is the assistant's choice, in `WORLD_AND_TRAVEL.md`:

- **WLD-15:** 1.6 times the original speed, so a day takes 37.5 seconds. The human's setting: "feels pretty good for now".
- Acceleration is a share of top speed, less the bigger the ship: about three times what it was for small ships and twice for the biggest.
- Braking stops at a standstill, and reversing takes a second press. Speeding up from astern doesn't stop at zero.
- A turn costs up to a quarter of the speed and gives it back afterwards, shown on the speed meter. It used to be lost for good.
- The reticle eases to where the mouse puts it, and stiffens towards its limit instead of hitting it.
- Planets are a third of the size they were, and moons a little under half (smaller again below).
- Two lead-up frames before an entrance, none at an exit. A gate swirls only on the side in use; its back is blank.
- **WLD-9:** boost lanes are called hop lanes on screen. The simulation's rules for them are unchanged.
- Neighbouring sectors' planets ease to their true distance, in place of the logarithmic push, which made them swell at the border.

A second round, the same day:

- Planets are smaller again, 110 to 230 m in radius, and landing comes just above the surface.
- **ARC-13, TRD-15:** on screen only, each fleet flies its own line beside the straight way, goes round planets and stations, and lands
  at its own spot. A lead ship goes first, a freighter if there is one, with the rest strung out behind.
- Tab targets the ship under the reticle, whose name shows there.

### 2026-12-24 · Twice the speed

- **WLD-15:** the human, after flying it: "The game feels kinda slow but I don't wanna break the whole balance." The whole game runs
  at twice the speed: ships move and accelerate twice as fast, and a day takes 30 seconds.

### 2026-12-24 · Living space, built

Stage 3 of `planning/GAME_BUILD.md`. The choices are the assistant's, and not yet confirmed by the human:

- **TRD-15:** spawned traders, patrols and pirates near the player, with the rates given there. Real characters still fly among them.
- **TRD-15, MSN-10:** a bounty's targets come one at a time while the player is in its sector, and fight to the death.
- **CHR-17:** the player trades, buys ships, takes jobs and loses ships by everyone's rules. The identical ship after a loss is gone.
- **CHR-15:** the player's pod always makes it for now, to the nearest planet that isn't against them.
- **GEN-10:** the game starts on day 540, not 180. There are hardly any bounties or patrols to take until sectors get dangerous, after
  about a year and a half. The first launch takes longer for it.

### 2026-12-24 · Ships and characters on screen, built

Stage 2 of `planning/GAME_BUILD.md`, built overnight. The choices are the assistant's, and not yet confirmed by the human:

- **ARC-13:** every ship on screen is a character's. The prototype's made-up traffic is gone: about ten real fleets are near a gate at any time.
- **ARC-13:** a trip that's longer on screen than in the simulation takes longer there too, for fleets the player can see.
- **CHR-17:** firing on a ship makes its faction hostile until the player lands outside it.
- **OPN-28:** weapons, hull points and handling for the twelve hulls, with firepower following the simulation's combat power (`COMBAT.md`).
- **GEN-10:** the game starts on day 180, after the warm-up. The first launch takes some seconds longer; the result is kept.

### 2026-12-24 · The game flies the simulation's world, built

Stage 1 of `planning/GAME_BUILD.md`, choices made in building it, not yet confirmed by the human:

- **ARC-10, GEN-4:** each road is drawn alone, in its own space. Where three or more meet, the straightest two run through and the others end there.
- **GEN-4:** the Lattice is stretched where interchanges are too close for ramps (at least 900 m apart). Gates and bailing out still match the map.
- **WLD-4:** one exit and one entrance for each group, as written. The entrance has a frame for each direction.
- **GEN-3:** planets are drawn farther apart than the simulation has them.

### 2026-12-24 · Pirates stand and fight, and big factions lose more order, built

- **PIR-23:** a hunt pays by the share of the fleet destroyed, and pirates stand against worse odds once in a fight (`pirate.stand` 0.35). The human
  turned down half pay for driving one off: "That's the lamest mission ever."
- **PRD-22:** `civil.size` 0.004 → 0.006, after a world where one faction ended with 93 of 100 planets. The human: "Shoot yeah we have to."
- *Found:* 0.009 does no better than 0.006 and slows conquest.
- *Watch:* pirates who stand die off more, 52 a world from 81.

### 2026-12-24 · Pilots weigh danger, and hunters gather, built

The human wanted the mission failures explained before the game is built, then: "Let's put in your fixes and commit."

- **MSN-3:** a character weighs what it expects to lose in ships before it takes a mission. Passenger ships lost: 3%, from about 70%.
- **PIR-23:** a hunting party meets before it goes after a pirate fleet.
- **First build:** no differences between cultures, and no ship variety beyond the simulation's four classes in three tiers.

### 2026-12-23 · Balancing stops here, the game comes next

- **No more fine tuning for now.** The human: "if we spend a ton of time balancing the sim and then during game implementation we
  add/change a bunch of features that affect the sim the fine tuning will have gone to waste. I think the drivers and models are about
  right".
- **The simulation is the "real" game,** and the player experiences a small part of it that should run much the same way, though not
  perfectly.
- **Battles on screen don't have to match the simulation's in length** (OPN-23): three times longer is acceptable.
- Order of work, from the human: the map and Lattice, characters and ships, spawned NPCs, combat, sieges, all with placeholder assets.
  Then work on the feel, with the simulation changed to match. Drafted in `docs/planning/GAME_BUILD.md`.

### 2026-12-23 · Somebody goes to hold a restless planet, built

The human's answer to the planets nobody could hold, in place of a proposal to cap what contraband costs order: "Governors and
lieges of an undefended and unstable planet should want to get a presence there. If they can't go themselves then the planet should
post a "defend planet x for y days mission" accessible for allied fleets."

- **MSN-17:** its governor stays, its liege sends a fleet, and failing that a mission goes out to its faction (ECO-13).
- **"Allied" is its own faction,** and anyone in none, since factions have no alliances.
- *Found:* revolts fall from 72 to 23 over eight worlds, and no planet revolts more than 3 times, from 9. So contraband's cost in
  order stays uncapped.
- **About 3 revolts a world in five years is fine for now** (`civil.revolt` 0.6). The human: "I can live with this number for now."

### 2026-12-23 · Revolts three times likelier

- **`civil.revolt` 0.6,** from 0.2 (ECO-13), agreed with the human, for 5 to 10 revolts a world in five years. A conquest left with no fleet
  should be a real risk.
- **Giants of about 44 planets are fine for now.** The human: "If it feels off or keeps growing with other changes then we can increase
  the faction size penalty for order" (`civil.size`).
- `open` A few planets hooked on contraband can't be held by anyone: they make up over half the revolts.

### 2026-12-23 · Garrisons hold down a revolt, built

Against the revolving door the order round left (a few planets captured, revolting and captured again). Agreed with the human.

- **A capture sets order to 25%** and never lower than it was (PRD-22, FAC-10). It took three quarters of what was left, so a planet
  taken twice had nearly none.
- **A strong enough garrison stops a revolt,** by population, and a weaker one makes it rarer (ECO-13). Governors pay more to keep
  commanders on a planet that may revolt.
- *Found:* revolts over eight worlds fall from 408 to 13; the capture rule alone leaves 100. `open` How often a planet should revolt.
  Asking for 50 or 100 combat power per million people instead of 15 doesn't make it commoner; the weekly chance (`civil.revolt`) would.
- The human isn't worried about the extra smuggling for now.

### 2026-12-23 · Order: what holds a planet together, built

The human's design, in place of a proposal to cut a captured planet's income for a year.

- **Every planet has an order, 0 to 1, that multiplies its production** (PRD-22). Capture, pirate risk, contraband, a big faction,
  a big population, near enemies and weak defences lower it. Fleets there, strong defences, a leader of its culture and a new
  project, the constabulary, raise it.
- **Low order is what makes a planet revolt or turn pirate** (ECO-13), not a governor comparing incomes, and not happiness,
  which corrects itself.
- **Contraband costs order** instead of productivity directly (PRD-6).
- **Crowding costs order instead of happiness, and caps a population** (PRD-2).
- **Production never falls under 65% of normal,** so no planet starves by it.
- **Left as they were:** a governor who dislikes its lord changes sides (FAC-11), and a strong lord may rebel (FAC-20).
- `later` A leader of another culture lowers order.
- *Found:* giants shrink by a third. But a few planets are captured, revolt and are captured again, over and over.

### 2026-12-23 · Lords weigh strength per planet when they vote on war, built

- **A war vote compares strength per planet,** not whole factions (DIP-4), the human's call.
- **Rejected:** counting the strength of factions already at war with the target: coordinated wars are "a pain to support
  correctly". And reining giants in with pirates: pirates are for a world that's too peaceful.
- **Lone poor planets stay** (WLD-24): "They add realism and a starting point for a player that wants to build their own
  faction."
- *Found:* it doesn't change giants. Even with three or more enemies at once a giant takes twice what it loses, because
  its armadas reach a siege twice as often as those sent against it.

### 2026-12-23 · A ruined pirate gives it up, fleets take time to rebuild, and lone planets dig up raws, built

- **A pirate with no fleet, and no one to pay for a ship, starts over as an ordinary character** (PIR-24): "like a death
  condition". Reverses "piracy is terminal" (PIR-4) and takes away a pirate's free scout (PIR-16).
- **A beaten pirate's fleet is rebuilt a ship a week,** paid for when ordered, from two days for all of it (PIR-18).
- **More hunts for real fleets, and better paid** (PIR-23): wanted at a lower risk, for 25% of the fleet, from 10%.
- **A lone rich planet digs up a raw material,** not a finished luxury (WLD-24), and glassware is crafted again (PRD-19). If
  that doesn't suit, the human would remove them.
- *Found:* havens replaced under 1% of lost fleets; loot and the free scout did the rest. Safer lodes stay rich, and giants return.

### 2026-12-23 · A duty on rare luxuries, smaller bounties that get paid, and fewer deaths, built

- **Whoever buys a mined luxury where it's mined pays that planet a duty** (PRD-19), the human's call, for its defence and to
  keep supply short.
- **Pirates count as a threat** when a governor decides what to spend on defence (MIL-5).
- **A bounty is 12% of the ship's price,** from 25% (MIL-18). "Faction capitals need more money or bounties need to be lower."
- **An escape pod is lost one time in a hundred,** from one in twenty (CHR-15).
- **One or two rich remote planets a world** (WLD-24), from two.
- **Rejected:** a base price of 90 or 120 for mined luxuries: it brings one-faction worlds back.
- *Found:* planets change sides because their governors are owed bounties and refused help, not because their people are unhappy.

### 2026-12-23 · Pirate fleets on a payroll, fleets hunted down, and dear luxuries beside the enclaves, built

The human: "This should [produce] the effect of a rare and expensive but dangerous commodity, even more dangerous sectors
as the pirate planets are approached, and very dangerous pirate planets. Environmental story telling win."

- **The amount of smuggling is right,** the human says, so later changes hold to it.
- **A haven spends its money on its fleets:** it keeps its pirates on its payroll and buys them ships. Each week each of them
  stays home, patrols nearby or raids (PIR-22). Losing a fleet used to end its contract for good, so four raids in five were by
  pirates no haven paid or sent.
- **A faction hunts down a real pirate fleet** that raids its space, with a party of its own commanders (PIR-23).
- **A lode's luxury is dug up finished,** with no raw brought in, and has twice the base price (PRD-19). Its makers ask more
  for it and make less when it doesn't sell.
- **It counts as two luxuries toward happiness.** The human: "both makes them worth more risk for other traders and even
  without shipments coming in gives the planet itself 2 luxuries". Smuggling held.
- **A haven pays to replace a destroyed fleet** (PIR-18), so hunting one hurts. It was free.
- **Lodes are a natural target, not the only one** (PIR-16): they're rich and near.

### 2026-12-23 · Merchants smuggle, and the pull toward a giant starts earlier, built

The human: "Maybe actual merchants need to turn pirate? We need there to be real distribution within the games mechanics."

- **Bold independent merchants trade contraband on their own account** when it pays better than honest trade (PIR-21).
  They stay merchants in lawful eyes, with escorts and the Lattice.
- **A planet's people put contraband by, and pay less the more they have** (PRD-6). At a fixed price every bold merchant
  dealt in little else.
- **The pull toward a giant starts at 1.1 times the next faction's strength,** from 1.5 (DIP-8). It's as slight as before,
  but it had been near nothing until a giant had all but won.
- **Rejected:** lords of different factions joining one armada against a shared enemy: too complex when one makes peace,
  and odd to look at.

### 2026-12-23 · Smugglers get safe passage, and a giant draws its rivals, built

The human, on one faction swallowing the map: "It's an ok ending but not in 5 years, maybe 30+ years… these
corrections can be very slight." On smuggling, down by nine tenths: "I think this is too steep of a drop."

- **No pirate attacks someone on a run for them** (PIR-10). They had been: accepting sets the relation to neutral, which
  fades below it at once, so pirates shot most of their own smugglers.
- **One look a trip on the Lattice** at contraband, with a small chance of being caught (PIR-14).
- **Lords lean toward war with a faction far stronger than the rest, and away from war with each other** (DIP-8): the
  threat term foreseen for CHK-30b, not an alliance.
- **Planets changing sides as often as they're conquered** is left as it is for now.
- *Not done:* better pay, contraband by osmosis, or more happiness from it, until the human has seen the numbers. The
  happier people are the less contraband they want, so the last would lower demand.

### 2026-12-22 · A few large factions, pirate enclaves, and a reason to be alone, built

The human: "There should be less single planet factions, less 2 to 4 planet factions, and the large factions should
as a consequence be larger… there will need to be more wars between large factions. This gives the kind of war of
roses/bannerlord feel I'm looking for."

- **Pirates start in enclaves** at the map's edge behind blank sectors, each with its own luxury mined only beside it,
  on the lawful side (WLD-23). They can be conquered, but it's unlikely to be worth it.
- **An independent has a reason:** pirate, remote and rich, or remote and poor (WLD-24). Five cultures, six starting
  factions, and some systems of two cultures (WLD-16).
- **A planet that leaves its lord joins a neighbouring faction** unless it can stand alone, and small factions ask to
  join larger ones (FAC-11, FAC-24). Grudges are governors', never planets'.
- **A planet turns pirate only where pirates are stronger than its faction** (ECO-13).
- **Unnamed pirates** may take a merchant in a risky sector (PIR-20).
- **Poor means against the typical planet** (FAC-15). The old fixed bar counted 94% of vassals as poor. Limiting how
  often they could ask was rejected: the human, "you are covering up a symptom."
- **Lords vote for war more readily:** `dip.declare_threshold` 0.3, from 1 (DIP-4).

### 2026-12-22 · Lords vote only for wars they could win something in, built

Changes DIP-4. The human, on wars where nobody raises an armada: "this is a killer for the game experience."

- **A lord judges a war by the reckoning it raises an armada with:** a planet it could take, with who'd come and
  what it has saved, that's worth the wages. Or raiding, for less.
- **Strength, full treasuries and idle commanders no longer carry a vote alone;** they make a lord keener on a war
  it has a reason for. Big factions had been declaring on lone planets just for being stronger.
- **The bar is lower (1, was 1.5) and targets count three times as much (0.15).** At the old bar there were too few
  wars; at 0.5 there were more, but captures didn't hold.
- Wars with no armada: 70% before, 20% now (MS-8c). The human is happy with about three sieges in four
  succeeding; it's 65% with this.

### 2026-12-22 · Captured planets hold: walls, cover, and armadas that turn back, built

Changes MIL-10, MIL-11, MIL-12, MIL-26, MIL-28, DIP-4, PRD-21. The human: "We need to solve both holding
captured territory and length of war."

- **A captured planet keeps half its stations as well as half its planetary defences,** rounded up; the
  stations left are whole. This reverses the earlier rule that stations were all lost.
- **Outmatched defenders shelter under the planet's defences and take low losses at first,** then come out to
  fight once enough have come to win. A fleet too big to fit under the walls is in the open. Chosen over a
  fixed minimum length of siege.
- **Helpers go straight to a besieged planet** instead of gathering for three days.
- **An armada may turn back to save a planet, its leader's choice.** Saving one pays what taking one does.
- **Leaders count armadas covering a planet, and one short of strength can wait up to two weeks more.**
- **A lord votes for a war it has saved enough to win something in, or can raid in.** Turned down: a vote
  only where somebody would lead an armada.
- Held a year: 8% of captures before, 57% now, and half as many wars (MS-8c).

### 2026-12-22 · Declared wars get fought, built

Changes MIL-28, DIP-3, FAC-23. The human: "What are fleets doing if they're not fighting in war? That's
kinda their basic purpose."

- **A leader counts on everyone who'd take its wage, and stops hiring at 1.25 times the strength it
  planned for.** It used to count on half, see most targets as too strong, and then fail to pay the
  crowd that came.
- **The faction's treasury pays half an armada's wages against an enemy.** Half and not all, so a leader
  still risks its own money; paying all left more bounties unpaid.
- **No peace talks while either side has an armada out against the other.**
- Captures went from 330 to 1,349 over the same eight worlds. Most don't last: holding what's taken is
  next (MS-8c).

### 2026-12-22 · A faction has a treasury of its own, built

New rule FAC-23; changes FAC-21, MIL-18, DIP-3, DIP-4. The human: "War is at the faction level… This is
what should dictate wars not planet treasuries."

- **The faction tax fills it, and it pays bounties, capture bonuses and peace,** and grants once they're
  built (ECO-20). A capital's own taxes and tribute stay with the capital, for its projects and armadas.
- **The capital pays the tax too,** at the same rate as everyone.
- **How full it is votes on war and moves the price of peace.** A governor's own money no longer votes.
- **The tax is 15% by custom (was 10%) and a bounty 25% of a ship's price (was 50%),** so that most of
  what's owed can be paid. Once the treasury is full at peace, the tax falls.
- **Tried and dropped:** a vote three times as strong (`dip.w_treasury` 3). Full treasuries voted for
  twice as many wars, and in 9 out of 10 nobody raised an armada.

### 2026-12-22 · Insurance pays about what it takes in

The galaxy run showed insurance paying out far more than its premiums (CHR-21), over half of all
the growth in money.

- **The payout falls from 50% to 35% of a ship's price** (`ship.insurance_payout`). In years 3 to 5
  the premiums would have covered 34% to 37%.
- The human: "what we need is a roughly equal distribution of roles and power for characters". This is
  the main lever on that, and may move again with other changes. A payout that balances itself is an
  open idea.
- **Faction break-up stays as it is for now.** The human: splits "should happen but not often", and the
  cause is too little conquest: a faction that splits should be weak and its pieces conquered, and one
  that wins or strikes a weak enemy should "take and hold territory".

### 2026-12-22 · Armadas, part 4: defences cost a straight line, built

The human: "They should scale linearly, but it sounds like that line needs to start lower and be
steeper based on your findings." `proposed`.

- **A level of defences costs 30 days of work, + 270 for each level the planet has** (PRD-21, MIL-25),
  was 180 × 1.5 for each. The first is up in about 11 days, before the armada leaves (MIL-12).

### 2026-12-22 · Armadas, part 3: they cover what they took, built

The human: "The fleet will stay in the area for some time (maybe 1-4 weeks dependent on the value of
the planet captured with some random variance) to help defend as part of normal siege. it's also a
good way to catch stray defenders who arrive too late." Save version 59. `proposed`.

- **An armada stays one to four weeks at a planet it took,** longer for a richer one, whoever the
  planet went to (MIL-12). Replaces the leader weighing it a week at a time (`capture.hold_days`).
- **Relief that comes after the planet has fallen is fought there** (MIL-12); it used to turn round.
- **Rejected:** a planet's new lord taking over the armada's wages: clunky, and it may be far away.
- **A siege goes one round a day** (MIL-10), a fix: after beating off relief it went two.

### 2026-12-21 · Armadas, part 2: they stay together, built

The human: "the Armada mission should bind the other fleets to the Armada Commander until the
commander is done paying them, not when the planet is taken." Save version 58. `proposed`.

- **An armada stays together after a capture** while its leader pays it: on to the next target, or
  holding what it won a week at a time (MIL-28, MIL-12). Replaces a fixed 30 days' garrison.
- **Industry gives 3% a level, a new capability 12 points** (PRD-21), were 2% and 10, so the
  heartland outgrows planets worn down by war.
- **Tribute and faction tax take no more than the payer holds** (ECO-19): a fix; treasuries could dip below zero.
- **Open:** captures haven't fallen overall; how a faction fortifies a planet it has just taken (MIL-12).

### 2026-12-21 · Armadas: war moves to whoever leads it, built

The human: "Governors should lose money through military action… any fleet commander could do
it." Save version 57. `proposed`. Measurements in milestones.md, MS-8c.

- **Invasions are armadas** (MIL-28): a fleet's owner hires others by the day out of its own money
  and leads them. It goes straight for a planet or takes its gate first, whichever looks better.
  Replaces planet-funded campaigns (MIL-9), objective purses (MIL-2), hiring for a war (MIL-22,
  retired) and loans of commanders for an attack (MIL-3; relief loans stay).
- **The root owes a bonus for a planet or a gate taken** (MIL-18), besides kills and plunder.
- **The armada's leader stands in the vote** with a bonus, planet or not (FAC-18, FAC-8).
- **Commanders on a payroll may patrol, join armadas and answer other planets' calls** (MIL-2,
  MIL-26); a besieged planet hires help by the day from its treasury.
- **All treasury money above the reserve goes to projects** (PRD-21), at war too. To watch: whether
  planets reach tier 5 on most projects.
- **Fleets hold 8 ships** (MIL-28), was 4: the human's limit, for what the game can run.
- **A governor's share is 15%** (FAC-21), was 5%, and its own money votes for war (DIP-4).
- **Defences are four times stronger, cheaper to repair, and start at five levels** (MIL-25), and at
  war a commander is worth the planet it helps keep (MIL-6). Without these, fleets of eight took
  almost any planet alone, 300 to 1,100 planets fell a year, and the galaxy shrank.
- **Open:** a few planets change hands over and over (MIL-12).

### 2026-12-20 · The price round, one planet and two: built

Save version 55. `proposed`. The galaxy step is next (MS-8b).

- **Prices come from the citizens' stock and money** (PRD-10, SYS-3); the till, its cash rules,
  the discount and the dock sale are gone (ECO-17), with nine tunables.
- **Inputs aren't capped at what they make** (PRD-10): labour leaving unprofitable work does it.
- **Leisure's worth follows the citizens' money** (SYS-2), like every price.
- **Crowding costs happiness, not food** (PRD-2), and growth follows happiness. Save version 56.
- *Rejected:* characters paying living costs to the port they're in, to move their savings back
  to citizens (REJ-47).

### 2026-12-20 · The price round: back to basics, agreed

The human: "it seems like it's a pretty terrible system. And it doesn't really reflect
reality that well." The economy's core is rewritten and the rest of the overhaul kept.
`proposed`, to build: one planet first, then two, then the galaxy.

- **Two purses** (ECO-17): the market's own cash and stock go; citizens own the goods and the
  money. *Rejected:* a market with money of its own, limited or not (REJ-46).
- **Price is what the next unit is worth to citizens, times their money** (PRD-10), from one
  stockpile (PRD-20). Every luxury is worth the same.
- **A production tax of 15% of the surplus** (ECO-18), needing no sale. The human chose 15
  over 10: governors "do more exciting things with money than citizens."
- **The 5% tax on merchants stays** (ECO-3), kept very small.
- **No base operating costs for now** (ECO-4), and new money goes to the citizens (ECO-1).

### 2026-12-20 · The market overhaul, stages 2 to 4: built

Built straight through, to be judged together. The human: "I honestly don't think there's
much value in evaluating what you're building until we have those first 4 steps all built."
Save version 54. `proposed`.

- **A governor turns pirate when it pays better** (ECO-13), from what it has heard;
  contraband is habit-forming (PRD-6). Misery alone no longer turns a planet.
- **Projects** (PRD-21): the governor picks the one worth most for its work, the steward
  puts in 30% of what's left after bills. Defences are levels, paid for once, and parts
  go only on repairs (MIL-25); the capital's triple defences go.
- **People move only by ship** (MSN-16), with their money. Planets no longer post runs for
  passengers who aren't simulated; errands (MSN-14) still do.
- **Trading houses** (TRD-20) charter captains and bring a return load.

### 2026-12-20 · The market overhaul, stage 1: money, built

Three purses, the levy, new money per head, market tills, the household stockpile and no
debt (ECO-1, ECO-17 to ECO-19, PRD-20). `proposed`. 8 seeds, 5 years:

- **Running costs 250 → 100** a thousand a month, no flat part: they were more than the levy.
- **Citizens pay on the dock** for luxuries the till can't cover. Before, a quarter of
  markets had no cash while their people held weeks of income they couldn't spend.
- **A market stops buying what it has a glut of.** One in five ran short of cash, mostly
  small extractors whose tills paid for output nobody came for. The rule took that to 6%.
  *Rejected:* a treasury that tops up its market (the human: "we are getting back to loan
  territory"), loans between planets or from a central bank, and prices that fall with
  the till.
- **No levy ceiling,** on trial: it left the biggest capitals with nothing.

### 2026-12-20 · The market overhaul, planned

Answers the peace sweep: one purse did three jobs and money had nothing productive to buy.
The human: "I have no issue overhauling things if that will build a better system." Built in
five stages (MS-8b). `proposed`.

- **Three purses** (ECO-17), new money into markets per head (ECO-1), a levy on value added
  (ECO-18), a household stockpile of luxuries (PRD-20).
- **No debt for anyone** (ECO-19), no lending. *Rejected:* unpaid dues as a cause of piracy;
  they'd almost never go unpaid.
- **Piracy is the governor's choice** when it pays better (ECO-13), fed by a contraband
  habit (PRD-6). *Rejected:* misery alone (an unhappy planet shrinks until it's happy) and
  the rate of population loss (it hits the best connected planets hardest).
- **Projects** (PRD-21) and built defences (MIL-25). *Rejected:* a payback limit on
  investment; an edge also wins customers and lets a planet switch goods.
- **Migration by ship** (MSN-16) and **the trading house** (TRD-20).
- **Help is a lower rate or the capital's grant** (ECO-20); patronage (FAC-7) goes.
- **Politics and war:** resentment that builds (FAC-22), weariness from the economy and
  payments as a share of income (DIP-3), any free commander may answer (MIL-26), starving a
  planet out (MIL-27).
- *Rejected:* deposits that run out, "a balancing nightmare".

### 2026-12-20 · The siege, peace, wealth and tax rounds

Four rounds on why wars between factions rarely took anything and why capitals were broke.
Save version 51. Runs are 8 seeds × 3 years. `proposed`.

- **Sieges last days** (MIL-5, MIL-10, MIL-12): two layers of defence, stations then
  planet, worn down by the odds at `defence.pace`; rebuilt with parts; a tenth kept at
  capture. The human: "planetary defenses have more health and less damage, and vice versa
  for stations." Four paces run; 0.25 by default, a median of 5 days to capture against
  1.1. Planets far from the Lattice are harder to take, not easier: the attacker's slow
  approach is seen.
- **Peace has a price** (DIP-3), replacing the suing score and the winner's hope. The vote
  first made the long wars; the human wanted results to, so its weight fell and planets
  taken keep a war going. The side declared on has no vote term: "they most likely never
  wanted the war so it's a pointless vote".
- **Capitals hold harder** (MIL-5): three times the planetary defences for a root with
  vassals, never for an independent. Every statistic now splits the two.
- **A system broadcast** (INF-8): warnings before a siege rose from 8 to 13 at capitals
  and 16 to 29 at vassals. Warned vassals are relieved in 52% of sieges, unwarned in 1%.
- **Saving for war** (SYS-5): 12 months at peace, the reserve at war, campaigns paid like
  defence. Wars between factions with a planet besieged: 10% to 48%.
- **Instant taxes with norms** (FAC-6, FAC-21, SYS-11). The human: "let's just have instant
  taxes", "the planet needs to use whatever's left over as its budget". The faction tax is
  on. Rejected on the way: a weekly rate-setter that judged what a planet could pay.
  *Added beyond the design:* a root checks its members' loyalty before raising, since
  without that defections went from about 110 to 1,080. With it there are 242.
- **Known problems, left for the market overhaul:** capitals still hold less than mid
  lieges; the faction tax never leaves its norm; ceasefires are sized beyond what the
  payer's root can pay; and with wars off the capital's take rises with the tax all the way
  to 50%, so lower taxes don't grow the realm.

### 2026-12-15 · The deposit round: rare luxuries are mined; exotics removed

The human: "the only tradable resource [should] be what is mined. You can consider this
as one step to extract and produce a resource. The rich worlds of course should be war
targets, and liege lords that have them should spend more resources defending them…
Your other questions are tuning questions, you should run multiple versions". On the
results: "Rich worlds defend themselves well … actual war targets are opportunistic, and
this is a sign of the simulation working well." `proposed`.

- **Mined luxuries** (PRD-19, GEN-6, `good.<lux>.deposits`): amber, perfume, crystal and
  glassware come from 2 deposits each, extracted and finished in one step (perfume with
  volatiles, glassware with silicates), placed on extractors, the fringe first. No other
  planet makes them. Chosen from a sweep of 1, 2, 4 and 6 mined × 1 to 4 deposits: four at
  two makes deposit worlds the richest and luxuries carried three times as much, for −8%
  of people.
- **Exotics removed** (PRD-13): resonators are now metals and rare earths, essences
  silicates and volatiles; `gen.fringe_raw_mult` goes with them. Save version 50.
- **Half as many manufacturers** (PRD-17, `gen.role_make` 0.5): with four mined,
  manufacturers fell below extractors a head; halved, they earn the most again (83 against
  61 and 60), toward the human's hierarchy of extractors weakest and makers of luxuries and
  parts strongest.
- **Rich worlds aren't the targets, and that's right.** They buy 1.5 to 3× the static
  defence and more commanders; attackers find them the best plan but can't fund the purse.
  Uncapping the purse (a probe) made them 20% of marches and doubled captures; the human
  chose the behaviour as it is. Still missing, in the human's words: "planets far from the
  lattice would be easier to take because they're harder to reinforce." Sieges take a
  median 1.1 days and relief almost never arrives, so there's no race yet; the siege round
  is next (MIL-10).
- **Fixed:** fuel rushed from the Authority's depot was booked as consumed though it never
  was stock, so the goods ledger didn't close (CHK-7).

### 2026-12-14 · The amber and guess rounds: experimental switches, off

- **Guess round** (SYS-7, INF-5): the Trade Authority is the merchants' guild; faction
  planets may sell price data to non-members, maybe free to members (not built). Built off
  by default: `merchant.choice_band` and `merchant.guess_fetch`. The guess brought
  merchants to the fringe but cost goods carried and bankruptcies; unvisited network
  planets were bankrupt, not unknown.
- **Amber round** (PRD-2): `good.<lux>.potency`, 1 by default. Amber at 3 was carried two
  and a half times as much, but the fringe's exotics stayed at the floor; this led to the
  deposit round.

### 2026-12-13 · Sworn scouts

The human, on hired scouts turning neutral the moment a sweep ends: "Does it make more
sense to pay less for the missions but have the planet pay a retainer to keep the scout as
part of their military. Then the scout would be available while not on a scouting mission
to potentially stop ambushes and could be used to defend the planet. the retainer would be
under contract of a minimum length". Settled: half the sweep pay for a sworn scout; a
3-month term; the board stays for "mercenaries and dedicated soldiers"; "any planets will
want scouts to inform on the war effort during war"; a hired mercenary scout counts as its
employer's while on the sweep. `proposed`.

- **A sworn scout** (INF-9, SYS-15, SYS-5): a planet that believes it's at war keeps one,
  the fastest armed candidate who takes it, on the stipend for its fleet's power (MIL-2).
  It serves `scout.term_months` (3) at least, then is let go at peace or in debt. It
  defends at home and may answer an alarm, but isn't raided out, lent or mustered, and it
  buys scout ships. It has first call on its planet's sweep each week, at
  `scout.sworn_share` (0.5) of the pay, with no limit on how far; when it's away the board
  gets one within reach.
- **A hired border scout is its employer's vessel during the sweep** (INF-9's "a vessel of
  its faction"; before, one-job scout contracts made no member).
- **Commanders' terms are unchanged:** a hire's signing bonus already buys a 12-month term
  (MIL-23), found while building this. A shared 3-month term was tried and dropped (REJ-45);
  the human: "commanders are longer term investments".
- **Measured** (8 seeds, 3 years, against the sweep round): about 132 scouts hired and 100
  let go a world a year, about 94 serving a world at the end; 771 sworn sweeps a world a
  year. Threats seen +71% (414 against 242), enemy armies brought home +10%. Fighting rose
  in all 8 worlds: battles +43%, raider attacks +50%, escapes +52%, prizes +28%, mean risk
  +32%, pirate raids +31%. Traced: 62k of 233k open-space battles involve a scout, nearly
  all raiders attacking one (33k freelance, 29k sworn), which the escapes fit (scouts are
  the fastest hulls). Merchant profit +8%, the rest
  within noise.

### 2026-12-13 · The sweep round: a border scout sweeps enemy space for a flat fee

The human, on the scout's 300 a day: "how does that work for a player? and the incentive is
off, in reality a scout should want to return immediately if it sees a fleet". A fee plus a
reward per army reported was built first (the scout round, never committed): 139 armies
reported in 8 worlds over 3 years, so most scouts earned only the fee. Then the human:
"Maybe scout missions should be to 2 target sectors and back or first contact of a hostile
enemy fleet? … Mission pays the same whether a fleet is found or not. If a fleet is found
it's more risk for the character but also more money per time spent because they end the
main early. Pay is based on the number of sectors traveled for the full sweep. It's assumed
lattice isn't used because it won't work in enemy territory." `proposed`.

- **A border scout's sweep** (INF-9, SYS-15): through the two enemy-held sectors nearest
  its planet (centres within `scout.sweep_reach`, 3 sector widths) and home, all in open
  space with no stop. `scout.sweep_pay` (1000) per sector width of the whole loop, found
  or not: 300 a day for a tier-1 scout ship (0.3 sectors a day). At its first enemy army,
  before its last leg, it heads straight home. Only armies end it: enemy patrols are
  nearly always in their own space, and ending at one would tell the planet nothing. A
  hull without a Lattice Drive may fly it. The news goes to the planet that paid ("It paid
  for this information").
- **Measured** (8 seeds, 3 years, against the alarm round): scout missions take 13 days at
  the median (was 4.4); about 114 characters a world are scouting at any time (was 45);
  scout missions taken −17%, failed −59%. Enemy armies brought home: 602 (139 with the
  news reward), about 25 a world a year; 378 sweeps cut short by one. Threats seen −17%
  (the same as with the news reward). Also: mean sector risk −15% (lower in all 8 worlds),
  pirate raids −25%, battles −10%, war raids −10%, gates dark −15%; merchant profit −4%,
  bankruptcies −19%. Not yet traced.
- **Also settled:** a failed alarm isn't posted again ("median 36 hours feels very
  fair"; a large payment for a made-up fleet after a long darkness is a possible later
  step), and the 31% rise in pirates stands ("they aren't very good pirates if they
  aren't annoying").

### 2026-12-12 · The alarm round: a flat fee to reopen the gate, hired patrols, rules of engagement

Measured: patrols didn't shorten dark spells. Asked whether alarms should pay more, the
human: "if it's a starter mission how does a higher rate make sense? The reason it's
attractive is it's low risk and the amount of time required to complete it is low." Then,
on learning it paid by the day: "that's sorta silly for this scenario since it has an exact
goal of 'reopen the gate' and is less than a day's travel away in a lot of scenarios", and
"maybe a flat 500 to reopen the gate would make sense?" `proposed`.

- **A flat `security.alarm_pay` (500)** (WLD-9, SYS-19), not growing on the board. The job
  ends when the gate lights: the alarm comes off the board and its patrol heads home, paid
  if the gate is lit when it lands, failed if not. `security.alarm_days` is now the most it
  waits at the gate.
- **Weighed as the trip it is:** out to the dark gate at the fleet's own speed, an hour
  there, back by the relit lane.
- **Posted at once, and the holder's own after two days** (WLD-9): `security.alarm_hours`
  0 (was 12); untaken `security.alarm_send_days` (2), the holder sends its strongest
  sworn commander at home, on its stipend. The human: "The planet is notified right away,
  posts a missions, and automatically sends someone after 2 days." This narrows REJ-41
  (governors ordering commanders onto missions) for this one job, on the human's word.
  Asked whether the alarm should say how strong the ambusher is: "too hard to use
  information system for ambushes".
- **A hired patrol is its employer's while on the job** (MIL-13, SYS-14): a Security
  contract makes a member, and taking it tells the patrol whom its employer is at war
  with. Measured first: half of all alarm patrols failed, sitting beside a war raider
  they never attacked, since independents only fought pirates. The human: "it will have
  alignment with the employer, so they will be considered as hostile."
- **Rules of engagement** (MIL-13, SYS-14): the human, on learning none were specified:
  "if relatively equal strength they both fight (so even 3 fighters might engage an enemy party of 4 fighters for instance). faction aligned fleets are more likely to stay and defend a faction territory as are ships that are slower (judged by the slowest ship in each fleet since this will often be the most expensive). there are a few modes - attack, retreat which they move backwards but still try to shoot enemies, and rout where they stop attacking and only focus on running." Built as a stand point
  (`combat.stand` 0.7, shifted by risk tolerance, `combat.home_bonus` and
  `combat.slow_bonus`), a rout point (`combat.rout` 0.4), retreat fire and escape shares
  (0.5, 0.5); the attacker uses the same test to start a fight. Replaces the battle
  retreat rule and its flat 20% retreat loss. Army decisions and hunts keep the old rule.
- **Measured** (8 seeds, 3 years, against the boost lane round's defaults): median dark
  spell 159 h → 101 h; alarms taken within a median 36 h (was 72); of those finished, 578
  done and 726 failed, 474 of them waiting out the hold beside a raider the patrol
  wouldn't take on; the holder sent its own commander about 5 times a world a year.
  Pirates +31%, pirate raids +42%, fleets run down +74%, prizes +19%; merchants net
  92k each a year (was 98k), ships lost +9%. Wars 119 (was 124).

### 2026-12-11 · The boost lane round: gates farther out, boost lanes across, ambushes switch them off

Asked to try gates 0.05 from their planets for the player's ease of travel, the human
instead: "We have mini transport that shoot the ship at high speed from the exit gate to
the planet and from the planet to the entrance gate. What if we have larger distances, but
these speed up gates can be taken over by pirates or enemy armies, this would be part of
the act of setting up the ambush." Then: "They won't have static defenses … just by being
in their presence an ambusher can deactivate them"; a ship on one is "nearly impossible to
target"; deactivating puts the ambusher "at negative relation with the nearby planet, who
after some time would dispatch a defensive patrol" ("a pretty cool short mission for
characters early on the warrior path"); "This doesn't shut down the lattice gate"; a
merchant caught "will either stay and fight if it judges its defenses are good enough or
try and run back to the lattice"; gates a median 0.2 out ("unless it's somehow
problematic for the sim then this is what we will have to go with until I get a chance to
test this"). All `proposed`.

- **Boost lanes** (WLD-9, SYS-19): each way between a gate and each planet of its group,
  at `travel.boost_speed` (2) whatever the ship, safe from attack. Simulated now (ramp
  boosts were rendered-only).
- **Dark while an ambusher holds station** within detection range of the gate; a dark lane
  is flown in open space at the ship's own speed.
- **The alarm** (MIL-5): dark `security.alarm_hours` (12), the holder posts a patrol of
  `security.alarm_days` (3) to the gate.
- **Raiders and patrols wait at the gate** (MIL-15).
- **Gates a median 0.2 out** (WLD-4, GEN-4), was 0.08.
- *Build choices, not yet confirmed:* in the sim the boost covers the whole stretch;
  only raiders holding station switch lanes off (passing ships don't); every planet of a
  group gets its own lane; a merchant that escapes carries on along its route rather than
  turning back to the Lattice; in the sim only pirates and enemies at war raid, who are
  hostile already, so no separate opinion hit is modelled yet (it matters for the player).
  The human, on these: "Lattice Hop should have a gap at both ends that is actually
  significant enough to be represented in sim. I don't want any trip to be completely
  free of risk. Otherwise the choices are solid." So the rest are confirmed.
- **Measured** (runs/fx6, 8 seeds × 3 years; lanes off = no lanes and gates at 0.08, which
  matches the escape round's runs). A first lanes-off run was broken: with
  `travel.boost_speed` 0, trip times were 0 ÷ 0 (fixed, with a test). Lanes on against off:
  a merchant's net −33% (prices −18% as quicker trips even out markets; ships lost −32%),
  pirate raids and loot about −45%, bankruptcies −38%. Pirates ×2 still cost merchants
  26%, no protection 22%. About 71 gates go dark a year (median spell 6.6 days, a tenth
  over 44 days as war raiders take turns at a gate; about 3 dark at any time). The alarm
  patrols didn't shorten the spells: a raider beaten in a fight went back to its post.
- **Wars rose 52%** with the lanes on (153 a world-year against 101), cause not traced.
  Left for the "too many wars" item. After the gaps and the raider's retreat below it was
  116 (runs/fx7).
- **The human's answers:** a raider driven off gives up and goes home ("Yes"); "reduce
  background trade to help merchants a little bit"; "Small war parties can do this as a
  way to make quick cash. It's ultimately a losing strategy because reinforcements come out
  of the gate right next to it. Larger war fleets should target the gate itself as a
  blockade, which is also a good strategy to siege the planet if they don't have enough
  force to immediately overwhelm the planet" (MIL-15; the army planner already chooses
  this way, MIL-17).
- **Built:** gaps of `travel.boost_gap` (0.02 sector widths) at both ends of every lane,
  open space at the ship's own speed (WLD-9, SYS-19); a raider that retreats heads home
  (MIL-15); `osmosis.rate` 0.2 → 0.15 (SYS-6). Runs/fx7: with the gaps and the retreat, a
  merchant's net 79k a year (was 73k); at 0.15 it is 98k, at 0.1 122k (the escape round's
  was 107k). 0.15 is the default, as "a little bit"; background trade's share falls from
  71% to 67%. At 0.1, no protection costs merchants 19%; pirates ×2 or none move a
  merchant's net under 10%, as prices take in the risk (as in the escape round).
- **Fixed on the way:** a merchant carrying the Authority's load that took loot of the
  same good lost it on delivery, unbooked (the whole hold was emptied); only the load
  comes off now (MSN-7).

### 2026-12-11 · The escape round: speed decides who gets away, disabled ships are prizes, gates set back

The merchant tests found that a beaten merchant nearly always retreated with its cargo:
raids took about 0.1% of what merchants carried, so neither protecting merchants nor
attacking them mattered. The human: "merchant ships are generally the slowest … So the
chance for escape should be very low … Small combat ships move fast. Large combat ships
(capital ships from large fleets) and small merchants move medium speed. Large merchants
move slow speed. Chance to get away from losing combat is heavily affected by speed."
All `proposed`.

- **Escape by speed** (MIL-13, SYS-14): a retreating fleet gets away with (its speed ÷ the
  fastest armed pursuer's)^`combat.escape_power` (3), at most 1. One that doesn't stays in
  the battle and tries again next round. A merchant and its escort run together.
- **Speeds:** scout 0.3, gunship 0.25, freighter 0.15 (were 0.25, 0.18, 0.12; courier
  stays 0.3), and `ship.tier_speed` 0.8 (was 1.05), so bigger hulls are slower.
- *Kept:* cargo is still lost only with the fleet (`combat.cargo_destroyed`); being run
  down is what loses it, not a separate rule.
- *Fixed:* an escort whose merchant died mid-fight was stranded in open space; it now
  goes back to where it last landed. A character with no ships always gets away (it had
  made a battle that never ended).
- Then, with escape alone changing little (about 1 trip in 85 attacked; most attacked
  traders were fast scouts), the human: raiders should lie in wait on the open-space
  stretch between a gate and a planet, gates should sit a little farther out, and
  "let's try to make attacking traders more lucrative or this isn't meaningful": a
  "chance to disable ship. On disabling they can either board and steal the cargo or
  take to the nearest friendly planet to add as part of the fleet"; tow a cargo ship to
  port; gates a median 0.08 out.
- **Gates set back** (WLD-4, GEN-4): `gen.gate_distance` 0.08, `gen.gate_spread` 0.5.
- **Raiders and patrols wait on the gate lane**, halfway (MIL-15, SYS-19).
- **Disabled ships are prizes** (MIL-13, SYS-14): `combat.disable_p` 0.5. Warships join the
  winner's fleet; cargo ships are towed home with all their cargo and broken up for parts.
  A raider with a prize heads home. Loot home won't buy: a war raider sells it on one
  trip; a pirate loses it (PIR-5).
- **Prizes past the size limit:** fleets at `fleet.max_ships` (most raiders) could take no
  prize. Taking them all ("Sure why not") made pirate fleets snowball (about 18 ships each
  after 3 years, against 4), so a prize warship past the limit is sold for parts at the next
  port instead (the human: "Yeah this seems reasonable"; the limit may matter for rendering
  fleets in the game).
- *Fixed:* holds never counted, so raiders, patrols and hunters never held station (since
  MS-3/MS-5).
- **A merchant's whole account** is now sampled (`merchant.*`: sales, cargo bought, fuel,
  upkeep, ships lost, insurance paid), since the trip profit leaves out ships lost. With it,
  pirates cost merchants a lot in ships (half the margin, before insurance), but the net per
  merchant stays flat whether pirates are off or doubled: fewer trade and prices rise to cover
  the risk, and the unlucky go bankrupt. The human: "Being a merchant is profitable but has a
  real risk. Taking out merchants brings in a nice payday. That's the system working well."

### 2026-12-11 · The economy round: upkeep to ports, haulers, selling at two markets, forgetting, an hourly step

The human set the goal: characters should carry real weight in trade, so raids and war
against merchants matter (MS-8), and "be bold, change and test". Then, on speed: "skip the
shared understanding and keep the forgetting", and "let's try your 4 recommended fixes and
see if it helps the speed and doesn't change the simulation meaningfully". All `proposed`.

- **Maintenance is paid to a port and NPC crews are free** (SYS-21, ECO-5): `fleet.upkeep_to_port`,
  `fleet.crew_wage` 0. Crews stay a cost for the player (OPN-36).
- **Bigger holds:** freighter cargo 800 (was 400), courier 120 (was 60).
- **The hauler** (TRD-18, SYS-8): a freighter without a drive holds a third more
  (`ship.hauler_cargo`). A buyer weighs fleets by what they'd earn a day over here and the
  `merchant.ship_markets` (6) nearest known markets; with only the hauler affordable, against
  keeping its fleet. `merchant.weigh_days` lets a saving merchant weigh less often; the
  human kept it at 0 (every stop), since a week's wait cut haulers by 14–17%.
- **Selling at two markets** (SYS-7): `merchant.drop_days` 1.
- **Planner fixes** (SYS-7): a slice is taken only if its last unit pays; a market seen empty
  is pictured at the planet's real reserve, not four of the merchant's own loads.
- **Old prices are forgotten** (INF-5): `knowledge.memory_days` 60. Without it a run slowed
  to half speed by year three, as plans pictured every market ever heard of.
- **An hourly space step with chances per hour** (TIM-6): `time.space_step_minutes` 60;
  `space.engage_p` 0.984375 and `space.evade` 0.07 an hour reproduce the old per-step
  chances at 10 minutes. Military counts moved within seed noise.
- **The release build is O3 with link-time optimisation** (ARC-1): runs take about a fifth
  less time.
- **Rejected:** a shared understanding of prices per faction or planet (the human; it
  didn't speed runs up, and background trade grew). Osmosis limited to nearby planets:
  merchants carried 55%, but treasuries fell 30% and population 10%.
- **Found** (3 years, 8 seeds, against 9e7816b): checks passing on every seed 35 of 50;
  osmosis's share of goods 75% to 69%; life support carried by merchants ×3; luxuries
  −27% (haulers can't use the Lattice); merchant profit +21%; treasuries +27%; wars −28%;
  bankruptcies ×3 (untraced); escort jobs −53%; pirate raids +47%; runs 24% faster.

### 2026-12-08 · Merchant fixes: the board's depots, old prices and the idle check, built

The human, on the board round's results: "Looks like there's some numbers that aren't
matching here… idle time should go down with more missions. Please investigate." On the two
fixes: "yes, build both". On the board costing merchants some profit: "small cost is fine".

- **Only the Authority avoids its own unsold goods** (MSN-7, SYS-23). Merchants had been told
  the planet wasn't buying them.
- **Merchants count on less of a price the older it is** (INF-5, SYS-7, `proposed`):
  `merchant.price_fade`, 1% a day.
- **CHK-17b counts characters with nothing to do,** at most 2% (`proposed`), not every
  character between jobs.
- **Found:** bankruptcies fall by more than half, and characters move from commanding to
  trading. The board still costs merchants 16% of their profit, more than the 10% estimated
  when the human accepted it (milestones.md).
- **Rejected:** letting the Authority ignore its depots too. It lost money on every seed and
  the board shrank to a seventh.

### 2026-12-08 · The board round: the Authority's board and pirate bounties, built

The human: "we are close enough that nothing major is missing, and tweaks will be much more
important once all mechanics are in the sim. you can build either or both, it all needs to be
build." Choices made in the build, all `proposed`:

- **Carriers report prices and get back only quotes** (MSN-7). Changes the roles round's rule
  that NPC carriers trade on the pooled data: that made the simulation much slower.
- **The Authority discounts its own prices** by learnt slippage and age, keeps unsold goods in
  depots, and keeps working capital before paying for patrols and bounties (SYS-23).
- **A late load is the carrier's at cost; one lost with its ships is the Authority's loss**
  (MSN-3, MSN-7).
- **Merchants look at a market again after trading** (INF-3), with or without the board.
- **One bounty a sector, a week at a time,** the root's where there's a lawful planet and the
  Authority's elsewhere; a root pays through its bounty tally (MSN-10, MIL-18).
- **Tiers** are the issuer's opinion only, for rush loads and named pirates (MSN-3).
- **Found:** the board about breaks even and moves more life support, but merchants earn less
  with it on (milestones.md). Looked into the same day: the merchant fixes, above.

### 2026-12-07 · Ambition round part 3: a strong lord may rebel, built

- Built as FAC-20 says, on the ambition measure the conquest vote already uses (SYS-11).
  `ambition.rebel_scale` 0.0002 gives 1 to 5 rebellions in five years on each of 8 seeds
  (the human's target: 0 to 5).
- **The order of work** (`ROADMAP.md`): the mechanics still missing, then balancing, then
  Phase B. The human: "still need tweaks but we aren't missing anything major… move to the
  next step on the roadmap."

### 2026-12-06 · The supply-chain round: raws, components, roles and fuel

The human, on 58% of labour idle: "In a modern economy, the market is efficient… If
productivity is always being used for something that can be traded, then more
productivity becomes more tax revenue for the state which means more war spending." And
then: "A supply chain gives us our missing link, will be going in at some point, and
fundamentally changes our economic model. So it's pointless to balance the version we
have."

- **The supply chain is v1** (PRD-13, `proposed`): seven raws, eight components and fuel;
  luxuries from two components, parts from three; inputs are hard; labour follows the
  margin; planets buy inputs and price their own stock against a sales reserve (SYS-2,
  SYS-3). Life support has no chain.
- **Planets specialise in a tier** (PRD-17, GEN-6): extractor, refiner or manufacturer,
  0.4/0.3/0.3. The human, asked about the split: "You must have a reason for proposing
  the uneven split so let's try that." Raws are regional and fixed; exotics are the
  fringe's. Raws replace luxuries as the regional goods.
- **Parts from scratch** (PRD-18): "Can we do an efficiency model like life support but
  on top of the supply chain? So ship parts can be made by anyone very inefficiently or
  a small number of planets efficiently to a surplus amount that can be traded."
- **Fuel is a good** (ECO-11, part 2): refined from Lattice ore, stocked everywhere,
  bought where a ship sets off, an emergency depot so nobody is stranded; the money goes
  to planets. Its weight: "Pick a low number that sounds ok and tweak if the whole game
  becomes a fuel war?"
- **Refiners and manufacturers retool** (PRD-16, part 3): efficiency follows labour
  within a fixed budget.
- **The grant stays per head** (ECO-1): "Money supply has actually been reasonably stable
  and planet populations have looked ok in recent sims."
- Considered and set aside for now: tying the grant to output (it may follow once the
  chain is measured); ships as a separate good (parts already are one); more traders
  (margins, not their number, looked like the limit).
- **Built, part 1** (milestones.md has the runs). Choices made in the build: raws worth
  12 at base and half a unit of each input, so a load is worth carrying; extraction
  pays twice leisure at base, since every tier's carriers take a cut; a user holds
  inputs for at least `prod.sales_share` of its capacity; roles dealt per region; the
  chain guaranteed one maker at any tier (`gen.min_chain_producers`), not two at medium;
  trades bounded at 200 chunks. On the idle labour (44%) and luxuries halving, the
  human: "Keep building for now… I want to ensure the mechanics are correct them we can
  make the eventually seamless with balancing."
- **Built, part 2:** fuel bought by the unit (`fuel.burn` 0.3, about the old cost at base
  price), the depot at `fuel.emergency` 5 × base (as parts are rushed at `price.max`), and
  a planet's fuel reserve sized by a head count (`good.fuel.consumption` 0.005) plus a
  month's average of what ships asked for there. GEN-7's fixed prices are gone.
- **Built, part 3:** a refiner or manufacturer makes every good of its tier at
  `prod.eff_floor` plus its skill; skill follows labour within the budget at
  `prod.retool_rate` 0.02 a week, capped at high. The floor was added in the build:
  without it a planet could only shift among goods it already made. An input with no
  reserve is reckoned at base. A manufacturer now makes parts from components only, not
  from scratch.
- **Built, part 4 (2026-12-07): equal roles, and a slight shortage at each layer.** The
  human, on idle labour ("there's still so much idle labor... we really need to fix
  this"): "Can we just change the balance of each role to equal?… We can also let the
  other 2 roles specialize in multiple components/goods… I want to prevent vertical
  monopolies so probably just having a slight shortage at each layer is the easiest
  solution."
  - Roles are equal in people, the fringe's extractors counted, every region with all
    three (PRD-17, GEN-6; this replaces 0.4/0.3/0.3).
  - Every refiner and manufacturer has skill worth three goods at high
    (`prod.skill_budget`, PRD-16).
  - The chain's yields × 0.6, every tier alike (PRD-13).
  - Two faults found on the way, both fixed: independents never went to fetch a load and
    looked only at the 12 nearest markets (TRD-4, SYS-7), and labour stayed on goods it had
    no inputs for (PRD-13).
  - `prod.idle_earn` 2 → 0.5. At 1, about 27% of labour idled whatever the yields. The
    human, on the whole part: "good enough for now", with tuning still to come.
  - Set aside: migration between planets, and any planet making any chain good at the
    floor; equal roles and the fixes did the work.

### 2026-12-06 · The reserve round: a reserve, and spending in tiers

The human, on low treasuries after the court round: "Unless a faction is on the verge of
annihilation I expect any decent sized faction to have a decent reserve… Why don't they
have a reserve and if they start drawing from it to reduce non critical expenditures."
(Proposed, built; milestones.md has the runs.)

- **A planet's reserve is 4 months of its net income, tribute received included**
  (SYS-5, `budget.reserve_months`, which was 6 months of running costs). The human: "We
  can start there and see if we like it." Hoard, means, the war chest, the war vote and
  prices all read it.
- **Spending in tiers** (SYS-5, ECO-8): bills, defence under threat, upkeep at peace,
  growth. Upkeep and growth come out of income after bills, plus spare money drawn down
  or less a shortfall refilled; growth needs money above the reserve, and its one-off
  payments come only from that. Defence under threat may use savings and credit, and is
  cut only in debt. Offence is growth. The human: "This looks good yes."
- **No trigger for a faction near annihilation.** The human: "there was no save
  mechanic, so of course no faction was saving."
- **Tribute and ceasefire tribute owed are bills** the budget takes off first. Before,
  neither was counted, and tribute received was income while tribute paid wasn't.
- **A series of planets' running costs** (`world.planet_costs`), so the split between
  upkeep and spending is measured. The "70% of income" was planets' running costs
  against their own net income, not 70% of economic activity: trade between planets and
  characters is about 6.4 times the new money a year.
- **Agreed for later rounds:** the governor's own fleet paid from its share, with a
  bigger share to make up for it; then the economy round, with life support down to about
  20% of a planet's budget. The human: "greater surplus will yield more exciting economic
  action." Salaries paid only while the treasury is above zero: not needed while the
  reserve works. "I think the reserve takes care of things, say least until the numbers
  say we need to change."

### 2026-12-05 · The court round: governors paid by their seat, stewards vote, gifts and rumours

The human, after the splitting investigation: "Leaders of factions should be the
wealthiest characters in the game… The subjects of faction leads should be the second
wealthiest class of people." On stewards: "they should still have some agency with their
own money… simple mechanics that fit a simulation but encourage them to do things like
form small alliances, misinform, backstab." (Proposed, not built yet; money and court are
built together, then tested.)

- **A governor takes 5% of its planet's net income as its own money, and its steward
  2%** (FAC-21, the steward's old salary as a share). Tribute received counts, so the
  leader is the richest and its vassals the next richest class, with no rule for
  leaders.
- **The budget keeps a reserve,** and a root holds back the bounty bill it expects
  (SYS-5, MIL-18). Leaders were broke in 29% of months because they committed
  everything to monthly pay before payday.
- **Short bounty paydays are shared out,** with a grudge scaled to the shortfall
  (MIL-18). Splitting traced to the flat unpaid-bounty grudge.
- **The heir is the vassal with the biggest branch,** the richest breaking a tie, on
  capture of the seat or a root's death with no steward (FAC-17). The human: "governor
  with the most number of vassals, tie breaker to richest I guess in that unlikely
  event."
- **Stewards vote** with a third of their planet's weight, in the conquest and war
  votes (FAC-18, DIP-4). The human: "This is one of the big prizes of becoming a
  Steward, other than the potential of getting a planet some day."
- **Gifts and rumours** (REL-13, REL-14): a gift is one fixed deed, and has to cost at
  least a month of the receiver's own income, so REL-1 holds (no exchange rate). A
  rumour is a made-up bad deed about a rival, traced a quarter of the time, and then it
  costs the sender both relationships. They change opinion only. The human: "made up.
  anything else is too complicated."
- **Stewards court their patron** (REL-15): the lord who will pick their next seat, or,
  for the root's steward, the vassals it will rule. They smear the rival the patron
  likes better, with a chance equal to their risk tolerance.
- **The steward pays for the planet's spy missions from its own money** (FAC-16,
  INF-13, MSN-11), so spying, gifts, rumours and saving for a seat compete for one
  purse. The spy round is built with the court, not after it. The human: "reaching
  stability with incomplete mechanics is only a tiny bit helpful… So we need to
  implement the full set of spy mechanics as discussed." Its formulas are in SYS-17:
  each job paid when it's posted; stealth against detection counted per trip, for
  smugglers too.
- **Spying by allowance, not by chance** (SYS-17, FAC-16). The first build posted one
  job at a time, with a chance of 1 − risk tolerance a week, out of savings above the
  reserve: in 8 seeds it ran about 2,300 enemy landings a run against about 81,000 by
  salaried spies, because court spending had usually just used the savings up. The
  human chose to keep the steward paying and change how it decides: "they do have a
  legitimate use case for spying that helps their planet and the war effort." So at war
  the payer sets aside `spy.share` × threat × (1 − risk ÷ 2) of its own income a month
  before court spending, can dip below its nest egg for it, and posts jobs against as
  many stale enemy markets as that covers, one per target. The human, on the rule: "let's give it a shot. it still doesn't feel elegant to my expected level but we need to implement something that works." Salaried spies cost about 0.5% of world net income
  now, so 2% covers spying and leaves room for politics. The human: "This fits the
  steward persona I'm trying to create really well, and actually makes them have to
  make hard choices with their money… without planet spies it feels too light."
- `fealty.faction_tax` stays in the code at 0, and is removed if these runs don't need
  it (FAC-21).

### 2026-12-02 · Ambition round part 2: the conquest vote and the leader's overrule, built

Built as FAC-18 and FAC-19 say, with these choices (proposed; milestones.md has the runs):

- **What a planet adds to a branch's strength** is the faction's power per unit of income
  × the planet's income: a just-taken planet has no defence yet, but it will pay for
  some. FAC-20's ambition measure is built now, because the vote needs it; the rebellion
  it drives is part 3.
- **A veto holds** for `vote.veto_days` (90): otherwise a leader would overrule the same
  war vote every week, and every lord would pay for it every week.
- **Kept at peace** counts only weeks the faction fights no one, and doubles while a
  veto stands (`vote.veto_grudge`).
- **`vote.overrule_cost` 3, not 1:** at 1 leaders forced one war in eight against their
  lords and vetoed 80 a run, and the number of factions nearly doubled.
- `vote.enabled` false reproduces the commander path round exactly (same event counts).

### 2026-12-01 · The commander path: a bonus and a wage, outbidding, guards on retainer

The human, on 940 armed characters without a post while rich planets kept a few
commanders: "Do we need a better path to becoming a commander? Maybe rich planets can
hire established commanders and poor planets can hire a character to be a commander…
I prefer having a wage or bonus over patronage/being given a ship because it gives the
correct level of agency to reach role." On merchants: "wealthy merchants with slow large
ships moving a lot of freight can afford the overhead and it's worth protecting their
investment." (Proposed; built in steps, milestones.md has the runs.)

- **The war's worth isn't diminished per unit** (MIL-22): the odds already level off,
  so the budget had been counting the saturation twice.
- **A signing bonus replaces outfitting** (MIL-23 replaces MIL-21): a hire is paid a
  tier-1 gunship's price once, in cash, and spends it itself. Anyone can be hired,
  armed or not; the wage grows the fleet after that. The bonus buys a term of
  `hire.bonus_months` (12), during which the planet keeps it while it can pay and nobody
  lures it.
- **Rich planets outbid** (MIL-24, builds FAC-4): another governor's commander is
  offered 25% more than its pay, up to twice the stipend. Otherwise pay is the
  standard stipend.
- **A merchant can keep a guard on retainer** (TRD-19, amends TRD-8 and REL-8): when its
  escort spending over a month passes the guard's wage, paid as a commander's stipend.
  The old reason for no retainers, ships without running costs, is gone (CHR-9).
- *Corrected:* part 1's finding that people, not money, limited a rich planet's army.
  Most rich planets had willing candidates; the budget's double diminishing stopped
  them (MIL-22).

### 2026-11-29 · The ambition round: lords hire for the war they want, factions vote on conquests, the strong rebel

The human: "rich planets hire more fleets and actually try to take over planets. also,
if a lord thinks their contribution to a faction is close to or over 50%, they can
rebel… the idea is to create a more game of thrones type setting where everyone is
trying to become more powerful." Then the Bannerlord conquest vote, and: "the leader can
override the vote, it creates a nice tension and cause for resentment." (Proposed, not
built yet.)

- **A planet hires for the war it wants** (MIL-22): commanders are valued for the
  target they'd help take, at peace too, against a neighbour it would vote to fight.
- **The faction votes on a conquest** (FAC-18), weighted by branch size, with a bonus
  for the lord who took it, and each voter counting how dangerous the planet would make
  a candidate. The loser resents it.
- **The leader can overrule** a conquest vote or a war vote (FAC-19), at a cost in
  loyalty. A lord kept at peace while it wants war resents it.
- **A strong lord may rebel** (FAC-20): a weekly chance from its branch's military
  power against the rest of the faction, raised by low opinion and risk tolerance. It
  ends as a failing planet's secession does (ECO-13), at war at once. 0 to 5 in a
  five-year run (CHK-30).
- **No balance-of-power coalitions yet:** the biggest faction held 20% to 30% of
  planets through the cascade round's runs, so nothing snowballs that needs countering.
  CHK-30b reports it. If it appears, the working idea is a threat term in each
  faction's war vote, not an alliance mechanic.
- *Not now:* lobbying for votes (OPN-48).
- **Part 1 built** (MIL-22, `value.offence_months` 6): a war chest held from the spare
  treasury. It hires about 1,800 commanders a run with a war in view (milestones.md).
  *Corrected 2026-12-01:* this read the limit as a shortage of people; it was mostly
  the budget's double diminishing.
- Fixed: MIL-21 had been inserted in the middle of MIL-20; MIL-20's last two bullets are
  back in place.

### 2026-11-29 · The wealth round: hoards are prizes, factions campaign together, variety grows

The human, on the richest planets: "wars against independent planets should be done
opportunistically… A rich vassal planet could just raise its own fleets to conquer
another world… factions declaring war on these planets is the easiest." Then: "Why are
entire factions failing against a single planet?? … if it is isolated… I expect them to
have to contend with pirates." And: "we need to increase the variety bonus for luxuries
significantly." (Proposed, built; milestones.md has the runs.)

- **A hoard is a prize** (MIL-19): spoils are the prosperity sum or `spoils.treasury_share`
  (0.5) of the treasury, whichever is more; invasion targets (MIL-9) and the war vote
  (DIP-4) count them.
- **A campaign raises its whole branch** (`army.branch_calls`, MIL-3, MIL-9) and is planned
  only at a believed chance of winning of `army.min_win` (0.5) or more.
- **Pirates go where trade is rich** (`pirate.rich_targets`, PIR-16): raid targets by income.
- **Variety grows a population** (`pop.lux_good_max` 0.6, PRD-2): no one luxury counts for
  more than 0.6 of a full use toward growth. *Rejected:* a concave power on each luxury's
  use, which raised growth (half a use counted as 0.81).
- The flat grant stays for now (the human: "not very elegant if there's a possibility of
  a better fix").
- **Variety is rewarded and monotony punished** (PRD-2, PRD-10): the human, "increase
  luxury variety bonus combined with penalizing lack of variety to keep the net result
  similar but encourage trade and wealth of planets with rare resources." Growth's
  luxury term × (1 + 0.25 × (kinds eaten − 6.5)); a planet short of kinds raises its
  luxury reserves (`happy.variety_want` 1). Growth stays ×1.38; the richest tenth's share
  of planet money 50% to 45%. Makers of rare luxuries weren't richer: they priced by
  their own need (amber 17 at its makers, 109 elsewhere).
- **A maker weighs what its good is worth elsewhere** (PRD-10): the human, "a planet
  balances what it believes something is worth vs what it would be willing to sell at",
  and should "require less stockpile if it knows it can efficiently produce a good." It
  won't sell below 0.2 of the mean price it knows elsewhere, and holds up to half less
  of what it makes well. Luxury trade up a quarter; crystal's makers earn 93% of the
  average a head (were 82%), amber's 125% (were 109%). A higher floor took the carriers'
  margin and halved trade.
- **A patron outfits its commanders** (MIL-21): the human, "with the backing of a rich
  planet they should be able to afford to hire a fleet over time… a system that
  cascades smoothly." The next gunship of each commander it keeps is a budget unit,
  paid only from money beyond its reserve. Hoards became ships: world money 331M to
  110M.
- **A campaign is budgeted on a purse it can raise** (MIL-9): the budget needed the
  largest purse in hand, so 92% of worthwhile campaigns went unfunded, and outfitting,
  spending the hoards, halved conquests. It now counts 0.1 of the target's worth; the
  commission sets the purse from what's left. Conquests 122 to 129 in 5 years, the
  richest planets fall two or three times a run, growth ×1.36.

### 2026-11-28 · The pirate fleets round: a pirate keeps its fleet

The human: "if a pirate loses but doesn't actually die, they get their same fleet back at
their home planet with maybe a 2 day cooldown, and pirate fleets are free/made up money.
Pirates can exist somewhat outside the economy since they exist to have a threat for
traders primarily… if they hang around the same area they are likely to see the same
pirate npc and they will grow to recognize their fleet as a threat." (Proposed, built.)

- **A pirate keeps its fleet** (PIR-18): it has a haven and a known fleet; its pod makes
  for the haven, which gives back the missing ships free after `pirate.refit_days` (2).
- **Pirate fleets are made up:** the PIR-17 outfit is free (was the haven's parts and
  treasury); no running costs or munitions bill; a pirate's debt is written off rather
  than its ships sold, so free ships can't be sold for money.
- *(later)* Non-persistent pirates spawned for encounters; heavily modded variants for
  one-ship pirates.

### 2026-11-28 · The pirate round: the fallen turn pirate; war spending and trade guards

The human: "for the pirate issue, can we just increase the chance that a character goes
pirate? Like maybe a significant reduction in status from the highest point has a chance
to make them go pirate and gives them a larger fleet automatically… a disgraced
character got a chance to feel powerful again." And on CHK-26d: "I'm not sure that's a
necessary target as long as the game feels right… What I want to avoid is no trade and
no military spending." (Proposed, built.)

- **The fallen turn pirate, and their haven arms them** (PIR-17): worth is credits plus
  fleet; a fall of `pirate.fall` (0.6) from a peak of at least `pirate.fall_min`
  (100,000) is weighed once, with chance `pirate.fall_p` (0.3) × risk for the bold; the
  haven gives gunships worth `pirate.outfit` (0.5) × the peak, from its parts and
  treasury. "Status" is read as worth; posts aren't counted yet.
- **CHK-26d is a floor, not a band:** military spending's share at war at least 1.5 times
  peace's (was 40% to 60%). **CHK-14d** (new): life support traded at least 3% of what's
  eaten.
- **Picking prey** is an experimental switch, off (`pirate.attack_odds`, PIR-16): it
  triples the pirate population but softens "pirates lose a lot of fights" (2026-11-25).

### 2026-11-28 · The production round: every planet can make what it needs

The human: "All planets can produce everything (sort of). Every planet has an efficiency
rating for each good. For life support resources, munitions, and parts these are all
non zero. For luxuries most will be 0… Growth is entirely dependent on luxury goods,
assuming a planet is not starving." Then: "Let's go with your suggestions, build it, and
see how it performs." (Proposed, built; milestones.md has the runs.)

- **An efficiency for every good** (PRD-7, SYS-2, GEN-6): the three drawn at 1, 0.6 and
  0.35; every other life-support good and parts at `prod.eff_floor` 0.2; other luxuries
  0; contraband only on a pirate planet (PIR-3), which makes no luxuries. Efficiency
  scales output again; round 4's cost of a unit and the slot threshold are gone.
  `prod.labour_per_capita` 25, other yields a fifth.
- **Labour follows earnings at the planet's own worth, with leisure competing** (PRD-9):
  shares ∝ earnings^`prod.labour_sharpness` (4), idleness at `prod.idle_earn` (2), moving
  `prod.labour_shift` (0.2) of the way each week. Worth is the stock price without its
  floor. A life-support good under `prod.floor_days` (10) gets the labour for a day's use
  at once. Stockpiles are a price signal, not a queue, as suggested over "fill life
  support first".
- **Luxuries grow a population; size takes from growth** (PRD-2, SYS-1): growth follows
  luxuries eaten, full at `pop.full_lux` 3, less (N ÷ `pop.crowding`)², so a crowded
  planet without enough luxuries shrinks slowly. `pop.crowding` 4,000 (15,000), which
  also sizes the waste of life support.
- **Events act on output** (SYS-4): a drought × `event.drought_mult` 0.5, a bumper ×
  `event.bumper_mult`.
- **Answers OPN-47 in practice:** a blockaded planet keeps its grant but goes back to
  making its own food badly, so its luxuries and growth stop.
- **Found:** pirate flips 6.5% to 2.7% a year, fringe growth now matches the network's,
  population 1.51 of start in 5 years (CHK-12 allows 1.5), still slowing. Crowding is one
  ceiling for every planet, so the big starting worlds shrink to it.

### 2026-11-27 · The money round, part 6: spending, parts and a grant per head

The human: "Is there military spending currently and what does this look like?" It was
half of all sinks and bought nothing real. "If we add resources for ships and pilots
which can be traded … it will be another dump and create something other than growth as
economic activity." Then: "planets spending based on treasury is an obvious fix …
probably now we will need new money generation to be based on planet population, and I
will need another mechanic to show waste with large populations so they don't grow
infinitely." (Proposed, built; milestones.md has the runs.)

- **The budget spends spare treasury** (ECO-8, SYS-5): options are sized and valued on
  net income plus treasury beyond `budget.reserve_months`, over `budget.drawdown_months`
  (12).
- **Parts, a materiel good** (PRD-1, ECO-6, MIL-4, MIL-5, SYS-3): ships and munitions are
  bought as parts from the planet a character is at, paid to it; what it lacks is rushed
  in at `price.max`, a sink. Security draws parts from the planet's own stock at its own
  price. Pirate planets post legal-goods runs for them. ECO-6's v1 sink is replaced for
  ships and munitions; equipment and fuel stay sinks.
- **New money is mostly per head** (ECO-1): `econ.grant_per_capita` 7 plus a flat
  `econ.grant` of 4,000. Per head alone starved small planets.
- **Size wastes life support** (PRD-2, SYS-1): use per head × (1 + (N ÷ `pop.crowding`)²),
  15,000. Retires OPN-38 (output per head falling) with this form instead.
- **Fixed:** a merchant carrying contraband valued it at lawful markets, reading past the
  end of their price records (pre-existing; reached only with this world). Worldgen's
  producer repair can borrow from a wider set, over up to four passes (GEN-6).
- **Found:** the hoard is gone (smallest third 380 to 23 months) and money no longer
  piles up, but world population grows less (1.57 to 1.11 of start), pirate flips are 6.5%
  a year (CHK-9 allows 5%) and blockades fall under CHK-6b.

### 2026-11-27 · The money round, part 5: osmosis splits its margin

The grant was 76% of the world's output a day (4.1 million against 5.3 million), and
planets held over 600 days of output. The human: "I sense something is off … like our
injection is too large a fraction of the economy." The plan, in order: stop the leaks,
cut running costs and the grant together, then let a broke planet's prices fall below
base. Step one (TRD-13, SYS-6, ECO-5; proposed, built):

- **An osmosis trade settles halfway between the source's ask and the destination's
  bid,** so the margin is split between the two planets instead of sunk. It was 19% of
  all sinks.
- **Found:** sinks fall from 3.0 to 2.5 million a day, money piles up faster (planets'
  treasuries 3.0 to 3.8 billion at the end), world population 1.42 to 1.57 of start,
  the biggest third in debt 25% to 15%. The hoard is unchanged (350 to 380 months):
  fixing the leak makes the surplus bigger until the grant comes down.

### 2026-11-27 · The money round, part 4: life support before luxuries

After the human's "Planets are not reacting to their internal conditions well enough"
(ECO-8, SYS-3, SYS-7; proposed, built):

- **Luxuries have their own credit limit,** `econ.luxury_credit` 0: a planet in the red
  buys no luxuries but keeps buying life support on credit. "They should also prefer
  life support over luxuries."
- **Merchants remember a market that isn't buying a good** and value a sale there at
  nothing. Without it the rule cut merchants' life-support trade by two thirds: they
  carried luxuries to planets that refused them and sat on the cargo.
- **Fixed:** a planet turning pirate now closes the missions on its board at once.
  Before, its supply deliveries stayed takeable past their expiry, and a split one could
  schedule an event in the past, which ran the clock backwards in release builds. Fixing
  it alone changed the measured figures little.
- **Found:** with refusals seen, merchant profit a trip tripled (142 to 453), supply
  deliveries doubled and failed missions halved; pirates fell to 0.4% of characters,
  under CHK-23. Small planets still hoard (350 months of costs): no planet's growth
  depends on its money.

### 2026-11-26 · The money round, part 3: making goods is free in money

After the grant sweep (PRD-7, ECO-5, SYS-2; proposed, built):

- **The unit cost decides whether a slot works and isn't paid.** The human: "A citizen
  should produce more money in production than it costs in food, therefore larger
  planets will have more excess goods. Excess goods can only be sold to neighbors, which
  have a demand that doesn't depend on the producing planet's size. So therefore more
  population will translate to more supply and lower price." And: "If that first
  premise doesn't hold then it is likely the root of many problems."
- **Found:** world population tracked the grant (0.85, 0.47 and 0.14 of start at 40,000,
  20,000 and 10,000), since each thousand people cost about 23 a day (14.5 to make their
  food, 8 to run) and nothing paid it back. Round 4's sink outlived its faucet.
- Round 4's reason for the cost (free production glutted every market at `price.min`)
  is kept: the threshold still idles dear producers.
- Next: size the grant against the sinks that are left.

### 2026-11-26 · The money round, part 2: a rich planet pays more

After the grant's first runs (PRD-10, SYS-3; proposed, built):

- **Spare money raises a planet's prices** (`price.wealth` 0.25, `price.wealth_max` 2,
  above `budget.reserve_months` of costs). The human: "Small planets that have excess
  cash and nowhere to spend it should offer missions or just higher prices for goods,
  because they have more money and can offer more for luxuries and life support."
  Supply orders pay the planet's price, so the missions rise with it.
- **Found:** size follows geography under the grant as in part 7 (near the Lattice, off
  the fringe, beside big planets), but treasury runs the other way. Remote small planets
  hoard, since a price read stock alone. Productive capacity (high-tier slots) gives no
  edge in size.
- **Next, one variable at a time:** the grant against productive capacity. The human:
  "If we aren't getting this and the money insertion is too big of an effect, we either
  need to reduce the [grant] or increase productive capacity of population which gives
  richer planets an edge."

### 2026-11-26 · The money round: an even grant, and the population eats from stock

The human's design after part 7's wage finding (ECO-1, ECO-2, PRD-2, PRD-5, PRD-7,
SYS-1; proposed, built):

- **No wage, no buying population** (ECO-2): the population eats from the state's stock,
  the pool merchants buy from. "If there's a reason we need to represent the citizen as a
  separate consumer outside of the planet market let me know but I don't see it."
- **New money is an even grant to every planet** (ECO-1, `econ.grant` 40,000 a day): a
  central bank "would overcomplicate for little gain". Even, not per person: "Right now we
  have no mechanic preventing rich planets from growing infinitely, this adds some
  inefficiency at scale … Small planets will use their excess money to buy more food and
  luxuries and grow more, which provides our balancing mechanic." Money per person gave
  a starving planet no relief, as its money fell as fast as its need.
- **A floor on selling life support** (`price.sell_floor` 0.5 of reserve), for merchants
  and osmosis alike.
- **Removed:** `econ.wage` and the starting income estimate from spending at reserve;
  a planet starts with its grant as its income.
- **Found on the way:** with spending capped by a wage, people paid any price under the
  cap, so a shortage created more money; the wage bound only where life support was
  dear (spend 32 a thousand a day at wage 40, 34.5 at 120).
- REJ-11 still stands (no wages from production); REJ-16's worry, a blockaded planet
  printing income, comes back for the grant (OPN-47).

### 2026-11-26 · Tuning pass, part 7: supply orders

The human's design after the fringe finding (MSN-15, TRD-2, MSN-8, REJ-26):

- **Supply orders** (MSN-15, `order.*`): a lawful planet short of a life-support good
  sends an order to the nearest surplus it has heard of, as a one-way courier mission it
  pays for; the producer posts the delivery at the short planet's price, and merchants
  there weigh it as a trip. Why: merchants plan among their 12 nearest planets, and no
  Lattice planet has a fringe planet among them.
- **The courier leg is base work for new characters:** "The mission to deliver
  information (a mission) to the other planet serves as a good base level mission for
  new characters."
- **Untaken, an order arrives anyway** after `order.courier_wait_days` past its trip:
  "We still want these planets to get their goods."
- **It replaces MSN-8's top-ups and narrows TRD-2 and REJ-26:** the price is still the
  planet's own; the order carries it.
- **Not Bannerlord's caravans:** buying anything under a known average ignores who knows
  what, a core mechanic here (INF-2); an order goes where the planet's own facts point.
- **A fixed price at half the planet's own** (`order.price_share` 0.5): "They shouldn't
  advertise the full price they will pay at that moment, but reduced significantly. The
  planet is taking the risk of market conditions changing."
- **Wage 120** (`econ.wage`, from 40): "Sure 120 is good, easy change to make later."
  Life support falls from 37% to 13% of a Lattice planet's budget.
- **Starting income is what a population would spend at reserve,** not its whole wage:
  at wage 120 the old estimate tripled the starting military (a fix, MS-8 part 7).

### 2026-11-26 · Tuning pass, part 6: bankruptcy and errands

The human's direction after the bankruptcy diagnosis (MSN-14, CHR-16, TRD-4, PIR-4):

- **Errands** (MSN-14, `passenger.wait_min_days` 0.5, `passenger.wait_max_days` 2): a
  lawful bottom-rung character with nothing waits a random 12 to 48 hours, then its
  planet posts it a free-money passenger run to a nearby planet. "It basically pays them
  to explore their next planet." It replaces wandering for the bottom rung.
- **The player's board is never empty** *(later, with the player)*: "there should always
  be at least a couple missions in pretty much any planet for the player."
- **Fixes found on the way,** built with it: the bottom rung explores only with money in
  hand; the broke clock runs at landing too; errands reach planets open space doesn't
  get out of (by the Lattice, the fare covering fuel, or the nearest reachable lawful
  planet) and pirate planets post them for the lawful; a free hull can always leave.
- **Measured as characters too:** `chars.bankrupt_chars`, so the same character's
  repeats don't read as ruin.

### 2026-11-25 · Tuning pass, part 5: ships without a Lattice Drive, and standing

The human's direction (CHR-16, TRD-18, REL-5, MSN-13):

- **The free hull follows who it was; standing wins** over a merchant record: courier
  with a drive for the trusted, small freighter without one for a merchant, else a
  shuttle; a pirate's scout (CHR-16). "We can change it easily later."
- **Every class with and without a drive** (TRD-18, `ship.no_drive_*`). Where a ship
  goes comes from what it can reach; no rule steers it to or from the Lattice.
- **Passenger runs are open-space hops,** the only missions a hull without a drive can
  take (MSN-13).
- **Standing is seeded and grows from faction work** (REL-5): born with
  `char.start_standing`; a planet's job or a passenger run raises the root's opinion
  (`deed.faction_job` +10, after +3 proved too thin); courier runs need
  `mission.courier_standing`. Slower opinion fade was tried and rejected: it moves every
  opinion in the game.
- **A character with nothing to do for a day moves on** (TRD-4,
  `merchant.wander_after_days`, `merchant.wander_days`): to a lawful planet within a few
  days' travel, likelier the busier it is, so long as the fuel adds no debt. "This will
  help make things feel more alive." Idle stayed near 11%: almost all of it is the wait
  in port between jobs, not characters stuck.
- **Open:** the shuttle rung is capped by the passenger supply; scaling it with demand is
  the next lever.

### 2026-11-25 · Tuning pass, part 4: pirates and bankruptcy

The human's direction after part 3's idle characters turned out to be stranded pirates
(PIR-4, PIR-16, CHR-16, SYS-16):

- **Piracy is terminal, and rare enough to be a story arc** (PIR-4): weighed once a broke
  spell, only by the bold (`pirate.turn_min_risk`, `pirate.turn_p`). Many characters
  never turn. Debts are left behind on renouncing.
- **Raid until destroyed, then again until dead** (new PIR-16): a pirate takes a mission
  if offered, else raids on its own. **No extra death chance for pirates:** they die
  young because they lose often, at the ordinary pod roll.
- **A pirate's bottom rung is a fighter**, a free tier-1 scout, so it can raid at once; a
  pirate can still save up and build a bigger fleet.
- **Bankruptcy** (CHR-16): still in debt with one hull, a character is swapped onto the
  bottom rung's hull with its debt written off, rather than sitting in debt for good.
- **The bottom rung looks for work without keeping a reserve** (CHR-16, TRD-4).
- **Fixed:** a legal-goods run taken at the haven with nowhere known to buy the good.
- **Open:** pirates sit at CHK-23's 1% floor; the band or the pirates may move.

### 2026-11-24 · Tuning pass, part 3: insurance and the bottom rung

The human's direction on the shipless and ruined characters (CHR-6, CHR-16, CHR-21,
MSN-5, MSN-13, MIL-20, SYS-8, SYS-13):

- **Insurance is built into a ship's price** (new CHR-21): a premium on top
  (`ship.insurance_premium`, 0.3), and part of the price paid out when the ship is
  destroyed (`ship.insurance_payout`, 0.5). No insurer is simulated. The premium is sunk,
  and the payout is free money, a deliberate MSN-5 exception: what's good for the game
  decides the numbers, not what a real insurer could offer. Cover is one sum per
  character. Plans chosen by risk tolerance are `later`.
- **A fall from the top is a peg at a time** (CHR-16): a lost fleet is rebuilt from the
  payout and savings, about a tier down.
- **A ruined character starts over** in a free tier-1 courier, uninsured, keeping its
  standing and skills (CHR-16, CHR-6). Ideally a ship without a Lattice Drive, once
  those exist (TRD-18).
- **Passenger runs** (new MSN-13): one-way, free-money work for a character with one
  tier-1 hull (`passenger.*`), a second deliberate MSN-5 exception.
- **Insurance counts in a commander's expected loss** (CHR-10, MIL-2), so it lowers what
  fighting costs and keeps combat frequent.
- **Governors buy and rebuild their own fleets** (MIL-20), gunships.
- **Fixes the run turned up:** a character with no ship waits rather than flying off
  exploring; no ships are sold at a besieged planet; only armed fleets defend; a siege
  fights defenders who come home strong enough to stand, and a weaker one can't block
  the capture (SYS-13). Sieges had been running over 1,000 days.
- **Not built:** courier work gated on the faction's opinion of the character.

### 2026-10-25 · Tuning pass, part 2: what a fleet costs, and held purses

The human's direction after part 1 showed war money piling up with commanders (CHR-9,
MIL-2, MIL-4, SYS-21):

- **Keeping a fleet is the larger spend.** Every ship is maintained, crewed and refuelled.
  Crews are averaged by class and tier, not tracked person by person. Upkeep is
  maintenance on the ship's price (`fleet.maintenance`) plus its class's crew
  (`ship.<class>.crew` × `fleet.crew_tier[tier]` × `fleet.crew_wage`); it replaces
  `fleet.run_cost[tier]`. Fuel stays per transit.
- **Munitions are a small spend,** now charged: about a tenth of a month's stipend a
  battle, paid at the next planet that isn't hostile.
- **A purse is held when it's offered** and goes back if the campaign fails, so a planet
  can't offer more than it holds.
- **Fixed: a character who lost its last ship never bought another** (CHR-16). About half
  of all characters ended runs with no ship.
- **CHK-7c's band gets a floor of 0,** and CHK-7d checks that the planets' treasuries
  together end above 0.
- **Ceasefire tribute is paid only from what the payer holds** (DIP-2, SYS-12), for
  sign-off. The run found it was the main cause of planets' debt: the root pays it alone,
  sized at up to 30% of its whole faction's gross monthly income, and paid it into debt.

### 2026-10-24 · Tuning pass, part 1: rewarded objectives and a higher tribute base

Agreed with the human after the stage 2 results (MIL-2, SYS-9, FAC-6):

- **Objectives carry a purse** sized from the commissioner's own valuation, paid on
  success, rising at the muster until it clears, and counted in the budget at its ceiling
  (`objective.reward_*`, 0.02, 0.02, 0.3).
- **Declining is free;** `deed.objective_declined` is no longer applied.
- **An abandoned campaign waits** `objective.retry_days` (28) before the next.
- **The loan fee is paid only** for the lent commanders who take the objective.
- **Tribute stays static** except in its special circumstances (a liege in the red,
  disloyalty, relief). Its base is raised from 0.15 to 0.25 (`fealty.tribute_rate`).

### 2026-10-24 · War and fealty money built (MS-8 stage 2)

Stage 2 of the roles and war round, built as designed on 2026-10-19; results in MS-8.
Choices made in building it, for sign-off (SYS-5, SYS-9, SYS-11, SYS-13, SYS-14, SYS-15
"as built"):

- **A loan moves the service contract's employer** to the borrower, and back to the
  lender planet's governor at the end; the contract ends instead if the lender planet
  has left the borrower's faction. Borrowed commanders aren't in the borrower's budget
  options, but their stipends come off its money first.
- **Loan requests go only to vassals with someone at their posts.** A vassal's own
  fleet comes with the loan and chooses like its commanders; MSN-12's missions between
  governors aren't built. The `exposed` term a fee must cover is counted over
  `loan.max_days`.
- **Answered or refused is recorded** when the army marches or at the deadline, by
  whether any of that vassal's fleets arrived (INF-16's "the fleet is the reply"). An
  army marches early once every request is answered and everyone called has arrived.
- **Objectives are offered directly,** with no board record: once, to the commanders at
  the muster and to each lent commander as its loan starts. The commissioner's own fleet
  always joins, and relief goes as ordered. A lent commander that declines serves at
  the borrower's planet until the loan ends. New keys `objective.choose` (EXP-15's
  switch) and `objective.stake_months` (3), the months of stipend counted at stake when
  staying.
- **Gate attacks pay no spoils,** so with commanders choosing, a gate's objective pays
  only the bounties for its guards.
- **A relief's loan starts when it sets out,** with its fee and `deed.relief_used`, for
  warnings' relief too.
- **Kills are credited** by power at the round's start, and retreat losses count as
  kills. Bounties are paid in part when the treasury runs short. Tallies move with the
  root and are dropped when the faction is gone.
- **Spoils count siege days** from the daily siege rounds, among members at the capture.
- **Tribute relief** is decided when the request arrives, with "money allows" meaning
  the liege's treasury plus its credit line. The liege answers either way, a vacant
  seat refuses, and swearing elsewhere drops relief.
- **CHK-26 in `checks.py`** is an aggregate share over lawful planets per state, not the
  median vassal.

### 2026-10-24 · Roles model built (MS-8 stage 1)

Stage 1 of the roles and war round, built as designed on 2026-10-22; results in MS-8.
Choices made in building it, for sign-off (SYS-22, SYS-8 and SYS-5 "as built"):

- **Steward offers go down the fitness order** until someone accepts, not to the best fit
  only. Candidates must be between jobs with an empty hold.
- **A dead governor holds its seat until a successor comes.** Its commanders, steward,
  spies, merchants, posted missions and armies pass to the successor. With no steward,
  the vacant planet's budget doesn't run, and it never adjusts tribute, defects, raids or
  posts missions while vacant.
- **A governor's pod goes home**, and a governor that lost its fleet governs on without
  one; it doesn't buy ships.
- **A pirate run's deadline** is `mission.deadline_mult` × `mission.expiry_days`, since its
  route isn't known when it's taken; a failed smuggling run dumps its contraband.
- **The self-stipend** is an amount on the planet, not a contract.
- **Seeded and generated governors** also get `char.start_wealth`.
- **A capture winner from the keeper's own commanders** now travels to its planet instead of
  appearing there.
- **`hire.w_*` are removed;** `fealty.capture_bonus` is 0.3; new keys `steward.enabled`
  (EXP-13's switch, world-wide for now), `fit.*`, `steward.salary_share`,
  `mission.deadline_mult`, `hire.rep_half`, `gen.governor_ships`, `deed.mission_failed`.
- **Not yet:** escort contracts aren't mission records, so failing one isn't a bad deed;
  the hunt as patrol time waits for spawned bounties.
- **New checks in `checks.py`:** CHK-27 to CHK-29, with placeholder bands.

### 2026-10-22 · Roles, progression and missions, design

The planning agent's draft `ROLES.md` (answering OPN-42), reviewed with the human and
written into the spec as `proposed`; not built. The draft and its review are in git at
commit 3145d4b.

- **Missions are the market for wants:** an entity posts what it wants, and characters
  free to choose take what's worth it to them. Price still runs ordinary trade. One
  mission primitive for every path (new `design/missions.md`, MSN-1, MSN-2).
- **Failing a mission is a bad deed,** and abandoning a one-job contract counts as
  failing it. This narrows REL-8 and REJ-15 for missions only. Completion is a good deed,
  and tiers open with the issuer's opinion. Reputation isn't hit by failure (MSN-3,
  REL-3, REL-7).
- **Paths, not a ladder:** merchant, warrior and spy describe tendencies, and nothing is
  gated behind anything (CHR-11, rewritten).
- **One fitness function** fills every post (governor, steward, commander), with weights
  per post. Culture stays an input. Answers OPN-15 and OPN-40 (CHR-20, MIL-6, FAC-9,
  SYS-22).
- **Stewards return** (reverses REJ-8): an NPC-only post that runs a planet's economy and
  holds the planet while its governor sails. It's a way up for merchants and spies
  (FAC-16, CHR-17).
- **One budget, two deciders:** the governor decides war and defence against the rest,
  and how that share is spent; the steward decides everything else. Each line reads its
  decider's risk tolerance (CHR-4, ECO-8, SYS-5).
- **Governors command their own fleets** (admiral; grand admiral with vassals). They
  defend at home, sail with a steward in charge, pay themselves a stipend, and can die
  (MIL-1, MIL-20). The human chose to build this now rather than balance a model it would
  overturn.
- **Succession:** a liege chooses a dead governor's successor, with the steward among the
  candidates. A dead root's steward becomes the root. Capture keeps its own rule (FAC-17).
- **Free money is allowed for missions,** named, measured and logged: try without first,
  and prefer it to reworking the model for a small issue (MSN-5, ECO-1).
- **Invented targets change nothing,** but the time spent hunting them counts as patrol
  time in the sector's risk (MSN-6, TRD-16, SYS-19).
- **Designed for later rounds:** the Authority's board, data store and cut (MSN-7,
  FAC-14, ECO-10), as the response to the merchant squeeze; spy missions and per-trip
  suspicion against stealth and detection, replacing salaried spies and the per-faction
  meter (MSN-11, INF-13, INF-14, PIR-9, PIR-12, PIR-15); delivery top-ups, a narrow
  exception to TRD-2 held until tribute relief is measured (MSN-8); war margins
  (MSN-9); merchant ship profiles (TRD-18); missions between governors, with refusal
  sized by the ask (MSN-12, REL-10).
- **The next round** builds the roles model (fitness, stewards, governors' fleets,
  succession, mission rules), then the war and fealty money, and then tunes once (MS-8).
- **Retired:** OPN-15, OPN-40 and OPN-42 (answered). **New questions:** the start and the
  Lattice Drive (OPN-43), the ship's effect on stealth (OPN-44), the spy and pirate
  overlap (OPN-45), and the fitness weights (OPN-46).

### 2026-10-19 · War and fealty money, design

Agreed with the human in conversation, written into the spec as `proposed`; not built.
Placeholders for the targets, to be tuned when something isn't working.

- **A target before tuning:** CHK-26's bands for tribute, military spending and
  patronage as shares of net income, in peace and war. Round 4 measured military
  spending at about 4% of money created and patronage above tribute (MS-8).
- **Bounties for kills,** paid monthly by the root at `bounty.share` 0.5 of each enemy
  ship's price; for kills, not participation (MIL-18, SYS-14).
- **Spoils of capture:** `spoils.per_prosperity` × N × P from the captured planet's
  treasury, split by combat power × days in the siege (MIL-19, SYS-13).
- **Fleet loans:** serving another governor is a loan of the service contract for a
  duration. A liege borrowing pays the stipends plus `loan.fee_months`; a vassal
  borrowing for relief pays the stipends and spends favour, with `loan.relief_fee` 0.
  What's lent is the employer, never the ships (MIL-3, MIL-11, REL-8; REJ-12 stands).
- **Commanders choose their objectives** as missions, by expected kills, spoils, losses
  and the stipend at stake if their employer falls; declining every one is a small bad
  deed. No forced missions. Armies are whoever joins by the deadline (MIL-2, MIL-9,
  CHR-10, SYS-9, SYS-13).
- **Tribute is meant to be high;** a vassal meeting a fixed need test can ask for
  relief, granted or refused at a cost in opinion, ending when the need clears
  (FAC-6, FAC-15, SYS-11). **Patronage** is narrowed to rebuilding captured planets
  (FAC-7, SYS-5).
- **Reputation raises a stipend,** up to double on a levelling curve (`hire.rep_mult`,
  `hire.rep_half`) (MIL-2, REL-7); what it's worth to an employer is OPN-40.
- **Messages go one way:** contracts end on their own terms, requests carry a deadline
  and a default, and the fleet is the reply (INF-16).
- **Goals and decisions are separate;** a decision never replans a goal on the spot
  (CHR-2).
- **Deferred:** munitions (MIL-4) and the liege paying for a whole campaign, until
  bounties show whether war is still too cheap; whether the war vote weighs bounty costs
  (OPN-41); the economic levers (cheaper life support, growth to a capacity, luxuries
  from what's left), discussed for a later round (MS-8).
- **Open:** character roles (OPN-42), which the human is taking to the planning agent
  and may change the commander rules before they're built.
- **Not taken:** parallelising decisions on a GPU or threads (sweeps already use every
  core; decisions are branchy and depend on each other; profile first, TIM-8).

### 2026-10-18 · Phase A round 4, built and run

The design below, built (MS-8, round 4), and what the runs needed. Proposed until the
human signs off.

- **Budgets and tribute read net income** (receipts less goods bought and the cost of
  making them); war, capture value, credit and rebellion keep gross (SYS-5, SYS-11;
  answers OPN-39). On gross, 55% to 80% of planets fell into debt. Net for everything
  was tried and not taken: the war vote divides by a planet's own income, which can be
  near zero net, and wars tripled.
- **Rebellion counts debt in months of gross income** (`pirate.flip_debt` 1; was 3
  months of operating costs) (SYS-16).
- **Growth is full at half a reserve's surplus** (`pop.full_excess` 0.5): prices resting
  on cost leave stocks only 15% to 40% over reserve (SYS-1).
- **Osmosis carries most life support** (`osmosis.rate` 0.2, was 0.01): with no glut,
  merchants carried 87% of it and war cut them off (SYS-6).
- `econ.op_per_capita` 250 (was 300); `prod.labour_per_capita` 5.
- **Found:** merchant profit per trip fell to a tenth; idle characters (23%) and pirates
  (15% of characters) are over their bands. Next to design (MS-8).

### 2026-10-18 · Phase A round 4, design changes

Agreed with the human in conversation, written into the spec as `proposed`.

- **Making goods costs money, and efficiency is that cost:** a share of base price per
  unit by tier, with every tier making the same per worker. A slot idles when its bid
  doesn't cover its cost, so prices rest on the cheapest producers' cost rather than
  the clamp. Contraband is cheap to make; its cost is risk (PRD-6, PRD-7, SYS-2).
- **Labour moves toward the best margin,** not the best price (PRD-9).
- **The cost is a sink,** paid even in debt (ECO-5, ECO-8). Paying it as wages was
  considered and not taken: wages are spent, which is new money again (ECO-1).
- CHK-14c: at most 10% of prices at the clamp. The build plan is in MS-8.

### 2026-10-18 · Phase A round 3, built and run

The design below, built (MS-8, round 3), with what the runs found. Proposed until the
human signs off.

- **Luxuries take more labour than life support** (`good.yield`: regional 1/6, fringe
  1/3). At a yield of 1 a luxury paid more per worker than food even at a glut, so
  every luxury market sat at the price floor (PRD-7, SYS-2).
- **A security unit is worth a fixed multiple of its cost** (× threat × reserves), so
  the number bought doesn't grow with income; a rich planet buys bigger units. Valued
  by income, the richest spent a third of their gross income on guns and dragged their
  lieges into debt through patronage (MIL-5, SYS-5).
- **Fringe planets weight life support × 3** (`gen.fringe_ls_mult`), and the fringe
  luxuries × 2, not 5: most fringe planets otherwise lost 90% of their people (PRD-7,
  GEN-6).
- **A luxury's producer guarantee holds across its home regions together,** not per
  home region: small worlds can't fit it per region (PRD-8, GEN-6).
- **Contraband demand** reads the old `(1 − H)` as `(1 − s(H)) ÷ 2`, s the signed u: ½
  at neutral, so content planets still buy some (SYS-16).
- **Tuning:** `rebel.scale` 0.01 → 0.007, `defence.per_spend` 0.01 → 0.0015.
- **Fixed:** an event's efficiency shift was left behind when a planet's goods changed
  (turning pirate, recapture); it's now moved with them (SYS-4).

### 2026-10-18 · Phase A round 3, design changes

Agreed with the human in conversation, written into the spec as `proposed`.

- **Happiness:** a signed scale with 0 neutral and no caps. It settles toward a target
  set by luxuries (each with diminishing returns, so variety pays), contraband and
  hunger, below neutral with no luxuries. A content population buys fewer luxuries
  (PRD-4, SYS-1).
- **Productivity and growth:** 1× at neutral, rising toward a ceiling and falling toward
  a floor with diminishing returns. The floor lets a miserable planet just feed itself:
  poverty is sticky, not a death spiral. Unhappiness slows growth (PRD-5, PRD-2, PRD-6).
- **Eight luxuries,** six regional and two from the fringe, so luxuries are carried and
  distant planets have something to sell (PRD-1, PRD-8, GEN-6). Names are placeholders
  (OPN-35).
- **One money supply per planet:** an unhappy planet raises its luxury reserves and so
  pays merchants more (PRD-10, SYS-3).
- **Rebellion** is a weekly chance from unhappiness and debt, under one scale factor
  (ECO-13, SYS-16).
- **Garrisoning a conquest** is a weighed choice, not fixed (MIL-12, SYS-13).
- **Defence** is bought in proportion to income, and reserves beyond a cushion raise its
  value; deep treasuries at wealthy core planets are intended (MIL-5, SYS-5, CHK-7).
- **Checks:** border planets may change hands often (CHK-6 to 40% a year, the
  most-traded planet at most twice a year); reserves must level off, not stop at a growth
  cap (CHK-7); happiness must spread out (CHK-12).
- Held in reserve: output per head falling with population (OPN-38).

### 2026-10-18 · Phase A round 2, design changes

Agreed with the human in conversation, written straight into the spec as `proposed`.

- **War pacing:** the number of wars is no longer a suing term; weariness a month at war
  is. The winner hears no offer before `dip.min_war_days`, and holds out for what it
  hoped to take, a hope that fades. Money beyond a reserve votes for war. Target: each
  faction at war a little more than half the time, wars of one to three months (DIP-3,
  DIP-4, SYS-12, CHK-8).
- **Rebellion:** hunger drains happiness (PRD-2). A planet fails on a long deficit or on
  long hunger and misery; with no vassals it turns pirate, with vassals it secedes and
  its old faction declares war (ECO-13, PIR-3, SYS-16). Rebellions continue through the
  warm-up (GEN-10). A failing root with vassals is open (OPN-37). World generation stays
  as it is: where piracy lives should come from the mechanics.
- **Blockades:** an army at war can attack an enemy's gate, defended at a share of its
  holder's static defence. Captured, it's a discrete blockade, shut to all but the
  captor's faction, which can exit there. Unheld, it's retaken by any force of the
  holder's faction; it lifts with peace. Blockades are facts; travellers route around
  known ones and find out at the gate otherwise (MIL-17, WLD-12, WLD-13, INF-2, SYS-13,
  CHK-6).
- **Capture:** the conquering army garrisons its prize for `capture.hold_days` (SYS-13).
- **Round 2 tuning:** `value.aftermath_months` 2 → 8, `defence.per_spend` 0.005 → 0.01,
  `value.blockade_months` 8, `rebel.shortfall` 0.5, `rebel.days` 90; CHK-8b's band 2 to 5
  (MS-8's note).

### 2026-10-18 · MS-8, the harness and Phase A round 1

- **Tools:** experiments, checks with proposed bands, and an HTML report, using only
  Python's standard library (ARC-8, CHK).
- **Fealty:** swearing into one's own branch is refused, and a siege ends without
  capture once the planet is no longer hostile (FAC-2, SYS-13).
- **Round 1** (tuning, not design):
  - `prod.labour_per_capita` 3.5 → 8;
  - war-vote weights w_strength 1 → 0.1, w_targets 0.3 → 0.05, w_idle 0.2 → 0.1;
  - `dip.declare_threshold` 1 → 1.5.
  Population now holds and conquest slows (MS-8's note).

### 2026-10-18 · MS-7, spies

- **Hiring:** spies are a budget option at war, hired from idle independent traders on a
  secret contract that doesn't count as membership (INF-13, SYS-17).
- **Rounds:** to the least recently seen enemy market in range. Cover trades lower
  suspicion; a visit without one raises it.
- **What they see:** armies forming or stationed there, recorded as sightings that reach
  home and the threat check.
- **Caught:** cover blown on inspection; the contract ends; the `caught` deed; an attack
  by the planet's commanders.
- **EXP-4:** `spy.enabled` turns spies off.

### 2026-10-18 · MS-6 part 2, smuggling and suspicion

- **Pirate runs:**
  - posted weekly at havens from need and surplus;
  - offered on contact to bold independents, which sets the relation to neutral;
  - taken when free;
  - no contract, so the runner isn't a full pirate (SYS-16, PIR-10, PIR-13).
- **Smuggling** sells to the most populous known lawful market at a daily wish capped
  by `pirate.demand_cap`, as untaxed population spending (PRD-6, PIR-6).
- **Legal-goods runs** sell into the haven's market with a per-unit bonus (PIR-3).
- **Suspicion:**
  - held per root;
  - raised by contraband aboard and a high pirate relation, lowered by genuine trade;
  - inspections on landing at lawful planets, with intensity from policing and war;
  - caught means confiscation, a new `caught` deed, and suspicion (INF-14, SYS-17).
- **Policing** is a budget option valued by the productivity contraband costs (PIR-15).

### 2026-10-18 · MS-6 part 1, pirates

- **The pirate faction:**
  - a faction id with no root;
  - no diplomacy and no osmosis;
  - full pirates are off the Lattice, and pirate planets' gates are shut to everyone
    (PIR-1, PIR-2, WLD-12).
- **Flips:**
  - weekly by ECO-13's rule;
  - the governor turns with the planet; its vassals go free;
  - production goes to contraband;
  - forgiven debt is money created;
  - neighbours see it (PIR-3, ECO-13).
- **Pirate planets:**
  - their population buys contraband before luxuries;
  - they keep every commander who joins and budget only static defence (proposed);
  - capture restores production (PIR-3, MIL-12).
- **Broke commanders** turn pirate by risk tolerance if they know a haven (PIR-4,
  EXP-9's switch).
- **Pirate raids** *(proposed)*: target lawful planets within `pirate.range_days` by
  population; hunger raises the rate (PIR-3, SYS-16).
- **Engagements:** a cooldown after any fight in open space (proposed).
- **The Authority** posts clearing contracts paid from its treasury (FAC-14).
- **Warm-up:** no invasions during it.

### 2026-10-18 · MS-5 part 2, risk, raids, escorts and news

- **Risk:**
  - per sector, fed by raids and raiders' time in open space, cleared by patrols;
  - beliefs are seen at leg ends and planets and shared (SYS-19, INF-6);
  - merchants charge believed route risk on their cargo (SYS-7).
- **Raids** *(proposed)*: spare commanders sortie toward the nearest believed-enemy
  planet, engage enemy members in range, take loot up to capacity, and sell it at home
  (MIL-15).
- **Escorts:** hired at a stop from armed characters idle there, by the expected-loss
  formula; they travel and fight with the merchant and are paid at the trip's end
  (TRD-8 to TRD-10).
- **Sorties:** out toward a planet without landing, held at a standoff, then home. They
  serve raids, war scouting and patrols.
- **Warnings and garrisons:**
  - sightings record intent and power;
  - a governor warns its liege of an army coming for it;
  - relief can garrison before a siege (MIL-11, INF-12).
- **Security missions** patrol a planet's own space when its believed risk is high
  (MIL-5).
- **DIP-5:** war and peace are facts. Governors, merchants, raiders and patrols act on
  them; osmosis, gates and the vote use the truth.

### 2026-10-18 · MS-5 part 1, war

- **Correction:** escorts come with risk in MS-5, not MS-6 as MS-3's entry said; MS-5's
  scope already lists them.
- **Diplomacy:**
  - weekly war vote and suing with first-guess weights;
  - no declarations in the warm-up;
  - relations between roots, forgotten by a new root and inherited by a captured root's
    heir;
  - declarations take effect at once until DIP-5 is built (SYS-12).
- **Combat:** damage carries between rounds; zero-power ships go first; the strongest
  fleet's risk tolerance sets the retreat point; pods land at the nearest planet not at
  war with the pilot (SYS-14).
- **Defence:**
  - static defence is a budget option bought in units of monthly security spend;
  - defence and invasions are worth more at war and on the border;
  - static defence rebuilds daily when not besieged (MIL-5, SYS-5).
- **Invasions:**
  - a one-unit budget option on P(win) = A² ÷ (A² + D²);
  - vassals answer by opinion;
  - armies move as one around enemy gates;
  - static defence is only damaged once the defending ships are gone;
  - relief goes at P(win) of at least a third, or the call goes up the tree;
  - keep or grant scores protection by travel days (SYS-13, FAC-8, FAC-9).
- **Capture of a root:** its most populous vassal becomes the root, with the wars.
- **Goods ledger:** capture losses and destroyed cargo are recorded. A merchant carries
  one good at a time.

### 2026-10-18 · MS-4, politics

- **Opinion** fades lazily (the same as a weekly pass) and keeps the last
  `rel.recent_deeds` deeds per relationship (SYS-10).
- **Tribute** is paid at the vassal's monthly payment on its income since the last one,
  cascading; the liege's tools are rules: raise on the loyal when in the red, lower for
  the wavering, each a deed, with `deed.tribute_lowered` new (SYS-11, FAC-12).
- **Defection** goes to the rival root that thinks best of the defector within
  `fealty.threat_days`, else independence; a "not set" time is now `kNever`, not −1
  (SYS-11).
- **Budget:** commanders and patronage as unit options valued in money per month, with
  the `value.*` heuristics; risk eases diminishing returns as
  `budget.diminishing ^ (1 − risk ÷ 2)`; the existing commanders are funded first
  (SYS-5, SYS-9). Every value is a first guess for Phase A.
- **Commanders** serve at their governor's planet in peacetime; starting commanders are
  one gunship each, up to `gen.commanders_per_income` × income (GEN-9).
- **Dues** at each planet's monthly payment; the Authority keeps its surplus until it
  can hire mercenaries (SYS-20).

### 2026-10-18 · MS-3, characters, movement, information and trade

- **Order:** fealty trees (GEN-8) and governors (GEN-9) are built in MS-3, ahead of MS-4,
  because faction merchants, sharing and couriers need them. Escorts move to MS-6 (no
  risk before pirates); sightings to MS-5.
- **Ships:** every culture has four classes (courier, scout, freighter, gunship) at three
  tiers, from per-class stats scaled per tier and varied per culture, as placeholders for
  the content round (OPN-35).
- **Movement:** journeys are routes of legs; open space is straight legs with known
  times, interpolated by the kinematic step, which hashes only ships something could
  happen to (TIM-5, TIM-6). Fuel is per Lattice transit, at the last landing's price.
- **Facts** are per-market price records; members are governors and holders of standing
  contracts; members share on landing at a faction planet and on meeting in open space
  (INF-4, SYS-15).
- **Merchants:** slice-by-slice leg sizing, cargo aboard sold first, docking time, a
  faction merchant heads home when away, idle merchants explore stale markets (SYS-7).
  Every root offers a fixed salary until the budget model exists (SYS-9).
- **Missions:** courier missions are a share of the liege-to-vassal runs; roots post
  trade scouting as planet-level missions open to anyone *(proposed)*; missions are round
  trips paid on return; reputation is missions completed (SYS-8, REL-7).
- **Spending:** a ship of the class that has paid (freighter or gunship), added or
  replacing the cheapest one tier up; broke characters sell ships (SYS-8, PIR-4).
- **Found, not acted on:** merchants can't fix the starting values' food shortage, and the
  happiness loop is bistable (MS-3's note).

### 2026-10-18 · MS-2, world generation and the economy

Choices made while building, all *(proposed)* where they go beyond a rule:

- **Scale:** the planet count includes moons, every body a settled market (GEN-1).
  Distances are in sector widths, and reference travel speeds follow the prototype's
  scale, a week to cross a sector in open space and half a day on the Lattice (TIM-4).
- **Generation:** at most one system per sector, placed by smoothed random density with
  regions taking turns so each has enough planets (GEN-3); large systems split into
  inner and outer groups (GEN-3); fringe chosen toward edges and region borders (GEN-3);
  junctions where three or more roads meet an interchange (GEN-4); the producer repair
  never creates a new shortfall (GEN-6); seats of power are chosen now, for fuel prices
  (GEN-7, GEN-8); fringe fuel × `fuel.fringe_mult` (GEN-7).
- **Economy:** production runs before buying; a short budget scales life-support
  purchases down evenly; growth's excess is capped at 1; the variety threshold is a share
  of a luxury's full use, correcting SYS-1's formula, which made variety impossible
  (SYS-1). A tier below low is low × low ÷ medium (SYS-2). Events don't stack (SYS-4).
- **Osmosis** stops when the sale no longer covers the purchase, so it can never create
  money (SYS-6, ECO-1).
- **Saves:** each record lists its fields once; loading checks every index (ARC-9).
- **Found, not acted on:** with the starting values the world can't feed itself
  (MS-2's note). Tuning waits for merchants and Phase A.

### 2026-10-18 · MS-1, the simulation skeleton

- **Build:** the Godot binding is built with godot-cpp's CMake support, not SCons, so
  one build system covers the core, tests, runner and binding (ARC-11, ARC-12).
- **Determinism:** the RNG distributions are written in the core, and FMA contraction
  is off, so builds at different optimisation levels agree (ARC-6).
- **Event order:** events at the same time run by phase (scheduled, cadence, kinematic),
  then sequence number; `advance(dt)` covers `[now, now + dt)`; cadences are recurring
  events in the one queue (TIM-2, MOD-11).
- **Saves:** magic, version, payload and hash; config stored by key; a build reads only
  its own version (ARC-9).
- **Binding:** `make gdext` registers the extension itself, working around a Godot 4.7
  crash on the first discovery of a godot-cpp extension (ARC-4).

### 2026-10-18 · The spec is created

The planning drafts `FACTIONS.md` (2026-09-27), `ECONOMY.md` (2026-09-28), `TRADE.md`
(2026-10-12) and `CHARACTERS.md` (2026-10-17) were consolidated into `docs/spec/` and
removed from `docs/planning/`. They're preserved at the git tag `planning-drafts-1`. The
PR that made this change carries a coverage table mapping every draft section to its
rule.

Decided in the review rounds of 2026-10-17 and 2026-10-18 and recorded here for the
first time:

- **Process:** the planning folder is for ideation; the spec is the source of truth; drafts
  are deleted once formalised (README).
- **Characters:** stewards removed (REJ-8); standing politicians removed (REJ-9); the
  governor who keeps a conquered planet chooses its governor, preferring the capturing
  commander (FAC-9); pod death means reload and the game autosaves on landing (CHR-18);
  running costs are low, not zero (CHR-9); most couriers are automated (INF-8); the
  merchant path ends at rich merchant (CHR-11); patrols are procedurally generated, with
  optional paid security missions (MIL-5).
- **Fealty:** the fealty deal (FAC-5); tribute (FAC-6); patronage as investment (FAC-7);
  keep or grant (FAC-8); money and relationships as the only two systems, loyalty and
  favor as opinion read from each side, deeds and fading (REL-1 to REL-4); defection
  from sustained low opinion plus an alternative (FAC-11).
- **Merchants:** only the root pays faction merchants, who get the information network
  and run three trip shapes (TRD-3); independents run single trips (TRD-4); planet
  merchant fleets dropped (REJ-25).
- **Information:** every character has its own facts; sharing keeps the newest; for now
  only within a faction (INF-2, INF-4).
- **Contracts:** either side can end any contract with no penalty (REL-8).
- **How far the player can rise:** a player governor who leaves fealty becomes a root,
  by the ordinary rules (CHR-17). This closes the drafts' open question.
- **Standing** is the governor's or root's opinion (REL-5); local opinion is experimental
  (REL-6). Independent single trips are open to all but pirates; faction missions need
  membership (TRD-5, INF-10).
- **Piracy:** one collective pirate faction, an anarchy (PIR-1); broke commanders turn
  pirate, with the risk-tolerance split experimental (PIR-4); loot sells only to pirate
  planets, whose prices steer raids (PIR-5); no redemption for ships (PIR-7); pirates
  raid, don't invade (PIR-8); pirate planets make only contraband and live on missions
  and raids (PIR-3); the pirate relation as shield and suspicion (PIR-9, PIR-10);
  smugglers are the disguised pirates, in v1 (PIR-12).
- **Fuel** is a fixed local price in v1, not a good (ECO-11).
- **Production v1:** three life-support goods, three luxuries, one contraband (PRD-1);
  growth from the scarcest life support (PRD-2); three goods per planet at high, medium
  and low efficiency, drawn partly regionally (PRD-7); labour shifts toward what pays
  (PRD-9); price from stock as a smooth curve shown in bands (PRD-10); efficiency events
  (PRD-11); the governor's growth factor from risk tolerance (PRD-3).
- **Diplomacy:** war, peace and ceasefire, with suing for peace (DIP-1 to DIP-3).
- **Sieges** in the simulation (MIL-10); a simple combat formula for now (MIL-13).
- **Simulation:** C++20 core with a thin godot-cpp binding (ARC-1, ARC-4); world
  generation in C++ (ARC-10); all milestones built before judging, small worlds for
  building, verdicts at v1 scale (SIM-2); the goals of stability then ablation (SIM-2);
  spies in v1, built last (INF-13, MS-7); academies and aliens out of v1 (SIM-3).

Proposed in the same rounds and not yet signed off (tagged `proposed`): the war vote
(DIP-4), declarations by courier (DIP-5), ceasefire terms (DIP-2), siege detail
(MIL-10), the tribute cascade (FAC-6), prosperity loss on capture (FAC-10), escort pay at
trip end (REL-9), refusing a call as a deed (REL-10), reputation (REL-7), full pirate
status (PIR-11), the pirate top-up (PIR-8), and every `proposed` formula in `sim/`.

### 2026-09-27 to 2026-10-17 · The planning drafts

Four rounds of drafts and reviews, merged as PRs #24–#34. Their content is in the spec;
their text is at the tag `planning-drafts-1`.

## Rejected

Ideas considered and dropped. Don't reintroduce one without a new reason.

| ID | Rejected | Why | Replaced by |
|---|---|---|---|
| REJ-1 | The Lattice as a natural wormhole | Breaks the built, trucker's-highway feel | WLD-1 |
| REJ-2 | A committee of three powers running the Lattice, with proxy wars and cores that never fall | Static | Emergent fealty trees and the Authority (FAC-2, FAC-13) |
| REJ-3 | A Trade Authority with planets and a large army | Makes it a player in wars | Hired mercenaries (FAC-14) |
| REJ-4 | Three fixed factions | Static | Seats of power in an emergent structure (FAC-2) |
| REJ-5 | Faction- or culture-specific Lattice technology | Variety belongs to hardware | WLD-20 |
| REJ-6 | "Threader" | A speech-to-text error | The Lattice Drive (WLD-8) |
| REJ-7 | Pirate range bounded by Lattice fuel | Pirates don't use the Lattice | Slow open-space travel (PIR-2) |
| REJ-8 | Stewards running planets for governors in the field | Characters rise organically instead | FAC-9. *Reversed 2026-10-22:* governors now sail with their own fleets, and stewarding is a way up for merchants and spies (FAC-16) |
| REJ-9 | A pool of standing politicians without planets | No job once governors are chosen from existing characters | FAC-9 |
| REJ-10 | Prisoners, ransom, exchange, captivity | Clunky, and from a historical setting Lattice isn't in. Never in the game. | Escape pods (CHR-15) |
| REJ-11 | A closed money loop (wages from production) | Money bunches up in one part of the economy | ECO-1, ECO-5 |
| REJ-12 | Governors owning and lending fleets | Breaks the player's ownership of their ships | CHR-8 |
| REJ-13 | No fleet running cost at all | Money piles up and fleet size isn't tied to income | Low running costs (CHR-9) |
| REJ-14 | Favor as a currency or ledger, alongside loyalty and money | Three systems where two do the job | REL-1 |
| REJ-15 | Reputation or opinion penalties for ending contracts | Players mustn't feel locked in | REL-8. *Narrowed 2026-10-22:* abandoning a mission counts as failing it (MSN-3) |
| REJ-16 | Money from population alone | A blockaded planet would keep printing income | ECO-1 |
| REJ-17 | Money from trade taxes alone | Doesn't explain where money enters | ECO-1 |
| REJ-18 | Private producers and shop owners | Accounts without decisions anyone sees | ECO-2 |
| REJ-19 | Dropping gate dues without going pirate | A closed exit the player can't explain | ECO-10 |
| REJ-20 | Resetting a new pirate planet's productivity | A special case | Low cost base (ECO-14) |
| REJ-21 | Goods destruction as a money sink; sinks only in combat and conquest | Money keeps circulating, and piles up in peace | ECO-5 |
| REJ-22 | Dependence, or lost tax base alone, as contraband's downside | Not sensible; too weak | The productivity penalty (PRD-6) |
| REJ-23 | Discrete price levels internally | Every merchant sees the same jump and herds | Smooth curve shown as bands (PRD-10) |
| REJ-24 | Agent auction pricing (BazaarBot style) | Hard to tune and read; beliefs already give emergence | PRD-10 |
| REJ-25 | Planet merchant fleets | No motivator once merchants are characters paid by price | TRD-1, TRD-3 |
| REJ-26 | The planet as matchmaker for convoys and escorts | Adds waiting, duplicates price | TRD-2, TRD-8. *Narrowed 2026-10-22:* top-ups for planets that can't bid (MSN-8). *Narrowed 2026-11-26:* supply orders, the planet's own price carried to a producer (MSN-15) |
| REJ-27 | Rust with gdext for the simulation | 0.x with breaking changes, few shipped games, weaker Windows story | C++ (ARC-1) |
| REJ-28 | Fuel and munitions competing with cargo space | Makes buying consumables feel bad | ECO-12 |
| REJ-29 | Separate legality lists for the Authority and each faction | Unreadable | PIR-14 |
| REJ-30 | Catalogue equipment through the supply chain | Too specific | PRD-14 |
| REJ-31 | A supply chain of pilots | Replaced by academy worlds, which were then dropped too (REJ-39) | CHR-6 |
| REJ-32 | Governors hiring procedurally generated escorts for planet convoys | Planet convoys are gone; escorts are characters | TRD-8 |
| REJ-33 | The invading commander automatically becoming governor | The keeper chooses, preferring them | FAC-9 |
| REJ-34 | A fracture-pressure rule by distance or size | Emerges from deeds | REL-4 |
| REJ-35 | Pirates as individuals, enemies of everyone including each other | Simpler as one anarchic faction | PIR-1 |
| REJ-36 | Purely random production draws | Every good ends up close to everywhere | PRD-7 |
| REJ-37 | Trading standing for money | Money is never traded for opinion | REL-1 |
| REJ-38 | A greed trait | Risk tolerance covers it | CHR-4 |
| REJ-39 | Academy worlds training crew of their culture | Not needed; new characters start at low level | CHR-6; crew hiring stays open (OPN-36) |
| REJ-40 | Bounties for taking part in a war action | Pays for turning up, not for fighting | Bounties for kills (MIL-18); spoils weighted by days in the siege (MIL-19) |
| REJ-41 | Governors ordering their commanders onto missions | The one forced choice in a design where everyone chooses | Objectives as missions (MIL-2). *Narrowed 2026-12-12:* a planet sends its own commander to an alarm nobody took (WLD-9) |
| REJ-42 | Acknowledgements and resent messages; couriers that nothing can stop, even a blockade | Protocol state for every character, or no fragility at all | One-way messages with deadlines and defaults (INF-16) |
| REJ-43 | Spawned mission kills lowering a sector's risk | Invented targets would change real decisions, and belief and truth would drift apart | The hunt counts as patrol time (MSN-6) |
| REJ-44 | A rule keeping a governor at home during a siege | Leaving is the governor's own risk call | The steward runs the planet (FAC-16) |
| REJ-45 | A 3-month minimum term for commanders, as for sworn scouts | Measured: commanders −32% (all 8 worlds), lures 72 → 321 a world a year, bonuses paid +27%, bankruptcies +47%; a bonus is a ship's worth paid at each move, so short terms buy churn (MIL-23's history again). The human: "commanders are longer term investments" | The bonus buys 12 months (MIL-23); sworn scouts, with no bonus, keep 3 (INF-9) |
| REJ-46 | A market with its own money, apart from the citizens' | Nobody owned it, so the margin of every trade piled up there. A limited till left 56% of merchants' trips at a market that couldn't pay; an unlimited one, with new money paid to citizens, shrank the world from 118 to 91 million people and halved the levy (8 seeds, 5 years) | Two purses (ECO-17) |
| REJ-47 | Characters paying living costs to the port they're in | A transfer invented to move savings back to citizens. The human: "characters should find ways to spend money, not this artificial transfer… There's always a bigger ship or another fleet or a fight that reduces your fleet." | Give them something to want: ships, fleets, and for governors a vassal |
| REJ-48 | Every player's game running its own copy of the simulation, with only the commands shared | The human: "Having 4 local copies of the sim seems like an antipattern." It also rests on every machine computing the same (ARC-6 promises that on one platform only), and a world that's drifted apart is hard to find the cause of | One simulation, on the server (NET-5) |
| REJ-49 | One player's game deciding for everyone, or each player's game deciding for the area round it and handing over when two meet | The first ties everyone to that player's machine and their leaving. The second has two games flying the same fleet when players meet, and a handover in the middle of a fight. The human: "Since bubbles can be independent having 1 host will cause problems." | A server that's nobody's game (NET-2) |

## Retired IDs

None yet.
