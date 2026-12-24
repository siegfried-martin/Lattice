#include "politics/civil.hpp"

#include <algorithm>
#include <cmath>
#include <string>

#include "lattice/happiness.hpp"
#include "pirates/pirates.hpp"
#include "chars/ships.hpp"
#include "politics/fealty.hpp"
#include "war/armies.hpp"
#include "war/defences.hpp"
#include "war/diplomacy.hpp"

namespace lattice::civil {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// A planet of a faction at war with its own within dip.border_days.
bool enemy_near(const World& w, Id planet) {
    const std::vector<Id> enemies = diplomacy::enemies(w, fealty::root_of(w, planet));
    if (enemies.empty()) return false;
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        if (w.derived.travel(planet, q) > w.config.dip.border_days) continue;
        if (std::find(enemies.begin(), enemies.end(), fealty::root_of(w, q)) != enemies.end()) return true;
    }
    return false;
}

// What civil.defence_levels of each defence would fire at full health.
double usual_defence(const Config& c) {
    const auto& d = c.defence;
    return c.civil.defence_levels * d.per_level * (d.station_health * d.station_fire + d.planet_health * d.planet_fire);
}

}  // namespace

double fleet_order(const Config& c, double power) { return power > 0 ? c.civil.fleet * power / (power + c.civil.fleet_half) : 0; }

double output(const Config& c, const Planet& p, double order) {
    const double industry = 1 + c.project.industry * p.levels[static_cast<std::size_t>(Project::Industry)];
    return std::max(c.civil.floor, happiness::productivity(c, p.happiness) * industry * order);
}

double growth(const Config& c, double order) {
    return std::clamp((order - c.civil.grow_none) / (c.civil.grow_full - c.civil.grow_none), 0.0, 1.0);
}

Causes causes(const World& w, Id planet) {
    const auto& o = w.config.civil;
    const Planet& p = w.planets[at(planet)];
    Causes x;
    x.contraband = -o.contraband * p.contraband_avg;
    if (const double n = w.config.pop.crowding; n > 0) x.crowding = -o.crowd * std::log2(1 + p.population / n * (p.population / n));
    const double guns = defences::power(w, planet), usual = usual_defence(w.config);
    x.defence = o.defence * (guns + usual > 0 ? 2 * guns / (guns + usual) - 1 : 0);
    for (Id c : armies::holders(w, planet)) x.power += ships::fleet(w, w.characters[at(c)]).combat;
    x.fleet = fleet_order(w.config, x.power);
    x.works = w.config.project.constabulary * p.levels[static_cast<std::size_t>(Project::Constabulary)];
    if (!p.pirate) {  // a haven has no faction to belong to, and the pirates about are its own
        const double risk = std::max(0.0, w.risk[at(p.sector)].risk);
        x.risk = -o.risk * risk / (risk + 1);
        if (enemy_near(w, planet)) x.enemies = -o.enemies;
        const Id root = fealty::root_of(w, planet), leader = w.planets[at(root)].governor;
        if (leader != kNone && w.characters[at(leader)].culture == p.region) x.culture = o.culture;
        x.size = -o.size * std::max(0.0, static_cast<double>(fealty::faction_planets(w, root).size()) - o.size_free);
    }
    x.sum = o.base + x.risk + x.contraband + x.enemies + x.size + x.crowding + x.defence + x.fleet + x.culture + x.works;
    x.target = std::clamp(x.sum, 0.0, 1.0);
    return x;
}

void day(World& w, Id planet) {
    Planet& p = w.planets[at(planet)];
    p.order += (causes(w, planet).target - p.order) / w.config.civil.settle_days;
}

double revolt_chance(const Config& c, double order) {
    const double below = c.civil.revolt_below;
    if (below <= 0 || order >= below) return 0;
    const double x = (below - order) / below;
    return std::min(1.0, c.civil.revolt * x * x);
}

double unguarded(const Config& c, const Planet& p, double power) {
    const double needed = c.civil.garrison * p.population / 1000;
    return needed > 0 ? std::clamp(1 - power / needed, 0.0, 1.0) : 1;
}

double guard_worth(const World& w, Id planet, double there, double power) {
    const Config& c = w.config;
    const Planet& p = w.planets[at(planet)];
    const double weeks = static_cast<double>(c.time.payment_days) / static_cast<double>(c.time.budget_days);
    const double stopped = c.civil.garrison > 0 ? unguarded(c, p, there) - unguarded(c, p, there + power) : 0;
    return worth(w, planet, fleet_order(c, there + power) - fleet_order(c, there)) +
           weeks * revolt_chance(c, p.order) * stopped * diplomacy::planet_income(w, planet) * c.value.invade_months;
}

double worth(const World& w, Id planet, double more) {
    const Config& c = w.config;
    const Planet& p = w.planets[at(planet)];
    const double sum = causes(w, planet).sum;
    const double gain = std::clamp(sum + more, 0.0, 1.0) - std::clamp(sum, 0.0, 1.0);
    if (gain <= 0) return 0;
    const auto days = static_cast<double>(c.time.payment_days);
    const double made = days * c.econ.levy * std::max(0.0, p.value_avg) * (output(c, p, p.order + gain) / output(c, p, p.order) - 1);
    const double kept = days / static_cast<double>(c.time.budget_days) * (revolt_chance(c, p.order) - revolt_chance(c, p.order + gain));
    return made + kept * diplomacy::planet_income(w, planet) * c.value.invade_months;
}

void check_revolt(World& w, Id planet, Observer* observer) {
    const Planet& p = w.planets[at(planet)];
    if (p.pirate || p.governor == kNone || w.now < w.config.gen.warmup_days * kDay) return;
    double chance = revolt_chance(w.config, p.order);
    if (chance <= 0) return;
    const Causes x = causes(w, planet);
    chance *= unguarded(w.config, p, x.power);
    if (chance <= 0) return;
    const bool pirate = fealty::vassals(w, planet).empty() && pirates::pirate_country(w, planet);
    if (!pirate && p.liege == kNone) return;
    if (w.rng[Stream::Events].uniform01() >= chance) return;
    ++w.ledger.revolts;
    if (observer) {
        const auto s = [](double v) { return std::to_string(v); };
        observer->log(w.now, "planet.revolted", planet,
                      (pirate ? "to piracy" : "to independence") + std::string(" order ") + s(p.order) + " target " + s(x.target) +
                          " risk " + s(x.risk) + " contraband " + s(x.contraband) + " enemies " + s(x.enemies) + " size " + s(x.size) +
                          " crowding " + s(x.crowding) + " defence " + s(x.defence) + " fleet " + s(x.fleet) + " power " + s(x.power) + " culture " + s(x.culture) + " captured_days " +
                          (p.captured_at == kNever ? "-1" : std::to_string((w.now - p.captured_at) / kDay)));
    }
    if (pirate) {
        pirates::flip(w, planet, observer);
    } else {
        pirates::secede(w, planet, observer);
    }
}

}  // namespace lattice::civil
