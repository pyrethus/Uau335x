# Uau335x RE Notes

Development notes for reverse-engineering WoW 3.3.5a build 12340 client-side UI, object, Lua, FrameXML, and selection plumbing.

These notes are for understanding game structures and mechanics used by Uau335x. The working style is conservative: confirm with disassembly, keep `_candidate` suffixes until verified, and prefer exact offsets/signatures over broad guesses.

## Current project direction

Uau335x is planned as an auditable client-extension project for 3.3.5a. The first development path is a physical executable patcher that writes a separate output executable. Later code should move toward an explicit runtime DLL loaded by the patched client, with source shipped alongside the patcher and native code.

Initial patcher feature groups:

```text
ui-state
loader
dead-chat
```

The default patcher behavior should describe and enforce the expected state of:

```text
Wow.uau335x.exe
```

The patcher should support feature enable/disable switches, but the default mode should produce the normal Uau335x expected build. It should also be able to validate an already-patched executable as matching expected bytes for the enabled feature set.

## Naming rules

Use the following style until names are fully confirmed:

```c
CGObject_C_candidate
CGObjectData_candidate
ObjectClientContext_candidate
TargetNameSearchContext_candidate
CGGameUI__FindTargetByNameCallback_candidate
```

Rules:

- Keep `_candidate` suffix for inferred names.
- Prefer `CGObject_C__...` for methods unless a derived type is proven and intentionally introduced.
- Model the object as a single flat `CGObject_C_candidate` for now.
- Avoid creating separate `CGUnit_C_candidate` in current notes.
- Use exact offsets in comments.
- Use `uint32`, `int32`, `uint8`, and `bool` consistently.

## Core object identity model

Mouse-pick and `/tar` selection converge on the same object identity model:

```c
CGObject_C_candidate *object;
object->data->guidLow;
object->data->guidHigh;
object->data->objectTypeFlags;
```

Object name is not stored in `object->data`. Name comes from virtual calls/helper functions.

Object identity fields exist in two places:

```c
object->data->guidLow;       /* authoritative object data */
object->data->guidHigh;

object->cachedGuidLow;       /* object-local cached GUID copy */
object->cachedGuidHigh;
```

The object-client lookup uses the object-local cached GUID fields at `+0x30/+0x34` while most UI code reads the GUID from `object->data`.

## Known live GUID example

Spirit Healer observed during current investigation:

```text
guidLow  = 0x5B01B722
guidHigh = 0xF1300019
full     = 0xF13000195B01B722
entry    = 0x00195B = 6491
```

## Common object type flag tests

Observed checks:

```c
object->data->objectTypeFlags & 0x08   /* unit-ish path */
object->data->objectTypeFlags & 0x10   /* target-mode checks */
```

Use named constants later, but keep the raw bits visible until enough callsites are mapped.

## Base typedefs

```c
typedef unsigned char uint8;
typedef unsigned int uint32;
typedef signed int int32;

typedef struct GuidPair_candidate GuidPair_candidate;
typedef struct CGObject_C_candidate CGObject_C_candidate;
typedef struct CGObjectData_candidate CGObjectData_candidate;
typedef struct CGObjectVTable_candidate CGObjectVTable_candidate;
typedef struct CGObjectFieldsD0_candidate CGObjectFieldsD0_candidate;
typedef struct CreatureTypeRecord_candidate CreatureTypeRecord_candidate;
typedef struct DBC_SpellShapeshiftRec_candidate DBC_SpellShapeshiftRec_candidate;
typedef struct DBC_RacesRec_candidate DBC_RacesRec_candidate;
```

## GUID pair

```c
struct GuidPair_candidate {
    uint32 low;    /* +0x00 */
    uint32 high;   /* +0x04 */
};
```

## Creature type enum

The numeric values are known DBC-style creature type IDs. Keep `_candidate` until fully integrated with DBC names.

```c
typedef enum ECreatureTypeId_candidate ECreatureTypeId_candidate;

enum ECreatureTypeId_candidate {
    CREATURE_TYPE_ID_NONE_candidate            = 0,
    CREATURE_TYPE_ID_BEAST_candidate           = 1,
    CREATURE_TYPE_ID_DRAGONKIN_candidate       = 2,
    CREATURE_TYPE_ID_DEMON_candidate           = 3,
    CREATURE_TYPE_ID_ELEMENTAL_candidate       = 4,
    CREATURE_TYPE_ID_GIANT_candidate           = 5,
    CREATURE_TYPE_ID_UNDEAD_candidate          = 6,
    CREATURE_TYPE_ID_HUMANOID_candidate        = 7,
    CREATURE_TYPE_ID_CRITTER_candidate         = 8,
    CREATURE_TYPE_ID_MECHANICAL_candidate      = 9,
    CREATURE_TYPE_ID_NOT_SPECIFIED_candidate   = 10,
    CREATURE_TYPE_ID_TOTEM_candidate           = 11,
    CREATURE_TYPE_ID_NON_COMBAT_PET_candidate  = 12,
    CREATURE_TYPE_ID_GAS_CLOUD_candidate       = 13
};
```

## DBC record shapes used so far

```c
struct DBC_SpellShapeshiftRec_candidate {
    uint8 _pad000[0x10];

    ECreatureTypeId_candidate creatureTypeId; /* +0x10 */
};

struct DBC_RacesRec_candidate {
    uint8 _pad000[0x20];

    ECreatureTypeId_candidate creatureTypeId; /* +0x20 */
};

struct CreatureTypeRecord_candidate {
    uint8 _pad000[0x10];

    ECreatureTypeId_candidate creatureTypeId; /* +0x10 */
};
```

DBC globals currently named:

```c
int32 DBC_SpellShapeshift_minId;
int32 DBC_SpellShapeshift_maxId;
DBC_SpellShapeshiftRec_candidate **DBC_SpellShapeshift_byId;

int32 DBC_Races_minId;
int32 DBC_Races_maxId;
DBC_RacesRec_candidate **DBC_Races_byId;
```

The `*_byId` tables are pointer arrays indexed as:

```c
record = byId[id - minId];
```

The globals are loaded from static memory using absolute-memory loads, not used as immediate constants.

## CGObjectFieldsD0_candidate

This is the block pointed to by `CGObject_C_candidate::unitFields` at object offset `+0xD0`.

```c
struct CGObjectFieldsD0_candidate {
    uint8 _pad000[0x28];

    uint32 ownerGuidLow;            /* +0x28, provisional */
    uint32 ownerGuidHigh;           /* +0x2C, provisional */

    uint8 _pad030[0x14];

    uint8 raceId;                   /* +0x44 */
    uint8 classId;                  /* +0x45 */

    uint8 _pad046[0x02];

    int32 healthOrPower48;          /* +0x48, tested > 0 in target-mode filter, provisional */

    uint8 _pad04C[0xC8];

    uint32 ownerGuidPresent114;     /* +0x114, provisional */

    uint8 _pad118[0x0C];

    uint32 unitFlags124;            /* +0x124, bit 5 tested */

    uint8 _pad128[0xAB];

    uint8 shapeshiftId;             /* +0x1D3 */
};
```

## CGObject_C_candidate flat model

Current flat model:

```c
struct CGObject_C_candidate {
    CGObjectVTable_candidate *vtable;              /* +0x000 */

    uint32 unk004;                                 /* +0x004 */

    CGObjectData_candidate *data;                  /* +0x008 */

    uint8 _pad00C[0x0C];                           /* +0x00C */

    uint32 guidHashKey;                            /* +0x018, compared with guidLow in object hash lookup */

    uint8 _pad01C[0x14];                           /* +0x01C */

    uint32 cachedGuidLow;                          /* +0x030, object-local GUID low copy */
    uint32 cachedGuidHigh;                         /* +0x034, object-local GUID high copy */

    uint8 _pad038[0x84];                           /* +0x038 */

    uint32 objectFlagsBC;                          /* +0x0BC, tested with 0x100000 elsewhere */

    uint8 _pad0C0[0x10];                           /* +0x0C0 */

    CGObjectFieldsD0_candidate *unitFields;        /* +0x0D0 */

    uint8 _pad0D4[0x890];                          /* +0x0D4 */

    CreatureTypeRecord_candidate *creatureTypeRecord; /* +0x964 */

    uint8 _pad968[0x8C];                           /* +0x968 */

    bool disableFormCreatureType;                  /* +0x9F4 */

    uint8 _pad9F5[0x03];                           /* +0x9F5 */
};
```

## CGObjectData_candidate

Confirmed minimum shape:

```c
struct CGObjectData_candidate {
    uint32 guidLow;             /* +0x00 */
    uint32 guidHigh;            /* +0x04 */
    uint32 objectTypeFlags;     /* +0x08 */
};
```

## CGObjectVTable_candidate placeholder

Current useful slots:

```c
struct CGObjectVTable_candidate {
    uint8 _pad000[0x2C];
    void *getPositionOrLocation_2C;     /* +0x02C, provisional */

    uint8 _pad030[0xA8];
    void *getName_D8;                   /* +0x0D8, provisional */

    uint8 _pad0DC[0x4C];
    void *unitFlagCheck_128;            /* +0x128, provisional */

    uint8 _pad12C[0x0C];
    void *unitReactionOrState_138;      /* +0x138, provisional */
};
```

Ghidra may not cleanly use function-pointer fields without exact prototypes. It is acceptable to keep calls as raw vtable calls until each slot is inspected.

## Object client context and TLS

The object-client context is reached through TLS:

```c
typedef struct ObjectClientTLS_candidate ObjectClientTLS_candidate;
typedef struct ObjectClientContext_candidate ObjectClientContext_candidate;

typedef struct ObjectClientGuidHashBucket_candidate ObjectClientGuidHashBucket_candidate;

typedef struct IntrusiveLink_candidate IntrusiveLink_candidate;
```

```c
struct ObjectClientTLS_candidate {
    uint8 _pad000[0x08];

    ObjectClientContext_candidate *objectContext; /* +0x08 */
};
```

The object context has at least a GUID hash table and an enumeration list:

```c
struct ObjectClientGuidHashBucket_candidate {
    uint32 objectHashLinkOffset;            /* +0x00, offset of IntrusiveLink_candidate in object */
    CGObject_C_candidate *prevOrSentinel;   /* +0x04, provisional/tagged */
    CGObject_C_candidate *firstObject;      /* +0x08, tagged/null checked */
};

struct ObjectClientContext_candidate {
    uint8 _pad000[0x1C];

    ObjectClientGuidHashBucket_candidate *guidHashBuckets; /* +0x1C */

    uint8 _pad020[0x04];

    uint32 guidHashMask;                                /* +0x24, 0xFFFFFFFF means uninitialized/empty */

    uint8 _pad028[0x7C];

    uint32 enumLinkOffset;                              /* +0xA4 */
    CGObject_C_candidate *enumHeadPrevOrSentinel;       /* +0xA8, provisional/tagged */
    CGObject_C_candidate *firstObject;                  /* +0xAC, tagged/null checked */
};

struct IntrusiveLink_candidate {
    void *prev; /* +0x00, may be tagged/sentinel */
    void *next; /* +0x04, may be tagged/sentinel */
};
```

Pointer tagging pattern:

```c
if (((uint32)object & 1) != 0 || object == NULL) {
    object = NULL;
}
```

Real object pointers are aligned. Low bit set indicates sentinel/tagged non-object pointer.

## Object lookup function chain

### ObjectClient__FindObjectByGuidAndTypeMask_candidate

Address:

```text
004D4DB0
```

Signature:

```c
CGObject_C_candidate *__cdecl ObjectClient__FindObjectByGuidAndTypeMask_candidate(
    uint32 guidLow,
    uint32 guidHigh,
    uint32 requiredTypeMask
);
```

Important note: many callsites push extra source-file/source-line debug provenance arguments, but this wrapper only reads the first three arguments. Keep the strict 3-parameter signature in Ghidra unless a callsite needs separate treatment.

Semantic form:

```c
CGObject_C_candidate *__cdecl ObjectClient__FindObjectByGuidAndTypeMask_candidate(
    uint32 guidLow,
    uint32 guidHigh,
    uint32 requiredTypeMask
)
{
    ObjectClientTLS_candidate *tls;
    ObjectClientContext_candidate *clientContext;
    CGObject_C_candidate *object;
    GuidPair_candidate guidPair;

    tls = *(ObjectClientTLS_candidate **)((int)ThreadLocalStoragePointer + _tls_index * 4);
    clientContext = tls->objectContext;

    if (clientContext != NULL && (guidLow | guidHigh) != 0) {
        guidPair.low = guidLow;
        guidPair.high = guidHigh;

        object = ObjectClientContext__LookupObjectByGuid_candidate(
            clientContext,
            guidLow,
            &guidPair
        );

        if (object != NULL && (object->data->objectTypeFlags & requiredTypeMask) != 0) {
            return object;
        }
    }

    return NULL;
}
```

### ObjectClientContext__LookupObjectByGuid_candidate

Address:

```text
004D4BB0
```

Signature:

```c
CGObject_C_candidate *__thiscall ObjectClientContext__LookupObjectByGuid_candidate(
    ObjectClientContext_candidate *this,
    uint32 guidLow,
    GuidPair_candidate *guidPair
);
```

Container model:

```text
GUID hash table
  bucket = guidLow & guidHashMask
  separate collision chain
  intrusive links inside CGObject_C_candidate
  tagged sentinel pointers
```

Semantic form:

```c
CGObject_C_candidate *__thiscall ObjectClientContext__LookupObjectByGuid_candidate(
    ObjectClientContext_candidate *this,
    uint32 guidLow,
    GuidPair_candidate *guidPair
)
{
    CGObject_C_candidate *object;
    ObjectClientGuidHashBucket_candidate *bucket;

    if (this->guidHashMask == 0xFFFFFFFF) {
        return NULL;
    }

    bucket = &this->guidHashBuckets[guidLow & this->guidHashMask];
    object = bucket->firstObject;

    if (((uint32)object & 1) != 0 || object == NULL) {
        object = NULL;
    }

    while (((uint32)object & 1) == 0 && object != NULL) {
        if (object->guidHashKey == guidLow &&
            object->cachedGuidLow == guidPair->low &&
            object->cachedGuidHigh == guidPair->high) {
            return object;
        }

        object = *(CGObject_C_candidate **)
            ((uint8 *)object + bucket->objectHashLinkOffset + 4);
    }

    return NULL;
}
```

Ghidra may render the intrusive next pointer through padding fields. The intended expression is always:

```c
object = *(CGObject_C_candidate **)((uint8 *)object + bucket->objectHashLinkOffset + 4);
```

## Object enumeration

### ObjectClient__EnumObjects_candidate

Address:

```text
004D4B30
```

Signature:

```c
typedef int (__cdecl *ObjectEnumCallbackFn_candidate)(
    uint32 guidLow,
    uint32 guidHigh,
    void *userData
);

int __cdecl ObjectClient__EnumObjects_candidate(
    ObjectEnumCallbackFn_candidate callback,
    void *userData
);
```

Important conclusion: enumeration walks objects, but the public callback API exposes only GUID pairs.

Semantic form:

```c
int __cdecl ObjectClient__EnumObjects_candidate(
    ObjectEnumCallbackFn_candidate callback,
    void *userData
)
{
    int keepGoing;
    CGObject_C_candidate *object;
    ObjectClientTLS_candidate *tls;

    tls = *(ObjectClientTLS_candidate **)((int)ThreadLocalStoragePointer + _tls_index * 4);
    object = tls->objectContext->firstObject;

    if (((uint32)object & 1) != 0 || object == NULL) {
        object = NULL;
    }

    for (; ((uint32)object & 1) == 0 && object != NULL;
         object = *(CGObject_C_candidate **)
             ((uint8 *)object + tls->objectContext->enumLinkOffset + 4)) {

        keepGoing = callback(object->cachedGuidLow, object->cachedGuidHigh, userData);

        if (keepGoing == 0) {
            return 0;
        }
    }

    return 1;
}
```

The callback contract causes some consumers to resolve GUID back to object through the hash table. This is redundant mechanically but keeps enumeration identity-based.

## Creature type helper

### CGObject_C__GetCreatureTypeId_candidate

Address:

```text
0071F300
```

Signature:

```c
ECreatureTypeId_candidate __thiscall CGObject_C__GetCreatureTypeId_candidate(
    CGObject_C_candidate *this
);
```

Readable equivalent:

```c
ECreatureTypeId_candidate __thiscall CGObject_C__GetCreatureTypeId_candidate(
    CGObject_C_candidate *this
)
{
    int32 shapeshiftId;
    int32 raceId;
    ECreatureTypeId_candidate creatureTypeId;
    DBC_SpellShapeshiftRec_candidate *shapeshiftRec;
    DBC_RacesRec_candidate *raceRec;

    if (this->disableFormCreatureType == false) {
        shapeshiftId = (int32)this->unitFields->shapeshiftId;
    }
    else {
        shapeshiftId = 0;
    }

    if ((shapeshiftId >= DBC_SpellShapeshift_minId) &&
        (shapeshiftId <= DBC_SpellShapeshift_maxId)) {

        shapeshiftRec = DBC_SpellShapeshift_byId[
            shapeshiftId - DBC_SpellShapeshift_minId
        ];

        if (shapeshiftRec != NULL) {
            creatureTypeId = shapeshiftRec->creatureTypeId;

            if (creatureTypeId >= CREATURE_TYPE_ID_BEAST_candidate) {
                return creatureTypeId;
            }
        }
    }

    if (this->creatureTypeRecord != NULL) {
        return this->creatureTypeRecord->creatureTypeId;
    }

    raceId = (int32)this->unitFields->raceId;

    if ((raceId >= DBC_Races_minId) &&
        (raceId <= DBC_Races_maxId)) {

        raceRec = DBC_Races_byId[raceId - DBC_Races_minId];

        if (raceRec != NULL) {
            creatureTypeId = raceRec->creatureTypeId;

            if (creatureTypeId >= CREATURE_TYPE_ID_BEAST_candidate) {
                return creatureTypeId;
            }
        }
    }

    return CREATURE_TYPE_ID_NONE_candidate;
}
```

The raw decompile uses a large inverted `if` because the compiled branch is shaped as a failure/fallback path:

```text
if shapeshift lookup failed:
    try creatureTypeRecord
    try race fallback
return creatureTypeId
```

Priority order:

```text
1. shapeshift/form DBC creatureTypeId, if valid
2. object fallback creatureTypeRecord->creatureTypeId
3. race DBC creatureTypeId, if valid
4. 0
```

## Target-mode object validity helper

### CGGameUI__CheckTargetModeObject_candidate

Address:

```text
00518E40
```

This is a custom register helper in Ghidra.

Semantic signature:

```c
bool CGGameUI__CheckTargetModeObject_candidate(
    uint32 targetMode,              /* EAX */
    CGObject_C_candidate *object    /* EDX */
);
```

Ghidra setup:

```text
Calling Convention: unknown
Use Custom Storage: checked
Return: bool / EAX:4
Param 1: uint32 targetMode / EAX:4
Param 2: CGObject_C_candidate *object / EDX:4
```

It switches on `targetMode - 1`. Cases 2 and 4 additionally require `objectTypeFlags & 0x10` and then fall through into cases 1 and 3 respectively.

Observed case helpers:

```text
FUN_00729740(object)
FUN_007293D0(object, 0)
object->vtable + 0x128
object->vtable + 0x138
FUN_0052C680(&guid)
FUN_00512A00(&guid)
```

Do not overname these helpers until inspected.

## Target-name search callback

### CGGameUI__FindTargetByNameCallback_candidate

Address:

```text
0051FFE0
```

Callback signature:

```c
int __cdecl CGGameUI__FindTargetByNameCallback_candidate(
    uint32 guidLow,
    uint32 guidHigh,
    TargetNameSearchContext_candidate *ctx
);
```

Important note: Ghidra may mark this as `__stdcall`, but the function ends with plain `RET`, not `RET 0x0C`. Keep `__cdecl` for callback typedefs.

High-level behavior:

```text
input GUID pair from object enumerator
  -> resolve GUID to CGObject_C_candidate *
  -> type-mask check
  -> target-mode validity check for unit-ish objects
  -> compute score/distance
  -> apply unit-ish filters/penalties
  -> get object name
  -> compare requested name
  -> update best GUID in search context
```

Important semantic block now readable:

```c
if (ctx->extraFilter != 0 &&
    CGObject_C__GetCreatureTypeId_candidate(object) == CREATURE_TYPE_ID_TOTEM_candidate &&
    FUN_00514050(object) == false) {
    return 1;
}
```

Meaning: skip this candidate when the extra filter is active, the object is a totem, and the additional object filter fails.

The score/distance local is not cleanly fixable in Ghidra because the compiler reuses the incoming `ctx` stack slot as a `float`:

```asm
fstp float ptr [EBP + ctx]
fadd float ptr [EBP + ctx]
fstp float ptr [EBP + ctx]
fcomp float ptr [EBP + ctx]
fld float ptr [EBP + ctx]
```

Treat the semantic variable as:

```c
float scoreDistance;
```

Even if Ghidra renders it as casts through `TargetNameSearchContext_candidate *`.

## Target-name resolver chain

### CGGameUI__TargetByNameCommand_candidate

Address:

```text
00525A30
```

Likely `/target`, `/tar`, or script-exposed target-by-name helper.

Shape:

```c
uint32 __cdecl CGGameUI__TargetByNameCommand_candidate(char *nameOrPattern);
```

It creates search objects, calls target GUID resolver, then attempts to select returned GUID.

### CGGameUI__FindTargetGuidByNameOrToken_candidate

Address:

```text
00520190
```

Suggested signature:

```c
uint64 __cdecl CGGameUI__FindTargetGuidByNameOrToken_candidate(...);
```

Important behavior:

1. Try direct token/alias resolution.
2. Validate object through `ObjectClient__FindObjectByGuidAndTypeMask_candidate`.
3. Scan smaller cached candidate lists.
4. Broad enumeration:

```c
ObjectClient__EnumObjects_candidate(
    CGGameUI__FindTargetByNameCallback_candidate,
    &ctx
);
```

The result GUID is read from the search context after enumeration.

## Selection chain

Confirmed selection chain:

```text
CClickTargetContext_candidate.actionKind = 2, hit/result at +0x2E0
  -> CClickTargetContext__Dispatch_candidate(this, actionMode)
  -> GameUI_HandleGuidActionPayload_candidate(&payload)
  -> CGGameUI__SelectGuidCoordinator_candidate(guidLow, guidHigh)
  -> CGGameUI__SetTargetGuid_candidate(guidLow, guidHigh)
  -> NetClient__SendCMSG_SET_SELECTION_candidate(guidLow, guidHigh)
  -> CDataStore packet opcode 0x13D + GUID
  -> ClientConnection__SendPacket_candidate
```

Opcode:

```text
CMSG_SET_SELECTION = 0x13D
little-endian opcode bytes = 3D 01
```

### NetClient__SendCMSG_SET_SELECTION_candidate

Address:

```text
00518DC0
```

Signature:

```c
void __cdecl NetClient__SendCMSG_SET_SELECTION_candidate(
    uint32 guidLow,
    uint32 guidHigh
);
```

Builds a `CDataStore` packet with opcode `0x13D`, writes GUID low/high, then sends packet.

### CGGameUI__SetTargetGuid_candidate

Address:

```text
00524BF0
```

Signature:

```c
void __cdecl CGGameUI__SetTargetGuid_candidate(
    uint32 guidLow,
    uint32 guidHigh
);
```

Stores:

```c
DAT_00bd07b0 = currentTargetGuidLow;
DAT_00bd07b4 = currentTargetGuidHigh;
```

Then calls `NetClient__SendCMSG_SET_SELECTION_candidate`.

### CGGameUI__ClearTargetGuid_candidate

Address:

```text
005241B0
```

Provisional signature:

```c
void __cdecl CGGameUI__ClearTargetGuid_candidate(
    uint32 guidLow,
    uint32 guidHigh,
    uint32 sendPacketFlag
);
```

### CGGameUI__SelectGuidCoordinator_candidate

Address:

```text
005274F0
```

Provisional signature:

```c
void __cdecl CGGameUI__SelectGuidCoordinator_candidate(
    uint32 guidLow,
    uint32 guidHigh
);
```

It resolves the object by GUID and then calls `CGGameUI__SetTargetGuid_candidate`.

### GameUI_HandleGuidActionPayload_candidate

Address:

```text
00527870
```

Payload:

```c
typedef struct GuidActionPayload_candidate GuidActionPayload_candidate;

struct GuidActionPayload_candidate {
    uint32 guidLow;   /* +0x00 */
    uint32 guidHigh;  /* +0x04 */
    uint32 mode;      /* +0x08 */
};
```

If `mode == 1`, it calls `CGGameUI__SelectGuidCoordinator_candidate`; otherwise it calls another dispatch path.

## Mouse-pick path summary

### CGWorldFrame__IntersectRay_candidate

Address:

```text
004F9930
```

Signature:

```c
uint __thiscall CGWorldFrame__IntersectRay_candidate(
    CGWorldFrame_candidate *this,
    C3Vector_candidate *rayStart,
    C3Vector_candidate *rayEnd,
    uint flags,
    HitResult_candidate *outHit
);
```

Return:

```text
0 = no hit
1 = terrain/world hit
2 = model/object hit
3 = special terrain/object-ish hit
```

### CGWorldFrame__FindClosestModel_candidate

Address:

```text
004F9550
```

Signature:

```c
uint64 __thiscall CGWorldFrame__FindClosestModel_candidate(
    CGWorldFrame_candidate *this,
    C3Vector_candidate *rayStart,
    C3Vector_candidate *rayEnd,
    uint flags,
    float *outDistance
);
```

Returns 64-bit GUID in `EDX:EAX`.

### CGWorldFrame__UpdateObjectPickNode_candidate

Address:

```text
004F8D10
```

Signature:

```c
void __thiscall CGWorldFrame__UpdateObjectPickNode_candidate(
    CGWorldFrame_candidate *this,
    CGObject_C_candidate *object,
    uint32 visibilityContext_or_lodParam
);
```

Critical confirmed instructions:

```asm
call object->vfunc_d4       ; returns pickModelRoot
mov [ESI+0x8], EAX          ; node->pickModelRoot = modelRoot
add [EAX], 1                ; refcount?
mov EDI, [EDI+0x8]          ; EDI = object->data
mov ECX, [EDI]              ; guidLow = objectData->guidLow
mov [ESI+0x10], ECX         ; node->guidLow
mov EDX, [EDI+0x4]          ; guidHigh = objectData->guidHigh
mov [ESI+0x14], EDX         ; node->guidHigh
```

Confirmed:

```c
pickNode->guidLow  = object->data->guidLow;
pickNode->guidHigh = object->data->guidHigh;
```

This updater is noisy and runs for pickable objects even without a mouse click.

## Patcher design notes

Current patcher strengths to preserve:

```text
- never modifies input executable in place
- writes a separate output executable
- parses PE section table for VA -> file offset
- verifies exact original bytes before patching
- accepts already-patched byte ranges
- refuses unexpected bytes
```

Refactor plan:

```python
from dataclasses import dataclass

@dataclass(frozen=True)
class BytePatch:
    name: str
    virtual_address: int
    expected_bytes: bytes
    patched_bytes: bytes

@dataclass(frozen=True)
class PatchFeature:
    name: str
    description: str
    enabled_by_default: bool
    patches: list[BytePatch]
```

Feature examples:

```python
XTARGETS_UI_STATE = PatchFeature(
    name="ui-state",
    description="Allow selected UI-state methods in the intended Uau335x client build.",
    enabled_by_default=True,
    patches=[
        BytePatch("Hide helper", 0x0048F62A, b"\x75\x1B", b"\xEB\x1B"),
        BytePatch("Show helper", 0x0048F66A, b"\x75\x1B", b"\xEB\x1B"),
        BytePatch("Show wrapper", 0x0049FDA6, b"\x75\x1A", b"\xEB\x1A"),
        BytePatch("Hide wrapper", 0x0049FE06, b"\x75\x1A", b"\xEB\x1A"),
        BytePatch("Enable wrapper", 0x009770C6, b"\x75\x1A", b"\xEB\x1A"),
        BytePatch("Disable wrapper", 0x00977136, b"\x75\x1A", b"\xEB\x1A"),
        BytePatch("SetPoint wrapper", 0x0049DB4D, b"\x75\x21", b"\xEB\x21"),
        BytePatch("ClearAllPoints wrapper", 0x0049E046, b"\x75\x1A", b"\xEB\x1A"),
    ],
)

UAU335X_LOADER = PatchFeature(
    name="loader",
    description="Bootstrap the Uau335x runtime DLL through an explicit patched-client load point.",
    enabled_by_default=True,
    patches=[],
)

DEAD_CHAT = PatchFeature(
    name="dead-chat",
    description="Dead-chat behavior patch group; exact sites to be filled after RE.",
    enabled_by_default=False,
    patches=[],
)
```

Suggested CLI behavior:

```text
python uau335x_patcher.py Wow.exe
    -> writes Wow.uau335x.exe with default features

python uau335x_patcher.py Wow.exe --enable dead-chat
    -> writes Wow.uau335x.exe with default features plus dead-chat

python uau335x_patcher.py Wow.exe --disable ui-state
    -> writes Wow.uau335x.exe without ui-state

python uau335x_patcher.py Wow.uau335x.exe --check
    -> validates current bytes match expected enabled feature state
```

Suggested output manifest:

```text
Uau335x patch manifest
input:  Wow.exe
output: Wow.uau335x.exe
image base: 0x00400000

features:
  [x] ui-state
  [x] loader
  [ ] dead-chat

patches:
  ui-state / Hide helper
    VA:       0x0048F62A
    expected: 75 1B
    patched:  EB 1B
    status:   patched / already patched
```

## First runtime testing goals

Start with read-only probes:

```text
current target GUID
current target object pointer
object->vtable
object->data
object->data->guidLow/high
object->data->objectTypeFlags
object->cachedGuidLow/high
object->unitFields
object->unitFields->raceId
object->unitFields->classId
object->unitFields->shapeshiftId
object->creatureTypeRecord
object->disableFormCreatureType
CGObject_C__GetCreatureTypeId_candidate(object)
```

Test matrix:

```text
Spirit Healer
known totem
player
shapeshift/form case if available
non-unit object if available
```

Expected purpose:

```text
prove offsets
prove DBC record interpretations
prove creature type enum values
prove object lookup and enumeration model
```

## Target GUID API handoff

The target/object findings above are now pinned for implementation planning in:

```text
docs/target-api.md
```

Important design conclusion for future Uau335x Lua/API work:

```text
GUID pairs are the safe Lua-facing identity.
Raw CGObject_C_candidate pointers should stay native-only.
Object enumeration is read-only/informational.
Actual target selection by GUID should be protected-context only, mirroring /tar behavior.
```

Proposed addon-facing split:

```text
Read-only APIs:
  enumerate visible/client-known object GUIDs
  format GUID strings
  query object name/type metadata where safe

Protected command/API:
  /targetguid <guid>
  only selects from secure macro/click/key execution paths
```

This preserves the old secure-action philosophy while allowing addons to prepare precise target identities out of combat and present richer target candidate information.

## Current architecture summary

```text
/tar name
  -> target-name command
  -> target GUID resolver
  -> ObjectClient__EnumObjects_candidate
  -> callback(guidLow, guidHigh, ctx)
  -> ObjectClient__FindObjectByGuidAndTypeMask_candidate
  -> ObjectClientContext__LookupObjectByGuid_candidate
  -> CGObject_C_candidate *
  -> object data / DBC / name helpers
  -> best target GUID in TargetNameSearchContext
  -> CGGameUI__SetTargetGuid_candidate
  -> CMSG_SET_SELECTION
```

Core conclusion:

```text
The broad object search is identity-oriented at the callback boundary.
Enumeration yields GUID pairs. Consumers resolve GUID -> CGObject_C_candidate * through the TLS-backed ObjectClientContext GUID hash table before inspecting object state.
```
