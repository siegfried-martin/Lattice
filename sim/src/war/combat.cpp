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
#include "war/defences.hpp"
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
    if (c.pirate) missions::fleet_lost(w, id, observer);  // PIR-23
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
    if (c.mission != kNone) missions::fail(w, c.mission, observer, true);
    // An escort and its merchant part (TRD-8): the job no longer exists.
    if (c.escort != kNone) {
        Character& e = w.characters[at(c.escort)];
        contracts::end(w, contracts::held(w, c.escort, ContractKind::Escort));
        e.escorting = kNone;
        if (e.planet == kNone && e.route.empty() && e.battle == kNone && !e.staged) {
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
    // The player's pod always gets away (CHR-15).
    if (!is_player(w, id) && w.rng[Stream::Combat].chance(w.config.combat.pod_death_p)) {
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
        // A pirate's pod makes for its haven, where its fleet is rebuilt if anyone can pay (PIR-18).
        c.planet = c.last_planet = c.haven;
        c.activity = Activity::Idle;
        c.idle_since = w.now;
        chars::wake(w, id, w.now + kDay);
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

// The slowest fleet with ships on a side, -1 if none; the fastest armed one.
double slowest(const World& w, const std::vector<Id>& side) {
    double v = -1;
    for (Id f : side) {
        const ships::Fleet fl = ships::fleet(w, w.characters[at(f)]);
        if (fl.count > 0) v = v < 0 ? fl.speed : std::min(v, fl.speed);
    }
    return v;
}
double fastest_armed(const World& w, const std::vector<Id>& side) {
    double v = 0;
    for (Id f : side) {
        const ships::Fleet fl = ships::fleet(w, w.characters[at(f)]);
        if (fl.combat > 0) v = std::max(v, fl.speed);
    }
    return v;
}
// The chance a fleet this fast gets away from a pursuer that fast (SYS-14).
double away_chance(const Config& c, double v, double pursuit) {
    return pursuit <= 0 || v < 0 ? 1 : std::pow(std::min(1.0, v / pursuit), c.combat.escape_power);
}
// Whether a fight here is in the faction's own space: at one of its planets, or nearer one
// of its planets than any other.
bool at_home(const World& w, Id root, Id planet, double x, double y) {
    if (root == kNone) return false;
    if (planet != kNone) return fealty::root_of(w, planet) == root;
    Id best = kNone;
    double best_d = std::numeric_limits<double>::max();
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        const double d = std::hypot(w.planets[at(p)].x - x, w.planets[at(p)].y - y);
        if (d < best_d) best_d = d, best = p;
    }
    return best != kNone && fealty::root_of(w, best) == root;
}
double fire_share(const Config& c, Stance s) {
    return s == Stance::Attack ? 1.0 : s == Stance::Retreat ? c.combat.retreat_fire : 0.0;
}

}  // namespace

Stance stance(const World& w, const std::vector<Id>& own, double own_power, const std::vector<Id>& enemy, double enemy_power,
              Id planet, double x, double y, bool fighting) {
    const auto& c = w.config.combat;
    if (own.empty() || enemy_power <= 0) return Stance::Attack;
    if (own_power <= 0) return Stance::Rout;
    double risk = 0, strongest = -1;
    for (Id f : own) {
        const double fp = ships::fleet(w, w.characters[at(f)]).combat;
        if (fp > strongest) strongest = fp, risk = w.characters[at(f)].risk;
    }
    const double v = slowest(w, own), pursuit = fastest_armed(w, enemy);
    const double point = c.stand - c.stand_risk * (risk - 0.5) - (at_home(w, fighter_root(w, own[0]), planet, x, y) ? c.home_bonus : 0) -
                         c.slow_bonus * (1 - away_chance(w.config, v, pursuit)) -
                         (fighting && w.characters[at(own[0])].pirate ? w.config.pirate.stand : 0);  // PIR-16
    const double ratio = own_power / enemy_power;
    if (ratio >= point) return Stance::Attack;
    if (ratio < point - (c.stand - c.rout) || (pursuit > 0 && v > pursuit)) return Stance::Rout;
    return Stance::Retreat;
}

bool would_engage(const World& w, const std::vector<Id>& attackers, const std::vector<Id>& defenders, double x, double y) {
    return stance(w, attackers, ships_power(w, attackers), defenders, ships_power(w, defenders), kNone, x, y) == Stance::Attack;
}

double slip_chance(const Config& c, double speed) {
    const double s = c.risk.slip * std::pow(speed / c.travel.space_speed, c.combat.escape_power);
    return c.risk.slip >= 1 ? 1 : std::clamp(s, 0.0, 0.95);  // no one's sure to
}

double chance_lost(const World& w, const std::vector<Id>& own, const std::vector<Id>& enemy, double x, double y) {
    if (would_engage(w, own, enemy, x, y)) return 0;
    return 1 - away_chance(w.config, slowest(w, own), fastest_armed(w, enemy));
}

namespace {

// A ship gone from a fleet: its insurance (CHR-21), and the merchant account.
void strike(World& w, Character& c, std::size_t index) {
    const Id hull = c.ships[index];
    const double insured = ships::claim(w, c, hull);
    if (chars::trading(c)) w.ledger.m_ships_lost += w.map.variants[at(hull)].price, w.ledger.m_insured += insured;
    ships::drop_refit(w, c, index);
    c.ships.erase(c.ships.begin() + static_cast<std::ptrdiff_t>(index));
    if (auto p = std::find(c.prize_hulls.begin(), c.prize_hulls.end(), hull); p != c.prize_hulls.end()) c.prize_hulls.erase(p);
}

}  // namespace

void lose_ship(World& w, Id id, std::size_t slot, Observer* observer) {
    Character& c = w.characters[at(id)];
    if (slot >= c.ships.size()) return;
    w.ledger.power_destroyed += w.map.variants[at(c.ships[slot])].combat;
    strike(w, c, slot);
    if (c.ships.empty()) {
        lose_fleet(w, id, observer);
        return;
    }
    const double over = c.cargo_qty - ships::fleet(w, c).cargo;
    if (over > 0 && c.cargo_good != kGoodCount) {
        c.cargo_qty -= over;
        w.ledger.destroyed[c.cargo_good] += over;
    }
}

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
        if (by && c.pirate) missions::fleet_hit(w, who, w.map.variants[at(hull)].price);  // PIR-23
        if (by) prizes::credit(w, *by, chars::faction_of(w, c), w.map.variants[at(hull)].price);
        strike(w, c, index);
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
    if (side == 1 && b.planet_side && b.planet != kNone) p += defences::layer_fire(w, b.planet);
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

void got_away(World& w, Id f) {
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

void round(World& w, Id id, Observer* observer) {
    Battle& b = w.battles[at(id)];
    if (!b.alive) return;
    if (b.staged) {  // the rendered game's for now (ARC-13)
        w.events.push({.time = w.now + w.config.time.battle_round_hours * kHour, .kind = EventKind::BattleRound, .record = id});
        return;
    }
    const auto& c = w.config.combat;
    Rng& rng = w.rng[Stream::Combat];
    const double p0 = power(w, b, 0), p1 = power(w, b, 1);
    int winner = -1;
    if (b.sides[0].empty()) winner = 1;
    if (b.sides[1].empty()) winner = 0;  // the static defence alone is a siege, not a battle
    if (winner < 0) {
        ++b.rounds;
        // Each side's stance for the round (SYS-14, engagement round); a planet's static
        // defence always fires.
        const std::array<Stance, 2> st = {stance(w, b.sides[0], p0, b.sides[1], p1, b.planet, b.x, b.y, true),
                                          stance(w, b.sides[1], p1, b.sides[0], p0, b.planet, b.x, b.y, true)};
        const double def = p1 - ships_power(w, b.sides[1]);
        const double fire0 = ships_power(w, b.sides[0]) * fire_share(w.config, st[0]);
        const double fire1 = ships_power(w, b.sides[1]) * fire_share(w.config, st[1]) + def;
        const double loss0 = c.lethality * fire1 * rng.uniform(1 - c.noise, 1 + c.noise);
        const double loss1 = c.lethality * fire0 * rng.uniform(1 - c.noise, 1 + c.noise);
        const Id root0 = b.sides[0].empty() ? kNone : fighter_root(w, b.sides[0][0]);
        const Id root1 = b.planet_side && b.planet != kNone ? fealty::root_of(w, b.planet)
                         : b.sides[1].empty()               ? kNone
                                                            : fighter_root(w, b.sides[1][0]);
        // Kills are credited by each side's power at the round's start (MIL-18).
        const std::array<std::vector<Owed>, 2> by = {prizes::shares(w, b.sides[0], 0),
                                                     prizes::shares(w, b.sides[1], p1 - ships_power(w, b.sides[1]))};
        const double lost0 = destroy(w, b.sides[0], loss0, b.damage[0], observer, &by[1], &b.disabled[0]);
        // A planet's defences fight beside its ships and are hit with them (MIL-10, siege
        // round): the ships take their share of the blow, by power; the layer under attack
        // is worn down at the siege's pace.
        double ships_hit = loss1;
        if (def > 0) {
            const double ships1 = p1 - def;
            ships_hit = loss1 * ships1 / std::max(1e-12, p1);
            defences::wear(w, b.planet, fire0, p1, static_cast<double>(w.config.time.battle_round_hours));
        }
        const double lost1 = destroy(w, b.sides[1], ships_hit, b.damage[1], observer, &by[0], &b.disabled[1]);
        b.lost[0] += lost0, b.lost[1] += lost1;
        diplomacy::record_loss(w, root0, root1, 0, lost0);
        diplomacy::record_loss(w, root1, root0, 0, lost1);
        if (b.sides[0].empty()) winner = 1;
        else if (b.sides[1].empty()) winner = 0;
        // A side retreating or routing tries to get away. The planet's defence never runs.
        for (int s = 0; s < 2 && winner < 0; ++s) {
            if (st[at(s)] == Stance::Attack) continue;
            {
                // Each fleet gets away by its speed against the fastest armed pursuer's
                // (SYS-14, escape round), a retreating one at combat.retreat_escape of that
                // as it keeps firing; a merchant and its escort run together, at the
                // slower's speed. One caught tries again next round. A side that isn't
                // attacking doesn't pursue.
                const double pursuit = st[at(1 - s)] == Stance::Attack ? fastest_armed(w, b.sides[at(1 - s)]) : 0;
                const double keep = st[at(s)] == Stance::Retreat ? c.retreat_escape : 1.0;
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
                    if (rng.chance(away_chance(w.config, v, pursuit) * keep)) free_leaders.push_back(g);
                }
                std::vector<Id> away, caught;
                for (Id f : b.sides[at(s)]) {
                    const bool free = std::find(free_leaders.begin(), free_leaders.end(), group_of(f)) != free_leaders.end();
                    (free ? away : caught).push_back(f);
                }
                w.ledger.escapes += static_cast<std::int64_t>(away.size());
                w.ledger.run_down += static_cast<std::int64_t>(caught.size());
                b.sides[at(s)] = caught;
                for (Id f : away) {
                    got_away(w, f);
                }
                if (b.sides[at(s)].empty()) winner = 1 - s;
                if (observer) {
                    observer->log(w.now, "battle.retreat", id,
                                  "side " + std::to_string(s) + (st[at(s)] == Stance::Rout ? " routing, " : " retreating, ") +
                                      std::to_string(away.size()) + " away, " + std::to_string(caught.size()) + " caught");
                }
            }
        }
    }
    if (winner < 0) {
        w.events.push({.time = w.now + w.config.time.battle_round_hours * kHour, .kind = EventKind::BattleRound, .record = id});
        return;
    }
    conclude(w, id, winner, observer);
}

void conclude(World& w, Id id, int winner, Observer* observer) {
    Battle& b = w.battles[at(id)];
    b.staged = false;
    b.alive = false;
    // Prizes (escape round): the losers' disabled ships join the first winner with ships.
    // A warship or capital ship stays if the fleet has room (fleet.max_ships); anything smaller is
    // sold for parts at the next port (SYS-8), a cargo ship bringing its hold for the loot below. A raider with a prize makes for home. The winners' own disabled ships are
    // wrecks.
    std::vector<Id> takers;
    for (Id hull : b.disabled[at(1 - winner)]) {
        for (Id f : b.sides[at(winner)]) {
            Character& t = w.characters[at(f)];
            if (!t.alive || t.ships.empty()) continue;
            const bool room = static_cast<std::int64_t>(t.ships.size()) < w.config.fleet.max_ships;
            t.ships.push_back(hull);
            const ShipClass cls = w.map.variants[at(hull)].cls;
            if (kind_of(cls).war < 3 || !room) t.prize_hulls.push_back(hull);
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

void break_off(World& w, Id id) {
    Battle& b = w.battles[at(id)];
    if (!b.alive) return;
    b.alive = b.staged = false;
    for (const auto& side : b.sides) {
        for (Id f : side) {
            w.characters[at(f)].battle = kNone;
            move::resume(w, f);
            land_stranded(w, f);
        }
    }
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

void ambush(World& w, Id id, double power, Observer* observer) {
    const auto& c = w.config.combat;
    Rng& rng = w.rng[Stream::Combat];
    Character& m = w.characters[at(id)];
    const Good good = m.cargo_good;
    const double loaded = m.cargo_qty;
    const auto [x, y] = move::position(w, m);
    std::vector<Id> side{id};
    const Id escort = m.escort;
    if (escort != kNone && w.characters[at(escort)].planet == kNone && w.characters[at(escort)].battle == kNone) side.push_back(escort);
    ++w.ledger.ambushes;
    double hit = 0, carried = 0;
    bool beaten = false;
    while (!side.empty() && side.front() == id) {
        hit += c.lethality * ships_power(w, side) * rng.uniform(1 - c.noise, 1 + c.noise);
        destroy(w, side, c.lethality * power * rng.uniform(1 - c.noise, 1 + c.noise), carried, observer);
        if (hit >= power) beaten = true;
        if (beaten || side.empty() || rng.chance(slip_chance(w.config, slowest(w, side)))) break;
    }
    const bool lost = side.empty() || side.front() != id;
    for (Id f : side) {
        Character& s = w.characters[at(f)];
        s.last_engaged = w.now;
        s.munitions += w.config.fleet.munitions_per_power * ships::fleet(w, s).combat;  // MIL-4
    }
    w.ledger.ambushes_beaten += beaten && !lost;
    w.ledger.ambushes_lost += lost;
    if (lost && escort != kNone) land_stranded(w, escort);
    if (observer) observer->log(w.now, "merchant.ambushed", id, lost ? "lost" : beaten ? "drove them off" : "got away");
    // What its lost ships held: a lost fleet's hold is written off already (CHR-15).
    double taken = loaded;
    if (!lost) {
        taken = std::max(0.0, m.cargo_qty - ships::fleet(w, m).cargo);
        m.cargo_qty -= taken;
        w.ledger.destroyed[good] += taken;
    }
    taken *= 1 - c.cargo_destroyed;
    if (taken <= 0) return;
    Id haven = kNone;
    double best = w.config.pirate.range_days * w.config.travel.space_speed;
    for (Id p = 0; p < static_cast<Id>(w.planets.size()); ++p) {
        const Planet& q = w.planets[at(p)];
        const double d = std::hypot(q.x - x, q.y - y);
        if (q.pirate && d <= best) best = d, haven = p;
    }
    if (haven == kNone) return;
    w.planets[at(haven)].stock[good] += taken;
    w.ledger.destroyed[good] -= taken;
    w.ledger.ambush_loot += taken;
}

}  // namespace lattice::combat
