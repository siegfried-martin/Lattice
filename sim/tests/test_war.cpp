#include <doctest.h>

#include <algorithm>
#include <cmath>

#include "chars/characters.hpp"
#include "chars/missions.hpp"
#include "chars/contracts.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "economy/economy.hpp"
#include "economy/projects.hpp"
#include "helpers.hpp"
#include "info/facts.hpp"
#include "lattice/market.hpp"
#include "lattice/save.hpp"
#include "politics/budget.hpp"
#include "politics/fealty.hpp"
#include "politics/governor.hpp"
#include "politics/opinion.hpp"
#include "trade/escorts.hpp"
#include "trade/merchants.hpp"
#include "trade/osmosis.hpp"
#include "war/armadas.hpp"
#include "war/armies.hpp"
#include "war/combat.hpp"
#include "politics/roles.hpp"
#include "war/defences.hpp"
#include "war/diplomacy.hpp"
#include "war/encounters.hpp"
#include "war/gates.hpp"
#include "war/risk.hpp"
#include "war/threats.hpp"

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
    c.dip.declare_threshold = 1e9;  // no wars but the ones a test declares
    c.value.invade_months = 0;      // and no invasions but the ones it raises
    c.value.gate_months = 0;
    c.value.blockade_months = 0;    // nor gate attacks
    c.value.retake_months = 0;
    c.civil.revolt = 0;              // nor rebellions
    c.fealty.petition_p = 0;              // nor planets changing sides
    c.fealty.defect_weeks = 100000;
    c.hire.bonus_months = 0;        // nor signing bonuses (MIL-23)
    c.hire.lure_margin = 0;         // nor commanders lured away (MIL-24)
    return c;
}

// A sworn commander for a planet's governor, with n gunboats of a tier, at the planet.
Id commander(World& w, Id planet, int n, int tier = 1) {
    const Id id = chars::spawn(w, planet);
    Character& c = w.characters[at(id)];
    c.ships.assign(static_cast<std::size_t>(n), ships::variant(w.map, c.culture, gun(tier)));
    c.wealth = 1e6;
    contracts::sign(w, ContractKind::Service, w.planets[at(planet)].governor, id, budget::stipend(w, c), 30 * kDay);
    c.activity = Activity::Serving;
    return id;
}

// Two roots near each other, and the nearest pair of their planets.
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

void strip_defences(World& w, Id planet) {
    Planet& p = w.planets[at(planet)];
    p.levels = {};
    p.stations = 0;
    p.defence = 0;
    const Id gov = p.governor;
    for (Id k : std::vector<Id>(w.characters[at(gov)].contracts)) {
        if (w.contracts[at(k)].employer == gov && w.contracts[at(k)].kind == ContractKind::Service) contracts::end(w, k);
    }
}

}  // namespace

TEST_CASE("war, ceasefire and peace between roots (DIP-1, DIP-2)") {
    World w = new_world(quiet(), 61);
    const Front f = front(w);
    REQUIRE(f.root_a != kNone);
    CHECK(diplomacy::neighbours(w, f.root_a, f.root_b));
    CHECK(diplomacy::state(w, f.root_a, f.root_b) == DipState::Peace);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    CHECK(diplomacy::at_war(w, f.root_b, f.root_a));
    CHECK(diplomacy::planets_at_war(w, f.a, f.b));
    CHECK(diplomacy::enemies(w, f.root_a) == std::vector<Id>{f.root_b});

    diplomacy::make_ceasefire(w, f.root_a, f.root_b, 1000, nullptr);
    CHECK(diplomacy::state(w, f.root_a, f.root_b) == DipState::Ceasefire);
    w.planets[at(f.root_a)].faction_treasury = 1500;
    const double payee = w.planets[at(f.root_b)].faction_treasury;
    diplomacy::pay_ceasefire(w, f.root_a, nullptr);
    CHECK(w.planets[at(f.root_b)].faction_treasury == doctest::Approx(payee + 1000));
    // Only what the payer holds: no debt (tuning pass, part 2).
    diplomacy::pay_ceasefire(w, f.root_a, nullptr);
    CHECK(w.planets[at(f.root_a)].faction_treasury == doctest::Approx(0));
    CHECK(w.planets[at(f.root_b)].faction_treasury == doctest::Approx(payee + 1500));
    CHECK(w.ledger.ceasefire_unpaid == doctest::Approx(500));
    advance(w, (w.config.dip.ceasefire_days + 8) * kDay);
    CHECK(diplomacy::state(w, f.root_a, f.root_b) == DipState::Peace);
}

namespace {

// Days from now until the war between two roots ends, up to a limit.
int days_to_peace(World& w, Id a, Id b, int limit) {
    for (int day = 0; day < limit; ++day) {
        if (!diplomacy::at_war(w, a, b)) return day;
        advance(w, kDay);
    }
    return limit;
}

}  // namespace

TEST_CASE("no talks before dip.min_war_days; a rout makes the loser pay for peace (DIP-3)") {
    Config c = quiet();
    c.raid.enabled = false;
    c.dip.price_drift = 0;
    c.dip.price_planets = 2;
    World w = new_world(c, 66);
    const Front f = front(w);
    REQUIRE(f.root_a != kNone);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    const double start = static_cast<double>(fealty::faction_planets(w, f.root_a).size());
    diplomacy::record_loss(w, f.root_a, f.root_b, start, 0);  // a rout
    advance(w, 14 * kDay);
    CHECK(diplomacy::at_war(w, f.root_a, f.root_b));
    advance(w, static_cast<Time>(static_cast<double>(c.dip.min_war_days) + 2.5 * c.dip.talk_days) * kDay);
    REQUIRE(diplomacy::state(w, f.root_a, f.root_b) == DipState::Ceasefire);
    const Relation& r = w.relations[0].a == std::min(f.root_a, f.root_b) ? w.relations[0] : w.relations[1];
    CHECK(r.payer == f.root_a);  // the declarer, beaten, pays
}

TEST_CASE("neither side talks peace while an armada of theirs is out against the other (DIP-3)") {
    Config c = quiet();
    c.raid.enabled = false;
    c.dip.price_planets = 2;
    World w = new_world(c, 66);
    const Front f = front(w);
    REQUIRE(f.root_a != kNone);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    diplomacy::record_loss(w, f.root_a, f.root_b, static_cast<double>(fealty::faction_planets(w, f.root_a).size()), 0);  // a rout
    w.now += (c.dip.min_war_days + static_cast<Time>(c.dip.talk_days)) * kDay;  // time to talk
    w.armies.push_back({.commissioner = w.planets[at(f.root_b)].governor, .home = f.root_b, .target = f.root_a, .formed = w.now, .planet = f.root_b});
    diplomacy::daily(w, nullptr);
    CHECK(diplomacy::at_war(w, f.root_a, f.root_b));
    // One that is on its way home, or that came to help, holds nothing up.
    w.armies.back().action = ArmyAction::Retreat;
    diplomacy::daily(w, nullptr);
    CHECK(diplomacy::state(w, f.root_a, f.root_b) == DipState::Ceasefire);
}

TEST_CASE("with no fighting, each month at war closes the gap between the prices (DIP-3)") {
    Config c = quiet();
    c.raid.enabled = false;
    c.dip.price_strength = 0;
    c.dip.price_drift = 0.03;
    c.dip.price_empty = 0;  // nor how full their chests are
    World w = new_world(c, 66);
    const Front f = front(w);
    REQUIRE(f.root_a != kNone);
    // The declarer wants price_demand; each side gives price_drift a month.
    const double months = c.dip.price_demand / (2 * c.dip.price_drift);
    REQUIRE(months * 30 > static_cast<double>(c.dip.min_war_days) * 2);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    const int days = days_to_peace(w, f.root_a, f.root_b, 2000);
    CHECK(days > months * 30 * 0.7);
    CHECK(days < months * 30 * 1.3 + 2 * c.dip.talk_days);
}

TEST_CASE("a declarer that voted for the war more strongly holds out longer (DIP-3)") {
    Config c = quiet();
    c.raid.enabled = false;
    c.dip.price_strength = 0;
    c.dip.price_drift = 0.02;
    c.dip.price_empty = 0;  // nor how full their chests are
    auto run = [&](double support) {
        World w = new_world(c, 66);
        const Front f = front(w);
        diplomacy::declare_war(w, f.root_a, f.root_b, nullptr, support);
        return days_to_peace(w, f.root_a, f.root_b, 3000);
    };
    const double t = c.dip.declare_threshold;
    const int weak = run(t), strong = run(t * std::exp(4.0));
    CHECK(strong > weak + 30);
}

TEST_CASE("losses weigh more than gains, so even fighting brings both prices up (DIP-3)") {
    Config c = quiet();
    World w = new_world(c, 66);
    const Front f = front(w);
    REQUIRE(f.root_a != kNone);
    commander(w, f.root_a, 3);
    commander(w, f.root_b, 2);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    const Relation& r = *std::find_if(w.relations.begin(), w.relations.end(), [&](const Relation& q) {
        return (q.a == f.root_a && q.b == f.root_b) || (q.a == f.root_b && q.b == f.root_a);
    });
    const double a0 = diplomacy::peace_price(w, r, 0), b0 = diplomacy::peace_price(w, r, 1);
    // Each loses the same share of its power.
    diplomacy::record_loss(w, r.a, r.b, 0, 0.3 * r.power_at_start[0]);
    diplomacy::record_loss(w, r.b, r.a, 0, 0.3 * r.power_at_start[1]);
    const double gain = (1 - c.dip.gain_weight) * c.dip.price_power * 0.3;
    CHECK(diplomacy::peace_price(w, r, 0) == doctest::Approx(a0 + gain));
    CHECK(diplomacy::peace_price(w, r, 1) == doctest::Approx(b0 + gain));
}

TEST_CASE("a second war takes strength from the first, so peace there is worth more (DIP-3)") {
    Config c = quiet();
    World w = new_world(c, 66);
    const Front f = front(w);
    REQUIRE(f.root_a != kNone);
    commander(w, f.root_a, 3);
    commander(w, f.root_b, 3);
    diplomacy::declare_war(w, f.root_b, f.root_a, nullptr);
    const Relation& r = *std::find_if(w.relations.begin(), w.relations.end(), [&](const Relation& q) {
        return (q.a == f.root_a && q.b == f.root_b) || (q.a == f.root_b && q.b == f.root_a);
    });
    const std::size_t side = r.a == f.root_a ? 0 : 1;
    const Relation copy = r;  // a new war's relation may move the old one
    const double before = diplomacy::peace_price(w, copy, side);
    Id third = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && third == kNone; ++p) {
        if (w.planets[at(p)].liege == kNone && !w.planets[at(p)].pirate && p != f.root_a && p != f.root_b) third = p;
    }
    REQUIRE(third != kNone);
    commander(w, third, 3);
    diplomacy::declare_war(w, third, f.root_a, nullptr);
    CHECK(diplomacy::peace_price(w, copy, side) > before);  // a, now in two wars, will pay more
}

TEST_CASE("a full faction treasury votes for war, an empty one against (DIP-4, FAC-23)") {
    Config c = quiet();
    c.dip.declare_threshold = 1.5;
    c.gen.warmup_days = 0;
    c.dip.w_treasury = 100;
    c.dip.vote_means = false;  // whatever there is to gain
    c.dip.w_targets = 0.05;
    World w = new_world(c, 68);
    const Front f = front(w);
    REQUIRE(f.root_a != kNone);
    for (Planet& p : w.planets) p.faction_treasury = 0;
    // Its lords' own money doesn't count.
    for (Id p : fealty::faction_planets(w, f.root_a)) w.characters[at(w.planets[at(p)].governor)].wealth = 1e12;
    const double empty = diplomacy::planet_vote(w, f.root_a, f.root_b);
    CHECK(empty < 0);
    advance(w, 8 * kDay);
    CHECK(!diplomacy::at_war(w, f.root_a, f.root_b));
    w.planets[at(f.root_a)].faction_treasury = 1e12;
    CHECK(diplomacy::planet_vote(w, f.root_a, f.root_b) > 0);
    advance(w, 8 * kDay);
    CHECK(diplomacy::at_war(w, f.root_a, f.root_b));
}

TEST_CASE("a faction far ahead of the rest draws their votes to it and away from each other (DIP-8)") {
    Config c = quiet();
    c.dip.vote_means = false;  // whatever there is to gain
    World w = new_world(c, 68);
    const Front f = front(w);
    REQUIRE(f.root_a != kNone);
    const auto vote = [&](Id voter, Id target, double pull) {
        w.config.dip.w_giant = pull;
        return diplomacy::planet_vote(w, voter, target);
    };
    w.config.dip.giant_ratio = 1000;  // no one's that far ahead
    CHECK(vote(f.root_a, f.root_b, 5) == doctest::Approx(vote(f.root_a, f.root_b, 0)));
    w.config.dip.giant_ratio = 1.5;
    const auto grow = [&](Id root) {
        Planet& p = w.planets[at(root)];
        p.levels[static_cast<std::size_t>(Project::Stations)] = 100000;
        p.stations = 100000;
    };
    const Planet before = w.planets[at(f.root_b)];
    grow(f.root_b);
    CHECK(vote(f.root_a, f.root_b, 5) > vote(f.root_a, f.root_b, 0));
    CHECK(vote(f.root_b, f.root_a, 5) == doctest::Approx(vote(f.root_b, f.root_a, 0)));  // it fears no one
    w.planets[at(f.root_b)] = before;
    Id third = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].liege == kNone && !w.planets[at(p)].pirate && p != f.root_a && p != f.root_b) third = p;
    }
    REQUIRE(third != kNone);
    grow(third);
    CHECK(vote(f.root_a, f.root_b, 5) < vote(f.root_a, f.root_b, 0));
}

TEST_CASE("a war vote weighs strength per planet, so a big faction's is spread thin (DIP-4, per-planet round)") {
    Config c = quiet();
    c.dip.vote_means = false;  // strength counts in full, whatever there is to gain
    c.dip.w_giant = 0;
    World w = new_world(c, 68);
    const Front f = front(w);
    REQUIRE(f.root_a != kNone);
    const auto vote = [&](Id voter, Id target, bool per_planet, double weight) {
        w.config.dip.strength_per_planet = per_planet;
        w.config.dip.w_strength = weight;
        return diplomacy::planet_vote(w, voter, target);
    };
    // What strength alone adds, per unit of weight: the ratio less 1, scaled by the voter's risk.
    const auto ratio = [&](Id a, Id b, bool per_planet) {
        const double risk = w.characters[at(w.planets[at(a)].governor)].risk;
        return (vote(a, b, per_planet, 1) - vote(a, b, per_planet, 0)) / (0.5 + risk) + 1;
    };
    const double na = static_cast<double>(fealty::faction_planets(w, f.root_a).size());
    const double nb = static_cast<double>(fealty::faction_planets(w, f.root_b).size());
    const double whole = diplomacy::faction_power(w, f.root_a) / diplomacy::faction_power(w, f.root_b);
    CHECK(ratio(f.root_a, f.root_b, false) == doctest::Approx(whole));
    CHECK(ratio(f.root_a, f.root_b, true) == doctest::Approx(whole * nb / na));
    CHECK(ratio(f.root_b, f.root_a, true) == doctest::Approx(na / nb / whole));
}

TEST_CASE("a lord wants a war it could take something in, or raid in; strength and money alone are no reason (DIP-4, hold round)") {
    Config c = quiet();
    c.dip.w_giant = 0;  // a reason of its own (DIP-8)
    World w = new_world(c, 68);
    const Front f = front(w);
    REQUIRE(f.root_a != kNone);
    const Id gov = w.planets[at(f.a)].governor;
    const auto vote = [&] { return diplomacy::planet_vote(w, f.a, f.root_b); };
    w.planets[at(f.root_a)].faction_treasury = 0;
    // A lord with a strong fleet, and a steward to leave in charge, beside a planet worth taking.
    w.characters[at(gov)].ships.assign(8, ships::variant(w.map, w.characters[at(gov)].culture, gun3));
    const Id steward = chars::spawn(w, f.a);
    w.planets[at(f.a)].steward = steward;
    w.characters[at(steward)].stewards = f.a;
    REQUIRE(roles::can_sail(w, f.a));
    strip_defences(w, f.b);
    w.characters[at(w.planets[at(f.b)].governor)].ships.clear();
    w.config.value.invade_months = 12;
    w.planets[at(f.b)].income_avg = 1e5;
    w.characters[at(gov)].wealth = 1e9;
    const double rich = vote();
    CHECK(armadas::winnable(w, f.a, {f.root_b})[0] > 0);
    // With nothing saved it can't raise an armada, so there's nothing in it for it.
    w.characters[at(gov)].wealth = 0;
    const double poor = vote();
    CHECK(rich > poor);
    CHECK(armadas::winnable(w, f.a, {f.root_b})[0] == 0);
    // However full the faction's treasury.
    w.planets[at(f.root_a)].faction_treasury = 1e12;
    CHECK(vote() <= 0);
    CHECK(vote() < rich);
    w.characters[at(gov)].wealth = 1e9;
    CHECK(vote() > rich);  // which makes it keener on what it could take
    // Nor against walls it can't take.
    test::set_defence(w, f.b, 1e6);
    for (Id p : fealty::faction_planets(w, f.root_b)) test::set_defence(w, p, 1e6);
    CHECK(vote() <= 0);
    // With commanders to spare, it can still raid.
    commander(w, f.a, 1, 1);
    commander(w, f.a, 1, 1);
    const double raids = vote();
    w.config.raid.enabled = false;
    CHECK(raids > vote());
}

TEST_CASE("no war is voted during the warm-up (GEN-10)") {
    Config c = quiet();
    c.dip.declare_threshold = -1e9;  // everyone wants war
    World w = new_world(c, 62);
    advance(w, (c.gen.warmup_days - 1) * kDay);
    CHECK(w.ledger.wars == w.ledger.secessions);  // a rebellion's war is no vote (ECO-13)
    advance(w, 14 * kDay);
    CHECK(w.ledger.wars > w.ledger.secessions);
}

TEST_CASE("war stops osmosis between the factions (TRD-6)") {
    World w = new_world(quiet(), 63);
    const Front f = front(w);
    w.derived.osmosis_pairs = {{f.a, f.b, 1, 1}};
    for (int g = 0; g < kLawfulGoodCount; ++g) {
        w.planets[at(f.a)].stock[at(g)] *= 3;
        w.planets[at(f.b)].stock[at(g)] *= 0.2;
    }
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    CHECK(osmosis::run(w) == 0);
}

TEST_CASE("an enemy's gates are shut: the route gets on and off elsewhere (WLD-12, WLD-13)") {
    World w = new_world(quiet(), 64);
    const Front f = front(w);
    // Somewhere deep in b's faction, reached on the Lattice.
    Id deep = kNone;
    for (Id p : fealty::faction_planets(w, f.root_b)) {
        if (w.derived.route(f.a, p).lattice > 0 && (deep == kNone || w.derived.travel(f.a, p) > w.derived.travel(f.a, deep))) deep = p;
    }
    REQUIRE(deep != kNone);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    const std::vector<Leg> legs = move::plan(w, f.root_a, f.a, deep);
    REQUIRE(!legs.empty());
    CHECK(legs.back().to_planet == deep);
    for (std::size_t i = 0; i < legs.size(); ++i) {
        // No open-space leg to or from an interchange held by the enemy.
        auto enemy_gate = [&](Id node) {
            if (node == kNone || w.map.nodes[at(node)].kind != NodeKind::Interchange) return false;
            return fealty::root_of(w, w.map.groups[at(w.map.nodes[at(node)].group)].holder) == f.root_b;
        };
        if (legs[i].kind == LegKind::Space) CHECK(!enemy_gate(legs[i].to_node));
        if (legs[i].kind == LegKind::Lattice && i + 1 < legs.size()) CHECK(!enemy_gate(legs[i].to_node));
    }
}

TEST_CASE("battles remove whole ships, weakest first, flagships last (SYS-14)") {
    World w = new_world(quiet(), 65);
    const Id x = commander(w, 0, 1, 1);
    Character& c = w.characters[at(x)];
    c.ships = {ships::variant(w.map, c.culture, gun3), ships::variant(w.map, c.culture, ShipClass::Shuttle),
               ships::variant(w.map, c.culture, gun1)};
    std::vector<Id> side{x};
    double carried = 0;
    // Enough to take the shuttle and the advanced scout, not the flagship.
    const double small = w.map.variants[at(c.ships[1])].combat + w.map.variants[at(c.ships[2])].combat;
    combat::destroy(w, side, small + 0.01, carried, nullptr);
    REQUIRE(w.characters[at(x)].ships.size() == 1);
    CHECK(w.map.variants[at(w.characters[at(x)].ships[0])].cls == gun3);
    // Losing the last ship ends its service (CHR-16).
    combat::destroy(w, side, 1e9, carried, nullptr);
    CHECK(w.characters[at(x)].ships.empty());
    CHECK(contracts::held(w, x, ContractKind::Service) == kNone);
    CHECK(side.empty());
}

TEST_CASE("the stronger side wins a battle in rounds (SYS-14)") {
    World w = new_world(quiet(), 66);
    const Id strong = commander(w, 0, 4, 2), weak = commander(w, 0, 1, 1);
    combat::start(w, {strong}, {weak}, kNone, false, kNone, kNone, nullptr);
    advance(w, 3 * kDay);
    CHECK(!w.battles[0].alive);
    CHECK(w.characters[at(strong)].ships.size() >= 3);
    CHECK(w.characters[at(weak)].battle == kNone);
    CHECK(w.battles[0].rounds >= 1);
}

TEST_CASE("a retreating fleet gets away by its speed; a slow merchant is run down and its cargo taken (SYS-14, escape round)") {
    // Faster than the pursuer: always away, cargo kept. A tier-3 freighter against
    // gunboats has about 6% a round; with escape_power 0 everyone gets away.
    for (const double power : {3.0, 0.0}) {
        Config c = quiet();
        c.combat.escape_power = power;
        World w = new_world(c, 67);
        const Id raider = commander(w, 0, 1, 2);  // a warship: slower than any scout
        const Id merchant = chars::spawn(w, 0);
        Character& m = w.characters[at(merchant)];
        m.ships = {ships::variant(w.map, m.culture, ShipClass::HeavyFreighter)};
        m.cargo_good = kMetals;
        m.cargo_qty = 100;
        const Id scout = chars::spawn(w, 0);
        Character& s = w.characters[at(scout)];
        s.ships = {ships::variant(w.map, s.culture, ShipClass::Scout)};
        CHECK(ships::fleet(w, s).speed > ships::fleet(w, w.characters[at(raider)]).speed);
        CHECK(ships::fleet(w, w.characters[at(merchant)]).speed < ships::fleet(w, w.characters[at(raider)]).speed);
        combat::start_in_space(w, {raider}, {merchant, scout}, 0, 0, nullptr);
        for (int h = 0; h < 72 && w.battles.back().alive; ++h) advance(w, kHour);
        CHECK(!w.battles.back().alive);
        CHECK(w.characters[at(scout)].ships.size() == 1);  // the faster always gets away
        if (power == 0) {
            CHECK(w.characters[at(merchant)].ships.size() == 1);
            CHECK(w.ledger.run_down == 0);
        }
    }
    // Over many fights, a slow freighter is mostly run down and loses its cargo.
    int lost = 0;
    for (int i = 0; i < 20; ++i) {
        World w = new_world(quiet(), 300 + static_cast<std::uint64_t>(i));
        const Id raider = commander(w, 0, 2, 1);
        const Id merchant = chars::spawn(w, 0);
        Character& m = w.characters[at(merchant)];
        m.ships = {ships::variant(w.map, m.culture, ShipClass::HeavyFreighter)};
        m.cargo_good = kMetals;
        m.cargo_qty = 100;
        combat::start_in_space(w, {raider}, {merchant}, 0, 0, nullptr);
        advance(w, 3 * kDay);
        lost += w.characters[at(merchant)].ships.empty() ? 1 : 0;
        if (w.characters[at(merchant)].ships.empty()) CHECK(w.ledger.loot + w.ledger.m_sales > 0);  // taken, if it hadn't sold it first
    }
    CHECK(lost >= 14);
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

TEST_CASE("a raider driven off gives up its ambush and makes for home (WLD-9, boost lane round)") {
    Config c = quiet();
    c.combat.escape_power = 0;  // it always gets away
    c.combat.disable_p = 0;
    World w = new_world(c, 71);
    const Planet& p = w.planets[0];
    const double x = p.x + 0.05, y = p.y;
    const Id raider = commander(w, 0, 1, 1);
    w.characters[at(raider)].activity = Activity::Raiding;
    REQUIRE(move::start_route(w, raider, {{.kind = LegKind::Space, .x0 = p.x, .y0 = p.y, .x1 = x, .y1 = y},
                                          {.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = x, .y1 = y, .wait = 30 * kDay},
                                          {.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = p.x, .y1 = p.y, .to_planet = 0}}));
    REQUIRE(run_until(w, [&] { return w.characters[at(raider)].leg == 1; }, 5 * kDay));
    const Id patrol = commander(w, 0, 2, 2);
    w.characters[at(patrol)].planet = kNone;
    combat::start_in_space(w, {patrol}, {raider}, x, y, nullptr);
    REQUIRE(run_until(w, [&] { return !w.battles.back().alive; }, 3 * kDay));
    const Character& r = w.characters[at(raider)];
    REQUIRE(r.alive);
    REQUIRE(!r.ships.empty());
    CHECK(w.ledger.escapes >= 1);
    // Home within days, not after its 30 days on station.
    CHECK(run_until(w, [&] { return w.characters[at(raider)].planet == 0; }, 3 * kDay));
}

TEST_CASE("an escort whose merchant is lost in the fight goes back to where it last landed (TRD-8, SYS-14)") {
    World w = new_world(quiet(), 68);
    const Id raider = commander(w, 0, 4, 2);
    const Id merchant = chars::spawn(w, 0), escort = chars::spawn(w, 0);
    Character& m = w.characters[at(merchant)];
    m.ships = {ships::variant(w.map, m.culture, ShipClass::HeavyFreighter)};
    Character& e = w.characters[at(escort)];
    e.ships = {ships::variant(w.map, e.culture, gun3)};
    for (Id id : {merchant, escort}) w.characters[at(id)].planet = kNone, w.characters[at(id)].last_planet = 0;
    m.escort = escort;
    e.escorting = merchant;
    e.activity = Activity::Escorting;
    combat::start_in_space(w, {raider}, {merchant, escort}, 0, 0, nullptr);
    advance(w, 3 * kDay);
    REQUIRE(!w.battles.back().alive);
    const Character& after = w.characters[at(escort)];
    if (after.alive && !after.ships.empty() && w.characters[at(merchant)].ships.empty()) {
        CHECK(after.planet == 0);
        CHECK(after.activity != Activity::Escorting);
    }
    CHECK(!(after.planet == kNone && after.route.empty() && after.escorting == kNone && after.alive && !after.ships.empty()));
}

TEST_CASE("a held leg holds: a sortie waits on station before coming home (escape round)") {
    World w = new_world(quiet(), 69);
    const Id x = commander(w, 0, 1, 1);
    w.characters[at(x)].activity = Activity::Raiding;
    REQUIRE(move::start_route(w, x, move::sortie(w, kNone, 0, 0, 0.15, 5 * kDay)));
    advance(w, 4 * kDay);
    CHECK(w.characters[at(x)].planet == kNone);  // still out
    // Home soon after, by its boost lane: landed, or already off again from there (made a
    // steward, say), which takes a new route.
    const std::uint32_t seq = w.characters[at(x)].travel_seq;
    bool home = false;
    for (int h = 0; h < 3 * 24 && !home; ++h) {
        advance(w, kHour);
        home = w.characters[at(x)].planet == 0 || w.characters[at(x)].travel_seq != seq;
    }
    CHECK(home);
}

TEST_CASE("a group's gate sits back from its holder, gen.gate_distance on the median (WLD-4, escape round)") {
    World w = new_world(quiet(), 69);
    std::vector<double> d;
    for (const Group& g : w.map.groups) {
        if (g.node == kNone) continue;
        const Planet& h = w.planets[at(g.holder)];
        d.push_back(std::hypot(w.map.nodes[at(g.node)].x - h.x, w.map.nodes[at(g.node)].y - h.y));
    }
    REQUIRE(d.size() >= 4);
    std::sort(d.begin(), d.end());
    CHECK(d[d.size() / 2] > 0.4 * w.config.gen.gate_distance);
    CHECK(d[d.size() / 2] < 2.5 * w.config.gen.gate_distance);
}

TEST_CASE("a disabled freighter is towed home with its cargo, which is sold, and broken up (SYS-14, escape round)") {
    Config c = quiet();
    c.combat.disable_p = 1;
    World w = new_world(c, 67);
    const Front f = front(w);
    const Id raider = commander(w, f.a, 2, 2);
    Character& r = w.characters[at(raider)];
    r.activity = Activity::Raiding;
    REQUIRE(move::start_route(w, raider, move::sortie(w, kNone, f.a, f.a, 0.15, 5 * kDay)));
    const Id merchant = chars::spawn(w, f.a);
    Character& m = w.characters[at(merchant)];
    m.ships = {ships::variant(w.map, m.culture, ShipClass::HeavyFreighter)};
    m.planet = kNone;
    m.cargo_good = kFood;  // life support: every planet buys it
    m.cargo_qty = 1000;
    advance(w, kHour);
    combat::start_in_space(w, {raider}, {merchant}, 0, 0, nullptr);
    for (int h = 0; h < 72 && w.battles.back().alive; ++h) advance(w, kHour);
    REQUIRE(!w.battles.back().alive);
    REQUIRE(w.characters[at(merchant)].ships.empty());  // run down: slow, and disabled
    const Character& after = w.characters[at(raider)];
    CHECK(w.ledger.prizes == 1);
    CHECK(after.ships.size() == 3);
    CHECK(after.prize_hulls.size() == 1);
    CHECK(after.cargo_good == kFood);
    CHECK(after.cargo_qty == doctest::Approx(1000));  // all of it, aboard the prize
    // With a prize it makes for home at once, rather than waiting out its hold.
    w.planets[at(f.a)].treasury = 1e7;  // and home can pay for the load
    const double earned = after.earned_combat;
    for (int h = 0; h < 96 && w.characters[at(raider)].planet == kNone; ++h) advance(w, kHour);
    const Character& home = w.characters[at(raider)];
    CHECK(home.planet == f.a);
    CHECK(home.cargo_qty == 0);
    CHECK(home.prize_hulls.empty());
    CHECK(std::none_of(home.ships.begin(), home.ships.end(), [&](Id v) { return w.map.variants[at(v)].cls == ShipClass::Freighter; }));
    CHECK(home.earned_combat > earned);  // the load and the hull's parts
    CHECK(w.ledger.prize_scrap > 0);
}

TEST_CASE("a disabled warship joins the winner's fleet (SYS-14, escape round)") {
    Config c = quiet();
    c.combat.disable_p = 1;
    World w = new_world(c, 67);
    const Id strong = commander(w, 0, 3, 2), weak = commander(w, 0, 1, 1);
    combat::start(w, {strong}, {weak}, kNone, false, kNone, kNone, nullptr);
    for (int h = 0; h < 72 && w.battles.back().alive; ++h) advance(w, kHour);
    REQUIRE(!w.battles.back().alive);
    if (w.characters[at(weak)].ships.empty()) {
        CHECK(w.ledger.prizes == 1);
        CHECK(w.characters[at(strong)].ships.size() == 4);
        CHECK(w.characters[at(strong)].prize_hulls.empty());  // a warship is kept
    }
}

TEST_CASE("defences cost parts only to repair (MIL-25)") {
    World w = new_world(quiet(), 67);
    const Front f = front(w);
    Planet& p = w.planets[at(f.a)];
    p.stock[kParts] = 1e9;
    p.treasury = 1e6;
    REQUIRE(defences::full_planet(w, f.a) > 0);
    p.stations = defences::full_stations(w, f.a);
    p.defence = defences::full_planet(w, f.a);
    defences::day(w, f.a);
    CHECK(p.stock[kParts] == 1e9);  // whole: nothing drawn, nothing decays
    CHECK(p.stations == doctest::Approx(defences::full_stations(w, f.a)));
    p.defence /= 2;
    const double cash = p.citizens, treasury = p.treasury, price = market::price(w.config, p, kParts);
    defences::day(w, f.a);
    const double used = 1e9 - p.stock[kParts];
    CHECK(used == doctest::Approx(w.config.defence.regen * defences::full_planet(w, f.a) * w.config.defence.repair_parts));
    CHECK(treasury - p.treasury == doctest::Approx(used * price));  // bought from its own market
    CHECK(p.citizens - cash == doctest::Approx(used * price));
}

TEST_CASE("a threatened planet builds defences; one at peace builds its economy (PRD-21, SYS-5)") {
    World w = new_world(quiet(), 67);
    const Front f = front(w);
    const Id a = f.root_a;
    Planet& p = w.planets[at(a)];
    p.net_avg = 480 * p.population;
    p.value_avg = 2000 * p.population;
    const double peace = projects::worth(w, a, Project::Stations), industry = projects::worth(w, a, Project::Industry);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    CHECK(projects::worth(w, a, Project::Stations) > peace);
    CHECK(projects::worth(w, a, Project::Industry) == doctest::Approx(industry));
}

TEST_CASE("money beyond the reserve makes defence worth more (MIL-5, SYS-5)") {
    World w = new_world(quiet(), 67);
    const Front f = front(w);
    Planet& p = w.planets[at(f.a)];
    p.net_avg = 10 * p.population;
    p.treasury = economy::treasury_reserve(w.config, p);  // at the reserve: no boost
    CHECK(budget::hoard(w, f.a) == doctest::Approx(1));
    const double thin = projects::worth(w, f.a, Project::Stations);
    p.treasury = 100 * economy::treasury_reserve(w.config, p);  // far past it: capped
    CHECK(budget::hoard(w, f.a) == doctest::Approx(1 + w.config.budget.hoard * w.config.budget.hoard_cap));
    CHECK(projects::worth(w, f.a, Project::Stations) > thin);
}

TEST_CASE("an invasion besieges, wins and captures (SYS-13, FAC-8, FAC-9, FAC-10)") {
    World w = new_world(quiet(), 68);
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    for (int i = 0; i < 4; ++i) commander(w, f.a, 3, 2);
    strip_defences(w, f.b);
    test::set_defence(w, f.b, 5);
    for (Id p : fealty::faction_planets(w, f.root_b)) w.planets[at(p)].liege = p == f.root_b ? kNone : w.planets[at(p)].liege;
    const Id old_gov = w.planets[at(f.b)].governor;
    const double pop = w.planets[at(f.b)].population;
    const Id army = test::armada(w, f.a, f.b);
    REQUIRE(army != kNone);
    for (int d = 0; d < 60 && w.ledger.captures == 0; ++d) advance(w, kDay);
    CHECK(w.ledger.sieges >= 1);
    REQUIRE(w.ledger.captures == 1);
    CHECK(w.armies[at(army)].action == ArmyAction::Garrison);  // it stays on to cover it (MIL-12)
    CHECK(w.ledger.holds == 1);
    advance(w, 30 * kDay);
    CHECK(fealty::root_of(w, f.b) == f.root_a);
    CHECK(w.planets[at(f.b)].governor != old_gov);
    CHECK(w.characters[at(old_gov)].governs == kNone);
    CHECK(w.characters[at(w.planets[at(f.b)].governor)].governs == f.b);
    CHECK(w.planets[at(f.b)].population < pop);
    CHECK(!w.armies[at(army)].alive);
}

TEST_CASE("an armada stays one to four weeks to cover what it took, then leaves (MIL-12)") {
    World w = new_world(quiet(), 68);
    w.config.gen.warmup_days = 1'000'000;  // no invasions but this one (GEN-10)
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    for (int i = 0; i < 4; ++i) commander(w, f.a, 3, 2);
    strip_defences(w, f.b);
    test::set_defence(w, f.b, 5);
    const Id army = test::armada(w, f.a, f.b);
    REQUIRE(army != kNone);
    for (int h = 0; h < 60 * 24 && w.ledger.captures == 0; ++h) advance(w, kHour);
    REQUIRE(w.ledger.captures == 1);
    CHECK(w.ledger.holds == 1);
    CHECK(w.armies[at(army)].alive);
    CHECK(w.armies[at(army)].action == ArmyAction::Garrison);
    CHECK(w.armies[at(army)].planet == f.b);
    advance(w, static_cast<Time>(w.config.capture.stay_min - 1) * kDay);
    CHECK(w.armies[at(army)].alive);
    advance(w, static_cast<Time>(w.config.capture.stay_max - w.config.capture.stay_min + 2) * kDay);
    CHECK(!w.armies[at(army)].alive);
}

TEST_CASE("relief that comes after the planet has fallen is caught by the armada there (MIL-12)") {
    World w = new_world(quiet(), 69);
    w.config.gen.warmup_days = 1'000'000;
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    for (int i = 0; i < 6; ++i) commander(w, f.a, 4, 3);
    strip_defences(w, f.b);
    const Id army = test::armada(w, f.a, f.b);
    REQUIRE(army != kNone);
    for (int h = 0; h < 60 * 24 && w.ledger.captures == 0; ++h) advance(w, kHour);
    REQUIRE(w.ledger.captures == 1);
    REQUIRE(w.armies[at(army)].action == ArmyAction::Garrison);
    // A liege's fleet still on its way there, too weak to win.
    Id from = kNone;
    for (Id q : fealty::faction_planets(w, f.root_b)) {
        if (from == kNone || w.derived.travel(q, f.b) < w.derived.travel(from, f.b)) from = q;
    }
    REQUIRE(from != kNone);
    commander(w, from, 1, 1);
    const Id late = armies::send_relief(w, from, f.b, nullptr);
    REQUIRE(late != kNone);
    const std::size_t holders = w.armies[at(army)].members.size();
    for (int h = 0; h < 30 * 24 && (w.ledger.strays == 0 || std::any_of(w.battles.begin(), w.battles.end(), [](const Battle& b) { return b.alive; })); ++h) advance(w, kHour);
    CHECK(w.ledger.strays == 1);
    CHECK(fealty::root_of(w, f.b) == f.root_a);
    CHECK(w.armies[at(army)].members.size() == holders);  // it stays on
    CHECK(w.armies[at(army)].action == ArmyAction::Garrison);
    CHECK((!w.armies[at(late)].alive || w.armies[at(late)].action == ArmyAction::Retreat));
    const std::vector<std::uint8_t> bytes = save_world(w);
    CHECK(save_world(load_world(bytes)) == bytes);
}

TEST_CASE("a siege goes one round a day, a beaten relief or not (MIL-10)") {
    World w = new_world(quiet(), 68);
    w.config.gen.warmup_days = 1'000'000;
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    for (int i = 0; i < 6; ++i) commander(w, f.a, 4, 3);
    strip_defences(w, f.b);
    const Id army = test::armada(w, f.a, f.b);
    REQUIRE(army != kNone);
    w.planets[at(f.b)].levels[static_cast<std::size_t>(Project::Planetary)] = 5;
    w.planets[at(f.b)].defence = defences::full_planet(w, f.b);
    for (int h = 0; h < 60 * 24 && w.armies[at(army)].siege == kNone; ++h) advance(w, kHour);
    const Id siege = w.armies[at(army)].siege;
    REQUIRE(siege != kNone);
    // A fight that the besiegers win at once, with a round already due.
    Battle b;
    b.planet = f.b, b.armies = {army, kNone}, b.alive = false;
    w.battles.push_back(b);
    armies::battle_over(w, static_cast<Id>(w.battles.size() - 1), 0, nullptr);
    const auto served = [&] {
        double sum = 0;
        for (const Owed& o : w.sieges[at(siege)].power_days) sum += o.amount;
        return sum;
    };
    const double power = armies::power(w, w.armies[at(army)]);
    advance(w, kDay + kHour);
    REQUIRE(w.sieges[at(siege)].alive);
    CHECK(served() == doctest::Approx(power));
}

TEST_CASE("static defences are stations, then the planet's own, each firing by the health it has left (MIL-5, MIL-10, siege round)") {
    World w = new_world(quiet(), 61);
    w.config.combat.noise = 0;
    const auto& d = w.config.defence;
    const Id t = 0;
    Planet& p = w.planets[at(t)];
    p.levels[0] = p.levels[1] = 10;
    const double bought = d.per_level * 20;
    CHECK(defences::full_stations(w, t) == doctest::Approx(10 * d.per_level * d.station_health));
    CHECK(defences::full_planet(w, t) == doctest::Approx(10 * d.per_level * d.planet_health));
    // Stations have less health and fire harder; the planet's own, the reverse.
    CHECK(d.station_health < d.planet_health);
    CHECK(d.station_fire > d.planet_fire);
    p.stations = defences::full_stations(w, t);
    p.defence = defences::full_planet(w, t);
    // At full health the two together fire what one layer of those levels would.
    CHECK(defences::power(w, t) == doctest::Approx(bought));
    // The stations are what's fought first, and fire by what's left of them.
    CHECK(defences::layer_fire(w, t) == doctest::Approx(p.stations * d.station_fire));
    const double fire = defences::layer_fire(w, t);
    p.stations /= 2;
    CHECK(defences::layer_fire(w, t) == doctest::Approx(fire / 2));
    p.stations *= 2;

    // A day's wear is a share of the layer's full health, up to defence.pace, by the odds:
    // half that at even odds, and the planet's own untouched while a station stands.
    const double full = p.stations, planet = p.defence;
    const double even = defences::wear(w, t, fire, fire, 24);
    CHECK(even == doctest::Approx(full * d.pace / 2));
    CHECK(p.defence == planet);
    p.stations = full;
    const double crushing = defences::wear(w, t, 1e12, fire, 24);
    CHECK(crushing == doctest::Approx(full * d.pace).epsilon(1e-6));
    // So however strong the army, each layer holds out at least 1 / pace days.
    const int least = static_cast<int>(std::ceil(1 / d.pace - 1e-9));
    p.stations = full;
    int days = 0;
    while (p.stations > 0) defences::wear(w, t, 1e12, defences::layer_fire(w, t), 24), ++days;
    CHECK(days >= least);
    CHECK(days <= least + 1);
    CHECK(p.defence == planet);
    CHECK(defences::layer_fire(w, t) == doctest::Approx(planet * d.planet_fire));
    const int stations_days = days;
    while (defences::standing(w, t)) defences::wear(w, t, 1e12, defences::layer_fire(w, t), 24), ++days;
    CHECK(days - stations_days >= least);
    CHECK(days - stations_days <= least + 1);
}

TEST_CASE("lost defences are rebuilt as far as the parts go; captured, a planet loses levels (MIL-25, MIL-12, PRD-21)") {
    World w = new_world(quiet(), 61);
    const auto& d = w.config.defence;
    const Id t = 0;
    Planet& p = w.planets[at(t)];
    p.levels = {10, 11, 4, 1, 2, 0};
    p.trained = {};
    p.trained[kParts] = 0.2;
    p.siege = kNone;
    p.treasury = 1e9;
    p.stations = p.defence = 0;
    // No parts, no rebuilding.
    p.stock[kParts] = 0;
    defences::day(w, t);
    CHECK(p.stations == 0);
    CHECK(p.defence == 0);
    // Half the day's parts, half the day's rebuilding.
    const double full = defences::full_stations(w, t) + defences::full_planet(w, t);
    p.stock[kParts] = 0.5 * d.regen * full * d.repair_parts;
    defences::day(w, t);
    CHECK(p.stations == doctest::Approx(d.regen * 0.5 * defences::full_stations(w, t)));
    CHECK(p.defence == doctest::Approx(d.regen * 0.5 * defences::full_planet(w, t)));
    // Nor without the money for them.
    p.stock[kParts] = 1e6;
    p.treasury = 0;
    const double before = p.stations;
    defences::day(w, t);
    CHECK(p.stations == doctest::Approx(before));
    // Captured: no work under way, half the levels of its defences, rounded up, and one level
    // off the rest. The stations left are whole: the attack came from the other side.
    p.project = Project::Works;
    p.work = 10;
    defences::captured(w, t);
    CHECK(p.levels == std::array<std::int32_t, kProjectCount>{5, 6, 3, 0, 1, 0});
    CHECK(p.trained[kParts] == doctest::Approx(0.1));
    CHECK(p.project == Project::None);
    CHECK(p.work == 0);
    CHECK(p.stations == doctest::Approx(defences::full_stations(w, t)));
    CHECK(p.defence == doctest::Approx(w.config.capture.defence_kept * defences::full_planet(w, t)));
    // A last level is never lost, however often it falls.
    for (int i = 0; i < 6; ++i) defences::captured(w, t);
    CHECK(p.levels[0] == 1);
    CHECK(p.levels[1] == 1);
}

TEST_CASE("what a siege destroys stays down until a project repairs it, a level at a time (MIL-10, PRD-21)") {
    World w = new_world(quiet(), 61);
    w.config.combat.noise = 0;
    const auto& d = w.config.defence;
    const auto& c = w.config.project;
    const Id t = 0;
    Planet& p = w.planets[at(t)];
    p.levels[0] = p.levels[1] = 4;
    p.down = {};
    p.stations = defences::full_stations(w, t);
    p.defence = defences::full_planet(w, t);
    // A day and a half at overwhelming odds: a quarter a day, so a level is down and the next is damaged.
    defences::wear(w, t, 1e12, 1, 36);
    CHECK(p.down == std::array<std::int32_t, 2>{1, 0});
    CHECK(p.stations == doctest::Approx(2.5 * d.per_level * d.station_health));
    // The damaged one is mended with parts, as before. The other isn't, however long it's left.
    p.siege = kNone;
    p.project = Project::None;
    p.treasury = 1e9;
    for (int i = 0; i < 100; ++i) p.stock[kParts] = 1e9, defences::day(w, t);
    CHECK(p.stations == doctest::Approx(3 * d.per_level * d.station_health));
    CHECK(p.down[0] == 1);
    // Repairs come before anything new, cost less, and leave its levels as they were.
    CHECK(projects::needed(w.config, p, Project::Stations) == doctest::Approx(c.repair));
    CHECK(c.repair < c.defence_step);
    p.project = Project::Works;
    p.work = 7;
    projects::after_siege(w, t, nullptr);
    CHECK(p.project != Project::None);
    p.project = Project::Stations;
    p.work = c.repair;
    p.project_budget = 0;
    projects::day(w, t, nullptr);
    CHECK(p.down[0] == 0);
    CHECK(p.levels[0] == 4);
    CHECK(p.stations == doctest::Approx(defences::full_stations(w, t)));
    CHECK(projects::needed(w.config, p, Project::Stations) > c.repair);
    // What it put aside is taken up again where it was.
    p.project = Project::None;
    projects::choose(w, t, nullptr);
    const Project liked = p.project;
    REQUIRE(liked != Project::None);
    p.project = Project::None;
    p.shelved = liked;
    p.shelved_work = 11;
    projects::choose(w, t, nullptr);
    CHECK(p.project == liked);
    CHECK(p.work == 11);
    CHECK(p.shelved == Project::None);
}

TEST_CASE("a planet's defences cover the fleets holding it: less as they fall, and only as many as fit (MIL-10, hold round)") {
    World w = new_world(quiet(), 61);
    const auto& d = w.config.defence;
    const Id t = 0;
    Planet& p = w.planets[at(t)];
    p.levels[0] = p.levels[1] = 4;
    p.stations = defences::full_stations(w, t);
    p.defence = defences::full_planet(w, t);
    CHECK(defences::cover(w, t, 10) == doctest::Approx(d.cover_whole));
    // A fleet too big for them is mostly in the open.
    const double room = d.cover_room * defences::power(w, t) + d.per_level;
    CHECK(defences::cover(w, t, room) == doctest::Approx(d.cover_whole));
    CHECK(defences::cover(w, t, 2 * room) == doctest::Approx(0.5 * d.cover_whole + 0.5));
    p.stations = 0;
    const double worn = defences::cover(w, t, 10);
    CHECK(worn > d.cover_whole);
    CHECK(worn < d.cover_bare);
    p.defence = 0;
    CHECK(defences::cover(w, t, 10) == doctest::Approx(d.cover_bare));
}

TEST_CASE("outmatched, a planet's defenders hold on under its cover; once enough have come, they fight it out (MIL-10, hold round)") {
    World w = new_world(quiet(), 68);
    w.config.gen.warmup_days = 1'000'000;
    w.config.combat.noise = 0;
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    for (int i = 0; i < 4; ++i) commander(w, f.a, 4, 3);
    strip_defences(w, f.b);
    const Id army = test::armada(w, f.a, f.b);
    REQUIRE(army != kNone);
    for (std::size_t k : {std::size_t{0}, std::size_t{1}}) w.planets[at(f.b)].levels[k] = 1;
    w.planets[at(f.b)].stations = defences::full_stations(w, f.b);
    w.planets[at(f.b)].defence = defences::full_planet(w, f.b);
    const Id guard = commander(w, f.b, 1, 1);
    for (int h = 0; h < 60 * 24 && w.armies[at(army)].siege == kNone; ++h) advance(w, kHour);
    const Id siege = w.armies[at(army)].siege;
    REQUIRE(siege != kNone);
    REQUIRE(!armies::holders(w, f.b).empty());
    CHECK(w.characters[at(guard)].battle == kNone);  // no fight in the open
    CHECK(w.ledger.sorties == 0);
    advance(w, kDay + kHour);
    REQUIRE(w.sieges[at(siege)].alive);
    CHECK(w.ledger.sorties == 0);
    CHECK((w.sieges[at(siege)].hurt[1] > 0 || w.characters[at(guard)].ships.empty()));  // hit, under cover
    // Friends arrive at last: together they'd win, so they come out.
    w.planets[at(f.b)].treasury = 1e8;  // rich enough to keep them
    for (int i = 0; i < 8; ++i) commander(w, f.b, 4, 3);
    advance(w, kDay + kHour);
    CHECK(w.ledger.sorties >= 1);
    for (int h = 0; h < 20 * 24 && w.sieges[at(siege)].alive; ++h) advance(w, kHour);
    CHECK(!w.sieges[at(siege)].alive);
    CHECK(fealty::root_of(w, f.b) == f.root_b);
    const std::vector<std::uint8_t> bytes = save_world(w);
    CHECK(save_world(load_world(bytes)) == bytes);
}

TEST_CASE("defending ships and stations fight together and are hit together (MIL-10, siege round)") {
    World w = new_world(quiet(), 61);
    w.config.combat.noise = 0;
    const Front f = front(w);
    REQUIRE(f.root_a != kNone);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    Planet& p = w.planets[at(f.b)];
    p.levels[0] = p.levels[1] = 2;
    std::vector<Id> attackers;
    for (int i = 0; i < 4; ++i) attackers.push_back(commander(w, f.a, 4, 3));
    const Id guard = commander(w, f.b, 4, 3);
    const auto fight = [&](double stations) {
        World copy = w;
        Planet& q = copy.planets[at(f.b)];
        q.stations = stations;
        q.defence = defences::full_planet(copy, f.b);
        const double ships = ships::fleet(copy, copy.characters[at(guard)]).combat;
        const Id b = combat::start(copy, attackers, {guard}, f.b, true, kNone, kNone, nullptr);
        combat::round(copy, b, nullptr);
        const double after = copy.characters[at(guard)].ships.empty() ? 0 : ships::fleet(copy, copy.characters[at(guard)]).combat;
        // The blow the ships took: what was destroyed, and the damage carried to the next.
        return std::pair{ships - after + copy.battles[at(b)].damage[1], stations - q.stations};
    };
    const auto [alone, none] = fight(0);
    const auto [beside, worn] = fight(defences::full_stations(w, f.b));
    CHECK(none == 0);
    CHECK(worn > 0);           // the stations are hit
    CHECK(beside < alone);     // and take part of the blow the ships took alone
    CHECK(alone > 0);
}

TEST_CASE("a besieged planet calls for help and its liege relieves it (MIL-11)") {
    Config c = quiet();
    // No tribute relief in the way (FAC-15): a besieged maker holds less of its own life
    // support (PRD-10), runs short and asks, and a refusal would outweigh the help.
    c.relief.shortfall = 1;
    c.relief.income_share = 0;
    World w = new_world(c, 71);
    const Front f = front(w);
    // The defender: a vassal planet whose liege has a strong defence force, near enough to come in time.
    Id target = kNone;
    double nearest = 1e9;
    for (Id p : fealty::faction_planets(w, f.root_b)) {
        const Id liege = w.planets[at(p)].liege;
        if (liege == kNone || liege == p || w.derived.travel(f.a, p) >= 10 || w.derived.travel(liege, p) >= nearest) continue;
        nearest = w.derived.travel(liege, p);
        target = p;
    }
    REQUIRE(target != kNone);
    const Id liege = w.planets[at(target)].liege;
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    commander(w, f.a, 4, 2);  // strong enough to keep up a siege
    strip_defences(w, target);
    test::set_defence(w, target, 30);
    for (int i = 0; i < 4; ++i) commander(w, liege, 3, 3);
    w.planets[at(liege)].treasury = 1e8;  // rich enough to keep them (SYS-5's means)
    REQUIRE(test::armada(w, f.a, target) != kNone);
    advance(w, 60 * kDay);
    CHECK(w.ledger.sieges >= 1);
    CHECK(w.ledger.reliefs >= 1);
    CHECK(w.ledger.captures == 0);
    CHECK(fealty::root_of(w, target) == f.root_b);
    // HelpSent (REL-3): the planet's governor thinks better of its liege.
    const Id asking = w.planets[at(target)].governor, helper = w.planets[at(liege)].governor;
    CHECK(opinion::get(w, asking, helper) > opinion::rest(w, asking, helper));
}

TEST_CASE("taking a root passes its wars to the faction's new root (MOD-5)") {
    World w = new_world(quiet(), 70);
    w.config.dip.min_war_days = 100000;  // no peace in the meantime: the test is about who inherits the war
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    std::vector<Id> below = fealty::vassals(w, f.root_b);
    REQUIRE(!below.empty());
    for (int i = 0; i < 6; ++i) commander(w, f.root_a, 3, 3);
    strip_defences(w, f.root_b);
    test::set_defence(w, f.root_b, 1);
    // March straight on the enemy's root.
    REQUIRE(test::armada(w, f.root_a, f.root_b) != kNone);
    advance(w, 60 * kDay);
    REQUIRE(w.ledger.captures >= 1);
    CHECK(fealty::root_of(w, f.root_b) == f.root_a);
    // One of its vassals leads what's left, and is still at war.
    Id heir = kNone;
    for (Id v : below) {
        if (w.planets[at(v)].liege == kNone) heir = v;
    }
    REQUIRE(heir != kNone);
    CHECK(diplomacy::at_war(w, f.root_a, heir));
}

TEST_CASE("keep or grant: a vassal much nearer the prize, in favour, is granted it (FAC-8)") {
    World w = new_world(quiet(), 71);
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    // The commissioner is the root; its vassal nearest the target will be granted it.
    Id near = kNone;
    for (Id v : fealty::vassals(w, f.root_a)) {
        if (near == kNone || w.derived.travel(v, f.b) < w.derived.travel(near, f.b)) near = v;
    }
    REQUIRE(near != kNone);
    w.config.value.protect = 1;  // distance dominates
    for (int i = 0; i < 4; ++i) opinion::deed(w, w.planets[at(f.root_a)].governor, w.planets[at(near)].governor, DeedKind::PlanetGranted);
    for (int i = 0; i < 5; ++i) commander(w, f.root_a, 3, 3);
    strip_defences(w, f.b);
    test::set_defence(w, f.b, 1);
    if (w.derived.travel(near, f.b) >= w.derived.travel(f.root_a, f.b)) return;  // the root is nearest: nothing to grant
    REQUIRE(test::armada(w, f.root_a, f.b) != kNone);
    advance(w, 60 * kDay);
    REQUIRE(w.ledger.captures == 1);
    CHECK(w.planets[at(f.b)].liege != f.root_a);
    CHECK(fealty::root_of(w, f.b) == f.root_a);
}

TEST_CASE("a world at war is still deterministic and saveable") {
    Config c = test::small();
    c.dip.declare_threshold = -1e9;
    World a = new_world(c, 72);
    advance(a, (c.gen.warmup_days + 40) * kDay);
    World b = load_world(save_world(a));
    advance(a, 40 * kDay);
    advance(b, 40 * kDay);
    CHECK(state_hash(a) == state_hash(b));
    CHECK(a.ledger.wars > 0);
    // Through all of it, every planet still reaches a root (FAC-2).
    for (Id p = 0; p < static_cast<Id>(a.planets.size()); ++p) {
        Id q = p;
        std::size_t steps = 0;
        while (a.planets[at(q)].liege != kNone && steps++ <= a.planets.size()) q = a.planets[at(q)].liege;
        CHECK(steps <= a.planets.size());
    }
}

// ---- MS-5 part 2: risk, raids, escorts, scouting, warnings, patrols, news ----


TEST_CASE("risk rises with raids, fades, and is cleared by patrols (SYS-19)") {
    World w = new_world(quiet(), 81);
    const Sector& s = w.map.sectors[5];
    CHECK(risk::sector_at(w.map, s.x, s.y) == 5);
    CHECK(risk::sector_at(w.map, s.x + 0.3, s.y) == 5);
    risk::add_raid(w, s.x, s.y);
    risk::daily(w);
    CHECK(w.risk[5].risk == doctest::Approx(1 / w.config.risk.window));
    const double after = w.risk[5].risk;
    risk::daily(w);
    CHECK(w.risk[5].risk < after);
    risk::add_patrol(w, s.x, s.y, 10);
    risk::daily(w);
    CHECK(w.risk[5].risk == 0);  // floored
}

TEST_CASE("war and peace travel as facts (DIP-5)") {
    World w = new_world(quiet(), 82);
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    const Facts& root_knows = w.characters[at(w.planets[at(f.root_a)].governor)].facts;
    CHECK(info::believes_war(root_knows, f.root_a, f.root_b));
    // A vassal hasn't heard yet; a courier run brings the news.
    Id vassal = kNone;
    for (Id v : fealty::vassals(w, f.root_a)) vassal = v;
    REQUIRE(vassal != kNone);
    CHECK(!info::believes_war(w.characters[at(w.planets[at(vassal)].governor)].facts, f.root_a, f.root_b));
    info::send_courier(w, vassal);
    advance(w, static_cast<Time>(w.derived.travel(f.root_a, vassal) * kDay) + kDay);
    CHECK(info::believes_war(w.characters[at(w.planets[at(vassal)].governor)].facts, f.root_a, f.root_b));
}

TEST_CASE("a sortie holds at the target's gate and comes home without landing there (WLD-9)") {
    World w = new_world(quiet(), 83);
    const Front f = front(w);
    const std::vector<Leg> legs = move::sortie(w, kNone, f.a, f.b, 0.15, 2 * kDay);
    REQUIRE(!legs.empty());
    CHECK(legs.back().to_planet == f.a);
    bool held = false;
    for (const Leg& l : legs) {
        CHECK(l.to_planet != f.b);
        if (l.wait == 2 * kDay) {
            held = true;
            // At the target's gate, where it switches the boost lanes off (WLD-9).
            const Planet& t = w.planets[at(f.b)];
            const LatticeNode& g = w.map.nodes[at(w.map.groups[at(t.group)].node)];
            CHECK(std::hypot(l.x1 - g.x, l.y1 - g.y) < 1e-9);
        }
    }
    CHECK(held);
}

TEST_CASE("a raider engages an enemy merchant in open space; both pick up their journeys after (MIL-15, TIM-6)") {
    Config c = quiet();
    c.space.engage_p = 1;
    c.space.evade = 0;
    World w = new_world(c, 84);
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    // A raider of a, and a salaried merchant of b, setting off together from the same place.
    const Id raider = commander(w, f.a, 2, 2);
    const Id merchant = chars::spawn(w, f.a);
    contracts::sign(w, ContractKind::MerchantSalary, w.planets[at(f.root_b)].governor, merchant, 0, 30 * kDay);
    info::learn_state(w.characters[at(raider)].facts, f.root_a, f.root_b, DipState::War, w.now);
    Id far = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].system != w.planets[at(f.a)].system && (far == kNone || w.derived.travel(f.a, p) > w.derived.travel(f.a, far))) far = p;
    }
    // Both set off across open space on the same line (at war, the merchant's way through
    // the gate here may be shut).
    const Planet& from = w.planets[at(f.a)];
    const Planet& to = w.planets[at(far)];
    const std::vector<Leg> line{{.kind = LegKind::Space, .x0 = from.x, .y0 = from.y, .x1 = to.x, .y1 = to.y, .to_planet = far}};
    REQUIRE(move::start_route(w, raider, line));
    w.characters[at(raider)].activity = Activity::Raiding;
    w.characters[at(merchant)].activity = Activity::Exploring;
    REQUIRE(move::start_route(w, merchant, line));
    REQUIRE(w.characters[at(merchant)].route[0].kind == LegKind::Space);
    encounters::step(w, nullptr);
    CHECK(w.ledger.raids == 1);
    REQUIRE(w.characters[at(merchant)].battle != kNone);
    CHECK(w.characters[at(merchant)].paused_at == w.now);
    advance(w, 3 * kDay);
    CHECK(!w.battles.back().alive);
    // The merchant, if it kept its fleet (no pod, escape round), is on its way again or there.
    const Character& m = w.characters[at(merchant)];
    if (m.alive && w.ledger.pods == 0) CHECK((m.planet == far || (m.planet == kNone && m.paused_at == kNever)));
}

TEST_CASE("a merchant facing risk hires the escort that saves most and pays it at the end (TRD-8, TRD-9, REL-9)") {
    World w = new_world(quiet(), 85);
    const Front f = front(w);
    const Id merchant = chars::spawn(w, f.a);
    Character& m = w.characters[at(merchant)];
    m.ships = {ships::variant(w.map, m.culture, ShipClass::Freighter)};
    m.wealth = 1e6;
    m.cargo_good = kFood;
    m.cargo_qty = 300;
    m.cargo_cost = 30000;
    m.trip = {{f.b, kGoodCount}};
    // It believes the way is dangerous.
    for (Id s : risk::route_sectors(w, f.a, f.b)) m.facts.risks.push_back({.sector = s, .time = w.now, .risk = 2});
    std::sort(m.facts.risks.begin(), m.facts.risks.end(), [](const RiskFact& x, const RiskFact& y) { return x.sector < y.sector; });
    REQUIRE(risk::believed_route_risk(w, m.facts, f.a, f.b) > 0);
    const Id guard = chars::spawn(w, f.a);
    w.characters[at(guard)].ships = {ships::variant(w.map, w.characters[at(guard)].culture, gun2)};
    w.characters[at(guard)].activity = Activity::Idle;
    escorts::consider(w, merchant, nullptr);
    REQUIRE(w.characters[at(merchant)].escort == guard);
    CHECK(w.characters[at(guard)].activity == Activity::Escorting);
    const double before = w.characters[at(guard)].wealth;
    escorts::finish(w, merchant, nullptr);
    CHECK(w.characters[at(guard)].wealth > before);
    CHECK(w.characters[at(guard)].escorting == kNone);
    CHECK(contracts::held(w, guard, ContractKind::Escort) == kNone);
    CHECK(w.characters[at(guard)].skills[skill_of(MissionKind::Escort)] == w.config.skill.gain);
}

TEST_CASE("a merchant whose escorts cost more than a wage keeps one on retainer (TRD-19)") {
    World w = new_world(quiet(), 85);
    const Front f = front(w);
    const Id merchant = chars::spawn(w, f.a);
    const Id guard = chars::spawn(w, f.a);  // both first: a spawn can move the characters
    Character& m = w.characters[at(merchant)];
    m.ships = {ships::variant(w.map, m.culture, ShipClass::HeavyFreighter)};
    m.wealth = 1e6;
    auto load = [&] {
        m.cargo_good = kFood;
        m.cargo_qty = 300;
        m.cargo_cost = 30000;
        m.trip = {{f.b, kGoodCount}};
    };
    load();
    for (Id s : risk::route_sectors(w, f.a, f.b)) m.facts.risks.push_back({.sector = s, .time = w.now, .risk = 2});
    std::sort(m.facts.risks.begin(), m.facts.risks.end(), [](const RiskFact& x, const RiskFact& y) { return x.sector < y.sector; });
    Character& g = w.characters[at(guard)];
    g.ships = {ships::variant(w.map, g.culture, gun2)};
    g.activity = Activity::Idle;
    g.earned_cargo = g.earned_combat = 0;
    const double wage = budget::stipend(w, g);
    // Off: paid and let go, however much it has spent on escorts.
    w.config.escort.retainer_months = 0;
    escorts::consider(w, merchant, nullptr);
    REQUIRE(m.escort == guard);
    m.escort_worth = 2 * wage;
    escorts::finish(w, merchant, nullptr);
    CHECK(m.escort == kNone);
    // On, with a month's escorts worth more than the wage: kept on, at the wage.
    w.config.escort.retainer_months = 3;
    g.earned_combat = 0;
    load();
    escorts::consider(w, merchant, nullptr);
    REQUIRE(m.escort == guard);
    m.escort_worth = 2 * wage;
    escorts::finish(w, merchant, nullptr);
    REQUIRE(escorts::guard(w, merchant) == guard);
    CHECK(g.escorting == merchant);
    CHECK(g.planet == m.planet);
    CHECK(w.ledger.retainers == 1);
    const Id k = contracts::held(w, guard, ContractKind::Escort);
    CHECK(w.contracts[at(k)].pay == doctest::Approx(budget::stipend(w, g)));  // its reputation rose with the job
    // Paid by the day.
    const double before = g.wealth;
    escorts::daily(w, merchant);
    CHECK(g.wealth == doctest::Approx(before + w.contracts[at(k)].pay / static_cast<double>(w.config.time.payment_days)));
    // The next trip hires nobody new, and counts what an escort would have cost.
    load();
    m.escort_worth = 0;
    escorts::consider(w, merchant, nullptr);
    CHECK(m.escort == guard);
    CHECK(m.escort_worth > 0);
    // Worth less than the wage over the month: let go at the trip's end.
    m.escort_worth = 0.5 * wage;
    escorts::finish(w, merchant, nullptr);
    CHECK(m.escort == kNone);
    CHECK(g.escorting == kNone);
    CHECK(contracts::held(w, guard, ContractKind::Escort) == kNone);
}

TEST_CASE("a sighted army brings a warning, and the liege garrisons the planet (MIL-11, INF-12)") {
    World w = new_world(quiet(), 86);
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    // The attacker's governor has heard, as a root's would at once (DIP-5).
    info::learn_state(w.characters[at(w.planets[at(f.a)].governor)].facts, f.root_a, f.root_b, DipState::War, w.now);
    // The vassal nearest its liege, so the warning arrives while the army is still about.
    Id target = kNone;
    for (Id p : fealty::faction_planets(w, f.root_b)) {
        const Id l = w.planets[at(p)].liege;
        if (l != kNone && (target == kNone || w.derived.travel(p, l) < w.derived.travel(target, w.planets[at(target)].liege))) target = p;
    }
    REQUIRE(target != kNone);
    const Id liege = w.planets[at(target)].liege;
    for (int i = 0; i < 3; ++i) commander(w, liege, 3, 3);
    // An army of a, raised against the target, seen by the target's governor.
    commander(w, f.a, 1, 1);
    const Id army = test::armada(w, f.a, target);
    REQUIRE(army != kNone);
    Facts& knows = w.characters[at(w.planets[at(target)].governor)].facts;
    info::learn_state(knows, f.root_a, f.root_b, DipState::War, w.now);
    info::add_sighting(knows, {.army = army, .time = w.now, .target = target, .faction = f.root_a, .power = 5});
    threats::check(w, target, nullptr);
    CHECK(w.ledger.warnings >= 1);  // its liege, if they share a system, hears it at once too (INF-8)
    CHECK(w.planets[at(target)].warned_army == army);
    // Its liege sends relief there (the world may send others elsewhere, and its own on).
    bool relief = false;
    for (int h = 0; h < 20 * 24 && !relief; ++h) {
        advance(w, kDay / 24);
        relief = std::any_of(w.armies.begin(), w.armies.end(), [&](const Army& r) { return r.relief && r.home == liege && r.target == target; });
    }
    CHECK(relief);
    CHECK(w.ledger.garrisons >= 1);
}

TEST_CASE("border planets at war post scouting sorties; risky planets post patrols (INF-9, MIL-5)") {
    World w = new_world(quiet(), 87);
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    info::learn_state(info::planet_facts(w, f.a), f.root_a, f.root_b, DipState::War, w.now);
    w.risk[at(w.planets[at(f.a)].sector)].risk = 5;
    w.config.passenger.per_planet = 0;  // passenger runs are tested on their own (MSN-13)
    w.config.hunt.enabled = false;      // and bounties (MSN-10)
    const auto posted = w.ledger.missions_posted;
    missions::planet_weekly(w, f.a, nullptr);
    CHECK(w.ledger.missions_posted == posted + 2);
    bool scout = false, patrol = false;
    for (Id m : w.planets[at(f.a)].missions) {
        scout = scout || (w.missions[at(m)].kind == MissionKind::Scout && w.missions[at(m)].sortie);
        patrol = patrol || w.missions[at(m)].kind == MissionKind::Security;
    }
    CHECK(scout);
    CHECK(patrol);
    // A patrol clears risk where it flies, and is paid when it's back.
    const Id guard = chars::spawn(w, f.a);
    w.characters[at(guard)].ships = {ships::variant(w.map, w.characters[at(guard)].culture, gun1)};
    Id security = kNone;
    for (Id m : w.planets[at(f.a)].missions) {
        if (w.missions[at(m)].kind == MissionKind::Security) security = m;
    }
    missions::take(w, guard, security, nullptr);
    CHECK(w.characters[at(guard)].activity == Activity::Patrolling);
    advance(w, (w.config.security.days + 3) * kDay);
    CHECK(w.missions[at(security)].state == MissionState::Done);
    CHECK(w.ledger.patrols >= 1);  // the weekly cadence may have posted and flown another
    CHECK(w.risk[at(w.planets[at(f.a)].sector)].risk < 5);
}

TEST_CASE("a faction merchant avoids an enemy only once it has heard of the war (DIP-5, TRD-6)") {
    World w = new_world(quiet(), 88);
    const Front f = front(w);
    const Id merchant = chars::spawn(w, f.root_a);
    Character& m = w.characters[at(merchant)];
    m.ships = {ships::variant(w.map, m.culture, ShipClass::Freighter)};
    m.wealth = 1e5;
    contracts::sign(w, ContractKind::MerchantSalary, w.planets[at(f.root_a)].governor, merchant, 0, 30 * kDay);
    // Only the enemy's markets pay.
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        const bool enemy = fealty::root_of(w, p) == f.root_b;
        w.planets[at(p)].stock[kWater] = (enemy ? 0.1 : 3) * market::reserve(w.config, w.planets[at(p)], kWater);
        info::observe_market(w, m.facts, p);
    }
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    auto touches_enemy = [&](const merchant::Plan& plan) {
        for (const TripStop& s : plan.stops) {
            if (fealty::root_of(w, s.planet) == f.root_b) return true;
        }
        return false;
    };
    const merchant::Plan unaware = merchant::best_trip(w, w.characters[at(merchant)], f.root_a);
    CHECK(touches_enemy(unaware));
    info::learn_state(w.characters[at(merchant)].facts, f.root_a, f.root_b, DipState::War, w.now);
    const merchant::Plan aware = merchant::best_trip(w, w.characters[at(merchant)], f.root_a);
    CHECK(!touches_enemy(aware));
}

namespace {

// The interchange of root_b's faction nearest planet a, with no defence.
Id open_gate(World& w, const Front& f) {
    Id best = kNone;
    double days = 1e9;
    for (Id n = 0; n < static_cast<Id>(w.map.nodes.size()); ++n) {
        const Id h = gates::holder(w, n);
        if (h == kNone || fealty::root_of(w, h) != f.root_b) continue;
        if (w.derived.travel(f.a, h) < days) days = w.derived.travel(f.a, h), best = n;
    }
    if (best != kNone) {
        w.planets[at(gates::holder(w, best))].levels = {};
        w.gates[at(best)].defence = 0;
    }
    return best;
}

// Runs until the gate is blockaded, or a deadline.
bool until_blockaded(World& w, Id node, int days) {
    for (int d = 0; d < days && w.gates[at(node)].captor == kNone; ++d) advance(w, kDay);
    return w.gates[at(node)].captor != kNone;
}

}  // namespace

TEST_CASE("an army takes an undefended enemy gate: a blockade, shut to all but the captor's faction (MIL-17)") {
    World w = new_world(quiet(), 69);
    const Front f = front(w);
    REQUIRE(f.root_a != kNone);
    const Id node = open_gate(w, f);
    REQUIRE(node != kNone);
    const Id holder = gates::holder(w, node);
    commander(w, f.a, 6, 2);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    REQUIRE(test::armada(w, f.a, holder, node) != kNone);
    REQUIRE(until_blockaded(w, node, 60));
    CHECK(w.ledger.gate_attacks >= 1);
    CHECK(w.ledger.blockades == 1);
    CHECK(gates::captor_faction(w, node) == f.root_a);
    CHECK(gates::shut_to(w, node, f.root_b));
    CHECK(gates::shut_to(w, node, kNone));  // to everyone else too
    CHECK(!gates::shut_to(w, node, f.root_a));
    // The holder knows at once (it's beside its gate).
    const GateFact* known = gates::find(w.characters[at(w.planets[at(holder)].governor)].facts, node);
    REQUIRE(known);
    CHECK(known->captor == f.a);

    // A world with a blockade saves and loads the same.
    const std::vector<std::uint8_t> bytes = save_world(w);
    World back = load_world(bytes);
    CHECK(save_world(back) == bytes);
}

TEST_CASE("an army that finds a gate garrisoned fights its guards, though the holder's call for help moves every army in memory (MIL-17, MIL-26)") {
    World w = new_world(quiet(), 69);
    const Front f = front(w);
    REQUIRE(f.root_a != kNone);
    const Id node = open_gate(w, f);
    REQUIRE(node != kNone);
    const Id holder = gates::holder(w, node);
    w.planets[at(holder)].treasury = 1e7;  // it can pay for help
    const Id guard = commander(w, holder, 1);
    const Id attacker = commander(w, f.a, 6, 2);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    w.armies.push_back({.commissioner = guard, .home = holder, .members = {guard}, .action = ArmyAction::Garrison, .formed = w.now, .node = node});
    w.characters[at(guard)].army = static_cast<Id>(w.armies.size() - 1);
    w.characters[at(guard)].activity = Activity::Army;
    const Id army = test::armada(w, f.a, holder, node);
    REQUIRE(army != kNone);
    const std::int64_t rallies = w.ledger.rallies;
    for (int h = 0; h < 60 * 24 && w.ledger.gate_attacks == 0; ++h) {
        w.armies.shrink_to_fit();  // the next army raised moves them all
        advance(w, kHour);
    }
    REQUIRE(w.ledger.gate_attacks == 1);
    CHECK(w.ledger.rallies > rallies);
    const bool fought = std::any_of(w.battles.begin(), w.battles.end(), [&](const Battle& b) {
        return b.planet == kNone && std::any_of(b.sides.begin(), b.sides.end(), [&](const auto& side) { return std::find(side.begin(), side.end(), attacker) != side.end(); });
    });
    CHECK(fought);
}

TEST_CASE("a traveller who hasn't heard of a blockade finds out at the gate and goes another way (MIL-17)") {
    World w = new_world(quiet(), 69);
    const Front f = front(w);
    w.config.dip.min_war_days = 100000;
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);  // and it lasts, or the blockade lifts (MIL-17)
    const Id node = open_gate(w, f);
    REQUIRE(node != kNone);
    const Id holder = gates::holder(w, node);
    // Somewhere whose reference route to the holder gets off the Lattice at the gate.
    Id from = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && from == kNone; ++p) {
        const std::vector<Leg> legs = move::route_legs(w, p, holder);
        for (std::size_t i = 0; i + 1 < legs.size(); ++i) {
            if (legs[i].kind == LegKind::Lattice && legs[i].to_node == node && legs[i + 1].kind != LegKind::Lattice) from = p;
        }
    }
    REQUIRE(from != kNone);
    w.gates[at(node)].captor = f.a;  // blockaded by root_a's faction
    w.gates[at(node)].since = w.now;
    const Id id = chars::spawn(w, from);
    Character& c = w.characters[at(id)];
    c.ships = {ships::variant(w.map, c.culture, ShipClass::Shuttle)};
    c.wealth = 1e6;
    // Unaware, it plans through the gate; told, it plans around it.
    const std::vector<Leg> naive = move::plan(w, chars::faction_of(w, c), from, holder, &c.facts);
    Facts told = c.facts;
    gates::observe(w, told, node);
    const std::vector<Leg> around = move::plan(w, chars::faction_of(w, c), from, holder, &told);
    auto exits_at = [&](const std::vector<Leg>& legs) {
        for (std::size_t i = 0; i + 1 < legs.size(); ++i) {
            if (legs[i].kind == LegKind::Lattice && legs[i].to_node == node && legs[i + 1].kind != LegKind::Lattice) return true;
        }
        return false;
    };
    CHECK(exits_at(naive));
    CHECK(!exits_at(around));

    c.activity = Activity::Exploring;
    REQUIRE(move::travel_to(w, id, holder));
    // It finds out at the gate, and its new route doesn't get off there.
    for (int h = 0; h < 60 * 24 && !gates::find(w.characters[at(id)].facts, node); ++h) advance(w, kHour);
    const GateFact* known = gates::find(w.characters[at(id)].facts, node);
    REQUIRE(known);
    CHECK(known->captor == f.a);
    CHECK(w.characters[at(id)].planet == kNone);  // learnt on the way, not at a planet
    CHECK(!exits_at(w.characters[at(id)].route));
}

TEST_CASE("an unheld blockade is retaken by the holder's faction; a ceasefire lifts one (MIL-17)") {
    World w = new_world(quiet(), 69);
    const Front f = front(w);
    const Id node = open_gate(w, f);
    REQUIRE(node != kNone);
    const Id holder = gates::holder(w, node);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);

    SUBCASE("retaken") {
        w.gates[at(node)].captor = f.a;
        w.gates[at(node)].since = w.now;
        commander(w, holder, 2, 1);
        REQUIRE(armies::send_relief(w, holder, holder, nullptr, node) != kNone);
        for (int d = 0; d < 30 && w.gates[at(node)].captor != kNone; ++d) advance(w, kDay);
        CHECK(w.gates[at(node)].captor == kNone);
        CHECK(w.ledger.retakes == 1);
    }
    SUBCASE("lifted") {
        w.gates[at(node)].captor = f.a;
        w.gates[at(node)].since = w.now;
        diplomacy::make_ceasefire(w, f.root_b, f.root_a, 0, nullptr);
        advance(w, 8 * kDay);
        CHECK(w.gates[at(node)].captor == kNone);
        CHECK(w.ledger.lifts == 1);
    }
}

TEST_CASE("a blockade stops osmosis along the Lattice to the planets the gate serves (MIL-17, TRD-6)") {
    World w = new_world(quiet(), 70);
    const Front f = front(w);
    const Id node = open_gate(w, f);
    REQUIRE(node != kNone);
    const Id holder = gates::holder(w, node);
    Id partner = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && partner == kNone; ++p) {
        if (p != holder && fealty::root_of(w, p) == f.root_b && w.derived.route(holder, p).lattice > 0) partner = p;
    }
    REQUIRE(partner != kNone);
    w.derived.osmosis_pairs = {{std::min(holder, partner), std::max(holder, partner), 1, 1}};
    for (int g = 0; g < kLawfulGoodCount; ++g) {
        w.planets[at(holder)].stock[at(g)] *= 3;
        w.planets[at(partner)].stock[at(g)] *= 0.2;
    }
    CHECK(osmosis::run(w) > 0);
    w.gates[at(node)].captor = f.a;
    CHECK(osmosis::run(w) == 0);
}

TEST_CASE("a gate's boost lane is quick and safe; an ambusher switches it off, and the holder sends a patrol (WLD-9)") {
    Config c = quiet();
    c.security.alarm_hours = 12;  // a delay, to see it wait
    World w = new_world(c, 71);
    // A holder with a gate and a planet across the Lattice to go to.
    Id home = kNone, node = kNone;
    for (const Group& g : w.map.groups) {
        if (g.node != kNone) home = g.holder, node = g.node;
        if (home != kNone) break;
    }
    REQUIRE(home != kNone);
    const LatticeNode& n = w.map.nodes[at(node)];
    const Planet& hp = w.planets[at(home)];
    const double lane = std::hypot(n.x - hp.x, n.y - hp.y);
    const double gap = c.travel.boost_gap;
    REQUIRE(lane > 2 * gap);
    // Lit: the way to the gate is travel.boost_gap of open space at the ship's own speed, a
    // boost at travel.boost_speed whatever the ship, and the gap again at the gate.
    const Id trader = chars::spawn(w, home);
    w.characters[at(trader)].ships = {ships::variant(w.map, w.characters[at(trader)].culture, ShipClass::HeavyFreighter)};
    w.characters[at(trader)].activity = Activity::Exploring;
    Id far = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].group != hp.group && w.derived.route(home, p).lattice > 0.5) far = p;
    }
    REQUIRE(far != kNone);
    REQUIRE(move::travel_to(w, trader, far));
    {
        const std::vector<Leg>& r = w.characters[at(trader)].route;
        REQUIRE(r.size() >= 3);
        const double speed = ships::fleet(w, w.characters[at(trader)]).speed;
        CHECK(r[0].kind == LegKind::Space);
        CHECK(r[0].gate == node);
        CHECK(static_cast<double>(r[0].arrive - r[0].depart) / kDay == doctest::Approx(gap / speed).epsilon(0.02));
        CHECK(r[1].kind == LegKind::Boost);
        CHECK(r[1].gate == node);
        CHECK(std::hypot(r[1].x1 - r[1].x0, r[1].y1 - r[1].y0) == doctest::Approx(lane - 2 * gap));
        CHECK(r[2].kind == LegKind::Space);
        CHECK(r[2].to_node == node);
        CHECK(std::hypot(r[2].x1 - r[2].x0, r[2].y1 - r[2].y0) == doctest::Approx(gap));
        // No stretch is free of risk (WLD-9): the gaps are open space, where an encounter can happen.
        CHECK(w.derived.route(home, far).space >= 2 * gap - 1e-9);
    }
    // An armed pirate holding station at the gate switches it off.
    const Id raider = commander(w, home, 2, 2);
    Character& r = w.characters[at(raider)];
    r.pirate = true;
    r.activity = Activity::Raiding;
    REQUIRE(move::start_route(w, raider, {{.kind = LegKind::Space, .x0 = n.x, .y0 = n.y, .x1 = n.x, .y1 = n.y, .wait = 5 * kDay}}));
    gates::boost_step(w, nullptr);
    CHECK(w.gates[at(node)].dark == w.now);
    CHECK(w.ledger.gates_dark == 1);
    // A ship coming to the boost now flies it at its own speed, in open space.
    {
        Leg l = w.characters[at(trader)].route[1];
        move::fly_if_dark(w, l);
        CHECK(l.kind == LegKind::Space);
        CHECK(w.ledger.dark_legs == 1);
    }
    // Dark security.alarm_hours: the holder posts a patrol to clear its gate, once.
    const auto posted = w.ledger.alarms;
    w.now += static_cast<Time>(c.security.alarm_hours * kHour);
    gates::boost_step(w, nullptr);
    gates::boost_step(w, nullptr);
    CHECK(w.ledger.alarms == posted + 1);
    Id alarm = kNone;
    for (Id m : w.planets[at(home)].missions) {
        if (w.missions[at(m)].alarm) alarm = m;
    }
    REQUIRE(alarm != kNone);
    CHECK(w.missions[at(alarm)].kind == MissionKind::Security);
    // Its patrol holds at the gate.
    const std::vector<Leg> patrol = move::sortie(w, fealty::root_of(w, home), home, home, c.raid.standoff, c.security.alarm_days * kDay);
    const auto hold = std::find_if(patrol.begin(), patrol.end(), [](const Leg& l) { return l.wait > 0; });
    REQUIRE(hold != patrol.end());
    CHECK(hold->x0 == n.x);
    CHECK(hold->y0 == n.y);
    CHECK(patrol.back().to_planet == home);
    // The ambusher gone, the gate lights again.
    w.characters[at(raider)].activity = Activity::Idle;
    gates::boost_step(w, nullptr);
    CHECK(w.gates[at(node)].dark == kNever);
    CHECK(!w.gates[at(node)].alarmed);
}

TEST_CASE("an alarm pays a flat fee to reopen the gate; its patrol goes home as soon as the gate is lit (WLD-9)") {
    Config c = quiet();
    World w = new_world(c, 71);
    Id home = kNone, node = kNone;
    for (const Group& g : w.map.groups) {
        if (g.node != kNone) home = g.holder, node = g.node;
        if (home != kNone) break;
    }
    REQUIRE(home != kNone);
    const LatticeNode& n = w.map.nodes[at(node)];
    // A lone pirate at the gate turns it dark, and after security.alarm_hours the holder posts.
    const Id raider = commander(w, home, 1, 1);
    w.characters[at(raider)].pirate = true;
    w.characters[at(raider)].activity = Activity::Raiding;
    const Planet& hp = w.planets[at(home)];
    REQUIRE(move::start_route(w, raider, {{.kind = LegKind::Space, .x0 = n.x, .y0 = n.y, .x1 = n.x, .y1 = n.y, .wait = 30 * kDay},
                                          {.kind = LegKind::Space, .x0 = n.x, .y0 = n.y, .x1 = hp.x, .y1 = hp.y, .to_planet = home}}));
    advance(w, static_cast<Time>(c.security.alarm_hours * kHour) + 2 * kHour);
    REQUIRE(w.gates[at(node)].dark != kNever);
    Id alarm = kNone;
    for (Id m : w.planets[at(home)].missions) {
        if (w.missions[at(m)].alarm) alarm = m;
    }
    REQUIRE(alarm != kNone);
    CHECK(w.missions[at(alarm)].base_pay == doctest::Approx(c.security.alarm_pay));
    // Home with the gate still dark, a patrol hasn't done the job.
    {
        World v = w;
        const Id idle = chars::spawn(v, home);
        v.characters[at(idle)].ships.assign(4, ships::variant(v.map, v.characters[at(idle)].culture, gun3));
        missions::take(v, idle, alarm, nullptr);
        Character& ch = v.characters[at(idle)];
        ch.route.clear();
        ch.planet = home;
        missions::arrived(v, idle, nullptr);
        CHECK(v.missions[at(alarm)].state == MissionState::Failed);
    }
    // A strong patrol: it beats the raider, the gate lights, and it's home for its fee long
    // before security.alarm_days are up.
    const Id patrol = chars::spawn(w, home);
    w.characters[at(patrol)].ships.assign(4, ships::variant(w.map, w.characters[at(patrol)].culture, gun3));
    missions::take(w, patrol, alarm, nullptr);
    const Time taken = w.now;
    REQUIRE(run_until(w, [&] { return w.missions[at(alarm)].state != MissionState::Taken; }, c.security.alarm_days * kDay));
    CHECK(w.missions[at(alarm)].state == MissionState::Done);
    CHECK(w.gates[at(node)].dark == kNever);
    CHECK(w.now - taken < c.security.alarm_days * kDay);
    CHECK(w.missions[at(alarm)].pay == doctest::Approx(c.security.alarm_pay));
}

TEST_CASE("a patrol hired for an alarm fights its employer's enemies while on the job (WLD-9, alarm round)") {
    Config c = quiet();
    World w = new_world(c, 71);
    Id home = kNone, node = kNone;
    for (const Group& g : w.map.groups) {
        if (g.node != kNone) home = g.holder, node = g.node;
        if (home != kNone) break;
    }
    REQUIRE(home != kNone);
    const Id mine = fealty::root_of(w, home);
    Id enemy = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && enemy == kNone; ++p) {
        if (fealty::root_of(w, p) != mine) enemy = p;
    }
    REQUIRE(enemy != kNone);
    diplomacy::declare_war(w, mine, fealty::root_of(w, enemy), nullptr);
    // An enemy war raider, sworn to the other side, holds the gate. The holder hasn't heard
    // of the war yet; the raider switching its gate off is enemy enough.
    const LatticeNode& n = w.map.nodes[at(node)];
    const Planet& hp = w.planets[at(home)];
    w.planets[at(enemy)].treasury = 1e9;  // it can keep its commander
    const Id raider = commander(w, enemy, 1, 1);
    w.characters[at(raider)].activity = Activity::Raiding;
    w.characters[at(raider)].planet = home;
    info::merge_dips(w.characters[at(raider)].facts, info::planet_facts(std::as_const(w), fealty::root_of(w, enemy)));  // sent knowing of the war
    REQUIRE(info::believes_war(w.characters[at(raider)].facts, fealty::root_of(w, enemy), mine));
    REQUIRE(move::start_route(w, raider, {{.kind = LegKind::Space, .x0 = n.x, .y0 = n.y, .x1 = n.x, .y1 = n.y, .wait = 30 * kDay},
                                          {.kind = LegKind::Space, .x0 = n.x, .y0 = n.y, .x1 = hp.x, .y1 = hp.y, .to_planet = home}}));
    advance(w, static_cast<Time>(c.security.alarm_hours * kHour) + 2 * kHour);
    Id alarm = kNone;
    for (Id m : w.planets[at(home)].missions) {
        if (w.missions[at(m)].alarm) alarm = m;
    }
    REQUIRE(alarm != kNone);
    // An independent takes it: on the job it's the employer's, and goes back to nobody's after.
    const Id patrol = chars::spawn(w, home);
    w.characters[at(patrol)].ships.assign(4, ships::variant(w.map, w.characters[at(patrol)].culture, gun3));
    CHECK(chars::faction_of(w, w.characters[at(patrol)]) == kNone);
    missions::take(w, patrol, alarm, nullptr);
    CHECK(chars::faction_of(w, w.characters[at(patrol)]) == mine);
    const auto battles = w.ledger.battles;
    REQUIRE(run_until(w, [&] { return w.missions[at(alarm)].state != MissionState::Taken; }, c.security.alarm_days * kDay + kDay));
    CHECK(w.ledger.battles > battles);
    CHECK(w.missions[at(alarm)].state == MissionState::Done);
    // The job's contract is over (it may have taken another since).
    const Id job = contracts::held(w, patrol, ContractKind::Security);
    CHECK((job == kNone || w.contracts[at(job)].mission != alarm));
}

TEST_CASE("rules of engagement: near-equal sides both fight, the outmatched retreat or rout, home ground holds (SYS-14, engagement round)") {
    Config c = quiet();
    World w = new_world(c, 72);
    auto party = [&](int n) {
        std::vector<Id> side;
        for (int i = 0; i < n; ++i) {
            const Id id = chars::spawn(w, 0);
            w.characters[at(id)].ships = {ships::variant(w.map, 0, gun1)};
            w.characters[at(id)].risk = 0.5;
            side.push_back(id);
        }
        return side;
    };
    auto power = [&](const std::vector<Id>& side) {
        double p = 0;
        for (Id id : side) p += ships::fleet(w, w.characters[at(id)]).combat;
        return p;
    };
    const std::vector<Id> three = party(3), four = party(4), two = party(2), one = party(1);
    const double x = w.planets[0].x + 0.3, y = w.planets[0].y;
    // Three fighters take on four, and four on three.
    CHECK(combat::stance(w, three, power(three), four, power(four), kNone, x, y) == combat::Stance::Attack);
    CHECK(combat::stance(w, four, power(four), three, power(three), kNone, x, y) == combat::Stance::Attack);
    // Two against four fall back firing; one against four runs for it.
    CHECK(combat::stance(w, two, power(two), four, power(four), kNone, x, y) == combat::Stance::Retreat);
    CHECK(combat::stance(w, one, power(one), four, power(four), kNone, x, y) == combat::Stance::Rout);
    // An unarmed ship always runs.
    CHECK(combat::stance(w, one, 0, four, power(four), kNone, x, y) == combat::Stance::Rout);
    // An attacker starts only a fight it would stand in.
    CHECK(combat::would_engage(w, four, one, x, y));
    CHECK(!combat::would_engage(w, one, four, x, y));
    // Three of a faction's commanders against five hold at home, and fall back elsewhere.
    Id home = kNone, away = kNone;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (home == kNone && w.planets[at(p)].governor != kNone) home = p;
    }
    REQUIRE(home != kNone);
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (away == kNone && fealty::root_of(w, p) != fealty::root_of(w, home)) away = p;
    }
    REQUIRE(away != kNone);
    std::vector<Id> guard;
    for (int i = 0; i < 3; ++i) {
        const Id id = commander(w, home, 1, 1);
        w.characters[at(id)].ships = {ships::variant(w.map, 0, gun1)};
        w.characters[at(id)].risk = 0.5;
        guard.push_back(id);
    }
    const std::vector<Id> five = party(5);
    const Planet& hp = w.planets[at(home)];
    const Planet& ap = w.planets[at(away)];
    CHECK(combat::stance(w, guard, power(guard), five, power(five), kNone, hp.x, hp.y) == combat::Stance::Attack);
    CHECK(combat::stance(w, guard, power(guard), five, power(five), kNone, ap.x, ap.y) == combat::Stance::Retreat);
}

TEST_CASE("an alarm nobody takes for security.alarm_send_days gets the holder's own commander (WLD-9, alarm round)") {
    Config c = quiet();
    World w = new_world(c, 71);
    Id home = kNone, node = kNone;
    for (const Group& g : w.map.groups) {
        if (g.node != kNone) home = g.holder, node = g.node;
        if (home != kNone) break;
    }
    REQUIRE(home != kNone);
    w.planets[at(home)].treasury = 1e9;  // it can keep its commander
    const Id guard = commander(w, home, 4, 3);
    const LatticeNode& n = w.map.nodes[at(node)];
    const Planet& hp = w.planets[at(home)];
    const Id raider = chars::spawn(w, home);
    w.characters[at(raider)].ships = {ships::variant(w.map, 0, gun1)};
    w.characters[at(raider)].pirate = true;
    w.characters[at(raider)].activity = Activity::Raiding;
    REQUIRE(move::start_route(w, raider, {{.kind = LegKind::Space, .x0 = n.x, .y0 = n.y, .x1 = n.x, .y1 = n.y, .wait = 30 * kDay},
                                          {.kind = LegKind::Space, .x0 = n.x, .y0 = n.y, .x1 = hp.x, .y1 = hp.y, .to_planet = home}}));
    // Posted as soon as the gate goes dark.
    advance(w, 2 * kHour);
    Id alarm = kNone;
    for (Id m : w.planets[at(home)].missions) {
        if (w.missions[at(m)].alarm) alarm = m;
    }
    REQUIRE(alarm != kNone);
    // Not before the wait is up.
    advance(w, static_cast<Time>(c.security.alarm_send_days * kDay) - 2 * kHour);
    CHECK(w.missions[at(alarm)].state == MissionState::Open);
    advance(w, 2 * kHour);
    CHECK(w.missions[at(alarm)].state == MissionState::Taken);
    CHECK(w.missions[at(alarm)].taker == guard);
    CHECK(w.ledger.alarms_sent == 1);
    // It clears the gate and goes back to its post.
    REQUIRE(run_until(w, [&] { return w.missions[at(alarm)].state != MissionState::Taken; }, c.security.alarm_days * kDay + kDay));
    CHECK(w.missions[at(alarm)].state == MissionState::Done);
    CHECK(w.gates[at(node)].dark == kNever);
}

TEST_CASE("a border scout sweeps the two nearest enemy sectors in open space for a flat fee; at an enemy army it heads straight home (INF-9, sweep round)") {
    World w = new_world(quiet(), 87);
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    info::learn_state(info::planet_facts(w, f.a), f.root_a, f.root_b, DipState::War, w.now);
    w.config.passenger.per_planet = 0;
    w.config.hunt.enabled = false;
    missions::planet_weekly(w, f.a, nullptr);
    Id mid = kNone;
    for (Id m : w.planets[at(f.a)].missions) {
        if (missions::border_scout(w.missions[at(m)])) mid = m;
    }
    REQUIRE(mid != kNone);
    const Mission& m = w.missions[at(mid)];
    const auto& sc = w.config.scout;
    const Planet& home = w.planets[at(f.a)];
    // Two different sectors that hold the enemy's planets, both within reach.
    REQUIRE(m.sector != kNone);
    REQUIRE(m.sector2 != kNone);
    CHECK(m.sector != m.sector2);
    for (const Id s : {m.sector, m.sector2}) {
        const Sector& sec = w.map.sectors[at(s)];
        CHECK(std::hypot(sec.x - home.x, sec.y - home.y) <= sc.sweep_reach + 1e-9);
        bool enemy = false;
        for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) enemy = enemy || (w.planets[at(q)].sector == s && fealty::root_of(w, q) == f.root_b);
        CHECK(enemy);
    }
    // Paid by the length of the whole loop.
    const Sector& s1 = w.map.sectors[at(m.sector)];
    const Sector& s2 = w.map.sectors[at(m.sector2)];
    const double loop = std::hypot(s1.x - home.x, s1.y - home.y) + std::hypot(s2.x - s1.x, s2.y - s1.y) + std::hypot(home.x - s2.x, home.y - s2.y);
    CHECK(m.base_pay == doctest::Approx(sc.sweep_pay * loop));
    const Id scout = chars::spawn(w, f.a);
    w.characters[at(scout)].ships = {ships::variant(w.map, w.characters[at(scout)].culture, ShipClass::Scout)};
    missions::take(w, scout, mid, nullptr);
    const double fee = w.missions[at(mid)].pay;
    CHECK(fee == doctest::Approx(m.base_pay));
    CHECK(chars::faction_of(w, w.characters[at(scout)]) == f.root_a);  // its employer's vessel on the sweep
    {
        const Character& c = w.characters[at(scout)];
        REQUIRE(c.route.size() == 3);
        for (const Leg& l : c.route) CHECK(l.kind == LegKind::Space);  // no Lattice in a sweep
        CHECK(c.route.back().to_planet == f.a);
    }
    // Partway along the first leg it sees an enemy army: it drops the rest of the loop.
    REQUIRE(run_until(w, [&] { const Character& c = w.characters[at(scout)]; return w.now > c.route[at(c.leg)].depart + kDay; }, 20 * kDay));
    const Sighting seen{.army = 0, .time = w.now, .target = f.a, .faction = f.root_b, .power = 100};
    info::add_sighting(w.missions[at(mid)].packet, seen);
    missions::scout_saw(w, scout, seen);
    const Character& c = w.characters[at(scout)];
    REQUIRE(c.route.size() == 1);
    CHECK(c.route.front().to_planet == f.a);
    CHECK(w.ledger.sweeps_cut == 1);
    missions::scout_saw(w, scout, seen);  // already going home
    CHECK(w.ledger.sweeps_cut == 1);
    REQUIRE(run_until(w, [&] { return w.missions[at(mid)].state != MissionState::Taken; }, 20 * kDay));
    CHECK(w.missions[at(mid)].state == MissionState::Done);
    CHECK(w.missions[at(mid)].pay == doctest::Approx(fee));  // the same, found or not
    CHECK(w.ledger.scout_news == 1);
    CHECK(w.now - seen.time < static_cast<Time>(loop / 0.2 * kDay));  // well short of the loop
}

TEST_CASE("a border scout out of time breaks off and makes for the nearest port to find something else (MSN-3)") {
    World w = new_world(quiet(), 87);
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    info::learn_state(info::planet_facts(w, f.a), f.root_a, f.root_b, DipState::War, w.now);
    w.config.passenger.per_planet = 0;
    w.config.hunt.enabled = false;
    missions::planet_weekly(w, f.a, nullptr);
    Id mid = kNone;
    for (Id m : w.planets[at(f.a)].missions) {
        if (missions::border_scout(w.missions[at(m)])) mid = m;
    }
    REQUIRE(mid != kNone);
    const Id id = chars::spawn(w, f.a);
    w.characters[at(id)].ships = {ships::variant(w.map, w.characters[at(id)].culture, ShipClass::Scout)};
    missions::take(w, id, mid, nullptr);
    REQUIRE(run_until(w, [&] { const Character& c = w.characters[at(id)]; return w.now > c.route[at(c.leg)].depart + kDay; }, 20 * kDay));
    missions::fail(w, mid, nullptr);
    CHECK(w.missions[at(mid)].state == MissionState::Failed);
    const Character& c = w.characters[at(id)];
    CHECK(c.mission == kNone);
    REQUIRE(c.route.size() == 1);
    CHECK(c.route.front().to_planet != kNone);
    REQUIRE(run_until(w, [&] { return w.characters[at(id)].planet != kNone; }, 40 * kDay));
}

TEST_CASE("a planet at war keeps a sworn scout: the fastest armed hand, on a stipend, flying its own sweeps at half pay, let go at peace after its term (INF-9, sweep round)") {
    World w = new_world(quiet(), 87);
    const Front f = front(w);
    diplomacy::declare_war(w, f.root_a, f.root_b, nullptr);
    info::learn_state(info::planet_facts(w, f.a), f.root_a, f.root_b, DipState::War, w.now);
    w.config.passenger.per_planet = 0;
    w.config.hunt.enabled = false;
    w.planets[at(f.a)].treasury += 1e7;
    // Two armed hands at the planet: a gunboat and a faster scout ship.
    const Id slow = chars::spawn(w, f.a), fast = chars::spawn(w, f.a);
    for (Id id : {slow, fast}) {
        Character& c = w.characters[at(id)];
        c.ships = {ships::variant(w.map, c.culture, id == fast ? ShipClass::Scout : gun1)};
        c.earned_cargo = c.earned_combat = 0;
    }
    w.config.hire.stipend_per_power = 0;  // no commanders hired this week: only the scout
    budget::weekly(w, f.a, nullptr);
    w.config.hire.stipend_per_power = Config{}.hire.stipend_per_power;
    REQUIRE(w.ledger.scouts_hired == 1);
    // Whoever it picked, it's the fastest armed hand there was, and it's the faction's.
    Id scout = kNone;
    for (Id id = 0; id < static_cast<Id>(w.characters.size()); ++id) {
        if (contracts::sworn_scout(w, id) != kNone) scout = id;
    }
    REQUIRE(scout != kNone);
    CHECK(ships::fleet(w, w.characters[at(scout)]).speed >= ships::fleet(w, w.characters[at(slow)]).speed);
    CHECK(chars::faction_of(w, w.characters[at(scout)]) == f.root_a);
    // Home and serving, it gets the planet's sweep at scout.sworn_share of the pay.
    REQUIRE(run_until(w, [&] { const Character& c = w.characters[at(scout)]; return c.activity == Activity::Serving && c.planet == f.a; }, 30 * kDay));
    const std::int64_t before = w.ledger.sworn_sweeps;  // the world's own weeks may have sent it already
    missions::planet_weekly(w, f.a, nullptr);
    const Id mid = w.characters[at(scout)].mission;
    REQUIRE(mid != kNone);
    CHECK(missions::border_scout(w.missions[at(mid)]));
    CHECK(w.ledger.sworn_sweeps == before + 1);
    {
        const Mission& m = w.missions[at(mid)];
        const Planet& home = w.planets[at(f.a)];
        double loop = 0, x = home.x, y = home.y;
        for (const Id sid : {m.sector, m.sector2}) {
            if (sid == kNone) continue;
            loop += std::hypot(w.map.sectors[at(sid)].x - x, w.map.sectors[at(sid)].y - y);
            x = w.map.sectors[at(sid)].x, y = w.map.sectors[at(sid)].y;
        }
        loop += std::hypot(home.x - x, home.y - y);
        CHECK(m.pay == doctest::Approx(w.config.scout.sworn_share * w.config.scout.sweep_pay * loop));
    }
    REQUIRE(run_until(w, [&] { return w.missions[at(mid)].state != MissionState::Taken; }, 120 * kDay));
    CHECK(w.missions[at(mid)].state == MissionState::Done);
    // The sweep's done; it's still sworn, still the faction's.
    CHECK(contracts::sworn_scout(w, scout) != kNone);
    CHECK(chars::faction_of(w, w.characters[at(scout)]) == f.root_a);
    // Peace: kept through its term, then let go.
    const Id k = contracts::sworn_scout(w, scout);
    info::learn_state(info::planet_facts(w, f.a), f.root_a, f.root_b, DipState::Peace, w.now);
    const Time term = static_cast<Time>(w.config.scout.term_months * static_cast<double>(w.config.time.payment_days * kDay));
    if (w.now - w.contracts[at(k)].start < term) {
        budget::weekly(w, f.a, nullptr);
        CHECK(contracts::sworn_scout(w, scout) != kNone);
        w.now = w.contracts[at(k)].start + term;  // nothing is scheduled off this
    }
    budget::weekly(w, f.a, nullptr);
    CHECK(contracts::sworn_scout(w, scout) == kNone);
    CHECK(w.ledger.scouts_released == 1);
}

TEST_CASE("with no boost lanes (boost_speed 0) every trip time is a finite number, and no gate goes dark (WLD-9)") {
    Config c = quiet();
    c.travel.boost_speed = 0;
    World w = new_world(c, 73);
    const Id trader = chars::spawn(w, 0);
    w.characters[at(trader)].ships = {ships::variant(w.map, w.characters[at(trader)].culture, ShipClass::Freighter)};
    for (Id p = 1; p < static_cast<Id>(w.planets.size()); ++p) {
        const double d = move::trip_days(w, w.characters[at(trader)], 0, p);
        CHECK(std::isfinite(d));
        CHECK(d > 0);
    }
    w.ledger.gates_dark = 0;
    advance(w, 10 * kDay);
    CHECK(w.ledger.gates_dark == 0);
}

TEST_CASE("a prize warship past the fleet's size limit is sold at the next port (escape round)") {
    Config c = quiet();
    c.combat.disable_p = 1;
    c.combat.stand = c.combat.rout = 0;  // nobody runs
    World w = new_world(c, 72);
    const Id winner = commander(w, 0, static_cast<int>(c.fleet.max_ships), 1);
    const Id loser = commander(w, 0, 1, 1);
    w.characters[at(loser)].pirate = true;
    w.characters[at(loser)].risk = 1;  // fights to the end
    const double x = w.planets[0].x + 0.5, y = w.planets[0].y;
    for (Id id : {winner, loser}) {
        REQUIRE(move::start_route(w, id, {{.kind = LegKind::Space, .x0 = x, .y0 = y, .x1 = x, .y1 = y, .wait = 5 * kDay}}));
    }
    combat::start_in_space(w, {winner}, {loser}, x, y, nullptr);
    for (int h = 0; h < 48 && w.battles.back().alive; ++h) advance(w, kHour);
    REQUIRE(!w.battles.back().alive);
    REQUIRE(w.characters[at(winner)].alive);
    CHECK(w.ledger.prizes >= 1);
    CHECK(static_cast<std::int64_t>(w.characters[at(winner)].ships.size()) > c.fleet.max_ships);
    CHECK(!w.characters[at(winner)].prize_hulls.empty());  // to be sold, not kept
}

TEST_CASE("capitals start with the most defences, and lords with more than their vassals (MIL-25)") {
    const World w = new_world(quiet(), 67);
    const auto& c = w.config.project;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        const Planet& q = w.planets[at(p)];
        const auto below = static_cast<std::int64_t>(fealty::vassals(w, p).size());
        const std::int64_t level = q.levels[0];
        if (below == 0) CHECK(level == c.start);
        else if (q.liege == kNone) CHECK(level == c.start_capital);
        else CHECK(level > c.start);
        CHECK(q.levels[1] == level);
        CHECK(q.stations == doctest::Approx(defences::full_stations(w, p)));
    }
}

TEST_CASE("a sighting a planet hears is known at once across its faction's planets in the system (INF-8)") {
    World w = new_world(quiet(), 86);
    // Two governed planets of one faction in one star system.
    Id p = kNone, q = kNone;
    for (const System& s : w.map.systems) {
        for (Id a : s.planets) {
            for (Id b : s.planets) {
                if (p == kNone && a != b && w.planets[at(a)].governor != kNone && w.planets[at(b)].governor != kNone &&
                    fealty::root_of(w, a) == fealty::root_of(w, b)) {
                    p = a, q = b;
                }
            }
        }
    }
    REQUIRE(p != kNone);
    const Id docked = commander(w, q, 1);  // sworn to q's governor, so of the faction
    const Sighting seen{.army = 7, .time = w.now, .target = q, .faction = kNone, .power = 5};
    info::add_sighting(w.characters[at(roles::in_charge(w, p))].facts, seen);
    auto knows = [&](const Facts& f) {
        return std::any_of(f.sightings.begin(), f.sightings.end(), [](const Sighting& s) { return s.army == 7; });
    };
    SUBCASE("broadcast") {
        threats::check(w, p, nullptr);
        CHECK(knows(info::planet_facts(std::as_const(w), q)));
        CHECK(knows(w.characters[at(docked)].facts));
    }
    SUBCASE("without it, only by courier and landing") {
        w.config.scout.system_broadcast = false;
        threats::check(w, p, nullptr);
        CHECK(!knows(info::planet_facts(std::as_const(w), q)));
    }
}
