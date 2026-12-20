#pragma once

#include "lattice/world.hpp"

// A planet's static defences in two layers (MIL-5, MIL-10, siege round): its stations,
// which have less health and fire harder, and its own planetary defences, which have more
// health and fire less. Both are bought by security spending, and each fires in
// proportion to the health it has left. A siege takes the stations first, then the
// planet's defences; the second at zero is capture.
namespace lattice::defences {

// The health each layer's security spending keeps up; a faction capital's planetary layer
// has defence.capital times as much.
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

// A day at peace (not besieged): each layer rebuilds toward its full health as far as
// the day's security parts reach (supplied, 0 to 1), and one above what spending keeps
// up falls toward it.
void day(World& world, Id planet, double supplied);

// On capture: the stations are gone; the planet keeps capture.defence_kept of its full
// planetary defence, what its spending kept up or what the siege found if more (before the
// conquest's spending reset).
void captured(World& world, Id planet, double found);

}  // namespace lattice::defences
