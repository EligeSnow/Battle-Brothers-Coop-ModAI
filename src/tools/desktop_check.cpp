#include <windows.h>
#include <ShObjIdl.h>

#include <iostream>
#include <string>

int wmain(int argc, wchar_t** argv) {
    if (argc != 2) {
        std::wcerr << L"Usage: bb-coop-desktop-check.exe <reference-window-hwnd>\n";
        return 64;
    }
    HWND window = nullptr;
    try {
        window = reinterpret_cast<HWND>(std::stoull(argv[1]));
    } catch (...) {
        std::wcerr << L"Invalid HWND\n";
        return 64;
    }
    if (!IsWindow(window)) {
        std::wcerr << L"Reference window no longer exists\n";
        return 1;
    }

    const HRESULT init = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    if (FAILED(init)) return 1;
    IVirtualDesktopManager* desktops = nullptr;
    const HRESULT created = CoCreateInstance(CLSID_VirtualDesktopManager, nullptr,
                                              CLSCTX_ALL, IID_PPV_ARGS(&desktops));
    if (FAILED(created)) {
        CoUninitialize();
        return 1;
    }
    GUID id{};
    BOOL isCurrent = FALSE;
    const HRESULT idResult = desktops->GetWindowDesktopId(window, &id);
    const HRESULT currentResult = desktops->IsWindowOnCurrentVirtualDesktop(window, &isCurrent);
    desktops->Release();
    CoUninitialize();
    if (FAILED(idResult) || FAILED(currentResult)) return 1;
    std::wcout << L"REFERENCE_DESKTOP_ACTIVE=" << (isCurrent ? L"YES" : L"NO") << L'\n';
    return 0;
}
