#include "lattice_sim.hpp"

#include <cmath>

#include <string>

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <godot_cpp/variant/vector2i.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include "lattice/market.hpp"
#include "lattice/config.hpp"
#include "lattice/save.hpp"
#include "lattice/port.hpp"
#include "lattice/stage.hpp"
#include "lattice/talk.hpp"

namespace godot {

bool LatticeSim::start(int64_t seed, const String& config_toml) {
    try {
        const CharString text = config_toml.utf8();
        lattice::Config config = lattice::parse_config(text.get_data(), "config");
        world_ = std::make_unique<lattice::World>(lattice::new_world(config, static_cast<uint64_t>(seed)));
        carry_ = 0.0;
        died_.clear();
        count_the_dead(false);
        return true;
    } catch (const std::exception& e) {
        UtilityFunctions::push_error(String("LatticeSim.start: ") + e.what());
        return false;
    }
}

String LatticeSim::full_config(const String& config_toml) {
    try {
        const CharString text = config_toml.utf8();
        return String::utf8(lattice::to_toml(lattice::parse_config(text.get_data(), "config")).c_str());
    } catch (const std::exception& e) {
        UtilityFunctions::push_error(String("LatticeSim.full_config: ") + e.what());
        return "";
    }
}

bool LatticeSim::save(const String& path) const {
    if (!require_world("save")) return false;
    try {
        lattice::save_world_file(*world_, path.utf8().get_data());
        return true;
    } catch (const std::exception& e) {
        UtilityFunctions::push_error(String("LatticeSim.save: ") + e.what());
        return false;
    }
}

bool LatticeSim::load(const String& path) {
    try {
        world_ = std::make_unique<lattice::World>(lattice::load_world_file(path.utf8().get_data()));
        carry_ = 0.0;
        died_.clear();
        alive_.clear();   // another world's dead aren't this one's
        count_the_dead(false);
        return true;
    } catch (const std::exception& e) {
        UtilityFunctions::push_error(String("LatticeSim.load: ") + e.what());
        return false;
    }
}

void LatticeSim::advance(double real_seconds) {
    if (!require_world("advance") || !(real_seconds > 0)) return;
    carry_ += real_seconds * static_cast<double>(lattice::kDay) / world_->config.time.real_seconds_per_day;
    const double whole = std::floor(carry_);
    carry_ -= whole;
    lattice::advance(*world_, static_cast<lattice::Time>(whole));
    count_the_dead(true);
}

void LatticeSim::advance_game_seconds(int64_t game_seconds) {
    if (!require_world("advance_game_seconds") || game_seconds <= 0) return;
    lattice::advance(*world_, game_seconds);
    // A long run at once, as when a world is made ready: who died in it, and when, is nobody's news.
    count_the_dead(game_seconds <= lattice::kDay);
}

// Brings the list of who's alive up to date. tell: those who've died since it was last done are news.
void LatticeSim::count_the_dead(bool tell) {
    constexpr std::size_t kKept = 64;
    if (!world_) return;
    const std::size_t n = world_->characters.size();
    if (world_->ledger.deaths == deaths_ && alive_.size() == n) return;
    for (std::size_t i = 0; i < n; ++i) {
        const bool alive = world_->characters[i].alive;
        if (tell && !alive && (i >= alive_.size() || alive_[i])) died_.insert(died_.begin(), {static_cast<lattice::Id>(i), world_->now});
        if (i < alive_.size()) alive_[i] = alive;
        else alive_.push_back(alive);
    }
    alive_.resize(n);
    if (died_.size() > kKept) died_.resize(kKept);
    deaths_ = world_->ledger.deaths;
}

Dictionary LatticeSim::snapshot() const {
    Dictionary d;
    if (!world_) return d;
    d["time"] = world_->now;
    d["day"] = lattice::day_of(world_->now);
    d["seed"] = static_cast<int64_t>(world_->seed);
    d["events_processed"] = static_cast<int64_t>(world_->events_processed);
    d["queue_size"] = static_cast<int64_t>(world_->events.size());
    double population = 0, money = 0;
    for (const lattice::Planet& p : world_->planets) population += p.population, money += p.treasury;
    d["planets"] = static_cast<int64_t>(world_->planets.size());
    d["population"] = population;
    int64_t characters = 0;
    for (const lattice::Character& c : world_->characters) characters += c.alive;
    d["characters"] = characters;
    d["money"] = money;
    return d;
}

namespace {

Vector2 at(double x, double y) { return Vector2(static_cast<real_t>(x), static_cast<real_t>(y)); }

PackedInt32Array ids(const std::vector<lattice::Id>& v) {
    PackedInt32Array out;
    for (lattice::Id id : v) out.push_back(id);
    return out;
}

}  // namespace

Array LatticeSim::people() const {
    Array out;
    if (!world_) return out;
    for (lattice::Id s = 0; s < static_cast<lattice::Id>(world_->map.sectors.size()); ++s) {
        Dictionary e;
        PackedFloat32Array shares;
        for (const double share : lattice::stage::sector_shares(*world_, s)) shares.push_back(static_cast<float>(share));
        e["shares"] = shares;
        e["culture"] = lattice::stage::sector_people(*world_, s);
        out.push_back(e);
    }
    return out;
}

Dictionary LatticeSim::map() const {
    Dictionary d;
    if (!require_world("map")) return d;
    const lattice::Map& m = world_->map;
    d["size"] = Vector2i(m.width, m.height);
    Array sectors, systems, planets, groups, nodes, edges, hops;
    for (const lattice::Sector& s : m.sectors) {
        Dictionary e;
        e["coord"] = Vector2i(s.col, s.row);
        e["position"] = at(s.x, s.y);
        e["region"] = s.region;
        e["system"] = s.system;
        e["culture"] = lattice::stage::sector_culture(*world_, static_cast<lattice::Id>(sectors.size()));  // WLD-27
        sectors.push_back(e);
    }
    for (const lattice::System& s : m.systems) {
        Dictionary e;
        e["sector"] = s.sector;
        e["position"] = at(s.x, s.y);
        e["fringe"] = s.fringe;
        e["planets"] = ids(s.planets);
        systems.push_back(e);
    }
    for (const lattice::Planet& p : world_->planets) {
        Dictionary e;
        e["sector"] = p.sector;
        e["system"] = p.system;
        e["group"] = p.group;
        e["moon_of"] = p.moon_of;
        e["position"] = at(p.x, p.y);
        e["region"] = p.region;
        e["fringe"] = p.fringe;
        e["culture"] = lattice::stage::planet_culture(*world_, static_cast<lattice::Id>(planets.size()));  // whose ships it builds (MIL-34)
        e["authority"] = lattice::stage::authority_planet(*world_, static_cast<lattice::Id>(planets.size()));  // FAC-13
        planets.push_back(e);
    }
    for (const lattice::Group& g : m.groups) {
        Dictionary e;
        e["planets"] = ids(g.planets);
        e["holder"] = g.holder;
        e["node"] = g.node;
        e["lanes"] = ids(g.lanes);
        groups.push_back(e);
    }
    for (const lattice::LatticeNode& n : m.nodes) {
        Dictionary e;
        e["junction"] = n.kind == lattice::NodeKind::Junction;
        e["rest"] = n.kind == lattice::NodeKind::Rest;  // an exit where nobody lives (GEN-4)
        e["bend"] = n.kind == lattice::NodeKind::Bend;
        e["mouth"] = n.kind == lattice::NodeKind::Mouth;  // on no road: where the lane to a planet off the Lattice starts (WLD-26)
        e["planet"] = n.planet;
        e["position"] = at(n.x, n.y);
        e["group"] = n.group;
        nodes.push_back(e);
    }
    const auto lane = [](const auto& l) {
        Dictionary e;
        e["a"] = l.a;
        e["b"] = l.b;
        e["length"] = l.length;
        return e;
    };
    for (const lattice::LatticeEdge& l : m.edges) edges.push_back(lane(l));
    for (const lattice::HopLane& l : m.hop_lanes) hops.push_back(lane(l));
    d["sectors"] = sectors;
    d["systems"] = systems;
    d["planets"] = planets;
    d["groups"] = groups;
    d["nodes"] = nodes;
    d["edges"] = edges;
    d["hops"] = hops;
    return d;
}

PackedInt32Array LatticeSim::owners() const {
    PackedInt32Array out;
    if (!require_world("owners")) return out;
    for (std::size_t p = 0; p < world_->planets.size(); ++p) {
        lattice::Id root = static_cast<lattice::Id>(p);
        if (world_->planets[p].pirate) {
            root = lattice::kPirates;
        } else {
            while (world_->planets[static_cast<std::size_t>(root)].liege != lattice::kNone) root = world_->planets[static_cast<std::size_t>(root)].liege;
        }
        out.push_back(root);
    }
    return out;
}

Dictionary LatticeSim::planet(int64_t id) const {
    Dictionary d;
    if (!world_ || id < 0 || id >= static_cast<int64_t>(world_->planets.size())) return d;
    const lattice::Planet& p = world_->planets[static_cast<std::size_t>(id)];
    d["sector"] = p.sector;
    d["region"] = p.region;
    d["fringe"] = p.fringe;
    d["position"] = Vector2(static_cast<real_t>(p.x), static_cast<real_t>(p.y));
    d["population"] = p.population;
    d["happiness"] = p.happiness;
    d["order"] = p.order;  // PRD-22
    d["stations"] = p.levels[static_cast<std::size_t>(lattice::Project::Stations)];  // the level of its outer defences (PRD-21)
    d["treasury"] = p.treasury;
    d["wealth"] = p.treasury + p.citizens;
    d["governor"] = p.governor;
    // The levels of both its layers of defences: its stations and what's on the ground (MIL-25).
    d["defence"] = p.levels[static_cast<std::size_t>(lattice::Project::Stations)] + p.levels[static_cast<std::size_t>(lattice::Project::Planetary)];
    // What it makes for sale, most by value first; what it puts little work into isn't worth a mention.
    std::vector<std::pair<double, lattice::Good>> made;
    for (const lattice::Good g : p.makes) {
        if (g >= lattice::kGoodCount || p.labour[static_cast<std::size_t>(g)] < 0.1) continue;
        made.emplace_back(-lattice::market::full_output(world_->config, p, g) * p.labour[static_cast<std::size_t>(g)] * lattice::market::price(world_->config, p, g), g);
    }
    std::sort(made.begin(), made.end());
    PackedStringArray exports;
    for (const auto& [value, g] : made) exports.push_back(String(std::string(lattice::good_name(g)).c_str()));
    d["exports"] = exports;
    d["makes"] = p.makes[0] < lattice::kGoodCount ? String(std::string(lattice::good_name(p.makes[0])).c_str()) : String();
    d["fuel_price"] = lattice::market::price(world_->config, p, lattice::kFuel);  // ECO-11
    Dictionary prices;
    for (int g = 0; g < lattice::kLawfulGoodCount; ++g) {
        const auto good = static_cast<lattice::Good>(g);
        prices[String(std::string(lattice::good_name(good)).c_str())] = lattice::market::price(world_->config, p, good);
    }
    d["prices"] = prices;
    return d;
}

double LatticeSim::clock() const { return world_ ? static_cast<double>(world_->now) + carry_ : 0.0; }

Array LatticeSim::hulls() const {
    Array out;
    if (!require_world("hulls")) return out;
    const auto& s = world_->config.ship;
    for (int k = 0; k < lattice::kShipClassCount; ++k) {
        const auto& base = s.classes[static_cast<std::size_t>(k)];
        const lattice::ShipKind& kind = lattice::kShipKinds[static_cast<std::size_t>(k)];
        Dictionary e;
        e["class"] = k;
        e["combat"] = base.combat;
        e["cargo"] = base.cargo;
        e["speed"] = base.speed;
        e["price"] = base.price;
        e["drive"] = kind.drive;
        e["culture"] = static_cast<int>(kind.culture);  // 0 the Authority's, then Smaxian, Traxian, Flaxian (MIL-34)
        e["like"] = static_cast<int>(kind.as);          // the Authority's ship whose place it takes
        out.push_back(e);
    }
    return out;
}

namespace {

Dictionary traveller_dict(const lattice::World& w, const lattice::stage::Traveller& t) {
    const auto place = [](const lattice::stage::Place& p) {
        Dictionary e;
        e["position"] = at(p.x, p.y);
        e["planet"] = p.planet;
        e["node"] = p.node;
        e["road"] = p.road;
        return e;
    };
    const lattice::Character& c = w.characters[static_cast<std::size_t>(t.leader)];
    Array ships;
    for (const lattice::stage::Ship& s : t.ships) {
        const lattice::ShipVariant& v = w.map.variants[static_cast<std::size_t>(s.variant)];
        Dictionary e;
        e["owner"] = s.owner;
        e["slot"] = s.slot;
        e["class"] = static_cast<int>(v.cls);
        e["towed"] = s.towed;
        ships.push_back(e);
    }
    Dictionary e;
    e["leader"] = t.leader;
    e["army"] = t.army;
    e["name"] = String::utf8(c.name.c_str());
    e["ships"] = ships;
    e["speed"] = t.speed;
    e["faction"] = t.faction;
    e["pirate"] = c.pirate;
    e["kind"] = static_cast<int>(t.kind);
    e["seq"] = t.seq;
    e["leg"] = t.leg;
    e["from"] = place(t.from);
    e["to"] = place(t.to);
    e["position"] = at(t.x, t.y);
    e["depart"] = t.depart;
    e["arrive"] = t.arrive;
    e["wait"] = t.wait;
    e["held"] = t.held == lattice::kNever ? int64_t{-1} : t.held;
    e["battle"] = t.battle;
    e["side"] = t.side;
    e["staged"] = t.staged;
    e["gate"] = t.gate;
    e["lane_planet"] = t.lane_planet;
    e["outbound"] = t.outbound;
    e["dark"] = t.dark;
    e["lane_from"] = t.lane_from;
    e["lane_to"] = t.lane_to;
    e["lane_road"] = t.lane_road;
    e["nodes"] = ids(t.nodes);
    e["bound"] = t.bound;
    e["action"] = t.army != lattice::kNone ? static_cast<int>(t.action) : -1;
    e["target"] = t.target;
    e["guard"] = t.guard;
    return e;
}

Array traveller_dicts(const lattice::World& w, const std::vector<lattice::stage::Traveller>& list) {
    Array out;
    for (const lattice::stage::Traveller& t : list) out.push_back(traveller_dict(w, t));
    return out;
}

}  // namespace

Array LatticeSim::travellers(const Vector2& position, double range, bool on_lattice) const {
    if (!require_world("travellers")) return Array();
    return traveller_dicts(*world_, lattice::stage::travellers(*world_, position.x, position.y, range, on_lattice));
}

Array LatticeSim::in_port(int64_t planet) const {
    if (!require_world("in_port") || planet < 0 || planet >= static_cast<int64_t>(world_->planets.size())) return Array();
    return traveller_dicts(*world_, lattice::stage::in_port(*world_, static_cast<lattice::Id>(planet)));
}

Dictionary LatticeSim::setting_out(int64_t army) const {
    if (!require_world("setting_out") || army < 0 || army >= static_cast<int64_t>(world_->armies.size())) return Dictionary();
    const lattice::stage::Traveller t = lattice::stage::setting_out(*world_, static_cast<lattice::Id>(army));
    return t.leader == lattice::kNone ? Dictionary() : traveller_dict(*world_, t);
}

Dictionary LatticeSim::character(int64_t id) const {
    Dictionary d;
    if (!known(id, "character")) return d;
    static constexpr const char* kActivities[] = {"idle", "governing", "trading", "exploring", "mission", "serving", "army",
                                                  "raiding", "escorting", "patrolling", "renouncing", "spying", "stewarding"};
    const lattice::Character& c = world_->characters[static_cast<std::size_t>(id)];
    d["name"] = String::utf8(c.name.c_str());
    d["alive"] = c.alive;
    d["planet"] = c.planet;
    d["governs"] = c.governs;
    d["stewards"] = c.stewards;
    d["pirate"] = c.pirate;
    d["faction"] = lattice::stage::faction(*world_, static_cast<lattice::Id>(id));
    d["activity"] = kActivities[static_cast<std::size_t>(c.activity)];
    d["mission"] = c.mission != lattice::kNone ? static_cast<int>(world_->missions[static_cast<std::size_t>(c.mission)].kind) : -1;
    d["bound"] = c.route.empty() ? lattice::kNone : c.route.back().to_planet;
    d["good"] = c.cargo_qty > 0 ? String(std::string(lattice::good_name(c.cargo_good)).c_str()) : String();
    d["cargo"] = c.cargo_qty;
    d["ships"] = static_cast<int64_t>(c.ships.size());
    d["combat"] = lattice::stage::group_power(*world_, static_cast<lattice::Id>(id));
    d["reputation"] = c.reputation;
    d["wealth"] = c.wealth;
    return d;
}

int64_t LatticeSim::join(int64_t planet) {
    if (!require_world("join") || planet < 0 || planet >= static_cast<int64_t>(world_->planets.size())) return lattice::kNone;
    // Whoever the call's for, new or starting over. With nobody yet, it's the first player.
    const lattice::Id me = for_whom();
    return me == lattice::kNone ? lattice::stage::join(*world_, static_cast<lattice::Id>(planet)) : lattice::stage::start_over(*world_, me, static_cast<lattice::Id>(planet));
}

int64_t LatticeSim::add_player(int64_t planet) {
    if (!require_world("add_player") || planet < 0 || planet >= static_cast<int64_t>(world_->planets.size())) return lattice::kNone;
    return lattice::stage::join(*world_, static_cast<lattice::Id>(planet));
}

Array LatticeSim::players() const {
    Array out;
    if (!world_) return out;
    for (const lattice::Player& p : world_->players) out.push_back(static_cast<int64_t>(p.character));
    return out;
}

Variant LatticeSim::call_for(int64_t player, const StringName& method, const Array& args) {
    if (!require_world("call_for")) return Variant();
    if (!lattice::is_player(*world_, static_cast<lattice::Id>(player))) {
        UtilityFunctions::push_error("LatticeSim.call_for: ", player, " is no player");
        return Variant();
    }
    const lattice::Id was = acting_;
    acting_ = static_cast<lattice::Id>(player);
    Variant out = callv(method, args);
    // The call may have given them a new character (join): whoever was being spoken for still is.
    acting_ = was;
    return out;
}

Dictionary LatticeSim::player() const {
    Dictionary d;
    if (!world_ || for_whom() == lattice::kNone) return d;
    d = character(for_whom());
    d["id"] = for_whom();
    const lattice::Character& c = world_->characters[static_cast<std::size_t>(for_whom())];
    d["flagged"] = c.flagged;
    d["strength"] = lattice::stage::group_power(*world_, for_whom());
    d["hold"] = lattice::port::hold(*world_, for_whom());
    d["room"] = lattice::port::room(*world_, for_whom());
    d["sealed"] = lattice::port::sealed(*world_, for_whom());
    d["cost"] = c.cargo_cost;
    d["cover"] = c.cover;
    d["jobs_done"] = c.missions_done;
    d["pirates"] = lattice::stage::pirates_opinion(*world_, for_whom());
    if (!c.ships.empty()) {
        const lattice::ShipVariant& v = world_->map.variants[static_cast<std::size_t>(c.ships[0])];
        d["class"] = static_cast<int>(v.cls);
        d["drive"] = v.lattice_drive;
        d["resale"] = lattice::port::trade_in_value(*world_, for_whom());
        d["parts"] = String(lattice::port::parts_of(*world_, for_whom(), 0).c_str());
    }
    // Their whole fleet, the one they fly first (MIL-32).
    Array fleet;
    for (std::size_t i = 0; i < c.ships.size(); ++i) {
        const lattice::ShipVariant& v = world_->map.variants[static_cast<std::size_t>(c.ships[i])];
        const char* why = lattice::port::why_not_sell(*world_, for_whom(), i);
        Dictionary s;
        s["class"] = static_cast<int>(v.cls);
        s["drive"] = v.lattice_drive;
        s["cargo"] = v.cargo;
        s["parts"] = String(lattice::port::parts_of(*world_, for_whom(), i).c_str());  // what's been changed on its mounts (MIL-37)
        s["resale"] = lattice::port::trade_in_value(*world_, for_whom(), i);
        s["why"] = String(why ? why : "");  // why it can't be sold here
        fleet.push_back(s);
    }
    d["fleet"] = fleet;
    d["back"] = world_->config.ship.resale;  // the share of its price a yard gives for what it buys
    d["most_ships"] = world_->config.fleet.max_ships;
    d["enemies"] = ids(lattice::stage::enemies(*world_, for_whom()));
    d["prowess"] = lattice::kept(*world_, for_whom()).prowess;
    return d;
}

namespace {

Dictionary service_dict(const lattice::port::Service& s) {
    Dictionary d;
    if (s.lord == lattice::kNone) return d;
    d["lord"] = s.lord;
    d["planet"] = s.planet;
    d["pay"] = s.pay;
    d["bonus"] = s.bonus;
    d["months"] = s.months;
    d["missed"] = s.missed;
    d["why"] = String(s.why ? s.why : "");
    return d;
}

}  // namespace

Dictionary LatticeSim::service() const { return world_ && for_whom() != lattice::kNone ? service_dict(lattice::port::service(*world_, for_whom())) : Dictionary(); }

Dictionary LatticeSim::terms() const { return world_ && for_whom() != lattice::kNone ? service_dict(lattice::port::terms(*world_, for_whom())) : Dictionary(); }

bool LatticeSim::swear() { return require_world("swear") && lattice::port::swear(*world_, for_whom()); }

bool LatticeSim::resign() { return require_world("resign") && lattice::port::resign(*world_, for_whom()); }

bool LatticeSim::take_orders() { return require_world("take_orders") && lattice::port::take_orders(*world_, for_whom()); }

void LatticeSim::refuse_orders() {
    if (require_world("refuse_orders")) lattice::port::refuse_orders(*world_, for_whom());
}

void LatticeSim::fit(int64_t ship_class) {
    if (!require_world("fit") || ship_class < 0 || ship_class >= lattice::kShipClassCount) return;
    lattice::stage::fit(*world_, for_whom(), static_cast<lattice::ShipClass>(ship_class));
}

void LatticeSim::grant(double money) {
    if (require_world("grant")) lattice::stage::grant(*world_, for_whom(), money);
}

void LatticeSim::place(const Vector2& position, bool on_lattice) {
    if (require_world("place")) lattice::stage::place(*world_, for_whom(), position.x, position.y, on_lattice);
}

Dictionary LatticeSim::dock(int64_t planet) {
    Dictionary d;
    if (!require_world("dock") || planet < 0 || planet >= static_cast<int64_t>(world_->planets.size())) return d;
    const lattice::port::Settled s = lattice::stage::dock(*world_, for_whom(), static_cast<lattice::Id>(planet));
    if (s.scrap > 0) d["scrap"] = s.scrap;
    if (s.mission == lattice::kNone) return d;
    d["kind"] = static_cast<int>(s.kind);
    d["done"] = s.done;
    d["pay"] = s.pay;
    d["owed"] = s.owed;
    return d;
}

namespace {

String good_text(lattice::Good g) { return g < lattice::kGoodCount ? String(std::string(lattice::good_name(g)).c_str()) : String(); }

Dictionary deal(const lattice::port::Deal& x) {
    Dictionary d;
    d["qty"] = x.qty;
    d["money"] = x.money;
    return d;
}

// Days are game days.
Dictionary job_dict(const lattice::World& w, const lattice::port::Job& j) {
    Dictionary d;
    d["id"] = j.id;
    d["kind"] = static_cast<int>(j.kind);
    d["at"] = j.at;
    d["to"] = j.to;
    d["sector"] = j.sector;
    d["sector2"] = j.sector2;
    d["good"] = good_text(j.good);
    d["good_id"] = static_cast<int>(j.good);
    d["qty"] = j.qty;
    d["unit"] = j.unit;
    d["pay"] = j.pay;
    d["days"] = j.days;
    d["mine"] = j.mine;
    d["allowed"] = j.allowed;
    d["rush"] = j.rush;
    d["local"] = j.local;
    d["drive"] = j.drive;
    d["need"] = j.need;
    d["done"] = j.done;
    d["power"] = j.power;
    d["quarry"] = j.quarry;
    d["quarry_name"] = j.quarry != lattice::kNone ? String::utf8(w.characters[static_cast<std::size_t>(j.quarry)].name.c_str()) : String();
    d["seen"] = Vector2(static_cast<float>(j.seen_x), static_cast<float>(j.seen_y));
    d["seen_ago"] = j.seen == lattice::kNever ? -1.0 : static_cast<double>(w.now - j.seen) / lattice::kDay;
    d["seen_at"] = j.seen_at;
    d["over"] = j.over;
    d["found"] = j.found;
    d["danger"] = j.danger;
    d["named"] = j.named;
    d["authority"] = j.authority;
    d["bulk"] = j.bulk;
    d["relief_load"] = j.relief_load;
    d["alone"] = j.alone;
    d["left"] = j.deadline == lattice::kNever ? -1.0 : static_cast<double>(j.deadline - w.now) / lattice::kDay;
    d["outbound"] = j.outbound;
    d["army"] = j.army;
    if (j.army != lattice::kNone) {
        d["guard"] = j.guard;
        d["relief"] = j.relief;
        d["action"] = static_cast<int>(j.action);
        d["army_at"] = j.army_at;
        d["gate"] = j.gate;
        d["army_position"] = Vector2(static_cast<float>(j.army_x), static_cast<float>(j.army_y));
        d["leaves"] = j.leaves;
        d["strength"] = j.strength;
        d["hoped"] = j.hoped;
        d["joined"] = j.joined;
        d["beside"] = j.beside;
        d["served"] = j.served;
        d["earned"] = j.earned;
    }
    d["why"] = String(j.why ? j.why : "");
    return d;
}

}  // namespace

Array LatticeSim::market() const {
    Array out;
    if (!world_) return out;
    for (const lattice::port::Listing& l : lattice::port::market(*world_, for_whom())) {
        Dictionary d;
        const lattice::GoodKind k = lattice::kind_of(l.good);
        d["good"] = static_cast<int>(l.good);
        d["name"] = good_text(l.good);
        d["kind"] = k == lattice::GoodKind::LifeSupport ? 0 : k == lattice::GoodKind::Luxury ? 1 : 2;
        d["buy"] = l.buy;
        d["sell"] = l.sell;
        d["stock"] = l.stock;
        d["best"] = l.best;
        d["best_price"] = l.best_price;
        d["best_days"] = l.best_days;
        d["best_age"] = l.best_age;
        out.push_back(d);
    }
    return out;
}

Dictionary LatticeSim::quote_buy(int64_t good, double qty, double max_unit) const {
    if (!world_ || good < 0 || good >= lattice::kLawfulGoodCount) return deal({});
    return deal(lattice::port::quote_buy(*world_, for_whom(), static_cast<lattice::Good>(good), qty, max_unit));
}

Dictionary LatticeSim::buy(int64_t good, double qty, double max_unit) {
    if (!require_world("buy") || good < 0 || good >= lattice::kLawfulGoodCount) return deal({});
    return deal(lattice::port::buy(*world_, for_whom(), static_cast<lattice::Good>(good), qty, max_unit));
}

Dictionary LatticeSim::sell(double qty) { return require_world("sell") ? deal(lattice::port::sell(*world_, for_whom(), qty)) : deal({}); }

double LatticeSim::dump() { return require_world("dump") ? lattice::port::dump(*world_, for_whom()) : 0; }

Array LatticeSim::yard(bool everything) const {
    Array out;
    if (!world_) return out;
    const double back = lattice::port::trade_in_value(*world_, for_whom());
    for (const lattice::port::Offer& o : lattice::port::yard(*world_, for_whom(), everything)) {
        const lattice::ShipVariant& v = world_->map.variants[static_cast<std::size_t>(o.variant)];
        Dictionary d;
        d["variant"] = o.variant;
        d["class"] = static_cast<int>(v.cls);
        d["drive"] = v.lattice_drive;
        d["cargo"] = v.cargo;
        d["speed"] = v.speed;
        d["combat"] = v.combat;
        d["cost"] = o.cost;
        d["net"] = o.cost - back;
        d["why"] = String(o.why ? o.why : "");
        d["why_add"] = String(o.why_add ? o.why_add : "");
        out.push_back(d);
    }
    return out;
}

bool LatticeSim::buy_ship(int64_t variant, bool everything) { return require_world("buy_ship") && lattice::port::buy_ship(*world_, for_whom(), static_cast<lattice::Id>(variant), everything); }

bool LatticeSim::add_ship(int64_t variant, bool everything) { return require_world("add_ship") && lattice::port::add_ship(*world_, for_whom(), static_cast<lattice::Id>(variant), everything); }

double LatticeSim::sell_ship(int64_t slot) { return require_world("sell_ship") && slot >= 0 ? lattice::port::sell_ship(*world_, for_whom(), static_cast<std::size_t>(slot)) : 0; }

bool LatticeSim::fly(int64_t slot) { return require_world("fly") && slot >= 0 && lattice::port::fly(*world_, for_whom(), static_cast<std::size_t>(slot)); }

bool LatticeSim::sells_part(int64_t culture, int64_t what) const {
    return world_ && culture >= 0 && culture <= lattice::kShipCultureCount && what >= 0 &&
           lattice::port::sells_part(*world_, for_whom(), static_cast<lattice::ShipCulture>(culture), static_cast<std::uint32_t>(what));
}

String LatticeSim::why_not_refit(int64_t slot, double cost) const {
    const char* why = world_ && slot >= 0 ? lattice::port::why_not_refit(*world_, for_whom(), static_cast<std::size_t>(slot), cost) : "It isn't here";
    return String(why ? why : "");
}

bool LatticeSim::refit(int64_t slot, const String& parts, double cost, double worth) {
    return require_world("refit") && slot >= 0 && lattice::port::refit(*world_, for_whom(), static_cast<std::size_t>(slot), parts.utf8().get_data(), cost, worth);
}

double LatticeSim::wing_lost(int64_t slot) { return require_world("wing_lost") && slot > 0 ? lattice::port::wing_lost(*world_, for_whom(), static_cast<std::size_t>(slot)) : 0; }

Dictionary LatticeSim::orders() const {
    Dictionary d;
    if (!world_ || for_whom() == lattice::kNone) return d;
    const lattice::port::Orders o = lattice::port::orders(*world_, for_whom());
    if (!o.any) return d;
    d["taken"] = o.taken;
    d["planet"] = o.planet;
    d["left"] = o.left;
    d["strength"] = o.strength;
    d["why"] = String(o.why ? o.why : "");
    d["job"] = o.job.army != lattice::kNone ? job_dict(*world_, o.job) : Dictionary();
    return d;
}

Array LatticeSim::board() const {
    Array out;
    if (!world_) return out;
    for (const lattice::port::Job& j : lattice::port::board(*world_, for_whom())) out.push_back(job_dict(*world_, j));
    return out;
}

Dictionary LatticeSim::job() const {
    if (!world_) return Dictionary();
    const lattice::port::Job j = lattice::port::job(*world_, for_whom());
    if (j.id == lattice::kNone) return Dictionary();
    Dictionary d = job_dict(*world_, j);
    d["next"] = lattice::port::next_stop(*world_, for_whom());
    return d;
}

bool LatticeSim::accept(int64_t id, int64_t to, int64_t good) {
    if (!require_world("accept")) return false;
    if (id >= 0) return lattice::port::accept(*world_, for_whom(), static_cast<lattice::Id>(id));
    if (good == static_cast<int64_t>(lattice::kGoodCount)) return lattice::port::accept_convoy(*world_, for_whom(), static_cast<lattice::Id>(to));
    if (good < 0 || good >= lattice::kLawfulGoodCount) return false;
    return lattice::port::accept_load(*world_, for_whom(), static_cast<lattice::Id>(to), static_cast<lattice::Good>(good));
}

bool LatticeSim::accept_dispatch(int64_t to) {
    return require_world("accept_dispatch") && lattice::port::accept_dispatch(*world_, for_whom(), static_cast<lattice::Id>(to));
}

bool LatticeSim::enlist(int64_t army) { return require_world("enlist") && lattice::port::enlist(*world_, for_whom(), static_cast<lattice::Id>(army)); }

double LatticeSim::stand_by() { return require_world("stand_by") ? lattice::port::stand_by(*world_, for_whom()) : 0; }

bool LatticeSim::may_leave() const { return world_ && lattice::port::may_leave(*world_, for_whom()); }

Dictionary LatticeSim::ended(int64_t mission) const {
    Dictionary d;
    if (!world_) return d;
    const lattice::port::Ended e = lattice::port::ended(*world_, static_cast<lattice::Id>(mission));
    d["done"] = e.done;
    d["failed"] = e.failed;
    d["earned"] = e.earned;
    d["served"] = e.served;
    return d;
}

PackedInt32Array LatticeSim::army_sends(int64_t army) const {
    if (!world_ || army < 0 || army >= static_cast<int64_t>(world_->armies.size())) return PackedInt32Array();
    return ids(lattice::stage::army_sends(*world_, for_whom(), static_cast<lattice::Id>(army)));
}

void LatticeSim::abandon() {
    if (require_world("abandon")) lattice::port::abandon(*world_, for_whom());
}

Dictionary LatticeSim::seat() const {
    Dictionary d;
    if (!world_ || for_whom() == lattice::kNone) return d;
    const lattice::port::Seat s = lattice::port::seat(*world_, for_whom());
    if (s.planet == lattice::kNone) return d;
    d["planet"] = s.planet;
    d["here"] = s.here;
    d["liege"] = s.liege;
    d["root"] = s.root;
    d["steward"] = s.steward;
    d["enemies"] = ids(s.enemies);
    d["vassals"] = s.vassals;
    d["people"] = s.people;
    d["treasury"] = s.treasury;
    d["reserve"] = s.reserve;
    d["income"] = s.income;
    d["dues"] = s.dues;
    d["wages"] = s.wages;
    d["policing"] = s.policing;
    d["building"] = s.building;
    d["offices"] = s.offices;
    d["share"] = s.share;
    const auto& e = world_->config.econ;
    d["levy"] = s.levy;
    d["levy_min"] = e.levy_min;
    d["levy_max"] = e.levy_max;
    d["tax"] = s.tax;
    d["tax_max"] = e.tax_max;
    d["tribute_rate"] = s.tribute_rate;
    d["faction_rate"] = s.faction_rate;
    d["order"] = s.order;
    d["heading"] = s.heading;
    d["danger"] = s.danger;
    d["hunger"] = s.hunger;
    d["guns"] = s.guns;
    d["fleets"] = s.fleets;
    d["fear"] = s.fear;
    d["besieged"] = s.besieged;
    d["besiegers"] = s.besiegers;
    d["by_hand"] = s.by_hand;
    d["project"] = static_cast<int>(s.project);
    d["shelved"] = static_cast<int>(s.shelved);
    d["good"] = good_text(s.good);
    d["work"] = s.work;
    d["needed"] = s.needed;
    d["speed"] = s.speed;
    PackedInt32Array plan;
    for (const lattice::Project p : s.plan) plan.push_back(static_cast<int32_t>(p));
    d["plan"] = plan;
    return d;
}

Array LatticeSim::builds() const {
    Array out;
    if (!world_ || for_whom() == lattice::kNone) return out;
    for (const lattice::port::Build& b : lattice::port::builds(*world_, for_whom())) {
        Dictionary d;
        d["kind"] = static_cast<int>(b.kind);
        d["level"] = b.level;
        d["needed"] = b.needed;
        d["repair"] = b.repair;
        d["good"] = good_text(b.good);
        d["why"] = String(b.why ? b.why : "");
        out.push_back(d);
    }
    return out;
}

namespace {

Array hands(const lattice::World& w, const std::vector<lattice::port::Hand>& all) {
    Array out;
    for (const lattice::port::Hand& h : all) {
        const lattice::Character& c = w.characters[static_cast<std::size_t>(h.who)];
        Dictionary d;
        d["who"] = h.who;
        d["name"] = String::utf8(c.name.c_str());
        d["planet"] = c.planet;
        d["power"] = h.power;
        d["pay"] = h.pay;
        d["bonus"] = h.bonus;
        d["home"] = h.home;
        d["lent"] = h.lent;
        d["missed"] = h.missed;
        d["why"] = String(h.why ? h.why : "");
        out.push_back(d);
    }
    return out;
}

}  // namespace

Array LatticeSim::commanders() const { return world_ && for_whom() != lattice::kNone ? hands(*world_, lattice::port::commanders(*world_, for_whom())) : Array(); }

Array LatticeSim::recruits() const { return world_ && for_whom() != lattice::kNone ? hands(*world_, lattice::port::recruits(*world_, for_whom())) : Array(); }

bool LatticeSim::set_taxes(double levy, double tax) { return require_world("set_taxes") && lattice::port::set_taxes(*world_, for_whom(), levy, tax); }

bool LatticeSim::leave_hiring(bool to_steward) { return require_world("leave_hiring") && lattice::port::leave_hiring(*world_, for_whom(), to_steward); }

bool LatticeSim::hire(int64_t who) { return known(who, "hire") && lattice::port::hire(*world_, for_whom(), static_cast<lattice::Id>(who)); }

bool LatticeSim::dismiss(int64_t who) { return known(who, "dismiss") && lattice::port::dismiss(*world_, for_whom(), static_cast<lattice::Id>(who)); }

bool LatticeSim::plan(int64_t project) {
    return require_world("plan") && project >= 0 && project < lattice::kProjectCount && lattice::port::plan(*world_, for_whom(), static_cast<lattice::Project>(project));
}

bool LatticeSim::unplan(int64_t place) { return require_world("unplan") && place >= 0 && lattice::port::unplan(*world_, for_whom(), static_cast<std::size_t>(place)); }

bool LatticeSim::put_aside() { return require_world("put_aside") && lattice::port::put_aside(*world_, for_whom()); }

bool LatticeSim::step_down() { return require_world("step_down") && lattice::port::step_down(*world_, for_whom()); }

bool LatticeSim::sought() const { return world_ && lattice::port::sought(*world_, for_whom()); }

void LatticeSim::seek(bool yes) {
    if (require_world("seek")) lattice::port::seek(*world_, for_whom(), yes);
}

Dictionary LatticeSim::standing() const {
    Dictionary d;
    const lattice::port::Standing s = world_ ? lattice::port::standing(*world_, for_whom()) : lattice::port::Standing{};
    d["place"] = s.place;
    d["of"] = s.of;
    d["why"] = s.why ? String(s.why) : String();
    return d;
}

Dictionary LatticeSim::fallen() const {
    Dictionary d;
    const lattice::Fall f = world_ ? lattice::port::fallen(*world_, for_whom()) : lattice::Fall{};
    d["planet"] = f.planet;
    d["how"] = static_cast<int>(f.how);
    return d;
}

namespace {

String text(const char* why) { return String(why ? why : ""); }

}  // namespace

Dictionary LatticeSim::realm() const {
    Dictionary d;
    if (!world_ || for_whom() == lattice::kNone) return d;
    const lattice::port::Realm r = lattice::port::realm(*world_, for_whom());
    if (r.planet == lattice::kNone) return d;
    d["planet"] = r.planet;
    d["root"] = r.root;
    d["here"] = r.here;
    d["leads"] = r.leads;
    d["vassals"] = ids(r.vassals);
    d["planets"] = r.planets;
    d["purse"] = r.purse;
    d["fill"] = r.fill;
    d["lords"] = ids(r.lords);
    d["backs"] = r.backs;
    d["peace"] = static_cast<int>(r.peace);
    d["why_leave"] = text(r.why_leave);
    Array rivals;
    for (const lattice::port::Rival& v : r.rivals) {
        Dictionary o;
        o["root"] = v.root;
        o["strength"] = v.strength;
        o["war"] = v.war;
        o["truce"] = v.truce;
        o["support"] = v.support;
        o["voted"] = v.voted;
        o["stand"] = v.stand;
        o["waits"] = v.waits;
        o["left"] = v.left;
        o["tribute"] = v.tribute;
        o["pays"] = v.pays;
        o["why_war"] = text(v.why_war);
        o["why_peace"] = text(v.why_peace);
        rivals.push_back(o);
    }
    d["rivals"] = rivals;
    Array fleets;
    for (const lattice::port::Fleet& f : r.fleets) {
        Dictionary o;
        o["army"] = f.army;
        o["leader"] = f.leader;
        o["target"] = f.target;
        o["action"] = static_cast<int>(f.action);
        o["power"] = f.power;
        o["hoped"] = f.hoped;
        o["bill"] = f.bill;
        o["left"] = f.left;
        fleets.push_back(o);
    }
    d["fleets"] = fleets;
    return d;
}

bool LatticeSim::vote(int64_t root, int64_t stand) {
    return require_world("vote") && stand >= -1 && stand <= 1 && lattice::port::vote(*world_, for_whom(), static_cast<lattice::Id>(root), static_cast<int32_t>(stand));
}

bool LatticeSim::back(int64_t lord) { return require_world("back") && lattice::port::back(*world_, for_whom(), lord < 0 ? lattice::kNone : static_cast<lattice::Id>(lord)); }

bool LatticeSim::peace_orders(int64_t orders) {
    return require_world("peace_orders") && orders >= 0 && orders <= 2 && lattice::port::peace_orders(*world_, for_whom(), static_cast<lattice::PeaceOrders>(orders));
}

bool LatticeSim::declare_war(int64_t root) { return require_world("declare_war") && lattice::port::declare_war(*world_, for_whom(), static_cast<lattice::Id>(root)); }

bool LatticeSim::refuse_war(int64_t root) { return require_world("refuse_war") && lattice::port::refuse_war(*world_, for_whom(), static_cast<lattice::Id>(root)); }

bool LatticeSim::make_peace(int64_t root) { return require_world("make_peace") && lattice::port::make_peace(*world_, for_whom(), static_cast<lattice::Id>(root)); }

bool LatticeSim::break_away() { return require_world("break_away") && lattice::port::break_away(*world_, for_whom()); }

Array LatticeSim::targets() const {
    Array out;
    if (!world_ || for_whom() == lattice::kNone) return out;
    for (const lattice::port::Target& t : lattice::port::targets(*world_, for_whom())) {
        Dictionary d;
        d["planet"] = t.planet;
        d["defence"] = t.defence;
        d["income"] = t.income;
        d["power"] = t.power;
        d["bill"] = t.bill;
        d["cost"] = t.cost;
        d["days"] = t.days;
        d["chance"] = t.chance;
        d["why"] = text(t.why);
        out.push_back(d);
    }
    return out;
}

bool LatticeSim::send_fleet(int64_t planet) { return require_world("send_fleet") && lattice::port::send_fleet(*world_, for_whom(), static_cast<lattice::Id>(planet)); }

bool LatticeSim::recall(int64_t army) { return require_world("recall") && lattice::port::recall(*world_, for_whom(), static_cast<lattice::Id>(army)); }

Dictionary LatticeSim::audience() const {
    Dictionary d;
    if (!world_ || for_whom() == lattice::kNone) return d;
    const lattice::port::Audience a = lattice::port::audience(*world_, for_whom());
    if (a.governor == lattice::kNone) return d;
    d["governor"] = a.governor;
    d["opinion"] = a.opinion;
    d["why_serve"] = text(a.why_serve);
    d["rather"] = a.rather;
    d["why_have"] = text(a.why_have);
    d["gift"] = a.gift;
    d["why_gift"] = text(a.why_gift);
    return d;
}

bool LatticeSim::invite() { return require_world("invite") && lattice::port::invite(*world_, for_whom()); }

bool LatticeSim::swear_fealty() { return require_world("swear_fealty") && lattice::port::swear_fealty(*world_, for_whom()); }

bool LatticeSim::give() { return require_world("give") && lattice::port::give(*world_, for_whom()); }

bool LatticeSim::appoint() { return require_world("appoint") && lattice::stage::appoint(*world_, for_whom()); }

Dictionary LatticeSim::tournament() const {
    Dictionary d;
    if (!world_ || for_whom() == lattice::kNone) return d;
    const lattice::port::Tournament t = lattice::port::tournament(*world_, for_whom());
    d["prize"] = t.prize;
    d["days"] = t.days;
    d["place"] = t.place;
    d["why"] = String(t.why ? t.why : "");
    return d;
}

bool LatticeSim::enter_tournament() { return require_world("enter_tournament") && lattice::port::enter_tournament(*world_, for_whom()); }

double LatticeSim::win_tournament() { return require_world("win_tournament") ? lattice::port::win_tournament(*world_, for_whom()) : 0; }

void LatticeSim::felled(int64_t cls) {
    if (require_world("felled") && cls >= 0 && cls < lattice::kShipClassCount) lattice::port::felled(*world_, for_whom(), static_cast<lattice::ShipClass>(cls));
}

double LatticeSim::scrap(int64_t cls) {
    if (!require_world("scrap") || cls < 0 || cls >= lattice::kShipClassCount) return 0;
    return lattice::port::scrap(*world_, for_whom(), world_->config.ship.classes[static_cast<std::size_t>(cls)].price);
}

double LatticeSim::salvage(double worth) { return require_world("salvage") ? lattice::port::salvage(*world_, for_whom(), worth) : 0; }

void LatticeSim::bounty_kill() {
    if (require_world("bounty_kill")) lattice::port::bounty_kill(*world_, for_whom());
}

void LatticeSim::convoy_arrived(double share) {
    if (require_world("convoy_arrived")) lattice::port::convoy_arrived(*world_, for_whom(), share);
}

void LatticeSim::convoy_lost() {
    if (require_world("convoy_lost")) lattice::port::convoy_lost(*world_, for_whom());
}

double LatticeSim::relief() { return require_world("relief") ? lattice::port::relief(*world_, for_whom()) : 0; }

double LatticeSim::ship_destroyed() {
    return require_world("ship_destroyed") ? lattice::port::ship_destroyed(*world_, for_whom()) : 0;
}

void LatticeSim::pod_landed(int64_t planet) {
    if (!require_world("pod_landed") || planet < 0 || planet >= static_cast<int64_t>(world_->planets.size())) return;
    lattice::port::pod_landed(*world_, for_whom(), static_cast<lattice::Id>(planet));
}

Dictionary LatticeSim::area(const Vector2& position) const {
    Dictionary d;
    if (!world_) return d;
    const lattice::port::Area a = lattice::port::area(*world_, for_whom(), position.x, position.y);
    d["sector"] = a.sector;
    d["risk"] = a.risk;
    d["people"] = a.people;
    d["holder"] = a.holder;
    d["order"] = a.order;
    d["power"] = a.power;
    d["bar"] = a.bar;
    d["spared"] = a.spared;
    d["paid"] = a.paid;
    return d;
}

Dictionary LatticeSim::tribute() const {
    Dictionary d;
    if (!world_) return d;
    const lattice::stage::Tribute t = lattice::stage::tribute(*world_, for_whom());
    if (t.fee <= 0) return d;
    d["fee"] = t.fee;
    d["cash"] = t.cash;
    d["tons"] = t.tons;
    d["good"] = t.tons > 0 ? good_text(world_->characters[static_cast<std::size_t>(for_whom())].cargo_good) : String();
    d["days"] = t.days;
    return d;
}

bool LatticeSim::pay_tribute(int64_t pirate) {
    return require_world("pay_tribute") && (pirate < 0 || known(pirate, "pay_tribute")) && lattice::stage::pay_tribute(*world_, for_whom(), static_cast<lattice::Id>(pirate));
}

bool LatticeSim::pay(int64_t to, double amount) {
    return require_world("pay") && (to < 0 || known(to, "pay")) && lattice::stage::pay(*world_, for_whom(), to < 0 ? lattice::kNone : static_cast<lattice::Id>(to), amount);
}

void LatticeSim::earn(double amount) {
    if (require_world("earn")) lattice::stage::earn(*world_, for_whom(), amount);
}

String LatticeSim::wear() const { return world_ ? String::utf8(lattice::port::wear(*world_, for_whom()).c_str()) : String(); }

void LatticeSim::set_wear(const String& text) {
    if (require_world("set_wear")) lattice::port::set_wear(*world_, for_whom(), text.utf8().get_data());
}

bool LatticeSim::service_weapons(double fee) { return require_world("service_weapons") && lattice::port::service_weapons(*world_, for_whom(), fee); }

void LatticeSim::crossed(int64_t faction) {
    if (require_world("crossed") && faction < static_cast<int64_t>(world_->planets.size())) lattice::stage::crossed(*world_, for_whom(), static_cast<lattice::Id>(faction));
}

double LatticeSim::fuel_quote(int64_t planet, double length) const {
    if (!require_world("fuel_quote") || planet < 0 || planet >= static_cast<int64_t>(world_->planets.size())) return 0;
    return lattice::stage::fuel_quote(*world_, static_cast<lattice::Id>(planet), length);
}

double LatticeSim::refuel(int64_t planet, double length) {
    if (!require_world("refuel") || planet < 0 || planet >= static_cast<int64_t>(world_->planets.size())) return 0;
    return lattice::stage::refuel(*world_, for_whom(), static_cast<lattice::Id>(planet), length);
}

void LatticeSim::retime(int64_t leader, int64_t army, double game_seconds) {
    if (!known(leader, "retime") || army >= static_cast<int64_t>(world_->armies.size())) return;
    lattice::stage::retime(*world_, static_cast<lattice::Id>(leader), static_cast<lattice::Id>(army), static_cast<lattice::Time>(game_seconds));
}

bool LatticeSim::would_attack(int64_t id) const {
    return known(id, "would_attack") && lattice::stage::would_attack(*world_, for_whom(), static_cast<lattice::Id>(id));
}

bool LatticeSim::take(int64_t id) { return known(id, "take") && lattice::stage::take(*world_, static_cast<lattice::Id>(id)); }

int64_t LatticeSim::stance(int64_t id) const { return known(id, "stance") ? lattice::stage::stance(*world_, for_whom(), static_cast<lattice::Id>(id)) : 0; }

double LatticeSim::ship_lost(int64_t id, int64_t slot, bool by_player) {
    if (!known(id, "ship_lost") || slot < 0) return 0;
    return lattice::stage::ship_lost(*world_, for_whom(), static_cast<lattice::Id>(id), static_cast<std::size_t>(slot), by_player);
}

Array LatticeSim::regard() const {
    Array out;
    if (!world_) return out;
    for (const lattice::stage::Regard& r : lattice::stage::regard(*world_, for_whom())) {
        const lattice::Character& c = world_->characters[static_cast<std::size_t>(r.who)];
        Dictionary d;
        d["id"] = r.who;
        d["name"] = String::utf8(c.name.c_str());
        d["governs"] = c.governs != lattice::kNone;
        d["planet"] = c.governs != lattice::kNone ? c.governs : c.stewards;
        d["opinion"] = r.opinion;
        out.push_back(d);
    }
    return out;
}

double LatticeSim::owed() const { return require_world("owed") ? lattice::stage::owed(*world_, for_whom()) : 0; }

void LatticeSim::helped(int64_t planet) {
    if (require_world("helped") && planet >= 0 && planet < static_cast<int64_t>(world_->planets.size())) {
        lattice::stage::helped(*world_, for_whom(), static_cast<lattice::Id>(planet));
    }
}

namespace {

// {character: position in sector widths} as the simulation takes it.
std::vector<lattice::stage::Fighter> fighters(const Dictionary& where) {
    std::vector<lattice::stage::Fighter> out;
    const Array ids = where.keys();
    for (int64_t i = 0; i < ids.size(); ++i) {
        const Vector2 p = where[ids[i]];
        out.push_back({.character = static_cast<lattice::Id>(static_cast<int64_t>(ids[i])), .x = p.x, .y = p.y});
    }
    return out;
}

}  // namespace

bool LatticeSim::take_battle(int64_t battle) {
    return known_battle(battle, "take_battle") && lattice::stage::take_battle(*world_, static_cast<lattice::Id>(battle));
}

int64_t LatticeSim::battle_stance(int64_t battle, int64_t side, int64_t player_side) const {
    if (!known_battle(battle, "battle_stance") || side < 0 || side > 1) return 0;
    return lattice::stage::battle_stance(*world_, for_whom(), static_cast<lattice::Id>(battle), static_cast<int>(side), static_cast<int>(player_side));
}

double LatticeSim::battle_ship_lost(int64_t battle, int64_t id, int64_t slot, int64_t killer, int64_t player_side) {
    if (!known_battle(battle, "battle_ship_lost") || !known(id, "battle_ship_lost") || slot < 0) return 0;
    const lattice::Id by = killer >= 0 && known(killer, "battle_ship_lost") ? static_cast<lattice::Id>(killer) : lattice::kNone;
    return lattice::stage::battle_ship_lost(*world_, for_whom(), static_cast<lattice::Id>(battle), static_cast<lattice::Id>(id), static_cast<std::size_t>(slot), by,
                                            static_cast<int>(player_side));
}

void LatticeSim::battle_away(int64_t battle, const Dictionary& where) {
    if (known_battle(battle, "battle_away")) lattice::stage::battle_away(*world_, static_cast<lattice::Id>(battle), fighters(where));
}

int64_t LatticeSim::release_battle(int64_t battle, const Dictionary& where, int64_t player_side) {
    if (!known_battle(battle, "release_battle")) return -1;
    return lattice::stage::release_battle(*world_, for_whom(), static_cast<lattice::Id>(battle), fighters(where), static_cast<int>(player_side));
}

int64_t LatticeSim::start_battle(int64_t attacker, int64_t defender, const Vector2& position) {
    if (!known(attacker, "start_battle") || !known(defender, "start_battle")) return -1;
    return lattice::stage::start_battle(*world_, static_cast<lattice::Id>(attacker), static_cast<lattice::Id>(defender), position.x, position.y);
}

void LatticeSim::release(int64_t id, const Vector2& position, bool driven_off) {
    if (known(id, "release")) lattice::stage::release(*world_, for_whom(), static_cast<lattice::Id>(id), position.x, position.y, driven_off);
}

void LatticeSim::provoked(int64_t id) {
    if (known(id, "provoked")) lattice::stage::provoked(*world_, for_whom(), static_cast<lattice::Id>(id));
}

Dictionary LatticeSim::siege(int64_t planet) const {
    Dictionary d;
    if (!known_planet(planet, "siege")) return d;
    const lattice::stage::SiegeView v = lattice::stage::siege_at(*world_, static_cast<lattice::Id>(planet));
    d["siege"] = v.siege;
    d["army"] = v.army;
    d["staged"] = v.staged;
    d["towers"] = v.levels[0];
    d["batteries"] = v.levels[1];
    d["down"] = v.down[0];
    d["down_batteries"] = v.down[1];
    d["breach"] = Vector2(static_cast<real_t>(std::cos(v.breach)), static_cast<real_t>(std::sin(v.breach)));
    return d;
}

Array LatticeSim::holding(int64_t planet) const {
    return known_planet(planet, "holding") ? traveller_dicts(*world_, lattice::stage::holding(*world_, static_cast<lattice::Id>(planet))) : Array();
}

bool LatticeSim::take_siege(int64_t planet) {
    return known_planet(planet, "take_siege") && lattice::stage::take_siege(*world_, static_cast<lattice::Id>(planet));
}

double LatticeSim::siege_ship_lost(int64_t planet, int64_t id, int64_t slot, int64_t killer, int64_t player_side) {
    if (!known_planet(planet, "siege_ship_lost") || !known(id, "siege_ship_lost") || slot < 0) return 0;
    const lattice::Id by = killer >= 0 && known(killer, "siege_ship_lost") ? static_cast<lattice::Id>(killer) : lattice::kNone;
    return lattice::stage::siege_ship_lost(*world_, for_whom(), static_cast<lattice::Id>(planet), static_cast<lattice::Id>(id), static_cast<std::size_t>(slot), by,
                                           static_cast<int>(player_side));
}

bool LatticeSim::defence_lost(int64_t planet, int64_t layer) {
    return known_planet(planet, "defence_lost") && (layer == 0 || layer == 1) &&
           lattice::stage::defence_lost(*world_, static_cast<lattice::Id>(planet), static_cast<std::size_t>(layer));
}

bool LatticeSim::mended(int64_t planet, int64_t id, int64_t cls, double share, bool at_planet) {
    return known_planet(planet, "mended") && known(id, "mended") && cls >= 0 && cls < lattice::kShipClassCount &&
           lattice::stage::mended(*world_, static_cast<lattice::Id>(planet), static_cast<lattice::Id>(id), static_cast<lattice::ShipClass>(cls), share, at_planet);
}

int64_t LatticeSim::siege_over(int64_t planet, int64_t siege, int64_t player_side) {
    if (!known_planet(planet, "siege_over") || siege < 0 || siege >= static_cast<int64_t>(world_->sieges.size())) return 1;
    return lattice::stage::siege_over(*world_, for_whom(), static_cast<lattice::Id>(planet), static_cast<lattice::Id>(siege), static_cast<int>(player_side));
}

void LatticeSim::release_siege(int64_t siege) {
    if (require_world("release_siege") && siege >= 0 && siege < static_cast<int64_t>(world_->sieges.size())) {
        lattice::stage::release_siege(*world_, static_cast<lattice::Id>(siege));
    }
}

int64_t LatticeSim::start_siege(int64_t planet, int64_t from, const Array& classes) {
    if (!known_planet(planet, "start_siege") || !known_planet(from, "start_siege")) return -1;
    std::vector<lattice::ShipClass> ships;
    for (int64_t i = 0; i < classes.size(); ++i) {
        const auto cls = static_cast<int64_t>(classes[i]);
        if (cls >= 0 && cls < lattice::kShipClassCount) ships.push_back(static_cast<lattice::ShipClass>(cls));
    }
    return lattice::stage::start_siege(*world_, static_cast<lattice::Id>(planet), static_cast<lattice::Id>(from), ships);
}

bool LatticeSim::known_planet(int64_t planet, const char* method) const {
    if (!require_world(method)) return false;
    if (planet >= 0 && planet < static_cast<int64_t>(world_->planets.size())) return true;
    UtilityFunctions::push_error(String("LatticeSim.") + method + ": no such planet");
    return false;
}

bool LatticeSim::known(int64_t id, const char* method) const {
    if (!require_world(method)) return false;
    if (id >= 0 && id < static_cast<int64_t>(world_->characters.size())) return true;
    UtilityFunctions::push_error(String("LatticeSim.") + method + ": no such character");
    return false;
}

bool LatticeSim::known_battle(int64_t battle, const char* method) const {
    if (!require_world(method)) return false;
    if (battle >= 0 && battle < static_cast<int64_t>(world_->battles.size())) return true;
    UtilityFunctions::push_error(String("LatticeSim.") + method + ": no such battle");
    return false;
}

bool LatticeSim::require_world(const char* method) const {
    if (world_) return true;
    UtilityFunctions::push_error(String("LatticeSim.") + method + ": call start() first");
    return false;
}

// ---- What there is to talk about (DLG-3) ----

namespace {

String good_word(lattice::Good g) { return g < lattice::kGoodCount ? String(std::string(lattice::good_name(g)).c_str()) : String(); }

}  // namespace

Dictionary LatticeSim::speaker(int64_t id) const {
    Dictionary d;
    if (!known(id, "speaker")) return d;
    const lattice::talk::Speaker s = lattice::talk::speaker(*world_, for_whom(), static_cast<lattice::Id>(id));
    d["culture"] = s.culture;
    d["faction"] = s.root;
    d["from"] = s.from;
    d["bound"] = s.bound;
    d["risk"] = s.risk;
    d["opinion"] = s.opinion;
    d["at_war"] = s.at_war;
    d["mood"] = s.mood;
    d["level"] = s.level;
    d["seen"] = s.seen;
    d["cargo"] = good_word(s.cargo);
    d["paid"] = s.paid;
    return d;
}

Dictionary LatticeSim::best_trade(int64_t id) const {
    Dictionary d;
    if (!known(id, "best_trade")) return d;
    const lattice::talk::Deal k = lattice::talk::deal(*world_, static_cast<lattice::Id>(id));
    if (k.good >= lattice::kGoodCount) return d;
    d["good"] = good_word(k.good);
    d["buy"] = k.buy;
    d["sell"] = k.sell;
    d["buy_price"] = k.buy_price;
    d["sell_price"] = k.sell_price;
    d["buy_days"] = k.buy_days;
    d["sell_days"] = k.sell_days;
    d["trip"] = k.trip;
    return d;
}

Dictionary LatticeSim::war(int64_t root) const {
    Dictionary d;
    if (!world_ || root < 0 || root >= static_cast<int64_t>(world_->planets.size())) return d;
    const lattice::talk::War k = lattice::talk::war(*world_, static_cast<lattice::Id>(root));
    if (k.enemy == lattice::kNone) return d;
    d["enemy"] = k.enemy;
    d["strength"] = k.strength;
    d["lost"] = k.lost;
    d["taken"] = k.taken;
    d["days"] = k.days;
    return d;
}

Array LatticeSim::feuds() const {
    Array out;
    if (!world_) return out;
    for (const lattice::talk::Feud& f : lattice::talk::feuds(*world_)) {
        Dictionary d;
        d["a"] = f.a;
        d["b"] = f.b;
        d["truce"] = f.truce;
        d["payer"] = f.payer;
        d["days"] = f.days;
        out.push_back(d);
    }
    return out;
}

PackedInt32Array LatticeSim::dark_gates() const {
    PackedInt32Array out;
    if (!world_) return out;
    for (std::size_t n = 0; n < world_->gates.size(); ++n) {
        if (world_->gates[n].dark != lattice::kNever) out.push_back(static_cast<int32_t>(n));
    }
    return out;
}

Array LatticeSim::troubles(const Vector2& position, double range) const {
    static constexpr const char* kKinds[] = {"siege", "gate_taken", "gate_dark", "raid", "drought", "bumper", "festival", "guard", "shortage"};
    Array out;
    if (!world_) return out;
    for (const lattice::talk::Trouble& t : lattice::talk::troubles(*world_, position.x, position.y, range)) {
        Dictionary d;
        d["kind"] = kKinds[static_cast<std::size_t>(t.kind)];
        d["planet"] = t.planet;
        d["node"] = t.node;
        d["sector"] = t.sector;
        d["by"] = t.by;
        d["good"] = good_word(t.good);
        d["power"] = t.power;
        d["days"] = t.days;
        d["distance"] = t.distance;
        d["id"] = t.id;
        out.push_back(d);
    }
    return out;
}

Array LatticeSim::deaths() const {
    Array out;
    if (!world_) return out;
    for (const Death& x : died_) {
        const lattice::Character& c = world_->characters[static_cast<std::size_t>(x.id)];
        Dictionary d;
        d["id"] = x.id;
        d["time"] = static_cast<double>(x.time);
        d["name"] = String::utf8(c.name.c_str());
        d["culture"] = c.culture;
        d["pirate"] = c.pirate;
        d["governed"] = c.governs;
        d["path"] = static_cast<int>(c.path);
        d["reputation"] = c.reputation;
        d["planet"] = c.last_planet;
        out.push_back(d);
    }
    return out;
}

void LatticeSim::_bind_methods() {
    ClassDB::bind_method(D_METHOD("start", "seed", "config_toml"), &LatticeSim::start, DEFVAL(String()));
    ClassDB::bind_method(D_METHOD("save", "path"), &LatticeSim::save);
    ClassDB::bind_method(D_METHOD("load", "path"), &LatticeSim::load);
    ClassDB::bind_static_method("LatticeSim", D_METHOD("save_version"), &LatticeSim::save_version);
    ClassDB::bind_static_method("LatticeSim", D_METHOD("full_config", "config_toml"), &LatticeSim::full_config);
    ClassDB::bind_method(D_METHOD("advance", "real_seconds"), &LatticeSim::advance);
    ClassDB::bind_method(D_METHOD("advance_game_seconds", "game_seconds"), &LatticeSim::advance_game_seconds);
    ClassDB::bind_method(D_METHOD("snapshot"), &LatticeSim::snapshot);
    ClassDB::bind_method(D_METHOD("map"), &LatticeSim::map);
    ClassDB::bind_method(D_METHOD("people"), &LatticeSim::people);
    ClassDB::bind_method(D_METHOD("owners"), &LatticeSim::owners);
    ClassDB::bind_method(D_METHOD("planet", "id"), &LatticeSim::planet);
    ClassDB::bind_method(D_METHOD("clock"), &LatticeSim::clock);
    ClassDB::bind_method(D_METHOD("hulls"), &LatticeSim::hulls);
    ClassDB::bind_method(D_METHOD("travellers", "position", "range", "on_lattice"), &LatticeSim::travellers);
    ClassDB::bind_method(D_METHOD("in_port", "planet"), &LatticeSim::in_port);
    ClassDB::bind_method(D_METHOD("setting_out", "army"), &LatticeSim::setting_out);
    ClassDB::bind_method(D_METHOD("character", "id"), &LatticeSim::character);
    ClassDB::bind_method(D_METHOD("join", "planet"), &LatticeSim::join);
    ClassDB::bind_method(D_METHOD("player"), &LatticeSim::player);
    ClassDB::bind_method(D_METHOD("add_player", "planet"), &LatticeSim::add_player);
    ClassDB::bind_method(D_METHOD("players"), &LatticeSim::players);
    ClassDB::bind_method(D_METHOD("call_for", "player", "method", "args"), &LatticeSim::call_for);
    ClassDB::bind_method(D_METHOD("fit", "ship_class"), &LatticeSim::fit);
    ClassDB::bind_method(D_METHOD("grant", "money"), &LatticeSim::grant);
    ClassDB::bind_method(D_METHOD("place", "position", "on_lattice"), &LatticeSim::place);
    ClassDB::bind_method(D_METHOD("dock", "planet"), &LatticeSim::dock);
    ClassDB::bind_method(D_METHOD("fuel_quote", "planet", "length"), &LatticeSim::fuel_quote);
    ClassDB::bind_method(D_METHOD("refuel", "planet", "length"), &LatticeSim::refuel);
    ClassDB::bind_method(D_METHOD("retime", "leader", "army", "game_seconds"), &LatticeSim::retime);
    ClassDB::bind_method(D_METHOD("would_attack", "id"), &LatticeSim::would_attack);
    ClassDB::bind_method(D_METHOD("take", "id"), &LatticeSim::take);
    ClassDB::bind_method(D_METHOD("stance", "id"), &LatticeSim::stance);
    ClassDB::bind_method(D_METHOD("ship_lost", "id", "slot", "by_player"), &LatticeSim::ship_lost);
    ClassDB::bind_method(D_METHOD("owed"), &LatticeSim::owed);
    ClassDB::bind_method(D_METHOD("regard"), &LatticeSim::regard);
    ClassDB::bind_method(D_METHOD("helped", "planet"), &LatticeSim::helped);
    ClassDB::bind_method(D_METHOD("release", "id", "position", "driven_off"), &LatticeSim::release);
    ClassDB::bind_method(D_METHOD("take_battle", "battle"), &LatticeSim::take_battle);
    ClassDB::bind_method(D_METHOD("battle_stance", "battle", "side", "player_side"), &LatticeSim::battle_stance);
    ClassDB::bind_method(D_METHOD("battle_ship_lost", "battle", "id", "slot", "killer", "player_side"), &LatticeSim::battle_ship_lost);
    ClassDB::bind_method(D_METHOD("battle_away", "battle", "where"), &LatticeSim::battle_away);
    ClassDB::bind_method(D_METHOD("release_battle", "battle", "where", "player_side"), &LatticeSim::release_battle);
    ClassDB::bind_method(D_METHOD("start_battle", "attacker", "defender", "position"), &LatticeSim::start_battle);
    ClassDB::bind_method(D_METHOD("siege", "planet"), &LatticeSim::siege);
    ClassDB::bind_method(D_METHOD("holding", "planet"), &LatticeSim::holding);
    ClassDB::bind_method(D_METHOD("take_siege", "planet"), &LatticeSim::take_siege);
    ClassDB::bind_method(D_METHOD("siege_ship_lost", "planet", "id", "slot", "killer", "player_side"), &LatticeSim::siege_ship_lost);
    ClassDB::bind_method(D_METHOD("defence_lost", "planet", "layer"), &LatticeSim::defence_lost);
    ClassDB::bind_method(D_METHOD("mended", "planet", "id", "cls", "share", "at_planet"), &LatticeSim::mended);
    ClassDB::bind_method(D_METHOD("siege_over", "planet", "siege", "player_side"), &LatticeSim::siege_over);
    ClassDB::bind_method(D_METHOD("release_siege", "siege"), &LatticeSim::release_siege);
    ClassDB::bind_method(D_METHOD("start_siege", "planet", "from", "classes"), &LatticeSim::start_siege);
    ClassDB::bind_method(D_METHOD("provoked", "id"), &LatticeSim::provoked);
    ClassDB::bind_method(D_METHOD("market"), &LatticeSim::market);
    ClassDB::bind_method(D_METHOD("quote_buy", "good", "qty", "max_unit"), &LatticeSim::quote_buy);
    ClassDB::bind_method(D_METHOD("buy", "good", "qty", "max_unit"), &LatticeSim::buy);
    ClassDB::bind_method(D_METHOD("sell", "qty"), &LatticeSim::sell);
    ClassDB::bind_method(D_METHOD("dump"), &LatticeSim::dump);
    ClassDB::bind_method(D_METHOD("yard", "everything"), &LatticeSim::yard, DEFVAL(false));
    ClassDB::bind_method(D_METHOD("buy_ship", "variant", "everything"), &LatticeSim::buy_ship, DEFVAL(false));
    ClassDB::bind_method(D_METHOD("add_ship", "variant", "everything"), &LatticeSim::add_ship, DEFVAL(false));
    ClassDB::bind_method(D_METHOD("sell_ship", "slot"), &LatticeSim::sell_ship);
    ClassDB::bind_method(D_METHOD("sells_part", "culture", "what"), &LatticeSim::sells_part);
    ClassDB::bind_method(D_METHOD("why_not_refit", "slot", "cost"), &LatticeSim::why_not_refit, DEFVAL(0.0));
    ClassDB::bind_method(D_METHOD("refit", "slot", "parts", "cost", "worth"), &LatticeSim::refit);
    ClassDB::bind_method(D_METHOD("fly", "slot"), &LatticeSim::fly);
    ClassDB::bind_method(D_METHOD("wing_lost", "slot"), &LatticeSim::wing_lost);
    ClassDB::bind_method(D_METHOD("service"), &LatticeSim::service);
    ClassDB::bind_method(D_METHOD("terms"), &LatticeSim::terms);
    ClassDB::bind_method(D_METHOD("swear"), &LatticeSim::swear);
    ClassDB::bind_method(D_METHOD("resign"), &LatticeSim::resign);
    ClassDB::bind_method(D_METHOD("orders"), &LatticeSim::orders);
    ClassDB::bind_method(D_METHOD("take_orders"), &LatticeSim::take_orders);
    ClassDB::bind_method(D_METHOD("refuse_orders"), &LatticeSim::refuse_orders);
    ClassDB::bind_method(D_METHOD("seat"), &LatticeSim::seat);
    ClassDB::bind_method(D_METHOD("builds"), &LatticeSim::builds);
    ClassDB::bind_method(D_METHOD("commanders"), &LatticeSim::commanders);
    ClassDB::bind_method(D_METHOD("recruits"), &LatticeSim::recruits);
    ClassDB::bind_method(D_METHOD("set_taxes", "levy", "tax"), &LatticeSim::set_taxes);
    ClassDB::bind_method(D_METHOD("leave_hiring", "to_steward"), &LatticeSim::leave_hiring);
    ClassDB::bind_method(D_METHOD("hire", "who"), &LatticeSim::hire);
    ClassDB::bind_method(D_METHOD("dismiss", "who"), &LatticeSim::dismiss);
    ClassDB::bind_method(D_METHOD("plan", "project"), &LatticeSim::plan);
    ClassDB::bind_method(D_METHOD("unplan", "place"), &LatticeSim::unplan);
    ClassDB::bind_method(D_METHOD("put_aside"), &LatticeSim::put_aside);
    ClassDB::bind_method(D_METHOD("step_down"), &LatticeSim::step_down);
    ClassDB::bind_method(D_METHOD("sought"), &LatticeSim::sought);
    ClassDB::bind_method(D_METHOD("seek", "yes"), &LatticeSim::seek);
    ClassDB::bind_method(D_METHOD("standing"), &LatticeSim::standing);
    ClassDB::bind_method(D_METHOD("fallen"), &LatticeSim::fallen);
    ClassDB::bind_method(D_METHOD("realm"), &LatticeSim::realm);
    ClassDB::bind_method(D_METHOD("vote", "root", "stand"), &LatticeSim::vote);
    ClassDB::bind_method(D_METHOD("back", "lord"), &LatticeSim::back);
    ClassDB::bind_method(D_METHOD("peace_orders", "orders"), &LatticeSim::peace_orders);
    ClassDB::bind_method(D_METHOD("declare_war", "root"), &LatticeSim::declare_war);
    ClassDB::bind_method(D_METHOD("refuse_war", "root"), &LatticeSim::refuse_war);
    ClassDB::bind_method(D_METHOD("make_peace", "root"), &LatticeSim::make_peace);
    ClassDB::bind_method(D_METHOD("break_away"), &LatticeSim::break_away);
    ClassDB::bind_method(D_METHOD("targets"), &LatticeSim::targets);
    ClassDB::bind_method(D_METHOD("send_fleet", "planet"), &LatticeSim::send_fleet);
    ClassDB::bind_method(D_METHOD("recall", "army"), &LatticeSim::recall);
    ClassDB::bind_method(D_METHOD("audience"), &LatticeSim::audience);
    ClassDB::bind_method(D_METHOD("invite"), &LatticeSim::invite);
    ClassDB::bind_method(D_METHOD("swear_fealty"), &LatticeSim::swear_fealty);
    ClassDB::bind_method(D_METHOD("give"), &LatticeSim::give);
    ClassDB::bind_method(D_METHOD("appoint"), &LatticeSim::appoint);
    ClassDB::bind_method(D_METHOD("board"), &LatticeSim::board);
    ClassDB::bind_method(D_METHOD("job"), &LatticeSim::job);
    ClassDB::bind_method(D_METHOD("accept", "id", "to", "good"), &LatticeSim::accept);
    ClassDB::bind_method(D_METHOD("accept_dispatch", "to"), &LatticeSim::accept_dispatch);
    ClassDB::bind_method(D_METHOD("convoy_arrived", "share"), &LatticeSim::convoy_arrived);
    ClassDB::bind_method(D_METHOD("convoy_lost"), &LatticeSim::convoy_lost);
    ClassDB::bind_method(D_METHOD("abandon"), &LatticeSim::abandon);
    ClassDB::bind_method(D_METHOD("enlist", "army"), &LatticeSim::enlist);
    ClassDB::bind_method(D_METHOD("stand_by"), &LatticeSim::stand_by);
    ClassDB::bind_method(D_METHOD("may_leave"), &LatticeSim::may_leave);
    ClassDB::bind_method(D_METHOD("ended", "mission"), &LatticeSim::ended);
    ClassDB::bind_method(D_METHOD("army_sends", "army"), &LatticeSim::army_sends);
    ClassDB::bind_method(D_METHOD("scrap", "ship_class"), &LatticeSim::scrap);
    ClassDB::bind_method(D_METHOD("salvage", "worth"), &LatticeSim::salvage);
    ClassDB::bind_method(D_METHOD("bounty_kill"), &LatticeSim::bounty_kill);
    ClassDB::bind_method(D_METHOD("tournament"), &LatticeSim::tournament);
    ClassDB::bind_method(D_METHOD("enter_tournament"), &LatticeSim::enter_tournament);
    ClassDB::bind_method(D_METHOD("win_tournament"), &LatticeSim::win_tournament);
    ClassDB::bind_method(D_METHOD("felled", "ship_class"), &LatticeSim::felled);
    ClassDB::bind_method(D_METHOD("relief"), &LatticeSim::relief);
    ClassDB::bind_method(D_METHOD("ship_destroyed"), &LatticeSim::ship_destroyed);
    ClassDB::bind_method(D_METHOD("pod_landed", "planet"), &LatticeSim::pod_landed);
    ClassDB::bind_method(D_METHOD("area", "position"), &LatticeSim::area);
    ClassDB::bind_method(D_METHOD("speaker", "id"), &LatticeSim::speaker);
    ClassDB::bind_method(D_METHOD("best_trade", "id"), &LatticeSim::best_trade);
    ClassDB::bind_method(D_METHOD("war", "root"), &LatticeSim::war);
    ClassDB::bind_method(D_METHOD("feuds"), &LatticeSim::feuds);
    ClassDB::bind_method(D_METHOD("troubles", "position", "range"), &LatticeSim::troubles);
    ClassDB::bind_method(D_METHOD("dark_gates"), &LatticeSim::dark_gates);
    ClassDB::bind_method(D_METHOD("deaths"), &LatticeSim::deaths);
    ClassDB::bind_method(D_METHOD("crossed", "faction"), &LatticeSim::crossed);
    ClassDB::bind_method(D_METHOD("tribute"), &LatticeSim::tribute);
    ClassDB::bind_method(D_METHOD("pay_tribute", "pirate"), &LatticeSim::pay_tribute);
    ClassDB::bind_method(D_METHOD("pay", "to", "amount"), &LatticeSim::pay);
    ClassDB::bind_method(D_METHOD("earn", "amount"), &LatticeSim::earn);
    ClassDB::bind_method(D_METHOD("wear"), &LatticeSim::wear);
    ClassDB::bind_method(D_METHOD("set_wear", "text"), &LatticeSim::set_wear);
    ClassDB::bind_method(D_METHOD("service_weapons", "fee"), &LatticeSim::service_weapons);
}

}  // namespace godot
