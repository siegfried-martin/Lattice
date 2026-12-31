#include "politics/fealty.hpp"

#include "economy/economy.hpp"
#include "gen/worldgen.hpp"
#include "lattice/market.hpp"
#include "politics/authority.hpp"
#include "politics/opinion.hpp"
#include "politics/relief.hpp"
#include "war/diplomacy.hpp"
#include "war/prizes.hpp"

#include <algorithm>
#include <cmath>
#include <deque>
#include <limits>

namespace lattice::fealty {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

}  // namespace

Id root_of(const World& w, Id planet) {
    Id p = planet;
    for (std::size_t guard = 0; guard <= w.planets.size(); ++guard) {
        const Id liege = w.planets[at(p)].liege;
        if (liege == kNone) return p;
        p = liege;
    }
    return p;  // a cycle would be a bug; make_trees and later rules never make one
}

bool same_faction(const World& w, Id a, Id b) { return root_of(w, a) == root_of(w, b); }

std::vector<Id> faction_planets(const World& w, Id root) {
    std::vector<Id> out;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (root_of(w, p) == root) out.push_back(p);
    }
    return out;
}

std::vector<Id> vassals(const World& w, Id planet) {
    std::vector<Id> out;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].liege == planet) out.push_back(p);
    }
    return out;
}

std::vector<Id> below(const World& w, Id planet) {
    std::vector<Id> out = vassals(w, planet);
    for (std::size_t i = 0; i < out.size(); ++i) {
        for (Id v : vassals(w, out[i])) out.push_back(v);
    }
    return out;
}

Id heir(const World& w, Id root) {
    Id best = kNone;
    std::size_t most = 0;
    double richest = 0;
    for (Id v : vassals(w, root)) {
        const std::size_t n = below(w, v).size();
        const double net = w.planets[at(v)].net_avg;
        if (best == kNone || n > most || (n == most && net > richest)) best = v, most = n, richest = net;
    }
    return best;
}

bool is_above(const World& w, Id upper, Id planet) {
    for (Id p = w.planets[at(planet)].liege, steps = 0; p != kNone && steps < static_cast<Id>(w.planets.size());
         p = w.planets[at(p)].liege, ++steps) {
        if (p == upper) return true;
    }
    return false;
}

void make_trees(World& w) {
    const Map& m = w.map;
    // Breadth-first over the Lattice from the seats' interchanges: each node learns the
    // node it was reached from, one step closer to a seat (junction links are free, as
    // for fuel).
    const auto inf = std::numeric_limits<std::int64_t>::max();
    std::vector<std::int64_t> hops(m.nodes.size(), inf);
    std::vector<Id> from(m.nodes.size(), kNone);
    std::deque<Id> queue;
    // With the culture layout (WLD-27, GEN-8) a seat's tree stays in its own region: a culture's planets swear to its own
    // two seats, and the core's to the Authority's.
    const Id common = gen::common_region(w);
    std::vector<Id> realm;  // by node: the region it's in
    if (common != kNone) {
        for (const LatticeNode& n : m.nodes) realm.push_back(m.sectors[at(gen::sector_at(m, n.x, n.y))].region);
    }
    for (Id s : m.seats) {
        const Id node = m.groups[at(w.planets[at(s)].group)].node;
        if (node != kNone && hops[at(node)] != 0) hops[at(node)] = 0, queue.push_back(node);
    }
    while (!queue.empty()) {
        const Id u = queue.front();
        queue.pop_front();
        for (Id e : m.nodes[at(u)].edges) {
            const LatticeEdge& edge = m.edges[at(e)];
            const Id v = edge.a == u ? edge.b : edge.a;
            const std::int64_t cost = edge.length > 0 ? 1 : 0;
            if (common != kNone && realm[at(u)] != realm[at(v)]) continue;
            if (hops[at(u)] + cost < hops[at(v)]) {
                hops[at(v)] = hops[at(u)] + cost;
                from[at(v)] = u;
                cost ? queue.push_back(v) : queue.push_front(v);
            }
        }
    }

    auto is_seat = [&](Id p) { return std::find(m.seats.begin(), m.seats.end(), p) != m.seats.end(); };

    // On the network: a group's holder swears to the holder of the next interchange
    // toward its seat; the group's other planets swear to their holder.
    for (const Group& g : m.groups) {
        for (Id p : g.planets) {
            if (p != g.holder) w.planets[at(p)].liege = g.holder;
        }
        if (g.node == kNone || is_seat(g.holder)) continue;
        Id n = from[at(g.node)];
        while (n != kNone && m.nodes[at(n)].kind != NodeKind::Interchange) n = from[at(n)];
        if (n != kNone) w.planets[at(g.holder)].liege = m.groups[at(m.nodes[at(n)].group)].holder;
        if (n == kNone && common != kNone) {  // no road to a seat that stays in its region: to the nearest of its seats
            const Planet& h = w.planets[at(g.holder)];
            double nearest = std::numeric_limits<double>::max();
            for (Id s : m.seats) {
                const Planet& seat = w.planets[at(s)];
                const double d = std::hypot(h.x - seat.x, h.y - seat.y);
                if (seat.region == h.region && d < nearest) nearest = d, w.planets[at(g.holder)].liege = s;
            }
        }
    }
    // Off the network: to the holder of the nearest group on it.
    for (const Group& g : m.groups) {
        if (g.node != kNone) continue;
        const Planet& h = w.planets[at(g.holder)];
        Id best = kNone;
        double best_d = std::numeric_limits<double>::max();
        for (const Group& other : m.groups) {
            if (other.node == kNone) continue;
            const Planet& o = w.planets[at(other.holder)];
            if (common != kNone && o.region != h.region) continue;
            const double d = std::hypot(h.x - o.x, h.y - o.y);
            if (d < best_d) best_d = d, best = other.holder;
        }
        w.planets[at(g.holder)].liege = best;
    }
    for (Id s : m.seats) w.planets[at(s)].liege = kNone;
    for (const System& s : m.systems) {  // no one's: pirates, and planets too remote to bother with
        if (s.site != Site::Enclave && s.site != Site::Remote) continue;
        for (Id p : s.planets) w.planets[at(p)].liege = kNone;
    }

    // Independents: planets with no vassals, so trees stay whole.
    std::vector<Id> leaves;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (!is_seat(p) && w.planets[at(p)].liege != kNone && vassals(w, p).empty()) leaves.push_back(p);
    }
    Rng& rng = w.rng[Stream::WorldGen];
    rng.shuffle(leaves);
    const auto count = std::min<std::size_t>(
        leaves.size(), static_cast<std::size_t>(std::llround(w.config.gen.independent_share * static_cast<double>(w.planets.size()))));
    for (std::size_t i = 0; i < count; ++i) w.planets[at(leaves[i])].liege = kNone;
    for (Planet& p : w.planets) {
        p.tribute_rate = p.liege == kNone ? 0 : w.config.fealty.tribute_norm;
        p.faction_rate = w.config.fealty.faction_norm;  // its own, should it lead a faction
    }
}

double faction_rate(const World& w, Id planet) {
    if (w.planets[at(planet)].pirate) return 0;
    return w.planets[at(root_of(w, planet))].faction_rate;
}

double fill(const World& w, Id root) {
    const auto& f = w.config.fealty;
    double income = 0;
    for (Id p : faction_planets(w, root)) income += std::max(0.0, w.planets[at(p)].own_income);
    const double full = f.full_months * f.faction_norm * income;
    const double left = w.planets[at(root)].faction_treasury - prizes::owed(w, root);
    return full > 0 ? std::max(0.0, left / full) : (left > 0 ? 1.0 : 0.0);
}

double draw(World& w, Id root, double amount) {
    double& purse = w.planets[at(root)].faction_treasury;
    const double paid = std::clamp(amount, 0.0, std::max(0.0, purse));
    purse -= paid;
    return paid;
}

void close_treasury(World& w, Id planet) {
    Planet& p = w.planets[at(planet)];
    p.treasury += p.faction_treasury;
    p.faction_treasury = 0;
}

namespace {

// Money from one planet to another as tax: out of the payer's treasury and income, into
// the collector's (its credit limit and budget count it, SYS-5).
void transfer(Planet& from, Planet& to, double money) {
    from.treasury -= money;
    from.income_today -= money;
    from.net_today -= money;
    to.treasury += money;
    to.income_today += money;
    to.net_today += money;
}

}  // namespace

void settle_taxes(World& w, Id id) {
    Planet& p = w.planets[at(id)];
    const double days = static_cast<double>(w.config.time.payment_days);
    const double own = p.own_today, received = p.tribute_in_today;
    p.own_today = 0;
    p.tribute_in_today = 0;
    double tax = 0, tribute = 0;
    const double base_own = p.untaxed + own;
    // No more than it holds: what's short isn't owed (ECO-19). A root pays it like anyone else
    // (FAC-23), and it's the faction's money then, no planet's income.
    if (!p.pirate) {
        tax = std::min(faction_rate(w, id) * std::max(0.0, base_own), std::max(0.0, p.treasury));
        if (tax > 0) {
            p.treasury -= tax;
            p.income_today -= tax;
            p.net_today -= tax;
            w.planets[at(root_of(w, id))].faction_treasury += tax;
            w.ledger.faction_tax += tax;
        }
    }
    if (p.liege != kNone) {
        const double base = base_own - tax + (w.config.fealty.cascade ? received : 0);
        tribute = std::min(p.tribute_rate * std::max(0.0, base), std::max(0.0, p.treasury));
        if (tribute > 0) {
            Planet& liege = w.planets[at(p.liege)];
            transfer(p, liege, tribute);
            liege.tribute_in_today += tribute;
            w.ledger.tribute += tribute;
        }
        p.untaxed = std::min(0.0, base);
    } else {
        p.untaxed = p.pirate ? 0 : std::min(0.0, base_own);
    }
    // A month's worth of each, averaged daily.
    p.own_income += (own * days - p.own_income) / days;
    p.tribute_in += (received * days - p.tribute_in) / days;
    p.tribute_paid += (tribute * days - p.tribute_paid) / days;
    p.faction_paid += (tax * days - p.faction_paid) / days;
}

namespace {

// The share of its income a planet has left after running costs and the other tax.
double room(const World& w, const Planet& p, double other_tax) {
    const double income = p.own_income + p.tribute_in;
    const double floor = w.config.fealty.room_floor;
    if (income <= 0) return floor;
    return std::clamp((income - economy::monthly_costs(w.config, p) - other_tax) / income, floor, 1.0);
}

// A month's deed for a rate against its norm, signed.
double burden(const World& w, double rate, double norm, double room_share) {
    const auto& d = w.config.deed.amount;
    const double gap = rate - norm;
    if (gap > 0) return d[static_cast<std::size_t>(DeedKind::TaxHigh)] * gap / room_share;
    return d[static_cast<std::size_t>(DeedKind::TaxLow)] * -gap / room_share;
}

void burden_deed(World& w, Id holder, Id about, double rate, double norm, double room_share, Observer* observer) {
    const double gap = rate - norm;
    if (gap > 0) opinion::deed(w, holder, about, DeedKind::TaxHigh, observer, gap / room_share);
    if (gap < 0) opinion::deed(w, holder, about, DeedKind::TaxLow, observer, -gap / room_share);
}

// Where an opinion will be `months` on, from `now`, with `monthly` added each month and
// fading toward `rest` (SYS-10).
double foresee(const World& w, double now, double rest_value, double monthly) {
    const double keep = std::pow(1 - w.config.rel.fade, static_cast<double>(w.config.time.payment_days) / 7);
    const double months = w.config.fealty.foresight_months;
    const double left = std::pow(keep, months);
    const double added = keep < 1 ? monthly * (1 - left) / (1 - keep) : monthly * months;
    return rest_value + (now - rest_value) * left + added;
}

}  // namespace

void tax_opinion(World& w, Id id, Observer* observer) {
    const Planet& p = w.planets[at(id)];
    if (p.liege == kNone || p.governor == kNone) return;
    const auto& f = w.config.fealty;
    if (p.relief_from < 0) {  // on relief its tribute is a favour, not a rate (FAC-15)
        burden_deed(w, p.governor, w.planets[at(p.liege)].governor, p.tribute_rate, f.tribute_norm, room(w, p, p.faction_paid),
                    observer);
    }
    const Planet& root = w.planets[at(root_of(w, id))];
    burden_deed(w, p.governor, root.governor, root.faction_rate, f.faction_norm, room(w, p, p.tribute_paid), observer);
}

void set_rates(World& w, Id id, Observer* observer) {
    Planet& collector = w.planets[at(id)];
    const auto& f = w.config.fealty;
    const auto step = [&](double& rate, int dir) {
        const double before = rate;
        rate = std::clamp(rate + dir * f.rate_step, f.rate_min, f.rate_max);
        if (rate != before) ++w.ledger.tribute_changes;
    };
    if (collector.governor != kNone) {
        for (Id v : vassals(w, id)) {
            Planet& vassal = w.planets[at(v)];
            if (vassal.relief_from >= 0 || vassal.governor == kNone) continue;  // on tribute relief (FAC-15)
            const double now = opinion::get(w, vassal.governor, collector.governor);
            const double rest = opinion::rest(w, vassal.governor, collector.governor);
            const double r = room(w, vassal, vassal.faction_paid);
            const auto ahead = [&](double rate) { return foresee(w, now, rest, burden(w, rate, f.tribute_norm, r)); };
            if (ahead(vassal.tribute_rate) < f.safe_opinion) step(vassal.tribute_rate, -1);
            else if (vassal.tribute_rate + f.rate_step <= f.rate_max + 1e-9 && ahead(vassal.tribute_rate + f.rate_step) >= f.safe_opinion)
                step(vassal.tribute_rate, 1);
        }
    }
    if (collector.liege != kNone) return;
    // The faction tax, from the faction's treasury (FAC-23), within its members' loyalty: the share of
    // the faction's income at members it foresees below fealty.safe_opinion of it.
    const auto at_risk = [&](double rate) {
        double risk = 0, total = 0;
        if (collector.governor == kNone) return 0.0;
        for (Id m : faction_planets(w, id)) {
            const Planet& member = w.planets[at(m)];
            if (m == id || member.governor == kNone) continue;
            const double income = std::max(0.0, member.own_income + member.tribute_in);
            total += income;
            const double now = opinion::get(w, member.governor, collector.governor);
            const double rest = opinion::rest(w, member.governor, collector.governor);
            const double d = burden(w, rate, f.faction_norm, room(w, member, member.tribute_paid));
            if (foresee(w, now, rest, d) < f.safe_opinion) risk += income;
        }
        return total > 0 ? risk / total : 0.0;
    };
    const bool war = !diplomacy::enemies(w, id).empty();
    int dir = 0;
    if (war) {
        if (fill(w, id) < 1) dir = 1;
    } else {
        // Nothing to save for once it's full.
        const double target = fill(w, id) >= 1 ? f.rate_min : f.faction_norm;
        if (collector.faction_rate > target + 1e-9) dir = -1;
        else if (collector.faction_rate < target - 1e-9) dir = 1;
    }
    if (dir > 0 && at_risk(collector.faction_rate + f.rate_step) > f.risk_share) dir = 0;
    if (dir >= 0 && at_risk(collector.faction_rate) > f.risk_share) dir = -1;
    if (dir != 0) {
        const double before = collector.faction_rate;
        collector.faction_rate = std::clamp(collector.faction_rate + dir * f.rate_step, f.rate_min, f.rate_max);
        if (observer && collector.faction_rate != before) {
            observer->log(w.now, "faction_tax", id, "rate " + std::to_string(collector.faction_rate));
        }
    }
}

void swear(World& w, Id id, Id liege) {
    // Never into its own branch: that would make a cycle with no root.
    std::size_t guard = 0;
    for (Id q = liege; q != kNone && guard++ <= w.planets.size(); q = w.planets[at(q)].liege) {
        if (q == id) return;
    }
    Planet& p = w.planets[at(id)];
    p.liege = liege;
    if (liege != kNone && p.faction_treasury > 0) {  // a faction joining another brings its money
        w.planets[at(root_of(w, id))].faction_treasury += p.faction_treasury;
        p.faction_treasury = 0;
    }
    p.low_since = kNever;
    relief::clear(p);
    p.tribute_rate = liege == kNone ? 0 : w.config.fealty.tribute_norm;
    p.untaxed = 0;
}

namespace {

struct Prospects {
    bool alone = true;  // whether it could stand alone (FAC-24)
    Id lord = kNone;    // whom it would swear to otherwise: in the faction that suits it best
    std::vector<std::pair<Id, double>> suits{};  // each faction that would do, and how well
};

// How a planet and its branch stand among the factions within fealty.threat_days.
Prospects prospects(const World& w, Id id) {
    const auto& f = w.config.fealty;
    const Planet& p = w.planets[at(id)];
    const Id own = root_of(w, id);
    double strength = diplomacy::planet_power(w, id);
    for (Id b : below(w, id)) strength += diplomacy::planet_power(w, b);
    // Whom it would serve in each faction in reach: of those it doesn't dislike, the one it
    // likes best, a day's travel counting as a point against.
    std::vector<Id> nearest(w.planets.size(), kNone);
    std::vector<double> liked(w.planets.size(), 0);
    std::vector<bool> near(w.planets.size(), false);
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        if (q == id || w.planets[at(q)].pirate || is_above(w, id, q)) continue;
        const double days = w.derived.travel(id, q);
        if (days > static_cast<double>(f.threat_days)) continue;
        const Id r = root_of(w, q);
        if (authority::home(w, r)) continue;  // FAC-13: it takes no one's oath
        near[at(r)] = true;
        if (w.planets[at(q)].governor == kNone) continue;
        const double liking = opinion::get(w, p.governor, w.planets[at(q)].governor);
        if (liking < f.rival_opinion) continue;
        if (nearest[at(r)] == kNone || liking - days > liked[at(r)]) nearest[at(r)] = q, liked[at(r)] = liking - days;
    }
    std::vector<std::pair<Id, double>> powers;
    double strongest = 0;
    for (Id r = 0; r < static_cast<Id>(w.planets.size()); ++r) {
        if (!near[at(r)]) continue;
        powers.emplace_back(r, diplomacy::faction_power(w, r));
        strongest = std::max(strongest, powers.back().second);
    }
    Prospects out;
    out.alone = strength >= f.alone_share * strongest;
    if (out.alone) return out;
    double best = -std::numeric_limits<double>::max();
    for (const auto& [r, power] : powers) {
        const Id leader = w.planets[at(r)].governor;
        if (r == own || nearest[at(r)] == kNone || leader == kNone || power <= strength || diplomacy::at_war(w, own, r)) continue;
        const double regard = opinion::get(w, leader, p.governor);
        if (regard < f.rival_opinion || opinion::get(w, p.governor, leader) < f.rival_opinion) continue;
        const std::vector<Id> members = faction_planets(w, r);
        const auto same = std::count_if(members.begin(), members.end(), [&](Id m) { return w.planets[at(m)].region == p.region; });
        const double score = regard + opinion::get(w, p.governor, leader) +
                             w.config.rel.culture_rest * static_cast<double>(same) / static_cast<double>(members.size()) +
                             f.w_protect * power / strongest;
        out.suits.emplace_back(r, score);
        if (score > best) best = score, out.lord = nearest[at(r)];
    }
    return out;
}

}  // namespace

void check_petition(World& w, Id id, Observer* observer) {
    const Planet& p = w.planets[at(id)];
    const auto& f = w.config.fealty;
    if (p.liege != kNone || p.pirate || p.governor == kNone || f.petition_p <= 0 || authority::home(w, id)) return;
    const std::vector<Id> mine = faction_planets(w, id);
    if (static_cast<std::int64_t>(mine.size()) > f.petition_planets) return;
    for (Id m : mine) {
        if (w.planets[at(m)].siege != kNone) return;  // too late: its besieger decides
    }
    if (!w.rng[Stream::Diplomacy].chance(f.petition_p)) return;
    const Prospects near = prospects(w, id);
    if (near.alone || near.lord == kNone) return;
    join(w, id, near.lord, observer);
}

void join(World& w, Id id, Id lord, Observer* observer) {
    const Id root = root_of(w, lord);
    const std::size_t with = faction_planets(w, id).size();
    swear(w, id, lord);
    diplomacy::forget(w, id);    // its wars and truces were its own
    prizes::move(w, id, root);   // but what it owes comes with its treasury
    ++w.ledger.joins;
    if (observer) observer->log(w.now, "planet.joined", id, "root " + std::to_string(root) + " under " + std::to_string(lord) + " with " + std::to_string(with));
}

void depart(World& w, Id id, Id rival, Observer* observer) {
    Planet& p = w.planets[at(id)];
    const Id own_root = root_of(w, id), old = p.liege, lord = w.planets[at(old)].governor;
    const double loyalty = opinion::get(w, p.governor, lord);
    const std::size_t branch = below(w, id).size() + 1, of = faction_planets(w, own_root).size();
    const double rest = opinion::rest(w, p.governor, lord);
    swear(w, id, rival);
    if (rival == kNone) diplomacy::forget(w, id);  // a new root starts at peace (MOD-5)
    ++w.ledger.defections;
    // They remember (REL-3), so it isn't soon welcome back.
    const Id leader = w.planets[at(own_root)].governor;
    if (lord != kNone) opinion::deed(w, lord, p.governor, DeedKind::Forsworn, observer);
    if (leader != kNone && leader != lord) opinion::deed(w, leader, p.governor, DeedKind::Forsworn, observer);
    if (observer) {
        observer->log(w.now, "defection", id, "from " + std::to_string(old) + (rival == kNone ? " to independence" : " to root " + std::to_string(root_of(w, rival))) +
                                             " governor " + std::to_string(p.governor) + " lord " + std::to_string(lord) +
                                             " opinion " + std::to_string(loyalty) + " rest " + std::to_string(rest) + " branch " + std::to_string(branch) +
                                             " of " + std::to_string(of) + " root " + std::to_string(own_root));
    }
}

Answer would_serve(const World& w, Id id, Id lord) {
    const auto& f = w.config.fealty;
    const Planet& p = w.planets[at(id)];
    const Id own = root_of(w, id), root = root_of(w, lord), head = w.planets[at(lord)].governor, leader = w.planets[at(root)].governor;
    if (own == root) return {"They're of your faction already"};
    if (authority::home(w, id)) return {"The Trade Authority's worlds swear to no one else"};
    if (authority::home(w, lord)) return {"The Trade Authority takes no one's oath"};
    if (p.pirate || p.governor == kNone || head == kNone || leader == kNone) return {"They answer to nobody"};
    if (p.siege != kNone) return {"They're under siege"};
    if (diplomacy::at_war(w, own, root)) return {"You're at war with them"};
    if (w.derived.travel(id, lord) > static_cast<double>(f.threat_days)) return {"You're too far away to be any help to them"};
    if (opinion::get(w, p.governor, head) < f.rival_opinion || opinion::get(w, p.governor, leader) < f.rival_opinion) return {"They don't trust you"};
    if (opinion::get(w, leader, p.governor) < f.rival_opinion) return {"Your leader wouldn't have them"};
    if (p.liege != kNone && opinion::get(w, p.governor, w.planets[at(p.liege)].governor) >= f.defect_opinion) return {"They're loyal to their lord"};
    const Prospects near = prospects(w, id);
    if (near.alone) return {"They can stand on their own"};
    const auto it = std::find_if(near.suits.begin(), near.suits.end(), [&](const auto& s) { return s.first == root; });
    if (it == near.suits.end()) return {"You aren't strong enough to be any help to them"};
    if (root_of(w, near.lord) != root) return {"They'd sooner join someone else", root_of(w, near.lord)};
    return {};
}

void check_defection(World& w, Id id, Observer* observer) {
    Planet& p = w.planets[at(id)];
    if (p.liege == kNone || authority::home(w, id)) return;  // FAC-13: the core stays the Authority's
    const auto& f = w.config.fealty;
    const double loyalty = opinion::get(w, p.governor, w.planets[at(p.liege)].governor);
    if (loyalty >= f.defect_opinion) {
        p.low_since = kNever;
        return;
    }
    if (p.low_since == kNever) p.low_since = w.now;
    if (w.now - p.low_since < f.defect_weeks * 7 * kDay) return;

    // The alternatives: independence, if it can stand alone, else the faction near it that suits
    // it best, else it stays and grumbles.
    const Prospects near = prospects(w, id);
    if (!near.alone && near.lord == kNone) return;
    depart(w, id, near.alone ? kNone : near.lord, observer);
}

}  // namespace lattice::fealty
