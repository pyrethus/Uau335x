# Uau335x

Uau335x is an auditable client-extension project for **World of Warcraft 3.3.5a build 12340** in private, community-controlled WotLK environments.

The project exists to make an old client more inspectable, more scriptable, and more pleasant to build UI on: richer Lua-facing information, explicit native extension points, safer debug/inspection tools, and narrow quality-of-life patches for presentation and manual UI state.

It is not a cheat framework. It is not an automation framework. It is not a promise that a modified client is welcome on any particular service.

## Read this first

Uau335x is intended for environments where modified clients are permitted by the people operating the service.

The server remains authoritative. It decides what actions are valid, what state is accepted, what client modifications are permitted, and what enforcement policy applies. Before running a modified client, consult the rules of the server or service you connect to. If a server does not permit modified clients, do not use this there.

We do not support or appreciate client-side modifications that give players advantages unavailable to others on the same service. The purpose of this project is to make the work transparent and available to communities that choose to allow it, not to help individual players bypass the rules of a server they agreed to play on.

A transparency note: AI tooling is being used while building this project, including assistance with code, review, refactoring, and documentation. That does not make the repository an unreviewed AI dump; changes are inspected, tested, shaped, and accepted deliberately by the maintainer.

A maturity note: this project is still in its infancy. Expect rough edges, game-breaking bugs, incomplete features, and information that may be unreliable or wrong. At this stage, run Uau335x to understand the direction and potential of the work, not as a daily-driver client.

## Design principles

Uau335x tries to be boring engineering in the best possible sense.

- **Auditable over clever.** Patch sites are named, feature-scoped, and exact-byte verified.
- **Separate output over in-place mutation.** The patcher reads a clean executable and writes a separate `Wow.uau335x.exe` by default. The input executable is not modified in place.
- **Explicit feature state.** Patcher features can be enabled or disabled deliberately, and the expected state is deterministic.
- **Narrow patches over broad bypasses.** When a feature needs UI state, patch the specific UI-state call sites. Do not disable larger shared checks just because doing so is easier.
- **Copied data over raw pointers.** Lua-facing APIs receive copied scalar values and snapshots. Raw client object pointers are not exposed to Lua.
- **Manual UI over automation.** Uau335x should help interfaces present information and manual choices. It should not turn those interfaces into input or action automation.

A useful distinction in this project is the difference between UI state and protected action meaning.

UI state means presentation, layout, and manual availability of controls, such as:

```text
Show(), Hide(), Enable(), Disable(), SetPoint(), ClearAllPoints()
```

Protected action meaning means changing what a secure/protected control actually does, such as:

```text
SetAttribute()
```

Uau335x deliberately works on the former narrow surface and does not patch the latter.

## What is in this repository

### `patcher_uau335x.py`

An exact-byte patcher for WoW 3.3.5a build 12340.

The patcher:

- parses enough PE32 metadata to map virtual addresses to file offsets;
- verifies exact original or patched bytes before changing a site;
- refuses unknown byte states;
- writes a separate output executable;
- supports feature-level enable/disable flags;
- can write a sidecar manifest describing the applied feature state.

Current patcher feature sections:

| Feature | Default | Purpose |
| --- | --- | --- |
| `ui-state` | enabled | Narrow UI presentation/layout/manual-state patches. |
| `loader` | enabled | Small explicit `Uau335x.dll` bootstrap. |
| `dead-chat` | disabled | Reserved future chat-related QoL section; no byte patches currently defined. |

### `Uau335xDll/`

A native Win32/x86 runtime loaded by the patched client.

The runtime exposes explicit, read-oriented APIs to Lua and addon code. Examples include object-client inspection, object snapshots, target information, relationship/reaction helpers, world position, and distance-to-player data.

The runtime is built as a 32-bit DLL because the 3.3.5a Windows client is a 32-bit process.

### `LuaAddons/`

Addon-side UI and experiments that consume the Uau335x runtime APIs.

- `XShowcase` provides inspection/debug UI for exploring exposed APIs, including the CGObject Explorer.
- `XTargets` contains targeting-related addon-side helpers/UI.

These addons are normal Lua addon code. They should be treated as examples and tooling, not as server permission.

### `re_structs.h` and `re_prototypes.h`

Reverse-engineering notes represented as C/C++-friendly candidate structures, function types, offsets, and names.

These files are evidence and working documentation. They should improve over time as the client is understood better.

## Non-goals

Uau335x does not aim to provide:

- botting;
- input automation;
- protected-action mutation from normal addons;
- anti-cheat bypassing;
- stealth loading or persistence;
- raw client object pointers in Lua;
- gameplay advantages on services where those modifications are not permitted for everyone.

If a proposed change moves the project toward automation, stealth, protected-action abuse, or per-player advantage over a community's rules, it does not belong here.

## Supported target

The current patch catalogue targets:

```text
World of Warcraft 3.3.5a build 12340
Windows PE32 client
32-bit/x86 process
```

Different client builds should be treated as unsupported until their bytes and addresses are independently verified.

## Patching a client executable

Keep a clean backup of your original client executable.

Default Uau335x output beside the input executable:

```powershell
python patcher_uau335x.py Wow.exe
```

Explicit output path:

```powershell
python patcher_uau335x.py Wow.exe -o Wow.uau335x.exe
```

List available feature sections:

```powershell
python patcher_uau335x.py --list-features
```

Customize feature state:

```powershell
python patcher_uau335x.py Wow.exe --disable ui-state
python patcher_uau335x.py Wow.exe --enable loader
```

The patcher is idempotent in both directions. If a patch site already matches the requested state, it is accepted as already enabled or already disabled. If a patch site contains unknown bytes, patching is refused.

## Building the native runtime

Generate a 32-bit Visual Studio build tree:

```powershell
cmake -S . -B build -G "Visual Studio 17 2022" -A Win32
```

Build the DLL:

```powershell
cmake --build build --config Debug
```

The built DLL is expected at:

```text
build/Uau335xDll/Debug/Uau335x.dll
```

You can also configure `UAU335X_WOW_DIR` to copy the DLL to a local WoW folder after build:

```powershell
cmake -S . -B build -G "Visual Studio 17 2022" -A Win32 -DUAU335X_WOW_DIR="C:/path/to/WoW_3.3.5a"
cmake --build build --config Debug
```

## Installing the Lua addons

Copy addon folders from `LuaAddons/` into the client's addon directory, for example:

```text
Interface/AddOns/XShowcase
Interface/AddOns/XTargets
```

Then reload the UI in-game:

```text
/reload
```

Example command:

```text
/xsc cgobject
```

## Forks and extensions

Forks and extensions are permitted and encouraged.

Please mark forks and derivative builds clearly so users and server operators know what they are running. Credit is appreciated, but not required beyond the obligations of the license.

If you distribute modified builds, please keep the same transparency standard: document what changed, keep patch sites auditable, and avoid silently changing the project's safety boundaries.

## License

Uau335x is distributed under the **GNU General Public License v3.0 or later**.

## Disclaimer

This project is not affiliated with or endorsed by Blizzard Entertainment.

World of Warcraft and related names are trademarks of their respective owners. Uau335x is community tooling for private, permissioned, server-authoritative environments.

Readable engineering is a moral value.
