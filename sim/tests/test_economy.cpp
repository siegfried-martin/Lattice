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

// A world whose planet 0 is best at food, water and oxygen, at high, medium and low: an
// extractor, so nothing retooled (PRD-16).
World lab() {
    World w = new_world(test::small(), 7);
    Planet& p = w.planets[0];
    p.role = Role::Extractor;
    p.makes = {kFood, kWater, kOxygen};
    p.tiers = {kHigh, kMedium, kLow};
    p.skill = {};
    p.shift = {};
    p.festivals = 0;
    p.population = 1000;  // whatever the map drew: well short of crowding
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
    m += w.ledger.in_transit;  // spy pay set aside, gifts on their way (court round)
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
    // Not drawn: parts from scratch, every step of the chain at the floor (PRD-18); a
    // luxury, a component or a raw not at all; contraband not on a lawful planet.
    CHECK(market::efficiency(c, p, kParts) == doctest::Approx(c.prod.eff_floor / (c.goods[kParts].yield * market::chain_labour(c, kParts))));
    CHECK(market::full_output(c, p, kParts) ==
          doctest::Approx(p.population * c.prod.labour_per_capita * c.prod.eff_floor / market::chain_labour(c, kParts) * p.productivity));
    CHECK(market::efficiency(c, p, kWine) == 0);
    CHECK(market::efficiency(c, p, kAlloys) == 0);
    CHECK(market::efficiency(c, p, kMetals) == 0);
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

TEST_CASE("a potent luxury grows a planet more, and the planet holds more of it (PRD-2, amber round)") {
    auto day = [](double potency) {
        World w = lab();
        w.config.goods[kAmber].potency = potency;
        w.config.pop.crowding = 0;  // so growth is the luxury term alone
        Planet& p = w.planets[0];
        p.labour = {};
        fill_to(w, p, 2);
        p.variety = w.config.pop.variety_ref;
        for (Good g : kLuxuries) p.stock[g] = 0;
        p.stock[kAmber] = 1e6;  // as much as it can eat
        const double reserve = market::reserve(w.config, p, kAmber);
        const double n = p.population;
        economy::planet_day(w, 0);
        return std::pair{p.population - n, reserve};
    };
    const auto [plain, plain_reserve] = day(1);
    const auto [potent, potent_reserve] = day(3);
    CHECK(plain > 0);
    CHECK(potent == doctest::Approx(3 * plain).epsilon(0.01));
    CHECK(potent_reserve == doctest::Approx(3 * plain_reserve));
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
    p.makes = {kFood, kWater, kOxygen};
    p.tiers = {kLow, kMedium, kHigh};
    fill_to(w, p, 4);  // a glut: oxygen is cheap here
    const double glut = market::price(c, p, kOxygen);
    PriceFact seen;
    seen.planet = 1;
    seen.price[kOxygen] = 10 * glut;
    info::planet_facts(w, 0).prices.push_back(seen);
    c.price.export_share = 0;
    c.price.maker_reserve = 0;
    economy::planet_labour(w, 0);
    CHECK(p.export_worth[kOxygen] == 0);  // off
    const double oxygen_labour = p.labour[kOxygen];
    c.price.export_share = 0.5;
    economy::planet_labour(w, 0);
    CHECK(p.export_worth[kOxygen] == doctest::Approx(5 * glut));
    CHECK(p.export_worth[kSpice] == 0);  // not one of its three
    CHECK(market::price(c, p, kOxygen) == doctest::Approx(5 * glut));
    CHECK(market::ask(c, p, kOxygen) > 5 * glut);
    economy::planet_labour(w, 0);
    CHECK(p.labour[kOxygen] > oxygen_labour);  // worth more, so more make it
    // It holds less of what it makes well, by the tier, and as much of the rest.
    c.price.maker_reserve = 0.5;
    CHECK(market::reserve(c, p, kOxygen) == doctest::Approx(0.5 * market::stock_target(c, p, kOxygen)));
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
    p.own_income = 0;
    const double today0 = p.own_today, grant = economy::grant(c, p);
    const market::Fill f = market::sell(p, c, kWine, 0.2 * market::reserve(c, p, kWine), 0);
    REQUIRE(f.money > 0);
    economy::planet_day(w, 0);
    const auto days = static_cast<double>(c.time.payment_days);
    CHECK(p.income_avg - p.net_avg == doctest::Approx(f.money / days));
    // Its own income, which taxes are paid on, is net too (SYS-11, FAC-6).
    CHECK(p.own_income == doctest::Approx(today0 + grant - f.money));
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
    p.makes = {kFood, kWater, kMetals};  // a raw: labour alone makes it, as life support
    p.tiers = {kLow, kHigh, kMedium};
    w.config.goods[kMetals].yield = 1;
    for (Good g : {kFood, kWater, kMetals}) w.config.goods[g].base_price = 10;
    fill_to(w, p, 1);  // every price at base (a raw's reserve follows its output)
    economy::settle_labour(w, 0);
    CHECK(p.labour[kWater] > p.labour[kMetals]);
    CHECK(p.labour[kMetals] > p.labour[kFood]);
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
        for (const auto& d : w.authority.depots) stock += d[at(g)];  // the Authority's, unsold (MSN-7)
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
        CAPTURE(g);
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
    const double reserve = economy::treasury_reserve(c, p);
    p.treasury = reserve;  // what it keeps back: no change
    const double plain = market::price(c, p, kFood);
    CHECK(market::wealth(c, p) == 1);
    p.treasury = -5 * cost;  // a broke planet isn't discounted; its credit limits it
    CHECK(market::price(c, p, kFood) == doctest::Approx(plain));
    p.treasury = std::exp(1.0) * reserve;  // one e-fold over
    CHECK(market::wealth(c, p) == doctest::Approx(1 + c.price.wealth));
    CHECK(market::bid(c, p, kWine) / market::ask(c, p, kWine) == doctest::Approx((1 - c.price.spread / 2) / (1 + c.price.spread / 2)));
    p.treasury = 1e15;
    CHECK(market::wealth(c, p) == doctest::Approx(c.price.wealth_max));
    CHECK(market::price(c, p, kFood) == doctest::Approx(plain * c.price.wealth_max));
}

// ---- The supply chain (supply-chain round) ----

namespace {

// Planet 0 as a manufacturer of wine at high, with food and water at the floor tiers, and
// skill in only what it drew.
World winery() {
    World w = lab();
    w.config.prod.skill_budget = 0;
    Planet& p = w.planets[0];
    p.role = Role::Manufacturer;
    p.makes = {kWine, kFood, kWater};
    p.tiers = {kHigh, kMedium, kLow};
    market::seed_skill(w.config, p);
    p.labour = {};
    return w;
}

}  // namespace

TEST_CASE("a maker makes from its inputs, as much as they allow, and uses them up (PRD-13, SYS-2)") {
    World w = winery();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    p.labour[kWine] = 0.5;
    const double full = market::full_output(c, p, kWine) * 0.5;
    REQUIRE(full > 0);
    // Plenty of ceramics, chemicals for 40% of a day's run.
    p.stock[kCeramics] = 1e9;
    p.stock[kChemicals] = 0.4 * full * c.goods[kWine].input;
    p.stock[kWine] = 0;
    const double made_before = w.ledger.produced[kWine];
    economy::planet_day(w, 0);
    const double made = w.ledger.produced[kWine] - made_before;
    CHECK(made == doctest::Approx(0.4 * full));
    CHECK(p.stock[kChemicals] == doctest::Approx(0).epsilon(1e-9));
    CHECK(p.stock[kCeramics] == doctest::Approx(1e9 - made * c.goods[kWine].input));
    // With none of an input, nothing.
    const double before = w.ledger.produced[kWine];
    economy::planet_day(w, 0);
    CHECK(w.ledger.produced[kWine] == before);
}

TEST_CASE("labour follows the margin: dear inputs pull it off what they make (PRD-13, PRD-9)") {
    World w = winery();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    p.labour[kWine] = 0.3;
    fill_to(w, p, 0.5);  // every good a little short, so dear
    economy::settle_labour(w, 0);
    const double cheap = p.labour[kWine];
    CHECK(cheap > 0);
    CHECK(market::input_cost(c, p, kWine) ==
          doctest::Approx(c.goods[kWine].input * (market::price(c, p, kChemicals) + market::price(c, p, kCeramics))));
    CHECK(market::input_cost(c, p, kFood) == 0);  // no recipe
    CHECK(market::input_cost(c, p, kMetals) == 0);
    // Tea, of its tier but made only at the floor: an input it holds none of is reckoned
    // at base (PRD-16).
    p.labour[kTea] = p.labour[kSilk] = p.labour[kParts] = 0;
    REQUIRE(market::reserve(c, p, kFibres) == 0);
    CHECK(market::input_cost(c, p, kTea) ==
          doctest::Approx(c.goods[kTea].input * (market::price(c, p, kCeramics) + c.goods[kFibres].base_price)));
    // Its inputs out: none makes wine, however dear it is. An input's cost to labour has no
    // ceiling, so nobody stands at an empty store because the wine is dear too.
    p.stock[kChemicals] = p.stock[kCeramics] = p.stock[kWine] = 0;
    economy::settle_labour(w, 0);
    CHECK(p.labour[kWine] < cheap);
    CHECK(p.labour[kWine] == 0);
    // One input out is as bad as both.
    p.stock[kCeramics] = market::reserve(c, p, kCeramics);
    economy::settle_labour(w, 0);
    CHECK(p.labour[kWine] == 0);
}

TEST_CASE("a planet holds the chain's goods only for what it uses or makes, and merchants see that (SYS-3, PRD-13)") {
    World w = winery();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    // Its inputs: held for its labour on wine, at least prod.sales_share of its full output.
    const double floor = c.goods[kChemicals].reserve_days * c.goods[kWine].input * market::full_output(c, p, kWine) * c.prod.sales_share;
    CHECK(market::reserve(c, p, kChemicals) == doctest::Approx(floor));
    p.labour[kWine] = 0.8;
    CHECK(market::reserve(c, p, kChemicals) ==
          doctest::Approx(c.goods[kChemicals].reserve_days * c.goods[kWine].input * market::full_output(c, p, kWine) * 0.8));
    // Not cut for a maker (PRD-10): it doesn't make chemicals, and wouldn't be cut if it did.
    CHECK(market::reserve(c, p, kChemicals) == doctest::Approx(market::stock_target(c, p, kChemicals)));
    // Goods it neither uses nor makes: none held, none bought, and a merchant's fact says so.
    CHECK(market::reserve(c, p, kAlloys) == 0);
    CHECK(market::reserve(c, p, kMetals) == 0);
    p.treasury = 1e6;
    p.stock[kAlloys] = 0;
    CHECK(market::sell(p, c, kAlloys, 100, 0).qty == 0);
    Facts facts;
    info::observe_market(w, facts, 0);
    const PriceFact* f = info::find(facts, 0);
    REQUIRE(f != nullptr);
    CHECK(((f->refuses >> kAlloys) & 1u) == 1u);
    CHECK(((f->refuses >> kChemicals) & 1u) == 0u);
    // A maker of a raw prices its stock against prod.sales_share of its full output.
    p.makes[1] = kMetals;
    CHECK(market::reserve(c, p, kMetals) ==
          doctest::Approx(c.goods[kMetals].reserve_days * c.prod.sales_share * market::full_output(c, p, kMetals)));
}

TEST_CASE("parts: specialists make them from components, anyone else from scratch with no inputs (PRD-18)") {
    // From scratch, at a planet that isn't a manufacturer: no inputs used, the whole
    // chain's labour at the floor.
    World w = lab();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    p.labour = {};
    p.labour[kParts] = 0.5;
    p.stock[kAlloys] = p.stock[kCircuits] = p.stock[kPolymers] = 0;
    double before = w.ledger.produced[kParts];
    const double n = p.population, productivity = p.productivity;  // as the day starts
    economy::planet_day(w, 0);
    const double scratch = w.ledger.produced[kParts] - before;
    CHECK(scratch == doctest::Approx(n * c.prod.labour_per_capita * 0.5 * c.prod.eff_floor / market::chain_labour(c, kParts) * productivity));
    CHECK(market::chain_labour(c, kParts) ==
          doctest::Approx(1 / c.goods[kParts].yield + 3 * c.goods[kParts].input * market::chain_labour(c, kAlloys)));
    // A manufacturer skilled in them, with components, makes far more per worker and uses them.
    World x = winery();
    Planet& q = x.planets[0];
    q.makes[0] = kParts;
    market::seed_skill(c, q);
    q.population = n, q.productivity = productivity;
    q.labour[kParts] = 0.5;
    q.stock[kAlloys] = q.stock[kCircuits] = q.stock[kPolymers] = 1e9;
    before = x.ledger.produced[kParts];
    economy::planet_day(x, 0);
    const double made = x.ledger.produced[kParts] - before;
    CHECK(made > 5 * scratch);
    CHECK(q.stock[kAlloys] == doctest::Approx(1e9 - made * c.goods[kParts].input));
    // Without them, nothing: a manufacturer makes parts from components or not at all.
    q.stock[kAlloys] = 0;
    before = x.ledger.produced[kParts];
    economy::planet_day(x, 0);
    CHECK(x.ledger.produced[kParts] == before);
}

TEST_CASE("a manufacturer makes every good of its tier, at the floor plus its skill (PRD-16)") {
    World w = winery();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    CHECK(market::efficiency(c, p, kWine) == doctest::Approx(c.prod.eff_high));
    CHECK(market::efficiency(c, p, kSpice) == doctest::Approx(c.prod.eff_floor));
    CHECK(market::efficiency(c, p, kParts) == doctest::Approx(c.prod.eff_floor));  // from inputs, not from scratch
    CHECK(market::from_inputs(c, p, kParts));
    CHECK(market::efficiency(c, p, kAlloys) == 0);  // not its tier
    CHECK(market::efficiency(c, p, kFood) == doctest::Approx(c.prod.eff_medium));  // life support by its slots
    CHECK(market::specialty(c, p, kWine) == doctest::Approx(1));
    CHECK(market::specialty(c, p, kSpice) == 0);
    // An extractor doesn't retool, and keeps its three.
    World x = lab();
    CHECK(market::efficiency(c, x.planets[0], kWine) == 0);
}

TEST_CASE("skill follows labour within a fixed budget, none above high (PRD-16)") {
    World w = winery();
    Config& c = w.config;
    Planet& p = w.planets[0];
    p.makes[1] = kSpice;
    p.tiers[1] = kMedium;
    market::seed_skill(c, p);
    const double budget = p.skill[kWine] + p.skill[kSpice];
    const double cap = c.prod.eff_high - c.prod.eff_floor;
    CHECK(budget == doctest::Approx(c.prod.eff_high + c.prod.eff_medium - 2 * c.prod.eff_floor));
    REQUIRE(budget > cap);
    auto total = [&] {
        double t = 0;
        for (double s : p.skill) t += s;
        return t;
    };
    // No labour on its tier: nothing to learn from.
    p.labour = {};
    p.labour[kFood] = 0.5;
    economy::retool(c, p);
    CHECK(p.skill[kWine] == doctest::Approx(cap));
    // All its tier's labour on silk, which it had no skill in: skill drains to it a little
    // a week, the total kept, silk capped at high.
    p.labour[kSilk] = 0.4;
    const double wine = p.skill[kWine];
    economy::retool(c, p);
    CHECK(p.skill[kSilk] == doctest::Approx(c.prod.retool_rate * cap));
    CHECK(p.skill[kWine] < wine);
    CHECK(total() == doctest::Approx(budget));
    for (int i = 0; i < 2000; ++i) economy::retool(c, p);
    CHECK(p.skill[kSilk] == doctest::Approx(cap).epsilon(1e-6));
    CHECK(market::efficiency(c, p, kSilk) == doctest::Approx(c.prod.eff_high).epsilon(1e-6));
    CHECK(total() == doctest::Approx(budget));
    // What's over the cap stays with the goods it was in, in their shares.
    CHECK(p.skill[kWine] + p.skill[kSpice] == doctest::Approx(budget - cap).epsilon(1e-6));
    CHECK(p.skill[kWine] > p.skill[kSpice]);
}

TEST_CASE("every refiner and manufacturer has at least prod.skill_budget, its drawn goods first (PRD-16)") {
    World w = winery();
    Config& c = w.config;
    Planet& p = w.planets[0];
    const double cap = c.prod.eff_high - c.prod.eff_floor;
    auto total = [&] {
        double sum = 0;
        for (double s : p.skill) sum += s;
        return sum;
    };
    c.prod.skill_budget = 0;  // only what it drew: wine at high
    market::seed_skill(c, p);
    CHECK(total() == doctest::Approx(cap));
    c.prod.skill_budget = 2 * cap;  // the rest spread over the tier's others
    market::seed_skill(c, p);
    CHECK(total() == doctest::Approx(2 * cap));
    CHECK(p.skill[kWine] == doctest::Approx(cap));
    int others = 0;  // the tier's goods but wine; a mined luxury isn't one (PRD-19)
    for (int g = 0; g < kGoodCount; ++g) others += g != kWine && market::retooled(c, p, static_cast<Good>(g));
    CHECK(p.skill[kSpice] == doctest::Approx(cap / others));
    p.tiers = {kLow, kMedium, kHigh};  // wine at low: raised toward high before any other
    c.prod.skill_budget = 0.5 * cap;
    market::seed_skill(c, p);
    CHECK(p.skill[kWine] == doctest::Approx(0.5 * cap));
    CHECK(p.skill[kSpice] == 0);
    p.role = Role::Extractor;  // extractors don't retool
    market::seed_skill(c, p);
    CHECK(total() == 0);
}

TEST_CASE("a dear good of its tier draws a manufacturer's labour at the floor, and its skill follows (PRD-16, PRD-9)") {
    World w = winery();
    Config& c = w.config;
    Planet& p = w.planets[0];
    fill_to(w, p, 1);
    p.stock[kWine] = 10 * market::reserve(c, p, kWine);  // wine glutted
    economy::settle_labour(w, 0);
    CHECK(p.labour[kSpice] < 1e-3);  // at base, the floor pays a fifth of leisure
    // Spice at price.max, its inputs on hand: worth making even at the floor.
    p.stock[kSpice] = 0;
    p.stock[kChemicals] = p.stock[kPolymers] = 1e9;
    for (int week = 0; week < 20; ++week) {
        p.stock[kSpice] = 0;
        p.stock[kWine] = 10 * market::reserve(c, p, kWine);
        economy::planet_labour(w, 0);
    }
    CHECK(p.labour[kSpice] > 0);
    CHECK(p.skill[kSpice] > 0);
    CHECK(p.skill[kWine] < c.prod.eff_high - c.prod.eff_floor);
}

TEST_CASE("a trade walks the price in a bounded number of chunks, however small the reserve (supply-chain round)") {
    World w = winery();
    const Config& c = w.config;
    Planet& p = w.planets[0];
    // A tiny reserve of metals beside a large stock: once its labour has left a good.
    p.makes[1] = kMetals;
    p.productivity = 1e-12;
    REQUIRE(market::reserve(c, p, kMetals) > 0);
    REQUIRE(market::reserve(c, p, kMetals) < 1e-6);
    p.stock[kMetals] = 1e6;
    const market::Fill f = market::buy(p, c, kMetals, 1e5, 1e18, 1e18);
    CHECK(f.qty == doctest::Approx(1e5));
}
