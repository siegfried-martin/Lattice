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

// Boarding the Lattice with contraband (PIR-14): the Authority's one look for the whole trip,
// however far it goes. Caught, with chance sus.lattice less its stealth, the cargo's gone and
// the Authority thinks worse of it. Returns whether it was caught.
bool on_boarding(World& world, Id character, Observer* observer);

// The chance a smuggler gives itself of losing contraband between the two: the market's look at
// an unpoliced planet at peace, which is all it can know, and the Lattice's if it goes that way.
double believed_catch(const World& world, const Character& c, Id from, Id to);

}  // namespace lattice::suspicion
