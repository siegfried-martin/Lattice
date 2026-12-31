#include <doctest.h>

#include <cmath>

#include "economy/economy.hpp"
#include "economy/yards.hpp"
#include "helpers.hpp"
#include "lattice/market.hpp"
#include "lattice/world.hpp"
#include "politics/fealty.hpp"
#include "war/diplomacy.hpp"

// The price round in small (MS-8b): one planet, then two.

using namespace lattice;

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// A manufacturer with every stock at its reserve and prices at base.
Id maker(World& w) {
    for (Id i = 0; i < static_cast<Id>(w.planets.size()); ++i) {
        if (w.planets[at(i)].role == Role::Manufacturer && !w.planets[at(i)].pirate) return i;
    }
    return kNone;
}

void at_reserve(const World& w, Planet& p) {
    for (int g = 0; g < kGoodCount; ++g) p.stock[at(g)] = market::reserve(w.config, p, static_cast<Good>(g));
}

}  // namespace

TEST_CASE("one planet: a luxury's price falls as more of it comes, and is highest with none (PRD-10)") {
    World w = new_world(test::small(), 1);
    const Config& c = w.config;
    const Id id = maker(w);
    REQUIRE(id != kNone);
    Planet& p = w.planets[at(id)];
    at_reserve(w, p);
    const Planet start = p;
    // The town: half, once and twice a normal day's luxuries, every day, until it settles.
    const auto settled = [&](double times) {
        p = start;
        for (int d = 0; d < 300; ++d) {
            p.population = start.population, p.citizens = start.citizens, p.labour = {};
            for (Good g : kLifeSupport) p.stock[g] = start.stock[g] + market::daily_use(c, p, g);
            for (Good g : kLuxuries) p.stock[g] += times * c.lux.normal * c.happy.need * p.population;
            economy::planet_day(w, id);
        }
        p.population = start.population, p.citizens = start.citizens;
        return market::price(c, p, kWine) / c.goods[kWine].base_price;
    };
    const double half = settled(0.5), one = settled(1), two = settled(2);
    CHECK(one == doctest::Approx(1).epsilon(0.1));
    CHECK(half == doctest::Approx(1.75).epsilon(0.1));
    CHECK(two == doctest::Approx(0.55).epsilon(0.1));
    // Gone altogether, its price depends on what else there is, and is never endless.
    const auto gone = [&](double others) {
        p = start;
        for (Good g : kLuxuries) p.stock[g] = others * start.stock[g];
        p.stock[kWine] = 0;
        return market::price(c, p, kWine);
    };
    CHECK(gone(0) > 2 * gone(1));
    CHECK(gone(1) > gone(3));
    CHECK(gone(3) > c.goods[kWine].base_price);
    CHECK(gone(0) < 10 * c.goods[kWine].base_price);
    // Every luxury held alike is worth the same.
    p = start;
    for (Good g : kLuxuries) CHECK(market::price(c, p, g) / c.goods[g].base_price == doctest::Approx(market::price(c, p, kWine) / c.goods[kWine].base_price));
}

TEST_CASE("half the money pays half the price, and life support comes before luxuries (PRD-10)") {
    World w = new_world(test::small(), 1);
    const Config& c = w.config;
    Planet& p = w.planets[at(maker(w))];
    at_reserve(w, p);
    p.export_worth = {};
    CHECK(market::level(c, p) == doctest::Approx(1));
    const double wine = market::price(c, p, kWine), food = market::price(c, p, kFood);
    p.citizens /= 2;
    CHECK(market::price(c, p, kWine) == doctest::Approx(wine / 2));
    CHECK(market::price(c, p, kFood) == doctest::Approx(food / 2));
    p.stock[kWater] *= 0.1;
    CHECK(market::price(c, p, kWine) < wine / 4);
    CHECK(market::price(c, p, kWater) > food);
}

TEST_CASE("one planet: when a luxury runs short its makers bring the price back (PRD-9, PRD-10)") {
    World w = new_world(test::small(), 1);
    const Config& c = w.config;
    const Id id = maker(w);
    Planet& p = w.planets[at(id)];
    at_reserve(w, p);
    Good own = kGoodCount;
    for (Good g : kLuxuries) {
        if (market::slot_of(p, g) == 0) own = g;
    }
    REQUIRE(own != kGoodCount);
    const auto days = [&](int n) {
        for (int d = 0; d < n; ++d) {
            for (int g = kMetals; g <= kEssences; ++g) p.stock[at(g)] = std::max(p.stock[at(g)], market::reserve(c, p, static_cast<Good>(g)));
            economy::planet_day(w, id);
            p.citizens += p.treasury, p.treasury = 0;  // the governor spends it at home
            if (d % 7 == 0) economy::planet_labour(w, id);
        }
    };
    days(700);
    const double settled = market::price(c, p, own) / market::level(c, p), labour = p.labour[own];
    p.stock[own] *= 0.1;
    const double dear = market::price(c, p, own) / market::level(c, p);
    CHECK(dear > 1.5 * settled);
    days(21);
    CHECK(p.labour[own] > labour);
    days(400);
    CHECK(market::price(c, p, own) / market::level(c, p) == doctest::Approx(settled).epsilon(0.15));
}

TEST_CASE("two planets: trade closes a price gap, and buying more than it sells brings a planet's prices down (PRD-10, ECO-17)") {
    World w = new_world(test::small(), 1);
    const Config& c = w.config;
    Planet &a = w.planets[0], &b = w.planets[1];
    a.population = b.population = 1000;
    for (Planet* p : {&a, &b}) {
        p->export_worth = {};
        p->citizens = market::money_at_base(c, *p);
        at_reserve(w, *p);
    }
    a.stock[kWine] *= 6;
    b.stock[kWine] *= 0.2;
    const double money = a.citizens + a.treasury + b.citizens + b.treasury, food = market::price(c, b, kFood);
    const double gap = market::price(c, b, kWine) / market::price(c, a, kWine);
    double carrier = 0;
    int trips = 0;
    for (; trips < 1000; ++trips) {
        const double pays = market::bid(c, b, kWine) * (1 - b.tax_rate);
        const market::Fill got = market::buy(a, c, kWine, 50, 1e9, pays);
        if (got.qty <= 1e-6) break;
        const market::Fill sold = market::sell(b, c, kWine, got.qty, 0);
        b.stock[kWine] += got.qty - sold.qty;
        carrier += sold.money - got.money;
    }
    CHECK(trips > 5);
    CHECK(trips < 1000);  // it stops of itself, when the gap no longer covers spread and tax
    CHECK(market::price(c, b, kWine) / market::price(c, a, kWine) < 0.5 * gap);
    CHECK(carrier > 0);
    CHECK(a.citizens + a.treasury + b.citizens + b.treasury + carrier == doctest::Approx(money));
    // The buyer has less money and the seller more, so everything is cheaper there now.
    CHECK(market::level(c, b) < 1);
    CHECK(market::level(c, a) > 1);
    CHECK(market::price(c, b, kFood) < food);
}

TEST_CASE("a yard short of parts brings them from other planets, the cheapest first, and only rushes what nobody has (ECO-6)") {
    World w = new_world(test::small(), 1);
    const Config& c = w.config;
    const Id yard = maker(w);
    REQUIRE(yard != kNone);
    for (Planet& p : w.planets) at_reserve(w, p);
    const double base = c.goods[kParts].base_price, held = w.planets[at(yard)].stock[kParts];
    const auto total = [](const yards::Order& o) {
        double qty = 0;
        for (const yards::Lot& l : o.lots) qty += l.qty;
        return qty;
    };
    const double qty = 4 * held;
    const yards::Order o = yards::order(w, yard, qty);
    CHECK(total(o) == doctest::Approx(qty));
    CHECK(o.lots.size() > 1);
    CHECK(o.cost < 0.7 * qty * base * c.price.max);  // nothing like rushing it
    for (const yards::Lot& l : o.lots) {
        CHECK(l.planet != kNone);
        if (l.planet != yard) CHECK(l.carriage > 0);
    }
    // More costs more a unit.
    CHECK(yards::order(w, yard, qty / 4).cost / (qty / 4) < o.cost / qty);
    // Those who sell are paid, and keep some.
    // Nothing costs nothing, even to a buyer whom rounding has left a hair below nothing.
    CHECK(yards::buy(w, yard, 0, -1e-15) == 0);
    const double paid = yards::buy(w, yard, qty, 1e12);
    CHECK(std::isfinite(w.planets[at(yard)].parts_today));
    CHECK(paid == doctest::Approx(o.cost));
    CHECK(w.ledger.parts_brought > 0);
    CHECK(w.ledger.parts_rushed == 0);
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (p != yard) CHECK(w.planets[at(p)].stock[kParts] >= c.yard.keep * market::reserve(c, w.planets[at(p)], kParts) - 1e-6);
    }
    // Nothing from an enemy or a pirate, and with nobody to buy from it's all rushed but its own.
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (p != yard) w.planets[at(p)].stock[kParts] = 0;
    }
    const Planet& own = w.planets[at(yard)];
    const yards::Order alone = yards::order(w, yard, own.stock[kParts] + 1000);
    CHECK(alone.lots.back().planet == kNone);
    CHECK(alone.lots.back().qty >= 1000 - 1e-6);
    CHECK(alone.lots.back().money == doctest::Approx(alone.lots.back().qty * base * c.price.max));
}
