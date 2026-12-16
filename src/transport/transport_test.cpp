#include "coop_transport.hpp"

#include <cassert>
#include <iostream>

using namespace bbcoop::protocol;
using namespace bbcoop::transport;

int main() {
    std::string reason;

    Frame hello{PacketType::Hello, 7, {1, 2, 3, 4}};
    const auto encodedHello = encodeFrame(hello);
    Frame decodedHello;
    assert(decodeFrame(encodedHello, decodedHello, reason));
    assert(decodedHello.type == PacketType::Hello);
    assert(decodedHello.sequence == 7);
    assert(decodedHello.payload == hello.payload);

    auto corrupted = encodedHello;
    corrupted[0] = 'X';
    assert(!decodeFrame(corrupted, decodedHello, reason));
    assert(reason == "frame magic mismatch");
    corrupted = encodedHello;
    corrupted[6] = 1;
    assert(!decodeFrame(corrupted, decodedHello, reason));
    assert(reason == "nonzero reserved frame fields");

    Event event{};
    event.kind = EventKind::TransferGold;
    event.actor = PartyId::A;
    event.target = PartyId::B;
    event.brotherId = 0;
    event.x = -7;
    event.y = 11;
    event.amount = 125;
    event.role = CompanyRole::Negotiator;

    const auto encodedEvent = encodeEvent(event);
    Event decodedEvent{};
    assert(decodeEvent(encodedEvent, decodedEvent, reason));
    assert(decodedEvent.kind == event.kind);
    assert(decodedEvent.actor == event.actor);
    assert(decodedEvent.target == event.target);
    assert(decodedEvent.x == event.x);
    assert(decodedEvent.y == event.y);
    assert(decodedEvent.amount == event.amount);
    assert(decodedEvent.role == event.role);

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
    const auto encodedStatus = encodeEvent(status);
    assert(encodedStatus.size() == 32);
    assert(decodeEvent(encodedStatus, decodedEvent, reason));
    assert(decodedEvent.reportMedicine == 9 && decodedEvent.reportBrothers == 3);
    auto shortenedStatus = encodedStatus;
    shortenedStatus.pop_back();
    assert(!decodeEvent(shortenedStatus, decodedEvent, reason));

    event.amount = -1;
    assert(decodeEvent(encodeEvent(event), decodedEvent, reason));
    assert(decodedEvent.amount == -1);

    WorldMapSnapshot state, decoded;
    state.paused = true;
    assert(encodeWorldMapSnapshot(state).size() == 106);
    assert(decodeWorldMapSnapshot(encodeWorldMapSnapshot(state), decoded, reason));
    assert(decoded.paused && !decoded.hasScopedEncounter());
    state.aEncounter = {100, 440, 0, 0, PartyId::A};
    state.bEncounter = {101, 441, 0, 0, PartyId::B};
    auto scoped = encodeWorldMapSnapshot(state);
    assert(scoped.size() == 136);
    assert(decodeWorldMapSnapshot(scoped, decoded, reason));
    assert(decoded.paused && !decoded.battleActive && decoded.aEncounter == state.aEncounter &&
           decoded.bEncounter == state.bEncounter);
    scoped.pop_back();
    assert(!decodeWorldMapSnapshot(scoped, decoded, reason));
    assert(decoded.aEncounter == state.aEncounter && decoded.bEncounter == state.bEncounter);
    state.bEncounter.opponentId = 440;
    assert(!decodeWorldMapSnapshot(encodeWorldMapSnapshot(state), decoded, reason));
    state.bEncounter = {100, 440, 2, 4, PartyId::A};
    assert(decodeWorldMapSnapshot(encodeWorldMapSnapshot(state), decoded, reason));
    state.bEncounter.edge = 0;
    assert(!decodeWorldMapSnapshot(encodeWorldMapSnapshot(state), decoded, reason));
    state.bEncounter = {};
    state.aEncounter = {102, 442, 2, 1, PartyId::A}; // surviving reinforcement after lead withdrew
    assert(decodeWorldMapSnapshot(encodeWorldMapSnapshot(state), decoded, reason));
    state.aEncounter.authority = PartyId::B;
    assert(!decodeWorldMapSnapshot(encodeWorldMapSnapshot(state), decoded, reason));
    state.aEncounter.authority = PartyId::A;
    state.battleActive = true;
    assert(!decodeWorldMapSnapshot(encodeWorldMapSnapshot(state), decoded, reason));

    UdpPeer host;
    UdpPeer client;
    assert(host.open(0, reason, false));
    assert(client.open(0, reason, false));
    Frame eventFrame{PacketType::Event, 42, encodedEvent};
    assert(client.sendLoopback(host.port(), eventFrame, reason));

    Frame received;
    assert(host.receive(received, 1000, reason));
    assert(received.type == PacketType::Event);
    assert(received.sequence == 42);
    Event receivedEvent{};
    assert(decodeEvent(received.payload, receivedEvent, reason));
    assert(receivedEvent.actor == PartyId::A);
    assert(receivedEvent.target == PartyId::B);
    assert(receivedEvent.amount == 125);

    std::cout << "transport frame/event/loopback checks passed\n";
    return 0;
}
