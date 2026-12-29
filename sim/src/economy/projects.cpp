#include "economy/projects.hpp"

#include <algorithm>
#include <cmath>
#include <string>

#include "economy/economy.hpp"
#include "info/facts.hpp"
#include "lattice/happiness.hpp"
#include "lattice/market.hpp"
#include "politics/budget.hpp"
#include "politics/civil.hpp"
#include "politics/fealty.hpp"
#include "politics/roles.hpp"
#include "trade/merchants.hpp"
#include "war/defences.hpp"
#include "war/raids.hpp"

namespace lattice::projects {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }
std::size_t at(Project p) { return static_cast<std::size_t>(p); }

bool defence(Project p) { return p == Project::Stations || p == Project::Planetary; }

constexpr const char* kNames[] = {"stations", "planetary", "industry", "works", "capability", "house", "constabulary"};

// Whether the next work on this puts back a level that a siege destroyed.
bool repairing(const Planet& p, Project project) { return defence(project) && p.down[at(project)] > 0; }

// What the levy brings a month.
double levy_month(const World& w, const Planet& p) {
    return static_cast<double>(w.config.time.payment_days) * p.levy_rate * std::max(0.0, p.value_avg);
}

void complete(World& w, Id id, Observer* observer) {
    const Config& c = w.config;
    Planet& p = w.planets[at(id)];
    const Project done = p.project;
    if (repairing(p, done)) {  // a level that a siege destroyed stands again (MIL-10)
        --p.down[at(done)];
        (done == Project::Stations ? p.stations : p.defence) += defences::level_health(c, at(done));
        ++w.ledger.projects_done;
        if (observer) observer->log(w.now, "project.done", id, std::string(kNames[at(done)]) + " repaired, " + std::to_string(p.down[at(done)]) + " still down");
        p.project = Project::None;
        p.work = 0;
        return;
    }
    ++p.levels[at(done)];
    if (done == Project::Capability && p.project_good != kGoodCount) {
        const double e = std::max(market::efficiency(c, p, p.project_good), c.prod.eff_floor);
        p.trained[p.project_good] += std::max(0.0, trained(c, e) - e);
    }
    ++w.ledger.projects_done;
    if (observer) {
        observer->log(w.now, "project.done", id,
                      std::string(kNames[at(done)]) + " level " + std::to_string(p.levels[at(done)]) +
                          (p.project_good != kGoodCount ? " " + std::string(good_name(p.project_good)) : ""));
    }
    p.project = Project::None;
    p.project_good = kGoodCount;
    p.work = 0;
}

}  // namespace

double trained(const Config& c, double e) {
    const double top = c.project.train_max;
    return e >= top ? e : e + c.project.train * std::min(1.0, (top - e) / (top - c.prod.eff_floor));
}

double needed(const Config& c, const Planet& p, Project project) {
    const std::int32_t has = p.levels[at(project)];
    if (repairing(p, project)) return c.project.repair;
    if (defence(project)) return c.project.defence_first + c.project.defence_step * has;
    return c.project.first_days * std::pow(c.project.step, has) * std::max(0.25, p.population / 1000);
}

Training best_training(const World& w, Id id) {
    const Config& c = w.config;
    const Planet& p = w.planets[at(id)];
    const Facts& known = info::planet_facts(w, id);
    Training best;
    const double hands = p.population * c.prod.labour_per_capita * p.productivity;
    if (hands <= 0) return best;
    const double now = std::max(0.0, p.value_avg) / hands;  // what its labour earns today
    for (int i = 0; i < kLawfulGoodCount; ++i) {
        const auto g = static_cast<Good>(i);
        if (market::recipe(c, g).empty() || market::mined(c, g)) continue;  // never raw extraction
        const bool makes = market::from_inputs(c, p, g);
        const double e = makes ? std::max(market::efficiency(c, p, g), c.prod.eff_floor) : c.prod.eff_floor;
        const double after = trained(c, e);
        if (after - e < 0.01) continue;
        // Every input has to be known cheap nearby: a surplus someone is sitting on.
        double inputs = 0;
        bool abundant = true;
        for (Good in : market::recipe(c, g).in) {
            if (in == kGoodCount) continue;
            double cheapest = market::reserve(c, p, in) > 0 ? market::price(c, p, in) : c.goods[in].base_price * c.price.max;
            for (const PriceFact& f : known.prices) {
                if (f.planet == id || info::knows_pirate(known, f.planet) || f.stock[in] <= 0) continue;
                if (f.price[in] < cheapest && w.derived.travel(id, f.planet) <= c.project.abundant_days) cheapest = f.price[in];
            }
            if (cheapest > c.project.abundant_price * c.goods[in].base_price) abundant = false;
            inputs += c.goods[g].input * cheapest;
        }
        if (!abundant) continue;
        double sum = 0, n = 0;
        for (const PriceFact& f : known.prices) {
            if (f.planet == id || info::knows_pirate(known, f.planet) || ((f.refuses >> i) & 1u)) continue;
            sum += f.price[i], n += 1;
        }
        if (n <= 0) continue;
        const double margin = (sum / n - inputs) * c.goods[g].yield;
        const double gain = makes ? margin * (after - e) * std::max(p.labour[g], c.project.train_labour / 2)
                                  : (margin * after - now) * c.project.train_labour;
        const double worth = gain * hands * p.levy_rate * static_cast<double>(c.time.payment_days);
        if (worth > best.worth) best = {g, worth};
    }
    return best;
}

double worth(const World& w, Id id, Project project) {
    const Config& c = w.config;
    const Planet& p = w.planets[at(id)];
    const double levy = levy_month(w, p);
    switch (project) {
        case Project::Stations:
        case Project::Planetary:
            // As the budget reckons a commander of the same power (SYS-5), more for the cautious.
            return budget::danger(w, id) * budget::hoard(w, id) * c.value.defence * budget::means(w, id) * c.defence.per_level /
                   c.value.power_ref * 2 * (1 - roles::governor_risk(w, id));
        case Project::Industry:
            return levy * c.project.industry / (1 + c.project.industry * p.levels[at(Project::Industry)]);
        case Project::Works: {
            // Happier people make more, and there are more of them in two years' time.
            const double more = p.joy * c.project.works;
            const double made = happiness::productivity(c, p.happiness + c.happy.lux * more) / happiness::productivity(c, p.happiness) - 1;
            const double grown = (happiness::growth(c, p.happiness + c.happy.lux * more) - happiness::growth(c, p.happiness)) * c.pop.growth_rate * 720;
            return levy * (made + grown);
        }
        case Project::Capability: return best_training(w, id).worth;
        case Project::House: {
            const merchant::Charter trip = merchant::best_charter(w, id, {});
            const double month = trip.target == kNone ? 0 : trip.profit / std::max(1.0, trip.days) * static_cast<double>(c.time.payment_days);
            return month * std::pow(0.5, p.levels[at(Project::House)]);  // the next ship gets the next best trip
        }
        case Project::Constabulary: return civil::worth(w, id, c.project.constabulary);  // PRD-22
        case Project::None: break;
    }
    return 0;
}

void begin(World& w, Id id, Project pick, Observer* observer) {
    Planet& p = w.planets[at(id)];
    p.project = pick;
    p.project_good = pick == Project::Capability ? best_training(w, id).good : kGoodCount;
    p.work = 0;
    if (pick == p.shelved) {  // it takes up again what it put aside for repairs
        p.project_good = p.shelved_good, p.work = p.shelved_work;
        p.shelved = Project::None, p.shelved_good = kGoodCount, p.shelved_work = 0;
    }
    if (observer) observer->log(w.now, "project.started", id, kNames[at(pick)]);
}

void put_aside(World& w, Id id) {
    Planet& p = w.planets[at(id)];
    p.shelved = p.project, p.shelved_good = p.project_good, p.shelved_work = p.work;
    p.project = Project::None;
    p.project_good = kGoodCount;
    p.work = 0;
}

void choose(World& w, Id id, Observer* observer) {
    Planet& p = w.planets[at(id)];
    if (p.project != Project::None || p.governor == kNone) return;
    Project pick = Project::None;
    // The player's own orders first, but for what a siege has knocked down (CHR-24). With nobody to leave it to, nothing else.
    if (roles::players(w, id) && p.down[0] <= 0 && p.down[1] <= 0) {
        while (!p.plan.empty() && pick == Project::None) {
            pick = p.plan.front();
            p.plan.erase(p.plan.begin());
            if (pick == Project::Capability && pick != p.shelved && best_training(w, id).good == kGoodCount) pick = Project::None;  // nothing left to learn
        }
        if (pick != Project::None) begin(w, id, pick, observer);
        if (pick != Project::None || p.steward == kNone) return;
    }
    double best = 0;
    for (int k = 0; k < kProjectCount; ++k) {
        const auto project = static_cast<Project>(k);
        if (p.pirate && !defence(project)) continue;  // a haven builds only defences (MIL-25)
        const double ratio = worth(w, id, project) / std::max(1.0, needed(w.config, p, project) - (project == p.shelved ? p.shelved_work : 0));
        if (ratio > best) best = ratio, pick = project;
    }
    if (pick != Project::None) begin(w, id, pick, observer);
}

void after_siege(World& w, Id id, Observer* observer) {
    Planet& p = w.planets[at(id)];
    if ((p.down[0] <= 0 && p.down[1] <= 0) || p.governor == kNone) return;
    if (p.project != Project::None && !defence(p.project)) put_aside(w, id);
    choose(w, id, observer);
}

void fund(World& w, Id id, double spare) {
    const Config& c = w.config;
    Planet& p = w.planets[at(id)];
    p.project_budget = 0;
    if (p.project == Project::None) return;
    if (p.treasury <= economy::monthly_costs(c, p)) return;
    const double surplus = std::max(0.0, p.treasury - economy::treasury_reserve(c, p)) / std::max(1.0, c.project.drawdown_months);
    p.project_budget = c.project.share * std::max(0.0, spare) + surplus;
}

void day(World& w, Id id, Observer* observer) {
    const Config& c = w.config;
    Planet& p = w.planets[at(id)];
    if (p.project == Project::None || p.siege != kNone) return;
    const double rate = p.pirate ? c.project.pirate_rate : 1;
    p.work += rate;
    if (p.project_budget > 0) {
        // The money buys parts at home, so it goes back to its own people.
        const double unit = market::price(c, p, kParts);
        const double want = std::min((c.project.max_speed - 1) * rate * c.project.parts,
                                     p.project_budget / static_cast<double>(c.time.payment_days) / unit);
        const double used = std::min({want, p.stock[kParts], p.treasury / unit});
        const double paid = market::spend(p, used * unit);
        p.citizens += paid;
        p.stock[kParts] -= used;
        p.parts_today += want;
        w.ledger.consumed[kParts] += used;
        w.ledger.projects_spend += paid;
        if (defence(p.project)) p.month_military += paid;
        p.work += used / c.project.parts;
    }
    if (p.work >= needed(c, p, p.project)) complete(w, id, observer);
}

void seed(World& w) {
    const auto& c = w.config.project;
    for (Id id = 0; id < static_cast<Id>(w.planets.size()); ++id) {
        Planet& p = w.planets[at(id)];
        const auto below = static_cast<std::int64_t>(fealty::vassals(w, id).size());
        std::int64_t level = std::min(std::max(c.start, c.start_lord_max), c.start + c.start_vassal * below);
        if (p.liege == kNone && below > 0) level = c.start_capital;
        p.levels[at(Project::Stations)] = p.levels[at(Project::Planetary)] = static_cast<std::int32_t>(level);
        p.stations = defences::full_stations(w, id);
        p.defence = defences::full_planet(w, id);
    }
}

void captured(World& w, Id id) {
    Planet& p = w.planets[at(id)];
    const std::int32_t had = p.levels[at(Project::Capability)];
    for (int k = 0; k < kProjectCount; ++k) {
        std::int32_t& level = p.levels[at(static_cast<Project>(k))];
        // Its defences, half: the attackers come in from one side (MIL-12). A last level stays.
        const bool walls = static_cast<Project>(k) == Project::Planetary || static_cast<Project>(k) == Project::Stations;
        // Its new holder has a first level free, whatever was there.
        level = walls ? std::max(1, static_cast<std::int32_t>(std::ceil(w.config.capture.levels_kept * level))) : std::max(0, level - 1);
    }
    if (had > 0) {
        for (double& t : p.trained) t *= static_cast<double>(had - 1) / had;  // a level of what it learnt, across the goods
    }
    p.project = Project::None;
    p.project_good = kGoodCount;
    p.work = p.project_budget = 0;
    p.shelved = Project::None, p.shelved_good = kGoodCount, p.shelved_work = 0;
    p.down = {};
}

}  // namespace lattice::projects
