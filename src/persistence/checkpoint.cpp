#include "checkpoint.hpp"

#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <bcrypt.h>

#include <algorithm>
#include <fstream>
#include <vector>

namespace bbcoop::persistence {
namespace {
constexpr std::array<std::uint8_t, 8> kMagic{'B','B','C','O','O','P','1',0};
// v2 did not witness the per-NPC stream or the guest tactical channel.
// A v2 save is left untouched but is not accepted as a current pair frontier.
constexpr std::uint32_t kVersion = 3;
constexpr std::size_t kManifestSize = 8 + 4 + (9 + kCheckpointWorldDataKinds) * 8 + 3 * 32;

std::filesystem::path generation(const std::filesystem::path& root, std::uint64_t seq) {
    return root / ("checkpoint-" + std::to_string(seq));
}
void put32(std::vector<std::uint8_t>& v, std::uint32_t x) {
    for (unsigned i = 0; i != 4; ++i) v.push_back(static_cast<std::uint8_t>(x >> (i * 8)));
}
void put64(std::vector<std::uint8_t>& v, std::uint64_t x) {
    for (unsigned i = 0; i != 8; ++i) v.push_back(static_cast<std::uint8_t>(x >> (i * 8)));
}
std::uint32_t get32(const std::vector<std::uint8_t>& v, std::size_t& p) {
    std::uint32_t x = 0;
    for (unsigned i = 0; i != 4; ++i) x |= std::uint32_t(v[p++]) << (i * 8);
    return x;
}
std::uint64_t get64(const std::vector<std::uint8_t>& v, std::size_t& p) {
    std::uint64_t x = 0;
    for (unsigned i = 0; i != 8; ++i) x |= std::uint64_t(v[p++]) << (i * 8);
    return x;
}

bool fileHash(const std::filesystem::path& path, Sha256& digest,
              std::uint64_t& size, std::string& reason) {
    std::ifstream in(path, std::ios::binary);
    if (!in) { reason = "save cannot be opened"; return false; }
    BCRYPT_ALG_HANDLE alg = nullptr;
    BCRYPT_HASH_HANDLE hash = nullptr;
    std::vector<std::uint8_t> object;
    bool ok = false;
    do {
        if (BCryptOpenAlgorithmProvider(&alg, BCRYPT_SHA256_ALGORITHM, nullptr, 0) < 0) {
            reason = "SHA-256 provider unavailable"; break;
        }
        DWORD length = 0, actual = 0;
        if (BCryptGetProperty(alg, BCRYPT_OBJECT_LENGTH, reinterpret_cast<PUCHAR>(&length),
                             sizeof(length), &actual, 0) < 0 || actual != sizeof(length) ||
            length == 0) { reason = "SHA-256 object length unavailable"; break; }
        object.resize(length);
        if (BCryptCreateHash(alg, &hash, object.data(), length, nullptr, 0, 0) < 0) {
            reason = "SHA-256 creation failed"; break;
        }
        std::array<char, 65536> buffer{};
        size = 0;
        while (in) {
            in.read(buffer.data(), buffer.size());
            const auto count = in.gcount();
            if (count > 0) {
                size += static_cast<std::uint64_t>(count);
                if (BCryptHashData(hash, reinterpret_cast<PUCHAR>(buffer.data()),
                                   static_cast<ULONG>(count), 0) < 0) {
                    reason = "SHA-256 update failed"; break;
                }
            }
        }
        if (!reason.empty()) break;
        if (in.bad() || (in.fail() && !in.eof()) || size == 0) {
            reason = "save is unreadable or empty"; break;
        }
        if (BCryptFinishHash(hash, digest.data(), static_cast<ULONG>(digest.size()), 0) < 0) {
            reason = "SHA-256 finalization failed"; break;
        }
        ok = true;
    } while (false);
    if (hash) BCryptDestroyHash(hash);
    if (alg) BCryptCloseAlgorithmProvider(alg, 0);
    return ok;
}

std::vector<std::uint8_t> encode(const Checkpoint& c) {
    std::vector<std::uint8_t> v;
    v.reserve(kManifestSize);
    v.insert(v.end(), kMagic.begin(), kMagic.end());
    put32(v, kVersion);
    put64(v, c.identity.seed); put64(v, c.identity.sequence);
    put64(v, c.identity.worldTick); put64(v, c.hostSize); put64(v, c.guestSize);
    for (const auto revision : c.identity.hostWorldDataRevisions) put64(v, revision);
    put64(v, c.identity.guestRosterRevision);
    put64(v, c.identity.lastHostRequest);
    put64(v, c.identity.lastGuestRequest);
    put64(v, c.identity.lastGuestTacticalRequest);
    v.insert(v.end(), c.identity.executableHash.begin(), c.identity.executableHash.end());
    v.insert(v.end(), c.hostHash.begin(), c.hostHash.end());
    v.insert(v.end(), c.guestHash.begin(), c.guestHash.end());
    return v;
}
bool decode(const std::vector<std::uint8_t>& v, Checkpoint& c) {
    if (v.size() != kManifestSize || !std::equal(kMagic.begin(), kMagic.end(), v.begin()))
        return false;
    std::size_t p = 8;
    if (get32(v, p) != kVersion) return false;
    c.identity.seed = get64(v, p); c.identity.sequence = get64(v, p);
    c.identity.worldTick = get64(v, p); c.hostSize = get64(v, p);
    c.guestSize = get64(v, p);
    for (auto& revision : c.identity.hostWorldDataRevisions) revision = get64(v, p);
    c.identity.guestRosterRevision = get64(v, p);
    c.identity.lastHostRequest = get64(v, p);
    c.identity.lastGuestRequest = get64(v, p);
    c.identity.lastGuestTacticalRequest = get64(v, p);
    for (auto& x : c.identity.executableHash) x = v[p++];
    for (auto& x : c.hostHash) x = v[p++];
    for (auto& x : c.guestHash) x = v[p++];
    return c.identity.seed != 0 && c.identity.sequence != 0 &&
           c.hostSize != 0 && c.guestSize != 0;
}
bool writeManifest(const std::filesystem::path& file,
                   const std::vector<std::uint8_t>& bytes, std::string& reason) {
    HANDLE h = CreateFileW(file.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_NEW,
                           FILE_ATTRIBUTE_NORMAL, nullptr);
    if (h == INVALID_HANDLE_VALUE) { reason = "manifest creation failed"; return false; }
    DWORD written = 0;
    const bool ok = WriteFile(h, bytes.data(), static_cast<DWORD>(bytes.size()),
                              &written, nullptr) && written == bytes.size() &&
                    FlushFileBuffers(h);
    CloseHandle(h);
    if (!ok) reason = "manifest write failed";
    return ok;
}
bool flushCopy(const std::filesystem::path& file, std::string& reason) {
    HANDLE h = CreateFileW(file.c_str(), GENERIC_WRITE, FILE_SHARE_READ, nullptr,
                           OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (h == INVALID_HANDLE_VALUE) { reason = "copied save cannot be flushed"; return false; }
    const bool ok = FlushFileBuffers(h);
    CloseHandle(h);
    if (!ok) reason = "copied save flush failed";
    return ok;
}
} // namespace

bool commit(const std::filesystem::path& root, const std::filesystem::path& hostSave,
            const std::filesystem::path& guestSave, const Identity& identity,
            Checkpoint& result, std::string& reason) {
    reason.clear();
    if (root.empty() || identity.seed == 0 || identity.sequence == 0 ||
        hostSave.empty() || guestSave.empty()) {
        reason = "checkpoint identity or save path missing"; return false;
    }
    std::error_code ec;
    if (!std::filesystem::is_regular_file(hostSave, ec) ||
        !std::filesystem::is_regular_file(guestSave, ec) ||
        std::filesystem::equivalent(hostSave, guestSave, ec)) {
        reason = "two distinct completed saves required"; return false;
    }
    std::filesystem::create_directories(root, ec);
    if (ec) { reason = "checkpoint root cannot be created"; return false; }
    const auto final = generation(root, identity.sequence);
    const auto pending = root / ("checkpoint-" + std::to_string(identity.sequence) + ".pending");
    if (std::filesystem::exists(final) || !std::filesystem::create_directory(pending, ec)) {
        reason = "checkpoint generation already exists or cannot be staged"; return false;
    }
    Checkpoint c{};
    c.identity = identity;
    c.directory = pending;
    c.hostSave = pending / "host.sav";
    c.guestSave = pending / "guest.sav";
    bool committed = false;
    do {
        if (!std::filesystem::copy_file(hostSave, c.hostSave, std::filesystem::copy_options::none, ec) || ec) {
            reason = "host save copy failed"; break;
        }
        if (!std::filesystem::copy_file(guestSave, c.guestSave, std::filesystem::copy_options::none, ec) || ec) {
            reason = "guest save copy failed"; break;
        }
        if (!flushCopy(c.hostSave, reason) || !flushCopy(c.guestSave, reason)) break;
        if (!fileHash(c.hostSave, c.hostHash, c.hostSize, reason) ||
            !fileHash(c.guestSave, c.guestHash, c.guestSize, reason)) break;
        Sha256 sourceHash{};
        std::uint64_t sourceSize = 0;
        if (!fileHash(hostSave, sourceHash, sourceSize, reason) ||
            sourceHash != c.hostHash || sourceSize != c.hostSize) {
            if (reason.empty()) reason = "host save changed during copy";
            break;
        }
        if (!fileHash(guestSave, sourceHash, sourceSize, reason) ||
            sourceHash != c.guestHash || sourceSize != c.guestSize) {
            if (reason.empty()) reason = "guest save changed during copy";
            break;
        }
        if (!writeManifest(pending / "manifest.bin", encode(c), reason)) break;
        if (!MoveFileExW(pending.c_str(), final.c_str(), MOVEFILE_WRITE_THROUGH)) {
            reason = "checkpoint publication failed"; break;
        }
        c.directory = final; c.hostSave = final / "host.sav"; c.guestSave = final / "guest.sav";
        result = c;
        committed = true;
    } while (false);
    if (!committed) std::filesystem::remove_all(pending, ec);
    return committed;
}

bool verify(const std::filesystem::path& root, std::uint64_t sequence,
            std::uint64_t expectedSeed, const Sha256& expectedExecutableHash,
            Checkpoint& result, std::string& reason) {
    reason.clear();
    if (root.empty() || sequence == 0 || expectedSeed == 0) {
        reason = "expected checkpoint identity missing"; return false;
    }
    const auto directory = generation(root, sequence);
    std::ifstream in(directory / "manifest.bin", std::ios::binary | std::ios::ate);
    if (!in || in.tellg() != static_cast<std::streamoff>(kManifestSize)) {
        reason = "checkpoint manifest missing or malformed"; return false;
    }
    in.seekg(0);
    std::vector<std::uint8_t> bytes(kManifestSize);
    in.read(reinterpret_cast<char*>(bytes.data()), bytes.size());
    Checkpoint c{};
    if (!in || !decode(bytes, c) || c.identity.seed != expectedSeed ||
        c.identity.sequence != sequence || c.identity.executableHash != expectedExecutableHash) {
        reason = "checkpoint format or identity mismatch"; return false;
    }
    c.directory = directory;
    c.hostSave = directory / "host.sav";
    c.guestSave = directory / "guest.sav";
    Sha256 digest{};
    std::uint64_t size = 0;
    if (!fileHash(c.hostSave, digest, size, reason) || digest != c.hostHash || size != c.hostSize) {
        if (reason.empty()) reason = "host save hash mismatch";
        return false;
    }
    if (!fileHash(c.guestSave, digest, size, reason) || digest != c.guestHash || size != c.guestSize) {
        if (reason.empty()) reason = "guest save hash mismatch";
        return false;
    }
    result = c;
    return true;
}
} // namespace bbcoop::persistence
