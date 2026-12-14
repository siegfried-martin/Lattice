#pragma once

#include "lattice/world.hpp"

// Contracts (MOD-4, REL-8): either side can end any contract at any time.
namespace lattice::contracts {

Id sign(World& world, ContractKind kind, Id employer, Id employee, double pay, Time period, Id mission = kNone);
// Ends a contract; kNone (one already ended) does nothing.
void end(World& world, Id contract);
// Moves a contract to another employer (a loan, MIL-3).
void transfer(World& world, Id contract, Id employer);
// The alive contract of this kind the character holds as employee, or none.
Id held(const World& world, Id character, ContractKind kind);
// The one-job contract carrying out this mission that the character holds, or none.
Id for_mission(const World& world, Id character, Id mission);
// Its sworn scout's contract, a scout contract paid by the period (INF-9, sweep round), or none.
Id sworn_scout(const World& world, Id character);

}  // namespace lattice::contracts
