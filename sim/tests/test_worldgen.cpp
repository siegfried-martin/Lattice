#include <doctest.h>

#include <algorithm>
#include <array>
#include <cmath>
#include <deque>
#include <map>
#include <numeric>
#include <set>

#include "chars/movement.hpp"
#include "gen/worldgen.hpp"
#include "lattice/market.hpp"
#include "lattice/save.hpp"
#include "lattice/stage.hpp"
#include "lattice/world.hpp"
#include "politics/fealty.hpp"

using namespace lattice;

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

Config v1_size() {
    Config c;
    c.gen.width = 10;
    c.gen.height = 15;
    c.gen.planets = 100;
    c.gen.regions = 6;
    c.gen.seats = 6;
    c.chars.target = 0;  // governors only: these tests are about the map
    return c;
}

// In the given regions, or across the fringe for none.
int medium_or_better(const World& w, const std::vector<Id>& regions, Good g) {
    int n = 0;
    for (const Planet& p : w.planets) {
        if (regions.empty() ? !p.fringe : std::find(regions.begin(), regions.end(), p.region) == regions.end()) continue;
        for (int s = 0; s < 3; ++s) n += p.makes[at(s)] == g && p.tiers[at(s)] != kLow;
    }
    return n;
}

// Producers at any tier (the chain's guarantee, supply-chain round).
int makers(const World& w, const std::vector<Id>& regions, Good g) {
    int n = 0;
    for (const Planet& p : w.planets) {
        if (regions.empty() ? !p.fringe : std::find(regions.begin(), regions.end(), p.region) == regions.end()) continue;
        for (int s = 0; s < 3; ++s) n += p.makes[at(s)] == g;
    }
    return n;
}

// Every invariant world generation promises, for one world.
// GEN-4: a road is well inside a sector or not in it, every inhabited one it enters has an exit, nobody off the network has
// one near by without being told of it, and no more than two empty ones in a row have none.
void check_roads(const World& w) {
    const Map& m = w.map;
    const auto sector_at = [&](double x, double y) {
        Id best = 0;
        for (Id s = 0; s < static_cast<Id>(m.sectors.size()); ++s) {
            if (std::hypot(m.sectors[at(s)].x - x, m.sectors[at(s)].y - y) < std::hypot(m.sectors[at(best)].x - x, m.sectors[at(best)].y - y)) best = s;
        }
        return best;
    };
    std::set<Id> with_stop, with_exit, entered;
    for (const LatticeNode& n : m.nodes) {
        const Id s = sector_at(n.x, n.y);
        with_stop.insert(s);
        if (n.kind == NodeKind::Interchange) with_exit.insert(s);
        CHECK(std::hypot(m.sectors[at(s)].x - n.x, m.sectors[at(s)].y - n.y) < 0.2801);
        CHECK((n.kind == NodeKind::Rest || n.kind == NodeKind::Bend) == (n.kind != NodeKind::Junction && m.sectors[at(s)].system == kNone));
    }
    for (const LatticeEdge& e : m.edges) {
        const LatticeNode &a = m.nodes[at(e.a)], &b = m.nodes[at(e.b)];
        for (int i = 0; i <= 100; ++i) entered.insert(sector_at(std::lerp(a.x, b.x, i / 100.0), std::lerp(a.y, b.y, i / 100.0)));
    }
    for (Id s : entered) {
        CHECK(with_stop.contains(s));
        if (m.sectors[at(s)].system != kNone) CHECK(with_exit.contains(s));
    }
    // Bends in a row, and never two roads that cross.
    for (Id i = 0; i < static_cast<Id>(m.nodes.size()); ++i) {
        if (m.nodes[at(i)].kind != NodeKind::Bend) continue;
        int beside = 0;
        for (Id e : m.nodes[at(i)].edges) {
            const Id o = m.edges[at(e)].a == i ? m.edges[at(e)].b : m.edges[at(e)].a;
            beside += m.nodes[at(o)].kind == NodeKind::Bend;
        }
        CHECK(beside <= 1);
    }
    const auto turn = [&](Id a, Id b, Id c) {
        const LatticeNode &p = m.nodes[at(a)], &q = m.nodes[at(b)], &r = m.nodes[at(c)];
        return (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x);
    };
    for (const LatticeEdge& e : m.edges) {
        for (const LatticeEdge& f : m.edges) {
            if (e.length <= 0 || f.length <= 0 || e.a == f.a || e.a == f.b || e.b == f.a || e.b == f.b) continue;
            CHECK_FALSE(((turn(e.a, e.b, f.a) > 0) != (turn(e.a, e.b, f.b) > 0) && (turn(f.a, f.b, e.a) > 0) != (turn(f.a, f.b, e.b) > 0)));
        }
    }
}

void check_world(const World& w) {
    const Config& c = w.config;
    const Map& m = w.map;

    // GEN-1, GEN-3: about the planets asked for.
    CHECK(static_cast<std::int64_t>(w.planets.size()) >= c.gen.planets);
    CHECK(static_cast<std::int64_t>(w.planets.size()) <= c.gen.planets + 16);

    // GEN-2: every sector is in a region, and each region is contiguous.
    REQUIRE(m.sectors.size() == static_cast<std::size_t>(c.gen.width * c.gen.height));
    for (Id r = 0; r < static_cast<Id>(m.regions.size()); ++r) {
        std::vector<Id> members;
        for (Id s = 0; s < static_cast<Id>(m.sectors.size()); ++s) {
            if (m.sectors[at(s)].region == r) members.push_back(s);
        }
        REQUIRE(!members.empty());
        std::set<Id> seen{members[0]};
        std::deque<Id> queue{members[0]};
        while (!queue.empty()) {
            const Id s = queue.front();
            queue.pop_front();
            for (Id n : gen::neighbours(m, s)) {
                if (m.sectors[at(n)].region == r && seen.insert(n).second) queue.push_back(n);
            }
        }
        CHECK(seen.size() == members.size());
    }

    // GEN-3, WLD-4: one to four planets per system, moons beside their planet.
    for (const System& sys : m.systems) {
        int primaries = 0;
        for (Id p : sys.planets) primaries += w.planets[at(p)].moon_of == kNone;
        CHECK(primaries >= 1);
        CHECK(primaries <= 4);
        CHECK(static_cast<std::int64_t>(sys.planets.size()) <= w.config.gen.max_bodies);
        for (Id p : sys.planets) CHECK(w.planets[at(p)].fringe == sys.fringe);
    }
    for (const Planet& p : w.planets) {
        if (p.moon_of == kNone) continue;
        CHECK(w.planets[at(p.moon_of)].moon_of == kNone);
        CHECK(w.planets[at(p.moon_of)].group == p.group);
    }

    // GEN-5: the holder is the group's largest N x P.
    for (const Group& g : m.groups) {
        const Planet& holder = w.planets[at(g.holder)];
        for (Id p : g.planets) CHECK(w.planets[at(p)].population * w.planets[at(p)].productivity <= holder.population * holder.productivity);
        CHECK((g.node == kNone) == m.systems[at(g.system)].fringe);
    }

    // GEN-4: the network connects every interchange; no interchange has three roads
    // (a junction takes them).
    if (!m.nodes.empty()) {
        std::set<Id> seen{0};
        std::deque<Id> queue{0};
        while (!queue.empty()) {
            const Id u = queue.front();
            queue.pop_front();
            for (Id e : m.nodes[at(u)].edges) {
                const Id v = m.edges[at(e)].a == u ? m.edges[at(e)].b : m.edges[at(e)].a;
                if (seen.insert(v).second) queue.push_back(v);
            }
        }
        CHECK(seen.size() == m.nodes.size());
        for (const LatticeNode& n : m.nodes) {
            if (n.kind == NodeKind::Interchange || n.kind == NodeKind::Rest) CHECK(n.edges.size() <= 2);
            if (n.kind == NodeKind::Bend) CHECK(n.edges.size() == 2);
            if (n.kind == NodeKind::Junction) CHECK(n.edges.size() >= 3);
        }
    }

    check_roads(w);

    // GEN-6: three distinct lawful goods at high, medium and low, from the planet's tier
    // and life support, at least one of its tier, and the fringe extracts (PRD-17); enough
    // producers of life support per region, of each regional raw across its home regions,
    // of exotics across the fringe, and of every refined and manufactured good across the
    // world (PRD-8).
    for (const Planet& p : w.planets) {
        // A pirate planet keeps what it drew; it makes contraband on top (PIR-3).
        std::set<Good> goods(p.makes.begin(), p.makes.end());
        CHECK(goods.size() == 3);
        CHECK(!goods.contains(kStims));
        int of_tier = 0;
        for (Good g : goods) {
            CHECK((kind_of(g) == GoodKind::LifeSupport || role_makes(p.role, g) || market::mined(c, g)));
            of_tier += role_makes(p.role, g);
        }
        CHECK(of_tier >= 1);
        if (p.fringe) CHECK(p.role == Role::Extractor);
        std::set<Tier> tiers(p.tiers.begin(), p.tiers.end());
        CHECK(tiers.size() == 3);
    }
    std::map<Good, std::vector<Id>> homes;
    std::vector<Id> everywhere;
    for (Id r = 0; r < static_cast<Id>(m.regions.size()); ++r) {
        everywhere.push_back(r);
        for (Good g : kLifeSupport) CHECK(medium_or_better(w, {r}, g) >= c.gen.min_producers);
        for (Good g : kRaws) {
            if (m.regions[at(r)].home[g]) homes[g].push_back(r);
        }
    }
    for (Good g : kRaws) {
        CAPTURE(good_name(g));
        CHECK(static_cast<std::int64_t>(homes[g].size()) == std::min(c.gen.home_regions, c.gen.regions));
        CHECK(makers(w, homes[g], g) >= c.gen.min_chain_producers);
    }
    for (int g = kAlloys; g <= kParts; ++g) {
        const auto good = static_cast<Good>(g);
        CAPTURE(good_name(good));
        if (market::mined(c, good) || (kind_of(good) == GoodKind::Component && market::users_of(c, good).empty())) continue;
        CHECK(makers(w, everywhere, good) >= c.gen.min_chain_producers);
    }

    // GEN-8: the seats are on the network, in different regions where there are enough.
    std::set<Id> seat_regions, network_regions;
    for (Id s : m.seats) {
        CHECK(!w.planets[at(s)].fringe);
        seat_regions.insert(w.planets[at(s)].region);
    }
    for (const Planet& p : w.planets) {
        if (!p.fringe) network_regions.insert(p.region);
    }
    CHECK(seat_regions.size() == std::min(m.seats.size(), network_regions.size()));

    // TIM-4: travel times are finite, zero to self and symmetric enough.
    for (Id a = 0; a < static_cast<Id>(w.planets.size()); ++a) {
        CHECK(w.derived.travel(a, a) == 0);
        for (Id b = 0; b < static_cast<Id>(w.planets.size()); ++b) {
            CHECK(w.derived.travel(a, b) < 1e6);
            CHECK(w.derived.travel(a, b) == doctest::Approx(w.derived.travel(b, a)).epsilon(1e-9));
        }
    }
}

}  // namespace

TEST_CASE("development worlds keep every generation promise (GEN-1 to GEN-8)") {
    for (std::uint64_t seed = 1; seed <= 30; ++seed) {
        CAPTURE(seed);
        Config c;
        c.chars.target = 0;
        check_world(new_world(c, seed));
    }
}

TEST_CASE("v1-size worlds keep every generation promise") {
    for (std::uint64_t seed = 1; seed <= 8; ++seed) {
        CAPTURE(seed);
        const World w = new_world(v1_size(), seed);
        check_world(w);
        CHECK(w.map.regions.size() == 6);
    }
}

TEST_CASE("a mined luxury is made only at its deposits, fringe extractors first, at high (PRD-19)") {
    for (std::uint64_t seed = 1; seed <= 8; ++seed) {
        CAPTURE(seed);
        Config c = v1_size();
        c.goods[kAmber].deposits = 2;
        c.goods[kCrystal].deposits = 1;
        c.goods[kPerfume].deposits = 3;  // with volatiles
        const World w = new_world(c, seed);
        check_world(w);
        const auto fringe = std::count_if(w.planets.begin(), w.planets.end(), [](const Planet& p) { return p.fringe; });
        for (Good g : {kAmber, kCrystal, kPerfume}) {
            CAPTURE(good_name(g));
            int n = 0;
            for (const Planet& p : w.planets) {
                const int s = market::slot_of(p, g);
                CHECK(!market::retooled(c, p, g));
                if (s < 0) continue;
                ++n;
                CHECK(p.role == Role::Extractor);
                CHECK(p.tiers[at(s)] == kHigh);
                if (fringe >= 6) CHECK(p.fringe);
                for (Good other : {kAmber, kCrystal, kPerfume}) {
                    if (other != g) CHECK(market::slot_of(p, other) < 0);  // one deposit a planet
                }
            }
            CHECK(n == c.goods[g].deposits);
        }
        CHECK(market::recipe(c, kAmber).empty());
        CHECK(market::recipe(c, kPerfume).empty());  // from the ground, finished
        CHECK(!market::recipe(c, kGlassware).empty());  // crafted
        CHECK(market::users_of(c, kResonators).empty());  // crystal and amber are mined
        CHECK(market::users_of(c, kEssences).empty());    // perfume and amber are mined
    }
}

TEST_CASE("the Lattice keeps two sectors off the mined luxuries (WLD-23)") {
    Config c = load_config_file(LATTICE_SOURCE_DIR "/configs/v1.toml");
    int lodes = 0, near = 0, all = 0;
    for (std::uint64_t seed = 1; seed <= 12; ++seed) {
        CAPTURE(seed);
        const World w = new_world(c, seed);
        for (const System& s : w.map.systems) {
            if (s.site != Site::Lode) continue;
            ++lodes;
            const Sector& l = w.map.sectors[at(s.sector)];
            for (const System& o : w.map.systems) {
                const Sector& q = w.map.sectors[at(o.sector)];
                if (std::hypot(q.x - l.x, q.y - l.y) > c.gen.lode_clear + 1e-6) continue;
                ++all;
                near += !o.fringe;
            }
        }
        // As many are on the network as without it.
        Config free = c;
        free.gen.lode_clear = 0;
        const World v = new_world(free, seed);
        const auto on = [](const World& x) { return std::count_if(x.map.systems.begin(), x.map.systems.end(), [](const System& s) { return !s.fringe; }); };
        CHECK(std::abs(on(w) - on(v)) <= 2);
    }
    CHECK(lodes > 24);
    CHECK(near * 50 <= all);  // one now and then has no other way round it
}

TEST_CASE("a planet off the Lattice has a lane from just inside its sector's edge, toward the nearest gate (WLD-26)") {
    Config c = load_config_file(LATTICE_SOURCE_DIR "/configs/v1.toml");
    c.gen.lane_edge = 0.08;
    c.gen.gate_lanes = c.gen.far_lanes = 1;  // everywhere that could have one
    int lanes = 0, without = 0;
    for (std::uint64_t seed = 1; seed <= 2; ++seed) {
        CAPTURE(seed);
        const World w = new_world(c, seed);
        std::vector<Id> mouth(w.planets.size(), kNone);
        for (Id n = 0; n < static_cast<Id>(w.map.nodes.size()); ++n) {
            const LatticeNode& m = w.map.nodes[at(n)];
            CHECK((m.kind == NodeKind::Mouth) == (m.planet != kNone));
            if (m.kind != NodeKind::Mouth) continue;
            REQUIRE(mouth[at(m.planet)] == kNone);
            mouth[at(m.planet)] = n;
            ++lanes;
            const Planet& p = w.planets[at(m.planet)];
            CHECK(p.fringe);
            CHECK(p.moon_of == kNone);
            CHECK(m.edges.empty());
            CHECK(m.group == kNone);
            // In its own sector, lane_edge of the way it runs short of the side.
            const Sector& s = w.map.sectors[at(p.sector)];
            const double far = std::hypot(m.x - p.x, m.y - p.y), ux = (m.x - p.x) / far, uy = (m.y - p.y) / far;
            const auto out = [&](double more) {
                double most = 0;
                for (int k = 0; k < 6; ++k) most = std::max(most, (m.x + ux * more - s.x) * std::cos(k * std::numbers::pi / 3) + (m.y + uy * more - s.y) * std::sin(k * std::numbers::pi / 3));
                return most;
            };
            CHECK(out(c.gen.lane_edge) == doctest::Approx(0.5));
            CHECK(out(0) < 0.5);
            // Toward a system with a gate, and none is in a nearer sector.
            double nearest = std::numeric_limits<double>::max(), aimed = nearest;
            for (const Group& g : w.map.groups) {
                if (g.node == kNone) continue;
                const System& y = w.map.systems[at(g.system)];
                const Sector& t = w.map.sectors[at(y.sector)];
                const double d = std::hypot(t.x - s.x, t.y - s.y);
                nearest = std::min(nearest, d);
                if (std::abs((y.x - p.x) * uy - (y.y - p.y) * ux) < 1e-9 && (y.x - p.x) * ux + (y.y - p.y) * uy > 0) aimed = std::min(aimed, d);
            }
            CHECK(aimed == doctest::Approx(nearest));
        }
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) without += w.planets[at(p)].fringe && w.planets[at(p)].moon_of == kNone && mouth[at(p)] == kNone;
        // A ship without a drive takes it, both ways, and a gate's own lane too (WLD-11); it never rides the Lattice.
        int taken = 0, gates = 0;
        for (Id a = 0; a < static_cast<Id>(w.planets.size()); a += 3) {
            for (Id b = 0; b < static_cast<Id>(w.planets.size()); b += 5) {
                if (a == b) continue;
                for (Id who : {kNone, kPirates}) {
                    const std::vector<Leg> legs = move::plan(w, who, a, b, nullptr, false);
                    REQUIRE(!legs.empty());
                    CHECK(legs.back().to_planet == b);
                    double days = 0;
                    for (const Leg& l : legs) {
                        CHECK(l.kind != LegKind::Lattice);
                        if (l.kind == LegKind::Boost) (w.map.nodes[at(l.gate)].kind == NodeKind::Mouth ? taken : gates)++;
                        days += l.kind == LegKind::Hop     ? c.travel.hop_days
                                : l.kind == LegKind::Boost ? std::hypot(l.x1 - l.x0, l.y1 - l.y0) / c.travel.boost_speed
                                                           : std::hypot(l.x1 - l.x0, l.y1 - l.y0) / c.travel.space_speed;
                    }
                    CHECK(days == doctest::Approx(w.derived.travel(a, b, false)));
                }
            }
        }
        CHECK(taken > 100);
        CHECK(gates > 100);
    }
    CHECK(lanes > 80);
    CHECK(without * 10 < lanes);  // those that stand by that edge already
}

TEST_CASE("not everywhere that could have a hop lane has one, and the world is otherwise the same (WLD-26)") {
    Config all = v1_size();
    all.gen.lane_edge = 0.08;
    Config some = all;
    some.gen.gate_lanes = 0.6, some.gen.far_lanes = 0.4;
    // Lanes at gates, out to planets off the Lattice, and between planets on it and off it.
    struct Count {
        int gate = 0, mouth = 0, on = 0, off = 0;
    };
    const auto count = [](const World& w, Count& n) {
        for (const Group& g : w.map.groups) {
            CHECK((g.node != kNone || g.lanes.empty()));
            for (Id p : g.lanes) {
                const Planet& planet = w.planets[at(p)];
                CHECK(std::find(g.planets.begin(), g.planets.end(), p) != g.planets.end());
                // A moon goes by its planet's.
                if (planet.moon_of != kNone) CHECK(std::find(g.lanes.begin(), g.lanes.end(), planet.moon_of) != g.lanes.end());
                else ++n.gate;
            }
        }
        for (const LatticeNode& m : w.map.nodes) n.mouth += m.kind == NodeKind::Mouth;
        for (const HopLane& h : w.map.hop_lanes) {
            if (w.planets[at(h.a)].moon_of != kNone || w.planets[at(h.b)].moon_of != kNone) continue;
            ++(w.map.groups[at(w.planets[at(h.a)].group)].node != kNone ? n.on : n.off);
        }
    };
    Count a, b;
    for (std::uint64_t seed = 1; seed <= 6; ++seed) {
        CAPTURE(seed);
        const World w = new_world(all, seed), v = new_world(some, seed);
        count(w, a), count(v, b);
        REQUIRE(w.planets.size() == v.planets.size());
        for (std::size_t p = 0; p < w.planets.size(); ++p) {
            CHECK(w.planets[p].x == v.planets[p].x);
            CHECK(w.planets[p].population == v.planets[p].population);
        }
    }
    CHECK(static_cast<double>(b.gate + b.on) / (a.gate + a.on) == doctest::Approx(0.6).epsilon(0.12));
    CHECK(static_cast<double>(b.mouth + b.off) / (a.mouth + a.off) == doctest::Approx(0.4).epsilon(0.15));
}

TEST_CASE("enclaves sit alone at the edge, each with its luxury mined only beside it, and the remote planets are no one's (WLD-23, WLD-24)") {
    Config c = v1_size();
    c.gen.regions = 5;
    c.gen.enclaves = 3;
    c.gen.remotes = 3;
    c.gen.independent_share = 0;
    c.gen.mixed_share = 0.4;
    int mixed = 0;
    for (std::uint64_t seed = 1; seed <= 12; ++seed) {
        CAPTURE(seed);
        const World w = new_world(c, seed);
        const Map& m = w.map;
        std::vector<int> planets(3, 0);
        std::vector<Good> luxury(3, kGoodCount);
        for (const System& s : m.systems) {
            std::vector<Id> cultures;
            for (Id p : s.planets) cultures.push_back(w.planets[at(p)].region);
            std::sort(cultures.begin(), cultures.end());
            mixed += std::unique(cultures.begin(), cultures.end()) - cultures.begin() > 1;
            if (s.site == Site::Ordinary) continue;
            CHECK(s.fringe);
            for (Id n : gen::neighbours(m, s.sector)) {
                if (s.site == Site::Lode || m.sectors[at(n)].system == kNone) continue;
                const System& o = m.systems[at(m.sectors[at(n)].system)];  // only the rest of the same enclave
                CHECK((s.site == Site::Enclave && o.site == Site::Enclave && o.enclave == s.enclave));
            }
            for (Id p : s.planets) {
                const Planet& q = w.planets[at(p)];
                CHECK(q.pirate == (s.site == Site::Enclave));
                CHECK((q.liege == kNone) == (s.site != Site::Lode));
                if (s.site == Site::Lode) {
                    CHECK(market::mined(c, q.makes[0]));
                    luxury[at(s.enclave)] = q.makes[0];
                }
            }
            if (s.site == Site::Enclave) planets[at(s.enclave)] += static_cast<int>(s.planets.size());
        }
        for (Id k = 0; k < 3; ++k) {
            CHECK(planets[at(k)] >= c.gen.enclave_min);
            CHECK(planets[at(k)] <= c.gen.enclave_max);
            REQUIRE(luxury[at(k)] != kGoodCount);
            for (const Planet& p : w.planets) {
                const System& s = m.systems[at(p.system)];
                if (market::slot_of(p, luxury[at(k)]) >= 0) CHECK((s.site == Site::Lode && s.enclave == k));
            }
        }
        // No one beyond the lodes mines a luxury. One or two of the remotes keep all their people,
        // and dig up a raw at their best for others to refine (WLD-24).
        for (const Planet& p : w.planets) {
            if (market::mined(c, p.makes[0])) CHECK(m.systems[at(p.system)].site == Site::Lode);
        }
        Config none = c;
        none.gen.remote_rich = 0;
        const World poor = new_world(none, seed);
        int rich = 0;
        for (std::size_t p = 0; p < w.planets.size(); ++p) {
            if (m.systems[at(w.planets[p].system)].site != Site::Remote || w.planets[p].population < 2 * poor.planets[p].population) continue;
            ++rich;
            CHECK(kind_of(w.planets[p].makes[0]) == GoodKind::Raw);
            CHECK(w.planets[p].tiers[0] == kHigh);
        }
        CHECK(rich >= 1);
        CHECK(rich <= 2);
        // Everyone else starts in a faction.
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
            const bool seat = std::find(m.seats.begin(), m.seats.end(), p) != m.seats.end();
            if (m.systems[at(w.planets[at(p)].system)].site == Site::Ordinary && !seat) CHECK(w.planets[at(p)].liege != kNone);
        }
    }
    CHECK(mixed > 12);  // some systems hold two cultures (WLD-16)
}

TEST_CASE("every sector is the core's, a culture's or a gap's, and the screen is told which (WLD-27, FAC-13)") {
    const Config c = load_config_file(LATTICE_SOURCE_DIR "/configs/v1.toml");
    for (const std::uint64_t seed : {1, 2, 3}) {
        const World w = new_world(c, seed);
        const Id common = gen::common_region(w);
        std::array<int, 5> count{};  // a gap, the core, and the three
        for (Id s = 0; s < static_cast<Id>(w.map.sectors.size()); ++s) {
            const int whose = stage::sector_culture(w, s);
            REQUIRE(whose >= -1);
            REQUIRE(whose <= 3);
            ++count[static_cast<std::size_t>(whose + 1)];
            const Id region = w.map.sectors[static_cast<std::size_t>(s)].region;
            CHECK((whose >= 1) == (region != common));
            if (whose >= 1) CHECK(whose == 1 + region);
        }
        for (const int n : count) CHECK(n > 0);
        // The Authority's own planets are the ones in the core, and everyone in a culture's space builds that culture's ships.
        int core = 0;
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
            const int here = stage::sector_culture(w, w.planets[static_cast<std::size_t>(p)].sector);
            CHECK(stage::authority_planet(w, p) == (here == 0));
            CHECK(stage::planet_culture(w, p) == std::max(here, 0));
            core += here == 0;
        }
        CHECK(core >= c.gen.core_planets);
    }
    // Without the layout it's nobody's, and everyone builds the Authority's.
    const World plain = new_world(Config{}, 1);
    for (Id s = 0; s < static_cast<Id>(plain.map.sectors.size()); ++s) CHECK(stage::sector_culture(plain, s) == -1);
    for (Id p = 0; p < static_cast<Id>(plain.planets.size()); ++p) {
        CHECK(stage::planet_culture(plain, p) == 0);
        CHECK_FALSE(stage::authority_planet(plain, p));
    }
}

TEST_CASE("a sector's people are all its culture's deep in its space, fewer toward the edge, and in a band along a border no culture's by half (WLD-28)") {
    Config c = load_config_file(LATTICE_SOURCE_DIR "/configs/v1.toml");
    c.chars.target = 0;
    REQUIRE(c.ship.stock_border > 0);
    REQUIRE(c.ship.stock_border < 1);
    const auto sum = [](const gen::CultureShares& s) { return std::accumulate(s.begin(), s.end(), 0.0); };
    for (const std::uint64_t seed : {1, 2, 3}) {
        CAPTURE(seed);
        const World w = new_world(c, seed);
        const auto streams = w.rng;
        int whole = 0, mixed = 0, none = 0, planets_none = 0, planets_mixed = 0, none_at_home = 0;
        for (Id s = 0; s < static_cast<Id>(w.map.sectors.size()); ++s) {
            CAPTURE(s);
            const gen::CultureShares who = stage::sector_shares(w, s);
            CHECK(who == gen::culture_shares(w, s));  // what the world keeps is what the map gives
            const int own = stage::sector_culture(w, s), most = stage::sector_people(w, s);
            CHECK(most == gen::majority(who));
            for (const double share : who) {
                CHECK(share >= 0);
                CHECK(share <= 1);
            }
            // Someone reaches every sector of these worlds, so they add up to 1.
            CHECK(sum(who) == doctest::Approx(1));
            if (own >= 0) {
                // In a culture's own space, and in the core, its people are the most there are, and it's all of them where nobody else is near.
                const double mine = who[static_cast<std::size_t>(own)];
                for (const double share : who) CHECK(share <= mine);
                mine == 1 ? ++whole : ++mixed;
                if (mine >= 0.5 && std::count(who.begin(), who.end(), mine) == 1) CHECK(most == own);
            }
            // The Authority's core is the Authority's all through: the band is between cultures.
            if (own == 0) CHECK(most == 0);
            // Half or more, and more than anyone else: or none.
            if (most >= 0) {
                CHECK(who[static_cast<std::size_t>(most)] >= 0.5);
                for (std::size_t k = 0; k < who.size(); ++k) CHECK((static_cast<int>(k) == most || who[k] < who[static_cast<std::size_t>(most)]));
            } else {
                for (const double share : who) CHECK((share < 0.5 || std::count(who.begin(), who.end(), share) > 1));
                ++none;
                // That's by a border and nowhere else: two of them have space within a couple of sectors.
                int near = 0;
                const Sector& here = w.map.sectors[static_cast<std::size_t>(s)];
                for (int k = 0; k <= kShipCultureCount; ++k) {
                    bool found = false;
                    for (Id t = 0; t < static_cast<Id>(w.map.sectors.size()) && !found; ++t) {
                        const Sector& there = w.map.sectors[static_cast<std::size_t>(t)];
                        found = stage::sector_culture(w, t) == k && std::hypot(there.x - here.x, there.y - here.y) <= 0.5 * c.gen.border_band_edge + 1.6;
                    }
                    near += found;
                }
                CHECK(near >= 2);
            }
        }
        CHECK(whole > 0);  // deep in a culture's space,
        CHECK(mixed > 0);  // toward its edge,
        CHECK(none > 0);   // and on a border
        for (const Planet& p : w.planets) {
            const gen::CultureShares who = stage::sector_shares(w, p.sector);
            planets_none += gen::majority(who) < 0;
            none_at_home += gen::majority(who) < 0 && stage::sector_culture(w, p.sector) > 0;
            planets_mixed += *std::max_element(who.begin(), who.end()) < 1;
        }
        CHECK(planets_none > 0);
        CHECK(planets_mixed > planets_none);
        CHECK(planets_mixed < static_cast<int>(w.planets.size()));
        MESSAGE("seed ", seed, ": sectors whole ", whole, ", mixed ", mixed, ", of no culture ", none, "; planets of no culture ", planets_none, " (", none_at_home,
                " of them in a culture's own space), mixed ", planets_mixed, " of ", w.planets.size());
        for (std::size_t i = 0; i < w.rng.streams.size(); ++i) CHECK(w.rng.streams[i].state() == streams.streams[i].state());  // no draws
    }
    // With nobody over a border, a culture's space and the core are all their own, and a gap is nobody's at all.
    c.ship.stock_border = 0;
    const World apart = new_world(c, 1);
    for (Id s = 0; s < static_cast<Id>(apart.map.sectors.size()); ++s) {
        const gen::CultureShares who = stage::sector_shares(apart, s);
        const int own = stage::sector_culture(apart, s);
        CHECK(stage::sector_people(apart, s) == own);
        CHECK(sum(who) == (own >= 0 ? 1 : 0));
        if (own >= 0) CHECK(who[static_cast<std::size_t>(own)] == 1);
    }
    // And without the layout everyone is the Authority's, as their ships are.
    const World plain = new_world(Config{}, 1);
    for (Id s = 0; s < static_cast<Id>(plain.map.sectors.size()); ++s) {
        CHECK(stage::sector_shares(plain, s) == gen::CultureShares{1, 0, 0, 0});
        CHECK(stage::sector_people(plain, s) == 0);
    }
}

TEST_CASE("the cultures lie apart round the Authority's core, two factions in each, and the only road between two goes through it (WLD-27, GEN-2, GEN-8)") {
    Config c = load_config_file(LATTICE_SOURCE_DIR "/configs/v1.toml");
    c.chars.target = 0;
    REQUIRE(c.gen.cultures == 3);
    for (std::uint64_t seed = 1; seed <= 12; ++seed) {
        CAPTURE(seed);
        const World w = new_world(c, seed);
        const Map& m = w.map;
        const Id common = gen::common_region(w);
        REQUIRE(common == 3);
        REQUIRE(m.regions.size() == 4);

        // Every culture has room, and none touches another.
        std::vector<int> sectors(4, 0);
        for (Id s = 0; s < static_cast<Id>(m.sectors.size()); ++s) {
            const Id r = m.sectors[at(s)].region;
            ++sectors[at(r)];
            for (Id n : gen::neighbours(m, s)) CHECK((r == common || m.sectors[at(n)].region == common || m.sectors[at(n)].region == r));
        }
        for (Id r = 0; r < common; ++r) {  // and each is all of a piece
            CHECK(sectors[at(r)] >= 20);
            std::set<Id> seen{m.regions[at(r)].seed_sector};
            std::deque<Id> queue{m.regions[at(r)].seed_sector};
            REQUIRE(m.sectors[at(queue.front())].region == r);
            while (!queue.empty()) {
                const Id s = queue.front();
                queue.pop_front();
                for (Id n : gen::neighbours(m, s)) {
                    if (m.sectors[at(n)].region == r && seen.insert(n).second) queue.push_back(n);
                }
            }
            CHECK(static_cast<int>(seen.size()) == sectors[at(r)]);
        }
        CHECK(sectors[at(common)] >= 8);

        // Who lives where: a planet is of its sector's culture; each culture has its lode, at its outer edge; the gaps hold only
        // independents and pirates, and the core only planets on the network.
        std::vector<int> lodes(3, 0), people(4, 0);
        int enclaves = 0, independents = 0, core = 0;
        for (const System& s : m.systems) {
            const Sector& sec = m.sectors[at(s.sector)];
            for (Id p : s.planets) CHECK(w.planets[at(p)].region == sec.region);
            const int edge = std::min({sec.col, m.width - 1 - sec.col, sec.row, m.height - 1 - sec.row});
            if (s.site == Site::Lode) {
                REQUIRE(sec.region < common);
                CHECK(s.enclave == sec.region);
                CHECK(edge <= 1);
                ++lodes[at(sec.region)];
            }
            if (s.site == Site::Enclave) {
                CHECK(edge == 0);
                enclaves += s.enclave >= common;  // those at the gaps' ends; the others are beside a lode, and small
                if (s.enclave < common) CHECK(static_cast<std::int64_t>(s.planets.size()) <= c.gen.lode_pirates);
            }
            if (s.site == Site::Remote) {
                CHECK(sec.region == common);
                CHECK(s.fringe);
                ++independents;
            }
            if (s.site == Site::Ordinary) people[at(sec.region)] += static_cast<int>(s.planets.size());
            if (s.site == Site::Ordinary && sec.region == common) {
                CHECK(!s.fringe);
                ++core;
            }
        }
        for (int n : lodes) CHECK(n == 1);
        CHECK(enclaves >= 3);
        CHECK(independents >= 2);
        CHECK(core >= 2);
        CHECK(people[at(common)] >= c.gen.core_planets);
        for (Id r = 0; r < common; ++r) CHECK(people[at(r)] >= 20);

        // The Lattice is one network, and without the stops in the common region no culture's part of it reaches another's.
        const auto reach = [&](Id from, bool through_common) {
            std::vector<bool> seen(m.nodes.size(), false);
            std::deque<Id> queue{from};
            seen[at(from)] = true;
            while (!queue.empty()) {
                const Id u = queue.front();
                queue.pop_front();
                for (Id e : m.nodes[at(u)].edges) {
                    const Id v = m.edges[at(e)].a == u ? m.edges[at(e)].b : m.edges[at(e)].a;
                    if (seen[at(v)]) continue;
                    if (!through_common && m.sectors[at(gen::sector_at(m, m.nodes[at(v)].x, m.nodes[at(v)].y))].region == common) continue;
                    seen[at(v)] = true;
                    queue.push_back(v);
                }
            }
            return seen;
        };
        std::vector<Id> first(4, kNone);
        for (const Group& g : m.groups) {
            if (g.node == kNone) continue;
            const Id r = w.planets[at(g.holder)].region;
            if (first[at(r)] == kNone) first[at(r)] = g.node;
        }
        for (Id r = 0; r <= common; ++r) REQUIRE(first[at(r)] != kNone);
        const std::vector<bool> all = reach(first[0], true);
        for (const Group& g : m.groups) {
            if (g.node != kNone) CHECK(all[at(g.node)]);
        }
        for (Id r = 0; r < common; ++r) {
            const std::vector<bool> home = reach(first[at(r)], false);
            for (const Group& g : m.groups) {
                if (g.node != kNone && w.planets[at(g.holder)].region != r) CHECK(!home[at(g.node)]);
            }
        }

        // Two seats in each culture, and the Authority's in the core, the last. Nobody starts under a seat of another region,
        // and only the pirates and the independents are no one's.
        REQUIRE(m.seats.size() == 7);
        std::vector<int> seats(4, 0);
        for (Id s : m.seats) ++seats[at(w.planets[at(s)].region)];
        for (Id r = 0; r < common; ++r) CHECK(seats[at(r)] == 2);
        CHECK(w.planets[at(m.seats.back())].region == common);
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
            const Site site = m.systems[at(w.planets[at(p)].system)].site;
            const Id root = fealty::root_of(w, p);
            if (site == Site::Enclave || site == Site::Remote) {
                CHECK(root == p);
                continue;
            }
            CHECK(std::find(m.seats.begin(), m.seats.end(), root) != m.seats.end());
            CHECK(w.planets[at(root)].region == w.planets[at(p)].region);
        }
    }
}

TEST_CASE("without gen.cultures the layout is as it was: regions grown from seeds, with no common region (GEN-2)") {
    const World w = new_world(v1_size(), 3);
    CHECK(gen::common_region(w) == kNone);
    CHECK(w.map.regions.size() == 6);
    CHECK(w.map.seats.size() == 6);
}

TEST_CASE("about one system in gen.fringe_share is off the network (GEN-3)") {
    std::size_t systems = 0, fringe = 0;
    for (std::uint64_t seed = 1; seed <= 12; ++seed) {
        const World w = new_world(v1_size(), seed);
        for (const System& s : w.map.systems) fringe += s.fringe, ++systems;
    }
    const double share = static_cast<double>(fringe) / static_cast<double>(systems);
    CHECK(share > 0.10);
    CHECK(share < 0.20);
}

TEST_CASE("the v1 world has many small systems, and many of them off the Lattice, in factions like any other (GEN-1, GEN-3, WLD-6)") {
    std::size_t systems = 0, off = 0, single = 0;
    for (std::uint64_t seed = 1; seed <= 6; ++seed) {
        CAPTURE(seed);
        Config c = load_config_file(LATTICE_SOURCE_DIR "/configs/v1.toml");
        c.chars.target = 0;
        const World w = new_world(c, seed);
        for (const System& s : w.map.systems) {
            ++systems;
            CHECK(static_cast<std::int64_t>(s.planets.size()) <= c.gen.max_bodies);
            const auto planets = std::count_if(s.planets.begin(), s.planets.end(), [&](Id p) { return w.planets[at(p)].moon_of == kNone; });
            single += planets == 1;
            if (!s.fringe || s.site != Site::Ordinary) continue;
            ++off;
            for (Id p : s.planets) CHECK((w.planets[at(p)].liege != kNone && !w.planets[at(p)].pirate));
        }
    }
    CHECK(systems > 6 * 48);  // of 150 sectors
    CHECK(off > 6 * 12);
    CHECK(2 * single > systems);
}

TEST_CASE("the Lattice is faster than open space (TIM-4)") {
    const World w = new_world(v1_size(), 3);
    // Two interchanges far apart: the reference trip uses the network.
    const Group* far_a = nullptr;
    const Group* far_b = nullptr;
    double best = 0;
    for (const Group& a : w.map.groups) {
        for (const Group& b : w.map.groups) {
            if (a.node == kNone || b.node == kNone) continue;
            const Planet& pa = w.planets[at(a.holder)];
            const Planet& pb = w.planets[at(b.holder)];
            const double d = std::hypot(pa.x - pb.x, pa.y - pb.y);
            if (d > best) best = d, far_a = &a, far_b = &b;
        }
    }
    REQUIRE(far_a);
    const double open_space = best / w.config.travel.space_speed;
    CHECK(w.derived.travel(far_a->holder, far_b->holder) < open_space / 3);
}

TEST_CASE("the same seed gives the same map; another seed a different one") {
    CHECK(state_hash(new_world(Config{}, 9)) == state_hash(new_world(Config{}, 9)));
    CHECK(state_hash(new_world(Config{}, 9)) != state_hash(new_world(Config{}, 10)));
}

TEST_CASE("a region too small for the producer guarantee doesn't hang generation") {
    Config c;
    c.gen.planets = 4;
    c.gen.regions = 3;
    c.gen.min_producers = 3;
    const World w = new_world(c, 1);
    CHECK(!w.planets.empty());
}

TEST_CASE("the tiers share the people by their weights, the fringe's extractors counted, and every region has all three (PRD-17, GEN-6)") {
    for (std::uint64_t seed = 1; seed <= 20; ++seed) {
        CAPTURE(seed);
        const World w = new_world(v1_size(), seed);
        std::array<double, 3> people{};
        double all = 0, largest = 0;
        std::map<Id, std::set<Role>> roles;
        std::map<Id, int> network;
        for (const Planet& p : w.planets) {
            people[static_cast<std::size_t>(p.role)] += p.population;
            all += p.population;
            largest = std::max(largest, p.population);
            if (p.fringe) continue;
            roles[p.region].insert(p.role);
            ++network[p.region];
        }
        // Dealt a planet at a time, so each is within about a planet of its share.
        const auto& g = w.config.gen;
        const std::array<double, 3> weight{g.role_extract, g.role_refine, g.role_make};
        const double total = weight[0] + weight[1] + weight[2];
        for (std::size_t r = 0; r < 3; ++r) CHECK(std::abs(people[r] - all * weight[r] / total) <= 1.5 * largest);
        for (const auto& [region, n] : network) {
            if (n >= 3) CHECK(roles[region].size() == 3);
        }
    }
}
