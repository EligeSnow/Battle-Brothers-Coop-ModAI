#pragma once

#include "checkpoint.hpp"

#include <array>
#include <cstdint>
#include <filesystem>
#include <string>

namespace bbcoop::persistence {

struct HostReady {
    Identity identity{};
    std::array<std::uint64_t, kCheckpointWorldDataKinds> guestAckedWorldDataRevisions{};
    std::uint64_t hostAckedGuestRosterRevision{};
    std::uint64_t lastSettledGuestTacticalRequest{};
    bool guestJoined{};
    bool paused{};
    bool battleActive{};
    bool uiBusy{};
    bool pendingRequest{};
};

struct GuestReady {
    std::uint64_t seed{};
    std::uint64_t sequence{};
    std::uint64_t worldTick{};
    Sha256 executableHash{};
    std::array<std::uint64_t, kCheckpointWorldDataKinds> receivedWorldDataRevisions{};
    std::uint64_t publishedRosterRevision{};
    std::uint64_t lastSettledTacticalRequest{};
    bool paused{};
    bool battleActive{};
    bool uiBusy{};
    bool pendingRequest{};
};

enum class SavePhase {
    Idle, WaitingForGuest, ReadyToSave, WaitingForDurableAck, Complete
};

// Host-owned coordination. All inputs are observations from authenticated
// native/session and exact-build script callbacks; this class does no IO on
// game profiles and cannot itself pause the engine or block session events.
class SaveBarrier {
public:
    bool begin(const HostReady& host, std::string& reason);
    bool acknowledgeGuest(const GuestReady& guest, std::string& reason);
    bool publish(const std::filesystem::path& hostCheckpointRoot,
                 const std::filesystem::path& hostSave,
                 const std::filesystem::path& receivedGuestSave,
                 std::string& reason);
    bool acknowledgeDurable(std::uint64_t sequence, const Sha256& hostHash,
                            const Sha256& guestHash, std::string& reason);
    bool abandonUncommitted(std::string& reason);
    bool mayApplyWorldMutation() const noexcept {
        return phase_ == SavePhase::Idle || phase_ == SavePhase::Complete;
    }
    SavePhase phase() const noexcept { return phase_; }
    const Checkpoint& checkpoint() const noexcept { return committed_; }

private:
    SavePhase phase_{SavePhase::Idle};
    Identity identity_{};
    Checkpoint committed_{};
    // Retained across cancellation so delayed consent cannot match a new attempt.
    Identity lastStarted_{};
};

// Crash recovery is a full PAIR restart from one host-owned checkpoint. A
// live guest cannot rebind the present HostSession endpoint/nonce, and neither
// in-memory replay cache nor unsaved post-checkpoint events are recovered.
bool findLatestCommitted(const std::filesystem::path& hostCheckpointRoot,
                         std::uint64_t expectedSeed, const Sha256& expectedBuild,
                         Checkpoint& result, std::string& reason);
bool verifyStagedPairForRestart(const Checkpoint& checkpoint,
                                const std::filesystem::path& hostProfileSave,
                                const std::filesystem::path& guestProfileSave,
                                std::string& reason);

} // namespace bbcoop::persistence
