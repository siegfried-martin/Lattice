#pragma once

#include <limits>

#include "lattice/world.hpp"

// Missions and careers (SYS-8, CHR-10, CHR-11, INF-10).
namespace lattice::missions {

// A courier run from a liege to a vassal, posted as a mission at the liege's planet
// instead of automated (INF-8). Untaken, it goes automated when it expires.
void post_courier(World& world, Id liege, Id vassal, Observer* observer);

// A spy job (MSN-11, SYS-17) posted at a planet against a target, paid by `payer` (its
// steward, else its governor): the pay leaves its money now and comes back if the job
// expires or fails. copy: a copy-data job, else a landing.
Id post_spy(World& world, Id planet, Id payer, Id target, bool copy, double pay, Observer* observer);

// Weekly, per root: trade scouting of the outside market it has heard least of (INF-9).
void root_weekly(World& world, Id planet, Observer* observer);

// Weekly, per lawful planet (MSN-16): people give up on an unhappy planet, more the unhappier
// it is, and wait at its port; up to passenger.per_planet runs are posted to carry them to
// the happiest planet its governor knows of in reach, crowding counted against it.
void post_passengers(World& world, Id planet, Observer* observer);

// Weekly, per lawful planet with a trading house (TRD-20): posts the best charter its
// steward knows of, one at a time for each level of the house.
void post_charter(World& world, Id planet, Observer* observer);

// An errand (MSN-14): one passenger run posted at a lawful planet not under siege for a
// bottom-rung character that has waited there with nothing to do: in open space, or by
// the Lattice if open space doesn't get out and its hull has a drive, the fare then
// covering the fuel, or else to the nearest lawful planet it can reach. kNone under siege.
Id post_errand(World& world, Id planet, Id flier, Observer* observer);

// Weekly, per planet (proposed): a border planet at war posts a scout mission toward the
// nearest enemy planet, flown as a sortie (INF-9); a planet whose sector's risk passes
// security.risk_post posts a patrol over its own space (MIL-5).
void planet_weekly(World& world, Id planet, Observer* observer);

// A planet's gate has been dark security.alarm_hours (WLD-9): it posts a patrol to clear
// it, security.alarm_days on station at the gate. False if one is already open there.
bool post_alarm(World& world, Id planet, Observer* observer);

// A Trade Authority clearing contract at a planet (FAC-14): a patrol paid by the
// Authority. False if one is already open there.
bool post_clearing(World& world, Id planet, Observer* observer);

// Spawned bounties (MSN-6, MSN-10). Posts one at a planet for a sector, sized and paid by
// its risk: one kill per point of risk up to hunt.kills, or, with chance hunt.named_share,
// one named pirate. The Authority pays, or the planet's root from its bounty tally.
void post_hunt(World& world, Id planet, Id sector, double risk, bool authority, Observer* observer);
// Whether anyone is patrolling or hunting a sector, or a bounty for it is open at a planet.
bool hunted(const World& world, Id planet, Id sector);
// PIR-23: the last pirate to raid a sector lately, whose fleet a faction would have hunted down;
// kNone if there's none.
Id wanted(const World& world, Id sector);
// The planet's root has the wanted fleet of a sector this risky hunted down: a party of its
// commanders near enough, together strong enough, or failing that a bounty on the planet's board
// for one hunter who is.
void hunt_fleet(World& world, Id planet, Id sector, double risk, Observer* observer);
// A day's part on station: a hunter may learn where its quarry is, and its whole party goes there.
void track(World& world, Id character, double days);
// Everyone after the same quarry as this hunter within a distance of a point, it included.
std::vector<Id> party(const World& world, Id character, double x, double y, double range);
// A pirate's fleet is destroyed: those hunting it who fought it have earned their bounty, and the
// rest of their party with them.
void fleet_lost(World& world, Id pirate, Observer* observer);
// A ship of it that cost this much is destroyed: work done for everyone hunting it with those there.
void fleet_hit(World& world, Id pirate, double worth);
// The player destroyed a ship of it that cost this much: what they're paid for if they're hunting it.
void player_hit(World& world, Id who, Id pirate, double worth);
// A hunter's time on station is up: it fights what it found, one target after another.
// False if it lost its fleet, and with it its route.
bool hunt(World& world, Id character, Observer* observer);

// pay = base x (1 + mission.pay_growth x days waiting).
double asking(const World& world, const Mission& m);
// The same, or what its planet has to pay it with, if that's less: it's set aside when the job is taken (MSN-2).
double pay_now(const World& world, const Mission& m);
bool qualifies(const World& world, Id character, const Mission& m);
// Why it doesn't, for the board the player reads; nullptr if it does.
const char* why_not(const World& world, Id character, const Mission& m);
// Days on station a patrol or a hunt takes, and the days its deadline allows for (MSN-3).
double work_days(const World& world, const Mission& m);
double trip_days(const World& world, const Mission& m);
// Whether the Lattice makes the trip from a to b no quicker, or hardly (TRD-18): work between them is for any ship.
bool local(const World& world, Id a, Id b);
// One of the Authority's own messages (MSN-18): one way, and paid where it ends. Only the player is offered any.
bool dispatch(const Mission& m);
// The days it would be given if taken now (MSN-3): mission.deadline_mult x its reference days, and less the
// longer it has waited, down to a rush's at mission.rush_age.
double time_allowed(const World& world, const Mission& m);
// Whether waiting has made it one.
bool rushed(const World& world, const Mission& m);
// The days this fleet would take over it, with no stops.
double own_days(const World& world, Id character, const Mission& m);

struct Offer {
    Id mission = kNone;
    double score = -std::numeric_limits<double>::infinity();  // pay per day, skill-weighted, net of costs
};
// The best mission on the board where the character is.
Offer best_offer(const World& world, Id character);

// Where a hunting party meets before it goes on together, and how long this member waits
// there so that all of them reach the sector at once (PIR-23).
struct Muster {
    double x = 0, y = 0, wait = 0;  // days
};
void take(World& world, Id character, Id mission, Observer* observer, const Muster* muster = nullptr);
// The character landed while on a mission.
void arrived(World& world, Id character, Observer* observer);
void expire(World& world, Id mission, Observer* observer);
// Border scouting (INF-9, sweep round): a sweep of enemy-held sectors in open space; a
// scout on one that sees an army of a faction at war with its issuer's turns straight for
// home. enemy_armies counts such armies in a mission's packet.
bool border_scout(const Mission& m);
void scout_saw(World& world, Id character, const Sighting& s);
std::int64_t enemy_armies(const World& world, const Mission& m);
// An alarm untaken for security.alarm_send_days: the planet sends its strongest sworn
// commander at home on it, paid by its stipend (WLD-9, alarm round). False if none went.
bool send_own(World& world, Id planet, Observer* observer);
// The gate a planet holds lit again (WLD-9): its alarm comes off the board, and a patrol
// out answering it heads home for its fee.
void gate_lit(World& world, Id planet, Observer* observer);
// An open mission lapses now, off the board, its order given back; an order's goods
// don't follow. Its expiry event later finds it closed. A planet turning pirate does it.
void lapse(World& world, Id mission, Observer* observer);

// Supply orders (MSN-15). Daily, per lawful planet that can buy (ECO-8): for each
// life-support good whose stock plus what's on order is below order.trigger_fill of
// reserve, an order for the shortfall to the nearest planet it has heard has a surplus,
// at order.price_share of its price now, fixed, posted as a one-way courier mission there paid order.courier_pay a
// day. Untaken order.courier_wait_days past the trip's own days, the order arrives anyway.
// At the producer the delivery is posted, for merchants to weigh as a trip.
void post_orders(World& world, Id planet, Observer* observer);
// A merchant takes qty of a posted delivery; the rest stays posted. kNone if it's gone.
Id take_supply(World& world, Id character, Id mission, double qty, Observer* observer);
// What it could buy at the order's price; the rest goes back on the issuer's books, and
// nothing at all gives the delivery back.
void supply_bought(World& world, Id character, double qty);
// Delivered: qty units for money. The issuer's opinion and the trade skill grow.
void supply_done(World& world, Id character, double qty, double money, Observer* observer);
// Who issued a mission, for the ledger (MSN-4).
Issuer issuer_of(const World& world, const Mission& m);
// A mission was just taken: its deadline is mission.deadline_mult x its reference days
// (MSN-3), and the issuer's ledger counts it.
void start_clock(World& world, Id mission);
// The taker failed (MSN-3): the deadline passed, it lost the fleet or the cargo, or it
// walked off. A bad deed with the issuer (deed.mission_failed; the pirate relation for a
// pirate run, PIR-10), no pay, reputation unchanged, and the one-job contract ends.
void fail(World& world, Id mission, Observer* observer, bool ship_lost = false, const char* why = "gave up");
// A taken mission's deadline (MissionDeadline).
void deadline(World& world, Id mission, Observer* observer);

}  // namespace lattice::missions
