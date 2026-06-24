#include <windows.h>

#include "Uau335xLua.h"
#include "Uau335xRuntime.h"

namespace
{
    void OutputDebugLine(const char* text) noexcept
    {
        OutputDebugStringA("[Uau335x] ");
        OutputDebugStringA(text != nullptr ? text : "(null)");
        OutputDebugStringA("\n");
    }

    DWORD WINAPI StartupThread(LPVOID parameter) noexcept
    {
        HMODULE self = static_cast<HMODULE>(parameter);

        OutputDebugLine("DLL_PROCESS_ATTACH observed.");
        Uau335x::InitializeRuntime(self);
        Uau335x::InstallLuaBridge(self);
        Uau335x::WriteLoadMarker(self);
        OutputDebugLine("runtime initialized; Lua bridge attempted; smoke-test marker written.");

        return 0;
    }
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

        Uau335x::InstallLuaBridge(module);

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
