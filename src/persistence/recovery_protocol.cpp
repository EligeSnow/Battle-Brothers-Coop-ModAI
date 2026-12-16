#include "recovery_protocol.hpp"

#include <algorithm>
#include <array>
#include <charconv>
#include <fstream>
#include <limits>
#include <string_view>

namespace bbcoop::persistence {
namespace {

bool zeroHash(const Sha256& hash) {
    return std::all_of(hash.begin(), hash.end(), [](std::uint8_t b) { return b == 0; });
}

bool sameBytes(const std::filesystem::path& staged,
               const std::filesystem::path& verified, std::string& reason) {
    std::ifstream left(staged, std::ios::binary);
    std::ifstream right(verified, std::ios::binary);
    if (!left || !right) { reason = "staged profile save or checkpoint copy missing"; return false; }
    std::array<char, 65536> a{}, b{};
    for (;;) {
        left.read(a.data(), a.size());
        right.read(b.data(), b.size());
        const auto countA = left.gcount(), countB = right.gcount();
        if (countA != countB ||
            !std::equal(a.begin(), a.begin() + static_cast<std::size_t>(countA), b.begin())) {
            reason = "staged profile save differs from verified checkpoint";
            return false;
        }
        if (countA == 0) {
            if (left.bad() || right.bad() || !left.eof() || !right.eof()) {
                reason = "staged profile save read failed";
                return false;
            }
            return true;
        }
    }
}

} // namespace

bool SaveBarrier::begin(const HostReady& host, std::string& reason) {
    reason.clear();
    if (phase_ != SavePhase::Idle && phase_ != SavePhase::Complete) {
        reason = "a save barrier is already active"; return false;
    }
    if (host.identity.seed == 0 || host.identity.sequence == 0 ||
        zeroHash(host.identity.executableHash) ||
        host.identity.guestRosterRevision == 0) {
        reason = "save frontier lacks seed, sequence, exact-build hash or guest roster";
        return false;
    }
    if (lastStarted_.sequence != 0 &&
        (host.identity.seed != lastStarted_.seed ||
         host.identity.executableHash != lastStarted_.executableHash ||
         host.identity.sequence <= lastStarted_.sequence ||
         host.identity.worldTick < lastStarted_.worldTick)) {
        reason = "save frontier must advance in the same live campaign"; return false;
    }
    if (!host.guestJoined || !host.paused || host.battleActive || host.uiBusy ||
        host.pendingRequest) {
        reason = "host and guest must be joined, paused and quiescent outside battle";
        return false;
    }
    if (host.guestAckedWorldDataRevisions != host.identity.hostWorldDataRevisions ||
        host.hostAckedGuestRosterRevision != host.identity.guestRosterRevision ||
        host.lastSettledGuestTacticalRequest != host.identity.lastGuestTacticalRequest) {
        reason = "world data, guest roster or tactical command is not settled";
        return false;
    }
    identity_ = host.identity;
    lastStarted_ = host.identity;
    committed_ = {};
    phase_ = SavePhase::WaitingForGuest;
    return true;
}

bool SaveBarrier::acknowledgeGuest(const GuestReady& guest, std::string& reason) {
    reason.clear();
    if (phase_ != SavePhase::WaitingForGuest) {
        reason = "guest ready arrived outside a save barrier"; return false;
    }
    if (!guest.paused || guest.battleActive || guest.uiBusy || guest.pendingRequest ||
        guest.seed != identity_.seed || guest.sequence != identity_.sequence ||
        guest.worldTick != identity_.worldTick ||
        guest.executableHash != identity_.executableHash ||
        guest.receivedWorldDataRevisions != identity_.hostWorldDataRevisions ||
        guest.publishedRosterRevision != identity_.guestRosterRevision ||
        guest.lastSettledTacticalRequest != identity_.lastGuestTacticalRequest) {
        reason = "guest is not quiescent at the host save frontier";
        return false;
    }
    phase_ = SavePhase::ReadyToSave;
    return true;
}

bool SaveBarrier::publish(const std::filesystem::path& hostCheckpointRoot,
                          const std::filesystem::path& hostSave,
                          const std::filesystem::path& receivedGuestSave,
                          std::string& reason) {
    reason.clear();
    if (phase_ != SavePhase::ReadyToSave) {
        reason = "both clients have not acknowledged the save barrier";
        return false;
    }
    Checkpoint candidate{};
    if (!commit(hostCheckpointRoot, hostSave, receivedGuestSave,
                identity_, candidate, reason)) return false;
    committed_ = candidate;
    phase_ = SavePhase::WaitingForDurableAck;
    return true;
}

bool SaveBarrier::acknowledgeDurable(std::uint64_t sequence,
                                     const Sha256& hostHash,
                                     const Sha256& guestHash,
                                     std::string& reason) {
    reason.clear();
    if (phase_ != SavePhase::WaitingForDurableAck && phase_ != SavePhase::Complete) {
        reason = "durable acknowledgement arrived before checkpoint commit";
        return false;
    }
    if (sequence != committed_.identity.sequence || hostHash != committed_.hostHash ||
        guestHash != committed_.guestHash) {
        reason = "durable acknowledgement does not name this checkpoint";
        return false;
    }
    phase_ = SavePhase::Complete;
    return true;
}

bool SaveBarrier::abandonUncommitted(std::string& reason) {
    reason.clear();
    if (phase_ != SavePhase::WaitingForGuest && phase_ != SavePhase::ReadyToSave) {
        reason = "cannot abandon a published checkpoint; replay acknowledgement or pair-restart";
        return false;
    }
    identity_ = {};
    phase_ = SavePhase::Idle;
    return true;
}

bool findLatestCommitted(const std::filesystem::path& hostCheckpointRoot,
                         std::uint64_t expectedSeed, const Sha256& expectedBuild,
                         Checkpoint& result, std::string& reason) {
    reason.clear();
    if (hostCheckpointRoot.empty() || expectedSeed == 0 || zeroHash(expectedBuild)) {
        reason = "recovery identity is incomplete"; return false;
    }
    std::error_code ec;
    std::filesystem::directory_iterator it(hostCheckpointRoot, ec), end;
    if (ec) { reason = "host checkpoint root is unavailable"; return false; }
    std::uint64_t latest = 0;
    for (; it != end; it.increment(ec)) {
        if (ec) { reason = "checkpoint directory scan failed"; return false; }
        const auto name = it->path().filename().string();
        constexpr std::string_view prefix = "checkpoint-";
        if (!std::string_view(name).starts_with(prefix)) continue;
        const std::string_view number(name.data() + prefix.size(), name.size() - prefix.size());
        if (number.empty() || (number.size() > 1 && number.front() == '0')) continue;
        std::uint64_t sequence = 0;
        const auto parsed = std::from_chars(number.data(), number.data() + number.size(), sequence);
        if (parsed.ec != std::errc{} || parsed.ptr != number.data() + number.size() ||
            sequence == 0) continue;
        if (it->is_symlink(ec) || ec) {
            reason = "checkpoint generation is a symlink or cannot be inspected";
            return false;
        }
        if (!it->is_directory(ec) || ec) {
            reason = "checkpoint generation is not a directory";
            return false;
        }
        if (sequence > latest) latest = sequence;
    }
    if (ec) { reason = "checkpoint directory scan failed"; return false; }
    if (latest == 0) { reason = "no committed checkpoint generation"; return false; }
    // Fail closed on a corrupt newest generation; never silently roll back.
    return verify(hostCheckpointRoot, latest, expectedSeed, expectedBuild, result, reason);
}

bool verifyStagedPairForRestart(const Checkpoint& checkpoint,
                                const std::filesystem::path& hostProfileSave,
                                const std::filesystem::path& guestProfileSave,
                                std::string& reason) {
    reason.clear();
    if (checkpoint.directory.empty() || hostProfileSave.empty() || guestProfileSave.empty()) {
        reason = "checkpoint or profile save path missing"; return false;
    }
    Checkpoint verified{};
    if (!verify(checkpoint.directory.parent_path(), checkpoint.identity.sequence,
                checkpoint.identity.seed, checkpoint.identity.executableHash,
                verified, reason)) return false;
    if (verified.identity != checkpoint.identity || verified.hostHash != checkpoint.hostHash ||
        verified.guestHash != checkpoint.guestHash) {
        reason = "checkpoint changed since recovery selection"; return false;
    }
    return sameBytes(hostProfileSave, verified.hostSave, reason) &&
           sameBytes(guestProfileSave, verified.guestSave, reason);
}

} // namespace bbcoop::persistence
