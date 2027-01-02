#include <doctest.h>

#include <cmath>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/ships.hpp"
#include "economy/economy.hpp"
#include "helpers.hpp"
#include "info/facts.hpp"
#include "lattice/port.hpp"
#include "lattice/stage.hpp"
#include "pirates/pirates.hpp"
#include "politics/authority.hpp"
#include "politics/budget.hpp"
#include "politics/civil.hpp"
#include "politics/fealty.hpp"
#include "politics/governor.hpp"
#include "politics/opinion.hpp"
#include "politics/roles.hpp"
#include "war/armadas.hpp"
#include "war/diplomacy.hpp"
#include "war/prizes.hpp"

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
    c.courier.mission_share = 0;
    c.gen.pirate_planets = 0;
    return c;
}

// A planet with a liege, and that liege.
std::pair<Id, Id> sworn_pair(const World& w) {
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].liege != kNone) return {p, w.planets[at(p)].liege};
    }
    return {kNone, kNone};
}

Id gov_of(const World& w, Id planet) { return w.planets[at(planet)].governor; }

}  // namespace

TEST_CASE("deeds move opinion, which fades back toward rest (SYS-10, REL-3)") {
    World w = new_world(quiet(), 41);
    const Id a = gov_of(w, 0), b = gov_of(w, 1);
    CHECK(opinion::get(w, a, b) == opinion::rest(w, a, b));
    opinion::deed(w, a, b, DeedKind::Patronage);
    const double after = opinion::get(w, a, b);
    CHECK(after == doctest::Approx(opinion::rest(w, a, b) + w.config.deed.amount[static_cast<std::size_t>(DeedKind::Patronage)]));
    advance(w, 7 * kDay);
    const double rest = opinion::rest(w, a, b);
    CHECK(opinion::get(w, a, b) == doctest::Approx(rest + (after - rest) * (1 - w.config.rel.fade)));
    for (int i = 0; i < 20; ++i) opinion::deed(w, a, b, DeedKind::Attacked);
    CHECK(opinion::get(w, a, b) == -100);  // clamped
    CHECK(w.characters[at(a)].opinions[0].recent.size() == static_cast<std::size_t>(w.config.rel.recent_deeds));
}

TEST_CASE("a vassal's opinion of its liege rests higher in a faction of its own culture (FAC-11, WLD-19)") {
    World w = new_world(quiet(), 42);
    const auto [vassal, liege] = sworn_pair(w);
    REQUIRE(vassal != kNone);
    const std::vector<Id> faction = fealty::faction_planets(w, fealty::root_of(w, vassal));
    double same = 0;
    for (Id p : faction) same += w.planets[at(p)].region == w.characters[at(gov_of(w, vassal))].culture;
    const double expected = w.config.rel.culture_rest * (same / static_cast<double>(faction.size()) - 0.5);
    CHECK(opinion::rest(w, gov_of(w, vassal), gov_of(w, liege)) == doctest::Approx(expected));
    CHECK(opinion::rest(w, gov_of(w, liege), gov_of(w, vassal)) == 0);  // favor rests at neutral
}

TEST_CASE("taxes are settled daily: the faction tax first, then tribute, cascading (FAC-6, FAC-21)") {
    World w = new_world(quiet(), 43);
    const auto [vassal, liege] = sworn_pair(w);
    Planet& v = w.planets[at(vassal)];
    const Id root = fealty::root_of(w, vassal);
    const double f = fealty::faction_rate(w, vassal);
    REQUIRE(f == doctest::Approx(w.config.fealty.faction_norm));
    CHECK(fealty::faction_rate(w, root) == f);  // the capital pays it too (FAC-23)
    v.untaxed = 0;
    v.own_today = 10000;
    v.tribute_in_today = 2000;
    const double before_v = v.treasury, before_l = w.planets[at(liege)].treasury, before_r = w.planets[at(root)].faction_treasury;
    const double l_in = w.planets[at(liege)].tribute_in_today;
    fealty::settle_taxes(w, vassal);
    const double tax = f * 10000, tribute = v.tribute_rate * (10000 - tax + 2000);
    CHECK(before_v - v.treasury == doctest::Approx(tax + tribute));
    CHECK(w.planets[at(liege)].tribute_in_today - l_in == doctest::Approx(tribute));
    CHECK(w.planets[at(liege)].treasury - before_l == doctest::Approx(tribute));
    CHECK(w.planets[at(root)].faction_treasury - before_r == doctest::Approx(tax));
    CHECK(v.own_today == 0);
    CHECK(v.tribute_in_today == 0);

    SUBCASE("a loss is carried until income covers it") {
        v.own_today = -5000;
        v.tribute_in_today = 2000;
        const double was = v.treasury;
        fealty::settle_taxes(w, vassal);
        CHECK(v.treasury == was);
        CHECK(v.untaxed == doctest::Approx(-3000));
        v.own_today = 10000;
        fealty::settle_taxes(w, vassal);
        const double t2 = f * 7000;
        CHECK(was - v.treasury == doctest::Approx(t2 + v.tribute_rate * (7000 - t2)));
        CHECK(v.untaxed == 0);
    }
    SUBCASE("without cascade, tribute received isn't taxed") {
        w.config.fealty.cascade = false;
        v.own_today = 10000;
        v.tribute_in_today = 2000;
        const double was = v.treasury;
        fealty::settle_taxes(w, vassal);
        CHECK(was - v.treasury == doctest::Approx(tax + v.tribute_rate * (10000 - tax)));
    }
}

TEST_CASE("a rate above its norm costs opinion, more on a poorer planet; below it earns half as much (FAC-6)") {
    World w = new_world(quiet(), 44);
    w.config.econ.op_per_capita = 100;  // running costs, none by default (ECO-4)
    const auto [vassal, liege] = sworn_pair(w);
    Planet& v = w.planets[at(vassal)];
    const auto& f = w.config.fealty;
    const double costs = economy::monthly_costs(w.config, v);
    const Id vg = gov_of(w, vassal), lg = gov_of(w, liege);
    const bool root_is_liege = fealty::root_of(w, vassal) == liege;
    const auto drop = [&](double own, double rate) {
        World t = w;
        Planet& tv = t.planets[at(vassal)];
        tv.own_income = own;
        tv.tribute_in = 0;
        tv.tribute_rate = rate;
        tv.faction_paid = tv.tribute_paid = 0;
        const double was = opinion::get(t, vg, lg);
        fealty::tax_opinion(t, vassal, nullptr);
        return opinion::get(t, vg, lg) - was;
    };
    const double rich = drop(costs * 10, f.tribute_norm + 0.1), poor = drop(costs * 2, f.tribute_norm + 0.1);
    if (!root_is_liege) {  // the faction tax at its norm says nothing
        CHECK(rich == doctest::Approx(w.config.deed.amount[static_cast<std::size_t>(DeedKind::TaxHigh)] * 0.1 / 0.9));
    }
    CHECK(rich < 0);
    CHECK(poor < rich);
    const double cut = drop(costs * 10, f.tribute_norm - 0.1);
    CHECK(cut > 0);
    CHECK(cut < -rich);
}

TEST_CASE("a liege raises tribute while it foresees its vassal loyal enough, and lowers it once it doesn't (FAC-6)") {
    World w = new_world(quiet(), 44);
    const auto [vassal, liege] = sworn_pair(w);
    Planet& v = w.planets[at(vassal)];
    v.own_income = 1e9;  // rich: a step over the norm barely shows
    const double rate = v.tribute_rate;
    for (int i = 0; i < 3; ++i) opinion::deed(w, gov_of(w, vassal), gov_of(w, liege), DeedKind::PlanetGranted);
    fealty::set_rates(w, liege, nullptr);
    CHECK(v.tribute_rate == doctest::Approx(rate + w.config.fealty.rate_step));

    for (int i = 0; i < 6; ++i) opinion::deed(w, gov_of(w, vassal), gov_of(w, liege), DeedKind::Attacked);
    fealty::set_rates(w, liege, nullptr);
    CHECK(v.tribute_rate == doctest::Approx(rate));

    SUBCASE("a poor vassal isn't raised however loyal") {
        v.own_income = economy::monthly_costs(w.config, v);
        for (int i = 0; i < 8; ++i) opinion::deed(w, gov_of(w, vassal), gov_of(w, liege), DeedKind::PlanetGranted);
        fealty::set_rates(w, liege, nullptr);
        CHECK(v.tribute_rate == doctest::Approx(rate));
    }
}

TEST_CASE("a faction's treasury is its own: the capital pays into it, and it leaves with the faction (FAC-23)") {
    World w = new_world(quiet(), 44);
    const auto [vassal, liege] = sworn_pair(w);
    const Id root = fealty::root_of(w, vassal);
    Planet& r = w.planets[at(root)];
    r.untaxed = 0;
    r.own_today = 10000;
    r.treasury = 50000;
    r.faction_treasury = 0;
    const double money = economy::money_held(w);
    fealty::settle_taxes(w, root);
    CHECK(r.faction_treasury == doctest::Approx(r.faction_rate * 10000));
    CHECK(r.treasury == doctest::Approx(50000 - r.faction_rate * 10000));
    CHECK(economy::money_held(w) == doctest::Approx(money));

    // What it owes comes off how full it is, and it pays out no more than it holds.
    for (Planet& p : w.planets) p.own_income = 0;
    r.own_income = 1000;
    r.faction_treasury = 2 * w.config.fealty.full_months * w.config.fealty.faction_norm * 1000;
    CHECK(fealty::fill(w, root) == doctest::Approx(2));
    prizes::owe(w, root, gov_of(w, vassal), r.faction_treasury / 2);
    CHECK(fealty::fill(w, root) == doctest::Approx(1));
    const double held = r.faction_treasury;
    CHECK(fealty::draw(w, root, held + 1) == doctest::Approx(held));
    CHECK(r.faction_treasury == 0);

    // A new root takes it over; a faction that joins another brings it along.
    r.faction_treasury = 700;
    const Id heir = fealty::heir(w, root);
    REQUIRE(heir != kNone);
    prizes::move(w, root, heir);
    CHECK(r.faction_treasury == 0);
    CHECK(w.planets[at(heir)].faction_treasury == doctest::Approx(700));
    w.planets[at(heir)].faction_treasury = 0;
    Id other = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].liege == kNone && p != root && !w.planets[at(p)].pirate) other = p;
    }
    REQUIRE(other != kNone);
    r.faction_treasury = 300;
    const double theirs = w.planets[at(other)].faction_treasury;
    fealty::swear(w, root, other);
    CHECK(r.faction_treasury == 0);
    CHECK(w.planets[at(other)].faction_treasury == doctest::Approx(theirs + 300));
}

TEST_CASE("a root's faction tax follows the faction's treasury, within its members' loyalty (FAC-21, FAC-23)") {
    World w = new_world(quiet(), 44);
    const auto [vassal, liege] = sworn_pair(w);
    const Id root = fealty::root_of(w, vassal);
    Planet& r = w.planets[at(root)];
    const auto& f = w.config.fealty;
    r.own_income = 1e6;
    r.faction_treasury = 1e12;  // full
    fealty::set_rates(w, root, nullptr);
    CHECK(r.faction_rate == doctest::Approx(f.faction_norm - f.rate_step));
    for (int i = 0; i < 5; ++i) fealty::set_rates(w, root, nullptr);
    CHECK(r.faction_rate == doctest::Approx(f.rate_min));  // nothing to save for
    r.faction_treasury = 0;
    for (int i = 0; i < 5; ++i) fealty::set_rates(w, root, nullptr);
    CHECK(r.faction_rate == doctest::Approx(f.faction_norm));

    Id enemy = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].liege == kNone && p != root && !w.planets[at(p)].pirate) enemy = p;
    }
    REQUIRE(enemy != kNone);
    diplomacy::declare_war(w, root, enemy, nullptr);
    fealty::set_rates(w, root, nullptr);
    fealty::set_rates(w, root, nullptr);
    CHECK(r.faction_rate == doctest::Approx(f.faction_norm + 2 * f.rate_step));
    r.faction_treasury = 1e12;
    fealty::set_rates(w, root, nullptr);
    CHECK(r.faction_rate == doctest::Approx(f.faction_norm + 2 * f.rate_step));  // held while it's full

    // Members it foresees turning on it: down, short of money or not.
    r.faction_treasury = 0;
    for (Id m : fealty::faction_planets(w, root)) {
        if (m == root || w.planets[at(m)].governor == kNone) continue;
        w.planets[at(m)].own_income = 1e6;
        for (int i = 0; i < 2; ++i) opinion::deed(w, gov_of(w, m), gov_of(w, root), DeedKind::Attacked);
    }
    fealty::set_rates(w, root, nullptr);
    CHECK(r.faction_rate == doctest::Approx(f.faction_norm + f.rate_step));
}

TEST_CASE("sustained low opinion and an alternative make a governor defect (FAC-11)") {
    Config c = quiet();
    c.fealty.alone_share = 0;  // strong enough to stand alone
    World w = new_world(c, 45);
    // A vassal with vassals of its own: its branch leaves with it.
    Id branch = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].liege != kNone && !fealty::vassals(w, p).empty()) branch = p;
    }
    REQUIRE(branch != kNone);
    const Id liege = w.planets[at(branch)].liege;
    const std::vector<Id> below = fealty::vassals(w, branch);
    for (int i = 0; i < 3; ++i) opinion::deed(w, gov_of(w, branch), gov_of(w, liege), DeedKind::Attacked);

    fealty::check_defection(w, branch, nullptr);
    CHECK(w.planets[at(branch)].liege == liege);  // not yet: it has to last
    advance(w, (w.config.fealty.defect_weeks * 7 - 1) * kDay);
    w.planets[at(branch)].liege = liege;  // in case the weekly cadence already moved it
    for (int i = 0; i < 3; ++i) opinion::deed(w, gov_of(w, branch), gov_of(w, liege), DeedKind::Attacked);
    advance(w, 2 * 7 * kDay);
    CHECK(fealty::root_of(w, branch) == branch);
    for (Id v : below) CHECK(fealty::root_of(w, v) == branch);
    CHECK(w.ledger.defections >= 1);
}

TEST_CASE("a defector too weak to stand alone joins the faction near it that suits it; those it left remember (FAC-11)") {
    Config c = quiet();
    c.fealty.alone_share = 1e9;
    c.fealty.threat_days = 1000;
    World w = new_world(c, 46);
    const auto [vassal, liege] = sworn_pair(w);
    Id rival = kNone;
    for (Id r = 0; r < static_cast<Id>(w.planets.size()); ++r) {
        if (w.planets[at(r)].liege == kNone && r != fealty::root_of(w, vassal) &&
            w.derived.travel(vassal, r) <= static_cast<double>(w.config.fealty.threat_days)) {
            rival = r;
        }
    }
    REQUIRE(rival != kNone);
    for (int i = 0; i < 3; ++i) opinion::deed(w, gov_of(w, vassal), gov_of(w, liege), DeedKind::Attacked);
    for (int i = 0; i < 2; ++i) opinion::deed(w, gov_of(w, rival), gov_of(w, vassal), DeedKind::PlanetGranted);
    w.planets[at(vassal)].low_since = w.now - w.config.fealty.defect_weeks * 7 * kDay;
    // Someone in the way: it won't serve a lord it dislikes, nor a faction that dislikes it.
    const Id old_leader = gov_of(w, fealty::root_of(w, vassal)), old_lord = gov_of(w, liege);
    for (Id r = 0; r < static_cast<Id>(w.planets.size()); ++r) {
        if (w.planets[at(r)].liege == kNone && r != rival) opinion::seed(w, gov_of(w, r), gov_of(w, vassal), -50);
    }
    w.planets[at(rival)].stations = 1000;  // the strongest about
    const double before = opinion::get(w, old_lord, gov_of(w, vassal));
    fealty::check_defection(w, vassal, nullptr);
    CHECK(fealty::root_of(w, vassal) == rival);
    CHECK(w.planets[at(vassal)].tribute_rate == w.config.fealty.tribute_norm);
    CHECK(opinion::get(w, old_lord, gov_of(w, vassal)) < before);
    CHECK(opinion::get(w, old_leader, gov_of(w, vassal)) <= -10);
}

TEST_CASE("the grudge that makes a planet leave its lord is its governor's: a new one starts afresh (FAC-11)") {
    World w = new_world(quiet(), 46);
    const auto [vassal, liege] = sworn_pair(w);
    for (int i = 0; i < 3; ++i) opinion::deed(w, gov_of(w, vassal), gov_of(w, liege), DeedKind::Attacked);
    fealty::check_defection(w, vassal, nullptr);
    CHECK(w.planets[at(vassal)].low_since == w.now);
    const Id next = chars::spawn(w, vassal);
    w.characters[at(gov_of(w, vassal))].governs = kNone;
    roles::seat(w, vassal, next, nullptr);
    CHECK(w.planets[at(vassal)].low_since == kNever);
    CHECK(opinion::get(w, next, gov_of(w, liege)) > w.config.fealty.defect_opinion);
}

TEST_CASE("a small faction that can't stand alone joins a neighbour; one that can stays out (FAC-24)") {
    Config c = quiet();
    c.fealty.petition_p = 1;
    c.fealty.threat_days = 1000;
    for (const double share : {0.0, 1e9}) {
        CAPTURE(share);
        c.fealty.alone_share = share;
        World w = new_world(c, 46);
        Id small = kNone;
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
            if (w.planets[at(p)].liege == kNone && fealty::vassals(w, p).empty()) small = p;
        }
        REQUIRE(small != kNone);
        fealty::check_petition(w, small, nullptr);
        CHECK((w.planets[at(small)].liege == kNone) == (share == 0));
        CHECK(w.ledger.joins == (share == 0 ? 0 : 1));
    }
}

TEST_CASE("the Authority's core fights no one, takes no one's oath and keeps its planets (FAC-13, WLD-27)") {
    Config c = load_config_file(LATTICE_SOURCE_DIR "/configs/v1.toml");
    c.chars.target = 0;
    c.fealty.alone_share = 0;  // any planet could stand alone
    World w = new_world(c, 2);
    const Id core = w.map.seats.back(), lord = w.map.seats.front();
    REQUIRE(authority::home(w, core));
    REQUIRE(!authority::home(w, lord));
    std::vector<Id> mine;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (authority::home(w, p)) mine.push_back(p);
    }
    REQUIRE(mine.size() >= 8);
    for (Id p : mine) CHECK(fealty::root_of(w, p) == core);  // all of it starts under the Authority's seat (GEN-8)
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {  // and nobody else does
        if (!authority::home(w, p)) CHECK(fealty::root_of(w, p) != core);
    }

    // No war, either way: not by a vote, by the player's word, or for a siege.
    diplomacy::declare_war(w, lord, core, nullptr);
    diplomacy::declare_war(w, core, lord, nullptr);
    diplomacy::begin_war(w, lord, core, nullptr);
    CHECK(!diplomacy::at_war(w, lord, core));
    CHECK(diplomacy::enemies(w, core).empty());
    CHECK(stage::start_siege(w, core, lord, {ShipClass::Warship}) == kNone);
    CHECK(stage::start_siege(w, lord, core, {ShipClass::Warship}) == kNone);
    CHECK(w.planets[at(core)].siege == kNone);

    // No oath, either way.
    const Id vassal = mine[0] == core ? mine[1] : mine[0];
    CHECK(std::string(fealty::would_serve(w, vassal, lord).why) == "The CTA's worlds swear to no one else");
    CHECK(std::string(fealty::would_serve(w, lord, core).why) == "The CTA takes no one's oath");

    // However little its planets think of it, they don't leave, revolt or turn pirate.
    for (Id p : mine) {
        if (p == core) continue;
        const Id liege = w.planets[at(p)].liege;
        REQUIRE(liege != kNone);
        for (int i = 0; i < 6; ++i) opinion::deed(w, gov_of(w, p), gov_of(w, liege), DeedKind::Attacked);
        REQUIRE(opinion::get(w, gov_of(w, p), gov_of(w, liege)) < w.config.fealty.defect_opinion);
        w.planets[at(p)].low_since = w.now - 1000 * kDay;  // for long enough, were it anyone else's
        fealty::check_defection(w, p, nullptr);
        CHECK(w.planets[at(p)].liege == liege);
        CHECK(!civil::can_revolt(w, p));
        pirates::secede(w, p, nullptr);
        pirates::flip(w, p, nullptr);
        CHECK(!w.planets[at(p)].pirate);
        CHECK(fealty::root_of(w, p) == core);
    }

    // Without the culture layout there's no such faction.
    const World plain = new_world(Config{}, 1);
    for (Id p = 0; p < static_cast<Id>(plain.planets.size()); ++p) CHECK(!authority::home(plain, p));
}

TEST_CASE("a player who governs one of the Authority's planets is held to the same (FAC-13, CHR-24, CHR-25)") {
    Config c = load_config_file(LATTICE_SOURCE_DIR "/configs/v1.toml");
    c.chars.target = 0;
    c.fealty.threat_days = 1000;  // nowhere is too far to swear to
    c.armada.reach_days = 1000;   // or to send a fleet to
    const auto seat = [](World& w, Id p) {
        stage::join(w, p);
        stage::fit(w, the_player(w), test::gun2);
        stage::dock(w, the_player(w), p);
        REQUIRE(stage::appoint(w, the_player(w)));
    };
    const auto said = [](const char* why) { return std::string(why ? why : ""); };
    const std::string no_oath = "The CTA's worlds swear to no one else", no_war = "The CTA is at war with no one";

    SUBCASE("one of its lords can't take their planet to another faction, or break away") {
        World w = new_world(c, 2);
        const Id core = w.map.seats.back(), other = w.map.seats.front();
        Id home = kNone;
        for (Id p = 0; p < static_cast<Id>(w.planets.size()) && home == kNone; ++p) {
            if (p != core && authority::home(w, p) && w.planets[at(p)].liege != kNone && w.planets[at(p)].governor != kNone) home = p;
        }
        REQUIRE(home != kNone);
        seat(w, home);
        const Id liege = w.planets[at(home)].liege, lord = gov_of(w, liege), leader = gov_of(w, core);

        // Swearing to someone who'd have anyone else: they think the world of the player.
        w.characters[at(the_player(w))].planet = other;
        opinion::seed(w, gov_of(w, other), the_player(w), 90);
        const port::Audience a = port::audience(w, the_player(w));
        REQUIRE(a.governor == gov_of(w, other));
        CHECK(said(a.why_have) == no_oath);
        CHECK_FALSE(port::swear_fealty(w, the_player(w)));
        CHECK(w.planets[at(home)].liege == liege);
        CHECK(fealty::root_of(w, home) == core);

        // Breaking away: it isn't done, and nobody thinks the less of them for trying.
        w.characters[at(the_player(w))].planet = home;
        const double lords = opinion::get(w, lord, the_player(w)), leaders = opinion::get(w, leader, the_player(w));
        const port::Realm r = port::realm(w, the_player(w));
        CHECK(said(r.why_leave) == no_oath);
        CHECK_FALSE(port::break_away(w, the_player(w)));
        CHECK(w.planets[at(home)].liege == liege);
        CHECK(opinion::get(w, lord, the_player(w)) == lords);
        CHECK(opinion::get(w, leader, the_player(w)) == leaders);

        // Nor do they send a fleet to take a planet, a pirate one included, and the page says whose rule that is.
        Id haven = kNone;
        for (Id p = 0; p < static_cast<Id>(w.planets.size()) && haven == kNone; ++p) {
            if (w.planets[at(p)].pirate) haven = p;
        }
        REQUIRE(haven != kNone);
        pirates::observe(w, info::planet_facts(w, home), haven);  // they've heard what it is
        const std::vector<armadas::Errand> errands = armadas::errands(w, the_player(w));
        REQUIRE(!errands.empty());
        for (const armadas::Errand& e : errands) {
            CHECK(said(e.why) == "The CTA takes no planet");
            CHECK_FALSE(port::send_fleet(w, the_player(w), e.target));
        }
    }

    SUBCASE("nobody gives them one of its planets, and its lords say so") {
        World w = new_world(c, 2);
        const Id core = w.map.seats.back(), other = w.map.seats.front();
        stage::join(w, core);
        stage::fit(w, the_player(w), test::gun2);
        stage::dock(w, the_player(w), core);
        w.characters[at(the_player(w))].reputation = 1e6;  // as able as anyone could ask
        port::seek(w, the_player(w), true);
        Id home = kNone;
        for (Id p = 0; p < static_cast<Id>(w.planets.size()) && home == kNone; ++p) {
            if (p != core && authority::home(w, p)) home = p;
        }
        REQUIRE(home != kNone);
        // Alone in the running, they'd be given anyone else's planet, and never the Authority's.
        CHECK(is_player(w, roles::best_governor(w, {the_player(w)}, gov_of(w, other), other)));
        CHECK(!is_player(w, roles::best_governor(w, {the_player(w)}, gov_of(w, core), home)));
        CHECK(!is_player(w, roles::best_governor(w, {the_player(w)}, gov_of(w, core), core)));
        // Serving one of its lords, the page says why none will come of it.
        w.planets[at(core)].treasury = 1e9;
        REQUIRE(port::swear(w, the_player(w)));
        CHECK(said(port::standing(w, the_player(w)).why) == "The CTA gives its planets to none but its own");
        // One of its seats falls empty: it goes to somebody else, though they asked.
        Planet& q = w.planets[at(home)];
        w.characters[at(q.governor)].alive = false;
        roles::governor_died(w, home, nullptr);
        q.succession_at = w.now;
        roles::settle(w, home, nullptr);
        advance(w, 30 * kDay);
        CHECK(!is_player(w, w.planets[at(home)].governor));
        CHECK(w.characters[at(the_player(w))].governs == kNone);
    }

    SUBCASE("its leader is offered no war, and none starts by their word") {
        World w = new_world(c, 2);
        const Id core = w.map.seats.back();
        seat(w, core);
        const port::Realm r = port::realm(w, the_player(w));
        REQUIRE(r.leads);
        REQUIRE(!r.rivals.empty());
        std::vector<double> before;
        for (Id p : fealty::faction_planets(w, core)) before.push_back(p == core ? 0 : opinion::get(w, gov_of(w, p), the_player(w)));
        for (const port::Rival& v : r.rivals) {
            CHECK(said(v.why_war) == no_war);
            CHECK_FALSE(port::declare_war(w, the_player(w), v.root));
            diplomacy::begin_war(w, core, v.root, nullptr);  // and were it asked for anyway
            CHECK(!diplomacy::at_war(w, core, v.root));
        }
        CHECK(w.ledger.wars_forced == 0);  // no war was forced on its lords, so none of them resents one
        std::size_t i = 0;
        for (Id p : fealty::faction_planets(w, core)) {
            if (p != core) CHECK(opinion::get(w, gov_of(w, p), the_player(w)) == before[i]);
            ++i;
        }
    }
}

TEST_CASE("the starting commanders match each planet's income (GEN-9)") {
    Config c = quiet();
    c.chars.target = 250;  // room for the starting commanders
    c.chars.spawn_per_day = 0;
    const World w = new_world(c, 47);
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].pirate) continue;
        double power = 0;
        for (Id k : w.characters[at(gov_of(w, p))].contracts) {
            const Contract& ct = w.contracts[at(k)];
            if (ct.kind == ContractKind::Service) power += ships::fleet(w, w.characters[at(ct.employee)]).combat;
        }
        const double target = c.gen.commanders_per_income * w.planets[at(p)].income_avg * c.time.payment_days;
        CHECK(power >= target);
        CHECK(power < target + 1.2 * c.ship.classes[static_cast<std::size_t>(ShipClass::Warship)].combat);  // the last one hired may be a warship
    }
}

TEST_CASE("the budget keeps commanders while they're worth it and lets them go when not (SYS-5, SYS-9)") {
    Config c = quiet();
    c.econ.op_per_capita = 100;  // running costs, none by default (ECO-4)
    c.chars.target = 250;  // room for the starting commanders
    c.chars.spawn_per_day = 0;
    c.civil.fleet = 0;  // hired to fight, not to keep order (PRD-22)
    World w = new_world(c, 48);
    w.config.hire.bonus_months = 0;  // no bonus, so no term to serve (MIL-23)
    Id rich = 0;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].income_avg > w.planets[at(rich)].income_avg) rich = p;
    }
    const Id gov = gov_of(w, rich);
    auto count = [&] {
        int n = 0;
        for (Id k : w.characters[at(gov)].contracts) n += w.contracts[at(k)].alive && w.contracts[at(k)].kind == ContractKind::Service;
        return n;
    };
    REQUIRE(count() > 0);
    // Plenty of candidates at the planet, income to spare after its running costs and money
    // above its savings target (SYS-5): the budget hires up to where value stops covering cost.
    Planet& rp = w.planets[at(rich)];
    rp.net_avg = 5 * economy::monthly_costs(w.config, rp) / static_cast<double>(w.config.time.payment_days);
    rp.treasury = 1.1 * economy::savings_target(w.config, rp);
    for (int i = 0; i < 10; ++i) {
        const Id id = chars::spawn(w, rich);
        w.characters[at(id)].ships = {ships::variant(w.map, w.characters[at(id)].culture, gun1)};
    }
    budget::weekly(w, rich, nullptr);
    const int hired = count();
    CHECK(hired > 0);
    CHECK(hired < 11 + 4);
    // Income and savings gone: nobody is worth a stipend.
    w.planets[at(rich)].net_avg = 0;  // the budget reads net income (OPN-39)
    w.planets[at(rich)].treasury = 0;
    budget::weekly(w, rich, nullptr);
    CHECK(count() == 0);
    CHECK(w.ledger.fires >= hired);
}

namespace {

// The richest planet of a world, made rich enough to hire anyone: two million a month, a
// billion in the treasury, and commanders worth far more than they cost.
Id rich_planet(World& w) {
    Id rich = 0;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].income_avg > w.planets[at(rich)].income_avg) rich = p;
    }
    w.planets[at(rich)].net_avg = 2e6 / static_cast<double>(w.config.time.payment_days);
    w.planets[at(rich)].treasury = 1e9;
    w.config.value.defence = 1e3;  // worth hiring everyone it can
    // Nobody to hire but whom a test puts there: candidates only at the planet, and the
    // characters there that don't serve it sent elsewhere.
    w.config.hire.range_days = 0;
    const Id elsewhere = rich == 0 ? 1 : 0;
    for (Id id = 0; id < static_cast<Id>(w.characters.size()); ++id) {
        Character& ch = w.characters[at(id)];
        if (ch.planet != rich || id == w.planets[at(rich)].governor) continue;
        const Id k = contracts::held(w, id, ContractKind::Service);
        if (k == kNone || w.contracts[at(k)].employer != w.planets[at(rich)].governor) ch.planet = elsewhere;
    }
    return rich;
}

// The governor a character serves, or kNone.
Id serves(const World& w, Id id) {
    const Id k = contracts::held(w, id, ContractKind::Service);
    return k == kNone ? kNone : w.contracts[at(k)].employer;
}

}  // namespace

TEST_CASE("a governor hires commanders to keep order, more of them where it's short (PRD-22, SYS-5)") {
    const auto hired = [](double fleet, double base) {
        Config c = quiet();
        c.chars.spawn_per_day = 0;
        c.hire.bonus_months = 0;
        c.value.defence = 0;  // nothing to fight
        c.civil.fleet = fleet;
        c.civil.base = base;
        World w = new_world(c, 48);
        Planet& p = w.planets[0];
        p.net_avg = 1e5;
        p.value_avg = 1e5;
        p.treasury = 2 * economy::savings_target(w.config, p);
        for (int i = 0; i < 10; ++i) {
            const Id id = chars::spawn(w, 0);
            w.characters[at(id)].ships = {ships::variant(w.map, w.characters[at(id)].culture, gun1)};
        }
        budget::weekly(w, 0, nullptr);
        int n = 0;
        for (Id k : w.characters[at(gov_of(w, 0))].contracts) n += w.contracts[at(k)].alive && w.contracts[at(k)].kind == ContractKind::Service;
        return n;
    };
    CHECK(hired(0, 0.5) == 0);
    CHECK(hired(0.15, 0.8) > 0);
    CHECK(hired(0.15, 1) <= hired(0.15, 0.8));
}

TEST_CASE("anyone can be hired: a hire is paid for a ship to fight in and buys it (MIL-23)") {
    Config c = quiet();
    c.chars.target = 250;  // room for the starting commanders
    c.chars.spawn_per_day = 0;
    c.civil.fleet = 0;  // hired to fight, not to keep order (PRD-22)
    World w = new_world(c, 48);
    const Id rich = rich_planet(w);
    const Id gov = gov_of(w, rich);
    // Someone with only a shuttle at the planet.
    const Id id = chars::spawn(w, rich);
    Character& ch = w.characters[at(id)];
    ch.ships = {ships::variant(w.map, ch.culture, ShipClass::Shuttle)};
    ch.wealth = 0;
    ch.earned_cargo = ch.earned_combat = 0;
    REQUIRE(ships::fleet(w, ch).combat < c.scout.min_combat);
    // No bonus: it can't be hired.
    w.config.hire.bonus_months = 0;
    budget::weekly(w, rich, nullptr);
    CHECK(serves(w, id) == kNone);
    CHECK(w.ledger.bonuses == 0);
    // With one, the budget hires it for the power it will field, pays the bonus (a fighter's
    // price) in cash, and it buys a ship to fight in with it.
    w.config.hire.bonus_months = 12;
    const double treasury = w.planets[at(rich)].treasury;
    budget::weekly(w, rich, nullptr);
    CHECK(serves(w, id) == gov);
    CHECK(w.ledger.bonuses > 0);
    CHECK(w.planets[at(rich)].treasury < treasury);
    CHECK(ships::fleet(w, ch).combat >= c.scout.min_combat);
    CHECK(ch.ships.size() == 1);  // in place of the shuttle (SYS-8)
    CHECK(ch.earned_combat == 0);  // the bonus isn't earnings
    // Kept, it isn't paid another.
    const auto paid = w.ledger.bonuses;
    const Id k = contracts::held(w, id, ContractKind::Service);
    budget::weekly(w, rich, nullptr);
    CHECK(contracts::held(w, id, ContractKind::Service) == k);
    CHECK(w.ledger.bonuses == paid);
    // Worth nothing now, it still serves out its term while the planet can pay...
    w.planets[at(rich)].net_avg = 0;
    w.config.value.defence = 0;
    budget::weekly(w, rich, nullptr);
    CHECK(contracts::held(w, id, ContractKind::Service) == k);
    // ...and is let go after it.
    w.contracts[at(k)].start = w.now - static_cast<Time>(w.config.hire.bonus_months * static_cast<double>(c.time.payment_days * kDay)) - kDay;
    budget::weekly(w, rich, nullptr);
    CHECK(serves(w, id) == kNone);
}

TEST_CASE("a rich planet outbids, up to a cap, and lures another's commander (MIL-24)") {
    Config c = quiet();
    c.chars.target = 250;
    c.chars.spawn_per_day = 0;
    World w = new_world(c, 48);
    const Id rich = rich_planet(w);
    const Id gov = gov_of(w, rich);
    // Another planet's commander, idle at the rich planet, paid the standard stipend.
    Id other = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && other == kNone; ++p) {
        if (p != rich && !w.planets[at(p)].pirate) other = p;
    }
    const Id id = chars::spawn(w, rich);
    Character& ch = w.characters[at(id)];
    ch.ships = {ships::variant(w.map, ch.culture, gun2)};
    const double stipend = budget::stipend(w, ch);
    const Id first = contracts::sign(w, ContractKind::Service, gov_of(w, other), id, stipend, c.time.payment_days * kDay);
    // Not in its term (MIL-23), when it isn't lured.
    budget::weekly(w, rich, nullptr);
    CHECK(serves(w, id) == gov_of(w, other));
    const Time term = static_cast<Time>(w.config.hire.bonus_months * static_cast<double>(c.time.payment_days * kDay));
    w.contracts[at(first)].start = w.now - term - kDay;
    // Nobody is lured with lure_margin 0.
    w.config.hire.lure_margin = 0;
    budget::weekly(w, rich, nullptr);
    CHECK(serves(w, id) == gov_of(w, other));
    // With it, the rich planet bids it away: its old pay x lure_margin, within bid_max x
    // the stipend, and a signing bonus.
    w.config.hire.lure_margin = 1.25;
    budget::weekly(w, rich, nullptr);
    REQUIRE(serves(w, id) == gov);
    CHECK(w.ledger.lures == 1);
    const Id k = contracts::held(w, id, ContractKind::Service);
    CHECK(w.contracts[at(k)].pay == doctest::Approx(1.25 * stipend));
    CHECK(w.ledger.bonuses == 1);
    // One paid more than bid_max x the stipend isn't lured.
    contracts::end(w, k);
    const Id rich_pay = contracts::sign(w, ContractKind::Service, gov_of(w, other), id, 10 * w.config.hire.bid_max * budget::stipend(w, ch), c.time.payment_days * kDay);
    w.contracts[at(rich_pay)].start = w.now - term - kDay;
    budget::weekly(w, rich, nullptr);
    CHECK(serves(w, id) == gov_of(w, other));
}

TEST_CASE("below its reserve a budget hires no one; upkeep comes from income, and under threat from savings (SYS-5)") {
    Config c = quiet();
    c.econ.op_per_capita = 100;  // running costs, none by default (ECO-4)
    c.chars.target = 250;  // room for the starting commanders
    c.chars.spawn_per_day = 0;
    World w = new_world(c, 48);
    w.config.hire.bonus_months = 0;  // no bonus, so no term to serve (MIL-23)
    Id rich = kNone, enemy = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].liege != kNone || w.planets[at(p)].pirate) continue;
        if (rich == kNone || w.planets[at(p)].income_avg > w.planets[at(rich)].income_avg) rich = p;
    }
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && enemy == kNone; ++p) {
        if (p != rich && w.planets[at(p)].liege == kNone && !w.planets[at(p)].pirate) enemy = p;
    }
    REQUIRE(enemy != kNone);
    const Id gov = gov_of(w, rich);
    auto count = [&](const World& x) {
        int n = 0;
        for (Id k : x.characters[at(gov)].contracts) n += x.contracts[at(k)].alive && x.contracts[at(k)].kind == ContractKind::Service;
        return n;
    };
    REQUIRE(count(w) > 0);
    Planet& rp = w.planets[at(rich)];
    const double income = 5 * economy::monthly_costs(w.config, rp);
    rp.net_avg = income / static_cast<double>(w.config.time.payment_days);
    rp.treasury = 0.9 * economy::treasury_reserve(w.config, rp);
    for (int i = 0; i < 10; ++i) {
        const Id id = chars::spawn(w, rich);
        w.characters[at(id)].ships = {ships::variant(w.map, w.characters[at(id)].culture, gun1)};
    }
    // Below the reserve: no growth, but income after its bills keeps the commanders it has.
    World poor = w;
    const auto hires = w.ledger.hires;
    budget::weekly(w, rich, nullptr);
    CHECK(w.ledger.hires == hires);
    CHECK(count(w) > 0);
    // Running costs above its income: at peace it lets them go to refill its savings...
    poor.config.econ.op_per_capita += income / rp.population;
    World war = poor;
    budget::weekly(poor, rich, nullptr);
    CHECK(count(poor) == 0);
    // ...under threat it spends them on its defence.
    diplomacy::declare_war(war, rich, enemy, nullptr);
    REQUIRE(budget::threat(war, rich) > 1);
    budget::weekly(war, rich, nullptr);
    CHECK(count(war) > 0);
}

TEST_CASE("a treasury pays its bills in order and never owes; a commander unpaid twice running leaves (ECO-19)") {
    World w = new_world(quiet(), 50);
    const auto [vassal, liege] = sworn_pair(w);
    Planet& p = w.planets[at(liege)];
    const Id id = chars::spawn(w, liege);
    w.characters[at(id)].ships = {ships::variant(w.map, w.characters[at(id)].culture, gun1)};
    const Id k = contracts::sign(w, ContractKind::Service, p.governor, id, 1000, w.config.time.payment_days * kDay);
    p.treasury = 1e9;
    budget::pay_stipends(w, liege, nullptr);
    CHECK(w.contracts[at(k)].missed == 0);
    const double before = opinion::get(w, id, p.governor);
    p.treasury = 0;
    budget::pay_stipends(w, liege, nullptr);
    CHECK(p.treasury == 0);
    CHECK(w.contracts[at(k)].alive);
    CHECK(w.contracts[at(k)].missed == 1);
    CHECK(opinion::get(w, id, p.governor) < before);
    budget::pay_stipends(w, liege, nullptr);
    CHECK_FALSE(w.contracts[at(k)].alive);
}

TEST_CASE("dues fund the Authority, which spends a share on the network (SYS-20, ECO-10)") {
    World w = new_world(quiet(), 50);
    Id holder = kNone, other = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        (governor::holds_gates(w, p) ? holder : other) = p;
    }
    REQUIRE(holder != kNone);
    REQUIRE(other != kNone);
    const double h0 = w.planets[at(holder)].treasury, o0 = w.planets[at(other)].treasury;
    const auto& d = w.config.dues;
    w.planets[at(holder)].liege = w.planets[at(other)].liege = kNone;  // no tribute in the way
    // Each pays for the network, the holder for its gates too, and either a little more for a hop lane if it has one.
    const double hops = d.hop * (governor::has_hop(w, holder) + governor::has_hop(w, other));
    CHECK(governor::dues_owed(w, holder) == doctest::Approx(d.access + d.gate + (governor::has_hop(w, holder) ? d.hop : 0)));
    CHECK(governor::dues_owed(w, other) == doctest::Approx(d.access + (governor::has_hop(w, other) ? d.hop : 0)));
    governor::monthly(w, holder, nullptr);
    governor::monthly(w, other, nullptr);
    CHECK(h0 - w.planets[at(holder)].treasury >= governor::dues_owed(w, holder) - 1e-6);
    CHECK(o0 - w.planets[at(other)].treasury >= governor::dues_owed(w, other) - 1e-6);
    CHECK(w.authority.treasury == doctest::Approx((2 * d.access + d.gate + hops) * (1 - d.maintenance)));
    CHECK(w.ledger.maintenance == doctest::Approx((2 * d.access + d.gate + hops) * d.maintenance));
}

TEST_CASE("a planet with a hop lane pays a little more in dues, and a pirate planet nothing (ECO-10, ECO-14)") {
    Config c = quiet();
    c.dues.hop = 40;
    c.gen.gate_lanes = c.gen.far_lanes = 0.5;  // or every planet has one
    World w = new_world(c, 50);
    REQUIRE(c.dues.hop < c.dues.gate);
    int with = 0, without = 0;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        // A lane to another planet or a moon, or to its own gate: either is a hop.
        bool hop = false;
        for (const HopLane& h : w.map.hop_lanes) hop = hop || h.a == p || h.b == p;
        for (Id q : w.map.groups[at(w.planets[at(p)].group)].lanes) hop = hop || q == p;
        CHECK(governor::has_hop(w, p) == hop);
        (hop ? with : without) += 1;
        const double lawful = c.dues.access + (governor::holds_gates(w, p) ? c.dues.gate : 0) + (hop ? 40 : 0);
        CHECK(governor::dues_owed(w, p) == doctest::Approx(w.planets[at(p)].pirate ? 0 : lawful));
    }
    REQUIRE(with > 0);
    REQUIRE(without > 0);
    // It's paid with the rest, to the Authority.
    Id payer = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && payer == kNone; ++p) {
        if (governor::has_hop(w, p) && !governor::holds_gates(w, p) && !w.planets[at(p)].pirate) payer = p;
    }
    REQUIRE(payer != kNone);
    w.planets[at(payer)].liege = kNone;
    w.planets[at(payer)].treasury = 1e6;
    governor::monthly(w, payer, nullptr);
    CHECK(w.ledger.dues == doctest::Approx(c.dues.access + 40));
    CHECK(w.authority.treasury == doctest::Approx((c.dues.access + 40) * (1 - c.dues.maintenance)));
    // A pirate planet owes none of it.
    pirates::flip(w, payer, nullptr);
    CHECK(governor::dues_owed(w, payer) == 0);
}

TEST_CASE("sworn commanders are paid monthly and serve at home (MIL-2)") {
    Config c = quiet();
    c.chars.target = 250;  // room for the starting commanders
    c.chars.spawn_per_day = 0;
    World w = new_world(c, 51);
    advance(w, 35 * kDay);
    CHECK(w.ledger.stipends > 0);
    for (const Contract& k : w.contracts) {
        if (!k.alive || k.kind != ContractKind::Service) continue;
        const Character& ch = w.characters[at(k.employee)];
        if (ch.planet != kNone) CHECK(ch.planet == w.characters[at(k.employer)].governs);
    }
}

TEST_CASE("swearing into one's own branch is refused: trees never cycle (FAC-2)") {
    World w = new_world(quiet(), 52);
    Id parent = kNone, child = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        const std::vector<Id> below = fealty::vassals(w, p);
        if (!below.empty()) parent = p, child = below[0];
    }
    REQUIRE(parent != kNone);
    const Id before = w.planets[at(parent)].liege;
    fealty::swear(w, parent, child);
    CHECK(w.planets[at(parent)].liege == before);
}
