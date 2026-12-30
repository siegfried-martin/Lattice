#pragma once

#include <vector>

#include "lattice/world.hpp"

// Where a shipyard's parts come from (ECO-6): its planet's own stock, and other planets' at their
// price and the carriage, whichever is cheapest for the next few. So a ship costs much the same from
// one yard to the next.
namespace lattice::yards {

struct Lot {
    Id planet = kNone;  // whose stock; none: rushed in, from nobody
    double qty = 0;
    double money = 0;     // to that planet, tax included; a rushed lot's is a sink
    double carriage = 0;  // for bringing it here, a sink
};

struct Order {
    std::vector<Lot> lots;
    double cost = 0;
};

// What `qty` parts would come from and cost at this planet's yard.
Order order(const World& world, Id planet, double qty);

// Buys them, as far as `budget` goes. Returns what was paid.
double buy(World& world, Id planet, double qty, double budget);

}  // namespace lattice::yards
