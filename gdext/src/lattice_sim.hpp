#pragma once

#include <memory>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/vector2.hpp>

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
    //   sectors: [{coord, position, region, system}], index = row x width + column
    //   systems: [{sector, position, fringe, planets}]
    //   planets: [{sector, system, group, moon_of, position, region, fringe}]
    //   groups: [{planets, holder, node}], the planets that share a gate; node -1 if it has none
    //   nodes: [{junction, position, group}], and edges: [{a, b, length}] between them
    //   hops: [{a, b, length}], hop lanes between planets
    Dictionary map() const;
    // Who holds each planet: its faction's root planet, or -2 for the pirates (FAC-2, PIR-1).
    PackedInt32Array owners() const;
    // One planet's state, or an empty Dictionary for a bad ID.
    Dictionary planet(int64_t id) const;

    // ---- Ships and characters (ARC-13; stage.hpp). Positions are in sector widths, times in game
    // seconds, and a character's ID is its index. ----

    // The clock, with the fraction of a game second not yet run.
    double clock() const;
    // The simulation's hulls: [{class, tier, combat, cargo, speed, price}], class x 3 + tier - 1. Class is 0 courier,
    // 1 scout, 2 freighter, 3 gunship; speed is in sector widths per day.
    Array hulls() const;
    // Everyone under way within range of a position, off the Lattice, or everyone on it:
    //   {leader, army, name, ships: [{owner, slot, class, tier}], speed, faction, pirate, kind (0 space, 1 Lattice, 2 hop, 3 boost),
    //    seq, leg, from, to: {position, planet, node}, position (now), depart, arrive, wait, held (when it was stopped, or -1), battle, side (0 attacks), staged,
    //    gate, lane_planet, outbound, dark, lane_from, lane_to, nodes, bound}
    Array travellers(const Vector2& position, double range, bool on_lattice) const;
    // Who a character is and what it's about: {name, alive, planet, governs, pirate, faction, activity, job, bound, good, cargo,
    // ships, combat, reputation, wealth}.
    Dictionary character(int64_t id) const;
    // The player's character (CHR-17). join returns its ID.
    int64_t join(int64_t planet);
    Dictionary player() const;
    void fit(int64_t ship_class, int64_t tier, bool drive);
    void place(const Vector2& position, bool on_lattice);
    void dock(int64_t planet);
    double fuel_quote(int64_t planet, double length) const;
    double refuel(int64_t planet, double length);
    void retime(int64_t leader, int64_t army, double game_seconds);
    bool would_attack(int64_t id) const;
    bool take(int64_t id);
    int64_t stance(int64_t id) const;
    void ship_lost(int64_t id, int64_t slot);
    void release(int64_t id, const Vector2& position, bool driven_off);
    void provoked(int64_t id);

protected:
    static void _bind_methods();

private:
    bool require_world(const char* method) const;
    // Whether this is a character, with a world to be in.
    bool known(int64_t id, const char* method) const;

    std::unique_ptr<lattice::World> world_;
    double carry_ = 0.0;  // game seconds not yet advanced
};

}  // namespace godot
