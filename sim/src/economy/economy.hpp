#pragma once

#include "lattice/world.hpp"

// Population, production, labour and treasuries (SYS-1, SYS-2, SYS-5).
namespace lattice::economy {

// Starting state (GEN-10): stocks at their reserve targets, equal labour shares, and
// treasuries holding gen.start_treasury_months of operating costs.
void init_state(World& world);

// Schedules each planet's daily economy, weekly labour shift and monthly payments,
// staggered by planet so they don't all land on one tick (TIM-3).
void schedule(World& world);

// One planet's day: production (SYS-2), then the population buys life support and
// luxuries, grows or shrinks, and its happiness and productivity update (SYS-1).
void planet_day(World& world, Id planet, Observer* observer = nullptr);

// One planet's weekly labour shift toward the good that pays best (SYS-2, PRD-9).
void planet_labour(World& world, Id planet);
// Sets a planet's labour where its prices would take it (PRD-9): at world build, and when
// what it can make changes (turning pirate, recapture).
void settle_labour(World& world, Id planet);

// A refiner's or manufacturer's skill drifts toward where its labour goes (PRD-16); run
// each time.labour_days after labour moves.
void retool(const Config& c, Planet& p);

// One planet's monthly operating costs (SYS-5, ECO-4): a sink, as far as the treasury goes.
void planet_payment(World& world, Id planet);
double monthly_costs(const Config& c, const Planet& p);
// The treasury a planet aims to keep (SYS-5, reserve round): budget.reserve_months of its
// net income, tribute received included. Money beyond it is spare.
double treasury_reserve(const Config& c, const Planet& p);
// What a planet saves toward at peace (SYS-5, wealth round): budget.savings_months of net income.
double savings_target(const Config& c, const Planet& p);

// Every credit anyone holds.
double money_held(const World& world);
// The day's new money (ECO-1), into the markets by population: 1 / econ.money_close_days of
// what the world is short of the money per head it started with.
void new_money(World& world);

// The citizens' levy (ECO-18): econ.levy, at most what all labour could make beyond feeding
// everyone at the worst efficiency.
double levy_rate(const Config& c, const Planet& p);

}  // namespace lattice::economy
