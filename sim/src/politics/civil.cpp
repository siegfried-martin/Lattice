#include "politics/civil.hpp"

#include <algorithm>
#include <cmath>
#include <string>
#include <utility>
#include <vector>

#include "lattice/happiness.hpp"
#include "pirates/pirates.hpp"
#include "chars/ships.hpp"
#include "politics/authority.hpp"
#include "politics/fealty.hpp"
#include "politics/roles.hpp"
#include "info/facts.hpp"
#include "war/armadas.hpp"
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
    for (const Player& pl : w.players) {  // a player, guarding it (MSN-17)
        const Id with = armadas::serving(w, pl.character);
        if (with == kNone) continue;
        const Army& a = w.armies[static_cast<std::size_t>(with)];
        if (a.guard ? a.target == planet : a.planet == planet && a.action == ArmyAction::Garrison) x.power += armadas::hired(w, pl.character, a);
    }
    x.fleet = fleet_order(w.config, x.power);
    x.levy = -o.levy * (p.levy_rate - w.config.econ.levy);
    x.works = w.config.project.constabulary * p.levels[static_cast<std::size_t>(Project::Constabulary)];
    if (!p.pirate) {  // a haven has no faction to belong to, and the pirates about are its own
        const double risk = std::max(0.0, w.risk[at(p.sector)].risk);
        x.risk = -o.risk * risk / (risk + 1);
        if (enemy_near(w, planet)) x.enemies = -o.enemies;
        const Id root = fealty::root_of(w, planet), leader = w.planets[at(root)].governor;
        if (leader != kNone && w.characters[at(leader)].culture == p.region) x.culture = o.culture;
        x.size = -o.size * std::max(0.0, static_cast<double>(fealty::faction_planets(w, root).size()) - o.size_free);
    }
    x.sum = o.base + x.risk + x.contraband + x.enemies + x.size + x.crowding + x.defence + x.fleet + x.culture + x.works + x.levy;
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
    const double made = days * p.levy_rate * std::max(0.0, p.value_avg) * (output(c, p, p.order + gain) / output(c, p, p.order) - 1);
    const double kept = days / static_cast<double>(c.time.budget_days) * (revolt_chance(c, p.order) - revolt_chance(c, p.order + gain));
    return made + kept * diplomacy::planet_income(w, planet) * c.value.invade_months;
}

bool can_revolt(const World& w, Id planet) {
    const Planet& p = w.planets[at(planet)];
    if (p.pirate || p.governor == kNone || authority::home(w, planet)) return false;  // FAC-13: the core stays the Authority's
    return p.liege != kNone || (fealty::vassals(w, planet).empty() && pirates::pirate_country(w, planet));
}

double guard_short(const World& w, Id planet) {
    const Config& c = w.config;
    const Planet& p = w.planets[at(planet)];
    if (p.siege != kNone || revolt_chance(c, p.order) <= 0 || !can_revolt(w, planet)) return 0;
    const auto combat = [&](Id id) { return ships::fleet(w, w.characters[at(id)]).combat; };
    double there = 0;
    // Its own people, at home or on their way back.
    const Character& gov = w.characters[at(p.governor)];
    if (gov.alive && gov.army == kNone && !roles::players(w, planet)) there += combat(p.governor);  // the player's seldom at home
    for (Id k : gov.contracts) {
        const Contract& ct = w.contracts[at(k)];
        if (is_player(w, ct.employee)) continue;  // seldom there: they come when they're called (CHR-22)
        if (ct.alive && ct.kind == ContractKind::Service && ct.employer == p.governor && w.characters[at(ct.employee)].army == kNone) there += combat(ct.employee);
    }
    for (const Army& a : w.armies) {
        if (!a.alive || !a.guard || a.target != planet || a.action == ArmyAction::Retreat) continue;
        there += armies::power(w, a);
        for (Id m : a.called) there += combat(m);
        there += armadas::signed_on(w, a);
    }
    return std::max(0.0, c.civil.garrison * p.population / 1000 - there);
}

double steadies(const World& w, Id post, Id id, double days) {
    const Planet& p = w.planets[at(post)];
    const double chance = revolt_chance(w.config, p.order);
    if (chance <= 0 || !can_revolt(w, post)) return 0;
    double there = 0;
    const double own = ships::fleet(w, w.characters[at(id)]).combat;
    for (Id o : armies::ready(w, post)) {
        if (o != id) there += ships::fleet(w, w.characters[at(o)]).combat;
    }
    const auto weeks = std::max(1.0, days / static_cast<double>(w.config.time.budget_days));
    const auto risk = [&](double power) { return 1 - std::pow(1 - chance * unguarded(w.config, p, power), weeks); };
    return risk(there) - risk(there + own);
}

bool tied(const World& w, Id id) {
    const Id home = w.characters[at(id)].governs;
    return home != kNone && !w.planets[at(home)].pirate && steadies(w, home, id, 0) > 0;
}

double guard_days(const World& w, Id planet) {
    const auto& o = w.config.civil;
    const Planet& p = w.planets[at(planet)];
    const Causes x = causes(w, planet);
    const double held = fleet_order(w.config, std::max(x.power, o.garrison * p.population / 1000));
    const double to = std::clamp(x.sum - x.fleet + held, 0.0, 1.0);
    if (to <= o.revolt_below + 1e-6) return o.guard_max;
    return std::clamp(o.settle_days * std::log(std::max(1.0, (to - p.order) / (to - o.revolt_below))), o.guard_min, o.guard_max);
}

void call_guard(World& w, Id planet, Observer* observer) {
    if (w.config.civil.guard_max <= 0 || w.now < w.config.gen.warmup_days * kDay) return;
    if (guard_short(w, planet) < w.config.scout.min_combat) return;
    const Id liege = w.planets[at(planet)].liege;
    if (liege == kNone) {
        armadas::post_guard(w, planet, observer);
        return;
    }
    const Time trip = std::max<Time>(1, static_cast<Time>(w.derived.travel(planet, liege) * kDay));
    w.events.push({.time = w.now + trip, .kind = EventKind::GuardCall, .record = planet, .a = liege});
}

void asked(World& w, Id planet, Id liege, Observer* observer) {
    const Config& c = w.config;
    if (w.planets[at(planet)].liege != liege) return;  // it swore elsewhere meanwhile
    double need = guard_short(w, planet);
    if (need < c.scout.min_combat) return;
    // It sends nobody while it needs them at home: under siege, near revolt, or with an army coming.
    const Planet& l = w.planets[at(liege)];
    bool spare = l.siege == kNone && revolt_chance(c, l.order) <= 0;
    for (const Sighting& s : info::planet_facts(w, liege).sightings) {
        if (s.target == liege && s.time >= w.now - c.scout.threat_days * kDay) spare = false;
    }
    if (spare) {
        // The smallest fleet that's enough alone, its governor's own as good as another; or else the
        // strongest until there's enough.
        std::vector<std::pair<double, Id>> home;
        for (Id id : armies::marchers(w, armies::ready(w, liege, true), liege, planet)) home.emplace_back(ships::fleet(w, w.characters[at(id)]).combat, id);
        std::sort(home.begin(), home.end());
        std::vector<Id> going;
        const auto enough = std::find_if(home.begin(), home.end(), [&](const auto& f) { return f.first >= need; });
        if (enough != home.end()) {
            going.push_back(enough->second);
        } else {
            for (auto f = home.rbegin(); f != home.rend(); ++f) going.push_back(f->second);
        }
        if (!going.empty()) armies::send_guard(w, liege, planet, going, guard_days(w, planet), observer);
        need = guard_short(w, planet);
    }
    if (need >= c.scout.min_combat) armadas::post_guard(w, planet, observer);
}

void check_revolt(World& w, Id planet, Observer* observer) {
    const Planet& p = w.planets[at(planet)];
    if (w.now < w.config.gen.warmup_days * kDay || !can_revolt(w, planet)) return;
    double chance = revolt_chance(w.config, p.order);
    if (chance <= 0) return;
    const Causes x = causes(w, planet);
    chance *= unguarded(w.config, p, x.power);
    if (chance <= 0) return;
    const bool pirate = fealty::vassals(w, planet).empty() && pirates::pirate_country(w, planet);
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
    if (roles::players(w, planet)) {  // they throw the player out, and go with someone of their own (CHR-24)
        player_of(w, w.planets[at(planet)].governor)->fall = {planet, Fall::Revolt, w.now};
        roles::replace(w, planet, kNone, observer);
    }
    if (pirate) {
        pirates::flip(w, planet, observer);
    } else {
        pirates::secede(w, planet, observer);
    }
}

}  // namespace lattice::civil
