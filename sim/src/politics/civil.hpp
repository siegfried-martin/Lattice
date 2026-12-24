#pragma once

#include "lattice/world.hpp"

// Order (PRD-22): how well a planet holds together, 0 to 1. Its production is multiplied by it,
// and below civil.revolt_below its people may revolt (ECO-13).
namespace lattice::civil {

// What pushes a planet's order up and down, each signed, and the level it settles toward.
struct Causes {
    double risk = 0, contraband = 0, enemies = 0, size = 0, crowding = 0;  // reducers
    double defence = 0;                                      // either way
    double fleet = 0, culture = 0, works = 0;                // increasers
    double power = 0;   // combat power of the fleets there
    double sum = 0;     // all of them and civil.base
    double target = 0;  // that, within 0 to 1
};
Causes causes(const World& world, Id planet);

// Daily: order moves toward its target over civil.settle_days (SYS-1).
void day(World& world, Id planet);

// What a worker makes there at a given order, 1 being normal (PRD-5, PRD-22): its mood, industry and
// order, and never under civil.floor, so that it can always feed itself.
double output(const Config& config, const Planet& planet, double order);

// The share of its growth a planet keeps at a given order (PRD-2): a crowded one runs out of order to
// grow by, and settles there.
double growth(const Config& config, double order);

// The weekly chance of a revolt at a given order: 0 at civil.revolt_below and above, up to
// civil.revolt at none.
double revolt_chance(const Config& config, double order);

// The share of a revolt's chance that's left with fleets of this combat power there: none with
// civil.garrison for each million people (ECO-13).
double unguarded(const Config& config, const Planet& planet, double power);

// What `more` order would be worth to its governor a month: production's levy, and less risk of
// losing the planet. Nothing for what's past 1.
double worth(const World& world, Id planet, double more);
// The order that fleets of this combat power bring by being there.
double fleet_order(const Config& config, double power);
// What a commander of this combat power is worth to its governor a month for order's sake, with
// `there` already at home: the order it brings, and the revolt it helps stop.
double guard_worth(const World& world, Id planet, double there, double power);

// Weekly (ECO-13): the people revolt with that chance, less with fleets there. Where pirates are stronger than its
// faction, a planet with no vassals turns pirate; elsewhere it breaks away with its branch, at war
// with its old faction. A faction's own capital has no one to break away from.
void check_revolt(World& world, Id planet, Observer* observer);

}  // namespace lattice::civil
