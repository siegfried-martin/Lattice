#include "politics/ambition.hpp"

#include <algorithm>
#include <cmath>
#include <string>

#include "pirates/pirates.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "war/diplomacy.hpp"

namespace lattice::ambition {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

}  // namespace

double branch_power(const World& w, Id planet) {
    double power = diplomacy::planet_power(w, planet);
    for (Id p : fealty::below(w, planet)) power += diplomacy::planet_power(w, p);
    return power;
}

double share(const World& w, Id planet, double extra) {
    const Id root = fealty::root_of(w, planet);
    if (root == planet) return 1;
    const double total = diplomacy::faction_power(w, root) + extra;
    return total > 0 ? (branch_power(w, planet) + extra) / total : 0;
}

double of(const World& w, Id planet, double extra) {
    const auto& c = w.config.ambition;
    const Planet& p = w.planets[at(planet)];
    if (p.liege == kNone || p.governor == kNone) return 0;
    const double x = (share(w, planet, extra) - c.share_floor) / (0.5 - c.share_floor);
    if (x <= 0) return 0;
    const Id root = fealty::root_of(w, planet);
    double opinion = 100;
    for (Id above : {p.liege, root}) {
        const Id gov = w.planets[at(above)].governor;
        if (gov != kNone) opinion = std::min(opinion, opinion::get(w, p.governor, gov));
    }
    return x * x * std::exp(-opinion / c.opinion_scale) * (0.5 + w.characters[at(p.governor)].risk);
}

void check_rebellion(World& w, Id planet, Observer* observer) {
    if (w.now < w.config.gen.warmup_days * kDay || w.config.ambition.rebel_scale <= 0) return;
    const double ambition = of(w, planet);
    if (ambition <= 0 || w.rng[Stream::Events].uniform01() >= w.config.ambition.rebel_scale * ambition) return;
    if (observer) {
        observer->log(w.now, "planet.rebelled", planet,
                      "ambition " + std::to_string(ambition) + " share " + std::to_string(share(w, planet)) + " branch " +
                          std::to_string(fealty::below(w, planet).size() + 1) + " of " +
                          std::to_string(fealty::faction_planets(w, fealty::root_of(w, planet)).size()));
    }
    ++w.ledger.ambition_rebellions;
    pirates::secede(w, planet, observer);
}

}  // namespace lattice::ambition
