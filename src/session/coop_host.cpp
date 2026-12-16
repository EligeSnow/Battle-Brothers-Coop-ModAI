#include "coop_host.hpp"

#include <algorithm>

namespace bbcoop::session {

transport::WorldMapSnapshot HostAuthority::worldMapSnapshot() const {
    auto snapshot = transport::makeWorldMapSnapshot(session_);
    const auto convert = [this](protocol::PartyId party) -> transport::WorldMapSnapshot::Encounter {
        const auto assignment = battles_.assignment(party);
        if (!assignment) return {};
        return {assignment->id, assignment->opponentId, static_cast<std::uint8_t>(assignment->entry),
                static_cast<std::uint8_t>(assignment->edge ? 1 + static_cast<int>(*assignment->edge) : 0),
                assignment->tacticalAuthority};
    };
    snapshot.aEncounter = convert(protocol::PartyId::A);
    snapshot.bEncounter = convert(protocol::PartyId::B);
    return snapshot;
}


bool HostAuthority::approveBattle(protocol::PartyId authority, std::uint64_t id, std::uint32_t opponent,
                                  protocol::PartyId startingParty, bool approachVerified,
                                  bool consentingAllyNearby) noexcept {
    return authority == protocol::PartyId::A && approachVerified && !session_.world().battleActive &&
        battles_.begin(id, startingParty, consentingAllyNearby, opponent);
}

bool HostAuthority::approveReinforcement(protocol::PartyId authority, std::uint64_t id,
                                         protocol::PartyId joiningParty, CombatEdge edge,
                                         bool approachVerified, bool turnBoundarySafe) noexcept {
    return authority == protocol::PartyId::A &&
        battles_.reinforce(id, joiningParty, edge, approachVerified, turnBoundarySafe);
}

bool HostAuthority::applyWithdrawal(protocol::PartyId authority, std::uint64_t id,
                                    protocol::PartyId withdrawingParty, bool exitVerified) noexcept {
    return authority == protocol::PartyId::A &&
        battles_.finishRetreat(id, withdrawingParty, exitVerified);
}

bool HostAuthority::resolveAssignedBattle(protocol::PartyId battleReporter, std::uint64_t id) noexcept {
    return battles_.mayIssueOutcome(id, battleReporter) && battles_.finishBattle(id);
}

bool HostAuthority::handleEvent(protocol::PartyId authenticatedSender,
                                std::uint64_t requestSequence,
                                const protocol::Event& event, transport::Frame& response,
                                std::string& reason) {
    const bool knownSender = authenticatedSender == protocol::PartyId::A ||
                             authenticatedSender == protocol::PartyId::B;
    const auto eventBytes = transport::encodeEvent(event);
    if (knownSender && requestSequence != 0) {
        const auto senderIndex = authenticatedSender == protocol::PartyId::A ? 0u : 1u;
        const auto& cache = replayCache_[senderIndex];
        const auto previous = std::find_if(cache.begin(), cache.end(),
            [requestSequence](const CachedRequest& entry) {
                return entry.requestSequence == requestSequence;
            });
        if (previous != cache.end()) {
            if (previous->eventBytes == eventBytes) {
                response = previous->response;
                reason = previous->reason;
                return previous->accepted;
            }
            reason = "request sequence reused with different event";
            response.sequence = nextResponseSequence_++;
            response.type = transport::PacketType::Reject;
            response.payload.assign(reason.begin(), reason.end());
            return false;
        }
    }

    std::string applyReason;
    bool accepted = false;
    bool cacheResponse = false;
    if (!knownSender) {
        applyReason = "unknown authenticated sender";
    } else {
        auto& lastSequence = lastRequestSequence_[authenticatedSender == protocol::PartyId::A ? 0 : 1];
        if (requestSequence == 0 || requestSequence <= lastSequence) {
            applyReason = "replayed or out-of-order request sequence";
        } else {
            lastSequence = requestSequence;
            cacheResponse = true;
            if (event.actor != authenticatedSender) {
                applyReason = "event actor does not match authenticated sender";
            } else if (event.kind == protocol::EventKind::MoveCompany &&
                       !battles_.mayTravel(authenticatedSender)) {
                applyReason = "company is already assigned to a tactical battle";
            } else if (event.kind == protocol::EventKind::BeginBattle &&
                       (!battles_.mayTravel(protocol::PartyId::A) ||
                        !battles_.mayTravel(protocol::PartyId::B))) {
                applyReason = "legacy shared battle cannot overlap an assigned battle";
            } else {
                accepted = session_.apply(event, applyReason);
            }
        }
    }
    response.sequence = nextResponseSequence_++;
    if (accepted) {
        response.type = transport::PacketType::Ack;
        response.payload = eventBytes;
        reason.clear();
    } else {
        response.type = transport::PacketType::Reject;
        response.payload.assign(applyReason.begin(), applyReason.end());
        reason = applyReason;
    }
    if (cacheResponse) {
        auto& cache = replayCache_[authenticatedSender == protocol::PartyId::A ? 0 : 1];
        cache.push_back(CachedRequest{requestSequence, eventBytes, response, reason, accepted});
        if (cache.size() > kReplayCacheLimit) cache.pop_front();
    }
    return accepted;
}

} // namespace bbcoop::session
