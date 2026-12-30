#Requires AutoHotkey v2.0
; ╭════════════════════════════════════════════════════════════════════════════════════════╮
; ║  HOTKEYS.AHK                                                                           ║
; ║  Core, mandatory hotkeys that are usually exempt from suspend                          ║
; ╰════════════════════════════════════════════════════════════════════════════════════════╯

; Use Hotkey() with function objects so the Send runs when the hotkey fires.
; Create named function-object handlers first (some AHK versions/parsers
; reject inline anonymous lambdas passed directly to Hotkey()).
sendPgUpKey := () => Send("{Blind>^}{PgUp}")
sendPgDnKey := () => Send("{Blind>^}{PgDn}")
sendHomeKey := () => Send("{Blind>^}{Home}")
sendEndKey := () => Send("{Blind>^}{End}")

; ╭────────────────────────────────────────────────────────────────────────────────────────────╮
; │  Core Hotkeys - Always Exempt from SUSPEND (Dynamic Action Registry)                       │
; ╰────────────────────────────────────────────────────────────────────────────────────────────╯
CoreActionSuspend(*) {
  Suspend (-1)
  if (A_IsSuspended = true) {
    TraySetIcon trayico_suspend
    TraySetIcon , , true
  } else {
    TraySetIcon trayico_default
    TraySetIcon , , true
  }
}

CoreActionReload(*) {
  if WinActive
    ReloadAndReturn
}

CoreActionEdit(*) {
  EditAndReturn
}

CoreActionAbout(*) {
  ShowAboutDialog()
}

CoreActionSettings(*) {
  ShowSettingsDialog()
}

CoreActionAhkHelp(*) {
  ShowHelp
}

CoreActionAhkSpy(*) {
  ShowAHKSpy()
}

CoreActionSleep(*) {
  Run "rundll32.exe powrprof.dll,SetSuspendState 0,1,0"
}

CoreActionOpenScriptDir(*) {
  Run "explorer.exe " A_ScriptDir
}

CoreActionOpenDocuments(*) {
  Run "explorer.exe " A_MyDocuments
}

CoreActionMuteAllMics(*) {
  if IsSet(SWAP_ToggleMuteAllMics)
    SWAP_ToggleMuteAllMics()
}

ActionRegistryRegister("core.suspend", "Suspend / Resume Mello-Workspace", "Core", "^!#s", CoreActionSuspend, { suspendExempt: true, editable: false })
ActionRegistryRegister("core.reload", "Reload Mello-Workspace", "Core", "^#!r", CoreActionReload, { suspendExempt: true, editable: false })
ActionRegistryRegister("core.edit", "Edit Mello-Workspace Script", "Core", "^!#e", CoreActionEdit, { suspendExempt: true })
ActionRegistryRegister("core.about", "Open About Dialog", "Core", "^!#F1", CoreActionAbout, { suspendExempt: true, editable: false })
ActionRegistryRegister("core.settings", "Open Settings Dialog", "Core", "^!#,", CoreActionSettings, { suspendExempt: true, editable: false })
ActionRegistryRegister("core.ahk_help", "Open AutoHotkey Help File", "Core", "^!#F2", CoreActionAhkHelp, { suspendExempt: true })
ActionRegistryRegister("core.ahk_spy", "Open AutoHotkey Window Spy", "Core", "^!#F3", CoreActionAhkSpy, { suspendExempt: true })
ActionRegistryRegister("core.sleep", "Put System to Sleep", "Core", "^!#F12", CoreActionSleep, { suspendExempt: true })
ActionRegistryRegister("core.open_script_dir", "Open Script Folder", "Core", "^!#f", CoreActionOpenScriptDir, { suspendExempt: true })
ActionRegistryRegister("core.open_documents", "Open Documents Folder", "Core", "^#f", CoreActionOpenDocuments, { suspendExempt: true })
ActionRegistryRegister("system.theme", "Toggle Light/Dark Mode for Windows", "System", "^!#t", (*) => ToggleTheme())
ActionRegistryRegister("system.taskbar", "Toggle Taskbar Auto-hide", "System", "^!#b", (*) => ToggleTaskbar())
ActionRegistryRegister("system.desktop_icons", "Toggle Desktop Icons", "System", "^!#d", (*) => ToggleDesktopIcons())
ActionRegistryRegister("audio.mute_all_mics", "Mute / Unmute All Microphones", "Audio", "^!+m", CoreActionMuteAllMics)

; ╭────────────────────────────────────────────────────────────────────────────────────────────╮
; │ Hotkey declarations; these are not exempt from suspend                                     │
; ╰────────────────────────────────────────────────────────────────────────────────────────────╯
; For local use of standard TKL keyboard without dedicated PgUp, PgDn, Home, End keys
~RCtrl & Up:: Send("{Blind>^}{PgUp}")
~RCtrl & Down:: Send("{Blind>^}{PgDn}")
~RCtrl & Left:: Send("{Blind^}{Home}")
~RCtrl & Right:: Send("{Blind^}{End}")

#f:: {
  if IsRemoteSession() {
    ; Cmd+F -> Ctrl+F (Find)
    Send "^f"
  } else {
    ; Win+F (Windows Feedback) =Replace=> Open User's Home Folder
    Run "explorer.exe ~"
  } }

#l:: Send "^l"   ; Cmd+L -> Ctrl+L (Focus address bar) **NOT WORKING**

#w:: {
  if IsRemoteSession() {
    Send "^w"         ; Cmd+W -> Ctrl+W (Close tab/window)
  } }

#s:: {
  if IsRemoteSession() {
    Send "^s"
  } }


; ╭────────────────────────────────────────────────────────────────────────────────────────────╮
; │ Hotkeys that are disabled when a Remote Desktop session or Virtual Machine console is active │
; ╰────────────────────────────────────────────────────────────────────────────────────────────╯
#HotIf (WinActive("ahk_class TscShellContainerClass")) or (WinActive("ahk_class VMConnectWindowClass"))
; ╭──────────────────────────────────────────────────────────────────────────────────────────╮
; │ NOTE: The #HotIf Condition is designed to prevent layers of keyboard shortcuts in virtual  │
; │       desktop overlays, e.g. RDP Sessions, VM Console overlays, etc.                       │
; ╰──────────────────────────────────────────────────────────────────────────────────────────╯
; For use when using a Mac keyboard to control a remote Windows machine
~RAlt & Up:: Send "{Blind>!}{PgUp}"
~RAlt & Down:: Send "{Blind>!}{PgDn}"
~RAlt & Left:: Send "{Blind>!}{Home}"
~RAlt & Right:: Send "{Blind>!}{End}"
~RAlt & Backspace:: Send "{Blind>!}{Del}"


; ╭─────────────────────────────────────────────────────────────────────────╮
; │ Common MacOS Keyboard typos in RDP session                              │
; ╰─────────────────────────────────────────────────────────────────────────╯
; Remap common MacOS keyboard shortcuts to their Windows equivalents
; when in a Remote Desktop session.
#+p:: Send "^+p"  ; Cmd+Shift+P -> Ctrl+Shift+P (Command Palette)
#i:: Send "^i"    ; Cmd+I -> Ctrl+I (Italic)
#b:: Send "^b"    ; Cmd+B -> Ctrl+B (Bold)
#y:: Send "^y"    ; Cmd+Y -> Ctrl+Y (Redo)
; #c:: Send "^c"    ; Cmd+C -> Ctrl+C (Copy)
; #v:: Send "^v"    ; Cmd+V -> Ctrl+V (Paste)
; #x:: Send "^x"    ; Cmd+X -> Ctrl+X (Cut)
; #a:: Send "^a"    ; Cmd+A -> Ctrl+A (Select All)
; #z:: Send "^z"    ; Cmd+Z -> Ctrl+Z (Undo)

#HotIf ; Turn off context sensitivity
; ╭────────────────────────────────────────────────────────────────────────────────────────────╮
; │ Neutralize Office 365 Chords (Ctrl+Alt+Shift+Win + Key)                                   │
; │ Neutralizes PowerPoint (P), Word (W), Excel (X), Outlook (O), Teams (T), etc.              │
; ╰────────────────────────────────────────────────────────────────────────────────────────────╯
#HotIf (IsSet(IsOfficeKeyNeutralized) && IsOfficeKeyNeutralized)
*#^!p::return   ; PowerPoint
*#^!w::return   ; Word
*#^!x::return   ; Excel
*#^!o::return   ; Outlook
*#^!t::return   ; Teams
*#^!l::return   ; LinkedIn
*#^!y::return   ; Yammer
*#^!n::return   ; OneNote
*#^!d::return   ; OneDrive
#HotIf

; ╭────────────────────────────────────────────────────────────────────────────────────────────╮
; │ Disable Copilot Win+C Shortcut                                                             │
; ╰────────────────────────────────────────────────────────────────────────────────────────────╯
#HotIf (IsSet(IsCopilotWinCDisabled) && IsCopilotWinCDisabled)
#c::return
#HotIf
