#pragma once

#include "../protocol/coop_protocol.hpp"

#include <array>
#include <cstddef>
#include <cstdint>
#include <optional>

namespace bbcoop::session {

// Host-side roster only. The caller must derive adjacency, consent, each
// legal entry edge, and each safe turn boundary from the authoritative game.
enum class CombatEntry : std::uint8_t { Initial, NearbyAlly, Reinforcement };
enum class CombatEdge : std::uint8_t { North, East, South, West };

struct CombatAssignment {
    std::uint64_t id;
    CombatEntry entry;
    std::optional<CombatEdge> edge;
    protocol::PartyId tacticalAuthority;
    std::uint32_t opponentId;
};

class BattleAssignments {
public:
    using Party = protocol::PartyId;

    [[nodiscard]] std::optional<CombatAssignment> assignment(Party party) const noexcept {
        if (!knownParty(party)) return std::nullopt;
        return assignments_[index(party)];
    }

    [[nodiscard]] std::uint64_t lastAdmissionId() const noexcept { return newestId_; }

    [[nodiscard]] bool mayTravel(Party party) const noexcept {
        return knownParty(party) && !assignments_[index(party)];
    }

    // Tactical authority follows the party running that battlefield. It is
    // independent of which computer controls the shared campaign clock.
    [[nodiscard]] std::optional<Party> tacticalAuthority(std::uint64_t id) const noexcept {
        for (const auto& entry : assignments_) {
            if (entry && entry->id == id) return entry->tacticalAuthority;
        }
        return std::nullopt;
    }

    [[nodiscard]] bool mayIssueOutcome(std::uint64_t id, Party party) const noexcept {
        return knownParty(party) && tacticalAuthority(id) == party;
    }

    [[nodiscard]] std::optional<std::uint64_t> encounterForOpponent(std::uint32_t opponent) const noexcept {
        if (opponent == 0) return std::nullopt;
        for (const auto& entry : assignments_) {
            if (entry && entry->opponentId == opponent) return entry->id;
        }
        return std::nullopt;
    }

    [[nodiscard]] bool begin(std::uint64_t id, Party starter, bool consentingAllyNearby,
                             std::uint32_t opponent) noexcept {
        if (opponent == 0 || encounterForOpponent(opponent) ||
            id <= newestId_ || !mayTravel(starter)) return false;
        const Party ally = starter == Party::A ? Party::B : Party::A;
        if (consentingAllyNearby && !mayTravel(ally)) return false;
        assignments_[index(starter)] = CombatAssignment{id, CombatEntry::Initial, std::nullopt, starter, opponent};
        if (consentingAllyNearby) {
            assignments_[index(ally)] = CombatAssignment{id, CombatEntry::NearbyAlly, std::nullopt, starter, opponent};
        }
        newestId_ = id;
        return true;
    }

    [[nodiscard]] bool reinforce(std::uint64_t id, Party party, CombatEdge edge,
                                 bool authoritativeApproach, bool safeTurnBoundary) noexcept {
        const auto authority = tacticalAuthority(id);
        if (!authoritativeApproach || !safeTurnBoundary || !knownEdge(edge) || !mayTravel(party) ||
            !authority) return false;
        const auto current = assignment(*authority);
        if (!current || current->id != id) return false;
        assignments_[index(party)] = CombatAssignment{id, CombatEntry::Reinforcement, edge, *authority, current->opponentId};
        return true;
    }

    [[nodiscard]] bool finishRetreat(std::uint64_t id, Party party, bool exitedByVerifiedEdge) noexcept {
        const auto current = assignment(party);
        if (!exitedByVerifiedEdge || !current || current->id != id) return false;
        assignments_[index(party)].reset();
        if (current->tacticalAuthority == party) {
            const Party other = party == Party::A ? Party::B : Party::A;
            auto& survivor = assignments_[index(other)];
            if (survivor && survivor->id == id) survivor->tacticalAuthority = other;
        }
        return true;
    }

    [[nodiscard]] bool finishBattle(std::uint64_t id) noexcept {
        bool found = false;
        for (auto& side : assignments_) {
            if (side && side->id == id) {
                side.reset();
                found = true;
            }
        }
        return found;
    }

private:
    static constexpr bool knownParty(Party party) noexcept {
        return party == Party::A || party == Party::B;
    }

    static constexpr bool knownEdge(CombatEdge edge) noexcept {
        return edge == CombatEdge::North || edge == CombatEdge::East ||
            edge == CombatEdge::South || edge == CombatEdge::West;
    }

    static constexpr std::size_t index(Party party) noexcept {
        return party == Party::A ? 0u : 1u;
    }

    std::array<std::optional<CombatAssignment>, 2> assignments_{};
    std::uint64_t newestId_{0};
};

} // namespace bbcoop::session
