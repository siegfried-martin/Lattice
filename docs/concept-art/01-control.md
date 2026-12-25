# Set 1: the control

The plainest prompt for each class. Everything else gets compared with these, so run them
first and run them more than once.

**What it tests:** how much the same prompt varies from one run to the next, and how much the
brief changes the picture.

**How to run:** a new chat for every run.

## The gunship, three ways

The same prompt each time. Only the background changes.

### C1: no background at all

Run it 3 times. This is the model's default idea of a spaceship.

```text
Concept art of a spaceship, a gunship. It is a mid-size warship, 52 metres long, 22 wide and 11 tall, with a small crew. It has three fixed auto-cannons in the nose, one twin-barrel ball turret on its back, a short-range laser and a missile launcher. Its faction stripe is red. Show the whole ship from behind and above at a three-quarter angle, on a plain dark background with nothing else in the picture. Wide image, 16:9.
```

### C2: with the brief

Run it 3 times. Chat models get the full brief before it, image-only tools get the world line
after it. This is the reference picture for sets 2 to 4.

```text
Concept art of a spaceship, a gunship. It is a mid-size warship, 52 metres long, 22 wide and 11 tall, with a small crew. It has three fixed auto-cannons in the nose, one twin-barrel ball turret on its back, a short-range laser and a missile launcher. Its faction stripe is red. Show the whole ship from behind and above at a three-quarter angle, on a plain dark background with nothing else in the picture. Wide image, 16:9.
```

### C3: chat models only, with the world line in place of the full brief

Run it once or twice. It shows whether the long brief does more than one sentence does.

Use the `C2` prompt, then the world line from `00-background.md` after it.

## The other three classes

With the brief, the same way as `C2`. Run each 2 or 3 times. Each is the reference for a later
set.

### C4: courier

```text
Concept art of a spaceship, a courier. It is small and fast, 16 metres long, 8 wide and 4 tall, with a crew of one or two. It is unarmed. It carries messages and a small cargo, and its only defence is its speed and a few canisters that throw a cloud of pellets in front of an incoming missile. Its faction stripe is green. Show the whole ship from behind and above at a three-quarter angle, on a plain dark background with nothing else in the picture. Wide image, 16:9.
```

### C5: scout

The reference for set 4.

```text
Concept art of a spaceship, a scout. It is 15 metres long, 12 wide and 4 tall, with a crew of one or two. It is fast and lightly armed, with two fixed auto-cannons in the nose and a missile launcher. It is built around its sensors, and made to watch from a distance and run from trouble. Its faction stripe is blue. Show the whole ship from behind and above at a three-quarter angle, on a plain dark background with nothing else in the picture. Wide image, 16:9.
```

### C6: freighter

The reference for set 3.

```text
Concept art of a spaceship, a freighter. It is 110 metres long, 25 wide and 20 tall, with a small crew. It is slow, heavy and slow to turn, and almost all of it is cargo hold. It has one light defensive turret on its back and a missile launcher. Its faction stripe is yellow. Show the whole ship from behind and above at a three-quarter angle, on a plain dark background with nothing else in the picture. Wide image, 16:9.
```

## What to look at

- **Across the three `C1` runs:** what stays the same? That's the model's habit.
- **`C1` against `C2`:** what did the brief change? Size, mood, colour, how busy the surface is.
- **`C2` against `C3`:** did the long brief do more than the one line?
- **The four classes together:** could you tell them apart as black shapes? If not, the
  prompts need to say more about what makes each one different, and `F8` and `L1` are the
  places to work on that.
- **The numbers:** did you get three guns and one turret? Probably not every time.
