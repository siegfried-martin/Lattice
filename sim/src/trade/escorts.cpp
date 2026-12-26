#include "trade/escorts.hpp"

#include <algorithm>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "politics/budget.hpp"
#include "politics/opinion.hpp"
#include "trade/board.hpp"
#include "war/risk.hpp"

namespace lattice::escorts {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// A guard's monthly wage: a commander's stipend for its fleet (TRD-19, MIL-2).
double wage(const World& w, Id escort) { return budget::stipend(w, w.characters[at(escort)]); }

// The merchant lets its escort go: it's idle where the merchant is.
void release(World& w, Id id) {
    Character& c = w.characters[at(id)];
    const Id e = c.escort;
    Character& escort = w.characters[at(e)];
    contracts::end(w, contracts::held(w, e, ContractKind::Escort));
    c.escort = kNone;
    escort.escorting = kNone;
    escort.activity = Activity::Idle;
    if (escort.planet == kNone && escort.route.empty()) escort.planet = escort.last_planet = c.planet;
    chars::wake(w, e, w.now);
}

}  // namespace

Id guard(const World& w, Id id) {
    const Id e = w.characters[at(id)].escort;
    if (e == kNone) return kNone;
    const Id k = contracts::held(w, e, ContractKind::Escort);
    return k != kNone && w.contracts[at(k)].period > 0 ? e : kNone;
}

void consider(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    // A charter goes out and back (TRD-20); a merchant's trip has its own stops.
    const bool chartered = c.mission != kNone && w.missions[at(c.mission)].kind == MissionKind::Charter;
    std::vector<Id> stops;
    if (chartered) stops = {w.missions[at(c.mission)].target, w.missions[at(c.mission)].at};
    else for (const TripStop& s : c.trip) stops.push_back(s.planet);
    if (c.planet == kNone || stops.empty() || (c.cargo_qty <= 0 && !chartered)) return;
    const Id kept = guard(w, id);
    if (c.escort != kNone && kept == kNone) return;
    // Believed risk and days over the rest of the trip.
    double risk = 0, days = 0;
    Id from = c.planet;
    for (Id to : stops) {
        risk += risk::believed_route_risk(w, c.facts, from, to);
        days += move::trip_days(w, c, from, to);
        from = to;
    }
    if (risk <= 0) return;
    const auto& m = w.config.merchant;
    // What it would lose itself: the cargo, or the fee for the Authority's load (MSN-7) or
    // a trading house's (TRD-20).
    const double value = chartered || board::hauling(w, c) ? w.missions[at(c.mission)].pay : c.cargo_cost;
    const double loss_none = value * risk * m.loss_rate;
    // With a guard on retainer, it counts what this trip's escort would have cost, if
    // worth hiring (TRD-19).
    if (kept != kNone) {
        const double power = ships::fleet(w, w.characters[at(kept)]).combat;
        const double price = w.config.escort.rate * power * days;
        if (loss_none * power / (power + m.threat_ref * risk) > price) c.escort_worth += price;
        return;
    }
    const double budget = c.wealth - chars::reserve(w, c);
    Id best = kNone;
    double best_gain = 0, best_price = 0;
    for (Id e = 0; e < static_cast<Id>(w.characters.size()); ++e) {
        const Character& x = w.characters[at(e)];
        if (e == id || e == w.player || !x.alive || x.planet != c.planet || x.activity != Activity::Idle || x.governs != kNone) continue;
        if (x.army != kNone || x.escorting != kNone || x.mission != kNone || x.cargo_qty > 0) continue;
        if (contracts::held(w, e, ContractKind::Service) != kNone) continue;
        const double power = ships::fleet(w, x).combat;
        if (power <= 0 || (move::uses_lattice(w, c) && !move::uses_lattice(w, x))) continue;  // it has to keep up
        const double protection = power / (power + m.threat_ref * risk);
        const double price = w.config.escort.rate * power * days;
        const double gain = loss_none * protection - price;
        if (gain > best_gain && price <= budget) best_gain = gain, best = e, best_price = price;
    }
    if (best == kNone) return;
    contracts::sign(w, ContractKind::Escort, id, best, best_price, 0);
    Character& e = w.characters[at(best)];
    e.escorting = id;
    e.activity = Activity::Escorting;
    ++e.wake_seq;  // it decides nothing while it escorts
    c.escort = best;
    c.escort_worth += best_price;
    ++w.ledger.escorts;
    if (observer) observer->log(w.now, "escort.hired", best, "by " + std::to_string(id) + " for " + std::to_string(best_price));
}

void finish(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    if (c.escort == kNone) return;
    const Id e = c.escort;
    Character& escort = w.characters[at(e)];
    const double months = w.config.escort.retainer_months;
    const double spare = c.wealth - chars::reserve(w, c);
    if (guard(w, id) != kNone) {
        // On retainer: kept while it's worth its wage and the merchant can pay a month.
        const bool keeps_up = !move::uses_lattice(w, c) || move::uses_lattice(w, escort);  // whichever of them changed ships
        if (keeps_up && c.escort_worth > wage(w, e) && spare >= wage(w, e)) {
            if (escort.planet == kNone && escort.route.empty()) escort.planet = escort.last_planet = c.planet;
            chars::shop(w, e, observer);  // its wage buys ships (CHR-10)
            return;
        }
        release(w, id);
        return;
    }
    const Id k = contracts::held(w, e, ContractKind::Escort);
    if (k != kNone) {
        const double pay = chars::pay(c, w.contracts[at(k)].pay);
        chars::earn(escort, pay, true);
        w.ledger.escort_pay += pay;
        auto& skill = escort.skills[skill_of(MissionKind::Escort)];
        skill = std::min(w.config.skill.max, skill + w.config.skill.gain);
        ++escort.missions_done;
        escort.reputation += 1;
        opinion::deed(w, id, e, DeedKind::JobDone, observer);
        // Kept on (TRD-19)?
        const double month = wage(w, e);
        if (months > 0 && c.escort_worth > month && c.wealth - chars::reserve(w, c) >= months * month &&
            month > escort.earned_cargo + escort.earned_combat - pay && escort.alive && escort.battle == kNone) {
            contracts::end(w, k);
            contracts::sign(w, ContractKind::Escort, id, e, month, w.config.time.payment_days * kDay);
            if (escort.planet == kNone && escort.route.empty()) escort.planet = escort.last_planet = c.planet;
            ++w.ledger.retainers;
            if (observer) observer->log(w.now, "escort.retained", e, "by " + std::to_string(id) + " for " + std::to_string(month));
            return;
        }
    }
    release(w, id);
}

void daily(World& w, Id id) {
    const Id e = guard(w, id);
    if (e == kNone) return;
    Character& c = w.characters[at(id)];
    if (!c.alive || c.governs != kNone || c.stewards != kNone || c.pirate || c.army != kNone ||
        contracts::held(w, id, ContractKind::Service) != kNone) {
        release(w, id);
        return;
    }
    const double owed = w.contracts[at(contracts::held(w, e, ContractKind::Escort))].pay / static_cast<double>(w.config.time.payment_days);
    const double pay = chars::pay(c, owed);
    chars::earn(w.characters[at(e)], pay, true);
    w.ledger.escort_pay += pay;
}

}  // namespace lattice::escorts
