#pragma once

#include "../protocol/coop_protocol.hpp"

#include <cstdint>
#include <cstddef>
#include <span>
#include <string>
#include <string_view>
#include <vector>

#include <winsock2.h>

namespace bbcoop::transport {

enum class PacketType : std::uint8_t {
    Hello = 1,
    Event = 2,
    Snapshot = 3,
    Ack = 4,
    Reject = 5,
    WorldData = 6,
    WorldDataAck = 7,
    GuestRosterData = 8,
    GuestRosterAck = 9,
    GuestTacticalCommand = 10,
    GuestTacticalAck = 11,
    PeerHeartbeat = 12,
    ApplicationData = 13,
    ApplicationAck = 14,
};

enum class WorldDataKind : std::uint8_t {
    Npc = 1, Contract = 2, Roster = 3, NpcPayloadSet = 4,
    NpcEntityStream = 5, HostileMap = 6
};
// The additional map stream is an ephemeral visual projection, never saved.
constexpr std::size_t kCheckpointWorldDataKindCount = 5;
constexpr std::size_t kWorldDataKindCount = 6;
constexpr std::size_t kMaxWorldDataBytes = 16 * 1024;
constexpr std::size_t kWorldDataChunkBytes = 1024;

struct WorldDataChunk {
    WorldDataKind kind{WorldDataKind::Npc};
    std::uint64_t revision{0};
    std::uint32_t totalBytes{0};
    std::uint16_t index{0};
    std::uint16_t count{0};
    std::vector<std::uint8_t> data;
};

struct WorldDataDocument {
    std::uint64_t revision{0};
    std::string text;
};

bool validWorldDataKind(WorldDataKind kind);
std::uint16_t worldDataChunkCount(std::size_t bytes);
bool makeWorldDataChunk(WorldDataKind kind, std::uint64_t revision,
                        std::string_view text, std::uint16_t index,
                        WorldDataChunk& chunk, std::string& reason);
std::vector<std::uint8_t> encodeWorldDataChunk(const WorldDataChunk& chunk);
bool decodeWorldDataChunk(std::span<const std::uint8_t> bytes,
                          WorldDataChunk& chunk, std::string& reason);

// Reassembles at most one incoming revision per kind. Completed revisions are
// immutable and older chunks are ignored. Duplicate bytes are compared.
class WorldDataReassembler {
public:
    bool accept(const WorldDataChunk& chunk, bool& completed, std::string& reason);
    const WorldDataDocument& document(WorldDataKind kind) const;

private:
    struct Assembly {
        std::uint64_t revision{0};
        std::uint32_t totalBytes{0};
        std::uint16_t count{0};
        std::uint16_t received{0};
        std::vector<std::vector<std::uint8_t>> parts;
        std::vector<bool> seen;
    };
    Assembly assemblies_[kWorldDataKindCount];
    WorldDataDocument documents_[kWorldDataKindCount];
};

struct Frame {
    PacketType type{PacketType::Hello};
    std::uint64_t sequence{0};
    std::vector<std::uint8_t> payload;
};

// IPv4 is stored in network byte order, as in sockaddr_in::sin_addr.s_addr.
struct Endpoint {
    std::uint32_t ipv4{0};
    std::uint16_t port{0};
    bool operator==(const Endpoint&) const = default;
};

bool isCoopBindAllowed(std::string_view address, bool privateMode);
bool isPrivateCoopAddress(std::uint32_t ipv4) noexcept;
// Radmin's non-RFC1918 range requires a verified local adapter and peer route.
bool isPrivateCoopPair(std::string_view local, std::string_view peer);
bool parseEndpoint(const std::string& ipv4, std::uint16_t port,
                   Endpoint& endpoint, std::string& reason);

// Small world-map state sent after an accepted host event. INT32_MIN in both
// coordinates means that company's real position has not been published.
// A campaign join
// will need a separate, complete world/roster snapshot.
struct WorldMapSnapshot {
    std::uint64_t seed{0};
    std::uint64_t tick{0};
    std::int32_t ax{0};
    std::int32_t ay{0};
    std::int32_t bx{0};
    std::int32_t by{0};
    bool battleActive{false};
    std::uint8_t readyMask{0};
    struct CompanyStatus {
        std::uint64_t revision{0};
        std::uint64_t money{0};
        std::uint32_t food{0};
        std::uint32_t ammo{0};
        std::uint32_t parts{0};
        std::uint32_t medicine{0};
        std::uint32_t brothers{0};
    } aStatus, bStatus;
    bool paused{false};
    struct Encounter {
        std::uint64_t id{0};
        std::uint32_t opponentId{0};
        std::uint8_t entry{0}; // 0 initial, 1 nearby, 2 reinforcement
        std::uint8_t edge{0};  // 0 absent, 1 north, 2 east, 3 south, 4 west
        protocol::PartyId authority{protocol::PartyId::A};
        bool operator==(const Encounter&) const = default;
    } aEncounter{}, bEncounter{};
    [[nodiscard]] bool hasScopedEncounter() const noexcept {
        return aEncounter.id != 0 || bEncounter.id != 0;
    }
    [[nodiscard]] bool sharedScopedEncounter() const noexcept {
        return aEncounter.id != 0 && aEncounter.id == bEncounter.id &&
               aEncounter.opponentId != 0 && aEncounter.opponentId == bEncounter.opponentId &&
               aEncounter.authority == bEncounter.authority;
    }
};

std::vector<std::uint8_t> encodeFrame(const Frame& frame);
bool decodeFrame(std::span<const std::uint8_t> bytes, Frame& frame, std::string& reason);

std::vector<std::uint8_t> encodeEvent(const protocol::Event& event);
bool decodeEvent(std::span<const std::uint8_t> bytes, protocol::Event& event,
                 std::string& reason);

WorldMapSnapshot makeWorldMapSnapshot(const protocol::Session& session);
std::vector<std::uint8_t> encodeWorldMapSnapshot(const WorldMapSnapshot& snapshot);
bool decodeWorldMapSnapshot(std::span<const std::uint8_t> bytes,
                            WorldMapSnapshot& snapshot, std::string& reason);

class UdpPeer {
public:
    UdpPeer() = default;
    ~UdpPeer();

    UdpPeer(const UdpPeer&) = delete;
    UdpPeer& operator=(const UdpPeer&) = delete;

    bool open(std::uint16_t port, std::string& reason) {
        return open(port, reason, false);
    }
    bool open(std::uint16_t port, std::string& reason, bool listenOnLan);
    bool open(std::uint16_t port, std::string& reason, bool listenOnLan, std::string_view bindIPv4);
    std::uint16_t port() const noexcept { return port_; }

    bool sendLoopback(std::uint16_t targetPort, const Frame& frame, std::string& reason) const;
    bool sendTo(const Endpoint& target, const Frame& frame, std::string& reason) const;
    bool receive(Frame& frame, int timeoutMilliseconds, std::string& reason) const;
    bool receiveFrom(Frame& frame, std::uint16_t& sourcePort,
                     int timeoutMilliseconds, std::string& reason) const;
    bool receiveFrom(Frame& frame, Endpoint& source,
                     int timeoutMilliseconds, std::string& reason) const;
    bool receiveFrom(Frame& frame, Endpoint& source,
                     int timeoutMilliseconds, std::string& reason, Endpoint allowed) const;

private:
    SOCKET socket_{INVALID_SOCKET};
    std::uint16_t port_{0};
    bool winsockReady_{false};
};

} // namespace bbcoop::transport
