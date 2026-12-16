#include "recovery_protocol.hpp"

#define WIN32_LEAN_AND_MEAN
#include <windows.h>

#include <cassert>
#include <filesystem>
#include <fstream>
#include <iostream>

using namespace bbcoop::persistence;

int main() {
    std::filesystem::path root;
    bool created = false;
    for (unsigned attempt = 0; attempt < 100 && !created; ++attempt) {
        root = std::filesystem::temp_directory_path() /
            ("bbcoop-recovery-test-" + std::to_string(GetCurrentProcessId()) + "-" +
             std::to_string(GetTickCount64()) + "-" + std::to_string(attempt));
        created = std::filesystem::create_directory(root);
    }
    assert(created);
    const auto hostFile = root / "host-input.sav";
    const auto guestFile = root / "guest-input.sav";
    { std::ofstream out(hostFile, std::ios::binary); out << "HOST-A-CAMPAIGN"; }
    { std::ofstream out(guestFile, std::ios::binary); out << "GUEST-B-CAMPAIGN"; }

    HostReady host{};
    host.identity.seed = 20261215;
    host.identity.sequence = 42;
    host.identity.worldTick = 8;
    host.identity.executableHash.fill(0x5a);
    host.identity.hostWorldDataRevisions = {3, 5, 7, 9, 13};
    host.identity.guestRosterRevision = 4;
    host.identity.lastHostRequest = 11;
    host.identity.lastGuestRequest = 12;
    host.identity.lastGuestTacticalRequest = 17;
    host.guestAckedWorldDataRevisions = host.identity.hostWorldDataRevisions;
    host.hostAckedGuestRosterRevision = 4;
    host.lastSettledGuestTacticalRequest = 17;
    host.paused = true;
    host.guestJoined = true;
    SaveBarrier barrier;
    std::string reason;

    host.battleActive = true;
    assert(!barrier.begin(host, reason));
    host.battleActive = false;
    host.guestAckedWorldDataRevisions[2] = 6;
    assert(!barrier.begin(host, reason));
    host.guestAckedWorldDataRevisions[2] = 7;
    host.guestAckedWorldDataRevisions[4] = 12;
    assert(!barrier.begin(host, reason));
    host.guestAckedWorldDataRevisions[4] = 13;
    host.lastSettledGuestTacticalRequest = 16;
    assert(!barrier.begin(host, reason));
    host.lastSettledGuestTacticalRequest = 17;
    assert(barrier.begin(host, reason));
    assert(barrier.phase() == SavePhase::WaitingForGuest);
    assert(!barrier.mayApplyWorldMutation());

    GuestReady guest{};
    guest.seed = host.identity.seed;
    guest.sequence = host.identity.sequence;
    guest.worldTick = host.identity.worldTick;
    guest.executableHash = host.identity.executableHash;
    guest.receivedWorldDataRevisions = host.identity.hostWorldDataRevisions;
    guest.publishedRosterRevision = 4;
    guest.paused = true;
    guest.sequence = 41;
    assert(!barrier.acknowledgeGuest(guest, reason));
    guest.sequence = 42;
    guest.lastSettledTacticalRequest = 16;
    assert(!barrier.acknowledgeGuest(guest, reason));
    guest.lastSettledTacticalRequest = 17;
    guest.receivedWorldDataRevisions[4] = 12;
    assert(!barrier.acknowledgeGuest(guest, reason));
    guest.receivedWorldDataRevisions[4] = 13;
    assert(barrier.acknowledgeGuest(guest, reason));
    assert(barrier.phase() == SavePhase::ReadyToSave);
    assert(!barrier.publish(root, hostFile, root / "missing.sav", reason));
    assert(!std::filesystem::exists(root / "checkpoint-42"));
    assert(barrier.phase() == SavePhase::ReadyToSave);
    assert(barrier.publish(root, hostFile, guestFile, reason));
    assert(barrier.phase() == SavePhase::WaitingForDurableAck);
    assert(!barrier.mayApplyWorldMutation());
    assert(!barrier.abandonUncommitted(reason));
    const auto committed = barrier.checkpoint();
    Sha256 badHash = committed.guestHash;
    badHash[0] ^= 1;
    assert(!barrier.acknowledgeDurable(42, committed.hostHash, badHash, reason));
    assert(barrier.acknowledgeDurable(42, committed.hostHash, committed.guestHash, reason));
    assert(barrier.acknowledgeDurable(42, committed.hostHash, committed.guestHash, reason));
    assert(barrier.mayApplyWorldMutation());
    // Failed begin does not displace the last durable checkpoint.
    assert(!barrier.begin(host, reason));
    assert(barrier.checkpoint().identity == committed.identity);
    assert(barrier.acknowledgeDurable(42, committed.hostHash, committed.guestHash, reason));

    Checkpoint latest{};
    assert(findLatestCommitted(root, host.identity.seed, host.identity.executableHash,
                               latest, reason));
    assert(latest.identity == host.identity);
    assert(verifyStagedPairForRestart(latest, hostFile, guestFile, reason));
    assert(!verifyStagedPairForRestart(latest, guestFile, hostFile, reason));
    std::filesystem::create_directory(root / "checkpoint-999.pending");
    assert(findLatestCommitted(root, host.identity.seed, host.identity.executableHash,
                               latest, reason));
    assert(latest.identity.sequence == 42);
    { std::ofstream out(guestFile, std::ios::binary | std::ios::app); out << "STALE"; }
    assert(!verifyStagedPairForRestart(latest, hostFile, guestFile, reason));

    Identity newer = host.identity;
    newer.sequence = 43;
    Checkpoint corruptNewest{};
    assert(commit(root, hostFile, guestFile, newer, corruptNewest, reason));
    { std::ofstream out(corruptNewest.hostSave, std::ios::binary | std::ios::app); out << "X"; }
    assert(!findLatestCommitted(root, host.identity.seed,
                                host.identity.executableHash, latest, reason));
    assert(!reason.empty());

    SaveBarrier abandoned;
    assert(abandoned.begin(host, reason));
    assert(abandoned.abandonUncommitted(reason));
    assert(abandoned.mayApplyWorldMutation());
    assert(!abandoned.begin(host, reason));
    auto next = host;
    ++next.identity.sequence;
    --next.identity.worldTick;
    assert(!abandoned.begin(next, reason));
    ++next.identity.worldTick;
    ++next.identity.seed;
    assert(!abandoned.begin(next, reason));
    --next.identity.seed;
    next.identity.executableHash[0] ^= 1;
    assert(!abandoned.begin(next, reason));
    next.identity.executableHash = host.identity.executableHash;
    assert(abandoned.begin(next, reason)); // A new save may share the same world tick.
    assert(!abandoned.acknowledgeGuest(guest, reason)); // Delayed consent for the cancelled attempt.
    guest.sequence = next.identity.sequence;
    assert(abandoned.acknowledgeGuest(guest, reason));
    assert(!abandoned.acknowledgeDurable(42, committed.hostHash, committed.guestHash, reason));
    std::error_code ec;
    std::filesystem::remove_all(root, ec);
    assert(!ec);
    std::cout << "save barrier, durable ack, exact pair restart and corrupt-newest fail-closed checks passed\n";
}
