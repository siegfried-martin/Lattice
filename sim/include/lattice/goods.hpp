#pragma once

#include <array>
#include <cstdint>
#include <string_view>

namespace lattice {

// The v1 goods (PRD-1, PRD-13): three life support; the supply chain's seven raws, eight
// components and fuel; eight luxuries (manufactured); ship parts (materiel); and one
// contraband. The names are placeholders (OPN-35). The values are stored in saves:
// changing them bumps kSaveVersion. Lawful goods come first, so 0 to kLawfulGoodCount - 1
// are the lawful ones, and each kind is a contiguous range.
enum Good : std::uint8_t {
    kFood = 0,
    kWater = 1,
    kOxygen = 2,
    // Raws (extracted, PRD-13).
    kMetals = 3,
    kSilicates = 4,
    kCarbon = 5,
    kVolatiles = 6,
    kRareEarths = 7,
    kExotics = 8,  // fringe
    kLatticeOre = 9,
    // Components (refined).
    kAlloys = 10,
    kCeramics = 11,
    kPolymers = 12,
    kChemicals = 13,
    kCircuits = 14,
    kFibres = 15,
    kResonators = 16,
    kEssences = 17,
    kFuel = 18,  // refined from Lattice ore (ECO-11)
    // Luxuries (manufactured).
    kWine = 19,
    kSpice = 20,
    kSilk = 21,
    kTea = 22,
    kPerfume = 23,
    kGlassware = 24,
    kCrystal = 25,
    kAmber = 26,
    kParts = 27,  // materiel: ships, munitions, static defence (PRD-1, ECO-6); manufactured
    kStims = 28,
    kGoodCount = 29,
};

enum class GoodKind : std::uint8_t { LifeSupport, Raw, Component, Fuel, Luxury, Materiel, Contraband };

// A planet's tier in the supply chain (PRD-17). Append only.
enum class Role : std::uint8_t { Extractor, Refiner, Manufacturer };

inline constexpr int kLawfulGoodCount = 28;  // every good but contraband
inline constexpr std::array<Good, 3> kLifeSupport = {kFood, kWater, kOxygen};
inline constexpr std::array<Good, 8> kLuxuries = {kWine, kSpice, kSilk, kTea, kPerfume, kGlassware, kCrystal, kAmber};
inline constexpr std::array<Good, 7> kRaws = {kMetals, kSilicates, kCarbon, kVolatiles, kRareEarths, kExotics, kLatticeOre};
// The raws with home regions (GEN-6); exotics are the fringe's.
inline constexpr std::array<Good, 6> kRegionalRaws = {kMetals, kSilicates, kCarbon, kVolatiles, kRareEarths, kLatticeOre};

constexpr GoodKind kind_of(Good g) {
    return g <= kOxygen       ? GoodKind::LifeSupport
           : g <= kLatticeOre ? GoodKind::Raw
           : g <= kEssences   ? GoodKind::Component
           : g == kFuel       ? GoodKind::Fuel
           : g <= kAmber      ? GoodKind::Luxury
           : g == kParts      ? GoodKind::Materiel
                              : GoodKind::Contraband;
}

// The role whose planets make a good well (PRD-17); life support and contraband have none.
constexpr bool role_makes(Role r, Good g) {
    switch (kind_of(g)) {
        case GoodKind::Raw: return r == Role::Extractor;
        case GoodKind::Component:
        case GoodKind::Fuel: return r == Role::Refiner;
        case GoodKind::Luxury:
        case GoodKind::Materiel: return r == Role::Manufacturer;
        default: return false;
    }
}

// What a good is made from (PRD-13): up to three inputs, kGoodCount for none. Each unit
// made takes good.<g>.input of each.
struct Recipe {
    std::array<Good, 3> in{kGoodCount, kGoodCount, kGoodCount};
    constexpr bool empty() const { return in[0] == kGoodCount; }
};

constexpr Recipe recipe(Good g) {
    switch (g) {
        case kAlloys: return {{kMetals, kCarbon, kGoodCount}};
        case kCeramics: return {{kSilicates, kMetals, kGoodCount}};
        case kPolymers: return {{kCarbon, kVolatiles, kGoodCount}};
        case kChemicals: return {{kVolatiles, kRareEarths, kGoodCount}};
        case kCircuits: return {{kRareEarths, kSilicates, kGoodCount}};
        case kFibres: return {{kCarbon, kSilicates, kGoodCount}};
        case kResonators: return {{kExotics, kMetals, kGoodCount}};
        case kEssences: return {{kExotics, kVolatiles, kGoodCount}};
        case kFuel: return {{kLatticeOre, kGoodCount, kGoodCount}};
        case kWine: return {{kChemicals, kCeramics, kGoodCount}};
        case kSpice: return {{kChemicals, kPolymers, kGoodCount}};
        case kSilk: return {{kFibres, kChemicals, kGoodCount}};
        case kTea: return {{kFibres, kCeramics, kGoodCount}};
        case kPerfume: return {{kEssences, kPolymers, kGoodCount}};
        case kGlassware: return {{kCeramics, kAlloys, kGoodCount}};
        case kCrystal: return {{kResonators, kCircuits, kGoodCount}};
        case kAmber: return {{kEssences, kResonators, kGoodCount}};
        case kParts: return {{kAlloys, kCircuits, kPolymers}};
        default: return {};
    }
}

constexpr std::string_view good_name(Good g) {
    constexpr std::array<std::string_view, kGoodCount> names = {
        "food",      "water",     "oxygen",   "metals",     "silicates", "carbon",   "volatiles", "rare_earths",
        "exotics",   "lattice_ore", "alloys", "ceramics",   "polymers",  "chemicals", "circuits", "fibres",
        "resonators", "essences", "fuel",     "wine",       "spice",     "silk",     "tea",       "perfume",
        "glassware", "crystal",   "amber",    "parts",      "stims"};
    return names[g];
}

constexpr std::string_view role_name(Role r) {
    return r == Role::Extractor ? "extractor" : r == Role::Refiner ? "refiner" : "manufacturer";
}

// A planet makes each of its three goods at one of these (PRD-7). Append only.
enum Tier : std::uint8_t { kHigh = 0, kMedium = 1, kLow = 2 };

}  // namespace lattice
