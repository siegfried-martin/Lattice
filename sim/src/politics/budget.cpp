#include "lattice/market.hpp"
#include "politics/budget.hpp"

#include <algorithm>
#include <cmath>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/ships.hpp"
#include "economy/economy.hpp"
#include "economy/projects.hpp"
#include "politics/civil.hpp"
#include "politics/fealty.hpp"
#include "info/facts.hpp"
#include "politics/court.hpp"
#include "politics/opinion.hpp"
#include "politics/roles.hpp"
#include "war/armadas.hpp"
#include "war/armies.hpp"
#include "war/defences.hpp"
#include "war/diplomacy.hpp"
#include "war/prizes.hpp"
#include "war/raids.hpp"

namespace lattice::budget {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

struct Unit {
    double cost = 0, value = 0;
    double flat = 0;  // worth that isn't diminished per unit: the odds of keeping the planet level off by themselves
};

// An option is a list of units; the k-th is worth d^k times its own value, d set by the
// risk of whoever decides the option's line (SYS-5).
struct Option {
    std::vector<Unit> units;
    std::size_t funded = 0;
    std::size_t next = 0;  // the next unit to weigh: past the funded and the skipped
    double d = 0;
};

// A commander signed on with a bonus serves its term, hire.bonus_months (MIL-23).
bool in_term(const World& w, const Contract& ct) {
    const auto& c = w.config;
    return c.hire.bonus_months > 0 && static_cast<double>(w.now - ct.start) < c.hire.bonus_months * static_cast<double>(c.time.payment_days * kDay);
}

// Who a governor considers hiring (SYS-9): characters at planets within hire.range_days,
// with no salary or steward contract and not on a mission, best commander fitness first
// (CHR-20). With a signing bonus (MIL-23) the unarmed too, else only the armed. With
// hire.lure_margin, another governor's sworn commanders (MIL-24), unless it's on loan
// or in an army.
std::vector<Id> candidates(const World& w, Id planet) {
    std::vector<std::pair<double, Id>> scored;
    const Planet& home = w.planets[at(planet)];
    const auto& h = w.config.hire;
    for (Id id = 0; id < static_cast<Id>(w.characters.size()); ++id) {
        const Character& c = w.characters[at(id)];
        if (is_player(w, id)) continue;  // whom the player serves is up to them (CHR-17)
        if (!c.alive || c.governs != kNone || c.stewards != kNone || c.planet == kNone || c.mission != kNone || c.ships.empty()) continue;
        if (c.escorting != kNone) continue;  // guarding a merchant (TRD-19)
        if (w.derived.travel(c.planet, planet) > h.range_days) continue;
        if (contracts::held(w, id, ContractKind::MerchantSalary) != kNone) continue;
        if (contracts::sworn_scout(w, id) != kNone) continue;  // sworn to scout (INF-9)
        const Id k = contracts::held(w, id, ContractKind::Service);
        if (k != kNone) {
            const Contract& ct = w.contracts[at(k)];
            if (h.lure_margin <= 0 || ct.employer == home.governor || ct.loan != kNone || c.army != kNone || in_term(w, ct)) continue;
        }
        if (c.pirate != home.pirate) continue;  // pirates serve pirate planets, and only pirates do
        const double power = ships::fleet(w, c).combat;
        if (h.bonus_months <= 0 && power < w.config.scout.min_combat) continue;
        scored.emplace_back(-roles::fitness(w, roles::Post::Commander, home.governor, id, planet), id);
    }
    std::sort(scored.begin(), scored.end());
    std::vector<Id> out;
    for (auto [score, id] : scored) out.push_back(id);
    return out;
}

// Its commanders; with borrowed false, only its own, not those lent to it (MIL-3), which
// it pays but doesn't hire or let go.
std::vector<Id> sworn(const World& w, Id governor, bool borrowed = true) {
    std::vector<Id> out;
    for (Id k : w.characters[at(governor)].contracts) {
        const Contract& ct = w.contracts[at(k)];
        if (ct.alive && ct.kind == ContractKind::Service && ct.employer == governor && (borrowed || ct.loan == kNone)) {
            out.push_back(ct.employee);
        }
    }
    return out;
}

}  // namespace

double threat(const World& w, Id planet) {
    const Config& c = w.config;
    const std::vector<Id> enemies = raids::believed_enemies(w, planet);
    bool border = false;
    for (const Sighting& s : info::planet_facts(w, planet).sightings) {
        if (s.target == planet && s.time >= w.now - c.scout.threat_days * kDay) border = true;
    }
    for (Id q = 0; q < static_cast<Id>(w.planets.size()) && !enemies.empty() && !border; ++q) {
        if (std::find(enemies.begin(), enemies.end(), fealty::root_of(w, q)) != enemies.end() &&
            w.derived.travel(planet, q) <= c.dip.border_days) {
            border = true;
        }
    }
    return 1 + (enemies.empty() ? 0 : c.value.war_mult) + (border ? c.value.border_mult : 0);
}

double danger(const World& w, Id planet) {
    const Config& c = w.config;
    const Planet& p = w.planets[at(planet)];
    const double risk = p.pirate ? 0 : info::believed_risk(info::planet_facts(w, planet), p.sector);
    return threat(w, planet) + (risk >= c.hunt.fleet_risk ? c.value.pirate_mult * std::min(risk, c.hunt.risk_max) : 0);
}

namespace {

bool at_war(const World& w, Id planet) { return !raids::believed_enemies(w, planet).empty(); }

// The months over which it spends what it holds above that, or refills a shortfall: at war
// it spends its savings faster.
double drawdown(const World& w, Id planet) {
    const auto& b = w.config.budget;
    return at_war(w, planet) ? b.war_drawdown_months : b.drawdown_months;
}

}  // namespace

double hoard(const World& w, Id planet) {
    const Config& c = w.config;
    const Planet& p = w.planets[at(planet)];
    return 1 + c.budget.hoard * std::clamp(p.treasury / economy::treasury_reserve(c, p) - 1, 0.0, c.budget.hoard_cap);
}

double means(const World& w, Id planet) {
    const Config& c = w.config;
    const Planet& p = w.planets[at(planet)];
    const double income = std::max(0.0, p.net_avg) * static_cast<double>(c.time.payment_days);
    if (c.budget.drawdown_months <= 0) return income;
    const double spare = p.treasury - economy::treasury_reserve(c, p);
    return income + std::max(0.0, spare) / drawdown(w, planet);
}

double rep_factor(const World& w, const Character& c) {
    const auto& h = w.config.hire;
    const double rep = std::max(0.0, c.reputation);
    return 1 + h.rep_mult * rep / (rep + h.rep_half);
}

double stipend(const World& w, const Character& c) {
    return w.config.hire.stipend_per_power * ships::fleet(w, c).combat * rep_factor(w, c);
}

namespace {

// What a planet pays a commander: a pirate planet pays pirate.salary of it (PIR-5).
double pay_at(const World& w, Id planet, const Character& c) {
    return stipend(w, c) * (w.planets[at(planet)].pirate ? w.config.pirate.salary : 1);
}

// The same for a fleet of a given power (MIL-23: what a hire will field).
double pay_at(const World& w, Id planet, const Character& c, double power) {
    return w.config.hire.stipend_per_power * power * rep_factor(w, c) * (w.planets[at(planet)].pirate ? w.config.pirate.salary : 1);
}

// A sworn scout (INF-9, sweep round): a planet at war keeps one, to inform on the war, on
// the stipend for its fleet's power (MIL-2). It serves scout.term_months at least; after
// that it's let go at peace or in debt. A new one is the fastest armed candidate who takes
// it, if the month's money left (`room`) holds its stipend: the stipend plus its sweeps'
// pay at scout.sworn_share, flying all month, must beat what it makes now (SYS-9).
void keep_scout(World& w, Id planet, double room, Observer* observer) {
    const Config& c = w.config;
    const Planet& p = w.planets[at(planet)];
    const Id gov = p.governor;
    const bool war = !raids::believed_enemies(w, planet).empty();
    const Time term = static_cast<Time>(c.scout.term_months * static_cast<double>(c.time.payment_days * kDay));
    for (Id k : std::vector<Id>(w.characters[at(gov)].contracts)) {
        Contract& ct = w.contracts[at(k)];
        if (!ct.alive || ct.kind != ContractKind::Scout || ct.period <= 0 || ct.employer != gov) continue;
        if (w.now - ct.start < term) return;  // serving its term
        if (war) {
            ct.pay = pay_at(w, planet, w.characters[at(ct.employee)]);
            return;
        }
        const Id id = ct.employee;
        contracts::end(w, k);
        ++w.ledger.scouts_released;
        chars::wake(w, id, w.now);
        if (observer) observer->log(w.now, "scout.released", id, "by " + std::to_string(planet));
        return;
    }
    if (!war) return;
    Id best = kNone;
    double fastest = 0, best_pay = 0;
    for (Id id : candidates(w, planet)) {
        const Character& ch = w.characters[at(id)];
        if (contracts::held(w, id, ContractKind::Service) != kNone || ch.cargo_qty > 0) continue;
        const ships::Fleet f = ships::fleet(w, ch);
        if (f.combat < c.scout.min_combat || f.speed <= fastest) continue;
        const double pay = pay_at(w, planet, ch);
        const double sweeps = c.scout.sworn_share * c.scout.sweep_pay * f.speed * static_cast<double>(c.time.payment_days);
        if (pay > room || pay + sweeps <= ch.earned_cargo + ch.earned_combat) continue;
        best = id, fastest = f.speed, best_pay = pay;
    }
    if (best == kNone) return;
    roles::record_path(w.characters[at(best)]);
    contracts::sign(w, ContractKind::Scout, gov, best, best_pay, c.time.payment_days * kDay);
    ++w.ledger.scouts_hired;
    chars::wake(w, best, w.now);
    if (observer) observer->log(w.now, "scout.hired", best, "by " + std::to_string(planet));
}

// What one person is offered (MIL-23, MIL-24): the power it will field, the signing
// bonus, and its pay.
struct Offer {
    double power = 0, bonus = 0, pay = 0;
    bool bound = false;  // serving its term (MIL-23)
};

// What it offers someone. A candidate is offered a signing bonus (MIL-23): a fighter's price where it
// is. An unarmed one is valued at the power that gives it; an armed one at
// its own. A unit costs its pay plus the bonus over hire.bonus_months. Those it keeps,
// and the governor's own fleet, get none. The pay is the stipend for that power
// (MIL-2), except to outbid (MIL-24): another governor's commander is offered its pay
// x hire.lure_margin, if that's within hire.bid_max x the stipend, and one lured
// keeps its higher pay, within the same cap.
Offer offered(const World& w, Id planet, Id id, bool kept, yards::Prices& prices, bool& too_dear) {
    const Config& c = w.config;
    const Character& ch = w.characters[at(id)];
    Offer o;
    o.power = ships::fleet(w, ch).combat;
    if (!kept && c.hire.bonus_months > 0) {
        o.bonus = chars::arms_price(w, id, &prices);
        if (o.power < c.scout.min_combat) {
            const chars::NextShip n = chars::next_ship(w, id, chars::Path::Warrior, true, &prices);
            o.power += n.pick != kNone ? n.gain : 0;
        }
    }
    const double standard = pay_at(w, planet, ch, o.power);
    o.pay = standard;
    const Id k = id == w.planets[at(planet)].governor ? kNone : contracts::held(w, id, ContractKind::Service);
    if (k == kNone) return o;
    const double now = w.contracts[at(k)].pay;
    o.bound = kept && in_term(w, w.contracts[at(k)]);
    if (kept) {
        o.pay = std::max(standard, std::min(now, c.hire.bid_max * standard));
    } else {
        o.pay = std::max(standard, c.hire.lure_margin * now);
        too_dear = o.pay > c.hire.bid_max * standard;  // more than it would ever offer
    }
    return o;
}

// Whether it would take that. One accepts if the pay and the bonus spread
// over hire.bonus_months beat what it makes now (SYS-9, MIL-23); another governor's
// commander, if the pay beats its own by hire.lure_margin (MIL-24).
bool would_take(const World& w, Id id, const Offer& f) {
    const Config& c = w.config;
    const Character& ch = w.characters[at(id)];
    if (const Id serving = contracts::held(w, id, ContractKind::Service); serving != kNone) return f.pay >= c.hire.lure_margin * w.contracts[at(serving)].pay;
    return f.pay + (f.bonus > 0 ? f.bonus / c.hire.bonus_months : 0) > ch.earned_cargo + ch.earned_combat;
}

void take_on(World& w, Id planet, Id id, const Offer& f, Observer* observer) {
    const Config& c = w.config;
    if (const Id serving = contracts::held(w, id, ContractKind::Service); serving != kNone) {
        contracts::end(w, serving);
        ++w.ledger.lures;
        if (observer) observer->log(w.now, "commander.lured", id, "by " + std::to_string(planet));
    }
    roles::record_path(w.characters[at(id)]);
    contracts::sign(w, ContractKind::Service, w.planets[at(planet)].governor, id, f.pay, c.time.payment_days * kDay);
    ++w.ledger.hires;
    chars::sign_on(w, id, planet, f.bonus, observer);
    chars::wake(w, id, w.now);
    if (observer) observer->log(w.now, "commander.hired", id, "by " + std::to_string(planet));
}

// What a planet has to spend this week, and what defending it is worth to it (SYS-5).
struct Purse {
    double income = 0, scale = 0, gov_risk = 0, costs = 0, bills = 0;
    double flow = 0, guards = 0, above = 0;
    double guard = 0;      // what defence is worth, against peace and an empty chest
    bool pressed = false;  // under threat: defence comes before the reserve
};

Purse purse(const World& w, Id planet) {
    const Planet& p = w.planets[at(planet)];
    const bool vacant = roles::vacant(w, planet);
    const Id gov = p.governor;
    const Config& c = w.config;
    Purse m;
    // Net income: what's left after paying for goods (OPN-39, round 4). Credit is a
    // line on income; what the options are sized and valued on is the planet's means,
    // income plus its spare treasury drawn down (SYS-5, money round).
    m.income = std::max(0.0, p.net_avg) * static_cast<double>(c.time.payment_days);
    m.scale = means(w, planet);
    m.gov_risk = roles::governor_risk(w, planet);
    // Bills come before options (SYS-5): the governor's and steward's shares (FAC-21), the
    // stipends of commanders it has borrowed. Taxes are out of its income already (FAC-6), and
    // bounties and ceasefire tribute are the faction's to pay (FAC-23). Running costs are a
    // bill too.
    m.costs = economy::monthly_costs(c, p);
    m.bills = (vacant ? 0 : court::governors_pay(c, m.income)) + (p.steward != kNone ? court::stewards_pay(c, m.income) : 0);
    for (Id k : w.characters[at(gov)].contracts) {
        const Contract& ct = w.contracts[at(k)];
        if (ct.alive && ct.kind == ContractKind::Service && ct.employer == gov && ct.loan != kNone) m.bills += ct.pay;
    }
    // Spending in tiers against a reserve (SYS-5, reserve round). Defence under threat may
    // spend the treasury and less budget.keep_months of costs, more for the cautious and
    // less for the bold (ECO-19). Upkeep at peace and growth come out of income after bills and costs,
    // plus spare treasury drawn down over budget.drawdown_months, or less a shortfall
    // refilled over the same months. Growth also needs money above the reserve, and its
    // one-off payments (signing bonuses) come only from that.
    const double reserve = economy::treasury_reserve(c, p);
    const double stock = p.treasury - c.budget.keep_months * 2 * (1 - m.gov_risk) * m.costs - m.bills;
    const double gap = p.treasury - reserve;
    m.flow = m.income - m.costs - m.bills + (c.budget.drawdown_months > 0 ? gap / drawdown(w, planet) : 0);
    // What defence under threat may commit a month: what the treasury holds, or its income if
    // that's more, since nobody lends it the difference (ECO-19).
    m.guards = std::max(stock, m.income - m.costs - m.bills);
    m.above = p.treasury - reserve;
    const double threat = budget::danger(w, planet);
    // Money beyond a reserve makes defence worth more (MIL-5): deep treasuries drain into
    // fleets and guns.
    m.guard = threat * hoard(w, planet);
    // A planet that may revolt is under threat too (ECO-13).
    m.pressed = threat > 1 || (!p.pirate && civil::revolt_chance(c, p.order) > 0);
    return m;
}

// The player is in port for a moment and away for weeks: they answer when they're called, but keep nobody quiet by being there.
bool stays(const World& w, Id id) { return !is_player(w, id); }

}  // namespace

Terms terms(const World& w, Id planet, Id who) {
    const Config& c = w.config;
    const Planet& p = w.planets[at(planet)];
    const Character& ch = w.characters[at(who)];
    Terms t;
    if (p.pirate || p.governor == kNone || roles::vacant(w, planet)) return {.why = "There's nobody here to swear to"};
    const double power = ships::fleet(w, ch).combat;
    if (power < c.scout.min_combat) return {.why = "They want someone with a stronger ship"};
    const Purse m = purse(w, planet);
    t.pay = pay_at(w, planet, ch);
    t.bonus = c.hire.bonus_months > 0 ? chars::arms_price(w, who) : 0;
    if (t.bonus > m.above) t.bonus = 0;
    // Those it has are paid first, its governor's own fleet too (MIL-20).
    std::vector<Id> has = sworn(w, p.governor, false);
    std::erase_if(has, [&](Id id) { return armadas::away(w, id); });
    double spent = 0, held = defences::power(w, planet), there = 0;
    for (Id id : has) {
        const double own = ships::fleet(w, w.characters[at(id)]).combat;
        spent += w.contracts[at(contracts::held(w, id, ContractKind::Service))].pay;
        held += own;
        if (stays(w, id)) there += own;
    }
    if (p.governor_stipend > 0) {
        const double own = ships::fleet(w, w.characters[at(p.governor)]).combat;
        spent += p.governor_stipend, held += own, there += own;
        has.push_back(p.governor);
    }
    // And someone who asks is only promised what's in hand until they could leave for want of it (ECO-19).
    const double in_hand = static_cast<double>(c.hire.missed_months + 1) * t.pay;
    if ((!m.pressed && m.above <= 0) || spent + t.pay > (m.pressed ? m.guards : m.flow) || p.treasury < in_hand) {
        t.why = "They can't afford another commander";
        return t;
    }
    const double d = std::pow(c.budget.diminishing, 1 - m.gov_risk / 2);
    double value = m.guard * c.value.defence * m.scale * power / c.value.power_ref * rep_factor(w, ch) * std::pow(d, static_cast<double>(has.size()));
    if (const double fear = armadas::feared(w, planet); fear > 0) {
        const double stake = p.income_avg * static_cast<double>(c.time.payment_days) * c.value.invade_months / c.value.fear_months;
        value += std::max(0.0, stake) * (armies::odds(fear, held) - armies::odds(fear, held + power));
    }
    if (stays(w, who)) value += civil::guard_worth(w, planet, there, power);
    if (value < t.pay + (t.bonus > 0 ? t.bonus / c.hire.bonus_months : 0)) t.why = "They have all the commanders they need";
    return t;
}

std::vector<Recruit> recruits(const World& w, Id planet) {
    const Config& c = w.config;
    const Planet& p = w.planets[at(planet)];
    std::vector<Recruit> out;
    if (p.pirate || p.governor == kNone || roles::vacant(w, planet)) return out;
    const double above = purse(w, planet).above;
    yards::Prices prices(w);
    for (Id id : candidates(w, planet)) {
        bool too_dear = false;
        Offer o = offered(w, planet, id, false, prices, too_dear);
        if (too_dear) continue;
        if (o.bonus > 0 && o.bonus > above) {  // a bonus it can't pay isn't offered, and an unarmed one is no use without
            if (o.power > ships::fleet(w, w.characters[at(id)]).combat) continue;
            o.bonus = 0;
        }
        if (o.power < c.scout.min_combat || !would_take(w, id, o)) continue;
        // It has to have what they could leave for want of (ECO-19).
        const bool broke = p.treasury < o.bonus + static_cast<double>(c.hire.missed_months + 1) * o.pay;
        out.push_back({.who = id, .power = o.power, .pay = o.pay, .bonus = o.bonus, .why = broke ? "The treasury can't pay them" : nullptr});
    }
    return out;
}

bool hire(World& w, Id planet, Id who, Observer* observer) {
    for (const Recruit& r : recruits(w, planet)) {
        if (r.who != who) continue;
        if (r.why == nullptr) take_on(w, planet, who, {.power = r.power, .bonus = r.bonus, .pay = r.pay}, observer);
        return r.why == nullptr;
    }
    return false;
}

void weekly(World& w, Id planet, Observer* observer) {
    const Planet& p = w.planets[at(planet)];
    if (p.governor == kNone) return;
    const bool vacant = roles::vacant(w, planet);
    if (vacant && p.steward == kNone) return;  // nobody to run it until a successor comes (FAC-17)
    const Id gov = p.governor;
    const Character& g = w.characters[at(gov)];
    const Config& c = w.config;
    // Two deciders, one budget (SYS-5, FAC-16): each line falls off by its decider's risk.
    const Purse m = purse(w, planet);
    const double income = m.income, scale = m.scale, costs = m.costs, bills = m.bills, flow = m.flow, guards = m.guards, guard = m.guard;
    const double d_gov = std::pow(c.budget.diminishing, 1 - m.gov_risk / 2);
    const bool pressed = m.pressed;
    double above = m.above;
    double spent = 0;  // a month's recurring spending committed so far

    // Defence: the commanders it has first (no churn), then the best candidates. A pirate
    // planet keeps whoever joins it (PIR-4: renounced commanders are hired) and hires no
    // one else, so it only builds defences (PRD-21).
    // At the player's own planet they may keep the hiring to themselves, and with no steward there's nobody else to do it (CHR-24).
    const bool players = roles::players(w, planet), by_hand = players && (p.by_hand || p.steward == kNone);
    // The governor's own fleet is a commander unit, first of all (MIL-20). The player's is seldom there.
    const bool own = !vacant && !players && g.alive && !g.ships.empty() && !armadas::away(w, gov);
    // One away with an armada is on its leader's pay, and keeps its post (MIL-28).
    std::vector<Id> current = p.pirate ? std::vector<Id>{} : sworn(w, gov, false);
    std::erase_if(current, [&](Id id) { return armadas::away(w, id); });
    std::vector<Id> people;
    if (own) people.push_back(gov);
    for (Id id : current) people.push_back(id);
    const std::size_t n_kept = people.size();
    if (!p.pirate && !by_hand) {
        for (Id id : candidates(w, planet)) people.push_back(id);
    }
    std::vector<Offer> offers(people.size());
    std::vector<bool> drop(people.size(), false);
    yards::Prices prices(w);
    for (std::size_t i = 0; i < people.size(); ++i) {
        bool too_dear = false;
        offers[i] = offered(w, planet, people[i], i < n_kept, prices, too_dear);
        drop[i] = too_dear;
    }
    for (std::size_t i = people.size(); i-- > n_kept;) {
        if (!drop[i]) continue;
        people.erase(people.begin() + static_cast<std::ptrdiff_t>(i));
        offers.erase(offers.begin() + static_cast<std::ptrdiff_t>(i));
    }
    Option defence;
    defence.d = d_gov;
    for (std::size_t i = 0; i < people.size(); ++i) {
        // Reputation is worth what it costs (MIL-2): a unit's value takes the stipend's factor.
        const Character& ch = w.characters[at(people[i])];
        const Offer& o = offers[i];
        defence.units.push_back({o.pay + (o.bonus > 0 ? o.bonus / c.hire.bonus_months : 0),
                                 guard * c.value.defence * scale * o.power / c.value.power_ref * rep_factor(w, ch)});
    }

    // And for what it fears (MIL-6, MIL-28): each commander in order lowers the chance that the
    // strongest armada its enemies could send takes the planet, worth that much of the planet.
    if (!p.pirate && !vacant) {
        const double fear = armadas::feared(w, planet);
        const double stake = p.income_avg * static_cast<double>(c.time.payment_days) * c.value.invade_months / c.value.fear_months;
        double held = defences::power(w, planet);
        for (std::size_t i = 0; i < people.size() && fear > 0; ++i) {
            defence.units[i].flat = std::max(0.0, stake) * (armies::odds(fear, held) - armies::odds(fear, held + offers[i].power));
            held += offers[i].power;
        }
        // And for order (PRD-22): what each one's being there adds to it, and the revolt it helps stop.
        double there = 0;
        for (std::size_t i = 0; i < people.size(); ++i) {
            if (!stays(w, people[i])) continue;
            defence.units[i].flat += civil::guard_worth(w, planet, there, offers[i].power);
            there += offers[i].power;
        }
    }

    // Policing (PIR-15) *(proposed)*: units of value.security_unit a month, worth what the
    // order lost to contraband costs the planet (civil.contraband x C of its income, PRD-22) x sus.police_effect.
    Option policing;
    policing.d = d_gov;
    if (!p.pirate && p.contraband_avg > 0) {
        const double harm = scale * c.civil.contraband * p.contraband_avg * c.sus.police_effect;
        for (int k = 0; k < 16; ++k) policing.units.push_back({c.value.security_unit, harm});
    }

    // Fund the best value per cost first, tier by tier (SYS-5, reserve round): defence
    // under threat (tier 2), upkeep at peace (tier 3), then growth (tier 4). Upkeep is the
    // commanders it has; growth is new hires and policing.
    // A signing bonus is paid in full from money above the reserve, and costs
    // its share a month (MIL-23).
    std::vector<Option*> options{&defence, &policing};
    const int upkeep = pressed ? 2 : 3;
    auto tier = [&](const Option* o) {
        // At war or with an army coming, new commanders are defence too, and the reserve is
        // there for them (MIL-28).
        if (o == &defence) return o->next < n_kept || pressed ? upkeep : 4;
        return 4;
    };
    std::vector<bool> hired(people.size(), false);
    // Commanders serving their term are a bill (MIL-23): paid first, while it can.
    for (std::size_t i = 0; i < people.size(); ++i) {
        const double pay = offers[i].pay;
        if (!by_hand && (!offers[i].bound || spent + pay > guards)) continue;  // and the player's, until they go unpaid
        hired[i] = true;
        spent += pay;
        ++defence.funded;
    }
    for (int pass = 2; pass <= 4; ++pass) {
        if (pass == 4) {
            if (above <= 0) break;  // below the reserve, no growth
            defence.next = std::max(defence.next, n_kept);  // those it has, not kept, are let go
        }
        const double cap = pass == 2 ? guards : flow;
        for (;;) {
            while (defence.next < people.size() && hired[defence.next]) ++defence.next;
            // A bonus it can't pay isn't offered: an armed candidate is weighed without one,
            // an unarmed one is passed over.
            while (defence.next < people.size() && offers[defence.next].bonus > 0 && offers[defence.next].bonus > above) {
                Offer& f = offers[defence.next];
                if (f.power - ships::fleet(w, w.characters[at(people[defence.next])]).combat > 0) {
                    ++defence.next;  // unarmed: nothing to hire without it
                    continue;
                }
                defence.units[defence.next].cost -= f.bonus / c.hire.bonus_months;
                f.bonus = 0;
            }
            Option* best = nullptr;
            double best_ratio = 0, best_monthly = 0, best_once = 0;
            for (Option* o : options) {
                if (o->next >= o->units.size() || tier(o) != pass) continue;
                const Unit& u = o->units[o->next];
                const double value = u.value * std::pow(o->d, static_cast<double>(o->funded)) + u.flat;
                const double ratio = u.cost > 0 ? value / u.cost : 0;
                // What it commits a month, and what it pays out once.
                double monthly = u.cost, once = 0;
                if (o == &defence) monthly = offers[o->next].pay, once = offers[o->next].bonus;
                if (ratio < 1 || (monthly > 0 && spent + monthly > cap) || (once > 0 && once > above) || ratio <= best_ratio) continue;
                best_ratio = ratio, best = o, best_monthly = monthly, best_once = once;
            }
            if (!best) break;
            if (best == &defence) hired[best->next] = true;
            spent += best_monthly;
            above -= best_once;
            ++best->funded;
            ++best->next;
        }
    }

    // Commanders: keep the funded at what they're now worth, let the rest go, offer the
    // funded candidates their pay and bonus.
    w.planets[at(planet)].governor_stipend = 0;
    for (std::size_t i = 0; i < people.size(); ++i) {
        const Id id = people[i];
        const Character& ch = w.characters[at(id)];
        const bool funded = hired[i];
        if (own && i == 0) {
            if (funded) w.planets[at(planet)].governor_stipend = pay_at(w, planet, ch);  // a self-stipend (MIL-20)
            continue;
        }
        if (i < n_kept) {
            const Id k = contracts::held(w, id, ContractKind::Service);
            if (funded) {
                w.contracts[at(k)].pay = offers[i].pay;
            } else {
                contracts::end(w, k);
                ++w.ledger.fires;
                if (observer) observer->log(w.now, "commander.released", id, "by " + std::to_string(planet));
            }
            continue;
        }
        if (funded && would_take(w, id, offers[i])) take_on(w, planet, id, offers[i], observer);
    }

    if (!p.pirate && !vacant) keep_scout(w, planet, by_hand ? 0 : guards - spent, observer);

    w.planets[at(planet)].policing = static_cast<double>(policing.funded) * c.value.security_unit;
    // Projects (PRD-21): the governor picks one, and the steward puts in a share of what's left.
    if (!vacant) projects::choose(w, planet, observer);
    projects::fund(w, planet, income - costs - bills - spent);
}

namespace {

// Pays a person on contract what the treasury holds of their pay (ECO-19). True if in full.
bool pay_contract(World& w, Planet& p, Id k, bool combat, Observer* observer) {
    Contract& ct = w.contracts[at(k)];
    const Id who = ct.employee;
    const double paid = market::spend(p, ct.pay);
    p.month_military += paid;
    chars::earn_pay(w, who, paid, combat);
    w.ledger.stipends += paid;
    if (ct.pay - paid <= 1e-9) {
        ct.missed = 0;
        return true;
    }
    w.ledger.stipends_unpaid += ct.pay - paid;
    ++ct.missed;
    opinion::deed(w, who, p.governor, DeedKind::PayMissed, observer, 1 - paid / ct.pay);
    return false;
}

}  // namespace

void pay_stipends(World& w, Id planet, Observer* observer) {
    Planet& p = w.planets[at(planet)];
    const Id gov = p.governor;
    if (gov == kNone) return;
    std::vector<Id> due;
    for (Id id : sworn(w, gov)) {
        if (!armadas::away(w, id)) due.push_back(contracts::held(w, id, ContractKind::Service));  // else its leader pays it (MIL-28)
    }
    // Its sworn scout's (INF-9, sweep round).
    for (Id k : w.characters[at(gov)].contracts) {
        const Contract& ct = w.contracts[at(k)];
        if (ct.alive && ct.kind == ContractKind::Scout && ct.period > 0 && ct.employer == gov) due.push_back(k);
    }
    for (Id k : due) {
        if (pay_contract(w, p, k, true, observer)) continue;
        // Unpaid hire.missed_months running, it leaves, once it isn't lent or on campaign (MIL-2).
        const Contract& ct = w.contracts[at(k)];
        const Id who = ct.employee;
        if (ct.missed < w.config.hire.missed_months || ct.loan != kNone || w.characters[at(who)].army != kNone) continue;
        contracts::end(w, k);
        ++w.ledger.unpaid_left;
        chars::wake(w, who, w.now);
        if (observer) observer->log(w.now, "commander.unpaid", who, "by " + std::to_string(planet));
    }
    // The governor's own fleet, when the budget funded it (MIL-20).
    if (p.governor_stipend > 0 && w.characters[at(gov)].alive && !armadas::away(w, gov)) {
        const double paid = market::spend(p, p.governor_stipend);
        p.month_military += paid;
        chars::earn(w.characters[at(gov)], paid, true);
        w.ledger.stipends += paid;
    }
    // The steward's contract carries its share of the month's net income as its pay (FAC-16, FAC-21).
    if (p.steward != kNone) {
        const Id k = contracts::held(w, p.steward, ContractKind::Steward);
        if (k != kNone) {
            const double paid = market::spend(p, w.contracts[at(k)].pay);
            chars::earn(w.characters[at(p.steward)], paid, false);
            w.ledger.steward_pay += paid;
        }
    }
}

void pay_governor(World& w, Id planet) {
    Planet& p = w.planets[at(planet)];
    const Id gov = p.governor;
    const double income = court::monthly_net(w, planet);
    if (gov == kNone || roles::vacant(w, planet) || !w.characters[at(gov)].alive || income <= 0) return;
    const double paid = market::spend(p, court::governors_pay(w.config, income));
    chars::earn_pay(w, gov, paid, false);
    w.ledger.governor_pay += paid;
}

}  // namespace lattice::budget
