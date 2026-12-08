#pragma once

#include <vector>

#include "lattice/world.hpp"

// The faction's vote on a conquest and its leader's overrule (FAC-18, FAC-19).
namespace lattice::votes {

// Who receives a planet the army from `home` took, before keep or grant runs down its
// branch (FAC-8). Candidates: home, the planets whose commanders were in the army
// (`senders`), and the faction's root. Every lord in the faction votes, weighted by the
// size of its branch; its planet's steward casts vote.steward_share of that weight by its
// own opinions, with no self bonus for its governor (court round). Each scores each
// candidate
//   vote.took_bonus if its army took it - value.protect x its travel days to the planet
//   + vote.self_bonus for itself, else fealty.w_favor x opinion / 100
//     - vote.w_danger x the ambition the planet would give it (FAC-20; never the root).
// The root's governor overrules the vote with its own choice when
//   (its score for its choice - its score for the vote's) x (0.5 + risk tolerance)
//   > vote.overrule_cost x sum over the other lords of branch share x want,
// want being clamp(score for the vote's - score for the leader's, 0, 1). Each such lord
// thinks less of the leader (deed.overruled x want). If home doesn't receive it, its
// governor thinks less of the receiver and of the leader (deed.vote_lost x worth).
Id conquest(World& world, Id home, const std::vector<Id>& senders, Id planet, double worth, Observer* observer);

}  // namespace lattice::votes
