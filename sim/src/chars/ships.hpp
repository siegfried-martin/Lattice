#pragma once

#include <array>
#include "lattice/world.hpp"

// Preset ship variants (MOD-1, CHR-12, CHR-13) and what a fleet adds up to.
namespace lattice::ships {

// Builds every region's catalogue: each of the Authority's ships with the region's own flavour, and the cultures' ships as they are (GEN).
void make_catalogue(World& world);

Id variant(const Map& map, Id region, ShipClass cls);

// Whose ships a region builds besides the Authority's (MIL-34). With the layout (WLD-27) the cultures round the core are Smaxian, Traxian and
// Flaxian in turn; the common region builds only the Authority's, and so does every region of a world without the layout.
ShipCulture culture_of(const World& world, Id region);
// Whether a region's yards build a class: the Authority's everywhere, a culture's only at home. What's for sale is another matter: stocked().
bool sold(const World& world, Id region, ShipClass cls);
// What a region builds in the place of one of the Authority's ships: its culture's own, where it has one, else the Authority's. Some cultures
// have two for a place (a war boar and a cruiser): `second` chooses.
ShipClass local(const World& world, Id region, ShipClass common, bool second = false);

// The people of a sector (WLD-28): the share that's the Authority's, then each culture's. gen::culture_shares, from where the world keeps
// it.
std::array<double, 1 + kShipCultureCount> people(const World& world, Id sector);

// What a yard has for sale just now (WLD-17, WLD-28, MIL-34). How likely a class is at a planet goes by the people there
// (people): a culture's ship is ship.stock_own times that culture's share of them, so all of it at home, less toward the edge
// of its space, and a little over the border. The Authority's is ship.stock_common where none of the people are its own, up to
// ship.stock_own where all are. A haven has the Authority's alone. A shuttle can always be had.
double stock_chance(const World& world, Id planet, ShipClass cls);
// Whether it's there. It stays as it is for ship.stock_days, and each class changes on a day of its own. It goes by the world's seed, the
// planet and the date, so it's the same for everyone who asks and draws no random numbers.
bool stocked(const World& world, Id planet, ShipClass cls);
// The same of a part for one (MIL-37): by whose it is, as their ships are. what: a number of its own.
bool part_stocked(const World& world, Id planet, ShipCulture whose, std::uint32_t what);

// What the player has changed about their ships (MIL-37) goes with each of them. Nothing at all for anyone else's.
const Refit* refit_of(const World& world, const Character& c, std::size_t slot);  // nullptr: as built
void set_refit(World& world, const Character& c, std::size_t slot, Refit refit);  // {} for a ship as built
void drop_refit(World& world, const Character& c, std::size_t slot);              // the ship in this slot is going
// How worn the weapons of the player's ship in this slot are (MIL-40): the game's own text, kept with the ship as its parts are.
const std::string& wear_of(const World& world, const Character& c, std::size_t slot);  // "" as new
void set_wear(World& world, const Character& c, std::size_t slot, std::string wear);
// The ship in stock for the place of one of the Authority's, for someone buying their next: the culture's own (`second` says which first, where
// it has two), else the Authority's, else a neighbour's. A variant, or kNone.
Id in_stock(const World& world, Id planet, ShipClass common, bool second = false);

// A ship's upkeep per day (CHR-9, SYS-21): maintenance on its price, and its class's
// average crew at the crew wage. Fuel is charged per Lattice transit.
double upkeep(const Config& config, const ShipVariant& v);

struct Fleet {
    double combat = 0;  // CHR-12
    double cargo = 0;
    double speed = 0;   // the slowest ship's, in open space
    double run_cost = 0;  // upkeep per day (SYS-21)
    double value = 0;   // what the ships cost new
    int count = 0;
    bool lattice_drive = false;  // every ship has one (TRD-18)
};
Fleet fleet(const World& world, const Character& c);

// Insurance in the price (CHR-21). What a buyer pays for a new ship: its price and the
// premium, ship.insurance_premium of it.
double buy_cost(const Config& config, const ShipVariant& v);
// The cover a ship adds: ship.insurance_payout of its price. A character's cover is one
// sum, not per hull, so payouts never exceed the cover bought.
double cover_of(const Config& config, const ShipVariant& v);
// A ship joined the fleet insured: bought, or seeded at world generation.
void insure(const World& world, Character& c, Id variant);
// A ship left the fleet unlost (sold, replaced): its cover goes with it, no refund.
void lapse(const World& world, Character& c, Id variant);
// A ship was destroyed: pays out its cover, up to what the character holds, as free money
// (MSN-5). Returns the payout.
double claim(World& world, Character& c, Id variant);

}  // namespace lattice::ships
