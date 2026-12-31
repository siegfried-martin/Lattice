#pragma once

#include "lattice/world.hpp"

// Off-screen combat (SYS-14, MIL-13): fleet power plus randomness, in hourly rounds.
namespace lattice::combat {

// Starts a battle. Side 0 attacks; side 1 may have the planet's static defence. The
// fighters stop where they are until it ends. Returns the battle.
Id start(World& world, std::vector<Id> attackers, std::vector<Id> defenders, Id planet, bool planet_side, Id attacking_army,
         Id defending_army, Observer* observer);
// A battle in open space at a position: travellers stop until it's over (TIM-6).
Id start_in_space(World& world, std::vector<Id> attackers, std::vector<Id> defenders, double x, double y, Observer* observer);

// Rules of engagement (SYS-14, engagement round): what a side does this round, from its
// strength against the enemy's, its boldness, whether it's in its own space, and its
// chance of getting away. See Config::Combat.
enum class Stance { Attack, Retreat, Rout };
Stance stance(const World& world, const std::vector<Id>& own, double own_power, const std::vector<Id>& enemy, double enemy_power,
              Id planet, double x, double y, bool fighting = false);
// Whether an attacker would start a fight with these defenders here: only if it would
// attack them.
bool would_engage(const World& world, const std::vector<Id>& attackers, const std::vector<Id>& defenders, double x, double y);
// The chance these are run down by that enemy: none if they'd stand and fight it.
// The chance it gets clear of pirates nobody knows in a round (PIR-20), by its speed.
double slip_chance(const Config& config, double speed);
double chance_lost(const World& world, const std::vector<Id>& own, const std::vector<Id>& enemy, double x, double y);

// One hourly round: each side picks its stance, then loses combat.lethality x the other's
// fire x noise, as whole ships, weakest first and each commander's flagship last. A side
// attacking fires in full, retreating at combat.retreat_fire, routing not at all; the last
// two then try to get away.
void round(World& world, Id battle, Observer* observer);
// It's over: the winners' prizes and loot, and everyone goes on their way.
void conclude(World& world, Id battle, int winner, Observer* observer);
// It stops with nobody the winner, and nothing changing hands: it goes on some other way (armies::stage).
void break_off(World& world, Id battle);
// This one is out of its battle, and goes on its way; it's for the caller to take it off its side.
void got_away(World& world, Id character);

// Combat power on a side now, static defence included.
double power(const World& world, const Battle& battle, int side);

// Damage to a group of characters: ships removed weakest first, flagships last. Returns
// the combat power destroyed. Characters left with no ships lose their contracts and
// roll for their pods (CHR-15, CHR-16). With `by`, the shares of the side that did it,
// each ship destroyed is a kill for bounties (MIL-18). With `disabled`, each ship is
// disabled instead with combat.disable_p and its hull added there, a prize for the other
// side; a fleet whose last ship is disabled keeps all its cargo aboard (escape round).
double destroy(World& world, std::vector<Id>& characters, double damage, double& carried, Observer* observer,
               const std::vector<Owed>* by = nullptr, std::vector<Id>* disabled = nullptr);

// One ship of a fleet destroyed outside a battle of the simulation's (ARC-13): insured and written
// off as in one, with the cargo the rest can't hold. The last one takes the fleet with it.
void lose_ship(World& world, Id character, std::size_t slot, Observer* observer);

// A hunter against one spawned ship of this power (MSN-6, MIL-13), fought out at once by the
// same rounds: the ship goes down when the damage reaches its power, and the hunter
// retreats as in a battle. carried is damage the hunter has taken short of its next ship.
// Nothing about the target is kept. False if the hunter fled or lost its fleet.
bool fight_spawned(World& world, Id hunter, double power, double& carried, Observer* observer);
// A loaded ship and its escort set on by unnamed pirates of this power (PIR-20), fought out at
// once: they drive the pirates off, get away, or are lost. What cargo the pirates take turns up
// at the nearest pirate planet within pirate.range_days.
void ambush(World& world, Id merchant, double power, Observer* observer);

}  // namespace lattice::combat
