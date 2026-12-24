#pragma once

#include <limits>
#include <memory>

#include "lattice/world.hpp"
#include "trade/board.hpp"

// Merchants (SYS-7, TRD-3 to TRD-5) and faction merchant salaries (SYS-9).
namespace lattice::merchant {

// A planned trip: stops[0] is where the merchant is now; at each stop it sells what's
// aboard and buys stops[i].buy for the next leg.
struct Plan {
    std::vector<TripStop> stops;
    double value = 0;  // believed profit after fuel and running costs
    double days = 0;
    double score = -std::numeric_limits<double>::infinity();  // value per day
    Id supply = kNone;      // a posted delivery it takes on the first leg (MSN-15)
    double supply_qty = 0;  // how much of it
    board::Load haul{};     // the Authority's load it signs for on the first leg (MSN-7)
};

// The best trip from the character's planet. As a faction merchant of `root` it uses the
// three shapes (TRD-3); otherwise single trips (TRD-4). With its hold empty it also weighs
// each delivery posted here (MSN-15): bought at this market up to the order's price and
// sold to the issuer at it; a faction merchant delivering outside comes back with a leg.
// Uses the character's own facts, and the actual market where it stands. An independent
// also weighs the Authority's loads from here (MSN-7), quoted from its computer's facts.
Plan best_trip(const World& world, const Character& c, Id root, class Pictures* shared = nullptr);
// The trip it sets off on: the best, or with merchant.choice_band one of those paying
// within the band of it, drawn more often the more it pays (SYS-7, guess round).
Plan choose_trip(World& world, const Character& c, Id root);

// Weekly: what every merchant supposes a market pays for a good it has no news of
// (INF-5, guess round), into Planet::guess. Only with merchant.guess_fetch.
void update_guesses(World& world);

// Market pictures shared by plans that see the same world and the same facts (a ship
// weighing's, SYS-8): each market is pictured once. Valid only while neither changes, so
// one lives no longer than the decision it serves. Results are as without it.
class Pictures {
public:
    Pictures();
    ~Pictures();
    Pictures(const Pictures&) = delete;
    Pictures& operator=(const Pictures&) = delete;
    struct Impl;
    std::unique_ptr<Impl> impl;
};

// A trading house's trip (TRD-20): out with one good, back with another, either of them
// none. stake is the money the ship carries to buy the second.
struct Charter {
    Id target = kNone;
    Good out = kGoodCount, back = kGoodCount;
    double qty = 0, back_qty = 0, stake = 0;
    double fee = 0, profit = 0, days = 0;
    double limit = 0;     // the most worth paying for the return load: what home gives for the last of it
    double promised = 0;  // before the fee, and before what past trips have taught
};
// The trip paying most a day after the fee, by the prices the planet knows, to somewhere
// not in `busy`. It never sells life support below its own people's reserve.
Charter best_charter(const World& world, Id planet, const std::vector<Id>& busy);

// Where else the cargo aboard might sell, on the way home: none if home pays as well.
Id next_buyer(const World& world, Id character, const Facts& known, Id home);

// Starts a plan: buys for the first leg and sets off.
void start(World& world, Id character, const Plan& plan, Observer* observer);
// At a stop: sells what's aboard, buys for the next leg, moves on or ends the trip.
void at_stop(World& world, Id character, Observer* observer);

// The nearest planet whose prices the character hasn't seen for merchant.stale_days,
// or none (TRD-4: look somewhere else).
Id explore_target(const World& world, const Character& c);

// At a planet of a faction whose root offers merchant salaries: an independent takes one
// when salary + merchant.info_value beats what the shapes cost it; a faction merchant
// quits when that flips (SYS-9).
void consider_salary(World& world, Id character, Observer* observer);
// Monthly, from the root's treasury.
void pay_salaries(World& world, Id root, Observer* observer);

// The salaried merchant's root, or none.
Id employer_root(const World& world, Id character);

// One leg's trade, for those whose trips aren't their own (a spy's cover, INF-14): buy what
// best pays at `next` by belief, and sell what's aboard here.
void buy_for(World& world, Id character, Id next);
void sell_here(World& world, Id character);

// One trade at a time, for the player (CHR-17), on the terms any merchant gets. Each returns how
// much changed hands: buying stops at what it can pay, and there's one good aboard at a time.
double sell(World& world, Id character, double qty);
double buy(World& world, Id character, Good good, double qty, double max_unit = std::numeric_limits<double>::max());
// The Authority's loads from here (MSN-7), the best to each planet.
std::vector<board::Load> loads(const World& world, Id character);
// Takes as much of a posted delivery (MSN-15) as it can hold and pay for, and buys it; and hands it over
// to the planet that ordered it, if it's there.
bool take_supply(World& world, Id character, Id mission, Observer* observer);
void hand_over(World& world, Id character, Observer* observer);

}  // namespace lattice::merchant
