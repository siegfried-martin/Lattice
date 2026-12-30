#pragma once

#include <vector>

#include "lattice/world.hpp"

// The court (REL-13 to REL-15, FAC-21) and the steward's purse (FAC-16, SYS-17): what a
// governor and a steward take of their planet's income, and what a steward does with it.
namespace lattice::court {

// A planet's monthly net income, tribute received included, as its budget sees it.
double monthly_net(const World& world, Id planet);
// What a planet with that monthly net income pays its governor and its steward (FAC-21): more the richer it is, but not in
// proportion.
double governors_pay(const Config& config, double net);
double stewards_pay(const Config& config, double net);
// A character's own monthly income: its pay from the planet it governs or stewards; 0 for anyone else.
double own_income(const World& world, Id character);
// What it can spend at court without touching its nest egg: its money above
// court.reserve_months of its own income, less what's left of the spy allowance it pays
// (REL-15, SYS-17).
double spare(const World& world, Id character);

// A steward's patrons (REL-15): a vassal planet's liege's governor, or for the root's
// steward, the governors of the root's vassals.
std::vector<Id> patrons(const World& world, Id planet);
// Who the patron could appoint instead (REL-15): its own steward and commanders, and its
// vassals' stewards, besides `self`.
std::vector<Id> rivals(const World& world, Id patron_planet, Id self);

// A gift (REL-13): it costs at least court.gift_months of the receiver's own income, and
// the sender pays the courier run, mission.courier_pay a day. False if it can't afford it.
double gift_worth(const World& world, Id receiver);  // what one to them has to come to
bool send_gift(World& world, Id sender, Id from_planet, Id receiver, Id to_planet, Observer* observer);
// A rumour about a rival (REL-14), costing the courier run. False if it can't afford it.
bool send_rumour(World& world, Id sender, Id from_planet, Id receiver, Id to_planet, Id rival, Observer* observer);
// On arrival: the receiver takes the gift and deed.gift about the sender.
void gift_arrives(World& world, Id sender, Id receiver, double worth, Observer* observer);
// On arrival: traced with chance court.trace, and then the receiver and the rival each take
// deed.slander about the sender; else the receiver takes deed.rumour about the rival.
void rumour_arrives(World& world, Id sender, Id receiver, Id rival, Observer* observer);

// Monthly, at the planet's payment (REL-15): a steward with spare money smears the rival
// its patron likes better, with a chance of its risk tolerance, or else sends a gift: to
// its patron, or for the root's steward, to the vassal that thinks least of it.
void steward_monthly(World& world, Id planet, Observer* observer);

// Who pays for the planet's spy jobs (FAC-16): its steward, else its governor.
Id spymaster(const World& world, Id planet);
// Monthly, before the court spends (SYS-17): at war, the planet's spy allowance for the
// month is spy.share x threat x (1 - risk / 2) of its spymaster's own income; else 0.
void spy_monthly(World& world, Id planet);
// Weekly (SYS-17): jobs against the believed-enemy planets within spy.range_days it has
// heard of least recently, one per target not already covered, as many as what's left of
// the allowance and the payer's money cover, nest egg included. A target with vassals
// gets a copy-data job. A refunded job's pay goes back into the allowance.
void post_spy_job(World& world, Id planet, Observer* observer);

}  // namespace lattice::court
