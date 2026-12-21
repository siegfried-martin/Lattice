#pragma once

#include "lattice/world.hpp"

// Facts, sharing and automated couriers (INF-2 to INF-8, SYS-15).
namespace lattice::info {

// Records what a market's prices and stocks are now (INF-3).
void observe_market(const World& world, Facts& facts, Id planet);

const PriceFact* find(const Facts& facts, Id planet);

// Weekly: price facts older than knowledge.memory_days are forgotten (INF-5).
void forget(World& world);

// Risk (INF-6): what a character believes about a sector, 0 if it has never looked.
void observe_risk(const World& world, Facts& facts, Id sector);
double believed_risk(const Facts& facts, Id sector);

// War and peace as heard (DIP-5): the state between two roots, peace if unheard of.
void learn_state(Facts& facts, Id root_a, Id root_b, DipState state, Time time);
DipState believed_state(const Facts& facts, Id root_a, Id root_b);
bool believes_war(const Facts& facts, Id root_a, Id root_b);

// Sightings (INF-3): an army seen, kept newest per army.
void add_sighting(Facts& facts, const Sighting& s);

// Whether the facts say a planet is a pirate planet (MOD-8).
bool knows_pirate(const Facts& facts, Id planet);
// A market just seen that wouldn't take a load: it buys none of that good, so far as anyone
// told knows, until it's seen again.
void refused(Facts& facts, Id planet, Good good);

// dst keeps the newer of each subject from either side (INF-4).
void merge_into(Facts& dst, const Facts& src);
// Only who is at war with whom: what an employer tells a hired patrol (MSN-3).
void merge_dips(Facts& dst, const Facts& src);
// Both keep the newer of each subject.
void share(Facts& a, Facts& b);
// dst keeps the newer of each price and sector risk: what the Trade Authority pools (MSN-7).
void merge_markets(Facts& dst, const Facts& src);

// The planet's information (INF-2, SYS-22): the facts of whoever is in charge there, the
// governor at home or else its steward, with the planet's own market freshly observed.
Facts& planet_facts(World& world, Id planet);
// The same, read as it stands.
const Facts& planet_facts(const World& world, Id planet);

// Schedules a recurring automated courier run from every liege to each direct vassal,
// staggered (SYS-15).
void schedule_couriers(World& world);
// A run is due: send it automated, or post it as a courier mission (courier.mission_share).
void courier_due(World& world, Id vassal, Observer* observer);
// Starts an automated run from the vassal's liege.
void send_courier(World& world, Id vassal);
void courier_arrive(World& world, Id run, Observer* observer);

}  // namespace lattice::info
