#include "economy/economy.hpp"
#include "lattice/market.hpp"
#include "politics/governor.hpp"

#include <algorithm>

#include "chars/missions.hpp"
#include "politics/ambition.hpp"
#include "politics/budget.hpp"
#include "politics/court.hpp"
#include "politics/civil.hpp"
#include "politics/fealty.hpp"
#include "politics/relief.hpp"
#include "politics/roles.hpp"
#include "trade/merchants.hpp"
#include "war/armadas.hpp"
#include "war/armies.hpp"
#include "war/diplomacy.hpp"
#include "war/gates.hpp"
#include "war/prizes.hpp"
#include "pirates/pirates.hpp"
#include "pirates/smuggling.hpp"
#include "war/raids.hpp"

namespace lattice::governor {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

}  // namespace

void schedule(World& w) {
    const auto n = static_cast<std::int64_t>(w.planets.size());
    const Time week = w.config.time.budget_days * kDay;
    for (std::int64_t p = 0; p < n; ++p) {
        w.events.push({.time = stagger(week, p, n), .phase = Phase::Cadence, .kind = EventKind::GovernorWeekly, .record = p,
                       .period = week});
    }
}

void weekly(World& w, Id planet, Observer* observer) {
    if (const Id node = w.gates.empty() ? kNone : gates::held_by(w, planet); node != kNone) gates::check(w, node, observer);
    // A dead governor's seat, once its chooser has heard (FAC-17). While it waits, the
    // steward runs the budget and the planet commissions nothing.
    const bool vacant = roles::settle(w, planet, observer);
    if (w.planets[at(planet)].pirate) {
        // A pirate planet: defence and raids, no politics (PIR-1, PIR-3).
        budget::weekly(w, planet, observer);
        if (!vacant) pirates::dispatch(w, planet, observer);
        smuggling::post(w, planet, observer);
        return;
    }
    if (!vacant) civil::check_revolt(w, planet, observer);  // ECO-13
    if (w.planets[at(planet)].pirate) return;
    diplomacy::root_weekly(w, planet, observer);
    const bool players = roles::players(w, planet);  // nothing political is done in their name (CHR-24)
    if (!vacant && !players) {
        fealty::check_defection(w, planet, observer);
        fealty::check_petition(w, planet, observer);  // FAC-24
        ambition::check_rebellion(w, planet, observer);  // FAC-20
    }
    if (!vacant) relief::weekly(w, planet, observer);
    if (!vacant) civil::call_guard(w, planet, observer);  // ECO-13, MSN-17
    roles::steward_weekly(w, planet, observer);
    budget::weekly(w, planet, observer);
    if (vacant) return;
    armies::retake_gate(w, planet, observer);
    if (!players && roles::home(w, planet) && w.characters[at(w.planets[at(planet)].governor)].army == kNone) {
        armadas::campaign(w, w.planets[at(planet)].governor, 0, observer);  // MIL-28
    }
    raids::dispatch(w, planet, observer);
    missions::root_weekly(w, planet, observer);
    missions::planet_weekly(w, planet, observer);
    missions::post_charter(w, planet, observer);  // TRD-20
    court::post_spy_job(w, planet, observer);  // SYS-17
}

bool holds_gates(const World& w, Id planet) {
    const Group& g = w.map.groups[at(w.planets[at(planet)].group)];
    return g.holder == planet && g.node != kNone;
}

bool has_hop(const World& w, Id planet) {
    const auto& to_gate = w.map.groups[at(w.planets[at(planet)].group)].lanes;
    if (std::find(to_gate.begin(), to_gate.end(), planet) != to_gate.end()) return true;
    return std::any_of(w.map.hop_lanes.begin(), w.map.hop_lanes.end(), [&](const HopLane& h) { return h.a == planet || h.b == planet; });
}

double dues_owed(const World& w, Id planet) {
    const auto& d = w.config.dues;
    if (w.planets[at(planet)].pirate) return 0;
    return d.access + (holds_gates(w, planet) ? d.gate : 0) + (has_hop(w, planet) ? d.hop : 0);
}

void monthly(World& w, Id planet, Observer* observer) {
    Planet& p = w.planets[at(planet)];
    const double own_net = p.own_income;
    // Dues (SYS-20): the Authority spends authority.maintenance of them on the network, a
    // sink, and keeps the rest for mercenary contracts. Pirate planets pay none (ECO-14).
    const double owed = dues_owed(w, planet);
    const double dues = market::spend(p, owed);
    w.ledger.dues_unpaid += owed - dues;
    const double upkeep = dues * w.config.dues.maintenance;
    w.authority.treasury += dues - upkeep;
    w.ledger.dues += dues;
    w.ledger.maintenance += upkeep;
    w.ledger.money_sunk += upkeep;
    economy::planet_payment(w, planet);  // running costs next (ECO-19)

    fealty::tax_opinion(w, planet, observer);  // taxes are paid daily (FAC-6, FAC-21)
    fealty::set_rates(w, planet, observer);
    if (p.liege == kNone) diplomacy::pay_ceasefire(w, planet, observer);
    budget::pay_stipends(w, planet, observer);
    // Then policing, as much as is left for it: a broke governor cuts services (ECO-19).
    p.policing = market::spend(p, p.policing);
    w.ledger.policing += p.policing;
    w.ledger.money_sunk += p.policing;
    if (p.liege == kNone) merchant::pay_salaries(w, planet, observer);
    if (p.liege == kNone && !p.pirate) prizes::pay(w, planet, observer);  // MIL-18
    budget::pay_governor(w, planet);  // the last bill
    court::spy_monthly(w, planet);                // SYS-17, before the court spends
    court::steward_monthly(w, planet, observer);  // REL-15

    // CHK-26: the month's flows, by its faction's state.
    if (!p.pirate) {
        const std::size_t war = diplomacy::enemies(w, fealty::root_of(w, planet)).empty() ? 0 : 1;
        Ledger& l = w.ledger;
        l.month_net[war] += own_net;
        l.month_military[war] += p.month_military;
        if (p.liege != kNone && own_net > 0) {
            l.vassal_net[war] += own_net;
            l.vassal_tribute[war] += p.tribute_paid + p.faction_paid;  // all it pays up (FAC-6, FAC-21)
        }
    }
    p.month_military = 0;
}

}  // namespace lattice::governor
