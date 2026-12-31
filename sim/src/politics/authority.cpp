#include "politics/authority.hpp"

#include <algorithm>
#include <cmath>

#include "chars/missions.hpp"
#include "gen/worldgen.hpp"

namespace lattice::authority {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

}  // namespace

void weekly(World& w, Observer* observer) {
    const auto& a = w.config.authority;
    // Sectors by risk, those with a lawful planet on the network.
    std::vector<std::pair<double, Id>> risky;
    for (Id s = 0; s < static_cast<Id>(w.map.sectors.size()); ++s) {
        if (w.risk[at(s)].risk < a.risk_post) continue;
        risky.emplace_back(-w.risk[at(s)].risk, s);
    }
    std::sort(risky.begin(), risky.end());
    std::int64_t posted = 0;
    // The board's working capital comes first (MSN-7): what its loads cost counts in it, and
    // the fees it owes don't.
    const double kept = w.config.board.enabled ? w.config.board.capital : 0;
    double spare = std::min(w.authority.treasury, w.authority.treasury + w.authority.at_sea - w.authority.owed - kept);
    for (auto [neg, s] : risky) {
        if (posted >= a.contracts) break;
        const Id system = w.map.sectors[at(s)].system;
        if (system == kNone || w.map.systems[at(system)].fringe) continue;
        Id planet = kNone;
        for (Id p : w.map.systems[at(system)].planets) {
            if (!w.planets[at(p)].pirate) planet = p;
        }
        if (planet == kNone) continue;
        const double cost = a.pay * static_cast<double>(a.clear_days);
        if (spare < cost) break;
        if (missions::post_clearing(w, planet, observer)) ++posted, spare -= cost;
    }
    const auto& h = w.config.hunt;
    if (!h.enabled) return;
    std::vector<std::pair<double, Id>> wild;
    for (Id s = 0; s < static_cast<Id>(w.map.sectors.size()); ++s) {
        if (w.risk[at(s)].risk < h.risk_post) continue;
        const Id system = w.map.sectors[at(s)].system;
        const bool held = system != kNone && std::any_of(w.map.systems[at(system)].planets.begin(), w.map.systems[at(system)].planets.end(),
                                                         [&](Id p) { return !w.planets[at(p)].pirate; });
        if (!held) wild.emplace_back(-w.risk[at(s)].risk, s);
    }
    std::sort(wild.begin(), wild.end());
    for (auto [neg, s] : wild) {
        const Sector& sector = w.map.sectors[at(s)];
        Id near = kNone;
        double best = h.range;
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
            const Planet& pl = w.planets[at(p)];
            const double d = std::hypot(pl.x - sector.x, pl.y - sector.y);
            if (!pl.pirate && pl.governor != kNone && d <= best && (near == kNone || d < best)) near = p, best = d;
        }
        if (near == kNone || missions::hunted(w, near, s)) continue;
        const double most = h.pay * std::min(-neg, h.risk_max) * std::max(h.named_pay, static_cast<double>(h.kills));
        if (spare < most) break;
        missions::post_hunt(w, near, s, -neg, true, observer);
        spare -= most;
    }
}

bool home(const World& w, Id planet) {
    const Id common = gen::common_region(w);
    if (common == kNone || planet == kNone) return false;
    const Planet& p = w.planets[at(planet)];
    return p.region == common && w.map.systems[at(p.system)].site == Site::Ordinary;
}

}  // namespace lattice::authority
