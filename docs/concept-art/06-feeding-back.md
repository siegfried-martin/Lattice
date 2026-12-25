# Feeding it back

How to get from a picture you like to a ship in the game.

## What carries over and what doesn't

The game builds each ship in code from simple solids: boxes, cones, balls and tubes
(`scripts/ship_mesh.gd`). Each part is one of five materials: hull, dark metal, the faction
stripe, glass and engine glow. So:

- **Carries over:** the outline from the side, top and rear. The proportions. How many masses
  there are and how they sit together. Where the bridge, engines, guns and turrets go. Where
  the stripe runs. How many engines and what shape.
- **Doesn't carry over yet:** painted detail, weathering, panel lines, lighting, curved
  organic surfaces.

That's why `S2` (design sheet), `S4` (low-poly) and `F8` (thumbnails) are worth more here
than the prettiest painting.

Sizes are set in `scripts/hulls.gd`, and collisions, cameras and gun positions all follow
them. A design that needs a different length or width is a change to ask for, not something
the model can absorb. A freighter has to stay narrower than a Lattice lane.

## Steps

1. **Save the keepers** in `docs/reference/ships/`, named for what they are:
   `gunship-a.png`, `freighter-thumbs.png`.
2. **Write a line or two for each** in `docs/reference/ships/NOTES.md`: what you like, and
   what to ignore. "The stepped back and the engines set wide apart. Ignore the fins." The
   agent can see the picture, but it can't see which part of it you chose it for.
3. **If the keeper is a painting, get it flattened first.** Upload it to the model that made
   it with the prompt below.
4. **Hand it to the implementation agent** with the second prompt below.

## Flattening a picture into a design sheet

```text
The attached picture is a ship I like. Redraw the same ship as an orthographic design sheet: side, top and rear views at the same scale, lined up with each other. Simplify it to its main masses, as if it were built from about fifteen plain blocks, wedges and cylinders, and drop the surface detail. Flat colours: light grey for the hull, dark grey for machinery, one colour for the faction stripe, black for glass, orange for the engines. White background, no perspective, no text.
```

## Asking the implementation agent

```text
Read docs/reference/ships/NOTES.md and the pictures it names. I'd like the gunship in
scripts/ship_mesh.gd rebuilt to follow gunship-a.png, across all three tiers. Keep the sizes
in scripts/hulls.gd as they are and tell me if the design can't fit them. Match the outline
from the side, top and rear, and where the engines, guns, turrets and stripe sit. Then run
make tour-ships and show me the screenshots beside the reference.
```

## Getting words out of a picture

If you'd rather hand over a description, or want to see whether a model reads the picture
the way you do:

```text
Describe the ship in the attached picture so that someone could build it from simple 3D shapes without seeing it. Give the main masses in order of size, each with its rough shape, its proportions against the whole length, and where it sits. Then the engines, the cockpit, the weapons and the stripe. Then three things that make its outline recognisable. Don't describe lighting, mood or surface detail.
```
