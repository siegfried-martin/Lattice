#include "lattice/market.hpp"

#include <algorithm>
#include <cmath>

#include "economy/economy.hpp"
#include "lattice/happiness.hpp"

namespace lattice::market {

namespace {

// How well a planet makes a good by its tier, 1 at high, 0 if it isn't one of its three.
double maker_share(const Config& c, const Planet& p, Good g) {
    for (int s = 0; s < 3; ++s) {
        if (p.makes[static_cast<std::size_t>(s)] != g) continue;
        const Tier t = p.tiers[static_cast<std::size_t>(s)];
        return (t == kHigh ? c.prod.eff_high : t == kMedium ? c.prod.eff_medium : c.prod.eff_low) / c.prod.eff_high;
    }
    return 0;
}

}  // namespace

double reserve(const Config& c, const Planet& p, Good g) {
    // A planet that makes a good well needs less of it in store (PRD-10, wealth round).
    return (1 - c.price.maker_reserve * maker_share(c, p, g)) * stock_target(c, p, g);
}

double stock_target(const Config& c, const Planet& p, Good g) {
    const auto& gp = c.goods[g];
    switch (kind_of(g)) {
        case GoodKind::LifeSupport:
            return gp.reserve_days * daily_use(c, p, g);
        case GoodKind::Luxury:
            // An unhappy planet stocks more, so it bids more at the same stock (PRD-10, SYS-3);
            // so does one eating few kinds of luxury, so the kinds it lacks are carried to it
            // (wealth round).
            return gp.reserve_days * p.population * c.happy.need * (1 + c.happy.want * happiness::misery(c, p.happiness)) *
                   (1 + c.happy.variety_want * std::max(0.0, 1 - p.variety / c.pop.variety_ref));
        case GoodKind::Materiel:
            // Parts are held for what the planet uses, plus a little for every thousand
            // people whatever it uses (money round).
            return gp.reserve_days * (p.population * gp.consumption + p.parts_use);
        case GoodKind::Contraband:
            return p.pirate ? gp.reserve_days * p.population * gp.consumption : 0;
    }
    return 0;
}

double daily_use(const Config& c, const Planet& p, Good g) {
    const double crowd = c.pop.crowding > 0 ? 1 + std::pow(p.population / c.pop.crowding, 2) : 1;
    return p.population * c.goods[g].consumption * crowd;
}

double wealth(const Config& c, const Planet& p) {
    const double months = p.treasury / economy::monthly_costs(c, p);
    const double spare = months / c.budget.reserve_months;
    if (spare <= 1) return 1;
    return std::min(c.price.wealth_max, 1 + c.price.wealth * std::log(spare));
}

double price(const Config& c, const Planet& p, Good g) {
    const double r = reserve(c, p, g);
    const auto& gp = c.goods[g];
    if (r <= 0) return gp.base_price * c.price.min;
    const double stock = std::max(p.stock[g], r * 1e-9);
    // A maker won't sell for less than it believes the good is worth (PRD-10, wealth round).
    return std::max(p.export_worth[g], gp.base_price * wealth(c, p) * std::clamp(std::pow(r / stock, gp.k), c.price.min, c.price.max));
}

double floor_stock(const Config& c, const Planet& p, Good g) {
    return kind_of(g) == GoodKind::LifeSupport ? c.price.sell_floor * reserve(c, p, g) : 0;
}

bool can_buy(const Config& c, const Planet& p, Good g) {
    const double monthly_income = std::max(0.0, p.income_avg) * static_cast<double>(c.time.payment_days);
    const GoodKind k = kind_of(g);
    const double limit = k == GoodKind::Luxury || k == GoodKind::Materiel ? c.econ.luxury_credit : c.econ.credit_limit;
    return p.treasury >= -limit * monthly_income;
}

double efficiency(const Config& c, const Planet& p, Good g) {
    const auto& e = c.prod;
    double eff = 0;
    if (g == kStims) {
        eff = p.pirate ? e.eff_high : 0;
    } else if (p.pirate && kind_of(g) == GoodKind::Luxury) {
        return 0;
    } else {
        for (int s = 0; s < 3; ++s) {
            if (p.makes[static_cast<std::size_t>(s)] != g) continue;
            const Tier t = p.tiers[static_cast<std::size_t>(s)];
            eff = t == kHigh ? e.eff_high : t == kMedium ? e.eff_medium : e.eff_low;
        }
        if (eff == 0 && kind_of(g) != GoodKind::Luxury) eff = e.eff_floor;
    }
    const int shift = p.shift[g];
    if (shift < 0) eff *= std::pow(c.event.bumper_mult, -shift);
    if (shift > 0) eff *= std::pow(c.event.drought_mult, shift);
    return eff;
}

double worth(const Config& c, const Planet& p, Good g) {
    const double r = reserve(c, p, g);
    const auto& gp = c.goods[g];
    if (r <= 0) return gp.base_price * c.price.min;
    const double stock = std::max(p.stock[g], r * 1e-9);
    return std::max(p.export_worth[g], gp.base_price * wealth(c, p) * std::min(c.price.max, std::pow(r / stock, gp.k)));
}

double full_output(const Config& c, const Planet& p, Good g) {
    return p.population * c.prod.labour_per_capita * c.goods[g].yield * efficiency(c, p, g) * p.productivity;
}

Fill buy(Planet& p, const Config& c, Good g, double max_qty, double budget, double max_unit) {
    Fill f;
    const double r = reserve(c, p, g);
    if (r <= 0) return f;
    const double chunk = c.price.chunk * r;
    while (f.qty < max_qty - 1e-9) {
        const double unit = ask(c, p, g) * (1 + p.tax_rate);
        if (unit > max_unit) break;
        double q = std::min({chunk, max_qty - f.qty, sellable(c, p, g), (budget - f.money) / unit});
        if (q <= 1e-9) break;
        p.stock[g] -= q;
        receive(p, q * unit);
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
    const double chunk = c.price.chunk * r;
    while (f.qty < qty - 1e-9 && can_buy(c, p, g)) {
        const double unit = bid(c, p, g) * (1 - p.tax_rate);
        if (unit < min_unit) break;
        const double q = std::min(chunk, qty - f.qty);
        p.stock[g] += q;
        pay(p, q * unit);  // pays the bid and keeps the tax (ECO-3)
        f.qty += q;
        f.money += q * unit;
    }
    return f;
}

}  // namespace lattice::market
