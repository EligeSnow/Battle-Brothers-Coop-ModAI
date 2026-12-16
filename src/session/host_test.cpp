#include "coop_host.hpp"

#include <cassert>
#include <limits>
#include <iostream>

using namespace bbcoop::protocol;
using namespace bbcoop::session;
using namespace bbcoop::transport;

int main() {
    HostAuthority host(0x15A0BEEF);
    std::string reason;
    Frame response;

    Event moveB{};
    moveB.kind = EventKind::MoveCompany;
    moveB.actor = PartyId::B;
    moveB.target = PartyId::B;
    moveB.x = 7;
    moveB.y = 4;
    assert(host.handleEvent(PartyId::B, 1, moveB, response, reason));
    assert(response.type == PacketType::Ack);
    assert(response.sequence == 1);

    Event privateCrossParty{};
    privateCrossParty.kind = EventKind::SpendGold;
    privateCrossParty.actor = PartyId::A;
    privateCrossParty.target = PartyId::B;
    privateCrossParty.amount = 50;
    assert(!host.handleEvent(PartyId::A, 1, privateCrossParty, response, reason));
    assert(response.type == PacketType::Reject);
    assert(response.sequence == 2);
    assert(reason == "private company event cannot target the other company");
    const Frame rejectedPrivate = response;
    assert(!host.handleEvent(PartyId::A, 1, privateCrossParty, response, reason));
    assert(response.type == rejectedPrivate.type);
    assert(response.sequence == rejectedPrivate.sequence);
    assert(response.payload == rejectedPrivate.payload);
    assert(reason == "private company event cannot target the other company");

    Event guestWorldAdvance{};
    guestWorldAdvance.kind = EventKind::AdvanceWorld;
    guestWorldAdvance.actor = PartyId::B;
    guestWorldAdvance.amount = 3;
    assert(!host.handleEvent(PartyId::B, 2, guestWorldAdvance, response, reason));
    assert(response.type == PacketType::Reject);
    assert(response.sequence == 3);

    Event transfer{};
    transfer.kind = EventKind::TransferGold;
    transfer.actor = PartyId::A;
    transfer.target = PartyId::B;
    transfer.amount = 125;
    assert(host.handleEvent(PartyId::A, 2, transfer, response, reason));
    assert(response.type == PacketType::Ack);
    assert(response.sequence == 4);
    assert(host.state().company(PartyId::A).gold == 875);
    assert(host.state().company(PartyId::B).gold == 1125);
    const Frame transferAck = response;
    assert(host.handleEvent(PartyId::A, 2, transfer, response, reason));
    assert(response.type == transferAck.type);
    assert(response.sequence == transferAck.sequence);
    assert(response.payload == transferAck.payload);
    assert(host.state().company(PartyId::A).gold == 875);
    assert(host.state().company(PartyId::B).gold == 1125);

    Event changedTransfer = transfer;
    changedTransfer.amount = 50;
    assert(!host.handleEvent(PartyId::A, 2, changedTransfer, response, reason));
    assert(response.type == PacketType::Reject);
    assert(reason == "request sequence reused with different event");
    assert(host.state().company(PartyId::A).gold == 875);
    assert(host.state().company(PartyId::B).gold == 1125);

    Event forged = transfer;
    forged.actor = PartyId::A;
    assert(!host.handleEvent(PartyId::B, 3, forged, response, reason));
    assert(response.type == PacketType::Reject);
    assert(reason == "event actor does not match authenticated sender");
    const Frame forgedReject = response;
    assert(!host.handleEvent(PartyId::B, 3, forged, response, reason));
    assert(response.sequence == forgedReject.sequence);
    assert(response.payload == forgedReject.payload);
    assert(host.handleEvent(PartyId::A, 2, transfer, response, reason));
    assert(response.sequence == transferAck.sequence);
    assert(host.state().company(PartyId::A).gold == 875);
    assert(host.state().company(PartyId::B).gold == 1125);

    UdpPeer hostSocket;
    UdpPeer guestSocket;
    assert(hostSocket.open(0, reason, false));
    assert(guestSocket.open(0, reason, false));
    Event guestMove{};
    guestMove.kind = EventKind::MoveCompany;
    guestMove.actor = PartyId::B;
    guestMove.target = PartyId::B;
    guestMove.x = 9;
    guestMove.y = 5;
    assert(guestSocket.sendLoopback(hostSocket.port(),
                                    Frame{PacketType::Event, 4, encodeEvent(guestMove)}, reason));
    Frame request;
    std::uint16_t sourcePort = 0;
    assert(hostSocket.receiveFrom(request, sourcePort, 1000, reason));
    assert(sourcePort == guestSocket.port());
    assert(request.type == PacketType::Event);
    Event parsedMove{};
    assert(decodeEvent(request.payload, parsedMove, reason));
    const auto sender = sourcePort == guestSocket.port() ? PartyId::B : PartyId::A;
    assert(host.handleEvent(sender, request.sequence, parsedMove, response, reason));
    const Frame firstMoveAck = response;
    // Simulate a lost Ack: resend the identical request before delivering an Ack.
    assert(host.handleEvent(sender, request.sequence, parsedMove, response, reason));
    assert(response.type == firstMoveAck.type);
    assert(response.sequence == firstMoveAck.sequence);
    assert(response.payload == firstMoveAck.payload);
    Event changedMove = parsedMove;
    changedMove.x = 10;
    assert(!host.handleEvent(sender, request.sequence, changedMove, response, reason));
    assert(reason == "request sequence reused with different event");
    assert(host.state().company(PartyId::B).worldX == 9);
    response = firstMoveAck;
    assert(hostSocket.sendLoopback(guestSocket.port(), response, reason));
    Frame deliveredAck;
    assert(guestSocket.receive(deliveredAck, 1000, reason));
    assert(deliveredAck.type == PacketType::Ack);
    assert(host.state().company(PartyId::B).worldX == 9);
    assert(host.state().company(PartyId::A).worldX == 0);
    assert(host.state().world().tick == 0);

    const WorldMapSnapshot hostSnapshot = makeWorldMapSnapshot(host.state());
    assert(hostSocket.sendLoopback(guestSocket.port(),
                                   Frame{PacketType::Snapshot, 8,
                                         encodeWorldMapSnapshot(hostSnapshot)}, reason));
    Frame deliveredSnapshot;
    assert(guestSocket.receive(deliveredSnapshot, 1000, reason));
    assert(deliveredSnapshot.type == PacketType::Snapshot);
    assert(deliveredSnapshot.sequence == 8);
    WorldMapSnapshot guestSnapshot;
    assert(decodeWorldMapSnapshot(deliveredSnapshot.payload, guestSnapshot, reason));
    assert(guestSnapshot.seed == 0x15A0BEEF);
    assert(guestSnapshot.ax == std::numeric_limits<std::int32_t>::min() &&
           guestSnapshot.ay == std::numeric_limits<std::int32_t>::min());
    assert(guestSnapshot.bx == 9 && guestSnapshot.by == 5);
    assert(guestSnapshot.tick == 0 && !guestSnapshot.battleActive);
    auto invalidSnapshot = deliveredSnapshot.payload;
    invalidSnapshot.back() = 2;
    assert(!decodeWorldMapSnapshot(invalidSnapshot, guestSnapshot, reason));

    HostAuthority assigned(42);
    Frame proof;
    std::string detail;
    assert(!assigned.approveBattle(PartyId::B, 100, 150, PartyId::B, true, false));
    assert(!assigned.approveBattle(PartyId::A, 100, 150, PartyId::A, false, false));
    assert(assigned.approveBattle(PartyId::A, 100, 150, PartyId::A, true, false));
    const Event moveFree{EventKind::MoveCompany, PartyId::B, PartyId::B, 0, 3, 5};
    const Event moveBusy{EventKind::MoveCompany, PartyId::A, PartyId::A, 0, 4, 5};
    assert(assigned.handleEvent(PartyId::B, 1, moveFree, proof, detail));
    assert(!assigned.handleEvent(PartyId::A, 1, moveBusy, proof, detail));
    const Event legacy{EventKind::BeginBattle, PartyId::A, PartyId::A};
    assert(!assigned.handleEvent(PartyId::A, 2, legacy, proof, detail));
    assert(!assigned.approveBattle(PartyId::A, 101, 150, PartyId::B, true, false));
    assert(assigned.battles().encounterForOpponent(150) == 100);
    assert(assigned.approveBattle(PartyId::A, 101, 151, PartyId::B, true, false));
    assert(!assigned.approveReinforcement(PartyId::A, 100, PartyId::B, CombatEdge::West, true, true));
    assert(!assigned.resolveAssignedBattle(PartyId::B, 100));
    assert(assigned.resolveAssignedBattle(PartyId::B, 101));
    assert(assigned.battles().tacticalAuthority(100) == PartyId::A);
    assert(!assigned.approveReinforcement(PartyId::A, 100, PartyId::B, CombatEdge::West, true, false));
    assert(assigned.approveReinforcement(PartyId::A, 100, PartyId::B, CombatEdge::West, true, true));
    assert(!assigned.applyWithdrawal(PartyId::B, 100, PartyId::A, true));
    assert(assigned.applyWithdrawal(PartyId::A, 100, PartyId::A, true));
    assert(assigned.handleEvent(PartyId::A, 3, moveBusy, proof, detail));
    assert(!assigned.resolveAssignedBattle(PartyId::A, 100));
    assert(assigned.resolveAssignedBattle(PartyId::B, 100));

    std::cout << "BB_HOST_SCOPED_BATTLES=PASS\n";
    std::cout << "host authority and UDP event/ack/snapshot checks passed\n";
    return 0;
}
