#include "war/defences.hpp"

#include <algorithm>
#include <cmath>

#include "economy/projects.hpp"
#include "lattice/market.hpp"

namespace lattice::defences {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

}  // namespace

double full_stations(const World& w, Id planet) {
    const auto& d = w.config.defence;
    return w.planets[at(planet)].levels[static_cast<std::size_t>(Project::Stations)] * d.per_level * d.station_health;
}

double full_planet(const World& w, Id planet) {
    const auto& d = w.config.defence;
    return w.planets[at(planet)].levels[static_cast<std::size_t>(Project::Planetary)] * d.per_level * d.planet_health;
}

double level_health(const Config& c, std::size_t layer) {
    return c.defence.per_level * (layer == 0 ? c.defence.station_health : c.defence.planet_health);
}

double kept_up(const World& w, Id planet, std::size_t layer) {
    const Planet& p = w.planets[at(planet)];
    return (p.levels[layer] - p.down[layer]) * level_health(w.config, layer);
}

bool lose_level(World& w, Id planet, std::size_t layer) {
    Planet& p = w.planets[at(planet)];
    double& health = layer == 0 ? p.stations : p.defence;
    if (health <= 0 || p.down[layer] >= p.levels[layer]) return false;
    ++p.down[layer];
    health = std::min(health, kept_up(w, planet, layer));
    return true;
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

double cover(const World& w, Id planet, double fleets) {
    const Planet& p = w.planets[at(planet)];
    const auto& d = w.config.defence;
    // How much of its defences still stands, by fire, against what it had when the siege began.
    double full = full_stations(w, planet) * d.station_fire + full_planet(w, planet) * d.planet_fire;
    if (p.siege != kNone) {
        const Siege& s = w.sieges[at(p.siege)];
        full = std::max(full, s.stations0 * d.station_fire + s.defence0 * d.planet_fire);
    }
    const double now = power(w, planet);
    const double whole = full > 0 ? std::min(1.0, now / full) : 0;
    const double under = d.cover_bare + (d.cover_whole - d.cover_bare) * whole;
    const double room = d.cover_room * now + d.per_level;
    const double covered = fleets > room ? room / fleets : 1;
    return covered * under + (1 - covered);
}

double wear(World& w, Id planet, double attack, double defenders, double hours) {
    Planet& p = w.planets[at(planet)];
    if (attack <= 0 || !standing(w, planet)) return 0;
    const bool stations = p.stations > 0;
    double& health = stations ? p.stations : p.defence;
    // Its full health, or what it had when the siege began if more, so the wear doesn't
    // shrink with what's left.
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
    // It falls a level at a time, and what falls stays down (MIL-10).
    const std::size_t layer = stations ? 0 : 1;
    if (const double each = level_health(w.config, layer); each > 0) {
        const auto left = static_cast<std::int32_t>(std::ceil(health / each - 1e-9));
        p.down[layer] = std::max(p.down[layer], p.levels[layer] - left);
    }
    return loss;
}

void day(World& w, Id planet) {
    Planet& p = w.planets[at(planet)];
    if (p.siege != kNone) return;
    const Config& c = w.config;
    const double stations = kept_up(w, planet, 0), ground = kept_up(w, planet, 1);
    // Damage is all that costs anything (MIL-25): parts, from the planet's own market.
    const double fix_s = std::clamp(stations - p.stations, 0.0, c.defence.regen * stations);
    const double fix_g = std::clamp(ground - p.defence, 0.0, c.defence.regen * ground);
    const double want = (fix_s + fix_g) * c.defence.repair_parts;
    double share = fix_s + fix_g > 0 ? 1 : 0;
    if (want > 1e-9) {
        const double unit = market::price(c, p, kParts);
        const double used = std::min({want, p.stock[kParts], p.treasury / unit});
        const double paid = market::spend(p, used * unit);
        p.citizens += paid;
        p.stock[kParts] -= used;
        p.parts_today += want;
        p.month_military += paid;
        w.ledger.consumed[kParts] += used;
        w.ledger.repairs += paid;
        share = used / want;
    }
    p.stations = std::min(stations, p.stations + fix_s * share);
    p.defence = std::min(ground, p.defence + fix_g * share);
}

bool buy_repairs(World& w, Id planet, double value) {
    Planet& p = w.planets[at(planet)];
    const double parts = value / w.config.goods[kParts].base_price, cost = parts * market::price(w.config, p, kParts);
    p.parts_today += parts;
    if (p.stock[kParts] < parts || p.treasury < cost) return false;
    const double paid = market::spend(p, cost);
    p.citizens += paid;
    p.stock[kParts] -= parts;
    p.month_military += paid;
    w.ledger.consumed[kParts] += parts;
    w.ledger.repairs += paid;
    return true;
}

void captured(World& w, Id planet) {
    projects::captured(w, planet);
    Planet& p = w.planets[at(planet)];
    p.stations = full_stations(w, planet);  // those on the far side were never touched
    p.defence = w.config.capture.defence_kept * full_planet(w, planet);
}

}  // namespace lattice::defences
