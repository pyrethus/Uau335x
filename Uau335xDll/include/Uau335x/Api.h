#pragma once

#include <stdint.h>

#ifdef _WIN32
    #ifdef UAU335X_DLL_BUILD
        #define UAU335X_API __declspec(dllexport)
    #else
        #define UAU335X_API __declspec(dllimport)
    #endif
#else
    #define UAU335X_API
#endif

#ifdef __cplusplus
extern "C" {
#endif

typedef enum Uau335xClientType
{
    UAU335X_CLIENT_UNKNOWN = 0,
    UAU335X_CLIENT_WOW_335A_12340 = 1
} Uau335xClientType;

typedef enum Uau335xFeatureMask
{
    UAU335X_FEATURE_NONE      = 0,
    UAU335X_FEATURE_LOADER    = 1u << 0,
    UAU335X_FEATURE_UI_STATE  = 1u << 1,
    UAU335X_FEATURE_DEAD_CHAT = 1u << 2,
    UAU335X_FEATURE_CGOBJECT  = 1u << 3
} Uau335xFeatureMask;

typedef enum Uau335x_CreatureTypeId
{
    UAU335X_CREATURE_TYPE_NONE           = 0,
    UAU335X_CREATURE_TYPE_BEAST          = 1,
    UAU335X_CREATURE_TYPE_DRAGONKIN      = 2,
    UAU335X_CREATURE_TYPE_DEMON          = 3,
    UAU335X_CREATURE_TYPE_ELEMENTAL      = 4,
    UAU335X_CREATURE_TYPE_GIANT          = 5,
    UAU335X_CREATURE_TYPE_UNDEAD         = 6,
    UAU335X_CREATURE_TYPE_HUMANOID       = 7,
    UAU335X_CREATURE_TYPE_CRITTER        = 8,
    UAU335X_CREATURE_TYPE_MECHANICAL     = 9,
    UAU335X_CREATURE_TYPE_NOT_SPECIFIED  = 10,
    UAU335X_CREATURE_TYPE_TOTEM          = 11,
    UAU335X_CREATURE_TYPE_NON_COMBAT_PET = 12,
    UAU335X_CREATURE_TYPE_GAS_CLOUD      = 13
} Uau335x_CreatureTypeId;

typedef struct Uau335x_Guid
{
    uint32_t low;
    uint32_t high;
} Uau335x_Guid;

typedef struct Uau335x_C3Vector
{
    float x;
    float y;
    float z;
} Uau335x_C3Vector;

typedef struct Uau335x_CGObject Uau335x_CGObject;
typedef struct Uau335x_CGObjectData Uau335x_CGObjectData;

typedef int (__cdecl *Uau335x_ObjectClient__EnumObjectsCallback)(
    Uau335x_Guid guid,
    void* userData
);

UAU335X_API int __cdecl Uau335x_IsLoaded(void);
UAU335X_API uint32_t __cdecl Uau335x_GetVersionPacked(void);
UAU335X_API const char* __cdecl Uau335x_GetVersionString(void);
UAU335X_API Uau335xClientType __cdecl Uau335x_GetClientType(void);
UAU335X_API const char* __cdecl Uau335x_GetClientTypeString(void);
UAU335X_API uint32_t __cdecl Uau335x_GetFeatureMask(void);
UAU335X_API int __cdecl Uau335x_HasFeature(uint32_t featureMask);
UAU335X_API const char* __cdecl Uau335x_GetFeatureMaskString(void);
UAU335X_API const char* __cdecl Uau335x_GetHostExecutablePath(void);

UAU335X_API int __cdecl Uau335x_ObjectClient__EnumObjects(
    Uau335x_ObjectClient__EnumObjectsCallback callback,
    void* userData
);
UAU335X_API Uau335x_CGObject* __cdecl Uau335x_ObjectClient__FindObjectByGuidAndTypeMask(
    Uau335x_Guid guid,
    uint32_t requiredTypeMask
);
UAU335X_API int __cdecl Uau335x_CGObject__GetGuid(
    const Uau335x_CGObject* object,
    Uau335x_Guid* outGuid
);
UAU335X_API uint32_t __cdecl Uau335x_CGObject__GetTypeFlags(
    const Uau335x_CGObject* object
);
UAU335X_API int __cdecl Uau335x_CGObject__CopyName(
    const Uau335x_CGObject* object,
    char* outName,
    uint32_t outNameSize
);
UAU335X_API uintptr_t __cdecl Uau335x_CGObject__GetVTable(
    const Uau335x_CGObject* object
);
UAU335X_API int __cdecl Uau335x_CGObject__CanTarget(
    const Uau335x_CGObject* object
);
UAU335X_API int __cdecl Uau335x_CGObject__GetWorldPosition(
    const Uau335x_CGObject* object,
    Uau335x_C3Vector* outPosition
);
UAU335X_API int __cdecl Uau335x_CGObject__GetDistanceSquaredTo(
    const Uau335x_CGObject* self,
    const Uau335x_CGObject* other,
    float* outDistanceSquared
);
UAU335X_API int __cdecl Uau335x_CGObject__GetDistanceTo(
    const Uau335x_CGObject* self,
    const Uau335x_CGObject* other,
    float* outDistance
);
UAU335X_API int __cdecl Uau335x_CGObject__GetDistanceSquaredToPlayer(
    const Uau335x_CGObject* object,
    float* outDistanceSquared
);
UAU335X_API int __cdecl Uau335x_CGObject__GetDistanceToPlayer(
    const Uau335x_CGObject* object,
    float* outDistance
);
UAU335X_API int __cdecl Uau335x_ObjectClient__GetActivePlayerGuid(
    Uau335x_Guid* outGuid
);
UAU335X_API Uau335x_CGObject* __cdecl Uau335x_ObjectClient__FindActivePlayerObject(void);
UAU335X_API int __cdecl Uau335x_CGUnit__GetReactionTo(
    const Uau335x_CGObject* self,
    const Uau335x_CGObject* other,
    int32_t* outReaction
);
UAU335X_API int __cdecl Uau335x_CGUnit__CanAttack(
    const Uau335x_CGObject* self,
    const Uau335x_CGObject* other
);
UAU335X_API int __cdecl Uau335x_CGUnit__CanAssist(
    const Uau335x_CGObject* self,
    const Uau335x_CGObject* other
);
UAU335X_API int __cdecl Uau335x_CGUnit__GetCreatureTypeId(
    const Uau335x_CGObject* object,
    int32_t* outCreatureTypeId
);
UAU335X_API int __cdecl Uau335x_CGUnit__GetReactionToPlayer(
    const Uau335x_CGObject* object,
    int32_t* outReaction
);
UAU335X_API int __cdecl Uau335x_CGUnit__IsEnemyToPlayer(
    const Uau335x_CGObject* object
);
UAU335X_API int __cdecl Uau335x_CGUnit__IsFriendToPlayer(
    const Uau335x_CGObject* object
);
UAU335X_API int __cdecl Uau335x_CGUnit__PlayerCanAttack(
    const Uau335x_CGObject* object
);
UAU335X_API int __cdecl Uau335x_CGUnit__PlayerCanAssist(
    const Uau335x_CGObject* object
);
UAU335X_API int __cdecl Uau335x_CGGameUI__GetCurrentTargetGuid(
    Uau335x_Guid* outGuid
);

#ifdef __cplusplus
}
#endif
