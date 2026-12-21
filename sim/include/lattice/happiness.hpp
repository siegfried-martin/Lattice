#pragma once

#include <algorithm>
#include <cmath>

#include "lattice/config.hpp"

// Happiness's effects (PRD-4, PRD-5, SYS-1). Happiness is signed, 0 neutral; its effects
// grow with distance from neutral and diminish, through u(H) = tanh(|H| / happy.scale).
namespace lattice::happiness {

inline double u(const Config& c, double h) { return std::tanh(std::abs(h) / c.happy.scale); }

// u of unhappiness: 0 at neutral and above, toward 1 as happiness falls.
inline double misery(const Config& c, double h) { return h < 0 ? u(c, h) : 0; }

// Productivity's factor F(H): 1 at neutral, toward 1 + p_up and 1 - p_down.
inline double productivity(const Config& c, double h) {
    return h >= 0 ? 1 + c.happy.p_up * u(c, h) : 1 - c.happy.p_down * u(c, h);
}

// Growth's share of the full rate (PRD-2): none at neutral or below, full at pop.full_happy.
inline double growth(const Config& c, double h) { return std::clamp(h / c.pop.full_happy, 0.0, 1.0); }

// Happiness lost to crowding (PRD-2): happy.crowd at pop.crowding people, slowly more beyond.
inline double crowding(const Config& c, double population) {
    if (c.pop.crowding <= 0) return 0;
    return c.happy.crowd * std::log2(1 + (population / c.pop.crowding) * (population / c.pop.crowding));
}

// Contraband demand's factor (SYS-16): 1 when miserable, 1/2 at neutral, toward 0 when
// content. The signed form of what was (1 - H) on the old 0-to-1 scale.
inline double craving(const Config& c, double h) {
    const double s = h >= 0 ? u(c, h) : -u(c, h);
    return (1 - s) / 2;
}

}  // namespace lattice::happiness
