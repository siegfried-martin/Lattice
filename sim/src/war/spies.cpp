#include "war/spies.hpp"

#include <string>

#include "chars/characters.hpp"
#include "chars/missions.hpp"
#include "info/facts.hpp"
#include "pirates/suspicion.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "trade/merchants.hpp"
#include "war/armies.hpp"
#include "war/combat.hpp"

namespace lattice::spies {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

}  // namespace

bool job(const Mission& m) { return m.kind == MissionKind::Spy || m.kind == MissionKind::CopyData; }

Id target_faction(const World& w, const Character& c) {
    if (c.mission == kNone) return kNone;
    const Mission& m = w.missions[at(c.mission)];
    if (!job(m) || m.state != MissionState::Taken || !m.outbound) return kNone;
    return fealty::root_of(w, m.target);
}

bool at_target(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    Mission& m = w.missions[at(c.mission)];
    const auto& s = w.config.sus;
    ++w.ledger.spy_visits;
    // Cover: a genuine trade, buying for the market at home (INF-14: good spies are good
    // traders).
    const double before = c.cargo_qty;
    merchant::sell_here(w, id);
    merchant::buy_for(w, id, m.at);
    double extra = c.cargo_qty <= before ? s.no_trade : 0;
    info::observe_market(w, m.packet, c.planet);
    // What it sees: armies forming or stationed here.
    const Planet& here = w.planets[at(c.planet)];
    for (Id a = 0; a < static_cast<Id>(w.armies.size()); ++a) {
        const Army& army = w.armies[at(a)];
        if (!army.alive || army.planet != c.planet) continue;
        const Sighting sight{.army = a, .time = w.now, .x = here.x, .y = here.y, .target = army.target,
                             .faction = fealty::root_of(w, army.home), .power = armies::power(w, army)};
        if (observer) {
            observer->log(w.now, "army.sighted", a,
                          "by " + std::to_string(id) + " spy for " + std::to_string(army.target) + " faction " +
                              std::to_string(chars::faction_of(w, c)) + " scout 0");
        }
        info::add_sighting(c.facts, sight);
        info::add_sighting(m.packet, sight);
        if (army.action == ArmyAction::Muster) {
            ++w.ledger.musters_seen;
            extra += s.muster;
        }
    }
    const Id faction = fealty::root_of(w, c.planet);
    const double det = suspicion::detection(w, c.planet);
    if (suspicion::expose(w, id, det, extra)) {
        caught(w, id, faction, c.planet, observer);
        return true;
    }
    if (m.kind == MissionKind::CopyData) {
        // Lingering to copy everything its governor knows: a second exposure.
        info::merge_into(m.packet, info::planet_facts(w, c.planet));
        if (suspicion::expose(w, id, det, 0)) {
            caught(w, id, faction, c.planet, observer);
            return true;
        }
    }
    return false;
}

void caught(World& w, Id id, Id faction, Id planet, Observer* observer) {
    Character& c = w.characters[at(id)];
    c.flagged = faction;
    ++w.ledger.spies_caught;
    if (observer) observer->log(w.now, "spy.caught", id, planet != kNone ? "at " + std::to_string(planet) : "in space");
    if (c.mission != kNone) missions::fail(w, c.mission, observer, false, "caught");
    if (planet == kNone) return;
    const Id gov = w.planets[at(planet)].governor;
    if (gov == kNone) return;
    opinion::deed(w, gov, id, DeedKind::Caught, observer);
    // Attacked by the planet's commanders at home, if it has any (INF-13).
    std::vector<Id> guards;
    for (Id k : w.characters[at(gov)].contracts) {
        const Contract& ct = w.contracts[at(k)];
        if (!ct.alive || ct.kind != ContractKind::Service || ct.employer != gov) continue;
        const Character& g = w.characters[at(ct.employee)];
        if (g.activity == Activity::Serving && g.planet == planet && g.battle == kNone && g.army == kNone) guards.push_back(ct.employee);
    }
    if (!guards.empty() && c.battle == kNone) combat::start(w, guards, {id}, planet, false, kNone, kNone, observer);
}

}  // namespace lattice::spies
