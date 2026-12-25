#pragma once

#include "lattice/world.hpp"

// A lord's ambition (FAC-20): how strong its branch is in its faction, and how little it
// likes the lords above it. The faction's conquest vote holds it against a candidate
// (FAC-18). Strength and opinion are read from the world, not from beliefs, as the war
// vote reads them (DIP-4).
namespace lattice::ambition {

// The combat power sworn to a planet's branch: each planet in it, its static defence and
// its governor's commanders.
double branch_power(const World& world, Id planet);

// The branch's share of its faction's power, with `extra` added to both (a planet it would
// receive). A root's is 1.
double share(const World& world, Id planet, double extra = 0);

// ramp(share) x exp(-opinion / ambition.opinion_scale) x (0.5 + risk tolerance), where
// ramp is ((share - ambition.share_floor) / (0.5 - ambition.share_floor))^2 above the
// floor, else 0, and opinion is its governor's of its liege or of its leader, whichever
// is lower. 0 for a root, or a planet with no governor.
double of(const World& world, Id planet, double extra = 0);

// Weekly (FAC-20, SYS-11): the lord rebels with probability ambition.rebel_scale x its
// ambition, never in the warm-up. It breaks away with its branch, or alone, and its old
// faction declares war on it at once, as a failing planet's secession does (ECO-13).
void check_rebellion(World& world, Id planet, Observer* observer);

}  // namespace lattice::ambition
