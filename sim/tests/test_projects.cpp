#include <doctest.h>

#include <algorithm>
#include <cmath>

#include "chars/characters.hpp"
#include "chars/missions.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "economy/economy.hpp"
#include "economy/projects.hpp"
#include "info/facts.hpp"
#include "lattice/market.hpp"
#include "lattice/save.hpp"
#include "lattice/world.hpp"
#include "trade/merchants.hpp"
#include "war/combat.hpp"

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
    c.civil.revolt = 0;
    c.order.trigger_fill = 0;
    return c;
}

void know_all(World& w, Id planet) {
    Facts& f = info::planet_facts(w, planet);
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) info::observe_market(w, f, q);
}

Id neighbour(const World& w, Id p) {
    Id best = kNone;
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        if (q != p && (best == kNone || w.derived.travel(p, q) < w.derived.travel(p, best))) best = q;
    }
    return best;
}

}  // namespace

TEST_CASE("a project goes on at the free rate, and up to ten times it with parts (PRD-21)") {
    World w = new_world(quiet(), 5);
    const auto& c = w.config.project;
    Planet& p = w.planets[0];
    p.population = 1000;
    p.levels = {};
    CHECK(projects::needed(w.config, p, Project::Industry) == doctest::Approx(c.first_days));
    p.levels[2] = 2;
    CHECK(projects::needed(w.config, p, Project::Industry) == doctest::Approx(c.first_days * c.step * c.step));
    p.population = 3000;  // more to do on a bigger planet, but not for its defences
    CHECK(projects::needed(w.config, p, Project::Industry) == doctest::Approx(3 * c.first_days * c.step * c.step));
    // Those go up in a straight line, from a first level that's quick to build.
    CHECK(projects::needed(w.config, p, Project::Stations) == doctest::Approx(c.defence_first));
    p.levels[0] = 4;
    CHECK(projects::needed(w.config, p, Project::Stations) == doctest::Approx(c.defence_first + 4 * c.defence_step));
    p.levels[0] = 0;
    CHECK(c.defence_first < c.first_days / 2);

    p.project = Project::Stations;
    p.work = p.project_budget = 0;
    projects::day(w, 0, nullptr);
    CHECK(p.work == doctest::Approx(1));
    p.project_budget = 1e9;
    p.treasury = 1e9;
    p.stock[kParts] = 1e9;
    const double money = p.treasury + p.citizens;
    projects::day(w, 0, nullptr);
    CHECK(p.work == doctest::Approx(1 + c.max_speed));
    CHECK(1e9 - p.stock[kParts] == doctest::Approx((c.max_speed - 1) * c.parts));
    CHECK(p.treasury + p.citizens == doctest::Approx(money));  // bought at home
    p.siege = 0;
    projects::day(w, 0, nullptr);
    CHECK(p.work == doctest::Approx(1 + c.max_speed));  // nothing under siege
    p.siege = kNone;
    p.work = c.defence_first;
    projects::day(w, 0, nullptr);
    CHECK(p.levels[0] == 1);
    CHECK(p.project == Project::None);
    CHECK(w.ledger.projects_done == 1);
}

TEST_CASE("industry raises productivity, and public works the joy of the same luxuries (PRD-21)") {
    World w = new_world(quiet(), 5);
    for (Planet& p : w.planets) p.project = Project::None;
    World built = w;
    built.planets[0].levels[2] = 5;
    economy::planet_day(w, 0);
    economy::planet_day(built, 0);
    CHECK(built.planets[0].productivity == doctest::Approx(w.planets[0].productivity * (1 + 5 * w.config.project.industry)));
    World shown = w;
    shown.planets[0].levels[3] = 10;
    for (Good g : kLuxuries) shown.planets[0].stock[g] = w.planets[0].stock[g];
    for (int d = 0; d < 30; ++d) economy::planet_day(w, 0), economy::planet_day(shown, 0);
    REQUIRE(w.planets[0].joy > 0);
    CHECK(shown.planets[0].happiness > w.planets[0].happiness);
}

TEST_CASE("a new capability adds less the better a planet is at a good, up to a ceiling, and never raw extraction (PRD-21)") {
    World w = new_world(quiet(), 5);
    const Config& c = w.config;
    CHECK(projects::trained(c, 0.2) == doctest::Approx(0.2 + c.project.train));
    CHECK(projects::trained(c, 0.4) == doctest::Approx(0.4 + c.project.train / 2));
    CHECK(projects::trained(c, 0.6) == doctest::Approx(0.6));
    CHECK(projects::trained(c, 0.9) == doctest::Approx(0.9));
    double e = 0.2;
    for (int i = 0; i < 100; ++i) e = projects::trained(c, e);
    CHECK(e <= c.project.train_max);
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        know_all(w, p);
        const projects::Training t = projects::best_training(w, p);
        if (t.good == kGoodCount) continue;
        CHECK(!market::recipe(c, t.good).empty());
        CHECK(!market::mined(c, t.good));
    }
    // Built, it makes the good it couldn't.
    Planet& p = w.planets[0];
    Good learn = kGoodCount;
    for (int g = 0; g < kLawfulGoodCount; ++g) {
        const auto good = static_cast<Good>(g);
        if (!market::recipe(c, good).empty() && !market::from_inputs(c, p, good) && !market::mined(c, good)) learn = good;
    }
    REQUIRE(learn != kGoodCount);
    const double before = std::max(market::efficiency(c, p, learn), c.prod.eff_floor);
    p.project = Project::Capability;
    p.project_good = learn;
    p.work = 1e9;
    projects::day(w, 0, nullptr);
    CHECK(p.trained[learn] > 0);
    CHECK(market::from_inputs(c, p, learn));
    CHECK(market::efficiency(c, p, learn) == doctest::Approx(projects::trained(c, before)));
}

TEST_CASE("people leave an unhappy planet by ship, with their money, and land where they were going (MSN-16)") {
    World w = new_world(quiet(), 5);
    const Id to = neighbour(w, 0);
    for (Planet& p : w.planets) p.happiness = -0.5, p.population = 500;
    w.planets[at(to)].happiness = 0.9;
    know_all(w, 0);
    Planet& p = w.planets[0];
    p.happiness = 0.5;
    missions::post_passengers(w, 0, nullptr);
    CHECK(p.waiting == 0);  // content: nobody leaves
    p.happiness = -1;
    p.citizens = 1000;
    missions::post_passengers(w, 0, nullptr);
    CHECK(p.waiting > 0);
    Id run = kNone;
    for (Id m : p.missions) {
        if (w.missions[at(m)].kind == MissionKind::Passenger) run = m;
    }
    REQUIRE(run != kNone);
    CHECK(w.missions[at(run)].target == to);
    // Its time is by the quickest way there, as its fare is, and it's no rush until late on (MSN-3).
    Mission r = w.missions[at(run)];
    CHECK(missions::time_allowed(w, r) == doctest::Approx(w.config.mission.deadline_mult * std::max(1.0, std::min(w.derived.travel(0, to), w.derived.travel(0, to, false)))));
    r.posted = w.now - 60, r.expires = w.now + 40;
    CHECK_FALSE(missions::rushed(w, r));
    r.posted = w.now - 85, r.expires = w.now + 15;
    CHECK(missions::rushed(w, r));
    const Id id = chars::spawn(w, 0);
    w.characters[at(id)].ships = {ships::variant(w.map, w.characters[at(id)].culture, ShipClass::Freighter)};
    REQUIRE(missions::qualifies(w, id, w.missions[at(run)]));

    const double held = economy::money_held(w), people = p.population, there = w.planets[at(to)].population;
    World lost = w;
    missions::take(w, id, run, nullptr);
    const double gone = people - w.planets[0].population;
    REQUIRE(gone > 0);
    CHECK(w.planets[0].citizens == doctest::Approx(1000 * (1 - gone / people)));
    CHECK(economy::money_held(w) == doctest::Approx(held));
    w.characters[at(id)].planet = to;
    missions::arrived(w, id, nullptr);
    CHECK(w.planets[at(to)].population == doctest::Approx(there + gone));
    CHECK(w.ledger.migrants == doctest::Approx(gone));
    CHECK(economy::money_held(w) == doctest::Approx(held + w.ledger.passenger_fares));

    // Lost with the ship.
    missions::take(lost, id, run, nullptr);
    missions::fail(lost, run, nullptr, true);
    CHECK(lost.ledger.migrants_lost == doctest::Approx(gone));
    CHECK(lost.planets[0].population == doctest::Approx(people - gone));
    CHECK(lost.ledger.in_transit == doctest::Approx(0));
}

namespace {

// A planet with a trading house and a glut of food, a hungry neighbour with a glut of
// parts, and a freighter in port.
struct Trade {
    World w;
    Id to = kNone, captain = kNone, run = kNone;
};

Trade trade() {
    Trade t{.w = new_world(quiet(), 5)};
    World& w = t.w;
    t.to = neighbour(w, 0);
    for (Planet& p : w.planets) {
        p.treasury = p.citizens = 1e6;
        for (int g = 0; g < kLawfulGoodCount; ++g) p.stock[at(g)] = market::reserve(w.config, p, static_cast<Good>(g));
    }
    Planet &home = w.planets[0], &there = w.planets[at(t.to)];
    home.stock[kFood] *= 6;
    there.stock[kFood] *= 0.1;
    home.stock[kParts] *= 0.1;
    there.stock[kParts] = 6 * std::max(there.stock[kParts], 1000.0);
    know_all(w, 0);
    t.captain = chars::spawn(w, 0);
    Character& c = w.characters[at(t.captain)];
    c.ships = {ships::variant(w.map, c.culture, ShipClass::Freighter)};
    c.cargo_qty = 0;
    c.mission = kNone;
    return t;
}

}  // namespace

TEST_CASE("a trading house sends a captain out with its treasury's goods and brings back what home lacks (TRD-20)") {
    Trade t = trade();
    World& w = t.w;
    Planet& home = w.planets[0];
    home.levels[at(static_cast<Id>(Project::House))] = 0;
    missions::post_charter(w, 0, nullptr);
    CHECK(home.charters == 0);  // no house, no charters
    home.levels[at(static_cast<Id>(Project::House))] = 1;
    missions::post_charter(w, 0, nullptr);
    missions::post_charter(w, 0, nullptr);
    CHECK(home.charters == 1);  // one at a time a level
    for (Id m : home.missions) {
        if (w.missions[at(m)].kind == MissionKind::Charter) t.run = m;
    }
    REQUIRE(t.run != kNone);
    const Mission plan = w.missions[at(t.run)];
    REQUIRE(missions::qualifies(w, t.captain, plan));
    // It's all one to the house how the load gets there, and there's time to take it through open space (TRD-18).
    CHECK(missions::trip_days(w, plan) >= 2 * std::min(w.derived.travel(0, plan.target, false), 1e6) * (1 - 1e-9));
    const double held = economy::money_held(w), treasury = home.treasury, food = home.stock[kFood];
    World lost = w;

    missions::take(w, t.captain, t.run, nullptr);
    Character& c = w.characters[at(t.captain)];
    REQUIRE(c.mission == t.run);
    CHECK(home.treasury < treasury);
    if (plan.good == kFood) CHECK(home.stock[kFood] >= market::reserve(w.config, home, kFood) - 1e-6);  // never what its people need
    CHECK(home.stock[kFood] <= food);
    CHECK(economy::money_held(w) == doctest::Approx(held));
    c.planet = plan.target;
    c.route.clear();
    missions::arrived(w, t.captain, nullptr);
    CHECK(economy::money_held(w) == doctest::Approx(held));
    c.planet = 0;
    c.route.clear();
    missions::arrived(w, t.captain, nullptr);
    CHECK(w.missions[at(t.run)].state == MissionState::Done);
    CHECK(home.charters == 0);
    CHECK(c.cargo_qty == 0);
    CHECK(w.ledger.charters_done == 1);
    CHECK(w.ledger.charter_fees > 0);
    CHECK(w.ledger.charter_profit > 0);
    // Its own market's tax on the house's trades comes back to it besides.
    CHECK(home.treasury - treasury >= w.ledger.charter_profit - 1e-6);
    CHECK(w.ledger.in_transit == doctest::Approx(0));
    CHECK(economy::money_held(w) == doctest::Approx(held));

    // The ship lost, the house bears it, and may send another.
    missions::take(lost, t.captain, t.run, nullptr);
    const double out = treasury - lost.planets[0].treasury;
    missions::fail(lost, t.run, nullptr, true);
    CHECK(lost.ledger.charter_profit <= -out + 1e-6);
    CHECK(lost.ledger.charter_profit > -1.2 * out);
    CHECK(lost.planets[0].charters == 0);
    CHECK(lost.ledger.in_transit == doctest::Approx(0));
}

TEST_CASE("a busy world keeps its books: charters counted, money accounted for, saves identical (PRD-21, TRD-20, MSN-16, ARC-9)") {
    Config c;
    c.project.first_days = 10;  // so houses and levels come quickly
    World w = new_world(c, 12);
    for (Planet& p : w.planets) p.levels[at(static_cast<Id>(Project::House))] = 1;
    advance(w, 120 * kDay);
    CHECK(w.ledger.projects_done > 0);
    std::vector<std::int32_t> out(w.planets.size(), 0);
    double aboard = 0;
    for (const Mission& m : w.missions) {
        const bool live = m.state == MissionState::Open || m.state == MissionState::Taken;
        if (live && m.kind == MissionKind::Charter) ++out[at(m.at)];
        if (!live) CHECK(m.purse == 0);
        aboard += m.purse;
    }
    CHECK(aboard >= 0);
    for (std::size_t p = 0; p < out.size(); ++p) CHECK(w.planets[p].charters == out[p]);
    for (const Planet& p : w.planets) {
        CHECK(p.treasury >= 0);
        CHECK(p.citizens >= 0);
        CHECK(p.waiting >= 0);
        CHECK(p.population > 0);
        for (double s : p.stock) CHECK(s >= -1e-6);
    }
    World copy = load_world(save_world(w));
    CHECK(state_hash(copy) == state_hash(w));
    advance(w, 20 * kDay);
    advance(copy, 20 * kDay);
    CHECK(state_hash(copy) == state_hash(w));
}
