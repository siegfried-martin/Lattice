#pragma once

#include <map>
#include <utility>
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

// What a planet's stock has to offer the yard: how much, and what sets the price.
struct Source {
    Id planet = kNone;
    double stock = 0, least = 0;  // now, and what it keeps
    double reserve = 0, level = 0;
    double tax = 0, carriage = 0;  // a unit's, from there
    double ask = 0;                // what the next unit costs there
    std::size_t lot = 0;           // in the order, from 1
};

// What orders would cost, each yard's sources found once and each answer kept: finding them is most of an order's work. For someone who
// prices several ships and buys none in between, as it's out of date once anything's bought.
class Prices {
public:
    explicit Prices(const World& world) : world_(world) {}
    double cost(Id planet, double qty);

private:
    const World& world_;
    std::map<Id, std::vector<Source>> sources_;
    std::map<std::pair<Id, double>, double> costs_;
};

// What `qty` parts would come from and cost at this planet's yard.
Order order(const World& world, Id planet, double qty);

// Buys them, as far as `budget` goes. Returns what was paid.
double buy(World& world, Id planet, double qty, double budget);

}  // namespace lattice::yards
