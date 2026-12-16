#pragma once

#include <array>
#include <cstdint>
#include <cstddef>
#include <filesystem>
#include <string>

namespace bbcoop::persistence {
using Sha256 = std::array<std::uint8_t, 32>;
inline constexpr std::size_t kCheckpointWorldDataKinds = 5;

// Both vanilla saves must be produced at the same paused, acknowledged host
// sequence. The persistence layer cannot establish that fact by reading them.
struct Identity {
    std::uint64_t seed{};
    std::uint64_t sequence{};
    std::uint64_t worldTick{};
    Sha256 executableHash{};
    // Recorded for recovery diagnostics and a two-client save barrier. These
    // counters must be witnessed by both clients before commit.
    std::array<std::uint64_t, kCheckpointWorldDataKinds> hostWorldDataRevisions{};
    std::uint64_t guestRosterRevision{};
    std::uint64_t lastHostRequest{};
    std::uint64_t lastGuestRequest{};
    std::uint64_t lastGuestTacticalRequest{};
    bool operator==(const Identity&) const = default;
};

struct Checkpoint {
    Identity identity{};
    std::filesystem::path directory;
    std::filesystem::path hostSave;
    std::filesystem::path guestSave;
    Sha256 hostHash{};
    Sha256 guestHash{};
    std::uint64_t hostSize{};
    std::uint64_t guestSize{};
};

// Publishes a new generation directory only after both save copies and the
// manifest are complete. Existing generations are never overwritten.
bool commit(const std::filesystem::path& root,
            const std::filesystem::path& hostSave,
            const std::filesystem::path& guestSave,
            const Identity& identity, Checkpoint& result, std::string& reason);

// Rejects partial, tampered, different-seed and different-build checkpoints.
// Verification does not load either save into the game.
bool verify(const std::filesystem::path& root, std::uint64_t sequence,
            std::uint64_t expectedSeed, const Sha256& expectedExecutableHash,
            Checkpoint& result, std::string& reason);
} // namespace bbcoop::persistence
