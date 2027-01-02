#include <algorithm>
#include <vector>

#include <doctest.h>
#include "helpers.hpp"
#include "info/facts.hpp"
#include "lattice/save.hpp"
#include "lattice/stage.hpp"
#include "lattice/talk.hpp"
#include "politics/fealty.hpp"
#include "war/diplomacy.hpp"

// What there is to talk about (DLG-3): it reads the world, and never changes it (DLG-1).

using namespace lattice;

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

World world() {
    World w = new_world(test::small(), 3);
    advance(w, 30 * kDay);
    return w;
}

// Two factions with more than a planet each.
std::vector<Id> two_roots(const World& w) {
    std::vector<Id> out;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()) && out.size() < 2; ++p) {
        if (w.planets[at(p)].liege == kNone && !w.planets[at(p)].pirate && fealty::faction_planets(w, p).size() > 1) out.push_back(p);
    }
    return out;
}

}  // namespace

TEST_CASE("a speaker is who the character is, and where it's been (DLG-3)") {
    World w = world();
    const auto before = save_world(w);
    int traders = 0;
    for (Id i = 0; i < static_cast<Id>(w.characters.size()); ++i) {
        const Character& c = w.characters[at(i)];
        if (!c.alive) continue;
        const talk::Speaker s = talk::speaker(w, the_player(w), i);
        CHECK(s.culture == c.culture);
        CHECK(s.from == c.last_planet);
        CHECK(s.risk == c.risk);
        if (c.cargo_qty > 0) {
            CHECK(s.cargo == c.cargo_good);
            CHECK(s.paid == doctest::Approx(c.cargo_cost / c.cargo_qty));
            ++traders;
        } else {
            CHECK(s.cargo == kGoodCount);
        }
        if (s.seen >= 0) CHECK(info::find(c.facts, s.from) != nullptr);
    }
    CHECK(traders > 0);
    CHECK(talk::speaker(w, the_player(w), -1).culture == kNone);
    CHECK(save_world(w) == before);  // asking changes nothing
}

TEST_CASE("the best trade a character knows of is between two markets it has seen (DLG-3, INF-2)") {
    World w = world();
    Character c;
    c.ships = {w.characters[0].ships.empty() ? Id{0} : w.characters[0].ships[0]};
    PriceFact low{.planet = 0, .time = w.now - 2 * kDay}, high{.planet = 1, .time = w.now - 5 * kDay};
    low.price.fill(10), high.price.fill(11);
    low.stock.fill(100), high.stock.fill(100);
    low.price[kMetals] = 4, high.price[kMetals] = 12;   // three times over
    low.price[kWine] = 100, high.price[kWine] = 180;    // more money, but less of a gain
    c.facts.prices = {low, high};
    w.planets[0].pirate = w.planets[1].pirate = false;
    w.characters.push_back(c);
    const Id id = static_cast<Id>(w.characters.size() - 1);
    talk::Deal d = talk::deal(w, id);
    CHECK(d.good == kMetals);
    CHECK(d.buy == 0);
    CHECK(d.sell == 1);
    CHECK(d.buy_price == 4);
    CHECK(d.sell_price == 12);
    CHECK(d.buy_days == doctest::Approx(2));
    CHECK(d.sell_days == doctest::Approx(5));
    CHECK(d.trip > 0);
    // A market that isn't taking it is no place to sell it, and one with none has none to sell.
    w.characters[at(id)].facts.prices[1].refuses = 1U << kMetals;
    CHECK(talk::deal(w, id).good != kMetals);
    w.characters[at(id)].facts.prices[1].refuses = 0;
    w.characters[at(id)].facts.prices[0].stock[kMetals] = 0;
    CHECK(talk::deal(w, id).good != kMetals);
    // With one market there's nothing to tell.
    w.characters[at(id)].facts.prices.pop_back();
    CHECK(talk::deal(w, id).good == kGoodCount);
}

TEST_CASE("a faction's war is its biggest, with how it's gone (DLG-3, DIP-3)") {
    World w = world();
    const std::vector<Id> r = two_roots(w);
    REQUIRE(r.size() == 2);
    for (Relation& x : w.relations) x.state = DipState::Peace;
    CHECK(talk::war(w, r[0]).enemy == kNone);
    CHECK(talk::feuds(w).empty());
    diplomacy::declare_war(w, r[0], r[1], nullptr);
    advance(w, 2 * kDay);
    REQUIRE(diplomacy::at_war(w, r[0], r[1]));
    diplomacy::record_loss(w, r[0], r[1], 1, 0);
    const talk::War mine = talk::war(w, r[0]), theirs = talk::war(w, r[1]);
    CHECK(mine.enemy == r[1]);
    CHECK(theirs.enemy == r[0]);
    CHECK(mine.lost == 1);
    CHECK(theirs.taken == 1);
    CHECK(mine.days >= 2);
    CHECK(mine.strength * theirs.strength == doctest::Approx(1).epsilon(0.05));
    CHECK(talk::speaker(w, the_player(w), w.planets[at(r[0])].governor).at_war);
    const auto feuds = talk::feuds(w);
    CHECK(std::any_of(feuds.begin(), feuds.end(), [&](const talk::Feud& f) { return !f.truce && std::min(f.a, f.b) == std::min(r[0], r[1]) && std::max(f.a, f.b) == std::max(r[0], r[1]); }));
    // A vassal isn't a faction.
    const Id vassal = fealty::vassals(w, r[0]).front();
    CHECK(talk::war(w, vassal).enemy == kNone);
}

TEST_CASE("trouble is told of near where it is, and nowhere else (DLG-3)") {
    World w = world();
    const std::vector<Id> r = two_roots(w);
    REQUIRE(r.size() == 2);
    const Id target = fealty::vassals(w, r[1]).front();
    const Planet& p = w.planets[at(target)];
    const Id siege = stage::start_siege(w, target, r[0], {test::gun3, test::gun3});
    REQUIRE(siege != kNone);
    const auto before = save_world(w);
    const auto has = [&](const std::vector<talk::Trouble>& list, talk::TroubleKind k, Id planet) {
        return std::any_of(list.begin(), list.end(), [&](const talk::Trouble& t) { return t.kind == k && t.planet == planet; });
    };
    const auto near = talk::troubles(w, p.x, p.y, 1.0);
    CHECK(has(near, talk::TroubleKind::Siege, target));
    for (std::size_t i = 1; i < near.size(); ++i) CHECK(near[i - 1].distance <= near[i].distance);
    const auto it = std::find_if(near.begin(), near.end(), [&](const talk::Trouble& t) { return t.kind == talk::TroubleKind::Siege && t.planet == target; });
    CHECK(it->by == r[0]);
    CHECK(it->power > 0);
    CHECK_FALSE(has(talk::troubles(w, p.x + 50, p.y + 50, 1.0), talk::TroubleKind::Siege, target));
    // The same siege is the same trouble a day on.
    const std::int64_t id = it->id;
    w.planets[at(target)].shortfall = 0.5;
    const auto later = talk::troubles(w, p.x, p.y, 1.0);
    CHECK(std::any_of(later.begin(), later.end(), [&](const talk::Trouble& t) { return t.id == id; }));
    CHECK(has(later, talk::TroubleKind::Shortage, target));
    w.planets[at(target)].shortfall = p.shortfall;
    (void)before;
}
