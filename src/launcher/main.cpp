#include <windows.h>
#include <bcrypt.h>
#include <winver.h>
#include <ShObjIdl.h>

#include <array>
#include <cstdint>
#include <filesystem>
#include <iomanip>
#include <iostream>
#include <limits>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
constexpr wchar_t kExpectedVersion[] = L"1.5.0.15";
constexpr wchar_t kExpectedExeHash[] =
    L"9BE89DBE2D4F893A8E2A82FF9B96B9F6A40377A3C3FAD3AE9021746EAD8BBC53";
constexpr wchar_t kExpectedDataHash[] =
    L"1195D363D7A2268C8EB719FEE8CF0976975FEA4054ED8BFFB81B98D3D4B5AE7E";

std::wstring sha256(const std::filesystem::path& path) {
    BCRYPT_ALG_HANDLE algorithm = nullptr;
    BCRYPT_HASH_HANDLE hash = nullptr;
    HANDLE file = INVALID_HANDLE_VALUE;
    std::vector<BYTE> object;
    std::array<BYTE, 32> digest{};
    auto cleanup = [&] {
        if (file != INVALID_HANDLE_VALUE) CloseHandle(file);
        if (hash != nullptr) BCryptDestroyHash(hash);
        if (algorithm != nullptr) BCryptCloseAlgorithmProvider(algorithm, 0);
    };

    NTSTATUS status = BCryptOpenAlgorithmProvider(&algorithm, BCRYPT_SHA256_ALGORITHM, nullptr, 0);
    if (status < 0) throw std::runtime_error("BCryptOpenAlgorithmProvider failed");
    DWORD objectLength = 0;
    DWORD resultLength = 0;
    status = BCryptGetProperty(algorithm, BCRYPT_OBJECT_LENGTH,
                               reinterpret_cast<PUCHAR>(&objectLength), sizeof(objectLength),
                               &resultLength, 0);
    if (status < 0) { cleanup(); throw std::runtime_error("BCryptGetProperty failed"); }
    object.resize(objectLength);
    status = BCryptCreateHash(algorithm, &hash, object.data(), static_cast<ULONG>(object.size()),
                              nullptr, 0, 0);
    if (status < 0) { cleanup(); throw std::runtime_error("BCryptCreateHash failed"); }
    file = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING,
                       FILE_ATTRIBUTE_NORMAL | FILE_FLAG_SEQUENTIAL_SCAN, nullptr);
    if (file == INVALID_HANDLE_VALUE) { cleanup(); throw std::runtime_error("cannot open hash target"); }

    std::vector<BYTE> chunk(1024 * 1024);
    for (;;) {
        DWORD read = 0;
        if (!ReadFile(file, chunk.data(), static_cast<DWORD>(chunk.size()), &read, nullptr)) {
            cleanup(); throw std::runtime_error("ReadFile failed");
        }
        if (read == 0) break;
        status = BCryptHashData(hash, chunk.data(), read, 0);
        if (status < 0) { cleanup(); throw std::runtime_error("BCryptHashData failed"); }
    }
    status = BCryptFinishHash(hash, digest.data(), static_cast<ULONG>(digest.size()), 0);
    cleanup();
    if (status < 0) throw std::runtime_error("BCryptFinishHash failed");

    std::wostringstream out;
    out << std::uppercase << std::hex << std::setfill(L'0');
    for (BYTE value : digest) out << std::setw(2) << static_cast<unsigned int>(value);
    return out.str();
}

std::wstring versionOf(const std::filesystem::path& path) {
    DWORD ignored = 0;
    DWORD size = GetFileVersionInfoSizeW(path.c_str(), &ignored);
    if (size == 0) throw std::runtime_error("GetFileVersionInfoSizeW failed");
    std::vector<BYTE> data(size);
    if (!GetFileVersionInfoW(path.c_str(), 0, size, data.data()))
        throw std::runtime_error("GetFileVersionInfoW failed");
    VS_FIXEDFILEINFO* info = nullptr;
    UINT length = 0;
    if (!VerQueryValueW(data.data(), L"\\", reinterpret_cast<void**>(&info), &length) || info == nullptr)
        throw std::runtime_error("VerQueryValueW failed");
    std::wostringstream out;
    out << HIWORD(info->dwFileVersionMS) << L'.' << LOWORD(info->dwFileVersionMS) << L'.'
        << HIWORD(info->dwFileVersionLS) << L'.' << LOWORD(info->dwFileVersionLS);
    return out.str();
}

void verifyTarget(const std::filesystem::path& root) {
    const auto exe = root / L"win32" / L"BattleBrothers.exe";
    const auto data = root / L"data" / L"data_001.dat";
    if (!std::filesystem::is_regular_file(exe) || !std::filesystem::is_regular_file(data))
        throw std::runtime_error("target is not a complete Battle Brothers test copy");
    if (versionOf(exe) != kExpectedVersion) throw std::runtime_error("unexpected Battle Brothers version");
    if (sha256(exe) != kExpectedExeHash) throw std::runtime_error("BattleBrothers.exe hash mismatch");
    if (sha256(data) != kExpectedDataHash) throw std::runtime_error("data_001.dat hash mismatch");
}

std::uintptr_t bridgeInitializerOffset(const std::filesystem::path& dll) {
    HMODULE mapped = LoadLibraryExW(dll.c_str(), nullptr, DONT_RESOLVE_DLL_REFERENCES);
    if (mapped == nullptr) throw std::runtime_error("cannot inspect bridge DLL exports");
    FARPROC initializer = GetProcAddress(mapped, "BB_CoopInitialize");
    if (initializer == nullptr) {
        FreeLibrary(mapped);
        throw std::runtime_error("bridge initializer export not found");
    }
    const auto offset = reinterpret_cast<std::uintptr_t>(initializer) -
                        reinterpret_cast<std::uintptr_t>(mapped);
    FreeLibrary(mapped);
    return offset;
}

void requireActiveAnchorDesktop(const wchar_t* argument) {
    std::uintptr_t rawHandle = 0;
    try {
        const std::wstring value(argument);
        std::size_t parsed = 0;
        const auto numericHandle = std::stoull(value, &parsed, 10);
        if (numericHandle > std::numeric_limits<std::uintptr_t>::max())
            throw std::invalid_argument("window handle out of range");
        rawHandle = static_cast<std::uintptr_t>(numericHandle);
        if (parsed != value.size() || rawHandle == 0)
            throw std::invalid_argument("invalid window handle");
    } catch (const std::exception&) {
        throw std::runtime_error("invalid desktop anchor window handle");
    }
    const HWND anchor = reinterpret_cast<HWND>(rawHandle);
    if (!IsWindow(anchor)) throw std::runtime_error("desktop anchor window is missing");

    const HRESULT initialized = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    if (FAILED(initialized)) throw std::runtime_error("cannot initialize virtual desktop check");
    IVirtualDesktopManager* desktops = nullptr;
    const HRESULT created = CoCreateInstance(CLSID_VirtualDesktopManager, nullptr,
                                             CLSCTX_ALL, IID_PPV_ARGS(&desktops));
    GUID desktopId{};
    BOOL isCurrent = FALSE;
    const HRESULT identified = SUCCEEDED(created)
        ? desktops->GetWindowDesktopId(anchor, &desktopId) : created;
    const HRESULT checked = SUCCEEDED(identified)
        ? desktops->IsWindowOnCurrentVirtualDesktop(anchor, &isCurrent) : identified;
    if (desktops != nullptr) desktops->Release();
    CoUninitialize();
    if (FAILED(checked)) throw std::runtime_error("cannot verify active virtual desktop");
    if (!isCurrent) throw std::runtime_error("desktop anchor is not on the active virtual desktop; refusing visible launch");
}

void injectAndResume(const std::filesystem::path& exe, const std::filesystem::path& dll,
                     std::uintptr_t initializerOffset, bool minimized) {
    STARTUPINFOW startup{};
    startup.cb = sizeof(startup);
    if (minimized) {
        startup.dwFlags = STARTF_USESHOWWINDOW;
        startup.wShowWindow = SW_SHOWMINNOACTIVE;
    }
    PROCESS_INFORMATION process{};
    std::wstring command = L"\"" + exe.wstring() + L"\"";
    if (!CreateProcessW(exe.c_str(), command.data(), nullptr, nullptr, FALSE, CREATE_SUSPENDED,
                        nullptr, exe.parent_path().c_str(), &startup, &process))
        throw std::runtime_error("CreateProcessW failed");

    const SIZE_T bytes = (dll.wstring().size() + 1) * sizeof(wchar_t);
    void* remote = VirtualAllocEx(process.hProcess, nullptr, bytes, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE);
    if (remote == nullptr || !WriteProcessMemory(process.hProcess, remote, dll.wstring().c_str(), bytes, nullptr)) {
        TerminateProcess(process.hProcess, 1);
        CloseHandle(process.hThread); CloseHandle(process.hProcess);
        throw std::runtime_error("cannot stage bridge DLL");
    }
    auto loadLibrary = reinterpret_cast<LPTHREAD_START_ROUTINE>(
        GetProcAddress(GetModuleHandleW(L"kernel32.dll"), "LoadLibraryW"));
    HANDLE thread = CreateRemoteThread(process.hProcess, nullptr, 0, loadLibrary, remote, 0, nullptr);
    if (thread == nullptr) {
        VirtualFreeEx(process.hProcess, remote, 0, MEM_RELEASE);
        TerminateProcess(process.hProcess, 1);
        CloseHandle(process.hThread); CloseHandle(process.hProcess);
        throw std::runtime_error("CreateRemoteThread failed");
    }
    const DWORD loadWait = WaitForSingleObject(thread, 10000);
    DWORD loaded = 0;
    if (loadWait == WAIT_OBJECT_0) GetExitCodeThread(thread, &loaded);
    CloseHandle(thread);
    VirtualFreeEx(process.hProcess, remote, 0, MEM_RELEASE);
    if (loaded == 0) {
        TerminateProcess(process.hProcess, 1);
        CloseHandle(process.hThread); CloseHandle(process.hProcess);
        throw std::runtime_error("LoadLibraryW failed or timed out; test game was not resumed");
    }
    auto remoteInitializer = reinterpret_cast<LPTHREAD_START_ROUTINE>(
        static_cast<std::uintptr_t>(loaded) + initializerOffset);
    HANDLE initThread = CreateRemoteThread(process.hProcess, nullptr, 0,
                                           remoteInitializer, nullptr, 0, nullptr);
    if (initThread == nullptr) {
        TerminateProcess(process.hProcess, 1);
        CloseHandle(process.hThread); CloseHandle(process.hProcess);
        throw std::runtime_error("cannot start bridge initializer");
    }
    const DWORD initWait = WaitForSingleObject(initThread, 10000);
    DWORD initialized = 0;
    if (initWait == WAIT_OBJECT_0) GetExitCodeThread(initThread, &initialized);
    CloseHandle(initThread);
    if (initialized != 1) {
        TerminateProcess(process.hProcess, 1);
        CloseHandle(process.hThread); CloseHandle(process.hProcess);
        throw std::runtime_error("bridge initialization failed; test game was not resumed");
    }
    if (ResumeThread(process.hThread) == static_cast<DWORD>(-1)) {
        TerminateProcess(process.hProcess, 1);
        CloseHandle(process.hThread); CloseHandle(process.hProcess);
        throw std::runtime_error("cannot resume test game after bridge initialization");
    }
    CloseHandle(process.hThread);
    CloseHandle(process.hProcess);
}
} // namespace

int wmain(int argc, wchar_t** argv) {
    if (argc != 3 && argc != 6 && argc != 7) {
        std::wcerr << L"Usage: bb-coop-launcher.exe <test-copy> <bridge.dll> [--launch --anchor-hwnd <decimal-hwnd> [--minimized]]\n";
        return 64;
    }
    try {
        if (argc >= 6 && (std::wstring(argv[3]) != L"--launch" ||
                          std::wstring(argv[4]) != L"--anchor-hwnd"))
            throw std::runtime_error("unknown launch options");
        if (argc == 7 && std::wstring(argv[6]) != L"--minimized")
            throw std::runtime_error("unknown launch options");
        const auto root = std::filesystem::weakly_canonical(argv[1]);
        const auto dll = std::filesystem::weakly_canonical(argv[2]);
        const auto original = std::filesystem::weakly_canonical(L"C:\\Games\\Battle Brothers");
        if (root == original)
            throw std::runtime_error("refusing to launch the original Battle Brothers install");
        verifyTarget(root);
        if (!std::filesystem::is_regular_file(dll)) throw std::runtime_error("bridge DLL not found");
        const auto initializerOffset = bridgeInitializerOffset(dll);
        std::wcout << L"VERIFIED: Battle Brothers GOG " << kExpectedVersion << L" test copy\n";
        std::wcout << L"BRIDGE: " << dll << L"\n";
        if (argc >= 6 && std::wstring(argv[3]) == L"--launch" &&
            std::wstring(argv[4]) == L"--anchor-hwnd") {
            requireActiveAnchorDesktop(argv[5]);
            injectAndResume(root / L"win32" / L"BattleBrothers.exe", dll,
                            initializerOffset, argc == 7);
            std::wcout << L"STARTED: test copy launched with the bridge\n";
        } else {
            std::wcout << L"DRY-RUN: visible launch requires an active virtual desktop anchor\n";
        }
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "ERROR: " << error.what() << '\n';
        return 1;
    }
}
