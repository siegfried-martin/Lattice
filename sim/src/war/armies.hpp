#pragma once

#include <utility>
#include <vector>

#include "lattice/world.hpp"

// Armies on the move, sieges, relief and capture (SYS-13, MIL-7 to MIL-12, FAC-8 to FAC-10).
namespace lattice::armies {

// The chance of winning, A^2 / (A^2 + D^2) (MIL-9).
double odds(double attack, double defence);

// Sends everyone at home at a planet to the relief of another, or of a gate (MIL-11,
// MIL-17), its own included: at once, lent to the planet relieved. None if there's nobody.
Id send_relief(World& world, Id planet, Id target, Observer* observer, Id node = kNone);
// A liege sends these of its fleets at home to hold a planet near revolt for some days (ECO-13), on
// their usual pay. They go home after.
Id send_guard(World& world, Id from, Id target, const std::vector<Id>& fleets, double days, Observer* observer);
// The share of its pay a fleet of this power gets for answering a call for guards: they're paid for the
// strength the planet asked for, not for all they bring (MSN-17).
double guard_share(const Army& army, double power);
// A gate's holder takes it back from a blockade when those at home can beat its garrison,
// or nobody holds it (MIL-17).
void retake_gate(World& world, Id planet, Observer* observer);
// Musters done: an army sets out for its target.
void march(World& world, Id army, Observer* observer);
// The way it would go from where it stands to a planet, or to a gate if dest_node is one. Empty if there's none, or it's moving.
std::vector<Leg> way(const World& world, Id army, Id dest, Id dest_node = kNone);
// An army gives up and goes home, once it's out of any battle.
void call_off(World& world, Id army, Observer* observer);

// What an armada is worth to a commander (MIL-2, MIL-28, SYS-9), against staying at its
// post: join = wages + expected bounties, spoils and rewards - expected losses - fuel;
// home = its stipend x armada.stake_months x how much its being there lowers the chance
// the planet falls to the armies its planet has seen coming. days: how long it's away.
struct Weighed {
    double join = 0, home = 0, days = 0;
};
Weighed weigh(const World& world, const Army& army, Id character);

// A character leaves an army it serves in and goes its own way (a loan that's run out).
void dismiss(World& world, Id army, Id character, Observer* observer);

// An army's muster deadline (token 0), or a garrison's time up (token: its travel_seq + 1).
void muster_deadline(World& world, Id army, std::uint32_t token, Observer* observer);
// A called commander reached the muster point.
void member_arrived(World& world, Id character, Observer* observer);
void on_arrive(World& world, Id army, std::uint32_t seq, Observer* observer);
void battle_over(World& world, Id battle, int winner, Observer* observer);
void siege_round(World& world, Id siege, Observer* observer);
// Whether a siege is over as things stand now, and if so ends it: the besiegers destroyed or giving up, or a planet
// taken with nothing left to hold it. beside_army, beside_planet: combat power on either side that's nobody's of the
// simulation's (the player). True if it ended, or its defenders came out to fight.
bool settle(World& world, Id siege, double beside_army, double beside_planet, Observer* observer);
// A planet's siege is fought out on screen from now on (stage::take_siege): its days pass, and nothing is worn down by
// them; any battle there is part of it. False if it can't be. And it's the simulation's again.
bool stage(World& world, Id siege);
// An army that's at its target lays siege to it, for tests.
void lay_siege(World& world, Id army, Observer* observer);
void unstage(World& world, Id siege);
// A call for help reaches a liege: send relief, or pass the call up (MIL-11).
void call_for_help(World& world, Id siege, Id liege, Observer* observer);

void leave(World& world, Id army, Id character);
void disband(World& world, Id army, Observer* observer);

double power(const World& world, const Army& army);
// Who's at a planet to fight for it: its governor's fleet and its sworn commanders at
// their post (MIL-20). Marching, the governor comes only if it can sail (a steward stays).
std::vector<Id> ready(const World& world, Id planet, bool marching = false);
// Those of them who'd set out for another planet together (TRD-18): where the way there is the Lattice's, the ones
// who can ride it, or if none can, all of them by open space.
std::vector<Id> marchers(const World& world, std::vector<Id> fleets, Id from, Id to);
// Everyone who'd hold a planet if it's attacked: those, and the members of any army of its
// faction covering it, helping it or gathering there (MIL-10).
std::vector<Id> holders(const World& world, Id planet);
// Where those who take an army's wage go: its home, or a besieged planet that called (MIL-26).
Id gathers_at(const Army& army);
// An armada drops what it was doing and goes to break a siege of a friendly planet (MIL-28). It
// has to be standing somewhere.
void divert(World& world, Id army, Id siege, Observer* observer);
std::pair<double, double> position(const World& world, const Army& army);

}  // namespace lattice::armies
