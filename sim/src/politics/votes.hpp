#pragma once

#include <vector>

#include "lattice/world.hpp"

// The faction's vote on a conquest and its leader's overrule (FAC-18, FAC-19).
namespace lattice::votes {

// Who a conquest goes to: a lord's planet, whose branch keep or grant then runs down
// (FAC-8), or, when the armada's leader has no planet and wins it, the leader itself as its
// governor, under whichever lord keep or grant picks from the root down (MIL-28).
struct Award {
    Id planet = kNone;    // the lord's, or the root's
    Id governor = kNone;  // the leader, when it's to govern the prize itself
};

// A lord with a part in taking a planet: it came itself, or its commanders did, with this share of the armada's strength.
struct Part {
    Id planet = kNone;
    double share = 0;
};

// Who receives a planet an armada mustered at `home` took. Candidates: its leader (by the
// planet it governs, or itself), the lords who came with it or whose commanders did
// (`parts`), and the faction's root. Every lord in the faction votes, weighted by the
// size of its branch; its planet's steward casts vote.steward_share of that weight by its
// own opinions, with no self bonus for its governor (court round). Each scores each
// candidate
//   vote.took_bonus if it led the armada, else its part of that - value.protect x its travel days to the planet
//   + vote.self_bonus for itself, else fealty.w_favor x opinion / 100
//     - vote.w_danger x the ambition the planet would give it (FAC-20; never the root).
// The root's governor overrules the vote with its own choice when
//   (its score for its choice - its score for the vote's) x (0.5 + risk tolerance)
//   > vote.overrule_cost x sum over the other lords of branch share x want,
// want being clamp(score for the vote's - score for the root's, 0, 1). Each such lord
// thinks less of the root (deed.overruled x want). An armada's leader who doesn't receive it
// thinks less of whoever does and of the root (deed.vote_lost x worth).
Award conquest(World& world, Id home, Id leader, const std::vector<Part>& parts, Id planet, double worth, Observer* observer);

}  // namespace lattice::votes
