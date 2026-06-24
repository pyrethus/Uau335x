#include "Uau335xLua.h"

#include <Uau335x/Api.h>

#include <algorithm>
#include <cstdint>
#include <cstring>
#include <cmath>
#include <vector>

namespace
{
    constexpr uintptr_t kFrameScriptLoadFunctionsAddress = 0x005120E0u;
    constexpr uintptr_t kFrameScriptLoadFunctionsCallAddress = 0x0052AB16u;
    constexpr uintptr_t kFrameScriptLoadFunctionsCallOperandAddress = 0x0052AB17u;
    constexpr uintptr_t kFrameScriptLoadFunctionsCallNextAddress = 0x0052AB1Bu;

    constexpr uintptr_t kLuaStateGlobalAddress = 0x00D3F78Cu;
    constexpr uintptr_t kLuaGcLinkGlobalAddress = 0x00D4139Cu;
    constexpr uintptr_t kLuaCallbackLowerBoundAddress = 0x00D415B8u;
    constexpr uintptr_t kLuaCallbackUpperBoundAddress = 0x00D415BCu;

    constexpr uintptr_t kWowTextLowerBound = 0x00401000u;
    constexpr uintptr_t kWowPatchedTextUpperBound = 0x009DF000u;

    constexpr uint8_t kOriginalLoadFunctionsCall[] = { 0xE8, 0xC5, 0x75, 0xFE, 0xFF };
    constexpr int kLuaGlobalsIndex = -10002;

    using FrameScriptLoadFunctionsFn = void(__cdecl*)();
    using FrameScriptRegisterFunctionFn = void(__cdecl*)(const char* name, void* callback);
    using LuaPushNilFn = void(__cdecl*)(int luaState);
    using LuaPushNumberFn = void(__cdecl*)(int luaState, double value);
    using LuaPushIntegerFn = void(__cdecl*)(int luaState, int value);
    using LuaPushStringFn = void(__cdecl*)(int luaState, const char* value);
    using LuaGetStringArgFn = const char*(__cdecl*)(int luaState, int index, uint32_t* outLength);
    using LuaGetNumberArgFn = double(__cdecl*)(int luaState, int index);
    using LuaStackIndexFn = void(__cdecl*)(int luaState, int index);

    const auto FrameScriptLoadFunctions = reinterpret_cast<FrameScriptLoadFunctionsFn>(kFrameScriptLoadFunctionsAddress);
    const auto FrameScriptRegisterFunction = reinterpret_cast<FrameScriptRegisterFunctionFn>(0x00817F90u);
    const auto LuaPushNil = reinterpret_cast<LuaPushNilFn>(0x0084E280u);
    const auto LuaPushNumber = reinterpret_cast<LuaPushNumberFn>(0x0084E2A0u);
    const auto LuaPushInteger = reinterpret_cast<LuaPushIntegerFn>(0x0084E2D0u);
    const auto LuaPushString = reinterpret_cast<LuaPushStringFn>(0x0084E350u);
    const auto LuaGetStringArg = reinterpret_cast<LuaGetStringArgFn>(0x0084E0E0u);
    const auto LuaGetNumberArg = reinterpret_cast<LuaGetNumberArgFn>(0x0084E030u);
    const auto LuaInsert = reinterpret_cast<LuaStackIndexFn>(0x0084DCC0u);
    const auto LuaSetTable = reinterpret_cast<LuaStackIndexFn>(0x0084E970u);

    LONG g_luaBridgeInstalled = 0;

    constexpr size_t kCgObjectSnapshotMax = 512;
    constexpr size_t kCgObjectSnapshotNameSize = 128;

    struct CgObjectSnapshotRow
    {
        Uau335x_Guid guid = {};
        uint32_t typeFlags = 0;
        uintptr_t vtable = 0;
        bool isCurrentTarget = false;
        bool canTarget = false;
        bool hasReactionToPlayer = false;
        int32_t reactionToPlayer = -1;
        bool isEnemyToPlayer = false;
        bool isFriendToPlayer = false;
        bool playerCanAttack = false;
        bool playerCanAssist = false;
        bool hasCreatureTypeId = false;
        int32_t creatureTypeId = 0;
        bool hasPosition = false;
        Uau335x_C3Vector position = {};
        bool hasDistanceToPlayer = false;
        float distanceSquaredToPlayer = -1.0f;
        float distanceToPlayer = -1.0f;
        char name[kCgObjectSnapshotNameSize] = {};
    };

    struct CgObjectSnapshotBuildContext
    {
        Uau335x_Guid currentTarget = {};
        bool hasCurrentTarget = false;
        bool truncated = false;
    };

    std::vector<CgObjectSnapshotRow> g_cgObjectSnapshot;
    bool g_cgObjectSnapshotTruncated = false;

    struct TextSectionRange
    {
        uintptr_t begin = 0;
        uintptr_t end = 0;
    };

    bool WriteMemory(void* address, const void* data, size_t size) noexcept
    {
        if (address == nullptr || data == nullptr || size == 0)
            return false;

        DWORD oldProtect = 0;
        if (!VirtualProtect(address, size, PAGE_EXECUTE_READWRITE, &oldProtect))
            return false;

        std::memcpy(address, data, size);
        FlushInstructionCache(GetCurrentProcess(), address, size);

        DWORD ignored = 0;
        VirtualProtect(address, size, oldProtect, &ignored);
        return true;
    }

    bool ReadTextSectionRange(HMODULE module, TextSectionRange* outRange) noexcept
    {
        if (module == nullptr || outRange == nullptr)
            return false;

        const auto* base = reinterpret_cast<const uint8_t*>(module);
        const auto* dos = reinterpret_cast<const IMAGE_DOS_HEADER*>(base);
        if (dos->e_magic != IMAGE_DOS_SIGNATURE)
            return false;

        const auto* nt = reinterpret_cast<const IMAGE_NT_HEADERS*>(base + dos->e_lfanew);
        if (nt->Signature != IMAGE_NT_SIGNATURE)
            return false;
        if (nt->OptionalHeader.Magic != IMAGE_NT_OPTIONAL_HDR32_MAGIC)
            return false;

        const auto* section = IMAGE_FIRST_SECTION(nt);
        for (WORD i = 0; i < nt->FileHeader.NumberOfSections; ++i, ++section)
        {
            if (std::memcmp(section->Name, ".text", 5) != 0)
                continue;

            outRange->begin = reinterpret_cast<uintptr_t>(base) + section->VirtualAddress;
            outRange->end = outRange->begin + section->Misc.VirtualSize;
            return outRange->begin < outRange->end;
        }

        return false;
    }

    bool IsExpectedClientImage() noexcept
    {
        const HMODULE host = GetModuleHandleA(nullptr);
        if (host == nullptr)
            return false;

        const auto* base = reinterpret_cast<const uint8_t*>(host);
        const auto* dos = reinterpret_cast<const IMAGE_DOS_HEADER*>(base);
        if (dos->e_magic != IMAGE_DOS_SIGNATURE)
            return false;

        const auto* nt = reinterpret_cast<const IMAGE_NT_HEADERS*>(base + dos->e_lfanew);
        if (nt->Signature != IMAGE_NT_SIGNATURE)
            return false;
        if (nt->FileHeader.Machine != IMAGE_FILE_MACHINE_I386)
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

    int GetLuaState() noexcept
    {
        __try
        {
            return *reinterpret_cast<int*>(kLuaStateGlobalAddress);
        }
        __except (EXCEPTION_EXECUTE_HANDLER)
        {
            return 0;
        }
    }

    uint32_t GetLuaGcLink() noexcept
    {
        __try
        {
            return *reinterpret_cast<uint32_t*>(kLuaGcLinkGlobalAddress);
        }
        __except (EXCEPTION_EXECUTE_HANDLER)
        {
            return 0;
        }
    }

    void LuaPushBooleanRaw(int luaState, bool value) noexcept
    {
        if (luaState == 0)
            return;

        const int top = *reinterpret_cast<int*>(luaState + 0x0C);
        *reinterpret_cast<int*>(top) = value ? 1 : 0;
        *reinterpret_cast<int*>(top + 0x08) = 1;
        *reinterpret_cast<uint32_t*>(top + 0x0C) = GetLuaGcLink();
        *reinterpret_cast<int*>(luaState + 0x0C) = top + 0x10;
    }

    void LuaSetGlobalFromTopValue(int luaState, const char* name) noexcept
    {
        if (luaState == 0 || name == nullptr)
            return;

        LuaPushString(luaState, name);
        LuaInsert(luaState, -2);
        LuaSetTable(luaState, kLuaGlobalsIndex);
    }

    void LuaSetGlobalBoolean(int luaState, const char* name, bool value) noexcept
    {
        LuaPushBooleanRaw(luaState, value);
        LuaSetGlobalFromTopValue(luaState, name);
    }

    void PushUInt32(int luaState, uint32_t value) noexcept
    {
        LuaPushNumber(luaState, static_cast<double>(value));
    }

    void PushPointer32(int luaState, uintptr_t value) noexcept
    {
        LuaPushNumber(luaState, static_cast<double>(static_cast<uint32_t>(value)));
    }

    int PushTruthy(int luaState, bool value) noexcept
    {
        if (value)
            LuaPushNumber(luaState, 1.0);
        else
            LuaPushNil(luaState);
        return 1;
    }

    bool SameGuid(const Uau335x_Guid& a, const Uau335x_Guid& b) noexcept
    {
        return a.low == b.low && a.high == b.high;
    }

    int __cdecl BuildCgObjectSnapshotCallback(Uau335x_Guid guid, void* userData)
    {
        auto* context = static_cast<CgObjectSnapshotBuildContext*>(userData);
        if (context == nullptr)
            return 0;

        if (g_cgObjectSnapshot.size() >= kCgObjectSnapshotMax)
        {
            context->truncated = true;
            return 0;
        }

        Uau335x_CGObject* object = Uau335x_ObjectClient__FindObjectByGuidAndTypeMask(guid, 0xFFFFFFFFu);
        if (object == nullptr)
            return 1;

        CgObjectSnapshotRow row = {};
        row.guid = guid;
        row.typeFlags = Uau335x_CGObject__GetTypeFlags(object);
        row.vtable = Uau335x_CGObject__GetVTable(object);
        row.isCurrentTarget = context->hasCurrentTarget && SameGuid(guid, context->currentTarget);
        row.canTarget = Uau335x_CGObject__CanTarget(object) != 0;
        row.hasPosition = Uau335x_CGObject__GetWorldPosition(object, &row.position) != 0;
        row.hasDistanceToPlayer = Uau335x_CGObject__GetDistanceSquaredToPlayer(object, &row.distanceSquaredToPlayer) != 0;
        if (row.hasDistanceToPlayer)
            row.distanceToPlayer = static_cast<float>(std::sqrt(static_cast<double>(row.distanceSquaredToPlayer)));

        if ((row.typeFlags & 0x00000008u) != 0)
        {
            row.hasReactionToPlayer = Uau335x_CGUnit__GetReactionToPlayer(object, &row.reactionToPlayer) != 0;
            if (row.hasReactionToPlayer)
            {
                row.isEnemyToPlayer = row.reactionToPlayer < 2;
                row.isFriendToPlayer = row.reactionToPlayer >= 4;
            }
            row.playerCanAttack = Uau335x_CGUnit__PlayerCanAttack(object) != 0;
            row.playerCanAssist = Uau335x_CGUnit__PlayerCanAssist(object) != 0;
            row.hasCreatureTypeId = Uau335x_CGUnit__GetCreatureTypeId(object, &row.creatureTypeId) != 0;
        }

        if (!Uau335x_CGObject__CopyName(object, row.name, static_cast<uint32_t>(sizeof(row.name))))
            row.name[0] = '\0';

        g_cgObjectSnapshot.push_back(row);
        return 1;
    }

    uint32_t FeatureMaskFromName(const char* text) noexcept
    {
        if (text == nullptr)
            return UAU335X_FEATURE_NONE;

        if (lstrcmpiA(text, "loader") == 0)
            return UAU335X_FEATURE_LOADER;
        if (lstrcmpiA(text, "ui-state") == 0 || lstrcmpiA(text, "ui_state") == 0)
            return UAU335X_FEATURE_UI_STATE;
        if (lstrcmpiA(text, "dead-chat") == 0 || lstrcmpiA(text, "dead_chat") == 0)
            return UAU335X_FEATURE_DEAD_CHAT;
        if (lstrcmpiA(text, "cgobject") == 0 || lstrcmpiA(text, "cg-object") == 0 || lstrcmpiA(text, "cg_object") == 0)
            return UAU335X_FEATURE_CGOBJECT;

        return UAU335X_FEATURE_NONE;
    }

    uint32_t FeatureMaskFromLuaArg(int luaState) noexcept
    {
        uint32_t length = 0;
        const char* text = LuaGetStringArg(luaState, 1, &length);
        if (text != nullptr && length > 0)
        {
            const uint32_t namedMask = FeatureMaskFromName(text);
            if (namedMask != UAU335X_FEATURE_NONE)
                return namedMask;
        }

        const double numeric = LuaGetNumberArg(luaState, 1);
        if (numeric <= 0.0)
            return UAU335X_FEATURE_NONE;

        return static_cast<uint32_t>(numeric);
    }

    int __cdecl Lua_IsUau335x(int luaState)
    {
        return PushTruthy(luaState, true);
    }

    int __cdecl Lua_GetUau335xClientType(int luaState)
    {
        LuaPushInteger(luaState, static_cast<int>(Uau335x_GetClientType()));
        return 1;
    }

    int __cdecl Lua_GetUau335xClientTypeString(int luaState)
    {
        LuaPushString(luaState, Uau335x_GetClientTypeString());
        return 1;
    }

    int __cdecl Lua_GetUau335xVersion(int luaState)
    {
        const uint32_t packed = Uau335x_GetVersionPacked();
        LuaPushInteger(luaState, static_cast<int>((packed >> 24) & 0xFFu));
        LuaPushInteger(luaState, static_cast<int>((packed >> 16) & 0xFFu));
        LuaPushInteger(luaState, static_cast<int>((packed >> 8) & 0xFFu));
        LuaPushInteger(luaState, static_cast<int>(packed & 0xFFu));
        return 4;
    }

    int __cdecl Lua_GetUau335xVersionString(int luaState)
    {
        LuaPushString(luaState, Uau335x_GetVersionString());
        return 1;
    }

    int __cdecl Lua_GetUau335xFeatureMask(int luaState)
    {
        LuaPushInteger(luaState, static_cast<int>(Uau335x_GetFeatureMask()));
        return 1;
    }

    int __cdecl Lua_GetUau335xFeatureMaskString(int luaState)
    {
        LuaPushString(luaState, Uau335x_GetFeatureMaskString());
        return 1;
    }

    int __cdecl Lua_GetUau335xFeatures(int luaState)
    {
        LuaPushString(luaState, Uau335x_GetFeatureMaskString());
        return 1;
    }

    int __cdecl Lua_HasUau335xFeature(int luaState)
    {
        const uint32_t mask = FeatureMaskFromLuaArg(luaState);
        return PushTruthy(luaState, mask != 0 && Uau335x_HasFeature(mask) != 0);
    }

    int __cdecl Lua_Uau335x_CGGameUI__GetCurrentTargetGuid(int luaState)
    {
        Uau335x_Guid guid = {};
        if (!Uau335x_CGGameUI__GetCurrentTargetGuid(&guid))
        {
            LuaPushNil(luaState);
            LuaPushNil(luaState);
            return 2;
        }

        PushUInt32(luaState, guid.low);
        PushUInt32(luaState, guid.high);
        return 2;
    }

    int __cdecl Lua_Uau335x_ObjectClient__GetActivePlayerGuid(int luaState)
    {
        Uau335x_Guid guid = {};
        if (!Uau335x_ObjectClient__GetActivePlayerGuid(&guid))
        {
            LuaPushNil(luaState);
            LuaPushNil(luaState);
            return 2;
        }

        PushUInt32(luaState, guid.low);
        PushUInt32(luaState, guid.high);
        return 2;
    }

    int __cdecl Lua_Uau335x_ObjectClient__RefreshCGObjectSnapshot(int luaState)
    {
        g_cgObjectSnapshot.clear();
        g_cgObjectSnapshot.reserve(kCgObjectSnapshotMax);

        CgObjectSnapshotBuildContext context = {};
        context.hasCurrentTarget = Uau335x_CGGameUI__GetCurrentTargetGuid(&context.currentTarget) != 0;

        Uau335x_ObjectClient__EnumObjects(BuildCgObjectSnapshotCallback, &context);
        g_cgObjectSnapshotTruncated = context.truncated;

        LuaPushInteger(luaState, static_cast<int>(g_cgObjectSnapshot.size()));
        return 1;
    }

    int __cdecl Lua_Uau335x_ObjectClient__GetCGObjectSnapshotCount(int luaState)
    {
        LuaPushInteger(luaState, static_cast<int>(g_cgObjectSnapshot.size()));
        return 1;
    }

    int __cdecl Lua_Uau335x_ObjectClient__WasCGObjectSnapshotTruncated(int luaState)
    {
        return PushTruthy(luaState, g_cgObjectSnapshotTruncated);
    }

    int __cdecl Lua_Uau335x_ObjectClient__GetCGObjectSnapshotEntry(int luaState)
    {
        const int index = static_cast<int>(LuaGetNumberArg(luaState, 1));
        if (index <= 0 || static_cast<size_t>(index) > g_cgObjectSnapshot.size())
        {
            LuaPushNil(luaState);
            return 1;
        }

        const CgObjectSnapshotRow& row = g_cgObjectSnapshot[static_cast<size_t>(index - 1)];
        LuaPushString(luaState, row.name[0] != '\0' ? row.name : "");
        PushUInt32(luaState, row.guid.low);
        PushUInt32(luaState, row.guid.high);
        PushUInt32(luaState, row.typeFlags);
        PushPointer32(luaState, row.vtable);
        PushTruthy(luaState, row.isCurrentTarget);
        PushTruthy(luaState, row.canTarget);
        PushTruthy(luaState, row.hasReactionToPlayer);
        if (row.hasReactionToPlayer)
            LuaPushInteger(luaState, row.reactionToPlayer);
        else
            LuaPushNil(luaState);
        PushTruthy(luaState, row.isEnemyToPlayer);
        PushTruthy(luaState, row.isFriendToPlayer);
        PushTruthy(luaState, row.playerCanAttack);
        PushTruthy(luaState, row.playerCanAssist);
        PushTruthy(luaState, row.hasCreatureTypeId);
        if (row.hasCreatureTypeId)
            LuaPushInteger(luaState, row.creatureTypeId);
        else
            LuaPushNil(luaState);
        PushTruthy(luaState, row.hasPosition);
        if (row.hasPosition)
        {
            LuaPushNumber(luaState, static_cast<double>(row.position.x));
            LuaPushNumber(luaState, static_cast<double>(row.position.y));
            LuaPushNumber(luaState, static_cast<double>(row.position.z));
        }
        else
        {
            LuaPushNil(luaState);
            LuaPushNil(luaState);
            LuaPushNil(luaState);
        }
        PushTruthy(luaState, row.hasDistanceToPlayer);
        if (row.hasDistanceToPlayer)
        {
            LuaPushNumber(luaState, static_cast<double>(row.distanceSquaredToPlayer));
            LuaPushNumber(luaState, static_cast<double>(row.distanceToPlayer));
        }
        else
        {
            LuaPushNil(luaState);
            LuaPushNil(luaState);
        }
        return 22;
    }

    void RegisterUau335xLuaFunctions() noexcept
    {
        const int luaState = GetLuaState();
        if (luaState != 0)
            LuaSetGlobalBoolean(luaState, "isUau335x", true);

        FrameScriptRegisterFunction("IsUau335x", reinterpret_cast<void*>(&Lua_IsUau335x));
        FrameScriptRegisterFunction("GetUau335xClientType", reinterpret_cast<void*>(&Lua_GetUau335xClientType));
        FrameScriptRegisterFunction("GetUau335xClientTypeString", reinterpret_cast<void*>(&Lua_GetUau335xClientTypeString));
        FrameScriptRegisterFunction("GetUau335xVersion", reinterpret_cast<void*>(&Lua_GetUau335xVersion));
        FrameScriptRegisterFunction("GetUau335xVersionString", reinterpret_cast<void*>(&Lua_GetUau335xVersionString));
        FrameScriptRegisterFunction("GetUau335xFeatureMask", reinterpret_cast<void*>(&Lua_GetUau335xFeatureMask));
        FrameScriptRegisterFunction("GetUau335xFeatureMaskString", reinterpret_cast<void*>(&Lua_GetUau335xFeatureMaskString));
        FrameScriptRegisterFunction("GetUau335xFeatures", reinterpret_cast<void*>(&Lua_GetUau335xFeatures));
        FrameScriptRegisterFunction("HasUau335xFeature", reinterpret_cast<void*>(&Lua_HasUau335xFeature));
        FrameScriptRegisterFunction("Uau335x_CGGameUI__GetCurrentTargetGuid", reinterpret_cast<void*>(&Lua_Uau335x_CGGameUI__GetCurrentTargetGuid));
        FrameScriptRegisterFunction("Uau335x_ObjectClient__GetActivePlayerGuid", reinterpret_cast<void*>(&Lua_Uau335x_ObjectClient__GetActivePlayerGuid));
        FrameScriptRegisterFunction("Uau335x_ObjectClient__RefreshCGObjectSnapshot", reinterpret_cast<void*>(&Lua_Uau335x_ObjectClient__RefreshCGObjectSnapshot));
        FrameScriptRegisterFunction("Uau335x_ObjectClient__GetCGObjectSnapshotCount", reinterpret_cast<void*>(&Lua_Uau335x_ObjectClient__GetCGObjectSnapshotCount));
        FrameScriptRegisterFunction("Uau335x_ObjectClient__WasCGObjectSnapshotTruncated", reinterpret_cast<void*>(&Lua_Uau335x_ObjectClient__WasCGObjectSnapshotTruncated));
        FrameScriptRegisterFunction("Uau335x_ObjectClient__GetCGObjectSnapshotEntry", reinterpret_cast<void*>(&Lua_Uau335x_ObjectClient__GetCGObjectSnapshotEntry));
    }

    void __cdecl Uau335x_LoadScriptFunctionsHook()
    {
        RegisterUau335xLuaFunctions();
        FrameScriptLoadFunctions();
    }

    bool InstallFrameScriptLoadHook() noexcept
    {
        const auto* callBytes = reinterpret_cast<const uint8_t*>(kFrameScriptLoadFunctionsCallAddress);
        if (std::memcmp(callBytes, kOriginalLoadFunctionsCall, sizeof(kOriginalLoadFunctionsCall)) != 0)
            return false;

        const auto hookAddress = reinterpret_cast<uintptr_t>(&Uau335x_LoadScriptFunctionsHook);
        const int64_t rel64 = static_cast<int64_t>(hookAddress) - static_cast<int64_t>(kFrameScriptLoadFunctionsCallNextAddress);
        if (rel64 < INT32_MIN || rel64 > INT32_MAX)
            return false;

        const int32_t rel32 = static_cast<int32_t>(rel64);
        return WriteMemory(reinterpret_cast<void*>(kFrameScriptLoadFunctionsCallOperandAddress), &rel32, sizeof(rel32));
    }

    bool InstallLuaCallbackBounds(HMODULE selfModule) noexcept
    {
        TextSectionRange dllText = {};
        if (!ReadTextSectionRange(selfModule, &dllText))
            return false;

        const uintptr_t lower = std::min(kWowTextLowerBound, dllText.begin);
        const uintptr_t upper = std::max(kWowPatchedTextUpperBound, dllText.end);

        const uint32_t lower32 = static_cast<uint32_t>(lower);
        const uint32_t upper32 = static_cast<uint32_t>(upper);

        return WriteMemory(reinterpret_cast<void*>(kLuaCallbackLowerBoundAddress), &lower32, sizeof(lower32)) &&
               WriteMemory(reinterpret_cast<void*>(kLuaCallbackUpperBoundAddress), &upper32, sizeof(upper32));
    }
}

namespace Uau335x
{
    void InstallLuaBridge(HMODULE selfModule) noexcept
    {
        if (selfModule == nullptr)
            return;
        if (!IsExpectedClientImage())
            return;
        if (InterlockedCompareExchange(&g_luaBridgeInstalled, 1, 0) != 0)
            return;

        if (!InstallLuaCallbackBounds(selfModule))
            return;

        InstallFrameScriptLoadHook();
    }
}
