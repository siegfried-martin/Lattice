#pragma once

#include "lattice/world.hpp"

// A planet's static defences in two layers (MIL-5, MIL-10, siege round): its stations,
// which have less health and fire harder, and its own planetary defences, which have more
// health and fire less. Each has a level, built as a project (PRD-21, MIL-25), and fires in
// proportion to the health it has left. A siege takes the stations first, then the
// planet's defences; the second at zero is capture.
namespace lattice::defences {

// The health each layer's level gives it.
double full_stations(const World& world, Id planet);
double full_planet(const World& world, Id planet);

// What the layer under attack fires: the stations while any stand, then the planet's own.
double layer_fire(const World& world, Id planet);
// What both layers fire together, at the health they have now: the defence an attacker
// weighs (SYS-13), and the planet's part in its faction's power.
double power(const World& world, Id planet);

// Whether anything is left to take: stations or planetary defences.
bool standing(const World& world, Id planet);

// The layer under attack loses health for hours of fighting: a share of its full health,
// up to defence.pace a day, by the attacker's power against the defenders' (the layer's
// fire and any ships beside it), so a weak army wears it down slowly and none takes it
// at once. Returns the health lost.
double wear(World& world, Id planet, double attack, double defenders, double hours);

// The share of a fight's losses that fleets this strong take holding a besieged planet from
// under its cover (MIL-10, hold round): least with its defences whole, more as they fall; and
// what's too big to fit under them is in the open.
double cover(const World& world, Id planet, double fleets);

// A day at peace (not besieged): each layer rebuilds toward its full health, as far as the
// parts its market has and its treasury can pay for reach.
void day(World& world, Id planet);

// On capture: half the levels fall (projects::captured), the stations left are whole, since the
// attack came in from the other side, and capture.defence_kept of the planetary defences stand.
void captured(World& world, Id planet);

}  // namespace lattice::defences
