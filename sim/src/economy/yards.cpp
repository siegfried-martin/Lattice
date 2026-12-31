#include "economy/yards.hpp"

#include <algorithm>
#include <queue>

#include "lattice/market.hpp"
#include "war/diplomacy.hpp"
#include "war/gates.hpp"

namespace lattice::yards {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// A planet's stock as an order draws on it.
struct Source {
    Id planet = kNone;
    double stock = 0, least = 0;  // now, and what it keeps
    double reserve = 0, level = 0;
    double tax = 0, carriage = 0;  // a unit's, from there
    std::size_t lot = 0;           // in the order, from 1

    double ask(const Config& c, const Planet& p) const {
        const auto& g = c.goods[kParts];
        const double scarce = std::clamp(market::power(reserve / std::max(stock, reserve * 1e-9), g.k), c.price.min, c.price.max);
        return std::max(p.export_worth[kParts], g.base_price * level * scarce) * (1 + c.price.spread / 2) * (1 + tax);
    }
};

Source source(const World& w, Id planet, Id yard, double days) {
    const Config& c = w.config;
    const Planet& p = w.planets[at(planet)];
    Source s{.planet = planet, .stock = p.stock[kParts], .reserve = market::reserve(c, p, kParts), .level = market::level(c, p), .tax = market::tax(c, p, kParts)};
    if (planet == yard) return s;
    s.least = c.yard.keep * s.reserve;
    s.carriage = c.goods[kParts].base_price * (c.yard.handling + c.yard.carriage * days);
    return s;
}

}  // namespace

Order order(const World& w, Id yard, double qty) {
    Order out;
    if (qty <= 0) return out;
    const Config& c = w.config;
    const double rushed = c.goods[kParts].base_price * c.price.max;
    std::vector<Source> from;
    const auto offer = [&](Id p, double days) {
        Source s = source(w, p, yard, days);
        if (s.reserve > 0 && s.stock - s.least > 1e-9) from.push_back(s);
    };
    offer(yard, 0);
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (p == yard || w.planets[at(p)].siege != kNone) continue;
        const double days = w.derived.travel(p, yard);
        if (days > c.yard.reach_days || diplomacy::hostile_planets(w, p, yard)) continue;
        if ((gates::cut_off(w, p) || gates::cut_off(w, yard)) && w.derived.route(p, yard).lattice > 0) continue;
        offer(p, days);
    }

    // The cheapest first, a step at a time, as each price rises (SYS-3). Of two alike, the first.
    using Next = std::pair<double, std::size_t>;
    std::priority_queue<Next, std::vector<Next>, std::greater<>> next;
    const auto unit = [&](const Source& s) { return s.ask(c, w.planets[at(s.planet)]) + s.carriage; };
    for (std::size_t i = 0; i < from.size(); ++i) next.push({unit(from[i]), i});
    double left = qty;
    while (left > 1e-9 && !next.empty()) {
        const auto [price, i] = next.top();
        if (price >= rushed) break;
        next.pop();
        Source& s = from[i];
        const double q = std::min({left, s.stock - s.least, std::max(c.price.chunk * s.reserve, qty / market::kMaxChunks)});
        if (s.lot == 0) out.lots.push_back({.planet = s.planet}), s.lot = out.lots.size();
        Lot& lot = out.lots[s.lot - 1];
        lot.qty += q, lot.money += q * (price - s.carriage), lot.carriage += q * s.carriage;
        out.cost += q * price;
        s.stock -= q, left -= q;
        if (s.stock - s.least > 1e-9) next.push({unit(s), i});
    }
    if (left > 1e-9) {
        out.lots.push_back({.qty = left, .money = left * rushed});
        out.cost += left * rushed;
    }
    return out;
}

double buy(World& w, Id yard, double qty, double budget) {
    w.planets[at(yard)].parts_today += qty;  // the yard's demand, met or not, sizes its reserve
    const Order o = order(w, yard, qty);
    // Only what can be paid for (ECO-19): buyers check the price first.
    // An order for nothing costs nothing, whatever rounding has left of the budget.
    const double part = o.cost > 0 && o.cost > budget ? std::max(0.0, budget) / o.cost : 1;
    auto& l = w.ledger;
    for (const Lot& lot : o.lots) {
        const double money = part * lot.money, carriage = part * lot.carriage;
        l.money_sunk += carriage, l.parts_carriage += carriage;
        if (lot.planet == kNone) {
            l.money_sunk += money, l.parts_rushed += money;
            continue;
        }
        Planet& p = w.planets[at(lot.planet)];
        const double rate = market::tax(w.config, p, kParts);
        p.stock[kParts] -= part * lot.qty;
        p.citizens += money / (1 + rate);
        market::receive(p, money * rate / (1 + rate));  // ECO-3
        l.consumed[kParts] += part * lot.qty;  // built into the ship or fired
        l.parts_paid += money;
        if (lot.planet != yard) l.parts_brought += money;
    }
    return part * o.cost;
}

}  // namespace lattice::yards
