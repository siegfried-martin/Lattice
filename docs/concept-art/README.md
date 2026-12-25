# Concept art prompts

*Written 2026-12-25. A kit for asking image models for ship concept art, set up as a small
experiment so the results also show how much the wording of a prompt matters.*

Nothing here is design. The prompts take their facts from `VISION.md`, `BRIEF.md`,
`WORLD_AND_TRAVEL.md`, `COMBAT.md` and `scripts/hulls.gd`. Where a prompt asks for something
the spec hasn't decided (what a culture's ships look like, what a Lattice Drive looks like),
the file says so. Ship sizes were being changed the day this was written, so the prompts use
the numbers from that work. `00-background.md` says more.

## The files

| File | What it is | What it tests |
|---|---|---|
| `00-background.md` | The world brief, long and short | |
| `01-control.md` | One plain prompt per class | How much two runs of the same prompt differ, and how much the brief changes |
| `02-wording.md` | The gunship, reworded, reordered and changed by one word | Whether small changes in wording change the picture |
| `03-framing.md` | The freighter, asked for in eight different ways | Whether the way of asking changes the picture |
| `04-style.md` | The scout, in eight styles | How far one style line moves the picture |
| `05-fleet.md` | Line-ups, tiers, cultures, pirates, the missile, scenes | Whether a model can keep a family of ships consistent |
| `06-feeding-back.md` | Turning the pictures you like into something the implementation agent can build | |

Every prompt has an ID (`C2`, `W4`, `F7`). Save each picture as `ID_model_run.png`, for
example `W4_gemini_2.png`, so they sort into groups you can lay side by side.

## What I expect you'll find

This is from how these models work. I haven't run these prompts, and the models change every
few months, so treat it as a guess that the sets are there to check.

1. **Small rewording changes little.** Run the same prompt twice and you get two different
   ships. Reword it with the same meaning and you get about the same amount of difference.
   It isn't a butterfly effect.
2. **A few kinds of words move the picture a lot.** The noun for the thing (gunship, corvette,
   patrol boat), a named format or medium (blueprint, low-poly, gouache), an era, a named
   game, film or artist, and a concrete comparison (tugboat, locomotive). One of these can
   outweigh a paragraph of description. "Lattice" is an example close to home: an image model
   that hasn't read the brief may draw a ship made of lattice girders.
3. **Left alone, the models converge.** "Spaceship concept art" has a default look: a grey
   panelled wedge covered in small detail, blue engine glow, cinematic lighting, a starfield.
   Each model has its own version of it. The brief exists to pull away from that, and set 1
   shows how far it does.
4. **Models differ from each other more than one model differs from itself.**
5. **Counts and sizes are unreliable.** Ask for three guns and you may get two or five.
   "52 metres" means little to a model. Comparisons to real things work better.
6. **Negatives are unreliable.** "No wings" names wings, and sometimes that's enough to get
   them. `F6` tests this.
7. **Chat models often rewrite your prompt before drawing.** Long prompts get summarised, and
   what's near the end goes first. `F7` asks the model to show its own prompt, which is the
   closest you'll get to seeing its habits.

## How to run it

**Two kinds of tool, two ways to use the brief:**

- **Chat models that draw** (ChatGPT, Gemini, Grok and the like). Paste the *full brief* from
  `00-background.md`, then the prompt, in one message.
- **Image-only tools** (Midjourney, Flux, Stable Diffusion and the like). They don't take a
  page of background. Paste the prompt, then the *world line* from `00-background.md` after it.

**Keep the runs clean:**

- **A new chat for every prompt** in sets 1 to 4. A chat model sees the pictures it has
  already made and keeps drawing the same ship, which hides the thing you're testing. Set 5 is
  the opposite: stay in one chat, because consistency is the point.
- **Turn off memory,** or use a temporary chat, so an earlier session doesn't leak in.
- **Don't correct the prompts as you go.** If one gives a bad picture, that's a result.
- **Run each prompt three times** where the file says to. Without that you can't tell a
  change caused by the wording from the ordinary difference between two runs.

## The short version

If you only want the answer to the wording question, run these in each model. It's about 20
pictures a model.

| Run | Times | Why |
|---|---|---|
| `C1` | 3 | The model's default, and how much it varies on its own |
| `C2` | 3 | The same with the brief |
| `W2`, `W4`, `W5a`, `W7` | 1 each | Rewording, tags, one noun changed, magic words |
| `F2`, `F6`, `F7`, `F8` | 1 each | Function only, negatives, the model's own prompt, thumbnails |
| `S2`, `S4`, `S6`, `S8` | 1 each | Blueprint, low-poly, paperback cover, named games |

Then three comparisons:

1. **Lay the three `C2` runs beside `W2`, `W3` and `W4`.** If the reworded ones are no further
   from each other than the three `C2` runs are, wording isn't a butterfly effect in that model.
2. **Lay `C1` beside `C2`.** That's what the brief buys you.
3. **Lay one model's `C2` runs beside another's.** That's how much the choice of model matters.

## Things that help

- **Say what the picture is for.** "A design sheet with side, top and rear views" gets you
  something you can build from. "Concept art" alone tends to get a poster.
- **Describe what you want to see** rather than what you don't.
- **Compare to real things** for size and character: a city bus, a tugboat, a canal boat.
- **Give the view and the shape of the image** every time, or the model picks for you.
- **Expect garbled text.** Ask for no labels unless you want them.
- **Once you like a ship, use the picture, not more words.** Upload it and ask for the next
  ship "in the same design language". See `L12` in `05-fleet.md`.
- **Keep the ones you like** in `docs/reference/ships/` with a line on what you like about
  each. `06-feeding-back.md` picks up from there.

## A score sheet, if you want one

| ID | Model | Run | Keep (0 to 2) | What I like or don't |
|---|---|---|---|---|
| C2 | | 1 | | |
