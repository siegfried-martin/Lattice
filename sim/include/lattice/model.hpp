#pragma once

#include <array>
#include <cstdint>
#include <string>
#include <vector>

#include "lattice/fields.hpp"
#include "lattice/goods.hpp"
#include "lattice/time.hpp"

// The records the simulation stores (docs/spec/sim/model.md). Records live in vectors
// and refer to each other by index (ARC-2). Each record's fields() lists what a save
// holds; a change to any of them changes the save layout, so bump kSaveVersion.
//
// Positions are in sector widths: neighbouring sector centres are 1 apart.

namespace lattice {

using Id = std::int32_t;
inline constexpr Id kNone = -1;
// The pirate faction (PIR-1): one collective, with no root, as a faction id.
inline constexpr Id kPirates = -2;

// ---- Static world data (MOD-1), generated once (GEN) ----

struct Sector {
    std::int32_t col = 0, row = 0;  // offset coordinates; odd rows shift half a sector east
    double x = 0, y = 0;            // centre
    Id region = kNone;
    Id system = kNone;  // at most one system per sector
};
template <class Ar, record_of<Sector> S>
void fields(Ar& ar, S& s) {
    ar(s.col, s.row, s.x, s.y, s.region, s.system);
}

// A culture region (WLD-16, GEN-2). Its index is its culture.
struct Region {
    Id seed_sector = kNone;
    std::array<double, kLawfulGoodCount> weights{};  // production weights (GEN-6)
    std::array<bool, kLawfulGoodCount> home{};       // the regional luxuries it's home to
    double pop_scale = 1;
};
template <class Ar, record_of<Region> R>
void fields(Ar& ar, R& r) {
    ar(r.seed_sector, r.weights, r.home, r.pop_scale);
}

// What a system was placed as (WLD-23, WLD-24).
enum class Site : std::uint8_t { Ordinary, Enclave, Lode, Remote };

// One to four planets in a sector, plus their moons (WLD-4, GEN-3).
struct System {
    Id sector = kNone;
    double x = 0, y = 0;
    bool fringe = false;  // off the network (WLD-6)
    std::vector<Id> planets{};
    Site site = Site::Ordinary;
    Id enclave = kNone;  // which one it's part of, or whose lode it is (WLD-23)
};
template <class Ar, record_of<System> S>
void fields(Ar& ar, S& s) {
    ar(s.sector, s.x, s.y, s.fringe, s.planets, s.site, s.enclave);
}

// Planets sharing one Lattice entrance and exit (WLD-4).
struct Group {
    Id system = kNone;
    std::vector<Id> planets{};
    Id holder = kNone;  // holds the gates, fixed forever (WLD-5, GEN-5)
    Id node = kNone;    // its interchange, or none off the network
    std::vector<Id> lanes{};  // those of its planets with a boost lane to it (WLD-9)
};
template <class Ar, record_of<Group> G>
void fields(Ar& ar, G& g) {
    ar(g.system, g.planets, g.holder, g.node, g.lanes);
}

// A rest stop is an exit where nobody lives, with fuel (WLD-7); a bend is only where a road turns. The simulation's own
// people don't get on or off at either (GEN-4). A mouth is on no road: it's the far end of the lane to a planet off the
// Lattice (WLD-26), kept here since lanes end at nodes.
enum class NodeKind : std::uint8_t { Interchange = 0, Junction = 1, Rest = 2, Bend = 3, Mouth = 4 };

struct LatticeNode {
    NodeKind kind = NodeKind::Interchange;
    double x = 0, y = 0;
    Id group = kNone;  // the group an interchange serves
    std::vector<Id> edges{};
    Id planet = kNone;  // the one a mouth's lane goes to
};
template <class Ar, record_of<LatticeNode> N>
void fields(Ar& ar, N& n) {
    ar(n.kind, n.x, n.y, n.group, n.edges, n.planet);
}

struct LatticeEdge {
    Id a = kNone, b = kNone;
    double length = 0;  // sector widths; a junction's link to its interchange is 0
};
template <class Ar, record_of<LatticeEdge> E>
void fields(Ar& ar, E& e) {
    ar(e.a, e.b, e.length);
}

// Open to everyone, a short fixed time (WLD-11, TIM-4).
struct HopLane {
    Id a = kNone, b = kNone;  // planets
    double length = 0;
};
template <class Ar, record_of<HopLane> H>
void fields(Ar& ar, H& h) {
    ar(h.a, h.b, h.length);
}

// The Trade Authority's thirteen ships (CHR-12, MIL-30), which everyone can buy, and then each culture's own (MIL-34). Everyone starts
// in a shuttle. A merchant goes on to a heavy shuttle, then haulers or freighters; a warrior by scouts or by fighters to the
// warship, and the capital ship. Append only.
enum class ShipClass : std::uint8_t {
    Shuttle = 0, HeavyShuttle, LatticeShuttle, Hauler, HeavyHauler, Freighter, HeavyFreighter, Scout, AdvancedScout, Fighter, Gunboat, Warship, Capital,
    Piglet, Warthog, SmaxianScout, Destroyer, WarBoar, Cruiser, BattleCommand,  // Smaxian
    WeaponMaster, SiegeMaster, Battleship,                                      // Traxian
    Wasp, Hornet, Mantis, Dragonfly, LightCarrier, HeavyCarrier, Caterpillar,   // Flaxian
};
inline constexpr int kShipClassCount = 30;
inline constexpr int kCommonShipCount = 13;  // the Authority's, which come first

// Whose a ship is (WLD-16, MIL-34): the Authority's are sold everywhere, a culture's only on its own planets.
enum class ShipCulture : std::uint8_t { Common = 0, Smaxian, Traxian, Flaxian };
inline constexpr int kShipCultureCount = 3;  // without the common one

// What a class is, whatever its figures (Config::Ship::classes).
struct ShipKind {
    std::int8_t cargo = 0;  // a merchant's ship: its tier, 1 to 3; 0 for the rest
    std::int8_t war = 0;    // a warrior's: its step, 1 to 4
    bool drive = false;     // rides the Lattice (TRD-18)
    ShipCulture culture = ShipCulture::Common;
    ShipClass as = ShipClass::Shuttle;  // the Authority's ship whose place it takes on the way up; its own, for the Authority's
};
inline constexpr std::array<ShipKind, kShipClassCount> kShipKinds = {{
    {0, 0, false, ShipCulture::Common, ShipClass::Shuttle},
    {1, 0, false, ShipCulture::Common, ShipClass::HeavyShuttle},
    {1, 0, true, ShipCulture::Common, ShipClass::LatticeShuttle},
    {2, 0, false, ShipCulture::Common, ShipClass::Hauler},
    {3, 0, false, ShipCulture::Common, ShipClass::HeavyHauler},
    {2, 0, true, ShipCulture::Common, ShipClass::Freighter},
    {3, 0, true, ShipCulture::Common, ShipClass::HeavyFreighter},
    {0, 1, true, ShipCulture::Common, ShipClass::Scout},
    {0, 2, true, ShipCulture::Common, ShipClass::AdvancedScout},
    {0, 1, false, ShipCulture::Common, ShipClass::Fighter},
    {0, 2, false, ShipCulture::Common, ShipClass::Gunboat},
    {0, 3, true, ShipCulture::Common, ShipClass::Warship},
    {0, 4, true, ShipCulture::Common, ShipClass::Capital},
    {0, 1, false, ShipCulture::Smaxian, ShipClass::Fighter},        // piglet
    {0, 2, false, ShipCulture::Smaxian, ShipClass::Gunboat},        // warthog
    {0, 1, true, ShipCulture::Smaxian, ShipClass::Scout},           // Smaxian scout
    {0, 2, true, ShipCulture::Smaxian, ShipClass::AdvancedScout},   // destroyer
    {0, 3, true, ShipCulture::Smaxian, ShipClass::Warship},         // war boar
    {0, 3, true, ShipCulture::Smaxian, ShipClass::Warship},         // cruiser
    {0, 4, true, ShipCulture::Smaxian, ShipClass::Capital},         // battle command
    {0, 2, false, ShipCulture::Traxian, ShipClass::Gunboat},        // weapon master
    {0, 2, false, ShipCulture::Traxian, ShipClass::Gunboat},        // siege master
    {0, 4, true, ShipCulture::Traxian, ShipClass::Capital},         // battleship
    {0, 1, false, ShipCulture::Flaxian, ShipClass::Fighter},        // wasp
    {0, 1, false, ShipCulture::Flaxian, ShipClass::Fighter},        // hornet
    {0, 2, false, ShipCulture::Flaxian, ShipClass::Gunboat},        // mantis
    {0, 3, true, ShipCulture::Flaxian, ShipClass::Warship},         // dragonfly
    {0, 4, true, ShipCulture::Flaxian, ShipClass::Capital},         // light carrier
    {0, 4, true, ShipCulture::Flaxian, ShipClass::Capital},         // heavy carrier
    {1, 0, true, ShipCulture::Flaxian, ShipClass::LatticeShuttle},  // caterpillar
}};
constexpr const ShipKind& kind_of(ShipClass c) { return kShipKinds[static_cast<std::size_t>(c)]; }
// The Authority's ship a class stands for (MIL-34): a piglet is a fighter to anyone working out what comes next.
constexpr ShipClass like(ShipClass c) { return kind_of(c).as; }
constexpr bool shuttle(ShipClass c) { return like(c) == ShipClass::Shuttle || like(c) == ShipClass::HeavyShuttle || like(c) == ShipClass::LatticeShuttle; }

struct ShipVariant {
    Id culture = kNone;
    ShipClass cls = ShipClass::Shuttle;
    double combat = 0;        // combat power (CHR-12), what's in its bay included
    double cargo = 0;         // trade power: tons of cargo
    double speed = 0;         // open space, sector widths per day
    double price = 0;
    bool lattice_drive = true;
};
template <class Ar, record_of<ShipVariant> V>
void fields(Ar& ar, V& v) {
    ar(v.culture, v.cls, v.combat, v.cargo, v.speed, v.price, v.lattice_drive);
}

struct Map {
    std::int32_t width = 0, height = 0;
    std::vector<Sector> sectors;  // index = row * width + col
    std::vector<Region> regions;
    std::vector<System> systems;
    std::vector<Group> groups;
    std::vector<LatticeNode> nodes;
    std::vector<LatticeEdge> edges;
    std::vector<HopLane> hop_lanes;
    std::vector<Id> seats;  // seats of power (GEN-8): planets
    std::vector<ShipVariant> variants;  // index: region x classes + class (ships::variant)
};
template <class Ar, record_of<Map> M>
void fields(Ar& ar, M& m) {
    ar(m.width, m.height, m.sectors, m.regions, m.systems, m.groups, m.nodes, m.edges, m.hop_lanes, m.seats,
       m.variants);
}

// What one character is owed or has earned: a bounty tally with a root (MIL-18), or its
// combat power x days in a siege (MIL-19).
struct Owed {
    Id character = kNone;
    double amount = 0;
};
template <class Ar, record_of<Owed> O>
void fields(Ar& ar, O& o) {
    ar(o.character, o.amount);
}

// ---- Planet (MOD-2) ----

// What a planet builds, one at a time, in levels (PRD-21). Append only.
enum class Project : std::uint8_t { Stations = 0, Planetary = 1, Industry = 2, Works = 3, Capability = 4, House = 5, Constabulary = 6, None = 7 };
inline constexpr int kProjectCount = 7;

struct Planet {
    // Static (GEN).
    Id sector = kNone, region = kNone, system = kNone, group = kNone;
    Id moon_of = kNone;
    double x = 0, y = 0;
    bool fringe = false;
    std::array<Good, 3> makes{};  // its three distinct lawful specialities (PRD-7, GEN-6)
    std::array<Tier, 3> tiers{};  // high, medium, low in some order
    Role role = Role::Extractor;  // its tier of the supply chain (PRD-17)

    // The population (PRD-2 to PRD-5, SYS-1). Population is in thousands.
    double population = 0;
    double happiness = 0;
    double productivity = 0;
    double growth_factor = 1;   // PRD-3; from the governor's risk tolerance, or the steward's (FAC-16)
    double contraband_avg = 0;  // C in SYS-1
    double order = 1;           // how well it holds together, 0 to 1: production is multiplied by it (PRD-22)

    // The market (SYS-3) and production (SYS-2).
    std::array<double, kGoodCount> stock{};
    std::array<double, kGoodCount> labour{};     // share per good; sums to 1 (PRD-9)
    // A refiner's or manufacturer's skill above prod.eff_floor in each good of its tier,
    // a fixed budget that follows its labour (PRD-16, supply-chain round part 3).
    std::array<double, kGoodCount> skill{};
    std::array<std::int8_t, kGoodCount> shift{};  // from active events: -1 per bumper, +1 per drought (SYS-4)
    std::int32_t festivals = 0;           // active festivals (SYS-4)

    // Money (SYS-5).
    // Two purses (ECO-17), neither ever below zero (ECO-19).
    double treasury = 0;      // the governor's
    double citizens = 0;      // the people's, who own the stock too
    double value_avg = 0, levy_avg = 0;  // a day: the value they add and the tax on it, averaged over a payment period
    double tax_rate = 0;      // ECO-3
    double levy_rate = 0;     // the production tax (ECO-18): econ.levy, unless the player governs it (CHR-24)
    double income_avg = 0;    // daily income (receipts), averaged over a payment period
    double income_today = 0;  // since the planet's last day
    double net_avg = 0;       // daily receipts less goods paid for, bought or made (OPN-39), averaged likewise
    double net_today = 0;

    // Politics (FAC-1, FAC-2).
    Id governor = kNone;  // character
    // What the player has told its steward to keep to, while they govern it (CHR-24): whether to leave the commanders to
    // them, and what to build, in order.
    bool by_hand = false;
    std::vector<Project> plan{};
    Id liege = kNone;     // the planet whose governor this one's governor is sworn to; none for a root
    std::vector<Id> missions{};  // mission board (MOD-9): open missions posted here
    double tribute_rate = 0;     // set by its liege (FAC-6)
    // Taxes are settled daily (FAC-6, FAC-21, tax round): what came in since the last
    // settlement, and a loss carried until income covers it.
    double own_today = 0;        // own net income since its last settlement (sales and tax, less goods paid for)
    double tribute_in_today = 0; // tribute received since its last settlement
    double untaxed = 0;          // a loss carried forward, 0 or less
    // A month's worth, averaged daily over time.payment_days.
    double own_income = 0;       // own net income, before taxes
    double tribute_in = 0;       // tribute received
    double tribute_paid = 0;     // tribute paid to its liege
    double faction_paid = 0;     // faction tax paid
    double faction_rate = 0;     // as a root: the faction tax its members and itself pay (FAC-21)
    double faction_treasury = 0; // as a root: its faction's treasury, apart from the planet's own (FAC-23)
    Time low_since = kNever;     // its governor's opinion of the liege below fealty.defect_opinion since
    // Roles (FAC-16, FAC-17, MIL-20, SYS-22).
    Id steward = kNone;           // runs its steward's lines of the budget, and the planet while the governor is away
    double governor_stipend = 0;  // monthly: the budget's unit for the governor's own fleet, when funded
    Time vacant_since = kNever;   // its governor died then; the seat waits for a successor
    Time succession_at = kNever;  // when the chooser can name one (its liege's courier round trip)
    // War and fealty money (MIL-18, FAC-15, CHK-26).
    std::vector<Owed> bounties{};  // a root's bounties owed, by character
    double spy_budget = 0;         // what its spymaster has left this month for spy jobs (SYS-17)
    Time captured_at = kNever;     // when it was last captured (FAC-7, FAC-15)
    double shortfall = 0;          // the day's life-support shortfall, 0 to 1 (SYS-1)
    std::array<double, kGoodCount> export_worth{};  // PRD-10: the least it asks for a good it makes, from prices it knows elsewhere
    std::array<double, kLawfulGoodCount> guess{};   // INF-5, guess round: what every merchant supposes it pays, 0 not buying (merchant.guess_fetch)
    double relief_from = -1;       // on tribute relief: the rate to return to; -1 when not (FAC-15)
    Time relief_pending = kNever;  // a relief request's deadline, while one is out
    Time relief_needed = kNever;   // on relief: when it last passed a need test
    double month_military = 0;     // since its last payment: stipends, security, bounties and loan fees paid

    // Defence (MIL-5).
    double stations = 0;     // its stations' health now (MIL-5, siege round)
    double defence = 0;      // its planetary defences' health now (MIL-5; one layer, in combat power, before the siege round)
    Id siege = kNone;        // the siege it's under
    // Levels of its stations and of its planetary defences that a siege destroyed: they stay down until
    // a project repairs them (PRD-21, MIL-10). And the way from the planet to where that siege came in, radians.
    std::array<std::int32_t, 2> down{};
    double breach = 0;
    // Projects (PRD-21): the level of each, the one being built and its work so far in days
    // at the free rate, what its steward puts into it a month, and what new capabilities
    // have added to its efficiency in each good.
    std::array<std::int32_t, kProjectCount> levels{};
    Project project = Project::None;
    Good project_good = kGoodCount;
    double work = 0, project_budget = 0;
    // One put aside for repairs, with the work already in it.
    Project shelved = Project::None;
    Good shelved_good = kGoodCount;
    double shelved_work = 0;
    std::array<double, kGoodCount> trained{};
    double joy = 0;          // what its luxuries gave yesterday, before public works (PRD-20)
    std::int32_t charters = 0;  // its trading house's, open or under way (TRD-20)
    double house_yield = 1;  // what its charters brought against what was promised, averaged (TRD-20)
    double waiting = 0;      // of its people, thousands waiting at the port to leave (MSN-16)
    Id warned_army = kNone;  // the last army it raised the alarm about (MIL-11)

    // Piracy (PIR-3, ECO-13).
    bool pirate = false;
    double policing = 0;  // monthly spend on inspections (PIR-15): a sink
    double contraband_today = 0;  // contraband its population bought today (SYS-1, SYS-16)
    double habit = 0;             // how used to it they are, 0 to 1: a slow average of a full use (PRD-6)
    // Supply orders (MSN-15): units of each good ordered and not yet delivered or given up.
    std::array<double, kGoodCount> on_order{};
    // Parts (PRD-1, money round): what its security, shipyard and refills asked for
    // today, and its daily average, which sizes its parts reserve (SYS-3).
    double parts_today = 0, parts_use = 0;
    // Fuel ships bought here today and its average a day, which sizes the reserve (ECO-11).
    double fuel_today = 0, fuel_use = 0;
    Time tourney_at = 0;  // when it next holds a tournament the player can enter (CHR-23)
};
template <class Ar, record_of<Planet> P>
void fields(Ar& ar, P& p) {
    ar(p.sector, p.region, p.system, p.group, p.moon_of, p.x, p.y, p.fringe, p.makes, p.tiers, p.role);
    ar(p.population, p.happiness, p.productivity, p.growth_factor, p.contraband_avg, p.order);
    ar(p.stock, p.labour, p.skill, p.shift, p.festivals);
    ar(p.levy_rate, p.by_hand, p.plan);
    ar(p.treasury, p.tax_rate, p.income_avg, p.income_today, p.net_avg, p.net_today);
    ar(p.citizens, p.value_avg, p.levy_avg);
    ar(p.governor, p.liege, p.missions, p.tribute_rate, p.own_today, p.tribute_in_today, p.tribute_paid, p.low_since);
    ar(p.faction_rate, p.faction_treasury, p.faction_paid, p.untaxed, p.own_income, p.tribute_in);
    ar(p.steward, p.governor_stipend, p.vacant_since, p.succession_at);
    ar(p.bounties, p.captured_at, p.shortfall, p.relief_from, p.relief_pending, p.relief_needed, p.month_military);
    ar(p.stations, p.defence, p.siege, p.warned_army, p.down, p.breach, p.shelved, p.shelved_good, p.shelved_work);
    ar(p.levels, p.project, p.project_good, p.work, p.project_budget, p.trained, p.joy, p.charters, p.house_yield, p.waiting);
    ar(p.pirate, p.policing, p.contraband_today, p.habit);
    ar(p.on_order, p.parts_today, p.parts_use, p.fuel_today, p.fuel_use);
    ar(p.export_worth, p.guess);
    ar(p.spy_budget, p.tourney_at);
}

// ---- Relationships (REL-2, REL-3, SYS-10) ----

// What happened (REL-3). Append only.
enum class DeedKind : std::uint8_t {
    HelpSent = 0, HelpMissed = 1, PlanetGranted = 2, Patronage = 3, TaxHigh = 4, PassedOver = 5,
    CallAnswered = 6, CallRefused = 7, BorderHeld = 8, JobDone = 9, Attacked = 10, TaxLow = 11, Caught = 12,
    MissionFailed = 13, ReliefUsed = 14, ReliefGranted = 15, ReliefRefused = 16, ObjectiveDeclined = 17, BountyUnpaid = 18,
    FactionJob = 19,  // a job done for one of the faction's planets, to its root (REL-5)
    VoteLost = 20,     // the faction gave a planet its army took to another lord (FAC-18)
    Overruled = 21,    // the leader overruled a vote it was on the winning side of (FAC-19)
    KeptAtPeace = 22,  // a week at peace while it wanted war (FAC-19)
    Gift = 23,         // a gift arrived (REL-13)
    Rumour = 24,       // a made-up bad deed about a rival (REL-14)
    Slander = 25,      // a rumour traced to its sender (REL-14)
    PayMissed = 26,    // a stipend not paid in full, x the share missing (ECO-19)
    Forsworn = 27,     // a vassal left it: its lord's and its leader's (FAC-11)
};
inline constexpr int kDeedKindCount = 28;

struct Deed {
    DeedKind kind = DeedKind::JobDone;
    double amount = 0;
    Time time = 0;
};
template <class Ar, record_of<Deed> D>
void fields(Ar& ar, D& d) {
    ar(d.kind, d.amount, d.time);
}

// One character's opinion of another. The value drifts toward its resting point as
// time passes; it's brought up to date whenever it's read or moved (SYS-10).
struct Opinion {
    Id of = kNone;  // the character it's about
    double value = 0;
    Time updated = 0;
    std::vector<Deed> recent{};  // the last few, for the UI (REL-12)
};
template <class Ar, record_of<Opinion> O>
void fields(Ar& ar, O& o) {
    ar(o.of, o.value, o.updated, o.recent);
}

// ---- Facts (MOD-8, INF-2) ----

// What a character believes about one market: every lawful good's price and stock when
// it was observed. Landing at a market observes all of them at once (INF-3).
struct PriceFact {
    Id planet = kNone;
    Time time = 0;
    std::array<double, kLawfulGoodCount> price{};
    std::array<double, kLawfulGoodCount> stock{};
    std::uint32_t refuses = 0;  // bit g: the planet wasn't buying good g (its credit, ECO-8; or no reserve, SYS-3)
    double mood = 0;            // how happy its people looked (MSN-16)
    double level = 1;           // how dear life there is against base prices, as the price of its life support tells (PRD-10)
    std::uint32_t depot = 0;    // bit g: the Authority's depot there held some unsold, which only its board minds (MSN-7)
    // Contraband (PIR-21): at a pirate planet what it asks and how much it has, elsewhere what
    // the people pay and how much more they'd take.
    double street_price = 0, street = 0;
};
template <class Ar, record_of<PriceFact> F>
void fields(Ar& ar, F& f) {
    ar(f.planet, f.time, f.price, f.stock, f.refuses, f.depot, f.mood, f.level, f.street_price, f.street);
}

// The risk of a sector as last seen (INF-6, SYS-19).
struct RiskFact {
    Id sector = kNone;
    Time time = 0;
    double risk = 0;
};
template <class Ar, record_of<RiskFact> F>
void fields(Ar& ar, F& f) {
    ar(f.sector, f.time, f.risk);
}

// The state between two roots, a < b, as last heard (DIP-5).
struct DipFact {
    Id a = kNone, b = kNone;
    Time time = 0;
    std::uint8_t state = 0;  // a DipState
};
template <class Ar, record_of<DipFact> F>
void fields(Ar& ar, F& f) {
    ar(f.a, f.b, f.time, f.state);
}

// Whether a planet is a pirate planet, as last seen (MOD-8).
struct PirateFact {
    Id planet = kNone;
    Time time = 0;
    bool pirate = false;
};
template <class Ar, record_of<PirateFact> F>
void fields(Ar& ar, F& f) {
    ar(f.planet, f.time, f.pirate);
}

// An army seen (INF-3): where, when, and its intent (MIL-7).
struct Sighting {
    Id army = kNone;
    Time time = 0;
    double x = 0, y = 0;
    Id target = kNone;  // the planet it means to take
    Id faction = kNone; // whose army
    double power = 0;   // its combat power, as seen
};
template <class Ar, record_of<Sighting> F>
void fields(Ar& ar, F& f) {
    ar(f.army, f.time, f.x, f.y, f.target, f.faction, f.power);
}

// Whether a gate is blockaded, and by whom, as last heard (MIL-17).
struct GateFact {
    Id node = kNone;
    Time time = 0;
    Id captor = kNone;  // the planet whose army took it; none: open
};
template <class Ar, record_of<GateFact> F>
void fields(Ar& ar, F& f) {
    ar(f.node, f.time, f.captor);
}

// A character's information. Each list is sorted by its subject, so sharing is a merge of
// sorted lists keeping the newer of each (INF-4).
struct Facts {
    std::vector<PriceFact> prices{};
    std::vector<RiskFact> risks{};
    std::vector<DipFact> dips{};
    std::vector<Sighting> sightings{};
    std::vector<PirateFact> pirates{};
    std::vector<GateFact> gates{};
};
template <class Ar, record_of<Facts> F>
void fields(Ar& ar, F& f) {
    ar(f.prices, f.risks, f.dips, f.sightings, f.pirates, f.gates);
}

// ---- Character (MOD-3) ----

// How suspicious one faction (a root planet, or kAuthority) is of a character (INF-14).
// It fades toward 0; brought up to date when read or moved.
inline constexpr Id kAuthority = -3;
// One leg of a journey (TIM-4 to TIM-6). Append only.
// Boost: a gate's boost lane between its interchange and a planet of its group (WLD-9).
enum class LegKind : std::uint8_t { Space = 0, Lattice = 1, Hop = 2, Boost = 3 };

struct Leg {
    LegKind kind = LegKind::Space;
    double x0 = 0, y0 = 0, x1 = 0, y1 = 0;  // straight-line ends (the Lattice's are drawn by node)
    Time depart = 0, arrive = 0;           // depart is set when the leg starts
    Id to_planet = kNone;                  // where it ends: a planet, or
    Id to_node = kNone;                    // a Lattice node
    double lattice_length = 0;             // for fuel (SYS-21)
    Time wait = 0;                         // time held at the end (a raider or patrol on station)
    Id gate = kNone;                       // a part of this gate's boost lane (WLD-9): its ends, or the boost
};
template <class Ar, record_of<Leg> L>
void fields(Ar& ar, L& l) {
    ar(l.kind, l.x0, l.y0, l.x1, l.y1, l.depart, l.arrive, l.to_planet, l.to_node, l.lattice_length, l.wait, l.gate);
}

// What a character is doing now (CHR-2's short-term action). Append only.
enum class Activity : std::uint8_t {
    Idle = 0,
    Governing = 1,  // a governor stays at its planet
    Trading = 2,    // on a trip (SYS-7)
    Exploring = 3,  // moving to look at another market (TRD-4)
    Mission = 4,    // on a mission (SYS-8)
    Serving = 5,    // a sworn commander at its post (MIL-2)
    Army = 6,       // with an army, mustering or moving with it (MIL-7)
    Raiding = 7,    // sent to raid the enemy's trade (MIL-15)
    Escorting = 8,  // escorting a merchant (TRD-8)
    Patrolling = 9, // on a security mission (MIL-5)
    Renouncing = 10, // broke, on its way to a pirate planet to join it (PIR-4)
    Spying = 11,     // a spy, on its rounds (INF-13)
    Stewarding = 12, // a steward, docked at its planet or on its way there (FAC-16)
};
inline constexpr int kActivityCount = 13;

// The kinds of mission and skill (CHR-10). Append only.
// Skills are the first six; Security missions count toward the escort skill.
enum class MissionKind : std::uint8_t {
    Courier = 0, Scout = 1, Trade = 2, Escort = 3, Command = 4, Smuggle = 5, Security = 6, LegalGoods = 7,
    Passenger = 8,  // MSN-13
    Order = 9,      // MSN-15: a courier carrying a supply order to a producer
    Supply = 10,    // MSN-15: the order's delivery, bought at the producer
    Spy = 11,       // MSN-11: land on an enemy planet and come back with what it saw
    CopyData = 12,  // MSN-11: land, copy the planet's information, and bring it back
    Haul = 13,      // MSN-7: the Trade Authority's own load, carried for a fixed fee
    Hunt = 14,      // MSN-10: a bounty on spawned pirates in a sector
    Charter = 15,   // TRD-20: a trading house's trip, out and back with its treasury's cargo
    Enlist = 16,    // MIL-28, MSN-17: the player's time with an armada, or guarding a planet, paid by the day
};
inline constexpr int kSkillCount = 6;
constexpr std::size_t skill_of(MissionKind k) {
    if (k == MissionKind::Security || k == MissionKind::Hunt || k == MissionKind::Enlist) return static_cast<std::size_t>(MissionKind::Escort);
    if (k == MissionKind::LegalGoods) return static_cast<std::size_t>(MissionKind::Trade);
    if (k == MissionKind::Passenger || k == MissionKind::Order) return static_cast<std::size_t>(MissionKind::Courier);
    if (k == MissionKind::Supply || k == MissionKind::Haul || k == MissionKind::Charter) return static_cast<std::size_t>(MissionKind::Trade);
    if (k == MissionKind::Spy || k == MissionKind::CopyData) return static_cast<std::size_t>(MissionKind::Smuggle);  // the smuggler turned good
    return static_cast<std::size_t>(k);
}

// One stop of a merchant's planned trip: sell what's aboard, then buy `buy` (or
// nothing) for the next stop.
struct TripStop {
    Id planet = kNone;
    Good buy = kGoodCount;  // kGoodCount: buy nothing
};
template <class Ar, record_of<TripStop> T>
void fields(Ar& ar, T& t) {
    ar(t.planet, t.buy);
}

// What the player has changed about one of their ships (MIL-37): what's on its mounts, which is the game's to read and the
// simulation's to keep.
struct Refit {
    Id variant = kNone;   // the ship it's on; kNone for one as its yard built it
    std::string parts{};  // "" as built
    double worth = 0;     // what the change adds to, or takes off, what a yard gives for the ship
    std::string wear{};   // how worn its weapons are (MIL-40), as the game wrote it; "" as new. A ship with only this is still as built
};
template <class Ar, record_of<Refit> T>
void fields(Ar& ar, T& t) {
    ar(t.variant, t.parts, t.worth, t.wear);
}

struct Character {
    std::string name;
    Id culture = kNone;
    bool alive = true;
    double risk = 0.5;  // risk tolerance, 0-1 (CHR-4)
    double wealth = 0;  // credits (CHR-8)
    std::vector<Id> ships{};  // variants; the first is the flagship
    Time born = 0;

    // Where it is. At a planet, or travelling a route of legs.
    Id planet = kNone;       // the planet it's at, or none while travelling
    Id last_planet = kNone;  // where it last landed (and refuelled)
    std::vector<Leg> route{};
    std::int32_t leg = 0;    // the leg in progress
    std::uint32_t travel_seq = 0;  // bumped on every new route, to drop stale arrivals

    // Work.
    Activity activity = Activity::Idle;
    std::vector<Opinion> opinions{};  // sorted by who it's about (REL-2)
    double authority_opinion = 0;     // the Trade Authority's opinion of it: its standing (FAC-14)
    Id governs = kNone;                    // the planet it governs (FAC-1)
    std::vector<Id> contracts{};           // MOD-4
    Id mission = kNone;                    // the mission it's on
    std::array<double, kSkillCount> skills{};  // by MissionKind (CHR-10)
    double reputation = 0;                 // REL-7
    std::int64_t missions_done = 0;

    // Trade.
    Good cargo_good = kGoodCount;  // kGoodCount: empty
    double cargo_qty = 0;
    double cargo_cost = 0;         // what it paid, for the trip's profit
    std::vector<TripStop> trip{};  // remaining stops
    double trip_profit = 0;        // so far on this trip
    Time trip_start = 0;

    // Spending (SYS-8): what has paid recently, as running averages per day.
    double earned_cargo = 0;   // trade and courier work
    double earned_combat = 0;  // scout, escort and command work
    double career_cargo = 0;   // lifetime trade and courier earnings: its merchant record (CHR-16)

    Facts facts;
    Time last_meet = -kDay;  // last fact merge in open space (SYS-15)
    Time last_seen = -kDay;  // a spy's last exposure to an enemy ship in open space (SYS-17)
    Time idle_since = 0;
    Time broke_since = kNever;  // unable to pay its way since (PIR-4, ECO-19); kNever when it can
    std::uint32_t wake_seq = 0;  // only the latest scheduled decision runs
    Time salary_checked = -kDay * 365;  // last weighed a merchant salary (SYS-9)
    Id army = kNone;    // the army it serves in
    Id battle = kNone;  // the battle it's fighting
    Time paused_at = kNever;  // a battle stopped it mid-leg
    Id escort = kNone;     // the escort it hired for this trip (TRD-8)
    Id escorting = kNone;  // the merchant it escorts
    double escort_worth = 0;  // what escorts cost it, or would have, over about a month (TRD-19)
    bool pirate = false;   // a full pirate (PIR-11)
    double pirate_relation = -50;  // the pirate faction's opinion of it (PIR-9)
    Time pirate_relation_at = 0;   // when it last changed (it fades toward rest)
    Id renounce_to = kNone;        // the pirate planet it's heading for (PIR-4)
    Time last_engaged = kNever;    // its last fight in open space
    Time tribute_until = 0;        // it has paid pirates to leave it alone until then (PIR-25)
    double suspicion = 0;          // this trip's, against stealth (INF-14, SYS-17)
    double stealth = 0;            // grows with exposures survived (INF-14)
    Id flagged = kNone;            // a caught spy: hostile to this faction until it lands unexposed
    Id offer = kNone;              // a pirate run it was offered on contact (PIR-13)
    Id stewards = kNone;           // the planet it stewards (FAC-16)
    std::uint8_t path = 0;         // what it mostly earned from before its post (CHK-27): an EarnPath
    double munitions = 0;          // the refill it owes since its last battle, paid on landing (MIL-4)
    double cover = 0;              // insurance its ships carry, paid out as they're lost (CHR-21)
    Time errand_wait = kNever;     // the idle_since its errand patience was drawn for (MSN-14)
    Time errand_at = kNever;       // when that wait runs out
    std::int32_t bankruptcies = 0; // times it has gone bankrupt (CHR-16)
    double peak_worth = 0;         // the most its credits and fleet have been worth since its last fall (PIR-17)
    double outfit = 0;             // on the way to turn pirate after a fall: the fleet its haven will give it (PIR-17)
    Id haven = kNone;              // a pirate's home pirate planet (PIR-18)
    std::vector<Id> known_fleet{}; // the fleet a pirate is known by, given back free at its haven (PIR-18)
    bool carrier = false;          // has signed on with the Trade Authority's board, and reports to it (MSN-7)
    Time refit_at = kNever;        // when the ship being built for a beaten pirate is ready (PIR-18)
    Id building = kNone;           // and which it is, paid for already
    Time weighed = kNever;         // last weighed a hauler while saving for a hull with a drive (SYS-8)
    Time campaign_after = 0;       // it looks for a target to raise an armada against no sooner than this (MIL-28)
    std::vector<Id> prize_hulls{}; // cargo ships taken as prizes, broken up at the next port (SYS-14, escape round)
    bool staged = false;           // the rendered game is flying it, in a fight with the player (ARC-13)
};
template <class Ar, record_of<Character> C>
void fields(Ar& ar, C& c) {
    ar(c.name, c.culture, c.alive, c.risk, c.wealth, c.ships, c.born);
    ar(c.planet, c.last_planet, c.route, c.leg, c.travel_seq);
    ar(c.activity, c.opinions, c.authority_opinion, c.governs, c.contracts, c.mission, c.skills, c.reputation,
       c.missions_done);
    ar(c.cargo_good, c.cargo_qty, c.cargo_cost, c.trip, c.trip_profit, c.trip_start);
    ar(c.earned_cargo, c.earned_combat, c.facts, c.last_meet, c.last_seen, c.idle_since, c.broke_since, c.wake_seq, c.salary_checked, c.army, c.battle,
       c.paused_at, c.escort, c.escorting, c.escort_worth, c.pirate, c.pirate_relation, c.pirate_relation_at, c.renounce_to,
       c.last_engaged, c.tribute_until, c.suspicion, c.stealth, c.flagged, c.offer, c.stewards, c.path, c.munitions, c.cover);
    ar(c.career_cargo, c.errand_wait, c.errand_at, c.bankruptcies, c.peak_worth, c.outfit);
    ar(c.haven, c.known_fleet, c.refit_at, c.building, c.carrier, c.weighed, c.campaign_after, c.prize_hulls, c.staged);
}

// ---- Contract (MOD-4, REL-8) ----

// Append only.
enum class ContractKind : std::uint8_t {
    Fealty = 0, Service = 1, MerchantSalary = 2, Escort = 3, Courier = 4, Scout = 5, Security = 6, Mercenary = 7,
    PirateHire = 8, Spy = 9,  // a spy's contract is secret (SYS-17)
    Steward = 10,             // a governor's steward (FAC-16)
};

struct Contract {
    ContractKind kind = ContractKind::Courier;
    Id employer = kNone, employee = kNone;  // characters
    double pay = 0;      // per period, or on completion when period is 0
    Time period = 0;
    Id mission = kNone;  // the mission it carries out
    Time start = 0;
    bool alive = true;
    Id loan = kNone;  // lent: its employer is the borrower until the loan ends (MIL-3)
    std::int32_t missed = 0;  // paydays in a row not paid in full (ECO-19)
    double bonus = 0;  // the signing bonus the player had, to give back a share of if they leave early (CHR-22)
};
template <class Ar, record_of<Contract> C>
void fields(Ar& ar, C& c) {
    ar(c.kind, c.employer, c.employee, c.pay, c.period, c.mission, c.start, c.alive, c.loan, c.missed, c.bonus);
}

// What the player's lord asks of them just now (CHR-22): to join an army, or to come to a besieged planet's help.
struct Order {
    Id army = kNone, planet = kNone;
    Time given = kNever;  // kNever: there's none
    Time until = kNever;  // they have until then to answer, or having said they'd come, to be there
    bool taken = false;
};
template <class Ar, record_of<Order> O>
void fields(Ar& ar, O& o) {
    ar(o.army, o.planet, o.given, o.until, o.taken);
}

// The planet the player last lost, and how (CHR-24).
struct Fall {
    enum How : std::uint8_t { None = 0, Captured = 1, Revolt = 2 };
    Id planet = kNone;
    How how = None;
    Time when = kNever;
};
template <class Ar, record_of<Fall> F>
void fields(Ar& ar, F& f) {
    ar(f.planet, f.how, f.when);
}

// What the player has a say in as a lord (CHR-24) or a faction's leader (CHR-25), and what they've said. It starts again
// with each planet, and stands while they're away.
enum class PeaceOrders : std::uint8_t { None = 0, IfPaid = 1, Any = 2 };
struct Council {
    // How the last vote on a war with a faction went, weekly (DIP-4), and the player's own.
    struct Vote {
        Id root = kNone;
        double support = 0;         // in dip.declare_threshold: above 1 it's for war
        bool held = false;          // whether there has been one
        std::int32_t stand = 0;     // 1 for, -1 against, 0 they leave it to the others
        Time wanted = kNever;       // since when their lords have been waiting for their leader's word on it
    };
    std::vector<Vote> votes{};
    Id backs = kNone;  // the lord's planet they'd see get what's taken (FAC-18)
    PeaceOrders peace = PeaceOrders::IfPaid;  // what their steward may agree to
};
template <class Ar, record_of<Council::Vote> V>
void fields(Ar& ar, V& v) {
    ar(v.root, v.support, v.held, v.stand, v.wanted);
}
template <class Ar, record_of<Council> C>
void fields(Ar& ar, C& c) {
    ar(c.votes, c.backs, c.peace);
}

// A player (NET-6): their character, who's one more like any other (CHR-17), and what the world keeps for them alone.
struct Player {
    Id character = kNone;
    double scrap = 0;    // tons of parts they have off pirates' wrecks, to sell where they next land (MIL-31)
    double prowess = 0;  // the combat power of all the ships they've destroyed, tournaments' too (CHR-23)
    std::vector<Refit> refits{};  // of their ships (MIL-37), in the order of Character::ships; a ship past the end is as built
    Order order{};            // what their lord asks of them (CHR-22),
    Time ordered = kNever;    // and when the last such matter was closed
    bool seeks_seat = false;  // they've let it be known that they'd take a planet (CHR-24),
    Fall fall{};              // and the last one they lost
    Council council{};        // what they've said as a lord or a leader (CHR-24, CHR-25)
};
template <class Ar, record_of<Player> P>
void fields(Ar& ar, P& p) {
    ar(p.character, p.scrap, p.prowess, p.refits, p.order, p.ordered, p.seeks_seat, p.fall, p.council);
}

// ---- Loan (MIL-3, MIL-11, REL-8) ----

// A contract between two governors' planets that moves service contracts' employer to the
// borrower for a purpose (an army) or loan.max_days, whichever ends first (INF-16).
struct Loan {
    Id lender = kNone, borrower = kNone;  // planets
    Id army = kNone;                      // its purpose
    std::vector<Id> contracts{};          // the service contracts lent
    double fee = 0;
    Time start = 0;
    bool relief = false;   // a vassal borrowing its liege's commanders (MIL-11)
    bool alive = true;
};
template <class Ar, record_of<Loan> L>
void fields(Ar& ar, L& l) {
    ar(l.lender, l.borrower, l.army, l.contracts, l.fee, l.start, l.relief, l.alive);
}

// ---- Mission (MOD-9) ----

enum class MissionLevel : std::uint8_t { Planet = 0, Faction = 1 };
// Append only.
enum class MissionState : std::uint8_t { Open = 0, Taken = 1, Done = 2, Expired = 3, Failed = 4 };

struct Mission {
    MissionKind kind = MissionKind::Courier;
    MissionLevel level = MissionLevel::Planet;
    Id poster = kNone;  // governor (character)
    Id at = kNone;      // planet where it's posted
    Id target = kNone;  // planet
    double base_pay = 0;  // a haul's: what the Authority's prices said it would fetch (MSN-7)
    double min_combat = 0, min_cargo = 0;  // requirements
    Time posted = 0, expires = 0;
    MissionState state = MissionState::Open;
    Id taker = kNone;
    double pay = 0;     // agreed when taken (it grows while open)
    bool outbound = true;  // a round trip's first half
    bool sortie = false;   // out and back without landing (war scouting, patrols)
    bool authority = false;  // paid by the Trade Authority (FAC-14)
    Good good = kGoodCount;  // a pirate run's cargo (SYS-16)
    double qty = 0;
    Facts packet{};     // what a courier or scout carries
    Time deadline = kNever;  // set when taken (MSN-3)
    Time taken = kNever;
    double unit = 0;         // a supply order's price a unit, fixed when ordered (MSN-15); what a haul's load cost a unit (MSN-7); what a hunted fleet's ships cost (PIR-23)
    // A bounty on spawned pirates (MSN-10): where, how many, and each one's power.
    Id sector = kNone;
    std::int64_t kills = 0;
    double power = 0;        // a haul's: how stale its quote was, 1 and up (MSN-7)
    bool named = false;      // one named pirate
    bool alarm = false;      // a patrol to clear the planet's dark gate (WLD-9)
    Id sector2 = kNone;      // a border scout's second sector to sweep; its first is `sector` (INF-9)
    // A charter's return load (TRD-20), and the money aboard: the treasury's, or the migrants' own (MSN-16).
    Good back = kGoodCount;
    double back_qty = 0, purse = 0;
    double spent = 0;        // what a charter's treasury has put in
    double promised = 0;     // what its steward expected back over that, before the fee
    double unit_fee = 0;     // its fee when planned, before waiting raised it
    std::int32_t stops = 0;  // markets it has tried to sell at
    Id quarry = kNone;       // a real pirate hunted down (PIR-23), and whether its fleet is destroyed
    bool caught = false;
    double dealt = 0;        // what the ships of it that its hunters destroyed cost
    double progress = 0;     // the player's, on screen (CHR-17): kills, days on station, or sectors swept
    // Where the player last heard the fleet they're hunting was, and when, and the planet if it was in port (PIR-23).
    double seen_x = 0, seen_y = 0;
    Time seen = kNever;
    Id seen_at = kNone;
    // The army the player has signed on with (Enlist). `seen` is then when they were last with it, `progress` the days
    // they've been paid for, and `dealt` what they were paid.
    Id army = kNone;
};
template <class Ar, record_of<Mission> M>
void fields(Ar& ar, M& m) {
    ar(m.kind, m.level, m.poster, m.at, m.target, m.base_pay, m.min_combat, m.min_cargo, m.posted, m.expires);
    ar(m.state, m.taker, m.pay, m.outbound, m.sortie, m.authority, m.good, m.qty, m.packet, m.deadline);
    ar(m.unit, m.sector, m.kills, m.power, m.named, m.alarm, m.sector2, m.back, m.back_qty, m.purse, m.spent, m.promised, m.unit_fee, m.stops, m.quarry, m.caught, m.dealt, m.progress, m.taken);
    ar(m.seen_x, m.seen_y, m.seen, m.seen_at, m.army);
}

// ---- An automated courier run (INF-8, SYS-15) ----

// A scheduled transit on the Lattice, not a simulated ship: the facts both ways are
// what it carries.
struct CourierRun {
    Id from = kNone, to = kNone;  // planets: the liege's and the vassal's
    bool returning = false;
    bool alive = true;
    Facts packet{};
};
template <class Ar, record_of<CourierRun> R>
void fields(Ar& ar, R& r) {
    ar(r.from, r.to, r.returning, r.alive, r.packet);
}

// ---- World event (MOD-10, SYS-4) ----

// Append only.
enum class WorldEventKind : std::uint8_t { Drought = 0, Bumper = 1, Festival = 2, RegionalDrought = 3 };

struct WorldEvent {
    WorldEventKind kind = WorldEventKind::Drought;
    Id region = kNone;        // regional events
    std::vector<Id> planets{};  // the planets it affects
    Good good = kFood;        // the good whose efficiency it shifts (not festivals)
    Time start = 0, end = 0;
    bool alive = true;
};
template <class Ar, record_of<WorldEvent> E>
void fields(Ar& ar, E& e) {
    ar(e.kind, e.region, e.planets, e.good, e.start, e.end, e.alive);
}

// Who issued a mission, for the ledger (MSN-4). Append only.
enum class Issuer : std::uint8_t { Governor = 0, Root = 1, Authority = 2, PiratePlanet = 3 };
inline constexpr int kIssuerCount = 4;

// What a character mostly earned from before it took a post (CHK-27). Append only.
enum class EarnPath : std::uint8_t { None = 0, Trade = 1, Combat = 2 };

// World totals kept for the money and goods checks (CHK-7). Cumulative.
struct Ledger {
    double money_created = 0;   // population spending, the only new money (ECO-1), and debts written off (ECO-13)
    double money_sunk = 0;      // operating costs and every other sink (ECO-5)
    double levy = 0;            // what citizens paid their treasuries (ECO-18)
    double costs_unpaid = 0, dues_unpaid = 0, stipends_unpaid = 0;  // bills a treasury couldn't meet (ECO-19)
    double upkeep_unpaid = 0, fuel_unpaid = 0;  // and characters' (ECO-19)
    std::int64_t unpaid_left = 0;  // commanders who left unpaid
    double osmosis_volume = 0;  // goods moved by osmosis
    double osmosis_margin = 0;  // the margin osmosis splits between its two planets; sunk until the money round
    std::array<double, kGoodCount> produced{};
    std::array<double, kGoodCount> consumed{};
    double money_spawned = 0;  // new characters' starting wealth (SYS-18)
    // Sinks by kind, each also counted in money_sunk.
    double running_costs = 0, fuel = 0, ships_bought = 0, courier_runs = 0;
    std::array<double, kGoodCount> traded{};  // goods bought by characters at markets
    double trade_profit = 0;   // merchants' realised trip profit
    std::int64_t trips = 0;
    std::int64_t detections = 0, meetings_shared = 0;
    std::int64_t missions_posted = 0, missions_done = 0, missions_expired = 0;
    // Politics (MS-4).
    double tribute = 0, stipends = 0, salaries = 0, dues = 0, maintenance = 0;
    // Unnamed pirates (PIR-20): met, driven off, merchants lost, and goods they got home.
    std::int64_t ambushes = 0, ambushes_beaten = 0, ambushes_lost = 0;
    double ambush_loot = 0;
    std::int64_t tributes = 0;  // merchants who paid pirates to be left alone (PIR-25), and what it came to, cargo included
    double tribute_paid = 0;
    std::int64_t joins = 0;  // small factions that asked to join another (FAC-24)
    std::int64_t defections = 0, hires = 0, fires = 0, tribute_changes = 0;
    // War (MS-5).
    double loot = 0, escort_pay = 0;
    std::int64_t escapes = 0, run_down = 0;  // retreating fleets that got away, and rounds one was caught (SYS-14)
    std::int64_t disabled = 0, prizes = 0;   // ships disabled rather than destroyed, and those taken (SYS-14)
    double prize_scrap = 0;                  // what prize hulls fetched as parts
    // Boost lanes (WLD-9): times a gate went dark, gate-days dark, patrols posted to clear
    // one, and legs flown at a ship's own speed because their boost was off.
    std::int64_t gates_dark = 0, alarms = 0, dark_legs = 0, alarms_sent = 0;  // alarms_sent: answered by the holder's own (alarm round)
    std::int64_t scout_news = 0;  // enemy armies border scouts brought word of (sweep round)
    std::int64_t sweeps_cut = 0;  // sweeps that turned for home at an enemy army
    std::int64_t scouts_hired = 0, scouts_released = 0, sworn_sweeps = 0;  // sworn scouts (sweep round)
    double dark_days = 0;
    // A merchant's whole account (escape round), booked while trading or exploring: cargo
    // sold and bought (bought cargo later lost is a cost with no sale), fuel, upkeep, ships
    // lost at their price and the insurance paid on them. Escort pay and the board's fees
    // are counted elsewhere (escort_pay, haul_fees).
    double m_sales = 0, m_cost = 0, m_fuel = 0, m_upkeep = 0, m_ships_lost = 0, m_insured = 0;
    std::int64_t raids = 0, escorts = 0, sightings = 0, warnings = 0, garrisons = 0, patrols = 0;
    // Piracy (MS-6).
    std::int64_t flips = 0, recaptures = 0, turned_pirate = 0, pirate_raids = 0, authority_contracts = 0, secessions = 0;
    std::int64_t holds = 0;    // conquests their armada stayed on to cover (MIL-12)
    std::int64_t strays = 0;   // fleets that came for a planet already fallen, and were caught there (MIL-12)
    std::int64_t fallen_pirates = 0;  // set off to turn pirate after a fall (PIR-17)
    double pirate_outfits = 0;        // the value of the fleets havens gave them, free (PIR-17)
    std::int64_t pirate_refits = 0;   // podded pirates given their fleet back (PIR-18)
    double pirate_refit_value = 0;    // what those fleets would cost new
    std::int64_t bonuses = 0;         // signing bonuses paid to new commanders (MIL-23)
    double bonus_value = 0;           // and what they came to
    std::int64_t lures = 0;           // commanders who left one governor for a better offer (MIL-24)
    std::int64_t retainers = 0;       // escorts kept on by their merchant (TRD-19)
    double faction_tax = 0;           // paid by vassals straight to their root (FAC-21)
    std::int64_t conquest_votes = 0;  // conquests the faction voted on (FAC-18)
    std::int64_t votes_lost = 0;      // of which the lord whose army took it didn't get it
    std::int64_t conquest_overrules = 0;  // the leader gave a conquest against the vote (FAC-19)
    std::int64_t war_vetoes = 0;      // the leader kept the peace against a vote for war (FAC-19)
    std::int64_t wars_forced = 0;     // the leader declared a war the vote was against (FAC-19)
    std::int64_t peace_grudges = 0;   // lords' weeks at peace while wanting war (FAC-19)
    std::int64_t ambition_rebellions = 0;  // of the secessions, those from a strong lord's ambition (FAC-20)
    double ls_home = 0;  // life support eaten where it was made the same day: self-supply (PRD-7, production round)
    std::int64_t offers = 0, smuggled_runs = 0, merchant_runs = 0, legal_runs = 0, inspections = 0, caught = 0;
    double smuggled = 0, confiscated = 0, policing = 0, smuggler_profit = 0;
    // Spies (MS-7).
    std::int64_t spies_hired = 0, spy_visits = 0, musters_seen = 0, spies_caught = 0;
    double spy_pay = 0;
    double ceasefire_tribute = 0, power_destroyed = 0;
    double projects_spend = 0, repairs = 0;  // treasuries' parts for projects and for damaged defences (PRD-21, MIL-25)
    std::int64_t projects_done = 0;
    // Trading houses (TRD-20): what they bought and fees against what they sold is the profit.
    std::int64_t charters = 0, charters_done = 0, charters_lost = 0;
    double charter_profit = 0, charter_fees = 0;
    double migrants = 0, migrants_lost = 0;  // thousands of people (MSN-16)
    std::int64_t migrant_runs = 0;
    std::array<double, kGoodCount> destroyed{};  // goods lost in capture and battle
    std::int64_t wars = 0, ceasefires = 0, battles = 0, sieges = 0, captures = 0, reliefs = 0, deaths = 0, pods = 0;
    // Blockades (MIL-17).
    std::int64_t gate_attacks = 0, blockades = 0, retakes = 0, lifts = 0;
    // Missions per kind of issuer (MSN-4, CHK-28), indexed by Issuer.
    std::array<double, 4> issuer_spend{};
    std::array<std::int64_t, 4> issuer_taken{}, issuer_done{}, issuer_failed{};
    double free_money = 0;  // created from nothing (MSN-5): insurance payouts, passenger fares, and what the player's paid by an event's ships (EVT-1)
    // Roles (FAC-16, FAC-17, CHK-27, CHK-29).
    std::int64_t stewards_appointed = 0, steward_quits = 0, successions = 0, governors_killed = 0;
    double steward_pay = 0, vacant_days = 0;
    // War and fealty money (MIL-2, MIL-3, MIL-18, MIL-19, FAC-15).
    double bounties_owed = 0, bounties_paid = 0, spoils = 0, loan_fees = 0;
    std::int64_t bounties_unpaid = 0, loans = 0, relief_loans = 0;
    std::int64_t relief_asked = 0, relief_granted = 0, relief_refused = 0, relief_ended = 0;
    // Armadas (MIL-28): raised, by governors and by anyone else; joined; set out, straight for
    // a planet, for its gate first, or for a gate alone; broken up with nothing to attack, or
    // for want of pay. What leaders paid, and what roots owed them for planets and gates.
    std::int64_t armadas_gov = 0, armadas_other = 0, armadas_joined = 0;
    std::int64_t armadas_on = 0;  // went on to another target without going home (MIL-28)
    std::int64_t armadas_direct = 0, armadas_gate_first = 0, armadas_gate = 0, armadas_idle = 0, armadas_broke = 0;
    double armada_wages = 0, capture_bonuses = 0;
    double armada_grants = 0;  // of those wages, paid by faction treasuries (FAC-23)
    std::int64_t armadas_back = 0;  // turned back to save one of its faction's planets (MIL-28, hold round)
    std::int64_t helped = 0, sorties = 0;  // forces that joined a siege's defence, and times it came out to fight (MIL-10)
    double saving_bonuses = 0;  // for planets saved (MIL-28)
    std::int64_t rallies = 0, rallies_sent = 0;  // besieged planets' calls, and those that set out (MIL-26)
    double rally_wages = 0;                      // what their treasuries paid for them
    // Planets near revolt (ECO-13, MSN-17): fleets their lieges sent, missions posted, fleets that came for them, and their pay.
    std::int64_t guards_sent = 0, guard_calls = 0, guards_came = 0;
    double guard_wages = 0;
    double munitions = 0;  // refills after battle (MIL-4)
    // Parts (MIL-4, MIL-5, money round): what characters paid planets for parts in ships
    // and refills, and what they paid for parts a yard didn't have, a sink.
    double parts_paid = 0, parts_rushed = 0;
    double parts_brought = 0, parts_carriage = 0;  // of what was paid, to planets other than the yard's; and for bringing them
    double fuel_rushed = 0;  // fuel a planet didn't have, from the Authority's depot, a sink (ECO-11)
    double ceasefire_unpaid = 0;  // ceasefire tribute owed that the treasury couldn't pay (DIP-2)
    // Insurance and the bottom rung (CHR-21, CHR-16, MSN-13). Premiums are part of
    // ships_bought; payouts and fares are part of free_money.
    double insurance_premiums = 0, insurance_paid = 0, passenger_fares = 0;
    std::int64_t free_hulls = 0, passenger_runs = 0, claims = 0;
    std::int64_t freelance_raids = 0, pirate_deaths = 0;  // PIR-16
    std::int64_t bankruptcies = 0;  // CHR-16
    std::int64_t wanders = 0;       // TRD-4: moved on after a day with nothing to do
    std::int64_t errands = 0;       // MSN-14: runs posted for a waiting bottom-rung character
    std::int64_t bankrupt_chars = 0;  // CHR-16: characters gone bankrupt at least once
    // Supply orders (MSN-15): orders posted, carried by a courier or arrived untaken, and
    // deliveries made; the units delivered, what issuers paid for them, and the couriers' fees.
    std::int64_t orders = 0, orders_carried = 0, orders_auto = 0, supplies = 0, supplies_failed = 0;
    double supply_qty = 0, supply_paid = 0, order_fees = 0;
    // CHK-26: monthly flows of lawful planets, by their faction's state that month (0 peace,
    // 1 war): own net income, military and patronage paid, and vassals' net and tribute.
    std::array<double, 2> month_net{}, month_military{}, vassal_net{}, vassal_tribute{};
    // The court round (FAC-21, REL-13 to REL-15, SYS-17).
    double governor_pay = 0, gift_value = 0, short_paydays = 0;
    double in_transit = 0;  // spy jobs' pay set aside, and gifts on their way: nobody's for now
    std::int64_t gifts = 0, rumours = 0, rumours_traced = 0, spy_jobs = 0, spy_jobs_failed = 0, stewards_promoted = 0;
    double planet_costs = 0;  // planets' running costs (ECO-4), also in money_sunk
    // The Authority's board (MSN-7): loads taken and rushes among them, delivered and
    // failed; units carried; what finished loads cost, sold for and paid their carriers;
    // the cut quoted on them, to hold against what it kept; and units that went to a depot.
    std::int64_t hauls = 0, hauls_rush = 0, hauls_done = 0, hauls_failed = 0;
    double haul_qty = 0, haul_cost = 0, haul_sold = 0, haul_fees = 0, haul_cut = 0, haul_unsold = 0;
    double haul_lost = 0;   // what loads lost with their ships had cost
    double depot_sold = 0;  // what depots' goods have fetched since, also in haul_sold
    // Spawned bounties (MSN-10): posted and done, the Authority's [1] and the roots' [0],
    // failed, the kills, the time hunted, and the pay.
    std::array<std::int64_t, 2> hunts_posted{}, hunts_done{};
    std::int64_t hunts_failed = 0, hunts_named = 0, hunt_kills = 0;
    double hunt_days = 0, hunt_pay = 0;
    // Fleets hunted (PIR-23): parties sent, who went, fleets destroyed; bounties left for one
    // hunter alone. And havens' patrols, pirates taken back on, and money put in ships (PIR-22).
    std::int64_t parties = 0, party_members = 0, fleets_caught = 0, fleet_bounties = 0;
    std::int64_t pirate_patrols = 0, pirate_hires = 0;
    std::int64_t pirates_quit = 0;    // with no fleet and no one to pay for one (PIR-24)
    double haven_ships = 0;
    std::int64_t revolts = 0;  // planets whose people revolted at low order (ECO-13)
};
template <class Ar, record_of<Ledger> L>
void fields(Ar& ar, L& l) {
    ar(l.levy, l.costs_unpaid, l.dues_unpaid, l.stipends_unpaid, l.upkeep_unpaid, l.fuel_unpaid, l.unpaid_left);
    ar(l.revolts, l.projects_spend, l.repairs, l.projects_done, l.charters, l.charters_done, l.charters_lost, l.charter_profit, l.charter_fees, l.migrants, l.migrants_lost, l.migrant_runs);
    ar(l.money_created, l.money_sunk, l.osmosis_volume, l.osmosis_margin, l.produced, l.consumed);
    ar(l.money_spawned, l.running_costs, l.fuel, l.ships_bought, l.courier_runs, l.traded, l.trade_profit, l.trips);
    ar(l.detections, l.meetings_shared, l.missions_posted, l.missions_done, l.missions_expired);
    ar(l.tribute, l.stipends, l.salaries, l.dues, l.maintenance, l.ambushes, l.ambushes_beaten, l.ambushes_lost, l.ambush_loot, l.tributes, l.tribute_paid, l.joins, l.defections, l.hires, l.fires,
       l.tribute_changes);
    ar(l.loot, l.escort_pay, l.raids, l.escorts, l.sightings, l.warnings, l.garrisons, l.patrols);
    ar(l.flips, l.recaptures, l.turned_pirate, l.pirate_raids, l.authority_contracts, l.secessions);
    ar(l.fallen_pirates, l.pirate_outfits, l.pirate_refits, l.pirate_refit_value, l.bonuses, l.bonus_value, l.lures, l.retainers);
    ar(l.faction_tax, l.conquest_votes, l.votes_lost, l.conquest_overrules, l.war_vetoes, l.wars_forced, l.peace_grudges,
       l.ambition_rebellions);
    ar(l.holds, l.strays, l.ls_home);
    ar(l.escapes, l.run_down, l.disabled, l.prizes, l.prize_scrap);
    ar(l.m_sales, l.m_cost, l.m_fuel, l.m_upkeep, l.m_ships_lost, l.m_insured);
    ar(l.gates_dark, l.alarms, l.dark_legs, l.dark_days, l.alarms_sent, l.scout_news, l.sweeps_cut, l.scouts_hired, l.scouts_released, l.sworn_sweeps);
    ar(l.offers, l.smuggled_runs, l.merchant_runs, l.legal_runs, l.inspections, l.caught, l.smuggled, l.confiscated, l.policing, l.smuggler_profit);
    ar(l.spies_hired, l.spy_visits, l.musters_seen, l.spies_caught, l.spy_pay);
    ar(l.ceasefire_tribute, l.power_destroyed, l.destroyed, l.wars, l.ceasefires, l.battles, l.sieges, l.captures,
       l.reliefs, l.deaths, l.pods);
    ar(l.gate_attacks, l.blockades, l.retakes, l.lifts);
    ar(l.issuer_spend, l.issuer_taken, l.issuer_done, l.issuer_failed, l.free_money);
    ar(l.stewards_appointed, l.steward_quits, l.successions, l.governors_killed, l.steward_pay, l.vacant_days);
    ar(l.bounties_owed, l.bounties_paid, l.spoils, l.loan_fees, l.bounties_unpaid, l.loans, l.relief_loans);
    ar(l.relief_asked, l.relief_granted, l.relief_refused, l.relief_ended, l.armadas_gov, l.armadas_other,
       l.armadas_joined, l.armadas_on, l.armadas_direct, l.armadas_gate_first, l.armadas_gate, l.armadas_idle, l.armadas_broke,
       l.armada_wages, l.armada_grants, l.capture_bonuses, l.rallies, l.rallies_sent, l.rally_wages, l.guards_sent, l.guard_calls, l.guards_came, l.guard_wages, l.armadas_back, l.helped, l.sorties, l.saving_bonuses, l.munitions,
       l.ceasefire_unpaid);
    ar(l.insurance_premiums, l.insurance_paid, l.passenger_fares, l.free_hulls, l.passenger_runs, l.claims);
    ar(l.freelance_raids, l.pirate_deaths, l.bankruptcies, l.wanders, l.errands, l.bankrupt_chars);
    ar(l.month_net, l.month_military, l.vassal_net, l.vassal_tribute);
    ar(l.orders, l.orders_carried, l.orders_auto, l.supplies, l.supplies_failed, l.supply_qty, l.supply_paid, l.order_fees);
    ar(l.parts_paid, l.parts_rushed, l.parts_brought, l.parts_carriage, l.fuel_rushed);
    ar(l.governor_pay, l.gift_value, l.short_paydays, l.in_transit, l.gifts, l.rumours, l.rumours_traced, l.spy_jobs, l.spy_jobs_failed,
       l.stewards_promoted);
    ar(l.planet_costs);
    ar(l.hauls, l.hauls_rush, l.hauls_done, l.hauls_failed, l.haul_qty, l.haul_cost, l.haul_sold, l.haul_fees, l.haul_cut, l.haul_unsold,
       l.haul_lost, l.depot_sold);
    ar(l.hunts_posted, l.hunts_done, l.hunts_failed, l.hunts_named, l.hunt_kills, l.hunt_days, l.hunt_pay);
    ar(l.parties, l.party_members, l.fleets_caught, l.fleet_bounties, l.pirate_patrols, l.pirate_hires, l.haven_ships, l.pirates_quit);
}

// ---- Diplomacy (MOD-5, DIP-1 to DIP-3) ----

// Append only.
enum class DipState : std::uint8_t { Peace = 0, War = 1, Ceasefire = 2 };

// Between two roots, a < b. Pairs with no record are at peace.
struct Relation {
    Id a = kNone, b = kNone;
    DipState state = DipState::Peace;
    Time since = 0;
    Time peace_since = 0;           // when the last war ended
    std::array<double, 2> peace_income{};  // each root's faction income then, for the war vote
    // A ceasefire's tribute (DIP-2).
    Id payer = kNone, payee = kNone;
    double amount = 0;  // per month
    Time until = 0;
    // The war ledger (DIP-3): per side (a, b), since the war began.
    std::array<double, 2> planets_lost{}, power_lost{};
    std::array<double, 2> planets_at_start{}, power_at_start{};
    // The declarer's war vote (DIP-4), for its price of peace; 0 for the side declared on.
    std::array<double, 2> support{};
    Time next_talk = 0;  // the next peace talk (DIP-3, peace round)
    // Each side's planets taken, as a share of the enemy's at the declaration, fading by
    // half every dip.taken_halflife_months since taken_at (DIP-3).
    std::array<double, 2> taken{};
    std::array<Time, 2> taken_at{};
    // The leader overruled a vote for war between them (FAC-19): no vote until then, and
    // the lords who wanted it resent the peace more.
    Time vetoed_until = 0;
};
template <class Ar, record_of<Relation> R>
void fields(Ar& ar, R& r) {
    ar(r.a, r.b, r.state, r.since, r.peace_since, r.peace_income, r.payer, r.payee, r.amount, r.until);
    ar(r.planets_lost, r.power_lost, r.planets_at_start, r.power_at_start, r.support, r.next_talk, r.taken, r.taken_at, r.vetoed_until);
}

// ---- Armies, battles and sieges (MOD-6, MOD-7) ----

// Append only.
enum class ArmyAction : std::uint8_t { Muster = 0, Move = 1, Besiege = 2, Retreat = 3, Disband = 4, Garrison = 5 };

struct Army {
    Id commissioner = kNone;  // who raised it: an armada's leader, who sails with it (MIL-28), or the governor sending relief
    Id home = kNone;          // its planet: the muster point
    Id target = kNone;        // the planet it's to take: its intent (MIL-7); a gate's holder
    Id target_node = kNone;   // the gate it's to take or retake (MIL-17)
    Id next = kNone;          // the planet to storm once that gate falls (MIL-28)
    bool relief = false;      // sent to break a siege (MIL-11)
    std::vector<Id> members{};
    std::vector<Id> called{};  // commanders on their way to join
    ArmyAction action = ArmyAction::Muster;
    Time formed = 0;
    // Moving as one, at the slowest member's speed (MIL-8).
    Id planet = kNone;  // where it is, when not moving
    Id node = kNone;    // or the gate it's at
    std::vector<Leg> route{};
    std::int32_t leg = 0;
    std::uint32_t travel_seq = 0;
    Id battle = kNone, siege = kNone;
    bool alive = true;
    double plan_power = 0;  // the power its leader hopes to gather, for commanders weighing it (MIL-2)
    double wage = 0;        // what the leader pays its members, as a multiple of their stipend (MIL-28); a rally's, from the besieged treasury (MIL-26); 0 for a liege's relief
    Time until = 0;         // when its muster is over
    Id saving = kNone;      // the siege of a friendly planet it's going to, or has come to, break (MIL-11, hold round)
    Id sponsor = kNone;     // who pays for it and says what it's for, if that isn't its leader: the player (CHR-25)
    bool guard = false;     // a relief sent or hired to hold a planet near revolt until `until`, not against a siege (ECO-13, MSN-17)
};
template <class Ar, record_of<Army> A>
void fields(Ar& ar, A& a) {
    ar(a.commissioner, a.home, a.target, a.target_node, a.next, a.relief, a.members, a.called, a.action, a.formed);
    ar(a.planet, a.node, a.route, a.leg, a.travel_seq, a.battle, a.siege, a.alive, a.plan_power, a.wage, a.until, a.saving, a.sponsor, a.guard);
}

// A fight, resolved in hourly rounds (SYS-14). Side 0 attacks.
struct Battle {
    Id planet = kNone;  // where (a planet for sieges and their reliefs)
    double x = 0, y = 0;
    std::array<std::vector<Id>, 2> sides{};  // characters
    std::array<Id, 2> armies{kNone, kNone};
    std::array<double, 2> damage{};  // damage not yet enough to take a ship
    std::array<double, 2> lost{};    // combat power lost so far
    bool planet_side = false;        // side 1 has the planet's static defence
    Time start = 0;
    std::int64_t rounds = 0;
    bool alive = true;
    Good loot_good = kGoodCount;     // cargo from destroyed ships, for the winner (SYS-14)
    double loot_qty = 0;
    std::array<std::vector<Id>, 2> disabled{};  // each side's disabled ships, prizes for the other (escape round)
    bool staged = false;             // the rendered game is fighting it out (ARC-13): no rounds until it's handed back
};
template <class Ar, record_of<Battle> B>
void fields(Ar& ar, B& b) {
    ar(b.planet, b.x, b.y, b.sides, b.armies, b.damage, b.lost, b.planet_side, b.start, b.rounds, b.alive);
    ar(b.loot_good, b.loot_qty, b.disabled, b.staged);
}

// MOD-7: once no defending ships remain, daily rounds against the static defence.
struct Siege {
    Id planet = kNone;  // the planet, or the holder of the gate
    Id node = kNone;    // the gate under attack, for a gate (MIL-17)
    Id army = kNone;
    Time start = 0;
    bool called = false;  // the call for help has gone out (MIL-11)
    bool relieved = false;
    bool alive = true;
    std::vector<Owed> power_days{};  // each attacker's combat power x days in the siege (MIL-19)
    // A planet's layers at the siege's start, or what its spending keeps up if more: the
    // full health a day's wear is a share of (MIL-10, siege round).
    double stations0 = 0, defence0 = 0;
    Time next = kNever;  // its next round: a fight there puts it off, and any other is stale
    std::array<double, 2> hurt{};  // damage to the besiegers, and to those under cover, not yet enough to take a ship
    bool staged = false;  // it's fought out on screen just now (stage::take_siege, OPN-4)
};
template <class Ar, record_of<Siege> S>
void fields(Ar& ar, S& s) {
    ar(s.planet, s.node, s.army, s.start, s.called, s.relieved, s.alive, s.power_days, s.stations0, s.defence0, s.next, s.hurt, s.staged);
}

// ---- Gates (MIL-17) ----

// One per Lattice node; only interchanges are ever attacked.
struct Gate {
    double defence = 0;    // static defence now, in combat power
    Id siege = kNone;      // the attack it's under
    Id captor = kNone;     // blockaded by this planet's army (its faction holds it); none: open
    Time since = kNever;   // when it was captured
    Id garrison = kNone;   // the captor's army holding it
    Time dark = kNever;    // its boost lanes are off since then (WLD-9); kNever: lit
    bool alarmed = false;  // the holder has posted a patrol to clear it
};
template <class Ar, record_of<Gate> G>
void fields(Ar& ar, G& g) {
    ar(g.defence, g.siege, g.captor, g.since, g.garrison, g.dark, g.alarmed);
}

// ---- Risk (SYS-19, TRD-16) ----

// A sector's risk, the truth every character's belief approximates, and what feeds it
// today.
struct SectorRisk {
    double risk = 0;
    double raids = 0, hostile_days = 0, clear_days = 0;  // today's
    Id raider = kNone;       // the last pirate to raid here, and when (PIR-23)
    Time raided = kNever;
};
template <class Ar, record_of<SectorRisk> S>
void fields(Ar& ar, S& s) {
    ar(s.risk, s.raids, s.hostile_days, s.clear_days, s.raider, s.raided);
}

// ---- The Trade Authority (FAC-13, FAC-14, SYS-20) ----

// Not a fealty tree and holds no planets: a treasury fed by dues and its board's cut.
struct Authority {
    double treasury = 0;
    double staked = 0;            // averages over its loads (MSN-7): what its prices said they'd fetch, more
    double slipped = 0;           // for stale prices, and how far their sales fell short of it
    double at_sea = 0;            // what the loads its carriers have aboard cost it (MSN-7)
    double owed = 0;              // and the fees it will owe for them
    std::vector<Facts> stores{};  // per planet: the market facts its mission computer holds
    std::vector<std::array<double, kGoodCount>> depots{};  // per planet: goods it has there that the market hasn't bought yet
    std::vector<Id> spare{};      // finished hauls' mission records, to use again
};
template <class Ar, record_of<Authority> A>
void fields(Ar& ar, A& a) {
    ar(a.treasury, a.staked, a.slipped, a.at_sea, a.owed, a.stores, a.depots, a.spare);
}

}  // namespace lattice
