#include <algorithm>
#include <string>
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
#include "politics/votes.hpp"
#include "war/armadas.hpp"
#include "war/diplomacy.hpp"

// The player among the lords of a faction, and leading one (CHR-24, CHR-25).

using namespace lattice;
using test::gun2;
using test::gun3;

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }
Character& me(World& w) { return w.characters[at(the_player(w))]; }
Id gov(const World& w, Id p) { return w.planets[at(p)].governor; }

Config quiet() {
    Config c = test::small();
    c.gen.warmup_days = 0;
    c.gen.pirate_planets = 0;
    c.civil.revolt = 0;
    c.ambition.rebel_scale = 0;
    c.fealty.petition_p = 0;
    c.vote.overrule_cost = 1e9;
    return c;
}

void govern(World& w, Id p) {
    stage::join(w, p);
    stage::fit(w, the_player(w), gun2);
    stage::dock(w, the_player(w), p);
    REQUIRE(stage::appoint(w, the_player(w)));
    me(w).wealth = 1e7;
}

// A root with two vassals or more and a neighbour to go to war with.
struct Case {
    Id root = kNone, lord = kNone, other = kNone;
};
Case find(const World& w) {
    for (Id r = 0; r < static_cast<Id>(w.planets.size()); ++r) {
        if (w.planets[at(r)].liege != kNone || fealty::vassals(w, r).size() < 2) continue;
        for (Id o = 0; o < static_cast<Id>(w.planets.size()); ++o) {
            if (o == r || w.planets[at(o)].liege != kNone || !diplomacy::neighbours(w, r, o)) continue;
            if (diplomacy::state(w, r, o) == DipState::Peace) return {r, fealty::vassals(w, r)[0], o};
        }
    }
    return {};
}

World as_lord(Case& k, const Config& c = quiet()) {
    World w = new_world(c, 3);
    k = find(w);
    REQUIRE(k.root != kNone);
    govern(w, k.lord);
    return w;
}

World as_leader(Case& k, const Config& c = quiet()) {
    World w = new_world(c, 3);
    k = find(w);
    REQUIRE(k.root != kNone);
    govern(w, k.root);
    return w;
}

const port::Rival& facing(const port::Realm& r, Id root) {
    const auto it = std::find_if(r.rivals.begin(), r.rivals.end(), [&](const port::Rival& v) { return v.root == root; });
    REQUIRE(it != r.rivals.end());
    return *it;
}

// A strong commander of the player's, at home.
Id sworn(World& w, int ships, double wealth = 1e5) {
    const Id home = me(w).governs, id = chars::spawn(w, home);
    Character& c = w.characters[at(id)];
    c.ships.assign(static_cast<std::size_t>(ships), ships::variant(w.map, c.culture, gun3));
    c.wealth = wealth;
    contracts::sign(w, ContractKind::Service, the_player(w), id, budget::stipend(w, c), 360 * kDay);
    c.activity = Activity::Serving;
    return id;
}

}  // namespace

TEST_CASE("the player's vote on a war counts by their branch, and only once they've said (CHR-24, DIP-4)") {
    for (const int stand : {-1, 1}) {
        Case k;
        Config c = quiet();
        c.player.stand = 1e6;  // enough alone
        World w = as_lord(k, c);
        CHECK(facing(port::realm(w, the_player(w)), k.other).stand == 0);
        CHECK(!port::vote(w, the_player(w), k.root, stand));  // not on a war with themselves
        REQUIRE(port::vote(w, the_player(w), k.other, stand));
        diplomacy::root_weekly(w, k.root, nullptr);
        CHECK(diplomacy::at_war(w, k.root, k.other) == (stand > 0));
        CHECK((facing(port::realm(w, the_player(w)), k.other).support > 1) == (stand > 0));
        CHECK_FALSE(port::declare_war(w, the_player(w), k.other));  // that's for their leader
        CHECK_FALSE(port::make_peace(w, the_player(w), k.other));
        // Away, it stands, and can't be changed.
        me(w).planet = k.root;
        CHECK_FALSE(port::vote(w, the_player(w), k.other, 0));
        CHECK(facing(port::realm(w, the_player(w)), k.other).stand == stand);
    }
}

TEST_CASE("the player says who should get a conquest (CHR-24, FAC-18)") {
    Case k;
    World w = as_lord(k);
    const Id home = fealty::vassals(w, k.root)[1], prize = k.other;
    REQUIRE(home != k.lord);
    w.config.vote.took_bonus = w.config.vote.self_bonus = w.config.fealty.w_favor = w.config.vote.w_danger = w.config.value.protect = 0;  // nobody else minds
    const auto goes_to = [&] { return votes::conquest(w, home, gov(w, home), {}, prize, 1, nullptr).planet; };
    REQUIRE(port::back(w, the_player(w), k.root));
    CHECK(goes_to() == k.root);
    REQUIRE(port::back(w, the_player(w), home));
    CHECK(goes_to() == home);
    CHECK_FALSE(port::back(w, the_player(w), k.other));  // no lord of theirs
    // Their own share in it, when they haven't said.
    REQUIRE(port::back(w, the_player(w), kNone));
    CHECK(votes::conquest(w, home, gov(w, home), {votes::Part{k.lord}}, prize, 1, nullptr).planet == k.lord);
}

TEST_CASE("the player leaves their lord with everyone sworn to them, and it's war (CHR-25, FAC-20)") {
    Case k;
    World w = as_lord(k);
    const std::vector<Id> below = fealty::below(w, k.lord);
    const Id leader = gov(w, k.root);
    const double before = opinion::get(w, leader, the_player(w));
    CHECK_FALSE(port::realm(w, the_player(w)).leads);
    REQUIRE(port::break_away(w, the_player(w)));
    const port::Realm r = port::realm(w, the_player(w));
    CHECK(r.leads);
    CHECK(r.root == k.lord);
    CHECK(r.planets == static_cast<int>(below.size()) + 1);
    CHECK(diplomacy::at_war(w, k.root, k.lord));
    CHECK(opinion::get(w, leader, the_player(w)) < before);
    CHECK(facing(r, k.root).war);
    CHECK_FALSE(port::break_away(w, the_player(w)));
    CHECK(save_world(load_world(save_world(w))) == save_world(w));
}

TEST_CASE("nobody goes to war without the player's word when they lead, and lords who wanted it mind (CHR-25, FAC-19)") {
    Case k;
    Config c = quiet();
    c.dip.declare_threshold = -1e9;  // they always want one
    World w = as_leader(k, c);
    diplomacy::root_weekly(w, k.root, nullptr);
    CHECK_FALSE(diplomacy::at_war(w, k.root, k.other));
    CHECK(facing(port::realm(w, the_player(w)), k.other).waits > 0);
    CHECK_FALSE(port::vote(w, the_player(w), k.other, 1));  // it's more than a vote
    const auto vetoes = w.ledger.war_vetoes;
    SUBCASE("they're told no") {
        REQUIRE(port::refuse_war(w, the_player(w), k.other));
        CHECK(w.ledger.war_vetoes == vetoes + 1);
        CHECK(facing(port::realm(w, the_player(w)), k.other).waits < 0);
        CHECK_FALSE(port::refuse_war(w, the_player(w), k.other));
    }
    SUBCASE("they wait, and take it for a no") {
        me(w).planet = k.lord;
        for (int week = 0; week < 3; ++week) {
            w.now += 7 * kDay;
            diplomacy::root_weekly(w, k.root, nullptr);
        }
        CHECK(w.ledger.war_vetoes > vetoes);
        CHECK_FALSE(diplomacy::at_war(w, k.root, k.other));
        CHECK(facing(port::realm(w, the_player(w)), k.other).waits < 0);
    }
    SUBCASE("the player declares it") {
        REQUIRE(port::declare_war(w, the_player(w), k.other));
        CHECK(diplomacy::at_war(w, k.root, k.other));
        CHECK_FALSE(port::declare_war(w, the_player(w), k.other));
    }
}

TEST_CASE("the player makes peace on the enemy's terms, or their steward does as it's been told (CHR-25, DIP-3)") {
    Case k;
    World w = as_leader(k);
    REQUIRE(port::declare_war(w, the_player(w), k.other));
    CHECK(facing(port::realm(w, the_player(w)), k.other).why_peace != nullptr);  // too soon
    CHECK_FALSE(port::make_peace(w, the_player(w), k.other));
    w.now += (w.config.dip.min_war_days + 1) * kDay;
    const diplomacy::Terms t = diplomacy::terms(w, k.root, k.other);
    REQUIRE(t.why == nullptr);
    SUBCASE("at once") {
        REQUIRE(port::make_peace(w, the_player(w), k.other));
        const port::Rival v = facing(port::realm(w, the_player(w)), k.other);
        CHECK(v.truce);
        CHECK(v.tribute == doctest::Approx(t.pays));
        CHECK_FALSE(port::declare_war(w, the_player(w), k.other));
    }
    SUBCASE("never, unless they say so") {
        REQUIRE(port::peace_orders(w, the_player(w), PeaceOrders::None));
        for (int day = 0; day < 30; ++day) w.now += kDay, diplomacy::daily(w, nullptr);
        CHECK(diplomacy::at_war(w, k.root, k.other));
        REQUIRE(port::peace_orders(w, the_player(w), PeaceOrders::Any));
        for (int day = 0; day < 60 && diplomacy::at_war(w, k.root, k.other); ++day) w.now += kDay, diplomacy::daily(w, nullptr);
        CHECK_FALSE(diplomacy::at_war(w, k.root, k.other));
    }
}

TEST_CASE("with a player leading each side of a war, peace takes both of them (NET-6, DIP-3)") {
    Case k;
    World w = as_leader(k);
    const Id a = the_player(w);
    const Id b = stage::join(w, k.other);
    stage::fit(w, b, gun2);
    stage::dock(w, b, k.other);
    REQUIRE(stage::appoint(w, b));
    w.characters[at(b)].wealth = 1e7;
    REQUIRE(port::declare_war(w, a, k.other));
    w.now += (w.config.dip.min_war_days + 1) * kDay;
    REQUIRE(diplomacy::terms(w, k.root, k.other).why == nullptr);
    REQUIRE(diplomacy::terms(w, k.other, k.root).why == nullptr);
    REQUIRE(port::peace_orders(w, a, PeaceOrders::Any));
    REQUIRE(port::peace_orders(w, b, PeaceOrders::None));
    for (int day = 0; day < 60; ++day) w.now += kDay, diplomacy::daily(w, nullptr);
    CHECK(diplomacy::at_war(w, k.root, k.other));  // one of them would, and that isn't enough
    REQUIRE(port::peace_orders(w, a, PeaceOrders::None));
    REQUIRE(port::peace_orders(w, b, PeaceOrders::Any));
    for (int day = 0; day < 60; ++day) w.now += kDay, diplomacy::daily(w, nullptr);
    CHECK(diplomacy::at_war(w, k.root, k.other));  // nor the other by themselves
    // Nor by pressing it on a player who's said no: it's made when theirs would take it.
    REQUIRE(port::peace_orders(w, b, PeaceOrders::None));
    CHECK(facing(port::realm(w, a), k.other).why_peace != nullptr);
    CHECK_FALSE(port::make_peace(w, a, k.other));
    CHECK(diplomacy::at_war(w, k.root, k.other));
    REQUIRE(port::peace_orders(w, b, PeaceOrders::Any));
    CHECK(facing(port::realm(w, a), k.other).why_peace == nullptr);
    REQUIRE(port::peace_orders(w, a, PeaceOrders::Any));
    for (int day = 0; day < 60 && diplomacy::at_war(w, k.root, k.other); ++day) w.now += kDay, diplomacy::daily(w, nullptr);
    CHECK_FALSE(diplomacy::at_war(w, k.root, k.other));

    // Nor does one player pay another as they'd pay somebody they've hailed: that isn't a rule yet.
    const double had = w.characters[at(b)].wealth;
    CHECK_FALSE(stage::pay(w, a, b, 100));
    CHECK(w.characters[at(b)].wealth == had);
}

TEST_CASE("a governor who can't stand alone swears to the player if they think well enough of them (CHR-25, FAC-24)") {
    Case k;
    Config c = quiet();
    c.fealty.alone_share = 1e9;  // nobody can
    c.fealty.threat_days = 1000;
    World w = as_leader(k, c);
    const Id them = k.other, lord = gov(w, them);
    me(w).planet = them;
    opinion::seed(w, lord, the_player(w), -50);
    CHECK(std::string(port::audience(w, the_player(w)).why_serve) == "They don't trust you");
    CHECK_FALSE(port::invite(w, the_player(w)));
    // Nobody else would do.
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (gov(w, p) != kNone && gov(w, p) != lord && !is_player(w, gov(w, p))) opinion::seed(w, lord, gov(w, p), -100);
    }
    opinion::seed(w, lord, the_player(w), 60);
    REQUIRE(port::audience(w, the_player(w)).why_serve == nullptr);
    const std::size_t with = fealty::faction_planets(w, them).size(), had = fealty::faction_planets(w, k.root).size();
    REQUIRE(port::invite(w, the_player(w)));
    CHECK(w.planets[at(them)].liege == k.root);
    CHECK(fealty::faction_planets(w, k.root).size() == with + had);
    CHECK(std::string(port::audience(w, the_player(w)).why_serve) == "They're of your faction already");
    // A gift is remembered, and one's enough for a month.
    const double before = opinion::get(w, lord, the_player(w));
    REQUIRE(port::give(w, the_player(w)));
    advance(w, kHour);
    CHECK(opinion::get(w, lord, the_player(w)) > before);
    CHECK_FALSE(port::give(w, the_player(w)));
}

TEST_CASE("the player takes their planet over to another lord who'll have them (CHR-25)") {
    Case k;
    Config c = quiet();
    c.fealty.threat_days = 1000;
    World w = as_lord(k, c);
    const Id leader = gov(w, k.root);
    me(w).planet = k.other;
    opinion::seed(w, gov(w, k.other), the_player(w), -50);
    CHECK_FALSE(port::swear_fealty(w, the_player(w)));
    opinion::seed(w, gov(w, k.other), the_player(w), 10);
    const double before = opinion::get(w, leader, the_player(w));
    REQUIRE(port::swear_fealty(w, the_player(w)));
    CHECK(w.planets[at(k.lord)].liege == k.other);
    CHECK(opinion::get(w, leader, the_player(w)) < before);
}

TEST_CASE("the player sends a fleet and pays for it, and what it takes is theirs (CHR-25, MIL-28)") {
    Case k;
    World w = as_leader(k);
    REQUIRE(port::declare_war(w, the_player(w), k.other));
    const Id goal = k.other;
    test::set_defence(w, goal, 1e7);  // nobody else would try it
    w.config.armada.reach_days = 1000;
    advance(w, 20 * kDay);  // word gets round
    test::set_defence(w, goal, 1);
    while (!port::commanders(w, the_player(w)).empty()) REQUIRE(port::dismiss(w, the_player(w), port::commanders(w, the_player(w))[0].who));
    for (const port::Target& t : port::targets(w, the_player(w))) CHECK(t.why != nullptr);  // nobody to lead it
    CHECK_FALSE(port::send_fleet(w, the_player(w), goal));
    const Id captain = sworn(w, 12);
    const std::vector<port::Target> all = port::targets(w, the_player(w));
    const auto t = std::find_if(all.begin(), all.end(), [&](const port::Target& x) { return x.planet == goal; });
    REQUIRE(t != all.end());
    REQUIRE(std::string(t->why ? t->why : "") == "");
    CHECK(t->chance >= 1.0 / 3);
    CHECK(t->bill > 0);
    REQUIRE(port::send_fleet(w, the_player(w), goal));
    const Id army = w.characters[at(captain)].army;
    REQUIRE(army != kNone);
    CHECK(is_player(w, w.armies[at(army)].sponsor));
    CHECK(armadas::serving(w, the_player(w)) == army);  // they go with it, for no pay but what it takes
    CHECK(port::job(w, the_player(w)).pay == 0);
    CHECK_FALSE(port::send_fleet(w, the_player(w), goal));
    CHECK(port::realm(w, the_player(w)).fleets.size() == 1);
    CHECK(save_world(load_world(save_world(w))) == save_world(w));
    const double purse = me(w).wealth, his = w.characters[at(captain)].wealth;
    armadas::pay_day(w, nullptr);
    CHECK(me(w).wealth < purse);
    CHECK(w.characters[at(captain)].wealth > his);  // it's no venture of the captain's own
    SUBCASE("it takes it") {
        for (int day = 0; day < 90 && fealty::root_of(w, goal) != k.root; ++day) advance(w, kDay);
        CHECK(fealty::root_of(w, goal) == k.root);
        for (int day = 0; day < 60 && !port::realm(w, the_player(w)).fleets.empty(); ++day) advance(w, kDay);
        CHECK(port::realm(w, the_player(w)).fleets.empty());  // and it comes home, not on to the next
    }
    SUBCASE("they call it back") {
        REQUIRE(port::recall(w, the_player(w), army));
        CHECK_FALSE(port::recall(w, the_player(w), army));
        CHECK(w.characters[at(captain)].planet != goal);
    }
    SUBCASE("they can't pay") {
        me(w).wealth = 0;
        w.planets[at(k.root)].faction_treasury = 0;
        armadas::pay_day(w, nullptr);
        CHECK(std::none_of(w.armies.begin(), w.armies.end(), [&](const Army& a) { return a.alive && is_player(w, a.sponsor) && a.action != ArmyAction::Retreat; }));
    }
}
