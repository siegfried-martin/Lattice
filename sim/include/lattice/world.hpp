#pragma once

#include <array>
#include <cstdint>
#include <map>
#include <string_view>
#include <tuple>
#include <vector>

#include "lattice/config.hpp"
#include "lattice/event_queue.hpp"
#include "lattice/model.hpp"
#include "lattice/rng.hpp"
#include "lattice/time.hpp"

namespace lattice {

// Receives what a run reports (ARC-8). The runner writes it to CSV; the binding and the
// tests pass their own or none. Never stored in the world, so saves don't depend on it.
class Observer {
public:
    virtual ~Observer() = default;
    // One value of a tracked series; id is the record (planet, faction) or -1 for totals.
    virtual void sample(Time t, std::string_view series, std::int64_t id, double value) {
        (void)t, (void)series, (void)id, (void)value;
    }
    // One entry in the event log.
    virtual void log(Time t, std::string_view kind, std::int64_t id, std::string_view detail) {
        (void)t, (void)kind, (void)id, (void)detail;
    }
};

// Values computed from the static map, rebuilt after generation and after loading
// rather than saved.
struct Derived {
    // The people of each sector (WLD-28): the share that's the Authority's, then each culture's. gen::culture_shares, kept because a
    // yard's stock asks for it all the time (ships::people).
    std::vector<std::array<double, 1 + kShipCultureCount>> culture_shares;
    // Reference travel time between planets in days (TIM-4), row-major by planet.
    std::vector<double> travel_days;
    std::size_t planet_count = 0;
    // The reference routes behind travel_days (travel::path reads them): per source
    // planet, each vertex's predecessor and how it's reached.
    std::vector<std::int32_t> route_pred;
    std::vector<std::uint8_t> route_via;
    // Along each reference route, P x P: open-space distance, Lattice length and hop
    // lanes, so any fleet's trip time and fuel are quick to work out (TIM-4).
    struct RouteSum {
        double space = 0, lattice = 0, boost = 0;
        std::int32_t hops = 0;
    };
    std::vector<RouteSum> route_sums;
    // The same without the Lattice (TRD-18, PIR-2): open space and hop lanes, P x P.
    std::vector<double> space_days;
    std::vector<RouteSum> space_sums;
    std::vector<std::vector<Id>> space_risk_sectors;  // P x P: the same as the next, without the Lattice
    std::vector<std::vector<Id>> route_risk_sectors;  // P x P: open-space sectors on the route
    const RouteSum& route(Id a, Id b) const {
        return route_sums[static_cast<std::size_t>(a) * planet_count + static_cast<std::size_t>(b)];
    }
    double travel(Id a, Id b) const {
        return travel_days[static_cast<std::size_t>(a) * planet_count + static_cast<std::size_t>(b)];
    }
    // A traveller's own: by the reference routes, or off the Lattice.
    const RouteSum& route(Id a, Id b, bool lattice) const {
        return lattice ? route(a, b) : space_sums[static_cast<std::size_t>(a) * planet_count + static_cast<std::size_t>(b)];
    }
    double travel(Id a, Id b, bool lattice) const {
        return lattice ? travel(a, b) : space_days[static_cast<std::size_t>(a) * planet_count + static_cast<std::size_t>(b)];
    }

    // Market pairs close enough for osmosis (SYS-6), a < b, with their falloff weight.
    struct Pair {
        Id a, b;
        double days, weight;
    };
    std::vector<Pair> osmosis_pairs;

    std::vector<std::vector<Id>> region_planets;

    // Per planet, P x V: the routes with every gate shut (travel::path_off_lattice), each
    // vertex's predecessor and how it's reached.
    std::vector<std::int32_t> off_pred;
    std::vector<LegKind> off_via;

    // Ways round shut gates, as they're asked for (travel::path_avoiding): by where from, whether it can get on the Lattice there, whether
    // it uses the Lattice at all, and which nodes are shut.
    struct Detour {
        std::vector<std::int32_t> pred;
        std::vector<LegKind> via;
    };
    mutable std::map<std::tuple<Id, bool, bool, std::vector<bool>>, Detour> detours;
};

// The whole simulation state. Everything but `derived` goes into saves (ARC-9).
struct World {
    Config config;
    std::uint64_t seed = 0;
    Time now = 0;
    EventQueue events;
    RngStreams rng;
    std::uint64_t events_processed = 0;
    double money_per_head = 0;  // per thousand, what new money keeps up (ECO-1); set on the first day

    // debug.pings scaffolding: how often each ping record has fired.
    std::vector<std::int64_t> ping_fires;

    Map map;
    std::vector<Planet> planets;
    std::vector<WorldEvent> world_events;  // never removed; ended ones have alive = false
    std::vector<Character> characters;    // dead ones keep their slot (ARC-2)
    std::vector<Contract> contracts;
    std::vector<Loan> loans;  // MIL-3
    std::vector<Mission> missions;
    std::vector<CourierRun> courier_runs;
    std::vector<Relation> relations;
    std::vector<Army> armies;
    std::vector<Battle> battles;
    std::vector<Siege> sieges;
    std::vector<Gate> gates;       // per Lattice node (MIL-17)
    std::vector<SectorRisk> risk;  // per sector
    Authority authority;
    Ledger ledger;
    std::vector<Player> players;  // whoever's playing, in the order they joined (NET-6, stage.hpp); none in a world nobody plays

    Derived derived;
};

// ---- The players (NET-6, CHR-17) ----

// Whether a character is a player's.
inline bool is_player(const World& world, Id id) {
    if (id == kNone) return false;
    for (const Player& p : world.players) {
        if (p.character == id) return true;
    }
    return false;
}
// What the world keeps for a player; null for anyone else.
inline const Player* player_of(const World& world, Id id) {
    if (id == kNone) return nullptr;
    for (const Player& p : world.players) {
        if (p.character == id) return &p;
    }
    return nullptr;
}
inline Player* player_of(World& world, Id id) { return const_cast<Player*>(player_of(static_cast<const World&>(world), id)); }
inline const Player kNoPlayer{};
// The same to read, for a function that's told which player it's for: as for one who's done nothing if that's nobody.
inline const Player& kept(const World& world, Id player) {
    const Player* p = player_of(world, player);
    return p ? *p : kNoPlayer;
}
// And to change. It has to be a player.
inline Player& kept_mut(World& world, Id player) { return *player_of(world, player); }

// The first player, for everything that doesn't yet say which player it means. Each use of these three is a place that takes it
// for granted there's one (NET-6), and is to be given the player it's about.
// Their character; kNone in a world nobody plays.
inline Id the_player(const World& world) { return world.players.empty() ? kNone : world.players.front().character; }
// What's kept for them, to read; as for a player who's done nothing in a world nobody plays.
inline const Player& lone(const World& world) { return world.players.empty() ? kNoPlayer : world.players.front(); }
// And to change. There has to be one.
inline Player& lone_mut(World& world) { return world.players.front(); }

// Generates a world (GEN) and schedules its cadences. Doesn't run the warm-up
// (GEN-10); the runner does that.
World new_world(const Config& config, std::uint64_t seed);

// Recomputes world.derived from the map and config.
void rebuild_derived(World& world);

// Runs every event due in [now, now + dt), in (time, phase, seq) order, then sets now to
// now + dt (TIM-2). Splitting an interval into smaller advances gives the same result.
void advance(World& world, Time dt, Observer* observer = nullptr);

}  // namespace lattice
