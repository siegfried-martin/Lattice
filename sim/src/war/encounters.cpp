#include "war/encounters.hpp"

#include <algorithm>
#include <cmath>
#include <tuple>

#include "chars/characters.hpp"
#include "chars/missions.hpp"
#include "chars/movement.hpp"
#include "chars/ships.hpp"
#include "info/facts.hpp"
#include "pirates/pirates.hpp"
#include "pirates/smuggling.hpp"
#include "politics/fealty.hpp"
#include "war/armies.hpp"
#include "war/combat.hpp"
#include "war/diplomacy.hpp"
#include "pirates/suspicion.hpp"
#include "war/risk.hpp"
#include "war/spies.hpp"

namespace lattice::encounters {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

struct Entry {
    std::int64_t cx, cy;
    Id id;         // a character, or an army
    bool army;
    Id faction;
    double x, y;
    bool share, raider, patrol, at_war;
    Id spying = kNone;  // the faction a spy on a job is spying on (SYS-17)
};

bool in_space(const Character& c) {
    return c.alive && c.planet == kNone && !c.route.empty() && c.battle == kNone && c.route[at(c.leg)].kind == LegKind::Space;
}

// The merchant a group is led by: an escort's merchant, else itself.
Id leader(const World& w, Id id) {
    const Id m = w.characters[at(id)].escorting;
    return m != kNone ? m : id;
}

void engage(World& w, Id attacker, Id quarry, double x, double y, bool raid, Observer* observer) {
    Rng& rng = w.rng[Stream::Combat];
    // The chances are per hour, rolled per step (TIM-6): over an hour in range the quarry
    // is caught with chance engage_p, less evade x its speed edge if it's the faster.
    const double hours = static_cast<double>(w.config.time.space_step_minutes) / 60.0;
    const double engage = w.config.space.engage_p, per_step = 1 - std::pow(1 - engage, hours);
    if (!rng.chance(per_step)) return;
    quarry = leader(w, quarry);
    Character& q = w.characters[at(quarry)];
    Character& a = w.characters[at(attacker)];
    if (q.battle != kNone || a.battle != kNone) return;
    // After a fight neither side is set on again for a while: the quarry gets clear, the
    // raider sees to its prize.
    const Time cooldown = static_cast<Time>(w.config.space.engage_cooldown_hours * kHour);
    if ((a.last_engaged != kNever && w.now - a.last_engaged < cooldown) || (q.last_engaged != kNever && w.now - q.last_engaged < cooldown)) {
        return;
    }
    const double vq = ships::fleet(w, q).speed, va = ships::fleet(w, a).speed;
    if (vq > va) {
        // Caught a step with chance 1 - (1 - caught an hour)^hours, the engage roll taken.
        const double hourly = engage * (1 - w.config.space.evade * (vq - va) / vq);
        const double caught = 1 - std::pow(1 - hourly, hours);
        if (rng.chance(1 - caught / per_step)) return;  // it slips away
    }
    std::vector<Id> attackers = missions::party(w, attacker, x, y, w.config.space.detect_range), defenders{quarry};  // PIR-23
    if (q.escort != kNone) defenders.push_back(q.escort);
    // Only a fight it would stand in (SYS-14, engagement round).
    if (!combat::would_engage(w, attackers, defenders, x, y)) return;
    q.last_engaged = w.now;
    for (Id f : attackers) w.characters[at(f)].last_engaged = w.now;
    if (raid && a.pirate) risk::seen_raiding(w, attacker, x, y);
    // Pirates would sooner be paid, and so would most of those they catch (PIR-25).
    // A sure catch they'd sooner have whole.
    const double lost = raid && a.pirate && q.army == kNone ? combat::chance_lost(w, defenders, attackers, x, y) : 0;
    if (lost > 0 && pirates::would_pay(w, q, lost) && !rng.chance(w.config.pirate.tribute_sure * lost)) {
        pirates::pay_tribute(w, quarry, attacker, observer);
        risk::add_raid(w, x, y);
        ++w.ledger.raids;
        return;
    }
    combat::start_in_space(w, attackers, defenders, x, y, observer);
    if (raid) {
        risk::add_raid(w, x, y);
        ++w.ledger.raids;
        if (observer) {
            observer->log(w.now, "ship.raided", quarry,
                          "by " + std::to_string(attacker) + (a.pirate ? " pirate" : " enemy") + (chars::trading(q) ? " trading" : " other") +
                              (q.cargo_qty > 0 ? " loaded" : " empty") + (q.escort != kNone ? " escorted" : " alone"));
        }
    }
}

void sight(World& w, Id who, const Army& a, Id army, double x, double y, Observer* observer) {
    Character& c = w.characters[at(who)];
    if (observer && std::none_of(c.facts.sightings.begin(), c.facts.sightings.end(), [&](const Sighting& o) { return o.army == army; })) {
        observer->log(w.now, "army.sighted", army,
                      "by " + std::to_string(who) + " in space for " + std::to_string(a.target) + " faction " +
                          std::to_string(chars::faction_of(w, c)) + " scout " +
                          std::to_string(c.mission != kNone && w.missions[at(c.mission)].kind == MissionKind::Scout));
    }
    const Sighting s{.army = army, .time = w.now, .x = x, .y = y, .target = a.target, .faction = fealty::root_of(w, a.home),
                     .power = armies::power(w, a)};
    info::add_sighting(c.facts, s);
    if (c.mission != kNone && w.missions[at(c.mission)].kind == MissionKind::Scout) {
        info::add_sighting(w.missions[at(c.mission)].packet, s);
        missions::scout_saw(w, who, s);
    }
    ++w.ledger.sightings;
}

}  // namespace

void sweep(World& w, Id id, Id sector, Observer* observer) {
    for (Id army = 0; army < static_cast<Id>(w.armies.size()); ++army) {
        const Army& a = w.armies[at(army)];
        if (!a.alive || a.planet != kNone || a.route.empty() || a.members.empty()) continue;
        const auto [x, y] = armies::position(w, a);
        if (risk::sector_at(w.map, x, y) == sector) sight(w, id, a, army, x, y, observer);
    }
}

void look_out(World& w, Id id, Id root, double x, double y, Observer* observer) {
    constexpr double kSeen = 0.45;  // sector widths: about where the game puts a fleet on screen
    for (Id army = 0; army < static_cast<Id>(w.armies.size()); ++army) {
        const Army& a = w.armies[at(army)];
        if (!a.alive || a.members.empty() || !diplomacy::at_war(w, root, fealty::root_of(w, a.home))) continue;
        if (a.planet == kNone && a.node == kNone && (a.route.empty() || a.route[at(a.leg)].kind != LegKind::Space)) continue;
        const auto [ax, ay] = armies::position(w, a);
        if (std::hypot(ax - x, ay - y) <= kSeen) sight(w, id, a, army, ax, ay, observer);
    }
}

void step(World& w, Observer* observer) {
    const double r = w.config.space.detect_range;
    const double step_days = static_cast<double>(w.config.time.space_step_minutes * kMinute) / kDay;
    const Time cooldown = static_cast<Time>(w.config.space.meet_cooldown_hours * kHour);
    std::vector<Entry> entries;
    auto cell = [&](double v) { return static_cast<std::int64_t>(std::floor(v / r)); };
    // Everyone in open space, then only those something could happen to. Anyone near a
    // raider is someone something could happen to.
    const Time rest = static_cast<Time>(w.config.space.engage_cooldown_hours * kHour);
    std::vector<Entry> all;
    std::vector<std::pair<std::int64_t, std::int64_t>> hot;
    // Whether each root is at war, worked out once a step: -1 not yet.
    std::vector<std::int8_t> warring(w.planets.size(), -1);
    std::vector<std::pair<Id, double>> ambushed;  // by unnamed pirates (PIR-20), and how strong
    auto at_war_now = [&](Id root) {
        std::int8_t& known = warring[at(root)];
        if (known < 0) known = diplomacy::enemies(w, root).empty() ? 0 : 1;
        return known == 1;
    };
    for (Id id = 0; id < static_cast<Id>(w.characters.size()); ++id) {
        const Character& c = w.characters[at(id)];
        if (!in_space(c) || c.staged || is_player(w, id)) continue;  // the rendered game's (ARC-13)
        const Id faction = chars::faction_of(w, c);
        const bool raider = c.activity == Activity::Raiding, patrol = c.activity == Activity::Patrolling;
        const bool share = faction >= 0 && w.now - c.last_meet >= cooldown;
        const bool at_war = faction >= 0 && at_war_now(faction);
        const bool scout = c.mission != kNone && w.missions[at(c.mission)].kind == MissionKind::Scout;
        const auto [x, y] = move::position(w, c);
        if (raider) {
            risk::add_hostile(w, x, y, step_days);
            for (std::int64_t dx = -1; dx <= 1; ++dx) {
                for (std::int64_t dy = -1; dy <= 1; ++dy) hot.emplace_back(cell(x) + dx, cell(y) + dy);
            }
        }
        if (patrol) risk::add_patrol(w, x, y, step_days);
        if (patrol) missions::track(w, id, step_days);  // PIR-23
        if (c.cargo_qty > 0 && !raider && !patrol && !c.pirate && c.army == kNone && w.config.risk.ambush > 0) {
            const double danger = w.risk[at(risk::sector_at(w.map, x, y))].risk;
            if (danger > 0 && !pirates::spares(w, c) && (c.last_engaged == kNever || w.now - c.last_engaged >= rest) &&
                w.rng[Stream::Combat].chance(1 - std::exp(-w.config.risk.ambush * danger * step_days))) {
                ambushed.emplace_back(id, w.config.hunt.power * std::min(danger, w.config.hunt.risk_max));
            }
        }
        all.push_back({cell(x), cell(y), id, false, faction, x, y, share, raider, patrol, at_war || scout || c.flagged != kNone,
                       spies::target_faction(w, c)});
    }
    std::sort(hot.begin(), hot.end());
    for (const Entry& e : all) {
        const bool near_raider = std::binary_search(hot.begin(), hot.end(), std::pair{e.cx, e.cy});
        if (e.share || e.raider || e.patrol || e.at_war || near_raider || e.spying != kNone) entries.push_back(e);
    }
    for (Id id = 0; id < static_cast<Id>(w.armies.size()); ++id) {
        const Army& a = w.armies[at(id)];
        if (!a.alive || a.planet != kNone || a.route.empty() || a.route[at(a.leg)].kind != LegKind::Space) continue;
        const auto [x, y] = armies::position(w, a);
        entries.push_back({cell(x), cell(y), id, true, fealty::root_of(w, a.home), x, y, false, false, false, false, kNone});
    }
    auto key = [](const Entry& e) { return std::tuple{e.cx, e.cy, e.army, e.id}; };
    std::sort(entries.begin(), entries.end(), [&](const Entry& a, const Entry& b) { return key(a) < key(b); });

    for (std::size_t i = 0; i < entries.size(); ++i) {
        const Entry a = entries[i];
        for (std::int64_t dx = -1; dx <= 1; ++dx) {
            for (std::int64_t dy = -1; dy <= 1; ++dy) {
                const std::pair want{a.cx + dx, a.cy + dy};
                auto it = std::lower_bound(entries.begin(), entries.end(), want, [](const Entry& e, const std::pair<std::int64_t, std::int64_t>& k) {
                    return std::pair{e.cx, e.cy} < k;
                });
                for (; it != entries.end() && std::pair{it->cx, it->cy} == want; ++it) {
                    const Entry& b = *it;
                    if (std::tie(b.army, b.id) <= std::tie(a.army, a.id)) continue;  // each pair once
                    if (std::hypot(b.x - a.x, b.y - a.y) > r) continue;
                    if (a.army && b.army) continue;  // armies don't meet in the field yet
                    if (a.army || b.army) {
                        const Entry& ship = a.army ? b : a;
                        const Entry& army = a.army ? a : b;
                        if (ship.faction != army.faction) sight(w, ship.id, w.armies[at(army.id)], army.id, army.x, army.y, observer);
                        continue;
                    }
                    if (a.share && b.share && a.faction == b.faction) chars::detected(w, a.id, b.id);
                    // A spy meeting a ship of the faction it's spying on: an exposure (SYS-17),
                    // at most once per space.meet_cooldown_hours, as members share (SYS-15).
                    for (const auto& [spy, other] : {std::pair{&a, &b}, std::pair{&b, &a}}) {
                        Character& sc = w.characters[at(spy->id)];
                        if (spy->spying == kNone || spy->spying != other->faction || sc.mission == kNone) continue;
                        if (w.now - sc.last_seen < cooldown) continue;
                        sc.last_seen = w.now;
                        if (suspicion::expose(w, spy->id, w.config.sus.ship, 0)) spies::caught(w, spy->id, other->faction, kNone, observer);
                    }
                    // Hostile meetings: pirates attack anyone below neutral with them (PIR-9),
                    // lawful patrols attack pirates, and at war, as the attacker believes
                    // (DIP-5).
                    auto hostile = [&](const Entry& from, const Entry& to) {
                        const Character& x = w.characters[at(from.id)];
                        const Character& y = w.characters[at(to.id)];
                        if (x.pirate) return pirates::attacks(w, x, y);
                        if (y.pirate) return true;
                        if (y.flagged != kNone && y.flagged == from.faction) return true;  // a caught spy (SYS-17)
                        return from.faction >= 0 && to.faction >= 0 && from.faction != to.faction &&
                               info::believes_war(x.facts, from.faction, to.faction);
                    };
                    const double mx = (a.x + b.x) / 2, my = (a.y + b.y) / 2;
                    // A pirate meeting a bold independent offers it a run first (PIR-13).
                    if (w.characters[at(a.id)].pirate && !w.characters[at(b.id)].pirate) smuggling::offer(w, a.id, b.id, observer);
                    if (w.characters[at(b.id)].pirate && !w.characters[at(a.id)].pirate) smuggling::offer(w, b.id, a.id, observer);
                    const bool a_wanted = a.raider || w.characters[at(a.id)].flagged != kNone;
                    const bool b_wanted = b.raider || w.characters[at(b.id)].flagged != kNone;
                    // A patrol engages a raider hostile to it either way: one that switched its
                    // employer's gate off is an enemy before the news of the war arrives
                    // (alarm round).
                    if (a.patrol && b_wanted && (hostile(a, b) || hostile(b, a))) engage(w, a.id, b.id, mx, my, false, observer);
                    else if (b.patrol && a_wanted && (hostile(b, a) || hostile(a, b))) engage(w, b.id, a.id, mx, my, false, observer);
                    else if (a.raider && !b.raider && hostile(a, b)) engage(w, a.id, b.id, mx, my, true, observer);
                    else if (b.raider && !a.raider && hostile(b, a)) engage(w, b.id, a.id, mx, my, true, observer);
                }
            }
        }
    }
    // Unnamed pirates last, for those still under way with something to take (PIR-20).
    for (const auto& [id, power] : ambushed) {
        const Character& c = w.characters[at(id)];
        if (!in_space(c) || c.cargo_qty <= 0) continue;
        const double own = ships::fleet(w, c).combat + (c.escort != kNone ? ships::fleet(w, w.characters[at(c.escort)]).combat : 0);
        const double lost = 1 - combat::slip_chance(w.config, ships::fleet(w, c).speed);
        if (own < power && pirates::would_pay(w, c, lost) && !w.rng[Stream::Combat].chance(w.config.pirate.tribute_sure * lost)) pirates::pay_tribute(w, id, kNone, observer);  // PIR-25
        else combat::ambush(w, id, power, observer);
    }
}

}  // namespace lattice::encounters
