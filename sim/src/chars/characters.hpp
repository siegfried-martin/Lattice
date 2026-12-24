#pragma once

#include <algorithm>

#include "lattice/world.hpp"

// Characters (CHR, SYS-18): who they are, their daily costs, and the decision they take
// when idle or on arrival (TIM-3).
namespace lattice::chars {

// A new bottom-rung character at a planet (CHR-6, SYS-18): the planet's culture, risk
// tolerance from char.risk_dist (uniform 0-1), char.start_wealth and a first-tier hull,
// armed with chance char.start_armed_p.
Id spawn(World& world, Id planet);
// A character fit to seed a seat (GEN-9, MIL-20): char.start_wealth and
// gen.governor_ships tier-1 gunships of the planet's culture. Not yet seated.
Id spawn_ruler(World& world, Id planet);
// The starting characters (GEN-9 as far as MS-3 goes): a governor for every planet, and
// bottom-rung characters for the rest of char.target, at planets weighted by population.
void populate(World& world);

// The faction a character belongs to: the root of the planet it governs, or of the
// employer of a standing contract it holds; none for an independent (INF-4).
Id faction_of(const World& world, const Character& c);

// Daily: running costs (SYS-21), going broke, spawning toward char.target (SYS-18).
void daily(World& world, Observer* observer);

// Schedules the character's next decision.
void wake(World& world, Id character, Time at);
// Decides what to do next, at a planet (TIM-3). seq is the wake it was scheduled by; a
// superseded wake does nothing.
void decide(World& world, Id character, std::uint32_t seq, Observer* observer);
// Arrived at a planet: observe, share, then hand over to whatever it was doing.
// On merchant business: a trip, or looking at another market (for the merchant account).
inline bool trading(const Character& c) { return c.activity == Activity::Trading || c.activity == Activity::Exploring; }
void landed(World& world, Id character, Observer* observer);
// Prize cargo ships (SYS-14, escape round) are broken up for parts at the port it's at,
// sold into its market at ship.resale of their worth, once it has no cargo aboard.
void scrap_prizes(World& world, Id character);
// Two characters in open space within detection range (TIM-6).
void detected(World& world, Id a, Id b);

// Money in and out of a character, with the running averages that steer spending
// (SYS-8).
void earn(Character& c, double amount, bool combat_work);
// Pays what it can of a bill, never going below zero (ECO-19). Returns what it paid.
inline double pay(Character& c, double bill) {
    const double paid = std::clamp(bill, 0.0, std::max(0.0, c.wealth));
    c.wealth -= paid;
    return paid;
}

// Pays the munitions owed since its last battle, if it's at a planet that isn't hostile (MIL-4).
void refill(World& world, Id id);

// The cash a character keeps back: spend.reserve_months of running costs x (1 - risk).
double reserve(const World& world, const Character& c);

// The next ship of a class a character at a planet would buy there (SYS-8): pick is
// kNone if there's none to buy; slot is the ship it replaces, or the fleet's size to add
// one; price is its cost there, resale what the replaced hull fetches; gain the combat
// power it adds. Without drive, a hull without a Lattice Drive (a hauler, TRD-18).
struct NextShip {
    Id pick = kNone;
    std::size_t slot = 0;
    double price = 0, resale = 0, gain = 0;
};
NextShip next_ship(const World& world, Id id, ShipClass cls, bool drive = true);
// What any hull costs a buyer where it is, premium and all, and what a yard gives for one.
double hull_cost(const World& world, Id id, Id variant);
double resale(const World& world, Id variant);
// Swaps the flagship for this hull, the old one's price going towards it. False if it can't pay,
// or the planet is under siege.
bool trade_in(World& world, Id id, Id variant);
// The hull a ruined character starts over in (CHR-16).
Id free_hull(World& world, Id id);

// SYS-8: spend savings on the next ship that pays, if it's time (a guard on retainer
// shops when its merchant docks, TRD-19).
void shop(World& world, Id id, Observer* observer);

// MIL-23: what a tier-1 gunship costs a character where it is; 0 if it's not at a planet.
double gunship_price(const World& world, Id id);

// PIR-22: a planet buys its commander's next gunship, if that costs at most this. Returns what
// it paid.
double arm(World& world, Id commander, Id planet, double most, Observer* observer);

// MIL-23: a new commander is paid its signing bonus from the planet's treasury, in cash.
// An unarmed one buys its first gunship with it; an armed one spends it by its own rule
// (SYS-8), so it may buy a better ship.
void sign_on(World& world, Id commander, Id planet, double bonus, Observer* observer);

}  // namespace lattice::chars
