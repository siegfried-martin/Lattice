#include "lattice/config.hpp"

#include <array>
#include <cmath>
#include <numeric>
#include <fstream>
#include <set>
#include <sstream>
#include <type_traits>

#include <toml.hpp>

namespace lattice {

namespace {

std::string where(std::string_view source, const toml::node& node) {
    std::ostringstream out;
    out << source << ":" << node.source().begin.line;
    return out.str();
}

// Collects every leaf key, dotted, so unknown ones can be reported.
void collect_keys(const toml::table& table, const std::string& prefix,
                  std::set<std::string>& out) {
    for (auto&& [key, node] : table) {
        std::string path = prefix.empty() ? std::string(key.str()) : prefix + "." + std::string(key.str());
        if (const toml::table* sub = node.as_table()) {
            collect_keys(*sub, path, out);
        } else {
            out.insert(path);
        }
    }
}

template <class T>
struct is_std_array : std::false_type {};
template <std::size_t N>
struct is_std_array<std::array<double, N>> : std::true_type {};

// Inserts value at a dotted path, creating the tables on the way.
template <class T>
void insert_path(toml::table& root, std::string_view path, const T& value) {
    toml::table* table = &root;
    std::size_t start = 0;
    for (std::size_t dot; (dot = path.find('.', start)) != std::string_view::npos; start = dot + 1) {
        auto [it, _] = table->insert(path.substr(start, dot - start), toml::table{});
        table = it->second.as_table();
    }
    if constexpr (is_std_array<T>::value) {
        toml::array array;
        for (double v : value) array.push_back(v);
        table->insert_or_assign(path.substr(start), std::move(array));
    } else {
        table->insert_or_assign(path.substr(start), value);
    }
}

}  // namespace

Config parse_config(std::string_view toml_text, std::string_view source) {
    toml::table table;
    try {
        table = toml::parse(toml_text, source);
    } catch (const toml::parse_error& e) {
        std::ostringstream out;
        out << source << ":" << e.source().begin.line << ": " << e.description();
        throw ConfigError(out.str());
    }

    Config config;
    std::set<std::string> known;
    for_each_field(config, [&](std::string_view key, auto& field) {
        known.insert(std::string(key));
        toml::node_view node = table.at_path(key);
        if (!node) return;
        using T = std::remove_reference_t<decltype(field)>;
        if constexpr (std::is_same_v<T, double>) {
            if (auto f = node.as_floating_point()) {
                field = f->get();
            } else if (auto i = node.as_integer()) {
                field = static_cast<double>(i->get());
            } else {
                throw ConfigError(where(source, *node.node()) + ": " + std::string(key) + " must be a number");
            }
        } else if constexpr (is_std_array<T>::value) {
            const toml::array* array = node.as_array();
            if (!array || array->size() != field.size()) {
                throw ConfigError(where(source, *node.node()) + ": " + std::string(key) + " must be a list of " +
                                  std::to_string(field.size()) + " numbers");
            }
            for (std::size_t i = 0; i < field.size(); ++i) {
                const toml::node& item = *array->get(i);
                if (auto f = item.as_floating_point()) {
                    field[i] = f->get();
                } else if (auto n = item.as_integer()) {
                    field[i] = static_cast<double>(n->get());
                } else {
                    throw ConfigError(where(source, item) + ": " + std::string(key) + " must be a list of numbers");
                }
            }
        } else if constexpr (std::is_same_v<T, bool>) {
            auto b = node.as_boolean();
            if (!b) throw ConfigError(where(source, *node.node()) + ": " + std::string(key) + " must be true or false");
            field = b->get();
        } else {
            static_assert(std::is_same_v<T, std::int64_t>, "add parsing for this field type");
            auto i = node.as_integer();
            if (!i) throw ConfigError(where(source, *node.node()) + ": " + std::string(key) + " must be an integer");
            field = i->get();
        }
    });

    std::set<std::string> present;
    collect_keys(table, "", present);
    for (const std::string& key : present) {
        if (!known.contains(key)) {
            throw ConfigError(where(source, *table.at_path(key).node()) + ": unknown key " + key);
        }
    }

    validate(config);
    return config;
}

Config load_config_file(const std::string& path) {
    std::ifstream in(path, std::ios::binary);
    if (!in) throw ConfigError("cannot open config " + path);
    std::ostringstream text;
    text << in.rdbuf();
    return parse_config(text.str(), path);
}

void validate(const Config& c) {
    auto require = [](bool ok, const std::string& message) {
        if (!ok) throw ConfigError(message);
    };
    auto positive = [&](double v, const char* key) { require(v > 0, std::string(key) + " must be above 0"); };
    auto non_negative = [&](double v, const char* key) { require(v >= 0, std::string(key) + " can't be negative"); };
    auto share = [&](double v, const char* key) { require(v >= 0 && v <= 1, std::string(key) + " must be 0 to 1"); };

    positive(c.time.real_seconds_per_day, "time.real_seconds_per_day");
    positive(static_cast<double>(c.time.space_step_minutes), "time.space_step_minutes");
    positive(static_cast<double>(c.time.battle_round_hours), "time.battle_round_hours");
    positive(static_cast<double>(c.time.labour_days), "time.labour_days");
    positive(static_cast<double>(c.time.budget_days), "time.budget_days");
    positive(static_cast<double>(c.time.diplomacy_days), "time.diplomacy_days");
    positive(static_cast<double>(c.time.payment_days), "time.payment_days");
    require(c.debug.pings >= 0 && c.debug.pings <= 1'000'000, "debug.pings must be 0 to 1,000,000");

    for (int i = 0; i < kGoodCount; ++i) {
        const auto& g = c.goods[static_cast<std::size_t>(i)];
        const std::string name = "good." + std::string(good_name(static_cast<Good>(i)));
        require(g.base_price > 0, name + ".base_price must be above 0");
        require(g.reserve_days > 0, name + ".reserve_days must be above 0");
        require(g.k > 0, name + ".k must be above 0");
        require(g.consumption >= 0, name + ".consumption can't be negative");
        require(g.yield > 0, name + ".yield must be above 0");
        require(g.input > 0, name + ".input must be above 0");
        require(g.potency > 0, name + ".potency must be above 0");
        require(g.deposits >= 0 && g.deposits <= 1000, name + ".deposits must be 0 to 1,000");
    }

    positive(c.price.min, "price.min");
    require(c.price.max >= c.price.min, "price.max must be at least price.min");
    require(c.price.spread >= 0 && c.price.spread < 2, "price.spread must be 0 to 2");
    positive(c.price.chunk, "price.chunk");
    require(c.price.sell_floor >= 0 && c.price.sell_floor <= 1, "price.sell_floor must be 0 to 1");

    require(c.econ.tax >= 0 && c.econ.tax < 1, "econ.tax must be 0 to 1");
    require(c.econ.mined_duty >= 0 && c.econ.tax + c.econ.mined_duty < 1, "econ.mined_duty must be 0 to 1 with econ.tax");
    non_negative(c.econ.op_per_capita, "econ.op_per_capita");
    share(c.econ.levy, "econ.levy");
    require(c.econ.levy_min >= 0 && c.econ.levy_min <= c.econ.levy && c.econ.levy <= c.econ.levy_max && c.econ.levy_max <= 1, "econ.levy must be between econ.levy_min and econ.levy_max, all 0 to 1");
    require(c.econ.tax_max >= c.econ.tax && c.econ.tax_max + c.econ.mined_duty < 1, "econ.tax_max must be at least econ.tax, and under 1 with econ.mined_duty");
    require(c.econ.money_close_days >= 1, "econ.money_close_days must be at least 1");
    share(c.lux.eat_share, "lux.eat_share");
    positive(c.lux.eat_share, "lux.eat_share");
    non_negative(c.lux.prefer, "lux.prefer");
    require(c.lux.normal > 0, "lux.normal must be above 0");
    require(c.lux.first_own > 0, "lux.first_own must be above 0");
    require(c.lux.first_all > 0, "lux.first_all must be above 0");
    share(c.lux.fed_fill, "lux.fed_fill");
    require(c.econ.money_days > 0, "econ.money_days must be above 0");

    non_negative(c.pop.growth_rate, "pop.growth_rate");
    share(c.pop.shrink_rate, "pop.shrink_rate");
    positive(c.pop.full_happy, "pop.full_happy");
    non_negative(c.pop.crowding, "pop.crowding");
    non_negative(c.pop.growth_factor_min, "pop.growth_factor_min");
    require(c.pop.growth_factor_max >= c.pop.growth_factor_min, "pop.growth_factor_max must be at least pop.growth_factor_min");
    non_negative(c.pirate.habit, "pirate.habit");
    positive(c.pirate.habit_days, "pirate.habit_days");
    positive(static_cast<double>(c.pop.contraband_window), "pop.contraband_window");

    positive(c.happy.need, "happy.need");
    non_negative(c.happy.lux, "happy.lux");
    non_negative(c.happy.contraband, "happy.contraband");
    non_negative(c.happy.hunger, "happy.hunger");
    require(c.happy.settle_days >= 1, "happy.settle_days must be at least 1");
    positive(c.happy.scale, "happy.scale");
    non_negative(c.happy.p_up, "happy.p_up");
    require(c.happy.p_down >= 0 && c.happy.p_down < 1, "happy.p_down must be 0 to below 1");

    positive(c.prod.eff_floor, "prod.eff_floor");
    require(c.prod.eff_floor <= c.prod.eff_low && c.prod.eff_low <= c.prod.eff_medium && c.prod.eff_medium <= c.prod.eff_high,
            "prod.eff_floor, _low, _medium and _high must rise in that order");
    non_negative(c.prod.labour_per_capita, "prod.labour_per_capita");
    share(c.prod.labour_shift, "prod.labour_shift");
    share(c.prod.retool_rate, "prod.retool_rate");
    non_negative(c.prod.skill_budget, "prod.skill_budget");
    require(c.prod.eff_low >= c.prod.eff_floor, "prod.eff_low must be at least prod.eff_floor (PRD-16)");
    positive(c.prod.labour_sharpness, "prod.labour_sharpness");
    non_negative(c.prod.floor_days, "prod.floor_days");
    non_negative(c.prod.sales_share, "prod.sales_share");
    non_negative(c.prod.idle_earn, "prod.idle_earn");

    share(c.event.drought_p, "event.drought_p");
    positive(static_cast<double>(c.event.drought_days), "event.drought_days");
    share(c.event.bumper_p, "event.bumper_p");
    positive(static_cast<double>(c.event.bumper_days), "event.bumper_days");
    positive(c.event.bumper_mult, "event.bumper_mult");
    positive(c.event.drought_mult, "event.drought_mult");
    share(c.event.festival_p, "event.festival_p");
    positive(static_cast<double>(c.event.festival_days), "event.festival_days");
    positive(c.event.festival_mult, "event.festival_mult");
    share(c.event.region_drought_p, "event.region_drought_p");

    non_negative(c.osmosis.range_days, "osmosis.range_days");
    non_negative(c.osmosis.rate, "osmosis.rate");
    positive(c.osmosis.falloff, "osmosis.falloff");
    share(c.osmosis.max_close, "osmosis.max_close");


    positive(c.travel.lattice_speed, "travel.lattice_speed");
    positive(c.travel.space_speed, "travel.space_speed");
    non_negative(c.travel.hop_days, "travel.hop_days");
    non_negative(c.travel.boost_speed, "travel.boost_speed");
    non_negative(c.travel.boost_gap, "travel.boost_gap");

    require(c.chars.target >= 0 && c.chars.target <= 1'000'000, "char.target must be 0 to 1,000,000");
    require(c.chars.spawn_per_day >= 0, "char.spawn_per_day can't be negative");
    non_negative(c.chars.start_wealth, "char.start_wealth");
    require(std::abs(c.chars.start_standing) <= 100, "char.start_standing must be -100 to 100");
    require(std::abs(c.mission.courier_standing) <= 100, "mission.courier_standing must be -100 to 100");
    share(c.chars.warriors, "char.warriors");
    require(c.chars.broke_days >= 0, "char.broke_days can't be negative");
    for (const auto& k : c.ship.classes) {
        require(k.combat >= 0 && k.cargo >= 0, "ship combat and cargo can't be negative");
        require(k.speed > 0 && k.price > 0, "ship speed and price must be above 0");
    }
    require(c.ship.culture_spread >= 0 && c.ship.culture_spread < 1, "ship.culture_spread must be 0 to 1");
    share(c.ship.stock_own, "ship.stock_own");
    share(c.ship.stock_common, "ship.stock_common");
    share(c.ship.stock_border, "ship.stock_border");
    require(c.ship.border_reach > 0 && c.ship.stock_days > 0, "ship.border_reach and ship.stock_days must be above 0");
    share(c.ship.resale, "ship.resale");
    non_negative(c.ship.insurance_premium, "ship.insurance_premium");
    share(c.ship.insurance_payout, "ship.insurance_payout");
    for (const auto& k : c.ship.classes) non_negative(k.crew, "ship.<class>.crew");
    non_negative(c.fleet.maintenance, "fleet.maintenance");
    non_negative(c.fleet.crew_wage, "fleet.crew_wage");
    non_negative(c.fleet.munitions_per_power, "fleet.munitions_per_power");
    non_negative(c.fleet.mend, "fleet.mend");
    require(c.fleet.max_ships >= 1, "fleet.max_ships must be at least 1");
    require(c.merchant.candidates >= 0, "merchant.candidates must be 0 (all it knows) or more");
    non_negative(c.merchant.info_value, "merchant.info_value");
    non_negative(c.merchant.salary, "merchant.salary");
    non_negative(c.merchant.per_planet, "merchant.per_planet");
    positive(c.merchant.stale_days, "merchant.stale_days");
    non_negative(c.merchant.price_fade, "merchant.price_fade");
    share(c.merchant.guess_fetch, "merchant.guess_fetch");
    share(c.merchant.choice_band, "merchant.choice_band");
    non_negative(c.merchant.drop_days, "merchant.drop_days");
    require(c.merchant.ship_markets >= 0, "merchant.ship_markets must be 0 or more");
    non_negative(c.merchant.weigh_days, "merchant.weigh_days");
    non_negative(c.merchant.wander_after_days, "merchant.wander_after_days");
    non_negative(c.merchant.wander_days, "merchant.wander_days");
    non_negative(c.merchant.dock_hours, "merchant.dock_hours");
    non_negative(c.mission.pay_growth, "mission.pay_growth");
    positive(static_cast<double>(c.mission.expiry_days), "mission.expiry_days");
    non_negative(c.mission.courier_pay, "mission.courier_pay");
    non_negative(c.mission.scout_pay, "mission.scout_pay");
    positive(c.mission.deadline_mult, "mission.deadline_mult");
    require(c.mission.rush_age > 0 && c.mission.rush_age <= 1, "mission.rush_age must be above 0 and at most 1");
    positive(c.mission.rush_mult, "mission.rush_mult");
    positive(c.mission.rush_scout, "mission.rush_scout");
    require(std::max(c.mission.rush_mult, c.mission.rush_scout) <= c.mission.deadline_mult, "mission.rush_mult and mission.rush_scout can't be above mission.deadline_mult");
    non_negative(c.passenger.fare, "passenger.fare");
    share(c.migrate.share, "migrate.share");
    share(c.migrate.patience, "migrate.patience");
    positive(c.migrate.load, "migrate.load");
    positive(c.migrate.per_ton, "migrate.per_ton");
    non_negative(c.migrate.max_days, "migrate.max_days");
    non_negative(c.migrate.margin, "migrate.margin");
    positive(c.house.hold, "house.hold");
    non_negative(c.house.least, "house.least");
    share(c.house.stake, "house.stake");
    non_negative(c.house.fee_day, "house.fee_day");
    non_negative(c.house.fee_ton, "house.fee_ton");
    non_negative(c.house.min_profit, "house.min_profit");
    require(c.house.stops >= 1, "house.stops must be at least 1");
    non_negative(c.house.detour, "house.detour");
    share(c.house.learn, "house.learn");
    require(c.passenger.per_planet >= 0, "passenger.per_planet must be at least 0");
    positive(c.passenger.max_days, "passenger.max_days");
    positive(static_cast<double>(c.passenger.expiry_days), "passenger.expiry_days");
    require(c.passenger.rush_age > 0 && c.passenger.rush_age <= 1, "passenger.rush_age must be above 0 and at most 1");
    non_negative(c.passenger.wait_min_days, "passenger.wait_min_days");
    require(c.passenger.wait_max_days >= c.passenger.wait_min_days, "passenger.wait_max_days must be at least passenger.wait_min_days");
    require(c.order.trigger_fill >= 0 && c.order.trigger_fill <= 1, "order.trigger_fill must be 0 to 1");
    non_negative(c.order.courier_pay, "order.courier_pay");
    positive(c.order.price_share, "order.price_share");
    non_negative(c.order.courier_wait_days, "order.courier_wait_days");
    positive(static_cast<double>(c.order.supply_days), "order.supply_days");
    share(c.board.cut, "board.cut");
    share(c.board.rush_cut, "board.rush_cut");
    share(c.board.rush_fill, "board.rush_fill");
    share(c.board.load_share, "board.load_share");
    require(c.board.rush_deadline >= 1, "board.rush_deadline must be at least 1");
    share(c.board.learn, "board.learn");
    require(c.board.first_slip >= 0 && c.board.first_slip < 1, "board.first_slip must be 0 to below 1");
    require(c.board.forget_days >= 1, "board.forget_days must be at least 1");
    positive(c.board.stale_days, "board.stale_days");
    non_negative(c.board.capital, "board.capital");
    non_negative(c.board.opinion, "board.opinion");
    positive(c.hunt.risk_post, "hunt.risk_post");
    require(c.hunt.risk_max >= c.hunt.risk_post, "hunt.risk_max can't be below hunt.risk_post");
    non_negative(c.hunt.pay, "hunt.pay");
    positive(c.hunt.days, "hunt.days");
    require(c.hunt.kills >= 1, "hunt.kills must be at least 1");
    positive(c.hunt.power, "hunt.power");
    require(c.hunt.odds >= 1, "hunt.odds must be at least 1");
    share(c.hunt.named_share, "hunt.named_share");
    positive(c.hunt.named_power, "hunt.named_power");
    non_negative(c.hunt.named_pay, "hunt.named_pay");
    non_negative(c.hunt.range, "hunt.range");
    positive(c.hunt.fleet_risk, "hunt.fleet_risk");
    non_negative(c.hunt.fleet_days, "hunt.fleet_days");
    non_negative(c.hunt.fleet_share, "hunt.fleet_share");
    non_negative(c.hunt.reach_days, "hunt.reach_days");
    non_negative(c.hunt.track, "hunt.track");
    non_negative(c.hunt.find, "hunt.find");
    non_negative(c.skill.gain, "skill.gain");
    non_negative(c.skill.max, "skill.max");
    non_negative(c.skill.bonus, "skill.bonus");
    non_negative(c.spend.threshold_base, "spend.threshold_base");
    non_negative(c.spend.reserve_months, "spend.reserve_months");
    positive(static_cast<double>(c.courier.interval_days), "courier.interval_days");
    non_negative(c.courier.run_cost, "courier.run_cost");
    share(c.courier.mission_share, "courier.mission_share");
    non_negative(c.scout.min_combat, "scout.min_combat");
    positive(c.scout.stale_days, "scout.stale_days");
    non_negative(c.scout.sweep_pay, "scout.sweep_pay");
    positive(c.scout.sweep_reach, "scout.sweep_reach");
    non_negative(c.scout.sworn_share, "scout.sworn_share");
    non_negative(c.scout.term_months, "scout.term_months");
    positive(c.space.detect_range, "space.detect_range");
    non_negative(c.space.meet_cooldown_hours, "space.meet_cooldown_hours");
    non_negative(c.fuel.burn, "fuel.burn");
    positive(c.fuel.emergency, "fuel.emergency");
    share(c.gen.independent_share, "gen.independent_share");
    non_negative(c.gen.commanders_per_income, "gen.commanders_per_income");
    share(c.rel.fade, "rel.fade");
    require(c.rel.recent_deeds >= 0, "rel.recent_deeds can't be negative");
    share(c.fealty.tribute_norm, "fealty.tribute_norm");
    share(c.fealty.faction_norm, "fealty.faction_norm");
    require(c.fealty.full_months > 0, "fealty.full_months must be above 0");
    share(c.fealty.rate_step, "fealty.rate_step");
    positive(c.fealty.foresight_months, "fealty.foresight_months");
    share(c.fealty.risk_share, "fealty.risk_share");
    require(c.fealty.room_floor > 0 && c.fealty.room_floor <= 1, "fealty.room_floor must be in (0, 1]");
    require(c.fealty.rate_min >= 0 && c.fealty.rate_max <= 1 && c.fealty.rate_min <= c.fealty.rate_max,
            "fealty.rate_min and rate_max must be 0 <= min <= max <= 1");
    require(c.fealty.defect_weeks >= 0, "fealty.defect_weeks can't be negative");
    require(c.budget.diminishing > 0 && c.budget.diminishing < 1, "budget.diminishing must be between 0 and 1");
    non_negative(c.value.defence, "value.defence");
    positive(c.value.power_ref, "value.power_ref");
    non_negative(c.value.patronage_months, "value.patronage_months");
    non_negative(c.hire.range_days, "hire.range_days");
    positive(c.hire.stipend_per_power, "hire.stipend_per_power");
    require(c.hire.missed_months >= 1, "hire.missed_months must be at least 1");
    positive(c.hire.rep_half, "hire.rep_half");
    positive(c.fit.cargo_half, "fit.cargo_half");
    share(c.share.governor, "share.governor");
    share(c.share.steward, "share.steward");
    positive(c.share.usual, "share.usual");
    require(c.share.curve > 0 && c.share.curve <= 1, "share.curve must be above 0 and at most 1");
    share(c.share.most, "share.most");
    share(c.fit.select, "fit.select");
    require(c.share.governor + c.share.steward <= 1, "share.governor + share.steward can't pass 1");
    non_negative(c.court.gift_months, "court.gift_months");
    share(c.court.trace, "court.trace");
    non_negative(c.court.reserve_months, "court.reserve_months");
    non_negative(c.hire.rep_mult, "hire.rep_mult");
    non_negative(c.hire.bonus_months, "hire.bonus_months");
    require(c.hire.bid_max >= 1, "hire.bid_max must be at least 1");
    require(c.hire.lure_margin == 0 || c.hire.lure_margin >= 1, "hire.lure_margin must be 0 (off) or at least 1");
    non_negative(c.loan.relief_fee, "loan.relief_fee");
    positive(static_cast<double>(c.loan.max_days), "loan.max_days");
    share(c.relief.shortfall, "relief.shortfall");
    non_negative(c.relief.income_share, "relief.income_share");
    non_negative(c.relief.capture_months, "relief.capture_months");
    share(c.relief.rate, "relief.rate");
    require(c.relief.clear_weeks >= 0, "relief.clear_weeks can't be negative");
    non_negative(c.player.start_wealth, "player.start_wealth");
    non_negative(c.player.relief, "player.relief");
    require(c.player.pay >= 1, "player.pay must be at least 1");
    non_negative(c.player.scrap, "player.scrap");
    positive(c.player.stand, "player.stand");
    positive(c.player.council_days, "player.council_days");
    positive(c.player.order_days, "player.order_days");
    non_negative(c.player.order_rest, "player.order_rest");
    non_negative(c.player.refusal, "player.refusal");
    require(c.player.dismissed_at <= 0, "player.dismissed_at can't be positive");
    non_negative(c.player.tourney_ticket, "player.tourney_ticket");
    non_negative(c.player.tourney_days, "player.tourney_days");
    positive(c.player.prowess_step, "player.prowess_step");
    non_negative(c.bounty.share, "bounty.share");
    non_negative(c.spoils.per_prosperity, "spoils.per_prosperity");
    share(c.spoils.treasury_share, "spoils.treasury_share");
    share(c.army.min_win, "army.min_win");
    share(c.price.export_share, "price.export_share");
    share(c.price.maker_reserve, "price.maker_reserve");
    share(c.price.mined_share, "price.mined_share");
    positive(c.price.mined_days, "price.mined_days");
    non_negative(c.yard.reach_days, "yard.reach_days");
    share(c.yard.keep, "yard.keep");
    non_negative(c.yard.handling, "yard.handling");
    non_negative(c.yard.carriage, "yard.carriage");
    non_negative(c.vote.w_danger, "vote.w_danger");
    non_negative(c.vote.overrule_cost, "vote.overrule_cost");
    require(c.vote.veto_days >= 0, "vote.veto_days can't be negative");
    require(c.vote.veto_grudge >= 1, "vote.veto_grudge must be at least 1");
    share(c.vote.steward_share, "vote.steward_share");
    require(c.ambition.share_floor >= 0 && c.ambition.share_floor < 0.5, "ambition.share_floor must be in [0, 0.5)");
    positive(c.ambition.opinion_scale, "ambition.opinion_scale");
    non_negative(c.ambition.rebel_scale, "ambition.rebel_scale");
    non_negative(c.armada.stake_months, "armada.stake_months");
    require(c.armada.wage_min > 0 && c.armada.wage_min <= c.armada.wage_max, "armada.wage_min must be above 0 and at most wage_max");
    non_negative(c.armada.seat_chance, "armada.seat_chance");
    non_negative(c.armada.lord_chance, "armada.lord_chance");
    share(c.armada.turnout, "armada.turnout");
    require(c.armada.enough >= 1, "armada.enough must be at least 1");
    share(c.armada.faction_share, "armada.faction_share");
    positive(c.armada.reach_days, "armada.reach_days");
    positive(static_cast<double>(c.armada.rally_days), "armada.rally_days");
    require(c.armada.wait_days >= 0, "armada.wait_days can't be negative");
    non_negative(c.dip.raid_worth, "dip.raid_worth");
    non_negative(c.dip.w_giant, "dip.w_giant");
    require(c.dip.giant_ratio >= 1, "dip.giant_ratio must be at least 1");
    require(c.armada.retry_days >= 0 && c.armada.look_days >= 1, "armada.retry_days can't be negative, and look_days is at least 1");
    positive(c.value.fear_months, "value.fear_months");
    non_negative(c.dip.chest_months, "dip.chest_months");
    non_negative(c.bounty.planet_months, "bounty.planet_months");
    non_negative(c.bounty.gate_months, "bounty.gate_months");
    share(c.gen.commander_warships, "gen.commander_warships");
    non_negative(c.dues.access, "dues.access");
    non_negative(c.dues.gate, "dues.gate");
    non_negative(c.dues.hop, "dues.hop");
    share(c.dues.maintenance, "authority.maintenance");
    non_negative(c.value.war_mult, "value.war_mult");
    non_negative(c.value.border_mult, "value.border_mult");
    non_negative(c.value.pirate_mult, "value.pirate_mult");
    positive(c.value.security_unit, "value.security_unit");
    non_negative(c.value.invade_months, "value.invade_months");
    non_negative(c.value.gate_months, "value.gate_months");
    non_negative(c.value.aftermath_months, "value.aftermath_months");
    non_negative(c.value.protect, "value.protect");
    non_negative(c.dip.neighbour_days, "dip.neighbour_days");
    non_negative(c.dip.border_days, "dip.border_days");
    non_negative(c.dip.w_treasury, "dip.w_treasury");
    positive(c.budget.reserve_months, "budget.reserve_months");
    non_negative(c.budget.hoard, "budget.hoard");
    non_negative(c.budget.hoard_cap, "budget.hoard_cap");
    non_negative(c.budget.drawdown_months, "budget.drawdown_months");
    positive(c.budget.savings_months, "budget.savings_months");
    positive(c.budget.war_drawdown_months, "budget.war_drawdown_months");
    non_negative(c.budget.keep_months, "budget.keep_months");
    non_negative(static_cast<double>(c.dip.min_war_days), "dip.min_war_days");
    positive(c.dip.talk_days, "dip.talk_days");
    for (const auto& [v, name] : {std::pair{c.dip.price_strength, "dip.price_strength"}, {c.dip.price_demand, "dip.price_demand"},
                                  {c.dip.price_vote, "dip.price_vote"}, {c.dip.price_drift, "dip.price_drift"},
                                  {c.dip.price_planets, "dip.price_planets"}, {c.dip.price_power, "dip.price_power"},
                                  {c.dip.price_sieges, "dip.price_sieges"}, {c.dip.price_empty, "dip.price_empty"}}) {
        non_negative(v, name);
    }
    share(c.dip.gain_weight, "dip.gain_weight");
    non_negative(c.dip.price_taken, "dip.price_taken");
    positive(c.dip.taken_halflife_months, "dip.taken_halflife_months");
    positive(static_cast<double>(c.dip.ceasefire_days), "dip.ceasefire_days");
    positive(static_cast<double>(c.army.muster_days), "army.muster_days");
    non_negative(c.army.detour_ratio, "army.detour_ratio");
    non_negative(c.combat.lethality, "combat.lethality");
    require(c.combat.noise >= 0 && c.combat.noise < 1, "combat.noise must be 0 to 1");
    non_negative(c.combat.retreat_base, "combat.retreat_base");
    share(c.combat.retreat_loss, "combat.retreat_loss");
    non_negative(c.combat.stand, "combat.stand");
    non_negative(c.combat.stand_risk, "combat.stand_risk");
    non_negative(c.combat.rout, "combat.rout");
    require(c.combat.rout <= c.combat.stand, "combat.rout must not exceed combat.stand");
    non_negative(c.combat.home_bonus, "combat.home_bonus");
    non_negative(c.combat.slow_bonus, "combat.slow_bonus");
    share(c.combat.retreat_fire, "combat.retreat_fire");
    share(c.combat.retreat_escape, "combat.retreat_escape");
    share(c.combat.cargo_destroyed, "combat.cargo_destroyed");
    non_negative(c.combat.escape_power, "combat.escape_power");
    share(c.combat.disable_p, "combat.disable_p");
    share(c.combat.pod_death_p, "pod.death_p");
    non_negative(c.defence.per_level, "defence.per_level");
    non_negative(c.defence.repair_parts, "defence.repair_parts");
    positive(c.project.first_days, "project.first_days");
    require(c.project.step >= 1, "project.step must be at least 1");
    positive(c.project.defence_first, "project.defence_first");
    non_negative(c.project.defence_step, "project.defence_step");
    non_negative(c.project.repair, "project.repair");
    require(c.project.max_speed >= 1, "project.max_speed must be at least 1");
    positive(c.project.parts, "project.parts");
    positive(c.project.drawdown_months, "project.drawdown_months");
    share(c.project.share, "project.share");
    non_negative(c.project.industry, "project.industry");
    non_negative(c.project.works, "project.works");
    non_negative(c.project.constabulary, "project.constabulary");
    share(c.civil.base, "civil.base");
    share(c.civil.floor, "civil.floor");
    require(c.civil.settle_days >= 1, "civil.settle_days must be at least 1");
    share(c.civil.revolt_below, "civil.revolt_below");
    share(c.civil.revolt, "civil.revolt");
    non_negative(c.civil.garrison, "civil.garrison");
    non_negative(c.civil.guard_min, "civil.guard_min");
    require(c.civil.guard_max == 0 || c.civil.guard_max >= c.civil.guard_min, "civil.guard_max must be 0 or at least guard_min");
    positive(c.civil.fleet_half, "civil.fleet_half");
    non_negative(c.civil.risk, "civil.risk");
    non_negative(c.civil.contraband, "civil.contraband");
    non_negative(c.civil.enemies, "civil.enemies");
    non_negative(c.civil.size, "civil.size");
    non_negative(c.civil.size_free, "civil.size_free");
    non_negative(c.civil.crowd, "civil.crowd");
    share(c.civil.grow_none, "civil.grow_none");
    require(c.civil.grow_full > c.civil.grow_none && c.civil.grow_full <= 1, "civil.grow_full must be above civil.grow_none and at most 1");
    non_negative(c.civil.defence, "civil.defence");
    non_negative(c.civil.defence_levels, "civil.defence_levels");
    non_negative(c.civil.fleet, "civil.fleet");
    non_negative(c.civil.culture, "civil.culture");
    non_negative(c.civil.levy, "civil.levy");
    non_negative(c.project.train, "project.train");
    require(c.project.train_max > c.prod.eff_floor && c.project.train_max <= 1, "project.train_max must be above prod.eff_floor, at most 1");
    non_negative(c.project.abundant_price, "project.abundant_price");
    non_negative(c.project.abundant_days, "project.abundant_days");
    share(c.project.train_labour, "project.train_labour");
    non_negative(c.project.pirate_rate, "project.pirate_rate");
    require(c.project.start >= 0 && c.project.start_vassal >= 0 && c.project.start_lord_max >= 0 && c.project.start_capital >= 0, "project.start levels must be at least 0");
    share(c.defence.regen, "defence.regen");
    non_negative(c.defence.station_health, "defence.station_health");
    non_negative(c.defence.station_fire, "defence.station_fire");
    non_negative(c.defence.planet_health, "defence.planet_health");
    non_negative(c.defence.planet_fire, "defence.planet_fire");
    non_negative(c.defence.pace, "defence.pace");
    share(c.defence.cover_whole, "defence.cover_whole");
    share(c.defence.cover_bare, "defence.cover_bare");
    share(c.defence.cover_fire, "defence.cover_fire");
    non_negative(c.defence.cover_room, "defence.cover_room");
    non_negative(c.value.blockade_months, "value.blockade_months");
    non_negative(c.value.retake_months, "value.retake_months");
    non_negative(c.blockade.defence_share, "blockade.defence_share");
    non_negative(static_cast<double>(c.blockade.hold_days), "blockade.hold_days");
    non_negative(c.capture.happiness_drop, "capture.happiness_drop");
    share(c.capture.order, "capture.order");
    non_negative(c.capture.stay_min, "capture.stay_min");
    require(c.capture.stay_max == 0 || c.capture.stay_max >= c.capture.stay_min, "capture.stay_max must be 0 or at least stay_min");
    share(c.capture.stay_noise, "capture.stay_noise");
    share(c.capture.stock_loss, "capture.stock_loss");
    share(c.capture.pop_loss, "capture.pop_loss");
    share(c.capture.defence_kept, "capture.defence_kept");
    share(c.capture.levels_kept, "capture.levels_kept");
    share(c.space.engage_p, "space.engage_p");
    share(c.space.evade, "space.evade");
    non_negative(c.space.engage_cooldown_hours, "space.engage_cooldown_hours");
    positive(c.risk.window, "risk.window");
    non_negative(c.risk.presence, "risk.presence");
    non_negative(c.risk.clear, "risk.clear");
    non_negative(c.risk.ambush, "risk.ambush");
    require(c.risk.slip > 0 && c.risk.slip <= 1, "risk.slip must be above 0, at most 1");
    non_negative(c.knowledge.memory_days, "knowledge.memory_days");
    share(c.raid.share, "raid.share");
    positive(static_cast<double>(c.raid.days), "raid.days");
    non_negative(c.raid.standoff, "raid.standoff");
    require(c.raid.seat >= -1, "raid.seat must be -1 or a seat index");
    share(c.raid.seat_share, "raid.seat_share");
    non_negative(c.escort.rate, "escort.rate");
    non_negative(c.escort.retainer_months, "escort.retainer_months");
    non_negative(c.security.risk_post, "security.risk_post");
    positive(static_cast<double>(c.security.days), "security.days");
    non_negative(c.security.alarm_hours, "security.alarm_hours");
    positive(static_cast<double>(c.security.alarm_days), "security.alarm_days");
    non_negative(c.security.pay, "security.pay");
    non_negative(c.security.alarm_pay, "security.alarm_pay");
    non_negative(c.security.alarm_send_days, "security.alarm_send_days");
    non_negative(c.pirate.cost_mult, "pirate.cost_mult");
    non_negative(c.pirate.salary, "pirate.salary");
    share(c.pirate.turn_min_risk, "pirate.turn_min_risk");
    share(c.pirate.turn_p, "pirate.turn_p");
    share(c.pirate.fall, "pirate.fall");
    share(c.pirate.fall_p, "pirate.fall_p");
    require(c.pirate.fall_min >= 0, "pirate.fall_min can't be negative");
    require(c.pirate.outfit >= 0, "pirate.outfit can't be negative");
    require(c.pirate.attack_odds >= 0, "pirate.attack_odds can't be negative");
    non_negative(c.pirate.stand, "pirate.stand");
    require(c.pirate.refit_days >= 0, "pirate.refit_days can't be negative");
    non_negative(c.pirate.range_days, "pirate.range_days");
    require(c.pirate.commanders >= 0, "pirate.commanders can't be negative");
    non_negative(c.pirate.contraband_price, "pirate.contraband_price");
    non_negative(c.pirate.demand_cap, "pirate.demand_cap");
    positive(c.pirate.stash_days, "pirate.stash_days");
    non_negative(c.pirate.dump, "pirate.dump");
    non_negative(c.pirate.home, "pirate.home");
    non_negative(c.pirate.patrol, "pirate.patrol");
    non_negative(c.pirate.raid, "pirate.raid");
    non_negative(c.pirate.patrol_range, "pirate.patrol_range");
    share(c.pirate.fleet_spend, "pirate.fleet_spend");
    share(c.pirate.refit_cost, "pirate.refit_cost");
    share(c.pirel.fade, "pirel.fade");
    non_negative(c.authority.risk_post, "authority.risk_post");
    positive(static_cast<double>(c.authority.clear_days), "authority.clear_days");
    non_negative(c.authority.pay, "authority.pay");
    require(c.authority.contracts >= 0, "authority.contracts can't be negative");
    require(c.gen.pirate_planets >= 0, "gen.pirate_planets can't be negative");
    non_negative(c.fealty.alone_share, "fealty.alone_share");
    non_negative(c.fealty.w_protect, "fealty.w_protect");
    require(c.fealty.petition_planets >= 0, "fealty.petition_planets can't be negative");
    share(c.fealty.petition_p, "fealty.petition_p");
    require(c.gen.enclaves >= 0 && c.gen.enclaves <= 20, "gen.enclaves must be 0 to 20");
    require(c.gen.enclave_min >= 1 && c.gen.enclave_min <= c.gen.enclave_max && c.gen.enclave_max <= 6,
            "gen.enclave_min and gen.enclave_max must be 1 to 6, in order");
    require(c.gen.lode_min >= 1 && c.gen.lode_min <= c.gen.lode_max && c.gen.lode_max <= 4,
            "gen.lode_min and gen.lode_max must be 1 to 4, in order");
    non_negative(c.gen.lane_edge, "gen.lane_edge");
    share(c.pirate.tribute_sure, "pirate.tribute_sure");
    positive(c.merchant.meet_rate, "merchant.meet_rate");
    share(c.gen.gate_lanes, "gen.gate_lanes");
    share(c.gen.far_lanes, "gen.far_lanes");
    non_negative(c.gen.lode_clear, "gen.lode_clear");
    require(c.gen.remotes >= 0 && c.gen.remotes <= 20, "gen.remotes must be 0 to 20");
    positive(c.gen.remote_pop, "gen.remote_pop");
    require(c.gen.remote_rich >= 0 && c.gen.remote_rich <= 20, "gen.remote_rich must be 0 to 20");
    share(c.gen.mixed_share, "gen.mixed_share");
    share(c.gen.established, "gen.established");
    for (const double x : c.gen.established_class) non_negative(x, "gen.established_class");
    require(std::accumulate(c.gen.established_class.begin(), c.gen.established_class.end(), 0.0) > 0, "gen.established_class can't all be 0");
    non_negative(c.pirate.legal_bonus, "pirate.legal_bonus");
    share(c.pirate.tribute_cargo, "pirate.tribute_cargo");
    share(c.pirate.tribute_ships, "pirate.tribute_ships");
    non_negative(c.pirate.tribute_days, "pirate.tribute_days");
    share(c.sus.detect, "sus.detect");
    non_negative(c.sus.war, "sus.war");
    non_negative(c.sus.police_per_unit, "sus.police_per_unit");
    share(c.sus.ship, "sus.ship");
    non_negative(c.sus.pirate, "sus.pirate");
    non_negative(c.sus.police_effect, "sus.police_effect");
    non_negative(c.sus.no_trade, "sus.no_trade");
    non_negative(c.sus.muster, "sus.muster");
    share(c.sus.lattice, "sus.lattice");
    non_negative(c.stealth.gain, "stealth.gain");
    positive(c.stealth.max, "stealth.max");
    non_negative(c.stealth.hull, "stealth.hull");
    non_negative(c.spy.range_days, "spy.range_days");
    non_negative(c.spy.pay, "spy.pay");
    non_negative(c.spy.copy_mult, "spy.copy_mult");
    non_negative(c.spy.share, "spy.share");

    require(c.gen.width >= 2 && c.gen.width <= 200, "gen.width must be 2 to 200");
    require(c.gen.height >= 2 && c.gen.height <= 200, "gen.height must be 2 to 200");
    require(c.gen.planets >= 2 && c.gen.planets <= 10'000, "gen.planets must be 2 to 10,000");
    require(c.gen.regions >= 1 && c.gen.regions <= c.gen.width * c.gen.height, "gen.regions must be 1 to the number of sectors");
    require(c.gen.seats >= 1, "gen.seats must be at least 1");
    require(c.gen.cultures >= 0 && c.gen.cultures <= 12, "gen.cultures must be 0 to 12");
    require(c.gen.cultures == 0 || c.gen.regions == c.gen.cultures + 1, "gen.regions must be gen.cultures + 1, the last being the common region");
    require(c.gen.cultures == 0 || (c.gen.width >= 5 && c.gen.height >= 5), "the culture layout needs a map of 5 by 5 sectors or more");
    require(c.gen.core_radius > 0, "gen.core_radius must be more than 0");
    non_negative(c.gen.gap_width, "gen.gap_width");
    require(c.gen.gap_wander >= 0 && c.gen.gap_wander <= 30, "gen.gap_wander must be 0 to 30");
    non_negative(c.gen.border_band, "gen.border_band");
    non_negative(c.gen.border_band_edge, "gen.border_band_edge");
    require(c.gen.core_planets >= 1, "gen.core_planets must be at least 1");
    require(c.gen.gap_planets >= 1 && c.gen.gap_planets <= 4, "gen.gap_planets must be 1 to 4");
    require(c.gen.lode_pirates >= 0 && c.gen.lode_pirates <= 4, "gen.lode_pirates must be 0 to 4");
    share(c.gen.fringe_share, "gen.fringe_share");
    non_negative(c.gen.fringe_random, "gen.fringe_random");
    non_negative(c.gen.fringe_small, "gen.fringe_small");
    double sizes = 0;
    for (double s : c.gen.system_sizes) non_negative(s, "gen.system_sizes"), sizes += s;
    positive(sizes, "gen.system_sizes, together,");
    non_negative(c.gen.lattice_loops, "gen.lattice_loops");
    require(c.gen.lattice_ring >= 3, "gen.lattice_ring must be at least 3");
    non_negative(c.gen.lattice_detour, "gen.lattice_detour");
    require(c.gen.lattice_angle >= 0 && c.gen.lattice_angle <= 90, "gen.lattice_angle must be 0 to 90");
    non_negative(c.gen.gate_distance, "gen.gate_distance");
    non_negative(c.gen.gate_spread, "gen.gate_spread");
    require(c.gen.min_producers >= 0, "gen.min_producers can't be negative");
    require(c.gen.min_chain_producers >= 0, "gen.min_chain_producers can't be negative");
    non_negative(c.gen.start_treasury, "gen.start_treasury");
    require(c.gen.warmup_days >= 0, "gen.warmup_days can't be negative");
    share(c.gen.moon_share, "gen.moon_share");
    require(c.gen.max_bodies >= 4, "gen.max_bodies must be at least 4");  // a system can have four planets
    require(c.gen.split_planets >= 2, "gen.split_planets must be at least 2");
    positive(c.gen.pop_median, "gen.pop_median");
    non_negative(c.gen.pop_spread, "gen.pop_spread");
    non_negative(c.gen.region_pop_spread, "gen.region_pop_spread");
    positive(c.gen.moon_pop, "gen.moon_pop");
    require(std::isfinite(c.gen.start_happiness), "gen.start_happiness must be a number");
    require(c.gen.weight_spread >= 0 && c.gen.weight_spread < 1, "gen.weight_spread must be 0 to 1");
    positive(c.gen.favour_mult, "gen.favour_mult");
    require(c.gen.home_regions >= 1, "gen.home_regions must be at least 1");
    positive(c.gen.away, "gen.away");
    non_negative(c.gen.role_extract, "gen.role_extract");
    non_negative(c.gen.role_refine, "gen.role_refine");
    non_negative(c.gen.role_make, "gen.role_make");
    require(c.gen.role_extract > 0, "gen.role_extract must be above 0: the fringe is extractors");
    require(c.gen.role_refine + c.gen.role_make > 0, "gen.role_refine and gen.role_make can't both be 0");
    positive(c.gen.fringe_ls_mult, "gen.fringe_ls_mult");
}

std::string to_toml(const Config& config) {
    toml::table table;
    for_each_field(config, [&](std::string_view key, const auto& field) { insert_path(table, key, field); });
    std::ostringstream out;
    out << table << "\n";
    return out.str();
}

}  // namespace lattice
