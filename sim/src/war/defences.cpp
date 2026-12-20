#include "war/defences.hpp"

#include <algorithm>

namespace lattice::defences {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// Health per unit of the old single defence: what a credit of security keeps up.
double bought(const World& w, Id planet) {
    const Planet& p = w.planets[at(planet)];
    return w.config.defence.per_spend * p.security * p.armed;
}

// A faction's capital: a root with vassals (MIL-5).
bool capital(const World& w, Id planet) {
    if (w.planets[at(planet)].liege != kNone) return false;
    return std::any_of(w.planets.begin(), w.planets.end(), [&](const Planet& q) { return q.liege == planet; });
}

}  // namespace

double full_stations(const World& w, Id planet) {
    const auto& d = w.config.defence;
    return bought(w, planet) * d.station_share * d.station_health;
}

double full_planet(const World& w, Id planet) {
    const auto& d = w.config.defence;
    return bought(w, planet) * (1 - d.station_share) * d.planet_health * (capital(w, planet) ? d.capital : 1);
}

double layer_fire(const World& w, Id planet) {
    const Planet& p = w.planets[at(planet)];
    const auto& d = w.config.defence;
    return p.stations > 0 ? p.stations * d.station_fire : p.defence * d.planet_fire;
}

double power(const World& w, Id planet) {
    const Planet& p = w.planets[at(planet)];
    const auto& d = w.config.defence;
    return p.stations * d.station_fire + p.defence * d.planet_fire;
}

bool standing(const World& w, Id planet) {
    const Planet& p = w.planets[at(planet)];
    return p.stations > 0 || p.defence > 0;
}

double wear(World& w, Id planet, double attack, double defenders, double hours) {
    Planet& p = w.planets[at(planet)];
    if (attack <= 0 || !standing(w, planet)) return 0;
    const bool stations = p.stations > 0;
    double& health = stations ? p.stations : p.defence;
    // Its full health: what spending keeps up, or what it had when the siege began if more
    // (a planet whose spending stopped), so the wear doesn't shrink with what's left.
    double full = std::max(health, stations ? full_stations(w, planet) : full_planet(w, planet));
    if (p.siege != kNone) {
        const Siege& s = w.sieges[at(p.siege)];
        full = std::max(full, stations ? s.stations0 : s.defence0);
    }
    const auto& cb = w.config.combat;
    const double odds = attack / (attack + std::max(0.0, defenders));
    const double loss = std::min(health, full * w.config.defence.pace * hours / 24.0 * odds *
                                             w.rng[Stream::Combat].uniform(1 - cb.noise, 1 + cb.noise));
    health -= loss;
    if (health < 1e-9) health = 0;
    return loss;
}

void day(World& w, Id planet, double supplied) {
    Planet& p = w.planets[at(planet)];
    const double regen = w.config.defence.regen;
    auto settle = [&](double& health, double full) {
        if (health > full) {
            health = std::max(full, health - regen * health);  // unkept, it falls into disrepair
        } else if (p.siege == kNone) {
            health = std::min(full, health + regen * full * std::clamp(supplied, 0.0, 1.0));
        }
    };
    settle(p.stations, full_stations(w, planet));
    settle(p.defence, full_planet(w, planet));
}

void captured(World& w, Id planet, double found) {
    Planet& p = w.planets[at(planet)];
    p.stations = 0;
    p.defence = w.config.capture.defence_kept * std::max(found, full_planet(w, planet));
}

}  // namespace lattice::defences
