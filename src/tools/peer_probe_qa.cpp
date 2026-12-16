// Two-peer connectivity preflight for the co-op prototype. It transfers only
// fixed synthetic messages; it never opens game saves or starts the game.
#include "../session/network_session.hpp"

#include <Windows.h>
#include <array>
#include <chrono>
#include <cstdint>
#include <iostream>
#include <stdexcept>
#include <string>
#include <string_view>

namespace {
using namespace std::chrono_literals;
using Clock = std::chrono::steady_clock;
using bbcoop::session::GuestSession;
using bbcoop::session::HostSession;
using bbcoop::session::PollResult;
using bbcoop::transport::WorldDataKind;

constexpr std::uint64_t kSeed = 88120261216;
constexpr std::string_view kOffer = "NPSB1;rev=0;BB_PEER_PROBE1;seed=88120261216";
constexpr std::string_view kResult = "NPSB1;rev=0;BB_PEER_PROBE_ACK1;seed=88120261216";
constexpr std::string_view kAnswer = "QC1;seed=88120261216;rev=1;offer=1;nonce=1";

void require(bool ok, const char* message) {
    if (!ok) throw std::runtime_error(message);
}

std::string sessionSecret() {
    std::array<char, 65> buffer{};
    const auto length = GetEnvironmentVariableA("BBCOOP_PEER_PROBE_KEY", buffer.data(),
                                                  static_cast<DWORD>(buffer.size()));
    require(length == 64, "missing or invalid temporary peer probe key");
    for (std::size_t i = 0; i < length; ++i) {
        const auto c = buffer[i];
        require((c >= '0' && c <= '9') || (c >= 'A' && c <= 'F') ||
                (c >= 'a' && c <= 'f'), "temporary peer probe key is not hexadecimal");
    }
    const std::string key(buffer.data(), length);
    SecureZeroMemory(buffer.data(), sizeof(buffer));
    return key;
}

std::string address(std::wstring_view raw) {
    std::string result;
    for (const auto c : raw) {
        require((c >= L'0' && c <= L'9') || c == L'.', "one explicit numeric IPv4 address is required");
        result.push_back(static_cast<char>(c));
    }
    require(!result.empty(), "expected a numeric IPv4 address");
    return result;
}

std::uint16_t portNumber(std::wstring_view raw, bool allowEphemeral) {
    require(!raw.empty() && raw.size() <= 5 && (raw.size() == 1 || raw[0] != L'0'),
            "invalid peer probe port");
    unsigned number = 0;
    for (const auto c : raw) {
        require(c >= L'0' && c <= L'9', "invalid peer probe port");
        number = number * 10u + static_cast<unsigned>(c - L'0');
    }
    require(number <= 65535u && (number != 0 || allowEphemeral), "invalid peer probe port");
    return static_cast<std::uint16_t>(number);
}

void hostProbe(std::string_view local, std::string_view peer, std::uint16_t port,
               bool privateMode) {
    HostSession host;
    std::string reason;
    require(host.open(port, kSeed, sessionSecret(), privateMode, reason, local, peer),
            "could not bind the host probe to the requested interface and port");
    std::cout << "BB_PEER_PROBE_READY port=" << host.port() << '\n' << std::flush;
    const auto deadline = Clock::now() + (privateMode ? 45s : 18s);
    bool began = false, answered = false, responded = false;
    while (Clock::now() < deadline) {
        require(host.poll(100, reason) != PollResult::Error,
                "host rejected the peer handshake or a synthetic proof frame");
        if (!began && host.clientJoined()) {
            require(host.publishWorldData(WorldDataKind::NpcEntityStream,
                                          std::string(kOffer), reason),
                    "could not queue the host probe message");
            began = true;
        }
        std::string got;
        if (began && host.takeGuestTactical(got)) {
            require(got == kAnswer && !answered, "guest did not send the expected synthetic proof");
            answered = true;
        }
        // UDP may deliver the guest proof before the acknowledgement.
        if (answered && !responded && host.worldDataAckedRevision(WorldDataKind::NpcEntityStream) == 1) {
            require(host.publishWorldData(WorldDataKind::NpcEntityStream,
                                          std::string(kResult), reason),
                    "could not queue the final host receipt");
            responded = true;
        }
        if (responded && host.worldDataAckedRevision(WorldDataKind::NpcEntityStream) == 2) {
            std::cout << "BB_PEER_PROBE_HOST=PASS\n";
            return;
        }
    }
    throw std::runtime_error("host timed out waiting for the authenticated guest");
}

void guestProbe(std::string_view local, std::string_view peer, std::uint16_t port,
                bool privateMode) {
    GuestSession guest;
    std::string reason;
    require(guest.open(0, peer, port, kSeed, sessionSecret(), reason, local),
            "could not bind the guest probe to the requested interface");
    const auto deadline = Clock::now() + (privateMode ? 45s : 18s);
    auto retry = Clock::now() + 1s;
    bool answered = false, received = false;
    auto finishAfter = deadline;
    while (Clock::now() < deadline) {
        require(guest.poll(100, reason) != PollResult::Error,
                "guest rejected the host handshake or a synthetic proof frame");
        if (!guest.joined() && Clock::now() >= retry) {
            require(guest.retryJoin(reason), "guest could not retry the host handshake");
            retry = Clock::now() + 1s;
        }
        std::string doc;
        while (guest.popNpcEntityStream(doc)) {
            if (!answered) {
                require(doc == kOffer, "unexpected host probe document");
                require(guest.publishGuestTactical(std::string(kAnswer), reason),
                        "could not queue the guest probe receipt");
                answered = true;
            } else {
                require(doc == kResult && !received, "unexpected final host receipt");
                received = true;
                finishAfter = Clock::now() + 1s;
            }
        }
        if (received && Clock::now() >= finishAfter) {
            std::cout << "BB_PEER_PROBE_GUEST=PASS\n";
            return;
        }
    }
    throw std::runtime_error("guest timed out waiting for the authenticated host");
}
} // namespace

int wmain(int argc, wchar_t** argv) try {
    require(argc == 6, "usage: peer-probe (host|guest|validate) (private|loopback) local-ip peer-ip port");
    const std::wstring_view role = argv[1], mode = argv[2];
    require(role == L"host" || role == L"guest" || role == L"validate", "invalid probe role");
    require(mode == L"private" || mode == L"loopback", "invalid probe scope");
    const bool privateMode = mode == L"private";
    const auto local = address(argv[3]), peer = address(argv[4]);
    require(local != peer, "host and guest must use distinct addresses");
    require(privateMode ? bbcoop::transport::isPrivateCoopPair(local, peer) :
                (bbcoop::transport::isCoopBindAllowed(local, false) &&
                 bbcoop::transport::isCoopBindAllowed(peer, false)),
            "IPv4 address is outside the selected test scope");
    if (role == L"validate") {
        std::cout << "BB_PEER_PROBE_SCOPE=PASS no packets sent\n";
        return 0;
    }
    const auto port = portNumber(argv[5], role == L"host" && !privateMode);
    if (role == L"host") hostProbe(local, peer, port, privateMode);
    else guestProbe(local, peer, port, privateMode);
    return 0;
} catch (const std::exception& e) {
    std::cerr << "BB_PEER_PROBE_FAILED: " << e.what() << '\n';
    return 1;
}
