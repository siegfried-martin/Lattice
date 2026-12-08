# Roadmap

*Reset 2026-09-27; updated 2026-12-07.*

Done so far: the travel foundation (`WORLD_AND_TRAVEL.md`), a first combat prototype
(`COMBAT.md`), and four rounds of design, now formalised as the spec (`docs/spec/`).

**Current step:** the headless simulation, built in C++ in the order of
`docs/spec/sim/milestones.md` (MS-1 to MS-9): every v1 system first, then tuning until
the world is stable (Phase A), then experiments testing whether each mechanic earns its
cost (Phase B). Connecting the simulation to the rendered game follows.

MS-1, the skeleton and toolchain, is done: the core, runner, tests, saves and a Godot
binding the project loads. MS-2 to MS-7 are built: world generation and the economy,
characters, movement, information and trade, politics, war, piracy and suspicion, and
spies. Every v1 system runs. MS-8 is in progress: the experiment harness is built, and
Phase A has had four rounds. Round 2 added war pacing, rebellion and gate blockades.
Round 3 rebuilt happiness and productivity on a signed scale, eight regional and fringe
luxuries, rebellion as a weekly chance, garrisoning as a choice, and defence sized to
income. Round 4 made production cost money, with efficiency as that cost, and moved
budgets and tribute to net income; its results and what still fails (merchants
squeezed, so idle characters and pirates are too many) are in `sim/milestones.md`
(MS-8).

Since then, all on MS-8 and logged there: roles and missions; paying for war and fealty;
a money round (a grant per person, no wage, production free); production by skill and
labour that follows earnings; pirates who keep their fleets; ambition (hiring for the war
a planet wants, conquest votes, the leader's overrule, strong lords rebelling); the court
(shares of income, gifts, rumours, spies for hire); spending reserves; and the supply chain
(raws, components, fuel, three equal planet roles).

**The human's direction (2026-12-07):** get every mechanic in and correct first, then
balance. What's left to build before the balancing pass, one area each:

1. The Authority's mission board and contract merchants (MSN-7).
2. Spawned pirate bounties, with the hunt counting as patrol time (MSN-6, MSN-10).

Then the balancing pass against `sim/checks.md`, then Phase B (MS-9), then connecting the
simulation to the rendered game.
