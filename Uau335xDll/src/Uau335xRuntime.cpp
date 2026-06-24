#include "Uau335xRuntime.h"

#include <Uau335x/Api.h>

#include <cstdint>
#include <cstring>
#include <vector>

namespace
{
    constexpr uint32_t kVersionMajor = 0;
    constexpr uint32_t kVersionMinor = 1;
    constexpr uint32_t kVersionPatch = 0;
    constexpr uint32_t kVersionBuild = 0;
    constexpr uint32_t kVersionPacked =
        (kVersionMajor << 24) |
        (kVersionMinor << 16) |
        (kVersionPatch << 8) |
        kVersionBuild;

    constexpr const char* kVersionString = "0.1.0-dev";

    struct ByteSpan
    {
        uintptr_t virtualAddress;
        const uint8_t* bytes;
        size_t size;
    };

    constexpr uint8_t kTextVirtualSizePatched[] = { 0x00, 0xE0, 0x5D, 0x00 };
    constexpr uint8_t kLoaderHookPatched[] = { 0xE9, 0xEB, 0x2B, 0x5D, 0x00, 0x90, 0x90, 0x90 };
    constexpr uint8_t kLoaderStubPatched[] = {
        0x68, 0x70, 0x42, 0x9E, 0x00,
        0xE8, 0x16, 0xE1, 0xE8, 0xFF,
        0x83, 0xC4, 0x04,
        0x55,
        0x8B, 0xEC,
        0xE8, 0x9B, 0x89, 0xA2, 0xFF,
        0xE9, 0xFE, 0xD3, 0xA2, 0xFF
    };
    constexpr uint8_t kDllNamePatched[] = {
        'U', 'a', 'u', '3', '3', '5', 'x', '.', 'd', 'l', 'l', '\0'
    };

    constexpr uint8_t kUiHideHelperPatched[] = { 0xEB, 0x1B };
    constexpr uint8_t kUiShowHelperPatched[] = { 0xEB, 0x1B };
    constexpr uint8_t kUiShowWrapperPatched[] = { 0xEB, 0x1A };
    constexpr uint8_t kUiHideWrapperPatched[] = { 0xEB, 0x1A };
    constexpr uint8_t kUiEnableWrapperPatched[] = { 0xEB, 0x1A };
    constexpr uint8_t kUiDisableWrapperPatched[] = { 0xEB, 0x1A };
    constexpr uint8_t kUiSetPointWrapperPatched[] = { 0xEB, 0x21 };
    constexpr uint8_t kUiClearAllPointsWrapperPatched[] = { 0xEB, 0x1A };

    constexpr ByteSpan kLoaderSpans[] = {
        { 0x00400210u, kTextVirtualSizePatched, sizeof(kTextVirtualSizePatched) },
        { 0x0040B7D0u, kLoaderHookPatched, sizeof(kLoaderHookPatched) },
        { 0x009DE3C0u, kLoaderStubPatched, sizeof(kLoaderStubPatched) },
        { 0x009E4270u, kDllNamePatched, sizeof(kDllNamePatched) },
    };

    constexpr ByteSpan kUiStateSpans[] = {
        { 0x0048F62Au, kUiHideHelperPatched, sizeof(kUiHideHelperPatched) },
        { 0x0048F66Au, kUiShowHelperPatched, sizeof(kUiShowHelperPatched) },
        { 0x0049FDA6u, kUiShowWrapperPatched, sizeof(kUiShowWrapperPatched) },
        { 0x0049FE06u, kUiHideWrapperPatched, sizeof(kUiHideWrapperPatched) },
        { 0x009770C6u, kUiEnableWrapperPatched, sizeof(kUiEnableWrapperPatched) },
        { 0x00977136u, kUiDisableWrapperPatched, sizeof(kUiDisableWrapperPatched) },
        { 0x0049DB4Du, kUiSetPointWrapperPatched, sizeof(kUiSetPointWrapperPatched) },
        { 0x0049E046u, kUiClearAllPointsWrapperPatched, sizeof(kUiClearAllPointsWrapperPatched) },
    };

    struct RuntimeState
    {
        char hostExecutablePath[MAX_PATH] = {};
        Uau335xClientType clientType = UAU335X_CLIENT_UNKNOWN;
        uint32_t featureMask = UAU335X_FEATURE_NONE;
        char featureMaskString[128] = "none";
    };

    RuntimeState g_state;
    INIT_ONCE g_runtimeInitOnce = INIT_ONCE_STATIC_INIT;

    bool MemoryEquals(uintptr_t virtualAddress, const uint8_t* expected, size_t size) noexcept
    {
        __try
        {
            const auto* memory = reinterpret_cast<const uint8_t*>(virtualAddress);
            return std::memcmp(memory, expected, size) == 0;
        }
        __except (EXCEPTION_EXECUTE_HANDLER)
        {
            return false;
        }
    }

    template <size_t Count>
    bool AllSpansMatch(const ByteSpan (&spans)[Count]) noexcept
    {
        for (const ByteSpan& span : spans)
        {
            if (!MemoryEquals(span.virtualAddress, span.bytes, span.size))
                return false;
        }

        return true;
    }

    bool ReadFixedFileVersion(const char* path, VS_FIXEDFILEINFO* outInfo) noexcept
    {
        if (path == nullptr || outInfo == nullptr)
            return false;

        DWORD handle = 0;
        const DWORD size = GetFileVersionInfoSizeA(path, &handle);
        if (size == 0)
            return false;

        std::vector<uint8_t> buffer(size);
        if (!GetFileVersionInfoA(path, handle, size, buffer.data()))
            return false;

        void* value = nullptr;
        UINT valueSize = 0;
        if (!VerQueryValueA(buffer.data(), "\\", &value, &valueSize))
            return false;

        if (value == nullptr || valueSize < sizeof(VS_FIXEDFILEINFO))
            return false;

        const auto* fixedInfo = static_cast<const VS_FIXEDFILEINFO*>(value);
        if (fixedInfo->dwSignature != 0xFEEF04BDu)
            return false;

        *outInfo = *fixedInfo;
        return true;
    }

    bool LooksLikeWow335a12340(const char* path) noexcept
    {
        VS_FIXEDFILEINFO fixedInfo = {};
        if (!ReadFixedFileVersion(path, &fixedInfo))
            return false;

        const WORD major = HIWORD(fixedInfo.dwFileVersionMS);
        const WORD minor = LOWORD(fixedInfo.dwFileVersionMS);
        const WORD patch = HIWORD(fixedInfo.dwFileVersionLS);
        const WORD build = LOWORD(fixedInfo.dwFileVersionLS);

        if (major != 3 || minor != 3 || patch != 5 || build != 12340)
            return false;

        const HMODULE host = GetModuleHandleA(nullptr);
        if (host == nullptr)
            return false;

        const auto* dos = reinterpret_cast<const IMAGE_DOS_HEADER*>(host);
        if (dos->e_magic != IMAGE_DOS_SIGNATURE)
            return false;

        const auto* nt = reinterpret_cast<const IMAGE_NT_HEADERS*>(
            reinterpret_cast<const uint8_t*>(host) + dos->e_lfanew
        );

        if (nt->Signature != IMAGE_NT_SIGNATURE)
            return false;

        if (nt->FileHeader.Machine != IMAGE_FILE_MACHINE_I386)
            return false;

        if (nt->FileHeader.NumberOfSections != 6)
            return false;

        if (nt->FileHeader.TimeDateStamp != 0x4C2452FEu)
            return false;

        if (nt->OptionalHeader.Magic != IMAGE_NT_OPTIONAL_HDR32_MAGIC)
            return false;

        if (nt->OptionalHeader.ImageBase != 0x00400000u)
            return false;

        if (nt->OptionalHeader.AddressOfEntryPoint != 0x00001000u)
            return false;

        return true;
    }

    void AppendFeatureName(char* out, size_t outSize, const char* text) noexcept
    {
        if (out == nullptr || outSize == 0 || text == nullptr)
            return;

        const size_t currentLen = std::strlen(out);
        if (currentLen >= outSize - 1)
            return;

        if (currentLen != 0)
            lstrcpynA(out + currentLen, ",", static_cast<int>(outSize - currentLen));

        const size_t afterCommaLen = std::strlen(out);
        if (afterCommaLen >= outSize - 1)
            return;

        lstrcpynA(out + afterCommaLen, text, static_cast<int>(outSize - afterCommaLen));
    }

    void BuildFeatureMaskString(uint32_t mask, char* out, size_t outSize) noexcept
    {
        if (out == nullptr || outSize == 0)
            return;

        out[0] = '\0';

        if ((mask & UAU335X_FEATURE_LOADER) != 0)
            AppendFeatureName(out, outSize, "loader");
        if ((mask & UAU335X_FEATURE_UI_STATE) != 0)
            AppendFeatureName(out, outSize, "ui-state");
        if ((mask & UAU335X_FEATURE_DEAD_CHAT) != 0)
            AppendFeatureName(out, outSize, "dead-chat");
        if ((mask & UAU335X_FEATURE_CGOBJECT) != 0)
            AppendFeatureName(out, outSize, "cgobject");

        if (out[0] == '\0')
            lstrcpynA(out, "none", static_cast<int>(outSize));
    }

    const char* ClientTypeString(Uau335xClientType type) noexcept
    {
        switch (type)
        {
        case UAU335X_CLIENT_WOW_335A_12340:
            return "wow-335a-12340";
        case UAU335X_CLIENT_UNKNOWN:
        default:
            return "unknown";
        }
    }

    void InitializeRuntimeBody() noexcept
    {
        const HMODULE host = GetModuleHandleA(nullptr);
        if (host != nullptr)
            GetModuleFileNameA(host, g_state.hostExecutablePath, MAX_PATH);

        g_state.clientType = LooksLikeWow335a12340(g_state.hostExecutablePath)
            ? UAU335X_CLIENT_WOW_335A_12340
            : UAU335X_CLIENT_UNKNOWN;

        uint32_t mask = UAU335X_FEATURE_NONE;

        if (AllSpansMatch(kLoaderSpans))
            mask |= UAU335X_FEATURE_LOADER;

        if (AllSpansMatch(kUiStateSpans))
            mask |= UAU335X_FEATURE_UI_STATE;

        if (g_state.clientType == UAU335X_CLIENT_WOW_335A_12340)
            mask |= UAU335X_FEATURE_CGOBJECT;

        g_state.featureMask = mask;
        BuildFeatureMaskString(g_state.featureMask, g_state.featureMaskString, sizeof(g_state.featureMaskString));
    }

    BOOL CALLBACK InitRuntimeOnce(PINIT_ONCE, PVOID parameter, PVOID*) noexcept
    {
        (void)parameter;
        InitializeRuntimeBody();
        return TRUE;
    }
}

namespace Uau335x
{
    void InitializeRuntime(HMODULE selfModule) noexcept
    {
        InitOnceExecuteOnce(&g_runtimeInitOnce, InitRuntimeOnce, selfModule, nullptr);
    }

    void WriteLoadMarker(HMODULE selfModule) noexcept
    {
        InitializeRuntime(selfModule);

        char dllPath[MAX_PATH] = {};
        const DWORD len = GetModuleFileNameA(selfModule, dllPath, MAX_PATH);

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

        char message[1024] = {};
        wsprintfA(
            message,
            "Uau335x.dll loaded.\r\n"
            "Local time: %04u-%02u-%02u %02u:%02u:%02u\r\n"
            "Module base: 0x%p\r\n"
            "Uau335x version: %s\r\n"
            "Host executable: %s\r\n"
            "Client type: %s\r\n"
            "Feature mask: 0x%08X\r\n"
            "Features: %s\r\n",
            st.wYear,
            st.wMonth,
            st.wDay,
            st.wHour,
            st.wMinute,
            st.wSecond,
            selfModule,
            kVersionString,
            g_state.hostExecutablePath,
            ClientTypeString(g_state.clientType),
            g_state.featureMask,
            g_state.featureMaskString
        );

        DWORD written = 0;
        WriteFile(file, message, lstrlenA(message), &written, nullptr);
        CloseHandle(file);
    }
}

extern "C" UAU335X_API int __cdecl Uau335x_IsLoaded(void)
{
    Uau335x::InitializeRuntime(nullptr);
    return 1;
}

extern "C" UAU335X_API uint32_t __cdecl Uau335x_GetVersionPacked(void)
{
    return kVersionPacked;
}

extern "C" UAU335X_API const char* __cdecl Uau335x_GetVersionString(void)
{
    return kVersionString;
}

extern "C" UAU335X_API Uau335xClientType __cdecl Uau335x_GetClientType(void)
{
    Uau335x::InitializeRuntime(nullptr);
    return g_state.clientType;
}

extern "C" UAU335X_API const char* __cdecl Uau335x_GetClientTypeString(void)
{
    Uau335x::InitializeRuntime(nullptr);
    return ClientTypeString(g_state.clientType);
}

extern "C" UAU335X_API uint32_t __cdecl Uau335x_GetFeatureMask(void)
{
    Uau335x::InitializeRuntime(nullptr);
    return g_state.featureMask;
}

extern "C" UAU335X_API int __cdecl Uau335x_HasFeature(uint32_t featureMask)
{
    Uau335x::InitializeRuntime(nullptr);
    return (g_state.featureMask & featureMask) == featureMask ? 1 : 0;
}

extern "C" UAU335X_API const char* __cdecl Uau335x_GetFeatureMaskString(void)
{
    Uau335x::InitializeRuntime(nullptr);
    return g_state.featureMaskString;
}

extern "C" UAU335X_API const char* __cdecl Uau335x_GetHostExecutablePath(void)
{
    Uau335x::InitializeRuntime(nullptr);
    return g_state.hostExecutablePath;
}
