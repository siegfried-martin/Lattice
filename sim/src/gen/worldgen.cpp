#include "gen/worldgen.hpp"

#include "chars/ships.hpp"
#include "politics/civil.hpp"
#include "lattice/market.hpp"
#include "politics/fealty.hpp"

#include <algorithm>
#include <cmath>
#include <deque>
#include <limits>
#include <numbers>
#include <numeric>

namespace lattice::gen {

namespace {

constexpr double kOrbit = 0.0625, kMoonOrbit = 0.015;  // between a system's planets, and a planet's moons, sector widths

constexpr double kLeastLane = 0.12;  // a planet nearer the edge than this has no lane there, sector widths

double dist(double ax, double ay, double bx, double by) { return std::hypot(ax - bx, ay - by); }

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// ---- GEN-1, GEN-2: sectors and regions ----

void make_sectors(Map& m) {
    const double row_height = std::sqrt(3.0) / 2;
    for (std::int32_t row = 0; row < m.height; ++row) {
        for (std::int32_t col = 0; col < m.width; ++col) {
            Sector s;
            s.col = col;
            s.row = row;
            s.x = col + 0.5 * (row & 1);
            s.y = row * row_height;
            m.sectors.push_back(s);
        }
    }
}

// The culture layout (WLD-27) while the world is made: what's the core, and which gap a sector is in.
struct Shape {
    double cx = 0, cy = 0;      // the middle of the map
    std::vector<double> lines;  // the way each gap runs from the middle, radians; none without the layout
    std::vector<Id> gap;        // by sector: the gap it's in, or kNone
    std::vector<bool> core;     // by sector

    bool on() const { return !lines.empty(); }
    double out(const Sector& s) const { return dist(s.x, s.y, cx, cy); }
    // How far a sector is off a gap's line: a great way, if it's on the other side of the middle.
    double off(const Sector& s, Id gap_line) const {
        const double a = std::atan2(s.y - cy, s.x - cx) - lines[static_cast<std::size_t>(gap_line)];
        return std::cos(a) > 0 ? out(s) * std::abs(std::sin(a)) : std::numeric_limits<double>::max();
    }
};

// The cultures round the Authority's core (WLD-27, GEN-2): the core is what's within gen.core_radius of the map's middle. A
// line runs out from the middle between each two cultures, turned by chance and a little off an even share, and what's within
// half gen.gap_width of one is a gap. The core and the gaps are the common region, the last; culture k lies between lines k
// and k + 1. No two cultures touch.
void lay_out_cultures(World& w, Shape& shape) {
    Map& m = w.map;
    Rng& rng = w.rng[Stream::WorldGen];
    const auto& g = w.config.gen;
    const auto cultures = static_cast<Id>(g.cultures);
    const double full = 2 * std::numbers::pi;
    for (const Sector& s : m.sectors) shape.cx += s.x, shape.cy += s.y;
    shape.cx /= static_cast<double>(m.sectors.size());
    shape.cy /= static_cast<double>(m.sectors.size());
    const double turn = rng.uniform(0, full), wander = g.gap_wander * std::numbers::pi / 180;
    for (Id k = 0; k < cultures; ++k) shape.lines.push_back(turn + full * k / cultures + rng.uniform(-wander, wander));
    shape.gap.assign(m.sectors.size(), kNone);
    shape.core.assign(m.sectors.size(), false);
    m.regions.resize(at(cultures) + 1);
    const auto round = [&](double a) {
        a = std::fmod(a, full);
        return a < 0 ? a + full : a;
    };
    for (Id s = 0; s < static_cast<Id>(m.sectors.size()); ++s) {
        Sector& sec = m.sectors[at(s)];
        sec.region = cultures;
        if (shape.out(sec) <= g.core_radius) {
            shape.core[at(s)] = true;
            continue;
        }
        for (Id k = 0; k < cultures; ++k) {
            if (shape.off(sec, k) < g.gap_width / 2) shape.gap[at(s)] = k;
        }
        if (shape.gap[at(s)] != kNone) continue;
        const double a = std::atan2(sec.y - shape.cy, sec.x - shape.cx);
        for (Id k = 0; k < cultures; ++k) {
            const double wide = cultures == 1 ? full : round(shape.lines[at((k + 1) % cultures)] - shape.lines[at(k)]);
            if (round(a - shape.lines[at(k)]) < wide) sec.region = k;
        }
    }
    // Each region's seed is the sector nearest its middle.
    for (Id r = 0; r <= cultures; ++r) {
        double x = 0, y = 0, count = 0;
        for (const Sector& sec : m.sectors) {
            if (sec.region == r) x += sec.x, y += sec.y, ++count;
        }
        double nearest = std::numeric_limits<double>::max();
        for (Id s = 0; count > 0 && s < static_cast<Id>(m.sectors.size()); ++s) {
            const Sector& sec = m.sectors[at(s)];
            const double d = dist(sec.x, sec.y, x / count, y / count);
            if (sec.region == r && d < nearest) nearest = d, m.regions[at(r)].seed_sector = s;
        }
    }
}

// One seed sector per region, spread far apart (farthest-point sampling), then a
// breadth-first fill taking turns, so regions come out compact and about equal. Or, with gen.cultures, the culture layout.
void make_regions(World& w, Shape& shape) {
    Map& m = w.map;
    Rng& rng = w.rng[Stream::WorldGen];
    const auto sector_count = static_cast<Id>(m.sectors.size());
    const auto region_count = static_cast<Id>(w.config.gen.regions);
    if (w.config.gen.cultures > 0) {
        lay_out_cultures(w, shape);
    } else {
        std::vector<Id> seeds{static_cast<Id>(rng.uniform_int(0, sector_count - 1))};
        while (static_cast<Id>(seeds.size()) < region_count) {
            Id best = kNone;
            double best_d = -1;
            for (Id s = 0; s < sector_count; ++s) {
                double d = std::numeric_limits<double>::max();
                for (Id seed : seeds) d = std::min(d, dist(m.sectors[at(s)].x, m.sectors[at(s)].y, m.sectors[at(seed)].x, m.sectors[at(seed)].y));
                if (d > best_d) best_d = d, best = s;
            }
            seeds.push_back(best);
        }

        std::vector<std::deque<Id>> frontier(at(region_count));
        auto claim = [&](Id s, Id r) {
            m.sectors[at(s)].region = r;
            std::vector<Id> next = neighbours(m, s);
            rng.shuffle(next);
            for (Id n : next) {
                if (m.sectors[at(n)].region == kNone) frontier[at(r)].push_back(n);
            }
        };
        m.regions.resize(at(region_count));
        for (Id r = 0; r < region_count; ++r) {
            m.regions[at(r)].seed_sector = seeds[at(r)];
            claim(seeds[at(r)], r);
        }
        Id claimed = region_count;
        while (claimed < sector_count) {
            bool any = false;
            for (Id r = 0; r < region_count && claimed < sector_count; ++r) {
                auto& f = frontier[at(r)];
                while (!f.empty() && m.sectors[at(f.front())].region != kNone) f.pop_front();
                if (f.empty()) continue;
                const Id s = f.front();
                f.pop_front();
                claim(s, r);
                ++claimed;
                any = true;
            }
            if (!any) break;  // can't happen on a connected grid
        }
    }

    // Production weights (GEN-6): every lawful good near 1, one favoured life-support good
    // higher, so neighbouring planets tend to share strengths (PRD-7).
    const auto& g = w.config.gen;
    for (Region& region : m.regions) {
        for (double& weight : region.weights) weight = 1 + g.weight_spread * rng.uniform(-1, 1);
        region.weights[kLifeSupport[at(static_cast<Id>(rng.uniform_int(0, static_cast<std::int64_t>(kLifeSupport.size()) - 1)))]] *= g.favour_mult;
        region.pop_scale = std::exp(g.region_pop_spread * rng.normal());
    }
    // Raws are regional (supply-chain round; luxuries were before): each regional raw has
    // gen.home_regions homes, given to the regions with the fewest so far so each is home
    // to about as many; away from home a raw's weight is x gen.away.
    const Id homelands = shape.on() ? region_count - 1 : region_count;  // the common region is home to none (WLD-27)
    const auto homes = std::min<std::int64_t>(g.home_regions, homelands);
    std::vector<int> taken(at(region_count), 0);
    for (Good raw : kRaws) {
        std::vector<std::pair<double, Id>> order;
        for (Id r = 0; r < homelands; ++r) order.emplace_back(taken[at(r)] + rng.uniform(0, 0.5), r);
        std::sort(order.begin(), order.end());
        for (std::int64_t k = 0; k < homes; ++k) {
            const Id r = order[at(static_cast<Id>(k))].second;
            m.regions[at(r)].home[raw] = true;
            ++taken[at(r)];
        }
        for (Region& region : m.regions) region.weights[raw] *= region.home[raw] ? g.favour_mult : g.away;
    }
}

// ---- GEN-3: systems and planets ----

Id add_planet(World& w, Id system, double x, double y, Id moon_of) {
    const auto& g = w.config.gen;
    Rng& rng = w.rng[Stream::WorldGen];
    const System& sys = w.map.systems[at(system)];
    Planet p;
    p.sector = sys.sector;
    p.region = w.map.sectors[at(sys.sector)].region;
    p.system = system;
    p.moon_of = moon_of;
    p.x = x;
    p.y = y;
    p.population = g.pop_median * w.map.regions[at(p.region)].pop_scale * std::exp(g.pop_spread * rng.normal()) *
                   (moon_of == kNone ? 1.0 : g.moon_pop);
    p.happiness = g.start_happiness;
    p.order = w.config.civil.base;
    p.productivity = civil::output(w.config, p, p.order);
    // PRD-3: the governor's risk tolerance (CHR-4, char.risk_dist uniform 0-1) sets the
    // growth factor. There are no governors before MS-4, so the planet draws it.
    p.growth_factor = w.config.pop.growth_factor_min +
                      rng.uniform01() * (w.config.pop.growth_factor_max - w.config.pop.growth_factor_min);
    w.planets.push_back(p);
    const auto id = static_cast<Id>(w.planets.size() - 1);
    w.map.systems[at(system)].planets.push_back(id);
    return id;
}

// A new system near the middle of a sector.
Id add_system(World& w, Id sector, Site site = Site::Ordinary, Id enclave = kNone) {
    Map& m = w.map;
    Rng& rng = w.rng[Stream::WorldGen];
    const Sector& sec = m.sectors[at(sector)];
    System sys;
    sys.sector = sector;
    sys.site = site;
    sys.enclave = enclave;
    const double r = 0.25 * std::sqrt(rng.uniform01()), a = rng.uniform(0, 2 * std::numbers::pi);
    sys.x = sec.x + r * std::cos(a);
    sys.y = sec.y + r * std::sin(a);
    m.systems.push_back(sys);
    const auto system = static_cast<Id>(m.systems.size() - 1);
    m.sectors[at(sector)].system = system;
    return system;
}

// The enclaves, their lodes and the remote planets (WLD-23, WLD-24), before anything else so
// each keeps its ring of blank sectors. Marks in `taken` the sectors nothing else may use;
// returns the planets placed in each region.
std::vector<std::int64_t> make_sites(World& w, std::vector<bool>& taken, const Shape& shape) {
    Map& m = w.map;
    Rng& rng = w.rng[Stream::WorldGen];
    const auto& g = w.config.gen;
    std::vector<std::int64_t> bodies(m.regions.size(), 0);
    std::vector<bool> used(m.sectors.size(), false);  // a site is there
    const auto count = static_cast<Id>(m.sectors.size());
    const auto edge = [&](Id s) {
        const Sector& c = m.sectors[at(s)];
        return std::min({c.col, m.width - 1 - c.col, c.row, m.height - 1 - c.row});
    };
    const auto apart = [&](Id a, Id b) { return dist(m.sectors[at(a)].x, m.sectors[at(a)].y, m.sectors[at(b)].x, m.sectors[at(b)].y); };
    // Free, with nothing in or beside it.
    const auto clear = [&](Id s) {
        if (taken[at(s)]) return false;
        for (Id n : neighbours(m, s)) {
            if (used[at(n)]) return false;
        }
        return true;
    };
    const auto place = [&](Id sector, Site site, Id enclave, std::int64_t planets) {
        const Id system = add_system(w, sector, site, enclave);
        for (std::int64_t i = 0; i < planets; ++i) {
            const double orbit = kOrbit * static_cast<double>(i + 1), angle = rng.uniform(0, 2 * std::numbers::pi);
            add_planet(w, system, m.systems[at(system)].x + orbit * std::cos(angle), m.systems[at(system)].y + orbit * std::sin(angle), kNone);
        }
        taken[at(sector)] = used[at(sector)] = true;
        bodies[at(m.sectors[at(sector)].region)] += planets;
        return system;
    };
    const auto ring = [&](Id sector) {
        for (Id n : neighbours(m, sector)) taken[at(n)] = true;
    };

    std::vector<Id> placed;  // the enclaves' and remotes' sectors, to keep the next ones away
    // The clear sector scoring highest: far from those placed, with some chance in it.
    const auto pick = [&](auto&& fits) {
        Id best = kNone;
        double best_score = -1;
        for (Id s = 0; s < count; ++s) {
            if (!clear(s) || !fits(s)) continue;
            double far = placed.empty() ? 1 : std::numeric_limits<double>::max();
            for (Id p : placed) far = std::min(far, apart(s, p));
            const double score = far * rng.uniform(0.6, 1);
            if (score > best_score) best_score = score, best = s;
        }
        return best;
    };
    // An enclave of so many planets at `home`, with its ring. Returns its sectors.
    const auto settle = [&](Id home, Id enclave, std::int64_t planets) {
        std::vector<Id> sectors{home};
        if (planets > 3) {  // two systems side by side, along the edge
            std::vector<Id> beside;
            for (Id n : neighbours(m, home)) {
                if (clear(n) && edge(n) == 0) beside.push_back(n);
            }
            if (!beside.empty()) sectors.push_back(beside[static_cast<std::size_t>(rng.uniform_int(0, static_cast<std::int64_t>(beside.size()) - 1))]);
        }
        for (std::size_t i = 0; i < sectors.size(); ++i) {
            const auto n = static_cast<std::int64_t>((static_cast<std::size_t>(planets) + sectors.size() - 1 - i) / sectors.size());
            place(sectors[i], Site::Enclave, enclave, n);
            placed.push_back(sectors[i]);
        }
        for (Id s : sectors) ring(s);
        return sectors;
    };
    if (shape.on()) {  // WLD-27
        const auto cultures = static_cast<Id>(g.cultures);
        // 1 for neighbours, 2 with one sector between them, 3 for any further.
        const auto steps = [&](Id a, Id b) {
            const auto next = neighbours(m, a);
            if (std::find(next.begin(), next.end(), b) != next.end()) return 1;
            for (Id n : next) {
                const auto far = neighbours(m, n);
                if (std::find(far.begin(), far.end(), b) != far.end()) return 2;
            }
            return 3;
        };
        // Each culture's lode, at its outer edge, and a few pirates one blank sector from it, on the edge itself (WLD-23).
        for (Id k = 0; k < cultures; ++k) {
            Id lode = kNone;
            double best = -1;
            for (Id s = 0; s < count; ++s) {
                if (!clear(s) || m.sectors[at(s)].region != k || edge(s) > 1) continue;
                const double score = shape.out(m.sectors[at(s)]) + rng.uniform(0, 1.5);
                if (score > best) best = score, lode = s;
            }
            if (lode == kNone) continue;  // no room at its edge
            place(lode, Site::Lode, k, rng.uniform_int(g.lode_min, g.lode_max));
            placed.push_back(lode);
            if (g.lode_pirates == 0) continue;
            Id den = kNone;
            best = -1;
            for (Id s = 0; s < count; ++s) {
                if (!clear(s) || edge(s) != 0 || shape.core[at(s)] || steps(lode, s) != 2) continue;
                const double score = (m.sectors[at(s)].region == k ? 1 : 0) + rng.uniform01();
                if (score > best) best = score, den = s;
            }
            if (den != kNone) settle(den, k, rng.uniform_int(1, g.lode_pirates));
        }
        // The enclaves, each at the outer end of a gap, and no lode of their own.
        for (Id k = 0; k < static_cast<Id>(g.enclaves); ++k) {
            Id home = kNone;
            double best = -std::numeric_limits<double>::max();
            for (Id s = 0; s < count; ++s) {
                if (!clear(s) || edge(s) != 0) continue;
                const double off = shape.off(m.sectors[at(s)], k % cultures);
                if (off > g.gap_width / 2 + 1) continue;
                const double score = shape.out(m.sectors[at(s)]) - 2 * off + rng.uniform(0, 0.5);
                if (score > best) best = score, home = s;
            }
            if (home != kNone) settle(home, cultures + k, rng.uniform_int(g.enclave_min, g.enclave_max));
        }
        // The independents, in the gaps between the core and the pirates (WLD-24).
        for (std::int64_t k = 0; k < g.remotes; ++k) {
            const Id s = pick([&](Id q) {  // not beside the core, which needs its sectors
                const auto next = neighbours(m, q);
                return shape.gap[at(q)] == static_cast<Id>(k) % cultures && std::none_of(next.begin(), next.end(), [&](Id n) { return shape.core[at(n)]; });
            });
            if (s == kNone) continue;
            place(s, Site::Remote, kNone, rng.uniform_int(1, g.gap_planets));
            placed.push_back(s);
            ring(s);
        }
        // Only the lawful count toward a culture's share of the planets, and nothing here toward the core's.
        std::fill(bodies.begin(), bodies.end(), 0);
        for (const System& sys : m.systems) {
            if (sys.site == Site::Lode) bodies[at(m.sectors[at(sys.sector)].region)] += static_cast<std::int64_t>(sys.planets.size());
        }
        return bodies;
    }
    for (Id k = 0; k < static_cast<Id>(g.enclaves); ++k) {
        const Id home = pick([&](Id s) { return edge(s) == 0; });
        if (home == kNone) break;  // no room: a small map holds fewer
        const std::vector<Id> sectors = settle(home, k, rng.uniform_int(g.enclave_min, g.enclave_max));
        // Its lode: just past the ring, on the side with more of the map behind it.
        Id lode = kNone;
        double best = -1;
        for (Id s = 0; s < count; ++s) {
            if (taken[at(s)]) continue;
            bool near = false;
            for (Id n : neighbours(m, s)) {
                for (Id e : sectors) {
                    const auto next = neighbours(m, e);
                    near = near || std::find(next.begin(), next.end(), n) != next.end();
                }
            }
            if (!near) continue;
            const double score = edge(s) + rng.uniform(0, 0.9);
            if (score > best) best = score, lode = s;
        }
        if (lode != kNone) place(lode, Site::Lode, k, rng.uniform_int(g.lode_min, g.lode_max));
    }
    for (std::int64_t k = 0; k < g.remotes; ++k) {
        const Id s = pick([&](Id q) { return edge(q) <= 1; });
        if (s == kNone) break;
        place(s, Site::Remote, kNone, 1);
        placed.push_back(s);
        ring(s);
    }
    return bodies;
}

// Systems go into sectors weighted by a smoothed random density, so some stretches are
// crowded and some empty. Regions take turns, the one with the fewest planets first, so
// every region has enough planets for GEN-6's producer guarantee.
void make_systems(World& w, const Shape& shape) {
    Map& m = w.map;
    Rng& rng = w.rng[Stream::WorldGen];
    const auto& g = w.config.gen;

    std::vector<double> raw(m.sectors.size());
    for (double& r : raw) r = rng.uniform01();
    std::vector<double> weight(m.sectors.size());
    for (Id s = 0; s < static_cast<Id>(m.sectors.size()); ++s) {
        double sum = raw[at(s)];
        const auto next = neighbours(m, s);
        for (Id n : next) sum += raw[at(n)];
        const double density = sum / static_cast<double>(next.size() + 1);
        weight[at(s)] = density * density * density + 1e-6;
    }

    std::vector<bool> taken(m.sectors.size(), false);
    std::vector<std::int64_t> bodies = make_sites(w, taken, shape);
    const Id common = common_region(w);
    std::vector<std::vector<Id>> free(m.regions.size());
    for (Id s = 0; s < static_cast<Id>(m.sectors.size()); ++s) {
        if (shape.on() && m.sectors[at(s)].region == common && !shape.core[at(s)]) continue;  // nobody else lives in a gap (WLD-27)
        if (!taken[at(s)]) free[at(m.sectors[at(s)].region)].push_back(s);
    }

    const std::vector<double> sizes(g.system_sizes.begin(), g.system_sizes.end());
    const bool even = std::all_of(sizes.begin(), sizes.end(), [&](double s) { return s == sizes[0]; });  // the draw development worlds have always had
    auto total = static_cast<std::int64_t>(w.planets.size());
    while (total < g.planets) {
        // The core has its planets first; then the cultures take turns.
        const bool short_of = common != kNone && bodies[at(common)] < g.core_planets;
        if (short_of && free[at(common)].empty()) {  // no sector left in it: one more planet where there are fewest
            Id least = kNone;
            std::int64_t fewest = 4;
            for (Id i = 0; i < static_cast<Id>(m.systems.size()); ++i) {
                const System& sys = m.systems[at(i)];
                if (sys.site != Site::Ordinary || m.sectors[at(sys.sector)].region != common || static_cast<std::int64_t>(sys.planets.size()) >= g.max_bodies) continue;
                const auto primaries = std::count_if(sys.planets.begin(), sys.planets.end(), [&](Id p) { return w.planets[at(p)].moon_of == kNone; });
                if (primaries < fewest) fewest = primaries, least = i;
            }
            if (least != kNone) {
                const double orbit = kOrbit * static_cast<double>(fewest + 1), angle = rng.uniform(0, 2 * std::numbers::pi);
                add_planet(w, least, m.systems[at(least)].x + orbit * std::cos(angle), m.systems[at(least)].y + orbit * std::sin(angle), kNone);
                ++bodies[at(common)], ++total;
                continue;
            }
        }
        const bool core = short_of && !free[at(common)].empty();
        Id region = core ? common : kNone;
        for (Id r = 0; !core && r < static_cast<Id>(m.regions.size()); ++r) {
            if (r == common || free[at(r)].empty()) continue;
            if (region == kNone || bodies[at(r)] < bodies[at(region)]) region = r;
        }
        if (region == kNone) break;  // every sector has a system

        auto& options = free[at(region)];
        std::vector<double> w_options;
        for (Id s : options) w_options.push_back(weight[at(s)]);
        const std::size_t pick = rng.weighted(w_options);
        const Id sector = options[pick];
        options.erase(options.begin() + static_cast<std::ptrdiff_t>(pick));

        const Id system = add_system(w, sector);
        const System sys = m.systems[at(system)];
        // Beside another region, some systems have planets of its culture too (WLD-16).
        Id other = kNone;
        if (g.mixed_share > 0 && !shape.on()) {  // the cultures start apart (WLD-16)
            for (Id n : neighbours(m, sector)) {
                if (other == kNone && m.sectors[at(n)].region != region) other = m.sectors[at(n)].region;
            }
            if (other != kNone && !rng.chance(g.mixed_share)) other = kNone;
        }

        const auto primaries = even ? rng.uniform_int(1, 4) : static_cast<std::int64_t>(rng.weighted(sizes)) + 1;
        for (std::int64_t i = 0; i < primaries; ++i) {
            const double orbit = kOrbit * static_cast<double>(i + 1), angle = rng.uniform(0, 2 * std::numbers::pi);
            const double px = sys.x + orbit * std::cos(angle), py = sys.y + orbit * std::sin(angle);
            const Id planet = add_planet(w, system, px, py, kNone);
            std::int64_t added = 1;
            if (rng.chance(g.moon_share)) {
                // As many as there's room for, with the planets still to come (WLD-4).
                const auto there = static_cast<std::int64_t>(m.systems[at(system)].planets.size());
                const auto moons = std::min(rng.uniform_int(1, 3), std::max<std::int64_t>(0, g.max_bodies - there - (primaries - i - 1)));
                for (std::int64_t j = 0; j < moons; ++j) {
                    const double mo = kMoonOrbit * static_cast<double>(j + 1), ma = rng.uniform(0, 2 * std::numbers::pi);
                    add_planet(w, system, px + mo * std::cos(ma), py + mo * std::sin(ma), planet);
                }
                added += moons;
            }
            if (other != kNone && i % 2 == 1) {  // every second one, with its moons
                for (Id p = planet; p < static_cast<Id>(w.planets.size()); ++p) w.planets[at(p)].region = other;
            }
            bodies[at(region)] += added;
            total += added;
        }
    }
}

// Each system is one group, or two when it has gen.split_planets planets or more,
// split into inner and outer halves; moons go with their planet (WLD-4).
void make_groups(World& w) {
    Map& m = w.map;
    for (Id s = 0; s < static_cast<Id>(m.systems.size()); ++s) {
        std::vector<Id> primaries;
        for (Id p : m.systems[at(s)].planets) {
            if (w.planets[at(p)].moon_of == kNone) primaries.push_back(p);
        }
        const bool split = static_cast<std::int64_t>(primaries.size()) >= w.config.gen.split_planets;
        const std::size_t inner = split ? (primaries.size() + 1) / 2 : primaries.size();
        const auto first = static_cast<Id>(m.groups.size());
        m.groups.push_back({.system = s});
        if (split) m.groups.push_back({.system = s});
        for (Id p : m.systems[at(s)].planets) {
            const Planet& planet = w.planets[at(p)];
            const Id primary = planet.moon_of == kNone ? p : planet.moon_of;
            const auto index = static_cast<std::size_t>(std::find(primaries.begin(), primaries.end(), primary) - primaries.begin());
            const Id group = first + (index < inner ? 0 : 1);
            m.groups[at(group)].planets.push_back(p);
            w.planets[at(p)].group = group;
        }
    }
}

// Whether a sector is within gen.lode_clear of a lode (WLD-23).
bool by_lode(const World& w, Id sector) {
    const Sector& c = w.map.sectors[at(sector)];
    return std::any_of(w.map.systems.begin(), w.map.systems.end(), [&](const System& s) {
        const Sector& l = w.map.sectors[at(s.sector)];
        return s.site == Site::Lode && dist(c.x, c.y, l.x, l.y) <= w.config.gen.lode_clear + 1e-6;
    });
}

// A share of the systems, gen.fringe_share, is off the network: toward the map's edges and region borders, and the smaller
// ones, with chance in it (GEN-3, WLD-6).
void choose_fringe(World& w) {
    Map& m = w.map;
    Rng& rng = w.rng[Stream::WorldGen];
    const auto n = static_cast<Id>(m.systems.size());
    std::vector<std::pair<double, Id>> scored;
    Id sites = 0;  // enclaves, lodes and remotes are always off it, and whoever lives near a lode (WLD-23, WLD-24)
    const Id common = common_region(w);
    constexpr double kNever = 1000;
    for (Id s = 0; s < n; ++s) {
        if (m.systems[at(s)].site != Site::Ordinary) {
            scored.emplace_back(-10, s);
            ++sites;
            continue;
        }
        const Sector& sec = m.sectors[at(m.systems[at(s)].sector)];
        if (common != kNone && sec.region == common) {  // the core is where the roads meet (WLD-27)
            scored.emplace_back(kNever, s);
            continue;
        }
        const auto edge_dist = std::min({sec.col, m.width - 1 - sec.col, sec.row, m.height - 1 - sec.row});
        double score = 1 - std::min(edge_dist, 2) / 2.0;
        for (Id nb : neighbours(m, m.systems[at(s)].sector)) {
            if (common == kNone && m.sectors[at(nb)].region != sec.region) {  // with the culture layout a border is the way to the core
                score += 0.5;
                break;
            }
        }
        score += rng.uniform(0, w.config.gen.fringe_random);
        for (Id p : m.systems[at(s)].planets) score -= w.planets[at(p)].moon_of == kNone ? w.config.gen.fringe_small : 0;
        if (w.config.gen.lode_clear > 0 && by_lode(w, m.systems[at(s)].sector)) score += 5, ++sites;
        scored.emplace_back(-score, s);
    }
    std::sort(scored.begin(), scored.end());
    auto count = static_cast<Id>(std::llround(w.config.gen.fringe_share * n));
    count = std::min(std::max(count, sites), std::max<Id>(0, n - 2));  // keep a network to speak of
    for (Id i = 0; i < count; ++i) {
        if (scored[at(i)].first < kNever) m.systems[at(scored[at(i)].second)].fringe = true;
    }
    // The roads keep out of the sectors of those off the network (GEN-4). Any that leave no other way between two that are on
    // it are on it after all.
    for (;;) {
        std::vector<Id> from(m.sectors.size(), kNone);
        std::vector<int> through(m.sectors.size(), std::numeric_limits<int>::max());
        std::deque<Id> queue;
        for (const System& sys : m.systems) {
            if (!sys.fringe && queue.empty()) through[at(sys.sector)] = 0, queue.push_back(sys.sector);
        }
        while (!queue.empty()) {
            const Id s = queue.front();
            queue.pop_front();
            for (Id t : neighbours(m, s)) {
                const Id sys = m.sectors[at(t)].system;
                const int cost = through[at(s)] + (sys == kNone || !m.systems[at(sys)].fringe ? 0 : m.systems[at(sys)].site != Site::Ordinary ? 1000 : by_lode(w, t) ? 5 : 1);
                if (cost >= through[at(t)]) continue;
                through[at(t)] = cost, from[at(t)] = s;
                cost == through[at(s)] ? queue.push_front(t) : queue.push_back(t);
            }
        }
        const auto cut_off = std::find_if(m.systems.begin(), m.systems.end(), [&](const System& sys) { return !sys.fringe && through[at(sys.sector)] > 0; });
        if (cut_off == m.systems.end()) break;
        bool any = false;
        for (Id s = cut_off->sector; s != kNone; s = from[at(s)]) {
            const Id sys = m.sectors[at(s)].system;
            if (sys != kNone && m.systems[at(sys)].fringe && m.systems[at(sys)].site == Site::Ordinary) m.systems[at(sys)].fringe = false, any = true;
        }
        if (!any) break;
    }
    for (const System& s : m.systems) {
        for (Id p : s.planets) w.planets[at(p)].fringe = s.fringe;
    }
}

// ---- GEN-6: what planets make ----

// What PRD-8 guarantees: a good's producers in a set of planets, a region (life support),
// a raw's home regions together, the whole fringe (exotics), or the whole world (the
// refined and manufactured goods).
struct Need {
    std::vector<Id> regions;  // none: the fringe
    Good good = kFood;
    int count = 0;            // producers needed
    bool any_tier = false;    // counting low too (the chain's goods); else medium or better
};

bool in_set(const World& w, const Need& n, const Planet& p) {
    if (w.map.systems[at(p.system)].site == Site::Enclave) return false;  // pirates make nothing for lawful space
    return n.regions.empty() ? p.fringe : std::find(n.regions.begin(), n.regions.end(), p.region) != n.regions.end();
}

int count_in(const World& w, const Need& n) {
    int count = 0;
    for (const Planet& p : w.planets) {
        if (!in_set(w, n, p)) continue;
        for (int s = 0; s < 3; ++s) count += p.makes[at(s)] == n.good && (n.any_tier || p.tiers[at(s)] != kLow);
    }
    return count;
}

// Whether a planet of a role may draw a good (PRD-17): life support, or its tier's.
bool allowed(Role r, Good g) { return kind_of(g) == GoodKind::LifeSupport || role_makes(r, g); }

void assign_goods(World& w) {
    Rng& rng = w.rng[Stream::WorldGen];
    const auto& gen = w.config.gen;
    // Roles (PRD-17): the fringe extracts. Each region's network planets, in random order,
    // go one by one to the role furthest short of its share (gen.role_*) of the people
    // dealt so far, the fringe's counted, and the count runs on from region to region: so
    // the tiers come out even in labour across the world, not in planets. A region's first
    // three cover the three roles, so every region has every tier.
    {
        const std::array<double, 3> share = {gen.role_extract, gen.role_refine, gen.role_make};
        const double sum = share[0] + share[1] + share[2];
        double fringe = 0, network = 0;
        for (Planet& p : w.planets) {
            if (p.fringe) p.role = Role::Extractor;
            (p.fringe ? fringe : network) += p.population;
        }
        // Each role's share of the network: the fringe is already extracting.
        std::array<double, 3> want{};
        for (std::size_t r = 0; r < 3; ++r) want[r] = share[r] / sum * (fringe + network);
        want[0] = std::max(0.0, want[0] - fringe);
        const double wanted = want[0] + want[1] + want[2];
        std::array<double, 3> dealt{};
        double total = 0;
        for (Id r = 0; r < static_cast<Id>(w.map.regions.size()); ++r) {
            std::vector<Id> planets;
            for (Id i = 0; i < static_cast<Id>(w.planets.size()); ++i) {
                if (!w.planets[at(i)].fringe && w.planets[at(i)].region == r) planets.push_back(i);
            }
            rng.shuffle(planets);
            std::array<bool, 3> has{};
            for (Id i : planets) {
                Planet& p = w.planets[at(i)];
                total += p.population;
                const bool all = has[0] && has[1] && has[2];
                std::size_t best = 0;
                double gap = -std::numeric_limits<double>::max();
                for (std::size_t k = 0; k < 3; ++k) {
                    if (!all && has[k]) continue;
                    const double g = wanted > 0 ? want[k] / wanted * total - dealt[k] : 0;
                    if (g > gap) gap = g, best = k;
                }
                p.role = static_cast<Role>(best);
                has[best] = true;
                dealt[best] += p.population;
            }
        }
    }
    // Deposits (PRD-19, deposit round): each mined luxury goes to good.<g>.deposits
    // extractors, fringe ones first, one deposit a planet, in its high slot. No one else
    // draws it, nor a component no recipe uses.
    const Config& c = w.config;
    std::vector<Good> deposit(w.planets.size(), kGoodCount);
    {
        // A lode's planets all mine its enclave's luxury, and no one else does (WLD-23); a
        // luxury left over goes to other extractors, never to a remote (WLD-24).
        std::vector<Good> mines;
        for (Good l : kLuxuries) {
            if (c.goods[l].deposits > 0) mines.push_back(l);
        }
        Id lodes = 0;
        for (const System& s : w.map.systems) {
            if (s.site == Site::Lode) lodes = std::max(lodes, s.enclave + 1);
        }
        if (lodes > 0) rng.shuffle(mines);
        std::vector<bool> held(kGoodCount, false);
        std::vector<Id> remote;
        for (const System& s : w.map.systems) {
            if (s.site == Site::Remote) remote.insert(remote.end(), s.planets.begin(), s.planets.end());
            if (s.site != Site::Lode || mines.empty()) continue;
            const Good l = mines[at(s.enclave) % mines.size()];
            for (Id p : s.planets) deposit[at(p)] = l;
            held[at(l)] = true;
        }
        std::vector<Id> fringe, network;
        for (Id i = 0; i < static_cast<Id>(w.planets.size()); ++i) {
            const Planet& p = w.planets[at(i)];
            if (w.map.systems[at(p.system)].site != Site::Ordinary) continue;
            if (p.role == Role::Extractor) (p.fringe ? fringe : network).push_back(i);
        }
        rng.shuffle(fringe);
        rng.shuffle(network);
        fringe.insert(fringe.end(), network.begin(), network.end());
        std::size_t next = 0;
        for (Good l : kLuxuries) {
            if (held[at(l)]) continue;
            for (std::int64_t k = 0; k < c.goods[l].deposits && next < fringe.size(); ++k) deposit[at(fringe[next++])] = l;
        }
        // One to gen.remote_rich of the remotes dig up a raw at their best, for others to refine
        // (WLD-24). A copy draws them, so it changes nothing else about the world.
        Rng peek = rng;
        const auto rich = static_cast<std::size_t>(gen.remote_rich > 0 ? peek.uniform_int(1, gen.remote_rich) : 0);
        for (std::size_t k = 0; k < std::min(rich, remote.size()); ++k) {
            deposit[at(remote[k])] = kRaws[static_cast<std::size_t>(peek.uniform_int(0, static_cast<std::int64_t>(kRaws.size()) - 2))];  // not Lattice ore
        }
    }
    for (const System& s : w.map.systems) {  // the poor ones (WLD-24)
        if (s.site != Site::Remote) continue;
        for (Id p : s.planets) {
            if (deposit[at(p)] == kGoodCount) w.planets[at(p)].population *= gen.remote_pop;
        }
    }
    auto drawable = [&](Good g) {
        if (market::mined(c, g)) return false;
        return kind_of(g) != GoodKind::Component || !market::users_of(c, g).empty();
    };
    std::array<int, kGoodCount> drawn{};  // a tier's goods drawn so far, so refiners and manufacturers spread
    for (Planet& p : w.planets) {
        auto weights = w.map.regions[at(p.region)].weights;
        if (p.fringe) {
            for (Good g : kLifeSupport) weights[g] *= gen.fringe_ls_mult;
        }
        for (int g = 0; g < kLawfulGoodCount; ++g) {
            if (!allowed(p.role, static_cast<Good>(g)) || !drawable(static_cast<Good>(g))) weights[at(g)] = 0;
        }
        // The first good is of its tier. An extractor draws its raw by the region's weights;
        // a refiner or manufacturer takes one of the goods of its tier drawn least so far,
        // so every one has makers (GEN-6).
        auto first = weights;
        for (Good g : kLifeSupport) first[g] = 0;
        if (p.role != Role::Extractor) {
            int fewest = std::numeric_limits<int>::max();
            for (int g = 0; g < kLawfulGoodCount; ++g) {
                if (first[at(g)] > 0) fewest = std::min(fewest, drawn[at(g)]);
            }
            for (int g = 0; g < kLawfulGoodCount; ++g) {
                if (drawn[at(g)] > fewest) first[at(g)] = 0;
            }
        }
        // A deposit takes the first slot, at high; the planet's good of its tier the next.
        const Good mine = deposit[at(static_cast<Id>(&p - w.planets.data()))];
        const int from = mine == kGoodCount ? 0 : 1;
        if (from == 1) p.makes[0] = mine, weights[at(mine)] = first[at(mine)] = 0;
        auto g0 = static_cast<Good>(rng.weighted(first));
        p.makes[at(from)] = g0;
        weights[g0] = 0;
        ++drawn[g0];
        for (int s = from + 1; s < 3; ++s) {
            const auto g = static_cast<Good>(rng.weighted(weights));
            p.makes[at(s)] = g;
            weights[g] = 0;
            ++drawn[g];
        }
        p.tiers = {kHigh, kMedium, kLow};
        if (from == 0) rng.shuffle(p.tiers);
        else if (rng.uniform(0, 1) < 0.5) std::swap(p.tiers[1], p.tiers[2]);
    }

    // An enclave grows its own food, air and water, since nobody near will sell it any
    // (WLD-23): each planet all three, best at a different one.
    std::size_t turn = 0;
    for (const System& s : w.map.systems) {
        if (s.site != Site::Enclave) continue;
        for (Id id : s.planets) {
            Planet& p = w.planets[at(id)];
            for (std::size_t k = 0; k < 3; ++k) p.makes[k] = kLifeSupport[(turn + k) % 3];
            p.tiers = {kHigh, kMedium, kMedium};
            ++turn;
        }
    }

    // Repair (PRD-8): gen.min_producers producers at medium or better of each life-support
    // good per region; gen.min_chain_producers at any tier of each raw across its home
    // regions, and of every refined and crafted good a recipe uses across the world (supply-chain round: a small world hasn't the slots for more). Each fix takes
    // a medium-or-better slot from a good that every need it counts toward has more than
    // enough of, so it never creates a new shortfall and the loop ends; a planet takes only
    // a good its role allows, and keeps at least one of its tier. It can fail only if a set
    // is too small.
    const int need = static_cast<int>(gen.min_producers), chain = static_cast<int>(gen.min_chain_producers);
    std::vector<Need> needs;
    const auto regions = static_cast<Id>(w.map.regions.size());
    std::vector<Id> everywhere;
    for (Id r = 0; r < regions; ++r) everywhere.push_back(r);
    for (Id r = 0; r < regions; ++r) {
        for (Good g : kLifeSupport) needs.push_back({{r}, g, need});
    }
    for (Good g : kRaws) {
        Need n{.regions = {}, .good = g, .count = chain, .any_tier = true};
        for (Id r = 0; r < regions; ++r) {
            if (w.map.regions[at(r)].home[g]) n.regions.push_back(r);
        }
        needs.push_back(n);
    }
    for (int g = 0; g < kLawfulGoodCount; ++g) {
        const GoodKind k = kind_of(static_cast<Good>(g));
        if (k != GoodKind::LifeSupport && k != GoodKind::Raw && drawable(static_cast<Good>(g))) {
            needs.push_back({everywhere, static_cast<Good>(g), chain, true});
        }
    }
    // Whether a planet could give up a slot of good g without leaving a need short. A
    // deposit is never given up (PRD-19, WLD-24).
    const auto dug = [&](const Planet& p, Good g) { return market::mined(c, g) || deposit[at(static_cast<Id>(&p - w.planets.data()))] == g; };
    auto spare = [&](const Planet& p, Good g) {
        if (dug(p, g)) return false;
        for (const Need& n : needs) {
            if (n.good == g && in_set(w, n, p) && count_in(w, n) <= n.count) return false;
        }
        return true;
    };
    // How many planets a need's set holds.
    auto size_of = [&](const Need& n) {
        return std::count_if(w.planets.begin(), w.planets.end(), [&](const Planet& p) { return in_set(w, n, p); });
    };
    // Whether a slot of good g could be borrowed for a need over fewer planets: every need
    // it counts toward covers more, so a later pass can repair it from a wider choice.
    auto borrowable = [&](const Planet& p, Good g, std::int64_t than) {
        if (dug(p, g)) return false;
        for (const Need& n : needs) {
            if (n.good == g && in_set(w, n, p) && size_of(n) <= than) return false;
        }
        return true;
    };
    // Whether slot s can become good g and leave the planet a good of its tier.
    auto keeps_tier = [&](const Planet& p, int slot, Good g) {
        if (role_makes(p.role, g)) return true;
        for (int s = 0; s < 3; ++s) {
            if (s != slot && role_makes(p.role, p.makes[at(s)])) return true;
        }
        return false;
    };
    // Passes: a borrowed slot is repaired on the next one (money round: with parts the
    // small fringe of a development world could run out of spare slots).
    for (int pass = 0; pass < 4; ++pass) {
        bool all_met = true;
        for (const Need& short_need : needs) {
            const Good short_good = short_need.good;
            while (count_in(w, short_need) < short_need.count) {
                struct Fix {
                    Id planet;
                    int slot;          // the medium-or-better slot given up
                    int low_slot;      // the slot already making short_good at low, or -1
                };
                std::vector<Fix> fixes, borrows;
                const std::int64_t size = size_of(short_need);
                for (Id pi = 0; pi < static_cast<Id>(w.planets.size()); ++pi) {
                    const Planet& p = w.planets[at(pi)];
                    if (!in_set(w, short_need, p) || !allowed(p.role, short_good)) continue;
                    int has = -1;
                    for (int s = 0; s < 3; ++s) {
                        if (p.makes[at(s)] == short_good) has = s;
                    }
                    if (has >= 0 && (short_need.any_tier || p.tiers[at(has)] != kLow)) continue;
                    for (int s = 0; s < 3; ++s) {
                        if (s == has || (p.tiers[at(s)] == kLow && !short_need.any_tier)) continue;
                        // A swap of tiers keeps every good; a new good must leave one of its tier.
                        if (has < 0 && !keeps_tier(p, s, short_good)) continue;
                        if (spare(p, p.makes[at(s)])) fixes.push_back({pi, s, has});
                        else if (borrowable(p, p.makes[at(s)], size)) borrows.push_back({pi, s, has});
                    }
                }
                if (fixes.empty()) fixes = borrows, all_met = false;
                if (fixes.empty()) break;  // the set is too small; checked in tests
                const Fix f = fixes[static_cast<std::size_t>(rng.uniform_int(0, static_cast<std::int64_t>(fixes.size()) - 1))];
                Planet& p = w.planets[at(f.planet)];
                if (f.low_slot >= 0) {
                    std::swap(p.tiers[at(f.low_slot)], p.tiers[at(f.slot)]);
                } else {
                    p.makes[at(f.slot)] = short_good;
                }
            }
        }
        if (all_met) break;
    }
}

// ---- GEN-4, GEN-5: holders, the Lattice and hop lanes ----

void choose_holders(World& w) {
    for (Group& g : w.map.groups) {
        for (Id p : g.planets) {
            const Planet& a = w.planets[at(p)];
            if (g.holder == kNone) {
                g.holder = p;
                continue;
            }
            const Planet& b = w.planets[at(g.holder)];
            if (a.population * a.productivity > b.population * b.productivity) g.holder = p;
        }
    }
}

// Lays out the roads between the interchanges (GEN-4), as straight edges that never cross. First one big loop, then the
// shortest edges that join everything else to it, then a few more where the way round by road is longest for how near the two
// ends are. No two roads leave an interchange closer together than gen.lattice_angle, unless there's no other way to join it up.
class RoadPlan {
public:
    // With the culture layout (WLD-27) each place has a part, its region, and `hub` is the core's: roads join places of one
    // part, and each part to the hub, so that the only way from one culture to another is through the core.
    RoadPlan(std::vector<std::pair<double, double>> places, double angle, std::vector<Id> part = {}, Id hub = kNone)
        : at_(std::move(places)), angle_(angle), part_(std::move(part)), hub_(hub) {}

    const std::vector<std::pair<Id, Id>>& edges() const { return edges_; }

    // A loop in each part that has `least` places or more, the hub's aside.
    void loops(double detour, Id least) {
        std::vector<Id> parts = part_;
        std::sort(parts.begin(), parts.end());
        parts.erase(std::unique(parts.begin(), parts.end()), parts.end());
        for (Id part : parts) {
            if (part != hub_ && std::count(part_.begin(), part_.end(), part) >= least) loop(detour, part);
        }
    }

    // The big loop: the outline of all of them, less its sharp corners, drawn in to whoever is no great way off it.
    void loop(double detour, Id only = kNone) {
        std::vector<Id> all;
        for (Id c = 0; c < count(); ++c) {
            if (part_.empty() || part_[at(c)] == only) all.push_back(c);
        }
        std::vector<Id> ring = outline(all);
        const auto corner = [&](std::size_t i) { return angle(ring[i], ring[(i + ring.size() - 1) % ring.size()], ring[(i + 1) % ring.size()]); };
        while (ring.size() > 3) {
            std::size_t sharpest = 0;
            for (std::size_t i = 1; i < ring.size(); ++i) {
                if (corner(i) < corner(sharpest)) sharpest = i;
            }
            if (corner(sharpest) >= kCorner) break;
            ring.erase(ring.begin() + static_cast<std::ptrdiff_t>(sharpest));
        }
        for (;;) {
            double least = detour;
            std::size_t where = 0;
            Id who = kNone;
            for (std::size_t i = 0; i < ring.size(); ++i) {
                const std::size_t n = ring.size();
                const Id a = ring[i], b = ring[(i + 1) % n];
                for (Id c : all) {
                    if (std::find(ring.begin(), ring.end(), c) != ring.end()) continue;
                    const double k = (d(a, c) + d(c, b)) / d(a, b);
                    if (k >= least || angle(c, a, b) < kCorner || angle(a, ring[(i + n - 1) % n], c) < kCorner || angle(b, c, ring[(i + 2) % n]) < kCorner) continue;
                    bool clear = true;
                    for (std::size_t j = 0; j < n && clear; ++j) {
                        if (j != i && (cross(a, c, ring[j], ring[(j + 1) % n]) || cross(c, b, ring[j], ring[(j + 1) % n]))) clear = false;
                    }
                    if (clear) least = k, where = i, who = c;
                }
            }
            if (who == kNone) break;
            ring.insert(ring.begin() + static_cast<std::ptrdiff_t>(where) + 1, who);
        }
        if (ring.size() < 3) return;
        for (std::size_t i = 0; i < ring.size(); ++i) {  // a second loop keeps clear of the first
            for (auto [p, q] : edges_) {
                if (cross(ring[i], ring[(i + 1) % ring.size()], p, q)) return;
            }
        }
        for (std::size_t i = 0; i < ring.size(); ++i) add(ring[i], ring[(i + 1) % ring.size()]);
    }

    // Everyone joined up, by the shortest edges that do it.
    void join() {
        std::vector<Id> part(static_cast<std::size_t>(count()));
        std::iota(part.begin(), part.end(), 0);
        const auto merge = [&](Id a, Id b) {
            const Id from = part[at(b)], to = part[at(a)];
            std::replace(part.begin(), part.end(), from, to);
        };
        for (auto [a, b] : edges_) merge(a, b);
        const auto all = pairs();
        // With parts: each within itself, then each to the hub by one road, then whatever is still on its own to anyone.
        for (int pass = part_.empty() ? 2 : 0; pass < 3; ++pass) {
            for (const double least : {angle_, angle_ * 0.6, 0.0}) {
                for (auto [length, e] : all) {
                    if (part[at(e.first)] == part[at(e.second)] || !fits(e.first, e.second, least)) continue;
                    if (pass == 0 && part_[at(e.first)] != part_[at(e.second)]) continue;
                    if (pass == 1 && (part_[at(e.first)] == hub_) == (part_[at(e.second)] == hub_)) continue;
                    add(e.first, e.second);
                    merge(e.first, e.second);
                }
            }
        }
    }

    // As many more, each where it saves the most.
    void shortcuts(std::size_t many) {
        for (std::size_t i = 0; i < many; ++i) {
            double most = kWorthwhile;
            std::pair<Id, Id> best{kNone, kNone};
            for (Id a = 0; a < count(); ++a) {
                const std::vector<double> by_road = from(a);
                for (Id b = a + 1; b < count(); ++b) {
                    if (!part_.empty() && part_[at(a)] != part_[at(b)] && part_[at(a)] != hub_ && part_[at(b)] != hub_) continue;
                    const double k = by_road[at(b)] / d(a, b);
                    if (k > most && fits(a, b, angle_)) most = k, best = {a, b};
                }
            }
            if (best.first == kNone) return;
            add(best.first, best.second);
        }
    }

private:
    static constexpr double kCorner = 75;       // the big loop turns no more sharply than this, degrees between its two roads
    static constexpr double kWorthwhile = 2.5;  // a shortcut saves at least this many times its own length
    static constexpr double kTogether = 0.7;    // interchanges this near each other are as good as one, sector widths
    static constexpr double kBerth = 0.35;      // and a road keeps this far off interchanges it doesn't stop at, sector widths

    Id count() const { return static_cast<Id>(at_.size()); }
    double d(Id a, Id b) const { return dist(at_[at(a)].first, at_[at(a)].second, at_[at(b)].first, at_[at(b)].second); }
    double turn(Id a, Id b, Id c) const {
        const auto [ax, ay] = at_[at(a)];
        const auto [bx, by] = at_[at(b)];
        const auto [cx, cy] = at_[at(c)];
        return (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);
    }
    // Between the ways from s to a and to b, degrees.
    double angle(Id s, Id a, Id b) const {
        const auto [x, y] = at_[at(s)];
        const double dot = (at_[at(a)].first - x) * (at_[at(b)].first - x) + (at_[at(a)].second - y) * (at_[at(b)].second - y);
        return std::atan2(std::abs(turn(s, a, b)), dot) * 180 / std::numbers::pi;
    }
    // Between the way from s to a and the way from t to b, degrees.
    double between(Id s, Id a, Id t, Id b) const {
        const double px = at_[at(a)].first - at_[at(s)].first, py = at_[at(a)].second - at_[at(s)].second;
        const double qx = at_[at(b)].first - at_[at(t)].first, qy = at_[at(b)].second - at_[at(t)].second;
        return std::atan2(std::abs(px * qy - py * qx), px * qx + py * qy) * 180 / std::numbers::pi;
    }
    bool cross(Id a, Id b, Id p, Id q) const {
        if (a == p || a == q || b == p || b == q) return false;
        return (turn(a, b, p) > 0) != (turn(a, b, q) > 0) && (turn(p, q, a) > 0) != (turn(p, q, b) > 0);
    }
    bool fits(Id a, Id b, double least) const {
        for (auto [p, q] : edges_) {
            if (cross(a, b, p, q) || (p == a && q == b) || (p == b && q == a)) return false;
            for (const auto& [s, o] : {std::pair{a, b}, std::pair{b, a}}) {
                if ((p == s && angle(s, o, q) < least) || (q == s && angle(s, o, p) < least)) return false;
            }
        }
        if (least <= 0) return true;
        // Two interchanges close together count as one: a road to each from the same way off would be a hairpin too.
        for (auto [p, q] : edges_) {
            for (const auto& [s, o] : {std::pair{a, b}, std::pair{b, a}}) {
                for (const auto& [t, u] : {std::pair{p, q}, std::pair{q, p}}) {
                    if (t == s || t == o || u == s || u == o || d(s, t) > kTogether || d(t, u) < 2 * kTogether || d(s, o) < 2 * kTogether) continue;
                    if (between(s, o, t, u) < least * 0.6) return false;
                }
            }
        }
        const auto [ax, ay] = at_[at(a)];
        const auto [bx, by] = at_[at(b)];
        for (Id c = 0; c < count(); ++c) {
            if (c == a || c == b) continue;
            const auto [cx, cy] = at_[at(c)];
            const double t = std::clamp(((cx - ax) * (bx - ax) + (cy - ay) * (by - ay)) / std::max(d(a, b) * d(a, b), 1e-12), 0.0, 1.0);
            if (dist(cx, cy, ax + (bx - ax) * t, ay + (by - ay) * t) < std::min(kBerth, 0.4 * d(a, b))) return false;
        }
        return true;
    }
    void add(Id a, Id b) { edges_.emplace_back(std::min(a, b), std::max(a, b)); }
    std::vector<std::pair<double, std::pair<Id, Id>>> pairs() const {
        std::vector<std::pair<double, std::pair<Id, Id>>> out;
        for (Id a = 0; a < count(); ++a) {
            for (Id b = a + 1; b < count(); ++b) out.push_back({d(a, b), {a, b}});
        }
        std::sort(out.begin(), out.end());
        return out;
    }
    std::vector<double> from(Id a) const {
        std::vector<double> way(at_.size(), std::numeric_limits<double>::max());
        way[at(a)] = 0;
        for (bool better = true; better;) {
            better = false;
            for (auto [p, q] : edges_) {
                const double length = d(p, q);
                if (way[at(p)] + length < way[at(q)]) way[at(q)] = way[at(p)] + length, better = true;
                if (way[at(q)] + length < way[at(p)]) way[at(p)] = way[at(q)] + length, better = true;
            }
        }
        return way;
    }
    // The convex hull of some of them, going round.
    std::vector<Id> outline(std::vector<Id> order) const {
        std::sort(order.begin(), order.end(), [&](Id a, Id b) { return std::pair{at_[at(a)], a} < std::pair{at_[at(b)], b}; });
        std::vector<Id> out;
        for (int half = 0; half < 2; ++half) {
            const std::size_t start = out.size();
            for (Id p : order) {
                while (out.size() >= start + 2 && turn(out[out.size() - 2], out.back(), p) <= 0) out.pop_back();
                out.push_back(p);
            }
            out.pop_back();
            std::reverse(order.begin(), order.end());
        }
        return out;
    }

    std::vector<std::pair<double, double>> at_;
    double angle_;
    std::vector<Id> part_;  // by place, or none
    Id hub_;
    std::vector<std::pair<Id, Id>> edges_;
};

// The way of the roads across the map (GEN-4): links between neighbouring sectors, each entered through the middle of its
// side, so that a road is either well inside a sector or not in it at all.
class SectorRoads {
public:
    // `common`: with the culture layout (WLD-27), a road keeps to the regions of its two ends and the common one.
    SectorRoads(const Map& m, std::vector<bool> shut, std::vector<double> avoid, Id common = kNone)
        : m_(m), shut_(std::move(shut)), avoid_(std::move(avoid)), common_(common), links_(m.sectors.size()) {}

    const std::vector<Id>& from(Id s) const { return links_[at(s)]; }
    bool on(Id s) const { return !links_[at(s)].empty(); }

    // A road from a to b, along those there already where they go the right way.
    void join(Id a, Id b) {
        std::vector<Id> way = route(a, b, true, true);
        if (way.empty()) way = route(a, b, false, true);  // walled in by systems off the network: through one, which gets an exit
        if (way.empty() && common_ != kNone) way = route(a, b, false, false);
        for (std::size_t i = 1; i < way.size(); ++i) link(way[i - 1], way[i]);
    }

private:
    static constexpr double kSame = 0.3;     // a sector's width along a road that's there, against 1 for a new one
    static constexpr double kStray = 0.25;   // for each width off the straight line
    static constexpr double kNarrow = 1.5;   // for a new road that leaves another at 60 degrees
    static constexpr double kSharp = 5;      // for a road that doubles back on itself at that angle

    // Which of the six ways a neighbour lies.
    int way(Id a, Id b) const {
        const double turn = std::atan2(m_.sectors[at(b)].y - m_.sectors[at(a)].y, m_.sectors[at(b)].x - m_.sectors[at(a)].x);
        return (static_cast<int>(std::lround(turn / (std::numbers::pi / 3))) + 6) % 6;
    }
    // Between two of them, in steps of 60 degrees: 0 to 3.
    static int between(int a, int b) {
        const int d = std::abs(a - b);
        return std::min(d, 6 - d);
    }
    bool linked(Id a, Id b) const { return std::find(links_[at(a)].begin(), links_[at(a)].end(), b) != links_[at(a)].end(); }
    void link(Id a, Id b) {
        if (linked(a, b)) return;
        links_[at(a)].push_back(b);
        links_[at(b)].push_back(a);
    }
    // Two roads round one corner would be as good as the same road twice.
    bool closes_triangle(Id a, Id b) const {
        return std::any_of(links_[at(a)].begin(), links_[at(a)].end(), [&](Id c) { return linked(c, b); });
    }
    double narrow(Id s, Id to) const {
        double cost = 0;
        for (Id o : links_[at(s)]) cost += between(way(s, o), way(s, to)) == 1 ? kNarrow : 0;
        return cost;
    }

    std::vector<Id> route(Id a, Id b, bool keep_out, bool at_home) const {
        const std::size_t n = m_.sectors.size();
        const Sector &p = m_.sectors[at(a)], &q = m_.sectors[at(b)];
        const double length = std::max(1e-9, dist(p.x, p.y, q.x, q.y));
        // By sector and the way it was entered, 6 for the start.
        std::vector<double> best(n * 7, std::numeric_limits<double>::max());
        std::vector<std::size_t> before(n * 7, n * 7);
        std::vector<bool> done(n * 7, false);
        best[at(a) * 7 + 6] = 0;
        for (;;) {
            std::size_t u = n * 7;
            for (std::size_t i = 0; i < n * 7; ++i) {
                if (!done[i] && best[i] < std::numeric_limits<double>::max() && (u == n * 7 || best[i] < best[u])) u = i;
            }
            if (u == n * 7) return {};
            done[u] = true;
            const auto s = static_cast<Id>(u / 7);
            const int came = static_cast<int>(u % 7);
            if (s == b) {
                std::vector<Id> out;
                for (std::size_t i = u; i != n * 7; i = before[i]) out.push_back(static_cast<Id>(i / 7));
                std::reverse(out.begin(), out.end());
                return out;
            }
            for (Id t : neighbours(m_, s)) {
                const int go = way(s, t);
                if (came != 6 && between(came, go) == 3) continue;  // back the way it came
                if (keep_out && shut_[at(t)] && t != b) continue;
                const Id realm = m_.sectors[at(t)].region;
                if (at_home && common_ != kNone && realm != common_ && realm != p.region && realm != q.region) continue;
                double cost = best[u];
                if (linked(s, t)) {
                    cost += kSame;
                } else {
                    if (closes_triangle(s, t)) continue;
                    const Sector& c = m_.sectors[at(t)];
                    const double off = std::abs((q.x - p.x) * (c.y - p.y) - (q.y - p.y) * (c.x - p.x)) / length;
                    cost += 1 + kStray * off + narrow(s, t) + narrow(t, s) + avoid_[at(t)] + (shut_[at(t)] ? 50 : 0);
                }
                if (came != 6 && between(came, go) == 2) cost += kSharp;
                const std::size_t v = at(t) * 7 + static_cast<std::size_t>(go);
                if (cost < best[v]) best[v] = cost, before[v] = u;
            }
        }
    }

    const Map& m_;
    std::vector<bool> shut_;
    std::vector<double> avoid_;  // what a new road there costs besides
    Id common_;
    std::vector<std::vector<Id>> links_;
};

constexpr double kNear = 1.5;     // what a new road costs besides in the empty sectors round an enclave or a remote planet, sector widths of road
constexpr double kWild = 8;       // and near a lode
constexpr double kMiddle = 0.28;   // a road's stops are this near the middle of their sectors, so that it crosses only the side between them
constexpr double kWide = 100;       // roads that meet at this, degrees, are as good as any
constexpr double kPairApart = 0.225;  // the two interchanges of a system that has them, sector widths

// Where a group's interchange stands: set back from its holder (WLD-4, escape round) by gen.gate_distance, log-normal with
// gen.gate_spread, in a random direction that keeps it near the middle of the sector. Of a few such, the one where the roads
// from the sectors `ways` meet at the widest angles.
std::pair<double, double> gate_place(World& w, const Planet& holder, const std::vector<Id>& others, const std::vector<Id>& ways) {
    Rng& rng = w.rng[Stream::WorldGen];
    const Sector& s = w.map.sectors[at(holder.sector)];
    const double off = dist(holder.x, holder.y, s.x, s.y);
    double r = w.config.gen.gate_distance * std::exp(w.config.gen.gate_spread * rng.normal());
    const auto tightest = [&](double x, double y) {
        double least = kWide;
        for (std::size_t i = 0; i < ways.size(); ++i) {
            for (std::size_t j = i + 1; j < ways.size(); ++j) {
                const Sector &a = w.map.sectors[at(ways[i])], &b = w.map.sectors[at(ways[j])];
                const double dot = (a.x - x) * (b.x - x) + (a.y - y) * (b.y - y), cross = (a.x - x) * (b.y - y) - (a.y - y) * (b.x - x);
                least = std::min(least, std::atan2(std::abs(cross), dot) * 180 / std::numbers::pi);
            }
        }
        return least;
    };
    std::pair<double, double> best{s.x, s.y};
    double best_score = -std::numeric_limits<double>::max();
    int fit = 0;
    for (int k = 0; k < 96 && fit < 8; ++k) {
        const double a = rng.uniform(0, 2 * std::numbers::pi);
        const double x = holder.x + r * std::cos(a), y = holder.y + r * std::sin(a);
        double by = std::max(0.0, dist(x, y, s.x, s.y) - kMiddle);
        for (Id o : others) by += std::max(0.0, kPairApart - dist(x, y, w.map.nodes[at(o)].x, w.map.nodes[at(o)].y));
        fit += by <= 0;
        const double score = by > 0 ? -1000 * by : tightest(x, y);
        if (score > best_score) best_score = score, best = {x, y};
        if (fit == 0 && k % 12 == 11) r = std::lerp(r, off, 0.4);  // too far, or not far enough, for any direction
    }
    const double d = dist(best.first, best.second, s.x, s.y);
    if (d > kMiddle) best = {std::lerp(s.x, best.first, kMiddle / d), std::lerp(s.y, best.second, kMiddle / d)};
    return best;
}

// The roads (GEN-4). RoadPlan says who is joined to whom, SectorRoads by way of which sectors. Every inhabited sector they
// enter has an exit. Empty ones have a rest stop where roads meet, and often enough that no more than two in a row have none.
// Where three or more roads meet, a junction takes them and the stop hangs off it.
void make_lattice(World& w, const Shape& shape) {
    Map& m = w.map;
    const std::size_t sectors = m.sectors.size();
    std::vector<Id> places;  // the sectors to join up
    std::vector<bool> shut(sectors, false);
    std::vector<double> avoid(sectors, 0);
    std::vector<std::pair<double, double>> middles;
    const Id common = common_region(w);
    std::vector<Id> part;  // each place's region, with the culture layout
    for (const System& sys : m.systems) {
        if (!sys.fringe) {
            places.push_back(sys.sector);
            middles.emplace_back(sys.x, sys.y);
            if (common != kNone) part.push_back(m.sectors[at(sys.sector)].region);
            continue;
        }
        shut[at(sys.sector)] = true;
        if (sys.site != Site::Enclave && sys.site != Site::Remote) continue;
        for (Id n : neighbours(m, sys.sector)) avoid[at(n)] = kNear;
    }
    for (Id s = 0; s < static_cast<Id>(sectors); ++s) {
        if (w.config.gen.lode_clear > 0 && by_lode(w, s)) avoid[at(s)] = kWild;
        // The gaps are for the independents and the pirates: the way to the core is straight in (WLD-27).
        if (shape.on() && shape.gap[at(s)] != kNone) avoid[at(s)] = std::max(avoid[at(s)], kWild);
    }
    RoadPlan plan(std::move(middles), w.config.gen.lattice_angle, part, common);
    const auto n = static_cast<Id>(places.size());
    if (common != kNone) {
        plan.loops(w.config.gen.lattice_detour, static_cast<Id>(w.config.gen.lattice_ring));
    } else if (n >= w.config.gen.lattice_ring) {
        plan.loop(w.config.gen.lattice_detour);
    }
    if (n > 1) plan.join();
    plan.shortcuts(static_cast<std::size_t>(std::llround(w.config.gen.lattice_loops * std::max<Id>(0, n - 1))));
    SectorRoads roads(m, shut, avoid, common);
    for (auto [a, b] : plan.edges()) roads.join(places[at(a)], places[at(b)]);

    // A stop in every sector on the way: a gate for each group that lives there, or, for now, only a bend in the road.
    std::vector<std::vector<Id>> stops(sectors);  // the nodes in each
    for (Id s = 0; s < static_cast<Id>(m.systems.size()); ++s) {
        System& sys = m.systems[at(s)];
        if (roads.on(sys.sector) && sys.fringe) {  // there was no way round it
            sys.fringe = false;
            for (Id p : sys.planets) w.planets[at(p)].fringe = false;
        }
        if (sys.fringe) continue;
        auto& here = stops[at(sys.sector)];
        for (Id g = 0; g < static_cast<Id>(m.groups.size()); ++g) {
            Group& group = m.groups[at(g)];
            if (group.system != s) continue;
            const auto [x, y] = gate_place(w, w.planets[at(group.holder)], here, roads.from(sys.sector));
            m.nodes.push_back({.kind = NodeKind::Interchange, .x = x, .y = y, .group = g});
            group.node = static_cast<Id>(m.nodes.size() - 1);
            here.push_back(group.node);
        }
    }
    if (m.nodes.size() < 2) return;
    std::vector<Id> empty;
    for (Id s = 0; s < static_cast<Id>(sectors); ++s) {
        if (!roads.on(s) || !stops[at(s)].empty()) continue;
        m.nodes.push_back({.kind = NodeKind::Bend, .x = m.sectors[at(s)].x, .y = m.sectors[at(s)].y});
        stops[at(s)].push_back(static_cast<Id>(m.nodes.size() - 1));
        empty.push_back(s);
    }
    // The stop of sector s that the road from sector `from` comes to: of two, the one on that side.
    const auto facing = [&](Id s, Id from) {
        const auto& here = stops[at(s)];
        if (here.size() < 2) return here[0];
        const LatticeNode &a = m.nodes[at(here[0])], &b = m.nodes[at(here[1])];
        const Sector& c = m.sectors[at(from)];
        const double side = (c.x - (a.x + b.x) / 2) * (b.x - a.x) + (c.y - (a.y + b.y) / 2) * (b.y - a.y);
        return side > 0 ? here[1] : here[0];
    };
    // Then the bends are drawn straight, as far as each sector allows.
    for (int round = 0; round < 60; ++round) {
        for (Id s : empty) {
            const auto& ways = roads.from(s);
            LatticeNode& here = m.nodes[at(stops[at(s)][0])];
            // Between the two that run through most nearly straight.
            double flattest = 2, x = here.x, y = here.y;
            for (std::size_t i = 0; i < ways.size(); ++i) {
                for (std::size_t j = i + 1; j < ways.size(); ++j) {
                    const LatticeNode &a = m.nodes[at(facing(ways[i], s))], &b = m.nodes[at(facing(ways[j], s))];
                    const double la = dist(a.x, a.y, here.x, here.y), lb = dist(b.x, b.y, here.x, here.y);
                    const double dot = ((a.x - here.x) * (b.x - here.x) + (a.y - here.y) * (b.y - here.y)) / std::max(1e-9, la * lb);
                    if (dot < flattest) flattest = dot, x = (a.x + b.x) / 2, y = (a.y + b.y) / 2;
                }
            }
            const Sector& c = m.sectors[at(s)];
            const double d = dist(x, y, c.x, c.y);
            if (d > kMiddle) x = std::lerp(c.x, x, kMiddle / d), y = std::lerp(c.y, y, kMiddle / d);
            here.x = x, here.y = y;
        }
    }

    std::vector<std::pair<Id, Id>> chosen;
    for (Id s = 0; s < static_cast<Id>(sectors); ++s) {
        const auto& here = stops[at(s)];
        if (here.size() == 2) chosen.emplace_back(here[0], here[1]);
        for (Id t : roads.from(s)) {
            if (t < s) continue;
            const Id a = facing(s, t), b = facing(t, s);
            chosen.emplace_back(std::min(a, b), std::max(a, b));
        }
    }
    std::sort(chosen.begin(), chosen.end());
    for (auto [a, b] : chosen) m.edges.push_back({a, b, dist(m.nodes[at(a)].x, m.nodes[at(a)].y, m.nodes[at(b)].x, m.nodes[at(b)].y)});

    // Rest stops: where roads meet with nobody about, and along what's left between exits.
    std::vector<std::vector<Id>> beside(m.nodes.size());
    for (const LatticeEdge& e : m.edges) beside[at(e.a)].push_back(e.b), beside[at(e.b)].push_back(e.a);
    const auto bend = [&](Id i) { return m.nodes[at(i)].kind == NodeKind::Bend; };
    for (Id s : empty) {
        const Id i = stops[at(s)][0];
        if (beside[at(i)].size() != 2) m.nodes[at(i)].kind = NodeKind::Rest;
    }
    std::vector<bool> seen(m.nodes.size(), false);
    for (Id from = 0; from < static_cast<Id>(m.nodes.size()); ++from) {
        if (bend(from)) continue;
        for (Id next : beside[at(from)]) {
            std::vector<Id> run;
            for (Id last = from; bend(next) && !seen[at(next)];) {
                seen[at(next)] = true;
                run.push_back(next);
                const auto& ways = beside[at(next)];
                const Id on = ways[0] == last ? ways[1] : ways[0];
                last = next, next = on;
            }
            if (run.size() < 2) continue;
            if (run.size() == 2) {  // the one farther from another rest stop
                m.nodes[at(run[m.nodes[at(from)].kind == NodeKind::Rest ? 1 : 0])].kind = NodeKind::Rest;
                continue;
            }
            const std::size_t rests = run.size() / 3;
            for (std::size_t k = 1; k <= rests; ++k) {
                m.nodes[at(run[(2 * k * (run.size() + 1) + rests + 1) / (2 * (rests + 1)) - 1])].kind = NodeKind::Rest;
            }
        }
    }

    // Junctions.
    for (Id i = 0, count = static_cast<Id>(m.nodes.size()); i < count; ++i) {
        if (beside[at(i)].size() < 3) continue;
        m.nodes.push_back({.kind = NodeKind::Junction, .x = m.nodes[at(i)].x, .y = m.nodes[at(i)].y});
        const auto j = static_cast<Id>(m.nodes.size() - 1);
        for (LatticeEdge& e : m.edges) {
            if (e.a == i) e.a = j;
            if (e.b == i) e.b = j;
        }
        m.edges.push_back({i, j, 0});
    }
    for (Id e = 0; e < static_cast<Id>(m.edges.size()); ++e) {
        m.nodes[at(m.edges[at(e)].a)].edges.push_back(e);
        m.nodes[at(m.edges[at(e)].b)].edges.push_back(e);
    }
}

// Not everywhere that could have a lane has one (WLD-26). Drawn apart from the rest of the world, which is the same whoever
// has one.
bool has_lane(const World& w, Rng& rng, bool on_network) {
    const double share = on_network ? w.config.gen.gate_lanes : w.config.gen.far_lanes;
    return rng.uniform01() < share;
}

// Each planet to its group's gate, a moon if its planet has one.
void make_gate_lanes(World& w, Rng& rng) {
    for (Group& g : w.map.groups) {
        if (g.node == kNone) continue;
        std::vector<Id> with;
        for (Id p : g.planets) {
            if (w.planets[at(p)].moon_of == kNone && has_lane(w, rng, true)) with.push_back(p);
        }
        for (Id p : g.planets) {
            const Id of = w.planets[at(p)].moon_of == kNone ? p : w.planets[at(p)].moon_of;
            if (std::find(with.begin(), with.end(), of) != with.end()) g.lanes.push_back(p);
        }
    }
}

// Within a group: each moon to its planet, and the planets in a chain by orbit.
void make_hop_lanes(World& w, Rng& rng) {
    for (const Group& g : w.map.groups) {
        Id previous = kNone;
        for (Id p : g.planets) {
            const Planet& planet = w.planets[at(p)];
            const Id link = planet.moon_of != kNone ? planet.moon_of : previous;
            if (planet.moon_of == kNone) previous = p;
            if (link == kNone || (planet.moon_of == kNone && !has_lane(w, rng, g.node != kNone))) continue;
            const Planet& other = w.planets[at(link)];
            w.map.hop_lanes.push_back({link, p, dist(planet.x, planet.y, other.x, other.y)});
        }
    }
}

// Each planet off the Lattice has a lane too (WLD-26): from just inside its sector's edge, on the straight line to the nearest
// system with a gate; of those as near, by sector, the one nearest the middle of the map. Moons use their planet's.
void make_edge_lanes(World& w, Rng& rng) {
    Map& m = w.map;
    if (w.config.gen.lane_edge <= 0) return;
    const double mx = (m.width - 0.5) / 2, my = (m.height - 1) * std::sqrt(3.0) / 4;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        const Planet& planet = w.planets[at(p)];
        if (planet.moon_of != kNone || m.groups[at(planet.group)].node != kNone) continue;
        const Sector& here = m.sectors[at(planet.sector)];
        const System* to = nullptr;
        double best = std::numeric_limits<double>::max(), best_middle = best;
        for (const Group& g : m.groups) {
            if (g.node == kNone) continue;
            const System& s = m.systems[at(g.system)];
            const Sector& there = m.sectors[at(s.sector)];
            const double d = dist(here.x, here.y, there.x, there.y), middle = dist(there.x, there.y, mx, my);
            if (d < best - 1e-6 || (d < best + 1e-6 && middle < best_middle - 1e-6)) best = d, best_middle = middle, to = &s;
        }
        if (!to) return;
        const double far = dist(planet.x, planet.y, to->x, to->y), ux = (to->x - planet.x) / far, uy = (to->y - planet.y) / far;
        double edge = std::numeric_limits<double>::max();  // the way to the hexagon's side
        for (int k = 0; k < 6; ++k) {
            const double a = k * std::numbers::pi / 3, nx = std::cos(a), ny = std::sin(a), along = ux * nx + uy * ny;
            if (along > 1e-9) edge = std::min(edge, (0.5 - (planet.x - here.x) * nx - (planet.y - here.y) * ny) / along);
        }
        const double length = edge - w.config.gen.lane_edge;
        if (length < kLeastLane || !has_lane(w, rng, false)) continue;
        m.nodes.push_back({.kind = NodeKind::Mouth, .x = planet.x + ux * length, .y = planet.y + uy * length, .planet = p});
    }
}

// ---- GEN-7, GEN-8: seats of power and fuel prices ----

// With the culture layout (WLD-27, GEN-8): gen.seats seats shared out among the cultures, each going to the culture with
// the fewest so far, and there to a big gate holder far from the seats there are. The Authority's own is the last: the
// biggest gate holder in the core.
void choose_culture_seats(World& w, const std::vector<Id>& candidates) {
    auto& seats = w.map.seats;
    const Id common = common_region(w);
    const auto taken = [&](Id p) { return std::find(seats.begin(), seats.end(), p) != seats.end(); };
    double max_pop = 0;
    for (Id p : candidates) max_pop = std::max(max_pop, w.planets[at(p)].population);
    for (std::int64_t i = 0; i < w.config.gen.seats; ++i) {
        std::vector<int> has(w.map.regions.size(), 0), open(w.map.regions.size(), 0);
        for (Id s : seats) ++has[at(w.planets[at(s)].region)];
        for (Id p : candidates) open[at(w.planets[at(p)].region)] += taken(p) ? 0 : 1;
        Id culture = kNone;
        for (Id r = 0; r < common; ++r) {
            if (open[at(r)] > 0 && (culture == kNone || has[at(r)] < has[at(culture)])) culture = r;
        }
        if (culture == kNone) break;  // no gate holder left in any of them
        auto nearest_seat = [&](Id p) {
            double d = std::numeric_limits<double>::max();
            for (Id s : seats) d = std::min(d, dist(w.planets[at(p)].x, w.planets[at(p)].y, w.planets[at(s)].x, w.planets[at(s)].y));
            return seats.empty() ? 1.0 : d;
        };
        double max_d = 0;
        for (Id p : candidates) max_d = std::max(max_d, nearest_seat(p));
        Id best = kNone;
        double best_score = -1;
        for (Id p : candidates) {
            if (taken(p) || w.planets[at(p)].region != culture) continue;
            const double score = w.planets[at(p)].population / max_pop * (max_d > 0 ? nearest_seat(p) / max_d : 1);
            if (score > best_score) best_score = score, best = p;
        }
        seats.push_back(best);
    }
    Id authority = kNone;
    for (Id p : candidates) {
        if (w.planets[at(p)].region != common) continue;
        if (authority == kNone || w.planets[at(p)].population > w.planets[at(authority)].population) authority = p;
    }
    if (authority != kNone) seats.push_back(authority);
}

// High-population gate holders on the network, far apart, in different regions where
// possible: score = population share x distance share from the seats already chosen.
void choose_seats(World& w) {
    std::vector<Id> candidates;
    for (const Group& g : w.map.groups) {
        if (g.node != kNone) candidates.push_back(g.holder);
    }
    std::sort(candidates.begin(), candidates.end());
    if (candidates.empty()) return;
    const auto count = std::min<std::size_t>(candidates.size(), static_cast<std::size_t>(w.config.gen.seats));
    auto& seats = w.map.seats;

    double max_pop = 0;
    for (Id p : candidates) max_pop = std::max(max_pop, w.planets[at(p)].population);
    const Id common = common_region(w);
    if (common != kNone) {
        choose_culture_seats(w, candidates);
        return;
    }
    while (seats.size() < count) {
        std::vector<bool> region_taken(w.map.regions.size(), false);
        for (Id s : seats) region_taken[at(w.planets[at(s)].region)] = true;
        bool any_free_region = false;
        for (Id p : candidates) {
            if (!region_taken[at(w.planets[at(p)].region)]) any_free_region = true;
        }
        auto nearest_seat = [&](Id p) {
            double d = std::numeric_limits<double>::max();
            for (Id s : seats) d = std::min(d, dist(w.planets[at(p)].x, w.planets[at(p)].y, w.planets[at(s)].x, w.planets[at(s)].y));
            return seats.empty() ? 1.0 : d;
        };
        double max_d = 0;
        for (Id p : candidates) max_d = std::max(max_d, nearest_seat(p));
        Id best = kNone;
        double best_score = -1;
        for (Id p : candidates) {
            if (std::find(seats.begin(), seats.end(), p) != seats.end()) continue;
            if (any_free_region && region_taken[at(w.planets[at(p)].region)]) continue;
            const double score = w.planets[at(p)].population / max_pop * (max_d > 0 ? nearest_seat(p) / max_d : 1);
            if (score > best_score) best_score = score, best = p;
        }
        seats.push_back(best);
    }
}

}  // namespace

Id common_region(const World& w) { return w.config.gen.cultures > 0 ? static_cast<Id>(w.config.gen.cultures) : kNone; }

namespace {

// The map's middle, as lay_out_cultures has it.
std::pair<double, double> middle(const Map& m) {
    double cx = 0, cy = 0;
    for (const Sector& s : m.sectors) cx += s.x, cy += s.y;
    return {cx / static_cast<double>(m.sectors.size()), cy / static_cast<double>(m.sectors.size())};
}

// Whose space a sector is, with the common region and the map's middle known.
int whose_space(const World& w, const Sector& sec, Id common, std::pair<double, double> mid) {
    if (sec.region != common) return static_cast<int>(ships::culture_of(w, sec.region));
    return dist(sec.x, sec.y, mid.first, mid.second) <= w.config.gen.core_radius ? 0 : -1;
}

}  // namespace

int culture_at(const World& w, Id sector) {
    const Id common = common_region(w);
    if (common == kNone) return -1;
    return whose_space(w, w.map.sectors[at(sector)], common, middle(w.map));
}

namespace {

// A figure from 0 to 1 for a place, much the same for places near each other: the world's own, from its seed, and no draw (ARC-5).
double drift(const World& w, double x, double y, std::uint64_t which) {
    constexpr double kCell = 3;  // sectors across which it changes
    const double fx = x / kCell, fy = y / kCell;
    const double ix = std::floor(fx), iy = std::floor(fy);
    const auto corner = [&](double cx, double cy) {
        const auto a = static_cast<std::uint64_t>(static_cast<std::int64_t>(cx)), b = static_cast<std::uint64_t>(static_cast<std::int64_t>(cy));
        return static_cast<double>(splitmix64(w.seed ^ splitmix64(which ^ splitmix64(a * 0x9E3779B97F4A7C15ULL + b))) >> 11) * 0x1.0p-53;
    };
    const auto ease = [](double t) { return t * t * (3 - 2 * t); };
    const double tx = ease(fx - ix), ty = ease(fy - iy);
    const double low = corner(ix, iy) + (corner(ix + 1, iy) - corner(ix, iy)) * tx;
    const double high = corner(ix, iy + 1) + (corner(ix + 1, iy + 1) - corner(ix, iy + 1)) * tx;
    // Between four corners it keeps to the middle: spread it out again, so that both ends are met.
    return std::clamp(0.5 + (low + (high - low) * ty - 0.5) * 1.8, 0.0, 1.0);
}

}  // namespace

CultureShares culture_shares(const World& w, Id sector) {
    CultureShares out{};
    const Id common = common_region(w);
    if (common == kNone) {
        out[0] = 1;
        return out;
    }
    const auto mid = middle(w.map);
    const Sector& here = w.map.sectors[at(sector)];
    const int own = whose_space(w, here, common, mid);
    if (w.config.ship.stock_border <= 0) {  // nobody lives over a border: all its own, and a gap nobody's
        if (own >= 0) out[at(own)] = 1;
        return out;
    }
    // How far each one's space is: to its nearest sector, or for the one this sector is in, how far inside its edge (0 at the edge, and
    // less than 0 farther in). The next sector is 1 away. The map's own edge is no border.
    CultureShares to;
    to.fill(std::numeric_limits<double>::infinity());
    double outside = std::numeric_limits<double>::infinity(), rim = 0;
    for (const Sector& s : w.map.sectors) {
        const int whose = whose_space(w, s, common, mid);
        const double d = dist(s.x, s.y, here.x, here.y);
        rim = std::max(rim, dist(s.x, s.y, mid.first, mid.second));
        if (whose >= 0) to[at(whose)] = std::min(to[at(whose)], d);
        if (whose != own) outside = std::min(outside, d);
    }
    if (own >= 0) to[at(own)] = 1 - outside;
    // The two nearest: the border this sector is by is the one between them.
    std::size_t a = 0, b = 1;
    if (to[b] < to[a]) std::swap(a, b);
    for (std::size_t k = 2; k < to.size(); ++k) {
        if (to[k] < to[a]) b = a, a = k;
        else if (to[k] < to[b]) b = k;
    }
    if (!std::isfinite(to[b])) {  // one alone in the world, or nobody
        if (to[a] < std::numeric_limits<double>::infinity()) out[a] = 1;
        return out;
    }
    const double reach = w.config.ship.border_reach;
    // Sectors from the line between the two, on a's side of it.
    double in = (to[b] - to[a]) / 2, band = 0;
    if (a != 0 && b != 0) {
        // Between two cultures the line wanders half a sector either way, and along it there's a band where neither has half the people:
        // as wide as the place happens to have it, up to gen.border_band by the map's middle and gen.border_band_edge at its rim. The
        // Authority's core has neither: its edge is where it is.
        const double out_from_middle = rim > 0 ? dist(here.x, here.y, mid.first, mid.second) / rim : 0;
        const auto& g = w.config.gen;
        band = std::clamp(drift(w, here.x, here.y, 2) * (g.border_band + (g.border_band_edge - g.border_band) * out_from_middle), 0.0, reach);
        in -= (a < b ? 1 : -1) * (drift(w, here.x, here.y, 1) - 0.5);
    }
    if (in < 0) std::swap(a, b), in = -in;
    // Of the two, a's part grows from half on the line to all of it ship.border_reach sectors in. Everyone else's part is what keeps
    // either from half inside the band: the same all across it, and down to nothing by where a's people are all there are.
    const double ours = std::min(1.0, 0.5 + in / (2 * reach));
    const double mixed = band / (2 * reach + band);
    const double others = in <= band / 2 ? mixed : mixed * std::clamp((reach - in) / (reach - band / 2), 0.0, 1.0);
    // The others are whoever else is nearest.
    double weights = 0;
    for (std::size_t k = 0; k < out.size(); ++k) {
        if (k == a || k == b || !std::isfinite(to[k])) continue;
        out[k] = 1 / ((1 + std::max(to[k], 0.0)) * (1 + std::max(to[k], 0.0)));
        weights += out[k];
    }
    const double rest = weights > 0 ? others : 0;
    for (std::size_t k = 0; k < out.size(); ++k) out[k] = weights > 0 ? out[k] / weights * rest : 0;
    out[a] = ours * (1 - rest);
    out[b] = (1 - ours) * (1 - rest);
    return out;
}

int majority(const CultureShares& shares) {
    const auto most = std::max_element(shares.begin(), shares.end());
    if (*most < 0.5 || std::count(shares.begin(), shares.end(), *most) > 1) return -1;
    return static_cast<int>(most - shares.begin());
}

Id sector_at(const Map& m, double x, double y) {
    Id best = kNone;
    double nearest = std::numeric_limits<double>::max();
    for (Id s = 0; s < static_cast<Id>(m.sectors.size()); ++s) {
        const double d = dist(m.sectors[at(s)].x, m.sectors[at(s)].y, x, y);
        if (d < nearest) nearest = d, best = s;
    }
    return best;
}

std::vector<Id> neighbours(const Map& m, Id sector) {
    const Sector& s = m.sectors[at(sector)];
    // Odd rows are shifted half a sector east.
    static constexpr int even[6][2] = {{1, 0}, {-1, 0}, {0, -1}, {-1, -1}, {0, 1}, {-1, 1}};
    static constexpr int odd[6][2] = {{1, 0}, {-1, 0}, {1, -1}, {0, -1}, {1, 1}, {0, 1}};
    const auto& offsets = (s.row & 1) ? odd : even;
    std::vector<Id> out;
    for (const auto& o : offsets) {
        const int c = s.col + o[0], r = s.row + o[1];
        if (c >= 0 && c < m.width && r >= 0 && r < m.height) out.push_back(r * m.width + c);
    }
    return out;
}

void generate(World& w) {
    w.map.width = static_cast<std::int32_t>(w.config.gen.width);
    w.map.height = static_cast<std::int32_t>(w.config.gen.height);
    make_sectors(w.map);
    Shape shape;
    make_regions(w, shape);
    make_systems(w, shape);
    make_groups(w);
    choose_fringe(w);
    assign_goods(w);
    for (Planet& p : w.planets) market::seed_skill(w.config, p);  // PRD-16
    choose_holders(w);
    make_lattice(w, shape);
    Rng lanes = w.rng[Stream::WorldGen];  // a copy
    make_gate_lanes(w, lanes);
    make_hop_lanes(w, lanes);
    make_edge_lanes(w, lanes);
    choose_seats(w);
    ships::make_catalogue(w);
    fealty::make_trees(w);
}

}  // namespace lattice::gen
