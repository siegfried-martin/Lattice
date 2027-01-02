#include "chars/ships.hpp"

#include "gen/worldgen.hpp"

#include <algorithm>
#include <cmath>
#include <limits>

namespace lattice::ships {

static_assert(std::tuple_size<decltype(Config::Ship::classes)>::value == kShipClassCount, "a figure for every class");

void make_catalogue(World& w) {
    const auto& s = w.config.ship;
    Rng& rng = w.rng[Stream::WorldGen];
    for (Id culture = 0; culture < static_cast<Id>(w.map.regions.size()); ++culture) {
        for (int k = 0; k < kShipClassCount; ++k) {
            const auto& base = s.classes[static_cast<std::size_t>(k)];
            // A region's flavour of the Authority's ships: each stat within +- ship.culture_spread, and the price following the stats'
            // average. A culture's own ships are the same wherever they're met (MIL-34), and draw nothing.
            const bool own = k >= kCommonShipCount;
            const double fc = own ? 1 : 1 + s.culture_spread * rng.uniform(-1, 1);
            const double fg = own ? 1 : 1 + s.culture_spread * rng.uniform(-1, 1);
            const double fs = own ? 1 : 1 + s.culture_spread * rng.uniform(-1, 1);
            const double fp = (fc + fg + fs) / 3;
            w.map.variants.push_back({
                .culture = culture,
                .cls = static_cast<ShipClass>(k),
                .combat = base.combat * fc,
                .cargo = base.cargo * fg,
                .speed = base.speed * fs,
                .price = base.price * fp,
                .lattice_drive = kShipKinds[static_cast<std::size_t>(k)].drive,
            });
        }
    }
}

Id variant(const Map&, Id region, ShipClass cls) { return region * kShipClassCount + static_cast<Id>(cls); }

ShipCulture culture_of(const World& w, Id region) {
    const auto n = w.config.gen.cultures;
    if (n <= 0 || region < 0 || region >= n) return ShipCulture::Common;
    return static_cast<ShipCulture>(1 + region % kShipCultureCount);
}

bool sold(const World& w, Id region, ShipClass cls) {
    const ShipCulture whose = kind_of(cls).culture;
    return whose == ShipCulture::Common || whose == culture_of(w, region);
}

ShipClass local(const World& w, Id region, ShipClass common, bool second) {
    const ShipCulture here = culture_of(w, region);
    if (here == ShipCulture::Common) return common;
    ShipClass found = common;
    bool any = false;
    for (int k = kCommonShipCount; k < kShipClassCount; ++k) {
        const ShipKind& kind = kShipKinds[static_cast<std::size_t>(k)];
        if (kind.culture != here || kind.as != common) continue;
        if (any) return second ? static_cast<ShipClass>(k) : found;
        found = static_cast<ShipClass>(k);
        any = true;
    }
    return found;
}


std::array<double, 1 + kShipCultureCount> people(const World& w, Id sector) {
    const auto& kept = w.derived.culture_shares;
    const auto i = static_cast<std::size_t>(sector);
    return i < kept.size() ? kept[i] : gen::culture_shares(w, sector);  // not kept yet while the world is being made
}

double stock_chance(const World& w, Id planet, ShipClass cls) {
    const auto& s = w.config.ship;
    if (cls == ShipClass::Shuttle) return 1;
    const Planet& p = w.planets[static_cast<std::size_t>(planet)];
    const ShipCulture whose = kind_of(cls).culture;
    if (p.pirate) return whose == ShipCulture::Common ? s.stock_own : 0;  // MIL-34: a haven's yard has the Authority's, whoever's space it's in
    // WLD-28: a yard sells to the people it has. A culture's ship is as likely as that culture's share of them, and the Authority's, which
    // everyone flies, the more of them are the Authority's own.
    const auto who = people(w, p.sector);
    if (whose == ShipCulture::Common) return s.stock_common + (s.stock_own - s.stock_common) * who[0];
    return s.stock_own * who[static_cast<std::size_t>(whose)];
}

bool stocked(const World& w, Id planet, ShipClass cls) {
    const double chance = stock_chance(w, planet, cls);
    if (chance <= 0 || chance >= 1) return chance >= 1;
    const auto lasts = static_cast<std::uint64_t>(std::max<Time>(kHour, static_cast<Time>(w.config.ship.stock_days * kDay)));
    const std::uint64_t what = splitmix64(w.seed ^ splitmix64(static_cast<std::uint64_t>(planet) * kShipClassCount + static_cast<std::uint64_t>(cls)));
    const std::uint64_t turn = (static_cast<std::uint64_t>(w.now) + what % lasts) / lasts;
    return static_cast<double>(splitmix64(what ^ splitmix64(turn)) >> 11) * 0x1.0p-53 < chance;
}

bool part_stocked(const World& w, Id planet, ShipCulture whose, std::uint32_t what) {
    // As likely as one of their ships, but for a shuttle, which there always is.
    ShipClass like_theirs = ShipClass::Fighter;
    for (int k = kCommonShipCount; whose != ShipCulture::Common && k < kShipClassCount; ++k) {
        if (kShipKinds[static_cast<std::size_t>(k)].culture == whose) like_theirs = static_cast<ShipClass>(k);
    }
    const double chance = stock_chance(w, planet, like_theirs);
    if (chance <= 0 || chance >= 1) return chance >= 1;
    const auto lasts = static_cast<std::uint64_t>(std::max<Time>(kHour, static_cast<Time>(w.config.ship.stock_days * kDay)));
    // Numbers of their own, past any ship's.
    const std::uint64_t key = splitmix64(w.seed ^ splitmix64((static_cast<std::uint64_t>(planet) << 20) ^ (0x5041525453ULL << 24) ^ what));
    const std::uint64_t turn = (static_cast<std::uint64_t>(w.now) + key % lasts) / lasts;
    return static_cast<double>(splitmix64(key ^ splitmix64(turn)) >> 11) * 0x1.0p-53 < chance;
}

namespace {

// What the world keeps for the player this character is (NET-6); null for anyone else, and for a copy of one.
const Player* kept_for(const World& w, const Character& c) {
    for (const Player& p : w.players) {
        if (p.character != kNone && &c == &w.characters[static_cast<std::size_t>(p.character)]) return &p;
    }
    return nullptr;
}
Player* kept_for(World& w, const Character& c) { return const_cast<Player*>(kept_for(static_cast<const World&>(w), c)); }

}  // namespace

const Refit* refit_of(const World& w, const Character& c, std::size_t slot) {
    const Player* p = kept_for(w, c);
    if (!p || slot >= p->refits.size() || slot >= c.ships.size()) return nullptr;
    const Refit& r = p->refits[slot];
    return r.variant == c.ships[slot] && !r.parts.empty() ? &r : nullptr;
}

void set_refit(World& w, const Character& c, std::size_t slot, Refit refit) {
    Player* p = kept_for(w, c);
    if (!p) return;
    if (slot >= p->refits.size()) {
        if (refit.parts.empty()) return;
        p->refits.resize(slot + 1);
    }
    p->refits[slot] = std::move(refit);
}

const std::string& wear_of(const World& w, const Character& c, std::size_t slot) {
    static const std::string none;
    const Player* p = kept_for(w, c);
    if (!p || slot >= p->refits.size() || slot >= c.ships.size() || p->refits[slot].variant != c.ships[slot]) return none;
    return p->refits[slot].wear;
}

void set_wear(World& w, const Character& c, std::size_t slot, std::string wear) {
    Player* p = kept_for(w, c);
    if (!p || slot >= c.ships.size()) return;
    if (slot >= p->refits.size()) {
        if (wear.empty()) return;
        p->refits.resize(slot + 1);
    }
    Refit& r = p->refits[slot];
    if (r.variant != c.ships[slot]) r = Refit{.variant = c.ships[slot]};  // as built until now, and still is
    r.wear = std::move(wear);
}

void drop_refit(World& w, const Character& c, std::size_t slot) {
    if (Player* p = kept_for(w, c); p && slot < p->refits.size()) p->refits.erase(p->refits.begin() + static_cast<std::ptrdiff_t>(slot));
}

Id in_stock(const World& w, Id planet, ShipClass common, bool second) {
    const Id region = w.planets[static_cast<std::size_t>(planet)].region;
    for (const ShipClass k : {local(w, region, common, second), local(w, region, common, !second), common}) {
        if (stocked(w, planet, k)) return variant(w.map, region, k);
    }
    for (int k = kCommonShipCount; k < kShipClassCount; ++k) {
        const auto cls = static_cast<ShipClass>(k);
        if (like(cls) == common && !sold(w, region, cls) && stocked(w, planet, cls)) return variant(w.map, region, cls);
    }
    return kNone;
}

double upkeep(const Config& c, const ShipVariant& v) {
    const double crew = c.ship.classes[static_cast<std::size_t>(v.cls)].crew;
    return v.price * c.fleet.maintenance / 365 + crew * c.fleet.crew_wage;
}

Fleet fleet(const World& w, const Character& c) {
    Fleet f;
    f.lattice_drive = !c.ships.empty();
    for (Id id : c.ships) {
        const ShipVariant& v = w.map.variants[static_cast<std::size_t>(id)];
        f.combat += v.combat;
        f.cargo += v.cargo;
        f.speed = f.count == 0 ? v.speed : std::min(f.speed, v.speed);
        f.run_cost += upkeep(w.config, v);
        f.value += v.price;
        // A prize on its way to be broken up is towed (SYS-14).
        f.lattice_drive = f.lattice_drive && (v.lattice_drive || std::find(c.prize_hulls.begin(), c.prize_hulls.end(), id) != c.prize_hulls.end());
        ++f.count;
    }
    return f;
}

double buy_cost(const Config& c, const ShipVariant& v) { return v.price * (1 + c.ship.insurance_premium); }

double cover_of(const Config& c, const ShipVariant& v) { return v.price * c.ship.insurance_payout; }

void insure(const World& w, Character& c, Id variant) { c.cover += cover_of(w.config, w.map.variants[static_cast<std::size_t>(variant)]); }

void lapse(const World& w, Character& c, Id variant) {
    c.cover = std::max(0.0, c.cover - cover_of(w.config, w.map.variants[static_cast<std::size_t>(variant)]));
}

double claim(World& w, Character& c, Id variant) {
    const double paid = std::min(c.cover, cover_of(w.config, w.map.variants[static_cast<std::size_t>(variant)]));
    if (paid <= 0) return 0;
    c.cover -= paid;
    c.wealth += paid;
    w.ledger.insurance_paid += paid;
    w.ledger.free_money += paid;
    ++w.ledger.claims;
    return paid;
}

}  // namespace lattice::ships
