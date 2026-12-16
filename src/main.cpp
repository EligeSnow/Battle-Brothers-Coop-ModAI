#include <windows.h>
#include <bcrypt.h>
#include <winver.h>

#include <array>
#include <filesystem>
#include <iomanip>
#include <iostream>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

namespace
{
constexpr wchar_t kExpectedExeHash[] =
    L"9BE89DBE2D4F893A8E2A82FF9B96B9F6A40377A3C3FAD3AE9021746EAD8BBC53";
constexpr wchar_t kExpectedDataHash[] =
    L"1195D363D7A2268C8EB719FEE8CF0976975FEA4054ED8BFFB81B98D3D4B5AE7E";
constexpr wchar_t kExpectedVersion[] = L"1.5.0.15";

std::wstring sha256File(const std::filesystem::path& path)
{
    BCRYPT_ALG_HANDLE algorithm = nullptr;
    BCRYPT_HASH_HANDLE hash = nullptr;
    HANDLE file = INVALID_HANDLE_VALUE;
    std::vector<BYTE> hashObject;
    std::array<BYTE, 32> digest{};

    NTSTATUS status = BCryptOpenAlgorithmProvider(&algorithm, BCRYPT_SHA256_ALGORITHM, nullptr, 0);
    if (status < 0)
    {
        throw std::runtime_error("BCryptOpenAlgorithmProvider failed");
    }

    DWORD objectLength = 0;
    DWORD resultLength = 0;
    status = BCryptGetProperty(
        algorithm,
        BCRYPT_OBJECT_LENGTH,
        reinterpret_cast<PUCHAR>(&objectLength),
        sizeof(objectLength),
        &resultLength,
        0);
    if (status < 0)
    {
        BCryptCloseAlgorithmProvider(algorithm, 0);
        throw std::runtime_error("BCryptGetProperty failed");
    }

    hashObject.resize(objectLength);
    status = BCryptCreateHash(
        algorithm,
        &hash,
        hashObject.data(),
        static_cast<ULONG>(hashObject.size()),
        nullptr,
        0,
        0);
    if (status < 0)
    {
        BCryptCloseAlgorithmProvider(algorithm, 0);
        throw std::runtime_error("BCryptCreateHash failed");
    }

    file = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING,
                       FILE_ATTRIBUTE_NORMAL | FILE_FLAG_SEQUENTIAL_SCAN, nullptr);
    if (file == INVALID_HANDLE_VALUE)
    {
        BCryptDestroyHash(hash);
        BCryptCloseAlgorithmProvider(algorithm, 0);
        throw std::runtime_error("cannot open file (Windows error " +
                                 std::to_string(GetLastError()) + ")");
    }

    // A one-megabyte buffer must be heap-allocated. The x86 executable's
    // default stack is smaller than that, so keeping it as std::array here
    // would crash the compatibility check before it reads the game files.
    std::vector<BYTE> chunk(1024 * 1024);
    for (;;)
    {
        DWORD bytesRead = 0;
        if (!ReadFile(file, chunk.data(), static_cast<DWORD>(chunk.size()), &bytesRead, nullptr))
        {
            const DWORD error = GetLastError();
            CloseHandle(file);
            BCryptDestroyHash(hash);
            BCryptCloseAlgorithmProvider(algorithm, 0);
            throw std::runtime_error("ReadFile failed (Windows error " + std::to_string(error) + ")");
        }
        if (bytesRead == 0)
        {
            break;
        }
        status = BCryptHashData(hash, chunk.data(), bytesRead, 0);
        if (status < 0)
        {
            CloseHandle(file);
            BCryptDestroyHash(hash);
            BCryptCloseAlgorithmProvider(algorithm, 0);
            throw std::runtime_error("BCryptHashData failed");
        }
    }

    status = BCryptFinishHash(hash, digest.data(), static_cast<ULONG>(digest.size()), 0);
    CloseHandle(file);
    BCryptDestroyHash(hash);
    BCryptCloseAlgorithmProvider(algorithm, 0);
    if (status < 0)
    {
        throw std::runtime_error("BCryptFinishHash failed");
    }

    std::wostringstream output;
    output << std::uppercase << std::hex << std::setfill(L'0');
    for (BYTE value : digest)
    {
        output << std::setw(2) << static_cast<unsigned int>(value);
    }
    return output.str();
}

std::wstring versionString(const std::filesystem::path& executable)
{
    DWORD unused = 0;
    const DWORD size = GetFileVersionInfoSizeW(executable.c_str(), &unused);
    if (size == 0)
    {
        throw std::runtime_error("GetFileVersionInfoSizeW failed");
    }

    std::vector<BYTE> data(size);
    if (!GetFileVersionInfoW(executable.c_str(), 0, size, data.data()))
    {
        throw std::runtime_error("GetFileVersionInfoW failed");
    }

    VS_FIXEDFILEINFO* info = nullptr;
    UINT length = 0;
    if (!VerQueryValueW(data.data(), L"\\", reinterpret_cast<LPVOID*>(&info), &length) ||
        info == nullptr)
    {
        throw std::runtime_error("VerQueryValueW failed");
    }

    std::wostringstream output;
    output << HIWORD(info->dwFileVersionMS) << L'.' << LOWORD(info->dwFileVersionMS) << L'.'
           << HIWORD(info->dwFileVersionLS) << L'.' << LOWORD(info->dwFileVersionLS);
    return output.str();
}

int fail(const std::wstring& message)
{
    std::wcerr << L"INCOMPATIBLE: " << message << L'\n';
    return 2;
}
} // namespace

int wmain(int argc, wchar_t** argv)
{
    if (argc != 2)
    {
        std::wcerr << L"Usage: bb-coop-compat-check <Battle Brothers test-copy directory>\n";
        return 64;
    }

    try
    {
        const std::filesystem::path root = std::filesystem::weakly_canonical(argv[1]);
        const std::filesystem::path executable = root / L"win32" / L"BattleBrothers.exe";
        const std::filesystem::path data = root / L"data" / L"data_001.dat";

        if (!std::filesystem::is_regular_file(executable) || !std::filesystem::is_regular_file(data))
        {
            return fail(L"the supplied directory is not a Battle Brothers test copy");
        }

        const std::wstring detectedVersion = versionString(executable);
        const std::wstring executableHash = sha256File(executable);
        const std::wstring dataHash = sha256File(data);

        if (detectedVersion != kExpectedVersion)
        {
            return fail(L"version " + detectedVersion + L"; expected " + kExpectedVersion);
        }
        if (executableHash != kExpectedExeHash)
        {
            return fail(L"BattleBrothers.exe SHA-256 does not match the approved 1.5.0.15 build");
        }
        if (dataHash != kExpectedDataHash)
        {
            return fail(L"data_001.dat SHA-256 does not match the approved base archive");
        }

        std::wcout << L"COMPATIBLE: GOG Battle Brothers " << detectedVersion
                   << L" test copy verified. No game files were changed.\n";
        return 0;
    }
    catch (const std::exception& error)
    {
        std::cerr << "ERROR: " << error.what() << '\n';
        return 1;
    }
}
