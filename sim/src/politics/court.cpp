#include "politics/court.hpp"

#include <algorithm>
#include <cmath>
#include <limits>
#include <string>

#include "chars/missions.hpp"
#include "info/facts.hpp"
#include "politics/budget.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "politics/roles.hpp"
#include "war/raids.hpp"
#include "war/spies.hpp"

namespace lattice::court {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

double courier_cost(const World& w, Id from, Id to) {
    return from == to ? 0 : w.config.mission.courier_pay * w.derived.travel(from, to);
}

Time arrival(const World& w, Id from, Id to) {
    return w.now + static_cast<Time>(w.derived.travel(from, to) * kDay);
}

bool alive(const World& w, Id id) { return id != kNone && w.characters[at(id)].alive; }

}  // namespace

double monthly_net(const World& w, Id planet) {
    return std::max(0.0, w.planets[at(planet)].net_avg) * static_cast<double>(w.config.time.payment_days);
}

double governors_pay(const Config& c, double net) {
    const auto& s = c.share;
    const double all = s.governor + s.steward;
    return net <= 0 || all <= 0 ? 0 : s.governor / all * std::min(all * s.usual * std::pow(net / s.usual, s.curve), s.most * net);
}

double stewards_pay(const Config& c, double net) { return c.share.governor > 0 ? governors_pay(c, net) * c.share.steward / c.share.governor : c.share.steward * std::max(0.0, net); }

double own_income(const World& w, Id id) {
    const Character& c = w.characters[at(id)];
    if (c.governs != kNone) return governors_pay(w.config, monthly_net(w, c.governs));
    if (c.stewards != kNone) return stewards_pay(w.config, monthly_net(w, c.stewards));
    return 0;
}

double held(const World& w, Id id) {
    const Character& c = w.characters[at(id)];
    const Id planet = c.stewards != kNone ? c.stewards : c.governs;
    if (planet == kNone || spymaster(w, planet) != id) return 0;
    return std::max(0.0, w.planets[at(planet)].spy_budget);
}

double spare(const World& w, Id id) {
    return w.characters[at(id)].wealth - w.config.court.reserve_months * own_income(w, id) - held(w, id);
}

std::vector<Id> patrons(const World& w, Id planet) {
    const Planet& p = w.planets[at(planet)];
    std::vector<Id> out;
    if (p.liege != kNone) {
        if (alive(w, w.planets[at(p.liege)].governor)) out.push_back(w.planets[at(p.liege)].governor);
        return out;
    }
    for (Id v : fealty::vassals(w, planet)) {
        if (alive(w, w.planets[at(v)].governor)) out.push_back(w.planets[at(v)].governor);
    }
    return out;
}

std::vector<Id> rivals(const World& w, Id patron_planet, Id self) {
    std::vector<Id> out;
    auto add = [&](Id id) {
        if (id != self && alive(w, id) && std::find(out.begin(), out.end(), id) == out.end()) out.push_back(id);
    };
    const Planet& lp = w.planets[at(patron_planet)];
    add(lp.steward);
    if (lp.governor != kNone) {
        for (Id k : w.characters[at(lp.governor)].contracts) {
            const Contract& ct = w.contracts[at(k)];
            if (ct.alive && ct.kind == ContractKind::Service && ct.employer == lp.governor) add(ct.employee);
        }
    }
    for (Id v : fealty::vassals(w, patron_planet)) add(w.planets[at(v)].steward);
    return out;
}

double gift_worth(const World& w, Id receiver) { return w.config.court.gift_months * own_income(w, receiver); }

bool send_gift(World& w, Id sender, Id from, Id receiver, Id to, Observer* observer) {
    const double worth = gift_worth(w, receiver);
    const double cost = worth + courier_cost(w, from, to);
    if (worth <= 0 || (is_player(w, sender) ? w.characters[at(sender)].wealth : spare(w, sender)) < cost) return false;  // what the player keeps back is up to them
    w.characters[at(sender)].wealth -= cost;
    w.ledger.money_sunk += cost - worth;  // the courier run
    w.ledger.in_transit += worth;
    w.events.push({.time = arrival(w, from, to), .kind = EventKind::GiftArrive, .record = sender, .a = receiver,
                   .b = static_cast<std::int64_t>(std::llround(worth))});
    ++w.ledger.gifts;
    w.ledger.gift_value += worth;
    if (observer) observer->log(w.now, "court.gift", sender, "to " + std::to_string(receiver) + " worth " + std::to_string(worth));
    return true;
}

bool send_rumour(World& w, Id sender, Id from, Id receiver, Id to, Id rival, Observer* observer) {
    const double cost = courier_cost(w, from, to);
    if (spare(w, sender) < cost) return false;
    w.characters[at(sender)].wealth -= cost;
    w.ledger.money_sunk += cost;
    w.events.push({.time = arrival(w, from, to), .kind = EventKind::RumourArrive, .record = sender, .a = receiver, .b = rival});
    ++w.ledger.rumours;
    if (observer) observer->log(w.now, "court.rumour", sender, "to " + std::to_string(receiver) + " about " + std::to_string(rival));
    return true;
}

void gift_arrives(World& w, Id sender, Id receiver, double worth, Observer* observer) {
    w.ledger.in_transit -= worth;
    if (!alive(w, receiver)) {
        w.ledger.money_sunk += worth;  // nobody to take it
        return;
    }
    w.characters[at(receiver)].wealth += worth;
    if (alive(w, sender)) opinion::deed(w, receiver, sender, DeedKind::Gift, observer);
}

void rumour_arrives(World& w, Id sender, Id receiver, Id rival, Observer* observer) {
    if (!alive(w, receiver) || !alive(w, rival)) return;
    if (w.rng[Stream::Missions].chance(w.config.court.trace)) {
        ++w.ledger.rumours_traced;
        if (alive(w, sender)) {
            opinion::deed(w, receiver, sender, DeedKind::Slander, observer);
            opinion::deed(w, rival, sender, DeedKind::Slander, observer);
        }
        if (observer) observer->log(w.now, "court.traced", sender, "by " + std::to_string(receiver) + " about " + std::to_string(rival));
        return;
    }
    opinion::deed(w, receiver, rival, DeedKind::Rumour, observer);
}

void steward_monthly(World& w, Id planet, Observer* observer) {
    const Planet& p = w.planets[at(planet)];
    const Id s = p.steward;
    if (p.pirate || !alive(w, s) || spare(w, s) <= 0) return;
    const Character& me = w.characters[at(s)];
    if (p.liege == kNone) {
        // The root's steward inherits the faction: it courts the vassal that thinks least of it.
        Id least = kNone;
        double low = std::numeric_limits<double>::max();
        for (Id v : fealty::vassals(w, planet)) {
            const Id g = w.planets[at(v)].governor;
            if (!alive(w, g)) continue;
            const double o = opinion::get(w, g, s);
            if (o < low) low = o, least = v;
        }
        if (least != kNone) send_gift(w, s, planet, w.planets[at(least)].governor, least, observer);
        return;
    }
    const Id patron = w.planets[at(p.liege)].governor;
    if (!alive(w, patron)) return;
    Id rival = kNone;
    double best = -std::numeric_limits<double>::max();
    for (Id r : rivals(w, p.liege, s)) {
        const double o = opinion::get(w, patron, r);
        if (o > best) best = o, rival = r;
    }
    if (rival != kNone && best > opinion::get(w, patron, s) && w.rng[Stream::Missions].chance(me.risk) &&
        send_rumour(w, s, planet, patron, p.liege, rival, observer)) {
        return;
    }
    send_gift(w, s, planet, patron, p.liege, observer);
}

Id spymaster(const World& w, Id planet) {
    const Planet& p = w.planets[at(planet)];
    if (alive(w, p.steward)) return p.steward;
    return alive(w, p.governor) && !roles::vacant(w, planet) && !roles::players(w, planet) ? p.governor : kNone;  // not with the player's money
}

void spy_monthly(World& w, Id planet) {
    const Config& c = w.config;
    Planet& p = w.planets[at(planet)];
    p.spy_budget = 0;
    if (!c.spy.enabled || p.pirate) return;
    const Id payer = spymaster(w, planet);
    if (payer == kNone || raids::believed_enemies(w, planet).empty()) return;
    p.spy_budget = c.spy.share * budget::threat(w, planet) * (1 - w.characters[at(payer)].risk / 2) * own_income(w, payer);
}

void post_spy_job(World& w, Id planet, Observer* observer) {
    const Config& c = w.config;
    Planet& p = w.planets[at(planet)];
    if (!c.spy.enabled || p.pirate || p.spy_budget <= 0) return;
    const Id payer = spymaster(w, planet);
    if (payer == kNone) return;
    const std::vector<Id> enemies = raids::believed_enemies(w, planet);
    if (enemies.empty()) return;
    // One job per target: those on its board, and those under way on the payer's secret
    // contracts.
    std::vector<Id> covered;
    for (Id m : p.missions) {
        if (spies::job(w.missions[at(m)])) covered.push_back(w.missions[at(m)].target);
    }
    for (Id k : w.characters[at(payer)].contracts) {
        const Contract& ct = w.contracts[at(k)];
        if (!ct.alive || ct.kind != ContractKind::Spy || ct.employer != payer) continue;
        const Id m = w.characters[at(ct.employee)].mission;
        if (m != kNone && spies::job(w.missions[at(m)])) covered.push_back(w.missions[at(m)].target);
    }
    // The enemy markets it has heard of least recently first, as many as the month's
    // allowance covers.
    const Facts& known = info::planet_facts(w, planet);
    std::vector<std::pair<Time, Id>> targets;
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        if (std::find(enemies.begin(), enemies.end(), fealty::root_of(w, q)) == enemies.end()) continue;
        if (w.derived.travel(planet, q) > c.spy.range_days) continue;
        if (std::find(covered.begin(), covered.end(), q) != covered.end()) continue;
        const PriceFact* f = info::find(known, q);
        targets.emplace_back(f ? f->time : kNever, q);
    }
    std::sort(targets.begin(), targets.end());
    for (const auto& [seen, target] : targets) {
        const bool copy = !fealty::vassals(w, target).empty();
        const double days = w.derived.travel(planet, target) + w.derived.travel(target, planet);
        const double pay = c.spy.pay * days * (copy ? c.spy.copy_mult : 1);
        // Below its nest egg if need be: a threatened planet is watched first.
        if (pay <= 0 || pay > p.spy_budget || pay > w.characters[at(payer)].wealth) continue;
        p.spy_budget -= pay;
        missions::post_spy(w, planet, payer, target, copy, pay, observer);
    }
}

}  // namespace lattice::court
