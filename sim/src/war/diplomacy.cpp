#include "war/diplomacy.hpp"

#include <algorithm>
#include <cmath>
#include <string>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/ships.hpp"
#include "economy/economy.hpp"
#include "info/facts.hpp"
#include "politics/authority.hpp"
#include "politics/budget.hpp"
#include "politics/opinion.hpp"
#include "politics/roles.hpp"
#include "politics/fealty.hpp"
#include "war/armadas.hpp"
#include "war/armies.hpp"
#include "war/defences.hpp"
#include "war/prizes.hpp"

namespace lattice::diplomacy {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// A lawful root: pirate planets take no part in diplomacy (DIP-7).
bool is_root(const World& w, Id p) { return p >= 0 && w.planets[at(p)].liege == kNone && !w.planets[at(p)].pirate; }

const Relation* find(const World& w, Id a, Id b) {
    if (a == b || a == kNone || b == kNone) return nullptr;
    if (a > b) std::swap(a, b);
    for (const Relation& r : w.relations) {
        if (r.a == a && r.b == b) return &r;
    }
    return nullptr;
}

Relation& get(World& w, Id a, Id b) {
    if (a > b) std::swap(a, b);
    for (Relation& r : w.relations) {
        if (r.a == a && r.b == b) return r;
    }
    w.relations.push_back({.a = a, .b = b, .peace_income = {faction_income(w, a), faction_income(w, b)}});
    return w.relations.back();
}

int side_of(const Relation& r, Id root) { return root == r.a ? 0 : 1; }

// Both roots know at once; everyone else hears by courier and sharing (DIP-5).
void announce(World& w, const Relation& r) {
    for (Id root : {r.a, r.b}) {
        if (w.planets[at(root)].governor != kNone) {
            info::learn_state(w.characters[at(roles::in_charge(w, root))].facts, r.a, r.b, r.state, w.now);
        }
    }
}

double sworn_power(const World& w, Id governor, bool serving_only) {
    double power = 0;
    for (Id k : w.characters[at(governor)].contracts) {
        const Contract& ct = w.contracts[at(k)];
        if (!ct.alive || ct.kind != ContractKind::Service || ct.employer != governor) continue;
        const Character& c = w.characters[at(ct.employee)];
        if (serving_only && c.activity != Activity::Serving) continue;
        power += ships::fleet(w, c).combat;
    }
    return power;
}

// Planets in each planet's branch, itself included.
std::vector<std::int64_t> branch_sizes(const World& w) {
    std::vector<std::int64_t> size(w.planets.size(), 0);
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        std::size_t guard = 0;
        for (Id q = p; q != kNone && guard++ <= w.planets.size(); q = w.planets[at(q)].liege) ++size[at(q)];
    }
    return size;
}

// SYS-12's war vote of root's faction against target, from each governor's own position.
// *(proposed)* Strength and wealth are read from the world, not from beliefs, until
// facts carry them.
// What a faction's war vote against a target is weighed from (DIP-4): the same for every
// governor in it.
struct Basis {
    double power_own = 0, power_target = 1, peace = 0, wars = 0, losses = 0, fill = 1;
    double giant = 0;  // toward a faction far stronger than the rest, away from the others (DIP-8)
    std::vector<Id> theirs;
};

// The strongest lawful faction, and how far ahead of the next it is (DIP-8): 0 up to
// dip.giant_ratio times as strong, 1 from twice that.
struct Giant {
    Id root = kNone;
    double lead = 0;
};

Giant giant(const World& w) {
    Giant g;
    if (w.config.dip.w_giant <= 0) return g;
    double first = 0, second = 0;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (!is_root(w, p) || w.planets[at(p)].pirate) continue;
        const double power = faction_power(w, p);
        if (power > first) {
            second = first;
            first = power, g.root = p;
        } else {
            second = std::max(second, power);
        }
    }
    const double r = w.config.dip.giant_ratio;
    if (first > 0) g.lead = second > 0 ? std::clamp((first / second - r) / r, 0.0, 1.0) : 1;
    return g;
}

Basis basis(const World& w, Id root, Id target, const Giant& big) {
    Basis b;
    if (big.root != root) b.giant = big.root == target ? big.lead : -big.lead;
    const Relation* rel = find(w, root, target);
    b.theirs = fealty::faction_planets(w, target);
    b.power_own = faction_power(w, root);
    b.power_target = faction_power(w, target);
    if (w.config.dip.strength_per_planet) {
        b.power_own /= static_cast<double>(std::max<std::size_t>(1, fealty::faction_planets(w, root).size()));
        b.power_target /= static_cast<double>(std::max<std::size_t>(1, b.theirs.size()));
    }
    b.power_target = std::max(1.0, b.power_target);
    const double income_now = faction_income(w, root);
    const double income_then = rel ? rel->peace_income[at(side_of(*rel, root))] : income_now;
    b.peace = income_then > 0 ? income_now / income_then - 1 : 0;
    b.wars = static_cast<double>(enemies(w, root).size());
    for (const Relation& r : w.relations) {
        if ((r.a == root || r.b == root) && r.state == DipState::War) b.losses += r.planets_lost[at(side_of(r, root))];
    }
    b.fill = fealty::fill(w, root);
    return b;
}

// One governor's vote, before its weight, and whether it's restless: commanders idle or
// money piled up past its reserve (FAC-19).
struct Vote {
    double value = 0;
    bool restless = false;
};

// risk: the voter's risk tolerance, the governor's or its steward's (court round).
// winnable: what its lord could take in it (armadas::winnable).
Vote vote_of(const World& w, const Basis& b, Id p, double risk, double winnable) {
    const auto& d = w.config.dip;
    const Planet& planet = w.planets[at(p)];
    const Character& lord = w.characters[at(planet.governor)];
    // What there is to gain (DIP-4): the planets it could take, by its own reckoning of an armada
    // (hold round); and with commanders to spare, since one stays home, raiding near it (MIL-15).
    std::int64_t hands = 0;
    for (Id k : lord.contracts) {
        const Contract& ct = w.contracts[at(k)];
        if (ct.alive && ct.kind == ContractKind::Service && ct.employer == planet.governor) ++hands;
    }
    const double raid = !d.vote_means ? 1 : w.config.raid.enabled && hands > 1 ? d.raid_worth : 0;
    double near = d.vote_means ? winnable : 0;
    if (raid > 0) {
        for (Id q : b.theirs) {
            if (w.derived.travel(p, q) > d.border_days) continue;
            near += raid * (planet_income(w, q) + (d.vote_means ? 0 : prizes::spoils_of(w, q) / std::max(1.0, w.config.value.invade_months)));
        }
    }
    const double gain = near / std::max(1.0, planet_income(w, p));
    // Strength, money and idle hands make it keener on a war it has something to gain from; they're
    // no reason for one by themselves.
    const double keen = d.vote_means ? std::min(1.0, gain) : 1;
    const double idle = sworn_power(w, planet.governor, true) / w.config.value.power_ref;
    // The faction's treasury pays for its wars (DIP-4, FAC-23): short of full it votes against,
    // past it for one.
    const double means = std::clamp(b.fill - 1, -1.0, w.config.budget.hoard_cap);
    // A lord's own money piled up makes it restless (FAC-19): past three months' hire of a
    // fleet like its own.
    const double hire = d.chest_months * budget::stipend(w, lord);
    const bool hoard = hire > 0 && lord.wealth > hire;
    const auto push = [&](double x) { return x > 0 ? keen * x : x; };
    const double value = (push(d.w_idle * idle) + d.w_targets * gain + push(d.w_strength * (b.power_own / b.power_target - 1)) +
                          push(d.w_peace * b.peace) + push(d.w_treasury * means) + d.w_giant * b.giant - d.w_wars * b.wars - d.w_losses * b.losses) *
                         (0.5 + risk);
    return {value, idle > 0 || hoard};
}

// FAC-19: how much a lord wanted the side it voted for, by how far its vote is from the
// threshold, in thresholds, up to 1.
double want(const World& w, double vote, bool war) {
    const double t = w.config.dip.declare_threshold;
    return std::clamp((war ? vote - t : t - vote) / std::max(1e-9, std::abs(t)), 0.0, 1.0);
}

}  // namespace

DipState state(const World& w, Id a, Id b) {
    if (a < 0 || b < 0 || !is_root(w, a) || !is_root(w, b)) return DipState::Peace;
    const Relation* r = find(w, a, b);
    return r ? r->state : DipState::Peace;
}

bool at_war(const World& w, Id a, Id b) { return state(w, a, b) == DipState::War; }

bool planets_at_war(const World& w, Id a, Id b) { return at_war(w, fealty::root_of(w, a), fealty::root_of(w, b)); }

bool hostile_planets(const World& w, Id a, Id b) {
    return w.planets[at(a)].pirate != w.planets[at(b)].pirate || planets_at_war(w, a, b);
}

std::vector<Id> enemies(const World& w, Id root) {
    std::vector<Id> out;
    if (root < 0) return out;
    for (const Relation& r : w.relations) {
        if (r.state != DipState::War || !is_root(w, r.a) || !is_root(w, r.b)) continue;
        if (r.a == root) out.push_back(r.b);
        if (r.b == root) out.push_back(r.a);
    }
    return out;
}

bool neighbours(const World& w, Id a, Id b) {
    const std::vector<Id> pa = fealty::faction_planets(w, a), pb = fealty::faction_planets(w, b);
    for (Id p : pa) {
        for (Id q : pb) {
            if (w.derived.travel(p, q) <= w.config.dip.neighbour_days) return true;
        }
    }
    return false;
}

double faction_income(const World& w, Id root) {
    double income = 0;
    for (Id p : fealty::faction_planets(w, root)) income += planet_income(w, p);
    return income;
}

double faction_power(const World& w, Id root) {
    double power = 0;
    for (Id p : fealty::faction_planets(w, root)) power += planet_power(w, p);
    return power;
}

double planet_income(const World& w, Id p) {
    return std::max(0.0, w.planets[at(p)].income_avg) * static_cast<double>(w.config.time.payment_days);
}

double planet_power(const World& w, Id p) {
    const Id gov = w.planets[at(p)].governor;
    return defences::power(w, p) + (gov == kNone ? 0 : sworn_power(w, gov, false));
}

void declare_war(World& w, Id a, Id b, Observer* observer, double support) {
    if (authority::home(w, a) || authority::home(w, b)) return;  // FAC-13: never at war with a faction
    Relation& r = get(w, a, b);
    r.state = DipState::War;
    r.since = w.now;
    r.planets_lost = r.power_lost = r.taken = {0, 0};
    r.taken_at = {w.now, w.now};
    r.planets_at_start = {static_cast<double>(fealty::faction_planets(w, r.a).size()),
                          static_cast<double>(fealty::faction_planets(w, r.b).size())};
    r.power_at_start = {faction_power(w, r.a), faction_power(w, r.b)};
    r.support = {0, 0};
    r.support[at(side_of(r, a))] = std::max({support, w.config.dip.declare_threshold, 1e-9});  // above 0 marks the declarer
    r.next_talk = w.now + static_cast<Time>((static_cast<double>(w.config.dip.min_war_days) +
                                             w.config.dip.talk_days * w.rng[Stream::Diplomacy].uniform01()) * kDay);
    announce(w, r);
    ++w.ledger.wars;
    if (observer) observer->log(w.now, "war.declared", a, "on " + std::to_string(b));
}

void make_ceasefire(World& w, Id payer, Id payee, double per_month, Observer* observer) {
    Relation& r = get(w, payer, payee);
    r.state = DipState::Ceasefire;
    r.payer = payer;
    r.payee = payee;
    r.amount = per_month;
    r.until = w.now + w.config.dip.ceasefire_days * kDay;
    announce(w, r);
    ++w.ledger.ceasefires;
    // Armies sent against each other stand down (DIP-2).
    for (Army& army : w.armies) {
        if (!army.alive || army.target == kNone) continue;
        const Id own = fealty::root_of(w, army.home), theirs = fealty::root_of(w, army.target);
        if ((own == payer && theirs == payee) || (own == payee && theirs == payer)) army.target = kNone;
    }
    if (observer) observer->log(w.now, "war.ceasefire", payer, "pays " + std::to_string(payee) + " " + std::to_string(per_month));
}

double planet_vote(const World& w, Id planet, Id target) {
    if (w.planets[at(planet)].governor == kNone) return 0;
    return vote_of(w, basis(w, fealty::root_of(w, planet), target, giant(w)), planet, w.characters[at(w.planets[at(planet)].governor)].risk,
                   armadas::winnable(w, planet, {target})[0]).value;
}

namespace {

// What a player has said of a war with a faction, kept from one vote to the next.
Council::Vote& ballot(Player& p, Id root) {
    auto& all = p.council.votes;
    const auto it = std::find_if(all.begin(), all.end(), [&](const Council::Vote& v) { return v.root == root; });
    if (it != all.end()) return *it;
    all.push_back({.root = root});
    return all.back();
}

void heard(const World& w, Player& p, Id root, double support) {
    Council::Vote& v = ballot(p, root);
    v.support = support / std::max(1e-9, w.config.dip.declare_threshold), v.held = true;
}

// The player who leads a faction, if one does (CHR-25).
Player* leader_of(World& w, Id root) { return player_of(w, w.planets[at(root)].governor); }

// A faction's vote on a war (DIP-4, court round): each lord's, and its planet's steward's with
// vote.steward_share of the weight, by its own risk tolerance.
struct Poll {
    std::vector<Vote> votes, steward_votes;
    std::vector<double> gov_weight, steward_weight;
    double total = 0, weights = 0, leader_vote = 0;
};

Poll poll(const World& w, Id root, Id other, const Basis& b, const std::vector<Id>& mine, const std::vector<std::int64_t>& size, const std::vector<double>& prize) {
    Poll x{.votes = std::vector<Vote>(mine.size()), .steward_votes = std::vector<Vote>(mine.size()),
           .gov_weight = std::vector<double>(mine.size(), 0), .steward_weight = std::vector<double>(mine.size(), 0)};
    for (std::size_t i = 0; i < mine.size(); ++i) {
        const Planet& q = w.planets[at(mine[i])];
        if (q.governor == kNone) continue;
        const auto weight = static_cast<double>(size[at(mine[i])]);
        const bool has_steward = q.steward != kNone && w.characters[at(q.steward)].alive;
        const double part = has_steward ? w.config.vote.steward_share : 0;
        const bool players = is_player(w, q.governor);  // they vote as they've said they would, or leave it to the others (CHR-24)
        int stand = 0;
        if (players && mine[i] != root) {
            for (const Council::Vote& v : player_of(w, q.governor)->council.votes) {
                if (v.root == other) stand = v.stand;
            }
        }
        if (players) x.votes[i].value = stand * w.config.player.stand * w.config.dip.declare_threshold;
        else x.votes[i] = vote_of(w, b, mine[i], w.characters[at(q.governor)].risk, prize[i]);
        const bool abstains = players && stand == 0;
        x.gov_weight[i] = abstains ? 0 : weight * (1 - part);
        x.total += x.gov_weight[i] * x.votes[i].value;
        if (has_steward) {
            x.steward_votes[i] = vote_of(w, b, mine[i], w.characters[at(q.steward)].risk, prize[i]);
            x.steward_weight[i] = weight * part;
            x.total += x.steward_weight[i] * x.steward_votes[i].value;
        }
        x.weights += abstains ? x.steward_weight[i] : weight;
        if (mine[i] == root) x.leader_vote = x.votes[i].value;
    }
    return x;
}

// Those who voted the other way from what their leader did hold it against them (FAC-19).
void resent(World& w, Id root, const std::vector<Id>& mine, const Poll& x, bool wanted, Observer* observer) {
    const Id leader = w.planets[at(root)].governor;
    for (std::size_t i = 0; i < mine.size(); ++i) {
        const Planet& q = w.planets[at(mine[i])];
        if (q.governor == kNone) continue;
        if (mine[i] != root) opinion::deed(w, q.governor, leader, DeedKind::Overruled, observer, want(w, x.votes[i].value, wanted));
        if (x.steward_weight[i] > 0) opinion::deed(w, q.steward, leader, DeedKind::Overruled, observer, want(w, x.steward_votes[i].value, wanted));
    }
}

Poll poll_now(const World& w, Id root, Id other, const std::vector<Id>& mine) {
    std::vector<double> prize;
    for (Id p : mine) prize.push_back(w.config.dip.vote_means ? armadas::winnable(w, p, {other})[0] : 0);
    return poll(w, root, other, basis(w, root, other, giant(w)), mine, branch_sizes(w), prize);
}

}  // namespace

bool leads(const World& w, Id root) { return is_root(w, root) && is_player(w, w.planets[at(root)].governor); }

void begin_war(World& w, Id root, Id other, Observer* observer) {
    if (authority::home(w, root) || authority::home(w, other)) return;  // FAC-13: no war to resent, or to count as forced
    const std::vector<Id> mine = fealty::faction_planets(w, root);
    const Poll x = poll_now(w, root, other, mine);
    const double support = x.weights > 0 ? x.total / x.weights : 0;
    if (x.weights > 0 && support <= w.config.dip.declare_threshold) resent(w, root, mine, x, false, observer), ++w.ledger.wars_forced;
    if (Player* p = leader_of(w, root)) ballot(*p, other).wanted = kNever;
    declare_war(w, root, other, observer, support);
}

void refuse_war(World& w, Id root, Id other, Observer* observer) {
    const std::vector<Id> mine = fealty::faction_planets(w, root);
    resent(w, root, mine, poll_now(w, root, other, mine), true, observer);
    ++w.ledger.war_vetoes;
    get(w, root, other).vetoed_until = w.now + w.config.vote.veto_days * kDay;
    if (Player* p = leader_of(w, root)) ballot(*p, other).wanted = kNever;
    if (observer) observer->log(w.now, "war.vetoed", root, "on " + std::to_string(other));
}

void root_weekly(World& w, Id root, Observer* observer) {
    if (!is_root(w, root)) return;
    const auto& d = w.config.dip;
    // Ceasefires that have run out become peace.
    for (Relation& r : w.relations) {
        if (r.state == DipState::Ceasefire && (r.a == root || r.b == root) && w.now >= r.until) {
            r.state = DipState::Peace;
            r.peace_since = w.now;
            r.peace_income = {faction_income(w, r.a), faction_income(w, r.b)};
            announce(w, r);
        }
    }

    // The war vote against each neighbour at peace (DIP-4); none during the warm-up, so
    // markets and labour settle first (GEN-10).
    if (w.now < w.config.gen.warmup_days * kDay) return;
    if (authority::home(w, root)) return;  // FAC-13: the Authority votes on no war
    const auto& v = w.config.vote;
    const bool at_peace = enemies(w, root).empty();
    const std::vector<Id> mine = fealty::faction_planets(w, root);
    const std::vector<std::int64_t> size = branch_sizes(w);
    const Id leader = w.planets[at(root)].governor;
    const bool led = leads(w, root);
    // The players with a planet in it: each hears how the vote went.
    const auto theirs = [&](const Player& p) { return w.characters[at(p.character)].governs != kNone && fealty::root_of(w, w.characters[at(p.character)].governs) == root; };
    // The most each lord wanted a war it isn't getting (FAC-19).
    std::vector<double> grudge(mine.size(), 0);
    bool declared = false;
    std::vector<Id> foes;
    for (Id other = 0; other < static_cast<Id>(w.planets.size()); ++other) {
        if (other == root || !is_root(w, other) || state(w, root, other) != DipState::Peace) continue;
        if (fealty::faction_planets(w, other).size() < 1 || !neighbours(w, root, other) || authority::home(w, other)) continue;
        foes.push_back(other);
    }
    std::vector<std::vector<double>> prize;  // what each lord could win from each
    for (Id p : mine) prize.push_back(d.vote_means ? armadas::winnable(w, p, foes) : std::vector<double>(foes.size(), 0));
    const Giant big = foes.empty() ? Giant{} : giant(w);
    for (std::size_t foe = 0; foe < foes.size(); ++foe) {
        const Id other = foes[foe];
        const Basis b = basis(w, root, other, big);
        std::vector<double> won(mine.size());
        for (std::size_t k = 0; k < mine.size(); ++k) won[k] = prize[k][foe];
        const Poll x = poll(w, root, other, b, mine, size, won);
        const std::vector<Vote>&votes = x.votes, &steward_votes = x.steward_votes;
        const std::vector<double>&gov_weight = x.gov_weight, &steward_weight = x.steward_weight;
        const double total = x.total, weights = x.weights, leader_vote = x.leader_vote;
        const Relation* rel = find(w, root, other);
        const bool vetoed = rel && w.now < rel->vetoed_until;
        bool war = false;
        if (!vetoed) {
            const bool wanted = weights > 0 && total / weights > d.declare_threshold;
            war = wanted;
            for (Player& p : w.players) {
                if (theirs(p)) heard(w, p, other, weights > 0 ? total / weights : 0);
            }
            if (led) {  // nobody goes to war without their leader's word (CHR-25)
                war = false;
                if (Council::Vote& v2 = ballot(*leader_of(w, root), other); !wanted) {
                    v2.wanted = kNever;
                } else if (v2.wanted == kNever) {
                    v2.wanted = w.now;
                } else if (static_cast<double>(w.now - v2.wanted) >= w.config.player.council_days * kDay) {
                    refuse_war(w, root, other, observer);
                }
            }
            // FAC-19: the leader overrules the vote, either way, when what it wants
            // outweighs the want of the lords it goes against.
            if (v.enabled && leader != kNone && !is_player(w, leader) && wanted != (leader_vote > d.declare_threshold)) {
                double cost = 0;
                for (std::size_t i = 0; i < mine.size(); ++i) {
                    if (w.planets[at(mine[i])].governor == kNone) continue;
                    if (mine[i] != root) cost += gov_weight[i] / weights * want(w, votes[i].value, wanted);
                    cost += steward_weight[i] / weights * want(w, steward_votes[i].value, wanted);
                }
                const double gain = want(w, leader_vote, !wanted) * (0.5 + w.characters[at(leader)].risk);
                if (gain > v.overrule_cost * cost) {
                    war = !wanted;
                    resent(w, root, mine, x, wanted, observer);
                    if (war) {
                        ++w.ledger.wars_forced;
                    } else {
                        ++w.ledger.war_vetoes;
                        get(w, root, other).vetoed_until = w.now + v.veto_days * kDay;
                    }
                    if (observer) observer->log(w.now, war ? "war.forced" : "war.vetoed", root, "on " + std::to_string(other));
                }
            }
        }
        if (war) {
            if (observer) {
                observer->log(w.now, "war.vote", root,
                              "on " + std::to_string(other) + " support " + std::to_string(weights > 0 ? total / weights : 0) +
                                  " leader " + std::to_string(leader_vote) + " threshold " + std::to_string(d.declare_threshold) +
                                  " enemies " + std::to_string(enemies(w, root).size()) + " enemy_enemies " +
                                  std::to_string(enemies(w, other).size()));
            }
            declare_war(w, root, other, observer, weights > 0 ? total / weights : 0);
            declared = true;
            continue;
        }
        const Relation* after = find(w, root, other);  // a veto just now may have added it
        const double more = after && w.now < after->vetoed_until ? v.veto_grudge : 1;
        for (std::size_t i = 0; i < mine.size(); ++i) {
            if (votes[i].restless) grudge[i] = std::max(grudge[i], want(w, votes[i].value, true) * more);
        }
    }
    // FAC-19: a week of peace for a lord that wanted war, with commanders idle or money
    // piled up.
    if (!v.enabled || !at_peace || declared || leader == kNone) return;
    for (std::size_t i = 0; i < mine.size(); ++i) {
        if (mine[i] == root || grudge[i] <= 0) continue;
        opinion::deed(w, w.planets[at(mine[i])].governor, leader, DeedKind::KeptAtPeace, observer, grudge[i]);
        ++w.ledger.peace_grudges;
    }
}

void pay_ceasefire(World& w, Id root, Observer* observer) {
    for (const Relation& r : w.relations) {
        if (r.state != DipState::Ceasefire || r.payer != root || !is_root(w, r.payee)) continue;
        // One faction's treasury pays the other's (FAC-23), and only what it holds, as with
        // bounties (MIL-18).
        const double paid = fealty::draw(w, root, r.amount);
        w.planets[at(r.payee)].faction_treasury += paid;
        w.ledger.ceasefire_tribute += paid;
        if (paid < r.amount) {
            w.ledger.ceasefire_unpaid += r.amount - paid;
            if (observer) observer->log(w.now, "ceasefire.short", root, std::to_string(r.amount - paid) + " to " + std::to_string(r.payee));
        }
    }
}

void forget(World& w, Id planet) {
    std::erase_if(w.relations, [&](const Relation& r) { return r.a == planet || r.b == planet; });
}

void move_root(World& w, Id old_root, Id new_root) {
    forget(w, new_root);  // anything left from when it was last a root
    prizes::move(w, old_root, new_root);  // its bounties owed (MIL-18)
    for (Relation& r : w.relations) {
        if (r.a == old_root) r.a = new_root;
        if (r.b == old_root) r.b = new_root;
        if (r.payer == old_root) r.payer = new_root;
        if (r.payee == old_root) r.payee = new_root;
        if (r.a > r.b) {
            std::swap(r.a, r.b);
            std::swap(r.peace_income[0], r.peace_income[1]);
            std::swap(r.planets_lost[0], r.planets_lost[1]);
            std::swap(r.power_lost[0], r.power_lost[1]);
            std::swap(r.planets_at_start[0], r.planets_at_start[1]);
            std::swap(r.power_at_start[0], r.power_at_start[1]);
            std::swap(r.support[0], r.support[1]);
            std::swap(r.taken[0], r.taken[1]);
            std::swap(r.taken_at[0], r.taken_at[1]);
        }
    }
    // A faction can't be in a relation with itself.
    std::erase_if(w.relations, [](const Relation& r) { return r.a == r.b; });
}

namespace {

// What's left of a side's planets taken, faded to now (DIP-3).
double taken_now(const World& w, const Relation& r, std::size_t side) {
    const double months = static_cast<double>(w.now - r.taken_at[side]) / (30.0 * kDay);
    return r.taken[side] * std::pow(0.5, months / w.config.dip.taken_halflife_months);
}

// A side's share of the two sides' strength (DIP-3): its power at the declaration, split
// over all its wars by each enemy's power now, so a new war takes strength from the old.
double allotted(const World& w, const Relation& r, std::size_t side) {
    const Id root = side == 0 ? r.a : r.b, enemy = side == 0 ? r.b : r.a;
    double all = 0;
    for (Id e : enemies(w, root)) all += faction_power(w, e);
    const double share = all > 0 ? faction_power(w, enemy) / all : 1;
    return r.power_at_start[side] * share;
}

}  // namespace

double peace_price(const World& w, const Relation& r, std::size_t me, std::string* parts) {
    const auto& d = w.config.dip;
    const std::size_t them = 1 - me;
    const Id root = me == 0 ? r.a : r.b, enemy = me == 0 ? r.b : r.a;
    const double months = static_cast<double>(w.now - r.since) / (30.0 * kDay);
    // Outmatched, it pays; the stronger side wants paid.
    const double own = allotted(w, r, me), other = allotted(w, r, them);
    const double strength = own + other > 0 ? own / (own + other) : 0.5;
    const double outmatched = d.price_strength * (1 - 2 * strength), drift = d.price_drift * months;
    // The declarer wanted the war, the more so the stronger its vote.
    double wanted = 0;
    if (r.support[me] > 0) {
        const double t = d.declare_threshold;
        wanted = d.price_demand + d.price_vote * (t > 0 && r.support[me] > t ? std::log(r.support[me] / t) : 0);
    }
    // Results: losses count in full, gains by gain_weight.
    double sieged[2] = {0, 0};  // planets of each side the other has under siege
    for (const Siege& s : w.sieges) {
        if (!s.alive || s.node != kNone) continue;
        const Id holder = fealty::root_of(w, s.planet), attacker = fealty::root_of(w, w.armies[at(s.army)].home);
        if (holder == root && attacker == enemy) ++sieged[me];
        if (holder == enemy && attacker == root) ++sieged[them];
    }
    // Shares of what the side had at the declaration, at most all of it: a side that hires
    // a fleet during the war and loses it has lost everything, not many times that.
    auto frac = [&](double v, std::size_t side, bool planets) {
        const double base = planets ? r.planets_at_start[side] : r.power_at_start[side];
        return base > 0 ? std::min(1.0, v / base) : (v > 0 ? 1.0 : 0.0);
    };
    // How empty its faction's treasury is (DIP-3, FAC-23).
    const double empty = std::max(0.0, 1 - fealty::fill(w, root));
    const double lost = d.price_planets * frac(r.planets_lost[me], me, true) + d.price_power * frac(r.power_lost[me], me, false) +
                        d.price_sieges * frac(sieged[me], me, true) + d.price_empty * empty;
    const double won = d.price_power * frac(r.power_lost[them], them, false) + d.price_sieges * frac(sieged[them], them, true);
    const double taken = d.price_taken * taken_now(w, r, me);
    if (parts) {
        *parts = std::to_string(outmatched) + " " + std::to_string(-wanted) + " " + std::to_string(drift) + " " + std::to_string(lost) +
                 " " + std::to_string(-d.gain_weight * won) + " " + std::to_string(-taken);
    }
    return outmatched - wanted + drift + lost - d.gain_weight * won - taken;
}

namespace {

// Whether an armada of either side is gathering, on its way or fighting against the other
// (DIP-3). One that has done its work and stays to cover a planet isn't.
bool armada_out(const World& w, Id a, Id b) {
    return std::any_of(w.armies.begin(), w.armies.end(), [&](const Army& m) {
        if (!m.alive || m.relief || m.target == kNone || m.action == ArmyAction::Retreat) return false;
        const Id from = fealty::root_of(w, m.home), to = fealty::root_of(w, m.target);
        return (from == a && to == b) || (from == b && to == a);
    });
}

}  // namespace

Terms terms(const World& w, Id root, Id enemy) {
    const Relation* r = find(w, root, enemy);
    if (!r || r->state != DipState::War) return {.why = "You aren't at war"};
    if (static_cast<double>(w.now - r->since) < static_cast<double>(w.config.dip.min_war_days) * kDay) return {.why = "They won't talk yet: the war has only begun"};
    if (armada_out(w, root, enemy)) return {.why = "Not while a fleet is out against the other"};
    // Midway between the two sides' prices, as in any peace talk (DIP-3). Where the player's side would hold out for more than the
    // enemy will give, the player may still settle for the most it will.
    const auto side = static_cast<std::size_t>(side_of(*r, root));
    const double theirs = peace_price(w, *r, 1 - side), ours = std::max(peace_price(w, *r, side), -theirs);
    const double share = (theirs - ours) / 2;
    return {.pays = share * std::max(0.0, faction_income(w, share > 0 ? enemy : root))};
}

bool make_peace(World& w, Id root, Id enemy, Observer* observer) {
    const Terms t = terms(w, root, enemy);
    if (t.why) return false;
    make_ceasefire(w, t.pays > 0 ? enemy : root, t.pays > 0 ? root : enemy, std::abs(t.pays), observer);
    return true;
}

void daily(World& w, Observer* observer) {
    const auto& d = w.config.dip;
    for (std::size_t i = 0; i < w.relations.size(); ++i) {
        if (w.relations[i].state != DipState::War || w.now < w.relations[i].next_talk) continue;
        Relation& r = w.relations[i];
        if (armada_out(w, r.a, r.b)) continue;  // it talks once the armada is done (DIP-3)
        r.next_talk = w.now + static_cast<Time>(d.talk_days * w.rng[Stream::Diplomacy].uniform(0.5, 1.5) * kDay);
        if (state(w, r.a, r.b) != DipState::War) continue;  // a side is no longer a root
        if (const bool led_a = leads(w, r.a), led_b = leads(w, r.b); led_a || led_b) {  // it's the player's to say (CHR-25)
            // Whether the player who leads this side has said to take the peace there is.
            const auto wants = [&](Id root, Id enemy) {
                const Terms t = terms(w, root, enemy);
                const PeaceOrders orders = player_of(w, w.planets[at(root)].governor)->council.peace;
                return !t.why && (orders == PeaceOrders::Any || (orders == PeaceOrders::IfPaid && t.pays > 0));
            };
            // With a player leading each side, it takes both (NET-6).
            const Id led = led_a ? r.a : r.b, enemy = led_a ? r.b : r.a;
            if ((!led_a || wants(r.a, r.b)) && (!led_b || wants(r.b, r.a))) make_peace(w, led, enemy, observer);
            continue;
        }
        // The prices meet when the one will pay at least what the other wants; the payer
        // pays the midpoint, a share of its own income a month (DIP-3).
        std::string parts_a, parts_b;
        const double pa = peace_price(w, r, 0, observer ? &parts_a : nullptr), pb = peace_price(w, r, 1, observer ? &parts_b : nullptr);
        if (observer) {
            // Each side's parts: outmatched, wanted, drift, losses, gains, planets taken.
            observer->log(w.now, "war.talk", r.a,
                          "with " + std::to_string(r.b) + " price " + std::to_string(pa) + " " + std::to_string(pb) + " a " + parts_a +
                              " b " + parts_b);
        }
        if (pa + pb < 0) continue;
        const Id payer = pa >= pb ? r.a : r.b, payee = pa >= pb ? r.b : r.a;
        make_ceasefire(w, payer, payee, std::abs(pa - pb) / 2 * std::max(0.0, faction_income(w, payer)), observer);
    }
}

void record_loss(World& w, Id loser, Id winner, double planets, double power) {
    const Relation* found = find(w, loser, winner);
    if (!found || found->state != DipState::War) return;
    Relation& r = get(w, loser, winner);
    const std::size_t side = at(side_of(r, loser));
    r.planets_lost[side] += planets;
    r.power_lost[side] += power;
    if (planets > 0) {
        const std::size_t taker = 1 - side;
        r.taken[taker] = taken_now(w, r, taker) + (r.planets_at_start[side] > 0 ? planets / r.planets_at_start[side] : 1);
        r.taken_at[taker] = w.now;
    }
}

}  // namespace lattice::diplomacy
