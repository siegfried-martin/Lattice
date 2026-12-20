#include "war/threats.hpp"

#include <algorithm>
#include <utility>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/ships.hpp"
#include "info/facts.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "politics/roles.hpp"
#include "war/armies.hpp"

namespace lattice::threats {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

const Sighting* sighting_of(const Facts& f, Id army) {
    for (const Sighting& s : f.sightings) {
        if (s.army == army) return &s;
    }
    return nullptr;
}

double ready_power(const World& w, Id planet) {
    double p = 0;
    for (Id id : armies::ready(w, planet, true)) p += ships::fleet(w, w.characters[at(id)]).combat;
    return p;
}

// Relief to garrison a threatened planet, when it stands a fair chance against what was
// seen (as for a siege's call, SYS-13). Returns whether it went.
bool relieve(World& w, Id liege, Id planet, const Sighting& s, Observer* observer) {
    if (!fealty::same_faction(w, liege, planet)) return false;
    const double mine = ready_power(w, liege);
    const double a = mine * mine, d = s.power * s.power;
    if (mine <= 0 || a / (a + d) < 1.0 / 3) return false;
    if (armies::commission(w, liege, planet, true, observer) == kNone) return false;
    opinion::deed(w, w.planets[at(planet)].governor, w.planets[at(liege)].governor, DeedKind::HelpSent, observer);
    ++w.ledger.garrisons;
    return true;
}

// INF-8 (broadcast round): the planet's recent sightings go at once to every planet of its
// faction in the same star system, and to the faction's members docked at them. Returns
// the other planets that learned something.
std::vector<Id> broadcast(World& w, Id planet) {
    const Planet& p = w.planets[at(planet)];
    if (p.system == kNone) return {};
    const Time recent = w.now - w.config.scout.threat_days * kDay;
    std::vector<Sighting> news;
    for (const Sighting& s : info::planet_facts(std::as_const(w), planet).sightings) {
        if (s.time >= recent && s.target != kNone) news.push_back(s);
    }
    if (news.empty()) return {};
    const Id root = fealty::root_of(w, planet);
    auto learn = [&](Facts& f) {
        bool any = false;
        for (const Sighting& s : news) {
            const Sighting* had = sighting_of(f, s.army);
            if (had && had->time >= s.time) continue;
            info::add_sighting(f, s);
            any = true;
        }
        return any;
    };
    std::vector<Id> allied, told;
    for (Id q : w.map.systems[at(p.system)].planets) {
        if (w.planets[at(q)].governor == kNone || fealty::root_of(w, q) != root) continue;
        allied.push_back(q);
        if (q != planet && learn(w.characters[at(roles::in_charge(w, q))].facts)) told.push_back(q);
    }
    if (told.empty()) return told;  // nothing new here, so nothing new for those docked either
    for (Character& c : w.characters) {
        if (!c.alive || c.planet == kNone || std::find(allied.begin(), allied.end(), c.planet) == allied.end()) continue;
        if (chars::faction_of(w, c) == root) learn(c.facts);
    }
    return told;
}

void check_one(World& w, Id planet, Observer* observer);

}  // namespace

void check(World& w, Id planet, Observer* observer) {
    const std::vector<Id> told = w.config.scout.system_broadcast ? broadcast(w, planet) : std::vector<Id>{};
    check_one(w, planet, observer);
    for (Id q : told) check_one(w, q, observer);
}

namespace {

void check_one(World& w, Id planet, Observer* observer) {
    Planet& p = w.planets[at(planet)];
    if (p.governor == kNone) return;
    // A copy: relief sent below can move the governor out, and it shares with the steward
    // as it leaves (SYS-22).
    const std::vector<Sighting> seen = info::planet_facts(std::as_const(w), planet).sightings;
    const Id root = fealty::root_of(w, planet);
    const Time recent = w.now - w.config.scout.threat_days * kDay;
    for (const Sighting& s : seen) {
        if (s.time < recent || s.target == kNone || s.army == p.warned_army) continue;
        if (!info::believes_war(info::planet_facts(std::as_const(w), planet), root, s.faction)) continue;
        const bool mine = s.target == planet;
        const bool vassal = w.planets[at(s.target)].liege == planet;
        if (!mine && !vassal) continue;
        p.warned_army = s.army;
        ++w.ledger.warnings;
        if (observer) observer->log(w.now, "threat.seen", planet, "army " + std::to_string(s.army) + " for " + std::to_string(s.target));
        if (vassal) {
            relieve(w, planet, s.target, s, observer);
        } else if (p.liege != kNone) {
            const Time trip = std::max<Time>(1, static_cast<Time>(w.derived.travel(planet, p.liege) * kDay));
            w.events.push({.time = w.now + trip, .kind = EventKind::ThreatWarning, .record = s.army, .a = p.liege, .b = planet});
        }
    }
}

}  // namespace

void warning(World& w, Id army, Id liege, Id planet, Observer* observer) {
    // The courier brings what the planet knew about the army.
    const Facts& from = info::planet_facts(std::as_const(w), planet);
    const Sighting* s = sighting_of(from, army);
    if (!s || !w.armies[at(army)].alive) return;
    const Sighting seen = *s;  // a copy: the broadcast below can grow the facts it's in
    info::add_sighting(w.characters[at(roles::in_charge(w, liege))].facts, seen);
    if (w.config.scout.system_broadcast) {
        for (Id q : broadcast(w, liege)) check_one(w, q, observer);
    }
    if (relieve(w, liege, planet, seen, observer)) return;
    const Id up = w.planets[at(liege)].liege;
    if (up == kNone) return;
    const Time trip = std::max<Time>(1, static_cast<Time>(w.derived.travel(liege, up) * kDay));
    w.events.push({.time = w.now + trip, .kind = EventKind::ThreatWarning, .record = army, .a = up, .b = planet});
}

}  // namespace lattice::threats
