#include "battle_assignments.hpp"

#include <cassert>
#include <iostream>

using namespace bbcoop::protocol;
using namespace bbcoop::session;

int main() {
    BattleAssignments battles;
    assert(!battles.begin(0, PartyId::A, false));
    assert(!battles.mayTravel(static_cast<PartyId>(255)));
    assert(battles.begin(1, PartyId::A, false));
    assert(!battles.mayTravel(PartyId::A) && battles.mayTravel(PartyId::B));
    assert(!battles.begin(2, PartyId::B, true)); // A is not an available companion.
    assert(battles.begin(2, PartyId::B, false));
    assert(battles.assignment(PartyId::A)->id == 1 && battles.assignment(PartyId::B)->id == 2);
    assert(!battles.reinforce(1, PartyId::B, CombatEdge::East, true, true));
    assert(!battles.finishRetreat(2, PartyId::A, true));
    assert(battles.finishBattle(2) && battles.mayTravel(PartyId::B));
    assert(!battles.begin(2, PartyId::B, false));
    assert(!battles.reinforce(1, PartyId::B, CombatEdge::West, false, true));
    assert(!battles.reinforce(1, PartyId::B, CombatEdge::West, true, false));
    assert(!battles.reinforce(1, PartyId::B, static_cast<CombatEdge>(7), true, true));
    assert(battles.reinforce(1, PartyId::B, CombatEdge::West, true, true));
    const auto joined = battles.assignment(PartyId::B);
    assert(joined->entry == CombatEntry::Reinforcement && joined->edge == CombatEdge::West);
    assert(!battles.finishRetreat(1, PartyId::B, false));
    assert(battles.finishRetreat(1, PartyId::B, true));
    assert(battles.mayTravel(PartyId::B) && !battles.mayTravel(PartyId::A));
    assert(battles.finishBattle(1));
    assert(!battles.finishBattle(1) && !battles.reinforce(1, PartyId::B, CombatEdge::East, true, true));

    assert(battles.begin(3, PartyId::B, true));
    assert(battles.assignment(PartyId::A)->entry == CombatEntry::NearbyAlly);
    assert(battles.assignment(PartyId::B)->entry == CombatEntry::Initial);
    assert(!battles.assignment(PartyId::A)->edge && !battles.assignment(PartyId::B)->edge);
    assert(battles.finishBattle(3));
    assert(battles.mayTravel(PartyId::A) && battles.mayTravel(PartyId::B));
    std::cout << "BB_BATTLE_ASSIGNMENTS=PASS\n";
}
