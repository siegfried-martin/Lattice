#include "war/combat.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <limits>

#include "chars/characters.hpp"
#include "chars/contracts.hpp"
#include "chars/missions.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "politics/fealty.hpp"
#include "politics/roles.hpp"
#include "war/armies.hpp"
#include "war/diplomacy.hpp"
#include "war/prizes.hpp"

namespace lattice::combat {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

double ships_power(const World& w, const std::vector<Id>& side) {
    double p = 0;
    for (Id id : side) p += ships::fleet(w, w.characters[at(id)]).combat;
    return p;
}

// The faction a fighter fights for: its contract's, or its own planet's for a governor.
Id fighter_root(const World& w, Id id) { return chars::faction_of(w, w.characters[at(id)]); }

// A pod lands at the nearest planet that isn't at war with its pilot (CHR-15), or dies
// with pod.death_p.
void lose_fleet(World& w, Id id, Observer* observer, bool aboard = false) {
    Character& c = w.characters[at(id)];
    // Any contract that needed the fleet ends (CHR-16).
    for (ContractKind k : {ContractKind::Service, ContractKind::Escort}) {
        const Id ct = contracts::held(w, id, k);
        if (ct != kNone) contracts::end(w, ct);
    }
    // Cargo: combat.cargo_destroyed of it is destroyed; the rest is the winner's to take,
    // and what it can't carry is lost (SYS-14). Aboard a disabled ship, none is destroyed.
    if (c.cargo_good != kGoodCount && c.cargo_qty > 0) {
        double lost = c.cargo_qty;
        if (c.battle != kNone) {
            Battle& b = w.battles[at(c.battle)];
            if (b.loot_good == kGoodCount || b.loot_good == c.cargo_good) {
                const double saved = c.cargo_qty * (aboard ? 1 : 1 - w.config.combat.cargo_destroyed);
                b.loot_good = c.cargo_good;
                b.loot_qty += saved;
                lost -= saved;
            }
        }
        w.ledger.destroyed[c.cargo_good] += lost;
    }
    c.cargo_qty = 0, c.cargo_cost = 0, c.cargo_good = kGoodCount;
    c.prize_hulls.clear();
    // A mission that needed the fleet, or its cargo, has failed (MSN-3).
    if (c.mission != kNone) missions::fail(w, c.mission, observer);
    // An escort and its merchant part (TRD-8): the job no longer exists.
    if (c.escort != kNone) {
        Character& e = w.characters[at(c.escort)];
        contracts::end(w, contracts::held(w, c.escort, ContractKind::Escort));
        e.escorting = kNone;
        if (e.planet == kNone && e.route.empty() && e.battle == kNone) {
            e.planet = e.last_planet = c.last_planet;
            e.activity = Activity::Idle;
            chars::wake(w, c.escort, w.now + kHour);
        }
        c.escort = kNone;
    }
    if (c.escorting != kNone) {
        w.characters[at(c.escorting)].escort = kNone;
        c.escorting = kNone;
    }
    c.trip.clear();
    if (c.army != kNone) armies::leave(w, c.army, id);
    c.army = kNone;
    c.battle = kNone;
    c.route.clear();
    c.leg = 0;
    ++c.travel_seq;
    c.paused_at = kNever;
    if (w.rng[Stream::Combat].chance(w.config.combat.pod_death_p)) {
        c.alive = false;
        ++w.ledger.deaths;
        w.ledger.pirate_deaths += c.pirate;
        if (observer) observer->log(w.now, "character.died", id, "pod lost");
        if (c.governs != kNone) {
            // A governor's contracts as employer wait for its successor (FAC-17).
            for (Id k : std::vector<Id>(c.contracts)) {
                if (w.contracts[at(k)].employee == id) contracts::end(w, k);
            }
            roles::governor_died(w, c.governs, observer);
            return;
        }
        for (Id k : std::vector<Id>(c.contracts)) contracts::end(w, k);
        return;
    }
    ++w.ledger.pods;
    if (c.governs != kNone) {
        // A governor's pod makes for home (CHR-15), where it governs on without a fleet.
        c.planet = c.last_planet = c.governs;
        c.activity = Activity::Idle;
        chars::wake(w, id, w.now + kDay);
        if (observer) observer->log(w.now, "character.pod", id, "home to " + std::to_string(c.planet));
        return;
    }
    if (c.pirate && c.haven != kNone && w.planets[at(c.haven)].pirate) {
        // A pirate's pod makes for its haven, which gives it its fleet back (PIR-18).
        c.planet = c.last_planet = c.haven;
        c.activity = Activity::Idle;
        c.idle_since = w.now;
        c.refit_at = w.now + static_cast<Time>(w.config.pirate.refit_days * kDay);
        chars::wake(w, id, c.refit_at);
        if (observer) observer->log(w.now, "character.pod", id, "home to " + std::to_string(c.planet));
        return;
    }
    const Id own = fighter_root(w, id);
    Id best = kNone;
    double best_d = std::numeric_limits<double>::max();
    const auto [px, py] = std::pair{c.last_planet != kNone ? w.planets[at(c.last_planet)].x : 0.0,
                                    c.last_planet != kNone ? w.planets[at(c.last_planet)].y : 0.0};
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        if (own != kNone && diplomacy::at_war(w, own, fealty::root_of(w, p))) continue;
        const double d = std::hypot(w.planets[at(p)].x - px, w.planets[at(p)].y - py);
        if (d < best_d) best_d = d, best = p;
    }
    c.planet = best == kNone ? c.last_planet : best;
    c.last_planet = c.planet;
    c.activity = Activity::Idle;
    c.idle_since = w.now;
    chars::wake(w, id, w.now + kDay);
    if (observer) observer->log(w.now, "character.pod", id, "landed at " + std::to_string(c.planet));
}

// An escort whose merchant was lost in the fight is left in open space with no job and
// nowhere to go (TRD-8): after the fight it goes back to where it last landed.
void land_stranded(World& w, Id id) {
    Character& c = w.characters[at(id)];
    if (!c.alive || c.activity != Activity::Escorting || c.escorting != kNone || c.battle != kNone) return;
    if (c.planet != kNone || !c.route.empty() || c.last_planet == kNone) return;
    c.planet = c.last_planet;
    c.activity = Activity::Idle;
    c.idle_since = w.now;
    chars::wake(w, id, w.now + kHour);
}

}  // namespace

double destroy(World& w, std::vector<Id>& side, double damage, double& carried, Observer* observer, const std::vector<Owed>* by,
               std::vector<Id>* disabled) {
    carried += damage;
    double destroyed = 0;
    for (;;) {
        // The weakest ship that isn't a flagship, else the weakest flagship.
        Id who = kNone;
        std::size_t index = 0;
        double best = std::numeric_limits<double>::max();
        bool flagship = true;
        for (Id id : side) {
            const auto& ships = w.characters[at(id)].ships;
            for (std::size_t i = 0; i < ships.size(); ++i) {
                const double p = w.map.variants[at(ships[i])].combat;
                const bool is_flag = i == 0;
                if (std::tie(is_flag, p) < std::tie(flagship, best)) flagship = is_flag, best = p, who = id, index = i;
            }
        }
        if (who == kNone || carried <= 0 || best > carried) break;
        carried -= best;
        destroyed += best;
        Character& c = w.characters[at(who)];
        const Id hull = c.ships[index];
        if (by) prizes::credit(w, *by, chars::faction_of(w, c), w.map.variants[at(hull)].price);
        const double insured = ships::claim(w, c, hull);  // CHR-21
        if (chars::trading(c)) w.ledger.m_ships_lost += w.map.variants[at(hull)].price, w.ledger.m_insured += insured;
        c.ships.erase(c.ships.begin() + static_cast<std::ptrdiff_t>(index));
        if (auto p = std::find(c.prize_hulls.begin(), c.prize_hulls.end(), hull); p != c.prize_hulls.end()) c.prize_hulls.erase(p);
        // Disabled rather than destroyed: a prize for the other side (escape round).
        const bool dis = disabled && w.rng[Stream::Combat].chance(w.config.combat.disable_p);
        if (dis) {
            disabled->push_back(hull);
            ++w.ledger.disabled;
        }
        if (c.ships.empty()) {
            side.erase(std::find(side.begin(), side.end(), who));
            lose_fleet(w, who, observer, dis);
        }
    }
    w.ledger.power_destroyed += destroyed;
    return destroyed;
}

double power(const World& w, const Battle& b, int side) {
    double p = ships_power(w, b.sides[at(side)]);
    if (side == 1 && b.planet_side && b.planet != kNone) p += w.planets[at(b.planet)].defence;
    return p;
}

Id start(World& w, std::vector<Id> attackers, std::vector<Id> defenders, Id planet, bool planet_side, Id army0, Id army1,
         Observer* observer) {
    Battle b{.planet = planet, .planet_side = planet_side, .start = w.now};
    if (planet != kNone) b.x = w.planets[at(planet)].x, b.y = w.planets[at(planet)].y;
    b.sides = {std::move(attackers), std::move(defenders)};
    b.armies = {army0, army1};
    w.battles.push_back(std::move(b));
    const auto id = static_cast<Id>(w.battles.size() - 1);
    for (const auto& side : w.battles.back().sides) {
        for (Id c : side) {
            w.characters[at(c)].battle = id;
            move::pause(w, c);
        }
    }
    ++w.ledger.battles;
    w.events.push({.time = w.now + w.config.time.battle_round_hours * kHour, .kind = EventKind::BattleRound, .record = id});
    if (observer) observer->log(w.now, "battle.start", id, "at " + std::to_string(planet));
    return id;
}

Id start_in_space(World& w, std::vector<Id> attackers, std::vector<Id> defenders, double x, double y, Observer* observer) {
    const Id id = start(w, std::move(attackers), std::move(defenders), kNone, false, kNone, kNone, observer);
    w.battles[at(id)].x = x;
    w.battles[at(id)].y = y;
    return id;
}

void round(World& w, Id id, Observer* observer) {
    Battle& b = w.battles[at(id)];
    if (!b.alive) return;
    const auto& c = w.config.combat;
    Rng& rng = w.rng[Stream::Combat];
    const double p0 = power(w, b, 0), p1 = power(w, b, 1);
    int winner = -1;
    if (b.sides[0].empty()) winner = 1;
    if (b.sides[1].empty()) winner = 0;  // the static defence alone is a siege, not a battle
    if (winner < 0) {
        ++b.rounds;
        const double loss0 = c.lethality * p1 * rng.uniform(1 - c.noise, 1 + c.noise);
        const double loss1 = c.lethality * p0 * rng.uniform(1 - c.noise, 1 + c.noise);
        const Id root0 = b.sides[0].empty() ? kNone : fighter_root(w, b.sides[0][0]);
        const Id root1 = b.planet_side && b.planet != kNone ? fealty::root_of(w, b.planet)
                         : b.sides[1].empty()               ? kNone
                                                            : fighter_root(w, b.sides[1][0]);
        // Kills are credited by each side's power at the round's start (MIL-18).
        const std::array<std::vector<Owed>, 2> by = {prizes::shares(w, b.sides[0], 0),
                                                     prizes::shares(w, b.sides[1], p1 - ships_power(w, b.sides[1]))};
        const double lost0 = destroy(w, b.sides[0], loss0, b.damage[0], observer, &by[1], &b.disabled[0]);
        const double lost1 = destroy(w, b.sides[1], loss1, b.damage[1], observer, &by[0], &b.disabled[1]);
        b.lost[0] += lost0, b.lost[1] += lost1;
        diplomacy::record_loss(w, root0, root1, 0, lost0);
        diplomacy::record_loss(w, root1, root0, 0, lost1);
        if (b.sides[0].empty()) winner = 1;
        else if (b.sides[1].empty()) winner = 0;
        // Retreat: bolder commanders hold longer (SYS-14). The planet's defence never runs.
        for (int s = 0; s < 2 && winner < 0; ++s) {
            const double own = power(w, b, s), enemy = power(w, b, 1 - s);
            double risk = 0, strongest = -1;
            for (Id f : b.sides[at(s)]) {
                const double fp = ships::fleet(w, w.characters[at(f)]).combat;
                if (fp > strongest) strongest = fp, risk = w.characters[at(f)].risk;
            }
            if (own < (c.retreat_base - c.retreat_risk * risk) * enemy) {
                // Each fleet gets away by its speed against the fastest armed pursuer's
                // (SYS-14, escape round); a merchant and its escort run together, at the
                // slower's speed. One caught fights on, and tries again next round.
                double pursuit = 0;
                for (Id f : b.sides[at(1 - s)]) {
                    const ships::Fleet fl = ships::fleet(w, w.characters[at(f)]);
                    if (fl.combat > 0) pursuit = std::max(pursuit, fl.speed);
                }
                auto group_of = [&](Id f) {
                    const Id m = w.characters[at(f)].escorting;
                    return m != kNone && std::find(b.sides[at(s)].begin(), b.sides[at(s)].end(), m) != b.sides[at(s)].end() ? m : f;
                };
                // Leader, slowest speed; one with no ships has nothing to catch (-1).
                std::vector<std::pair<Id, double>> groups;
                for (Id f : b.sides[at(s)]) {
                    const Id g = group_of(f);
                    const ships::Fleet fl = ships::fleet(w, w.characters[at(f)]);
                    const double v = fl.count == 0 ? -1 : fl.speed;
                    auto it = std::find_if(groups.begin(), groups.end(), [&](const auto& e) { return e.first == g; });
                    if (it == groups.end()) groups.emplace_back(g, v);
                    else if (v >= 0) it->second = it->second < 0 ? v : std::min(it->second, v);
                }
                std::vector<Id> free_leaders;
                for (const auto& [g, v] : groups) {
                    const double p = pursuit <= 0 || v < 0 ? 1 : std::pow(std::min(1.0, v / pursuit), c.escape_power);
                    if (rng.chance(p)) free_leaders.push_back(g);
                }
                std::vector<Id> away, caught;
                for (Id f : b.sides[at(s)]) {
                    const bool free = std::find(free_leaders.begin(), free_leaders.end(), group_of(f)) != free_leaders.end();
                    (free ? away : caught).push_back(f);
                }
                w.ledger.escapes += static_cast<std::int64_t>(away.size());
                w.ledger.run_down += static_cast<std::int64_t>(caught.size());
                b.sides[at(s)] = caught;
                double carried = 0;
                destroy(w, away, c.retreat_loss * ships_power(w, away), carried, observer, &by[at(1 - s)], &b.disabled[at(s)]);
                for (Id f : away) {
                    Character& ch = w.characters[at(f)];
                    ch.munitions += w.config.fleet.munitions_per_power * ships::fleet(w, ch).combat;
                    ch.battle = kNone;
                    ch.last_engaged = w.now;
                    move::resume(w, f);
                    // A raider driven off gives up the ambush and makes for home (WLD-9,
                    // boost lane round): a patrol that beats it relights the gate.
                    if (ch.activity == Activity::Raiding) move::cut_hold(w, f);
                    land_stranded(w, f);
                }
                if (b.sides[at(s)].empty()) winner = 1 - s;
                if (observer) {
                    observer->log(w.now, "battle.retreat", id,
                                  "side " + std::to_string(s) + ", " + std::to_string(away.size()) + " away, " + std::to_string(caught.size()) + " caught");
                }
            }
        }
    }
    if (winner < 0) {
        w.events.push({.time = w.now + w.config.time.battle_round_hours * kHour, .kind = EventKind::BattleRound, .record = id});
        return;
    }
    b.alive = false;
    // Prizes (escape round): the losers' disabled ships join the first winner with ships.
    // A warship stays if the fleet has room (fleet.max_ships), else is sold for parts at the
    // next port; a cargo ship brings its hold, for the loot below, and is broken up at the
    // next port. A raider with a prize makes for home. The winners' own disabled ships are
    // wrecks.
    std::vector<Id> takers;
    for (Id hull : b.disabled[at(1 - winner)]) {
        for (Id f : b.sides[at(winner)]) {
            Character& t = w.characters[at(f)];
            if (!t.alive || t.ships.empty()) continue;
            const bool room = static_cast<std::int64_t>(t.ships.size()) < w.config.fleet.max_ships;
            t.ships.push_back(hull);
            const ShipClass cls = w.map.variants[at(hull)].cls;
            if (cls == ShipClass::Freighter || cls == ShipClass::Courier || !room) t.prize_hulls.push_back(hull);
            ++w.ledger.prizes;
            if (std::find(takers.begin(), takers.end(), f) == takers.end()) takers.push_back(f);
            if (observer) observer->log(w.now, "battle.prize", id, "ship class " + std::to_string(static_cast<int>(cls)) + " to " + std::to_string(f));
            break;
        }
    }
    b.disabled = {};
    // The winners take what loot they can carry; the rest is lost (SYS-14, MIL-15).
    if (b.loot_qty > 0) {
        for (Id f : b.sides[at(winner)]) {
            Character& taker = w.characters[at(f)];
            if (taker.cargo_qty > 0 && taker.cargo_good != b.loot_good) continue;
            const double take = std::min(b.loot_qty, ships::fleet(w, taker).cargo - taker.cargo_qty);
            if (take <= 0) continue;
            taker.cargo_good = b.loot_good;
            taker.cargo_qty += take;
            b.loot_qty -= take;
            w.ledger.loot += take;
        }
        w.ledger.destroyed[b.loot_good] += b.loot_qty;
        b.loot_qty = 0;
    }
    for (const auto& side : b.sides) {
        for (Id f : side) {
            Character& ch = w.characters[at(f)];
            ch.munitions += w.config.fleet.munitions_per_power * ships::fleet(w, ch).combat;  // refilled on landing (MIL-4)
            ch.battle = kNone;
            move::resume(w, f);
            land_stranded(w, f);
        }
    }
    for (Id f : takers) {
        if (w.characters[at(f)].activity == Activity::Raiding) move::cut_hold(w, f);
    }
    if (observer) observer->log(w.now, "battle.end", id, "won by side " + std::to_string(winner));
    armies::battle_over(w, id, winner, observer);
}

bool fight_spawned(World& w, Id id, double power, double& carried, Observer* observer) {
    const auto& c = w.config.combat;
    Rng& rng = w.rng[Stream::Combat];
    std::vector<Id> side{id};
    Character& h = w.characters[at(id)];
    double hit = 0;
    for (;;) {
        const double own = ships::fleet(w, h).combat;
        if (own <= 0) return false;
        hit += c.lethality * own * rng.uniform(1 - c.noise, 1 + c.noise);
        destroy(w, side, c.lethality * power * rng.uniform(1 - c.noise, 1 + c.noise), carried, observer);
        if (side.empty()) return false;
        if (hit >= power) break;
        const double left = ships::fleet(w, h).combat;
        if (left < (c.retreat_base - c.retreat_risk * h.risk) * power) {
            double running = 0;
            destroy(w, side, c.retreat_loss * left, running, observer);
            if (!side.empty()) h.munitions += w.config.fleet.munitions_per_power * ships::fleet(w, h).combat;
            return false;
        }
    }
    h.munitions += w.config.fleet.munitions_per_power * ships::fleet(w, h).combat;  // MIL-4
    return true;
}

}  // namespace lattice::combat
