#include "war/prizes.hpp"

#include <algorithm>

#include "lattice/market.hpp"
#include "chars/characters.hpp"
#include "chars/ships.hpp"
#include "politics/fealty.hpp"
#include "politics/opinion.hpp"
#include "war/armadas.hpp"
#include "war/diplomacy.hpp"

namespace lattice::prizes {

namespace {

std::size_t at(Id i) { return static_cast<std::size_t>(i); }

// Kept sorted by character, so tallies are found and paid in a fixed order (ARC-6).
void add(std::vector<Owed>& list, Id character, double amount) {
    auto it = std::lower_bound(list.begin(), list.end(), character, [](const Owed& o, Id c) { return o.character < c; });
    if (it == list.end() || it->character != character) it = list.insert(it, {character, 0});
    it->amount += amount;
}

}  // namespace

std::vector<Owed> shares(const World& w, const std::vector<Id>& side, double static_power) {
    std::vector<Owed> out;
    double total = std::max(0.0, static_power);
    for (Id id : side) {
        const double p = ships::fleet(w, w.characters[at(id)]).combat;
        out.push_back({id, p});
        total += p;
    }
    for (Owed& o : out) o.amount = total > 0 ? o.amount / total : 0;
    return out;
}

void credit(World& w, const std::vector<Owed>& by, Id victim_faction, double price) {
    if (victim_faction == kNone || price <= 0) return;
    for (const Owed& s : by) {
        const Character& c = w.characters[at(s.character)];
        if (!c.alive || s.amount <= 0) continue;
        const Id root = chars::faction_of(w, c);
        if (root == kNone || root == kPirates || w.planets[at(root)].pirate) continue;
        if (victim_faction != kPirates && !diplomacy::at_war(w, root, victim_faction)) continue;
        const double amount = w.config.bounty.share * price * s.amount;
        add(w.planets[at(root)].bounties, s.character, amount);
        w.ledger.bounties_owed += amount;
    }
}

void owe(World& w, Id root, Id character, double amount) {
    add(w.planets[at(root)].bounties, character, amount);
    w.ledger.bounties_owed += amount;
}

double owed(const World& w, Id root) {
    double sum = 0;
    for (const Owed& o : w.planets[at(root)].bounties) sum += o.amount;
    return sum;
}

void pay(World& w, Id root, Observer* observer) {
    Planet& p = w.planets[at(root)];
    // Who's still owed: the dead and the turned are nobody to pay.
    std::vector<Owed> due;
    double bill = 0;
    for (const Owed& o : p.bounties) {
        const Character& c = w.characters[at(o.character)];
        if (!c.alive || c.pirate) continue;
        due.push_back(o);
        bill += o.amount;
    }
    // A short payday pays everyone the same share (court round), and each grudge is
    // deed.bounty_unpaid x the share unpaid.
    // It comes from the faction's treasury, never the capital's own (FAC-23).
    const double paid_share = bill > 0 ? std::clamp(fealty::draw(w, root, bill) / bill, 0.0, 1.0) : 1;
    if (paid_share < 1) w.ledger.short_paydays += 1;
    std::vector<Owed> left;
    for (const Owed& o : due) {
        const double paid = o.amount * paid_share;
        p.month_military += paid;
        chars::earn_pay(w, o.character, paid, true);
        w.ledger.bounties_paid += paid;
        if (o.amount - paid > 1e-9) {
            left.push_back({o.character, o.amount - paid});
            ++w.ledger.bounties_unpaid;
            if (p.governor != kNone) opinion::deed(w, o.character, p.governor, DeedKind::BountyUnpaid, observer, 1 - paid_share);
        }
    }
    p.bounties = std::move(left);
}

void move(World& w, Id from, Id to) {
    if (from == to) return;
    std::vector<Owed> tallies = std::move(w.planets[at(from)].bounties);
    w.planets[at(from)].bounties.clear();
    if (to == kNone) {
        fealty::close_treasury(w, from);
        return;
    }
    w.planets[at(to)].faction_treasury += w.planets[at(from)].faction_treasury;  // and its money (FAC-23)
    w.planets[at(from)].faction_treasury = 0;
    for (const Owed& o : tallies) add(w.planets[at(to)].bounties, o.character, o.amount);
}

double spoils_of(const World& w, Id planet) {
    const Planet& p = w.planets[at(planet)];
    const auto& s = w.config.spoils;
    // Its prosperity's worth, or a share of a hoard (MIL-19, wealth round): as much as it holds.
    const double treasury = std::max(0.0, p.treasury);
    return std::min(treasury, std::max(s.per_prosperity * p.population * p.productivity, s.treasury_share * treasury));
}

void siege_day(World& w, Id siege) {
    Siege& s = w.sieges[at(siege)];
    const Army& a = w.armies[at(s.army)];
    for (Id m : a.members) add(s.power_days, m, ships::fleet(w, w.characters[at(m)]).combat);
    for (const Player& pl : w.players) {  // a player who's with them (MIL-28)
        if (const double p = armadas::hired(w, pl.character, a); p > 0) add(s.power_days, pl.character, p);
    }
}

namespace {

// Each member's part of a prize: by power x days in the siege, or by power now when it has
// none (taken on the first day, or no siege). Shares sum to 1; empty if nobody has any.
std::vector<Owed> parts(const World& w, const Army& a, const Siege* s) {
    std::vector<Owed> part;
    double total = 0;
    std::vector<Id> who = a.members;
    for (const Player& pl : w.players) {
        if (armadas::hired(w, pl.character, a) > 0) who.push_back(pl.character);
    }
    for (Id m : who) {
        double served = 0;
        if (s) {
            for (const Owed& o : s->power_days) {
                if (o.character == m) served = o.amount;
            }
        }
        part.push_back({m, served});
        total += served;
    }
    if (total <= 0) {
        part.clear();
        for (Id m : a.members) {
            part.push_back({m, ships::fleet(w, w.characters[at(m)]).combat});
            total += part.back().amount;
        }
    }
    if (total <= 0) return {};
    for (Owed& o : part) o.amount /= total;
    return part;
}

}  // namespace

void take_spoils(World& w, Id siege, Observer* observer) {
    const Siege& s = w.sieges[at(siege)];
    const Army& a = w.armies[at(s.army)];
    const double spoils = spoils_of(w, s.planet);
    if (spoils <= 0) return;
    const std::vector<Owed> part = parts(w, a, &s);
    if (part.empty()) return;
    const double amount = market::spend(w.planets[at(s.planet)], spoils);
    for (const Owed& o : part) chars::earn(w.characters[at(o.character)], amount * o.amount, true);
    w.ledger.spoils += amount;
    if (observer) observer->log(w.now, "planet.spoils", s.planet, std::to_string(amount) + " to army " + std::to_string(s.army));
}

void reward(World& w, Id army, Id siege, double amount, Observer* observer, bool saved) {
    const Army& a = w.armies[at(army)];
    const Id root = fealty::root_of(w, a.home);
    if (amount <= 0 || root == kNone || w.planets[at(root)].pirate) return;
    for (const Owed& o : parts(w, a, &w.sieges[at(siege)])) owe(w, root, o.character, amount * o.amount);
    (saved ? w.ledger.saving_bonuses : w.ledger.capture_bonuses) += amount;
    if (observer) observer->log(w.now, "army.reward", army, std::to_string(amount) + " from " + std::to_string(root));
}

}  // namespace lattice::prizes
