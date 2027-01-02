#pragma once

#include <array>
#include <cstdint>
#include <stdexcept>
#include <string>
#include <string_view>
#include <utility>

#include "lattice/goods.hpp"

namespace lattice {

// Every tunable the simulation reads (ARC-7). Defaults are the starting values in
// docs/spec/sim/tunables.md; keep the two in step. Keys are added as milestones need
// them. The defaults build a development-size world (GEN-1); sim/configs/v1.toml
// overrides the sizes for a v1 world.
struct Config {
    struct Clock {
        double real_seconds_per_day = 60;     // rendered clock (WLD-15)
        std::int64_t space_step_minutes = 60;  // open-space step (TIM-6)
        std::int64_t battle_round_hours = 1;   // SYS-14
        std::int64_t labour_days = 7;          // cadences (TIM-3)
        std::int64_t budget_days = 7;
        std::int64_t diplomacy_days = 7;
        std::int64_t payment_days = 30;

        friend bool operator==(const Clock&, const Clock&) = default;
    } time;

    struct Debug {
        // Records that ping at random intervals, to exercise the event queue and the
        // RNG streams. Scaffolding from MS-1; 0 in real runs.
        std::int64_t pings = 0;

        friend bool operator==(const Debug&, const Debug&) = default;
    } debug;

    // Per good (MOD-1). Which keys a good has depends on its kind; see for_each_field.
    struct GoodParams {
        double base_price = 10;    // price at reserve
        double reserve_days = 30;  // reserve target in days of consumption
        double k = 1.5;            // price exponent
        double consumption = 0;    // per thousand per day (life support, contraband)
        double yield = 1;          // output per unit of labour, against life support's (SYS-2)
        double input = 1;          // of each input, per unit made (PRD-13); goods with a recipe
        // A luxury's full use counts potency full uses toward growth (PRD-2, amber round), and
        // the better goes first (lux.prefer). What it's worth is its base_price.
        double potency = 1;
        // PRD-19 (proposed, deposit round): a luxury with deposits is mined at that many
        // planets, fringe ones first, from nothing else, and made nowhere else; 0 is
        // crafted by manufacturers.
        std::int64_t deposits = 0;

        friend bool operator==(const GoodParams&, const GoodParams&) = default;
    };
    // Luxuries take their use from happy.need, and their happiness from happy.lux (SYS-1).
    // *(supply-chain round)* At base price, inputs paid at base, a high maker earns: raws
    // 12 x 0.2 = 2.4, components (21 - 2 x 0.5 x 12) x 0.4 / 3 = 1.2, luxuries (30 - 2 x 0.5 x
    // 21) x 0.4 / 3 = 1.2, fuel (8 - 0.5 x 12) x 0.6 = 1.2, parts (20 - 3 x 0.2 x 21) x 0.24 =
    // 1.8, against prod.idle_earn 0.5. Extraction earns twice the rest because every tier's
    // carriers take a cut. A luxury takes 7.5 + 7.5 + 5 = 20 worker-days. All the chain's
    // yields were cut together by 0.6 in part 4, so each layer runs a little short
    // of what the next could use and none is glutted (PRD-13). Inputs of half a unit keep
    // the value per unit carried up. A luxury mined at a deposit takes 7.5 worker-days, its
    // inputs aside (PRD-19). Life support's yield stays 1, so a specialist feeds 25
    // (prod.labour_per_capita).
    std::array<GoodParams, kGoodCount> goods = {{
        {10, 30, 1.5, 1.0, 1, 1},           // food
        {10, 30, 1.5, 1.0, 1, 1},           // water
        {10, 30, 1.5, 1.0, 1, 1},           // oxygen
        {12, 15, 1.0, 0, 0.2, 1},           // metals
        {12, 15, 1.0, 0, 0.2, 1},           // silicates
        {12, 15, 1.0, 0, 0.2, 1},           // carbon
        {12, 15, 1.0, 0, 0.2, 1},           // volatiles
        {12, 15, 1.0, 0, 0.2, 1},           // rare earths
        {12, 15, 1.0, 0, 0.2, 1},           // lattice ore
        {21, 15, 1.0, 0, 0.4 / 3, 0.5},     // alloys
        {21, 15, 1.0, 0, 0.4 / 3, 0.5},     // ceramics
        {21, 15, 1.0, 0, 0.4 / 3, 0.5},     // polymers
        {21, 15, 1.0, 0, 0.4 / 3, 0.5},     // chemicals
        {21, 15, 1.0, 0, 0.4 / 3, 0.5},     // circuits
        {21, 15, 1.0, 0, 0.4 / 3, 0.5},     // fibres
        {21, 15, 1.0, 0, 0.4 / 3, 0.5},     // resonators
        {21, 15, 1.0, 0, 0.4 / 3, 0.5},     // essences
        {8, 15, 1.0, 0.005, 0.6, 0.5},      // fuel: consumption is the use held for regardless (ECO-11)
        {30, 15, 1.0, 0, 0.4 / 3, 0.5},     // wine
        {30, 15, 1.0, 0, 0.4 / 3, 0.5},     // spice
        {30, 15, 1.0, 0, 0.4 / 3, 0.5},     // silk
        {30, 15, 1.0, 0, 0.4 / 3, 0.5},     // tea
        {60, 15, 1.0, 0, 0.4 / 3, 0.5, 2, 2},  // perfume: mined at 2 deposits (PRD-19)
        {30, 15, 1.0, 0, 0.4 / 3, 0.5},     // glassware
        {60, 15, 1.0, 0, 0.4 / 3, 0.5, 2, 2},  // crystal: mined at 2 deposits (PRD-19)
        {60, 15, 1.0, 0, 0.4 / 3, 0.5, 2, 2},  // amber: mined at 2 deposits (PRD-19)
        {20, 30, 1.0, 0.05, 0.24, 0.2},     // parts (materiel): consumption is the use held for regardless
        {60, 15, 1.0, 0.2, 0.2, 1},         // stims (contraband)
    }};

    struct Price {
        double min = 0.2;      // clamp on price / base
        double max = 5;
        double spread = 0.06;  // ask-bid spread
        double chunk = 0.05;   // trade chunk as a share of reserve (slippage)
        double sell_floor = 0.5;  // share of reserve below which life support isn't sold to traders (ECO-2)
        // PRD-10 (proposed, wealth round): a maker asks at least this share of the mean
        // price it knows elsewhere, and holds a reserve smaller by up to maker_reserve the
        // better it makes the good (all of it at a high tier).
        double export_share = 0.2;
        double maker_reserve = 0.5;
        // And this share for a luxury mined at a deposit, which no one else can make (PRD-19).
        // Rather than sell for less it makes less: none once it holds twice mined_days of all
        // it could make.
        double mined_share = 0.35;
        double mined_days = 10;

        friend bool operator==(const Price&, const Price&) = default;
    } price;

    // Where a yard finds the parts it lacks (ECO-6): planets this near, down to a share of their
    // reserve, for a share of the parts' base price and another for each day they're away.
    struct Yard {
        double reach_days = 13.5;
        double keep = 0.25;
        double handling = 0.1, carriage = 0.03;

        friend bool operator==(const Yard&, const Yard&) = default;
    } yard;

    struct Econ {
        double tax = 0.05;           // transaction tax, on merchants only (ECO-3)
        double mined_duty = 0.15;    // more on a mined luxury where it's mined, on whoever buys it there (PRD-19)
        double levy = 0.15;          // the treasury's share of what citizens make beyond their life support (ECO-18)
        double levy_min = 0.05, levy_max = 0.3, tax_max = 0.15;  // what the player can set the two to at a planet of theirs (CHR-24)
        double money_days = 30;      // days of a normal day's use, at base prices, citizens hold when prices are at base (PRD-10)
        double money_close_days = 30;  // new money closes 1 / this of the gap to a steady money per head a day (ECO-1)
        double op_per_capita = 0;    // operating cost per thousand per month (ECO-4): none for now

        friend bool operator==(const Econ&, const Econ&) = default;
    } econ;

    struct Pop {
        double growth_rate = 0.0005;  // daily growth of a happy planet, at pop.full_happy
        double shrink_rate = 0.002;   // daily shrink at total shortfall
        double full_happy = 0.45;     // happiness at which growth is full; none at neutral or below (PRD-2)
        double crowding = 8000;       // thousands of people at which crowding costs civil.crowd of order (PRD-2, PRD-22); 0 off
        double growth_factor_min = 0.5;
        double growth_factor_max = 1.5;
        std::int64_t contraband_window = 30;

        friend bool operator==(const Pop&, const Pop&) = default;
    } pop;

    struct Lux {
        double eat_share = 0.05;  // of the household stockpile used up a day (PRD-20)
        double prefer = 0;        // the better go first: used up at a rate in proportion to potency ^ this, as much in all (PRD-20)
        double normal = 0.5;      // full uses a day of each luxury when its price is at base (PRD-10)
        double first_own = 0.3;   // sets the price of a luxury wholly gone: worth ~ 1 / (held + this x normal), by kind,
        double first_all = 0.1;   // and by all luxuries together
        double fed_fill = 0.5;    // life support under this share of its reserve makes luxuries worth less: it comes first

        friend bool operator==(const Lux&, const Lux&) = default;
    } lux;

    // Happiness (PRD-4, PRD-5, SYS-1): signed, 0 neutral, settling toward a target.
    struct Happy {
        double need = 0.1;         // each luxury's full use, per thousand per day
        double base = -0.3;        // target with no luxuries
        double lux = 0.25;         // target per luxury, x ln(1 + use / need)
        double contraband = 0.5;   // the same for contraband (PRD-6)
        double hunger = 1;         // target lost at total life-support shortfall
        double settle_days = 30;   // days to close most of the gap to the target
        double scale = 0.5;        // happiness at which effects are about 3/4 of full size
        double p_up = 0.3, p_down = 0.2;  // productivity's ceiling and floor

        friend bool operator==(const Happy&, const Happy&) = default;
    } happy;

    struct Prod {
        // Output per worker by efficiency (PRD-7, production round): a planet's three drawn
        // goods at high, medium and low; every other life-support good and parts at the
        // floor; every other luxury not at all. Contraband, on a pirate planet, at high.
        double eff_high = 1;
        double eff_medium = 0.6;
        double eff_low = 0.35;
        double eff_floor = 0.2;
        double labour_per_capita = 25;  // 5 before the production round, when every slot made as much
        double labour_shift = 0.2;      // share of the gap to the target labour closed each time.labour_days (PRD-9)
        double labour_sharpness = 4;    // target labour x (what a worker earns)^this: workers differ, so it spreads (PRD-9)
        double idle_earn = 0.5;         // what leisure is worth to a worker, against price x yield x efficiency: below it labour idles (PRD-9)
        double floor_days = 10;         // life-support stock, in days of use, below which its labour covers the use at once
        double retool_rate = 0.02;      // share of the gap to its labour's split a retooler's skill closes each time.labour_days (PRD-16)
        double skill_budget = 2.4;      // the least skill above the floor a refiner or manufacturer has in all (PRD-16)
        double sales_share = 0.25;      // a maker prices its raws, components and fuel against this share of its full output (SYS-3)

        friend bool operator==(const Prod&, const Prod&) = default;
    } prod;

    struct Events {
        double drought_p = 0.0005;
        std::int64_t drought_days = 30;
        double bumper_p = 0.0005;
        std::int64_t bumper_days = 15;
        double bumper_mult = 1.3;      // output x this in a bumper year
        double drought_mult = 0.5;     // and x this in a drought (production round; was a tier down)
        double festival_p = 0.0005;
        std::int64_t festival_days = 14;
        double festival_mult = 1.5;
        double region_drought_p = 0.0002;

        friend bool operator==(const Events&, const Events&) = default;
    } event;

    struct Osmosis {
        double range_days = 2.7;
        double rate = 0.15;  // 0.01 until round 4, 0.2 until the boost lane round (SYS-6)
        double falloff = 2;
        double max_close = 0.5;

        friend bool operator==(const Osmosis&, const Osmosis&) = default;
    } osmosis;

    struct Fuel {
        // Fuel is a good (ECO-11, supply-chain round part 2): a ship buys it where it sets
        // off onto the Lattice. Was a fixed price by distance from a seat (GEN-7), sunk.
        double burn = 0.27;      // units per sector width on the Lattice, per ship
        double emergency = 5;    // × base: what a planet hasn't got, from the Authority's depot, a sink

        friend bool operator==(const Fuel&, const Fuel&) = default;
    } fuel;

    // Reference travel speeds (TIM-4), in sector widths per game day. Ships get their
    // own open-space speeds with ship variants (MS-3); these time osmosis and planning.
    struct Travel {
        double lattice_speed = 1.11;  // a sector's width of the Lattice is about 1.56 km (WLD-3)
        double space_speed = 0.1875;
        double hop_days = 0.25;
        double boost_speed = 2.5;  // a gate's boost lane, whatever the ship (WLD-9); 0: none
        double boost_gap = 0.025;  // open space flown at each end of a boost lane, sector widths (WLD-9)

        friend bool operator==(const Travel&, const Travel&) = default;
    } travel;

    struct Char {
        std::int64_t target = 500;  // dev 500, v1 2,000
        std::int64_t spawn_per_day = 3;
        double start_wealth = 2000;
        double start_standing = 15;  // a new character's standing with the faction it's born in (REL-5)
        double warriors = 0.5;  // the share of characters, the boldest, who'd rather fight than trade (CHR-11)
        std::int64_t broke_days = 14;

        friend bool operator==(const Char&, const Char&) = default;
    } chars;

    // Preset ships (MOD-1, CHR-12, CHR-13), varied per culture. In ShipClass's order; a ship with a bay
    // counts what's in it.
    struct ShipClassParams {
        double combat = 0;
        double cargo = 0;  // tons
        double speed = 0;  // sector widths per day in open space
        double price = 0;
        double crew = 0;   // average hands, not tracked one by one (CHR-9)

        friend bool operator==(const ShipClassParams&, const ShipClassParams&) = default;
    };
    struct Ship {
        std::array<ShipClassParams, 30> classes = {{  // kShipClassCount (model.hpp)
            {0.5, 50, 0.3, 8000, 2},        // shuttle
            {0.7, 900, 0.3, 15000, 3},      // heavy shuttle
            {0.5, 500, 0.2625, 11000, 2},      // lattice shuttle
            {1.5, 3500, 0.275, 40000, 5},     // hauler
            {3, 9000, 0.225, 100000, 9},      // heavy hauler
            {0.4, 2000, 0.1875, 45000, 4},     // freighter
            {0.8, 5000, 0.15, 115000, 8},    // heavy freighter
            {2, 20, 0.375, 14000, 2},          // scout
            {5, 40, 0.4, 40000, 4},         // advanced scout
            {4, 20, 0.325, 18000, 2},         // fighter
            {10, 40, 0.2875, 50000, 12},       // gunboat
            {28, 150, 0.2375, 180000, 45},     // warship, with 2 fighters
            {80, 400, 0.1875, 580000, 140},    // capital ship, with 2 gunboats
            // The cultures' own (MIL-34). Until the round is balanced each has the figures of the Authority's ship whose place it takes.
            {3.4, 20, 0.374, 16200, 2},        // piglet: the Smaxians are fast, short of reach and a tenth cheaper (MIL-34)
            {8.5, 40, 0.331, 45000, 12},       // warthog
            {1.7, 20, 0.431, 12600, 2},        // Smaxian scout
            {4.25, 40, 0.46, 36000, 4},        // destroyer
            {23.8, 150, 0.273, 162000, 45},    // war boar
            {23.8, 150, 0.273, 162000, 45},    // cruiser, with 2 piglets
            {68, 400, 0.216, 522000, 140},     // battle command, with 2 warthogs
            {13, 40, 0.2, 50000, 12},          // weapon master: the Traxians are slow and hit hard (MIL-34)
            {13, 40, 0.2, 50000, 12},          // siege master
            {104, 400, 0.13, 580000, 140},     // battleship, with a weapon master and a siege master
            {4, 20, 0.325, 18000, 2},          // wasp
            {4, 20, 0.325, 18000, 2},          // hornet
            {10, 40, 0.2875, 50000, 12},       // mantis
            {28, 150, 0.2375, 180000, 45},     // dragonfly
            {80, 400, 0.1875, 580000, 140},    // light carrier, with 2 wasps and 2 hornets
            {80, 400, 0.1875, 580000, 140},    // heavy carrier, with 2 dragonflies
            {0.5, 500, 0.2625, 11000, 2},      // caterpillar
        }};
        double culture_spread = 0.15;  // each culture's variant is within +- this
        // What a yard has for sale (WLD-17, WLD-28, MIL-34): the chance of each ship, drawn again every stock_days. It goes by who the
        // people of the place are. By default everything a region builds is always there; v1.toml says otherwise.
        double stock_own = 1;      // a culture's ship, where the people are all that culture's; less by its share of them elsewhere
        double stock_common = 1;   // the Authority's, where none of the people are its own; up to stock_own where all are
        double stock_border = 0;   // above 0, people live over a border (WLD-28). The figure itself no longer counts: it was a chance
        double border_reach = 3;   // sectors from a border at which the people are all one culture's
        double stock_days = 20;
        double resale = 0.5;           // share of the price a sold ship returns
        // Insurance in the price (CHR-21): a buyer pays price x (1 + premium), and the ship
        // is covered for price x payout if it's destroyed. The premium is sunk with the
        // price; the payout is free money (MSN-5).
        double insurance_premium = 0.3;
        double insurance_payout = 0.35;

        friend bool operator==(const Ship&, const Ship&) = default;
    } ship;

    struct Fleet {
        // Upkeep per ship per day (SYS-21): its price x maintenance a year, plus its class's
        // crew x crew_wage.
        double maintenance = 0.1;
        double crew_wage = 0;  // economy round: 0, was 1
        // SYS-21 (proposed, economy round): maintenance is paid to the planet the fleet is
        // at, or last landed at, instead of sunk.
        bool upkeep_to_port = true;
        double munitions_per_power = 30;  // after a battle, per combat power (MIL-4)
        double mend = 0.2;  // of a ship's price, to mend it from a wreck in the middle of a siege (MIL-10)
        std::int64_t max_ships = 4;  // a warrior's (SYS-8); a merchant's most follows its ships

        friend bool operator==(const Fleet&, const Fleet&) = default;
    } fleet;

    struct Merchant {
        std::int64_t candidates = 0;  // nearest known markets a trip is planned among; 0 all (SYS-7; 12 until the supply-chain round)
        double min_score = 50;
        double loss_rate = 0.1;
        double threat_ref = 5;
        double meet_rate = 0.2;    // how often a trip is set on, per unit of risk on its way (SYS-7)
        double info_value = 300;   // per month
        double salary = 600;       // per month, offered by every root (MS-4: the budget sets it)
        double per_planet = 1;     // salaried merchants a root wants per faction planet
        double stale_days = 30;    // older prices send an explorer to look again
        double price_fade = 0.01;  // it counts on this much less of a sale price per day of its age (SYS-7)
        double drop_days = 1;      // what a market won't take goes on to one this near it; 0 none (SYS-7, economy round)
        // Map knowledge (INF-5, guess round): a market it has no news of is guessed from
        // the world's prices for a good, fitted weekly to days from the nearest maker; it
        // counts on guess_fetch of a guessed sale price (0: no guesses).
        double guess_fetch = 0;
        // A merchant picks among its trips paying within choice_band of its best, more
        // likely the more they pay (SYS-7, guess round); 0 always the best.
        double choice_band = 0;
        // A ship is weighed by the best trips from here and from this many of the known
        // markets nearest here, each counting the time to get there (SYS-8, economy round).
        std::int64_t ship_markets = 6;
        double weigh_days = 0;  // 0 = at every stop; a merchant saving for a hull with a drive weighs a hauler again after this long (SYS-8)
        // TRD-4: a day with nothing worth doing, and it moves on to a planet this near (by
        // its own travel time), weighted by population, to look there.
        double wander_after_days = 1;
        double wander_days = 3;
        double dock_hours = 6;     // time spent at each stop (TRD-12)

        friend bool operator==(const Merchant&, const Merchant&) = default;
    } merchant;

    struct MissionParams {
        double pay_growth = 0.05;
        std::int64_t expiry_days = 30;
        double courier_pay = 150;  // per day of the expected trip
        double courier_standing = 10;  // faction standing a courier run needs (REL-5, MSN-2)
        double scout_pay = 300;
        double deadline_mult = 3;  // a taken mission's deadline, in multiples of its reference days (MSN-3)
        // It shrinks while the mission waits, evenly, to rush_mult once it has waited rush_age of the time it's
        // posted for: from then on it's a rush.
        double rush_age = 0.5;
        // A border scout's reference days are a freighter's, and its rush is for faster ships.
        double rush_mult = 1.25;
        double rush_scout = 0.7;

        friend bool operator==(const MissionParams&, const MissionParams&) = default;
    } mission;

    // Passenger runs (MSN-13): one-way trips for characters flying a single tier-1 hull,
    // paid as free money (MSN-5).
    struct Passenger {
        double fare = 40;              // per day of the expected one-way trip
        std::int64_t per_planet = 2;   // open runs a planet keeps posted
        double max_days = 4;           // farthest destination, in reference travel days
        std::int64_t expiry_days = 7;
        double rush_age = 0.8;         // the share of that after which it's a rush: people are in less of a hurry than goods
        // Errands (MSN-14): a bottom-rung character that finds nothing waits a random
        // wait_min_days to wait_max_days, then its planet posts a run for it.
        double wait_min_days = 0.5;
        double wait_max_days = 2;

        friend bool operator==(const Passenger&, const Passenger&) = default;
    } passenger;

    // Migrants (MSN-16): people leave an unhappy planet, only by ship.
    struct Migrate {
        double share = 0.01;      // of a miserable planet's people who give up on it a week, x its misery
        double patience = 0.05;   // the most of its people waiting at the port at once
        double load = 2;          // thousands a run asks for
        double per_ton = 0.015;   // thousands a ton of hold takes
        double max_days = 8;      // how far they'd go
        double margin = 0.1;      // how much happier it has to look

        friend bool operator==(const Migrate&, const Migrate&) = default;
    } migrate;

    // Trading houses (TRD-20).
    struct House {
        double hold = 9000;      // the most tons a charter asks for: a heavy hauler's
        double least = 400;      // the hold it asks for, or half the load's if that's less: a small ship takes part of it, for part of the fee
        double stake = 0.25;     // of the treasury beyond a month's costs, the most in one trip
        double fee_day = 60;     // the captain's fee: a day, and a day for each ton,
        double fee_ton = 0.1;    // x (1 + the believed risk of loss)
        double min_profit = 100; // the least a trip has to promise after the fee
        std::int64_t stops = 3;  // markets a captain tries to sell its load at before it turns for home
        double detour = 5;       // days out of its way it goes to do so
        double learn = 0.2;      // how far each trip moves what the steward expects of a promise

        friend bool operator==(const House&, const House&) = default;
    } house;

    // Supply orders (MSN-15): a lawful planet short of a life-support good sends an order
    // to the nearest producer it knows of, by courier mission, and the producer's board
    // posts the delivery.
    struct Order {
        double trigger_fill = 0.6;     // orders when stock plus what's on order falls below this share of reserve
        double courier_pay = 50;       // per day of the courier's expected one-way trip, from the issuer's treasury
        double price_share = 0.5;      // the fixed price offered, as a share of its own price when it orders: it takes the market's risk
        double courier_wait_days = 3;  // untaken this long past the trip's own days, the order arrives anyway
        std::int64_t supply_days = 30; // an untaken delivery is given up after this

        friend bool operator==(const Order&, const Order&) = default;
    } order;

    // The Trade Authority's board (MSN-7): loads it buys and sells on its own account,
    // carried by independents for a fixed fee, from the market facts its carriers pool.
    struct Board {
        bool enabled = true;         // EXP-14 switches it off
        double cut = 0.25;           // of the believed spread; the rest is the carrier's fee
        double rush_fill = 0.5;      // life support at a planet believed below this share of reserve is a rush
        double rush_cut = 0.1;       // a rush's smaller cut
        double rush_deadline = 1.5;  // and its deadline, in multiples of the reference days
        double rush_opinion = 2;     // the Authority's opinion of a carrier it trusts with one (MSN-3)
        double first_slip = 0.1;     // the share by which sales fall short of what its prices said, before it has learnt
        double learn = 0.005;        // each load's weight in what it has learnt
        double forget_days = 60;     // what it has learnt fades back to first_slip over about this long
        double stale_days = 10;      // it allows for as much again for each of these its prices are old
        double load_share = 0.1;     // the most of its treasury it puts into one load
        double capital = 200000;     // kept for loads, at sea or in hand, before it pays for patrols and hunts
        double opinion = 1;          // its opinion of a carrier, per load delivered

        friend bool operator==(const Board&, const Board&) = default;
    } board;

    // Spawned bounties (MSN-6, MSN-10): invented pirates hunted in a risky sector. The
    // hunter's time there is patrol time; the kills change nothing.
    struct Hunt {
        bool enabled = true;
        double risk_post = 0.5;      // a sector believed this risky has a bounty posted
        double risk_max = 3;         // pay and targets stop rising with risk here
        double pay = 800;            // per kill, x the sector's risk
        double days = 3;             // on station per kill
        std::int64_t kills = 3;      // the most on one bounty: one per point of risk, rounded up
        double power = 1;            // each target's combat power, x the sector's risk
        double odds = 1.5;           // a taker needs this many times a target's power
        double named_share = 0.2;    // bounties on one named pirate instead
        double named_power = 3;      // x power; it takes as long to find as a full bounty
        double named_pay = 5;        // x pay
        double named_opinion = 5;    // the issuer's opinion of a hunter it offers one to (MSN-3)
        double range = 2;            // sector widths from a lawful planet to the unheld sectors it posts for
        // PIR-23: a real pirate fleet hunted down. Posted at fleet_risk or worse for the last one to
        // raid there within fleet_days, for fleet_share of what its ships cost; commanders within
        // reach_days of open space go together, and find it within track sector widths with chance
        // find a day.
        double fleet_risk = 0.5, fleet_days = 30, fleet_share = 0.25;
        double reach_days = 16, track = 2, find = 0.3;

        friend bool operator==(const Hunt&, const Hunt&) = default;
    } hunt;

    struct Skill {
        double gain = 1;
        double max = 20;
        double bonus = 0.02;

        friend bool operator==(const Skill&, const Skill&) = default;
    } skill;

    struct Spend {
        double threshold_base = 2;  // wealth over the next ship's price before buying:
        double threshold_risk = 1;  // base - risk x this
        double reserve_months = 3;  // running costs the cautious keep back: this x (1 - risk)

        friend bool operator==(const Spend&, const Spend&) = default;
    } spend;

    struct Courier {
        std::int64_t interval_days = 7;
        double run_cost = 50;
        double mission_share = 0.25;  // runs posted as missions instead of automated

        friend bool operator==(const Courier&, const Courier&) = default;
    } courier;

    struct Scout {
        double min_combat = 1;
        double stale_days = 60;  // a root scouts outside markets it hasn't heard of for this long
        std::int64_t threat_days = 7;
        // A sighting a planet hears is known at once to every planet of its faction in the
        // same star system, and to the faction's members docked there (INF-8, broadcast round).
        bool system_broadcast = true;
        // A border scout's sweep (INF-9, sweep round): out through the two enemy-held
        // sectors nearest its planet within sweep_reach sector widths, and home, all in
        // open space; it turns for home at its first enemy army. Paid sweep_pay per
        // sector width of the whole loop, found or not.
        double sweep_pay = 750;
        double sweep_reach = 3;
        // A sworn scout (INF-9, sweep round): a planet at war keeps one on a stipend for
        // its fleet's power, as a commander's (MIL-2), for at least term_months; its own
        // sweeps pay sworn_share of sweep_pay, with no limit on how far.
        double sworn_share = 0.5;
        double term_months = 3;

        friend bool operator==(const Scout&, const Scout&) = default;
    } scout;

    struct Space {
        double detect_range = 0.3125;   // sector widths (the rendered 4 km)
        double meet_cooldown_hours = 6;  // a character merges facts in open space at most this often
        // Chances per hour, so the step size doesn't change how often (TIM-6). The defaults
        // match the old per-step 0.5 and 0.5 at a 10-minute step.
        double engage_p = 0.984375;     // chance an hour that a hostile in range is engaged
        double evade = 0.07;            // takes this share x its speed edge off a faster quarry's hourly chance
        double engage_cooldown_hours = 12;  // after a fight, neither side is engaged again for this long

        friend bool operator==(const Space&, const Space&) = default;
    } space;

    struct Rel {
        double fade = 0.03;          // weekly share of opinion lost toward rest (SYS-10)
        double culture_rest = 20;    // a vassal's resting opinion of its liege per culture share
        std::int64_t recent_deeds = 3;  // kept per relationship for the UI (REL-12)

        friend bool operator==(const Rel&, const Rel&) = default;
    } rel;

    // Opinion change per deed (REL-3), by DeedKind.
    struct Deeds {
        // The last three (ambition round): vote lost, x the planet's worth against the
        // capturer's own (up to 2); overruled, x how much it wanted the other outcome (up
        // to 1); kept at peace, weekly, x how much it wanted war (up to 1).
        // Court round: gift, rumour (about the rival), slander (a traced rumour, about the
        // sender) (REL-13, REL-14).
        std::array<double, 28> amount = {15, -20, 25, 10, -25, -10, 10, -15, 5, 5, -30, 12.5, -20, -10, -5, 10, -15, -3, -10, 10,
                                         -10, -15, -0.5, 10, -15, -30, -10, -40};

        friend bool operator==(const Deeds&, const Deeds&) = default;
    } deed;

    // The faction's votes and its leader's overrule (FAC-18, FAC-19), ambition round.
    struct Vote {
        double took_bonus = 0.5;    // a voter's score for the lord whose army took the planet
        double self_bonus = 0.5;    // a voter's score for itself, in place of an opinion
        double w_danger = 1;        // against a candidate, x the ambition the planet would give it (FAC-20)
        // The leader overrules when what it gains, x (0.5 + its risk tolerance), beats this
        // x the want of the lords it overrules, each weighted by its branch's share.
        double overrule_cost = 3;  // ambition round part 2: at 1, leaders forced one war in eight and factions split
        std::int64_t veto_days = 90;  // a vetoed war isn't voted on again for this long
        double veto_grudge = 2;       // a lord kept at peace resents it this much more while a veto stands
        bool enabled = true;          // false: the capturer keeps every conquest and the leader never overrules
        double steward_share = 0.33;  // a steward's share of its planet's weight (FAC-18, DIP-4; court round)

        friend bool operator==(const Vote&, const Vote&) = default;
    } vote;

    // A lord's ambition (FAC-20): its branch's share of the faction's military power s,
    // ramp = ((s - share_floor) / (0.5 - share_floor))^2 above the floor, else 0, x
    // exp(-opinion / opinion_scale) of its liege or leader, whichever is lower, x
    // (0.5 + risk tolerance).
    struct Ambition {
        double share_floor = 0.3;
        double opinion_scale = 25;
        double rebel_scale = 0.0002;  // its weekly chance of rebelling, x its ambition; 0 off

        friend bool operator==(const Ambition&, const Ambition&) = default;
    } ambition;

    struct Fealty {
        bool cascade = true;         // tribute on tribute received (FAC-6)
        // The customary rates (FAC-6, FAC-21, tax round): what every governor thinks fair, and
        // where rates start. Opinion follows a rate's distance from its norm.
        double tribute_norm = 0.15;
        double faction_norm = 0.15;
        // A faction treasury is full at this many months of its faction tax at the norm (FAC-23):
        // what the tax rate, the war vote and the price of peace weigh it against.
        double full_months = 6;
        double rate_step = 0.05;     // a collector moves a rate by this, at most once a month
        double rate_min = 0;
        double rate_max = 0.5;
        // A liege raises a vassal's tribute while it foresees the vassal's opinion of it,
        // foresight_months on, staying at least safe_opinion, and lowers it once it doesn't.
        double safe_opinion = -15;
        double foresight_months = 12;
        double risk_share = 0.1;     // a root raises the faction tax only with at most this share of its income at risk
        // The share of its income a planet has left after running costs and the other tax,
        // which a rate's distance from its norm is set against, is at least this.
        double room_floor = 0.1;
        double defect_opinion = -30;
        std::int64_t defect_weeks = 8;
        std::int64_t threat_days = 13;
        // Who a planet turns to when it leaves its lord, or can't stand alone (FAC-11, FAC-24).
        // A faction must think at least this of it to take it in.
        double rival_opinion = -10;
        // A branch stands alone with at least this share of the strength of the strongest
        // faction within threat_days.
        double alone_share = 0.3;
        double w_protect = 20;       // what a faction's strength against the strongest near is worth, in opinion
        // A faction of at most this many planets that can't stand alone asks to join another,
        // with this chance a week.
        std::int64_t petition_planets = 4;
        double petition_p = 0.1;
        double w_favor = 1;
        double capture_bonus = 0.3;  // added to the fitness of the army's leader at capture (SYS-22)

        friend bool operator==(const Fealty&, const Fealty&) = default;
    } fealty;

    // Order (PRD-22): 0 to 1, a multiplier on production. It settles toward base plus what
    // raises it, less what lowers it.
    struct Civil {
        double base = 0.85;
        double settle_days = 120;      // days to close most of the gap to its target
        // However low its order and mood, a planet makes at least this share of its normal output. With
        // no gift for life support it takes 0.6 to feed itself: 3 goods / (labour_per_capita x eff_floor).
        double floor = 0.65;
        // Reducers: x r / (r + 1) of its sector's risk; per unit of recent contraband a thousand
        // people; an enemy planet within dip.border_days; each planet its faction holds past size_free.
        double risk = 0.2, contraband = 4, enemies = 0.05, size = 0.006, size_free = 10;
        // And its own people: this at pop.crowding of them, x log2(1 + (N / crowding)^2). Growth stops at
        // an order of grow_none and is full from grow_full, so a planet settles at the size it can govern (PRD-2).
        double crowd = 0.25, grow_none = 0.5, grow_full = 0.8;
        // Either way, by up to this: none at defences of defence_levels of each kind.
        double defence = 0.1, defence_levels = 5;
        // Increasers: fleets there, half of it at a combat power of fleet_half; and a leader of
        // its own culture.
        double fleet = 0.15, fleet_half = 20, culture = 0.05;
        // Order lost for all of a production tax above the usual (econ.levy), and won for one below it.
        double levy = 1;
        // Its people may revolt under revolt_below, with a weekly chance of up to revolt at none (ECO-13).
        double revolt_below = 0.4, revolt = 0.6;
        // Fleets there of this much combat power per million of its people stop a revolt, and weaker
        // ones make it less likely in proportion. 0: they don't.
        double garrison = 15;
        // One with less than that asks its liege for a fleet, and failing that posts a mission to its
        // faction to hold it (MSN-17): until its order should be back, within these days. guard_max 0: neither.
        double guard_min = 14, guard_max = 60;

        friend bool operator==(const Civil&, const Civil&) = default;
    } civil;

    // Projects (PRD-21). Work is counted in days at the free rate.
    struct Projects {
        // Work in an economic project's first level, x step for each level after, x the
        // planet's millions of people.
        double first_days = 180;
        double step = 1.5;
        // Work in a first level of defences, + defence_step for each level after, the same on
        // any planet (MIL-25): a planet with none has some up in days.
        double defence_first = 30, defence_step = 270;
        double repair = 60;       // and in putting back a level that a siege destroyed (MIL-10)
        double max_speed = 10;    // the most a planet builds at, in free rates
        double parts = 50;        // a day of work beyond the free rate takes
        // What the steward puts in a month: this share of income after bills and upkeep, and
        // the treasury beyond its reserve, over drawdown_months.
        double share = 1, drawdown_months = 3;
        double industry = 0.03;   // productivity a level
        double works = 0.05;      // more from the same luxuries a level
        double constabulary = 0.02;  // order a level (PRD-22)
        // A new capability adds train x (train_max - e) / (train_max - prod.eff_floor) to a
        // good's efficiency e. It's for a good whose inputs are known at abundant_price of
        // base or less within abundant_days, and reckoned on train_labour of all labour.
        double train = 0.12, train_max = 0.6;
        double abundant_price = 0.6, abundant_days = 5, train_labour = 0.25;
        double pirate_rate = 0.5;  // a pirate planet's rate of work (MIL-25)
        // Defence levels at the start: anyone's, more per vassal below a lord up to
        // start_lord_max, and a capital's (MIL-25).
        std::int64_t start = 5, start_vassal = 2, start_lord_max = 10, start_capital = 16;

        friend bool operator==(const Projects&, const Projects&) = default;
    } project;

    struct Budget {
        double diminishing = 0.6;   // each further unit of an option, at risk 0
        // The reserve is reserve_months of net income, tribute received included (SYS-5,
        // reserve round). Money beyond it raises defence values by up to hoard x hoard_cap
        // (MIL-5); the war vote's treasury term (DIP-4) and prices (PRD-10) use it too.
        double hoard = 1, reserve_months = 4, hoard_cap = 3;
        // Recurring spending is income after bills, plus (treasury - reserve) over this
        // many months: spare money drawn down, a shortfall refilled (SYS-5). 0: income only.
        double drawdown_months = 12;
        // At war it spends what's beyond its reserve faster, over war_drawdown_months. With
        // savings_months of net income put by, whoever sets its taxes eases them (FAC-6).
        double savings_months = 12, war_drawdown_months = 3;
        double keep_months = 1;  // available money is less this many months of costs (SYS-5, court round)

        friend bool operator==(const Budget&, const Budget&) = default;
    } budget;

    // Option values for the budget model (SYS-5): first guesses for Phase A.
    struct Value {
        double defence = 0.01;        // a value.power_ref fleet is worth this share of monthly income
        double power_ref = 10;
        double patronage_months = 12; // patronage is worth this many months of the tribute it saves
        double war_mult = 2;          // defence is worth this much more at war
        double border_mult = 1;       // and this much more with an enemy planet within dip.border_days
        // And this much more per unit of its sector's risk, up to hunt.risk_max, where that's at least
        // hunt.fleet_risk: pirates are a threat too (PIR-23).
        double pirate_mult = 0.5;
        double security_unit = 1000;  // policing is bought in units of this much a month
        double invade_months = 12;    // a planet taken is worth this many months of its income
        double gate_months = 6;       // more for one that holds gates (WLD-5)
        double aftermath_months = 8;  // rebuilding after capture costs this many months of its income (round 2: 2)
        // What keeping its planet is worth to a governor at war: invade_months of its income,
        // over this many months, x how much a commander lowers the chance that the strongest
        // armada its enemies could send takes it (MIL-6, MIL-28).
        double fear_months = 6;
        double blockade_months = 8;   // blockading a gate is worth this many months of its group's income (MIL-17)
        double retake_months = 8;     // and retaking one's own, this many
        double protect = 0.067;       // keep or grant: protection cost per day of travel from the keeper

        friend bool operator==(const Value&, const Value&) = default;
    } value;

    struct Dip {
        double neighbour_days = 4.7; // factions this close border each other (DIP-1)
        double border_days = 8.1;    // a governor's war vote counts enemy planets this close
        // Phase A round 1: 0.2, 0.3, 1 and a threshold of 1 had every faction at war all the time.
        double w_idle = 0.1, w_targets = 0.15, w_strength = 0.1, w_peace = 0.5, w_wars = 1.5, w_losses = 0.5;
        double declare_threshold = 0.3;
        // A lord's vote counts the enemy planets it could take, by the reckoning it raises an armada
        // with, and its strength, money and idle hands only so far as there's something to gain
        // (DIP-4, hold round). And raiding: with commanders to spare, this share of the income of
        // those near it.
        bool vote_means = true;
        double raid_worth = 0.1;
        // Each side's strength in the vote is its power per planet, not its whole faction's
        // (DIP-4, per-planet round): a giant's is spread over all it holds.
        bool strength_per_planet = true;
        // A faction more than giant_ratio times as strong as the next draws the others' votes to
        // it and away from each other, by up to w_giant at twice that (DIP-8).
        double w_giant = 0.3, giant_ratio = 1.1;
        // A lord with more of its own money than chest_months' hire of a fleet like its own
        // is restless at peace (FAC-19, MIL-28).
        double chest_months = 3;
        // How full the faction's treasury is votes on war (DIP-4, FAC-23): x (its fill - 1),
        // against it below full, for it above, up to budget.hoard_cap.
        double w_treasury = 1;
        // The price of peace (DIP-3, peace round): each side's price is what it would pay a
        // month of the ceasefire (below 0: what it wants paid), as a share of the payer's
        // monthly income. No talks before min_war_days; after, one every talk_days on average
        // (0.5 to 1.5 times), and peace when the two prices meet.
        std::int64_t min_war_days = 30;
        double talk_days = 7;
        // Outmatched pays: price_strength x (1 - 2 x its share of the two sides' power at
        // the declaration, each side's split over all its wars by the enemies' power now).
        double price_strength = 0.3;
        // The declarer wants paid: price_demand, plus price_vote x ln(support / threshold).
        double price_demand = 0.2, price_vote = 0.05;
        // Every month at war, each side will pay price_drift more.
        double price_drift = 0.06;
        // Results, as shares of the side's own planets or power at the declaration: planets
        // lost, fleet power lost and planets under siege, and a treasury in the red (in
        // months of income). Fleet and siege gains (the enemy's losses, by its own size)
        // count gain_weight as much, so heavy fighting wears both sides down.
        double price_planets = 1, price_power = 0.4, price_sieges = 0.2, price_empty = 0.3;
        double gain_weight = 0.5;
        // Planets taken, the war's aim, keep the taker fighting: price_taken x the share of
        // the enemy's planets taken, each capture fading by half every taken_halflife_months,
        // so a war that's still taking ground goes on and a stalled one wears out.
        double price_taken = 2, taken_halflife_months = 2;
        std::int64_t ceasefire_days = 90;

        friend bool operator==(const Dip&, const Dip&) = default;
    } dip;

    struct ArmyParams {
        std::int64_t muster_days = 14;
        double detour_ratio = 0.15;
        double min_win = 0.5;  // an armada is planned only at this believed chance of winning or better (MIL-9); 0 any

        friend bool operator==(const ArmyParams&, const ArmyParams&) = default;
    } army;

    struct Combat {
        double lethality = 0.05;     // power lost per round per enemy power
        double noise = 0.3;
        // Army decisions, bounty hunts and loss estimates (SYS-14): hold while own / enemy
        // is at least base - risk x this; a defeat costs about retreat_loss of the fleet.
        double retreat_base = 0.6;
        double retreat_risk = 0.4;
        double retreat_loss = 0.2;
        // Rules of engagement (SYS-14, engagement round). A side attacks while own / enemy
        // is at least its stand point: stand - stand_risk x (risk - 0.5), less home_bonus in
        // its own faction's space, less slow_bonus x (1 - its chance of getting away). Below
        // the stand point less (stand - rout), or when faster than every pursuer, it routs:
        // no fire, its full chance of getting away each round. Between, it retreats: fires
        // at retreat_fire, gets away at retreat_escape of that chance. Before a fight, the
        // attacker engages only if it would attack.
        double stand = 0.7;
        double stand_risk = 0.4;
        double rout = 0.4;
        double home_bonus = 0.15;
        double slow_bonus = 0.3;
        double retreat_fire = 0.5;
        double retreat_escape = 0.5;
        double cargo_destroyed = 0.3;
        // SYS-14 (proposed, escape round): a retreating fleet gets away with chance
        // (its speed / its fastest armed pursuer's)^this, at most 1; one caught fights on.
        double escape_power = 3;
        // SYS-14 (proposed, escape round): a ship that would be destroyed is disabled
        // instead with this chance; the winners take it, a warship into a fleet, a cargo
        // ship with its cargo to port.
        double disable_p = 0.5;
        double pod_death_p = 0.01;

        friend bool operator==(const Combat&, const Combat&) = default;
    } combat;

    // Gate attacks and blockades (MIL-17).
    struct Blockade {
        bool enabled = true;
        double defence_share = 0.7;   // a gate's static defence against its holder's
        std::int64_t hold_days = 30;  // how long a captor's army garrisons the gate

        friend bool operator==(const Blockade&, const Blockade&) = default;
    } blockade;

    // Forgetting (INF-5; economy round): old prices are dropped, so a merchant plans from
    // the news it has, not every market it ever heard of.
    struct Knowledge {
        double memory_days = 60;  // price facts older than this are forgotten; 0: never

        friend bool operator==(const Knowledge&, const Knowledge&) = default;
    } knowledge;

    struct Defence {
        double per_level = 24;     // defence a level of either layer gives (MIL-25)
        double regen = 0.05;       // share of its full health rebuilt a day, not besieged, as far as its parts reach
        double repair_parts = 12.5;  // parts a unit of health takes to rebuild (MIL-25)
        // Two layers (MIL-5, MIL-10, siege round): stations, less health and more fire; the
        // planet's own, more health and less fire. Health per unit of per_level's defence,
        // and fire per unit of health; at full health the two fire what one layer did.
        double station_health = 1;
        double station_fire = 1.5;
        double planet_health = 2;
        double planet_fire = 0.25;
        // Most of a layer's full health a siege takes a day, at overwhelming odds; at even
        // odds, half that (MIL-10).
        double pace = 0.25;
        // Fleets holding a besieged planet stay under its cover until they can win in the open
        // (MIL-10, hold round): the share of a fight's losses they take with its defences whole,
        // and with nearly none left; and the share of their own fire they give. Cover reaches a
        // fleet as strong as cover_room x what the defences fire, and a level's worth besides;
        // the rest of a bigger one is in the open.
        double cover_whole = 0.25, cover_bare = 0.5;
        double cover_fire = 0.5;
        double cover_room = 1;

        friend bool operator==(const Defence&, const Defence&) = default;
    } defence;

    struct Risk {
        double window = 30;    // days in the average (SYS-19)
        double presence = 0.2; // per hostile ship-day in the sector
        double clear = 0.5;    // per patrol day in the sector
        // Unnamed pirates (PIR-20): a loaded ship in open space meets some with this chance a
        // day x its sector's risk, as strong as a bounty's there (hunt.power, hunt.risk_max),
        // and gets away from them with chance slip a round. They don't add to the risk.
        double ambush = 0.01;
        double slip = 0.3;  // a ship of travel.space_speed; by its speed, as anyone gets away (combat.escape_power)

        friend bool operator==(const Risk&, const Risk&) = default;
    } risk;

    struct Raid {
        bool enabled = true;   // EXP-1 switches it off for a faction
        double share = 0.3;    // chance a spare commander is sent each week at war
        std::int64_t days = 10;
        double standoff = 0.1875;  // sector widths from the enemy planet
        // EXP-1, CHK-15 (economy round): the faction founded at this starting seat
        // (index into the seats of power, GEN-8) raids at seat_share instead; -1 none.
        std::int64_t seat = -1;
        double seat_share = 0;

        friend bool operator==(const Raid&, const Raid&) = default;
    } raid;

    struct EscortParams {
        double rate = 20;  // what an escort asks per combat power per day
        // TRD-19: a merchant keeps a guard on retainer only with this many months of its
        // wage above its reserve; 0: never.
        double retainer_months = 3;

        friend bool operator==(const EscortParams&, const EscortParams&) = default;
    } escort;

    struct Security {
        double risk_post = 0.5;  // a planet whose sector's risk passes this posts a patrol
        std::int64_t days = 10;
        double pay = 200;        // per day
        double alarm_hours = 0;   // a gate dark this long gets a patrol from its holder (WLD-9); alarm round: at once, was 12
        double alarm_send_days = 2;  // untaken this long, the holder sends one of its own commanders (alarm round)
        std::int64_t alarm_days = 3;  // the most that patrol waits at the gate
        double alarm_pay = 500;       // a flat fee to reopen the gate, paid if it's lit when the patrol is home (WLD-9)

        friend bool operator==(const Security&, const Security&) = default;
    } security;

    // Rebellion (ECO-13, SYS-16): a weekly chance, scale x (u(H)^power below neutral +
    // w_debt x debt as a share of pirate.flip_debt months of income).
    struct Pirate {
        double cost_mult = 0.3;       // a pirate planet's operating costs (ECO-14)
        bool turn_all = false;        // EXP-9: every broke commander turns pirate, not risk-weighted
        double turn_min_risk = 0.5;   // PIR-4: only this bold or bolder ever turns pirate
        double turn_p = 0.5;          // PIR-4: x risk, the one chance a broke spell gives to turn
        double fall = 0.6;            // PIR-17: the share of its peak worth a character must lose to have fallen
        double fall_min = 100000;     // PIR-17: the peak worth (credits + fleet) it must have reached first
        double fall_p = 0.3;          // PIR-17: x risk, the one chance a fall gives to turn
        double outfit = 0.5;          // PIR-17: the fleet a haven gives a fallen recruit, share of its peak worth
        double attack_odds = 0;       // PIR-16: a pirate attacks only prey with combat under its own / this; 0 attacks anyone
        double stand = 0.35;  // PIR-16: taken off its stand point once it is in a fight (SYS-14)
        double refit_days = 7;        // PIR-18: each ship of a beaten pirate's fleet takes this long to replace
        bool rich_targets = true;     // PIR-16: raid targets weighted by income, not population (wealth round)
        double salary = 0.6;          // pirate stipend / lawful stipend (PIR-5)
        double range_days = 16;       // how far, in open space, pirates go raiding (about 3 sectors)
        std::int64_t commanders = 2;  // pirate commanders at each starting pirate planet (GEN-9)
        double need_fill = 0.5, surplus_fill = 1.2;
        double smuggler_risk = 0.7;
        double contraband_price = 1.5;  // x base, what a lawful population pays a smuggler
        double demand_cap = 0.3;        // per thousand a day
        double stash_days = 15;         // a lawful population buys contraband this far ahead (PRD-6)
        bool merchants = true;          // bold independents trade in it like any good (PIR-21)
        // PIR-22: how a haven's fleets split their weeks, at home, on patrol of the sectors within
        // patrol_range (sector widths) and out raiding, which hunger adds to; and the share of the
        // treasury above its reserve it puts into their ships each week.
        double home = 0.4, patrol = 0.3, raid = 0.3;
        double patrol_range = 1.5;
        double fleet_spend = 0.1;
        // PIR-18: the share of a lost ship's price its haven pays to give it back, from
        // what it holds above its reserve, or it waits; 0 free.
        double refit_cost = 1;
        double dump = 0.25;             // and sell none for less than this x base: it goes on elsewhere
        // The habit (PRD-6): demand grows by up to this share of a full use as it builds,
        // and it fades over habit_days.
        double habit = 1, habit_days = 180;
        double legal_bonus = 5;         // a legal-goods run's pay per unit delivered, on top of the sale
        // PIR-25: what pirates ask to leave a ship alone, as a share of what its cargo is worth at
        // base prices and of its ships' price; and how many days that buys. 0 days: they don't ask.
        double tribute_cargo = 0.04, tribute_ships = 0.01;
        double tribute_days = 7;
        double tribute_sure = 1;  // x the chance they have it if it runs: how often they attack without asking

        friend bool operator==(const Pirate&, const Pirate&) = default;
    } pirate;

    struct PirateRelation {
        double accept = 0, success = 15, fail = -50, rest = -50, fade = 0.02;  // PIR-9

        friend bool operator==(const PirateRelation&, const PirateRelation&) = default;
    } pirel;

    // Suspicion and inspection (INF-14, SYS-17).
    // Court round: per-trip suspicion against stealth replaces the per-faction meter.
    struct Sus {
        double detect = 0.05;         // a planet's detection, before intensity
        double war = 0.5;             // intensity added at war
        double police_per_unit = 0.5; // intensity per value.security_unit a month of policing
        double ship = 0.03;           // detection by a ship of the faction a spy is spying on
        double pirate = 0.0005;       // per point of pirate relation above neutral, at each exposure
        double police_effect = 2;     // the budget's value of policing (SYS-5)
        double no_trade = 0.05;       // a spy that bought nothing for cover (INF-14)
        double muster = 0.05;         // lingering where an army is forming
        // The Authority's one look at a ship boarding the Lattice with contraband, however far it
        // goes: this chance of being caught, less its stealth (PIR-14).
        double lattice = 0.08;

        friend bool operator==(const Sus&, const Sus&) = default;
    } sus;

    // Stealth (INF-14): grows by gain x (1 - stealth / max) per exposure survived; a fleet
    // of courier hulls adds hull.
    struct Stealth {
        double gain = 0.005, max = 0.03, hull = 0.01;

        friend bool operator==(const Stealth&, const Stealth&) = default;
    } stealth;

    struct SpyParams {
        bool enabled = true;      // EXP-4 switches spies off
        double range_days = 13; // how far a spy job reaches
        double pay = 50;          // a day of the round trip (SYS-17)
        double copy_mult = 2;     // a copy-data job pays this much more
        double share = 0.1;       // of the payer's own income a month, x threat x (1 - risk / 2), at war

        friend bool operator==(const SpyParams&, const SpyParams&) = default;
    } spy;

    struct AuthorityParams {
        double risk_post = 0.3;           // a sector this risky near the network gets a clearing contract
        std::int64_t clear_days = 30;
        double pay = 300;                 // a day
        std::int64_t contracts = 3;       // most posted a week
        double opinion_per_job = 5;       // its opinion of a mercenary who completes one

        friend bool operator==(const AuthorityParams&, const AuthorityParams&) = default;
    } authority;

    struct Capture {
        double happiness_drop = 0.4;  // subtracted at capture (SYS-13)
        double order = 0.25;          // what its order falls to, unless it's lower already (PRD-22, FAC-10)
        double stock_loss = 0.5;
        double pop_loss = 0.05;
        // How long an armada stays on to cover what it took while the defences are rebuilt, by
        // what the planet is worth, give or take a share (MIL-12). A stay_max of 0: it doesn't.
        double stay_min = 7, stay_max = 28;
        double stay_noise = 0.25;
        double defence_kept = 0.1;    // of its full planetary defence, standing at capture (MIL-12)
        double levels_kept = 0.5;     // of its defences' levels, rounded up; the stations kept are whole (PRD-21, MIL-12)

        friend bool operator==(const Capture&, const Capture&) = default;
    } capture;

    struct Hire {
        std::int64_t missed_months = 2;  // paydays running it goes unpaid before it leaves (ECO-19)
        double range_days = 8.1;
        double stipend_per_power = 300;  // per month
        double rep_half = 10;  // reputation at which fitness's reputation term is half (SYS-22)
        double rep_mult = 1;   // a stipend rises by up to this share with reputation (MIL-2)
        // MIL-23: a hire is paid its next gunboat's price once; the budget spreads it over
        // this many months. 0: no bonus, and only the armed can be hired.
        double bonus_months = 12;
        // MIL-24: a planet outbids another governor for its commander by offering its pay x
        // lure_margin (0: nobody is lured), never more than bid_max x the stipend.
        double bid_max = 2;
        double lure_margin = 1.25;

        friend bool operator==(const Hire&, const Hire&) = default;
    } hire;

    // Fitness weights per post (CHR-20, SYS-22); each term runs about 0 to 1.
    struct FitWeights {
        double power = 0, trade = 0, rep = 0, opinion = 0, culture = 0;

        friend bool operator==(const FitWeights&, const FitWeights&) = default;
    };
    struct Fit {
        FitWeights governor{.power = 1, .trade = 0, .rep = 1, .opinion = 1, .culture = 0.5};
        FitWeights steward{.power = 0, .trade = 1, .rep = 1, .opinion = 1, .culture = 0.5};
        FitWeights commander{.power = 1, .trade = 0, .rep = 0.5, .opinion = 0.5, .culture = 0.5};
        double cargo_half = 400;  // cargo at which the trade term is half
        double select = 0.5;      // how able a governor the richest planets want, of the most anyone could be (CHR-20)

        friend bool operator==(const Fit&, const Fit&) = default;
    } fit;

    struct StewardParams {
        bool enabled = true;        // EXP-13 turns stewards off

        friend bool operator==(const StewardParams&, const StewardParams&) = default;
    } steward;

    // Personal shares of the planet's monthly net income, tribute received included
    // (FAC-21, court round).
    struct Shares {
        double governor = 0.15, steward = 0.02;
        // That's at a planet making `usual` a month. A richer one's share is smaller and a poorer one's bigger, so what
        // they're paid goes as income to the power `curve`; the two together never pass `most` of it.
        double usual = 100000, curve = 0.5, most = 0.4;

        friend bool operator==(const Shares&, const Shares&) = default;
    } share;

    // The court (REL-13 to REL-15).
    struct Court {
        double gift_months = 1;     // a gift costs at least this many months of the receiver's own income
        double trace = 0.25;        // a rumour is traced to its sender with this chance
        double reserve_months = 3;  // a steward spends only savings above this many months of its own income

        friend bool operator==(const Court&, const Court&) = default;
    } court;

    // Loans of service contracts between governors (MIL-3, MIL-11).
    struct LoanParams {
        double relief_fee = 0;       // a vassal borrowing for relief pays this many months on top
        std::int64_t max_days = 60;  // the longest a loan runs if its purpose doesn't end it first

        friend bool operator==(const LoanParams&, const LoanParams&) = default;
    } loan;

    // Tribute relief (FAC-15): the need tests, the rate granted, and when it ends.
    struct ReliefParams {
        double shortfall = 0.1;        // life-support shortfall at least this
        double income_share = 0.5;     // net income per head below this share of the median lawful planet's
        double capture_months = 6;     // captured within this many months (also FAC-7's patronage)
        double rate = 0.05;
        std::int64_t clear_weeks = 8;  // passing no test this long ends it

        friend bool operator==(const ReliefParams&, const ReliefParams&) = default;
    } relief;

    struct BountyParams {
        double share = 0.12;  // of an enemy ship's price, paid by the faction to its destroyer (MIL-18)
        // And to an armada that takes a planet or a gate: months of the planet's income, or of
        // the income of the planets the gate serves (MIL-28).
        double planet_months = 0.5, gate_months = 0.25;

        friend bool operator==(const BountyParams&, const BountyParams&) = default;
    } bounty;

    // The player, who isn't held to what everyone else earns: it's the simulation's money for them, and more on top (MSN-5).
    struct PlayerParams {
        double start_wealth = 10000;  // what they begin with, where anyone else has char.start_wealth (CHR-6)
        double relief = 5000;         // and what they're given when the ship they fly is destroyed, besides the insurance (CHR-16)
        double pay = 2;        // what a job, a day's wages or a bounty comes to for them, x what it would for anyone
        double scrap = 0.05;   // of its price, the parts they get off a pirate's wreck (MIL-31)
        // Sworn to a governor (CHR-22): days they have to answer an order, and at least this many between one and the next;
        // what turning one down costs that isn't their lord's own business, x what one that is does; and the opinion at which their lord lets them go.
        double order_days = 5, order_rest = 25;
        double refusal = 0.34, dismissed_at = -20;
        // As a lord (CHR-24) and a leader (CHR-25): how strong a vote theirs is, in dip.declare_threshold; and days their lords wait for their
        // word on a war before they take it for a no.
        double stand = 3, council_days = 14;
        // Tournaments (CHR-23): what a thousand people pay to see one, and days before the same planet holds another; and
        // how much combat power they have to have destroyed for the second-worst ship in their team, 4 x that for the third, and so on.
        double tourney_ticket = 3, tourney_days = 5, prowess_step = 10;

        friend bool operator==(const PlayerParams&, const PlayerParams&) = default;
    } player;

    struct SpoilsParams {
        double per_prosperity = 400;  // x population x productivity, from a captured planet's treasury (MIL-19)
        double treasury_share = 0.5;  // or this share of its treasury, if more: a hoard is a prize (MIL-19)

        friend bool operator==(const SpoilsParams&, const SpoilsParams&) = default;
    } spoils;

    // Armadas (MIL-28): a fleet's owner hires others by the day to take a planet or a gate.
    struct Armada {
        bool enabled = true;
        // What it pays its members, as a multiple of the stipend for their fleet (MIL-2): the
        // least that brings in enough of them, between these.
        double wage_min = 1, wage_max = 3;
        // The chance a member reckons it has of the planet it helps take, over its share of the strength (MIL-3): of governing it,
        // for one with no planet, and of it going to them, for a lord. As it turns out, measured 2026-12-30.
        double seat_chance = 2, lord_chance = 0.1;
        double turnout = 1;       // of those a leader expects to take its wage, the share it counts on
        double enough = 1.25;     // its list closes at this many times the strength it planned for
        double faction_share = 0.5;  // of an armada's wages against an enemy, paid by the faction's treasury (FAC-23)
        // One short of the strength it needs keeps its call open this many days more, a week at a
        // time, while what it hoped for is still worth it.
        std::int64_t wait_days = 14;
        double reach_days = 12.2; // targets within this of the muster by the reference route
        std::int64_t rally_days = 3;   // those who answer a besieged gate's call gather for this long (MIL-26)
        std::int64_t retry_days = 28;  // after one that came to nothing, the wait before raising another
        std::int64_t look_days = 7;    // and between looks for a target to raise one against
        double stake_months = 3;  // a planet that falls costs a commander defending it this many months' stipend

        friend bool operator==(const Armada&, const Armada&) = default;
    } armada;

    struct Dues {
        double access = 500;   // per month, every lawful planet (ECO-10)
        double gate = 1500;    // per month, more for gate holders
        double hop = 0;        // per month, more for a planet with a hop lane: far less than a gate's (ECO-10); 0: none
        double maintenance = 0.6;  // share the Authority spends on the network (a sink)

        friend bool operator==(const Dues&, const Dues&) = default;
    } dues;

    struct Gen {
        std::int64_t width = 6;  // sectors
        std::int64_t height = 8;
        std::int64_t planets = 30;  // target, moons included
        std::int64_t regions = 3;
        std::int64_t seats = 3;
        double fringe_share = 0.15;
        double fringe_random = 0.5;  // how much of the choice is chance rather than the map's edge and borders (GEN-3),
        double fringe_small = 0;     // and how much less likely each planet past a system's first makes it
        std::array<double, 4> system_sizes = {1, 1, 1, 1};  // how often a system has one planet, two, three, four
        double lattice_loops = 0.15;       // shortcuts beyond the big loop and what joins everyone to it, to each interchange (GEN-4)
        std::int64_t lattice_ring = 6;     // interchanges it takes for a big loop
        double lattice_detour = 1.4;       // the big loop goes this much further, stretch by stretch, to take one in
        double lattice_angle = 55;         // degrees between two roads at an interchange, at the least
        // A group's interchange sits this far from its holder, median, in sector widths,
        // log-normal with gate_spread (WLD-4; escape round: was beside it, 0.028).
        double gate_distance = 0.25;
        double gate_spread = 0.5;
        std::int64_t min_producers = 2;
        std::int64_t min_chain_producers = 1;  // of each refined and manufactured good, across the world (PRD-8, supply-chain round)
        double start_treasury = 300;  // credits per thousand people
        std::int64_t warmup_days = 180;
        double moon_share = 0.25;      // planets with moons (WLD-4)
        std::int64_t max_bodies = 16;  // in a system, moons included (WLD-4): no limit, as development worlds have always been
        std::int64_t split_planets = 4;  // a system with this many planets is two groups
        double pop_median = 1000;      // thousands
        double pop_spread = 0.8;       // log-normal sigma per planet
        double region_pop_spread = 0.3;  // log-normal sigma per region
        double moon_pop = 0.3;         // a moon's population against a planet's
        double start_happiness = 0;  // neutral (GEN-10)
        double weight_spread = 0.5;  // region production weights in 1 +- this
        double favour_mult = 3;      // weight of each region's favoured good
        std::int64_t home_regions = 2;  // home regions per regional raw (GEN-6; luxuries' before the supply-chain round)
        double away = 0.1;           // a raw's weight away from home
        // Each tier's share of the people, the fringe's extractors counted (PRD-17): equal.
        double role_extract = 1;
        double role_refine = 1;
        double role_make = 0.5;  // deposit round: half, so the makers left earn the most (PRD-17, PRD-19)
        double fringe_ls_mult = 3;   // and for life support: far from trade, they grow their own
                                     // (round 3: at 1, most fringe planets lost 90% of their people)
        double independent_share = 0.1;  // planets that start as their own roots (GEN-8)
        double commanders_per_income = 1e-5;  // starting combat power per credit of monthly income (GEN-9)
        std::int64_t pirate_planets = 2;      // fringe planets that start as pirate planets (GEN-8)
        // Pirate enclaves (WLD-23): each enclave_min to enclave_max planets at the map's edge,
        // ringed by blank sectors, with a lode of lode_min to lode_max planets on the lawful
        // side, the only ones that mine its luxury. 0: pirate_planets seeds them instead.
        std::int64_t enclaves = 0;
        std::int64_t enclave_min = 2, enclave_max = 5;
        std::int64_t lode_min = 1, lode_max = 4;
        double lane_edge = 0;  // the lane to a planet off the Lattice starts this far inside its sector's edge, sector widths (WLD-26); 0: none
        double gate_lanes = 1, far_lanes = 1;  // how many of the places that could have a lane do: in systems on the Lattice, and off it (WLD-26)
        double lode_clear = 0;  // sector widths round a lode that the Lattice keeps out of, where it can
        // Planets alone in blank space that start independent (WLD-24): the first ones hold the
        // raw at its best, the rest are poor, with remote_pop of a planet's people.
        std::int64_t remotes = 0;
        double remote_pop = 0.3;
        std::int64_t remote_rich = 2;  // one to this many of them, drawn, have that raw
        double mixed_share = 0;  // systems beside another region with planets of its culture too (WLD-16)
        // The culture layout (WLD-27, GEN-2): this many cultures round the Authority's core, none touching another, with a
        // gap between each two. gen.regions is then one more: the last is the common region, the core and the gaps.
        // 0: regions grown from seeds, as before.
        std::int64_t cultures = 0;
        double core_radius = 1.6;       // sector widths from the map's middle that are the core
        double gap_width = 1.0;         // sector widths across a gap
        double gap_wander = 12;         // degrees either way that a gap's line is off an even share of the map
        // Along a border between two cultures, the band where neither has half the people (WLD-28): the most sectors it's across,
        double border_band = 1;         // by the map's middle,
        double border_band_edge = 2;    // and at its rim. It's anything from nothing up to that, from place to place
        std::int64_t core_planets = 8;  // in the core, moons included, at the least
        std::int64_t gap_planets = 3;   // an independent system in a gap has one to this many (WLD-24)
        std::int64_t lode_pirates = 2;  // the pirates beside a culture's lode have one to this many planets; 0: none (WLD-23)
        double commander_warships = 0.25;      // chance a seeded commander has a warship; the rest have a gunboat (GEN-9)
        // GEN-9: this share of those with no post have been at it for years and start with a ship, its class drawn
        // by these weights (ShipClass's order), and a merchant as many as it may have.
        double established = 0;
        std::array<double, 13> established_class = {0, 2, 2, 4, 2, 4, 2, 2, 1, 2, 2, 0.5, 0};

        friend bool operator==(const Gen&, const Gen&) = default;
    } gen;

    friend bool operator==(const Config&, const Config&) = default;
};

// Calls f(key, field) for every field, in a fixed order. Loading, writing and saving
// all go through this list, so a new field needs adding only here (and in validate).
// Field types: std::int64_t, double, bool, std::array<double, N>.
template <class C, class F>
void for_each_field(C& c, F&& f) {
    f("time.real_seconds_per_day", c.time.real_seconds_per_day);
    f("time.space_step_minutes", c.time.space_step_minutes);
    f("time.battle_round_hours", c.time.battle_round_hours);
    f("time.labour_days", c.time.labour_days);
    f("time.budget_days", c.time.budget_days);
    f("time.diplomacy_days", c.time.diplomacy_days);
    f("time.payment_days", c.time.payment_days);
    f("debug.pings", c.debug.pings);

    for (int i = 0; i < kGoodCount; ++i) {
        const Good g = static_cast<Good>(i);
        auto& p = c.goods[static_cast<std::size_t>(i)];
        const std::string prefix = "good." + std::string(good_name(g)) + ".";
        f(prefix + "base_price", p.base_price);
        f(prefix + "reserve_days", p.reserve_days);
        f(prefix + "k", p.k);
        if (kind_of(g) != GoodKind::Luxury) f(prefix + "consumption", p.consumption);
        f(prefix + "yield", p.yield);
        if (!crafted_recipe(g).empty()) f(prefix + "input", p.input);
        if (kind_of(g) == GoodKind::Luxury) f(prefix + "potency", p.potency);
        if (kind_of(g) == GoodKind::Luxury) f(prefix + "deposits", p.deposits);
    }

    f("price.min", c.price.min);
    f("price.max", c.price.max);
    f("price.spread", c.price.spread);
    f("price.chunk", c.price.chunk);
    f("price.sell_floor", c.price.sell_floor);
    f("price.export_share", c.price.export_share);
    f("price.maker_reserve", c.price.maker_reserve);
    f("price.mined_share", c.price.mined_share);
    f("price.mined_days", c.price.mined_days);
    f("yard.reach_days", c.yard.reach_days);
    f("yard.keep", c.yard.keep);
    f("yard.handling", c.yard.handling);
    f("yard.carriage", c.yard.carriage);

    f("econ.tax", c.econ.tax);
    f("econ.mined_duty", c.econ.mined_duty);
    f("econ.levy", c.econ.levy);
    f("econ.levy_min", c.econ.levy_min);
    f("econ.levy_max", c.econ.levy_max);
    f("econ.tax_max", c.econ.tax_max);
    f("econ.money_days", c.econ.money_days);
    f("econ.money_close_days", c.econ.money_close_days);
    f("econ.op_per_capita", c.econ.op_per_capita);

    f("pop.growth_rate", c.pop.growth_rate);
    f("pop.shrink_rate", c.pop.shrink_rate);
    f("pop.full_happy", c.pop.full_happy);
    f("lux.eat_share", c.lux.eat_share);
    f("lux.prefer", c.lux.prefer);
    f("lux.normal", c.lux.normal);
    f("lux.first_own", c.lux.first_own);
    f("lux.first_all", c.lux.first_all);
    f("lux.fed_fill", c.lux.fed_fill);
    f("pop.crowding", c.pop.crowding);
    f("pop.growth_factor_min", c.pop.growth_factor_min);
    f("pop.growth_factor_max", c.pop.growth_factor_max);
    f("pop.contraband_window", c.pop.contraband_window);


    f("happy.need", c.happy.need);
    f("happy.base", c.happy.base);
    f("happy.lux", c.happy.lux);
    f("happy.contraband", c.happy.contraband);
    f("happy.hunger", c.happy.hunger);
    f("happy.settle_days", c.happy.settle_days);
    f("happy.scale", c.happy.scale);
    f("happy.p_up", c.happy.p_up);
    f("happy.p_down", c.happy.p_down);

    f("prod.eff_high", c.prod.eff_high);
    f("prod.eff_medium", c.prod.eff_medium);
    f("prod.eff_low", c.prod.eff_low);
    f("prod.eff_floor", c.prod.eff_floor);
    f("prod.labour_per_capita", c.prod.labour_per_capita);
    f("prod.labour_shift", c.prod.labour_shift);
    f("prod.retool_rate", c.prod.retool_rate);
    f("prod.skill_budget", c.prod.skill_budget);
    f("prod.labour_sharpness", c.prod.labour_sharpness);
    f("prod.idle_earn", c.prod.idle_earn);
    f("prod.floor_days", c.prod.floor_days);
    f("prod.sales_share", c.prod.sales_share);

    f("event.drought_p", c.event.drought_p);
    f("event.drought_days", c.event.drought_days);
    f("event.bumper_p", c.event.bumper_p);
    f("event.bumper_days", c.event.bumper_days);
    f("event.bumper_mult", c.event.bumper_mult);
    f("event.drought_mult", c.event.drought_mult);
    f("event.festival_p", c.event.festival_p);
    f("event.festival_days", c.event.festival_days);
    f("event.festival_mult", c.event.festival_mult);
    f("event.region_drought_p", c.event.region_drought_p);

    f("osmosis.range_days", c.osmosis.range_days);
    f("osmosis.rate", c.osmosis.rate);
    f("osmosis.falloff", c.osmosis.falloff);
    f("osmosis.max_close", c.osmosis.max_close);

    f("fuel.burn", c.fuel.burn);
    f("fuel.emergency", c.fuel.emergency);

    f("travel.lattice_speed", c.travel.lattice_speed);
    f("travel.space_speed", c.travel.space_speed);
    f("travel.hop_days", c.travel.hop_days);
    f("travel.boost_speed", c.travel.boost_speed);
    f("travel.boost_gap", c.travel.boost_gap);

    f("char.target", c.chars.target);
    f("char.spawn_per_day", c.chars.spawn_per_day);
    f("char.start_wealth", c.chars.start_wealth);
    f("char.start_standing", c.chars.start_standing);
    f("char.warriors", c.chars.warriors);
    f("char.broke_days", c.chars.broke_days);

    constexpr const char* classes[] = {"shuttle", "heavy_shuttle", "lattice_shuttle", "hauler", "heavy_hauler", "freighter", "heavy_freighter", "scout",
                                       "advanced_scout", "fighter", "gunboat", "warship", "capital",
                                       "piglet", "warthog", "smaxian_scout", "destroyer", "war_boar", "cruiser", "battle_command",
                                       "weapon_master", "siege_master", "battleship",
                                       "wasp", "hornet", "mantis", "dragonfly", "light_carrier", "heavy_carrier", "caterpillar"};
    static_assert(sizeof(classes) / sizeof(classes[0]) == std::tuple_size<decltype(c.ship.classes)>::value);
    for (std::size_t i = 0; i < c.ship.classes.size(); ++i) {
        const std::string prefix = std::string("ship.") + classes[i] + ".";
        f(prefix + "combat", c.ship.classes[i].combat);
        f(prefix + "cargo", c.ship.classes[i].cargo);
        f(prefix + "speed", c.ship.classes[i].speed);
        f(prefix + "price", c.ship.classes[i].price);
        f(prefix + "crew", c.ship.classes[i].crew);
    }
    f("ship.culture_spread", c.ship.culture_spread);
    f("ship.stock_own", c.ship.stock_own);
    f("ship.stock_common", c.ship.stock_common);
    f("ship.stock_border", c.ship.stock_border);
    f("ship.border_reach", c.ship.border_reach);
    f("ship.stock_days", c.ship.stock_days);
    f("ship.resale", c.ship.resale);
    f("ship.insurance_premium", c.ship.insurance_premium);
    f("ship.insurance_payout", c.ship.insurance_payout);

    f("fleet.maintenance", c.fleet.maintenance);
    f("fleet.crew_wage", c.fleet.crew_wage);
    f("fleet.upkeep_to_port", c.fleet.upkeep_to_port);
    f("fleet.munitions_per_power", c.fleet.munitions_per_power);
    f("fleet.mend", c.fleet.mend);
    f("fleet.max_ships", c.fleet.max_ships);

    f("merchant.candidates", c.merchant.candidates);
    f("merchant.min_score", c.merchant.min_score);
    f("merchant.loss_rate", c.merchant.loss_rate);
    f("merchant.threat_ref", c.merchant.threat_ref);
    f("merchant.meet_rate", c.merchant.meet_rate);
    f("merchant.info_value", c.merchant.info_value);
    f("merchant.salary", c.merchant.salary);
    f("merchant.per_planet", c.merchant.per_planet);
    f("merchant.stale_days", c.merchant.stale_days);
    f("merchant.price_fade", c.merchant.price_fade);
    f("merchant.drop_days", c.merchant.drop_days);
    f("merchant.guess_fetch", c.merchant.guess_fetch);
    f("merchant.choice_band", c.merchant.choice_band);
    f("merchant.ship_markets", c.merchant.ship_markets);
    f("merchant.weigh_days", c.merchant.weigh_days);
    f("merchant.wander_after_days", c.merchant.wander_after_days);
    f("merchant.wander_days", c.merchant.wander_days);
    f("merchant.dock_hours", c.merchant.dock_hours);

    f("mission.pay_growth", c.mission.pay_growth);
    f("mission.expiry_days", c.mission.expiry_days);
    f("mission.courier_pay", c.mission.courier_pay);
    f("mission.courier_standing", c.mission.courier_standing);
    f("mission.scout_pay", c.mission.scout_pay);
    f("mission.deadline_mult", c.mission.deadline_mult);
    f("mission.rush_age", c.mission.rush_age);
    f("mission.rush_mult", c.mission.rush_mult);
    f("mission.rush_scout", c.mission.rush_scout);

    f("migrate.share", c.migrate.share);
    f("migrate.patience", c.migrate.patience);
    f("migrate.load", c.migrate.load);
    f("migrate.per_ton", c.migrate.per_ton);
    f("migrate.max_days", c.migrate.max_days);
    f("migrate.margin", c.migrate.margin);
    f("house.hold", c.house.hold);
    f("house.least", c.house.least);
    f("house.stake", c.house.stake);
    f("house.fee_day", c.house.fee_day);
    f("house.fee_ton", c.house.fee_ton);
    f("house.min_profit", c.house.min_profit);
    f("house.stops", c.house.stops);
    f("house.detour", c.house.detour);
    f("house.learn", c.house.learn);
    f("passenger.fare", c.passenger.fare);
    f("passenger.per_planet", c.passenger.per_planet);
    f("passenger.max_days", c.passenger.max_days);
    f("passenger.expiry_days", c.passenger.expiry_days);
    f("passenger.rush_age", c.passenger.rush_age);
    f("passenger.wait_min_days", c.passenger.wait_min_days);
    f("passenger.wait_max_days", c.passenger.wait_max_days);
    f("order.trigger_fill", c.order.trigger_fill);
    f("order.courier_pay", c.order.courier_pay);
    f("order.price_share", c.order.price_share);
    f("order.courier_wait_days", c.order.courier_wait_days);
    f("order.supply_days", c.order.supply_days);
    f("board.enabled", c.board.enabled);
    f("board.cut", c.board.cut);
    f("board.rush_fill", c.board.rush_fill);
    f("board.rush_cut", c.board.rush_cut);
    f("board.rush_deadline", c.board.rush_deadline);
    f("board.rush_opinion", c.board.rush_opinion);
    f("board.first_slip", c.board.first_slip);
    f("board.learn", c.board.learn);
    f("board.forget_days", c.board.forget_days);
    f("board.stale_days", c.board.stale_days);
    f("board.load_share", c.board.load_share);
    f("board.capital", c.board.capital);
    f("board.opinion", c.board.opinion);
    f("hunt.enabled", c.hunt.enabled);
    f("hunt.risk_post", c.hunt.risk_post);
    f("hunt.risk_max", c.hunt.risk_max);
    f("hunt.pay", c.hunt.pay);
    f("hunt.days", c.hunt.days);
    f("hunt.kills", c.hunt.kills);
    f("hunt.power", c.hunt.power);
    f("hunt.odds", c.hunt.odds);
    f("hunt.named_share", c.hunt.named_share);
    f("hunt.named_power", c.hunt.named_power);
    f("hunt.named_pay", c.hunt.named_pay);
    f("hunt.named_opinion", c.hunt.named_opinion);
    f("hunt.range", c.hunt.range);
    f("hunt.fleet_risk", c.hunt.fleet_risk);
    f("hunt.fleet_days", c.hunt.fleet_days);
    f("hunt.fleet_share", c.hunt.fleet_share);
    f("hunt.reach_days", c.hunt.reach_days);
    f("hunt.track", c.hunt.track);
    f("hunt.find", c.hunt.find);

    f("skill.gain", c.skill.gain);
    f("skill.max", c.skill.max);
    f("skill.bonus", c.skill.bonus);

    f("spend.threshold_base", c.spend.threshold_base);
    f("spend.threshold_risk", c.spend.threshold_risk);
    f("spend.reserve_months", c.spend.reserve_months);

    f("courier.interval_days", c.courier.interval_days);
    f("courier.run_cost", c.courier.run_cost);
    f("courier.mission_share", c.courier.mission_share);

    f("scout.min_combat", c.scout.min_combat);
    f("scout.stale_days", c.scout.stale_days);
    f("scout.threat_days", c.scout.threat_days);
    f("scout.system_broadcast", c.scout.system_broadcast);
    f("scout.sweep_pay", c.scout.sweep_pay);
    f("scout.sweep_reach", c.scout.sweep_reach);
    f("scout.sworn_share", c.scout.sworn_share);
    f("scout.term_months", c.scout.term_months);

    f("space.detect_range", c.space.detect_range);
    f("space.meet_cooldown_hours", c.space.meet_cooldown_hours);
    f("space.engage_p", c.space.engage_p);
    f("space.evade", c.space.evade);
    f("space.engage_cooldown_hours", c.space.engage_cooldown_hours);
    f("risk.window", c.risk.window);
    f("risk.presence", c.risk.presence);
    f("risk.clear", c.risk.clear);
    f("risk.ambush", c.risk.ambush);
    f("risk.slip", c.risk.slip);
    f("knowledge.memory_days", c.knowledge.memory_days);
    f("raid.enabled", c.raid.enabled);
    f("raid.share", c.raid.share);
    f("raid.days", c.raid.days);
    f("raid.standoff", c.raid.standoff);
    f("raid.seat", c.raid.seat);
    f("raid.seat_share", c.raid.seat_share);
    f("escort.rate", c.escort.rate);
    f("escort.retainer_months", c.escort.retainer_months);
    f("security.risk_post", c.security.risk_post);
    f("security.days", c.security.days);
    f("security.pay", c.security.pay);
    f("security.alarm_hours", c.security.alarm_hours);
    f("security.alarm_days", c.security.alarm_days);
    f("security.alarm_pay", c.security.alarm_pay);
    f("security.alarm_send_days", c.security.alarm_send_days);
    f("pirate.cost_mult", c.pirate.cost_mult);
    f("pirate.turn_all", c.pirate.turn_all);
    f("pirate.turn_min_risk", c.pirate.turn_min_risk);
    f("pirate.turn_p", c.pirate.turn_p);
    f("pirate.fall", c.pirate.fall);
    f("pirate.fall_min", c.pirate.fall_min);
    f("pirate.fall_p", c.pirate.fall_p);
    f("pirate.outfit", c.pirate.outfit);
    f("pirate.attack_odds", c.pirate.attack_odds);
    f("pirate.stand", c.pirate.stand);
    f("pirate.refit_days", c.pirate.refit_days);
    f("pirate.rich_targets", c.pirate.rich_targets);
    f("pirate.salary", c.pirate.salary);
    f("pirate.range_days", c.pirate.range_days);
    f("pirate.commanders", c.pirate.commanders);
    f("pirate.need_fill", c.pirate.need_fill);
    f("pirate.surplus_fill", c.pirate.surplus_fill);
    f("pirate.smuggler_risk", c.pirate.smuggler_risk);
    f("pirate.contraband_price", c.pirate.contraband_price);
    f("pirate.demand_cap", c.pirate.demand_cap);
    f("pirate.stash_days", c.pirate.stash_days);
    f("pirate.merchants", c.pirate.merchants);
    f("pirate.home", c.pirate.home);
    f("pirate.patrol", c.pirate.patrol);
    f("pirate.raid", c.pirate.raid);
    f("pirate.patrol_range", c.pirate.patrol_range);
    f("pirate.fleet_spend", c.pirate.fleet_spend);
    f("pirate.refit_cost", c.pirate.refit_cost);
    f("pirate.dump", c.pirate.dump);
    f("pirate.legal_bonus", c.pirate.legal_bonus);
    f("pirate.tribute_cargo", c.pirate.tribute_cargo);
    f("pirate.tribute_ships", c.pirate.tribute_ships);
    f("pirate.tribute_days", c.pirate.tribute_days);
    f("pirate.tribute_sure", c.pirate.tribute_sure);
    f("pirate.habit", c.pirate.habit);
    f("pirate.habit_days", c.pirate.habit_days);
    f("sus.detect", c.sus.detect);
    f("sus.war", c.sus.war);
    f("sus.police_per_unit", c.sus.police_per_unit);
    f("sus.ship", c.sus.ship);
    f("sus.pirate", c.sus.pirate);
    f("sus.police_effect", c.sus.police_effect);
    f("sus.no_trade", c.sus.no_trade);
    f("sus.muster", c.sus.muster);
    f("sus.lattice", c.sus.lattice);
    f("spy.enabled", c.spy.enabled);
    f("spy.range_days", c.spy.range_days);
    f("spy.pay", c.spy.pay);
    f("spy.copy_mult", c.spy.copy_mult);
    f("spy.share", c.spy.share);
    f("stealth.gain", c.stealth.gain);
    f("stealth.max", c.stealth.max);
    f("stealth.hull", c.stealth.hull);
    f("pirel.accept", c.pirel.accept);
    f("pirel.success", c.pirel.success);
    f("pirel.fail", c.pirel.fail);
    f("pirel.rest", c.pirel.rest);
    f("pirel.fade", c.pirel.fade);
    f("authority.risk_post", c.authority.risk_post);
    f("authority.clear_days", c.authority.clear_days);
    f("authority.pay", c.authority.pay);
    f("authority.contracts", c.authority.contracts);
    f("authority.opinion_per_job", c.authority.opinion_per_job);

    f("rel.fade", c.rel.fade);
    f("rel.culture_rest", c.rel.culture_rest);
    f("rel.recent_deeds", c.rel.recent_deeds);

    constexpr const char* deeds[] = {"help_sent", "help_missed", "planet_granted", "patronage", "tax_high",
                                     "passed_over", "call_answered", "call_refused", "border_held", "job_done",
                                     "attacked", "tax_low", "caught", "mission_failed", "relief_used",
                                     "relief_granted", "relief_refused", "objective_declined", "bounty_unpaid",
                                     "faction_job", "vote_lost", "overruled", "kept_at_peace", "gift", "rumour", "slander", "pay_missed", "forsworn"};
    for (std::size_t i = 0; i < c.deed.amount.size(); ++i) f(std::string("deed.") + deeds[i], c.deed.amount[i]);

    f("vote.took_bonus", c.vote.took_bonus);
    f("vote.self_bonus", c.vote.self_bonus);
    f("vote.w_danger", c.vote.w_danger);
    f("vote.overrule_cost", c.vote.overrule_cost);
    f("vote.veto_days", c.vote.veto_days);
    f("vote.veto_grudge", c.vote.veto_grudge);
    f("vote.enabled", c.vote.enabled);
    f("vote.steward_share", c.vote.steward_share);
    f("ambition.share_floor", c.ambition.share_floor);
    f("ambition.opinion_scale", c.ambition.opinion_scale);
    f("ambition.rebel_scale", c.ambition.rebel_scale);

    f("fealty.cascade", c.fealty.cascade);
    f("fealty.tribute_norm", c.fealty.tribute_norm);
    f("fealty.faction_norm", c.fealty.faction_norm);
    f("fealty.full_months", c.fealty.full_months);
    f("fealty.rate_step", c.fealty.rate_step);
    f("fealty.rate_min", c.fealty.rate_min);
    f("fealty.rate_max", c.fealty.rate_max);
    f("fealty.safe_opinion", c.fealty.safe_opinion);
    f("fealty.foresight_months", c.fealty.foresight_months);
    f("fealty.risk_share", c.fealty.risk_share);
    f("fealty.room_floor", c.fealty.room_floor);
    f("fealty.defect_opinion", c.fealty.defect_opinion);
    f("fealty.defect_weeks", c.fealty.defect_weeks);
    f("fealty.threat_days", c.fealty.threat_days);
    f("fealty.rival_opinion", c.fealty.rival_opinion);
    f("fealty.alone_share", c.fealty.alone_share);
    f("fealty.w_protect", c.fealty.w_protect);
    f("fealty.petition_planets", c.fealty.petition_planets);
    f("fealty.petition_p", c.fealty.petition_p);
    f("fealty.w_favor", c.fealty.w_favor);
    f("fealty.capture_bonus", c.fealty.capture_bonus);

    f("civil.base", c.civil.base);
    f("civil.settle_days", c.civil.settle_days);
    f("civil.floor", c.civil.floor);
    f("civil.risk", c.civil.risk);
    f("civil.contraband", c.civil.contraband);
    f("civil.enemies", c.civil.enemies);
    f("civil.size", c.civil.size);
    f("civil.size_free", c.civil.size_free);
    f("civil.crowd", c.civil.crowd);
    f("civil.grow_none", c.civil.grow_none);
    f("civil.grow_full", c.civil.grow_full);
    f("civil.defence", c.civil.defence);
    f("civil.defence_levels", c.civil.defence_levels);
    f("civil.fleet", c.civil.fleet);
    f("civil.fleet_half", c.civil.fleet_half);
    f("civil.culture", c.civil.culture);
    f("civil.levy", c.civil.levy);
    f("civil.revolt_below", c.civil.revolt_below);
    f("civil.revolt", c.civil.revolt);
    f("civil.garrison", c.civil.garrison);
    f("civil.guard_min", c.civil.guard_min);
    f("civil.guard_max", c.civil.guard_max);
    f("project.first_days", c.project.first_days);
    f("project.step", c.project.step);
    f("project.defence_first", c.project.defence_first);
    f("project.defence_step", c.project.defence_step);
    f("project.repair", c.project.repair);
    f("project.max_speed", c.project.max_speed);
    f("project.parts", c.project.parts);
    f("project.share", c.project.share);
    f("project.drawdown_months", c.project.drawdown_months);
    f("project.industry", c.project.industry);
    f("project.works", c.project.works);
    f("project.constabulary", c.project.constabulary);
    f("project.train", c.project.train);
    f("project.train_max", c.project.train_max);
    f("project.abundant_price", c.project.abundant_price);
    f("project.abundant_days", c.project.abundant_days);
    f("project.train_labour", c.project.train_labour);
    f("project.pirate_rate", c.project.pirate_rate);
    f("project.start", c.project.start);
    f("project.start_vassal", c.project.start_vassal);
    f("project.start_lord_max", c.project.start_lord_max);
    f("project.start_capital", c.project.start_capital);
    f("budget.diminishing", c.budget.diminishing);
    f("budget.hoard", c.budget.hoard);
    f("budget.reserve_months", c.budget.reserve_months);
    f("budget.hoard_cap", c.budget.hoard_cap);
    f("budget.drawdown_months", c.budget.drawdown_months);
    f("budget.savings_months", c.budget.savings_months);
    f("budget.war_drawdown_months", c.budget.war_drawdown_months);
    f("budget.keep_months", c.budget.keep_months);

    f("value.defence", c.value.defence);
    f("value.power_ref", c.value.power_ref);
    f("value.patronage_months", c.value.patronage_months);

    f("value.war_mult", c.value.war_mult);
    f("value.border_mult", c.value.border_mult);
    f("value.pirate_mult", c.value.pirate_mult);
    f("value.security_unit", c.value.security_unit);
    f("value.invade_months", c.value.invade_months);
    f("value.blockade_months", c.value.blockade_months);
    f("value.retake_months", c.value.retake_months);
    f("value.gate_months", c.value.gate_months);
    f("value.fear_months", c.value.fear_months);
    f("value.aftermath_months", c.value.aftermath_months);
    f("value.protect", c.value.protect);

    f("dip.neighbour_days", c.dip.neighbour_days);
    f("dip.chest_months", c.dip.chest_months);
    f("dip.border_days", c.dip.border_days);
    f("dip.w_idle", c.dip.w_idle);
    f("dip.w_targets", c.dip.w_targets);
    f("dip.w_strength", c.dip.w_strength);
    f("dip.w_peace", c.dip.w_peace);
    f("dip.w_wars", c.dip.w_wars);
    f("dip.w_losses", c.dip.w_losses);
    f("dip.declare_threshold", c.dip.declare_threshold);
    f("dip.vote_means", c.dip.vote_means);
    f("dip.raid_worth", c.dip.raid_worth);
    f("dip.strength_per_planet", c.dip.strength_per_planet);
    f("dip.w_giant", c.dip.w_giant);
    f("dip.giant_ratio", c.dip.giant_ratio);
    f("dip.w_treasury", c.dip.w_treasury);
    f("dip.min_war_days", c.dip.min_war_days);
    f("dip.talk_days", c.dip.talk_days);
    f("dip.price_strength", c.dip.price_strength);
    f("dip.price_demand", c.dip.price_demand);
    f("dip.price_vote", c.dip.price_vote);
    f("dip.price_drift", c.dip.price_drift);
    f("dip.price_planets", c.dip.price_planets);
    f("dip.price_power", c.dip.price_power);
    f("dip.price_sieges", c.dip.price_sieges);
    f("dip.price_empty", c.dip.price_empty);
    f("dip.gain_weight", c.dip.gain_weight);
    f("dip.price_taken", c.dip.price_taken);
    f("dip.taken_halflife_months", c.dip.taken_halflife_months);
    f("dip.ceasefire_days", c.dip.ceasefire_days);

    f("army.muster_days", c.army.muster_days);
    f("army.detour_ratio", c.army.detour_ratio);
    f("army.min_win", c.army.min_win);

    f("combat.lethality", c.combat.lethality);
    f("combat.noise", c.combat.noise);
    f("combat.retreat_base", c.combat.retreat_base);
    f("combat.retreat_risk", c.combat.retreat_risk);
    f("combat.retreat_loss", c.combat.retreat_loss);
    f("combat.stand", c.combat.stand);
    f("combat.stand_risk", c.combat.stand_risk);
    f("combat.rout", c.combat.rout);
    f("combat.home_bonus", c.combat.home_bonus);
    f("combat.slow_bonus", c.combat.slow_bonus);
    f("combat.retreat_fire", c.combat.retreat_fire);
    f("combat.retreat_escape", c.combat.retreat_escape);
    f("combat.cargo_destroyed", c.combat.cargo_destroyed);
    f("combat.escape_power", c.combat.escape_power);
    f("combat.disable_p", c.combat.disable_p);
    f("pod.death_p", c.combat.pod_death_p);

    f("defence.per_level", c.defence.per_level);
    f("defence.regen", c.defence.regen);
    f("defence.repair_parts", c.defence.repair_parts);
    f("defence.station_health", c.defence.station_health);
    f("defence.station_fire", c.defence.station_fire);
    f("defence.planet_health", c.defence.planet_health);
    f("defence.planet_fire", c.defence.planet_fire);
    f("defence.pace", c.defence.pace);
    f("defence.cover_whole", c.defence.cover_whole);
    f("defence.cover_bare", c.defence.cover_bare);
    f("defence.cover_fire", c.defence.cover_fire);
    f("defence.cover_room", c.defence.cover_room);
    f("blockade.enabled", c.blockade.enabled);
    f("blockade.defence_share", c.blockade.defence_share);
    f("blockade.hold_days", c.blockade.hold_days);

    f("capture.happiness_drop", c.capture.happiness_drop);
    f("capture.order", c.capture.order);
    f("capture.stay_min", c.capture.stay_min);
    f("capture.stay_max", c.capture.stay_max);
    f("capture.stay_noise", c.capture.stay_noise);
    f("capture.stock_loss", c.capture.stock_loss);
    f("capture.pop_loss", c.capture.pop_loss);
    f("capture.defence_kept", c.capture.defence_kept);
    f("capture.levels_kept", c.capture.levels_kept);

    f("hire.missed_months", c.hire.missed_months);
    f("hire.range_days", c.hire.range_days);
    f("hire.stipend_per_power", c.hire.stipend_per_power);
    f("hire.rep_half", c.hire.rep_half);
    f("hire.rep_mult", c.hire.rep_mult);
    f("hire.bonus_months", c.hire.bonus_months);
    f("hire.bid_max", c.hire.bid_max);
    f("hire.lure_margin", c.hire.lure_margin);

    for (auto [post, wt] : {std::pair{"governor", &c.fit.governor}, std::pair{"steward", &c.fit.steward},
                            std::pair{"commander", &c.fit.commander}}) {
        const std::string k = std::string("fit.") + post + ".";
        f(k + "power", wt->power);
        f(k + "trade", wt->trade);
        f(k + "rep", wt->rep);
        f(k + "opinion", wt->opinion);
        f(k + "culture", wt->culture);
    }
    f("fit.cargo_half", c.fit.cargo_half);
    f("fit.select", c.fit.select);
    f("steward.enabled", c.steward.enabled);
    f("share.governor", c.share.governor);
    f("share.steward", c.share.steward);
    f("share.usual", c.share.usual);
    f("share.curve", c.share.curve);
    f("share.most", c.share.most);
    f("court.gift_months", c.court.gift_months);
    f("court.trace", c.court.trace);
    f("court.reserve_months", c.court.reserve_months);
    f("loan.relief_fee", c.loan.relief_fee);
    f("loan.max_days", c.loan.max_days);
    f("relief.shortfall", c.relief.shortfall);
    f("relief.income_share", c.relief.income_share);
    f("relief.capture_months", c.relief.capture_months);
    f("relief.rate", c.relief.rate);
    f("relief.clear_weeks", c.relief.clear_weeks);
    f("player.start_wealth", c.player.start_wealth);
    f("player.relief", c.player.relief);
    f("player.pay", c.player.pay);
    f("player.scrap", c.player.scrap);
    f("player.order_days", c.player.order_days);
    f("player.order_rest", c.player.order_rest);
    f("player.refusal", c.player.refusal);
    f("player.dismissed_at", c.player.dismissed_at);
    f("player.stand", c.player.stand);
    f("player.council_days", c.player.council_days);
    f("player.tourney_ticket", c.player.tourney_ticket);
    f("player.tourney_days", c.player.tourney_days);
    f("player.prowess_step", c.player.prowess_step);
    f("bounty.share", c.bounty.share);
    f("bounty.planet_months", c.bounty.planet_months);
    f("bounty.gate_months", c.bounty.gate_months);
    f("spoils.per_prosperity", c.spoils.per_prosperity);
    f("spoils.treasury_share", c.spoils.treasury_share);
    f("armada.enabled", c.armada.enabled);
    f("armada.wage_min", c.armada.wage_min);
    f("armada.wage_max", c.armada.wage_max);
    f("armada.seat_chance", c.armada.seat_chance);
    f("armada.lord_chance", c.armada.lord_chance);
    f("armada.turnout", c.armada.turnout);
    f("armada.enough", c.armada.enough);
    f("armada.faction_share", c.armada.faction_share);
    f("armada.reach_days", c.armada.reach_days);
    f("armada.rally_days", c.armada.rally_days);
    f("armada.wait_days", c.armada.wait_days);
    f("armada.retry_days", c.armada.retry_days);
    f("armada.look_days", c.armada.look_days);
    f("armada.stake_months", c.armada.stake_months);

    f("dues.access", c.dues.access);
    f("dues.gate", c.dues.gate);
    f("dues.hop", c.dues.hop);
    f("authority.maintenance", c.dues.maintenance);

    f("gen.width", c.gen.width);
    f("gen.height", c.gen.height);
    f("gen.planets", c.gen.planets);
    f("gen.regions", c.gen.regions);
    f("gen.seats", c.gen.seats);
    f("gen.fringe_share", c.gen.fringe_share);
    f("gen.fringe_random", c.gen.fringe_random);
    f("gen.fringe_small", c.gen.fringe_small);
    f("gen.system_sizes", c.gen.system_sizes);
    f("gen.lattice_loops", c.gen.lattice_loops);
    f("gen.lattice_ring", c.gen.lattice_ring);
    f("gen.lattice_detour", c.gen.lattice_detour);
    f("gen.lattice_angle", c.gen.lattice_angle);
    f("gen.gate_distance", c.gen.gate_distance);
    f("gen.gate_spread", c.gen.gate_spread);
    f("gen.min_producers", c.gen.min_producers);
    f("gen.min_chain_producers", c.gen.min_chain_producers);
    f("gen.start_treasury", c.gen.start_treasury);
    f("gen.warmup_days", c.gen.warmup_days);
    f("gen.moon_share", c.gen.moon_share);
    f("gen.max_bodies", c.gen.max_bodies);
    f("gen.split_planets", c.gen.split_planets);
    f("gen.pop_median", c.gen.pop_median);
    f("gen.pop_spread", c.gen.pop_spread);
    f("gen.region_pop_spread", c.gen.region_pop_spread);
    f("gen.moon_pop", c.gen.moon_pop);
    f("gen.start_happiness", c.gen.start_happiness);
    f("gen.weight_spread", c.gen.weight_spread);
    f("gen.favour_mult", c.gen.favour_mult);
    f("gen.home_regions", c.gen.home_regions);
    f("gen.away", c.gen.away);
    f("gen.role_extract", c.gen.role_extract);
    f("gen.role_refine", c.gen.role_refine);
    f("gen.role_make", c.gen.role_make);
    f("gen.fringe_ls_mult", c.gen.fringe_ls_mult);
    f("gen.independent_share", c.gen.independent_share);
    f("gen.commanders_per_income", c.gen.commanders_per_income);
    f("gen.pirate_planets", c.gen.pirate_planets);
    f("gen.enclaves", c.gen.enclaves);
    f("gen.enclave_min", c.gen.enclave_min);
    f("gen.enclave_max", c.gen.enclave_max);
    f("gen.lode_min", c.gen.lode_min);
    f("gen.lode_max", c.gen.lode_max);
    f("gen.lane_edge", c.gen.lane_edge);
    f("gen.gate_lanes", c.gen.gate_lanes);
    f("gen.far_lanes", c.gen.far_lanes);
    f("gen.lode_clear", c.gen.lode_clear);
    f("gen.remotes", c.gen.remotes);
    f("gen.remote_pop", c.gen.remote_pop);
    f("gen.remote_rich", c.gen.remote_rich);
    f("gen.mixed_share", c.gen.mixed_share);
    f("gen.cultures", c.gen.cultures);
    f("gen.core_radius", c.gen.core_radius);
    f("gen.gap_width", c.gen.gap_width);
    f("gen.gap_wander", c.gen.gap_wander);
    f("gen.border_band", c.gen.border_band);
    f("gen.border_band_edge", c.gen.border_band_edge);
    f("gen.core_planets", c.gen.core_planets);
    f("gen.gap_planets", c.gen.gap_planets);
    f("gen.lode_pirates", c.gen.lode_pirates);
    f("gen.commander_warships", c.gen.commander_warships);
    f("gen.established", c.gen.established);
    f("gen.established_class", c.gen.established_class);
}

class ConfigError : public std::runtime_error {
public:
    using std::runtime_error::runtime_error;
};

// Missing keys keep their defaults. Unknown keys, wrong types and invalid values throw
// ConfigError, so a typo in a config file can't pass silently.
Config parse_config(std::string_view toml_text, std::string_view source = "config");
Config load_config_file(const std::string& path);
void validate(const Config& config);

// The full config, defaults included, as TOML (written into each run's output, ARC-7).
std::string to_toml(const Config& config);

}  // namespace lattice
