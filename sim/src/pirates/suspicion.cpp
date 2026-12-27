#include "pirates/suspicion.hpp"

#include <algorithm>
#include <cmath>
#include <string>

#include "chars/characters.hpp"
#include "chars/movement.hpp"
#include "pirates/pirates.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "war/diplomacy.hpp"
#include "war/spies.hpp"

namespace lattice::suspicion {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

void confiscate(World& w, Character& c) {
    w.ledger.destroyed[kStims] += c.cargo_qty;
    w.ledger.confiscated += c.cargo_qty;
    c.cargo_qty = 0, c.cargo_cost = 0, c.cargo_good = kGoodCount;
}

}  // namespace

double intensity(const World& w, Id planet) {
    const Planet& p = w.planets[at(planet)];
    const auto& s = w.config.sus;
    const Id root = fealty::root_of(w, planet);
    return 1 + s.police_per_unit * p.policing / w.config.value.security_unit + (diplomacy::enemies(w, root).empty() ? 0 : s.war);
}

double detection(const World& w, Id planet) { return w.config.sus.detect * intensity(w, planet); }

double stealth(const World& w, const Character& c) {
    bool covert = !c.ships.empty();
    for (Id v : c.ships) covert = covert && shuttle(w.map.variants[at(v)].cls) && w.map.variants[at(v)].cls != ShipClass::HeavyShuttle;
    return c.stealth + (covert ? w.config.stealth.hull : 0);
}

bool expose(World& w, Id id, double det, double extra) {
    Character& c = w.characters[at(id)];
    c.suspicion += std::max(0.0, det - stealth(w, c)) + extra;
    ++w.ledger.inspections;
    if (w.rng[Stream::Missions].chance(std::min(1.0, c.suspicion))) return true;
    const auto& st = w.config.stealth;
    c.stealth += st.gain * std::max(0.0, 1 - c.stealth / st.max);
    return false;
}

bool on_landing(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    const Id planet = c.planet;
    if (planet == kNone) return false;
    const Planet& p = w.planets[at(planet)];
    const Id root = fealty::root_of(w, planet);
    const bool contraband = c.cargo_good == kStims && c.cargo_qty > 0;
    const bool spied_on = spies::target_faction(w, c) == root || (c.flagged != kNone && c.flagged == root);
    if (p.pirate || c.governs != kNone || (!contraband && !spied_on)) {
        c.suspicion = 0;  // nothing to find here: the trip's over (INF-14)
        c.flagged = kNone;
        return false;
    }
    if (!contraband) return false;  // a spy: its exposure comes with its job
    const double relation = std::max(0.0, pirates::relation(w, c));
    if (!expose(w, id, detection(w, planet), w.config.sus.pirate * relation)) return false;
    confiscate(w, c);
    opinion::deed(w, p.governor, id, DeedKind::Caught, observer);
    ++w.ledger.caught;
    if (observer) observer->log(w.now, "smuggler.caught", id, "at " + std::to_string(planet));
    return true;
}

double believed_catch(const World& w, const Character& c, Id from, Id to) {
    const auto& s = w.config.sus;
    const double hidden = stealth(w, c);
    const double landing = std::min(1.0, std::max(0.0, s.detect - hidden) + s.pirate * std::max(0.0, pirates::relation(w, c)));
    const double gate = w.derived.route(from, to, move::uses_lattice(w, c)).lattice > 0 ? std::max(0.0, s.lattice - hidden) : 0;
    return 1 - (1 - landing) * (1 - std::min(1.0, gate));
}

bool on_boarding(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    if (c.cargo_good != kStims || c.cargo_qty <= 0) return false;
    const double chance = w.config.sus.lattice - stealth(w, c);
    if (chance <= 0) return false;
    ++w.ledger.inspections;
    if (!w.rng[Stream::Missions].chance(chance)) return false;
    confiscate(w, c);
    c.authority_opinion = std::max(-100.0, c.authority_opinion + w.config.deed.amount[static_cast<std::size_t>(DeedKind::Caught)]);
    ++w.ledger.caught;
    if (observer) observer->log(w.now, "smuggler.caught", id, "on the Lattice");
    return true;
}

}  // namespace lattice::suspicion
