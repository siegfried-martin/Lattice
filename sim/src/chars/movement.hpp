#pragma once

#include <algorithm>
#include <utility>

#include "lattice/world.hpp"

// Moving characters (TIM-4 to TIM-6): routes of legs over open space, the Lattice and
// hop lanes, Lattice fuel at entry (SYS-21), and the open-space step that finds
// encounters.
namespace lattice::move {

// Starts the character, which must be at a planet, on the reference route to dest
// (TIM-4). Returns false if it's already there or there's no route.
bool travel_to(World& world, Id character, Id dest);

// The legs of the reference route from planet a to planet b.
std::vector<Leg> route_legs(const World& world, Id a, Id b);

// The legs a traveller of a faction (or none) takes from a to b: the reference route,
// unless it would enter or leave the Lattice at a gate held by a faction at war with
// the traveller's, which both keys shut to it (WLD-12, DIP-6), or at a gate blockaded by
// another faction (MIL-17); then a route that gets on and off elsewhere and crosses the
// rest in open space (WLD-13). Blockades are as the facts given say, or the truth
// without them; a gate the traveller's own faction blockades is open to it.
// With lattice false (a ship without a Lattice Drive, TRD-18), open space and hop lanes only.
std::vector<Leg> plan(const World& world, Id faction, Id a, Id b, const Facts* facts = nullptr, bool lattice = true);
// Whether a character can ride the Lattice: not a pirate (PIR-2), and every ship in its
// fleet has a Lattice Drive (TRD-18).
bool uses_lattice(const World& world, const Character& c);
// Reference travel days for it: by the Lattice if it can ride it, else off it.
double ref_days(const World& world, const Character& c, Id from, Id to);

// The same between vertices: planets (0 to P-1), then Lattice nodes. A gate it's going to
// is never shut to it. With board_at_start false it's in open space at a.
std::vector<Leg> plan_between(const World& world, Id faction, std::int32_t a, std::int32_t b, const Facts* facts,
                              bool board_at_start = true, bool lattice = true);

// Changes what's left of a leg under way, keeping how far along it is (ARC-13).
inline void retime_leg(Leg& leg, Time now, Time left) {
    const double span = static_cast<double>(std::max<Time>(1, leg.arrive - leg.depart));
    const double done = std::clamp(static_cast<double>(now - leg.depart) / span, 0.0, 0.999);
    left = std::max<Time>(1, left);
    leg.depart = now - static_cast<Time>(static_cast<double>(left) * done / (1 - done));
    leg.arrive = now + left;
}
// How long a leg takes a fleet with this open-space speed.
Time leg_time(const World& world, const Leg& leg, double speed);
// The gate a boost leg belongs to (WLD-9), or none for another leg.
Id boost_gate(const World& world, const Leg& leg);
// At the start of a leg: a boost leg whose gate is dark is flown in open space at the
// fleet's own speed instead (WLD-9).
void fly_if_dark(World& world, Leg& leg);

// A sortie: out toward a planet without landing, to a point `standoff` sector widths short
// of it on the way in, held there for `hold`, then home (raids, war scouting, patrols).
// Empty if there's no way.
std::vector<Leg> sortie(const World& world, Id faction, Id home, Id target, double standoff, Time hold, bool lattice = true);

// Sets a character, which must be at a planet, off on a prepared route.
bool start_route(World& world, Id character, std::vector<Leg> route);

// A battle stopped a character mid-leg; it picks up where it left off (TIM-6).
void pause(World& world, Id character);
void resume(World& world, Id character);
// Gives up the holds left on its route, the one it's on included: it heads on at once
// (a raider with a prize makes for home, escape round).
void cut_hold(World& world, Id character);
// On its way in open space, or on station: it flies to (x, y) instead, holds there, then lands
// at the planet (a hunter that has found its quarry, PIR-23). It sets off after `wait`.
void divert(World& world, Id character, double x, double y, Time hold, Id planet, Time wait = 0);
// In open space and stopped: it picks its leg up again from (x, y), where the rendered game left it
// (ARC-13).
void rejoin(World& world, Id character, double x, double y);
// Stopped, and moved to (x, y) while it was: it goes on from there when it resumes (ARC-13).
void shift(World& world, Id character, double x, double y);
// Moves the end of the leg it's on, so that this much of it is left, keeping its place along it (ARC-13).
void retime(World& world, Id character, Time left);
// Drops the rest of its route for one straight leg of open space from where it is to the
// planet (a border scout that saw an enemy army, INF-9).
void head_home(World& world, Id character, Id planet);

// Estimates along the reference route for this character's fleet, or off the Lattice for
// one that can't ride it.
double trip_days(const World& world, const Character& c, Id from, Id to);
double fuel_cost(const World& world, const Character& c, Id from, Id to);

// Fuel is a good (ECO-11): a fleet buys it where it sets off onto the Lattice, at that
// planet's ask and tax, paid to its treasury; what the stock lacks comes from the
// Authority's depot at fuel.emergency × base, a sink. units is length × fuel.burn × ships.
double fuel_units(const World& world, double lattice_length, std::size_t ships);
double fuel_quote(const World& world, Id planet, double units);
double buy_fuel(World& world, Character& c, Id planet, double units);

// A leg ended: start the next, or land.
void on_arrive(World& world, Id character, std::uint32_t seq, Observer* observer);

// Where a character is now, in sector widths.
std::pair<double, double> position(const World& world, const Character& c);

}  // namespace lattice::move
