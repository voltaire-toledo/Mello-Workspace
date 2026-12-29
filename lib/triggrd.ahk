#Requires AutoHotkey v2.0
; ╭════════════════════════════════════════════════════════════════════════════════════════════════════════════════─╮
; ║  triggrd.ahk                                                                                                   ║
; ║    1. Hit the [Win][Alt][Trigger-key] to enter a MODE.                                                          ║
; ║    2. Then follow it with another key to complete the TRIGGER.                                                  ║
; ╠═════════════════════════════════════════════════════════════════════════════════════════════════════════════════╣
; ║  MODES:                                                                                                         ║
; ║  [O] App-Launcher   (O)pen Common Applications by a single key                                                  ║
; ║  [?] Window-Snapper Move and resize active windows with your numpads                                            ║
; ║  [C] CLIP UTILs     Cliboard Utilities                                                                          ║
; ║  [U] UTILITIES      Utilities                                                                                   ║
; ╰═════════════════════════════════════════════════════════════════════════════════════════════════════════════════╯

; ╭─────────────────────────────────╮
; │  Helper Function: KeyWaitAny()  │
; ╰─────────────────────────────────╯
KeyWaitAny(*) {
  ; This function waits for a key to be pressed and returns the key name.
  ; It uses an InputHook to capture the keypress WITHIN a specific time frame (4 seconds).
  ; The key name is returned as a string.
  ih := InputHook("L1 M")
  ; ih.KeyOpt("{All}", "E")  ; End
  ih.KeyOpt("{Escape}", "E")
  ih.Start()
  ih.Wait()

  ; if (ih.EndReason = "Max")
  ;       msg := 'You entered "{1}", which is the maximum length of text. (Endkey: {2})'
  ;   else if (ih.EndReason = "Timeout")
  ;       msg := 'You entered "{1}" at which time the input timed out.'
  ;   else if (ih.EndReason = "EndKey")
  ;       msg := 'You entered "{1}" and terminated the input with {2}.'

  ;   if msg  ; If an EndReason was found, skip the rest below.
  ;   {
  ;       MsgBox Format(msg, ih.Input, ih.EndKey)
  ;       return
  ;   }
  ; return ih.EndKey  ; Return the key name
  ; MsgBox "You entered: " ih.Input
  return (ih.EndReason = "EndKey" && ih.EndKey = "Escape") ? "Escape" : ih.Input
}

ShowTriggerSplash(message, title := "Press a Key to start an application:", position := "center", opacity := 235) {
  ; This function displays a HUD dialog styled consistently with SoundSwap OSD:
  ; - Positioned center (or configurable)
  ; - Slightly transparent (~92% opacity = alpha 235)
  ; - Theme responsive (light/dark)
  ; - Segoe UI Variable font typography with enlarged sizing
  ; - Rounded corners (r16-16)
  global triggerGUI

  ; If the GUI already exists, destroy it first
  if IsSet(triggerGUI) && IsObject(triggerGUI) {
    try triggerGUI.Destroy()
    triggerGUI := ""
  }

  triggerGUI := ShowModernHud(title, message, position, 0, "", opacity, false, 13, 14)
}
; ╭────────────────────────────────────────────────────────────────────────────────╮
; │  [Win]+[Alt]+[o] => OPEN APPLICATION Mode                                      │
; ├────────────────────────────────────────────────────────────────────────────────┤
; │  [TIP] Prompt your AI Agent to customize this list for you:                    │
; │   Analyze Windows Explorer telemetry (UserAssist and FeatureUsage\AppSwitched),│
; │   active process trees, and taskbar launch history for the last 90 days and    │
; │   provide me with a list of my most frequently launched applications.          │
; ├────────────────────────────────────────────────────────────────────────────────┤
; │  [a] Antigravity                                                               │
; │  [b] Beyond Compare                                                            │
; │  [c] Visual Studio Code                                                        │
; │  [C] Visual Studio Code Insiders                                               │
; │  [d] Claude                                                                    │
; │  [e] Epic Pen                                                                  │
; │  [l] Copilot                                                                   │
; │  [n] Notion                                                                    │
; │  [N] Notepad                                                                   │
; │  [o] OpenAI Codex                                                              │
; │  [p] Perplexity Comet                                                          │
; │  [t] Windows Terminal                                                          │
; │  [v] Windows Terminal Preview                                                  │
; │  [z] Zed                                                                       │
; ╰────────────────────────────────────────────────────────────────────────────────╯
; Replace the hotkey below with 'CapsLock & o::' to use CapsLock as the trigger's modifier
!#o::
{
  global triggerGUI
  ; KeyWait "CapsLock"            ; uncomment if using [CapsLock]+[o] as the trigger
  OptionWindow := "AppModeOptions"

  AppModeOptionsString := ""
  for command in LauncherCommands()
    AppModeOptionsString .= "`n" command.key "`t" command.label

  logoPath := A_ScriptDir "\assets\images\mello-keycap.png"
  if !FileExist(logoPath)
    logoPath := A_ScriptDir "\assets\images\mello-keycap.png"
  triggerGUI := Gui("+AlwaysOnTop -Caption +ToolWindow -Resize -MaximizeBox")
  triggerGUI.BackColor := "202629"
  if FileExist(logoPath)
    triggerGUI.Add("Picture", "x170 y18 w64 h64", logoPath)
  rowY := 108
  loop parse AppModeOptionsString, "`n", "`r" {
    if (A_LoopField = "")
      continue
    fields := StrSplit(Trim(A_LoopField), A_Tab)
    if (fields.Length < 2)
      continue
    triggerGUI.SetFont("s13 cF1F4F1", "Segoe UI Variable")
    triggerGUI.Add("Text", "x100 y" rowY " w28 h24 Right", Trim(fields[1]))
    triggerGUI.Add("Text", "x140 y" rowY " w240 h24", Trim(fields[2]))
    rowY += 25
  }
  triggerGUI.Add("Text", "x0 y" rowY " w400 h8")
  triggerGUI.Show("AutoSize Hide")
  triggerGUI.GetPos(,, &guiW, &guiH)
  MonitorGetWorkArea(, &ml, &mt, &mr, &mb)
  triggerGUI.Show("x" ((mr-ml-guiW)//2+ml) " y" ((mb-mt-guiH)//2+mt))
  try WinSetRegion("0-0 w" guiW " h" guiH " r10-10", triggerGUI.Hwnd)
  retKeyHook := ""
  loop {
    retKeyHook := KeyWaitAny()
    if (retKeyHook = "Escape" || GetKeyState("Escape", "P"))
      break
    if (retKeyHook != "" && RegExMatch(retKeyHook, "^(a|b|c|C|d|e|g|l|m|n|N|o|p|s|t|T|v|w|x|z|h)$"))
      break
    if (retKeyHook != "") {
      invalidBanner := ShowActionSplash("'" retKeyHook "' is an invalid command")
      SetTimer((*) => (IsObject(invalidBanner) ? invalidBanner.Destroy() : ""), -1800)
    }
  }

  ; Fade Out
  AW_BLEND := 0x00080000, AW_HIDE := 0x00010000
  if IsSet(triggerGUI) && IsObject(triggerGUI) {
    try DllCall("user32.dll\AnimateWindow", "Ptr", triggerGUI.hwnd, "UInt", 200, "UInt", AW_BLEND | AW_HIDE)
    try triggerGUI.Destroy()
    triggerGUI := ""
  }

  for command in LauncherCommands() {
    if (retKeyHook == command.key) {
      LauncherRunCommand(command)
      return
    }
  }
  ; ; If the user did not press a key, exit the function
  ; if (retKeyHook = "") {
  ;   return
  ; }
  ; if (retKeyHook = "b") {
  ;   ShowActionSplash("Starting Beyond Compare 4...")
  ;   LaunchApp("Beyond Compare 4")
  ;   arpeActionGUI.Destroy()
  ; }
  ; else if (retKeyHook = "c") {
  ;   ShowActionSplash("Starting Visual Studio Code...")
  ;   LaunchApp("Visual Studio Code")
  ;   arpeActionGUI.Destroy()
  ; }
  ; else if (retKeyHook = "e") {
  ;   ShowActionSplash("Starting Epic Pen...")
  ;   LaunchApp("Epic Pen")
  ;   arpeActionGUI.Destroy()
  ; }
  ; else if (retKeyHook = "n") {
  ;   ShowActionSplash("Starting Notion...")
  ;   LaunchApp("Notion")
  ;   arpeActionGUI.Destroy()
  ; }
  ; ; Else If (retKeyHook = "o") {
  ; ;   ShowActionSplash("Starting Outlook...")
  ; ;   Send "^!+#o"
  ; ; }
  ; ; Else If (retKeyHook = "p") {
  ; ;   WiseGui(OptionWindow)
  ; ;   SplashGUI("Starting MS PowerPoint...", 2000)
  ; ;   Send "^!+#p"
  ; ; }
  ; ; Else If (retKeyHook = "w") {
  ; ;   WiseGui(OptionWindow)
  ; ;   SplashGUI("Starting MS Word...", 2000)
  ; ;   Send "^!+#w"
  ; ; }
  ; ; Else If (retKeyHook = "x") {
  ; ;   WiseGui(OptionWindow)
  ; ;   SplashGUI("Starting MS Excel...", 2000)
  ; ;   Send "^!+#x"
  ; ; }
  ; else if (retKeyHook = "T") {
  ;   ShowActionSplash("Starting Windows Terminal (Admin)...")
  ;   try {
  ;     Run "*RunAs wt.exe -w 0 new-tab --title Terminal(Admin) --suppressApplicationTitle"
  ;   }
  ;   arpeActionGUI.Destroy()
  ; }
  ; else if (retKeyHook = "t") {
  ;   ShowActionSplash("Starting Windows Terminal...")
  ;   LaunchTerminal()
  ;   arpeActionGUI.Destroy()
  ; }
  ; else if (retKeyHook = "w") {
  ;   ShowActionSplash("Starting Warp Terminal...")
  ;   LaunchApp("Warp")
  ;   arpeActionGUI.Destroy()
  ; }
  ; else {
  ;   ; MsgBox("Invalid key pressed: " retKeyHook)
  ; }
}

; Shared by both launchers so their named commands stay in sync.
LauncherCommands() {
  return [
    {key: "a", label: "Antigravity", name: "Antigravity"},
    {key: "b", label: "Beyond Compare", name: "Beyond Compare 5"},
    {key: "c", label: "Visual Studio Code", name: "Visual Studio Code"},
    {key: "C", label: "Visual Studio Code Insiders", name: "Visual Studio Code Insiders"},
    {key: "d", label: "Claude", name: "Claude"},
    {key: "e", label: "Microsoft Edge", name: "Microsoft Edge"},
    {key: "g", label: "Google Chrome", name: "Google Chrome"},
    {key: "l", label: "Copilot", name: "Copilot"},
    {key: "m", label: "Microsoft Teams", name: "Microsoft Teams"},
    {key: "n", label: "Notion", name: "Notion"},
    {key: "N", label: "Notepad", name: "Notepad"},
    {key: "o", label: "OpenAI Codex", name: "OpenAI Codex"},
    {key: "p", label: "Perplexity", name: "Perplexity"},
    {key: "s", label: "Slack", name: "Slack"},
    {key: "t", label: "Windows Terminal", name: "Windows Terminal", terminal: true},
    {key: "T", label: "Windows Terminal (Admin)", name: "Windows Terminal", terminal: true, admin: true},
    {key: "v", label: "Windows Terminal Preview", name: "Windows Terminal Preview"},
    {key: "w", label: "Word / Office", name: "Word"},
    {key: "x", label: "Excel", name: "Excel"},
    {key: "z", label: "Zed", name: "Zed"},
    {key: "h", label: "Herdr", name: "Herdr"}
  ]
}

LauncherRunCommand(command) {
  if HasProp(command, "terminal")
    LaunchTerminal(HasProp(command, "admin") && command.admin)
  else
    LaunchApp(command.name)
}

; Beta search launcher. Enter launches the best matching application or command.
!#l:: ShowSearchLauncher()

ShowSearchLauncher() {
  global MWS_SearchLauncher
  if !IsSet(MWS_SearchLauncher) || !IsObject(MWS_SearchLauncher) {
    MWS_SearchLauncher := Gui("+AlwaysOnTop -Caption +ToolWindow -Resize -MaximizeBox", "Mello Launcher Beta")
    MWS_SearchLauncher.BackColor := "202629"
    logoPath := A_ScriptDir "\assets\images\mello-keycap.png"
    MWS_SearchLauncher.Add("Picture", "x20 y22 w44 h44", logoPath)
    MWS_SearchLauncher.SetFont("s15 cF1F4F1", "Segoe UI Variable")
    queryEdit := MWS_SearchLauncher.Add("Edit", "x82 y22 w590 h44 vQuery -Border Background171D20 cF1F4F1")
    MWS_SearchLauncher.SetFont("s12 cF1F4F1", "Segoe UI Variable")
    resultsList := MWS_SearchLauncher.Add("ListView", "x20 y82 w660 h290 vResults -Hdr -Multi Background2B3337 cF1F4F1", ["Applications and commands"])
    queryEdit.SetFont("s15 cF1F4F1", "Segoe UI Variable")
    resultsList.SetFont("s12 cF1F4F1", "Segoe UI Variable")
    resultsList.ModifyCol(1, 630)
    MWS_SearchLauncher["Query"].OnEvent("Change", SearchLauncherUpdate)
    resultsList.OnEvent("Click", SearchLauncherResultClick)
    MWS_SearchLauncher.OnEvent("Escape", SearchLauncherClose)
    MWS_SearchLauncher.OnEvent("Close", SearchLauncherClose)
    OnMessage(0x0100, SearchLauncherKeyMessage)
  }
  MWS_SearchLauncher.Show("w700 h400 Center")
  MWS_SearchLauncher["Query"].Text := ""
  MWS_SearchLauncher["Results"].Delete()
  MWS_SearchLauncher["Query"].Focus()
}

SearchLauncherClose(*) {
  global MWS_SearchLauncher
  try MWS_SearchLauncher.Hide()
}

SearchLauncherKeyMessage(wParam, lParam, msg, hwnd) {
  global MWS_SearchLauncher
  if !IsSet(MWS_SearchLauncher) || !IsObject(MWS_SearchLauncher)
    return
  if !WinActive("ahk_id " MWS_SearchLauncher.Hwnd)
    return
  if (wParam = 0x1B) {
    SearchLauncherClose()
    return 0
  }
  if (wParam = 0x0D) {
    SearchLauncherLaunch(MWS_SearchLauncher)
    return 0
  }
  if (wParam = 0x28 || wParam = 0x26) {
    list := MWS_SearchLauncher["Results"]
    count := list.GetCount()
    if count {
      selected := list.GetNext()
      next := wParam = 0x28 ? Min(count, selected + 1) : Max(1, selected ? selected - 1 : count)
      list.Modify(0, "-Select")
      list.Modify(next, "Select Focus Vis")
    }
    return 0
  }
}

SearchLauncherUpdate(ctrl, *) {
  global MWS_ActionCatalog, MWS_ActionOrder, MWS_ActiveBindings
  gui := ctrl.Gui
  query := Trim(ctrl.Text)
  rows := []
  if (query = "") {
    gui["Results"].Delete()
    global MWS_SearchRows
    MWS_SearchRows := []
    return
  }
  for command in LauncherCommands()
    _SearchLauncherConsider(rows, query, command.label, {kind: "command", command: command}, "")
  appFolder := ComObject("Shell.Application").NameSpace("shell:AppsFolder")
  if IsObject(appFolder) {
    for app in appFolder.Items {
      appName := Trim(app.Name)
      if (appName = "")
        continue
      _SearchLauncherConsider(rows, query, appName, {kind: "shell", item: app}, "")
    }
  }
  for _, id in MWS_ActionOrder {
    entry := MWS_ActionCatalog[id]
    shortcut := MWS_ActiveBindings.Has(id) ? MWS_ActiveBindings[id].key : ""
    _SearchLauncherConsider(rows, query, shortcut "    " entry.label, {kind: "action", id: id}, shortcut)
  }
  rows := _SearchLauncherSort(rows)
  gui["Results"].Delete()
  for _, row in rows
    gui["Results"].Add(, row.label)
  if (rows.Length)
    gui["Results"].Modify(1, "Select Focus Vis")
  global MWS_SearchRows
  MWS_SearchRows := rows
}

_SearchLauncherConsider(rows, query, label, target, shortcut) {
  score := _SearchLauncherScore(query, label)
  if (score >= 8)
    rows.Push({ label: label, target: target, shortcut: shortcut, score: score })
}

_SearchLauncherScore(query, candidate) {
  q := StrLower(query), c := StrLower(candidate)
  if (c = q)
    return 1000
  if InStr(c, q)
    return 700 - InStr(c, q)
  ; Fuzzy matching requires at least half the query to match meaningful word starts.
  qi := 1, score := 0
  for i, char in StrSplit(c) {
    if (char = SubStr(q, qi, 1)) {
      score += (i = 1 || SubStr(c, i - 1, 1) = " ") ? 4 : 1
      qi += 1
      if (qi > StrLen(q))
        return score >= StrLen(q) * 2 ? score : 0
    }
  }
  return 0
}

_SearchLauncherSort(rows) {
  loop rows.Length {
    i := A_Index
    while (i > 1 && rows[i].score > rows[i-1].score) {
      tmp := rows[i-1], rows[i-1] := rows[i], rows[i] := tmp
      i -= 1
    }
  }
  return rows
}

SearchLauncherLaunch(gui, selected := 0) {
  global MWS_SearchRows, MWS_ActionCatalog
  if !selected
    selected := gui["Results"].GetNext()
  if (!selected || selected > MWS_SearchRows.Length)
    return
  row := MWS_SearchRows[selected]
  gui.Hide()
  target := row.target
  if (target.kind = "command")
    LauncherRunCommand(target.command)
  else if (target.kind = "shell")
      target.item.InvokeVerb("Open")
  else if (target.kind = "action" && MWS_ActionCatalog.Has(target.id))
    MWS_ActionCatalog[target.id].handler.Call()
}

SearchLauncherResultClick(ctrl, rowNumber, *) {
  global MWS_SearchLauncher
  if (rowNumber > 0)
    SearchLauncherLaunch(MWS_SearchLauncher, rowNumber)
}


!#p::
{ 
  global triggerGUI
  ShowTriggerSplash(
    "Arrows: move / Ctrl+Arrows: resize / Alt+Arrows: extend to edge`nNumpad 7..9 / 4..6 / 1..3 → grid`nPress [Tab] to exit",
    "Window Management Mode:"
  )

  prev := {}

  ; Movement deltas for arrow keys
  deltas := { Left: { dx: -50, dy: 0 }, Right: { dx: 50, dy: 0 }, Up: { dx: 0, dy: -50 }, Down: { dx: 0, dy: 50 } }

  ; Numpad -> Snap mapping (uses SnapActiveWindow from win-mgmt.ahk)
  numpadMap := Map()
  numpadMap["Numpad7"] := { zone: "top", side: "left", size: "half" }
  numpadMap["Numpad8"] := { zone: "top", side: "full", size: "half" }
  numpadMap["Numpad9"] := { zone: "top", side: "right", size: "half" }
  numpadMap["Numpad4"] := { zone: "middle", side: "left", size: "full" }
  numpadMap["Numpad5"] := { zone: "middle", side: "full", size: "full" }
  numpadMap["Numpad6"] := { zone: "middle", side: "right", size: "full" }
  numpadMap["Numpad1"] := { zone: "bottom", side: "left", size: "half" }
  numpadMap["Numpad2"] := { zone: "bottom", side: "full", size: "half" }
  numpadMap["Numpad3"] := { zone: "bottom", side: "right", size: "half" }

  loop {
    Sleep 30

    ; Exit when Tab is pressed
    if GetKeyState("Tab", "P")
      break

    ctrl := GetKeyState("LCtrl", "P") || GetKeyState("RCtrl", "P")
    alt := GetKeyState("LAlt", "P") || GetKeyState("RAlt", "P")

    ; Arrow key handling
    for key, delta in deltas {
      state := GetKeyState(key, "P")
      wasPressed := prev.HasOwnProp(key) ? prev.%key% : false
      if state && !wasPressed {
        if ctrl {
          ; Resize via percentages (matches win-mgmt.ahk conventions)
          if (key = "Up")
            ResizeWindowBorders(0, 5, 5, 0)
          else if (key = "Down")
            ResizeWindowBorders(0, -5, -5, 0)
          else if (key = "Left")
            ResizeWindowBorders(-5, 0, 0, -5)
          else if (key = "Right")
            ResizeWindowBorders(5, 0, 0, 5)
        }
        else if alt {
          if (key = "Up")
            ExtendToMonitorEdge("top")
          else if (key = "Down")
            ExtendToMonitorEdge("bottom")
          else if (key = "Left")
            ExtendToMonitorEdge("left")
          else if (key = "Right")
            ExtendToMonitorEdge("right")
        }
        else {
          ; Move the active window
          MoveActiveWindow(delta.dx, delta.dy)
        }
      }
      prev.%key% := state
    }

    ; Numpad handling (snap)
    for k, spec in numpadMap {
      state := GetKeyState(k, "P")
      wasPressed := prev.HasOwnProp(k) ? prev.%k% : false
      if state && !wasPressed {
        SnapActiveWindow(spec.zone, spec.side, spec.size)
      }
      prev.%k% := state
    }
  }

  ; Fade out & destroy splash
  AW_BLEND := 0x00080000, AW_HIDE := 0x00010000
  if IsSet(triggerGUI) {
    DllCall("user32.dll\AnimateWindow", "Ptr", triggerGUI.hwnd, "UInt", 150, "UInt", AW_BLEND | AW_HIDE)
    triggerGUI.Destroy()
    triggerGUI := ""
  }

  return
}
; ╭──────────────────────────────────────────╮
; │  [CapsLock]+[C]. Clipboard Utilities     │
; ├──────────────────────────────────────────┤
; │  [c] Open selected into Google           │
; │  [d] Open selected into ChatGPT          │
; │  [g] Open selected into NotebookLM       │
; │  [i] Open selected into Google AI Studio │
; │  [p] portal.azure.com                    │
; │  [y] youtube.com                         │
; ├──────────────────────────────────────────┤
; │  [?] Perplexity                          │
; │  [?] mail.google.com                     │
; │  [?]                                     │
; │  [?]                                     │
; ╰──────────────────────────────────────────╯
;================================================================================================
; Hot keys with CapsLock modifier. See https://autohotkey.com/docs/Hotkeys.htm#combo
;================================================================================================
; Get DEFINITION of selected word.
; CapsLock & d:: {
;   ClipboardGet()
;   Run, http: // www.google.com / search ? q = define + %clipboard% ; Launch with contents of clipboard
;     ClipboardRestore()
;     Return
;       }

;   ; GOOGLE the selected text.
;   CapsLock & g:: {
;     ClipboardGet()
;     Run, http: // www.google.com / search ? q = %clipboard% ; Launch with contents of clipboard
;       ClipboardRestore()
;       Return
;         }

;     ; Do THESAURUS of selected word
;     CapsLock & t:: {
;       ClipboardGet()
;       Run http: // www.thesaurus.com / browse / %Clipboard% ; Launch with contents of clipboard
;       ClipboardRestore()
;       Return
;     }

;     ; Do WIKIPEDIA of selected word
;     CapsLock & w:: {
;       ClipboardGet()
;       Run, https: // en.wikipedia.org / wiki / %clipboard% ; Launch with contents of clipboard
;       ClipboardRestore()
;       Return
;     }

;     ClipboardGet()
;     {
;       OldClipboard := ClipboardAll ;Save existing clipboard.
;       Clipboard := ""
;       Send, ^ c ;Copy selected test to clipboard
;       ClipWait 0
;       If ErrorLevel
;       {
;         MsgBox, No Text Selected !
;           Return
;       }
;     }

;     ClipboardRestore()
;     {
;       Clipboard := OldClipboard
;     }

; ╭──────────────────────────────────────────╮
; │  [CapsLock]+[B]. OPEN Web Sites          │
; ├──────────────────────────────────────────┤
; │  [c] chat.openai.com                     │
; │  [d] dev.azure.com                       │
; │  [g] github.com                          │
; │  [i] icons8.com                          │
; │  [p] portal.azure.com                    │
; │  [y] youtube.com                         │
; ├──────────────────────────────────────────┤
; │  [?] Perplexity                          │
; │  [?] mail.google.com                     │
; │  [?]                                     │
; │  [?]                                     │
; ╰──────────────────────────────────────────╯
