#pragma once

#include "lattice/config.hpp"
#include "lattice/world.hpp"

namespace lattice::test {

// A development world with few characters, so year-long runs stay quick under the
// sanitizers.
inline Config small() {
    Config c;
    c.chars.target = 100;
    c.gen.commanders_per_income = 3e-6;  // a commander or so per planet
    return c;
}

// A planet's static defences as one figure of fire (MIL-5): no stations, and the
// planetary defences with the health that fires that much (siege round).
inline void set_defence(World& w, Id planet, double fire) {
    Planet& p = w.planets[static_cast<std::size_t>(planet)];
    p.stations = 0;
    p.defence = fire / w.config.defence.planet_fire;
}

}  // namespace lattice::test
