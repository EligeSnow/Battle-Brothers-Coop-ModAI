#include "checkpoint.hpp"

#define WIN32_LEAN_AND_MEAN
#include <windows.h>

#include <cassert>
#include <filesystem>
#include <fstream>
#include <iostream>

using namespace bbcoop::persistence;

int main() {
    const auto base = std::filesystem::temp_directory_path();
    std::filesystem::path root;
    bool created = false;
    for (unsigned attempt = 0; attempt < 100 && !created; ++attempt) {
        root = base / ("bbcoop-checkpoint-test-" +
                       std::to_string(GetCurrentProcessId()) + "-" +
                       std::to_string(GetTickCount64()) + "-" +
                       std::to_string(attempt));
        created = std::filesystem::create_directory(root);
    }
    assert(created);
    const auto host = root / "host-input.sav";
    const auto guest = root / "guest-input.sav";
    { std::ofstream out(host, std::ios::binary); out << "HOST-COMPANY-A"; }
    { std::ofstream out(guest, std::ios::binary); out << "GUEST-COMPANY-B"; }

    Identity id{};
    id.seed = 20261206;
    id.sequence = 42;
    id.worldTick = 10;
    id.executableHash.fill(0x5a);
    id.hostWorldDataRevisions = {3, 5, 7, 9, 13};
    id.guestRosterRevision = 4;
    id.lastHostRequest = 11;
    id.lastGuestRequest = 12;
    id.lastGuestTacticalRequest = 17;
    Checkpoint first{};
    std::string reason;
    assert(commit(root, host, guest, id, first, reason));
    assert(std::filesystem::exists(first.directory / "manifest.bin"));
    Checkpoint loaded{};
    assert(verify(root, 42, id.seed, id.executableHash, loaded, reason));
    assert(loaded.identity == id);
    assert(loaded.hostHash != loaded.guestHash);
    assert(!commit(root, host, guest, id, loaded, reason));
    assert(!verify(root, 42, id.seed + 1, id.executableHash, loaded, reason));
    Sha256 wrongBuild = id.executableHash;
    wrongBuild[0] ^= 1;
    assert(!verify(root, 42, id.seed, wrongBuild, loaded, reason));

    // Do not mistake a pre-NPC-stream v2 generation for a current checkpoint.
    const auto manifest = first.directory / "manifest.bin";
    { std::fstream f(manifest, std::ios::binary | std::ios::in | std::ios::out);
      f.seekp(8); f.put(2); }
    assert(!verify(root, 42, id.seed, id.executableHash, loaded, reason));
    { std::fstream f(manifest, std::ios::binary | std::ios::in | std::ios::out);
      f.seekp(8); f.put(3); }
    assert(verify(root, 42, id.seed, id.executableHash, loaded, reason));
    { std::ofstream out(first.guestSave, std::ios::binary | std::ios::app); out << "TAMPER"; }
    assert(!verify(root, 42, id.seed, id.executableHash, loaded, reason));

    id.sequence = 43;
    assert(!commit(root, host, root / "missing.sav", id, loaded, reason));
    assert(!std::filesystem::exists(root / "checkpoint-43"));

    std::error_code ec;
    std::filesystem::remove_all(root, ec);
    assert(!ec);
    std::cout << "two-save checkpoint commit, integrity, exact-build and incomplete-save checks passed\n";
}
