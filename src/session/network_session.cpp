#include "network_session.hpp"
#include "solo_battle_witness.hpp"
#include "../persistence/checkpoint.hpp"

#include <algorithm>
#include <array>
#include <charconv>
#include <cstddef>
#include <limits>
#include <span>
#include <utility>
#include <vector>

#include <bcrypt.h>
#include <winsock2.h>

namespace bbcoop::session {
static_assert(persistence::kCheckpointWorldDataKinds == transport::kCheckpointWorldDataKindCount,
              "checkpoint frontier must track every persistent host world-data channel");
namespace {

using Bytes = std::vector<std::uint8_t>;
using Mac = std::array<std::uint8_t, 32>;
constexpr std::size_t kNonceSize = 16;
constexpr std::size_t kMacSize = 32;
constexpr std::size_t kHelloRequestSize = 1 + 8 + kNonceSize + kMacSize;
constexpr std::size_t kHelloResponseSize = 8 + kNonceSize + kNonceSize + kMacSize;

void appendU64(Bytes& bytes, std::uint64_t value) {
    for (unsigned shift = 0; shift < 64; shift += 8)
        bytes.push_back(static_cast<std::uint8_t>(value >> shift));
}

std::uint64_t readU64(std::span<const std::uint8_t> bytes) {
    std::uint64_t value = 0;
    for (unsigned shift = 0; shift < 64; shift += 8)
        value |= static_cast<std::uint64_t>(bytes[shift / 8]) << shift;
    return value;
}

template <std::size_t N>
void appendArray(Bytes& bytes, const std::array<std::uint8_t, N>& array) {
    bytes.insert(bytes.end(), array.begin(), array.end());
}

bool constantTimeEqual(std::span<const std::uint8_t> a,
                       std::span<const std::uint8_t> b) {
    if (a.size() != b.size()) return false;
    std::uint8_t difference = 0;
    for (std::size_t i = 0; i < a.size(); ++i) difference |= a[i] ^ b[i];
    return difference == 0;
}

bool hmac(std::span<const std::uint8_t> key, std::span<const std::uint8_t> data,
          Mac& output, std::string& reason) {
    BCRYPT_ALG_HANDLE algorithm = nullptr;
    BCRYPT_HASH_HANDLE hash = nullptr;
    if (BCryptOpenAlgorithmProvider(&algorithm, BCRYPT_SHA256_ALGORITHM, nullptr,
                                    BCRYPT_ALG_HANDLE_HMAC_FLAG) < 0) {
        reason = "could not open HMAC-SHA256";
        return false;
    }
    bool ok = BCryptCreateHash(algorithm, &hash, nullptr, 0,
                               const_cast<PUCHAR>(key.data()),
                               static_cast<ULONG>(key.size()), 0) >= 0;
    if (ok)
        ok = BCryptHashData(hash, const_cast<PUCHAR>(data.data()),
                            static_cast<ULONG>(data.size()), 0) >= 0;
    if (ok)
        ok = BCryptFinishHash(hash, output.data(),
                              static_cast<ULONG>(output.size()), 0) >= 0;
    if (hash != nullptr) BCryptDestroyHash(hash);
    BCryptCloseAlgorithmProvider(algorithm, 0);
    if (!ok) reason = "HMAC-SHA256 failed";
    return ok;
}

bool randomNonce(std::array<std::uint8_t, kNonceSize>& nonce,
                 std::string& reason) {
    if (BCryptGenRandom(nullptr, nonce.data(), static_cast<ULONG>(nonce.size()),
                        BCRYPT_USE_SYSTEM_PREFERRED_RNG) >= 0) return true;
    reason = "secure nonce generation failed";
    return false;
}

std::span<const std::uint8_t> asBytes(const std::string& text) {
    return {reinterpret_cast<const std::uint8_t*>(text.data()), text.size()};
}

Bytes handshakeData(std::uint8_t label, std::uint64_t seed,
                    const std::array<std::uint8_t, kNonceSize>& clientNonce,
                    const std::array<std::uint8_t, kNonceSize>* hostNonce = nullptr) {
    Bytes data;
    data.reserve(1 + 8 + kNonceSize + (hostNonce ? kNonceSize : 0));
    data.push_back(label);
    appendU64(data, seed);
    appendArray(data, clientNonce);
    if (hostNonce != nullptr) appendArray(data, *hostNonce);
    return data;
}

bool deriveSessionKey(const std::string& secret, std::uint64_t seed,
                      const std::array<std::uint8_t, kNonceSize>& clientNonce,
                      const std::array<std::uint8_t, kNonceSize>& hostNonce,
                      Mac& key, std::string& reason) {
    const auto data = handshakeData('K', seed, clientNonce, &hostNonce);
    return hmac(asBytes(secret), data, key, reason);
}

bool seal(transport::Frame& frame, const Mac& key, std::string& reason) {
    const auto unsignedBytes = transport::encodeFrame(frame);
    Mac signature{};
    if (!hmac(key, unsignedBytes, signature, reason)) return false;
    appendArray(frame.payload, signature);
    return true;
}

bool openSealed(transport::Frame& frame, const Mac& key, std::string& reason) {
    if (frame.payload.size() < kMacSize) {
        reason = "authenticated frame is too short";
        return false;
    }
    Mac signature{};
    std::copy_n(frame.payload.end() - kMacSize, kMacSize, signature.begin());
    frame.payload.resize(frame.payload.size() - kMacSize);
    const auto unsignedBytes = transport::encodeFrame(frame);
    Mac expected{};
    if (!hmac(key, unsignedBytes, expected, reason)) return false;
    if (!constantTimeEqual(signature, expected)) {
        reason = "frame authentication failed";
        return false;
    }
    return true;
}

bool sendPeerPulse(transport::UdpPeer& socket, const transport::Endpoint& peer,
                   const Mac& key, PeerPulse& pulse, std::string& reason) {
    if (!pulse.due()) return true;
    const auto sequence = pulse.next();
    if (sequence == 0) { reason = "peer heartbeat exhausted"; return false; }
    transport::Frame frame{transport::PacketType::PeerHeartbeat, sequence, {}};
    if (!seal(frame, key, reason) || !socket.sendTo(peer, frame, reason)) return false;
    pulse.sent();
    return true;
}

bool isTimeout(const std::string& reason) { return reason == "receive timeout"; }

bool isRetreatTacticalText(std::string_view text) {
    return text.starts_with("TA1;") && text.find(";kind=retreat-edge;") != std::string_view::npos;
}

bool isBandageTacticalText(std::string_view text) {
    return text.starts_with("TA1;") && text.find(";kind=bandage;") != std::string_view::npos;
}

bool isThrowNetTacticalText(std::string_view text) {
    return text.starts_with("TA1;") && text.find(";kind=throw-net;") != std::string_view::npos;
}

#ifdef BBCOOP_PLAYER_ESCAPE_PILOT
constexpr std::string_view playerBreakFree = ";kind=stance;skill=actives.break_free";
#endif

#ifdef BBCOOP_GUEST_FOOTWORK_PILOT
constexpr std::string_view guestFootwork = ";kind=footwork";
#endif

#ifdef BBCOOP_GUEST_STOCK_ABILITY_PILOT
constexpr std::string_view guestAdrenaline = ";kind=stance;skill=actives.adrenaline";
constexpr std::string_view guestDrums = ";kind=stance;skill=actives.drums_of_war";
constexpr std::array<std::string_view, 35> guestDirectStock{
    ";kind=attack;skill=actives.puncture", ";kind=attack;skill=actives.hammer",
    ";kind=attack;skill=actives.crush_armor", ";kind=attack;skill=actives.impale",
    ";kind=attack;skill=actives.strike", ";kind=attack;skill=actives.prong",
    ";kind=attack;skill=actives.flail", ";kind=attack;skill=actives.lash",
    ";kind=attack;skill=actives.batter", ";kind=attack;skill=actives.demolish_armor",
    ";kind=attack;skill=actives.crumble", ";kind=attack;skill=actives.deathblow",
    ";kind=attack;skill=actives.cleave", ";kind=attack;skill=actives.overhead_strike",
    ";kind=attack;skill=actives.pound", ";kind=attack;skill=actives.cudgel",
    ";kind=attack;skill=actives.disarm", ";kind=attack;skill=actives.repel",
    ";kind=attack;skill=actives.slash_lightning", ";kind=attack;skill=actives.gash",
    ";kind=attack;skill=actives.smite", ";kind=attack;skill=actives.split_man",
    ";kind=attack;skill=actives.decapitate", ";kind=attack;skill=actives.hail",
    ";kind=attack;skill=actives.cascade", ";kind=attack;skill=actives.hook",
    ";kind=attack;skill=actives.knock_over", ";kind=attack;skill=actives.strike_down", ";kind=attack;skill=actives.rupture", ";kind=attack;skill=actives.whip", ";kind=attack;skill=actives.knock_out", ";kind=attack;skill=actives.sling_stone", ";kind=attack;skill=actives.throw_spear", ";kind=attack;skill=actives.lunge", ";kind=attack;skill=actives.ignite_firelance"};
constexpr std::array<std::string_view, 7> guestBoundedAreaStock{
    ";kind=area;skill=actives.split_axe", ";kind=area;skill=actives.round_swing",
    ";kind=area;skill=actives.shatter", ";kind=area;skill=actives.swing", ";kind=area;skill=actives.split", ";kind=area;skill=actives.thresh", ";kind=area;skill=actives.reap"};
constexpr std::string_view guestGoblinStake = ";kind=attack;skill=actives.shoot_stake";
constexpr std::string_view guestHandgonne = ";kind=attack;skill=actives.fire_handgonne";
constexpr std::array<std::string_view, 2> guestBowStock{
    ";kind=attack;skill=actives.quick_shot", ";kind=attack;skill=actives.aimed_shot"};
// Player-owned bounded runs, separate from the stock AI projectile replay.
constexpr std::array<std::string_view, 3> guestThrowStock{
    ";kind=attack;skill=actives.throw_axe", ";kind=attack;skill=actives.throw_javelin",
    ";kind=attack;skill=actives.throw_balls"};
#endif

bool isExtendedStanceText(std::string_view text) {
#ifdef BBCOOP_GUEST_STOCK_ABILITY_PILOT
    const auto containsExactAction = [text](std::string_view tag) {
        const auto start = text.find(tag);
        return start != std::string_view::npos && start + tag.size() < text.size() &&
               text[start + tag.size()] == ';';
    };
    if (text.starts_with("TA1;") && (containsExactAction(guestAdrenaline) || containsExactAction(guestDrums) || containsExactAction(guestGoblinStake) || containsExactAction(guestHandgonne) ||
        std::any_of(guestDirectStock.begin(), guestDirectStock.end(), containsExactAction) ||
        std::any_of(guestBoundedAreaStock.begin(), guestBoundedAreaStock.end(), containsExactAction) ||
        std::any_of(guestBowStock.begin(), guestBowStock.end(), containsExactAction) ||
        std::any_of(guestThrowStock.begin(), guestThrowStock.end(), containsExactAction)))
        return true;
#endif
#ifdef BBCOOP_GUEST_FOOTWORK_PILOT
    // Both reviewers reconstruct the exact stock perk order in the same
    // shared encounter. Do not grant an unarmed new transport lane.
    if (text.starts_with("TA1;") && text.find(";kind=footwork;") != std::string_view::npos)
        return true;
#endif
#ifdef BBCOOP_PLAYER_ESCAPE_PILOT
    if (text.starts_with("TA1;") &&
        text.find(";kind=stance;skill=actives.break_free;") != std::string_view::npos) return true;
#endif
    return text.starts_with("TA1;") &&
           (text.find(";kind=stance;skill=actives.riposte;") != std::string_view::npos ||
            text.find(";kind=stance;skill=actives.indomitable;") != std::string_view::npos);
}

bool matchesSharedTacticalEncounter(std::string_view text, const transport::WorldMapSnapshot& view) {
    if (!view.sharedScopedEncounter()) return false;
    const auto at = text.find(";battle=");
    if (at == std::string_view::npos) return false;
    text.remove_prefix(at + 8);
    const auto end = text.find(';');
    if (end == std::string_view::npos) return false;
    return text.substr(0, end) == std::to_string(view.bEncounter.id);
}

bool isWorldEncounterText(std::string_view text) {
    return text.starts_with("WQ1;");
}

bool isScopedVictoryText(std::string_view text) {
    return text.starts_with("WV1;");
}

bool validGuestTacticalText(std::string_view text, std::uint64_t seed) {
    // The target vitality is compared with the host's live actor before use.
    // Stock tactical definitions include targets with 9,999 hit points.
    constexpr std::uint64_t maxStockTargetHitpoints = 10000;
    if (isScopedVictoryText(text)) {
        ScopedVictory parsed;
        return decodeScopedVictory(text, seed, parsed);
    }
    if (isWorldEncounterText(text)) {
        WorldEncounterRequest parsed;
        return decodeWorldEncounterRequest(text, seed, parsed);
    }
    constexpr std::string_view battle = ";battle=";
    constexpr std::string_view epoch = ";epoch=";
    constexpr std::string_view company = ";company=party_B;slot=";
    constexpr std::string_view nonce = ";nonce=";
    const bool isPreview = text.starts_with("QC1;seed=");
    const bool isCheckpoint = text.starts_with("QS1;seed=");
    const bool isContractVote = text.starts_with("QV1;seed=");
    const auto head = std::string(isContractVote ? "QV1;seed=" : isCheckpoint ? "QS1;seed=" :
                                  isPreview ? "QC1;seed=" : "TA1;seed=") + std::to_string(seed);
    if (text.size() > 200 || !text.starts_with(head)) return false;
    text.remove_prefix(head.size());
    const auto take = [&text](std::string_view prefix, std::uint64_t max,
                              bool allowZero = false, bool final = false) {
        if (!text.starts_with(prefix)) return false;
        text.remove_prefix(prefix.size());
        const auto next = text.find(';');
        if ((next == std::string_view::npos) != final) return false;
        const auto end = final ? text.size() : next;
        if (end == 0 || (end > 1 && text.front() == '0')) return false;
        std::uint64_t value = 0;
        const auto result = std::from_chars(text.data(), text.data() + end, value);
        if (result.ec != std::errc{} || result.ptr != text.data() + end ||
            (!allowZero && value == 0) || value > max) return false;
        text.remove_prefix(end);
        return true;
    };
    constexpr auto max = std::numeric_limits<std::uint64_t>::max();
    if (isCheckpoint)
        return take(";generation=", 100000) && take(";snapshot=", max) &&
               take(";nonce=", max, false, true);
    if (isContractVote)
        return take(";rev=", max) && take(";offer=", 2147483647) &&
               take(";nonce=", max) && take(";vote=", 1, true, true);
    // Read-only quest previews share the already authenticated and sequenced
    // guest lane. They are never decoded as tactical/world action events.
    if (isPreview)
        return take(";rev=", max) && take(";offer=", 2147483647) &&
               take(";nonce=", max, false, true);
    if (!take(battle, max) || !take(epoch, max) || !take(company, 64) || !take(nonce, max))
        return false;
    if (text == ";kind=end-turn" || text == ";kind=wait-turn" || text == ";kind=reload-bolt" ||
        text == ";kind=reload-powder") return true;
    constexpr std::string_view bandage = ";kind=bandage";
    if (text.starts_with(bandage)) {
        text.remove_prefix(bandage.size());
        return take(";x=", 255, true) && take(";y=", 255, true, true);
    }
#ifdef BBCOOP_GUEST_FOOTWORK_PILOT
    if (text.starts_with(guestFootwork)) {
        text.remove_prefix(guestFootwork.size());
        return take(";x=", 255, true) && take(";y=", 255, true) &&
               take(";ap=", 20) && take(";fat=", 300, true, true);
    }
#endif
    constexpr std::string_view throwNet = ";kind=throw-net";
    if (text.starts_with(throwNet)) {
        text.remove_prefix(throwNet.size());
        return take(";x=", 255, true) && take(";y=", 255, true) &&
               take(";ap=", 20, true) && take(";fat=", 300, true, true);
    }
    for (const std::string_view verb : {std::string_view(";kind=off-equip"), std::string_view(";kind=off-store")}) {
        if (text.starts_with(verb)) {
            text.remove_prefix(verb.size());
            return take(";bag=", 15, true, true);
        }
    }
    constexpr std::string_view swapMain = ";kind=swap-main";
    if (text.starts_with(swapMain)) {
        text.remove_prefix(swapMain.size());
        return take(";bag=", 15, true, true);
    }
    constexpr std::string_view retreat = ";kind=retreat-edge";
    if (text.starts_with(retreat)) {
        text.remove_prefix(retreat.size());
        if (!take(";x=", 255, true) || !take(";y=", 255, true)) return false;
        return text == ";edge=north" || text == ";edge=south" ||
               text == ";edge=west" || text == ";edge=east";
    }
    constexpr std::string_view aiReceipt = ";kind=ai-receipt";
    if (text.starts_with(aiReceipt)) {
        text.remove_prefix(aiReceipt.size());
        return take(";ap=", 20, true) && take(";fat=", 300, true) &&
               take(";stamp=", 65520, true, true);
    }
    constexpr std::string_view sourceReady = ";kind=encounter-source-ready";
    constexpr std::string_view sourceDeclined = ";kind=encounter-source-declined";
    if (text.starts_with(sourceReady) || text.starts_with(sourceDeclined)) {
        text.remove_prefix(text.starts_with(sourceReady) ? sourceReady.size() : sourceDeclined.size());
        return take(";source=", 2147483647, false, true);
    }
    constexpr std::string_view ready = ";kind=encounter-ready";
    if (text.starts_with(ready)) {
        text.remove_prefix(ready.size());
        return take(";snapshot=", max, false, true);
    }
    constexpr std::string_view receipt = ";kind=result-receipt";
    if (text.starts_with(receipt)) {
        text.remove_prefix(receipt.size());
        return take(";result=", 16, true) && take(";survivors=", 64, true, true);
    }
    constexpr std::string_view bolt = ";kind=attack;skill=actives.shoot_bolt";
    if (text.starts_with(bolt)) {
        text.remove_prefix(bolt.size());
        return take(";x=", 255, true) && take(";y=", 255, true) &&
               take(";hp=", maxStockTargetHitpoints) && take(";ap=", 20) &&
               take(";fat=", 300, true) && take(";ammo=", 100, false, true);
    }
#ifdef BBCOOP_PLAYER_ESCAPE_PILOT
    if (text.starts_with(playerBreakFree)) {
        text.remove_prefix(playerBreakFree.size());
        return take(";ap=", 20) && take(";fat=", 300, true, true);
    }
#endif
#ifdef BBCOOP_GUEST_STOCK_ABILITY_PILOT
    if (text.starts_with(guestAdrenaline)) {
        text.remove_prefix(guestAdrenaline.size());
        return take(";ap=", 20) && take(";fat=", 300, true, true);
    }
    if (text.starts_with(guestDrums)) {
        text.remove_prefix(guestDrums.size());
        return take(";ap=", 20) && take(";fat=", 300, true, true);
    }
    const auto area = std::find_if(guestBoundedAreaStock.begin(), guestBoundedAreaStock.end(),
        [text](std::string_view tag) {
            return text.starts_with(tag) && text.size() > tag.size() && text[tag.size()] == ';';
        });
    if (area != guestBoundedAreaStock.end()) {
        text.remove_prefix(area->size());
        return take(";x=", 255, true) && take(";y=", 255, true) &&
               take(";ap=", 20) && take(";fat=", 300, true, true);
    }
    const auto loadedProjectile = text.starts_with(guestGoblinStake) ? guestGoblinStake :
                                  text.starts_with(guestHandgonne) ? guestHandgonne : std::string_view{};
    if (!loadedProjectile.empty() && text.size() > loadedProjectile.size() &&
        text[loadedProjectile.size()] == ';') {
        text.remove_prefix(loadedProjectile.size());
        return take(";x=", 255, true) && take(";y=", 255, true) &&
               take(";hp=", maxStockTargetHitpoints) && take(";ap=", 20) &&
               take(";fat=", 300, true) && take(";ammo=", 100, false, true);
    }
    const auto bow = std::find_if(guestBowStock.begin(), guestBowStock.end(),
        [text](std::string_view tag) {
            return text.starts_with(tag) && text.size() > tag.size() && text[tag.size()] == ';';
        });
    if (bow != guestBowStock.end()) {
        text.remove_prefix(bow->size());
        return take(";x=", 255, true) && take(";y=", 255, true) &&
               take(";hp=", maxStockTargetHitpoints) && take(";ap=", 20) &&
               take(";fat=", 300, true) && take(";arrows=", 100, false, true);
    }
    const auto thrown = std::find_if(guestThrowStock.begin(), guestThrowStock.end(),
        [text](std::string_view tag) {
            return text.starts_with(tag) && text.size() > tag.size() && text[tag.size()] == ';';
        });
    if (thrown != guestThrowStock.end()) {
        text.remove_prefix(thrown->size());
        return take(";x=", 255, true) && take(";y=", 255, true) &&
               take(";hp=", maxStockTargetHitpoints) && take(";ap=", 20) &&
               take(";fat=", 300, true) && text != ";throwAmmo=1" &&
               take(";throwAmmo=", 100, false, true);
    }
    const auto direct = std::find_if(guestDirectStock.begin(), guestDirectStock.end(),
        [text](std::string_view tag) {
            return text.starts_with(tag) && text.size() > tag.size() && text[tag.size()] == ';';
        });
    if (direct != guestDirectStock.end()) {
        text.remove_prefix(direct->size());
        return take(";x=", 255, true) && take(";y=", 255, true) &&
               take(";hp=", maxStockTargetHitpoints) && take(";ap=", 20) && take(";fat=", 300, true, true);
    }
#endif
    constexpr std::array<std::string_view, 5> stances{
        ";kind=stance;skill=actives.spearwall", ";kind=stance;skill=actives.shieldwall",
        ";kind=stance;skill=actives.recover", ";kind=stance;skill=actives.riposte",
        ";kind=stance;skill=actives.indomitable"};
    const auto stance = std::find_if(stances.begin(), stances.end(),
        [text](std::string_view skill) { return text.starts_with(skill); });
    if (stance != stances.end()) {
        text.remove_prefix(stance->size());
        return take(";ap=", 20) && take(";fat=", 300, true, true);
    }
    constexpr std::array<std::string_view, 7> melee{
        ";kind=attack;skill=actives.thrust", ";kind=attack;skill=actives.slash",
        ";kind=attack;skill=actives.chop", ";kind=attack;skill=actives.stab",
        ";kind=attack;skill=actives.bash", ";kind=attack;skill=actives.knock_back",
        ";kind=attack;skill=actives.split_shield"};
    const auto attack = std::find_if(melee.begin(), melee.end(),
        [text](std::string_view skill) { return text.starts_with(skill); });
    if (attack != melee.end()) {
        text.remove_prefix(attack->size());
        if (!take(";x=", 255, true) || !take(";y=", 255, true) ||
            !take(";hp=", maxStockTargetHitpoints) || !take(";ap=", 20)) return false;
        const bool hasHand = *attack == ";kind=attack;skill=actives.stab" &&
                             text.find(";hand=") != std::string_view::npos;
        if (!hasHand) return take(";fat=", 300, true, true);
        return take(";fat=", 300, true) && (text == ";hand=main" || text == ";hand=off");
    }
    constexpr std::string_view stepReceipt = ";kind=move-receipt";
    if (text.starts_with(stepReceipt)) {
        text.remove_prefix(stepReceipt.size());
        return take(";x=", 255, true) && take(";y=", 255, true) &&
               take(";fat=", 300, true) && take(";ap=", 20, true, true);
    }
    if (!text.starts_with(";kind=move")) return false;
    text.remove_prefix(std::string_view(";kind=move").size());
    return take(";fromX=", 255, true) && take(";fromY=", 255, true) &&
           take(";x=", 255, true) && take(";y=", 255, true) &&
           take(";ap=", 128) && take(";fat=", 10000, true, true);
}

bool validGuestRosterText(std::string_view text, std::uint64_t seed) {
    const std::string prefix = std::string(text.starts_with("RM2|") ? "RM2|" : "RM1|") +
        "party_B|" + std::to_string(seed) + "|";
    if (text.size() > transport::kMaxWorldDataBytes ||
        !text.starts_with(prefix) || text.empty() || text.back() != '\n' ||
        text.find('\0') != std::string_view::npos) return false;
    const auto revisionEnd = text.find('|', prefix.size());
    if (revisionEnd == std::string_view::npos) return false;
    const auto headerEnd = text.find('\n', revisionEnd + 1);
    if (headerEnd == std::string_view::npos) return false;
    std::uint64_t revision = 0;
    const auto revisionText = text.substr(prefix.size(), revisionEnd - prefix.size());
    const auto revisionResult = std::from_chars(
        revisionText.data(), revisionText.data() + revisionText.size(), revision);
    if (revision == 0 || revisionResult.ec != std::errc{} ||
        revisionResult.ptr != revisionText.data() + revisionText.size()) return false;
    unsigned count = 0;
    const auto countText = text.substr(revisionEnd + 1, headerEnd - revisionEnd - 1);
    const auto countResult = std::from_chars(
        countText.data(), countText.data() + countText.size(), count);
    return count <= 64 && countResult.ec == std::errc{} &&
           countResult.ptr == countText.data() + countText.size();
}

constexpr ApplicationChannel applicationChannels[]{
    ApplicationChannel::Trophies, ApplicationChannel::Market, ApplicationChannel::Contracts,
    ApplicationChannel::SoloOutcomes, ApplicationChannel::WorldCalendar, ApplicationChannel::GuestNeutralNomination,
    ApplicationChannel::GuestDefenseMetadata
};

bool flushApplicationLane(ApplicationLane& lane, transport::UdpPeer& socket,
                          const transport::Endpoint& peer, const Mac& key, std::string& reason) {
    const auto now = ApplicationLane::Clock::now();
    for (const auto channel : applicationChannels) {
        auto frame = lane.due(channel, now);
        if (!frame) continue;
        if (!seal(*frame, key, reason) || !socket.sendTo(peer, *frame, reason)) return false;
        lane.markSent(channel, now);
    }
    return true;
}

bool isApplicationFrame(transport::PacketType type) {
    return type == transport::PacketType::ApplicationData || type == transport::PacketType::ApplicationAck;
}

PollResult handleApplicationFrame(bool enabled, ApplicationLane& lane, const transport::Frame& frame,
                                  transport::UdpPeer& socket, const transport::Endpoint& peer,
                                  const Mac& key, std::string& reason) {
    reason.clear();
    if (!enabled) return PollResult::NoPacket;
    if (frame.type == transport::PacketType::ApplicationAck)
        return lane.acknowledge(frame) ? PollResult::Handled : PollResult::NoPacket;
    auto ack = lane.receive(frame);
    if (!ack) return PollResult::NoPacket;
    return seal(*ack, key, reason) && socket.sendTo(peer, *ack, reason)
        ? PollResult::Handled : PollResult::Error;
}

} // namespace

bool HostSession::open(std::uint16_t port, std::uint64_t seed, std::string secret,
                       bool allowLan, std::string& reason) {
    return open(port, seed, std::move(secret), allowLan, reason, {}, {});
}

bool HostSession::open(std::uint16_t port, std::uint64_t seed,
                       std::string secret, bool allowLan, std::string& reason,
                       std::string_view bindIPv4, std::string_view peerIPv4) {
    if (secret.size() < 16 || secret.size() > 1024) {
        reason = "shared secret must contain 16 to 1024 bytes";
        return false;
    }
    if (allowLan) {
        transport::Endpoint expectedPeer;
        if (secret.size() < 32 || !transport::isPrivateCoopPair(bindIPv4, peerIPv4) ||
            !transport::parseEndpoint(std::string(peerIPv4), 1, expectedPeer, reason)) {
            reason = "private host needs one private bind, one permitted private peer and a strong shared secret";
            return false;
        }
        permittedPeerIPv4_ = expectedPeer.ipv4;
    } else if (!peerIPv4.empty()) {
        transport::Endpoint expectedPeer;
        if (!transport::isCoopBindAllowed(peerIPv4, false) ||
            !transport::parseEndpoint(std::string(peerIPv4), 1, expectedPeer, reason)) {
            reason = "non-private sessions may only filter an explicit loopback peer";
            return false;
        }
        permittedPeerIPv4_ = expectedPeer.ipv4;
    }
    if (!socket_.open(port, reason, allowLan, bindIPv4)) return false;
    secret_ = std::move(secret);
    host_ = std::make_unique<HostAuthority>(seed);
    unstartedHostWorldEncounter_.reset();
    startedHostWorldEncounter_.reset();
    application_ = ApplicationLane(ApplicationSide::Host);
    applicationEnabled_ = false;
    return true;
}

transport::WorldMapSnapshot HostSession::snapshot() const {
    return host_->worldMapSnapshot();
}

bool HostSession::admitVerifiedEncounter(std::uint64_t id, std::uint32_t opponent,
                                        protocol::PartyId starter, bool consentingAllyNearby) {
    if (!host_ || !clientJoined_ || peerLink() == PeerLink::Lost ||
        !host_->approveBattle(protocol::PartyId::A, id, opponent, starter, true, consentingAllyNearby))
        return false;
    markScopedSnapshotChanged();
    return true;
}

bool HostSession::settleVerifiedEncounter(std::uint64_t id, protocol::PartyId reporter) {
    if (!host_ || !host_->resolveAssignedBattle(reporter, id)) return false;
    if (startedHostWorldEncounter_ && startedHostWorldEncounter_->id == id)
        startedHostWorldEncounter_.reset();
    if (unstartedHostWorldEncounter_ && unstartedHostWorldEncounter_->id == id)
        unstartedHostWorldEncounter_.reset();
    markScopedSnapshotChanged();
    return true;
}

bool HostSession::reinforceAtVerifiedBoundary(std::uint64_t id, protocol::PartyId joining, CombatEdge edge) {
    // A verified local stock scene does not have the paired mid-battle migration yet.
    if (startedHostWorldEncounter_ && startedHostWorldEncounter_->id == id) return false;
    if (!host_ || !clientJoined_ || peerLink() == PeerLink::Lost ||
        !host_->approveReinforcement(protocol::PartyId::A, id, joining, edge, true, true))
        return false;
    if (unstartedHostWorldEncounter_ && unstartedHostWorldEncounter_->id == id)
        unstartedHostWorldEncounter_.reset();
    markScopedSnapshotChanged();
    return true;
}

bool HostSession::withdrawVerifiedCompany(std::uint64_t id, protocol::PartyId withdrawing) {
    if (!host_) return false;
    const auto a = host_->battles().assignment(protocol::PartyId::A);
    const auto b = host_->battles().assignment(protocol::PartyId::B);
    // The verified guest withdrawal is a real tactical handoff, not a fresh
    // solo reservation. Preserve exact identity so A may settle it later.
    const bool handoff = withdrawing == protocol::PartyId::B && id != 0 &&
        a && b && a->id == id && b->id == id && a->opponentId != 0 &&
        a->opponentId == b->opponentId && a->tacticalAuthority == protocol::PartyId::B &&
        b->tacticalAuthority == protocol::PartyId::B && peerLink() == PeerLink::Live &&
        !startedHostWorldEncounter_ && !unstartedHostWorldEncounter_;
    if (!host_->applyWithdrawal(protocol::PartyId::A, id, withdrawing, true)) return false;
    if (startedHostWorldEncounter_ && startedHostWorldEncounter_->id == id)
        startedHostWorldEncounter_.reset();
    if (unstartedHostWorldEncounter_ && unstartedHostWorldEncounter_->id == id)
        unstartedHostWorldEncounter_.reset();
    if (handoff) {
        const auto remaining = host_->battles().assignment(protocol::PartyId::A);
        if (remaining && remaining->id == id && remaining->opponentId == a->opponentId &&
            remaining->tacticalAuthority == protocol::PartyId::A &&
            !host_->battles().assignment(protocol::PartyId::B))
            startedHostWorldEncounter_ = HostWorldLaunchLease{id, remaining->opponentId};
    }
    markScopedSnapshotChanged();
    return true;
}

void HostSession::markScopedSnapshotChanged() noexcept {
    ++snapshotSequence_;
    lastSnapshotSent_ = {};
}

std::optional<CheckpointTransportStamp> HostSession::checkpointTransportStamp() const {
    if (!host_ || !clientJoined_ || peerLink() == PeerLink::Lost ||
        guestTacticalPending_ || !application_.quiet() ||
        (pendingWorldEncounter_ && std::chrono::steady_clock::now() - worldEncounterReceivedAt_ <=
            std::chrono::seconds(15)) ||
        guestRosterDocument_.revision == 0) return std::nullopt;
    const auto world = snapshot();
    if (world.battleActive || world.hasScopedEncounter()) return std::nullopt;
    CheckpointTransportStamp stamp{world.seed, snapshotSequence_, world.tick, {},
                                  guestRosterDocument_.revision, guestTacticalDocument_.revision};
    for (std::size_t i = 0; i < stamp.hostWorldData.size(); ++i) {
        const auto& stream = outboundWorldData_[i];
        if (stream.ackedRevision != stream.document.revision) return std::nullopt;
        stamp.hostWorldData[i] = stream.document.revision;
    }
    return stamp;
}

std::optional<CheckpointTransportStamp> GuestSession::checkpointTransportStamp() const {
    if (!joined_ || peerLink() == PeerLink::Lost || snapshotSequence_ == 0 ||
        snapshot_.battleActive || snapshot_.hasScopedEncounter() || !npcEntityStreamQueue_.empty() || !application_.quiet() ||
        guestRosterOutgoing_.document.revision == 0 ||
        guestRosterOutgoing_.document.revision != guestRosterOutgoing_.ackedRevision ||
        guestTacticalOutgoing_.revision != guestTacticalAckedRevision_) return std::nullopt;
    CheckpointTransportStamp stamp{snapshot_.seed, snapshotSequence_, snapshot_.tick, {},
                                  guestRosterOutgoing_.ackedRevision, guestTacticalAckedRevision_};
    for (std::size_t i = 0; i < stamp.hostWorldData.size(); ++i) {
        const auto kind = static_cast<transport::WorldDataKind>(i + 1);
        stamp.hostWorldData[i] = worldData(kind).revision;
    }
    return stamp;
}

const transport::WorldDataDocument& HostSession::worldData(
    transport::WorldDataKind kind) const {
    static const transport::WorldDataDocument empty{};
    if (!transport::validWorldDataKind(kind)) return empty;
    return outboundWorldData_[static_cast<std::size_t>(kind) - 1].document;
}

std::uint64_t HostSession::worldDataAckedRevision(
    transport::WorldDataKind kind) const {
    if (!transport::validWorldDataKind(kind)) return 0;
    return outboundWorldData_[static_cast<std::size_t>(kind) - 1].ackedRevision;
}

bool HostSession::publishWorldData(transport::WorldDataKind kind,
                                   std::string text, std::string& reason) {
    reason.clear();
    if (pulse_.state() == PeerLink::Lost) {
        reason = "guest heartbeat expired";
        return false;
    }
    if (!host_ || !transport::validWorldDataKind(kind) ||
        text.size() > transport::kMaxWorldDataBytes ||
        text.find('\0') != std::string::npos) {
        reason = "host unavailable, invalid world-data kind, binary NUL or document over 16 KiB";
        return false;
    }
    auto& outgoing = outboundWorldData_[static_cast<std::size_t>(kind) - 1];
    if (outgoing.document.revision != 0 && outgoing.document.text == text)
        return true;
    if (kind == transport::WorldDataKind::NpcEntityStream &&
        outgoing.document.revision != 0 &&
        outgoing.ackedRevision != outgoing.document.revision) {
        reason = "previous NPC entity stream document is not acknowledged";
        return false;
    }
    if (outgoing.document.revision == std::numeric_limits<std::uint64_t>::max()) {
        reason = "world-data revision exhausted";
        return false;
    }
    ++outgoing.document.revision;
    outgoing.document.text = std::move(text);
    outgoing.ackedRevision = 0;
    outgoing.nextChunk = 0;
    outgoing.lastCompleteSend = {};
    return true;
}

bool HostSession::handleHello(const transport::Frame& frame,
                              const transport::Endpoint& source,
                              std::string& reason) {
    if (frame.payload.size() != kHelloRequestSize || frame.payload[0] != 1 ||
        readU64(std::span<const std::uint8_t>(frame.payload).subspan(1, 8)) !=
            host_->state().world().seed) {
        reason = "hello role, length or seed mismatch";
        return false;
    }
    const auto data = handshakeData('J', host_->state().world().seed,
        [&] {
            std::array<std::uint8_t, kNonceSize> nonce{};
            std::copy_n(frame.payload.begin() + 9, kNonceSize, nonce.begin());
            return nonce;
        }());
    Mac expected{};
    if (!hmac(asBytes(secret_), data, expected, reason)) return false;
    if (!constantTimeEqual(std::span<const std::uint8_t>(frame.payload).last(kMacSize),
                           expected)) {
        reason = "hello authentication failed";
        return false;
    }
    std::array<std::uint8_t, kNonceSize> requestedNonce{};
    std::copy_n(frame.payload.begin() + 9, kNonceSize, requestedNonce.begin());
    if (clientJoined_ && (source != clientEndpoint_ || requestedNonce != clientNonce_)) {
        reason = "guest slot already bound to another endpoint";
        return false;
    }
    if (!clientJoined_) {
        clientEndpoint_ = source;
        clientNonce_ = requestedNonce;
        if (!randomNonce(hostNonce_, reason) ||
            !deriveSessionKey(secret_, host_->state().world().seed,
                              clientNonce_, hostNonce_, sessionKey_, reason)) return false;
        clientJoined_ = true;
        pulse_.connected();
    }
    transport::Frame reply{transport::PacketType::Hello, 1, {}};
    appendU64(reply.payload, host_->state().world().seed);
    appendArray(reply.payload, clientNonce_);
    appendArray(reply.payload, hostNonce_);
    const auto responseData = handshakeData('H', host_->state().world().seed,
                                            clientNonce_, &hostNonce_);
    Mac signature{};
    if (!hmac(asBytes(secret_), responseData, signature, reason)) return false;
    appendArray(reply.payload, signature);
    if (!socket_.sendTo(clientEndpoint_, reply, reason)) return false;
    return sendSnapshot(reason);
}

bool HostSession::sendSnapshot(std::string& reason) {
    if (!clientJoined_) return true;
    transport::Frame frame{transport::PacketType::Snapshot, snapshotSequence_,
        transport::encodeWorldMapSnapshot(snapshot())};
    if (!seal(frame, sessionKey_, reason) ||
        !socket_.sendTo(clientEndpoint_, frame, reason)) return false;
    lastSnapshotSent_ = std::chrono::steady_clock::now();
    return true;
}

bool HostSession::sendNextWorldDataChunk(std::string& reason) {
    if (!clientJoined_) return true;
    const auto now = std::chrono::steady_clock::now();
    for (std::size_t attempt = 0; attempt < transport::kWorldDataKindCount; ++attempt) {
        const auto slot = (nextWorldDataKind_ + attempt) % transport::kWorldDataKindCount;
        auto& outgoing = outboundWorldData_[slot];
        const auto revision = outgoing.document.revision;
        if (revision == 0 || outgoing.ackedRevision == revision ||
            (outgoing.nextChunk == 0 && outgoing.lastCompleteSend !=
                std::chrono::steady_clock::time_point{} &&
             now - outgoing.lastCompleteSend < std::chrono::seconds(1)))
            continue;
        const auto kind = static_cast<transport::WorldDataKind>(slot + 1);
        transport::WorldDataChunk chunk;
        if (!transport::makeWorldDataChunk(kind, revision, outgoing.document.text,
                                           outgoing.nextChunk, chunk, reason)) return false;
        transport::Frame frame{transport::PacketType::WorldData, revision,
                               transport::encodeWorldDataChunk(chunk)};
        if (!seal(frame, sessionKey_, reason) ||
            !socket_.sendTo(clientEndpoint_, frame, reason)) return false;
        ++outgoing.nextChunk;
        if (outgoing.nextChunk == chunk.count) {
            outgoing.nextChunk = 0;
            outgoing.lastCompleteSend = now;
        }
        nextWorldDataKind_ = static_cast<std::uint8_t>(
            (slot + 1) % transport::kWorldDataKindCount);
        return true;
    }
    return true;
}

PollResult HostSession::poll(int timeoutMilliseconds, std::string& reason) {
    if (!host_ || timeoutMilliseconds < 0) {
        reason = "host session is not open or timeout is negative";
        return PollResult::Error;
    }
    if (clientJoined_ && !sendPeerPulse(socket_, clientEndpoint_, sessionKey_, pulse_, reason))
        return PollResult::Error;
    if (clientJoined_ && std::chrono::steady_clock::now() - lastSnapshotSent_ >=
                             std::chrono::seconds(1) && !sendSnapshot(reason))
        return PollResult::Error;
    if (pulse_.state() != PeerLink::Lost && !sendNextWorldDataChunk(reason)) return PollResult::Error;
    if (clientJoined_ && applicationEnabled_ && pulse_.state() != PeerLink::Lost &&
        !flushApplicationLane(application_, socket_, clientEndpoint_, sessionKey_, reason))
        return PollResult::Error;
    transport::Frame frame;
    transport::Endpoint source;
    const auto allowed = clientJoined_ ? clientEndpoint_ : transport::Endpoint{permittedPeerIPv4_,0};
    if (!socket_.receiveFrom(frame, source, timeoutMilliseconds, reason, allowed)) {
        if (isTimeout(reason) || reason == "peer filtered before decoding") {
            reason.clear();
            return PollResult::NoPacket;
        }
        return PollResult::Error;
    }
    if (frame.type == transport::PacketType::Hello)
        return handleHello(frame, source, reason) ? PollResult::Handled : PollResult::Error;
    if (!clientJoined_ || source != clientEndpoint_ ||
        (frame.type != transport::PacketType::Event &&
         frame.type != transport::PacketType::WorldDataAck &&
         frame.type != transport::PacketType::GuestRosterData &&
         frame.type != transport::PacketType::GuestTacticalCommand &&
         frame.type != transport::PacketType::PeerHeartbeat && !isApplicationFrame(frame.type))) {
        reason = "packet from unbound endpoint or wrong packet type";
        return PollResult::Error;
    }
    if (!openSealed(frame, sessionKey_, reason)) return PollResult::Error;
    if (frame.type == transport::PacketType::PeerHeartbeat) {
        if (!frame.payload.empty() || frame.sequence == 0) {
            reason = "invalid guest heartbeat";
            return PollResult::Error;
        }
        pulse_.receive(frame.sequence);
        return PollResult::Handled;
    }
    if (pulse_.state() == PeerLink::Lost) return PollResult::NoPacket;
    if (isApplicationFrame(frame.type))
        return handleApplicationFrame(applicationEnabled_, application_, frame, socket_, clientEndpoint_, sessionKey_, reason);
    if (frame.type == transport::PacketType::GuestTacticalCommand) {
        if (frame.payload.empty() || frame.payload.size() > 200 || frame.sequence == 0) {
            reason = "invalid guest tactical command size or sequence";
            return PollResult::Error;
        }
        const std::string_view text(reinterpret_cast<const char*>(frame.payload.data()),
                                    frame.payload.size());
        if (!validGuestTacticalText(text, host_->state().world().seed)) {
            reason = "invalid guest tactical command";
            return PollResult::Error;
        }
        if (frame.sequence > guestTacticalDocument_.revision && isScopedVictoryText(text) &&
            !scopedVictoryInboxEnabled_) {
            reason = "scoped victory requires a configured host consumer";
            return PollResult::Error;
        }
        if (frame.sequence > guestTacticalDocument_.revision && isWorldEncounterText(text) &&
            !worldEncounterInboxEnabled_) {
            reason = "world encounter intents require a configured host consumer";
            return PollResult::Error;
        }
        if (frame.sequence > guestTacticalDocument_.revision &&
            (isBandageTacticalText(text) || isExtendedStanceText(text) || isThrowNetTacticalText(text))) {
            const auto view = snapshot();
            const auto armed = isBandageTacticalText(text) ? bandageEncounter_ :
                (isThrowNetTacticalText(text) ? throwNetEncounter_ : extendedStanceEncounter_);
            if (armed == 0 || armed != view.bEncounter.id || !matchesSharedTacticalEncounter(text, view)) {
                reason = "equipment action requires an active armed shared encounter";
                return PollResult::Error;
            }
        }
        if (frame.sequence > guestTacticalDocument_.revision && isRetreatTacticalText(text) &&
            (!retreatInboxEnabled_ || (!host_->state().world().battleActive && !snapshot().sharedScopedEncounter()))) {
            reason = "retreat orders require an active battle with a configured retreat consumer";
            return PollResult::Error;
        }
        if (frame.sequence > guestTacticalDocument_.revision && host_->state().world().battleActive) {
            if (text.starts_with("QC1;")) {
                reason = "contract previews are world-phase only";
                return PollResult::Error;
            }
            if (text.starts_with("QV1;")) {
                reason = "contract votes are world-phase only";
                return PollResult::Error;
            }
            if (text.starts_with("QS1;")) {
                reason = "checkpoint consent is world-phase only";
                return PollResult::Error;
            }
        }
        if (frame.sequence < guestTacticalDocument_.revision) {
            reason.clear();
            return PollResult::Handled;
        }
        if (frame.sequence == guestTacticalDocument_.revision) {
            if (guestTacticalDocument_.text != text) {
                reason = "conflicting guest tactical retry";
                return PollResult::Error;
            }
        } else {
            if (frame.sequence - guestTacticalDocument_.revision != 1) {
                reason = "guest tactical sequence gap";
                return PollResult::Error;
            }
            if (guestTacticalPending_) {
                reason.clear();
                return PollResult::Handled; // one-slot backpressure; guest retries
            }
            guestTacticalDocument_ = {frame.sequence, std::string(text)};
            guestTacticalPending_ = true;
        }
        transport::Frame ack{transport::PacketType::GuestTacticalAck, frame.sequence, {}};
        appendU64(ack.payload, frame.sequence);
        if (!seal(ack, sessionKey_, reason) || !socket_.sendTo(clientEndpoint_, ack, reason))
            return PollResult::Error;
        reason.clear();
        return PollResult::Handled;
    }
    if (frame.type == transport::PacketType::GuestRosterData) {
        transport::WorldDataChunk chunk;
        if (!transport::decodeWorldDataChunk(frame.payload, chunk, reason) ||
            chunk.kind != transport::WorldDataKind::Roster ||
            frame.sequence != chunk.revision) {
            if (reason.empty()) reason = "invalid guest roster chunk";
            return PollResult::Error;
        }
        bool completed = false;
        if (!guestRosterIncoming_.accept(chunk, completed, reason))
            return PollResult::Error;
        if (completed) {
            const auto& candidate = guestRosterIncoming_.document(
                transport::WorldDataKind::Roster);
            if (!validGuestRosterText(candidate.text, host_->state().world().seed)) {
                reason = "guest roster role, seed or header mismatch";
                return PollResult::Error;
            }
            guestRosterDocument_ = candidate;
            transport::Frame ack{transport::PacketType::GuestRosterAck,
                                 chunk.revision, {}};
            appendU64(ack.payload, chunk.revision);
            if (!seal(ack, sessionKey_, reason) ||
                !socket_.sendTo(clientEndpoint_, ack, reason)) return PollResult::Error;
        }
        reason.clear();
        return PollResult::Handled;
    }
    if (frame.type == transport::PacketType::WorldDataAck) {
        if (frame.payload.size() != 9) {
            reason = "invalid world-data acknowledgement length";
            return PollResult::Error;
        }
        const auto kind = static_cast<transport::WorldDataKind>(frame.payload[0]);
        const auto revision = readU64(std::span<const std::uint8_t>(frame.payload).subspan(1));
        if (!transport::validWorldDataKind(kind) || revision != frame.sequence) {
            reason = "invalid world-data acknowledgement";
            return PollResult::Error;
        }
        auto& outgoing = outboundWorldData_[static_cast<std::size_t>(kind) - 1];
        if (revision == outgoing.document.revision)
            outgoing.ackedRevision = revision;
        reason.clear();
        return PollResult::Handled;
    }
    protocol::Event event;
    transport::Frame response;
    if (!transport::decodeEvent(frame.payload, event, reason)) {
        response = {transport::PacketType::Reject, frame.sequence, {}};
        response.payload.assign(reason.begin(), reason.end());
    } else {
        host_->handleEvent(protocol::PartyId::B, frame.sequence, event, response, reason);
    }
    // The guest correlates a response with its request. HostAuthority's own
    // response sequence stays intact for duplicate/replay detection.
    Bytes taggedPayload;
    appendU64(taggedPayload, frame.sequence);
    taggedPayload.insert(taggedPayload.end(), response.payload.begin(), response.payload.end());
    response.payload = std::move(taggedPayload);
    if (!seal(response, sessionKey_, reason) ||
        !socket_.sendTo(clientEndpoint_, response, reason)) return PollResult::Error;
    if (response.type == transport::PacketType::Ack) {
        if (frame.sequence > lastAppliedBRequest_) {
            lastAppliedBRequest_ = frame.sequence;
            ++snapshotSequence_;
        }
        if (!sendSnapshot(reason)) return PollResult::Error;
    }
    reason.clear();
    return PollResult::Handled;
}

bool HostSession::publishHostEvent(std::uint64_t requestSequence,
                                   const protocol::Event& event,
                                   std::string& reason) {
    if (!host_) { reason = "host session is not open"; return false; }
    if (pulse_.state() == PeerLink::Lost) { reason = "guest heartbeat expired"; return false; }
    transport::Frame response;
    const bool accepted = host_->handleEvent(protocol::PartyId::A,
                                              requestSequence, event, response, reason);
    if (accepted) {
        if (requestSequence > lastAppliedARequest_) {
            lastAppliedARequest_ = requestSequence;
            ++snapshotSequence_;
        }
        if (clientJoined_) sendSnapshot(reason);
    }
    return accepted;
}

bool GuestSession::open(std::uint16_t localPort, std::string_view hostIPv4, std::uint16_t hostPort,
                        std::uint64_t seed, std::string secret, std::string& reason) {
    return open(localPort, hostIPv4, hostPort, seed, std::move(secret), reason, {});
}

bool GuestSession::open(std::uint16_t localPort, std::string_view hostIPv4,
                        std::uint16_t hostPort, std::uint64_t seed,
                        std::string secret, std::string& reason, std::string_view bindIPv4) {
    if (secret.size() < 16 || secret.size() > 1024) {
        reason = "shared secret must contain 16 to 1024 bytes";
        return false;
    }
    if (!transport::parseEndpoint(std::string(hostIPv4), hostPort, hostEndpoint_, reason))
        return false;
    const bool remoteHost = (ntohl(hostEndpoint_.ipv4) >> 24) != 127;
    if (remoteHost && (secret.size() < 32 ||
                       !transport::isPrivateCoopPair(bindIPv4, hostIPv4))) {
        reason = "private join needs an explicit private local address and private host; no public connections";
        return false;
    }
    if (!socket_.open(localPort, reason, remoteHost, bindIPv4)) return false;
    secret_ = std::move(secret);
    seed_ = seed;
    application_ = ApplicationLane(ApplicationSide::Guest);
    applicationEnabled_ = false;
    npcEntityStreamQueue_.clear();
    npcEntityStreamQueueBytes_ = 0;
    npcEntityStreamLastQueuedRevision_ = 0;
    if (!randomNonce(clientNonce_, reason)) return false;
    return retryJoin(reason);
}

bool GuestSession::retryJoin(std::string& reason) {
    if (secret_.empty() || hostEndpoint_.port == 0) {
        reason = "guest is not configured";
        return false;
    }
    transport::Frame hello{transport::PacketType::Hello, 1, {}};
    hello.payload.push_back(1); // guest company B
    appendU64(hello.payload, seed_);
    appendArray(hello.payload, clientNonce_);
    const auto data = handshakeData('J', seed_, clientNonce_);
    Mac signature{};
    if (!hmac(asBytes(secret_), data, signature, reason)) return false;
    appendArray(hello.payload, signature);
    return socket_.sendTo(hostEndpoint_, hello, reason);
}

PollResult GuestSession::poll(int timeoutMilliseconds, std::string& reason) {
    if (hostEndpoint_.port == 0 || timeoutMilliseconds < 0) {
        reason = "guest is not configured or timeout is negative";
        return PollResult::Error;
    }
    if (joined_ && !sendPeerPulse(socket_, hostEndpoint_, sessionKey_, pulse_, reason))
        return PollResult::Error;
    if (joined_ && pulse_.state() != PeerLink::Lost &&
        (!sendNextGuestRosterChunk(reason) || !sendGuestTactical(reason)))
        return PollResult::Error;
    if (joined_ && applicationEnabled_ && pulse_.state() != PeerLink::Lost &&
        !flushApplicationLane(application_, socket_, hostEndpoint_, sessionKey_, reason))
        return PollResult::Error;
    transport::Frame frame;
    transport::Endpoint source;
    if (!socket_.receiveFrom(frame, source, timeoutMilliseconds, reason, hostEndpoint_)) {
        if (isTimeout(reason) || reason == "peer filtered before decoding") {
            reason.clear();
            return PollResult::NoPacket;
        }
        return PollResult::Error;
    }
    if (source != hostEndpoint_) {
        reason = "packet from unexpected host endpoint";
        return PollResult::Error;
    }
    if (!joined_) {
        if (frame.type == transport::PacketType::Snapshot || frame.type == transport::PacketType::PeerHeartbeat) {
            // UDP may reorder the initial signed snapshot before Hello.
            // The host heartbeat will retransmit it after authentication.
            reason.clear();
            return PollResult::Handled;
        }
        if (frame.type != transport::PacketType::Hello ||
            frame.payload.size() != kHelloResponseSize ||
            readU64(std::span<const std::uint8_t>(frame.payload).first(8)) != seed_ ||
            !constantTimeEqual(std::span<const std::uint8_t>(frame.payload).subspan(8, kNonceSize),
                               clientNonce_)) {
            reason = "invalid host hello";
            return PollResult::Error;
        }
        std::copy_n(frame.payload.begin() + 8 + kNonceSize, kNonceSize,
                    hostNonce_.begin());
        const auto data = handshakeData('H', seed_, clientNonce_, &hostNonce_);
        Mac expected{};
        if (!hmac(asBytes(secret_), data, expected, reason)) return PollResult::Error;
        if (!constantTimeEqual(std::span<const std::uint8_t>(frame.payload).last(kMacSize),
                               expected)) {
            reason = "host hello authentication failed";
            return PollResult::Error;
        }
        if (!deriveSessionKey(secret_, seed_, clientNonce_, hostNonce_,
                              sessionKey_, reason)) return PollResult::Error;
        joined_ = true;
        pulse_.connected();
        reason.clear();
        return PollResult::Handled;
    }
    if (frame.type == transport::PacketType::Hello) {
        reason.clear();
        return PollResult::Handled; // delayed retry response
    }
    if (!openSealed(frame, sessionKey_, reason)) return PollResult::Error;
    if (frame.type == transport::PacketType::PeerHeartbeat) {
        if (!frame.payload.empty() || frame.sequence == 0) {
            reason = "invalid host heartbeat";
            return PollResult::Error;
        }
        pulse_.receive(frame.sequence);
        return PollResult::Handled;
    }
    if (pulse_.state() == PeerLink::Lost) return PollResult::NoPacket;
    if (isApplicationFrame(frame.type))
        return handleApplicationFrame(applicationEnabled_, application_, frame, socket_, hostEndpoint_, sessionKey_, reason);
    if (frame.type == transport::PacketType::GuestTacticalAck) {
        if (frame.payload.size() != 8 || frame.sequence == 0 ||
            readU64(frame.payload) != frame.sequence) {
            reason = "invalid guest tactical delivery acknowledgement";
            return PollResult::Error;
        }
        if (frame.sequence == guestTacticalOutgoing_.revision)
            guestTacticalAckedRevision_ = frame.sequence;
    } else if (frame.type == transport::PacketType::GuestRosterAck) {
        if (frame.payload.size() != 8 ||
            readU64(frame.payload) != frame.sequence) {
            reason = "invalid guest roster acknowledgement";
            return PollResult::Error;
        }
        if (frame.sequence == guestRosterOutgoing_.document.revision)
            guestRosterOutgoing_.ackedRevision = frame.sequence;
    } else if (frame.type == transport::PacketType::WorldData) {
        transport::WorldDataChunk chunk;
        if (!transport::decodeWorldDataChunk(frame.payload, chunk, reason) ||
            frame.sequence != chunk.revision) {
            if (reason.empty()) reason = "world-data frame revision mismatch";
            return PollResult::Error;
        }
        bool completed = false;
        if (!worldData_.accept(chunk, completed, reason)) return PollResult::Error;
        if (completed) {
            if (chunk.kind == transport::WorldDataKind::NpcEntityStream) {
                const auto& document = worldData_.document(chunk.kind);
                if (document.revision > npcEntityStreamLastQueuedRevision_) {
                    constexpr std::size_t kMaxQueuedDocuments = 1024;
                    constexpr std::size_t kMaxQueuedBytes = 2 * 1024 * 1024;
                    if (npcEntityStreamQueue_.size() >= kMaxQueuedDocuments ||
                        npcEntityStreamQueueBytes_ + document.text.size() > kMaxQueuedBytes) {
                        reason = "NPC entity stream receive queue is full";
                        return PollResult::Error;
                    }
                    npcEntityStreamQueueBytes_ += document.text.size();
                    npcEntityStreamQueue_.push_back(document);
                    npcEntityStreamLastQueuedRevision_ = document.revision;
                }
            }
            transport::Frame ack{transport::PacketType::WorldDataAck,
                                 chunk.revision,
                                 {static_cast<std::uint8_t>(chunk.kind)}};
            appendU64(ack.payload, chunk.revision);
            if (!seal(ack, sessionKey_, reason) ||
                !socket_.sendTo(hostEndpoint_, ack, reason)) return PollResult::Error;
        }
    } else if (frame.type == transport::PacketType::Snapshot) {
        transport::WorldMapSnapshot candidate;
        if (!transport::decodeWorldMapSnapshot(frame.payload, candidate, reason))
            return PollResult::Error;
        if (candidate.seed != seed_) {
            reason = "snapshot seed mismatch";
            return PollResult::Error;
        }
        if (frame.sequence > snapshotSequence_) {
            snapshotSequence_ = frame.sequence;
            snapshot_ = candidate;
        }
    } else if (frame.type == transport::PacketType::Ack ||
               frame.type == transport::PacketType::Reject) {
        if (frame.payload.size() < 8) {
            reason = "reply is missing request sequence";
            return PollResult::Error;
        }
        if (frame.sequence > lastServerReplySequence_) {
            const auto requestSequence =
                readU64(std::span<const std::uint8_t>(frame.payload).first(8));
            lastServerReplySequence_ = frame.sequence;
            if (frame.type == transport::PacketType::Ack) {
                lastAckRequest_ = requestSequence;
            } else {
                lastRejectRequest_ = requestSequence;
                lastRejectReason_.assign(frame.payload.begin() + 8, frame.payload.end());
            }
        }
    } else {
        reason = "unexpected authenticated packet type";
        return PollResult::Error;
    }
    reason.clear();
    return PollResult::Handled;
}

bool GuestSession::sendEvent(std::uint64_t requestSequence,
                             const protocol::Event& event,
                             std::string& reason) {
    if (!joined_ || requestSequence == 0 || pulse_.state() == PeerLink::Lost) {
        reason = "guest is not joined or request sequence is invalid";
        return false;
    }
    transport::Frame frame{transport::PacketType::Event, requestSequence,
                           transport::encodeEvent(event)};
    return seal(frame, sessionKey_, reason) && socket_.sendTo(hostEndpoint_, frame, reason);
}

bool GuestSession::popNpcEntityStream(std::string& text) {
    if (npcEntityStreamQueue_.empty()) return false;
    text = std::move(npcEntityStreamQueue_.front().text);
    npcEntityStreamQueueBytes_ -= text.size();
    npcEntityStreamQueue_.pop_front();
    return true;
}

bool HostSession::takeGuestRetreat(std::string& text) {
    if (!host_ || !retreatInboxEnabled_ || !guestTacticalPending_ ||
        !isRetreatTacticalText(guestTacticalDocument_.text)) return false;
    guestTacticalPending_ = false;
    const auto view = snapshot();
    if (view.hasScopedEncounter()) {
        if (!view.sharedScopedEncounter()) return false;
        const auto prefix = std::string("TA1;seed=") + std::to_string(view.seed) +
                            ";battle=" + std::to_string(view.bEncounter.id) + ";epoch=";
        if (!guestTacticalDocument_.text.starts_with(prefix)) return false;
    }
    text = guestTacticalDocument_.text;
    return true;
}

bool HostSession::takeGuestWorldEncounter(WorldEncounterRequest& request) {
    if (!worldEncounterInboxEnabled_ || !host_ || !guestTacticalPending_ ||
        !isWorldEncounterText(guestTacticalDocument_.text)) return false;
    guestTacticalPending_ = false;
    if (!decodeWorldEncounterRequest(guestTacticalDocument_.text, host_->state().world().seed, request))
        return false;
    pendingWorldEncounter_ = request;
    worldEncounterReceivedAt_ = std::chrono::steady_clock::now();
    return true;
}

bool HostSession::dismissGuestWorldEncounter(const WorldEncounterRequest& request) noexcept {
    if (pendingWorldEncounter_ != request) return false;
    pendingWorldEncounter_.reset();
    return true;
}

std::optional<std::uint64_t> HostSession::admitVerifiedGuestWorldEncounter(
    const WorldEncounterRequest& request, bool consentingAllyNearby) {
    // A duplicate or non-matching approval must not affect a newer intent.
    if (!dismissGuestWorldEncounter(request)) return std::nullopt;
    if (!host_ || request.joinEncounter != 0 || request.observedSnapshot > snapshotSequence_ ||
        snapshotSequence_ - request.observedSnapshot > 64 ||
        std::chrono::steady_clock::now() - worldEncounterReceivedAt_ > std::chrono::seconds(15))
        return std::nullopt;
    const auto previous = host_->battles().lastAdmissionId();
    if (previous == std::numeric_limits<std::uint64_t>::max()) return std::nullopt;
    const auto id = previous + 1;
    if (!admitVerifiedEncounter(id, request.opponent, protocol::PartyId::B, consentingAllyNearby))
        return std::nullopt;
    return id;
}

std::optional<std::uint64_t> HostSession::admitVerifiedGuestDefense(
    std::uint32_t opponent, std::uint64_t observedSnapshot, std::int32_t bx, std::int32_t by) {
    if (!host_ || !clientJoined_ || peerLink() != PeerLink::Live || opponent == 0 ||
        opponent > static_cast<std::uint32_t>(std::numeric_limits<std::int32_t>::max()) ||
        observedSnapshot == 0 || observedSnapshot > snapshotSequence_ ||
        snapshotSequence_ - observedSnapshot > 64 || pendingWorldEncounter_ ||
        unstartedHostWorldEncounter_ || startedHostWorldEncounter_) return std::nullopt;
    const auto world = snapshot();
    if (world.paused || world.battleActive || world.hasScopedEncounter() ||
        world.bx != bx || world.by != by) return std::nullopt;
    const auto previous = host_->battles().lastAdmissionId();
    if (previous == std::numeric_limits<std::uint64_t>::max()) return std::nullopt;
    const auto id = previous + 1;
    return admitVerifiedEncounter(id, opponent, protocol::PartyId::B, false)
        ? std::optional<std::uint64_t>{id} : std::nullopt;
}

std::optional<std::uint64_t> HostSession::admitVerifiedHostWorldEncounter(std::uint32_t opponent) {
    if (!host_ || opponent == 0 || opponent > static_cast<std::uint32_t>(std::numeric_limits<std::int32_t>::max()) ||
        !clientJoined_ || peerLink() == PeerLink::Lost) return std::nullopt;
    const auto previous = host_->battles().lastAdmissionId();
    if (previous == std::numeric_limits<std::uint64_t>::max()) return std::nullopt;
    const auto id = previous + 1;
    if (!admitVerifiedEncounter(id, opponent, protocol::PartyId::A, false)) return std::nullopt;
    unstartedHostWorldEncounter_ = HostWorldLaunchLease{id, opponent};
    return id;
}

bool HostSession::claimUnstartedHostWorldEncounter(std::uint64_t id, std::uint32_t opponent) {
    if (!host_ || startedHostWorldEncounter_ || !unstartedHostWorldEncounter_ || id == 0 || opponent == 0 ||
        unstartedHostWorldEncounter_->id != id || unstartedHostWorldEncounter_->opponent != opponent)
        return false;
    const auto a = host_->battles().assignment(protocol::PartyId::A);
    const auto b = host_->battles().assignment(protocol::PartyId::B);
    if (!a || a->id != id || a->opponentId != opponent ||
        a->tacticalAuthority != protocol::PartyId::A || (b && b->id == id))
        return false;
    startedHostWorldEncounter_ = *unstartedHostWorldEncounter_;
    unstartedHostWorldEncounter_.reset();
    return true;
}

bool HostSession::abortUnstartedHostWorldEncounter(std::uint64_t id, std::uint32_t opponent) {
    if (!claimUnstartedHostWorldEncounter(id, opponent)) return false;
    return settleVerifiedEncounter(id, protocol::PartyId::A);
}

bool HostSession::completeClaimedHostWorldEncounter(std::uint64_t id, std::uint32_t opponent) {
    if (!host_ || !startedHostWorldEncounter_ || peerLink() != PeerLink::Live ||
        startedHostWorldEncounter_->id != id || startedHostWorldEncounter_->opponent != opponent)
        return false;
    const auto a = host_->battles().assignment(protocol::PartyId::A);
    const auto b = host_->battles().assignment(protocol::PartyId::B);
    if (!a || a->id != id || a->opponentId != opponent ||
        a->tacticalAuthority != protocol::PartyId::A || (b && b->id == id))
        return false;
    return settleVerifiedEncounter(id, protocol::PartyId::A);
}

std::string HostSession::hostSoloWitness(std::string_view witness) const {
    if (!host_ || !startedHostWorldEncounter_ || peerLink() != PeerLink::Live) return {};
    const auto& claim = *startedHostWorldEncounter_;
    const auto a = host_->battles().assignment(protocol::PartyId::A);
    const auto b = host_->battles().assignment(protocol::PartyId::B);
    if (!a || a->id != claim.id || a->opponentId != claim.opponent ||
        a->tacticalAuthority != protocol::PartyId::A || (b && b->id == claim.id)) return {};
    return hashSoloWitness(witness, snapshot().seed, claim.id, claim.opponent);
}

bool HostSession::admitVerifiedGuestReinforcement(
    const WorldEncounterRequest& request, CombatEdge verifiedEdge) {
    if (!dismissGuestWorldEncounter(request) || !host_ || request.joinEncounter == 0 ||
        request.observedSnapshot > snapshotSequence_ || snapshotSequence_ - request.observedSnapshot > 64 ||
        std::chrono::steady_clock::now() - worldEncounterReceivedAt_ > std::chrono::seconds(15))
        return false;
    const auto ally = host_->battles().assignment(protocol::PartyId::A);
    if (!ally || ally->id != request.joinEncounter || ally->opponentId != request.opponent ||
        host_->battles().assignment(protocol::PartyId::B)) return false;
    return reinforceAtVerifiedBoundary(request.joinEncounter, protocol::PartyId::B, verifiedEdge);
}

bool HostSession::takeGuestScopedVictory(ScopedVictory& victory) {
    if (!scopedVictoryInboxEnabled_ || !host_ || !guestTacticalPending_ ||
        !isScopedVictoryText(guestTacticalDocument_.text)) return false;
    guestTacticalPending_ = false;
    if (!decodeScopedVictory(guestTacticalDocument_.text, host_->state().world().seed, victory))
        return false;
    const auto assignment = host_->battles().assignment(protocol::PartyId::B);
    if (!assignment || assignment->id != victory.encounter || assignment->opponentId != victory.opponent ||
        assignment->tacticalAuthority != protocol::PartyId::B) return false;
    pendingScopedVictory_ = victory;
    return true;
}

bool HostSession::settleVerifiedGuestVictory(const ScopedVictory& victory) {
    if (!host_ || pendingScopedVictory_ != victory) return false;
    pendingScopedVictory_.reset();
    const auto assignment = host_->battles().assignment(protocol::PartyId::B);
    if (!assignment || assignment->opponentId != victory.opponent) return false;
    return settleVerifiedEncounter(victory.encounter, protocol::PartyId::B);
}

bool HostSession::takeGuestTactical(std::string& text) {
    if (!guestTacticalPending_ || isRetreatTacticalText(guestTacticalDocument_.text) ||
        isWorldEncounterText(guestTacticalDocument_.text) ||
        isScopedVictoryText(guestTacticalDocument_.text)) return false;
    text = guestTacticalDocument_.text;
    guestTacticalPending_ = false;
    return true;
}

bool GuestSession::publishGuestWorldEncounter(const WorldEncounterRequest& request, std::string& reason) {
    if (!joined_ || request.observedSnapshot == 0 || request.observedSnapshot != snapshotSequence_ ||
        snapshot_.battleActive || snapshot_.bEncounter.id != 0) {
        reason = "guest is not on the current encounter-free world map";
        return false;
    }
    return publishGuestTactical(encodeWorldEncounterRequest(seed_, request), reason);
}

bool GuestSession::publishGuestScopedVictory(const ScopedVictory& victory, std::string& reason) {
    const auto& local = snapshot_.bEncounter;
    if (!joined_ || snapshot_.battleActive || local.id == 0 || local.id != victory.encounter ||
        local.opponentId != victory.opponent || local.authority != protocol::PartyId::B) {
        reason = "guest is not the tactical authority of this encounter";
        return false;
    }
    return publishGuestTactical(encodeScopedVictory(seed_, victory), reason);
}

bool HostSession::armScopedBandage(std::uint64_t battle) {
    if (!host_ || battle == 0 || pulse_.state() != PeerLink::Live) return false;
    const auto view = snapshot();
    if (!view.sharedScopedEncounter() || view.bEncounter.id != battle) return false;
    bandageEncounter_ = battle;
    return true;
}

bool HostSession::armScopedThrowNet(std::uint64_t battle) {
    if (!host_ || battle == 0 || pulse_.state() != PeerLink::Live) return false;
    const auto view = snapshot();
    if (!view.sharedScopedEncounter() || view.bEncounter.id != battle) return false;
    throwNetEncounter_ = battle;
    return true;
}

bool HostSession::armScopedExtendedStances(std::uint64_t battle) {
    if (!host_ || battle == 0 || pulse_.state() != PeerLink::Live) return false;
    const auto view = snapshot();
    if (!view.sharedScopedEncounter() || view.bEncounter.id != battle) return false;
    extendedStanceEncounter_ = battle;
    return true;
}

bool GuestSession::publishGuestTactical(std::string text, std::string& reason) {
    reason.clear();
    if (!joined_ || pulse_.state() == PeerLink::Lost || !validGuestTacticalText(text, seed_) ||
        (isRetreatTacticalText(text) && !snapshot_.battleActive && !snapshot_.sharedScopedEncounter()) ||
        ((isBandageTacticalText(text) || isExtendedStanceText(text) || isThrowNetTacticalText(text)) &&
         !matchesSharedTacticalEncounter(text, snapshot_))) {
        reason = "guest not joined or invalid TA1 tactical command";
        return false;
    }
    if (guestTacticalOutgoing_.revision != 0 && guestTacticalOutgoing_.text == text)
        return true;
    if (guestTacticalOutgoing_.revision != guestTacticalAckedRevision_ ||
        guestTacticalOutgoing_.revision == std::numeric_limits<std::uint64_t>::max()) {
        reason = "another guest tactical request is pending delivery";
        return false;
    }
    ++guestTacticalOutgoing_.revision;
    guestTacticalOutgoing_.text = std::move(text);
    lastGuestTacticalSent_ = {};
    return true;
}

bool GuestSession::sendGuestTactical(std::string& reason) {
    const auto revision = guestTacticalOutgoing_.revision;
    if (revision == guestTacticalAckedRevision_) return true;
    const auto now = std::chrono::steady_clock::now();
    if (lastGuestTacticalSent_ != std::chrono::steady_clock::time_point{} &&
        now - lastGuestTacticalSent_ < std::chrono::milliseconds(400)) return true;
    const auto& text = guestTacticalOutgoing_.text;
    transport::Frame frame{transport::PacketType::GuestTacticalCommand, revision,
                           std::vector<std::uint8_t>(text.begin(), text.end())};
    if (!seal(frame, sessionKey_, reason) || !socket_.sendTo(hostEndpoint_, frame, reason))
        return false;
    lastGuestTacticalSent_ = now;
    return true;
}

bool GuestSession::publishGuestRoster(std::string text, std::string& reason) {
    reason.clear();
    if (!joined_ || !validGuestRosterText(text, seed_)) {
        reason = "guest is not joined or RM1 party_B role, seed, header or size is invalid";
        return false;
    }
    auto& outgoing = guestRosterOutgoing_;
    if (outgoing.document.revision != 0 && outgoing.document.text == text)
        return true;
    if (outgoing.document.revision == std::numeric_limits<std::uint64_t>::max()) {
        reason = "guest roster revision exhausted";
        return false;
    }
    ++outgoing.document.revision;
    outgoing.document.text = std::move(text);
    outgoing.ackedRevision = 0;
    outgoing.nextChunk = 0;
    outgoing.lastCompleteSend = {};
    return true;
}

bool GuestSession::sendNextGuestRosterChunk(std::string& reason) {
    auto& outgoing = guestRosterOutgoing_;
    const auto revision = outgoing.document.revision;
    if (revision == 0 || outgoing.ackedRevision == revision) return true;
    const auto now = std::chrono::steady_clock::now();
    if (outgoing.nextChunk == 0 && outgoing.lastCompleteSend !=
            std::chrono::steady_clock::time_point{} &&
        now - outgoing.lastCompleteSend < std::chrono::seconds(1)) return true;
    transport::WorldDataChunk chunk;
    if (!transport::makeWorldDataChunk(transport::WorldDataKind::Roster,
                                       revision, outgoing.document.text,
                                       outgoing.nextChunk, chunk, reason)) return false;
    transport::Frame frame{transport::PacketType::GuestRosterData, revision,
                           transport::encodeWorldDataChunk(chunk)};
    if (!seal(frame, sessionKey_, reason) ||
        !socket_.sendTo(hostEndpoint_, frame, reason)) return false;
    ++outgoing.nextChunk;
    if (outgoing.nextChunk == chunk.count) {
        outgoing.nextChunk = 0;
        outgoing.lastCompleteSend = now;
    }
    return true;
}

} // namespace bbcoop::session
