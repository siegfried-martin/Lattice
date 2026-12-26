#include <cmath>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include <doctest.h>
#include "helpers.hpp"
#include "lattice/save.hpp"
#include "lattice/stage.hpp"
#include "politics/opinion.hpp"
#include "pirates/pirates.hpp"

using namespace lattice;
using test::gun;
using test::gun1;
using test::gun2;
using test::gun3;

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// A character with these ships in open space on a long leg, its own planet to another.
Id flying(World& w, ShipClass cls, int n, bool pirate, Activity activity) {
    for (Id id = 0; id < static_cast<Id>(w.characters.size()); ++id) {
        Character& c = w.characters[at(id)];
        if (id == w.player || !c.alive || c.governs != kNone || c.stewards != kNone || c.planet == kNone || c.army != kNone || c.escort != kNone || c.escorting != kNone) continue;
        c.ships.assign(static_cast<std::size_t>(n), ships::variant(w.map, c.culture, cls));
        c.pirate = pirate;
        for (Id k : std::vector<Id>(c.contracts)) contracts::end(w, k);
        c.mission = kNone;
        const Planet& p = w.planets[at(c.planet)];
        const Id to = c.planet == 0 ? 1 : 0;
        REQUIRE(move::start_route(w, id, {{.kind = LegKind::Space, .x0 = p.x, .y0 = p.y, .x1 = p.x + 1, .y1 = p.y, .to_planet = to}}));
        c.activity = activity;
        return id;
    }
    FAIL("nobody to fly");
    return kNone;
}

}  // namespace

TEST_CASE("the player is a character that decides nothing, and is left alone by the simulation's encounters (CHR-17, ARC-13)") {
    World w = new_world(test::small(), 3);
    const Id me = stage::join(w, 0);
    CHECK(w.player == me);
    CHECK(w.characters[at(me)].wealth == w.config.chars.start_wealth);
    stage::place(w, 1.5, 1.5, false);
    advance(w, 20 * kDay);
    const Character& c = w.characters[at(me)];
    CHECK(c.alive);
    CHECK(c.planet == kNone);
    CHECK(c.battle == kNone);
    CHECK(move::position(w, c).first == 1.5);
    CHECK(c.wealth < w.config.chars.start_wealth);  // it pays its way (SYS-21)
    stage::dock(w, 1);
    CHECK(w.characters[at(me)].planet == 1);
    const double before = w.characters[at(me)].wealth, quote = stage::fuel_quote(w, 1, 5);
    CHECK(quote > 0);
    CHECK(stage::refuel(w, 1, 5) == doctest::Approx(quote).epsilon(0.05));
    CHECK(w.characters[at(me)].wealth < before);
}

TEST_CASE("the player's character is saved with the world, and a world without one runs as before (ARC-9)") {
    World w = new_world(test::small(), 3);
    stage::join(w, 0);
    stage::place(w, 1, 1, false);
    advance(w, 3 * kDay);
    const World back = load_world(save_world(w));
    CHECK(back.player == w.player);
    CHECK(save_world(back) == save_world(w));
}

TEST_CASE("a pirate out raiding sets on the player if it's strong enough, and one not raiding doesn't (PIR-9, SYS-14)") {
    World w = new_world(test::small(), 3);
    stage::join(w, 0);
    stage::place(w, 1, 1, false);
    const Id raider = flying(w, ShipClass::Gunship, 1, true, Activity::Raiding);
    CHECK(stage::would_attack(w, raider));
    w.characters[at(raider)].activity = Activity::Idle;
    CHECK_FALSE(stage::would_attack(w, raider));
    w.characters[at(raider)].activity = Activity::Raiding;
    pirates::set_relation(w, w.characters[at(w.player)], 50);  // a friend of theirs
    CHECK_FALSE(stage::would_attack(w, raider));
}

TEST_CASE("a fleet the game has taken stays put until it's released, then carries on from there (ARC-13)") {
    World w = new_world(test::small(), 3);
    stage::join(w, 0);
    stage::place(w, 1, 1, false);
    const Id id = flying(w, ShipClass::Gunship, 2, true, Activity::Raiding);
    advance(w, kDay);
    REQUIRE(stage::take(w, id));
    CHECK_FALSE(stage::take(w, id));
    advance(w, 30 * kDay);  // long past the end of its leg
    CHECK(w.characters[at(id)].planet == kNone);
    const double x = w.characters[at(id)].route[0].x0 + 0.5, y = w.characters[at(id)].route[0].y0 + 0.1;
    stage::release(w, id, x, y, false);
    CHECK(move::position(w, w.characters[at(id)]).first == doctest::Approx(x));
    CHECK_FALSE(stage::would_attack(w, id));  // not again so soon
    advance(w, 10 * kDay);
    CHECK(w.characters[at(id)].planet != kNone);
}

TEST_CASE("a ship destroyed on screen is gone from the simulation, with the cargo the rest can't hold (ARC-13)") {
    World w = new_world(test::small(), 3);
    stage::join(w, 0);
    const Id id = flying(w, ShipClass::Freighter, 2, false, Activity::Trading);
    Character& c = w.characters[at(id)];
    const double one = w.map.variants[at(c.ships[0])].cargo;
    c.cargo_good = kFood, c.cargo_qty = 2 * one;
    REQUIRE(stage::take(w, id));
    stage::ship_lost(w, id, 1);
    CHECK(c.ships.size() == 1);
    CHECK(c.cargo_qty == doctest::Approx(one));
    stage::ship_lost(w, id, 0);
    CHECK(w.characters[at(id)].ships.empty());
    CHECK(w.characters[at(id)].cargo_qty == 0);
    CHECK_FALSE(w.characters[at(id)].staged);
    CHECK((!w.characters[at(id)].alive || w.characters[at(id)].planet != kNone));  // dead, or its pod is down
}

TEST_CASE("retiming a leg keeps a traveller's place along it (ARC-13)") {
    World w = new_world(test::small(), 3);
    const Id id = flying(w, ShipClass::Freighter, 1, false, Activity::Trading);
    advance(w, kDay);
    const double x = move::position(w, w.characters[at(id)]).first;
    stage::retime(w, id, kNone, 40 * kDay);
    CHECK(move::position(w, w.characters[at(id)]).first == doctest::Approx(x).epsilon(0.001));
    advance(w, 39 * kDay);
    CHECK(w.characters[at(id)].planet == kNone);
    const auto leg = w.characters[at(id)].travel_seq;
    advance(w, 2 * kDay);
    CHECK((w.characters[at(id)].planet != kNone || w.characters[at(id)].travel_seq != leg));  // down, or off again since
}

TEST_CASE("travellers: everyone on the move is described, with the way a Lattice trip goes (ARC-13)") {
    World w = new_world(test::small(), 3);
    stage::join(w, 0);
    int lanes = 0, lattice = 0;
    for (int day = 0; day < 60; ++day) {
        advance(w, kDay);
        for (const bool on : {false, true}) {
            for (const stage::Traveller& t : stage::travellers(w, 0, 0, 1e9, on)) {
                CHECK(t.leader != w.player);
                CHECK_FALSE(t.ships.empty());
                CHECK(t.speed > 0);
                CHECK((t.kind == LegKind::Lattice) == on);
                if (on) {
                    ++lattice;
                    REQUIRE(t.nodes.size() >= 2);
                    CHECK(t.nodes.front() == t.from.node);
                    CHECK(t.nodes.back() == t.to.node);
                }
                if (t.gate != kNone) {
                    ++lanes;
                    CHECK(t.lane_planet != kNone);
                    CHECK(t.lane_from < t.lane_to);
                }
            }
        }
    }
    CHECK(lanes > 0);
    CHECK(lattice > 0);
}

TEST_CASE("in port: everyone with a ship down at a planet, and nobody who's under way or gathering with an army (ARC-13)") {
    World w = new_world(test::small(), 3);
    const Id me = stage::join(w, 0);
    int seen = 0;
    for (int day = 0; day < 60; ++day) {
        advance(w, kDay);
        std::vector<bool> away(w.characters.size(), false);
        for (const bool on : {false, true}) {
            for (const stage::Traveller& t : stage::travellers(w, 0, 0, 1e9, on)) {
                for (const stage::Ship& s : t.ships) away[at(s.owner)] = true;
            }
        }
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
            for (const stage::Traveller& t : stage::in_port(w, p)) {
                ++seen;
                CHECK(t.from.planet == p);
                CHECK_FALSE(t.ships.empty());
                for (const stage::Ship& s : t.ships) {
                    CHECK(s.owner != me);
                    CHECK_FALSE(away[at(s.owner)]);
                }
            }
        }
    }
    CHECK(seen > 0);
}

TEST_CASE("firing on a faction's ship makes its patrols hostile, until the player lands elsewhere (SYS-17)") {
    World w = new_world(test::small(), 3);
    stage::join(w, 0);
    stage::place(w, 1, 1, false);
    const Id governor = w.planets[1].governor;
    stage::provoked(w, governor);
    const Id root = chars::faction_of(w, w.characters[at(governor)]);
    CHECK(w.characters[at(w.player)].flagged == root);
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (chars::faction_of(w, w.characters[at(w.planets[at(p)].governor)]) == root) continue;
        stage::dock(w, p);
        break;
    }
    CHECK(w.characters[at(w.player)].flagged == kNone);
}

namespace {

// Two gunship fleets in open space, a pirate's and another's, in a battle the game has taken.
struct Staged {
    World w = new_world(test::small(), 3);
    Id pirate = kNone, lawful = kNone, battle = kNone;
};
Staged staged_battle() {
    Staged s;
    stage::join(s.w, 0);
    stage::place(s.w, 1, 1, false);
    s.pirate = flying(s.w, ShipClass::Gunship, 2, true, Activity::Raiding);
    s.lawful = flying(s.w, ShipClass::Gunship, 2, false, Activity::Patrolling);
    s.battle = stage::start_battle(s.w, s.pirate, s.lawful, 1, 1);
    REQUIRE(s.battle != kNone);
    REQUIRE(stage::take_battle(s.w, s.battle));
    return s;
}

}  // namespace

TEST_CASE("what those with a post make of the player is told, the strongest first (REL-2)") {
    World w = new_world(test::small(), 3);
    stage::join(w, 0);
    const Id a = w.planets[1].governor, b = w.planets[2].governor;
    REQUIRE(a != kNone);
    REQUIRE(b != kNone);
    opinion::seed(w, a, w.player, 80);
    opinion::seed(w, b, w.player, -90);
    const std::vector<stage::Regard> all = stage::regard(w);
    REQUIRE(all.size() >= 2);
    CHECK(all[0].who == b);
    CHECK(all[0].opinion == doctest::Approx(-90));
    CHECK(all[1].who == a);
    CHECK(stage::regard(w, 85).size() == 1);
}

TEST_CASE("a battle the game has taken goes no further until it's handed back (ARC-13, SYS-14)") {
    Staged s = staged_battle();
    CHECK_FALSE(stage::take_battle(s.w, s.battle));
    advance(s.w, 3 * kDay);
    CHECK(s.w.battles[at(s.battle)].alive);
    CHECK(s.w.battles[at(s.battle)].rounds == 0);
    CHECK(s.w.characters[at(s.pirate)].ships.size() == 2);
    const World back = load_world(save_world(s.w));
    CHECK(back.battles[at(s.battle)].staged);
    CHECK(stage::release_battle(s.w, s.battle, {{s.pirate, 1.1, 1}, {s.lawful, 1.2, 1}}, -1) == -1);
    CHECK(s.w.battles[at(s.battle)].x == doctest::Approx(1.15));
    advance(s.w, 3 * kDay);
    CHECK_FALSE(s.w.battles[at(s.battle)].alive);
}

TEST_CASE("the player's ship counts for the side they join (SYS-14)") {
    Staged s = staged_battle();
    s.w.characters[at(s.lawful)].ships.resize(1);
    s.w.characters[at(s.lawful)].ships[0] = ships::variant(s.w.map, s.w.characters[at(s.lawful)].culture, ShipClass::Scout);
    CHECK(stage::battle_stance(s.w, s.battle, 0, -1) == 0);
    CHECK(stage::battle_stance(s.w, s.battle, 1, -1) != 0);
    stage::fit(s.w, gun3);
    CHECK(stage::battle_stance(s.w, s.battle, 1, 1) == 0);
}

TEST_CASE("a side with nobody left has lost, and the winners remember who helped (ARC-13, REL-3)") {
    Staged s = staged_battle();
    const Id me = s.w.player;
    const double before = opinion::get(s.w, s.lawful, me);
    stage::battle_ship_lost(s.w, s.battle, s.pirate, 0, s.lawful, 1);
    CHECK(s.w.characters[at(s.pirate)].ships.size() == 1);
    CHECK(s.w.characters[at(s.pirate)].battle == s.battle);
    stage::battle_ship_lost(s.w, s.battle, s.pirate, 0, me, 1);
    CHECK(s.w.characters[at(s.pirate)].battle == kNone);
    CHECK(stage::release_battle(s.w, s.battle, {{s.lawful, 1.3, 1}}, 1) == 1);
    CHECK_FALSE(s.w.battles[at(s.battle)].alive);
    CHECK(s.w.characters[at(s.lawful)].battle == kNone);
    CHECK(move::position(s.w, s.w.characters[at(s.lawful)]).first == doctest::Approx(1.3));
    CHECK(opinion::get(s.w, s.lawful, me) > before);
}

TEST_CASE("a player who destroys a pirate for a faction is owed the bounty by it (MIL-18)") {
    Staged s = staged_battle();
    const Id governor = s.w.planets[0].governor;
    Character& c = s.w.characters[at(s.lawful)];
    contracts::sign(s.w, ContractKind::Service, governor, s.lawful, 1, 30 * kDay);
    const Id root = chars::faction_of(s.w, c);
    REQUIRE(root >= 0);
    const double price = s.w.map.variants[at(s.w.characters[at(s.pirate)].ships[0])].price;
    const double owed = stage::battle_ship_lost(s.w, s.battle, s.pirate, 0, s.w.player, 1);
    CHECK(owed == doctest::Approx(price * s.w.config.bounty.share));
    const auto& list = s.w.planets[at(root)].bounties;
    CHECK(std::any_of(list.begin(), list.end(), [&](const Owed& o) { return o.character == s.w.player && o.amount == doctest::Approx(owed); }));
    CHECK(stage::battle_ship_lost(s.w, s.battle, s.pirate, 0, s.w.player, 0) == 0);  // not for the pirates' side
}

TEST_CASE("a fleet that gets away from a battle on screen goes on from where it is (SYS-14)") {
    Staged s = staged_battle();
    s.w.characters[at(s.lawful)].activity = Activity::Exploring;  // on no mission it could come home from
    stage::battle_away(s.w, s.battle, {{s.pirate, 2, 1}});
    CHECK(s.w.characters[at(s.pirate)].battle == kNone);
    CHECK(move::position(s.w, s.w.characters[at(s.pirate)]).first == doctest::Approx(2));
    CHECK(stage::release_battle(s.w, s.battle, {}, -1) == 1);
    advance(s.w, 20 * kDay);
    CHECK(s.w.characters[at(s.pirate)].planet != kNone);
}

TEST_CASE("a pirate's ship the player destroys is paid for by whoever holds the sector (MIL-18)") {
    World w = new_world(test::small(), 3);
    stage::join(w, 0);
    const Planet& p = w.planets[0];
    stage::place(w, p.x, p.y, false);
    const Id pirate = flying(w, ShipClass::Gunship, 2, true, Activity::Raiding);
    CHECK(stage::ship_lost(w, pirate, 0) == 0);
    const double price = w.map.variants[at(w.characters[at(pirate)].ships[0])].price;
    const double owed = stage::ship_lost(w, pirate, 0, true);
    CHECK(owed == doctest::Approx(price * w.config.bounty.share));
    CHECK(stage::owed(w) == doctest::Approx(owed));
    const double had = w.characters[at(w.player)].wealth;
    advance(w, 35 * kDay);
    CHECK(stage::owed(w) < owed);
    CHECK(w.characters[at(w.player)].wealth != had);
}
