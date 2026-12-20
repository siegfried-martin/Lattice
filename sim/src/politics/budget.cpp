#include "politics/budget.hpp"

#include <algorithm>
#include <cmath>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/ships.hpp"
#include "economy/economy.hpp"
#include "politics/fealty.hpp"
#include "info/facts.hpp"
#include "politics/court.hpp"
#include "politics/opinion.hpp"
#include "politics/roles.hpp"
#include "war/armies.hpp"
#include "war/diplomacy.hpp"
#include "war/prizes.hpp"
#include "war/raids.hpp"

namespace lattice::budget {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

struct Unit {
    double cost = 0, value = 0;
    double flat = 0;  // worth that isn't diminished per unit (MIL-22's war)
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

namespace {

bool at_war(const World& w, Id planet) { return !raids::believed_enemies(w, planet).empty(); }

// What a planet keeps before it spends savings (SYS-5, wealth round): at peace its savings
// target, at war only its reserve.
double kept(const World& w, Id planet) {
    const Planet& p = w.planets[at(planet)];
    return at_war(w, planet) ? economy::treasury_reserve(w.config, p) : economy::savings_target(w.config, p);
}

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
    return 1 + c.budget.hoard * std::clamp(p.treasury / kept(w, planet) - 1, 0.0, c.budget.hoard_cap);
}

double means(const World& w, Id planet) {
    const Config& c = w.config;
    const Planet& p = w.planets[at(planet)];
    const double income = std::max(0.0, p.net_avg) * static_cast<double>(c.time.payment_days);
    if (c.budget.drawdown_months <= 0) return income;
    const double spare = p.treasury - kept(w, planet);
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
void keep_scout(World& w, Id planet, double room, double pressure, Observer* observer) {
    const Config& c = w.config;
    const Planet& p = w.planets[at(planet)];
    const Id gov = p.governor;
    const bool war = !raids::believed_enemies(w, planet).empty();
    const Time term = static_cast<Time>(c.scout.term_months * static_cast<double>(c.time.payment_days * kDay));
    for (Id k : std::vector<Id>(w.characters[at(gov)].contracts)) {
        Contract& ct = w.contracts[at(k)];
        if (!ct.alive || ct.kind != ContractKind::Scout || ct.period <= 0 || ct.employer != gov) continue;
        if (w.now - ct.start < term) return;  // serving its term
        if (war && p.treasury >= 0) {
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
        if (pay * pressure > room || pay + sweeps <= ch.earned_cargo + ch.earned_combat) continue;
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

}  // namespace

void weekly(World& w, Id planet, Observer* observer) {
    const Planet& p = w.planets[at(planet)];
    if (p.governor == kNone) return;
    const bool vacant = roles::vacant(w, planet);
    if (vacant && p.steward == kNone) return;  // nobody to run it until a successor comes (FAC-17)
    const Id gov = p.governor;
    const Character& g = w.characters[at(gov)];
    const Config& c = w.config;
    // Net income: what's left after paying for goods (OPN-39, round 4). Credit is a
    // line on income; what the options are sized and valued on is the planet's means,
    // income plus its spare treasury drawn down (SYS-5, money round).
    const double income = std::max(0.0, p.net_avg) * static_cast<double>(c.time.payment_days);
    const double scale = means(w, planet);
    // Two deciders, one budget (SYS-5, FAC-16): each line falls off by its decider's risk.
    const double gov_risk = roles::governor_risk(w, planet);
    const double d_gov = std::pow(c.budget.diminishing, 1 - gov_risk / 2);
    const double d_stew = std::pow(c.budget.diminishing, 1 - roles::steward_risk(w, planet) / 2);
    // Bills come before options (SYS-5): the governor's and steward's shares (FAC-21), the
    // stipends of commanders it has borrowed and ceasefire tribute (taxes are out of its
    // income already, FAC-6),
    // and at a root the larger of the bounties it owes and last month's bounty bill
    // (MIL-18). Running costs are a bill too.
    const double costs = economy::monthly_costs(c, p);
    double bills = (vacant ? 0 : c.share.governor * income) + (p.steward != kNone ? c.share.steward * income : 0);
    for (Id k : g.contracts) {
        const Contract& ct = w.contracts[at(k)];
        if (ct.alive && ct.kind == ContractKind::Service && ct.employer == gov && ct.loan != kNone) bills += ct.pay;
    }
    if (p.liege == kNone) bills += std::max(prizes::owed(w, planet), p.bounty_bill);
    for (const Relation& r : w.relations) {
        if (r.state == DipState::Ceasefire && r.payer == planet) bills += r.amount;
    }
    // Spending in tiers against a reserve (SYS-5, reserve round). Defence under threat may
    // spend the treasury and the credit line, less budget.keep_months of costs: it's cut
    // only in debt. Upkeep at peace and growth come out of income after bills and costs,
    // plus spare treasury drawn down over budget.drawdown_months, or less a shortfall
    // refilled over the same months. Growth also needs money above the reserve, and its
    // one-off payments (signing bonuses, campaigns, patronage) come only from that.
    // At peace growth waits on its savings target; at war, savings are spent (wealth round).
    // Saving holds back growth only: upkeep refills a shortfall below the reserve alone (tax
    // round), so a planet saving up still pays its guards.
    const bool war = at_war(w, planet);
    const double reserve = kept(w, planet), floor = economy::treasury_reserve(c, p);
    const double stock = p.treasury + c.budget.credit_risk * income * gov_risk - c.budget.keep_months * costs - bills;
    const double gap = p.treasury < floor ? p.treasury - floor : std::max(0.0, p.treasury - reserve);
    const double flow = income - costs - bills + (c.budget.drawdown_months > 0 ? gap / drawdown(w, planet) : 0);
    double above = p.treasury - reserve;
    double spent = 0;  // a month's recurring spending committed so far
    const double pressure = p.treasury < 0 ? 1 + c.budget.debt_pressure * static_cast<double>(p.deficit_days) / c.time.payment_days : 1;

    const double threat = budget::threat(w, planet);
    // Money beyond a reserve makes defence worth more (MIL-5): deep treasuries drain into
    // fleets and guns.
    const double guard = threat * hoard(w, planet);

    // Defence: the commanders it has first (no churn), then the best candidates. A pirate
    // planet keeps whoever joins it (PIR-4: renounced commanders are hired) and hires no
    // one else, so it budgets only static defence (proposed).
    // The governor's own fleet is a commander unit, first of all (MIL-20).
    const bool own = !vacant && g.alive && !g.ships.empty();
    const std::vector<Id> current = p.pirate ? std::vector<Id>{} : sworn(w, gov, false);
    std::vector<Id> people;
    if (own) people.push_back(gov);
    for (Id id : current) people.push_back(id);
    const std::size_t n_kept = people.size();
    if (!p.pirate) {
        for (Id id : candidates(w, planet)) people.push_back(id);
    }
    // A candidate is offered a signing bonus (MIL-23): a tier-1 gunship's price where it
    // is. An unarmed one is valued at the power that gunship gives it; an armed one at
    // its own. A unit costs its pay plus the bonus over hire.bonus_months. Those it keeps,
    // and the governor's own fleet, get none. The pay is the stipend for that power
    // (MIL-2), except to outbid (MIL-24): another governor's commander is offered its pay
    // x hire.lure_margin, if that's within hire.bid_max x the stipend, and one lured
    // keeps its higher pay, within the same cap.
    std::vector<Offer> offers(people.size());
    std::vector<bool> drop(people.size(), false);
    for (std::size_t i = 0; i < people.size(); ++i) {
        const Character& ch = w.characters[at(people[i])];
        Offer& o = offers[i];
        o.power = ships::fleet(w, ch).combat;
        if (i >= n_kept && c.hire.bonus_months > 0) {
            o.bonus = chars::gunship_price(w, people[i]);
            if (o.power < c.scout.min_combat) {
                const chars::NextShip n = chars::next_ship(w, people[i], ShipClass::Gunship);
                o.power += n.pick != kNone ? n.gain : 0;
            }
        }
        const double standard = pay_at(w, planet, ch, o.power);
        o.pay = standard;
        const Id k = own && i == 0 ? kNone : contracts::held(w, people[i], ContractKind::Service);
        if (k == kNone) continue;
        const double now = w.contracts[at(k)].pay;
        o.bound = i < n_kept && in_term(w, w.contracts[at(k)]);
        if (i < n_kept) {
            o.pay = std::max(standard, std::min(now, c.hire.bid_max * standard));
        } else {
            o.pay = std::max(standard, c.hire.lure_margin * now);
            drop[i] = o.pay > c.hire.bid_max * standard;  // more than it would ever offer
        }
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
        defence.units.push_back({o.pay * pressure + (o.bonus > 0 ? o.bonus / c.hire.bonus_months : 0),
                                 guard * c.value.defence * scale * o.power / c.value.power_ref * rep_factor(w, ch)});
    }

    // MIL-22: a commander is also worth the war it helps win. Against the target where the
    // power it could gather raises the chance of winning most (an enemy, a pirate planet, or
    // at peace a neighbour it would vote to fight), each commander in order adds the prize x
    // the rise in that chance, over value.offence_months, while its spare treasury holds
    // value.offence_months of their stipends: a war chest, so only a hoard hires for war.
    // The odds already level off, so this worth isn't diminished per unit as well.
    const double spare = above;
    const bool warming_up = w.now < c.gen.warmup_days * kDay;  // GEN-10: the world settles first
    std::vector<double> chest(people.size(), 0.0);
    if (c.value.offence_months > 0 && !p.pirate && !warming_up && !vacant && spare > 0) {
        double total = 0;
        for (const Offer& o : offers) total += o.power;
        const armies::Want want = armies::wanted(w, planet, total);
        double left = spare, attack = want.base;
        for (std::size_t i = 0; i < people.size() && want.target != kNone; ++i) {
            const Character& ch = w.characters[at(people[i])];
            const double power = offers[i].power;
            const double held = offers[i].pay * c.value.offence_months;
            if (held > left) break;
            left -= held;
            const double rise = armies::odds(attack + power, want.defence) - armies::odds(attack, want.defence);
            defence.units[i].flat = want.gain * rise / c.value.offence_months * rep_factor(w, ch);
            chest[i] = held;
            attack += power;
        }
    }

    // Static defence (MIL-5), bought in units of value.security_share of monthly income,
    // so a rich planet's spending is on the scale of its wealth. Each unit is worth
    // value.security_ratio times its cost, x threat x hoard: richer planets buy bigger
    // units, not more of them (round 3: with value growing as income squared, the richest
    // spent a third of their income on guns and fell into debt).
    Option security;
    security.d = d_gov;
    const double security_unit = c.value.security_share * scale;
    for (int k = 0; k < 64 && security_unit > 0; ++k) {
        security.units.push_back({security_unit * pressure, guard * c.value.security_ratio * security_unit});
    }

    // Policing (PIR-15) *(proposed)*: units of value.security_unit a month, worth what the
    // productivity lost to contraband costs the planet (pop.contraband_penalty x C of
    // its income) x sus.police_effect.
    Option policing;
    policing.d = d_gov;
    if (!p.pirate && p.contraband_avg > 0) {
        const double harm = scale * c.pop.contraband_penalty * p.contraband_avg * c.sus.police_effect;
        for (int k = 0; k < 16; ++k) policing.units.push_back({c.value.security_unit * pressure, harm});
    }

    // An invasion, at war or facing a pirate planet (SYS-13): one unit for the best target.
    // Pirates raid; they don't invade (PIR-8).
    Option invasion;
    invasion.d = d_gov;
    // A vacant seat commissions nothing (FAC-17).
    const armies::Plan plan = p.pirate || warming_up || vacant ? armies::Plan{} : armies::best_invasion(w, planet);
    // Its cost counts objective.budget_purse of the target's worth as the purse, by the
    // chance of paying it (MIL-2); the commission sets the purse itself from what the
    // treasury holds after the week's other spending.
    const double purse = c.objective.choose ? c.objective.budget_purse * plan.value : 0;
    if (plan.target != kNone) invasion.units.push_back({(plan.cost + purse) * pressure, plan.value});

    // Patronage to vassals in the red that were captured within relief.capture_months: each
    // unit a month of their operating costs, worth the tribute it keeps flowing, more for
    // vassals in favour (FAC-7). Patronage is for rebuilding; a poor vassal asks for tribute
    // relief instead (FAC-15).
    const std::vector<Id> vassals = fealty::vassals(w, planet);
    std::vector<Option> patronage(vassals.size());
    for (Option& o : patronage) o.d = d_stew;  // the steward's line
    for (std::size_t i = 0; i < vassals.size(); ++i) {
        const Planet& v = w.planets[at(vassals[i])];
        if (v.treasury >= 0 || v.captured_at == kNever) continue;
        if (static_cast<double>(w.now - v.captured_at) > c.relief.capture_months * static_cast<double>(c.time.payment_days * kDay)) continue;
        const double unit = economy::monthly_costs(c, v);
        const double favor = opinion::get(w, gov, v.governor);
        const double value = v.tribute_paid * c.value.patronage_months * std::max(0.0, 1 + c.fealty.w_favor * favor / 100);
        const auto units = static_cast<std::size_t>(std::ceil(-v.treasury / unit));
        for (std::size_t k = 0; k < units; ++k) patronage[i].units.push_back({unit * pressure, value});
    }

    // Fund the best value per cost first, tier by tier (SYS-5, reserve round): defence
    // under threat (tier 2), upkeep at peace (tier 3), then growth (tier 4). Upkeep is the
    // commanders it has and static defence; growth is new hires, policing, invasions and
    // patronage. A signing bonus is paid in full from money above the reserve, and costs
    // its share a month (MIL-23).
    std::vector<Option*> options{&defence, &security, &policing, &invasion};
    for (Option& o : patronage) options.push_back(&o);
    const int upkeep = threat > 1 ? 2 : 3;
    auto tier = [&](const Option* o) {
        if (o == &security) return upkeep;
        if (o == &defence) return o->next < n_kept ? upkeep : 4;
        if (o == &invasion && war) return 2;  // at war, a campaign is paid like defence (wealth round)
        return 4;
    };
    std::vector<bool> hired(people.size(), false);
    // Commanders serving their term are a bill (MIL-23): paid first, while it can.
    for (std::size_t i = 0; i < people.size(); ++i) {
        const double pay = offers[i].pay * pressure;
        if (!offers[i].bound || spent + pay > stock) continue;
        hired[i] = true;
        spent += pay;
        ++defence.funded;
    }
    for (int pass = 2; pass <= 4; ++pass) {
        if (pass == 4) {
            if (above <= 0) break;  // below the reserve, no growth
            defence.next = std::max(defence.next, n_kept);  // those it has, not kept, are let go
        }
        const double cap = pass == 2 ? stock : flow;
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
                if (o == &defence) monthly = offers[o->next].pay * pressure, once = offers[o->next].bonus;
                if (o != &defence && o != &security && o != &policing) monthly = 0, once = u.cost;  // invasion, patronage
                if (ratio < 1 || (monthly > 0 && spent + monthly > cap) || (once > 0 && once > (war && o == &invasion ? stock - spent : above)) || ratio <= best_ratio) continue;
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
    // funded candidates their pay and bonus. One accepts if the pay and the bonus spread
    // over hire.bonus_months beat what it makes now (SYS-9, MIL-23); another governor's
    // commander, if the pay beats its own by hire.lure_margin (MIL-24).
    w.planets[at(planet)].governor_stipend = 0;
    for (std::size_t i = 0; i < people.size(); ++i) {
        const Id id = people[i];
        Character& ch = w.characters[at(id)];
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
        if (!funded) continue;
        const Offer& f = offers[i];
        const Id serving = contracts::held(w, id, ContractKind::Service);
        if (serving != kNone) {
            if (f.pay < c.hire.lure_margin * w.contracts[at(serving)].pay) continue;  // it's better off where it is
            contracts::end(w, serving);
            ++w.ledger.lures;
            if (observer) observer->log(w.now, "commander.lured", id, "by " + std::to_string(planet));
        } else if (f.pay + (f.bonus > 0 ? f.bonus / c.hire.bonus_months : 0) <= ch.earned_cargo + ch.earned_combat) {
            continue;  // it makes more on its own
        }
        roles::record_path(ch);
        contracts::sign(w, ContractKind::Service, gov, id, f.pay, c.time.payment_days * kDay);
        ++w.ledger.hires;
        if (chest[i] > 0) ++w.ledger.war_hires;
        chars::sign_on(w, id, planet, f.bonus, observer);
        chars::wake(w, id, w.now);
        if (observer) observer->log(w.now, "commander.hired", id, "by " + std::to_string(planet));
    }

    if (!p.pirate && !vacant) keep_scout(w, planet, stock - spent, pressure, observer);

    w.planets[at(planet)].security = static_cast<double>(security.funded) * security_unit;
    w.planets[at(planet)].policing = static_cast<double>(policing.funded) * c.value.security_unit;
    if (invasion.funded > 0) armies::commission(w, planet, plan.target, false, observer, plan.node, plan.gain);

    // Patronage: paid now, a good deed once per grant.
    for (std::size_t i = 0; i < vassals.size(); ++i) {
        if (patronage[i].funded == 0) continue;
        Planet& v = w.planets[at(vassals[i])];
        const double amount = economy::monthly_costs(c, v) * static_cast<double>(patronage[i].funded);
        w.planets[at(planet)].treasury -= amount;
        w.planets[at(planet)].month_patronage += amount;
        v.treasury += amount;
        w.ledger.patronage += amount;
        opinion::deed(w, v.governor, gov, DeedKind::Patronage, observer);
    }
}

void pay_stipends(World& w, Id planet, Observer*) {
    Planet& p = w.planets[at(planet)];
    const Id gov = p.governor;
    if (gov == kNone) return;
    for (Id id : sworn(w, gov)) {
        const Contract& ct = w.contracts[at(contracts::held(w, id, ContractKind::Service))];
        p.treasury -= ct.pay;
        p.month_military += ct.pay;
        chars::earn(w.characters[at(id)], ct.pay, true);
        w.ledger.stipends += ct.pay;
    }
    // Its sworn scout's (INF-9, sweep round).
    for (Id k : std::vector<Id>(w.characters[at(gov)].contracts)) {
        const Contract& ct = w.contracts[at(k)];
        if (!ct.alive || ct.kind != ContractKind::Scout || ct.period <= 0 || ct.employer != gov) continue;
        p.treasury -= ct.pay;
        p.month_military += ct.pay;
        chars::earn(w.characters[at(ct.employee)], ct.pay, true);
        w.ledger.stipends += ct.pay;
    }
    // The governor's own fleet, when the budget funded it (MIL-20).
    if (p.governor_stipend > 0 && w.characters[at(gov)].alive) {
        p.treasury -= p.governor_stipend;
        p.month_military += p.governor_stipend;
        chars::earn(w.characters[at(gov)], p.governor_stipend, true);
        w.ledger.stipends += p.governor_stipend;
    }
    // The governor's and the steward's own shares of the month's net income (FAC-21). The
    // steward's contract carries its share as its pay (FAC-16).
    const double income = court::monthly_net(w, planet);
    if (!roles::vacant(w, planet) && w.characters[at(gov)].alive && income > 0) {
        const double share = w.config.share.governor * income;
        p.treasury -= share;
        chars::earn(w.characters[at(gov)], share, false);
        w.ledger.governor_pay += share;
    }
    if (p.steward != kNone) {
        const Id k = contracts::held(w, p.steward, ContractKind::Steward);
        if (k != kNone) {
            const double pay = w.contracts[at(k)].pay;
            p.treasury -= pay;
            chars::earn(w.characters[at(p.steward)], pay, false);
            w.ledger.steward_pay += pay;
        }
    }
}

}  // namespace lattice::budget
