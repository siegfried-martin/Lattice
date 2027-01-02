#pragma once

#include <array>
#include <vector>

#include "lattice/port.hpp"
#include "lattice/world.hpp"

// The part of the world the player can see, acted out by the rendered game (ARC-13), and the
// player's own character (CHR-17). The simulation decides who goes where; the game reads it from
// here, flies the ships, and writes back what happens to them.
namespace lattice::stage {

// ---- The players (CHR-17, NET-6) ----
//
// The world keeps a list of players (world.hpp). Wherever a function here or in port.hpp takes a `player`, it's the character of the
// one it's for, and it does nothing, or answers as for nobody, if that isn't a player.

// One more player, and their character, new at a planet: neutral, with player.start_wealth and a shuttle (CHR-6).
// It decides nothing for itself, but pays its way like anyone (SYS-21).
Id join(World& world, Id planet);
// The same player with a new character, in place of the one they had: what they've done is still theirs, and what they'd changed on
// their ships isn't. kNone if that's no player.
Id start_over(World& world, Id player, Id planet);
// Gives the player's character this ship in place of the one they fly: a testing shortcut, at no cost.
void fit(World& world, Id player, ShipClass cls);
// And money from nowhere: another.
void grant(World& world, Id player, double money);
// And the planet they've landed on to govern (CHR-24): a third.
bool appoint(World& world, Id player, Observer* observer = nullptr);
// Where the player is: in open space (or on the Lattice) at (x, y), in sector widths.
void place(World& world, Id player, double x, double y, bool lattice);
// Landed: it sees the market, and is no longer hostile to a faction it has crossed if this one
// has no quarrel with it. A job that ends here is settled.
port::Settled dock(World& world, Id player, Id planet);
// Lattice fuel for this much of the Lattice, in sector widths: what a planet asks, and buying it
// (ECO-11). Returns the money paid; nobody owes, so it may be less than asked (ECO-19).
double fuel_quote(const World& world, Id planet, double length);
double refuel(World& world, Id player, Id planet, double length);

// ---- Whose space (WLD-27) ----

// Whose a sector is, under the culture layout: 0 the Authority's core, 1 and up a culture's (ShipCulture), -1 a gap between them, and -1
// everywhere in a world without the layout.
int sector_culture(const World& world, Id sector);
// Whose ships a planet builds (MIL-34): 0 the Authority's, 1 and up its culture's.
int planet_culture(const World& world, Id planet);
// Whether a planet is one of the Authority's own (FAC-13).
bool authority_planet(const World& world, Id planet);
// The people of a sector (WLD-28): the share of them that's the Authority's (first) and each culture's. They add up to 1, or are all 0
// in a gap of a world where nobody lives over a border. They don't change, and a yard's stock goes by them.
std::array<double, 1 + kShipCultureCount> sector_shares(const World& world, Id sector);
// The culture a sector's planets are of: 0 the Authority's, 1 and up a culture's, where half or more of the people are that and more than
// are anything else. -1 where there's none, as on a border.
int sector_people(const World& world, Id sector);

// ---- Who's about ----

struct Ship {
    Id owner = kNone;  // the character it belongs to
    std::int32_t slot = 0;  // its place in that character's fleet; 0 is the flagship
    Id variant = kNone;
    bool towed = false;  // a prize on its way to be broken up (SYS-14): it goes where its captor does, drive or no drive
};
// The two ends of a leg, as places if they are places.
struct Place {
    double x = 0, y = 0;
    Id planet = kNone, node = kNone;
    bool road = false;  // a gate it goes on through, to the Lattice or from it, and not only by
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
    // On a boost lane, a gate's (WLD-9) or to a planet off the Lattice (WLD-26): the lane's planet, whether it's outbound to the gate, and the
    // stretch of it this leg covers, 0 to 1.
    Id gate = kNone, lane_planet = kNone;
    bool outbound = false, dark = false;
    double lane_from = 0, lane_to = 1;
    bool lane_road = false;  // it goes on through the gate, whichever part of the lane it's on now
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
bool would_attack(const World& world, Id player, Id character);
// Which of an army's members it would send after the player, if it's hostile to them: the smallest fleet that's
// enough alone, or else the strongest until they are (SYS-14). The rest hold their course. Empty if nobody,
// or some are after them already.
std::vector<Id> army_sends(const World& world, Id player, Id army);
// Takes a character in open space, and its escort, out of the simulation's hands: it stops where
// it is until released. False if it can't be: it's on a lane, or in a battle. A member of an army can be taken
// too, and the army goes on without it meanwhile.
bool take(World& world, Id character);
// What it does in the fight, against the player: 0 attack, 1 retreat, 2 rout (SYS-14).
int stance(const World& world, Id player, Id character);
// One of its ships was destroyed on screen: gone, with the cargo the rest can't hold. A fleet that
// loses its last ship is lost: its pilot takes to a pod (CHR-15). If the player did it, the bounty is
// owed by their faction, or if they have none and it was a pirate, by whoever holds the sector (MIL-18).
// Returns what's owed to the player for it.
double ship_lost(World& world, Id player, Id character, std::size_t slot, bool by_player = false, Observer* observer = nullptr);
// The fight is over, and it's at (x, y): it picks up where it left off. One driven off gives up
// its ambush and makes for home (WLD-9).
void release(World& world, Id player, Id character, double x, double y, bool driven_off);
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
int battle_stance(const World& world, Id player, Id battle, int side, int player_side);
// One of its ships was destroyed by a ship of `killer`'s (the player's character included; kNone if it was
// nobody's doing). A kill is owed for as in any battle (MIL-18); the player's, by the faction they fought for.
// Returns what's owed to the player for it.
double battle_ship_lost(World& world, Id player, Id battle, Id character, std::size_t slot, Id killer, int player_side, Observer* observer = nullptr);
// These got away from it, a merchant and its escort together: they go on their way from where they are.
void battle_away(World& world, Id battle, const std::vector<Fighter>& who);
// Hands it back, with everyone where they are. If one side has nobody left it's over, and the other has won;
// otherwise its rounds go on. The winners think better of a player who fought for them (REL-3), pirates
// too (PIR-9). Returns the winning side, or -1.
int release_battle(World& world, Id player, Id battle, const std::vector<Fighter>& where, int player_side, Observer* observer = nullptr);

// ---- Sieges (MIL-10, OPN-4) ----

// A planet's siege, or its defences when there's none. A level of its stations is a tower on the side under attack and
// one on the far side, which nobody has to take; a level of its planetary defences, a battery on each.
struct SiegeView {
    Id siege = kNone, army = kNone;
    bool staged = false;
    std::array<std::int32_t, 2> levels{};  // stations, planetary defences
    std::array<std::int32_t, 2> down{};    // of those, destroyed on the side under attack
    double breach = 0;                     // where that side is: the way from the planet, radians
};
SiegeView siege_at(const World& world, Id planet);
// Has an army out of `from` lay siege to a planet, a captain to each of these ships, at war if they weren't: for tests.
// Returns the siege, or kNone if they're of one faction or it's under siege.
Id start_siege(World& world, Id planet, Id from, const std::vector<ShipClass>& ships);
// Those holding a besieged planet who aren't in an army there: its governor and sworn commanders at home, armed.
std::vector<Traveller> holding(const World& world, Id planet);
// Takes a planet's siege: what happens there is what happens on screen, until it's released. Any battle of the
// simulation's there stops, and is part of it. False if it can't be: there's none, or it's taken.
bool take_siege(World& world, Id planet);
// One of the besiegers' ships, or of those holding the planet, was destroyed by a ship of `killer`'s: as battle_ship_lost.
double siege_ship_lost(World& world, Id player, Id planet, Id character, std::size_t slot, Id killer, int player_side, Observer* observer = nullptr);
// One of its near towers (layer 0) or batteries (1) was destroyed. It stays so until it's repaired (PRD-21).
bool defence_lost(World& world, Id planet, std::size_t layer);
// A ship was mended in the middle of it, this share of its hull: at the planet, out of its treasury in parts, or aboard one of
// its own side's big ships, at its owner's cost when they next land (MIL-4). False if whoever pays can't.
bool mended(World& world, Id planet, Id character, ShipClass cls, double share, bool at_planet);
// Whether it's over: 0 not yet, 1 the besiegers have given up or are gone, 2 the planet has fallen. The player's ship counts for
// the side they've joined (0 the besiegers, 1 the planet, -1 neither). It's released once it's over.
int siege_over(World& world, Id player, Id planet, Id siege, int player_side, Observer* observer = nullptr);
// Hands it back as it stands.
void release_siege(World& world, Id siege);

// The player fired on someone who had no quarrel with them. Its faction is hostile to them until
// they next land where it isn't in charge, as it is to a caught spy (SYS-17); pirates forget any
// favour (PIR-9).
void provoked(World& world, Id player, Id character);
// The same with a faction (its root, or kPirates), over one of its ships that's nobody in particular
// (TRD-15).
void crossed(World& world, Id player, Id faction);

// PIR-25: what pirates want to leave the player alone for a while, and paying it: to this pirate, or with kNone to
// nobody in particular. fee 0: they don't ask, or the player hasn't got it. Firing on any pirate ends it.
struct Tribute {
    double fee = 0, cash = 0, tons = 0;  // credits, and the rest of it in cargo
    double days = 0;                     // what it buys
};
Tribute tribute(const World& world, Id player);
bool pay_tribute(World& world, Id player, Id pirate);

// DLG-8: the player pays somebody they've hailed under way, for coming to their help or for Lattice fuel: a character, or with kNone
// somebody who's nobody in particular (TRD-15), whose money is gone. False, and nothing's paid, if the player hasn't got it: nobody
// owes (ECO-19). What it's for, and what it buys, is the game's business.
bool pay(World& world, Id player, Id to, double amount);
// And the other way: somebody who's nobody in particular pays the player, for something done for them under way (EVT-1). Nobody the
// simulation knows is paying, so it's free money, as a fare is (MSN-5), and counted as that. How much, and what for, is the game's business.
void earn(World& world, Id player, double amount);

// The factions the player's fleet takes for enemies (MIL-32): those at war with whoever they fight for, and one that's after them.
std::vector<Id> enemies(const World& world, Id player);

// What others make of the player (REL-2): everyone alive with a post who has an opinion of them worth telling (`least`
// or more either way), the strongest first.
struct Regard {
    Id who = kNone;
    double opinion = 0;
};
std::vector<Regard> regard(const World& world, Id player, double least = 1);
double pirates_opinion(const World& world, Id player);  // and the pirates (PIR-9)

// What factions owe the player for ships destroyed, paid on their next payday (MIL-18).
double owed(const World& world, Id player);
// The player drove unnamed pirates (TRD-15) off a trader of this planet's: its governor thinks better of
// them (REL-3), and the sector is a little safer (TRD-16).
void helped(World& world, Id player, Id planet);

// The faction a character belongs to, or kNone, or kPirates.
Id faction(const World& world, Id character);
// Combat power of a character and its escort together.
double group_power(const World& world, Id character);

}  // namespace lattice::stage
