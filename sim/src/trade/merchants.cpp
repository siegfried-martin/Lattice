#include "trade/merchants.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <limits>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/missions.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "economy/economy.hpp"
#include "info/facts.hpp"
#include "lattice/market.hpp"
#include "pirates/pirates.hpp"
#include "pirates/smuggling.hpp"
#include "pirates/suspicion.hpp"
#include "politics/fealty.hpp"
#include "trade/escorts.hpp"
#include "war/combat.hpp"
#include "war/diplomacy.hpp"
#include "war/risk.hpp"

namespace lattice::merchant {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// One good's market as a merchant pictures it: the price curve of SYS-3 with a stock that
// moves as the merchant trades.
struct Curve {
    double base = 0, k = 1, reserve = 0, stock = 0, half_spread = 0, tax = 0, pmin = 0, pmax = 0;
    double floor = 0;  // stock the planet won't sell below (ECO-2)
    bool buys = true;  // false: a good it neither uses nor makes (SYS-3)
    double least = 0;  // the price a maker won't go below (PRD-10)
    double fetch = 1;  // the share of the price a seller counts on: less for an old one (SYS-7)
    // A luxury (PRD-10): base is what one is worth at a normal stock, reserve that stock, and
    // others what it holds of the rest, which weigh on its price too.
    const Config* lux = nullptr;
    double others = 0;

    double price() const {
        if (reserve <= 0) return base * pmin;
        if (lux) return std::max(least, base * market::lux_worth(*lux, stock, stock + others, reserve));
        return std::max(least, base * std::clamp(market::power(reserve / std::max(stock, reserve * 1e-9), k), pmin, pmax));
    }
    double buy_at(double price) const { return price * (1 + half_spread) * (1 + tax); }
    double sell_at(double price) const { return buys ? fetch * price * (1 - half_spread) * (1 - tax) : 0; }
    double unit_buy() const { return buy_at(price()); }
    double unit_sell() const { return sell_at(price()); }
};

// A luxury's curve through a price at a stock (PRD-10).
Curve lux_curve(const Config& c, const Planet& p, Good g, double price, double stock, double others) {
    const double normal = market::reserve(c, p, g);
    Curve k{.k = 1, .reserve = normal, .stock = stock, .half_spread = c.price.spread / 2, .tax = market::tax(c, p, g), .pmin = c.price.min, .pmax = c.price.max, .buys = normal > 0};
    k.lux = &c;
    k.others = others;
    k.base = normal > 0 ? price / market::lux_worth(c, stock, stock + others, normal) : 0;
    return k;
}

Curve curve(const Config& c, const Planet& p, Good g) {
    if (kind_of(g) == GoodKind::Luxury) {
        Curve k = lux_curve(c, p, g, market::price(c, p, g), p.stock[g], market::luxuries_held(c, p) - market::kept(c, p, g));
        k.least = p.export_worth[g];
        return k;
    }
    const auto& gp = c.goods[g];
    const double reserve = market::reserve(c, p, g);
    return {gp.base_price * market::level(c, p), gp.k, reserve, p.stock[g], c.price.spread / 2, p.tax_rate, c.price.min, c.price.max, market::floor_stock(c, p, g), reserve > 0, p.export_worth[g]};
}

// From a fact: the reserve is read back off the price curve (stock x (price/base)^(1/k)),
// as it was seen;
// a market seen empty gives no reading, so take the reserve a planet of its size holds
// (economy round: it was four of the merchant's own loads, so a bigger hold pictured a
// deeper market).
Curve believed(const Config& c, const Planet& p, const PriceFact& f, Good g, double fetch) {
    const double stock = f.stock[at(g)];
    if (kind_of(g) == GoodKind::Luxury) {
        double others = -stock;
        for (Good l : kLuxuries) others += f.stock[l];
        Curve k = lux_curve(c, p, g, f.price[at(g)], stock, std::max(0.0, others));
        k.buys = k.buys && ((f.refuses >> g) & 1u) == 0;
        k.fetch = fetch;
        return k;
    }
    const auto& gp = c.goods[g];
    const double base = gp.base_price * f.level;
    double reserve = stock * market::power(f.price[at(g)] / base, 1 / gp.k);
    if (reserve < 1e-6) reserve = market::reserve(c, p, g);
    const double floor = kind_of(g) == GoodKind::LifeSupport ? c.price.sell_floor * reserve : 0;
    return {base, gp.k, reserve, stock, c.price.spread / 2, p.tax_rate, c.price.min, c.price.max, floor, ((f.refuses >> g) & 1u) == 0, 0, fetch};
}

struct LegChoice {
    Good good = kGoodCount;
    double profit = 0;
};

constexpr int kSteps = 8;

// Buying at `from` and selling at `to`, in kSteps slices, while each slice still pays:
// "the amount before slippage eats the margin" (SYS-7).
struct Amount {
    double qty = 0, sale = 0;
};

// One slice of a load from `from` to `to`, taken only if its last unit still pays, and
// valued at the mean of its first and last units' prices: a big hold's slices are coarse,
// and checking the first unit alone carried it far past where the margin was gone
// (economy round).
bool take_slice(Curve& from, Curve& to, double step, double risk_rate, double budget, double& profit, double& spent, double* sale) {
    const double buy = from.unit_buy(), sell = to.unit_sell();
    if (sell <= buy * (1 + risk_rate) || step > from.stock - from.floor || spent + step * buy > budget) return false;
    from.stock -= step;
    to.stock += step;
    const double last_buy = from.unit_buy(), last_sell = to.unit_sell();
    const double mean_buy = (buy + last_buy) / 2, mean_sell = (sell + last_sell) / 2;
    if (last_sell <= last_buy * (1 + risk_rate) || spent + step * mean_buy > budget) {
        from.stock += step;
        to.stock -= step;
        return false;
    }
    profit += step * (mean_sell - mean_buy * (1 + risk_rate));
    spent += step * mean_buy;
    if (sale) *sale += step * mean_sell;
    return true;
}

double leg_profit(Curve from, Curve to, double capacity, double budget, double risk_rate, Amount* amount = nullptr) {
    const double first = from.unit_buy();
    if (first <= 0 || budget <= 0) return 0;
    const double q_max = std::min(capacity, budget / first);
    if (q_max <= 0) return 0;
    const double step = q_max / kSteps;
    double profit = 0, spent = 0;
    for (int i = 0; i < kSteps; ++i) {
        // risk_cost = cargo value x believed route risk x merchant.loss_rate (SYS-7).
        if (!take_slice(from, to, step, risk_rate, budget, profit, spent, amount ? &amount->sale : nullptr)) break;
        if (amount) amount->qty += step;
    }
    return profit;
}

// The same, with what `to` won't take at a better price sold on at `to2` (merchant.drop_days):
// each slice goes to whichever pays more. second is how much goes on.
double drop_profit(Curve from, Curve to, Curve to2, double capacity, double budget, double risk_rate, double& second) {
    const double first = from.unit_buy();
    if (first <= 0 || budget <= 0) return 0;
    const double q_max = std::min(capacity, budget / first);
    if (q_max <= 0) return 0;
    const double step = q_max / kSteps;
    double profit = 0, spent = 0;
    for (int i = 0; i < kSteps; ++i) {
        const bool on = to2.unit_sell() > to.unit_sell();
        if (!take_slice(from, on ? to2 : to, step, risk_rate, budget, profit, spent, nullptr)) break;
        if (on) second += step;
    }
    return profit;
}

struct Ctx {
    const World& w;
    const Character& c;
    double capacity, budget, run_cost;
    bool authority = false;  // the board's: it marks its prices down by what it has learnt instead (SYS-23)
    Pictures::Impl* shared = nullptr;  // pictures already made for this decision
    std::vector<Plan>* options = nullptr;  // choose_trip's: the best trip to each first stop
    bool guesses = false;  // choose_trip's: it weighs markets it has no news of (INF-5, guess round)
};

// The share of a believed sale price it counts on: others will have sold there since (SYS-7).
double faded(const Ctx& x, const PriceFact& f) {
    const double rate = x.authority ? 0 : x.w.config.merchant.price_fade;
    return rate > 0 ? std::exp(-rate * static_cast<double>(x.w.now - f.time) / kDay) : 1;
}

// A market it has no news of, as every merchant supposes it (INF-5, guess round): the
// guessed price on the curve for the planet's size, so the market deepens with its
// reserve; counted on at merchant.guess_fetch. A good it isn't supposed to buy, it
// doesn't.
bool guessing(const Ctx& x, Id planet) {
    const Planet& p = x.w.planets[at(planet)];
    return x.w.config.merchant.guess_fetch > 0 && !x.authority && !p.pirate && !x.c.pirate;
}

Curve guessed(const Config& c, const Planet& p, Good g) {
    const auto& gp = c.goods[g];
    const double price = p.guess[at(g)];
    const double reserve = market::reserve(c, p, g);
    if (kind_of(g) == GoodKind::Luxury) {
        Curve k = lux_curve(c, p, g, price, reserve, reserve * static_cast<double>(kLuxuries.size() - 1));
        k.buys = price > 0 && reserve > 0;
        k.fetch = c.merchant.guess_fetch;
        return k;
    }
    const bool buys = price > 0 && reserve > 0;
    const double stock = buys ? reserve * market::power(gp.base_price / price, 1 / gp.k) : 0;
    return {gp.base_price, gp.k, buys ? reserve : 0, stock, c.price.spread / 2, p.tax_rate, c.price.min, c.price.max, 0, buys, 0,
            c.merchant.guess_fetch};
}

Curve curve_at(const Ctx& x, Id planet, Good g, bool actual) {
    const Planet& p = x.w.planets[at(planet)];
    if (actual) return curve(x.w.config, p, g);
    const PriceFact* f = info::find(x.c.facts, planet);
    if (!f && guessing(x, planet)) return guessed(x.w.config, p, g);
    return f ? believed(x.w.config, p, *f, g, faded(x, *f)) : curve(x.w.config, p, g);
}

// What it counts on pirates costing it on the way (SYS-7): a share of its cargo, and credits for its ships. They catch a slow
// ship surer than a fast one, and are the less likely to take money for it (PIR-25). The cautious weigh it more.
struct Peril {
    double cargo = 0, ships = 0;
};

Peril peril(const Ctx& x, Id a, Id b) {
    const World& w = x.w;
    const auto& m = w.config.merchant;
    if (x.authority) return {.cargo = risk::believed_route_risk(w, x.c.facts, a, b) * m.loss_rate};
    const double risk = risk::believed_trip_risk(w, x.c, a, b);
    if (risk <= 0) return {};
    const ships::Fleet f = ships::fleet(w, x.c);
    const Id guard = x.c.escort;
    const double power = f.combat + (guard != kNone ? ships::fleet(w, w.characters[at(guard)]).combat : 0), threat = m.threat_ref * risk;
    const double caught = (1 - combat::slip_chance(w.config, f.speed)) * threat / (power + threat);
    const double days = move::trip_days(w, x.c, a, b), open = pirates::uncovered_days(w, x.c, days);
    if (open <= 0) return {};
    const double met = risk * m.meet_rate * open / days, asks = w.config.pirate.tribute_days > 0 ? 1 - w.config.pirate.tribute_sure * caught : 0;
    const double lost = 1 - std::exp(-met * (1 - asks) * caught);
    // Paid once, they leave it be for a week.
    const double paid = std::min(met * asks, pirates::weeks_of_tribute(w, x.c, days));
    double worth = 0;
    for (Id v : x.c.ships) worth += w.map.variants[at(v)].price;
    const double care = 1.5 - x.c.risk;
    return {.cargo = std::min(1.0, care * (lost + paid * w.config.pirate.tribute_cargo)),
            .ships = care * worth * (lost * (1 - w.config.ship.insurance_payout) + paid * w.config.pirate.tribute_ships)};
}

double risk_rate(const Ctx& x, Id a, Id b) { return peril(x, a, b).cargo; }

LegChoice best_leg(const Ctx& x, Id a, bool a_actual, Id b) {
    LegChoice best;
    if (!info::find(x.c.facts, b)) return best;
    const double rr = risk_rate(x, a, b);
    for (int gi = 0; gi < kLawfulGoodCount; ++gi) {
        const auto g = static_cast<Good>(gi);
        const double p = leg_profit(curve_at(x, a, g, a_actual), curve_at(x, b, g, false), x.capacity, x.budget, rr);
        if (p > best.profit) best = {g, p};
    }
    return best;
}

// What the cargo aboard would fetch at b, by belief. Lawful markets don't trade
// contraband (PIR-14), and facts hold prices for lawful goods only.
double cargo_value(const Ctx& x, Id b) {
    if (x.c.cargo_qty <= 0 || static_cast<int>(x.c.cargo_good) >= kLawfulGoodCount || !info::find(x.c.facts, b)) return 0;
    Curve to = curve_at(x, b, x.c.cargo_good, false);
    const double step = x.c.cargo_qty / kSteps;
    double value = 0;
    for (int i = 0; i < kSteps; ++i) {
        value += step * to.unit_sell();
        to.stock += step;
    }
    return value - x.c.cargo_cost * risk_rate(x, x.c.planet, b);
}

// Values a sequence of stops; legs[i] is what to buy at stops[i].
void finish(const Ctx& x, Plan& plan, double profit) {
    double days = 0, fuel = 0, danger = 0;
    for (std::size_t i = 1; i < plan.stops.size(); ++i) {
        danger += peril(x, plan.stops[i - 1].planet, plan.stops[i].planet).ships;
        days += move::trip_days(x.w, x.c, plan.stops[i - 1].planet, plan.stops[i].planet);
        fuel += move::fuel_cost(x.w, x.c, plan.stops[i - 1].planet, plan.stops[i].planet);
    }
    days += x.w.config.merchant.dock_hours / 24 * static_cast<double>(plan.stops.size() - 1);
    plan.days = std::max(days, 1.0 / 24);
    plan.value = profit - fuel - danger - x.run_cost * plan.days;
    plan.score = plan.value / plan.days;
}

// The candidate set: the planets it has facts for, nearest first by the reference travel
// times (TIM-4); merchant.candidates caps how many, 0 for every one it knows.
std::vector<Id> candidates(const World& w, const Character& c, Id from) {
    std::vector<std::pair<double, Id>> known;
    for (const PriceFact& f : c.facts.prices) {
        // Pirate markets are for pirates and smugglers (PIR-5, MS-6 part 2).
        if (f.planet != from && w.planets[static_cast<std::size_t>(f.planet)].pirate == c.pirate) {
            known.emplace_back(move::ref_days(w, c, from, f.planet), f.planet);
        }
    }
    std::sort(known.begin(), known.end());
    const auto cap = static_cast<std::size_t>(w.config.merchant.candidates);
    if (cap > 0 && known.size() > cap) known.resize(cap);
    std::vector<Id> out;
    for (const auto& [days, planet] : known) out.push_back(planet);
    return out;
}

// Every good's market at one planet as the merchant pictures it, with its price to buy
// and to sell there at today's stock, so a leg can be bounded before it's worked out.
struct Market {
    Id planet = kNone;
    std::array<Curve, kLawfulGoodCount> goods;
    std::array<double, kLawfulGoodCount> most{};  // the most it could buy here
    std::array<double, kLawfulGoodCount> buy{}, sell{};
};

// The most it could buy of good g there.
double most_of(const Ctx& x, const Market& m, std::size_t g) {
    const Curve& c = m.goods[g];
    return m.buy[g] > 0 ? std::max(0.0, std::min({x.capacity, x.budget / m.buy[g], c.stock - c.floor})) : 0;
}

// From a fact, or the market as it is without one.
Market picture(const Ctx& x, Id planet, const PriceFact* f) {
    Market m;
    m.planet = planet;
    const Planet& p = x.w.planets[at(planet)];
    const double fetch = f ? faded(x, *f) : 1;
    for (std::size_t g = 0; g < m.goods.size(); ++g) {
        const auto good = static_cast<Good>(g);
        const Curve& c = m.goods[g] = f ? believed(x.w.config, p, *f, good, fetch) : curve(x.w.config, p, good);
        const double price = c.price();
        m.buy[g] = c.buy_at(price);
        m.sell[g] = c.sell_at(price);
        m.most[g] = most_of(x, m, g);
    }
    return m;
}

}  // namespace

// By planet: the market as pictured from the facts, and as it is.
struct Pictures::Impl {
    std::vector<std::uint8_t> have;  // bit 0: believed, bit 1: actual
    std::vector<Market> believed, actual;
};
Pictures::Pictures() : impl(std::make_unique<Impl>()) {}
Pictures::~Pictures() = default;

namespace {

// The character's own facts, or the market as it is. Shared pictures are made once; only
// how much of each it could buy depends on the fleet and the money.
Market picture(const Ctx& x, Id planet, bool actual) {
    if (!x.shared || x.authority) return picture(x, planet, actual ? nullptr : info::find(x.c.facts, planet));
    Pictures::Impl& s = *x.shared;
    if (s.have.empty()) {
        s.have.assign(x.w.planets.size(), 0);
        s.believed.resize(x.w.planets.size());
        s.actual.resize(x.w.planets.size());
    }
    const std::uint8_t bit = actual ? 2 : 1;
    Market& made = (actual ? s.actual : s.believed)[at(planet)];
    if (!(s.have[at(planet)] & bit)) {
        made = picture(x, planet, actual ? nullptr : info::find(x.c.facts, planet));
        s.have[at(planet)] |= bit;
    }
    Market m = made;
    for (std::size_t g = 0; g < m.goods.size(); ++g) m.most[g] = most_of(x, m, g);
    return m;
}

// The most a leg could make: each good's whole load at the first unit's margin, with no
// slippage and no risk. leg_profit never beats it.
double leg_bound(const Market& a, const Market& b) {
    double best = 0;
    for (std::size_t g = 0; g < a.goods.size(); ++g) best = std::max(best, a.most[g] * (b.sell[g] - a.buy[g]));
    return best;
}

LegChoice best_leg(const Ctx& x, const Market& a, const Market& b) {
    LegChoice best;
    const double rr = risk_rate(x, a.planet, b.planet);
    for (std::size_t g = 0; g < a.goods.size(); ++g) {
        if (a.most[g] * (b.sell[g] - a.buy[g]) <= best.profit) continue;
        const double p = leg_profit(a.goods[g], b.goods[g], x.capacity, x.budget, rr);
        if (p > best.profit) best = {static_cast<Good>(g), p};
    }
    return best;
}

// What an independent knows: every candidate market, nearest first, then the one it's at
// if it has seen it. Pictured once a decision, for its trades, the deliveries and the
// Authority's loads alike.
struct Known {
    std::vector<Market> markets;
    std::vector<double> onward;  // the most it could make carrying on from each, without slippage
    std::vector<std::int32_t> index;  // by planet: which of them it is, or -1
};

const Known& known_markets(const Ctx& x, Known& cache) {
    if (!cache.index.empty()) return cache;
    const std::vector<Id> near = candidates(x.w, x.c, x.c.planet);
    std::vector<Market>& m = cache.markets;
    m.reserve(near.size() + 1);
    for (Id b : near) m.push_back(picture(x, b, false));
    if (info::find(x.c.facts, x.c.planet)) m.push_back(picture(x, x.c.planet, false));
    std::array<double, kLawfulGoodCount> top{};  // the best any of them pays for each good
    for (const Market& k : m) {
        for (std::size_t g = 0; g < top.size(); ++g) top[g] = std::max(top[g], k.sell[g]);
    }
    cache.index.assign(x.w.planets.size(), -1);
    for (std::size_t i = 0; i < m.size(); ++i) {
        double onward = 0;
        for (std::size_t g = 0; g < top.size(); ++g) onward = std::max(onward, m[i].most[g] * (top[g] - m[i].buy[g]));
        cache.onward.push_back(onward);
        cache.index[at(m[i].planet)] = static_cast<std::int32_t>(i);
    }
    return cache;
}

void consider(const Ctx& x, Plan& best, const Plan& p) {
    if (p.score > best.score) best = p;
    if (!x.options || p.stops.size() < 2) return;
    for (Plan& o : *x.options) {
        if (o.stops[1].planet != p.stops[1].planet) continue;
        if (p.score > o.score) o = p;
        return;
    }
    x.options->push_back(p);
}

// A trip from a to markets[i] whose load is more than markets[i] will take at a price
// that pays: the rest is sold on at the market within merchant.drop_days of it paying most
// for the good (SYS-7, economy round). `allowed` says which markets it may sell at.
template <class Allowed>
void drop_trip(const Ctx& x, const Market& a, const std::vector<Market>& markets, std::size_t i, const LegChoice& leg, Allowed allowed, Plan& best) {
    const double days = x.w.config.merchant.drop_days;
    if (days <= 0 || leg.good == kGoodCount) return;
    const auto g = static_cast<std::size_t>(leg.good);
    const Market& b = markets[i];
    const double rr = risk_rate(x, a.planet, b.planet);
    Amount alone;
    leg_profit(a.goods[g], b.goods[g], x.capacity, x.budget, rr, &alone);
    if (alone.qty >= 0.99 * a.most[g]) return;  // b takes the whole load
    std::size_t on = markets.size();
    for (std::size_t k = 0; k < markets.size(); ++k) {
        const Market& m = markets[k];
        if (k == i || m.planet == a.planet || m.sell[g] <= a.buy[g] || !allowed(m.planet)) continue;
        if (move::trip_days(x.w, x.c, b.planet, m.planet) > days) continue;
        if (on == markets.size() || m.sell[g] > markets[on].sell[g]) on = k;
    }
    if (on == markets.size()) return;
    double second = 0;
    const double profit = drop_profit(a.goods[g], b.goods[g], markets[on].goods[g], x.capacity, x.budget, rr, second);
    if (second <= 0) return;
    Plan p{.stops = {{a.planet, leg.good}, {b.planet, kGoodCount}, {markets[on].planet, kGoodCount}}};
    finish(x, p, profit);
    consider(x, best, p);
}

// An independent's trip to b, the i-th market it knows, with what it would carry on from
// there (TRD-4): profit is the first leg's, trip its plan. It sets off for b only, and
// decides again there. A pair that couldn't beat the best so far, even without slippage,
// is passed over.
void carry_on(const Ctx& x, const Known& known, std::size_t i, double profit, const Plan& trip, Plan& best) {
    const Market& b = known.markets[i];
    const double dock = x.w.config.merchant.dock_hours / 24;
    const double first = move::trip_days(x.w, x.c, trip.stops[0].planet, b.planet) + dock;
    const double hope = profit + known.onward[i] - x.run_cost * (first + dock);
    if (hope <= 0 || hope / (first + dock) <= best.score) return;
    for (const Market& next : known.markets) {
        if (next.planet == b.planet) continue;
        // By the trip's length first: it's cheaper than the goods.
        const double all = first + dock + move::trip_days(x.w, x.c, b.planet, next.planet);
        if (hope / all <= best.score) continue;
        const double most = profit + leg_bound(b, next) - x.run_cost * (first + dock);
        if (most <= 0 || most / all <= best.score) continue;
        const LegChoice on = best_leg(x, b, next);
        if (on.profit <= 0) continue;
        Plan p = trip;
        p.stops.back().buy = on.good;
        p.stops.push_back({next.planet, kGoodCount});
        finish(x, p, profit + on.profit);
        p.stops.pop_back();
        p.stops.back().buy = kGoodCount;
        consider(x, best, p);
    }
}

// The Authority's loads from here (MSN-7), each as a trip. What its money and this hold
// could make by its computer's facts, allowing for the risk and for how far its sales have
// been falling short, is split: its cut, and the carrier's fee. The carrier puts up no
// money and stands to lose only the fee. The best good for each planet it knows.
// With `all`, every load worth carrying goes there instead: the board as the player reads it.
void board_trips(const Ctx& x, Id root, Known& cache, Plan& best, std::vector<board::Load>* all = nullptr) {
    const World& w = x.w;
    const Character& c = x.c;
    const auto& b = w.config.board;
    const Id here = c.planet;
    if (!b.enabled || root != kNone || c.pirate || c.cargo_qty > 0 || c.mission != kNone || x.capacity <= 0 || w.planets[at(here)].pirate) return;
    const double money = board::stake(w);
    if (money <= 0) return;
    const Facts& store = w.authority.stores[at(here)];
    const Ctx a{w, c, x.capacity, money, x.run_cost, true};
    const Market from = picture(a, here, nullptr);
    const double slip = board::slip(w);
    // With a big hold on the player's board it takes its chances on old prices, if it isn't far: the loss is its own (MSN-7).
    const bool chance = all && x.capacity >= board::kBulk;
    const double dock = w.config.merchant.dock_hours / 24;
    const Known& known = known_markets(x, cache);
    const double half = w.config.price.spread / 2;
    for (const PriceFact& f : store.prices) {
        const Id to = f.planet;
        if (to == here || w.planets[at(to)].pirate) continue;
        const double days = move::trip_days(w, c, here, to);
        if (days + dock > board::deadline_days(w, here, to, false)) continue;
        const bool fast = c.authority_opinion >= b.rush_opinion && days + dock <= board::deadline_days(w, here, to, true);
        // The load has to pay its way after the risk and the slippage it has learnt.
        const double stale = 1 + static_cast<double>(w.now - f.time) / kDay / b.stale_days;
        const double fetch = 1 - slip * (chance && days <= board::kBulkNear ? 1 : stale);
        if (fetch <= 0) continue;
        const double risk = risk::believed_route_risk(w, store, here, to) * w.config.merchant.loss_rate;
        // The most the load could pay, at the first unit's margin and the smaller cut, and
        // the most it could make carrying on: most planets are passed over here, before
        // the market is worked out.
        const std::int32_t k = known.index[at(to)];
        const double keep = 1 - (fast ? std::min(b.cut, b.rush_cut) : b.cut);
        const double net = fetch * (1 - half) * (1 - w.planets[at(to)].tax_rate);
        double most = 0;
        for (std::size_t g = 0; g < from.goods.size(); ++g) most = std::max(most, from.most[g] * (f.price[g] * net - from.buy[g] * (1 + risk)));
        if (most <= 0) continue;
        most = most * keep - x.run_cost * (days + dock);
        const double on = k >= 0 ? known.onward[at(k)] - x.run_cost * dock : 0;
        if (!all && most / (days + dock) <= best.score && (most + on) / (days + 2 * dock) <= best.score) continue;
        Market there = picture(a, to, &f);
        for (std::size_t g = 0; g < there.goods.size(); ++g) {
            there.goods[g].fetch = fetch;
            there.sell[g] *= fetch;
        }
        board::Load load{.to = to};
        for (std::size_t g = 0; g < from.goods.size(); ++g) {
            if ((f.depot >> g) & 1u) continue;  // it has some there still to sell
            const bool rush = fast && kind_of(static_cast<Good>(g)) == GoodKind::LifeSupport &&
                              there.goods[g].stock < b.rush_fill * there.goods[g].reserve;
            const double cut = rush ? b.rush_cut : b.cut;
            if (from.most[g] * (there.sell[g] - from.buy[g] * (1 + risk)) * (1 - cut) <= load.fee) continue;
            Amount n;
            const double spread = leg_profit(from.goods[g], there.goods[g], a.capacity, a.budget, risk, &n);
            if (spread * (1 - cut) <= load.fee) continue;
            load = {.to = to, .good = static_cast<Good>(g), .qty = n.qty, .sale = n.sale / fetch, .stale = stale, .fee = spread * (1 - cut),
                    .cut = spread * cut, .rush = rush};
        }
        if (load.fee <= 0) continue;
        if (all) {
            all->push_back(load);
            continue;
        }
        const double pay = load.fee * std::max(0.0, 1 - risk_rate(x, here, to));
        Plan p{.stops = {{here, load.good}, {to, kGoodCount}}, .haul = load};
        finish(x, p, pay);
        consider(x, best, p);
        if (k >= 0) carry_on(x, known, at(k), pay, p, best);
    }
}

// The deliveries posted where it stands (MSN-15), each as a trip: buy the good here up to
// the order's price (less the believed route risk), sell it to the issuer at that price.
void supply_trips(const Ctx& x, Id root, Known& cache, Plan& best) {
    const World& w = x.w;
    const Character& c = x.c;
    const Id here = c.planet;
    if (c.pirate || c.cargo_qty > 0 || x.capacity <= 0) return;
    if (root != kNone && !fealty::same_faction(w, here, root)) return;  // away, it heads home (TRD-3)
    for (Id mid : w.planets[at(here)].missions) {
        const Mission& m = w.missions[at(mid)];
        if (m.kind != MissionKind::Supply || m.state != MissionState::Open) continue;
        const Id to = m.target;
        if (root != kNone && info::believes_war(c.facts, root, fealty::root_of(w, to))) continue;
        if (move::trip_days(w, c, here, to) + w.config.merchant.dock_hours / 24 > missions::time_allowed(w, m)) continue;  // or there's no way
        const double rr = risk_rate(x, here, to);
        const market::Fill f =
            market::quote_buy(w.planets[at(here)], w.config, m.good, std::min(x.capacity, m.qty), x.budget, m.unit / (1 + rr));
        if (f.qty <= 0) continue;
        double profit = f.qty * m.unit - f.money * (1 + rr);
        Plan p{.stops = {{here, m.good}, {to, kGoodCount}}, .supply = mid, .supply_qty = f.qty};
        if (root != kNone && !fealty::same_faction(w, to, root)) {  // out and back (TRD-3)
            const LegChoice back = best_leg(x, to, false, here);
            p.stops.back().buy = back.good;
            p.stops.push_back({here, kGoodCount});
            profit += back.profit;
        }
        finish(x, p, profit);
        consider(x, best, p);
        if (root != kNone || !info::find(c.facts, to)) continue;
        // An independent counts what it would carry on from there, as it does for a trade
        // (TRD-4), and again sets off for the first stop only.
        const Market there = picture(x, to, false);
        const double first = move::trip_days(w, c, here, to) + 2 * w.config.merchant.dock_hours / 24;
        for (const Market& next : known_markets(x, cache).markets) {
            if (next.planet == to) continue;
            const double most = profit + leg_bound(there, next) - x.run_cost * first;
            if (most <= 0 || most / (first + move::trip_days(w, c, to, next.planet)) <= best.score) continue;
            const LegChoice on = best_leg(x, there, next);
            if (on.profit <= 0) continue;
            Plan q{.stops = {{here, m.good}, {to, on.good}, {next.planet, kGoodCount}}, .supply = mid, .supply_qty = f.qty};
            finish(x, q, profit + on.profit);
            q.stops.pop_back();
            q.stops.back().buy = kGoodCount;
            consider(x, best, q);
        }
    }
}

// Every market it has no news of, as supposed (INF-5, guess round): a single trip there
// with a load from here, never further. It decides again with the real prices in front of it.
void guessed_trips(const Ctx& x, const Market& from, Plan& best) {
    const World& w = x.w;
    if (!x.guesses || w.config.merchant.guess_fetch <= 0 || x.c.pirate) return;
    const double dock = w.config.merchant.dock_hours / 24;
    for (Id b = 0; b < static_cast<Id>(w.planets.size()); ++b) {
        if (b == from.planet || !guessing(x, b) || info::find(x.c.facts, b)) continue;
        const double days = move::trip_days(w, x.c, from.planet, b);
        if (days >= std::numeric_limits<double>::max()) continue;
        Market m;
        m.planet = b;
        const Planet& there = w.planets[at(b)];
        double bound = 0;
        for (std::size_t g = 0; g < m.goods.size(); ++g) {
            const Curve& c = m.goods[g] = guessed(w.config, there, static_cast<Good>(g));
            const double price = c.price();
            m.buy[g] = c.buy_at(price);
            m.sell[g] = c.sell_at(price);
            bound = std::max(bound, from.most[g] * (m.sell[g] - from.buy[g]));
        }
        // Passed over if even its whole load at the first unit's margin couldn't do as well.
        const double most = bound - x.run_cost * (days + dock);
        if (most <= 0 || (!x.options && most / (days + dock) <= best.score)) continue;
        const LegChoice l = best_leg(x, from, m);
        if (l.good == kGoodCount) continue;
        Plan p{.stops = {{from.planet, l.good}, {b, kGoodCount}}};
        finish(x, p, l.profit);
        consider(x, best, p);
    }
}

// Contraband, for a bold independent (PIR-21): from a lawful planet to a pirate one it knows of,
// with a lawful load if one pays there, and on to a lawful market; from a pirate planet, or with
// some aboard, straight to the market. It sets off for the whole trip, and buys at the pirate
// planet only what still pays at the real price. Pirates don't trouble their own (PIR-10), so
// what it stands to lose is the cargo, if it's caught.
void smuggling_trips(const Ctx& x, Id root, Plan& best) {
    const World& w = x.w;
    const Character& c = x.c;
    if (root != kNone || c.planet == kNone || x.capacity <= 0 || !smuggling::trades(w, c)) return;
    const bool aboard = c.cargo_qty > 0;
    if (aboard && c.cargo_good != kStims) return;
    // The best market from a pirate planet, or from here with a load: what it makes and where.
    const auto sell = [&](Id from, double price, double stock, double qty, std::vector<TripStop> stops, double before) {
        for (const PriceFact& f : c.facts.prices) {
            if (f.planet == from || f.street <= 0 || w.planets[at(f.planet)].pirate) continue;
            const double worth = f.street_price * (1 - suspicion::believed_catch(w, c, from, f.planet));
            if (worth <= price) continue;
            const double q = std::min({qty, stock, market::street_best(worth, f.street, price)});
            Plan p{.stops = stops};
            p.stops.push_back({f.planet, kGoodCount});
            finish(x, p, before + faded(x, f) * market::street_sale(worth, f.street, q) - q * price);
            consider(x, best, p);
        }
    };
    if (aboard) {
        sell(c.planet, 0, c.cargo_qty, c.cargo_qty, {{c.planet, kGoodCount}}, 0);
        return;
    }
    const auto from_haven = [&](Id haven, double price, double stock, std::vector<TripStop> stops, double before) {
        if (price > 0) sell(haven, price, stock, std::min(x.capacity, x.budget / price), std::move(stops), before);
    };
    if (w.planets[at(c.planet)].pirate) {
        const Planet& p = w.planets[at(c.planet)];
        from_haven(c.planet, market::ask(w.config, p, kStims) * (1 + p.tax_rate), p.stock[kStims], {{c.planet, kStims}}, 0);
        return;
    }
    for (Id h = 0; h < static_cast<Id>(w.planets.size()); ++h) {
        const PriceFact* f = info::find(c.facts, h);
        if (!w.planets[at(h)].pirate || (!f && !info::knows_pirate(c.facts, h))) continue;
        const LegChoice out = f ? best_leg(x, c.planet, true, h) : LegChoice{};
        // One it has only heard of: it supposes the usual price, and enough.
        from_haven(h, f ? f->street_price : w.config.goods[kStims].base_price, f ? f->street : x.capacity,
                   {{c.planet, out.good}, {h, kStims}}, out.profit);
    }
}

Plan trade_trip(const Ctx& x, Id root, Known& cache) {
    const World& w = x.w;
    const Character& c = x.c;
    Plan best;
    const Id here = c.planet;
    if (here == kNone) return best;
    const std::vector<Id> near = root == kNone && c.cargo_qty <= 0 ? std::vector<Id>{} : candidates(w, c, here);

    // Cargo already aboard is sold first: a single leg to wherever it fetches most.
    if (c.cargo_qty > 0) {
        for (Id b : near) {
            if (root != kNone && !fealty::same_faction(w, b, root) && !fealty::same_faction(w, here, root)) continue;
            if (root != kNone && info::believes_war(c.facts, root, fealty::root_of(w, b))) continue;
            Plan p{.stops = {{here, kGoodCount}, {b, kGoodCount}}};
            finish(x, p, cargo_value(x, b));
            consider(x, best, p);
        }
        return best;
    }

    if (root == kNone) {
        // Independent: single trips from where it is, or a trip to fetch (TRD-4): what it
        // can sell at b on the way, if anything, and what it would carry on from there. It
        // sets off for b only, and decides again with b's real prices in front of it.
        // Every pair of markets it knows is weighed; one that couldn't beat the best so
        // far, even without slippage, is passed over before its legs are worked out.
        const Market from = picture(x, here, true);
        const Known& all = known_markets(x, cache);
        const std::vector<Market>& known = all.markets;
        const std::size_t stops = known.size() - (!known.empty() && known.back().planet == here ? 1 : 0);
        std::vector<std::pair<double, Plan>> out;
        for (std::size_t i = 0; i < stops; ++i) {
            const LegChoice l = best_leg(x, from, known[i]);
            Plan p{.stops = {{here, l.good}, {known[i].planet, kGoodCount}}};
            finish(x, p, l.profit);
            consider(x, best, p);
            out.emplace_back(l.profit, std::move(p));
            drop_trip(x, from, known, i, l, [](Id) { return true; }, best);
        }
        for (std::size_t i = 0; i < stops; ++i) carry_on(x, all, i, out[i].first, out[i].second, best);
        guessed_trips(x, from, best);
        return best;
    }
    // Faction merchant (TRD-3): trips start and end at a faction planet, and never touch
    // a faction at war with it (TRD-6).
    std::vector<Id> inside, outside;
    for (Id b : near) {
        if (info::believes_war(c.facts, root, fealty::root_of(w, b))) continue;  // as it has heard (DIP-5)
        (fealty::same_faction(w, b, root) ? inside : outside).push_back(b);
    }
    if (!fealty::same_faction(w, here, root)) {
        // Away from home: the leg back in, carrying what pays.
        for (Id b : inside) {
            const LegChoice l = best_leg(x, here, true, b);
            Plan p{.stops = {{here, l.good}, {b, kGoodCount}}};
            finish(x, p, l.profit);
            consider(x, best, p);
        }
        if (best.stops.empty()) {
            Plan p{.stops = {{here, kGoodCount}, {root, kGoodCount}}};
            finish(x, p, 0);
            best = p;
        }
        return best;
    }
    const Market from = picture(x, here, true);
    std::vector<Market> ins;
    ins.reserve(inside.size());
    for (Id b : inside) ins.push_back(picture(x, b, false));
    for (std::size_t i = 0; i < ins.size(); ++i) {  // 1. inside
        const LegChoice l = best_leg(x, from, ins[i]);
        Plan p{.stops = {{here, l.good}, {ins[i].planet, kGoodCount}}};
        finish(x, p, l.profit);
        consider(x, best, p);
        drop_trip(x, from, ins, i, l, [](Id) { return true; }, best);
    }
    const bool knows_here = info::find(c.facts, here) != nullptr;
    const Market home = picture(x, here, false);
    std::vector<Market> away;
    std::vector<LegChoice> out, back;
    std::vector<double> there, home_days;
    for (Id o : outside) {  // 2. out and back
        away.push_back(picture(x, o, false));
        out.push_back(best_leg(x, from, away.back()));
        back.push_back(knows_here ? best_leg(x, away.back(), home) : LegChoice{});
        there.push_back(move::trip_days(w, c, here, o));
        home_days.push_back(move::trip_days(w, c, o, here));
        Plan p{.stops = {{here, out.back().good}, {o, back.back().good}, {here, kGoodCount}}};
        finish(x, p, out.back().profit + back.back().profit);
        consider(x, best, p);
    }
    for (std::size_t i = 0; i < away.size(); ++i) {  // 3. triangle
        for (std::size_t j = 0; j < away.size(); ++j) {
            if (j == i) continue;
            const double least = there[i] + home_days[j] + 3 * w.config.merchant.dock_hours / 24;
            const double most = out[i].profit + leg_bound(away[i], away[j]) + back[j].profit - x.run_cost * least;
            if (most <= 0 || most / std::max(least, 1.0 / 24) <= best.score) continue;
            const LegChoice second = best_leg(x, away[i], away[j]);
            Plan p{.stops = {{here, out[i].good}, {away[i].planet, second.good}, {away[j].planet, back[j].good}, {here, kGoodCount}}};
            finish(x, p, out[i].profit + second.profit + back[j].profit);
            consider(x, best, p);
        }
    }
    return best;
}

}  // namespace

Plan best_trip(const World& w, const Character& c, Id root, Pictures* shared) {
    if (c.planet == kNone) return {};
    const ships::Fleet f = ships::fleet(w, c);
    const Ctx x{w, c, f.cargo, std::max(0.0, c.wealth - chars::reserve(w, c)), f.run_cost, false,
                shared ? shared->impl.get() : nullptr};
    Known cache;
    Plan best = trade_trip(x, root, cache);
    supply_trips(x, root, cache, best);
    board_trips(x, root, cache, best);
    smuggling_trips(x, root, best);
    return best;
}

Plan choose_trip(World& w, const Character& c, Id root) {
    const double band = w.config.merchant.choice_band;
    if (c.planet == kNone) return {};
    const ships::Fleet f = ships::fleet(w, c);
    std::vector<Plan> options;
    const Ctx x{w, c, f.cargo, std::max(0.0, c.wealth - chars::reserve(w, c)), f.run_cost, false, nullptr, band > 0 ? &options : nullptr,
                w.config.merchant.guess_fetch > 0};
    Known cache;
    Plan best = trade_trip(x, root, cache);
    supply_trips(x, root, cache, best);
    board_trips(x, root, cache, best);
    smuggling_trips(x, root, best);
    if (band <= 0 || !std::isfinite(best.score) || best.score <= 0) return best;
    // The chance of each goes with how much it pays over the band's bottom.
    const double cut = std::max((1 - band) * best.score, w.config.merchant.min_score);
    std::vector<double> weight;
    for (const Plan& o : options) weight.push_back(std::max(0.0, o.score - cut));
    double total = 0;
    for (double v : weight) total += v;
    if (total <= 0) return best;
    return options[w.rng[Stream::Characters].weighted(weight)];
}

void update_guesses(World& w) {
    const Config& c = w.config;
    if (c.merchant.guess_fetch <= 0) return;
    const auto n = static_cast<Id>(w.planets.size());
    for (int gi = 0; gi < kLawfulGoodCount; ++gi) {
        const auto g = static_cast<Good>(gi);
        const double base = c.goods[at(gi)].base_price;
        // The markets that buy it, their prices and their days to the nearest maker.
        std::vector<Id> makers, buyers;
        for (Id p = 0; p < n; ++p) {
            const Planet& pl = w.planets[at(p)];
            if (!pl.pirate && market::efficiency(c, pl, g) > c.prod.eff_floor) makers.push_back(p);
        }
        std::vector<double> logp, days;
        for (Id p = 0; p < n; ++p) {
            const Planet& pl = w.planets[at(p)];
            if (pl.pirate || pl.population <= 0 || market::reserve(c, pl, g) <= 0) continue;
            double d = makers.empty() ? 0 : std::numeric_limits<double>::max();
            for (Id m : makers) d = std::min(d, w.derived.travel(p, m));
            if (d >= std::numeric_limits<double>::max()) continue;
            buyers.push_back(p);
            logp.push_back(std::log(market::price(c, pl, g)));
            days.push_back(d);
        }
        for (Planet& pl : w.planets) pl.guess[at(gi)] = 0;
        if (buyers.empty()) continue;
        // A rough rule anyone could draw from a map and the prices they've heard: the
        // log of the price against days from the nearest maker, fitted by least squares.
        double mx = 0, my = 0;
        for (std::size_t i = 0; i < buyers.size(); ++i) mx += days[i], my += logp[i];
        mx /= static_cast<double>(buyers.size());
        my /= static_cast<double>(buyers.size());
        double sxy = 0, sxx = 0;
        for (std::size_t i = 0; i < buyers.size(); ++i) sxy += (days[i] - mx) * (logp[i] - my), sxx += (days[i] - mx) * (days[i] - mx);
        const double slope = sxx > 0 ? sxy / sxx : 0;
        for (std::size_t i = 0; i < buyers.size(); ++i) {
            const double guess = std::exp(my + slope * (days[i] - mx));
            w.planets[at(buyers[i])].guess[at(gi)] = std::clamp(guess, base * c.price.min, base * c.price.max);
        }
    }
}

namespace {

// Buys a taken delivery's good here, as much as it holds at no more than the order's
// price (MSN-15).
void buy_supply(World& w, Id id, double budget) {
    Character& c = w.characters[at(id)];
    const Mission& m = w.missions[at(c.mission)];
    if (c.cargo_qty > 0 && c.cargo_good != m.good) {
        missions::supply_bought(w, id, 0);
        return;
    }
    const market::Fill fill = market::buy(w.planets[at(c.planet)], w.config, m.good, m.qty - c.cargo_qty,
                                          budget, m.unit);
    if (fill.qty > 0) {
        c.wealth -= fill.money;
        c.cargo_good = m.good;
        c.cargo_qty += fill.qty;
        c.cargo_cost += fill.money;
        w.ledger.traded[m.good] += fill.qty;
    }
    missions::supply_bought(w, id, c.cargo_qty);
}

// At the planet that ordered: the delivery is sold to it at the order's price.
void deliver_supply(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    if (c.mission == kNone) return;
    const Mission& m = w.missions[at(c.mission)];
    if (m.kind != MissionKind::Supply || m.state != MissionState::Taken || c.planet != m.target) return;
    if (c.cargo_good != m.good || c.cargo_qty <= 0) return;
    Planet& p = w.planets[at(c.planet)];
    // Citizens pay for it, as far as their money goes (ECO-17); the rest stays aboard.
    const double q = std::min({c.cargo_qty, m.qty, m.unit > 0 ? p.citizens / m.unit : m.qty});
    const double money = market::pay(p, q * m.unit);
    p.stock[m.good] += q;
    const double cost = c.cargo_cost * q / c.cargo_qty;
    c.trip_profit += money - cost;
    w.ledger.m_sales += money;
    chars::earn(c, money, false);
    chars::top_up(w, id, money - cost, false);
    c.earned_cargo -= cost;  // only the margin counts toward what pays (SYS-8)
    c.career_cargo = std::max(0.0, c.career_cargo - cost);
    c.cargo_qty -= q;
    c.cargo_cost -= cost;
    if (c.cargo_qty <= 1e-9) c.cargo_qty = 0, c.cargo_cost = 0, c.cargo_good = kGoodCount;
    missions::supply_done(w, id, q, money, observer);
}

bool supplying_here(const World& w, Id id) {
    const Character& c = w.characters[at(id)];
    if (c.mission == kNone) return false;
    const Mission& m = w.missions[at(c.mission)];
    return m.kind == MissionKind::Supply && m.state == MissionState::Taken && m.taker == id && c.planet == m.at;
}

// Buys good g at the character's planet for the leg to `next`, as much as still pays by
// belief.
void buy_for_leg(World& w, Id id, Good g, Id next, Observer*) {
    Character& c = w.characters[at(id)];
    if (g == kGoodCount || next == kNone) return;
    if (c.cargo_qty > 0 && c.cargo_good != g) return;  // one good aboard at a time
    const ships::Fleet f = ships::fleet(w, c);
    const Ctx x{w, c, f.cargo, std::max(0.0, c.wealth - chars::reserve(w, c)), f.run_cost};
    Curve from = curve_at(x, c.planet, g, true);
    const Curve to = curve_at(x, next, g, false);
    // Bound for a market that won't take it all: the rest goes on to the stop after
    // (merchant.drop_days).
    const bool drop = w.config.merchant.drop_days > 0 && c.trip.size() >= 2 && c.trip.front().buy == kGoodCount;
    const Curve to2 = drop ? curve_at(x, c.trip[1].planet, g, false) : Curve{};
    const double best_sale = std::max(to.unit_sell(), drop ? to2.unit_sell() : 0.0);
    if (from.unit_buy() >= best_sale) return;
    // The largest amount whose last slice still pays, as leg_profit counts it.
    const double first = from.unit_buy();
    const double q_max = std::min(x.capacity, x.budget / first);
    const double step = q_max / kSteps;
    double qty = 0;
    Curve sell = to, sell2 = to2;
    for (int i = 0; i < kSteps; ++i) {
        Curve& s = drop && sell2.unit_sell() > sell.unit_sell() ? sell2 : sell;
        if (s.unit_sell() <= from.unit_buy() || step > from.stock - from.floor) break;
        from.stock -= step;
        s.stock += step;
        if (s.unit_sell() <= from.unit_buy()) break;  // its last unit must pay too
        qty += step;
    }
    if (qty <= 0) return;
    const market::Fill fill = market::buy(w.planets[at(c.planet)], w.config, g, qty, x.budget, best_sale);
    if (fill.qty <= 0) return;
    c.wealth -= fill.money;
    w.ledger.m_cost += fill.money;
    c.cargo_good = g;
    c.cargo_qty += fill.qty;
    c.cargo_cost += fill.money;
    w.ledger.traded[g] += fill.qty;
}

// Sells the cargo here, at no less than min_unit, or as much of it as `most`.
void sell_cargo(World& w, Id id, double min_unit = 0, double most = std::numeric_limits<double>::max()) {
    Character& c = w.characters[at(id)];
    if (c.cargo_qty <= 0) return;
    if (c.cargo_good == kStims) {  // on the street, not the market (PIR-14, PIR-21)
        const double had = c.cargo_qty, paid = c.cargo_cost, wealth = c.wealth;
        const double sold = smuggling::sell_to_population(w, id, w.config.pirate.dump * w.config.goods[kStims].base_price);
        if (sold <= 0) return;
        const double cost = paid * sold / had;
        c.trip_profit += c.wealth - wealth - cost;
        c.earned_cargo -= cost;
        c.career_cargo = std::max(0.0, c.career_cargo - cost);
        return;
    }
    const market::Fill fill = market::sell(w.planets[at(c.planet)], w.config, c.cargo_good, std::min(most, c.cargo_qty), min_unit);
    if (fill.qty <= 0) return;
    const double cost = c.cargo_cost * fill.qty / c.cargo_qty;
    c.trip_profit += fill.money - cost;
    w.ledger.m_sales += fill.money;
    chars::earn(c, fill.money, false);
    // Only the margin counts toward what pays (SYS-8): undo the cost part of earn's average.
    c.earned_cargo -= cost;
    c.career_cargo = std::max(0.0, c.career_cargo - cost);  // its record is the margin too
    c.cargo_qty -= fill.qty;
    c.cargo_cost -= cost;
    if (c.cargo_qty <= 1e-9) c.cargo_qty = 0, c.cargo_cost = 0, c.cargo_good = kGoodCount;
}

// It leaves knowing the market as its own trade has left it, not as it found it (INF-3),
// and so does the Authority's computer, if it reports to one (MSN-7).
void look_back(World& w, Id id) {
    Character& c = w.characters[at(id)];
    info::observe_market(w, c.facts, c.planet);
    board::landed(w, id);
}

// On a trip that goes on from here buying nothing, the cargo is sold here only while it
// fetches what the next stop would pay by belief; the rest goes on (merchant.drop_days).
double carry_on_price(const World& w, Id id) {
    const Character& c = w.characters[at(id)];
    if (w.config.merchant.drop_days <= 0 || c.cargo_qty <= 0 || c.trip.size() < 2 || c.trip.front().buy != kGoodCount) return 0;
    if (static_cast<int>(c.cargo_good) >= kLawfulGoodCount || !info::find(c.facts, c.trip[1].planet)) return 0;
    const ships::Fleet f = ships::fleet(w, c);
    const Ctx x{w, c, f.cargo, 0, f.run_cost};
    return curve_at(x, c.trip[1].planet, c.cargo_good, false).unit_sell();
}

void end_trip(World& w, Id id) {
    escorts::finish(w, id, nullptr);
    Character& c = w.characters[at(id)];
    if (board::hauling(w, c)) {  // it never set off
        if (c.planet == w.missions[at(c.mission)].at) board::hand_back(w, id);
        else missions::fail(w, c.mission, nullptr);
    }
    w.ledger.trade_profit += c.trip_profit;
    ++w.ledger.trips;
    c.trip.clear();
    c.trip_profit = 0;
    c.activity = Activity::Idle;
    c.idle_since = w.now;
}

}  // namespace

Charter best_charter(const World& w, Id planet, const std::vector<Id>& busy) {
    const Config& c = w.config;
    const Planet& p = w.planets[at(planet)];
    Charter best;
    double rate = 0;
    const double money = c.house.stake * std::max(0.0, p.treasury - economy::monthly_costs(c, p));
    if (money <= 0 || p.governor == kNone) return best;
    const Facts& known = info::planet_facts(w, planet);
    const Id root = fealty::root_of(w, planet);
    std::array<Curve, kLawfulGoodCount> home;
    for (std::size_t g = 0; g < home.size(); ++g) {
        const auto good = static_cast<Good>(g);
        home[g] = curve(c, p, good);
        if (kind_of(good) == GoodKind::LifeSupport) home[g].floor = std::max(home[g].floor, home[g].reserve);
    }
    for (const PriceFact& f : known.prices) {
        const Id to = f.planet;
        const Planet& there = w.planets[at(to)];
        if (to == planet || info::knows_pirate(known, to) || std::find(busy.begin(), busy.end(), to) != busy.end()) continue;
        if (info::believes_war(known, root, fealty::root_of(w, to))) continue;
        const double out_days = w.derived.travel(planet, to), back_days = w.derived.travel(to, planet);
        if (out_days >= std::numeric_limits<double>::max() || back_days >= std::numeric_limits<double>::max()) continue;
        const double fetch = std::exp(-c.merchant.price_fade * static_cast<double>(w.now - f.time) / kDay);
        const double risk_out = risk::believed_route_risk(w, known, planet, to) * c.merchant.loss_rate;
        const double risk_back = risk::believed_route_risk(w, known, to, planet) * c.merchant.loss_rate;
        Charter trip{.target = to};
        double sale = 0, gain = 0, gain_back = 0;
        for (std::size_t g = 0; g < home.size(); ++g) {
            const auto good = static_cast<Good>(g);
            const Curve far = believed(c, there, f, good, fetch);
            Amount n;
            if (const double x = leg_profit(home[g], far, c.house.hold, money, risk_out, &n); x > gain) {
                gain = x, trip.out = good, trip.qty = n.qty, sale = n.sale;
            }
        }
        for (std::size_t g = 0; g < home.size(); ++g) {
            const auto good = static_cast<Good>(g);
            if (good == trip.out) continue;
            Amount n;
            const Curve far = believed(c, there, f, good, 1);
            // Only what home can pay for: the steward knows what its people have (ECO-17).
            if (const double x = leg_profit(far, home[g], c.house.hold, std::min(money + sale, p.citizens), risk_back, &n); x > gain_back) {
                gain_back = x, trip.back = good, trip.back_qty = n.qty;
                trip.stake = std::clamp(n.sale - x - sale, 0.0, money);  // what the sale won't cover
                Curve after = home[g];
                after.stock += n.qty;
                trip.limit = after.unit_sell();
            }
        }
        const double tons = std::max(trip.qty, trip.back_qty);
        if (tons <= 0) continue;
        trip.days = out_days + back_days + 2 * c.merchant.dock_hours / 24;
        trip.fee = trip.days * (c.house.fee_day + c.house.fee_ton * tons) * (1 + risk_out + risk_back);
        trip.promised = gain + gain_back;
        trip.profit = trip.promised * p.house_yield - trip.fee;  // marked down by what past trips brought
        if (trip.profit < c.house.min_profit || trip.profit / trip.days <= rate) continue;
        rate = trip.profit / trip.days;
        best = trip;
    }
    return best;
}

Id next_buyer(const World& w, Id id, const Facts& known, Id home) {
    const Character& c = w.characters[at(id)];
    if (c.cargo_qty <= 0 || static_cast<int>(c.cargo_good) >= kLawfulGoodCount) return kNone;
    const Id root = fealty::root_of(w, home);
    const auto value = [&](Curve to) {
        const double step = c.cargo_qty / kSteps;
        double sum = 0;
        for (int i = 0; i < kSteps; ++i) sum += step * to.unit_sell(), to.stock += step;
        return sum;
    };
    const double at_home = value(curve(w.config, w.planets[at(home)], c.cargo_good));
    const double run = ships::fleet(w, c).run_cost;
    Id best = kNone;
    double most = 0;
    for (const PriceFact& f : known.prices) {
        if (f.planet == c.planet || f.planet == home || info::knows_pirate(known, f.planet)) continue;
        if (info::believes_war(known, root, fealty::root_of(w, f.planet))) continue;
        const double days = w.derived.travel(c.planet, f.planet) + w.derived.travel(f.planet, home) - w.derived.travel(c.planet, home);
        if (days > w.config.house.detour) continue;
        const double fetch = std::exp(-w.config.merchant.price_fade * static_cast<double>(w.now - f.time) / kDay);
        const double gain = value(believed(w.config, w.planets[at(f.planet)], f, c.cargo_good, fetch)) - at_home - run * std::max(0.0, days);
        if (gain > most) most = gain, best = f.planet;
    }
    return best;
}

void start(World& w, Id id, const Plan& plan, Observer* observer) {
    Character& c = w.characters[at(id)];
    c.trip = plan.stops;
    c.trip_profit = 0;
    c.trip_start = w.now;
    c.activity = Activity::Trading;
    if (plan.supply != kNone && missions::take_supply(w, id, plan.supply, plan.supply_qty, observer) == kNone) {
        c.trip[0].buy = kGoodCount;  // gone: it sets off empty rather than guess
    }
    if (plan.haul.to != kNone) {
        c.trip[0].buy = kGoodCount;  // the Authority buys it (MSN-7)
        board::take(w, id, plan.haul, observer);
    }
    at_stop(w, id, observer);
}

void at_stop(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    // A trip that ends here waits out the stop's docking time before the next decision,
    // so no plan can repeat within an instant.
    const Time docked = w.now + static_cast<Time>(w.config.merchant.dock_hours * kHour) + 1;
    if (c.trip.empty() || c.trip.front().planet != c.planet) {
        // Not where the plan expected (it was replanned elsewhere): end the trip here.
        deliver_supply(w, id, observer);
        board::deliver(w, id, observer);
        if (board::hauling(w, c)) missions::fail(w, c.mission, observer);
        sell_cargo(w, id);
        look_back(w, id);
        end_trip(w, id);
        chars::wake(w, id, docked);
        return;
    }
    deliver_supply(w, id, observer);
    board::deliver(w, id, observer);
    // A load just taken on isn't its to sell.
    const double street = c.cargo_good == kStims && !w.planets[at(c.planet)].pirate ? c.cargo_qty : 0;
    if (!board::hauling(w, c)) sell_cargo(w, id, carry_on_price(w, id));
    if (const double sold = street - (street > 0 && c.cargo_good == kStims ? c.cargo_qty : 0); sold > 0) {
        ++w.ledger.merchant_runs;
        if (observer) observer->log(w.now, "merchant.smuggled", id, std::to_string(sold) + " at " + std::to_string(c.planet) + (c.escort != kNone ? " escorted" : " alone"));
    }
    const Good g = c.trip.front().buy;
    c.trip.erase(c.trip.begin());
    // A faction merchant bound for an enemy turns for home instead (TRD-6).
    const Id employer = employer_root(w, id);
    if (!c.trip.empty() && employer != kNone && info::believes_war(c.facts, employer, fealty::root_of(w, c.trip.front().planet))) {
        c.trip.clear();
    }
    if (c.trip.empty()) {
        look_back(w, id);
        end_trip(w, id);
        chars::wake(w, id, docked);
        return;
    }
    if (supplying_here(w, id)) {
        buy_supply(w, id, std::max(0.0, c.wealth - chars::reserve(w, c)));
    } else if (g == kStims) {
        smuggling::load(w, id, c.trip.front().planet);
        if (c.cargo_qty <= 0) {  // nothing that pays here after all
            look_back(w, id);
            end_trip(w, id);
            chars::wake(w, id, docked);
            return;
        }
    } else {
        buy_for_leg(w, id, g, c.trip.front().planet, observer);
    }
    look_back(w, id);
    escorts::consider(w, id, observer);
    if (!move::travel_to(w, id, c.trip.front().planet)) {
        end_trip(w, id);
        chars::wake(w, id, w.now + kDay);
    }
}

void buy_for(World& w, Id id, Id next) {
    const Character& c = w.characters[at(id)];
    if (c.planet == kNone || c.cargo_qty > 0) return;
    const ships::Fleet f = ships::fleet(w, c);
    const Ctx x{w, c, f.cargo, std::max(0.0, c.wealth - chars::reserve(w, c)), f.run_cost};
    const LegChoice leg = best_leg(x, c.planet, true, next);
    if (leg.good != kGoodCount) buy_for_leg(w, id, leg.good, next, nullptr);
}

void sell_here(World& w, Id id) { sell_cargo(w, id); }

double sell(World& w, Id id, double qty) {
    const double had = w.characters[at(id)].cargo_qty;
    if (qty > 0) sell_cargo(w, id, 0, qty);
    return had - w.characters[at(id)].cargo_qty;
}

double buy(World& w, Id id, Good g, double qty, double max_unit) {
    Character& c = w.characters[at(id)];
    if (c.cargo_qty > 0 && c.cargo_good != g) return 0;
    const market::Fill fill = market::buy(w.planets[at(c.planet)], w.config, g, qty, std::max(0.0, c.wealth), max_unit);
    if (fill.qty <= 0) return 0;
    c.wealth -= fill.money;
    w.ledger.m_cost += fill.money;
    c.cargo_good = g;
    c.cargo_qty += fill.qty;
    c.cargo_cost += fill.money;
    w.ledger.traded[g] += fill.qty;
    return fill.qty;
}

std::vector<board::Load> loads(const World& w, Id id) {
    const Character& c = w.characters[at(id)];
    std::vector<board::Load> out;
    if (c.planet == kNone) return out;
    const ships::Fleet f = ships::fleet(w, c);
    const Ctx x{w, c, f.cargo, std::max(0.0, c.wealth), f.run_cost};
    Known cache;
    Plan none;
    board_trips(x, chars::faction_of(w, c), cache, none, &out);
    return out;
}

bool take_supply(World& w, Id id, Id mission, Observer* observer) {
    Character& c = w.characters[at(id)];
    const Mission& m = w.missions[at(mission)];
    const market::Fill f = market::quote_buy(w.planets[at(c.planet)], w.config, m.good, std::min(m.qty, ships::fleet(w, c).cargo),
                                             std::max(0.0, c.wealth), m.unit);
    if (f.qty <= 0 || missions::take_supply(w, id, mission, f.qty, observer) == kNone) return false;
    buy_supply(w, id, std::max(0.0, c.wealth));
    return c.mission == mission;
}

void hand_over(World& w, Id id, Observer* observer) { deliver_supply(w, id, observer); }

Id explore_target(const World& w, const Character& c) {
    if (c.planet == kNone) return kNone;
    const double stale = w.config.merchant.stale_days * kDay;
    Id best = kNone;
    double best_days = 0;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (p == c.planet || w.planets[at(p)].pirate != c.pirate) continue;
        const PriceFact* f = info::find(c.facts, p);
        if (f && static_cast<double>(w.now - f->time) < stale) continue;
        const double d = move::ref_days(w, c, c.planet, p);
        if (best == kNone || d < best_days) best = p, best_days = d;
    }
    return best;
}

Id employer_root(const World& w, Id id) {
    const Id k = contracts::held(w, id, ContractKind::MerchantSalary);
    if (k == kNone) return kNone;
    const Id governs = w.characters[at(w.contracts[at(k)].employer)].governs;
    return governs == kNone ? kNone : fealty::root_of(w, governs);
}

void consider_salary(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    if (c.planet == kNone || c.governs != kNone || c.ships.empty()) return;
    // Weighed at most once a payment period: the comparison plans every trip twice.
    if (w.now - c.salary_checked < w.config.time.payment_days * kDay) return;
    const auto& m = w.config.merchant;
    const double offer_per_day = (m.salary + m.info_value) / static_cast<double>(w.config.time.payment_days);
    const Id employer = employer_root(w, id);
    if (employer != kNone) {
        c.salary_checked = w.now;
        const double s_i = best_trip(w, c, kNone).score, s_f = best_trip(w, c, employer).score;
        if (std::isfinite(s_i) && (!std::isfinite(s_f) || s_i - s_f > offer_per_day)) {
            contracts::end(w, contracts::held(w, id, ContractKind::MerchantSalary));
            if (observer) observer->log(w.now, "merchant.quit", id, "root " + std::to_string(employer));
        }
        return;
    }
    if (m.salary <= 0 || c.pirate) return;
    const Id root = fealty::root_of(w, c.planet);
    if (w.planets[at(root)].pirate) return;  // the pirates have no merchants (PIR-1)
    const Id root_governor = w.planets[at(root)].governor;
    int hired = 0;
    for (Id k : w.characters[at(root_governor)].contracts) {
        const Contract& ct = w.contracts[at(k)];
        hired += ct.alive && ct.kind == ContractKind::MerchantSalary && ct.employer == root_governor;
    }
    const double wanted = m.per_planet * static_cast<double>(fealty::faction_planets(w, root).size());
    if (hired >= wanted) return;
    c.salary_checked = w.now;
    const double s_i = best_trip(w, c, kNone).score, s_f = best_trip(w, c, root).score;
    if (!std::isfinite(s_f)) return;
    if (offer_per_day + s_f >= (std::isfinite(s_i) ? s_i : 0)) {
        contracts::sign(w, ContractKind::MerchantSalary, root_governor, id, m.salary, w.config.time.payment_days * kDay);
        if (observer) observer->log(w.now, "merchant.hired", id, "root " + std::to_string(root));
    }
}

void pay_salaries(World& w, Id root, Observer*) {
    const Id governor = w.planets[at(root)].governor;
    if (governor == kNone) return;
    Planet& p = w.planets[at(root)];
    const std::vector<Id> held = w.characters[at(governor)].contracts;
    for (Id k : held) {
        const Contract& ct = w.contracts[at(k)];
        if (!ct.alive || ct.kind != ContractKind::MerchantSalary || ct.employer != governor) continue;
        const double paid = market::spend(p, ct.pay);
        chars::earn(w.characters[at(ct.employee)], paid, false);
        w.ledger.salaries += paid;
    }
}

}  // namespace lattice::merchant
