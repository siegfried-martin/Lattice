#include "economy/economy.hpp"
#include "economy/projects.hpp"

#include <algorithm>
#include <cmath>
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
        // Work the market is running out of room for isn't counted on (ECO-17): in full up to
        // half a glut, none at one.
        earn[at(i)] *= std::clamp(2 * (1 - p.stock[g] / std::max(1e-9, market::glut(c, p, g))), 0.0, 1.0);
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

double money_held(const World& w) {
    double m = w.authority.treasury + w.ledger.in_transit;  // spy pay set aside, gifts on their way
    for (const Planet& p : w.planets) m += p.treasury + p.citizens + p.cash;
    for (const Character& c : w.characters) m += c.wealth;
    for (const Army& a : w.armies) m += a.alive ? a.purse : 0;  // held for a campaign (MIL-2)
    return m;
}

void new_money(World& w) {
    double people = 0;
    for (const Planet& p : w.planets) people += p.population;
    if (people <= 0) return;
    const double held = money_held(w);
    if (w.money_per_head <= 0) w.money_per_head = held / people;
    const double a_head = std::max(0.0, w.money_per_head - held / people) / w.config.econ.money_close_days;
    for (Planet& p : w.planets) p.cash += a_head * p.population;
    w.ledger.money_created += a_head * people;
}

double levy_rate(const Config& c, const Planet& p) {
    if (!c.econ.levy_ceiling) return c.econ.levy;
    double labour = 0;  // the share of all labour that feeds everyone at the worst efficiency (U / X)
    for (Good g : kLifeSupport) {
        const double all = p.population * c.prod.labour_per_capita * c.goods[g].yield * c.prod.eff_floor * p.productivity;
        labour += all > 0 ? market::daily_use(c, p, g) / all : 0;
    }
    return std::clamp(1 - labour, 0.0, c.econ.levy);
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
        fill(p);
    }
    for (Id i = 0; i < static_cast<Id>(w.planets.size()); ++i) settle_labour(w, i);
    for (Planet& p : w.planets) {
        // What a day at base prices brings, so every average means something from the start.
        double out = 0, in = 0, food = 0;
        for (int i = 0; i < kGoodCount; ++i) {
            const auto g = static_cast<Good>(i);
            const double made = market::full_output(c, p, g) * p.labour[at(i)];
            out += made * c.goods[g].base_price;
            if (!market::from_inputs(c, p, g)) continue;
            for (Good k : market::recipe(c, g).in) in += k == kGoodCount ? 0 : made * c.goods[g].input * c.goods[k].base_price;
        }
        for (Good g : kLifeSupport) food += market::daily_use(c, p, g) * c.goods[g].base_price;
        p.value_avg = std::max(0.0, out - in);
        p.levy_avg = levy_rate(c, p) * p.value_avg;
        p.lux_avg = std::max(0.0, p.value_avg - p.levy_avg - food);
        p.spend_avg = food + p.lux_avg;
        p.bought_avg = in + p.spend_avg;
        p.turnover_avg = out;
        p.income_avg = p.net_avg = p.levy_avg;
        p.citizens = c.econ.buffer_days * p.spend_avg;
        p.cash = market::working_cash(c, p);
        p.treasury = c.gen.start_treasury_months * monthly_costs(c, p);
        // Homes start with what that spending keeps up (PRD-20).
        for (Good g : kLuxuries) {
            p.household[at(g - kLuxuries[0])] = p.lux_avg / static_cast<double>(kLuxuries.size()) / c.goods[g].base_price / c.lux.eat_share;
        }
        fill(p);  // the chain's reserves follow labour, and the luxuries' what there is to spend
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
    // Citizens trade at the middle of the price (ECO-17), less what the market gives back.
    const double off = 1 - market::discount(c, p);
    double sold = 0, inputs = 0;  // what they made and what its inputs cost them

    // SYS-2: output = N x labour_per_capita x share x yield x efficiency x P, owned by the
    // people, who sell it to the market (ECO-17).
    // A good made from inputs is limited by them, and uses them up (PRD-13).
    std::array<double, kGoodCount> made{};
    for (int i = 0; i < kGoodCount; ++i) {
        const auto g = static_cast<Good>(i);
        if (p.labour[g] <= 0) continue;
        // No more than the market has room for (ECO-17): the rest goes unmade.
        made[g] = std::min(market::full_output(c, p, g) * p.labour[g], std::max(0.0, market::glut(c, p, g) - p.stock[g]));
        if (market::from_inputs(c, p, g) && made[g] > 0) {
            const double per = c.goods[g].input;
            for (Good in : market::recipe(c, g).in) {
                if (in != kGoodCount) made[g] = std::min(made[g], p.stock[in] / per);
            }
            for (Good in : market::recipe(c, g).in) {
                if (in == kGoodCount) continue;
                const double used = std::min(p.stock[in], made[g] * per);
                inputs += used * market::price(c, p, in) * off;
                p.stock[in] -= used;
                w.ledger.consumed[in] += used;
            }
        }
        const double before = market::price(c, p, g);
        p.stock[g] += made[g];
        sold += made[g] * (before + market::price(c, p, g)) / 2;
        w.ledger.produced[g] += made[g];
    }

    // SYS-1: life support first, out of what they have and what today's goods bring
    // (ECO-17); a short stock or a short purse is the shortfall.
    const double value = sold - inputs;
    std::array<double, kGoodCount> use{};
    double food = 0;
    for (Good g : kLifeSupport) {
        use[g] = std::min(p.stock[g], market::daily_use(c, p, g));  // the waste of size included (PRD-2)
        food += use[g] * market::price(c, p, g) * off;
    }
    const double fed = food > 0 ? std::clamp((p.citizens + value) / food, 0.0, 1.0) : 1;
    food *= fed;
    double shortfall = 0;
    for (Good g : kLifeSupport) {
        use[g] *= fed;
        const double need = market::daily_use(c, p, g);
        if (need > 0) shortfall = std::max(shortfall, 1 - use[g] / need);
        w.ledger.crowd_waste += std::max(0.0, use[g] - n * c.goods[g].consumption);
        p.stock[g] -= use[g];
        w.ledger.consumed[g] += use[g];
        w.ledger.ls_home += std::min(made[g], use[g]);
    }
    p.shortfall = std::clamp(shortfall, 0.0, 1.0);  // FAC-15's need test reads it

    // They settle the net once a day (ECO-17): a market short of cash pays a share of what
    // it owes. The levy comes out of the value they added (ECO-18), never out of food.
    const double paid = value > 0 ? std::min(value, p.cash + food) : std::max(value, -p.citizens);
    const double levy = std::clamp(levy_rate(c, p) * std::max(0.0, paid), 0.0, std::max(0.0, p.citizens + paid - food));
    w.ledger.citizens_unpaid += std::max(0.0, value - paid);
    p.cash = std::max(0.0, p.cash + food - paid);
    p.citizens = std::max(0.0, p.citizens + paid - food - levy);
    market::receive(p, levy);
    w.ledger.levy += levy;

    // Contraband, the cheapest happiness (PRD-6), from their own purse. A lawful population
    // gets it from smugglers (SYS-16), counted as they sell; a pirate planet buys from its
    // own market, as much as its unhappiness wants up to pirate.demand_cap.
    double spent = food + p.contraband_paid;
    p.contraband_paid = 0;
    if (p.pirate && n > 0) {
        const double want = market::contraband_want(c, p);
        const double unit = market::price(c, p, kStims) * off;
        const double q = std::min({want, p.stock[kStims], p.citizens / unit});
        if (q > 0) {
            p.stock[kStims] -= q;
            p.citizens -= q * unit;
            p.cash += q * unit;
            spent += q * unit;
            w.ledger.consumed[kStims] += q;
            p.contraband_today += q;
        }
    }

    // Luxuries (PRD-20): what they have beyond econ.buffer_days of spending goes, a slice at
    // a time, on whichever buys the most happiness: potency over price, less the more of it
    // they hold. ref is the stockpile whose daily use is a full use.
    const double lux_need = c.happy.need * n;
    // What they put up for luxuries on the dock is in the till already.
    const double free = market::spare_money(c, p) + p.prepaid;
    const double to_spend = std::max(0.0, paid - levy - food) + std::max(0.0, free - std::max(0.0, paid - levy - food)) / days;
    double lux = 0;
    if (n > 0 && free > 0) {
        constexpr int kSlices = 16;
        const double ref = lux_need / c.lux.eat_share, slice = free / kSlices;
        std::array<double, kLuxuries.size()> unit{};
        for (std::size_t i = 0; i < unit.size(); ++i) unit[i] = market::price(c, p, kLuxuries[i]) * off;
        for (int k = 0; k < kSlices; ++k) {
            std::size_t best = unit.size();
            double most = 0;
            for (std::size_t i = 0; i < unit.size(); ++i) {
                if (p.stock[kLuxuries[i]] <= 1e-9) continue;
                const double joy = c.goods[kLuxuries[i]].potency / (unit[i] * (1 + p.household[i] / ref));
                if (joy > most) most = joy, best = i;
            }
            if (best == unit.size()) break;  // nothing left to buy
            const Good g = kLuxuries[best];
            const double q = std::min(slice / unit[best], p.stock[g]);
            p.stock[g] -= q;
            p.household[best] += q;
            w.ledger.consumed[g] += q;  // out of the market
            lux += q * unit[best];
            unit[best] = market::price(c, p, g) * off;
        }
    }
    const double owed = std::clamp(lux - p.prepaid, -p.cash, p.citizens);  // the rest, or their change
    p.citizens -= owed;
    p.cash += owed;
    p.prepaid = 0;
    spent += lux;
    p.spend_avg += (spent - p.spend_avg) / days;
    p.lux_avg += (to_spend - p.lux_avg) / days;
    p.bought_avg += ((inputs + food + lux) / off - p.bought_avg) / days;
    p.turnover_avg += (sold + p.paid_today - p.turnover_avg) / days;
    p.paid_today = 0;
    p.value_avg += (value - p.value_avg) / days;
    p.levy_avg += (levy - p.levy_avg) / days;

    // A fixed share of the stockpile is used up a day, more in a festival. Each luxury has
    // its own diminishing curve, so variety pays (PRD-20).
    double joy = 0;
    if (n > 0) {
        const double share = std::min(1.0, c.lux.eat_share * std::pow(c.event.festival_mult, p.festivals));
        for (std::size_t i = 0; i < p.household.size(); ++i) {
            const double eaten = p.household[i] * share;
            p.household[i] -= eaten;
            joy += c.goods[kLuxuries[i]].potency * std::log1p(eaten / lux_need);
        }
    }

    p.joy = joy;
    joy *= 1 + c.project.works * p.levels[static_cast<std::size_t>(Project::Works)];  // public works (PRD-21)

    // Happiness settles toward a target (PRD-4): below neutral with no luxuries, raised
    // by each luxury on a curve of its own (so variety pays) and by contraband, lowered
    // by hunger (PRD-2). No clamp.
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

    // Growth reads the same joy, full at pop.full_lux, less the waste of size,
    // (N / pop.crowding)^2: a crowded planet needs more luxuries to keep growing, and
    // loses people when it can't get them (PRD-2, PRD-20). Any life-support shortfall
    // shrinks the population instead.
    if (shortfall > 1e-9) {
        p.population -= n * c.pop.shrink_rate * std::min(shortfall, 1.0);
    } else if (n > 0) {
        const double crowd = c.pop.crowding > 0 ? std::pow(n / c.pop.crowding, 2) : 0;
        const double net = std::min(1.0, joy / c.pop.full_lux) - crowd;
        const double factor = net > 0 ? p.growth_factor * happiness::growth(c, p.happiness) : 1;
        p.population += n * c.pop.growth_rate * std::max(net, -1.0) * factor;
    }

    // PRD-5: 1 at neutral, toward a ceiling and the poverty floor; contraband on top (PRD-6).
    p.productivity = happiness::productivity(c, p.happiness) * (1 + c.project.industry * p.levels[static_cast<std::size_t>(Project::Industry)]) * std::max(0.0, 1 - c.pop.contraband_penalty * p.contraband_avg);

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
    const double paid = market::spend(p, cost);
    w.ledger.money_sunk += paid;
    w.ledger.planet_costs += paid;
    w.ledger.costs_unpaid += cost - paid;
}

}  // namespace lattice::economy
