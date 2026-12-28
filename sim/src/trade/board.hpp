#pragma once

#include "lattice/world.hpp"

// The Trade Authority's board (MSN-7, SYS-23): a mission computer at every lawful planet,
// holding the market facts its carriers pool, and the Authority's own loads, carried by
// independents for a fixed fee. How a merchant weighs a load is merchant::best_trip.
namespace lattice::board {

// Bulk freight: a load this big, tons (MSN-7).
inline constexpr double kBulk = 1500;
inline constexpr double kBulkNear = 20;  // days, for the ship it's offered to

// One load, as the board quotes it to one carrier.
struct Load {
    Id to = kNone;
    Good good = kGoodCount;
    double qty = 0;
    double sale = 0;   // what its prices say the load will fetch
    double stale = 1;  // 1, and 1 more for each board.stale_days its prices are old
    double fee = 0;    // the carrier's, fixed
    double cut = 0;    // what the Authority means to keep
    bool rush = false;
    bool relief = false;  // a small load for a planet nearby that's short (the player's, MSN-7)
    bool bulk = false;  // big enough to pay freight, by the ton and the day, where that's more (the player's, MSN-7)
};

// The world opens: every computer has that day's prices at every lawful planet.
void open(World& world);

// A carrier's prices and sector risks go into the computer at a planet, which keeps the
// newer of each. Nothing comes out but quotes.
void report(World& world, Id character, Id planet);
// A character landed: one that has carried for the Authority reports, so long as it's an
// independent still.
void landed(World& world, Id character);
// Its depots sell what their planets will now buy; a planet turned pirate takes what's in
// its depot. What the Authority has learnt of its prices fades a little (board.forget_days).
void daily(World& world);

// Whether it has the Authority's load aboard.
bool hauling(const World& world, const Character& c);

// The share by which its sales fall short of what its prices said, at fresh prices, learnt
// from its loads: others fill the same gap, and prices move. It quotes only what still
// pays after allowing for it.
double slip(const World& world);

// The most it puts into one load now: board.load_share of its treasury, less the fees it
// already owes.
double stake(const World& world);

// How long a carrier has, in days (MSN-3).
double deadline_days(const World& world, Id from, Id to, bool rush);

// The character signs for a load where it is: the Authority buys it at that market, and
// the computer counts it as already sold where it's going, so the next quote allows for
// it. False if nothing could be bought.
bool take(World& world, Id character, const Load& load, Observer* observer);
// At the load's destination: the Authority sells it there and pays the fee, taking
// whatever the price has done since. What the market won't buy goes to its depot there.
void deliver(World& world, Id character, Observer* observer);
// The carrier can't set off after all: the load goes back to the market it came from.
void hand_back(World& world, Id character);
// The haul failed (missions::fail): a load still aboard is the carrier's, which owes the
// Authority what it cost; a load lost with the ships is the Authority's loss.
void failed(World& world, Id mission);

}  // namespace lattice::board
