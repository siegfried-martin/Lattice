#pragma once

#include "lattice/world.hpp"
#include "politics/budget.hpp"

// The player sworn to a governor (CHR-22): asking to be taken on, leaving, and what their lord asks of them. The pay, and
// whether they're kept on, are the governor's budget's, as for any other commander (MIL-2).
namespace lattice::service {

// The player's service contract, or kNone.
Id contract(const World& world);
// What the governor where they've landed would offer them, or why not.
budget::Terms terms(const World& world);
bool swear(World& world, Observer* observer);
// What they'd give back of a signing bonus for leaving now: the part of its term they haven't served.
double unserved(const World& world);
// They leave. What they can't pay back of the bonus costs them their lord's good opinion instead.
bool leave(World& world, Observer* observer);

// Every day: a lord who has had enough lets them go; an order that's over or that they never answered is closed; and if
// there's none, and the faction has a use for them that word has reached them of, they get one.
void daily(World& world, Observer* observer);
// Whether they could take up the order they've been given, or why not.
const char* why_not(const World& world);
bool take_order(World& world, Observer* observer);
void refuse_order(World& world, Observer* observer);
// They fought for this besieged planet's side to the end.
void fought_for(World& world, Id planet, Observer* observer);

}  // namespace lattice::service
