#pragma once

#include <windows.h>
#include <bcrypt.h>
#include <array>
#include <charconv>
#include <cstdint>
#include <string>
#include <string_view>

namespace bbcoop::session {

inline constexpr std::size_t kSoloWitnessLimit = 1200;

namespace solo_witness_detail {
template<class T>
bool takeNumber(std::string_view& remaining, std::string_view tag, char delimiter, T& value)
{
    if (!remaining.starts_with(tag)) return false;
    remaining.remove_prefix(tag.size());
    const auto end = remaining.find(delimiter);
    const auto field = remaining.substr(0, end);
    if (field.empty()) return false;
    const bool minus = field[0] == '-';
    const auto digits = minus ? field.substr(1) : field;
    if (digits.empty() || (digits[0] == '0' && (minus || digits.size() > 1))) return false;
    for (const char c : digits)
        if (c < '0' || c > '9') return false;
    const auto result = std::from_chars(field.data(), field.data() + field.size(), value);
    if (result.ec != std::errc{} || result.ptr != field.data() + field.size()) return false;
    remaining.remove_prefix(field.size());
    return true;
}
}

// Validate the exact local witness shape before hashing. This is a compact
// observation for the result relay, not an ACK, signature, or save operation.
inline bool checkSoloWitness(std::string_view text, std::uint64_t seed,
                             std::uint64_t encounter, std::uint32_t opponent)
{
    using solo_witness_detail::takeNumber;
    if (text.size() > kSoloWitnessLimit || !text.starts_with("SOW1") ||
        seed == 0 || encounter == 0 || opponent == 0 || opponent > 2147483647U) return false;
    text.remove_prefix(4);
    std::uint64_t s{}, id{};
    std::uint32_t npc{};
    if (!takeNumber(text, ";seed=", ';', s) || s != seed ||
        !takeNumber(text, ";id=", ';', id) || id != encounter ||
        !takeNumber(text, ";npc=", ';', npc) || npc != opponent) return false;
    constexpr std::string_view win = ";owner=party_A;end=win";
    constexpr std::string_view retreat = ";owner=party_A;end=retreat";
    if (text.starts_with(win)) text.remove_prefix(win.size());
    else if (text.starts_with(retreat)) text.remove_prefix(retreat.size());
    else return false;
    std::uint32_t day{}, hour{}, crowns{}, medicine{}, tools{}, ammo{}, count{};
    std::int32_t x{}, y{};
    if (!takeNumber(text, ";calendar=", ',', day) || day < 1 || day > 999999 ||
        !takeNumber(text, ",", ';', hour) || hour > 23 ||
        !takeNumber(text, ";pos=", ',', x) || x < -999999 || x > 999999 ||
        !takeNumber(text, ",", ';', y) || y < -999999 || y > 999999 ||
        !takeNumber(text, ";wallet=", ',', crowns) || crowns > 2147483647U ||
        !takeNumber(text, ",", ',', medicine) || medicine > 10000 ||
        !takeNumber(text, ",", ',', tools) || tools > 10000 ||
        !takeNumber(text, ",", ';', ammo) || ammo > 10000 ||
        !takeNumber(text, ";n=", ';', count) || count > 24) return false;
    std::uint32_t previous{};
    for (std::uint32_t i = 0; i < count; ++i)
    {
        std::uint32_t fighter{}, hp{}, head{}, body{};
        if (!takeNumber(text, ";f=", ',', fighter) || fighter <= previous || fighter > 2147483647U ||
            !takeNumber(text, ",", ',', hp) || hp < 1 || hp > 10000 ||
            !takeNumber(text, ",", ',', head) || head > 10000 ||
            !takeNumber(text, ",", ';', body) || body > 10000) return false;
        previous = fighter;
    }
    return text.empty();
}

inline std::string hashSoloWitness(std::string_view text, std::uint64_t seed,
                                  std::uint64_t encounter, std::uint32_t opponent)
{
    if (!checkSoloWitness(text, seed, encounter, opponent)) return {};
    BCRYPT_ALG_HANDLE alg = nullptr;
    if (BCryptOpenAlgorithmProvider(&alg, BCRYPT_SHA256_ALGORITHM, nullptr, 0) < 0) return {};
    BCRYPT_HASH_HANDLE hash = nullptr;
    std::array<UCHAR, 32> bytes{};
    const bool ok = BCryptCreateHash(alg, &hash, nullptr, 0, nullptr, 0, 0) >= 0 &&
        BCryptHashData(hash, reinterpret_cast<PUCHAR>(const_cast<char*>(text.data())),
                        static_cast<ULONG>(text.size()), 0) >= 0 &&
        BCryptFinishHash(hash, bytes.data(), static_cast<ULONG>(bytes.size()), 0) >= 0;
    if (hash) BCryptDestroyHash(hash);
    BCryptCloseAlgorithmProvider(alg, 0);
    if (!ok) return {};
    const char alphabet[] = "0123456789ABCDEF";
    std::string out;
    out.reserve(bytes.size() * 2);
    for (const UCHAR b : bytes)
    {
        out.push_back(alphabet[b >> 4]);
        out.push_back(alphabet[b & 15]);
    }
    return out;
}

} // namespace bbcoop::session
