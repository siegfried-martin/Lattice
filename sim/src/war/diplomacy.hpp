#pragma once

#include <string>

#include "lattice/world.hpp"

// War, peace and ceasefire between factions (DIP-1 to DIP-6, SYS-12). The state is held
// between roots; a record that names a planet which is no longer a root is ignored.
namespace lattice::diplomacy {

DipState state(const World& world, Id root_a, Id root_b);
bool at_war(const World& world, Id root_a, Id root_b);
// Whether the factions of two planets are at war.
bool planets_at_war(const World& world, Id a, Id b);
// At war, or one is a pirate planet and the other isn't (DIP-7: the pirates are hostile to
// everyone outside them).
bool hostile_planets(const World& world, Id a, Id b);
// Roots this root is at war with.
std::vector<Id> enemies(const World& world, Id root);

// Some planet of one within dip.neighbour_days of a planet of the other (DIP-1).
bool neighbours(const World& world, Id root_a, Id root_b);

// A faction's monthly income, and its combat power: sworn commanders plus static defence.
double faction_income(const World& world, Id root);
double faction_power(const World& world, Id root);
// One planet's monthly income (never below 0), and its combat power: its static defence
// and the commanders sworn to its governor.
double planet_income(const World& world, Id planet);
double planet_power(const World& world, Id planet);

// One governor's own war vote against a target root, before its weight in the faction's
// vote (DIP-4): what it wants, read by its budget (MIL-22) and its resentment (FAC-19).
double planet_vote(const World& world, Id planet, Id target_root);

// Whether the player leads this faction (CHR-25). Then it's for them to say whether it goes to war or makes peace: their
// lords vote, wait player.council_days for their word, and hold it against them if they go the other way (FAC-19).
bool leads(const World& world, Id root);
void begin_war(World& world, Id root, Id other, Observer* observer);
void refuse_war(World& world, Id root, Id other, Observer* observer);
// What an enemy would make peace for now (DIP-3).
struct Terms {
    double pays = 0;            // what it would pay a month, or below 0 what it wants paid
    const char* why = nullptr;  // why it won't talk
};
Terms terms(const World& world, Id root, Id enemy);
bool make_peace(World& world, Id root, Id enemy, Observer* observer);
// Whether the player who leads `root` has said to take the peace there is with `enemy` (CHR-25): their orders, and the terms from
// their side. False if no player leads it.
bool would_settle(const World& world, Id root, Id enemy);

// Weekly per root: the war vote against each neighbour at peace, and ceasefires ending
// (SYS-12).
void root_weekly(World& world, Id root, Observer* observer);

// Daily: the peace talks that are due (DIP-3), each war's next one about dip.talk_days on.
void daily(World& world, Observer* observer);
// What a side of a war would pay a month for peace, or below 0 what it wants paid, as a
// share of the payer's monthly income (DIP-3). side is 0 for the relation's a, 1 for its b.
// parts, if given, gets the terms for the log: outmatched, wanted, drift, losses, gains,
// planets taken.
double peace_price(const World& world, const Relation& relation, std::size_t side, std::string* parts = nullptr);

// support is the declarer's war vote (DIP-4); it's taken as at least dip.declare_threshold.
void declare_war(World& world, Id root_a, Id root_b, Observer* observer, double support = 0);
void make_ceasefire(World& world, Id payer, Id payee, double per_month, Observer* observer);

// Monthly, at a root's payment: ceasefire tribute it owes (DIP-2).
void pay_ceasefire(World& world, Id root, Observer* observer);

// A root's planet stopped being the root (captured): its wars and ceasefires pass to the
// faction's new root (MOD-5).
void move_root(World& world, Id old_root, Id new_root);
// Drops every relation naming the planet: a new root starts at peace with everyone
// (MOD-5), and a root that's gone takes its relations with it.
void forget(World& world, Id planet);

// The war ledger (DIP-3): a side of a war lost a planet or combat power.
void record_loss(World& world, Id loser_root, Id winner_root, double planets, double power);

}  // namespace lattice::diplomacy
