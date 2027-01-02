#pragma once

#include <vector>

#include "lattice/world.hpp"

// What there is to talk about (DLG-3): who a character is and what it has seen, how its faction's
// war goes, and what's wrong near a place. Everything here only reads the world (DLG-1): the board
// the player reads while they fly is made from it, and the world is the same with it or without.
namespace lattice::talk {

// A character, as someone who might say something.
struct Speaker {
    Id culture = kNone;
    Id root = kNone;       // its faction: a root, kPirates or kNone
    Id from = kNone;       // where it last landed,
    Id bound = kNone;      // and where it's going
    double risk = 0;       // how bold it is, 0 to 1 (CHR-4)
    double opinion = 0;    // what it thinks of the player, -100 to 100 (REL-2)
    bool at_war = false;   // its faction is
    // What it saw where it last landed (INF-3), if it still remembers: how the people looked, 0 to 1, how dear life
    // was against base prices (1: as anywhere), and how many days ago that was. seen < 0: it doesn't.
    double mood = 0, level = 1, seen = -1;
    // What it carries, and what a unit of it cost.
    Good cargo = kGoodCount;
    double paid = 0;
};
// `player`: whose standing with them it says (NET-6); kNone for nobody's.
Speaker speaker(const World& world, Id player, Id character);

// The best trade a character knows of (INF-2): the good with the widest gap between two markets it has seen,
// counting what each would really take or give. It's what it believes, so each end has its age in days.
struct Deal {
    Good good = kGoodCount;  // kGoodCount: it knows of none
    Id buy = kNone, sell = kNone;
    double buy_price = 0, sell_price = 0;
    double buy_days = 0, sell_days = 0;
    double trip = 0;         // days between the two, by its own ship
};
Deal deal(const World& world, Id character);

// A faction's biggest war (DIP-3): the enemy with the most strength.
struct War {
    Id enemy = kNone;       // kNone: it's at peace
    double strength = 1;    // its own over the enemy's
    double lost = 0, taken = 0;  // planets, since it began
    double days = 0;
};
War war(const World& world, Id root);

// Every pair of factions at war, or under a truce: who, which, and how many days since it began.
struct Feud {
    Id a = kNone, b = kNone;
    bool truce = false;
    Id payer = kNone;  // of a truce's tribute, if there's one
    double days = 0;
};
std::vector<Feud> feuds(const World& world);

// Something wrong, or out of the ordinary, at a place.
enum class TroubleKind : std::uint8_t {
    Siege = 0,       // a planet under siege: `by` is the besiegers' faction, power their strength
    GateTaken = 1,   // a gate held against its owners: node, by, and the planet that holds its keys
    GateDark = 2,    // a gate's lanes are off (WLD-9): node, and that planet
    Raid = 3,        // pirates raided traders in a sector, which is given by a planet in it, or kNone, and sector
    Drought = 4,     // a planet makes less of a good,
    Bumper = 5,      // or more,
    Festival = 6,    // or is keeping a festival
    Guard = 7,       // a planet near revolt has called for guards (ECO-13)
    Shortage = 8,    // a planet's people are short of life support: power is how short, 0 to 1
};
struct Trouble {
    TroubleKind kind = TroubleKind::Siege;
    Id planet = kNone, node = kNone, sector = kNone;
    Id by = kNone;
    Good good = kGoodCount;
    double power = 0;
    double days = 0;       // since it began
    double distance = 0;   // from the place asked about, sector widths
    std::int64_t id = 0;   // the same for as long as it's the same trouble
};
// All of it within `range` sector widths of (x, y), nearest first.
std::vector<Trouble> troubles(const World& world, double x, double y, double range);

}  // namespace lattice::talk
