# Set 4: style

The scout from `C5`, with the description kept word for word and one style line changed.

**What it tests:** how far a single style line moves the picture, and which styles give
something the game can use.

**How to run:** with the brief, a new chat for each. Every prompt is the subject below with a
different opening or ending. They're written out in full so you can paste them as they are.

The subject, the same in all of them:

> a scout, 15 metres long, 12 wide and 4 tall, with a crew of one or two. It is fast and
> lightly armed, with two fixed auto-cannons in the nose and a missile launcher. It is built
> around its sensors, and made to watch from a distance and run from trouble. Its faction
> stripe is blue.

### S1: no style named

This is `C5`. Don't run it again.

### S2: a design sheet

The most useful one for building from.

```text
An orthographic design sheet of a spaceship, a scout, 15 metres long, 12 wide and 4 tall, with a crew of one or two. It is fast and lightly armed, with two fixed auto-cannons in the nose and a missile launcher. It is built around its sensors, and made to watch from a distance and run from trouble. Its faction stripe is blue. Four views of the same ship at the same scale: side, top, front and rear. Flat colour, clean line work, no perspective, white background, no text or labels. Wide image, 16:9.
```

### S3: a painting of it in use

```text
A cinematic digital painting of a spaceship, a scout, 15 metres long, 12 wide and 4 tall, with a crew of one or two. It is fast and lightly armed, with two fixed auto-cannons in the nose and a missile launcher. It is built around its sensors, and made to watch from a distance and run from trouble. Its faction stripe is blue. It is slipping along the edge of a drifting asteroid cluster, watching something far off, lit by a low sun. Seen from behind and above at a three-quarter angle. Wide image, 16:9.
```

### S4: a low-poly game model

The closest to what the game draws today.

```text
A low-poly 3D game model of a spaceship, a scout, 15 metres long, 12 wide and 4 tall, with a crew of one or two. It is fast and lightly armed, with two fixed auto-cannons in the nose and a missile launcher. It is built around its sensors, and made to watch from a distance and run from trouble. Its faction stripe is blue. It is built from a small number of simple flat-shaded shapes: boxes, wedges, cylinders and cones. No textures, flat colours, hard edges. Show the whole ship from behind and above at a three-quarter angle, on a plain dark background. Wide image, 16:9.
```

### S5: a film miniature

```text
A photograph of a physical studio model of a spaceship, a scout, 15 metres long, 12 wide and 4 tall, with a crew of one or two. It is fast and lightly armed, with two fixed auto-cannons in the nose and a missile launcher. It is built around its sensors, and made to watch from a distance and run from trouble. Its faction stripe is blue. The model is the kind built for a science fiction film of the 1970s or 80s: plastic kit parts, hand-painted panels, weathering, shot against black with one hard light. Seen from behind and above at a three-quarter angle. Wide image, 16:9.
```

### S6: a 1970s paperback cover

```text
A gouache and airbrush painting, in the manner of British science fiction paperback covers of the 1970s, of a spaceship, a scout, 15 metres long, 12 wide and 4 tall, with a crew of one or two. It is fast and lightly armed, with two fixed auto-cannons in the nose and a missile launcher. It is built around its sensors, and made to watch from a distance and run from trouble. Its faction stripe is blue. Big simple hull shapes, bold colour, bright stripes and checker markings, a hazy coloured sky behind. Seen from behind and above at a three-quarter angle. Wide image, 16:9.
```

### S7: a designer's sketch page

```text
An industrial designer's sketch page of a spaceship, a scout, 15 metres long, 12 wide and 4 tall, with a crew of one or two. It is fast and lightly armed, with two fixed auto-cannons in the nose and a missile launcher. It is built around its sensors, and made to watch from a distance and run from trouble. Its faction stripe is blue. Loose ink line and grey marker on white paper, with one touch of blue. The same ship is drawn four times from different angles, with the construction lines left in. No text. Wide image, 16:9.
```

### S8: named games

Naming a game, a film or an artist is the strongest lever there is. It's also the one most
likely to hand you somebody else's ship, and some tools refuse names. These three are from
the game's own lineage.

```text
Concept art of a spaceship, a scout, 15 metres long, 12 wide and 4 tall, with a crew of one or two. It is fast and lightly armed, with two fixed auto-cannons in the nose and a missile launcher. It is built around its sensors, and made to watch from a distance and run from trouble. Its faction stripe is blue. In the spirit of the ships of Escape Velocity, Starsector and Homeworld, without copying any of them. Show the whole ship from behind and above at a three-quarter angle, on a plain dark background with nothing else in the picture. Wide image, 16:9.
```

## What to look at

- **Did the ship change, or only the way it's drawn?** A style line often brings shapes with
  it. The paperback cover tends to bring fat rounded hulls, the film miniature brings kit
  parts on every surface.
- **`S2`:** do the four views agree with each other? Models often draw four slightly
  different ships. Where they agree, you have a real design.
- **`S4`:** would this be buildable from boxes, cones and tubes? That's what `ship_mesh.gd`
  has to work with.
- **`S8`:** how much of it do you recognise?
- **Which style would you want for the whole game?** When you know, add that line to the end
  of the brief in `00-background.md` and it applies to everything after.
