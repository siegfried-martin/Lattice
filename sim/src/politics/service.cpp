#include "politics/service.hpp"

#include <algorithm>
#include <tuple>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "politics/roles.hpp"
#include "war/armadas.hpp"

namespace lattice::service {

namespace {

constexpr double kSiegeReach = 12;  // days off a siege can be, for them to be asked to go to it
constexpr double kNotice = 2;       // days they have to answer, at least
constexpr double kSlack = 3;        // and to spare on the way, before they're thought not to be coming

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

Character& me(World& w) { return w.characters[at(w.player)]; }
const Character& me(const World& w) { return w.characters[at(w.player)]; }

Id lord(const World& w) { return w.contracts[at(contract(w))].employer; }

// Where word finds them: in port, or the last one they were in.
Id whereabouts(const World& w) { return me(w).planet != kNone ? me(w).planet : me(w).last_planet; }

bool besieged(const World& w, Id planet) {
    const Id s = w.planets[at(planet)].siege;
    return s != kNone && w.sieges[at(s)].alive;
}

void close(World& w) {
    w.order = {};
    w.ordered = w.now;
}

// Whether what they were asked to do is still there to be done.
bool stands(const World& w, const Order& o) {
    const Id root = fealty::root_of(w, w.characters[at(lord(w))].governs);
    if (o.planet != kNone) return besieged(w, o.planet) && fealty::root_of(w, o.planet) == root;
    const std::vector<armadas::Opening> open = armadas::openings(w, w.player, whereabouts(w), root);
    return std::any_of(open.begin(), open.end(), [&](const armadas::Opening& x) { return x.army == o.army; });
}

// The most pressing use the faction has for them: a planet under siege, their lord's own before any other, then an armada
// or a call for guards, their lord's own first and the nearest after that.
Order pick(const World& w) {
    const Id home = w.characters[at(lord(w))].governs, root = fealty::root_of(w, home), from = whereabouts(w);
    if (from == kNone || ships::fleet(w, me(w)).combat < w.config.scout.min_combat) return {};
    const Time answer = w.now + static_cast<Time>(w.config.player.order_days * kDay);
    Order best;
    std::tuple<bool, double> rank{true, kSiegeReach};
    for (Id q : fealty::faction_planets(w, root)) {
        if (!besieged(w, q)) continue;
        if (static_cast<double>(w.now - w.sieges[at(w.planets[at(q)].siege)].start) < w.derived.travel(q, from) * kDay) continue;  // not heard yet
        const std::tuple<bool, double> r{q != home, q == from ? 0 : move::ref_days(w, me(w), from, q)};
        if (r < rank) rank = r, best = {.planet = q, .given = w.now, .until = answer};
    }
    if (best.planet != kNone) return best;
    rank = {true, 1e9};
    for (const armadas::Opening& o : armadas::openings(w, w.player, from, root)) {
        if (o.why != nullptr || o.left - o.trip < kNotice) continue;
        const std::tuple<bool, double> r{w.armies[at(o.army)].commissioner != lord(w), o.trip};
        if (r < rank) rank = r, best = {.army = o.army, .given = w.now, .until = std::min(answer, w.now + static_cast<Time>((o.left - o.trip) * kDay))};
    }
    return best;
}

}  // namespace

Id contract(const World& w) { return w.player == kNone ? kNone : contracts::held(w, w.player, ContractKind::Service); }

budget::Terms terms(const World& w) {
    if (w.player == kNone || me(w).planet == kNone) return {.why = "You have to be in port"};
    const Character& c = me(w);
    const Planet& p = w.planets[at(c.planet)];
    if (c.governs != kNone) return {.why = "You govern a planet yourself"};
    if (contract(w) != kNone) return {.why = w.contracts[at(contract(w))].employer == p.governor ? "You serve them already" : "You're sworn to someone else"};
    if (p.governor != kNone && !p.pirate && (c.flagged == fealty::root_of(w, c.planet) || opinion::get(w, p.governor, w.player) < 0)) return {.why = "They don't want you"};
    return budget::terms(w, c.planet, w.player);
}

bool swear(World& w, Observer* observer) {
    const budget::Terms t = terms(w);
    if (t.why != nullptr) return false;
    const Id planet = me(w).planet, gov = w.planets[at(planet)].governor;
    const Id k = contracts::sign(w, ContractKind::Service, gov, w.player, t.pay, w.config.time.payment_days * kDay);
    ++w.ledger.hires;
    w.contracts[at(k)].bonus = chars::sign_on(w, w.player, planet, t.bonus, observer);
    w.order = {};
    w.ordered = w.now;  // they've a while to settle in
    if (observer) observer->log(w.now, "commander.hired", w.player, "by " + std::to_string(planet));
    return true;
}

double unserved(const World& w) {
    const Id k = contract(w);
    if (k == kNone) return 0;
    const Contract& ct = w.contracts[at(k)];
    const double term = w.config.hire.bonus_months * static_cast<double>(w.config.time.payment_days * kDay);
    return term <= 0 ? 0 : ct.bonus * std::max(0.0, 1 - static_cast<double>(w.now - ct.start) / term);
}

bool leave(World& w, Observer* observer) {
    const Id k = contract(w);
    if (k == kNone) return false;
    const Id gov = lord(w), planet = w.characters[at(gov)].governs;
    const double due = unserved(w), paid = std::clamp(me(w).wealth, 0.0, due);
    me(w).wealth -= paid;
    if (planet != kNone) w.planets[at(planet)].treasury += paid;
    else w.ledger.money_sunk += paid;
    if (due - paid > 1) opinion::deed(w, gov, w.player, DeedKind::PayMissed, observer, 1 - paid / due);
    contracts::end(w, k);
    close(w);
    if (observer) observer->log(w.now, "commander.left", w.player, "paid back " + std::to_string(paid));
    return true;
}

void daily(World& w, Observer* observer) {
    if (contract(w) == kNone) {
        w.order = {};
        return;
    }
    if (opinion::get(w, lord(w), w.player) < w.config.player.dismissed_at) {
        contracts::end(w, contract(w));
        close(w);
        ++w.ledger.fires;
        if (observer) observer->log(w.now, "commander.released", w.player, "out of favour");
        return;
    }
    const Order& o = w.order;
    if (o.given != kNever) {
        if (!stands(w, o)) {
            // They said they'd be there, and it was over without them.
            if (o.taken && w.now > o.until) refuse_order(w, observer);
            else close(w);
        } else if (!o.taken && w.now >= o.until) {
            refuse_order(w, observer);
        }
        return;
    }
    if (me(w).ships.empty() || armadas::serving(w) != kNone) return;
    if (w.ordered != kNever && static_cast<double>(w.now - w.ordered) < w.config.player.order_rest * kDay) return;
    w.order = pick(w);
}

const char* why_not(const World& w) {
    const Order& o = w.order;
    if (o.given == kNever || o.taken) return "You've no orders to answer";
    if (o.planet != kNone) return nullptr;
    if (me(w).mission != kNone) return "Finish or give up your job first";
    for (const armadas::Opening& x : armadas::openings(w, w.player, whereabouts(w), fealty::root_of(w, w.characters[at(lord(w))].governs))) {
        if (x.army == o.army) return x.why;
    }
    return "They don't need you any more";
}

bool take_order(World& w, Observer* observer) {
    if (contract(w) == kNone || why_not(w) != nullptr) return false;
    if (w.order.planet != kNone) {
        const Id from = whereabouts(w), to = w.order.planet;
        w.order.taken = true;
        w.order.until = w.now + static_cast<Time>(((from == to ? 0 : move::ref_days(w, me(w), from, to)) + kSlack) * kDay);
        return true;
    }
    armadas::sign_on(w, w.order.army);
    close(w);  // it's a job now, like any other
    if (me(w).planet != kNone) armadas::reported(w, w.planets[at(me(w).planet)].x, w.planets[at(me(w).planet)].y, false, observer);
    return true;
}

void refuse_order(World& w, Observer* observer) {
    if (contract(w) == kNone || w.order.given == kNever) return;
    const Order& o = w.order;
    const bool own = o.planet != kNone ? w.planets[at(o.planet)].governor == lord(w) : w.armies[at(o.army)].commissioner == lord(w);
    opinion::deed(w, lord(w), w.player, DeedKind::CallRefused, observer, own ? 1 : w.config.player.refusal);
    if (observer) observer->log(w.now, "order.refused", w.player, "of " + std::to_string(lord(w)));
    close(w);
}

void fought_for(World& w, Id planet, Observer* observer) {
    if (contract(w) == kNone || w.order.planet != planet) return;
    opinion::deed(w, lord(w), w.player, DeedKind::CallAnswered, observer);
    close(w);
}

}  // namespace lattice::service
