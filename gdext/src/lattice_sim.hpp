#pragma once

#include <memory>
#include <vector>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/vector2.hpp>

#include "lattice/save.hpp"
#include "lattice/world.hpp"

namespace godot {

// One simulated world, as GDScript sees it (ARC-4). Commands go in, snapshots come
// out, and the simulation never calls the engine.
class LatticeSim : public RefCounted {
    GDCLASS(LatticeSim, RefCounted)

public:
    // Builds a new world from a seed and a TOML config (empty for the defaults).
    // Reports a bad config with push_error and returns false.
    bool start(int64_t seed, const String& config_toml);
    // Saves the world to a file, and loads one (ARC-9). Paths are the system's, not res:// or user://.
    // False, with push_error, if it can't.
    bool save(const String& path) const;
    bool load(const String& path);
    // Which worlds load takes: those saved by a build with the same number.
    static int64_t save_version() { return lattice::kSaveVersion; }
    // A TOML config with every default filled in, as text: what a world made from it goes by (GEN-10). Empty for a bad one.
    static String full_config(const String& config_toml);
    // Advances by real seconds at the rendered clock rate (WLD-15). Fractions of a game
    // second carry over to the next call.
    void advance(double real_seconds);
    // Advances by whole game seconds.
    void advance_game_seconds(int64_t game_seconds);
    // The world's clock, counters and totals.
    Dictionary snapshot() const;
    // The generated world's layout, which never changes (ARC-10, GEN). Positions are in sector
    // widths, x east and y south, on the same hex grid as the rendered map:
    //   size: Vector2i, sectors across and down
    //   sectors: [{coord, position, region, system, culture}], index = row x width + column; culture is whose space it is (WLD-27):
    //     0 the Authority's core, 1 Smaxian, 2 Traxian, 3 Flaxian, -1 a gap between them or a world without the layout
    //   systems: [{sector, position, fringe, planets}]
    //   planets: [{sector, system, group, moon_of, position, region, fringe, culture, authority}]; culture is whose ships it builds
    //     (0 the Authority's), authority whether it's one of the Authority's own (FAC-13)
    //   groups: [{planets, holder, node}], the planets that share a gate; node -1 if it has none
    //   nodes: [{junction, position, group}], and edges: [{a, b, length}] between them
    //   hops: [{a, b, length}], hop lanes between planets
    Dictionary map() const;
    // The people of each sector (WLD-28), in map()'s order: [{shares, culture}]. shares is what part of them is the Authority's, then
    // Smaxian, Traxian and Flaxian, adding up to 1 (all 0 in a gap of a world where nobody lives over a border). culture is the one
    // half or more of them are, 0 to 3, or -1 where none is, as in the band along a border. They don't change. It's apart from map()
    // because it goes by the config as well as the map.
    Array people() const;
    // Who holds each planet: its faction's root planet, or -2 for the pirates (FAC-2, PIR-1).
    PackedInt32Array owners() const;
    // One planet's state, or an empty Dictionary for a bad ID.
    Dictionary planet(int64_t id) const;

    // ---- Ships and characters (ARC-13; stage.hpp). Positions are in sector widths, times in game
    // seconds, and a character's ID is its index. ----

    // The clock, with the fraction of a game second not yet run.
    double clock() const;
    // The simulation's hulls: [{class, tier, combat, cargo, speed, price}], class x 3 + tier - 1. Class is 0 courier,
    // 1 scout, 2 freighter, 3 gunboat; speed is in sector widths per day.
    Array hulls() const;
    // Everyone under way within range of a position, off the Lattice, or everyone on it:
    //   {leader, army, name, ships: [{owner, slot, class, tier}], speed, faction, pirate, kind (0 space, 1 Lattice, 2 hop, 3 boost),
    //    seq, leg, from, to: {position, planet, node}, position (now), depart, arrive, wait, held (when it was stopped, or -1), battle, side (0 attacks), staged,
    //    gate, lane_planet, outbound, dark, lane_from, lane_to, nodes, bound}
    Array travellers(const Vector2& position, double range, bool on_lattice) const;
    // Everyone with a ship in port at a planet, but the player and those gathering in an army, as travellers has them.
    Array in_port(int64_t planet) const;
    // The first leg of the way an army that's gathering will go, as travellers has it, or an empty Dictionary.
    Dictionary setting_out(int64_t army) const;
    // Who a character is and what it's about: {name, alive, planet, governs, pirate, faction, activity, job, bound, good, cargo,
    // ships, combat, reputation, wealth}.
    Dictionary character(int64_t id) const;
    // The player's character (CHR-17). join returns its ID: a new player's if there's none, and otherwise a new character for
    // the one there is.
    int64_t join(int64_t planet);
    Dictionary player() const;
    // Several players (NET-6). Every method here that's a player's is for the first of them, unless it's called through
    // call_for, which makes it for the one named: `call_for(id, "buy", [good, qty])`. So one game by itself never says who,
    // and a server says who each time. add_player is one more player, new at a planet, and returns their character;
    // players is everyone's, in the order they joined.
    int64_t add_player(int64_t planet);
    Array players() const;
    Variant call_for(int64_t player, const StringName& method, const Array& args);
    void fit(int64_t ship_class);
    void grant(double money);
    void place(const Vector2& position, bool on_lattice);
    // Lands at a planet. If that settles the player's job: {kind, done, pay, owed (paid later, with the
    // faction's bounties)}, otherwise an empty Dictionary.
    Dictionary dock(int64_t planet);
    // The planet's lawful goods, for the player landed there (port.hpp): [{good, name, kind (0 life support, 1 luxury,
    // 2 the rest), buy, sell, stock, best, best_price, best_days, best_age}].
    Array market() const;
    // What a trade would come to, and doing it: {qty, money}. It stops where a unit would cost more than max_unit.
    Dictionary quote_buy(int64_t good, double qty, double max_unit) const;
    Dictionary buy(int64_t good, double qty, double max_unit);
    Dictionary sell(double qty);
    double dump();  // throws out the cargo, for nothing: the tons
    // The yard's hulls: [{variant, class, tier, drive, cargo, speed, combat, cost, net (after the old ship), why}].
    // everything: for testing, every ship there is, in stock or not.
    Array yard(bool everything) const;
    bool buy_ship(int64_t variant, bool everything);
    // The player's own fleet (MIL-32), in player().fleet by slot, the ship they fly first.
    bool add_ship(int64_t variant, bool everything);
    double sell_ship(int64_t slot);  // what it fetched
    bool fly(int64_t slot);
    // The outfitter (MIL-37).
    bool sells_part(int64_t culture, int64_t what) const;
    String why_not_refit(int64_t slot, double cost) const;
    bool refit(int64_t slot, const String& parts, double cost, double worth);
    double wing_lost(int64_t slot);  // the payout
    // Service (CHR-22): {lord, planet, pay, bonus, months, missed, why}, empty if there's nobody; the player's own, and what's on offer here.
    Dictionary service() const;
    Dictionary terms() const;
    bool swear();
    bool resign();
    // {taken, planet (to fight for, or -1), left (days), strength, why, job (as in board(), or empty)}, empty if there are none.
    Dictionary orders() const;
    bool take_orders();
    void refuse_orders();
    // The planet the player governs (CHR-24), empty if none: port.hpp's Seat, by the same names. good is a name, project and plan are numbers.
    Dictionary seat() const;
    Array builds() const;      // [{kind, level, needed, repair, good, why}]
    Array commanders() const;  // [{who, name, planet, power, pay, bonus, home, lent, missed, why}], and those who'd serve it, best first
    Array recruits() const;
    bool set_taxes(double levy, double tax);
    bool leave_hiring(bool to_steward);
    bool hire(int64_t who);
    bool dismiss(int64_t who);
    bool plan(int64_t project);
    bool unplan(int64_t place);
    bool put_aside();
    bool step_down();
    bool sought() const;
    void seek(bool yes);
    Dictionary standing() const;  // {place, of, why: why their lord will give them no planet, or ""}
    Dictionary fallen() const;    // {planet, how}: the last they lost, 1 captured, 2 in a revolt
    // Among the lords, and leading a faction (CHR-24, CHR-25), empty if they govern nothing: port.hpp's Realm, by the same names. peace is 0 never,
    // 1 if they'd be paid, 2 on any terms; rivals: [{root, strength, war, truce, support, voted, stand, waits, left, tribute, pays, why_war, why_peace}];
    // fleets: [{army, leader, target, action, power, hoped, bill, left}].
    Dictionary realm() const;
    bool vote(int64_t root, int64_t stand);
    bool back(int64_t lord);  // -1 for themselves
    bool peace_orders(int64_t orders);
    bool declare_war(int64_t root);
    bool refuse_war(int64_t root);
    bool make_peace(int64_t root);
    bool break_away();
    Array targets() const;  // [{planet, defence, income, power, bill, cost, days, chance, why}], those a fleet could take first
    bool send_fleet(int64_t planet);
    bool recall(int64_t army);
    // With the governor of the planet they've landed on: {governor, opinion, why_serve, rather, why_have, gift, why_gift}, empty if there's nothing to talk about.
    Dictionary audience() const;
    bool invite();
    bool swear_fealty();
    bool give();
    bool appoint();               // for testing: the planet they're at is theirs
    // Work to be had here, best first, and the job the player is on (empty if none): {id, kind, at, to, sector, sector2, good
    // (its name), good_id, qty, unit, pay, days, need, done, power, named, authority, alone, left (days to its deadline, or -1), outbound,
    // next (planet to go to, or -1), why (they can't take it)}.
    Array board() const;
    Dictionary job() const;
    // Takes one, by its id, or by where it goes and its good_id for one of the Authority's loads (id -1).
    bool accept(int64_t id, int64_t to, int64_t good);
    bool accept_dispatch(int64_t to);  // the Trade Authority's messages, which have no id
    void abandon();
    // Signing on with an army (MIL-28, MSN-17), letting a day go by with it, and how it ended.
    bool enlist(int64_t army);
    double stand_by();
    bool may_leave() const;
    Dictionary ended(int64_t mission) const;
    PackedInt32Array army_sends(int64_t army) const;
    Dictionary tournament() const;     // the one held where they've landed (CHR-23): prize, days, place, why
    bool enter_tournament();
    double win_tournament();
    void felled(int64_t ship_class);
    double scrap(int64_t ship_class);  // the player destroyed an unknown pirate's: what its scrap is worth, about
    double salvage(double worth);      // they shot a rock to dust: scrap worth about this. What all they have aboard is worth
    void bounty_kill();
    void convoy_arrived(double share);
    void convoy_lost();
    // The player's ship is lost, and they're in a pod. Returns the insurance.
    double ship_destroyed();
    // And gives them something to start again with. Returns how much.
    double relief();
    // The pod is down at this planet, with a plain hull waiting (CHR-15, CHR-16).
    void pod_landed(int64_t planet);
    // What pirates want to leave the player alone for some days (PIR-25): {fee, cash, tons, good, days}, or {} if they don't ask
    // or the player hasn't got it. pirate: who's paid, or -1 for nobody in particular.
    Dictionary tribute() const;
    bool pay_tribute(int64_t pirate);
    bool pay(int64_t to, double amount);
    void earn(double amount);
    String wear() const;
    void set_wear(const String& text);
    bool service_weapons(double fee);
    // What's about a place: {sector, risk, people, holder, order, power, bar, spared, paid (days)} (TRD-15).
    Dictionary area(const Vector2& position) const;
    void crossed(int64_t faction);
    double fuel_quote(int64_t planet, double length) const;
    double refuel(int64_t planet, double length);
    void retime(int64_t leader, int64_t army, double game_seconds);
    bool would_attack(int64_t id) const;
    bool take(int64_t id);
    int64_t stance(int64_t id) const;
    double ship_lost(int64_t id, int64_t slot, bool by_player);
    double owed() const;
    // What governors and stewards make of the player: [{id, name, planet, governs, opinion}], strongest first.
    Array regard() const;
    void helped(int64_t planet);
    void release(int64_t id, const Vector2& position, bool driven_off);
    // Battles of the simulation's, fought out on screen (stage.hpp). where: {character: position, in sector widths}.
    bool take_battle(int64_t battle);
    int64_t battle_stance(int64_t battle, int64_t side, int64_t player_side) const;
    double battle_ship_lost(int64_t battle, int64_t id, int64_t slot, int64_t killer, int64_t player_side);
    void battle_away(int64_t battle, const Dictionary& where);
    int64_t release_battle(int64_t battle, const Dictionary& where, int64_t player_side);
    // Starts one between two characters in open space, for a test. Returns the battle, or -1.
    int64_t start_battle(int64_t attacker, int64_t defender, const Vector2& position);
    void provoked(int64_t id);
    // Sieges, fought out on screen. {siege, army (-1 when there's none), staged, towers, batteries (levels of each),
    // down, down_batteries (of those, destroyed), breach (the way in, as a direction)}.
    Dictionary siege(int64_t planet) const;
    // The armed characters at home holding a besieged planet, as travellers.
    Array holding(int64_t planet) const;
    bool take_siege(int64_t planet);
    double siege_ship_lost(int64_t planet, int64_t id, int64_t slot, int64_t killer, int64_t player_side);
    bool defence_lost(int64_t planet, int64_t layer);
    bool mended(int64_t planet, int64_t id, int64_t cls, double share, bool at_planet);
    int64_t siege_over(int64_t planet, int64_t siege, int64_t player_side);
    void release_siege(int64_t siege);
    // For a test: ships of these classes out of a planet lay siege to another. Returns the siege, or -1.
    int64_t start_siege(int64_t planet, int64_t from, const Array& classes);

    // ---- What there is to talk about (DLG-3; talk.hpp). All of it only reads the world (DLG-1). Days are game days. ----

    // A character as a speaker: {culture, faction, from, bound (planets, or -1), risk, opinion (of the player), at_war,
    // mood, level, seen (what it saw where it last landed, and how many days ago; seen < 0: nothing), cargo (a good's name, or ""), paid}.
    Dictionary speaker(int64_t id) const;
    // The best trade it knows of, or {}: {good, buy, sell (planets), buy_price, sell_price, buy_days, sell_days, trip}.
    Dictionary best_trade(int64_t id) const;
    // A faction's biggest war, or {} at peace: {enemy, strength (its own over the enemy's), lost, taken (planets), days}.
    Dictionary war(int64_t root) const;
    // Every war and truce: [{a, b, truce, payer, days}].
    Array feuds() const;
    // What's wrong within range of a place, nearest first: [{kind (siege, gate_taken, gate_dark, raid, drought, bumper, festival,
    // guard, shortage), planet, node, sector, by, good, power, days, distance, id}].
    Array troubles(const Vector2& position, double range) const;
    // The Lattice nodes whose gates have a raider at them, so their lanes are off (WLD-9).
    PackedInt32Array dark_gates() const;
    // Those who have died while this world has been running here, newest first, the last 64 at most:
    // [{id, time, name, culture, pirate, governed, path (0 none, 1 trade, 2 combat), reputation, planet (where they last landed)}].
    // It isn't part of the world, so a saved game comes back without it.
    Array deaths() const;

protected:
    static void _bind_methods();

private:
    bool require_world(const char* method) const;
    // The player a call is for (NET-6): the one call_for names while it runs, and otherwise the first.
    lattice::Id for_whom() const { return !world_ ? lattice::kNone : acting_ != lattice::kNone ? acting_ : lattice::the_player(*world_); }
    lattice::Id acting_ = lattice::kNone;
    // Whether this is a character, with a world to be in.
    bool known(int64_t id, const char* method) const;
    bool known_battle(int64_t battle, const char* method) const;
    bool known_planet(int64_t planet, const char* method) const;

    std::unique_ptr<lattice::World> world_;
    double carry_ = 0.0;  // game seconds not yet advanced

    // Who has died lately (DLG-3). The world keeps no record of when, so it's noticed here as the clock runs.
    struct Death {
        lattice::Id id = lattice::kNone;
        lattice::Time time = 0;
    };
    void count_the_dead(bool tell);
    std::vector<bool> alive_;
    std::int64_t deaths_ = 0;
    std::vector<Death> died_;
};

}  // namespace godot
