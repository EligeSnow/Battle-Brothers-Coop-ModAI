#pragma once

#include <charconv>
#include <cstdint>
#include <limits>
#include <string>
#include <string_view>

namespace bbcoop::session {

// Signed observation from the guest tactical authority. The campaign host
// must compare the local game's native result before clearing this scope.
struct ScopedVictory {
    std::uint64_t encounter{};
    std::uint32_t opponent{};
    std::uint64_t finalEpoch{};
    std::uint32_t rosterDigest{};
    std::uint64_t nonce{};
    bool operator==(const ScopedVictory&) const = default;
};

inline std::string encodeScopedVictory(std::uint64_t seed, const ScopedVictory& v) {
    return "WV1;seed=" + std::to_string(seed) + ";id=" + std::to_string(v.encounter) +
        ";opponent=" + std::to_string(v.opponent) + ";epoch=" + std::to_string(v.finalEpoch) +
        ";digest=" + std::to_string(v.rosterDigest) + ";nonce=" + std::to_string(v.nonce);
}

inline bool decodeScopedVictory(std::string_view text, std::uint64_t seed, ScopedVictory& output) {
    const auto header = "WV1;seed=" + std::to_string(seed);
    if (text.size() > 160 || !text.starts_with(header)) return false;
    text.remove_prefix(header.size());
    const auto take = [&text](std::string_view tag, auto& value, bool last = false) {
        if (!text.starts_with(tag)) return false;
        text.remove_prefix(tag.size());
        const auto position = text.find(';');
        if ((position == std::string_view::npos) != last) return false;
        const auto count = last ? text.size() : position;
        if (count == 0 || (count > 1 && text.front() == '0')) return false;
        const auto parsed = std::from_chars(text.data(), text.data() + count, value);
        if (parsed.ec != std::errc{} || parsed.ptr != text.data() + count) return false;
        text.remove_prefix(count);
        return true;
    };
    ScopedVictory v;
    if (!take(";id=",v.encounter) || !take(";opponent=",v.opponent) ||
        !take(";epoch=",v.finalEpoch) || !take(";digest=",v.rosterDigest) ||
        !take(";nonce=",v.nonce,true) || !v.encounter || !v.opponent ||
        v.opponent > static_cast<std::uint32_t>(std::numeric_limits<std::int32_t>::max()) ||
        !v.finalEpoch || v.rosterDigest > 65520 || !v.nonce) return false;
    output = v;
    return true;
}

} // namespace bbcoop::session
