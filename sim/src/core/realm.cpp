// The player among the lords of a faction, and leading one (CHR-24, CHR-25): the rest of port.hpp's is in port.cpp and seat.cpp.
#include <algorithm>
#include <cmath>

#include "chars/characters.hpp"
#include "lattice/port.hpp"
#include "pirates/pirates.hpp"
#include "politics/authority.hpp"
#include "politics/court.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "war/armadas.hpp"
#include "war/armies.hpp"
#include "war/diplomacy.hpp"

namespace lattice::port {

namespace {

constexpr std::size_t kLords = 8;  // named as those a conquest could go to

std::size_t at(Id i) { return static_cast<std::size_t>(i); }
const Character& me(const World& w, Id player) { return w.characters[at(player)]; }
Id mine(const World& w, Id player) { return !is_player(w, player) ? kNone : me(w, player).governs; }
Id at_home(const World& w, Id player) { return mine(w, player) != kNone && me(w, player).planet == mine(w, player) ? mine(w, player) : kNone; }
// The root of the faction they lead, if they're at home to lead it.
Id ruling(const World& w, Id player) { return at_home(w, player) != kNone && diplomacy::leads(w, mine(w, player)) ? mine(w, player) : kNone; }

const Relation* between(const World& w, Id a, Id b) {
    const auto it = std::find_if(w.relations.begin(), w.relations.end(), [&](const Relation& r) { return (r.a == a && r.b == b) || (r.a == b && r.b == a); });
    return it == w.relations.end() ? nullptr : &*it;
}

const Rival* rival(const Realm& r, Id root) {
    const auto it = std::find_if(r.rivals.begin(), r.rivals.end(), [&](const Rival& v) { return v.root == root; });
    return it == r.rivals.end() ? nullptr : &*it;
}

const char* why_not_leave(const World& w, Id player, Id planet) {
    const Id army = armadas::serving(w, player), root = fealty::root_of(w, planet);
    if (authority::home(w, planet)) return "The CTA's worlds swear to no one else";  // FAC-13: the player's own included
    if (w.planets[at(planet)].siege != kNone) return "Not while your planet is under siege";
    if (army != kNone && fealty::root_of(w, w.armies[at(army)].home) == root) return "Not while you're with one of your faction's fleets";
    return nullptr;
}

// Whatever they had to say was to the faction they were in.
void start_again(World& w, Id player) {
    if (!is_player(w, player)) return;
    kept_mut(w, player).council.votes.clear(), kept_mut(w, player).council.backs = kNone;
}

bool had_a_gift(const World& w, Id player, Id who) {
    for (const Opinion& o : w.characters[at(who)].opinions) {
        if (o.of != player) continue;
        return std::any_of(o.recent.begin(), o.recent.end(), [&](const Deed& d) { return d.kind == DeedKind::Gift && w.now - d.time < w.config.time.payment_days * kDay; });
    }
    return false;
}

}  // namespace

Realm realm(const World& w, Id player) {
    Realm out;
    out.planet = mine(w, player);
    if (out.planet == kNone) return out;
    out.here = at_home(w, player) != kNone, out.root = fealty::root_of(w, out.planet), out.leads = diplomacy::leads(w, out.root);
    out.vassals = fealty::vassals(w, out.planet);
    out.planets = static_cast<std::int32_t>(fealty::faction_planets(w, out.root).size());
    out.purse = w.planets[at(out.root)].faction_treasury, out.fill = fealty::fill(w, out.root);
    out.backs = kept(w, player).council.backs, out.peace = kept(w, player).council.peace;
    const double own = diplomacy::faction_power(w, out.root);
    for (Id r = 0; r < static_cast<Id>(w.planets.size()); ++r) {
        if (r == out.root || w.planets[at(r)].liege != kNone || w.planets[at(r)].pirate) continue;
        const DipState now = diplomacy::state(w, out.root, r);
        if (now == DipState::Peace && !diplomacy::neighbours(w, out.root, r)) continue;
        Rival v{.root = r, .strength = diplomacy::faction_power(w, r) / std::max(1.0, own), .war = now == DipState::War, .truce = now == DipState::Ceasefire};
        for (const Council::Vote& c : kept(w, player).council.votes) {
            if (c.root != r) continue;
            v.support = c.support, v.voted = c.held, v.stand = c.stand;
            if (out.leads && c.wanted != kNever && now == DipState::Peace) v.waits = std::max(0.0, w.config.player.council_days - static_cast<double>(w.now - c.wanted) / kDay);
        }
        if (const Relation* rel = between(w, out.root, r); rel && v.truce) {
            v.left = static_cast<double>(rel->until - w.now) / kDay, v.tribute = rel->payer == r ? rel->amount : -rel->amount;
        }
        v.why_war = authority::home(w, r) || authority::home(w, out.root) ? "The CTA is at war with no one" : !out.leads ? "It's for your leader to say" : v.war ? "You're at war already" : v.truce ? "Not while the truce lasts" : nullptr;
        if (v.war) {
            const diplomacy::Terms t = diplomacy::terms(w, out.root, r);
            v.pays = t.pays, v.why_peace = !out.leads ? "It's for your leader to say" : t.why ? t.why : diplomacy::leads(w, r) && !diplomacy::would_settle(w, r, out.root) ? "Their leader won't have it" : nullptr;
        } else {
            v.why_peace = "You aren't at war";
        }
        out.rivals.push_back(v);
    }
    std::stable_sort(out.rivals.begin(), out.rivals.end(), [](const Rival& a, const Rival& b) { return a.war != b.war ? a.war : a.strength > b.strength; });
    // Those who take planets for the faction: its leader, and the greatest of the lords under them.
    if (out.root != out.planet) out.lords.push_back(out.root);
    std::vector<Id> under = fealty::vassals(w, out.root);
    std::vector<std::size_t> size(w.planets.size(), 0);
    for (Id p : under) size[at(p)] = fealty::below(w, p).size();
    std::stable_sort(under.begin(), under.end(), [&](Id a, Id b) { return size[at(a)] > size[at(b)]; });
    for (Id p : under) {
        if (p != out.planet && out.lords.size() < kLords) out.lords.push_back(p);
    }
    for (Id a = 0; a < static_cast<Id>(w.armies.size()); ++a) {
        const Army& f = w.armies[at(a)];
        if (!f.alive || f.sponsor != player) continue;
        out.fleets.push_back({.army = a, .leader = f.commissioner, .target = f.next != kNone ? f.next : f.target != kNone ? f.target : f.planet, .action = f.action,
                              .power = armies::power(w, f), .hoped = f.plan_power, .bill = armadas::daily_wage(w, f),
                              .left = std::max(0.0, static_cast<double>(std::max(f.until, f.formed + w.config.army.muster_days * kDay) - w.now) / kDay)});
    }
    out.why_leave = out.root == out.planet ? "You answer to nobody" : why_not_leave(w, player, out.planet);
    return out;
}

bool vote(World& w, Id player, Id root, std::int32_t stand) {
    if (at_home(w, player) == kNone || diplomacy::leads(w, fealty::root_of(w, mine(w, player))) || !rival(realm(w, player), root)) return false;
    auto& all = kept_mut(w, player).council.votes;
    auto it = std::find_if(all.begin(), all.end(), [&](const Council::Vote& v) { return v.root == root; });
    if (it == all.end()) it = all.insert(all.end(), {.root = root});
    it->stand = std::clamp(stand, -1, 1);
    return true;
}

bool back(World& w, Id player, Id lord) {
    if (at_home(w, player) == kNone) return false;
    const std::vector<Id> lords = realm(w, player).lords;
    if (lord != kNone && lord != mine(w, player) && std::find(lords.begin(), lords.end(), lord) == lords.end()) return false;
    kept_mut(w, player).council.backs = lord;
    return true;
}

bool peace_orders(World& w, Id player, PeaceOrders orders) {
    if (ruling(w, player) == kNone || orders > PeaceOrders::Any) return false;
    kept_mut(w, player).council.peace = orders;
    return true;
}

bool declare_war(World& w, Id player, Id root, Observer* observer) {
    if (ruling(w, player) == kNone) return false;
    const Realm r = realm(w, player);
    const Rival* v = rival(r, root);
    if (!v || v->why_war) return false;
    diplomacy::begin_war(w, r.root, root, observer);
    return true;
}

bool refuse_war(World& w, Id player, Id root, Observer* observer) {
    if (ruling(w, player) == kNone) return false;
    const Realm r = realm(w, player);
    const Rival* v = rival(r, root);
    if (!v || v->waits < 0) return false;
    diplomacy::refuse_war(w, r.root, root, observer);
    return true;
}

bool make_peace(World& w, Id player, Id root, Observer* observer) {
    if (ruling(w, player) == kNone || root == kNone) return false;
    // A player who leads the other side has their own say (NET-6): it's made when their orders would take it too.
    if (diplomacy::leads(w, root) && !diplomacy::would_settle(w, root, mine(w, player))) return false;
    return diplomacy::make_peace(w, mine(w, player), root, observer);
}

bool break_away(World& w, Id player, Observer* observer) {
    const Id planet = at_home(w, player);
    if (planet == kNone || w.planets[at(planet)].liege == kNone || why_not_leave(w, player, planet)) return false;
    const Id root = fealty::root_of(w, planet), lord = w.planets[at(w.planets[at(planet)].liege)].governor, leader = w.planets[at(root)].governor;
    pirates::secede(w, planet, observer);
    opinion::deed(w, lord, player, DeedKind::Forsworn, observer);
    if (leader != lord) opinion::deed(w, leader, player, DeedKind::Forsworn, observer);
    start_again(w, player);
    return true;
}

std::vector<Target> targets(const World& w, Id player) {
    std::vector<Target> out;
    if (at_home(w, player) == kNone) return out;
    for (const armadas::Errand& e : armadas::errands(w, player)) {
        out.push_back({.planet = e.target, .defence = e.defence, .income = e.income, .power = e.power, .bill = e.bill, .cost = e.cost, .days = e.days, .chance = e.chance, .why = e.why});
    }
    return out;
}

bool send_fleet(World& w, Id player, Id target, Observer* observer) { return at_home(w, player) != kNone && armadas::send(w, player, target, observer) != kNone; }

bool recall(World& w, Id player, Id army, Observer* observer) {
    if (at_home(w, player) == kNone || army < 0 || army >= static_cast<Id>(w.armies.size())) return false;
    const Army& a = w.armies[at(army)];
    if (!a.alive || a.sponsor != player || a.action == ArmyAction::Retreat || a.action == ArmyAction::Disband) return false;
    armies::call_off(w, army, observer);
    return true;
}

Audience audience(const World& w, Id player) {
    Audience out;
    const Id home = mine(w, player), here = !is_player(w, player) ? kNone : me(w, player).planet;
    if (home == kNone || here == kNone || here == home || w.planets[at(here)].pirate || w.planets[at(here)].governor == kNone) return out;
    out.governor = w.planets[at(here)].governor;
    const Character& them = w.characters[at(out.governor)];
    out.opinion = opinion::get(w, out.governor, player);
    out.gift = court::gift_worth(w, out.governor);
    if (them.planet != here) {
        out.why_serve = out.why_have = out.why_gift = "They're away";
        return out;
    }
    const fealty::Answer a = fealty::would_serve(w, here, home);
    out.why_serve = a.why, out.rather = a.rather;
    const Id own = fealty::root_of(w, home), root = fealty::root_of(w, here), leader = w.planets[at(root)].governor;
    const double least = w.config.fealty.rival_opinion;
    if (own == root) out.why_have = "You're of their faction already";
    else if (authority::home(w, here)) out.why_have = "The CTA takes no one's oath";
    else if (const char* why = why_not_leave(w, player, home)) out.why_have = why;
    else if (diplomacy::at_war(w, own, root)) out.why_have = "You're at war with them";
    else if (w.derived.travel(home, here) > static_cast<double>(w.config.fealty.threat_days)) out.why_have = "Your planet is too far away";
    else if (out.opinion < least) out.why_have = "They don't trust you";
    else if (leader == kNone || opinion::get(w, leader, player) < least) out.why_have = "Their leader doesn't trust you";
    out.why_gift = out.gift <= 0 ? "They want nothing from you" : had_a_gift(w, player, out.governor) ? "They've had one from you this month" : me(w, player).wealth < out.gift ? "You can't afford it" : nullptr;
    return out;
}

bool invite(World& w, Id player, Observer* observer) {
    const Audience a = audience(w, player);
    if (a.governor == kNone || a.why_serve) return false;
    const Id here = me(w, player).planet, home = mine(w, player);
    if (w.planets[at(here)].liege == kNone) fealty::join(w, here, home, observer);
    else fealty::depart(w, here, home, observer);
    return true;
}

bool swear_fealty(World& w, Id player, Observer* observer) {
    const Audience a = audience(w, player);
    if (a.governor == kNone || a.why_have) return false;
    const Id here = me(w, player).planet, home = mine(w, player);
    if (w.planets[at(home)].liege == kNone) fealty::join(w, home, here, observer);
    else fealty::depart(w, home, here, observer);
    start_again(w, player);
    return true;
}

bool give(World& w, Id player, Observer* observer) {
    const Audience a = audience(w, player);
    return a.governor != kNone && !a.why_gift && court::send_gift(w, player, me(w, player).planet, a.governor, me(w, player).planet, observer);
}

}  // namespace lattice::port
