#pragma once

#include "lattice/world.hpp"

// The pirate faction and pirate planets (PIR-1 to PIR-9, ECO-13, ECO-14, SYS-16).
namespace lattice::pirates {

// Weekly, per lawful planet with no vassals (ECO-13): its governor turns pirate with a
// chance that grows with how much better piracy would pay and with its boldness, and
// shrinks with what it thinks of its liege.
void check_flip(World& world, Id planet, Observer* observer);
double flip_chance(const World& world, Id planet);
// The two incomes it compares, a month.
double pirate_income(const World& world, Id planet);
double lawful_income(const World& world, Id planet);
// A strong lord breaking away (FAC-20): the planet becomes a root with its branch, at war with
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
// for one of their planets, however long it takes (PIR-10), or trading with them (PIR-21).
bool spares(const World& world, const Character& c);
// Pirates attack non-pirates they don't spare.
bool attacks(const World& world, const Character& pirate, const Character& other);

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
