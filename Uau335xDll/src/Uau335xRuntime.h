#pragma once

#include <windows.h>

namespace Uau335x
{
    void InitializeRuntime(HMODULE selfModule) noexcept;
    void WriteLoadMarker(HMODULE selfModule) noexcept;
}
