#pragma once

#include <array>

#include "lattice/world.hpp"

namespace lattice::gen {

// Fills world.map and world.planets' static fields from the config and the WorldGen
// stream (GEN-1 to GEN-7). Population and growth factor are drawn here too; the
// market and treasury start in economy::init_state (GEN-10).
void generate(World& world);

// The common region under the culture layout (WLD-27): the Authority's core and the gaps between the cultures. kNone without it.
Id common_region(const World& world);
// Whose space a sector is, under the culture layout (WLD-27): 0 the Authority's core, which is what's within gen.core_radius of the map's
// middle, 1 and up a culture's (ShipCulture), -1 a gap between them. -1 everywhere in a world without the layout.
int culture_at(const World& world, Id sector);

// The people of a sector (WLD-28): what share of them is the Authority's (first) and each culture's (ShipCulture). It goes by the border
// the sector is nearest: on the line between two the people are half and half, and ship.border_reach sectors to either side they're all
// that side's. Between two cultures the line wanders, and along it runs a band where others make up enough that neither has half: up to
// gen.border_band sectors wide by the map's middle and gen.border_band_edge at its rim, and in places not there at all. They add up to
// 1. They don't change: they go by the map and the world's seed alone, with no draw. With ship.stock_border at 0 nobody lives over a
// border: every sector is all its own, and a gap nobody's (all 0). All the Authority's in a world without the layout.
using CultureShares = std::array<double, 1 + kShipCultureCount>;
CultureShares culture_shares(const World& world, Id sector);
// The culture a sector's planets are of: the one half or more of its people are, and more than any other. -1 where there's none, as on a
// border.
int majority(const CultureShares& shares);

// The sector a place is in: the one whose middle is nearest.
Id sector_at(const Map& map, double x, double y);

// Offset-coordinate hex neighbours of a sector, in a fixed order.
std::vector<Id> neighbours(const Map& map, Id sector);

}  // namespace lattice::gen
