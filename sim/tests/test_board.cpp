#include <doctest.h>

#include <algorithm>
#include <cmath>

#include "chars/characters.hpp"
#include "chars/missions.hpp"
#include "chars/ships.hpp"
#include "info/facts.hpp"
#include "lattice/market.hpp"
#include "lattice/save.hpp"
#include "politics/authority.hpp"
#include "politics/fealty.hpp"
#include "trade/board.hpp"
#include "trade/merchants.hpp"
#include "war/combat.hpp"
#include "war/prizes.hpp"

using namespace lattice;

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

Config quiet() {
    Config c;
    c.chars.target = 0;
    c.chars.spawn_per_day = 0;
    c.courier.mission_share = 0;
    c.dip.declare_threshold = 1e9;
    c.gen.pirate_planets = 0;
    c.value.invade_months = 0;
    c.raid.share = 0;
    c.rebel.scale = 0;
    c.passenger.per_planet = 0;
    c.order.trigger_fill = 0;
    return c;
}

// A glut of food at one planet and a shortage at another, as the Authority's
// computers have it, and a freighter at the first with no money.
struct Scene {
    World w;
    Id from = 0, to = kNone, carrier = kNone;
};

Scene scene(std::uint64_t seed) {
    Scene s{.w = new_world(quiet(), seed)};
    World& w = s.w;
    for (Id q = 1; q < static_cast<Id>(w.planets.size()); ++q) {
        if (w.derived.travel(0, q) < 1e9 && (s.to == kNone || w.derived.travel(0, q) < w.derived.travel(0, s.to))) s.to = q;
    }
    for (Planet& p : w.planets) {
        p.export_worth = {};
        p.treasury = 1e7;
        for (int g = 0; g < kLawfulGoodCount; ++g) p.stock[at(g)] = market::reserve(w.config, p, static_cast<Good>(g));
    }
    w.planets[at(s.from)].stock[kFood] *= 4;
    w.planets[at(s.to)].stock[kFood] *= 0.3;
    board::open(w);
    w.authority.treasury = 1e6;
    s.carrier = chars::spawn(w, s.from);
    Character& c = w.characters[at(s.carrier)];
    c.ships = {ships::variant(w.map, c.culture, ShipClass::Freighter, 1)};
    c.wealth = 0;
    return s;
}

double money(const World& w) {
    double m = w.authority.treasury;
    for (const Planet& p : w.planets) m += p.treasury;
    for (const Character& c : w.characters) m += c.wealth;
    return m;
}

void land(World& w, Id id, Id planet) {
    Character& c = w.characters[at(id)];
    c.route.clear();
    c.leg = 0;
    ++c.travel_seq;
    c.planet = c.last_planet = planet;
}

}  // namespace

TEST_CASE("the Authority buys the load, a penniless carrier takes it for a fixed fee, and the Authority takes the drift (MSN-7)") {
    Scene s = scene(51);
    World& w = s.w;
    const merchant::Plan plan = merchant::best_trip(w, w.characters[at(s.carrier)], kNone);
    REQUIRE(plan.haul.to != kNone);
    CHECK(plan.haul.fee > 0);
    CHECK(plan.haul.cut == doctest::Approx(plan.haul.fee * w.config.board.cut / (1 - w.config.board.cut)));
    const Id to = plan.haul.to;
    const double before = money(w), stock = w.planets[at(s.from)].stock[plan.haul.good];
    REQUIRE(board::take(w, s.carrier, plan.haul, nullptr));
    Character& c = w.characters[at(s.carrier)];
    CHECK(c.wealth == 0);  // it put up nothing
    CHECK(money(w) == doctest::Approx(before));
    CHECK(w.planets[at(s.from)].stock[plan.haul.good] == doctest::Approx(stock - c.cargo_qty));
    CHECK(w.authority.at_sea == doctest::Approx(c.cargo_cost));
    const double fee = w.missions[at(c.mission)].pay, load = c.cargo_qty;
    // The price falls before it lands; the fee doesn't.
    Planet& there = w.planets[at(to)];
    there.stock[plan.haul.good] = 3 * market::reserve(w.config, there, plan.haul.good);
    const double held = there.stock[plan.haul.good], sea = money(w);
    land(w, s.carrier, to);
    board::deliver(w, s.carrier, nullptr);
    CHECK(c.wealth == doctest::Approx(fee));
    CHECK(money(w) == doctest::Approx(sea));
    CHECK(there.stock[plan.haul.good] == doctest::Approx(held + load));
    CHECK(c.cargo_qty == 0);
    CHECK(c.mission == kNone);
    CHECK(w.authority.at_sea == 0);
    CHECK(w.authority.treasury < 1e6);  // the drift was its loss
    CHECK(c.authority_opinion == doctest::Approx(w.config.board.opinion));
}

TEST_CASE("carriers report prices, and a load on its way lowers the next quote (MSN-7)") {
    Scene s = scene(52);
    World& w = s.w;
    const merchant::Plan plan = merchant::best_trip(w, w.characters[at(s.carrier)], kNone);
    REQUIRE(plan.haul.to != kNone);
    // It has newer news of a third planet than the computer has.
    Id third = kNone;
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        if (q != s.from && q != plan.haul.to) third = q;
    }
    w.now = kDay;
    w.planets[at(third)].stock[kFood] *= 7;
    info::observe_market(w, w.characters[at(s.carrier)].facts, third);
    const double quoted = info::find(w.authority.stores[at(s.from)], plan.haul.to)->price[plan.haul.good];
    REQUIRE(board::take(w, s.carrier, plan.haul, nullptr));
    const Facts& store = w.authority.stores[at(s.from)];
    CHECK(info::find(store, third)->time == kDay);
    CHECK(info::find(w.characters[at(s.carrier)].facts, plan.haul.to) == nullptr);  // it's told nothing but the quote
    CHECK(info::find(store, plan.haul.to)->price[plan.haul.good] < quoted);
    CHECK(info::find(w.authority.stores[at(plan.haul.to)], third)->time == 0);
    board::report(w, s.carrier, plan.haul.to);
    CHECK(info::find(w.authority.stores[at(plan.haul.to)], third)->time == kDay);
}

TEST_CASE("what a planet can't afford waits in the Authority's depot, and the Authority learns from what its loads fetch (MSN-7)") {
    Scene s = scene(59);
    World& w = s.w;
    const merchant::Plan plan = merchant::best_trip(w, w.characters[at(s.carrier)], kNone);
    REQUIRE(plan.haul.to != kNone);
    const Good good = plan.haul.good;
    const Id to = plan.haul.to;
    CHECK(board::slip(w) == doctest::Approx(w.config.board.first_slip));
    REQUIRE(board::take(w, s.carrier, plan.haul, nullptr));
    const double load = w.characters[at(s.carrier)].cargo_qty;
    Planet& there = w.planets[at(to)];
    there.treasury = -1e9;  // no credit left
    land(w, s.carrier, to);
    board::deliver(w, s.carrier, nullptr);
    CHECK(w.characters[at(s.carrier)].wealth > 0);  // paid all the same
    CHECK(w.authority.depots[at(to)][good] == doctest::Approx(load));
    const double wary = board::slip(w);
    CHECK(wary > w.config.board.first_slip);
    // The planet can pay again. A merchant sees a market that buys; the Authority, told of
    // its own goods waiting there, sends no more until they're sold.
    there.treasury = 1e9;
    Facts seen;
    info::observe_market(w, seen, to);
    CHECK((info::find(seen, to)->refuses >> good & 1u) == 0);
    CHECK((info::find(seen, to)->depot >> good & 1u) == 1);
    const Id next = chars::spawn(w, s.from);
    w.characters[at(next)].ships = {ships::variant(w.map, w.characters[at(next)].culture, ShipClass::Freighter, 1)};
    w.characters[at(next)].wealth = 0;
    info::observe_market(w, w.authority.stores[at(s.from)], to);
    const merchant::Plan shut = merchant::best_trip(w, w.characters[at(next)], kNone);
    CHECK((shut.haul.to != to || shut.haul.good != good));
    w.characters[at(next)].wealth = 1e5;
    w.characters[at(next)].facts = seen;
    const merchant::Plan own = merchant::best_trip(w, w.characters[at(next)], kNone);
    CHECK(own.haul.to == kNone);
    REQUIRE(own.stops.size() == 2);
    CHECK(own.stops[0].buy == good);
    CHECK(own.stops[1].planet == to);
    const double before = money(w), treasury = w.authority.treasury;
    board::daily(w);
    CHECK(w.authority.depots[at(to)][good] == 0);
    CHECK(w.authority.treasury > treasury);
    CHECK(money(w) == doctest::Approx(before));
    CHECK(board::slip(w) < wary);
    info::observe_market(w, seen, to);
    CHECK((info::find(seen, to)->depot >> good & 1u) == 0);
    info::observe_market(w, w.authority.stores[at(s.from)], to);
    w.characters[at(next)].wealth = 0;
    const merchant::Plan open = merchant::best_trip(w, w.characters[at(next)], kNone);
    CHECK(open.haul.to == to);
    CHECK(open.haul.good == good);
}

TEST_CASE("a load lost with the ships is the Authority's loss; one kept past its deadline is bought at cost (MSN-3, MSN-7)") {
    Scene s = scene(53);
    World& w = s.w;
    const merchant::Plan plan = merchant::best_trip(w, w.characters[at(s.carrier)], kNone);
    REQUIRE(plan.haul.to != kNone);
    merchant::start(w, s.carrier, plan, nullptr);
    REQUIRE(board::hauling(w, w.characters[at(s.carrier)]));
    Scene late = s;
    const double wealth = w.characters[at(s.carrier)].wealth, treasury = w.authority.treasury;
    std::vector<Id> side{s.carrier};
    double carried = 0;
    w.config.combat.pod_death_p = 0;
    combat::destroy(w, side, 1e9, carried, nullptr);
    CHECK(w.ledger.hauls_failed == 1);
    CHECK(w.ledger.haul_lost > 0);
    CHECK(w.authority.treasury == doctest::Approx(treasury));
    CHECK(w.authority.at_sea == 0);
    CHECK(w.characters[at(s.carrier)].wealth == doctest::Approx(wealth));
    CHECK(w.characters[at(s.carrier)].authority_opinion < 0);

    World& v = late.w;
    Character& c = v.characters[at(late.carrier)];
    const double cost = c.cargo_cost, had = c.wealth, before = money(v);
    missions::fail(v, c.mission, nullptr);
    CHECK(c.mission == kNone);
    CHECK(c.cargo_qty > 0);  // its own now
    CHECK(v.ledger.haul_lost == 0);
    CHECK(c.wealth == doctest::Approx(had - cost));
    CHECK(money(v) == doctest::Approx(before));
}

TEST_CASE("a rush is for a carrier the Authority trusts, at a smaller cut; members of a faction's merchants carry none (MSN-3, MSN-7)") {
    Scene s = scene(54);
    World& w = s.w;
    // Only food pays, and only at the nearest planet, which is desperately short of it.
    Character& c = w.characters[at(s.carrier)];
    for (Planet& p : w.planets) p.stock[kFood] = market::reserve(w.config, p, kFood);
    w.planets[at(s.from)].stock[kFood] *= 4;
    w.planets[at(s.to)].stock[kFood] *= 0.2;
    w.config.board.rush_deadline = 3;  // any hull is fast enough here
    board::open(w);
    const merchant::Plan plain = merchant::best_trip(w, c, kNone);
    REQUIRE(plain.haul.to == s.to);
    CHECK(!plain.haul.rush);
    c.authority_opinion = w.config.board.rush_opinion;
    const merchant::Plan rush = merchant::best_trip(w, c, kNone);
    REQUIRE(rush.haul.to == s.to);
    CHECK(rush.haul.rush);
    CHECK(rush.haul.fee > plain.haul.fee);
    CHECK(merchant::best_trip(w, c, fealty::root_of(w, s.from)).haul.to == kNone);
    w.config.board.enabled = false;
    CHECK(merchant::best_trip(w, c, kNone).haul.to == kNone);
}

TEST_CASE("a haul runs through a save, and its record is used again (MSN-7, ARC-9)") {
    Scene s = scene(55);
    World& w = s.w;
    const merchant::Plan plan = merchant::best_trip(w, w.characters[at(s.carrier)], kNone);
    REQUIRE(plan.haul.to != kNone);
    merchant::start(w, s.carrier, plan, nullptr);
    World loaded = load_world(save_world(w));
    CHECK(state_hash(loaded) == state_hash(w));
    advance(w, 60 * kDay);
    advance(loaded, 60 * kDay);
    CHECK(state_hash(loaded) == state_hash(w));
    CHECK(w.ledger.hauls_done >= 1);
    const auto hauls = std::count_if(w.missions.begin(), w.missions.end(), [](const Mission& m) { return m.kind == MissionKind::Haul; });
    CHECK(hauls == 1);  // one carrier, one load at a time
}

TEST_CASE("a root's bounty is sized by the sector's risk, its hunt is patrol time, and its root owes the pay (MSN-6, MSN-10)") {
    Config cfg = quiet();
    cfg.hunt.named_share = 0;
    World w = new_world(cfg, 56);
    const Id p = 0;
    const Id sector = w.planets[at(p)].sector;
    missions::post_hunt(w, p, sector, 1.5, false, nullptr);
    const Id job = w.planets[at(p)].missions.back();
    CHECK(w.missions[at(job)].kills == 2);
    CHECK(w.missions[at(job)].base_pay == doctest::Approx(cfg.hunt.pay * 1.5 * 2));
    CHECK(missions::hunted(w, p, sector));
    const Id id = chars::spawn(w, p);
    Character& c = w.characters[at(id)];
    CHECK(!missions::qualifies(w, id, w.missions[at(job)]));  // too weak
    const Id gun = ships::variant(w.map, c.culture, ShipClass::Gunship, 3);
    c.ships = {gun, gun, gun};
    REQUIRE(missions::qualifies(w, id, w.missions[at(job)]));
    missions::take(w, id, job, nullptr);
    const double pay = w.missions[at(job)].pay;
    w.risk[at(sector)].risk = 2;
    World idle = w;  // the same world, with no one hunting
    idle.characters[at(id)].activity = Activity::Mission;
    const Time hunt = static_cast<Time>((cfg.hunt.days * 2 + 1) * kDay);
    advance(w, hunt);
    advance(idle, hunt);
    CHECK(w.risk[at(sector)].risk < idle.risk[at(sector)].risk);
    for (int d = 0; d < 30 && w.missions[at(job)].state == MissionState::Taken; ++d) advance(w, kHour);
    for (int d = 0; d < 60 && w.missions[at(job)].state == MissionState::Taken; ++d) advance(w, kDay);
    REQUIRE(w.missions[at(job)].state == MissionState::Done);
    CHECK(w.ledger.hunt_kills == 2);
    CHECK(w.ledger.battles == 0);    // nothing real was fought
    CHECK(w.ledger.raids == 0);
    CHECK(w.ledger.hunt_pay == doctest::Approx(pay));
    CHECK(w.ledger.bounties_owed == doctest::Approx(pay));
}

TEST_CASE("a hunter that meets its match loses its ships and the bounty (MSN-3, MSN-10, MIL-13)") {
    Config cfg = quiet();
    cfg.combat.pod_death_p = 0;
    World w = new_world(cfg, 57);
    const Id p = 0;
    missions::post_hunt(w, p, w.planets[at(p)].sector, 1, false, nullptr);
    const Id job = w.planets[at(p)].missions.back();
    const Id id = chars::spawn(w, p);
    w.characters[at(id)].ships = {ships::variant(w.map, w.characters[at(id)].culture, ShipClass::Gunship, 1)};
    w.characters[at(id)].risk = 1;
    missions::take(w, id, job, nullptr);
    w.missions[at(job)].power = 1e4;
    advance(w, 60 * kDay);
    CHECK(w.missions[at(job)].state == MissionState::Failed);
    CHECK(w.ledger.hunts_failed == 1);
    CHECK(w.ledger.hunt_kills == 0);
    CHECK(w.ledger.pods == 1);
}

TEST_CASE("the Authority posts bounties only where no lawful planet is, and not out of the board's capital (MSN-7, MSN-10)") {
    World w = new_world(quiet(), 58);
    const Id held = w.planets[0].sector;
    Id wild = kNone;
    for (Id s = 0; s < static_cast<Id>(w.map.sectors.size()) && wild == kNone; ++s) {
        const Sector& sec = w.map.sectors[at(s)];
        if (sec.system != kNone) continue;
        for (const Planet& p : w.planets) {
            if (std::hypot(p.x - sec.x, p.y - sec.y) < w.config.hunt.range) wild = s;
        }
    }
    REQUIRE(wild != kNone);
    w.risk[at(held)].risk = w.risk[at(wild)].risk = 2;
    w.authority.treasury = w.config.board.capital;
    authority::weekly(w, nullptr);
    CHECK(w.ledger.hunts_posted[1] == 0);
    CHECK(w.ledger.authority_contracts == 0);
    w.authority.treasury = 1e7;
    authority::weekly(w, nullptr);
    CHECK(w.ledger.hunts_posted[1] == 1);
    const auto job = std::find_if(w.missions.begin(), w.missions.end(), [](const Mission& m) { return m.kind == MissionKind::Hunt; });
    REQUIRE(job != w.missions.end());
    CHECK(job->sector == wild);
    CHECK(job->authority);
    authority::weekly(w, nullptr);
    CHECK(w.ledger.hunts_posted[1] == 1);  // one at a time
}
