#pragma once

#include "lattice/world.hpp"

// What a planet builds (PRD-21, MIL-25): one project at a time, in levels. The governor
// picks it and the steward funds it.
namespace lattice::projects {

// Days of work at the free rate the project's next level takes. An economic one:
// project.first_days x project.step for each level it has, x the planet's millions of
// people. Defences: project.defence_first + defence_step for each level, or project.repair
// while a level that a siege destroyed is still down (MIL-10): those are put back first.
double needed(const Config& config, const Planet& planet, Project project);

// The good a new capability would teach it, and what that should bring the treasury a
// month; kGoodCount when nothing it knows of is worth learning.
struct Training {
    Good good = kGoodCount;
    double worth = 0;
};
Training best_training(const World& world, Id planet);

// What a level of a project should bring a month, as its governor reckons it.
double worth(const World& world, Id planet, Project project);

// Weekly: with nothing under way, the governor picks what brings most for its cost. At the player's own planet it's what
// they've ordered, and then what their steward thinks best (CHR-24).
void choose(World& world, Id planet, Observer* observer);
// What it's building waits, with the work that's in it. There's only room for one that does.
void put_aside(World& world, Id planet);
// A siege is over and the planet held: anything else it was building waits while it repairs its defences,
// if its governor sees fit.
void after_siege(World& world, Id planet, Observer* observer);
// Weekly, with the budget (SYS-5): spare is the month's income after bills and upkeep.
void fund(World& world, Id planet, double spare);

// A day's work: the free rate, and as much more as the steward's money buys parts for.
// Nothing under siege.
void day(World& world, Id planet, Observer* observer);

// The levels the world starts with (MIL-25), standing.
void seed(World& world);
// On capture: work under way is lost, its stations and planetary defences keep capture.levels_kept of
// their levels, one at the least, and the rest lose one.
void captured(World& world, Id planet);

// Its efficiency in a good after a level of training, from e.
double trained(const Config& config, double e);

}  // namespace lattice::projects
