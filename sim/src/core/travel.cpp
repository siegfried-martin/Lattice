#include "core/travel.hpp"

#include <algorithm>
#include <cmath>
#include <limits>
#include <utility>

namespace lattice::travel {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// The nodes nobody gets on or off at: rest stops, and where a road only bends (GEN-4).
std::vector<bool> road_only(const World& w) {
    std::vector<bool> out;
    for (const LatticeNode& n : w.map.nodes) out.push_back(n.kind == NodeKind::Rest || n.kind == NodeKind::Bend);
    // The junction of a rest stop is no more of a way out than the stop is.
    for (const LatticeEdge& e : w.map.edges) {
        if (e.length > 0) continue;
        if (out[at(e.a)] || out[at(e.b)]) out[at(e.a)] = out[at(e.b)] = true;
    }
    return out;
}

// The boost lanes: each gate's to the planets of its group (WLD-9), and each mouth's to its planet (WLD-26).
std::vector<std::pair<Id, Id>> boost_lanes(const World& w) {
    std::vector<std::pair<Id, Id>> out;  // planet, node
    if (w.config.travel.boost_speed <= 0) return out;  // 0: none
    for (const Group& g : w.map.groups) {
        for (Id p : g.lanes) out.emplace_back(p, g.node);
    }
    for (Id n = 0; n < static_cast<Id>(w.map.nodes.size()); ++n) {
        if (w.map.nodes[at(n)].kind == NodeKind::Mouth) out.emplace_back(w.map.nodes[at(n)].planet, n);
    }
    return out;
}

}  // namespace

// Dense Dijkstra over planets and Lattice nodes. Open space joins every pair, so the
// graph is complete; at v1 size that is a few hundred vertices, cheap to run per planet.
double boost_space(const World& w, double d) {
    const double gap = 2 * w.config.travel.boost_gap;
    return d <= gap ? d : gap;
}

double boost_days(const World& w, double d) {
    const auto& c = w.config.travel;
    const double space = boost_space(w, d);
    return space / c.space_speed + (d - space) / c.boost_speed;
}

Routes planet_routes(const World& w, bool lattice) {
    const auto& c = w.config.travel;
    const std::size_t np = w.planets.size(), nn = w.map.nodes.size(), n = np + nn;
    std::vector<double> x(n), y(n);
    for (std::size_t i = 0; i < np; ++i) x[i] = w.planets[i].x, y[i] = w.planets[i].y;
    for (std::size_t i = 0; i < nn; ++i) x[np + i] = w.map.nodes[i].x, y[np + i] = w.map.nodes[i].y;

    // Faster links than open space: the Lattice and hop lanes.
    struct Link {
        std::size_t to;
        double t;
        LegKind kind;
    };
    std::vector<std::vector<Link>> links(n);
    for (const LatticeEdge& e : w.map.edges) {
        if (!lattice) break;
        const double t = e.length / c.lattice_speed;
        links[np + at(e.a)].push_back({np + at(e.b), t, LegKind::Lattice});
        links[np + at(e.b)].push_back({np + at(e.a), t, LegKind::Lattice});
    }
    for (const HopLane& h : w.map.hop_lanes) {
        links[at(h.a)].push_back({at(h.b), c.hop_days, LegKind::Hop});
        links[at(h.b)].push_back({at(h.a), c.hop_days, LegKind::Hop});
    }
    // Lanes are open to everyone (WLD-11), a gate's to those who can't pass it too.
    for (auto [p, node] : boost_lanes(w)) {
        const std::size_t v = np + at(node);
        const double t = boost_days(w, std::hypot(x[at(p)] - x[v], y[at(p)] - y[v]));
        links[at(p)].push_back({v, t, LegKind::Boost});
        links[v].push_back({at(p), t, LegKind::Boost});
    }

    const std::vector<bool> inside = road_only(w);
    Routes out;
    out.days.resize(np * np);
    out.pred.resize(np * n);
    out.via.resize(np * n);
    std::vector<double> best(n);
    std::vector<bool> done(n);
    for (std::size_t src = 0; src < np; ++src) {
        std::fill(best.begin(), best.end(), std::numeric_limits<double>::max());
        std::fill(done.begin(), done.end(), false);
        best[src] = 0;
        std::int32_t* pred = &out.pred[src * n];
        std::uint8_t* via = &out.via[src * n];
        std::fill(pred, pred + n, -1);
        std::fill(via, via + n, static_cast<std::uint8_t>(LegKind::Space));
        for (std::size_t step = 0; step < n; ++step) {
            std::size_t u = n;
            for (std::size_t i = 0; i < n; ++i) {
                if (!done[i] && (u == n || best[i] < best[u])) u = i;
            }
            done[u] = true;
            for (std::size_t v = 0; v < n && !(u >= np && inside[u - np]); ++v) {
                if (done[v] || (v >= np && inside[v - np])) continue;
                const double t = best[u] + std::hypot(x[u] - x[v], y[u] - y[v]) / c.space_speed;
                if (t < best[v]) {
                    best[v] = t;
                    pred[v] = static_cast<std::int32_t>(u);
                    via[v] = static_cast<std::uint8_t>(LegKind::Space);
                }
            }
            for (const Link& l : links[u]) {
                if (!done[l.to] && best[u] + l.t < best[l.to]) {
                    best[l.to] = best[u] + l.t;
                    pred[l.to] = static_cast<std::int32_t>(u);
                    via[l.to] = static_cast<std::uint8_t>(l.kind);
                }
            }
        }
        for (std::size_t dst = 0; dst < np; ++dst) out.days[src * np + dst] = best[dst];
    }
    return out;
}

Tree tree_avoiding(const World& w, Id a, const std::vector<bool>& closed, bool board_at_start, bool lattice) {
    const auto& c = w.config.travel;
    const std::size_t np = w.planets.size(), nn = w.map.nodes.size(), n = np + nn;
    auto pos = [&](std::size_t v) {
        return v < np ? std::pair{w.planets[v].x, w.planets[v].y} : std::pair{w.map.nodes[v - np].x, w.map.nodes[v - np].y};
    };
    const std::size_t start = at(a);
    const std::vector<bool> inside = road_only(w);
    auto shut = [&](std::size_t v) { return v >= np && (inside[v - np] || (lattice && closed[v - np] && (board_at_start || v != start))); };
    std::vector<std::vector<std::pair<std::size_t, LegKind>>> links(n);
    for (const LatticeEdge& e : w.map.edges) {
        if (!lattice) break;
        links[np + at(e.a)].emplace_back(np + at(e.b), LegKind::Lattice);
        links[np + at(e.b)].emplace_back(np + at(e.a), LegKind::Lattice);
    }
    for (const HopLane& h : w.map.hop_lanes) {
        links[at(h.a)].emplace_back(at(h.b), LegKind::Hop);
        links[at(h.b)].emplace_back(at(h.a), LegKind::Hop);
    }
    for (auto [p, node] : boost_lanes(w)) {
        links[at(p)].emplace_back(np + at(node), LegKind::Boost);
        links[np + at(node)].emplace_back(at(p), LegKind::Boost);
    }
    std::vector<double> best(n, std::numeric_limits<double>::max());
    Tree tree;
    std::vector<std::int32_t>& pred = tree.pred;
    std::vector<LegKind>& via = tree.via;
    pred.assign(n, -1);
    via.assign(n, LegKind::Space);
    std::vector<bool> done(n, false);
    best[at(a)] = 0;
    for (std::size_t step = 0; step < n; ++step) {
        std::size_t u = n;
        for (std::size_t i = 0; i < n; ++i) {
            if (!done[i] && (u == n || best[i] < best[u])) u = i;
        }
        if (u == n || best[u] == std::numeric_limits<double>::max()) break;
        done[u] = true;
        const auto [ux, uy] = pos(u);
        for (std::size_t v = 0; v < n; ++v) {
            if (done[v] || shut(u) || shut(v)) continue;  // no getting on or off at a shut gate
            const auto [vx, vy] = pos(v);
            const double t = best[u] + std::hypot(ux - vx, uy - vy) / c.space_speed;
            if (t < best[v]) best[v] = t, pred[v] = static_cast<std::int32_t>(u), via[v] = LegKind::Space;
        }
        for (auto [v, kind] : links[u]) {
            if (done[v] || (u == start && !board_at_start && kind == LegKind::Lattice)) continue;
            if (kind == LegKind::Boost && (shut(u) || shut(v))) continue;  // a shut gate's boost too
            const auto [vx, vy] = pos(v);
            const double d = std::hypot(ux - vx, uy - vy);
            const double t = best[u] + (kind == LegKind::Hop     ? c.hop_days
                                        : kind == LegKind::Boost ? boost_days(w, d)
                                                                 : d / c.lattice_speed);
            if (t < best[v]) best[v] = t, pred[v] = static_cast<std::int32_t>(u), via[v] = kind;
        }
    }
    return tree;
}

std::vector<Step> path_in(const std::int32_t* pred, const LegKind* via, Id a, Id b) {
    if (pred[at(b)] < 0 && a != b) return {};
    std::vector<Step> out{{b, via[at(b)]}};
    while (out.back().vertex != a) {
        const std::int32_t p = pred[at(out.back().vertex)];
        out.push_back({p, via[at(p)]});
    }
    std::reverse(out.begin(), out.end());
    return out;
}

namespace {
constexpr std::size_t kDetours = 4000;  // kept at once: some megabytes
}  // namespace

std::vector<Step> path_avoiding(const World& w, Id a, Id b, const std::vector<bool>& closed, bool board_at_start, bool lattice) {
    // The map and which gates are shut decide the tree, so one that's been worked out holds until the map's another (rebuild_derived).
    auto& kept = w.derived.detours;
    if (kept.size() >= kDetours) kept.clear();
    const auto [it, fresh] = kept.try_emplace({a, board_at_start, lattice, closed});
    if (fresh) {
        Tree found = tree_avoiding(w, a, closed, board_at_start, lattice);
        it->second = {std::move(found.pred), std::move(found.via)};
    }
    const Derived::Detour& t = it->second;
    return path_in(t.pred.data(), t.via.data(), a, b);
}

std::vector<Step> path_off_lattice(const World& w, Id a, Id b) {
    const std::size_t n = w.planets.size() + w.map.nodes.size();
    return path_in(&w.derived.off_pred[at(a) * n], &w.derived.off_via[at(a) * n], a, b);
}

std::vector<std::int32_t> path(const World& w, Id a, Id b) {
    const std::size_t n = w.planets.size() + w.map.nodes.size();
    const std::int32_t* pred = &w.derived.route_pred[at(a) * n];
    std::vector<std::int32_t> out{b};
    while (out.back() != a) {
        const std::int32_t p = pred[at(out.back())];
        if (p < 0) return {};
        out.push_back(p);
    }
    std::reverse(out.begin(), out.end());
    return out;
}

}  // namespace lattice::travel
