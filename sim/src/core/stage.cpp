#include "lattice/stage.hpp"

#include <algorithm>
#include <cmath>
#include <limits>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/missions.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "gen/worldgen.hpp"
#include "lattice/port.hpp"
#include "info/facts.hpp"
#include "pirates/pirates.hpp"
#include "politics/authority.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "politics/service.hpp"
#include "politics/roles.hpp"
#include "war/armadas.hpp"
#include "war/armies.hpp"
#include "war/combat.hpp"
#include "war/defences.hpp"
#include "war/diplomacy.hpp"
#include "war/prizes.hpp"
#include "war/risk.hpp"

namespace lattice::stage {

int sector_culture(const World& w, Id sector) { return gen::culture_at(w, sector); }
int planet_culture(const World& w, Id planet) { return static_cast<int>(ships::culture_of(w, w.planets[static_cast<std::size_t>(planet)].region)); }
bool authority_planet(const World& w, Id planet) { return authority::home(w, planet); }
std::array<double, 1 + kShipCultureCount> sector_shares(const World& w, Id sector) { return ships::people(w, sector); }
int sector_people(const World& w, Id sector) { return gen::majority(ships::people(w, sector)); }

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

Character& me(World& w, Id player) { return w.characters[at(player)]; }
const Character& me(const World& w, Id player) { return w.characters[at(player)]; }

// The character that leads a group: an escort's merchant, or itself (TRD-8).
Id leader(const World& w, Id id) {
    const Id m = w.characters[at(id)].escorting;
    return m != kNone ? m : id;
}

std::vector<Id> group(const World& w, Id id) {
    std::vector<Id> out{leader(w, id)};
    const Id e = w.characters[at(out[0])].escort;
    if (e != kNone) out.push_back(e);
    return out;
}

// The planet or Lattice node at a point, if there is one there.
Place place_at(const World& w, double x, double y) {
    Place p{.x = x, .y = y};
    for (Id i = 0; i < static_cast<Id>(w.planets.size()); ++i) {
        if (w.planets[at(i)].x == x && w.planets[at(i)].y == y) p.planet = i;
    }
    if (p.planet != kNone) return p;
    for (Id i = 0; i < static_cast<Id>(w.map.nodes.size()); ++i) {
        const LatticeNode& n = w.map.nodes[at(i)];
        if (n.x == x && n.y == y && (p.node == kNone || n.kind == NodeKind::Interchange)) p.node = i;
    }
    return p;
}

// The nodes a Lattice leg passes: the shortest way, which is the one its route took.
std::vector<Id> nodes_between(const World& w, Id a, Id b) {
    const std::size_t n = w.map.nodes.size();
    std::vector<double> best(n, std::numeric_limits<double>::max());
    std::vector<Id> pred(n, kNone);
    std::vector<bool> done(n, false);
    best[at(a)] = 0;
    for (std::size_t step = 0; step < n; ++step) {
        std::size_t u = n;
        for (std::size_t i = 0; i < n; ++i) {
            if (!done[i] && (u == n || best[i] < best[u])) u = i;
        }
        if (u == n || best[u] == std::numeric_limits<double>::max() || u == at(b)) break;
        done[u] = true;
        for (const LatticeEdge& e : w.map.edges) {
            if (at(e.a) != u && at(e.b) != u) continue;
            const std::size_t v = at(e.a) == u ? at(e.b) : at(e.a);
            if (!done[v] && best[u] + e.length < best[v]) best[v] = best[u] + e.length, pred[v] = static_cast<Id>(u);
        }
    }
    std::vector<Id> out{b};
    while (out.back() != a) {
        if (pred[at(out.back())] == kNone) return {};
        out.push_back(pred[at(out.back())]);
    }
    std::reverse(out.begin(), out.end());
    return out;
}

void describe_leg(const World& w, Traveller& t, const std::vector<Leg>& route, std::int32_t leg, Id last_planet) {
    const Leg& l = route[at(leg)];
    t.kind = l.kind, t.leg = leg, t.gate = l.gate;
    t.depart = l.depart, t.arrive = l.arrive, t.wait = l.wait;
    t.from = place_at(w, l.x0, l.y0);
    t.to = place_at(w, l.x1, l.y1);
    if (l.to_planet != kNone) t.to.planet = l.to_planet, t.to.node = kNone;
    if (l.to_node != kNone) t.to.node = l.to_node, t.to.planet = kNone;
    if (leg == 0 && last_planet != kNone && w.planets[at(last_planet)].x == l.x0 && w.planets[at(last_planet)].y == l.y0) t.from.planet = last_planet;
    t.bound = route.back().to_planet;
    const auto transit = [&](std::size_t i) { return i < route.size() && route[i].kind == LegKind::Lattice; };  // -1 is past the end
    t.from.road = transit(at(leg) - 1), t.to.road = transit(at(leg) + 1);
    const auto arrives = [](const Leg& x) { return x.to_planet != kNone || x.to_node != kNone; };
    if (l.kind == LegKind::Lattice) {
        const Id from = leg > 0 ? route[at(leg - 1)].to_node : t.from.node;
        if (from != kNone && l.to_node != kNone) t.nodes = nodes_between(w, from, l.to_node);
        t.from.node = from;
    }
    if (l.gate == kNone) return;
    // The lane's legs: contiguous, the last of them the one that arrives.
    std::size_t first = at(leg), last = at(leg);
    while (first > 0 && route[first - 1].gate == l.gate && !arrives(route[first - 1])) --first;
    while (last + 1 < route.size() && route[last + 1].gate == l.gate && !arrives(route[last])) ++last;
    t.outbound = route[last].to_node != kNone;
    t.lane_planet = t.outbound ? place_at(w, route[first].x0, route[first].y0).planet : route[last].to_planet;
    t.lane_road = transit(t.outbound ? last + 1 : first - 1);
    const double length = std::hypot(route[last].x1 - route[first].x0, route[last].y1 - route[first].y0);
    if (length > 0) {
        t.lane_from = std::hypot(l.x0 - route[first].x0, l.y0 - route[first].y0) / length;
        t.lane_to = std::hypot(l.x1 - route[first].x0, l.y1 - route[first].y0) / length;
    }
    t.dark = w.gates[at(l.gate)].dark != kNever;
}

// Which side of its battle a character is on.
int side_of(const World& w, Id battle, Id id) {
    if (battle == kNone) return 0;
    const std::vector<Id>& defenders = w.battles[at(battle)].sides[1];
    return std::find(defenders.begin(), defenders.end(), id) != defenders.end() ? 1 : 0;
}

void add_ships(const World& w, Traveller& t, Id id) {
    const Character& c = w.characters[at(id)];
    for (std::size_t s = 0; s < c.ships.size(); ++s) {
        t.ships.push_back({.owner = id, .slot = static_cast<std::int32_t>(s), .variant = c.ships[s],
                           .towed = std::find(c.prize_hulls.begin(), c.prize_hulls.end(), c.ships[s]) != c.prize_hulls.end()});
        const double v = w.map.variants[at(c.ships[s])].speed;
        t.speed = t.speed == 0 ? v : std::min(t.speed, v);
    }
}

// Whether it's with an army now, and not only called to one.
bool member(const World& w, Id id) {
    const Id army = w.characters[at(id)].army;
    if (army == kNone) return false;
    const std::vector<Id>& m = w.armies[at(army)].members;
    return std::find(m.begin(), m.end(), id) != m.end();
}

}  // namespace

// ---- The player ----

namespace {

// A new character for a player, at a planet, with what anyone starts with.
Id begin(World& w, std::size_t which, Id planet) {
    const Id id = chars::spawn(w, planet);
    Player& p = w.players[which];
    p.character = id;
    Character& c = w.characters[at(id)];
    c.ships = {ships::variant(w.map, c.culture, ShipClass::Shuttle)};
    c.cover = 0;
    p.refits.clear();
    w.ledger.money_spawned += w.config.player.start_wealth - c.wealth;
    c.wealth = w.config.player.start_wealth;
    ++c.wake_seq;  // it decides nothing for itself
    return id;
}

}  // namespace

Id join(World& w, Id planet) {
    w.players.emplace_back();
    return begin(w, w.players.size() - 1, planet);
}

Id start_over(World& w, Id player, Id planet) {
    const Player* p = player_of(w, player);
    return p ? begin(w, static_cast<std::size_t>(p - w.players.data()), planet) : kNone;
}

void fit(World& w, Id player, ShipClass cls) {
    if (!is_player(w, player)) return;
    Character& c = me(w, player);
    const Id hull = ships::variant(w.map, c.culture, cls);
    if (c.ships.empty()) c.ships.push_back(hull);
    else ships::lapse(w, c, c.ships[0]), c.ships[0] = hull;  // those with it stay as they are
    ships::set_refit(w, c, 0, {});
    c.cargo_qty = std::min(c.cargo_qty, ships::fleet(w, c).cargo);
}

void grant(World& w, Id player, double money) {
    if (is_player(w, player) && money > 0) me(w, player).wealth += money;
}

bool appoint(World& w, Id player, Observer* observer) {
    if (!is_player(w, player) || me(w, player).planet == kNone || me(w, player).governs != kNone) return false;
    const Id planet = me(w, player).planet;
    const Planet& p = w.planets[at(planet)];
    if (p.pirate || p.governor == kNone || roles::vacant(w, planet)) return false;
    roles::replace(w, planet, player, observer);
    return true;
}

void place(World& w, Id player, double x, double y, bool lattice) {
    if (!is_player(w, player)) return;
    Character& c = me(w, player);
    if (c.planet == kNone && !c.route.empty() && !lattice && c.route.front().kind == LegKind::Space) {
        port::flew(w, player, x, y, static_cast<double>(w.now - c.route.front().depart) / kDay);
    }
    if (c.planet != kNone || c.route.empty()) {
        c.planet = kNone;
        c.leg = 0;
        ++c.travel_seq;
        c.route = {{.to_planet = c.last_planet}};
    }
    Leg& l = c.route.front();
    l.kind = lattice ? LegKind::Lattice : LegKind::Space;
    l.x0 = l.x1 = x, l.y0 = l.y1 = y;
    l.depart = l.arrive = w.now;
    armadas::reported(w, player, x, y, lattice, nullptr);
    armadas::muster_roll(w, player, nullptr);
}

port::Settled dock(World& w, Id player, Id planet) {
    if (!is_player(w, player)) return {};
    Character& c = me(w, player);
    c.route.clear();
    c.leg = 0;
    ++c.travel_seq;
    c.planet = c.last_planet = planet;
    c.activity = Activity::Idle;
    c.idle_since = w.now;
    if (c.flagged != kNone && fealty::root_of(w, planet) != c.flagged) c.flagged = kNone;
    info::observe_market(w, c.facts, planet);
    pirates::observe_system(w, c.facts, planet);
    if (c.governs == planet) roles::handover(w, planet);  // home: they and their steward share what they know (SYS-22)
    chars::refill(w, player);
    port::Settled s = port::landed(w, player);
    s.scrap = port::sell_scrap(w, player);
    return s;
}

double fuel_quote(const World& w, Id planet, double length) { return move::fuel_quote(w, planet, move::fuel_units(w, length, 1)); }

double refuel(World& w, Id player, Id planet, double length) {
    if (!is_player(w, player)) return 0;
    return move::buy_fuel(w, me(w, player), planet, move::fuel_units(w, length, 1));
}

// ---- Who's about ----

std::vector<Traveller> travellers(const World& w, double x, double y, double range, bool lattice) {
    std::vector<Traveller> out;
    const auto wanted = [&](const Leg& l, double px, double py) {
        if (lattice) return l.kind == LegKind::Lattice;
        return l.kind != LegKind::Lattice && std::hypot(px - x, py - y) <= range;
    };
    for (Id id = 0; id < static_cast<Id>(w.characters.size()); ++id) {
        const Character& c = w.characters[at(id)];
        if (is_player(w, id) || !c.alive || c.planet != kNone || c.route.empty() || c.ships.empty() || c.escorting != kNone) continue;
        const auto [px, py] = c.battle != kNone ? std::pair{w.battles[at(c.battle)].x, w.battles[at(c.battle)].y} : move::position(w, c);
        if (!wanted(c.route[at(c.leg)], px, py)) continue;
        Traveller t{.leader = id, .faction = chars::faction_of(w, c), .seq = c.travel_seq, .held = c.paused_at, .battle = c.battle, .staged = c.staged};
        add_ships(w, t, id);
        if (c.escort != kNone) add_ships(w, t, c.escort);
        t.x = px, t.y = py;
        t.side = side_of(w, t.battle, id);
        describe_leg(w, t, c.route, c.leg, c.last_planet);
        out.push_back(std::move(t));
    }
    for (Id id = 0; id < static_cast<Id>(w.armies.size()); ++id) {
        const Army& a = w.armies[at(id)];
        if (!a.alive || a.members.empty()) continue;
        const bool camped = a.route.empty();
        if (camped && (lattice || (a.planet == kNone && a.node == kNone))) continue;
        const auto [px, py] = armies::position(w, a);
        if (camped ? std::hypot(px - x, py - y) > range : !wanted(a.route[at(a.leg)], px, py)) continue;
        Traveller t{.leader = a.members.front(), .army = id, .faction = fealty::root_of(w, a.home), .seq = a.travel_seq};
        t.action = a.action, t.guard = a.guard, t.target = a.next != kNone ? a.next : a.target;
        if (std::find(a.members.begin(), a.members.end(), a.commissioner) != a.members.end()) t.leader = a.commissioner;
        add_ships(w, t, t.leader);
        for (Id m : a.members) {
            if (m != t.leader) add_ships(w, t, m);
        }
        if (t.ships.empty()) continue;
        t.battle = w.characters[at(t.leader)].battle;
        t.x = px, t.y = py;
        t.side = side_of(w, t.battle, t.leader);
        if (camped) {
            t.from = t.to = {.x = px, .y = py, .planet = a.planet, .node = a.planet == kNone ? a.node : kNone};
            t.arrive = 2, t.wait = 1;  // there already, and staying
        } else {
            describe_leg(w, t, a.route, a.leg, kNone);
        }
        out.push_back(std::move(t));
    }
    return out;
}

// ---- Acting it out ----

std::vector<Traveller> in_port(const World& w, Id planet) {
    std::vector<Traveller> out;
    const Planet& p = w.planets[at(planet)];
    for (Id id = 0; id < static_cast<Id>(w.characters.size()); ++id) {
        const Character& c = w.characters[at(id)];
        if (is_player(w, id) || !c.alive || c.planet != planet || c.ships.empty() || c.escorting != kNone || member(w, id)) continue;
        Traveller t{.leader = id, .faction = chars::faction_of(w, c), .seq = c.travel_seq};
        add_ships(w, t, id);
        if (c.escort != kNone && w.characters[at(c.escort)].planet == planet) add_ships(w, t, c.escort);
        t.x = p.x, t.y = p.y;
        t.from = t.to = {.x = p.x, .y = p.y, .planet = planet};
        out.push_back(std::move(t));
    }
    return out;
}

Traveller setting_out(const World& w, Id army) {
    const Army& a = w.armies[at(army)];
    if (!a.alive || a.members.empty() || a.action != ArmyAction::Muster || a.planet == kNone) return {};
    const std::vector<Leg> route = armies::way(w, army, a.target, a.target_node);
    if (route.empty()) return {};
    Traveller t{.leader = a.commissioner, .army = army, .faction = fealty::root_of(w, a.home)};
    describe_leg(w, t, route, 0, a.planet);
    return t;
}

void retime(World& w, Id id, Id army, Time left) {
    if (army == kNone) {
        move::retime(w, id, left);
        return;
    }
    Army& a = w.armies[at(army)];
    if (!a.alive || a.planet != kNone || a.route.empty()) return;
    Leg& l = a.route[at(a.leg)];
    move::retime_leg(l, w.now, left);
    ++a.travel_seq;
    w.events.push({.time = l.arrive, .kind = EventKind::ArmyArrive, .record = army, .a = a.travel_seq});
}

Id faction(const World& w, Id id) { return chars::faction_of(w, w.characters[at(id)]); }

double group_power(const World& w, Id id) {
    double p = 0;
    for (Id g : group(w, id)) p += ships::fleet(w, w.characters[at(g)]).combat;
    return p;
}

namespace {

// Neither side is set on again for a while after a fight (SYS-14).
bool resting(const World& w, const Character& c) {
    return c.last_engaged != kNever && w.now - c.last_engaged < static_cast<Time>(w.config.space.engage_cooldown_hours * kHour);
}

// The player, and any army they're with that's in sight: nobody picks a fight with one of its ships alone.
std::vector<Id> beside(const World& w, Id player) {
    constexpr double kSight = 0.2;  // sector widths
    std::vector<Id> out{player};
    const Id id = armadas::serving(w, player);
    if (id == kNone || armadas::hired(w, player, w.armies[at(id)]) <= 0) return out;
    const Army& a = w.armies[at(id)];
    const auto [x, y] = move::position(w, me(w, player));
    const auto [ax, ay] = armies::position(w, a);
    if (std::hypot(ax - x, ay - y) <= kSight) out.insert(out.end(), a.members.begin(), a.members.end());
    return out;
}

}  // namespace

std::vector<Id> army_sends(const World& w, Id player, Id army) {
    if (!is_player(w, player)) return {};
    const Army& a = w.armies[at(army)];
    const Character& p = me(w, player);
    if (!a.alive || a.members.empty() || (!a.route.empty() && a.route[at(a.leg)].kind != LegKind::Space) || resting(w, p)) return {};
    const Id theirs = fealty::root_of(w, a.home), mine = armadas::fights_for(w, player);
    const Id leader = std::find(a.members.begin(), a.members.end(), a.commissioner) != a.members.end() ? a.commissioner : a.members.front();
    const bool war = theirs >= 0 && mine >= 0 && theirs != mine && info::believes_war(w.characters[at(leader)].facts, theirs, mine);
    if (theirs == kNone || !(war || p.flagged == theirs || p.pirate)) return {};
    std::vector<std::pair<double, Id>> free;
    for (Id m : a.members) {
        const Character& c = w.characters[at(m)];
        const double power = ships::fleet(w, c).combat;
        if (c.battle != kNone || c.staged) return {};  // one party at a time
        if (c.alive && power > 0 && !resting(w, c)) free.emplace_back(power, m);
    }
    std::sort(free.begin(), free.end());
    const auto [x, y] = move::position(w, p);
    const std::vector<Id> foe = beside(w, player);
    for (const auto& [power, m] : free) {
        if (combat::would_engage(w, {m}, foe, x, y)) return {m};
    }
    std::vector<Id> out;
    for (auto f = free.rbegin(); f != free.rend(); ++f) {
        out.push_back(f->second);
        if (combat::would_engage(w, out, foe, x, y)) return out;
    }
    return {};
}

bool would_attack(const World& w, Id player, Id id) {
    if (!is_player(w, player)) return false;
    const Character& c = w.characters[at(id)];
    const Character& p = me(w, player);
    if (!c.alive || c.staged || c.battle != kNone || c.planet != kNone || c.route.empty() || c.route[at(c.leg)].kind != LegKind::Space) return false;
    const bool raider = c.activity == Activity::Raiding, patrol = c.activity == Activity::Patrolling;
    if (!raider && !patrol) return false;
    const Id theirs = chars::faction_of(w, c), mine = armadas::fights_for(w, player);
    const bool war = theirs >= 0 && mine >= 0 && theirs != mine && info::believes_war(c.facts, theirs, mine);
    // One of an enemy's soldiers is wanted, as its raiders are.
    const bool wanted = (p.flagged != kNone && p.flagged == theirs) || (war && armadas::serving(w, player) != kNone);
    const bool hostile = c.pirate ? pirates::attacks(w, c, p) : wanted || (raider && war) || (patrol && p.pirate);
    if (!hostile) return false;
    if (resting(w, c) || resting(w, p)) return false;
    const auto [x, y] = move::position(w, p);
    return combat::would_engage(w, group(w, id), beside(w, player), x, y);
}

bool take(World& w, Id id) {
    const std::vector<Id> all = group(w, id);
    Character& c = w.characters[at(all[0])];
    if (member(w, all[0])) {
        const Army& a = w.armies[at(c.army)];
        if (!c.alive || c.staged || c.battle != kNone || c.ships.empty() || (!a.route.empty() && a.route[at(a.leg)].kind != LegKind::Space)) return false;
        c.staged = true;
        return true;
    }
    if (is_player(w, all[0]) || !c.alive || c.staged || c.battle != kNone || c.planet != kNone || c.route.empty() ||
        c.route[at(c.leg)].kind != LegKind::Space) {
        return false;
    }
    move::pause(w, all[0]);
    for (Id g : all) w.characters[at(g)].staged = true;
    return true;
}

int stance(const World& w, Id player, Id id) {
    if (!is_player(w, player)) return 0;
    std::vector<Id> all;
    for (Id g : group(w, id)) {
        if (w.characters[at(g)].staged) all.push_back(g);
    }
    if (all.empty()) return 0;
    const std::vector<Id> foe{player};
    const auto [x, y] = move::position(w, me(w, player));
    return static_cast<int>(combat::stance(w, all, group_power(w, id), foe, group_power(w, player), kNone, x, y, true));
}

namespace {

// The bounty on a ship of this character's that the player destroyed (MIL-18): owed by the faction they fight for if
// there is one, else by `hirer`, whom they did it for. Before the ship goes. Returns what's owed.
double player_kill(World& w, Id player, Id victim, const ShipVariant& hull, Id hirer) {
    const Id theirs = chars::faction_of(w, w.characters[at(victim)]), mine = armadas::fights_for(w, player);
    port::felled(w, player, hull.cls);
    if (theirs == kPirates) port::scrap(w, player, hull.price);
    const Id payer = mine != kNone ? mine : hirer;
    if (payer < 0 || w.planets[at(payer)].pirate || me(w, player).flagged == payer) return 0;
    if (theirs != kPirates && (theirs == kNone || !diplomacy::at_war(w, payer, theirs))) return 0;
    const double amount = w.config.bounty.share * hull.price;
    prizes::owe(w, payer, player, amount);
    return amount * w.config.player.pay;
}

}  // namespace

double ship_lost(World& w, Id player, Id id, std::size_t slot, bool by_player, Observer* observer) {
    const Character& victim = w.characters[at(id)];
    if (is_player(w, id) || slot >= victim.ships.size()) return 0;
    double owed = 0;
    if (by_player && is_player(w, player)) {
        const auto [x, y] = move::position(w, me(w, player));
        owed = player_kill(w, player, id, w.map.variants[at(victim.ships[slot])], victim.pirate ? port::area(w, player, x, y).holder : kNone);
        missions::player_hit(w, player, id, w.map.variants[at(victim.ships[slot])].price);
    }
    combat::lose_ship(w, id, slot, observer);
    Character& c = w.characters[at(id)];
    if (c.ships.empty()) c.staged = false;
    return owed;
}

void release(World& w, Id player, Id id, double x, double y, bool driven_off) {
    if (is_player(w, player)) me(w, player).last_engaged = w.now;
    for (Id g : group(w, id)) {
        Character& c = w.characters[at(g)];
        if (!c.staged) continue;
        c.staged = false;
        c.last_engaged = w.now;
        if (!c.alive || c.planet != kNone) continue;
        if (member(w, g)) {  // back to its army
            c.munitions += w.config.fleet.munitions_per_power * ships::fleet(w, c).combat;
            continue;
        }
        c.munitions += w.config.fleet.munitions_per_power * ships::fleet(w, c).combat;  // MIL-4
        if (!c.route.empty()) {
            move::rejoin(w, g, x, y);
            if (driven_off && c.activity == Activity::Raiding) move::cut_hold(w, g);
        } else if (c.escorting == kNone && c.last_planet != kNone) {
            // An escort whose merchant was lost goes back to where it last landed (TRD-8).
            c.planet = c.last_planet;
            c.activity = Activity::Idle;
            c.idle_since = w.now;
            chars::wake(w, g, w.now + kHour);
        }
    }
}

// ---- Its battles ----

namespace {

Id side_root(const World& w, const Battle& b, int side) {
    const std::vector<Id>& s = b.sides[at(side)];
    return s.empty() ? kNone : chars::faction_of(w, w.characters[at(s[0])]);
}

bool holds(const Battle& b, Id battle, const Character& c) { return b.staged && c.battle == battle; }

}  // namespace

Id start_battle(World& w, Id attacker, Id defender, double x, double y) {
    const std::vector<Id> a = group(w, attacker), d = group(w, defender);
    for (Id id : {a[0], d[0]}) {
        const Character& c = w.characters[at(id)];
        if (is_player(w, id) || !c.alive || c.staged || c.battle != kNone || c.army != kNone || c.planet != kNone || c.route.empty()) return kNone;
    }
    if (a[0] == d[0]) return kNone;
    for (Id id : a) move::pause(w, id);
    for (Id id : d) move::pause(w, id);
    for (Id id : a) move::shift(w, id, x, y);
    for (Id id : d) move::shift(w, id, x, y);
    return combat::start_in_space(w, a, d, x, y, nullptr);
}

bool take_battle(World& w, Id battle) {
    Battle& b = w.battles[at(battle)];
    if (!b.alive || b.staged || b.planet != kNone || b.sides[0].empty() || b.sides[1].empty()) return false;
    b.staged = true;
    return true;
}

int battle_stance(const World& w, Id player, Id battle, int side, int player_side) {
    const Battle& b = w.battles[at(battle)];
    if (!b.alive || b.sides[at(side)].empty()) return 0;
    std::array<std::vector<Id>, 2> who = b.sides;
    std::array<double, 2> power = {combat::power(w, b, 0), combat::power(w, b, 1)};
    if (is_player(w, player) && (player_side == 0 || player_side == 1)) {
        who[at(player_side)].push_back(player);
        power[at(player_side)] += group_power(w, player);
    }
    return static_cast<int>(
        combat::stance(w, who[at(side)], power[at(side)], who[at(1 - side)], power[at(1 - side)], kNone, b.x, b.y, true));
}

double battle_ship_lost(World& w, Id player, Id battle, Id id, std::size_t slot, Id killer, int player_side, Observer* observer) {
    Character& c = w.characters[at(id)];
    if (is_player(w, id) || !holds(w.battles[at(battle)], battle, c) || slot >= c.ships.size()) return 0;
    const int side = side_of(w, battle, id);
    const ShipVariant& hull = w.map.variants[at(c.ships[slot])];
    const Id theirs = chars::faction_of(w, c), mine = side_root(w, w.battles[at(battle)], side);
    const Id foe = side_root(w, w.battles[at(battle)], 1 - side);
    w.battles[at(battle)].lost[at(side)] += hull.combat;
    diplomacy::record_loss(w, mine, foe, 0, hull.combat);
    double owed = 0;
    if (killer != kNone) {
        if (c.pirate) missions::fleet_hit(w, id, hull.price);  // PIR-23
        if (killer == player) {  // whose side it says, and so whose kill it can pay for
            owed = player_kill(w, player, id, hull, player_side == 1 - side ? foe : kNone);
            missions::player_hit(w, player, id, hull.price);
        }
        if (!is_player(w, killer)) prizes::credit(w, {{killer, 1}}, theirs, hull.price);
    }
    combat::lose_ship(w, id, slot, observer);
    if (w.characters[at(id)].battle != battle) {  // the fleet went with it
        std::vector<Id>& s = w.battles[at(battle)].sides[at(side)];
        s.erase(std::remove(s.begin(), s.end(), id), s.end());
    }
    return owed;
}

void battle_away(World& w, Id battle, const std::vector<Fighter>& who) {
    Battle& b = w.battles[at(battle)];
    for (const Fighter& f : who) {
        if (!holds(b, battle, w.characters[at(f.character)])) continue;
        for (std::vector<Id>& s : b.sides) s.erase(std::remove(s.begin(), s.end(), f.character), s.end());
        ++w.ledger.escapes;
        move::shift(w, f.character, f.x, f.y);
        combat::got_away(w, f.character);
    }
}

int release_battle(World& w, Id player, Id battle, const std::vector<Fighter>& where, int player_side, Observer* observer) {
    Battle& b = w.battles[at(battle)];
    if (!b.alive || !b.staged) return -1;
    b.staged = false;
    double x = 0, y = 0, n = 0;
    for (const Fighter& f : where) {
        if (w.characters[at(f.character)].battle != battle) continue;
        move::shift(w, f.character, f.x, f.y);
        x += f.x, y += f.y, ++n;
    }
    if (n > 0) b.x = x / n, b.y = y / n;
    const bool joined = is_player(w, player) && (player_side == 0 || player_side == 1);
    if (joined) me(w, player).last_engaged = w.now;
    if (!b.sides[0].empty() && !b.sides[1].empty()) return -1;
    const int winner = b.sides[0].empty() ? 1 : 0;
    if (joined && winner == player_side) {
        for (Id f : b.sides[at(winner)]) {
            const Character& c = w.characters[at(f)];
            opinion::deed(w, f, player, DeedKind::HelpSent, observer);
            if (c.pirate) pirates::set_relation(w, me(w, player), pirates::relation(w, me(w, player)) + w.config.deed.amount[at(static_cast<Id>(DeedKind::HelpSent))]);
        }
    }
    combat::conclude(w, battle, winner, observer);
    return winner;
}

// ---- Sieges ----

SiegeView siege_at(const World& w, Id planet) {
    const Planet& p = w.planets[at(planet)];
    SiegeView v{.down = p.down, .breach = p.breach};
    v.levels = {p.levels[static_cast<std::size_t>(Project::Stations)], p.levels[static_cast<std::size_t>(Project::Planetary)]};
    if (p.siege != kNone && w.sieges[at(p.siege)].alive) {
        const Siege& s = w.sieges[at(p.siege)];
        v.siege = p.siege, v.army = s.army, v.staged = s.staged;
    }
    return v;
}

Id start_siege(World& w, Id planet, Id from, const std::vector<ShipClass>& hulls) {
    const Id a = fealty::root_of(w, from), b = fealty::root_of(w, planet);
    if (a == b || hulls.empty() || w.planets[at(planet)].siege != kNone) return kNone;
    if (authority::home(w, a) || authority::home(w, b)) return kNone;  // FAC-13
    if (!diplomacy::at_war(w, a, b)) diplomacy::declare_war(w, a, b, nullptr);
    Army army{.home = from, .target = planet, .action = ArmyAction::Besiege, .planet = planet};
    for (ShipClass cls : hulls) {
        const Id id = chars::spawn(w, from);
        Character& c = w.characters[at(id)];
        c.ships = {ships::variant(w.map, c.culture, cls)};
        c.wealth = 1e6;
        c.planet = kNone;
        c.army = static_cast<Id>(w.armies.size());
        c.activity = Activity::Army;
        ++c.travel_seq;
        army.members.push_back(id);
    }
    army.commissioner = army.members.front();
    army.formed = w.now;
    army.wage = 1;
    w.armies.push_back(army);
    armies::lay_siege(w, static_cast<Id>(w.armies.size() - 1), nullptr);
    return w.planets[at(planet)].siege;
}

std::vector<Traveller> holding(const World& w, Id planet) {
    std::vector<Traveller> out;
    const Planet& p = w.planets[at(planet)];
    for (Id id : armies::ready(w, planet)) {
        const Character& c = w.characters[at(id)];
        if (is_player(w, id) || c.ships.empty()) continue;
        Traveller t{.leader = id, .faction = chars::faction_of(w, c), .seq = c.travel_seq};
        add_ships(w, t, id);
        t.x = p.x, t.y = p.y;
        t.side = 1;
        t.from = t.to = {.x = p.x, .y = p.y, .planet = planet};
        out.push_back(std::move(t));
    }
    return out;
}

bool take_siege(World& w, Id planet) {
    const SiegeView v = siege_at(w, planet);
    return v.siege != kNone && armies::stage(w, v.siege);
}

double siege_ship_lost(World& w, Id player, Id planet, Id id, std::size_t slot, Id killer, int player_side, Observer* observer) {
    const SiegeView v = siege_at(w, planet);
    Character& c = w.characters[at(id)];
    if (is_player(w, id) || slot >= c.ships.size() || v.siege == kNone || !v.staged) return 0;
    const Army& army = w.armies[at(v.army)];
    const int side = std::find(army.members.begin(), army.members.end(), id) != army.members.end() ? 0 : 1;
    const std::array<Id, 2> roots = {fealty::root_of(w, army.home), fealty::root_of(w, planet)};
    const ShipVariant& hull = w.map.variants[at(c.ships[slot])];
    const Id theirs = chars::faction_of(w, c);
    diplomacy::record_loss(w, roots[at(side)], roots[at(1 - side)], 0, hull.combat);
    double owed = 0;
    if (killer != kNone) {
        if (c.pirate) missions::fleet_hit(w, id, hull.price);
        if (killer == player) {
            owed = player_kill(w, player, id, hull, player_side == 1 - side ? roots[at(1 - side)] : kNone);
            missions::player_hit(w, player, id, hull.price);
        } else if (!is_player(w, killer)) {
            prizes::credit(w, {{killer, 1}}, theirs, hull.price);
        }
    }
    combat::lose_ship(w, id, slot, observer);
    return owed;
}

bool defence_lost(World& w, Id planet, std::size_t layer) {
    const SiegeView v = siege_at(w, planet);
    return v.staged && defences::lose_level(w, planet, layer);
}

bool mended(World& w, Id planet, Id id, ShipClass cls, double share, bool at_planet) {
    const double value = w.config.fleet.mend * share * w.map.variants[at(ships::variant(w.map, w.characters[at(id)].culture, cls))].price;
    if (at_planet) return defences::buy_repairs(w, planet, value);
    Character& c = w.characters[at(id)];
    if (c.munitions + value > c.wealth) return false;
    c.munitions += value;
    return true;
}

int siege_over(World& w, Id player, Id planet, Id siege, int player_side, Observer* observer) {
    const Id army = w.sieges[at(siege)].army;
    if (w.sieges[at(siege)].alive) {
        const double mine = is_player(w, player) && player_side >= 0 ? group_power(w, player) : 0;
        if (!armies::settle(w, siege, player_side == 0 ? mine : 0, player_side == 1 ? mine : 0, observer)) return 0;
    }
    armies::unstage(w, siege);
    const bool fell = w.planets[at(planet)].captured_at == w.now || fealty::same_faction(w, w.armies[at(army)].home, planet);
    if (is_player(w, player) && player_side >= 0) {
        me(w, player).last_engaged = w.now;
        // The winners think better of a player who fought for them (REL-3).
        if (player_side == (fell ? 0 : 1)) {
            const Id grateful = fell ? w.armies[at(army)].commissioner : w.planets[at(planet)].governor;
            if (grateful != kNone && w.characters[at(grateful)].alive) opinion::deed(w, grateful, player, DeedKind::HelpSent, observer);
        }
        if (player_side == 1) service::fought_for(w, player, planet, observer);  // whichever way it went (CHR-22)
    }
    return fell ? 2 : 1;
}

void release_siege(World& w, Id siege) { armies::unstage(w, siege); }

namespace {

// A faction, or the pirates, now has a quarrel with the player.
void cross(World& w, Id player, Id faction) {
    if (faction == kPirates) {
        pirates::set_relation(w, me(w, player), std::min(pirates::relation(w, me(w, player)), w.config.pirel.rest));
        me(w, player).tribute_until = 0;  // PIR-25
    } else if (faction >= 0 && faction != chars::faction_of(w, me(w, player))) {
        me(w, player).flagged = faction;
    }
}

}  // namespace

void provoked(World& w, Id player, Id id) {
    if (!is_player(w, player)) return;
    cross(w, player, chars::faction_of(w, w.characters[at(id)]));
    opinion::deed(w, id, player, DeedKind::Attacked);
}

void crossed(World& w, Id player, Id faction) {
    if (!is_player(w, player)) return;
    cross(w, player, faction);
    const Id leader = faction >= 0 ? w.planets[at(faction)].governor : kNone;
    if (leader != kNone) opinion::deed(w, leader, player, DeedKind::Attacked);
}

Tribute tribute(const World& w, Id player) {
    if (!is_player(w, player) || !me(w, player).alive) return {};
    const pirates::Tribute t = pirates::tribute(w, me(w, player));
    return {t.fee, t.cash, t.tons, w.config.pirate.tribute_days};
}

bool pay_tribute(World& w, Id player, Id pirate) {
    if (tribute(w, player).fee <= 0) return false;
    pirates::pay_tribute(w, player, pirate, nullptr);
    if (pirate != kNone) {
        const auto [x, y] = move::position(w, me(w, player));
        risk::seen_raiding(w, pirate, x, y);
        risk::add_raid(w, x, y);
    }
    return true;
}

bool pay(World& w, Id player, Id to, double amount) {
    if (!is_player(w, player) || !(amount > 0) || is_player(w, to)) return false;  // nor another player: that isn't a rule yet
    if (to != kNone && (to < 0 || to >= static_cast<Id>(w.characters.size()) || !w.characters[at(to)].alive)) return false;
    Character& c = w.characters[at(player)];
    if (c.wealth < amount) return false;
    c.wealth -= amount;
    if (to != kNone) w.characters[at(to)].wealth += amount;
    else w.ledger.money_sunk += amount;
    return true;
}

void earn(World& w, Id player, double amount) {
    if (!is_player(w, player) || !(amount > 0)) return;
    me(w, player).wealth += amount;
    w.ledger.free_money += amount;
}

std::vector<Id> enemies(const World& w, Id player) {
    std::vector<Id> out;
    if (!is_player(w, player)) return out;
    const Id mine = armadas::fights_for(w, player), flagged = me(w, player).flagged;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].liege != kNone || w.planets[at(p)].pirate) continue;
        if (p == flagged || (mine >= 0 && p != mine && diplomacy::at_war(w, mine, p))) out.push_back(p);
    }
    return out;
}

std::vector<Regard> regard(const World& w, Id player, double least) {
    std::vector<Regard> out;
    if (!is_player(w, player)) return out;
    for (Id i = 0; i < static_cast<Id>(w.characters.size()); ++i) {
        const Character& c = w.characters[at(i)];
        if (is_player(w, i) || !c.alive || (c.governs == kNone && c.stewards == kNone)) continue;
        const double value = opinion::get(w, i, player);
        if (std::abs(value) >= least) out.push_back({i, value});
    }
    std::stable_sort(out.begin(), out.end(), [](const Regard& a, const Regard& b) { return std::abs(a.opinion) > std::abs(b.opinion); });
    return out;
}

double pirates_opinion(const World& w, Id player) { return !is_player(w, player) ? 0 : pirates::relation(w, me(w, player)); }

double owed(const World& w, Id player) {
    double sum = 0;
    if (!is_player(w, player)) return 0;
    for (const Planet& p : w.planets) {
        for (const Owed& o : p.bounties) sum += o.character == player ? o.amount : 0;
    }
    return sum * w.config.player.pay;
}

void helped(World& w, Id player, Id planet) {
    if (!is_player(w, player)) return;
    const Id governor = w.planets[at(planet)].governor;
    if (governor != kNone) opinion::deed(w, governor, player, DeedKind::JobDone);
    const auto [x, y] = move::position(w, me(w, player));
    risk::add_patrol(w, x, y, 1);
}

}  // namespace lattice::stage
