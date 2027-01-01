#include <doctest.h>

#include <algorithm>
#include <numeric>
#include <set>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/missions.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "economy/economy.hpp"
#include "helpers.hpp"
#include "info/facts.hpp"
#include "lattice/market.hpp"
#include "lattice/save.hpp"
#include "politics/fealty.hpp"
#include "trade/merchants.hpp"

using namespace lattice;

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// Governors only, no random courier missions: characters are added by hand.
Config quiet() {
    Config c;
    c.chars.target = 0;
    c.courier.mission_share = 0;
    c.gen.pirate_planets = 0;
    return c;
}

// A world and two planets in different groups joined by the Lattice.
struct Lab {
    World w;
    Id a = kNone, b = kNone;
};
Lab lab(std::uint64_t seed = 21) {
    Lab l{new_world(quiet(), seed)};
    const Map& m = l.w.map;
    for (const Group& g : m.groups) {
        if (g.node == kNone) continue;
        if (l.a == kNone) {
            l.a = g.holder;
        } else if (l.b == kNone && l.w.derived.route(l.a, g.holder).lattice > 1) {
            l.b = g.holder;
        }
    }
    REQUIRE(l.b != kNone);
    return l;
}

Id add_trader(World& w, Id planet, ShipClass cls, double wealth) {
    const Id id = chars::spawn(w, planet);
    Character& c = w.characters[at(id)];
    c.ships = {ships::variant(w.map, c.culture, cls)};
    c.wealth = wealth;
    return id;
}

void set_fill(World& w, Id planet, Good g, double fill) {
    Planet& p = w.planets[at(planet)];
    p.stock[g] = fill * market::reserve(w.config, p, g);
}

// Advances in hours until done() or the limit.
template <class F>
bool run_until(World& w, F done, Time limit) {
    const Time end = w.now + limit;
    while (w.now < end) {
        advance(w, kHour);
        if (done()) return true;
    }
    return false;
}

}  // namespace

TEST_CASE("every culture has the thirteen ships, each line dearer and stronger as it goes (MOD-1, CHR-12, TRD-18)") {
    const World w = new_world(quiet(), 2);
    CHECK(w.map.variants.size() == w.map.regions.size() * kShipClassCount);
    for (Id culture = 0; culture < static_cast<Id>(w.map.regions.size()); ++culture) {
        const auto of = [&](ShipClass k) -> const ShipVariant& { return w.map.variants[at(ships::variant(w.map, culture, k))]; };
        for (int k = 0; k < kShipClassCount; ++k) {
            const ShipVariant& v = of(static_cast<ShipClass>(k));
            CHECK(v.culture == culture);
            CHECK(static_cast<int>(v.cls) == k);
            CHECK(v.lattice_drive == kind_of(v.cls).drive);
        }
        using S = ShipClass;
        for (const auto& [low, high] : {std::pair{S::Shuttle, S::HeavyShuttle}, {S::HeavyShuttle, S::Hauler}, {S::Hauler, S::HeavyHauler},
                                        {S::Shuttle, S::LatticeShuttle}, {S::LatticeShuttle, S::Freighter}, {S::Freighter, S::HeavyFreighter}}) {
            CHECK(of(high).price > of(low).price);
            CHECK(of(high).cargo > of(low).cargo);
        }
        for (const auto& [low, high] : {std::pair{S::Scout, S::AdvancedScout}, {S::Fighter, S::Gunboat}, {S::AdvancedScout, S::Warship},
                                        {S::Gunboat, S::Warship}, {S::Warship, S::Capital}}) {
            CHECK(of(high).price > of(low).price);
            CHECK(of(high).combat > of(low).combat);
        }
        // The cheapest there is to buy, for less of a load. A hauler carries more than the freighter of its size, which has the drive.
        CHECK(of(S::LatticeShuttle).price < of(S::HeavyShuttle).price);
        CHECK(of(S::LatticeShuttle).cargo < of(S::HeavyShuttle).cargo);
        CHECK_FALSE(of(S::Shuttle).lattice_drive);
        CHECK(of(S::Hauler).cargo > of(S::Freighter).cargo);
        CHECK(of(S::HeavyHauler).cargo > of(S::HeavyFreighter).cargo);
    }
}

TEST_CASE("a culture's own ships are built and bought only at home, and the Authority's everywhere (MIL-34, WLD-27)") {
    using S = ShipClass;
    Config c = load_config_file(LATTICE_SOURCE_DIR "/configs/v1.toml");
    c.chars.target = 400;
    c.ship.stock_border = 0;  // none over the border: the next test's
    World w = new_world(c, 3);
    const Id common = static_cast<Id>(w.map.regions.size()) - 1;
    // Three cultures in turn round the core, and the core and the gaps with none of their own.
    CHECK(ships::culture_of(w, 0) == ShipCulture::Smaxian);
    CHECK(ships::culture_of(w, 1) == ShipCulture::Traxian);
    CHECK(ships::culture_of(w, 2) == ShipCulture::Flaxian);
    CHECK(ships::culture_of(w, common) == ShipCulture::Common);
    for (Id region = 0; region <= common; ++region) {
        int own = 0;
        for (int k = 0; k < kShipClassCount; ++k) {
            const auto cls = static_cast<S>(k);
            CHECK(ships::sold(w, region, cls) == (k < kCommonShipCount || kind_of(cls).culture == ships::culture_of(w, region)));
            own += k >= kCommonShipCount && ships::sold(w, region, cls);
            // What stands in for one of the Authority's is sold there, and takes that ship's place on the way up.
            for (const bool second : {false, true}) {
                if (k >= kCommonShipCount) break;
                const S got = ships::local(w, region, cls, second);
                CHECK(ships::sold(w, region, got));
                CHECK(like(got) == cls);
            }
        }
        CHECK(own == (region == 0 ? 7 : region == 1 ? 3 : region == 2 ? 7 : 0));
    }
    // The holes are filled with the Authority's: the Traxians have no fighter and no warship of their own.
    CHECK(ships::local(w, 0, S::Fighter) == S::Piglet);
    CHECK(ships::local(w, 0, S::Warship) == S::WarBoar);
    CHECK(ships::local(w, 0, S::Warship, true) == S::Cruiser);
    CHECK(ships::local(w, 0, S::Capital, true) == S::BattleCommand);
    CHECK(ships::local(w, 1, S::Fighter) == S::Fighter);
    CHECK(ships::local(w, 1, S::Gunboat, true) == S::SiegeMaster);
    CHECK(ships::local(w, 1, S::Warship) == S::Warship);
    CHECK(ships::local(w, 2, S::LatticeShuttle) == S::Caterpillar);
    CHECK(ships::local(w, 2, S::Hauler) == S::Hauler);
    CHECK(ships::local(w, common, S::Capital) == S::Capital);
    // A culture's ship is the same wherever it's met; the Authority's vary a little by where they're built.
    CHECK(w.map.variants[at(ships::variant(w.map, 0, S::Piglet))].price == w.config.ship.classes[static_cast<std::size_t>(S::Piglet)].price);
    // Everyone starts in ships their own region builds, and a year on nobody has bought one anywhere that doesn't build it.
    const auto at_home = [&] {
        bool ok = true;
        for (const Character& ch : w.characters) {
            for (Id v : ch.ships) ok = ok && ships::sold(w, w.map.variants[at(v)].culture, w.map.variants[at(v)].cls);
        }
        return ok;
    };
    std::set<S> seen;
    for (const Character& ch : w.characters) {
        for (Id v : ch.ships) seen.insert(w.map.variants[at(v)].cls);
    }
    CHECK(at_home());
    CHECK(seen.contains(S::Capital));
    CHECK((seen.contains(S::WarBoar) || seen.contains(S::Cruiser)));
    CHECK(seen.contains(S::Battleship));
    advance(w, 365 * kDay);
    CHECK(at_home());
    // Without the layout there are only the Authority's ships.
    World plain = new_world(test::small(), 3);
    advance(plain, 120 * kDay);
    for (const Character& ch : plain.characters) {
        for (Id v : ch.ships) CHECK(static_cast<int>(plain.map.variants[at(v)].cls) < kCommonShipCount);
    }
    for (int k = kCommonShipCount; k < kShipClassCount; ++k) CHECK_FALSE(ships::sold(plain, 0, static_cast<S>(k)));
}

TEST_CASE("pirates fly the Authority's ships, and a haven's yard has only those (MIL-34, WLD-17)") {
    using S = ShipClass;
    Config c = load_config_file(LATTICE_SOURCE_DIR "/configs/v1.toml");
    c.chars.target = 400;
    REQUIRE(c.ship.stock_border > 0);
    World w = new_world(c, 3);
    const auto common = [&](const Character& ch) {
        return std::all_of(ch.ships.begin(), ch.ships.end(), [&](Id v) { return kind_of(w.map.variants[at(v)].cls).culture == ShipCulture::Common; });
    };
    // Those who start as pirates, the havens' rulers among them, though a ruler is given its culture's ship before its planet is a haven.
    int pirates = 0, havens = 0, among = 0;
    for (const Character& ch : w.characters) {
        if (!ch.pirate) continue;
        ++pirates;
        CHECK(common(ch));
        CHECK(ch.cover >= 0);
    }
    REQUIRE(pirates > 0);
    // A haven's yard: the Authority's as often as a planet has its own, and nobody else's, whoever's space it's in.
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (!w.planets[at(p)].pirate) continue;
        ++havens;
        among += ships::culture_of(w, w.planets[at(p)].region) != ShipCulture::Common;
        for (int k = 1; k < kShipClassCount; ++k) {
            const auto cls = static_cast<S>(k);
            CHECK(ships::stock_chance(w, p, cls) == (k < kCommonShipCount ? c.ship.stock_own : 0));
            if (k >= kCommonShipCount) CHECK_FALSE(ships::stocked(w, p, cls));
        }
        for (const S cls : {S::Fighter, S::Gunboat, S::Warship, S::Capital}) {
            const Id v = ships::in_stock(w, p, cls);
            if (v != kNone) CHECK(w.map.variants[at(v)].cls == cls);
        }
    }
    REQUIRE(havens > 0);
    REQUIRE(among > 0);
    // A pirate buying in a culture's lawful port takes the Authority's too, where anyone else is sold the culture's own.
    Id port = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && port == kNone; ++p) {
        if (!w.planets[at(p)].pirate && ships::culture_of(w, w.planets[at(p)].region) == ShipCulture::Smaxian) port = p;
    }
    REQUIRE(port != kNone);
    const Id id = chars::spawn(w, port);
    w.characters[at(id)].wealth = 1e9;
    int own = 0, theirs = 0;
    for (int turn = 0; turn < 40; ++turn) {
        w.now = static_cast<Time>(turn * c.ship.stock_days * kDay);
        for (const bool pirate : {false, true}) {
            w.characters[at(id)].pirate = pirate;
            const chars::NextShip next = chars::next_ship(w, id, chars::Path::Warrior, false);
            if (next.pick == kNone) continue;
            const bool culture = kind_of(w.map.variants[at(next.pick)].cls).culture != ShipCulture::Common;
            (pirate ? theirs : own) += culture;
        }
    }
    CHECK(own > 0);
    CHECK(theirs == 0);
}

TEST_CASE("a yard has some of the ships there are: its own culture's most likely, then the Authority's, then a neighbour's (WLD-17)") {
    using S = ShipClass;
    Config c = load_config_file(LATTICE_SOURCE_DIR "/configs/v1.toml");
    c.chars.target = 400;
    World w = new_world(c, 3);
    REQUIRE(c.ship.stock_own > c.ship.stock_common);
    REQUIRE(c.ship.stock_border > 0);
    const auto streams = w.rng;
    std::array<double, 3> there{}, of{};  // own, the Authority's, a neighbour's
    int near = 0;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].pirate) continue;  // a haven's yard is the next test's
        const ShipCulture here = ships::culture_of(w, w.planets[at(p)].region);
        bool neighbour = false;
        for (int k = 0; k < kShipClassCount; ++k) {
            const auto cls = static_cast<S>(k);
            const ShipCulture whose = kind_of(cls).culture;
            const double chance = ships::stock_chance(w, p, cls);
            if (cls == S::Shuttle) {
                CHECK(ships::stocked(w, p, cls));  // there's always one of those
                continue;
            }
            const std::size_t kind = whose == here ? 0 : whose == ShipCulture::Common ? 1 : 2;
            // It goes by the people there (WLD-28): a culture's ship by that culture's share of them, and the Authority's, which everyone
            // flies, from its least where none are its own to as likely as a culture's at home where all are.
            const auto people = ships::people(w, w.planets[at(p)].sector);
            if (whose == ShipCulture::Common) {
                CHECK(chance == doctest::Approx(c.ship.stock_common + (c.ship.stock_own - c.ship.stock_common) * people[0]));
            } else {
                CHECK(chance == doctest::Approx(c.ship.stock_own * people[static_cast<std::size_t>(whose)]));
                if (kind == 2) CHECK(chance < c.ship.stock_own * 0.75);  // never as likely as at home
            }
            if (people[static_cast<std::size_t>(here)] == 1 && here != ShipCulture::Common) {
                // Where everyone is the planet's own culture it's as it always was: its own, then the Authority's, and nobody else's.
                CHECK(chance == doctest::Approx(std::array{c.ship.stock_own, c.ship.stock_common, 0.0}[kind]));
            }
            if (chance <= 0) CHECK_FALSE(ships::stocked(w, p, cls));
            if (kind == 2) neighbour = neighbour || chance > 0;
            // Over a good many turns it's there as often as it should be.
            for (int turn = 0; turn < 40; ++turn) {
                w.now = static_cast<Time>(turn * c.ship.stock_days * kDay);
                there[kind] += ships::stocked(w, p, cls);
                of[kind] += chance;
            }
            w.now = 0;
        }
        near += neighbour;
    }
    for (std::size_t kind = 0; kind < 3; ++kind) CHECK(there[kind] == doctest::Approx(of[kind]).epsilon(0.05));
    CHECK(near > 5);  // some are near enough to another culture,
    CHECK(near < static_cast<int>(w.planets.size()));  // and some aren't
    // It's the same whoever asks, all through its time, and changes one ship at a time.
    int changes = 0;
    for (int day = 0; day < 40; ++day) {
        int today = 0;
        for (int k = 0; k < kShipClassCount; ++k) {
            w.now = day * kDay;
            const bool was = ships::stocked(w, 0, static_cast<S>(k));
            w.now = (day + 1) * kDay;
            today += was != ships::stocked(w, 0, static_cast<S>(k));
        }
        CHECK(today < 8);
        changes += today;
    }
    CHECK(changes > 0);
    w.now = 0;
    for (std::size_t i = 0; i < w.rng.streams.size(); ++i) CHECK(w.rng.streams[i].state() == streams.streams[i].state());  // no draws
    // What someone buying their next ship finds is in stock and does the job; or there's nothing.
    int none = 0;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        for (int k = 0; k < kCommonShipCount; ++k) {
            const Id v = ships::in_stock(w, p, static_cast<S>(k));
            if (v == kNone) {
                ++none;
                continue;
            }
            const ShipVariant& got = w.map.variants[at(v)];
            CHECK(ships::stocked(w, p, got.cls));
            CHECK(like(got.cls) == static_cast<S>(k));
            CHECK(got.culture == w.planets[at(p)].region);
        }
    }
    CHECK(none > 0);
    // Now and then what's in stock for a place is a neighbour's, and that's what someone buying their next ship there is offered. (How often
    // anyone does buy one is the world's business: in a year of this one it was twice, and any change to its course made it never.)
    int foreign = 0;
    for (int turn = 0; turn < 40; ++turn) {
        w.now = static_cast<Time>(turn * c.ship.stock_days * kDay);
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
            for (int k = 0; k < kCommonShipCount; ++k) {
                const Id v = ships::in_stock(w, p, static_cast<S>(k));
                if (v == kNone || ships::sold(w, w.planets[at(p)].region, w.map.variants[at(v)].cls)) continue;
                CHECK_FALSE(w.planets[at(p)].pirate);  // not at a haven (MIL-34)
                ++foreign;
            }
        }
    }
    w.now = 0;
    CHECK(foreign > 0);
    // And where nothing's said about stock, a yard has all its region builds.
    World plain = new_world(test::small(), 3);
    for (int k = 0; k < kShipClassCount; ++k) CHECK(ships::stocked(plain, 0, static_cast<S>(k)) == (k < kCommonShipCount));
}

TEST_CASE("fealty trees grow from the seats (GEN-8, FAC-2)") {
    for (std::uint64_t seed = 1; seed <= 10; ++seed) {
        CAPTURE(seed);
        const World w = new_world(quiet(), seed);
        std::set<Id> roots;
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) roots.insert(fealty::root_of(w, p));
        for (Id s : w.map.seats) {
            CHECK(w.planets[at(s)].liege == kNone);
            CHECK(roots.contains(s));
        }
        for (Id r : roots) CHECK(w.planets[at(r)].liege == kNone);
        // Each group's planets are sworn to their holder, unless independent.
        for (const Group& g : w.map.groups) {
            for (Id p : g.planets) {
                if (p != g.holder && w.planets[at(p)].liege != kNone) CHECK(w.planets[at(p)].liege == g.holder);
            }
        }
        // The seats' factions hold most planets, and trees have depth.
        std::size_t in_seat_trees = 0;
        int deepest = 0;
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
            const Id r = fealty::root_of(w, p);
            in_seat_trees += std::find(w.map.seats.begin(), w.map.seats.end(), r) != w.map.seats.end();
            int depth = 0;
            for (Id q = p; w.planets[at(q)].liege != kNone; q = w.planets[at(q)].liege) ++depth;
            deepest = std::max(deepest, depth);
        }
        CHECK(in_seat_trees >= w.planets.size() * 3 / 4);
        CHECK(deepest >= 2);
    }
}

TEST_CASE("the starting world has a governor per planet and fills char.target (GEN-9, FAC-1, MIL-20)") {
    const World w = new_world(test::small(), 4);
    CHECK(static_cast<std::int64_t>(w.characters.size()) == w.config.chars.target);
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        const Planet& planet = w.planets[at(p)];
        REQUIRE(planet.governor != kNone);
        const Character& g = w.characters[at(planet.governor)];
        CHECK(g.governs == p);
        CHECK(g.planet == p);
        // MIL-20: a warship of its culture, or a capital ship if it has vassals.
        const bool liege = std::any_of(w.planets.begin(), w.planets.end(), [&](const Planet& q) { return q.liege == p; });
        REQUIRE(g.ships.size() == 1);
        const Id capital = ships::variant(w.map, g.culture, ShipClass::Capital);
        // (One whose vassals went over to the pirates had them when it got its ship.)
        if (liege) CHECK(g.ships[0] == capital);
        else CHECK((g.ships[0] == capital || g.ships[0] == ships::variant(w.map, g.culture, ShipClass::Warship)));
        // PRD-3: the growth factor follows the governor's risk tolerance.
        const auto& pop = w.config.pop;
        CHECK(planet.growth_factor == doctest::Approx(pop.growth_factor_min + g.risk * (pop.growth_factor_max - pop.growth_factor_min)));
    }
    for (const Character& c : w.characters) {
        if (c.governs != kNone) continue;
        REQUIRE(c.ships.size() == 1);
        const ShipClass k = w.map.variants[at(c.ships[0])].cls;
        // CHR-6: a shuttle, unless a planet took it on as a commander.
        CHECK((k == ShipClass::Shuttle || k == ShipClass::Gunboat || k == ShipClass::Warship));
        if (!c.contracts.empty()) CHECK(k != ShipClass::Shuttle);
        CHECK(c.wealth == w.config.chars.start_wealth);
        CHECK(info::find(c.facts, c.planet) != nullptr);  // it knows where it starts
    }
}

TEST_CASE("sharing keeps the newest of each fact (INF-4)") {
    World w = new_world(quiet(), 5);
    Facts a, b;
    info::observe_market(w, a, 0);
    info::observe_market(w, a, 2);
    advance(w, kDay);
    info::observe_market(w, b, 2);
    info::observe_market(w, b, 3);
    info::share(a, b);
    REQUIRE(a.prices.size() == 3);
    CHECK(a.prices[0].planet == 0);
    CHECK(a.prices[1].planet == 2);
    CHECK(a.prices[1].time == kDay);
    CHECK(a.prices[2].planet == 3);
    CHECK(b.prices.size() == 3);
    CHECK(info::find(b, 0)->time == 0);
}

TEST_CASE("a character travels the route, pays Lattice fuel and lands (TIM-4, TIM-5, SYS-21)") {
    Lab l = lab();
    const Id id = add_trader(l.w, l.a, ShipClass::LatticeShuttle, 10000);
    Character& c0 = l.w.characters[at(id)];
    c0.activity = Activity::Exploring;  // so its first decision doesn't start a trade
    const double days = move::trip_days(l.w, c0, l.a, l.b);
    const double fuel = move::fuel_cost(l.w, c0, l.a, l.b);
    CHECK(fuel > 0);
    const Time start = l.w.now;
    REQUIRE(move::travel_to(l.w, id, l.b));
    CHECK(l.w.characters[at(id)].planet == kNone);
    bool saw_lattice = false;
    for (const Leg& leg : l.w.characters[at(id)].route) saw_lattice |= leg.kind == LegKind::Lattice;
    CHECK(saw_lattice);
    // last_planet changes only on landing; the character may set off again at once, and
    // a moon by its boost lane is minutes away (WLD-9), so look every few minutes.
    bool landed = false;
    for (const Time end = l.w.now + 30 * kDay; l.w.now < end && !landed;) {
        advance(l.w, 5 * kMinute);
        landed = l.w.characters[at(id)].last_planet == l.b;
    }
    REQUIRE(landed);
    const double took = static_cast<double>(l.w.now - start) / kDay;
    CHECK(took >= days - 1.0 / 24);
    CHECK(took <= days + 2.0 / 24);
    CHECK(l.w.ledger.fuel == doctest::Approx(fuel).epsilon(0.1));  // the quote ignores the price's walk (ECO-11)
    CHECK(info::find(l.w.characters[at(id)].facts, l.b) != nullptr);  // landing observes (INF-3)
}

TEST_CASE("fuel is a good: bought where a fleet sets off, paid to that planet, the depot only for what it lacks (ECO-11)") {
    Lab l = lab();
    World& w = l.w;
    const Config& c = w.config;
    const Id id = add_trader(w, l.a, ShipClass::Shuttle, 10000);
    Character& ch = w.characters[at(id)];
    Planet& p = w.planets[at(l.a)];
    // Every planet holds fuel, whatever it makes: a little a head, and for what it sells.
    for (const Planet& q : w.planets) CHECK(market::reserve(c, q, kFuel) > 0);
    p.population = 20000;  // a market deep enough that this purchase barely walks the price
    const double held = market::reserve(c, p, kFuel);
    // From the stock, at the ask and tax, to the treasury; no money leaves the world.
    p.stock[kFuel] = held;  // at base price, whatever its size
    const double units = move::fuel_units(w, 10, 2);
    CHECK(units == doctest::Approx(10 * c.fuel.burn * 2));
    const double quote = move::fuel_quote(w, l.a, units);
    CHECK(quote == doctest::Approx(units * market::ask(c, p, kFuel) * (1 + p.tax_rate)));
    const double wealth = ch.wealth, held_money = p.treasury + p.citizens, sunk = w.ledger.money_sunk;
    const double paid = move::buy_fuel(w, ch, l.a, units);
    CHECK(paid == doctest::Approx(quote).epsilon(0.01));
    CHECK(ch.wealth == doctest::Approx(wealth - paid));
    CHECK(p.treasury + p.citizens == doctest::Approx(held_money + paid));  // the price to the citizens, the tax to the treasury (ECO-17)
    CHECK(p.stock[kFuel] == doctest::Approx(held - units));
    CHECK(w.ledger.money_sunk == sunk);
    // Dry: the Authority's depot at fuel.emergency × base, and that money is sunk.
    p.stock[kFuel] = 0;
    const double dear = move::buy_fuel(w, ch, l.a, units);
    CHECK(dear == doctest::Approx(units * c.fuel.emergency * c.goods[kFuel].base_price));
    CHECK(w.ledger.money_sunk == doctest::Approx(sunk + dear));
    CHECK(w.ledger.fuel_rushed == doctest::Approx(dear));
    // What ships buy, met or not, raises the reserve over the month. (A refiner's reserve
    // also follows its own output, so compare like with like: the same day without it.)
    const double use_before = p.fuel_use;
    economy::planet_day(w, l.a);
    CHECK(p.fuel_use > use_before);
    const double with_use = market::reserve(c, p, kFuel);
    const double use_after = p.fuel_use;
    p.fuel_use = use_before;
    CHECK(with_use - market::reserve(c, p, kFuel) ==
          doctest::Approx(c.goods[kFuel].reserve_days * (use_after - use_before)));
}

TEST_CASE("buying walks the price up, selling walks it down (SYS-3)") {
    World w = new_world(quiet(), 6);
    Planet& p = w.planets[0];
    const Config& c = w.config;
    set_fill(w, 0, kFood, 1);
    const double before = market::price(c, p, kFood), money = p.treasury + p.citizens;
    const double big = 0.5 * market::reserve(c, p, kFood);
    const market::Fill bought = market::buy(p, c, kFood, big, 1e12, 1e12);
    CHECK(bought.qty == doctest::Approx(big));
    CHECK(market::price(c, p, kFood) > before);
    CHECK(bought.money > big * before);  // later chunks cost more
    CHECK(p.treasury + p.citizens - money == doctest::Approx(bought.money));
    const market::Fill sold = market::sell(p, c, kFood, big, 0);
    CHECK(sold.qty == doctest::Approx(big));
    CHECK(sold.money < bought.money);  // spread and tax both ways
    // A buyer's limit stops the walk.
    const market::Fill capped = market::buy(p, c, kFood, big, 1e12, market::ask(c, p, kFood) * (1 + p.tax_rate) * 1.05);
    CHECK(capped.qty < big);
    // People with no money stop buying (ECO-17).
    p.citizens = 0;
    CHECK(market::sell(p, c, kFood, 10, 0).qty == 0);
}

TEST_CASE("an independent merchant finds and runs a profitable trip (SYS-7, TRD-4)") {
    Lab l = lab();
    World& w = l.w;
    for (int g = 0; g < kLawfulGoodCount; ++g) {
        set_fill(w, l.a, static_cast<Good>(g), 1);
        set_fill(w, l.b, static_cast<Good>(g), 1);
    }
    set_fill(w, l.a, kOxygen, 3);    // cheap here
    set_fill(w, l.b, kOxygen, 0.2);  // dear there
    const Id id = add_trader(w, l.a, ShipClass::Freighter, 100000);
    Character& c = w.characters[at(id)];
    info::observe_market(w, c.facts, l.b);

    const merchant::Plan plan = merchant::best_trip(w, c, kNone);
    REQUIRE(plan.stops.size() == 2);
    CHECK(plan.stops[0].planet == l.a);
    CHECK(plan.stops[0].buy == kOxygen);
    CHECK(plan.stops[1].planet == l.b);
    CHECK(plan.value > 0);

    const double oxygen_b = w.planets[at(l.b)].stock[kOxygen];
    merchant::start(w, id, plan, nullptr);
    CHECK(w.characters[at(id)].cargo_good == kOxygen);
    CHECK(w.characters[at(id)].cargo_qty > 0);
    CHECK(w.characters[at(id)].planet == kNone);
    // It may set off on its next trip within the hour, so look at the ledger and B.
    REQUIRE(run_until(w, [&] { return w.ledger.trips >= 1; }, 30 * kDay));
    CHECK(w.ledger.trade_profit > 0);
    CHECK(w.planets[at(l.b)].stock[kOxygen] > oxygen_b);
}

TEST_CASE("a merchant counts on less of a sale price the older it is (SYS-7, INF-5)") {
    Lab l = lab();
    World& w = l.w;
    for (int g = 0; g < kLawfulGoodCount; ++g) {
        for (Id q : {l.a, l.b}) {
            w.planets[at(q)].export_worth = {};
            set_fill(w, q, static_cast<Good>(g), 1);
        }
    }
    set_fill(w, l.a, kOxygen, 3);
    set_fill(w, l.b, kOxygen, 0.2);
    const Id id = add_trader(w, l.a, ShipClass::Freighter, 100000);
    const Character& c = w.characters[at(id)];
    info::observe_market(w, w.characters[at(id)].facts, l.b);
    const double fresh = merchant::best_trip(w, c, kNone).value;
    REQUIRE(fresh > 0);
    w.now += 30 * kDay;
    const merchant::Plan old = merchant::best_trip(w, c, kNone);
    CHECK(old.value > 0);
    CHECK(old.value < fresh);
    w.config.merchant.price_fade = 0;  // off: an old price is as good as a new one
    CHECK(merchant::best_trip(w, c, kNone).value == doctest::Approx(fresh));
    // Old enough, and no load pays on that price.
    w.config.merchant.price_fade = 0.01;
    w.now += 1000 * kDay;
    CHECK(merchant::best_trip(w, c, kNone).value < 0);
}

TEST_CASE("a market with no news is guessed, by the world's prices fitted to days from a maker (INF-5, guess round)") {
    Lab l = lab();
    World& w = l.w;
    w.config.merchant.guess_fetch = 0.6;
    merchant::update_guesses(w);
    const Config& cf = w.config;
    for (int gi = 0; gi < kLawfulGoodCount; ++gi) {
        const auto g = static_cast<Good>(gi);
        std::vector<Id> makers;
        for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q)
            if (!w.planets[at(q)].pirate && market::efficiency(cf, w.planets[at(q)], g) > cf.prod.eff_floor) makers.push_back(q);
        Id near = kNone, far = kNone;
        double d_near = 0, d_far = 0;
        for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
            const Planet& p = w.planets[at(q)];
            if (p.pirate) continue;
            const bool buys = p.population > 0 && market::reserve(cf, p, g) > 0;
            if (!buys) {
                CHECK(p.guess[at(gi)] == 0);  // not supposed to buy it
                continue;
            }
            CHECK(p.guess[at(gi)] > 0);
            if (makers.empty()) continue;
            double d = 1e300;
            for (Id m : makers) d = std::min(d, w.derived.travel(q, m));
            if (near == kNone || d < d_near) near = q, d_near = d;
            if (far == kNone || d > d_far) far = q, d_far = d;
        }
        if (near == kNone) continue;
        // One rule by distance: every guess lies between the nearest's and the farthest's.
        const double lo = std::min(w.planets[at(near)].guess[at(gi)], w.planets[at(far)].guess[at(gi)]);
        const double hi = std::max(w.planets[at(near)].guess[at(gi)], w.planets[at(far)].guess[at(gi)]);
        for (const Planet& p : w.planets) {
            if (p.pirate || p.guess[at(gi)] <= 0) continue;
            CHECK(p.guess[at(gi)] >= lo * (1 - 1e-9));
            CHECK(p.guess[at(gi)] <= hi * (1 + 1e-9));
        }
    }
}

TEST_CASE("with guesses, a merchant sets off for a market it has never seen, and buys by the guess (INF-5, guess round)") {
    Lab l = lab();
    World& w = l.w;
    for (int g = 0; g < kLawfulGoodCount; ++g) {
        set_fill(w, l.a, static_cast<Good>(g), 1);
        set_fill(w, l.b, static_cast<Good>(g), 1);
    }
    set_fill(w, l.a, kOxygen, 3);  // cheap here
    const Id id = add_trader(w, l.a, ShipClass::Freighter, 100000);
    const Character& c = w.characters[at(id)];
    REQUIRE(info::find(c.facts, l.b) == nullptr);
    // Without guesses it knows of nowhere to go.
    const merchant::Plan none = merchant::best_trip(w, c, kNone);
    CHECK((none.stops.empty() || none.stops.back().planet != l.b));

    w.config.merchant.guess_fetch = 0.6;
    for (Planet& p : w.planets) p.guess = {};
    w.planets[at(l.b)].guess[kOxygen] = 4 * w.config.goods[kOxygen].base_price;  // supposed dear at B
    // Weighed when it decides where to go, not when it weighs a ship.
    const merchant::Plan weighed = merchant::best_trip(w, c, kNone);
    CHECK((weighed.stops.empty() || weighed.stops.back().planet != l.b));
    const merchant::Plan plan = merchant::choose_trip(w, c, kNone);
    REQUIRE(plan.stops.size() == 2);
    CHECK(plan.stops[1].planet == l.b);
    CHECK(plan.stops[0].buy == kOxygen);
    CHECK(plan.value > 0);
    merchant::start(w, id, plan, nullptr);
    CHECK(w.characters[at(id)].cargo_good == kOxygen);
    CHECK(w.characters[at(id)].cargo_qty > 0);
}

TEST_CASE("merchant.choice_band picks among the trips paying near the best (SYS-7, guess round)") {
    Lab l = lab();
    World& w = l.w;
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q)
        for (int g = 0; g < kLawfulGoodCount; ++g) set_fill(w, q, static_cast<Good>(g), 1);
    set_fill(w, l.a, kOxygen, 3);
    // A second market, besides B, supposed to pay as well.
    Id other = kNone;
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q)
        if (q != l.a && q != l.b && !w.planets[at(q)].pirate && w.derived.travel(l.a, q) < 1e9) other = q;
    REQUIRE(other != kNone);
    w.config.merchant.guess_fetch = 0.6;
    for (Planet& p : w.planets) p.guess = {};
    for (Id q : {l.b, other}) w.planets[at(q)].guess[kOxygen] = 4 * w.config.goods[kOxygen].base_price;
    const Id id = add_trader(w, l.a, ShipClass::Freighter, 100000);
    const Character& c = w.characters[at(id)];
    const Id best = merchant::choose_trip(w, c, kNone).stops.back().planet;
    // No band: always the best.
    for (int i = 0; i < 10; ++i) CHECK(merchant::choose_trip(w, c, kNone).stops.back().planet == best);
    // The whole band: both are drawn.
    w.config.merchant.choice_band = 1;
    std::set<Id> drawn;
    for (int i = 0; i < 100; ++i) drawn.insert(merchant::choose_trip(w, c, kNone).stops.back().planet);
    CHECK(drawn.count(l.b) == 1);
    CHECK(drawn.count(other) == 1);
}

TEST_CASE("characters with nothing to do leave out those travelling or docked after a trip (CHK-17b)") {
    Lab l = lab();
    World& w = l.w;
    const Id waiting = add_trader(w, l.a, ShipClass::Freighter, 0);
    const Id docked = add_trader(w, l.a, ShipClass::Freighter, 0);
    const Id away = add_trader(w, l.a, ShipClass::Freighter, 0);
    for (Id id : {waiting, docked, away}) w.characters[at(id)].activity = Activity::Idle;
    w.characters[at(waiting)].idle_since = w.now - kDay;
    w.characters[at(docked)].idle_since = w.now;
    w.characters[at(away)].idle_since = w.now - kDay;
    w.characters[at(away)].planet = kNone;
    struct Counts : Observer {
        double idle = -1, waiting = -1;
        void sample(Time, std::string_view series, std::int64_t, double v) override {
            if (series == "world.chars_idle") idle = v;
            if (series == "world.chars_waiting") waiting = v;
        }
    } seen;
    advance(w, 1, &seen);
    CHECK(seen.idle == 3);
    CHECK(seen.waiting == 1);
}

TEST_CASE("an independent goes to fetch a load with nothing to sell on the way, and decides again there (TRD-4)") {
    Lab l = lab();
    World& w = l.w;
    for (int g = 0; g < kLawfulGoodCount; ++g) {
        for (Id q : {l.a, l.b}) {
            w.planets[at(q)].export_worth = {};
            set_fill(w, q, static_cast<Good>(g), 1);
        }
    }
    set_fill(w, l.b, kOxygen, 3);    // cheap there
    set_fill(w, l.a, kOxygen, 0.55);  // dear here, but not so short that it sells its luxuries for it (PRD-10)
    const Id id = add_trader(w, l.a, ShipClass::Freighter, 100000);
    info::observe_market(w, w.characters[at(id)].facts, l.a);
    info::observe_market(w, w.characters[at(id)].facts, l.b);

    const merchant::Plan plan = merchant::best_trip(w, w.characters[at(id)], kNone);
    // It's worth what the load back makes over both legs, but it commits to the first only.
    REQUIRE(plan.stops.size() == 2);
    CHECK(plan.stops[0].buy == kGoodCount);
    CHECK(plan.stops[1].planet == l.b);
    CHECK(plan.value > 0);
    CHECK(plan.days > move::trip_days(w, w.characters[at(id)], l.a, l.b) + move::trip_days(w, w.characters[at(id)], l.b, l.a));
    merchant::start(w, id, plan, nullptr);
    CHECK(w.characters[at(id)].cargo_qty == 0);
    // At b it decides again, from b's real prices: the oxygen, to where it came from.
    const Id there = add_trader(w, l.b, ShipClass::Freighter, 100000);
    w.characters[at(there)].facts = w.characters[at(id)].facts;
    const merchant::Plan on = merchant::best_trip(w, w.characters[at(there)], kNone);
    REQUIRE(on.stops.size() == 2);
    CHECK(on.stops[0].buy == kOxygen);
    CHECK(on.stops[1].planet == l.a);
}

TEST_CASE("a faction merchant's trips start and end in its faction (TRD-3)") {
    World w = new_world(quiet(), 23);
    const Id root = w.map.seats[0];
    const Id id = add_trader(w, root, ShipClass::Freighter, 100000);
    Character& c = w.characters[at(id)];
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) info::observe_market(w, c.facts, p);
    // Make trade pay somewhere: a scarce good at every other planet.
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) set_fill(w, p, kWater, p == root ? 3 : 0.3);
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) info::observe_market(w, c.facts, p);
    const merchant::Plan plan = merchant::best_trip(w, c, root);
    REQUIRE(plan.stops.size() >= 2);
    CHECK(fealty::root_of(w, plan.stops.front().planet) == root);
    CHECK(fealty::root_of(w, plan.stops.back().planet) == root);
    CHECK(plan.stops.size() <= 4);  // inside, out and back, or triangle
}

TEST_CASE("a courier mission carries facts both ways and pays on return (SYS-8, INF-8)") {
    World w = new_world(quiet(), 24);
    Id vassal = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].liege != kNone && w.derived.travel(w.planets[at(p)].liege, p) > 0.5) {
            vassal = p;
            break;
        }
    }
    REQUIRE(vassal != kNone);
    const Id liege = w.planets[at(vassal)].liege;
    missions::post_courier(w, liege, vassal, nullptr);
    const Id mid = static_cast<Id>(w.missions.size() - 1);
    CHECK(w.planets[at(liege)].missions.back() == mid);

    // Unfilled pay grows (SYS-8).
    const double base = missions::pay_now(w, w.missions[at(mid)]);
    advance(w, 2 * kDay);
    CHECK(missions::pay_now(w, w.missions[at(mid)]) == doctest::Approx(base * (1 + 2 * w.config.mission.pay_growth)));

    const Id id = add_trader(w, liege, ShipClass::LatticeShuttle, 5000);
    CHECK(missions::best_offer(w, id).mission == mid);
    const double wealth = w.characters[at(id)].wealth;
    missions::take(w, id, mid, nullptr);
    const double pay = w.missions[at(mid)].pay;
    CHECK(w.missions[at(mid)].state == MissionState::Taken);
    CHECK(contracts::held(w, id, ContractKind::Courier) != kNone);
    const auto& board = w.planets[at(liege)].missions;
    CHECK(std::find(board.begin(), board.end(), mid) == board.end());  // off the liege's board
    REQUIRE(run_until(w, [&] { return w.missions[at(mid)].state == MissionState::Done; }, 60 * kDay));
    const Character& c = w.characters[at(id)];
    CHECK(c.skills[static_cast<std::size_t>(MissionKind::Courier)] == w.config.skill.gain);
    CHECK(c.missions_done == 1);
    CHECK(contracts::held(w, id, ContractKind::Courier) == kNone);  // the contract ends with the job
    // The vassal's governor learnt the liege's market, and the liege the vassal's.
    CHECK(info::find(w.characters[at(w.planets[at(vassal)].governor)].facts, liege) != nullptr);
    CHECK(info::find(w.characters[at(w.planets[at(liege)].governor)].facts, vassal) != nullptr);
    CHECK(pay > 0);
    // Paid, less running costs and fuel; it may have put the money into a cargo already.
    CHECK(c.wealth + c.cargo_cost > wealth + pay - 2000);
}

TEST_CASE("an untaken courier mission expires and the run goes automated (INF-8)") {
    World w = new_world(quiet(), 24);
    Id vassal = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].liege != kNone) vassal = p;
    }
    missions::post_courier(w, w.planets[at(vassal)].liege, vassal, nullptr);
    const Id mid = static_cast<Id>(w.missions.size() - 1);
    const auto runs = w.courier_runs.size();
    advance(w, w.config.courier.interval_days * kDay + 1);
    CHECK(w.missions[at(mid)].state == MissionState::Expired);
    CHECK(w.courier_runs.size() > runs);
}

TEST_CASE("automated couriers bring a vassal its liege's facts (SYS-15)") {
    World w = new_world(quiet(), 25);
    advance(w, 3 * w.config.courier.interval_days * kDay);
    std::size_t knows = 0, sworn = 0;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        const Id liege = w.planets[at(p)].liege;
        if (liege == kNone || w.planets[at(liege)].system == w.planets[at(p)].system) continue;
        ++sworn;
        knows += info::find(w.characters[at(w.planets[at(p)].governor)].facts, liege) != nullptr;
    }
    CHECK(sworn > 0);
    CHECK(knows == sworn);
    CHECK(w.ledger.courier_runs > 0);
}

TEST_CASE("roots pay merchant salaries monthly; members share on landing (SYS-9, INF-4)") {
    Config cfg = quiet();
    cfg.merchant.salary = 1e6;  // an offer nobody refuses
    World w = new_world(cfg, 26);
    const Id root = w.map.seats[0];
    const Id id = add_trader(w, root, ShipClass::Freighter, 10000);
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) info::observe_market(w, w.characters[at(id)].facts, p);
    merchant::consider_salary(w, id, nullptr);
    REQUIRE(merchant::employer_root(w, id) == root);
    CHECK(chars::faction_of(w, w.characters[at(id)]) == root);
    const double before = w.characters[at(id)].wealth;
    // Once paid it buys ships and cargo, and may lose on them: look for the payment itself.
    double most = before;
    for (int h = 0; h < w.config.time.payment_days * 24; ++h) {
        advance(w, kHour);
        most = std::max(most, w.characters[at(id)].wealth);
    }
    CHECK(most > before + 0.9e6);
}

TEST_CASE("members meeting in open space share facts (SYS-15, TIM-6)") {
    Lab l = lab(27);
    World& w = l.w;
    const Id root = fealty::root_of(w, l.a);
    const Id gov = w.planets[at(root)].governor;
    const Id x = add_trader(w, l.a, ShipClass::Shuttle, 10000);
    const Id y = add_trader(w, l.a, ShipClass::Shuttle, 10000);
    contracts::sign(w, ContractKind::MerchantSalary, gov, x, 0, 30 * kDay);
    contracts::sign(w, ContractKind::MerchantSalary, gov, y, 0, 30 * kDay);
    w.characters[at(x)].activity = w.characters[at(y)].activity = Activity::Exploring;
    // Each knows something the other doesn't.
    info::observe_market(w, w.characters[at(x)].facts, l.b);
    const Id other = l.b == 0 ? 1 : 0;
    info::observe_market(w, w.characters[at(y)].facts, other);
    // With the gate's boost off they fly to it in open space, where ships meet (WLD-9).
    w.gates[at(w.map.groups[at(w.planets[at(l.a)].group)].node)].dark = w.now;
    REQUIRE(move::travel_to(w, x, l.b));
    REQUIRE(move::travel_to(w, y, l.b));
    REQUIRE(w.characters[at(x)].route[0].kind == LegKind::Space);
    advance(w, w.config.time.space_step_minutes * kMinute + 1);
    CHECK(w.ledger.meetings_shared == 1);
    CHECK(info::find(w.characters[at(x)].facts, other) != nullptr);
    CHECK(info::find(w.characters[at(y)].facts, l.b) != nullptr);
}

TEST_CASE("savings buy the ship that pays (SYS-8)") {
    World w = new_world(quiet(), 28);
    const Id id = add_trader(w, 0, ShipClass::Shuttle, 1e6);
    Character& c = w.characters[at(id)];
    c.risk = 0;
    // Food to spare here and none anywhere else, and it knows: the more it carries, the more it makes.
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        set_fill(w, p, kFood, p == 0 ? 10 : 0.01);
        info::observe_market(w, c.facts, p);
    }
    advance(w, kHour);
    const auto& ships = w.characters[at(id)].ships;
    REQUIRE(ships.size() == 1);  // a bigger ship in place of the shuttle, not beside it
    CHECK(kind_of(w.map.variants[at(ships[0])].cls).cargo >= 2);
    CHECK(w.ledger.ships_bought > 0);
}

TEST_CASE("a merchant has no more ships than its highest tier, all of that tier before it buys another (SYS-8)") {
    World w = new_world(quiet(), 28);
    const Id id = add_trader(w, 0, ShipClass::HeavyShuttle, 0);
    Character& c = w.characters[at(id)];
    const auto fleet = [&](std::initializer_list<ShipClass> classes) {
        c.ships.clear();
        for (ShipClass k : classes) c.ships.push_back(ships::variant(w.map, c.culture, k));
    };
    // What it buys next, and how many it gives up for it.
    const auto next = [&](bool drive) {
        const chars::NextShip n = chars::next_ship(w, id, chars::Path::Merchant, drive);
        REQUIRE(n.pick != kNone);
        return std::pair{w.map.variants[at(n.pick)].cls, n.out.size()};
    };
    using S = ShipClass;
    using Buy = std::pair<S, std::size_t>;
    c.risk = 0;
    CHECK(next(true) == Buy{S::Freighter, 1});  // one heavy shuttle is all it may have
    CHECK(next(false) == Buy{S::Hauler, 1});
    fleet({S::Freighter});
    CHECK(next(true) == Buy{S::Freighter, 0});  // a cautious one: a second
    c.risk = 1;
    CHECK(next(true) == Buy{S::HeavyFreighter, 1});  // a bold one: a bigger one
    c.risk = 0;
    fleet({S::Freighter, S::Freighter});
    CHECK(next(true) == Buy{S::HeavyFreighter, 1});
    fleet({S::HeavyFreighter, S::Freighter});
    CHECK(next(true) == Buy{S::HeavyFreighter, 1});  // the other up to it first
    CHECK(next(false) == Buy{S::HeavyHauler, 2});    // haulers and freighters don't mix
    fleet({S::HeavyFreighter, S::HeavyFreighter});
    CHECK(next(true) == Buy{S::HeavyFreighter, 0});
    fleet({S::HeavyFreighter, S::HeavyFreighter, S::HeavyFreighter});
    CHECK(chars::next_ship(w, id, chars::Path::Merchant).pick == kNone);
}

TEST_CASE("a warrior has one ship until it's a warship, then by turns another warship and a capital ship (SYS-8)") {
    World w = new_world(quiet(), 28);
    const Id id = add_trader(w, 0, ShipClass::Shuttle, 0);
    Character& c = w.characters[at(id)];
    using S = ShipClass;
    const auto next = [&](chars::Path path = chars::Path::Warrior) {
        const chars::NextShip n = chars::next_ship(w, id, path);
        return n.pick == kNone ? std::pair{S::Shuttle, std::size_t{9}} : std::pair{w.map.variants[at(n.pick)].cls, n.out.size()};
    };
    const auto fleet = [&](std::initializer_list<S> classes) {
        c.ships.clear();
        for (S k : classes) c.ships.push_back(ships::variant(w.map, c.culture, k));
    };
    using Buy = std::pair<S, std::size_t>;
    c.risk = 1;
    CHECK(next() == Buy{S::Fighter, 1});
    c.risk = 0.6;
    CHECK(next() == Buy{S::Scout, 1});
    fleet({S::Fighter});
    CHECK(next() == Buy{S::Gunboat, 1});
    fleet({S::Scout});
    CHECK(next() == Buy{S::AdvancedScout, 1});
    fleet({S::AdvancedScout});
    CHECK(next() == Buy{S::Warship, 1});
    CHECK(next(chars::Path::Scout).second == 9);  // a sworn scout stops there
    fleet({S::Warship});
    CHECK(next() == Buy{S::Warship, 0});
    fleet({S::Warship, S::Warship});
    CHECK(next() == Buy{S::Capital, 1});
    fleet({S::Capital, S::Warship});
    CHECK(next() == Buy{S::Warship, 0});
    fleet({S::Capital, S::Capital, S::Capital, S::Capital});
    CHECK(next().second == 9);
}

TEST_CASE("some characters start established, in ships of most classes (GEN-9)") {
    Config cfg = quiet();
    cfg.chars.target = 400;
    const auto count = [&](double share) {
        cfg.gen.established = share;
        const World w = new_world(cfg, 28);
        std::array<int, kShipClassCount> n{};
        for (const Character& c : w.characters) {
            if (c.governs != kNone || c.pirate || c.ships.empty() || !c.contracts.empty()) continue;
            const ShipClass k = w.map.variants[at(c.ships.front())].cls;
            ++n[static_cast<std::size_t>(k)];
            CHECK(static_cast<int>(c.ships.size()) <= std::max<int>(1, kind_of(k).cargo));
        }
        return n;
    };
    const auto none = count(0), all = count(1);
    CHECK(std::accumulate(none.begin() + 1, none.end(), 0) == 0);
    CHECK(all[static_cast<std::size_t>(ShipClass::Shuttle)] == 0);
    for (ShipClass k : {ShipClass::HeavyShuttle, ShipClass::LatticeShuttle, ShipClass::Freighter, ShipClass::HeavyHauler, ShipClass::Scout, ShipClass::Gunboat}) {
        CHECK(all[static_cast<std::size_t>(k)] > 0);
    }
}

TEST_CASE("a broke character sells ships until solvent, keeping one (PIR-4)") {
    World w = new_world(quiet(), 29);
    w.config.hire.bonus_months = 0;  // not hired as a commander (MIL-23)
    const Id id = add_trader(w, 0, ShipClass::Freighter, -1000);
    Character& c = w.characters[at(id)];
    c.ships.push_back(ships::variant(w.map, c.culture, ShipClass::Shuttle));
    c.activity = Activity::Mission;  // keep it still
    advance(w, (w.config.chars.broke_days + 2) * kDay);
    CHECK(w.characters[at(id)].ships.size() == 1);
    CHECK(w.characters[at(id)].wealth > 0);
}

TEST_CASE("the population is topped up to char.target (SYS-18)") {
    Config cfg = test::small();
    World w = new_world(cfg, 30);
    int killed = 0;
    for (Character& c : w.characters) {
        if (c.governs == kNone && killed < 10) c.alive = false, ++killed;
    }
    advance(w, kDay);
    std::int64_t alive = 0;
    for (const Character& c : w.characters) alive += c.alive;
    CHECK(alive == cfg.chars.target - 10 + cfg.chars.spawn_per_day);
    advance(w, 5 * kDay);
    alive = 0;
    for (const Character& c : w.characters) alive += c.alive;
    CHECK(alive == cfg.chars.target);
}

TEST_CASE("only a character's latest wake decides") {
    World w = new_world(quiet(), 31);
    const Id id = add_trader(w, 0, ShipClass::Shuttle, 100);
    chars::wake(w, id, w.now + kDay);
    chars::wake(w, id, w.now + 2 * kDay);
    int pending = 0, current = 0;
    for (const Event& e : w.events.raw()) {
        if (e.kind != EventKind::CharDecide || e.record != id) continue;
        ++pending;
        current += static_cast<std::uint32_t>(e.a) == w.characters[at(id)].wake_seq;
    }
    CHECK(pending == 3);  // spawning woke it too
    CHECK(current == 1);
}

TEST_CASE("characters keep the world deterministic and saveable") {
    World a = new_world(test::small(), 32);
    advance(a, 40 * kDay + 5 * kHour);
    World b = load_world(save_world(a));
    advance(a, 40 * kDay);
    advance(b, 40 * kDay);
    CHECK(state_hash(a) == state_hash(b));
    CHECK(a.ledger.trips > 0);
}

TEST_CASE("errands: one way, for one tier-1 hull, paid as free money (MSN-13, MSN-14, MSN-5)") {
    World w = new_world(quiet(), 41);
    Id from = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && from == kNone; ++p) {
        if (w.planets[at(p)].pirate) continue;
        for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
            // In open space, as passengers fly (MSN-13).
            if (q != p && !w.planets[at(q)].pirate && w.derived.travel(p, q, false) <= w.config.passenger.max_days) from = p;
        }
    }
    REQUIRE(from != kNone);
    const Id id = chars::spawn(w, from);
    const Id run = missions::post_errand(w, from, id, nullptr);
    REQUIRE(run != kNone);
    Character& c = w.characters[at(id)];
    CHECK(missions::qualifies(w, id, w.missions[at(run)]));
    // Past the bottom rung, it isn't offered.
    c.ships.push_back(ships::variant(w.map, c.culture, ShipClass::Freighter));
    CHECK(!missions::qualifies(w, id, w.missions[at(run)]));
    c.ships.pop_back();
    const double wealth = c.wealth, free0 = w.ledger.free_money;
    missions::take(w, id, run, nullptr);
    REQUIRE(c.mission == run);
    const double pay = w.missions[at(run)].pay;
    for (int d = 0; d < 30 && w.missions[at(run)].state == MissionState::Taken; ++d) advance(w, kDay);
    CHECK(w.missions[at(run)].state == MissionState::Done);
    CHECK(w.ledger.passenger_fares == doctest::Approx(pay));
    CHECK(w.ledger.free_money - free0 == doctest::Approx(pay));
    CHECK(c.wealth + c.cargo_cost > wealth);  // it may have spent the fare on a cargo since
}
