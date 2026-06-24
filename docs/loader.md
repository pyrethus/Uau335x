# Uau335x Loader Notes

These notes document the current Uau335x native-runtime loader design for the WoW 3.3.5a build 12340 Windows client.

Uau335x is intended to be an auditable client-extension project for private, community-controlled WotLK environments. The loader exists so a patched `Wow.uau335x.exe` can explicitly load `Uau335x.dll` from the client directory at startup.

The goal is not mystery byte-patching. The goal is a declared executable state: every changed byte range should have a reason, an expected original byte pattern, a patched byte pattern, and a manifest entry.

## Inspiration and prior art

The immediate inspiration for this loader investigation was the WotLKExtensions patcher approach. Its patcher showed that a 3.3.5a client can be made to load an external DLL by adding a small startup trampoline and a DLL-name string.

That prior approach was useful as a specimen, but Uau335x deliberately does not copy it blindly.

The WotLKExtensions-style loader, as inspected, uses this broad structure:

```text
1. Patch an early fiber-entry function so execution jumps elsewhere.
2. Place a custom LoadLibraryA trampoline at the start of an existing client function.
3. Store the DLL name in an otherwise zeroed .rdata region.
4. Neutralize the Lua-facing ScanDLLStart wrapper.
5. Apply several PE-header edits.
```

The important lesson is not merely “write these bytes.” The important lesson is that loader patches need to be understood as a set of owned byte ranges with control-flow consequences.

## What WotLKExtensions sacrifices

The original client contains a Lua-facing function that looks like this at a high level:

```c
uint32 Lua_ScanDLLStart_candidate(lua_State_or_context *L)
{
  if (hasArg(L, 1) && hasArg(L, 2)) {
    dllUrl     = getString(L, 2, 0);
    versionUrl = getString(L, 1, 0);

    ScanDLLGlue_Start_candidate(versionUrl, dllUrl);
    return 0;
  }

  luaUsage(L, "Usage: ScanDLLStart(\"VersionURL\", \"DLLURL\")");
  return 0;
}
```

The function at `004DCCF0` calls `004E5CB0`, which is the original `ScanDLLGlue_Start_candidate` body.

The WotLKExtensions-style approach overwrites the beginning of `004E5CB0` with a custom loader stub. That means `004E5CB0` no longer behaves like the original scan-DLL glue function. Because of that, the Lua wrapper at `004DCCF0` is also patched into a tiny immediate-return function:

```asm
mov eax, 1
ret
```

That neutralization is not random. It is necessary because the original Lua wrapper would otherwise call into a function body that has been repurposed as a startup trampoline.

If Lua code later called `ScanDLLStart(...)`, it would no longer be calling the original scan-DLL startup implementation. In the sacrificed-function design, that call could enter code that was only intended to run from the early startup hook context. That is a real semantic side effect, even if no addon normally calls that function.

An auditable project should say this plainly: sacrificing `ScanDLLGlue_Start_candidate` forces the project to also change the Lua-visible behavior of `ScanDLLStart`. That may be acceptable for some projects, but it is not the cleanest design if the goal is minimal and explicit ownership.

## Why Uau335x uses a cleaner loader layout

Uau335x does not need to overwrite `ScanDLLGlue_Start_candidate`.

Instead, Uau335x uses:

```text
- one startup hook;
- one small loader stub in .text tail padding;
- one DLL-name string in unused .rdata zero space;
- one .text virtual-size normalization patch so the stub bytes are mapped;
- no modification to Lua_ScanDLLStart_candidate;
- no modification to ScanDLLGlue_Start_candidate;
- no use of .zdata as a code cave.
```

This is cleaner because each changed byte range has a narrow purpose:

```text
0040B7D0  startup hook
009DE3C0  Uau335x loader stub
009E4270  "Uau335x.dll\0" string
00000210  .text VirtualSize normalization
```

The original scan-DLL Lua path remains intact. Uau335x does not need to disable or redirect the Lua function simply to make its own DLL load.

## Confirmed useful client primitive

The client already contains a tiny wrapper around `LoadLibraryA`:

```c
void __cdecl Sys_LoadLibraryA_wrapper_candidate(LPCSTR dllName)
{
  LoadLibraryA(dllName);
}
```

Address:

```text
0086C4E0  Sys_LoadLibraryA_wrapper_candidate
```

The Uau335x stub calls this wrapper with the string `"Uau335x.dll"`.

## Startup hook point

The startup hook point is the fiber entry function at `0040B7D0`.

The surrounding startup function at `0040B7F0` does the following:

```c
DAT_00B311E8 = ConvertThreadToFiber(NULL);

local_8 = 0xFFFFFFFF;

fiber = CreateFiberEx(
    0,
    0x800000,
    0,
    FUN_0040B7D0,
    &local_8
);

SwitchToFiber(fiber);
DeleteFiber(fiber);

return local_8;
```

The original fiber entry at `0040B7D0` does:

```c
void CRT_ClientMainFiberEntry_candidate(uint32 *outResult)
{
    result = FUN_00406D70();
    *outResult = result;
    SwitchToFiber(DAT_00B311E8);
}
```

Original first bytes at `0040B7D0`:

```asm
55                    push ebp
8B EC                 mov  ebp, esp
E8 98 B5 FF FF        call 00406D70
```

These first 8 bytes are replaced by a jump to the Uau335x loader stub, followed by NOPs.

After loading the DLL, the stub replays the stolen bytes and jumps back to `0040B7D8`, where the original function continues normally.

## Loader stub location

The inspected `.zdata` section is not used.

Although `.zdata` is executable and zero-filled in the file, it has runtime xrefs and is called through startup logic. It appears to be a runtime-owned code/plugin area that receives an API table including the `LoadLibraryA` wrapper. Because it has live runtime semantics, it is not a clean loader-stub cave.

The chosen loader stub location is instead the tail padding of `.text`:

```text
.text last real function:
  009DE390 - 009DE3B2

.text padding:
  009DE3B3 - 009DE3FF

chosen stub:
  009DE3C0 - 009DE3D9
```

This is inside `.text` raw data, before `.rdata` begins at `009DF000`.

The clean PE header declares `.text` virtual size as `0x005DD3B3`, ending at `009DE3B2`. The stub lives just after that declared virtual end, so Uau335x normalizes `.text` virtual size to `0x005DE000`. This maps the tail padding cleanly.

## DLL string location

The DLL string is placed in a zeroed `.rdata` region:

```text
VA:       009E4270
file off: 005E2A70
section:  .rdata
content:  "Uau335x.dll\0"
```

The surrounding zero block has xrefs to an earlier address, likely as a shared empty string or zero singleton. However, there were no direct xrefs to the selected subrange around `009E4270`, `009E4260`, `009E4250`, `009E4240`, or `009E4230`.

The string is written with an explicit null terminator.

## Approved loader byte ranges

### 1. `.text` virtual-size normalization

This is a PE-header patch by file offset, not by virtual address.

```text
file offset: 0x00000210
expected:    B3 D3 5D 00
patched:     00 E0 5D 00
```

Meaning:

```text
.text VirtualSize:
  0x005DD3B3 -> 0x005DE000
```

Reason:

The loader stub sits in `.text` tail padding just past the clean declared virtual size. The section raw data already contains the bytes, but the virtual size must include the range for clean loader mapping.

### 2. Startup fiber-entry hook

```text
VA:       0x0040B7D0
expected: 55 8B EC E8 98 B5 FF FF
patched:  E9 EB 2B 5D 00 90 90 90
```

Meaning:

```asm
jmp 009DE3C0
nop
nop
nop
```

The relative jump is calculated from the instruction after the 5-byte jump:

```text
source next EIP: 0040B7D5
target:          009DE3C0
relative:        005D2BEB
```

### 3. Loader stub

```text
VA:       0x009DE3C0
expected: 26 zero bytes
patched:
  68 70 42 9E 00
  E8 16 E1 E8 FF
  83 C4 04
  55
  8B EC
  E8 9B 89 A2 FF
  E9 FE D3 A2 FF
```

Decoded:

```asm
009DE3C0  push 009E4270                 ; "Uau335x.dll"
009DE3C5  call 0086C4E0                 ; Sys_LoadLibraryA_wrapper_candidate
009DE3CA  add  esp, 4

009DE3CD  push ebp                      ; replay stolen original bytes
009DE3CE  mov  ebp, esp
009DE3D0  call 00406D70

009DE3D5  jmp  0040B7D8                 ; resume original fiber entry
```

Stack/register rationale:

```text
- The LoadLibrary wrapper receives one cdecl-style string argument.
- The stub cleans that argument with `add esp, 4`.
- The original `push ebp; mov ebp, esp` is replayed before returning to the original function body.
- The original call to `00406D70` is replayed.
- EAX contains the original return value when control resumes at `0040B7D8`.
- `[EBP+8]` still points at the result slot supplied by `CreateFiberEx`.
```

### 4. DLL name string

```text
VA:       0x009E4270
expected: 00 00 00 00 00 00 00 00 00 00 00 00
patched:  55 61 75 33 33 35 78 2E 64 6C 6C 00
ASCII:    U  a  u  3  3  5  x  .  d  l  l  \0
```

## Explicit non-goals of the Uau335x loader patch

The Uau335x loader patch does not:

```text
- overwrite ScanDLLGlue_Start_candidate at 004E5CB0;
- patch Lua_ScanDLLStart_candidate at 004DCCF0;
- use .zdata as a code cave;
- hardcode somebody else's checksum;
- clear the certificate directory as part of this loader feature;
- broadly alter unrelated client behavior.
```

The loader feature should be boring: load `Uau335x.dll`, replay stolen startup bytes, continue.

## PE-header policy

The WotLKExtensions-style patch also applies several PE-header changes, including a Large Address Aware flag, section virtual-size normalization, certificate-directory clearing, and a hardcoded checksum.

Uau335x separates these concerns.

For the loader, only `.text` virtual-size normalization is required by the current stub placement.

Large Address Aware may be a separate feature if desired:

```text
feature: large-address-aware
file offset: 0x00000126
clean characteristics: 0x0103
patched:               0x0123
meaning: adds IMAGE_FILE_LARGE_ADDRESS_AWARE
```

Checksum should not be hardcoded from another project. If Uau335x later chooses to maintain the PE checksum, the patcher should compute it after applying the requested feature state.

Certificate-directory clearing should also be an explicit policy decision, not a hidden side effect of the loader.

## Patcher requirements

The patcher should support both address styles:

```text
virtual-address patch:
  map VA -> file offset using the PE section table

file-offset patch:
  write directly to an exact file offset, used for PE headers
```

The `BytePatch` model should therefore allow exactly one of:

```text
virtual_address
file_offset
```

Every patch site should accept exactly two valid states:

```text
disabled/original state:
  expected_bytes

enabled/patched state:
  patched_bytes
```

Anything else must fail loudly.

## Final rationale

The WotLKExtensions patcher provided valuable inspiration: it proved that a small startup hook plus `LoadLibraryA` wrapper call is enough to bootstrap an external DLL.

Uau335x keeps the useful idea but rejects the parts that create unnecessary semantic side effects.

The WotLKExtensions-style design repurposes an existing client function and must neutralize the Lua wrapper that used to call it. Uau335x instead uses `.text` tail padding for its own stub, keeps the original scan-DLL glue intact, and leaves the Lua wrapper untouched.

That is the difference between “we found bytes that work” and “we can explain what every byte does.”

Uau335x chooses the second path.
