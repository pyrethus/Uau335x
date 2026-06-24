# Uau335x Target API Notes

This document pins the current target/object RE work into an implementation-facing design for future Uau335x Lua APIs.

The goal is to expose better target identity information to addons while preserving the original secure-action philosophy. Addons may inspect and present visible/client-known target candidates. Actual target selection by GUID must be routed through protected macro/click contexts, in the same spirit as `/target` and `/tar`.

## Scope and safety model

Allowed addon-facing behavior:

```text
read-only enumeration of client-known objects
read-only GUID/name/type metadata for display and preparation
out-of-combat secure macro preparation
protected-context target selection by GUID
```

Not in scope:

```text
unprotected arbitrary target switching from OnUpdate/timers
raw object pointer exposure to Lua
combat-time mutation of protected action meaning
bypassing secure macro/click rules
```

The intended model is:

```text
Unprotected Lua:
  enumerate candidates
  display GUID/name/type metadata
  prepare secure controls out of combat

Protected context:
  execute /targetguid <guid>
  select the target through the same internal selection path used by click and /tar resolution
```

## Current RE basis

The key finding is that mouse-click targeting and `/tar`-style targeting converge on GUID identity.

Known live Spirit Healer example:

```text
guidLow  = 0x5B01B722
guidHigh = 0xF1300019
full     = 0xF13000195B01B722
entry    = 0x00195B = 6491
```

The broad object search is identity-oriented at the callback boundary:

```text
ObjectClient__EnumObjects_candidate
  -> callback(guidLow, guidHigh, userData)
  -> consumer resolves GUID back to CGObject_C_candidate * when object data is needed
```

That callback shape is ideal for Uau335x because the Lua API can expose stable GUID identity without exposing raw client pointers.

## Core RE functions

### Object enumeration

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

Address:

```text
004D4B30
```

Important behavior:

```text
walks ObjectClientContext_candidate::firstObject
uses ObjectClientContext_candidate::enumLinkOffset for intrusive next pointer
callback receives cached GUID low/high, not object pointer
stops when callback returns 0
returns 1 on completed enumeration
```

### Object lookup by GUID and type mask

```c
CGObject_C_candidate *__cdecl ObjectClient__FindObjectByGuidAndTypeMask_candidate(
    uint32 guidLow,
    uint32 guidHigh,
    uint32 requiredTypeMask
);
```

Address:

```text
004D4DB0
```

Important signature rule: keep this as a strict 3-argument function. Some callsites push extra debug/provenance values around related calls, but this wrapper uses only `guidLow`, `guidHigh`, and `requiredTypeMask`.

### Object context hash lookup

```c
CGObject_C_candidate *__thiscall ObjectClientContext__LookupObjectByGuid_candidate(
    ObjectClientContext_candidate *this,
    uint32 guidLow,
    GuidPair_candidate *guidPair
);
```

Address:

```text
004D4BB0
```

Container model:

```text
TLS -> ObjectClientTLS_candidate -> ObjectClientContext_candidate
GUID bucket = guidLow & guidHashMask
bucket chain uses intrusive links inside CGObject_C_candidate
tagged sentinel pointers use low-bit tagging
```

Pointer safety note:

```c
if (((uint32)object & 1) != 0 || object == NULL) {
    object = NULL;
}
```

Native wrappers must respect the low-bit sentinel/tagging convention when walking these structures.

## Selection path

Mouse click selection and resolved target-name selection converge on this chain:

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

Packet opcode:

```text
CMSG_SET_SELECTION = 0x13D
little-endian opcode bytes = 3D 01
```

Current target globals written by `CGGameUI__SetTargetGuid_candidate`:

```c
DAT_00bd07b0 = currentTargetGuidLow;
DAT_00bd07b4 = currentTargetGuidHigh;
```

Candidate functions:

```c
void __cdecl NetClient__SendCMSG_SET_SELECTION_candidate(
    uint32 guidLow,
    uint32 guidHigh
);

void __cdecl CGGameUI__SetTargetGuid_candidate(
    uint32 guidLow,
    uint32 guidHigh
);

void __cdecl CGGameUI__ClearTargetGuid_candidate(
    uint32 guidLow,
    uint32 guidHigh,
    uint32 sendPacketFlag
);

void __cdecl CGGameUI__SelectGuidCoordinator_candidate(
    uint32 guidLow,
    uint32 guidHigh
);
```

Addresses currently pinned in `docs/re.md`:

```text
NetClient__SendCMSG_SET_SELECTION_candidate = 00518DC0
CGGameUI__SetTargetGuid_candidate          = 00524BF0
CGGameUI__ClearTargetGuid_candidate        = 005241B0
CGGameUI__SelectGuidCoordinator_candidate  = 005274F0
GameUI_HandleGuidActionPayload_candidate   = 00527870
```

## `/tar` by-name chain

The current understanding of the `/tar` / target-by-name flow:

```text
/tar name
  -> CGGameUI__TargetByNameCommand_candidate
  -> CGGameUI__FindTargetGuidByNameOrToken_candidate
  -> ObjectClient__EnumObjects_candidate
  -> CGGameUI__FindTargetByNameCallback_candidate(guidLow, guidHigh, ctx)
  -> ObjectClient__FindObjectByGuidAndTypeMask_candidate
  -> ObjectClientContext__LookupObjectByGuid_candidate
  -> object data / name helpers / target-mode filters
  -> best target GUID stored in TargetNameSearchContext_candidate
  -> CGGameUI__SetTargetGuid_candidate
  -> CMSG_SET_SELECTION
```

Important candidates:

```c
uint32 __cdecl CGGameUI__TargetByNameCommand_candidate(char *nameOrPattern);

uint64 __cdecl CGGameUI__FindTargetGuidByNameOrToken_candidate(...);

int __cdecl CGGameUI__FindTargetByNameCallback_candidate(
    uint32 guidLow,
    uint32 guidHigh,
    TargetNameSearchContext_candidate *ctx
);
```

Addresses:

```text
CGGameUI__TargetByNameCommand_candidate          = 00525A30
CGGameUI__FindTargetGuidByNameOrToken_candidate  = 00520190
CGGameUI__FindTargetByNameCallback_candidate     = 0051FFE0
```

`CGGameUI__FindTargetGuidByNameOrToken_candidate` returns the chosen GUID in `EDX:EAX`.

## Lua API design sketch

Read-only enumeration should be boring, deterministic, and pointer-free.

Possible first-pass API:

```lua
local count = GetUau335xObjectCount()
local guid, guidLow, guidHigh, objectTypeFlags, name = GetUau335xObjectInfo(index)
```

More explicit naming if we want target-oriented language:

```lua
local count = GetUau335xTargetCandidateCount()
local guid, guidLow, guidHigh, objectTypeFlags, name = GetUau335xTargetCandidateInfo(index)
```

A GUID should be exposed in both forms:

```text
full string: F13000195B01B722
low/high:    0x5B01B722, 0xF1300019
```

The string form is good for macro text and copy/debug output. The low/high form is good for tests and exact API plumbing.

Possible helpers:

```lua
local exists = Uau335xObjectExists(guidLow, guidHigh, typeMask)
local name = Uau335xGetObjectName(guidLow, guidHigh)
local flags = Uau335xGetObjectTypeFlags(guidLow, guidHigh)
```

Keep raw `CGObject_C_candidate *` values out of Lua.

## `/targetguid` design sketch

The desired protected command:

```text
/targetguid F13000195B01B722
/targetguid 0xF13000195B01B722
/targetguid 5B01B722 F1300019
```

Behavior:

```text
parse GUID
validate it resolves to a targetable/client-known object
route selection through the same internal path as /tar/click target selection
fail quietly or report a normal command-style error when invalid
```

Security/behavior boundary:

```text
/targetguid is a protected targeting command.
Unprotected addon Lua may prepare macro text out of combat.
Only secure click/key/macro execution should select by GUID.
```

Implementation preference:

```text
Do not expose a generic unprotected TargetGuid(guid) function that can be called from arbitrary addon logic.
Prefer macro command registration / secure command flow mirroring the existing /tar behavior.
```

## Native implementation plan

1. Build read-only native wrappers around `ObjectClient__EnumObjects_candidate` and `ObjectClient__FindObjectByGuidAndTypeMask_candidate`.
2. Snapshot enumeration into a temporary vector of GUID pairs and metadata; do not hold client object pointers across frames.
3. Add Lua APIs for count/info/query using the snapshot or immediate enumeration.
4. Add XShowcase tests for enumeration coherence:

```text
enumeration returns zero or more GUIDs without crashing
each enumerated GUID resolves through ObjectClient__FindObjectByGuidAndTypeMask_candidate when type mask allows it
GUID string formatting roundtrips low/high correctly
Spirit Healer / sandbox-spawned known GUID can be found when visible
```

5. Add XShowcase manual showcase for object list inspection and copyable report output.
6. Engineer `/targetguid` as protected command plumbing.
7. Add XShowcase manual protected-context test: prepared secure button with `/targetguid <guid>`.
8. Integrate with XTargets only after the lower-level API is stable.

## Open questions

- Exact object name helper to call for `Uau335xGetObjectName`.
- Exact type-mask constants for object/unit/gameobject/player filtering.
- Whether enumeration should snapshot every frame or be explicitly refreshed by addon request.
- Which internal command registration path is safest for a protected `/targetguid` macro command.
- Whether `CGGameUI__SelectGuidCoordinator_candidate` or a higher-level action-payload route should be used for final selection.

## Current conclusion

Use GUIDs as the stable Lua-facing target identity.

The existing client already uses GUID identity for both object enumeration and final target selection. Uau335x should expose that identity in a read-only way, then add a protected `/targetguid` command that follows the same targeting philosophy as `/tar` rather than inventing an unprotected target-switching API.
