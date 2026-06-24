#define WIN32_LEAN_AND_MEAN
#define NOMINMAX

#include <windows.h>

namespace
{
    void OutputDebugLine(const char* text)
    {
        OutputDebugStringA("[Uau335x] ");
        OutputDebugStringA(text);
        OutputDebugStringA("\n");
    }

    void WriteLoadMarker(HMODULE module)
    {
        char dllPath[MAX_PATH] = {};
        DWORD len = GetModuleFileNameA(module, dllPath, MAX_PATH);

        if (len == 0 || len >= MAX_PATH)
            return;

        char* lastSlash = nullptr;

        for (char* p = dllPath; *p != '\0'; ++p)
        {
            if (*p == '\\' || *p == '/')
                lastSlash = p;
        }

        if (lastSlash == nullptr)
            return;

        *(lastSlash + 1) = '\0';

        char markerPath[MAX_PATH] = {};
        lstrcpynA(markerPath, dllPath, MAX_PATH);
        lstrcatA(markerPath, "Uau335x.loaded.txt");

        HANDLE file = CreateFileA(
            markerPath,
            GENERIC_WRITE,
            FILE_SHARE_READ,
            nullptr,
            CREATE_ALWAYS,
            FILE_ATTRIBUTE_NORMAL,
            nullptr
        );

        if (file == INVALID_HANDLE_VALUE)
            return;

        SYSTEMTIME st = {};
        GetLocalTime(&st);

        char message[512] = {};
        wsprintfA(
            message,
            "Uau335x.dll loaded.\r\n"
            "Local time: %04u-%02u-%02u %02u:%02u:%02u\r\n"
            "Module base: 0x%p\r\n",
            st.wYear,
            st.wMonth,
            st.wDay,
            st.wHour,
            st.wMinute,
            st.wSecond,
            module
        );

        DWORD written = 0;
        WriteFile(file, message, lstrlenA(message), &written, nullptr);
        CloseHandle(file);
    }

    DWORD WINAPI StartupThread(LPVOID parameter)
    {
        HMODULE self = static_cast<HMODULE>(parameter);

        OutputDebugLine("DLL_PROCESS_ATTACH observed.");
        WriteLoadMarker(self);
        OutputDebugLine("smoke-test marker written.");

        return 0;
    }
}

extern "C" __declspec(dllexport)
unsigned Uau335x_Version()
{
    return 0x00010000u;
}

BOOL APIENTRY DllMain(
    HMODULE module,
    DWORD reason,
    LPVOID reserved
)
{
    (void)reserved;

    if (reason == DLL_PROCESS_ATTACH)
    {
        DisableThreadLibraryCalls(module);

        HANDLE thread = CreateThread(
            nullptr,
            0,
            StartupThread,
            module,
            0,
            nullptr
        );

        if (thread != nullptr)
            CloseHandle(thread);
    }

    return TRUE;
}
