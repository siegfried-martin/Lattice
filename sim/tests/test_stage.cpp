#include <cmath>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include <doctest.h>
#include "helpers.hpp"
#include "lattice/save.hpp"
#include "lattice/stage.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "war/armies.hpp"
#include "war/defences.hpp"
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
        if (is_player(w, id) || !c.alive || c.governs != kNone || c.stewards != kNone || c.planet == kNone || c.army != kNone || c.escort != kNone || c.escorting != kNone) continue;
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
    CHECK(the_player(w) == me);
    CHECK(w.characters[at(me)].wealth == w.config.player.start_wealth);
    stage::place(w, the_player(w), 1.5, 1.5, false);
    advance(w, 20 * kDay);
    const Character& c = w.characters[at(me)];
    CHECK(c.alive);
    CHECK(c.planet == kNone);
    CHECK(c.battle == kNone);
    CHECK(move::position(w, c).first == 1.5);
    CHECK(c.wealth == w.config.player.start_wealth);  // the ship they fly costs nothing by the day (SYS-21, MIL-40)
    stage::dock(w, the_player(w), 1);
    CHECK(w.characters[at(me)].planet == 1);
    const double before = w.characters[at(me)].wealth, quote = stage::fuel_quote(w, 1, 5);
    CHECK(quote > 0);
    CHECK(stage::refuel(w, the_player(w), 1, 5) == doctest::Approx(quote).epsilon(0.05));
    CHECK(w.characters[at(me)].wealth < before);
}

TEST_CASE("the world keeps a list of players, with what it keeps for each; nobody's a player in a world nobody plays (NET-6, MOD-16)") {
    World w = new_world(test::small(), 3);
    CHECK(w.players.empty());
    CHECK(the_player(w) == kNone);
    CHECK(!is_player(w, kNone));  // nobody isn't the player there's none of
    CHECK(!is_player(w, 0));
    CHECK(player_of(w, 0) == nullptr);
    CHECK(lone(w).scrap == 0);  // to read, it's as for a player who's done nothing
    CHECK(lone(w).refits.empty());

    const Id me = stage::join(w, 0);
    REQUIRE(w.players.size() == 1);
    CHECK(the_player(w) == me);
    CHECK(is_player(w, me));
    CHECK(!is_player(w, kNone));
    CHECK(!is_player(w, me == 0 ? 1 : 0));
    REQUIRE(player_of(w, me) != nullptr);
    CHECK(player_of(w, me) == &w.players[0]);
    CHECK(player_of(w, me == 0 ? 1 : 0) == nullptr);

    // What's kept is kept for them, by their character.
    port::felled(w, the_player(w), ShipClass::Fighter);
    CHECK(player_of(w, me)->prowess > 0);
    ships::set_refit(w, w.characters[at(me)], 0, {.variant = w.characters[at(me)].ships[0], .parts = "x"});
    CHECK(player_of(w, me)->refits.size() == 1);
    ships::set_refit(w, w.characters[at(me == 0 ? 1 : 0)], 0, {.variant = 0, .parts = "x"});  // nobody else has any
    CHECK(player_of(w, me)->refits.size() == 1);
    const Character copy = w.characters[at(me)];
    CHECK(ships::refit_of(w, copy, 0) == nullptr);  // nor does a copy of them

    // Starting over is the same player with a new character.
    const Id again = stage::start_over(w, me, 0);
    CHECK(w.players.size() == 1);
    CHECK(again != me);
    CHECK(is_player(w, again));
    CHECK(!is_player(w, me));
    CHECK(player_of(w, again)->refits.empty());
    CHECK(player_of(w, again)->prowess > 0);  // what they've done is still theirs

    const World back = load_world(save_world(w));
    REQUIRE(back.players.size() == 1);
    CHECK(back.players[0].character == again);
    CHECK(back.players[0].prowess == w.players[0].prowess);
}

TEST_CASE("two players in one world: each call is for the player it names, and nothing of one's is the other's (NET-6)") {
    World w = new_world(test::small(), 3);
    const Id a = stage::join(w, 0), b = stage::join(w, 1);
    REQUIRE(w.players.size() == 2);
    CHECK(a != b);
    CHECK(is_player(w, a));
    CHECK(is_player(w, b));
    CHECK(player_of(w, a) != player_of(w, b));
    CHECK(the_player(w) == a);  // the first is still the first

    // Each lands where they are, and trades with their own money for their own hold.
    stage::dock(w, a, 0);
    stage::dock(w, b, 1);
    CHECK(w.characters[at(a)].planet == 0);
    CHECK(w.characters[at(b)].planet == 1);
    const double had_a = w.characters[at(a)].wealth, had_b = w.characters[at(b)].wealth;
    const port::Deal got = port::buy(w, a, kFood, 2);
    CHECK(got.qty > 0);
    CHECK(w.characters[at(a)].wealth < had_a);
    CHECK(w.characters[at(b)].wealth == had_b);
    CHECK(w.characters[at(b)].cargo_qty == 0);
    stage::grant(w, b, 500);
    CHECK(w.characters[at(b)].wealth == had_b + 500);
    CHECK(w.characters[at(a)].wealth == had_a - got.money);

    // What the world keeps is kept for each.
    port::felled(w, b, ShipClass::Fighter);
    CHECK(player_of(w, a)->prowess == 0);
    CHECK(player_of(w, b)->prowess > 0);
    port::salvage(w, a, 1000);
    CHECK(player_of(w, a)->scrap > 0);
    CHECK(player_of(w, b)->scrap == 0);
    port::seek(w, b, true);
    CHECK(!port::sought(w, a));
    CHECK(port::sought(w, b));

    // Starting over is for the one who does.
    const Id b2 = stage::start_over(w, b, 1);
    CHECK(w.players.size() == 2);
    CHECK(is_player(w, a));
    CHECK(is_player(w, b2));
    CHECK(!is_player(w, b));
    CHECK(stage::start_over(w, b, 1) == kNone);  // who's no longer a player

    // Somebody who isn't a player is nobody to these: nothing's done, and nothing's kept.
    Id other = 0;
    while (is_player(w, other)) ++other;
    const double theirs = w.characters[at(other)].wealth;
    stage::grant(w, other, 500);
    port::felled(w, other, ShipClass::Fighter);
    port::seek(w, other, true);
    CHECK(w.characters[at(other)].wealth == theirs);
    CHECK(!port::sought(w, other));
    CHECK(port::buy(w, other, kFood, 1).qty == 0);
    CHECK(port::market(w, other).empty());
    CHECK(stage::owed(w, other) == 0);

    // Both come back from a save, and the days go by with two of them.
    advance(w, 3 * kDay);
    const World back = load_world(save_world(w));
    REQUIRE(back.players.size() == 2);
    CHECK(back.players[0].character == a);
    CHECK(back.players[1].character == b2);
    CHECK(save_world(back) == save_world(w));
}

TEST_CASE("the player's character is saved with the world, and a world without one runs as before (ARC-9)") {
    World w = new_world(test::small(), 3);
    stage::join(w, 0);
    stage::place(w, the_player(w), 1, 1, false);
    advance(w, 3 * kDay);
    const World back = load_world(save_world(w));
    CHECK(the_player(back) == the_player(w));
    CHECK(save_world(back) == save_world(w));
}

TEST_CASE("a pirate out raiding sets on the player if it's strong enough, and one not raiding doesn't (PIR-9, SYS-14)") {
    World w = new_world(test::small(), 3);
    stage::join(w, 0);
    stage::place(w, the_player(w), 1, 1, false);
    const Id raider = flying(w, ShipClass::Gunboat, 1, true, Activity::Raiding);
    CHECK(stage::would_attack(w, the_player(w), raider));
    w.characters[at(raider)].activity = Activity::Idle;
    CHECK_FALSE(stage::would_attack(w, the_player(w), raider));
    w.characters[at(raider)].activity = Activity::Raiding;
    pirates::set_relation(w, w.characters[at(the_player(w))], 50);  // a friend of theirs
    CHECK_FALSE(stage::would_attack(w, the_player(w), raider));
}

TEST_CASE("the player can pay pirates off, and firing on one ends it (PIR-25)") {
    World w = new_world(test::small(), 3);
    stage::join(w, 0);
    stage::place(w, the_player(w), 1, 1, false);
    const Id raider = flying(w, ShipClass::Gunboat, 1, true, Activity::Raiding);
    Character& c = w.characters[at(the_player(w))];
    c.wealth = 5000;
    const stage::Tribute t = stage::tribute(w, the_player(w));
    REQUIRE(t.fee > 0);
    CHECK(t.cash == doctest::Approx(t.fee));
    CHECK(stage::would_attack(w, the_player(w), raider));
    REQUIRE(stage::pay_tribute(w, the_player(w), raider));
    CHECK(c.wealth == doctest::Approx(5000 - t.fee));
    CHECK_FALSE(stage::would_attack(w, the_player(w), raider));
    CHECK(port::area(w, the_player(w), 1, 1).paid == doctest::Approx(t.days));
    stage::crossed(w, the_player(w), kPirates);
    CHECK(port::area(w, the_player(w), 1, 1).paid == 0);
    CHECK_FALSE(port::area(w, the_player(w), 1, 1).spared);
    c.wealth = 0;
    CHECK_FALSE(stage::pay_tribute(w, the_player(w), raider));
}

TEST_CASE("the player pays somebody they've hailed, if they have it: a character gets it, and nobody in particular's is gone (DLG-8)") {
    World w = new_world(test::small(), 3);
    stage::join(w, 0);
    stage::place(w, the_player(w), 1, 1, false);
    const Id helper = flying(w, ShipClass::Gunboat, 1, false, Activity::Patrolling);
    Character& c = w.characters[at(the_player(w))];
    c.wealth = 1000;
    const double had = w.characters[at(helper)].wealth, sunk = w.ledger.money_sunk;
    REQUIRE(stage::pay(w, the_player(w), helper, 400));
    CHECK(c.wealth == doctest::Approx(600));
    CHECK(w.characters[at(helper)].wealth == doctest::Approx(had + 400));
    CHECK(w.ledger.money_sunk == doctest::Approx(sunk));
    REQUIRE(stage::pay(w, the_player(w), kNone, 100));
    CHECK(c.wealth == doctest::Approx(500));
    CHECK(w.ledger.money_sunk == doctest::Approx(sunk + 100));
    CHECK_FALSE(stage::pay(w, the_player(w), helper, 501));  // they haven't got it
    CHECK_FALSE(stage::pay(w, the_player(w), helper, 0));
    CHECK_FALSE(stage::pay(w, the_player(w), the_player(w), 10));
    w.characters[at(helper)].alive = false;
    CHECK_FALSE(stage::pay(w, the_player(w), helper, 10));
    CHECK(c.wealth == doctest::Approx(500));
    // And paid by nobody in particular, it's free money, and counted (EVT-1, MSN-5).
    const double free = w.ledger.free_money;
    stage::earn(w, the_player(w), 250);
    stage::earn(w, the_player(w), 0);
    stage::earn(w, the_player(w), -5);
    CHECK(c.wealth == doctest::Approx(750));
    CHECK(w.ledger.free_money == doctest::Approx(free + 250));
}

TEST_CASE("a fleet the game has taken stays put until it's released, then carries on from there (ARC-13)") {
    World w = new_world(test::small(), 3);
    stage::join(w, 0);
    stage::place(w, the_player(w), 1, 1, false);
    const Id id = flying(w, ShipClass::Gunboat, 2, true, Activity::Raiding);
    advance(w, kDay);
    REQUIRE(stage::take(w, id));
    CHECK_FALSE(stage::take(w, id));
    advance(w, 30 * kDay);  // long past the end of its leg
    CHECK(w.characters[at(id)].planet == kNone);
    const double x = w.characters[at(id)].route[0].x0 + 0.5, y = w.characters[at(id)].route[0].y0 + 0.1;
    stage::release(w, the_player(w), id, x, y, false);
    CHECK(move::position(w, w.characters[at(id)]).first == doctest::Approx(x));
    CHECK_FALSE(stage::would_attack(w, the_player(w), id));  // not again so soon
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
    stage::ship_lost(w, the_player(w), id, 1);
    CHECK(c.ships.size() == 1);
    CHECK(c.cargo_qty == doctest::Approx(one));
    stage::ship_lost(w, the_player(w), id, 0);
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
    Config cfg = test::small();
    cfg.gen.established = 0.5;  // or hardly anyone has a drive yet
    World w = new_world(cfg, 3);
    stage::join(w, 0);
    int lanes = 0, lattice = 0;
    for (int day = 0; day < 60; ++day) {
        advance(w, kDay);
        for (const bool on : {false, true}) {
            for (const stage::Traveller& t : stage::travellers(w, 0, 0, 1e9, on)) {
                CHECK(!is_player(w, t.leader));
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
    stage::place(w, the_player(w), 1, 1, false);
    const Id governor = w.planets[1].governor;
    stage::provoked(w, the_player(w), governor);
    const Id root = chars::faction_of(w, w.characters[at(governor)]);
    CHECK(w.characters[at(the_player(w))].flagged == root);
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (chars::faction_of(w, w.characters[at(w.planets[at(p)].governor)]) == root) continue;
        stage::dock(w, the_player(w), p);
        break;
    }
    CHECK(w.characters[at(the_player(w))].flagged == kNone);
}

namespace {

// Two gunboat fleets in open space, a pirate's and another's, in a battle the game has taken.
struct Staged {
    World w = new_world(test::small(), 3);
    Id pirate = kNone, lawful = kNone, battle = kNone;
};
Staged staged_battle() {
    Staged s;
    stage::join(s.w, 0);
    stage::place(s.w, the_player(s.w), 1, 1, false);
    s.pirate = flying(s.w, ShipClass::Gunboat, 2, true, Activity::Raiding);
    s.lawful = flying(s.w, ShipClass::Gunboat, 2, false, Activity::Patrolling);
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
    opinion::seed(w, a, the_player(w), 80);
    opinion::seed(w, b, the_player(w), -90);
    const std::vector<stage::Regard> all = stage::regard(w, the_player(w));
    REQUIRE(all.size() >= 2);
    CHECK(all[0].who == b);
    CHECK(all[0].opinion == doctest::Approx(-90));
    CHECK(all[1].who == a);
    CHECK(stage::regard(w, the_player(w), 85).size() == 1);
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
    CHECK(stage::release_battle(s.w, the_player(s.w), s.battle, {{s.pirate, 1.1, 1}, {s.lawful, 1.2, 1}}, -1) == -1);
    CHECK(s.w.battles[at(s.battle)].x == doctest::Approx(1.15));
    advance(s.w, 3 * kDay);
    CHECK_FALSE(s.w.battles[at(s.battle)].alive);
}

TEST_CASE("the player's ship counts for the side they join (SYS-14)") {
    Staged s = staged_battle();
    s.w.characters[at(s.lawful)].ships.resize(1);
    s.w.characters[at(s.lawful)].ships[0] = ships::variant(s.w.map, s.w.characters[at(s.lawful)].culture, ShipClass::Scout);
    CHECK(stage::battle_stance(s.w, the_player(s.w), s.battle, 0, -1) == 0);
    CHECK(stage::battle_stance(s.w, the_player(s.w), s.battle, 1, -1) != 0);
    stage::fit(s.w, the_player(s.w), gun3);
    CHECK(stage::battle_stance(s.w, the_player(s.w), s.battle, 1, 1) == 0);
}

TEST_CASE("a side with nobody left has lost, and the winners remember who helped (ARC-13, REL-3)") {
    Staged s = staged_battle();
    const Id me = the_player(s.w);
    const double before = opinion::get(s.w, s.lawful, me);
    stage::battle_ship_lost(s.w, the_player(s.w), s.battle, s.pirate, 0, s.lawful, 1);
    CHECK(s.w.characters[at(s.pirate)].ships.size() == 1);
    CHECK(s.w.characters[at(s.pirate)].battle == s.battle);
    stage::battle_ship_lost(s.w, the_player(s.w), s.battle, s.pirate, 0, me, 1);
    CHECK(s.w.characters[at(s.pirate)].battle == kNone);
    CHECK(stage::release_battle(s.w, the_player(s.w), s.battle, {{s.lawful, 1.3, 1}}, 1) == 1);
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
    const double owed = stage::battle_ship_lost(s.w, the_player(s.w), s.battle, s.pirate, 0, the_player(s.w), 1);
    CHECK(owed == doctest::Approx(price * s.w.config.bounty.share * s.w.config.player.pay));
    const auto& list = s.w.planets[at(root)].bounties;
    CHECK(std::any_of(list.begin(), list.end(), [&](const Owed& o) { return o.character == the_player(s.w) && o.amount == doctest::Approx(owed / s.w.config.player.pay); }));
    CHECK(stage::battle_ship_lost(s.w, the_player(s.w), s.battle, s.pirate, 0, the_player(s.w), 0) == 0);  // not for the pirates' side
}

TEST_CASE("a fleet that gets away from a battle on screen goes on from where it is (SYS-14)") {
    Staged s = staged_battle();
    s.w.characters[at(s.lawful)].activity = Activity::Exploring;  // on no mission it could come home from
    stage::battle_away(s.w, s.battle, {{s.pirate, 2, 1}});
    CHECK(s.w.characters[at(s.pirate)].battle == kNone);
    CHECK(move::position(s.w, s.w.characters[at(s.pirate)]).first == doctest::Approx(2));
    CHECK(stage::release_battle(s.w, the_player(s.w), s.battle, {}, -1) == 1);
    advance(s.w, 20 * kDay);
    CHECK(s.w.characters[at(s.pirate)].planet != kNone);
}

TEST_CASE("a pirate's ship the player destroys is paid for by whoever holds the sector (MIL-18)") {
    World w = new_world(test::small(), 3);
    stage::join(w, 0);
    const Planet& p = w.planets[0];
    stage::place(w, the_player(w), p.x, p.y, false);
    const Id pirate = flying(w, ShipClass::Gunboat, 2, true, Activity::Raiding);
    CHECK(stage::ship_lost(w, the_player(w), pirate, 0) == 0);
    const double price = w.map.variants[at(w.characters[at(pirate)].ships[0])].price;
    const double owed = stage::ship_lost(w, the_player(w), pirate, 0, true);
    CHECK(owed == doctest::Approx(price * w.config.bounty.share * w.config.player.pay));
    CHECK(lone(w).scrap > 0);
    CHECK(stage::owed(w, the_player(w)) == doctest::Approx(owed));
    const double had = w.characters[at(the_player(w))].wealth;
    advance(w, 35 * kDay);
    CHECK(stage::owed(w, the_player(w)) < owed);
    CHECK(w.characters[at(the_player(w))].wealth != had);
}

namespace {

// A planet of one faction, and one of another to come at it from.
std::pair<Id, Id> rivals(const World& w) {
    for (Id a = 0; a < static_cast<Id>(w.planets.size()); ++a) {
        for (Id b = 0; b < static_cast<Id>(w.planets.size()); ++b) {
            if (!w.planets[at(a)].pirate && !w.planets[at(b)].pirate && w.planets[at(a)].governor != kNone && !fealty::same_faction(w, a, b)) return {a, b};
        }
    }
    FAIL("one faction");
    return {kNone, kNone};
}

}  // namespace

TEST_CASE("a siege fought on screen: its days wear nothing down, and the planet falls once its near defences are destroyed (OPN-4, MIL-10)") {
    World w = new_world(test::small(), 3);
    stage::join(w, 0);
    const auto [t, from] = rivals(w);
    Planet& p = w.planets[at(t)];
    p.levels[0] = 3, p.levels[1] = 2;
    p.stations = defences::full_stations(w, t), p.defence = defences::full_planet(w, t);
    CHECK_FALSE(stage::take_siege(w, t));  // there's none
    const Id siege = stage::start_siege(w, t, from, std::vector<ShipClass>(12, ShipClass::Capital));
    REQUIRE(siege != kNone);
    REQUIRE(stage::take_siege(w, t));
    CHECK_FALSE(stage::take_siege(w, t));
    CHECK(stage::siege_at(w, t).staged);
    advance(w, 3 * kDay);
    REQUIRE(w.sieges[at(siege)].alive);
    CHECK(w.planets[at(t)].stations == doctest::Approx(defences::full_stations(w, t)));
    CHECK_FALSE(w.sieges[at(siege)].power_days.empty());  // but whoever's there is there
    for (Id h : armies::holders(w, t)) CHECK(w.characters[at(h)].battle == kNone);

    // Those holding it are lost one ship at a time, and its killer is owed.
    for (const stage::Traveller& h : stage::holding(w, t)) {
        for (std::size_t n = h.ships.size(); n > 0; --n) stage::siege_ship_lost(w, the_player(w), t, h.leader, n - 1, w.armies[at(w.sieges[at(siege)].army)].members[0], -1);
        CHECK((w.characters[at(h.leader)].ships.empty()));
    }
    CHECK(stage::siege_over(w, the_player(w), t, siege, -1) == 0);
    for (int i = 0; i < 3; ++i) CHECK(stage::defence_lost(w, t, 0));
    CHECK_FALSE(stage::defence_lost(w, t, 0));
    CHECK(w.planets[at(t)].stations == 0);
    CHECK(stage::siege_over(w, the_player(w), t, siege, -1) == 0);
    for (int i = 0; i < 2; ++i) CHECK(stage::defence_lost(w, t, 1));
    CHECK(stage::siege_over(w, the_player(w), t, siege, 0) == 2);
    CHECK_FALSE(w.sieges[at(siege)].alive);
    CHECK_FALSE(w.sieges[at(siege)].staged);
    CHECK(fealty::same_faction(w, from, t));
    CHECK(w.planets[at(t)].levels[0] == 2);  // those on the far side
    CHECK(w.planets[at(t)].down == std::array<std::int32_t, 2>{0, 0});
    const World back = load_world(save_world(w));
    CHECK(save_world(back) == save_world(w));
}

TEST_CASE("besiegers who lose enough give up, and what they destroyed stays down (OPN-4, MIL-10)") {
    World w = new_world(test::small(), 3);
    stage::join(w, 0);
    const auto [t, from] = rivals(w);
    Planet& p = w.planets[at(t)];
    p.levels[0] = 30, p.levels[1] = 6;
    p.stations = defences::full_stations(w, t), p.defence = defences::full_planet(w, t);
    const Id siege = stage::start_siege(w, t, from, std::vector<ShipClass>(12, ShipClass::Capital));
    REQUIRE(stage::take_siege(w, t));
    CHECK(stage::defence_lost(w, t, 0));
    // One mended aboard owes for it when it lands, and one that can't pay isn't mended.
    const Id army = w.sieges[at(siege)].army, someone = w.armies[at(army)].members.back();
    CHECK(stage::mended(w, t, someone, ShipClass::Fighter, 0.5, false));
    CHECK(w.characters[at(someone)].munitions > 0);
    w.characters[at(someone)].wealth = 0;
    CHECK_FALSE(stage::mended(w, t, someone, ShipClass::Fighter, 0.5, false));
    p.treasury = 1e7, p.stock[kParts] = 1e5;
    const double before = p.treasury;
    CHECK(stage::mended(w, t, p.governor, ShipClass::Fighter, 0.5, true));
    CHECK(p.treasury < before);
    int lost = 0;
    while (stage::siege_over(w, the_player(w), t, siege, 1) == 0 && lost < 12) {
        stage::siege_ship_lost(w, the_player(w), t, w.armies[at(army)].members.back(), 0, kNone, 1), ++lost;
    }
    CHECK(lost > 0);
    CHECK(lost < 12);  // before the last of them
    CHECK_FALSE(w.sieges[at(siege)].alive);
    CHECK_FALSE(fealty::same_faction(w, from, t));
    CHECK(w.planets[at(t)].siege == kNone);
    CHECK(w.planets[at(t)].down[0] == 1);
    CHECK(w.planets[at(t)].levels[0] == 30);
}

TEST_CASE("a siege handed back goes on by the day as it was left (OPN-4)") {
    World w = new_world(test::small(), 3);
    stage::join(w, 0);
    const auto [t, from] = rivals(w);
    Planet& p = w.planets[at(t)];
    p.levels[0] = 8, p.levels[1] = 8;
    p.stations = defences::full_stations(w, t), p.defence = defences::full_planet(w, t);
    const Id siege = stage::start_siege(w, t, from, std::vector<ShipClass>(20, ShipClass::Capital));
    REQUIRE(stage::take_siege(w, t));
    CHECK(stage::defence_lost(w, t, 0));
    advance(w, 2 * kDay);
    const double left = w.planets[at(t)].stations;
    stage::release_siege(w, siege);
    advance(w, 2 * kDay);
    CHECK((!w.sieges[at(siege)].alive || w.planets[at(t)].stations < left));
}
