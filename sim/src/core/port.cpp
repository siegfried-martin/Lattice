#include "lattice/port.hpp"

#include <algorithm>
#include <cmath>
#include <limits>
#include <tuple>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/missions.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "info/facts.hpp"
#include "lattice/market.hpp"
#include "pirates/pirates.hpp"
#include "politics/budget.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "politics/service.hpp"
#include "trade/board.hpp"
#include "trade/merchants.hpp"
#include "war/armadas.hpp"
#include "war/armies.hpp"
#include "war/combat.hpp"
#include "war/encounters.hpp"
#include "war/risk.hpp"

namespace lattice::port {

namespace {

constexpr double kSweepRange = 0.3;     // how near the middle of a sector the player has to come to have swept it
constexpr double kAreaRange = 1.5;      // how far off people still make a place busy, in sector widths
constexpr std::size_t kLoadsShown = 8;  // of the Authority's, on the board
// Traders who want an escort (TRD-15): how often new ones turn up, in days, how many at most, how far they're
// going, in sector widths, and how risky the way is at its worst.
constexpr Time kConvoyDays = 5;
constexpr int kConvoys = 2;
constexpr double kConvoyNear = 0.35, kConvoyFar = 2, kConvoyRisk = 0.2;
// Off the Lattice nobody can go round by it: more of them want one, and whatever's known of the way they take it to be this risky.
constexpr int kLoneConvoys = 3;
constexpr double kLoneRisk = 0.3;
constexpr double kConvoyRiskMost = 1.5;  // the pay stops rising here
constexpr double kHuntDays = 60;         // how long the player has to hunt a fleet down
constexpr double kHuntTrip = 15;         // and how long the way there and back in their ship can be, for the board to list it
// Bulk freight (MSN-7): a load this big pays the player at least this for each ton and day of the way as their ship
// goes, at reference speed, and more by the risk, whatever the Authority hopes to sell it for.
constexpr double kFreight = 0.1;
// Loads for a planet nearby that's short of something this one has to spare (MSN-7). A small one is wanted soon, and pays
// this many times what a passenger would for the trip.
constexpr double kReliefTons = 50, kReliefShip = 1000, kReliefDays = 8, kReliefPay = 1.5;  // the load, the biggest hold offered one, and how far
constexpr double kPartShip = 400, kPartFreight = 0.2;  // a hold this big that isn't up to bulk freight gets half a hold or more, at this for each ton and day
// Work whose way is this risky is dangerous, and a load then pays more (MSN-19). To look at a stranger's market, open space is taken to
// be kStrange at least.
constexpr double kDangerous = 0.25, kStrange = 0.5, kDangerPay = 1.5;
constexpr double kInTheOpen = 0.25;  // less open space than this on a trip by the Lattice, in sector widths, is only getting on and off it
constexpr double kWorthwhile = 0.5;  // a load that pays less than this share of a passenger's fare isn't on the board
// The Authority's messages (MSN-18): how often new ones turn up, in days, how many at most, how far, and the pay, as above.
constexpr Time kDispatchDays = 4;
constexpr int kDispatches = 2;
constexpr double kDispatchNear = 0.25, kDispatchFar = 12, kDispatchPay = 1.5;
constexpr double kAffords = 0.5;        // a planet that can't pay this share of what a job is worth doesn't put it up for the player
constexpr double kHurry = 2;            // a job's no rush to the player if they have this many times as long as they need
constexpr double kGate = 0.01, kLeastPrize = 200;  // a tournament's prize is no more than this share of the people's money, and no less than this
constexpr double kHeard = 1;             // days between word of a fleet the player is hunting

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

Character& me(World& w, Id player) { return w.characters[at(player)]; }
const Character& me(const World& w, Id player) { return w.characters[at(player)]; }

// The player, landed somewhere.
bool here(const World& w, Id player) { return is_player(w, player) && me(w, player).planet != kNone; }

const Mission* current(const World& w, Id player) {
    if (!is_player(w, player) || me(w, player).mission == kNone) return nullptr;
    const Mission& m = w.missions[at(me(w, player).mission)];
    return m.state == MissionState::Taken ? &m : nullptr;
}

bool sweep(const Mission& m) { return missions::border_scout(m); }
bool patrol(const Mission& m) { return m.kind == MissionKind::Security; }
bool hunt(const Mission& m) { return m.kind == MissionKind::Hunt && m.quarry == kNone; }
bool fleet_hunt(const Mission& m) { return m.quarry != kNone; }
bool escort(const Mission& m) { return m.kind == MissionKind::Escort; }
bool enlisted(const Mission& m) { return m.kind == MissionKind::Enlist; }
// Paid where it ends, by whoever is there: no way back to make.
bool one_way(const Mission& m) {
    return m.kind == MissionKind::Passenger || missions::dispatch(m) || m.kind == MissionKind::Order || m.kind == MissionKind::Supply || m.kind == MissionKind::Haul || escort(m);
}

double need(const World& w, const Mission& m) {
    if (fleet_hunt(m) || escort(m)) return 1;
    if (hunt(m)) return static_cast<double>(m.kills);
    if (patrol(m)) return missions::work_days(w, m);
    if (sweep(m)) return m.sector2 != kNone ? 2 : 1;
    return 0;
}

bool ready(const World& w, const Mission& m) { return m.progress >= need(w, m) - 1e-6; }

// What the game can act out so far, of what's posted for one taker. Hunts for real fleets are listed apart.
bool playable(const Mission& m) {
    if (m.alarm || m.quarry != kNone) return false;
    switch (m.kind) {
        case MissionKind::Courier:
        case MissionKind::Scout:
        case MissionKind::Security:
        case MissionKind::Passenger:
        case MissionKind::Order:
        case MissionKind::Supply:
        case MissionKind::Haul:
        case MissionKind::Hunt:
        case MissionKind::Charter: return true;
        default: return false;
    }
}

// How long traders take over it, in open space at a freighter's speed.
double convoy_days(const World& w, const Mission& m) {
    const Planet &a = w.planets[at(m.at)], &b = w.planets[at(m.target)];
    return std::hypot(a.x - b.x, a.y - b.y) / w.map.variants[at(ships::variant(w.map, a.region, ShipClass::Hauler))].speed;
}

// The worst risk on a straight line, where nowhere counts as less than `least`.
double line_risk(const World& w, double x0, double y0, double x1, double y1, double least = 0) {
    double worst = least;
    const int n = std::max(6, static_cast<int>(std::ceil(std::hypot(x1 - x0, y1 - y0) * 2)));
    for (int i = 0; i <= n; ++i) {
        const double k = static_cast<double>(i) / n;
        worst = std::max(worst, w.risk[at(risk::sector_at(w.map, std::lerp(x0, x1, k), std::lerp(y0, y1, k)))].risk);
    }
    return worst;
}

double line_risk(const World& w, const Planet& a, const Planet& b) { return line_risk(w, a.x, a.y, b.x, b.y); }

// The worst risk between two planets on the way the player's ship would go: straight there, or by the Lattice, which is
// safe (WLD-2), and so are a gate's boost lanes while they're lit (WLD-9). Then only what's flown in open space counts, if it's any distance.
double way_risk(const World& w, Id player, Id from, Id to, double least = 0) {
    const Character& c = me(w, player);
    std::vector<Leg> legs;
    if (move::uses_lattice(w, c)) legs = move::plan(w, chars::faction_of(w, c), from, to, &c.facts, true);
    if (std::none_of(legs.begin(), legs.end(), [](const Leg& l) { return l.kind == LegKind::Lattice; })) {
        const Planet &a = w.planets[at(from)], &b = w.planets[at(to)];
        return line_risk(w, a.x, a.y, b.x, b.y, least);
    }
    double worst = 0, open = 0;
    for (const Leg& l : legs) {
        if (l.kind == LegKind::Lattice || (l.gate != kNone && w.gates[at(l.gate)].dark == kNever)) continue;
        worst = std::max(worst, line_risk(w, l.x0, l.y0, l.x1, l.y1, least));
        open += std::hypot(l.x1 - l.x0, l.y1 - l.y0);
    }
    return open < kInTheOpen ? 0 : worst;
}

// How dangerous work between two planets is, or 0 if it's no more so than usual.
double peril(const World& w, Id player, Id from, Id to, double least = 0) {
    const double risk = way_risk(w, player, from, to, least);
    return risk >= kDangerous ? risk : 0;
}

// The traders at the player's planet who'd like an escort just now. Nobody the simulation knows, so what they are
// comes from the place and the date, and looking changes nothing (ARC-6).
std::vector<Mission> convoys(const World& w, Id player) {
    std::vector<Mission> out;
    const Id here = me(w, player).planet;
    const Planet& p = w.planets[at(here)];
    if (p.pirate || p.siege != kNone || p.governor == kNone) return out;
    const bool alone = w.map.systems[at(p.system)].fringe;
    std::vector<std::pair<Id, double>> ways;
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        const Planet& to = w.planets[at(q)];
        const double d = std::hypot(to.x - p.x, to.y - p.y);
        if (q == here || to.pirate || to.siege != kNone || d < kConvoyNear || d > kConvoyFar) continue;
        const double known = line_risk(w, p, to), risk = alone || w.map.systems[at(to.system)].fringe ? std::max(known, kLoneRisk) : known;
        if (risk >= kConvoyRisk) ways.emplace_back(q, risk);
    }
    if (ways.empty()) return out;
    const Time slot = w.now / (kConvoyDays * kDay);
    for (int i = 0; i < (alone ? kLoneConvoys : kConvoys); ++i) {
        Rng draw(static_cast<std::uint64_t>(slot) * 1000003u + static_cast<std::uint64_t>(here) * 131u + static_cast<std::uint64_t>(i));
        const auto [to, risk] = ways[static_cast<std::size_t>(draw.uniform_int(0, static_cast<std::int64_t>(ways.size()) - 1))];
        const auto ships = static_cast<double>(draw.uniform_int(1, 3));
        const auto same = [&, to = to](const Mission& m) { return escort(m) && m.at == here && m.target == to; };
        if (std::any_of(out.begin(), out.end(), same)) continue;
        // Not again once the player has been.
        if (std::any_of(w.missions.begin(), w.missions.end(), [&](const Mission& m) { return same(m) && is_player(w, m.taker) && m.taken / (kConvoyDays * kDay) == slot; })) continue;
        Mission m{.kind = MissionKind::Escort, .level = MissionLevel::Planet, .poster = p.governor, .at = here, .target = to,
                  .posted = w.now, .expires = w.now, .qty = ships};
        m.unit = risk;
        m.power = w.config.hunt.power * std::min(risk, w.config.hunt.risk_max);
        m.pay = m.base_pay = w.config.security.pay * convoy_days(w, m) * (0.5 + std::min(risk, kConvoyRiskMost));
        out.push_back(m);
    }
    return out;
}

// The messages the Trade Authority has for the planets nearby (MSN-18): what its computer here knows of prices and
// risks. Which there are comes from the place and the date, as with the traders above.
std::vector<Mission> dispatches(const World& w, Id player) {
    std::vector<Mission> out;
    const Id here = me(w, player).planet;
    const Planet& p = w.planets[at(here)];
    if (!w.config.board.enabled || p.pirate || p.siege != kNone) return out;
    std::vector<Id> near;
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        const Planet& to = w.planets[at(q)];
        if (q == here || to.pirate || to.siege != kNone || !missions::local(w, here, q)) continue;
        const double days = w.derived.travel(here, q, false);
        if (days >= kDispatchNear && days <= kDispatchFar) near.push_back(q);
    }
    if (near.empty()) return out;
    const Time slot = w.now / (kDispatchDays * kDay);
    for (int i = 0; i < kDispatches; ++i) {
        Rng draw(static_cast<std::uint64_t>(slot) * 1000033u + static_cast<std::uint64_t>(here) * 137u + static_cast<std::uint64_t>(i));
        const Id to = near[static_cast<std::size_t>(draw.uniform_int(0, static_cast<std::int64_t>(near.size()) - 1))];
        const auto same = [&](const Mission& m) { return missions::dispatch(m) && m.at == here && m.target == to; };
        if (std::any_of(out.begin(), out.end(), same)) continue;
        if (std::any_of(w.missions.begin(), w.missions.end(), [&](const Mission& m) { return same(m) && is_player(w, m.taker) && m.taken / (kDispatchDays * kDay) == slot; })) continue;
        Mission m{.kind = MissionKind::Courier, .level = MissionLevel::Planet, .at = here, .target = to, .posted = w.now, .expires = w.now, .authority = true};
        m.pay = m.base_pay = kDispatchPay * w.config.passenger.fare * std::max(1.0, w.derived.travel(here, to, false));
        out.push_back(m);
    }
    return out;
}

// Every pirate fleet the faction in charge here wants hunted down (PIR-23), by a mission for it.
std::vector<Id> wanted_fleets(const World& w, Id player) {
    std::vector<Id> out;
    const Id root = fealty::root_of(w, me(w, player).planet);
    if (root < 0 || w.planets[at(root)].pirate || w.planets[at(root)].governor == kNone) return out;
    for (Id id = 0; id < static_cast<Id>(w.missions.size()); ++id) {
        const Mission& m = w.missions[at(id)];
        if (!fleet_hunt(m) || m.caught || is_player(w, m.taker) || (m.state != MissionState::Open && m.state != MissionState::Taken)) continue;
        if (fealty::root_of(w, m.at) != root || !w.characters[at(m.quarry)].alive || w.characters[at(m.quarry)].ships.empty()) continue;
        if (std::none_of(out.begin(), out.end(), [&](Id o) { return w.missions[at(o)].quarry == m.quarry; })) out.push_back(id);
    }
    return out;
}

// The same hunt for the player, paid by what they destroy of it.
Mission own_hunt(const World& w, Id player, const Mission& m) {
    const SectorRisk& s = w.risk[at(m.sector)];
    Mission mine{.kind = MissionKind::Hunt, .level = MissionLevel::Planet, .poster = m.poster, .at = me(w, player).planet, .target = me(w, player).planet,
                 .base_pay = w.config.hunt.fleet_share * m.unit, .posted = w.now, .expires = w.now + 7 * kDay, .sortie = true, .unit = m.unit,
                 .sector = m.sector, .kills = m.kills, .power = m.power, .quarry = m.quarry};
    mine.seen_x = w.map.sectors[at(m.sector)].x, mine.seen_y = w.map.sectors[at(m.sector)].y;
    mine.seen = s.raider == m.quarry ? s.raided : m.posted;
    return mine;
}

// Word of the fleet the player is after, if it's near enough to here for anyone to have seen it.
void hear(World& w, Mission& m, double x, double y) {
    const Character& q = w.characters[at(m.quarry)];
    if (!q.alive || (q.planet == kNone && q.route.empty())) return;
    std::pair<double, double> p;
    if (q.planet != kNone) p = {w.planets[at(q.planet)].x, w.planets[at(q.planet)].y};
    else if (q.battle != kNone) p = {w.battles[at(q.battle)].x, w.battles[at(q.battle)].y};
    else p = move::position(w, q);
    if (std::hypot(p.first - x, p.second - y) > w.config.hunt.track) return;
    m.seen_x = p.first, m.seen_y = p.second, m.seen = w.now, m.seen_at = q.planet;
}

// Time with an army, or what it offers: `m` is the player's own papers, or nullptr.
Job describe_army(const World& w, Id player, Id army, const Mission* m) {
    const Army& a = w.armies[at(army)];
    Job j{.kind = MissionKind::Enlist, .at = a.guard ? a.target : a.home, .to = a.next != kNone ? a.next : a.target};
    j.army = army, j.guard = a.guard, j.relief = a.relief, j.action = a.action;
    j.army_at = a.guard && a.planet == kNone && a.route.empty() ? a.target : a.planet, j.gate = a.target_node;
    std::tie(j.army_x, j.army_y) = armies::position(w, a);
    j.leaves = static_cast<double>(std::max(a.until, a.formed + (a.until > a.formed ? 0 : (a.relief ? w.config.armada.rally_days : w.config.army.muster_days) * kDay)) - w.now) / kDay;
    j.strength = armies::power(w, a), j.hoped = a.plan_power;
    for (Id c : a.called) j.strength += ships::fleet(w, w.characters[at(c)]).combat;
    const double with = j.strength + (m ? 0 : ships::fleet(w, me(w, player)).combat);
    j.pay = a.sponsor == player ? 0 : a.wage * budget::stipend(w, me(w, player)) / static_cast<double>(w.config.time.payment_days) * armies::guard_share(a, with);
    j.days = 1, j.allowed = std::max(0.0, j.leaves);
    j.pay *= w.config.player.pay;
    j.drive = !a.relief && !a.guard && a.commissioner != kNone && ships::fleet(w, w.characters[at(a.commissioner)]).lattice_drive;
    if (!m) return j;
    j.joined = m->seen != kNever;
    j.beside = j.joined && w.now - m->seen < kDay / 4;
    j.served = m->progress, j.earned = m->dealt;
    j.deadline = j.joined ? kNever : m->deadline;
    j.outbound = m->outbound;
    return j;
}

// Whether a job between two planets, `ways` trips long, takes a Lattice Drive: open space doesn't lead there, or the player's
// ship would be too long about it.
bool by_lattice(const World& w, Id player, Id from, Id to, int ways, double allowed) {
    const double speed = std::max(1e-9, ships::fleet(w, me(w, player)).speed);
    return w.derived.travel(from, to, false) * w.config.travel.space_speed / speed * ways > allowed;
}

// What the planets nearby are short of, by what the Authority's computer here believes, and this one isn't: for each, the
// good it has least of for its needs. A small load for a small ship, for one that's badly off, and as much as fits for a
// big one, for any with room for it (MSN-7).
void add_relief(const World& w, Id player, std::vector<board::Load>& out) {
    const Character& c = me(w, player);
    const Planet& p = w.planets[at(c.planet)];
    const double hold = ships::fleet(w, c).cargo;
    if (!w.config.board.enabled || p.pirate || p.siege != kNone || hold <= 0 || c.cargo_qty > 0 || c.mission != kNone || board::stake(w) <= 0) return;
    for (const PriceFact& f : w.authority.stores[at(c.planet)].prices) {
        const Planet& to = w.planets[at(f.planet)];
        if (f.planet == c.planet || to.pirate || to.siege != kNone || !missions::local(w, c.planet, f.planet)) continue;
        const double days = w.derived.travel(c.planet, f.planet, false);
        for (const bool small : {true, false}) {
            if (small ? hold > kReliefShip || days > kReliefDays : hold < kPartShip || days > board::kBulkNear) continue;
            const double most = small ? std::min(hold, kReliefTons) : hold, least_load = small ? kReliefTons / 3 : std::min(board::kBulk, hold / 2);
            Good good = kGoodCount;
            double least = small ? w.config.board.rush_fill : 1, qty = 0;
            for (int i = 0; i < kLawfulGoodCount; ++i) {
                const auto g = static_cast<Good>(i);
                const double wants = market::reserve(w.config, to, g), here = market::reserve(w.config, p, g);
                if (wants <= 0 || ((f.refuses | f.depot) >> i & 1u) || f.stock[at(i)] >= least * wants) continue;
                // A small load goes from anywhere that has twice as much for its needs; a big one only out of a surplus.
                const double spare = small ? p.stock[g] > 2 * here * f.stock[at(i)] / wants ? market::sellable(w.config, p, g) : 0
                                           : std::min(market::sellable(w.config, p, g), p.stock[g] - here);
                const double fits = std::min({most, spare, (small ? 1 : 2) * wants - f.stock[at(i)]});
                if (fits < least_load) continue;
                if (std::any_of(out.begin(), out.end(), [&](const board::Load& l) { return l.to == f.planet && l.good == g; })) continue;
                good = g, least = f.stock[at(i)] / wants, qty = fits;
            }
            if (good == kGoodCount) continue;
            Planet then = to;
            then.stock[good] = f.stock[good];
            board::Load l{.to = f.planet, .good = good, .qty = qty, .rush = small, .relief = small};
            l.sale = market::sell(then, w.config, good, qty, 0).money;
            l.stale = 1 + static_cast<double>(w.now - f.time) / kDay / w.config.board.stale_days;
            if (small) l.fee = kReliefPay * w.config.passenger.fare * std::max(1.0, days);
            else if (qty < board::kBulk) l.fee = kPartFreight * qty * std::max(1.0, days);
            l.cut = -l.fee;
            out.push_back(l);
        }
    }
}

// The Authority's loads for the player's hold, at what they pay them.
std::vector<board::Load> player_loads(const World& w, Id player) {
    std::vector<board::Load> out = merchant::loads(w, player);
    const bool road = ships::fleet(w, me(w, player)).lattice_drive;
    if (!road) std::erase_if(out, [&](const board::Load& l) { return !missions::local(w, me(w, player).planet, l.to); });
    // What a small ship takes to a planet that's badly short is relief too, and has to be there soon.
    const double hold = ships::fleet(w, me(w, player)).cargo;
    for (board::Load& l : out) {
        const auto& prices = w.authority.stores[at(me(w, player).planet)].prices;
        const auto f = std::find_if(prices.begin(), prices.end(), [&](const PriceFact& x) { return x.planet == l.to; });
        const double days = w.derived.travel(me(w, player).planet, l.to, false);
        if (f == prices.end() || hold > kReliefShip || days > kReliefDays || !missions::local(w, me(w, player).planet, l.to)) continue;
        if (f->stock[at(l.good)] >= w.config.board.rush_fill * market::reserve(w.config, w.planets[at(l.to)], l.good)) continue;
        const double fee = std::max(l.fee, kReliefPay * w.config.passenger.fare * std::max(1.0, days));
        l.rush = l.relief = true, l.cut -= fee - l.fee, l.fee = fee;
    }
    add_relief(w, player, out);
    for (board::Load& l : out) {
        if (l.qty < board::kBulk) {
            if (peril(w, player, me(w, player).planet, l.to) > 0) l.cut -= (kDangerPay - 1) * l.fee, l.fee *= kDangerPay;
            continue;
        }
        const double open = w.derived.travel(me(w, player).planet, l.to, false);
        const double days = std::max(1.0, road ? std::min(open, w.derived.travel(me(w, player).planet, l.to)) : open);
        const double freight = kFreight * l.qty * days * (1 + std::min(way_risk(w, player, me(w, player).planet, l.to), kConvoyRiskMost));
        l.bulk = true;
        if (freight > l.fee) l.cut -= freight - l.fee, l.fee = freight;
    }
    std::erase_if(out, [&](const board::Load& l) {
        return l.fee < kWorthwhile * w.config.passenger.fare * std::max(1.0, move::trip_days(w, me(w, player), me(w, player).planet, l.to));
    });
    return out;
}

Job describe(const World& w, Id player, Id id, const Mission& m) {
    if (enlisted(m)) {
        Job j = describe_army(w, player, m.army, &m);
        j.id = id;
        if (j.to == kNone) j.to = m.target;
        return j;
    }
    Job j{.id = id, .kind = m.kind, .at = m.at, .to = m.target, .good = m.good, .qty = m.qty, .unit = m.unit};
    j.sector = m.sector, j.sector2 = m.sector2;
    if (patrol(m)) j.sector = w.planets[at(m.target)].sector;
    j.pay = m.state == MissionState::Open ? missions::pay_now(w, m) : m.pay;
    j.pay *= w.config.player.pay;
    if (escort(m)) {
        j.pay = m.pay * w.config.player.pay, j.danger = m.unit, j.local = true;
        j.days = j.mine = convoy_days(w, m), j.allowed = w.config.mission.deadline_mult * j.days;
    } else {
        j.days = missions::trip_days(w, m);
        j.mine = missions::own_days(w, player, m), j.allowed = missions::time_allowed(w, m), j.rush = missions::rushed(w, m) && j.allowed < kHurry * j.mine;
        j.local = sweep(m) || hunt(m) || (m.target != kNone && !patrol(m) && missions::local(w, m.at, m.target));
        if (patrol(m) || (!j.local && (m.kind == MissionKind::Courier || m.kind == MissionKind::Scout))) j.drive = true;  // nobody's sent without (MSN-13)
        if (m.kind == MissionKind::Scout && !sweep(m)) j.danger = peril(w, player, m.at, m.target, kStrange);
        else if (m.kind == MissionKind::Haul) j.danger = peril(w, player, m.at, m.target);
        if (!j.drive && m.target != kNone && need(w, m) <= 0) j.drive = by_lattice(w, player, m.at, m.target, one_way(m) ? 1 : 2, j.allowed);
    }
    j.need = need(w, m), j.done = std::min(m.progress, j.need);
    j.over = ready(w, m);
    j.found = sweep(m) && missions::enemy_armies(w, m) > 0;
    j.power = hunt(m) || fleet_hunt(m) || escort(m) ? m.power : 0;
    if (fleet_hunt(m)) {
        j.quarry = m.quarry, j.done = std::min(1.0, m.dealt / std::max(1.0, m.unit));
        j.seen_x = m.seen_x, j.seen_y = m.seen_y, j.seen = m.seen, j.seen_at = m.seen_at;
        j.sector = risk::sector_at(w.map, m.seen_x, m.seen_y);
        // There, and back to be paid; the fighting is up to them.
        const Planet& p = w.planets[at(m.at)];
        j.mine = 2 * std::hypot(m.seen_x - p.x, m.seen_y - p.y) / std::max(1e-9, ships::fleet(w, me(w, player)).speed);
        j.allowed = kHuntDays, j.rush = false, j.local = true;
        // On the board it ranks by what someone of the player's strength can expect of it.
        j.days = std::max(10.0, j.mine) * std::max(1.0, m.power / std::max(0.1, ships::fleet(w, me(w, player)).combat));
    }
    j.named = m.named, j.authority = m.authority, j.alone = one_way(m);
    j.deadline = m.deadline;
    j.outbound = j.need > 0 ? !ready(w, m) : m.outbound;
    return j;
}

void clear_hold(Character& c) { c.cargo_qty = 0, c.cargo_cost = 0, c.cargo_good = kGoodCount; }

}  // namespace

// ---- The market ----

double hold(const World& w, Id player) { return !is_player(w, player) ? 0 : ships::fleet(w, me(w, player)).cargo; }

double room(const World& w, Id player) {
    if (!is_player(w, player)) return 0;
    double used = me(w, player).cargo_qty;
    const Mission* m = current(w, player);
    if (m && m->kind == MissionKind::Passenger) used += m->qty / w.config.migrate.per_ton;
    return std::max(0.0, hold(w, player) - used);
}

bool sealed(const World& w, Id player) {
    const Mission* m = current(w, player);
    return m && (m->kind == MissionKind::Haul || m->kind == MissionKind::Supply || m->kind == MissionKind::Charter);
}

std::vector<Listing> market(const World& w, Id player) {
    std::vector<Listing> out;
    if (!here(w, player)) return out;
    const Character& c = me(w, player);
    const Planet& p = w.planets[at(c.planet)];
    Facts known;
    known.prices = c.facts.prices;
    if (!p.pirate && w.config.board.enabled) info::merge_markets(known, w.authority.stores[at(c.planet)]);
    struct Far {
        const PriceFact* fact;
        double days, keep;  // the trip, and what's left of a price after the spread and tax
    };
    std::vector<Far> far;
    for (const PriceFact& f : known.prices) {
        if (f.planet == c.planet || w.planets[at(f.planet)].pirate) continue;
        const double days = move::trip_days(w, c, c.planet, f.planet);
        if (days < 1e6) far.push_back({&f, days, 1 - w.config.price.spread / 2});
    }
    const double dock = w.config.merchant.dock_hours / 24;
    for (int i = 0; i < kLawfulGoodCount; ++i) {
        const auto g = static_cast<Good>(i);
        const double tax = market::tax(w.config, p, g);
        Listing l{.good = g, .buy = market::ask(w.config, p, g) * (1 + tax), .stock = market::sellable(w.config, p, g)};
        const bool wanted = kind_of(g) == GoodKind::Luxury || market::reserve(w.config, p, g) > 0;
        l.sell = wanted && p.citizens > 0 ? market::bid(w.config, p, g) * (1 - tax) : 0;
        const bool aboard = c.cargo_qty > 0 && c.cargo_good == g;
        double best = 0;
        for (const Far& f : far) {
            if ((f.fact->refuses >> i) & 1u) continue;
            const double price = f.fact->price[at(i)] * f.keep * (1 - w.planets[at(f.fact->planet)].tax_rate);
            const double score = (aboard ? price : price - l.buy) / (f.days + dock);
            if (score <= best) continue;
            best = score;
            l.best = f.fact->planet, l.best_price = price, l.best_days = f.days;
            l.best_age = static_cast<double>(w.now - f.fact->time) / kDay;
        }
        out.push_back(l);
    }
    return out;
}

Deal quote_buy(const World& w, Id player, Good g, double qty, double max_unit) {
    if (!here(w, player) || sealed(w, player) || g >= kLawfulGoodCount || (me(w, player).cargo_qty > 0 && me(w, player).cargo_good != g)) return {};
    const market::Fill f = market::quote_buy(w.planets[at(me(w, player).planet)], w.config, g, std::min(qty, room(w, player)), std::max(0.0, me(w, player).wealth), max_unit);
    return {f.qty, f.money};
}

Deal buy(World& w, Id player, Good g, double qty, double max_unit) {
    if (!here(w, player) || sealed(w, player) || g >= kLawfulGoodCount) return {};
    const double had = me(w, player).wealth;
    const double got = merchant::buy(w, player, g, std::min(qty, room(w, player)), max_unit);
    return {got, had - me(w, player).wealth};
}

Deal sell(World& w, Id player, double qty) {
    if (!here(w, player) || sealed(w, player)) return {};
    const double had = me(w, player).wealth;
    const double gone = merchant::sell(w, player, qty);
    return {gone, me(w, player).wealth - had};
}

double dump(World& w, Id player) {
    if (!here(w, player) || sealed(w, player) || me(w, player).cargo_qty <= 0) return 0;
    const double gone = me(w, player).cargo_qty;
    w.ledger.destroyed[me(w, player).cargo_good] += gone;
    clear_hold(me(w, player));
    return gone;
}

// ---- The shipyard ----

std::vector<Offer> yard(const World& w, Id player, bool everything) {
    std::vector<Offer> out;
    if (!here(w, player) || me(w, player).ships.empty()) return out;
    const Character& c = me(w, player);
    const Planet& p = w.planets[at(c.planet)];
    const double back = trade_in_value(w, player), used = hold(w, player) - room(w, player);
    const double others = hold(w, player) - w.map.variants[at(c.ships[0])].cargo;
    for (int cls = 0; cls < kShipClassCount; ++cls) {
        if (!everything && !ships::stocked(w, c.planet, static_cast<ShipClass>(cls))) continue;  // WLD-17
        Offer o{.variant = ships::variant(w.map, p.region, static_cast<ShipClass>(cls))};
        o.cost = chars::hull_cost(w, player, o.variant);
        if (p.siege != kNone) o.why = "Under siege: nothing for sale";
        else if (o.variant == c.ships[0]) o.why = "Yours";
        else if (others + w.map.variants[at(o.variant)].cargo < used - 1e-6) o.why = "Your cargo won't fit";
        else if (c.wealth + back < o.cost) o.why = "Not enough credits";
        if (p.siege != kNone) o.why_add = "Under siege: nothing for sale";
        else if (static_cast<std::int64_t>(c.ships.size()) >= w.config.fleet.max_ships) o.why_add = "You can't lead any more ships";
        else if (c.wealth < o.cost) o.why_add = "Not enough credits";
        out.push_back(o);
    }
    return out;
}

double trade_in_value(const World& w, Id player, std::size_t slot) { return !is_player(w, player) || slot >= me(w, player).ships.size() ? 0 : chars::resale_of(w, me(w, player), slot); }

bool buy_ship(World& w, Id player, Id variant, bool everything) {
    for (const Offer& o : yard(w, player, everything)) {
        if (o.variant == variant) return o.why == nullptr && chars::trade_in(w, player, variant);
    }
    return false;
}

bool add_ship(World& w, Id player, Id variant, bool everything) {
    for (const Offer& o : yard(w, player, everything)) {
        if (o.variant == variant) return o.why_add == nullptr && chars::add_ship(w, player, variant);
    }
    return false;
}

const char* why_not_sell(const World& w, Id player, std::size_t slot) {
    if (!here(w, player) || slot >= me(w, player).ships.size()) return "It isn't here";
    if (w.planets[at(me(w, player).planet)].siege != kNone) return "Under siege: nobody's buying";
    if (me(w, player).ships.size() < 2) return "It's the only one you have";
    if (hold(w, player) - w.map.variants[at(me(w, player).ships[slot])].cargo < hold(w, player) - room(w, player) - 1e-6) return "Your cargo won't fit in the rest";
    return nullptr;
}

double sell_ship(World& w, Id player, std::size_t slot) { return why_not_sell(w, player, slot) == nullptr ? chars::sell_ship(w, player, slot) : 0; }

bool fly(World& w, Id player, std::size_t slot) {
    if (!here(w, player) || slot >= me(w, player).ships.size()) return false;
    std::vector<Id>& s = me(w, player).ships;
    if (!kept(w, player).refits.empty()) {  // what each has on it goes with it (MIL-37)
        kept_mut(w, player).refits.resize(std::max(kept_mut(w, player).refits.size(), slot + 1));
        std::rotate(kept_mut(w, player).refits.begin(), kept_mut(w, player).refits.begin() + static_cast<std::ptrdiff_t>(slot), kept_mut(w, player).refits.begin() + static_cast<std::ptrdiff_t>(slot) + 1);
    }
    std::rotate(s.begin(), s.begin() + static_cast<std::ptrdiff_t>(slot), s.begin() + static_cast<std::ptrdiff_t>(slot) + 1);
    return true;
}

// ---- The outfitter (MIL-37) ----

bool sells_part(const World& w, Id player, ShipCulture whose, std::uint32_t what) { return here(w, player) && ships::part_stocked(w, me(w, player).planet, whose, what); }

std::string parts_of(const World& w, Id player, std::size_t slot) {
    const Refit* r = !is_player(w, player) ? nullptr : ships::refit_of(w, me(w, player), slot);
    return r != nullptr ? r->parts : std::string{};
}

const char* why_not_refit(const World& w, Id player, std::size_t slot, double cost) {
    if (!here(w, player) || slot >= me(w, player).ships.size()) return "It isn't here";
    if (w.planets[at(me(w, player).planet)].siege != kNone) return "Under siege: the yard is shut";
    if (cost > me(w, player).wealth) return "Not enough credits";
    return nullptr;
}

bool refit(World& w, Id player, std::size_t slot, std::string parts, double cost, double worth) {
    if (!std::isfinite(cost) || !std::isfinite(worth) || why_not_refit(w, player, slot, cost) != nullptr) return false;
    me(w, player).wealth -= cost;
    w.ledger.money_sunk += cost;
    // How worn its weapons are stays with it (MIL-40): the game takes out what was on a mount that's changed.
    std::string wear = ships::wear_of(w, me(w, player), slot);
    ships::set_refit(w, me(w, player), slot, parts.empty() ? Refit{} : Refit{.variant = me(w, player).ships[slot], .parts = std::move(parts), .worth = worth});
    if (!wear.empty()) ships::set_wear(w, me(w, player), slot, std::move(wear));
    return true;
}

std::string wear(const World& w, Id player) { return !is_player(w, player) ? std::string{} : ships::wear_of(w, me(w, player), 0); }

void set_wear(World& w, Id player, std::string text) {
    if (is_player(w, player) && text.size() <= 4096) ships::set_wear(w, me(w, player), 0, std::move(text));
}

bool service_weapons(World& w, Id player, double fee) {
    if (!here(w, player) || !std::isfinite(fee) || !(fee > 0) || fee > me(w, player).wealth || w.planets[at(me(w, player).planet)].siege != kNone) return false;
    me(w, player).wealth -= fee;
    w.ledger.running_costs += fee;
    if (w.config.fleet.upkeep_to_port) {
        // Its people do the work, and pay the levy on it (ECO-18), as they did on maintenance (SYS-21).
        Planet& yard = w.planets[at(me(w, player).planet)];
        const double levy = yard.levy_rate * fee;
        yard.citizens += fee - levy;
        market::receive(yard, levy);
        w.ledger.levy += levy;
    } else {
        w.ledger.money_sunk += fee;
    }
    return true;
}

// ---- Work ----

std::vector<Job> board(const World& w, Id player) {
    std::vector<Job> out;
    if (!here(w, player)) return out;
    const Character& c = me(w, player);
    const Planet& p = w.planets[at(c.planet)];
    const char* busy = c.mission != kNone ? "One job at a time" : nullptr;
    for (const Id id : p.missions) {
        const Mission& m = w.missions[at(id)];
        if (m.state != MissionState::Open || !playable(m)) continue;
        if (missions::pay_now(w, m) < kAffords * missions::asking(w, m)) continue;
        Job j = describe(w, player, id, m);
        j.why = missions::why_not(w, player, m);
        if (m.kind == MissionKind::Supply) {
            // What this hold and this purse could make of it: the pay is what it leaves (MSN-15).
            const market::Fill f = market::quote_buy(p, w.config, m.good, std::min(m.qty, hold(w, player)), std::max(0.0, c.wealth), m.unit);
            j.why = c.cargo_qty > 0 ? "Needs an empty hold" : hold(w, player) <= 0 ? "Needs a hold" : f.qty < 0.5 ? "None for sale at that price" : nullptr;
            j.qty = f.qty >= 0.5 ? f.qty : m.qty;
            j.pay = f.qty >= 0.5 ? f.qty * m.unit - f.money : 0;
            if (j.pay > 0) j.pay *= w.config.player.pay;
        }
        if (m.kind == MissionKind::Charter && c.cargo_qty <= 0 && hold(w, player) <= 0) j.why = "Needs a hold";
        if (busy) j.why = busy;
        out.push_back(j);
    }
    const bool armed = ships::fleet(w, c).combat >= w.config.scout.min_combat;
    for (const Id id : wanted_fleets(w, player)) {
        Job j = describe(w, player, id, own_hunt(w, player, w.missions[at(id)]));
        if (j.mine > kHuntTrip) continue;
        // It's paid by the damage done, so anyone armed may try, though the simulation's own weigh the odds.
        j.why = busy ? busy : c.pirate ? "Not open to you" : !armed ? "Needs a stronger ship" : nullptr;
        out.push_back(j);
    }
    for (const Mission& m : convoys(w, player)) {
        Job j = describe(w, player, kNone, m);
        j.why = busy ? busy : !armed ? "Needs a stronger ship" : nullptr;
        out.push_back(j);
    }
    for (const Mission& m : dispatches(w, player)) {
        Job j = describe(w, player, kNone, m);
        j.why = busy;
        out.push_back(j);
    }
    for (const armadas::Opening& o : armadas::openings(w, player)) {
        Job j = describe_army(w, player, o.army, nullptr);
        j.mine = o.trip, j.allowed = o.left;
        j.why = busy ? busy : o.why;
        out.push_back(j);
    }
    std::vector<Job> loads;
    if (!busy) {
        for (const board::Load& l : player_loads(w, player)) {
            const double allowed = board::deadline_days(w, c.planet, l.to, l.rush);
            const bool near = missions::local(w, c.planet, l.to);
            loads.push_back({.kind = MissionKind::Haul, .at = c.planet, .to = l.to, .good = l.good, .qty = l.qty, .pay = l.fee * w.config.player.pay,
                             .days = move::trip_days(w, c, c.planet, l.to), .mine = move::trip_days(w, c, c.planet, l.to),
                             .allowed = allowed, .rush = l.rush, .local = near, .drive = by_lattice(w, player, c.planet, l.to, 1, allowed), .authority = true, .relief_load = l.relief, .bulk = l.bulk, .alone = true,
                             .danger = peril(w, player, c.planet, l.to), .outbound = true});
        }
    }
    // Without a drive there's no use hearing of work that takes one, or that others would do in far less time (TRD-18).
    if (!ships::fleet(w, c).lattice_drive) {
        std::erase_if(out, [](const Job& j) { return j.drive || (!j.local && j.army == kNone); });
    }
    // Nor of a delivery that would leave them next to nothing, whether or not they could take it as they are.
    std::erase_if(out, [&](const Job& j) {
        return j.kind == MissionKind::Supply && j.pay < w.config.player.pay * kWorthwhile * w.config.passenger.fare * std::max(1.0, j.mine);
    });
    const auto better = [](const Job& a, const Job& b) {
        if ((a.why == nullptr) != (b.why == nullptr)) return a.why == nullptr;
        return a.pay / std::max(1.0, a.days) > b.pay / std::max(1.0, b.days);
    };
    std::stable_sort(loads.begin(), loads.end(), better);
    if (loads.size() > kLoadsShown) loads.resize(kLoadsShown);
    out.insert(out.end(), loads.begin(), loads.end());
    std::stable_sort(out.begin(), out.end(), better);
    return out;
}

bool accept(World& w, Id player, Id id, Observer* observer) {
    if (!here(w, player)) return false;
    const std::vector<Job> jobs = board(w, player);
    const auto it = std::find_if(jobs.begin(), jobs.end(), [&](const Job& j) { return j.id == id && id != kNone; });
    if (it == jobs.end() || it->why != nullptr) return false;
    if (it->kind == MissionKind::Supply) return merchant::take_supply(w, player, id, observer);
    if (it->quarry != kNone) {
        const Mission mine = own_hunt(w, player, w.missions[at(id)]);
        w.missions.push_back(mine);
        const Id mid = static_cast<Id>(w.missions.size() - 1);
        w.planets[at(mine.at)].missions.push_back(mid);
        missions::take(w, player, mid, observer);
        if (me(w, player).mission != mid) return false;
        w.missions[at(mid)].deadline = w.now + static_cast<Time>(kHuntDays * kDay);
        w.events.push({.time = w.missions[at(mid)].deadline, .kind = EventKind::MissionDeadline, .record = mid});
        const Planet& p = w.planets[at(mine.at)];
        hear(w, w.missions[at(mid)], p.x, p.y);
        return true;
    }
    missions::take(w, player, id, observer);
    return me(w, player).mission == id;
}

bool accept_load(World& w, Id player, Id to, Good good, Observer* observer) {
    if (!here(w, player) || me(w, player).mission != kNone) return false;
    for (const board::Load& l : player_loads(w, player)) {
        if (l.to == to && l.good == good) return board::take(w, player, l, observer);
    }
    return false;
}

bool accept_convoy(World& w, Id player, Id to) {
    if (!here(w, player) || me(w, player).mission != kNone || ships::fleet(w, me(w, player)).combat < w.config.scout.min_combat) return false;
    for (Mission m : convoys(w, player)) {
        if (m.target != to) continue;
        m.state = MissionState::Taken, m.taker = player, m.taken = w.now;
        m.deadline = w.now + static_cast<Time>(w.config.mission.deadline_mult * convoy_days(w, m) * kDay);
        w.missions.push_back(m);
        const Id id = static_cast<Id>(w.missions.size() - 1);
        w.events.push({.time = m.deadline, .kind = EventKind::MissionDeadline, .record = id});
        me(w, player).mission = id;
        me(w, player).activity = Activity::Mission;
        return true;
    }
    return false;
}

bool accept_dispatch(World& w, Id player, Id to) {
    if (!here(w, player) || me(w, player).mission != kNone) return false;
    for (Mission m : dispatches(w, player)) {
        if (m.target != to) continue;
        m.state = MissionState::Taken, m.taker = player, m.taken = w.now;
        m.deadline = w.now + static_cast<Time>(missions::time_allowed(w, m) * kDay);
        m.packet = w.authority.stores[at(me(w, player).planet)];
        w.missions.push_back(m);
        const Id id = static_cast<Id>(w.missions.size() - 1);
        w.events.push({.time = m.deadline, .kind = EventKind::MissionDeadline, .record = id});
        ++w.ledger.issuer_taken[static_cast<std::size_t>(Issuer::Authority)];
        me(w, player).mission = id;
        me(w, player).activity = Activity::Mission;
        return true;
    }
    return false;
}

bool enlist(World& w, Id player, Id army) {
    if (!here(w, player) || me(w, player).mission != kNone) return false;
    for (const armadas::Opening& o : armadas::openings(w, player)) {
        if (o.army != army) continue;
        if (o.why != nullptr) return false;
        armadas::sign_on(w, player, army);
        const Planet& p = w.planets[at(me(w, player).planet)];
        armadas::reported(w, player, p.x, p.y, false, nullptr);
        return true;
    }
    return false;
}

bool may_leave(const World& w, Id player) {
    const Mission* m = current(w, player);
    if (!m || !enlisted(*m) || !here(w, player) || m->seen == kNever) return false;
    const Army& a = w.armies[at(m->army)];
    return a.guard ? me(w, player).planet == a.target : a.action == ArmyAction::Garrison && me(w, player).planet == a.planet;
}

Ended ended(const World& w, Id id) {
    if (id < 0 || at(id) >= w.missions.size()) return {};
    const Mission& m = w.missions[at(id)];
    return {m.state == MissionState::Done, m.state == MissionState::Failed, enlisted(m) ? m.dealt : 0, enlisted(m) ? m.progress : 0};
}

double stand_by(World& w, Id player, Observer* observer) {
    const Mission* m = current(w, player);
    if (!m || !enlisted(*m) || !here(w, player)) return 0;
    const Id id = me(w, player).mission, army = m->army;
    const auto at_hand = [&] {
        const Army& a = w.armies[at(army)];
        return me(w, player).mission == id && a.alive && me(w, player).planet == (a.guard ? a.target : a.planet);
    };
    if (!at_hand()) return 0;
    const ArmyAction was = w.armies[at(army)].action;
    const Time from = w.now;
    while (w.now - from < kDay && at_hand() && w.armies[at(army)].action == was) advance(w, kHour, observer);
    armadas::muster_roll(w, player, observer);
    return static_cast<double>(w.now - from) / kDay;
}

Job job(const World& w, Id player) {
    const Mission* m = current(w, player);
    return m ? describe(w, player, me(w, player).mission, *m) : Job{};
}

Id next_stop(const World& w, Id player) {
    const Mission* m = current(w, player);
    if (!m) return kNone;
    if (enlisted(*m)) {
        const Army& a = w.armies[at(m->army)];
        if (a.guard) return a.target;
        return a.planet != kNone && a.action != ArmyAction::Besiege ? a.planet : kNone;  // not one it's laying siege to
    }
    if (one_way(*m)) return m->target;
    if (need(w, *m) > 0) return ready(w, *m) ? m->at : kNone;
    return m->outbound ? m->target : m->at;
}

void abandon(World& w, Id player, Observer* observer) {
    const Mission* m = current(w, player);
    if (!m) return;
    if (enlisted(*m)) {
        armadas::take_leave(w, player, observer);
        return;
    }
    if (m->kind == MissionKind::Haul && me(w, player).planet == m->at) {
        board::hand_back(w, player);
        return;
    }
    missions::fail(w, me(w, player).mission, observer);
}

// ---- Service ----

Service service(const World& w, Id player) {
    const Id k = service::contract(w, player);
    if (k == kNone) return {};
    const Contract& ct = w.contracts[at(k)];
    const double months = w.config.hire.bonus_months - static_cast<double>(w.now - ct.start) / static_cast<double>(w.config.time.payment_days * kDay);
    return {.lord = ct.employer, .planet = w.characters[at(ct.employer)].governs, .pay = ct.pay * w.config.player.pay,
            .bonus = service::unserved(w, player), .months = ct.bonus > 0 ? std::max(0.0, months) : 0, .missed = ct.missed};
}

Service terms(const World& w, Id player) {
    if (!here(w, player)) return {};
    const Id planet = me(w, player).planet, gov = w.planets[at(planet)].governor;
    const budget::Terms t = service::terms(w, player);
    if (gov == kNone || w.planets[at(planet)].pirate) return {};
    return {.lord = gov, .planet = planet, .pay = t.pay * w.config.player.pay, .bonus = t.bonus, .months = t.bonus > 0 ? w.config.hire.bonus_months : 0, .why = t.why};
}

bool swear(World& w, Id player, Observer* observer) { return here(w, player) && service::swear(w, player, observer); }

bool resign(World& w, Id player, Observer* observer) { return service::leave(w, player, observer); }

Orders orders(const World& w, Id player) {
    Orders out;
    const Order& o = kept(w, player).order;
    if (service::contract(w, player) == kNone || o.given == kNever) return out;
    out.any = true, out.taken = o.taken, out.planet = o.planet;
    out.left = static_cast<double>(o.until - w.now) / kDay;
    if (o.army != kNone) out.job = describe_army(w, player, o.army, nullptr);
    if (o.planet != kNone && w.planets[at(o.planet)].siege != kNone) {
        out.strength = armies::power(w, w.armies[at(w.sieges[at(w.planets[at(o.planet)].siege)].army)]);
    }
    out.why = o.taken ? nullptr : service::why_not(w, player);
    return out;
}

bool take_orders(World& w, Id player, Observer* observer) { return service::take_order(w, player, observer); }

void refuse_orders(World& w, Id player, Observer* observer) { service::refuse_order(w, player, observer); }

// ---- What the game reports ----

namespace {

// Nobody the simulation knows is paying, so it's free money, as a fare is (MSN-5). The governor hears of it.
void finish_convoy(World& w, Id player) {
    Character& c = me(w, player);
    Mission& m = w.missions[at(c.mission)];
    m.state = MissionState::Done;
    chars::earn_pay(w, player, m.pay, false);
    w.ledger.free_money += m.pay;
    auto& skill = c.skills[skill_of(m.kind)];
    skill = std::min(w.config.skill.max, skill + w.config.skill.gain);
    ++c.missions_done;
    ++w.ledger.missions_done;
    c.reputation += 1;
    if (const Id gov = w.planets[at(m.at)].governor; gov != kNone) opinion::deed(w, gov, player, DeedKind::JobDone, nullptr);
    c.mission = kNone;
    c.activity = Activity::Idle;
    c.idle_since = w.now;
}

// The Authority's message is in its computer here, and it pays for that out of its own money (MSN-18).
void finish_dispatch(World& w, Id player) {
    Character& c = me(w, player);
    Mission& m = w.missions[at(c.mission)];
    info::merge_markets(w.authority.stores[at(c.planet)], m.packet);
    m.packet = {};
    m.state = MissionState::Done;
    m.pay = std::clamp(m.pay, 0.0, std::max(0.0, w.authority.treasury));
    w.authority.treasury -= m.pay;
    chars::earn_pay(w, player, m.pay, false);
    const auto who = static_cast<std::size_t>(Issuer::Authority);
    w.ledger.issuer_spend[who] += m.pay;
    ++w.ledger.issuer_done[who];
    ++w.ledger.missions_done;
    auto& skill = c.skills[skill_of(m.kind)];
    skill = std::min(w.config.skill.max, skill + w.config.skill.gain);
    ++c.missions_done;
    c.reputation += 1;
    c.authority_opinion = std::min(100.0, c.authority_opinion + w.config.board.opinion);
    c.mission = kNone;
    c.activity = Activity::Idle;
    c.idle_since = w.now;
}

}  // namespace

Settled landed(World& w, Id player, Observer* observer) {
    Settled out;
    if (!here(w, player)) return out;
    board::landed(w, player);  // the Authority's carriers report what they've seen (MSN-7)
    if (const Mission* on = current(w, player); on && fleet_hunt(*on) && !w.planets[at(me(w, player).planet)].pirate) {
        const Planet& p = w.planets[at(me(w, player).planet)];
        hear(w, w.missions[at(me(w, player).mission)], p.x, p.y);
    }
    const Mission* m = current(w, player);
    if (!m) return out;
    if (enlisted(*m)) {  // nothing to settle: it pays by the day
        const Planet& p = w.planets[at(me(w, player).planet)];
        armadas::reported(w, player, p.x, p.y, false, observer);
        return out;
    }
    const Id id = me(w, player).mission, planet = me(w, player).planet;
    out.kind = m->kind;
    const double had = me(w, player).wealth;
    if (m->kind == MissionKind::Haul) {
        board::deliver(w, player, observer);
    } else if (m->kind == MissionKind::Supply) {
        merchant::hand_over(w, player, observer);
    } else if (escort(*m)) {
        if (planet == m->target && ready(w, *m)) finish_convoy(w, player);
    } else if (missions::dispatch(*m)) {
        if (planet == m->target) finish_dispatch(w, player);
    } else if (fleet_hunt(*m)) {
        if (planet == m->at && m->dealt > 0) missions::arrived(w, player, observer);  // for what they've done so far
    } else if (need(w, *m) > 0 ? ready(w, *m) && planet == m->at : one_way(*m) ? planet == m->target : planet == (m->outbound ? m->target : m->at)) {
        missions::arrived(w, player, observer);
    }
    const Mission& after = w.missions[at(id)];
    if (me(w, player).mission == id && after.state == MissionState::Taken) return out;
    out.mission = id;
    out.done = after.state == MissionState::Done;
    out.owed = out.done && after.kind == MissionKind::Hunt && !after.authority;
    out.pay = out.done ? out.owed ? after.pay * w.config.player.pay : me(w, player).wealth - had : 0;
    return out;
}

void flew(World& w, Id player, double x, double y, double days, Observer* observer) {
    const Mission* m = current(w, player);
    if (!m || days <= 0 || need(w, *m) <= 0 || ready(w, *m)) return;
    if (escort(*m)) return;
    const Id id = me(w, player).mission, sector = risk::sector_at(w.map, x, y);
    if (fleet_hunt(*m)) {
        risk::add_patrol(w, x, y, days);
        Mission& mine = w.missions[at(id)];
        if (mine.seen == kNever || static_cast<double>(w.now - mine.seen) >= kHeard * kDay) hear(w, mine, x, y);
        return;
    }
    if (sweep(*m)) {
        encounters::look_out(w, player, fealty::root_of(w, m->at), x, y, observer);
        if (ready(w, *m)) return;
        const Id next = m->progress < 1 ? m->sector : m->sector2;
        const Sector& s = w.map.sectors[at(next)];
        if (std::hypot(s.x - x, s.y - y) > kSweepRange) return;
        w.missions[at(id)].progress += 1;
        encounters::sweep(w, player, next, observer);
        return;
    }
    if (sector != (patrol(*m) ? w.planets[at(m->target)].sector : m->sector)) return;
    risk::add_patrol(w, x, y, days);
    if (patrol(*m)) w.missions[at(id)].progress += days;
}

// ---- Tournaments (CHR-23) ----

Tournament tournament(const World& w, Id player) {
    if (!here(w, player)) return {.why = "You aren't in port"};
    const Planet& p = w.planets[at(me(w, player).planet)];
    const auto& pl = w.config.player;
    Tournament t{.prize = std::floor(std::min(pl.tourney_ticket * p.population, kGate * p.citizens)),
                 .days = std::max(0.0, static_cast<double>(p.tourney_at - w.now) / static_cast<double>(kDay)),
                 .place = static_cast<std::int32_t>(std::min(100.0, std::sqrt(kept(w, player).prowess / pl.prowess_step)))};
    if (p.pirate) t.why = "Pirates don't hold tournaments";
    else if (p.siege != kNone) t.why = "There are no tournaments during a siege";
    else if (t.prize < kLeastPrize) t.why = "Too few people here would come to a tournament";
    else if (t.days > 0) t.why = "The last tournament is only just over";
    return t;
}

bool enter_tournament(World& w, Id player) {
    if (tournament(w, player).why) return false;
    w.planets[at(me(w, player).planet)].tourney_at = w.now + static_cast<Time>(w.config.player.tourney_days * static_cast<double>(kDay));
    return true;
}

double win_tournament(World& w, Id player) {
    if (!here(w, player)) return 0;
    const double prize = tournament(w, player).prize;
    w.planets[at(me(w, player).planet)].citizens -= prize;
    chars::earn(me(w, player), prize, true);
    return prize;
}

void felled(World& w, Id player, ShipClass cls) {
    if (is_player(w, player)) kept_mut(w, player).prowess += w.config.ship.classes[static_cast<std::size_t>(cls)].combat;
}

double scrap(World& w, Id player, double price) {
    if (!is_player(w, player)) return 0;
    const double worth = w.config.player.scrap * price;
    salvage(w, player, worth);
    return worth;
}

double salvage(World& w, Id player, double worth) {
    if (!is_player(w, player)) return 0;
    kept_mut(w, player).scrap += chars::parts_in(w.config, std::max(0.0, worth));
    return kept(w, player).scrap / chars::parts_in(w.config, 1);
}

// Sold as a prize's parts are (SYS-14), at what the planet gives for them. What it won't take stays aboard.
double sell_scrap(World& w, Id player) {
    if (!here(w, player) || kept(w, player).scrap <= 0) return 0;
    const market::Fill f = market::sell(w.planets[at(me(w, player).planet)], w.config, kParts, kept(w, player).scrap, 0);
    kept_mut(w, player).scrap = std::max(0.0, kept_mut(w, player).scrap - f.qty);
    if (kept_mut(w, player).scrap < 0.01) kept_mut(w, player).scrap = 0;
    chars::earn(me(w, player), f.money, true);
    w.ledger.prize_scrap += f.money;
    w.ledger.produced[kParts] += f.qty;
    return f.money;
}

void bounty_kill(World& w, Id player) {
    const Mission* m = current(w, player);
    if (!m || !hunt(*m) || ready(w, *m)) return;
    Mission& mine = w.missions[at(me(w, player).mission)];
    mine.progress += 1;
    ++w.ledger.hunt_kills;
    if (ready(w, mine)) mine.outbound = false;
}

void convoy_arrived(World& w, Id player, double share) {
    const Mission* m = current(w, player);
    if (!m || !escort(*m) || ready(w, *m)) return;
    Mission& mine = w.missions[at(me(w, player).mission)];
    mine.progress = 1;
    mine.pay *= std::clamp(share, 0.0, 1.0);
}

void convoy_lost(World& w, Id player, Observer* observer) {
    const Mission* m = current(w, player);
    if (m && escort(*m) && !ready(w, *m)) missions::fail(w, me(w, player).mission, observer);
}

double ship_destroyed(World& w, Id player, Observer* observer) {
    if (!is_player(w, player)) return 0;
    Character& c = me(w, player);
    const double had = c.wealth;
    if (!c.ships.empty()) combat::lose_ship(w, player, 0, observer);
    if (c.ships.empty()) clear_hold(c);
    kept_mut(w, player).scrap = 0;
    return c.wealth - had;
}

double relief(World& w, Id player) {
    if (!is_player(w, player)) return 0;
    const double given = w.config.player.relief;
    me(w, player).wealth += given;
    w.ledger.free_money += given;
    return given;
}

double wing_lost(World& w, Id player, std::size_t slot, Observer* observer) {
    if (!is_player(w, player) || slot == 0 || slot >= me(w, player).ships.size()) return 0;
    const double had = me(w, player).wealth;
    combat::lose_ship(w, player, slot, observer);
    return me(w, player).wealth - had;
}

void pod_landed(World& w, Id player, Id planet) {
    if (!is_player(w, player)) return;
    Character& c = me(w, player);
    c.planet = c.last_planet = planet;
    c.route.clear();
    c.leg = 0;
    ++c.travel_seq;
    if (c.ships.empty()) chars::free_hull(w, player);
}

// ---- What's about ----

Area area(const World& w, Id player, double x, double y) {
    Area a{.sector = risk::sector_at(w.map, x, y)};
    a.risk = w.risk[at(a.sector)].risk;
    std::vector<double> held(w.planets.size() + 1, 0.0);  // by root; the last is the pirates
    std::vector<double> order(w.planets.size() + 1, 0.0);
    double best = 0;
    for (const Planet& p : w.planets) {
        const double d = std::hypot(p.x - x, p.y - y);
        if (d < kAreaRange) a.people += p.population * (1 - d / kAreaRange);
        if (p.sector != a.sector) continue;
        const Id id = static_cast<Id>(&p - w.planets.data());
        const std::size_t k = p.pirate ? w.planets.size() : at(fealty::root_of(w, id));
        held[k] += p.population;
        order[k] += p.population * p.order;
    }
    for (std::size_t k = 0; k < held.size(); ++k) {
        if (held[k] <= best) continue;
        best = held[k];
        a.holder = k == w.planets.size() ? kPirates : static_cast<Id>(k);
        a.order = order[k] / held[k];
    }
    const auto& h = w.config.hunt;
    a.power = h.power * std::min(a.risk, h.risk_max);
    if (is_player(w, player)) {
        const Character& c = me(w, player);
        a.spared = pirates::spares(w, c);
        a.paid = std::max(0.0, static_cast<double>(c.tribute_until - w.now) / kDay);
        a.bar = w.config.combat.stand * ships::fleet(w, c).combat;
    }
    return a;
}

}  // namespace lattice::port
