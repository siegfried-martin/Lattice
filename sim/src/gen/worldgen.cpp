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

// One seed sector per region, spread far apart (farthest-point sampling), then a
// breadth-first fill taking turns, so regions come out compact and about equal.
void make_regions(World& w) {
    Map& m = w.map;
    Rng& rng = w.rng[Stream::WorldGen];
    const auto sector_count = static_cast<Id>(m.sectors.size());
    const auto region_count = static_cast<Id>(w.config.gen.regions);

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
    const auto homes = std::min<std::int64_t>(g.home_regions, region_count);
    std::vector<int> taken(at(region_count), 0);
    for (Good raw : kRaws) {
        std::vector<std::pair<double, Id>> order;
        for (Id r = 0; r < region_count; ++r) order.emplace_back(taken[at(r)] + rng.uniform(0, 0.5), r);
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
std::vector<std::int64_t> make_sites(World& w, std::vector<bool>& taken) {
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
            const double orbit = 0.05 * static_cast<double>(i + 1), angle = rng.uniform(0, 2 * std::numbers::pi);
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
    for (Id k = 0; k < static_cast<Id>(g.enclaves); ++k) {
        const Id home = pick([&](Id s) { return edge(s) == 0; });
        if (home == kNone) break;  // no room: a small map holds fewer
        std::int64_t planets = rng.uniform_int(g.enclave_min, g.enclave_max);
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
            place(sectors[i], Site::Enclave, k, n);
            placed.push_back(sectors[i]);
        }
        for (Id s : sectors) ring(s);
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
void make_systems(World& w) {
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
    std::vector<std::int64_t> bodies = make_sites(w, taken);
    std::vector<std::vector<Id>> free(m.regions.size());
    for (Id s = 0; s < static_cast<Id>(m.sectors.size()); ++s) {
        if (!taken[at(s)]) free[at(m.sectors[at(s)].region)].push_back(s);
    }

    const std::vector<double> sizes(g.system_sizes.begin(), g.system_sizes.end());
    const bool even = std::all_of(sizes.begin(), sizes.end(), [&](double s) { return s == sizes[0]; });  // the draw development worlds have always had
    std::int64_t total = std::accumulate(bodies.begin(), bodies.end(), std::int64_t{0});
    while (total < g.planets) {
        Id region = kNone;
        for (Id r = 0; r < static_cast<Id>(m.regions.size()); ++r) {
            if (free[at(r)].empty()) continue;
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
        if (g.mixed_share > 0) {
            for (Id n : neighbours(m, sector)) {
                if (other == kNone && m.sectors[at(n)].region != region) other = m.sectors[at(n)].region;
            }
            if (other != kNone && !rng.chance(g.mixed_share)) other = kNone;
        }

        const auto primaries = even ? rng.uniform_int(1, 4) : static_cast<std::int64_t>(rng.weighted(sizes)) + 1;
        for (std::int64_t i = 0; i < primaries; ++i) {
            const double orbit = 0.05 * static_cast<double>(i + 1), angle = rng.uniform(0, 2 * std::numbers::pi);
            const double px = sys.x + orbit * std::cos(angle), py = sys.y + orbit * std::sin(angle);
            const Id planet = add_planet(w, system, px, py, kNone);
            std::int64_t added = 1;
            if (rng.chance(g.moon_share)) {
                const auto moons = rng.uniform_int(1, 3);
                for (std::int64_t j = 0; j < moons; ++j) {
                    const double mo = 0.012 * static_cast<double>(j + 1), ma = rng.uniform(0, 2 * std::numbers::pi);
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

// A share of the systems, gen.fringe_share, is off the network: toward the map's edges and region borders, and the smaller
// ones, with chance in it (GEN-3, WLD-6).
void choose_fringe(World& w) {
    Map& m = w.map;
    Rng& rng = w.rng[Stream::WorldGen];
    const auto n = static_cast<Id>(m.systems.size());
    std::vector<std::pair<double, Id>> scored;
    Id sites = 0;  // enclaves, lodes and remotes are always off it (WLD-23, WLD-24)
    for (Id s = 0; s < n; ++s) {
        if (m.systems[at(s)].site != Site::Ordinary) {
            scored.emplace_back(-10, s);
            ++sites;
            continue;
        }
        const Sector& sec = m.sectors[at(m.systems[at(s)].sector)];
        const auto edge_dist = std::min({sec.col, m.width - 1 - sec.col, sec.row, m.height - 1 - sec.row});
        double score = 1 - std::min(edge_dist, 2) / 2.0;
        for (Id nb : neighbours(m, m.systems[at(s)].sector)) {
            if (m.sectors[at(nb)].region != sec.region) {
                score += 0.5;
                break;
            }
        }
        score += rng.uniform(0, w.config.gen.fringe_random);
        for (Id p : m.systems[at(s)].planets) score -= w.planets[at(p)].moon_of == kNone ? w.config.gen.fringe_small : 0;
        scored.emplace_back(-score, s);
    }
    std::sort(scored.begin(), scored.end());
    auto count = static_cast<Id>(std::llround(w.config.gen.fringe_share * n));
    count = std::min(std::max(count, sites), std::max<Id>(0, n - 2));  // keep a network to speak of
    for (Id i = 0; i < count; ++i) {
        const Id s = scored[at(i)].second;
        m.systems[at(s)].fringe = true;
        for (Id p : m.systems[at(s)].planets) w.planets[at(p)].fringe = true;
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
    RoadPlan(std::vector<std::pair<double, double>> places, double angle) : at_(std::move(places)), angle_(angle) {}

    const std::vector<std::pair<Id, Id>>& edges() const { return edges_; }

    // The big loop: the outline of all of them, less its sharp corners, drawn in to whoever is no great way off it.
    void loop(double detour) {
        std::vector<Id> ring = outline();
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
                for (Id c = 0; c < count(); ++c) {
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
        for (const double least : {angle_, angle_ * 0.6, 0.0}) {
            for (auto [length, e] : all) {
                if (part[at(e.first)] == part[at(e.second)] || !fits(e.first, e.second, least)) continue;
                add(e.first, e.second);
                merge(e.first, e.second);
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
    // The convex hull, going round.
    std::vector<Id> outline() const {
        std::vector<Id> order(at_.size());
        std::iota(order.begin(), order.end(), 0);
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
    std::vector<std::pair<Id, Id>> edges_;
};

// The roads between the interchanges (GEN-4). Where three or more meet an interchange, a junction takes them and the
// interchange hangs off it.
void make_lattice(World& w) {
    Map& m = w.map;
    for (Id g = 0; g < static_cast<Id>(m.groups.size()); ++g) {
        Group& group = m.groups[at(g)];
        if (m.systems[at(group.system)].fringe) continue;
        const Planet& holder = w.planets[at(group.holder)];
        // Set back from its holder (WLD-4, escape round): gen.gate_distance, log-normal
        // with gen.gate_spread, in a random direction.
        Rng& rng = w.rng[Stream::WorldGen];
        const double r = w.config.gen.gate_distance * std::exp(w.config.gen.gate_spread * rng.normal());
        const double a = rng.uniform(0, 2 * std::numbers::pi);
        m.nodes.push_back({.kind = NodeKind::Interchange, .x = holder.x + r * std::cos(a), .y = holder.y + r * std::sin(a), .group = g});
        group.node = static_cast<Id>(m.nodes.size() - 1);
    }
    const auto n = static_cast<Id>(m.nodes.size());
    if (n < 2) return;

    std::vector<std::pair<double, double>> places;
    for (const LatticeNode& node : m.nodes) places.emplace_back(node.x, node.y);
    RoadPlan plan(std::move(places), w.config.gen.lattice_angle);
    if (n >= w.config.gen.lattice_ring) plan.loop(w.config.gen.lattice_detour);
    plan.join();
    plan.shortcuts(static_cast<std::size_t>(std::llround(w.config.gen.lattice_loops * (n - 1))));
    std::vector<std::pair<Id, Id>> chosen = plan.edges();
    std::sort(chosen.begin(), chosen.end());

    for (auto [a, b] : chosen) m.edges.push_back({a, b, dist(m.nodes[at(a)].x, m.nodes[at(a)].y, m.nodes[at(b)].x, m.nodes[at(b)].y)});

    // Junctions.
    for (Id i = 0; i < n; ++i) {
        int degree = 0;
        for (const LatticeEdge& e : m.edges) degree += (e.a == i) + (e.b == i);
        if (degree < 3) continue;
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

// Within a group: each moon to its planet, and the planets in a chain by orbit.
void make_hop_lanes(World& w) {
    for (const Group& g : w.map.groups) {
        Id previous = kNone;
        for (Id p : g.planets) {
            const Planet& planet = w.planets[at(p)];
            const Id link = planet.moon_of != kNone ? planet.moon_of : previous;
            if (planet.moon_of == kNone) previous = p;
            if (link == kNone) continue;
            const Planet& other = w.planets[at(link)];
            w.map.hop_lanes.push_back({link, p, dist(planet.x, planet.y, other.x, other.y)});
        }
    }
}

// ---- GEN-7, GEN-8: seats of power and fuel prices ----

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
    make_regions(w);
    make_systems(w);
    make_groups(w);
    choose_fringe(w);
    assign_goods(w);
    for (Planet& p : w.planets) market::seed_skill(w.config, p);  // PRD-16
    choose_holders(w);
    make_lattice(w);
    make_hop_lanes(w);
    choose_seats(w);
    ships::make_catalogue(w);
    fealty::make_trees(w);
}

}  // namespace lattice::gen
