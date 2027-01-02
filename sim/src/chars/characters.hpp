#pragma once

#include <algorithm>

#include "economy/yards.hpp"
#include "lattice/world.hpp"

// Characters (CHR, SYS-18): who they are, their daily costs, and the decision they take
// when idle or on arrival (TIM-3).
namespace lattice::chars {

// A new bottom-rung character at a planet (CHR-6, SYS-18): the planet's culture, risk
// tolerance from char.risk_dist (uniform 0-1), char.start_wealth and a shuttle (CHR-6).
Id spawn(World& world, Id planet);
// A character fit to seed a seat (GEN-9, MIL-20): char.start_wealth and a warship of the
// planet's culture. Not yet seated.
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
// The same for work done, which comes to more for the player: the rest is free money (player.pay, MSN-5).
void earn_pay(World& world, Id character, double amount, bool combat_work);
// Only the rest of it, where the pay itself is part of something else.
void top_up(World& world, Id character, double amount, bool combat_work);
// Tons of parts that something of this value comes to (MIL-4).
double parts_in(const Config& config, double value);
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

// The way a character's ships go (CHR-11).
enum class Path : std::uint8_t { Merchant, Warrior, Scout };
// The next ship a character at a planet would buy there on that path (SYS-8): pick is kNone if there's none; `out` the
// ships it gives up for it, by slot, none to add one; price its cost there, resale what those fetch; gain the combat
// power it adds. Merchants: a freighter, or without `drive` a hauler (TRD-18).
struct NextShip {
    Id pick = kNone;
    std::vector<std::size_t> out;
    double price = 0, resale = 0, gain = 0;
};
// Someone who asks for several passes `prices`, so that each yard is looked at once.
NextShip next_ship(const World& world, Id id, Path path, bool drive = true, yards::Prices* prices = nullptr);
// What any hull costs a buyer where it is, premium and all, and what a yard gives for one.
double hull_cost(const World& world, Id id, Id variant);
double resale(const World& world, Id variant);
// Swaps the flagship for this hull, the old one's price going towards it. False if it can't pay,
// or the planet is under siege.
double resale_of(const World& world, const Character& c, std::size_t slot);  // the same, with what its parts add (MIL-37)
bool trade_in(World& world, Id id, Id variant);
// Buys this hull to go along with what they have, on the same terms (MIL-32); and sells one of theirs, by slot, for what it returns.
bool add_ship(World& world, Id id, Id variant);
double sell_ship(World& world, Id id, std::size_t slot);
// The hull a ruined character starts over in (CHR-16).
Id free_hull(World& world, Id id);

// SYS-8: spend savings on the next ship that pays, if it's time (a guard on retainer
// shops when its merchant docks, TRD-19).
void shop(World& world, Id id, Observer* observer);

// MIL-23: what a fighter, the first ship to fight in, costs a character where it is; 0 if it's not at a planet.
double arms_price(const World& world, Id id, yards::Prices* prices = nullptr);

// PIR-22: a planet buys its commander's next ship, if that costs at most this. Returns what
// it paid.
double arm(World& world, Id commander, Id planet, double most, Observer* observer);

// MIL-23: a new commander is paid its signing bonus from the planet's treasury, in cash.
// An unarmed one buys its first fighter with it; an armed one spends it by its own rule
// (SYS-8), so it may buy a better ship.
// Returns what it was paid.
double sign_on(World& world, Id commander, Id planet, double bonus, Observer* observer);

}  // namespace lattice::chars
