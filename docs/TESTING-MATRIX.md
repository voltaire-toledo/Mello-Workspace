# Mello-Workspace 0.6 — Comprehensive Test Matrix & Automation Blueprint

This document catalogs every testable feature in `Mello-Workspace` and defines how to automate verification across **Windows Sandbox** (ephemeral clean-room runs) and **Hyper-V VMs** (reboot persistence, RDP/VM isolation, and audio/hardware tests).

---

## 1. Test Environments & Automation Strategy

| Environment | Best Used For | Automation Mechanism |
| :--- | :--- | :--- |
| **Windows Sandbox (`.wsb`)** | Clean-room first-run bootstrap, `settings.json` creation, UTF-8/Unicode round-trips, hotkey/hotstring firing, window exclusions, WebView2 dialog rendering, plugin toggles. | Generated `tests/sandbox/run-tests.wsb` mounts repo read-only + output folder read-write. `<LogonCommand>` runs `tests/sandbox/runner.ps1`, executes AHK v2 test scripts, and writes `test-results.json` + `test-results.md` to the host output folder. |
| **Hyper-V VM (Checkpointed)** | Persistence across reboots, startup registration, Office-key neutralization, RDP/VM console `#HotIf` isolation, multi-DPI scaling, real/virtual audio device switching (`SoundSwap`). | PowerShell Direct (`Invoke-Command -VMName ...`) reverts to a clean checkpoint, deploys the branch, runs Phase A -> reboots VM -> runs Phase B persistence assertions. |

---

## 2. Feature Test Matrix

### A. Core Lifecycle & Tray (`Mello-Workspace.ahk`, `lib/traymenu.ahk`)
| ID | Feature / Scenario | Expected Result | Target Env | Automatable |
| :--- | :--- | :--- | :--- | :--- |
| `CORE-01` | First-run launch | Splash screen displays and fades cleanly; no AHK `#Warn` errors; process stays resident. | Sandbox | Yes |
| `CORE-02` | `#SingleInstance Force` | Launching a second instance replaces/focuses cleanly without duplicate tray processes. | Sandbox | Yes |
| `CORE-03` | Startup sound toggle | Respects `general.disableStartupSound` in `settings.json`. | Sandbox / VM | Yes |
| `CORE-04` | Office key neutralization | Respects `general.neutralizeOfficeKey`; persists across reboot. | Hyper-V VM | Yes |
| `CORE-05` | Tray menu actions | `About`, `Settings`, `Suspend`, `Reload`, `Edit`, `Exit` all invoke cleanly; tray icon switches on Suspend/Resume. | Sandbox | Partial (UI) |

### B. Settings Store & UTF-8 JSON (`lib/json.ahk`, `lib/settings-store.ahk`)
| ID | Feature / Scenario | Expected Result | Target Env | Automatable |
| :--- | :--- | :--- | :--- | :--- |
| `CFG-01` | First-run bootstrap | Creates `%AppData%\Mello-Workspace\settings.json` with `schemaVersion: 1` and valid defaults. | Sandbox | Yes |
| `CFG-02` | Atomic save | Writes `.tmp` then replaces `settings.json`; no half-written files on save. | Sandbox | Yes |
| `CFG-03` | Corrupt JSON recovery | Malformed `settings.json` does not crash startup; falls back safely to defaults. | Sandbox | Yes |
| `CFG-04` | Unicode & special chars | Round-trip preserves **emojis** (`🚀`, `🎧`), **box-drawing/table chars** (`╭──╮`, `┌─┬─┐`), **Nerd Font PUA glyphs** (`\uE0A0`, `\uF015`), quotes, `=`, `;`, and multi-line strings. | Sandbox | Yes |
| `CFG-05` | Reboot persistence | Saved `settings.json` overrides load identically after VM reboot. | Hyper-V VM | Yes |

### C. Dynamic Action Registry & Hotkeys (`lib/action-registry.ahk`, `lib/hotkeys.ahk`, `lib/hk-mgmt.ahk`)
| ID | Feature / Scenario | Expected Result | Target Env | Automatable |
| :--- | :--- | :--- | :--- | :--- |
| `HK-01` | Default core hotkeys | Suspend-exempt hotkeys (`^!#s`, `^#!r`, `^!#e`, `^!#F1`, `^!#F2`, `^!#F3`, `^!#f`, `^#f`) register and fire. | Sandbox | Yes |
| `HK-02` | Suspend exemption | When suspended, exempt hotkeys still fire; non-exempt hotkeys do not. | Sandbox | Yes |
| `HK-03` | Live rebind (no reload) | Changing an action's keybind unregisters the old combo, registers the new combo immediately, and persists to `settings.json`. | Sandbox | Yes |
| `HK-04` | Disable / unbind action | Clearing a keybind disables the hotkey cleanly without error. | Sandbox | Yes |
| `HK-05` | TKL navigation keys | `RCtrl + Up/Down/Left/Right` sends `PgUp/PgDn/Home/End`. | Sandbox | Yes |
| `HK-06` | RDP / VM console `#HotIf` | Remote-aware hotkeys (`#f`, `#w`, `#s`, `RAlt+Arrows`) behave correctly inside `TscShellContainerClass` / `VMConnectWindowClass`. | Hyper-V VM | Yes |

### D. Hotstrings (`lib/hotstr.ahk`, `lib/action-registry.ahk`)
| ID | Feature / Scenario | Expected Result | Target Env | Automatable |
| :--- | :--- | :--- | :--- | :--- |
| `HS-01` | Built-in box/table hotstrings | `##sbox##`, `##stable##`, `:rbox`, `:insert-row` expand cleanly in a target editor (e.g. Notepad). | Sandbox | Yes |
| `HS-02` | Clipboard preservation | `PasteWith()` restores the user's prior clipboard contents after pasting. | Sandbox | Yes |
| `HS-03` | Custom Unicode hotstrings | User-defined hotstring expanding to emojis, box-drawing chars, or Nerd Font glyphs registers and expands accurately. | Sandbox | Yes |
| `HS-04` | Live edit & disable | Editing or disabling a hotstring takes effect immediately without script reload. | Sandbox | Yes |

### E. Window Management & Exclusions (`lib/win-mgmt.ahk`)
| ID | Feature / Scenario | Expected Result | Target Env | Automatable |
| :--- | :--- | :--- | :--- | :--- |
| `WIN-01` | `IsExcludedWindow()` guard | Excluded windows are never moved, resized, snapped, or focused by window-mgmt functions. | Sandbox | Yes |
| `WIN-02` | Snap & geometry operations | Standard test window (Notepad) snaps accurately to halves/quadrants/center and restores. | Sandbox | Yes |
| `WIN-03` | Multi-DPI / Virtual Desktops | Snap coordinates remain accurate at 125%/150% DPI; VDAhk desktop switching works cleanly. | Hyper-V VM | Partial |

### F. Chords, App Launchers & Cursor (`lib/triggrd.ahk`, `lib/apps.ahk`, `lib/apps-hk.ahk`, `lib/mcursor.ahk`)
| ID | Feature / Scenario | Expected Result | Target Env | Automatable |
| :--- | :--- | :--- | :--- | :--- |
| `APP-01` | Chord activation & cancel | Chord leader enters chord state, executes target action, or cancels cleanly on `Esc`/timeout. | Sandbox | Yes |
| `APP-02` | App launch / focus | Configured app hotkeys launch or focus the target application. | Sandbox | Yes |

### G. WebView2 Dialogs — 0.6 (`lib/dlg-about.ahk`, `lib/dlg-settings.ahk`)
| ID | Feature / Scenario | Expected Result | Target Env | Automatable |
| :--- | :--- | :--- | :--- | :--- |
| `UI-01` | About dialog launch | Opens `Mello Workspace · About` with forest-green title bar, cream canvas, sans-serif fonts, live Version/RAM/Uptime/AHK version. | Sandbox | Yes (smoke) |
| `UI-02` | Settings dialog launch | Opens `Mello Workspace · Settings` with all tabs (`MelloWS`, `Hotkeys`, `Hotstrings`, `Window Management`, `Chords`, `Plugins`, `System Info`). | Sandbox | Yes (smoke) |
| `UI-03` | Settings <-> AHK JSON bridge | Editing a hotkey, hotstring, or plugin toggle in WebView2 and clicking **Save** updates `settings.json` and live AHK state. | Sandbox | Yes |
| `UI-04` | Dialog close cleanup | Closing About/Settings stops any live refresh timers and releases focus cleanly. | Sandbox | Yes |

### H. Plugins (`plugins/QuickNoteMD`, `plugins/SoundSwap`)
| ID | Feature / Scenario | Expected Result | Target Env | Automatable |
| :--- | :--- | :--- | :--- | :--- |
| `PLG-01` | `QuickNoteMD` toggle & edit | `Win+Alt+M` shows/hides window; `Alt+V` toggles Edit/View; note persists to `note.md`. | Sandbox | Yes |
| `PLG-02` | `QuickNoteMD` live config | Disabling or rebinding toggle hotkey from Settings applies immediately. | Sandbox | Yes |
| `PLG-03` | `SoundSwap` device listing | Enumerates input/output devices without crashing even when no physical mic is present. | Sandbox / VM | Yes |
| `PLG-04` | `SoundSwap` switching | Clicking a device or firing `Win+Alt+F11` / `Win+Alt+F12` switches default audio device. | Hyper-V VM | Yes |

---

## 3. Recommended Automation Sequence (Next Phase)
1. **Unit-level AHK v2 test runner (`tests/test-unit.ahk`)** — runs headless in <2s on host or Sandbox, testing `lib/json.ahk`, `lib/settings-store.ahk`, and `lib/action-registry.ahk` (including UTF-8 emoji/table/Nerd Font round-trips).
2. **Windows Sandbox harness (`tests/sandbox/run-tests.wsb` + `runner.ps1`)** — launches `Mello-Workspace.ahk` in a clean Sandbox, runs `test-unit.ahk` + live Notepad hotstring/window-snap integration tests, and exports a pass/fail summary back to the host.
3. **Hyper-V persistence script (`tests/hyperv/test-reboot.ps1`)** — uses PowerShell Direct against a checkpointed VM to verify `settings.json` and Office-key persistence across a reboot.
