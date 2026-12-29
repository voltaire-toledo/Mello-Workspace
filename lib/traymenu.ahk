#Requires AutoHotkey v2.0

; ╭════════════════════════════════════════════════════════════════════════════════════════════════════════════════─╮
; ║  _TrayMenu.AHK                                                                                                  ║
; ║    - Manages most things related to the tray menu's appearance and behavior.                                    ║
; ╰═════════════════════════════════════════════════════════════════════════════════════════════════════════════════╯

; ╭───────────╮
; │ VARIABLES │
; ╰───────────╯
; Use A_TrayMenu directly (no need for custom menu object)

; Notification Tray Icons
trayico_default := icons_path . thisapp_shortname . ".ico"
trayico_osxkeybd := icons_path . thisapp_shortname . "-AK.ico"
trayico_rdsh := icons_path . thisapp_shortname . "-RDP.ico"
trayico_rdsh_osxkeybd := icons_path . thisapp_shortname . "-RAK.ico"
trayico_suspend := icons_path . thisapp_shortname . "-paused.ico"

; Menu Items
trayitem_app_ref := "About " . thisapp_name
trayitem_app_ref_ico := trayico_default
trayitem_settings := "&Settings..."
trayitem_settings_ico := icons_path . "menu\settings-mello.ico"
trayitem_reload := "&Reload"
trayitem_reload_ico := icons_path . "menu\reload-green.ico"
trayitem_debug := "AutoHotkey Native Tools"
trayitem_debug_ico := icons_path . "menu\autohotkey.ico"
trayitem_ahkhelp := "AutoHotkey Help"
trayitem_ahkhelp_ico := icons_path . "menu\help.ico"
trayitem_windowspy := "AutoHotkey WindowSpy"
trayitem_windowspy_ico := icons_path . "menu\spy.ico"
trayitem_exit := "E&xit " . thisapp_name
trayitem_exit_ico := icons_path . "menu\exit.ico"
trayitem_edit := "E&dit Script"
trayitem_edit_ico := icons_path . "menu\edit-script.ico"
trayitem_options_ico := icons_path . "menu\options-dots.ico"
trayitem_quicknote_ico := icons_path . "menu\quicknote-list.ico"
trayitem_soundswap_ico := icons_path . "menu\soundswap-note.ico"
trayitem_cursor_cycle_ico := icons_path . "menu\cursor-cycle.ico"
trayitem_runatstartup := "Launch at Startup"
trayitem_usingmackeybd := "Using Mac Keyboard Layout"
trayitem_disablestartupsound := "Disable Startup Sound"
trayitem_neutralizeofficekey := "Disable MS-Office HyperKey Hijack"
trayitem_disablecopilotwinc := "Disable Copilot Win+C Shortcut"
trayitem_openappdir := "Open script &folder"
trayitem_openappdir_ico := icons_path . "menu\folder.ico"
traymenu_icon_checked := icons_path . "menu\checked.ico"
traymenu_icon_unchecked := icons_path . "menu\unchecked.ico"

; Hover tooltips for menu items (shown via WM_MENUSELECT)
global MWS_TrayMenuTips := Map(
  "About " . thisapp_name, "CTRL + ⊞ + ALT + F1",
  "Settings...", "CTRL + ⊞ + ALT + ,",
  "Reload", "CTRL + ⊞ + ALT + R",
  "Open script folder", "CTRL + ⊞ + ALT + F",
  "Edit Script", "CTRL + ⊞ + ALT + E",
  "AutoHotkey WindowSpy", "CTRL + ⊞ + ALT + F3",
  "AutoHotkey Help", "CTRL + ⊞ + ALT + F2",
  "Increase Mouse Cursor Size", "CTRL + ⊞ + ]",
  "Decrease Mouse Cursor Size", "CTRL + ⊞ + [",
  "QuickNote MD", "⊞ + ALT + M"
)

try {
  RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Run", "Mello-Ops")
  trayitem_runatstartup_ico := traymenu_icon_checked
} catch {
  trayitem_runatstartup_ico := traymenu_icon_unchecked
}

trayitem_disablestartupsound_ico := IsStartupSoundDisabled ? traymenu_icon_checked : traymenu_icon_unchecked
trayitem_usingmackeybd_ico := IsMacKeyboard ? traymenu_icon_checked : traymenu_icon_unchecked
trayitem_neutralizeofficekey_ico := IsOfficeKeyNeutralized ? traymenu_icon_checked : traymenu_icon_unchecked
trayitem_disablecopilotwinc_ico := IsCopilotWinCDisabled ? traymenu_icon_checked : traymenu_icon_unchecked

; ╭───────────────────────────────────────────────────────────────────╮
; │  Helper: SetMenuIcon                                             │
; ╰───────────────────────────────────────────────────────────────────╯
SetMenuIcon(menuObj, itemName, iconSpec) {
  if !IsObject(menuObj)
    return
  if (iconSpec = "")
    return
  ; If iconSpec is numeric string like "-206" or plain number, use A_AhkPath resource
  if (IsNumber(iconSpec) || RegExMatch(iconSpec, "^\s*-?\d+\s*$")) {
    menuObj.SetIcon(itemName, A_AhkPath, iconSpec + 0, 24)
    return
  }
  ; If iconSpec like "res:<num>"
  if RegExMatch(iconSpec, "^\s*res\s*:\s*(-?\d+)\s*$", &m)
    menuObj.SetIcon(itemName, A_AhkPath, m[1] + 0, 24)
  else
    menuObj.SetIcon(itemName, iconSpec, , 24)
}

; ╭───────────────────────────────────────────────────────────────────╮
; │  Build the Tray menu (using A_TrayMenu directly)                  │
; ╰───────────────────────────────────────────────────────────────────╯

TrayShortcutLabel(label, actionId) {
  global MWS_ActiveBindings
  if !MWS_ActiveBindings.Has(actionId)
    return label
  return TrayShortcutText(label, MWS_ActiveBindings[actionId].key)
}

TrayShortcutText(label, key) {
  if (key = "")
    return label
  modifiers := ""
  if InStr(key, "^")
    modifiers .= "Ctrl + "
  if InStr(key, "#")
    modifiers .= "Win + "
  if InStr(key, "!")
    modifiers .= "Alt + "
  if InStr(key, "+")
    modifiers .= "Shift + "
  keyName := RegExReplace(key, "[\^#!+~*$<>]")
  return keyName = "" ? label : label "`t" modifiers StrUpper(keyName)
}

UpdateTrayMenu() {
  ; First, delete all default items
  A_TrayMenu.Delete()

  ; Main items
  A_TrayMenu.Add(TrayShortcutLabel(trayitem_app_ref, "core.about"), ShowAboutDialog)
  SetMenuIcon(A_TrayMenu, TrayShortcutLabel(trayitem_app_ref, "core.about"), trayitem_app_ref_ico)

  A_TrayMenu.Add(TrayShortcutLabel(trayitem_settings, "core.settings"), ShowSettingsDialog)
  SetMenuIcon(A_TrayMenu, TrayShortcutLabel(trayitem_settings, "core.settings"), trayitem_settings_ico)

  A_TrayMenu.Add() ; separator

  A_TrayMenu.Add(trayitem_runatstartup, ToggleRunAtStartup)
  SetMenuIcon(A_TrayMenu, trayitem_runatstartup, trayitem_runatstartup_ico)

  A_TrayMenu.Add(trayitem_usingmackeybd, ToggleMacKeyboard)
  SetMenuIcon(A_TrayMenu, trayitem_usingmackeybd, trayitem_usingmackeybd_ico)

  A_TrayMenu.Add(trayitem_disablestartupsound, ToggleDisableStartupSound)
  SetMenuIcon(A_TrayMenu, trayitem_disablestartupsound, trayitem_disablestartupsound_ico)

  A_TrayMenu.Add(trayitem_neutralizeofficekey, ToggleNeutralizeOfficeKey)
  SetMenuIcon(A_TrayMenu, trayitem_neutralizeofficekey, trayitem_neutralizeofficekey_ico)

  A_TrayMenu.Add(trayitem_disablecopilotwinc, ToggleDisableCopilotWinC)
  SetMenuIcon(A_TrayMenu, trayitem_disablecopilotwinc, trayitem_disablecopilotwinc_ico)

  A_TrayMenu.Add() ; separator


  ; Options submenu
  OptionsMenu := Menu()
  A_TrayMenu.Add("Options", OptionsMenu)
  SetMenuIcon(A_TrayMenu, "Options", trayitem_options_ico)

  OptionsMenu.Add("Cycle Mouse Cursor Size`tCtrl + Win + Alt + ]", IncreaseCursorSize)
  SetMenuIcon(OptionsMenu, "Cycle Mouse Cursor Size`tCtrl + Win + Alt + ]", trayitem_cursor_cycle_ico)

  OptionsMenu.Add("Toggle Light/Dark Theme`tCtrl + Win + Alt + T", ToggleTheme)
  SetMenuIcon(OptionsMenu, "Toggle Light/Dark Theme`tCtrl + Win + Alt + T", icons_path . "menu\theme.ico")
  OptionsMenu.Add("Toggle Show/Auto-Hide Taskbar`tCtrl + Win + Alt + B", ToggleTaskbar)
  SetMenuIcon(OptionsMenu, "Toggle Show/Auto-Hide Taskbar`tCtrl + Win + Alt + B", icons_path . "menu\taskbar.ico")
  OptionsMenu.Add("Toggle Show/Hide Desktop Icons`tCtrl + Win + Alt + D", ToggleDesktopIcons)
  SetMenuIcon(OptionsMenu, "Toggle Show/Hide Desktop Icons`tCtrl + Win + Alt + D", icons_path . "menu\desktop.ico")

  A_TrayMenu.Add() ; separator

  ; Plugins section — directly in the main tray menu, strictly for launching/invoking plugins.
  ; Plugin settings live in the main Settings dialog.
  hasPlugins := false
  if IsSet(QNMD_Toggle) {
    A_TrayMenu.Add(TrayShortcutText("QuickNote MD", QNMD_Enabled ? QNMD_HotkeyToggle : ""), QNMD_Toggle)
    SetMenuIcon(A_TrayMenu, TrayShortcutText("QuickNote MD", QNMD_Enabled ? QNMD_HotkeyToggle : ""), trayitem_quicknote_ico)
    hasPlugins := true
  }
  if IsSet(SWAP_BuildDeviceMenu) {
    SWAP_BuildDeviceMenu(A_TrayMenu, false)
    SetMenuIcon(A_TrayMenu, "SoundSwap", trayitem_soundswap_ico)
    hasPlugins := true
  }
  if hasPlugins
    A_TrayMenu.Add() ; separator

  ; Script-related actions promoted directly into the main tray menu
  A_TrayMenu.Add(TrayShortcutLabel(trayitem_reload, "core.reload"), ReloadAndReturn)
  SetMenuIcon(A_TrayMenu, TrayShortcutLabel(trayitem_reload, "core.reload"), trayitem_reload_ico)
  A_TrayMenu.Add(TrayShortcutLabel(trayitem_openappdir, "core.open_script_dir"), OpenScriptDir)
  SetMenuIcon(A_TrayMenu, TrayShortcutLabel(trayitem_openappdir, "core.open_script_dir"), trayitem_openappdir_ico)
  A_TrayMenu.Add(TrayShortcutLabel(trayitem_edit, "core.edit"), EditAndReturn)
  SetMenuIcon(A_TrayMenu, TrayShortcutLabel(trayitem_edit, "core.edit"), trayitem_edit_ico)
  A_TrayMenu.Add() ; separator

  ; AutoHotkey Native Tools submenu
  AhkNativeMenu := Menu()
  A_TrayMenu.Add(trayitem_debug, AhkNativeMenu)
  SetMenuIcon(A_TrayMenu, trayitem_debug, trayitem_debug_ico)
  AhkNativeMenu.Add(TrayShortcutLabel(trayitem_windowspy, "core.ahk_spy"), ShowAHKSpy)
  SetMenuIcon(AhkNativeMenu, TrayShortcutLabel(trayitem_windowspy, "core.ahk_spy"), trayitem_windowspy_ico)
  AhkNativeMenu.Add(TrayShortcutLabel(trayitem_ahkhelp, "core.ahk_help"), ShowHelp)
  SetMenuIcon(AhkNativeMenu, TrayShortcutLabel(trayitem_ahkhelp, "core.ahk_help"), trayitem_ahkhelp_ico)
  AhkNativeMenu.Add("Key & Mouse Button History", ShowListLines)
  SetMenuIcon(AhkNativeMenu, "Key & Mouse Button History", trayitem_debug_ico)
  AhkNativeMenu.Add("ListHotKeys", ListSimpleHotkeys)
  SetMenuIcon(AhkNativeMenu, "ListHotKeys", trayitem_edit_ico)
  A_TrayMenu.Add() ; separator

  A_TrayMenu.Add(trayitem_exit, EndScript)
  SetMenuIcon(A_TrayMenu, trayitem_exit, trayitem_exit_ico)

  ; Set default action (double-click) to show help
  A_TrayMenu.Default := TrayShortcutLabel(trayitem_app_ref, "core.about")
}

; --- Existing helper functions kept intact ---
IsRunAtStartupEnabled() {
  regKey := "HKCU\Software\Microsoft\Windows\CurrentVersion\Run"
  regVal := "Mello-Ops"
  try {
    RegRead(regKey, regVal)
    return true
  } catch {
    return false
  }
}

SetRunAtStartup(enabled) {
  global trayitem_runatstartup, trayitem_runatstartup_ico, traymenu_icon_checked, traymenu_icon_unchecked
  regKey := "HKCU\Software\Microsoft\Windows\CurrentVersion\Run"
  regVal := "Mello-Ops"
  if (!enabled) {
    try RegDelete(regKey, regVal)
    trayitem_runatstartup_ico := traymenu_icon_unchecked
  } else {
    ; Use Mello-Workspace.exe if it exists, otherwise fall back to the currently running executable
    mwsExePath := A_ScriptDir . "\Mello-Workspace.exe"
    exePath := FileExist(mwsExePath) ? mwsExePath : A_AhkPath
    RegWrite('"' . exePath . '" "' . A_ScriptFullPath . '"', "REG_SZ", regKey, regVal)
    trayitem_runatstartup_ico := traymenu_icon_checked
  }
  try SetMenuIcon(A_TrayMenu, trayitem_runatstartup, trayitem_runatstartup_ico)
}

ToggleRunAtStartup(*) {
  SetRunAtStartup(!IsRunAtStartupEnabled())
}

ToggleMacKeyboard(*) {
  global IsMacKeyboard, trayitem_usingmackeybd_ico
  IsMacKeyboard := !IsMacKeyboard
  trayitem_usingmackeybd_ico := IsMacKeyboard ? traymenu_icon_checked : traymenu_icon_unchecked
  SetMenuIcon(A_TrayMenu, trayitem_usingmackeybd, trayitem_usingmackeybd_ico)
  SetNotificationIcon(IsRemoteSession(), IsMacKeyboard)
}

ToggleDisableStartupSound(*) {
  global IsStartupSoundDisabled, StartupSound, sound_file_startrun, sounds_path, trayitem_disablestartupsound_ico
  regKey := "HKCU\Software\Mello-Workspace"
  regVal := "DisableStartupSound"
  IsStartupSoundDisabled := !IsStartupSoundDisabled
  StartupSound := IsStartupSoundDisabled ? "none" : "synth_swell.wav"
  sound_file_startrun := IsStartupSoundDisabled ? "" : (sounds_path . StartupSound)
  try {
    RegWrite(IsStartupSoundDisabled ? 1 : 0, "REG_DWORD", regKey, regVal)
    RegWrite(StartupSound, "REG_SZ", regKey, "StartupSound")
  } catch {
    ; Fallback if registry write fails
  }
  trayitem_disablestartupsound_ico := IsStartupSoundDisabled ? traymenu_icon_checked : traymenu_icon_unchecked
  SetMenuIcon(A_TrayMenu, trayitem_disablestartupsound, trayitem_disablestartupsound_ico)
}

ToggleNeutralizeOfficeKey(*) {
  global IsOfficeKeyNeutralized, trayitem_neutralizeofficekey_ico
  regKey := "HKCU\Software\Mello-Workspace"
  regVal := "NeutralizeOfficeKey"
  IsOfficeKeyNeutralized := !IsOfficeKeyNeutralized
  try {
    RegWrite(IsOfficeKeyNeutralized ? 1 : 0, "REG_DWORD", regKey, regVal)
  } catch {
  }
  ApplyOfficeKeyNeutralization(IsOfficeKeyNeutralized)
  trayitem_neutralizeofficekey_ico := IsOfficeKeyNeutralized ? traymenu_icon_checked : traymenu_icon_unchecked
  SetMenuIcon(A_TrayMenu, trayitem_neutralizeofficekey, trayitem_neutralizeofficekey_ico)
}

ToggleDisableCopilotWinC(*) {
  global IsCopilotWinCDisabled, trayitem_disablecopilotwinc_ico
  regKey := "HKCU\Software\Mello-Workspace"
  regVal := "DisableCopilotWinC"
  IsCopilotWinCDisabled := !IsCopilotWinCDisabled
  try {
    RegWrite(IsCopilotWinCDisabled ? 1 : 0, "REG_DWORD", regKey, regVal)
  } catch {
  }
  trayitem_disablecopilotwinc_ico := IsCopilotWinCDisabled ? traymenu_icon_checked : traymenu_icon_unchecked
  SetMenuIcon(A_TrayMenu, trayitem_disablecopilotwinc, trayitem_disablecopilotwinc_ico)
}

ApplyOfficeKeyNeutralization(enable) {
  cmdKey := "HKCU\Software\Classes\ms-officeapp\Shell\Open\Command"
  try {
    if (enable) {
      ; Use rundll32 as a silent no-op executable. A blank string ("") causes Windows
      ; shell to fall back to launching File Explorer on Windows 11.
      RegWrite("rundll32", "REG_SZ", cmdKey)
    } else {
      RegDeleteKey(cmdKey)
      try RegDeleteKey("HKCU\Software\Classes\ms-officeapp\Shell\Open")
      try RegDeleteKey("HKCU\Software\Classes\ms-officeapp\Shell")
      try RegDeleteKey("HKCU\Software\Classes\ms-officeapp")
    }
  } catch {
  }
}

ShowListLines(*) {
  ListLines
}
ListSimpleHotkeys(*) {
  ListHotkeys
}
OpenScriptDir(*) {
  Run A_ScriptDir
}

ShowHelp(*) {
  chmPath := A_AhkPath . "\..\ahkbin\AutoHotkey.chm"
  if FileExist(chmPath) {
    Run chmPath
    return
  }

  if FileExist(A_ProgramFiles "\AutoHotkey\AutoHotkey.chm")
    chmPath := A_ProgramFiles "\AutoHotkey\AutoHotkey.chm"
  else {
    MsgBox "Could not find the AutoHotkey folder."
    return
  }
}

ShowAHKSpy(*) {
  ; Search for WindowSpy.ahk in the current directory or the ahkbin subfolder
  spyScriptName := "\WindowSpy.ahk"

  ; spyPath is an array of potential paths to check for WindowSpy.ahk
  spyPath := [
    A_AhkPath "\..\ahkbin" spyScriptName,
    A_ScriptDir "\..\ahkbin" spyScriptName,
    A_AhkPath "\.." spyScriptName,
    A_ScriptDir spyScriptName
  ]
  for path in spyPath {
    if FileExist(path) {
      Run spyPath[A_Index]
      break
    }
  }

}

SetNotificationIcon(isRDSH := false, isOSXKeybd := false)
{
  ; ╭───────────────────────────────────────────────────────────────────────────────╮
  ; │ SetNotificationIcon(isRDSH, isOSXKeybd)                                       │
  ; │   - isRDSH [opt, bool, default=false]: Is running in RDP/Remote Session       │
  ; │   - isOSXKeybd [opt, bool, default=false]: Using Mac keybd to control Windows │
  ; ├───────────────────────────────────────────────────────────────────────────────┤
  ; │ Return Value:  Path to current ICO file                                       │
  ; ╰───────────────────────────────────────────────────────────────────────────────╯
  static hIconSmall := 0, hIconBig := 0
  if A_IsSuspended {
    current_tray_icon := trayico_suspend
  } else if (isRDSH && isOSXKeybd) {
    current_tray_icon := trayico_rdsh_osxkeybd
  } else if (isRDSH && !isOSXKeybd) {
    current_tray_icon := trayico_rdsh
  } else if (!isRDSH && isOSXKeybd) {
    current_tray_icon := trayico_osxkeybd
  } else {
    current_tray_icon := trayico_default
  }
  TraySetIcon(current_tray_icon, 1, true)
  ; Also update A_ScriptHwnd's Win32 window icons (WM_SETICON) so alternative docks
  ; that query WM_GETICON on the tray owner window see the custom icon too.
  try {
    newSmall := DllCall("user32\LoadImageW", "Ptr", 0, "Str", current_tray_icon, "UInt", 1, "Int", 16, "Int", 16, "UInt", 0x0010, "Ptr")
    newBig := DllCall("user32\LoadImageW", "Ptr", 0, "Str", current_tray_icon, "UInt", 1, "Int", 32, "Int", 32, "UInt", 0x0010, "Ptr")
    if (newSmall) {
      SendMessage(0x0080, 0, newSmall, A_ScriptHwnd) ; WM_SETICON, ICON_SMALL
      if (hIconSmall)
        DllCall("user32\DestroyIcon", "Ptr", hIconSmall)
      hIconSmall := newSmall
    }
    if (newBig) {
      SendMessage(0x0080, 1, newBig, A_ScriptHwnd) ; WM_SETICON, ICON_BIG
      if (hIconBig)
        DllCall("user32\DestroyIcon", "Ptr", hIconBig)
      hIconBig := newBig
    }
  }
  return current_tray_icon
}

ToggleTheme(*) {
  themeKey := "HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"
  current := RegRead(themeKey, "AppsUseLightTheme", 1)
  next := current ? 0 : 1
  RegWrite(next, "REG_DWORD", themeKey, "AppsUseLightTheme")
  RegWrite(next, "REG_DWORD", themeKey, "SystemUsesLightTheme")
  SetPreferredAppMode(next ? "ForceLight" : "ForceDark")
  FlushMenuThemes()
  setting := "ImmersiveColorSet"
  result := 0
  DllCall("user32\SendMessageTimeout", "Ptr", 0xFFFF, "UInt", 0x001A, "Ptr", 0,
    "Ptr", StrPtr(setting), "UInt", 0x0002, "UInt", 1000, "Ptr*", &result)
}

ToggleTaskbar(*) {
  static ABM_GETSTATE := 0x00000004, ABM_SETSTATE := 0x0000000A, ABS_AUTOHIDE := 0x1
  data := Buffer(A_PtrSize = 8 ? 48 : 36, 0)
  NumPut("UInt", data.Size, data, 0)
  state := DllCall("shell32\SHAppBarMessage", "UInt", ABM_GETSTATE, "Ptr", data.Ptr, "Ptr")
  newState := (state & ABS_AUTOHIDE) ? 0 : ABS_AUTOHIDE
  NumPut("Ptr", newState, data, data.Size - A_PtrSize)
  DllCall("shell32\SHAppBarMessage", "UInt", ABM_SETSTATE, "Ptr", data.Ptr, "Ptr")
}

ToggleDesktopIcons(*) {
  desktopLists := []
  for className in ["Progman", "WorkerW"] {
    for hwnd in WinGetList("ahk_class " className) {
      try listHwnd := ControlGetHwnd("SysListView321", "ahk_id " hwnd)
      catch
        continue
      if listHwnd && !IsExcludedWindow(listHwnd)
        desktopLists.Push(listHwnd)
    }
  }
  if !desktopLists.Length
    return
  showIcons := true
  for hwnd in desktopLists {
    if DllCall("user32\IsWindowVisible", "Ptr", hwnd, "Int") {
      showIcons := false
      break
    }
  }
  for hwnd in desktopLists
    DllCall("user32\ShowWindow", "Ptr", hwnd, "Int", showIcons ? 5 : 0)
}

ShowCustomNotes(*)
{

}
ToggleWindowHighlighter(*)
{

}
ToggleOverflowNotifier(*)
{

}
ToggleChime(*)
{

}

; Apply theme helpers
SetPreferredAppMode()
FlushMenuThemes()

; ╭───────────────────────────────────────────────────────────────────╮
; │  DisplayTrayMenu - Initialize tray menu system                   │
; ╰───────────────────────────────────────────────────────────────────╯
DisplayTrayMenu() {
  ; Set the Tray icon
  SetNotificationIcon(IsRemoteSession(), IsMacKeyboard)

  static startupSeconds := Round((A_TickCount - __StartTime) / 1000, 2)
  A_IconTip := "Mello-Workspace Shortcuts`nStartup Duration: " startupSeconds " s`nScript: " A_ScriptFullPath
  UpdateTrayMenu()
}


; Refresh and show the same menu on left-click, while preserving right-click behavior.
OnMessage(0x404, MelloTrayClick, -1)
OnMessage(0x011F, MelloTrayMenuHover) ; WM_MENUSELECT
OnMessage(0x0212, MelloTrayMenuExit)  ; WM_EXITMENULOOP
if (_taskbarCreatedMsg := DllCall("user32\RegisterWindowMessageW", "Str", "TaskbarCreated", "UInt"))
  OnMessage(_taskbarCreatedMsg, MelloOnTaskbarCreated)

MelloOnTaskbarCreated(*) {
  SetTimer(() => SetNotificationIcon(IsRemoteSession(), IsMacKeyboard), -300)
}

MelloTrayMenuHover(wParam, lParam, *) {
  global MWS_TrayMenuTips
  flags := (wParam >> 16) & 0xFFFF
  if (flags = 0xFFFF || lParam = 0) {
    ToolTip()
    return
  }
  itemId := wParam & 0xFFFF
  ; MF_POPUP = 0x0010 -> by position (MF_BYPOSITION = 0x0400), else by command (MF_BYCOMMAND = 0x0000)
  byFlag := (flags & 0x0010) ? 0x0400 : 0x0000
  buf := Buffer(512, 0)
  len := DllCall("user32\GetMenuStringW", "Ptr", lParam, "UInt", itemId, "Ptr", buf, "Int", 256, "UInt", byFlag, "Int")
  if (len <= 0) {
    ToolTip()
    return
  }
  label := StrSplit(StrReplace(StrGet(buf, len, "UTF-16"), "&", ""), "`t")[1]
  if MWS_TrayMenuTips.Has(label)
    ToolTip("Hotkey: " MWS_TrayMenuTips[label])
  else
    ToolTip()
}

MelloTrayMenuExit(*) {
  ToolTip()
}

MelloTrayClick(wParam, lParam, *) {
  event := lParam & 0xFFFF
  if (event = 0x0202) { ; WM_LBUTTONUP
    DisplayTrayMenu()
    A_TrayMenu.Show()
    return 1
  }
  if (event = 0x0205 || event = 0x007B) ; WM_RBUTTONUP / WM_CONTEXTMENU
    DisplayTrayMenu()
}

