#pragma once

#include <vector>

#include "lattice/port.hpp"
#include "lattice/world.hpp"

// The part of the world the player can see, acted out by the rendered game (ARC-13), and the
// player's own character (CHR-17). The simulation decides who goes where; the game reads it from
// here, flies the ships, and writes back what happens to them.
namespace lattice::stage {

// ---- The player (CHR-17) ----

// The player's character, new at a planet: neutral, with char.start_wealth and a tier-1 freighter.
// It decides nothing for itself, but pays its way like anyone (SYS-21).
Id join(World& world, Id planet);
// Gives the player's character this ship in place of its own: a testing shortcut, at no cost.
void fit(World& world, ShipClass cls, int tier, bool drive);
// Where the player is: in open space (or on the Lattice) at (x, y), in sector widths.
void place(World& world, double x, double y, bool lattice);
// Landed: it sees the market, and is no longer hostile to a faction it has crossed if this one
// has no quarrel with it. A job that ends here is settled.
port::Settled dock(World& world, Id planet);
// Lattice fuel for this much of the Lattice, in sector widths: what a planet asks, and buying it
// (ECO-11). Returns the money paid; nobody owes, so it may be less than asked (ECO-19).
double fuel_quote(const World& world, Id planet, double length);
double refuel(World& world, Id planet, double length);

// ---- Who's about ----

struct Ship {
    Id owner = kNone;  // the character it belongs to
    std::int32_t slot = 0;  // its place in that character's fleet; 0 is the flagship
    Id variant = kNone;
};
// The two ends of a leg, as places if they are places.
struct Place {
    double x = 0, y = 0;
    Id planet = kNone, node = kNone;
};
// A fleet under way: a character with its escort, or an army.
struct Traveller {
    Id leader = kNone;
    Id army = kNone;
    std::vector<Ship> ships{};
    double speed = 0;  // open space, sector widths per day: its slowest ship's
    Id faction = kNone;
    LegKind kind = LegKind::Space;
    std::uint32_t seq = 0;   // changes when its route does
    std::int32_t leg = 0;
    Place from{}, to{};
    double x = 0, y = 0;     // where it is now
    Time depart = 0, arrive = 0, wait = 0;
    Time held = kNever;      // when it was stopped, if it has been
    Id battle = kNone;       // the simulation's battle it's in, on this side of it (0 attacks), or
    int side = 0;
    bool staged = false;     // it's flown by the game (take)
    // On a gate's boost lane (WLD-9): the lane's planet, whether it's outbound to the gate, and the
    // stretch of it this leg covers, 0 to 1.
    Id gate = kNone, lane_planet = kNone;
    bool outbound = false, dark = false;
    double lane_from = 0, lane_to = 1;
    std::vector<Id> nodes{};  // on the Lattice, the nodes it passes, first to last
    Id bound = kNone;        // the planet it's making for, if any
    // An army's: what it's doing, and the planet it's against or for. One that isn't on its way anywhere (gathering,
    // laying siege, holding a planet or a gate) stands at `from`, which is also `to`.
    ArmyAction action = ArmyAction::Move;
    Id target = kNone;
    bool guard = false;
};
// Everyone in open space or on a lane within `range` sector widths of (x, y), or everyone on the
// Lattice, in order of their IDs. The player isn't among them.
std::vector<Traveller> travellers(const World& world, double x, double y, double range, bool lattice);
// Everyone with a ship in port at a planet, each with its escort, in order of their IDs: not the player, nor the members of
// an army, which gathers out in space. They're at `from`.
std::vector<Traveller> in_port(const World& world, Id planet);
// The first leg of the way an army that's gathering would take to its target, if it set out now. Its leader is kNone if
// it isn't gathering, or there's no way.
Traveller setting_out(const World& world, Id army);

// ---- Acting it out ----

// The leg this traveller is on takes this much longer to finish: the way is longer on screen, or
// the traffic slower.
void retime(World& world, Id leader, Id army, Time left);

// Whether this character would set on the player where they are, by the rules it follows with
// anyone (SYS-14, PIR-9, DIP-5): it's raiding or patrolling, hostile, and strong enough.
bool would_attack(const World& world, Id character);
// Which of an army's members it would send after the player, if it's hostile to them: the smallest fleet that's
// enough alone, or else the strongest until they are (SYS-14). The rest hold their course. Empty if nobody,
// or some are after them already.
std::vector<Id> army_sends(const World& world, Id army);
// Takes a character in open space, and its escort, out of the simulation's hands: it stops where
// it is until released. False if it can't be: it's on a lane, or in a battle. A member of an army can be taken
// too, and the army goes on without it meanwhile.
bool take(World& world, Id character);
// What it does in the fight, against the player: 0 attack, 1 retreat, 2 rout (SYS-14).
int stance(const World& world, Id character);
// One of its ships was destroyed on screen: gone, with the cargo the rest can't hold. A fleet that
// loses its last ship is lost: its pilot takes to a pod (CHR-15). If the player did it, the bounty is
// owed by their faction, or if they have none and it was a pirate, by whoever holds the sector (MIL-18).
// Returns what's owed to the player for it.
double ship_lost(World& world, Id character, std::size_t slot, bool by_player = false, Observer* observer = nullptr);
// The fight is over, and it's at (x, y): it picks up where it left off. One driven off gives up
// its ambush and makes for home (WLD-9).
void release(World& world, Id character, double x, double y, bool driven_off);
// ---- Its battles (SYS-14) ----

// Someone in a battle the game has taken, and where they are, in sector widths.
struct Fighter {
    Id character = kNone;
    double x = 0, y = 0;
};
// Starts one between two characters under way in open space, and their escorts, at (x, y): for tests. Returns
// it, or kNone if they aren't free to.
Id start_battle(World& world, Id attacker, Id defender, double x, double y);
// Takes one of the simulation's battles in open space: its rounds stop, and what happens in it is what
// happens on screen, until it's released. False if it can't be: it's over, taken already, or at a planet,
// whose defences are in it.
bool take_battle(World& world, Id battle);
// What a side does now, as it would in a round: 0 attack, 1 retreat, 2 rout. The player's ship counts for
// the side they've joined (0 or 1, or -1 for neither).
int battle_stance(const World& world, Id battle, int side, int player_side);
// One of its ships was destroyed by a ship of `killer`'s (the player's character included; kNone if it was
// nobody's doing). A kill is owed for as in any battle (MIL-18); the player's, by the faction they fought for.
// Returns what's owed to the player for it.
double battle_ship_lost(World& world, Id battle, Id character, std::size_t slot, Id killer, int player_side, Observer* observer = nullptr);
// These got away from it, a merchant and its escort together: they go on their way from where they are.
void battle_away(World& world, Id battle, const std::vector<Fighter>& who);
// Hands it back, with everyone where they are. If one side has nobody left it's over, and the other has won;
// otherwise its rounds go on. The winners think better of a player who fought for them (REL-3), pirates
// too (PIR-9). Returns the winning side, or -1.
int release_battle(World& world, Id battle, const std::vector<Fighter>& where, int player_side, Observer* observer = nullptr);

// The player fired on someone who had no quarrel with them. Its faction is hostile to them until
// they next land where it isn't in charge, as it is to a caught spy (SYS-17); pirates forget any
// favour (PIR-9).
void provoked(World& world, Id character);
// The same with a faction (its root, or kPirates), over one of its ships that's nobody in particular
// (TRD-15).
void crossed(World& world, Id faction);

// What others make of the player (REL-2): everyone alive with a post who has an opinion of them worth telling (`least`
// or more either way), the strongest first.
struct Regard {
    Id who = kNone;
    double opinion = 0;
};
std::vector<Regard> regard(const World& world, double least = 1);
double pirates_opinion(const World& world);  // and the pirates (PIR-9)

// What factions owe the player for ships destroyed, paid on their next payday (MIL-18).
double owed(const World& world);
// The player drove unnamed pirates (TRD-15) off a trader of this planet's: its governor thinks better of
// them (REL-3), and the sector is a little safer (TRD-16).
void helped(World& world, Id planet);

// The faction a character belongs to, or kNone, or kPirates.
Id faction(const World& world, Id character);
// Combat power of a character and its escort together.
double group_power(const World& world, Id character);

}  // namespace lattice::stage
