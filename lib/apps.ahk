#Requires AutoHotkey v2.0
; ╭════════════════════════════════════════════════════════════════════════════════════════════════════════════════─╮
; ║  APPS.AHK                                                                                                       ║
; ║    - Manages the location and dimensions of the Active Window using performant DllCalls.                        ║
; ║    - Refactored for maximum readability, maintainability, and performance.                                      ║
; ╰═════════════════════════════════════════════════════════════════════════════════════════════════════════════════╯
;╭──────────────────────────────────────────╮
;│ APPS & AUTOMATIONS                       │
;╰──────────────────────────────────────────╯
LaunchCalculator(*) {
  splash := ShowActionSplash("Starting Calculator...")
  ; Single Instance condition. Do not create a new process and used the last one created
  if WinExist("Calculator", "Calculator") {
    WinActivate
    WinShow
    WaitForTaskbarWindow("Calculator", 5)
    try splash.Destroy()
    return
  }
  else {
    Run "calc.exe"
    calcHwnd := WaitForTaskbarWindow("Calculator", 15)
    if calcHwnd
      WinActivate calcHwnd
    try splash.Destroy()
  }
}

WaitForTaskbarWindow(titleOrExe, timeoutSeconds := 15) {
  deadline := A_TickCount + timeoutSeconds * 1000
  loop {
    for hwnd in WinGetList(titleOrExe) {
      if !DllCall("user32\IsWindowVisible", "Ptr", hwnd, "Int")
        continue
      if (WinGetTitle(hwnd) = "")
        continue
      exStyle := WinGetExStyle(hwnd)
      owner := DllCall("user32\GetWindow", "Ptr", hwnd, "UInt", 4, "Ptr")
      if ((exStyle & 0x80) && !(exStyle & 0x40000))
        continue
      if (!owner || (exStyle & 0x40000))
        return hwnd
    }
    if (A_TickCount >= deadline)
      return 0
    Sleep 50
  }
}

LaunchTerminal(asAdmin := false, *) {
  ; If not elevated, activate existing Terminal window if one is open
  if (!asAdmin) {
    if WinExist("ahk_exe WindowsTerminal.exe") or WinExist("ahk_title Terminal") {
      WinActivate
      WinShow
      return
    }
  }

  runPrefix := asAdmin ? "*RunAs " : ""
  wtArgs := asAdmin
    ? "-w new --title `"[ADMINISTRATOR]`" --tabColor `"#D32F2F`" --suppressApplicationTitle"
    : "--size 0,45 --window last new-tab --tabColor #367d55 --title (ツ)_/¯ --focus"

  ; Tier 1: Try launching wt.exe via PATH
  try {
    Run runPrefix . "wt.exe " . wtArgs
    return
  } catch {
    ; wt.exe not found or failed, continue to fallback
  }

  ; Tier 2: Dynamically discover Terminal via Shell AppsFolder (no hardcoded paths/GUIDs)
  try {
    for app in ComObject("Shell.Application").NameSpace("shell:AppsFolder").Items {
      if (app.Name = "Terminal" or app.Name = "Windows Terminal" or app.Name = "Terminal Preview") {
        try {
          if (asAdmin) {
            Run "*RunAs explorer.exe shell:AppsFolder\" . app.Path
          } else {
            app.InvokeVerb("Open")
          }
          return
        } catch {
          ; continue to next fallback
        }
      }
    }
  } catch {
    ; COM Shell.Application failed, continue
  }

  ; Tier 3: Tiered shell fallback via standard OS commands / environment
  fallbacks := ["pwsh.exe", "powershell.exe", A_ComSpec]
  for shell in fallbacks {
    try {
      Run runPrefix . shell
      return
    } catch {
      ; try next fallback shell
    }
  }

  MsgBox("Unable to launch a terminal emulator.", "Mello-Workspace", 48)
}


; ╭─────────────────────────────────────────────────────────────╮
; │ Modern HUD / Splash Helpers (SoundSwap & Fluent-styled)     │
; ╰─────────────────────────────────────────────────────────────╯
ShowModernHud(title, body := "", position := "center", autoDismissMs := 0, iconPath := "", opacity := 255, isBold := false, titleSize := 11, bodySize := 13) {
  ; Shared HUD component styled consistently with SoundSwap OSD:
  ; - Warm Mello palette and Segoe UI Variable typography
  ; - Soft rounded corners (WinSetRegion r16-16)
  ; - Flexible positioning: "center", "bottom-right", etc.
  ; - Optional auto-dismiss timer or persistent until destroyed
  ; - Configurable opacity (e.g. 230 for ~90% transparency)
  ; - Configurable font sizes for prominent launchers and action splashes
  bg := "202629"
  fg := "F1F4F1"
  subFg := "A9B5AC"

  hudGui := Gui("+AlwaysOnTop -Caption +ToolWindow")
  hudGui.BackColor := bg

  dismissHud(*) => (IsObject(hudGui) ? hudGui.Destroy() : "")
  hudGui.OnEvent("Escape", dismissHud)

  hasIcon := (iconPath != "" && FileExist(iconPath))
  if hasIcon {
    hudGui.Add("Picture", "x24 y22 w36 h36", iconPath).OnEvent("Click", dismissHud)
  }

  textX := hasIcon ? 70 : 28
  bodyWeight := isBold ? "bold" : "norm"

  if (title != "") {
    ; Use smaller secondary style if body exists, otherwise prominent title
    if (body != "") {
      hudGui.SetFont("s" . titleSize . " norm c" . subFg, "Segoe UI Variable")
      hudGui.Add("Text", "x" textX " y20 left", title).OnEvent("Click", dismissHud)
      hudGui.SetFont("s" . bodySize . " " . bodyWeight . " c" . fg, "Segoe UI Variable")
      hudGui.Add("Text", "x" textX " y+10 left", body).OnEvent("Click", dismissHud)
    } else {
      hudGui.SetFont("s" . titleSize . " " . bodyWeight . " c" . fg, "Segoe UI Variable")
      hudGui.Add("Text", "x" textX " y22 left", title).OnEvent("Click", dismissHud)
    }
  }

  ; Padding on right and bottom
  hudGui.Add("Text", "x+28 y+22 w0 h0", "")

  hudGui.Show("NoActivate AutoSize Hide")
  hudGui.GetPos(,, &hudW, &hudH)

  ; Position calculation
  MonitorGetWorkArea(, &monLeft, &monTop, &monRight, &monBottom)
  if (position = "bottom-right") {
    posX := monRight - hudW - 24
    posY := monBottom - hudH - 24
  } else { ; default "center"
    posX := (monRight - monLeft - hudW) // 2
    posY := (monBottom - monTop - hudH) // 2
  }

  hudGui.Show("NoActivate x" posX " y" posY)
  try WinSetRegion("0-0 w" . hudW . " h" . hudH . " r16-16", hudGui.Hwnd)
  if (opacity < 255) {
    try WinSetTransparent(opacity, hudGui.Hwnd)
  }

  if (autoDismissMs > 0) {
    SetTimer(dismissHud, -autoDismissMs)
  }

  return hudGui
}

ShowActionSplash(actionMessage, appPath := "") {
  ; Displays a prominent modern action splash in the center of the screen
  global triggerActionGUI

  if IsSet(triggerActionGUI) && IsObject(triggerActionGUI) {
    try triggerActionGUI.Destroy()
    triggerActionGUI := ""
  }

  triggerActionGUI := ShowModernHud("Mello Workspace", actionMessage, "center", 0, A_ScriptDir "\assets\images\mello-keycap.png", 255, true, 12, 16)
  return triggerActionGUI
}

LaunchApp(appName, asAdmin := 0) {
  if (asAdmin = true) {
    splashMsg := "Starting " . appName . " (Elevated Priv)..."
  } else {
    splashMsg := "Starting " . appName . "..."
  }
  splash := ShowActionSplash(splashMsg)
  ; The shell:AppsFolder is a special folder that contains an enumeration of all installed apps (per machine, per user, windows store, etc.)
  ; Note: Any shortcuts in the list will not have the same parameters as the original app, so we need to handle them separately.
  for app in ComObject("Shell.Application").NameSpace("shell:AppsFolder").Items {
    ; myApps.= app.Name ": " app.Path "`n"
    if (app.Name = appName) {
      ; NOT A BUG: But a limitation of using AutoHotkey 32-bit - you cannot retrieve the icon of a 64-bit application
      ; ╭─────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────╮
      ; │ Display all properties of the app (https://learn.microsoft.com/en-us/windows/win32/shell/folderitem)                                            │
      ; │ Any GUIDs displayed are Known Folders (https://learn.microsoft.com/en-us/windows/win32/shell/knownfolderid)                                        │
      ; │ MsgBox("App Name: " app.Name "`nApp Path: " app.Path "`nIsLink: " app.IsLink "`nName: " app.Name "`nSize: " app.Size "`nType: " app.Type, , 64) │
      ; ╰─────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────╯
      if (asAdmin = 0) {
        processName := _LaunchAppProcessName(appName, app.Path)
        app.InvokeVerb("Open")
        if (processName != "")
          WaitForTaskbarWindow("ahk_exe " processName, 15)
        else
          WaitForTaskbarWindow(app.Name, 15)
      } else {
        ; Debug: don't attempt the localized label. Show available verbs instead.
        app.InvokeVerb("Open new window")  ; commented out for debugging

        ; Debug: Show available verbs for the app
        verbs := ""
        try {
          for v in app.Verbs {
            name := ""
            verb := ""
            try
              name := v.Name
            catch Error as e
              name := ""
            try
              verb := v.Verb
            catch Error as e
              verb := ""
            if (name || verb) {
              verbs .= (name ? name : "(no name)") "    [" (verb ? verb : "no-verb") "]`n"
            } else {
              verbs .= "(unknown verb object)`n"
            }
          }
        } catch Error as e {
          verbs := "Error enumerating verbs: " e.Message
        }

        MsgBox("Available verbs for: " app.Name "`n`n" verbs, "Debug: App Verbs")
      }
    }
  }
  try splash.Destroy()
}

_LaunchAppProcessName(appName, fallbackPath) {
  known := Map("Word", "WINWORD.EXE", "Excel", "EXCEL.EXE", "Microsoft Edge", "msedge.exe", "Google Chrome", "chrome.exe", "Visual Studio Code", "Code.exe", "Visual Studio Code Insiders", "Code - Insiders.exe", "Notepad", "Notepad.exe", "Windows Terminal", "WindowsTerminal.exe")
  if known.Has(appName)
    return known[appName]
  SplitPath(fallbackPath, &fileName)
  return InStr(fileName, ".exe") ? fileName : ""
}

GetKnownFolderPath(FolderGUID) {
  ; Ensure the GUID is wrapped in braces
  if !RegExMatch(FolderGUID, "^\{.+\}$") {
    FolderGUID := "{" FolderGUID "}"
  }
  ; Convert the GUID string to a format suitable for SHGetKnownFolderPath
  GUID := Buffer(16, 0)
  if DllCall("ole32\CLSIDFromString", "WStr", FolderGUID, "Ptr", GUID.Ptr) != 0 {
    MsgBox "Invalid GUID format: " FolderGUID, "Error", 48
    return "" ; Invalid GUID format
  }
  pPath := 0
  hr := DllCall("Shell32\SHGetKnownFolderPath", "Ptr", GUID.Ptr, "UInt", 0, "Ptr", 0, "Ptr*", &pPath)
  if hr != 0 || !pPath {
    MsgBox "Failed to get the path for " FolderGUID "`nHRESULT: " hr, "Error", 48
    return ""
  }
  path := StrGet(pPath, "UTF-16")
  DllCall("ole32\CoTaskMemFree", "Ptr", pPath)
  return path
}

; ; ╭──────────────────────────────────────────────────────────────────────────────────────────╮
; ; │ [LShift]+[RShift]+[n] to run Notepad                                                     │
; ; ╰──────────────────────────────────────────────────────────────────────────────────────────╯
; +n::
; {
;   ; [LShift]+[RShift]+[n] to run an elevated Notepad process
;   if GetKeyState("LShift", "P") && GetKeyState("RShift", "P") && GetKeyState("Ctrl", "P") {
;     Run "notepad"
;     return ; end this hotkey thread (was `exit` which terminates the script)
;   }

;   if GetKeyState("LShift", "P") && GetKeyState("RShift", "P") {
;     if WinExist("ahk_class Notepad") {
;       WinActivate
;       WinShow
;       return
;     }
;     else {
;       Run "notepad.exe"
;       ; WinActivate
;       return
;     }
;   }
;   else {
;     Send "N" ; This is to respond to [RShift}+[N]; otherwise, nothing will be sent
;   }
; }

; ╭──────────────────────────────────────────────────────────────────────────────────────────╮
; │ [RCtrl]x2 to run Calculator                                                               │
; ╰──────────────────────────────────────────────────────────────────────────────────────────╯
~RCtrl::
{
  ; Detects when a key has been double-pressed (similar to double-click). KeyWait is used to
  ; stop the keyboard's auto-repeat feature from creating an unwanted double-press when you
  ; hold down the RAlt key to modify another key. It does this by keeping the hotkey's
  ; thread running, which blocks the auto-repeats by relying upon #MaxThreadsPerHotkey being
  ; at its default setting of 1. For a more elaborate script that distinguishes between
  ; single, double and triple-presses, see SetTimer example #3.
  if (A_PriorHotkey != "~RCtrl" or A_TimeSincePriorHotkey > 400) {
    ; Too much time between presses, so this isn't a double-press.
    KeyWait "RCtrl"
    return
  }

  ; A double-press of the RAlt key has occurred.
  LaunchCalculator()
}

; ╭──────────────────────────────────────────────────────────────────────────────────────────╮
; │ [Win]+[Enter] for Terminal                                                               │
; │ [Win]+[Shift]+[Enter] for Terminal in Admin Mode                                         │
; ╰──────────────────────────────────────────────────────────────────────────────────────────╯
#Enter:: {
  splash := ShowActionSplash("Starting Windows Terminal...")
  LaunchTerminal(false)
  WaitForTaskbarWindow("ahk_exe WindowsTerminal.exe", 15)
  try splash.Destroy()
}

#+Enter:: {
  LaunchTerminal(true)
}
