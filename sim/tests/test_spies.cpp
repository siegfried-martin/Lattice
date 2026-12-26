#include <doctest.h>

#include <algorithm>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/ships.hpp"
#include "helpers.hpp"
#include "info/facts.hpp"
#include "pirates/suspicion.hpp"
#include "chars/missions.hpp"
#include "politics/budget.hpp"
#include "politics/court.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "war/armies.hpp"
#include "war/diplomacy.hpp"
#include "war/spies.hpp"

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
    c.gen.pirate_planets = 0;
    c.dip.declare_threshold = 1e9;
    c.value.invade_months = 0;
    c.raid.share = 0;
    c.sus.detect = 0;  // nobody looks, unless a test says so
    c.sus.ship = 0;
    c.sus.no_trade = c.sus.muster = 0;
    return c;
}

struct Front {
    Id root_a = kNone, root_b = kNone, a = kNone, b = kNone;
};
Front front(const World& w) {
    Front f;
    double best = 1e9;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
            const Id rp = fealty::root_of(w, p), rq = fealty::root_of(w, q);
            if (rp == rq || fealty::faction_planets(w, rp).size() < 3 || fealty::faction_planets(w, rq).size() < 3) continue;
            if (w.derived.travel(p, q) < best) best = w.derived.travel(p, q), f = {rp, rq, p, q};
        }
    }
    return f;
}

Id trader(World& w, Id planet) {
    const Id id = chars::spawn(w, planet);
    Character& c = w.characters[at(id)];
    c.ships = {ships::variant(w.map, c.culture, ShipClass::Freighter)};
    c.wealth = 50000;
    return id;
}

void know_war(World& w, const Front& f, Id planet) {
    info::learn_state(w.characters[at(w.planets[at(planet)].governor)].facts, f.root_a, f.root_b, DipState::War, w.now);
}

// a's governor pays (no steward), cautious and rich, and a job against b is posted.
Id posted_job(World& w, const Front& f, Id target = kNone) {
    Character& g = w.characters[at(w.planets[at(f.a)].governor)];
    g.risk = 0;
    g.wealth = 1e6;
    if (target == kNone) {
        w.planets[at(f.a)].net_avg = 1e5;  // an allowance worth thousands
        court::spy_monthly(w, f.a);
        court::post_spy_job(w, f.a, nullptr);
    } else {
        const double days = w.derived.travel(f.a, target) + w.derived.travel(target, f.a);
        missions::post_spy(w, f.a, w.planets[at(f.a)].governor, target, !fealty::vassals(w, target).empty(), 50 * days, nullptr);
    }
    for (Id m : w.planets[at(f.a)].missions) {
        if (spies::job(w.missions[at(m)])) return m;
    }
    return kNone;
}

// A spy on the job, standing at its target.
Id spy_at_target(World& w, const Front& f, Id mid) {
    const Id id = trader(w, f.a);
    missions::take(w, id, mid, nullptr);
    Character& c = w.characters[at(id)];
    c.route.clear();
    c.planet = w.missions[at(mid)].target;
    return id;
}

}  // namespace

TEST_CASE("spy jobs are posted at war from the payer's own money, within its allowance, never at peace or with spies off (SYS-17, FAC-16)") {
    World w = new_world(quiet(), 115);
    const Front f = front(w);
    CHECK(posted_job(w, f) == kNone);  // at peace
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    know_war(w, f, f.a);
    const Id payer = w.planets[at(f.a)].governor;
    const Id mid = posted_job(w, f);
    REQUIRE(mid != kNone);
    const Mission& m = w.missions[at(mid)];
    CHECK(fealty::root_of(w, m.target) == f.root_b);
    CHECK(court::spymaster(w, f.a) == payer);
    // The allowance: spy.share x threat x (1 - risk / 2) of the payer's own income.
    const double allowance = w.config.spy.share * budget::threat(w, f.a) * court::own_income(w, payer);
    double posted = 0;
    std::vector<Id> targets;
    for (Id k : w.planets[at(f.a)].missions) {
        if (!spies::job(w.missions[at(k)])) continue;
        posted += w.missions[at(k)].base_pay;
        targets.push_back(w.missions[at(k)].target);
    }
    CHECK(w.characters[at(payer)].wealth == doctest::Approx(1e6 - posted));  // set aside when posted
    CHECK(w.planets[at(f.a)].spy_budget == doctest::Approx(allowance - posted));
    CHECK(w.ledger.spy_jobs == static_cast<std::int64_t>(targets.size()));
    // One job per target.
    std::sort(targets.begin(), targets.end());
    CHECK(std::adjacent_find(targets.begin(), targets.end()) == targets.end());
    court::post_spy_job(w, f.a, nullptr);
    CHECK(w.ledger.spy_jobs == static_cast<std::int64_t>(targets.size()));
    // At court it can't spend what's left of the allowance.
    CHECK(court::spare(w, payer) == doctest::Approx(w.characters[at(payer)].wealth -
                                                    w.config.court.reserve_months * court::own_income(w, payer) -
                                                    w.planets[at(f.a)].spy_budget));
    // It expires untaken: the money comes back, to the payer and to the allowance.
    const double left = w.planets[at(f.a)].spy_budget;
    for (Id k : std::vector<Id>(w.planets[at(f.a)].missions)) {
        if (spies::job(w.missions[at(k)])) missions::expire(w, k, nullptr);
    }
    CHECK(w.planets[at(f.a)].spy_budget == doctest::Approx(left + posted));
    CHECK(w.characters[at(payer)].wealth == doctest::Approx(1e6));

    Config off = quiet();
    off.spy.enabled = false;
    World v = new_world(off, 115);
    diplomacy::declare_war(v, f.root_a, f.root_b, nullptr);
    know_war(v, f, f.a);
    CHECK(posted_job(v, f) == kNone);
}

TEST_CASE("a spy job is for an independent, on a secret contract (SYS-17, INF-13)") {
    World w = new_world(quiet(), 111);
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    know_war(w, f, f.a);
    const Id mid = posted_job(w, f);
    REQUIRE(mid != kNone);
    const Id id = trader(w, f.a);
    CHECK(missions::qualifies(w, id, w.missions[at(mid)]));
    // A sworn member doesn't qualify.
    const Id member = trader(w, f.a);
    contracts::sign(w, ContractKind::Service, w.planets[at(f.a)].governor, member, 1, 30 * kDay);
    CHECK(!missions::qualifies(w, member, w.missions[at(mid)]));
    missions::take(w, id, mid, nullptr);
    CHECK(contracts::held(w, id, ContractKind::Spy) != kNone);
    CHECK(chars::faction_of(w, w.characters[at(id)]) == kNone);
    CHECK(spies::target_faction(w, w.characters[at(id)]) == f.root_b);
}

TEST_CASE("a spy goes to the enemy, trades for cover, reports home and is paid (INF-13, MSN-11)") {
    Config c = quiet();
    c.board.enabled = false;  // its one mission is the spying
    World w = new_world(c, 112);
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    know_war(w, f, f.a);
    const Id mid = posted_job(w, f);
    REQUIRE(mid != kNone);
    const Id id = trader(w, f.a);
    missions::take(w, id, mid, nullptr);
    advance(w, 60 * kDay);
    CHECK(w.missions[at(mid)].state == MissionState::Done);
    CHECK(w.ledger.spy_visits >= 1);
    // Paid from what was set aside (SYS-17); it may have taken another job since.
    CHECK(w.ledger.spy_pay >= w.missions[at(mid)].base_pay - 1e-6);
    CHECK(w.characters[at(id)].missions_done >= 1);
    // Paid as trade work, not combat (its cover trades can lose money, so the sum can't say).
    CHECK(w.characters[at(id)].earned_cargo != 0);
    CHECK(w.characters[at(id)].earned_combat == 0);
    // Home knows the enemy's market now.
    const Facts& home = info::planet_facts(std::as_const(w), f.a);
    bool knows_enemy = false;
    for (const PriceFact& p : home.prices) knows_enemy = knows_enemy || p.planet == w.missions[at(mid)].target;
    CHECK(knows_enemy);
}

TEST_CASE("a spy sees an army forming and its home raises the alarm (INF-13, MIL-11)") {
    World w = new_world(quiet(), 113);
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    know_war(w, f, f.a);
    // An army forming at b against a.
    w.config.army.muster_days = 60;
    const Id cmd = chars::spawn(w, f.b);
    w.characters[at(cmd)].ships = {ships::variant(w.map, w.characters[at(cmd)].culture, gun2)};
    contracts::sign(w, ContractKind::Service, w.planets[at(f.b)].governor, cmd, 1, 30 * kDay);
    w.characters[at(cmd)].activity = Activity::Serving;
    const Id army = test::armada(w, f.b, f.a);
    REQUIRE(army != kNone);
    w.armies[at(army)].action = ArmyAction::Muster;  // still gathering
    w.armies[at(army)].planet = f.b;
    const Id mid = posted_job(w, f, f.b);
    REQUIRE(mid != kNone);
    const Id id = spy_at_target(w, f, mid);
    CHECK(!spies::at_target(w, id, nullptr));
    CHECK(w.ledger.musters_seen == 1);
    // Home.
    w.characters[at(id)].planet = f.a;
    w.missions[at(mid)].outbound = false;
    missions::arrived(w, id, nullptr);
    CHECK(w.missions[at(mid)].state == MissionState::Done);
    const Facts& home = info::planet_facts(std::as_const(w), f.a);
    bool seen = false;
    for (const Sighting& sg : home.sightings) seen = seen || (sg.army == army && sg.target == f.a);
    CHECK(seen);
    CHECK(w.ledger.warnings >= 1);  // a is the target: it warns its liege, or decides itself
}

TEST_CASE("a copy-data job brings back what the enemy governor knows (MSN-11)") {
    World w = new_world(quiet(), 116);
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    know_war(w, f, f.a);
    // The enemy root has vassals: its information covers its branch.
    REQUIRE(!fealty::vassals(w, f.root_b).empty());
    const Id mid = posted_job(w, f, f.root_b);
    REQUIRE(mid != kNone);
    CHECK(w.missions[at(mid)].kind == MissionKind::CopyData);
    // Something only the enemy knows: a market far off.
    Id far = kNone;
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        if (!info::find(info::planet_facts(std::as_const(w), f.a), q) && q != f.root_b) far = q;
    }
    REQUIRE(far != kNone);
    info::observe_market(w, info::planet_facts(w, f.root_b), far);
    const Id id = spy_at_target(w, f, mid);
    CHECK(!spies::at_target(w, id, nullptr));
    CHECK(info::find(w.missions[at(mid)].packet, far) != nullptr);
}

TEST_CASE("a spy caught: the job fails, its pay goes back, it's flagged and attacked (INF-13, INF-14, SYS-17)") {
    Config c = quiet();
    World w = new_world(c, 114);
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    know_war(w, f, f.a);
    const Id mid = posted_job(w, f, f.b);
    REQUIRE(mid != kNone);
    const Id payer = w.planets[at(f.a)].governor;
    const double after_posting = w.characters[at(payer)].wealth;
    const Id guard = chars::spawn(w, f.b);
    w.characters[at(guard)].ships = {ships::variant(w.map, w.characters[at(guard)].culture, gun2)};
    contracts::sign(w, ContractKind::Service, w.planets[at(f.b)].governor, guard, 1, 30 * kDay);
    w.characters[at(guard)].activity = Activity::Serving;
    const Id id = spy_at_target(w, f, mid);
    w.config.sus.detect = 1;  // it can't hide
    CHECK(spies::at_target(w, id, nullptr));
    CHECK(w.missions[at(mid)].state == MissionState::Failed);
    CHECK(contracts::held(w, id, ContractKind::Spy) == kNone);
    CHECK(w.ledger.spies_caught == 1);
    CHECK(w.ledger.spy_jobs_failed == 1);
    CHECK(w.characters[at(payer)].wealth > after_posting);  // refunded
    CHECK(w.characters[at(id)].flagged == f.root_b);
    CHECK(w.characters[at(id)].battle != kNone);
    CHECK(opinion::get(w, w.planets[at(f.b)].governor, id) < 0);
}
