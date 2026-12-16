#include "coop_host.hpp"

#include <algorithm>

namespace bbcoop::session {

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
