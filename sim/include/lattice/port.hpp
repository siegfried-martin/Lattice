#pragma once

#include <limits>
#include <string>
#include <vector>

#include "lattice/world.hpp"

// What the player can do where they've landed (CHR-17): trade, buy a ship and take work, on the
// terms any character gets. Everything here is the simulation's own business, done by hand. All of
// it is about the player's character, at the planet it's at.
namespace lattice::port {

// ---- The market (TRD-1, SYS-3) ----

// A lawful good here. Prices are for the next unit, tax included; they move as it's traded.
struct Listing {
    Good good = kGoodCount;
    double buy = 0, sell = 0;    // what the player pays, and gets; sell is 0 if nobody here wants it
    double stock = 0;            // for sale
    // Where it would do best by what the player knows, and what the Authority's computer lists here
    // (MSN-7): the most profit a day of travel, or for what's aboard the best price. kNone if nowhere.
    Id best = kNone;
    double best_price = 0, best_days = 0, best_age = 0;  // a unit, the trip, and how old the news is
};
std::vector<Listing> market(const World& world, Id player);
// What a trade of up to qty would come to, and doing it: {quantity, money}. Buying stops where a unit
// would cost more than max_unit.
struct Deal {
    double qty = 0, money = 0;
};
Deal quote_buy(const World& world, Id player, Good good, double qty, double max_unit = std::numeric_limits<double>::max());
Deal buy(World& world, Id player, Good good, double qty, double max_unit = std::numeric_limits<double>::max());
Deal sell(World& world, Id player, double qty);
// Throws out what's in the hold, for nothing, so that it can be used for something else. Returns the tons. Not a job's cargo.
double dump(World& world, Id player);
// Tons of hold, and how much of it is free: migrants take room too (MSN-16).
double hold(const World& world, Id player);
double room(const World& world, Id player);
// Whether the hold is given over to a job, so nothing in it may be bought or sold.
bool sealed(const World& world, Id player);

// ---- The shipyard (MOD-1, MIL-4) ----

struct Offer {
    Id variant = kNone;
    double cost = 0;     // with its insurance (CHR-21), and before the old hull is taken off it
    const char* why = nullptr;  // why the player can't have it for the one they fly; nullptr if they can
    const char* why_add = nullptr;  // and why not to go along with what they have (MIL-32)
};
// What's in stock (WLD-17). `everything` is for testing: every ship there is, whoever builds it.
std::vector<Offer> yard(const World& world, Id player, bool everything = false);
double trade_in_value(const World& world, Id player, std::size_t slot = 0);  // what the yard gives for one of their ships, or the one they came in
bool buy_ship(World& world, Id player, Id variant, bool everything = false);
// The player's own fleet (MIL-32): the first of their ships is the one they fly.
bool add_ship(World& world, Id player, Id variant, bool everything = false);
const char* why_not_sell(const World& world, Id player, std::size_t slot);
double sell_ship(World& world, Id player, std::size_t slot);     // what it fetched
bool fly(World& world, Id player, std::size_t slot);             // from now on, in port: the rest keep their order

// ---- The outfitter (MIL-37) ----

// What's on a ship's mounts is the game's to say: which parts there are, what goes where, and what each costs. The simulation
// keeps what was settled on with the ship, takes the money, and says which parts are in stock.
bool sells_part(const World& world, Id player, ShipCulture whose, std::uint32_t what);
std::string parts_of(const World& world, Id player, std::size_t slot);  // "" for a ship as its yard built it
const char* why_not_refit(const World& world, Id player, std::size_t slot, double cost = 0);
// cost: below 0 when what's taken off is worth more. worth: what it's all worth to a yard against the ship as built.
bool refit(World& world, Id player, std::size_t slot, std::string parts, double cost, double worth);
// MIL-40: how worn the weapons are of the ship the player flies, as the game last wrote it ("" as new), and the game writing it. The
// text is the game's: the simulation keeps it with the ship, through a save, a change of parts and a change of which ship is flown.
std::string wear(const World& world, Id player);
void set_wear(World& world, Id player, std::string text);
// The port sees to those weapons for this fee, which the game reckons from how worn they are. The port's people do the work, as they
// did a ship's maintenance (SYS-21). False, and nothing's paid, out of port, under siege, without the money, or for a fee that isn't one.
bool service_weapons(World& world, Id player, double fee);

// ---- Work (MSN-1) ----

// A job on the board, or the one the player is on.
struct Job {
    Id id = kNone;          // the mission; kNone for one of the Authority's loads (MSN-7), known by where it goes
    MissionKind kind = MissionKind::Courier;
    Id at = kNone, to = kNone;           // where it's posted and paid, and the planet it's about
    Id sector = kNone, sector2 = kNone;  // where the work is, if it's out in space
    Good good = kGoodCount;
    double qty = 0, unit = 0;   // cargo and its price a unit, or thousands of people
    double pay = 0, days = 0;   // days: what it should take
    double mine = 0, allowed = 0;  // what it would take the player's ship, with no stops, and the time they'd have
    bool rush = false;          // it has waited so long that there's little time left for it, for the player's ship too (MSN-3)
    bool local = false;         // the Lattice is no quicker, or no use at all (TRD-18)
    bool drive = false;         // it can't be done in time without a Lattice Drive, at the player's speed (TRD-18)
    double need = 0, done = 0;  // kills, days on station or sectors swept
    double power = 0;           // each target's
    bool named = false, authority = false;
    bool relief_load = false;  // a small load, wanted soon, for a planet that's short of it (MSN-7)
    bool bulk = false;   // a big load, paid by the ton and the day at least
    bool alone = false;  // paid where it ends, with no way back
    // A real pirate's fleet to hunt down (PIR-23), where it was last heard of and when, and the planet if it was in
    // port. done is then the share of what it's worth that the player has destroyed, and need 1.
    Id quarry = kNone;
    double seen_x = 0, seen_y = 0;
    Time seen = kNever;
    Id seen_at = kNone;
    bool over = false;          // nothing left to hunt, or the convoy is in
    bool found = false;         // a scout has seen an enemy army (INF-9)
    double danger = 0;          // an escort's (TRD-8): the worst risk on the way. Other work's, if it's dangerous (MSN-19), or 0
    Time deadline = kNever;
    bool outbound = false;      // still to reach `to`, or to do the work
    // Signing on with an armada (MIL-28) or as a planet's guard (MSN-17). `at` is where they gather, `to` the planet
    // it's about, `pay` a day's wages, `days` one, and `allowed` how long until they set out.
    Id army = kNone;
    bool guard = false, relief = false;  // relief: going to break a blockade
    ArmyAction action = ArmyAction::Muster;
    Id army_at = kNone, gate = kNone;    // the planet it's at, if it is, and the gate it's to take first or alone
    double army_x = 0, army_y = 0;       // where it is
    double leaves = 0;                   // days until it sets out, or until the guard is over
    double strength = 0, hoped = 0;      // so far, and what it wants
    bool joined = false, beside = false; // the player has been with it, and is now
    double served = 0, earned = 0;       // days paid for, and the pay so far
    const char* why = nullptr;  // why the player can't take it; nullptr if they can
};
// What the player could work at from here, best paid by the day first and what they can't take last.
// Jobs that need the game to do what it can't yet (spy) aren't listed. Every pirate fleet the faction here wants
// hunted down is (PIR-23), whoever else is after it, and so are traders nobody knows (TRD-15) who want an
// escort through risky space, and the Authority's messages (MSN-18): those have no id, and are known by where they're
// bound. A ship without a Lattice Drive sees no job that the Lattice is much the quicker way to do.
std::vector<Job> board(const World& world, Id player);
bool accept(World& world, Id player, Id mission, Observer* observer = nullptr);
bool accept_load(World& world, Id player, Id to, Good good, Observer* observer = nullptr);
bool accept_convoy(World& world, Id player, Id to);
bool accept_dispatch(World& world, Id player, Id to);
bool enlist(World& world, Id player, Id army);
// The one they're on: id is kNone if there's none.
Job job(const World& world, Id player);
// Where it takes them next: a planet, or kNone if it's out in `job().sector`.
Id next_stop(const World& world, Id player);
// Walks off it (MSN-3). A load handed back where it came from costs nothing.
void abandon(World& world, Id player, Observer* observer = nullptr);

// Whether they'd go with a good word if they gave it up here and now: an army they're with that's only holding a planet.
bool may_leave(const World& world, Id player);
// How a job the player is no longer on ended, with what it paid if that's told by the day.
struct Ended {
    bool done = false, failed = false;  // or neither: it was called off
    double earned = 0, served = 0;
};
Ended ended(const World& world, Id mission);
// Landed with those they signed on with, the player lets a day go by. Returns the days that did, which is less if
// something changed: they've set out, or it's over. 0 if they aren't with anyone here.
double stand_by(World& world, Id player, Observer* observer = nullptr);

// ---- Service (CHR-22) ----

// The governor the player is sworn to, or here the one who might take them on. Money is as they'd get it.
struct Service {
    Id lord = kNone, planet = kNone;  // kNone if there's nobody
    double pay = 0;      // a month
    double bonus = 0;    // paid on signing; once sworn, what they'd give back for leaving now
    double months = 0;   // how long the bonus binds them, or still does
    std::int32_t missed = 0;    // months running they haven't been paid in full
    const char* why = nullptr;  // why this one won't have them; nullptr if they would, or do
};
Service service(const World& world, Id player);  // lord is kNone if they're sworn to nobody
Service terms(const World& world, Id player);    // here
bool swear(World& world, Id player, Observer* observer = nullptr);
bool resign(World& world, Id player, Observer* observer = nullptr);
// What their lord asks of them just now: `job.army` for an army to join, or `planet` for one to go and fight for.
struct Orders {
    bool any = false, taken = false;
    Id planet = kNone;
    double left = 0;     // days to answer, or to be there
    double strength = 0; // of those laying siege to it, as it is
    Job job;
    const char* why = nullptr;  // why they can't take it up; nullptr if they can
};
Orders orders(const World& world, Id player);
bool take_orders(World& world, Id player, Observer* observer = nullptr);
void refuse_orders(World& world, Id player, Observer* observer = nullptr);

// ---- A planet of their own (CHR-24) ----

// The planet the player governs, as it stands. They see it as it is wherever they are, but can only change it there.
struct Seat {
    Id planet = kNone;  // kNone: they govern none
    bool here = false;
    Id liege = kNone, root = kNone, steward = kNone;
    std::vector<Id> enemies;         // of its faction
    std::int32_t vassals = 0;
    double people = 0;               // thousands
    // Money, by the month.
    double treasury = 0, reserve = 0;  // reserve: what its budget likes to keep
    double income = 0;                 // what its taxes and its vassals bring
    double dues = 0;                   // to its liege and its faction
    double wages = 0, policing = 0, building = 0, offices = 0;  // its commanders; and offices: the steward's and the player's shares
    double share = 0;                  // the player's, as they get it
    double levy = 0, tax = 0, tribute_rate = 0, faction_rate = 0;
    // Its people.
    double order = 0, heading = 0;     // now, and where it's going
    double danger = 0;                 // of a revolt, in the next month
    double hunger = 0;                 // the share of its life support it's short of
    // Its defence, in combat power.
    double guns = 0, fleets = 0, fear = 0;  // its own, its commanders' at home, and the strongest armada its enemies could send
    bool besieged = false;             // as far as the player can have heard
    double besiegers = 0;
    bool by_hand = false;              // the steward leaves the commanders to the player
    // What it's building.
    Project project = Project::None, shelved = Project::None;
    Good good = kGoodCount;            // that it's learning to make
    double work = 0, needed = 0, speed = 1;  // days' work, and how many are done in a day
    std::vector<Project> plan;         // and after that
};
Seat seat(const World& world, Id player);
// What it could build next: another level of each, and why not.
struct Build {
    Project kind = Project::None;
    std::int32_t level = 0;   // it has
    double needed = 0;        // days' work
    bool repair = false;
    Good good = kGoodCount;
    const char* why = nullptr;
};
std::vector<Build> builds(const World& world, Id player);
// Its commanders, and those who'd serve it if asked.
struct Hand {
    Id who = kNone;
    double power = 0, pay = 0, bonus = 0;
    bool home = false, lent = false;
    std::int32_t missed = 0;    // months running it hasn't been paid in full
    const char* why = nullptr;  // why it can't be hired, or let go
};
std::vector<Hand> commanders(const World& world, Id player);
std::vector<Hand> recruits(const World& world, Id player);
// All of these only at the planet itself: false if they aren't there, or it can't be done.
bool set_taxes(World& world, Id player, double levy, double tax);
bool leave_hiring(World& world, Id player, bool to_steward);
bool hire(World& world, Id player, Id who, Observer* observer = nullptr);
bool dismiss(World& world, Id player, Id who, Observer* observer = nullptr);
bool plan(World& world, Id player, Project project, Observer* observer = nullptr);  // last in line, or at once if nothing's being built
bool unplan(World& world, Id player, std::size_t place);
bool put_aside(World& world, Id player, Observer* observer = nullptr);  // what's being built, for the next in line
bool step_down(World& world, Id player, Observer* observer = nullptr);

// Whether they've let it be known that they'd take a planet: then their lord may give them one that's going, and so may
// whoever takes one with their help.
bool sought(const World& world, Id player);
void seek(World& world, Id player, bool yes);
// How they'd be placed for one among those who serve the same lord: 1 is first. 0 if they serve nobody.
struct Standing {
    std::int32_t place = 0, of = 0;
    const char* why = nullptr;  // why their lord will give them none, if so: the Authority's planets aren't the player's to govern (FAC-13)
};
Standing standing(const World& world, Id player);
// The planet they last lost: kNone if they never have.
Fall fallen(const World& world, Id player);

// ---- Among the lords, and a faction of their own (CHR-24, CHR-25) ----

// Another faction, as the player's stands with it.
struct Rival {
    Id root = kNone;
    double strength = 0;         // theirs over the player's faction's
    bool war = false, truce = false;
    double support = 0;          // how the last vote on a war with it went: above 1 it's for war
    bool voted = false;          // whether there's been one since the player had a planet in it
    std::int32_t stand = 0;      // how the player votes: 1 for war, -1 against, 0 as the rest do
    double waits = -1;           // days their lords will wait for their leader's word on it; below 0, they aren't waiting
    double left = 0;             // days the truce has to run
    double tribute = 0;          // what it pays under the truce by the month, or below 0 what it's paid
    double pays = 0;             // what it would pay for peace now, or below 0 what it wants
    const char* why_war = nullptr;    // why their leader can't declare war on it
    const char* why_peace = nullptr;  // nor make peace
};
// A fleet the player has sent (MIL-28).
struct Fleet {
    Id army = kNone, leader = kNone, target = kNone;
    ArmyAction action = ArmyAction::Muster;
    double power = 0, hoped = 0, bill = 0;  // bill: a day, before the faction's part
    double left = 0;                        // days until it sets out
};
struct Realm {
    Id planet = kNone, root = kNone;
    bool here = false, leads = false;
    std::vector<Id> vassals;       // sworn to the player
    std::int32_t planets = 0;      // in their faction
    double purse = 0, fill = 0;    // its treasury, and that over what's enough for it (FAC-23)
    std::vector<Rival> rivals;
    std::vector<Id> lords;         // whom they could want conquests to go to, other than themselves
    Id backs = kNone;              // and whom they do: kNone for themselves, or as leader for whoever their lords choose
    PeaceOrders peace = PeaceOrders::IfPaid;
    std::vector<Fleet> fleets;
    const char* why_leave = nullptr;  // why they can't leave their lord
};
Realm realm(const World& world, Id player);
// Only at their own planet, all of these.
bool vote(World& world, Id player, Id root, std::int32_t stand);
bool back(World& world, Id player, Id lord);
bool peace_orders(World& world, Id player, PeaceOrders orders);
bool declare_war(World& world, Id player, Id root, Observer* observer = nullptr);
bool refuse_war(World& world, Id player, Id root, Observer* observer = nullptr);
bool make_peace(World& world, Id player, Id root, Observer* observer = nullptr);
bool break_away(World& world, Id player, Observer* observer = nullptr);  // from their lord, with everyone sworn to them: it's war (FAC-20)
// Where they could send a fleet, and what it would take (MIL-28).
struct Target {
    Id planet = kNone;
    double defence = 0, income = 0, power = 0, bill = 0, cost = 0, days = 0, chance = 0;
    const char* why = nullptr;
};
std::vector<Target> targets(const World& world, Id player);
bool send_fleet(World& world, Id player, Id target, Observer* observer = nullptr);
bool recall(World& world, Id player, Id army, Observer* observer = nullptr);
// At somebody else's planet: what its governor would say to serving the player, or to having them as a vassal.
struct Audience {
    Id governor = kNone;
    double opinion = 0;               // theirs of the player
    const char* why_serve = nullptr;  // why they wouldn't serve the player,
    Id rather = kNone;                // and which faction they'd sooner join
    const char* why_have = nullptr;   // why they wouldn't have the player
    double gift = 0;                  // what a gift worth giving them comes to
    const char* why_gift = nullptr;
};
Audience audience(const World& world, Id player);
bool invite(World& world, Id player, Observer* observer = nullptr);
bool swear_fealty(World& world, Id player, Observer* observer = nullptr);
bool give(World& world, Id player, Observer* observer = nullptr);

// ---- Tournaments (CHR-23) ----

// The one held here, fought out by the game. The people who come to watch pay the prize.
struct Tournament {
    double prize = 0;           // to whoever comes through every round
    double days = 0;            // until the next, if there isn't one now
    std::int32_t place = 0;     // which ship of their team the player is given, counted from the worst
    const char* why = nullptr;  // why there's none; nullptr if there is
};
Tournament tournament(const World& world, Id player);
bool enter_tournament(World& world, Id player);    // the planet won't hold another for a while, however this one goes
double win_tournament(World& world, Id player);    // the one they entered here: returns the prize
// The player destroyed a ship of this class: one that's nobody's in the simulation, or in a tournament. The others are counted as they're lost.
void felled(World& world, Id player, ShipClass cls);

// ---- What the game reports (ARC-13) ----

// The player landed with a job: whatever that settles. `mission` is what was settled, or kNone.
struct Settled {
    Id mission = kNone;
    MissionKind kind = MissionKind::Courier;
    bool done = false;   // or it failed
    double pay = 0;
    bool owed = false;   // paid by the faction with its next bounties (MIL-18)
    double scrap = 0;    // and what the scrap they had aboard fetched (MIL-31)
};
Settled landed(World& world, Id player, Observer* observer = nullptr);
// The player spent these days in open space at (x, y): time on station counts, and makes the
// sector safer as anyone's patrol does (TRD-16).
void flew(World& world, Id player, double x, double y, double days, Observer* observer = nullptr);
// The player destroyed a pirate's ship of this price: they have the parts that can be got off the wreck (MIL-31), until
// they land where somebody buys parts, or lose their ship. Returns about what they're worth.
double scrap(World& world, Id player, double price);
// They picked up scrap worth about this, off a rock they shot to dust. Returns what all they have aboard is worth.
double salvage(World& world, Id player, double worth);
double sell_scrap(World& world, Id player);
// The player destroyed one of the pirates a bounty was posted for (MSN-10).
void bounty_kill(World& world, Id player);
// The traders the player is escorting have set down where they were bound, this share of their ships left: the
// player is paid that share once they land there too. Or none did, or the player left them to it.
void convoy_arrived(World& world, Id player, double share);
void convoy_lost(World& world, Id player, Observer* observer = nullptr);
// The ship the player flies was destroyed (CHR-15, CHR-16): the insurance pays, and they're in a pod until it lands.
// If it was all they had, the cargo and the job are lost with it; if not, the rest of the fleet goes on, with what of
// the cargo it can hold (MIL-14). Returns the payout.
double ship_destroyed(World& world, Id player, Observer* observer = nullptr);
// And what they're given to start again with, insured or not (CHR-16, player.relief). Returns it.
double relief(World& world, Id player);
// Another of their ships was (MIL-32). Returns the payout.
double wing_lost(World& world, Id player, std::size_t slot, Observer* observer = nullptr);
// The pod has come down at this planet: they take over the next of their ships, or there's the hull anyone starts over in.
void pod_landed(World& world, Id player, Id planet);

// ---- What's about (TRD-15) ----

// What decides which ships turn up near a point that aren't anyone in particular.
struct Area {
    Id sector = kNone;
    double risk = 0;         // TRD-16
    double people = 0;       // thousands, in the sector and those next to it, by nearness
    Id holder = kNone;       // the faction with the most people here: a root, kPirates or kNone
    double order = 0;        // of the holder's planets here (PRD-22)
    double power = 0;        // how strong unnamed pirates are here (PIR-20)
    double bar = 0;          // how strong any have to be to take on the player (SYS-14)
    bool spared = false;     // pirates leave the player alone (PIR-9)
    double paid = 0;         // days for which they've been paid to (PIR-25)
};
Area area(const World& world, Id player, double x, double y);

}  // namespace lattice::port
