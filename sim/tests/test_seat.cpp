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
#include "politics/civil.hpp"
#include "politics/fealty.hpp"
#include "economy/projects.hpp"
#include "politics/governor.hpp"
#include "politics/opinion.hpp"
#include "politics/roles.hpp"
#include "politics/service.hpp"

// The player governing a planet (CHR-24).

using namespace lattice;
using test::gun1;
using test::gun2;

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

Character& me(World& w) { return w.characters[at(the_player(w))]; }

// A planet with a liege and no vassals.
Id leaf(const World& w) {
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (!w.planets[at(p)].pirate && w.planets[at(p)].liege != kNone && fealty::vassals(w, p).empty()) return p;
    }
    return kNone;
}

World landed() {
    World w = new_world(test::small(), 3);
    advance(w, 30 * kDay);
    const Id p = leaf(w);
    stage::join(w, p);
    stage::fit(w, the_player(w), gun2);
    stage::dock(w, the_player(w), p);
    return w;
}

// The same, governing where they are, with money in the treasury.
World seated() {
    World w = landed();
    REQUIRE(stage::appoint(w, the_player(w)));
    w.planets[at(me(w).planet)].treasury = 1e8;
    return w;
}

Planet& mine(World& w) { return w.planets[at(me(w).governs)]; }

std::int64_t hands(const World& w) { return static_cast<std::int64_t>(port::commanders(w, the_player(w)).size()); }

}  // namespace

TEST_CASE("the player takes over a planet with everyone who served it, and a steward to run it (CHR-24, FAC-16)") {
    World w = landed();
    const Id p = me(w).planet, before = w.planets[at(p)].governor;
    w.planets[at(p)].treasury = 1e8;
    REQUIRE(port::swear(w, the_player(w)));
    CHECK(port::seat(w, the_player(w)).planet == kNone);
    std::int64_t served = 0;
    for (Id k : w.characters[at(before)].contracts) {
        const Contract& ct = w.contracts[at(k)];
        served += ct.alive && ct.kind == ContractKind::Service && ct.employer == before && !is_player(w, ct.employee);
    }
    REQUIRE(stage::appoint(w, the_player(w)));
    CHECK(is_player(w, w.planets[at(p)].governor));
    CHECK(me(w).governs == p);
    CHECK(service::contract(w, the_player(w)) == kNone);  // nobody's commander any more
    CHECK(w.characters[at(before)].governs == kNone);
    CHECK(hands(w) == served);
    CHECK(w.planets[at(p)].steward != kNone);
    CHECK(port::seat(w, the_player(w)).here);
    CHECK(port::terms(w, the_player(w)).why != nullptr);
    CHECK_FALSE(stage::appoint(w, the_player(w)));  // one at a time
    // It all goes on without them, and saves.
    advance(w, 60 * kDay);
    CHECK(is_player(w, mine(w).governor));
    CHECK(save_world(load_world(save_world(w))) == save_world(w));
}

TEST_CASE("nobody gives the player a planet unless they've asked for one, and then they're weighed like anyone (CHR-17, CHR-24, CHR-20)") {
    World w = landed();
    const Id p = me(w).planet, liege = w.planets[at(p)].liege, lord = w.planets[at(liege)].governor;
    w.planets[at(liege)].treasury = 1e9;
    stage::dock(w, the_player(w), liege);
    REQUIRE(port::swear(w, the_player(w)));
    CHECK(port::standing(w, the_player(w)).place >= 1);
    me(w).reputation = 1e6;
    opinion::seed(w, lord, the_player(w), 100);
    CHECK(port::standing(w, the_player(w)).place == 1);
    const auto open = [&](World& x) {
        Planet& q = x.planets[at(p)];
        const Id old = q.governor;
        x.characters[at(old)].alive = false;
        roles::governor_died(x, p, nullptr);
        q.succession_at = x.now;
        CHECK_FALSE(roles::settle(x, p, nullptr));
    };
    World other = load_world(save_world(w));
    open(other);
    CHECK(!is_player(other, other.planets[at(p)].governor));
    port::seek(w, the_player(w), true);
    stage::place(w, the_player(w), 1, 1, false);  // word finds them wherever they are
    open(w);
    CHECK(is_player(w, w.planets[at(p)].governor));
    CHECK_FALSE(port::sought(w, the_player(w)));
}

TEST_CASE("they govern only while they're there (CHR-24)") {
    World w = seated();
    const port::Seat s = port::seat(w, the_player(w));
    CHECK(port::set_taxes(w, the_player(w), 0.2, 0.1));
    CHECK(mine(w).levy_rate == doctest::Approx(0.2));
    CHECK(port::set_taxes(w, the_player(w), 5, 5));
    CHECK(mine(w).levy_rate == doctest::Approx(w.config.econ.levy_max));
    CHECK(mine(w).tax_rate == doctest::Approx(w.config.econ.tax_max));
    stage::place(w, the_player(w), 1, 1, false);
    CHECK_FALSE(port::set_taxes(w, the_player(w), 0.1, 0.1));
    CHECK_FALSE(port::leave_hiring(w, the_player(w), false));
    CHECK_FALSE(port::plan(w, the_player(w), Project::Works));
    CHECK_FALSE(port::step_down(w, the_player(w)));
    CHECK(port::recruits(w, the_player(w)).empty());
    CHECK(port::seat(w, the_player(w)).planet == s.planet);
    CHECK_FALSE(port::seat(w, the_player(w)).here);
}

TEST_CASE("a higher production tax brings more in and costs order; the next governor goes back to the usual (ECO-18, PRD-22)") {
    World low = seated();
    World high = load_world(save_world(low));
    REQUIRE(port::set_taxes(low, the_player(low), low.config.econ.levy_min, low.config.econ.tax));
    REQUIRE(port::set_taxes(high, the_player(high), high.config.econ.levy_max, high.config.econ.tax));
    CHECK(civil::causes(high, me(high).governs).levy < 0);
    CHECK(civil::causes(low, me(low).governs).levy > 0);
    advance(low, 60 * kDay);
    advance(high, 60 * kDay);
    CHECK(mine(high).levy_avg > 2 * mine(low).levy_avg);
    CHECK(mine(high).order < mine(low).order);
    const Id p = me(high).governs;
    REQUIRE(port::step_down(high, the_player(high)));
    CHECK(high.planets[at(p)].levy_rate == high.config.econ.levy);
    CHECK(civil::causes(high, p).levy == 0);
}

TEST_CASE("the player hires and lets go by hand, and the steward leaves it to them if they say so (CHR-24, SYS-9)") {
    World w = seated();
    REQUIRE(port::leave_hiring(w, the_player(w), false));
    const std::vector<port::Hand> who = port::recruits(w, the_player(w));
    REQUIRE(!who.empty());
    const std::int64_t had = hands(w);
    REQUIRE(who[0].why == nullptr);
    REQUIRE(port::hire(w, the_player(w), who[0].who));
    CHECK(hands(w) == had + 1);
    CHECK_FALSE(port::hire(w, the_player(w), who[0].who));
    CHECK_FALSE(port::hire(w, the_player(w), the_player(w)));
    // Nobody comes or goes without them, however little sense it makes.
    const std::int64_t hires = w.ledger.hires, fires = w.ledger.fires;
    w.config.value.defence = 0;
    const Id p = me(w).governs;
    for (int k = 0; k < 4; ++k) budget::weekly(w, p, nullptr);
    CHECK(hands(w) == had + 1);
    // The steward would let them all go, but for those serving their term.
    REQUIRE(port::dismiss(w, the_player(w), who[0].who));
    CHECK(hands(w) == had);
    CHECK_FALSE(port::dismiss(w, the_player(w), who[0].who));
    CHECK(w.ledger.hires == hires);
    CHECK(w.ledger.fires == fires + 1);
    // And one who isn't paid leaves, as anywhere (MIL-2).
    if (had == 0) REQUIRE(port::hire(w, the_player(w), port::recruits(w, the_player(w))[0].who));
    mine(w).treasury = 0;
    for (std::int64_t k = 0; k < w.config.hire.missed_months; ++k) budget::pay_stipends(w, p, nullptr);
    CHECK(hands(w) == 0);
}

TEST_CASE("the player's projects are built in their order, and after them the steward's choice (CHR-24, PRD-21)") {
    World w = seated();
    const Id p = me(w).governs;
    Planet& q = mine(w);
    q.project = Project::None, q.work = 0;
    q.plan.clear();
    REQUIRE(port::plan(w, the_player(w), Project::Works));
    CHECK(q.project == Project::Works);  // nothing was being built
    REQUIRE(port::plan(w, the_player(w), Project::Constabulary));
    REQUIRE(port::plan(w, the_player(w), Project::Industry));
    CHECK(q.plan == std::vector<Project>{Project::Constabulary, Project::Industry});
    q.work = 12;
    REQUIRE(port::put_aside(w, the_player(w)));
    CHECK(q.project == Project::Constabulary);
    CHECK(q.work == 0);
    CHECK(q.plan == std::vector<Project>{Project::Industry, Project::Works});
    CHECK_FALSE(port::put_aside(w, the_player(w)));  // only one can wait
    REQUIRE(port::unplan(w, the_player(w), 0));
    REQUIRE(port::put_aside(w, the_player(w)));  // but that one can take its place again
    CHECK(q.project == Project::Works);
    CHECK(q.work == 12);
    CHECK(q.plan == std::vector<Project>{Project::Constabulary});
    q.plan.clear();
    q.project = Project::None;
    const Id steward = q.steward;
    REQUIRE(steward != kNone);
    q.steward = kNone;  // with nobody to leave it to, nothing more
    projects::choose(w, p, nullptr);
    CHECK(q.project == Project::None);
    q.steward = steward;
    projects::choose(w, p, nullptr);
    CHECK(q.project != Project::None);
}

TEST_CASE("nothing political is done in the player's name (CHR-24, FAC-11)") {
    World w = seated();
    const Id p = me(w).governs, liege = mine(w).liege;
    w.config.ambition.rebel_scale = 1e9;
    w.config.fealty.petition_p = 1;
    opinion::seed(w, the_player(w), w.planets[at(liege)].governor, -100);
    for (int week = 0; week < 60; ++week) {
        mine(w).order = 1;
        w.now += 7 * kDay;
        governor::weekly(w, p, nullptr);
    }
    CHECK(is_player(w, w.planets[at(p)].governor));
    CHECK(mine(w).liege == liege);
}

TEST_CASE("a planet that revolts throws the player out (CHR-24, ECO-13)") {
    World w = seated();
    const Id p = me(w).governs;
    w.now = (w.config.gen.warmup_days + 1) * kDay;
    w.config.civil.garrison = 0;
    w.config.civil.revolt = 1;
    mine(w).order = 0;
    civil::check_revolt(w, p, nullptr);
    CHECK(me(w).governs == kNone);
    CHECK_FALSE(me(w).pirate);
    CHECK(!is_player(w, w.planets[at(p)].governor));
    CHECK(w.planets[at(p)].governor != kNone);
    CHECK(w.planets[at(p)].liege == kNone);
    CHECK(hands(w) == 0);
    CHECK(port::fallen(w, the_player(w)).planet == p);
    CHECK(port::fallen(w, the_player(w)).how == Fall::Revolt);
}

TEST_CASE("the player can give their planet up, and whoever their liege picks takes over (CHR-24)") {
    World w = seated();
    const Id p = me(w).governs;
    REQUIRE(port::step_down(w, the_player(w)));
    CHECK(me(w).governs == kNone);
    CHECK(!is_player(w, w.planets[at(p)].governor));
    CHECK(w.characters[at(w.planets[at(p)].governor)].governs == p);
    CHECK_FALSE(roles::vacant(w, p));
    CHECK(hands(w) == 0);
    CHECK(port::fallen(w, the_player(w)).planet == kNone);
    // With no liege to choose, too.
    World root = new_world(test::small(), 3);
    advance(root, 30 * kDay);
    stage::join(root, fealty::root_of(root, 0));
    stage::dock(root, the_player(root), fealty::root_of(root, 0));
    REQUIRE(stage::appoint(root, the_player(root)));
    advance(root, 30 * kDay);
    REQUIRE(port::step_down(root, the_player(root)));
    CHECK(me(root).governs == kNone);
}

TEST_CASE("the player's share is a governor's, paid by the month (CHR-24, FAC-21)") {
    World w = seated();
    const double had = me(w).wealth, share = port::seat(w, the_player(w)).share;
    REQUIRE(share > 0);
    budget::pay_governor(w, me(w).governs);
    CHECK(me(w).wealth - had == doctest::Approx(share));
}
