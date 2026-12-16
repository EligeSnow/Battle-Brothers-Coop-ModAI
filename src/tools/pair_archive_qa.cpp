// An offline pair-archive adapter for completed, verified QA scenario saves.
// This is not a live save barrier; zero counters mark the lack of a frontier.
#include "checkpoint.hpp"

#include <filesystem>
#include <fstream>
#include <iostream>
#include <string>
#include <string_view>

namespace fs = std::filesystem;
namespace p = bbcoop::persistence;

namespace {
constexpr wchar_t kRoot[] = LR"(C:\Games\Battle Brothers - COOP TEST\local\coop-campaign-1.5.0.15-build\qa-runs)";
constexpr wchar_t kHost[] = LR"(A\profile\Documents\Battle Brothers\savegames\bbcoop_qa_campaign_result_A.sav)";
constexpr wchar_t kGuest[] = LR"(B\profile\Documents\Battle Brothers\savegames\bbcoop_qa_campaign_result_B.sav)";
constexpr std::string_view kHash = "9BE89DBE2D4F893A8E2A82FF9B96B9F6A40377A3C3FAD3AE9021746EAD8BBC53";

constexpr std::uint8_t hex(char ch) {
    return static_cast<std::uint8_t>(ch <= '9' ? ch - '0' : ch - 'A' + 10);
}

p::Identity offlinePairIdentity(std::uint64_t clock) {
    p::Identity id{};
    id.seed = 20261206;
    id.worldTick = clock;
    id.sequence = 1; // One offline generation per run, not a network sequence.
    for (std::size_t i = 0; i < id.executableHash.size(); ++i)
        id.executableHash[i] = static_cast<std::uint8_t>((hex(kHash[2 * i]) << 4) | hex(kHash[2 * i + 1]));
    return id;
}

bool directQaRun(const fs::path& run) {
    const auto name = run.filename().wstring();
    if (name.size() != 20 || name[8] != L'-' || name[15] != L'-')
        return false;
    for (std::size_t i = 0; i < name.size(); ++i)
        if (i != 8 && i != 15 && (name[i] < L'0' || name[i] > L'9'))
            return false;
    std::error_code ec;
    return fs::equivalent(run.parent_path(), fs::path(kRoot), ec) && !ec;
}
bool sameFileBytes(const fs::path& a, const fs::path& b) {
    constexpr std::uintmax_t maxBytes = 32u * 1024u * 1024u;
    const auto size = fs::file_size(a);
    if (size == 0 || size > maxBytes || fs::file_size(b) != size) return false;
    std::ifstream left(a, std::ios::binary), right(b, std::ios::binary);
    if (!left || !right) return false;
    std::array<char, 8192> x{}, y{};
    for (auto remaining = size; remaining > 0;) {
        const auto count = static_cast<std::streamsize>(
            remaining < static_cast<std::uintmax_t>(x.size()) ? remaining : x.size());
        if (!left.read(x.data(), count) || !right.read(y.data(), count)) return false;
        for (std::streamsize i = 0; i < count; ++i) {
            const auto idx = static_cast<std::size_t>(i);
            if (x[idx] != y[idx]) return false;
        }
        remaining -= static_cast<std::uintmax_t>(count);
    }
    return true;
}

bool directReceivedFixture(const fs::path& input) {
    const auto parent = input.parent_path();
    const auto name = parent.filename().wstring();
    constexpr std::wstring_view prefix = L"bootstrap-transfer-";
    if (input.filename() != L"received-host.sav" ||
        !name.starts_with(prefix) || name.size() != prefix.size() + 32u) return false;
    for (wchar_t c : std::wstring_view(name).substr(prefix.size())) {
        if (!((c >= L'0' && c <= L'9') || (c >= L'a' && c <= L'f'))) return false;
    }
    return parent.parent_path() == fs::canonical(kRoot).parent_path() &&
        fs::canonical(input) == input && fs::is_regular_file(input);
}
} // namespace

int wmain(int argc, wchar_t** argv) try {
   if (argc < 3 || argc > 5) {
        std::cerr << "usage: bb-coop-pair-archive-qa (commit|verify|commit-received|commit-journey|verify-journey|commit-journey-received) <finished-QA-run> [0|1|2] [verified-guest-wire-file]\n";
        return 2;
    }
    const std::wstring_view action = argv[1];
    const bool journey = action == L"commit-journey" || action == L"verify-journey" ||
                         action == L"commit-journey-received";
    const bool usesWire = action == L"commit-received" || action == L"commit-journey-received";
    if ((action != L"commit" && action != L"verify" && !usesWire && !journey) ||
            (usesWire != (argc == 5)) || (journey && argc < 4)) {
        std::cerr << "invalid offline pair action\n";
        return 2;
    }
    std::uint64_t clock = 0;
    if (argc >= 4) {
        const std::wstring_view tick = argv[3];
        if (tick != L"0" && tick != L"1" && tick != L"2") {
            std::cerr << "the offline QA pair supports only the proven logical ticks 0, 1 and 2\n";
            return 2;
        }
        clock = static_cast<std::uint64_t>(tick.front() - L'0');
    }
    const auto run = fs::canonical(argv[2]);
    if (!directQaRun(run) || !fs::is_regular_file(run / "manifest.json")) {
        std::cerr << "pair archive is restricted to direct isolated QA runs\n";
        return 2;
    }
    const auto root = run / "offline-checkpoint";
    if (fs::exists(root) && fs::canonical(root).parent_path() != run) {
        std::cerr << "pair archive root cannot redirect outside its test run\n";
        return 2;
    }

    auto identity = offlinePairIdentity(clock);
    p::Checkpoint c;
    std::string reason;
    if (journey) {
        p::Checkpoint previous;
        if (clock != 1 || !p::verify(root, 1, identity.seed, identity.executableHash, previous, reason) ||
            previous.identity != identity) {
            std::cerr << "the journey requires an intact first post-battle checkpoint\n";
            return 1;
        }
        identity.sequence = 2;  // A distinct offline generation; it never replaces the earlier pair.
    }
    if (action == L"commit" || usesWire || action == L"commit-journey") {
        const fs::path hostRelative = journey ? LR"(A\profile\Documents\Battle Brothers\savegames\bbcoop_qa_campaign_journey_A.sav)" :
            clock == 2 ? LR"(A\profile\Documents\Battle Brothers\savegames\bbcoop_qa_campaign_result2_A.sav)" : kHost;
        const fs::path guestRelative = journey ? LR"(B\profile\Documents\Battle Brothers\savegames\bbcoop_qa_campaign_journey_B.sav)" :
            clock == 2 ? LR"(B\profile\Documents\Battle Brothers\savegames\bbcoop_qa_campaign_result2_B.sav)" : kGuest;
        const auto host = fs::canonical(run / hostRelative);
        const auto guest = fs::canonical(run / guestRelative);
        if (host != run / hostRelative || guest != run / guestRelative) {
            std::cerr << "source QA profiles may not be redirected\n";
            return 1;
        }
        auto guestInput = guest;
        if (usesWire) {
            const fs::path requested = argv[4];
            if (!directReceivedFixture(requested) || !sameFileBytes(guest, requested)) {
                std::cerr << "received guest bytes do not match the reviewed isolated save\n";
                return 1;
            }
            guestInput = requested;
        }
        if (!p::commit(root, host, guestInput, identity, c, reason)) {
            std::cerr << "offline pair commit refused: " << reason << "\n";
            return 1;
        }
    }
    if (!p::verify(root, identity.sequence, identity.seed, identity.executableHash, c, reason) ||
        c.identity != identity || fs::canonical(c.directory) != c.directory ||
        fs::canonical(c.hostSave) != c.hostSave || fs::canonical(c.guestSave) != c.guestSave) {
        std::cerr << "offline pair verification refused: " << reason << "\n";
        return 1;
    }
    std::cout << "BB_QA_OFFLINE_PAIR_VERIFIED hostBytes=" << c.hostSize
              << " guestBytes=" << c.guestSize << " clock=" << c.identity.worldTick
              << " generation=" << c.identity.sequence << (usesWire ? " guestSource=network" : "") << '\n';
    return 0;
} catch (const std::exception& e) {
    std::cerr << "offline pair archive refused: " << e.what() << '\n';
    return 1;
}
