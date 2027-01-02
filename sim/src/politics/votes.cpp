#include "politics/votes.hpp"

#include <algorithm>
#include <string>

#include "politics/ambition.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "war/diplomacy.hpp"

namespace lattice::votes {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

}  // namespace

Award conquest(World& w, Id home, Id took, const std::vector<Part>& parts, Id t, double worth, Observer* observer) {
    const Config& c = w.config;
    const Id seat = w.characters[at(took)].governs;  // none: it stands for itself
    const Award unvoted = seat != kNone ? Award{seat, kNone} : Award{home, kNone};
    const Id root = fealty::root_of(w, home);
    if (!c.vote.enabled || w.planets[at(root)].pirate) return unvoted;
    auto gov = [&](Id p) { return w.planets[at(p)].governor; };

    std::vector<Id> cands{seat};  // the leader first; none for one with no planet
    auto add = [&](Id p) {
        if (p == kNone || gov(p) == kNone || fealty::root_of(w, p) != root) return;
        if (std::find(cands.begin(), cands.end(), p) == cands.end()) cands.push_back(p);
    };
    for (const Part& s : parts) add(s.planet);
    add(root);
    if (cands.size() < 2) return unvoted;
    auto person = [&](Id cand) { return cand == kNone ? took : gov(cand); };

    // The power a planet like this one supports in the faction, by its share of the
    // faction's income: what holding it adds to a branch's strength.
    const double income = diplomacy::faction_income(w, root);
    const double extra = income > 0 ? diplomacy::faction_power(w, root) * diplomacy::planet_income(w, t) / income : 0;
    std::vector<double> danger(cands.size(), 0);
    for (std::size_t i = 0; i < cands.size(); ++i) {
        if (cands[i] != root && cands[i] != kNone) danger[i] = c.vote.w_danger * ambition::of(w, cands[i], extra);
    }
    // How much of taking it was each one's doing: the leader's all of it, the others' by the strength that came from them.
    std::vector<double> took_part(cands.size(), 0);
    took_part[0] = 1;
    for (const Part& s : parts) {
        for (std::size_t i = 1; i < cands.size(); ++i) {
            if (cands[i] == s.planet) took_part[i] += s.share;
        }
    }
    // A voter is a lord, or its planet's steward (court round), who scores by its own
    // opinions, so its governor gets no self bonus from it.
    struct Voter {
        Id planet = kNone, who = kNone;
        double weight = 0;
        std::vector<double> scores;
    };
    auto score = [&](const Voter& v, std::size_t i) {
        const Id cand = cands[i];
        double s = c.vote.took_bonus * took_part[i] - c.value.protect * w.derived.travel(cand == kNone ? root : cand, t);
        if (cand == v.planet && v.who == gov(v.planet)) return s + c.vote.self_bonus;
        return s + c.fealty.w_favor * opinion::get(w, v.who, person(cand)) / 100 - danger[i];
    };

    // Which of them the player would have (CHR-24): whoever they've said, or if they haven't, themselves. As leader they leave it to
    // their lords until they've said (CHR-25). None of them: they don't vote.
    const auto players_pick = [&](Id planet) {
        const Player* theirs = player_of(w, gov(planet));  // it's only asked of a planet a player governs
        const Id backs = theirs ? theirs->council.backs : kNone;
        const Id want = backs != kNone ? backs : planet != root ? planet : kNone;
        return want == kNone ? cands.size() : static_cast<std::size_t>(std::find(cands.begin(), cands.end(), want) - cands.begin());
    };

    // Every voter's scores, and its weight: its branch's size, a steward taking
    // vote.steward_share of its planet's.
    std::vector<Voter> voters;
    std::vector<double> total(cands.size(), 0);
    double weights = 0;
    for (Id v : fealty::faction_planets(w, root)) {
        if (v == t || gov(v) == kNone) continue;
        const auto size = static_cast<double>(fealty::below(w, v).size() + 1);
        const Id steward = w.planets[at(v)].steward;
        const bool has_steward = steward != kNone && w.characters[at(steward)].alive;
        const double part = has_steward ? c.vote.steward_share : 0;
        if (!is_player(w, gov(v)) || players_pick(v) < cands.size()) voters.push_back({v, gov(v), size * (1 - part), {}});
        if (has_steward) voters.push_back({v, steward, size * part, {}});
    }
    std::size_t leader_at = voters.size();
    for (std::size_t k = 0; k < voters.size(); ++k) {
        Voter& v = voters[k];
        v.scores.resize(cands.size());
        for (std::size_t i = 0; i < cands.size(); ++i) {
            v.scores[i] = is_player(w, v.who) ? (i == players_pick(v.planet) ? 1 : 0) : score(v, i);
            total[i] += v.weight * v.scores[i];
        }
        weights += v.weight;
        if (v.planet == root && v.who == gov(root)) leader_at = k;
    }
    const auto best = [](const std::vector<double>& s) {
        return static_cast<std::size_t>(std::max_element(s.begin(), s.end()) - s.begin());
    };
    const std::size_t won = best(total);
    ++w.ledger.conquest_votes;

    // The leader's own choice (FAC-19).
    std::size_t final_at = won;
    if (leader_at < voters.size()) {
        const std::vector<double>& mine = voters[leader_at].scores;
        const std::size_t pick = best(mine);
        if (pick != won) {
            std::vector<double> want(voters.size(), 0);
            double cost = 0;
            for (std::size_t k = 0; k < voters.size(); ++k) {
                if (k == leader_at) continue;
                want[k] = std::clamp(voters[k].scores[won] - voters[k].scores[pick], 0.0, 1.0);
                cost += voters[k].weight / weights * want[k];
            }
            const double gain = (mine[pick] - mine[won]) * (0.5 + w.characters[at(gov(root))].risk);
            if (gain > c.vote.overrule_cost * cost || is_player(w, gov(root))) {
                final_at = pick;
                ++w.ledger.conquest_overrules;
                for (std::size_t k = 0; k < voters.size(); ++k) {
                    if (k != leader_at) opinion::deed(w, voters[k].who, gov(root), DeedKind::Overruled, observer, want[k]);
                }
            }
        }
    }

    const Id receiver = cands[final_at];
    if (final_at != 0) {
        ++w.ledger.votes_lost;
        opinion::deed(w, took, gov(receiver), DeedKind::VoteLost, observer, worth);
        if (receiver != root) opinion::deed(w, took, gov(root), DeedKind::VoteLost, observer, worth);
    }
    if (observer) {
        observer->log(w.now, "vote.conquest", t,
                      "took " + std::to_string(took) + " voted " + std::to_string(person(cands[won])) + " receives " +
                          std::to_string(person(receiver)));
    }
    return receiver == kNone ? Award{root, took} : Award{receiver, kNone};
}

}  // namespace lattice::votes
