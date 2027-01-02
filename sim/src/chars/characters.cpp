#include "chars/characters.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <limits>
#include <string_view>

#include "chars/contracts.hpp"
#include "chars/missions.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "economy/economy.hpp"
#include "economy/yards.hpp"
#include "info/facts.hpp"
#include "lattice/market.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "politics/roles.hpp"
#include "trade/board.hpp"
#include "trade/escorts.hpp"
#include "trade/merchants.hpp"
#include "pirates/pirates.hpp"
#include "pirates/smuggling.hpp"
#include "pirates/suspicion.hpp"
#include "war/armadas.hpp"
#include "war/armies.hpp"
#include "war/spies.hpp"
#include "war/raids.hpp"
#include "war/diplomacy.hpp"
#include "war/threats.hpp"

namespace lattice::chars {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

std::string make_name(Rng& rng) {
    static constexpr std::array<std::string_view, 24> first = {
        "Ka", "Ve", "Or", "Ta", "Mi", "Sel", "Dra", "Ny", "Bo", "Ar", "Li", "Que",
        "Zan", "Ro", "Ish", "Fen", "Ula", "Cor", "Ei", "Ham", "Jo", "Pel", "Sa", "Tor"};
    static constexpr std::array<std::string_view, 24> second = {
        "ran", "lis", "dek", "mar", "sin", "vo", "tha", "rel", "kan", "dus", "mi", "lor",
        "ven", "ra", "sk", "bel", "ion", "ta", "gar", "nis", "por", "al", "ek", "um"};
    std::string name;
    name += first[static_cast<std::size_t>(rng.uniform_int(0, first.size() - 1))];
    name += second[static_cast<std::size_t>(rng.uniform_int(0, second.size() - 1))];
    name += ' ';
    name += first[static_cast<std::size_t>(rng.uniform_int(0, first.size() - 1))];
    name += second[static_cast<std::size_t>(rng.uniform_int(0, second.size() - 1))];
    return name;
}

Id add(World& w, Id planet) {
    Rng& rng = w.rng[Stream::Characters];
    Character c;
    c.name = make_name(rng);
    c.culture = w.planets[at(planet)].region;
    c.risk = rng.uniform01();  // char.risk_dist: uniform 0-1
    c.planet = planet;
    c.last_planet = planet;
    c.born = w.now;
    c.idle_since = w.now;
    info::observe_market(w, c.facts, planet);
    w.characters.push_back(std::move(c));
    return static_cast<Id>(w.characters.size() - 1);
}

// What a character would buy here for the place of one of the Authority's ships (MIL-34, WLD-17): a variant in stock, or kNone. A pirate
// takes the Authority's own, wherever it is: the pirates have no ships of their own yet.
Id for_sale(const World& w, const Character& c, ShipClass cls) {
    if (!c.pirate) return ships::in_stock(w, c.planet, cls, c.risk < 0.5);
    return ships::stocked(w, c.planet, cls) ? ships::variant(w.map, w.planets[at(c.planet)].region, cls) : kNone;
}

// The free ship a ruined character starts over in (CHR-16), uninsured: a shuttle, as everyone starts in (CHR-6); a
// pirate a fighter (PIR-16).
Id bottom_hull(const World& w, Id id) {
    const Character& c = w.characters[at(id)];
    const Id culture = c.planet != kNone ? w.planets[at(c.planet)].region : c.culture;
    return ships::variant(w.map, culture, c.pirate ? ShipClass::Fighter : ShipClass::Shuttle);
}

}  // namespace

// Ships and munitions are parts (MIL-4, ECO-6): worth so many at the parts' base price.
double parts_in(const Config& cfg, double value) { return value / cfg.goods[kParts].base_price; }

namespace {

double buy_parts(World& w, Character& c, double qty) {
    const double paid = yards::buy(w, c.planet, qty, c.wealth);
    c.wealth -= paid;
    return paid;
}

// What a ship costs its buyer at the planet it's at: its parts, and the insurance
// premium on its price (CHR-21), a sink.
double ship_cost(const World& w, const Character& c, const ShipVariant& v, yards::Prices& prices) {
    return prices.cost(c.planet, parts_in(w.config, v.price)) + ships::buy_cost(w.config, v) - v.price;
}
double ship_cost(const World& w, const Character& c, const ShipVariant& v) {
    yards::Prices prices(w);
    return ship_cost(w, c, v, prices);
}

void pay_for(World& w, Character& c, Id variant, double resale) {
    const ShipVariant& v = w.map.variants[at(variant)];
    const double premium = ships::buy_cost(w.config, v) - v.price;
    const double parts = buy_parts(w, c, parts_in(w.config, v.price));
    c.wealth -= premium - resale;
    w.ledger.ships_bought += parts + premium - resale;
    w.ledger.money_sunk += premium - resale;
    w.ledger.insurance_premiums += premium;
    ships::insure(w, c, variant);
}

}  // namespace

namespace {

// Whether it fights off the Lattice or scouts on it, when it buys its first ship to fight in (CHR-11): someone with a post
// goes for a fighter, a sworn scout for a scout, and of the rest the bolder half for a fighter.
bool scouts(const World& w, Id id, Path path) {
    const Character& c = w.characters[at(id)];
    if (path == Path::Scout) return true;
    if (c.governs != kNone || c.pirate || contracts::held(w, id, ContractKind::Service) != kNone) return false;
    return c.risk < 1 - w.config.chars.warriors / 2;
}

}  // namespace

// The next ship (SYS-8, ladder round). A warrior trades its ship for the next one up, as far up as it can afford, until it
// has a warship. Only then does it take others along: a second warship, one of them traded up to a capital ship, another
// warship, and so on. A merchant has at most as many ships as its highest tier, buys none below that tier, and brings every
// one up to it before it buys another. Haulers and freighters don't mix: to change over is to start again with one.
// Ships of the other path go towards the first of the new one.
NextShip next_ship(const World& w, Id id, Path path, bool drive, yards::Prices* shared) {
    yards::Prices own_prices(w);
    yards::Prices& prices = shared != nullptr ? *shared : own_prices;
    const Character& c = w.characters[at(id)];
    NextShip n;
    if (c.planet == kNone || c.ships.empty()) return n;
    const auto& cfg = w.config;
    const auto cls_of = [&](std::size_t i) { return w.map.variants[at(c.ships[i])].cls; };
    const auto resale_of = [&](const std::vector<std::size_t>& out) {
        double v = 0;
        for (std::size_t i : out) v += w.map.variants[at(c.ships[i])].price * cfg.ship.resale;
        return v;
    };
    // What's asked for is one of the Authority's ships; what's bought is the planet's own for that place, where its culture has one
    // (MIL-34). Of two, the careful take the second: the carrier, or the one that stands off. And only what's in stock (WLD-17):
    // what isn't there today they do without, and look again next time.
    const auto offer = [&](ShipClass cls, std::vector<std::size_t> out) {
        const Id pick = for_sale(w, c, cls);
        if (pick == kNone) return NextShip{};
        const ShipVariant& v = w.map.variants[at(pick)];
        double combat = v.combat, hold = ships::fleet(w, c).cargo + v.cargo;
        for (std::size_t i : out) combat -= w.map.variants[at(c.ships[i])].combat, hold -= w.map.variants[at(c.ships[i])].cargo;
        if (hold < c.cargo_qty) return NextShip{};  // it couldn't carry what it has aboard
        const double resale = resale_of(out);
        return NextShip{.pick = pick, .out = std::move(out), .price = ship_cost(w, c, v, prices), .resale = resale, .gain = combat};
    };
    const double threshold = cfg.spend.threshold_base - cfg.spend.threshold_risk * c.risk;
    const auto affords = [&](const NextShip& s) {
        return s.pick != kNone && c.wealth >= threshold * s.price && c.wealth - (s.price - s.resale) >= reserve(w, c);
    };
    // The best of these in stock, best first, that it can afford; else the last, which it saves for.
    const auto best_of = [&](std::initializer_list<ShipClass> classes, const std::vector<std::size_t>& out) {
        NextShip last;
        for (ShipClass k : classes) {
            if (for_sale(w, c, k) == kNone) continue;
            last = offer(k, out);
            if (affords(last)) return last;
        }
        return last;
    };
    std::vector<std::size_t> all, others;  // every ship, and those off this path
    std::vector<std::size_t> mine;
    for (std::size_t i = 0; i < c.ships.size(); ++i) {
        all.push_back(i);
        const ShipKind& k = kind_of(cls_of(i));
        (path == Path::Merchant ? k.cargo > 0 : k.war > 0) ? mine.push_back(i) : others.push_back(i);
    }
    if (path != Path::Merchant) {
        int step = 0;
        std::vector<std::size_t> warships, small = others;
        std::int64_t line = 0;  // warships and capital ships
        bool scout = false;
        for (std::size_t i : mine) {
            step = std::max<int>(step, kind_of(cls_of(i)).war);
            scout = scout || like(cls_of(i)) == ShipClass::Scout;
            if (kind_of(cls_of(i)).war >= 3) ++line;
            else small.push_back(i);
            if (like(cls_of(i)) == ShipClass::Warship) warships.push_back(i);
        }
        if (step == 0) scout = scouts(w, id, path);
        const ShipClass first = scout ? ShipClass::Scout : ShipClass::Fighter, second = scout ? ShipClass::AdvancedScout : ShipClass::Gunboat;
        if (path == Path::Scout) {  // its trade is speed (INF-9)
            if (step == 0) return best_of({second, first}, all);
            return step == 1 ? offer(second, all) : NextShip{};
        }
        if (step == 0) return best_of({ShipClass::Warship, second, first}, all);
        if (step == 1) return best_of({ShipClass::Warship, second}, all);
        if (step == 2) return offer(ShipClass::Warship, all);
        const bool room = line < cfg.fleet.max_ships;
        if (warships.size() < 2 && room) return offer(ShipClass::Warship, small);
        if (warships.empty()) return n;
        small.push_back(warships.front());
        return offer(ShipClass::Capital, small);
    }
    const auto of_tier = [&](int tier) {
        if (tier <= 1) return drive ? ShipClass::LatticeShuttle : ShipClass::HeavyShuttle;
        return tier == 2 ? (drive ? ShipClass::Freighter : ShipClass::Hauler) : (drive ? ShipClass::HeavyFreighter : ShipClass::HeavyHauler);
    };
    int top = 0;
    for (std::size_t i : mine) top = std::max<int>(top, kind_of(cls_of(i)).cargo);
    if (top == 0) return best_of({of_tier(3), of_tier(2), of_tier(1)}, all);
    if (top == 1) return offer(of_tier(2), all);
    if (std::any_of(mine.begin(), mine.end(), [&](std::size_t i) { return w.map.variants[at(c.ships[i])].lattice_drive != drive; })) return offer(of_tier(top), all);
    const auto trade_up = [&](int below, int to) {
        std::vector<std::size_t> out = others;
        out.push_back(*std::find_if(mine.begin(), mine.end(), [&](std::size_t i) { return kind_of(cls_of(i)).cargo <= below; }));
        return offer(of_tier(to), out);
    };
    if (std::any_of(mine.begin(), mine.end(), [&](std::size_t i) { return kind_of(cls_of(i)).cargo < top; })) return trade_up(top - 1, top);
    // A bold merchant wants bigger ships before more of them.
    const bool room = static_cast<int>(mine.size()) < top;
    if (room && (top == 3 || c.risk < 0.5)) return offer(of_tier(top), others);
    return top < 3 ? trade_up(top, top + 1) : n;
}

namespace {

// The fleet a purchase leaves: the dearest ship is the flagship, the last to be lost.
void refit(const World& w, std::vector<Id>& fleet, const NextShip& n) {
    for (auto i = n.out.size(); i-- > 0;) fleet[n.out[i]] = kNone;
    std::erase(fleet, kNone);
    fleet.push_back(n.pick);
    const auto price = [&](Id v) { return w.map.variants[at(v)].price; };
    std::iter_swap(fleet.begin(), std::max_element(fleet.begin(), fleet.end(), [&](Id a, Id b) { return price(a) < price(b); }));
}

void take(World& w, Character& c, const NextShip& n) {
    const ShipKind& now = kind_of(w.map.variants[at(n.pick)].cls);
    const bool changed = std::none_of(c.ships.begin(), c.ships.end(), [&](Id v) {
        const ShipKind& k = kind_of(w.map.variants[at(v)].cls);
        return (now.cargo > 0 && k.cargo > 0) || (now.war > 0 && k.war > 0);
    });
    pay_for(w, c, n.pick, n.resale);
    for (std::size_t i : n.out) ships::lapse(w, c, c.ships[i]);
    refit(w, c.ships, n);
    if (changed) c.earned_cargo = c.earned_combat = 0;  // a new line of work: what it's worth is still to be seen
}

}  // namespace

namespace {
bool maybe_buy_ship(World& w, Id id, Observer* observer);
}  // namespace

double sign_on(World& w, Id id, Id planet, double bonus, Observer* observer) {
    Character& c = w.characters[at(id)];
    Planet& p = w.planets[at(planet)];
    if (bonus > 0) {
        bonus = market::spend(p, bonus);
        p.month_military += bonus;
        c.wealth += bonus;  // cash, not earnings: it doesn't count as work done
        ++w.ledger.bonuses;
        w.ledger.bonus_value += bonus;
    }
    if (is_player(w, id)) return bonus;  // what they buy with it is up to them (CHR-17)
    if (c.planet == kNone || w.planets[at(c.planet)].siege != kNone) return bonus;
    if (ships::fleet(w, c).combat >= w.config.scout.min_combat) {
        maybe_buy_ship(w, id, observer);
        return bonus;
    }
    const NextShip n = next_ship(w, id, Path::Warrior);
    if (n.pick == kNone || c.wealth < n.price - n.resale) return bonus;
    take(w, c, n);
    if (observer) observer->log(w.now, "commander.armed", id, "by " + std::to_string(planet));
    return bonus;
}

double arm(World& w, Id id, Id planet, double most, Observer* observer) {
    Character& c = w.characters[at(id)];
    const NextShip n = next_ship(w, id, Path::Warrior);
    const double cost = n.price - n.resale;
    if (n.pick == kNone || cost > most) return 0;
    Planet& p = w.planets[at(planet)];
    const double paid = market::spend(p, std::max(0.0, cost));
    p.month_military += paid;
    c.wealth += paid;
    if (c.wealth < cost) return paid;
    take(w, c, n);
    if (observer) observer->log(w.now, "commander.armed", id, "by " + std::to_string(planet));
    return paid;
}

double hull_cost(const World& w, Id id, Id variant) { return ship_cost(w, w.characters[at(id)], w.map.variants[at(variant)]); }

double resale(const World& w, Id variant) { return w.map.variants[at(variant)].price * w.config.ship.resale; }

double resale_of(const World& w, const Character& c, std::size_t slot) {
    const Refit* r = ships::refit_of(w, c, slot);
    return std::max(0.0, resale(w, c.ships[slot]) + (r != nullptr ? r->worth : 0));
}

bool trade_in(World& w, Id id, Id variant) {
    Character& c = w.characters[at(id)];
    if (c.planet == kNone || c.ships.empty() || w.planets[at(c.planet)].siege != kNone) return false;
    const double back = resale_of(w, c, 0);
    if (c.wealth + back < hull_cost(w, id, variant)) return false;
    // The old hull is paid for first, so its price can go towards the new one.
    c.wealth += back;
    w.ledger.ships_bought -= back;
    w.ledger.money_sunk -= back;
    ships::lapse(w, c, c.ships[0]);
    pay_for(w, c, variant, 0);
    c.ships[0] = variant;
    ships::set_refit(w, c, 0, {});
    return true;
}

bool add_ship(World& w, Id id, Id variant) {
    Character& c = w.characters[at(id)];
    if (c.planet == kNone || w.planets[at(c.planet)].siege != kNone || static_cast<std::int64_t>(c.ships.size()) >= w.config.fleet.max_ships) return false;
    if (c.wealth < hull_cost(w, id, variant)) return false;
    pay_for(w, c, variant, 0);
    c.ships.push_back(variant);
    ships::set_refit(w, c, c.ships.size() - 1, {});
    return true;
}

double sell_ship(World& w, Id id, std::size_t slot) {
    Character& c = w.characters[at(id)];
    if (c.planet == kNone || w.planets[at(c.planet)].siege != kNone || c.ships.size() < 2 || slot >= c.ships.size()) return 0;
    const double back = resale_of(w, c, slot);
    c.wealth += back;
    w.ledger.ships_bought -= back;
    w.ledger.money_sunk -= back;
    ships::lapse(w, c, c.ships[slot]);
    ships::drop_refit(w, c, slot);
    c.ships.erase(c.ships.begin() + static_cast<std::ptrdiff_t>(slot));
    return back;
}

Id free_hull(World& w, Id id) {
    Character& c = w.characters[at(id)];
    const Id bottom = bottom_hull(w, id);
    c.ships.push_back(bottom);
    ++w.ledger.free_hulls;
    return bottom;
}

double arms_price(const World& w, Id id, yards::Prices* prices) {
    const Character& c = w.characters[at(id)];
    if (c.planet == kNone) return 0;
    const Id v = ships::variant(w.map, w.planets[at(c.planet)].region, ShipClass::Fighter);
    return prices != nullptr ? ship_cost(w, c, w.map.variants[at(v)], *prices) : ship_cost(w, c, w.map.variants[at(v)]);
}

namespace {

// SYS-8: spend savings on a ship, following what has paid: more cargo or more combat; a
// governor's fleet is for fighting (MIL-20). It's bought when wealth passes spend.threshold x its cost and leaves the
// cautious reserve untouched.
void buy_ship(World& w, Id id, Observer* observer);

// What a fleet would earn a day (SYS-8, economy round): the mean, over here and the
// merchant.ship_markets known markets nearest here, of the best trip from each, counting
// the time to get there. A fleet that can't reach a market, or reaches it slowly, earns
// less there: so the Lattice's reach enters the choice, not only the next trip.
double fleet_score(const World& w, Character t, merchant::Pictures& shared) {
    t.cargo_qty = 0;
    t.cargo_good = kGoodCount;
    const Id here = t.planet;
    std::vector<std::pair<double, Id>> near;
    for (const PriceFact& f : t.facts.prices) {
        if (f.planet != here && !w.planets[at(f.planet)].pirate) near.emplace_back(w.derived.travel(here, f.planet, true), f.planet);
    }
    std::sort(near.begin(), near.end());
    near.resize(std::min(near.size(), static_cast<std::size_t>(w.config.merchant.ship_markets)));
    near.emplace_back(0, here);
    double sum = 0;
    for (const auto& [ref, start] : near) {
        const double reach = move::trip_days(w, t, here, start);
        if (start != here && !(reach < 1e9)) continue;  // no route: counted as nothing
        t.planet = start;
        const merchant::Plan p = merchant::best_trip(w, t, kNone, &shared);
        if (p.value > 0) sum += p.value / (p.days + reach);
    }
    return sum / static_cast<double>(near.size());
}

// The same with the fleet a purchase would leave it.
double trip_score(const World& w, const Character& c, const NextShip& n, merchant::Pictures& shared) {
    Character t = c;
    refit(w, t.ships, n);
    t.wealth -= n.price - n.resale;
    return fleet_score(w, t, shared);
}

// The path it's on (CHR-11). A pirate's trade is raiding (PIR-16), a sworn commander's fighting (MIL-23), a sworn scout's
// speed (INF-9). Anyone else keeps to its ships' unless the other work has paid better, and with only a shuttle the bolder
// ones go to fight.
Path path_of(const World& w, Id id) {
    const Character& c = w.characters[at(id)];
    if (contracts::sworn_scout(w, id) != kNone) return Path::Scout;
    if (c.governs != kNone || c.pirate || contracts::held(w, id, ContractKind::Service) != kNone) return Path::Warrior;
    bool cargo = false, war = false;
    for (Id v : c.ships) cargo = cargo || kind_of(w.map.variants[at(v)].cls).cargo > 0, war = war || kind_of(w.map.variants[at(v)].cls).war > 0;
    if (war && !cargo) return c.earned_cargo > c.earned_combat ? Path::Merchant : Path::Warrior;
    if (c.earned_combat > c.earned_cargo) return Path::Warrior;
    return !cargo && c.risk >= 1 - w.config.chars.warriors ? Path::Warrior : Path::Merchant;
}

void buy_ship(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    // A planet under siege sells no ships (and gives no free hull) until it ends.
    if (c.planet == kNone || w.planets[at(c.planet)].siege != kNone) return;
    const Path path = path_of(w, id);
    const double threshold = w.config.spend.threshold_base - w.config.spend.threshold_risk * c.risk;
    if (c.ships.empty()) {
        // A lost fleet is rebuilt from the insurance and savings (CHR-16, CHR-21): the best ship of the work it did, short
        // of a capital ship, that it can afford with a margin, else the first of them, else the bottom rung. Any ship
        // beats none, and the bottom rung is to be had anywhere (WLD-17).
        const Id bottom = bottom_hull(w, id);
        const bool scout = scouts(w, id, path);
        std::vector<ShipClass> ladder = {ShipClass::HeavyFreighter, ShipClass::Freighter, ShipClass::LatticeShuttle};
        if (path != Path::Merchant) ladder = scout ? std::vector{ShipClass::AdvancedScout, ShipClass::Scout} : std::vector{ShipClass::Gunboat, ShipClass::Fighter};
        if (path == Path::Warrior) ladder.insert(ladder.begin(), ShipClass::Warship);
        Id pick = kNone;
        const auto here = [&](ShipClass k) { return for_sale(w, c, k); };  // MIL-34
        for (ShipClass k : ladder) {
            const Id v = here(k);
            if (v != kNone && pick == kNone && c.wealth >= threshold * ship_cost(w, c, w.map.variants[at(v)])) pick = v;
        }
        for (const Id v : {here(ladder.back()), bottom}) {
            if (v != kNone && pick == kNone && c.wealth >= ship_cost(w, c, w.map.variants[at(v)])) pick = v;
        }
        if (pick == kNone) {
            // Ruined: it starts over at the bottom (CHR-16). Nobody bought the ship, so it carries no insurance.
            c.ships.push_back(bottom);
            ++w.ledger.free_hulls;
            if (observer) observer->log(w.now, "ship.free", id, std::to_string(c.wealth));
            return;
        }
        pay_for(w, c, pick, 0);
        c.ships.push_back(pick);
        if (observer) observer->log(w.now, "ship.rebuilt", id, "class " + std::to_string(static_cast<int>(w.map.variants[at(pick)].cls)));
        return;
    }
    const auto affords = [&](const NextShip& s) {
        return s.pick != kNone && c.wealth >= threshold * s.price && c.wealth - (s.price - s.resale) >= reserve(w, c);
    };
    const bool due = c.weighed == kNever || w.now - c.weighed >= static_cast<Time>(w.config.merchant.weigh_days * kDay);
    if (path == Path::Merchant && !due) return;
    yards::Prices prices(w);
    NextShip n = next_ship(w, id, path, true, &prices);
    if (path == Path::Merchant) {
        // It weighs a freighter and a hauler by the best trips each fleet could make from here (TRD-18, economy round),
        // against keeping what it has. Having kept it, it weighs again only after merchant.weigh_days: the world it
        // weighed in has barely moved.
        const NextShip h = next_ship(w, id, path, false, &prices);
        if (!affords(n) && !affords(h)) return;
        merchant::Pictures shared;  // one weighing sees one world: each market pictured once
        double best = fleet_score(w, c, shared);
        NextShip pick;
        for (const NextShip& s : {n, h}) {
            if (!affords(s)) continue;
            const double score = trip_score(w, c, s, shared);
            if (score > best) best = score, pick = s;
        }
        n = pick;
        if (n.pick == kNone) c.weighed = w.now;
    }
    if (!affords(n)) return;
    take(w, c, n);
    if (observer) observer->log(w.now, "ship.bought", id, "class " + std::to_string(static_cast<int>(w.map.variants[at(n.pick)].cls)) + " fleet " + std::to_string(c.ships.size()));
}

// Whether its savings run to a ship to fight in here: any at all if it has none, else the next one.
bool buys_gunboat(const World& w, Id id) {
    const Character& c = w.characters[at(id)];
    if (w.planets[at(c.planet)].siege != kNone) return false;
    if (c.ships.empty()) return c.wealth >= arms_price(w, id);
    const NextShip n = next_ship(w, id, Path::Warrior);
    const double threshold = w.config.spend.threshold_base - w.config.spend.threshold_risk * c.risk;
    return n.pick != kNone && c.wealth >= threshold * n.price && c.wealth - (n.price - n.resale) >= reserve(w, c);
}

// PIR-18: a beaten pirate, one with less than the fleet it's known by, has it rebuilt at a
// pirate planet a ship at a time, pirate.refit_days each and paid for when it's ordered: by its
// haven while that can, else from its own loot. It stays there meanwhile. With no ship and no one
// to pay for one it gives piracy up (PIR-24). True while it waits, or once it has given up: it
// has nothing else to do now.
bool rebuild(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    const auto wait = [&](Time until) {
        c.refit_at = until;
        c.activity = contracts::held(w, id, ContractKind::Service) != kNone ? Activity::Serving : Activity::Idle;
        wake(w, id, until);
        return true;
    };
    const Planet& yard = w.planets[at(c.planet)];
    if (yard.pirate) {
        if (c.refit_at != kNever && w.now < c.refit_at) return wait(c.refit_at);
        if (c.building != kNone) c.ships.push_back(c.building);
        c.building = kNone;
        c.refit_at = kNever;
        pirates::remember_fleet(w, id);
        pirates::settle(w, id);
        const Time ready = w.now + std::max<Time>(kHour, static_cast<Time>(w.config.pirate.refit_days * kDay));
        if (pirates::beaten(w, c)) {
            if (const Id v = pirates::refit(w, id, observer); v != kNone) {
                c.building = v;
                return wait(ready);
            }
            if (buys_gunboat(w, id)) {
                const std::vector<Id> had = c.ships;
                buy_ship(w, id, observer);
                // What it bought is in the yard till then, and it flies nothing new meanwhile.
                for (auto v = c.ships.begin(); v != c.ships.end(); ++v) {
                    if (std::count(c.ships.begin(), c.ships.end(), *v) <= std::count(had.begin(), had.end(), *v)) continue;
                    c.building = *v;
                    c.ships.erase(v);
                    break;
                }
                return wait(ready);
            }
        }
        if (c.ships.empty() && yard.siege != kNone) return wait(ready);  // nothing gets in or out
    }
    c.building = kNone;  // a yard lost to the law keeps what it was building
    c.refit_at = kNever;
    if (!c.ships.empty()) return false;
    pirates::give_up(w, id, observer);
    return true;
}

// Buys the next ship if it can. A pirate is known by the fleet it ends up with (PIR-18), and a
// beaten one rebuilds first. True if it has nothing else to do now: see rebuild.
bool maybe_buy_ship(World& w, Id id, Observer* observer) {
    const Character& c = w.characters[at(id)];
    if (c.pirate && c.governs == kNone && c.planet != kNone && (c.refit_at != kNever || pirates::beaten(w, c))) {
        return rebuild(w, id, observer);
    }
    buy_ship(w, id, observer);
    pirates::remember_fleet(w, id);
    return false;
}

}  // namespace

void shop(World& w, Id id, Observer* observer) { maybe_buy_ship(w, id, observer); }

namespace {

void sell(World& w, Character& c, std::vector<Id>::iterator it) {
    const double value = w.map.variants[at(*it)].price * w.config.ship.resale;
    c.wealth += value;
    w.ledger.ships_bought -= value;
    w.ledger.money_sunk -= value;
    ships::lapse(w, c, *it);
    c.ships.erase(it);
}

// Unable to pay its way for char.broke_days (ECO-19): it sells a ship, the smallest first.
// Down to its last hull, it's bankrupt (CHR-16): the hull is sold unless it's already the
// bottom rung's, and it starts over on the bottom rung.
void go_broke(World& w, Id id) {
    Character& c = w.characters[at(id)];
    c.broke_since = kNever;
    if (c.ships.size() > 1) {
        sell(w, c, std::min_element(c.ships.begin(), c.ships.end(), [&](Id a, Id b) {
                 return w.map.variants[at(a)].price < w.map.variants[at(b)].price;
             }));
        return;
    }
    const Id bottom = bottom_hull(w, id);
    // Swapped for the bottom rung's if that's cheaper.
    if (!c.ships.empty() && w.map.variants[at(c.ships[0])].price > w.map.variants[at(bottom)].price) {
        sell(w, c, c.ships.begin());
        c.ships.push_back(bottom);
        ++w.ledger.free_hulls;
    }
    ++w.ledger.bankruptcies;
    if (c.bankruptcies++ == 0) ++w.ledger.bankrupt_chars;
}

// Short past char.broke_days (PIR-4, CHR-16), at a planet.
bool broke_due(const World& w, const Character& c) {
    return c.broke_since != kNever && w.now - c.broke_since >= w.config.chars.broke_days * kDay &&
           c.activity != Activity::Renouncing && c.planet != kNone;
}

// PIR-4: a commander who knows a pirate planet may head there, weighed once a broke
// spell; else it sells ships. Either way the spell ends: go_broke leaves it solvent or
// bankrupt (CHR-16). True if it set off to turn pirate.
bool settle_broke(World& w, Id id) {
    Character& c = w.characters[at(id)];
    if (c.pirate && c.governs == kNone) {
        // A pirate's fleet is made up (PIR-18), so it isn't sold.
        c.broke_since = kNever;
        return false;
    }
    if (pirates::try_turn(w, id, nullptr)) return true;
    go_broke(w, id);
    return false;
}

// PIR-17: worth is credits and fleet. A new peak is remembered; a fall of pirate.fall
// from a peak of at least pirate.fall_min is weighed once, at a planet with a ship, and
// what's left becomes the new peak to fall from. True if it set off to turn pirate.
bool weigh_fall(World& w, Id id, double fleet_value) {
    Character& c = w.characters[at(id)];
    if (c.pirate || c.governs != kNone || c.activity == Activity::Renouncing) return false;
    const auto& cfg = w.config.pirate;
    const double worth = c.wealth + fleet_value;
    c.peak_worth = std::max(c.peak_worth, worth);
    if (c.peak_worth < cfg.fall_min || worth > (1 - cfg.fall) * c.peak_worth) return false;
    if (c.planet == kNone || c.ships.empty()) return false;  // weighed once it has landed and has a hull
    const bool went = pirates::try_fall(w, id, nullptr);
    c.peak_worth = std::max(0.0, worth);
    return went;
}

}  // namespace

Id spawn(World& w, Id planet) {
    const Id id = add(w, planet);
    // Born into a faction (REL-5): standing enough for its courier work, the way in (MSN-2).
    if (!w.planets[at(planet)].pirate) {
        const Id root = fealty::root_of(w, planet);
        if (root >= 0) opinion::seed(w, w.planets[at(root)].governor, id, w.config.chars.start_standing);
    }
    Character& c = w.characters[at(id)];
    c.wealth = w.config.chars.start_wealth;
    w.ledger.money_spawned += c.wealth;
    c.ships.push_back(ships::variant(w.map, c.culture, ShipClass::Shuttle));
    wake(w, id, w.now);
    return id;
}

namespace {

// A seeded character's ship: its culture's own for the place of one of the Authority's, where it has one (MIL-34).
Id own(const World& w, const Character& c, ShipClass cls) { return ships::variant(w.map, c.culture, ships::local(w, c.culture, cls, c.risk < 0.5)); }

}  // namespace

Id spawn_ruler(World& w, Id planet) {
    const Id id = add(w, planet);
    Character& c = w.characters[at(id)];
    c.wealth = w.config.chars.start_wealth;
    w.ledger.money_spawned += c.wealth;
    c.ships.push_back(own(w, c, ShipClass::Warship));  // MIL-20
    ships::insure(w, c, c.ships.back());  // seeded ships are insured (CHR-21)
    return id;
}

void populate(World& w) {
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) roles::seat(w, p, spawn_ruler(w, p), nullptr);
    // Those with vassals have a capital ship.
    for (const Planet& p : w.planets) {
        if (p.liege == kNone) continue;
        Character& c = w.characters[at(w.planets[at(p.liege)].governor)];
        const Id big = own(w, c, ShipClass::Capital);
        if (c.ships[0] == big) continue;
        c.ships = {big};
        c.cover = 0;
        ships::insure(w, c, big);
    }
    // Commanders sworn to each governor, with combat power in proportion to the planet's
    // income (GEN-9): one ship each, a gunboat or now and then a warship.
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        const Planet& planet = w.planets[at(p)];
        const double target = w.config.gen.commanders_per_income * planet.income_avg * static_cast<double>(w.config.time.payment_days);
        double power = 0;
        while (power < target && static_cast<std::int64_t>(w.characters.size()) < w.config.chars.target) {
            const Id id = spawn(w, p);
            Character& c = w.characters[at(id)];
            c.ships = {own(w, c, w.rng[Stream::Characters].chance(w.config.gen.commander_warships) ? ShipClass::Warship : ShipClass::Gunboat)};
            c.cover = 0;
            ships::insure(w, c, c.ships.back());  // CHR-21
            const ships::Fleet f = ships::fleet(w, c);
            power += f.combat;
            contracts::sign(w, ContractKind::Service, planet.governor, id, w.config.hire.stipend_per_power * f.combat,
                            w.config.time.payment_days * kDay);
        }
    }
    pirates::seed(w);  // the starting pirate planets and their crews (GEN-8, GEN-9)
    std::vector<double> weights;
    for (const Planet& p : w.planets) weights.push_back(p.pirate ? 0 : p.population);
    Rng& rng = w.rng[Stream::Characters];
    const auto& gen = w.config.gen;
    const std::vector<double> classes(gen.established_class.begin(), gen.established_class.end());
    while (static_cast<std::int64_t>(w.characters.size()) < w.config.chars.target) {
        const Id id = spawn(w, static_cast<Id>(rng.weighted(weights)));
        if (gen.established <= 0 || !rng.chance(gen.established)) continue;
        // It's been at it for years: a merchant may have as many of its ship as it's allowed (SYS-8).
        Character& c = w.characters[at(id)];
        const auto cls = static_cast<ShipClass>(rng.weighted(classes));
        const int most = std::max<int>(1, kind_of(cls).cargo);
        c.ships.assign(static_cast<std::size_t>(1 + rng.uniform_int(0, most - 1)), own(w, c, cls));
        c.cover = 0;
        for (const Id v : c.ships) ships::insure(w, c, v);  // CHR-21
        const double kept = reserve(w, c);
        c.wealth += kept;
        w.ledger.money_spawned += kept;
    }
}

Id faction_of(const World& w, const Character& c) {
    if (c.pirate) return kPirates;
    if (c.governs != kNone) return fealty::root_of(w, c.governs);
    if (c.army != kNone) return fealty::root_of(w, w.armies[at(c.army)].home);  // whose flag it sails under (MIL-28)
    for (Id k : c.contracts) {
        const Contract& ct = w.contracts[at(k)];
        if (!ct.alive) continue;
        // One-job contracts don't make a member, but a hired patrol fights for whoever hired
        // it while on the job (WLD-9, alarm round), and a hired border scout is a vessel of
        // its employer's faction while on its sweep (INF-9, sweep round): its employer's
        // enemies are its own.
        const bool fights = ct.mission != kNone && ((ct.kind == ContractKind::Security && !w.missions[at(ct.mission)].authority) ||
                                                    (ct.kind == ContractKind::Scout && missions::border_scout(w.missions[at(ct.mission)])));
        if (ct.period == 0 && !fights) continue;
        if (ct.kind == ContractKind::Spy) continue;  // nor does a secret one, to anyone looking (SYS-17)
        const Character& employer = w.characters[at(ct.employer)];
        if (&employer == &c || employer.governs == kNone) continue;
        return fealty::root_of(w, employer.governs);
    }
    return kNone;
}

double reserve(const World& w, const Character& c) {
    return w.config.spend.reserve_months * (1 - c.risk) * ships::fleet(w, c).run_cost * static_cast<double>(w.config.time.payment_days);
}

// MIL-4: the munitions a battle used are refilled at the first planet that isn't hostile,
// as parts from its stock, paid to it; what it lacks is rushed in (money round).
void refill(World& w, Id id) {
    Character& c = w.characters[at(id)];
    if (c.munitions <= 0 || c.planet == kNone) return;
    const Planet& p = w.planets[at(c.planet)];
    const Id faction = faction_of(w, c);
    if (p.pirate != c.pirate || (faction != kNone && !c.pirate && diplomacy::at_war(w, faction, fealty::root_of(w, c.planet)))) return;
    // A pirate's fleet is made up (PIR-18): its haven rearms it free.
    if (c.pirate) {
        c.munitions = 0;
        return;
    }
    const double parts = parts_in(w.config, c.munitions), cost = yards::order(w, c.planet, parts).cost;
    const double share = cost > 0 ? std::clamp(c.wealth / cost, 0.0, 1.0) : 1;  // what it can pay for (ECO-19)
    w.ledger.munitions += buy_parts(w, c, share * parts);
    c.munitions = share >= 1 ? 0 : (1 - share) * c.munitions;
}

void earn(Character& c, double amount, bool combat_work) {
    c.wealth += amount;
    (combat_work ? c.earned_combat : c.earned_cargo) += amount;
    if (!combat_work && amount > 0) c.career_cargo += amount;
}

void top_up(World& w, Id id, double amount, bool combat_work) {
    if (!is_player(w, id) || amount <= 0) return;
    const double more = (w.config.player.pay - 1) * amount;
    earn(w.characters[at(id)], more, combat_work);
    w.ledger.free_money += more;
}

void earn_pay(World& w, Id id, double amount, bool combat_work) {
    earn(w.characters[at(id)], amount, combat_work);
    top_up(w, id, amount, combat_work);
}

void daily(World& w, Observer*) {
    const auto& cfg = w.config;
    const double decay = 1.0 / static_cast<double>(cfg.time.payment_days);
    std::int64_t alive = 0;
    for (Id id = 0; id < static_cast<Id>(w.characters.size()); ++id) {
        Character& c = w.characters[at(id)];
        if (!c.alive) continue;
        ++alive;
        // SYS-21; suspended on the way to turn pirate (PIR-4); a pirate's fleet runs free (PIR-18).
        ships::Fleet fl = ships::fleet(w, c);
        if (is_player(w, id) && !c.ships.empty()) {
            // MIL-40: the ship the player flies costs nothing by the day. Its weapons wear, and a port sees to them for a fee.
            const ShipVariant& flown = w.map.variants[at(c.ships[0])];
            fl.run_cost = std::max(0.0, fl.run_cost - ships::upkeep(cfg, flown));
            fl.value -= flown.price;
        }
        const double cost = c.activity == Activity::Renouncing || c.pirate ? 0 : fl.run_cost;
        const double paid = pay(c, cost);  // what it can (ECO-19)
        w.ledger.running_costs += paid;
        w.ledger.upkeep_unpaid += cost - paid;
        if (trading(c)) w.ledger.m_upkeep += paid;
        // SYS-21: maintenance is bought from the planet the fleet is at, or last landed at.
        const Id port = c.planet != kNone ? c.planet : c.last_planet;
        const double upkeep = cfg.fleet.upkeep_to_port && port != kNone && cost > 0 ? fl.value * cfg.fleet.maintenance / 365 * paid / cost : 0;
        if (upkeep > 0) {
            // Its people do the work, and pay the levy on it (ECO-18).
            Planet& yard = w.planets[at(port)];
            const double levy = yard.levy_rate * upkeep;
            yard.citizens += upkeep - levy;
            market::receive(yard, levy);
            w.ledger.levy += levy;
        }
        w.ledger.money_sunk += paid - upkeep;
        c.earned_cargo -= c.earned_cargo * decay;
        c.earned_combat -= c.earned_combat * decay;
        c.escort_worth -= c.escort_worth * decay;
        escorts::daily(w, id);  // a guard on retainer is paid (TRD-19)
        if (is_player(w, id)) continue;  // what it does about its money is its own affair (CHR-17)
        if (paid >= cost - 1e-9) {
            c.broke_since = kNever;
        } else if (c.broke_since == kNever) {
            c.broke_since = w.now;
        } else if (broke_due(w, c)) {
            if (settle_broke(w, id)) continue;  // also weighed at landing, so the always-moving don't slip it
        }
        weigh_fall(w, id, fl.value);
    }

    // SYS-18: top the population up, at lawful planets weighted by population.
    std::vector<double> weights;
    for (const Planet& p : w.planets) weights.push_back(p.pirate ? 0 : p.population);  // at lawful planets
    Rng& rng = w.rng[Stream::Characters];
    for (std::int64_t i = 0; i < cfg.chars.spawn_per_day && alive < cfg.chars.target; ++i, ++alive) {
        spawn(w, static_cast<Id>(rng.weighted(weights)));
    }
}

void wake(World& w, Id id, Time when) {
    Character& c = w.characters[at(id)];
    ++c.wake_seq;
    w.events.push({.time = std::max(when, w.now), .kind = EventKind::CharDecide, .record = id, .a = c.wake_seq});
}

namespace {

// Called to an army: go to the muster point and join (MIL-9).
void join_army(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    const Army& a = w.armies[at(c.army)];
    if (a.alive && a.action == ArmyAction::Muster && c.planet != armies::gathers_at(a)) {
        if (c.governs == c.planet) roles::handover(w, c.governs);  // the steward runs things meanwhile
        if (!move::travel_to(w, id, armies::gathers_at(a))) armies::member_arrived(w, id, observer);
        return;
    }
    armies::member_arrived(w, id, observer);
}

// A governor stays at its planet unless it sails with an army (MIL-20).
void govern(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    if (c.army != kNone) {
        join_army(w, id, observer);
        return;
    }
    if (c.planet != c.governs) {
        c.activity = Activity::Idle;
        if (!move::travel_to(w, id, c.governs)) wake(w, id, w.now + kDay);
        return;
    }
    c.activity = Activity::Governing;
    roles::handover(w, c.governs);
    if (armadas::campaign(w, id, 0, observer)) return;  // MIL-28
    maybe_buy_ship(w, id, observer);  // a governor rebuilds its own fleet too (MIL-20, CHR-16)
}

}  // namespace

namespace {

// TRD-4: where a character with nothing to do goes to look: a lawful planet within
// merchant.wander_days of it by its own travel time, not at war with its faction,
// weighted by population.
Id wander_target(World& w, Id id) {
    const Character& c = w.characters[at(id)];
    const Id own = faction_of(w, c);
    std::vector<Id> near;
    std::vector<double> weights;
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        const Planet& p = w.planets[at(q)];
        if (q == c.planet || p.pirate || p.siege != kNone) continue;
        if (move::ref_days(w, c, c.planet, q) > w.config.merchant.wander_days) continue;
        if (own != kNone && diplomacy::at_war(w, own, fealty::root_of(w, q))) continue;
        near.push_back(q);
        weights.push_back(p.population);
    }
    if (near.empty()) return kNone;
    return near[w.rng[Stream::Characters].weighted(weights)];
}

}  // namespace

void decide(World& w, Id id, std::uint32_t seq, Observer* observer) {
    Character& c = w.characters[at(id)];
    if (seq != c.wake_seq || !c.alive || c.planet == kNone || is_player(w, id)) return;
    refill(w, id);
    if (c.governs != kNone) {
        govern(w, id, observer);
        return;
    }
    if (c.stewards != kNone) {
        roles::steward_decide(w, id, observer);
        return;
    }
    if (c.activity == Activity::Trading) {
        merchant::at_stop(w, id, observer);
        return;
    }
    if (c.activity == Activity::Mission || c.activity == Activity::Escorting || c.activity == Activity::Patrolling ||
        c.activity == Activity::Raiding || c.activity == Activity::Renouncing) {
        return;  // arrivals drive these
    }
    if (c.army != kNone) {
        join_army(w, id, observer);
        return;
    }
    // A sworn commander serves at its governor's planet (MIL-2): the governor sets the
    // objective, which in peacetime is the defence of home.
    // A sworn scout too, between sweeps (INF-9, sweep round).
    Id service = contracts::held(w, id, ContractKind::Service);
    if (service == kNone) service = contracts::sworn_scout(w, id);
    if (service != kNone) {
        const Id home = w.characters[at(w.contracts[at(service)].employer)].governs;
        // War work it's heard of, or its own armada, before it spends on ships (MIL-28).
        if (c.planet == home && armadas::campaign(w, id, 0, observer)) return;
        if (maybe_buy_ship(w, id, observer)) return;
        if (c.planet != home && move::travel_to(w, id, home)) {
            c.activity = Activity::Idle;
            return;
        }
        c.activity = Activity::Serving;
        wake(w, id, w.now + 7 * kDay);
        return;
    }
    if (c.activity == Activity::Serving) c.activity = Activity::Idle;

    if (maybe_buy_ship(w, id, observer)) return;
    if (c.ships.empty()) {
        // No hull, and none to be had here yet (a siege): it waits (CHR-16).
        c.activity = Activity::Idle;
        wake(w, id, w.now + kDay);
        return;
    }
    // A pirate run it agreed to on contact (PIR-13), once its hold is empty.
    if (c.offer != kNone) {
        const Mission& run = w.missions[at(c.offer)];
        if (run.state != MissionState::Open) {
            c.offer = kNone;
        } else if (smuggling::qualifies(w, id, run)) {
            smuggling::take(w, id, c.offer, observer);
            if (c.mission != kNone) return;
        }
    }
    merchant::consider_salary(w, id, observer);

    // Fit and pay (CHR-10): the best mission on this board against the best trade.
    const missions::Offer offer = missions::best_offer(w, id);
    if (c.cargo_qty > 0 && !c.pirate && c.battle == kNone) merchant::sell_here(w, id);  // what the market had no cash for (ECO-17)
    const merchant::Plan plan = merchant::choose_trip(w, c, merchant::employer_root(w, id));
    const double trade = plan.score;
    if (!c.pirate && c.cargo_qty <= 0 && armadas::campaign(w, id, std::max({0.0, trade, offer.score}), observer)) return;  // MIL-28
    if (offer.mission != kNone && offer.score > 0 && (offer.score >= trade || c.pirate)) {
        missions::take(w, id, offer.mission, observer);
        return;
    }
    // A pirate's work is raiding (PIR-16): a mission if there is one, then its hold sold,
    // then out on its own until it's destroyed.
    if (c.pirate && !(c.cargo_qty > 0 && plan.value > 0)) {
        if (!pirates::freelance(w, id, observer)) wake(w, id, w.now + kDay);
        return;
    }
    if (plan.score >= w.config.merchant.min_score || (c.cargo_qty > 0 && plan.value > 0)) {
        merchant::start(w, id, plan, observer);
        return;
    }
    // Nothing worth doing here: look at another market (TRD-4), if it can afford to. The
    // bottom rung (one shuttle) keeps no reserve, since idling costs it as much as
    // looking for work does (CHR-16), but it looks only with money to trade with, and
    // pays its fuel from it: broke, it waits for an errand (MSN-14), the paid way to look.
    const Id target = merchant::explore_target(w, c);
    const bool bottom_rung = c.ships.size() == 1 && shuttle(w.map.variants[at(c.ships[0])].cls);
    const double explore_fuel = target != kNone ? move::fuel_cost(w, c, c.planet, target) : 0;
    if (target != kNone && (bottom_rung ? c.wealth > 0 && explore_fuel <= c.wealth : c.wealth - explore_fuel > reserve(w, c)) &&
        move::travel_to(w, id, target)) {
        c.activity = Activity::Exploring;
        return;
    }
    // MSN-14: the lawful bottom rung never waits long for work. After a random
    // passenger.wait_min_days to wait_max_days with nothing, its planet posts it an errand:
    // a paid passenger run to a nearby planet. It moves on paid, so it doesn't wander.
    if (bottom_rung && !c.pirate) {
        const auto& pc = w.config.passenger;
        if (c.errand_wait != c.idle_since) {
            c.errand_wait = c.idle_since;
            c.errand_at = c.idle_since + static_cast<Time>(w.rng[Stream::Characters].uniform(pc.wait_min_days, pc.wait_max_days) * kDay);
        }
        if (w.now >= c.errand_at) {
            const Id errand = missions::post_errand(w, c.planet, id, observer);
            if (errand != kNone && missions::qualifies(w, id, w.missions[at(errand)])) {
                missions::take(w, id, errand, observer);
                return;
            }
            wake(w, id, w.now + kDay);  // none to be had here (a siege, say): it looks again tomorrow
            return;
        }
        wake(w, id, std::min(c.errand_at, w.now + kDay));
        return;
    }
    // A day with nothing here and nothing stale to look at: it moves on anyway (TRD-4),
    // to a nearby planet, busier ones likelier, so long as the fuel puts it in no debt.
    // Off the Lattice the fuel is nothing, so even the indebted can go.
    if (w.now - c.idle_since >= static_cast<Time>(w.config.merchant.wander_after_days * kDay)) {
        const Id to = wander_target(w, id);
        if (to != kNone && move::fuel_cost(w, c, c.planet, to) <= std::max(0.0, c.wealth) && move::travel_to(w, id, to)) {
            c.activity = Activity::Exploring;
            ++w.ledger.wanders;
            return;
        }
    }
    wake(w, id, w.now + kDay);  // at most daily (TIM-3)
}

void scrap_prizes(World& w, Id id) {
    Character& c = w.characters[at(id)];
    if (c.planet == kNone || c.prize_hulls.empty() || c.cargo_qty > 0) return;
    for (Id hull : c.prize_hulls) {
        const auto it = std::find(c.ships.begin(), c.ships.end(), hull);
        if (it == c.ships.end() || c.ships.size() == 1) continue;  // all it has left: it keeps it
        c.ships.erase(it);
        const double qty = parts_in(w.config, w.map.variants[at(hull)].price) * w.config.ship.resale;
        const market::Fill f = market::sell(w.planets[at(c.planet)], w.config, kParts, qty, 0);
        earn(c, f.money, true);
        w.ledger.prize_scrap += f.money;
        w.ledger.produced[kParts] += f.qty;  // salvage: parts back into the world
    }
    c.prize_hulls.clear();
}

void landed(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    info::observe_market(w, c.facts, c.planet);
    pirates::observe_system(w, c.facts, c.planet);
    refill(w, id);
    scrap_prizes(w, id);  // a prize cargo ship is broken up once its cargo is sold (escape round)
    // The broke clock runs at landing too (PIR-4, CHR-16): a character that's never docked
    // at the daily tick would otherwise go unpaid for months.
    if (broke_due(w, c) && settle_broke(w, id)) return;
    if (weigh_fall(w, id, ships::fleet(w, c).value)) return;
    // INF-4: a member landing at a planet of its faction shares with the governor.
    const Id faction = faction_of(w, c);
    if (faction != kNone && fealty::root_of(w, c.planet) == faction) {
        info::share(c.facts, info::planet_facts(w, c.planet));
        threats::check(w, c.planet, observer);
    }
    board::landed(w, id);  // the Authority's carriers report what they've seen (MSN-7)
    if (c.governs == c.planet) roles::handover(w, c.planet);  // home: it and the steward share (SYS-22)
    // Lawful markets inspect (INF-14).
    suspicion::on_landing(w, id, observer);
    switch (c.activity) {
        case Activity::Mission:
            if (c.mission != kNone && (w.missions[at(c.mission)].kind == MissionKind::Smuggle ||
                                       w.missions[at(c.mission)].kind == MissionKind::LegalGoods)) {
                smuggling::landed(w, id, observer);
                return;
            }
            missions::arrived(w, id, observer);
            return;
        case Activity::Patrolling:
            missions::arrived(w, id, observer);
            return;
        case Activity::Raiding:
            raids::home(w, id, observer);
            return;
        case Activity::Renouncing:
            pirates::renounce(w, id, observer);
            return;
        case Activity::Trading:
            wake(w, id, w.now + static_cast<Time>(w.config.merchant.dock_hours * kHour));  // TRD-12: loading takes time
            return;
        case Activity::Army:
        case Activity::Stewarding:
            wake(w, id, w.now);
            return;
        default:
            c.activity = Activity::Idle;
            c.idle_since = w.now;
            wake(w, id, w.now);
            return;
    }
}

void detected(World& w, Id a, Id b) {
    ++w.ledger.detections;
    Character& ca = w.characters[at(a)];
    Character& cb = w.characters[at(b)];
    const Id fa = faction_of(w, ca);
    if (fa == kNone || fa != faction_of(w, cb)) return;
    const Time cooldown = static_cast<Time>(w.config.space.meet_cooldown_hours * kHour);
    if (w.now - ca.last_meet < cooldown || w.now - cb.last_meet < cooldown) return;
    info::share(ca.facts, cb.facts);  // SYS-15: members who meet in open space share
    ca.last_meet = cb.last_meet = w.now;
    ++w.ledger.meetings_shared;
}

}  // namespace lattice::chars
