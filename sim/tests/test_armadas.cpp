// Armadas (MIL-28) and besieged planets hiring help (MIL-26).
#include <doctest.h>

#include <algorithm>
#include <vector>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/ships.hpp"
#include "helpers.hpp"
#include "info/facts.hpp"
#include "lattice/port.hpp"
#include "lattice/save.hpp"
#include "lattice/stage.hpp"
#include "politics/budget.hpp"
#include "politics/civil.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "politics/roles.hpp"
#include "war/armadas.hpp"
#include "war/armies.hpp"
#include "war/defences.hpp"
#include "war/diplomacy.hpp"
#include "war/gates.hpp"
#include "war/prizes.hpp"

using namespace lattice;
using test::gun;
using test::gun1;
using test::gun2;
using test::gun3;

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// No one but the seeded governors, and no wars but the ones a test declares.
Config quiet() {
    Config c;
    c.chars.target = 0;
    c.chars.spawn_per_day = 0;
    c.courier.mission_share = 0;
    c.gen.pirate_planets = 0;
    c.gen.warmup_days = 0;
    c.dip.declare_threshold = 1e9;
    c.dip.min_war_days = 100000;
    c.civil.revolt = 0;
    c.hire.bonus_months = 0;
    c.hire.lure_margin = 0;
    c.raid.share = 0;
    c.value.blockade_months = 0;  // planets, not gates for their own sake
    c.bounty.gate_months = 0;
    return c;
}

Id armed(World& w, Id planet, int n, int tier, double wealth) {
    const Id id = chars::spawn(w, planet);
    Character& c = w.characters[at(id)];
    c.ships.assign(static_cast<std::size_t>(n), ships::variant(w.map, c.culture, gun(tier)));
    c.wealth = wealth;
    return id;
}

Id sworn(World& w, Id planet, int n, int tier, double wealth) {
    const Id id = armed(w, planet, n, tier, wealth);
    contracts::sign(w, ContractKind::Service, w.planets[at(planet)].governor, id, budget::stipend(w, w.characters[at(id)]), 30 * kDay);
    w.characters[at(id)].activity = Activity::Serving;
    return id;
}

void disarm(World& w, Id planet) {
    Planet& p = w.planets[at(planet)];
    p.levels = {};
    p.stations = p.defence = 0;
    w.characters[at(p.governor)].ships.clear();
    for (Id k : std::vector<Id>(w.characters[at(p.governor)].contracts)) {
        if (w.contracts[at(k)].employer == p.governor && w.contracts[at(k)].kind == ContractKind::Service) contracts::end(w, k);
    }
}

// Two factions at war, with nobody armed and nothing defended, and the nearest pair of
// their planets.
struct Front {
    Id root_a = kNone, root_b = kNone, a = kNone, b = kNone;
};
Front at_war(World& w) {
    Front f;
    double best = 1e9;
    const auto n = static_cast<Id>(w.planets.size());
    for (Id p = 0; p < n; ++p) {
        for (Id q = 0; q < n; ++q) {
            const Id rp = fealty::root_of(w, p), rq = fealty::root_of(w, q);
            if (rp == rq || fealty::faction_planets(w, rp).size() < 3 || fealty::faction_planets(w, rq).size() < 3) continue;
            if (w.derived.travel(p, q) < best) best = w.derived.travel(p, q), f = {rp, rq, p, q};
        }
    }
    if (f.a == kNone) return f;
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    for (Id p = 0; p < n; ++p) {
        disarm(w, p);
        info::learn_state(w.characters[at(w.planets[at(p)].governor)].facts, f.root_a, f.root_b, DipState::War, w.now);
    }
    return f;
}

}  // namespace

TEST_CASE("a commander raises an armada, others take its wage, and its leader pays them out of its own money (MIL-28)") {
    World w = new_world(quiet(), 68);
    const Front f = at_war(w);
    REQUIRE(f.a != kNone);
    // One rich enough to hire, three who could come, and walls it can't take alone.
    const Id leader = armed(w, f.a, 3, 2, 1e6);
    std::vector<Id> others;
    for (int i = 0; i < 6; ++i) others.push_back(armed(w, f.a, 3, 2, 1000));
    for (Id p : fealty::faction_planets(w, f.root_b)) test::set_defence(w, p, 1.5 * ships::fleet(w, w.characters[at(leader)]).combat);
    w.planets[at(f.b)].treasury = 1e6;
    REQUIRE(armadas::campaign(w, leader, 0, nullptr));
    const Id army = w.characters[at(leader)].army;
    REQUIRE(army != kNone);
    CHECK(w.armies[at(army)].commissioner == leader);
    CHECK(w.armies[at(army)].action == ArmyAction::Muster);
    // The way it'll go is known while it gathers (ARC-13).
    const stage::Traveller way = stage::setting_out(w, army);
    CHECK(way.leader == leader);
    CHECK(way.from.planet == w.armies[at(army)].planet);
    CHECK((way.to.planet != kNone || way.to.node != kNone || way.gate != kNone));
    CHECK(w.armies[at(army)].wage >= w.config.armada.wage_min);
    CHECK(w.armies[at(army)].wage <= w.config.armada.wage_max);
    CHECK(w.ledger.armadas_other == 1);
    // They sign up until it has the strength it planned to pay for, which depends on what it's after.
    std::size_t came = 0;
    while (came < others.size() && armadas::campaign(w, others[came], 0, nullptr)) ++came;
    REQUIRE(came >= 3);
    REQUIRE(w.armies[at(army)].called.size() == came);
    if (came < others.size()) {
        double power = ships::fleet(w, w.characters[at(leader)]).combat;
        for (std::size_t i = 0; i < came; ++i) power += ships::fleet(w, w.characters[at(others[i])]).combat;
        CHECK(power >= w.armies[at(army)].plan_power);
    }
    others.resize(came);
    for (Id m : others) armies::member_arrived(w, m, nullptr);
    CHECK(w.armies[at(army)].members.size() == others.size() + 1);
    // A day's pay, from its leader and nobody else.
    const double due = armadas::daily_wage(w, w.armies[at(army)]);
    CHECK(due > 0);
    const double had = w.characters[at(leader)].wealth, his = w.characters[at(others[0])].wealth, treasury = w.planets[at(f.a)].treasury;
    armadas::pay_day(w, nullptr);
    CHECK(w.characters[at(leader)].wealth == doctest::Approx(had - due));
    CHECK(w.characters[at(others[0])].wealth > his);
    CHECK(w.planets[at(f.a)].treasury == treasury);
    CHECK(w.ledger.armada_wages == doctest::Approx(due));

    // It saves and loads the same.
    const std::vector<std::uint8_t> bytes = save_world(w);
    CHECK(save_world(load_world(bytes)) == bytes);

    // Out of money: they're let go, and it doesn't raise another for a while.
    w.characters[at(leader)].wealth = due / 2;
    armadas::pay_day(w, nullptr);
    CHECK(w.characters[at(leader)].wealth == doctest::Approx(0));
    CHECK(w.ledger.armadas_broke == 1);
    CHECK((!w.armies[at(army)].alive || w.armies[at(army)].action == ArmyAction::Retreat));  // going home, if it had set out
    CHECK(w.characters[at(leader)].campaign_after == w.now + w.config.armada.retry_days * kDay);
}

TEST_CASE("the faction's treasury pays its share of an armada's wages against an enemy, while it can (FAC-23, MIL-28)") {
    World w = new_world(quiet(), 68);
    const Front f = at_war(w);
    REQUIRE(f.a != kNone);
    const Id leader = armed(w, f.a, 3, 2, 1e6);
    const Id other = armed(w, f.a, 3, 2, 1000);
    const Id army = armadas::raise(w, leader, f.a, {.target = f.b}, 1, 1e9, nullptr);
    armadas::enlist(w, army, other, nullptr);
    armies::member_arrived(w, other, nullptr);
    const double due = armadas::daily_wage(w, w.armies[at(army)]), part = w.config.armada.faction_share * due;
    REQUIRE(due > 0);
    double& chest = w.planets[at(f.root_a)].faction_treasury;
    double& purse = w.characters[at(leader)].wealth;
    chest = 10 * due;
    double had = purse;
    const double his = w.characters[at(other)].wealth;
    armadas::pay_day(w, nullptr);
    CHECK(chest == doctest::Approx(10 * due - part));
    CHECK(purse == doctest::Approx(had - due + part));
    CHECK(w.characters[at(other)].wealth > his);
    CHECK(w.ledger.armada_grants == doctest::Approx(part));
    // With too little there, the leader makes up the rest.
    chest = part / 4;
    had = purse;
    armadas::pay_day(w, nullptr);
    CHECK(chest == doctest::Approx(0));
    CHECK(purse == doctest::Approx(had - due + part / 4));
    CHECK(w.ledger.armadas_broke == 0);
}

TEST_CASE("an armada's list closes once it has the strength it planned for (MIL-28)") {
    World w = new_world(quiet(), 68);
    const Front f = at_war(w);
    REQUIRE(f.a != kNone);
    const Id leader = armed(w, f.a, 3, 2, 1e6);
    const double own = ships::fleet(w, w.characters[at(leader)]).combat;
    w.planets[at(f.b)].treasury = 1e6;
    // Planned for three fleets like its own, it takes 1.25 times that: the third to come is the last.
    const Id army = armadas::raise(w, leader, f.a, {.target = f.b}, w.config.armada.wage_max, 3 * own, nullptr);
    int joined = 0;
    for (int i = 0; i < 6; ++i) {
        const Id m = armed(w, f.a, 3, 2, 0);
        w.characters[at(m)].campaign_after = w.now + 1000 * kDay;  // it raises none of its own
        joined += armadas::campaign(w, m, 0, nullptr);
    }
    CHECK(w.armies[at(army)].called.size() == static_cast<std::size_t>(joined));
    CHECK(joined == 3);
}

TEST_CASE("those at another planet go as soon as word of an armada gets there, whatever the hour (MIL-28)") {
    World w = new_world(quiet(), 68);
    const Front f = at_war(w);
    REQUIRE(f.a != kNone);
    int asked = 0;
    for (Id p : fealty::faction_planets(w, f.root_a)) {
        const double trip = w.derived.travel(f.a, p);
        if (p == f.a || trip > 4) continue;
        World v = load_world(save_world(w));
        const Id leader = armed(v, f.a, 3, 2, 1e6), other = sworn(v, p, 3, 2, 0);
        v.characters[at(other)].campaign_after = v.now + 1000 * kDay;  // it raises none of its own
        v.planets[at(f.b)].treasury = 1e6;
        const Id army = armadas::raise(v, leader, f.a, {.target = f.b}, v.config.armada.wage_max, 1e9, nullptr);
        ++asked;
        advance(v, static_cast<Time>(trip * kDay) + kHour);  // it has nothing else to wake it for days
        CHECK(v.characters[at(other)].army == army);
    }
    CHECK(asked > 0);
}

TEST_CASE("the chance of a planet of its own is a reason to go: more the more of the strength is its (MIL-3, MIL-28)") {
    World w = new_world(quiet(), 68);
    const Front f = at_war(w);
    REQUIRE(f.a != kNone);
    const Id leader = armed(w, f.a, 3, 2, 1e6), small = armed(w, f.a, 1, 2, 0), big = armed(w, f.a, 3, 2, 0);
    w.planets[at(f.b)].income_avg = 1e5;
    const Id army = armadas::raise(w, leader, f.a, {.target = f.b}, 1, 1e9, nullptr);
    const auto gains = [&](Id who, double chance) {
        w.config.armada.seat_chance = chance;
        return armies::weigh(w, w.armies[at(army)], who).join;
    };
    const double little = gains(small, 2) - gains(small, 0), much = gains(big, 2) - gains(big, 0);
    CHECK(little > 0);
    CHECK(much == doctest::Approx(3 * little).epsilon(0.05));
    // It's never surer than certain.
    CHECK(armadas::claim(w, big, f.b, 1) == doctest::Approx(armadas::claim(w, big, f.b, 0.6)));
}

TEST_CASE("no armada is raised without a war, a fair chance, or the money (MIL-9, MIL-28)") {
    World w = new_world(quiet(), 68);
    const Front f = at_war(w);
    REQUIRE(f.a != kNone);
    const Id leader = armed(w, f.a, 3, 2, 1e6);
    const double own = ships::fleet(w, w.characters[at(leader)]).combat;
    CHECK(armadas::best(w, leader, f.a, own, 0, 0).target != kNone);
    // It can't pay for the time it would take.
    CHECK(armadas::best(w, leader, f.a, own, 1e7, 0).target == kNone);
    // Walls it doesn't believe it beats.
    World strong = w;
    for (Id p : fealty::faction_planets(strong, f.root_b)) test::set_defence(strong, p, 1e6);
    CHECK(armadas::best(strong, leader, f.a, own, 0, 0).next == kNone);
    CHECK(armadas::best(strong, leader, f.a, own, 0, 0).target != f.b);
    // Peace.
    World calm = w;
    diplomacy::make_ceasefire(calm, f.root_a, f.root_b, 0, nullptr);
    for (Planet& p : calm.planets) info::learn_state(calm.characters[at(p.governor)].facts, f.root_a, f.root_b, DipState::Ceasefire, calm.now + 1);
    CHECK(armadas::best(calm, leader, f.a, own, 0, 0).target == kNone);
}

TEST_CASE("the gate first is best when relief would come by the Lattice, and straight in when it wouldn't: neither always wins (MIL-28)") {
    // Over several worlds, a leader's best way to a gated planet, with no relief about and
    // with a liege strong enough to send some.
    int straight = 0, gate = 0, slower = 0, looked = 0;
    for (std::uint64_t seed : {68u, 69u, 70u, 71u, 72u, 73u}) {
        World w = new_world(quiet(), seed);
        const Front f = at_war(w);
        if (f.a == kNone) continue;
        const Id leader = armed(w, f.a, 8, 3, 1e8);
        const double own = ships::fleet(w, w.characters[at(leader)]).combat;
        for (double relief : {0.0, 0.5, 1.0, 1.5}) {
            for (double walls : {0.2, 0.4, 0.6}) {
                World x = w;
                for (Id p : fealty::faction_planets(x, f.root_b)) test::set_defence(x, p, walls * own);
                if (relief > 0) {
                    Character& c = x.characters[at(armed(x, f.root_b, 8, 3, 1e6))];
                    c.ships.resize(std::max<std::size_t>(1, static_cast<std::size_t>(relief * 5)));
                    contracts::sign(x, ContractKind::Service, x.planets[at(f.root_b)].governor, static_cast<Id>(x.characters.size() - 1), 1, 30 * kDay);
                    c.activity = Activity::Serving;
                }
                const armadas::Approach go = armadas::best(x, leader, f.a, own, 0, 0);
                if (go.target == kNone) continue;
                ++looked;
                if (go.next == kNone) {
                    ++straight;
                } else {
                    ++gate;
                    // It takes longer than going straight in would have.
                    slower += go.days > armadas::siege_days(x, go.next, own) + x.derived.travel(f.a, go.next);
                }
            }
        }
    }
    CAPTURE(looked);
    CHECK(straight > 0);
    CHECK(gate > 0);
    CHECK(slower == gate);
}

TEST_CASE("an armada stays together while its leader pays it: on to the next target from where it stands, or home (MIL-28)") {
    World w = new_world(quiet(), 68);
    w.config.value.invade_months = 24;
    const Front f = at_war(w);
    REQUIRE(f.a != kNone);
    const Id leader = sworn(w, f.a, 3, 3, 5'000'000), mate = sworn(w, f.a, 3, 3, 1000);
    info::learn_state(w.characters[at(leader)].facts, f.root_a, f.root_b, DipState::War, w.now);
    // As it stands after a capture that went to somebody else: at a planet, with no target.
    const Id army = test::armada(w, f.a, f.b, kNone, kNone, 1);
    REQUIRE(army != kNone);
    Army& a = w.armies[at(army)];
    a.commissioner = leader, a.planet = f.a, a.target = kNone, a.action = ArmyAction::Besiege;
    a.route.clear();
    World broke = w;
    REQUIRE(armadas::carry_on(w, army, nullptr));
    CHECK(w.ledger.armadas_on == 1);
    CHECK(w.armies[at(army)].action == ArmyAction::Move);
    CHECK(fealty::root_of(w, w.armies[at(army)].target) == f.root_b);
    CHECK(w.characters[at(mate)].army == army);  // bound to it still
    // With nothing to pay them, it lets them go.
    broke.characters[at(leader)].wealth = 0;
    CHECK(!armadas::carry_on(broke, army, nullptr));
    CHECK(broke.ledger.armadas_on == 0);
}

TEST_CASE("an armada that loses its leader is taken over by its strongest (MIL-28)") {
    World w = new_world(quiet(), 68);
    const Front f = at_war(w);
    REQUIRE(f.a != kNone);
    const Id leader = sworn(w, f.a, 2, 1, 1e6), weak = sworn(w, f.a, 1, 1, 1e6), strong = sworn(w, f.a, 4, 2, 1e6);
    const Id army = test::armada(w, f.a, f.b, kNone, kNone, 1);
    REQUIRE(army != kNone);
    w.armies[at(army)].commissioner = leader;
    armies::leave(w, army, leader);
    CHECK(w.armies[at(army)].commissioner == strong);
    CHECK(w.characters[at(weak)].army == army);
}

TEST_CASE("a commander with no planet who takes one can be voted its governor, sworn into the faction (FAC-18, MIL-28)") {
    World w = new_world(quiet(), 68);
    const Front f = at_war(w);
    REQUIRE(f.a != kNone);
    const Id leader = armed(w, f.a, 6, 2, 1e6);
    w.config.vote.took_bonus = 10;  // the vote goes its way
    armadas::Approach go{.target = f.b};
    const Id army = armadas::raise(w, leader, f.a, go, 0, 0, nullptr);  // enough alone: it sails at once
    REQUIRE(army != kNone);
    REQUIRE(w.armies[at(army)].alive);
    const Id prize = w.armies[at(army)].next != kNone ? w.armies[at(army)].next : w.armies[at(army)].target;
    for (int d = 0; d < 60 && w.ledger.captures == 0; ++d) advance(w, kDay);
    REQUIRE(w.ledger.captures >= 1);
    CHECK(w.planets[at(prize)].governor == leader);
    CHECK(w.characters[at(leader)].governs == prize);
    CHECK(fealty::root_of(w, prize) == f.root_a);
    CHECK(w.ledger.capture_bonuses > 0);
}

TEST_CASE("a commander away with an armada keeps its post, and its planet doesn't pay it meanwhile (MIL-2, MIL-28)") {
    World w = new_world(quiet(), 68);
    const Front f = at_war(w);
    REQUIRE(f.a != kNone);
    const Id m = sworn(w, f.a, 3, 2, 1e6);
    const Id k = contracts::held(w, m, ContractKind::Service);
    CHECK(!armadas::away(w, m));
    REQUIRE(test::armada(w, f.a, f.b) != kNone);  // alone, and paid by nobody
    CHECK(armadas::away(w, m));
    budget::weekly(w, f.a, nullptr);
    CHECK(w.contracts[at(k)].alive);
}

TEST_CASE("a besieged planet hires those of its faction who hear in time, from its treasury (MIL-26)") {
    World w = new_world(quiet(), 68);
    const Front f = at_war(w);
    REQUIRE(f.a != kNone);
    test::set_defence(w, f.b, 40);
    w.planets[at(f.b)].treasury = 1e7;
    const Id attacker = armed(w, f.a, 3, 2, 1e6);
    w.armies.push_back({.commissioner = attacker, .home = f.a, .target = f.b, .members = {attacker}, .action = ArmyAction::Besiege,
                        .formed = w.now, .planet = f.b});
    const auto army = static_cast<Id>(w.armies.size() - 1);
    w.characters[at(attacker)].army = army;
    w.characters[at(attacker)].activity = Activity::Army;
    w.sieges.push_back({.planet = f.b, .army = army, .start = w.now});
    const auto siege = static_cast<Id>(w.sieges.size() - 1);
    w.armies[at(army)].siege = w.planets[at(f.b)].siege = siege;
    armadas::rally(w, siege, nullptr);
    REQUIRE(w.ledger.rallies == 1);
    const auto call = static_cast<Id>(w.armies.size() - 1);
    const Army& r = w.armies[at(call)];
    CHECK(r.relief);
    CHECK(r.target == f.b);
    CHECK(fealty::root_of(w, r.home) == f.root_b);
    CHECK(r.wage >= w.config.armada.wage_min);
    // They go straight to it (MIL-10). Someone nearby takes the wage; the besieged planet pays it.
    CHECK(armies::gathers_at(r) == f.b);
    const Id helper = armed(w, r.home, 1, 1, 1000);
    w.now += static_cast<Time>(w.derived.travel(f.b, r.home) * kDay) + kHour;
    REQUIRE(armadas::campaign(w, helper, 0, nullptr));
    CHECK(w.characters[at(helper)].army == call);
    w.characters[at(helper)].planet = f.b;  // it gets there
    armies::member_arrived(w, helper, nullptr);
    const double treasury = w.planets[at(f.b)].treasury, own = w.characters[at(helper)].wealth;
    armadas::pay_day(w, nullptr);
    CHECK(w.planets[at(f.b)].treasury < treasury);
    CHECK(w.characters[at(helper)].wealth > own);
    CHECK(w.ledger.rally_wages == doctest::Approx(treasury - w.planets[at(f.b)].treasury));
    CHECK(w.ledger.rallies_sent == 1);
    // It holds the planet with whoever's there.
    const std::vector<Id> there = armies::holders(w, f.b);
    if (w.characters[at(helper)].battle == kNone) CHECK(std::find(there.begin(), there.end(), helper) != there.end());
    // Its target gone, by a ceasefire after it fell: nobody pays, and they go home.
    {
        World x = w;
        x.characters[at(helper)].battle = kNone;
        x.armies[at(call)].target = kNone;
        const double wages = x.ledger.rally_wages;
        armadas::pay_day(x, nullptr);
        CHECK(x.ledger.rally_wages == wages);
        CHECK((!x.armies[at(call)].alive || x.armies[at(call)].action == ArmyAction::Retreat));
    }
    // A planet with nothing to pay calls nobody.
    w.planets[at(f.b)].treasury = 0;
    armadas::rally(w, siege, nullptr);
    CHECK(w.ledger.rallies == 1);
}

TEST_CASE("an armada out in the war turns back to save one of its faction's planets when that's worth more (MIL-28, hold round)") {
    World w = new_world(quiet(), 68);
    const Front f = at_war(w);
    REQUIRE(f.a != kNone);
    // One of a's is besieged by a few of b's, and a's armada is covering a poor place elsewhere.
    Id post = kNone;
    for (Id p : fealty::faction_planets(w, f.root_a)) {
        if (p != f.a && (post == kNone || w.derived.travel(p, f.a) < w.derived.travel(post, f.a))) post = p;
    }
    REQUIRE(post != kNone);
    test::set_defence(w, f.a, 60);
    w.planets[at(f.a)].income_avg = 1e5;
    w.planets[at(post)].income_avg = 0;
    const Id foe = armed(w, f.b, 4, 2, 1e6), leader = armed(w, post, 6, 3, 1e6);
    const auto army = [&](Id who, Id home, Id planet, Id target, ArmyAction action) {
        w.armies.push_back({.commissioner = who, .home = home, .target = target, .members = {who}, .action = action, .formed = w.now, .planet = planet});
        w.characters[at(who)].army = static_cast<Id>(w.armies.size() - 1);
        w.characters[at(who)].activity = Activity::Army;
        return static_cast<Id>(w.armies.size() - 1);
    };
    const Id theirs = army(foe, f.b, f.a, f.a, ArmyAction::Besiege), ours = army(leader, post, post, kNone, ArmyAction::Garrison);
    w.sieges.push_back({.planet = f.a, .army = theirs, .start = w.now, .stations0 = w.planets[at(f.a)].stations, .defence0 = w.planets[at(f.a)].defence});
    const auto siege = static_cast<Id>(w.sieges.size() - 1);
    w.armies[at(theirs)].siege = w.planets[at(f.a)].siege = siege;
    // Not before the news gets there.
    CHECK(!armadas::turn_back(w, ours, nullptr));
    w.now += static_cast<Time>(w.derived.travel(f.a, post) * kDay) + kHour;
    {
        // Nor when it's got something better on.
        World x = w;
        x.planets[at(post)].income_avg = 1e9;
        CHECK(!armadas::turn_back(x, ours, nullptr));
        // Nor against more than it can beat.
        World y = w;
        for (int i = 0; i < 8; ++i) y.characters[at(foe)].ships.push_back(y.characters[at(leader)].ships[0]);
        y.characters[at(leader)].ships.resize(1);
        CHECK(!armadas::turn_back(y, ours, nullptr));
    }
    REQUIRE(armadas::turn_back(w, ours, nullptr));
    CHECK(w.armies[at(ours)].target == f.a);
    CHECK(w.armies[at(ours)].saving == siege);
    CHECK(w.ledger.armadas_back == 1);
}

TEST_CASE("a leader counts the armada covering a planet among its defenders (MIL-12, MIL-28)") {
    World w = new_world(quiet(), 68);
    const Front f = at_war(w);
    REQUIRE(f.a != kNone);
    const Id leader = armed(w, f.a, 3, 2, 1e7);
    info::learn_state(w.characters[at(leader)].facts, f.root_a, f.root_b, DipState::War, w.now);
    const double power = ships::fleet(w, w.characters[at(leader)]).combat;
    const auto covers = [&](World& x, Id planet) {
        const Id c = armed(x, planet, 8, 3, 1e6);
        x.armies.push_back({.commissioner = c, .home = planet, .members = {c}, .action = ArmyAction::Garrison, .formed = x.now, .planet = planet});
        x.characters[at(c)].army = static_cast<Id>(x.armies.size() - 1);
    };
    const armadas::Approach open = armadas::best(w, leader, f.a, power, 0, 0);
    REQUIRE(open.target != kNone);
    covers(w, open.target);
    CHECK(armies::holders(w, open.target).size() == 1);
    CHECK(armadas::best(w, leader, f.a, power, 0, 0).target != open.target);
}

TEST_CASE("a leader short of what it hoped for keeps its call open a week at a time, and no longer than armada.wait_days (MIL-28, hold round)") {
    World w = new_world(quiet(), 68);
    const Front f = at_war(w);
    REQUIRE(f.a != kNone);
    const Id leader = armed(w, f.a, 1, 1, 1e8);
    const double own = ships::fleet(w, w.characters[at(leader)]).combat;
    for (Id p : fealty::faction_planets(w, f.root_b)) test::set_defence(w, p, 4 * own);  // too much for it alone
    for (Id p : fealty::faction_planets(w, f.root_b)) w.planets[at(p)].income_avg = 1e5;
    const Id army = armadas::raise(w, leader, f.a, {.target = f.b}, 1, 40 * own, nullptr);
    REQUIRE(w.armies[at(army)].action == ArmyAction::Muster);
    const Time start = w.now, muster = w.config.army.muster_days * kDay;
    w.now = start + muster;
    armies::muster_deadline(w, army, 0, nullptr);
    REQUIRE(w.armies[at(army)].alive);
    CHECK(w.armies[at(army)].action == ArmyAction::Muster);
    CHECK(w.armies[at(army)].until == start + muster + 7 * kDay);
    // Someone can still join.
    const Id late = armed(w, f.a, 1, 1, 1e4);
    CHECK(armadas::campaign(w, late, 0, nullptr));
    CHECK(w.characters[at(late)].army == army);
    armies::dismiss(w, army, late, nullptr);
    w.now += 7 * kDay;
    armies::muster_deadline(w, army, 0, nullptr);
    CHECK(w.armies[at(army)].alive);
    w.now += 7 * kDay;  // that's all of armada.wait_days
    armies::muster_deadline(w, army, 0, nullptr);
    CHECK(!w.armies[at(army)].alive);
}

// A planet near revolt with a liege, nobody armed there or at its liege, and no war.
Id restless(World& w) {
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) disarm(w, p);
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        const Id l = w.planets[at(p)].liege;
        if (l == kNone || w.derived.travel(p, l) > 5) continue;
        w.planets[at(p)].order = 0.2;
        w.planets[at(p)].income_avg = 1e4;
        w.planets[at(p)].treasury = 1e7;
        return p;
    }
    return kNone;
}

Config uneasy() {
    Config c = quiet();
    c.civil.revolt = 0.6;
    return c;
}

TEST_CASE("a liege sends the smallest fleet that's enough to hold a planet near revolt, and it goes home after (ECO-13)") {
    World w = new_world(uneasy(), 68);
    const Id p = restless(w);
    REQUIRE(p != kNone);
    const Id liege = w.planets[at(p)].liege;
    const double need = civil::guard_short(w, p);
    CHECK(need == doctest::Approx(w.config.civil.garrison * w.planets[at(p)].population / 1000));
    int n = 1;
    while (n * w.map.variants[at(ships::variant(w.map, 0, gun1))].combat < need * 1.5) ++n;
    const Id big = sworn(w, liege, 3 * n, 1, 1e6), small = sworn(w, liege, n, 1, 1e6);
    civil::asked(w, p, liege, nullptr);
    CHECK(w.ledger.guards_sent == 1);
    CHECK(w.characters[at(big)].army == kNone);
    const Id army = w.characters[at(small)].army;
    REQUIRE(army != kNone);
    CHECK(w.armies[at(army)].guard);
    CHECK(civil::guard_short(w, p) == 0);  // on its way counts, so nobody else is asked
    CHECK(w.ledger.guard_calls == 0);
    // It gets there, and holds the planet.
    for (int d = 0; d < 12 && w.armies[at(army)].planet != p; ++d) advance(w, kDay);
    REQUIRE(w.armies[at(army)].planet == p);
    CHECK(w.armies[at(army)].action == ArmyAction::Garrison);
    const std::vector<Id> there = armies::holders(w, p);
    CHECK(std::find(there.begin(), there.end(), small) != there.end());
    CHECK(civil::causes(w, p).power >= need);
    advance(w, w.armies[at(army)].until - w.now + 14 * kDay);
    CHECK(!w.armies[at(army)].alive);
}

TEST_CASE("with nobody at its liege's to send, a planet near revolt posts a mission to hold it (MSN-17)") {
    World w = new_world(uneasy(), 68);
    const Id p = restless(w);
    REQUIRE(p != kNone);
    const Id liege = w.planets[at(p)].liege;
    civil::asked(w, p, liege, nullptr);
    REQUIRE(w.ledger.guard_calls == 1);
    const auto call = static_cast<Id>(w.armies.size() - 1);
    CHECK(w.armies[at(call)].guard);
    CHECK(w.armies[at(call)].target == p);
    CHECK(w.armies[at(call)].wage >= w.config.armada.wage_min);
    const double days = static_cast<double>(w.armies[at(call)].until - w.now) / kDay;
    CHECK(days >= w.config.civil.guard_min);
    CHECK(days <= w.config.civil.guard_max);
    civil::asked(w, p, liege, nullptr);
    CHECK(w.ledger.guard_calls == 1);  // one at a time
    // A fleet of its faction at another planet hears, takes it and goes.
    const Id helper = armed(w, liege, 6, 2, 1000);
    w.now += static_cast<Time>(w.derived.travel(p, liege) * kDay) + kHour;
    REQUIRE(armadas::campaign(w, helper, 0, nullptr));
    CHECK(w.characters[at(helper)].army == call);
    w.characters[at(helper)].planet = p;  // it gets there
    armies::member_arrived(w, helper, nullptr);
    CHECK(w.ledger.guards_came == 1);
    const std::vector<Id> there = armies::holders(w, p);
    CHECK(std::find(there.begin(), there.end(), helper) != there.end());
    // The planet pays, and only for the strength it asked for.
    const double before = w.planets[at(p)].treasury;
    armadas::pay_day(w, nullptr);
    const double paid = before - w.planets[at(p)].treasury;
    CHECK(paid > 0);
    CHECK(paid == doctest::Approx(w.ledger.guard_wages));
    CHECK(paid <= armadas::daily_wage(w, w.armies[at(call)]) + 1e-9);
    // Filled: the next one isn't wanted.
    if (armies::power(w, w.armies[at(call)]) >= w.armies[at(call)].plan_power) {
        const Id late = armed(w, liege, 1, 1, 1000);
        armadas::campaign(w, late, 0, nullptr);
        CHECK(w.characters[at(late)].army != call);
    }
    // A save keeps it.
    CHECK(save_world(load_world(save_world(w))) == save_world(w));
    // Its time up, they're free where they are.
    w.now = w.armies[at(call)].until;
    armies::muster_deadline(w, call, 0, nullptr);
    CHECK(!w.armies[at(call)].alive);
    CHECK(w.characters[at(helper)].army == kNone);
    CHECK(w.characters[at(helper)].planet == p);
}

TEST_CASE("a planet that can't pay for guards has its liege pay, and neither calls with nothing (MSN-17)") {
    World w = new_world(uneasy(), 68);
    const Id p = restless(w);
    REQUIRE(p != kNone);
    const Id liege = w.planets[at(p)].liege;
    w.planets[at(p)].treasury = w.planets[at(liege)].treasury = 0;
    armadas::post_guard(w, p, nullptr);
    CHECK(w.ledger.guard_calls == 0);
    w.planets[at(liege)].treasury = 1e7;
    w.planets[at(p)].tribute_rate = 0.3;
    armadas::post_guard(w, p, nullptr);
    REQUIRE(w.ledger.guard_calls == 1);
    CHECK(w.armies.back().commissioner == w.planets[at(liege)].governor);
}

TEST_CASE("a governor whose fleet holds its planet down stays, and its commanders weigh it too (ECO-13)") {
    World w = new_world(uneasy(), 68);
    const Id p = restless(w);
    REQUIRE(p != kNone);
    const Id gov = w.planets[at(p)].governor;
    Character& g = w.characters[at(gov)];
    g.ships.assign(1, ships::variant(w.map, g.culture, gun1));
    CHECK(civil::tied(w, gov));
    const Id m = sworn(w, p, 1, 1, 1000);
    CHECK(civil::steadies(w, p, m, 30) > civil::steadies(w, p, m, 7));
    w.planets[at(p)].order = 0.9;
    CHECK(!civil::tied(w, gov));
    CHECK(civil::steadies(w, p, m, 30) == 0);
}

// ---- The player, signed on (MIL-28, MSN-17, CHR-17) ----

namespace {

// The player in a gunboat at a planet, and an armada gathering there under a rich leader.
struct Signed {
    World w;
    Front f;
    Id leader = kNone, army = kNone;
};
Signed gathering() {
    Signed s{new_world(quiet(), 68)};
    s.f = at_war(s.w);
    s.leader = armed(s.w, s.f.a, 6, 2, 1e6);
    stage::join(s.w, s.f.a);
    stage::fit(s.w, the_player(s.w), gun2);
    const armadas::Approach go{.target = s.f.b, .gain = 1, .chance = 1, .days = 5};
    s.army = armadas::raise(s.w, s.leader, s.f.a, go, 1.5, 1000, nullptr);
    return s;
}

}  // namespace

TEST_CASE("the player signs on with an armada, and is paid by its leader for each day with it (MIL-28)") {
    Signed s = gathering();
    World& w = s.w;
    const std::vector<port::Job> jobs = port::board(w, the_player(w));
    const auto j = std::find_if(jobs.begin(), jobs.end(), [&](const port::Job& x) { return x.army == s.army; });
    REQUIRE(j != jobs.end());
    CHECK(j->kind == MissionKind::Enlist);
    CHECK(j->why == nullptr);
    CHECK(j->to == s.f.b);
    REQUIRE(port::enlist(w, the_player(w), s.army));
    CHECK(port::job(w, the_player(w)).joined);  // it gathers here
    CHECK(armadas::serving(w, the_player(w)) == s.army);
    // No member of it: what happens to their ship happens on screen.
    CHECK(w.characters[at(the_player(w))].army == kNone);
    CHECK(w.armies[at(s.army)].members.size() == 1);
    CHECK(armadas::fights_for(w, the_player(w)) == s.f.root_a);
    const double had = w.characters[at(the_player(w))].wealth, purse = w.characters[at(s.leader)].wealth;
    armadas::pay_day(w, nullptr);
    const double paid = w.characters[at(the_player(w))].wealth - had;
    CHECK(paid == doctest::Approx(j->pay));
    CHECK(w.characters[at(s.leader)].wealth < purse);
    CHECK(port::job(w, the_player(w)).earned == doctest::Approx(paid));
    CHECK(save_world(load_world(save_world(w))) == save_world(w));
    CHECK_FALSE(port::enlist(w, the_player(w), s.army));  // once
}

TEST_CASE("a player who isn't with their army isn't paid, and is struck off; one who is when it breaks up has done well (MIL-28)") {
    for (const bool stays : {false, true}) {
        Signed s = gathering();
        World& w = s.w;
        REQUIRE(port::enlist(w, the_player(w), s.army));
        const Id mission = w.characters[at(the_player(w))].mission;
        const Planet& p = w.planets[at(s.f.a)];
        const double before = opinion::get(w, s.leader, the_player(w));
        for (int day = 0; day < 7; ++day) {
            w.now += kDay;
            stage::place(w, the_player(w), p.x + (stays ? 0.1 : 3), p.y, false);
            armadas::pay_day(w, nullptr);
        }
        if (stays) {
            CHECK(port::job(w, the_player(w)).served == doctest::Approx(7));
            armies::disband(w, s.army, nullptr);
            armadas::pay_day(w, nullptr);
            CHECK(port::ended(w, mission).done);
            CHECK(w.characters[at(the_player(w))].missions_done == 1);
        } else {
            CHECK(port::ended(w, mission).failed);
            CHECK(port::ended(w, mission).served <= 2);
            CHECK(opinion::get(w, s.leader, the_player(w)) < before);
        }
        CHECK(port::job(w, the_player(w)).id == kNone);
    }
}

TEST_CASE("standing by lets a day go by, or less if the army sets out (MIL-28)") {
    Signed s = gathering();
    World& w = s.w;
    CHECK(port::stand_by(w, the_player(w)) == 0);  // with nobody
    REQUIRE(port::enlist(w, the_player(w), s.army));
    CHECK(port::stand_by(w, the_player(w)) == doctest::Approx(1));
    CHECK(port::job(w, the_player(w)).beside);
    double days = 1;
    while (port::stand_by(w, the_player(w)) > 0 && days < 60) ++days;
    CHECK(days < 60);  // it left, or broke up
}

TEST_CASE("a siege the player was at pays them their part of what it brings in (MIL-19)") {
    Signed s = gathering();
    World& w = s.w;
    REQUIRE(port::enlist(w, the_player(w), s.army));
    w.sieges.push_back({.planet = s.f.b, .army = s.army, .start = w.now});
    const auto siege = static_cast<Id>(w.sieges.size() - 1);
    prizes::siege_day(w, siege);
    w.planets[at(s.f.b)].treasury = 1e6;
    const double had = w.characters[at(the_player(w))].wealth, his = w.characters[at(s.leader)].wealth;
    prizes::take_spoils(w, siege, nullptr);
    const double mine = w.characters[at(the_player(w))].wealth - had, theirs = w.characters[at(s.leader)].wealth - his;
    CHECK(mine > 0);
    CHECK(mine / theirs == doctest::Approx(1.0 / 6));  // one ship like each of the leader's
}

TEST_CASE("the player answers a planet's call for guards, holds it down, and may leave when they like (MSN-17)") {
    World w = new_world(uneasy(), 68);
    const Id p = restless(w);
    REQUIRE(p != kNone);
    civil::asked(w, p, w.planets[at(p)].liege, nullptr);
    REQUIRE(w.ledger.guard_calls == 1);
    const auto call = static_cast<Id>(w.armies.size() - 1);
    stage::join(w, p);
    stage::fit(w, the_player(w), gun3);
    const double before = civil::causes(w, p).power, missing = civil::guard_short(w, p);
    REQUIRE(port::enlist(w, the_player(w), call));
    const double mine = ships::fleet(w, w.characters[at(the_player(w))]).combat;
    CHECK(civil::causes(w, p).power == doctest::Approx(before + mine));
    CHECK(civil::guard_short(w, p) == doctest::Approx(std::max(0.0, missing - mine)));
    const double treasury = w.planets[at(p)].treasury + w.planets[at(w.planets[at(p)].liege)].treasury, had = w.characters[at(the_player(w))].wealth;
    armadas::pay_day(w, nullptr);
    const double paid = w.characters[at(the_player(w))].wealth - had;
    CHECK(paid > 0);
    CHECK(treasury - w.planets[at(p)].treasury - w.planets[at(w.planets[at(p)].liege)].treasury == doctest::Approx(paid / w.config.player.pay));
    CHECK(port::may_leave(w, the_player(w)));
    const Id mission = w.characters[at(the_player(w))].mission;
    port::abandon(w, the_player(w));
    CHECK(port::ended(w, mission).done);
    CHECK(civil::causes(w, p).power == doctest::Approx(before));
}

TEST_CASE("an army hostile to the player sends just enough after them, and they go back to it (ARC-13)") {
    Signed s = gathering();
    World& w = s.w;
    const Id small = armed(w, s.f.a, 2, 2, 1000), big = armed(w, s.f.a, 5, 2, 1000);
    for (Id m : {small, big}) {
        armadas::enlist(w, s.army, m, nullptr);
        armies::member_arrived(w, m, nullptr);
    }
    const Planet& p = w.planets[at(s.f.a)];
    stage::place(w, the_player(w), p.x + 0.1, p.y, false);
    CHECK(stage::army_sends(w, the_player(w), s.army).empty());  // no quarrel
    stage::provoked(w, the_player(w), s.leader);
    CHECK(stage::army_sends(w, the_player(w), s.army) == std::vector<Id>{small});
    REQUIRE(stage::take(w, small));
    CHECK_FALSE(stage::take(w, small));
    CHECK(stage::army_sends(w, the_player(w), s.army).empty());  // one party at a time
    CHECK(stage::stance(w, the_player(w), small) == 0);
    stage::ship_lost(w, the_player(w), small, 1, true);
    CHECK(w.characters[at(small)].ships.size() == 1);
    stage::release(w, the_player(w), small, p.x, p.y, false);
    CHECK_FALSE(w.characters[at(small)].staged);
    CHECK(w.characters[at(small)].army == s.army);
    CHECK(w.characters[at(small)].activity == Activity::Army);
    CHECK(stage::army_sends(w, the_player(w), s.army).empty());  // not again just yet
    // It's shown where it's gathering, whole.
    const std::vector<stage::Traveller> about = stage::travellers(w, p.x, p.y, 0.5, false);
    const auto t = std::find_if(about.begin(), about.end(), [&](const stage::Traveller& x) { return x.army == s.army; });
    REQUIRE(t != about.end());
    CHECK(t->from.planet == s.f.a);
    CHECK(t->wait > 0);
    CHECK(t->ships.size() == 12);
}

namespace {

// Half a year of a world with the player in it, asking for nothing.
void left_alone(std::uint64_t seed) {
    Config c;
    c.gen.warmup_days = 0;
    World w = new_world(c, seed);
    advance(w, 60 * kDay);
    stage::join(w, 0);
    stage::fit(w, the_player(w), gun2);
    for (int day = 0; day < 120; ++day) {
        advance(w, kDay);
        const Character& me = w.characters[at(the_player(w))];
        REQUIRE(me.contracts.empty());
        REQUIRE(me.governs == kNone);
        REQUIRE(me.stewards == kNone);
        REQUIRE(me.escorting == kNone);
    }
}

}  // namespace

TEST_CASE("nobody hires the player, or gives them a post, without their asking (CHR-17)") { left_alone(1); }
TEST_CASE("nobody hires the player, or gives them a post, without their asking, in another world (CHR-17)") { left_alone(2); }
