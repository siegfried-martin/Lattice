// What there is to talk about (DLG-3). Read-only, every bit of it (DLG-1).
#include "lattice/talk.hpp"

#include <algorithm>
#include <cmath>

#include "chars/characters.hpp"
#include "chars/ships.hpp"
#include "info/facts.hpp"
#include "lattice/market.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "war/armies.hpp"
#include "war/diplomacy.hpp"
#include "war/gates.hpp"
#include "war/risk.hpp"

namespace lattice::talk {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }
double days(const World& w, Time since) { return since == kNever ? 0.0 : static_cast<double>(w.now - since) / kDay; }
bool is_root(const World& w, Id p) {
    return p >= 0 && p < static_cast<Id>(w.planets.size()) && w.planets[at(p)].liege == kNone && !w.planets[at(p)].pirate;
}
// A planet's faction, as the game names them: its root, or the pirates.
Id side_of(const World& w, Id planet) { return w.planets[at(planet)].pirate ? kPirates : fealty::root_of(w, planet); }

}  // namespace

Speaker speaker(const World& w, Id id) {
    Speaker out;
    if (id < 0 || id >= static_cast<Id>(w.characters.size())) return out;
    const Character& c = w.characters[at(id)];
    out.culture = c.culture, out.risk = c.risk;
    out.root = chars::faction_of(w, c);
    out.from = c.last_planet;
    out.bound = c.route.empty() ? kNone : c.route.back().to_planet;
    if (out.bound == kNone && !c.trip.empty()) out.bound = c.trip.front().planet;
    if (the_player(w) != kNone && !is_player(w, id)) out.opinion = opinion::get(w, id, the_player(w));
    out.at_war = out.root >= 0 && !diplomacy::enemies(w, out.root).empty();
    if (out.from != kNone) {
        if (const PriceFact* f = info::find(c.facts, out.from)) out.mood = f->mood, out.level = f->level, out.seen = days(w, f->time);
    }
    if (c.cargo_qty > 0 && c.cargo_good < kGoodCount) out.cargo = c.cargo_good, out.paid = c.cargo_cost / c.cargo_qty;
    return out;
}

Deal deal(const World& w, Id id) {
    Deal out;
    if (id < 0 || id >= static_cast<Id>(w.characters.size())) return out;
    const Character& c = w.characters[at(id)];
    const bool drive = ships::fleet(w, c).lattice_drive;
    double best = 0;
    for (int g = 0; g < kLawfulGoodCount; ++g) {
        const auto gi = static_cast<std::size_t>(g);
        const PriceFact *low = nullptr, *high = nullptr;
        for (const PriceFact& f : c.facts.prices) {
            if (f.price[gi] <= 0 || w.planets[at(f.planet)].pirate) continue;
            // Somewhere to buy has some to sell; somewhere to sell is taking it.
            if (f.stock[gi] >= 1 && (!low || f.price[gi] < low->price[gi])) low = &f;
            if (!(f.refuses >> g & 1U) && (!high || f.price[gi] > high->price[gi])) high = &f;
        }
        if (!low || !high || low->planet == high->planet) continue;
        // The gap as a share of what it costs: a cheap good that doubles beats a dear one that gains a little.
        const double gain = (high->price[gi] - low->price[gi]) / low->price[gi];
        if (gain <= best) continue;
        best = gain;
        out = {.good = static_cast<Good>(g), .buy = low->planet, .sell = high->planet, .buy_price = low->price[gi], .sell_price = high->price[gi],
               .buy_days = days(w, low->time), .sell_days = days(w, high->time), .trip = w.derived.travel(low->planet, high->planet, drive)};
    }
    return out;
}

War war(const World& w, Id root) {
    War out;
    if (!is_root(w, root)) return out;
    const double own = diplomacy::faction_power(w, root);
    double most = -1;
    for (const Relation& r : w.relations) {
        if (r.state != DipState::War || (r.a != root && r.b != root)) continue;
        const std::size_t side = r.a == root ? 0 : 1;
        const Id enemy = side == 0 ? r.b : r.a;
        if (!is_root(w, enemy)) continue;
        const double theirs = diplomacy::faction_power(w, enemy);
        if (theirs <= most) continue;
        most = theirs;
        out = {.enemy = enemy, .strength = own / std::max(1.0, theirs), .lost = r.planets_lost[side], .taken = r.planets_lost[1 - side], .days = days(w, r.since)};
    }
    return out;
}

std::vector<Feud> feuds(const World& w) {
    std::vector<Feud> out;
    for (const Relation& r : w.relations) {
        if (r.state == DipState::Peace || !is_root(w, r.a) || !is_root(w, r.b)) continue;
        out.push_back({.a = r.a, .b = r.b, .truce = r.state == DipState::Ceasefire, .payer = r.state == DipState::Ceasefire && r.amount > 0 ? r.payer : kNone,
                       .days = days(w, r.since)});
    }
    return out;
}

std::vector<Trouble> troubles(const World& w, double x, double y, double range) {
    std::vector<Trouble> out;
    const auto far = [&](double px, double py) { return std::hypot(px - x, py - y); };
    const auto planet_far = [&](Id p) { return far(w.planets[at(p)].x, w.planets[at(p)].y); };
    // An id that lasts as long as the trouble does: its kind, what it's at, and for those that come again, when it began.
    const auto key = [](TroubleKind k, std::int64_t what, Time since = 0) {
        return (static_cast<std::int64_t>(k) << 56) ^ (what << 32) ^ (since / kHour & 0xffffffff);
    };
    for (Id s = 0; s < static_cast<Id>(w.sieges.size()); ++s) {
        const Siege& g = w.sieges[at(s)];
        if (!g.alive || g.node != kNone || g.army == kNone) continue;
        const double d = planet_far(g.planet);
        if (d > range) continue;
        const Army& a = w.armies[at(g.army)];
        out.push_back({.kind = TroubleKind::Siege, .planet = g.planet, .sector = w.planets[at(g.planet)].sector, .by = side_of(w, a.home),
                       .power = armies::power(w, a), .days = days(w, g.start), .distance = d, .id = key(TroubleKind::Siege, s)});
    }
    for (Id n = 0; n < static_cast<Id>(w.gates.size()); ++n) {
        const Gate& g = w.gates[at(n)];
        if (g.captor == kNone && g.dark == kNever) continue;
        const LatticeNode& node = w.map.nodes[at(n)];
        const double d = far(node.x, node.y);
        if (d > range) continue;
        const Id holder = gates::holder(w, n);
        const bool taken = g.captor != kNone;
        out.push_back({.kind = taken ? TroubleKind::GateTaken : TroubleKind::GateDark, .planet = holder, .node = n,
                       .sector = holder != kNone ? w.planets[at(holder)].sector : kNone, .by = taken ? side_of(w, g.captor) : kNone,
                       .days = days(w, taken ? g.since : g.dark), .distance = d,
                       .id = key(taken ? TroubleKind::GateTaken : TroubleKind::GateDark, n, taken ? g.since : g.dark)});
    }
    for (Id s = 0; s < static_cast<Id>(w.risk.size()); ++s) {
        const SectorRisk& r = w.risk[at(s)];
        if (r.raided == kNever || w.now - r.raided > 3 * kDay) continue;
        const Sector& sec = w.map.sectors[at(s)];
        const double d = far(sec.x, sec.y);
        if (d > range) continue;
        Id planet = kNone;
        if (sec.system != kNone && !w.map.systems[at(sec.system)].planets.empty()) planet = w.map.systems[at(sec.system)].planets.front();
        out.push_back({.kind = TroubleKind::Raid, .planet = planet, .sector = s, .by = kPirates, .power = r.risk, .days = days(w, r.raided), .distance = d,
                       .id = key(TroubleKind::Raid, s, r.raided)});
    }
    for (Id e = 0; e < static_cast<Id>(w.world_events.size()); ++e) {
        const WorldEvent& ev = w.world_events[at(e)];
        if (!ev.alive) continue;
        // The nearest of the planets it touches stands for it.
        Id nearest = kNone;
        double d = range;
        for (Id p : ev.planets) {
            if (planet_far(p) <= d) d = planet_far(p), nearest = p;
        }
        if (nearest == kNone) continue;
        const TroubleKind k = ev.kind == WorldEventKind::Bumper ? TroubleKind::Bumper : ev.kind == WorldEventKind::Festival ? TroubleKind::Festival : TroubleKind::Drought;
        out.push_back({.kind = k, .planet = nearest, .sector = w.planets[at(nearest)].sector, .good = k == TroubleKind::Festival ? kGoodCount : ev.good,
                       .days = days(w, ev.start), .distance = d, .id = key(k, e)});
    }
    for (Id i = 0; i < static_cast<Id>(w.armies.size()); ++i) {
        const Army& a = w.armies[at(i)];
        if (!a.alive || !a.guard || a.target == kNone) continue;
        const double d = planet_far(a.target);
        if (d > range) continue;
        out.push_back({.kind = TroubleKind::Guard, .planet = a.target, .sector = w.planets[at(a.target)].sector, .by = side_of(w, a.target),
                       .power = w.planets[at(a.target)].order, .days = days(w, a.formed), .distance = d, .id = key(TroubleKind::Guard, i)});
    }
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        const Planet& planet = w.planets[at(p)];
        if (planet.shortfall < 0.15 || planet.pirate) continue;
        const double d = planet_far(p);
        if (d > range) continue;
        // Whichever of its life support is dearest is what it's short of.
        Good worst = kLifeSupport[0];
        for (Good g : kLifeSupport) {
            if (market::price(w.config, planet, g) > market::price(w.config, planet, worst)) worst = g;
        }
        out.push_back({.kind = TroubleKind::Shortage, .planet = p, .sector = planet.sector, .good = worst, .power = planet.shortfall, .distance = d,
                       .id = key(TroubleKind::Shortage, p)});
    }
    std::stable_sort(out.begin(), out.end(), [](const Trouble& a, const Trouble& b) { return a.distance < b.distance; });
    return out;
}

}  // namespace lattice::talk
