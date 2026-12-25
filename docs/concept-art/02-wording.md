# Set 2: wording

The gunship from `C2`, asked for again with the words changed and the meaning kept. This is
the butterfly test.

**What it tests:** whether rewording, reordering or one changed word moves the picture more
than running the same prompt twice does.

**How to run:** with the brief, a new chat for each. One run each is enough if you did `C2`
three times. Compare every picture with the three `C2` runs.

### W1: the reference

This is `C2`. Don't run it again.

### W2: the same thing in other words

```text
A design illustration of a spacecraft, a gunship. This medium-sized fighting ship measures 52 m in length, 22 m across and 11 m high and carries a few crew. For weapons it has three forward-firing cannons mounted in the bow, a single ball turret with two barrels on top, a close-range laser and a launcher for missiles. It wears a red stripe for its faction. Put the entire ship in frame, seen at three-quarters from the rear and from above, against a plain dark backdrop and with nothing else in shot. Landscape format, 16:9.
```

### W3: the same sentences in reverse order

```text
Wide image, 16:9. A plain dark background with nothing else in the picture. The whole ship is shown from behind and above at a three-quarter angle. Its faction stripe is red. It has a missile launcher, a short-range laser, one twin-barrel ball turret on its back and three fixed auto-cannons in the nose. It has a small crew and is 11 metres tall, 22 wide and 52 long. It is a mid-size warship, a gunship. Concept art of a spaceship.
```

### W4: as a list of tags

```text
spaceship concept art, gunship, mid-size warship, 52 m long, 22 m wide, 11 m tall, small crew, three fixed auto-cannons in the nose, one twin-barrel ball turret on its back, short-range laser, missile launcher, red faction stripe, three-quarter view from behind and above, whole ship in frame, plain dark background, nothing else in the picture, 16:9
```

### W5: one noun changed

Take the `C2` prompt and change only the words "a gunship".

- **W5a:** `a corvette`
- **W5b:** `a patrol cutter`
- **W5c:** `an attack craft`

### W6: one adjective added

Take the `C2` prompt and change only the words "a mid-size warship".

- **W6a:** `a battered mid-size warship`
- **W6b:** `a brand new mid-size warship`

### W7: magic words

The `C2` prompt with the phrases people used to add to every prompt. This shows whether they
still do anything.

```text
Concept art of a spaceship, a gunship. It is a mid-size warship, 52 metres long, 22 wide and 11 tall, with a small crew. It has three fixed auto-cannons in the nose, one twin-barrel ball turret on its back, a short-range laser and a missile launcher. Its faction stripe is red. Show the whole ship from behind and above at a three-quarter angle, on a plain dark background with nothing else in the picture. Wide image, 16:9. Masterpiece, best quality, ultra detailed, 8k, award-winning, trending on ArtStation, cinematic lighting.
```

## What to look at

- **`W2`, `W3`, `W4` against the three `C2` runs.** If you shuffled them all together, could
  you pick out which were reworded? If not, wording doesn't matter much in that model.
- **`W3`:** did the things that moved to the end (the class, "concept art") get weaker?
- **`W5`:** I expect the biggest change in the set here. A corvette is a naval word and a
  cutter is a coastguard one, and each brings its own shapes.
- **`W6`:** one adjective usually changes the surface (dirt, dents, shine) and leaves the shape.
- **`W7`:** look for more surface detail and more dramatic light, or for no change at all.
