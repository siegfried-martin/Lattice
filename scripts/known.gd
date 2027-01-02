class_name Known
extends RefCounted
## What anyone can see of a world: each planet's defences, who governs it, how rich it is and what it sells, and which gates have raiders at them.
## A server says it to the players who've joined (NET-1), whose own simulation is only the world as it began. Galaxy asks it there, and the
## simulation in a game by itself.

const EACH := 5                # figures to a planet's defences: towers, batteries, those of each that are down, and the siege


## All of it, as it is in a simulation of this many planets.
static func of(sim: Object, planets: int) -> Dictionary:
	var defences := PackedInt32Array()
	var breach := PackedFloat32Array()
	var governors := PackedStringArray()
	var exports: Array = []
	var wealth: Array = []
	for i in planets:
		var v: Dictionary = sim.siege(i)
		defences.append_array([v.towers, v.batteries, v.down, v.down_batteries, v.siege])
		breach.append((v.breach as Vector2).angle())
		var p: Dictionary = sim.planet(i)
		governors.append(sim.character(p.governor).name if p.governor >= 0 else "")
		exports.append(p.exports)
		wealth.append(p.wealth)
	var riches := PackedByteArray()
	for w in wealth:
		riches.append(rank(w, wealth))
	return {"defences": defences, "breach": breach, "governors": governors, "exports": exports, "riches": riches, "dark": PackedInt32Array(sim.dark_gates())}


## How rich one planet is beside all of them: which fifth of them it's in, 0 to 4.
static func rank(wealth: float, all: Array) -> int:
	return clampi(int(float(all.filter(func(w): return w < wealth).size()) / all.size() * 5.0), 0, 4)


## One planet's defences, in the simulation's words (LatticeSim.siege).
static func siege(known: Dictionary, planet: int) -> Dictionary:
	var d: PackedInt32Array = known.defences
	var k := planet * EACH
	return {"towers": d[k], "batteries": d[k + 1], "down": d[k + 2], "down_batteries": d[k + 3], "siege": d[k + 4], "breach": Vector2.from_angle(known.breach[planet])}
