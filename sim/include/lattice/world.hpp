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
    Id player = kNone;  // the player's character, if there is one (CHR-17, stage.hpp)
    double scrap = 0;   // tons of parts they have off pirates' wrecks, to sell where they next land (MIL-31)
    double prowess = 0; // the combat power of all the ships they've destroyed, tournaments' too (CHR-23)
    std::vector<Refit> refits;  // of their ships (MIL-37), in the order of Character::ships; a ship past the end is as built
    Order order;            // what their lord asks of them (CHR-22),
    Time ordered = kNever;  // and when the last such matter was closed
    bool seeks_seat = false;  // they've let it be known that they'd take a planet (CHR-24),
    Fall fall;                // and the last one they lost
    Council council;          // what they've said as a lord or a leader (CHR-24, CHR-25)

    Derived derived;
};

// Generates a world (GEN) and schedules its cadences. Doesn't run the warm-up
// (GEN-10); the runner does that.
World new_world(const Config& config, std::uint64_t seed);

// Recomputes world.derived from the map and config.
void rebuild_derived(World& world);

// Runs every event due in [now, now + dt), in (time, phase, seq) order, then sets now to
// now + dt (TIM-2). Splitting an interval into smaller advances gives the same result.
void advance(World& world, Time dt, Observer* observer = nullptr);

}  // namespace lattice
