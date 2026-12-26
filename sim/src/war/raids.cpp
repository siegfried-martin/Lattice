#include "war/raids.hpp"

#include <algorithm>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/movement.hpp"
#include "info/facts.hpp"
#include "lattice/market.hpp"
#include "politics/fealty.hpp"
#include "trade/merchants.hpp"

namespace lattice::raids {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

}  // namespace

std::vector<Id> believed_enemies(const World& w, Id planet) {
    if (w.planets[at(planet)].governor == kNone) return {};
    return believed_enemies(w, fealty::root_of(w, planet), info::planet_facts(w, planet));
}

std::vector<Id> believed_enemies(const World& w, Id root, const Facts& facts) {
    std::vector<Id> out;
    for (const DipFact& f : facts.dips) {
        if (static_cast<DipState>(f.state) != DipState::War || (f.a != root && f.b != root)) continue;
        const Id other = f.a == root ? f.b : f.a;
        if (w.planets[at(other)].liege == kNone) out.push_back(other);  // still a root
    }
    return out;
}

void dispatch(World& w, Id planet, Observer* observer) {
    if (!w.config.raid.enabled) return;
    const std::vector<Id> enemies = believed_enemies(w, planet);
    if (enemies.empty()) return;
    Id target = kNone;
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        if (std::find(enemies.begin(), enemies.end(), fealty::root_of(w, q)) == enemies.end()) continue;
        if (w.derived.travel(planet, q) > w.config.dip.border_days) continue;
        if (target == kNone || w.derived.travel(planet, q) < w.derived.travel(planet, target)) target = q;
    }
    if (target == kNone) return;
    const Id gov = w.planets[at(planet)].governor;
    std::vector<Id> home;
    for (Id k : w.characters[at(gov)].contracts) {
        const Contract& ct = w.contracts[at(k)];
        if (!ct.alive || ct.kind != ContractKind::Service || ct.employer != gov) continue;
        const Character& c = w.characters[at(ct.employee)];
        if (c.activity == Activity::Serving && c.planet == planet && c.army == kNone) home.push_back(ct.employee);
    }
    // EXP-1: one starting faction, the treatment, raids at its own rate.
    const auto seat = w.config.raid.seat;
    const bool treated = seat >= 0 && seat < static_cast<std::int64_t>(w.map.seats.size()) &&
                         fealty::root_of(w, planet) == w.map.seats[static_cast<std::size_t>(seat)];
    const double share = treated ? w.config.raid.seat_share : w.config.raid.share;
    Rng& rng = w.rng[Stream::Combat];
    for (std::size_t i = 1; i < home.size(); ++i) {  // one stays
        if (!rng.chance(share)) continue;
        const Id id = home[i];
        Character& c = w.characters[at(id)];
        std::vector<Leg> route = move::sortie(w, fealty::root_of(w, planet), planet, target, w.config.raid.standoff,
                                              w.config.raid.days * kDay, move::uses_lattice(w, c));
        if (!move::start_route(w, id, std::move(route))) continue;
        c.activity = Activity::Raiding;
        if (observer) observer->log(w.now, "raid.sent", id, "from " + std::to_string(planet) + " toward " + std::to_string(target));
    }
}

void home(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    if (c.cargo_qty > 0 && c.planet != kNone) {
        const market::Fill f = market::sell(w.planets[at(c.planet)], w.config, c.cargo_good, c.cargo_qty, 0);
        chars::earn(c, f.money, true);
        c.cargo_qty -= f.qty;
        if (c.cargo_qty <= 1e-9) c.cargo_qty = 0, c.cargo_good = kGoodCount;
        c.cargo_cost = 0;
    }
    if (c.cargo_qty > 0 && c.planet != kNone) {
        if (c.pirate) {
            // Only a pirate planet buys a pirate's loot (PIR-5): what its haven won't take
            // is lost.
            w.ledger.destroyed[c.cargo_good] += c.cargo_qty;
            c.cargo_qty = 0, c.cargo_good = kGoodCount;
        } else {
            // Loot home won't buy goes where it fetches most, one trip, like a merchant's
            // (escape round); then it's back to its post.
            const merchant::Plan plan = merchant::best_trip(w, c, kNone);
            if (plan.stops.size() >= 2) {
                merchant::start(w, id, plan, observer);
                return;
            }
        }
    }
    chars::scrap_prizes(w, id);
    c.activity = Activity::Idle;
    chars::wake(w, id, w.now);
}

}  // namespace lattice::raids
