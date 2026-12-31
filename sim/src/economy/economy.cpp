#include "economy/economy.hpp"
#include "economy/projects.hpp"

#include <algorithm>
#include <cmath>
#include <vector>

#include "info/facts.hpp"
#include "lattice/happiness.hpp"
#include "politics/civil.hpp"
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
    const double idle = c.prod.idle_earn * market::level(c, p);  // leisure is priced like all else (PRD-10)
    double best = idle;
    for (int i = 0; i < kGoodCount; ++i) {
        const auto g = static_cast<Good>(i);
        const double eff = market::efficiency(c, p, g);
        if (eff <= 0) continue;
        earn[at(i)] = std::max(0.0, market::worth(c, p, g) - market::input_cost(c, p, g)) * c.goods[g].yield * eff;
        // A luxury mined here is made nowhere else, so its makers hold their price and make less as
        // it piles up (PRD-19).
        if (market::mined(c, g)) {
            const double full = c.price.mined_days * market::full_output(c, p, g);
            earn[at(i)] *= full > 0 ? std::clamp(2 - p.stock[at(i)] / full, 0.0, 1.0) : 0;
        }
        best = std::max(best, earn[at(i)]);
    }
    if (best <= 0) return target;
    double sum = idle > 0 ? std::pow(idle / best, c.prod.labour_sharpness) : 0;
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

double money_held(const World& w) {
    double m = w.authority.treasury + w.ledger.in_transit;  // spy pay set aside, gifts on their way
    for (const Planet& p : w.planets) m += p.treasury + p.faction_treasury + p.citizens;
    for (const Character& c : w.characters) m += c.wealth;
    return m;
}

void new_money(World& w) {
    double people = 0;
    for (const Planet& p : w.planets) people += p.population;
    if (people <= 0) return;
    const double held = money_held(w);
    if (w.money_per_head <= 0) w.money_per_head = held / people;
    const double a_head = std::max(0.0, w.money_per_head - held / people) / w.config.econ.money_close_days;
    for (Planet& p : w.planets) p.citizens += a_head * p.population;
    w.ledger.money_created += a_head * people;
}

double monthly_costs(const Config& c, const Planet& p) {
    const double cost = c.econ.op_per_capita * p.population;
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
    auto fill = [&](Planet& p) {
        for (int g = 0; g < kGoodCount; ++g) p.stock[at(g)] = market::reserve(c, p, static_cast<Good>(g));
    };
    for (Planet& p : w.planets) {
        p.tax_rate = c.econ.tax;
        p.levy_rate = c.econ.levy;
        p.citizens = market::money_at_base(c, p);
        fill(p);
    }
    for (Id i = 0; i < static_cast<Id>(w.planets.size()); ++i) settle_labour(w, i);
    for (Planet& p : w.planets) {
        // Money that puts prices at base (PRD-10), and what a day at them brings.
        p.citizens = market::money_at_base(c, p);
        double value = 0, food = 0;
        for (int i = 0; i < kGoodCount; ++i) {
            const auto g = static_cast<Good>(i);
            const double made = market::full_output(c, p, g) * p.labour[at(i)];
            value += made * (c.goods[g].base_price - market::input_cost(c, p, g));
        }
        for (Good g : kLifeSupport) food += market::daily_use(c, p, g) * c.goods[g].base_price;
        p.value_avg = std::max(0.0, value);
        p.levy_avg = c.econ.levy * std::max(0.0, value - food);
        p.income_avg = p.net_avg = p.levy_avg;
        p.treasury = c.gen.start_treasury * p.population;
        fill(p);  // the chain's reserves follow labour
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

void planet_day(World& w, Id id, Observer* observer) {
    const Config& c = w.config;
    Planet& p = w.planets[at(id)];
    const double n = p.population;
    const double days = static_cast<double>(c.time.payment_days);
    double sold = 0, inputs = 0;  // what they made at the day's prices, and what its inputs were worth

    // SYS-2: output = N x labour_per_capita x share x yield x efficiency x P, owned by the
    // people: it goes into their stock, and no money changes hands (ECO-17).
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
                inputs += used * market::price(c, p, in);
                p.stock[in] -= used;
                w.ledger.consumed[in] += used;
            }
        }
        const double before = market::price(c, p, g);
        p.stock[g] += made[g];
        sold += made[g] * (before + market::price(c, p, g)) / 2;
        w.ledger.produced[g] += made[g];
    }

    // SYS-1: life support first, from the stock; a short stock is the shortfall.
    const double value = sold - inputs;
    double food = 0, shortfall = 0;
    for (Good g : kLifeSupport) {
        const double need = market::daily_use(c, p, g);
        const double use = std::min(p.stock[g], need);
        food += use * market::price(c, p, g);
        if (need > 0) shortfall = std::max(shortfall, 1 - use / need);
        p.stock[g] -= use;
        w.ledger.consumed[g] += use;
        w.ledger.ls_home += std::min(made[g], use);
    }
    p.shortfall = std::clamp(shortfall, 0.0, 1.0);  // FAC-15's need test reads it

    // The production tax (ECO-18): a share of what they made beyond the life support they
    // used, as far as their money goes. It needs no sale.
    const double levy = std::min(p.levy_rate * std::max(0.0, value - food), p.citizens);
    p.citizens -= levy;
    market::receive(p, levy);
    w.ledger.levy += levy;
    p.value_avg += (value - p.value_avg) / days;
    p.levy_avg += (levy - p.levy_avg) / days;

    // Contraband, the cheapest happiness (PRD-6): as much as its unhappiness wants, up to
    // pirate.demand_cap, of what a pirate planet makes or a lawful one's people have bought from
    // smugglers and put by (SYS-16).
    // The less they have put by, the more sparingly they use it.
    if (n > 0 && p.stock[kStims] > 0) {
        const double q = std::min(market::contraband_want(c, p), p.stock[kStims] / (p.pirate ? 1 : c.pirate.stash_days));
        p.stock[kStims] -= q;
        w.ledger.consumed[kStims] += q;
        p.contraband_today += q;
    }

    const double lux_need = c.happy.need * n;
    // A fixed share of the stockpile is used up a day, more in a festival, the better of it
    // first. Each luxury has its own diminishing curve, so variety pays (PRD-20).
    double joy = 0;
    if (n > 0) {
        const double share = std::min(1.0, c.lux.eat_share * std::pow(c.event.festival_mult, p.festivals));
        double held = 0, wanted = 0;
        for (Good g : kLuxuries) {
            const double kept = market::kept(c, p, g);
            held += kept, wanted += kept * std::pow(c.goods[g].potency, c.lux.prefer);
        }
        for (Good g : kLuxuries) {
            const double pull = wanted > 0 ? std::pow(c.goods[g].potency, c.lux.prefer) * held / wanted : 1;
            const double eaten = market::kept(c, p, g) * std::min(1.0, share * pull);
            p.stock[g] -= eaten;
            w.ledger.consumed[g] += eaten;
            joy += c.goods[g].potency * std::log1p(eaten / lux_need);
        }
    }

    p.joy = joy;
    joy *= 1 + c.project.works * p.levels[static_cast<std::size_t>(Project::Works)];  // public works (PRD-21)

    // Happiness settles toward a target (PRD-4): below neutral with no luxuries, raised
    // by each luxury on a curve of its own (so variety pays) and by contraband, lowered
    // by hunger. No clamp.
    if (n > 0) {
        double target = c.happy.base - c.happy.hunger * std::min(shortfall, 1.0);
        target += c.happy.lux * joy;
        const double contraband = p.contraband_today;
        p.contraband_today = 0;
        target += c.happy.contraband * std::log1p(contraband / lux_need);
        p.happiness += (target - p.happiness) / c.happy.settle_days;
        p.contraband_avg += (contraband / n - p.contraband_avg) / static_cast<double>(c.pop.contraband_window);
        // A habit builds and fades over pirate.habit_days (PRD-6).
        const double full_use = n * c.goods[kStims].consumption;
        p.habit += ((full_use > 0 ? std::min(1.0, contraband / full_use) : 0) - p.habit) / c.pirate.habit_days;
    }

    // Growth follows happiness (PRD-2), and stops as crowding brings its order down, so a
    // planet settles at the size it can govern. Unhappy people don't vanish;
    // they leave by ship (MSN-16). Any life-support shortfall shrinks the population.
    if (shortfall > 1e-9) {
        p.population -= n * c.pop.shrink_rate * std::min(shortfall, 1.0);
    } else if (n > 0) {
        p.population += n * c.pop.growth_rate * happiness::growth(c, p.happiness) * civil::growth(c, p.order) * p.growth_factor;
    }

    // PRD-5: 1 at neutral, toward a ceiling and the poverty floor; times its order (PRD-22), and
    // never so low that it can't feed itself.
    civil::day(w, id);
    p.productivity = civil::output(c, p, p.order);

    // Damage to its defences is repaired first (MIL-25), then the project goes on (PRD-21),
    // both with parts from its own market.
    defences::day(w, id);
    projects::day(w, id, observer);
    p.parts_use += (p.parts_today - p.parts_use) / static_cast<double>(c.time.payment_days);
    p.parts_today = 0;
    p.fuel_use += (p.fuel_today - p.fuel_use) / static_cast<double>(c.time.payment_days);  // ECO-11
    p.fuel_today = 0;

    if (const Id node = w.gates.empty() ? kNone : gates::held_by(w, id); node != kNone) gates::regen(w, node);

    fealty::settle_taxes(w, id);  // before the averages, so they count only what it keeps (FAC-6)
    // The income averages: gross for the credit limit (SYS-3), net for the budget (SYS-5).
    p.income_avg += (p.income_today - p.income_avg) / static_cast<double>(c.time.payment_days);
    p.income_today = 0;
    p.net_avg += (p.net_today - p.net_avg) / static_cast<double>(c.time.payment_days);
    p.net_today = 0;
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
            if (n > 0) p.export_worth[g] = (market::mined(c, g) ? std::max(c.price.mined_share, c.price.export_share) : c.price.export_share) * sum / n;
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
    const double paid = market::spend(p, cost);
    w.ledger.money_sunk += paid;
    w.ledger.planet_costs += paid;
    w.ledger.costs_unpaid += cost - paid;
}

}  // namespace lattice::economy
