#include "war/armadas.hpp"

#include <algorithm>
#include <cmath>
#include <limits>
#include <string>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/missions.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "economy/economy.hpp"
#include "info/facts.hpp"
#include "politics/authority.hpp"
#include "politics/budget.hpp"
#include "politics/civil.hpp"
#include "politics/court.hpp"
#include "politics/fealty.hpp"
#include "politics/governor.hpp"
#include "politics/opinion.hpp"
#include "politics/roles.hpp"
#include "war/armies.hpp"
#include "war/defences.hpp"
#include "war/diplomacy.hpp"
#include "war/gates.hpp"
#include "war/prizes.hpp"
#include "war/raids.hpp"

namespace lattice::armadas {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

double combat(const World& w, Id id) { return ships::fleet(w, w.characters[at(id)]).combat; }

double power_of(const World& w, const std::vector<Id>& ids) {
    double p = 0;
    for (Id id : ids) p += combat(w, id);
    return p;
}

double month(const World& w) { return static_cast<double>(w.config.time.payment_days); }

double income(const World& w, Id p) { return std::max(0.0, w.planets[at(p)].income_avg) * month(w); }

// What it has to spend on an armada: all but its cautious reserve (SYS-8).
double chest(const World& w, Id id) {
    const Character& c = w.characters[at(id)];
    return c.wealth - chars::reserve(w, c);
}

// What an armada has to pay its wages from: its leader's own, or, if the player sent it, all they have (CHR-25).
double funds(const World& w, const Army& a) { return a.sponsor != kNone ? w.characters[at(a.sponsor)].wealth : chest(w, a.commissioner); }

// What a faction's treasury can put toward an armada's wages: what isn't owed in bounties
// (FAC-23). A pirate planet has none.
double grant_purse(const World& w, Id root) {
    if (root == kNone || w.planets[at(root)].pirate) return 0;
    return std::max(0.0, w.planets[at(root)].faction_treasury - prizes::owed(w, root));
}

double route_days(const World& w, const std::vector<Leg>& route, double speed) {
    double days = 0;
    for (const Leg& l : route) days += static_cast<double>(move::leg_time(w, l, speed)) / kDay;
    return days;
}

// An enemy's armed people at a planet.
struct Force {
    Id planet = kNone, root = kNone;
    double power = 0;
};

std::vector<Force> forces(const World& w, const std::vector<Id>& enemies) {
    std::vector<Force> out;
    if (enemies.empty()) return out;
    std::vector<std::size_t> slot(w.planets.size() * enemies.size(), 0);  // index + 1
    for (const Character& c : w.characters) {
        if (!c.alive || c.pirate || c.planet == kNone || c.army != kNone) continue;
        const double p = ships::fleet(w, c).combat;
        if (p < w.config.scout.min_combat) continue;
        const Id f = chars::faction_of(w, c);
        const auto it = std::find(enemies.begin(), enemies.end(), f);
        if (it == enemies.end()) continue;
        std::size_t& k = slot[at(c.planet) * enemies.size() + static_cast<std::size_t>(it - enemies.begin())];
        if (k == 0) {
            out.push_back({c.planet, f, 0});
            k = out.size();
        }
        out[k - 1].power += p;
    }
    return out;
}

// The relief that would reach a siege before it's over. The call goes up the tree from liege
// to liege by courier, and the first who stands a fair chance comes (MIL-11); a gate's
// holder answers first, at once. And those of its faction near enough take its wage and
// rally (MIL-26). With the gate shut, both come by open space. At a planet they hold it with
// what's there (`beside`), so they needn't win alone (MIL-10).
double relief(const World& w, Id planet, bool gate, double besiegers, double days, bool lattice, const std::vector<Force>& near, double beside) {
    double sent = 0, courier = 0;
    Id from = planet;
    for (Id u = gate ? planet : w.planets[at(planet)].liege; u != kNone; u = w.planets[at(u)].liege) {
        if (u != from) courier += w.derived.travel(from, u);
        if (courier >= days) break;
        const double p = power_of(w, armies::marchers(w, armies::ready(w, u, true), u, planet));
        if (p > 0 && armies::odds(p + beside, besiegers) >= 1.0 / 3) {
            if (courier + (u == planet ? 0 : w.derived.travel(u, planet, lattice)) < days) sent = p;
            break;
        }
        from = u;
    }
    double rallied = 0;
    const Id root = fealty::root_of(w, planet);
    for (const Force& f : near) {
        if (f.root != root || f.planet == planet) continue;
        const double trip = w.derived.travel(planet, f.planet) + (gate ? static_cast<double>(w.config.armada.rally_days) : 0) + w.derived.travel(f.planet, planet, lattice);
        if (trip < days) rallied += w.config.armada.turnout * f.power;
    }
    // One or the other: they come at different times, and the stronger decides it.
    return std::max(sent, (!gate || armies::odds(rallied, besiegers) >= 1.0 / 3) ? rallied : 0);
}

// A place an armada could go, with what doesn't depend on its strength.
struct Site {
    Id target = kNone, node = kNone, next = kNone;
    double days = 0;     // on the way, to the planet or its gate
    double hop = 0;      // from the gate on to the planet
    double defence = 0;  // the planet's, or a gate alone's
    double gate = 0;     // the gate's, when it's taken first
    double prize = 0;    // the planet, or the gate alone, to the leader
    double loot = 0;     // money split by strength: spoils and the root's reward
    double stay = 0;     // days it would stay on to cover the planet, once taken (MIL-12)
};

// What a leader looks over: the sites, who might come to their relief, and what its faction
// can put toward the wages.
struct Field {
    std::vector<Site> sites;
    double purse = 0;
    std::vector<Force> near;
};

// What a planet is worth having, as a lord reckons it: its income, and its gate.
double holding(const World& w, Id p) {
    const auto& v = w.config.value;
    return income(w, p) * (v.invade_months + (governor::holds_gates(w, p) ? v.gate_months : 0));
}

// The usual planet's.
double usual_holding(const World& w) {
    double sum = 0;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) sum += holding(w, p);
    return sum / static_cast<double>(std::max<std::size_t>(1, w.planets.size()));
}

// How long an armada stays on to cover a planet it has taken (MIL-12), before chance has its
// say: capture.stay_min for a worthless one, halfway to stay_max for the usual one.
double stay_days(const World& w, Id p, double usual) {
    const auto& c = w.config.capture;
    const double worth = holding(w, p);
    const double share = worth > 0 ? worth / (worth + usual) : 0;
    return c.stay_min + (c.stay_max - c.stay_min) * share;
}

// The armed fleets of a gate's faction garrisoning it.
double gate_guards(const World& w, Id node, Id holder) {
    double p = 0;
    for (const Army& a : w.armies) {
        if (a.alive && a.action == ArmyAction::Garrison && a.node == node && fealty::same_faction(w, a.home, holder)) p += armies::power(w, a);
    }
    return p;
}

// What a planet is worth to whoever gets it. To a lord, another planet below it (MIL-28): its income and its gate, less what
// rebuilding it takes. To anyone else, a governor's share of it.
double having(const World& w, Id t, bool lord) {
    const auto& v = w.config.value;
    return lord ? income(w, t) * (v.invade_months + (governor::holds_gates(w, t) ? v.gate_months : 0) - v.aftermath_months)
                : court::governors_pay(w.config, income(w, t)) * v.invade_months;
}

// A planet, and what taking it is worth to a leader; how far off it is comes from the caller.
Site planet_site(const World& w, Id leader, Id t, double days, double defence, double usual, bool for_lord = false) {
    Site s{.target = t, .days = days, .defence = defence};
    s.prize = having(w, t, for_lord || w.characters[at(leader)].governs != kNone);
    s.loot = prizes::spoils_of(w, t) + w.config.bounty.planet_months * income(w, t);
    s.stay = stay_days(w, t, usual);
    return s;
}

// The same planet, taking its gate first (MIL-17).
Site after_gate(const World& w, Site s, Id node, Id holder, double days, double speed) {
    const Id t = s.target;
    const LatticeNode& n = w.map.nodes[at(node)];
    s.target = holder, s.node = node, s.next = t;
    s.days = days;
    s.hop = std::hypot(n.x - w.planets[at(t)].x, n.y - w.planets[at(t)].y) / std::max(1e-9, speed);
    s.gate = w.gates[at(node)].defence + gate_guards(w, node, holder);
    s.loot += w.config.bounty.gate_months * gates::group_income(w, node);
    return s;
}

// A gate alone.
Site gate_site(const World& w, Id node, Id holder, double days, double defence) {
    return {.target = holder, .node = node, .days = days, .defence = defence,
            .prize = gates::group_income(w, node) * w.config.value.blockade_months,
            .loot = w.config.bounty.gate_months * gates::group_income(w, node)};
}

// Where an armada looks from: the planet it musters at, or wherever it stands once it's out
// (MIL-28), a planet or a gate.
struct Post {
    Id planet = kNone;  // a gate's holder, when at a gate
    Id node = kNone;
    bool out = false;  // away from home: it goes by what its leader knows
    bool for_lord = false;  // the planet would be a lord's, though it isn't the leader
    double least = 0;       // the poorest odds that would do, if not army.min_win
};

// Everywhere within reach that a leader's faction is at war with, and the pirate planets it
// knows of (DIP-6, MIL-9), that this much power stands a chance against.
// With `against`, as if it were at war with those and nobody else (DIP-4).
Field survey(const World& w, Id leader, Id home, const Post& from, double power, const std::vector<Id>* against = nullptr) {
    const Config& c = w.config;
    const double least = from.least > 0 ? from.least : c.army.min_win;
    Field field;
    std::vector<Site>& out = field.sites;
    const Id root = fealty::root_of(w, home);
    if (authority::home(w, root)) return field;  // FAC-13: it takes nothing, a pirate planet included; it hires hunters (FAC-14)
    const Facts& facts = from.out ? w.characters[at(leader)].facts : info::planet_facts(w, home);
    const std::vector<Id> enemies = against ? *against : raids::believed_enemies(w, root, facts);  // as it has heard (DIP-5)
    const auto enemy = [&](Id p) { return std::find(enemies.begin(), enemies.end(), fealty::root_of(w, p)) != enemies.end(); };
    if (enemies.empty() && std::none_of(w.planets.begin(), w.planets.end(), [](const Planet& p) { return p.pirate; })) return field;
    // Somebody of its own faction is on the way there already.
    const auto taken = [&](Id p) {
        return std::any_of(w.armies.begin(), w.armies.end(), [&](const Army& a) {
            return a.alive && !a.relief && a.commissioner != leader && (a.target == p || a.next == p) && fealty::root_of(w, a.home) == root;
        });
    };
    const double speed = ships::fleet(w, w.characters[at(leader)]).speed;
    const bool lattice = move::uses_lattice(w, w.characters[at(leader)]);
    const double usual = usual_holding(w);
    const auto np = static_cast<std::int32_t>(w.planets.size());
    const Id start = from.node != kNone ? np + from.node : from.planet;
    const auto gate_open = [&](Id node) {
        return c.blockade.enabled && !w.gates.empty() && node != kNone && w.gates[at(node)].captor == kNone && w.gates[at(node)].siege == kNone;
    };
    // The same gate serves several planets: its way there is planned once.
    std::vector<double> to_gate(w.map.nodes.size(), -1);
    const auto gate_route = [&](Id node) {
        double& d = to_gate[at(node)];
        if (d < 0) {
            const std::vector<Leg> way = move::plan_between(w, root, start, np + node, &facts, true, lattice);
            d = way.empty() ? std::numeric_limits<double>::max() : route_days(w, way, speed);
        }
        return d;
    };
    // The armies covering planets, or gathering at them, hold them too (MIL-10).
    std::vector<double> held(w.planets.size(), 0);
    for (const Army& a : w.armies) {
        if (!a.alive || a.planet == kNone || (a.action != ArmyAction::Garrison && a.action != ArmyAction::Muster)) continue;
        if (fealty::same_faction(w, a.home, a.planet)) held[at(a.planet)] += armies::power(w, a);
    }
    for (Id t = 0; t < np; ++t) {
        const Planet& p = w.planets[at(t)];
        const bool pirate = !against && p.pirate && info::knows_pirate(facts, t);
        if (!pirate && (p.pirate || !enemy(t))) continue;
        if (p.siege != kNone || w.derived.travel(from.planet, t) > c.armada.reach_days) continue;
        const double defence = defences::power(w, t) + power_of(w, armies::ready(w, t)) + held[at(t)];
        if (armies::odds(power, defence) < least || taken(t)) continue;
        const std::vector<Leg> way = from.node != kNone ? move::plan_between(w, root, start, t, &facts, true, lattice) : move::plan(w, root, start, t, &facts, lattice);
        if (way.empty()) continue;
        const Site s = planet_site(w, leader, t, route_days(w, way, speed), defence, usual, from.for_lord);
        out.push_back(s);
        // Its gate first (MIL-17): no pirate has one worth shutting, since nobody relieves it.
        const Id node = p.group != kNone ? w.map.groups[at(p.group)].node : kNone;
        if (pirate || !gate_open(node)) continue;
        const Id h = gates::holder(w, node);
        if (h == kNone || w.planets[at(h)].pirate || !enemy(h) || gate_route(node) == std::numeric_limits<double>::max()) continue;
        out.push_back(after_gate(w, s, node, h, gate_route(node), speed));
    }
    for (const Group& g : w.map.groups) {
        const Id h = g.holder, n = g.node;
        if (n == kNone || !gate_open(n) || w.planets[at(h)].pirate || !enemy(h)) continue;
        if (w.derived.travel(from.planet, h) > c.armada.reach_days || taken(h)) continue;
        const double defence = w.gates[at(n)].defence + gate_guards(w, n, h);
        if (armies::odds(power, defence) < least || gate_route(n) == std::numeric_limits<double>::max()) continue;
        out.push_back(gate_site(w, n, h, gate_route(n), defence));
    }
    if (!out.empty()) field.near = forces(w, enemies);
    field.purse = grant_purse(w, root);
    return field;
}

// How a site looks to a leader with this power, paying this much a day.
Approach weigh(const World& w, Id leader, const Site& s, const Field& field, double power, double wage, double wait) {
    const std::vector<Force>& near = field.near;
    const Character& c = w.characters[at(leader)];
    const double own = ships::fleet(w, c).combat;
    Approach a{.target = s.target, .node = s.node, .next = s.next};
    const double share = power > 0 ? own / power : 1;
    a.gain = s.prize + share * s.loot;
    if (s.next != kNone) {
        const double first = gate_days(w, s.node, power), then = siege_days(w, s.next, power);
        a.chance = armies::odds(power, s.gate + relief(w, s.target, true, power, first, true, near, 0)) *
                   armies::odds(power, s.defence + relief(w, s.next, false, power, then, false, near, s.defence));
        a.days = wait + s.days + first + s.hop + then;
    } else if (s.node != kNone) {
        const double first = gate_days(w, s.node, power);
        a.chance = armies::odds(power, s.defence + relief(w, s.target, true, power, first, true, near, 0));
        a.days = wait + s.days + first + static_cast<double>(w.config.blockade.hold_days);
    } else {
        const double siege = siege_days(w, s.target, power);
        a.chance = armies::odds(power, s.defence + relief(w, s.target, false, power, siege, true, near, s.defence));
        a.days = wait + s.days + siege;
    }
    // What a defeat would cost it: the ships lost, less what their insurance pays (CHR-21).
    double worth = 0;
    for (Id v : c.ships) worth += w.map.variants[at(v)].price;
    const double lost = worth * w.config.combat.retreat_loss;
    // If it wins, it pays them to cover the planet a while too (MIL-12), as long as it can.
    a.stay = a.chance * s.stay;
    // Against an enemy its faction's treasury pays a share of the wages, while it can (FAC-23).
    const double bill = wage * (a.days + a.stay);
    const double grant = w.planets[at(s.target)].pirate ? 0 : std::min(w.config.armada.faction_share * bill, field.purse);
    a.cost = std::max(0.0, wage * a.days - grant);
    a.value = a.chance * a.gain - (bill - grant) - (1 - a.chance) * (lost - std::min(c.cover, lost * w.config.ship.insurance_payout));
    return a;
}

bool sound(const World& w, const Approach& a, double money) {
    return a.value > 0 && a.chance >= w.config.army.min_win && a.cost <= money;
}

Approach best_of(const World& w, Id leader, const Field& from, double power, double wage, double wait, double money) {
    Approach best;
    for (const Site& s : from.sites) {
        const Approach a = weigh(w, leader, s, from, power, wage, wait);
        if (sound(w, a, money) && (best.target == kNone || a.value > best.value)) best = a;
    }
    return best;
}

// Free to sail for a planet's faction: armed, at a planet, with nothing on, and of that
// faction or of none. A governor needs a steward to leave in charge (SYS-22).
bool free_for(const World& w, Id id, Id root) {
    const Character& c = w.characters[at(id)];
    if (is_player(w, id)) return false;  // they go where they choose to (CHR-17)
    if (!c.alive || c.pirate || c.planet == kNone || c.ships.empty() || c.army != kNone || c.battle != kNone || c.mission != kNone ||
        c.escort != kNone || c.escorting != kNone || c.stewards != kNone || c.cargo_qty > 0 || !c.trip.empty()) {
        return false;
    }
    if (c.activity != Activity::Idle && c.activity != Activity::Serving && c.activity != Activity::Governing) return false;
    if (w.planets[at(c.planet)].siege != kNone || contracts::sworn_scout(w, id) != kNone) return false;
    if (c.governs != kNone && (c.governs != c.planet || !roles::can_sail(w, c.governs) || civil::tied(w, id))) return false;
    const Id k = contracts::held(w, id, ContractKind::Service);
    if (k != kNone && w.contracts[at(k)].loan != kNone) return false;  // lent for a relief (MIL-3)
    if (combat(w, id) < w.config.scout.min_combat) return false;
    const Id faction = chars::faction_of(w, c);
    return faction == root || faction == kNone;
}

// Whether it can go along where the leader's own ships do (TRD-18): one who rides the Lattice takes only those who can too.
bool keeps_up(const World& w, Id leader, Id id) {
    return !move::uses_lattice(w, w.characters[at(leader)]) || move::uses_lattice(w, w.characters[at(id)]);
}

// What it gives up a day by going: its stipend, or a governor's own (MIL-2, MIL-20), or
// what it would make on its own.
double forgone(const World& w, Id id, double alternative) {
    const Character& c = w.characters[at(id)];
    if (c.governs != kNone) return w.planets[at(c.governs)].governor_stipend / month(w);
    const Id k = contracts::held(w, id, ContractKind::Service);
    return k != kNone ? w.contracts[at(k)].pay / month(w) : std::max(0.0, alternative);
}

// How long one musters: a rally has little time (MIL-26).
Time muster_span(const World& w, const Army& a) {
    return a.until > a.formed ? a.until - a.formed : (a.relief ? w.config.armada.rally_days : w.config.army.muster_days) * kDay;
}

// A rally with nobody left to help: its planet has fallen, or a ceasefire since has called it off.
bool moot(const World& w, const Army& a) { return a.relief && (a.target == kNone || !fealty::same_faction(w, a.home, a.target)); }

// Whether a character serves the planet a guard is wanted for already.
bool serves(const World& w, Id id, Id planet) {
    if (w.characters[at(id)].governs == planet) return true;
    const Id k = contracts::held(w, id, ContractKind::Service);
    return k != kNone && w.characters[at(w.contracts[at(k)].employer)].governs == planet;
}

// How long word takes over a trip of this many days: rounded up, or those it wakes look a moment before they could have heard.
Time heard_after(double trip) { return std::max<Time>(1, static_cast<Time>(std::ceil(trip * static_cast<double>(kDay)))); }

// Where word of one starts: its muster, or the planet calling for help.
Id called_from(const Army& a) { return a.relief ? a.target : a.home; }

// Whether it has all it wants: an armada, what its leader planned to pay for (MIL-28), and a call for guards the
// strength it asked for (MSN-17).
bool filled(const World& w, const Army& a) {
    return armies::power(w, a) + power_of(w, a.called) + signed_on(w, a) >= (a.guard ? 1 : w.config.armada.enough) * a.plan_power;
}

// The best armada or call for help it has heard of (MIL-26, MIL-28), if going beats staying.
Id best_open(const World& w, Id id, double alternative) {
    const Character& c = w.characters[at(id)];
    const Time muster = (w.config.army.muster_days + w.config.armada.wait_days) * kDay;
    const Time oldest = std::max(muster, static_cast<Time>(w.config.civil.guard_max * kDay));  // a call for guards stands longer
    Id best = kNone;
    double most = 0;
    for (std::size_t i = w.armies.size(); i-- > 0;) {
        const Army& a = w.armies[i];
        if (w.now - a.formed > oldest) break;  // in the order they were raised
        if (!a.alive || a.action != ArmyAction::Muster || a.target == kNone) continue;
        // Its leader has all it planned to pay for (MIL-28); a call for help takes everyone.
        if (!a.relief && filled(w, a)) continue;
        // A call for guards is filled, or this one is theirs already (MSN-17).
        if (a.guard && (filled(w, a) || serves(w, id, a.target))) continue;
        const Id root = fealty::root_of(w, a.home);
        if (!free_for(w, id, root)) continue;
        if (static_cast<double>(w.now - a.formed) < w.derived.travel(called_from(a), c.planet) * kDay) continue;  // not heard yet
        if (!a.relief && !keeps_up(w, a.commissioner, id)) continue;
        if (a.relief && opinion::get(w, id, a.commissioner) < 0) continue;  // it won't risk its fleet for someone it dislikes
        double left = static_cast<double>(a.formed + muster_span(w, a) - w.now) / kDay;
        const Id where = armies::gathers_at(a);
        if (where != a.home && !a.guard) {  // straight to the besieged planet, while it lasts (MIL-26)
            const Id siege = w.planets[at(where)].siege;
            if (siege == kNone) continue;
            left = siege_days(w, where, armies::power(w, w.armies[at(w.sieges[at(siege)].army)]));
        }
        if (move::ref_days(w, c, c.planet, where) >= left) continue;  // too far to be there in time
        const armies::Weighed v = armies::weigh(w, a, id);
        const double net = v.join - v.home - forgone(w, id, alternative) * v.days;
        if (net > most) most = net, best = static_cast<Id>(i);
    }
    return best;
}

// Those who might answer a muster at `home` in time, and what each would ask.
struct Recruit {
    double ask = 0, power = 0, wage = 0;  // the least wage multiple it would come for; its fleet; its stipend's worth a day
    Id id = kNone;
};

// The wage and target an armada raised now would have; its approach's target none if it
// isn't worth raising.
struct Venture {
    Approach approach;
    double wage = 0, power = 0;
};

// Everyone who could be at a muster in time.
struct Pool {
    std::vector<Recruit> all;
    double hoped = 0, bill = 0;  // the strength a leader counts on, its own with it, and what they're paid a day at a wage of 1
};

// `sworn`: only governors and those who serve one. The rest have their own business, and seldom drop it for a war.
Pool pool_at(const World& w, Id leader, Id home, bool sworn = false) {
    const Config& c = w.config;
    const Id root = fealty::root_of(w, home);
    const auto muster = static_cast<double>(c.army.muster_days);
    Pool out{.all = {}, .hoped = combat(w, leader)};
    for (Id id = 0; id < static_cast<Id>(w.characters.size()); ++id) {
        const Character& ch = w.characters[at(id)];
        if (id == leader || ch.planet == kNone || !free_for(w, id, root) || !keeps_up(w, leader, id)) continue;
        if (sworn && ch.governs == kNone && contracts::held(w, id, ContractKind::Service) == kNone) continue;
        if (w.derived.travel(home, ch.planet) + move::ref_days(w, ch, ch.planet, home) >= muster) continue;
        const double p = combat(w, id), pay = budget::stipend(w, ch) / month(w);
        out.all.push_back({.power = p, .wage = pay, .id = id});
        out.hoped += c.armada.turnout * p;
        out.bill += c.armada.turnout * pay;
    }
    return out;
}

// What each would ask to go along with this offer, the least first.
void ask(const World& w, const Army& offer, std::vector<Recruit>& pool) {
    for (Recruit& r : pool) {
        const armies::Weighed v = armies::weigh(w, offer, r.id);  // with no wage
        const double short_of = v.home + forgone(w, r.id, 0) * v.days - v.join;
        r.ask = std::max(w.config.armada.wage_min, short_of / std::max(1e-9, r.wage * v.days));
    }
    std::sort(pool.begin(), pool.end(), [](const Recruit& a, const Recruit& b) { return a.ask != b.ask ? a.ask < b.ask : a.id < b.id; });
}

Venture venture(const World& w, Id leader, Id home) {
    Venture out;
    const Config& c = w.config;
    const double money = chest(w, leader), own = combat(w, leader);
    if (money <= 0) return out;
    const auto muster = static_cast<double>(c.army.muster_days);
    auto [pool, hoped, bill] = pool_at(w, leader, home);
    const Field places = survey(w, leader, home, {.planet = home}, hoped);
    if (places.sites.empty()) return out;
    // Alone and at once, or with others after a muster.
    const Approach alone = best_of(w, leader, places, own, 0, 0, money);
    if (alone.target != kNone) out = {alone, 0, own};
    // What it would go for with everyone it hopes for, at the least wage, money no object:
    // it may still take it with fewer.
    const Approach aim = best_of(w, leader, places, hoped, c.armada.wage_min * bill, muster, std::numeric_limits<double>::max());
    if (aim.target == kNone || pool.empty()) return out;
    Army offer{.commissioner = leader, .home = home, .target = aim.target, .target_node = aim.node, .next = aim.next,
                     .members = {leader}, .formed = w.now, .planet = home, .plan_power = hoped};
    ask(w, offer, pool);
    // A better wage brings more in, and costs more for everyone. A dozen sizes are enough to
    // find the best.
    const std::size_t step = std::max<std::size_t>(1, pool.size() / 12);
    double power = own, pay = 0;
    for (std::size_t i = 0; i < pool.size() && pool[i].ask <= c.armada.wage_max; ++i) {
        power += c.armada.turnout * pool[i].power;
        pay += c.armada.turnout * pool[i].wage;
        if ((i + 1) % step != 0 && i + 1 < pool.size()) continue;
        const Approach a = best_of(w, leader, places, power, pool[i].ask * pay, muster, money);
        if (a.target != kNone && (out.approach.target == kNone || a.value > out.approach.value)) out = {a, pool[i].ask, power};
    }
    // They were asked about the place it would go with everyone. If it's going elsewhere, with fewer, they're asked about that.
    const Approach& go = out.approach;
    if (out.power > own && (go.target != aim.target || go.node != aim.node || go.next != aim.next || out.power < hoped)) {
        offer.target = go.target, offer.target_node = go.node, offer.next = go.next, offer.plan_power = out.power;
        ask(w, offer, pool);
        double sum = own, bill_then = 0;
        for (const Recruit& r : pool) {
            if (r.ask > c.armada.wage_max) break;
            sum += c.armada.turnout * r.power, bill_then += c.armada.turnout * r.wage;
            if (sum < out.power - 1e-9) continue;
            const Approach then = best_of(w, leader, places, out.power, r.ask * bill_then, muster, money);
            if (then.target == go.target && then.node == go.node && then.next == go.next) return {then, r.ask, out.power};
            break;
        }
        // Too few would, or it costs too much: alone if it can, or not at all.
        return alone.target != kNone ? Venture{alone, 0, own} : Venture{};
    }
    return out;
}

// The player goes by worse odds than a leader would with its own money: as good as any relief takes (MIL-11).
constexpr double kPoorest = 1.0 / 3;

// The way to one planet that's likeliest to work, its gate first or straight in, with this much power.
Approach aimed(const World& w, Id leader, Id home, Id goal, double power, double wage, double wait) {
    Approach best;
    if (goal == kNone) return best;
    const Field field = survey(w, leader, home, {.planet = home, .for_lord = true, .least = kPoorest}, power);
    for (const Site& s : field.sites) {
        if ((s.next != kNone ? s.next : s.node == kNone ? s.target : kNone) != goal) continue;
        const Approach a = weigh(w, leader, s, field, power, wage, wait);
        if (a.chance >= kPoorest && (best.target == kNone || a.chance > best.chance)) best = a;
    }
    return best;
}

// The planet an armada is after in the end.
Id goal_of(const Army& a) { return a.next != kNone ? a.next : a.target; }

// Whether a lord would go with a fleet they send, in their own ships: if they've nothing else on, and can keep up with it.
bool along(const World& w, Id lord, Id leader) {
    return w.characters[at(lord)].mission == kNone && combat(w, lord) >= w.config.scout.min_combat && keeps_up(w, leader, lord);
}

}  // namespace

Id captain(const World& w, Id lord) {
    const Id home = w.characters[at(lord)].governs;
    if (home == kNone) return kNone;
    Id best = kNone;
    for (Id k : w.characters[at(lord)].contracts) {
        const Contract& ct = w.contracts[at(k)];
        if (!ct.alive || ct.kind != ContractKind::Service || ct.employer != lord || w.characters[at(ct.employee)].planet != home) continue;
        if (!free_for(w, ct.employee, fealty::root_of(w, home))) continue;
        if (best == kNone || combat(w, ct.employee) > combat(w, best)) best = ct.employee;
    }
    return best;
}

std::vector<Errand> errands(const World& w, Id lord) {
    std::vector<Errand> out;
    const Config& c = w.config;
    const Id home = w.characters[at(lord)].governs, leader = captain(w, lord);
    if (home == kNone) return out;
    const Id root = fealty::root_of(w, home);
    const Facts& facts = info::planet_facts(w, home);
    const std::vector<Id> enemies = raids::believed_enemies(w, root, facts);
    const double money = w.characters[at(lord)].wealth;
    const auto muster = static_cast<double>(c.army.muster_days);
    Pool all = leader != kNone ? pool_at(w, leader, home, true) : Pool{};
    const double with = leader != kNone && along(w, lord, leader) ? combat(w, lord) : 0;
    all.hoped += with;
    const Field places = leader != kNone ? survey(w, leader, home, {.planet = home, .for_lord = true, .least = kPoorest}, all.hoped) : Field{};
    const double own = leader != kNone ? combat(w, leader) + with : 0, stipend = leader != kNone ? budget::stipend(w, w.characters[at(leader)]) / month(w) : 0;
    for (Id t = 0; t < static_cast<Id>(w.planets.size()); ++t) {
        const Planet& p = w.planets[at(t)];
        const bool foe = p.pirate ? info::knows_pirate(facts, t) : std::find(enemies.begin(), enemies.end(), fealty::root_of(w, t)) != enemies.end();
        if (!foe || w.derived.travel(home, t) > c.armada.reach_days) continue;
        Errand e;
        e.target = t, e.defence = defences::power(w, t) + power_of(w, armies::ready(w, t)), e.income = income(w, t), e.power = all.hoped;
        const auto taken = [&](const Army& a) { return a.alive && !a.relief && (a.target == t || a.next == t) && fealty::root_of(w, a.home) == root; };
        std::vector<Site> ways;
        for (const Site& s : places.sites) {
            if ((s.next != kNone ? s.next : s.node == kNone ? s.target : kNone) == t) ways.push_back(s);
        }
        if (authority::home(w, root)) e.why = "The CTA takes no planet";  // FAC-13: the reason, where survey gives no way there
        else if (p.siege != kNone) e.why = "It's under siege already";
        else if (std::any_of(w.armies.begin(), w.armies.end(), taken)) e.why = "Your faction has a fleet on its way";
        else if (leader == kNone) e.why = "You need a commander at home to lead it";
        else if (ways.empty()) e.why = "Too strong for those who'd come";
        if (e.why) {
            out.push_back(e);
            continue;
        }
        // At the size and wage that's worth most to them, within what they have (MIL-28).
        std::vector<Recruit> pool = all.all;
        Army offer{.commissioner = leader, .home = home, .target = ways[0].target, .target_node = ways[0].node, .next = ways[0].next,
                   .members = {leader}, .formed = w.now, .planet = home, .plan_power = all.hoped};
        ask(w, offer, pool);
        bool dear = false;
        Approach most;
        const auto look = [&](double power, double wage, double bill, double wait) {
            for (const Site& s : ways) {
                const Approach a = weigh(w, leader, s, places, power, bill, wait);
                if (a.chance < kPoorest) continue;
                if (a.cost > money) {
                    dear = true;
                } else if (most.target == kNone || a.value > most.value) {
                    most = a, e.power = power, e.wage = wage, e.bill = bill;
                }
            }
        };
        look(own, 1, stipend, 0);
        double power = own, pay = 0;
        const std::size_t step = std::max<std::size_t>(1, pool.size() / 12);
        for (std::size_t i = 0; i < pool.size() && pool[i].ask <= c.armada.wage_max; ++i) {
            power += c.armada.turnout * pool[i].power;
            pay += c.armada.turnout * pool[i].wage;
            if ((i + 1) % step == 0 || i + 1 == pool.size()) look(power, pool[i].ask, pool[i].ask * (pay + stipend), muster);
        }
        // They'll weigh it by the strength it's said to be gathering, and fewer of them are worth more each: what brings that many in.
        if (most.target != kNone && e.power > own) {
            offer.plan_power = e.power;
            ask(w, offer, pool);
            double sum = own, wage = c.armada.wage_max;
            pay = 0;
            for (const Recruit& r : pool) {
                if (r.ask > c.armada.wage_max) break;
                sum += c.armada.turnout * r.power, pay += c.armada.turnout * r.wage;
                if (sum >= e.power - 1e-9) {
                    wage = r.ask;
                    break;
                }
            }
            const double size = std::min(e.power, sum);
            most = {}, dear = false;
            look(size, wage, wage * (pay + stipend), muster);
        }
        if (most.target == kNone) e.why = dear ? "You can't pay for enough of them" : "Too strong for those who'd come";
        else e.days = most.days, e.cost = most.cost, e.chance = most.chance, e.go = most;
        out.push_back(e);
    }
    std::stable_sort(out.begin(), out.end(), [](const Errand& a, const Errand& b) { return (a.why == nullptr) != (b.why == nullptr) ? a.why == nullptr : a.chance > b.chance; });
    return out;
}

Id send(World& w, Id lord, Id target, Observer* observer) {
    for (const Errand& e : errands(w, lord)) {
        if (e.target != target || e.why) continue;
        const Id leader = captain(w, lord);
        const bool goes = is_player(w, lord) && along(w, lord, leader);
        const Id army = raise(w, leader, w.characters[at(lord)].governs, e.go, e.wage, e.power, observer, lord);
        if (goes && w.armies[at(army)].alive && w.armies[at(army)].action == ArmyAction::Muster) sign_on(w, lord, army), muster_roll(w, lord, observer);
        return army;
    }
    return kNone;
}

std::vector<double> winnable(const World& w, Id planet, const std::vector<Id>& foes) {
    const Config& c = w.config;
    std::vector<double> out(foes.size(), 0);
    const Id leader = w.planets[at(planet)].governor;
    if (foes.empty() || leader == kNone || !roles::can_sail(w, planet)) return out;
    const double own = combat(w, leader), money = chest(w, leader);
    if (own < c.scout.min_combat || money <= 0) return out;
    const Id root = fealty::root_of(w, planet);
    const auto muster = static_cast<double>(c.army.muster_days);
    double hoped = own, bill = 0;
    for (Id id = 0; id < static_cast<Id>(w.characters.size()); ++id) {
        const Character& ch = w.characters[at(id)];
        if (id == leader || ch.planet == kNone || !free_for(w, id, root) || !keeps_up(w, leader, id)) continue;
        if (w.derived.travel(planet, ch.planet) + move::ref_days(w, ch, ch.planet, planet) >= muster) continue;
        hoped += c.armada.turnout * combat(w, id);
        bill += c.armada.turnout * c.armada.wage_min * budget::stipend(w, ch) / month(w);
    }
    const Field field = survey(w, leader, planet, {.planet = planet}, hoped, &foes);
    for (const Site& s : field.sites) {
        const Id t = s.next != kNone ? s.next : s.target;
        if (s.node != kNone) continue;  // straight in is enough to go by
        const auto foe = std::find(foes.begin(), foes.end(), fealty::root_of(w, t));
        if (foe == foes.end()) continue;
        // Alone, or with a part or all of those who'd come.
        bool can = sound(w, weigh(w, leader, s, field, own, 0, 0), money);
        for (int part = 1; part <= 4 && !can; ++part) {
            const double share = part / 4.0;
            can = sound(w, weigh(w, leader, s, field, own + share * (hoped - own), share * bill, muster), money);
        }
        if (can) out[static_cast<std::size_t>(foe - foes.begin())] += income(w, t) + prizes::spoils_of(w, t) / std::max(1.0, c.value.invade_months);
    }
    return out;
}

double siege_days(const World& w, Id t, double power) {
    const Planet& p = w.planets[at(t)];
    const auto& d = w.config.defence;
    const auto layer = [&](double health, double full, double fire) {
        if (health <= 0) return 0.0;
        const double odds = power / std::max(1e-9, power + health * fire);
        return health / std::max({full, health, 1e-9}) / (d.pace * std::max(1e-9, odds));
    };
    return 1 + layer(p.stations, defences::full_stations(w, t), d.station_fire) + layer(p.defence, defences::full_planet(w, t), d.planet_fire);
}

double gate_days(const World& w, Id node, double power) {
    const double defence = w.gates[at(node)].defence;
    if (defence <= 0) return 1;
    const double odds = power / std::max(1e-9, power + defence);
    return 1 + defence / std::max(defence, gates::max_defence(w, node)) / (w.config.defence.pace * std::max(1e-9, odds));
}

Approach best(const World& w, Id leader, Id home, double power, double wage, double wait) {
    return best_of(w, leader, survey(w, leader, home, {.planet = home}, power), power, wage, wait, chest(w, leader));
}

double claim(const World& w, Id id, Id planet, double share) {
    const bool lord = w.characters[at(id)].governs != kNone;
    return std::min(1.0, (lord ? w.config.armada.lord_chance : w.config.armada.seat_chance) * share) * std::max(0.0, having(w, planet, lord));
}

double feared(const World& w, Id planet) {
    const Config& c = w.config;
    const std::vector<Id> enemies = raids::believed_enemies(w, planet);
    std::vector<double> power(enemies.size(), 0);
    if (!enemies.empty()) {
        for (const Character& ch : w.characters) {
            if (!ch.alive || ch.pirate || ch.planet == kNone || w.derived.travel(ch.planet, planet) > c.armada.reach_days) continue;
            const auto it = std::find(enemies.begin(), enemies.end(), chars::faction_of(w, ch));
            if (it != enemies.end()) power[static_cast<std::size_t>(it - enemies.begin())] += c.armada.turnout * ships::fleet(w, ch).combat;
        }
    }
    double most = 0;
    for (double p : power) most = std::max(most, p);
    for (const Sighting& s : info::planet_facts(w, planet).sightings) {
        if (s.target == planet && s.time >= w.now - c.scout.threat_days * kDay) most = std::max(most, s.power);
    }
    return most;
}

double daily_wage(const World& w, const Army& a) {
    double sum = 0;
    for (Id m : a.members) {
        if (m != a.commissioner || a.sponsor != kNone) sum += a.wage * budget::stipend(w, w.characters[at(m)]) / month(w);
    }
    for (const Player& p : w.players) {  // and any player who's with it, but for the one whose own it is (MIL-28)
        if (p.character != a.sponsor && hired(w, p.character, a) > 0) sum += a.wage * budget::stipend(w, w.characters[at(p.character)]) / month(w);
    }
    return sum;
}

namespace {

// A player's papers, if they've signed on with anyone.
const Mission* papers(const World& w, Id who) {
    if (!is_player(w, who) || w.characters[at(who)].mission == kNone) return nullptr;
    const Mission& m = w.missions[at(w.characters[at(who)].mission)];
    return m.kind == MissionKind::Enlist && m.state == MissionState::Taken ? &m : nullptr;
}

}  // namespace

bool away(const World& w, Id id) {
    if (is_player(w, id)) return papers(w, id) && papers(w, id)->seen != kNever;
    const Id a = w.characters[at(id)].army;
    // An armada, even alone and paid by nobody, or a rally: not a relief its planet sent.
    return a != kNone && (!w.armies[at(a)].relief || w.armies[at(a)].wage > 0);
}

bool campaign(World& w, Id id, double alternative, Observer* observer) {
    const Config& c = w.config;
    if (!c.armada.enabled || w.now < c.gen.warmup_days * kDay) return false;  // GEN-10: the world settles first
    const Character& ch = w.characters[at(id)];
    if (ch.planet == kNone || w.planets[at(ch.planet)].pirate) return false;
    const Id open = best_open(w, id, alternative);
    if (open != kNone) {
        enlist(w, open, id, observer);
        return true;
    }
    if (w.now < ch.campaign_after) return false;
    // It raises one where it is, for that planet's faction: its own, or one that thinks no
    // ill of it.
    const Id home = ch.planet, root = fealty::root_of(w, home);
    if (!free_for(w, id, root) || opinion::standing(w, root, id) < 0) return false;
    w.characters[at(id)].campaign_after = w.now + c.armada.look_days * kDay;
    const Venture v = venture(w, id, home);
    if (v.approach.target == kNone || v.approach.value <= std::max(0.0, alternative) * (v.approach.days + v.approach.stay)) return false;
    raise(w, id, home, v.approach, v.wage, v.power, observer);
    return true;
}

namespace {

// Word goes out to the faction's planets that hear of it before the muster is over.
void call(World& w, Id id) {
    const Army& a = w.armies[at(id)];
    const Id home = a.home;
    const Time left = a.formed + muster_span(w, a) - w.now;
    for (Id p : fealty::faction_planets(w, fealty::root_of(w, home))) {
        const double trip = w.derived.travel(home, p);
        if (trip * kDay >= static_cast<double>(left)) continue;
        w.events.push({.time = w.now + heard_after(trip), .kind = EventKind::ArmadaCall, .record = id, .a = p});
    }
}

}  // namespace

Id raise(World& w, Id leader, Id home, const Approach& go, double wage, double power, Observer* observer, Id sponsor) {
    const double own = combat(w, leader);
    w.armies.push_back({.commissioner = leader, .home = home, .target = go.target, .target_node = go.node, .next = go.next,
                        .members = {leader}, .formed = w.now, .planet = home, .plan_power = std::max(own, power), .wage = wage, .sponsor = sponsor});
    const auto id = static_cast<Id>(w.armies.size() - 1);
    Character& c = w.characters[at(leader)];
    c.army = id;
    c.activity = Activity::Army;
    ++(c.governs != kNone ? w.ledger.armadas_gov : w.ledger.armadas_other);
    if (observer) {
        observer->log(w.now, "armada.raised", id,
                      "by " + std::to_string(leader) + " at " + std::to_string(home) + " against " +
                          std::to_string(go.next != kNone ? go.next : go.target) + (go.node != kNone ? " gate " + std::to_string(go.node) : "") +
                          " own " + std::to_string(own) + " hopes " + std::to_string(power) + " wage " + std::to_string(wage));
    }
    if (power <= own) {  // enough alone
        launch(w, id, observer);
        return id;
    }
    call(w, id);
    w.events.push({.time = w.now + w.config.army.muster_days * kDay, .kind = EventKind::ArmyMuster, .record = id});
    return id;
}

void rally(World& w, Id siege, Observer* observer) {
    const Config& c = w.config;
    if (!c.armada.enabled) return;
    const Siege& s = w.sieges[at(siege)];
    const Id t = s.planet, root = fealty::root_of(w, t);
    const Planet& p = w.planets[at(t)];
    if (p.pirate || p.governor == kNone || w.planets[at(root)].pirate) return;
    // The nearest planet of its faction to gather at.
    Id home = kNone;
    for (Id q : fealty::faction_planets(w, root)) {
        if (q == t || w.planets[at(q)].siege != kNone) continue;
        if (home == kNone || w.derived.travel(q, t) < w.derived.travel(home, t)) home = q;
    }
    if (home == kNone) return;
    // It pays as well as its treasury can for enough of them to match the besiegers, for the
    // rally, the trip and a few days' fighting.
    const double besiegers = armies::power(w, w.armies[at(s.army)]);
    const double days = static_cast<double>(c.armada.rally_days) + w.derived.travel(home, t) + 3;
    const double bill = c.hire.stipend_per_power * besiegers / month(w) * days;
    const double wage = bill > 0 ? std::min(c.armada.wage_max, p.treasury / bill) : c.armada.wage_max;
    if (wage < c.armada.wage_min) return;  // it can't pay for that many
    // Those who come to a planet's help hold it with whoever's there (MIL-10), so they go straight
    // to it; a gate has nothing to hide behind, and they gather first.
    const bool straight = s.node == kNone;
    const double hears = straight ? std::min(c.armada.reach_days, siege_days(w, t, besiegers)) : static_cast<double>(c.armada.rally_days);
    w.armies.push_back({.commissioner = p.governor, .home = home, .target = t, .target_node = s.node, .relief = true, .formed = w.now,
                        .planet = straight ? t : home, .plan_power = besiegers, .wage = wage, .saving = siege});
    const auto id = static_cast<Id>(w.armies.size() - 1);
    ++w.ledger.rallies;
    if (observer) observer->log(w.now, "rally.called", id, "by " + std::to_string(t) + " at " + std::to_string(home) + " wage " + std::to_string(wage));
    for (Id q : fealty::faction_planets(w, root)) {
        const double trip = w.derived.travel(t, q);
        if (trip >= hears) continue;
        w.events.push({.time = w.now + heard_after(trip), .kind = EventKind::ArmadaCall, .record = id, .a = q});
    }
    if (!straight) w.events.push({.time = w.now + c.armada.rally_days * kDay, .kind = EventKind::ArmyMuster, .record = id});
}

void post_guard(World& w, Id planet, Observer* observer) {
    const Config& c = w.config;
    const Planet& p = w.planets[at(planet)];
    const double need = civil::guard_short(w, planet), days = civil::guard_days(w, planet);
    if (!c.armada.enabled || need < c.scout.min_combat || p.governor == kNone) return;
    for (const Army& a : w.armies) {
        if (a.alive && a.guard && a.wage > 0 && a.target == planet) return;
    }
    const Id root = fealty::root_of(w, planet), home = p.liege != kNone ? p.liege : planet;
    Army offer{.commissioner = p.governor, .home = home, .target = planet, .relief = true, .formed = w.now, .planet = planet,
               .plan_power = need, .until = w.now + static_cast<Time>(days * kDay), .guard = true};
    // The least that should bring enough of those in reach, or the most it may pay if there aren't.
    std::vector<Recruit> pool;
    for (Id id = 0; id < static_cast<Id>(w.characters.size()); ++id) {
        const Character& ch = w.characters[at(id)];
        if (ch.planet == kNone || !free_for(w, id, root) || serves(w, id, planet)) continue;
        if (w.derived.travel(planet, ch.planet) + move::ref_days(w, ch, ch.planet, planet) >= std::min(c.armada.reach_days, days)) continue;
        const armies::Weighed v = armies::weigh(w, offer, id);  // with no wage
        const double power = combat(w, id), pay = budget::stipend(w, ch) / month(w) * armies::guard_share(offer, power);
        const double short_of = v.home + forgone(w, id, 0) * v.days - v.join;
        pool.push_back({.ask = std::max(c.armada.wage_min, 1.01 * short_of / std::max(1e-9, pay * v.days)), .power = power, .id = id});
    }
    std::sort(pool.begin(), pool.end(), [](const Recruit& a, const Recruit& b) { return a.ask != b.ask ? a.ask < b.ask : a.id < b.id; });
    double wage = c.armada.wage_max, power = 0;
    for (const Recruit& r : pool) {
        if (r.ask > c.armada.wage_max) break;
        power += r.power;
        if (power >= need) {
            wage = r.ask;
            break;
        }
    }
    // What it costs at a wage of 1, against the planet it may lose, or for its liege the tribute.
    const double bill = c.hire.stipend_per_power * need / month(w) * days;
    const double weeks = days / static_cast<double>(c.time.budget_days);
    const double stake = (1 - std::pow(1 - civil::revolt_chance(c, p.order), weeks)) * income(w, planet) * c.value.invade_months;
    const auto pays = [&](Id q, double worth) { return std::min({wage, worth / bill, (w.planets[at(q)].treasury - economy::monthly_costs(c, w.planets[at(q)])) / bill}); };
    const double own = pays(planet, stake);
    const double lord = p.liege != kNone && !roles::vacant(w, p.liege) ? pays(p.liege, stake * p.tribute_rate) : 0;
    const bool itself = own >= std::min(wage, lord);
    offer.wage = itself ? own : lord;
    if (offer.wage < c.armada.wage_min) return;  // neither can pay for it
    if (!itself) offer.commissioner = w.planets[at(p.liege)].governor;
    const Time until = offer.until;
    w.armies.push_back(std::move(offer));
    const auto id = static_cast<Id>(w.armies.size() - 1);
    ++w.ledger.guard_calls;
    if (observer) {
        observer->log(w.now, "guard.called", id, "at " + std::to_string(planet) + " power " + std::to_string(need) + " days " + std::to_string(days) + " wage " +
                                                     std::to_string(w.armies[at(id)].wage) + " paid by " + (itself ? "itself" : "liege") + " in reach " + std::to_string(pool.size()));
    }
    for (Id q : fealty::faction_planets(w, root)) {
        const double trip = w.derived.travel(planet, q);
        if (trip >= std::min(c.armada.reach_days, days)) continue;
        w.events.push({.time = w.now + heard_after(trip), .kind = EventKind::ArmadaCall, .record = id, .a = q});
    }
    w.events.push({.time = until, .kind = EventKind::ArmyMuster, .record = id});
}

void enlist(World& w, Id army, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    c.army = army;
    c.activity = Activity::Army;
    w.armies[at(army)].called.push_back(id);
    if (!w.armies[at(army)].relief) ++w.ledger.armadas_joined;
    if (observer) observer->log(w.now, "armada.joined", army, "by " + std::to_string(id));
    chars::wake(w, id, w.now);  // off to the muster
}

void heard(World& w, Id army, Id planet) {
    const Army& a = w.armies[at(army)];
    if (!a.alive || a.action != ArmyAction::Muster) return;
    const Id root = fealty::root_of(w, a.home);
    for (Id id = 0; id < static_cast<Id>(w.characters.size()); ++id) {
        if (w.characters[at(id)].planet == planet && free_for(w, id, root)) chars::wake(w, id, w.now);
    }
}

namespace {

// Its time is up and too few came for anything: if what it hoped for would still do, and it
// can pay for it, its leader calls again and waits another week (MIL-28).
bool wait(World& w, Id id, Observer* observer) {
    Army& a = w.armies[at(id)];
    const Time end = a.formed + muster_span(w, a);
    const Time last = a.formed + (w.config.army.muster_days + w.config.armada.wait_days) * kDay;
    const double power = armies::power(w, a) + (a.sponsor != kNone ? hired(w, a) : 0);
    if (w.now < end || end >= last || a.plan_power <= power) return false;
    const double all = daily_wage(w, a) * a.plan_power / std::max(1e-9, power - combat(w, a.commissioner));
    const double wage = a.members.size() > 1 ? all : a.wage * w.config.hire.stipend_per_power * a.plan_power / month(w);
    if ((a.sponsor != kNone ? aimed(w, a.commissioner, a.home, goal_of(a), a.plan_power, wage, 7) : best(w, a.commissioner, a.home, a.plan_power, wage, 7)).target == kNone) return false;
    a.until = std::min(last, end + 7 * kDay);
    if (observer) observer->log(w.now, "armada.waits", id, "power " + std::to_string(power) + " hoped " + std::to_string(a.plan_power));
    call(w, id);
    w.events.push({.time = a.until, .kind = EventKind::ArmyMuster, .record = id});
    return true;
}

}  // namespace

void launch(World& w, Id id, Observer* observer) {
    const Army& a = w.armies[at(id)];
    if (moot(w, a)) {
        armies::disband(w, id, observer);
        return;
    }
    if (a.relief) {
        // A rally goes when it stands a fair chance beside what the planet has left (MIL-11).
        const Id siege = a.target_node != kNone ? w.gates[at(a.target_node)].siege : w.planets[at(a.target)].siege;
        const bool on = siege != kNone && w.sieges[at(siege)].alive;
        const double beside = a.target_node != kNone ? 0 : defences::power(w, a.target);
        if (!on || armies::odds(armies::power(w, a) + beside, armies::power(w, w.armies[at(w.sieges[at(siege)].army)])) < 1.0 / 3) {
            armies::disband(w, id, observer);
            return;
        }
        ++w.ledger.rallies_sent;
        for (Id m : a.members) opinion::deed(w, a.commissioner, m, DeedKind::HelpSent, observer);
        armies::march(w, id, observer);
        return;
    }
    // One the player sent goes where they sent it, or nowhere (CHR-25).
    const Approach go = a.sponsor != kNone ? aimed(w, a.commissioner, a.home, goal_of(a), armies::power(w, a) + hired(w, a), daily_wage(w, a), 0)
                                           : best(w, a.commissioner, a.home, armies::power(w, a), daily_wage(w, a), 0);
    if (go.target == kNone && wait(w, id, observer)) return;
    if (go.target == kNone) {
        ++w.ledger.armadas_idle;
        w.characters[at(a.commissioner)].campaign_after = w.now + w.config.armada.retry_days * kDay;
        if (observer) observer->log(w.now, "armada.idle", id, "power " + std::to_string(armies::power(w, a)) + " hoped " + std::to_string(a.plan_power));
        armies::disband(w, id, observer);
        return;
    }
    ++(go.next != kNone ? w.ledger.armadas_gate_first : go.node != kNone ? w.ledger.armadas_gate : w.ledger.armadas_direct);
    Army& m = w.armies[at(id)];
    m.target = go.target;
    m.target_node = go.node;
    m.next = go.next;
    armies::march(w, id, observer);
}

bool stay(World& w, Id id, Observer* observer) {
    const auto& c = w.config.capture;
    Army& a = w.armies[at(id)];
    if (c.stay_max <= 0 || a.planet == kNone || a.members.empty()) return false;
    const double chance = w.rng[Stream::Combat].uniform(1 - c.stay_noise, 1 + c.stay_noise);
    double days = std::clamp(stay_days(w, a.planet, usual_holding(w)) * chance, c.stay_min, c.stay_max);
    const double wage = daily_wage(w, a);
    if (wage > 0) {  // no longer than its leader can pay, with its faction's share
        const double grant = std::min(w.config.armada.faction_share * wage * days, grant_purse(w, fealty::root_of(w, a.home)));
        days = std::min(days, (funds(w, a) + grant) / wage);
    }
    if (days < 1) return false;
    ++w.ledger.holds;
    a.siege = a.target = a.target_node = a.next = kNone;
    a.action = ArmyAction::Garrison;
    w.events.push({.time = w.now + static_cast<Time>(days * kDay), .kind = EventKind::ArmyMuster, .record = id, .a = a.travel_seq + 1});
    if (observer) observer->log(w.now, "armada.stays", id, "at " + std::to_string(a.planet) + " days " + std::to_string(days));
    return true;
}

bool carry_on(World& w, Id id, Observer* observer) {
    const Config& c = w.config;
    const Army& a = w.armies[at(id)];
    const Id leader = a.commissioner;
    if (!c.armada.enabled || a.relief || a.sponsor != kNone || leader == kNone || !w.characters[at(leader)].alive) return false;
    // Not if its leader left it to govern the last one.
    if (std::find(a.members.begin(), a.members.end(), leader) == a.members.end()) return false;
    const Post here{.planet = a.planet != kNone ? a.planet : gates::holder(w, a.node), .node = a.node, .out = true};
    if (here.planet == kNone) return false;
    const double power = armies::power(w, a);
    const Approach next = best_of(w, leader, survey(w, leader, a.home, here, power), power, daily_wage(w, a), 0, chest(w, leader));
    if (next.target == kNone) return false;
    ++w.ledger.armadas_on;
    Army& m = w.armies[at(id)];
    m.siege = kNone;
    m.target = next.target;
    m.target_node = next.node;
    m.next = next.next;
    armies::march(w, id, observer);
    return true;
}

namespace {

// What an armada's leader still expects from what it's doing.
double prospect(const World& w, Id id, double power, double wage, double speed) {
    const Army& a = w.armies[at(id)];
    const Id leader = a.commissioner;
    const double share = power > 0 ? combat(w, leader) / power : 1;
    // Covering what it took: the bonus it would get for saving it.
    if (a.target == kNone) return a.planet != kNone ? share * w.config.bounty.planet_months * income(w, a.planet) : 0;
    Field field;
    const Id root = fealty::root_of(w, a.home), enemy = fealty::root_of(w, a.target);
    field.purse = grant_purse(w, root);
    if (!w.planets[at(a.target)].pirate) field.near = forces(w, {enemy});
    double days = 0;
    for (std::size_t l = static_cast<std::size_t>(a.leg); l < a.route.size(); ++l) days += static_cast<double>(move::leg_time(w, a.route[l], speed)) / kDay;
    double wait = 0;
    if (a.action == ArmyAction::Muster) {
        wait = std::max(0.0, static_cast<double>(a.formed + muster_span(w, a) - w.now) / kDay);
        days = w.derived.travel(a.home, a.target);
        power = std::max(power, a.plan_power);
    }
    const Id t = a.next != kNone ? a.next : a.target;
    Site s;
    if (a.target_node != kNone && a.next == kNone) {
        s = gate_site(w, a.target_node, a.target, days, w.gates[at(a.target_node)].defence + gate_guards(w, a.target_node, a.target));
    } else {
        s = planet_site(w, leader, t, days, defences::power(w, t) + power_of(w, armies::holders(w, t)), usual_holding(w));
        if (a.next != kNone) s = after_gate(w, s, a.target_node, a.target, days, speed);
    }
    return weigh(w, leader, s, field, power, wage, wait).value;
}

}  // namespace

bool turn_back(World& w, Id id, Observer* observer) {
    const Config& c = w.config;
    const Army& a = w.armies[at(id)];
    const Id leader = a.commissioner;
    if (!c.armada.enabled || !a.alive || a.relief || a.members.empty() || leader == kNone || (a.planet == kNone && a.node == kNone)) return false;
    if (a.action == ArmyAction::Retreat || a.action == ArmyAction::Disband) return false;
    if (a.saving != kNone && w.sieges[at(a.saving)].alive) return false;  // it's saving one already
    if (a.planet != kNone && w.planets[at(a.planet)].siege != kNone && fealty::same_faction(w, a.home, a.planet)) return false;  // it's under siege itself
    for (Id m : a.members) {
        if (w.characters[at(m)].battle != kNone) return false;
    }
    const Id root = fealty::root_of(w, a.home);
    Id near = a.planet;  // where it hears the news
    if (near == kNone) near = gates::holder(w, a.node);
    if (near == kNone) near = a.home;
    const auto np = static_cast<std::int32_t>(w.planets.size());
    const double power = armies::power(w, a);
    double speed = 0, wage = -1, going_on = 0, most = 0;
    Id best = kNone;
    for (Id t = 0; t < np; ++t) {
        const Id siege = w.planets[at(t)].siege;
        if (siege == kNone || t == a.planet || fealty::root_of(w, t) != root) continue;
        const Siege& s = w.sieges[at(siege)];
        if (static_cast<double>(w.now - s.start) < w.derived.travel(t, near) * kDay) continue;  // not heard yet
        if (w.derived.travel(near, t) > c.armada.reach_days) continue;
        const Army& foe = w.armies[at(s.army)];
        const double besiegers = armies::power(w, foe);
        // It would hold the planet beside whoever's there, so it goes at the odds a liege's relief
        // does (MIL-11).
        const double there = power_of(w, armies::holders(w, t));
        const double chance = armies::odds(power + defences::power(w, t) + there, besiegers);
        if (chance < 1.0 / 3) continue;
        if (wage < 0) {  // the first it might go to: what it costs, and what it would leave
            wage = daily_wage(w, a);
            for (Id m : a.members) {
                const double v = ships::fleet(w, w.characters[at(m)]).speed;
                speed = speed == 0 ? v : std::min(speed, v);
            }
            going_on = prospect(w, id, power, wage, speed);
        }
        const bool lattice = std::all_of(a.members.begin(), a.members.end(), [&](Id m) { return move::uses_lattice(w, w.characters[at(m)]); });
        const std::vector<Leg> way = a.node != kNone ? move::plan_between(w, root, np + a.node, t, &w.characters[at(leader)].facts, true, lattice)
                                                     : move::plan(w, root, a.planet, t, &w.characters[at(leader)].facts, lattice);
        if (way.empty()) continue;
        const double days = route_days(w, way, speed);
        if (days >= siege_days(w, t, besiegers)) continue;  // it would be too late
        double kills = 0, worth = 0;
        for (Id e : foe.members) {
            for (Id v : w.characters[at(e)].ships) kills += w.map.variants[at(v)].price;
        }
        for (Id v : w.characters[at(leader)].ships) worth += w.map.variants[at(v)].price;
        const double share = combat(w, leader) / std::max(1e-9, power);
        // Its own planet, all of it; one of its vassals, the tribute.
        const Id seat = w.characters[at(leader)].governs;
        const double stake = seat == kNone ? 0 : t == seat ? holding(w, t) : w.planets[at(t)].liege == seat ? w.planets[at(t)].tribute_rate * holding(w, t) : 0;
        const double gain = share * (c.bounty.share * kills + c.bounty.planet_months * income(w, t)) + stake;
        const double lost = worth * c.combat.retreat_loss * defences::cover(w, t, power + there), bill = wage * (days + 1);
        const double grant = std::min(c.armada.faction_share * bill, grant_purse(w, root));
        const double value = chance * gain - (bill - grant) - (1 - chance) * (lost - std::min(w.characters[at(leader)].cover, lost * c.ship.insurance_payout));
        if (value <= std::max(0.0, going_on) || bill - grant > funds(w, a)) continue;
        if (best == kNone || value > most) best = siege, most = value;
    }
    if (best == kNone) return false;
    armies::divert(w, id, best, observer);
    return true;
}

void heed(World& w, Observer* observer) {
    for (Id id = 0; id < static_cast<Id>(w.armies.size()); ++id) {
        if (w.armies[at(id)].alive) turn_back(w, id, observer);
    }
}

namespace {

constexpr double kBeside = 0.6;    // how near its army the player has to be to be with it, in sector widths
constexpr double kPaidFor = 2;     // days away that nobody counts
constexpr double kDeserted = 5;    // and after which they've walked off; or this late for the muster

// It's over, and they part on good terms, or it came to nothing before they got there.
void discharge(World& w, Id who, bool served) {
    Character& c = w.characters[at(who)];
    Mission& m = w.missions[at(c.mission)];
    m.state = served ? MissionState::Done : MissionState::Expired;
    if (served) {
        auto& skill = c.skills[skill_of(m.kind)];
        skill = std::min(w.config.skill.max, skill + w.config.skill.gain);
        ++c.missions_done;
        ++w.ledger.missions_done;
        c.reputation += 1;
    }
    c.mission = kNone;
    c.activity = Activity::Idle;
    c.idle_since = w.now;
}

}  // namespace

Id serving(const World& w, Id who) { return papers(w, who) ? papers(w, who)->army : kNone; }

double signed_on(const World& w, Id who, const Army& a) {
    const Mission* m = papers(w, who);
    return m && &w.armies[at(m->army)] == &a ? combat(w, who) : 0;
}

double hired(const World& w, Id who, const Army& a) {
    const Mission* m = papers(w, who);
    if (!m || m->seen == kNever || static_cast<double>(w.now - m->seen) > kPaidFor * kDay) return 0;
    return signed_on(w, who, a);
}

double signed_on(const World& w, const Army& a) {
    double sum = 0;
    for (const Player& p : w.players) sum += signed_on(w, p.character, a);
    return sum;
}

double hired(const World& w, const Army& a) {
    double sum = 0;
    for (const Player& p : w.players) sum += hired(w, p.character, a);
    return sum;
}

Id fights_for(const World& w, Id who) {
    if (!is_player(w, who)) return kNone;
    const Id own = chars::faction_of(w, w.characters[at(who)]), army = serving(w, who);
    return own != kNone || army == kNone ? own : fealty::root_of(w, w.armies[at(army)].home);
}

std::vector<Opening> openings(const World& w, Id id) {
    const Id here = w.characters[at(id)].planet;
    return here == kNone ? std::vector<Opening>{} : openings(w, id, here, fealty::root_of(w, here));
}

std::vector<Opening> openings(const World& w, Id id, Id from, Id root) {
    std::vector<Opening> out;
    const Character& c = w.characters[at(id)];
    const Id mine = chars::faction_of(w, c);
    const bool armed = combat(w, id) >= w.config.scout.min_combat;
    for (Id i = 0; i < static_cast<Id>(w.armies.size()); ++i) {
        const Army& a = w.armies[at(i)];
        if (!a.alive || a.action != ArmyAction::Muster || a.target == kNone || a.wage <= 0 || (a.relief && !a.guard && a.target_node == kNone)) continue;
        if (fealty::root_of(w, a.home) != root || (filled(w, a) && a.sponsor != id) || moot(w, a)) continue;
        const Id where = a.guard ? a.target : a.home;
        if (static_cast<double>(w.now - a.formed) < w.derived.travel(called_from(a), from) * kDay) continue;  // not heard yet
        Opening o{.army = i, .left = static_cast<double>(a.formed + muster_span(w, a) - w.now) / kDay, .trip = where == from ? 0 : move::ref_days(w, c, from, where)};
        if (o.left <= 0) continue;
        if (c.pirate || (mine != kNone && mine != root)) o.why = "Not open to you";
        else if (c.flagged == root || opinion::get(w, id, a.commissioner) < 0 || opinion::get(w, a.commissioner, id) < 0) o.why = "They don't want you";
        else if (!armed) o.why = "Needs a stronger ship";
        else if (!a.relief && !keeps_up(w, a.commissioner, id)) o.why = "Needs a Lattice Drive";
        else if (o.trip >= o.left) o.why = "Too far to be there in time";
        out.push_back(o);
    }
    return out;
}

void sign_on(World& w, Id who, Id army) {
    const Army& a = w.armies[at(army)];
    Character& c = w.characters[at(who)];
    const Id where = a.guard ? a.target : a.home;
    Mission m{.kind = MissionKind::Enlist, .level = MissionLevel::Planet, .poster = a.commissioner, .at = where, .target = a.target,
              .posted = w.now, .expires = w.now, .state = MissionState::Taken, .taker = who, .taken = w.now};
    m.army = army;
    m.deadline = a.formed + muster_span(w, a) + static_cast<Time>(kDeserted * kDay);
    w.missions.push_back(m);
    c.mission = static_cast<Id>(w.missions.size() - 1);
    c.activity = Activity::Mission;
}

void reported(World& w, Id who, double x, double y, bool lattice, Observer* observer) {
    if (!papers(w, who)) return;
    Mission& m = w.missions[at(w.characters[at(who)].mission)];
    const Army& a = w.armies[at(m.army)];
    if (!a.alive || a.action == ArmyAction::Retreat) return;
    const auto by = [&](double px, double py) { return !lattice && std::hypot(px - x, py - y) <= kBeside; };
    const auto planet = [&](Id p) { return p != kNone && by(w.planets[at(p)].x, w.planets[at(p)].y); };
    const bool there = m.seen != kNever;
    const bool riding = !a.route.empty() && a.route[at(a.leg)].kind == LegKind::Lattice;
    const auto [ax, ay] = armies::position(w, a);
    bool here = a.guard && a.action == ArmyAction::Muster ? planet(a.target) : riding ? lattice : by(ax, ay);
    // On ahead of it, where it's going.
    if (!here && there) here = a.target_node != kNone ? by(w.map.nodes[at(a.target_node)].x, w.map.nodes[at(a.target_node)].y) : planet(a.target);
    if (!here) return;
    m.seen = w.now;
    if (there) return;
    m.outbound = false;
    opinion::deed(w, a.commissioner, who, DeedKind::CallAnswered, observer);  // as anyone who comes when called (REL-3)
    if (a.guard) opinion::deed(w, w.planets[at(a.target)].governor, who, DeedKind::HelpSent, observer);
    // And their own lord hears of it, if it's the faction's business (CHR-22).
    if (const Id k = contracts::held(w, who, ContractKind::Service); k != kNone && w.contracts[at(k)].employer != a.commissioner &&
        fealty::same_faction(w, w.characters[at(w.contracts[at(k)].employer)].governs, a.home)) {
        opinion::deed(w, w.contracts[at(k)].employer, who, DeedKind::FactionJob, observer);
    }
}

void muster_roll(World& w, Id who, Observer* observer) {
    const Mission* m = papers(w, who);
    if (!m) return;
    const Character& c = w.characters[at(who)];
    if (c.planet != kNone) reported(w, who, w.planets[at(c.planet)].x, w.planets[at(c.planet)].y, false, observer);
    const Army& a = w.armies[at(m->army)];
    const bool joined = m->seen != kNever;
    const auto days = [&](Time since) { return static_cast<double>(w.now - since) / kDay; };
    if (!a.alive || a.action == ArmyAction::Retreat || a.action == ArmyAction::Disband) discharge(w, who, joined && days(m->seen) <= kDeserted);
    else if (joined ? days(m->seen) > kDeserted : a.action != ArmyAction::Muster && w.now > m->deadline) missions::fail(w, c.mission, observer, false, "not with them");
}

void take_leave(World& w, Id who, Observer* observer) {
    const Mission* m = papers(w, who);
    if (!m) return;
    const Army& a = w.armies[at(m->army)];
    const Id planet = w.characters[at(who)].planet;
    const bool holding = a.guard || a.action == ArmyAction::Garrison;
    if (m->seen != kNever && holding && planet != kNone && planet == (a.guard ? a.target : a.planet)) discharge(w, who, true);
    else missions::fail(w, w.characters[at(who)].mission, observer);
}

void pay_day(World& w, Observer* observer) {
    for (std::size_t i = 0; i < w.players.size(); ++i) muster_roll(w, w.players[i].character, observer);
    for (Id id = 0; id < static_cast<Id>(w.armies.size()); ++id) {
        Army& a = w.armies[at(id)];
        if (!a.alive || a.wage <= 0 || a.action == ArmyAction::Retreat || a.commissioner == kNone) continue;
        if (moot(w, a)) {
            armies::call_off(w, id, observer);  // nobody to pay it, and nobody to help
            continue;
        }
        if (a.sponsor != kNone && w.characters[at(a.sponsor)].governs != a.home) {
            armies::call_off(w, id, observer);  // whoever sent it has lost the planet it's from
            continue;
        }
        // Guards are paid for the strength asked for (MSN-17).
        const double part = armies::guard_share(a, armies::power(w, a) + hired(w, a));
        const double due = part * daily_wage(w, a);
        if (due <= 0) continue;
        const Id payer = a.guard ? w.characters[at(a.commissioner)].governs : a.target;
        if (a.relief && payer == kNone) {
            armies::call_off(w, id, observer);  // whoever hired them is out of office
            continue;
        }
        // A rally is the besieged planet's to pay; an armada, its leader's own.
        double& purse = a.relief ? w.planets[at(payer)].treasury : w.characters[at(a.sponsor != kNone ? a.sponsor : a.commissioner)].wealth;
        double grant = 0;
        if (!a.relief && (a.target == kNone || !w.planets[at(a.target)].pirate)) {
            const Id root = fealty::root_of(w, a.home);
            grant = fealty::draw(w, root, std::min(w.config.armada.faction_share * due, grant_purse(w, root)));
            w.ledger.armada_grants += grant;
        }
        const double share = std::clamp((purse + grant) / due, 0.0, 1.0);
        for (Id m : a.members) {
            if (m == a.commissioner && a.sponsor == kNone) continue;
            Character& c = w.characters[at(m)];
            const double pay = share * part * a.wage * budget::stipend(w, c) / month(w);
            chars::earn(c, pay, true);
        }
        for (std::size_t i = 0; i < w.players.size(); ++i) {  // and any player who's with it, but for the one whose own it is
            const Id who = w.players[i].character;
            if (who == a.sponsor || hired(w, who, a) <= 0) continue;
            Character& c = w.characters[at(who)];
            const double pay = share * part * a.wage * budget::stipend(w, c) / month(w);
            chars::earn_pay(w, who, pay, true);
            w.missions[at(c.mission)].progress += 1;
            w.missions[at(c.mission)].dealt += pay * w.config.player.pay;
        }
        purse = std::max(0.0, purse - (share * due - grant));
        if (a.relief) w.planets[at(payer)].month_military += share * due;
        (a.guard ? w.ledger.guard_wages : a.relief ? w.ledger.rally_wages : w.ledger.armada_wages) += share * due;
        if (share >= 1) continue;
        ++w.ledger.armadas_broke;
        if (!a.relief) w.characters[at(a.commissioner)].campaign_after = w.now + w.config.armada.retry_days * kDay;
        if (observer) observer->log(w.now, "armada.broke", id, "short " + std::to_string((1 - share) * due) + " a day");
        armies::call_off(w, id, observer);
    }
}

}  // namespace lattice::armadas
