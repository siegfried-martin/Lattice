#include "pirates/pirates.hpp"

#include <algorithm>
#include <cmath>
#include <limits>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/missions.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "economy/economy.hpp"
#include "economy/events.hpp"
#include "politics/authority.hpp"
#include "politics/roles.hpp"
#include "info/facts.hpp"
#include "lattice/happiness.hpp"
#include "politics/opinion.hpp"
#include "lattice/market.hpp"
#include "politics/budget.hpp"
#include "politics/fealty.hpp"
#include "war/diplomacy.hpp"

namespace lattice::pirates {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

bool by_planet(const PirateFact& f, Id p) { return f.planet < p; }

// Raid targets from a pirate planet: lawful planets within pirate.range_days of open
// space, weighted by population (a stand-in for believed traffic, SYS-16), or with
// pirate.rich_targets by income, so rich trade draws them.
void raid_targets(const World& w, Id planet, std::vector<Id>& targets, std::vector<double>& weights) {
    const Planet& p = w.planets[at(planet)];
    const double reach = w.config.pirate.range_days * w.config.travel.space_speed;
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        const Planet& t = w.planets[at(q)];
        if (t.pirate || std::hypot(t.x - p.x, t.y - p.y) > reach) continue;
        targets.push_back(q);
        // Rich trade draws pirates (wealth round): what the planet takes in, or its people.
        weights.push_back(w.config.pirate.rich_targets ? std::max(0.0, t.income_avg) : t.population);
    }
}

// A sworn pirate commander for a pirate planet's governor: a service contract at
// pirate.salary of the lawful stipend (PIR-5).
void hire(World& w, Id planet, Id id) {
    Character& c = w.characters[at(id)];
    c.pirate = true;
    c.haven = planet;  // home: where its pod makes for and its fleet is given back (PIR-18)
    set_relation(w, c, 100);
    contracts::sign(w, ContractKind::Service, w.planets[at(planet)].governor, id,
                    budget::stipend(w, c) * w.config.pirate.salary, w.config.time.payment_days * kDay);
    c.activity = Activity::Serving;
}

}  // namespace

void flip(World& w, Id id, Observer* observer) {
    Planet& p = w.planets[at(id)];
    if (p.pirate || authority::home(w, id)) return;  // FAC-13: the core is never the pirates'
    // Its vassals become roots, each at peace with everyone (PIR-3, MOD-5).
    for (Id v : fealty::vassals(w, id)) {
        fealty::swear(w, v, kNone);
        diplomacy::forget(w, v);
    }
    fealty::swear(w, id, kNone);
    diplomacy::forget(w, id);
    fealty::close_treasury(w, id);  // it kept the faction's money (FAC-23)
    p.pirate = true;
    // It makes contraband now, and no luxuries (PIR-3); its labour goes where its prices say.
    economy::settle_labour(w, id);
    p.tribute_rate = 0;
    // Only its defences go on being built (MIL-25).
    if (p.project > Project::Planetary) p.project = Project::None, p.project_good = kGoodCount, p.work = p.project_budget = 0;
    // The governor turns with it; those it paid lose their contracts.
    Character& gov = w.characters[at(p.governor)];
    for (Id k : std::vector<Id>(gov.contracts)) {
        if (w.contracts[at(k)].employer == p.governor) contracts::end(w, k);
    }
    gov.pirate = true;
    set_relation(w, gov, 100);
    for (Id m : std::vector<Id>(p.missions)) missions::lapse(w, m, observer);  // its old jobs lapse
    // Its neighbours see it happen; the rest hear by courier and sharing (MOD-8).
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        const Planet& n = w.planets[at(q)];
        if (n.governor != kNone && q != id && w.derived.travel(q, id) <= w.config.dip.neighbour_days) {
            observe(w, w.characters[at(roles::in_charge(w, q))].facts, id);
        }
    }
    ++w.ledger.flips;
    if (observer) observer->log(w.now, "planet.pirate", id, "turned pirate");
}

void secede(World& w, Id id, Observer* observer) {
    Planet& p = w.planets[at(id)];
    const Id old_root = fealty::root_of(w, id);
    if (p.liege == kNone || old_root == id || authority::home(w, id)) return;
    fealty::swear(w, id, kNone);  // its vassals go with it
    diplomacy::forget(w, id);     // anything left from an earlier time as a root
    p.tribute_rate = 0;
    diplomacy::declare_war(w, old_root, id, observer);  // it won't be let go
    ++w.ledger.secessions;
    if (observer) observer->log(w.now, "planet.seceded", id, "from " + std::to_string(old_root));
}

// Whether the pirates near a planet are stronger than its own faction's planets there (ECO-13,
// enclave round), within pirate.range_days of open space.
bool pirate_country(const World& w, Id id) {
    const Planet& p = w.planets[at(id)];
    const Id root = fealty::root_of(w, id);
    const double reach = w.config.pirate.range_days * w.config.travel.space_speed;
    double pirates = 0, lawful = 0;
    for (Id q = 0; q < static_cast<Id>(w.planets.size()); ++q) {
        const Planet& o = w.planets[at(q)];
        if (q == id || std::hypot(o.x - p.x, o.y - p.y) > reach) continue;
        if (o.pirate) pirates += diplomacy::planet_power(w, q);
        else if (fealty::root_of(w, q) == root) lawful += diplomacy::planet_power(w, q);
    }
    return pirates > lawful;
}

void restore(World& w, Id id) {
    Planet& p = w.planets[at(id)];
    if (!p.pirate) return;
    p.pirate = false;
    w.ledger.destroyed[kStims] += p.stock[kStims];  // a lawful market holds none (PIR-14)
    p.stock[kStims] = 0;
    economy::settle_labour(w, id);
    ++w.ledger.recaptures;
}

void seed(World& w) {
    std::vector<Id> fringe;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (w.planets[at(p)].fringe && fealty::vassals(w, p).empty()) fringe.push_back(p);
    }
    Rng& rng = w.rng[Stream::WorldGen];
    rng.shuffle(fringe);
    auto count = std::min<std::size_t>(fringe.size(), static_cast<std::size_t>(w.config.gen.pirate_planets));
    if (w.config.gen.enclaves > 0) {  // the enclaves, and no one else (WLD-23)
        std::erase_if(fringe, [&](Id p) { return w.map.systems[at(w.planets[at(p)].system)].site != Site::Enclave; });
        count = fringe.size();
    }
    for (std::size_t i = 0; i < count; ++i) {
        const Id p = fringe[i];
        flip(w, p, nullptr);
        w.ledger.flips = 0;  // starting conditions, not events
        // Its ruler was given its culture's ship before the planet was the pirates': they start in the Authority's for the same place (MIL-34).
        Character& ruler = w.characters[at(w.planets[at(p)].governor)];
        for (Id& v : ruler.ships) {
            const ShipClass cls = w.map.variants[at(v)].cls;
            if (kind_of(cls).culture == ShipCulture::Common) continue;
            ships::lapse(w, ruler, v);
            v = ships::variant(w.map, ruler.culture, like(cls));
            ships::insure(w, ruler, v);
        }
        for (std::int64_t k = 0; k < w.config.pirate.commanders; ++k) {
            const Id id = chars::spawn(w, p);
            Character& c = w.characters[at(id)];
            c.ships = {ships::variant(w.map, c.culture, ShipClass::Gunboat)};
            ships::insure(w, c, c.ships.back());  // seeded ships are insured (CHR-21)
            hire(w, p, id);
            remember_fleet(w, id);
        }
    }
}

double relation(const World& w, const Character& c) {
    const auto& r = w.config.pirel;
    const double weeks = static_cast<double>(w.now - c.pirate_relation_at) / static_cast<double>(7 * kDay);
    return r.rest + (c.pirate_relation - r.rest) * std::pow(1 - r.fade, std::max(0.0, weeks));
}

void set_relation(World& w, Character& c, double value) {
    c.pirate_relation = std::clamp(value, -100.0, 100.0);
    c.pirate_relation_at = w.now;
}

bool spares(const World& w, const Character& c) {
    if (w.now < c.tribute_until) return true;  // PIR-25
    if (relation(w, c) >= 0 || (c.cargo_good == kStims && c.cargo_qty > 0)) return true;
    if (std::any_of(c.trip.begin(), c.trip.end(), [&](const TripStop& s) { return w.planets[at(s.planet)].pirate; })) return true;
    if (c.mission == kNone) return false;
    const MissionKind k = w.missions[at(c.mission)].kind;
    return k == MissionKind::Smuggle || k == MissionKind::LegalGoods;
}

bool attacks(const World& w, const Character& pirate, const Character& other) {
    if (!pirate.pirate || other.pirate || spares(w, other)) return false;
    const double odds = w.config.pirate.attack_odds;
    if (odds <= 0) return true;
    // PIR-16: it picks prey it can beat, the quarry and its escort together (TRD-8).
    const Character& lead = other.escorting != kNone ? w.characters[at(other.escorting)] : other;
    double theirs = ships::fleet(w, lead).combat;
    if (lead.escort != kNone) theirs += ships::fleet(w, w.characters[at(lead.escort)]).combat;
    return ships::fleet(w, pirate).combat >= odds * theirs;
}

Tribute tribute(const World& w, const Character& c) {
    const auto& p = w.config.pirate;
    if (p.tribute_days <= 0 || c.pirate || c.ships.empty()) return {};
    const bool loaded = c.cargo_qty > 0 && c.cargo_good != kGoodCount;
    const double unit = loaded ? w.config.goods[c.cargo_good].base_price : 0;
    double price = 0;
    for (Id v : c.ships) price += w.map.variants[at(v)].price;
    Tribute t{.fee = std::ceil((p.tribute_cargo * c.cargo_qty * unit + p.tribute_ships * price) / 10) * 10};
    t.cash = std::min(t.fee, std::max(0.0, std::floor(c.wealth)));
    if (t.cash < t.fee) {
        // Cargo it carries for someone else isn't its to give.
        const MissionKind kind = c.mission != kNone ? w.missions[at(c.mission)].kind : MissionKind::Courier;
        if (!loaded || unit <= 0 || kind == MissionKind::Haul || kind == MissionKind::Supply || kind == MissionKind::Charter) return {};
        t.tons = (t.fee - t.cash) / unit;
        if (t.tons > c.cargo_qty) return {};
    }
    return t;
}

bool would_pay(const World& w, const Character& c, double chance) {
    const Tribute t = tribute(w, c);
    if (t.fee <= 0) return false;
    double stake = c.cargo_cost - c.cover;
    for (Id v : c.ships) stake += w.map.variants[at(v)].price;
    return t.fee * (0.5 + c.risk) < chance * stake;
}

void pay_tribute(World& w, Id id, Id pirate, Observer* observer) {
    Character& c = w.characters[at(id)];
    const Tribute t = tribute(w, c);
    if (t.fee <= 0) return;
    const auto [x, y] = move::position(w, c);
    Id haven = kNone;
    if (pirate == kNone) {
        double best = w.config.pirate.range_days * w.config.travel.space_speed;
        for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
            const double d = std::hypot(w.planets[at(p)].x - x, w.planets[at(p)].y - y);
            if (w.planets[at(p)].pirate && d <= best) best = d, haven = p;
        }
    }
    c.wealth -= t.cash;
    if (pirate != kNone) w.characters[at(pirate)].wealth += t.cash;
    else if (haven != kNone) market::receive(w.planets[at(haven)], t.cash);
    else w.ledger.money_sunk += t.cash;
    if (t.tons > 0) {
        const Good g = c.cargo_good;
        c.cargo_cost *= 1 - t.tons / c.cargo_qty;
        c.cargo_qty -= t.tons;
        double taken = 0;
        if (pirate != kNone) {
            Character& a = w.characters[at(pirate)];
            if (a.cargo_qty <= 0 || a.cargo_good == g) {
                taken = std::clamp(ships::fleet(w, a).cargo - a.cargo_qty, 0.0, t.tons);
                if (taken > 0) a.cargo_good = g, a.cargo_qty += taken, w.ledger.loot += taken;
            }
        } else if (haven != kNone) {
            taken = t.tons;
            w.planets[at(haven)].stock[g] += taken, w.ledger.ambush_loot += taken;
        }
        w.ledger.destroyed[g] += t.tons - taken;
        if (c.cargo_qty <= 1e-9) c.cargo_qty = 0, c.cargo_cost = 0, c.cargo_good = kGoodCount;
    }
    c.tribute_until = w.now + static_cast<Time>(w.config.pirate.tribute_days * kDay);
    ++w.ledger.tributes;
    w.ledger.tribute_paid += t.fee;
    if (observer) observer->log(w.now, "pirate.tribute", id, std::to_string(std::llround(t.fee)) + " to " + std::to_string(pirate));
}

double uncovered_days(const World& w, const Character& c, double days) {
    return std::max(0.0, days - std::max(0.0, static_cast<double>(c.tribute_until - w.now) / kDay));
}

double weeks_of_tribute(const World& w, const Character& c, double days) {
    const auto& p = w.config.pirate;
    if (p.tribute_days <= 0) return 0;
    return std::ceil(uncovered_days(w, c, days) / p.tribute_days);
}

namespace {

// Out raiding from a haven toward a lawful planet in reach. False if there's none.
bool raid(World& w, Id id, Id planet, const std::vector<Id>& targets, const std::vector<double>& weights, Rng& rng, Id& target) {
    if (targets.empty()) return false;
    target = targets[rng.weighted(weights)];
    if (!move::start_route(w, id, move::sortie(w, kPirates, planet, target, w.config.raid.standoff, w.config.raid.days * kDay))) return false;
    w.characters[at(id)].activity = Activity::Raiding;
    ++w.ledger.pirate_raids;
    return true;
}

// PIR-22: on patrol of the haven's own space, the middle of its sector or one within
// pirate.patrol_range, for as long as a raid holds. It attacks whom a raider would.
bool patrol(World& w, Id id, Id planet, Rng& rng, Id& sector) {
    const Planet& p = w.planets[at(planet)];
    std::vector<Id> near;
    for (Id s = 0; s < static_cast<Id>(w.map.sectors.size()); ++s) {
        const Sector& to = w.map.sectors[at(s)];
        const Sector& from = w.map.sectors[at(p.sector)];
        if (std::hypot(to.x - from.x, to.y - from.y) <= w.config.pirate.patrol_range) near.push_back(s);
    }
    if (near.empty()) return false;
    sector = near[static_cast<std::size_t>(rng.uniform_int(0, static_cast<std::int64_t>(near.size()) - 1))];
    const Sector& s = w.map.sectors[at(sector)];
    if (!move::start_route(w, id,
                           {{.kind = LegKind::Space, .x0 = p.x, .y0 = p.y, .x1 = s.x, .y1 = s.y},
                            {.kind = LegKind::Space, .x0 = s.x, .y0 = s.y, .x1 = s.x, .y1 = s.y, .wait = w.config.raid.days * kDay},
                            {.kind = LegKind::Space, .x0 = s.x, .y0 = s.y, .x1 = p.x, .y1 = p.y, .to_planet = planet}})) {
        return false;
    }
    w.characters[at(id)].activity = Activity::Raiding;
    ++w.ledger.pirate_patrols;
    return true;
}

// What a haven pays its commanders a month.
double payroll(const World& w, Id gov) {
    double sum = 0;
    for (Id k : w.characters[at(gov)].contracts) {
        const Contract& ct = w.contracts[at(k)];
        if (ct.alive && ct.kind == ContractKind::Service && ct.employer == gov) sum += ct.pay;
    }
    return sum;
}

// PIR-22: a haven takes one of its own back on while it can pay it: a lost fleet ended its
// contract (CHR-16).
bool enlist(World& w, Id id, Observer* observer) {
    const Character& c = w.characters[at(id)];
    const Id planet = c.planet, gov = w.planets[at(planet)].governor;
    if (gov == kNone || c.haven != planet || contracts::held(w, id, ContractKind::Service) != kNone) return false;
    if (payroll(w, gov) + budget::stipend(w, c) * w.config.pirate.salary > budget::means(w, planet)) return false;
    hire(w, planet, id);
    ++w.ledger.pirate_hires;
    chars::wake(w, id, w.now + 7 * kDay);
    if (observer) observer->log(w.now, "pirate.enlisted", id, "by " + std::to_string(planet));
    return true;
}

}  // namespace

void dispatch(World& w, Id planet, Observer* observer) {
    const Config& cfg = w.config;
    const Planet& p = w.planets[at(planet)];
    if (!p.pirate || p.governor == kNone) return;
    const Id gov = p.governor;
    std::vector<std::pair<double, Id>> home;  // its commanders there, the weakest first
    for (Id k : w.characters[at(gov)].contracts) {
        Contract& ct = w.contracts[at(k)];
        if (!ct.alive || ct.kind != ContractKind::Service || ct.employer != gov) continue;
        const Character& c = w.characters[at(ct.employee)];
        ct.pay = budget::stipend(w, c) * cfg.pirate.salary;  // for the fleet it has now (PIR-5)
        if (c.refit_at != kNever && w.now < c.refit_at) continue;  // its fleet is being rebuilt (PIR-18)
        if (c.activity == Activity::Serving && c.planet == planet) home.emplace_back(ships::fleet(w, c).combat, ct.employee);
    }
    std::sort(home.begin(), home.end());
    // PIR-22: a share of what it has to spare goes into their ships.
    double spare = cfg.pirate.fleet_spend * (p.treasury - economy::treasury_reserve(cfg, p));
    for (auto [power, id] : home) {
        if (spare <= 0) break;
        const double paid = chars::arm(w, id, planet, spare, observer);
        spare -= paid;
        w.ledger.haven_ships += paid;
        remember_fleet(w, id);
    }
    // Hunger drives raids: the scarcest life support's shortfall against its reserve.
    double hunger = 0;
    for (Good g : kLifeSupport) {
        const double r = market::reserve(cfg, p, g);
        if (r > 0) hunger = std::max(hunger, 1 - std::min(1.0, p.stock[g] / r));
    }
    std::vector<Id> targets;
    std::vector<double> weights;
    raid_targets(w, planet, targets, weights);
    Rng& rng = w.rng[Stream::Combat];
    const std::vector<double> mix{cfg.pirate.home, cfg.pirate.patrol, cfg.pirate.raid * (1 + hunger)};
    if (mix[0] + mix[1] + mix[2] <= 0) return;
    for (auto [power, id] : home) {
        const std::size_t week = rng.weighted(mix);
        Id to = kNone;
        if (week == 1 && patrol(w, id, planet, rng, to) && observer) {
            observer->log(w.now, "pirate.patrol", id, "from " + std::to_string(planet) + " in " + std::to_string(to));
        }
        if (week == 2 && raid(w, id, planet, targets, weights, rng, to) && observer) {
            observer->log(w.now, "pirate.raid", id, "from " + std::to_string(planet) + " toward " + std::to_string(to));
        }
    }
}

namespace {

// Heads for the nearest pirate planet it knows with chance p (PIR-4, PIR-17).
bool turn(World& w, Id id, double p, Observer* observer) {
    Character& c = w.characters[at(id)];
    if (c.pirate || c.planet == kNone || c.governs != kNone || c.ships.empty()) return false;
    // It picks from what it knows (PIR-4): the nearest pirate planet it has heard of.
    Id best = kNone;
    double best_d = std::numeric_limits<double>::max();
    for (const PirateFact& f : c.facts.pirates) {
        if (!f.pirate || !w.planets[at(f.planet)].pirate) continue;
        const double d = w.derived.travel(c.planet, f.planet);
        if (d < best_d) best_d = d, best = f.planet;
    }
    if (best == kNone) return false;
    if (!w.rng[Stream::Characters].chance(p)) return false;
    if (!move::travel_to(w, id, best)) return false;
    if (c.mission != kNone) missions::fail(w, c.mission, observer);  // walking off with it (MSN-3)
    c.activity = Activity::Renouncing;
    c.renounce_to = best;
    if (observer) observer->log(w.now, "pirate.turning", id, "toward " + std::to_string(best));
    return true;
}

// PIR-17: the haven outfits a fallen recruit with ships of its culture worth up to c.outfit: the biggest it stretches to,
// and once that's a warship or better, more warships beside it (SYS-8). They take the place of what it came in, if they're
// worth more. *(PIR-18)* Pirate fleets are made up: the outfit costs the haven nothing.
void outfit(World& w, Id planet, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    const Planet& p = w.planets[at(planet)];
    const double budget = c.outfit;
    c.outfit = 0;
    std::vector<Id> fleet;
    double left = budget;
    for (ShipClass k : {ShipClass::Capital, ShipClass::Warship, ShipClass::Gunboat, ShipClass::Fighter}) {
        const Id v = ships::variant(w.map, p.region, k);
        const double price = w.map.variants[at(v)].price;
        while (price <= left && (fleet.empty() || (k == ShipClass::Warship && static_cast<std::int64_t>(fleet.size()) < w.config.fleet.max_ships))) {
            fleet.push_back(v);
            left -= price;
        }
    }
    double had = 0;
    for (Id v : c.ships) had += w.map.variants[at(v)].price;
    if (fleet.empty() || budget - left <= had) return;
    c.ships = fleet;  // uninsured, like the bottom rung
    c.cover = 0;
    w.ledger.pirate_outfits += budget - left;
    if (observer) observer->log(w.now, "pirate.outfit", id, std::to_string(fleet.size()) + " class " + std::to_string(static_cast<int>(w.map.variants[at(fleet[0])].cls)));
}

double value_of(const World& w, const std::vector<Id>& fleet) {
    double v = 0;
    for (Id s : fleet) v += w.map.variants[at(s)].price;
    return v;
}

}  // namespace

bool try_turn(World& w, Id id, Observer* observer) {
    // Only the bold ever turn, and not all of them (EXP-9 compares every broke commander).
    const auto& cfg = w.config.pirate;
    const double risk = w.characters[at(id)].risk;
    return turn(w, id, cfg.turn_all ? 1 : risk >= cfg.turn_min_risk ? cfg.turn_p * risk : 0, observer);
}

bool try_fall(World& w, Id id, Observer* observer) {
    const auto& cfg = w.config.pirate;
    Character& c = w.characters[at(id)];
    const double peak = c.peak_worth;
    if (!turn(w, id, c.risk >= cfg.turn_min_risk ? cfg.fall_p * c.risk : 0, observer)) return false;
    c.outfit = cfg.outfit * peak;
    ++w.ledger.fallen_pirates;
    return true;
}

bool freelance(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    if (!c.pirate || c.planet == kNone || c.ships.empty()) return false;
    if (!w.planets[at(c.planet)].pirate) {
        // Away from the fringe (a pod, say): back to the nearest pirate planet it knows.
        Id best = kNone;
        double best_d = std::numeric_limits<double>::max();
        for (const PirateFact& f : c.facts.pirates) {
            if (!f.pirate || !w.planets[at(f.planet)].pirate) continue;
            const double d = w.derived.travel(c.planet, f.planet);
            if (d < best_d) best_d = d, best = f.planet;
        }
        if (best == kNone || !move::travel_to(w, id, best)) return false;
        c.activity = Activity::Exploring;
        return true;
    }
    if (enlist(w, id, observer)) return true;  // PIR-22
    std::vector<Id> targets;
    std::vector<double> weights;
    raid_targets(w, c.planet, targets, weights);
    const Id from = c.planet;
    Id target = kNone;
    if (!raid(w, id, from, targets, weights, w.rng[Stream::Characters], target)) return false;
    ++w.ledger.freelance_raids;
    if (observer) observer->log(w.now, "pirate.freelance", id, "from " + std::to_string(from) + " toward " + std::to_string(target));
    return true;
}

void renounce(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    const Id p = c.renounce_to;
    c.renounce_to = kNone;
    if (p == kNone || c.planet != p || !w.planets[at(p)].pirate) {
        c.activity = Activity::Idle;
        chars::wake(w, id, w.now);
        return;
    }
    for (Id k : std::vector<Id>(c.contracts)) contracts::end(w, k);
    c.broke_since = kNever;
    hire(w, p, id);
    if (c.outfit > 0) outfit(w, p, id, observer);
    remember_fleet(w, id);
    ++w.ledger.turned_pirate;
    if (observer) observer->log(w.now, "pirate.joined", id, "at " + std::to_string(p));
    chars::wake(w, id, w.now + kDay);
}

void remember_fleet(World& w, Id id) {
    Character& c = w.characters[at(id)];
    if (c.pirate && c.governs == kNone && value_of(w, c.ships) >= value_of(w, c.known_fleet)) c.known_fleet = c.ships;
}

bool beaten(const World& w, const Character& c) {
    return c.pirate && c.governs == kNone && (c.ships.empty() || value_of(w, c.ships) < value_of(w, c.known_fleet));
}

void settle(World& w, Id id) {
    Character& c = w.characters[at(id)];
    if (w.planets[at(c.planet)].pirate && (c.haven == kNone || !w.planets[at(c.haven)].pirate)) c.haven = c.planet;
}

namespace {

// The cheapest ship of the fleet it's known by that it's missing, if it's at its haven, has room
// for it, and the haven can pay for it from money above its reserve; else kNone.
Id next_refit(const World& w, const Character& c) {
    if (!c.pirate || c.governs != kNone || c.planet == kNone || c.planet != c.haven) return kNone;
    const Planet& p = w.planets[at(c.planet)];
    if (!p.pirate || p.siege != kNone || static_cast<std::int64_t>(c.ships.size()) >= w.config.fleet.max_ships) return kNone;
    std::vector<Id> have = c.ships;
    Id pick = kNone;
    const auto price = [&](Id v) { return w.map.variants[at(v)].price; };
    for (Id v : c.known_fleet) {
        const auto it = std::find(have.begin(), have.end(), v);
        if (it != have.end()) have.erase(it);
        else if (pick == kNone || price(v) < price(pick)) pick = v;
    }
    if (pick == kNone) return kNone;
    const double cost = w.config.pirate.refit_cost * price(pick);
    return cost <= 0 || cost <= p.treasury - economy::treasury_reserve(w.config, p) ? pick : kNone;
}

}  // namespace

Id refit(World& w, Id id, Observer* observer) {
    const Character& c = w.characters[at(id)];
    const Id v = next_refit(w, c);
    if (v == kNone) return kNone;
    if (const double rate = w.config.pirate.refit_cost; rate > 0) {
        Planet& p = w.planets[at(c.planet)];
        const double paid = market::spend(p, rate * w.map.variants[at(v)].price);
        p.month_military += paid;
        w.ledger.money_sunk += paid;
        w.ledger.haven_ships += paid;
    }
    ++w.ledger.pirate_refits;
    w.ledger.pirate_refit_value += w.map.variants[at(v)].price;
    if (observer) observer->log(w.now, "pirate.refit", id, "1 at " + std::to_string(c.planet));
    return v;  // uninsured: it didn't buy it
}

void give_up(World& w, Id id, Observer* observer) {
    Character& c = w.characters[at(id)];
    for (Id k : std::vector<Id>(c.contracts)) contracts::end(w, k);
    c.pirate = false;
    c.haven = kNone;
    c.known_fleet.clear();
    c.refit_at = kNever;
    c.building = kNone;
    c.outfit = 0;
    c.broke_since = kNever;
    c.peak_worth = std::max(0.0, c.wealth);  // what it has now is all there is to fall from (PIR-17)
    set_relation(w, c, w.config.pirel.rest);  // no friend of theirs now (PIR-9)
    // Its pod goes on to the nearest lawful planet, where it gets the bottom rung's hull (CHR-16).
    Id best = kNone;
    double best_d = std::numeric_limits<double>::max();
    const Planet& from = w.planets[at(c.planet)];
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        const Planet& to = w.planets[at(p)];
        const double d = std::hypot(to.x - from.x, to.y - from.y);
        if (!to.pirate && to.siege == kNone && d < best_d) best_d = d, best = p;
    }
    if (best != kNone) c.planet = c.last_planet = best;
    c.activity = Activity::Idle;
    c.idle_since = w.now;
    chars::wake(w, id, w.now + kDay);
    ++w.ledger.pirates_quit;
    if (observer) observer->log(w.now, "pirate.quit", id, "at " + std::to_string(c.planet));
}

void observe_system(const World& w, Facts& facts, Id planet) {
    for (Id q : w.map.systems[at(w.planets[at(planet)].system)].planets) observe(w, facts, q);
}

void observe(const World& w, Facts& facts, Id planet) {
    const PirateFact f{.planet = planet, .time = w.now, .pirate = w.planets[at(planet)].pirate};
    auto it = std::lower_bound(facts.pirates.begin(), facts.pirates.end(), planet, by_planet);
    if (it != facts.pirates.end() && it->planet == planet) {
        *it = f;
    } else {
        facts.pirates.insert(it, f);
    }
}

}  // namespace lattice::pirates
