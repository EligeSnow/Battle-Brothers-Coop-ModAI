#include "network_session.hpp"
#include "solo_battle_witness.hpp"

#include <cassert>
#include <chrono>
#include <iostream>
#include <limits>
#include <string>
#include <thread>

using namespace bbcoop::protocol;
using namespace bbcoop::session;
using namespace bbcoop::transport;

void checkSoloBattleWitness() {
    const std::string sample = "SOW1;seed=7;id=99;npc=301;owner=party_A;end=retreat;calendar=8,2;pos=-2,3;wallet=620,8,9,17;n=2;f=12,41,9,11;f=14,51,20,21";
    const auto expected = "29E7755BB830B53EAFEBD09E6A295DA73908A2B36F8C22221692756BB465D969";
    assert(hashSoloWitness(sample, 7, 99, 301) == expected);
    assert(hashSoloWitness(sample, 8, 99, 301).empty());
    assert(hashSoloWitness(sample, 7, 100, 301).empty());
    assert(hashSoloWitness(sample, 7, 99, 300).empty());
    const auto change = [&](std::string_view from, std::string_view to) {
        auto copy = sample;
        copy.replace(copy.find(from), from.size(), to);
        return copy;
    };
    for (const auto& invalid : {
            change("owner=party_A", "owner=party_B"), change("end=retreat", "end=loss"),
            change("calendar=8,2", "calendar=8,24"), change("pos=-2", "pos=-0"),
            change("pos=-2", "pos=-1000000"), change("wallet=620", "wallet=0620"),
            change("wallet=620", "wallet=2147483648"), change(";n=2", ";n=1"),
            change(";n=2", ";n=3"), change(";f=14", ";f=12"),
            change(";f=14,51", ";f=14,0"), change(";f=14", ";f=+14"),
            sample + "\n", sample + ";unapproved=yes", sample + std::string(1300,'1')})
        assert(hashSoloWitness(invalid, 7, 99, 301).empty());
    assert(checkSoloWitness(sample.substr(0, sample.find(";n=")) + ";n=0", 7, 99, 301));
    std::cout << "BB_HOST_SOLO_WITNESS_EXACT_DIGEST=PASS\n";
}

void checkWorldDataReassembly() {
    std::string reason;
    WorldDataReassembler assembler;
    const std::string first(2500, 'N');
    WorldDataChunk c0, c1, c2;
    assert(makeWorldDataChunk(WorldDataKind::Npc, 1, first, 0, c0, reason));
    assert(makeWorldDataChunk(WorldDataKind::Npc, 1, first, 1, c1, reason));
    assert(makeWorldDataChunk(WorldDataKind::Npc, 1, first, 2, c2, reason));
    assert(encodeFrame(Frame{PacketType::WorldData, 1,
                            encodeWorldDataChunk(c0)}).size() + 32 <= 1100);
    WorldDataChunk decoded;
    assert(decodeWorldDataChunk(encodeWorldDataChunk(c0), decoded, reason));
    bool complete = false;
    assert(assembler.accept(decoded, complete, reason) && !complete);
    assert(assembler.accept(c2, complete, reason) && !complete); // missing chunk 1
    assert(assembler.accept(c0, complete, reason) && !complete); // identical retry
    WorldDataChunk conflicting = c0;
    conflicting.data[0] = 'X';
    assert(!assembler.accept(conflicting, complete, reason));
    assert(reason == "conflicting duplicate world-data chunk");
    assert(assembler.accept(c1, complete, reason) && complete);
    assert(assembler.document(WorldDataKind::Npc).revision == 1);
    assert(assembler.document(WorldDataKind::Npc).text == first);
    assert(assembler.accept(c2, complete, reason) && complete); // lost ACK retry
    assert(!assembler.accept(conflicting, complete, reason));
    assert(reason == "conflicting completed world-data revision");

    const std::string second(1300, 'Q');
    WorldDataChunk r2a, r2b;
    assert(makeWorldDataChunk(WorldDataKind::Npc, 2, second, 0, r2a, reason));
    assert(makeWorldDataChunk(WorldDataKind::Npc, 2, second, 1, r2b, reason));
    assert(assembler.accept(r2a, complete, reason) && !complete);
    WorldDataChunk r3a;
    assert(makeWorldDataChunk(WorldDataKind::Npc, 3, second, 0, r3a, reason));
    assert(assembler.accept(r3a, complete, reason) && !complete); // supersedes rev 2
    assert(assembler.accept(r2b, complete, reason) && !complete); // stale fragment
    WorldDataChunk r3b;
    assert(makeWorldDataChunk(WorldDataKind::Npc, 3, second, 1, r3b, reason));
    assert(assembler.accept(r3b, complete, reason) && complete);
    assert(assembler.document(WorldDataKind::Npc).revision == 3);
    assert(assembler.document(WorldDataKind::Npc).text == second);

    WorldDataChunk empty;
    assert(makeWorldDataChunk(WorldDataKind::Contract, 1, "", 0, empty, reason));
    assert(assembler.accept(empty, complete, reason) && complete);
    assert(assembler.document(WorldDataKind::Contract).revision == 1);
    assert(assembler.document(WorldDataKind::Contract).text.empty());
    const std::string roster = "RM1|party_A|123|1|3\n" + std::string(2200, 'R');
    WorldDataChunk rosterA, rosterB, rosterC;
    assert(makeWorldDataChunk(WorldDataKind::Roster, 1, roster, 0, rosterA, reason));
    assert(makeWorldDataChunk(WorldDataKind::Roster, 1, roster, 1, rosterB, reason));
    assert(makeWorldDataChunk(WorldDataKind::Roster, 1, roster, 2, rosterC, reason));
    assert(assembler.accept(rosterC, complete, reason) && !complete);
    assert(assembler.accept(rosterA, complete, reason) && !complete);
    assert(assembler.accept(rosterB, complete, reason) && complete);
    assert(assembler.document(WorldDataKind::Roster).text == roster);
    assert(assembler.document(WorldDataKind::Npc).revision == 3);
    assert(assembler.document(WorldDataKind::Contract).revision == 1);
    const std::string npcSet = "NPSSET1;rev=1;seed=123;count=0;" +
                               std::string(2200, 'P'); // opaque transport bytes
    WorldDataChunk setA, setB, setC;
    assert(makeWorldDataChunk(WorldDataKind::NpcPayloadSet, 1, npcSet,
                              0, setA, reason));
    assert(makeWorldDataChunk(WorldDataKind::NpcPayloadSet, 1, npcSet,
                              1, setB, reason));
    assert(makeWorldDataChunk(WorldDataKind::NpcPayloadSet, 1, npcSet,
                              2, setC, reason));
    assert(assembler.accept(setC, complete, reason) && !complete);
    assert(assembler.accept(setA, complete, reason) && !complete);
    assert(assembler.accept(setB, complete, reason) && complete);
    assert(assembler.document(WorldDataKind::NpcPayloadSet).text == npcSet);
    assert(assembler.document(WorldDataKind::Roster).text == roster);
    assert(!makeWorldDataChunk(static_cast<WorldDataKind>(kWorldDataKindCount + 1), 1,
                               npcSet, 0, empty, reason));
    assert(!makeWorldDataChunk(WorldDataKind::Npc, 4,
                               std::string(kMaxWorldDataBytes + 1, 'Z'),
                               0, empty, reason));
    const std::string atLimit(kMaxWorldDataBytes, 'L');
    assert(makeWorldDataChunk(WorldDataKind::Npc, 4, atLimit, 15, empty, reason));
    assert(empty.count == 16 && empty.data.size() == kWorldDataChunkBytes);
    assert(decodeWorldDataChunk(encodeWorldDataChunk(empty), decoded, reason));
    auto malformed = encodeWorldDataChunk(c0);
    malformed[9] = 0xff; // totalBytes would exceed the 16 KiB bound
    malformed[10] = 0xff;
    assert(!decodeWorldDataChunk(malformed, decoded, reason));
}

void checkPrivateBindPolicy() {
    std::string reason;
    assert(isCoopBindAllowed("", false));
    assert(!isCoopBindAllowed("", true));
    assert(isCoopBindAllowed("127.0.0.2", false));
    assert(!isCoopBindAllowed("127.0.0.1", true));
    assert(isCoopBindAllowed("192.168.10.11", true));
    assert(isCoopBindAllowed("100.64.10.11", true));
    assert(!isCoopBindAllowed("100.128.10.11", true));
    assert(!isCoopBindAllowed("0.0.0.0", true));
    assert(!isCoopBindAllowed("8.8.8.8", true));
    assert(!isCoopBindAllowed(std::string("127.0.0.1\0x", 11), false));

    const std::string key(64, 'k');
    HostSession refusedHost;
    assert(!refusedHost.open(0, 100, key, true, reason));                 // rejected before socket creation
    assert(!refusedHost.open(0, 100, key, true, reason, "192.168.10.11")); // no permitted peer
    GuestSession refusedGuest;
    assert(!refusedGuest.open(0, "8.8.8.8", 42000, 100, key, reason));  // no outbound packet
    assert(!refusedGuest.open(0, "192.168.10.11", 42000, 100, key, reason)); // no private bind

    HostSession host;
    GuestSession guest;
    assert(host.open(0, 100, key, false, reason, "127.0.0.2", "127.0.0.1"));
    GuestSession otherLoopbackPeer;
    assert(otherLoopbackPeer.open(0, "127.0.0.2", host.port(), 100, key, reason, "127.0.0.3"));
    assert(host.poll(1000, reason) == PollResult::NoPacket);
    assert(!host.clientJoined() && reason.empty());
    assert(guest.open(0, "127.0.0.2", host.port(), 100, key, reason, "127.0.0.1"));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled && guest.joined());
    std::cout << "explicit interface policy checked; independent IPv4 addresses tested only on loopback\n";
}
void checkPeerHeartbeatLoss() {
    std::string reason;
    HostSession host;
    GuestSession guest;
    const std::string key(64, 'h');
    assert(host.open(0, 100, key, false, reason));
    host.enablePeerWatch(std::chrono::milliseconds(850));
    assert(guest.open(0, "127.0.0.1", host.port(), 100, key, reason));
    guest.enablePeerWatch(std::chrono::milliseconds(850));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled && guest.joined());
    for (unsigned i=0; i<35; ++i) {
        assert(guest.poll(20,reason)!=PollResult::Error);
        assert(host.poll(20,reason)!=PollResult::Error);
        assert(host.peerLink()==PeerLink::Live && guest.peerLink()==PeerLink::Live);
    }
    // Stop reading or sending on the legitimate guest socket. The host
    // must detect silence and refuse to advance game state.
    const auto end=std::chrono::steady_clock::now()+std::chrono::seconds(3);
    while(host.peerLink()!=PeerLink::Lost && std::chrono::steady_clock::now()<end)
        assert(host.poll(25,reason)!=PollResult::Error);
    assert(host.peerLink()==PeerLink::Lost);
    assert(!host.publishHostEvent(1, Event{EventKind::AdvanceWorld,PartyId::A,PartyId::A,0,0,0,1}, reason));
    assert(host.snapshot().tick==0);
    std::cout << "signed peer heartbeat detected silence and blocked world changes\n";
}

void checkGuestTacticalDelivery() {
    constexpr std::uint64_t seed = 123456;
    std::string reason;
    HostSession host;
    GuestSession guest;
    const std::string secret = "tactical-end-turn-local-test-secret";
    assert(host.open(0, seed, secret, false, reason));
    assert(guest.open(0, "127.0.0.1", host.port(), seed, secret, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    const auto awaitAck = [&](std::uint64_t expected, int iterations) {
        for (int i = 0; i < iterations; ++i) {
            assert(guest.poll(10, reason) != PollResult::Error);
            assert(host.poll(10, reason) != PollResult::Error);
            if (guest.guestTacticalAckedRevision() == expected) return true;
        }
        return false;
    };
    const std::string head = "TA1;seed=123456;battle=309001;epoch=1;company=party_B;slot=2;nonce=";
    const auto first = head + "1;kind=end-turn";
    const auto second = head + "2;kind=end-turn";
    assert(!guest.publishGuestTactical(head + "03;kind=end-turn", reason));
    assert(!guest.publishGuestTactical("TA1;seed=123457;battle=309001;epoch=1;company=party_B;slot=2;nonce=1;kind=end-turn", reason));
    assert(!guest.publishGuestTactical("TA1;seed=123456;battle=309001;epoch=1;company=party_A;slot=2;nonce=1;kind=end-turn", reason));
    assert(guest.publishGuestTactical(first, reason));
    assert(guest.publishGuestTactical(first, reason));
    assert(!guest.publishGuestTactical(second, reason));
    assert(awaitAck(1, 120));
    assert(guest.publishGuestTactical(second, reason));
    assert(!awaitAck(2, 4)); // host's first slot has not been consumed
    std::string received;
    assert(host.takeGuestTactical(received) && received == first);
    assert(!host.takeGuestTactical(received));
    assert(awaitAck(2, 120));
    assert(host.takeGuestTactical(received) && received == second);
    assert(!host.takeGuestTactical(received));
    assert(guest.publishGuestTactical(second, reason));
    assert(!awaitAck(3, 4));
    assert(!host.takeGuestTactical(received));
    const auto third = head + "3;kind=move;fromX=13;fromY=15;x=14;y=16;ap=9;fat=0";
    assert(!guest.publishGuestTactical(head + "3;kind=move;fromX=13;fromY=15;x=14;y=16;ap=09;fat=0", reason));
    assert(guest.publishGuestTactical(third, reason));
    assert(awaitAck(3, 120));
    assert(host.takeGuestTactical(received) && received == third);
    assert(!host.takeGuestTactical(received));
    const auto receipt = head + "4;kind=result-receipt;result=2;survivors=6";
    assert(!guest.publishGuestTactical(head + "4;kind=result-receipt;result=2;survivors=65", reason));
    assert(!guest.publishGuestTactical(head + "4;kind=result-receipt;result=2", reason));
    assert(guest.publishGuestTactical(receipt, reason));
    assert(awaitAck(4, 120));
    assert(host.takeGuestTactical(received) && received == receipt);
    assert(!host.takeGuestTactical(received));
    assert(host.guestRoster().revision == 0);
    const auto attack = head + "5;kind=attack;skill=actives.thrust;x=12;y=15;hp=9999;ap=9;fat=0";
    assert(!guest.publishGuestTactical(head + "5;kind=attack;skill=actives.thrust;x=12;y=15;hp=10001;ap=9;fat=0", reason));
    assert(!guest.publishGuestTactical(head + "5;kind=attack;skill=actives.unknown;x=12;y=15;hp=1;ap=9;fat=0", reason));
    assert(!guest.publishGuestTactical(head + "5;kind=attack;skill=actives.thrust;x=256;y=15;hp=1;ap=9;fat=0", reason));
    assert(!guest.publishGuestTactical(head + "5;kind=attack;skill=actives.thrust;x=12;y=15;hp=0;ap=9;fat=0", reason));
    assert(!guest.publishGuestTactical(attack + ";surplus=1", reason));
    assert(guest.publishGuestTactical(attack, reason));
    assert(guest.publishGuestTactical(attack, reason));
    assert(awaitAck(5, 120));
    assert(host.takeGuestTactical(received) && received == attack);
    assert(!host.takeGuestTactical(received));
    const auto stepReceipt = head + "6;kind=move-receipt;x=10;y=14;fat=4;ap=7";
    assert(!guest.publishGuestTactical(head + "6;kind=move-receipt;x=10;y=14;fat=301;ap=7", reason));
    assert(!guest.publishGuestTactical(head + "6;kind=move-receipt;x=10;y=14;fat=4;ap=07", reason));
    assert(!guest.publishGuestTactical(stepReceipt + ";surplus=1", reason));
    assert(guest.publishGuestTactical(stepReceipt, reason));
    assert(awaitAck(6, 120));
    assert(host.takeGuestTactical(received) && received == stepReceipt);
    assert(!host.takeGuestTactical(received));
    const auto ready = head + "7;kind=encounter-ready;snapshot=12";
    assert(!guest.publishGuestTactical(head + "7;kind=encounter-ready;snapshot=0", reason));
    assert(!guest.publishGuestTactical(head + "7;kind=encounter-ready;snapshot=012", reason));
    assert(!guest.publishGuestTactical(ready + ";surplus=1", reason));
    assert(guest.publishGuestTactical(ready, reason));
    assert(awaitAck(7, 120));
    assert(host.takeGuestTactical(received) && received == ready);
    assert(!host.takeGuestTactical(received));
    const auto aiReceipt = head + "8;kind=ai-receipt;ap=0;fat=10;stamp=42";
    assert(!guest.publishGuestTactical(head + "8;kind=ai-receipt;ap=0;fat=10;stamp=65521", reason));
    assert(!guest.publishGuestTactical(aiReceipt + ";surplus=1", reason));
    assert(guest.publishGuestTactical(aiReceipt, reason));
    assert(awaitAck(8, 120));
    assert(host.takeGuestTactical(received) && received == aiReceipt);
    assert(!host.takeGuestTactical(received));
    const auto shot = head + "9;kind=attack;skill=actives.shoot_bolt;x=12;y=15;hp=1100;ap=9;fat=0;ammo=8";
    assert(!guest.publishGuestTactical(head + "9;kind=attack;skill=actives.shoot_bolt;x=12;y=15;hp=23;ap=9;fat=0", reason));
    assert(!guest.publishGuestTactical(head + "9;kind=attack;skill=actives.shoot_bolt;x=12;y=15;hp=23;ap=9;fat=0;ammo=0", reason));
    assert(guest.publishGuestTactical(shot, reason));
    assert(awaitAck(9, 120));
    assert(host.takeGuestTactical(received) && received == shot);
    assert(!host.takeGuestTactical(received));
    const auto source = head + "10;kind=encounter-source-ready;source=987";
    assert(!guest.publishGuestTactical(head + "10;kind=encounter-source-ready;source=0", reason));
    assert(!guest.publishGuestTactical(head + "10;kind=encounter-source-ready;source=2147483648", reason));
    assert(guest.publishGuestTactical(source, reason));
    assert(awaitAck(10, 120));
    assert(host.takeGuestTactical(received) && received == source);
    assert(!host.takeGuestTactical(received));
    const auto declined = head + "11;kind=encounter-source-declined;source=987";
    assert(!guest.publishGuestTactical(head + "11;kind=encounter-source-declined;source=0", reason));
    assert(guest.publishGuestTactical(declined, reason));
    assert(awaitAck(11, 120));
    assert(host.takeGuestTactical(received) && received == declined);
    assert(!host.takeGuestTactical(received));
    const std::string preview = "QC1;seed=123456;rev=2;offer=987;nonce=12";
    assert(!guest.publishGuestTactical("QC1;seed=123457;rev=2;offer=987;nonce=12", reason));
    assert(!guest.publishGuestTactical("QC1;seed=123456;rev=02;offer=987;nonce=12", reason));
    assert(!guest.publishGuestTactical("QC1;seed=123456;rev=2;offer=0;nonce=12", reason));
    assert(!guest.publishGuestTactical("QC1;seed=123456;rev=2;offer=2147483648;nonce=12", reason));
    assert(!guest.publishGuestTactical(preview + ";company=party_A", reason));
    assert(guest.publishGuestTactical(preview, reason));
    assert(awaitAck(12, 120));
    assert(host.takeGuestTactical(received) && received == preview);
    assert(!host.takeGuestTactical(received));
    assert(guest.publishGuestTactical(preview, reason));
    assert(!awaitAck(13, 4));
    assert(!host.takeGuestTactical(received));
    const std::string checkpoint = "QS1;seed=123456;generation=2;snapshot=18;nonce=13";
    assert(!guest.publishGuestTactical("QS1;seed=123457;generation=2;snapshot=18;nonce=13", reason));
    assert(!guest.publishGuestTactical("QS1;seed=123456;generation=100001;snapshot=18;nonce=13", reason));
    assert(!guest.publishGuestTactical("QS1;seed=123456;generation=2;snapshot=0;nonce=13", reason));
    assert(!guest.publishGuestTactical("QS1;seed=123456;generation=2;snapshot=018;nonce=13", reason));
    assert(guest.publishGuestTactical(checkpoint, reason));
    assert(awaitAck(13, 120));
    assert(host.takeGuestTactical(received) && received == checkpoint);
    assert(!host.takeGuestTactical(received));
    const std::string intent = "QV1;seed=123456;rev=2;offer=987;nonce=14;vote=";
    assert(!guest.publishGuestTactical(intent + "2", reason));
    assert(!guest.publishGuestTactical(intent + "01", reason));
    assert(!guest.publishGuestTactical(intent + "1;extra=1", reason));
    assert(!guest.publishGuestTactical("QV1;seed=123456;rev=0;offer=987;nonce=14;vote=1", reason));
    assert(guest.publishGuestTactical(intent + "1", reason));
    assert(awaitAck(14, 120));
    assert(host.takeGuestTactical(received) && received == intent + "1");
    assert(!host.takeGuestTactical(received));
    assert(guest.publishGuestTactical("QV1;seed=123456;rev=2;offer=987;nonce=15;vote=0", reason));
    assert(awaitAck(15, 120));
    assert(host.takeGuestTactical(received) && received.ends_with(";vote=0"));
    assert(!host.takeGuestTactical(received));
    const std::string swap = head + "16;kind=swap-main;bag=";
    assert(!guest.publishGuestTactical(swap + "16", reason));
    assert(!guest.publishGuestTactical(swap + "00", reason));
    assert(!guest.publishGuestTactical(swap + "0;actor=7", reason));
    assert(guest.publishGuestTactical(swap + "0", reason));
    assert(awaitAck(16, 120));
    assert(host.takeGuestTactical(received) && received == swap + "0");
    const auto reload = head + "17;kind=reload-bolt";
    assert(!guest.publishGuestTactical(reload + ";ammo=100", reason));
    assert(guest.publishGuestTactical(reload, reason));
    assert(awaitAck(17, 120));
    assert(host.takeGuestTactical(received) && received == reload);
    const auto waitTurn = head + "18;kind=wait-turn";
    assert(!guest.publishGuestTactical(waitTurn + ";actor=7", reason));
    assert(guest.publishGuestTactical(waitTurn, reason));
    assert(awaitAck(18, 120));
    assert(host.takeGuestTactical(received) && received == waitTurn);
    assert(!host.takeGuestTactical(received));
    const auto spearwall = head + "19;kind=stance;skill=actives.spearwall;ap=9;fat=0";
    assert(!guest.publishGuestTactical(head + "19;kind=stance;skill=actives.unknown;ap=9;fat=0", reason));
    assert(!guest.publishGuestTactical(head + "19;kind=stance;skill=actives.spearwall;ap=0;fat=0", reason));
    assert(!guest.publishGuestTactical(spearwall + ";x=12", reason));
    assert(guest.publishGuestTactical(spearwall, reason));
    assert(awaitAck(19, 120));
    assert(host.takeGuestTactical(received) && received == spearwall);
    const auto shieldwall = head + "20;kind=stance;skill=actives.shieldwall;ap=9;fat=0";
    assert(guest.publishGuestTactical(shieldwall, reason));
    assert(awaitAck(20, 120));
    assert(host.takeGuestTactical(received) && received == shieldwall);
    const auto knockback = head + "21;kind=attack;skill=actives.knock_back;x=12;y=15;hp=21;ap=9;fat=0";
    assert(!guest.publishGuestTactical(knockback + ";push=13", reason));
    assert(guest.publishGuestTactical(knockback, reason));
    assert(awaitAck(21, 120));
    assert(host.takeGuestTactical(received) && received == knockback);
    const auto splitShield = head + "23;kind=attack;skill=actives.split_shield;x=12;y=15;hp=21;ap=9;fat=0";
    assert(!guest.publishGuestTactical(splitShield + ";shield=0", reason));
    assert(guest.publishGuestTactical(splitShield, reason));
    // TA1 action sequence may skip a nonce; delivery revisions may not.
    assert(awaitAck(22, 120));
    assert(host.takeGuestTactical(received) && received == splitShield);
    const auto bash = head + "24;kind=attack;skill=actives.bash;x=12;y=15;hp=21;ap=9;fat=0";
    assert(guest.publishGuestTactical(bash, reason));
    assert(awaitAck(23, 120));
    assert(host.takeGuestTactical(received) && received == bash);
    const auto recover = head + "29;kind=stance;skill=actives.recover;ap=9;fat=38";
    assert(!guest.publishGuestTactical(recover + ";fat=0", reason));
    assert(guest.publishGuestTactical(recover, reason));
    assert(awaitAck(24, 120));
    assert(host.takeGuestTactical(received) && received == recover);
    assert(!host.takeGuestTactical(received));

    const std::string dagger = ";kind=attack;skill=actives.stab;x=12;y=15;hp=21;ap=9;fat=0";
    assert(!guest.publishGuestTactical(head + "30" + dagger + ";hand=belt", reason));
    assert(!guest.publishGuestTactical(head + "30" + dagger + ";hand=main;hand=off", reason));
    assert(!guest.publishGuestTactical(head + "30" + dagger + ";hand=main;extra=1", reason));
    assert(!guest.publishGuestTactical(head + "30;kind=attack;skill=actives.thrust;x=12;y=15;hp=21;ap=9;fat=0;hand=off", reason));
    const auto primaryDagger = head + "30" + dagger + ";hand=main";
    const auto secondaryDagger = head + "31" + dagger + ";hand=off";
    assert(guest.publishGuestTactical(primaryDagger, reason));
    assert(awaitAck(25, 120));
    assert(host.takeGuestTactical(received) && received == primaryDagger);
    assert(guest.publishGuestTactical(secondaryDagger, reason));
    assert(awaitAck(26, 120));
    assert(host.takeGuestTactical(received) && received == secondaryDagger);
    assert(!host.takeGuestTactical(received));
    std::cout << "BB_COOP_DUAL_HAND_NATIVE_TRANSPORT=PASS\n";

    const auto putOff = head + "32;kind=off-equip;bag=0";
    const auto storeOff = head + "33;kind=off-store;bag=15";
    assert(!guest.publishGuestTactical(head + "32;kind=off-equip;bag=16", reason));
    assert(!guest.publishGuestTactical(head + "32;kind=off-equip;bag=00", reason));
    assert(!guest.publishGuestTactical(putOff + ";slot=1", reason));
    assert(!guest.publishGuestTactical(head + "32;kind=off-store-extra;bag=0", reason));
    assert(guest.publishGuestTactical(putOff, reason));
    assert(awaitAck(27, 120));
    assert(host.takeGuestTactical(received) && received == putOff);
    assert(guest.publishGuestTactical(storeOff, reason));
    assert(awaitAck(28, 120));
    assert(host.takeGuestTactical(received) && received == storeOff);
    std::cout << "BB_COOP_DUAL_OFFHAND_NATIVE_ORDER_TRANSPORT=PASS\n";
    const auto powder = head + "34;kind=reload-powder";
    assert(!guest.publishGuestTactical(powder + ";ammo=100", reason));
    assert(!guest.publishGuestTactical(powder + ";target=12", reason));
    assert(guest.publishGuestTactical(powder, reason));
    assert(awaitAck(29, 120));
    assert(host.takeGuestTactical(received) && received == powder);
    assert(!host.takeGuestTactical(received));
    std::cout << "BB_COOP_HANDGONNE_RELOAD_TRANSPORT=PASS\n";
    const auto rejectsDuringBattle = [](const char* command, std::string_view expected) {
        constexpr std::uint64_t seed = 123456;
        const std::string secret = "campaign-world-phase-qa-fixture";
        std::string why, ignored;
        HostSession server;
        GuestSession client;
        assert(server.open(0, seed, secret, false, why));
        assert(client.open(0, "127.0.0.1", server.port(), seed, secret, why));
        assert(server.poll(1000, why) == PollResult::Handled);
        assert(client.poll(1000, why) == PollResult::Handled);
        assert(client.poll(1000, why) == PollResult::Handled);
        Event battle;
        battle.kind = EventKind::BeginBattle;
        battle.actor = PartyId::A;
        battle.target = PartyId::A;
        assert(server.publishHostEvent(1, battle, why));
        assert(server.snapshot().battleActive);
        assert(client.publishGuestTactical(command, why));
        bool blocked = false;
        for (int i = 0; i < 30 && !blocked; ++i) {
            assert(client.poll(10, why) != PollResult::Error);
            if (server.poll(10, why) == PollResult::Error) {
                assert(why == expected);
                blocked = true;
            }
        }
        assert(blocked && client.guestTacticalAckedRevision() == 0 &&
               !server.takeGuestTactical(ignored));
    };
    rejectsDuringBattle("QC1;seed=123456;rev=2;offer=987;nonce=1",
                        "contract previews are world-phase only");
    rejectsDuringBattle("QS1;seed=123456;generation=3;snapshot=19;nonce=1",
                        "checkpoint consent is world-phase only");
    rejectsDuringBattle("QV1;seed=123456;rev=2;offer=987;nonce=1;vote=1",
                        "contract votes are world-phase only");
    std::cout << "authenticated tactics, encounter receipts, and world-only previews, votes and checkpoint consent passed\n";
}

void checkNpcPayloadSetNetwork() {
    constexpr std::uint64_t seed = 0x15001500;
    const std::string secret = "npc-payload-set-qa-secret-at-least-16";
    std::string reason;
    HostSession host;
    GuestSession guest;
    assert(host.open(0, seed, secret, false, reason));
    assert(guest.open(0, "127.0.0.1", host.port(), seed, secret, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled); // Hello
    const auto initialSnapshot = guest.poll(1000, reason);
    if (initialSnapshot != PollResult::Handled)
        std::cerr << "NPSSET1 initial snapshot: result="
                  << static_cast<int>(initialSnapshot) << " reason=" << reason << '\n';
    assert(initialSnapshot == PollResult::Handled);

    const std::string first = "NPSSET1;rev=1;seed=" + std::to_string(seed) +
                              ";count=0;" + std::string(2500, 'P');
    assert(host.publishWorldData(WorldDataKind::NpcPayloadSet, first, reason));
    assert(host.worldData(WorldDataKind::NpcPayloadSet).revision == 1);
    for (unsigned i = 0; i < 3; ++i) {
        assert(host.poll(0, reason) == PollResult::NoPacket);
        assert(guest.poll(1000, reason) == PollResult::Handled);
    }
    assert(guest.worldData(WorldDataKind::NpcPayloadSet).revision == 1);
    assert(guest.worldData(WorldDataKind::NpcPayloadSet).text == first);
    assert(guest.worldData(WorldDataKind::Npc).revision == 0);
    assert(host.worldDataAckedRevision(WorldDataKind::NpcPayloadSet) == 0);
    std::this_thread::sleep_for(std::chrono::milliseconds(1100));
    assert(host.poll(0, reason) == PollResult::Handled); // ACK queued; retry sent
    assert(host.worldDataAckedRevision(WorldDataKind::NpcPayloadSet) == 1);
    assert(guest.poll(1000, reason) == PollResult::Handled); // heartbeat
    assert(guest.poll(1000, reason) == PollResult::Handled); // repeated chunk
    assert(host.poll(1000, reason) == PollResult::Handled); // duplicate ACK
    assert(guest.worldData(WorldDataKind::NpcPayloadSet).text == first);

    assert(host.publishWorldData(WorldDataKind::NpcPayloadSet, first, reason));
    assert(host.worldData(WorldDataKind::NpcPayloadSet).revision == 1);
    const std::string second = "NPSSET1;rev=2;seed=" + std::to_string(seed) +
                               ";count=0;" + std::string(1300, 'Q');
    assert(host.publishWorldData(WorldDataKind::NpcPayloadSet, second, reason));
    for (unsigned i = 0; i < 2; ++i) {
        assert(host.poll(0, reason) == PollResult::NoPacket);
        assert(guest.poll(1000, reason) == PollResult::Handled);
    }
    assert(guest.worldData(WorldDataKind::NpcPayloadSet).revision == 2);
    assert(guest.worldData(WorldDataKind::NpcPayloadSet).text == second);
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(host.worldDataAckedRevision(WorldDataKind::NpcPayloadSet) == 2);

    const std::string superseded = "NPSSET1;rev=3;seed=" + std::to_string(seed) +
                                   ";count=0;" + std::string(1300, 'S');
    const std::string latest = "NPSSET1;rev=4;seed=" + std::to_string(seed) +
                               ";count=0;" + std::string(1300, 'T');
    assert(host.publishWorldData(WorldDataKind::NpcPayloadSet, superseded, reason));
    assert(host.publishWorldData(WorldDataKind::NpcPayloadSet, latest, reason));
    for (unsigned i = 0; i < 2; ++i) {
        assert(host.poll(0, reason) == PollResult::NoPacket);
        assert(guest.poll(1000, reason) == PollResult::Handled);
    }
    assert(guest.worldData(WorldDataKind::NpcPayloadSet).revision == 4);
    assert(guest.worldData(WorldDataKind::NpcPayloadSet).text == latest);
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(host.worldDataAckedRevision(WorldDataKind::NpcPayloadSet) == 4);
    assert(!host.publishWorldData(WorldDataKind::NpcPayloadSet,
                                  std::string(kMaxWorldDataBytes + 1, 'X'), reason));
    assert(!host.publishWorldData(WorldDataKind::NpcPayloadSet,
                                  std::string("x\0y", 3), reason));
    assert(host.worldData(WorldDataKind::NpcPayloadSet).revision == 4);
}

void checkNpcEntityStreamNetwork() {
    constexpr std::uint64_t seed = 0x15001500;
    const std::string secret = "npc-entity-stream-qa-secret-at-least-16";
    std::string reason;
    HostSession host;
    GuestSession guest;
    assert(host.open(0, seed, secret, false, reason));
    assert(guest.open(0, "127.0.0.1", host.port(), seed, secret, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled); // Hello
    assert(guest.poll(1000, reason) == PollResult::Handled); // Snapshot

    const std::string first = "NPSE1;rev=1;" + std::string(2500, 'A');
    const std::string second = "NPSB1;rev=1;count=1;ids=18581";
    assert(host.publishWorldData(WorldDataKind::NpcEntityStream, first, reason));
    assert(host.worldData(WorldDataKind::NpcEntityStream).revision == 1);
    assert(!host.publishWorldData(WorldDataKind::NpcEntityStream, second, reason));
    assert(reason.find("not acknowledged") != std::string::npos);
    for (unsigned i = 0; i < 3; ++i) {
        assert(host.poll(0, reason) == PollResult::NoPacket);
        assert(guest.poll(1000, reason) == PollResult::Handled);
    }
    assert(host.poll(1000, reason) == PollResult::Handled); // authenticated ACK
    assert(host.worldDataAckedRevision(WorldDataKind::NpcEntityStream) == 1);

    // Keep the first document queued while the second arrives. The latest-only
    // WorldDataDocument may change, but neither stream message is lost.
    assert(host.publishWorldData(WorldDataKind::NpcEntityStream, second, reason));
    assert(host.worldData(WorldDataKind::NpcEntityStream).revision == 2);
    assert(host.poll(0, reason) == PollResult::NoPacket);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(host.worldDataAckedRevision(WorldDataKind::NpcEntityStream) == 2);
    std::string received;
    assert(guest.popNpcEntityStream(received) && received == first);
    assert(guest.popNpcEntityStream(received) && received == second);
    assert(!guest.popNpcEntityStream(received));
    assert(guest.worldData(WorldDataKind::NpcEntityStream).text == second);
}

void checkWorldDataNetwork() {
    constexpr std::uint64_t seed = 0x15001500;
    const std::string secret = "world-data-qa-secret-at-least-16";
    std::string reason;
    HostSession host;
    GuestSession guest;
    assert(host.open(0, seed, secret, false, reason));
    assert(guest.open(0, "127.0.0.1", host.port(), seed, secret, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled); // Hello
    assert(guest.poll(1000, reason) == PollResult::Handled); // Snapshot

    const std::string npc(2500, 'N');
    assert(host.publishWorldData(WorldDataKind::Npc, npc, reason));
    assert(host.worldData(WorldDataKind::Npc).revision == 1);
    assert(host.publishWorldData(WorldDataKind::Npc, npc, reason));
    assert(host.worldData(WorldDataKind::Npc).revision == 1); // unchanged text
    for (unsigned i = 0; i < 3; ++i) {
        assert(host.poll(0, reason) == PollResult::NoPacket);
        assert(guest.poll(1000, reason) == PollResult::Handled);
    }
    assert(guest.worldData(WorldDataKind::Npc).revision == 1);
    assert(guest.worldData(WorldDataKind::Npc).text == npc);
    assert(host.worldDataAckedRevision(WorldDataKind::Npc) == 0);
    std::this_thread::sleep_for(std::chrono::milliseconds(1100));
    assert(host.poll(0, reason) == PollResult::Handled); // ACK queued; resend also sent
    assert(guest.poll(1000, reason) == PollResult::Handled); // snapshot heartbeat
    assert(guest.poll(1000, reason) == PollResult::Handled); // repeated chunk
    assert(host.poll(1000, reason) == PollResult::Handled); // re-ACK
    assert(host.worldDataAckedRevision(WorldDataKind::Npc) == 1);

    const std::string updated(1025, 'U');
    assert(host.publishWorldData(WorldDataKind::Npc, updated, reason));
    assert(host.worldData(WorldDataKind::Npc).revision == 2);
    for (unsigned i = 0; i < 2; ++i) {
        assert(host.poll(0, reason) == PollResult::NoPacket);
        assert(guest.poll(1000, reason) == PollResult::Handled);
    }
    assert(guest.worldData(WorldDataKind::Npc).revision == 2);
    assert(guest.worldData(WorldDataKind::Npc).text == updated);
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(host.worldDataAckedRevision(WorldDataKind::Npc) == 2);

    assert(host.publishWorldData(WorldDataKind::Contract, "offer-1", reason));
    assert(host.poll(0, reason) == PollResult::NoPacket);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.worldData(WorldDataKind::Contract).text == "offer-1");
    assert(guest.worldData(WorldDataKind::Npc).text == updated);
    assert(!host.publishWorldData(WorldDataKind::Contract,
                                  std::string(kMaxWorldDataBytes + 1, 'X'), reason));
    assert(!host.publishWorldData(WorldDataKind::Contract,
                                  std::string("x\0y", 3), reason));
    assert(host.worldData(WorldDataKind::Contract).revision == 1);

    const std::string roster = "RM1|party_A|" + std::to_string(seed) +
                               "|1|3\n" + std::string(2500, 'R');
    assert(host.publishWorldData(WorldDataKind::Roster, roster, reason));
    assert(host.worldData(WorldDataKind::Roster).revision == 1);
    for (unsigned i = 0; i < 3; ++i) {
        assert(host.poll(0, reason) == PollResult::NoPacket);
        assert(guest.poll(1000, reason) == PollResult::Handled);
    }
    assert(guest.worldData(WorldDataKind::Roster).revision == 1);
    assert(guest.worldData(WorldDataKind::Roster).text == roster);
    assert(host.worldDataAckedRevision(WorldDataKind::Roster) == 0);
    std::this_thread::sleep_for(std::chrono::milliseconds(1100));
    assert(host.poll(0, reason) == PollResult::Handled); // first ACK, retry in flight
    assert(guest.poll(1000, reason) == PollResult::Handled); // snapshot heartbeat
    assert(guest.poll(1000, reason) == PollResult::Handled); // duplicate RM1 chunk
    assert(host.poll(1000, reason) == PollResult::Handled); // duplicate ACK
    assert(host.worldDataAckedRevision(WorldDataKind::Roster) == 1);
    assert(host.publishWorldData(WorldDataKind::Roster, roster, reason));
    assert(host.worldData(WorldDataKind::Roster).revision == 1);
    const std::string nextRoster = "RM1|party_A|" + std::to_string(seed) +
                                   "|2|2\n" + std::string(1100, 'S');
    assert(host.publishWorldData(WorldDataKind::Roster, nextRoster, reason));
    for (unsigned i = 0; i < 2; ++i) {
        assert(host.poll(0, reason) == PollResult::NoPacket);
        assert(guest.poll(1000, reason) == PollResult::Handled);
    }
    assert(guest.worldData(WorldDataKind::Roster).revision == 2);
    assert(guest.worldData(WorldDataKind::Roster).text == nextRoster);
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(host.worldDataAckedRevision(WorldDataKind::Roster) == 2);
    const std::string superseded = "RM1|party_A|" + std::to_string(seed) +
                                   "|3|1\n" + std::string(1300, 'T');
    const std::string latest = "RM1|party_A|" + std::to_string(seed) +
                               "|4|1\n" + std::string(1300, 'V');
    assert(host.publishWorldData(WorldDataKind::Roster, superseded, reason));
    assert(host.publishWorldData(WorldDataKind::Roster, latest, reason));
    assert(host.worldData(WorldDataKind::Roster).revision == 4);
    for (unsigned i = 0; i < 2; ++i) {
        assert(host.poll(0, reason) == PollResult::NoPacket);
        assert(guest.poll(1000, reason) == PollResult::Handled);
    }
    assert(guest.worldData(WorldDataKind::Roster).revision == 4);
    assert(guest.worldData(WorldDataKind::Roster).text == latest);
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(host.worldDataAckedRevision(WorldDataKind::Roster) == 4);
    assert(guest.worldData(WorldDataKind::Npc).text == updated);
    assert(guest.worldData(WorldDataKind::Contract).text == "offer-1");
}

std::string rosterLine(char skillDigit) {
    std::string line = "1|42|1|0|10|10|5|5|0|100|5|0||120|";
    for (unsigned i = 0; i < 120; ++i) {
        if (i != 0) line += ',';
        line += std::string(9, skillDigit);
    }
    return line + "\n";
}

void checkGuestRosterNetwork() {
    constexpr std::uint64_t seed = 0x15001500;
    const std::string secret = "guest-roster-qa-secret-at-least-16";
    std::string reason;
    HostSession host;
    GuestSession guest;
    assert(host.open(0, seed, secret, false, reason));
    assert(guest.open(0, "127.0.0.1", host.port(), seed, secret, reason));
    assert(!guest.publishGuestRoster("RM1|party_B|" + std::to_string(seed) +
                                    "|1|0\n", reason)); // no session yet
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled); // Hello
    assert(guest.poll(1000, reason) == PollResult::Handled); // Snapshot

    assert(!host.checkpointTransportStamp());
    assert(!guest.checkpointTransportStamp());
    const auto header = "RM1|party_B|" + std::to_string(seed) + "|";
    const std::string first = header + "1|1\n" + rosterLine('1');
    assert(first.size() > kWorldDataChunkBytes);
    assert(!guest.publishGuestRoster("RM1|party_A|" + std::to_string(seed) +
                                     "|1|0\n", reason)); // cannot claim A
    assert(!guest.publishGuestRoster("RM1|party_B|" + std::to_string(seed + 1) +
                                     "|1|0\n", reason)); // seed bound
    assert(!guest.publishGuestRoster(header + "1|0\n" +
                                     std::string(kMaxWorldDataBytes, 'X'), reason));
    assert(guest.publishGuestRoster(first, reason));
    assert(guest.guestRoster().revision == 1);
    assert(guest.poll(0, reason) == PollResult::NoPacket);
    assert(host.poll(1000, reason) == PollResult::Handled); // first chunk
    assert(host.guestRoster().revision == 0); // incomplete data stays hidden
    assert(guest.poll(0, reason) == PollResult::NoPacket);
    assert(host.poll(1000, reason) == PollResult::Handled); // completes
    assert(host.guestRoster().revision == 1);
    assert(host.guestRoster().text == first);
    assert(guest.guestRosterAckedRevision() == 0);

    std::this_thread::sleep_for(std::chrono::milliseconds(1100));
    assert(guest.poll(0, reason) == PollResult::Handled); // ACK queued; retry sent
    assert(guest.guestRosterAckedRevision() == 1);
    assert(host.poll(1000, reason) == PollResult::Handled); // duplicate chunk
    unsigned duplicateReplies = 0;
    for (unsigned i = 0; i < 4; ++i) {
        if (guest.poll(0, reason) == PollResult::NoPacket) break;
        ++duplicateReplies; // heartbeat and duplicate ACK, either order
    }
    assert(duplicateReplies >= 1);
    assert(guest.guestRosterAckedRevision() == 1);
    assert(guest.publishGuestRoster(first, reason));
    assert(guest.guestRoster().revision == 1); // same text is a no-op
    assert(host.checkpointTransportStamp() && guest.checkpointTransportStamp());
    assert(host.checkpointTransportStamp() == guest.checkpointTransportStamp());
    const auto originalStamp = *host.checkpointTransportStamp();

    const std::string superseded = header + "2|1\n" + rosterLine('2');
    const std::string version2 = "RM2|party_B|" + std::to_string(seed) + "|";
    assert(!guest.publishGuestRoster("RM2|party_A|" + std::to_string(seed) + "|3|0\n", reason));
    assert(!guest.publishGuestRoster("RM2|party_B|" + std::to_string(seed + 1) + "|3|0\n", reason));
    const std::string latest = version2 + "3|1\n" + rosterLine('3');
    assert(guest.publishGuestRoster(superseded, reason));
    assert(guest.poll(0, reason) == PollResult::NoPacket);
    assert(host.poll(1000, reason) == PollResult::Handled); // rev 2 incomplete
    assert(host.guestRoster().revision == 1);
    assert(guest.publishGuestRoster(latest, reason));
    assert(guest.poll(0, reason) == PollResult::NoPacket);
    assert(host.poll(1000, reason) == PollResult::Handled); // rev 3 begins
    assert(host.guestRoster().revision == 1);
    assert(guest.poll(0, reason) == PollResult::NoPacket);
    assert(host.poll(1000, reason) == PollResult::Handled); // rev 3 completes
    assert(host.guestRoster().revision == 3);
    assert(host.guestRoster().text == latest);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(guest.guestRosterAckedRevision() == 3);
    assert(host.checkpointTransportStamp() == guest.checkpointTransportStamp());
    assert(host.checkpointTransportStamp()->guestRoster == 3);
    assert(*host.checkpointTransportStamp() != originalStamp);
    assert(host.publishWorldData(WorldDataKind::Contract, "frontier-fixture", reason));
    assert(!host.checkpointTransportStamp()); // host data is unacknowledged
    assert(host.poll(0, reason) == PollResult::NoPacket);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(host.checkpointTransportStamp() && guest.checkpointTransportStamp());
    assert(host.checkpointTransportStamp() == guest.checkpointTransportStamp());

    const auto preview = "QC1;seed=" + std::to_string(seed) + ";rev=1;offer=2;nonce=1";
    assert(guest.publishGuestTactical(preview, reason));
    assert(!guest.checkpointTransportStamp()); // not yet delivered
    assert(guest.poll(0, reason) == PollResult::NoPacket);
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(!host.checkpointTransportStamp()); // delivered but still unread by host
    std::string read;
    assert(host.takeGuestTactical(read) && read == preview);
    assert(host.checkpointTransportStamp() && guest.checkpointTransportStamp());
    assert(host.checkpointTransportStamp() == guest.checkpointTransportStamp());
    assert(host.checkpointTransportStamp()->guestCommand == 1);
    std::cout << "matching checkpoint transport stamps only after streams and command are delivered\n";

    UdpPeer forged;
    assert(forged.open(0, reason));
    WorldDataChunk forgedChunk;
    assert(makeWorldDataChunk(WorldDataKind::Roster, 4,
                              "RM1|party_A|" + std::to_string(seed) + "|4|0\n",
                              0, forgedChunk, reason));
    assert(forged.sendLoopback(host.port(),
        Frame{PacketType::GuestRosterData, 4, encodeWorldDataChunk(forgedChunk)},
        reason));
    assert(host.poll(1000, reason) == PollResult::NoPacket); // ignored before decoding
    assert(host.guestRoster().revision == 3);
    assert(host.guestRoster().text == latest);
}

void checkWorldPauseNetwork() {
    constexpr std::uint64_t seed = 127;
    const std::string fixtureSecret(32, 'p');
    std::string reason;
    HostSession host;
    GuestSession guest;
    assert(host.open(0, seed, fixtureSecret, false, reason));
    assert(guest.open(0, "127.0.0.1", host.port(), seed, fixtureSecret, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled && guest.joined());
    assert(guest.poll(1000, reason) == PollResult::Handled);
    const Event readyA{EventKind::SetWorldReady, PartyId::A, PartyId::A, 0, 0, 0, 1};
    const Event readyB{EventKind::SetWorldReady, PartyId::B, PartyId::B, 0, 0, 0, 1};
    assert(host.publishHostEvent(1, readyA, reason));
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(guest.sendEvent(1, readyB, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(!guest.snapshot().paused && guest.snapshot().readyMask == 3);

    const Event pause{EventKind::SetWorldPaused, PartyId::A, PartyId::A, 0, 0, 0, 1};
    assert(host.publishHostEvent(2, pause, reason));
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(guest.snapshot().paused && guest.snapshot().readyMask == 3);
    const Event advance{EventKind::AdvanceWorld, PartyId::A, PartyId::A, 0, 0, 0, 1};
    assert(!host.publishHostEvent(3, advance, reason));
    const Event guestUnpause{EventKind::SetWorldPaused, PartyId::B, PartyId::B};
    assert(guest.sendEvent(2, guestUnpause, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(guest.lastRejectedRequest() == 2 && guest.snapshot().paused);
    Event unpause = pause;
    unpause.amount = 0;
    assert(host.publishHostEvent(4, unpause, reason));
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(!guest.snapshot().paused && guest.snapshot().readyMask == 3);
    std::cout << "BB_HOST_PAUSE_WIRE=PASS\n";
}

void checkIndependentEncounterSnapshots() {
    constexpr std::uint64_t seed = 11389;
    const std::string fixtureSecret(32, 's');
    std::string reason;
    HostSession host;
    GuestSession guest;
    assert(host.open(0, seed, fixtureSecret, false, reason));
    assert(!host.admitVerifiedEncounter(40, 100, PartyId::A, false));
    assert(guest.open(0, "127.0.0.1", host.port(), seed, fixtureSecret, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled && guest.joined());
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(!guest.snapshot().hasScopedEncounter());

    const auto observe = [&] {
        assert(host.poll(0, reason) == PollResult::NoPacket);
        assert(guest.poll(1000, reason) == PollResult::Handled);
        assert(guest.snapshot().aEncounter == host.snapshot().aEncounter);
        assert(guest.snapshot().bEncounter == host.snapshot().bEncounter);
        assert(!guest.snapshot().battleActive);
    };

    assert(host.admitVerifiedEncounter(41, 501, PartyId::A, false));
    assert(!host.admitVerifiedEncounter(42, 501, PartyId::B, false));
    observe();
    assert(guest.snapshot().aEncounter.id == 41 && guest.snapshot().bEncounter.id == 0);
    assert(host.admitVerifiedEncounter(42, 502, PartyId::B, false));
    observe();
    assert(guest.snapshot().bEncounter.id == 42 && guest.snapshot().bEncounter.opponentId == 502 &&
           guest.snapshot().bEncounter.authority == PartyId::B);

    assert(!host.settleVerifiedEncounter(41, PartyId::B));
    assert(host.settleVerifiedEncounter(42, PartyId::B));
    assert(!host.settleVerifiedEncounter(42, PartyId::B));
    observe();
    assert(guest.snapshot().aEncounter.id == 41 && guest.snapshot().bEncounter.id == 0);

    Event moveA{EventKind::MoveCompany, PartyId::A, PartyId::A};
    moveA.x = 100;
    assert(!host.publishHostEvent(1, moveA, reason));
    Event moveB{EventKind::MoveCompany, PartyId::B, PartyId::B};
    moveB.x = 21;
    moveB.y = -7;
    assert(guest.sendEvent(1, moveB, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled); // ACK
    assert(guest.poll(1000, reason) == PollResult::Handled); // snapshot
    assert(guest.lastAcknowledgedRequest() == 1 && guest.snapshot().bx == 21 &&
           guest.snapshot().by == -7 && guest.snapshot().aEncounter.id == 41 &&
           guest.snapshot().bEncounter.id == 0);

    assert(host.settleVerifiedEncounter(41, PartyId::A));
    observe();
    assert(!guest.snapshot().hasScopedEncounter());

    assert(host.admitVerifiedEncounter(43, 503, PartyId::A, false));
    assert(!host.reinforceAtVerifiedBoundary(42, PartyId::B, bbcoop::session::CombatEdge::West));
    observe();
    assert(host.reinforceAtVerifiedBoundary(43, PartyId::B, bbcoop::session::CombatEdge::West));
    assert(!host.reinforceAtVerifiedBoundary(43, PartyId::B, bbcoop::session::CombatEdge::East));
    observe();
    assert(guest.snapshot().aEncounter.id == 43 && guest.snapshot().aEncounter.entry == 0 &&
           guest.snapshot().bEncounter.id == 43 && guest.snapshot().bEncounter.opponentId == 503 &&
           guest.snapshot().bEncounter.entry == 2 && guest.snapshot().bEncounter.edge == 4 &&
           guest.snapshot().bEncounter.authority == PartyId::A);
    assert(!host.withdrawVerifiedCompany(42, PartyId::A));
    assert(host.withdrawVerifiedCompany(43, PartyId::A));
    observe();
    assert(guest.snapshot().aEncounter.id == 0 && guest.snapshot().bEncounter.id == 43 &&
           guest.snapshot().bEncounter.authority == PartyId::B);
    assert(!host.settleVerifiedEncounter(43, PartyId::A));
    assert(host.reinforceAtVerifiedBoundary(43, PartyId::A, bbcoop::session::CombatEdge::East));
    observe();
    assert(guest.snapshot().aEncounter.id == 43 && guest.snapshot().aEncounter.entry == 2 &&
           guest.snapshot().aEncounter.edge == 2 && guest.snapshot().aEncounter.authority == PartyId::B &&
           guest.snapshot().bEncounter.authority == PartyId::B);
    assert(host.settleVerifiedEncounter(43, PartyId::B));
    observe();
    assert(!guest.snapshot().hasScopedEncounter());
    assert(host.admitVerifiedEncounter(44, 800, PartyId::B, false));
    const auto failedLaunch = host.admitVerifiedHostWorldEncounter(701);
    assert(failedLaunch && !host.abortUnstartedHostWorldEncounter(*failedLaunch, 702));
    assert(!host.abortUnstartedHostWorldEncounter(*failedLaunch + 1, 701));
    assert(host.snapshot().aEncounter.id == *failedLaunch && host.snapshot().bEncounter.id == 44);
    assert(host.abortUnstartedHostWorldEncounter(*failedLaunch, 701));
    assert(!host.abortUnstartedHostWorldEncounter(*failedLaunch, 701));
    observe();
    assert(guest.snapshot().aEncounter.id == 0 && guest.snapshot().bEncounter.id == 44);
    const auto launched = host.admitVerifiedHostWorldEncounter(703);
    assert(launched);
    const auto text = "SOW1;seed=" + std::to_string(host.snapshot().seed) +
        ";id=" + std::to_string(*launched) +
        ";npc=703;owner=party_A;end=retreat;calendar=1,2;pos=3,4;wallet=5,6,7,8;n=0";
    assert(host.hostSoloWitness(text).empty()); // reservation is not a started stock scene
    assert(launched && host.claimUnstartedHostWorldEncounter(*launched, 703));
    observe();
    assert(guest.snapshot().aEncounter.id == *launched && guest.snapshot().bEncounter.id == 44);
    assert(!host.abortUnstartedHostWorldEncounter(*launched, 703));
    assert(!host.completeClaimedHostWorldEncounter(*launched, 704));
    assert(!host.completeClaimedHostWorldEncounter(*launched + 1, 703));
    assert(host.snapshot().bEncounter.id == 44);
    assert(!host.completeClaimedHostWorldEncounter(*launched, 703)); // heartbeat policy not armed
    host.enablePeerWatch(std::chrono::seconds(30));
    assert(host.peerLink() == PeerLink::Live);
    assert(host.hostSoloWitness(text).size() == 64);
    assert(host.hostSoloWitness(text + ";f=1,2,3,4").empty());
    assert(host.completeClaimedHostWorldEncounter(*launched, 703));
    assert(host.hostSoloWitness(text).empty()); // retired scope cannot mint another receipt
    assert(!host.completeClaimedHostWorldEncounter(*launched, 703));
    assert(host.poll(0, reason) != PollResult::Error);
    for (unsigned pass = 0; pass < 5 && guest.snapshot().aEncounter != host.snapshot().aEncounter; ++pass)
        assert(guest.poll(100, reason) != PollResult::Error);
    assert(guest.snapshot().aEncounter.id == 0 && guest.snapshot().bEncounter.id == 44);
    assert(host.settleVerifiedEncounter(44, PartyId::B));
    const auto handoff = *launched + 1;
    assert(host.admitVerifiedEncounter(handoff, 705, PartyId::B, true));
    assert(!host.claimUnstartedHostWorldEncounter(handoff, 705));
    assert(!host.completeClaimedHostWorldEncounter(handoff, 705));
    assert(!host.withdrawVerifiedCompany(handoff + 1, PartyId::B));
    assert(host.withdrawVerifiedCompany(handoff, PartyId::B));
    assert(!host.withdrawVerifiedCompany(handoff, PartyId::B));
    assert(host.snapshot().aEncounter.id == handoff &&
           host.snapshot().aEncounter.authority == PartyId::A && host.snapshot().bEncounter.id == 0);
    assert(!host.abortUnstartedHostWorldEncounter(handoff, 705));
    assert(!host.completeClaimedHostWorldEncounter(handoff, 704));
    assert(host.admitVerifiedEncounter(handoff + 1, 706, PartyId::B, false));
    assert(host.completeClaimedHostWorldEncounter(handoff, 705));
    assert(!host.completeClaimedHostWorldEncounter(handoff, 705));
    assert(host.snapshot().aEncounter.id == 0 && host.snapshot().bEncounter.id == handoff + 1);
    assert(host.settleVerifiedEncounter(handoff + 1, PartyId::B));
    const auto defenseSnapshot = host.snapshot();
    const auto defenseSequence = host.snapshotSequence();
    assert(!host.admitVerifiedGuestDefense(0, defenseSequence, defenseSnapshot.bx, defenseSnapshot.by));
    assert(!host.admitVerifiedGuestDefense(707, defenseSequence + 1, defenseSnapshot.bx, defenseSnapshot.by));
    assert(!host.admitVerifiedGuestDefense(707, defenseSequence, defenseSnapshot.bx + 1, defenseSnapshot.by));
    const auto defenseBattle = host.admitVerifiedGuestDefense(707, defenseSequence, defenseSnapshot.bx, defenseSnapshot.by);
    assert(defenseBattle && !host.admitVerifiedGuestDefense(708, defenseSequence, defenseSnapshot.bx, defenseSnapshot.by));
    observe();
    assert(guest.snapshot().aEncounter.id == 0 && guest.snapshot().bEncounter.id == *defenseBattle &&
           guest.snapshot().bEncounter.opponentId == 707 && guest.snapshot().bEncounter.authority == PartyId::B);
    assert(!host.settleVerifiedEncounter(*defenseBattle, PartyId::A));
    assert(host.settleVerifiedEncounter(*defenseBattle, PartyId::B));
    std::cout << "BB_GUEST_DEFENSE_ADMISSION=PASS\n";
    std::cout << "BB_HOST_CONTINUATION_AFTER_GUEST_WITHDRAWAL=PASS\n";
    std::cout << "BB_HOST_UNSTARTED_WORLD_ENCOUNTER_ABORT=PASS\n";
    std::cout << "BB_SCOPED_ENCOUNTER_SNAPSHOTS=PASS\n";
    std::cout << "BB_SCOPED_REINFORCEMENT_NETWORK=PASS\n";
}

void checkGuestWorldEncounterIntent() {
    using bbcoop::session::WorldEncounterRequest;
    using bbcoop::session::decodeWorldEncounterRequest;
    using bbcoop::session::encodeWorldEncounterRequest;
    constexpr std::uint64_t seed = 28714;
    const std::string secret(32, 'w');
    HostSession host;
    GuestSession guest;
    std::string reason, unrelated;
    assert(host.open(0, seed, secret, false, reason));
    assert(guest.open(0, "127.0.0.1", host.port(), seed, secret, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled && guest.joined());
    assert(guest.poll(1000, reason) == PollResult::Handled);
    host.enableWorldEncounterInbox();
    assert(!host.admitVerifiedHostWorldEncounter(0));
    assert(!host.admitVerifiedHostWorldEncounter(2147483648u));
    assert(host.admitVerifiedHostWorldEncounter(701) == 1);
    assert(!host.admitVerifiedHostWorldEncounter(702)); // cannot change fights while active
    assert(host.snapshot().bEncounter.id == 0); // does not enlist the guest
    assert(host.poll(0, reason) == PollResult::NoPacket);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    const WorldEncounterRequest q{guest.snapshotSequence(), 701, -123, 0, 1, 1};
    const auto text = encodeWorldEncounterRequest(seed,q);
    WorldEncounterRequest observed{};
    assert(decodeWorldEncounterRequest(text, seed, observed) && observed == q);
    assert(!decodeWorldEncounterRequest(text, seed + 1, observed));
    assert(!decodeWorldEncounterRequest(text + ";company=party_A", seed, observed));
    auto altered = text;
    altered.replace(altered.find(";x="), 7, ";x=-0");
    assert(!decodeWorldEncounterRequest(altered, seed, observed));
    assert(!decodeWorldEncounterRequest("WQ1;seed=28714;rev=1;opponent=0;x=0;y=0;join=0;nonce=1", seed, observed));
    assert(!decodeWorldEncounterRequest("WQ1;seed=28714;rev=01;opponent=701;x=0;y=0;join=0;nonce=1", seed, observed));
    assert(!decodeWorldEncounterRequest("WQ1;seed=28714;rev=1;opponent=701;x=1000000;y=0;join=0;nonce=1", seed, observed));
    auto stale = q;
    --stale.observedSnapshot;
    assert(!guest.publishGuestWorldEncounter(stale, reason));
    assert(guest.publishGuestWorldEncounter(q, reason));
    const auto sync = [&](std::uint64_t revision) {
        for (int i = 0; i < 120; ++i) {
            assert(guest.poll(10, reason) != PollResult::Error);
            assert(host.poll(10, reason) != PollResult::Error);
            if (guest.guestTacticalAckedRevision() == revision) return true;
        }
        return false;
    };
    assert(sync(1));
    assert(!host.takeGuestTactical(unrelated) && !host.takeGuestRetreat(unrelated));
    assert(host.takeGuestWorldEncounter(observed) && observed == q);
    assert(!host.admitVerifiedGuestWorldEncounter(q, false)); // join is not a new battle
    assert(!host.takeGuestWorldEncounter(observed));
    assert(guest.publishGuestWorldEncounter(q, reason));
    assert(!host.takeGuestWorldEncounter(observed));
    // Delivery cannot start a fight or admit an actor until the host verifies
    // live game evidence independently.
    assert(host.snapshot().aEncounter.id == 1 && host.snapshot().bEncounter.id == 0);
    auto newFight = q;
    newFight.opponent = 702;
    newFight.joinEncounter = 0;
    newFight.nonce = 2;
    assert(guest.publishGuestWorldEncounter(newFight, reason) && sync(2));
    assert(host.takeGuestWorldEncounter(observed) && observed == newFight);
    assert(host.snapshot().bEncounter.id == 0); // still only a proposal
    assert(!host.admitVerifiedGuestWorldEncounter(q, false)); // superseded intent
    auto changed = newFight;
    changed.opponent = 703;
    assert(!host.admitVerifiedGuestWorldEncounter(changed, false)); // cannot switch target
    assert(!host.dismissGuestWorldEncounter(changed));
    assert(!host.admitVerifiedGuestWorldEncounter(newFight, true)); // A is already in a fight
    assert(host.snapshot().bEncounter.id == 0);
    newFight.nonce = 3;
    assert(guest.publishGuestWorldEncounter(newFight, reason) && sync(3));
    assert(host.takeGuestWorldEncounter(observed) && observed == newFight);
    assert(host.admitVerifiedGuestWorldEncounter(newFight, false) == 2);
    assert(!host.admitVerifiedGuestWorldEncounter(newFight, false)); // one use
    assert(host.snapshot().bEncounter.id == 2 && host.snapshot().bEncounter.opponentId == 702);
    assert(host.poll(0, reason) == PollResult::NoPacket);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    newFight.observedSnapshot = guest.snapshotSequence();
    newFight.nonce = 3;
    assert(!guest.publishGuestWorldEncounter(newFight, reason));
    assert(host.settleVerifiedEncounter(2, PartyId::B));
    assert(host.poll(0, reason) == PollResult::NoPacket);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    auto join = q;
    join.observedSnapshot = guest.snapshotSequence();
    join.nonce = 4;
    join.opponent = 702; // wrong opponent for the supplied battle ID
    assert(guest.publishGuestWorldEncounter(join, reason) && sync(4));
    assert(host.takeGuestWorldEncounter(observed) && observed == join);
    assert(!host.admitVerifiedGuestReinforcement(join, bbcoop::session::CombatEdge::West));
    assert(host.snapshot().bEncounter.id == 0);
    join.opponent = 701;
    join.nonce = 5;
    assert(guest.publishGuestWorldEncounter(join, reason) && sync(5));
    assert(host.takeGuestWorldEncounter(observed) && observed == join);
    assert(host.admitVerifiedGuestReinforcement(join, bbcoop::session::CombatEdge::East));
    assert(!host.admitVerifiedGuestReinforcement(join, bbcoop::session::CombatEdge::West));
    assert(host.snapshot().aEncounter.id == 1 && host.snapshot().bEncounter.id == 1 &&
           host.snapshot().bEncounter.entry == 2 && host.snapshot().bEncounter.edge == 2);
    std::cout << "BB_GUEST_WORLD_REINFORCEMENT_INTENT=PASS\n";
    std::cout << "BB_GUEST_WORLD_ENCOUNTER_INTENT=PASS\n";
}

void checkScopedGuestVictory() {
    using bbcoop::session::ScopedVictory;
    using bbcoop::session::decodeScopedVictory;
    using bbcoop::session::encodeScopedVictory;
    constexpr std::uint64_t seed = 58821;
    const std::string secret(32, 'z');
    HostSession host;
    GuestSession guest;
    std::string reason, unrelated;
    assert(host.open(0, seed, secret, false, reason));
    assert(guest.open(0, "127.0.0.1", host.port(), seed, secret, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled && guest.joined());
    assert(guest.poll(1000, reason) == PollResult::Handled);
    host.enableScopedVictoryInbox();
    assert(host.admitVerifiedEncounter(81, 801, PartyId::A, false));
    assert(host.admitVerifiedEncounter(82, 802, PartyId::B, false));
    assert(host.poll(0, reason) == PollResult::NoPacket);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    ScopedVictory win{82, 802, 4, 5029, 1}, received{};
    const auto wire = encodeScopedVictory(seed, win);
    assert(decodeScopedVictory(wire, seed, received) && received == win);
    assert(!decodeScopedVictory(wire + ";kind=withdrawal", seed, received));
    assert(!decodeScopedVictory(wire, seed + 1, received));
    auto altered = win;
    altered.rosterDigest = 65521;
    assert(!guest.publishGuestScopedVictory(altered, reason));
    altered = win;
    altered.encounter = 81;
    altered.opponent = 801;
    assert(!guest.publishGuestScopedVictory(altered, reason));
    altered = win;
    altered.opponent = 801;
    assert(!guest.publishGuestScopedVictory(altered, reason));
    assert(guest.publishGuestScopedVictory(win, reason));
    for (int i = 0; guest.guestTacticalAckedRevision() == 0 && i < 120; ++i) {
        assert(guest.poll(10, reason) != PollResult::Error);
        assert(host.poll(10, reason) != PollResult::Error);
    }
    assert(guest.guestTacticalAckedRevision() == 1);
    assert(!host.takeGuestTactical(unrelated) && !host.takeGuestRetreat(unrelated));
    assert(host.takeGuestScopedVictory(received) && received == win);
    assert(!host.takeGuestScopedVictory(received));
    altered = win;
    ++altered.rosterDigest;
    assert(!host.settleVerifiedGuestVictory(altered));
    assert(host.snapshot().aEncounter.id == 81 && host.snapshot().bEncounter.id == 82);
    const auto sendScopedRetreat = [&](std::uint64_t battle, unsigned nonce, bool accepted) {
        const auto next = guest.guestTacticalAckedRevision() + 1;
        const auto retreat = std::string("TA1;seed=") + std::to_string(seed) +
            ";battle=" + std::to_string(battle) + ";epoch=4;company=party_B;slot=1;nonce=" +
            std::to_string(nonce) + ";kind=retreat-edge;x=0;y=2;edge=west";
        assert(guest.publishGuestTactical(retreat, reason));
        for (int i = 0; guest.guestTacticalAckedRevision() < next && i < 120; ++i) {
            assert(host.poll(10, reason) != PollResult::Error);
            assert(guest.poll(10, reason) != PollResult::Error);
        }
        assert(guest.guestTacticalAckedRevision() == next);
        assert(!host.takeGuestTactical(unrelated));
        assert(host.takeGuestRetreat(unrelated) == accepted);
        if (accepted) assert(unrelated == retreat);
        assert(!host.takeGuestRetreat(unrelated));
    };
    host.enableRetreatInbox();
    assert(!host.snapshot().sharedScopedEncounter());
    assert(!guest.publishGuestTactical("TA1;seed=58821;battle=82;epoch=4;company=party_B;slot=1;"
        "nonce=41;kind=retreat-edge;x=0;y=2;edge=west", reason)); // Separate battles.
    assert(host.settleVerifiedGuestVictory(win));
    assert(!host.settleVerifiedGuestVictory(win)); // one result, no global mutation
    assert(host.poll(0, reason) == PollResult::NoPacket);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(guest.snapshot().aEncounter.id == 81 && guest.snapshot().bEncounter.id == 0);
    assert(!guest.publishGuestScopedVictory(win, reason));

    assert(host.settleVerifiedEncounter(81, PartyId::A));
    assert(host.admitVerifiedEncounter(83, 803, PartyId::A, true)); // B reinforces, A still leads
    assert(host.poll(0, reason) == PollResult::NoPacket);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(!guest.publishGuestScopedVictory(ScopedVictory{83, 803, 1, 50, 2}, reason));
    assert(host.snapshot().sharedScopedEncounter());
    sendScopedRetreat(82, 42, false); // Authenticated, but no longer the current encounter.
    sendScopedRetreat(83, 43, true);
    assert(host.snapshot().aEncounter.id == 83 && host.snapshot().bEncounter.id == 83);
    host.enablePeerWatch(std::chrono::seconds(30));
    guest.enablePeerWatch(std::chrono::seconds(30));
    assert(host.peerLink() == PeerLink::Live);
    assert(!host.armScopedBandage(0));
    assert(!host.armScopedBandage(82));
    assert(host.armScopedBandage(83));
    const auto bandage = std::string("TA1;seed=58821;battle=83;epoch=4;company=party_B;slot=1;nonce=49;kind=bandage");
    assert(!guest.publishGuestTactical(bandage + ";x=0;y=256", reason));
    assert(!guest.publishGuestTactical(bandage + ";x=00;y=0", reason));
    assert(!guest.publishGuestTactical(bandage + ";x=0;y=0;bag=0", reason));
    assert(!guest.publishGuestTactical(
        "TA1;seed=58821;battle=82;epoch=4;company=party_B;slot=1;nonce=49;kind=bandage;x=0;y=0", reason));
    const auto nextBandage = guest.guestTacticalAckedRevision() + 1;
    assert(guest.publishGuestTactical(bandage + ";x=0;y=0", reason));
    for (int i = 0; i < 140 && guest.guestTacticalAckedRevision() != nextBandage; ++i) {
        assert(host.poll(10, reason) != PollResult::Error);
        assert(guest.poll(10, reason) != PollResult::Error);
    }
    assert(guest.guestTacticalAckedRevision() == nextBandage);
    std::string gotBandage;
    assert(host.takeGuestTactical(gotBandage) && gotBandage == bandage + ";x=0;y=0");
    assert(!host.takeGuestTactical(gotBandage));
    assert(!host.armScopedExtendedStances(82));
    const auto rip = std::string("TA1;seed=58821;battle=83;epoch=4;company=party_B;slot=1;nonce=52;kind=stance;skill=actives.riposte;ap=9;fat=0");
    assert(!guest.publishGuestTactical(rip + ";x=0", reason));
    assert(!guest.publishGuestTactical(
        "TA1;seed=58821;battle=82;epoch=4;company=party_B;slot=1;nonce=52;kind=stance;skill=actives.riposte;ap=9;fat=0", reason));
    auto nextStance = guest.guestTacticalAckedRevision() + 1;
    assert(guest.publishGuestTactical(rip, reason));
    bool deniedWithoutConsumer = false;
    for (int i = 0; i < 140; ++i) {
        const auto hostPoll = host.poll(10, reason);
        if (hostPoll == PollResult::Error) {
            assert(reason == "equipment action requires an active armed shared encounter");
            deniedWithoutConsumer = true;
            break;
        }
        assert(guest.poll(10, reason) != PollResult::Error);
    }
    assert(deniedWithoutConsumer && guest.guestTacticalAckedRevision() + 1 == nextStance);
    std::string gotStance;
    assert(!host.takeGuestTactical(gotStance));
    assert(host.armScopedExtendedStances(83));
    for (int i = 0; i < 140 && guest.guestTacticalAckedRevision() != nextStance; ++i) {
        assert(host.poll(10, reason) != PollResult::Error);
        assert(guest.poll(10, reason) != PollResult::Error);
    }
    assert(guest.guestTacticalAckedRevision() == nextStance);
    assert(host.takeGuestTactical(gotStance) && gotStance == rip);
    const auto tough = std::string("TA1;seed=58821;battle=83;epoch=8;company=party_B;slot=2;nonce=59;kind=stance;skill=actives.indomitable;ap=9;fat=0");
    assert(guest.publishGuestTactical(tough, reason));
    for (++nextStance; guest.guestTacticalAckedRevision() != nextStance;) {
        const auto stop = std::chrono::steady_clock::now() + std::chrono::seconds(3);
        do {
            assert(host.poll(10, reason) != PollResult::Error);
            assert(guest.poll(10, reason) != PollResult::Error);
        } while (guest.guestTacticalAckedRevision() != nextStance && std::chrono::steady_clock::now() < stop);
        break;
    }
    assert(guest.guestTacticalAckedRevision() == nextStance);
    assert(host.takeGuestTactical(gotStance) && gotStance == tough);
    assert(!host.takeGuestTactical(gotStance));
    const auto escapeOrder = std::string(
        "TA1;seed=58821;battle=83;epoch=9;company=party_B;slot=2;nonce=61;kind=stance;skill=actives.break_free;ap=9;fat=15");
    assert(!guest.publishGuestTactical(escapeOrder + ";slot=1", reason));
    auto wrongScope = escapeOrder;
    wrongScope.replace(wrongScope.find("battle=83"), 9, "battle=82");
    assert(!guest.publishGuestTactical(wrongScope, reason));
#ifdef BBCOOP_PLAYER_ESCAPE_PILOT
    const auto escapeSeq = guest.guestTacticalAckedRevision() + 1;
    assert(guest.publishGuestTactical(escapeOrder, reason));
    for (int i = 0; i < 140 && guest.guestTacticalAckedRevision() != escapeSeq; ++i) {
        assert(host.poll(10, reason) != PollResult::Error);
        assert(guest.poll(10, reason) != PollResult::Error);
    }
    assert(guest.guestTacticalAckedRevision() == escapeSeq);
    assert(host.takeGuestTactical(gotStance) && gotStance == escapeOrder);
    assert(!host.takeGuestTactical(gotStance));
    std::cout << "BB_SCOPED_PLAYER_BREAK_FREE_INBOX=PASS\n";
#else
    assert(!guest.publishGuestTactical(escapeOrder, reason));
    std::cout << "BB_SCOPED_PLAYER_BREAK_FREE_RELEASE_DISABLED=PASS\n";
#endif
    const auto footworkHead = std::string(
        "TA1;seed=58821;battle=83;epoch=9;company=party_B;slot=2;nonce=63;kind=footwork");
    const auto validFootwork = footworkHead + ";x=10;y=9;ap=9;fat=15";
    assert(!guest.publishGuestTactical(footworkHead + ";x=256;y=9;ap=9;fat=15", reason));
    assert(!guest.publishGuestTactical(footworkHead + ";x=10;y=9;ap=0;fat=15", reason));
    assert(!guest.publishGuestTactical(validFootwork + ";x=5", reason));
    auto foreignFootwork = validFootwork;
    foreignFootwork.replace(foreignFootwork.find("battle=83"), 9, "battle=82");
    assert(!guest.publishGuestTactical(foreignFootwork, reason));
#ifdef BBCOOP_GUEST_FOOTWORK_PILOT
    const auto footworkSeq = guest.guestTacticalAckedRevision() + 1;
    assert(guest.publishGuestTactical(validFootwork, reason));
    for (int i = 0; i < 140 && guest.guestTacticalAckedRevision() != footworkSeq; ++i) {
        assert(host.poll(10, reason) != PollResult::Error);
        assert(guest.poll(10, reason) != PollResult::Error);
    }
    assert(guest.guestTacticalAckedRevision() == footworkSeq);
    assert(host.takeGuestTactical(gotStance) && gotStance == validFootwork);
    assert(!host.takeGuestTactical(gotStance));
    std::cout << "BB_SCOPED_GUEST_FOOTWORK_INBOX=PASS\n";
#else
    assert(!guest.publishGuestTactical(validFootwork, reason));
    std::cout << "BB_SCOPED_GUEST_FOOTWORK_RELEASE_DISABLED=PASS\n";
#endif
    const auto abilityHead = std::string("TA1;seed=58821;battle=83;epoch=9;company=party_B;slot=2;nonce=");
    const auto publishAbility = [&](const std::string& command) {
        auto wrongEncounter = command;
        wrongEncounter.replace(wrongEncounter.find("battle=83"), 9, "battle=82");
        assert(!guest.publishGuestTactical(wrongEncounter, reason));
        assert(!guest.publishGuestTactical(command + ";skill=actives.impale", reason));
#ifdef BBCOOP_GUEST_STOCK_ABILITY_PILOT
        const auto ack = guest.guestTacticalAckedRevision() + 1;
        assert(guest.publishGuestTactical(command, reason));
        for (int i = 0; i < 140 && guest.guestTacticalAckedRevision() != ack; ++i) {
            assert(host.poll(10, reason) != PollResult::Error);
            assert(guest.poll(10, reason) != PollResult::Error);
        }
        assert(guest.guestTacticalAckedRevision() == ack);
        assert(host.takeGuestTactical(gotStance) && gotStance == command);
        assert(!host.takeGuestTactical(gotStance));
#else
        assert(!guest.publishGuestTactical(command, reason));
#endif
    };
    publishAbility(abilityHead + "110;kind=stance;skill=actives.adrenaline;ap=9;fat=0");
    unsigned int nextAbility = 111;
    for (const auto* id : {"puncture", "hammer", "crush_armor", "impale", "strike", "prong",
                          "flail", "lash", "batter", "demolish_armor", "crumble", "deathblow",
                          "cleave", "overhead_strike", "pound", "cudgel", "disarm", "repel"}) {
        const auto claim = abilityHead + std::to_string(nextAbility++) + ";kind=attack;skill=actives." + id;
        assert(!guest.publishGuestTactical(claim + ";x=256;y=5;hp=50;ap=9;fat=0", reason));
        publishAbility(claim + ";x=7;y=5;hp=3800;ap=9;fat=0");
    }
    assert(!guest.publishGuestTactical(
        abilityHead + "129;kind=attack;skill=actives.round_swing;x=7;y=5;hp=50;ap=9;fat=0", reason));
    assert(!guest.publishGuestTactical(
        abilityHead + "130;kind=attack;skill=actives.cleave_unreviewed;x=7;y=5;hp=50;ap=9;fat=0", reason));
    unsigned int areaNonce = 131;
    for (const auto* id : {"split_axe", "round_swing", "shatter", "swing", "split", "thresh", "reap"}) {
        const auto claim = abilityHead + std::to_string(areaNonce++) + ";kind=area;skill=actives." + id;
        assert(!guest.publishGuestTactical(claim + ";x=256;y=5;ap=9;fat=0", reason));
        assert(!guest.publishGuestTactical(claim + ";x=7;y=5;ap=9;fat=0;hp=50", reason));
        publishAbility(claim + ";x=7;y=5;ap=9;fat=0");
    }
    assert(!guest.publishGuestTactical(
        abilityHead + "138;kind=area;skill=actives.shatter_unreviewed;x=7;y=5;ap=9;fat=0", reason));
    unsigned int bowNonce = 141;
    for (const auto* id : {"quick_shot", "aimed_shot"}) {
        const auto claim = abilityHead + std::to_string(bowNonce++) + ";kind=attack;skill=actives." + id;
        assert(!guest.publishGuestTactical(claim + ";x=7;y=5;hp=50;ap=9;fat=0", reason));
        assert(!guest.publishGuestTactical(claim + ";x=7;y=5;hp=50;ap=9;fat=0;arrows=0", reason));
        assert(!guest.publishGuestTactical(claim + ";x=7;y=5;hp=50;ap=9;fat=0;arrows=101", reason));
        publishAbility(claim + ";x=7;y=5;hp=50;ap=9;fat=0;arrows=5");
    }
    unsigned int throwNonce = 151;
    for (const auto* id : {"throw_axe", "throw_javelin", "throw_balls"}) {
        const auto claim = abilityHead + std::to_string(throwNonce++) + ";kind=attack;skill=actives." + id;
        const auto action = claim + ";x=7;y=5;hp=50;ap=9;fat=0";
        assert(!guest.publishGuestTactical(action, reason));
        assert(!guest.publishGuestTactical(action + ";throwAmmo=1", reason));
        assert(!guest.publishGuestTactical(action + ";throwAmmo=101", reason));
        assert(!guest.publishGuestTactical(action + ";throwAmmo=02", reason));
        assert(!guest.publishGuestTactical(action + ";throwAmmo=2;throwAmmo=2", reason));
        publishAbility(action + ";throwAmmo=2");
    }
    assert(!guest.publishGuestTactical(
        abilityHead + "159;kind=attack;skill=actives.throw_spear;x=7;y=5;hp=50;ap=9;fat=0;throwAmmo=2", reason));
    const auto drum = abilityHead + "154;kind=stance;skill=actives.drums_of_war";
    assert(!guest.publishGuestTactical(drum + ";ap=21;fat=0", reason));
    assert(!guest.publishGuestTactical(drum + ";ap=9;fat=301", reason));
    assert(!guest.publishGuestTactical(drum + ";ap=9;fat=0;target=7", reason));
    assert(!guest.publishGuestTactical(drum + "_unreviewed;ap=9;fat=0", reason));
    publishAbility(drum + ";ap=9;fat=0");
    const auto stake = abilityHead + "155;kind=attack;skill=actives.shoot_stake";
    assert(!guest.publishGuestTactical(stake + ";x=7;y=5;hp=50;ap=9;fat=0", reason));
    assert(!guest.publishGuestTactical(stake + ";x=7;y=5;hp=50;ap=9;fat=0;ammo=0", reason));
    assert(!guest.publishGuestTactical(stake + ";x=7;y=5;hp=50;ap=9;fat=0;ammo=101", reason));
    assert(!guest.publishGuestTactical(stake + ";x=7;y=5;hp=50;ap=9;fat=0;arrows=3", reason));
    publishAbility(stake + ";x=7;y=5;hp=50;ap=9;fat=0;ammo=3");
    const auto handgonne = abilityHead + "156;kind=attack;skill=actives.fire_handgonne";
    assert(!guest.publishGuestTactical(handgonne + ";x=7;y=5;hp=50;ap=9;fat=0", reason));
    assert(!guest.publishGuestTactical(handgonne + ";x=7;y=5;hp=50;ap=9;fat=0;ammo=0", reason));
    publishAbility(handgonne + ";x=7;y=5;hp=50;ap=9;fat=0;ammo=3");
    const auto lightbringer = abilityHead + "157;kind=attack;skill=actives.slash_lightning";
    assert(!guest.publishGuestTactical(lightbringer + ";x=7;y=5;hp=50;ap=9;fat=0;damage=20", reason));
    publishAbility(lightbringer + ";x=7;y=5;hp=50;ap=9;fat=0");
    unsigned int directNonce = 158;
    for (const auto* id : {"gash", "smite", "split_man", "decapitate", "hail", "cascade", "hook", "knock_over", "strike_down", "rupture", "whip", "knock_out", "sling_stone", "throw_spear", "lunge", "ignite_firelance"}) {
        const auto claim = abilityHead + std::to_string(directNonce++) + ";kind=attack;skill=actives." + id;
        assert(!guest.publishGuestTactical(claim + "_unreviewed;x=7;y=5;hp=50;ap=9;fat=0", reason));
        assert(!guest.publishGuestTactical(claim + ";x=7;y=5;hp=50;ap=9;fat=0;injury=1", reason));
        publishAbility(claim + ";x=7;y=5;hp=50;ap=9;fat=0");
    }
#ifdef BBCOOP_GUEST_STOCK_ABILITY_PILOT
    std::cout << "BB_SCOPED_GUEST_GASH_SMITE_TRANSPORT=PASS\n";
#else
    std::cout << "BB_SCOPED_GUEST_GASH_SMITE_RELEASE_DISABLED=PASS\n";
#endif
#ifdef BBCOOP_GUEST_STOCK_ABILITY_PILOT
    std::cout << "BB_SCOPED_GUEST_STOCK_ABILITY_INBOX=PASS\n";
#else
    std::cout << "BB_SCOPED_GUEST_STOCK_ABILITY_RELEASE_DISABLED=PASS\n";
#endif
    assert(!host.armScopedThrowNet(82));
    const auto net = std::string("TA1;seed=58821;battle=83;epoch=9;company=party_B;slot=2;nonce=62;kind=throw-net");
    assert(!guest.publishGuestTactical(net + ";x=256;y=0;ap=9;fat=0", reason));
    assert(!guest.publishGuestTactical(net + ";x=0;y=0;ap=9;fat=0;extra=1", reason));
    assert(!guest.publishGuestTactical(net + ";x=0;y=0;ap=21;fat=0", reason));
    assert(!guest.publishGuestTactical(
        "TA1;seed=58821;battle=82;epoch=9;company=party_B;slot=2;nonce=62;kind=throw-net;x=0;y=0;ap=9;fat=0", reason));
    const auto nextNet = guest.guestTacticalAckedRevision() + 1;
    const auto validNet = net + ";x=0;y=0;ap=9;fat=0";
    assert(guest.publishGuestTactical(validNet, reason));
    bool deniedNetBeforeArm = false;
    for (int i = 0; i < 140; ++i) {
        const auto r = host.poll(10, reason);
        if (r == PollResult::Error) {
            assert(reason == "equipment action requires an active armed shared encounter");
            deniedNetBeforeArm = true;
            break;
        }
        assert(guest.poll(10, reason) != PollResult::Error);
    }
    std::string takenNet;
    assert(deniedNetBeforeArm && !host.takeGuestTactical(takenNet));
    assert(host.armScopedThrowNet(83));
    for (int i = 0; guest.guestTacticalAckedRevision() != nextNet && i < 140; ++i) {
        assert(host.poll(10, reason) != PollResult::Error);
        assert(guest.poll(10, reason) != PollResult::Error);
    }
    assert(guest.guestTacticalAckedRevision() == nextNet);
    assert(host.takeGuestTactical(takenNet) && takenNet == validNet);
    assert(!host.takeGuestTactical(takenNet));
    std::cout << "BB_SCOPED_THROW_NET_INBOX=PASS\n";

    std::cout << "BB_SCOPED_EXTENDED_STANCE_INBOX=PASS\n";
    std::cout << "BB_SCOPED_BANDAGE_INBOX=PASS\n";
    std::cout << "BB_SCOPED_RETREAT_INBOX=PASS\n";
    std::cout << "BB_SCOPED_GUEST_VICTORY=PASS\n";
}

void checkVisibleHostileMapNetwork() {
    constexpr std::uint64_t seed = 17931;
    std::string reason;
    const std::string secret(32, 'm');
    HostSession host;
    GuestSession guest;
    assert(host.open(0, seed, secret, false, reason));
    assert(guest.open(0, "127.0.0.1", host.port(), seed, secret, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled && guest.joined());
    assert(guest.poll(1000, reason) == PollResult::Handled);
    const std::string npc = "N1;seq=1;seed=17931;count=0";
    const std::string view1 = "HM1;seq=1;seed=17931;count=1;701,9,-4,1";
    const std::string view2 = "HM1;seq=2;seed=17931;count=1;701,10,-4,1";
    const std::string view3 = "HM1;seq=3;seed=17931;count=1;701,11,-4,1";
    assert(host.publishWorldData(WorldDataKind::Npc, npc, reason));
    assert(host.publishWorldData(WorldDataKind::HostileMap, view1, reason));
    assert(guest.publishGuestRoster("RM1|party_B|17931|1|0\n", reason));
    const auto drain = [&](std::uint64_t revision) {
        for (int i = 0; i < 140; ++i) {
            assert(host.poll(10, reason) != PollResult::Error);
            assert(guest.poll(10, reason) != PollResult::Error);
            if (host.worldDataAckedRevision(WorldDataKind::HostileMap) == revision &&
                host.worldDataAckedRevision(WorldDataKind::Npc) == 1 &&
                guest.guestRosterAckedRevision() == 1) return true;
        }
        return false;
    };
    assert(drain(1));
    assert(guest.worldData(WorldDataKind::HostileMap).text == view1);
    assert(guest.worldData(WorldDataKind::Npc).text == npc);
    const auto stable = host.checkpointTransportStamp();
    assert(stable && guest.checkpointTransportStamp() == stable);
    assert(host.publishWorldData(WorldDataKind::HostileMap, view2, reason));
    assert(host.publishWorldData(WorldDataKind::HostileMap, view3, reason));
    assert(host.checkpointTransportStamp() == stable); // volatile markers aren't saved state
    assert(drain(3));
    assert(guest.worldData(WorldDataKind::HostileMap).revision == 3 &&
           guest.worldData(WorldDataKind::HostileMap).text == view3);
    assert(guest.worldData(WorldDataKind::Npc).revision == 1 && guest.checkpointTransportStamp() == stable);
    std::cout << "BB_VISIBLE_HOSTILE_MAP_NETWORK=PASS\n";
}

void checkGuestRetreatDelivery() {
    constexpr std::uint64_t seed = 12123;
    const std::string fixtureSecret(32, 'r');
    std::string reason, result;
    HostSession host;
    GuestSession guest;
    assert(host.open(0, seed, fixtureSecret, false, reason));
    assert(guest.open(0, "127.0.0.1", host.port(), seed, fixtureSecret, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled && guest.joined());
    assert(guest.poll(1000, reason) == PollResult::Handled);
    const std::string prefix = "TA1;seed=12123;battle=309002;epoch=4;company=party_B;slot=1;nonce=";
    const auto request = prefix + "1;kind=retreat-edge;x=0;y=2;edge=west";
    assert(!guest.publishGuestTactical(request, reason)); // world map, not a battle
    host.enableRetreatInbox();
    const Event start{EventKind::BeginBattle, PartyId::A, PartyId::A};
    assert(host.publishHostEvent(1, start, reason));
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(guest.snapshot().battleActive);
    assert(!guest.publishGuestTactical(prefix + "01;kind=retreat-edge;x=0;y=2;edge=west", reason));
    assert(!guest.publishGuestTactical(prefix + "1;kind=retreat-edge;x=256;y=2;edge=west", reason));
    assert(!guest.publishGuestTactical(prefix + "1;kind=retreat-edge;x=0;y=2;edge=centre", reason));
    assert(!guest.publishGuestTactical(request + ";extra=1", reason));
    assert(guest.publishGuestTactical(request, reason));
    const auto sync = [&](std::uint64_t revision) {
        for (int attempts = 0; attempts < 120; ++attempts) {
            assert(guest.poll(10, reason) != PollResult::Error);
            assert(host.poll(10, reason) != PollResult::Error);
            if (guest.guestTacticalAckedRevision() == revision) return true;
        }
        return false;
    };
    assert(sync(1));
    assert(!host.takeGuestTactical(result)); // an attack consumer must not swallow a retreat
    assert(host.takeGuestRetreat(result) && result == request);
    assert(!host.takeGuestRetreat(result));
    assert(guest.publishGuestTactical(request, reason));
    assert(!host.takeGuestRetreat(result)); // identical retry does not schedule another retreat
    const auto next = prefix + "2;kind=end-turn";
    assert(guest.publishGuestTactical(next, reason));
    assert(sync(2));
    assert(!host.takeGuestRetreat(result));
    assert(host.takeGuestTactical(result) && result == next);
    const std::string hit = prefix + "3;kind=attack;skill=actives.chop;x=6;y=7;hp=45;ap=7;fat=1";
    assert(!guest.publishGuestTactical(hit + ";extra=1", reason));
    assert(!guest.publishGuestTactical(prefix + "3;kind=attack;skill=actives.chop_extra;x=6;y=7;hp=45;ap=7;fat=1", reason));
    assert(guest.publishGuestTactical(hit, reason));
    assert(sync(3));
    assert(host.takeGuestTactical(result) && result == hit);
    std::cout << "BB_GUEST_RETREAT_DELIVERY=PASS\n";
}

void checkApplicationLane() {
    const auto now = ApplicationLane::Clock::now();
    ApplicationLane hostLane(ApplicationSide::Host), guestLane(ApplicationSide::Guest);
    const auto market = ApplicationChannel::Market;
    const auto trophies = ApplicationChannel::Trophies;
    const auto contracts = ApplicationChannel::Contracts;
    const auto solo = ApplicationChannel::SoloOutcomes;
    const auto calendar = ApplicationChannel::WorldCalendar;
    const auto nomination = ApplicationChannel::GuestNeutralNomination;
    const auto defense = ApplicationChannel::GuestDefenseMetadata;
    const std::string defenseMeta = "GD1;seed=40;roster=3;world=21;at=122,-4;min=3;max=12";
    assert(!hostLane.publish(defense, defenseMeta));
    assert(!guestLane.publish(defense, "GD1;"));
    assert(!guestLane.publish(defense, "GD1;" + std::string(139, 'X')));
    assert(guestLane.publish(defense, defenseMeta) == 1);
    auto defenseFrame = guestLane.due(defense, now);
    assert(defenseFrame && !guestLane.receive(*defenseFrame));
    auto defenseAck = hostLane.receive(*defenseFrame);
    assert(defenseAck && guestLane.acknowledge(*defenseAck));
    assert(hostLane.take(defense) == defenseMeta && !hostLane.take(nomination));
    const std::string defensiveField = "GF1;seed=40;ticket=1;rm=3;world=21;npc=7;at=122,-4;terrain=8;night=0;HT1;opponent=7;troops=3,0,2,bandit";
    const auto defensiveReceipt = "GR1" + defensiveField.substr(3);
    assert(!guestLane.publish(defense, defensiveField) && !hostLane.publish(defense, defensiveReceipt));
    assert(hostLane.publish(defense, defensiveField) == 1);
    auto fieldFrame = hostLane.due(defense, now);
    assert(fieldFrame);
    auto fieldAck = guestLane.receive(*fieldFrame);
    assert(fieldAck && hostLane.acknowledge(*fieldAck) && guestLane.take(defense) == defensiveField);
    assert(guestLane.publish(defense, defensiveReceipt) == 2);
    auto receiptFrame = guestLane.due(defense, now);
    assert(receiptFrame);
    auto receiptAck = hostLane.receive(*receiptFrame);
    assert(receiptAck && guestLane.acknowledge(*receiptAck) && hostLane.take(defense) == defensiveReceipt);
    assert(hostLane.quiet() && guestLane.quiet());
    std::cout << "BB_GUEST_DEFENSE_METADATA_LANE=PASS\n";
    const std::string intent = "GN1;seed=40;seq=1;id=7;x=122;y=-4;family=4";
    const std::string offer = "GO1;seed=40;serial=1;id=7;seq=1";
    const std::string vote = "GV1;seed=40;serial=1;id=7;yes=1";
    assert(!hostLane.publish(nomination, intent));
    assert(!hostLane.publish(nomination, vote));
    assert(!guestLane.publish(nomination, offer));
    const std::string admission = "GA1;seed=40;serial=1;id=7;seq=1;rm=3;enc=21";
    assert(!guestLane.publish(nomination, admission));
    assert(!hostLane.publish(nomination, "GO1;"));
    assert(!hostLane.publish(nomination, "GO1;" + std::string(125, 'X')));
    assert(!guestLane.publish(nomination, "GV1;" + std::string(125, 'X')));
    // Receiver rejects a well-formed transport frame bearing the wrong document type.
    assert(hostLane.publish(nomination, offer) == 1);
    auto wrongDocument = hostLane.due(nomination, now);
    assert(wrongDocument);
    wrongDocument->payload[3] = 'V';
    assert(!guestLane.receive(*wrongDocument));
    const auto hostOffer = hostLane.due(nomination, now);
    assert(hostOffer);
    const auto hostOfferAck = guestLane.receive(*hostOffer);
    assert(hostOfferAck && hostLane.acknowledge(*hostOfferAck));
    assert(guestLane.take(nomination) == offer);
    assert(!guestLane.publish(nomination, "wrong application document"));
    assert(!guestLane.publish(nomination, "GN1;" + std::string(125, 'X')));
    const std::string clock = "WC1;seed=40;pair=2;seq=1;tick=114;rate=1";
    assert(hostLane.quiet() && guestLane.quiet());
    assert(hostLane.publish(market, "market-1") == 1);
    assert(!hostLane.publish(market, "market-extra"));
    assert(hostLane.publish(trophies, "trophy-1") == 1);
    assert(!hostLane.publish(contracts, std::string(901, 'C')));
    assert(!hostLane.publish(contracts, "newline\nnot a document"));
    auto data = hostLane.due(market, now);
    assert(data && !hostLane.receive(*data)); // role pin
    hostLane.markSent(market, now);
    assert(!hostLane.due(market, now + std::chrono::milliseconds(139)));
    assert(hostLane.due(market, now + std::chrono::milliseconds(140)));
    const auto ack = guestLane.receive(*data);
    assert(ack && !guestLane.acknowledge(*ack));
    assert(hostLane.acknowledge(*ack) && hostLane.acknowledge(*ack));
    assert(hostLane.publish(market, "market-2") == 2);
    const auto second = hostLane.due(market, now);
    assert(second && !guestLane.receive(*second)); // first unread; no delivery ACK yet
    assert(!guestLane.take(contracts));
    assert(guestLane.take(market) == "market-1");
    assert(guestLane.receive(*data)); // retry of most recent delivery, no duplicate
    assert(!guestLane.take(market));
    const auto secondAck = guestLane.receive(*second);
    assert(secondAck && hostLane.acknowledge(*secondAck));
    assert(guestLane.take(market) == "market-2");

    std::string reason;
    HostSession host;
    GuestSession guest;
    const std::string fixtureCredential = "loopback-fixture-application-channel";
    assert(host.open(0, 40, fixtureCredential, false, reason));
    assert(guest.open(0, "127.0.0.1", host.port(), 40, fixtureCredential, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled && guest.joined());
    assert(!host.publishApplication(market, "no implicit enable"));
    host.enableApplicationLane();
    guest.enableApplicationLane();
    assert(host.publishApplication(trophies, "board-v1") == 1);
    assert(host.publishApplication(market, "town-listing") == 1);
    assert(guest.publishApplication(trophies, "request-item") == 1);
    assert(guest.publishApplication(contracts, "accept-shared-contract") == 1);
    assert(!host.publishApplication(nomination, intent));
    assert(guest.publishApplication(nomination, intent) == 1);
    assert(!guest.publishApplication(calendar, clock));
    assert(!host.publishApplication(calendar, "not a clock"));
    assert(host.publishApplication(calendar, clock) == 1);
    assert(host.publishApplication(solo, "solo-terminal-fixture") == 1);
    assert(guest.publishApplication(solo, "solo-guest-ready-fixture") == 1);
    for (int i = 0; i < 80; ++i) {
        assert(host.poll(2, reason) != PollResult::Error);
        assert(guest.poll(2, reason) != PollResult::Error);
        if (host.applicationAcked(trophies) == 1 && host.applicationAcked(market) == 1 &&
            guest.applicationAcked(trophies) == 1 && guest.applicationAcked(contracts) == 1 &&
            host.applicationAcked(solo) == 1 && guest.applicationAcked(solo) == 1 &&
            host.applicationAcked(calendar) == 1 && guest.applicationAcked(nomination) == 1) break;
    }
    assert(host.applicationAcked(trophies) == 1 && host.applicationAcked(market) == 1);
    assert(guest.applicationAcked(trophies) == 1 && guest.applicationAcked(contracts) == 1);
    assert(host.takeApplication(trophies) == "request-item");
    assert(!host.takeApplication(market)); // no routing across channels
    assert(host.takeApplication(contracts) == "accept-shared-contract");
    assert(guest.applicationAcked(nomination) == 1 && host.takeApplication(nomination) == intent);
    assert(!host.takeApplication(nomination) && !guest.takeApplication(nomination));
    assert(host.publishApplication(nomination, offer) == 1);
    for (int i = 0; i < 80 && host.applicationAcked(nomination) < 1; ++i) {
        assert(guest.poll(2, reason) != PollResult::Error);
        assert(host.poll(2, reason) != PollResult::Error);
    }
    assert(host.applicationAcked(nomination) == 1);
    assert(guest.takeApplication(nomination) == offer);
    assert(!host.takeApplication(nomination)); // a delivery ACK is not a vote
    assert(guest.publishApplication(nomination, vote) == 2);
    for (int i = 0; i < 80 && guest.applicationAcked(nomination) < 2; ++i) {
        assert(host.poll(2, reason) != PollResult::Error);
        assert(guest.poll(2, reason) != PollResult::Error);
    }
    assert(guest.applicationAcked(nomination) == 2);
    assert(host.takeApplication(nomination) == vote);
    assert(!host.takeApplication(nomination) && !guest.takeApplication(nomination));
    std::cout << "BB_COOP_GUEST_NEUTRAL_CHANNEL=PASS\n";
    std::cout << "BB_COOP_GUEST_NEUTRAL_CONSENT_TRANSPORT=PASS\n";
    assert(host.publishApplication(nomination, admission) == 2);
    for (int i = 0; i < 80 && host.applicationAcked(nomination) < 2; ++i) {
        assert(guest.poll(2, reason) != PollResult::Error);
        assert(host.poll(2, reason) != PollResult::Error);
    }
    assert(host.applicationAcked(nomination) == 2 && guest.takeApplication(nomination) == admission);
    assert(!guest.takeApplication(nomination));
    std::cout << "BB_COOP_GUEST_NEUTRAL_ADMISSION_TRANSPORT=PASS\n";
    assert(host.applicationAcked(solo) == 1 && guest.applicationAcked(solo) == 1);
    assert(host.takeApplication(solo) == "solo-guest-ready-fixture");
    assert(guest.takeApplication(solo) == "solo-terminal-fixture");
    assert(!host.takeApplication(solo) && !guest.takeApplication(solo));
    assert(host.applicationAcked(calendar) == 1);
    assert(!host.takeApplication(calendar) && guest.takeApplication(calendar) == clock);
    assert(!guest.takeApplication(calendar));
    std::cout << "BB_COOP_HOST_CALENDAR_LANE=PASS\n";
    assert(guest.takeApplication(market) == "town-listing");
    assert(guest.takeApplication(trophies) == "board-v1");
    assert(!guest.takeApplication(trophies));
    std::cout << "BB_COOP_AUTHENTICATED_APPLICATION_LANE=PASS\n";
}


int main(int argc, char** argv) {
    checkSoloBattleWitness();
    if (argc == 2 && std::string_view(argv[1]) == "--solo-witness-only") return 0;
    if (argc == 2 && std::string_view(argv[1]) == "--application-only") {
        checkApplicationLane();
        return 0;
    }
    checkApplicationLane();
    checkGuestRetreatDelivery();
    if (argc == 2 && std::string_view(argv[1]) == "--retreat-only") return 0;
    checkWorldPauseNetwork();
    if (argc == 2 && std::string_view(argv[1]) == "--pause-only") return 0;
    checkIndependentEncounterSnapshots();
    checkGuestWorldEncounterIntent();
    checkScopedGuestVictory();
    checkVisibleHostileMapNetwork();
    checkNpcEntityStreamNetwork();
    checkWorldDataReassembly();
    checkNpcPayloadSetNetwork();
    checkPrivateBindPolicy();
    checkPeerHeartbeatLoss();
    checkGuestTacticalDelivery();
    checkWorldDataNetwork();
    checkGuestRosterNetwork();
    constexpr std::uint64_t seed = 0x15A0BEEF;
    const std::string secret = "qa-secret-with-32-randomish-bytes";
    std::string reason;

    HostSession host;
    assert(host.open(0, seed, secret, false, reason));
    assert(host.port() != 0);
    assert(host.poll(0, reason) == PollResult::NoPacket);

    GuestSession wrongSecret;
    assert(wrongSecret.open(0, "127.0.0.1", host.port(), seed,
                            "this-is-the-wrong-shared-secret", reason));
    assert(host.poll(1000, reason) == PollResult::Error);
    assert(!host.clientJoined());

    GuestSession wrongSeed;
    assert(wrongSeed.open(0, "127.0.0.1", host.port(), seed + 1,
                          secret, reason));
    assert(host.poll(1000, reason) == PollResult::Error);
    assert(!host.clientJoined());

    GuestSession guest;
    assert(guest.open(0, "127.0.0.1", host.port(), seed, secret, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(host.clientJoined());
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(guest.joined());
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(guest.snapshotSequence() == 1);
    assert(guest.snapshot().seed == seed);
    const auto missing = std::numeric_limits<std::int32_t>::min();
    assert(guest.snapshot().ax == missing && guest.snapshot().bx == missing);

    Event moveA{};
    moveA.kind = EventKind::MoveCompany;
    moveA.actor = PartyId::A;
    moveA.target = PartyId::A;
    moveA.x = 123;
    moveA.y = -4;
    assert(host.publishHostEvent(1, moveA, reason));
    assert(host.snapshotSequence() == 2);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(guest.snapshotSequence() == 2);
    assert(guest.snapshot().ax == 123 && guest.snapshot().ay == -4);
    assert(guest.snapshot().bx == missing && guest.snapshot().by == missing);
    assert(host.publishHostEvent(1, moveA, reason)); // identical retry
    assert(host.snapshotSequence() == 2);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(guest.snapshotSequence() == 2);

    Event moveB{};
    moveB.kind = EventKind::MoveCompany;
    moveB.actor = PartyId::B;
    moveB.target = PartyId::B;
    moveB.x = 124;
    moveB.y = -4;
    assert(guest.sendEvent(1, moveB, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled); // Ack
    assert(guest.poll(1000, reason) == PollResult::Handled); // Snapshot
    assert(guest.lastAcknowledgedRequest() == 1);
    assert(guest.snapshotSequence() == 3);
    assert(guest.snapshot().ax == 123 && guest.snapshot().ay == -4);
    assert(guest.snapshot().bx == 124 && guest.snapshot().by == -4);

    assert(guest.sendEvent(1, moveB, reason)); // packet/Ack retry
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(host.snapshotSequence() == 3);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(guest.snapshotSequence() == 3);

    Event forged = moveB;
    forged.actor = PartyId::A;
    forged.target = PartyId::A;
    forged.x = 999;
    assert(guest.sendEvent(2, forged, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(guest.lastRejectedRequest() == 2);
    assert(guest.lastRejectReason() == "event actor does not match authenticated sender");
    assert(host.snapshot().ax == 123 && host.snapshot().bx == 124);

    Event status{};
    status.kind = EventKind::ReportCompanyStatus;
    status.actor = PartyId::B;
    status.target = PartyId::B;
    status.amount = 925;
    status.x = 18;
    status.y = 25;
    status.brotherId = 12;
    status.reportMedicine = 9;
    status.reportBrothers = 3;
    assert(guest.sendEvent(3, status, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled); // Ack
    assert(guest.poll(1000, reason) == PollResult::Handled); // Snapshot
    assert(guest.snapshot().bStatus.revision == 1);
    assert(guest.snapshot().bStatus.money == 925);
    assert(guest.snapshot().bStatus.food == 18);
    assert(guest.snapshot().bStatus.brothers == 3);
    assert(guest.snapshot().aStatus.revision == 0);

    Event readyA{};
    readyA.kind = EventKind::SetWorldReady;
    readyA.actor = PartyId::A;
    readyA.target = PartyId::A;
    readyA.amount = 1;
    assert(host.publishHostEvent(2, readyA, reason));
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(guest.snapshot().readyMask == 1);
    Event readyB = readyA;
    readyB.actor = PartyId::B;
    readyB.target = PartyId::B;
    assert(guest.sendEvent(4, readyB, reason));
    assert(host.poll(1000, reason) == PollResult::Handled);
    assert(guest.poll(1000, reason) == PollResult::Handled); // Ack
    assert(guest.poll(1000, reason) == PollResult::Handled); // Snapshot
    assert(guest.snapshot().readyMask == 3);

    GuestSession otherEndpoint;
    assert(otherEndpoint.open(0, "127.0.0.1", host.port(), seed, secret, reason));
    assert(host.poll(1000, reason) == PollResult::NoPacket);
    assert(host.clientJoined());

    const auto stableSequence = host.snapshotSequence();
    std::this_thread::sleep_for(std::chrono::milliseconds(1100));
    assert(host.poll(0, reason) == PollResult::NoPacket);
    assert(guest.poll(1000, reason) == PollResult::Handled);
    assert(guest.snapshotSequence() == stableSequence);

    std::cout << "authenticated host/join, A/B snapshots, NPSSET1 and other host WorldData, guest RM1 reassembly/retry/revisions/role binding, forgery and heartbeat checks passed\n";
    return 0;
}
