#ifndef WOW_RE_PROTOTYPES_H
#define WOW_RE_PROTOTYPES_H

#include "re_structs.h"

/*
 * Reverse-engineered callable prototypes and addresses for WoW 3.3.5a build 12340.
 *
 * This header is intentionally evidence-oriented. Names ending in _candidate
 * reflect current RE confidence and may be refined as Ghidra/Regate evidence
 * improves.
 */

#ifdef __cplusplus
extern "C" {
#endif

/*
 * Object manager enumeration.
 *
 * ObjectClient__EnumObjects_candidate invokes the callback with a GUID pair,
 * not a CGObject_C_candidate pointer. Resolve the GUID with
 * ObjectClient__FindObjectByGuidAndTypeMask_candidate when an object pointer is
 * needed.
 */
typedef int (__cdecl *ObjectEnumCallbackFn_candidate)(
    uint32 guidLow,
    uint32 guidHigh,
    void *userData
);

typedef int (__cdecl *ObjectClient__EnumObjects_candidate_fn)(
    ObjectEnumCallbackFn_candidate callback,
    void *userData
);

typedef CGObject_C_candidate *(__cdecl *ObjectClient__FindObjectByGuidAndTypeMask_candidate_fn)(
    uint32 guidLow,
    uint32 guidHigh,
    uint32 requiredTypeMask
);

typedef CGObject_C_candidate *(__thiscall *ObjectClientContext__LookupObjectByGuid_candidate_fn)(
    ObjectClientContext_candidate *self,
    uint32 guidLow,
    GuidPair_candidate *guidPair
);

typedef uint64 (__cdecl *ObjectClient__GetActivePlayerGuid_candidate_fn)(void);

/*
 * CGGameUI targeting/selection helpers.
 */
typedef void (__cdecl *CGGameUI__SetTargetGuid_candidate_fn)(
    uint32 guidLow,
    uint32 guidHigh
);

typedef void (__cdecl *CGGameUI__ClearTargetGuid_candidate_fn)(void);

typedef uint32 (__cdecl *CGGameUI__SelectGuidCoordinator_candidate_fn)(
    uint32 guidLow,
    uint32 guidHigh
);

typedef uint32 (__cdecl *GameUI_HandleGuidActionPayload_candidate_fn)(
    uint32 *payload
);

typedef void (__cdecl *NetClient__SendCMSG_SET_SELECTION_candidate_fn)(
    uint32 guidLow,
    uint32 guidHigh
);

/*
 * /target name-search helpers.
 */
typedef uint64 (__cdecl *CGGameUI__FindTargetGuidByNameOrToken_candidate_fn)(
    char *name,
    uint32 typeMask,
    uint32 searchMode,
    int useExactLimit,
    float bestScoreDistance,
    uint32 extraFilter
);

typedef int (__cdecl *CGGameUI__FindTargetByNameCallback_candidate_fn)(
    uint32 guidLow,
    uint32 guidHigh,
    TargetNameSearchContext_candidate *ctx
);

/*
 * CGObject_C virtual methods recovered from GameUI target/name paths.
 */
typedef C3Vector_candidate *(__thiscall *CGObject__GetWorldPosition_candidate_fn)(
    CGObject_C_candidate *self,
    C3Vector_candidate *outPosition
);

typedef CGObject__GetWorldPosition_candidate_fn CGObject__GetPositionish_candidate_fn;

typedef uint32 (__thiscall *CGObject__CanTarget_candidate_fn)(
    CGObject_C_candidate *self
);

typedef void (__thiscall *CGObject__PostTargetAction_candidate_fn)(
    CGObject_C_candidate *self
);

typedef const char *(__thiscall *CGObject__GetName_candidate_fn)(
    CGObject_C_candidate *self
);

typedef uint8 (__thiscall *CGObject__InteractionPredicate_candidate_fn)(
    CGObject_C_candidate *self
);

typedef uint32 (__thiscall *CGObject__StatePredicate_candidate_fn)(
    CGObject_C_candidate *self
);

/*
 * CGUnit relationship helpers recovered from FrameScript Unit* API paths.
 */
typedef int32 (__thiscall *CGUnit__GetReactionTo_candidate_fn)(
    CGObject_C_candidate *self,
    CGObject_C_candidate *other
);

typedef uint8 (__thiscall *CGUnit__CanAttack_candidate_fn)(
    CGObject_C_candidate *self,
    CGObject_C_candidate *other
);

typedef uint8 (__thiscall *CGUnit__CanAssist_candidate_fn)(
    CGObject_C_candidate *self,
    CGObject_C_candidate *other,
    uint8 relaxed
);

typedef uint8 (__thiscall *CGUnit__IsFriendLike_candidate_fn)(
    CGObject_C_candidate *self,
    CGObject_C_candidate *other
);

typedef uint8 (__thiscall *CGUnit__IsEnemyLike_candidate_fn)(
    CGObject_C_candidate *self,
    CGObject_C_candidate *other
);

#ifdef __cplusplus
}
#endif

/*
 * Native function addresses.
 */
#define ObjectClient__EnumObjects_candidate_ADDR                  0x004D4B30u
#define ObjectClient__FindObjectByGuidAndTypeMask_candidate_ADDR  0x004D4DB0u
#define ObjectClientContext__LookupObjectByGuid_candidate_ADDR    0x004D4BB0u
#define ObjectClient__GetActivePlayerGuid_candidate_ADDR          0x004D3790u

#define CGGameUI__FindTargetByNameCallback_candidate_ADDR         0x0051FFE0u
#define CGGameUI__FindTargetGuidByNameOrToken_candidate_ADDR      0x00520190u
#define CGGameUI__ClearTargetGuid_candidate_ADDR                  0x005241B0u
#define CGGameUI__SetTargetGuid_candidate_ADDR                    0x00524BF0u
#define CGGameUI__TrySetTargetFromGuidPair_ESI_candidate_ADDR     0x005259E0u
#define CGGameUI__TargetByNameCommand_candidate_ADDR              0x00525A30u
#define CGGameUI__SelectGuidCoordinator_candidate_ADDR            0x005274F0u
#define GameUI_HandleGuidActionPayload_candidate_ADDR             0x00527870u

#define NetClient__SendCMSG_SET_SELECTION_candidate_ADDR          0x00518DC0u

#define CGUnit__IsFriendLike_candidate_ADDR                       0x00514050u
#define CGUnit__IsEnemyLike_candidate_ADDR                        0x00514080u
#define CGUnit__GetReactionTo_candidate_ADDR                      0x007251C0u
#define CGUnit__CanAssist_candidate_ADDR                          0x007293D0u
#define CGUnit__CanAttack_candidate_ADDR                          0x00729740u

/*
 * Native globals.
 */
#define CGGameUI__CurrentTargetGuidLow_candidate_ADDR             0x00BD07B0u
#define CGGameUI__CurrentTargetGuidHigh_candidate_ADDR            0x00BD07B4u

/*
 * CGObject_C vtable offsets.
 */
#define CGObject__VTable_GetWorldPosition_candidate_OFFSET        0x002Cu
#define CGObject__VTable_GetPositionish_candidate_OFFSET          CGObject__VTable_GetWorldPosition_candidate_OFFSET
#define CGObject__VTable_CanTarget_candidate_OFFSET               0x00A8u
#define CGObject__VTable_PostTargetAction_candidate_OFFSET        0x00B0u
#define CGObject__VTable_GetName_candidate_OFFSET                 0x00D8u
#define CGObject__VTable_InteractionPredicate_candidate_OFFSET    0x0128u
#define CGObject__VTable_StatePredicate_candidate_OFFSET          0x0138u

#endif /* WOW_RE_PROTOTYPES_H */
