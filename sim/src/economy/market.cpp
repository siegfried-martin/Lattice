#include "lattice/market.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <vector>

#include "economy/economy.hpp"
#include "lattice/happiness.hpp"

namespace lattice::market {

namespace {

// How well a planet makes a good by its tier, 1 at high, 0 if it isn't one of its three.
// One of its three counts in full for what a planet holds to sell or use; a retooled good
// by its specialty (PRD-16).
double sales_weight(const Config& c, const Planet& p, Good g);

double tier_eff(const Config& c, Tier t) { return t == kHigh ? c.prod.eff_high : t == kMedium ? c.prod.eff_medium : c.prod.eff_low; }

}  // namespace

const std::vector<Good>& users_of(const Config& c, Good g) {
    // Which luxuries are mined decides the recipes; the lists are kept for the last set
    // asked about, which in a run never changes.
    thread_local std::uint32_t cached = ~0u;
    thread_local std::array<std::vector<Good>, kGoodCount> users;
    std::uint32_t mask = 0;
    for (Good l : kLuxuries) {
        if (mined(c, l)) mask |= 1u << l;
    }
    if (mask != cached) {
        for (auto& u : users) u.clear();
        for (int i = 0; i < kGoodCount; ++i) {
            for (Good in : recipe(c, static_cast<Good>(i)).in) {
                if (in != kGoodCount) users[in].push_back(static_cast<Good>(i));
            }
        }
        cached = mask;
    }
    return users[g];
}

double reserve(const Config& c, const Planet& p, Good g) {
    // A planet that makes a good well needs less of it in store (PRD-10, wealth round);
    // raws, components and fuel are held for selling and for use, and aren't cut.
    const GoodKind k = kind_of(g);
    if (k == GoodKind::Raw || k == GoodKind::Component || k == GoodKind::Fuel) return stock_target(c, p, g);
    if (k == GoodKind::Luxury) return stock_target(c, p, g);  // what citizens hold for themselves (PRD-20)
    return (1 - c.price.maker_reserve * specialty(c, p, g)) * stock_target(c, p, g);
}

namespace {

double sales_weight(const Config& c, const Planet& p, Good g) {
    if (retooled(c, p, g)) return specialty(c, p, g);
    return slot_of(p, g) >= 0 ? 1 : p.trained[g] > 0 ? specialty(c, p, g) : 0;
}

}  // namespace

double specialty(const Config& c, const Planet& p, Good g) {
    if (retooled(c, p, g)) return std::clamp((p.skill[g] + p.trained[g]) / (c.prod.eff_high - c.prod.eff_floor), 0.0, 1.0);
    const int s = slot_of(p, g);
    const double own = s >= 0 ? tier_eff(c, p.tiers[static_cast<std::size_t>(s)]) : 0;
    const double learnt = p.trained[g] > 0 ? std::min(c.project.train_max, std::max(own, c.prod.eff_floor) + p.trained[g]) : 0;
    return std::min(1.0, std::max(own, learnt) / c.prod.eff_high);
}

void seed_skill(const Config& c, Planet& p) {
    p.skill = {};
    const double cap = c.prod.eff_high - c.prod.eff_floor;
    double sum = 0;
    int drawn = 0, others = 0;
    for (int i = 0; i < kGoodCount; ++i) {
        const auto g = static_cast<Good>(i);
        if (!retooled(c, p, g)) continue;
        const int s = slot_of(p, g);
        if (s < 0) {
            ++others;
            continue;
        }
        p.skill[g] = std::max(0.0, tier_eff(c, p.tiers[static_cast<std::size_t>(s)]) - c.prod.eff_floor);
        sum += p.skill[g];
        ++drawn;
    }
    // Every refiner and manufacturer has at least prod.skill_budget in all, so each is good
    // at several goods however many of its three were life support (PRD-16): what its draw
    // left short goes first to its drawn goods, up to high, then evenly to the tier's rest.
    double extra = c.prod.skill_budget - sum;
    if (extra <= 0 || drawn == 0) return;
    const double room = cap * drawn - sum;
    const double fill = room > 0 ? std::min(1.0, extra / room) : 0;
    extra -= fill * room;
    for (int i = 0; i < kGoodCount; ++i) {
        const auto g = static_cast<Good>(i);
        if (!retooled(c, p, g)) continue;
        if (slot_of(p, g) >= 0) p.skill[g] += fill * (cap - p.skill[g]);
        else p.skill[g] = std::min(cap, std::max(0.0, extra) / others);
    }
}

int slot_of(const Planet& p, Good g) {
    for (int s = 0; s < 3; ++s) {
        if (p.makes[static_cast<std::size_t>(s)] == g) return s;
    }
    return -1;
}

double chain_labour(const Config& c, Good g) {
    double l = 1 / c.goods[g].yield;
    for (Good i : recipe(c, g).in) {
        if (i != kGoodCount) l += c.goods[g].input * chain_labour(c, i);
    }
    return l;
}

double input_cost(const Config& c, const Planet& p, Good g) {
    if (!from_inputs(c, p, g)) return 0;
    double cost = 0;
    for (Good i : recipe(c, g).in) {
        // An input it holds none of is reckoned at its base price: it hasn't a market for
        // it yet, and would make one by starting (PRD-16).
        if (i == kGoodCount) continue;
        const double r = reserve(c, p, i);
        if (r <= 0) {
            cost += c.goods[g].input * c.goods[i].base_price * level(c, p);
            continue;
        }
        // Without the price ceiling, as worth() is without the floor: an input running out
        // costs whatever it takes to send its workers to something they have inputs for,
        // rather than leave them standing at an empty store (PRD-13).
        const auto& in = c.goods[i];
        const double scarce = in.base_price * level(c, p) * power(r / std::max(p.stock[i], r * 1e-9), in.k);
        cost += c.goods[g].input * std::max(price(c, p, i), scarce);
    }
    return cost;
}

double stock_target(const Config& c, const Planet& p, Good g) {
    const auto& gp = c.goods[g];
    switch (kind_of(g)) {
        case GoodKind::LifeSupport:
            return gp.reserve_days * daily_use(c, p, g);
        case GoodKind::Luxury:
            // What a normal day's use keeps at home when a fixed share is used up a day (PRD-20).
            return c.lux.normal * c.happy.need * p.population / c.lux.eat_share;
        case GoodKind::Materiel:
            // Parts are held for what the planet uses, plus a little for every thousand
            // people whatever it uses (money round).
            return gp.reserve_days * (p.population * gp.consumption + p.parts_use);
        case GoodKind::Contraband:
            return p.pirate ? gp.reserve_days * p.population * gp.consumption : 0;
        case GoodKind::Fuel:
            // Every planet holds fuel for the ships that set off from it (ECO-11): a little
            // for every thousand people, plus what it sells a day, averaged; a refiner of it
            // holds for its sales too.
            return gp.reserve_days * (p.population * gp.consumption + p.fuel_use +
                                      sales_weight(c, p, g) * c.prod.sales_share * full_output(c, p, g));
        case GoodKind::Raw:
        case GoodKind::Component: {
            // What its labour would use as an input, at least prod.sales_share of its full
            // output, and that share of what it could make for sale (PRD-13, SYS-3): a
            // planet that neither uses nor makes it holds none. A user holds for its
            // capacity, not only its labour: a short input is dear, which pulls labour off
            // and would shrink the market merchants see until no load was worth carrying.
            // A retooler's goods count by its skill in them; a good it makes only at the
            // floor, by its labour alone (PRD-16).
            double use = 0;
            for (Good o : users_of(c, g)) {
                if (!from_inputs(c, p, o)) continue;
                const double weight = sales_weight(c, p, o);
                if (weight <= 0 && p.labour[o] <= 0) continue;
                use += c.goods[o].input * full_output(c, p, o) * std::max(p.labour[o], c.prod.sales_share * weight);
            }
            const double sell = sales_weight(c, p, g) * c.prod.sales_share * full_output(c, p, g);
            return gp.reserve_days * (use + sell);
        }
    }
    return 0;
}

double money_at_base(const Config& c, const Planet& p) {
    double day = 0;  // a normal day's use a thousand people, at base prices
    for (Good g : kLifeSupport) day += c.goods[g].consumption * c.goods[g].base_price;
    for (Good g : kLuxuries) day += c.lux.normal * c.happy.need * c.goods[g].base_price;
    return p.population * day * c.econ.money_days;
}

double level(const Config& c, const Planet& p) {
    const double base = money_at_base(c, p);
    return base > 0 ? std::max(1e-6, p.citizens / base) : 1;
}

double luxuries_held(const Config& c, const Planet& p) {
    double all = 0;
    for (Good g : kLuxuries) all += kept(c, p, g);
    return all;
}

double lux_worth(const Config& c, double own, double all, double normal) {
    const double every = normal * static_cast<double>(kLuxuries.size());
    const double a = (1 + c.lux.first_own) * normal / (own + c.lux.first_own * normal);
    const double b = (1 + c.lux.first_all) * every / (all + c.lux.first_all * every);
    return std::sqrt(a * b);
}

namespace {

// Life support comes first (PRD-10): short of it, luxuries lose their pull.
double fed(const Config& c, const Planet& p) {
    double least = 1;
    if (c.lux.fed_fill <= 0) return least;
    for (Good g : kLifeSupport) {
        const double r = c.lux.fed_fill * stock_target(c, p, g);
        if (r > 0) least = std::min(least, p.stock[g] / r);
    }
    return std::max(least, 0.01);
}

}  // namespace

double daily_use(const Config& c, const Planet& p, Good g) {
    return p.population * c.goods[g].consumption;
}

double price(const Config& c, const Planet& p, Good g) {
    const double r = reserve(c, p, g);
    const auto& gp = c.goods[g];
    const double base = gp.base_price * level(c, p);
    if (r <= 0) return base * c.price.min;
    if (kind_of(g) == GoodKind::Luxury) return std::max(p.export_worth[g], base * fed(c, p) * lux_worth(c, p.stock[g], luxuries_held(c, p), r));
    const double stock = std::max(p.stock[g], r * 1e-9);
    // A maker won't sell for less than it believes the good is worth (PRD-10, wealth round).
    return std::max(p.export_worth[g], base * std::clamp(power(r / stock, gp.k), c.price.min, c.price.max));
}

double contraband_want(const Config& c, const Planet& p) {
    const double full = p.population * c.goods[kStims].consumption;
    return std::min(full * (happiness::craving(c, p.happiness) + c.pirate.habit * p.habit), c.pirate.demand_cap * p.population);
}

double street_room(const Config& c, const Planet& p) {
    return std::max(0.0, contraband_want(c, p) * c.pirate.stash_days - p.stock[kStims]);
}

double street_price(const Config& c, const Planet& p) {
    const double full = contraband_want(c, p) * c.pirate.stash_days;
    return full > 0 ? c.goods[kStims].base_price * c.pirate.contraband_price * street_room(c, p) / full : 0;
}

double street_sale(double price, double room, double qty) { return room > 0 ? price * qty * (1 - qty / (2 * room)) : 0; }

double street_best(double price, double room, double least) { return price > least ? room * (1 - least / price) : 0; }

double floor_stock(const Config& c, const Planet& p, Good g) {
    return kind_of(g) == GoodKind::LifeSupport ? c.price.sell_floor * reserve(c, p, g) : 0;
}

double efficiency(const Config& c, const Planet& p, Good g) {
    const auto& e = c.prod;
    double eff = 0;
    if (g == kStims) {
        eff = p.pirate ? e.eff_high : 0;
    } else if (p.pirate && kind_of(g) == GoodKind::Luxury) {
        return 0;
    } else {
        if (retooled(c, p, g)) {
            eff = e.eff_floor + p.skill[g];  // PRD-16
        } else {
            const int s = slot_of(p, g);
            if (s >= 0) eff = tier_eff(c, p.tiers[static_cast<std::size_t>(s)]);
        }
        if (eff == 0 && kind_of(g) == GoodKind::LifeSupport) eff = e.eff_floor;
        // Parts from scratch: every step of the chain at the floor, no inputs (PRD-18).
        if (eff == 0 && kind_of(g) == GoodKind::Materiel) eff = e.eff_floor / (c.goods[g].yield * chain_labour(c, g));
    }
    // A new capability (PRD-21) adds to what it does, or to the floor for a good it never made.
    if (p.trained[g] > 0) eff = std::max(eff, std::min(c.project.train_max, std::max(eff, e.eff_floor) + p.trained[g]));
    const int shift = p.shift[g];
    if (shift < 0) eff *= std::pow(c.event.bumper_mult, -shift);
    if (shift > 0) eff *= std::pow(c.event.drought_mult, shift);
    return eff;
}

double kept(const Config& c, const Planet& p, Good g) {
    if (!mined(c, g) || slot_of(p, g) < 0 || p.export_worth[g] <= 0) return p.stock[g];
    return std::min(p.stock[g], reserve(c, p, g) * c.goods[g].base_price * level(c, p) / p.export_worth[g]);
}

double worth(const Config& c, const Planet& p, Good g) {
    const double r = reserve(c, p, g);
    const auto& gp = c.goods[g];
    if (r <= 0 || kind_of(g) == GoodKind::Luxury) return price(c, p, g);
    const double stock = std::max(p.stock[g], r * 1e-9);
    return std::max(p.export_worth[g], gp.base_price * level(c, p) * std::min(c.price.max, power(r / stock, gp.k)));
}

double full_output(const Config& c, const Planet& p, Good g) {
    return p.population * c.prod.labour_per_capita * c.goods[g].yield * efficiency(c, p, g) * p.productivity;
}

Fill buy(Planet& p, const Config& c, Good g, double max_qty, double budget, double max_unit) {
    Fill f;
    const double r = reserve(c, p, g);
    if (r <= 0) return f;
    const double chunk = std::max(c.price.chunk * r, std::min(max_qty, p.stock[g]) / kMaxChunks), rate = tax(c, p, g);
    while (f.qty < max_qty - 1e-9) {
        const double unit = ask(c, p, g) * (1 + rate);
        if (unit > max_unit) break;
        double q = std::min({chunk, max_qty - f.qty, sellable(c, p, g), (budget - f.money) / unit});
        if (q <= 1e-9) break;
        p.stock[g] -= q;
        p.citizens += q * unit / (1 + rate);
        receive(p, q * unit * rate / (1 + rate));  // ECO-3
        f.qty += q;
        f.money += q * unit;
    }
    return f;
}

Fill quote_buy(Planet p, const Config& c, Good g, double max_qty, double budget, double max_unit) {
    return buy(p, c, g, max_qty, budget, max_unit);
}

Fill sell(Planet& p, const Config& c, Good g, double qty, double min_unit) {
    Fill f;
    const double r = reserve(c, p, g);
    if (r <= 0) return f;
    const double chunk = std::max(c.price.chunk * r, qty / kMaxChunks), rate = tax(c, p, g);
    while (f.qty < qty - 1e-9) {
        const double price = bid(c, p, g), unit = price * (1 - rate);
        if (unit < min_unit) break;
        const double q = std::min({chunk, qty - f.qty, p.citizens / price});
        if (q <= 1e-9) break;
        p.stock[g] += q;
        pay(p, q * price);  // citizens pay the bid, and the treasury takes its tax (ECO-3)
        receive(p, q * price * rate);
        f.qty += q;
        f.money += q * unit;
    }
    return f;
}

}  // namespace lattice::market
