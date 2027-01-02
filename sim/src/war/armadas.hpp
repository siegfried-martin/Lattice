#pragma once

#include <vector>

#include "lattice/world.hpp"

// Armadas (MIL-28): anyone with an armed fleet hires others by the day, out of its own
// money and its faction's treasury, to take a planet or a gate. Its records are armies (SYS-13), which move, besiege
// and capture as relief does; here is who raises one, against what, and who joins.
namespace lattice::armadas {

// A way to take a target: a planet straight away, a planet after its gate, or a gate alone.
struct Approach {
    Id target = kNone;  // the planet attacked, or a gate's holder
    Id node = kNone;    // the gate to take first, or alone
    Id next = kNone;    // the planet to storm after that gate
    double gain = 0;    // what taking it is worth to the leader
    double chance = 0;  // believed, with whatever relief would come in time
    double days = 0;    // from now until it's taken (and a gate alone held)
    double stay = 0;    // and staying on to cover it (MIL-12), by the chance it gets to
    double cost = 0;    // the wages until then that fall to the leader, after the faction's share
    double value = 0;   // chance x gain - its wages - what a defeat would cost the leader's fleet
};

// The best approach for a leader whose armada musters at (or is at) `home`, with this much
// power, paying `wage` credits a day, after `wait` more days of muster; its target none if
// nothing is worth it, within what the leader can pay.
Approach best(const World& world, Id leader, Id home, double power, double wage, double wait);

// What a planet's lord could win in a war with each of these factions, by the same reckoning as
// raising an armada (DIP-4): the monthly income, and the plunder spread over
// value.invade_months, of the planets it could take with who'd come and what it has saved.
std::vector<double> winnable(const World& world, Id planet, const std::vector<Id>& foes);

// The days a siege of a planet by this power would take, and one of a gate (MIL-10, MIL-17).
double siege_days(const World& world, Id planet, double power);
double gate_days(const World& world, Id node, double power);

// A character with an armed fleet and nothing on looks for war work: the best armada it has
// heard of, if that beats staying (`alternative`, credits a day), else one of its own.
// True if it joined or raised one.
bool campaign(World& world, Id character, double alternative, Observer* observer);

// Raises one: its leader is a member, word goes out to the faction's planets, and it
// musters for army.muster_days, or sets out at once with `power` no more than the leader's.
// `sponsor` is who pays for it and gets what it takes, if that isn't its leader (CHR-25).
Id raise(World& world, Id leader, Id home, const Approach& approach, double wage, double power, Observer* observer, Id sponsor = kNone);

// ---- One the player sends (CHR-25) ----

// The commander of a lord's who'd lead a fleet from their planet: the strongest at home with nothing on.
Id captain(const World& world, Id lord);
// Every enemy planet, and pirate one they know of, within reach of the lord's own, and what it would take to send a fleet at it.
struct Errand {
    Id target = kNone;
    double defence = 0, income = 0;  // its strength, and what it brings in a month
    double power = 0;     // of those who'd come, the lord too if they've nothing else on: as many as are worth paying, or all of them if they aren't enough
    double wage = 0;      // as a multiple of their stipend,
    double bill = 0;      // and all of it a day
    double cost = 0;      // the lord's own part of it until it's taken, after the faction's
    double days = 0;      // that takes
    double chance = 0;
    Approach go;
    const char* why = nullptr;  // why it can't be done
};
std::vector<Errand> errands(const World& world, Id lord);
// Sends one, the player with it if they can: it gathers as any armada does, and goes for that planet or for nothing. The lord pays, and the planet is theirs if
// their faction agrees (FAC-18). Returns the army, or kNone.
Id send(World& world, Id lord, Id target, Observer* observer);

// What the chance of being given a planet is worth to someone who helps take it with this share of the strength (FAC-9, FAC-18):
// another planet below them to a lord, a seat of their own to anyone else.
double claim(const World& world, Id character, Id planet, double share);

// A besieged planet hires help (MIL-26): word goes out to its faction, and those who take
// its treasury's wage go straight there and hold it with whoever's there (MIL-10). For a gate,
// they gather at the nearest of its planets for armada.rally_days first.
void rally(World& world, Id siege, Observer* observer);
// A planet near revolt posts a mission to its faction, or to anyone in none, to hold it for some days
// (MSN-17): at the least wage that should bring enough of those in reach, paid by its treasury or, if it
// can't, by its liege's, and worth no more than the planet it might lose. One stands at a time.
void post_guard(World& world, Id planet, Observer* observer);
// A character takes the wage and sets off for the muster.
void enlist(World& world, Id army, Id character, Observer* observer);
// Word of an armada reaches a planet (INF-16): those there who could join think about it.
void heard(World& world, Id army, Id planet);
// The muster is over: the leader looks again at what it can take with who came, and sets
// out for it, or lets them go.
void launch(World& world, Id army, Observer* observer);
// It has taken a planet, and stays on for one to four weeks while the defences are rebuilt
// (MIL-12): longer for a richer one, give or take, and no longer than its leader can pay.
// False if it can't stay a day.
bool stay(World& world, Id army, Observer* observer);
// Its people are bound to their leader for as long as it pays them (MIL-28), so when it has
// done its time at what it took, it goes on to the next target from where it stands. False if
// nothing is worth the wages, or it can't pay.
bool carry_on(World& world, Id army, Observer* observer);
// Its leader hears of a siege of one of its faction's planets, and weighs going to break it
// against going on with what it's doing (MIL-28, hold round): the bounties on the besiegers and
// the bonus for a planet saved, against its target. True if it turned back. It has to be
// standing somewhere, a planet or a gate; heed() asks every armada that is, once a day.
bool turn_back(World& world, Id army, Observer* observer);
void heed(World& world, Observer* observer);
// Every day, each leader pays its members out of its own money, and against an enemy its
// faction's treasury pays armada.faction_share of it (FAC-23); one who can't, breaks up.
void pay_day(World& world, Observer* observer);
// The strongest armada a planet's enemies could send at it, as it reckons: one enemy's armed
// people within armada.reach_days, as many as a leader would count on, or an army it has
// seen coming if that's more.
double feared(const World& world, Id planet);
// What an armada costs its leader a day.
double daily_wage(const World& world, const Army& army);
// ---- The player, signed on with one (CHR-17, MIL-28, MSN-17) ----
//
// They're no member of the army: they fly their own ship, and what happens to it happens on screen. But they're
// on its pay for every day they're with it, count toward the guard a planet asked for, and share in what a siege
// they were at brings in.

// An armada that's mustering, or a planet's call for guards, that this character could sign on with where they are.
struct Opening {
    Id army = kNone;
    double left = 0;            // days until it sets out, or for guards until it's over
    double trip = 0;            // days to get there
    const char* why = nullptr;  // why it won't have them; nullptr if it will
};
// Those that word has reached this character's planet of, and that still want people. Calls to hold a
// besieged planet aren't listed yet (MSN-17).
std::vector<Opening> openings(const World& world, Id character);
// The same for one faction's, by what they've heard at a planet they aren't at (CHR-22).
std::vector<Opening> openings(const World& world, Id character, Id from, Id root);
// The army a player has signed on with, or kNone. `who` is the player's character here and below (NET-6).
Id serving(const World& world, Id who);
// Their combat power, if they've signed on with this one: `hired` only while they're there with it.
double signed_on(const World& world, Id who, const Army& army);
double hired(const World& world, Id who, const Army& army);
// And of every player who has.
double signed_on(const World& world, const Army& army);
double hired(const World& world, const Army& army);
// Who a player fights for: their own faction, or if they have none, the one that hired them.
Id fights_for(const World& world, Id who);
void sign_on(World& world, Id who, Id army);
// The player is at (x, y), or on the Lattice: if that's where their army is, or where it's going, they're with it.
void reported(World& world, Id who, double x, double y, bool lattice, Observer* observer);
// Whether a player is still with those they signed on with, or it's over: every day, and whenever the game reports.
void muster_roll(World& world, Id who, Observer* observer);
// They leave it. Nobody minds if it's only holding a planet, and they say so there.
void take_leave(World& world, Id who, Observer* observer);

// Whether a commander is away with an armada, on its leader's pay rather than its planet's.
bool away(const World& world, Id character);

}  // namespace lattice::armadas
