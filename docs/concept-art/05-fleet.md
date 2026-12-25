# Set 5: the fleet

Line-ups, sizes, regional styles, pirates, the missile and the ships in their world.

**What it tests:** whether a model can keep a family of ships looking like one family, which
is what the game needs in the end.

**How to run:** with the brief. Unlike the other sets, stay in one chat where a prompt
follows on from another. In image-only tools, use the tool's own reference image feature for
the follow-ons.

## The family

### L1: the four classes on one sheet

```text
A line-up sheet of the four ship classes of this world, drawn side by side in side view, all at the same scale, noses pointing left: a courier (16 metres), a scout (15 metres), a gunship (52 metres) and a freighter (110 metres). They come from the same shipbuilders and share one design language, but each has its own outline, and you could tell them apart as solid black shapes. Neutral metal hulls, each with a red faction stripe. Flat even lighting, white background, no text. Wide image, 21:9.
```

### L2: the three sizes of gunship

```text
Three sizes of the same gunship, drawn side by side in side view and again in top view, all at the same scale: 24 metres with two nose guns, 52 metres with three nose guns and one turret on its back, and 95 metres with four nose guns and two turrets. They are clearly the same family: each bigger one is a grown-up version of the last, tougher and better armed, and not just the same drawing scaled up. Neutral metal hulls, red faction stripe, white background, no text. Wide image, 16:9.
```

### L3: the three sizes of freighter

```text
Three sizes of the same freighter, drawn one above the other in side view at the same scale: 50, 110 and 190 metres long. The bigger ones are much longer and only a little wider and taller, because all three have to fit the same highway lane. They have more cargo bays, and the largest has a second defensive turret. Below them, the same three in top view. Neutral metal hulls, yellow faction stripe, white background, no text. Wide image, 16:9.
```

## Regional styles

*Open ground.* The world has five regional cultures, each with its own flavour of ships and
weapons (WLD-16, WLD-17). Nothing says yet what any of them looks like, so these prompts ask
the model to invent, and whatever comes back is a suggestion.

### L4: five shipbuilding traditions

```text
This world has five regions, each with its own shipbuilding tradition, the way boats from different coasts look different though they do the same job. Draw the same ship, a 52 metre gunship, as each of the five regions would build it. Five ships side by side, three-quarter view, same scale. Give each tradition its own idea about shape, structure and where things go, and keep all five believable as working warships of the same human world. Neutral metal hulls, each with a red faction stripe, plain dark background, no text. Wide image, 21:9.
```

Then, in the same chat:

```text
Describe each of the five traditions in two lines: what its builders care about, and the three things you'd look for to recognise one of their ships.
```

### L5: one tradition across the classes

In the same chat as `L4`:

```text
Take the second tradition from the left. Draw its courier, scout, gunship and freighter side by side in side view at the same scale, so the family is clear. White background, no text. Wide image, 21:9.
```

## Pirates

Pirates live on the fringe and can't use the Lattice. Their gunships may come as "Mk"
variants, the same ship with a more dangerous loadout (MIL-16, for later).

### L6: a pirate Mk variant

```text
Two gunships side by side, 52 metres, same three-quarter view from behind and above, same scale. On the left, a standard patrol gunship with a blue faction stripe. On the right, the same hull as pirates fly it on the lawless fringe: rebuilt after losses, with heavier weapons it was never designed for, one side armoured more than the other, and no faction stripe. It should make a merchant captain think "stay away from that one". Plain dark background, no text. Wide image, 16:9.
```

## With and without a Lattice Drive

*Open ground.* A freighter can be bought without a Lattice Drive. It's cheaper and holds a
third more (TRD-18). Nothing says what a drive looks like.

### L7: freighter and hauler

```text
Two versions of the same 110 metre freighter, drawn one above the other in side view at the same scale. The upper one carries the drive that lets it enter the wormhole highway: design that drive as a piece of machinery you can see on the hull. The lower one was built without it and uses the space for a third more cargo. Neutral metal hulls, yellow faction stripe, white background, no text. Wide image, 16:9.
```

## The missile and the pod

The player flies the missile from a camera behind it. A pilot whose ship is destroyed gets
away in a pod faster than any ship, though not as fast as a missile.

### L8: the missile

```text
A design sheet for a ship-launched missile in this world. It's big for a missile, fast, and steered by hand all the way to its target, so it has real control surfaces or steering thrusters, a booster for a short burst of extra speed, and a warhead with a fuse that can be set off early. The player watches it from directly behind for the whole flight, so the rear view has to be clear and good to look at. Three views: side, top, and from directly behind with the engine lit. White background, no text. Wide image, 16:9.
```

### L9: the escape pod

```text
Concept art of an escape pod from this world. It holds one pilot and it's faster than any warship, because its only job is to get them away from a lost fight alive. Show it twice: stowed on the back of a 52 metre gunship, and flying free with its engine at full burn. Plain dark background, no text. Wide image, 16:9.
```

## In the world

These check scale. The pictures above can't show whether a ship feels 15 metres long.

### L10: on the Lattice

```text
A view inside the wormhole highway. It's a wide industrial box tunnel: steel plating, thin seams that glow faintly, warm lamps along a central barrier, two lanes each way. A 110 metre freighter fills one lane, cruising. A small courier overtakes it in the next lane. Across the barrier, traffic goes the other way. The view is from behind and above the freighter, as a following pilot would see it. No signs, no text. Wide image, 21:9.
```

### L11: at the gate

```text
Open space near a planet. A plain rectangular gate frame, 75 metres wide and 50 tall, stands on its own with a faint green swirl across its opening. This is an entrance to the wormhole highway. A 52 metre gunship is about to fly through it, and two more frames stand in a line in front of the gate to guide ships in. A merchant's freighter and its two escorts wait their turn behind. The view is from behind and above the gunship. No text. Wide image, 16:9.
```

## Carrying a design across

### L12: the next ship, from a picture

This works better than any description. Upload a picture you like and ask for the next ship
in the same hand.

```text
The attached picture is the gunship for this world, and I like it. Draw the scout that the same shipbuilders would make: 15 metres long, fast, lightly armed, built around its sensors. Keep the design language of the picture: the same kind of shapes, the same way panels and engines are handled, the same placing of the faction stripe. Give it an outline of its own that nobody would confuse with the gunship. Same view, same background. Wide image, 16:9.
```

## What to look at

- **`L1` to `L3`:** do the ships belong together? Is the scale honest, or is the courier
  half the size of the freighter?
- **`L3`:** did the freighters grow in length and stay nearly the same width?
- **`L4`:** are there really five ideas, or one ship in five paint jobs?
- **`L10`, `L11`:** does the freighter fill its lane? Is the gate a plain frame? Models like
  to turn gates into glowing rings and tunnels into neon.
- **`L12` against `L5`:** which kept the family better, the picture or the words?
