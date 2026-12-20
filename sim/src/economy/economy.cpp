#include "economy/economy.hpp"

#include <algorithm>
#include <cmath>
#include <limits>
#include <vector>

#include "info/facts.hpp"
#include "lattice/happiness.hpp"
#include "lattice/market.hpp"
#include "politics/fealty.hpp"
#include "war/defences.hpp"
#include "war/gates.hpp"

namespace lattice::economy {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// Where labour heads (PRD-9): each good the planet can make draws labour in proportion to
// (what a worker earns on it)^prod.labour_sharpness, a worker's output at what the
// planet's stock says it's worth (market::worth), less what its inputs cost at the
// planet's own prices (PRD-13), and idleness draws it as though it earned prod.idle_earn. Workers differ, so
// labour spreads over what pays, most to what pays most, and none is spent on a good
// worth less than leisure. The shares returned sum to the labour that works.
std::array<double, kGoodCount> labour_target(const Config& c, const Planet& p) {
    std::array<double, kGoodCount> earn{}, target{};
    double best = c.prod.idle_earn;
    for (int i = 0; i < kGoodCount; ++i) {
        const auto g = static_cast<Good>(i);
        const double eff = market::efficiency(c, p, g);
        if (eff <= 0) continue;
        earn[at(i)] = std::max(0.0, market::worth(c, p, g) - market::input_cost(c, p, g)) * c.goods[g].yield * eff;
        best = std::max(best, earn[at(i)]);
    }
    if (best <= 0) return target;
    double sum = c.prod.idle_earn > 0 ? std::pow(c.prod.idle_earn / best, c.prod.labour_sharpness) : 0;
    for (int i = 0; i < kGoodCount; ++i) {
        if (earn[at(i)] <= 0) continue;
        target[at(i)] = std::pow(earn[at(i)] / best, c.prod.labour_sharpness);
        sum += target[at(i)];
    }
    for (double& t : target) t /= sum;
    return target;
}

// No planet starves for want of its own labour (PRD-2, PRD-9): a life-support good whose
// stock is under prod.floor_days of use gets at once the labour that makes a day's use,
// from the idle first and then from the other goods in proportion.
void cover_life_support(const Config& c, Planet& p) {
    std::array<bool, kGoodCount> short_of{};
    double covered = 0;
    bool raised = false;
    for (Good g : kLifeSupport) {
        const double use = market::daily_use(c, p, g);
        if (use <= 0 || p.stock[g] >= c.prod.floor_days * use) continue;
        short_of[g] = true;
        const double full = market::full_output(c, p, g);
        const double share = full > 0 ? std::min(1.0, use / full) : 1.0;
        if (share > p.labour[g]) p.labour[g] = share, raised = true;
        covered += p.labour[g];
    }
    if (!raised) return;
    double rest = 0;
    for (int i = 0; i < kGoodCount; ++i) rest += short_of[at(i)] ? 0 : p.labour[at(i)];
    if (covered + rest <= 1) return;  // the idle were enough
    // More than all labour is asked for: the short goods share it, and the rest go unmade.
    const double keep = covered > 1 ? 1 / covered : 1;
    const double left = std::max(0.0, 1 - covered);
    for (int i = 0; i < kGoodCount; ++i) {
        if (short_of[at(i)]) p.labour[at(i)] *= keep;
        else p.labour[at(i)] = rest > 0 ? p.labour[at(i)] * left / rest : 0;
    }
}

}  // namespace

void settle_labour(World& w, Id id) {
    Planet& p = w.planets[at(id)];
    p.labour = labour_target(w.config, p);
    cover_life_support(w.config, p);
}

double grant(const Config& c, const Planet& p) { return c.econ.grant + c.econ.grant_per_capita * p.population; }

double monthly_costs(const Config& c, const Planet& p) {
    const double cost = c.econ.op_base + c.econ.op_per_capita * p.population;
    return p.pirate ? cost * c.pirate.cost_mult : cost;  // a low cost base (ECO-14)
}

double treasury_reserve(const Config& c, const Planet& p) {
    return c.budget.reserve_months * std::max(1.0, p.net_avg * static_cast<double>(c.time.payment_days));
}

double savings_target(const Config& c, const Planet& p) {
    return c.budget.savings_months * std::max(1.0, p.net_avg * static_cast<double>(c.time.payment_days));
}

void init_state(World& w) {
    const Config& c = w.config;
    for (Planet& p : w.planets) {
        for (int g = 0; g < kGoodCount; ++g) p.stock[at(g)] = market::reserve(c, p, static_cast<Good>(g));
        p.tax_rate = c.econ.tax;
        p.treasury = c.gen.start_treasury_months * monthly_costs(c, p);
        // The grant is the income a planet can count on, so the credit limit means
        // something from the first day (ECO-1).
        p.income_avg = grant(c, p);
        p.net_avg = p.income_avg;
    }
    for (Id i = 0; i < static_cast<Id>(w.planets.size()); ++i) settle_labour(w, i);
    // The chain's reserves follow labour (SYS-3), so they're filled once it's settled.
    for (Planet& p : w.planets) {
        for (int g = 0; g < kGoodCount; ++g) {
            const GoodKind k = kind_of(static_cast<Good>(g));
            if (k == GoodKind::Raw || k == GoodKind::Component || k == GoodKind::Fuel) p.stock[at(g)] = market::reserve(c, p, static_cast<Good>(g));
        }
    }
}

void schedule(World& w) {
    const auto n = static_cast<std::int64_t>(w.planets.size());
    const Time labour = w.config.time.labour_days * kDay, payment = w.config.time.payment_days * kDay;
    for (std::int64_t i = 0; i < n; ++i) {
        w.events.push({.time = stagger(kDay, i, n), .phase = Phase::Cadence, .kind = EventKind::PlanetDay, .record = i, .period = kDay});
        w.events.push({.time = labour + stagger(labour, i, n), .phase = Phase::Cadence, .kind = EventKind::PlanetLabour, .record = i, .period = labour});
        w.events.push({.time = stagger(payment, i, n), .phase = Phase::Cadence, .kind = EventKind::PlanetPayment, .record = i, .period = payment});
    }
}

void planet_day(World& w, Id id) {
    const Config& c = w.config;
    Planet& p = w.planets[at(id)];
    const double n = p.population;

    // SYS-2: output = N x labour_per_capita x share x yield x efficiency x P, owned by the
    // planet. Labour makes the goods; the treasury pays nothing (PRD-7, production round).
    // A good made from inputs is limited by them, and uses them up (PRD-13).
    std::array<double, kGoodCount> made{};
    for (int i = 0; i < kGoodCount; ++i) {
        const auto g = static_cast<Good>(i);
        if (p.labour[g] <= 0) continue;
        made[g] = market::full_output(c, p, g) * p.labour[g];
        if (market::from_inputs(c, p, g) && made[g] > 0) {
            const double per = c.goods[g].input;
            for (Good in : market::recipe(c, g).in) {
                if (in != kGoodCount) made[g] = std::min(made[g], p.stock[in] / per);
            }
            for (Good in : market::recipe(c, g).in) {
                if (in == kGoodCount) continue;
                const double used = std::min(p.stock[in], made[g] * per);
                p.stock[in] -= used;
                w.ledger.consumed[in] += used;
            }
        }
        p.stock[g] += made[g];
        w.ledger.produced[g] += made[g];
    }

    // ECO-1: new money is a grant, a flat part and a part per head (money round).
    const double granted = grant(c, p);
    market::receive(p, granted);
    w.ledger.money_created += granted;

    // SYS-1: the population eats from the state's stock and pays nothing (ECO-2). Life
    // support first; a short stock is the shortfall.
    std::array<double, kGoodCount> use{};
    double shortfall = 0;
    for (Good g : kLifeSupport) {
        const double need = market::daily_use(c, p, g);  // the waste of size included (PRD-2)
        w.ledger.crowd_waste += std::min(p.stock[g], need) - std::min(p.stock[g], n * c.goods[g].consumption);
        use[g] = std::min(p.stock[g], need);
        if (need > 0) shortfall = std::max(shortfall, 1 - use[g] / need);
    }
    p.shortfall = std::clamp(shortfall, 0.0, 1.0);  // FAC-15's need test reads it

    // Contraband, the cheapest happiness (PRD-6). A lawful population gets it from
    // smugglers (SYS-16), counted as they sell; a pirate planet eats its own stock, as much
    // as its unhappiness wants up to pirate.demand_cap.
    if (p.pirate && n > 0) {
        const double want = std::min(n * c.goods[kStims].consumption * happiness::craving(c, p.happiness), c.pirate.demand_cap * n);
        const double q = std::min(want, p.stock[kStims]);
        if (q > 0) {
            p.stock[kStims] -= q;
            w.ledger.consumed[kStims] += q;
            p.contraband_today += q;
        }
    }

    // Luxuries (PRD-4): each one's use scales with how full its stock is against its
    // reserve, and falls as the population gets happier.
    const double lux_need = c.happy.need * n;
    const double appetite = std::pow(c.event.festival_mult, p.festivals) / (1 + c.happy.sated * std::max(0.0, p.happiness));
    for (Good g : kLuxuries) {
        const double r = market::stock_target(c, p, g);  // what it eats follows its need, not its trading reserve
        const double fill = r > 0 ? std::clamp(p.stock[g] / r, 0.0, c.lux.max_fill) : 0;
        use[g] = std::min(p.stock[g], lux_need * fill * appetite);
    }

    for (Good g : kLifeSupport) {
        p.stock[g] -= use[g];
        w.ledger.consumed[g] += use[g];
        w.ledger.ls_home += std::min(made[g], use[g]);
    }
    for (Good g : kLuxuries) p.stock[g] -= use[g], w.ledger.consumed[g] += use[g];
    // The kinds of luxury it ate, averaged (PRD-2, wealth round).
    if (n > 0) {
        double kinds = 0;
        for (Good g : kLuxuries) kinds += use[g] >= c.pop.variety_min * lux_need ? 1 : 0;
        p.variety += (kinds - p.variety) / static_cast<double>(c.time.payment_days);
    }

    // Happiness settles toward a target (PRD-4): below neutral with no luxuries, raised
    // by each luxury on a curve of its own (so variety pays) and by contraband, lowered
    // by hunger (PRD-2). No clamp.
    if (n > 0) {
        double target = c.happy.base - c.happy.hunger * std::min(shortfall, 1.0);
        for (Good g : kLuxuries) target += c.happy.lux * std::log1p(use[g] / lux_need);
        const double contraband = p.contraband_today;
        p.contraband_today = 0;
        target += c.happy.contraband * std::log1p(contraband / lux_need);
        p.happiness += (target - p.happiness) / c.happy.settle_days;
        p.contraband_avg += (contraband / n - p.contraband_avg) / static_cast<double>(c.pop.contraband_window);
    }

    // Growth follows the luxuries eaten, full at pop.full_lux full uses, less the waste of
    // size, (N / pop.crowding)^2: a crowded planet needs more luxuries to keep growing, and
    // loses people when it can't get them (PRD-2, production round). Any life-support
    // shortfall shrinks the population instead. Life support keeps a population; luxuries
    // grow it.
    if (shortfall > 1e-9) {
        p.population -= n * c.pop.shrink_rate * std::min(shortfall, 1.0);
    } else if (n > 0) {
        double eaten = 0;
        // No one luxury counts for more than pop.lux_good_max full uses: variety pays (PRD-2).
        const double most = c.pop.lux_good_max > 0 ? c.pop.lux_good_max : std::numeric_limits<double>::max();
        // A potent luxury counts for more (amber round).
        for (Good g : kLuxuries) eaten += std::min(use[g] / lux_need, most) * c.goods[g].potency;
        // And more kinds than pop.variety_ref grow it faster, fewer slower (wealth round).
        const double variety = std::max(0.0, 1 + c.pop.variety_bonus * (p.variety - c.pop.variety_ref));
        const double crowd = c.pop.crowding > 0 ? std::pow(n / c.pop.crowding, 2) : 0;
        const double net = std::min(1.0, eaten / c.pop.full_lux) * variety - crowd;
        const double factor = net > 0 ? p.growth_factor * happiness::growth(c, p.happiness) : 1;
        p.population += n * c.pop.growth_rate * std::max(net, -1.0) * factor;
    }

    // PRD-5: 1 at neutral, toward a ceiling and the poverty floor; contraband on top (PRD-6).
    p.productivity = happiness::productivity(c, p.happiness) * std::max(0.0, 1 - c.pop.contraband_penalty * p.contraband_avg);

    // Security runs on parts (MIL-5, money round): the month's spending buys them at the
    // planet's own price, drawn a day at a time from its stock, so dear parts buy less
    // defence and fewer are asked for. What the stock can't supply goes unbought. armed is
    // the defence a unit of spending keeps up, against parts at their base price.
    const double days = static_cast<double>(c.time.payment_days);
    const double need = p.security / (market::price(c, p, kParts) * days);
    double supplied = 0;  // the share of today's parts it got, which is what rebuilds its defences
    if (need > 0) {
        const double used = std::min(need, p.stock[kParts]);
        supplied = used / need;
        p.stock[kParts] -= used;
        w.ledger.consumed[kParts] += used;
        p.parts_today += need;
        p.armed += (used * c.goods[kParts].base_price * days / p.security - p.armed) / days;
    }
    p.parts_use += (p.parts_today - p.parts_use) / static_cast<double>(c.time.payment_days);
    p.parts_today = 0;
    p.fuel_use += (p.fuel_today - p.fuel_use) / static_cast<double>(c.time.payment_days);  // ECO-11
    p.fuel_today = 0;

    // Static defences (MIL-5, siege round) are rebuilt with the day's security parts,
    // unless besieged; above what spending keeps up, they fall into disrepair.
    defences::day(w, id, supplied);
    if (const Id node = w.gates.empty() ? kNone : gates::held_by(w, id); node != kNone) gates::regen(w, node);

    fealty::settle_taxes(w, id);  // before the averages, so they count only what it keeps (FAC-6)
    // The income averages: gross for the credit limit (SYS-3), net for the budget (SYS-5).
    p.income_avg += (p.income_today - p.income_avg) / static_cast<double>(c.time.payment_days);
    p.income_today = 0;
    p.net_avg += (p.net_today - p.net_avg) / static_cast<double>(c.time.payment_days);
    p.net_today = 0;
    p.deficit_days = p.treasury < 0 ? p.deficit_days + 1 : 0;
}

void planet_labour(World& w, Id id) {
    const Config& c = w.config;
    Planet& p = w.planets[at(id)];
    // PRD-9: labour moves prod.labour_shift of the way to where it would head, so it
    // follows prices slowly; a short life-support good is covered at once.
    // PRD-10 (wealth round): what it believes a good it makes is worth, from the prices
    // it knows at other markets, steers its labour and the least it sells for.
    p.export_worth = {};
    if (c.price.export_share > 0) {
        for (int i = 0; i < kGoodCount; ++i) {
            const auto g = static_cast<Good>(i);
            if (market::specialty(c, p, g) <= 0) continue;  // one of its own goods (PRD-16)
            if (p.pirate && kind_of(g) == GoodKind::Luxury) continue;
            double sum = 0, n = 0;
            for (const PriceFact& f : info::planet_facts(w, id).prices) {
                if (f.planet == id) continue;
                sum += f.price[at(g)];
                n += 1;
            }
            if (n > 0) p.export_worth[g] = c.price.export_share * sum / n;
        }
    }
    const auto target = labour_target(c, p);
    for (int i = 0; i < kGoodCount; ++i) p.labour[at(i)] += c.prod.labour_shift * (target[at(i)] - p.labour[at(i)]);
    cover_life_support(c, p);
    retool(c, p);
}

void retool(const Config& c, Planet& p) {
    // PRD-16: a refiner's or manufacturer's skill drifts toward the split of its labour
    // across the goods of its tier, a fixed budget, none above prod.eff_high. A good it
    // keeps making gets better and one it neglects decays; one it has no skill in can
    // still be made at the floor, which is how it starts on a good that has turned dear.
    if (p.role == Role::Extractor || c.prod.retool_rate <= 0) return;
    std::vector<Good> free;
    double budget = 0, worked = 0;
    for (int i = 0; i < kGoodCount; ++i) {
        const auto g = static_cast<Good>(i);
        if (!market::retooled(c, p, g)) continue;
        free.push_back(g);
        budget += p.skill[g];
        worked += p.labour[g];
    }
    if (budget <= 0 || worked <= 1e-9) return;  // nothing to learn from: it keeps what it has
    const double cap = c.prod.eff_high - c.prod.eff_floor;
    std::array<double, kGoodCount> target{};
    // Water-filling: shares by labour, and a good over the cap is held there and the
    // rest shared again.
    for (bool capped = true; capped && !free.empty();) {
        capped = false;
        double labour = 0;
        for (Good g : free) labour += p.labour[g];
        if (labour <= 1e-12) {
            double held = 0;  // none worked: the rest keep their shares of what's left
            for (Good g : free) held += p.skill[g];
            for (Good g : free) target[g] = held > 0 ? budget * p.skill[g] / held : budget / static_cast<double>(free.size());
            break;
        }
        for (Good g : free) target[g] = budget * p.labour[g] / labour;
        for (std::size_t k = 0; k < free.size();) {
            if (target[free[k]] > cap) {
                target[free[k]] = cap;
                budget -= cap;
                free.erase(free.begin() + static_cast<std::ptrdiff_t>(k));
                capped = true;
            } else {
                ++k;
            }
        }
    }
    for (int i = 0; i < kGoodCount; ++i) {
        const auto g = static_cast<Good>(i);
        if (market::retooled(c, p, g)) p.skill[g] += c.prod.retool_rate * (target[g] - p.skill[g]);
    }
}

void planet_payment(World& w, Id id) {
    Planet& p = w.planets[at(id)];
    const double cost = monthly_costs(w.config, p);
    p.treasury -= cost;
    w.ledger.money_sunk += cost;
    w.ledger.planet_costs += cost;
}

}  // namespace lattice::economy
