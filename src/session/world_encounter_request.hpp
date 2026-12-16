#pragma once

#include <charconv>
#include <cstdint>
#include <limits>
#include <string>
#include <string_view>

namespace bbcoop::session {

// The authenticated peer is always B. An intent carries no supposed local
// party position, actor list, distance or permission to mutate campaign state.
struct WorldEncounterRequest {
    std::uint64_t observedSnapshot{};
    std::uint32_t opponent{};
    std::int32_t opponentX{};
    std::int32_t opponentY{};
    std::uint64_t joinEncounter{}; // zero requests a new encounter
    std::uint64_t nonce{};
    bool operator==(const WorldEncounterRequest&) const = default;
};

inline std::string encodeWorldEncounterRequest(std::uint64_t seed, const WorldEncounterRequest& q) {
    return "WQ1;seed=" + std::to_string(seed) + ";rev=" + std::to_string(q.observedSnapshot) +
        ";opponent=" + std::to_string(q.opponent) + ";x=" + std::to_string(q.opponentX) +
        ";y=" + std::to_string(q.opponentY) + ";join=" + std::to_string(q.joinEncounter) +
        ";nonce=" + std::to_string(q.nonce);
}

inline bool decodeWorldEncounterRequest(std::string_view text, std::uint64_t seed,
                                        WorldEncounterRequest& output) {
    const auto header = "WQ1;seed=" + std::to_string(seed) + ';';
    if (text.size() > 160 || !text.starts_with(header)) return false;
    text.remove_prefix(header.size() - 1); // retain the first field's semicolon
    const auto take = [&text](std::string_view tag, auto& value, bool last = false) {
        if (!text.starts_with(tag)) return false;
        text.remove_prefix(tag.size());
        const auto end = text.find(';');
        if ((end == std::string_view::npos) != last) return false;
        const auto size = last ? text.size() : end;
        if (size == 0) return false;
        const auto number = text.substr(0, size);
        const auto digits = number.starts_with('-') ? number.substr(1) : number;
        if (digits.empty() || (digits[0] == '0' && (digits.size() != 1 || digits.size() != size)))
            return false;
        const auto result = std::from_chars(number.data(), number.data() + size, value);
        if (result.ec != std::errc{} || result.ptr != number.data() + size) return false;
        text.remove_prefix(size);
        return true;
    };
    WorldEncounterRequest q;
    if (!take(";rev=", q.observedSnapshot) || !take(";opponent=", q.opponent) ||
        !take(";x=", q.opponentX) || !take(";y=", q.opponentY) ||
        !take(";join=", q.joinEncounter) || !take(";nonce=", q.nonce, true) ||
        q.observedSnapshot == 0 || q.opponent == 0 ||
        q.opponent > static_cast<std::uint32_t>(std::numeric_limits<std::int32_t>::max()) ||
        q.opponentX < -999999 || q.opponentX > 999999 ||
        q.opponentY < -999999 || q.opponentY > 999999 || q.nonce == 0) return false;
    output = q;
    return true;
}

} // namespace bbcoop::session
