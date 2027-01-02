#include <algorithm>
#include <vector>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/ships.hpp"
#include <doctest.h>
#include "helpers.hpp"
#include "lattice/port.hpp"
#include "lattice/save.hpp"
#include "lattice/stage.hpp"
#include "politics/budget.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "politics/roles.hpp"
#include "politics/service.hpp"
#include "war/armadas.hpp"

// The player's own fleet (MIL-32), and the player sworn to a governor (CHR-22).

using namespace lattice;
using test::gun1;
using test::gun2;
using test::gun3;

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

Character& me(World& w) { return w.characters[at(the_player(w))]; }

// The player landed in a warship at a planet that has money to spare for commanders.
World landed(Id planet = 0) {
    World w = new_world(test::small(), 3);
    advance(w, 30 * kDay);
    stage::join(w, planet);
    stage::fit(w, the_player(w), gun2);
    stage::dock(w, the_player(w), planet);
    w.planets[at(planet)].treasury = 1e8;
    me(w).wealth = 1e6;
    return w;
}

Id hull(const World& w, ShipClass cls) { return ships::variant(w.map, w.planets[0].region, cls); }

// An army of the player's own faction, gathering where they are, led by somebody else.
Id call_up(World& w, Id home) {
    const Id leader = w.planets[at(home)].governor;
    Character& l = w.characters[at(leader)];
    l.wealth = 1e6;
    l.ships.assign(2, ships::variant(w.map, l.culture, gun3));
    const Id foe = static_cast<Id>(w.planets.size()) - 1;
    const armadas::Approach go{.target = foe, .gain = 1, .chance = 1, .days = 5};
    return armadas::raise(w, leader, home, go, 1.5, 1000, nullptr);
}

}  // namespace

TEST_CASE("the player buys ships to go along with their own, up to what one character can lead, and sells them again (MIL-32)") {
    World w = landed();
    const Id gun = hull(w, gun1);
    const double cost = chars::hull_cost(w, the_player(w), gun), had = me(w).wealth;
    REQUIRE(port::add_ship(w, the_player(w), gun));
    CHECK(me(w).ships.size() == 2);
    CHECK(me(w).wealth == doctest::Approx(had - cost));
    CHECK(me(w).cover == doctest::Approx(ships::cover_of(w.config, w.map.variants[at(gun)])));
    while (static_cast<std::int64_t>(me(w).ships.size()) < w.config.fleet.max_ships) REQUIRE(port::add_ship(w, the_player(w), gun));
    CHECK_FALSE(port::add_ship(w, the_player(w), gun));
    for (const port::Offer& o : port::yard(w, the_player(w))) CHECK(o.why_add != nullptr);
    // Any but the last can be sold, for what a yard gives for one.
    while (me(w).ships.size() > 1) {
        const double before = me(w).wealth;
        CHECK(port::sell_ship(w, the_player(w), 1) == doctest::Approx(chars::resale(w, gun)));
        CHECK(me(w).wealth == doctest::Approx(before + chars::resale(w, gun)));
    }
    CHECK(port::sell_ship(w, the_player(w), 0) == 0);
    CHECK(me(w).ships.size() == 1);
    CHECK(me(w).cover == doctest::Approx(0));
}

TEST_CASE("a ship the cargo needs can't be sold (MIL-32, ECO-12)") {
    World w = landed();
    REQUIRE(port::add_ship(w, the_player(w), hull(w, ShipClass::Freighter)));
    const double small = w.map.variants[at(me(w).ships[0])].cargo;
    w.planets[0].stock[kFood] = 1e6;
    port::buy(w, the_player(w), kFood, small + 5);
    REQUIRE(me(w).cargo_qty > small);
    CHECK(port::why_not_sell(w, the_player(w), 1) != nullptr);
    CHECK(port::sell_ship(w, the_player(w), 1) == 0);
}

TEST_CASE("the player picks which of their ships to fly, in port, and the rest keep their order (MIL-32)") {
    World w = landed();
    const Id a = me(w).ships[0], b = hull(w, gun1), c = hull(w, ShipClass::Freighter);
    REQUIRE(port::add_ship(w, the_player(w), b));
    REQUIRE(port::add_ship(w, the_player(w), c));
    REQUIRE(port::fly(w, the_player(w), 2));
    CHECK(me(w).ships == std::vector<Id>{c, a, b});
    CHECK_FALSE(port::fly(w, the_player(w), 3));
    stage::place(w, the_player(w), 1, 1, false);
    CHECK_FALSE(port::fly(w, the_player(w), 1));
}

TEST_CASE("the player's fleet outlives the ship they were in, and they take over the next of it (MIL-32, MIL-14, CHR-15)") {
    World w = landed();
    const Id mine = me(w).ships[0], gun = hull(w, gun1);
    REQUIRE(port::add_ship(w, the_player(w), gun));
    REQUIRE(port::add_ship(w, the_player(w), gun));
    stage::place(w, the_player(w), 1, 1, false);
    const double one = ships::cover_of(w.config, w.map.variants[at(gun)]);
    // One of the others first: its insurance pays, and no more than that is gone.
    CHECK(port::wing_lost(w, the_player(w), 2) == doctest::Approx(one));
    CHECK(me(w).ships == std::vector<Id>{mine, gun});
    CHECK(port::wing_lost(w, the_player(w), 0) == 0);
    CHECK(port::wing_lost(w, the_player(w), 2) == 0);
    port::ship_destroyed(w, the_player(w));
    CHECK(me(w).ships == std::vector<Id>{gun});
    port::pod_landed(w, the_player(w), 1);
    CHECK(me(w).planet == 1);
    CHECK(me(w).ships == std::vector<Id>{gun});  // no free hull for someone who has a ship
}

TEST_CASE("how worn a ship's weapons are goes with it, the ship the player flies costs nothing by the day, and a port sees to it for a fee (MIL-40)") {
    World w = landed();
    const Id mine = me(w).ships[0], gun = hull(w, gun1);
    {
        // With the one ship, nothing goes by the day.
        me(w).wealth = 1e6;
        chars::daily(w, nullptr);
        CHECK(me(w).wealth == doctest::Approx(1e6));
    }
    REQUIRE(port::add_ship(w, the_player(w), gun));
    CHECK(port::wear(w, the_player(w)).empty());
    port::set_wear(w, the_player(w), "day=3;gun1=-4.5");
    CHECK(port::wear(w, the_player(w)) == "day=3;gun1=-4.5");
    // It's still a ship as its yard built it, and worth what one is.
    CHECK(port::parts_of(w, the_player(w), 0).empty());
    CHECK(port::trade_in_value(w, the_player(w), 0) == doctest::Approx(chars::resale(w, mine)));
    // Through a change of parts, a save, and flying the other ship and this one again.
    REQUIRE(port::refit(w, the_player(w), 0, "a", 100, 50));
    CHECK(port::wear(w, the_player(w)) == "day=3;gun1=-4.5");
    REQUIRE(port::refit(w, the_player(w), 0, "", 0, 0));
    CHECK(port::wear(w, the_player(w)) == "day=3;gun1=-4.5");
    w = load_world(save_world(w));
    REQUIRE(port::fly(w, the_player(w), 1));
    CHECK(port::wear(w, the_player(w)).empty());
    port::set_wear(w, the_player(w), "day=3;t=2");
    REQUIRE(port::fly(w, the_player(w), 1));
    CHECK(port::wear(w, the_player(w)) == "day=3;gun1=-4.5");
    REQUIRE(port::fly(w, the_player(w), 1));
    CHECK(port::wear(w, the_player(w)) == "day=3;t=2");
    REQUIRE(port::fly(w, the_player(w), 1));
    // By the day, the player pays for the gunboat they aren't flying, and not for the ship they are.
    me(w).wealth = 1e6;
    const double before = me(w).wealth;
    chars::daily(w, nullptr);
    CHECK(before - me(w).wealth == doctest::Approx(ships::upkeep(w.config, w.map.variants[at(gun)])));
    // In a pod there's no ship to leave out.
    {
        World pod = load_world(save_world(w));
        stage::place(pod, the_player(pod), 1, 1, false);
        port::ship_destroyed(pod, the_player(pod));
        port::ship_destroyed(pod, the_player(pod));
        chars::daily(pod, nullptr);
        CHECK(me(pod).ships.empty());
    }
    // The port's fee goes to its people, less the levy; not without the money.
    Planet& yard = w.planets[at(me(w).planet)];
    const double had = me(w).wealth, citizens = yard.citizens, sunk = w.ledger.money_sunk;
    CHECK_FALSE(port::service_weapons(w, the_player(w), had + 1));
    CHECK_FALSE(port::service_weapons(w, the_player(w), -1));
    CHECK_FALSE(port::service_weapons(w, the_player(w), 0));
    CHECK_FALSE(port::service_weapons(w, the_player(w), std::numeric_limits<double>::quiet_NaN()));
    REQUIRE(port::service_weapons(w, the_player(w), 400));
    CHECK(me(w).wealth == doctest::Approx(had - 400));
    CHECK(yard.citizens == doctest::Approx(citizens + 400 * (1 - yard.levy_rate)));
    CHECK(w.ledger.money_sunk == doctest::Approx(sunk));
    stage::place(w, the_player(w), 1, 1, false);
    CHECK_FALSE(port::service_weapons(w, the_player(w), 10));  // not in port
}

TEST_CASE("what the player changes on a ship is paid for, and goes with that ship until it's sold or lost (MIL-37)") {
    World w = landed();
    const Id mine = me(w).ships[0], gun = hull(w, gun1);
    REQUIRE(port::add_ship(w, the_player(w), gun));
    REQUIRE(port::add_ship(w, the_player(w), gun));
    const double had = me(w).wealth, sunk = w.ledger.money_sunk, plain = chars::resale(w, gun);
    CHECK_FALSE(port::refit(w, the_player(w), 1, "a", had + 1, 0));
    CHECK(port::parts_of(w, the_player(w), 1).empty());
    REQUIRE(port::refit(w, the_player(w), 1, "a", 3000, 1500));
    CHECK(me(w).wealth == doctest::Approx(had - 3000));
    CHECK(w.ledger.money_sunk == doctest::Approx(sunk + 3000));
    // Only that one of two alike, and a yard gives more for it.
    CHECK(port::parts_of(w, the_player(w), 1) == "a");
    CHECK(port::parts_of(w, the_player(w), 2).empty());
    CHECK(port::trade_in_value(w, the_player(w), 1) == doctest::Approx(plain + 1500));
    CHECK(port::trade_in_value(w, the_player(w), 2) == doctest::Approx(plain));
    // Through a save, and through the fleet changing its order.
    w = load_world(save_world(w));
    REQUIRE(port::fly(w, the_player(w), 1));
    CHECK(port::parts_of(w, the_player(w), 0) == "a");
    CHECK(port::parts_of(w, the_player(w), 1).empty());
    REQUIRE(port::fly(w, the_player(w), 1));
    CHECK(me(w).ships == std::vector<Id>{mine, gun, gun});
    CHECK(port::parts_of(w, the_player(w), 0).empty());
    CHECK(port::parts_of(w, the_player(w), 1) == "a");
    // Lost, and the one behind it hasn't come by its parts.
    REQUIRE(port::refit(w, the_player(w), 2, "b", -200, -200));
    stage::place(w, the_player(w), 1, 1, false);
    CHECK(port::why_not_refit(w, the_player(w), 1) != nullptr);
    port::wing_lost(w, the_player(w), 1);
    CHECK(port::parts_of(w, the_player(w), 1) == "b");
    port::pod_landed(w, the_player(w), 1);
    const double before = me(w).wealth;
    CHECK(port::sell_ship(w, the_player(w), 1) == doctest::Approx(plain - 200));
    CHECK(me(w).wealth == doctest::Approx(before + plain - 200));
    REQUIRE(port::add_ship(w, the_player(w), hull(w, gun1)));
    CHECK(port::parts_of(w, the_player(w), 1).empty());
    // And traded in with its parts on it.
    REQUIRE(port::refit(w, the_player(w), 0, "c", 100, 50));
    CHECK(port::trade_in_value(w, the_player(w)) == doctest::Approx(chars::resale(w, mine) + 50));
    REQUIRE(port::buy_ship(w, the_player(w), hull(w, ShipClass::Scout), true));
    CHECK(port::parts_of(w, the_player(w), 0).empty());
}

TEST_CASE("parts are in stock as ships are, by whose they are (MIL-37, WLD-17)") {
    World w = landed();
    w.config.ship.stock_own = 0.6, w.config.ship.stock_common = 0.45, w.config.ship.stock_border = 0;
    int common = 0, same = 0;
    for (std::uint32_t i = 0; i < 400; ++i) {
        common += port::sells_part(w, the_player(w), ShipCulture::Common, i);
        same += port::sells_part(w, the_player(w), ShipCulture::Common, i) == port::sells_part(w, the_player(w), ShipCulture::Common, i);
    }
    CHECK(common > 130);
    CHECK(common < 290);
    CHECK(same == 400);
    stage::place(w, the_player(w), 1, 1, false);
    CHECK_FALSE(port::sells_part(w, the_player(w), ShipCulture::Common, 1));
}

TEST_CASE("the player's fleet takes whoever they're at war with for an enemy, and a faction that's after them (MIL-32)") {
    World w = landed();
    CHECK(stage::enemies(w, the_player(w)).empty());
    const Id other = fealty::root_of(w, static_cast<Id>(w.planets.size()) - 1);
    me(w).flagged = other;
    CHECK(stage::enemies(w, the_player(w)) == std::vector<Id>{other});
}

TEST_CASE("a governor with money and a use for them takes the player on, by its own budget's rules (CHR-22, MIL-2)") {
    World w = landed();
    const port::Service t = port::terms(w, the_player(w));
    REQUIRE(t.why == nullptr);
    CHECK(t.lord == w.planets[0].governor);
    CHECK(t.pay == doctest::Approx(budget::stipend(w, me(w)) * w.config.player.pay).epsilon(0.5));
    CHECK(port::service(w, the_player(w)).lord == kNone);
    const double had = me(w).wealth;
    REQUIRE(port::swear(w, the_player(w)));
    CHECK(me(w).wealth == doctest::Approx(had + t.bonus));
    CHECK(me(w).ships.size() == 1);  // nobody spends it for them
    const port::Service s = port::service(w, the_player(w));
    CHECK(s.lord == t.lord);
    CHECK(s.planet == 0);
    CHECK(s.pay == doctest::Approx(t.pay));
    CHECK(s.bonus == doctest::Approx(t.bonus));
    CHECK(stage::faction(w, the_player(w)) == fealty::root_of(w, 0));
    CHECK_FALSE(port::swear(w, the_player(w)));
    CHECK(port::terms(w, the_player(w)).why != nullptr);
    // Payday: twice what anyone else would get (MSN-5).
    const double before = me(w).wealth;
    budget::pay_stipends(w, 0, nullptr);
    CHECK(me(w).wealth == doctest::Approx(before + s.pay));
    CHECK(save_world(load_world(save_world(w))) == save_world(w));
}

TEST_CASE("a governor won't have a player it dislikes, one with nothing to fight with, or one it can't pay (CHR-22)") {
    World w = landed();
    REQUIRE(port::terms(w, the_player(w)).why == nullptr);
    SUBCASE("disliked") { opinion::seed(w, w.planets[0].governor, the_player(w), -20); }
    SUBCASE("unarmed") { stage::fit(w, the_player(w), ShipClass::Shuttle); }
    SUBCASE("broke") { w.planets[0].treasury = 0; }
    CHECK(port::terms(w, the_player(w)).why != nullptr);
    CHECK_FALSE(port::swear(w, the_player(w)));
}

TEST_CASE("a player who leaves gives back the part of the bonus they haven't served, or their lord thinks less of them (CHR-22, REL-8)") {
    World w = landed();
    REQUIRE(port::swear(w, the_player(w)));
    w.contracts[at(service::contract(w, the_player(w)))].bonus = 1200;
    const Id lord = w.planets[0].governor;
    w.now += 3 * w.config.time.payment_days * kDay;
    const double due = port::service(w, the_player(w)).bonus, thought = opinion::get(w, lord, the_player(w));
    CHECK(due == doctest::Approx(1200 * (1 - 3 / w.config.hire.bonus_months)));
    SUBCASE("paid back") {
        const double had = me(w).wealth, chest = w.planets[0].treasury;
        REQUIRE(port::resign(w, the_player(w)));
        CHECK(me(w).wealth == doctest::Approx(had - due));
        CHECK(w.planets[0].treasury == doctest::Approx(chest + due));
        CHECK(opinion::get(w, lord, the_player(w)) == doctest::Approx(thought));
    }
    SUBCASE("can't") {
        me(w).wealth = 0;
        REQUIRE(port::resign(w, the_player(w)));
        CHECK(me(w).wealth == 0);
        CHECK(opinion::get(w, lord, the_player(w)) < thought);
    }
    CHECK(port::service(w, the_player(w)).lord == kNone);
    CHECK_FALSE(port::resign(w, the_player(w)));
}

TEST_CASE("the player's lord asks them to join the faction's armies, and minds if they won't (CHR-22, MIL-2)") {
    World w = landed();
    REQUIRE(port::swear(w, the_player(w)));
    const Id lord = w.planets[0].governor;
    w.config.player.order_rest = 0;
    service::daily(w, the_player(w), nullptr);
    CHECK_FALSE(port::orders(w, the_player(w)).any);
    const Id army = call_up(w, 0);
    REQUIRE(army != kNone);
    service::daily(w, the_player(w), nullptr);
    port::Orders o = port::orders(w, the_player(w));
    REQUIRE(o.any);
    CHECK(o.job.army == army);
    CHECK(o.why == nullptr);
    CHECK(save_world(load_world(save_world(w))) == save_world(w));
    const double thought = opinion::get(w, lord, the_player(w));
    SUBCASE("they go") {
        REQUIRE(port::take_orders(w, the_player(w)));
        CHECK(armadas::serving(w, the_player(w)) == army);
        CHECK_FALSE(port::orders(w, the_player(w)).any);  // it's a job now
        CHECK(opinion::get(w, lord, the_player(w)) > thought);  // it gathers here, so they've come already
    }
    SUBCASE("they say no") {
        port::refuse_orders(w, the_player(w));
        CHECK(opinion::get(w, lord, the_player(w)) < thought);
        CHECK_FALSE(port::orders(w, the_player(w)).any);
    }
    SUBCASE("they never answer") {
        w.now = lone(w).order.until;
        service::daily(w, the_player(w), nullptr);
        CHECK(opinion::get(w, lord, the_player(w)) < thought);
    }
    SUBCASE("it's called off") {
        w.armies[at(army)].alive = false;
        service::daily(w, the_player(w), nullptr);
        CHECK_FALSE(port::orders(w, the_player(w)).any);
        CHECK(opinion::get(w, lord, the_player(w)) == doctest::Approx(thought));
    }
}

TEST_CASE("a lord who has had enough of the player lets them go (CHR-22)") {
    World w = landed();
    REQUIRE(port::swear(w, the_player(w)));
    opinion::seed(w, w.planets[0].governor, the_player(w), w.config.player.dismissed_at - 1);
    service::daily(w, the_player(w), nullptr);
    CHECK(port::service(w, the_player(w)).lord == kNone);
}

TEST_CASE("a sworn player is never seated, lent, called up or counted on without their asking (CHR-17, CHR-22)") {
    World w = landed();
    REQUIRE(port::swear(w, the_player(w)));
    for (int day = 0; day < 200 && port::service(w, the_player(w)).lord != kNone; ++day) {
        advance(w, kDay);
        if (day % 20 == 0) stage::dock(w, the_player(w), 0);  // idle in port, like anyone waiting for work
        REQUIRE(me(w).governs == kNone);
        REQUIRE(me(w).stewards == kNone);
        REQUIRE(me(w).army == kNone);
        REQUIRE(me(w).escorting == kNone);
        for (Id k : me(w).contracts) {
            const Contract& ct = w.contracts[at(k)];
            REQUIRE((!ct.alive || (ct.kind == ContractKind::Service && ct.loan == kNone)));
        }
    }
}
