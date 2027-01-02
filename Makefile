GODOT ?= godot
# The tours fly themselves in a small window in a corner, out of the way of whoever's at the machine.
# TOUR_SIZE=1600x900 for bigger screenshots. They're silent; TOUR_ARGS=--record saves what there was to hear beside the screenshots.
TOUR_SIZE ?= 960x540
TOUR := $(GODOT) --path . --windowed --resolution $(TOUR_SIZE) --audio-driver Dummy -- --tour $(TOUR_ARGS)

.PHONY: run resume tour tour-menu tour-map tour-discover tour-port-map tour-ships tour-living tour-law tour-haul tour-battle tour-work tour-dock tour-follow tour-models tour-outfit tour-programs tour-guns tour-army tour-pod tour-bays tour-smaxian tour-arms tour-siege tour-wing tour-tournament tour-governor tour-faction tour-board tour-hail tour-events tour-way tour-answer tour-toll tour-look tour-wild tour-radio tour-hop tour-edge tour-combat tour-jct tour-collide tour-land tour-rough check check-godot editor \
	sim sim-test sim-release gdext import

# On the menu: a new world, or the saved one. The number a new one prints goes straight to the same again: make run SEED=5.
run: import
	$(GODOT) --path . --maximized -- $(if $(SEED),--seed=$(SEED))

# Straight to the saved world, at the last landing.
resume: import
	$(GODOT) --path . --maximized -- --resume

# Godot plays its own copies of the sounds, and keeps a list of the scripts' classes. A fresh checkout has neither yet, and one that's just
# been brought up to date may lack a new class. The simulation's library isn't in git either, so it's built first: one older than the scripts
# has no world to give them. With nothing to build that takes no time.
CLASSES = grep -ho '^class_name [A-Za-z]*' scripts/*.gd | cut -d ' ' -f 2 | sort
KNOWN = grep -o '"class": &"[A-Za-z]*"' .godot/global_script_class_cache.cfg 2>/dev/null | cut -d '"' -f 4 | sort
import: gdext
	@ls .godot/imported/gate.wav-*.sample >/dev/null 2>&1 && [ "$$($(CLASSES))" = "$$($(KNOWN))" ] || $(GODOT) --headless --path . --import >/dev/null 2>&1

# Scripted fly-through (space -> Lattice -> dock -> junction -> exit -> hop lane).
# Screenshots land in ~/.local/share/godot/app_userdata/Lattice/tour/.
tour:
	$(TOUR)

# Combat: drone, turret, blocker, missile, a hostile freighter and fighter.
tour-combat:
	$(TOUR) --combat

# Free flight through junction gates: HWY 1 onto HWY 2, then HWY 2's end onto HWY 1.
tour-jct:
	$(TOUR) --jct
	$(TOUR) --forks

# Ships forced into each other in open space, then docked Lattice traffic at 4x; prints overlaps.
tour-collide:
	$(TOUR) --collide

# Landing menu and refuelling at a station and a planet, moons, asteroid hits, running out of Lattice fuel.
tour-land:
	$(TOUR) --land

# A shuttle's jobs, a pirate planet, and rocks that break up or come by.
tour-rough:
	$(TOUR) --rough

# The simulation's ships: every hull and a merchant; pirates attacking and a battle; the Lattice and the map.
tour-ships:
	$(TOUR) --ships
	$(TOUR) --pirates
	$(TOUR) --traffic
	$(TOUR) --convoys

# Making a living: the port's market, yard and jobs, spawned traffic and pirates, and a bounty.
tour-law:
	$(TOUR) --law

# The menu the game opens on.
tour-menu:
	$(GODOT) --path . --windowed --resolution $(TOUR_SIZE) --audio-driver Dummy --script res://tests/menu_tour.gd

# Pirates under a planet's guns.
tour-guns:
	$(TOUR) --guns

tour-haul:
	$(TOUR) --haul

tour-living:
	$(TOUR) --living
	$(TOUR) --bounty

# The simulation's battles fought out near the player: one to watch, one to join, and a trader in trouble.
tour-battle:
	$(TOUR) --battle

# Work with fighting in it: seeing traders through, and hunting a real pirate fleet.
tour-work:
	$(TOUR) --work
	$(TOUR) --work --hunt

# A planet's defence towers, and docking at one.
tour-dock:
	$(TOUR) --dock

# Every ship's model, one by one.
tour-models:
	$(TOUR) --models

# The outfitter: parts changed on a ship at a yard, and the ship flown.
tour-outfit:
	$(TOUR) --outfit

# The programs that fly the ship and fire its turret: bought at a yard, and put to work on somebody hostile.
tour-programs:
	$(TOUR) --programs

# The player's own pages, and following traders on an escort job.
tour-follow:
	$(TOUR) --follow

# Time with an army: signing on with an armada, a hostile one, and guarding a planet.
tour-army:
	$(TOUR) --army
	$(TOUR) --army --foe
	$(TOUR) --army --guard

# Craft flying out of bays, and missiles running out.
tour-bays:
	$(TOUR) --bays

# The Smaxians' weapons: javelins, a solid blocker, an afterburner, a ram and their laser.
tour-smaxian:
	$(TOUR) --smaxian

# The Traxians' and the Flaxians': their cannons and missiles, a mine, an EMP bomb, a conventional one, and a master going astern.
tour-arms:
	$(TOUR) --arms

# A planet's siege, from its beginning to its end.
tour-siege:
	$(TOUR) --siege --join 0

# The player's own fleet: buying it, flying and fighting with it, the Lattice, and losing the ship they're in. Then serving a governor.
tour-wing:
	$(TOUR) --wing
	$(TOUR) --wing --road
	$(TOUR) --service

# Governing a planet (CHR-24).
tour-governor:
	$(TOUR) --governor

# Among the lords, then leading a faction (CHR-24, CHR-25).
tour-faction:
	$(TOUR) --faction

# The channel: what's said while under way (DLG-5). Its screenshots are board_*.png.
tour-board:
	$(TOUR) --board

# Hailing (DLG-8): a trader, a patrol, pirates and someone to hire, each called up and answered. Its screenshots are hail_*.png.
tour-hail:
	$(TOUR) --hail

# Things found under way (EVT-1): a derelict and its lockbox, a trader with pirates on it, a stranded ship, a trader who wants company
# and a message to carry. Its screenshots are event_*.png.
tour-events:
	$(TOUR) --events

# What's met under way in empty space (EVT-7, EVT-8): small rocks put ahead and one shot for its scrap, portals opened ahead and the
# ship carried faster through them, and someone waiting on an answer said over the view (DLG-5). Its screenshots are way_*.png.
tour-way:
	$(TOUR) --way

# Answering a ship on the channel: it's marked, and then the target (DLG-5). Its screenshots are answer_*.png.
tour-answer:
	$(TOUR) --answer

# Pirates who'd sooner be paid (PIR-25), and how a strong planet's towers stand. Its screenshots are toll_*.png.
tour-toll:
	$(TOUR) --toll

tour-look:
	$(TOUR) --look

# Nobody's space: who's about, pirates on the prowl, a dark hop lane, the radar, and sectors on the map. Its screenshots are wild_*.png.
tour-wild:
	$(TOUR) --wild

# The radio (SND-6): on the dash, opened in flight, over the map and in port. Its screenshots are radio_*.png.
tour-radio:
	$(TOUR) --radio

# A tournament, won and lost (CHR-23).
tour-tournament:
	$(TOUR) --tournament

# Losing the ship: the escape pod, coming down, and dying and going back to the last landing.
tour-pod:
	$(TOUR) --pod

# The map opened from port, and each kind of job on the board shown on it.
tour-port-map:
	$(TOUR) --port-map

# A new game's map, with only what's been discovered on it (WLD-29), and jobs to where nothing has.
tour-discover:
	$(TOUR) --discover

# The map screen, now and a simulated year on.
tour-map:
	$(TOUR) --map

# Just the hop-lane part of the tour.
tour-hop:
	$(TOUR) --hop-only

# The lanes to planets off the Lattice, and who uses them.
tour-edge:
	$(TOUR) --edge

# Everything that must pass before a change is done: the simulation's tests, the
# binding, and the Godot project.
check: sim-test gdext check-godot
	@out=$$($(GODOT) --headless --path . --script res://tests/sim_binding.gd 2>&1); \
	echo "$$out" | grep "^sim binding:"; echo "$$out" | grep -q "^sim binding: ok" || exit 1
	@out=$$(timeout 60 $(GODOT) --headless --path . --script res://tests/sim_link.gd 2>&1); \
	echo "$$out" | grep "^sim_link:"; echo "$$out" | grep -q "^sim_link: ok" || exit 1
	@seq 1 8 | xargs -P 8 -I{} sh -c 'timeout 60 $(GODOT) --headless --path . --script res://tests/world_map.gd -- {} 2>&1 | grep "^world map:"' | sort > .godot/world_map.log; \
	cat .godot/world_map.log; [ $$(grep -c "^world map: ok" .godot/world_map.log) = 8 ] || exit 1
	@out=$$(timeout 120 $(GODOT) --headless --path . --script res://tests/dialogue.gd 2>&1); \
	echo "$$out" | grep "^dialogue:"; echo "$$out" | grep -q "^dialogue: ok" || exit 1
	@out=$$(timeout 60 $(GODOT) --headless --path . --script res://tests/flight.gd 2>&1); \
	echo "$$out" | grep "^flight:"; echo "$$out" | grep -q "^flight: ok" || exit 1
	@out=$$(timeout 60 $(GODOT) --headless --path . --script res://tests/traffic.gd 2>&1); \
	echo "$$out" | grep "^traffic:"; echo "$$out" | grep -q "^traffic: ok" || exit 1
	@out=$$(timeout 60 $(GODOT) --headless --path . --script res://tests/escorts.gd 2>&1); \
	echo "$$out" | grep "^escorts:"; echo "$$out" | grep -q "^escorts: ok" || exit 1
	@out=$$(timeout 90 $(GODOT) --headless --path . --script res://tests/duel.gd 2>&1); \
	echo "$$out" | grep "^duel:"; echo "$$out" | grep -q "^duel: ok" || exit 1
	@seq 0 2 | xargs -P 3 -I{} sh -c 'timeout 90 $(GODOT) --headless --path . --script res://tests/tournament.gd -- {} 2>&1 | grep "^tournament:"' > .godot/tournament.log; \
	sort -u .godot/tournament.log; [ $$(grep -c "^tournament: ok" .godot/tournament.log) = 3 ] || exit 1
	@seq 0 2 | xargs -P 3 -I{} sh -c 'timeout 90 $(GODOT) --headless --path . --script res://tests/strength.gd -- {} 2>&1 | grep -E "^(strength|tournament):"' > .godot/strength.log; \
	sort -u .godot/strength.log; [ $$(grep -c "^strength: ok" .godot/strength.log) = 3 ] || exit 1
	@out=$$(timeout 60 $(GODOT) --headless --path . --script res://tests/ship_parts.gd 2>&1); \
	echo "$$out" | grep "^ship parts:"; echo "$$out" | grep -q "^ship parts: ok" || exit 1
	@out=$$(timeout 60 $(GODOT) --headless --path . --script res://tests/outfit.gd 2>&1); \
	echo "$$out" | grep "^outfit:"; echo "$$out" | grep -q "^outfit: ok" || exit 1
	@out=$$(timeout 90 $(GODOT) --headless --path . --script res://tests/programs.gd 2>&1); \
	echo "$$out" | grep "^programs:"; echo "$$out" | grep -q "^programs: ok" || exit 1
	@out=$$(timeout 90 $(GODOT) --headless --path . --script res://tests/rocks.gd 2>&1); \
	echo "$$out" | grep "^rocks:"; echo "$$out" | grep -q "^rocks: ok" || exit 1
	@out=$$(timeout 90 $(GODOT) --headless --path . --script res://tests/slip.gd 2>&1); \
	echo "$$out" | grep "^slip:"; echo "$$out" | grep -q "^slip: ok" || exit 1
	@out=$$(timeout 60 $(GODOT) --headless --path . --script res://tests/menu.gd 2>&1); \
	echo "$$out" | grep "^menu:"; echo "$$out" | grep -q "^menu: ok" || exit 1
	@out=$$(timeout 60 $(GODOT) --headless --path . --script res://tests/net_rules.gd 2>&1); \
	echo "$$out" | grep "^net_rules:"; echo "$$out" | grep -q "^net_rules: ok" || exit 1
	@out=$$(timeout 150 $(GODOT) --headless --path . --script res://tests/net.gd 2>&1); \
	echo "$$out" | grep "^net"; echo "$$out" | grep -q "^net: ok" || exit 1
	@out=$$(timeout 170 $(GODOT) --headless --path . --script res://tests/world.gd 2>&1); \
	echo "$$out" | grep "^world"; echo "$$out" | grep -q "^world: ok" || exit 1
	@out=$$(timeout 90 $(GODOT) --headless --path . --script res://tests/worlds.gd 2>&1); \
	echo "$$out" | grep "^worlds:"; echo "$$out" | grep -q "^worlds: ok" || exit 1
	@out=$$(timeout 90 $(GODOT) --headless --path . --script res://tests/planet_guns.gd 2>&1); \
	echo "$$out" | grep "^planet_guns:"; echo "$$out" | grep -q "^planet_guns: ok" || exit 1
	@out=$$(timeout 60 $(GODOT) --headless --path . --script res://tests/flyers.gd 2>&1); \
	echo "$$out" | grep "^flyers:"; echo "$$out" | grep -q "^flyers: ok" || exit 1
	@out=$$(timeout 120 $(GODOT) --headless --path . --script res://tests/channel.gd 2>&1); \
	echo "$$out" | grep "^channel:"; echo "$$out" | grep -q "^channel: ok" || exit 1
	@out=$$(timeout 90 $(GODOT) --headless --path . --script res://tests/culture_weapons.gd 2>&1); \
	echo "$$out" | grep "^culture weapons:"; echo "$$out" | grep -q "^culture weapons: ok" || exit 1
	@out=$$(timeout 60 $(GODOT) --headless --path . --script res://tests/sounds.gd 2>&1); \
	echo "$$out" | grep "^sounds:"; echo "$$out" | grep -q "^sounds: ok" || exit 1
	@echo "check: ok"

# Parse every script and build both worlds headless; fails on any script error.
check-godot: import
	@out=$$($(GODOT) --headless --path . --quit-after 30 -- --fresh 2>&1); \
	echo "$$out" | grep -E "SCRIPT ERROR|Parse Error|Failed to load" && exit 1; \
	echo "$$out" | grep "^Galaxy:"; echo "check-godot: ok"

# The simulation core (docs/spec/sim), built with ASan and UBSan, and its tests.
sim:
	@cmake --preset dev -S sim >/dev/null
	@cmake --build sim/build/dev -- --quiet

sim-test: sim
	@python3 sim/tools/tests.py sim/build/dev/lattice-tests

# The optimised runner, for real runs: sim/build/release/lattice-run --help
sim-release:
	@cmake --preset release -S sim >/dev/null
	@cmake --build sim/build/release -- --quiet

# The Godot binding, into bin/. The first build compiles godot-cpp (a few minutes).
# The extension is registered in .godot/extension_list.cfg here rather than left for
# Godot to discover: Godot 4.7 crashes on exit in the session that first discovers a
# godot-cpp extension.
gdext:
	@test -f gdext/godot-cpp/CMakeLists.txt || git submodule update --init gdext/godot-cpp
	@test -f gdext/build/debug/build.ninja || { echo "Building the simulation: a few minutes the first time"; cmake --preset debug -S gdext >/dev/null; }
	@cmake --build gdext/build/debug -- --quiet
	@mkdir -p .godot; grep -qx "res://bin/lattice.gdextension" .godot/extension_list.cfg 2>/dev/null \
		|| echo "res://bin/lattice.gdextension" >> .godot/extension_list.cfg

editor:
	$(GODOT) --path . --editor
