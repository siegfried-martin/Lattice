# Set 3: ways of asking

The freighter from `C6`, asked for in eight different ways. The facts stay the same. What
changes is how much the prompt decides and how much it leaves to the model.

**What it tests:** whether the way of asking changes the ship, and which way gets you the
most useful picture.

**How to run:** with the brief, a new chat for each. Compare every picture with the `C6` runs.

### F1: the plain description

This is `C6`. Don't run it again.

### F2: the job and no shape

```text
Design a freighter for this world and draw it as concept art. I'm giving you its job and its limits and no shape. Work the shape out from them.

- It hauls bulk goods between planets: food, water, oxygen, ore, machine parts. The cargo is why it exists, and most of the ship is hold.
- It has to fit one lane of the wormhole highway and pass through a gate frame 75 metres wide and 50 tall. So it stays about 25 metres wide and 20 tall, and it gets its capacity from its length, which is 110 metres.
- It's slow and it turns slowly. It can't outrun anything.
- Pirates go after it. It carries one light turret, a missile launcher and canisters that throw a cloud of pellets in front of an incoming missile.
- A few people live aboard for days at a time.
- It makes money only while it's moving, so it loads and unloads fast.

Its faction stripe is yellow. Show the whole ship from behind and above at a three-quarter angle, on a plain dark background with nothing else in the picture. Wide image, 16:9.
```

### F3: a moment in the world

```text
Paint a moment from this world. A loaded freighter, 110 metres long with a yellow faction stripe, is coming up on the green entrance gate of the wormhole highway and lining up with the two frames that lead to it. It's slow and heavy and it has been flying for a day to get here. Two small gunships escort it, one off each side. A planet sits small in the distance. The view is from behind and above the freighter, close enough to read its shape. Wide image, 16:9.
```

### F4: by comparison

```text
Concept art of a spaceship, a freighter. Think of a canal narrowboat crossed with a container ship and a freight locomotive: long, narrow, built to a fixed width, with a small wheelhouse and everything else given over to cargo. It is 110 metres long, 25 wide and 20 tall. It has one light defensive turret on its back and a missile launcher. Its faction stripe is yellow. Show the whole ship from behind and above at a three-quarter angle, on a plain dark background with nothing else in the picture. Wide image, 16:9.
```

### F5: in an art director's terms

```text
Act as a senior concept artist on a space game. Draw concept art of a freighter, 110 metres long, 25 wide and 20 tall.

Silhouette first. It should be recognisable as a solid black shape at thumbnail size, and nobody should take it for a warship.
Shape language: rectangles and repeated modules. Stable and heavy, with the weight carried low.
Big, medium and small forms: one dominant mass for the hold, a few medium forms (the bridge, the engine block, one turret), and small detail on about a tenth of the surface, gathered around the bridge and the engines. Leave large areas of hull calm.
Focal point: the bridge.
It should be clear at a glance where the cargo goes in, where the crew sit, where the thrust comes from and where the turret stands.
Colour: neutral hull, one yellow faction stripe, dark glass, warm engine glow.

Show the whole ship from behind and above at a three-quarter angle, on a plain dark background with nothing else in the picture. Wide image, 16:9.
```

### F6: by saying what it isn't

```text
Concept art of a spaceship, a freighter, 110 metres long, 25 wide and 20 tall. Not sleek. No wings, no fins, no spikes. Not a warship. No glowing blue lights. Not shiny and not new. No small surface detail covering every panel. No lens flare, no stars, no planets, no other ships. No text or labels. Its faction stripe is yellow. Show the whole ship from behind and above at a three-quarter angle, on a plain dark background. Wide image, 16:9.
```

### F7: let the model write the prompt

Chat models only. Keep what it writes, because the prompt is as interesting as the picture.
Models that draw without a separate image tool may make the prompt up after the fact, and
it's still worth reading.

```text
You're the concept artist and I'm the client. I need a mid-size freighter for this world: 110 metres long, 25 wide, 20 tall, yellow faction stripe.

1. Tell me in a few lines what you think this ship needs to be, and the design choices you'd make.
2. Write out the exact image prompt you would use, in full.
3. Generate the image from that prompt, word for word.
```

### F8: thumbnails first

This is how concept artists usually start, and it's the quickest way to see a lot of shapes.

```text
A sheet of twelve silhouette thumbnails exploring different shapes for a freighter in this world. Each one is a solid black side view on white with no interior detail, all at the same scale and as different from each other as you can make them. Every one is 110 metres long and at most 20 tall, mostly cargo hold, with a small bridge and engines at the back. Lay them out in a tidy grid of three rows of four, with no text. Wide image, 16:9.
```

Then, in the same chat, pick one:

```text
I like the second one in the top row. Draw that ship as concept art: the whole ship from behind and above at a three-quarter angle, neutral metal hull, yellow faction stripe, on a plain dark background. Wide image, 16:9.
```

## What to look at

- **`F2` against `C6`:** did leaving the shape open give you a different ship or the same one?
  If it's the same, that's the model's default freighter.
- **`F3`:** scenes are good for mood and scale and poor for design. Can you still read the
  ship? Is the gate a plain rectangular frame, or did it become a glowing ring?
- **`F4`:** how literally did it take the comparison? Look for an actual locomotive.
- **`F5`:** did the calm areas of hull survive, or is every panel busy anyway?
- **`F6`:** count how many of the things you ruled out turned up.
- **`F7`:** read the prompts from different models side by side. What they all add without
  being asked (lighting, mood words, a camera lens) is the habit you were asking about.
- **`F8`:** this one is the most useful for the game, because silhouettes are what the
  implementation agent can build. See `06-feeding-back.md`.
