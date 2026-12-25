#include "lattice/port.hpp"

#include <algorithm>
#include <cmath>
#include <limits>

#include "chars/characters.hpp"
#include "chars/missions.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "info/facts.hpp"
#include "lattice/market.hpp"
#include "pirates/pirates.hpp"
#include "politics/fealty.hpp"
#include "trade/board.hpp"
#include "trade/merchants.hpp"
#include "war/combat.hpp"
#include "war/encounters.hpp"
#include "war/risk.hpp"

namespace lattice::port {

namespace {

constexpr double kSweepRange = 0.3;     // how near the middle of a sector the player has to come to have swept it
constexpr double kAreaRange = 1.5;      // how far off people still make a place busy, in sector widths
constexpr std::size_t kLoadsShown = 8;  // of the Authority's, on the board

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

Character& me(World& w) { return w.characters[at(w.player)]; }
const Character& me(const World& w) { return w.characters[at(w.player)]; }

// The player, landed somewhere.
bool here(const World& w) { return w.player != kNone && me(w).planet != kNone; }

const Mission* current(const World& w) {
    if (w.player == kNone || me(w).mission == kNone) return nullptr;
    const Mission& m = w.missions[at(me(w).mission)];
    return m.state == MissionState::Taken ? &m : nullptr;
}

bool sweep(const Mission& m) { return missions::border_scout(m); }
bool patrol(const Mission& m) { return m.kind == MissionKind::Security; }
bool hunt(const Mission& m) { return m.kind == MissionKind::Hunt; }
// Paid where it ends, by whoever is there: no way back to make.
bool one_way(const Mission& m) {
    return m.kind == MissionKind::Passenger || m.kind == MissionKind::Order || m.kind == MissionKind::Supply || m.kind == MissionKind::Haul;
}

double need(const World& w, const Mission& m) {
    if (hunt(m)) return static_cast<double>(m.kills);
    if (patrol(m)) return missions::work_days(w, m);
    if (sweep(m)) return m.sector2 != kNone ? 2 : 1;
    return 0;
}

bool ready(const World& w, const Mission& m) { return m.progress >= need(w, m) - 1e-6; }

// What the game can act out so far. The rest means fighting beside or against fleets of the
// simulation's, or spying, and comes with stage 4.
bool playable(const Mission& m) {
    if (m.alarm || m.quarry != kNone) return false;
    switch (m.kind) {
        case MissionKind::Courier:
        case MissionKind::Scout:
        case MissionKind::Security:
        case MissionKind::Passenger:
        case MissionKind::Order:
        case MissionKind::Supply:
        case MissionKind::Haul:
        case MissionKind::Hunt:
        case MissionKind::Charter: return true;
        default: return false;
    }
}

Job describe(const World& w, Id id, const Mission& m) {
    Job j{.id = id, .kind = m.kind, .at = m.at, .to = m.target, .good = m.good, .qty = m.qty, .unit = m.unit};
    j.sector = m.sector, j.sector2 = m.sector2;
    if (patrol(m)) j.sector = w.planets[at(m.target)].sector;
    j.pay = m.state == MissionState::Open ? missions::pay_now(w, m) : m.pay;
    j.days = missions::trip_days(w, m);
    j.mine = missions::own_days(w, w.player, m), j.allowed = missions::time_allowed(w, m), j.rush = missions::rushed(w, m);
    j.need = need(w, m), j.done = std::min(m.progress, j.need);
    j.power = hunt(m) ? m.power : 0;
    j.named = m.named, j.authority = m.authority, j.alone = one_way(m);
    j.deadline = m.deadline;
    j.outbound = j.need > 0 ? !ready(w, m) : m.outbound;
    return j;
}

void clear_hold(Character& c) { c.cargo_qty = 0, c.cargo_cost = 0, c.cargo_good = kGoodCount; }

}  // namespace

// ---- The market ----

double hold(const World& w) { return w.player == kNone ? 0 : ships::fleet(w, me(w)).cargo; }

double room(const World& w) {
    if (w.player == kNone) return 0;
    double used = me(w).cargo_qty;
    const Mission* m = current(w);
    if (m && m->kind == MissionKind::Passenger) used += m->qty / w.config.migrate.per_ton;
    return std::max(0.0, hold(w) - used);
}

bool sealed(const World& w) {
    const Mission* m = current(w);
    return m && (m->kind == MissionKind::Haul || m->kind == MissionKind::Supply || m->kind == MissionKind::Charter);
}

std::vector<Listing> market(const World& w) {
    std::vector<Listing> out;
    if (!here(w)) return out;
    const Character& c = me(w);
    const Planet& p = w.planets[at(c.planet)];
    Facts known;
    known.prices = c.facts.prices;
    if (!p.pirate && w.config.board.enabled) info::merge_markets(known, w.authority.stores[at(c.planet)]);
    struct Far {
        const PriceFact* fact;
        double days, keep;  // the trip, and what's left of a price after the spread and tax
    };
    std::vector<Far> far;
    for (const PriceFact& f : known.prices) {
        if (f.planet == c.planet || w.planets[at(f.planet)].pirate) continue;
        const double days = move::trip_days(w, c, c.planet, f.planet);
        if (days < 1e6) far.push_back({&f, days, 1 - w.config.price.spread / 2});
    }
    const double dock = w.config.merchant.dock_hours / 24;
    for (int i = 0; i < kLawfulGoodCount; ++i) {
        const auto g = static_cast<Good>(i);
        const double tax = market::tax(w.config, p, g);
        Listing l{.good = g, .buy = market::ask(w.config, p, g) * (1 + tax), .stock = market::sellable(w.config, p, g)};
        const bool wanted = kind_of(g) == GoodKind::Luxury || market::reserve(w.config, p, g) > 0;
        l.sell = wanted && p.citizens > 0 ? market::bid(w.config, p, g) * (1 - tax) : 0;
        const bool aboard = c.cargo_qty > 0 && c.cargo_good == g;
        double best = 0;
        for (const Far& f : far) {
            if ((f.fact->refuses >> i) & 1u) continue;
            const double price = f.fact->price[at(i)] * f.keep * (1 - w.planets[at(f.fact->planet)].tax_rate);
            const double score = (aboard ? price : price - l.buy) / (f.days + dock);
            if (score <= best) continue;
            best = score;
            l.best = f.fact->planet, l.best_price = price, l.best_days = f.days;
            l.best_age = static_cast<double>(w.now - f.fact->time) / kDay;
        }
        out.push_back(l);
    }
    return out;
}

Deal quote_buy(const World& w, Good g, double qty, double max_unit) {
    if (!here(w) || sealed(w) || g >= kLawfulGoodCount || (me(w).cargo_qty > 0 && me(w).cargo_good != g)) return {};
    const market::Fill f = market::quote_buy(w.planets[at(me(w).planet)], w.config, g, std::min(qty, room(w)), std::max(0.0, me(w).wealth), max_unit);
    return {f.qty, f.money};
}

Deal buy(World& w, Good g, double qty, double max_unit) {
    if (!here(w) || sealed(w) || g >= kLawfulGoodCount) return {};
    const double had = me(w).wealth;
    const double got = merchant::buy(w, w.player, g, std::min(qty, room(w)), max_unit);
    return {got, had - me(w).wealth};
}

Deal sell(World& w, double qty) {
    if (!here(w) || sealed(w)) return {};
    const double had = me(w).wealth;
    const double gone = merchant::sell(w, w.player, qty);
    return {gone, me(w).wealth - had};
}

// ---- The shipyard ----

std::vector<Offer> yard(const World& w) {
    std::vector<Offer> out;
    if (!here(w) || me(w).ships.empty()) return out;
    const Character& c = me(w);
    const Planet& p = w.planets[at(c.planet)];
    const double back = trade_in_value(w), used = hold(w) - room(w);
    for (int cls = 0; cls < kShipClassCount; ++cls) {
        for (int tier = 1; tier <= kTierCount; ++tier) {
            for (const bool drive : {true, false}) {
                Offer o{.variant = ships::variant(w.map, p.region, static_cast<ShipClass>(cls), tier, drive)};
                o.cost = chars::hull_cost(w, w.player, o.variant);
                if (p.siege != kNone) o.why = "Under siege: nothing for sale";
                else if (o.variant == c.ships[0]) o.why = "The one you have";
                else if (w.map.variants[at(o.variant)].cargo < used - 1e-6) o.why = "Your cargo won't fit";
                else if (c.wealth + back < o.cost) o.why = "Too dear";
                out.push_back(o);
            }
        }
    }
    return out;
}

double trade_in_value(const World& w) { return w.player == kNone || me(w).ships.empty() ? 0 : chars::resale(w, me(w).ships[0]); }

bool buy_ship(World& w, Id variant) {
    for (const Offer& o : yard(w)) {
        if (o.variant == variant) return o.why == nullptr && chars::trade_in(w, w.player, variant);
    }
    return false;
}

// ---- Work ----

std::vector<Job> board(const World& w) {
    std::vector<Job> out;
    if (!here(w)) return out;
    const Character& c = me(w);
    const Planet& p = w.planets[at(c.planet)];
    const char* busy = c.mission != kNone ? "One job at a time" : nullptr;
    for (const Id id : p.missions) {
        const Mission& m = w.missions[at(id)];
        if (m.state != MissionState::Open || !playable(m)) continue;
        Job j = describe(w, id, m);
        j.why = missions::why_not(w, w.player, m);
        if (m.kind == MissionKind::Supply) {
            // What this hold and this purse could make of it: the pay is what it leaves (MSN-15).
            const market::Fill f = market::quote_buy(p, w.config, m.good, std::min(m.qty, hold(w)), std::max(0.0, c.wealth), m.unit);
            j.why = c.cargo_qty > 0 ? "Needs an empty hold" : hold(w) <= 0 ? "Needs a hold" : f.qty < 0.5 ? "None to be had at that price" : nullptr;
            j.qty = f.qty >= 0.5 ? f.qty : m.qty;
            j.pay = f.qty >= 0.5 ? f.qty * m.unit - f.money : 0;
        }
        if (m.kind == MissionKind::Charter && c.cargo_qty <= 0 && hold(w) <= 0) j.why = "Needs a hold";
        if (busy) j.why = busy;
        out.push_back(j);
    }
    std::vector<Job> loads;
    if (!busy) {
        for (const board::Load& l : merchant::loads(w, w.player)) {
            loads.push_back({.kind = MissionKind::Haul, .at = c.planet, .to = l.to, .good = l.good, .qty = l.qty, .pay = l.fee,
                             .days = move::trip_days(w, c, c.planet, l.to), .mine = move::trip_days(w, c, c.planet, l.to),
                             .allowed = board::deadline_days(w, c.planet, l.to, l.rush), .rush = l.rush, .authority = true, .alone = true, .outbound = true});
        }
    }
    const auto better = [](const Job& a, const Job& b) {
        if ((a.why == nullptr) != (b.why == nullptr)) return a.why == nullptr;
        return a.pay / std::max(1.0, a.days) > b.pay / std::max(1.0, b.days);
    };
    std::stable_sort(loads.begin(), loads.end(), better);
    if (loads.size() > kLoadsShown) loads.resize(kLoadsShown);
    out.insert(out.end(), loads.begin(), loads.end());
    std::stable_sort(out.begin(), out.end(), better);
    return out;
}

bool accept(World& w, Id id, Observer* observer) {
    if (!here(w)) return false;
    const std::vector<Job> jobs = board(w);
    const auto it = std::find_if(jobs.begin(), jobs.end(), [&](const Job& j) { return j.id == id && id != kNone; });
    if (it == jobs.end() || it->why != nullptr) return false;
    if (it->kind == MissionKind::Supply) return merchant::take_supply(w, w.player, id, observer);
    missions::take(w, w.player, id, observer);
    return me(w).mission == id;
}

bool accept_load(World& w, Id to, Good good, Observer* observer) {
    if (!here(w) || me(w).mission != kNone) return false;
    for (const board::Load& l : merchant::loads(w, w.player)) {
        if (l.to == to && l.good == good) return board::take(w, w.player, l, observer);
    }
    return false;
}

Job job(const World& w) {
    const Mission* m = current(w);
    return m ? describe(w, me(w).mission, *m) : Job{};
}

Id next_stop(const World& w) {
    const Mission* m = current(w);
    if (!m) return kNone;
    if (one_way(*m)) return m->target;
    if (need(w, *m) > 0) return ready(w, *m) ? m->at : kNone;
    return m->outbound ? m->target : m->at;
}

void abandon(World& w, Observer* observer) {
    const Mission* m = current(w);
    if (!m) return;
    if (m->kind == MissionKind::Haul && me(w).planet == m->at) {
        board::hand_back(w, w.player);
        return;
    }
    missions::fail(w, me(w).mission, observer);
}

// ---- What the game reports ----

Settled landed(World& w, Observer* observer) {
    Settled out;
    if (!here(w)) return out;
    board::landed(w, w.player);  // the Authority's carriers report what they've seen (MSN-7)
    const Mission* m = current(w);
    if (!m) return out;
    const Id id = me(w).mission, planet = me(w).planet;
    out.kind = m->kind;
    const double had = me(w).wealth;
    if (m->kind == MissionKind::Haul) {
        board::deliver(w, w.player, observer);
    } else if (m->kind == MissionKind::Supply) {
        merchant::hand_over(w, w.player, observer);
    } else if (need(w, *m) > 0 ? ready(w, *m) && planet == m->at : one_way(*m) ? planet == m->target : planet == (m->outbound ? m->target : m->at)) {
        missions::arrived(w, w.player, observer);
    }
    const Mission& after = w.missions[at(id)];
    if (me(w).mission == id && after.state == MissionState::Taken) return out;
    out.mission = id;
    out.done = after.state == MissionState::Done;
    out.owed = out.done && hunt(after) && !after.authority;
    out.pay = out.done ? out.owed ? after.pay : me(w).wealth - had : 0;
    return out;
}

void flew(World& w, double x, double y, double days, Observer* observer) {
    const Mission* m = current(w);
    if (!m || days <= 0 || need(w, *m) <= 0 || ready(w, *m)) return;
    const Id id = me(w).mission, sector = risk::sector_at(w.map, x, y);
    if (sweep(*m)) {
        const Id next = m->progress < 1 ? m->sector : m->sector2;
        const Sector& s = w.map.sectors[at(next)];
        if (std::hypot(s.x - x, s.y - y) > kSweepRange) return;
        w.missions[at(id)].progress += 1;
        encounters::sweep(w, w.player, next, observer);
        return;
    }
    if (sector != (patrol(*m) ? w.planets[at(m->target)].sector : m->sector)) return;
    risk::add_patrol(w, x, y, days);
    if (patrol(*m)) w.missions[at(id)].progress += days;
}

void bounty_kill(World& w) {
    const Mission* m = current(w);
    if (!m || !hunt(*m) || ready(w, *m)) return;
    Mission& mine = w.missions[at(me(w).mission)];
    mine.progress += 1;
    ++w.ledger.hunt_kills;
    if (ready(w, mine)) mine.outbound = false;
}

double ship_destroyed(World& w, Observer* observer) {
    if (w.player == kNone) return 0;
    Character& c = me(w);
    const double had = c.wealth;
    while (!c.ships.empty()) combat::lose_ship(w, w.player, c.ships.size() - 1, observer);
    clear_hold(c);
    return c.wealth - had;
}

void pod_landed(World& w, Id planet) {
    if (w.player == kNone) return;
    Character& c = me(w);
    c.planet = c.last_planet = planet;
    c.route.clear();
    c.leg = 0;
    ++c.travel_seq;
    if (c.ships.empty()) chars::free_hull(w, w.player);
}

// ---- What's about ----

Area area(const World& w, double x, double y) {
    Area a{.sector = risk::sector_at(w.map, x, y)};
    a.risk = w.risk[at(a.sector)].risk;
    std::vector<double> held(w.planets.size() + 1, 0.0);  // by root; the last is the pirates
    std::vector<double> order(w.planets.size() + 1, 0.0);
    double best = 0;
    for (const Planet& p : w.planets) {
        const double d = std::hypot(p.x - x, p.y - y);
        if (d < kAreaRange) a.people += p.population * (1 - d / kAreaRange);
        if (p.sector != a.sector) continue;
        const Id id = static_cast<Id>(&p - w.planets.data());
        const std::size_t k = p.pirate ? w.planets.size() : at(fealty::root_of(w, id));
        held[k] += p.population;
        order[k] += p.population * p.order;
    }
    for (std::size_t k = 0; k < held.size(); ++k) {
        if (held[k] <= best) continue;
        best = held[k];
        a.holder = k == w.planets.size() ? kPirates : static_cast<Id>(k);
        a.order = order[k] / held[k];
    }
    const auto& h = w.config.hunt;
    a.power = h.power * std::min(a.risk, h.risk_max);
    if (w.player != kNone) {
        const Character& c = me(w);
        a.spared = pirates::spares(w, c);
        a.bar = w.config.combat.stand * ships::fleet(w, c).combat;
    }
    return a;
}

}  // namespace lattice::port
