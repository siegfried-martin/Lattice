#include <doctest.h>

#include <cmath>

#include <algorithm>
#include <tuple>
#include <utility>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/missions.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "economy/economy.hpp"
#include "helpers.hpp"
#include "info/facts.hpp"
#include "lattice/market.hpp"
#include "pirates/pirates.hpp"
#include "pirates/smuggling.hpp"
#include "pirates/suspicion.hpp"
#include "politics/budget.hpp"
#include "politics/opinion.hpp"
#include "politics/authority.hpp"
#include "politics/fealty.hpp"
#include "politics/governor.hpp"
#include "trade/merchants.hpp"
#include "war/armies.hpp"
#include "war/combat.hpp"
#include "war/diplomacy.hpp"
#include "politics/civil.hpp"
#include "war/defences.hpp"
#include "war/encounters.hpp"
#include "war/risk.hpp"

using namespace lattice;
using test::gun;
using test::gun1;
using test::gun2;
using test::gun3;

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
    c.civil.revolt = 0;  // governors turn only where a test makes them
    return c;
}

// A planet with vassals.
Id liege_planet(const World& w) {
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (!fealty::vassals(w, p).empty() && w.planets[at(p)].liege != kNone) return p;
    }
    return kNone;
}

// A sworn planet with no vassals.
Id leaf_planet(const World& w) {
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (fealty::vassals(w, p).empty() && w.planets[at(p)].liege != kNone) return p;
    }
    return kNone;
}

Id armed(World& w, Id planet, int ships_n, int tier) {
    const Id id = chars::spawn(w, planet);
    Character& c = w.characters[at(id)];
    c.ships.assign(static_cast<std::size_t>(ships_n), ships::variant(w.map, c.culture, gun(tier)));
    return id;
}

}  // namespace

TEST_CASE("a planet that turns pirate leaves its faction and makes contraband (ECO-13, PIR-3)") {
    World w = new_world(quiet(), 91);
    const Id p = leaf_planet(w);
    REQUIRE(p != kNone);
    Planet& planet = w.planets[at(p)];
    planet.project = Project::Industry;
    const double lawful_costs = economy::monthly_costs(w.config, planet);
    pirates::flip(w, p, nullptr);
    REQUIRE(planet.pirate);
    CHECK(planet.project == Project::None);  // it builds only defences now (MIL-25)
    CHECK(planet.liege == kNone);
    CHECK(market::efficiency(w.config, planet, kStims) > 0);  // it makes contraband
    CHECK(planet.labour[kStims] > 0);
    for (Good g : kLuxuries) CHECK(planet.labour[g] == 0);   // and no luxuries
    CHECK(economy::monthly_costs(w.config, planet) == doctest::Approx(lawful_costs * w.config.pirate.cost_mult));
    CHECK(market::reserve(w.config, planet, kStims) > 0);  // a pirate market holds contraband
    CHECK(w.characters[at(planet.governor)].pirate);
    CHECK(chars::faction_of(w, w.characters[at(planet.governor)]) == kPirates);
    // No dues for a pirate planet (ECO-14).
    const double before = planet.treasury, dues = w.ledger.dues;
    governor::monthly(w, p, nullptr);
    CHECK(w.ledger.dues == dues);
    CHECK(planet.treasury <= before);
}

TEST_CASE("a lord that breaks away takes its branch, at war with its old faction (FAC-20)") {
    World w = new_world(quiet(), 91);
    const Id p = liege_planet(w);
    REQUIRE(p != kNone);
    const std::vector<Id> below = fealty::vassals(w, p);
    const Id old_root = fealty::root_of(w, p);
    pirates::secede(w, p, nullptr);
    CHECK(!w.planets[at(p)].pirate);
    CHECK(w.planets[at(p)].liege == kNone);
    for (Id v : below) CHECK(fealty::root_of(w, v) == p);
    CHECK(diplomacy::at_war(w, p, old_root));
    CHECK(w.ledger.secessions == 1);
}

TEST_CASE("starvation makes a population unhappy (PRD-2, PRD-4)") {
    World w = new_world(quiet(), 92);
    const Config& c = w.config;
    const Id p = leaf_planet(w);
    REQUIRE(p != kNone);
    Planet& planet = w.planets[at(p)];
    planet.happiness = 0;
    planet.treasury = 0;
    for (Good g : kLifeSupport) planet.stock[g] = 0;
    for (Good g : kLuxuries) planet.stock[g] = 0;  // nothing to soften it
    planet.productivity = 0;                        // and nothing made today
    economy::planet_day(w, p);
    CHECK(planet.happiness < (c.happy.base - c.happy.hunger * 0.5) / c.happy.settle_days);
}

TEST_CASE("low order brings revolt, likelier the lower it is; happiness has no say (ECO-13, PRD-22)") {
    World w = new_world(quiet(), 92);
    w.config.civil.revolt = 0.2;
    const Config& c = w.config;
    CHECK(civil::revolt_chance(c, 1) == 0);
    CHECK(civil::revolt_chance(c, c.civil.revolt_below) == 0);
    CHECK(civil::revolt_chance(c, 0.2) > 0);
    CHECK(civil::revolt_chance(c, 0.1) > civil::revolt_chance(c, 0.2));
    CHECK(civil::revolt_chance(c, 0) == doctest::Approx(c.civil.revolt));
    const Id p = leaf_planet(w);
    REQUIRE(p != kNone);
    w.now = (c.gen.warmup_days + 1) * kDay;
    Planet& planet = w.planets[at(p)];
    const Id root = fealty::root_of(w, p);
    w.characters[at(planet.governor)].ships.clear();  // nothing to keep order with
    planet.happiness = -5;  // misery alone does nothing
    planet.order = 0.9;
    for (int week = 0; week < 200; ++week) civil::check_revolt(w, p, nullptr);
    CHECK(planet.liege != kNone);
    // No pirates about: it breaks away, at war with its old faction.
    planet.happiness = 1;
    planet.order = 0;
    for (int week = 0; week < 200 && planet.liege != kNone; ++week) civil::check_revolt(w, p, nullptr);
    CHECK(planet.liege == kNone);
    CHECK(!planet.pirate);
    CHECK(diplomacy::at_war(w, p, root));
    CHECK(w.ledger.revolts == 1);
    // A capital has no one to break away from.
    for (int week = 0; week < 200; ++week) civil::check_revolt(w, p, nullptr);
    CHECK(w.ledger.revolts == 1);
}

TEST_CASE("a garrison strong enough for its people stops a revolt, and a weaker one makes it rarer (ECO-13, PRD-22)") {
    World w = new_world(quiet(), 92);
    w.config.civil.revolt = 1;
    const Config& c = w.config;
    const Id p = leaf_planet(w);
    REQUIRE(p != kNone);
    w.now = (c.gen.warmup_days + 1) * kDay;
    Planet& planet = w.planets[at(p)];
    const double needed = c.civil.garrison * planet.population / 1000;
    CHECK(civil::unguarded(c, planet, 0) == 1);
    CHECK(civil::unguarded(c, planet, needed / 2) == doctest::Approx(0.5));
    CHECK(civil::unguarded(c, planet, needed) == 0);
    Character& gov = w.characters[at(planet.governor)];
    const Id hull = ships::variant(w.map, gov.culture, gun3);
    gov.ships.assign(200, hull);
    REQUIRE(ships::fleet(w, gov).combat > needed);
    planet.order = 0;
    for (int week = 0; week < 50; ++week) civil::check_revolt(w, p, nullptr);
    CHECK(planet.liege != kNone);
    // A commander is worth more to a planet on the edge.
    w.config.value.invade_months = 12;
    planet.income_avg = 1e4;
    const double edge = civil::guard_worth(w, p, 0, needed / 4);
    planet.order = 0.9;
    CHECK(civil::guard_worth(w, p, 0, needed / 4) < edge);
    planet.order = 0;
    gov.ships.clear();
    civil::check_revolt(w, p, nullptr);
    CHECK(planet.liege == kNone);
}

TEST_CASE("in pirate country a planet in revolt turns pirate, and one with vassals still breaks away (ECO-13, enclave round)") {
    for (const bool lord : {false, true}) {
        World w = new_world(quiet(), 92);
        w.config.civil.revolt = 1;
        const Id p = lord ? liege_planet(w) : leaf_planet(w);
        REQUIRE(p != kNone);
        w.now = (w.config.gen.warmup_days + 1) * kDay;
        Planet& planet = w.planets[at(p)];
        CHECK(!pirates::pirate_country(w, p));
        const Id root = fealty::root_of(w, p);
        for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
            if (q != p && q != root && w.planets[at(q)].liege != p) w.planets[at(q)].pirate = true;
        }
        REQUIRE(pirates::pirate_country(w, p));
        planet.order = 0;
        w.characters[at(planet.governor)].ships.clear();
        civil::check_revolt(w, p, nullptr);
        CHECK(planet.pirate == !lord);
        CHECK(planet.liege == kNone);
    }
}

TEST_CASE("order falls with danger, contraband, enemies, crowding and a big faction, and rises with fleets, defences, a leader of its culture and its constabulary (PRD-22)") {
    World w = new_world(quiet(), 92);
    Config& c = w.config;
    const Id p = leaf_planet(w);
    REQUIRE(p != kNone);
    Planet& planet = w.planets[at(p)];
    const Id root = fealty::root_of(w, p);
    const auto target = [&] { return civil::causes(w, p).sum; };
    const double before = target();
    w.risk[at(planet.sector)].risk = 2;
    const double risky = target();
    CHECK(risky < before);
    planet.contraband_avg = 0.05;
    CHECK(target() == doctest::Approx(risky - c.civil.contraband * 0.05));
    planet.contraband_avg = 0;
    w.risk[at(planet.sector)].risk = 0;
    const double calm = target();
    // Every planet its faction holds past size_free counts.
    const auto n = static_cast<double>(fealty::faction_planets(w, root).size());
    c.civil.size_free = 0;
    CHECK(civil::causes(w, p).size == doctest::Approx(-c.civil.size * n));
    c.civil.size_free = n;
    CHECK(civil::causes(w, p).size == 0);
    // Defences, either way.
    planet.stations = planet.defence = 0;
    CHECK(civil::causes(w, p).defence == doctest::Approx(-c.civil.defence));
    planet.stations = 1e9;
    CHECK(civil::causes(w, p).defence == doctest::Approx(c.civil.defence).epsilon(0.01));
    planet.stations = defences::full_stations(w, p);
    // A leader of its culture.
    Character& leader = w.characters[at(w.planets[at(root)].governor)];
    leader.culture = planet.region;
    CHECK(civil::causes(w, p).culture == doctest::Approx(c.civil.culture));
    leader.culture = planet.region + 1;
    CHECK(civil::causes(w, p).culture == 0);
    // A fleet there, and only there.
    Character& gov = w.characters[at(planet.governor)];
    gov.ships.clear();
    CHECK(civil::causes(w, p).fleet == 0);
    gov.ships.assign(4, ships::variant(w.map, gov.culture, gun2));
    CHECK(civil::causes(w, p).fleet > 0);
    gov.planet = root;
    CHECK(civil::causes(w, p).fleet == 0);
    gov.planet = p;
    ++planet.levels[at(static_cast<Id>(Project::Constabulary))];
    CHECK(civil::causes(w, p).works == doctest::Approx(c.project.constabulary));
    // An enemy near.
    const Id other = [&] {
        for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
            const Id r = fealty::root_of(w, q);
            if (r != root && w.derived.travel(p, q) <= c.dip.border_days) return r;
        }
        return kNone;
    }();
    REQUIRE(other != kNone);
    CHECK(civil::causes(w, p).enemies == 0);
    diplomacy::declare_war(w, root, other, nullptr);
    CHECK(civil::causes(w, p).enemies == doctest::Approx(-c.civil.enemies));
    CHECK(calm > risky);
}

TEST_CASE("production follows order down to a floor that still feeds the planet, and a capture shakes it (PRD-22, FAC-10)") {
    World w = new_world(quiet(), 92);
    const Config& c = w.config;
    Planet& p = w.planets[0];
    p.happiness = 0;
    p.levels = {};
    CHECK(civil::output(c, p, 0.9) == doctest::Approx(0.9));
    CHECK(civil::output(c, p, 0.1) == c.civil.floor);
    p.happiness = -10;
    CHECK(civil::output(c, p, 0) == c.civil.floor);
    // With no gift for any of them, making its food, water and oxygen takes less than all its labour.
    double labour = 0;
    for (Good g : kLifeSupport) labour += c.goods[g].consumption / (c.prod.labour_per_capita * c.goods[g].yield * c.prod.eff_floor);
    CHECK(labour / c.civil.floor < 1);
    // It settles toward its target.
    p.order = 0.2;
    const double goal = civil::causes(w, 0).target;
    civil::day(w, 0);
    CHECK(p.order == doctest::Approx(0.2 + (goal - 0.2) / c.civil.settle_days));
}

TEST_CASE("unnamed pirates take a lone freighter's cargo home and leave the risk alone; an escort drives them off (PIR-20)") {
    for (const bool escorted : {false, true}) {
        CAPTURE(escorted);
        World w = new_world(quiet(), 98);
        Id far = kNone;
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
            if (w.planets[at(p)].system != w.planets[0].system) far = p;
        }
        w.config.risk.slip = 1e-9;  // to the end
        w.config.pirate.range_days = 1000;
        const Id merchant = chars::spawn(w, 0), guard = armed(w, 0, 8, 3);
        const Id culture = w.characters[at(merchant)].culture;
        w.characters[at(merchant)].ships = {ships::variant(w.map, culture, ShipClass::Freighter)};
        if (const Id g = w.planets[0].group; g != kNone && w.map.groups[at(g)].node != kNone) w.gates[at(w.map.groups[at(g)].node)].dark = w.now;
        REQUIRE(move::travel_to(w, merchant, far));
        REQUIRE(move::travel_to(w, guard, far));
        Character& m = w.characters[at(merchant)];
        m.cargo_good = kMetals, m.cargo_qty = 10;
        if (escorted) m.escort = guard, w.characters[at(guard)].escorting = merchant, w.characters[at(guard)].activity = Activity::Escorting;
        w.planets[at(far)].pirate = true;
        const double before = w.planets[at(far)].stock[kMetals];
        const auto risks = w.risk;
        combat::ambush(w, merchant, escorted ? 3 : 1000, nullptr);
        CHECK(w.ledger.ambushes == 1);
        for (std::size_t s = 0; s < risks.size(); ++s) CHECK(w.risk[s].raids == risks[s].raids);
        if (escorted) {
            CHECK(w.ledger.ambushes_beaten == 1);
            CHECK(w.characters[at(merchant)].cargo_qty == 10);
        } else {
            CHECK(w.ledger.ambushes_lost == 1);
            CHECK(w.characters[at(merchant)].ships.empty());
            CHECK(w.planets[at(far)].stock[kMetals] == doctest::Approx(before + 10 * (1 - w.config.combat.cargo_destroyed)));
        }
    }
}

TEST_CASE("pirates spare whoever flies a run for them, however long it takes (PIR-10)") {
    World w = new_world(quiet(), 98);
    const Id raider = armed(w, 0, 3, 1), id = armed(w, 0, 1, 1);
    w.characters[at(raider)].pirate = true;
    Character& c = w.characters[at(id)];
    pirates::set_relation(w, c, w.config.pirel.accept);
    w.missions.push_back({.kind = MissionKind::Smuggle, .poster = w.planets[0].governor, .at = 0, .target = 0, .taker = id});
    c.mission = static_cast<Id>(w.missions.size() - 1);
    w.now += 20 * kDay;
    CHECK(pirates::relation(w, c) < 0);  // faded
    CHECK(!pirates::attacks(w, w.characters[at(raider)], c));
    c.mission = kNone;
    CHECK(pirates::attacks(w, w.characters[at(raider)], c));
}

TEST_CASE("the Authority looks once at contraband boarding the Lattice, and only at contraband (PIR-14)") {
    World w = new_world(quiet(), 103);
    w.config.sus.lattice = 1;
    const Id id = armed(w, 0, 1, 1);
    Character& c = w.characters[at(id)];
    c.stealth = 0;
    c.cargo_good = kMetals, c.cargo_qty = 10;
    CHECK(!suspicion::on_boarding(w, id, nullptr));
    CHECK(c.cargo_qty == 10);
    c.cargo_good = kStims;
    const double before = c.authority_opinion;
    CHECK(suspicion::on_boarding(w, id, nullptr));
    CHECK(c.cargo_qty == 0);
    CHECK(w.ledger.confiscated == 10);
    CHECK(c.authority_opinion < before);
    // A whole trip over it is one look.
    World v = new_world(quiet(), 103);
    v.config.sus.lattice = 1e-9;
    v.config.sus.detect = 0;
    Id far = kNone;
    double longest = 0;
    for (Id p = 1; p < static_cast<Id>(v.planets.size()); ++p) {
        if (v.derived.route(0, p).lattice > longest) longest = v.derived.route(0, p).lattice, far = p;
    }
    REQUIRE(far != kNone);
    const Id s = armed(v, 0, 1, 1);
    v.characters[at(s)].stealth = 0;
    v.characters[at(s)].cargo_good = kStims, v.characters[at(s)].cargo_qty = 10;
    REQUIRE(move::travel_to(v, s, far));
    const auto looks = v.ledger.inspections;
    while (v.characters[at(s)].last_planet != far) advance(v, kHour);  // it may set off again at once
    CHECK(v.ledger.inspections - looks == 2);  // the Lattice's, and the market's on landing
}

TEST_CASE("a bold independent merchant trades contraband from a pirate planet to the street; others don't (PIR-21)") {
    for (const double boldness : {0.9, 0.5}) {
        CAPTURE(boldness);
        Config c = quiet();
        c.sus.detect = 0, c.sus.lattice = 0;  // nobody looks
        World w = new_world(c, 104);
        Id haven = kNone;
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
            if (fealty::vassals(w, p).empty() && w.planets[at(p)].liege != kNone) haven = p;
        }
        pirates::flip(w, haven, nullptr);
        w.planets[at(haven)].stock[kStims] = 3 * market::reserve(c, w.planets[at(haven)], kStims);
        const Id id = chars::spawn(w, haven);
        Character& m = w.characters[at(id)];
        m.ships = {ships::variant(w.map, m.culture, ShipClass::Freighter)};
        m.risk = boldness;
        m.wealth = 1e5;
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) info::observe_market(w, m.facts, p);
        const merchant::Plan plan = merchant::best_trip(w, m, kNone);
        const bool contraband = !plan.stops.empty() && plan.stops[0].buy == kStims;
        CHECK(contraband == (boldness > c.pirate.smuggler_risk));
        if (!contraband) continue;
        const Id market = plan.stops[1].planet;
        merchant::start(w, id, plan, nullptr);
        CHECK(w.characters[at(id)].cargo_good == kStims);
        CHECK(pirates::spares(w, w.characters[at(id)]));
        CHECK(w.ledger.smuggled == 0);
        while (w.characters[at(id)].last_planet != market) advance(w, kHour);
        advance(w, kDay);
        CHECK(w.ledger.smuggled > 0);
        CHECK(w.ledger.merchant_runs == 1);
    }
}

TEST_CASE("people put contraband by, pay less the more they have, and use it bit by bit (PRD-6)") {
    World w = new_world(quiet(), 92);
    const Id p = leaf_planet(w);
    Planet& planet = w.planets[at(p)];
    planet.happiness = 0.3;
    planet.citizens = 1e12;
    const double room = market::street_room(w.config, planet), top = market::street_price(w.config, planet);
    CHECK(room == doctest::Approx(market::contraband_want(w.config, planet) * w.config.pirate.stash_days));
    CHECK(top == doctest::Approx(w.config.goods[kStims].base_price * w.config.pirate.contraband_price));
    const Id id = armed(w, p, 1, 1);
    Character& c = w.characters[at(id)];
    c.cargo_good = kStims, c.cargo_qty = room / 2;
    const double purse = planet.citizens, wealth = c.wealth;
    CHECK(smuggling::sell_to_population(w, id) == doctest::Approx(room / 2));
    CHECK(purse - planet.citizens == doctest::Approx(top * room / 2 * 0.75));  // the mean of the top price and half of it
    CHECK(c.wealth - wealth == doctest::Approx(purse - planet.citizens));
    CHECK(market::street_price(w.config, planet) == doctest::Approx(top / 2));
    // It won't go below its least.
    c.cargo_good = kStims, c.cargo_qty = room;
    smuggling::sell_to_population(w, id, top / 4);
    CHECK(market::street_price(w.config, planet) == doctest::Approx(top / 4));
    const double before = planet.stock[kStims], used = w.ledger.consumed[kStims];
    economy::planet_day(w, p);
    CHECK(planet.stock[kStims] == doctest::Approx(before * (1 - 1 / w.config.pirate.stash_days)));
    CHECK(w.ledger.consumed[kStims] - used == doctest::Approx(before - planet.stock[kStims]));
}

TEST_CASE("contraband builds a habit that raises demand and fades (PRD-6)") {
    World w = new_world(quiet(), 92);
    const Id p = leaf_planet(w);
    REQUIRE(p != kNone);
    Planet& planet = w.planets[at(p)];
    planet.happiness = 0.3;
    const double fresh = market::contraband_want(w.config, planet);
    for (int d = 0; d < 60; ++d) {
        planet.contraband_today = planet.population * w.config.goods[kStims].consumption;
        economy::planet_day(w, p);
    }
    const double used = planet.habit;
    CHECK(used > 0.2);
    CHECK(used < 0.5);
    planet.happiness = 0.3;
    CHECK(market::contraband_want(w.config, planet) / planet.population > fresh / planet.population);
    for (int d = 0; d < 180; ++d) economy::planet_day(w, p);
    CHECK(planet.habit == doctest::Approx(used * std::exp(-1.0)).epsilon(0.02));
}

TEST_CASE("starting pirate planets sit on the fringe with pirate commanders (GEN-8, GEN-9)") {
    Config c = quiet();
    c.gen.pirate_planets = 2;
    for (std::uint64_t seed = 1; seed <= 6; ++seed) {
        const World w = new_world(c, seed);
        int pirate_planets = 0;
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
            if (!w.planets[at(p)].pirate) continue;
            ++pirate_planets;
            CHECK(w.planets[at(p)].fringe);
            int crew = 0;
            for (Id k : w.characters[at(w.planets[at(p)].governor)].contracts) {
                const Contract& ct = w.contracts[at(k)];
                if (ct.kind == ContractKind::Service && ct.alive) {
                    ++crew;
                    CHECK(w.characters[at(ct.employee)].pirate);
                }
            }
            CHECK(crew == c.pirate.commanders);
        }
        CHECK(pirate_planets <= c.gen.pirate_planets);
    }
}

TEST_CASE("pirates stay off the Lattice, and pirate gates are shut to everyone (WLD-12, PIR-2)") {
    World w = new_world(quiet(), 92);
    // A pair a Lattice road apart whose way on is an interchange held by neither end.
    Id a = kNone, b = kNone, entry = kNone, holder = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && b == kNone; ++p) {
        for (Id q = 0; q < static_cast<Id>(w.planets.size()) && b == kNone; ++q) {
            if (w.derived.route(p, q).lattice <= 2) continue;
            for (const Leg& l : move::route_legs(w, p, q)) {
                if (l.kind != LegKind::Space || l.to_node == kNone || w.map.nodes[at(l.to_node)].group == kNone) continue;
                const Id h = w.map.groups[at(w.map.nodes[at(l.to_node)].group)].holder;
                if (h != p && h != q) a = p, b = q, entry = l.to_node, holder = h;
                break;
            }
        }
    }
    REQUIRE(b != kNone);
    for (const Leg& l : move::plan(w, kPirates, a, b)) CHECK(l.kind != LegKind::Lattice);
    // Make the holder of the first interchange on the way a pirate planet: lawful traffic
    // may not get on there.
    pirates::flip(w, holder, nullptr);
    for (const Leg& l : move::plan(w, kNone, a, b)) {
        if (l.kind == LegKind::Space) CHECK(l.to_node != entry);
    }
}

TEST_CASE("the pirate relation fades toward hostile; pirates spare those at neutral (PIR-9)") {
    World w = new_world(quiet(), 93);
    const Id x = armed(w, 0, 1, 1), y = armed(w, 0, 1, 1);
    Character& pirate = w.characters[at(x)];
    Character& other = w.characters[at(y)];
    pirate.pirate = true;
    CHECK(pirates::relation(w, other) == w.config.pirel.rest);
    CHECK(pirates::attacks(w, pirate, other));
    pirates::set_relation(w, other, w.config.pirel.accept);
    CHECK(!pirates::attacks(w, pirate, other));
    pirates::set_relation(w, other, 40);
    advance(w, 7 * kDay);
    const auto& r = w.config.pirel;
    CHECK(pirates::relation(w, other) == doctest::Approx(r.rest + (40 - r.rest) * (1 - r.fade)));
}

TEST_CASE("a broke commander who knows a pirate planet joins it (PIR-4)") {
    Config c = quiet();
    c.pirate.turn_all = true;
    c.steward.enabled = false;  // not taken on as a steward or a commander first (FAC-16, SYS-9)
    c.hire.range_days = 0;
    c.board.enabled = false;  // nor given a load to carry, which takes no money (MSN-7)
    World w = new_world(c, 95);
    Id haven = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].fringe && fealty::vassals(w, p).empty()) haven = p;
    }
    REQUIRE(haven != kNone);
    pirates::flip(w, haven, nullptr);
    Id start = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (!w.planets[at(p)].pirate && w.planets[at(p)].system != w.planets[at(haven)].system) start = p;
    }
    // Tier 2, so not the bottom rung, which looks for work in debt and would earn its way
    // out first (CHR-16).
    const Id id = armed(w, start, 1, 2);
    Character& ch = w.characters[at(id)];
    ch.wealth = -100;
    ch.activity = Activity::Exploring;
    pirates::observe(w, ch.facts, haven);
    advance(w, (c.chars.broke_days + 2) * kDay);
    REQUIRE((w.characters[at(id)].activity == Activity::Renouncing || w.characters[at(id)].pirate));
    advance(w, 200 * kDay);
    CHECK(w.characters[at(id)].pirate);
    CHECK(w.ledger.turned_pirate == 1);
    const Id k = contracts::held(w, id, ContractKind::Service);
    REQUIRE(k != kNone);
    CHECK(w.contracts[at(k)].employer == w.planets[at(haven)].governor);
}

TEST_CASE("a fallen commander turns pirate and its haven outfits it with a fleet (PIR-17)") {
    Config c = quiet();
    c.pirate.fall_p = 1;
    c.steward.enabled = false;
    c.hire.range_days = 0;
    World w = new_world(c, 94);
    Id haven = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].fringe && fealty::vassals(w, p).empty()) haven = p;
    }
    REQUIRE(haven != kNone);
    pirates::flip(w, haven, nullptr);
    w.planets[at(haven)].treasury = 1e7;
    Id start = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (!w.planets[at(p)].pirate && w.planets[at(p)].system != w.planets[at(haven)].system) start = p;
    }
    // Once worth 400k, now an advanced scout and a little cash: it has fallen, and isn't broke.
    const Id id = armed(w, start, 1, 1);
    const double came_with = ships::fleet(w, w.characters[at(id)]).combat;
    Character& ch = w.characters[at(id)];
    ch.risk = 1;
    ch.wealth = 10000;
    ch.peak_worth = 400000;
    ch.activity = Activity::Exploring;
    pirates::observe(w, ch.facts, haven);
    advance(w, 2 * kDay);
    REQUIRE((w.characters[at(id)].activity == Activity::Renouncing || w.characters[at(id)].pirate));
    CHECK(w.ledger.fallen_pirates == 1);
    advance(w, 200 * kDay);
    const Character& after = w.characters[at(id)];
    CHECK(after.pirate);
    CHECK(after.outfit == 0);
    CHECK(ships::fleet(w, after).combat > came_with);
    CHECK(w.ledger.pirate_outfits > 0);
    CHECK(w.ledger.pirate_outfits <= c.pirate.outfit * 400000);
}

TEST_CASE("with attack odds, a pirate picks prey it can beat (PIR-16)") {
    Config c = quiet();
    World w = new_world(c, 94);
    const Id planet = leaf_planet(w);
    REQUIRE(planet != kNone);
    const Id pirate = armed(w, planet, 1, 1);
    const Id weak = armed(w, planet, 1, 1);
    const Id strong = armed(w, planet, 3, 2);
    w.characters[at(pirate)].pirate = true;
    // Off, it attacks anyone below neutral; on, only what its own combat beats.
    CHECK(pirates::attacks(w, w.characters[at(pirate)], w.characters[at(strong)]));
    w.config.pirate.attack_odds = 1;
    CHECK(pirates::attacks(w, w.characters[at(pirate)], w.characters[at(weak)]));
    CHECK(!pirates::attacks(w, w.characters[at(pirate)], w.characters[at(strong)]));
}

TEST_CASE("a fall is weighed once and needs a peak worth falling from (PIR-17)") {
    Config c = quiet();
    c.pirate.fall_p = 0;  // never turns, so the weighing shows in the peak
    World w = new_world(c, 94);
    const Id planet = leaf_planet(w);
    REQUIRE(planet != kNone);
    const Id id = armed(w, planet, 1, 1);
    Character& ch = w.characters[at(id)];
    ch.wealth = 5000;
    const double worth = ch.wealth + ships::fleet(w, ch).value;
    // A small peak is never a fall: it only rises.
    ch.peak_worth = c.pirate.fall_min / 2;
    advance(w, kDay);
    CHECK(w.characters[at(id)].peak_worth == doctest::Approx(c.pirate.fall_min / 2));
    // From a big one it falls; weighed, what's left is the new peak.
    w.characters[at(id)].peak_worth = 10 * c.pirate.fall_min;
    advance(w, kDay);
    CHECK(w.characters[at(id)].peak_worth < 2 * worth);
    CHECK(w.ledger.fallen_pirates == 0);
    CHECK(!w.characters[at(id)].pirate);
}

namespace {

// A pirate planet with money, and a commander on its payroll with n gunboats.
std::pair<Id, Id> haven_with(World& w, int n) {
    Id haven = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].fringe && fealty::vassals(w, p).empty()) haven = p;
    }
    REQUIRE(haven != kNone);
    pirates::flip(w, haven, nullptr);
    w.planets[at(haven)].treasury = 5e6;
    w.planets[at(haven)].net_avg = 0;  // so it's all spare, whatever the planet used to mine
    const Id id = armed(w, haven, n, 1);
    Character& c = w.characters[at(id)];
    c.pirate = true;
    c.haven = haven;
    pirates::remember_fleet(w, id);
    return {haven, id};
}

}  // namespace

TEST_CASE("a haven takes its pirates back on while it can pay, and buys them ships (PIR-22)") {
    Config c = quiet();
    c.pirate.home = 1, c.pirate.patrol = 0, c.pirate.raid = 0;
    World w = new_world(c, 94);
    const auto [haven, id] = haven_with(w, 1);
    w.characters[at(id)].ships = {ships::variant(w.map, w.characters[at(id)].culture, gun2)};  // a second beside it next (SYS-8)
    CHECK(contracts::held(w, id, ContractKind::Service) == kNone);
    SUBCASE("with money") {
        w.planets[at(haven)].treasury = 5e7;
        REQUIRE(pirates::freelance(w, id, nullptr));
        CHECK(w.characters[at(id)].activity == Activity::Serving);  // on the payroll, not out raiding
        CHECK(contracts::held(w, id, ContractKind::Service) != kNone);
        const double held = w.planets[at(haven)].treasury;
        pirates::dispatch(w, haven, nullptr);
        CHECK(w.characters[at(id)].ships.size() == 2);
        CHECK(w.characters[at(id)].known_fleet.size() == 2);  // what it's given back from now on (PIR-18)
        CHECK(w.planets[at(haven)].treasury < held);
        CHECK(w.ledger.haven_ships > 0);
    }
    SUBCASE("with none") {
        w.planets[at(haven)].treasury = 0;
        w.planets[at(haven)].net_avg = 0;
        REQUIRE(pirates::freelance(w, id, nullptr));
        CHECK(contracts::held(w, id, ContractKind::Service) == kNone);
        CHECK(w.characters[at(id)].activity == Activity::Raiding);
    }
}

TEST_CASE("with a price on it, a haven gives a lost fleet back only as it can pay (PIR-18)") {
    Config c = quiet();
    c.pirate.refit_cost = 1;
    World w = new_world(c, 94);
    const auto [haven, id] = haven_with(w, 3);
    Character& ch = w.characters[at(id)];
    ch.ships.resize(1);
    Planet& p = w.planets[at(haven)];
    p.net_avg = 0;
    const double price = w.map.variants[at(ch.known_fleet[0])].price, reserve = economy::treasury_reserve(c, p);
    p.treasury = reserve + 1.5 * price;
    CHECK(pirates::refit(w, id, nullptr) == ch.known_fleet[0]);
    CHECK(p.treasury == doctest::Approx(reserve + 0.5 * price));
    CHECK(pirates::refit(w, id, nullptr) == kNone);  // the last waits
    p.treasury = reserve + 1.5 * price;
    CHECK(pirates::refit(w, id, nullptr) == ch.known_fleet[0]);
}

TEST_CASE("a haven's fleets stay home, patrol the space around it, or go raiding (PIR-22)") {
    Config c = quiet();
    c.pirate.fleet_spend = 0;
    const auto week = [&](double home, double patrol, double raid) {
        c.pirate.home = home, c.pirate.patrol = patrol, c.pirate.raid = raid;
        World w = new_world(c, 94);
        const auto [haven, id] = haven_with(w, 1);
        REQUIRE(pirates::freelance(w, id, nullptr));
        pirates::dispatch(w, haven, nullptr);
        return std::tuple{std::move(w), haven, id};
    };
    {
        auto [w, haven, id] = week(1, 0, 0);
        CHECK(w.characters[at(id)].planet == haven);
        const double before = w.risk[at(w.planets[at(haven)].sector)].risk;
        risk::daily(w);
        CHECK(w.risk[at(w.planets[at(haven)].sector)].risk > before);  // a guarded haven is dangerous space
    }
    {
        auto [w, haven, id] = week(0, 1, 0);
        const Character& p = w.characters[at(id)];
        CHECK(p.activity == Activity::Raiding);
        REQUIRE(p.route.size() == 3);
        const Sector& home = w.map.sectors[at(w.planets[at(haven)].sector)];
        CHECK(std::hypot(p.route[1].x0 - home.x, p.route[1].y0 - home.y) <= c.pirate.patrol_range);
        CHECK(w.ledger.pirate_patrols == 1);
        CHECK(w.ledger.pirate_raids == 0);
    }
    {
        auto [w, haven, id] = week(0, 0, 1);
        CHECK(w.characters[at(id)].activity == Activity::Raiding);
        CHECK(w.ledger.pirate_raids == 1);
        CHECK(w.ledger.pirate_patrols == 0);
    }
}

TEST_CASE("a faction sends its commanders after a pirate fleet that raids its space, together (PIR-23)") {
    Config c = quiet();
    c.combat.pod_death_p = 0;
    c.hunt.named_share = 0;
    c.hunt.find = 100;  // found at once
    c.combat.stand = c.combat.rout = 0;  // and it stands and fights
    World w = new_world(c, 94);
    const auto [haven, quarry] = haven_with(w, 2);
    const Id p = leaf_planet(w);
    REQUIRE(p != kNone);
    const Id gov = w.planets[at(p)].governor, root = fealty::root_of(w, p), sector = w.planets[at(p)].sector;
    const auto serve = [&](int ships_n) {
        const Id id = armed(w, p, ships_n, 1);
        contracts::sign(w, ContractKind::Service, gov, id, 1, c.time.payment_days * kDay);
        w.characters[at(id)].activity = Activity::Serving;
        w.characters[at(id)].risk = 1;
        return id;
    };
    CHECK(missions::wanted(w, sector) == kNone);
    const Sector& s = w.map.sectors[at(sector)];
    risk::seen_raiding(w, quarry, s.x, s.y);
    CHECK(missions::wanted(w, sector) == quarry);
    const std::size_t before = w.missions.size();
    missions::hunt_fleet(w, p, sector, c.hunt.fleet_risk / 2, nullptr);
    CHECK(w.missions.size() == before);  // not bad enough
    SUBCASE("too weak together: a bounty for one hunter who isn't") {
        missions::hunt_fleet(w, p, sector, c.hunt.fleet_risk, nullptr);
        REQUIRE(w.missions.size() == before + 1);
        CHECK(w.missions.back().quarry == quarry);
        CHECK(w.missions.back().state == MissionState::Open);
        CHECK(w.missions.back().min_combat >= c.hunt.odds * ships::fleet(w, w.characters[at(quarry)]).combat * 0.999);
        missions::hunt_fleet(w, p, sector, c.hunt.fleet_risk, nullptr);
        CHECK(w.missions.size() == before + 1);  // once
    }
    SUBCASE("a party goes, finds it and destroys it, and the faction owes them") {
        const Id a = serve(2), b = serve(2);  // neither is enough alone
        missions::hunt_fleet(w, p, sector, c.hunt.fleet_risk, nullptr);
        CHECK(w.ledger.parties == 1);
        for (Id id : {a, b}) {
            REQUIRE(w.characters[at(id)].mission != kNone);
            CHECK(w.missions[at(w.characters[at(id)].mission)].quarry == quarry);
            CHECK(w.characters[at(id)].activity == Activity::Patrolling);
        }
        // The pirate is out on station a sector or so away.
        Character& q = w.characters[at(quarry)];
        const double x = s.x + 1, y = s.y;
        q.planet = kNone;
        q.activity = Activity::Raiding;
        ++q.wake_seq;
        q.route = {{.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = x, .y1 = y, .depart = w.now, .arrive = w.now + 60 * kDay, .wait = 60 * kDay},
                   {.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = w.planets[at(haven)].x, .y1 = w.planets[at(haven)].y, .to_planet = haven}};
        q.leg = 0;
        advance(w, 40 * kDay);
        CHECK(w.ledger.fleets_caught == 1);
        CHECK(w.ledger.hunts_done[0] == 2);
        CHECK(w.ledger.bounties_owed > 0);
        CHECK(root == fealty::root_of(w, p));
    }
}

TEST_CASE("a pirate in a fight stands against odds it wouldn't pick (PIR-16)") {
    Config c = quiet();
    c.combat.slow_bonus = 0;
    World w = new_world(c, 94);
    const Id quarry = haven_with(w, 2).second;
    const Id p = leaf_planet(w);
    REQUIRE(p != kNone);
    const Id hunter = armed(w, p, 4, 1);
    w.characters[at(quarry)].risk = 0.5;
    const double theirs = ships::fleet(w, w.characters[at(hunter)]).combat, own = 0.45 * theirs;
    const auto stance = [&](bool fighting) {
        return combat::stance(w, {quarry}, own, {hunter}, theirs, kNone, w.planets[at(p)].x, w.planets[at(p)].y, fighting);
    };
    CHECK(stance(false) != combat::Stance::Attack);
    CHECK(stance(true) == combat::Stance::Attack);
}

TEST_CASE("a hunting party meets first and gets to the sector together, whatever its ships' speed (PIR-23)") {
    Config c = quiet();
    c.combat.pod_death_p = 0;
    World w = new_world(c, 94);
    const Id quarry = haven_with(w, 2).second;
    const Id p = leaf_planet(w);
    REQUIRE(p != kNone);
    const Id gov = w.planets[at(p)].governor, sector = w.planets[at(p)].sector;
    const auto serve = [&](int n, int tier) {
        const Id id = armed(w, p, n, tier);
        contracts::sign(w, ContractKind::Service, gov, id, 1, c.time.payment_days * kDay);
        w.characters[at(id)].activity = Activity::Serving;
        return id;
    };
    const Id fast = serve(4, 1), slow = serve(1, 2);
    REQUIRE(ships::fleet(w, w.characters[at(fast)]).speed > ships::fleet(w, w.characters[at(slow)]).speed);
    w.characters[at(quarry)].known_fleet = w.characters[at(slow)].ships;  // so that it takes both
    const Sector& s = w.map.sectors[at(sector)];
    risk::seen_raiding(w, quarry, s.x, s.y);
    missions::hunt_fleet(w, p, sector, c.hunt.fleet_risk, nullptr);
    REQUIRE(w.ledger.party_members == 2);
    const auto station = [&](Id id) {
        double days = 0;  // from setting off to its hold in the sector, the leg before the way home
        const Character& h = w.characters[at(id)];
        for (std::size_t i = 0; i + 2 < h.route.size(); ++i) {
            const Leg& l = h.route[i];
            days += std::hypot(l.x1 - l.x0, l.y1 - l.y0) / ships::fleet(w, h).speed + static_cast<double>(l.wait) / kDay;
        }
        return days;
    };
    CHECK(station(fast) == doctest::Approx(station(slow)).epsilon(0.001));
    CHECK(w.characters[at(fast)].route[1].wait > 0);

    // One of them fights it and destroys a quarter of it before it gets away: both are paid a quarter.
    const Id mid = w.characters[at(slow)].mission;
    const double pay = w.missions[at(mid)].pay, worth = w.missions[at(mid)].unit;
    REQUIRE(worth > 0);
    w.characters[at(quarry)].battle = 8;
    w.characters[at(fast)].battle = 7;
    missions::fleet_hit(w, quarry, worth / 4);
    CHECK(w.missions[at(mid)].dealt == 0);  // somebody else's fight
    w.characters[at(quarry)].battle = 7;
    missions::fleet_hit(w, quarry, worth / 4);
    CHECK(w.missions[at(mid)].dealt == doctest::Approx(worth / 4));
    w.characters[at(slow)].route.clear();
    w.characters[at(slow)].planet = p;
    w.missions[at(mid)].outbound = false;
    missions::arrived(w, slow, nullptr);
    CHECK(w.missions[at(mid)].state == MissionState::Done);
    CHECK(w.missions[at(mid)].pay == doctest::Approx(pay / 4));
}

TEST_CASE("a podded pirate goes home and gets its fleet back a ship at a time, free if havens don't pay (PIR-18)") {
    Config c = quiet();
    c.pirate.refit_cost = 0;
    c.pirate.salary = 1e9;  // nor does its haven take it on again (PIR-22)
    c.combat.pod_death_p = 0;
    World w = new_world(c, 94);
    Id haven = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].fringe && fealty::vassals(w, p).empty()) haven = p;
    }
    REQUIRE(haven != kNone);
    pirates::flip(w, haven, nullptr);
    const Id far = leaf_planet(w);
    REQUIRE(far != kNone);
    // A pirate known by three gunboats, beaten far from home.
    const Id id = armed(w, far, 3, 2);
    Character& ch = w.characters[at(id)];
    ch.pirate = true;
    ch.haven = haven;
    ch.wealth = 1000;
    pirates::remember_fleet(w, id);
    const std::vector<Id> fleet = ch.ships;
    const double bought = w.ledger.ships_bought;
    std::vector<Id> side{id};
    double carried = 0;
    combat::destroy(w, side, 1e9, carried, nullptr);
    REQUIRE(w.characters[at(id)].alive);
    CHECK(w.characters[at(id)].planet == haven);  // its pod makes for home
    CHECK(w.characters[at(id)].ships.empty());
    const auto each = static_cast<Time>(c.pirate.refit_days * kDay);
    advance(w, each - kDay);
    CHECK(w.characters[at(id)].ships.empty());  // still waiting
    for (std::size_t n = 1; n <= fleet.size(); ++n) {
        advance(w, n == 1 ? 3 * kDay : each);
        CHECK(w.characters[at(id)].ships.size() == n);
        if (n < fleet.size()) CHECK(w.characters[at(id)].planet == haven);  // it stays for the rest
    }
    const Character& after = w.characters[at(id)];
    CHECK(after.ships == fleet);  // the same fleet, free
    CHECK(w.ledger.pirate_refits == 3);
    CHECK(after.wealth == doctest::Approx(1000));  // no ships bought, no running costs
    CHECK(w.ledger.ships_bought == doctest::Approx(bought));  // nobody paid for them
}

// Open space gets out of this planet: a lawful planet within passenger.max_days (TRD-18).
bool open_out(const World& w, Id p) {
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        if (q != p && !w.planets[at(q)].pirate && w.derived.travel(p, q, false) <= w.config.passenger.max_days) return true;
    }
    return false;
}

TEST_CASE("a timid broke commander never turns pirate; bankrupt, it starts over on the bottom rung (PIR-4, CHR-16)") {
    Config c = quiet();
    World w = new_world(c, 94);
    Id haven = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].fringe && fealty::vassals(w, p).empty()) haven = p;
    }
    REQUIRE(haven != kNone);
    pirates::flip(w, haven, nullptr);
    Id start = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (!w.planets[at(p)].pirate && w.planets[at(p)].system != w.planets[at(haven)].system) start = p;
    }
    const Id id = armed(w, start, 1, 2);
    Character& ch = w.characters[at(id)];
    ch.risk = c.pirate.turn_min_risk / 2;
    ch.wealth = 0;  // it can't pay its way (ECO-19)
    ++ch.wake_seq;  // and it isn't looking for work
    ch.activity = Activity::Exploring;
    pirates::observe(w, ch.facts, haven);
    for (int d = 0; d < c.chars.broke_days + 2; ++d) {  // only its daily bills: nobody hires it meanwhile
        w.now += kDay;
        chars::daily(w, nullptr);
    }
    const Character& after = w.characters[at(id)];
    CHECK(!after.pirate);
    CHECK(after.activity != Activity::Renouncing);
    CHECK(w.ledger.turned_pirate == 0);
    CHECK(w.ledger.bankruptcies == 1);
    CHECK(w.ledger.upkeep_unpaid > 0);
    REQUIRE(after.ships.size() == 1);
    CHECK(w.map.variants[at(after.ships[0])].cls == ShipClass::Shuttle);
    CHECK(after.wealth >= 0);  // nobody owes anything
}

TEST_CASE("a pirate with no fleet and no one to pay for one gives piracy up; with loot enough it rebuilds (PIR-24, PIR-18)") {
    Config c = quiet();
    c.pirate.salary = 1e9;  // its haven can't pay it (PIR-22)
    c.steward.enabled = false;
    c.hire.range_days = 0;
    World w = new_world(c, 94);
    const auto [haven, id] = haven_with(w, 2);
    w.planets[at(haven)].treasury = 0;
    Character& ch = w.characters[at(id)];
    ch.ships.clear();
    const auto each = static_cast<Time>(c.pirate.refit_days * kDay);
    SUBCASE("broke") {
        ch.wealth = 0;
        chars::wake(w, id, w.now);
        advance(w, kHour);
        const Character& after = w.characters[at(id)];
        CHECK(w.ledger.pirates_quit == 1);
        CHECK(!after.pirate);
        CHECK(after.known_fleet.empty());
        CHECK(after.contracts.empty());
        REQUIRE(after.planet != kNone);
        CHECK(!w.planets[at(after.planet)].pirate);
        advance(w, 2 * kDay);
        REQUIRE(w.characters[at(id)].ships.size() == 1);  // the bottom rung, like anyone ruined (CHR-16)
        CHECK(w.map.variants[at(w.characters[at(id)].ships[0])].cls == ShipClass::Shuttle);
        CHECK(!w.characters[at(id)].pirate);
    }
    SUBCASE("with loot for a gunboat") {
        ch.wealth = 1.5 * chars::arms_price(w, id);
        chars::wake(w, id, w.now);
        advance(w, each - kDay);
        CHECK(w.characters[at(id)].ships.empty());  // it takes time
        CHECK(w.characters[at(id)].planet == haven);
        advance(w, 2 * kDay);
        CHECK(w.characters[at(id)].ships.size() == 1);
        CHECK(w.characters[at(id)].pirate);
        CHECK(w.ledger.pirates_quit == 0);
    }
}

TEST_CASE("a new character is born with standing in its faction, and courier runs need it (REL-5, MSN-2)") {
    Config c = quiet();
    World w = new_world(c, 94);
    Id home = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && home == kNone; ++p) {
        if (!w.planets[at(p)].pirate && w.planets[at(p)].governor != kNone && w.planets[at(p)].liege != kNone) home = p;
    }
    REQUIRE(home != kNone);
    const Id root = fealty::root_of(w, home);
    const Id born = chars::spawn(w, home);
    CHECK(opinion::standing(w, root, born) == doctest::Approx(c.chars.start_standing));
    // A courier run down the tree from its root goes only to those the faction trusts.
    Id vassal = kNone;
    for (Id v : fealty::vassals(w, root)) vassal = v;
    REQUIRE(vassal != kNone);
    missions::post_courier(w, root, vassal, nullptr);
    Id run = kNone;
    for (Id m : w.planets[at(root)].missions) {
        if (w.missions[at(m)].kind == MissionKind::Courier) run = m;
    }
    REQUIRE(run != kNone);
    const Id stranger = chars::spawn(w, root);
    w.characters[at(stranger)].ships = {ships::variant(w.map, w.characters[at(stranger)].culture, ShipClass::LatticeShuttle)};
    CHECK(missions::qualifies(w, stranger, w.missions[at(run)]));
    opinion::seed(w, w.planets[at(root)].governor, stranger, c.mission.courier_standing - 1);
    CHECK(!missions::qualifies(w, stranger, w.missions[at(run)]));
    // Its standing fades unless it works for the faction: here it's gone and can't.
    opinion::seed(w, w.planets[at(root)].governor, born, c.chars.start_standing);
    w.characters[at(born)].alive = false;
    advance(w, 52 * 7 * kDay);
    CHECK(opinion::standing(w, root, born) < c.mission.courier_standing);
}

TEST_CASE("a character with nothing to do for a day moves on to a nearby planet (TRD-4)") {
    Config c = quiet();
    c.passenger.per_planet = 0;
    World w = new_world(c, 95);
    Id home = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && home == kNone; ++p) {
        if (w.planets[at(p)].pirate || w.planets[at(p)].governor == kNone) continue;
        for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
            if (q != p && !w.planets[at(q)].pirate && w.derived.travel(p, q, false) <= c.merchant.wander_days) home = p;
        }
    }
    REQUIRE(home != kNone);
    const Id id = chars::spawn(w, home);
    Character& ch = w.characters[at(id)];
    ch.wealth = 0;  // nothing to trade with; no drive, so open space costs it no fuel
    // Above the bottom rung, which is posted errands instead (MSN-14).
    ch.ships = {ships::variant(w.map, ch.culture, ShipClass::Hauler)};
    // It knows every market, freshly: nothing stale to go and look at.
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) info::observe_market(w, ch.facts, p);
    advance(w, 3 * kDay);
    CHECK(w.ledger.wanders >= 1);
}

TEST_CASE("a ruined character starts over in a free shuttle, uninsured, whoever it was (CHR-16)") {
    Config c = quiet();
    World w = new_world(c, 94);
    Id home = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && home == kNone; ++p) {
        if (!w.planets[at(p)].pirate && w.planets[at(p)].governor != kNone && w.planets[at(p)].siege == kNone) home = p;
    }
    REQUIRE(home != kNone);
    const Id id = chars::spawn(w, home);
    Character& ch = w.characters[at(id)];
    ch.ships.clear();
    ch.wealth = 0;
    ch.career_cargo = 1e6;
    advance(w, kHour);
    REQUIRE(w.characters[at(id)].ships.size() == 1);
    CHECK(w.map.variants[at(w.characters[at(id)].ships[0])].cls == ShipClass::Shuttle);
    CHECK_FALSE(move::uses_lattice(w, w.characters[at(id)]));
    // It can always leave, wherever it is.
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        bool out = false;
        for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) out = out || (q != p && !w.planets[at(q)].pirate && w.derived.travel(p, q, false) < 1e9);
        CHECK(out);
    }
    CHECK(w.characters[at(id)].cover == 0);
}

TEST_CASE("a hull without a Lattice Drive keeps off the Lattice, slower and burning no fuel (TRD-18)") {
    Config c = quiet();
    World w = new_world(c, 94);
    Id a = kNone, b = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && a == kNone; ++p) {
        for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
            if (p != q && !w.planets[at(p)].pirate && !w.planets[at(q)].pirate && w.derived.route(p, q).lattice > 0) {
                a = p, b = q;
                break;
            }
        }
    }
    REQUIRE(a != kNone);
    const Id id = chars::spawn(w, a);
    Character& ch = w.characters[at(id)];
    ch.ships = {ships::variant(w.map, ch.culture, ShipClass::LatticeShuttle)};
    CHECK(move::uses_lattice(w, ch));
    const double with_drive = move::trip_days(w, ch, a, b);
    CHECK(move::fuel_cost(w, ch, a, b) > 0);
    ch.ships = {ships::variant(w.map, ch.culture, ShipClass::HeavyShuttle)};
    CHECK(!move::uses_lattice(w, ch));
    CHECK(move::trip_days(w, ch, a, b) > with_drive);
    CHECK(move::fuel_cost(w, ch, a, b) == 0);
    const std::vector<Leg> route = move::plan(w, chars::faction_of(w, ch), a, b, &ch.facts, false);
    REQUIRE(!route.empty());
    CHECK(std::none_of(route.begin(), route.end(), [](const Leg& l) { return l.kind == LegKind::Lattice; }));
    CHECK(route.back().to_planet == b);
    // One ship without a drive holds the whole fleet off it.
    ch.ships.push_back(ships::variant(w.map, ch.culture, ShipClass::Freighter));
    CHECK(!move::uses_lattice(w, ch));
}

TEST_CASE("passenger runs are short open-space hops a shuttle can fly; other missions need a drive (MSN-13, TRD-18)") {
    Config c = quiet();
    World w = new_world(c, 94);
    // A planet with a neighbour in open-space reach (most have one in the same system).
    Id home = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && home == kNone; ++p) {
        if (w.planets[at(p)].pirate || w.planets[at(p)].governor == kNone) continue;
        for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
            if (q != p && !w.planets[at(q)].pirate && w.derived.travel(p, q, false) <= c.passenger.max_days) home = p;
        }
    }
    REQUIRE(home != kNone);
    const Id id = chars::spawn(w, home);
    Character& ch = w.characters[at(id)];
    ch.ships = {ships::variant(w.map, ch.culture, ShipClass::HeavyShuttle)};
    const Id errand = missions::post_errand(w, home, id, nullptr);
    REQUIRE(errand != kNone);
    CHECK(w.derived.travel(home, w.missions[at(errand)].target, false) <= c.passenger.max_days);
    for (Id m : w.planets[at(home)].missions) {
        const Mission& mi = w.missions[at(m)];
        CHECK(missions::qualifies(w, id, mi) == (mi.kind == MissionKind::Passenger));
    }
}

TEST_CASE("a pilot won't take a run it believes would cost more in ships than it pays (MSN-3)") {
    Config c = quiet();
    World w = new_world(c, 94);
    Id home = kNone, to = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && home == kNone; ++p) {
        if (w.planets[at(p)].pirate || w.planets[at(p)].governor == kNone) continue;
        for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
            if (q != p && !w.planets[at(q)].pirate && w.derived.travel(p, q, false) <= c.passenger.max_days) home = p, to = q;
        }
    }
    REQUIRE(home != kNone);
    const Id id = chars::spawn(w, home);
    Character& ch = w.characters[at(id)];
    ch.ships = {ships::variant(w.map, ch.culture, ShipClass::HeavyShuttle)};  // no drive: all in open space
    ch.facts.risks.clear();
    const Id run = missions::post_errand(w, home, id, nullptr);
    REQUIRE(run != kNone);
    for (Id m : std::vector<Id>(w.planets[at(home)].missions)) {
        if (m != run) std::erase(w.planets[at(home)].missions, m);
    }
    const double safe = missions::best_offer(w, id).score;
    CHECK(missions::best_offer(w, id).mission == run);
    CHECK(safe > 0);
    // Pirates about, as far as it knows: at both ends, wherever the run goes.
    ch.facts.risks = {{.sector = w.planets[at(home)].sector, .time = w.now, .risk = 5}};
    if (const Id far = w.planets[at(w.missions[at(run)].target)].sector; far != ch.facts.risks[0].sector) {
        ch.facts.risks.push_back({.sector = far, .time = w.now, .risk = 5});
        std::sort(ch.facts.risks.begin(), ch.facts.risks.end(), [](const RiskFact& a, const RiskFact& b) { return a.sector < b.sector; });
    }
    REQUIRE(risk::believed_trip_risk(w, ch, home, w.missions[at(run)].target) > 0);
    CHECK(missions::best_offer(w, id).score < 0);
    CHECK(to != kNone);
}

TEST_CASE("pirates raid lawful ships in open space, not pirates' friends (PIR-9, SYS-16)") {
    Config c = quiet();
    c.space.engage_p = 1;
    c.space.evade = 0;
    World w = new_world(c, 98);
    Id far = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].system != w.planets[0].system) far = p;
    }
    const Id raider = armed(w, 0, 2, 2), merchant = chars::spawn(w, 0), friend_ = chars::spawn(w, 0);
    w.characters[at(raider)].pirate = true;
    pirates::set_relation(w, w.characters[at(friend_)], 10);
    REQUIRE(move::start_route(w, raider, move::sortie(w, kPirates, 0, far, 0.15, kDay)));
    w.characters[at(raider)].activity = Activity::Raiding;
    w.characters[at(friend_)].activity = w.characters[at(merchant)].activity = Activity::Exploring;
    // Its gate's boost off, so they set out in open space, where ships meet (WLD-9).
    if (const Id g = w.planets[0].group; g != kNone && w.map.groups[at(g)].node != kNone) w.gates[at(w.map.groups[at(g)].node)].dark = w.now;
    REQUIRE(move::travel_to(w, friend_, far));
    encounters::step(w, nullptr);
    CHECK(w.characters[at(friend_)].battle == kNone);
    REQUIRE(move::travel_to(w, merchant, far));
    encounters::step(w, nullptr);
    CHECK(w.characters[at(merchant)].battle != kNone);
    CHECK(w.ledger.raids == 1);
}

TEST_CASE("a trader pirates catch pays them, in money and then cargo, and is left alone for a week (PIR-25)") {
    Config cfg = quiet();
    World w = new_world(cfg, 61);
    const Id far = static_cast<Id>(w.planets.size()) - 1;
    const Id pirate = armed(w, 0, 3, 3);
    w.characters[at(pirate)].pirate = true;
    const Id merchant = chars::spawn(w, 0);
    Character& c = w.characters[at(merchant)];
    c.ships.assign(1, ships::variant(w.map, c.culture, ShipClass::Freighter));
    c.cargo_good = kFood, c.cargo_qty = 1000, c.cargo_cost = 20000, c.wealth = 100;
    c.risk = 0.3;
    const pirates::Tribute t = pirates::tribute(w, c);
    CHECK(t.fee > 100);
    CHECK(t.cash == doctest::Approx(100));
    CHECK(t.tons == doctest::Approx((t.fee - 100) / cfg.goods[kFood].base_price));
    const double had = w.characters[at(pirate)].wealth;
    REQUIRE(move::travel_to(w, merchant, far));
    REQUIRE(move::travel_to(w, pirate, far));
    REQUIRE(pirates::attacks(w, w.characters[at(pirate)], c));
    CHECK(pirates::would_pay(w, c, 1));
    CHECK_FALSE(pirates::would_pay(w, c, 0));  // no danger, no money
    pirates::pay_tribute(w, merchant, pirate, nullptr);
    CHECK(c.wealth == doctest::Approx(0));
    CHECK(w.characters[at(pirate)].wealth == doctest::Approx(had + 100));
    CHECK(c.cargo_qty == doctest::Approx(1000 - t.tons));
    CHECK(c.cargo_cost == doctest::Approx(20000 * (1 - t.tons / 1000)));
    CHECK(w.ledger.tributes == 1);
    CHECK(w.ledger.tribute_paid == doctest::Approx(t.fee));
    CHECK(pirates::spares(w, c));
    CHECK_FALSE(pirates::attacks(w, w.characters[at(pirate)], c));
    CHECK(pirates::weeks_of_tribute(w, c, 5) == 0);
    CHECK(pirates::weeks_of_tribute(w, c, 10) == 1);
    CHECK(pirates::uncovered_days(w, c, 10) == doctest::Approx(3));
    w.now += static_cast<Time>(cfg.pirate.tribute_days * kDay) + 1;
    CHECK_FALSE(pirates::spares(w, c));
    CHECK(pirates::attacks(w, w.characters[at(pirate)], c));
    c.cargo_qty = 0, c.cargo_good = kGoodCount, c.wealth = 0;
    CHECK(pirates::tribute(w, c).fee == 0);  // nothing to pay with
}

TEST_CASE("in space, pirates who catch a trader worth taking are paid instead of fought (PIR-25)") {
    for (const bool asks : {true, false}) {
        Config cfg = quiet();
        if (!asks) cfg.pirate.tribute_days = 0;
        World w = new_world(cfg, 61);
        const Id far = static_cast<Id>(w.planets.size()) - 1;
        const Id pirate = armed(w, 0, 4, 3);
        w.characters[at(pirate)].pirate = true;
        const Id merchant = chars::spawn(w, 0);
        Character& c = w.characters[at(merchant)];
        c.ships.assign(1, ships::variant(w.map, c.culture, ShipClass::HeavyFreighter));
        c.cargo_good = kFood, c.cargo_qty = 3000, c.cargo_cost = 60000, c.wealth = 50000, c.risk = 0.2;
        REQUIRE(move::travel_to(w, merchant, far));
        REQUIRE(move::travel_to(w, pirate, far));
        w.characters[at(pirate)].activity = Activity::Raiding;
        encounters::step(w, nullptr);
        CHECK(w.ledger.raids == 1);
        CHECK(w.ledger.tributes == (asks ? 1 : 0));
        CHECK((w.characters[at(merchant)].battle == kNone) == asks);
    }
}

TEST_CASE("pirates run down a slow ship surer than a fast one, and don't bargain over a sure thing (PIR-20, PIR-25)") {
    Config cfg = quiet();
    const auto slip = [&](ShipClass s) { return combat::slip_chance(cfg, cfg.ship.classes[static_cast<std::size_t>(s)].speed); };
    CHECK(slip(ShipClass::Hauler) > 2 * slip(ShipClass::Freighter));
    CHECK(slip(ShipClass::HeavyFreighter) < slip(ShipClass::Freighter));
    CHECK(combat::slip_chance(cfg, 10) < 1);
    int paid[2] = {};
    for (const int sure : {0, 1}) {
        cfg.pirate.tribute_sure = sure;
        for (std::uint64_t seed = 1; seed <= 30; ++seed) {
            World w = new_world(cfg, seed);
            const Id far = static_cast<Id>(w.planets.size()) - 1, pirate = armed(w, 0, 12, 2), merchant = chars::spawn(w, 0);
            w.characters[at(pirate)].pirate = true;
            Character& c = w.characters[at(merchant)];
            c.ships.assign(1, ships::variant(w.map, c.culture, ShipClass::HeavyFreighter));
            c.cargo_good = kFood, c.cargo_qty = 3000, c.cargo_cost = 60000, c.wealth = 50000, c.risk = 0.2;
            REQUIRE(move::travel_to(w, merchant, far));
            REQUIRE(move::travel_to(w, pirate, far));
            w.characters[at(pirate)].activity = Activity::Raiding;
            encounters::step(w, nullptr);
            paid[sure] += static_cast<int>(w.ledger.tributes);
        }
    }
    CHECK(paid[0] > 20);
    CHECK(paid[1] < paid[0] / 2);
}

TEST_CASE("danger puts a freighter off more than a hauler, and the cautious more than the bold (SYS-7)") {
    World grown = new_world(Config{}, 5);
    advance(grown, 60 * kDay);  // prices part
    const auto worth = [&](ShipClass s, double caution, double danger) {
        World w = grown;
        Character& c = w.characters[at(chars::spawn(w, 0))];
        c.ships.assign(1, ships::variant(w.map, c.culture, s));
        c.wealth = 200000, c.risk = 1 - caution, c.cargo_qty = 0, c.cargo_good = kGoodCount;
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) info::observe_market(w, c.facts, p);
        c.facts.risks.clear();
        for (Id s2 = 0; s2 < static_cast<Id>(w.map.sectors.size()); ++s2) c.facts.risks.push_back({.sector = s2, .time = 0, .risk = danger});
        return merchant::best_trip(w, c, kNone).score;
    };
    const auto kept = [&](ShipClass s, double caution) { return worth(s, caution, 1) / worth(s, caution, 0); };
    CHECK(worth(ShipClass::Freighter, 0.5, 0) > 0);
    CHECK(kept(ShipClass::Freighter, 0.5) < kept(ShipClass::Hauler, 0.5));
    CHECK(kept(ShipClass::Freighter, 0.9) < kept(ShipClass::Freighter, 0.1));
}

TEST_CASE("taking a pirate planet restores its old production (PIR-3, MIL-12)") {
    World w = new_world(quiet(), 96);
    Id haven = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (fealty::vassals(w, p).empty() && w.planets[at(p)].liege != kNone) haven = p;
    }
    REQUIRE(haven != kNone);
    const auto makes = w.planets[at(haven)].makes;
    pirates::flip(w, haven, nullptr);
    test::set_defence(w, haven, 1);
    w.characters[at(w.planets[at(haven)].governor)].ships.clear();  // no governor's fleet to defend it (MIL-20)
    // The nearest lawful planet's governor knows and attacks.
    Id home = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (p != haven && !w.planets[at(p)].pirate && (home == kNone || w.derived.travel(p, haven) < w.derived.travel(home, haven))) home = p;
    }
    for (int i = 0; i < 3; ++i) {
        const Id id = armed(w, home, 3, 2);
        contracts::sign(w, ContractKind::Service, w.planets[at(home)].governor, id, 1, 30 * kDay);
        w.characters[at(id)].activity = Activity::Serving;
    }
    REQUIRE(test::armada(w, home, haven) != kNone);
    advance(w, 60 * kDay);
    REQUIRE(w.ledger.captures == 1);
    CHECK(!w.planets[at(haven)].pirate);
    CHECK(w.planets[at(haven)].makes == makes);
    CHECK(w.planets[at(haven)].stock[kStims] == 0);
    CHECK(w.planets[at(haven)].labour[kStims] == 0);
    CHECK(w.ledger.recaptures == 1);
}

TEST_CASE("the Authority pays mercenaries to clear risky sectors (FAC-14, SYS-20)") {
    World w = new_world(quiet(), 97);
    Id p = kNone;
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        if (!w.planets[at(q)].fringe) p = q;
    }
    w.risk[at(w.planets[at(p)].sector)].risk = 3;
    w.authority.treasury = 1e7;
    authority::weekly(w, nullptr);
    REQUIRE(w.ledger.authority_contracts >= 1);
    Id job = kNone;
    for (Id m : w.planets[at(p)].missions) {
        if (w.missions[at(m)].authority) job = m;
    }
    REQUIRE(job != kNone);
    const Id merc = armed(w, p, 1, 1);
    missions::take(w, merc, job, nullptr);
    // It holds station clear_days, then comes home and is paid: the treasury drops by the
    // pay the hour the job is done (dues come in meanwhile, in smaller sums).
    const double pay = w.missions[at(job)].pay;
    REQUIRE(pay > 0);
    bool paid = false;
    for (int h = 0; h < 24 * (w.config.authority.clear_days + 10) && w.missions[at(job)].state != MissionState::Done; ++h) {
        const double before = w.authority.treasury;
        advance(w, kHour);
        if (w.missions[at(job)].state == MissionState::Done) paid = w.authority.treasury < before - 0.5 * pay;
    }
    CHECK(w.missions[at(job)].state == MissionState::Done);
    CHECK(paid);
    CHECK(w.characters[at(merc)].authority_opinion >= w.config.authority.opinion_per_job);
}

TEST_CASE("a pirate population buys its own contraband and pays for it in order (PRD-6)") {
    World w = new_world(quiet(), 98);
    const Id p = 0;
    pirates::flip(w, p, nullptr);
    Planet& planet = w.planets[at(p)];
    planet.stock[kStims] = market::reserve(w.config, planet, kStims);
    planet.happiness = 0.2;
    const double c0 = planet.contraband_avg;
    economy::planet_day(w, p);
    CHECK(planet.contraband_avg > c0);
}

// ---- MS-6 part 2: smuggling, suspicion, policing ----

TEST_CASE("suspicion is counted per trip, and stealth grows with exposures survived (INF-14, SYS-17)") {
    World w = new_world(quiet(), 101);
    const Id id = armed(w, 0, 1, 1);
    Character& c = w.characters[at(id)];
    CHECK(suspicion::stealth(w, c) == 0);
    // Detection 0 and nothing extra: never caught, and it learns.
    CHECK(!suspicion::expose(w, id, 0, 0));
    CHECK(c.stealth == doctest::Approx(w.config.stealth.gain));
    CHECK(!suspicion::expose(w, id, 0, 0));
    CHECK(c.stealth > w.config.stealth.gain);
    CHECK(c.stealth < 2 * w.config.stealth.gain);  // diminishing returns
    // Exposures add up within a trip; certain past 1.
    c.suspicion = 0.9;
    CHECK(suspicion::expose(w, id, 0.2, 0));
    // A landing with nothing to find ends the trip.
    c.flagged = 5;
    suspicion::on_landing(w, id, nullptr);
    CHECK(c.suspicion == 0);
    CHECK(c.flagged == kNone);
    // A courier hull is low-profile (OPN-44).
    c.ships = {ships::variant(w.map, c.culture, ShipClass::Shuttle)};
    CHECK(suspicion::stealth(w, c) == doctest::Approx(c.stealth + w.config.stealth.hull));
}

TEST_CASE("policing and war make a planet look harder (PIR-15)") {
    World w = new_world(quiet(), 102);
    const double base = suspicion::intensity(w, 0);
    CHECK(base == 1);
    w.planets[0].policing = 2 * w.config.value.security_unit;
    CHECK(suspicion::intensity(w, 0) == doctest::Approx(1 + 2 * w.config.sus.police_per_unit));
}

TEST_CASE("an inspection finds contraband and confiscates it (INF-14, PIR-14)") {
    Config c = quiet();
    c.sus.detect = 1;
    World w = new_world(c, 103);
    const Id id = armed(w, 0, 1, 1);
    Character& ch = w.characters[at(id)];
    ch.cargo_good = kStims;
    ch.cargo_qty = 10;
    CHECK(suspicion::on_landing(w, id, nullptr));
    CHECK(w.characters[at(id)].cargo_qty == 0);
    CHECK(w.ledger.confiscated == 10);
    CHECK(opinion::get(w, w.planets[0].governor, id) < 0);
}

TEST_CASE("a smuggling run carries contraband from a haven to a lawful population (SYS-16, PIR-6)") {
    Config c = quiet();
    c.sus.detect = 0;  // nobody looks
    World w = new_world(c, 104);
    Id haven = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (fealty::vassals(w, p).empty() && w.planets[at(p)].liege != kNone) haven = p;
    }
    pirates::flip(w, haven, nullptr);
    Planet& h = w.planets[at(haven)];
    h.stock[kStims] = 3 * market::reserve(c, h, kStims);
    smuggling::post(w, haven, nullptr);
    Id run = kNone;
    for (Id m : h.missions) {
        if (w.missions[at(m)].kind == MissionKind::Smuggle) run = m;
    }
    REQUIRE(run != kNone);
    const Id id = chars::spawn(w, haven);
    Character& s = w.characters[at(id)];
    s.ships = {ships::variant(w.map, s.culture, ShipClass::Freighter)};
    s.risk = 0.9;
    s.wealth = 1e5;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) info::observe_market(w, s.facts, p);
    const double created = w.ledger.money_created;
    smuggling::take(w, id, run, nullptr);
    CHECK(w.characters[at(id)].cargo_good == kStims);
    CHECK(w.characters[at(id)].cargo_qty > 0);
    advance(w, 60 * kDay);
    CHECK(w.missions[at(run)].state == MissionState::Done);
    CHECK(w.ledger.smuggled > 0);
    CHECK(w.ledger.smuggled_runs == 1);
    CHECK(w.ledger.money_created > created);
    CHECK(pirates::relation(w, w.characters[at(id)]) > w.config.pirel.accept);
}

TEST_CASE("a legal-goods run feeds a hungry haven (PIR-3)") {
    Config c = quiet();
    c.sus.detect = 0;
    World w = new_world(c, 105);
    Id haven = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (fealty::vassals(w, p).empty() && w.planets[at(p)].liege != kNone) haven = p;
    }
    pirates::flip(w, haven, nullptr);
    Planet& h = w.planets[at(haven)];
    h.stock[kFood] = 0.1 * market::reserve(c, h, kFood);
    smuggling::post(w, haven, nullptr);
    Id run = kNone;
    for (Id m : h.missions) {
        if (w.missions[at(m)].kind == MissionKind::LegalGoods && w.missions[at(m)].good == kFood) run = m;
    }
    REQUIRE(run != kNone);
    Id start = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (!w.planets[at(p)].pirate && w.planets[at(p)].stock[kFood] > 1000) start = p;
    }
    const Id id = chars::spawn(w, start);
    Character& s = w.characters[at(id)];
    s.ships = {ships::variant(w.map, s.culture, ShipClass::Freighter)};
    s.risk = 0.9;
    s.wealth = 1e5;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) info::observe_market(w, s.facts, p);
    smuggling::take(w, id, run, nullptr);
    advance(w, 90 * kDay);
    CHECK(w.missions[at(run)].state == MissionState::Done);
    CHECK(w.ledger.legal_runs == 1);
    CHECK(pirates::relation(w, w.characters[at(id)]) > w.config.pirel.accept);  // the haven's food was delivered (and eaten)
}

TEST_CASE("a pirate offers a bold independent a run instead of attacking it (PIR-10, PIR-13)") {
    Config c = quiet();
    c.space.engage_p = 1;
    c.space.evade = 0;
    World w = new_world(c, 106);
    Id haven = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (fealty::vassals(w, p).empty() && w.planets[at(p)].liege != kNone && w.planets[at(p)].system != w.planets[0].system) haven = p;
    }
    pirates::flip(w, haven, nullptr);
    w.planets[at(haven)].stock[kStims] = 3 * market::reserve(c, w.planets[at(haven)], kStims);
    smuggling::post(w, haven, nullptr);
    const Id raider = armed(w, 0, 2, 2);
    w.characters[at(raider)].pirate = true;
    w.characters[at(raider)].last_planet = haven;
    const Id bold = chars::spawn(w, 0);
    w.characters[at(bold)].risk = 0.95;
    w.characters[at(bold)].activity = Activity::Exploring;
    // A hull without a Lattice Drive, so its whole way is open space (TRD-18).
    w.characters[at(bold)].ships = {ships::variant(w.map, w.characters[at(bold)].culture, ShipClass::HeavyShuttle)};
    REQUIRE(move::travel_to(w, bold, haven));
    // The raider waits on station on the independent's first stretch of open space.
    const std::vector<Leg>& path = w.characters[at(bold)].route;
    REQUIRE(path.front().kind == LegKind::Space);  // it leaves planet 0 in open space
    Leg station = path.front();
    station.x1 = station.x0, station.y1 = station.y0, station.to_planet = 0, station.to_node = kNone, station.wait = 2 * kDay;
    REQUIRE(move::start_route(w, raider, {station}));
    w.characters[at(raider)].activity = Activity::Raiding;
    w.characters[at(raider)].last_planet = haven;  // where it's from
    encounters::step(w, nullptr);
    CHECK(w.ledger.offers == 1);
    CHECK(w.characters[at(bold)].offer != kNone);
    CHECK(pirates::relation(w, w.characters[at(bold)]) >= c.pirel.accept);
    CHECK(w.characters[at(bold)].battle == kNone);  // spared
}

TEST_CASE("contraband bought from smugglers costs a lawful population order (PRD-6, PRD-22)") {
    World w = new_world(quiet(), 107);
    World control = w;  // the same day without the contraband
    Planet& p = w.planets[0];
    p.contraband_today = 0.2 * p.population;
    economy::planet_day(w, 0);
    economy::planet_day(control, 0);
    CHECK(p.contraband_avg > 0);
    CHECK(civil::causes(w, 0).contraband < 0);
    CHECK(p.order < control.planets[0].order);  // and with it, in time, what it makes (PRD-22)
    // And its governor answers with policing (PIR-15).
    p.contraband_avg = 0.05;
    p.net_avg = 10 * p.population;  // well off
    p.treasury = 2 * economy::savings_target(w.config, p);  // policing is growth: above its savings at peace (SYS-5)
    budget::weekly(w, 0, nullptr);
    CHECK(p.policing > 0);
}

TEST_CASE("a bottom-rung character with nothing to do is posted an errand within two days (MSN-14)") {
    Config c = quiet();
    c.passenger.per_planet = 0;
    World w = new_world(c, 95);
    Id home = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && home == kNone; ++p) {
        if (w.planets[at(p)].pirate || w.planets[at(p)].governor == kNone) continue;
        for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
            if (q != p && !w.planets[at(q)].pirate && w.derived.travel(p, q, false) <= c.passenger.max_days) home = p;
        }
    }
    REQUIRE(home != kNone);
    const Id id = chars::spawn(w, home);
    Character& ch = w.characters[at(id)];
    ch.wealth = 0;
    ch.ships = {ships::variant(w.map, ch.culture, ShipClass::HeavyShuttle)};
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) info::observe_market(w, ch.facts, p);
    // No errand before the shortest wait...
    advance(w, static_cast<Time>(c.passenger.wait_min_days * kDay) - kHour);
    CHECK(w.ledger.errands == 0);
    CHECK(w.ledger.wanders == 0);  // it waits for paid work instead of wandering
    // ...and one by the longest, which it flies and is paid for as free money.
    advance(w, static_cast<Time>((c.passenger.wait_max_days - c.passenger.wait_min_days) * kDay) + 2 * kHour);
    CHECK(w.ledger.errands >= 1);
    advance(w, static_cast<Time>(c.passenger.max_days * 2 * kDay));
    CHECK(w.ledger.passenger_runs >= 1);
    CHECK(w.characters[at(id)].wealth > 0);
}

TEST_CASE("the broke clock runs at landing, not only in port at the daily tick (PIR-4, CHR-16)") {
    Config c = quiet();
    c.pirate.turn_p = 0;
    World w = new_world(c, 95);
    Id home = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && home == kNone; ++p) {
        if (!w.planets[at(p)].pirate && w.planets[at(p)].governor != kNone) home = p;
    }
    const Id id = chars::spawn(w, home);
    Character& ch = w.characters[at(id)];
    ch.ships = {ships::variant(w.map, w.planets[at(home)].region, ShipClass::Freighter)};
    ch.wealth = -500;
    ch.broke_since = w.now - (c.chars.broke_days + 1) * kDay;
    ch.planet = home;
    chars::landed(w, id, nullptr);
    CHECK(w.ledger.bankruptcies == 1);
    CHECK(w.ledger.bankrupt_chars == 1);
    CHECK(w.characters[at(id)].wealth >= 0);  // solvent: the hull sold or the debt written off
}
