#pragma once

#include "lattice/world.hpp"

// The pirate faction and pirate planets (PIR-1 to PIR-9, ECO-13, ECO-14, SYS-16).
namespace lattice::pirates {

// Whether the pirate planets near a lawful one are stronger than its own faction's planets there
// (ECO-13, enclave round), within pirate.range_days of open space.
bool pirate_country(const World& world, Id planet);
// A revolt, or a strong lord breaking away (ECO-13, FAC-20): the planet becomes a root with its branch, at war with
// its old root.
void secede(World& world, Id planet, Observer* observer);
// Turns a planet pirate (PIR-3): it leaves its faction (its vassals become roots), its
// whole labour goes to contraband, and its governor is a pirate.
void flip(World& world, Id planet, Observer* observer);
// A captured pirate planet goes back to its old production (PIR-3, MIL-12).
void restore(World& world, Id planet);

// GEN-8, GEN-9: gen.pirate_planets fringe planets start as pirate planets, each with
// pirate.commanders pirate commanders.
void seed(World& world);

// Weekly, per pirate planet (PIR-22): it puts some of its spare money into its commanders'
// ships, and each of them at home stays there, patrols the sectors around, or goes raiding,
// by pirate.home, pirate.patrol and pirate.raid. It raids more when the planet is short of life
// support (PIR-3), toward a lawful planet within pirate.range_days of open space, the richer
// the likelier (PIR-16).
void dispatch(World& world, Id planet, Observer* observer);

// PIR-16: a pirate with no better work is taken back on by its haven if it can pay it (PIR-22),
// or raids on its own from the pirate planet it's at,
// as dispatch picks targets, or heads back to the nearest pirate planet it knows. Returns
// whether it went.
bool freelance(World& world, Id character, Observer* observer);

// The pirate relation (PIR-9): fades weekly by pirel.fade toward pirel.rest.
double relation(const World& world, const Character& c);
void set_relation(World& world, Character& c, double value);
// Pirates, named or not, leave alone whoever is neutral or better with them, or flying a run
// for one of their planets, however long it takes (PIR-10), or trading with them (PIR-21), or has
// paid them lately (PIR-25).
bool spares(const World& world, const Character& c);
// Pirates attack non-pirates they don't spare.
bool attacks(const World& world, const Character& pirate, const Character& other);

// PIR-25: what pirates ask of a ship they've caught, to leave it alone for pirate.tribute_days: in credits as
// far as its money goes, and the rest in cargo, if the cargo's its own. fee 0: they don't ask, or it couldn't pay.
struct Tribute {
    double fee = 0, cash = 0, tons = 0;
};
Tribute tribute(const World& world, const Character& c);
// Whether it would rather pay than take this chance of losing everything. The bolder it is, the less it will pay.
bool would_pay(const World& world, const Character& c, double chance);
// Pays: the pirate that asked, or if nobody in particular did, the nearest haven to where it is.
void pay_tribute(World& world, Id character, Id pirate, Observer* observer);
// The most times pirates would be paid on a trip this long, and how many of its days nothing paid already covers.
double weeks_of_tribute(const World& world, const Character& c, double days);
double uncovered_days(const World& world, const Character& c, double days);

// Broke (PIR-4): a commander whose risk tolerance is at least pirate.turn_min_risk, and
// who knows a pirate planet, heads there with chance pirate.turn_p x risk (1 under
// pirate.turn_all, EXP-9), its running costs suspended. Returns whether it went.
bool try_turn(World& world, Id character, Observer* observer);

// A fall (PIR-17): a character whose worth (credits + fleet) has dropped pirate.fall of
// the way from its peak, bold enough (pirate.turn_min_risk), and who knows a pirate
// planet, heads there with chance pirate.fall_p x risk. Its haven will outfit it with a
// fleet worth pirate.outfit x that peak. Returns whether it went.
bool try_fall(World& world, Id character, Observer* observer);
// Arrived: it renounces its allegiances, leaves its debts behind and is hired by the
// planet at pirate.salary of a lawful stipend.
void renounce(World& world, Id character, Observer* observer);

// PIR-18: a pirate is known by the best fleet it has had. remember_fleet notes the fleet it has
// now if it's worth as much. A beaten one has less, and is given it back a ship at a time: refit
// has its haven, if it's there and can pay, order the cheapest it's missing, and returns that, or
// kNone. settle: a haven lost to the law is replaced by the pirate planet it's at.
void remember_fleet(World& world, Id character);
bool beaten(const World& world, const Character& c);
void settle(World& world, Id character);
Id refit(World& world, Id character, Observer* observer);
// PIR-24: with no fleet and no one to pay for one, it stops being a pirate, and starts over at
// the nearest lawful planet like any ruined character (CHR-16).
void give_up(World& world, Id character, Observer* observer);

// Whether a planet is a pirate planet (MOD-8): seen on landing for every planet in the
// system.
void observe(const World& world, Facts& facts, Id planet);
void observe_system(const World& world, Facts& facts, Id planet);

}  // namespace lattice::pirates
