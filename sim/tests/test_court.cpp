#include <doctest.h>

#include <algorithm>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "politics/budget.hpp"
#include "politics/court.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "politics/votes.hpp"
#include "war/prizes.hpp"

using namespace lattice;

// The court round: shares of income (FAC-21), paydays (MIL-18), gifts and rumours
// (REL-13, REL-14), ambition at court (REL-15), and the steward's vote (FAC-18).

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
    c.value.protect = 0;
    c.civil.revolt = 0;
    return c;
}

Id gov(const World& w, Id p) { return w.planets[at(p)].governor; }

// A root and one of its vassals.
std::pair<Id, Id> liege_and_vassal(const World& w) {
    for (Id v = 0; v < static_cast<Id>(w.planets.size()); ++v) {
        const Id l = w.planets[at(v)].liege;
        if (l != kNone && w.planets[at(l)].liege == kNone && !w.planets[at(l)].pirate) return {l, v};
    }
    return {kNone, kNone};
}

// Makes a new character the planet's steward, as roles::steward_weekly would.
Id steward(World& w, Id planet) {
    const Id id = chars::spawn(w, planet);
    contracts::sign(w, ContractKind::Steward, gov(w, planet), id, 0, w.config.time.payment_days * kDay);
    w.planets[at(planet)].steward = id;
    w.characters[at(id)].stewards = planet;
    w.characters[at(id)].activity = Activity::Stewarding;
    return id;
}

}  // namespace

TEST_CASE("a governor takes its share of the month's net income, tribute included (FAC-21)") {
    World w = new_world(quiet(), 401);
    const Id planet = 0;
    w.planets[at(planet)].net_avg = 1000;
    Character& g = w.characters[at(gov(w, planet))];
    const double before = g.wealth, treasury = w.planets[at(planet)].treasury;
    budget::pay_governor(w, planet);
    const double share = court::governors_pay(w.config, 1000 * static_cast<double>(w.config.time.payment_days));
    CHECK(g.wealth == doctest::Approx(before + share));
    CHECK(w.planets[at(planet)].treasury <= treasury - share + 1e-6);
    CHECK(w.ledger.governor_pay == doctest::Approx(share));
    CHECK(court::own_income(w, gov(w, planet)) == doctest::Approx(share));
}

TEST_CASE("a richer planet pays its governor more, but not in proportion, and a poor one no more than it can bear (FAC-21)") {
    const Config c = quiet();
    const double usual = court::governors_pay(c, c.share.usual);
    CHECK(usual == doctest::Approx(c.share.governor * c.share.usual));
    CHECK(court::governors_pay(c, 4 * c.share.usual) == doctest::Approx(2 * usual));
    CHECK(court::governors_pay(c, c.share.usual / 4) == doctest::Approx(usual / 2));
    const double poor = c.share.usual / 100;
    CHECK(court::governors_pay(c, poor) + court::stewards_pay(c, poor) == doctest::Approx(c.share.most * poor));
    CHECK(court::governors_pay(c, 0) == 0);
    CHECK(court::governors_pay(c, -5) == 0);
}

TEST_CASE("a short payday pays everyone the same share; each grudge follows the shortfall (MIL-18)") {
    World w = new_world(quiet(), 402);
    const auto [root, vassal] = liege_and_vassal(w);
    REQUIRE(root != kNone);
    Planet& p = w.planets[at(root)];
    const Id a = chars::spawn(w, root), b = chars::spawn(w, root);
    p.bounties = {{std::min(a, b), 100}, {std::max(a, b), 300}};
    p.faction_treasury = 200;
    const double own = p.treasury;
    const double wa = w.characters[at(a)].wealth;
    prizes::pay(w, root, nullptr);
    CHECK(w.characters[at(a)].wealth - wa == doctest::Approx((a < b ? 100 : 300) * 0.5));
    CHECK(p.faction_treasury == doctest::Approx(0));
    CHECK(p.treasury == own);  // never the capital's own (FAC-23)
    CHECK(prizes::owed(w, root) == doctest::Approx(200));
    // Half unpaid: half the grudge.
    CHECK(opinion::get(w, a, p.governor) - opinion::rest(w, a, p.governor) ==
          doctest::Approx(0.5 * w.config.deed.amount[static_cast<std::size_t>(DeedKind::BountyUnpaid)]));
}

TEST_CASE("a gift travels, then gives its worth and a good deed (REL-13)") {
    World w = new_world(quiet(), 403);
    const auto [root, vassal] = liege_and_vassal(w);
    REQUIRE(root != kNone);
    w.planets[at(root)].net_avg = 100;
    const Id s = steward(w, vassal);
    w.characters[at(s)].wealth = 1e6;
    const Id patron = gov(w, root);
    const double worth = w.config.court.gift_months * court::own_income(w, patron);
    REQUIRE(worth > 0);
    const double before = w.characters[at(patron)].wealth;
    CHECK(court::send_gift(w, s, vassal, patron, root, nullptr));
    CHECK(w.ledger.gifts == 1);
    CHECK(w.characters[at(s)].wealth < 1e6 - worth + 1e-6);  // the gift and the courier run
    CHECK(w.ledger.in_transit == doctest::Approx(worth));  // on its way, nobody's
    court::gift_arrives(w, s, patron, worth, nullptr);     // as the event does
    CHECK(w.characters[at(patron)].wealth == doctest::Approx(before + worth));
    CHECK(opinion::get(w, patron, s) > opinion::rest(w, patron, s));
    CHECK(w.ledger.in_transit == doctest::Approx(0).epsilon(1e-6));
    // A gift has to matter: it can't be sent from a nest egg alone.
    w.characters[at(s)].wealth = 0;
    CHECK(!court::send_gift(w, s, vassal, patron, root, nullptr));
}

TEST_CASE("a rumour turns the receiver against the rival, or traced, the receiver and the rival against the sender (REL-14)") {
    World w = new_world(quiet(), 404);
    const Id sender = chars::spawn(w, 0), receiver = chars::spawn(w, 0), rival = chars::spawn(w, 0);
    w.config.court.trace = 0;
    court::rumour_arrives(w, sender, receiver, rival, nullptr);
    CHECK(opinion::get(w, receiver, rival) < 0);
    CHECK(opinion::get(w, receiver, sender) == 0);
    w.config.court.trace = 1;
    court::rumour_arrives(w, sender, receiver, rival, nullptr);
    CHECK(w.ledger.rumours_traced == 1);
    const double slander = w.config.deed.amount[static_cast<std::size_t>(DeedKind::Slander)];
    CHECK(opinion::get(w, receiver, sender) == doctest::Approx(slander));
    CHECK(opinion::get(w, rival, sender) == doctest::Approx(slander));
}

TEST_CASE("a steward smears the rival its patron likes better, or else courts the patron (REL-15)") {
    World w = new_world(quiet(), 405);
    const auto [root, vassal] = liege_and_vassal(w);
    REQUIRE(root != kNone);
    w.planets[at(root)].net_avg = 100;
    const Id s = steward(w, vassal);
    const Id rival = steward(w, root);  // the patron's own steward
    const Id patron = gov(w, root);
    CHECK(court::patrons(w, vassal) == std::vector<Id>{patron});
    const std::vector<Id> rs = court::rivals(w, root, s);
    CHECK(std::find(rs.begin(), rs.end(), rival) != rs.end());
    CHECK(std::find(rs.begin(), rs.end(), s) == rs.end());
    opinion::seed(w, patron, rival, 50);
    w.characters[at(s)].wealth = 1e6;
    // Bold: it lies.
    w.characters[at(s)].risk = 1;
    court::steward_monthly(w, vassal, nullptr);
    CHECK(w.ledger.rumours == 1);
    CHECK(w.ledger.gifts == 0);
    // Cautious: it gives.
    w.characters[at(s)].risk = 0;
    court::steward_monthly(w, vassal, nullptr);
    CHECK(w.ledger.rumours == 1);
    CHECK(w.ledger.gifts == 1);
    // Nothing spare above its nest egg: nothing at all.
    w.characters[at(s)].wealth = 0;
    court::steward_monthly(w, vassal, nullptr);
    CHECK(w.ledger.gifts == 1);
}

TEST_CASE("stewards vote on a conquest by their own opinions (FAC-18)") {
    Config c = quiet();
    c.vote.overrule_cost = 1e9;
    c.vote.steward_share = 1;  // the stewards decide alone
    c.hire.bonus_months = 0;
    World w = new_world(c, 68);
    // A faction of three or more and its nearest outside planet.
    Id root = kNone, home = kNone, prize = kNone;
    for (Id r = 0; r < static_cast<Id>(w.planets.size()) && root == kNone; ++r) {
        if (w.planets[at(r)].liege != kNone || w.planets[at(r)].pirate || fealty::faction_planets(w, r).size() < 3) continue;
        if (fealty::vassals(w, r).empty()) continue;
        root = r;
        home = fealty::vassals(w, r)[0];
    }
    REQUIRE(root != kNone);
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        if (fealty::root_of(w, q) == root || w.planets[at(q)].pirate) continue;
        if (prize == kNone || w.derived.travel(home, q) < w.derived.travel(home, prize)) prize = q;
    }
    std::vector<Id> stewards;
    for (Id v : fealty::faction_planets(w, root)) stewards.push_back(steward(w, v));
    // Every steward can't stand home's governor: home's own steward included, so it gets
    // no self bonus from it.
    for (Id s : stewards) opinion::seed(w, s, gov(w, home), -100);
    CHECK(votes::conquest(w, home, w.planets[at(home)].governor, {}, prize, 1, nullptr).planet == root);
    for (Id s : stewards) opinion::seed(w, s, gov(w, home), 0);
    CHECK(votes::conquest(w, home, w.planets[at(home)].governor, {}, prize, 1, nullptr).planet == home);
}
