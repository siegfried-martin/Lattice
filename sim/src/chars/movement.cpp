#include "chars/movement.hpp"

#include <algorithm>
#include <cmath>
#include <limits>

#include "chars/characters.hpp"
#include "chars/missions.hpp"
#include "chars/ships.hpp"
#include "core/travel.hpp"
#include "lattice/market.hpp"
#include "pirates/suspicion.hpp"
#include "politics/fealty.hpp"
#include "info/facts.hpp"
#include "war/diplomacy.hpp"
#include "war/gates.hpp"
#include "war/risk.hpp"

namespace lattice::move {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

std::pair<double, double> vertex_pos(const World& w, std::int32_t v) {
    const auto np = static_cast<std::int32_t>(w.planets.size());
    if (v < np) return {w.planets[at(v)].x, w.planets[at(v)].y};
    const LatticeNode& n = w.map.nodes[at(v - np)];
    return {n.x, n.y};
}

Time to_time(double days) { return std::max<Time>(1, static_cast<Time>(std::ceil(days * static_cast<double>(kDay)))); }

double leg_days(const World& w, const Leg& l, double speed) {
    switch (l.kind) {
        case LegKind::Space: return std::hypot(l.x1 - l.x0, l.y1 - l.y0) / speed;
        case LegKind::Lattice: return l.lattice_length / w.config.travel.lattice_speed;
        case LegKind::Hop: return w.config.travel.hop_days;
        case LegKind::Boost: return std::hypot(l.x1 - l.x0, l.y1 - l.y0) / w.config.travel.boost_speed;
    }
    return 0;
}

}  // namespace

namespace {

// A boost lane from (x0, y0) to (x1, y1), its gate's (WLD-9): travel.boost_gap of open
// space at each end, where a ship can be caught, and the boost between. Every part carries
// the gate; only the last arrives.
void lane_legs(const World& w, std::vector<Leg>& out, double x0, double y0, double x1, double y1, Id gate, Id to_planet, Id to_node) {
    const double d = std::hypot(x1 - x0, y1 - y0);
    const double gap = travel::boost_space(w, d) / 2;
    if (gap >= d / 2) {
        out.push_back({.kind = LegKind::Space, .x0 = x0, .y0 = y0, .x1 = x1, .y1 = y1, .to_planet = to_planet, .to_node = to_node, .gate = gate});
        return;
    }
    const double ux = (x1 - x0) / d, uy = (y1 - y0) / d;
    const double ax = x0 + ux * gap, ay = y0 + uy * gap, bx = x1 - ux * gap, by = y1 - uy * gap;
    if (gap > 0) out.push_back({.kind = LegKind::Space, .x0 = x0, .y0 = y0, .x1 = ax, .y1 = ay, .gate = gate});
    out.push_back({.kind = LegKind::Boost, .x0 = ax, .y0 = ay, .x1 = bx, .y1 = by, .gate = gate});
    if (gap > 0) out.push_back({.kind = LegKind::Space, .x0 = bx, .y0 = by, .x1 = x1, .y1 = y1, .to_planet = to_planet, .to_node = to_node, .gate = gate});
    else out.back().to_planet = to_planet, out.back().to_node = to_node;
}

// Open-space and hop-lane steps one by one, consecutive Lattice edges merged into one
// transit (TIM-5).
std::vector<Leg> build(const World& w, const std::vector<travel::Step>& steps) {
    std::vector<Leg> out;
    if (steps.size() < 2) return out;
    const auto np = static_cast<std::int32_t>(w.planets.size());
    for (std::size_t i = 1; i < steps.size(); ++i) {
        const std::int32_t u = steps[i - 1].vertex, v = steps[i].vertex;
        const LegKind kind = steps[i].via;
        const auto [x0, y0] = vertex_pos(w, u);
        const auto [x1, y1] = vertex_pos(w, v);
        const Id to_planet = v < np ? v : kNone;
        const Id to_node = v < np ? kNone : v - np;
        if (kind == LegKind::Lattice && !out.empty() && out.back().kind == LegKind::Lattice) {
            Leg& l = out.back();
            l.x1 = x1, l.y1 = y1, l.to_node = to_node, l.to_planet = to_planet;
            l.lattice_length += std::hypot(x1 - x0, y1 - y0);
            continue;
        }
        if (kind == LegKind::Boost) {
            lane_legs(w, out, x0, y0, x1, y1, to_node != kNone ? to_node : u - np, to_planet, to_node);
            continue;
        }
        out.push_back({.kind = kind, .x0 = x0, .y0 = y0, .x1 = x1, .y1 = y1, .to_planet = to_planet, .to_node = to_node,
                       .lattice_length = kind == LegKind::Lattice ? std::hypot(x1 - x0, y1 - y0) : 0});
    }
    return out;
}

}  // namespace

std::vector<Leg> route_legs(const World& w, Id a, Id b) {
    const std::vector<std::int32_t> verts = travel::path(w, a, b);
    const std::size_t n = w.planets.size() + w.map.nodes.size();
    std::vector<travel::Step> steps;
    for (std::int32_t v : verts) steps.push_back({v, static_cast<LegKind>(w.derived.route_via[at(a) * n + at(v)])});
    return build(w, steps);
}

namespace {

// The gates shut to a traveller of this faction (WLD-12, MIL-17).
std::vector<bool> shut_gates(const World& w, Id faction, const Facts* facts) {
    const std::vector<Id> enemies = diplomacy::enemies(w, faction);
    std::vector<bool> closed(w.map.nodes.size(), false);
    for (Id n = 0; n < static_cast<Id>(w.map.nodes.size()); ++n) {
        const LatticeNode& node = w.map.nodes[at(n)];
        // The Authority refuses full pirates at every gate (WLD-12, PIR-2); junctions have
        // only its key (OPN-22).
        if (faction == kPirates) {
            closed[at(n)] = true;
        } else if (node.kind == NodeKind::Interchange) {
            const Id holder = w.map.groups[at(node.group)].holder;
            const Id holder_root = fealty::root_of(w, holder);
            // A pirate planet's gates are shut with the Authority's key (WLD-12, proposed);
            // an enemy's with its own, unless the traveller's faction holds it (MIL-17).
            const Id captor = gates::captor_faction(w, n);
            if (captor != kNone && captor == faction) continue;
            closed[at(n)] = w.planets[at(holder)].pirate ||
                            std::find(enemies.begin(), enemies.end(), holder_root) != enemies.end() ||
                            (facts ? gates::believed_shut(w, *facts, n, faction) : gates::shut_to(w, n, faction));
        }
    }
    return closed;
}

}  // namespace

bool uses_lattice(const World& w, const Character& c) {
    if (c.pirate || c.ships.empty()) return !c.pirate;
    return ships::fleet(w, c).lattice_drive;
}

std::vector<Leg> plan(const World& w, Id faction, Id a, Id b, const Facts* facts, bool lattice) {
    std::vector<Leg> legs = route_legs(w, a, b);
    if (!lattice || faction == kPirates) {
        // No Lattice Drive (TRD-18), or refused at every gate (WLD-12).
        if (std::none_of(legs.begin(), legs.end(), [](const Leg& l) { return l.kind == LegKind::Lattice; })) return legs;
        return build(w, travel::path_off_lattice(w, a, b));
    }
    const std::vector<bool> closed = shut_gates(w, faction, facts);
    if (std::none_of(closed.begin(), closed.end(), [](bool x) { return x; })) return legs;
    // Does the reference route get on or off at a shut gate?
    bool blocked = false;
    for (std::size_t i = 0; i < legs.size(); ++i) {
        if (legs[i].kind != LegKind::Space && legs[i].kind != LegKind::Boost) continue;
        if (legs[i].to_node != kNone && closed[at(legs[i].to_node)]) blocked = true;
        if (i > 0 && legs[i - 1].kind == LegKind::Lattice && legs[i - 1].to_node != kNone && closed[at(legs[i - 1].to_node)]) blocked = true;
    }
    if (!blocked) return legs;
    return build(w, travel::path_avoiding(w, a, b, closed));
}

std::vector<Leg> plan_between(const World& w, Id faction, std::int32_t a, std::int32_t b, const Facts* facts,
                              bool board_at_start, bool lattice) {
    lattice = lattice && faction != kPirates;
    std::vector<bool> closed = lattice ? shut_gates(w, faction, facts) : std::vector<bool>(w.map.nodes.size(), true);
    const auto np = static_cast<std::int32_t>(w.planets.size());
    if (b >= np) closed[at(b - np)] = false;
    return build(w, travel::path_avoiding(w, a, b, closed, board_at_start, lattice));
}

Id boost_gate(const World&, const Leg& l) { return l.kind == LegKind::Boost ? l.gate : kNone; }

void fly_if_dark(World& w, Leg& l) {
    const Id node = boost_gate(w, l);
    if (node == kNone || w.gates[at(node)].dark == kNever) return;
    l.kind = LegKind::Space;
    ++w.ledger.dark_legs;
}

Time leg_time(const World& w, const Leg& l, double speed) {
    return to_time(leg_days(w, l, speed > 0 ? speed : w.config.travel.space_speed)) + l.wait;
}

namespace {

// Where traffic to a planet passes in open space: its group's gate, where an ambusher
// switches off the boost lanes and a patrol comes to clear it (WLD-9). False for a planet
// off the network.
bool gate_point(const World& w, Id planet, double& x, double& y) {
    const Planet& p = w.planets[at(planet)];
    if (p.group == kNone) return false;
    const Id node = w.map.groups[at(p.group)].node;
    if (node == kNone) return false;
    x = w.map.nodes[at(node)].x;
    y = w.map.nodes[at(node)].y;
    return true;
}

}  // namespace

std::vector<Leg> sortie(const World& w, Id faction, Id home, Id target, double standoff, Time hold, bool lattice) {
    if (home == target) {
        // Patrolling its own space: out to its gate by its boost lane (in open space if the
        // gate is dark, WLD-9), on station, and back; off the network, a short loop.
        const Planet& p = w.planets[at(home)];
        double x = p.x + standoff, y = p.y;
        const bool gate = gate_point(w, home, x, y);
        if (!gate || w.config.travel.boost_speed <= 0) {
            return {{.kind = LegKind::Space, .x0 = p.x, .y0 = p.y, .x1 = x, .y1 = y},
                    {.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = x, .y1 = y, .wait = hold},
                    {.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = p.x, .y1 = p.y, .to_planet = home}};
        }
        const Id node = w.map.groups[at(p.group)].node;
        const auto& lanes = w.map.groups[at(p.group)].lanes;
        const bool lane = std::find(lanes.begin(), lanes.end(), home) != lanes.end();
        std::vector<Leg> legs;
        if (lane) lane_legs(w, legs, p.x, p.y, x, y, node, kNone, node);
        else legs.push_back({.kind = LegKind::Space, .x0 = p.x, .y0 = p.y, .x1 = x, .y1 = y, .to_node = node});
        legs.push_back({.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = x, .y1 = y, .wait = hold});
        if (lane) lane_legs(w, legs, x, y, p.x, p.y, node, home, kNone);
        else legs.push_back({.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = p.x, .y1 = p.y, .to_planet = home});
        return legs;
    }
    std::vector<Leg> out = plan(w, faction, home, target, nullptr, lattice);
    std::vector<Leg> back = plan(w, faction, target, home, nullptr, lattice);
    // Wait where the target's traffic passes: at its gate, switching its boost lanes off
    // (WLD-9), so the boost legs into and out of the target are left out. Off the network,
    // stop short on the last leg in: standoff before the planet.
    // One lane each way: only a lane's last part arrives anywhere.
    const auto arrives = [](const Leg& l) { return l.to_planet != kNone || l.to_node != kNone; };
    if (!out.empty() && out.back().gate != kNone) {
        out.pop_back();
        while (!out.empty() && out.back().gate != kNone && !arrives(out.back())) out.pop_back();
    }
    while (!back.empty() && back.front().gate != kNone) {
        const bool end = arrives(back.front());
        back.erase(back.begin());
        if (end) break;
    }
    if (out.empty() || back.empty()) return {};
    Leg& last = out.back();
    const double dx = last.x0 - last.x1, dy = last.y0 - last.y1, len = std::hypot(dx, dy);
    const double k = len > 0 ? std::min(1.0, standoff / len) : 0;
    double wx = last.x1 + dx * k, wy = last.y1 + dy * k;
    gate_point(w, target, wx, wy);
    if (last.x1 == wx && last.y1 == wy) {
        // Already there: off the Lattice at the gate.
    } else if (last.kind == LegKind::Space) {
        last.x1 = wx, last.y1 = wy;
        last.to_planet = kNone, last.to_node = kNone;
    } else {
        out.push_back({.kind = LegKind::Space, .x0 = last.x1, .y0 = last.y1, .x1 = wx, .y1 = wy});
    }
    out.push_back({.kind = LegKind::Space, .x0 = wx, .y0 = wy, .x1 = wx, .y1 = wy, .wait = hold});
    // Home from where it waited, joining the way back after its first step.
    Leg first = back.front();
    if (first.x0 == wx && first.y0 == wy) {
        out.push_back(first);
    } else if (first.kind == LegKind::Space) {
        first.x0 = wx, first.y0 = wy;
        out.push_back(first);
    } else {
        out.push_back({.kind = LegKind::Space, .x0 = wx, .y0 = wy, .x1 = first.x0, .y1 = first.y0});
        out.push_back(first);
    }
    for (std::size_t i = 1; i < back.size(); ++i) out.push_back(back[i]);
    return out;
}

namespace {

void start_leg(World& w, Id id) {
    Character& c = w.characters[at(id)];
    Leg& l = c.route[at(c.leg)];
    const ships::Fleet f = ships::fleet(w, c);
    if (l.kind == LegKind::Lattice && c.last_planet != kNone) {
        // Fuel is bought at entry, where the fleet last landed (TIM-5, ECO-11).
        buy_fuel(w, c, c.last_planet, fuel_units(w, l.lattice_length, static_cast<std::size_t>(f.count)));
    }
    fly_if_dark(w, l);
    l.depart = w.now;
    // A leg's hold counts (a raider or patrol on station): it was left out until the
    // escape round, so nothing ever held station.
    l.arrive = w.now + leg_time(w, l, f.speed);
    w.events.push({.time = l.arrive, .kind = EventKind::CharArrive, .record = id, .a = c.travel_seq});
}

}  // namespace

bool start_route(World& w, Id id, std::vector<Leg> route) {
    Character& c = w.characters[at(id)];
    if (c.planet == kNone || route.empty()) return false;
    if (is_player(w, id)) return true;  // there's a way, and the player flies it (CHR-17)
    c.route = std::move(route);
    c.leg = 0;
    ++c.travel_seq;
    c.planet = kNone;
    if (c.escort != kNone) w.characters[at(c.escort)].planet = kNone;  // carried along (TRD-8)
    start_leg(w, id);
    return true;
}

bool travel_to(World& w, Id id, Id dest) {
    const Character& c = w.characters[at(id)];
    if (c.planet == kNone || c.planet == dest) return false;
    return start_route(w, id, plan(w, chars::faction_of(w, c), c.planet, dest, &c.facts, uses_lattice(w, c)));
}

void pause(World& w, Id id) {
    Character& c = w.characters[at(id)];
    if (c.planet != kNone || c.route.empty() || c.paused_at != kNever) return;
    c.paused_at = w.now;
    ++c.travel_seq;  // the leg's arrival no longer stands
}

void resume(World& w, Id id) {
    Character& c = w.characters[at(id)];
    if (c.paused_at == kNever) return;
    const Time lost = w.now - c.paused_at;
    c.paused_at = kNever;
    if (!c.alive || c.route.empty() || c.planet != kNone) return;
    Leg& l = c.route[at(c.leg)];
    l.depart += lost;
    l.arrive += lost;
    w.events.push({.time = std::max(l.arrive, w.now), .kind = EventKind::CharArrive, .record = id, .a = c.travel_seq});
}

void cut_hold(World& w, Id id) {
    Character& c = w.characters[at(id)];
    if (c.route.empty() || c.planet != kNone) return;
    for (std::size_t i = at(c.leg) + 1; i < c.route.size(); ++i) c.route[i].wait = 0;
    Leg& l = c.route[at(c.leg)];
    if (l.wait <= 0) return;
    // On station now: the hold ends here; a leg with distance starts again from where it is.
    const auto [x, y] = position(w, c);
    l.wait = 0;
    l.x0 = x, l.y0 = y;
    if (c.paused_at != kNever) {
        l.arrive = std::max(l.depart, c.paused_at);  // done when it resumes
        return;
    }
    ++c.travel_seq;
    start_leg(w, id);
}

void divert(World& w, Id id, double x, double y, Time hold, Id planet, Time wait) {
    Character& c = w.characters[at(id)];
    if (c.route.empty() || c.planet != kNone || c.paused_at != kNever) return;
    const auto [x0, y0] = position(w, c);
    const Planet& p = w.planets[at(planet)];
    c.route = {{.kind = LegKind::Space, .x0 = x0, .y0 = y0, .x1 = x, .y1 = y},
               {.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = x, .y1 = y, .wait = hold},
               {.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = p.x, .y1 = p.y, .to_planet = planet}};
    if (wait > 0) c.route.insert(c.route.begin(), {.kind = LegKind::Space, .x0 = x0, .y0 = y0, .x1 = x0, .y1 = y0, .wait = wait});
    c.leg = 0;
    ++c.travel_seq;
    start_leg(w, id);
}

void rejoin(World& w, Id id, double x, double y) {
    Character& c = w.characters[at(id)];
    if (c.planet != kNone || c.route.empty() || c.paused_at == kNever) return;
    Leg& l = c.route[at(c.leg)];
    // On station it goes back and holds for what was left of its time there.
    if (l.wait > 0 && l.x0 == l.x1 && l.y0 == l.y1) l.wait = std::clamp<Time>(l.arrive - c.paused_at, 1, l.wait);
    c.paused_at = kNever;
    l.x0 = x, l.y0 = y;
    ++c.travel_seq;
    start_leg(w, id);
}

void shift(World& w, Id id, double x, double y) {
    Character& c = w.characters[at(id)];
    if (c.planet != kNone || c.route.empty() || c.paused_at == kNever) return;
    Leg& l = c.route[at(c.leg)];
    if (l.wait > 0 && l.x0 == l.x1 && l.y0 == l.y1) l.wait = std::clamp<Time>(l.arrive - c.paused_at, 1, l.wait);  // as in rejoin
    l.x0 = x, l.y0 = y;
    l.depart = c.paused_at;
    l.arrive = c.paused_at + leg_time(w, l, ships::fleet(w, c).speed);
}

void retime(World& w, Id id, Time left) {
    Character& c = w.characters[at(id)];
    if (c.planet != kNone || c.route.empty() || c.paused_at != kNever) return;
    retime_leg(c.route[at(c.leg)], w.now, left);
    ++c.travel_seq;
    w.events.push({.time = c.route[at(c.leg)].arrive, .kind = EventKind::CharArrive, .record = id, .a = c.travel_seq});
}

void head_home(World& w, Id id, Id planet) {
    Character& c = w.characters[at(id)];
    if (is_player(w, id) || c.route.empty() || c.planet != kNone) return;
    const auto [x, y] = position(w, c);
    const Planet& p = w.planets[at(planet)];
    c.route = {{.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = p.x, .y1 = p.y, .to_planet = planet}};
    c.leg = 0;
    ++c.travel_seq;
    if (c.paused_at != kNever) {
        // In a fight: it sets off when it resumes, which shifts the leg by the time lost.
        Leg& l = c.route.front();
        l.depart = c.paused_at;
        l.arrive = c.paused_at + leg_time(w, l, ships::fleet(w, c).speed);
        return;
    }
    start_leg(w, id);
}

double ref_days(const World& w, const Character& c, Id from, Id to) {
    return w.derived.travel(from, to, uses_lattice(w, c));
}

double trip_days(const World& w, const Character& c, Id from, Id to) {
    if (from == to) return 0;
    const Derived::RouteSum& r = w.derived.route(from, to, uses_lattice(w, c));
    double speed = 0;
    for (Id v : c.ships) {
        const double s = w.map.variants[at(v)].speed;
        speed = speed == 0 ? s : std::min(speed, s);
    }
    if (speed <= 0) speed = w.config.travel.space_speed;
    const auto& t = w.config.travel;
    // No boost lanes (boost_speed 0) means no boost length either: don't divide by it.
    return r.space / speed + r.lattice / t.lattice_speed + r.hops * t.hop_days + (r.boost > 0 ? r.boost / t.boost_speed : 0.0);
}

double fuel_cost(const World& w, const Character& c, Id from, Id to) {
    if (from == to) return 0;
    return fuel_quote(w, from, fuel_units(w, w.derived.route(from, to, uses_lattice(w, c)).lattice, c.ships.size()));
}

double fuel_units(const World& w, double length, std::size_t ships) {
    return length * w.config.fuel.burn * static_cast<double>(ships);
}

namespace {

double emergency_unit(const Config& c) { return c.fuel.emergency * c.goods[kFuel].base_price; }

}  // namespace

// The ask at today's stock: a tank is small against the reserve, so the walk is ignored.
double fuel_quote(const World& w, Id planet, double units) {
    if (units <= 0) return 0;
    const Planet& p = w.planets[at(planet)];
    const Config& c = w.config;
    const double unit = std::min(market::ask(c, p, kFuel) * (1 + p.tax_rate), emergency_unit(c));
    const double local = market::reserve(c, p, kFuel) > 0 ? std::min(units, market::sellable(c, p, kFuel)) : 0;
    return local * unit + (units - local) * emergency_unit(c);
}

double buy_fuel(World& w, Character& c, Id planet, double units) {
    if (units <= 0) return 0;
    Planet& p = w.planets[at(planet)];
    p.fuel_today += units;  // the demand, met or not, sizes the reserve
    const market::Fill f = market::buy(p, w.config, kFuel, units, std::max(0.0, c.wealth), emergency_unit(w.config));
    // Nobody is stranded, and nobody owes (ECO-19): it pays for the rest what it can.
    const double asked = std::max(0.0, units - f.qty) * emergency_unit(w.config);
    const double rushed = std::min(asked, std::max(0.0, c.wealth - f.money));
    w.ledger.fuel_unpaid += asked - rushed;
    w.ledger.consumed[kFuel] += f.qty;  // rushed fuel never was stock: it is money sunk, not goods (CHK-7)
    c.wealth -= f.money + rushed;
    w.ledger.fuel += f.money + rushed;
    if (chars::trading(c)) w.ledger.m_fuel += f.money + rushed;
    w.ledger.fuel_rushed += rushed;
    w.ledger.money_sunk += rushed;
    return f.money + rushed;
}

void on_arrive(World& w, Id id, std::uint32_t seq, Observer* observer) {
    Character& c = w.characters[at(id)];
    if (!c.alive || seq != c.travel_seq || c.route.empty()) return;  // a stale arrival
    // Passing through a sector shows its risk (INF-6).
    const Leg& done = c.route[at(c.leg)];
    info::observe_risk(w, c.facts, risk::sector_at(w.map, done.x1, done.y1));
    // A hunter's time on station is up (MSN-10): the fights may cost it its fleet, and the route.
    if (done.wait > 0 && c.mission != kNone && !missions::hunt(w, id, observer)) return;
    if (c.leg + 1 < static_cast<std::int32_t>(c.route.size())) {
        // At a gate it meant to get on or off at: is it blockaded (MIL-17)? Then it knows,
        // and goes another way.
        const Leg& next = c.route[at(c.leg + 1)];
        const bool off = done.kind == LegKind::Lattice && next.kind != LegKind::Lattice;
        const bool on = done.kind != LegKind::Lattice && next.kind == LegKind::Lattice;
        const Id faction = chars::faction_of(w, c);
        if (done.to_node != kNone && (on || off) && gates::shut_to(w, done.to_node, faction)) {
            const Id node = done.to_node;
            gates::observe(w, c.facts, node);
            const Id dest = c.route.back().to_planet;
            const auto np = static_cast<std::int32_t>(w.planets.size());
            std::vector<Leg> again = dest == kNone ? std::vector<Leg>{}
                                                   : plan_between(w, faction, np + node, dest, &c.facts, off);
            if (!again.empty()) {
                c.route = std::move(again);
                c.leg = 0;
                ++c.travel_seq;
                start_leg(w, id);
                return;
            }
        }
        // Boarding the Lattice for the first time this trip, the Authority may look (PIR-14).
        if (on && std::none_of(c.route.begin(), c.route.begin() + c.leg + 1, [](const Leg& l) { return l.kind == LegKind::Lattice; })) {
            suspicion::on_boarding(w, id, observer);
        }
        ++c.leg;
        start_leg(w, id);
        return;
    }
    const Id dest = c.route.back().to_planet;
    c.route.clear();
    c.leg = 0;
    c.planet = dest;
    c.last_planet = dest;
    if (c.escort != kNone) {
        Character& e = w.characters[at(c.escort)];
        e.planet = e.last_planet = dest;
    }
    chars::landed(w, id, observer);
}

std::pair<double, double> position(const World& w, const Character& c) {
    if (c.planet != kNone) return {w.planets[at(c.planet)].x, w.planets[at(c.planet)].y};
    if (c.route.empty()) return {0, 0};
    const Leg& l = c.route[at(c.leg)];
    const double span = static_cast<double>(std::max<Time>(1, l.arrive - l.depart));
    const double t = std::clamp(static_cast<double>(w.now - l.depart) / span, 0.0, 1.0);
    return {l.x0 + (l.x1 - l.x0) * t, l.y0 + (l.y1 - l.y0) * t};
}

}  // namespace lattice::move
