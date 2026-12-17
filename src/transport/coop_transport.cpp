#include "coop_transport.hpp"

#include <algorithm>
#include <array>
#include <bit>
#include <cstring>
#include <limits>
#include <sstream>
#include <utility>

#include <ws2tcpip.h>
#include <iphlpapi.h>
#include <cwchar>

namespace bbcoop::transport {
namespace {

constexpr std::array<std::uint8_t, 4> kMagic = {'B', 'B', 'C', 'O'};
constexpr std::uint8_t kVersion = 1;
constexpr std::size_t kHeaderSize = 20;

void appendU8(std::vector<std::uint8_t>& out, std::uint8_t value) {
    out.push_back(value);
}

void appendU16(std::vector<std::uint8_t>& out, std::uint16_t value) {
    out.push_back(static_cast<std::uint8_t>(value & 0xffu));
    out.push_back(static_cast<std::uint8_t>(value >> 8));
}

void appendU32(std::vector<std::uint8_t>& out, std::uint32_t value) {
    for (unsigned int shift = 0; shift < 32; shift += 8)
        out.push_back(static_cast<std::uint8_t>((value >> shift) & 0xffu));
}

void appendU64(std::vector<std::uint8_t>& out, std::uint64_t value) {
    for (unsigned int shift = 0; shift < 64; shift += 8)
        out.push_back(static_cast<std::uint8_t>((value >> shift) & 0xffu));
}

bool readU8(std::span<const std::uint8_t> bytes, std::size_t& offset, std::uint8_t& value) {
    if (offset >= bytes.size()) return false;
    value = bytes[offset++];
    return true;
}

bool readU16(std::span<const std::uint8_t> bytes, std::size_t& offset,
             std::uint16_t& value) {
    if (offset + 2 > bytes.size()) return false;
    value = static_cast<std::uint16_t>(bytes[offset]) |
            (static_cast<std::uint16_t>(bytes[offset + 1]) << 8);
    offset += 2;
    return true;
}

bool readU32(std::span<const std::uint8_t> bytes, std::size_t& offset, std::uint32_t& value) {
    if (offset + 4 > bytes.size()) return false;
    value = static_cast<std::uint32_t>(bytes[offset]) |
            (static_cast<std::uint32_t>(bytes[offset + 1]) << 8) |
            (static_cast<std::uint32_t>(bytes[offset + 2]) << 16) |
            (static_cast<std::uint32_t>(bytes[offset + 3]) << 24);
    offset += 4;
    return true;
}

bool readU64(std::span<const std::uint8_t> bytes, std::size_t& offset, std::uint64_t& value) {
    if (offset + 8 > bytes.size()) return false;
    value = 0;
    for (unsigned int shift = 0; shift < 64; shift += 8)
        value |= static_cast<std::uint64_t>(bytes[offset++]) << shift;
    return true;
}

bool validPacketType(std::uint8_t value) {
    return value >= static_cast<std::uint8_t>(PacketType::Hello) &&
           value <= static_cast<std::uint8_t>(PacketType::ApplicationAck);
}

std::string socketError(const char* operation) {
    std::ostringstream out;
    out << operation << " failed (WSA " << WSAGetLastError() << ')';
    return out.str();
}

} // namespace

namespace {
enum class AddressScope { Rejected, Loopback, Private };

AddressScope addressScope(std::uint32_t ipv4) noexcept {
    const auto host = ntohl(ipv4);
    const auto a = (host >> 24) & 255u;
    const auto b = (host >> 16) & 255u;
    const auto last = host & 255u;
    if (last == 0 || last == 255) return AddressScope::Rejected;
    if (a == 127) return AddressScope::Loopback;
    if (a == 10 || (a == 172 && b >= 16 && b <= 31) ||
        (a == 192 && b == 168) || (a == 100 && b >= 64 && b <= 127))
        return AddressScope::Private;
    return AddressScope::Rejected;
}

bool radminCandidate(std::uint32_t ipv4) noexcept {
    const auto host = ntohl(ipv4);
    const auto last = host & 255u;
    return (host >> 24) == 26u && last != 0 && last != 255;
}

DWORD verifiedRadminInterface(std::uint32_t local) {
    if (!radminCandidate(local)) return 0;
    ULONG size = 16384;
    constexpr ULONG flags = GAA_FLAG_SKIP_ANYCAST | GAA_FLAG_SKIP_MULTICAST |
                            GAA_FLAG_SKIP_DNS_SERVER;
    for (unsigned attempt = 0; attempt < 2; ++attempt) {
        if (size == 0 || size > 1024u * 1024u) return 0;
        std::vector<std::uint8_t> buffer(size);
        auto* list = reinterpret_cast<IP_ADAPTER_ADDRESSES*>(buffer.data());
        const auto result = GetAdaptersAddresses(AF_INET, flags, nullptr, list, &size);
        if (result == ERROR_BUFFER_OVERFLOW) continue;
        if (result != NO_ERROR) return 0;
        for (auto* nic = list; nic; nic = nic->Next) {
            if (nic->OperStatus != IfOperStatusUp || !nic->Description ||
                _wcsicmp(nic->Description, L"Famatech Radmin VPN Ethernet Adapter") != 0)
                continue;
            for (auto* ip = nic->FirstUnicastAddress; ip; ip = ip->Next) {
                if (!ip->Address.lpSockaddr || ip->Address.iSockaddrLength < sizeof(sockaddr_in) ||
                    ip->Address.lpSockaddr->sa_family != AF_INET || ip->DadState != IpDadStatePreferred)
                    continue;
                const auto* v4 = reinterpret_cast<const sockaddr_in*>(ip->Address.lpSockaddr);
                if (v4->sin_addr.s_addr == local) return nic->IfIndex;
            }
        }
        return 0;
    }
    return 0;
}
} // namespace

bool isPrivateCoopAddress(std::uint32_t ipv4) noexcept {
    return addressScope(ipv4) == AddressScope::Private;
}

bool isCoopBindAllowed(std::string_view address, bool privateMode) {
    if (address.empty()) return !privateMode;
    if (address.find('\0') != std::string_view::npos) return false;
    in_addr parsed{};
    const std::string text(address);
    if (inet_pton(AF_INET, text.c_str(), &parsed) != 1) return false;
    if (!privateMode) return addressScope(parsed.s_addr) == AddressScope::Loopback;
    return isPrivateCoopAddress(parsed.s_addr) || verifiedRadminInterface(parsed.s_addr) != 0;
}

bool isPrivateCoopPair(std::string_view local, std::string_view peer) {
    Endpoint src{}, dst{};
    std::string reason;
    if (!parseEndpoint(std::string(local), 1, src, reason) ||
        !parseEndpoint(std::string(peer), 1, dst, reason) || src.ipv4 == dst.ipv4)
        return false;
    if (isPrivateCoopAddress(src.ipv4) && isPrivateCoopAddress(dst.ipv4)) return true;
    if (!radminCandidate(src.ipv4) || !radminCandidate(dst.ipv4)) return false;
    const DWORD localIndex = verifiedRadminInterface(src.ipv4);
    if (localIndex == 0) return false;
    sockaddr_in destination{};
    destination.sin_family = AF_INET;
    destination.sin_addr.s_addr = dst.ipv4;
    DWORD routedIndex = 0;
    // Route-table lookup only; no packet leaves this computer.
    return GetBestInterfaceEx(reinterpret_cast<sockaddr*>(&destination), &routedIndex) == NO_ERROR &&
           routedIndex == localIndex;
}

bool parseEndpoint(const std::string& ipv4, std::uint16_t port,
                   Endpoint& endpoint, std::string& reason) {
    reason.clear();
    in_addr address{};
    if (port == 0 || ipv4.find('\0') != std::string::npos ||
        inet_pton(AF_INET, ipv4.c_str(), &address) != 1) {
        reason = "invalid IPv4 endpoint";
        return false;
    }
    endpoint = Endpoint{address.s_addr, port};
    return true;
}

std::vector<std::uint8_t> encodeFrame(const Frame& frame) {
    std::vector<std::uint8_t> bytes;
    bytes.reserve(kHeaderSize + frame.payload.size());
    bytes.insert(bytes.end(), kMagic.begin(), kMagic.end());
    appendU8(bytes, kVersion);
    appendU8(bytes, static_cast<std::uint8_t>(frame.type));
    appendU8(bytes, 0);
    appendU8(bytes, 0);
    appendU64(bytes, frame.sequence);
    appendU32(bytes, static_cast<std::uint32_t>(frame.payload.size()));
    bytes.insert(bytes.end(), frame.payload.begin(), frame.payload.end());
    return bytes;
}

bool decodeFrame(std::span<const std::uint8_t> bytes, Frame& frame, std::string& reason) {
    reason.clear();
    if (bytes.size() < kHeaderSize) {
        reason = "frame is shorter than its header";
        return false;
    }
    if (!std::equal(kMagic.begin(), kMagic.end(), bytes.begin())) {
        reason = "frame magic mismatch";
        return false;
    }

    std::size_t offset = 4;
    std::uint8_t version = 0;
    std::uint8_t type = 0;
    std::uint8_t reservedA = 0;
    std::uint8_t reservedB = 0;
    std::uint64_t sequence = 0;
    std::uint32_t payloadSize = 0;
    if (!readU8(bytes, offset, version) || !readU8(bytes, offset, type) ||
        !readU8(bytes, offset, reservedA) || !readU8(bytes, offset, reservedB) ||
        !readU64(bytes, offset, sequence) || !readU32(bytes, offset, payloadSize)) {
        reason = "frame header is truncated";
        return false;
    }
    if (version != kVersion) {
        reason = "unsupported frame version";
        return false;
    }
    if (!validPacketType(type)) {
        reason = "unknown packet type";
        return false;
    }
    if (reservedA != 0 || reservedB != 0) {
        reason = "nonzero reserved frame fields";
        return false;
    }
    if (payloadSize != bytes.size() - kHeaderSize) {
        reason = "frame payload length mismatch";
        return false;
    }

    frame.type = static_cast<PacketType>(type);
    frame.sequence = sequence;
    frame.payload.assign(bytes.begin() + static_cast<std::ptrdiff_t>(kHeaderSize), bytes.end());
    return true;
}

std::vector<std::uint8_t> encodeEvent(const protocol::Event& event) {
    std::vector<std::uint8_t> bytes;
    bytes.reserve(event.kind == protocol::EventKind::ReportCompanyStatus ? 32 : 24);
    appendU8(bytes, static_cast<std::uint8_t>(event.kind));
    appendU8(bytes, static_cast<std::uint8_t>(event.actor));
    appendU8(bytes, static_cast<std::uint8_t>(event.target));
    appendU8(bytes, static_cast<std::uint8_t>(event.role));
    appendU32(bytes, event.brotherId);
    appendU32(bytes, std::bit_cast<std::uint32_t>(event.x));
    appendU32(bytes, std::bit_cast<std::uint32_t>(event.y));
    appendU64(bytes, std::bit_cast<std::uint64_t>(event.amount));
    if (event.kind == protocol::EventKind::ReportCompanyStatus) {
        appendU32(bytes, event.reportMedicine);
        appendU32(bytes, event.reportBrothers);
    }
    return bytes;
}

bool decodeEvent(std::span<const std::uint8_t> bytes, protocol::Event& event,
                 std::string& reason) {
    reason.clear();
    if (bytes.size() < 24 || bytes.size() > 32) {
        reason = "event payload has an invalid length";
        return false;
    }
    const bool statusReport = bytes[0] ==
        static_cast<std::uint8_t>(protocol::EventKind::ReportCompanyStatus);
    if (bytes.size() != (statusReport ? 32u : 24u)) {
        reason = "event payload length does not match kind";
        return false;
    }
    std::size_t offset = 0;
    std::uint8_t kind = 0;
    std::uint8_t actor = 0;
    std::uint8_t target = 0;
    std::uint8_t role = 0;
    std::uint32_t brotherId = 0;
    std::uint32_t x = 0;
    std::uint32_t y = 0;
    std::uint64_t amount = 0;
    std::uint32_t reportMedicine = 0;
    std::uint32_t reportBrothers = 0;
    if (!readU8(bytes, offset, kind) || !readU8(bytes, offset, actor) ||
        !readU8(bytes, offset, target) || !readU8(bytes, offset, role) ||
        !readU32(bytes, offset, brotherId) || !readU32(bytes, offset, x) ||
        !readU32(bytes, offset, y) || !readU64(bytes, offset, amount)) {
        reason = "event payload is truncated";
        return false;
    }
    if (statusReport && (!readU32(bytes, offset, reportMedicine) ||
                         !readU32(bytes, offset, reportBrothers))) {
        reason = "company status report is truncated";
        return false;
    }
    if (kind > static_cast<std::uint8_t>(protocol::EventKind::SetWorldPaused) || actor > 1 ||
        target > 1 || role > static_cast<std::uint8_t>(protocol::CompanyRole::Tactician)) {
        reason = "event contains an invalid enum value";
        return false;
    }
    event.kind = static_cast<protocol::EventKind>(kind);
    event.actor = static_cast<protocol::PartyId>(actor);
    event.target = static_cast<protocol::PartyId>(target);
    event.role = static_cast<protocol::CompanyRole>(role);
    event.brotherId = brotherId;
    event.x = std::bit_cast<std::int32_t>(x);
    event.y = std::bit_cast<std::int32_t>(y);
    event.amount = std::bit_cast<std::int64_t>(amount);
    event.reportMedicine = reportMedicine;
    event.reportBrothers = reportBrothers;
    return true;
}

WorldMapSnapshot makeWorldMapSnapshot(const protocol::Session& session) {
    const auto& world = session.world();
    const auto& a = session.company(protocol::PartyId::A);
    const auto& b = session.company(protocol::PartyId::B);
    // INT32_MIN is outside any valid game tile. It means this company has
    // not yet published a real position; never render a default coordinate.
    constexpr auto missing = std::numeric_limits<std::int32_t>::min();
    WorldMapSnapshot snapshot{world.seed, world.tick,
                            a.hasWorldPosition ? a.worldX : missing,
                            a.hasWorldPosition ? a.worldY : missing,
                            b.hasWorldPosition ? b.worldX : missing,
                            b.hasWorldPosition ? b.worldY : missing,
                            world.battleActive, world.readyMask};
    const auto statusOf = [](const protocol::Company& company) {
        WorldMapSnapshot::CompanyStatus status;
        if (company.hasStatusReport) {
            status = {company.statusRevision, company.reportedMoney,
                      company.food, company.reportedAmmo,
                      company.reportedParts, company.reportedMedicine,
                      company.reportedBrothers};
        }
        return status;
    };
    snapshot.aStatus = statusOf(a);
    snapshot.bStatus = statusOf(b);
    snapshot.paused = world.paused;
    return snapshot;
}

std::vector<std::uint8_t> encodeWorldMapSnapshot(const WorldMapSnapshot& snapshot) {
    std::vector<std::uint8_t> bytes;
    bytes.reserve(snapshot.hasScopedEncounter() ? 136 : 106);
    appendU64(bytes, snapshot.seed);
    appendU64(bytes, snapshot.tick);
    appendU32(bytes, std::bit_cast<std::uint32_t>(snapshot.ax));
    appendU32(bytes, std::bit_cast<std::uint32_t>(snapshot.ay));
    appendU32(bytes, std::bit_cast<std::uint32_t>(snapshot.bx));
    appendU32(bytes, std::bit_cast<std::uint32_t>(snapshot.by));
    appendU8(bytes, snapshot.battleActive ? 1 : 0);
    // Low two bits remain readiness. Bit two is authoritative campaign pause.
    appendU8(bytes, static_cast<std::uint8_t>(snapshot.readyMask | (snapshot.paused ? 4u : 0u)));
    const auto appendStatus = [&bytes](const WorldMapSnapshot::CompanyStatus& status) {
        appendU64(bytes, status.revision);
        appendU64(bytes, status.money);
        appendU32(bytes, status.food);
        appendU32(bytes, status.ammo);
        appendU32(bytes, status.parts);
        appendU32(bytes, status.medicine);
        appendU32(bytes, status.brothers);
    };
    appendStatus(snapshot.aStatus);
    appendStatus(snapshot.bStatus);
    // Keep the original payload for worlds with no scoped assignment.
    if (snapshot.hasScopedEncounter()) {
        const auto appendEncounter = [&bytes](const WorldMapSnapshot::Encounter& item) {
            appendU64(bytes, item.id);
            appendU32(bytes, item.opponentId);
            appendU8(bytes, item.entry);
            appendU8(bytes, item.edge);
            appendU8(bytes, static_cast<std::uint8_t>(item.authority));
        };
        appendEncounter(snapshot.aEncounter);
        appendEncounter(snapshot.bEncounter);
    }
    return bytes;
}

bool decodeWorldMapSnapshot(std::span<const std::uint8_t> bytes,
                            WorldMapSnapshot& snapshot, std::string& reason) {
    reason.clear();
    if (bytes.size() != 106 && bytes.size() != 136) {
        reason = "unexpected world-map snapshot length";
        return false;
    }
    std::size_t offset = 0;
    std::uint64_t seed = 0;
    std::uint64_t tick = 0;
    std::uint32_t ax = 0;
    std::uint32_t ay = 0;
    std::uint32_t bx = 0;
    std::uint32_t by = 0;
    std::uint8_t battleActive = 0;
    std::uint8_t worldFlags = 0;
    if (!readU64(bytes, offset, seed) || !readU64(bytes, offset, tick) ||
        !readU32(bytes, offset, ax) || !readU32(bytes, offset, ay) ||
        !readU32(bytes, offset, bx) || !readU32(bytes, offset, by) ||
        !readU8(bytes, offset, battleActive) || battleActive > 1 ||
        !readU8(bytes, offset, worldFlags) || worldFlags > 7) {
        reason = "invalid world-map snapshot";
        return false;
    }
    const auto readStatus = [&bytes, &offset](WorldMapSnapshot::CompanyStatus& status) {
        return readU64(bytes, offset, status.revision) &&
               readU64(bytes, offset, status.money) &&
               readU32(bytes, offset, status.food) &&
               readU32(bytes, offset, status.ammo) &&
               readU32(bytes, offset, status.parts) &&
               readU32(bytes, offset, status.medicine) &&
               readU32(bytes, offset, status.brothers);
    };
    WorldMapSnapshot::CompanyStatus aStatus, bStatus;
    if (!readStatus(aStatus) || !readStatus(bStatus)) {
        reason = "truncated company status in snapshot";
        return false;
    }
    const auto validStatus = [](const WorldMapSnapshot::CompanyStatus& status) {
        if (status.revision == 0)
            return status.money == 0 && status.food == 0 && status.ammo == 0 &&
                   status.parts == 0 && status.medicine == 0 && status.brothers == 0;
        return status.money <= 1000000000 && status.food <= 1000000 &&
               status.ammo <= 1000000 && status.parts <= 1000000 &&
               status.medicine <= 1000000 && status.brothers <= 64;
    };
    if (!validStatus(aStatus) || !validStatus(bStatus)) {
        reason = "invalid company status in snapshot";
        return false;
    }
    using Party = protocol::PartyId;
    WorldMapSnapshot::Encounter aEncounter, bEncounter;
    if (bytes.size() == 136) {
        const auto readEncounter = [&bytes, &offset](WorldMapSnapshot::Encounter& item) {
            std::uint8_t authority = 0;
            if (!readU64(bytes, offset, item.id) || !readU32(bytes, offset, item.opponentId) ||
                !readU8(bytes, offset, item.entry) || !readU8(bytes, offset, item.edge) ||
                !readU8(bytes, offset, authority) || authority > 1) return false;
            item.authority = static_cast<Party>(authority);
            if (item.id == 0) return item == WorldMapSnapshot::Encounter{};
            return item.opponentId != 0 && item.entry <= 2 &&
                (item.entry == 2 ? item.edge >= 1 && item.edge <= 4 : item.edge == 0);
        };
        if (battleActive || !readEncounter(aEncounter) || !readEncounter(bEncounter) ||
            (aEncounter.id == 0 && bEncounter.id == 0)) {
            reason = "invalid scoped encounter record";
            return false;
        }
        const bool shared = aEncounter.id != 0 && aEncounter.id == bEncounter.id;
        const bool inconsistent = shared
            ? aEncounter.opponentId != bEncounter.opponentId ||
              aEncounter.authority != bEncounter.authority ||
              (aEncounter.entry == 0 && bEncounter.entry == 0) ||
              (aEncounter.entry == 0 && aEncounter.authority != Party::A) ||
              (bEncounter.entry == 0 && bEncounter.authority != Party::B)
            : (aEncounter.id != 0 && aEncounter.authority != Party::A) ||
              (bEncounter.id != 0 && bEncounter.authority != Party::B) ||
              (aEncounter.id != 0 && aEncounter.opponentId == bEncounter.opponentId);
        if (inconsistent) {
            reason = "inconsistent scoped encounters";
            return false;
        }
    }
    snapshot = WorldMapSnapshot{seed, tick, std::bit_cast<std::int32_t>(ax),
                                std::bit_cast<std::int32_t>(ay),
                                std::bit_cast<std::int32_t>(bx),
                                std::bit_cast<std::int32_t>(by), battleActive != 0,
                                static_cast<std::uint8_t>(worldFlags & 3u),
                                aStatus, bStatus, (worldFlags & 4u) != 0,
                                aEncounter, bEncounter};
    return true;
}

bool validWorldDataKind(WorldDataKind kind) {
    return kind == WorldDataKind::Npc || kind == WorldDataKind::Contract ||
           kind == WorldDataKind::Roster || kind == WorldDataKind::NpcPayloadSet ||
           kind == WorldDataKind::NpcEntityStream || kind == WorldDataKind::HostileMap;
}

std::uint16_t worldDataChunkCount(std::size_t bytes) {
    if (bytes > kMaxWorldDataBytes) return 0;
    return static_cast<std::uint16_t>(
        std::max<std::size_t>(1, (bytes + kWorldDataChunkBytes - 1) /
                                    kWorldDataChunkBytes));
}

bool makeWorldDataChunk(WorldDataKind kind, std::uint64_t revision,
                        std::string_view text, std::uint16_t index,
                        WorldDataChunk& chunk, std::string& reason) {
    reason.clear();
    const auto count = worldDataChunkCount(text.size());
    if (!validWorldDataKind(kind) || revision == 0 || count == 0 || index >= count) {
        reason = "invalid world-data kind, revision, size or chunk index";
        return false;
    }
    const auto start = static_cast<std::size_t>(index) * kWorldDataChunkBytes;
    const auto length = std::min(kWorldDataChunkBytes, text.size() - start);
    chunk = WorldDataChunk{kind, revision, static_cast<std::uint32_t>(text.size()),
                           index, count, {}};
    if (length != 0) {
        const auto* begin = reinterpret_cast<const std::uint8_t*>(text.data() + start);
        chunk.data.assign(begin, begin + length);
    }
    return true;
}

std::vector<std::uint8_t> encodeWorldDataChunk(const WorldDataChunk& chunk) {
    std::vector<std::uint8_t> bytes;
    bytes.reserve(17 + chunk.data.size());
    appendU8(bytes, static_cast<std::uint8_t>(chunk.kind));
    appendU64(bytes, chunk.revision);
    appendU32(bytes, chunk.totalBytes);
    appendU16(bytes, chunk.index);
    appendU16(bytes, chunk.count);
    bytes.insert(bytes.end(), chunk.data.begin(), chunk.data.end());
    return bytes;
}

bool decodeWorldDataChunk(std::span<const std::uint8_t> bytes,
                          WorldDataChunk& chunk, std::string& reason) {
    reason.clear();
    if (bytes.size() < 17 || bytes.size() > 17 + kWorldDataChunkBytes) {
        reason = "invalid world-data chunk length";
        return false;
    }
    std::size_t offset = 0;
    std::uint8_t rawKind = 0;
    std::uint64_t revision = 0;
    std::uint32_t total = 0;
    std::uint16_t index = 0;
    std::uint16_t count = 0;
    if (!readU8(bytes, offset, rawKind) || !readU64(bytes, offset, revision) ||
        !readU32(bytes, offset, total) || !readU16(bytes, offset, index) ||
        !readU16(bytes, offset, count) ||
        !validWorldDataKind(static_cast<WorldDataKind>(rawKind)) || revision == 0 ||
        count != worldDataChunkCount(total) || index >= count) {
        reason = "invalid world-data chunk header";
        return false;
    }
    const auto start = static_cast<std::size_t>(index) * kWorldDataChunkBytes;
    const auto expected = std::min(kWorldDataChunkBytes,
                                   static_cast<std::size_t>(total) - start);
    if (bytes.size() - offset != expected) {
        reason = "world-data chunk size does not match index and total";
        return false;
    }
    chunk = WorldDataChunk{static_cast<WorldDataKind>(rawKind), revision,
                           total, index, count, {}};
    chunk.data.assign(bytes.begin() + static_cast<std::ptrdiff_t>(offset), bytes.end());
    return true;
}

const WorldDataDocument& WorldDataReassembler::document(WorldDataKind kind) const {
    static const WorldDataDocument empty{};
    if (!validWorldDataKind(kind)) return empty;
    return documents_[static_cast<std::size_t>(kind) - 1];
}

bool WorldDataReassembler::accept(const WorldDataChunk& chunk, bool& completed,
                                  std::string& reason) {
    completed = false;
    reason.clear();
    const auto count = worldDataChunkCount(chunk.totalBytes);
    if (!validWorldDataKind(chunk.kind) || chunk.revision == 0 ||
        count == 0 || chunk.count != count || chunk.index >= count) {
        reason = "invalid world-data chunk metadata";
        return false;
    }
    const auto start = static_cast<std::size_t>(chunk.index) * kWorldDataChunkBytes;
    const auto expected = std::min(kWorldDataChunkBytes,
                                   static_cast<std::size_t>(chunk.totalBytes) - start);
    if (chunk.data.size() != expected) {
        reason = "invalid world-data chunk body";
        return false;
    }
    const auto slot = static_cast<std::size_t>(chunk.kind) - 1;
    auto& document = documents_[slot];
    if (chunk.revision < document.revision) return true;
    if (chunk.revision == document.revision) {
        if (chunk.totalBytes != document.text.size() ||
            !std::equal(chunk.data.begin(), chunk.data.end(),
                        document.text.begin() + static_cast<std::ptrdiff_t>(start))) {
            reason = "conflicting completed world-data revision";
            return false;
        }
        completed = true; // re-acknowledge a repeated completed revision
        return true;
    }
    auto& assembly = assemblies_[slot];
    if (chunk.revision < assembly.revision) return true;
    if (chunk.revision > assembly.revision) {
        assembly = {};
        assembly.revision = chunk.revision;
        assembly.totalBytes = chunk.totalBytes;
        assembly.count = chunk.count;
        assembly.parts.resize(chunk.count);
        assembly.seen.assign(chunk.count, false);
    } else if (assembly.totalBytes != chunk.totalBytes || assembly.count != chunk.count) {
        reason = "world-data revision has conflicting metadata";
        return false;
    }
    if (assembly.seen[chunk.index]) {
        if (assembly.parts[chunk.index] != chunk.data) {
            reason = "conflicting duplicate world-data chunk";
            return false;
        }
        return true;
    }
    assembly.parts[chunk.index] = chunk.data;
    assembly.seen[chunk.index] = true;
    ++assembly.received;
    if (assembly.received != assembly.count) return true;
    std::string text;
    text.reserve(assembly.totalBytes);
    for (const auto& part : assembly.parts)
        if (!part.empty())
            text.append(reinterpret_cast<const char*>(part.data()), part.size());
    if (text.size() != assembly.totalBytes) {
        reason = "reassembled world-data length mismatch";
        return false;
    }
    if (text.find('\0') != std::string::npos) {
        reason = "world-data text contains binary NUL";
        return false;
    }
    document = WorldDataDocument{assembly.revision, std::move(text)};
    assembly = {};
    completed = true;
    return true;
}

UdpPeer::~UdpPeer() {
    if (socket_ != INVALID_SOCKET) closesocket(socket_);
    if (winsockReady_) WSACleanup();
}

bool UdpPeer::open(std::uint16_t port, std::string& reason, bool listenOnLan) {
    return open(port, reason, listenOnLan, {});
}

bool UdpPeer::open(std::uint16_t port, std::string& reason, bool listenOnLan,
                   std::string_view bindIPv4) {
    if (!isCoopBindAllowed(bindIPv4, listenOnLan)) {
        reason = "select one matching local IPv4 interface; wildcard and public binds are disabled";
        return false;
    }
    reason.clear();
    if (socket_ != INVALID_SOCKET) {
        reason = "UDP peer is already open";
        return false;
    }
    WSADATA data{};
    if (WSAStartup(MAKEWORD(2, 2), &data) != 0) {
        reason = socketError("WSAStartup");
        return false;
    }
    winsockReady_ = true;
    socket_ = ::socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
    if (socket_ == INVALID_SOCKET) {
        reason = socketError("socket");
        WSACleanup();
        winsockReady_ = false;
        return false;
    }
    sockaddr_in address{};
    address.sin_family = AF_INET;
    address.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    if (!bindIPv4.empty()) {
        const std::string text(bindIPv4);
        inet_pton(AF_INET, text.c_str(), &address.sin_addr);
    }
    address.sin_port = htons(port);
    if (bind(socket_, reinterpret_cast<const sockaddr*>(&address), sizeof(address)) == SOCKET_ERROR) {
        reason = socketError("bind");
        closesocket(socket_);
        socket_ = INVALID_SOCKET;
        WSACleanup();
        winsockReady_ = false;
        return false;
    }
    sockaddr_in actual{};
    int actualSize = sizeof(actual);
    if (getsockname(socket_, reinterpret_cast<sockaddr*>(&actual), &actualSize) == SOCKET_ERROR) {
        reason = socketError("getsockname");
        closesocket(socket_);
        socket_ = INVALID_SOCKET;
        WSACleanup();
        winsockReady_ = false;
        return false;
    }
    port_ = ntohs(actual.sin_port);
    return true;
}

bool UdpPeer::sendLoopback(std::uint16_t targetPort, const Frame& frame,
                           std::string& reason) const {
    return sendTo(Endpoint{htonl(INADDR_LOOPBACK), targetPort}, frame, reason);
}

bool UdpPeer::sendTo(const Endpoint& target, const Frame& frame,
                     std::string& reason) const {
    reason.clear();
    if (socket_ == INVALID_SOCKET) {
        reason = "UDP peer is not open";
        return false;
    }
    if (target.ipv4 == 0 || target.port == 0) {
        reason = "invalid UDP destination";
        return false;
    }
    const auto bytes = encodeFrame(frame);
    if (bytes.size() > 65507) {
        reason = "frame exceeds the UDP payload limit";
        return false;
    }
    sockaddr_in destination{};
    destination.sin_family = AF_INET;
    destination.sin_addr.s_addr = target.ipv4;
    destination.sin_port = htons(target.port);
    const int sent = sendto(socket_, reinterpret_cast<const char*>(bytes.data()),
                            static_cast<int>(bytes.size()), 0,
                            reinterpret_cast<const sockaddr*>(&destination), sizeof(destination));
    if (sent != static_cast<int>(bytes.size())) {
        reason = socketError("sendto");
        return false;
    }
    return true;
}

bool UdpPeer::receive(Frame& frame, int timeoutMilliseconds, std::string& reason) const {
    std::uint16_t ignoredSourcePort = 0;
    return receiveFrom(frame, ignoredSourcePort, timeoutMilliseconds, reason);
}

bool UdpPeer::receiveFrom(Frame& frame, std::uint16_t& sourcePort,
                          int timeoutMilliseconds, std::string& reason) const {
    sourcePort = 0;
    Endpoint source;
    if (!receiveFrom(frame, source, timeoutMilliseconds, reason)) return false;
    if (source.ipv4 != htonl(INADDR_LOOPBACK)) {
        reason = "packet did not come from loopback";
        return false;
    }
    sourcePort = source.port;
    return true;
}

bool UdpPeer::receiveFrom(Frame& frame, Endpoint& sourceEndpoint,
                          int timeoutMilliseconds, std::string& reason) const {
    return receiveFrom(frame, sourceEndpoint, timeoutMilliseconds, reason, {});
}

bool UdpPeer::receiveFrom(Frame& frame, Endpoint& sourceEndpoint,
                          int timeoutMilliseconds, std::string& reason, Endpoint allowed) const {
    reason.clear();
    sourceEndpoint = {};
    if (socket_ == INVALID_SOCKET) {
        reason = "UDP peer is not open";
        return false;
    }
    fd_set readSet;
    FD_ZERO(&readSet);
    FD_SET(socket_, &readSet);
    timeval timeout{};
    timeout.tv_sec = timeoutMilliseconds / 1000;
    timeout.tv_usec = (timeoutMilliseconds % 1000) * 1000;
    const int ready = select(0, &readSet, nullptr, nullptr, &timeout);
    if (ready == 0) {
        reason = "receive timeout";
        return false;
    }
    if (ready == SOCKET_ERROR) {
        reason = socketError("select");
        return false;
    }
    std::array<std::uint8_t, 65535> buffer{};
    sockaddr_in source{};
    int sourceSize = sizeof(source);
    const int received = recvfrom(socket_, reinterpret_cast<char*>(buffer.data()),
                                  static_cast<int>(buffer.size()), 0,
                                  reinterpret_cast<sockaddr*>(&source), &sourceSize);
    if (received == SOCKET_ERROR) {
        reason = socketError("recvfrom");
        return false;
    }
    if (source.sin_family != AF_INET) {
        reason = "packet is not IPv4";
        return false;
    }
    sourceEndpoint = Endpoint{source.sin_addr.s_addr, ntohs(source.sin_port)};
    if ((allowed.ipv4 != 0 && allowed.ipv4 != sourceEndpoint.ipv4) ||
        (allowed.port != 0 && allowed.port != sourceEndpoint.port)) {
        reason = "peer filtered before decoding";
        return false;
    }
    return decodeFrame(std::span<const std::uint8_t>(buffer.data(), static_cast<std::size_t>(received)),
                       frame, reason);
}

} // namespace bbcoop::transport
