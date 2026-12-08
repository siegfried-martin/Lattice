#pragma once

#include "lattice/world.hpp"

// Suspicion against stealth, counted per trip (INF-14, SYS-17, PIR-14, PIR-15). One
// mechanism for spies and smugglers: an exposure happens where there's something to find.
namespace lattice::suspicion {

// How hard a planet looks (PIR-15): 1 + sus.police_per_unit per value.security_unit of
// monthly policing, + sus.war when its faction is at war.
double intensity(const World& world, Id planet);
// A planet's detection: sus.detect x intensity.
double detection(const World& world, Id planet);
// A character's stealth: its own, + stealth.hull if every ship it flies is a courier hull.
double stealth(const World& world, const Character& c);

// One exposure: suspicion += max(0, detection - stealth) + extra, and it's caught with
// chance min(1, suspicion). Survived, its stealth grows by stealth.gain x (1 - stealth /
// stealth.max). Returns whether it was caught.
bool expose(World& world, Id character, double detection, double extra);

// Landing (INF-14). Contraband aboard at a lawful planet is an exposure, with sus.pirate
// per point of pirate relation above neutral; caught, it's confiscated and the governor
// thinks worse of the smuggler (deed `caught`). Any landing that isn't an exposure clears
// the trip's suspicion and a spy's flag. A spy landing at a planet of the faction it's
// spying on keeps both: its exposure comes with its job (SYS-17). Returns whether it was
// caught.
bool on_landing(World& world, Id character, Observer* observer);

}  // namespace lattice::suspicion
