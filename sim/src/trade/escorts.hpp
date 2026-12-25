#pragma once

#include "lattice/world.hpp"

// Escorts (TRD-8 to TRD-10, SYS-7): a private contract for one trip, paid at its end.
namespace lattice::escorts {

// At a stop, before setting off: hire the escort that saves most, if any (TRD-9):
//   expected_loss(e) = cargo value x believed route risk x merchant.loss_rate x (1 - protection(e))
//   protection(e)    = escort combat / (escort combat + merchant.threat_ref x route risk)
//   price(e)         = escort.rate x escort combat x trip days
// Candidates are armed characters idle at the same planet, who take it by fit and pay
// (TRD-10, CHR-10). The escort travels with the merchant.
void consider(World& world, Id merchant, Observer* observer);

// The trip is over: pay the escort (REL-9) and let it go, or keep it on retainer
// (TRD-19): when what escorts cost the merchant over about a month passes the escort's
// wage (a commander's stipend for its fleet, MIL-2), the merchant holds
// escort.retainer_months of it above its reserve, and the wage beats what the escort
// makes. A guard on retainer stays until that month's worth falls below its wage or the
// merchant can't pay a month of it.
void finish(World& world, Id merchant, Observer* observer);

// A guard on retainer is paid a day's share of its wage; one whose merchant has stopped
// trading (it governs, stewards, serves, has turned pirate or joined an army) is let go.
void daily(World& world, Id merchant);

// The merchant's guard, if it has one on retainer, else kNone.
Id guard(const World& world, Id merchant);

}  // namespace lattice::escorts
