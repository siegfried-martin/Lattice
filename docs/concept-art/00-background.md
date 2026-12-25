# The background

Two versions of the same brief. Use the full one with chat models and the world line with
image-only tools. `README.md` says how.

The brief gives the world and the rules a ship has to follow. It says very little about what
any ship looks like, and nothing about drawing style, so those stay free for the prompts to
vary.

## Full brief (chat models)

Paste this first, then one prompt from the other files, in the same message.

```text
I'm making a space game called Lattice and I want concept art for its ships. This is the
world they belong to. Use it as the brief for the picture I ask for below.

THE WORLD
- A space sandbox set in a living simulation. Human factions hold planets and fight over
  them, merchants carry real goods between markets, and patrols and pirates work the space in
  between. Everyone is human. There are no aliens.
- It's a working world, not a heroic one. Ships are tools people earn a living with. They are
  bought, insured, repaired, traded in and lost. Think of trucks, tugboats, coastguard cutters
  and bush planes before you think of starfighters.
- The pace is slow and space feels big. Crossing a sector on your own engine takes a long
  time. Nothing here is a racing machine.
- The Lattice is a network of wormhole highways that ties the map together. Inside, it's an
  industrial box tunnel: steel plating, faintly glowing seams, warm lamps, lanes each way
  like a motorway. Ships get on and off through plain rectangular gate frames standing in
  open space.

THE SHIPS
- They are small. The smallest is 11 metres long, about a city bus. The biggest is a
  freighter 190 metres long, about two football pitches end to end. Crews run from one pilot to a handful of
  people. There are no capital ships, no carriers, and nothing a kilometre long.
- Space here has an up and a down. Ships never roll and they all share one horizon, so every
  ship has a clear top and a clear belly, like an aircraft or a boat.
- The player mostly sees ships from behind and a little above, and often from far away. The
  outline, the top surface and the engines matter most. Each class should be recognisable as a
  small dark shape at a distance.
- Hulls are plain neutral metal. A ship carries its owner's faction colour as one bold stripe.
  Cockpit glass is dark. Engines glow warm orange, brighter the faster the ship goes.
- Weapons are physical and you can see them: fixed auto-cannons in the nose, ball turrets
  with twin barrels on the ship's back, a short-range laser, a missile launcher, and canisters
  that burst into a cloud of pellets to catch incoming missiles. Missiles are big and fast,
  and the player steers them by hand.
- Freighters are built to fit one lane of the highway and its gates, the way a canal boat is
  built to fit a lock. A bigger freighter is much longer and only a little wider.

THE FOUR CLASSES (each comes in three sizes)
- Courier: 12 to 21 metres. Fast and unarmed. Carries messages and small loads.
- Scout: 11 to 19 metres. Fast and lightly armed, built around its sensors. Watches enemy
  space and runs from trouble.
- Freighter: 50 to 190 metres long, 22 to 29 wide. Slow, heavy and slow to turn. Mostly cargo hold,
  with one or two defensive turrets.
- Gunship: 24 to 95 metres. The warship. Slower than a scout and faster than a freighter, with
  nose guns, turrets, a laser and missiles.

Here is what I'd like you to draw:
```

## World line (image-only tools)

Put the ship prompt first and this after it. Leave the word "Lattice" out of anything you
give these tools, or you may get a ship built of girders.

```text
A small working spaceship from a grounded human space-trading world, industrial and lived-in, built like a tugboat or a truck and not like a starfighter, with a clear top and belly like an aircraft, a plain neutral metal hull with one bold faction-colour stripe, dark cockpit glass, warm orange engine glow, practical visible weapons, human scale with a crew of a few.
```

## What you can safely change

- **The orange engines and the grey hull** are what the prototype draws today, not decisions.
  Take those lines out if you'd like to see what the models choose.
- **The sizes** are a draft (OPN-28) and were being changed the day this was written: the big
  gunships and freighters had just grown a lot. These are the numbers from that work in
  `scripts/hulls.gd`. Check them against the file before a big batch. The one that matters is
  the freighter's width, because it has to fit a Lattice lane and gate.
- **The stripe** is how ships show their faction in the game now. If you drop it, say some
  other way the faction colour should show, or the colour will end up anywhere.
- **Don't add shape descriptions here.** The moment the brief says "wedge" or "swept wings",
  every picture has them, and you stop finding out what else was possible.
