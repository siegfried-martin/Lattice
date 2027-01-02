#include "war/armies.hpp"

#include <algorithm>
#include <map>
#include <cmath>
#include <limits>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "economy/projects.hpp"
#include "politics/budget.hpp"
#include "politics/civil.hpp"
#include "politics/fealty.hpp"
#include "politics/governor.hpp"
#include "politics/opinion.hpp"
#include "politics/roles.hpp"
#include "politics/votes.hpp"
#include "war/armadas.hpp"
#include "war/combat.hpp"
#include "war/defences.hpp"
#include "war/diplomacy.hpp"
#include "war/gates.hpp"
#include "war/loans.hpp"
#include "war/prizes.hpp"
#include "info/facts.hpp"
#include "pirates/pirates.hpp"
#include "war/raids.hpp"

namespace lattice::armies {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

double income(const World& w, Id p) {
    return std::max(0.0, w.planets[at(p)].income_avg) * static_cast<double>(w.config.time.payment_days);
}

}  // namespace

std::vector<Id> marchers(const World& w, std::vector<Id> fleets, Id from, Id to) {
    if (from == to || w.derived.route(from, to).lattice <= 0) return fleets;
    const auto rides = [&](Id id) { return move::uses_lattice(w, w.characters[at(id)]); };
    if (std::any_of(fleets.begin(), fleets.end(), rides)) std::erase_if(fleets, [&](Id id) { return !rides(id); });
    return fleets;
}

std::vector<Id> ready(const World& w, Id planet, bool marching) {
    std::vector<Id> out;
    const Id gov = w.planets[at(planet)].governor;
    if (gov == kNone) return out;
    // The governor's own fleet (MIL-20): it defends at home, and marches only with a
    // steward to leave in charge.
    const Character& g = w.characters[at(gov)];
    // Only armed fleets defend: an unarmed hull doesn't hold a planet.
    if (g.alive && !is_player(w, gov) && g.planet == planet && g.army == kNone && g.battle == kNone && ships::fleet(w, g).combat > 0 &&
        (!marching || roles::can_sail(w, planet))) {
        out.push_back(gov);
    }
    for (Id k : w.characters[at(gov)].contracts) {
        const Contract& ct = w.contracts[at(k)];
        // A sworn scout defends home but doesn't march (INF-9, sweep round).
        const bool scout = ct.kind == ContractKind::Scout && ct.period > 0 && !marching;
        if (!ct.alive || (ct.kind != ContractKind::Service && !scout) || ct.employer != gov) continue;
        const Character& c = w.characters[at(ct.employee)];
        if (c.alive && c.activity == Activity::Serving && c.planet == planet && c.army == kNone && c.battle == kNone &&
            ships::fleet(w, c).combat > 0) {
            out.push_back(ct.employee);
        }
    }
    return out;
}

namespace {

double fleet_power(const World& w, const std::vector<Id>& ids) {
    double p = 0;
    for (Id id : ids) p += ships::fleet(w, w.characters[at(id)]).combat;
    return p;
}

double win_chance(double attack, double defence) {
    const double a = attack * attack, d = defence * defence;
    return a + d > 0 ? a / (a + d) : 0;
}

// How fast a siege goes: the attacker's part of all the fire there (MIL-10).
double win_ratio(double attack, double defence) { return attack > 0 ? attack / (attack + std::max(0.0, defence)) : 0; }

// Whether an army is at a planet of its own faction to hold it if it's attacked (MIL-10): one
// covering it, one that came to help, or one gathering there.
bool holds(const World& w, const Army& a, Id planet) {
    return a.alive && a.planet == planet && (a.action == ArmyAction::Garrison || a.action == ArmyAction::Muster) &&
           fealty::same_faction(w, a.home, planet);
}

double speed(const World& w, const Army& a) {
    double s = 0;
    for (Id id : a.members) {
        const double f = ships::fleet(w, w.characters[at(id)]).speed;
        s = s == 0 ? f : std::min(s, f);
    }
    return s;
}

void attach(World& w, Id army, Id id) {
    Character& c = w.characters[at(id)];
    c.army = army;
    c.activity = Activity::Army;
}

void release(World& w, Id id, Id where) {
    Character& c = w.characters[at(id)];
    if (!c.alive) return;
    c.army = kNone;
    if (c.planet == kNone && c.route.empty()) {  // carried with the army; one on its own way keeps going
        c.planet = where;
        c.last_planet = where;
        c.route.clear();
        c.leg = 0;
        ++c.travel_seq;
    }
    c.activity = Activity::Idle;
    chars::wake(w, id, w.now);
}

void start_leg(World& w, Id id) {
    Army& a = w.armies[at(id)];
    Leg& l = a.route[at(a.leg)];
    if (l.kind == LegKind::Lattice) {
        // Each fleet pays its own fuel at entry (SYS-21).
        for (Id m : a.members) {
            Character& c = w.characters[at(m)];
            if (c.last_planet == kNone) continue;
            move::buy_fuel(w, c, c.last_planet, move::fuel_units(w, l.lattice_length, c.ships.size()));
        }
    }
    move::fly_if_dark(w, l);
    l.depart = w.now;
    l.arrive = w.now + move::leg_time(w, l, speed(w, a));
    w.events.push({.time = l.arrive, .kind = EventKind::ArmyArrive, .record = id, .a = a.travel_seq});
}

// An army leaving a gate it held stops holding it (MIL-17).
void leave_gate(World& w, Id id) {
    Army& a = w.armies[at(id)];
    if (a.node != kNone && !w.gates.empty() && w.gates[at(a.node)].garrison == id) w.gates[at(a.node)].garrison = kNone;
}

const Facts* army_facts(const World& w, const Army& a) { return &w.characters[at(a.commissioner)].facts; }

// To a planet, or to a gate (MIL-17), from where it stands: a planet or a gate.
void go(World& w, Id id, Id dest, Id dest_node = kNone) {
    Army& a = w.armies[at(id)];
    if (a.planet == kNone && a.node == kNone) return;  // already on its way; its arrival decides what's next
    std::vector<Leg> route = way(w, id, dest, dest_node);
    if (route.empty()) {
        disband(w, id, nullptr);
        return;
    }
    leave_gate(w, id);
    a.route = std::move(route);
    a.leg = 0;
    ++a.travel_seq;
    a.planet = kNone;
    a.node = kNone;
    for (Id m : a.members) {
        Character& c = w.characters[at(m)];
        if (c.governs != kNone && c.governs == c.planet) roles::handover(w, c.governs);  // leaving home (SYS-22)
        c.planet = kNone;
        c.route.clear();
        ++c.travel_seq;
    }
    start_leg(w, id);
}

void retreat(World& w, Id id, Observer* observer) {
    Army& a = w.armies[at(id)];
    if (a.members.empty()) {
        disband(w, id, observer);
        return;
    }
    for (Id m : std::vector<Id>(a.called)) release(w, m, w.characters[at(m)].planet != kNone ? w.characters[at(m)].planet : a.home);
    a.called.clear();
    a.action = ArmyAction::Retreat;
    a.target = kNone;
    a.target_node = kNone;
    a.next = kNone;
    a.saving = kNone;
    if (a.planet == kNone && a.node == kNone) return;  // on the move: it heads home when it arrives
    if (a.planet == a.home) {
        disband(w, id, observer);
        return;
    }
    go(w, id, a.home);
}

void end_siege(World& w, Id siege, Observer* observer, const char* why, bool fell = false) {
    Siege& s = w.sieges[at(siege)];
    if (!s.alive) return;
    s.alive = false;
    if (observer) {
        const Army& army = w.armies[at(s.army)];
        observer->log(w.now, "siege.end", siege,
                      std::string(why) + " at " + std::to_string(s.planet) + " power " + std::to_string(power(w, army)) +
                          " static " + std::to_string(s.node != kNone ? 0.0 : defences::power(w, s.planet)));
    }
    if (s.node != kNone) {
        w.gates[at(s.node)].siege = kNone;
        return;
    }
    const Id t = s.planet;
    w.planets[at(t)].siege = kNone;
    // Those who came to help go home (MIL-11), and if it fell, so does everyone else holding it.
    // An armada still standing looks further (MIL-28).
    for (Id g = 0; g < static_cast<Id>(w.armies.size()); ++g) {
        if (holds(w, w.armies[at(g)], t) && (fell || (w.armies[at(g)].relief && !w.armies[at(g)].guard))) retreat(w, g, observer);
    }
    if (!fell) projects::after_siege(w, t, observer);  // what was destroyed is to be repaired (PRD-21)
}

// A siege was broken: whoever came to help is owed what a capture would pay, split by strength
// (MIL-28, hold round).
void reward_saviours(World& w, Id siege, Observer* observer) {
    const Siege& s = w.sieges[at(siege)];
    if (s.node != kNone) return;
    std::vector<Id> came;
    double total = 0;
    for (Id g = 0; g < static_cast<Id>(w.armies.size()); ++g) {
        const Army& a = w.armies[at(g)];
        if ((a.saving != siege && !a.guard) || !holds(w, a, s.planet) || a.members.empty()) continue;
        came.push_back(g);
        total += power(w, a);
    }
    if (total <= 0) return;
    const double bonus = w.config.bounty.planet_months * income(w, s.planet);
    for (Id g : came) prizes::reward(w, g, siege, bonus * power(w, w.armies[at(g)]) / total, observer, true);
}

// A siege goes on a day from now, and not before: one round a day, whatever was due.
void next_round(World& w, Id siege) {
    w.sieges[at(siege)].next = w.now + kDay;
    w.events.push({.time = w.now + kDay, .kind = EventKind::SiegeRound, .record = siege});
}

// A battle at a gate, there rather than at a planet (MIL-17).
Id fight_at_gate(World& w, Id node, std::vector<Id> attackers, std::vector<Id> defenders, Id army0, Id army1, Observer* observer) {
    const Id b = combat::start(w, std::move(attackers), std::move(defenders), kNone, false, army0, army1, observer);
    w.battles[at(b)].x = w.map.nodes[at(node)].x;
    w.battles[at(b)].y = w.map.nodes[at(node)].y;
    return b;
}

// The holder's faction's armies garrisoning a gate.
std::vector<Id> gate_guards(const World& w, Id node, Id& first) {
    std::vector<Id> out;
    first = kNone;
    const Id h = gates::holder(w, node);
    for (Id g = 0; g < static_cast<Id>(w.armies.size()); ++g) {
        const Army& other = w.armies[at(g)];
        if (!other.alive || other.action != ArmyAction::Garrison || other.node != node || !fealty::same_faction(w, other.home, h)) continue;
        if (first == kNone) first = g;
        for (Id m : other.members) out.push_back(m);
    }
    return out;
}

void besiege_gate(World& w, Id id, Observer* observer) {
    Army& a = w.armies[at(id)];
    const Id n = a.node, h = gates::holder(w, n);
    a.action = ArmyAction::Besiege;
    w.sieges.push_back({.planet = h, .node = n, .army = id, .start = w.now, .called = true, .defence0 = w.gates[at(n)].defence});
    const auto siege = static_cast<Id>(w.sieges.size() - 1);
    a.siege = siege;
    w.gates[at(n)].siege = siege;
    ++w.ledger.gate_attacks;
    if (observer) observer->log(w.now, "gate.attacked", n, "army " + std::to_string(id) + " at holder " + std::to_string(h));
    // The holder, beside its gate, knows at once and calls for help (MIL-11).
    w.events.push({.time = w.now + kHour, .kind = EventKind::CallForHelp, .record = siege, .a = h});
    Id garrison = kNone;
    std::vector<Id> defenders = gate_guards(w, n, garrison);
    armadas::rally(w, siege, observer);  // MIL-26
    if (!defenders.empty()) {
        fight_at_gate(w, n, w.armies[at(id)].members, defenders, id, garrison, observer);  // rally may have moved the armies
        return;
    }
    next_round(w, siege);
}

// The gate is shut to the planet's friends: on through open space to the planet (MIL-28).
void storm(World& w, Id id) {
    Army& a = w.armies[at(id)];
    a.target = a.next;
    a.target_node = a.next = kNone;
    a.action = ArmyAction::Move;
    go(w, id, a.target);
}

// An army reached the gate it was sent to (MIL-17).
void at_gate(World& w, Id id, Observer* observer) {
    Army& a = w.armies[at(id)];
    const Id n = a.node, h = gates::holder(w, n);
    const Gate& g = w.gates[at(n)];
    const Id faction = fealty::root_of(w, a.home);
    for (Id m : a.members) gates::observe(w, w.characters[at(m)].facts, n);
    if (a.action == ArmyAction::Retreat || n != a.target_node || h == kNone) {
        retreat(w, id, observer);
        return;
    }
    if (a.relief) {
        if (g.siege != kNone && w.sieges[at(g.siege)].alive) {
            const Id besiegers = w.sieges[at(g.siege)].army;
            fight_at_gate(w, n, w.armies[at(besiegers)].members, a.members, besiegers, id, observer);
            return;
        }
        if (g.captor == kNone && a.wage > 0) {
            retreat(w, id, observer);  // hired for a fight that's over (MIL-26)
            return;
        }
        if (g.captor == kNone) {
            // Here before the attack, or after it failed: hold the gate a while.
            a.action = ArmyAction::Garrison;
            w.events.push({.time = w.now + w.config.army.muster_days * kDay, .kind = EventKind::ArmyMuster, .record = id,
                           .a = a.travel_seq + 1});
            return;
        }
        // Too late: it's blockaded. Take it back.
    }
    if (g.captor != kNone) {
        const Id captor = gates::captor_faction(w, n);
        if (captor == faction && a.next != kNone && diplomacy::hostile_planets(w, a.home, a.next)) {
            storm(w, id);  // its own faction has it: on to the planet (MIL-28)
            return;
        }
        if (captor == faction || !fealty::same_faction(w, h, a.home)) {
            retreat(w, id, observer);  // already ours, or not ours to take back
            return;
        }
        const Id held = g.garrison;
        if (held != kNone && w.armies[at(held)].alive && !w.armies[at(held)].members.empty()) {
            fight_at_gate(w, n, a.members, w.armies[at(held)].members, id, held, observer);
            return;
        }
        gates::retake(w, n, observer);  // nobody holds it (MIL-17)
        retreat(w, id, observer);
        return;
    }
    if (w.planets[at(h)].pirate || !diplomacy::hostile_planets(w, a.home, h)) {
        retreat(w, id, observer);
        return;
    }
    besiege_gate(w, id, observer);
}

// FAC-8: keep or grant, down the tree from the commissioner (proposed scores):
// keep = 1 - value.protect x the keeper's travel days to the planet;
// grant to vassal V = fealty.w_favor x favor / 100 + its tribute rate (the share that still
// comes back up) - value.protect x V's travel days. The highest wins; a grant recurses at V.
Id keep_or_grant(World& w, Id keeper, Id target, Observer* observer) {
    const auto& c = w.config;
    for (;;) {
        const Id gov = w.planets[at(keeper)].governor;
        const double keep = 1 - c.value.protect * w.derived.travel(keeper, target);
        Id best = kNone;
        double best_score = keep;
        const std::vector<Id> vassals = fealty::vassals(w, keeper);
        for (Id v : vassals) {
            if (v == target) continue;
            const double favor = opinion::get(w, gov, w.planets[at(v)].governor);
            const double score = c.fealty.w_favor * favor / 100 + w.planets[at(v)].tribute_rate - c.value.protect * w.derived.travel(v, target);
            if (score > best_score) best_score = score, best = v;
        }
        if (best == kNone) return keeper;
        opinion::deed(w, w.planets[at(best)].governor, gov, DeedKind::PlanetGranted, observer);
        for (Id v : vassals) {
            // Nearer the planet than the keeper and passed over (REL-3).
            if (v != best && v != target && w.derived.travel(v, target) < w.derived.travel(keeper, target)) {
                opinion::deed(w, w.planets[at(v)].governor, gov, DeedKind::PassedOver, observer);
            }
        }
        keeper = best;
    }
}

// FAC-9, SYS-22: the keeper chooses among its commanders and the army that took the
// planet by the governor post's fitness, plus fealty.capture_bonus for the army's leader;
// else from the fallback pool; else none (the caller generates one).
Id choose_governor(const World& w, Id keeper, const Army& army, Id planet) {
    const Id gov = w.planets[at(keeper)].governor;
    std::vector<Id> pool = army.members;
    for (Id k : w.characters[at(gov)].contracts) {
        const Contract& ct = w.contracts[at(k)];
        if (!ct.alive || ct.kind != ContractKind::Service || ct.employer != gov || is_player(w, ct.employee)) continue;
        const Character& c = w.characters[at(ct.employee)];
        if (c.planet != kNone && c.army == kNone && c.battle == kNone) pool.push_back(ct.employee);
    }
    // A player, if they've asked for one (CHR-17, CHR-24): serving the keeper, or here with the army.
    for (const Player& pl : w.players) {
        if (!pl.seeks_seat) continue;
        const Id k = contracts::held(w, pl.character, ContractKind::Service);
        if ((k != kNone && w.contracts[at(k)].employer == gov) || armadas::hired(w, pl.character, army) > 0) pool.push_back(pl.character);
    }
    const Id best = roles::best_governor(w, pool, gov, planet, army.commissioner);
    return best != kNone ? best : roles::best_governor(w, roles::fallback_pool(w, planet), gov, planet);
}

void capture(World& w, Id siege, Observer* observer) {
    const Siege s = w.sieges[at(siege)];
    end_siege(w, siege, observer, "captured", true);
    // A faction's last planet falls with the faction's money on it (FAC-23).
    if (w.planets[at(s.planet)].liege == kNone && fealty::vassals(w, s.planet).empty()) fealty::close_treasury(w, s.planet);
    prizes::take_spoils(w, siege, observer);  // from its treasury, before anything else (MIL-19)
    prizes::reward(w, s.army, siege, w.config.bounty.planet_months * income(w, s.planet), observer);  // its root's (MIL-28)
    Army& army = w.armies[at(s.army)];
    const Id t = s.planet;
    Planet& planet = w.planets[at(t)];
    const auto& cap = w.config.capture;
    planet.captured_at = w.now;

    // FAC-10: capture costs prosperity: a shock, then recovery toward the target (SYS-1).
    planet.happiness -= cap.happiness_drop;
    planet.order = std::min(planet.order, cap.order);  // and its order (PRD-22)
    for (int g = 0; g < kGoodCount; ++g) {
        w.ledger.destroyed[at(g)] += planet.stock[at(g)] * cap.stock_loss;
        planet.stock[at(g)] *= 1 - cap.stock_loss;
    }
    planet.population *= 1 - cap.pop_loss;

    const Id old_root = fealty::root_of(w, t);
    const Id winner_root = fealty::root_of(w, army.home);
    diplomacy::record_loss(w, old_root, winner_root, 1, 0);
    const bool was_pirate = planet.pirate;
    pirates::restore(w, t);  // back to its old production (PIR-3, MIL-12)

    // The deposed governor stays, as a character with no planet; those it paid lose their
    // contracts with it.
    const Id old_gov = planet.governor;
    Character& deposed = w.characters[at(old_gov)];
    for (Id k : std::vector<Id>(deposed.contracts)) {
        if (w.contracts[at(k)].employer == old_gov) contracts::end(w, k);
    }
    deposed.governs = kNone;
    if (Player* theirs = player_of(w, old_gov)) theirs->fall = {t, Fall::Captured, w.now};
    else deposed.activity = Activity::Idle;
    chars::wake(w, old_gov, w.now + kDay);

    // Its vassals stay with the old faction: under its old liege, or, if it was the root,
    // under the one with the biggest branch, which becomes the new root and takes over its
    // wars (MOD-5, FAC-17, court round).
    const std::vector<Id> below = fealty::vassals(w, t);
    if (planet.liege != kNone) {
        for (Id v : below) fealty::swear(w, v, planet.liege);
    } else if (was_pirate) {
        // A pirate planet has no vassals.
    } else if (!below.empty()) {
        const Id heir = fealty::heir(w, t);
        fealty::swear(w, heir, kNone);
        for (Id v : below) {
            if (v != heir) fealty::swear(w, v, heir);
        }
        diplomacy::move_root(w, t, heir);
    } else {
        diplomacy::forget(w, t);  // the faction is gone
        prizes::move(w, t, kNone);
    }

    // FAC-18, FAC-19: the faction decides which lord receives it, and that lord keeps or
    // grants it down its branch (FAC-8). The lords who sent commanders are candidates.
    // So are those who came themselves.
    std::vector<votes::Part> parts;
    const double hired = armadas::hired(w, army), all = std::max(1e-9, power(w, army) + hired);
    for (const Player& pl : w.players) {
        const double theirs = armadas::hired(w, pl.character, army);
        if (theirs > 0 && w.characters[at(pl.character)].governs != kNone) parts.push_back({w.characters[at(pl.character)].governs, theirs / all});
    }
    for (Id m : army.members) {
        const double share = ships::fleet(w, w.characters[at(m)]).combat / all;
        if (w.characters[at(m)].governs != kNone) parts.push_back({w.characters[at(m)].governs, share});
        const Id k = contracts::held(w, m, ContractKind::Service);
        if (k == kNone) continue;
        const Contract& ct = w.contracts[at(k)];
        parts.push_back({ct.loan != kNone ? w.loans[at(ct.loan)].lender : w.characters[at(ct.employer)].governs, share});
    }
    const double worth = std::clamp(income(w, t) / std::max(1.0, income(w, army.home)), 0.0, 2.0);
    const Id leader = army.commissioner;
    const votes::Award award = votes::conquest(w, army.home, army.sponsor != kNone ? army.sponsor : leader, parts, t, worth, observer);
    // It's kept or granted down the branch of the lord who won it, or of the root when a leader
    // with no planet is to govern it: under whom is geography's choice (FAC-8).
    const Id keeper = keep_or_grant(w, award.planet, t, observer);
    Id chosen = award.governor == kNone ? choose_governor(w, keeper, army, t) : award.governor;
    fealty::swear(w, t, keeper);
    if (chosen == kNone) {
        chosen = roles::generate(w, t);  // every planet always has a governor (FAC-1)
    } else if (std::find(army.members.begin(), army.members.end(), chosen) != army.members.end()) {
        // From the army at the planet: it lands there.
        Character& g = w.characters[at(chosen)];
        leave(w, s.army, chosen);
        g.army = kNone;
        g.battle = kNone;
        g.planet = t;
        g.last_planet = t;
        g.route.clear();
        ++g.travel_seq;
    }
    roles::seat(w, t, chosen, observer);
    planet.governor_stipend = 0;
    planet.vacant_since = kNever;
    planet.succession_at = kNever;
    defences::captured(w, t);
    ++w.ledger.captures;
    if (observer) {
        observer->log(w.now, "planet.captured", t,
                      "by army " + std::to_string(s.army) + " kept by " + std::to_string(keeper) + " governor " + std::to_string(chosen));
    }
    // It stays on while the planet's defences are rebuilt (MIL-12), whoever the planet went to,
    // and catches whoever comes too late to save it. Its leader looks further after that.
    Army& held = w.armies[at(s.army)];
    if (chosen == leader) held.commissioner = leader;  // its governor now, and it still pays them
    held.target = kNone;
    if (!armadas::stay(w, s.army, observer) && !armadas::carry_on(w, s.army, observer)) disband(w, s.army, observer);
}

// A fleet that came to save a planet finds it fallen, and the armada that took it still there
// (MIL-12): they fight, beside the planet's new defenders. False if nobody's there to stop it.
bool caught(World& w, Id id, Observer* observer) {
    const Army& a = w.armies[at(id)];
    const Id t = a.planet;
    if (!a.relief || a.target_node != kNone || a.members.empty() || w.planets[at(t)].siege != kNone || !diplomacy::hostile_planets(w, a.home, t)) return false;
    for (Id g = 0; g < static_cast<Id>(w.armies.size()); ++g) {
        const Army& held = w.armies[at(g)];
        if (!held.alive || held.relief || held.action != ArmyAction::Garrison || held.planet != t || !fealty::same_faction(w, held.home, t)) continue;
        if (held.members.empty() || w.characters[at(held.members.front())].battle != kNone) continue;
        std::vector<Id> holders = held.members;
        for (Id d : ready(w, t)) holders.push_back(d);
        ++w.ledger.strays;
        if (observer) {
            observer->log(w.now, "army.caught", id, "at " + std::to_string(t) + " by " + std::to_string(g) + " power " + std::to_string(power(w, a)) +
                                                        " against " + std::to_string(power(w, held)));
        }
        combat::start(w, a.members, holders, t, true, id, g, observer);
        return true;
    }
    return false;
}

// Whether those holding a planet with no defences left would stand and fight for it (SYS-14).
bool last_stand(const World& w, Id siege, double attack, double beside) {
    const Siege& s = w.sieges[at(siege)];
    const std::vector<Id> out = holders(w, s.planet);
    const Army& a = w.armies[at(s.army)];
    if (out.empty() || a.members.empty() || fleet_power(w, out) <= 0) return false;
    const Planet& p = w.planets[at(s.planet)];
    return combat::stance(w, out, fleet_power(w, out) + beside, a.members, attack, s.planet, p.x, p.y) == combat::Stance::Attack;
}

// Those holding a besieged planet come out to fight once they'd win in the open beside what its
// defences fire, and no longer need the cover (MIL-10, hold round). False if they don't.
bool sortie(World& w, Id siege, Observer* observer, bool last = false) {
    const Siege& s = w.sieges[at(siege)];
    if (!s.alive || s.node != kNone || s.staged) return false;  // on screen, everyone's at it already
    const Army& a = w.armies[at(s.army)];
    for (Id m : a.members) {
        if (w.characters[at(m)].battle != kNone) return false;  // they're at it already
    }
    const Id t = s.planet;
    const std::vector<Id> out = holders(w, t);
    if (out.empty() || a.members.empty()) return false;
    const double fleets = fleet_power(w, out), fire = defences::layer_fire(w, t), attack = power(w, a);
    // With nothing left to hide behind, they make a stand if they'd stand at all (SYS-14).
    const bool stand = last && last_stand(w, siege, attack, 0);
    if (!stand && win_chance(fleets + fire, attack) < w.config.army.min_win) return false;
    Id first = kNone;
    for (Id g = 0; g < static_cast<Id>(w.armies.size()) && first == kNone; ++g) {
        if (holds(w, w.armies[at(g)], t) && !w.armies[at(g)].members.empty()) first = g;
    }
    ++w.ledger.sorties;
    if (observer) {
        observer->log(w.now, "siege.sortie", siege, "power " + std::to_string(fleets) + " beside " + std::to_string(fire) + " against " + std::to_string(attack));
    }
    combat::start(w, a.members, out, t, true, s.army, first, observer);
    return true;
}

void besiege(World& w, Id id, Observer* observer) {
    Army& a = w.armies[at(id)];
    const Id t = a.target;
    a.action = ArmyAction::Besiege;
    w.sieges.push_back({.planet = t, .army = id, .start = w.now, .stations0 = w.planets[at(t)].stations,
                        .defence0 = w.planets[at(t)].defence});
    const auto siege = static_cast<Id>(w.sieges.size() - 1);
    a.siege = siege;
    w.planets[at(t)].siege = siege;
    if (Planet& p = w.planets[at(t)]; p.down[0] <= 0 && p.down[1] <= 0) {
        // They come in from the side they've come from, or where an earlier siege left it open (MIL-10).
        const Planet& home = w.planets[at(a.home)];
        p.breach = std::atan2(home.y - p.y, home.x - p.x);
    }
    ++w.ledger.sieges;
    if (observer) {
        const Planet& p = w.planets[at(t)];
        const double fixed = defences::power(w, t);
        observer->log(w.now, "siege.start", siege,
                      "army " + std::to_string(id) + " at " + std::to_string(t) + " power " + std::to_string(power(w, a)) +
                          " static " + std::to_string(fixed) + " ships " +
                          std::to_string(diplomacy::planet_power(w, t) - fixed) + " stations " + std::to_string(p.stations) +
                          " defence " + std::to_string(p.defence) + " liege_days " +
                          std::to_string(p.liege == kNone ? -1.0 : w.derived.travel(t, p.liege)));
    }
    // The besieged planet calls for help up the tree (MIL-11).
    const Id liege = w.planets[at(t)].liege;
    if (liege != kNone) {
        const Time trip = std::max<Time>(1, static_cast<Time>(w.derived.travel(t, liege) * kDay));
        w.events.push({.time = w.now + trip, .kind = EventKind::CallForHelp, .record = siege, .a = liege});
        w.sieges[at(siege)].called = true;
    }
    armadas::rally(w, siege, observer);  // and hires whoever of its faction will come (MIL-26)
    // Its commanders at home and any garrison come out if they can win; else they hold on under
    // its cover (MIL-10).
    if (!sortie(w, siege, observer)) next_round(w, siege);
}

// An army has come to help a besieged planet (MIL-11): it joins those holding it.
void join_defence(World& w, Id id, Id siege, Time stay, Observer* observer) {
    Army& a = w.armies[at(id)];
    a.action = ArmyAction::Garrison;
    a.saving = siege;
    ++w.ledger.helped;
    w.events.push({.time = w.now + stay, .kind = EventKind::ArmyMuster, .record = id, .a = a.travel_seq + 1});
    if (observer) {
        observer->log(w.now, "siege.helped", siege, "by army " + std::to_string(id) + " relief " + std::to_string(a.relief) + " power " +
                                                        std::to_string(power(w, a)) + " besiegers " +
                                                        std::to_string(power(w, w.armies[at(w.sieges[at(siege)].army)])));
    }
    sortie(w, siege, observer);
}

}  // namespace

double power(const World& w, const Army& a) { return fleet_power(w, a.members); }

Id gathers_at(const Army& a) { return a.relief && a.target_node == kNone && a.target != kNone ? a.target : a.home; }

std::vector<Id> holders(const World& w, Id planet) {
    std::vector<Id> out = ready(w, planet);
    for (const Army& a : w.armies) {
        if (!holds(w, a, planet)) continue;
        for (Id m : a.members) {
            if (w.characters[at(m)].battle == kNone) out.push_back(m);
        }
    }
    return out;
}

void divert(World& w, Id id, Id siege, Observer* observer) {
    Army& a = w.armies[at(id)];
    for (Id m : std::vector<Id>(a.called)) release(w, m, w.characters[at(m)].planet != kNone ? w.characters[at(m)].planet : a.home);
    a.called.clear();
    if (a.siege != kNone && w.sieges[at(a.siege)].alive) end_siege(w, a.siege, observer, "turned back");
    a.siege = a.target_node = a.next = kNone;
    a.target = w.sieges[at(siege)].planet;
    a.saving = siege;
    a.action = ArmyAction::Move;
    ++w.ledger.armadas_back;
    if (observer) {
        observer->log(w.now, "armada.back", id, "to " + std::to_string(a.target) + " siege " + std::to_string(siege) + " power " + std::to_string(power(w, a)));
    }
    go(w, id, a.target);
}

std::pair<double, double> position(const World& w, const Army& a) {
    if (a.planet != kNone) return {w.planets[at(a.planet)].x, w.planets[at(a.planet)].y};
    if (a.node != kNone) return {w.map.nodes[at(a.node)].x, w.map.nodes[at(a.node)].y};
    if (a.route.empty()) return {0, 0};
    const Leg& l = a.route[at(a.leg)];
    const double span = static_cast<double>(std::max<Time>(1, l.arrive - l.depart));
    const double t = std::clamp(static_cast<double>(w.now - l.depart) / span, 0.0, 1.0);
    return {l.x0 + (l.x1 - l.x0) * t, l.y0 + (l.y1 - l.y0) * t};
}

double guard_share(const Army& a, double power) { return a.guard && power > a.plan_power ? a.plan_power / power : 1; }

double odds(double attack, double defence) { return win_chance(attack, defence); }

Weighed weigh(const World& w, const Army& a, Id id) {
    const Config& c = w.config;
    const Character& ch = w.characters[at(id)];
    const ships::Fleet f = ships::fleet(w, ch);
    if (f.combat <= 0 || a.target == kNone) return {};
    const auto wages = [&](double days) { return a.wage * budget::stipend(w, ch) / static_cast<double>(c.time.payment_days) * days; };
    double worth = 0;
    for (Id v : ch.ships) worth += w.map.variants[at(v)].price;
    // What it's up against, and what it could kill and take there: the planet it's after,
    // and the gate on the way if that comes first (MIL-28).
    const Id t = a.next != kNone ? a.next : a.target;
    const bool planet = a.target_node == kNone || a.next != kNone;
    double defence = 0, kills = 0, prize = 0;
    std::vector<Id> enemy;
    if (a.relief) {
        // Against the besiegers, beside what the planet has left (MIL-26).
        const Id siege = a.target_node != kNone ? w.gates[at(a.target_node)].siege : w.planets[at(t)].siege;
        if (siege != kNone && w.sieges[at(siege)].alive) enemy = w.armies[at(w.sieges[at(siege)].army)].members;
        defence = fleet_power(w, enemy);
        if (a.target_node == kNone && !a.guard) prize = c.bounty.planet_months * income(w, t);  // for a planet saved (MIL-28)
    } else if (planet) {
        enemy = holders(w, t);
        defence = defences::power(w, t) + fleet_power(w, enemy);
        prize = prizes::spoils_of(w, t) + c.bounty.planet_months * income(w, t);
    }
    double at_gate = 0;
    if (a.target_node != kNone && !a.relief) {
        Id first = kNone;
        const std::vector<Id> guards = gate_guards(w, a.target_node, first);
        at_gate = w.gates[at(a.target_node)].defence + fleet_power(w, guards);
        prize += c.bounty.gate_months * gates::group_income(w, a.target_node);
        enemy.insert(enemy.end(), guards.begin(), guards.end());
    }
    for (Id e : enemy) {
        for (Id v : w.characters[at(e)].ships) kills += w.map.variants[at(v)].price;
    }
    const bool in = std::find(a.members.begin(), a.members.end(), id) != a.members.end() ||
                    std::find(a.called.begin(), a.called.end(), id) != a.called.end();
    const bool hold = a.relief && a.target_node == kNone;  // straight to the planet, to hold it
    const double beside = hold ? defences::power(w, t) + fleet_power(w, ready(w, t)) : 0;
    const double attack = beside + std::max(a.plan_power, power(w, a) + fleet_power(w, a.called) + (in ? 0 : f.combat));
    const double p = win_chance(attack, defence) * (at_gate > 0 ? win_chance(attack, at_gate) : 1);
    const double share = f.combat / attack;
    Weighed out;
    out.days = a.guard ? std::max(0.0, static_cast<double>(a.until - w.now) / kDay) : hold ? move::ref_days(w, ch, ch.planet != kNone ? ch.planet : a.home, t) + 3 : a.relief ? static_cast<double>(c.armada.rally_days) + w.derived.travel(a.home, t) + 3 : w.derived.travel(a.home, t) + (planet ? armadas::siege_days(w, t, attack) : 0) +
               (a.target_node != kNone ? armadas::gate_days(w, a.target_node, attack) : 0) +
               (planet ? 0 : static_cast<double>(c.blockade.hold_days)) +
               (a.action == ArmyAction::Muster ? std::max(0.0, static_cast<double>(a.formed - w.now) / kDay + static_cast<double>(c.army.muster_days)) : 0);
    const double fuel = hold ? 2 * move::fuel_cost(w, ch, ch.planet != kNone ? ch.planet : a.home, t) : (ch.planet != kNone && ch.planet != a.home ? move::fuel_cost(w, ch, ch.planet, a.home) : 0) +
                        2 * move::fuel_cost(w, ch, a.home, t);
    const double munitions = a.guard ? 0 : c.fleet.munitions_per_power * f.combat;  // a battle's refill (MIL-4)
    // What a defeat would cost it: the ships lost, less what their insurance pays (CHR-21).
    // Holding a planet, it's under cover for as long as there's any.
    const double lost = worth * c.combat.retreat_loss * (hold ? defences::cover(w, t, attack - defences::power(w, t)) : 1);
    const double net_loss = lost - std::min(ch.cover, lost * c.ship.insurance_payout);
    const double seat = planet && !a.relief ? armadas::claim(w, id, t, share) : 0;  // campaigns are how one wins a planet (MIL-3)
    out.join = wages(out.days) * guard_share(a, attack - beside) + p * (share * (c.bounty.share * kills + prize) + seat) - (1 - p) * net_loss - fuel - munitions;
    // Staying: its employer's planet, against the armies seen coming for it.
    const Id k = contracts::held(w, id, ContractKind::Service);
    const Id post = k != kNone ? w.characters[at(w.contracts[at(k)].employer)].governs : ch.governs;
    if (post == kNone) return out;
    double coming = 0;
    for (const Sighting& s : info::planet_facts(w, post).sightings) {
        if (s.target == post && s.time >= w.now - c.scout.threat_days * kDay) coming += s.power;
    }
    // And against its people's revolt (ECO-13).
    out.home = budget::stipend(w, ch) * c.armada.stake_months * civil::steadies(w, post, id, out.days);
    if (coming <= 0) return out;
    const std::vector<Id> there = ready(w, post);
    const bool counted = std::find(there.begin(), there.end(), id) != there.end();
    const double without = defences::power(w, post) + fleet_power(w, there) - (counted ? f.combat : 0);
    out.home += budget::stipend(w, ch) * c.armada.stake_months * (win_chance(coming, without) - win_chance(coming, without + f.combat));
    return out;
}

// It sets out for its target, and the log records its size against what it faces there.
std::vector<Leg> way(const World& w, Id id, Id dest, Id dest_node) {
    const Army& a = w.armies[at(id)];
    const Id faction = fealty::root_of(w, a.home);
    const auto np = static_cast<std::int32_t>(w.planets.size());
    // By the Lattice only if all of them can (TRD-18).
    const bool lattice = std::all_of(a.members.begin(), a.members.end(), [&](Id m) { return move::uses_lattice(w, w.characters[at(m)]); });
    if (a.planet != kNone && dest_node == kNone) return move::plan(w, faction, a.planet, dest, army_facts(w, a), lattice);
    if (a.planet == kNone && (a.node == kNone || a.node == dest_node)) return {};
    return move::plan_between(w, faction, a.planet != kNone ? a.planet : np + a.node, dest_node != kNone ? np + dest_node : dest, army_facts(w, a), true, lattice);
}

void march(World& w, Id id, Observer* observer) {
    Army& a = w.armies[at(id)];
    a.action = ArmyAction::Move;
    if (observer) {
        observer->log(w.now, "army.marched", id,
                      "from " + std::to_string(a.home) + " against " + std::to_string(a.next != kNone ? a.next : a.target) + " members " +
                          std::to_string(a.members.size()) + " power " + std::to_string(power(w, a)) + " facing " +
                          std::to_string(diplomacy::planet_power(w, a.next != kNone ? a.next : a.target)));
    }
    go(w, id, a.target, a.target_node);
}

Id send_relief(World& w, Id planet, Id target, Observer* observer, Id node) {
    const Id gov = w.planets[at(planet)].governor;
    // Everyone at home goes, as ordered (MIL-11), its governor's own fleet too (MIL-20).
    const std::vector<Id> home = marchers(w, ready(w, planet, true), planet, target);
    if (home.empty()) return kNone;
    w.armies.push_back({.commissioner = gov, .home = planet, .target = target, .target_node = node, .relief = true,
                        .members = home, .formed = w.now, .planet = planet, .plan_power = fleet_power(w, home)});
    const auto id = static_cast<Id>(w.armies.size() - 1);
    for (Id m : home) attach(w, id, m);
    // A relief is a loan to the planet relieved: it pays the stipends while they serve,
    // and its governor spends favour (MIL-11).
    if (target != planet && fealty::same_faction(w, planet, target)) {
        std::vector<Id> lent;
        double pay = 0;
        for (Id m : home) {
            const Id k = contracts::held(w, m, ContractKind::Service);
            if (k == kNone || w.contracts[at(k)].employer != gov) continue;
            lent.push_back(k);
            pay += w.contracts[at(k)].pay;
        }
        if (!lent.empty()) loans::lend(w, planet, target, id, lent, w.config.loan.relief_fee * pay, true, observer);
        opinion::deed(w, gov, w.planets[at(target)].governor, DeedKind::ReliefUsed, observer);
    }
    if (observer) {
        observer->log(w.now, "army.relief", id,
                      "from " + std::to_string(planet) + " to " + std::to_string(target) +
                          (node != kNone ? " gate " + std::to_string(node) : std::string()) + ", " + std::to_string(home.size()) + " fleets");
    }
    march(w, id, observer);
    return id;
}

Id send_guard(World& w, Id from, Id target, const std::vector<Id>& fleets, double days, Observer* observer) {
    const Id gov = w.planets[at(from)].governor;
    w.armies.push_back({.commissioner = gov, .home = from, .target = target, .relief = true, .members = fleets, .formed = w.now,
                        .planet = from, .plan_power = fleet_power(w, fleets),
                        .until = w.now + static_cast<Time>((w.derived.travel(from, target) + days) * kDay), .guard = true});
    const auto id = static_cast<Id>(w.armies.size() - 1);
    for (Id m : fleets) attach(w, id, m);
    ++w.ledger.guards_sent;
    opinion::deed(w, w.planets[at(target)].governor, gov, DeedKind::HelpSent, observer);
    if (observer) {
        observer->log(w.now, "guard.sent", id, "from " + std::to_string(from) + " to " + std::to_string(target) + " fleets " + std::to_string(fleets.size()) +
                                                   " power " + std::to_string(fleet_power(w, fleets)) + " days " + std::to_string(days));
    }
    go(w, id, target);
    if (w.armies[at(id)].alive) w.armies[at(id)].action = ArmyAction::Move;
    return id;
}

void retake_gate(World& w, Id planet, Observer* observer) {
    const Id node = w.gates.empty() ? kNone : gates::held_by(w, planet);
    if (node == kNone || !gates::shut_to(w, node, fealty::root_of(w, planet)) || !roles::home(w, planet)) return;
    if (!gates::believed_shut(w, info::planet_facts(std::as_const(w), planet), node, fealty::root_of(w, planet))) return;
    for (const Army& a : w.armies) {
        if (a.alive && a.relief && a.target_node == node) return;  // somebody is on the way
    }
    const Id held = w.gates[at(node)].garrison;
    const double garrison = held != kNone && w.armies[at(held)].alive ? power(w, w.armies[at(held)]) : 0;
    const double own = fleet_power(w, ready(w, planet, true));
    if (own > 0 && win_chance(own, garrison) >= w.config.army.min_win) send_relief(w, planet, planet, observer, node);
}

void dismiss(World& w, Id army, Id id, Observer* observer) {
    Army& a = w.armies[at(army)];
    const Id where = a.planet != kNone ? a.planet : a.home;
    leave(w, army, id);
    release(w, id, where);
    if (a.alive && a.members.empty() && a.called.empty()) disband(w, army, observer);
}

void member_arrived(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    Army& a = w.armies[at(c.army)];
    if (!a.alive || a.action != ArmyAction::Muster) {
        release(w, id, c.planet);
        return;
    }
    auto it = std::find(a.called.begin(), a.called.end(), id);
    if (it == a.called.end()) return;
    a.called.erase(it);
    a.members.push_back(id);
    // It came when called, which its leader remembers (REL-3).
    opinion::deed(w, a.commissioner, id, DeedKind::CallAnswered, observer);
    if (a.guard) {  // holding a planet near revolt (MSN-17)
        ++w.ledger.guards_came;
        opinion::deed(w, w.planets[at(a.target)].governor, id, DeedKind::HelpSent, observer);
        if (observer) observer->log(w.now, "guard.came", c.army, "at " + std::to_string(a.target) + " by " + std::to_string(id) + " power " + std::to_string(power(w, a)));
        return;
    }
    if (gathers_at(a) != a.home) {  // at the besieged planet itself: it helps hold it from now on (MIL-26)
        const Id siege = w.planets[at(a.target)].siege;
        if (a.members.size() == 1) ++w.ledger.rallies_sent;
        opinion::deed(w, a.commissioner, id, DeedKind::HelpSent, observer);
        if (siege != kNone) sortie(w, siege, observer);
        return;
    }
    if (w.planets[at(a.home)].siege != kNone) return;  // it holds the planet it's gathering at first
    // As strong as its leader hoped, with nobody still on the way: no need to wait.
    if (a.called.empty() && power(w, a) >= a.plan_power) armadas::launch(w, c.army, observer);
}

void muster_deadline(World& w, Id id, std::uint32_t token, Observer* observer) {
    Army& a = w.armies[at(id)];
    // It holds the planet it's at while that's besieged (MIL-10).
    if (a.alive && a.planet != kNone && w.planets[at(a.planet)].siege != kNone && holds(w, a, a.planet) &&
        token == (a.action == ArmyAction::Garrison ? a.travel_seq + 1 : 0)) {
        w.events.push({.time = w.now + kDay, .kind = EventKind::ArmyMuster, .record = id, .a = token});
        return;
    }
    if (a.alive && a.action == ArmyAction::Garrison) {
        if (token != a.travel_seq + 1) return;  // a muster deadline from before it marched
        for (Id m : a.members) {
            if (w.characters[at(m)].battle != kNone) {  // not in the middle of a fight
                w.events.push({.time = w.now + kDay, .kind = EventKind::ArmyMuster, .record = id, .a = token});
                return;
            }
        }
        // Its time there is up. An armada's leader looks further (MIL-28).
        if (armadas::carry_on(w, id, observer)) return;
        if (!a.relief && a.planet != kNone) {
            disband(w, id, observer);  // paid off where it stands
        } else {
            retreat(w, id, observer);
        }
        return;
    }
    if (!a.alive || a.action != ArmyAction::Muster || token != 0) return;
    if (a.guard) {  // its time is up: paid off where they are, but not in the middle of a fight
        for (Id m : a.members) {
            if (w.characters[at(m)].battle == kNone) continue;
            w.events.push({.time = w.now + kDay, .kind = EventKind::ArmyMuster, .record = id, .a = token});
            return;
        }
        disband(w, id, observer);
        return;
    }
    // Those not there yet are left behind.
    for (Id m : std::vector<Id>(a.called)) release(w, m, w.characters[at(m)].planet != kNone ? w.characters[at(m)].planet : a.home);
    a.called.clear();
    if (a.members.empty()) {
        disband(w, id, observer);
        return;
    }
    armadas::launch(w, id, observer);
}

void on_arrive(World& w, Id id, std::uint32_t seq, Observer* observer) {
    Army& a = w.armies[at(id)];
    if (!a.alive || seq != a.travel_seq || a.route.empty()) return;
    if (a.leg + 1 < static_cast<std::int32_t>(a.route.size())) {
        // A gate it meant to get on or off at is blockaded (MIL-17): it finds out, and
        // goes another way.
        const Leg& done = a.route[at(a.leg)];
        const Leg& next = a.route[at(a.leg + 1)];
        const bool off = done.kind == LegKind::Lattice && next.kind != LegKind::Lattice;
        const bool on = done.kind != LegKind::Lattice && next.kind == LegKind::Lattice;
        const Id faction = fealty::root_of(w, a.home);
        if (done.to_node != kNone && (on || off) && gates::shut_to(w, done.to_node, faction)) {
            const Id node = done.to_node;
            gates::observe(w, w.characters[at(a.commissioner)].facts, node);
            for (Id m : a.members) gates::observe(w, w.characters[at(m)].facts, node);
            const auto np = static_cast<std::int32_t>(w.planets.size());
            const Leg& last = a.route.back();
            const std::int32_t dest = last.to_planet != kNone ? last.to_planet : np + last.to_node;
            std::vector<Leg> again = move::plan_between(w, faction, np + node, dest, army_facts(w, a), off);
            if (!again.empty()) {
                a.route = std::move(again);
                a.leg = 0;
                ++a.travel_seq;
                start_leg(w, id);
                return;
            }
        }
        // Between legs, its leader may hear of a planet to save (MIL-28).
        if (!a.relief && a.action == ArmyAction::Move && done.to_node != kNone) {
            a.node = done.to_node;
            if (armadas::turn_back(w, id, observer)) return;
            a.node = kNone;
        }
        ++a.leg;
        start_leg(w, id);
        return;
    }
    const Leg last = a.route.back();
    a.planet = last.to_planet;
    a.node = last.to_planet == kNone ? last.to_node : kNone;
    a.route.clear();
    a.leg = 0;
    if (a.node != kNone) {
        at_gate(w, id, observer);
        return;
    }
    for (Id m : a.members) w.characters[at(m)].last_planet = a.planet;
    if (caught(w, id, observer)) return;
    if (a.action == ArmyAction::Retreat || a.target == kNone || a.planet != a.target || a.target_node != kNone) {
        if (a.planet == a.home || a.target == kNone) {
            disband(w, id, observer);
        } else {
            go(w, id, a.target, a.target_node);
        }
        return;
    }
    const Id t = a.target;
    if (a.relief) {
        const Id siege = w.planets[at(t)].siege;
        // Too late: it has fallen. Or hired for a siege that's over (MIL-26).
        if (!fealty::same_faction(w, a.home, t) || (a.wage > 0 && (siege == kNone || !w.sieges[at(siege)].alive))) {
            retreat(w, id, observer);
            return;
        }
        if (siege == kNone || !w.sieges[at(siege)].alive) {
            // Here before the siege: garrison the planet until the threat passes or
            // army.muster_days go by (MIL-11, INF-12).
            a.action = ArmyAction::Garrison;
            const Time left = a.guard ? std::max(kDay, a.until - w.now) : w.config.army.muster_days * kDay;
            w.events.push({.time = w.now + left, .kind = EventKind::ArmyMuster, .record = id,
                           .a = a.travel_seq + 1});
            if (observer) observer->log(w.now, "army.garrison", id, "at " + std::to_string(t));
            return;
        }
        // Relief joins the defenders against the besiegers (MIL-11).
        join_defence(w, id, siege, w.config.army.muster_days * kDay, observer);
        return;
    }
    if (a.saving != kNone) {
        // An armada that turned back to save it (MIL-28).
        const Id siege = w.planets[at(t)].siege;
        const bool ours = fealty::same_faction(w, a.home, t);
        if (ours && siege != kNone && w.sieges[at(siege)].alive) {
            join_defence(w, id, siege, kDay, observer);
            return;
        }
        a.saving = kNone;
        // Too late: it takes it back if it can. Or it's safe already, and it looks further.
        const bool retake = !ours && siege == kNone && diplomacy::hostile_planets(w, a.home, t) &&
                            win_chance(power(w, a), defences::power(w, t) + fleet_power(w, holders(w, t))) >= w.config.army.min_win;
        if (!retake) {
            if (armadas::carry_on(w, id, observer)) return;
            if (ours) disband(w, id, observer);
            else retreat(w, id, observer);
            return;
        }
    }
    if (!diplomacy::hostile_planets(w, a.home, t)) {
        retreat(w, id, observer);
        return;
    }
    besiege(w, id, observer);
}

void battle_over(World& w, Id battle, int winner, Observer* observer) {
    const Battle& b = w.battles[at(battle)];
    const Id attacker = b.armies[0], reliever = b.armies[1];
    if (attacker == kNone) return;
    Army& a = w.armies[at(attacker)];
    if (!a.alive) return;
    const Id siege = a.siege;
    if ((siege == kNone || !w.sieges[at(siege)].alive) && a.target_node != kNone) {
        // A fight to take back a blockaded gate from its garrison (MIL-17).
        const Id n = a.target_node;
        if (winner == 0 && w.gates[at(n)].captor != kNone && fealty::same_faction(w, gates::holder(w, n), a.home)) {
            gates::retake(w, n, observer);
        }
        if (reliever != kNone && w.armies[at(reliever)].alive && (winner == 0 || w.armies[at(reliever)].relief)) retreat(w, reliever, observer);
        retreat(w, attacker, observer);
        return;
    }
    if (siege == kNone && a.relief) {
        // Caught at a planet it came too late for (MIL-12): it goes home either way, and the
        // armada there stays unless it was beaten.
        if (winner == 0 && reliever != kNone) retreat(w, reliever, observer);
        retreat(w, attacker, observer);
        return;
    }
    if (winner == 0) {
        // The defenders are gone: the siege goes on against the static defence.
        // Any left at a planet are back under its cover.
        const bool on = siege != kNone && w.sieges[at(siege)].alive;
        if (reliever != kNone && !(on && w.sieges[at(siege)].node == kNone)) retreat(w, reliever, observer);
        if (on) next_round(w, siege);
        return;
    }
    // The attackers lost: the siege is lifted.
    const Id t = b.planet;
    if (siege != kNone) {
        reward_saviours(w, siege, observer);
        end_siege(w, siege, observer, reliever != kNone ? "relieved" : "beaten");
    }
    if (reliever != kNone) {
        w.sieges[at(siege)].relieved = true;
        ++w.ledger.reliefs;
        if (w.armies[at(reliever)].relief) retreat(w, reliever, observer);  // an armada holding it stays (MIL-12)
    }
    if (t != kNone && w.planets[at(t)].liege != kNone) {
        // A border held (REL-3): the liege thinks better of the planet's governor.
        opinion::deed(w, w.planets[at(w.planets[at(t)].liege)].governor, w.planets[at(t)].governor, DeedKind::BorderHeld, observer);
    }
    retreat(w, attacker, observer);
}

void siege_round(World& w, Id id, Observer* observer) {
    Siege& s = w.sieges[at(id)];
    if (!s.alive || w.now != s.next) return;
    Army& a = w.armies[at(s.army)];
    // Peace, or the planet came over to the attacker's side (a defection): no capture.
    if (a.alive && a.target != kNone && !diplomacy::hostile_planets(w, a.home, s.planet)) a.target = kNone;
    if (!a.alive || a.members.empty() || a.target == kNone) {
        end_siege(w, id, observer, a.alive && !a.members.empty() ? "peace" : "gone");
        if (a.alive) retreat(w, s.army, observer);
        return;
    }
    prizes::siege_day(w, id);  // a day served, for the spoils (MIL-19)
    if (s.staged) {  // the fighting is on screen (OPN-4)
        next_round(w, id);
        return;
    }
    // A battle at the planet (a relief) pauses the siege.
    for (Id m : a.members) {
        if (w.characters[at(m)].battle != kNone) {
            next_round(w, id);
            return;
        }
    }
    // Enough have come: they fight it out (MIL-10). The battle's end resumes the siege.
    if (sortie(w, id, observer)) return;
    const auto& c = w.config.combat;
    Rng& rng = w.rng[Stream::Combat];
    const double attack = power(w, a);
    // A gate's static defence is one layer (MIL-17). A planet's is its stations, then its own
    // defences. Each is worn down at the siege's pace by the odds, and fires back by the
    // health it has left (MIL-10, siege round).
    const bool at_gate = s.node != kNone;
    double back = 0;
    std::vector<Owed> by;  // who's credited with the besiegers' losses
    if (at_gate) {
        double& defence = w.gates[at(s.node)].defence;
        if (defence > 0) {
            const double full = std::max(s.defence0, gates::max_defence(w, s.node));
            const double hit = full * w.config.defence.pace * win_ratio(attack, defence) * rng.uniform(1 - c.noise, 1 + c.noise);
            back = c.lethality * defence * rng.uniform(1 - c.noise, 1 + c.noise);
            defence = std::max(0.0, defence - hit);
        }
    } else if (defences::standing(w, s.planet)) {
        // Those holding it fire from under its cover, and are hit there: less while its
        // defences stand, and more as they fall (MIL-10, hold round).
        std::vector<Id> under = holders(w, s.planet);
        const double fleets = fleet_power(w, under), layer = defences::layer_fire(w, s.planet);
        const double fire = layer + w.config.defence.cover_fire * fleets;
        back = c.lethality * fire * rng.uniform(1 - c.noise, 1 + c.noise);
        if (fleets > 0) {
            // Of all the fire, the fleets' part earns bounties (MIL-18).
            if (w.config.defence.cover_fire > 0) by = prizes::shares(w, under, layer / w.config.defence.cover_fire);
            const double hit = c.lethality * attack * fleets / (fleets + layer) * defences::cover(w, s.planet, fleets) *
                               rng.uniform(1 - c.noise, 1 + c.noise);
            const std::vector<Owed> mine = prizes::shares(w, a.members, 0);
            const double lost = combat::destroy(w, under, hit, s.hurt[1], observer, &mine);
            diplomacy::record_loss(w, fealty::root_of(w, s.planet), fealty::root_of(w, a.home), 0, lost);
        }
        defences::wear(w, s.planet, attack, fire, 24);
    }
    if (back > 0) {
        const double lost = combat::destroy(w, a.members, back, s.hurt[0], observer, by.empty() ? nullptr : &by);
        diplomacy::record_loss(w, fealty::root_of(w, a.home), fealty::root_of(w, s.planet), 0, lost);
    }
    if (!settle(w, id, 0, 0, observer)) next_round(w, id);
}

bool settle(World& w, Id id, double beside_army, double beside_planet, Observer* observer) {
    Siege& s = w.sieges[at(id)];
    Army& a = w.armies[at(s.army)];
    const auto& c = w.config.combat;
    const bool at_gate = s.node != kNone;
    // What still fires at the army: for the gate's fall, the planet's capture and the
    // army's retreat.
    const double defence = at_gate ? w.gates[at(s.node)].defence
                                   : defences::layer_fire(w, s.planet) + w.config.defence.cover_fire * (fleet_power(w, holders(w, s.planet)) + beside_planet);
    const bool fallen = at_gate ? defence <= 0 : !defences::standing(w, s.planet);
    if (a.members.empty()) {
        reward_saviours(w, id, observer);
        end_siege(w, id, observer, "destroyed");
        disband(w, s.army, observer);
        return true;
    }
    if (at_gate && fallen) {
        // The gate falls: a blockade, held by the army for blockade.hold_days (MIL-17), or
        // left shut behind it on the way to the planet (MIL-28).
        const Id n = s.node, army = s.army;
        end_siege(w, id, observer, "gate");
        Army& held = w.armies[at(army)];
        held.siege = kNone;
        held.action = ArmyAction::Garrison;
        gates::capture(w, n, army, observer);
        prizes::reward(w, army, id, w.config.bounty.gate_months * gates::group_income(w, n), observer);
        if (held.next != kNone && diplomacy::hostile_planets(w, held.home, held.next)) {
            storm(w, army);
            return true;
        }
        w.events.push({.time = w.now + w.config.blockade.hold_days * kDay, .kind = EventKind::ArmyMuster, .record = army,
                       .a = held.travel_seq + 1});
        return true;
    }
    if (!at_gate && fallen) {
        // Armed fleets come home during a siege: a rebuilt governor, a commander back from
        // elsewhere. One strong enough to stand is fought before the planet can fall; one
        // that would retreat (SYS-14) can't stop it, since a retreat at home leaves it there
        // (tuning pass part 3: such a fleet used to hold a planet forever).
        if (s.staged && last_stand(w, id, power(w, a) + beside_army, beside_planet)) return false;  // on screen, they have to be beaten there
        if (sortie(w, id, observer, true)) return true;  // the battle's end resumes the siege
        capture(w, id, observer);
        return true;
    }
    double risk = 0, strongest = -1;
    for (Id m : a.members) {
        const double f = ships::fleet(w, w.characters[at(m)]).combat;
        if (f > strongest) strongest = f, risk = w.characters[at(m)].risk;
    }
    if (power(w, a) + beside_army < (c.retreat_base - c.retreat_risk * risk) * defence) {
        reward_saviours(w, id, observer);
        end_siege(w, id, observer, "retreat");
        retreat(w, s.army, observer);
        return true;
    }
    return false;
}

void lay_siege(World& w, Id army, Observer* observer) { besiege(w, army, observer); }

bool stage(World& w, Id id) {
    Siege& s = w.sieges[at(id)];
    if (!s.alive || s.staged || s.node != kNone || w.armies[at(s.army)].members.empty()) return false;
    s.staged = true;
    // Whoever has come out to fight already is part of it, and so is a relief's battle here.
    for (Id m : w.armies[at(s.army)].members) {
        if (const Id b = w.characters[at(m)].battle; b != kNone) combat::break_off(w, b);
    }
    next_round(w, id);
    return true;
}

void unstage(World& w, Id id) {
    Siege& s = w.sieges[at(id)];
    if (!s.staged) return;
    s.staged = false;
    if (s.alive) next_round(w, id);
}

void call_for_help(World& w, Id id, Id liege, Observer* observer) {
    const Siege& s = w.sieges[at(id)];
    if (!s.alive) return;
    const Id gov = w.planets[at(liege)].governor;
    const Id asking = w.planets[at(s.planet)].governor;
    const std::vector<Id> free = marchers(w, ready(w, liege, true), liege, s.planet);
    const double relief = fleet_power(w, free);
    const double besiegers = power(w, w.armies[at(s.army)]);
    // Relief goes when it stands a fair chance (proposed): P(win) of at least a third
    // against the besiegers. A gate's holder answers its own gate's call first (MIL-17).
    const bool self = liege == s.planet;
    if (observer) {
        observer->log(w.now, "siege.call", id,
                      "to " + std::to_string(liege) + " relief " + std::to_string(relief) + " besiegers " +
                          std::to_string(besiegers) + " same " + std::to_string(fealty::same_faction(w, liege, s.planet)));
    }
    // It goes straight to the planet and holds it with whoever's there, so it needn't win alone.
    const double beside = s.node != kNone ? 0 : defences::power(w, s.planet) + fleet_power(w, holders(w, s.planet));
    if (relief > 0 && win_chance(relief + beside, besiegers) >= 1.0 / 3 && fealty::same_faction(w, liege, s.planet)) {
        if (send_relief(w, liege, s.planet, observer, s.node) != kNone) {
            if (!self) opinion::deed(w, asking, gov, DeedKind::HelpSent, observer);
            return;
        }
    }
    if (!self) opinion::deed(w, asking, gov, DeedKind::HelpMissed, observer);
    // Up the tree (INF-8).
    const Id up = w.planets[at(liege)].liege;
    if (up != kNone) {
        const Time trip = std::max<Time>(1, static_cast<Time>(w.derived.travel(liege, up) * kDay));
        w.events.push({.time = w.now + trip, .kind = EventKind::CallForHelp, .record = id, .a = up});
    }
}

void call_off(World& w, Id id, Observer* observer) {
    Army& a = w.armies[at(id)];
    if (!a.alive) return;
    // In the middle of a fight, it leaves when that's over.
    a.next = kNone;
    for (Id m : a.members) {
        if (w.characters[at(m)].battle == kNone) continue;
        if (a.siege != kNone && w.sieges[at(a.siege)].alive) a.target = kNone;
        return;
    }
    if (a.action == ArmyAction::Muster) {
        disband(w, id, observer);
        return;
    }
    if (a.siege != kNone && w.sieges[at(a.siege)].alive) end_siege(w, a.siege, observer, "unpaid");
    retreat(w, id, observer);
}

void leave(World& w, Id army, Id id) {
    Army& a = w.armies[at(army)];
    std::erase(a.members, id);
    std::erase(a.called, id);
    if (a.relief || !a.alive || id != a.commissioner || a.members.empty()) return;
    // An armada's leader is gone: the strongest fleet takes command, and the wages (MIL-28).
    double strongest = -1;
    for (Id m : a.members) {
        const double p = ships::fleet(w, w.characters[at(m)]).combat;
        if (p > strongest) strongest = p, a.commissioner = m;
    }
}

void disband(World& w, Id id, Observer* observer) {
    Army& a = w.armies[at(id)];
    if (!a.alive) return;
    leave_gate(w, id);
    a.alive = false;
    a.action = ArmyAction::Disband;
    const Id where = a.planet != kNone ? a.planet : a.home;
    for (Id m : std::vector<Id>(a.members)) release(w, m, where);
    for (Id m : std::vector<Id>(a.called)) release(w, m, w.characters[at(m)].planet != kNone ? w.characters[at(m)].planet : a.home);
    a.members.clear();
    a.called.clear();
    loans::end_for(w, id, observer);  // its purpose is done (MIL-3)
    if (observer) observer->log(w.now, "army.disbanded", id, "at " + std::to_string(where));
}

}  // namespace lattice::armies
