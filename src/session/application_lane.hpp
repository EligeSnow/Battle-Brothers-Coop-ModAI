#pragma once

// Ordered, stop-and-wait co-op application documents. The caller must use
// the authenticated peer frame path before receive(), and must not interpret
// a delivery ACK as a successful in-game transaction.

#include "../transport/coop_transport.hpp"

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

enum class ApplicationChannel : std::uint8_t { Trophies = 1, Market = 2, Contracts = 3 };
enum class ApplicationSide : std::uint8_t { Host = 1, Guest = 2 };

class ApplicationLane {
public:
    using Clock = std::chrono::steady_clock;
    static constexpr std::size_t MaxBody = 900;

    explicit ApplicationLane(ApplicationSide side) noexcept : side_(side) {}

    static bool valid(ApplicationChannel channel) noexcept {
        const auto n = static_cast<std::uint8_t>(channel);
        return n >= 1 && n <= 3;
    }

    std::optional<std::uint64_t> publish(ApplicationChannel channel, std::string_view text) {
        if (!valid(channel) || text.empty() || text.size() > MaxBody)
            return std::nullopt;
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
        if (!valid(channel)) return std::nullopt;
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
    std::array<State, 3> states_{};
};

} // namespace bbcoop::session
