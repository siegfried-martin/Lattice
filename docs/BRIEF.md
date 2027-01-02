# Lattice: project brief

*A code-free summary of the game and where it stands, for brainstorming outside the
repo. Current as of 2026-10-18. It condenses `VISION.md`, the prototype docs
(`WORLD_AND_TRAVEL.md`, `COMBAT.md`), `ROADMAP.md`, and the full game's specification in
`docs/spec/`, whose rules are cited here by ID (FAC-8 and so on).*

## The pitch

Lattice is a space sandbox set in a living simulation. Factions hold territory and
fight over it. An economy produces real goods and moves them on real ships. Named
characters run their own fleets whether or not the player is nearby. The player joins
in whatever role they like: trade moves prices, fighting moves borders, and their
reputation follows them.

Tying the map together is **the Lattice**, a network of wormhole highways that makes
a vast map reachable for any ship that can enter it.

The main inspiration is **Escape Velocity**, plus what it never had:
- real faction wars over territory that changes hands;
- persistent fleets;
- a working economy;
- skill-based real-time combat that doesn't ask the player to master vector thrust.

The audience is sandbox players (Starsector, Mount & Blade, X4). They enjoy building
up power in a world more than being tested by it. The risk to design against is
boredom at hour thirty, not frustration in hour one.

## Design pillars

- **You choose how to play.** Summoner, explorer, merchant, warfighter and casual are
  all first-class paths (see below). No path is gated behind combat skill.
- **Difficulty is where you go and what you bring.** There is no difficulty menu.
  Geography, ship, crew and money set how hard the game is. Safe space is really
  safe, and the player can see the danger gradient before entering it.
- **Pressure is chosen.** The player sees a cost before committing to it and can back
  out. There are no forced fights and no ambient dread.
- **The player makes the difference.** Hired help is a convenience. An engaged player
  at any station does better than the crew member they replace.
- **Progression is access and reputation**, not an XP bar. Standing with a faction
  opens its markets, equipment and trust.
- **The world is a simulation, and the screen is a window onto it.** Entities exist
  and act when unseen. Nothing important is invented just because the player looked.
- **Travel feel comes first.** Other systems are built to fit it.

### Playstyles

These are examples of how the systems combine, not classes.

| Playstyle | Looks like | The challenge |
|---|---|---|
| Summoner | Big ship, turrets, hired gunners. You drive slowly and they fight. | Money and crew quality |
| Explorer | Fast scout heading for the corners of the map, running from trouble | Distance, self-reliance, knowing when to leave |
| Merchant | Trade up and hire escorts (easy mode, earned) | Markets, routes, what you spend on protection |
| Warfighter | Gunboat with a faction, pushing into enemy territory | As much as you choose to take on |
| Casual | Safe sector, small missions, the occasional missile flown into a pirate | Very little, and only when wanted |

## The signature: you fly the missile

Fire a missile and the view goes with it; you steer it into the target yourself,
around obstacles and enemy blockers. This sidesteps the classic space-combat problem
of 3D interception. Ships are slow and munitions are fast, so the skill is steering a
fast thing precisely, not wrestling a slow ship into position. It's a signature, not a
requirement: a summoner may never ride a missile.

## What exists today (playable prototype)

### Open space
- **The world is the simulation's,** running while you fly: 10×15 hexagonal sectors, about 120 planets and moons,
  factions and pirates. Its clock stops when you land.
- Sectors are wide and flat and form one continuous volume. Nearly everything is near one level, with just a little up and down.
- **The map is discovered.** It starts black, and being in a sector for the first time puts it and those next to it on the map. Nothing shows of the rest, except a mark where a job would take you. A new game starts at a planet off
  the Lattice, well out from the middle.
- **The map (M)** shows, of what's been discovered, roads, planets, sectors by name, whose people live where (a colour for each culture and for the CTA, full in the middle of its space and fading toward its borders, with a key), who holds what, and which planets
  changed hands lately. A faction goes by its leader's name. Pointing at a planet says who governs it, its faction, its culture and who its people are, how rich and how well defended it is, and what it exports. A sector someone names on the channel is marked, and pointing at one says whose it is. It zooms, from the Lattice and
  who holds each sector down to every gate, and can name the sectors. It opens in port too, and any job on the board can be shown on it
  before you take it.
- There's a real up and down: no roll, and a ceiling and floor you bounce off.
- Your current sector renders fully. Neighbouring sectors show only their planets,
  pushed back and hazed so they read as distant.
- Flight uses momentum and a mouse reticle the ship turns toward. There's a
  climb/dive limit. Small ships pick up speed much faster than big ones, hard turns cost some speed
  until the ship straightens, a slower ship turns tighter, and braking stops at zero (press again to reverse).
- Hitting anything bounces you and cuts your speed: planets, stations, asteroids,
  other ships (which get knocked away).
- **Asteroids drift at all sorts of speeds,** and now and then a fast one comes through. One that hits you does a little damage. Shoot one
  enough and it breaks into smaller ones, and those again. The smallest leave a little scrap to sell.
- **Systems** are groups of one to four planets in a sector, two in three with only one. About half sit off the network, most of them single planets, all over the map. About a quarter of planets have one
  to three moons, and no system has more than five planets and moons in all.
- **Service stations** sit beside a few Lattice interchanges, and at every rest stop: an exit where nobody lives, on the long empty stretches.
- **A road is in a sector or it isn't.** It goes through the middle, and every inhabited sector it enters has an exit.
- **Docking stations** stand round every planet and moon: two to four at a planet, the more the stronger its defences. Each is two columns with
  gun turrets, bridged together. Large ships dock between the columns, small ones at the sides. More turrets, only small balls, hang far out and
  well apart. They shoot at pirates who come near, unless the planet is the pirates' own; named pirates know to stay away. Guns on the ground come up only when the planet is besieged.
- **Landing** means docking at one, for every ship. Fly slowly to a free slot, not minding the height much, and "Z - Land" appears. Z opens the landing menu, where you can
  refuel, trade, buy a ship and take a job. The ship eases into the middle of the slot and the game pauses. Ships slow down near a planet's surface.
- **No instructions:** the game doesn't explain how to dock. Other ships do it all the time, and Z says why if it can't be done.
- **Hop lanes** are high-speed lanes between planets, open to any ship, one each way, stacked one above the other. They
  join a system's planets to each other and to their Lattice gate. A planet off the Lattice can have one too, from near its
  sector's edge on the side of the nearest gate. Not everywhere has one: about six in ten of the places that could on the Lattice, and four in ten off it.
- **Raiders at a Lattice gate turn its hop lanes dark,** for you as for everyone: you fly the stretch, or drive them off and the lanes light again.
- **Asteroids** come in drifting, tumbling clusters and belts, some in every system. Hitting one hard
  damages the hull, and they block weapon fire, so a rock field is cover.

### Ships
- **Each culture has ships of its own** besides these: seven Smaxian, heavy at the bow in mismatched plates, some with tusks for ramming; three Traxian, armoured and repeated, two of them
  shaped like fish; seven Flaxian, smooth with swept wings, and carriers whose small craft ride outside. A planet's yard builds the Trade Authority's ships and its own culture's, and the
  Authority's fill the steps a culture has no ship for. No yard has them all: what's for sale is a mix that changes over the weeks, mostly the planet's own culture's, with some of the
  Authority's, and near another culture's space (the core and the gaps, above all) a few of theirs. They aren't balanced yet, but each has its character: the Smaxians are fast and short of reach, so they have to get in close, with the most hull, and those with rams more
  still, with bows that halve the harm from ahead; the Traxians are slow, and made to stand off and bombard.
- **The Smaxians' weapons are their own:** a laser that reaches half as far, burns twice as hard and overheats twice as soon; a blocker of solid scrap that stops guns and lasers as well as
  missiles; javelins, which fly straight and aren't steered; a ram on the bow, which wrecks what it hits at speed and barely marks its own ship; and an afterburner (Shift), well over top
  speed for as long as there's Lattice fuel to burn.
- **So are the Traxians' and the Flaxians':** Traxian cannons reach twice as far, and their missiles are slow, long-burning and hit very hard over a wide blast. Their two masters back away
  at twice the speed they go ahead, and each carries a mine: pieces left where they're dropped, which go off against a ship that touches one, and all together when the right button is
  pressed again. Flaxian cannons are short and heavy and their missiles light and fast. A Flaxian ship has bombs where a blocker would be: an EMP bomb, which slows every ship and missile
  near it when it's set off and harms nothing, or a conventional one, which goes off only against a ship it hits. Mines and bombs run out until the ship lands.
- **Thirteen ships of the Trade Authority's, in lines of work,** found all over. Everyone starts in a **shuttle**, a square and ugly van of a ship, with one gun, room for messages and a little cargo, and no
  Lattice Drive.
  - *Merchants* choose first between cargo and the Lattice: a **heavy shuttle**, then **hauler** and **heavy hauler**, with the most cargo, half as fast again in open space, a turret and a missile, but
    no Lattice Drive; or a **lattice shuttle**, the cheapest ship to buy, then **freighter** and **heavy freighter**, with a drive, less cargo and a light turret.
  - *Warriors* choose first: **scout** and **advanced scout**, fast in a straight line, lightly armed, with a drive; or **fighter** and
    **gunboat**, more nimble and better armed, without one. Both lead to the **warship**, a big step up, with two fighters in its bay,
    and the **capital ship**, huge, with two gunboats in its own. What's in a bay comes out when a fight begins,
    and yours when you say so: then it's one of your fleet.
- **The Lattice Drive** is the equipment that opens the Lattice. Which ships have one is part of what they are.
- **Told apart from afar:** haulers are rows of round tanks, freighters and lattice shuttles have a ring at the stern, scouts are needles with swept wings,
  fighters are short and broad, and warships are blades with a tower.
- **Most captains fly one ship.** Merchants have three at most, and warriors get company only once they have a warship.
- **Missiles** are for everyone but the shuttle: one or two on most ships, six on a gunboat, twenty on a warship and thirty on a capital ship. Landing refills them.
- **What a ship carries is a list of items:** cannons, lasers, missiles, blockers, each with a size and a weight, and each ship can carry so much weight.
- **The outfitter,** at any shipyard: pick one of your ships, see it turn, click a mount and choose what goes on it from what the yard has. Cannons, turrets, lasers, missiles, blockers, mines and bombs of
  any culture, and an afterburner on the engines, as far as the mount's size and the ship's weight allow. Nothing's paid until you settle on it, and what comes off is bought back at half its price.
  *(Later)* A whole ship builder on the same page, with the hull's own sections to choose as well.
- **An autopilot and a gunner,** programs from the outfitter in four levels, from a few thousand credits to 200,000. They weigh nothing and don't show. The autopilot flies round your target in a wide circle while you're at the turret;
  the best are fast, pick the next enemy themselves and tilt the ship so you can see missiles coming. The gunner fires the turret while you fly, at enemies only, and never as well or as fast as you could.
- **Built from parts:** hull sections in a row, and mounts of a few sizes that each take certain weapons, light or heavy. Every weapon
  can be seen on the ship and fires from where it stands, and some mounts are open. Bare grey plating, with a stripe in the owner's
  colour.
- Their weapons are a first draft that follows each hull's combat power in the simulation.

### Everyone else
- **Most ships you see are characters in the simulation,** on real business: merchants, couriers, patrols, armies, pirates.
  - Target one to see who it is, its faction, where it's bound and what it carries.
  - You can follow it from planet to planet, Lattice included.
- **Pirates and hostile patrols attack** when they think they can win. Characters run when they're losing; the nameless fight to the death.
- **In a busy, orderly system patrols come for pirates** within seconds, whether they're after you or a trader. In nobody's space no one comes.
- **Fire on someone and their faction remembers,** until you land somewhere it doesn't hold. An army you've crossed sends a few ships after you.
- **A ship destroyed on screen is gone from the world,** with its cargo.
- **Others are nobody in particular:** traders and patrols near planets, and pirates who come for you, more often in dangerous sectors.
- **Nobody's space is dangerous:** traders cross it, and pirates go about in the open looking for them. You see them on the radar before they take an interest in you. The better kept a sector is, the fewer there are.
- **Pirates would sooner be paid.** When they catch you they say what they want over the channel and hold their fire for an answer: a small share of what your
  cargo and ship are worth, in credits or in cargo, buys a week without any pirate troubling you. Refuse or shoot, and they attack. Traders weigh it up the same way, and most pay.
- **Near a pirate planet they come out for you** within seconds, unless they've a reason to spare you.
- **You're a character too,** with money and fuel to pay for, and running costs for any ship beyond the one you fly.
  - You live by trade or by jobs: hauling, courier runs, scouting, patrols, passengers, bounties.
    A planet sets a job's pay aside when you take it, so you get what was agreed. A scout who passes an enemy fleet can go straight home to be paid.
    Away from the Lattice there are nearly always traders who want an escort, and pirate hunts are only listed if they're near.
  - **A job is local, or takes the Lattice,** and the board says which. A shuttle finds local ones: the Trade Authority's messages, passengers, and small
    urgent loads for planets that can't wait for a big ship.
  - **Some jobs are dangerous and pay for it.** Pirates are likely on the way. Work that goes by the Lattice isn't, and doesn't.
  - A big hauler without a Lattice Drive lives by bulk freight, which pays by the ton and the day.
  - Or by fighting: see traders safely through risky space, or hunt a pirate fleet the faction wants, paid for what you destroy of it.
  - Or in **tournaments:** planets hold them, three rounds of two evenly matched teams in lent ships. The more you've destroyed in your time, the better the ship you
    get. If it's destroyed you watch the rest of the round, and go on if your team wins. Win all three and the crowd pays.
  - Or by serving: sign on with an armada for a daily wage and a share of what it wins, or stand guard over a planet near revolt.
    In port you can let the days go by until something happens.
  - Lose your ship and you lose the cargo and the job. Insurance pays part of a bought ship's price, and a small free ship is waiting.

### Travel
- The intended feel:
  - Crossing sectors by engine is inconvenient in a gunboat and painful in a
    freighter.
  - A freighter on the Lattice covers the map faster than a gunboat can in open space.
  - Docked cruising leaves time to talk to other ships or read the map.

### The Lattice
- **Its own place:** a 1/9-scale replica of the map, directionally accurate, so
  going east on it takes you east.
  - Only its **gates** exist in open space, each at the true position of its
    counterpart.
  - Position and heading carry through a gate, so entering and leaving are continuous.
- **The tunnel** is an industrial box section: steel plating, glowing seams and warm
  median lamps.
  - It has two carriageways of two wide lanes each, with a median you can see across but
    not cross.
  - Traffic keeps right.
- **Two ways to travel:**
  - **Free flight** uses the normal controls inside the tunnel.
  - **Docked** cruises on rails at 80% of top speed; you step between lanes one at a
    time.
- **Lattice fuel:** the Lattice Drive burns fuel per kilometre on the Lattice (a
  freighter tank goes about 14 km). Running dry drops you into open space where you
  are; refuel at planets and stations.
- **Getting on and off:** each interchange has one exit, pointing at its planet, and one entrance beside it with a frame for
  each direction. When docked, keeping to the right lane past a fork takes the ramp.
- **Network shape:** whatever the simulation generates, usually five to nine highways.
  - Every road leads to the middle: each culture has roads of its own, and the only way from one culture to another is through the Trade Authority's core.
  - Where three or more roads meet, the straightest two run through as one, and the others end there. No sharp angles.
- **Junctions use junction gates**, blue gates that exist only inside the Lattice. The tunnel is lit blue around one, and arrows on
  the road are amber for an exit and blue for a junction.
  - Taking a ramp or lane into one brings you out of its paired gate on the other
    highway, merging from the right.
  - This came from two problems: a right-hand-traffic highway can't turn left across
    oncoming traffic, and in a world drawn as a tunnel around your path, real
    interchanges would show roads through each other's walls.
- **Navigation is on the HUD**, with no overhead signs (they blocked the view).
  - A **subway-line strip** shows the current road: the last stop passed, your
    position, and the next few exits and junctions with distances.
  - **Lane guidance** appears near forks.

### Gates, by colour
- **Green:** Lattice entrance, with two lead-up frames to line you up.
- **Amber:** Lattice exit.
- **Blue:** junction, inside the Lattice only.
- **Violet:** hop lane.
- Gates swirl on the side ships use, and are blank and dark behind.

### Combat (first prototype)
- **Stations:** the player holds one job at a time (pilot, turret gunner or missile).
  While you're away from the helm, the ship holds its course.
- **Weapons:**
  - **Auto-cannon**, from a turret or fixed guns in the nose. It also shoots
    down missiles.
  - **Blocker:** a canister that bursts into a pellet cloud
    and catches missiles. The gaps in the cloud are worth aiming for.
  - **Laser:** short range and high damage, with a heat lockout.
  - **Missile:** you fly it with the mouse to steer, W to boost (limited), S to slow
    and turn tighter, and A/D to dodge. It has a fuse, and left click detonates it
    early for reduced blast damage. Detonating is a way to salvage a near miss.
- **Test enemies:** a target drone, a hostile freighter (missile and blocker user) and
  a hostile fighter. They're deliberately beatable, with wandering aim, late reactions
  and poor missile leading.
- **Sensors:** ships exist whether or not they're drawn.
  - Only ships within sensor range (4 km) are rendered, on radar and targetable.
  - Ships in active combat persist beyond it.
- **Targeting** is Escape Velocity style:
  - Putting the reticle on or near a ship shows its name, and Tab targets it. With none there, Tab takes the ship
    nearest the reticle.
  - The same goes for planets, moons, docking stations, service stations and gates outside the Lattice. They show who holds them, the governor and
    the faction, and planets also their wealth, defences and exports.
  - R picks the nearest enemy, or the nearest ship outside combat. Pressing R again
    flips between the two nearest.
  - The target gets brackets in view and an info panel: name, whether it's the character's own ship or an escort, class, stance, range,
    speed, closing speed and hull.
- **Follow (F):** close behind a ship you're escorting, your own can keep station on it, loosely, as a person would. Touching the controls ends it.
- **Your own pages:** the character (U), with the job in hand and where you stand with people, and the ship (H). F1 lists the keys.
- **HUD:**
  - no job text unless something has to be done now, and what a key would do here (land, join, follow);
  - speed meter;
  - hull, missile, blocker and heat bars;
  - a heading-up radar (discs for planets, squares for docks, bars for large ships, dots for small ones), and a compass with a mark for the way the job goes. In the gunner's seat the
    radar turns with the turret instead, and the ship's own mark in the middle turns to show where the ship is heading;
  - who's after you, and whether this is pirate space;
  - the target panel;
  - a "MISSILE INBOUND" warning.
- **Sound (first pass):** weapons, hits, explosions, collisions and gates; engines that hum, a little higher with speed, and a rush of air on the Lattice; and
  three alarms: a missile fired at you, how near it is, and someone hostile on the sensors. Bigger ships and guns sound deeper. Three takes of a draft theme, three finished tracks, twenty-nine newer takes and seven from the Free Music Archive play shuffled as the soundtrack for now, the last with their credits on a page in the game.
- **The cockpit:** while you fly, the edges of the screen are the inside of your cockpit: a frame all the way round, with every instrument housed in it. Across the top are your character's section, the compass and the radar (or the route, on the Lattice);
  up the sides the speed and the pitch; along the dash at the bottom the channel's monitor, your ship's bars and the radio. Whatever opens has its name on it and its key in brackets, CHAT (Y), RADIO (K), SHIP (H), CHARACTER (U), and there's a button in the
  frame for what has no section of its own, KEYS (F1) and MAP (M). Each opens in the middle of the screen, growing out of where it is in the cockpit. A device (the monitor, the radio) opens in a window while the game goes on, one at a time; its key again,
  Esc or a click off it puts it away. More devices are planned, and there are bare stretches of frame for them.
- **The radio:** a little radio on the right of the dash says what's playing. K opens it: go on to the next song or back to the one before, or dislike one so it never plays again, in this world or the next. The songs that played before are listed
  there, and so are disliked songs, which can be put back. It opens in port and over the map too.
- **The channel:** while you fly, the people near you talk on an open channel: traders complaining about what they paid, someone asking after the planet they're bound for and someone
  else answering, a commander needling one from another faction. Ports and the Trade Authority put out notices: a siege, a gate shut, pirates in a sector, a planet short of food. A ship
  under attack near you calls for help. Sometimes a line is put to you and you can answer (1 to 4), or let it pass. A place someone names is marked on your map. It's all true, or true as far as
  the speaker knows: a trader's tip is as old as their last visit. The one thing that needn't be is a traveller's tale about themselves, and somebody on the channel will usually say so:
  one brags of the six pirates they saw off, another says they'd have run from two, a third says be careful there all the same. The same talk doesn't go the same way twice: it opens
  differently, has many ways of saying each thing, and whoever's about may join in or not. What you ask gets you something you didn't have, a price and where, or how strong the
  besiegers are against the ship you're in; nothing your map already shows. Nobody learns anything from it but you. In empty space the channel is silent, and in port it's off. On the Lattice
  you hear only the ships on your road going your way: anyone else is past before they've finished.
  A ship you answer becomes your target, or is marked until it's near enough to be, so "Hold on" to someone under attack is a promise you can keep.
- **Things found under way:** in open space, and most of all where nobody lives, something turns up ahead of you every couple of minutes, in gold on the radar. A derelict: fly to
  it for scrap, and then decide whether to open its lockbox, which holds credits or is bait for pirates. A trader with pirates on it, promising a reward to whoever drives them off. A
  ship adrift with a dry tank, who'll pay well for some of your Lattice fuel. A trader going your way who'll pay for your company for a few kilometres, double if pirates come. A
  courier going the other way with a message for the port you're making for, paid when you land. A ship that wants something calls you when you're near, and you answer on 1 to 4. All
  of it can be flown past.
- **Rocks on the way:** every minute or so of flying through empty space there are one to three small rocks ahead, a few degrees off your nose: near enough to your course to shoot without
  turning off it, and not in your way. Each is small enough that a few rounds turn it to dust, and there's scrap in it, sold at your next landing. None near planets, stations or asteroid fields.
- **Rocks are bigger at the small end:** no rock anywhere is under 4.5 m now, and one of 7.5 m or less is destroyed outright and gives its scrap, so a rock takes one less round of breaking up.
- **Slipstreams:** every minute or two in empty space, wild Lattice energy breaks through ahead of you: one to three small portals, the swirl of the Lattice's gates in a round shape that won't
  keep still. Each is a little to one side of your course, so you steer a little for each and never far. Flying through one carries your ship 30% faster, and each one more adds to it, up to
  three, for about twenty seconds after the last. You do nothing to get them. They work in a fight, so a slow ship has a way to run if there's one ahead.
- **No games in a window:** the trawl (a bucket thrown astern for drifting gold) and the visor (one shot at a knot to open slipstreams) were built, played and dropped. What's done under way is
  done by flying the ship and firing its guns.
- **A call that wants an answer is said over the view:** when someone's waiting on you (a ship you hailed, one that called you, a call for help, pirates asking a toll), who it is, what they said
  and what you can answer on 1 to 4 show near the top of the screen, as a warning would but steady and not in red, until you answer or they stop waiting. Talk you could only join in stays on the monitor.
- **No weapon wear:** weapons wearing with use, the bench for putting them right and the port's service were tried and dropped. The ship you fly still costs nothing by the day; the rest
  of your fleet does.
- **Hailing:** target a ship in open space and press L, or use the button on its card in the chat, and it answers on the channel. You can wish it fair flying, ask where it's bound
  (the place is marked on your map), and when it would do some good, ask for more. Under attack, a patrol or a commander in their own faction's space comes for nothing, since pirates
  are their business; any other armed ship names a price and comes if you pay it; an unarmed one calls it in and tells you where the nearest port is. Out of Lattice fuel, a ship with
  a drive sells you enough to reach a pump, dearly. And a pirate will name the price of being left alone before they've come for you. Whoever comes to help fights until your attackers
  are dealt with, then goes back to their own business.
  It's on a little monitor on the left of the dash: the last few things said, and what you could answer. Y opens it in the middle of the screen as Global chat, with everything said lately (more than chat is to come there, news and the like).
  It scrolls, and the names in it can be clicked, which tells you beside the log what's known of them: who somebody is, and it marks or targets their ship; a planet's governor, faction, people, wealth, defences and exports;
  who holds a sector and what's in it. From a place you can go on to the map.
- **Collisions:** ships don't pass through each other.
  - In open space they push apart.
  - On the Lattice, traffic follows the car ahead, yields and changes lanes.

### Your own fleet, a governor's service, a planet, and a faction
- **A fleet of your own:** up to four ships, bought at a yard, flying with you. Set it defensive or aggressive, or send it after a target. If your ship is lost you take over the next.
- **Serve a governor:** ask in port, and it takes you on if you're worth the pay. You get a monthly wage, its faction's enemies, and now and then orders: help
  a besieged planet, join an armada. You can refuse, and your lord thinks less of you.
- **Govern a planet:** say you'd take one. Your lord may give you one that has lost its governor, or an armada you're with may give you the one it takes, which is the usual way.
  While you're there you set its taxes, order what it builds and hire its commanders. When you leave, a steward keeps to what you set. You get a share of its income. Tax it too hard and its
  people grow restless, leave it weak and it's taken: either way it's gone. A richer planet pays more, though not in proportion, and wants a stronger and better-known governor.
- **Have a say in your faction:** at home you say which wars you're for and against, and who should get the planets it takes. Your vote counts by how many planets answer to you.
- **Send a fleet:** pick an enemy or pirate planet, and one of your commanders leads whoever joins for the pay. You pay, and go with them. What they take is yours if your faction agrees.
- **Lead a faction of your own:** break away, and it's war with your old one. Or take your planet over to a lord you like better. Governors who trust you and can't stand alone may answer to you if you ask, and a present helps.
  As leader nobody goes to war without your word, and you make peace on the terms you're offered. Go against your lords and they'll remember it.

### Playtest verdicts so far
- The travel prototype was the first attempt at the speed and scale of space that felt
  right. The whole game was rebuilt around it.
- Flying a missile into a target felt hard but rewarding: "really accomplished."
- The missile fuse (unspecified, but picked up from the design) works well.

## The full game (from the spec)

The design of the full game is settled enough to build its simulation. In brief:

- **The shape of the map** *(culture round, first step built)*: the Trade Authority's core in the middle, and three cultures round it that don't touch. Two factions
  start in each culture, and none holds planets of two. Between each two cultures runs a gap about a sector wide, with a few independent planets in it and a pirate enclave at
  its outer end. Each culture's rare resource is at its outer edge, with a few pirates beside it. Every culture's roads lead to the core, and there's no road from one culture straight to another
  (WLD-27). The Authority's core is a faction that fights no one but pirates: nobody can declare war on it, it takes no planets and no oaths, and its own never leave (FAC-13). On screen
  it's the CTA, as a faction and as a culture. The player can't govern one of its planets. Planets pay it dues: for access, more for holding a gate, and a little more for a hop lane (ECO-10).
- **A planet's people** (WLD-28): the cultures don't stop at a line. Every planet has a share of its people for each culture and for the CTA. Deep in a culture's space they're all its
  own; toward a border there are more of the neighbour's. A planet's culture is the one half or more of its people are, and along a border there's a band of planets with none: up to a
  sector wide near the middle of the map and up to two toward its rim, and in places not there at all. The shares are fixed for each planet. All they do for now is decide what a
  shipyard sells: a culture's ships are as likely as its share of the people. The map's culture colours fade and run into each other accordingly.
  Pirates fly the CTA's ships until they have their own, and a haven's yard sells only those (MIL-34).
  Still to come: each culture's own ships and weapons.
- **One kind of character.** Governor, steward, commander, merchant, scout, courier,
  escort, smuggler, spy, pirate and the player are roles, held as contracts that either
  side can end without penalty (CHR-1, REL-8). Everyone owns their own ships (CHR-8).
  New characters start at the bottom. There's one personality trait, risk tolerance
  (CHR-4).
- **Paths, not ladders** *(proposed, built)*: merchant, warrior and spy describe
  what a ship and the market tend to lead to, and none is gated behind another. One
  fitness score fills every post (governor, steward, commander), weighing fleet or cargo
  power, reputation, the chooser's opinion and culture (CHR-11, CHR-20).
- **Missions are the market for wants** *(proposed)*: anyone who wants something done
  posts a mission, and characters free to choose take what's worth it to them. Price
  still runs ordinary trade. One kind of mission serves every path: a payout fixed when
  taken, a deadline, and a gate on who can take it. Failing or abandoning a mission costs
  the issuer's opinion; completing one raises it and opens better-paid work. A mission
  may create a little free money where that's simpler than reworking the model, named
  and measured. Targets invented for a mission change nothing in the simulation (MSN-1
  to MSN-6).
- **The Trade Authority's board** *(proposed, built)*: at any lawful planet, "carry N units
  of X to planet Y for $Z". The Authority buys the cargo, sells it at the other end and takes
  the risk that the price moves; the carrier needs only a hold and gets a fixed fee. It knows
  prices from what its carriers report, and allows for them being old. Urgent loads of life
  support go to carriers it trusts (MSN-7).
- **Bounties on pirates** *(proposed, built)*: a risky sector has a bounty for a few kills or
  one named pirate, from the faction that holds it or from the Authority where no one does.
  The pirates are invented and their deaths change nothing, but the hunter's time there makes
  the sector safer, and the bounties stop when it is (MSN-6, MSN-10). Where raids are bad the faction also wants
  the real pirate behind them: it sends a party of its commanders to hunt that fleet down together, or posts the bounty for
  one hunter strong enough alone (PIR-23, built).
- **Battles between others** near the player are fought out on screen, and the player can join either side: by firing on the other, or by asking.
  Those they help remember it, and the side they fought for owes them a bounty for each ship they destroy.
- **Losing:** no capture, ever. A destroyed ship's pilot rides an escape pod, steered like a missile and faster than any ship,
  to a friendly or neutral planet; it can't use the Lattice. The insurance pays, and the player gets 5,000 credits besides to start again with (they begin with 10,000). If the player's pod is shot down they reload from the autosave made on
  landing (CHR-14, CHR-15, CHR-18). Each time the game is started it's a new random world, unless the saved game is asked for.
- **Two systems: money and relationships.** Opinion between characters is moved by deeds
  and fades over time. A vassal's opinion of its liege is loyalty, the liege's of the
  vassal is favor, and standing with a faction is its root's opinion of you (REL-1 to
  REL-5).
- **Factions are fealty trees of governors,** one governor per planet. The liege gives
  protection, patronage, intelligence and trade; the vassal pays tribute and serves in
  its wars. A conquering governor keeps a planet (installing a new governor under
  themselves) or grants it down the tree. Vassals defect after sustained low opinion when
  there's somewhere better to go (FAC-5 to FAC-11). *(proposed, ambition round)* The
  faction votes on who receives a conquest, leaning toward the lord who took it and
  away from any lord it would make too strong; the leader can overrule, which breeds
  resentment. A lord whose branch holds about half the faction's military power may
  rebel, likelier the less it thinks of its leader, and its old faction goes to war with
  it at once: rare, 0 to 5 times in five years. Lords with money for a war resent a
  faction that keeps them at peace (FAC-18 to FAC-20, DIP-4). The
  vote and the overrule are built: about a quarter of conquests go to a lord other than
  the one who took them, and a leader's veto of a war holds for three months. Rebellion is
  built too. A governor fed up with its lord goes over to a neighbouring faction, or stands alone if it's
  strong enough or remote; small factions join bigger ones; and those left behind remember who left. *(proposed)* Planets
  pay two taxes as income arrives: tribute to their liege (15% by custom) and a faction tax
  to the faction (15%), which the capital pays too. Taking more than custom sours a governor, less earns goodwill, and a
  liege takes all that loyalty allows. Planets save a year's income at peace and spend it at
  war. A starving or poor vassal can ask for less, and refusing costs the liege its
  loyalty. Patronage is for rebuilding conquered planets (FAC-7, FAC-15).
  *(proposed, built)* Governors command fleets of their own (an admiral; a grand
  admiral with vassals), and a **steward**, an NPC, runs the planet's economy and keeps
  it while the governor is away. The governor decides war and defence; the steward
  decides the rest. A governor can now die in battle: its liege picks a successor, and a
  dead root's steward inherits the faction (FAC-16, FAC-17, MIL-20).
  *(proposed, court round, built)* A governor keeps about 15% of its planet's income (less of a rich one's, more of a poor one's),
  tribute included, so the leader is the richest character and its vassals the next
  richest; the steward keeps 2%. Leaders keep a reserve and budget for the bounties
  they'll owe, and a short payday is shared out. Stewards vote, and spend their own
  money at court: gifts to the lord who'll pick their next seat, and made-up rumours
  about the rival that lord likes better, which can be traced back and turn two people
  against the sender. Stewards also pay for their planet's spy missions from the same
  purse, so saving for a seat, courting, smearing and defending the planet compete
  (FAC-16, FAC-21, REL-13 to REL-15). At war a steward sets aside a monthly spy
  allowance first, bigger when the enemy is close and the steward cautious, and may dip
  into its savings for it, so a planet at war is never left blind. Spies become freelancers paid by the job, and
  each trip weighs their stealth against the detection of the places they land, for
  smugglers too (SYS-17). When a leader's seat falls, the vassal with the biggest
  branch takes over.
- **Diplomacy:** war, peace and ceasefire between neighbouring factions. Each side of a war
  has a price for peace, what it would pay or wants paid; it moves with strength, losses,
  planets taken and time, and the war ends when the two meet. The loser pays tribute, but
  only what its treasury holds. A lord votes for a war when it could take something in it with the ships and money it has, or has commanders to raid with; strength, counted per planet, and full treasuries only make it keener. When one
  faction is far stronger than the rest, the others lean toward fighting it and away from fighting each
  other. A large faction is at war about two thirds of the time, mostly with other large ones, in wars of one
  to four game months (DIP-1 to DIP-8).
- **War:** armies with telegraphed intent cross open space from the nearest gate that
  lets them out; sieges grind down a planet's stations, then its own defences, over days,
  while couriers race to bring help (MIL-7 to MIL-11). News of an army spreads at once to
  the faction's planets in the same star system (INF-8). A captured planet keeps half
  its walls, because the attack only came in from one side (MIL-12). Near the player a siege is fought on screen: big ships
  trade missiles with the towers from a distance while small ones fight in close, hurt ships go back for repairs, and once one side's
  towers are down the planet itself is bombarded. Towers destroyed stay down until a project repairs them (MIL-10, PRD-21). Defenders who are outmatched stay under
  the planet's cover, where they lose little while its walls stand, and come out to fight once enough
  friends have arrived to win. An armada that hears of a siege may turn back to break it, and
  saving a planet pays as well as taking one (MIL-10, MIL-28). Planets buy defence as a share of income, more at war
  and more again from a deep treasury (MIL-5). Armies can also capture an enemy's gate: a blockade, shut to all
  but the captor, which cuts the planets it serves off from the Lattice until it's
  retaken or peace lifts it (MIL-17). Combat away from the player is auto-resolved
  (MIL-13). *(Proposed, escape round.)* Speed decides who gets away: small warships are
  fast, capital ships and small freighters middling, big freighters slow. A beaten fleet
  that can't outrun its pursuers fights on, so an unguarded merchant is usually run down
  and loses its ship and cargo. A ship that loses may be disabled rather than destroyed:
  the winner takes a warship into its fleet, or tows a freighter home and sells its load.
  *(Proposed, engagement round.)* Sides of about equal strength both fight: three
  fighters will take on four. Each round a side attacks, retreats (falling back while
  still firing) or routs (running flat out, not firing). Fleets defending their own
  faction's space, and slow fleets that couldn't get away anyway, stand longer. Nobody
  starts a fight it wouldn't stand in, so a lone patrol doesn't attack a squadron.
  Gates sit a stretch of open space from their planets. *(Proposed, boost lane round.)*
  Boost lanes throw ships across it too fast to be attacked, so travel stays easy, but an
  ambusher holding station at the gate switches them off just by being there. Ships then
  cross at their own speed into the ambush (a big freighter takes over a day), and the
  planet sends a patrol after a while: a short mission for a new warrior, a flat fee to
  reopen the gate, done the moment it's lit. The Lattice
  gate stays open throughout. Each lane stops short of both ends, leaving a stretch of
  open space flown at the ship's own speed, so no trip is free of risk. A raider driven
  off gives up the ambush and goes home. Small war parties raid gates for quick money;
  bigger fleets blockade the gate instead, which also besieges a planet too strong to
  take at once. Background trade was turned down a little to leave merchants more. *(Proposed, wealth round: built.)* A rich planet is a prize: its conqueror's
  army takes half its treasury, and wars and armadas weigh that (MIL-19). *(Armada round:
  built.)* **Anyone with a fleet can lead an invasion.** The leader posts a mission, "escort me",
  and pays whoever comes by the day, so it's mostly governors who can afford big ones. In a war the
  faction's treasury pays half. The leader stops hiring once it has the strength it planned for, and the
  two factions won't talk peace while either has an armada out against the other. The armada goes straight for a planet, or shuts its gate first so that help has to
  cross open space, which takes much longer. The faction votes on who gets the planet, and the
  leader starts ahead, even one with no planet yet. The armada stays together for as long as the
  leader pays it. After a win it stays one to four weeks, longer for a richer planet, while the
  defences are rebuilt, and catches any help that comes too late. A first level of walls is cheap and quick, and each one after costs more. Then it can go on to the next. A planet under siege can hire help the same
  way from its treasury. Otherwise treasuries go into projects. Walls are four times stronger than they
  were (MIL-26, MIL-28, PRD-21). *(Proposed, commander path round.)* Anyone can be hired as a commander: a
  hire gets a signing bonus worth a gunboat, which buys an unarmed recruit its
  first one, and its wage buys it more over time, so poor planets make commanders
  and rich ones lure established ones away with better pay (MIL-23, MIL-24). A rich
  merchant whose escorts cost more than a wage keeps a guard on retainer (TRD-19). Pirates go where trade is rich (PIR-16), and growth needs a variety of
  luxuries, no one of them counting for much on its own: a planet eating many kinds grows
  faster, one eating few barely grows and bids harder for what it lacks (PRD-2, PRD-10).
  A planet won't sell what it makes far below what it knows it fetches elsewhere, and
  holds less of what it makes well, so makers of rare luxuries keep more of their worth
  (PRD-10).
- **Paying for war** *(proposed, built, being tuned)*: war and fleets are meant to be
  expensive, and paid for by whoever wants the war. Keeping a fleet is a commander's main
  cost: every ship is maintained, crewed and refuelled, crews averaged by ship size
  *(economy round: for characters, maintenance is now paid to the port and crews are free;
  crews stay a cost for the player)*, so a
  stipend covers a fleet at peace with a margin and the profit is in war. Munitions after
  a battle are a small extra. An armada's leader pays its members by the day. The faction's root pays commanders a
  bounty for every enemy ship they destroy, and a bonus for each planet or gate taken, from the faction's own treasury, which the
  faction tax fills and the capital can't spend on itself. How full it is counts for or against a war, and
  a long war drains it (FAC-23); a captured planet's treasury yields spoils, split by fleet strength and days
  spent in the siege. Commanders choose their own work: guard their planet, patrol nearby, join an
  armada or help a planet under siege, weighing the wage, kills, spoils, the chance of being given the planet, their own losses and
  the stipend they'd lose if their employer fell. A vassal under attack asks its liege for
  commanders, pays them while they serve, and spends favour. A
  famous commander earns more. Messages never wait for a reply: every request has a
  deadline, no answer means no, and a fleet arriving is the answer (MIL-2, MIL-3,
  MIL-18, MIL-19, MIL-28, INF-16).
- **Losing a ship** *(proposed, built, being tuned)*: every new ship comes insured, the
  premium built into its price, and a destroyed ship pays its owner back part of its
  price. With savings, that buys about one tier down, so a commander at the top falls a
  peg at a time and only several losses close together bring them to the bottom.
  Insurance lowers what a fight costs, not how dangerous it is, so combat can stay
  frequent. A character with nothing left, or bankrupt, starts over in a free shuttle. Ships without a drive keep off the Lattice by what they
  can reach, not by a rule (CHR-16, CHR-21, MSN-13, TRD-18). Insurance plans chosen by
  risk tolerance come later.
- **Standing** *(proposed, built, being tuned)*: a character is born with some standing in
  its faction, work for the faction raises it, and courier runs need it, so a character
  that keeps working for a faction keeps its trust (REL-5).
- **Moving on** *(proposed, built)*: a character that finds nothing worth doing for a day
  flies to a nearby planet, likelier a busy one, as long as the trip doesn't put it in
  debt (TRD-4).
- **Errands** *(proposed, built)*: a character on the bottom rung that finds nothing
  waits 12 to 48 hours, then its planet pays it to carry passengers to a nearby planet,
  so no one waits long for work and the poorest keep moving (MSN-14). No one is
  stranded: a free ship can always leave where it's given. For the player, a planet's
  board is never empty (later).
- **Supply orders** *(proposed, built)*: a planet short of food, water or oxygen sends an
  order to the nearest planet it has heard has a surplus. The order is carried as a paid
  courier mission, good first work for new pilots, and arrives anyway if no one takes
  it. The producer then posts the delivery at a fixed price, half the short planet's own
  (the planet takes the risk that the market moves), and merchants
  there weigh it as a trip. This reaches the far fringe, which merchants planning among
  their nearest markets never looked at. A planet too broke to pay orders nothing and
  starves (MSN-15).
- **Economy, being rebuilt** *(proposed)*: citizens own the goods and their money, and the
  governor has the treasury. A price is what the next unit is worth to citizens, given how
  much they already have, times how much money they have; workers moving to what pays best pull
  it back to what it costs to make. A planet that buys more than it sells runs low on money, so
  its prices fall until trade balances. The governor taxes 15% of what citizens make beyond
  their food, and merchants pay 5%. Planets have no running costs for now, and nobody can go
  into debt. Treasuries spend on projects: defences, industry, public works, new capabilities,
  a trading house. Unhappy people leave by ship. Every planet has an order, 0 to 100%, that its
  output is multiplied by, down to a floor that still feeds it. Capture, pirates, contraband, a big population and
  belonging to a big faction lower it; fleets, defences, a leader of its own culture and a constabulary raise it. Below 40% it may
  revolt, unless a strong enough fleet is there to hold it. Its governor stays, its liege sends a fleet, or it hires
  allied fleets to hold it for so many days (MSN-17). In a revolt it turns pirate in pirate
  country, or breaks away and is at war with its old faction (PRD-22, ECO-13). A trading house sends captains out with the planet's own
  goods and brings back what it lacks. All of this is
  built (MS-8b, ECO-17 to ECO-20, PRD-10, PRD-20, PRD-21), but only checked on one and two
  planets so far; balancing it across the galaxy is next. Faction politics and war come after.
  What follows describes the economy before it.
- **Economy:** new money was an even daily grant to every planet, the same whatever its
  size, so a big planet fed and ran more people from the same grant (a brake on
  endless growth) and a small one spent its spare money to grow; part 6 below makes it
  mostly per head. The population
  doesn't buy: it eats from the state's stock, and a broke planet starves because it
  can't pay merchants for food. Every planet is a state trader that taxes other traders
  and won't sell its last half-reserve of life support; operating costs are the baseline
  sink (ECO-1 to ECO-5). *(Proposed, money round: built.)* A planet with spare money
  posts higher prices for everything, so merchants bring it goods and its producers
  make more (PRD-10; proposed, built). Making goods costs labour, not money, so a planet's
  own food is free and its surplus is income (PRD-7; proposed, built). A planet in the red stops buying luxuries but keeps buying life support on credit, and merchants who see it stop bring food instead (ECO-8; proposed, built). *(Proposed, money round part 6: built.)* New money is now mostly a grant per head, with a small flat part, so a big planet has more to spend; a crowded planet wastes life support (use per head rises with the square of its size), so it can't grow forever. A governor spends money beyond its reserve rather than hoarding it. *(Proposed, reserve round: built.)* Every planet aims to keep four months of its net income in reserve. Spending is ranked: bills first, then defence when threatened, then peacetime upkeep, then growth (new commanders, campaigns, patronage). Below the reserve it stops growing and refills from income; peacetime upkeep shrinks as savings fall; defence under threat is cut only once it's in debt. Ships, munitions and planetary defence are made of parts, a good planets make and merchants carry: a fleet buys its ships and refills from the planet it's at, and a planet's security draws parts from its stock, so war spending becomes income for the planets that make them (a yard brings what it lacks from other planets, so ships cost much the same everywhere), and competes with growth for labour. The v1 goods are food, water, oxygen, eight luxuries (six regional, two
  from the fringe; placeholder names), parts and one contraband (PRD-1). *(Proposed,
  production round: built.)* Every planet can make all three life-support goods and parts,
  most at a fifth of a specialist's output per worker, so no planet starves for want of the
  knack; three goods, drawn partly by region, it makes well (high, medium, low). A luxury is
  made only where it's drawn, so luxuries must be carried; contraband only on a pirate
  planet. Labour spreads over what pays at the planet's own prices, most to what pays
  most, and idles when nothing pays more than leisure: so a glut stops its producers, a
  planet that buys the food it makes badly frees its workers for what it makes well, a
  blockaded planet goes back to feeding itself and stops making luxuries, and war's parts
  cost luxuries. A life-support good running out gets the labour to make a day's use at
  once. Life support keeps a population; luxuries make it happy, and happy people
  have children. Crowding lowers a planet's order and growth stops with it, so a planet levels off at the size it can
  govern, and unhappy people leave by ship. *(Proposed, supply-chain round: part 1 built.)* Goods now
  come through a supply chain. Planets are extractors (six raw materials, fixed by
  region), refiners (eight components, and fuel from Lattice
  ore) or manufacturers (the eight luxuries, from two components each, and parts, from
  three), a third of the people in each, the fringe's extractors counted. Life support still comes
  from labour alone, so nobody starves. A maker buys its inputs from merchants and makes
  only what they allow; its workers go where the margin is, the output's price less the
  inputs'. Anyone can make parts from scratch, at a fraction of a specialist's rate, so a
  planet cut off can still arm itself, dearly. The first runs: merchants' profit doubled
  and war spending rose by half against the economy before the chain, while luxuries
  halved and grew populations less, and more labour idles. *(Part 2: built.)* Fuel is a
  good, refined from Lattice ore and sold at every planet; a ship buys it where it sets
  off, the money goes to that planet, and a planet that's dry sends it to the Authority's
  depot at five times base. It's cheap in the core and dear on the fringe without any rule
  saying so. *(Part 3: built.)* Refiners and manufacturers can make any good of their tier,
  badly at first; their skill drifts over about a year toward what their workers make, so
  they move toward what pays. *(Part 4: built.)* Each is good at about three goods' worth.
  Every layer makes slightly less than the next could use, so no tier is glutted and none
  is easily cornered. Independent merchants go to fetch a cheap load, not only to sell
  one, and weigh every market they know; workers leave a good they have no inputs for.
  Idle labour fell from 38% to 10%, luxuries eaten rose two and a half times and parts
  doubled. *(Proposed, deposit round: built.)* Three luxuries (amber, perfume, crystal)
  are mined, not crafted: each comes from just two deposits in the world (with enclaves, the planets beside one),
  extracted and finished in one step, on extractors and the fringe's first. The fringe-only
  raw that used to make distant worlds worth settling is gone; the deposits do that now.
  Deposit worlds are the richest in the world, merchants carry several times the luxuries,
  and half as many people are manufacturers, so those left earn the most a head. Rich
  worlds are attacked less, not more: they buy far more defence and commanders, so
  attackers want them and can't afford them, and wars go after weaker, opportunistic
  targets (PRD-19). A luxury
  takes more labour than food, and fringe worlds
  draw more of their own life support; prices come from stock against a reserve;
  droughts and festivals keep them moving (PRD-7 to PRD-11). A governor budgets from what's left after paying for
  goods (net income), while wars weigh a planet by everything it takes in. Happiness is a
  signed scale that settles toward what a population gets: each luxury with diminishing
  returns, hunger pulling it down. Productivity rises and falls with it toward a ceiling
  and a poverty floor, so poor planets stay poor without collapsing; an unhappy planet
  pays more for luxuries (PRD-4, PRD-5). Fuel is a fixed local price in v1 (ECO-11).
- **Trade:** merchants are characters. A faction root pays merchants a salary for its
  information network, in return for trips that start and end at home; independents run
  single trips. They count on less of a price the older their news of it is (SYS-7;
  proposed, built), and forget it after 60 days (INF-5; economy round, proposed, built).
  A freighter has a Lattice Drive, a hauler is faster in open space and holds three quarters more without one, and merchants
  choose between the two by what each would earn them where they trade; a load the
  destination won't fully take can be sold on at a second market nearby. A merchant weighs pirates by the ship it flies: a freighter is slow and
  hardly armed, so it's likelier to be run down and lost than a hauler, and keeps out of dangerous space (TRD-18, SYS-7,
  SYS-8; economy round, proposed, built). Merchants hire escorts by weighing route risk
  against cargo value. A slow osmosis keeps markets from becoming deserts (TRD-3 to
  TRD-13); its traders' margin is split between the two planets, not lost (TRD-13;
  proposed, built). It still moves about seven in ten goods in the simulation, which is
  being tested: do raids and protection of merchants matter with that share?
- **Piracy:** one anarchic pirate faction on the fringe, unable to use the Lattice. It lives in a few
  enclaves of 2 to 5 planets at the map's edge, each behind empty space from everyone else: one at the outer end of each gap between two cultures, and a smaller one beside
  each culture's rare resource. At each of those,
  in a faction, are the only planets that mine one particular luxury: dug up finished, twice the price of any other and as cheering as two, with a duty to pay where it's mined,
  and dangerous to fetch. The Lattice keeps two sectors away from them, so whoever fetches it crosses open space. An enclave pays its pirates and buys them bigger fleets; each week some stay to guard it, some
  patrol the space around it and some go raiding, so space gets more dangerous the nearer you come. Few other planets stand alone: one
  or two remote ones that dig up a raw material others need, or one too poor to bother with. Where pirates have raided, merchants
  may be set on by unnamed pirates too, and what's taken turns up in an enclave. A few
  bold broke commanders turn pirate; most never do. A character fallen far from
  its peak worth may turn too, and its haven arms it with a fleet (PIR-17). Pirate fleets
  cost nothing to run: a pirate raids until it's destroyed, and if its pod
  survives, its fleet is rebuilt a ship a week, paid for by its haven or its own loot, so the same pirates
  keep turning up in the same space. One with no fleet and no one to pay for a ship gives piracy up and starts over
  as an ordinary character (PIR-24). Loot buys a
  bigger fleet (PIR-18); loot sells only at pirate planets, which make contraband. One
  pirate relation both shields you from pirates and raises lawful suspicion, so smuggling
  is a real risk. No pirate attacks someone on a run for them, and a smuggler may use the Lattice, where
  the Authority looks once a trip. Bold independent merchants smuggle on their own account when it pays better
  than honest trade, escorts and all, so an ordinary-looking merchant may be carrying contraband
  (PIR-1 to PIR-24).
- **Information moves at the speed of ships.** Every character has its own dated facts;
  members of a faction share on contact; couriers carry news, orders and calls for help
  down the fealty tree; scouts and spies watch the enemy (INF-1 to INF-14).
  *(Proposed, sweep round.)* A border scout sweeps the two nearest enemy sectors in open
  space and comes home, paid by the length of the loop whether it finds an army or not.
  At the first enemy army it heads straight home: more risk, but the same pay for less
  time. The planet that paid gets the news. A planet at war keeps a sworn scout on a
  stipend, like a commander, for at least 3 months: it stays the faction's between sweeps,
  defends at home, and flies its planet's sweeps at half the board rate, however far the
  enemy is. When it's away the sweep goes on the board for mercenaries, who count as their
  employer's while on it.
- **Several players** *(planned 2027-01-02; the tournament between players is built, and a first version of the shared world: flying, fighting, and landing to trade and take jobs, with no Lattice yet)*. A few friends in one world, about four. A server that's nobody's game decides
  everything: it runs the simulation and flies every ship but the players' own. Each player's game draws what it's told, flies its own
  ship, and says what its own shots hit ("favour the shooter"). Each player is a character like any other. The clock can't stop for one
  player in port, and a job may be gone by the time it's asked for. What's said is heard by whoever's near the ship that said it. Playing
  alone will run the same way, with the server on the player's own machine, so that there's one game and not two. **First comes a
  tournament between players:** everyone who's joined picks a team and a ship on one screen, whoever's holding it adds ships for the
  computer to fly, and they fight in the ring, then it's back to that screen. Both are on the menu, to hold or to join by address. Two players in one ship, one flying and one at the turret, is wanted and comes later
  (NET-1 to NET-14).
- **The simulation** is a C++ library with a thin Godot binding, deterministic and fast
  enough to run many worlds in parallel. First it gets tuned until the world is stable;
  then experiments switch mechanics off for one faction to see whether each earns its
  cost (`docs/spec/sim/`).

Still open, among others: what triggers a war, how the
Lattice network is generated, and how the player hires crew (`docs/spec/OPEN.md`).

## Decisions worth remembering

- **Feel is found by playing.** There's one prototype per feel question, and the human
  gives the feel verdicts.
- **Numbers are tuning, not design.** The design is the relationships between them.
- **The Lattice is sized around the freighter.** Lanes and gates scale with its model.
- **Human highway technology is the same everywhere.** An earlier idea had each
  faction building its Lattice differently (junction gates in one, continuous
  interchanges in another). It's dropped; variety between regions comes from culture's
  ships and weapons instead.
- **Rendering follows sensors.** The simulation is authoritative, and the screen shows
  only what's near.

## Open questions

### Combat
- What should a missile blast affect: the player, other missiles, blockers? Should the
  fuse running out detonate it?
- Losing the ship: what does death or disablement mean?
- Should the radar show height, or gates?
- Should the target feed the weapons (missile reticle, lead indicator)?
- Should sensor range vary by ship class?

### World
- Authored places versus generated ones.
- How big the real map gets.

### The full game
- The design's open questions are tracked in `docs/spec/OPEN.md`, by ID.
- With several players: what becomes of a player's character while they're away, what dying means when the world can't be loaded again
  for one player, and whether anyone can let days go by in port (OPN-50 to OPN-52).

### Playstyles
- What each one's loop looks like end to end.
- How crew hiring and crew quality work (OPN-36).

## Roadmap

- **Done:** the simulation, with every mechanic planned for it, and the game on top of it: the generated world and its map, characters as ships,
  trade and jobs, battles, sieges, serving a governor with a fleet of your own, governing a planet, and leading a faction. The channel, with a first
  set of things to say on it.
- **Now:** rank is built, in a first version, in all three steps. Several players: a tournament between players first, then the whole game.
- **Later:** experiments that switch one mechanic off at a time, to see which earn their place, once the feel is settled.

## Glossary

| Term | Meaning |
|---|---|
| **Lattice** | The wormhole highway network, and the game's name |
| **Lattice Drive** | Ship equipment needed to enter the Lattice |
| **Sector** | A hexagonal cell of the open-space map |
| **System** | A group of planets within a sector |
| **Hop lane** | One-way fast lane between planets, usable by any ship |
| **Interchange** | Where the Lattice's exits and entrances sit, beside a system |
| **Junction gate** | Paired blue gates that move you between highways |
| **Docked** | Riding the Lattice on rails at cruise speed |
| **Station** | The player's current job aboard: pilot, gunner or missile |
| **Blocker** | A pellet-cloud canister that catches missiles |
| **Sensor range** | The radius within which ships are rendered and targetable (4 km) |
