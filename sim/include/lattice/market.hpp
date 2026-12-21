#pragma once

#include <algorithm>
#include <cmath>
#include <vector>

#include "lattice/world.hpp"

// Markets and prices (SYS-3, PRD-10). Every planet is a state trader (ECO-2): traders
// buy from and sell to its stock, and the money goes through its treasury.
namespace lattice::market {

// x^k. Most goods' price exponent is 1, where this is x exactly, without the cost.
inline double power(double x, double k) { return k == 1 ? x : std::pow(x, k); }

// The reserve target: good.reserve_days of the planet's own consumption. Luxuries use
// what citizens have to spend on them at base price (ECO-17).
// Lawful markets hold no contraband
// (PIR-14), so its reserve there is 0; pirate markets do. A planet that makes the good
// holds less, by up to price.maker_reserve at a high tier (PRD-10, wealth round).
double reserve(const Config& c, const Planet& p, Good g);
// The reserve before the maker's cut.
double stock_target(const Config& c, const Planet& p, Good g);

// base x clamp((reserve / stock)^k, price.min, price.max); a market with no reserve
// (no population) sits at price.min.
double price(const Config& c, const Planet& p, Good g);
inline double ask(const Config& c, const Planet& p, Good g) { return price(c, p, g) * (1 + c.price.spread / 2); }
inline double bid(const Config& c, const Planet& p, Good g) { return price(c, p, g) * (1 - c.price.spread / 2); }

// Money the treasury earns (the levy and transaction tax, ECO-18, ECO-3): its income
// counts too (the budget's averages, and the own income its taxes are settled on, FAC-6).
inline void receive(Planet& p, double money) {
    p.treasury += money;
    p.income_today += money;
    p.net_today += money;
    p.own_today += money;
}

// A treasury pays what it can of a bill and never goes below zero (ECO-19). Returns what
// it paid.
inline double spend(Planet& p, double bill) {
    const double paid = std::clamp(bill, 0.0, std::max(0.0, p.treasury));
    p.treasury -= paid;
    return paid;
}

// The market pays a trader out of its cash (ECO-17), as much as it has.
inline double pay(Planet& p, double money) {
    const double paid = std::clamp(money, 0.0, std::max(0.0, p.cash));
    p.cash -= paid;
    p.paid_today += paid;
    return paid;
}

// The cash a market keeps to trade with: econ.working_days of what it pays out.
inline double working_cash(const Config& c, const Planet& p) { return c.econ.working_days * p.turnover_avg; }

// What it would pay out for a good today (ECO-17): life support may take all its cash;
// inputs and parts leave econ.cash_inputs of its working cash, luxuries econ.cash_luxuries.
inline double cash_for(const Config& c, const Planet& p, Good g) {
    const GoodKind k = kind_of(g);
    const double keep = k == GoodKind::LifeSupport ? 0 : k == GoodKind::Luxury ? c.econ.cash_luxuries : c.econ.cash_inputs;
    return std::max(0.0, p.cash - keep * working_cash(c, p));
}

// What citizens would put up for luxuries on the dock that the till can't cover (ECO-17):
// their money beyond econ.buffer_days of spending. They collect the goods at the day's settling.
inline double spare_money(const Config& c, const Planet& p) { return std::max(0.0, p.citizens - c.econ.buffer_days * p.spend_avg); }

// The share off every price citizens pay: cash beyond working cash, given back over
// econ.spare_days (ECO-17).
inline double discount(const Config& c, const Planet& p) {
    const double spare = (p.cash - working_cash(c, p)) / c.econ.spare_days;
    return spare <= 0 ? 0 : std::min(c.econ.discount_max, spare / std::max(1.0, p.bought_avg));
}

// The most of a good a market takes from its own people (ECO-17): as much as brings its
// price to the floor. Beyond that nobody buys their output, so they don't make it. A luxury's
// or parts' reserve is only what home uses, so a maker of them may also hold stock to export,
// as raws and components do within theirs.
double glut(const Config& c, const Planet& p, Good g);

// What of a good's stock the planet will sell to traders: all of it, except life
// support, which it keeps down to price.sell_floor of its reserve so its own people can
// eat (ECO-2). Merchants and osmosis alike stop there.
// A life-support good's daily use: consumption per head, x (1 + (N / pop.crowding)^2),
// the waste of size (PRD-2, money round): small planets barely, big ones a lot.
double daily_use(const Config& c, const Planet& p, Good g);

// The contraband a population would buy a day (PRD-6, SYS-16): more the unhappier it is and
// the more used to it, up to pirate.demand_cap a head.
double contraband_want(const Config& c, const Planet& p);

double floor_stock(const Config& c, const Planet& p, Good g);
inline double sellable(const Config& c, const Planet& p, Good g) { return std::max(0.0, p.stock[g] - floor_stock(c, p, g)); }

// How well a planet makes a good, events included (PRD-7, SYS-2, SYS-4): its three
// specialities at prod.eff_high, _medium and _low; every other life-support good at
// prod.eff_floor; parts from scratch at prod.eff_floor through the whole chain (PRD-18);
// any other good not at all. A refiner's or manufacturer's goods of its tier are at
// prod.eff_floor plus its skill in them, whatever its three were (PRD-16). A pirate planet makes contraband at high and no luxuries
// (PIR-3); a lawful one no contraband. A bumper multiplies it by event.bumper_mult, a
// drought by event.drought_mult.
double efficiency(const Config& c, const Planet& p, Good g);

// The slot of its three a planet makes g in, or -1.
int slot_of(const Planet& p, Good g);

// Whether g is a luxury mined at deposits (PRD-19): made only where one is, in that slot.
inline bool mined(const Config& c, Good g) { return kind_of(g) == GoodKind::Luxury && c.goods[g].deposits > 0; }

// What g is made from in this world (PRD-13, PRD-19).
inline Recipe recipe(const Config& c, Good g) { return mined(c, g) ? deposit_recipe(g) : crafted_recipe(g); }

// The goods g is an input to, in order (PRD-13).
const std::vector<Good>& users_of(const Config& c, Good g);

// Whether g is a good of a refiner's or manufacturer's tier, made at its skill (PRD-16).
// A mined luxury isn't: only its deposits make it (PRD-19).
inline bool retooled(const Config& c, const Planet& p, Good g) {
    return p.role != Role::Extractor && role_makes(p.role, g) && !mined(c, g);
}

// Whether the planet makes g from inputs (PRD-13): one of its three or of its tier, or one it
// has learnt to (PRD-21), with a recipe.
inline bool from_inputs(const Config& c, const Planet& p, Good g) {
    return !recipe(c, g).empty() && (retooled(c, p, g) || slot_of(p, g) >= 0 || p.trained[g] > 0);
}

// How much g is one of the planet's own goods, 0 to 1: a retooled good by its skill
// against the most it can have, one of its three by its tier against high (PRD-10,
// PRD-16). Sizes what it holds for sale and how far it trusts its own supply.
double specialty(const Config& c, const Planet& p, Good g);

// A refiner's or manufacturer's skill from its three goods at world build (PRD-16): a
// good of its tier at its tier's efficiency, the rest of its tier at the floor.
void seed_skill(const Config& c, Planet& p);

// The labour a unit of g takes through its whole chain at high efficiency (SYS-2):
// 1 / yield, plus good.input of each input's.
double chain_labour(const Config& c, Good g);

// What the inputs for a unit of g cost at the planet's own prices; 0 unless it makes g
// from inputs.
double input_cost(const Config& c, const Planet& p, Good g);

// What its own stock says a unit is worth to the planet (PRD-9): its price without the
// floor, so a glut beyond it keeps telling labour to leave.
double worth(const Config& c, const Planet& p, Good g);

// What the planet makes in a day with all its labour on a good (SYS-2):
// N x prod.labour_per_capita x yield x efficiency x productivity.
double full_output(const Config& c, const Planet& p, Good g);

// A trade walks the price in at most this many chunks, however small the reserve
// against the quantity (supply-chain round).
inline constexpr double kMaxChunks = 200;

// What a trade moved: goods, and money paid (buying) or received (selling), tax
// included.
struct Fill {
    double qty = 0;
    double money = 0;
    bool short_of_cash = false;  // a sale the market hadn't the cash to finish (ECO-17)
};

// A trader buys from the planet's stock, in chunks of price.chunk x reserve so the
// price walks (SYS-3): at most max_qty, spending at most budget, never below the floor,
// and only while a chunk costs no more than max_unit per unit, tax included. The market takes
// the price and the treasury the tax. quote_buy works the same on a copy and changes nothing.
Fill buy(Planet& planet, const Config& c, Good g, double max_qty, double budget, double max_unit);
Fill quote_buy(Planet planet, const Config& c, Good g, double max_qty, double budget, double max_unit);

// A trader sells to the planet: up to qty, while a chunk brings at least min_unit per
// unit after tax and the market has cash for it (cash_for).
Fill sell(Planet& planet, const Config& c, Good g, double qty, double min_unit);

}  // namespace lattice::market
