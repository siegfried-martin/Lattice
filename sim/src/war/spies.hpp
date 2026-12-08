#pragma once

#include "lattice/world.hpp"

// Spy jobs (MSN-11, INF-13, SYS-17). A spy is a freelancer on a secret one-job contract:
// to everyone else it reads as an independent trader, with neutral standing and the
// Lattice open to it.
namespace lattice::spies {

// A landing or copy-data job.
bool job(const Mission& m);
// The faction (root) a character on a spy job is spying on, or none.
Id target_faction(const World& world, const Character& c);

// Arrived at its target. It buys for home as cover and records every army there as a
// sighting with its intent; buying nothing adds sus.no_trade, an army forming sus.muster.
// Then the landing's exposure, and for a copy-data job, the planet's information and a
// second exposure. Returns whether it was caught (and handled).
bool at_target(World& world, Id character, Observer* observer);
// Caught in a faction's territory: the job fails, it's flagged hostile to that faction,
// and at a planet the governor thinks worse of it and the commanders at home attack it.
void caught(World& world, Id character, Id faction, Id planet, Observer* observer);

}  // namespace lattice::spies
