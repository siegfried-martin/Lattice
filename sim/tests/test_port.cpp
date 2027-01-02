#include <algorithm>
#include <cmath>
#include <cstring>
#include <map>

#include "chars/characters.hpp"
#include "chars/missions.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include <doctest.h>
#include "helpers.hpp"
#include "info/facts.hpp"
#include "lattice/market.hpp"
#include "lattice/port.hpp"
#include "lattice/save.hpp"
#include "lattice/stage.hpp"
#include "politics/fealty.hpp"
#include "trade/board.hpp"
#include "war/diplomacy.hpp"
#include "war/risk.hpp"

using namespace lattice;
using test::gun;
using test::gun1;
using test::gun2;
using test::gun3;

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// A small world some weeks on, with the player landed at a lawful planet, and paid what anyone would be.
World landed(Id planet = 0) {
    World w = new_world(test::small(), 3);
    w.config.player.pay = 1;
    advance(w, 30 * kDay);
    stage::join(w, planet);
    stage::dock(w, the_player(w), planet);
    return w;
}

Character& me(World& w) { return w.characters[at(the_player(w))]; }

// A mission on the board where the player is, ready to be taken.
Id post(World& w, Mission m) {
    m.at = me(w).planet;
    m.poster = w.planets[at(m.at)].governor;
    m.posted = w.now, m.expires = w.now + 30 * kDay;
    w.missions.push_back(m);
    const Id id = static_cast<Id>(w.missions.size() - 1);
    w.planets[at(m.at)].missions.push_back(id);
    return id;
}

port::Job on_board(const World& w, Id id) {
    for (const port::Job& j : port::board(w, the_player(w))) {
        if (j.id == id) return j;
    }
    return {};
}

}  // namespace

TEST_CASE("the player trades at the market's own prices, as much as fits and they can pay for (CHR-17, SYS-3)") {
    World w = landed();
    const std::vector<port::Listing> all = port::market(w, the_player(w));
    REQUIRE(all.size() == static_cast<std::size_t>(kLawfulGoodCount));
    const port::Listing& food = all[kFood];
    CHECK(food.buy > food.sell);
    CHECK(food.stock > 0);
    const double wealth = me(w).wealth, stock = w.planets[0].stock[kFood];
    const port::Deal quote = port::quote_buy(w, the_player(w), kFood, 5);
    const port::Deal got = port::buy(w, the_player(w), kFood, 5);
    CHECK(got.qty == doctest::Approx(quote.qty));
    CHECK(got.money == doctest::Approx(quote.money));
    CHECK(me(w).wealth == doctest::Approx(wealth - got.money));
    CHECK(w.planets[0].stock[kFood] == doctest::Approx(stock - got.qty));
    CHECK(port::buy(w, the_player(w), kParts, 5).qty == 0);  // one good aboard at a time
    const port::Deal sold = port::sell(w, the_player(w), 2);
    CHECK(sold.qty == doctest::Approx(2));
    CHECK(me(w).cargo_qty == doctest::Approx(got.qty - 2));
    CHECK(sold.money < quote.money);
    me(w).wealth = 1e9;
    CHECK(port::buy(w, the_player(w), kFood, 1e9).qty <= port::hold(w, the_player(w)) + 1e-6);
    CHECK(port::room(w, the_player(w)) >= 0);
    const double had = me(w).wealth, aboard = me(w).cargo_qty;
    CHECK(port::dump(w, the_player(w)) == doctest::Approx(aboard));  // thrown out, for nothing
    CHECK(me(w).wealth == had);
    CHECK(port::room(w, the_player(w)) == doctest::Approx(port::hold(w, the_player(w))));
    CHECK(port::dump(w, the_player(w)) == 0);
    CHECK(port::buy(w, the_player(w), kParts, 5).qty > 0);  // so there's room for something else
}

TEST_CASE("a ship bought at the yard replaces the old one, which goes towards it (MOD-1, CHR-21)") {
    World w = landed();
    me(w).wealth = 100;
    const std::vector<port::Offer> offers = port::yard(w, the_player(w));
    CHECK(offers.size() == static_cast<std::size_t>(kCommonShipCount));  // without cultures, the Authority's ships and no others (MIL-34)
    CHECK(std::all_of(offers.begin(), offers.end(), [](const port::Offer& o) { return o.cost > 0; }));
    const Id gunboat = ships::variant(w.map, w.planets[0].region, gun2);
    CHECK_FALSE(port::buy_ship(w, the_player(w), gunboat));
    me(w).wealth = 1e6;
    double cost = 0;
    for (const port::Offer& o : port::yard(w, the_player(w))) {
        if (o.variant == gunboat) cost = o.cost;
    }
    const double back = port::trade_in_value(w, the_player(w));
    REQUIRE(port::buy_ship(w, the_player(w), gunboat));
    CHECK(me(w).ships == std::vector<Id>{gunboat});
    CHECK(me(w).wealth == doctest::Approx(1e6 - cost + back));
    CHECK(me(w).cover == doctest::Approx(ships::cover_of(w.config, w.map.variants[at(gunboat)])));
}

TEST_CASE("losing the ship costs the cargo and the job, and leaves the player alive in the hull anyone starts over in (CHR-15, CHR-16)") {
    World w = landed();
    me(w).wealth = 1e6;
    REQUIRE(port::buy_ship(w, the_player(w), ships::variant(w.map, w.planets[0].region, ShipClass::Freighter)));
    port::buy(w, the_player(w), kFood, 10);
    stage::place(w, the_player(w), 1, 1, false);
    const double before = me(w).wealth, cover = me(w).cover;
    w.config.combat.pod_death_p = 1;
    const double paid = port::ship_destroyed(w, the_player(w));
    // In the pod: no ship, and out in space until it lands.
    CHECK(me(w).ships.empty());
    stage::place(w, the_player(w), 1, 2, false);
    CHECK(me(w).planet == kNone);
    advance(w, kDay);
    CHECK(me(w).ships.empty());
    port::pod_landed(w, the_player(w), 1);
    CHECK(paid == doctest::Approx(cover));
    CHECK(me(w).wealth == doctest::Approx(before + paid));
    // Something to start again with, on top (CHR-16).
    const double free = w.ledger.free_money;
    CHECK(port::relief(w, the_player(w)) == w.config.player.relief);
    CHECK(me(w).wealth == doctest::Approx(before + paid + w.config.player.relief));
    CHECK(w.ledger.free_money == doctest::Approx(free + w.config.player.relief));
    CHECK(me(w).alive);
    CHECK(me(w).planet == 1);
    CHECK(me(w).cargo_qty == 0);
    CHECK(me(w).cover == 0);
    REQUIRE(me(w).ships.size() == 1);
    CHECK(w.map.variants[at(me(w).ships[0])].cls == ShipClass::Shuttle);
}

TEST_CASE("a passenger run is paid where it ends, and the player's ship is never flown for them (MSN-13, CHR-17)") {
    World w = landed();
    const Id id = post(w, {.kind = MissionKind::Passenger, .target = 1, .base_pay = 300});
    CHECK(on_board(w, id).why == nullptr);
    REQUIRE(port::accept(w, the_player(w), id));
    CHECK(me(w).planet == 0);
    CHECK(me(w).route.empty());
    CHECK(port::next_stop(w, the_player(w)) == 1);
    CHECK(port::job(w, the_player(w)).deadline > w.now);
    stage::place(w, the_player(w), 1, 1, false);
    advance(w, kDay / 2);
    CHECK(me(w).planet == kNone);
    const double before = me(w).wealth;
    const port::Settled s = stage::dock(w, the_player(w), 1);
    CHECK(s.mission == id);
    CHECK(s.done);
    CHECK(s.pay == doctest::Approx(300));
    CHECK(me(w).wealth == doctest::Approx(before + 300));
    CHECK(port::job(w, the_player(w)).id == kNone);
}

TEST_CASE("a round trip pays only once it's been out and back (MSN-3)") {
    World w = landed();
    const Id id = post(w, {.kind = MissionKind::Courier, .target = 1, .base_pay = 200});
    stage::fit(w, the_player(w), ShipClass::LatticeShuttle);
    w.planets[0].treasury = 1e5;
    if (on_board(w, id).why != nullptr) {
        CHECK(std::strcmp(on_board(w, id).why, "They don't trust you yet") == 0);
        w.config.mission.courier_standing = -100;
    }
    REQUIRE(port::accept(w, the_player(w), id));
    stage::place(w, the_player(w), 1, 1, false);
    CHECK(stage::dock(w, the_player(w), 0).mission == kNone);  // home without having been
    CHECK(port::next_stop(w, the_player(w)) == 1);
    CHECK(stage::dock(w, the_player(w), 1).mission == kNone);
    CHECK(port::next_stop(w, the_player(w)) == 0);
    const port::Settled s = stage::dock(w, the_player(w), 0);
    CHECK(s.done);
    CHECK(s.pay == doctest::Approx(200));
}

TEST_CASE("the board says which jobs take a Lattice Drive, and calls one a rush only if this ship would have to hurry (TRD-18, MSN-3)") {
    World w = landed();
    // Somewhere the Lattice is much the quicker way to.
    Id far = kNone;
    double gain = 1;
    for (Id p = 1; p < static_cast<Id>(w.planets.size()); ++p) {
        const double by_road = w.derived.travel(0, p), by_space = w.derived.travel(0, p, false);
        if (!w.planets[at(p)].pirate && by_road > 0 && by_space / by_road > gain) gain = by_space / by_road, far = p;
    }
    REQUIRE(far != kNone);
    const Id id = post(w, {.kind = MissionKind::Passenger, .target = far, .base_pay = 300, .qty = 1});
    CHECK(on_board(w, id).id == kNone);  // the ship everyone starts in has no drive, so it isn't told
    stage::fit(w, the_player(w), ShipClass::LatticeShuttle);
    CHECK_FALSE(on_board(w, id).local);
    // As long as it takes someone who flies straight there by the Lattice, and no more.
    const double road = w.derived.travel(0, far) * w.config.travel.space_speed, space = w.derived.travel(0, far, false) * w.config.travel.space_speed;
    const double speed = ships::fleet(w, me(w)).speed;
    const double ref = std::max(1.0, w.derived.travel(0, far));
    const auto allow = [&](double days) { w.config.mission.deadline_mult = days / ref; };
    allow(0.9 * space / speed);
    CHECK(on_board(w, id).drive);
    allow(1.1 * space / speed);
    CHECK_FALSE(on_board(w, id).drive);
    CHECK(road < space);
    // Near the end of its time on the board it's a rush, but not to someone with twice the time they need.
    w.missions[at(id)].posted = w.now - 29 * kDay, w.missions[at(id)].expires = w.now + kDay;
    REQUIRE(missions::rushed(w, w.missions[at(id)]));
    const double mine = on_board(w, id).mine;
    w.config.mission.rush_mult = 1.5 * mine / ref;
    CHECK(on_board(w, id).rush);
    w.config.mission.rush_mult = 2.5 * mine / ref;
    CHECK_FALSE(on_board(w, id).rush);
}

TEST_CASE("work the Lattice is no quicker for is open to any ship, messages included; the rest isn't shown without a drive (TRD-18, INF-8)") {
    World w = landed();
    w.config.mission.courier_standing = -100;
    w.planets[0].treasury = 1e5;
    Id near = kNone, far = kNone;
    for (Id p = 1; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].pirate) continue;
        const double open = w.derived.travel(0, p, false), best = w.derived.travel(0, p);
        CHECK(missions::local(w, 0, p) == (open < 1e6 && open <= 1.25 * best));
        (missions::local(w, 0, p) ? near : far) = p;
    }
    REQUIRE(near != kNone);
    REQUIRE(far != kNone);
    const Id message = post(w, {.kind = MissionKind::Courier, .target = near, .base_pay = 200});
    const Id away = post(w, {.kind = MissionKind::Courier, .target = far, .base_pay = 200});
    const Id fare = post(w, {.kind = MissionKind::Passenger, .target = far, .base_pay = 200});
    REQUIRE_FALSE(ships::fleet(w, me(w)).lattice_drive);
    CHECK(on_board(w, message).why == nullptr);
    CHECK(on_board(w, message).local);
    CHECK_FALSE(on_board(w, message).drive);
    CHECK(on_board(w, away).id == kNone);
    CHECK(on_board(w, fare).id == kNone);
    for (const port::Job& j : port::board(w, the_player(w))) CHECK((j.local || j.army != kNone));
    stage::fit(w, the_player(w), ShipClass::LatticeShuttle);
    CHECK(on_board(w, message).local);
    CHECK(on_board(w, away).why == nullptr);
    CHECK(on_board(w, away).drive);
}

TEST_CASE("a small ship takes relief to a planet nearby that's badly short, soon and in a small load (MSN-7)") {
    World w = landed();
    for (Planet& p : w.planets) {
        p.treasury = p.citizens = 1e7;
        for (int g = 0; g < kLawfulGoodCount; ++g) p.stock[at(g)] = 2 * market::reserve(w.config, p, static_cast<Good>(g));
        p.stock[kFood] *= 0.1;
    }
    w.planets[0].stock[kFood] = 1e5;
    board::open(w);
    w.authority.treasury = 1e7;
    int found = 0;
    for (const port::Job& j : port::board(w, the_player(w))) {
        if (!j.relief_load) continue;
        ++found;
        CHECK(j.good == kFood);
        CHECK(j.qty <= 60);
        CHECK(j.local);
        CHECK(j.mine < j.allowed);
        CHECK(j.allowed < w.config.mission.deadline_mult * std::max(1.0, w.derived.travel(0, j.to, false)));
        CHECK(j.pay >= w.config.passenger.fare * std::max(1.0, w.derived.travel(0, j.to, false)));
        World t = w;
        const double had = t.planets[at(j.to)].stock[kFood];
        REQUIRE(port::accept_load(t, the_player(t), j.to, j.good));
        stage::place(t, the_player(t), 1, 1, false);
        CHECK(stage::dock(t, the_player(t), j.to).pay == doctest::Approx(j.pay).epsilon(0.05));
        CHECK(t.planets[at(j.to)].stock[kFood] > had);
    }
    CHECK(found > 0);
    // Not for a ship that big.
    stage::fit(w, the_player(w), ShipClass::HeavyHauler);
    for (const port::Job& j : port::board(w, the_player(w))) CHECK_FALSE(j.relief_load);
}

TEST_CASE("work on a risky way is dangerous and pays more, and none of it is where there's no risk (MSN-19)") {
    World w = landed();
    for (Planet& p : w.planets) {
        p.treasury = p.citizens = 1e7;
        for (int g = 0; g < kLawfulGoodCount; ++g) p.stock[at(g)] = 2 * market::reserve(w.config, p, static_cast<Good>(g));
        p.stock[kFood] *= 0.1;
    }
    w.planets[0].stock[kFood] = 1e5;
    board::open(w);
    w.authority.treasury = 1e7;
    for (SectorRisk& r : w.risk) r.risk = 0;
    std::map<std::pair<Id, Good>, double> quiet;
    for (const port::Job& j : port::board(w, the_player(w))) {
        if (!j.outbound || j.id != kNone || j.kind != MissionKind::Haul) continue;
        CHECK(j.danger == 0);
        quiet[{j.to, j.good}] = j.pay;
    }
    REQUIRE_FALSE(quiet.empty());
    for (SectorRisk& r : w.risk) r.risk = 0.6;
    int same = 0;
    for (const port::Job& j : port::board(w, the_player(w))) {
        if (j.kind == MissionKind::Courier) CHECK(j.danger == 0);  // nothing aboard worth taking
        const auto before = quiet.find({j.to, j.good});
        if (j.id != kNone || j.kind != MissionKind::Haul || before == quiet.end()) continue;
        ++same;
        CHECK(j.danger == doctest::Approx(0.6));
        CHECK(j.pay > before->second);
    }
    CHECK(same > 0);
}

TEST_CASE("the Lattice is safe: for a ship that goes by it, only what it flies in open space is dangerous (MSN-19, WLD-2, WLD-9)") {
    World w = landed();
    for (Planet& p : w.planets) {
        p.treasury = p.citizens = 1e7;
        for (int g = 0; g < kLawfulGoodCount; ++g) p.stock[at(g)] = 2 * market::reserve(w.config, p, static_cast<Good>(g));
        p.stock[kFood] *= 0.1;
    }
    w.planets[0].stock[kFood] = 1e5;
    board::open(w);
    w.authority.treasury = 1e7;
    for (SectorRisk& r : w.risk) r.risk = 0;
    stage::fit(w, the_player(w), ShipClass::LatticeShuttle);
    // Each load's pay and danger, for those whose way is the Lattice and its gates' boost lanes from end to end, or isn't.
    const auto loads = [&](bool all_the_way) {
        std::map<std::pair<Id, Good>, std::pair<double, double>> out;
        for (const port::Job& j : port::board(w, the_player(w))) {
            if (j.kind != MissionKind::Haul || j.id != kNone || !j.outbound) continue;
            bool lattice = false;
            double open = 0;
            for (const Leg& l : move::route_legs(w, 0, j.to)) {
                lattice = lattice || l.kind == LegKind::Lattice;
                if (l.kind != LegKind::Lattice && l.gate == kNone) open += std::hypot(l.x1 - l.x0, l.y1 - l.y0);
            }
            if ((lattice && open < 0.25) == all_the_way) out[{j.to, j.good}] = {j.pay, j.danger};
        }
        return out;
    };
    const auto quiet = loads(true);
    REQUIRE_FALSE(quiet.empty());
    for (SectorRisk& r : w.risk) r.risk = 0.6;
    for (const auto& [load, is] : loads(true)) {
        CHECK(is.second == 0);
        if (quiet.contains(load)) CHECK(is.first == doctest::Approx(quiet.at(load).first));
    }
    for (const auto& [load, is] : loads(false)) CHECK(is.second == doctest::Approx(0.6));
    // With its gate's lanes dark it has to fly there.
    for (Gate& g : w.gates) g.dark = w.now;
    int flown = 0;
    for (const auto& [load, is] : loads(true)) {
        ++flown;
        CHECK(is.second == doctest::Approx(0.6));
        if (quiet.contains(load)) CHECK(is.first > quiet.at(load).first);
    }
    CHECK(flown > 0);
    for (Gate& g : w.gates) g.dark = kNever;
    // A look at a stranger's market is dangerous wherever the way there is open space.
    for (SectorRisk& r : w.risk) r.risk = 0;
    const Id near = quiet.begin()->first.first;
    const Id look = post(w, {.kind = MissionKind::Scout, .target = near, .base_pay = 400});
    const auto danger = [&] {
        w.characters[at(the_player(w))].mission = look, w.missions[at(look)].state = MissionState::Taken, w.missions[at(look)].taker = the_player(w);
        return port::job(w, the_player(w)).danger;
    };
    CHECK(danger() == 0);
    stage::fit(w, the_player(w), ShipClass::Shuttle);
    CHECK(danger() == doctest::Approx(0.5));
}

TEST_CASE("the Trade Authority sends its prices to the planets nearby by messenger (MSN-18)") {
    World w = landed();
    w.authority.treasury = 1e6;
    Id from = kNone;
    port::Job found;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && from == kNone; ++p) {
        if (w.planets[at(p)].pirate) continue;
        stage::dock(w, the_player(w), p);
        for (const port::Job& j : port::board(w, the_player(w))) {
            if (j.kind == MissionKind::Courier && j.id == kNone) found = j, from = p;
        }
    }
    REQUIRE(from != kNone);
    CHECK(found.why == nullptr);
    CHECK(found.local);
    CHECK(found.alone);
    // Something its computer here knows and the one there doesn't.
    for (PriceFact& f : w.authority.stores[at(from)].prices) {
        if (f.planet == from) f.time = w.now, f.mood = 0.123;
    }
    REQUIRE(port::accept_dispatch(w, the_player(w), found.to));
    CHECK_FALSE(port::accept_dispatch(w, the_player(w), found.to));
    CHECK(port::next_stop(w, the_player(w)) == found.to);
    CHECK(save_world(load_world(save_world(w))) == save_world(w));
    stage::place(w, the_player(w), w.planets[at(from)].x, w.planets[at(from)].y, false);
    const double before = me(w).wealth, till = w.authority.treasury;
    SUBCASE("delivered") {
        const port::Settled s = stage::dock(w, the_player(w), found.to);
        CHECK(s.done);
        CHECK(s.pay == doctest::Approx(found.pay));
        CHECK(me(w).wealth == doctest::Approx(before + found.pay));
        CHECK(w.authority.treasury == doctest::Approx(till - found.pay));
        bool told = false;
        for (const PriceFact& f : w.authority.stores[at(found.to)].prices) told = told || (f.planet == from && f.mood == 0.123);
        CHECK(told);
    }
    SUBCASE("late") {
        const double liked = me(w).authority_opinion;
        advance(w, w.missions[at(me(w).mission)].deadline - w.now + kHour);
        CHECK(port::job(w, the_player(w)).id == kNone);
        CHECK(me(w).authority_opinion < liked);
    }
    SUBCASE("not the same one twice") {
        port::abandon(w, the_player(w));
        stage::dock(w, the_player(w), from);
        CHECK_FALSE(port::accept_dispatch(w, the_player(w), found.to));
    }
}

TEST_CASE("a job given up or run late fails, and a second can't be taken meanwhile (MSN-3)") {
    World w = landed();
    const Id id = post(w, {.kind = MissionKind::Passenger, .target = 1, .base_pay = 300});
    const Id other = post(w, {.kind = MissionKind::Passenger, .target = 2, .base_pay = 300});
    REQUIRE(port::accept(w, the_player(w), id));
    CHECK(on_board(w, other).why != nullptr);
    CHECK_FALSE(port::accept(w, the_player(w), other));
    port::abandon(w, the_player(w));
    CHECK(w.missions[at(id)].state == MissionState::Failed);
    REQUIRE(port::accept(w, the_player(w), other));
    stage::place(w, the_player(w), 1, 1, false);
    advance(w, w.missions[at(other)].deadline - w.now + kHour);
    CHECK(w.missions[at(other)].state == MissionState::Failed);
    CHECK(port::job(w, the_player(w)).id == kNone);
}

TEST_CASE("a job pays the player more than it would anyone else, and only them (MSN-5)") {
    World w = landed();
    const Id fare = post(w, {.kind = MissionKind::Passenger, .target = 1, .base_pay = 300});
    const double plain = on_board(w, fare).pay;
    w.config.player.pay = 2;
    CHECK(on_board(w, fare).pay == doctest::Approx(2 * plain));
    REQUIRE(port::accept(w, the_player(w), fare));
    stage::place(w, the_player(w), 1, 1, false);
    const double before = me(w).wealth, free = w.ledger.free_money;
    CHECK(stage::dock(w, the_player(w), 1).pay == doctest::Approx(2 * plain));
    CHECK(me(w).wealth == doctest::Approx(before + 2 * plain));
    CHECK(w.ledger.free_money == doctest::Approx(free + 2 * plain));
    const Id other = the_player(w) == 0 ? 1 : 0;
    const double had = w.characters[at(other)].wealth;
    chars::earn_pay(w, other, 100, false);
    CHECK(w.characters[at(other)].wealth == doctest::Approx(had + 100));
}

TEST_CASE("a pirate's wreck is worth something in scrap where they next land, and nothing if they lose their ship first (MIL-31)") {
    World w = landed();
    stage::place(w, the_player(w), w.planets[0].x, w.planets[0].y, false);
    const double worth = port::scrap(w, the_player(w), 18000);
    CHECK(worth == doctest::Approx(18000 * w.config.player.scrap));
    CHECK(port::salvage(w, the_player(w), 50) == doctest::Approx(worth + 50));  // and a rock's goes in with it
    CHECK(save_world(load_world(save_world(w))) == save_world(w));
    SUBCASE("landed") {
        w.planets[0].treasury = 1e6;
        w.planets[0].stock[kParts] = 0;
        const double had = me(w).wealth, stock = w.planets[0].stock[kParts], tons = lone(w).scrap;
        const port::Settled s = stage::dock(w, the_player(w), 0);
        CHECK(s.mission == kNone);
        CHECK(s.scrap > 0);
        CHECK(me(w).wealth == doctest::Approx(had + s.scrap));
        CHECK(w.planets[0].stock[kParts] == doctest::Approx(stock + tons - lone(w).scrap));
        CHECK(lone(w).scrap == 0);
    }
    SUBCASE("shot down") {
        port::ship_destroyed(w, the_player(w));
        CHECK(lone(w).scrap == 0);
    }
}

TEST_CASE("a bounty is earned by the kills it's for, in the sector it's for (MSN-10, MSN-6)") {
    World w = landed();
    const Id sector = w.planets[1].sector;
    const Id id = post(w, {.kind = MissionKind::Hunt, .target = 1, .base_pay = 1000, .authority = true, .sector = sector, .kills = 2, .power = 0.5});
    w.authority.treasury = 1e6;
    REQUIRE(port::accept(w, the_player(w), id));
    CHECK(port::next_stop(w, the_player(w)) == kNone);
    const double x = w.planets[1].x, y = w.planets[1].y, cleared = w.risk[at(sector)].clear_days;
    stage::place(w, the_player(w), x, y, false);
    advance(w, kDay / 4);
    stage::place(w, the_player(w), x, y, false);
    CHECK(w.risk[at(sector)].clear_days > cleared);
    port::bounty_kill(w, the_player(w));
    CHECK(stage::dock(w, the_player(w), 0).mission == kNone);  // one short
    port::bounty_kill(w, the_player(w));
    CHECK(port::next_stop(w, the_player(w)) == 0);
    const double before = me(w).wealth;
    const port::Settled s = stage::dock(w, the_player(w), 0);
    CHECK(s.done);
    CHECK(me(w).wealth == doctest::Approx(before + 1000));
}

TEST_CASE("a patrol is served by the days spent there (MIL-5)") {
    World w = landed();
    w.planets[0].treasury = 1e5;
    stage::fit(w, the_player(w), gun1);
    const Id id = post(w, {.kind = MissionKind::Security, .target = 0, .base_pay = 400, .sortie = true});
    REQUIRE(port::accept(w, the_player(w), id));
    CHECK(port::job(w, the_player(w)).need == doctest::Approx(static_cast<double>(w.config.security.days)));
    const double x = w.planets[0].x, y = w.planets[0].y;
    stage::place(w, the_player(w), x, y, false);
    for (int i = 0; i < 2 * w.config.security.days; ++i) {
        CHECK(port::next_stop(w, the_player(w)) == kNone);
        advance(w, kDay / 2);
        stage::place(w, the_player(w), x, y, false);
    }
    CHECK(port::next_stop(w, the_player(w)) == 0);
    CHECK(stage::dock(w, the_player(w), 0).done);
}

TEST_CASE("a sweep is flown sector by sector, and then home (INF-9)") {
    World w = landed();
    w.planets[0].treasury = 1e5;
    const Id a = 0, b = static_cast<Id>(w.map.sectors.size() - 1);
    const Id id = post(w, {.kind = MissionKind::Scout, .target = 1, .base_pay = 400, .sortie = true, .sector = a, .sector2 = b});
    REQUIRE(port::accept(w, the_player(w), id));
    for (const Id s : {b, a, b}) {  // the second first doesn't count
        stage::place(w, the_player(w), w.map.sectors[at(s)].x, w.map.sectors[at(s)].y, false);
        advance(w, kHour);
        stage::place(w, the_player(w), w.map.sectors[at(s)].x, w.map.sectors[at(s)].y, false);
    }
    CHECK(port::next_stop(w, the_player(w)) == 0);
    CHECK(stage::dock(w, the_player(w), 0).done);
}

TEST_CASE("a scout who passes an enemy army on the way has what it was sent for, and is paid in full (INF-9)") {
    World w = landed();
    w.planets[0].treasury = 1e5;
    const Id root = fealty::root_of(w, 0);
    Id foe = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (!w.planets[at(p)].pirate && fealty::root_of(w, p) != root && w.planets[at(p)].governor != kNone) foe = p;
    }
    REQUIRE(foe != kNone);
    const Id a = 0, b = static_cast<Id>(w.map.sectors.size() - 1);
    const Id id = post(w, {.kind = MissionKind::Scout, .target = foe, .base_pay = 400, .sortie = true, .sector = a, .sector2 = b});
    REQUIRE(port::accept(w, the_player(w), id));
    const double x = w.planets[0].x + 1.2, y = w.planets[0].y;  // on the way to neither
    const Time long_way = 1000 * kDay;
    w.armies.push_back({.home = foe, .members = {w.planets[at(foe)].governor}, .planet = kNone,
                        .route = {{.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = x, .y1 = y, .depart = w.now, .arrive = w.now + long_way}}});
    const auto pass = [&](double off) {
        stage::place(w, the_player(w), x + off, y, false);
        advance(w, kHour);
        stage::place(w, the_player(w), x + off, y, false);
    };
    pass(0.2);
    CHECK_FALSE(port::job(w, the_player(w)).found);  // at peace with its people, it's only traffic
    diplomacy::declare_war(w, root, fealty::root_of(w, foe), nullptr);
    pass(0.8);
    CHECK_FALSE(port::job(w, the_player(w)).found);  // too far off to see
    pass(0.2);
    CHECK(port::job(w, the_player(w)).found);
    CHECK(port::next_stop(w, the_player(w)) == 0);
    w.armies.back().alive = false;
    w.planets[0].treasury = 0;
    const port::Settled s = stage::dock(w, the_player(w), 0);
    CHECK(s.done);
    CHECK(s.pay == doctest::Approx(400 * w.config.player.pay));
}

TEST_CASE("a job's pay is set aside when it's taken, and is never more than the planet has (MSN-2, ECO-19)") {
    World w = landed();
    Planet& home = w.planets[0];
    home.treasury = 300;
    const Id b = static_cast<Id>(w.map.sectors.size() - 1);
    const Mission sweep{.kind = MissionKind::Scout, .target = 1, .base_pay = 400, .sortie = true, .sector = 0, .sector2 = b};
    const Id id = post(w, sweep);
    CHECK(on_board(w, id).pay == doctest::Approx(300 * w.config.player.pay));
    home.treasury = 100;  // not worth putting up
    for (const port::Job& j : port::board(w, the_player(w))) CHECK(j.id != id);
    home.treasury = 1000;
    REQUIRE(port::accept(w, the_player(w), id));
    CHECK(home.treasury == doctest::Approx(600));
    CHECK(w.ledger.in_transit == doctest::Approx(400));
    SUBCASE("whatever becomes of the treasury, the scout is paid") {
        home.treasury = 0;
        for (const Id s : {Id{0}, b}) stage::place(w, the_player(w), w.map.sectors[at(s)].x, w.map.sectors[at(s)].y, false), advance(w, kHour), stage::place(w, the_player(w), w.map.sectors[at(s)].x, w.map.sectors[at(s)].y, false);
        home.treasury = 0;
        CHECK(stage::dock(w, the_player(w), 0).pay == doctest::Approx(400 * w.config.player.pay));
        CHECK(home.treasury == doctest::Approx(0));
    }
    SUBCASE("a job given up puts it back") {
        port::abandon(w, the_player(w), nullptr);
        CHECK(home.treasury == doctest::Approx(1000));
    }
    CHECK(w.ledger.in_transit == doctest::Approx(0));
}

TEST_CASE("a hauler with no Lattice Drive finds bulk freight it has the time for, paid by the ton and the day (MSN-7, TRD-18)") {
    World w = landed();
    // A great glut of food here, and too little everywhere else, as the Authority has it.
    for (Planet& p : w.planets) {
        p.treasury = p.citizens = 1e7;
        for (int g = 0; g < kLawfulGoodCount; ++g) p.stock[at(g)] = market::reserve(w.config, p, static_cast<Good>(g));
        p.stock[kFood] *= 0.2;
    }
    w.planets[0].stock[kFood] = 1e5;
    board::open(w);
    w.authority.treasury = 1e7;
    Character& c = me(w);
    c.ships = {ships::variant(w.map, c.culture, ShipClass::HeavyHauler)};
    REQUIRE_FALSE(ships::fleet(w, c).lattice_drive);
    int bulk = 0;
    for (const port::Job& j : port::board(w, the_player(w))) {
        if (j.kind != MissionKind::Haul || !j.bulk) continue;
        ++bulk;
        CHECK(j.qty >= 1500);
        CHECK(j.pay >= 0.1 * j.qty * std::max(1.0, w.derived.travel(0, j.to, false)) * (1 - 1e-9));
        CHECK(j.mine < j.allowed);
        // It's paid what it was offered.
        World t = w;
        REQUIRE(port::accept_load(t, the_player(t), j.to, j.good));
        stage::place(t, the_player(t), 1, 1, false);
        CHECK(stage::dock(t, the_player(t), j.to).pay == doctest::Approx(j.pay).epsilon(0.05));
    }
    CHECK(bulk > 0);
}

TEST_CASE("the Authority's loads are for the player too: its money, its cargo, and a fee where it's going (MSN-7)") {
    World w = new_world(test::small(), 3);
    advance(w, 60 * kDay);
    bool found = false;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && !found; ++p) {
        if (w.planets[at(p)].pirate) continue;
        World v = w;
        stage::join(v, p);
        stage::dock(v, the_player(v), p);
        for (const port::Job& j : port::board(v, the_player(v))) {
            if (j.kind != MissionKind::Haul || j.why != nullptr) continue;
            found = true;
            CHECK(j.pay > 0);
            const double before = me(v).wealth;
            REQUIRE(port::accept_load(v, the_player(v), j.to, j.good));
            CHECK(me(v).wealth == before);
            CHECK(me(v).cargo_qty > 0);
            const double loaded = me(v).cargo_qty / j.qty;  // less, if there's less to be had than the board thought
            CHECK(port::sealed(v, the_player(v)));
            CHECK(port::sell(v, the_player(v), 1).qty == 0);
            CHECK(port::dump(v, the_player(v)) == 0);  // it isn't theirs to throw out
            CHECK(port::next_stop(v, the_player(v)) == j.to);
            stage::place(v, the_player(v), 1, 1, false);
            const port::Settled s = stage::dock(v, the_player(v), j.to);
            CHECK(s.done);
            CHECK(s.pay == doctest::Approx(loaded * j.pay).epsilon(0.05));
            CHECK(me(v).cargo_qty == 0);
            break;
        }
    }
    CHECK(found);
}

TEST_CASE("a delivery is bought here and sold to the planet that ordered it at its price (MSN-15)") {
    World w = landed();
    me(w).wealth = 1e5;
    w.planets[1].citizens = 1e6;
    const double unit = 3 * market::ask(w.config, w.planets[0], kFood);
    const Id id = post(w, {.kind = MissionKind::Supply, .target = 1, .good = kFood, .qty = 8, .unit = unit});
    w.missions[at(id)].poster = w.planets[1].governor;
    const port::Job j = on_board(w, id);
    CHECK(j.why == nullptr);
    CHECK(j.pay > 0);
    REQUIRE(port::accept(w, the_player(w), id));
    CHECK(me(w).cargo_qty == doctest::Approx(j.qty));
    stage::place(w, the_player(w), 1, 1, false);
    const double before = me(w).wealth;
    const port::Settled s = stage::dock(w, the_player(w), 1);
    CHECK(s.done);
    CHECK(me(w).wealth == doctest::Approx(before + j.qty * unit));
}

TEST_CASE("a delivery that would leave the player nothing isn't on the board, whatever else is in the way (MSN-15)") {
    World w = landed();
    me(w).wealth = 1e5;
    const Id id = post(w, {.kind = MissionKind::Supply, .target = 1, .good = kFood, .qty = 8, .unit = 0.001});
    w.missions[at(id)].poster = w.planets[1].governor;
    CHECK(on_board(w, id).id == kNone);
    me(w).cargo_good = kWater, me(w).cargo_qty = 1;
    CHECK(on_board(w, id).id == kNone);
    // One worth having is, with why it can't be taken now.
    w.missions[at(id)].unit = 3 * market::ask(w.config, w.planets[0], kFood);
    CHECK(on_board(w, id).why == std::string("Needs an empty hold"));
}

TEST_CASE("a world saved with the player on a job loads the same (ARC-9)") {
    World w = landed();
    stage::fit(w, the_player(w), gun1);
    const Id id = post(w, {.kind = MissionKind::Security, .target = 0, .base_pay = 400, .sortie = true});
    REQUIRE(port::accept(w, the_player(w), id));
    w.missions[at(id)].progress = 1.5;
    const World back = load_world(save_world(w));
    CHECK(port::job(back, the_player(back)).done == doctest::Approx(1.5));
    CHECK(save_world(back) == save_world(w));
}

TEST_CASE("what's about follows the sector: its risk, its people and who holds it (TRD-15, PIR-20)") {
    World w = landed();
    const Planet& p = w.planets[0];
    w.risk[at(p.sector)].risk = 2;
    const port::Area a = port::area(w, the_player(w), p.x, p.y);
    CHECK(a.sector == p.sector);
    CHECK(a.people > 0);
    CHECK(a.bar > 0);
    CHECK_FALSE(a.spared);
    CHECK(a.power == doctest::Approx(w.config.hunt.power * 2));
    CHECK(a.holder >= 0);
    CHECK(port::area(w, the_player(w), p.x + 50, p.y).people == 0);
    stage::crossed(w, the_player(w), a.holder);
    CHECK(me(w).flagged == a.holder);
}

namespace {

// Someone turned pirate, under way in open space near a point, with these ships.
Id pirate_at(World& w, double x, double y, std::vector<Id> ships) {
    for (Id id = 0; id < static_cast<Id>(w.characters.size()); ++id) {
        Character& c = w.characters[at(id)];
        if (is_player(w, id) || !c.alive || c.governs != kNone || c.army != kNone || c.battle != kNone || c.escort != kNone || c.escorting != kNone || c.mission != kNone) continue;
        c.pirate = true;
        c.ships = std::move(ships);
        c.planet = kNone;
        c.leg = 0;
        c.route = {{.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = x, .y1 = y, .depart = w.now, .arrive = w.now + 50 * kDay, .to_planet = c.last_planet}};
        return id;
    }
    return kNone;
}

}  // namespace

TEST_CASE("a pirate fleet the faction wants is hunted by anyone armed, for a share of what they destroy (PIR-23)") {
    World w = landed();
    const Planet& home = w.planets[0];
    stage::fit(w, the_player(w), gun1);
    const Id hull = ships::variant(w.map, home.region, ShipClass::Scout);
    const Id foe = pirate_at(w, home.x + 0.5, home.y, {hull, hull});
    REQUIRE(foe != kNone);
    const double price = w.map.variants[at(hull)].price;
    // Posted for someone far stronger, as they are.
    const Id id = post(w, {.kind = MissionKind::Hunt, .target = 0, .base_pay = 1000, .min_combat = 500, .sortie = true, .unit = 4 * price,
                           .sector = home.sector, .kills = 3, .power = 300, .quarry = foe});
    const port::Job j = on_board(w, id);
    CHECK(j.why == nullptr);
    CHECK(j.pay == doctest::Approx(w.config.hunt.fleet_share * 4 * price));
    REQUIRE(port::accept(w, the_player(w), id));
    CHECK(w.missions[at(id)].state == MissionState::Open);  // still there for the rest
    port::Job mine = port::job(w, the_player(w));
    CHECK(mine.quarry == foe);
    CHECK(mine.deadline == w.now + 60 * kDay);
    CHECK(mine.seen_x == doctest::Approx(home.x + 0.5));  // near enough for word of it
    CHECK(port::next_stop(w, the_player(w)) == kNone);

    SUBCASE("one ship of it is worth going home for, and all of it ends the hunt") {
        stage::place(w, the_player(w), home.x + 0.5, home.y, false);
        CHECK(stage::ship_lost(w, the_player(w), foe, 0, true) >= 0);
        CHECK(port::job(w, the_player(w)).done == doctest::Approx(0.25));
        CHECK_FALSE(port::job(w, the_player(w)).over);
        w.config.combat.pod_death_p = 0;
        stage::ship_lost(w, the_player(w), foe, 0, true);
        CHECK(port::job(w, the_player(w)).over);
        CHECK(port::next_stop(w, the_player(w)) == 0);
        const port::Settled s = stage::dock(w, the_player(w), 0);
        CHECK(s.done);
        CHECK(s.owed);
        CHECK(s.pay == doctest::Approx(0.5 * w.config.hunt.fleet_share * 4 * price));
    }
    SUBCASE("landing with nothing done leaves it as it is, and it's dropped if someone else gets there first") {
        stage::place(w, the_player(w), home.x, home.y, false);
        CHECK(stage::dock(w, the_player(w), 0).mission == kNone);
        CHECK(port::job(w, the_player(w)).id != kNone);
        stage::ship_lost(w, the_player(w), foe, 0);
        stage::ship_lost(w, the_player(w), foe, 0);
        CHECK(port::job(w, the_player(w)).id == kNone);
        CHECK(me(w).contracts.empty());
    }
    SUBCASE("it's saved") {
        CHECK(save_world(load_world(save_world(w))) == save_world(w));
    }
}

TEST_CASE("traders bound through a risky sector want an escort, and pay for as many as get there (TRD-15)") {
    World w = landed();
    stage::fit(w, the_player(w), gun1);
    for (SectorRisk& r : w.risk) r.risk = 1;
    std::vector<port::Job> found;
    Id from = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && found.empty(); ++p) {
        if (w.planets[at(p)].pirate) continue;
        stage::dock(w, the_player(w), p);
        for (const port::Job& j : port::board(w, the_player(w))) {
            if (j.kind == MissionKind::Escort) found.push_back(j), from = p;
        }
    }
    REQUIRE_FALSE(found.empty());
    const port::Job j = found[0];
    CHECK(j.why == nullptr);
    CHECK_FALSE(j.drive);  // they go through open space
    CHECK(j.id == kNone);
    CHECK(j.pay > 0);
    REQUIRE(port::accept_convoy(w, the_player(w), j.to));
    CHECK(port::next_stop(w, the_player(w)) == j.to);
    stage::place(w, the_player(w), w.planets[at(from)].x, w.planets[at(from)].y, false);
    const double before = me(w).wealth;
    SUBCASE("two thirds of them") {
        CHECK(stage::dock(w, the_player(w), j.to).mission == kNone);  // there before them
        stage::place(w, the_player(w), w.planets[at(j.to)].x, w.planets[at(j.to)].y, false);
        port::convoy_arrived(w, the_player(w), 2.0 / 3);
        CHECK(port::job(w, the_player(w)).over);
        const port::Settled s = stage::dock(w, the_player(w), j.to);
        CHECK(s.done);
        CHECK(s.pay == doctest::Approx(j.pay * 2 / 3));
        CHECK(me(w).wealth == doctest::Approx(before + j.pay * 2 / 3));
    }
    SUBCASE("none of them") {
        port::convoy_lost(w, the_player(w));
        CHECK(port::job(w, the_player(w)).id == kNone);
        CHECK(stage::dock(w, the_player(w), j.to).mission == kNone);
        CHECK(me(w).wealth == doctest::Approx(before));
    }
    SUBCASE("not the same one twice") {
        port::convoy_lost(w, the_player(w));
        stage::dock(w, the_player(w), from);
        CHECK_FALSE(port::accept_convoy(w, the_player(w), j.to));
    }
}

TEST_CASE("off the Lattice traders want an escort however quiet it's been, and no hunt is listed that's too far to go (TRD-15, PIR-23)") {
    World w = landed();
    stage::fit(w, the_player(w), gun1);
    for (SectorRisk& r : w.risk) r.risk = 0;
    const auto wanted = [&] {
        int n = 0;
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
            if (w.planets[at(p)].pirate) continue;
            stage::dock(w, the_player(w), p);
            for (const port::Job& j : port::board(w, the_player(w))) {
                if (j.kind != MissionKind::Escort) continue;
                ++n;
                CHECK(j.danger >= 0.3);
                CHECK(std::hypot(w.planets[at(j.to)].x - w.planets[at(p)].x, w.planets[at(j.to)].y - w.planets[at(p)].y) <= 2);
            }
        }
        return n;
    };
    for (System& s : w.map.systems) s.fringe = false;
    CHECK(wanted() == 0);  // on it, only where there's danger
    for (System& s : w.map.systems) s.fringe = true;
    CHECK(wanted() > 0);

    stage::dock(w, the_player(w), 0);
    const Planet& home = w.planets[0];
    const Id hull = ships::variant(w.map, home.region, ShipClass::Scout);
    const Id foe = pirate_at(w, home.x + 0.5, home.y, {hull});
    REQUIRE(foe != kNone);
    Id far = home.sector;
    for (Id s = 0; s < static_cast<Id>(w.map.sectors.size()); ++s) {
        const auto away = [&](Id i) { return std::hypot(w.map.sectors[at(i)].x - home.x, w.map.sectors[at(i)].y - home.y); };
        if (away(s) > away(far)) far = s;
    }
    const Id id = post(w, {.kind = MissionKind::Hunt, .target = 0, .base_pay = 1000, .sortie = true, .unit = 1e4, .sector = home.sector, .kills = 1, .power = 3, .quarry = foe});
    CHECK(on_board(w, id).id == id);
    w.missions[at(id)].sector = far;
    const Sector& s = w.map.sectors[at(far)];
    CHECK((on_board(w, id).id == id) == (2 * std::hypot(s.x - home.x, s.y - home.y) / ships::fleet(w, me(w)).speed <= 15));
}

TEST_CASE("a planet holds a tournament, the crowd pays the winner, and the next is days off (CHR-23)") {
    World w = landed();
    Planet& p = w.planets[0];
    p.citizens = 1e6;
    const port::Tournament t = port::tournament(w, the_player(w));
    REQUIRE(t.why == nullptr);
    CHECK(t.prize == doctest::Approx(std::floor(w.config.player.tourney_ticket * p.population)));
    CHECK(t.place == 0);
    REQUIRE(port::enter_tournament(w, the_player(w)));
    CHECK_FALSE(port::enter_tournament(w, the_player(w)));  // win or lose, that was this one
    CHECK(port::tournament(w, the_player(w)).days == doctest::Approx(w.config.player.tourney_days));
    const double had = me(w).wealth, theirs = p.citizens;
    CHECK(port::win_tournament(w, the_player(w)) == doctest::Approx(t.prize));
    CHECK(me(w).wealth == doctest::Approx(had + t.prize));
    CHECK(p.citizens == doctest::Approx(theirs - t.prize));
    w.now = p.tourney_at;
    CHECK(port::tournament(w, the_player(w)).why == nullptr);
    p.citizens = 0;
    CHECK(port::tournament(w, the_player(w)).why != nullptr);
    p.citizens = 1e6;
    p.pirate = true;
    CHECK(port::tournament(w, the_player(w)).why != nullptr);
}

TEST_CASE("the ships the player has destroyed earn them a better one in a tournament, and are saved (CHR-23)") {
    World w = landed();
    w.planets[0].citizens = 1e6;
    w.config.player.prowess_step = w.config.ship.classes[at(static_cast<Id>(gun1))].combat;
    port::felled(w, the_player(w), gun1);
    CHECK(port::tournament(w, the_player(w)).place == 1);
    for (int i = 0; i < 3; ++i) port::felled(w, the_player(w), gun1);
    CHECK(port::tournament(w, the_player(w)).place == 2);
    CHECK(lone(load_world(save_world(w))).prowess == lone(w).prowess);
}
