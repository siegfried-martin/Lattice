// The planet the player governs (CHR-24): the rest of port.hpp's is in port.cpp.
#include "lattice/port.hpp"

#include <algorithm>
#include <cmath>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/ships.hpp"
#include "economy/economy.hpp"
#include "economy/projects.hpp"
#include "politics/authority.hpp"
#include "lattice/market.hpp"
#include "politics/budget.hpp"
#include "politics/civil.hpp"
#include "politics/court.hpp"
#include "politics/fealty.hpp"
#include "politics/roles.hpp"
#include "politics/service.hpp"
#include "war/armadas.hpp"
#include "war/armies.hpp"
#include "war/defences.hpp"
#include "war/diplomacy.hpp"

namespace lattice::port {

namespace {

constexpr std::size_t kInLine = 6;   // projects ordered at once
constexpr std::size_t kShown = 8;    // of those who'd serve

std::size_t at(Id i) { return static_cast<std::size_t>(i); }
std::size_t at(Project p) { return static_cast<std::size_t>(p); }

const Character& me(const World& w, Id player) { return w.characters[at(player)]; }
Id mine(const World& w, Id player) { return !is_player(w, player) ? kNone : me(w, player).governs; }
// The planet, if they're there to govern it.
Id at_home(const World& w, Id player) { return mine(w, player) != kNone && me(w, player).planet == mine(w, player) ? mine(w, player) : kNone; }

double month(const World& w) { return static_cast<double>(w.config.time.payment_days); }

// Days' work done in a day, as it's paid for (PRD-21).
double speed(const World& w, const Planet& p) {
    const auto& c = w.config.project;
    if (p.siege != kNone) return 0;
    const double unit = market::price(w.config, p, kParts);
    const double parts = std::min({(c.max_speed - 1) * c.parts, p.project_budget / month(w) / unit, p.stock[kParts], p.treasury / unit});
    return 1 + std::max(0.0, parts) / c.parts;
}

std::vector<Id> sworn(const World& w, Id player) {
    std::vector<Id> out;
    for (Id k : me(w, player).contracts) {
        const Contract& ct = w.contracts[at(k)];
        if (ct.alive && ct.kind == ContractKind::Service && ct.employer == player) out.push_back(k);
    }
    return out;
}

const char* bound(const World& w, const Contract& ct) {
    const Character& c = w.characters[at(ct.employee)];
    if (ct.loan != kNone) return "Lent to another governor";
    if (c.army != kNone) return "Away with a fleet";
    if (c.battle != kNone) return "In a fight";
    return nullptr;
}

const char* why_not_build(const World& w, Id planet, Project kind) {
    if (w.planets[at(planet)].plan.size() >= kInLine) return "Enough is planned already";
    if (kind == Project::Capability && kind != w.planets[at(planet)].shelved && projects::best_training(w, planet).good == kGoodCount) return "Nothing worth learning just now";
    return nullptr;
}

}  // namespace

Seat seat(const World& w, Id player) {
    Seat s;
    s.planet = mine(w, player);
    if (s.planet == kNone) return s;
    const Planet& p = w.planets[at(s.planet)];
    const Config& c = w.config;
    s.here = at_home(w, player) != kNone;
    s.liege = p.liege, s.root = fealty::root_of(w, s.planet), s.steward = p.steward;
    s.enemies = diplomacy::enemies(w, s.root);
    s.vassals = static_cast<std::int32_t>(fealty::vassals(w, s.planet).size());
    s.people = p.population;

    s.treasury = p.treasury, s.reserve = economy::treasury_reserve(c, p);
    s.dues = p.tribute_paid + p.faction_paid;
    const double net = std::max(0.0, p.net_avg) * month(w);  // after those (FAC-21)
    s.income = net + s.dues;
    for (Id k : sworn(w, player)) {
        if (!armadas::away(w, w.contracts[at(k)].employee)) s.wages += w.contracts[at(k)].pay;
    }
    s.policing = p.policing, s.building = p.project != Project::None ? p.project_budget : 0;
    s.offices = court::governors_pay(c, net) + (p.steward != kNone ? court::stewards_pay(c, net) : 0);
    s.share = court::governors_pay(c, net) * c.player.pay;
    s.levy = p.levy_rate, s.tax = p.tax_rate, s.tribute_rate = p.liege == kNone ? 0 : p.tribute_rate, s.faction_rate = fealty::faction_rate(w, s.planet);

    const civil::Causes x = civil::causes(w, s.planet);
    s.order = p.order, s.heading = x.target;
    if (civil::can_revolt(w, s.planet)) {
        const double week = civil::revolt_chance(c, p.order) * civil::unguarded(c, p, x.power);
        s.danger = 1 - std::pow(1 - week, month(w) / static_cast<double>(c.time.budget_days));
    }
    s.hunger = p.shortfall;

    s.guns = defences::power(w, s.planet), s.fear = armadas::feared(w, s.planet);
    for (Id who : armies::ready(w, s.planet)) s.fleets += ships::fleet(w, w.characters[at(who)]).combat;
    if (p.siege != kNone && w.sieges[at(p.siege)].alive) {
        const Siege& siege = w.sieges[at(p.siege)];
        const Id from = me(w, player).planet != kNone ? me(w, player).planet : me(w, player).last_planet;
        s.besieged = from == kNone || static_cast<double>(w.now - siege.start) >= w.derived.travel(s.planet, from) * kDay;
        if (s.besieged) s.besiegers = armies::power(w, w.armies[at(siege.army)]);
    }
    s.by_hand = p.by_hand || p.steward == kNone;

    s.project = p.project, s.shelved = p.shelved, s.good = p.project_good, s.plan = p.plan;
    if (p.project != Project::None) s.work = p.work, s.needed = projects::needed(c, p, p.project), s.speed = speed(w, p);
    return s;
}

std::vector<Build> builds(const World& w, Id player) {
    std::vector<Build> out;
    const Id planet = mine(w, player);
    if (planet == kNone) return out;
    const Planet& p = w.planets[at(planet)];
    for (int k = 0; k < kProjectCount; ++k) {
        const auto kind = static_cast<Project>(k);
        Build b{.kind = kind, .level = p.levels[at(kind)], .needed = projects::needed(w.config, p, kind), .why = why_not_build(w, planet, kind)};
        b.repair = k < 2 && p.down[at(kind)] > 0;
        if (kind == p.shelved) b.needed -= p.shelved_work, b.good = p.shelved_good;
        else if (kind == Project::Capability) b.good = projects::best_training(w, planet).good;
        out.push_back(b);
    }
    return out;
}

std::vector<Hand> commanders(const World& w, Id player) {
    std::vector<Hand> out;
    const Id planet = mine(w, player);
    if (planet == kNone) return out;
    for (Id k : sworn(w, player)) {
        const Contract& ct = w.contracts[at(k)];
        const Character& c = w.characters[at(ct.employee)];
        out.push_back({.who = ct.employee, .power = ships::fleet(w, c).combat, .pay = ct.pay, .home = c.planet == planet && c.army == kNone,
                       .lent = ct.loan != kNone, .missed = ct.missed, .why = bound(w, ct)});
    }
    std::stable_sort(out.begin(), out.end(), [](const Hand& a, const Hand& b) { return a.power > b.power; });
    return out;
}

std::vector<Hand> recruits(const World& w, Id player) {
    std::vector<Hand> out;
    if (at_home(w, player) == kNone) return out;
    for (const budget::Recruit& r : budget::recruits(w, mine(w, player))) {
        if (out.size() >= kShown) break;
        out.push_back({.who = r.who, .power = r.power, .pay = r.pay, .bonus = r.bonus, .home = w.characters[at(r.who)].planet == mine(w, player), .why = r.why});
    }
    return out;
}

bool set_taxes(World& w, Id player, double levy, double tax) {
    if (at_home(w, player) == kNone) return false;
    const auto& e = w.config.econ;
    Planet& p = w.planets[at(mine(w, player))];
    p.levy_rate = std::clamp(levy, e.levy_min, e.levy_max);
    p.tax_rate = std::clamp(tax, 0.0, e.tax_max);
    return true;
}

bool leave_hiring(World& w, Id player, bool to_steward) {
    if (at_home(w, player) == kNone) return false;
    w.planets[at(mine(w, player))].by_hand = !to_steward;
    return true;
}

bool hire(World& w, Id player, Id who, Observer* observer) { return at_home(w, player) != kNone && budget::hire(w, mine(w, player), who, observer); }

bool dismiss(World& w, Id player, Id who, Observer* observer) {
    if (at_home(w, player) == kNone) return false;
    for (Id k : sworn(w, player)) {
        const Contract& ct = w.contracts[at(k)];
        if (ct.employee != who || bound(w, ct) != nullptr) continue;
        contracts::end(w, k);
        ++w.ledger.fires;
        chars::wake(w, who, w.now);
        if (observer) observer->log(w.now, "commander.released", who, "by " + std::to_string(mine(w, player)));
        return true;
    }
    return false;
}

bool plan(World& w, Id player, Project project, Observer* observer) {
    const Id planet = at_home(w, player);
    if (planet == kNone || project >= Project::None || why_not_build(w, planet, project) != nullptr) return false;
    w.planets[at(planet)].plan.push_back(project);
    projects::choose(w, planet, observer);
    return true;
}

bool unplan(World& w, Id player, std::size_t place) {
    const Id planet = at_home(w, player);
    if (planet == kNone || place >= w.planets[at(planet)].plan.size()) return false;
    std::vector<Project>& line = w.planets[at(planet)].plan;
    line.erase(line.begin() + static_cast<std::ptrdiff_t>(place));
    return true;
}

bool put_aside(World& w, Id player, Observer* observer) {
    const Id planet = at_home(w, player);
    if (planet == kNone) return false;
    Planet& p = w.planets[at(planet)];
    // Only one can wait with the work that's in it, unless that's the one that goes ahead.
    if (p.project == Project::None || p.plan.empty() || (p.shelved != Project::None && p.shelved != p.plan.front())) return false;
    const Project next = p.plan.front(), waits = p.project;
    p.plan.erase(p.plan.begin());
    const Project was = p.shelved;
    const Good good = p.shelved_good;
    const double work = p.shelved_work;
    projects::put_aside(w, planet);
    if (was == next && was != Project::None) {
        p.project = was, p.project_good = good, p.work = work;
    } else {
        p.plan.insert(p.plan.begin(), next);
        projects::choose(w, planet, observer);
    }
    p.plan.push_back(waits);  // it's taken up again after the rest
    return true;
}

bool step_down(World& w, Id player, Observer* observer) {
    if (at_home(w, player) == kNone) return false;
    roles::step_down(w, mine(w, player), observer);
    return true;
}

bool sought(const World& w, Id player) { return is_player(w, player) && kept(w, player).seeks_seat; }

void seek(World& w, Id player, bool yes) {
    if (is_player(w, player)) kept_mut(w, player).seeks_seat = yes && mine(w, player) == kNone;
}

Standing standing(const World& w, Id player) {
    const Id k = service::contract(w, player);
    if (k == kNone) return {};
    const Id lord = w.contracts[at(k)].employer, planet = w.characters[at(lord)].governs;
    if (planet == kNone) return {};
    const auto fit = [&](Id who) { return roles::fitness(w, roles::Post::Governor, lord, who, planet); };
    Standing s{.place = 1, .of = 1};
    if (authority::home(w, planet)) s.why = "The CTA gives its planets to none but its own";
    const double own = fit(player);
    for (Id j : w.characters[at(lord)].contracts) {
        const Contract& ct = w.contracts[at(j)];
        if (!ct.alive || ct.kind != ContractKind::Service || ct.employer != lord || is_player(w, ct.employee)) continue;
        ++s.of;
        s.place += fit(ct.employee) > own;
    }
    return s;
}

Fall fallen(const World& w, Id player) { return kept(w, player).fall; }

}  // namespace lattice::port
