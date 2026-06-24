# XTargets

XTargets is a WotLK 3.3.5a addon inspired by Recount's small-window style. It scans visible nameplates, can optionally learn from your current target, remembers target names, and lets you click prepared secure rows to target by exact name.

## Modes

**Dyn** mode is the timestamp/cache mode. Visible targets refresh their cache timestamp, locked targets stay at the top, and stale cached targets remain visible in red.

**List** mode uses a selected predefined target list. List entries are shown in saved order even if the target is not currently visible. Visible targets that are not part of the selected list can be shown in gray at the bottom, depending on that list's settings.

The header shows the current mode next to the `X found` nameplate count. `X found` counts nameplates only; current-target intake can add rows without increasing that number.

## Keybindings

Open `Options`, then use the `Keybindings` section to bind logical target numbers. `Target 1` selects the prepared target identity/index `1`, `Target 2` selects prepared target identity/index `2`, and so on; it is not a dynamic "whatever is currently on visual row N" binding. The number of target binding slots follows the `Cache targets` setting.

Keybindings are stored in the active XTargets profile and applied at runtime. When a selected key is already bound to another action, XTargets warns before replacing it.

The `Lists` section also has a per-list keybind. Pressing that key out of combat selects that list and switches to List mode. Mode/list switching is refused during combat.

## List management

Open `Options` from the title dropdown, then use the `Lists` section to:

- create lists from scratch
- add exact mob names manually, even if the addon has never seen them
- rename or delete lists
- select the active list
- move list entries up or down
- remove list entries
- save the current Dyn entries as a new list
- configure whether non-list visible targets appear in gray and whether they are selectable when possible
- configure per-list current-target intake: Off, Hostile, or Attackable

## Commands

- `/xt` toggles the window.
- `/xt print` prints the current displayed list to chat.
- `/xt refresh` rescans immediately.
- `/xt togglemode` switches between Dyn and List mode out of combat.
- `/xt mode dyn` switches to Dyn mode.
- `/xt mode list` switches to List mode.
- `/xt client`, `/xt runtime`, or `/xt enhanced` prints the detected client/runtime flavor and selected UI backend.
- `/xt newlist [name]` creates and selects a new list.
- `/xt savelist [name]` saves the current Dyn display as a list.
- `/xt addlist [name]` adds a target name to the active list.
- `/xt intake off|hostile|attackable` changes Dyn-mode current-target intake.
- `/xt options` opens the Blizzard interface options panel.
- `/xt lock` and `/xt unlock` control window dragging/resizing.
- `/xt ref [name]`, `/xt unref [name]`, and `/xt lockname [name]` manage Dyn cache entries. `Ref` also unlocks locked entries by returning them to normal LRU priority.
- `/xt clear` clears cached entries except locked targets.
- `/xt clearall` unlocks and clears every cached entry.

## Uau335x / enhanced UI detection

XTargets no longer exposes a manual enhanced-UI compatibility checkbox. It detects the client runtime at load time and selects the backend automatically.

On a normal 3.3.5a client, or on a Uau335x client that does not report the `ui-state` feature, XTargets stays on the vanilla-safe backend. When Uau335x is present and reports `ui-state`, XTargets enables the enhanced/live UI backend.

The enhanced backend preserves the same Dyn/List model and target-index keybinds, but uses textless secure click overlays that can move over live visual rows through Uau335x `ui-state` support. It still does not rebind target macro text in combat.

## Important WotLK note

The 3.3.5a client does not expose a clean arbitrary nameplate unit token API to addons. In vanilla-safe mode, XTargets can update text and colors during combat, but it cannot safely create, move, hide, or rebind secure target buttons while combat lockdown is active.

For intended results, enable nameplates in-game with `V`.


## Version History

### 0.3.2 — Uau335x runtime detection

* Removed the manual **Patched enhanced UI** checkbox from Options.
* Removed the saved `enhancedUI` profile toggle from the active backend decision.
* Added automatic Uau335x runtime detection.
* XTargets now enables the enhanced/live backend only when Uau335x exists and reports the `ui-state` feature.
* Preserved vanilla-safe behavior for normal 3.3.5a clients and for Uau335x builds without `ui-state`.
* Added read-only client/runtime status reporting in Options > General.
* Changed `/xt enhanced` into a status command and added `/xt client` / `/xt runtime` aliases.

### 0.3.1 — First green smoke-test build

* Restored the right-click target context menu in patched enhanced mode.
* Fixed enhanced secure overlays so right-clicking a clickable row still exposes the target actions menu.
* Preserved the expected Ref / Unref / Lock behavior from TargetsList.
* Confirmed by smoke test as the first green baseline build.

### 0.3.0 — Initial production-style XTargets fork

* Forked the addon direction back onto the TargetsList feature model instead of the earlier experimental rewrite.
* Renamed addon state and commands for XTargets.
* Added `XTargetsDB` as the saved-variable namespace.
* Added `/xt`, `/xtarget`, `/xtargets`, and `/xlist` slash commands.
* Preserved the vanilla-safe TargetsList behavior as the default mode.
* Preserved Dyn mode and List mode semantics.
* Preserved cache/list-index target identity.
* Preserved keybinding behavior where target bindings refer to cached target slots, not visual row order.
* Added a new “Patched enhanced UI” option, defaulting to disabled.
* Added `/xt enhanced on` and `/xt enhanced off`.
* Added the first patched-client enhanced UI backend.
* Enhanced mode uses textless secure overlay buttons, one per cached target.
* Enhanced mode keeps target macro/action meaning prebound out of combat.
* Enhanced mode dynamically moves clickable overlays over live visual rows using patched layout/UI-state primitives.
* Enhanced mode does not use `SetAttribute` in combat.

### 0.2.0 — SetPoint-based enhanced prototype

* Replaced the earlier secure-button matrix with a one-button-per-cached-target design.
* Reduced the secure button count from `rows × targets` to `targets`.
* Added the intended patched-client model:

  * cached/live targets move their prebound secure button over the correct visual row;
  * cached/not-visible targets are disabled and hidden;
  * new uncached combat-visible targets remain visual-only until prepared out of combat.
* Required patched client support for:

  * `Show`
  * `Hide`
  * `Enable`
  * `Disable`
  * `ClearAllPoints`
  * `SetPoint`
* Confirmed the architecture was the correct performance direction after the 20×20 matrix proved too expensive.

### 0.1.5 — Final matrix-era experiment

* Continued the 4×4 secure matrix prototype.
* Kept visual rows separate from secure click cells.
* Attempted to avoid unsafe combat-time visual/layout operations.
* Still exposed the weakness of the matrix approach and the incomplete Show/Hide patching path.
* Helped identify that Show/Hide were double-gated in the client and required both wrapper-level and helper-level patching.

### 0.1.4 — Reduced secure matrix size

* Reduced the experimental secure matrix from 20 targets to 4 targets.
* This was done after testing showed that a 20×20 matrix, or 400 secure buttons, caused severe client slowdown.
* Established that the no-SetPoint matrix strategy was not viable for production-scale use.

### 0.1.3 — Combat-state refinement prototype

* Continued refining the experimental XTargets UI and target refresh behavior.
* Focused on stabilizing the visible target list and cache interaction.
* Served as an intermediate test build while investigating secure UI restrictions.

### 0.1.2 — Early usable XTargets prototype

* Produced the first more usable XTargets prototype after startup and refresh issues were reduced.
* Improved README/package structure.
* Continued experimenting with secure rows, visual rows, and prepared target cache behavior.

### 0.1.1 — Deferred startup / reduced rebuild prototype

* Deferred initialization until `PLAYER_LOGIN`.
* Reduced excessive rebuild behavior from the first prototype.
* Improved startup stability compared to 0.1.0.
* Confirmed that the basic visual target-list concept could work in game.

### 0.1.0 — Initial experimental prototype

* First XTargets prototype.
* Explored dynamic nameplate scanning and visual target-list rendering.
* Established the initial target cache and secure-button experiment direction.
* This version was too heavy and could hang or slow the client due to aggressive startup/rebuild behavior.



## Version history of the old TargetsList implementation (never published, here for historical reasons)

### 0.6.3

Locked entries now draw a stronger row-level gold underline so the lock marker remains visible in both Dyn and List mode.


### 0.6.2

- In List mode, only locked stale entries reserve target numbers.
- Unlocked stale list entries remain visible but no longer consume target order numbers.
- Target count suffixes are now omitted for single targets; `xN` appears only when `N > 1`.

### 0.6.1

Red/stale rows no longer block clicks. A missing nameplate is only visual state; prepared secure rows still fire their `/targetexact` macro.

### 0.6.0

Adds profile-backed keybindings inspired by BindPad: target-number bindings, Toggle Mode binding, per-list bindings, conflict warnings, and runtime secure `CLICK` bindings for target selection. The title menu now has a single `Toggle Mode` action.


### 0.5.1

Adds current-target intake. Dyn mode has a global Off/Hostile/Attackable intake setting, and List mode has the same setting per list. Hostile requires the current target to be attackable and red/unfriendly; Attackable accepts anything the player can attack.

### 0.5.0

Adds Dyn/List modes, predefined list management, manual list entries, gray non-list extras in List mode, and a mode label next to the target count.

### 0.4.9

The row context menu is back to Ref, Unref, and Lock only. Ref now covers the old Unlock behavior by clearing the locked state and setting the entry timestamp to the current tick.