#include <doctest.h>

#include <cmath>
#include <numeric>

#include "economy/economy.hpp"
#include "economy/events.hpp"
#include "lattice/happiness.hpp"
#include "lattice/market.hpp"
#include "helpers.hpp"
#include "info/facts.hpp"
#include "lattice/save.hpp"
#include "lattice/world.hpp"
#include "trade/osmosis.hpp"

using namespace lattice;

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// A world whose planet 0 is best at food, water and oxygen, at high, medium and low.
World lab() {
    World w = new_world(test::small(), 7);
    Planet& p = w.planets[0];
    p.makes = {kFood, kWater, kOxygen};
    p.tiers = {kHigh, kMedium, kLow};
    p.shift = {};
    p.festivals = 0;
    return w;
}

// Labour split evenly over life support.
void even_life_support(Planet& p) {
    p.labour = {};
    for (Good g : kLifeSupport) p.labour[g] = 1.0 / 3;
}

void fill_to(World& w, Planet& p, double fill) {
    for (int g = 0; g < kGoodCount; ++g) p.stock[at(g)] = fill * market::reserve(w.config, p, static_cast<Good>(g));
}

// Every credit anyone holds: treasuries, characters' wealth and the Authority's.
double total_money(const World& w) {
    double m = 0;
    for (const Planet& p : w.planets) m += p.treasury;
    for (const Character& c : w.characters) m += c.wealth;
    for (const Army& a : w.armies) m += a.alive ? a.purse : 0;  // held for a campaign (MIL-2)
    return m + w.authority.treasury;
}

}  // namespace

TEST_CASE("price comes from stock against the reserve (SYS-3, PRD-10)") {
    World w = lab();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    fill_to(w, p, 1);
    CHECK(market::price(c, p, kFood) == doctest::Approx(c.goods[kFood].base_price));
    CHECK(market::price(c, p, kWine) == doctest::Approx(c.goods[kWine].base_price));
    CHECK(market::ask(c, p, kFood) > market::price(c, p, kFood));
    CHECK(market::bid(c, p, kFood) < market::price(c, p, kFood));

    p.stock[kFood] *= 0.5;
    const double half = market::price(c, p, kFood);
    CHECK(half == doctest::Approx(10 * std::pow(2.0, 1.5)));
    p.stock[kFood] = 0;
    CHECK(market::price(c, p, kFood) == doctest::Approx(c.goods[kFood].base_price * c.price.max));
    p.stock[kFood] = 1e12;
    CHECK(market::price(c, p, kFood) == doctest::Approx(c.goods[kFood].base_price * c.price.min));

    // Life support is more sensitive than luxuries.
    p.stock[kFood] = 0.5 * market::reserve(c, p, kFood);
    p.stock[kWine] = 0.5 * market::reserve(c, p, kWine);
    CHECK(market::price(c, p, kFood) / c.goods[kFood].base_price > market::price(c, p, kWine) / c.goods[kWine].base_price);

    // Lawful markets hold no contraband (PIR-14).
    CHECK(market::reserve(c, p, kStims) == 0);
}

TEST_CASE("efficiency: the three drawn goods by tier, the floor for life support and parts, events on top (PRD-7, SYS-2, SYS-4)") {
    World w = lab();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    CHECK(market::efficiency(c, p, kFood) == c.prod.eff_high);
    CHECK(market::efficiency(c, p, kWater) == c.prod.eff_medium);
    CHECK(market::efficiency(c, p, kOxygen) == c.prod.eff_low);
    // Not drawn: parts at the floor, a luxury not at all, contraband not on a lawful planet.
    CHECK(market::efficiency(c, p, kParts) == c.prod.eff_floor);
    CHECK(market::efficiency(c, p, kWine) == 0);
    CHECK(market::efficiency(c, p, kStims) == 0);
    p.makes[2] = kWine;
    CHECK(market::efficiency(c, p, kWine) == c.prod.eff_low);
    CHECK(market::efficiency(c, p, kOxygen) == c.prod.eff_floor);
    // Events: a bumper multiplies, a drought cuts.
    p.shift[kFood] = -1;
    CHECK(market::efficiency(c, p, kFood) == doctest::Approx(c.prod.eff_high * c.event.bumper_mult));
    p.shift[kFood] = 1;
    CHECK(market::efficiency(c, p, kFood) == doctest::Approx(c.prod.eff_high * c.event.drought_mult));
    // A pirate planet makes contraband, and no luxuries (PIR-3).
    p.shift = {};
    p.pirate = true;
    CHECK(market::efficiency(c, p, kStims) == c.prod.eff_high);
    CHECK(market::efficiency(c, p, kWine) == 0);
    CHECK(market::efficiency(c, p, kFood) == c.prod.eff_high);
}

TEST_CASE("labour makes goods at its efficiency, and making them costs no money (PRD-7, SYS-2)") {
    World w = lab();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    fill_to(w, p, 1);
    p.labour = {};
    p.labour[kOxygen] = 1;  // all on oxygen, made at low
    p.treasury = -1e6;      // even in debt
    const double n = p.population, P = p.productivity;
    const double made0 = w.ledger.produced[kOxygen], sunk0 = w.ledger.money_sunk;
    economy::planet_day(w, 0);
    const double made = w.ledger.produced[kOxygen] - made0;
    CHECK(made == doctest::Approx(n * c.prod.labour_per_capita * c.goods[kOxygen].yield * c.prod.eff_low * P));
    CHECK(w.ledger.money_sunk == sunk0);
    CHECK(w.ledger.produced[kFood] == 0);
}

TEST_CASE("luxuries grow a fed population, less the waste of size; a starved one shrinks slowly (SYS-1, PRD-2)") {
    World w = lab();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    const double n = p.population;
    p.labour = {};

    SUBCASE("plenty of everything: grows, at most at the full rate") {
        fill_to(w, p, 2);
        economy::planet_day(w, 0);
        CHECK(p.population > n);
        CHECK(p.population <= n * (1 + p.growth_factor * c.pop.growth_rate) + 1e-9);
    }
    SUBCASE("fed but no luxuries: no growth") {
        fill_to(w, p, 2);
        for (Good g : kLuxuries) p.stock[g] = 0;
        economy::planet_day(w, 0);
        CHECK(p.population <= n);
        CHECK(p.population > n * (1 - c.pop.growth_rate));
    }
    SUBCASE("crowded: luxuries can't keep it growing, and it loses people") {
        p.population = 2 * c.pop.crowding;
        fill_to(w, p, 2);
        economy::planet_day(w, 0);
        CHECK(p.population < 2 * c.pop.crowding);
    }
    SUBCASE("no oxygen") {
        fill_to(w, p, 2);
        p.stock[kOxygen] = 0;
        economy::planet_day(w, 0);
        CHECK(p.population == doctest::Approx(n * (1 - c.pop.shrink_rate)));
    }
}

TEST_CASE("new money is the grant, a flat part and a part per head; eating costs nothing (ECO-1, ECO-2)") {
    World w = lab();
    w.config.econ.grant = 1000;
    Planet& p = w.planets[0];
    fill_to(w, p, 1);
    const double before = p.treasury, created = w.ledger.money_created;
    const double grant = 1000 + w.config.econ.grant_per_capita * p.population;
    CHECK(economy::grant(w.config, p) == doctest::Approx(grant));
    economy::planet_day(w, 0);
    CHECK(w.ledger.money_created - created == doctest::Approx(grant));
    CHECK(p.treasury - before == doctest::Approx(grant));  // making goods costs labour, not money (PRD-7)
    CHECK(w.ledger.consumed[kFood] > 0);
    // The per-head part grows with the population (money round).
    World big = lab();
    big.config.econ.grant = 1000;
    Planet& q = big.planets[0];
    q.population *= 4;
    fill_to(big, q, 1);
    const double big_created = big.ledger.money_created;
    economy::planet_day(big, 0);
    CHECK(big.ledger.money_created - big_created == doctest::Approx(1000 + 4 * (grant - 1000)));
}

TEST_CASE("a crowded planet wastes life support: its use per head grows with its size (PRD-2, money round)") {
    World w = lab();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    REQUIRE(c.pop.crowding > 0);
    const double n = p.population;
    CHECK(market::daily_use(c, p, kFood) == doctest::Approx(n * c.goods[kFood].consumption * (1 + std::pow(n / c.pop.crowding, 2))));
    const double small = market::daily_use(c, p, kFood) / n;
    p.population = 4 * n;
    CHECK(market::daily_use(c, p, kFood) / p.population > small);
    // The reserve holds days of that use, and what's lost is counted.
    CHECK(market::stock_target(c, p, kFood) == doctest::Approx(c.goods[kFood].reserve_days * market::daily_use(c, p, kFood)));
    fill_to(w, p, 1);
    const double waste = w.ledger.crowd_waste;
    economy::planet_day(w, 0);
    CHECK(w.ledger.crowd_waste - waste == doctest::Approx(3 * 4 * n * c.goods[kFood].consumption * std::pow(4 * n / c.pop.crowding, 2)).epsilon(0.01));
}

TEST_CASE("a short stock is a shortfall, however much money the planet has (ECO-2)") {
    World w = lab();
    Planet& p = w.planets[0];
    fill_to(w, p, 1);
    p.labour = {};
    p.treasury = 1e12;
    p.stock[kWater] = 0.5 * market::daily_use(w.config, p, kWater);
    const double n = p.population;
    economy::planet_day(w, 0);
    CHECK(p.shortfall == doctest::Approx(0.5));
    CHECK(p.population < n);
}

TEST_CASE("a planet won't sell life support to traders below the floor (ECO-2)") {
    World w = lab();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    fill_to(w, p, 1);
    const double r = market::reserve(c, p, kFood);
    const market::Fill f = market::buy(p, c, kFood, 10 * r, 1e15, 1e15);
    CHECK(p.stock[kFood] == doctest::Approx(c.price.sell_floor * r));
    CHECK(f.qty == doctest::Approx((1 - c.price.sell_floor) * r));
    // A luxury has no floor.
    const double rl = market::reserve(c, p, kWine);
    market::buy(p, c, kWine, 10 * rl, 1e15, 1e15);
    CHECK(p.stock[kWine] == doctest::Approx(0).epsilon(1e-6));
}

TEST_CASE("happiness settles toward a target set by luxuries and hunger (PRD-4, SYS-1)") {
    World w = lab();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    p.happiness = 0;
    SUBCASE("no luxuries: toward happy.base, a step of 1 / settle_days of the gap") {
        fill_to(w, p, 1);
        for (Good g : kLuxuries) p.stock[g] = 0;
        economy::planet_day(w, 0);
        CHECK(p.happiness == doctest::Approx(c.happy.base / c.happy.settle_days));
        for (int i = 0; i < 400; ++i) {
            fill_to(w, p, 1);
            for (Good g : kLuxuries) p.stock[g] = 0;
            economy::planet_day(w, 0);
        }
        CHECK(p.happiness == doctest::Approx(c.happy.base).epsilon(1e-3));  // settles; no drift to an end
    }
    SUBCASE("full luxury stocks: up") {
        fill_to(w, p, 1.5);
        economy::planet_day(w, 0);
        CHECK(p.happiness > 0);
    }
    SUBCASE("hunger pulls the target down") {
        fill_to(w, p, 1);
        for (Good g : kLuxuries) p.stock[g] = 0;
        p.stock[kFood] = 0;
        p.labour = {};
        economy::planet_day(w, 0);
        CHECK(p.happiness < c.happy.base / c.happy.settle_days - 1e-9);
    }
}

TEST_CASE("variety pays: the same luxury use spread over more luxuries is happier (PRD-4)") {
    auto settle = [](int kinds) {
        World w = lab();
        Planet& p = w.planets[0];
        for (int i = 0; i < 300; ++i) {
            fill_to(w, p, 1);
            for (Good g : kLuxuries) p.stock[g] = 0;
            // The same total stock, against reserve, over `kinds` luxuries.
            for (int k = 0; k < kinds; ++k) p.stock[kLuxuries[at(k)]] = 1.5 * market::reserve(w.config, p, kLuxuries[at(k)]) * 2 / kinds;
            even_life_support(p);
            economy::planet_day(w, 0);
        }
        return p.happiness;
    };
    CHECK(settle(2) > settle(1));
}

TEST_CASE("with pop.lux_good_max, one luxury can't carry growth alone: variety pays (PRD-2, wealth round)") {
    auto grown = [](int kinds, double most) {
        World w = lab();
        w.config.pop.lux_good_max = most;
        w.config.pop.full_lux = 3;
        Planet& p = w.planets[0];
        p.labour = {};
        fill_to(w, p, 2);
        for (Good g : kLuxuries) p.stock[g] = 0;
        // The same total stock, against reserve, over `kinds` luxuries.
        for (int k = 0; k < kinds; ++k) p.stock[kLuxuries[at(k)]] = 1.5 * market::reserve(w.config, p, kLuxuries[at(k)]) / kinds;
        const double n = p.population;
        economy::planet_day(w, 0);
        return p.population - n;
    };
    CHECK(grown(3, 0) == doctest::Approx(grown(1, 0)).epsilon(0.01));  // no cap: variety doesn't matter
    CHECK(grown(3, 0.5) > 1.5 * grown(1, 0.5));
}

TEST_CASE("a planet eating many kinds of luxury grows faster, one eating few slower, and wants more (PRD-2, PRD-10, wealth round)") {
    auto day = [](double variety) {
        World w = lab();
        Planet& p = w.planets[0];
        p.labour = {};
        fill_to(w, p, 2);
        p.variety = variety;
        const double reserve = market::reserve(w.config, p, kWine);
        const double n = p.population;
        economy::planet_day(w, 0);
        return std::pair{p.population - n, reserve};
    };
    const auto [few, few_reserve] = day(2);
    const auto [usual, usual_reserve] = day(6.5);
    const auto [many, many_reserve] = day(8);
    CHECK(few < usual);
    CHECK(usual < many);
    CHECK(few_reserve > usual_reserve);       // the kinds it lacks are worth more to it
    CHECK(many_reserve == doctest::Approx(usual_reserve).epsilon(0.05));
}

TEST_CASE("a contented population uses fewer luxuries (PRD-4)") {
    auto used = [](double h) {
        World w = lab();
        Planet& p = w.planets[0];
        fill_to(w, p, 1);
        p.happiness = h;
        const double before = w.ledger.consumed[kWine];
        economy::planet_day(w, 0);
        return w.ledger.consumed[kWine] - before;
    };
    CHECK(used(0.5) < used(0));
}

TEST_CASE("productivity: 1 at neutral, diminishing toward a ceiling and a floor (PRD-5)") {
    const Config c;
    CHECK(happiness::productivity(c, 0) == 1);
    CHECK(happiness::productivity(c, 0.2) > 1);
    CHECK(happiness::productivity(c, 5) <= 1 + c.happy.p_up);
    CHECK(happiness::productivity(c, -5) >= 1 - c.happy.p_down);
    // Diminishing: the first step from neutral counts most.
    CHECK(happiness::productivity(c, 0.2) - 1 > happiness::productivity(c, 0.4) - happiness::productivity(c, 0.2));
    CHECK(1 - happiness::productivity(c, -0.2) > happiness::productivity(c, -0.2) - happiness::productivity(c, -0.4));
    // Unhappiness cuts growth; happiness doesn't raise it to start.
    CHECK(happiness::growth(c, -0.3) < 1);
    CHECK(happiness::growth(c, 0.3) == 1);
}

TEST_CASE("an unhappy planet stocks more luxuries, so it bids more (PRD-10, SYS-3)") {
    World w = lab();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    fill_to(w, p, 1);
    p.happiness = 0;
    const double reserve = market::reserve(c, p, kWine), bid = market::bid(c, p, kWine);
    p.happiness = -0.5;
    CHECK(market::reserve(c, p, kWine) > reserve);
    CHECK(market::bid(c, p, kWine) > bid);
    CHECK(market::stock_target(c, p, kFood) == doctest::Approx(c.goods[kFood].reserve_days * market::daily_use(c, p, kFood)));
}

TEST_CASE("a maker asks at least what it believes its good is worth elsewhere, and holds less of it (PRD-10, wealth round)") {
    World w = lab();
    Config& c = w.config;
    Planet& p = w.planets[0];
    p.makes = {kFood, kWater, kWine};
    p.tiers = {kLow, kMedium, kHigh};
    fill_to(w, p, 4);  // a glut: wine is cheap here
    const double glut = market::price(c, p, kWine);
    PriceFact seen;
    seen.planet = 1;
    seen.price[kWine] = 10 * glut;
    info::planet_facts(w, 0).prices.push_back(seen);
    c.price.export_share = 0;
    c.price.maker_reserve = 0;
    economy::planet_labour(w, 0);
    CHECK(p.export_worth[kWine] == 0);  // off
    const double wine_labour = p.labour[kWine];
    c.price.export_share = 0.5;
    economy::planet_labour(w, 0);
    CHECK(p.export_worth[kWine] == doctest::Approx(5 * glut));
    CHECK(p.export_worth[kOxygen] == 0);  // not one of its three
    CHECK(market::price(c, p, kWine) == doctest::Approx(5 * glut));
    CHECK(market::ask(c, p, kWine) > 5 * glut);
    economy::planet_labour(w, 0);
    CHECK(p.labour[kWine] > wine_labour);  // worth more, so more make it
    // It holds less of what it makes well, by the tier, and as much of the rest.
    c.price.maker_reserve = 0.5;
    CHECK(market::reserve(c, p, kWine) == doctest::Approx(0.5 * market::stock_target(c, p, kWine)));
    CHECK(market::reserve(c, p, kWater) > 0.5 * market::stock_target(c, p, kWater));
    CHECK(market::reserve(c, p, kWater) < market::stock_target(c, p, kWater));
    CHECK(market::reserve(c, p, kSpice) == doctest::Approx(market::stock_target(c, p, kSpice)));
}

TEST_CASE("labour moves toward what pays, idles where nothing does, and stays a valid split (SYS-2, PRD-9)") {
    World w = lab();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    fill_to(w, p, 1);
    economy::settle_labour(w, 0);
    const auto settled = p.labour;
    double sum = 0;
    for (double l : p.labour) {
        CHECK(l >= 0);
        sum += l;
    }
    CHECK(sum <= 1 + 1e-9);
    // At base prices food, made at high, draws the most; a luxury it can't make, none.
    CHECK(p.labour[kFood] > p.labour[kWater]);
    CHECK(p.labour[kWater] > p.labour[kOxygen]);
    CHECK(p.labour[kWine] == 0);
    // Oxygen scarce, so dear: labour moves toward it, a share of the gap at a time.
    p.stock[kOxygen] = 0.2 * market::reserve(c, p, kOxygen);
    economy::planet_labour(w, 0);
    CHECK(p.labour[kOxygen] > settled[kOxygen]);
    for (int i = 0; i < 100; ++i) economy::planet_labour(w, 0);
    sum = 0;
    for (double l : p.labour) {
        CHECK(l >= 0);
        sum += l;
    }
    CHECK(sum <= 1 + 1e-9);
    // A glut far past the price floor: labour leaves, though the price can fall no further.
    fill_to(w, p, 1);
    p.stock[kFood] = 100 * market::reserve(c, p, kFood);
    for (int i = 0; i < 100; ++i) economy::planet_labour(w, 0);
    CHECK(p.labour[kFood] < 0.01);
    // Every good glutted: most labour idles.
    fill_to(w, p, 100);
    for (int i = 0; i < 100; ++i) economy::planet_labour(w, 0);
    sum = 0;
    for (double l : p.labour) sum += l;
    CHECK(sum < 0.1);
}

TEST_CASE("a life-support good running out gets the labour to make its use at once (PRD-2, PRD-9)") {
    World w = lab();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    fill_to(w, p, 1);
    p.labour = {};
    p.labour[kFood] = 1;  // all on food
    p.stock[kOxygen] = 0;
    economy::planet_labour(w, 0);
    CHECK(p.labour[kOxygen] * market::full_output(c, p, kOxygen) >= market::daily_use(c, p, kOxygen) * (1 - 1e-9));
    double sum = 0;
    for (double l : p.labour) sum += l;
    CHECK(sum <= 1 + 1e-9);
    CHECK(p.labour[kFood] > 0.5);  // taken from the idle first
    // Asked for more than all its labour: the short goods share it all.
    p.population = 1e9;
    for (Good g : kLifeSupport) p.stock[g] = 0;
    economy::planet_labour(w, 0);
    sum = 0;
    for (Good g : kLifeSupport) sum += p.labour[g];
    CHECK(sum == doctest::Approx(1));
}

TEST_CASE("imports come out of net income, not gross (SYS-5, OPN-39)") {
    World w = lab();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    fill_to(w, p, 1);
    p.income_avg = p.net_avg = 1000;
    const double month0 = p.income_month, grant = economy::grant(c, p);
    const market::Fill f = market::sell(p, c, kWine, 0.2 * market::reserve(c, p, kWine), 0);
    REQUIRE(f.money > 0);
    economy::planet_day(w, 0);
    const auto days = static_cast<double>(c.time.payment_days);
    CHECK(p.income_avg - p.net_avg == doctest::Approx(f.money / days));
    // The month's income, which tribute is paid on, is net too (SYS-11).
    CHECK(p.income_month - month0 == doctest::Approx(grant - f.money));
}

TEST_CASE("a planet in the red buys life support on credit but no luxuries (ECO-8, money round)") {
    World w = lab();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    fill_to(w, p, 0.5);
    p.income_avg = p.net_avg = 1000;
    p.treasury = 0;  // in the black, just: both sell
    CHECK(market::can_buy(c, p, kWine));
    CHECK(market::can_buy(c, p, kFood));
    p.treasury = -1;  // in the red, well inside the credit limit
    CHECK_FALSE(market::can_buy(c, p, kWine));
    CHECK(market::can_buy(c, p, kFood));
    CHECK(market::sell(p, c, kWine, 10, 0).qty == 0);
    CHECK(market::sell(p, c, kFood, 10, 0).qty == doctest::Approx(10));
    p.treasury = -c.econ.credit_limit * p.income_avg * static_cast<double>(c.time.payment_days) - 1;  // past it
    CHECK_FALSE(market::can_buy(c, p, kFood));
}

TEST_CASE("at the same price, labour favours what the planet makes best (PRD-9)") {
    World w = lab();
    Planet& p = w.planets[0];
    p.makes = {kFood, kWater, kWine};
    p.tiers = {kLow, kHigh, kMedium};
    fill_to(w, p, 1);  // every price at base
    w.config.goods[kWine].yield = 1;
    for (Good g : {kFood, kWater, kWine}) w.config.goods[g].base_price = 10;
    economy::settle_labour(w, 0);
    CHECK(p.labour[kWater] > p.labour[kWine]);
    CHECK(p.labour[kWine] > p.labour[kFood]);
    CHECK(p.labour[kFood] > p.labour[kOxygen]);  // low beats the floor
}

TEST_CASE("operating costs are paid monthly and sunk (ECO-4, ECO-5)") {
    World w = lab();
    Planet& p = w.planets[0];
    const double before = p.treasury;
    economy::planet_payment(w, 0);
    CHECK(before - p.treasury == doctest::Approx(w.config.econ.op_base + w.config.econ.op_per_capita * p.population));
    CHECK(w.ledger.money_sunk == doctest::Approx(before - p.treasury));
}

TEST_CASE("events shift efficiency and undo it when they end (SYS-4)") {
    World w = lab();
    w.config.event.drought_p = 1;  // every food producer, every day
    w.config.event.bumper_p = 0;
    w.config.event.festival_p = 1;
    w.config.event.region_drought_p = 0;
    events::roll(w, nullptr);
    Planet& p = w.planets[0];
    CHECK(p.shift[kFood] == 1);
    CHECK(p.festivals == 1);
    events::roll(w, nullptr);  // already covered: nothing stacks
    CHECK(p.shift[kFood] == 1);
    CHECK(p.festivals == 1);

    advance(w, (w.config.event.drought_days + 1) * kDay);
    // Rolls keep happening at p = 1, so check the bookkeeping instead: the shift equals
    // the number of alive droughts covering the planet.
    int alive = 0;
    for (const WorldEvent& e : w.world_events) {
        if (e.alive && e.kind == WorldEventKind::Drought && e.planets[0] == 0) ++alive;
    }
    CHECK(p.shift[kFood] == alive);
    CHECK(alive <= 1);

    // With no new rolls, everything ends and every shift returns to 0.
    w.config.event.drought_p = 0;
    w.config.event.festival_p = 0;
    advance(w, 40 * kDay);
    for (const Planet& q : w.planets) {
        for (auto s : q.shift) CHECK(s == 0);
        CHECK(q.festivals == 0);
    }
}

TEST_CASE("osmosis moves goods toward the emptier market and neither makes nor sinks money (SYS-6)") {
    World w = lab();
    const Config& c = w.config;
    Planet& a = w.planets[0];
    Planet& b = w.planets[1];
    fill_to(w, a, 2);
    fill_to(w, b, 0.3);
    w.derived.osmosis_pairs = {{0, 1, 1.0, std::exp(-1.0 / c.osmosis.falloff)}};

    const double goods_before = a.stock[kFood] + b.stock[kFood];
    const double money_before = a.treasury + b.treasury;
    const double b_food = b.stock[kFood];
    const double moved = osmosis::run(w);
    CHECK(moved > 0);
    CHECK(b.stock[kFood] > b_food);
    CHECK(a.stock[kFood] + b.stock[kFood] == doctest::Approx(goods_before));
    // The margin is split between the two (money round): what b paid, a received.
    CHECK(a.treasury + b.treasury == doctest::Approx(money_before));
    CHECK(w.ledger.osmosis_margin > 0);
    CHECK(w.ledger.money_sunk == 0);

    // It closes only part of the gap.
    CHECK(a.stock[kFood] / market::reserve(c, a, kFood) > b.stock[kFood] / market::reserve(c, b, kFood));

    // No flow where the sale wouldn't cover the purchase.
    fill_to(w, a, 1.02);
    fill_to(w, b, 1.0);
    CHECK(osmosis::run(w) == 0);
}

TEST_CASE("money and goods add up over a year (CHK-7)") {
    World w = new_world(test::small(), 11);
    const double money0 = total_money(w), spawned0 = w.ledger.money_spawned, free0 = w.ledger.free_money;
    auto goods = [&](int g) {
        double stock = 0;
        for (const Planet& p : w.planets) stock += p.stock[at(g)];
        for (const Character& c : w.characters) stock += c.cargo_good == g ? c.cargo_qty : 0;  // cargo aboard
        return stock;
    };
    std::array<double, kGoodCount> stock0{};
    for (int g = 0; g < kGoodCount; ++g) stock0[at(g)] = goods(g);
    advance(w, 365 * kDay);
    // Free money (MSN-5: insurance payouts, passenger fares) is new money too.
    const double expected =
        w.ledger.money_created + (w.ledger.money_spawned - spawned0) + (w.ledger.free_money - free0) - w.ledger.money_sunk;
    CHECK(total_money(w) - money0 == doctest::Approx(expected).epsilon(1e-9));
    for (int g = 0; g < kLawfulGoodCount; ++g) {
        const double stock = goods(g);
        const auto& l = w.ledger;
        // Rounding is relative to the goods that flowed, not to the (often small) net change.
        const double residual = (stock - stock0[at(g)]) - (l.produced[at(g)] - l.consumed[at(g)] - l.destroyed[at(g)]);
        CHECK(std::abs(residual) <= 1e-9 * std::max(1.0, l.produced[at(g)] + l.consumed[at(g)]));
    }
    CHECK(w.ledger.osmosis_volume > 0);
}

TEST_CASE("500 days, wars included, stay finite and in range") {
    World w = new_world(test::small(), 12);
    advance(w, 500 * kDay);
    const Config& c = w.config;
    for (const Planet& p : w.planets) {
        CHECK(std::isfinite(p.population));
        CHECK(p.population > 0);
        CHECK(std::isfinite(p.happiness));
        CHECK(p.productivity <= 1 + c.happy.p_up + 1e-12);
        CHECK(std::isfinite(p.treasury));
        double labour = 0;
        for (double l : p.labour) {
            CHECK(l >= 0);
            labour += l;
        }
        CHECK(labour <= 1 + 1e-9);
        for (int g = 0; g < kLawfulGoodCount; ++g) {
            CHECK(p.stock[at(g)] >= -1e-9);
            const double ratio = market::price(c, p, static_cast<Good>(g)) / c.goods[at(g)].base_price;
            CHECK(ratio >= c.price.min - 1e-12);
            CHECK(ratio <= c.price.max * c.price.wealth_max + 1e-12);  // a rich planet pays more (PRD-10)
        }
    }
}

TEST_CASE("a loaded world rebuilds its derived tables") {
    World w = new_world(test::small(), 13);
    advance(w, 50 * kDay);
    World loaded = load_world(save_world(w));
    CHECK(loaded.derived.travel_days == w.derived.travel_days);
    CHECK(loaded.derived.osmosis_pairs.size() == w.derived.osmosis_pairs.size());
    advance(w, 100 * kDay);
    advance(loaded, 100 * kDay);
    CHECK(state_hash(w) == state_hash(loaded));
}

TEST_CASE("a rich planet pays more: spare money raises every price it posts (PRD-10)") {
    World w = lab();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    fill_to(w, p, 1);
    const double cost = economy::monthly_costs(c, p);
    p.treasury = c.budget.reserve_months * cost;  // what it keeps back: no change
    const double plain = market::price(c, p, kFood);
    CHECK(market::wealth(c, p) == 1);
    p.treasury = -5 * cost;  // a broke planet isn't discounted; its credit limits it
    CHECK(market::price(c, p, kFood) == doctest::Approx(plain));
    p.treasury = std::exp(1.0) * c.budget.reserve_months * cost;  // one e-fold over
    CHECK(market::wealth(c, p) == doctest::Approx(1 + c.price.wealth));
    CHECK(market::bid(c, p, kWine) / market::ask(c, p, kWine) == doctest::Approx((1 - c.price.spread / 2) / (1 + c.price.spread / 2)));
    p.treasury = 1e15;
    CHECK(market::wealth(c, p) == doctest::Approx(c.price.wealth_max));
    CHECK(market::price(c, p, kFood) == doctest::Approx(plain * c.price.wealth_max));
}
