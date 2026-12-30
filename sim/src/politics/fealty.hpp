#pragma once

#include "lattice/world.hpp"

// Fealty trees (FAC-2). A faction is a root and everything under it; it isn't stored.
// Every planet has its own governor (FAC-1), so fealty is kept per planet: the planet
// whose governor this planet's governor is sworn to.
namespace lattice::fealty {

Id root_of(const World& world, Id planet);
bool same_faction(const World& world, Id a, Id b);
std::vector<Id> faction_planets(const World& world, Id root);
std::vector<Id> vassals(const World& world, Id planet);
// Every planet under this one in its tree, at any depth, nearest levels first.
std::vector<Id> below(const World& world, Id planet);
// Who takes over a root's faction when its seat falls (FAC-17, court round): the direct
// vassal with the most planets below it, the highest net income breaking a tie. None
// if it has no vassals.
Id heir(const World& world, Id root);
// Whether `upper` is somewhere above `planet` in its tree.
bool is_above(const World& world, Id upper, Id planet);

// GEN-8: grows a tree from each seat of power over the Lattice, each planet sworn to a
// nearby planet one step closer to its seat, then frees gen.independent_share of the
// planets with no vassals as their own roots. All factions start at peace.
void make_trees(World& world);

// The faction tax a planet pays: its root's rate, the root itself included (FAC-21, FAC-23).
double faction_rate(const World& world, Id planet);

// A root's faction treasury (FAC-23): how full it is once what it owes in bounties is paid,
// against fealty.full_months of the faction's tax at the norm. 1 is full; never below 0.
double fill(const World& world, Id root);
// Pays up to `amount` out of it, and returns what it paid.
double draw(World& world, Id root, double amount);
// A planet that's no faction's root any more, or whose faction is over: what its faction
// treasury holds goes into its own.
void close_treasury(World& world, Id planet);

// Daily, the planet's taxes (FAC-6, FAC-21, tax round): on its own net income since the
// last settlement, less a loss carried, its faction's rate to its
// faction's treasury (a root pays it too, FAC-23); then tribute_rate
// x (the rest, plus the tribute it received if fealty.cascade) to its liege. Both leave
// its treasury and its income at once, so it budgets on what it keeps.
void settle_taxes(World& world, Id planet);

// Monthly, how its taxes sit with a vassal's governor (FAC-6, FAC-21, tax round): a deed
// toward its liege for tribute, and toward its root for the faction tax, of
// (rate - norm) / room, where room is the share of its income left after running costs
// and the other tax (at least fealty.room_floor). Above the norm it's tax_high, below it
// tax_low.
void tax_opinion(World& world, Id planet, Observer* observer);

// Monthly, the collector's rates (FAC-6, FAC-21, tax round). A liege moves each vassal's
// tribute a step to take all it can: up while it foresees the vassal's opinion of it,
// fealty.foresight_months on at the higher rate, staying at least fealty.safe_opinion;
// down once it doesn't at the current rate. A root sets one faction tax for its faction
// from the faction's treasury (FAC-23): at peace, down a step a month while it's full and back
// to the norm once it isn't; at war, a step up each month it isn't full. It raises
// only while at most fealty.risk_share of its members' income is at members it foresees
// below fealty.safe_opinion of it at the higher rate, and lowers once more than that is.
void set_rates(World& world, Id collector, Observer* observer);

// Weekly (FAC-11, SYS-11): a governor whose opinion of its liege has been below
// fealty.defect_opinion for fealty.defect_weeks defects: to independence if its branch has
// fealty.alone_share of the strength of the strongest faction within fealty.threat_days, else
// to the faction there that suits it best and will have it, else it stays.
void check_defection(World& world, Id planet, Observer* observer);
// Weekly (FAC-24): a faction of at most fealty.petition_planets that can't stand alone joins
// the faction near it that suits it best, with chance fealty.petition_p.
void check_petition(World& world, Id root, Observer* observer);
// What each of those does: a faction joins another, with all its planets, under this lord; and a planet leaves its lord for
// another in another faction, or with kNone to stand alone, and it's held against its governor.
void join(World& world, Id root, Id lord, Observer* observer);
void depart(World& world, Id planet, Id lord, Observer* observer);
// Whether a planet's governor would swear to this lord if it was put to them (CHR-25), by the same reckoning: one with no lord if it
// can't stand alone, one with a lord if it's had enough of them. And if it wouldn't, why, and who it would sooner join.
struct Answer {
    const char* why = nullptr;
    Id rather = kNone;
};
Answer would_serve(const World& world, Id planet, Id lord);
// Swears the planet to a new liege, or none; its vassals go with it. Swearing into its own
// branch would make a cycle, and does nothing.
void swear(World& world, Id planet, Id liege);

}  // namespace lattice::fealty
