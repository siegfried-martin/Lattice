#include "chars/ships.hpp"

#include <algorithm>
#include <cmath>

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
