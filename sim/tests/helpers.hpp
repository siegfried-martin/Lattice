#pragma once

#include <vector>

#include "lattice/config.hpp"
#include "lattice/world.hpp"
#include "war/armies.hpp"

namespace lattice::test {

// A development world with few characters, so year-long runs stay quick under the
// sanitizers.
inline Config small() {
    Config c;
    c.chars.target = 100;
    c.gen.commanders_per_income = 3e-6;  // a commander or so per planet
    return c;
}

// Three armed ships that ride the Lattice, each much stronger than the last, for fleets of a given size.
inline constexpr ShipClass gun1 = ShipClass::AdvancedScout, gun2 = ShipClass::Warship, gun3 = ShipClass::Capital;
inline ShipClass gun(int size) { return size <= 1 ? gun1 : size == 2 ? gun2 : gun3; }

// A planet's static defences as one figure of fire (MIL-5): no stations, and the
// planetary defences with the health that fires that much (siege round).
inline void set_defence(World& w, Id planet, double fire) {
    Planet& p = w.planets[static_cast<std::size_t>(planet)];
    p.stations = 0;
    p.defence = fire / w.config.defence.planet_fire;
}

// An armada of everyone at `home` who could sail, the first of them its leader, on its way
// to a planet, or to a gate and then perhaps a planet (MIL-28). No muster, and no weighing
// it up: for tests of what an armada does.
inline Id armada(World& w, Id home, Id target, Id node = kNone, Id next = kNone, double wage = 0) {
    const std::vector<Id> who = armies::ready(w, home, true);
    if (who.empty()) return kNone;
    w.armies.push_back({.commissioner = who.front(), .home = home, .target = target, .target_node = node, .next = next,
                        .members = who, .formed = w.now, .planet = home, .wage = wage});
    const auto id = static_cast<Id>(w.armies.size() - 1);
    for (Id m : who) {
        w.characters[static_cast<std::size_t>(m)].army = id;
        w.characters[static_cast<std::size_t>(m)].activity = Activity::Army;
    }
    armies::march(w, id, nullptr);
    return id;
}

}  // namespace lattice::test
