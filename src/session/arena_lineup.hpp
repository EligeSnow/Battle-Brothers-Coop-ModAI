#pragma once

#include "../protocol/coop_protocol.hpp"

#include <cstddef>
#include <cstdint>
#include <span>

namespace bbcoop::session {

enum class ArenaFormat : std::uint8_t { Standard, Tournament };
enum class ArenaLineupResult : std::uint8_t {
    Admitted,
    Empty,
    TooMany,
    InvalidFighter,
    DuplicateFighter,
    MissingCollar,
};

struct ArenaFighter {
    protocol::PartyId company;
    std::uint32_t persistentId;
    bool alive;
    bool wearsArenaCollar;
};

// The game resolves persistent identifiers and equipment before this check.
// These limits apply to the combined entry, not once for each company.
[[nodiscard]] inline ArenaLineupResult checkArenaLineup(ArenaFormat format,
    std::span<const ArenaFighter> fighters) noexcept {
    constexpr std::size_t regularSlots = 3;
    constexpr std::size_t tournamentSlots = 5;
    std::size_t limit = 0;
    switch (format) {
        case ArenaFormat::Standard: limit = regularSlots; break;
        case ArenaFormat::Tournament: limit = tournamentSlots; break;
        default: return ArenaLineupResult::InvalidFighter;
    }
    if (fighters.empty()) return ArenaLineupResult::Empty;
    if (fighters.size() > limit) return ArenaLineupResult::TooMany;
    for (std::size_t i = 0; i < fighters.size(); ++i) {
        const auto& fighter = fighters[i];
        if ((fighter.company != protocol::PartyId::A && fighter.company != protocol::PartyId::B) ||
            fighter.persistentId == 0 || !fighter.alive) {
            return ArenaLineupResult::InvalidFighter;
        }
        if (!fighter.wearsArenaCollar) return ArenaLineupResult::MissingCollar;
        for (std::size_t j = 0; j < i; ++j) {
            if (fighters[j].company == fighter.company && fighters[j].persistentId == fighter.persistentId) {
                return ArenaLineupResult::DuplicateFighter;
            }
        }
    }
    return ArenaLineupResult::Admitted;
}

} // namespace bbcoop::session
