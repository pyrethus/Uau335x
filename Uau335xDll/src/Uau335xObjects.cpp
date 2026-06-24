#include <Uau335x/Api.h>

#include "re_prototypes.h"

#include <windows.h>

#include <cmath>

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

    auto ObjectClient__GetActivePlayerGuid_native =
        reinterpret_cast<ObjectClient__GetActivePlayerGuid_candidate_fn>(
            ObjectClient__GetActivePlayerGuid_candidate_ADDR
        );

    auto CGUnit__GetReactionTo_native =
        reinterpret_cast<CGUnit__GetReactionTo_candidate_fn>(
            CGUnit__GetReactionTo_candidate_ADDR
        );

    auto CGUnit__CanAttack_native =
        reinterpret_cast<CGUnit__CanAttack_candidate_fn>(
            CGUnit__CanAttack_candidate_ADDR
        );

    auto CGUnit__CanAssist_native =
        reinterpret_cast<CGUnit__CanAssist_candidate_fn>(
            CGUnit__CanAssist_candidate_ADDR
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

    bool NativeObjectHasType(const CGObject_C_candidate* object, uint32_t requiredTypeMask) noexcept
    {
        if (object == nullptr || object->data == nullptr)
            return false;
        return (object->data->objectTypeFlags & requiredTypeMask) != 0;
    }

    bool NativeObjectIsUnit(const CGObject_C_candidate* object) noexcept
    {
        return NativeObjectHasType(object, 0x00000008u) && object->unitFields != nullptr;
    }

    bool ReadActivePlayerGuid(Uau335x_Guid* outGuid) noexcept
    {
        if (outGuid == nullptr)
            return false;

        outGuid->low = 0;
        outGuid->high = 0;

        const uint64 guid64 = ObjectClient__GetActivePlayerGuid_native();
        outGuid->low = static_cast<uint32_t>(guid64 & 0xFFFFFFFFull);
        outGuid->high = static_cast<uint32_t>((guid64 >> 32) & 0xFFFFFFFFull);
        return outGuid->low != 0 || outGuid->high != 0;
    }

    CGObject_C_candidate* FindActivePlayerObjectNative() noexcept
    {
        Uau335x_Guid playerGuid = {};
        if (!ReadActivePlayerGuid(&playerGuid))
            return nullptr;

        return ObjectClient__FindObjectByGuidAndTypeMask_native(
            playerGuid.low,
            playerGuid.high,
            0x00000008u
        );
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


extern "C" UAU335X_API int __cdecl Uau335x_CGObject__CanTarget(
    const Uau335x_CGObject* object
)
{
    auto* native = const_cast<CGObject_C_candidate*>(AsNativeObject(object));
    if (native == nullptr || !IsSupportedClient())
        return 0;

    __try
    {
        const auto canTarget = CGObject__VTableFn<CGObject__CanTarget_candidate_fn>(
            native,
            CGObject__VTable_CanTarget_candidate_OFFSET
        );
        if (canTarget == nullptr)
            return 0;
        return canTarget(native) != 0;
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        return 0;
    }
}

extern "C" UAU335X_API int __cdecl Uau335x_CGObject__GetWorldPosition(
    const Uau335x_CGObject* object,
    Uau335x_C3Vector* outPosition
)
{
    if (outPosition == nullptr || !IsSupportedClient())
        return 0;

    outPosition->x = 0.0f;
    outPosition->y = 0.0f;
    outPosition->z = 0.0f;

    auto* native = const_cast<CGObject_C_candidate*>(AsNativeObject(object));
    if (native == nullptr)
        return 0;

    __try
    {
        const auto getWorldPosition = CGObject__VTableFn<CGObject__GetWorldPosition_candidate_fn>(
            native,
            CGObject__VTable_GetWorldPosition_candidate_OFFSET
        );
        if (getWorldPosition == nullptr)
            return 0;

        C3Vector_candidate nativePosition = {};
        if (getWorldPosition(native, &nativePosition) == nullptr)
            return 0;

        outPosition->x = nativePosition.x;
        outPosition->y = nativePosition.y;
        outPosition->z = nativePosition.z;
        return 1;
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        outPosition->x = 0.0f;
        outPosition->y = 0.0f;
        outPosition->z = 0.0f;
        return 0;
    }
}

extern "C" UAU335X_API int __cdecl Uau335x_CGObject__GetDistanceSquaredTo(
    const Uau335x_CGObject* self,
    const Uau335x_CGObject* other,
    float* outDistanceSquared
)
{
    if (outDistanceSquared == nullptr || !IsSupportedClient())
        return 0;

    *outDistanceSquared = -1.0f;

    Uau335x_C3Vector selfPosition = {};
    Uau335x_C3Vector otherPosition = {};
    if (!Uau335x_CGObject__GetWorldPosition(self, &selfPosition) ||
        !Uau335x_CGObject__GetWorldPosition(other, &otherPosition))
    {
        return 0;
    }

    const float dx = otherPosition.x - selfPosition.x;
    const float dy = otherPosition.y - selfPosition.y;
    const float dz = otherPosition.z - selfPosition.z;
    *outDistanceSquared = dx * dx + dy * dy + dz * dz;
    return 1;
}

extern "C" UAU335X_API int __cdecl Uau335x_CGObject__GetDistanceTo(
    const Uau335x_CGObject* self,
    const Uau335x_CGObject* other,
    float* outDistance
)
{
    if (outDistance == nullptr || !IsSupportedClient())
        return 0;

    *outDistance = -1.0f;

    float distanceSquared = -1.0f;
    if (!Uau335x_CGObject__GetDistanceSquaredTo(self, other, &distanceSquared))
        return 0;

    *outDistance = static_cast<float>(std::sqrt(static_cast<double>(distanceSquared)));
    return 1;
}

extern "C" UAU335X_API int __cdecl Uau335x_CGObject__GetDistanceSquaredToPlayer(
    const Uau335x_CGObject* object,
    float* outDistanceSquared
)
{
    if (outDistanceSquared == nullptr || !IsSupportedClient())
        return 0;

    *outDistanceSquared = -1.0f;

    Uau335x_CGObject* player = Uau335x_ObjectClient__FindActivePlayerObject();
    if (player == nullptr)
        return 0;

    return Uau335x_CGObject__GetDistanceSquaredTo(object, player, outDistanceSquared);
}

extern "C" UAU335X_API int __cdecl Uau335x_CGObject__GetDistanceToPlayer(
    const Uau335x_CGObject* object,
    float* outDistance
)
{
    if (outDistance == nullptr || !IsSupportedClient())
        return 0;

    *outDistance = -1.0f;

    Uau335x_CGObject* player = Uau335x_ObjectClient__FindActivePlayerObject();
    if (player == nullptr)
        return 0;

    return Uau335x_CGObject__GetDistanceTo(object, player, outDistance);
}

extern "C" UAU335X_API int __cdecl Uau335x_ObjectClient__GetActivePlayerGuid(
    Uau335x_Guid* outGuid
)
{
    if (outGuid == nullptr || !IsSupportedClient())
        return 0;

    __try
    {
        return ReadActivePlayerGuid(outGuid) ? 1 : 0;
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        outGuid->low = 0;
        outGuid->high = 0;
        return 0;
    }
}

extern "C" UAU335X_API Uau335x_CGObject* __cdecl Uau335x_ObjectClient__FindActivePlayerObject(void)
{
    if (!IsSupportedClient())
        return nullptr;

    __try
    {
        return AsPublicObject(FindActivePlayerObjectNative());
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        return nullptr;
    }
}

extern "C" UAU335X_API int __cdecl Uau335x_CGUnit__GetCreatureTypeId(
    const Uau335x_CGObject* object,
    int32_t* outCreatureTypeId
)
{
    if (outCreatureTypeId == nullptr || !IsSupportedClient())
        return 0;

    *outCreatureTypeId = 0;
    auto* native = const_cast<CGObject_C_candidate*>(AsNativeObject(object));
    if (!NativeObjectIsUnit(native))
        return 0;

    __try
    {
        if (native->creatureTypeRecord == nullptr)
            return 0;

        *outCreatureTypeId = static_cast<int32_t>(native->creatureTypeRecord->creatureTypeId);
        return 1;
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        *outCreatureTypeId = 0;
        return 0;
    }
}

extern "C" UAU335X_API int __cdecl Uau335x_CGUnit__GetReactionTo(
    const Uau335x_CGObject* self,
    const Uau335x_CGObject* other,
    int32_t* outReaction
)
{
    if (outReaction == nullptr || !IsSupportedClient())
        return 0;

    *outReaction = -1;
    auto* nativeSelf = const_cast<CGObject_C_candidate*>(AsNativeObject(self));
    auto* nativeOther = const_cast<CGObject_C_candidate*>(AsNativeObject(other));
    if (!NativeObjectIsUnit(nativeSelf) || !NativeObjectIsUnit(nativeOther))
        return 0;

    __try
    {
        *outReaction = CGUnit__GetReactionTo_native(nativeSelf, nativeOther);
        return 1;
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        *outReaction = -1;
        return 0;
    }
}

extern "C" UAU335X_API int __cdecl Uau335x_CGUnit__CanAttack(
    const Uau335x_CGObject* self,
    const Uau335x_CGObject* other
)
{
    if (!IsSupportedClient())
        return 0;

    auto* nativeSelf = const_cast<CGObject_C_candidate*>(AsNativeObject(self));
    auto* nativeOther = const_cast<CGObject_C_candidate*>(AsNativeObject(other));
    if (!NativeObjectIsUnit(nativeSelf) || !NativeObjectIsUnit(nativeOther))
        return 0;

    __try
    {
        return CGUnit__CanAttack_native(nativeSelf, nativeOther) != 0;
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        return 0;
    }
}

extern "C" UAU335X_API int __cdecl Uau335x_CGUnit__CanAssist(
    const Uau335x_CGObject* self,
    const Uau335x_CGObject* other
)
{
    if (!IsSupportedClient())
        return 0;

    auto* nativeSelf = const_cast<CGObject_C_candidate*>(AsNativeObject(self));
    auto* nativeOther = const_cast<CGObject_C_candidate*>(AsNativeObject(other));
    if (!NativeObjectIsUnit(nativeSelf) || !NativeObjectIsUnit(nativeOther))
        return 0;

    __try
    {
        return CGUnit__CanAssist_native(nativeSelf, nativeOther, 0) != 0;
    }
    __except (EXCEPTION_EXECUTE_HANDLER)
    {
        return 0;
    }
}

extern "C" UAU335X_API int __cdecl Uau335x_CGUnit__GetReactionToPlayer(
    const Uau335x_CGObject* object,
    int32_t* outReaction
)
{
    if (outReaction == nullptr || !IsSupportedClient())
        return 0;

    Uau335x_CGObject* player = Uau335x_ObjectClient__FindActivePlayerObject();
    if (player == nullptr)
        return 0;

    return Uau335x_CGUnit__GetReactionTo(object, player, outReaction);
}

extern "C" UAU335X_API int __cdecl Uau335x_CGUnit__IsEnemyToPlayer(
    const Uau335x_CGObject* object
)
{
    int32_t reaction = -1;
    if (!Uau335x_CGUnit__GetReactionToPlayer(object, &reaction))
        return 0;
    return reaction < 2;
}

extern "C" UAU335X_API int __cdecl Uau335x_CGUnit__IsFriendToPlayer(
    const Uau335x_CGObject* object
)
{
    int32_t reaction = -1;
    if (!Uau335x_CGUnit__GetReactionToPlayer(object, &reaction))
        return 0;
    return reaction >= 4;
}

extern "C" UAU335X_API int __cdecl Uau335x_CGUnit__PlayerCanAttack(
    const Uau335x_CGObject* object
)
{
    if (!IsSupportedClient())
        return 0;

    Uau335x_CGObject* player = Uau335x_ObjectClient__FindActivePlayerObject();
    if (player == nullptr)
        return 0;

    return Uau335x_CGUnit__CanAttack(player, object);
}

extern "C" UAU335X_API int __cdecl Uau335x_CGUnit__PlayerCanAssist(
    const Uau335x_CGObject* object
)
{
    if (!IsSupportedClient())
        return 0;

    Uau335x_CGObject* player = Uau335x_ObjectClient__FindActivePlayerObject();
    if (player == nullptr)
        return 0;

    return Uau335x_CGUnit__CanAssist(player, object);
}
