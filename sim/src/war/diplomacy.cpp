#include "war/diplomacy.hpp"

#include <algorithm>
#include <cmath>
#include <string>

#include "chars/contracts.hpp"
#include "chars/ships.hpp"
#include "economy/economy.hpp"
#include "info/facts.hpp"
#include "politics/opinion.hpp"
#include "politics/roles.hpp"
#include "politics/fealty.hpp"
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

// The monthly income of target's planets within dip.border_days of any of root's: what a
// war with it could take (DIP-4).
double border_income(const World& w, Id root, Id target) {
    const std::vector<Id> mine = fealty::faction_planets(w, root), theirs = fealty::faction_planets(w, target);
    double total = 0;
    for (Id q : theirs) {
        for (Id p : mine) {
            if (w.derived.travel(p, q) <= w.config.dip.border_days) {
                total += planet_income(w, q);
                break;
            }
        }
    }
    return total;
}

// SYS-12's war vote of root's faction against target, from each governor's own position.
// *(proposed)* Strength and wealth are read from the world, not from beliefs, until
// facts carry them.
// What a faction's war vote against a target is weighed from (DIP-4): the same for every
// governor in it.
struct Basis {
    double power_own = 0, power_target = 1, peace = 0, wars = 0, losses = 0;
    std::vector<Id> theirs;
};

Basis basis(const World& w, Id root, Id target) {
    Basis b;
    const Relation* rel = find(w, root, target);
    b.power_own = faction_power(w, root);
    b.power_target = std::max(1.0, faction_power(w, target));
    const double income_now = faction_income(w, root);
    const double income_then = rel ? rel->peace_income[at(side_of(*rel, root))] : income_now;
    b.peace = income_then > 0 ? income_now / income_then - 1 : 0;
    b.wars = static_cast<double>(enemies(w, root).size());
    for (const Relation& r : w.relations) {
        if ((r.a == root || r.b == root) && r.state == DipState::War) b.losses += r.planets_lost[at(side_of(r, root))];
    }
    b.theirs = fealty::faction_planets(w, target);
    return b;
}

// One governor's vote, before its weight, and whether it's restless: commanders idle or
// money piled up past its reserve (FAC-19).
struct Vote {
    double value = 0;
    bool restless = false;
};

// risk: the voter's risk tolerance, the governor's or its steward's (court round).
Vote vote_of(const World& w, const Basis& b, Id p, double risk) {
    const auto& d = w.config.dip;
    const Planet& planet = w.planets[at(p)];
    double near = 0;
    for (Id q : b.theirs) {
        // Rich enemy planets near its border (DIP-4): their income, and the spoils their
        // treasuries would yield spread over the months a capture is valued on (MIL-19).
        if (w.derived.travel(p, q) <= d.border_days) {
            near += planet_income(w, q) + prizes::spoils_of(w, q) / std::max(1.0, w.config.value.invade_months);
        }
    }
    const double idle = sworn_power(w, planet.governor, true) / w.config.value.power_ref;
    // Money piled up past a reserve wants spending (DIP-4).
    const auto& bc = w.config.budget;
    const double hoard = std::clamp(planet.treasury / economy::treasury_reserve(w.config, planet) - 1, 0.0, bc.hoard_cap);
    const double value = (d.w_idle * idle + d.w_targets * near / std::max(1.0, planet_income(w, p)) +
                          d.w_strength * (b.power_own / b.power_target - 1) + d.w_peace * b.peace + d.w_treasury * hoard -
                          d.w_wars * b.wars - d.w_losses * b.losses) *
                         (0.5 + risk);
    return {value, idle > 0 || hoard > 0};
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
    return w.planets[at(p)].defence + (gov == kNone ? 0 : sworn_power(w, gov, false));
}

void declare_war(World& w, Id a, Id b, Observer* observer) {
    Relation& r = get(w, a, b);
    r.state = DipState::War;
    r.since = w.now;
    r.planets_lost = r.power_lost = {0, 0};
    r.planets_at_start = {static_cast<double>(fealty::faction_planets(w, r.a).size()),
                          static_cast<double>(fealty::faction_planets(w, r.b).size())};
    r.power_at_start = {faction_power(w, r.a), faction_power(w, r.b)};
    r.hoped = {border_income(w, r.a, r.b), border_income(w, r.b, r.a)};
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
    return vote_of(w, basis(w, fealty::root_of(w, planet), target), planet, w.characters[at(w.planets[at(planet)].governor)].risk).value;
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

    // Suing for peace (DIP-3), from the root's own losses and weariness.
    for (Id enemy : enemies(w, root)) {
        const Relation& r = *find(w, root, enemy);
        const std::size_t me = at(side_of(r, root)), them = 1 - me;
        const double planets = r.planets_at_start[me] > 0 ? r.planets_lost[me] / r.planets_at_start[me] : 0;
        const double power = r.power_at_start[me] > 0 ? r.power_lost[me] / r.power_at_start[me] : 0;
        const double income = std::max(1.0, faction_income(w, root));
        const double treasury = std::min(0.0, w.planets[at(root)].treasury) / income;
        const double months = static_cast<double>(w.now - r.since) / (30.0 * kDay);
        const double score = -d.s_planets * planets - d.s_power * power + d.s_treasury * treasury - d.s_months * months;
        if (score >= -d.sue_threshold) continue;
        // The winner hears no offer until its armies could have reached the front.
        if (w.now - r.since < d.min_war_days * kDay) continue;
        const double offer = d.tribute_rate * std::min(-score, 3.0) * income;
        // The winner's view of carrying on: what it has been taking a month, or, if more,
        // what it hoped to take, by its share of the two sides' power, fading as the war
        // drags on.
        const std::vector<Id> mine = fealty::faction_planets(w, root);
        double avg = 0;
        for (Id p : mine) avg += planet_income(w, p);
        avg = mine.empty() ? 0 : avg / static_cast<double>(mine.size());
        const double taken = r.planets_lost[me] / std::max(1.0, months) * avg * w.config.value.invade_months / 12;
        const double own = faction_power(w, enemy), other = faction_power(w, root);
        const double share = own + other > 0 ? own / (own + other) : 0.5;
        const double hope = d.hope_share * r.hoped[them] * share * std::pow(0.5, months / d.hope_halflife_months);
        if (offer >= std::max(taken, hope)) make_ceasefire(w, root, enemy, offer, observer);
    }

    // The war vote against each neighbour at peace (DIP-4); none during the warm-up, so
    // markets and labour settle first (GEN-10).
    if (w.now < w.config.gen.warmup_days * kDay) return;
    const auto& v = w.config.vote;
    const bool at_peace = enemies(w, root).empty();
    const std::vector<Id> mine = fealty::faction_planets(w, root);
    const std::vector<std::int64_t> size = branch_sizes(w);
    const Id leader = w.planets[at(root)].governor;
    // The most each lord wanted a war it isn't getting (FAC-19).
    std::vector<double> grudge(mine.size(), 0);
    bool declared = false;
    for (Id other = 0; other < static_cast<Id>(w.planets.size()); ++other) {
        if (other == root || !is_root(w, other) || state(w, root, other) != DipState::Peace) continue;
        if (fealty::faction_planets(w, other).size() < 1 || !neighbours(w, root, other)) continue;
        const Basis b = basis(w, root, other);
        // Each lord votes, and its planet's steward with vote.steward_share of the weight,
        // by its own risk tolerance (DIP-4, court round).
        std::vector<Vote> votes(mine.size()), steward_votes(mine.size());
        std::vector<double> gov_weight(mine.size(), 0), steward_weight(mine.size(), 0);
        double total = 0, weights = 0, leader_vote = 0;
        for (std::size_t i = 0; i < mine.size(); ++i) {
            const Planet& q = w.planets[at(mine[i])];
            if (q.governor == kNone) continue;
            const auto weight = static_cast<double>(size[at(mine[i])]);
            const bool has_steward = q.steward != kNone && w.characters[at(q.steward)].alive;
            const double part = has_steward ? v.steward_share : 0;
            votes[i] = vote_of(w, b, mine[i], w.characters[at(q.governor)].risk);
            gov_weight[i] = weight * (1 - part);
            total += gov_weight[i] * votes[i].value;
            if (has_steward) {
                steward_votes[i] = vote_of(w, b, mine[i], w.characters[at(q.steward)].risk);
                steward_weight[i] = weight * part;
                total += steward_weight[i] * steward_votes[i].value;
            }
            weights += weight;
            if (mine[i] == root) leader_vote = votes[i].value;
        }
        const Relation* rel = find(w, root, other);
        const bool vetoed = rel && w.now < rel->vetoed_until;
        bool war = false;
        if (!vetoed) {
            const bool wanted = weights > 0 && total / weights > d.declare_threshold;
            war = wanted;
            // FAC-19: the leader overrules the vote, either way, when what it wants
            // outweighs the want of the lords it goes against.
            if (v.enabled && leader != kNone && wanted != (leader_vote > d.declare_threshold)) {
                double cost = 0;
                for (std::size_t i = 0; i < mine.size(); ++i) {
                    if (w.planets[at(mine[i])].governor == kNone) continue;
                    if (mine[i] != root) cost += gov_weight[i] / weights * want(w, votes[i].value, wanted);
                    cost += steward_weight[i] / weights * want(w, steward_votes[i].value, wanted);
                }
                const double gain = want(w, leader_vote, !wanted) * (0.5 + w.characters[at(leader)].risk);
                if (gain > v.overrule_cost * cost) {
                    war = !wanted;
                    for (std::size_t i = 0; i < mine.size(); ++i) {
                        const Planet& q = w.planets[at(mine[i])];
                        if (q.governor == kNone) continue;
                        if (mine[i] != root) {
                            opinion::deed(w, q.governor, leader, DeedKind::Overruled, observer, want(w, votes[i].value, wanted));
                        }
                        if (steward_weight[i] > 0) {
                            opinion::deed(w, q.steward, leader, DeedKind::Overruled, observer, want(w, steward_votes[i].value, wanted));
                        }
                    }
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
            declare_war(w, root, other, observer);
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
        // Only what the treasury holds, as with bounties (MIL-18): a ceasefire can't put a
        // planet into debt (tuning pass, part 2).
        const double paid = std::min(r.amount, std::max(0.0, w.planets[at(root)].treasury));
        w.planets[at(root)].treasury -= paid;
        w.planets[at(r.payee)].treasury += paid;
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
        }
    }
    // A faction can't be in a relation with itself.
    std::erase_if(w.relations, [](const Relation& r) { return r.a == r.b; });
}

void record_loss(World& w, Id loser, Id winner, double planets, double power) {
    const Relation* found = find(w, loser, winner);
    if (!found || found->state != DipState::War) return;
    Relation& r = get(w, loser, winner);
    const std::size_t side = at(side_of(r, loser));
    r.planets_lost[side] += planets;
    r.power_lost[side] += power;
}

}  // namespace lattice::diplomacy
