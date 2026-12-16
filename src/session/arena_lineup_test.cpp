#include "arena_lineup.hpp"

#include <array>
#include <cassert>
#include <iostream>

using namespace bbcoop::protocol;
using namespace bbcoop::session;

int main() {
    std::array<ArenaFighter, 6> fighters{{
        {PartyId::A, 1, true, true},
        {PartyId::B, 1, true, true},
        {PartyId::B, 2, true, true},
        {PartyId::A, 2, true, true},
        {PartyId::B, 3, true, true},
        {PartyId::A, 3, true, true}
    }};
    const std::span lineup{fighters};
    assert(checkArenaLineup(ArenaFormat::Standard, lineup.first(0)) == ArenaLineupResult::Empty);
    assert(checkArenaLineup(ArenaFormat::Standard, lineup.first(1)) == ArenaLineupResult::Admitted);
    assert(checkArenaLineup(ArenaFormat::Standard, lineup.first(3)) == ArenaLineupResult::Admitted);
    assert(checkArenaLineup(ArenaFormat::Standard, lineup.first(4)) == ArenaLineupResult::TooMany);
    assert(checkArenaLineup(ArenaFormat::Tournament, lineup.first(5)) == ArenaLineupResult::Admitted);
    assert(checkArenaLineup(ArenaFormat::Tournament, lineup) == ArenaLineupResult::TooMany);
    fighters[2].persistentId = 1;
    assert(checkArenaLineup(ArenaFormat::Standard, lineup.first(3)) == ArenaLineupResult::DuplicateFighter);
    fighters[2].persistentId = 2;
    fighters[2].wearsArenaCollar = false;
    assert(checkArenaLineup(ArenaFormat::Standard, lineup.first(3)) == ArenaLineupResult::MissingCollar);
    fighters[2].wearsArenaCollar = true;
    fighters[2].alive = false;
    assert(checkArenaLineup(ArenaFormat::Standard, lineup.first(3)) == ArenaLineupResult::InvalidFighter);
    std::cout << "BB_ARENA_LINEUP_RULES=PASS\n";
}
