# XShowcase

XShowcase is a dependency-free WotLK 3.3.5a addon for demonstrating and validating Uau335x addon-facing APIs.

It has two deliberately separate modes:

- **Tests** are automated in-client checks. They produce pass/fail/skip results and a copyable text report.
- **Showcases** are GUI-driven manual demonstrations. They are intended for manual anti-regression passes when validating presentation/UI behavior that cannot be fully proven by addon code alone.

## Commands

- `/xshowcase`, `/xshow`, or `/xsc` toggles the main window.
- `/xshowcase run` runs every registered test and opens a copyable report popup.
- `/xshowcase suite runtime` runs the Runtime API suite.
- `/xshowcase suite features` runs the feature advertisement suite.
- `/xshowcase suite ui-state` runs the ui-state suite.
- `/xshowcase test runtime.detect` runs one specific test id.
- `/xshowcase runtime` opens the runtime showcase.
- `/xshowcase uistate` opens the ui-state manual showcase.
- `/xshowcase copy` opens a copyable report for the last run.

## Test report model

Results are intentionally plain text and AI-friendly:

```text
XShowcase Report
Runtime loaded: yes
Client type: wow-335a-12340
Uau335x version: 0.1.0-dev
Feature mask: 0x00000003
Features: loader,ui-state
Summary: 9 total, 9 pass, 0 fail, 0 skip

[PASS] runtime :: runtime.detect - Runtime detection completed.
```

`SKIP` is normal on vanilla clients or when a Uau335x build does not advertise a feature. `FAIL` means the runtime claimed something exists but the exposed behavior or metadata disagreed.

## Initial suites

### Runtime API

Checks that runtime detection works, the Uau335x sentinel is coherent, version information is exposed, and the client type is identifiable.

### Feature advertisement

Checks feature mask/text exposure and basic feature consistency, including `ui-state` mask/global agreement.

### UI-state

Runs safe automated smoke tests around out-of-combat frame state calls and secure-button preparation. Combat-time presentation behavior is intentionally handled by the manual showcase.

## Initial showcases

### Runtime API showcase

Displays client flavor, Uau335x version, feature mask, and feature names in the main window.

### UI-state manual showcase

Opens a small draggable probe frame with Show/Hide/Enable/Disable/Repoint controls. This is for manual validation of Uau335x `ui-state` behavior in sandbox scenarios.

## Version History

### 0.1.0 — Initial scaffold

- Added dependency-free native FrameXML GUI.
- Added automated test harness with full-suite, per-suite, and individual-test execution.
- Added copyable report popup for AI-friendly result sharing.
- Added runtime API tests.
- Added feature advertisement tests.
- Added ui-state smoke tests.
- Added runtime and ui-state manual showcases.
