#include "trade/board.hpp"

#include <algorithm>
#include <limits>

#include "chars/characters.hpp"
#include "info/facts.hpp"
#include "lattice/market.hpp"

namespace lattice::board {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// The Authority's load comes off; anything else aboard of the good (loot taken on the
// way, SYS-14) stays the carrier's, at no cost. Emptying the whole hold lost it unbooked.
void unload(Character& c, double qty) {
    c.cargo_qty -= qty;
    c.cargo_cost = 0;
    if (c.cargo_qty <= 1e-9) c.cargo_qty = 0, c.cargo_good = kGoodCount;
}

double cost_of(const Mission& m) { return m.qty * m.unit; }

// The load is settled, one way or another: its money isn't at sea, and its record can be
// used again.
void close(World& w, Id mid) {
    w.authority.at_sea -= cost_of(w.missions[at(mid)]);
    w.authority.owed -= w.missions[at(mid)].pay;
    if (w.authority.at_sea < 1e-6) w.authority.at_sea = 0;
    if (w.authority.owed < 1e-6) w.authority.owed = 0;
    w.authority.spare.push_back(mid);
}

void learn(World& w, double staked, double slipped) {
    Authority& a = w.authority;
    if (a.staked <= 0) a.staked = staked, a.slipped = w.config.board.first_slip * staked;
    a.staked += w.config.board.learn * (staked - a.staked);
    a.slipped += w.config.board.learn * (slipped - a.slipped);
}

// A load on its way moves the price the computer believes in where it's going, along the
// price curve. The next observation from there replaces it.
void count_inbound(World& w, Id planet, Id to, Good g, double qty) {
    auto& prices = w.authority.stores[at(planet)].prices;
    auto it = std::lower_bound(prices.begin(), prices.end(), to, [](const PriceFact& f, Id p) { return f.planet < p; });
    if (it == prices.end() || it->planet != to) return;
    const auto& c = w.config;
    const auto& gp = c.goods[g];
    const double stock = it->stock[g];
    it->stock[g] = stock + qty;
    if (kind_of(g) == GoodKind::Luxury) {
        const double normal = market::reserve(c, w.planets[at(to)], g);
        double all = 0;
        for (Good l : kLuxuries) all += it->stock[l];
        if (normal > 0) it->price[g] *= market::lux_worth(c, stock + qty, all, normal) / market::lux_worth(c, stock, all - qty, normal);
        return;
    }
    const double base = gp.base_price * it->level;
    const double reserve = stock * market::power(it->price[g] / base, 1 / gp.k);
    if (reserve > 0) it->price[g] = base * std::clamp(market::power(reserve / it->stock[g], gp.k), c.price.min, c.price.max);
}

}  // namespace

void open(World& w) {
    Facts all;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (!w.planets[at(p)].pirate) info::observe_market(w, all, p);
    }
    w.authority.stores.assign(w.planets.size(), all);
    w.authority.depots.assign(w.planets.size(), {});
}

void report(World& w, Id id, Id planet) {
    if (w.planets[at(planet)].pirate) return;
    info::merge_markets(w.authority.stores[at(planet)], w.characters[at(id)].facts);
}

void landed(World& w, Id id) {
    const Character& c = w.characters[at(id)];
    if (!w.config.board.enabled || !c.carrier || c.pirate || chars::faction_of(w, c) != kNone) return;
    report(w, id, c.planet);
}

void daily(World& w) {
    Authority& a = w.authority;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        Planet& planet = w.planets[at(p)];
        for (std::size_t g = 0; g < kGoodCount; ++g) {
            double& held = a.depots[at(p)][g];
            if (held <= 0) continue;
            if (planet.pirate) {
                planet.stock[g] += held;
                held = 0;
                continue;
            }
            const market::Fill f = market::sell(planet, w.config, static_cast<Good>(g), held, 0);
            held = held - f.qty > 1e-9 ? held - f.qty : 0;
            a.treasury += f.money;
            a.slipped -= w.config.board.learn * f.money;  // late, but not lost
            w.ledger.haul_sold += f.money;
            w.ledger.depot_sold += f.money;
        }
    }
    a.slipped += (w.config.board.first_slip * a.staked - a.slipped) / w.config.board.forget_days;
}

bool hauling(const World& w, const Character& c) {
    return c.mission != kNone && w.missions[at(c.mission)].kind == MissionKind::Haul && w.missions[at(c.mission)].state == MissionState::Taken;
}

double slip(const World& w) {
    const Authority& a = w.authority;
    return a.staked > 0 ? std::clamp(a.slipped / a.staked, 0.0, 1.0) : w.config.board.first_slip;
}

double stake(const World& w) { return w.config.board.load_share * std::max(0.0, w.authority.treasury - w.authority.owed); }

double deadline_days(const World& w, Id from, Id to, bool rush) {
    const double open = w.derived.travel(from, to, false);
    // Only a rush goes by the quickest way. Any other load may go through open space, for the big ships without a drive.
    const double days = rush || open >= std::numeric_limits<double>::max() ? std::min(open, w.derived.travel(from, to)) : open;
    return (rush ? w.config.board.rush_deadline : w.config.mission.deadline_mult) * std::max(1.0, days);
}

bool take(World& w, Id id, const Load& l, Observer*) {
    Character& c = w.characters[at(id)];
    const Id here = c.planet;
    const market::Fill f = market::buy(w.planets[at(here)], w.config, l.good, l.qty, stake(w), std::numeric_limits<double>::max());
    if (f.qty <= 0) return false;
    const double part = std::min(1.0, f.qty / l.qty);  // less to be had than quoted: less to carry, and less pay
    w.authority.treasury -= f.money;
    w.authority.at_sea += f.money;
    w.authority.owed += l.fee * part;
    w.ledger.traded[l.good] += f.qty;
    w.ledger.haul_cut += l.cut * part;
    ++w.ledger.hauls;
    w.ledger.hauls_rush += l.rush;
    ++w.ledger.issuer_taken[static_cast<std::size_t>(Issuer::Authority)];
    Mission m{.kind = MissionKind::Haul, .level = MissionLevel::Planet, .at = here, .target = l.to, .base_pay = l.sale * part,
              .posted = w.now, .expires = w.now, .state = MissionState::Taken, .taker = id, .pay = l.fee * part, .authority = true,
              .good = l.good, .qty = f.qty, .unit = f.money / f.qty, .power = l.stale};
    m.deadline = w.now + static_cast<Time>(deadline_days(w, here, l.to, l.rush) * kDay);
    Id mid = kNone;
    if (!w.authority.spare.empty()) {
        // An old record's last deadline event, if it's still to come, finds the new
        // deadline not yet passed.
        mid = w.authority.spare.back();
        w.authority.spare.pop_back();
        w.missions[at(mid)] = m;
    } else {
        mid = static_cast<Id>(w.missions.size());
        w.missions.push_back(m);
    }
    w.events.push({.time = m.deadline, .kind = EventKind::MissionDeadline, .record = mid});
    c.mission = mid;
    c.carrier = true;
    c.cargo_good = l.good;
    c.cargo_qty = f.qty;
    c.cargo_cost = f.money;
    report(w, id, here);
    count_inbound(w, here, l.to, l.good, f.qty);
    return true;
}

void deliver(World& w, Id id, Observer*) {
    Character& c = w.characters[at(id)];
    if (!hauling(w, c) || w.missions[at(c.mission)].target != c.planet) return;
    const Id mid = c.mission;
    Mission& m = w.missions[at(mid)];
    Planet& p = w.planets[at(c.planet)];
    const market::Fill f = market::sell(p, w.config, m.good, m.qty, 0);
    const double left = std::max(0.0, m.qty - f.qty);
    w.authority.depots[at(c.planet)][m.good] += left;
    w.authority.treasury += f.money - m.pay;
    auto& l = w.ledger;
    ++l.hauls_done;
    l.haul_qty += m.qty;
    l.haul_cost += cost_of(m);
    l.haul_sold += f.money;
    l.haul_fees += m.pay;
    l.haul_unsold += left;
    l.issuer_spend[static_cast<std::size_t>(Issuer::Authority)] += m.pay;
    ++l.issuer_done[static_cast<std::size_t>(Issuer::Authority)];
    ++l.missions_done;
    learn(w, m.base_pay * m.power, m.base_pay - f.money);
    m.state = MissionState::Done;
    close(w, mid);
    unload(c, m.qty);
    c.mission = kNone;
    c.trip_profit += m.pay;
    chars::earn_pay(w, id, m.pay, false);
    auto& skill = c.skills[skill_of(MissionKind::Haul)];
    skill = std::min(w.config.skill.max, skill + w.config.skill.gain);
    ++c.missions_done;
    c.reputation += 1;  // REL-7
    c.authority_opinion = std::min(100.0, c.authority_opinion + w.config.board.opinion);
}

void hand_back(World& w, Id id) {
    Character& c = w.characters[at(id)];
    if (!hauling(w, c)) return;
    const Id mid = c.mission;
    Mission& m = w.missions[at(mid)];
    Planet& p = w.planets[at(m.at)];
    p.stock[m.good] += m.qty;
    // The market gives the money back, as far as its cash goes (ECO-17).
    const double back = market::pay(p, cost_of(m));
    w.authority.treasury += back;
    w.ledger.haul_lost += cost_of(m) - back;
    w.ledger.traded[m.good] -= m.qty;
    m.state = MissionState::Expired;
    close(w, mid);
    unload(c, m.qty);
    c.mission = kNone;
}

void failed(World& w, Id mid) {
    const Mission& m = w.missions[at(mid)];
    Character& c = w.characters[at(m.taker)];
    ++w.ledger.hauls_failed;
    if (c.cargo_qty > 0) {
        const double owed = chars::pay(c, cost_of(m));  // what it can (ECO-19)
        w.authority.treasury += owed;
        w.ledger.haul_lost += cost_of(m) - owed;
    } else {
        w.ledger.haul_lost += cost_of(m);
    }
    close(w, mid);
}

}  // namespace lattice::board
