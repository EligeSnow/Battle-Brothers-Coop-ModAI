#pragma once

// Ordered, stop-and-wait co-op application documents. The caller must use
// the authenticated peer frame path before receive(), and must not interpret
// a delivery ACK as a successful in-game transaction.

#include "../transport/coop_transport.hpp"
#ifdef BBCOOP_GUEST_SOLO_TACTICAL_QA
#include "guest_solo_tactical_qa.hpp"
#endif

#include <array>
#include <chrono>
#include <cstdint>
#include <limits>
#include <optional>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

namespace bbcoop::session {

enum class ApplicationChannel : std::uint8_t { Trophies = 1, Market = 2, Contracts = 3, SoloOutcomes = 4, WorldCalendar = 5, GuestNeutralNomination = 6, GuestDefenseMetadata = 7
#ifdef BBCOOP_GUEST_SOLO_TACTICAL_QA
    , GuestSoloTacticalQA = 8
#endif
};
enum class ApplicationSide : std::uint8_t { Host = 1, Guest = 2 };

class ApplicationLane {
public:
    using Clock = std::chrono::steady_clock;
    static constexpr std::size_t MaxBody = 900;
#ifdef BBCOOP_GUEST_SOLO_TACTICAL_QA
    static constexpr auto LastChannel = ApplicationChannel::GuestSoloTacticalQA;
#else
    static constexpr auto LastChannel = ApplicationChannel::GuestDefenseMetadata;
#endif

    explicit ApplicationLane(ApplicationSide side) noexcept : side_(side) {}

    static bool valid(ApplicationChannel channel) noexcept {
        const auto n = static_cast<std::uint8_t>(channel);
        return n >= 1 && n <= static_cast<std::uint8_t>(LastChannel);
    }

    std::optional<std::uint64_t> publish(ApplicationChannel channel, std::string_view text) {
        if (!valid(channel) || text.empty() || text.size() > MaxBody ||
            (channel == ApplicationChannel::WorldCalendar &&
             (side_ != ApplicationSide::Host || !text.starts_with("WC1;") || text.size() > 104)) ||
            (channel == ApplicationChannel::GuestNeutralNomination &&
             !validNeutralDocument(side_, text)) ||
            (channel == ApplicationChannel::GuestDefenseMetadata &&
             !validDefenseMetadata(side_, text)))
            return std::nullopt;
#ifdef BBCOOP_GUEST_SOLO_TACTICAL_QA
        if (channel == ApplicationChannel::GuestSoloTacticalQA) {
            solo_tactical_qa::Header h;
            if (!solo_tactical_qa::decode(text, side_ == ApplicationSide::Host, h)) return std::nullopt;
        }
#endif
        for (const unsigned char c : text)
            if (c < 32 || c > 126) return std::nullopt;
        auto& state = states_[index(channel)];
        if (state.outgoing || state.sent == std::numeric_limits<std::uint64_t>::max())
            return std::nullopt;
        transport::Frame frame{transport::PacketType::ApplicationData, state.sent + 1,
            {static_cast<std::uint8_t>(side_), static_cast<std::uint8_t>(channel)}};
        frame.payload.insert(frame.payload.end(), text.begin(), text.end());
        state.outgoing.emplace(std::move(frame));
        state.lastSend.reset();
        ++state.sent;
        return state.sent;
    }

    std::optional<transport::Frame> due(ApplicationChannel channel, Clock::time_point now) const {
        if (!valid(channel)) return std::nullopt;
        const auto& state = states_[index(channel)];
        if (!state.outgoing || (state.lastSend && now - *state.lastSend < std::chrono::milliseconds(140)))
            return std::nullopt;
        return state.outgoing;
    }

    void markSent(ApplicationChannel channel, Clock::time_point now) noexcept {
        if (valid(channel)) states_[index(channel)].lastSend = now;
    }

    std::optional<transport::Frame> receive(const transport::Frame& authenticatedFrame) {
        const auto& bytes = authenticatedFrame.payload;
        if (authenticatedFrame.type != transport::PacketType::ApplicationData ||
            authenticatedFrame.sequence == 0 || bytes.size() < 3 || bytes.size() > 2 + MaxBody ||
            bytes[0] != static_cast<std::uint8_t>(peer()))
            return std::nullopt;
        const auto channel = static_cast<ApplicationChannel>(bytes[1]);
        if (!valid(channel) ||
            (channel == ApplicationChannel::WorldCalendar &&
             (side_ != ApplicationSide::Guest || bytes.size() > 106)) ||
            (channel == ApplicationChannel::GuestNeutralNomination &&
             !validNeutralDocument(peer(), std::string_view(
                 reinterpret_cast<const char*>(bytes.data() + 2), bytes.size() - 2))) ||
            (channel == ApplicationChannel::GuestDefenseMetadata &&
             !validDefenseMetadata(peer(), std::string_view(
                 reinterpret_cast<const char*>(bytes.data() + 2), bytes.size() - 2)))) return std::nullopt;
#ifdef BBCOOP_GUEST_SOLO_TACTICAL_QA
        if (channel == ApplicationChannel::GuestSoloTacticalQA) {
            solo_tactical_qa::Header h;
            const std::string_view doc(reinterpret_cast<const char*>(bytes.data() + 2), bytes.size() - 2);
            if (!solo_tactical_qa::decode(doc, peer() == ApplicationSide::Host, h)) return std::nullopt;
        }
#endif
        for (auto i = std::size_t{2}; i < bytes.size(); ++i)
            if (bytes[i] < 32 || bytes[i] > 126) return std::nullopt;
        auto& state = states_[index(channel)];
        const auto sequence = authenticatedFrame.sequence;
        if (sequence == state.received) {
            if (bytes != state.lastMessage) return std::nullopt;
        } else {
            if (sequence <= state.received || sequence - state.received != 1 || state.pending)
                return std::nullopt;
            state.pending.emplace(bytes.begin() + 2, bytes.end());
            state.received = sequence;
            state.lastMessage = bytes;
        }
        return transport::Frame{transport::PacketType::ApplicationAck, sequence,
            {static_cast<std::uint8_t>(side_), static_cast<std::uint8_t>(channel)}};
    }

    bool acknowledge(const transport::Frame& authenticatedFrame) noexcept {
        const auto& bytes = authenticatedFrame.payload;
        if (authenticatedFrame.type != transport::PacketType::ApplicationAck ||
            authenticatedFrame.sequence == 0 || bytes.size() != 2 ||
            bytes[0] != static_cast<std::uint8_t>(peer())) return false;
        const auto channel = static_cast<ApplicationChannel>(bytes[1]);
        if (!valid(channel)) return false;
        auto& state = states_[index(channel)];
        const auto seq = authenticatedFrame.sequence;
        if (seq <= state.acked) return true;
        if (!state.outgoing || seq != state.outgoing->sequence) return false;
        state.acked = seq;
        state.outgoing.reset();
        return true;
    }

    std::optional<std::string> take(ApplicationChannel channel) {
        if (!valid(channel)) return std::nullopt;
        auto& hold = states_[index(channel)].pending;
        auto result = std::move(hold);
        hold.reset();
        return result;
    }

    std::uint64_t acked(ApplicationChannel channel) const noexcept {
        return valid(channel) ? states_[index(channel)].acked : 0;
    }

    bool quiet() const noexcept {
        for (const auto& state : states_)
            if (state.pending || state.outgoing) return false;
        return true;
    }

private:
    // Only role-bound document types here. Exact offer identity, roster,
    // freshness and explicit UI consent are validated by the game layer.
    static bool validNeutralDocument(ApplicationSide sender, std::string_view body) noexcept {
        if (body.size() <= 4 || body.size() > 128) return false;
        if (sender == ApplicationSide::Host) return body.starts_with("GO1;") || body.starts_with("GA1;");
        return sender == ApplicationSide::Guest &&
            (body.starts_with("GN1;") || body.starts_with("GV1;"));
    }

    // Guest-only scale and position binding for a previously accepted roster.
    // Exact session, roster revision and current tile are checked in the game layer.
    static bool validDefenseMetadata(ApplicationSide sender, std::string_view body) noexcept {
        if (body.size() < 42) return false;
        if (sender == ApplicationSide::Host) return body.starts_with("GF1;") && body.size() <= MaxBody;
        if (sender != ApplicationSide::Guest) return false;
        if (body.starts_with("GD1;")) return body.size() <= 142;
        return body.starts_with("GR1;") && body.size() <= MaxBody;
    }

    struct State {
        std::uint64_t sent{}, acked{}, received{};
        std::optional<transport::Frame> outgoing;
        std::optional<Clock::time_point> lastSend;
        std::optional<std::string> pending;
        std::vector<std::uint8_t> lastMessage;
    };

    static std::size_t index(ApplicationChannel channel) noexcept {
        return static_cast<std::uint8_t>(channel) - 1U;
    }

    ApplicationSide peer() const noexcept {
        return side_ == ApplicationSide::Host ? ApplicationSide::Guest : ApplicationSide::Host;
    }

    ApplicationSide side_;
    std::array<State, static_cast<std::uint8_t>(LastChannel)> states_{};
};

} // namespace bbcoop::session
