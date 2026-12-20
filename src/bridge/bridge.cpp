// Native bridge for the exact GOG Battle Brothers 1.5.0.15 test build.
//
// This DLL is deliberately version-locked and fails closed. It is not a
// generic injector and does not alter game files. The explicit test launcher
// initializes the hook before resuming the game. The hook mounts only its
// sibling `mod` directory through the game's own PhysFS instance.

#include <windows.h>
#include <ShlObj.h>

#include "../session/coop_host.hpp"
#include "../session/network_session.hpp"

#include <array>
#include <atomic>
#include <charconv>
#include <chrono>
#include <cstdint>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <limits>
#include <map>
#include <memory>
#include <mutex>
#include <sstream>
#include <string>
#include <string_view>
#include <system_error>
#include <vector>

static_assert(sizeof(void*) == 4, "The exact-build bridge must be x86");

namespace
{
constexpr std::uintptr_t kOriginalImageBase = 0x00400000;
constexpr std::uintptr_t kScriptBridgeInitialiseVa = 0x00535540;
constexpr std::uintptr_t kPhysfsIsInitialisedVa = 0x00428710;
constexpr std::uintptr_t kPhysfsMountVa = 0x004299F0;
constexpr std::uintptr_t kSqPushObjectVa = 0x00587BB0;
constexpr std::uintptr_t kSqPushStringVa = 0x00585D30;
constexpr std::uintptr_t kSqNewClosureVa = 0x005865F0;
constexpr std::uintptr_t kSqNewSlotVa = 0x00587180;
constexpr std::uintptr_t kSqPopVa = 0x00590990;
constexpr std::size_t kDetourLength = 6;

// First instructions of the ScriptBridge initialiser in GOG 1.5.0.15:
// 55 8B EC 83 E4 F8 51 53 56 57 8B F1
// The bridge refuses to patch if a different game build, loader, or mod has
// changed this sequence.
constexpr std::array<BYTE, 12> kScriptBridgeSignature = {
    0x55, 0x8B, 0xEC, 0x83, 0xE4, 0xF8, 0x51, 0x53, 0x56, 0x57, 0x8B, 0xF1};

using ScriptBridgeInitialise = void(__thiscall*)(void* self);
using PhysfsIsInitialised = int(__cdecl*)();
using PhysfsMount = int(__cdecl*)(const char* newDirectory, const char* mountPoint,
                                  int appendToSearchPath);
using ShGetFolderPathAFunction = HRESULT(WINAPI*)(HWND, int, HANDLE, DWORD, LPSTR);

HMODULE gBridgeModule = nullptr;
ScriptBridgeInitialise gOriginalScriptBridgeInitialise = nullptr;
std::once_flag gScriptBridgeReady;
ShGetFolderPathAFunction gOriginalShGetFolderPathA = nullptr;
std::string gIsolatedDocumentsPath;
std::mutex gHostMutex;
std::unique_ptr<bbcoop::session::HostAuthority> gHost;
std::unique_ptr<bbcoop::session::HostSession> gNetworkHost;
std::unique_ptr<bbcoop::session::GuestSession> gNetworkGuest;
std::uint64_t gLocalRequestSequence = 1;
bbcoop::protocol::PartyId gLocalParty = bbcoop::protocol::PartyId::A;
enum class SessionMode { Development, Host, Guest
};
struct SessionSettings {
    SessionMode mode{SessionMode::Development};
    std::uint64_t seed{0};
    std::uint16_t port{0};
    std::uint16_t localPort{0};
    std::string hostIPv4, bindIPv4, peerIPv4;
    std::string sharedSecret;
    bool allowLan{false}, peerWatch{false};
};
SessionSettings gSettings;
struct PendingRequest {
    bool active{false};
    bbcoop::protocol::Event event{};
    std::uint64_t sequence{0};
    std::chrono::steady_clock::time_point lastSent{};
};
PendingRequest gPendingRequest;
std::vector<std::uint8_t> gLastAcknowledgedEvent;
std::chrono::steady_clock::time_point gLastJoinAttempt{};
std::string gLastNetworkError;
std::byte* gameAddress(std::uintptr_t originalVirtualAddress);
void bridgeLog(const std::string& message);

std::filesystem::path bridgeDirectory()
{
    std::array<wchar_t, 32768> moduleName{};
    const DWORD length = GetModuleFileNameW(gBridgeModule, moduleName.data(),
                                             static_cast<DWORD>(moduleName.size()));
    if (length == 0 || length >= moduleName.size()) return {};
    return std::filesystem::path(std::wstring(moduleName.data(), length)).parent_path();
}

bool parseUnsigned(std::string_view value, std::uint64_t& result)
{
    if (value.empty()) return false;
    const auto parsed = std::from_chars(value.data(), value.data() + value.size(), result);
    return parsed.ec == std::errc{} && parsed.ptr == value.data() + value.size();
}

bool loadSessionSettings(SessionSettings& result, std::string& reason)
{
    reason.clear();
    const auto directory = bridgeDirectory();
    if (directory.empty()) { reason = "bridge directory is unavailable"; return false; }
    const auto path = directory / L"coop-session.cfg";
    std::error_code fileError;
    if (!std::filesystem::exists(path, fileError))
    {
        if (fileError) { reason = "cannot inspect session configuration"; return false; }
        result = SessionSettings{}; // Explicit development-only default.
        return true;
    }
    std::ifstream input(path);
    if (!input) { reason = "cannot open session configuration"; return false; }
    std::map<std::string, std::string> values;
    std::string line;
    while (std::getline(input, line))
    {
        if (line.empty() || line[0] == '#') continue;
        const auto equals = line.find('=');
        if (equals == std::string::npos || equals == 0 || equals + 1 == line.size())
        {
            reason = "malformed session configuration line";
            return false;
        }
        const std::string key = line.substr(0, equals);
        const std::string value = line.substr(equals + 1);
        if (key != "mode" && key != "seed" && key != "port" && key != "local_port" &&
            key != "host" && key != "secret" && key != "secret_env" && key != "allow_lan" && key != "bind_ipv4" && key != "peer_ipv4" && key != "peer_watch")
        {
            reason = "unknown session configuration key";
            return false;
        }
        if (!values.emplace(key, value).second)
        {
            reason = "duplicate session configuration key";
            return false;
        }
    }
    if (input.bad()) { reason = "cannot read session configuration"; return false; }
    if (!values.contains("mode") || !values.contains("seed") ||
        !values.contains("port") || values.contains("secret") == values.contains("secret_env"))
    {
        reason = "session configuration is incomplete";
        return false;
    }
    if (values.at("mode") == "host") result.mode = SessionMode::Host;
    else if (values.at("mode") == "join") result.mode = SessionMode::Guest;
    else { reason = "session mode must be host or join"; return false; }
    std::uint64_t numeric = 0;
    if (!parseUnsigned(values.at("seed"), numeric) || numeric == 0)
    { reason = "invalid session seed"; return false; }
    result.seed = numeric;
    if (!parseUnsigned(values.at("port"), numeric) || numeric == 0 || numeric > 65535)
    { reason = "invalid session port"; return false; }
    result.port = static_cast<std::uint16_t>(numeric);
    if (values.contains("secret_env")) {
        if (values.at("secret_env") != "BBCOOP_SESSION_KEY") {
            reason = "only the Battle Brothers session key environment variable is allowed";
            return false;
        }
        std::array<char,65> temporary{};
        const DWORD length = GetEnvironmentVariableA("BBCOOP_SESSION_KEY", temporary.data(),
                                                     static_cast<DWORD>(temporary.size()));
        SetEnvironmentVariableA("BBCOOP_SESSION_KEY", nullptr);
        bool valid = length == 64;
        for (DWORD i = 0; valid && i < length; ++i) {
            const char ch = temporary[i];
            valid = (ch >= '0' && ch <= '9') || (ch >= 'A' && ch <= 'F') ||
                    (ch >= 'a' && ch <= 'f');
        }
        if (valid) result.sharedSecret.assign(temporary.data(), length);
        SecureZeroMemory(temporary.data(), temporary.size());
        if (!valid) {
            reason = "temporary session key must contain 64 hex digits";
            return false;
        }
    } else result.sharedSecret = values.at("secret");
    if (result.sharedSecret.size() < 32 || result.sharedSecret.size() > 256)
    { reason = "session secret must be 32 to 256 bytes"; return false; }
    if (values.contains("local_port"))
    {
        if (!parseUnsigned(values.at("local_port"), numeric) || numeric > 65535)
        { reason = "invalid local port"; return false; }
        result.localPort = static_cast<std::uint16_t>(numeric);
    }
    if (values.contains("allow_lan"))
    {
        if (values.at("allow_lan") == "true") result.allowLan = true;
        else if (values.at("allow_lan") != "false")
        { reason = "allow_lan must be true or false"; return false; }
    }
    if (values.contains("peer_watch")) {
        if (values.at("peer_watch") == "true") result.peerWatch = true;
        else if (values.at("peer_watch") != "false")
        { reason = "peer_watch must be true or false"; return false; }
    }
    if (values.contains("bind_ipv4")) result.bindIPv4 = values.at("bind_ipv4");
    if (values.contains("peer_ipv4")) result.peerIPv4 = values.at("peer_ipv4");
    if (result.mode == SessionMode::Guest)
    {
        if (result.allowLan || !result.peerIPv4.empty())
        { reason = "join mode cannot enable listening or configure a peer filter"; return false; }
        if (!values.contains("host") || values.at("host").empty())
        { reason = "join mode needs host IPv4"; return false; }
        result.hostIPv4 = values.at("host");
    }
    else if (values.contains("host"))
    { reason = "host mode cannot specify remote host"; return false; }
    return true;
}

HRESULT WINAPI isolatedShGetFolderPathA(HWND window, int csidl, HANDLE token,
                                        DWORD flags, LPSTR path)
{
    if ((csidl & 0xff) == CSIDL_PERSONAL)
    {
        if (path == nullptr || gIsolatedDocumentsPath.size() >= MAX_PATH) return E_FAIL;
        std::memcpy(path, gIsolatedDocumentsPath.c_str(), gIsolatedDocumentsPath.size() + 1);
        return S_OK;
    }
    return gOriginalShGetFolderPathA(window, csidl, token, flags, path);
}

bool isolateGameDocumentsPath()
{
    std::array<wchar_t, 32768> moduleName{};
    const DWORD length = GetModuleFileNameW(gBridgeModule, moduleName.data(),
                                             static_cast<DWORD>(moduleName.size()));
    if (length == 0 || length >= moduleName.size()) return false;
    const auto documents = std::filesystem::path(std::wstring(moduleName.data(), length))
                               .parent_path() / L"profile" / L"Documents";
    std::error_code error;
    std::filesystem::create_directories(documents / L"Battle Brothers", error);
    if (error) return false;
    gIsolatedDocumentsPath = documents.string();
    if (gIsolatedDocumentsPath.empty() || gIsolatedDocumentsPath.size() >= MAX_PATH)
        return false;

    auto* image = reinterpret_cast<std::byte*>(GetModuleHandleW(nullptr));
    const auto* dos = reinterpret_cast<const IMAGE_DOS_HEADER*>(image);
    if (dos->e_magic != IMAGE_DOS_SIGNATURE || dos->e_lfanew <= 0) return false;
    const auto* nt = reinterpret_cast<const IMAGE_NT_HEADERS32*>(image + dos->e_lfanew);
    if (nt->Signature != IMAGE_NT_SIGNATURE || nt->OptionalHeader.Magic != IMAGE_NT_OPTIONAL_HDR32_MAGIC)
        return false;
    const auto imports = nt->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT];
    if (imports.VirtualAddress == 0) return false;
    auto* descriptor = reinterpret_cast<IMAGE_IMPORT_DESCRIPTOR*>(image + imports.VirtualAddress);
    for (; descriptor->Name != 0; ++descriptor)
    {
        if (descriptor->OriginalFirstThunk == 0 || descriptor->FirstThunk == 0) continue;
        auto* names = reinterpret_cast<IMAGE_THUNK_DATA32*>(image + descriptor->OriginalFirstThunk);
        auto* slots = reinterpret_cast<IMAGE_THUNK_DATA32*>(image + descriptor->FirstThunk);
        for (; names->u1.AddressOfData != 0; ++names, ++slots)
        {
            if (IMAGE_SNAP_BY_ORDINAL32(names->u1.Ordinal)) continue;
            const auto* imported = reinterpret_cast<const IMAGE_IMPORT_BY_NAME*>(
                image + names->u1.AddressOfData);
            if (std::strcmp(reinterpret_cast<const char*>(imported->Name),
                            "SHGetFolderPathA") != 0) continue;
            DWORD oldProtection = 0;
            if (!VirtualProtect(slots, sizeof(*slots), PAGE_READWRITE, &oldProtection))
                return false;
            gOriginalShGetFolderPathA = reinterpret_cast<ShGetFolderPathAFunction>(
                static_cast<std::uintptr_t>(slots->u1.Function));
            slots->u1.Function = static_cast<DWORD>(
                reinterpret_cast<std::uintptr_t>(&isolatedShGetFolderPathA));
            DWORD ignored = 0;
            VirtualProtect(slots, sizeof(*slots), oldProtection, &ignored);
            return gOriginalShGetFolderPathA != nullptr;
        }
    }
    return false;
}

void sqPushString(void* vm, const char* value)
{
    const auto function = gameAddress(kSqPushStringVa);
    __asm {
        mov ecx, vm
        mov edx, value
        push -1
        mov eax, function
        call eax
        add esp, 4
    }
}

int __cdecl coopNativePing(void* vm)
{
    sqPushString(vm, "native-bridge-1");
    return 1;
}

int __cdecl coopNativeDescribeArg(void* vm)
{
    const auto* words = reinterpret_cast<const std::uint32_t*>(vm);
    const std::uint32_t stackAddress = words[0x18 / 4];
    const std::uint32_t top = words[0x24 / 4];
    const std::uint32_t base = words[0x28 / 4];
    if (stackAddress == 0 || top > 4096 || base > top || top - base < 2)
    {
        sqPushString(vm, "argument-unavailable");
        return 1;
    }
    const auto* argument = reinterpret_cast<const std::uint32_t*>(
        static_cast<std::uintptr_t>(stackAddress) + (base + 1) * 8);
    std::ostringstream result;
    result << "top=" << top << " base=" << base << " type=0x"
           << std::hex << argument[0];
    const std::string message = result.str();
    sqPushString(vm, message.c_str());
    return 1;
}

bool readNativeStringArgument(void* vm, std::string& value,
                              std::uint32_t maximumLength = 2048)
{
    const auto* words = reinterpret_cast<const std::uint32_t*>(vm);
    const std::uint32_t stackAddress = words[0x18 / 4];
    const std::uint32_t top = words[0x24 / 4];
    const std::uint32_t base = words[0x28 / 4];
    if (stackAddress == 0 || top > 4096 || base > top || top - base != 2)
        return false;
    const auto* argument = reinterpret_cast<const std::uint32_t*>(
        static_cast<std::uintptr_t>(stackAddress) + (base + 1) * 8);
    if (argument[0] != 0x08000010 || argument[1] == 0) return false;
    const auto* stringObject = reinterpret_cast<const std::byte*>(
        static_cast<std::uintptr_t>(argument[1]));
    std::uint32_t length = 0;
    std::memcpy(&length, stringObject + 0x14, sizeof(length));
    if (length > maximumLength) return false;
    value.assign(reinterpret_cast<const char*>(stringObject + 0x1c), length);
    return true;
}

int __cdecl coopNativeEcho(void* vm)
{
    std::string value;
    if (!readNativeStringArgument(vm, value)) value = "argument-invalid";
    sqPushString(vm, value.c_str());
    return 1;
}

int __cdecl coopNativeLocalPartyId(void* vm)
{
    sqPushString(vm, gLocalParty == bbcoop::protocol::PartyId::A ? "party_A" : "party_B");
    return 1;
}

int __cdecl coopNativeSessionSeed(void* vm)
{
    const std::string seed = std::to_string(gSettings.seed);
    sqPushString(vm, seed.c_str());
    return 1;
}

bool parseCoordinate(std::string_view text, std::int32_t& result)
{
    if (text.empty()) return false;
    const auto parsed = std::from_chars(text.data(), text.data() + text.size(), result);
    return parsed.ec == std::errc{} && parsed.ptr == text.data() + text.size();
}

bbcoop::protocol::Event moveEvent(std::int32_t x, std::int32_t y,
                                  bbcoop::protocol::PartyId party)
{
    bbcoop::protocol::Event event{};
    event.kind = bbcoop::protocol::EventKind::MoveCompany;
    event.actor = party;
    event.target = party;
    event.x = x;
    event.y = y;
    return event;
}

bool parseStatusReport(std::string_view text, bbcoop::protocol::Event& event)
{
    std::array<std::string_view, 8> fields{};
    std::size_t start = 0;
    for (std::size_t i = 0; i < fields.size(); ++i)
    {
        const auto end = text.find(';', start);
        if ((i + 1 == fields.size()) != (end == std::string_view::npos))
            return false;
        fields[i] = text.substr(start, end == std::string_view::npos ? end : end - start);
        if (end == std::string_view::npos)
        {
            start = text.size();
        }
        else start = end + 1;
    }
    if (start != text.size() || fields[0] != "A1" ||
        fields[1] != (gLocalParty == bbcoop::protocol::PartyId::A
                       ? "id=party_A" : "id=party_B")) return false;
    const auto parseField = [](std::string_view field, std::string_view prefix,
                               std::uint64_t maximum, std::uint64_t& value) {
        if (!field.starts_with(prefix)) return false;
        const auto digits = field.substr(prefix.size());
        return !(digits.size() > 1 && digits[0] == '0') &&
               parseUnsigned(digits, value) && value <= maximum;
    };
    std::uint64_t money = 0, food = 0, ammo = 0, parts = 0, medicine = 0, brothers = 0;
    if (!parseField(fields[2], "money=", 1000000000, money) ||
        !parseField(fields[3], "food=", 1000000, food) ||
        !parseField(fields[4], "ammo=", 1000000, ammo) ||
        !parseField(fields[5], "parts=", 1000000, parts) ||
        !parseField(fields[6], "medicine=", 1000000, medicine) ||
        !parseField(fields[7], "brothers=", 64, brothers)) return false;
    event = {};
    event.kind = bbcoop::protocol::EventKind::ReportCompanyStatus;
    event.actor = gLocalParty;
    event.target = gLocalParty;
    event.amount = static_cast<std::int64_t>(money);
    event.x = static_cast<std::int32_t>(food);
    event.y = static_cast<std::int32_t>(ammo);
    event.brotherId = static_cast<std::uint32_t>(parts);
    event.reportMedicine = static_cast<std::uint32_t>(medicine);
    event.reportBrothers = static_cast<std::uint32_t>(brothers);
    return true;
}

void pollNetworkLocked()
{
    using bbcoop::session::PollResult;
    std::string reason;
    if (gNetworkGuest && !gNetworkGuest->joined())
    {
        const auto now = std::chrono::steady_clock::now();
        if (now - gLastJoinAttempt >= std::chrono::seconds(1))
        {
            gLastJoinAttempt = now;
            if (!gNetworkGuest->retryJoin(reason) && reason != gLastNetworkError)
            {
                gLastNetworkError = reason;
                bridgeLog("Guest join retry failed: " + reason);
            }
        }
    }
    for (int i = 0; i < 16; ++i)
    {
        const auto result = gNetworkHost ? gNetworkHost->poll(0, reason)
            : gNetworkGuest ? gNetworkGuest->poll(0, reason) : PollResult::NoPacket;
        if (result == PollResult::NoPacket) break;
        if (result == PollResult::Error)
        {
            if (reason != gLastNetworkError)
            {
                gLastNetworkError = reason;
                bridgeLog("Network poll rejected packet: " + reason);
            }
            break;
        }
        gLastNetworkError.clear();
    }
}

bool currentWorldSnapshotLocked(bbcoop::transport::WorldMapSnapshot& state,
                                std::uint64_t& sequence)
{
    if (gHost)
    {
        state = gHost->worldMapSnapshot();
        sequence = gLocalRequestSequence;
        return true;
    }
    if (gNetworkHost)
    {
        state = gNetworkHost->snapshot();
        sequence = gNetworkHost->snapshotSequence();
        return true;
    }
    if (gNetworkGuest && gNetworkGuest->joined() &&
        gNetworkGuest->snapshotSequence() != 0)
    {
        state = gNetworkGuest->snapshot();
        sequence = gNetworkGuest->snapshotSequence();
        return true;
    }
    return false;
}

std::string publishLocalEventLocked(const bbcoop::protocol::Event& event)
{
    std::string reason;
    if (gHost)
    {
        bbcoop::transport::Frame response;
        const bool accepted = gHost->handleEvent(gLocalParty, gLocalRequestSequence++,
                                                  event, response, reason);
        return accepted ? "ACK" : "REJECT: " + reason;
    }
    if (gNetworkHost)
    {
        const bool accepted = gNetworkHost->publishHostEvent(
            gLocalRequestSequence++, event, reason);
        return accepted ? "ACK" : "REJECT: " + reason;
    }
    if (!gNetworkGuest) return "REJECT: session state unavailable";
    if (!gNetworkGuest->joined()) return "WAITING";

    const auto now = std::chrono::steady_clock::now();
    const auto encoded = bbcoop::transport::encodeEvent(event);
    if (gPendingRequest.active &&
        gNetworkGuest->lastAcknowledgedRequest() >= gPendingRequest.sequence)
    {
        gLastAcknowledgedEvent = bbcoop::transport::encodeEvent(gPendingRequest.event);
        gPendingRequest.active = false;
    }
    if (gPendingRequest.active &&
        gNetworkGuest->lastRejectedRequest() >= gPendingRequest.sequence)
    {
        const bool same = encoded == bbcoop::transport::encodeEvent(gPendingRequest.event);
        gPendingRequest.active = false;
        if (same) return "REJECT: " + gNetworkGuest->lastRejectReason();
    }
    if (gPendingRequest.active)
    {
        if (now - gPendingRequest.lastSent >= std::chrono::milliseconds(200))
        {
            if (!gNetworkGuest->sendEvent(gPendingRequest.sequence,
                    gPendingRequest.event, reason)) return "REJECT: " + reason;
            gPendingRequest.lastSent = now;
        }
        return encoded == bbcoop::transport::encodeEvent(gPendingRequest.event)
            ? "PENDING" : "WAITING";
    }
    if (encoded == gLastAcknowledgedEvent) return "ACK";
    const auto sequence = gLocalRequestSequence;
    if (!gNetworkGuest->sendEvent(sequence, event, reason)) return "REJECT: " + reason;
    ++gLocalRequestSequence;
    gPendingRequest = PendingRequest{true, event, sequence, now};
    return "PENDING";
}

int __cdecl coopNativePublishPosition(void* vm)
{
    std::string command;
    if (!readNativeStringArgument(vm, command))
    {
        sqPushString(vm, "REJECT: invalid position argument");
        return 1;
    }
    const auto comma = command.find(',');
    std::int32_t x = 0;
    std::int32_t y = 0;
    if (comma == std::string::npos || command.find(',', comma + 1) != std::string::npos ||
        !parseCoordinate(std::string_view(command).substr(0, comma), x) ||
        !parseCoordinate(std::string_view(command).substr(comma + 1), y))
    {
        sqPushString(vm, "REJECT: invalid position encoding");
        return 1;
    }

    std::string reply;
    {
        std::lock_guard lock(gHostMutex);
        reply = publishLocalEventLocked(moveEvent(x, y, gLocalParty));
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativePublishCompanyAssets(void* vm)
{
    std::string command;
    bbcoop::protocol::Event event;
    if (!readNativeStringArgument(vm, command) ||
        !parseStatusReport(command, event))
    {
        sqPushString(vm, "REJECT: invalid company status report");
        return 1;
    }
    std::string reply;
    {
        std::lock_guard lock(gHostMutex);
        reply = publishLocalEventLocked(event);
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeRemoteCompanyAssets(void* vm)
{
    std::string reply = "UNAVAILABLE";
    {
        std::lock_guard lock(gHostMutex);
        bbcoop::transport::WorldMapSnapshot snapshot;
        std::uint64_t sequence = 0;
        if (currentWorldSnapshotLocked(snapshot, sequence))
        {
            const auto& status = gLocalParty == bbcoop::protocol::PartyId::A
                ? snapshot.bStatus : snapshot.aStatus;
            if (status.revision != 0)
            {
                std::ostringstream result;
                result << "AS1;seq=" << status.revision << ";seed=" << snapshot.seed
                       << ";id=" << (gLocalParty == bbcoop::protocol::PartyId::A
                                      ? "party_B" : "party_A")
                       << ";money=" << status.money << ";food=" << status.food
                       << ";ammo=" << status.ammo << ";parts=" << status.parts
                       << ";medicine=" << status.medicine
                       << ";brothers=" << status.brothers;
                reply = result.str();
            }
        }
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeSetWorldReady(void* vm)
{
    bbcoop::protocol::Event event{};
    event.kind = bbcoop::protocol::EventKind::SetWorldReady;
    event.actor = gLocalParty;
    event.target = gLocalParty;
    event.amount = 1;
    std::string reply;
    {
        std::lock_guard lock(gHostMutex);
        reply = publishLocalEventLocked(event);
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

// Narrow authoritative game-world actions. A guest cannot send these through
// the bridge, and the protocol validates the role again on network receipt.
int __cdecl coopNativeWorldController(void* vm)
{
    using namespace bbcoop::protocol;
    std::string command;
    std::string reply = "REJECT: invalid world-control argument";
    if (readNativeStringArgument(vm, command, 32)) {
        Event e{};
        e.actor = PartyId::A;
        e.target = PartyId::A;
        bool valid = true;
        constexpr std::string_view advance = "advance:";
        if (command == "begin") e.kind = EventKind::BeginBattle;
        else if (command == "end") e.kind = EventKind::EndBattle;
        else if (command == "pause" || command == "resume") {
            e.kind = EventKind::SetWorldPaused;
            e.amount = command == "pause" ? 1 : 0;
        }
        else if (command.starts_with(advance)) {
            e.kind = EventKind::AdvanceWorld;
            const auto digits = std::string_view(command).substr(advance.size());
            unsigned amount = 0;
            const auto parsed = std::from_chars(digits.data(), digits.data() + digits.size(), amount);
            valid = !digits.empty() && digits.front() != '0' && parsed.ec == std::errc{} &&
                parsed.ptr == digits.data() + digits.size() && amount >= 1 && amount <= 24;
            if (valid) e.amount = static_cast<std::int32_t>(amount);
        } else valid = false;
        if (valid) {
            std::lock_guard lock(gHostMutex);
            reply = gLocalParty == PartyId::A && (gHost || gNetworkHost)
                ? publishLocalEventLocked(e) : "REJECT: world control is host-only";
        }
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeWorldPhase(void* vm)
{
    std::string reply = "UNAVAILABLE";
    {
        std::lock_guard lock(gHostMutex);
        pollNetworkLocked();
        bbcoop::transport::WorldMapSnapshot snapshot;
        std::uint64_t seq = 0;
        if (currentWorldSnapshotLocked(snapshot, seq))
            reply = snapshot.battleActive ? "BATTLE" : "WORLD";
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeWorldPauseState(void* vm)
{
    const char* reply = "UNAVAILABLE";
    {
        std::lock_guard lock(gHostMutex);
        pollNetworkLocked();
        bbcoop::transport::WorldMapSnapshot snapshot;
        std::uint64_t seq = 0;
        if (currentWorldSnapshotLocked(snapshot, seq))
            reply = snapshot.paused ? "PAUSED" : "RUNNING";
    }
    sqPushString(vm, reply);
    return 1;
}

int __cdecl coopNativePeerLink(void* vm)
{
    using bbcoop::session::PeerLink;
    const char* text = "DISABLED";
    {
        std::lock_guard lock(gHostMutex);
        pollNetworkLocked();
        const auto link = gNetworkHost ? gNetworkHost->peerLink() :
            gNetworkGuest ? gNetworkGuest->peerLink() : PeerLink::Disabled;
        switch (link) {
        case PeerLink::Connecting: text = "CONNECTING"; break;
        case PeerLink::Live: text = "LIVE"; break;
        case PeerLink::Lost: text = "LOST"; break;
        case PeerLink::Disabled: break;
        }
    }
    sqPushString(vm, text);
    return 1;
}

int __cdecl coopNativeWorldReady(void* vm)
{
    std::string reply = "UNAVAILABLE";
    {
        std::lock_guard lock(gHostMutex);
        bbcoop::transport::WorldMapSnapshot snapshot;
        std::uint64_t sequence = 0;
        if (currentWorldSnapshotLocked(snapshot, sequence))
            reply = snapshot.readyMask == 3 ? "READY" : "WAITING";
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

std::string publishHostWorldData(void* vm, bbcoop::transport::WorldDataKind kind,
                                 std::string_view requiredPrefix)
{
    std::string text;
    if (!readNativeStringArgument(vm, text, 16384))
        return "REJECT: invalid world data argument";
    const std::string_view document(text);
    if (!document.starts_with(requiredPrefix) &&
        !(kind == bbcoop::transport::WorldDataKind::Roster && document.starts_with("RM2|")))
        return "REJECT: invalid world data argument";
    std::lock_guard lock(gHostMutex);
    if (!gNetworkHost) return "REJECT: world data publication is host-only";
    std::string reason;
    return gNetworkHost->publishWorldData(kind, std::move(text), reason)
        ? "QUEUED" : "REJECT: " + reason;
}

std::string remoteWorldData(bbcoop::transport::WorldDataKind kind)
{
    std::lock_guard lock(gHostMutex);
    if (!gNetworkGuest || !gNetworkGuest->joined()) return "UNAVAILABLE";
    const auto& document = gNetworkGuest->worldData(kind);
    return document.revision == 0 ? "UNAVAILABLE" : document.text;
}

int __cdecl coopNativePublishHostileMap(void* vm)
{
    const auto reply = publishHostWorldData(vm, bbcoop::transport::WorldDataKind::HostileMap, "HM1;seq=");
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeRemoteHostileMap(void* vm)
{
    const auto reply = remoteWorldData(bbcoop::transport::WorldDataKind::HostileMap);
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativePublishNpcManifest(void* vm)
{
    const auto reply = publishHostWorldData(vm, bbcoop::transport::WorldDataKind::Npc,
                                            "N1;seq=");
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeRemoteNpcManifest(void* vm)
{
    const auto reply = remoteWorldData(bbcoop::transport::WorldDataKind::Npc);
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativePublishContractSet(void* vm)
{
    const auto reply = publishHostWorldData(vm, bbcoop::transport::WorldDataKind::Contract,
                                            "COSET1;seed=");
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeContractSetAckedRevision(void* vm)
{
    std::string reply = "UNAVAILABLE";
    {
        std::lock_guard lock(gHostMutex);
        pollNetworkLocked();
        if (gNetworkHost)
            reply = std::to_string(gNetworkHost->worldDataAckedRevision(
                bbcoop::transport::WorldDataKind::Contract));
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeRemoteContractSet(void* vm)
{
    const auto reply = remoteWorldData(bbcoop::transport::WorldDataKind::Contract);
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativePublishRosterManifest(void* vm)
{
    const auto reply = publishHostWorldData(vm, bbcoop::transport::WorldDataKind::Roster,
                                            "RM1|");
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeRemoteRosterManifest(void* vm)
{
    const auto reply = remoteWorldData(bbcoop::transport::WorldDataKind::Roster);
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativePublishGuestRosterManifest(void* vm)
{
    std::string text;
    std::string reply = "REJECT: invalid RM1 argument";
    if (readNativeStringArgument(vm, text, 16384)) {
        std::lock_guard lock(gHostMutex);
        if (!gNetworkGuest) {
            reply = "REJECT: guest roster publication is guest-only";
        } else {
            std::string reason;
            reply = gNetworkGuest->publishGuestRoster(std::move(text), reason)
                ? "QUEUED" : "REJECT: " + reason;
        }
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeRemoteGuestRosterManifest(void* vm)
{
    std::string reply = "UNAVAILABLE";
    {
        std::lock_guard lock(gHostMutex);
        if (gNetworkHost && gNetworkHost->guestRoster().revision != 0)
            reply = gNetworkHost->guestRoster().text;
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

#if defined(BBCOOP_APPLICATION_LANE) || defined(BBCOOP_APPLICATION_LANE_QA)
bool applicationNetworkReadyLocked()
{
#ifdef BBCOOP_APPLICATION_LANE
    using bbcoop::session::PeerLink;
    pollNetworkLocked();
    if (gSettings.mode == SessionMode::Host && gNetworkHost && !gNetworkGuest)
        return gNetworkHost->clientJoined() && gNetworkHost->peerLink() == PeerLink::Live;
    if (gSettings.mode == SessionMode::Guest && gNetworkGuest && !gNetworkHost)
        return gNetworkGuest->joined() && gNetworkGuest->peerLink() == PeerLink::Live;
    return false;
#else
    return true; // Isolated fixture wiring preserves its existing behavior.
#endif
}

std::optional<bbcoop::session::ApplicationChannel> readApplicationChannel(std::string_view code)
{
    using bbcoop::session::ApplicationChannel;
    if (code == "t") return ApplicationChannel::Trophies;
    if (code == "m") return ApplicationChannel::Market;
    if (code == "c") return ApplicationChannel::Contracts;
    if (code == "o") return ApplicationChannel::SoloOutcomes;
    if (code == "w") return ApplicationChannel::WorldCalendar;
    if (code == "n") return ApplicationChannel::GuestNeutralNomination;
    if (code == "d") return ApplicationChannel::GuestDefenseMetadata;
    return std::nullopt;
}

int __cdecl coopNativeArmApplicationLaneQA(void* vm)
{
    std::string argument;
    const char* reply = "REJECT";
#ifdef BBCOOP_APPLICATION_LANE
    constexpr std::string_view protocol = "BB-COOP-APPLICATION-LANE-1";
#else
    constexpr std::string_view protocol = "BB-COOP-APPLICATION-LANE-QA-1";
#endif
    if (readNativeStringArgument(vm, argument, 40) && argument == protocol) {
        std::lock_guard lock(gHostMutex);
        const bool available = applicationNetworkReadyLocked();
        if (available && gNetworkHost && !gNetworkGuest && gNetworkHost->clientJoined()) {
            gNetworkHost->enableApplicationLane();
            reply = "READY";
        } else if (available && gNetworkGuest && !gNetworkHost && gNetworkGuest->joined()) {
            gNetworkGuest->enableApplicationLane();
            reply = "READY";
        }
    }
    sqPushString(vm, reply);
    return 1;
}

int __cdecl coopNativePublishApplicationQA(void* vm)
{
    std::string argument;
    std::string reply = "REJECT";
    if (readNativeStringArgument(vm, argument, 902) && argument.size() >= 3 && argument[1] == '|') {
        const auto channel = readApplicationChannel(std::string_view(argument).substr(0, 1));
        if (channel) {
            const auto body = std::string_view(argument).substr(2);
            std::optional<std::uint64_t> revision;
            std::lock_guard lock(gHostMutex);
            const bool available = applicationNetworkReadyLocked();
            if (available && gNetworkHost && !gNetworkGuest)
                revision = gNetworkHost->publishApplication(*channel, body);
            else if (available && gNetworkGuest && !gNetworkHost)
                revision = gNetworkGuest->publishApplication(*channel, body);
            if (revision) reply = "QUEUED:" + std::to_string(*revision);
        }
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeTakeApplicationQA(void* vm)
{
    std::string argument;
    std::string reply = "UNAVAILABLE";
    if (readNativeStringArgument(vm, argument, 1)) {
        const auto channel = readApplicationChannel(argument);
        if (channel) {
            std::optional<std::string> content;
            std::lock_guard lock(gHostMutex);
            const bool available = applicationNetworkReadyLocked();
            if (available && gNetworkHost && !gNetworkGuest)
                content = gNetworkHost->takeApplication(*channel);
            else if (available && gNetworkGuest && !gNetworkHost)
                content = gNetworkGuest->takeApplication(*channel);
            if (content) reply = std::move(*content);
        }
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeApplicationAckedQA(void* vm)
{
    std::string argument;
    std::uint64_t revision = 0;
    if (readNativeStringArgument(vm, argument, 1)) {
        const auto channel = readApplicationChannel(argument);
        if (channel) {
            std::lock_guard lock(gHostMutex);
            const bool available = applicationNetworkReadyLocked();
            if (available && gNetworkHost && !gNetworkGuest)
                revision = gNetworkHost->applicationAcked(*channel);
            else if (available && gNetworkGuest && !gNetworkHost)
                revision = gNetworkGuest->applicationAcked(*channel);
        }
    }
    const auto reply = std::to_string(revision);
    sqPushString(vm, reply.c_str());
    return 1;
}
#endif

int __cdecl coopNativePublishGuestTactical(void* vm)
{
    std::string text;
    std::string reply = "REJECT: invalid TA1 command";
    if (readNativeStringArgument(vm, text, 200)) {
        std::lock_guard lock(gHostMutex);
        if (gNetworkGuest) {
            std::string reason;
            reply = gNetworkGuest->publishGuestTactical(std::move(text), reason)
                ? "QUEUED" : "REJECT: " + reason;
        } else reply = "REJECT: guest tactical command is guest-only";
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeTacticalKitProtocol(void* vm)
{
    // Advertise the actual transport revision in this binary to the staged
    // combat overlay. Older bridges must not expose the new powder intent.
    sqPushString(vm, "POWDER1");
    return 1;
}

int __cdecl coopNativeTakeGuestTactical(void* vm)
{
    std::string reply;
    {
        std::lock_guard lock(gHostMutex);
        if (!gNetworkHost || !gNetworkHost->takeGuestTactical(reply))
            reply = "UNAVAILABLE";
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeArmRetreatInbox(void* vm)
{
    const char* reply = "UNAVAILABLE";
    {
        std::lock_guard lock(gHostMutex);
        if (gNetworkHost) {
            const auto view = gNetworkHost->snapshot();
            if (view.battleActive || view.sharedScopedEncounter()) {
                gNetworkHost->enableRetreatInbox();
                reply = "READY";
            }
        }
    }
    sqPushString(vm, reply);
    return 1;
}

int __cdecl coopNativeArmScopedBandage(void* vm)
{
    std::string battle;
    const char* reply = "UNAVAILABLE";
    if (readNativeStringArgument(vm, battle, 20)) {
        std::lock_guard lock(gHostMutex);
        if (gNetworkHost && gLocalParty == bbcoop::protocol::PartyId::A) {
            const auto view = gNetworkHost->snapshot();
            if (view.sharedScopedEncounter() && battle == std::to_string(view.bEncounter.id) &&
                gNetworkHost->armScopedBandage(view.bEncounter.id)) reply = "READY";
        }
    }
    sqPushString(vm, reply);
    return 1;
}

int __cdecl coopNativeArmScopedThrowNet(void* vm)
{
    std::string battle;
    const char* reply = "UNAVAILABLE";
    if (readNativeStringArgument(vm, battle, 20)) {
        std::lock_guard lock(gHostMutex);
        if (gNetworkHost && gLocalParty == bbcoop::protocol::PartyId::A) {
            const auto view = gNetworkHost->snapshot();
            if (view.sharedScopedEncounter() && battle == std::to_string(view.bEncounter.id) &&
                gNetworkHost->armScopedThrowNet(view.bEncounter.id)) reply = "READY";
        }
    }
    sqPushString(vm, reply);
    return 1;
}

int __cdecl coopNativeArmScopedExtendedStances(void* vm)
{
    std::string battle;
    const char* reply = "UNAVAILABLE";
    if (readNativeStringArgument(vm, battle, 20)) {
        std::lock_guard lock(gHostMutex);
        if (gNetworkHost && gLocalParty == bbcoop::protocol::PartyId::A) {
            const auto view = gNetworkHost->snapshot();
            if (view.sharedScopedEncounter() && battle == std::to_string(view.bEncounter.id) &&
                gNetworkHost->armScopedExtendedStances(view.bEncounter.id)) reply = "READY";
        }
    }
    sqPushString(vm, reply);
    return 1;
}

int __cdecl coopNativeTakeGuestRetreat(void* vm)
{
    std::string reply;
    {
        std::lock_guard lock(gHostMutex);
        if (!gNetworkHost || !gNetworkHost->takeGuestRetreat(reply))
            reply = "UNAVAILABLE";
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativePublishNpcPayloadSet(void* vm)
{
    const auto reply = publishHostWorldData(
        vm, bbcoop::transport::WorldDataKind::NpcPayloadSet, "NPSSET1;rev=");
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeRemoteNpcPayloadSet(void* vm)
{
    const auto reply = remoteWorldData(
        bbcoop::transport::WorldDataKind::NpcPayloadSet);
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativePublishNpcEntityStream(void* vm)
{
    std::string text;
    std::string reply = "REJECT: invalid NPC entity stream argument";
    if (readNativeStringArgument(vm, text, 16384) &&
        (std::string_view(text).starts_with("NPSE1;rev=") ||
         std::string_view(text).starts_with("NPSB1;rev="))) {
        std::lock_guard lock(gHostMutex);
        if (!gNetworkHost) {
            reply = "REJECT: NPC entity stream publication is host-only";
        } else {
            std::string reason;
            constexpr auto kind = bbcoop::transport::WorldDataKind::NpcEntityStream;
            if (gNetworkHost->publishWorldData(kind, std::move(text), reason))
                reply = "QUEUED:" + std::to_string(gNetworkHost->worldData(kind).revision);
            else reply = "REJECT: " + reason;
        }
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeNpcEntityStreamAckedRevision(void* vm)
{
    std::string reply = "UNAVAILABLE";
    {
        std::lock_guard lock(gHostMutex);
        if (gNetworkHost)
            reply = std::to_string(gNetworkHost->worldDataAckedRevision(
                bbcoop::transport::WorldDataKind::NpcEntityStream));
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeNextNpcEntityStream(void* vm)
{
    std::string reply = "UNAVAILABLE";
    {
        std::lock_guard lock(gHostMutex);
        if (gNetworkGuest && gNetworkGuest->joined())
            gNetworkGuest->popNpcEntityStream(reply);
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeSnapshot(void* vm)
{
    std::string snapshot = "UNAVAILABLE";
    {
        std::lock_guard lock(gHostMutex);
        bbcoop::transport::WorldMapSnapshot state;
        std::uint64_t sequence = 0;
        if (currentWorldSnapshotLocked(state, sequence))
        {
            std::ostringstream result;
            result << (gSettings.mode == SessionMode::Development ? "DEV1" : "NET1")
                   << ";A=" << state.ax << ',' << state.ay << ";B="
                   << state.bx << ',' << state.by << ";tick=" << state.tick;
            snapshot = result.str();
        }
    }
    sqPushString(vm, snapshot.c_str());
    return 1;
}

std::string formatWorldSnapshot(const bbcoop::transport::WorldMapSnapshot& state,
                                std::uint64_t sequence)
{
    std::ostringstream result;
    result << "W1;seq=" << sequence << ";seed=" << state.seed
           << ";A=" << state.ax << ',' << state.ay
           << ";B=" << state.bx << ',' << state.by
           << ";tick=" << state.tick;
    return result.str();
}

int __cdecl coopNativeWorldSnapshot(void* vm)
{
    std::string reply = "UNAVAILABLE";
    {
        std::lock_guard lock(gHostMutex);
        pollNetworkLocked();
        bbcoop::transport::WorldMapSnapshot state;
        std::uint64_t sequence = 0;
        if (currentWorldSnapshotLocked(state, sequence))
            reply = formatWorldSnapshot(state, sequence);
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeArmWorldEncounterInbox(void* vm)
{
    const char* reply = "UNAVAILABLE";
    {
        std::lock_guard lock(gHostMutex);
        pollNetworkLocked();
        if (gNetworkHost && gLocalParty == bbcoop::protocol::PartyId::A) {
            const auto state = gNetworkHost->snapshot();
            if (gNetworkHost->clientJoined() && !state.battleActive) {
                gNetworkHost->enableWorldEncounterInbox();
                reply = "READY";
            }
        }
    }
    sqPushString(vm, reply);
    return 1;
}

int __cdecl coopNativePublishWorldEncounter(void* vm)
{
    std::string text, reply = "REJECT: invalid world encounter intent";
    if (readNativeStringArgument(vm, text, 160)) {
        std::lock_guard lock(gHostMutex);
        pollNetworkLocked();
        bbcoop::session::WorldEncounterRequest request;
        if (gNetworkGuest &&
            bbcoop::session::decodeWorldEncounterRequest(text, gSettings.seed, request)) {
            std::string reason;
            reply = gNetworkGuest->publishGuestWorldEncounter(request, reason)
                ? "QUEUED" : "REJECT: " + reason;
        }
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeTakeGuestWorldEncounter(void* vm)
{
    std::string reply = "UNAVAILABLE";
    {
        std::lock_guard lock(gHostMutex);
        pollNetworkLocked();
        bbcoop::session::WorldEncounterRequest request;
        if (gNetworkHost && gNetworkHost->takeGuestWorldEncounter(request))
            reply = bbcoop::session::encodeWorldEncounterRequest(gSettings.seed, request);
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeAdmitVerifiedHostWorldEncounter(void* vm)
{
    std::string text, reply = "REJECT";
    std::uint64_t opponent = 0;
    if (readNativeStringArgument(vm, text, 10) && !text.empty() && text[0] != '0' &&
        parseUnsigned(text, opponent) && opponent <= std::numeric_limits<std::int32_t>::max()) {
        std::lock_guard lock(gHostMutex);
        pollNetworkLocked();
        if (gNetworkHost && gLocalParty == bbcoop::protocol::PartyId::A) {
            const auto id = gNetworkHost->admitVerifiedHostWorldEncounter(static_cast<std::uint32_t>(opponent));
            if (id) {
                reply = "ADMITTED:" + std::to_string(*id);
                pollNetworkLocked();
            }
        }
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeAdmitVerifiedGuestDefense(void* vm)
{
    std::string command, reply = "REJECT";
    if (readNativeStringArgument(vm, command, 60)) {
        const std::string_view wire(command);
        const auto first = wire.find('|');
        const auto second = first == std::string_view::npos ? first : wire.find('|', first + 1);
        const auto third = second == std::string_view::npos ? second : wire.find('|', second + 1);
        std::uint64_t npc = 0, sequence = 0;
        std::int32_t x = 0, y = 0;
        if (first != std::string_view::npos && second != std::string_view::npos &&
            third != std::string_view::npos && first > 0 && wire[0] != '0' && second > first + 1 &&
            wire[first + 1] != '0' && parseUnsigned(wire.substr(0, first), npc) &&
            npc <= std::numeric_limits<std::int32_t>::max() &&
            parseUnsigned(wire.substr(first + 1, second - first - 1), sequence) &&
            parseCoordinate(wire.substr(second + 1, third - second - 1), x) &&
            parseCoordinate(wire.substr(third + 1), y)) {
            std::lock_guard lock(gHostMutex);
            pollNetworkLocked();
            if (gNetworkHost && gLocalParty == bbcoop::protocol::PartyId::A) {
                const auto encounter = gNetworkHost->admitVerifiedGuestDefense(static_cast<std::uint32_t>(npc), sequence, x, y);
                if (encounter) {
                    reply = "ADMITTED:" + std::to_string(*encounter);
                    pollNetworkLocked();
                }
            }
        }
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

// Close or claim only the exact pending host-local encounter. Admission is
// not permission to enlist the guest, and a cleanup must not close their fight.
int __cdecl coopNativeFinalizeHostWorldAdmission(void* vm)
{
    std::string command;
    const char* reply = "REJECT";
    if (readNativeStringArgument(vm, command, 40)) {
        const std::string_view wire(command);
        const auto first = wire.find('|');
        const auto second = first == std::string_view::npos ? first : wire.find('|', first + 1);
        if (second != std::string_view::npos) {
            const auto operation = wire.substr(0, first);
            const auto idText = wire.substr(first + 1, second - first - 1);
            const auto opponentText = wire.substr(second + 1);
            std::uint64_t id = 0, opponent = 0;
            if ((operation == "claim" || operation == "abort" || operation == "complete") &&
                !idText.empty() && idText.front() != '0' && parseUnsigned(idText, id) &&
                !opponentText.empty() && opponentText.front() != '0' &&
                parseUnsigned(opponentText, opponent) &&
                opponent <= std::numeric_limits<std::int32_t>::max()) {
                std::lock_guard lock(gHostMutex);
                pollNetworkLocked();
                if (gNetworkHost && gLocalParty == bbcoop::protocol::PartyId::A) {
                    const auto checkedOpponent = static_cast<std::uint32_t>(opponent);
                    if (operation == "claim" &&
                        gNetworkHost->peerLink() == bbcoop::session::PeerLink::Live &&
                        gNetworkHost->claimUnstartedHostWorldEncounter(id, checkedOpponent)) {
                        reply = "CLAIMED";
                    } else if (operation == "abort" &&
                               gNetworkHost->abortUnstartedHostWorldEncounter(id, checkedOpponent)) {
                        reply = "ABORTED";
                        pollNetworkLocked();
                    } else if (operation == "complete" &&
                               gNetworkHost->completeClaimedHostWorldEncounter(id, checkedOpponent)) {
                        reply = "COMPLETED";
                        pollNetworkLocked();
                    }
                }
            }
        }
    }
    sqPushString(vm, reply);
    return 1;
}

int __cdecl coopNativeDecideGuestWorldEncounter(void* vm)
{
    std::string command, reply = "REJECT";
    if (readNativeStringArgument(vm, command, 172)) {
        const auto delimiter = command.find('|');
        if (delimiter != std::string::npos) {
            const std::string_view text(command);
            const auto decision = text.substr(0, delimiter);
            const auto wire = text.substr(delimiter + 1);
            std::lock_guard lock(gHostMutex);
            pollNetworkLocked();
            bbcoop::session::WorldEncounterRequest request;
            if (gNetworkHost && gLocalParty == bbcoop::protocol::PartyId::A &&
                bbcoop::session::decodeWorldEncounterRequest(wire, gSettings.seed, request)) {
                if (decision == "dismiss") {
                    if (gNetworkHost->dismissGuestWorldEncounter(request)) reply = "DISMISSED";
                } else if (decision.starts_with("reinforce-")) {
                    using bbcoop::session::CombatEdge;
                    std::optional<CombatEdge> edge;
                    if (decision == "reinforce-north") edge = CombatEdge::North;
                    else if (decision == "reinforce-east") edge = CombatEdge::East;
                    else if (decision == "reinforce-south") edge = CombatEdge::South;
                    else if (decision == "reinforce-west") edge = CombatEdge::West;
                    // The local combat controller supplies the verified edge;
                    // the authenticated world request never chooses deployment.
                    if (edge && gNetworkHost->admitVerifiedGuestReinforcement(request, *edge)) {
                        reply = "REINFORCED:" + std::to_string(request.joinEncounter);
                        pollNetworkLocked();
                    }
                } else if (decision == "solo" || decision == "together") {
                    // The local game adapter, not the guest packet, verifies
                    // distance, actual hostile identity, and shared consent.
                    const auto id = gNetworkHost->admitVerifiedGuestWorldEncounter(request, decision == "together");
                    if (id) {
                        reply = "ADMITTED:" + std::to_string(*id);
                        pollNetworkLocked();
                    }
                }
            }
        }
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeArmScopedVictoryInbox(void* vm)
{
    const char* reply = "UNAVAILABLE";
    {
        std::lock_guard lock(gHostMutex);
        pollNetworkLocked();
        if (gNetworkHost && gLocalParty == bbcoop::protocol::PartyId::A) {
            const auto view = gNetworkHost->snapshot();
            if (view.bEncounter.id != 0 && view.bEncounter.authority == bbcoop::protocol::PartyId::B) {
                gNetworkHost->enableScopedVictoryInbox();
                reply = "READY";
            }
        }
    }
    sqPushString(vm, reply);
    return 1;
}

#ifdef BBCOOP_SOLO_WITNESS_PILOT
int __cdecl coopNativeHostSoloWitness(void* vm)
{
    std::string text, hash;
    if (readNativeStringArgument(vm, text, 1200)) {
        std::lock_guard lock(gHostMutex);
        pollNetworkLocked();
        if (gNetworkHost && gSettings.mode == SessionMode::Host &&
            gLocalParty == bbcoop::protocol::PartyId::A)
            hash = gNetworkHost->hostSoloWitness(text);
    }
    sqPushString(vm, hash.empty() ? "REJECT" : hash.c_str());
    return 1;
}
#endif

int __cdecl coopNativePublishScopedVictory(void* vm)
{
    std::string text, reply = "REJECT";
    if (readNativeStringArgument(vm, text, 160)) {
        std::lock_guard lock(gHostMutex);
        pollNetworkLocked();
        bbcoop::session::ScopedVictory result;
        if (gNetworkGuest && bbcoop::session::decodeScopedVictory(text,gSettings.seed,result)) {
            std::string reason;
            reply = gNetworkGuest->publishGuestScopedVictory(result, reason) ? "QUEUED" : "REJECT: " + reason;
        }
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeTakeGuestScopedVictory(void* vm)
{
    std::string reply = "UNAVAILABLE";
    {
        std::lock_guard lock(gHostMutex);
        pollNetworkLocked();
        bbcoop::session::ScopedVictory result;
        if (gNetworkHost && gNetworkHost->takeGuestScopedVictory(result))
            reply = bbcoop::session::encodeScopedVictory(gSettings.seed,result);
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeConfirmScopedVictory(void* vm)
{
    std::string text;
    const char* reply = "REJECT";
    if (readNativeStringArgument(vm, text, 160)) {
        std::lock_guard lock(gHostMutex);
        pollNetworkLocked();
        bbcoop::session::ScopedVictory localWitness;
        // Only the local campaign authority supplies the independently
        // observed native result. Delivery of the guest's result is not consent.
        if (gNetworkHost && gLocalParty == bbcoop::protocol::PartyId::A &&
            bbcoop::session::decodeScopedVictory(text,gSettings.seed,localWitness) &&
            gNetworkHost->settleVerifiedGuestVictory(localWitness)) {
            pollNetworkLocked();
            reply = "ACK";
        }
    }
    sqPushString(vm, reply);
    return 1;
}

int __cdecl coopNativeWithdrawVerifiedGuestCompany(void* vm)
{
    std::string battle;
    const char* reply = "REJECT";
    if (readNativeStringArgument(vm, battle, 20)) {
        std::lock_guard lock(gHostMutex);
        pollNetworkLocked();
        if (gNetworkHost && gLocalParty == bbcoop::protocol::PartyId::A) {
            const auto view = gNetworkHost->snapshot();
            // The game layer calls this after comparing the native retreat
            // roster and its authenticated guest acknowledgement.
            if (view.sharedScopedEncounter() && battle == std::to_string(view.bEncounter.id) &&
                gNetworkHost->withdrawVerifiedCompany(view.bEncounter.id, bbcoop::protocol::PartyId::B)) {
                pollNetworkLocked();
                reply = "ACK";
            }
        }
    }
    sqPushString(vm, reply);
    return 1;
}

int __cdecl coopNativeEncounterSnapshot(void* vm)
{
    std::string reply = "UNAVAILABLE";
    {
        std::lock_guard lock(gHostMutex);
        pollNetworkLocked();
        bbcoop::transport::WorldMapSnapshot state;
        std::uint64_t revision = 0;
        if (currentWorldSnapshotLocked(state, revision)) {
            std::ostringstream receipt;
            receipt << "E1;seq=" << revision;
            const auto append = [&receipt](char party, const auto& encounter) {
                receipt << ';' << party << '=' << encounter.id << ',' << encounter.opponentId
                        << ',' << static_cast<unsigned>(encounter.entry) << ','
                        << static_cast<unsigned>(encounter.edge) << ','
                        << (encounter.authority == bbcoop::protocol::PartyId::A ? 'A' : 'B');
            };
            append('A', state.aEncounter);
            append('B', state.bEncounter);
            reply = receipt.str();
        }
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

#ifdef BBCOOP_SCOPED_LOOPBACK_QA
// Synthetic admissions belong only to the fixture, never the normal bridge.
// Both endpoints are exact loopback addresses and only local A can seed them.
int __cdecl coopNativeScopedLoopbackFixture(void* vm)
{
    using bbcoop::protocol::PartyId;
    std::string command;
    const char* reply = "REJECT";
    if (readNativeStringArgument(vm, command, 8)) {
        std::lock_guard lock(gHostMutex);
        if (gNetworkHost && gLocalParty == PartyId::A &&
            gSettings.bindIPv4 == "127.0.0.2" && gSettings.peerIPv4 == "127.0.0.1") {
            pollNetworkLocked();
            const bool accepted =
                (command == "beginA" && gNetworkHost->admitVerifiedEncounter(4101, 5101, PartyId::A, false)) ||
                (command == "beginB" && gNetworkHost->admitVerifiedEncounter(4102, 5102, PartyId::B, false)) ||
                (command == "joinB" && gNetworkHost->reinforceAtVerifiedBoundary(4101, PartyId::B, bbcoop::session::CombatEdge::West)) ||
                (command == "arena" && gNetworkHost->admitVerifiedEncounter(4101, 5101, PartyId::A, true)) ||
                (command == "endA" && gNetworkHost->settleVerifiedEncounter(4101, PartyId::A)) ||
                (command == "endB" && gNetworkHost->settleVerifiedEncounter(4102, PartyId::B));
            if (accepted) {
                pollNetworkLocked();
                reply = "ACK";
            }
        }
    }
    sqPushString(vm, reply);
    return 1;
}
#endif

int __cdecl coopNativeCheckpointTransportStamp(void* vm)
{
    std::string reply = "UNAVAILABLE";
    {
        std::lock_guard lock(gHostMutex);
        pollNetworkLocked();
        std::optional<bbcoop::session::CheckpointTransportStamp> stamp;
        if (gNetworkHost) stamp = gNetworkHost->checkpointTransportStamp();
        else if (gNetworkGuest) stamp = gNetworkGuest->checkpointTransportStamp();
        if (stamp)
        {
            std::ostringstream result;
            result << "F1;seed=" << stamp->seed << ";seq=" << stamp->snapshotSequence
                   << ";tick=" << stamp->worldTick << ";roster=" << stamp->guestRoster
                   << ";command=" << stamp->guestCommand << ";host=";
            // NpcEntityStream carries the agreement itself. It is still checked
            // for delivery by checkpointTransportStamp, but its revision changes
            // between the host's proposal and the guest's observation.
            for (std::size_t i = 0; i + 1 < stamp->hostWorldData.size(); ++i)
            {
                if (i != 0) result << ',';
                result << stamp->hostWorldData[i];
            }
            reply = result.str();
        }
    }
    sqPushString(vm, reply.c_str());
    return 1;
}

int __cdecl coopNativeSessionState(void* vm)
{
    std::string state;
    {
        std::lock_guard lock(gHostMutex);
        if (gHost) state = "DEVELOPMENT";
        else if (gNetworkHost)
            state = gNetworkHost->clientJoined() ? "HOST_JOINED" : "HOST_WAITING";
        else if (gNetworkGuest)
            state = gNetworkGuest->joined() ? "GUEST_JOINED" : "GUEST_JOINING";
        else state = "UNAVAILABLE";
    }
    sqPushString(vm, state.c_str());
    return 1;
}

using SqNativeCallback = int(__cdecl*)(void*);

bool registerCoopNative(void* vm, const char* name, SqNativeCallback callback)
{
    if (vm == nullptr) return false;
    // The game's Sqrat::RootTable constructor reads these two fields before
    // pushing the root object. The exact x86 stack effects were checked in
    // the local Ghidra project for this executable hash.
    const auto* words = reinterpret_cast<const std::uint32_t*>(vm);
    const std::uint32_t rootType = words[0x30 / 4];
    const std::uint32_t rootValue = words[0x34 / 4];
    if (rootType != 0x0A000020 || rootValue == 0) return false;

    const auto pushObject = gameAddress(kSqPushObjectVa);
    const auto newClosure = gameAddress(kSqNewClosureVa);
    const auto newSlot = gameAddress(kSqNewSlotVa);
    const auto sqPopFunction = gameAddress(kSqPopVa);

    __asm {
        mov ecx, vm
        push rootValue
        push rootType
        mov eax, pushObject
        call eax
        add esp, 8
    }
    sqPushString(vm, name);
    __asm {
        mov ecx, vm
        mov edx, callback
        push 0
        mov eax, newClosure
        call eax
        add esp, 4
    }
    int result = -1;
    __asm {
        mov ecx, vm
        mov edx, -3
        push 0
        mov eax, newSlot
        call eax
        add esp, 4
        mov result, eax
    }
    __asm {
        mov ecx, vm
        push 1
        mov eax, sqPopFunction
        call eax
    }
    return result >= 0;
}

void bridgeLog(const std::string& message)
{
    std::array<wchar_t, 32768> filename{};
    const DWORD length = GetModuleFileNameW(gBridgeModule, filename.data(),
                                             static_cast<DWORD>(filename.size()));
    if (length == 0 || length >= static_cast<DWORD>(filename.size()))
    {
        return;
    }
    std::ofstream log(std::filesystem::path(std::wstring(filename.data(), length)).parent_path() /
                          "bb-coop-bridge.log",
                      std::ios::app);
    if (log)
    {
        log << message << '\n';
    }
}

std::byte* gameAddress(std::uintptr_t originalVirtualAddress)
{
    const auto imageBase = reinterpret_cast<std::uintptr_t>(GetModuleHandleW(nullptr));
    return reinterpret_cast<std::byte*>(imageBase + (originalVirtualAddress - kOriginalImageBase));
}

bool isExactTarget()
{
    const auto* entry = gameAddress(kScriptBridgeInitialiseVa);
    return std::memcmp(entry, kScriptBridgeSignature.data(), kScriptBridgeSignature.size()) == 0;
}

bool writeRelativeJump(std::byte* source, const void* destination)
{
    const auto nextInstruction = reinterpret_cast<std::uintptr_t>(source + 5);
    const auto target = reinterpret_cast<std::uintptr_t>(destination);
    const auto displacement = static_cast<std::intptr_t>(target) -
                              static_cast<std::intptr_t>(nextInstruction);
    if (displacement < std::numeric_limits<std::int32_t>::min() ||
        displacement > std::numeric_limits<std::int32_t>::max())
    {
        return false;
    }

    source[0] = static_cast<std::byte>(0xE9);
    const auto relative = static_cast<std::int32_t>(displacement);
    std::memcpy(source + 1, &relative, sizeof(relative));
    return true;
}

std::filesystem::path bridgeModDirectory()
{
    std::array<wchar_t, 32768> filename{};
    const DWORD length = GetModuleFileNameW(gBridgeModule, filename.data(),
                                             static_cast<DWORD>(filename.size()));
    if (length == 0 || length >= static_cast<DWORD>(filename.size()))
    {
        return {};
    }
    const std::wstring moduleFilename(filename.data(), length);
    return std::filesystem::path(moduleFilename).parent_path() / L"mod";
}

void mountCoopModDirectory()
{
    const auto modDirectory = bridgeModDirectory();
    bridgeLog("ScriptBridge initialised; checking mod directory");
    std::error_code error;
    if (modDirectory.empty() || !std::filesystem::is_directory(modDirectory, error) || error)
    {
        bridgeLog("No sibling mod directory; leaving PhysFS unchanged");
        return;
    }

    const auto isInitialised = reinterpret_cast<PhysfsIsInitialised>(
        gameAddress(kPhysfsIsInitialisedVa));
    const auto mount = reinterpret_cast<PhysfsMount>(gameAddress(kPhysfsMountVa));
    if (isInitialised() == 0)
    {
        bridgeLog("PhysFS is not initialised; leaving search path unchanged");
        return;
    }

    // The present development path is ASCII-only. The final launcher will
    // reject paths that cannot be represented safely by the game's PhysFS API.
    const std::string path = modDirectory.string();
    if (path.empty())
    {
        bridgeLog("Mod directory path is empty; leaving search path unchanged");
        return;
    }

    // Prepend our directory, so controlled .nut overrides are considered
    // before the packed `data_001.dat` scripts. No archive is rewritten.
    const int mounted = mount(path.c_str(), "/", 0);
    bridgeLog(mounted == 0 ? "PhysFS mount failed" : "PhysFS mount succeeded");
}

void onScriptBridgeReady()
{
    std::call_once(gScriptBridgeReady, mountCoopModDirectory);
}



void __fastcall hookedScriptBridgeInitialise(void* self, void*)
{
    gOriginalScriptBridgeInitialise(self);
    auto* vm = *reinterpret_cast<void**>(static_cast<std::byte*>(self) + 0x38);
    const bool pingReady = registerCoopNative(vm, "coopNativePing", &coopNativePing);
    const bool argumentReady = pingReady && registerCoopNative(
        vm, "coopNativeDescribeArg", &coopNativeDescribeArg);
    const bool echoReady = argumentReady && registerCoopNative(
        vm, "coopNativeEcho", &coopNativeEcho);
    const bool roleReady = echoReady && registerCoopNative(
        vm, "coopNativeLocalPartyId", &coopNativeLocalPartyId);
    const bool seedReady = roleReady && registerCoopNative(
        vm, "coopNativeSessionSeed", &coopNativeSessionSeed);
    const bool positionReady = seedReady && registerCoopNative(
        vm, "coopNativePublishPosition", &coopNativePublishPosition);
    const bool snapshotReady = positionReady && registerCoopNative(
        vm, "coopNativeSnapshot", &coopNativeSnapshot);
    const bool worldSnapshotReady = snapshotReady && registerCoopNative(
        vm, "coopNativeWorldSnapshot", &coopNativeWorldSnapshot);
    const bool encountersReady = worldSnapshotReady && registerCoopNative(
        vm, "coopNativeEncounterSnapshot", &coopNativeEncounterSnapshot);
#ifdef BBCOOP_SCOPED_LOOPBACK_QA
    const bool scopedFixtureReady = encountersReady && registerCoopNative(
        vm, "coopNativeScopedLoopbackFixture", &coopNativeScopedLoopbackFixture);
#else
    const bool scopedFixtureReady = encountersReady;
#endif
    const bool worldInboxReady = scopedFixtureReady && registerCoopNative(
        vm, "coopNativeArmWorldEncounterInbox", &coopNativeArmWorldEncounterInbox);
    const bool worldRequestReady = worldInboxReady && registerCoopNative(
        vm, "coopNativePublishWorldEncounter", &coopNativePublishWorldEncounter);
    const bool worldConsumeReady = worldRequestReady && registerCoopNative(
        vm, "coopNativeTakeGuestWorldEncounter", &coopNativeTakeGuestWorldEncounter);
    const bool worldDecisionReady = worldConsumeReady && registerCoopNative(
        vm, "coopNativeDecideGuestWorldEncounter", &coopNativeDecideGuestWorldEncounter);
    const bool localAdmissionReady = worldDecisionReady && registerCoopNative(
        vm, "coopNativeAdmitVerifiedHostWorldEncounter", &coopNativeAdmitVerifiedHostWorldEncounter);
    const bool localAdmissionLeaseReady = localAdmissionReady && registerCoopNative(
        vm, "coopNativeFinalizeHostWorldAdmission", &coopNativeFinalizeHostWorldAdmission);
    const bool guestDefenseAdmissionReady = localAdmissionLeaseReady && registerCoopNative(
        vm, "coopNativeAdmitVerifiedGuestDefense", &coopNativeAdmitVerifiedGuestDefense);
    const bool victoryInboxReady = guestDefenseAdmissionReady && registerCoopNative(
        vm, "coopNativeArmScopedVictoryInbox", &coopNativeArmScopedVictoryInbox);
    const bool victoryPublishReady = victoryInboxReady && registerCoopNative(
        vm, "coopNativePublishScopedVictory", &coopNativePublishScopedVictory);
    const bool victoryTakeReady = victoryPublishReady && registerCoopNative(
        vm, "coopNativeTakeGuestScopedVictory", &coopNativeTakeGuestScopedVictory);
    const bool victoryConfirmReady = victoryTakeReady && registerCoopNative(
        vm, "coopNativeConfirmScopedVictory", &coopNativeConfirmScopedVictory);
    const bool withdrawalReady = victoryConfirmReady && registerCoopNative(
        vm, "coopNativeWithdrawVerifiedGuestCompany", &coopNativeWithdrawVerifiedGuestCompany);
    const bool stateReady = withdrawalReady && registerCoopNative(
        vm, "coopNativeSessionState", &coopNativeSessionState);
    const bool assetsReady = stateReady && registerCoopNative(
        vm, "coopNativePublishCompanyAssets", &coopNativePublishCompanyAssets);
    const bool remoteAssetsReady = assetsReady && registerCoopNative(
        vm, "coopNativeRemoteCompanyAssets", &coopNativeRemoteCompanyAssets);
    const bool setReadyReady = remoteAssetsReady && registerCoopNative(
        vm, "coopNativeSetWorldReady", &coopNativeSetWorldReady);
    const bool worldReadyReady = setReadyReady && registerCoopNative(
        vm, "coopNativeWorldReady", &coopNativeWorldReady);
    const bool worldControllerReady = worldReadyReady && registerCoopNative(
        vm, "coopNativeWorldController", &coopNativeWorldController);
    const bool worldPhaseReady = worldControllerReady && registerCoopNative(
        vm, "coopNativeWorldPhase", &coopNativeWorldPhase);
    const bool worldPauseReady = worldPhaseReady && registerCoopNative(
        vm, "coopNativeWorldPauseState", &coopNativeWorldPauseState);
    const bool peerWatchReady = worldPauseReady && registerCoopNative(
        vm, "coopNativePeerLink", &coopNativePeerLink);
    const bool hostileMapPublishReady = peerWatchReady && registerCoopNative(
        vm, "coopNativePublishHostileMap", &coopNativePublishHostileMap);
    const bool hostileMapReadReady = hostileMapPublishReady && registerCoopNative(
        vm, "coopNativeRemoteHostileMap", &coopNativeRemoteHostileMap);
    const bool npcPublishReady = hostileMapReadReady && registerCoopNative(
        vm, "coopNativePublishNpcManifest", &coopNativePublishNpcManifest);
    const bool npcRemoteReady = npcPublishReady && registerCoopNative(
        vm, "coopNativeRemoteNpcManifest", &coopNativeRemoteNpcManifest);
    const bool contractPublishReady = npcRemoteReady && registerCoopNative(
        vm, "coopNativePublishContractSet", &coopNativePublishContractSet);
    const bool contractRemoteReady = contractPublishReady && registerCoopNative(
        vm, "coopNativeRemoteContractSet", &coopNativeRemoteContractSet);
    const bool contractAckReady = contractRemoteReady && registerCoopNative(
        vm, "coopNativeContractSetAckedRevision", &coopNativeContractSetAckedRevision);
    const bool rosterPublishReady = contractAckReady && registerCoopNative(
        vm, "coopNativePublishRosterManifest", &coopNativePublishRosterManifest);
    const bool rosterRemoteReady = rosterPublishReady && registerCoopNative(
        vm, "coopNativeRemoteRosterManifest", &coopNativeRemoteRosterManifest);
    const bool guestRosterPublishReady = rosterRemoteReady && registerCoopNative(
        vm, "coopNativePublishGuestRosterManifest", &coopNativePublishGuestRosterManifest);
    const bool guestRosterRemoteReady = guestRosterPublishReady && registerCoopNative(
        vm, "coopNativeRemoteGuestRosterManifest", &coopNativeRemoteGuestRosterManifest);
    const bool guestTacticalPublishReady = guestRosterRemoteReady && registerCoopNative(
        vm, "coopNativePublishGuestTactical", &coopNativePublishGuestTactical);
    const bool guestTacticalTakeReady = guestTacticalPublishReady && registerCoopNative(
        vm, "coopNativeTakeGuestTactical", &coopNativeTakeGuestTactical);
    const bool tacticalKitProtocolReady = guestTacticalTakeReady && registerCoopNative(
        vm, "coopNativeTacticalKitProtocol", &coopNativeTacticalKitProtocol);
    const bool armRetreatReady = tacticalKitProtocolReady && registerCoopNative(
        vm, "coopNativeArmRetreatInbox", &coopNativeArmRetreatInbox);
    const bool takeRetreatReady = armRetreatReady && registerCoopNative(
        vm, "coopNativeTakeGuestRetreat", &coopNativeTakeGuestRetreat);
    const bool armBandageReady = takeRetreatReady && registerCoopNative(
        vm, "coopNativeArmScopedBandage", &coopNativeArmScopedBandage);
    const bool armExtendedStancesReady = armBandageReady && registerCoopNative(
        vm, "coopNativeArmScopedExtendedStances", &coopNativeArmScopedExtendedStances);
    const bool armThrowNetReady = armExtendedStancesReady && registerCoopNative(
        vm, "coopNativeArmScopedThrowNet", &coopNativeArmScopedThrowNet);
    const bool npcPayloadSetPublishReady = armThrowNetReady && registerCoopNative(
        vm, "coopNativePublishNpcPayloadSet", &coopNativePublishNpcPayloadSet);
    const bool npcPayloadSetRemoteReady = npcPayloadSetPublishReady && registerCoopNative(
        vm, "coopNativeRemoteNpcPayloadSet", &coopNativeRemoteNpcPayloadSet);
    const bool npcEntityStreamPublishReady = npcPayloadSetRemoteReady && registerCoopNative(
        vm, "coopNativePublishNpcEntityStream", &coopNativePublishNpcEntityStream);
    const bool npcEntityStreamAckReady = npcEntityStreamPublishReady && registerCoopNative(
        vm, "coopNativeNpcEntityStreamAckedRevision", &coopNativeNpcEntityStreamAckedRevision);
    const bool npcEntityStreamNextReady = npcEntityStreamAckReady && registerCoopNative(
        vm, "coopNativeNextNpcEntityStream", &coopNativeNextNpcEntityStream);
    const bool checkpointStampReady = npcEntityStreamNextReady && registerCoopNative(
        vm, "coopNativeCheckpointTransportStamp", &coopNativeCheckpointTransportStamp);
#ifdef BBCOOP_SOLO_WITNESS_PILOT
    const bool soloWitnessReady = checkpointStampReady && registerCoopNative(
        vm, "coopNativeHostSoloWitness", &coopNativeHostSoloWitness);
    bridgeLog(soloWitnessReady ? "Local solo witness pilot registered" :
                                "Local solo witness pilot registration failed");
#endif
#ifdef BBCOOP_APPLICATION_LANE
    const bool applicationLaneReady = checkpointStampReady &&
        registerCoopNative(vm, "coopNativeArmApplicationLane", &coopNativeArmApplicationLaneQA) &&
        registerCoopNative(vm, "coopNativePublishApplication", &coopNativePublishApplicationQA) &&
        registerCoopNative(vm, "coopNativeTakeApplication", &coopNativeTakeApplicationQA) &&
        registerCoopNative(vm, "coopNativeApplicationAcked", &coopNativeApplicationAckedQA);
    bridgeLog(applicationLaneReady ? "Live application transport registered"
                                   : "Live application transport registration failed");
#elif defined(BBCOOP_APPLICATION_LANE_QA)
    const bool applicationLaneReady = checkpointStampReady &&
        registerCoopNative(vm, "coopNativeArmApplicationLaneQA", &coopNativeArmApplicationLaneQA) &&
        registerCoopNative(vm, "coopNativePublishApplicationQA", &coopNativePublishApplicationQA) &&
        registerCoopNative(vm, "coopNativeTakeApplicationQA", &coopNativeTakeApplicationQA) &&
        registerCoopNative(vm, "coopNativeApplicationAckedQA", &coopNativeApplicationAckedQA);
    bridgeLog(applicationLaneReady ? "Application lane QA bridge registered"
                                   : "Application lane QA bridge registration failed");
#endif
    bridgeLog(checkpointStampReady && pingReady && argumentReady && echoReady && roleReady && seedReady && positionReady && snapshotReady && worldSnapshotReady && stateReady && assetsReady && remoteAssetsReady && setReadyReady && worldReadyReady && worldControllerReady && worldPhaseReady && peerWatchReady && npcPublishReady && npcRemoteReady && contractPublishReady && contractRemoteReady && rosterPublishReady && rosterRemoteReady && guestRosterPublishReady && guestRosterRemoteReady && npcPayloadSetPublishReady && npcPayloadSetRemoteReady && npcEntityStreamPublishReady && npcEntityStreamAckReady && npcEntityStreamNextReady && guestTacticalPublishReady && guestTacticalTakeReady
                  ? "Squirrel native bridge functions registered"
                  : "Squirrel native bridge registration failed");
    onScriptBridgeReady();
}

bool installScriptBridgeHook()
{
    if (!isExactTarget())
    {
        bridgeLog("Refused hook: ScriptBridge prologue mismatch");
        return false;
    }

    auto* entry = gameAddress(kScriptBridgeInitialiseVa);
    auto* trampoline = static_cast<std::byte*>(
        VirtualAlloc(nullptr, kDetourLength + 5, MEM_COMMIT | MEM_RESERVE,
                     PAGE_EXECUTE_READWRITE));
    if (trampoline == nullptr)
    {
        bridgeLog("Refused hook: VirtualAlloc trampoline failed");
        return false;
    }

    std::memcpy(trampoline, entry, kDetourLength);
    if (!writeRelativeJump(trampoline + kDetourLength, entry + kDetourLength))
    {
        bridgeLog("Refused hook: trampoline jump out of range");
        VirtualFree(trampoline, 0, MEM_RELEASE);
        return false;
    }

    DWORD oldProtection = 0;
    if (!VirtualProtect(entry, kDetourLength, PAGE_EXECUTE_READWRITE, &oldProtection))
    {
        bridgeLog("Refused hook: VirtualProtect failed");
        VirtualFree(trampoline, 0, MEM_RELEASE);
        return false;
    }

    const bool jumpWritten = writeRelativeJump(entry, &hookedScriptBridgeInitialise);
    if (jumpWritten)
    {
        entry[5] = static_cast<std::byte>(0x90);
        FlushInstructionCache(GetCurrentProcess(), entry, kDetourLength);
        gOriginalScriptBridgeInitialise = reinterpret_cast<ScriptBridgeInitialise>(trampoline);
    }
    else
    {
        std::memcpy(entry, trampoline, kDetourLength);
        VirtualFree(trampoline, 0, MEM_RELEASE);
    }

    DWORD ignored = 0;
    VirtualProtect(entry, kDetourLength, oldProtection, &ignored);
    bridgeLog(jumpWritten ? "ScriptBridge hook installed" : "Refused hook: jump write failed");
    return jumpWritten;
}

} // namespace

extern "C" __declspec(dllexport) DWORD __stdcall BB_CoopInitialize(void*)
{
    // Called by the launcher in a remote thread after LoadLibraryW has
    // returned and before the suspended game main thread is resumed.
    bridgeLog("Bridge initializer called");
    if (!isolateGameDocumentsPath())
    {
        bridgeLog("Refused hook: isolated Documents path could not be installed");
        return 0;
    }
    bridgeLog("Isolated Documents path installed");
    std::string settingsError;
    if (!loadSessionSettings(gSettings, settingsError))
    {
        bridgeLog("Refused hook: " + settingsError);
        return 0;
    }
    gLocalParty = gSettings.mode == SessionMode::Guest
        ? bbcoop::protocol::PartyId::B : bbcoop::protocol::PartyId::A;
    try
    {
        if (gSettings.mode == SessionMode::Development)
        {
            gHost = std::make_unique<bbcoop::session::HostAuthority>(0);
            bridgeLog("Development-only local host model initialized");
        }
        else if (gSettings.mode == SessionMode::Host)
        {
            gNetworkHost = std::make_unique<bbcoop::session::HostSession>();
            if (!gNetworkHost->open(gSettings.port, gSettings.seed,
                                    gSettings.sharedSecret, gSettings.allowLan,
                                    settingsError, gSettings.bindIPv4, gSettings.peerIPv4))
            {
                bridgeLog("Refused hook: host network open failed: " + settingsError);
                return 0;
            }
            if (gSettings.peerWatch) gNetworkHost->enablePeerWatch(std::chrono::milliseconds(5000));
            bridgeLog("Host network session initialized");
        }
        else
        {
            gNetworkGuest = std::make_unique<bbcoop::session::GuestSession>();
            if (!gNetworkGuest->open(gSettings.localPort, gSettings.hostIPv4,
                                     gSettings.port, gSettings.seed,
                                     gSettings.sharedSecret, settingsError, gSettings.bindIPv4))
            {
                bridgeLog("Refused hook: guest network open failed: " + settingsError);
                return 0;
            }
            gLastJoinAttempt = std::chrono::steady_clock::now();
            if (gSettings.peerWatch) gNetworkGuest->enablePeerWatch(std::chrono::milliseconds(5000));
            bridgeLog("Guest network session initialized");
        }
    }
    catch (...)
    {
        bridgeLog("Refused hook: session state could not be created");
        return 0;
    }
    return installScriptBridgeHook() ? 1 : 0;
}

BOOL WINAPI DllMain(HINSTANCE module, DWORD reason, LPVOID)
{
    if (reason != DLL_PROCESS_ATTACH)
    {
        return TRUE;
    }

    gBridgeModule = module;
    DisableThreadLibraryCalls(module);
    return TRUE;
}
