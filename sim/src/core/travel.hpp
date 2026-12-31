#pragma once

#include "lattice/world.hpp"

namespace lattice::travel {

// Reference routes between every pair of planets (TIM-4): the fastest mix of open space
// at travel.space_speed, the Lattice at travel.lattice_speed and hop lanes at
// travel.hop_days, ignoring gate permissions. Vertices are planets (0 to P-1) then
// Lattice nodes (P onward).
struct Routes {
    std::vector<double> days;           // P x P
    std::vector<std::int32_t> pred;     // P x V: the vertex before v on the way from s
    std::vector<std::uint8_t> via;      // P x V: how v is reached: a LegKind
};
// With lattice false, the routes a ship without a Lattice Drive (or a pirate) can fly:
// open space and lanes only (TRD-18, PIR-2), a gate's own boost lanes among them (WLD-11).
// A boost lane of length d (WLD-9): travel.boost_gap of open space at each end, the rest
// boosted. A lane too short for both gaps is all open space. The time at travel.space_speed.
double boost_space(const World& world, double d);
double boost_days(const World& world, double d);

Routes planet_routes(const World& world, bool lattice = true);

// The vertices from planet a to planet b along the reference route, a first.
std::vector<std::int32_t> path(const World& world, Id a, Id b);

// A route from planet a to planet b that never enters or leaves the Lattice at a closed
// node (WLD-12: gates shut to the traveller), though it may pass along the road through
// one. Each step is a vertex and how it's reached; empty if there is no way.
struct Step {
    std::int32_t vertex;
    LegKind via;
};
// a and b are vertices: planets, then Lattice nodes. With board_at_start false the
// traveller is in open space at a, so it can't get on the Lattice there, but it can fly
// off even if a's gate is shut. With lattice false it's open space and lanes, and no gate matters: `closed` is ignored.
std::vector<Step> path_avoiding(const World& world, Id a, Id b, const std::vector<bool>& closed, bool board_at_start = true, bool lattice = true);

// The search behind it, from a to every vertex: each one's predecessor and how it's reached.
struct Tree {
    std::vector<std::int32_t> pred;
    std::vector<LegKind> via;
};
Tree tree_avoiding(const World& world, Id a, const std::vector<bool>& closed, bool board_at_start = true, bool lattice = true);

// path_avoiding off the Lattice, the way a ship without a Lattice Drive goes (TRD-18):
// read from the trees world.derived keeps, since the map alone decides it.
std::vector<Step> path_off_lattice(const World& world, Id a, Id b);

}  // namespace lattice::travel
