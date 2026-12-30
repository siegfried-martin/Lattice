#include <doctest.h>

#include <algorithm>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/ships.hpp"
#include "politics/ambition.hpp"
#include "politics/budget.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "politics/votes.hpp"
#include "war/diplomacy.hpp"
#include "helpers.hpp"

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
    c.value.gate_months = 0;
    c.value.blockade_months = 0;
    c.value.retake_months = 0;
    c.civil.revolt = 0;
    c.hire.bonus_months = 0;
    c.hire.lure_margin = 0;
    c.value.protect = 0;  // distance aside: the votes turn on opinion
    return c;
}

Id gov(const World& w, Id p) { return w.planets[at(p)].governor; }

// A faction of three or more planets, one of its root's vassals, and the nearest planet
// outside it: the conquest.
struct Case {
    Id root = kNone, home = kNone, prize = kNone;
};
Case find_case(const World& w) {
    for (Id r = 0; r < static_cast<Id>(w.planets.size()); ++r) {
        if (w.planets[at(r)].liege != kNone || w.planets[at(r)].pirate) continue;
        const std::vector<Id> mine = fealty::faction_planets(w, r);
        const std::vector<Id> vassals = fealty::vassals(w, r);
        if (mine.size() < 3 || vassals.empty()) continue;
        Case k{r, vassals[0], kNone};
        for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
            if (fealty::root_of(w, q) == r || w.planets[at(q)].pirate) continue;
            if (k.prize == kNone || w.derived.travel(k.home, q) < w.derived.travel(k.home, k.prize)) k.prize = q;
        }
        return k;
    }
    return {};
}

// Every lord of the faction thinks `value` of the governor of `about`; 0 of everyone else
// in it.
void feel(World& w, Id root, Id about, double value) {
    const std::vector<Id> mine = fealty::faction_planets(w, root);
    for (Id v : mine) {
        for (Id o : mine) opinion::seed(w, gov(w, v), gov(w, o), o == about ? value : 0);
    }
}

// A lord with money of its own piled up, so it's restless at peace (FAC-19, MIL-28).
void enrich(World& w, Id planet) {
    Character& ch = w.characters[at(gov(w, planet))];
    if (ch.ships.empty()) ch.ships = {ships::variant(w.map, ch.culture, gun1)};
    ch.wealth = 1e12;
}

// A faction with all the money it could want for a war (DIP-4, FAC-23): its leader's risk
// tolerance and everyone else's say who wants one.
void flush(World& w, Id root, double leader, double others) {
    w.planets[at(root)].faction_treasury = 1e12;
    for (Id p : fealty::faction_planets(w, root)) {
        const Planet& q = w.planets[at(p)];
        if (q.governor != kNone) w.characters[at(q.governor)].risk = p == root ? leader : others;
        if (q.steward != kNone) w.characters[at(q.steward)].risk = others;
        if (p != root) enrich(w, p);
    }
}

// Two neighbouring roots of three or more planets each, everyone's money gone.
std::pair<Id, Id> rivals(World& w) {
    for (Planet& p : w.planets) p.treasury = p.faction_treasury = 0;
    for (Character& ch : w.characters) ch.wealth = 0;
    for (Id a = 0; a < static_cast<Id>(w.planets.size()); ++a) {
        if (w.planets[at(a)].liege != kNone || w.planets[at(a)].pirate || fealty::faction_planets(w, a).size() < 3) continue;
        for (Id b = 0; b < static_cast<Id>(w.planets.size()); ++b) {
            if (b == a || w.planets[at(b)].liege != kNone || w.planets[at(b)].pirate) continue;
            if (diplomacy::neighbours(w, a, b)) return {a, b};
        }
    }
    return {kNone, kNone};
}

Config voting() {
    Config c = quiet();
    c.gen.warmup_days = 0;
    c.dip.declare_threshold = 1.5;
    c.dip.w_idle = c.dip.w_targets = c.dip.w_strength = c.dip.w_peace = 0;  // money alone moves the vote
    c.dip.vote_means = false;  // the overrule, not what there is to gain (DIP-4)
    return c;
}

}  // namespace

TEST_CASE("the faction votes on who receives a conquest; the capturer that loses resents it (FAC-18)") {
    Config c = quiet();
    c.vote.overrule_cost = 1e9;  // no overrule here
    World w = new_world(c, 68);
    const Case k = find_case(w);
    REQUIRE(k.prize != kNone);
    feel(w, k.root, k.home, 0);
    // All else equal, the bonus for taking it wins.
    CHECK(votes::conquest(w, k.home, gov(w, k.home), {}, k.prize, 1, nullptr).planet == k.home);
    CHECK(w.ledger.votes_lost == 0);
    // A lord its faction can't stand doesn't get it.
    feel(w, k.root, k.home, -100);
    const double before = opinion::get(w, gov(w, k.home), gov(w, k.root));
    CHECK(votes::conquest(w, k.home, gov(w, k.home), {}, k.prize, 1, nullptr).planet == k.root);
    CHECK(w.ledger.conquest_votes == 2);
    CHECK(w.ledger.votes_lost == 1);
    CHECK(opinion::get(w, gov(w, k.home), gov(w, k.root)) < before);
}

TEST_CASE("a lord who came along, or whose commanders did, has a claim by the strength they brought (FAC-18)") {
    Config c = quiet();
    c.vote.overrule_cost = 1e9;
    c.vote.w_danger = 0;
    c.vote.self_bonus = 0;
    World w = new_world(c, 68);
    const Case k = find_case(w);
    REQUIRE(k.prize != kNone);
    Id third = kNone;
    for (Id p : fealty::faction_planets(w, k.root)) {
        if (p != k.root && p != k.home) third = p;
    }
    REQUIRE(third != kNone);
    const auto goes_to = [&](double share) { return votes::conquest(w, k.home, gov(w, k.home), {votes::Part{third, share}}, k.prize, 1, nullptr).planet; };
    feel(w, k.root, k.home, 0);
    CHECK(goes_to(0.9) == k.home);  // its leader has the whole of the bonus
    feel(w, k.root, k.home, -100);
    CHECK(goes_to(0.9) == third);  // but if they can't stand the leader, whoever did most of it is next
    feel(w, k.root, third, -30);
    for (Id p : fealty::faction_planets(w, k.root)) opinion::seed(w, gov(w, p), gov(w, k.home), -100);
    CHECK(goes_to(0.9) == third);
    CHECK(goes_to(0.1) == k.root);
}

TEST_CASE("a lord the planet would make dangerous is held back by the same vote (FAC-18, FAC-20)") {
    Config c = quiet();
    c.vote.overrule_cost = 1e9;
    World w = new_world(c, 74);
    const Case k = find_case(w);
    REQUIRE(k.prize != kNone);
    feel(w, k.root, k.home, 0);
    // A branch with most of the faction's power, whose lord thinks little of its leader.
    for (int i = 0; i < 12; ++i) {
        const Id id = chars::spawn(w, k.home);
        Character& ch = w.characters[at(id)];
        ch.ships.assign(8, ships::variant(w.map, ch.culture, gun3));
        contracts::sign(w, ContractKind::Service, gov(w, k.home), id, budget::stipend(w, ch), 30 * kDay);
        ch.activity = Activity::Serving;
    }
    opinion::seed(w, gov(w, k.home), gov(w, k.root), -50);
    REQUIRE(ambition::share(w, k.home) > 0.5);
    CHECK(ambition::of(w, k.home) > 1);
    CHECK(ambition::of(w, k.root) == 0);  // a root has no one to rebel against
    CHECK(votes::conquest(w, k.home, gov(w, k.home), {}, k.prize, 1, nullptr).planet == k.root);
    w.config.vote.w_danger = 0;
    CHECK(votes::conquest(w, k.home, gov(w, k.home), {}, k.prize, 1, nullptr).planet == k.home);
}

TEST_CASE("the leader overrules a conquest vote when its choice is worth the loyalty it costs (FAC-19)") {
    Config c = quiet();
    c.vote.overrule_cost = 1e9;
    c.vote.w_danger = 0;  // whatever fleets its lords have
    World w = new_world(c, 68);
    const Case k = find_case(w);
    REQUIRE(k.prize != kNone);
    feel(w, k.root, k.home, 0);
    opinion::seed(w, gov(w, k.root), gov(w, k.home), -40);  // the leader alone doubts the capturer
    w.characters[at(gov(w, k.root))].risk = 1;
    CHECK(votes::conquest(w, k.home, gov(w, k.home), {}, k.prize, 1, nullptr).planet == k.home);
    CHECK(w.ledger.conquest_overrules == 0);
    w.config.vote.overrule_cost = 0;
    const double before = opinion::get(w, gov(w, k.home), gov(w, k.root));
    CHECK(votes::conquest(w, k.home, gov(w, k.home), {}, k.prize, 1, nullptr).planet == k.root);
    CHECK(w.ledger.conquest_overrules == 1);
    // Overruled and out of a planet: more than losing the vote alone.
    CHECK(opinion::get(w, gov(w, k.home), gov(w, k.root)) < before + c.deed.amount[static_cast<std::size_t>(DeedKind::VoteLost)]);
}

TEST_CASE("the leader can veto a war its lords voted for; they resent each week of peace (FAC-19)") {
    Config c = voting();
    c.dip.w_treasury = 0.9;  // full to the cap votes 1.35 at risk 0, 4.05 at 1, against a threshold of 1.5
    c.vote.overrule_cost = 1e-6;
    World w = new_world(c, 65);
    const auto [a, b] = rivals(w);
    REQUIRE(a != kNone);
    flush(w, a, 0, 1);  // every lord but the leader wants war
    advance(w, 8 * kDay);
    CHECK(!diplomacy::at_war(w, a, b));
    CHECK(w.ledger.war_vetoes >= 1);
    const Id lord = fealty::vassals(w, a)[0];
    CHECK(opinion::get(w, gov(w, lord), gov(w, a)) < 0);
    const auto grudges = w.ledger.peace_grudges;
    CHECK(grudges > 0);
    advance(w, 21 * kDay);
    CHECK(!diplomacy::at_war(w, a, b));  // the veto stands
    CHECK(w.ledger.peace_grudges > grudges);

    // Without the overrule, the vote declares.
    Config open = c;
    open.vote.enabled = false;
    World x = new_world(open, 65);
    rivals(x);
    flush(x, a, 0, 1);
    advance(x, 8 * kDay);
    CHECK(diplomacy::at_war(x, a, b));
}

TEST_CASE("the leader can declare a war its lords voted against (FAC-19)") {
    Config c = voting();
    c.dip.w_treasury = 1.6 / (3 * 1.5);  // full to the cap votes 1.6 at risk 1, against a threshold of 1.5
    c.vote.overrule_cost = 1e-6;
    World w = new_world(c, 69);
    const auto [a, b] = rivals(w);
    REQUIRE(a != kNone);
    flush(w, a, 1, 0);
    advance(w, 8 * kDay);
    CHECK(w.ledger.wars_forced >= 1);
    CHECK(!diplomacy::enemies(w, a).empty());
    // Every lord it overruled holds that against it.
    int overruled = 0;
    for (Id p : fealty::faction_planets(w, a)) {
        if (p == a || gov(w, p) == kNone) continue;
        for (const Opinion& o : w.characters[at(gov(w, p))].opinions) {
            if (o.of != gov(w, a)) continue;
            for (const Deed& d : o.recent) {
                if (d.kind != DeedKind::Overruled) continue;
                ++overruled;
                CHECK(d.amount < 0);
            }
        }
    }
    CHECK(overruled > 0);

    Config open = c;
    open.vote.enabled = false;
    World x = new_world(open, 69);
    rivals(x);
    flush(x, a, 1, 0);
    advance(x, 8 * kDay);
    CHECK(diplomacy::enemies(x, a).empty());
}

TEST_CASE("a strong lord that thinks little of its leader rebels with its branch, at war at once (FAC-20)") {
    Config c = quiet();
    c.gen.warmup_days = 0;
    c.ambition.rebel_scale = 1e9;  // any ambition at all is certain
    World w = new_world(c, 68);
    const Case k = find_case(w);
    REQUIRE(k.home != kNone);
    const std::vector<Id> branch = fealty::below(w, k.home);
    for (Id p : fealty::faction_planets(w, k.root)) test::set_defence(w, p, 10);
    opinion::seed(w, gov(w, k.home), gov(w, k.root), -50);

    // Too weak to think of it.
    w.config.ambition.share_floor = 0.49;
    test::set_defence(w, k.root, 1e6);
    ambition::check_rebellion(w, k.home, nullptr);
    CHECK(w.planets[at(k.home)].liege == k.root);

    // Strong, but the rule is off; then in the warm-up; then neither.
    test::set_defence(w, k.home, 1e7);
    w.config.ambition.rebel_scale = 0;
    ambition::check_rebellion(w, k.home, nullptr);
    CHECK(w.planets[at(k.home)].liege == k.root);
    w.config.ambition.rebel_scale = 1e9;
    w.config.gen.warmup_days = 10;
    ambition::check_rebellion(w, k.home, nullptr);
    CHECK(w.planets[at(k.home)].liege == k.root);
    w.config.gen.warmup_days = 0;
    ambition::check_rebellion(w, k.home, nullptr);
    CHECK(w.planets[at(k.home)].liege == kNone);
    CHECK_FALSE(w.planets[at(k.home)].pirate);  // alone or not, it doesn't turn pirate
    for (Id p : branch) CHECK(fealty::root_of(w, p) == k.home);
    CHECK(diplomacy::state(w, k.root, k.home) == DipState::War);
    CHECK(w.ledger.ambition_rebellions == 1);
    CHECK(w.ledger.secessions == 1);

    // A leader has no one to rebel against.
    ambition::check_rebellion(w, k.home, nullptr);
    CHECK(w.ledger.ambition_rebellions == 1);
}
