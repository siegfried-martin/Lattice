#pragma once

#include "lattice/world.hpp"

// The governor's budget (SYS-5, ECO-8) and commander hiring (SYS-9, MIL-2, MIL-6).
namespace lattice::budget {

// One weekly decision for the governor of a planet (proposed):
//  - available = treasury, less budget.keep_months of costs, x 2 (1 - risk tolerance) (ECO-19);
//  - options are units with a monthly cost and a believed monthly value: commanders
//    (kept or hired), static defence, policing and a campaign;
//  - units are funded best value per cost first, each further unit of one option worth
//    d times the last, d = budget.diminishing ^ (1 - risk / 2), while value covers cost
//    and money lasts.
// Commanders not funded are let go; funded candidates get an offer.
void weekly(World& world, Id planet, Observer* observer);

// What defence is worth at a planet against peace (MIL-5): 1, + value.war_mult at war, +
// value.border_mult with an enemy planet within dip.border_days or an enemy army seen
// coming, all as its governor believes (DIP-5).
double threat(const World& world, Id planet);

// The same with the pirates about: + value.pirate_mult x its sector's believed risk, up to
// hunt.risk_max, where that's at least hunt.fleet_risk (PIR-23).
double danger(const World& world, Id planet);

// Defence values' multiplier for money beyond the reserve (MIL-5, SYS-5): 1 +
// budget.hoard x clamp(treasury months / budget.reserve_months - 1, 0, budget.hoard_cap).
double hoard(const World& world, Id planet);
// What a planet's budget can spend a month (SYS-5): net income plus spare treasury, beyond
// budget.reserve_months of costs, over budget.drawdown_months (money round).
double means(const World& world, Id planet);

// The stipend a commander asks, per month (MIL-2): hire.stipend_per_power x combat power x
// the reputation factor, 1 + hire.rep_mult x rep / (rep + hire.rep_half).
double stipend(const World& world, const Character& c);
double rep_factor(const World& world, const Character& c);

// What a planet's governor would offer a character who asks to be taken on, by the same rules as anyone it hires itself (SYS-9,
// MIL-23): a month's stipend and a signing bonus, or why not.
struct Terms {
    double pay = 0, bonus = 0;
    const char* why = nullptr;
};
Terms terms(const World& world, Id planet, Id who);

// Those who'd serve a planet's governor if they were asked now (SYS-9), the best commander first, on the terms the budget
// would offer; and taking one on. This is how the player hires at a planet of theirs (CHR-24).
struct Recruit {
    Id who = kNone;
    double power = 0, pay = 0, bonus = 0;  // power: with the ship the bonus buys, if it has none
    const char* why = nullptr;             // why the planet can't have it; nullptr if it can
};
std::vector<Recruit> recruits(const World& world, Id planet);
bool hire(World& world, Id planet, Id who, Observer* observer);

// Monthly, at the governor's payment: its sworn commanders, scout, own fleet and steward,
// in that order, while the treasury lasts (ECO-19). One unpaid hire.missed_months running leaves.
void pay_stipends(World& world, Id planet, Observer* observer);
// The governor's own share of the month's net income, the last bill (FAC-21).
void pay_governor(World& world, Id planet);

}  // namespace lattice::budget
