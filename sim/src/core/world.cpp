#include "lattice/world.hpp"

#include <algorithm>
#include <cassert>
#include <utility>
#include <cmath>
#include <numeric>
#include <string>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/missions.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "core/travel.hpp"
#include "info/facts.hpp"
#include "politics/fealty.hpp"
#include "pirates/pirates.hpp"
#include "politics/authority.hpp"
#include "politics/civil.hpp"
#include "politics/court.hpp"
#include "politics/governor.hpp"
#include "politics/opinion.hpp"
#include "politics/roles.hpp"
#include "politics/service.hpp"
#include "trade/board.hpp"
#include "trade/merchants.hpp"
#include "economy/economy.hpp"
#include "economy/projects.hpp"
#include "economy/events.hpp"
#include "lattice/market.hpp"
#include "gen/worldgen.hpp"
#include "trade/osmosis.hpp"
#include "war/armadas.hpp"
#include "war/armies.hpp"
#include "war/combat.hpp"
#include "war/diplomacy.hpp"
#include "war/encounters.hpp"
#include "war/gates.hpp"
#include "war/loans.hpp"
#include "war/prizes.hpp"
#include "politics/relief.hpp"
#include "war/risk.hpp"
#include "war/threats.hpp"

namespace lattice {

namespace {

constexpr Time kPingMin = kHour;
constexpr Time kPingMax = 2 * kDay;

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// The day's metrics (ARC-8), sampled at the start of each day, before anything runs.
void sample_metrics(const World& w, Observer& o) {
    const Config& c = w.config;
    const Time t = w.now;
    o.sample(t, "world.events_processed", -1, static_cast<double>(w.events_processed));
    o.sample(t, "world.queue_size", -1, static_cast<double>(w.events.size()));
    if (!w.ping_fires.empty()) {
        const auto total = std::accumulate(w.ping_fires.begin(), w.ping_fires.end(), std::int64_t{0});
        o.sample(t, "debug.ping_fires", -1, static_cast<double>(total));
    }
    if (w.planets.empty()) return;

    static const auto price_series = [] {
        std::array<std::string, kGoodCount> s;
        for (int g = 0; g < kGoodCount; ++g) s[at(g)] = "planet.price." + std::string(good_name(static_cast<Good>(g)));
        return s;
    }();
    static const auto labour_series = [] {
        std::array<std::string, kGoodCount> s;
        for (int g = 0; g < kGoodCount; ++g) s[at(g)] = "planet.labour." + std::string(good_name(static_cast<Good>(g)));
        return s;
    }();
    static const std::array<std::string, kProjectCount> level_series = {"planet.level.stations", "planet.level.planetary", "planet.level.industry",
                                                                        "planet.level.works", "planet.level.capability", "planet.level.house",
                                                                        "planet.level.constabulary"};
    static const auto skill_series = [] {
        std::array<std::string, kGoodCount> s;
        for (int g = 0; g < kGoodCount; ++g) s[at(g)] = "planet.skill." + std::string(good_name(static_cast<Good>(g)));
        return s;
    }();

    double population = 0, money = 0, citizens = 0, index = 0;
    std::array<double, kGoodCount> stock{}, price_sum{}, price_sq{}, markets{};
    double index_n = 0;
    for (Id id = 0; id < static_cast<Id>(w.planets.size()); ++id) {
        const Planet& p = w.planets[at(id)];
        o.sample(t, "planet.population", id, p.population);
        o.sample(t, "planet.happiness", id, p.happiness);
        o.sample(t, "planet.order", id, p.order);  // PRD-22
        o.sample(t, "planet.productivity", id, p.productivity);
        o.sample(t, "planet.treasury", id, p.treasury);
        o.sample(t, "planet.citizens", id, p.citizens);  // the other purse (ECO-17)
        o.sample(t, "planet.level", id, market::level(c, p));  // what it makes of prices (PRD-10)
        o.sample(t, "planet.value", id, p.value_avg);
        o.sample(t, "planet.levy", id, p.levy_avg);
        // Where its money comes from and goes (ECO-1, SYS-5): daily receipts and net, monthly
        // security, the tribute it last paid, and its liege (-1 for a root).
        o.sample(t, "planet.income", id, p.income_avg);
        o.sample(t, "planet.net", id, p.net_avg);
        for (int k = 0; k < kProjectCount; ++k) o.sample(t, level_series[at(k)], id, p.levels[at(k)]);  // PRD-21
        o.sample(t, "planet.building", id, static_cast<double>(p.project));
        o.sample(t, "planet.project_budget", id, p.project_budget);
        o.sample(t, "planet.habit", id, p.habit);
        o.sample(t, "planet.joy", id, p.joy);
        o.sample(t, "planet.tribute_paid", id, p.tribute_paid);
        o.sample(t, "planet.tribute_rate", id, p.tribute_rate);
        o.sample(t, "planet.faction_rate", id, fealty::faction_rate(w, id));
        o.sample(t, "planet.faction_paid", id, p.faction_paid);
        if (p.liege == kNone && !p.pirate) {
            o.sample(t, "faction.treasury", id, p.faction_treasury);  // FAC-23
            o.sample(t, "faction.fill", id, fealty::fill(w, id));
        }
        o.sample(t, "planet.liege", id, static_cast<double>(p.liege));
        for (int gi = 0; gi < kLawfulGoodCount; ++gi) {
            const auto g = static_cast<Good>(gi);
            const double price = market::price(c, p, g);
            o.sample(t, price_series[g], id, price);
            stock[g] += p.stock[g];
            // The index and dispersion count markets that trade the good: a planet that
            // neither uses nor makes a chain good holds none (SYS-3, supply-chain round).
            if (market::reserve(c, p, g) <= 0) continue;
            price_sum[g] += price;
            price_sq[g] += price * price;
            markets[g] += 1;
            index += price / c.goods[g].base_price;
            index_n += 1;
        }
        for (int g = 0; g < kGoodCount; ++g) {
            if (market::efficiency(c, p, static_cast<Good>(g)) > 0) o.sample(t, labour_series[at(g)], id, p.labour[at(g)]);
            if (p.skill[at(g)] > 1e-3) o.sample(t, skill_series[at(g)], id, p.skill[at(g)]);  // PRD-16
        }
        population += p.population;
        money += p.treasury;
        citizens += p.citizens;
    }
    o.sample(t, "world.citizens_money", -1, citizens);
    o.sample(t, "world.population", -1, population);
    o.sample(t, "world.money", -1, money);
    o.sample(t, "world.money_created", -1, w.ledger.money_created);
    o.sample(t, "world.money_sunk", -1, w.ledger.money_sunk);
    o.sample(t, "world.planet_costs", -1, w.ledger.planet_costs);
    o.sample(t, "world.osmosis_volume", -1, w.ledger.osmosis_volume);
    o.sample(t, "world.osmosis_margin", -1, w.ledger.osmosis_margin);
    o.sample(t, "world.price_index", -1, index_n > 0 ? index / index_n : 0);
    std::int64_t active = 0;
    for (const WorldEvent& e : w.world_events) active += e.alive;
    o.sample(t, "world.events_active", -1, static_cast<double>(active));

    // Characters (CHK-16 to CHK-18).
    std::array<std::int64_t, kActivityCount> by_activity{};
    std::int64_t alive = 0, faction_merchants = 0, ships = 0, shipless = 0;
    std::array<std::int64_t, kActivityCount> shipless_by{};  // what the shipless are doing
    std::int64_t no_drive = 0;  // lawful fleets without a Lattice Drive (TRD-18)
    std::int64_t standing_courier = 0;
    std::int64_t shipless_governors = 0, shipless_stewards = 0, shipless_travelling = 0, shipless_besieged = 0;
    std::int64_t waiting = 0;  // with nothing to do: not travelling, nor docked after a trip (CHK-17b)
    const Time dock = static_cast<Time>(w.config.merchant.dock_hours * kHour) + 1;
    double wealth = 0, cargo = 0;
    // How many ships travel together (SYS-8): by who leads them, and how many of each hull there are.
    std::array<std::array<std::int64_t, 10>, 4> parties{};  // governor, commander, pirate, everyone else x ships
    std::array<std::int64_t, kShipClassCount> by_class{};
    double combat = 0;
    std::vector<std::int64_t> per_system(w.map.systems.size(), 0);
    for (Id id = 0; id < static_cast<Id>(w.characters.size()); ++id) {
        const Character& ch = w.characters[at(id)];
        if (!ch.alive) continue;
        ++alive;
        wealth += ch.wealth;
        ++by_activity[static_cast<std::size_t>(ch.activity)];
        waiting += ch.activity == Activity::Idle && ch.planet != kNone && t - ch.idle_since > dock;
        faction_merchants += merchant::employer_root(w, id) != kNone;
        const ships::Fleet f = ships::fleet(w, ch);
        ships += f.count;
        const std::size_t who = ch.pirate ? 2 : ch.governs != kNone ? 0 : contracts::held(w, id, ContractKind::Service) != kNone ? 1 : 3;
        for (Id v : ch.ships) ++by_class[static_cast<std::size_t>(w.map.variants[at(v)].cls)];
        combat += f.combat;
        ++parties[who][std::min<std::size_t>(9, ch.ships.size())];
        if (ch.planet != kNone) per_system[at(w.planets[at(ch.planet)].system)] += static_cast<std::int64_t>(ch.ships.size());
        if (f.count == 0) {
            ++shipless;
            ++shipless_by[static_cast<std::size_t>(ch.activity)];
            shipless_governors += ch.governs != kNone;
            shipless_stewards += ch.stewards != kNone;
            shipless_travelling += ch.planet == kNone;
            shipless_besieged += ch.planet != kNone && w.planets[at(ch.planet)].siege != kNone;
        }
        cargo += f.cargo;
        no_drive += f.count > 0 && !f.lattice_drive && !ch.pirate;
        // Standing with the faction it's in (REL-5), against the courier gate and the
        // trusted free hull (CHR-16).
        if (!ch.pirate && ch.governs == kNone && ch.last_planet != kNone) {
            const double s = opinion::standing(w, fealty::root_of(w, ch.last_planet), id);
            standing_courier += s >= w.config.mission.courier_standing;
        }
    }
    o.sample(t, "world.characters", -1, static_cast<double>(alive));
    o.sample(t, "world.shipless", -1, static_cast<double>(shipless));
    o.sample(t, "world.no_drive_fleets", -1, static_cast<double>(no_drive));
    o.sample(t, "chars.standing_courier", -1, static_cast<double>(standing_courier));
    for (std::size_t k = 0; k < kActivityCount; ++k) o.sample(t, "world.shipless_by_activity", static_cast<Id>(k), static_cast<double>(shipless_by[k]));
    o.sample(t, "world.shipless_governors", -1, static_cast<double>(shipless_governors));
    o.sample(t, "world.shipless_stewards", -1, static_cast<double>(shipless_stewards));
    o.sample(t, "world.shipless_travelling", -1, static_cast<double>(shipless_travelling));
    o.sample(t, "world.shipless_besieged", -1, static_cast<double>(shipless_besieged));
    o.sample(t, "world.char_wealth", -1, wealth);
    o.sample(t, "world.money_total", -1, economy::money_held(w));
    o.sample(t, "world.money_spawned", -1, w.ledger.money_spawned);
    o.sample(t, "world.ships", -1, static_cast<double>(ships));
    constexpr std::array<const char*, 4> kParties = {"party.governor", "party.commander", "party.pirate", "party.other"};
    for (std::size_t k = 0; k < parties.size(); ++k) {
        for (std::size_t n = 0; n < parties[k].size(); ++n) o.sample(t, kParties[k], static_cast<std::int64_t>(n), static_cast<double>(parties[k][n]));
    }
    for (std::size_t k = 0; k < by_class.size(); ++k) o.sample(t, "world.ships_by_class", static_cast<std::int64_t>(k), static_cast<double>(by_class[k]));
    o.sample(t, "world.fleet_combat", -1, combat);
    o.sample(t, "world.busiest_system_ships", -1, per_system.empty() ? 0 : static_cast<double>(*std::max_element(per_system.begin(), per_system.end())));
    o.sample(t, "world.cargo_capacity", -1, cargo);
    o.sample(t, "world.chars_idle", -1, static_cast<double>(by_activity[static_cast<std::size_t>(Activity::Idle)]));
    o.sample(t, "world.chars_waiting", -1, static_cast<double>(waiting));
    o.sample(t, "world.chars_trading", -1, static_cast<double>(by_activity[static_cast<std::size_t>(Activity::Trading)]));
    o.sample(t, "world.chars_exploring", -1, static_cast<double>(by_activity[static_cast<std::size_t>(Activity::Exploring)]));
    o.sample(t, "world.chars_mission", -1, static_cast<double>(by_activity[static_cast<std::size_t>(Activity::Mission)]));
    o.sample(t, "world.faction_merchants", -1, static_cast<double>(faction_merchants));
    o.sample(t, "world.chars_serving", -1, static_cast<double>(by_activity[static_cast<std::size_t>(Activity::Serving)]));
    o.sample(t, "world.chars_army", -1, static_cast<double>(by_activity[static_cast<std::size_t>(Activity::Army)]));

    // Roles (CHK-27, CHK-29): stewards, empty seats, governors away with their fleets, and
    // what each post's holders mostly earned from before it, by EarnPath.
    std::int64_t stewards = 0, vacant = 0, away = 0;
    double vacant_days = w.ledger.vacant_days;
    std::array<std::array<std::int64_t, 3>, 3> paths{};  // governor, steward, commander x EarnPath
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        const Planet& pl = w.planets[at(p)];
        if (pl.steward != kNone) ++stewards, ++paths[1][w.characters[at(pl.steward)].path];
        if (roles::vacant(w, p)) {
            ++vacant;
            vacant_days += static_cast<double>(w.now - pl.vacant_since) / kDay;
        } else if (pl.governor != kNone) {
            away += !roles::home(w, p);
            ++paths[0][w.characters[at(pl.governor)].path];
        }
    }
    for (const Contract& k : w.contracts) {
        if (k.alive && k.kind == ContractKind::Service) ++paths[2][w.characters[at(k.employee)].path];
    }
    o.sample(t, "roles.stewards", -1, static_cast<double>(stewards));
    o.sample(t, "roles.vacant", -1, static_cast<double>(vacant));
    o.sample(t, "roles.governors_away", -1, static_cast<double>(away));
    o.sample(t, "roles.vacant_days", -1, vacant_days);
    o.sample(t, "roles.successions", -1, static_cast<double>(w.ledger.successions));
    o.sample(t, "roles.governors_killed", -1, static_cast<double>(w.ledger.governors_killed));
    o.sample(t, "roles.stewards_appointed", -1, static_cast<double>(w.ledger.stewards_appointed));
    o.sample(t, "roles.steward_quits", -1, static_cast<double>(w.ledger.steward_quits));
    o.sample(t, "roles.steward_pay", -1, w.ledger.steward_pay);
    // The court round (FAC-21, MIL-18, REL-13 to REL-15, SYS-17).
    const Ledger& cl = w.ledger;
    o.sample(t, "court.governor_pay", -1, cl.governor_pay);
    o.sample(t, "court.gifts", -1, static_cast<double>(cl.gifts));
    o.sample(t, "court.gift_value", -1, cl.gift_value);
    o.sample(t, "court.rumours", -1, static_cast<double>(cl.rumours));
    o.sample(t, "court.rumours_traced", -1, static_cast<double>(cl.rumours_traced));
    o.sample(t, "court.stewards_promoted", -1, static_cast<double>(cl.stewards_promoted));
    o.sample(t, "court.short_paydays", -1, cl.short_paydays);
    o.sample(t, "spy.jobs", -1, static_cast<double>(cl.spy_jobs));
    o.sample(t, "spy.taken", -1, static_cast<double>(cl.spies_hired));
    o.sample(t, "spy.failed", -1, static_cast<double>(cl.spy_jobs_failed));
    o.sample(t, "spy.caught", -1, static_cast<double>(cl.spies_caught));
    o.sample(t, "spy.pay", -1, cl.spy_pay);
    o.sample(t, "spy.exposures", -1, static_cast<double>(cl.inspections));
    constexpr const char* posts[] = {"roles.path_governor", "roles.path_steward", "roles.path_commander"};
    for (std::size_t post = 0; post < 3; ++post) {
        for (std::size_t path = 0; path < 3; ++path) o.sample(t, posts[post], static_cast<Id>(path), static_cast<double>(paths[post][path]));
    }
    // Missions per kind of issuer (MSN-4, CHK-28), by Issuer.
    for (int i = 0; i < kIssuerCount; ++i) {
        o.sample(t, "issuer.spend", i, w.ledger.issuer_spend[at(i)]);
        o.sample(t, "issuer.taken", i, static_cast<double>(w.ledger.issuer_taken[at(i)]));
        o.sample(t, "issuer.done", i, static_cast<double>(w.ledger.issuer_done[at(i)]));
        o.sample(t, "issuer.failed", i, static_cast<double>(w.ledger.issuer_failed[at(i)]));
    }
    o.sample(t, "world.free_money", -1, w.ledger.free_money);
    // Insurance and the bottom rung (CHR-21, CHR-16, MSN-13).
    o.sample(t, "money.insurance_premiums", -1, w.ledger.insurance_premiums);
    o.sample(t, "money.insurance_paid", -1, w.ledger.insurance_paid);
    o.sample(t, "money.passenger_fares", -1, w.ledger.passenger_fares);
    o.sample(t, "chars.free_hulls", -1, static_cast<double>(w.ledger.free_hulls));
    o.sample(t, "chars.bankruptcies", -1, static_cast<double>(w.ledger.bankruptcies));  // CHR-16
    o.sample(t, "chars.wanders", -1, static_cast<double>(w.ledger.wanders));  // TRD-4
    o.sample(t, "chars.errands", -1, static_cast<double>(w.ledger.errands));  // MSN-14
    o.sample(t, "orders.posted", -1, static_cast<double>(w.ledger.orders));  // MSN-15
    o.sample(t, "orders.carried", -1, static_cast<double>(w.ledger.orders_carried));
    o.sample(t, "orders.auto", -1, static_cast<double>(w.ledger.orders_auto));
    o.sample(t, "orders.supplies", -1, static_cast<double>(w.ledger.supplies));
    o.sample(t, "orders.supplies_failed", -1, static_cast<double>(w.ledger.supplies_failed));
    o.sample(t, "orders.supply_qty", -1, w.ledger.supply_qty);
    o.sample(t, "orders.supply_paid", -1, w.ledger.supply_paid);
    o.sample(t, "orders.fees", -1, w.ledger.order_fees);
    // The Authority's board (MSN-7) and spawned bounties (MSN-10).
    const Ledger& bl = w.ledger;
    o.sample(t, "board.hauls", -1, static_cast<double>(bl.hauls));
    o.sample(t, "board.rush", -1, static_cast<double>(bl.hauls_rush));
    o.sample(t, "board.done", -1, static_cast<double>(bl.hauls_done));
    o.sample(t, "board.failed", -1, static_cast<double>(bl.hauls_failed));
    o.sample(t, "board.qty", -1, bl.haul_qty);
    o.sample(t, "board.cost", -1, bl.haul_cost);
    o.sample(t, "board.sold", -1, bl.haul_sold);
    o.sample(t, "board.fees", -1, bl.haul_fees);
    o.sample(t, "board.cut", -1, bl.haul_cut);
    o.sample(t, "board.unsold", -1, bl.haul_unsold);
    o.sample(t, "board.slip", -1, board::slip(w));
    o.sample(t, "board.lost", -1, bl.haul_lost);
    o.sample(t, "board.carriers", -1, static_cast<double>(std::count_if(w.characters.begin(), w.characters.end(), [](const Character& ch) {
                 return ch.alive && ch.carrier;
             })));
    o.sample(t, "board.depot_sold", -1, bl.depot_sold);
    double depot = 0;  // worth at base price
    for (const auto& d : w.authority.depots) {
        for (std::size_t g = 0; g < d.size(); ++g) depot += d[g] * c.goods[g].base_price;
    }
    o.sample(t, "board.depot_value", -1, depot);
    o.sample(t, "board.at_sea", -1, w.authority.at_sea);
    for (Id i = 0; i < 2; ++i) {  // 0 the roots', 1 the Authority's
        o.sample(t, "hunt.posted", i, static_cast<double>(bl.hunts_posted[at(i)]));
        o.sample(t, "hunt.done", i, static_cast<double>(bl.hunts_done[at(i)]));
    }
    o.sample(t, "hunt.failed", -1, static_cast<double>(bl.hunts_failed));
    o.sample(t, "hunt.named", -1, static_cast<double>(bl.hunts_named));
    o.sample(t, "hunt.kills", -1, static_cast<double>(bl.hunt_kills));
    o.sample(t, "hunt.days", -1, bl.hunt_days);
    o.sample(t, "hunt.pay", -1, bl.hunt_pay);
    o.sample(t, "hunt.parties", -1, static_cast<double>(bl.parties));  // PIR-23
    o.sample(t, "hunt.party_members", -1, static_cast<double>(bl.party_members));
    o.sample(t, "hunt.fleets_caught", -1, static_cast<double>(bl.fleets_caught));
    o.sample(t, "hunt.fleet_bounties", -1, static_cast<double>(bl.fleet_bounties));
    o.sample(t, "world.pirate_patrols", -1, static_cast<double>(bl.pirate_patrols));  // PIR-22
    o.sample(t, "world.pirates_quit", -1, static_cast<double>(bl.pirates_quit));  // PIR-24
    o.sample(t, "world.pirate_hires", -1, static_cast<double>(bl.pirate_hires));
    o.sample(t, "world.haven_ships", -1, bl.haven_ships);
    o.sample(t, "chars.bankrupt_chars", -1, static_cast<double>(w.ledger.bankrupt_chars));  // CHR-16
    // Purses that ran dry (ECO-17, ECO-19).
    o.sample(t, "money.levy", -1, static_cast<double>(w.ledger.levy));
    o.sample(t, "money.costs_unpaid", -1, static_cast<double>(w.ledger.costs_unpaid));
    o.sample(t, "money.dues_unpaid", -1, static_cast<double>(w.ledger.dues_unpaid));
    o.sample(t, "money.stipends_unpaid", -1, static_cast<double>(w.ledger.stipends_unpaid));
    o.sample(t, "money.upkeep_unpaid", -1, static_cast<double>(w.ledger.upkeep_unpaid));
    o.sample(t, "money.fuel_unpaid", -1, static_cast<double>(w.ledger.fuel_unpaid));
    o.sample(t, "money.unpaid_left", -1, static_cast<double>(w.ledger.unpaid_left));
    o.sample(t, "chars.passenger_runs", -1, static_cast<double>(w.ledger.passenger_runs));
    o.sample(t, "chars.claims", -1, static_cast<double>(w.ledger.claims));

    // War and fealty money (MIL-2, MIL-3, MIL-18, MIL-19, FAC-15, CHK-26).
    const Ledger& l = w.ledger;
    double bounty_debt = 0;
    std::int64_t on_relief = 0, loans_now = 0;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        bounty_debt += prizes::owed(w, p);
        on_relief += w.planets[at(p)].relief_from >= 0;
    }
    for (const Loan& loan : w.loans) loans_now += loan.alive;
    o.sample(t, "money.bounties_owed", -1, l.bounties_owed);
    o.sample(t, "money.bounties_paid", -1, l.bounties_paid);
    o.sample(t, "money.bounty_debt", -1, bounty_debt);
    o.sample(t, "money.bounties_unpaid", -1, static_cast<double>(l.bounties_unpaid));
    o.sample(t, "money.spoils", -1, l.spoils);
    o.sample(t, "money.loan_fees", -1, l.loan_fees);
    o.sample(t, "money.loans", -1, static_cast<double>(l.loans));
    o.sample(t, "money.loans_now", -1, static_cast<double>(loans_now));
    o.sample(t, "money.relief_loans", -1, static_cast<double>(l.relief_loans));
    o.sample(t, "money.relief_asked", -1, static_cast<double>(l.relief_asked));
    o.sample(t, "money.relief_granted", -1, static_cast<double>(l.relief_granted));
    o.sample(t, "money.relief_refused", -1, static_cast<double>(l.relief_refused));
    o.sample(t, "money.relief_ended", -1, static_cast<double>(l.relief_ended));
    o.sample(t, "money.on_relief", -1, static_cast<double>(on_relief));
    o.sample(t, "war.armadas_governors", -1, static_cast<double>(l.armadas_gov));  // MIL-28
    o.sample(t, "war.armadas_others", -1, static_cast<double>(l.armadas_other));
    o.sample(t, "war.armadas_joined", -1, static_cast<double>(l.armadas_joined));
    o.sample(t, "war.armadas_on", -1, static_cast<double>(l.armadas_on));
    o.sample(t, "war.armadas_back", -1, static_cast<double>(l.armadas_back));
    o.sample(t, "war.helped", -1, static_cast<double>(l.helped));
    o.sample(t, "war.sorties", -1, static_cast<double>(l.sorties));
    o.sample(t, "money.saving_bonuses", -1, l.saving_bonuses);
    o.sample(t, "war.armadas_direct", -1, static_cast<double>(l.armadas_direct));
    o.sample(t, "war.armadas_gate_first", -1, static_cast<double>(l.armadas_gate_first));
    o.sample(t, "war.armadas_gate", -1, static_cast<double>(l.armadas_gate));
    o.sample(t, "war.armadas_idle", -1, static_cast<double>(l.armadas_idle));
    o.sample(t, "war.armadas_broke", -1, static_cast<double>(l.armadas_broke));
    o.sample(t, "money.armada_wages", -1, l.armada_wages);
    o.sample(t, "money.armada_grants", -1, l.armada_grants);
    o.sample(t, "money.capture_bonuses", -1, l.capture_bonuses);
    o.sample(t, "war.rallies", -1, static_cast<double>(l.rallies));  // MIL-26
    o.sample(t, "war.rallies_sent", -1, static_cast<double>(l.rallies_sent));
    o.sample(t, "money.rally_wages", -1, l.rally_wages);
    o.sample(t, "guard.sent", -1, static_cast<double>(l.guards_sent));  // ECO-13, MSN-17
    o.sample(t, "guard.calls", -1, static_cast<double>(l.guard_calls));
    o.sample(t, "guard.came", -1, static_cast<double>(l.guards_came));
    o.sample(t, "guard.wages", -1, l.guard_wages);
    o.sample(t, "world.munitions", -1, l.munitions);
    o.sample(t, "money.parts_paid", -1, l.parts_paid);      // to planets, for ships and refills
    o.sample(t, "money.parts_brought", -1, l.parts_brought);  // of it, to planets other than the yard's
    o.sample(t, "money.parts_carriage", -1, l.parts_carriage);
    o.sample(t, "money.parts_rushed", -1, l.parts_rushed);  // for parts a yard lacked, a sink
    o.sample(t, "money.fuel_rushed", -1, l.fuel_rushed);    // fuel from the Authority's depot, a sink (ECO-11)
    o.sample(t, "world.ls_home", -1, l.ls_home);
    o.sample(t, "world.ceasefire_tribute", -1, l.ceasefire_tribute);
    o.sample(t, "world.ceasefire_unpaid", -1, l.ceasefire_unpaid);
    // By the faction's state that month: id 0 peace, 1 war.
    for (std::size_t s = 0; s < 2; ++s) {
        const auto id = static_cast<Id>(s);
        o.sample(t, "money.month_net", id, l.month_net[s]);
        o.sample(t, "money.month_military", id, l.month_military[s]);
        o.sample(t, "money.vassal_net", id, l.vassal_net[s]);
        o.sample(t, "money.vassal_tribute", id, l.vassal_tribute[s]);
    }

    // Politics (CHK-1, CHK-3).
    std::int64_t roots = 0, factions = 0, sworn = 0;
    double loyalty = 0;
    std::vector<std::int64_t> size(w.planets.size(), 0);
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) ++size[at(fealty::root_of(w, p))];
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        const Planet& pl = w.planets[at(p)];
        if (pl.liege == kNone) {
            if (pl.pirate) continue;  // the pirate faction is not a root (PIR-1)
            ++roots;
            factions += size[at(p)] >= 2;
        } else {
            ++sworn;
            loyalty += opinion::get(w, pl.governor, w.planets[at(pl.liege)].governor);
        }
    }
    std::int64_t commanders = 0;
    for (const Contract& k : w.contracts) commanders += k.alive && k.kind == ContractKind::Service;
    o.sample(t, "world.roots", -1, static_cast<double>(roots));
    o.sample(t, "world.factions", -1, static_cast<double>(factions));
    o.sample(t, "world.loyalty", -1, sworn ? loyalty / static_cast<double>(sworn) : 0);
    o.sample(t, "world.commanders", -1, static_cast<double>(commanders));
    o.sample(t, "world.defections", -1, static_cast<double>(w.ledger.defections));
    o.sample(t, "world.ambushes", -1, static_cast<double>(w.ledger.ambushes));
    o.sample(t, "world.ambushes_beaten", -1, static_cast<double>(w.ledger.ambushes_beaten));
    o.sample(t, "world.ambushes_lost", -1, static_cast<double>(w.ledger.ambushes_lost));
    o.sample(t, "world.ambush_loot", -1, w.ledger.ambush_loot);
    o.sample(t, "world.tributes", -1, static_cast<double>(w.ledger.tributes));  // PIR-25
    o.sample(t, "world.tribute_paid", -1, w.ledger.tribute_paid);
    o.sample(t, "world.joins", -1, static_cast<double>(w.ledger.joins));
    o.sample(t, "world.tribute", -1, w.ledger.tribute);
    o.sample(t, "world.faction_tax", -1, w.ledger.faction_tax);  // FAC-21
    o.sample(t, "world.stipends", -1, w.ledger.stipends);
    o.sample(t, "world.salaries", -1, w.ledger.salaries);
    o.sample(t, "world.dues", -1, w.ledger.dues);
    o.sample(t, "world.authority_treasury", -1, w.authority.treasury);
    o.sample(t, "world.hires", -1, static_cast<double>(w.ledger.hires));

    // War (CHK-5, CHK-6, CHK-8, CHK-20).
    std::int64_t at_war = 0, armies = 0, besieged = 0;
    double defence = 0;
    for (const Relation& r : w.relations) at_war += diplomacy::state(w, r.a, r.b) == DipState::War;
    for (const Army& a : w.armies) armies += a.alive;
    for (const Planet& pl : w.planets) besieged += pl.siege != kNone, defence += pl.stations + pl.defence;
    o.sample(t, "world.wars_now", -1, static_cast<double>(at_war));
    // Lawful roots with a war on, for each faction's share of time at war (CHK-8).
    std::int64_t roots_at_war = 0;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        const Planet& pl = w.planets[at(p)];
        roots_at_war += pl.liege == kNone && !pl.pirate && !diplomacy::enemies(w, p).empty();
    }
    o.sample(t, "world.roots_at_war", -1, static_cast<double>(roots_at_war));
    // Blockades (MIL-17).
    std::int64_t blockaded = 0;
    for (const Gate& g : w.gates) blockaded += g.captor != kNone;
    o.sample(t, "world.blockaded", -1, static_cast<double>(blockaded));
    o.sample(t, "world.gate_attacks", -1, static_cast<double>(w.ledger.gate_attacks));
    o.sample(t, "world.blockades", -1, static_cast<double>(w.ledger.blockades));
    o.sample(t, "world.retakes", -1, static_cast<double>(w.ledger.retakes));
    o.sample(t, "world.lifts", -1, static_cast<double>(w.ledger.lifts));
    o.sample(t, "world.armies", -1, static_cast<double>(armies));
    o.sample(t, "world.besieged", -1, static_cast<double>(besieged));
    double oldest = 0;  // the longest siege under way, in days
    for (const Siege& sg : w.sieges) {
        if (sg.alive && sg.node == kNone) oldest = std::max(oldest, static_cast<double>(w.now - sg.start) / kDay);
    }
    o.sample(t, "world.siege_days_max", -1, oldest);
    o.sample(t, "world.static_defence", -1, defence);
    o.sample(t, "project.spend", -1, w.ledger.projects_spend);
    o.sample(t, "project.done", -1, static_cast<double>(w.ledger.projects_done));
    o.sample(t, "project.repairs", -1, w.ledger.repairs);
    o.sample(t, "charter.taken", -1, static_cast<double>(w.ledger.charters));
    o.sample(t, "charter.done", -1, static_cast<double>(w.ledger.charters_done));
    o.sample(t, "charter.lost", -1, static_cast<double>(w.ledger.charters_lost));
    o.sample(t, "charter.profit", -1, w.ledger.charter_profit);
    o.sample(t, "charter.fees", -1, w.ledger.charter_fees);
    o.sample(t, "migrant.moved", -1, w.ledger.migrants);
    o.sample(t, "migrant.lost", -1, w.ledger.migrants_lost);
    o.sample(t, "migrant.runs", -1, static_cast<double>(w.ledger.migrant_runs));
    o.sample(t, "world.wars", -1, static_cast<double>(w.ledger.wars));
    o.sample(t, "world.ceasefires", -1, static_cast<double>(w.ledger.ceasefires));
    o.sample(t, "world.battles", -1, static_cast<double>(w.ledger.battles));
    o.sample(t, "world.sieges", -1, static_cast<double>(w.ledger.sieges));
    o.sample(t, "world.captures", -1, static_cast<double>(w.ledger.captures));
    o.sample(t, "world.reliefs", -1, static_cast<double>(w.ledger.reliefs));
    o.sample(t, "world.deaths", -1, static_cast<double>(w.ledger.deaths));
    o.sample(t, "world.power_destroyed", -1, w.ledger.power_destroyed);
    o.sample(t, "world.raids", -1, static_cast<double>(w.ledger.raids));
    o.sample(t, "world.escorts", -1, static_cast<double>(w.ledger.escorts));
    o.sample(t, "world.escort_pay", -1, w.ledger.escort_pay);
    o.sample(t, "world.loot", -1, w.ledger.loot);
    o.sample(t, "world.escapes", -1, static_cast<double>(w.ledger.escapes));
    o.sample(t, "world.run_down", -1, static_cast<double>(w.ledger.run_down));
    o.sample(t, "world.disabled", -1, static_cast<double>(w.ledger.disabled));
    o.sample(t, "world.prizes", -1, static_cast<double>(w.ledger.prizes));
    o.sample(t, "world.prize_scrap", -1, w.ledger.prize_scrap);
    o.sample(t, "merchant.sales", -1, w.ledger.m_sales);
    o.sample(t, "merchant.cost", -1, w.ledger.m_cost);
    o.sample(t, "merchant.fuel", -1, w.ledger.m_fuel);
    o.sample(t, "merchant.upkeep", -1, w.ledger.m_upkeep);
    o.sample(t, "merchant.ships_lost", -1, w.ledger.m_ships_lost);
    o.sample(t, "merchant.insured", -1, w.ledger.m_insured);
    o.sample(t, "world.gates_dark", -1, static_cast<double>(w.ledger.gates_dark));
    o.sample(t, "world.dark_days", -1, w.ledger.dark_days);
    o.sample(t, "world.dark_legs", -1, static_cast<double>(w.ledger.dark_legs));
    o.sample(t, "world.alarms", -1, static_cast<double>(w.ledger.alarms));
    o.sample(t, "world.alarms_sent", -1, static_cast<double>(w.ledger.alarms_sent));
    o.sample(t, "world.scout_news", -1, static_cast<double>(w.ledger.scout_news));
    o.sample(t, "world.sweeps_cut", -1, static_cast<double>(w.ledger.sweeps_cut));
    o.sample(t, "world.scouts_hired", -1, static_cast<double>(w.ledger.scouts_hired));
    o.sample(t, "world.scouts_released", -1, static_cast<double>(w.ledger.scouts_released));
    o.sample(t, "world.sworn_sweeps", -1, static_cast<double>(w.ledger.sworn_sweeps));
    o.sample(t, "world.sightings", -1, static_cast<double>(w.ledger.sightings));
    o.sample(t, "world.warnings", -1, static_cast<double>(w.ledger.warnings));
    o.sample(t, "world.garrisons", -1, static_cast<double>(w.ledger.garrisons));
    o.sample(t, "world.patrols", -1, static_cast<double>(w.ledger.patrols));
    // Risk (SYS-19, CHK-4): per sector, and its spread.
    double risk_sum = 0, risk_max = 0;
    for (std::size_t s = 0; s < w.risk.size(); ++s) {
        risk_sum += w.risk[s].risk;
        risk_max = std::max(risk_max, w.risk[s].risk);
        if (w.risk[s].risk > 0) o.sample(t, "sector.risk", static_cast<std::int64_t>(s), w.risk[s].risk);
    }
    o.sample(t, "world.mean_risk", -1, w.risk.empty() ? 0 : risk_sum / static_cast<double>(w.risk.size()));
    o.sample(t, "world.max_risk", -1, risk_max);

    // Piracy (CHK-4, CHK-9, CHK-23).
    std::int64_t pirate_planets = 0, fringe_pirates = 0, pirates = 0;
    for (const Planet& pl : w.planets) pirate_planets += pl.pirate, fringe_pirates += pl.pirate && pl.fringe;
    std::int64_t pirates_idle = 0, pirates_raiding = 0, pirate_ships = 0, pirate_fleets = 0;
    for (const Character& ch : w.characters) {
        pirates += ch.alive && ch.pirate;
        if (ch.alive && ch.pirate) {
            pirate_ships += static_cast<std::int64_t>(ch.ships.size());
            pirate_fleets += ch.ships.size() >= 2;  // more than one ship: a pirate fleet
        }
        pirates_idle += ch.alive && ch.pirate && ch.activity == Activity::Idle;
        pirates_raiding += ch.alive && ch.pirate && ch.activity == Activity::Raiding;
    }
    o.sample(t, "world.pirate_planets", -1, static_cast<double>(pirate_planets));
    o.sample(t, "world.fringe_pirate_planets", -1, static_cast<double>(fringe_pirates));
    o.sample(t, "world.pirates", -1, static_cast<double>(pirates));
    o.sample(t, "world.flips", -1, static_cast<double>(w.ledger.flips));
    o.sample(t, "world.secessions", -1, static_cast<double>(w.ledger.secessions));
    o.sample(t, "world.revolts", -1, static_cast<double>(w.ledger.revolts));  // ECO-13
    o.sample(t, "world.holds", -1, static_cast<double>(w.ledger.holds));
    o.sample(t, "world.strays", -1, static_cast<double>(w.ledger.strays));
    o.sample(t, "world.recaptures", -1, static_cast<double>(w.ledger.recaptures));
    o.sample(t, "world.turned_pirate", -1, static_cast<double>(w.ledger.turned_pirate));
    o.sample(t, "world.pirate_raids", -1, static_cast<double>(w.ledger.pirate_raids));
    o.sample(t, "world.freelance_raids", -1, static_cast<double>(w.ledger.freelance_raids));  // PIR-16
    o.sample(t, "world.pirate_deaths", -1, static_cast<double>(w.ledger.pirate_deaths));
    o.sample(t, "world.pirates_idle", -1, static_cast<double>(pirates_idle));
    o.sample(t, "world.pirates_raiding", -1, static_cast<double>(pirates_raiding));
    o.sample(t, "world.pirate_ships", -1, static_cast<double>(pirate_ships));
    o.sample(t, "world.pirate_fleets", -1, static_cast<double>(pirate_fleets));
    o.sample(t, "world.fallen_pirates", -1, static_cast<double>(w.ledger.fallen_pirates));  // PIR-17
    o.sample(t, "world.pirate_outfits", -1, w.ledger.pirate_outfits);
    o.sample(t, "world.pirate_refits", -1, static_cast<double>(w.ledger.pirate_refits));  // PIR-18
    o.sample(t, "world.bonuses", -1, static_cast<double>(w.ledger.bonuses));  // MIL-23
    o.sample(t, "world.bonus_value", -1, w.ledger.bonus_value);
    o.sample(t, "world.lures", -1, static_cast<double>(w.ledger.lures));  // MIL-24
    o.sample(t, "world.retainers", -1, static_cast<double>(w.ledger.retainers));  // TRD-19
    o.sample(t, "world.conquest_votes", -1, static_cast<double>(w.ledger.conquest_votes));  // FAC-18
    o.sample(t, "world.votes_lost", -1, static_cast<double>(w.ledger.votes_lost));
    o.sample(t, "world.conquest_overrules", -1, static_cast<double>(w.ledger.conquest_overrules));  // FAC-19
    o.sample(t, "world.war_vetoes", -1, static_cast<double>(w.ledger.war_vetoes));
    o.sample(t, "world.wars_forced", -1, static_cast<double>(w.ledger.wars_forced));
    o.sample(t, "world.peace_grudges", -1, static_cast<double>(w.ledger.peace_grudges));
    o.sample(t, "world.ambition_rebellions", -1, static_cast<double>(w.ledger.ambition_rebellions));  // FAC-20
    std::vector<std::int64_t> faction_size(w.planets.size(), 0);  // planets by faction, for CHK-30b
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) ++faction_size[static_cast<std::size_t>(fealty::root_of(w, p))];
    o.sample(t, "world.biggest_faction", -1,
             faction_size.empty() ? 0 : static_cast<double>(*std::max_element(faction_size.begin(), faction_size.end())) / static_cast<double>(faction_size.size()));
    o.sample(t, "world.authority_contracts", -1, static_cast<double>(w.ledger.authority_contracts));
    // Smuggling and policing (CHK-10, CHK-24).
    double policing = 0, contraband = 0;
    for (const Planet& pl : w.planets) policing += pl.policing, contraband += pl.pirate ? 0 : pl.contraband_avg * pl.population;
    o.sample(t, "world.policing_spend", -1, policing);
    o.sample(t, "world.lawful_contraband", -1, contraband);
    o.sample(t, "world.offers", -1, static_cast<double>(w.ledger.offers));
    o.sample(t, "world.smuggled_runs", -1, static_cast<double>(w.ledger.smuggled_runs));
    o.sample(t, "world.merchant_runs", -1, static_cast<double>(w.ledger.merchant_runs));
    o.sample(t, "world.legal_runs", -1, static_cast<double>(w.ledger.legal_runs));
    o.sample(t, "world.smuggled", -1, w.ledger.smuggled);
    o.sample(t, "world.smuggler_profit", -1, w.ledger.smuggler_profit);
    o.sample(t, "world.inspections", -1, static_cast<double>(w.ledger.inspections));
    o.sample(t, "world.caught", -1, static_cast<double>(w.ledger.caught));
    o.sample(t, "world.confiscated", -1, w.ledger.confiscated);
    // Spies (EXP-4).
    std::int64_t spies_now = 0;
    for (const Contract& k : w.contracts) spies_now += k.alive && k.kind == ContractKind::Spy;
    o.sample(t, "world.spies", -1, static_cast<double>(spies_now));
    o.sample(t, "world.spies_hired", -1, static_cast<double>(w.ledger.spies_hired));
    o.sample(t, "world.spy_visits", -1, static_cast<double>(w.ledger.spy_visits));
    o.sample(t, "world.musters_seen", -1, static_cast<double>(w.ledger.musters_seen));
    o.sample(t, "world.spies_caught", -1, static_cast<double>(w.ledger.spies_caught));
    o.sample(t, "world.fires", -1, static_cast<double>(w.ledger.fires));
    o.sample(t, "world.trips", -1, static_cast<double>(w.ledger.trips));
    o.sample(t, "world.trade_profit", -1, w.ledger.trade_profit);
    o.sample(t, "world.running_costs", -1, w.ledger.running_costs);
    o.sample(t, "world.fuel", -1, w.ledger.fuel);
    o.sample(t, "world.ships_bought", -1, w.ledger.ships_bought);
    o.sample(t, "world.courier_runs", -1, w.ledger.courier_runs);
    o.sample(t, "world.missions_posted", -1, static_cast<double>(w.ledger.missions_posted));
    o.sample(t, "world.missions_done", -1, static_cast<double>(w.ledger.missions_done));
    o.sample(t, "world.missions_expired", -1, static_cast<double>(w.ledger.missions_expired));
    o.sample(t, "world.meetings_shared", -1, static_cast<double>(w.ledger.meetings_shared));
    for (int g = 0; g < kLawfulGoodCount; ++g) {
        const double m = std::max(1.0, markets[at(g)]);
        const double mean = price_sum[at(g)] / m;
        const double var = std::max(0.0, price_sq[at(g)] / m - mean * mean);
        o.sample(t, "good.price_cv", g, mean > 0 ? std::sqrt(var) / mean : 0);  // dispersion (CHK-14)
        o.sample(t, "good.stock", g, stock[at(g)]);
        o.sample(t, "good.produced", g, w.ledger.produced[at(g)]);
        o.sample(t, "good.consumed", g, w.ledger.consumed[at(g)]);
        o.sample(t, "good.traded", g, w.ledger.traded[at(g)]);
    }
}

// The world's daily cadence (TIM-3): metrics, then the event roll (SYS-4), then
// osmosis (SYS-6). Each planet's own day runs from its PlanetDay event.
void on_daily_tick(World& w, Observer* observer) {
    if (observer) sample_metrics(w, *observer);
    events::roll(w, observer);
    osmosis::run(w);
    economy::new_money(w);
    chars::daily(w, observer);
    risk::daily(w);
    board::daily(w);
    diplomacy::daily(w, observer);  // DIP-3
    armadas::pay_day(w, observer);  // MIL-28
    armadas::heed(w, observer);
    for (std::size_t i = 0; i < w.players.size(); ++i) service::daily(w, w.players[i].character, observer);  // CHR-22, for each player
    if (day_of(w.now) % 7 == 0) {
        authority::weekly(w, observer);
        info::forget(w);  // INF-5
        merchant::update_guesses(w);  // INF-5, guess round
    }
}

void on_debug_ping(World& w, const Event& e) {
    ++w.ping_fires[at(static_cast<Id>(e.record))];
    Event next = e;
    next.time = w.now + w.rng[Stream::Debug].uniform_int(kPingMin, kPingMax);
    w.events.push(next);
}

void dispatch(World& w, const Event& e, Observer* observer) {
    const auto record = static_cast<Id>(e.record);
    switch (e.kind) {
        case EventKind::DailyTick:
            on_daily_tick(w, observer);
            break;
        case EventKind::DebugPing:
            on_debug_ping(w, e);
            break;
        case EventKind::PlanetDay:
            economy::planet_day(w, record, observer);
            missions::post_orders(w, record, observer);  // MSN-15
            break;
        case EventKind::PlanetLabour:
            economy::planet_labour(w, record);
            break;
        case EventKind::PlanetPayment:
            governor::monthly(w, record, observer);
            break;
        case EventKind::WorldEventEnd:
            events::end(w, record, observer);
            break;
        case EventKind::CharDecide:
            chars::decide(w, record, static_cast<std::uint32_t>(e.a), observer);
            break;
        case EventKind::CharArrive:
            move::on_arrive(w, record, static_cast<std::uint32_t>(e.a), observer);
            break;
        case EventKind::KinematicStep:
            gates::boost_step(w, observer);
            encounters::step(w, observer);
            break;
        case EventKind::CourierDue:
            info::courier_due(w, record, observer);
            break;
        case EventKind::CourierArrive:
            info::courier_arrive(w, record, observer);
            break;
        case EventKind::MissionExpire:
            missions::expire(w, record, observer);
            break;
        case EventKind::MissionDeadline:
            missions::deadline(w, record, observer);
            break;
        case EventKind::GovernorWeekly:
            governor::weekly(w, record, observer);
            break;
        case EventKind::ArmyMuster:
            armies::muster_deadline(w, record, static_cast<std::uint32_t>(e.a), observer);
            break;
        case EventKind::ArmyArrive:
            armies::on_arrive(w, record, static_cast<std::uint32_t>(e.a), observer);
            break;
        case EventKind::BattleRound:
            combat::round(w, record, observer);
            break;
        case EventKind::SiegeRound:
            armies::siege_round(w, record, observer);
            break;
        case EventKind::CallForHelp:
            armies::call_for_help(w, record, static_cast<Id>(e.a), observer);
            break;
        case EventKind::ThreatWarning:
            threats::warning(w, record, static_cast<Id>(e.a), static_cast<Id>(e.b), observer);
            break;
        case EventKind::ArmadaCall:
            armadas::heard(w, record, static_cast<Id>(e.a));
            break;
        case EventKind::GuardCall:
            civil::asked(w, record, static_cast<Id>(e.a), observer);
            break;
        case EventKind::LoanEnd:
            loans::expire(w, record, observer);
            break;
        case EventKind::ReliefRequest:
            relief::request(w, record, static_cast<Id>(e.a), observer);
            break;
        case EventKind::ReliefAnswer:
            relief::answer(w, record, e.a != 0, static_cast<Id>(e.b), observer);
            break;
        case EventKind::GiftArrive:
            court::gift_arrives(w, record, static_cast<Id>(e.a), static_cast<double>(e.b), observer);
            break;
        case EventKind::RumourArrive:
            court::rumour_arrives(w, record, static_cast<Id>(e.a), static_cast<Id>(e.b), observer);
            break;
    }
}

}  // namespace

void rebuild_derived(World& w) {
    Derived& d = w.derived;
    d = Derived{};
    d.planet_count = w.planets.size();
    travel::Routes routes = travel::planet_routes(w);
    d.travel_days = std::move(routes.days);
    d.route_pred = std::move(routes.pred);
    d.route_via = std::move(routes.via);
    d.route_sums.assign(d.planet_count * d.planet_count, {});
    d.route_risk_sectors.assign(d.planet_count * d.planet_count, {});
    for (Id a = 0; a < static_cast<Id>(d.planet_count); ++a) {
        for (Id b = 0; b < static_cast<Id>(d.planet_count); ++b) {
            if (a == b) continue;
            const std::size_t k = at(a) * d.planet_count + at(b);
            Derived::RouteSum& s = d.route_sums[k];
            std::vector<Id>& sectors = d.route_risk_sectors[k];
            for (const Leg& l : move::route_legs(w, a, b)) {
                if (l.kind == LegKind::Space || l.kind == LegKind::Boost) {
                    // A boost lane can go dark (WLD-9), so its sectors count toward the risk.
                    (l.kind == LegKind::Space ? s.space : s.boost) += std::hypot(l.x1 - l.x0, l.y1 - l.y0);
                    sectors.push_back(risk::sector_at(w.map, l.x0, l.y0));
                    sectors.push_back(risk::sector_at(w.map, l.x1, l.y1));
                }
                if (l.kind == LegKind::Lattice) s.lattice += l.lattice_length;
                if (l.kind == LegKind::Hop) ++s.hops;
            }
            std::sort(sectors.begin(), sectors.end());
            sectors.erase(std::unique(sectors.begin(), sectors.end()), sectors.end());
        }
    }
    // Off the Lattice (TRD-18): open space and hop lanes, summed along each route.
    {
        travel::Routes space = travel::planet_routes(w, false);
        const std::size_t np = d.planet_count, n = np + w.map.nodes.size();
        auto pos = [&](std::size_t v) {
            return v < np ? std::pair{w.planets[v].x, w.planets[v].y} : std::pair{w.map.nodes[v - np].x, w.map.nodes[v - np].y};
        };
        d.space_days = std::move(space.days);
        d.space_sums.assign(np * np, {});
        for (std::size_t a = 0; a < np; ++a) {
            const std::int32_t* pred = &space.pred[a * n];
            const std::uint8_t* via = &space.via[a * n];
            for (std::size_t b = 0; b < np; ++b) {
                Derived::RouteSum& s = d.space_sums[a * np + b];
                for (std::size_t v = b; v != a && pred[v] >= 0; v = static_cast<std::size_t>(pred[v])) {
                    const auto u = static_cast<std::size_t>(pred[v]);
                    if (static_cast<LegKind>(via[v]) == LegKind::Hop) {
                        ++s.hops;
                    } else {
                        const auto [ux, uy] = pos(u);
                        const auto [vx, vy] = pos(v);
                        const double far = std::hypot(vx - ux, vy - uy);
                        const double own = static_cast<LegKind>(via[v]) == LegKind::Boost ? travel::boost_space(w, far) : far;
                        s.space += own, s.boost += far - own;
                    }
                }
            }
        }
    }
    {
        const std::size_t np = d.planet_count, n = np + w.map.nodes.size();
        d.off_pred.assign(np * n, -1);
        d.off_via.assign(np * n, LegKind::Space);
        for (std::size_t a = 0; a < np; ++a) {
            const travel::Tree t = travel::tree_avoiding(w, static_cast<Id>(a), {}, true, false);
            std::copy(t.pred.begin(), t.pred.end(), d.off_pred.begin() + static_cast<std::ptrdiff_t>(a * n));
            std::copy(t.via.begin(), t.via.end(), d.off_via.begin() + static_cast<std::ptrdiff_t>(a * n));
        }
    }
    d.space_risk_sectors.assign(d.planet_count * d.planet_count, {});
    for (Id a = 0; a < static_cast<Id>(d.planet_count); ++a) {
        for (Id b = 0; b < static_cast<Id>(d.planet_count); ++b) {
            if (a == b) continue;
            std::vector<Id>& sectors = d.space_risk_sectors[at(a) * d.planet_count + at(b)];
            for (const Leg& l : move::plan(w, kNone, a, b, nullptr, false)) {
                sectors.push_back(risk::sector_at(w.map, l.x0, l.y0));
                sectors.push_back(risk::sector_at(w.map, l.x1, l.y1));
            }
            std::sort(sectors.begin(), sectors.end());
            sectors.erase(std::unique(sectors.begin(), sectors.end()), sectors.end());
        }
    }
    d.osmosis_pairs = osmosis::pairs(w);
    d.culture_shares.reserve(w.map.sectors.size());
    for (Id s = 0; s < static_cast<Id>(w.map.sectors.size()); ++s) d.culture_shares.push_back(gen::culture_shares(w, s));
    d.region_planets.assign(w.map.regions.size(), {});
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) d.region_planets[at(w.planets[at(p)].region)].push_back(p);
}

World new_world(const Config& config, std::uint64_t seed) {
    validate(config);
    World world;
    world.config = config;
    world.seed = seed;
    world.rng = RngStreams::from_seed(seed);

    gen::generate(world);
    world.risk.assign(world.map.sectors.size(), {});
    world.gates.assign(world.map.nodes.size(), {});
    economy::init_state(world);
    projects::seed(world);
    rebuild_derived(world);
    chars::populate(world);
    board::open(world);

    world.events.push({.time = 0, .phase = Phase::Cadence, .kind = EventKind::DailyTick, .period = kDay});
    economy::schedule(world);
    const Time step = config.time.space_step_minutes * kMinute;
    world.events.push({.time = step, .phase = Phase::Kinematic, .kind = EventKind::KinematicStep, .period = step});
    info::schedule_couriers(world);
    governor::schedule(world);

    world.ping_fires.assign(static_cast<std::size_t>(config.debug.pings), 0);
    for (std::int64_t i = 0; i < config.debug.pings; ++i) {
        world.events.push({.time = world.rng[Stream::Debug].uniform_int(0, kPingMax - 1),
                           .kind = EventKind::DebugPing,
                           .record = i});
    }
    return world;
}

void advance(World& world, Time dt, Observer* observer) {
    assert(dt >= 0);
    const Time end = world.now + dt;
    while (!world.events.empty() && world.events.top().time < end) {
        Event e = world.events.pop();
        assert(e.time >= world.now);
        world.now = e.time;
        dispatch(world, e, observer);
        ++world.events_processed;
        if (e.period > 0) {
            e.time += e.period;
            world.events.push(e);
        }
    }
    world.now = end;
}

}  // namespace lattice
