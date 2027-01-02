#include "chars/missions.hpp"

#include <algorithm>
#include <cmath>
#include <limits>
#include <tuple>
#include <utility>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "core/travel.hpp"
#include "economy/economy.hpp"
#include "lattice/happiness.hpp"
#include "info/facts.hpp"
#include "lattice/market.hpp"
#include "pirates/pirates.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "war/diplomacy.hpp"
#include "war/raids.hpp"
#include "war/risk.hpp"
#include "trade/board.hpp"
#include "trade/escorts.hpp"
#include "trade/merchants.hpp"
#include "war/combat.hpp"
#include "war/gates.hpp"
#include "war/prizes.hpp"
#include "war/spies.hpp"
#include "war/threats.hpp"

namespace lattice::missions {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

Id post(World& w, Mission m, Observer* observer) {
    w.missions.push_back(std::move(m));
    const auto id = static_cast<Id>(w.missions.size() - 1);
    const Mission& posted = w.missions.back();
    w.planets[at(posted.at)].missions.push_back(id);
    w.events.push({.time = posted.expires, .kind = EventKind::MissionExpire, .record = id});
    ++w.ledger.missions_posted;
    if (observer) {
        constexpr const char* kinds[] = {"courier", "scout", "trade", "escort", "command", "smuggle", "security", "legal", "passenger",
                                         "order", "supply", "spy", "copy", "haul", "hunt", "charter"};
        observer->log(w.now, "mission.posted", id,
                      std::string(kinds[static_cast<std::size_t>(posted.kind)]) + " at " + std::to_string(posted.at) + " to " +
                          std::to_string(posted.target));
    }
    return id;
}

void unpost(World& w, Id id) {
    auto& board = w.planets[at(w.missions[at(id)].at)].missions;
    board.erase(std::remove(board.begin(), board.end(), id), board.end());
}

double round_trip(const World& w, Id a, Id b) { return w.derived.travel(a, b) + w.derived.travel(b, a); }

ContractKind contract_kind(MissionKind k) {
    switch (k) {
        case MissionKind::Courier: return ContractKind::Courier;
        case MissionKind::Security:
        case MissionKind::Hunt: return ContractKind::Security;
        case MissionKind::Spy:
        case MissionKind::CopyData: return ContractKind::Spy;  // secret (SYS-17)
        default: return ContractKind::Scout;
    }
}

bool pirate_run(const Mission& m) { return m.kind == MissionKind::Smuggle || m.kind == MissionKind::LegalGoods; }
// A passenger run (MSN-13): one way, no issuer, paid as free money.
bool passenger(const Mission& m) { return m.kind == MissionKind::Passenger; }
// One carrying people who are leaving for good (MSN-16), qty thousands of them.
bool migrants(const Mission& m) { return passenger(m) && m.qty > 0; }
// A trading house's trip (TRD-20): out and back with its treasury's cargo.
bool charter(const Mission& m) { return m.kind == MissionKind::Charter; }
// A supply order's courier leg and its delivery (MSN-15): one way, paid by the planet
// that ordered, with no one-job contract.
bool order(const Mission& m) { return m.kind == MissionKind::Order; }
bool supply(const Mission& m) { return m.kind == MissionKind::Supply; }
// The Authority's own load (MSN-7); board.cpp runs it.
bool haul(const Mission& m) { return m.kind == MissionKind::Haul; }
// A bounty on spawned pirates (MSN-10).
bool bounty(const Mission& m) { return m.kind == MissionKind::Hunt; }
bool one_way(const Mission& m) { return passenger(m) || order(m) || supply(m) || dispatch(m); }
bool contracted(const Mission& m) { return !pirate_run(m) && !dispatch(m) && !passenger(m) && !order(m) && !supply(m) && !haul(m) && !charter(m) && m.kind != MissionKind::Escort && m.kind != MissionKind::Enlist; }

constexpr double kNoRoute = std::numeric_limits<double>::max();

// Days between planets for any hull: in open space if it can be, else by the Lattice.
double any_hull_days(const World& w, Id a, Id b) {
    const double open = w.derived.travel(a, b, false);
    return open < kNoRoute ? open : w.derived.travel(a, b);
}

// The planet that ordered: an order's courier leaves from it, a delivery goes to it.
Id orderer(const Mission& m) { return order(m) ? m.at : m.target; }

// A spy job's pay was set aside from the payer's money when posted (SYS-17): it goes back
// when the job expires or fails.
void refund(World& w, const Mission& m) {
    if (!spies::job(m)) return;
    w.ledger.in_transit -= m.base_pay;
    w.planets[at(m.at)].spy_budget += m.base_pay;  // unspent: back in this month's allowance
    if (m.poster != kNone && w.characters[at(m.poster)].alive) {
        w.characters[at(m.poster)].wealth += m.base_pay;
    } else {
        w.ledger.money_sunk += m.base_pay;
    }
}

// Paid out of its planet's treasury by what was agreed (ECO-19). A charter's fee comes out of what it made, a bounty goes
// on the faction's monthly bill, and a delivery is paid by the ton.
bool salaried(const Mission& m) {
    return !m.authority && (m.kind == MissionKind::Courier || m.kind == MissionKind::Scout || m.kind == MissionKind::Security || order(m));
}

// The money a mission's ship carries is nobody's purse until it lands.
void carry(World& w, Mission& m, double money) {
    m.purse += money;
    w.ledger.in_transit += money;
}
double land(World& w, Mission& m) {
    const double money = m.purse;
    m.purse = 0;
    w.ledger.in_transit -= money;
    return money;
}

// Its pay is set aside when it's taken (MSN-2), and waits in its purse: for whoever does the job, or to go back to the planet.
void set_aside(World& w, Mission& m) {
    if (salaried(m)) carry(w, m, market::spend(w.planets[at(m.at)], m.pay));
}
void give_back(World& w, Mission& m) {
    if (salaried(m)) w.planets[at(m.at)].treasury += land(w, m);
}
void settle(World& w, Mission& m) {
    Planet& p = w.planets[at(m.at)];
    p.treasury += land(w, m);
    m.pay = market::spend(p, m.pay);
}

// The share of a charter's fee a captain with this hold earns: less for what it can't carry.
double charter_share(const World& w, const Mission& m, double hold) {
    const auto& h = w.config.house;
    const double tons = std::max(m.qty, m.back_qty);
    return (h.fee_day + h.fee_ton * std::min(hold, tons)) / std::max(1e-9, h.fee_day + h.fee_ton * tons);
}

// The house's ship is free for another trip.
void unbook(World& w, const Mission& m) {
    if (charter(m)) w.planets[at(m.at)].charters = std::max(0, w.planets[at(m.at)].charters - 1);
}

// A charter loads at home: the treasury buys the cargo, and hands over what the captain
// needs to buy the return load. False if there's nothing to go for any more.
bool load_charter(World& w, Id id, Mission& m) {
    const Config& c = w.config;
    Planet& p = w.planets[at(m.at)];
    Character& who = w.characters[at(id)];
    const double spare = std::max(0.0, p.treasury - economy::monthly_costs(c, p));
    m.spent = 0;
    if (m.good != kGoodCount && m.qty > 0) {
        double most = std::min(m.qty, ships::fleet(w, who).cargo);
        if (kind_of(m.good) == GoodKind::LifeSupport) most = std::min(most, std::max(0.0, p.stock[m.good] - market::reserve(c, p, m.good)));
        const market::Fill f = market::buy(p, c, m.good, most, spare, std::numeric_limits<double>::max());
        if (f.qty > 0) {
            m.spent += market::spend(p, f.money);
            who.cargo_good = m.good, who.cargo_qty = f.qty, who.cargo_cost = f.money;
            w.ledger.traded[m.good] += f.qty;
        }
    }
    if (m.back != kGoodCount) {
        const double stake = market::spend(p, std::min(m.unit, std::max(0.0, spare - m.spent)));
        m.spent += stake;
        carry(w, m, stake);
    }
    return who.cargo_qty > 0 || m.purse > 0;
}

// What the steward now expects of a promise: a lost ship or a load sold at a loss counts as
// nothing (TRD-20, as the Authority learns, SYS-23).
void learn(const World& w, Planet& p, double result) {
    p.house_yield += (std::clamp(result, 0.0, 1.5) - p.house_yield) * w.config.house.learn;
}

// At the far end: sell, then buy what home wants with the money aboard.
void trade_charter(World& w, Id id, Mission& m) {
    Planet& there = w.planets[at(m.target)];
    Character& who = w.characters[at(id)];
    if (who.cargo_qty > 0) {
        // At no loss while there's somewhere else to try, and then for no less than at home.
        const double cost = who.cargo_cost / who.cargo_qty, home = market::bid(w.config, w.planets[at(m.at)], who.cargo_good);
        const double least = m.stops + 1 < w.config.house.stops ? std::max(cost, home) : std::min(cost, home);
        const market::Fill f = market::sell(there, w.config, who.cargo_good, who.cargo_qty, least);
        carry(w, m, f.money);
        who.cargo_cost -= cost * f.qty;
        who.cargo_qty -= f.qty;
        if (who.cargo_qty <= 1e-9) who.cargo_qty = 0, who.cargo_cost = 0, who.cargo_good = kGoodCount;
    }
    ++m.stops;
    if (who.cargo_qty > 0 || m.back == kGoodCount) return;
    // No dearer than it was worth at home when the steward sent it.
    const market::Fill f = market::buy(there, w.config, m.back, std::min(m.back_qty, ships::fleet(w, who).cargo), m.purse, m.power);
    if (f.qty <= 0) return;
    carry(w, m, -f.money);
    who.cargo_good = m.back, who.cargo_qty = f.qty, who.cargo_cost = f.money;
    w.ledger.traded[m.back] += f.qty;
}

// Home: the cargo goes into its own market, the money to the treasury, and the captain is paid.
void end_charter(World& w, Id id, Mission& m, Observer* observer) {
    Planet& p = w.planets[at(m.at)];
    Character& who = w.characters[at(id)];
    const double purse = land(w, m);
    double made = purse;
    const double left = who.cargo_qty, cost = who.cargo_cost;
    const Good what = who.cargo_good;
    if (who.cargo_qty > 0) {
        const market::Fill f = market::sell(p, w.config, who.cargo_good, who.cargo_qty, 0);
        made += f.money;
        p.stock[who.cargo_good] += who.cargo_qty - f.qty;  // what its market can't pay for, it has anyway
        who.cargo_qty = 0, who.cargo_cost = 0, who.cargo_good = kGoodCount;
    }
    p.treasury += made;
    m.pay = market::spend(p, m.pay);  // as far as it goes (ECO-19)
    w.ledger.charter_fees += m.pay;
    w.ledger.charter_profit += made - m.spent - m.pay;
    ++w.ledger.charters_done;
    if (m.promised > 0) learn(w, p, (made - m.spent) / m.promised);
    if (observer) {
        const auto name = [](Good g) { return g == kGoodCount ? std::string("none") : std::string(good_name(g)); };
        observer->log(w.now, "charter.done", m.at,
                      name(m.good) + "/" + name(m.back) + " put in " + std::to_string(m.spent) + " home with " + std::to_string(purse) + " and " +
                          std::to_string(left) + " " + name(what) + " costing " + std::to_string(cost) + " sold for " + std::to_string(made - purse) +
                          " fee " + std::to_string(m.pay) + " days " + std::to_string(static_cast<double>(w.now - m.posted) / kDay));
    }
}

// Units ordered and no longer coming (MSN-15).
void unorder(World& w, const Mission& m, double qty) {
    double& o = w.planets[at(orderer(m))].on_order[m.good];
    o = std::max(0.0, o - qty);
}

// Days on station for a patrol or a hunt; a named pirate takes as long to find as a full
// bounty.
double station_days(const World& w, const Mission& m) {
    const auto& h = w.config.hunt;
    if (bounty(m)) return h.days * static_cast<double>(m.named ? h.kills : m.kills);
    if (m.kind != MissionKind::Security) return 0;
    if (m.alarm) return static_cast<double>(w.config.security.alarm_days);
    return static_cast<double>(m.authority ? w.config.authority.clear_days : w.config.security.days);
}

// From a bounty's planet to the middle of its sector, in sector widths of open space.
double hunt_distance(const World& w, const Mission& m) {
    const Planet& p = w.planets[at(m.at)];
    const Sector& s = w.map.sectors[at(m.sector)];
    return std::hypot(s.x - p.x, s.y - p.y);
}

// What a hunt should cost a fleet (MIL-13): munitions for each fight, and the ships the
// damage would take, weakest first and the flagship last, less their insurance. A target
// lasts power / (lethality x own) rounds, so it does about power^2 / own.
double hunt_wear(const World& w, const Character& c, const ships::Fleet& f, const Mission& m) {
    const double n = m.quarry != kNone ? 1 : static_cast<double>(m.kills);
    double cost = n * w.config.fleet.munitions_per_power * f.combat;
    double damage = n * m.power * m.power / f.combat;
    std::vector<std::pair<double, double>> order;
    for (std::size_t i = 1; i < c.ships.size(); ++i) order.emplace_back(w.map.variants[at(c.ships[i])].combat, w.map.variants[at(c.ships[i])].price);
    std::sort(order.begin(), order.end());
    order.emplace_back(w.map.variants[at(c.ships[0])].combat, w.map.variants[at(c.ships[0])].price);
    for (const auto& [power, price] : order) {
        if (power > damage) break;
        damage -= power;
        cost += price * (1 - w.config.ship.insurance_payout);
    }
    return cost;
}

// A patrol answering an alarm (WLD-9): out to the dark gate at the fleet's own speed, an
// hour there to find the raider, and home by the lane it relit. The job ends when the gate
// does, so a near gate is a short job. Negative off the network.
double alarm_days(const World& w, const ships::Fleet& f, const Mission& m) {
    const Id node = gates::held_by(w, m.at);
    if (node == kNone || f.speed <= 0) return -1;
    const Planet& p = w.planets[at(m.at)];
    const double d = std::hypot(w.map.nodes[at(node)].x - p.x, w.map.nodes[at(node)].y - p.y);
    const auto& lanes = w.map.groups[at(p.group)].lanes;
    const double gap = travel::boost_space(w, d), boost = std::find(lanes.begin(), lanes.end(), m.at) != lanes.end() ? w.config.travel.boost_speed : 0;
    const double back = boost > 0 ? gap / f.speed + (d - gap) / boost : d / f.speed;
    return d / f.speed + 1.0 / 24 + back;
}

// A border scout's sweep (INF-9, sweep round): from its planet through its sectors in turn
// and home, all in open space, with no stop.
std::vector<Leg> sweep_legs(const World& w, const Mission& m) {
    const Planet& p = w.planets[at(m.at)];
    std::vector<Leg> legs;
    double x = p.x, y = p.y;
    for (const Id s : {m.sector, m.sector2}) {
        if (s == kNone) continue;
        const Sector& sec = w.map.sectors[at(s)];
        legs.push_back({.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = sec.x, .y1 = sec.y});
        x = sec.x, y = sec.y;
    }
    legs.push_back({.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = p.x, .y1 = p.y, .to_planet = m.at});
    return legs;
}

// Its whole loop, in sector widths.
double sweep_length(const World& w, const Mission& m) {
    double d = 0;
    for (const Leg& l : sweep_legs(w, m)) d += std::hypot(l.x1 - l.x0, l.y1 - l.y0);
    return d;
}

// The sweep a planet would send (INF-9, sweep round): the two enemy-held sectors nearest,
// with centres within `reach`; its target is the nearest enemy planet, in the first. No
// sector in reach: none (its sector is kNone).
Mission plan_sweep(const World& w, Id planet, const std::vector<Id>& enemies, double reach) {
    const Planet& p = w.planets[at(planet)];
    std::vector<std::tuple<double, Id, Id>> near;  // distance, sector, planet
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        if (std::find(enemies.begin(), enemies.end(), fealty::root_of(w, q)) == enemies.end()) continue;
        const Sector& s = w.map.sectors[at(w.planets[at(q)].sector)];
        const double d = std::hypot(s.x - p.x, s.y - p.y);
        if (d <= reach) near.emplace_back(d, w.planets[at(q)].sector, q);
    }
    std::sort(near.begin(), near.end());
    Mission sweep{.kind = MissionKind::Scout, .level = MissionLevel::Planet, .poster = p.governor, .at = planet,
                  .min_combat = w.config.scout.min_combat, .posted = w.now, .expires = w.now + 7 * kDay, .sortie = true};
    for (const auto& [d, s, q] : near) {
        if (sweep.sector == kNone) {
            sweep.sector = s, sweep.target = q;
        } else if (s != sweep.sector) {
            sweep.sector2 = s;
            break;
        }
    }
    return sweep;
}

// Its sworn scout, at home and free to fly (INF-9, sweep round), or none.
Id scout_at_home(const World& w, Id planet) {
    const Id gov = w.planets[at(planet)].governor;
    if (gov == kNone) return kNone;
    for (Id k : w.characters[at(gov)].contracts) {
        const Contract& ct = w.contracts[at(k)];
        if (!ct.alive || ct.kind != ContractKind::Scout || ct.period <= 0 || ct.employer != gov) continue;
        const Character& c = w.characters[at(ct.employee)];
        if (c.activity == Activity::Serving && c.planet == planet && c.mission == kNone && c.army == kNone && c.battle == kNone &&
            !c.ships.empty()) {
            return ct.employee;
        }
    }
    return kNone;
}

// The days a mission should take, for its deadline (MSN-3): the reference round trip and
// any time on station. A pirate run's route isn't known when it's taken, so it gets
// mission.expiry_days.
double reference_days(const World& w, const Mission& m) {
    if (pirate_run(m)) return static_cast<double>(w.config.mission.expiry_days);
    if (migrants(m)) return std::max(1.0, std::min(w.derived.travel(m.at, m.target), w.derived.travel(m.at, m.target, false)));  // as its fare
    if (passenger(m)) return std::max(1.0, w.derived.travel(m.at, m.target, false));  // any hull can fly an errand
    if (order(m) || supply(m)) return std::max(1.0, any_hull_days(w, m.at, m.target));
    if (bounty(m)) return std::max(1.0, 2 * hunt_distance(w, m) / w.config.travel.space_speed + station_days(w, m));
    if (border_scout(m)) return std::max(1.0, sweep_length(w, m) / w.config.travel.space_speed);
    if (charter(m)) {  // through open space, if it leads there: a house's load may go by the big ships without a drive (TRD-20)
        const double open = w.derived.travel(m.at, m.target, false) + w.derived.travel(m.target, m.at, false);
        if (open < kNoRoute) return std::max(1.0, open);
    }
    if (dispatch(m)) return std::max(1.0, w.derived.travel(m.at, m.target, false));
    const double hold = m.kind == MissionKind::Security ? station_days(w, m) : m.sortie ? 0.5 : 0;
    return std::max(1.0, round_trip(w, m.at, m.target) + hold);
}

}  // namespace

double work_days(const World& w, const Mission& m) { return station_days(w, m); }
double trip_days(const World& w, const Mission& m) { return reference_days(w, m); }

bool local(const World& w, Id a, Id b) {
    constexpr double kHardly = 1.25;  // the Lattice has to save a fifth of the time to be worth its fuel
    const double open = w.derived.travel(a, b, false);
    return open < kNoRoute && open <= kHardly * w.derived.travel(a, b);
}

bool dispatch(const Mission& m) { return m.kind == MissionKind::Courier && m.authority; }

namespace {

// How long it waited before it was taken, or has so far, as a share of how long it's posted for.
double waited(const World& w, const Mission& m) {
    if (m.expires <= m.posted) return 0;
    const Time until = m.state == MissionState::Open || m.taken == kNever ? w.now : m.taken;
    return std::clamp(static_cast<double>(until - m.posted) / static_cast<double>(m.expires - m.posted), 0.0, 1.0);
}

// The share of its time on the board after which it's a rush.
double rush_age(const World& w, const Mission& m) { return passenger(m) ? w.config.passenger.rush_age : w.config.mission.rush_age; }

}  // namespace

double time_allowed(const World& w, const Mission& m) {
    const auto& c = w.config.mission;
    return std::lerp(c.deadline_mult, border_scout(m) ? c.rush_scout : c.rush_mult, std::min(1.0, waited(w, m) / rush_age(w, m))) * reference_days(w, m);
}

bool rushed(const World& w, const Mission& m) { return waited(w, m) >= rush_age(w, m); }

double own_days(const World& w, Id id, const Mission& m) {
    const Character& c = w.characters[at(id)];
    const ships::Fleet f = ships::fleet(w, c);
    if (border_scout(m)) return sweep_length(w, m) / std::max(1e-9, f.speed);
    if (m.alarm) return alarm_days(w, f, m);
    const double out = bounty(m) ? 2 * hunt_distance(w, m) / std::max(1e-9, f.speed) : 0;
    return move::trip_days(w, c, m.at, m.target) + (one_way(m) ? 0 : move::trip_days(w, c, m.target, m.at)) + out + station_days(w, m);
}

Issuer issuer_of(const World& w, const Mission& m) {
    if (m.authority) return Issuer::Authority;
    if (bounty(m)) return Issuer::Root;  // a root's standing bounty, wherever it's posted (MSN-10)
    const Id home = supply(m) ? m.target : m.at;  // a delivery's issuer is the planet it goes to
    if (pirate_run(m) || w.planets[at(home)].pirate) return Issuer::PiratePlanet;
    return w.planets[at(home)].liege == kNone ? Issuer::Root : Issuer::Governor;
}

void start_clock(World& w, Id mid) {
    Mission& m = w.missions[at(mid)];
    m.taken = w.now;
    m.deadline = w.now + static_cast<Time>(time_allowed(w, m) * kDay);
    w.events.push({.time = m.deadline, .kind = EventKind::MissionDeadline, .record = mid});
    if (passenger(m)) return;  // no issuer to count it for
    ++w.ledger.issuer_taken[at(static_cast<Id>(issuer_of(w, m)))];
}

void fail(World& w, Id mid, Observer* observer, bool ship_lost, const char* why) {
    Mission& m = w.missions[at(mid)];
    if (m.state != MissionState::Taken) return;
    m.state = MissionState::Failed;
    m.packet = {};
    const Id id = m.taker;
    Character& c = w.characters[at(id)];
    const Issuer who = issuer_of(w, m);
    if (!passenger(m)) ++w.ledger.issuer_failed[at(static_cast<Id>(who))];
    // A bad deed with the issuer; reputation is untouched (MSN-3). A passenger run has no
    // issuer to hold it against the taker.
    const double bad = w.config.deed.amount[static_cast<std::size_t>(DeedKind::MissionFailed)];
    if (passenger(m) || (m.kind == MissionKind::Enlist && ship_lost)) {  // nobody blames a soldier for that
    } else if (who == Issuer::Authority) {
        c.authority_opinion += bad;
    } else if (who == Issuer::PiratePlanet) {
        pirates::set_relation(w, c, std::min(pirates::relation(w, c), w.config.pirel.fail));  // PIR-10
        if (m.kind == MissionKind::Smuggle && c.cargo_good == kStims) {
            w.ledger.destroyed[kStims] += c.cargo_qty;  // dumped: no lawful market takes it openly
            c.cargo_qty = 0, c.cargo_cost = 0, c.cargo_good = kGoodCount;
        }
    } else {
        opinion::deed(w, m.poster, id, DeedKind::MissionFailed, observer);
    }
    if (contracted(m)) contracts::end(w, contracts::for_mission(w, id, mid));
    if (order(m) || supply(m)) unorder(w, m, m.qty);  // the planet orders again (MSN-15)
    if (supply(m)) ++w.ledger.supplies_failed;
    if (charter(m)) {
        // Lost with the ship, the house bears it (TRD-20). A captain who only ran late gives
        // back the money aboard and owes for the cargo it keeps.
        unbook(w, m);
        ++w.ledger.charters_lost;
        const double money = land(w, m);
        if (!ship_lost) escorts::finish(w, id, observer);
        if (ship_lost) {
            w.ledger.money_sunk += money;
            w.ledger.charter_profit -= m.spent;
            learn(w, w.planets[at(m.at)], 0);
        } else {
            const double back = money + (c.cargo_qty > 0 ? chars::pay(c, c.cargo_cost) : 0);
            w.planets[at(m.at)].treasury += back;
            w.ledger.charter_profit += back - m.spent;
        }
    }
    if (migrants(m)) {
        const double money = land(w, m);
        if (ship_lost) {
            w.ledger.migrants_lost += m.qty;  // they go down with the ship (MSN-16)
            w.ledger.money_sunk += money;
        } else {
            Planet& home = w.planets[at(m.at)];
            home.population += m.qty;
            home.citizens += money;
        }
    }
    if (bounty(m)) ++w.ledger.hunts_failed;
    if (haul(m)) board::failed(w, mid);
    if (spies::job(m)) ++w.ledger.spy_jobs_failed;
    refund(w, m);
    give_back(w, m);
    if (observer) observer->log(w.now, "mission.failed", mid, "by " + std::to_string(id) + (ship_lost ? " ship lost" : std::string(" ") + why));
    if (c.mission != mid) return;
    if (supply(m) || haul(m)) {  // a merchant's trip goes on without it
        c.mission = kNone;
        return;
    }
    c.mission = kNone;
    if (c.activity == Activity::Mission || c.activity == Activity::Patrolling) c.activity = Activity::Idle;
    if (border_scout(m) && !ship_lost && c.alive && c.planet == kNone && !c.route.empty()) {
        // Nothing left to sweep for: it puts in at the nearest port that will have it, and looks for something else.
        const auto [x, y] = move::position(w, c);
        const Id root = fealty::root_of(w, m.at);
        Id port = kNone;
        double best = std::numeric_limits<double>::max();
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
            const Planet& q = w.planets[at(p)];
            if (q.pirate || q.siege != kNone || diplomacy::at_war(w, root, fealty::root_of(w, p))) continue;
            const double d = std::hypot(q.x - x, q.y - y);
            if (d < best) best = d, port = p;
        }
        if (port != kNone) move::head_home(w, id, port);
    }
    if (c.alive && c.planet != kNone) {
        c.idle_since = w.now;
        chars::wake(w, id, w.now);
    }
}

void deadline(World& w, Id mid, Observer* observer) {
    const Mission& m = w.missions[at(mid)];
    if (m.state == MissionState::Taken && w.now >= m.deadline) fail(w, mid, observer, false, "late");
}

void post_courier(World& w, Id liege, Id vassal, Observer* observer) {
    const auto& c = w.config;
    post(w,
         {.kind = MissionKind::Courier,
          .level = MissionLevel::Planet,
          .poster = w.planets[at(liege)].governor,
          .at = liege,
          .target = vassal,
          .base_pay = c.mission.courier_pay * round_trip(w, liege, vassal),
          .posted = w.now,
          .expires = w.now + c.courier.interval_days * kDay},
         observer);
}

Id post_spy(World& w, Id planet, Id payer, Id target, bool copy, double pay, Observer* observer) {
    w.characters[at(payer)].wealth -= pay;  // set aside now (SYS-17)
    w.ledger.in_transit += pay;
    ++w.ledger.spy_jobs;
    return post(w,
                {.kind = copy ? MissionKind::CopyData : MissionKind::Spy,
                 .level = MissionLevel::Planet,
                 .poster = payer,
                 .at = planet,
                 .target = target,
                 .base_pay = pay,
                 .min_cargo = 1,  // a hold, for its cover
                 .posted = w.now,
                 .expires = w.now + 7 * kDay},
                observer);
}

// A faction scouts for trade: prices in neutral territory no single planet would pay to
// learn (INF-9). The root posts a run to the nearest outside market it knows least
// about. *(proposed)* Posted as a planet-level mission at the root's own planet, so open
// to anyone, since peacetime has no members to take faction-level work.
void root_weekly(World& w, Id root, Observer* observer) {
    const Planet& planet = w.planets[at(root)];
    if (planet.liege != kNone || planet.governor == kNone) return;
    for (Id m : planet.missions) {
        if (w.missions[at(m)].kind == MissionKind::Scout) return;  // one at a time
    }
    const Facts& known = info::planet_facts(w, root);
    const double stale = w.config.scout.stale_days * kDay;
    Id target = kNone;
    double best = 0;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (fealty::same_faction(w, p, root)) continue;
        const PriceFact* f = info::find(known, p);
        if (f && static_cast<double>(w.now - f->time) < stale) continue;
        const double d = w.derived.travel(root, p);
        if (target == kNone || d < best) target = p, best = d;
    }
    if (target == kNone) return;
    const auto& c = w.config;
    post(w,
         {.kind = MissionKind::Scout,
          .level = MissionLevel::Planet,
          .poster = planet.governor,
          .at = root,
          .target = target,
          .base_pay = c.mission.scout_pay * round_trip(w, root, target),
          .min_combat = c.scout.min_combat,
          .posted = w.now,
          .expires = w.now + c.mission.expiry_days * kDay},
         observer);
}

namespace {

// Where a passenger run from a planet may go: short hops in open space to a lawful
// planet, so a hull without a Lattice Drive can fly them (TRD-18), or, with lattice,
// within the same days by the Lattice.
std::vector<Id> passenger_targets(const World& w, Id planet, bool lattice) {
    std::vector<Id> near;
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        if (q != planet && !w.planets[at(q)].pirate && w.derived.travel(planet, q, lattice) <= w.config.passenger.max_days) near.push_back(q);
    }
    return near;
}

// extra: what the fare adds on top of passenger.fare a day (an errand's fuel, MSN-14).
Id post_passenger(World& w, Id planet, const std::vector<Id>& near, bool lattice, Observer* observer,
                  const Character* flier = nullptr) {
    const auto& c = w.config.passenger;
    const Id to = near[at(static_cast<Id>(w.rng[Stream::Missions].uniform_int(0, near.size() - 1)))];
    const double fuel = flier != nullptr ? move::fuel_cost(w, *flier, planet, to) : 0;
    return post(w,
                {.kind = MissionKind::Passenger, .level = MissionLevel::Planet, .at = planet, .target = to,
                 .base_pay = c.fare * std::max(0.5, w.derived.travel(planet, to, lattice)) + fuel, .posted = w.now,
                 .expires = w.now + c.expiry_days * kDay},
                observer);
}

}  // namespace

void post_passengers(World& w, Id planet, Observer* observer) {
    const Config& c = w.config;
    const auto& mg = c.migrate;
    Planet& p = w.planets[at(planet)];
    // Each week some give up on an unhappy planet, more the unhappier it is (MSN-16).
    const double misery = happiness::misery(c, p.happiness);
    p.waiting = misery > 0 ? std::min(p.waiting + mg.share * misery * p.population, mg.patience * p.population) : 0;
    if (p.pirate || p.siege != kNone || p.waiting <= 0) return;
    std::int64_t open = 0;
    double booked = 0;
    for (Id m : p.missions) {
        if (passenger(w.missions[at(m)])) ++open, booked += w.missions[at(m)].qty;
    }
    if (open >= c.passenger.per_planet || p.waiting <= booked) return;
    // The happiest place they know of in reach, (its crowding is in its mood).
    const Facts& known = info::planet_facts(std::as_const(w), planet);
    const Id root = fealty::root_of(w, planet);
    Id to = kNone;
    double best = p.happiness + mg.margin, days = 0;
    for (const PriceFact& f : known.prices) {
        if (f.planet == planet || info::knows_pirate(known, f.planet) || info::believes_war(known, root, fealty::root_of(w, f.planet))) continue;
        const double d = std::min(w.derived.travel(planet, f.planet), w.derived.travel(planet, f.planet, false));
        if (d > mg.max_days) continue;
        const double score = f.mood;
        if (score > best) best = score, to = f.planet, days = d;
    }
    if (to == kNone) return;
    for (; open < c.passenger.per_planet && p.waiting - booked > 1e-6; ++open) {
        const double people = std::min(mg.load, p.waiting - booked);
        booked += people;
        post(w,
             {.kind = MissionKind::Passenger, .level = MissionLevel::Planet, .at = planet, .target = to,
              .base_pay = c.passenger.fare * std::max(0.5, days), .posted = w.now, .expires = w.now + c.passenger.expiry_days * kDay,
              .qty = people},
             observer);
    }
}

void post_charter(World& w, Id planet, Observer* observer) {
    Planet& p = w.planets[at(planet)];
    if (p.pirate) return;
    // Open ones are planned afresh each week on newer prices; the fee keeps what it has
    // grown by, while the trip can bear it.
    std::vector<Id> open;
    for (Id m : p.missions) {
        if (charter(w.missions[at(m)])) open.push_back(m);
    }
    double grown = 1;
    for (Id m : open) {
        grown = std::max(grown, pay_now(w, w.missions[at(m)]) / std::max(1e-9, w.missions[at(m)].unit_fee));
        lapse(w, m, observer);
    }
    if (p.siege != kNone || p.charters >= p.levels[static_cast<std::size_t>(Project::House)]) return;
    std::vector<Id> busy;
    for (const Character& c : w.characters) {
        if (c.alive && c.mission != kNone && charter(w.missions[at(c.mission)]) && w.missions[at(c.mission)].at == planet) {
            busy.push_back(w.missions[at(c.mission)].target);
        }
    }
    const merchant::Charter trip = merchant::best_charter(w, planet, busy);
    if (trip.target == kNone) {
        // Nothing promises enough: it slowly forgets old losses, so that it tries again.
        p.house_yield += std::max(0.0, 1 - p.house_yield) * w.config.house.learn / 8;
        return;
    }
    ++p.charters;
    if (observer) observer->log(w.now, "charter.posted", planet, "for " + std::to_string(trip.profit) + " out " + std::to_string(trip.qty) + " back " + std::to_string(trip.back_qty) + " days " + std::to_string(trip.days));
    post(w,
         {.kind = MissionKind::Charter, .level = MissionLevel::Planet, .poster = p.governor, .at = planet, .target = trip.target,
          .base_pay = std::min(trip.fee * grown, trip.fee + trip.profit), .min_cargo = std::min(w.config.house.least, std::max(trip.qty, trip.back_qty) / 2), .posted = w.now,
          .expires = w.now + w.config.mission.expiry_days * kDay, .good = trip.out, .qty = trip.qty, .unit = trip.stake,
          .power = trip.limit, .back = trip.back, .back_qty = trip.back_qty, .promised = trip.promised, .unit_fee = trip.fee},
         observer);
}

namespace {

// What a trip there is expected to cost a fleet in ships: as a merchant prices its cargo
// (SYS-7), but by the day out there, for what insurance doesn't cover, less what its own guns keep off (SYS-9). A
// patrol or a hunt goes looking for the danger, and prices it itself.
double trip_danger(const World& w, const Character& c, const ships::Fleet& f, const Mission& m) {
    if (bounty(m) || m.kind == MissionKind::Security || border_scout(m)) return 0;
    const double risk = risk::believed_trip_risk(w, c, m.at, m.target);
    if (risk <= 0) return 0;
    const double days = move::trip_days(w, c, m.at, m.target) * (one_way(m) ? 1 : 2);
    double worth = 0;
    for (Id v : c.ships) worth += w.map.variants[at(v)].price;
    const double threat = w.config.merchant.threat_ref * risk;
    return worth * (1 - w.config.ship.insurance_payout) * (1 - std::exp(-risk * w.config.merchant.loss_rate * days)) * threat / (f.combat + threat);
}

}  // namespace

Id post_errand(World& w, Id planet, Id flier, Observer* observer) {
    if (w.planets[at(planet)].siege != kNone) return kNone;
    // In open space if it can be; else, for a hull with a Lattice Drive, by the Lattice,
    // the fare covering the fuel; else the nearest lawful planet it can reach at all, so
    // no one is stranded (a pirate planet posts them too, for the lawful).
    const Character& c = w.characters[at(flier)];
    std::vector<Id> near = passenger_targets(w, planet, false);
    bool lattice = false;
    if (near.empty() && ships::fleet(w, c).lattice_drive) {
        lattice = true;
        near = passenger_targets(w, planet, true);
    }
    if (near.empty()) {
        Id best = kNone;
        for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
            if (q == planet || w.planets[at(q)].pirate) continue;
            if (best == kNone || w.derived.travel(planet, q, lattice) < w.derived.travel(planet, best, lattice)) best = q;
        }
        if (best == kNone || w.derived.travel(planet, best, lattice) >= std::numeric_limits<double>::max()) return kNone;  // no route
        near = {best};
    }
    // Nobody is that desperate: not a trip it believes would cost more than it pays.
    const ships::Fleet f = ships::fleet(w, c);
    std::erase_if(near, [&](Id q) {
        const Mission run{.kind = MissionKind::Passenger, .at = planet, .target = q};
        return trip_danger(w, c, f, run) > w.config.passenger.fare * std::max(0.5, w.derived.travel(planet, q, lattice));
    });
    if (near.empty()) return kNone;
    ++w.ledger.errands;
    return post_passenger(w, planet, near, lattice, observer, lattice ? &c : nullptr);
}

namespace {

// The nearest planet a short planet has heard has a surplus of g (a price below base),
// lawful, not under siege and not at war with it, that some hull can reach (MSN-15).
// None if g costs as much there as the planet would pay: no one would bring it.
Id order_source(const World& w, Id planet, Good g, double unit) {
    const Id root = fealty::root_of(w, planet);
    Id best = kNone;
    double best_days = 0, asked = 0;
    for (const PriceFact& f : info::planet_facts(w, planet).prices) {
        const Id q = f.planet;
        const Planet& s = w.planets[at(q)];
        if (q == planet || s.pirate || s.siege != kNone || diplomacy::at_war(w, root, fealty::root_of(w, q))) continue;
        if (f.price[g] >= w.config.goods[g].base_price) continue;
        const double d = any_hull_days(w, planet, q);
        if (d >= kNoRoute) continue;
        if (best == kNone || d < best_days) best = q, best_days = d, asked = f.price[g];
    }
    return asked < unit ? best : kNone;
}

// The order is at the producer, carried or not: its board posts the delivery.
void post_supply(World& w, Id order_id, Observer* observer) {
    const Mission o = w.missions[at(order_id)];
    post(w,
         {.kind = MissionKind::Supply, .level = MissionLevel::Planet, .poster = o.poster, .at = o.target, .target = o.at,
          .base_pay = o.qty * o.unit, .posted = w.now, .expires = w.now + w.config.order.supply_days * kDay, .good = o.good,
          .qty = o.qty, .unit = o.unit},
         observer);
}

// No one took the courier leg in time, or the one who did couldn't go: the order arrives
// anyway, with no one paid to carry it (MSN-15).
void order_arrives(World& w, Id order_id, Observer* observer) {
    w.missions[at(order_id)].state = MissionState::Expired;
    ++w.ledger.orders_auto;
    post_supply(w, order_id, observer);
}

}  // namespace

void post_orders(World& w, Id planet, Observer* observer) {
    Planet& p = w.planets[at(planet)];
    const auto& c = w.config;
    if (p.pirate || p.governor == kNone || p.siege != kNone) return;
    for (Good g : kLifeSupport) {
        if (p.citizens <= 0) return;  // they pay for it (ECO-17)
        const double r = market::reserve(c, p, g);
        if (r <= 0 || p.stock[g] + p.on_order[g] >= c.order.trigger_fill * r) continue;
        const double unit = c.order.price_share * market::price(c, p, g);
        const Id from = order_source(w, planet, g, unit);
        if (from == kNone) continue;
        const double qty = r - p.stock[g] - p.on_order[g];
        const double days = any_hull_days(w, planet, from);
        p.on_order[g] += qty;
        ++w.ledger.orders;
        post(w,
             {.kind = MissionKind::Order, .level = MissionLevel::Planet, .poster = p.governor, .at = planet, .target = from,
              .base_pay = c.order.courier_pay * std::max(0.5, days), .posted = w.now,
              .expires = w.now + static_cast<Time>((c.order.courier_wait_days + days) * kDay), .good = g, .qty = qty,
              .unit = unit},
             observer);
    }
}

Id take_supply(World& w, Id id, Id mid, double qty, Observer* observer) {
    if (w.missions[at(mid)].state != MissionState::Open || qty <= 0) return kNone;
    if (qty < w.missions[at(mid)].qty - 1e-9) {
        // It carries what its hold takes; the rest stays posted for the next merchant.
        Mission rest = w.missions[at(mid)];
        rest.qty -= qty;
        rest.base_pay = rest.qty * rest.unit;
        post(w, rest, observer);
        w.missions[at(mid)].qty = qty;
        w.missions[at(mid)].base_pay = qty * w.missions[at(mid)].unit;
    }
    Mission& m = w.missions[at(mid)];
    m.state = MissionState::Taken;
    m.taker = id;
    m.pay = m.base_pay;
    unpost(w, mid);
    w.characters[at(id)].mission = mid;
    if (observer) observer->log(w.now, "mission.taken", mid, "by " + std::to_string(id));
    start_clock(w, mid);
    return mid;
}

void supply_bought(World& w, Id id, double qty) {
    Character& c = w.characters[at(id)];
    Mission& m = w.missions[at(c.mission)];
    if (qty >= m.qty - 1e-9) return;
    unorder(w, m, m.qty - qty);
    m.qty = qty;
    m.pay = qty * m.unit;
    if (qty > 0) return;
    m.state = MissionState::Expired;  // nothing to be had at its price: given back
    c.mission = kNone;
}

void supply_done(World& w, Id id, double qty, double money, Observer* observer) {
    Character& c = w.characters[at(id)];
    const Id mid = c.mission;
    Mission& m = w.missions[at(mid)];
    unorder(w, m, m.qty);
    m.state = MissionState::Done;
    ++w.ledger.supplies;
    w.ledger.supply_qty += qty;
    w.ledger.supply_paid += money;
    ++w.ledger.issuer_done[at(static_cast<Id>(issuer_of(w, m)))];
    auto& skill = c.skills[skill_of(m.kind)];
    skill = std::min(w.config.skill.max, skill + w.config.skill.gain);
    ++c.missions_done;
    c.reputation += 1;  // REL-7
    opinion::deed(w, m.poster, id, DeedKind::JobDone, observer);
    const Id root = fealty::root_of(w, m.target);
    if (root >= 0 && !w.planets[at(root)].pirate && w.planets[at(root)].governor != m.poster) {
        opinion::deed(w, w.planets[at(root)].governor, id, DeedKind::FactionJob, observer);
    }
    ++w.ledger.missions_done;
    if (observer) observer->log(w.now, "mission.done", mid, "by " + std::to_string(id));
    c.mission = kNone;
}

void planet_weekly(World& w, Id planet, Observer* observer) {
    const Planet& p = w.planets[at(planet)];
    if (p.governor == kNone) return;
    bool patrolling = false;
    Id board_sweep = kNone;
    for (Id m : p.missions) {
        if (border_scout(w.missions[at(m)])) board_sweep = m;
        patrolling = patrolling || w.missions[at(m)].kind == MissionKind::Security;
    }
    const auto& c = w.config;
    const std::vector<Id> enemies = raids::believed_enemies(w, planet);
    if (!enemies.empty()) {
        // Its sworn scout at home has first call, on the sweep on the board if there is
        // one, else on its own, however far the enemy is, at scout.sworn_share of the pay.
        // Otherwise the board gets one, within scout.sweep_reach (INF-9, sweep round).
        const Id own = scout_at_home(w, planet);
        Id mid = board_sweep;
        if (mid == kNone) {
            Mission sweep = plan_sweep(w, planet, enemies, own != kNone ? std::numeric_limits<double>::max() : c.scout.sweep_reach);
            if (sweep.sector != kNone) {
                sweep.base_pay = c.scout.sweep_pay * sweep_length(w, sweep);  // found or not
                mid = post(w, sweep, observer);
            }
        }
        if (own != kNone && mid != kNone) {
            Mission& m = w.missions[at(mid)];
            m.base_pay = c.scout.sworn_share * c.scout.sweep_pay * sweep_length(w, m);
            m.posted = w.now;  // its own: no waiting on the board to grow the pay
            take(w, own, mid, observer);
            ++w.ledger.sworn_sweeps;
        }
    }
    post_passengers(w, planet, observer);
    Facts& known = info::planet_facts(w, planet);
    info::observe_risk(w, known, p.sector);
    const double risk = info::believed_risk(known, p.sector);
    // A root's standing bounty on its territory (MSN-10), posted by one planet of each
    // sector, and not while someone is already out there.
    if (c.hunt.enabled && risk >= c.hunt.risk_post && !p.pirate) {
        Id first = kNone;
        for (Id q : w.map.systems[at(p.system)].planets) {
            if (!w.planets[at(q)].pirate && (first == kNone || q < first)) first = q;
        }
        if (first == planet) {
            hunt_fleet(w, planet, p.sector, risk, observer);  // PIR-23
            if (!hunted(w, planet, p.sector)) post_hunt(w, planet, p.sector, risk, false, observer);
        }
    }
    if (!patrolling && risk >= c.security.risk_post) {
        post(w,
             {.kind = MissionKind::Security, .level = MissionLevel::Planet, .poster = p.governor, .at = planet, .target = planet,
              .base_pay = c.security.pay * static_cast<double>(c.security.days), .min_combat = c.scout.min_combat,
              .posted = w.now, .expires = w.now + 7 * kDay, .sortie = true},
             observer);
    }
}

void post_hunt(World& w, Id planet, Id sector, double risk, bool authority, Observer* observer) {
    const auto& h = w.config.hunt;
    const Id payer = authority ? planet : fealty::root_of(w, planet);
    if (payer < 0 || w.planets[at(payer)].governor == kNone) return;
    const bool named = w.rng[Stream::Missions].chance(h.named_share);
    const std::int64_t kills = named ? 1 : std::clamp<std::int64_t>(static_cast<std::int64_t>(std::ceil(risk)), 1, h.kills);
    const double power = h.power * std::min(risk, h.risk_max) * (named ? h.named_power : 1);
    post(w,
         {.kind = MissionKind::Hunt, .level = MissionLevel::Planet, .poster = w.planets[at(payer)].governor, .at = planet,
          .target = planet, .base_pay = h.pay * std::min(risk, h.risk_max) * (named ? h.named_pay : static_cast<double>(kills)),
          .min_combat = h.odds * power, .posted = w.now, .expires = w.now + 7 * kDay, .sortie = true, .authority = authority,
          .sector = sector, .kills = kills, .power = power, .named = named},
         observer);
    ++w.ledger.hunts_posted[authority ? 1 : 0];
    w.ledger.hunts_named += named;
}

bool hunted(const World& w, Id planet, Id sector) {
    for (Id m : w.planets[at(planet)].missions) {
        if (bounty(w.missions[at(m)]) && w.missions[at(m)].quarry == kNone && w.missions[at(m)].sector == sector) return true;
    }
    for (const Character& c : w.characters) {
        if (!c.alive || c.activity != Activity::Patrolling || c.mission == kNone) continue;
        const Mission& m = w.missions[at(c.mission)];
        if (m.quarry != kNone) continue;  // after one fleet, not the rest
        if ((bounty(m) ? m.sector : w.planets[at(m.at)].sector) == sector) return true;
    }
    return false;
}

Id wanted(const World& w, Id sector) {
    const SectorRisk& s = w.risk[at(sector)];
    if (s.raider == kNone || w.now - s.raided > static_cast<Time>(w.config.hunt.fleet_days * kDay)) return kNone;
    const Character& c = w.characters[at(s.raider)];
    return c.alive && c.pirate ? s.raider : kNone;
}

void hunt_fleet(World& w, Id planet, Id sector, double risk, Observer* observer) {
    const auto& h = w.config.hunt;
    const Id root = fealty::root_of(w, planet), quarry = wanted(w, sector);
    if (risk < h.fleet_risk || quarry == kNone || root < 0 || w.planets[at(root)].governor == kNone) return;
    // One hunt a faction for the same fleet.
    const auto after = [&](const Mission& m) { return m.quarry == quarry && fealty::root_of(w, m.at) == root; };
    for (const Planet& p : w.planets) {
        for (Id m : p.missions) {
            if (after(w.missions[at(m)])) return;
        }
    }
    for (const Character& c : w.characters) {
        if (c.alive && c.mission != kNone && after(w.missions[at(c.mission)])) return;
    }
    // It's known by its best fleet (PIR-18).
    double strength = ships::fleet(w, w.characters[at(quarry)]).combat, worth = 0, known = 0;
    for (Id v : w.characters[at(quarry)].known_fleet) known += w.map.variants[at(v)].combat, worth += w.map.variants[at(v)].price;
    strength = std::max(strength, known);
    if (strength <= 0) return;
    const double need = h.odds * strength;
    // The commanders at home nearest the sector, till together they're strong enough. A planet
    // under siege, or with an army seen coming, keeps its own.
    const Sector& s = w.map.sectors[at(sector)];
    std::vector<std::pair<double, Id>> near;
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        const Planet& p = w.planets[at(q)];
        const double days = std::hypot(p.x - s.x, p.y - s.y) / w.config.travel.space_speed;
        if (p.siege != kNone || p.governor == kNone || days > h.reach_days || fealty::root_of(w, q) != root) continue;
        const auto& seen = info::planet_facts(std::as_const(w), q).sightings;
        if (std::any_of(seen.begin(), seen.end(), [&](const Sighting& x) {
                return x.target == q && x.time >= w.now - w.config.scout.threat_days * kDay;
            })) {
            continue;
        }
        for (Id k : w.characters[at(p.governor)].contracts) {
            const Contract& ct = w.contracts[at(k)];
            if (!ct.alive || ct.kind != ContractKind::Service || ct.employer != p.governor || ct.loan != kNone) continue;
            const Character& c = w.characters[at(ct.employee)];
            if (c.activity != Activity::Serving || c.planet != q || c.mission != kNone || c.army != kNone || c.battle != kNone) continue;
            if (ships::fleet(w, c).combat >= w.config.scout.min_combat) near.emplace_back(days, ct.employee);
        }
    }
    std::sort(near.begin(), near.end());
    double power = 0;
    std::size_t n = 0;
    while (n < near.size() && power < need) power += ships::fleet(w, w.characters[at(near[n++].second)]).combat;
    const double pot = h.fleet_share * worth;
    const auto job = [&](Id from, double pay, double least) {
        return post(w,
                    {.kind = MissionKind::Hunt, .level = MissionLevel::Planet, .poster = w.planets[at(root)].governor, .at = from,
                     .target = from, .base_pay = pay, .min_combat = least, .posted = w.now, .expires = w.now + 7 * kDay, .sortie = true,
                     .unit = worth, .sector = sector, .kills = h.kills, .power = strength, .quarry = quarry},
                    observer);
    };
    if (power < need) {
        job(planet, pot, need);
        ++w.ledger.fleet_bounties;
        return;
    }
    // They meet at the nearest one's planet, and set off from there so that the slowest gets
    // to the sector no later than the rest.
    const Planet& meet = w.planets[at(w.characters[at(near.front().second)].planet)];
    const auto days_there = [&](Id id) {
        const Character& c = w.characters[at(id)];
        const Planet& p = w.planets[at(c.planet)];
        return (std::hypot(meet.x - p.x, meet.y - p.y) + std::hypot(s.x - meet.x, s.y - meet.y)) / std::max(1e-9, ships::fleet(w, c).speed);
    };
    double last = 0;
    for (std::size_t i = 0; i < n; ++i) last = std::max(last, days_there(near[i].second));
    for (std::size_t i = 0; i < n; ++i) {
        const Id id = near[i].second;
        const Muster muster{.x = meet.x, .y = meet.y, .wait = last - days_there(id)};
        take(w, id, job(w.characters[at(id)].planet, pot * ships::fleet(w, w.characters[at(id)]).combat / power, 0), observer, &muster);
    }
    ++w.ledger.parties;
    w.ledger.party_members += static_cast<std::int64_t>(n);
    if (observer) observer->log(w.now, "hunt.party", quarry, std::to_string(n) + " from " + std::to_string(root) + " to " + std::to_string(sector));
}

namespace {

// A hunter on its way or on station, not in a fight.
bool hunting(const World& w, const Character& c, Id quarry) {
    return c.alive && c.mission != kNone && c.planet == kNone && c.battle == kNone && !c.route.empty() && c.activity == Activity::Patrolling &&
           w.missions[at(c.mission)].quarry == quarry && !w.missions[at(c.mission)].caught;
}

// Not while it waits for the others at the meeting place, or to set off with them: the
// station is the leg before the way home.
bool on_station(const Character& c) { return c.route[at(c.leg)].wait > 0 && at(c.leg) + 2 == c.route.size(); }

}  // namespace

void track(World& w, Id id, double days) {
    const auto& h = w.config.hunt;
    const Character& c = w.characters[at(id)];
    if (c.mission == kNone || w.missions[at(c.mission)].quarry == kNone) return;
    const Mission m = w.missions[at(c.mission)];
    if (!hunting(w, c, m.quarry) || !on_station(c)) return;
    const Character& q = w.characters[at(m.quarry)];
    if (!q.alive || q.planet != kNone || q.route.empty() || q.battle != kNone) return;
    // Where it's making for, or waiting.
    const Leg& l = q.route[at(q.leg)];
    const auto [x, y] = move::position(w, c);
    const double gap = std::hypot(l.x1 - x, l.y1 - y);
    if (l.kind != LegKind::Space || gap <= w.config.space.detect_range || gap > h.track) return;
    if (!w.rng[Stream::Missions].chance(1 - std::exp(-h.find * days))) return;
    const double hx = l.x1, hy = l.y1;
    const Id root = fealty::root_of(w, m.at);
    std::vector<Id> all;
    for (Id o = 0; o < static_cast<Id>(w.characters.size()); ++o) {
        const Character& f = w.characters[at(o)];
        if (hunting(w, f, m.quarry) && on_station(f) && fealty::root_of(w, w.missions[at(f.mission)].at) == root) all.push_back(o);
    }
    // Only if those here would stand against it together, and so as to get there together.
    if (!combat::would_engage(w, all, {m.quarry}, hx, hy)) return;
    const auto days_there = [&](Id o) {
        const auto [fx, fy] = move::position(w, w.characters[at(o)]);
        return std::hypot(hx - fx, hy - fy) / std::max(1e-9, ships::fleet(w, w.characters[at(o)]).speed);
    };
    double last = 0;
    for (Id o : all) last = std::max(last, days_there(o));
    for (Id o : all) {
        move::divert(w, o, hx, hy, static_cast<Time>(h.days * kDay), w.missions[at(w.characters[at(o)].mission)].at,
                     static_cast<Time>((last - days_there(o)) * kDay));
    }
}

std::vector<Id> party(const World& w, Id id, double x, double y, double range) {
    std::vector<Id> out{id};
    const Id mid = w.characters[at(id)].mission;
    if (mid == kNone || w.missions[at(mid)].quarry == kNone) return out;
    const Id root = fealty::root_of(w, w.missions[at(mid)].at);
    for (Id o = 0; o < static_cast<Id>(w.characters.size()); ++o) {
        const Character& f = w.characters[at(o)];
        if (o == id || !hunting(w, f, w.missions[at(mid)].quarry) || fealty::root_of(w, w.missions[at(f.mission)].at) != root) continue;
        const auto [fx, fy] = move::position(w, f);
        if (std::hypot(fx - x, fy - y) <= range) out.push_back(o);
    }
    return out;
}

namespace {

// Everyone of the factions whose hunters fought this pirate there.
template <class F>
bool each_hunter(World& w, Id pirate, Id battle, F f) {
    std::vector<Id> roots;
    for (const Character& c : w.characters) {
        if (c.alive && c.battle == battle && c.mission != kNone && w.missions[at(c.mission)].quarry == pirate) {
            roots.push_back(fealty::root_of(w, w.missions[at(c.mission)].at));
        }
    }
    if (roots.empty()) return false;
    for (Id o = 0; o < static_cast<Id>(w.characters.size()); ++o) {
        const Character& c = w.characters[at(o)];
        // The player's pay is for what they destroy themselves (player_hit).
        if (!c.alive || is_player(w, o) || c.mission == kNone || w.missions[at(c.mission)].quarry != pirate) continue;
        if (std::find(roots.begin(), roots.end(), fealty::root_of(w, w.missions[at(c.mission)].at)) != roots.end()) f(o);
    }
    return true;
}

}  // namespace

namespace {

// The hunt a player is on for this pirate, if they're on one.
Mission* players_hunt(World& w, Id who, Id pirate) {
    if (!is_player(w, who) || w.characters[at(who)].mission == kNone) return nullptr;
    Mission& m = w.missions[at(w.characters[at(who)].mission)];
    return m.quarry == pirate && m.state == MissionState::Taken ? &m : nullptr;
}

}  // namespace

void player_hit(World& w, Id who, Id pirate, double worth) {
    if (Mission* m = players_hunt(w, who, pirate)) m->dealt += worth;
}

void fleet_lost(World& w, Id pirate, Observer* observer) {
    for (std::size_t i = 0; i < w.players.size(); ++i) {  // every player who was hunting it
        const Id who = w.players[i].character;
        Mission* m = players_hunt(w, who, pirate);
        if (!m) continue;
        m->progress = 1;  // nothing left to hunt: paid for what they did, or it's over with no hard feelings
        if (m->dealt <= 0) {
            const Id mid = w.characters[at(who)].mission;
            m->state = MissionState::Expired;
            contracts::end(w, contracts::for_mission(w, who, mid));
            w.characters[at(who)].mission = kNone;
        }
    }
    const Id battle = w.characters[at(pirate)].battle;
    if (battle == kNone) return;
    if (!each_hunter(w, pirate, battle, [&](Id o) {
            w.missions[at(w.characters[at(o)].mission)].caught = true;
            move::cut_hold(w, o);  // home
        })) {
        return;
    }
    ++w.ledger.fleets_caught;
    if (observer) observer->log(w.now, "hunt.caught", pirate, "");
}

void fleet_hit(World& w, Id pirate, double worth) {
    const Id battle = w.characters[at(pirate)].battle;
    if (battle == kNone) return;
    each_hunter(w, pirate, battle, [&](Id o) { w.missions[at(w.characters[at(o)].mission)].dealt += worth; });
}

bool hunt(World& w, Id id, Observer* observer) {
    const Id mid = w.characters[at(id)].mission;
    if (mid == kNone || !bounty(w.missions[at(mid)]) || !w.missions[at(mid)].outbound) return true;
    Mission& m = w.missions[at(mid)];
    if (m.quarry != kNone) return true;  // it meets a real fleet or none (PIR-23)
    m.outbound = false;
    w.ledger.hunt_days += station_days(w, m);
    double carried = 0;
    for (std::int64_t k = 0; k < m.kills; ++k) {
        if (!combat::fight_spawned(w, id, m.power, carried, observer)) {
            if (w.characters[at(id)].ships.empty()) return false;  // failed as the fleet was lost
            fail(w, mid, observer, false, "driven off");  // driven off: it goes home with nothing
            return true;
        }
        ++w.ledger.hunt_kills;
    }
    return true;
}

bool post_alarm(World& w, Id planet, Observer* observer) {
    const Planet& p = w.planets[at(planet)];
    if (p.governor == kNone || p.pirate) return false;
    for (Id m : p.missions) {
        if (w.missions[at(m)].alarm) return false;
    }
    const auto& s = w.config.security;
    post(w,
         {.kind = MissionKind::Security, .level = MissionLevel::Planet, .poster = p.governor, .at = planet, .target = planet,
          .base_pay = s.alarm_pay, .min_combat = w.config.scout.min_combat, .posted = w.now,
          .expires = w.now + 7 * kDay, .sortie = true, .alarm = true},
         observer);
    ++w.ledger.alarms;
    return true;
}

bool post_clearing(World& w, Id planet, Observer* observer) {
    for (Id m : w.planets[at(planet)].missions) {
        if (w.missions[at(m)].authority && !bounty(w.missions[at(m)])) return false;
    }
    const auto& a = w.config.authority;
    post(w,
         {.kind = MissionKind::Security, .level = MissionLevel::Planet, .poster = w.planets[at(planet)].governor, .at = planet,
          .target = planet, .base_pay = a.pay * static_cast<double>(a.clear_days), .min_combat = w.config.scout.min_combat,
          .posted = w.now, .expires = w.now + 7 * kDay, .sortie = true, .authority = true},
         observer);
    ++w.ledger.authority_contracts;
    return true;
}

double asking(const World& w, const Mission& m) {
    if (spies::job(m)) return m.base_pay;  // set aside when posted (SYS-17)
    if (m.alarm) return m.base_pay;        // a flat fee to reopen the gate (WLD-9)
    const double waited = static_cast<double>(w.now - m.posted) / kDay;
    return m.base_pay * (1 + w.config.mission.pay_growth * waited);
}

double pay_now(const World& w, const Mission& m) {
    const double pay = asking(w, m);
    return salaried(m) ? std::clamp(pay, 0.0, std::max(0.0, w.planets[at(m.at)].treasury)) : pay;
}

const char* why_not(const World& w, Id id, const Mission& m) {
    const Character& c = w.characters[at(id)];
    if ((c.governs != kNone && !is_player(w, id)) || c.pirate) return "Not open to you";  // the player goes on working (CHR-24)
    if (c.ships.empty()) return "You have no ship";
    if (c.cargo_qty > 0) return "Needs an empty hold";
    const ships::Fleet f = ships::fleet(w, c);
    if (supply(m)) return "A delivery";  // merchants weigh it as a trip (MSN-15)
    if (f.combat < m.min_combat) return "Needs a stronger ship";
    if (f.cargo < m.min_cargo) return "Needs a bigger hold";
    // Only passenger runs are for a hull without a Lattice Drive (TRD-18, MSN-13).
    // and a supply order's courier leg, if open space gets it there (MSN-15).
    // Nor does a trading house mind how its load gets there (TRD-20), nor anyone about a message or a look at a market
    // that the Lattice would be no quicker for (INF-8, INF-9).
    const bool near = (m.kind == MissionKind::Courier || (m.kind == MissionKind::Scout && !border_scout(m))) && local(w, m.at, m.target);
    if (!f.lattice_drive && !near && !passenger(m) && !bounty(m) && !border_scout(m) && !((order(m) || charter(m)) && w.derived.travel(m.at, m.target, false) < kNoRoute)) {
        return "Needs a Lattice Drive";
    }
    // A named pirate goes to a hunter the issuer knows (MSN-3, MSN-10).
    if (m.named && (m.authority ? c.authority_opinion : opinion::standing(w, fealty::root_of(w, m.at), id)) < w.config.hunt.named_opinion) {
        return "Needs a better reputation";
    }
    // Passenger runs are for the bottom rung: one shuttle, heavy or not (MSN-13).
    // A migrant run is for anyone with a hold (MSN-16), by open space without a drive.
    if (migrants(m) && f.cargo <= 0) return "Needs a hold";
    if (migrants(m) && !f.lattice_drive && w.derived.travel(m.at, m.target, false) >= kNoRoute) return "Needs a Lattice Drive";
    if (passenger(m) && !migrants(m) && (c.ships.size() != 1 || !shuttle(w.map.variants[at(c.ships[0])].cls))) return "Shuttles only";
    // A courier run carries the faction's news (INF-16): it goes to those it trusts (REL-5).
    if (m.kind == MissionKind::Courier &&
        opinion::standing(w, fealty::root_of(w, m.at), id) < w.config.mission.courier_standing) {
        return "They don't trust you yet";
    }
    // A spy job is for an independent under no contract: its cover is that it's nobody's
    // (INF-13).
    if (spies::job(m) && (chars::faction_of(w, c) != kNone || !c.contracts.empty())) return "Independents only";
    if (m.level == MissionLevel::Faction) {
        const Id faction = chars::faction_of(w, c);
        if (faction == kNone || faction != fealty::root_of(w, m.at)) return "Faction members only";  // INF-10
    }
    return nullptr;
}

bool qualifies(const World& w, Id id, const Mission& m) { return why_not(w, id, m) == nullptr; }

Offer best_offer(const World& w, Id id) {
    Offer best;
    const Character& c = w.characters[at(id)];
    if (c.planet == kNone) return best;
    const ships::Fleet f = ships::fleet(w, c);
    for (Id mid : w.planets[at(c.planet)].missions) {
        const Mission& m = w.missions[at(mid)];
        if (m.state != MissionState::Open || !qualifies(w, id, m)) continue;
        if (supply(m)) continue;  // a merchant weighs a delivery as a trip (MSN-15)
        const bool back = !one_way(m);
        const double out = bounty(m) ? 2 * hunt_distance(w, m) / std::max(1e-9, f.speed) : 0;
        const double travel = move::trip_days(w, c, m.at, m.target) + (back ? move::trip_days(w, c, m.target, m.at) : 0) + out;
        const double answer = m.alarm                ? alarm_days(w, f, m)
                              : border_scout(m)      ? sweep_length(w, m) / std::max(1e-9, f.speed)  // the whole loop
                                                     : -1;
        const double days = std::max(answer >= 0 ? answer : travel + station_days(w, m), 1.0 / 24);
        if (days > time_allowed(w, m)) continue;  // it has waited too long for a fleet this slow
        const double wear = bounty(m) ? hunt_wear(w, c, f, m) : 0;
        const double fuel = border_scout(m) ? 0  // no Lattice in a sweep
                            : move::fuel_cost(w, c, m.at, m.target) + (back ? move::fuel_cost(w, c, m.target, m.at) : 0);
        const double skill = c.skills[skill_of(m.kind)];
        const double fee = pay_now(w, m) * (charter(m) ? charter_share(w, m, f.cargo) : 1);
        const double score = (fee / days) * (1 + w.config.skill.bonus * skill) - f.run_cost - (fuel + wear + trip_danger(w, c, f, m)) / days;
        if (score > best.score) best = {mid, score};
    }
    return best;
}

void take(World& w, Id id, Id mid, Observer* observer, const Muster* muster) {
    Mission& m = w.missions[at(mid)];
    m.state = MissionState::Taken;
    m.taker = id;
    m.pay = pay_now(w, m);
    set_aside(w, m);
    unpost(w, mid);
    if (contracted(m)) contracts::sign(w, contract_kind(m.kind), m.poster, id, m.pay, 0, mid);
    // A hired patrol is told whom its employer is at war with (alarm round).
    if (contract_kind(m.kind) == ContractKind::Security && !m.authority) {
        info::merge_dips(w.characters[at(id)].facts, info::planet_facts(std::as_const(w), m.at));
    }
    if (m.kind == MissionKind::Courier) m.packet = info::planet_facts(w, m.at);
    if (spies::job(m)) ++w.ledger.spies_hired;
    Character& c = w.characters[at(id)];
    c.mission = mid;
    c.activity = m.kind == MissionKind::Security || bounty(m) ? Activity::Patrolling : Activity::Mission;
    if (observer) observer->log(w.now, "mission.taken", mid, "by " + std::to_string(id));
    bool going = false, empty = false;
    if (migrants(m)) {
        // As many as fit go aboard, with their share of what their people have (MSN-16).
        Planet& home = w.planets[at(m.at)];
        m.qty = home.siege != kNone ? 0 : std::min({m.qty, ships::fleet(w, c).cargo * w.config.migrate.per_ton, home.waiting, home.population / 2});
        const double money = home.population > 0 ? home.citizens * m.qty / home.population : 0;
        home.citizens -= money;
        home.population -= m.qty;
        home.waiting = std::max(0.0, home.waiting - m.qty);
        carry(w, m, money);
        empty = m.qty <= 0;  // a siege keeps them in, or they thought better of it
    }
    if (charter(m)) {
        m.packet = info::planet_facts(std::as_const(w), m.at);  // what its steward knows goes along
        m.pay *= charter_share(w, m, ships::fleet(w, c).cargo);
        empty = !load_charter(w, id, m);
        if (!empty) {
            ++w.ledger.charters;
            if (!is_player(w, id)) escorts::consider(w, id, observer);  // whom the player hires is up to them
        }
    }
    if (empty) {
        // Nothing left to go for: given back below.
    } else if (bounty(m)) {
        // Out to the middle of the sector, on station, and back, all in open space.
        const Planet& p = w.planets[at(m.at)];
        const Sector& s = w.map.sectors[at(m.sector)];
        // A party meets first, and goes on so as to get there together (PIR-23).
        std::vector<Leg> legs;
        double x = p.x, y = p.y;
        if (muster != nullptr) {
            legs.push_back({.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = muster->x, .y1 = muster->y});
            x = muster->x, y = muster->y;
            legs.push_back({.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = x, .y1 = y, .wait = static_cast<Time>(muster->wait * kDay)});
        }
        legs.push_back({.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = s.x, .y1 = s.y});
        legs.push_back({.kind = LegKind::Space, .x0 = s.x, .y0 = s.y, .x1 = s.x, .y1 = s.y,
                        .wait = static_cast<Time>(station_days(w, m) * kDay)});
        legs.push_back({.kind = LegKind::Space, .x0 = s.x, .y0 = s.y, .x1 = p.x, .y1 = p.y, .to_planet = m.at});
        going = move::start_route(w, id, std::move(legs));
    } else if (border_scout(m)) {
        going = move::start_route(w, id, sweep_legs(w, m));
        m.outbound = false;
    } else if (m.sortie) {
        // Out and back without landing: a raid holds half a day off the target, a patrol
        // security.days over its own space.
        const Time hold = m.kind != MissionKind::Security ? kDay / 2
                          : m.alarm                        ? w.config.security.alarm_days * kDay
                          : m.authority                    ? w.config.authority.clear_days * kDay
                                                           : w.config.security.days * kDay;
        going = move::start_route(w, id, move::sortie(w, chars::faction_of(w, c), m.at, m.target, w.config.raid.standoff, hold, move::uses_lattice(w, c)));
        m.outbound = false;
    } else {
        going = move::travel_to(w, id, m.target);
    }
    if (!going) {
        // Unreachable: give it back.
        m.state = MissionState::Expired;
        refund(w, m);
        give_back(w, m);
        unbook(w, m);
        if (charter(m)) {
            escorts::finish(w, id, observer);
            Planet& home = w.planets[at(m.at)];
            home.treasury += land(w, m);
            if (c.cargo_qty > 0) home.stock[c.cargo_good] += c.cargo_qty;
            c.cargo_qty = 0, c.cargo_cost = 0, c.cargo_good = kGoodCount;
        } else if (migrants(m)) {
            Planet& home = w.planets[at(m.at)];
            home.population += m.qty;
            home.citizens += land(w, m);
        }
        if (contracted(m)) contracts::end(w, contracts::for_mission(w, id, mid));
        c.mission = kNone;
        c.activity = Activity::Idle;
        chars::wake(w, id, w.now + kDay);
        if (order(w.missions[at(mid)])) order_arrives(w, mid, observer);
        return;
    }
    start_clock(w, mid);
    if (muster != nullptr) {
        // The way round by the meeting place, and the wait there, are on the faction.
        const Planet& p = w.planets[at(m.at)];
        const double extra = muster->wait + 2 * std::hypot(muster->x - p.x, muster->y - p.y) / w.config.travel.space_speed;
        m.deadline += static_cast<Time>(w.config.mission.deadline_mult * extra * kDay);
        w.events.push({.time = m.deadline, .kind = EventKind::MissionDeadline, .record = mid});
    }
}

void arrived(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    Mission& m = w.missions[at(c.mission)];
    if (order(m)) {
        if (c.planet != m.target) {
            if (!move::travel_to(w, id, m.target)) chars::wake(w, id, w.now + kDay);
            return;
        }
        // The order is delivered: the issuer pays the courier, and the producer's board
        // posts the delivery (MSN-15).
        const Id mid = c.mission;
        m.state = MissionState::Done;
        settle(w, m);
        const auto who = static_cast<std::size_t>(issuer_of(w, m));
        w.ledger.issuer_spend[who] += m.pay;
        ++w.ledger.issuer_done[who];
        w.ledger.order_fees += m.pay;
        ++w.ledger.orders_carried;
        chars::earn_pay(w, id, m.pay, false);
        auto& skill = c.skills[skill_of(m.kind)];
        skill = std::min(w.config.skill.max, skill + w.config.skill.gain);
        ++c.missions_done;
        c.reputation += 1;  // REL-7
        opinion::deed(w, m.poster, id, DeedKind::JobDone, observer);
        const Id root = fealty::root_of(w, m.at);
        if (root >= 0 && !w.planets[at(root)].pirate && w.planets[at(root)].governor != m.poster) {
            opinion::deed(w, w.planets[at(root)].governor, id, DeedKind::FactionJob, observer);
        }
        ++w.ledger.missions_done;
        if (observer) observer->log(w.now, "mission.done", mid, "by " + std::to_string(id));
        c.mission = kNone;
        c.activity = Activity::Idle;
        c.idle_since = w.now;
        chars::wake(w, id, w.now);
        post_supply(w, mid, observer);
        return;
    }
    if (passenger(m)) {
        if (c.planet != m.target) {
            if (!move::travel_to(w, id, m.target)) chars::wake(w, id, w.now + kDay);
            return;
        }
        // Delivered: the fare is free money (MSN-5, MSN-13). No issuer, so no reputation;
        // the courier skill grows, and the faction it was posted in counts it as a small
        // job (REL-5): the way into its work.
        m.state = MissionState::Done;
        if (migrants(m)) {
            Planet& there = w.planets[at(m.target)];
            there.population += m.qty;
            there.citizens += land(w, m);
            w.ledger.migrants += m.qty;
            ++w.ledger.migrant_runs;
        }
        const Id root = fealty::root_of(w, m.at);
        if (root >= 0 && !w.planets[at(root)].pirate) {
            opinion::deed(w, w.planets[at(root)].governor, id, DeedKind::FactionJob, observer);
        }
        w.ledger.passenger_fares += m.pay;
        w.ledger.free_money += m.pay;
        ++w.ledger.passenger_runs;
        chars::earn_pay(w, id, m.pay, false);
        auto& skill = c.skills[skill_of(m.kind)];
        skill = std::min(w.config.skill.max, skill + w.config.skill.gain);
        ++c.missions_done;
        ++w.ledger.missions_done;
        if (observer) observer->log(w.now, "mission.done", c.mission, "by " + std::to_string(id));
        c.mission = kNone;
        c.activity = Activity::Idle;
        c.idle_since = w.now;
        chars::wake(w, id, w.now);
        return;
    }
    if (m.outbound && c.planet == m.target && spies::job(m)) {
        if (spies::at_target(w, id, observer)) return;  // caught: the job failed
        m.outbound = false;
        if (move::travel_to(w, id, m.at)) return;
    }
    if (m.outbound && c.planet == m.target && charter(m)) {
        trade_charter(w, id, m);
        info::observe_market(w, m.packet, c.planet);  // its steward hears what things fetch there
        if (c.cargo_qty > 0 && c.cargo_good != m.back) {
            // It wasn't buying, which is news too, and the captain looks for someone who is,
            // as a merchant does (ECO-17).
            info::refused(m.packet, c.planet, c.cargo_good);
            const Id next = m.stops < w.config.house.stops ? merchant::next_buyer(w, id, m.packet, m.at) : kNone;
            if (next != kNone && move::travel_to(w, id, next)) {
                m.target = next;
                m.back = kGoodCount;  // the steward's list was for the first place
                m.deadline += static_cast<Time>(w.config.mission.deadline_mult * reference_days(w, m) * kDay);
                w.events.push({.time = m.deadline, .kind = EventKind::MissionDeadline, .record = c.mission});
                return;
            }
        }
        m.outbound = false;
        if (move::travel_to(w, id, m.at)) return;
    }
    if (m.outbound && c.planet == m.target) {
        if (m.kind == MissionKind::Courier) {
            Facts& there = info::planet_facts(w, m.target);
            info::merge_into(there, m.packet);
            m.packet = there;
        } else {
            // A scout looks over the whole system it was sent to.
            for (Id p : w.map.systems[at(w.planets[at(m.target)].system)].planets) info::observe_market(w, m.packet, p);
            info::merge_into(c.facts, m.packet);
        }
        m.outbound = false;
        if (move::travel_to(w, id, m.at)) return;
    }
    if (c.planet != m.at) {
        if (!move::travel_to(w, id, m.at)) chars::wake(w, id, w.now + kDay);
        return;
    }
    // An alarm's job is the gate (WLD-9): home with it still dark, the patrol failed.
    if (m.alarm) {
        const Id node = gates::held_by(w, m.at);
        if (node != kNone && w.gates[at(node)].dark != kNever) {
            fail(w, c.mission, observer, false, "gate still dark");
            return;
        }
    }
    // A hunt for a fleet is paid by how much of it they destroyed, all of it in full (PIR-23).
    if (m.quarry != kNone && !m.caught) {
        if (m.dealt <= 0) {
            fail(w, c.mission, observer, false, "fleet not caught");
            return;
        }
        m.pay *= std::min(1.0, m.dealt / std::max(1.0, m.unit));
    }
    // Home: deliver, and get paid (REL-8: the contract ends with the job). A sweep is paid
    // the same, found or not (INF-9, sweep round).
    if (border_scout(m)) w.ledger.scout_news += enemy_armies(w, m);
    info::merge_into(info::planet_facts(w, m.at), m.packet);
    threats::check(w, m.at, observer);
    m.packet = {};
    m.state = MissionState::Done;
    const bool tallied = bounty(m) && !m.authority;
    if (tallied) {
        // Its root pays, with its other bounties (MIL-18).
        const Id payer = fealty::root_of(w, m.at);
        if (payer >= 0) prizes::owe(w, payer, id, m.pay);
    } else if (m.authority) {
        w.authority.treasury -= m.pay;  // FAC-14: the Authority's mercenaries
        c.authority_opinion += w.config.authority.opinion_per_job;
    } else if (charter(m)) {
        escorts::finish(w, id, observer);
        end_charter(w, id, m, observer);
        unbook(w, m);
    } else if (spies::job(m)) {
        merchant::sell_here(w, id);  // its cover cargo
        w.ledger.spy_pay += m.pay;   // set aside when posted (SYS-17)
        w.ledger.in_transit -= m.pay;
    } else {
        settle(w, m);
    }
    const auto who = static_cast<std::size_t>(issuer_of(w, m));
    w.ledger.issuer_spend[who] += m.pay;
    ++w.ledger.issuer_done[who];
    if (!tallied) chars::earn_pay(w, id, m.pay, m.kind != MissionKind::Courier && !spies::job(m) && !charter(m));
    if (bounty(m)) {
        ++w.ledger.hunts_done[m.authority ? 1 : 0];
        w.ledger.hunt_pay += m.pay;
    }
    if (m.kind == MissionKind::Security) ++w.ledger.patrols;
    auto& skill = c.skills[skill_of(m.kind)];
    skill = std::min(w.config.skill.max, skill + w.config.skill.gain);
    ++c.missions_done;
    c.reputation += 1;  // REL-7: grows with missions completed (OPN-11)
    if (contracted(m)) contracts::end(w, contracts::for_mission(w, id, c.mission));
    opinion::deed(w, m.poster, id, DeedKind::JobDone, observer);  // REL-3: a job done well under contract
    // Work for one of a faction's planets is work for the faction: its standing grows too
    // (REL-5), a little.
    const Id root = fealty::root_of(w, m.at);
    if (root >= 0 && !w.planets[at(root)].pirate && w.planets[at(root)].governor != m.poster) {
        opinion::deed(w, w.planets[at(root)].governor, id, DeedKind::FactionJob, observer);
    }
    ++w.ledger.missions_done;
    if (observer) observer->log(w.now, "mission.done", c.mission, "by " + std::to_string(id));
    c.mission = kNone;
    c.activity = Activity::Idle;
    c.idle_since = w.now;
    chars::wake(w, id, w.now);
}

void expire(World& w, Id mid, Observer* observer) {
    Mission& m = w.missions[at(mid)];
    if (m.state != MissionState::Open) return;
    m.state = MissionState::Expired;
    unpost(w, mid);
    ++w.ledger.missions_expired;
    if (observer) observer->log(w.now, "mission.expired", mid, "");
    refund(w, m);
    unbook(w, m);
    if (m.kind == MissionKind::Courier) info::send_courier(w, m.target);
    if (supply(m)) unorder(w, m, m.qty);  // no one would carry it: the planet may order again
    if (order(m)) order_arrives(w, mid, observer);  // last: it posts, which moves the missions
}

bool border_scout(const Mission& m) { return m.kind == MissionKind::Scout && m.sortie; }

void scout_saw(World& w, Id id, const Sighting& s) {
    const Character& c = w.characters[at(id)];
    if (c.mission == kNone || !border_scout(w.missions[at(c.mission)])) return;
    const Id home = w.missions[at(c.mission)].at;
    if (s.army == kNone || s.faction == kNone || !diplomacy::at_war(w, fealty::root_of(w, home), s.faction)) return;
    if (is_player(w, id)) {
        w.missions[at(c.mission)].progress = 2;  // it has what it went for, and may go home
        return;
    }
    // On its last leg it's already going straight home.
    if (c.planet != kNone || c.route.empty() || c.leg + 1 >= static_cast<std::int32_t>(c.route.size())) return;
    move::head_home(w, id, home);
    ++w.ledger.sweeps_cut;
}

std::int64_t enemy_armies(const World& w, const Mission& m) {
    const Id root = fealty::root_of(w, m.at);
    std::int64_t n = 0;
    for (const Sighting& s : m.packet.sightings) {
        if (s.army != kNone && s.faction != kNone && diplomacy::at_war(w, root, s.faction)) ++n;
    }
    return n;
}

bool send_own(World& w, Id planet, Observer* observer) {
    Id alarm = kNone;
    for (Id mid : w.planets[at(planet)].missions) {
        const Mission& m = w.missions[at(mid)];
        if (m.alarm && m.state == MissionState::Open) alarm = mid;
    }
    if (alarm == kNone || w.now - w.missions[at(alarm)].posted < static_cast<Time>(w.config.security.alarm_send_days * kDay)) return false;
    // Its strongest sworn commander (or sworn scout, sweep round) at home goes; its stipend is its pay.
    const Id gov = w.planets[at(planet)].governor;
    if (gov == kNone) return false;
    Id best = kNone;
    double strongest = 0;
    for (Id k : w.characters[at(gov)].contracts) {
        const Contract& ct = w.contracts[at(k)];
        const bool sworn = ct.kind == ContractKind::Service || (ct.kind == ContractKind::Scout && ct.period > 0);  // a sworn scout too
        if (!ct.alive || !sworn || ct.employer != gov) continue;
        const Character& c = w.characters[at(ct.employee)];
        if (c.activity != Activity::Serving || c.planet != planet || c.mission != kNone || c.army != kNone || c.battle != kNone || c.ships.empty()) continue;
        const double p = ships::fleet(w, c).combat;
        if (p > strongest) strongest = p, best = ct.employee;
    }
    if (best == kNone) return false;
    w.missions[at(alarm)].base_pay = 0;
    take(w, best, alarm, observer);
    ++w.ledger.alarms_sent;
    return true;
}

void gate_lit(World& w, Id planet, Observer* observer) {
    for (Id mid : std::vector<Id>(w.planets[at(planet)].missions)) {
        if (w.missions[at(mid)].alarm) lapse(w, mid, observer);
    }
    for (std::size_t i = 0; i < w.characters.size(); ++i) {
        const Character& c = w.characters[i];
        if (!c.alive || c.activity != Activity::Patrolling || c.mission == kNone) continue;
        const Mission& m = w.missions[at(c.mission)];
        if (m.alarm && m.at == planet) move::cut_hold(w, static_cast<Id>(i));
    }
}

void lapse(World& w, Id mid, Observer* observer) {
    Mission& m = w.missions[at(mid)];
    m.expires = std::min(m.expires, w.now);
    if (m.state != MissionState::Open) return;
    m.state = MissionState::Expired;
    unpost(w, mid);
    ++w.ledger.missions_expired;
    if (observer) observer->log(w.now, "mission.expired", mid, "lapsed");
    refund(w, m);
    unbook(w, m);
    if (supply(m) || order(m)) unorder(w, m, m.qty);
}

}  // namespace lattice::missions
