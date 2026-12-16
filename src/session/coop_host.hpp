#pragma once

#include "../protocol/coop_protocol.hpp"
#include "../transport/coop_transport.hpp"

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
    std::uint64_t nextResponseSequence_{1};
    std::uint64_t lastRequestSequence_[2]{};
    std::deque<CachedRequest> replayCache_[2];
};

} // namespace bbcoop::session
