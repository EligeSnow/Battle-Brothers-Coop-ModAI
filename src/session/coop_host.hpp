#pragma once

#include "../protocol/coop_protocol.hpp"
#include "../transport/coop_transport.hpp"
#include "battle_assignments.hpp"

#include <cstddef>
#include <cstdint>
#include <deque>
#include <string>
#include <vector>

namespace bbcoop::session {

class HostAuthority {
public:
    explicit HostAuthority(std::uint64_t seed) : session_(seed) {}

    // Returns true for an accepted request, including an identical retry.
    // A retry returns the cached response without applying the event again.
    bool handleEvent(protocol::PartyId authenticatedSender, std::uint64_t requestSequence,
                     const protocol::Event& event, transport::Frame& response,
                     std::string& reason);

    const protocol::Session& state() const noexcept { return session_; }
    const BattleAssignments& battles() const noexcept { return battles_; }
    transport::WorldMapSnapshot worldMapSnapshot() const;

    // Only the campaign host applies verified encounter admissions. The
    // game adapter supplies native approach, edge and consent evidence.
    bool approveBattle(protocol::PartyId authority, std::uint64_t id, std::uint32_t opponent,
                       protocol::PartyId startingParty, bool approachVerified,
                       bool consentingAllyNearby) noexcept;
    bool approveReinforcement(protocol::PartyId authority, std::uint64_t id,
                              protocol::PartyId joiningParty, CombatEdge edge,
                              bool approachVerified, bool turnBoundarySafe) noexcept;
    bool applyWithdrawal(protocol::PartyId authority, std::uint64_t id,
                         protocol::PartyId withdrawingParty, bool exitVerified) noexcept;
    bool resolveAssignedBattle(protocol::PartyId battleReporter, std::uint64_t id) noexcept;

private:
    struct CachedRequest {
        std::uint64_t requestSequence{};
        std::vector<std::uint8_t> eventBytes;
        transport::Frame response;
        std::string reason;
        bool accepted{};
    };

    static constexpr std::size_t kReplayCacheLimit = 256;
    protocol::Session session_;
    BattleAssignments battles_;
    std::uint64_t nextResponseSequence_{1};
    std::uint64_t lastRequestSequence_[2]{};
    std::deque<CachedRequest> replayCache_[2];
};

} // namespace bbcoop::session
