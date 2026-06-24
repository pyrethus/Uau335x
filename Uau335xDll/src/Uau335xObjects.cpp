#include <Uau335x/Api.h>

#include "re_prototypes.h"

#include <windows.h>

namespace
{
    struct EnumAdapter
    {
        Uau335x_ObjectClient__EnumObjectsCallback callback;
        void* userData;
    };

    bool IsSupportedClient() noexcept
    {
        return Uau335x_GetClientType() == UAU335X_CLIENT_WOW_335A_12340;
    }

    CGObject_C_candidate* AsNativeObject(Uau335x_CGObject* object) noexcept
    {
        return reinterpret_cast<CGObject_C_candidate*>(object);
    }

    const CGObject_C_candidate* AsNativeObject(const Uau335x_CGObject* object) noexcept
    {
        return reinterpret_cast<const CGObject_C_candidate*>(object);
    }

    Uau335x_CGObject* AsPublicObject(CGObject_C_candidate* object) noexcept
    {
        return reinterpret_cast<Uau335x_CGObject*>(object);
    }

    auto ObjectClient__EnumObjects_native =
        reinterpret_cast<ObjectClient__EnumObjects_candidate_fn>(
            ObjectClient__EnumObjects_candidate_ADDR
        );

    auto ObjectClient__FindObjectByGuidAndTypeMask_native =
        reinterpret_cast<ObjectClient__FindObjectByGuidAndTypeMask_candidate_fn>(
            ObjectClient__FindObjectByGuidAndTypeMask_candidate_ADDR
        );

    template <typename Fn>
    Fn CGObject__VTableFn(const CGObject_C_candidate* object, uint32 offset) noexcept
    {
        if (object == nullptr || object->vtable == nullptr)
            return nullptr;

        const auto vtable = reinterpret_cast<uintptr32>(object->vtable);
        const auto slot = reinterpret_cast<Fn*>(vtable + offset);
        return *slot;
    }

    int __cdecl EnumObjectsThunk(uint32 guidLow, uint32 guidHigh, void* userData)
    {
        auto* adapter = static_cast<EnumAdapter*>(userData);
        if (adapter == nullptr || adapter->callback == nullptr)
            return 0;

        Uau335x_Guid guid = {};
        guid.low = guidLow;
        guid.high = guidHigh;
        return adapter->callback(guid, adapter->userData);
    }
}

extern "C" UAU335X_API int __cdecl Uau335x_ObjectClient__EnumObjects(
    Uau335x_ObjectClient__EnumObjectsCallback callback,
    void* userData
)
{
    if (callback == nullptr || !IsSupportedClient())
        return 0;

    EnumAdapter adapter = {};
    adapter.callback = callback;
    adapter.userData = userData;

    __try
    {
        return ObjectClient__EnumObjects_native(EnumObjectsThunk, &adapter);
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        return 0;
    }
}

extern "C" UAU335X_API Uau335x_CGObject* __cdecl Uau335x_ObjectClient__FindObjectByGuidAndTypeMask(
    Uau335x_Guid guid,
    uint32_t requiredTypeMask
)
{
    if (!IsSupportedClient())
        return nullptr;

    __try
    {
        return AsPublicObject(ObjectClient__FindObjectByGuidAndTypeMask_native(
            guid.low,
            guid.high,
            requiredTypeMask
        ));
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        return nullptr;
    }
}

extern "C" UAU335X_API int __cdecl Uau335x_CGObject__GetGuid(
    const Uau335x_CGObject* object,
    Uau335x_Guid* outGuid
)
{
    if (outGuid == nullptr)
        return 0;

    outGuid->low = 0;
    outGuid->high = 0;

    const auto* native = AsNativeObject(object);
    if (native == nullptr)
        return 0;

    __try
    {
        if (native->data != nullptr)
        {
            outGuid->low = native->data->guidLow;
            outGuid->high = native->data->guidHigh;
        }
        else
        {
            outGuid->low = native->cachedGuidLow;
            outGuid->high = native->cachedGuidHigh;
        }

        return outGuid->low != 0 || outGuid->high != 0;
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        outGuid->low = 0;
        outGuid->high = 0;
        return 0;
    }
}

extern "C" UAU335X_API uint32_t __cdecl Uau335x_CGObject__GetTypeFlags(
    const Uau335x_CGObject* object
)
{
    const auto* native = AsNativeObject(object);
    if (native == nullptr)
        return 0;

    __try
    {
        if (native->data == nullptr)
            return 0;
        return native->data->objectTypeFlags;
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        return 0;
    }
}

extern "C" UAU335X_API int __cdecl Uau335x_CGObject__CopyName(
    const Uau335x_CGObject* object,
    char* outName,
    uint32_t outNameSize
)
{
    if (outName == nullptr || outNameSize == 0)
        return 0;

    outName[0] = '\0';

    auto* native = const_cast<CGObject_C_candidate*>(AsNativeObject(object));
    if (native == nullptr)
        return 0;

    __try
    {
        const auto getName = CGObject__VTableFn<CGObject__GetName_candidate_fn>(
            native,
            CGObject__VTable_GetName_candidate_OFFSET
        );
        if (getName == nullptr)
            return 0;

        const char* name = getName(native);
        if (name == nullptr)
            return 0;

        lstrcpynA(outName, name, static_cast<int>(outNameSize));
        return outName[0] != '\0';
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        outName[0] = '\0';
        return 0;
    }
}

extern "C" UAU335X_API uintptr_t __cdecl Uau335x_CGObject__GetVTable(
    const Uau335x_CGObject* object
)
{
    const auto* native = AsNativeObject(object);
    if (native == nullptr)
        return 0;

    __try
    {
        return reinterpret_cast<uintptr_t>(native->vtable);
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        return 0;
    }
}

extern "C" UAU335X_API int __cdecl Uau335x_CGGameUI__GetCurrentTargetGuid(
    Uau335x_Guid* outGuid
)
{
    if (outGuid == nullptr || !IsSupportedClient())
        return 0;

    outGuid->low = 0;
    outGuid->high = 0;

    __try
    {
        outGuid->low = *reinterpret_cast<uint32_t*>(CGGameUI__CurrentTargetGuidLow_candidate_ADDR);
        outGuid->high = *reinterpret_cast<uint32_t*>(CGGameUI__CurrentTargetGuidHigh_candidate_ADDR);
        return outGuid->low != 0 || outGuid->high != 0;
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        outGuid->low = 0;
        outGuid->high = 0;
        return 0;
    }
}
