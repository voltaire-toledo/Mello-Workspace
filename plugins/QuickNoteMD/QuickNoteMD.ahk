#Requires AutoHotkey v2.0
#SingleInstance Force
SendMode "Input"

; Initialize WebView2 default background to transparent so Windows 11 system backdrop shows through
EnvSet("WEBVIEW2_DEFAULT_BACKGROUND_COLOR", "0x00000000")
; =============================================================================
; QuickNote MD — floating Markdown scratchpad with Edit/View modes + image paste
;   Win+Alt+M (configurable) : show/hide (invoking brings the window to focus)
;   Esc / X   : hide window (contents are never destroyed)
;   Alt+V     : toggle Edit mode <-> View mode (rendered, read-only Markdown)
;   Ctrl+B / Ctrl+I : wrap selection in **bold** / *italic*   Ctrl+Shift+C : `code`
;   (edit mode only; View mode is read-only and reports so in the status bar)
;   Ctrl+V an image on the clipboard to embed it inline as a Markdown image.
; Editing happens inside an embedded WebView2 control (assets/editor.html);
; this script only owns the window, hotkey, persistence and AHK<->page bridge.
; Edit/View mode switching and read-only enforcement live entirely in the page
; (editor.html) — this script never knows or cares which mode is active.
; Standalone: everything this script needs lives under this folder (vendor/, assets/).
; =============================================================================

#Include ..\..\vendor\WebView2\WebView2.ahk

; A_ScriptDir is always the main script's directory, not this file's — resolve
; this plugin's own folder so its assets load correctly whether run standalone
; or #Include'd from elsewhere (see A_LineFile usage in WebView2.ahk itself).
global QNMD_SELF_DIR := SubStr(A_LineFile, 1, InStr(A_LineFile, "\",, -1) - 1)
global QNMD_IsStandalone := !InStr(A_ScriptFullPath, "QuickNoteMD.ahk") ? false : (A_ScriptFullPath = QNMD_SELF_DIR . "\QuickNoteMD.ahk")

global QNMD_DIR := A_AppData "\Mello-Workspace\QuickNoteMD"
global QNMD_NOTE_FILE := QNMD_DIR "\note.md"
global QNMD_INI := QNMD_DIR "\window.ini"
global QNMD_CONFIG_INI := QNMD_DIR "\config.ini"
global QNMD_USERDATA_DIR := QNMD_DIR "\webview2-data"
global QNMD_DEFAULT_W := 800, QNMD_DEFAULT_H := 600
global QNMD_MIN_W := 320, QNMD_MIN_H := 240
global QNMD_Enabled := true
global QNMD_HotkeyToggle := "#!m"

global qnmd := { gui: "", host: "", wvc: "", wv: "", geom: "", dark: true, themeMode: "auto", themeMenu: "", backdropMode: "acrylic", backdrop: false, ready: false, nc: "", wmr: "", nwr: "", ns: "" }

if !DirExist(QNMD_DIR)
    DirCreate(QNMD_DIR)

OnMessage(0x1A, QNMD_OnSettingChange)   ; WM_SETTINGCHANGE -> live theme flip
OnMessage(0x031E, QNMD_OnBackdropChange) ; WM_DWMCOMPOSITIONCHANGED
OnMessage(0x0086, QNMD_OnNcActivate)     ; WM_NCACTIVATE -> keep the backdrop when unfocused
OnMessage(0x0218, QNMD_OnPowerChange) ; WM_POWERBROADCAST
OnExit(QNMD_SaveGeometry)
OnExit(QNMD_ClearPowerNotifications)

QNMD_InitPowerNotifications()
QNMD_LoadConfig()
try qnmd.backdropMode := IniRead(QNMD_INI, "theme", "backdrop", "acrylic")
QNMD_LoadTint()
QNMD_RegisterHotkeys()

; ── Config persistence ───────────────────────────────────────────
QNMD_DefaultConfig() {
    cfg := Map()
    cfg["Enabled"] := true
    cfg["HotkeyToggle"] := "#!m"
    return cfg
}

; Missing/corrupt ini -> regenerate defaults, never crash (mirrors SoundSwap-Com.ahk's pattern).
QNMD_LoadConfig() {
    global QNMD_CONFIG_INI, QNMD_Enabled, QNMD_HotkeyToggle
    cfg := QNMD_DefaultConfig()
    if !FileExist(QNMD_CONFIG_INI) {
        QNMD_Enabled := cfg["Enabled"], QNMD_HotkeyToggle := cfg["HotkeyToggle"]
        QNMD_WriteConfig(QNMD_Enabled, QNMD_HotkeyToggle)
        return
    }
    try {
        QNMD_Enabled := !!IniRead(QNMD_CONFIG_INI, "General", "Enabled", cfg["Enabled"] ? 1 : 0)
        QNMD_HotkeyToggle := IniRead(QNMD_CONFIG_INI, "Hotkeys", "Toggle", cfg["HotkeyToggle"])
    } catch {
        QNMD_Enabled := cfg["Enabled"], QNMD_HotkeyToggle := cfg["HotkeyToggle"]
        QNMD_WriteConfig(QNMD_Enabled, QNMD_HotkeyToggle)
    }
}

QNMD_WriteConfig(enabled, hotkeyToggle) {
    global QNMD_CONFIG_INI
    try {
        IniWrite(enabled ? 1 : 0, QNMD_CONFIG_INI, "General", "Enabled")
        IniWrite(hotkeyToggle, QNMD_CONFIG_INI, "Hotkeys", "Toggle")
    }
}

; ── Hotkeys ───────────────────────────────────────────────────────
QNMD_RegisterHotkeys() {
    global QNMD_Enabled, QNMD_HotkeyToggle
    HotIf()
    try Hotkey(QNMD_HotkeyToggle, "Off")
    if !QNMD_Enabled
        return
    try Hotkey(QNMD_HotkeyToggle, (*) => QNMD_Toggle(), "On") ; "On": it may have just been turned Off
}

; Called from the About dialog's Plugins tab (SoundSwap-style config: Save applies without a
; reload). Persists then re-registers so Off/On and a new combo take effect immediately.
QNMD_SetEnabled(enabled) {
    global QNMD_Enabled, QNMD_HotkeyToggle
    QNMD_Enabled := enabled
    QNMD_WriteConfig(QNMD_Enabled, QNMD_HotkeyToggle)
    QNMD_RegisterHotkeys()
}

QNMD_ReregisterHotkey(newCombo) {
    global QNMD_Enabled, QNMD_HotkeyToggle
    HotIf()
    try Hotkey(QNMD_HotkeyToggle, "Off")
    QNMD_HotkeyToggle := newCombo
    QNMD_WriteConfig(QNMD_Enabled, QNMD_HotkeyToggle)
    QNMD_RegisterHotkeys()
}

#HotIf (qnmd.gui != "" && WinActive("ahk_id " qnmd.gui.Hwnd))
Esc::QNMD_Hide()
^+::QNMD_AdjustZoom(0.1)
^=::QNMD_AdjustZoom(0.1)
^NumpadAdd::QNMD_AdjustZoom(0.1)
^-::QNMD_AdjustZoom(-0.1)
^NumpadSub::QNMD_AdjustZoom(-0.1)
^0::QNMD_ResetZoom()
^Numpad0::QNMD_ResetZoom()
#HotIf

; ---- show / hide / toggle ---------------------------------------------------
QNMD_Toggle(*) {
    global qnmd
    if (qnmd.gui = "")
        QNMD_Create()
    if DllCall("IsWindowVisible", "ptr", qnmd.gui.Hwnd)
        QNMD_Hide()
    else
        QNMD_Show()
}

QNMD_Show(activate := true) {
    global qnmd, QNMD_DEFAULT_W, QNMD_DEFAULT_H
    g := qnmd.gui
    if IsSet(IsExcludedWindow) && IsExcludedWindow(g.Hwnd)
        return
    defaultGeom := "w" QNMD_DEFAULT_W " h" QNMD_DEFAULT_H
    g.Show((qnmd.geom != "" ? qnmd.geom : defaultGeom) (activate ? "" : " NoActivate"))
    if activate
        WinActivate("ahk_id " g.Hwnd)
    try qnmd.wvc.IsVisible := true
    try qnmd.wvc.Fill()
    if activate {
        try qnmd.wvc.MoveFocus(0)
        try qnmd.wv.ExecuteScriptAsync("QN.focus()")
    }
}

QNMD_Hide(*) {
    global qnmd
    g := qnmd.gui
    if (g = "" || !DllCall("IsWindowVisible", "ptr", g.Hwnd))
        return true
    if IsSet(IsExcludedWindow) && IsExcludedWindow(g.Hwnd)
        return true
    QNMD_SaveGeometry()
    try qnmd.wvc.IsVisible := false
    g.Hide()
    return true     ; consume Close so the GUI is never destroyed
}

; ---- construction ------------------------------------------------------------
QNMD_Create() {
    global qnmd, QNMD_USERDATA_DIR, QNMD_MIN_W, QNMD_MIN_H, QNMD_DEFAULT_W, QNMD_DEFAULT_H

    g := Gui("+AlwaysOnTop +Resize +MinSize" QNMD_MIN_W "x" QNMD_MIN_H, "QuickNote MD")
    if IsSet(IsExcludedWindow) && IsExcludedWindow(g.Hwnd)
        return
    g.MarginX := 0, g.MarginY := 0
    g.BackColor := "000000" ; zero-alpha glass surface beneath WebView2
    host := g.AddText("BackgroundTrans x0 y0 w" QNMD_DEFAULT_W " h" QNMD_DEFAULT_H)

    g.OnEvent("Size", QNMD_OnSize)
    g.OnEvent("Close", QNMD_Hide)
    g.OnEvent("Escape", QNMD_Hide)

    iconPath := QNMD_SELF_DIR "\assets\markdown.ico"
    if FileExist(iconPath) {
        try {
            hIconSmall := LoadPicture(iconPath, "Icon1 Small", &imgType1)
            hIconBig := LoadPicture(iconPath, "Icon1", &imgType2)
            SendMessage(0x0080, 0, hIconSmall, g.Hwnd)   ; WM_SETICON, ICON_SMALL (titlebar)
            SendMessage(0x0080, 1, hIconBig, g.Hwnd)     ; WM_SETICON, ICON_BIG (taskbar / alt-tab)
        }
    }

    qnmd.gui := g, qnmd.host := host
    QNMD_DetectTheme()
    QNMD_ApplyBackdrop(g.Hwnd, qnmd.dark)
    QNMD_RestoreGeometry()

    dllDir := QNMD_SELF_DIR "\vendor\WebView2\" (A_PtrSize = 8 ? "64bit" : "32bit")
    loaderDll := dllDir "\WebView2Loader.dll"

    try {
        wvc := WebView2.CreateControllerAsync(host.Hwnd, , QNMD_USERDATA_DIR, , loaderDll).await2()
    } catch as e {
        MsgBox(
            "QuickNote MD couldn't start the Edge WebView2 control.`n`n"
            "Error: " e.Message "`n`n"
            "Make sure the Microsoft Edge WebView2 Runtime is installed`n"
            "(it ships with Windows 10 21H2+ and Windows 11 by default).",
            "QuickNote MD", "Icon!"
        )
        ExitApp()
    }
    wv := wvc.CoreWebView2
    qnmd.wvc := wvc, qnmd.wv := wv
    wvc.DefaultBackgroundColor := 0x00000000

    wv.Settings.AreDefaultContextMenusEnabled := true

    qnmd.nc := wv.NavigationCompleted(QNMD_OnNavCompleted)
    qnmd.wmr := wv.WebMessageReceived(QNMD_OnWebMessage)
    qnmd.nwr := wv.NewWindowRequested(QNMD_OnNewWindowRequested)
    qnmd.ns := wv.NavigationStarting(QNMD_OnNavStarting)

    htmlPath := QNMD_SELF_DIR "\assets\editor.html"
    wv.Navigate("file:///" StrReplace(htmlPath, "\", "/"))
}

; ---- window event handlers ---------------------------------------------------
QNMD_OnSize(thisGui, minMax, winW, winH) {
    global qnmd
    if (minMax = -1 || qnmd.gui = "")   ; ignore minimize
        return
    if IsSet(IsExcludedWindow) && IsExcludedWindow(thisGui.Hwnd)
        return
    try qnmd.host.Move(0, 0, winW, winH)
    try qnmd.wvc.Fill()
}

QNMD_OnSettingChange(wParam, lParam, msg, hwnd) {
    global qnmd
    if (qnmd.gui = "")
        return
    was := qnmd.dark
    if (qnmd.themeMode = "auto")
        QNMD_DetectTheme()
    if (was != qnmd.dark)
        try qnmd.wv.ExecuteScriptAsync("QN.setTheme(" (qnmd.dark ? "true" : "false") ")")
    ; Transparency and accessibility changes also apply to manually selected themes.
    QNMD_ApplyBackdrop(qnmd.gui.Hwnd, qnmd.dark)
}

QNMD_OnBackdropChange(wParam, lParam, msg, hwnd) {
    global qnmd
    if (qnmd.gui = "" || hwnd != qnmd.gui.Hwnd)
        return
    ; Re-apply after DWM has finished handling the composition change.
    SetTimer(QNMD_RefreshBackdrop, -1)
}

; Windows paints Acrylic/Mica solid on inactive windows. Answering the deactivation
; with wParam=1 makes DWM keep drawing this window as active (focus still moves).
QNMD_OnNcActivate(wParam, lParam, msg, hwnd) {
    global qnmd
    if (!IsSet(qnmd) || qnmd.gui = "" || hwnd != qnmd.gui.Hwnd || wParam || !qnmd.backdrop)
        return
    if IsSet(IsExcludedWindow) && IsExcludedWindow(hwnd)
        return
    return DllCall("DefWindowProcW", "ptr", hwnd, "uint", msg, "ptr", 1, "ptr", lParam, "ptr")
}

QNMD_RefreshBackdrop() {
    global qnmd
    if (qnmd.gui != "")
        QNMD_ApplyBackdrop(qnmd.gui.Hwnd, qnmd.dark)
}

QNMD_InitPowerNotifications() {
    global qnmd
    ; Legacy Battery Saver and Windows 11 Energy Saver both suppress Acrylic.
    status := Buffer(12, 0)
    batterySaver := DllCall("GetSystemPowerStatus", "ptr", status) && NumGet(status, 3, "uchar") = 1
    qnmd.powerSaving := Map("{E00958C0-C213-4ACE-AC77-FECCED2EEEA5}", batterySaver,
        "{550E8400-E29B-41D4-A716-446655440000}", false)
    qnmd.powerNotifications := []
    for setting, _ in qnmd.powerSaving {
        guid := Buffer(16, 0)
        DllCall("ole32\CLSIDFromString", "wstr", setting, "ptr", guid)
        handle := DllCall("RegisterPowerSettingNotification", "ptr", A_ScriptHwnd, "ptr", guid, "uint", 0, "ptr")
        if handle
            qnmd.powerNotifications.Push(handle)
    }
}

QNMD_ClearPowerNotifications(*) {
    global qnmd
    for handle in qnmd.powerNotifications
        DllCall("UnregisterPowerSettingNotification", "ptr", handle)
}

QNMD_OnPowerChange(wParam, lParam, msg, hwnd) {
    global qnmd
    ; POWERBROADCAST_SETTING contains GUID, DWORD length, then DWORD state.
    if (wParam != 0x8013 || !lParam || NumGet(lParam, 16, "uint") != 4)
        return
    guidText := Buffer(78, 0)
    DllCall("ole32\StringFromGUID2", "ptr", lParam, "ptr", guidText, "int", 39)
    setting := StrGet(guidText)
    if !qnmd.powerSaving.Has(setting)
        return
    qnmd.powerSaving[setting] := NumGet(lParam, 20, "uint") != 0
    if (qnmd.gui != "")
        QNMD_ApplyBackdrop(qnmd.gui.Hwnd, qnmd.dark)
}

; ---- WebView2 <-> AHK bridge --------------------------------------------------
QNMD_OnNavCompleted(sender, args) {
    global qnmd, QNMD_NOTE_FILE
    if !args.IsSuccess
        return
    content := ""
    try content := FileExist(QNMD_NOTE_FILE) ? FileRead(QNMD_NOTE_FILE, "UTF-8") : ""
    try qnmd.wv.ExecuteScriptAsync("QN.setTheme(" (qnmd.dark ? "true" : "false") ")")
    QNMD_PushBackdrop()
    try qnmd.wv.ExecuteScriptAsync("QN.loadNote(" QNMD_JSStr(content) ")")
    qnmd.ready := true
}

QNMD_OnWebMessage(sender, args) {
    global QNMD_NOTE_FILE
    try {
        text := args.TryGetWebMessageAsString()
        if (text = "__QNMD_HIDE__") {
            QNMD_Hide()
            return
        }
        if (InStr(text, "__QNMD_OPEN_URL__:") = 1) {
            targetUrl := SubStr(text, 19)
            if (targetUrl != "")
                try Run(targetUrl)
            return
        }
        f := FileOpen(QNMD_NOTE_FILE, "w", "UTF-8")
        f.Write(text)
        f.Close()
    } catch Any {
        ; saving is best-effort; never interrupt the user
    }
}

QNMD_OnNewWindowRequested(sender, args) {
    args.Handled := true
    targetUri := args.Uri
    if (targetUri != "")
        try Run(targetUri)
}

QNMD_OnNavStarting(sender, args) {
    uri := args.Uri
    if InStr(uri, "editor.html")
        return
    args.Cancel := true
    try Run(uri)
}

; Escape a raw string into a double-quoted JS string literal argument.
QNMD_JSStr(s) {
    s := StrReplace(s, "\", "\\")
    s := StrReplace(s, '"', '\"')
    s := StrReplace(s, "`r`n", "\n")
    s := StrReplace(s, "`n", "\n")
    s := StrReplace(s, "`r", "\n")
    return '"' s '"'
}

; ---- theming ------------------------------------------------------------------
QNMD_DetectTheme() {
    global qnmd, QNMD_INI
    try {
        savedMode := IniRead(QNMD_INI, "theme", "mode", "auto")
        qnmd.themeMode := savedMode
    } catch Any {
        qnmd.themeMode := "auto"
    }

    if (qnmd.themeMode = "dark") {
        qnmd.dark := true
    } else if (qnmd.themeMode = "light") {
        qnmd.dark := false
    } else {
        qnmd.themeMode := "auto"
        try {
            v := RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "AppsUseLightTheme")
            qnmd.dark := (v = 0)
        } catch Any {
            qnmd.dark := true
        }
    }
}

QNMD_SetThemeMode(mode) {
    global qnmd, QNMD_INI
    qnmd.themeMode := mode
    if (mode = "dark") {
        qnmd.dark := true
    } else if (mode = "light") {
        qnmd.dark := false
    } else {
        qnmd.themeMode := "auto"
        try {
            v := RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "AppsUseLightTheme")
            qnmd.dark := (v = 0)
        } catch Any {
            qnmd.dark := true
        }
    }

    try IniWrite(qnmd.themeMode, QNMD_INI, "theme", "mode")
    QNMD_UpdateThemeMenu()
    if (qnmd.gui != "")
        QNMD_ApplyBackdrop(qnmd.gui.Hwnd, qnmd.dark)
    if (qnmd.wv != "")
        try qnmd.wv.ExecuteScriptAsync("QN.setTheme(" (qnmd.dark ? "true" : "false") ")")
}

QNMD_ToggleTheme(*) {
    global qnmd
    nextMode := qnmd.dark ? "light" : "dark"
    QNMD_SetThemeMode(nextMode)
}

; "acrylic" (blurs what is behind), "mica" (wallpaper tint) or "normal" (solid, lowest GPU use).
QNMD_SetBackdropMode(mode) {
    global qnmd, QNMD_INI
    qnmd.backdropMode := (mode = "mica" || mode = "normal") ? mode : "acrylic"
    try IniWrite(qnmd.backdropMode, QNMD_INI, "theme", "backdrop")
    if (qnmd.gui != "")
        QNMD_ApplyBackdrop(qnmd.gui.Hwnd, qnmd.dark)
}

; ---- Acrylic tint --------------------------------------------------------------
; The colour layered over Acrylic, per theme. Transparency is 0-80 percent.
; Windows fixes the blur strength, so there is no blur setting.
QNMD_TintDefault(theme) {
    return theme = "dark" ? { color: "#170a22", transparency: 38 } : { color: "#eaf3ec", transparency: 25 }
}

QNMD_TintValid(color, transparency) {
    return RegExMatch(color, "i)^#[0-9a-f]{6}$") && IsInteger(transparency) && transparency >= 0 && transparency <= 80
}

QNMD_LoadTint() {
    global qnmd, QNMD_INI
    qnmd.tint := Map()
    for theme in ["dark", "light"] {
        tint := QNMD_TintDefault(theme)
        try {
            color := IniRead(QNMD_INI, "tint", theme "Color", tint.color)
            transparency := IniRead(QNMD_INI, "tint", theme "Transparency", tint.transparency)
            if QNMD_TintValid(color, transparency)
                tint := { color: color, transparency: Integer(transparency) }
        }
        qnmd.tint[theme] := tint
    }
}

; Applies to the theme currently showing.
QNMD_SetTint(color, transparency) {
    global qnmd, QNMD_INI
    if !QNMD_TintValid(color, transparency)
        return false
    theme := qnmd.dark ? "dark" : "light"
    qnmd.tint[theme] := { color: color, transparency: Integer(transparency) }
    try {
        IniWrite(color, QNMD_INI, "tint", theme "Color")
        IniWrite(Integer(transparency), QNMD_INI, "tint", theme "Transparency")
    }
    QNMD_PushBackdrop()
    return true
}

QNMD_ResetTint() {
    global qnmd
    tint := QNMD_TintDefault(qnmd.dark ? "dark" : "light")
    QNMD_SetTint(tint.color, tint.transparency)
}

QNMD_ResetAllTints() {
    global qnmd, QNMD_INI
    for theme in ["dark", "light"]
        qnmd.tint[theme] := QNMD_TintDefault(theme)
    try IniDelete(QNMD_INI, "tint")
    QNMD_PushBackdrop()
}

; Tells the page which backdrop is active; only Acrylic takes the user's tint.
QNMD_PushBackdrop() {
    global qnmd
    if (qnmd.wv = "")
        return
    css := ""
    if (qnmd.backdrop && qnmd.backdropMode = "acrylic") {
        tint := qnmd.tint[qnmd.dark ? "dark" : "light"]
        rgb := Integer("0x" SubStr(tint.color, 2))
        css := Format("rgba({}, {}, {}, {:.2f})", rgb >> 16, (rgb >> 8) & 255, rgb & 255, 1 - tint.transparency / 100)
    }
    mica := qnmd.backdropMode = "mica"
    try qnmd.wv.ExecuteScriptAsync("QN.setBackdrop(" (qnmd.backdrop ? "true" : "false") ", " (mica ? "true" : "false") ", '" css "')")
}

; ---- zoom scaling ------------------------------------------------------------
QNMD_AdjustZoom(delta) {
    global qnmd
    if (qnmd.wvc = "")
        return
    try {
        currentZoom := qnmd.wvc.ZoomFactor
        newZoom := Round(Min(Max(currentZoom + delta, 0.5), 3.0), 2)
        qnmd.wvc.ZoomFactor := newZoom
    }
}

QNMD_ResetZoom() {
    global qnmd
    if (qnmd.wvc != "")
        try qnmd.wvc.ZoomFactor := 1.0
}

; ---- persistence ----------------------------------------------------------------
QNMD_SaveGeometry(*) {
    global qnmd, QNMD_INI, QNMD_MIN_W, QNMD_MIN_H
    if (qnmd.gui = "")
        return
    try {
        if DllCall("IsWindowVisible", "ptr", qnmd.gui.Hwnd) {
            qnmd.gui.GetPos(&winX, &winY, &winW, &winH)
            winW := Max(winW, QNMD_MIN_W), winH := Max(winH, QNMD_MIN_H)
            winX := Min(Max(winX, 0), A_ScreenWidth - 100)
            winY := Min(Max(winY, 0), A_ScreenHeight - 100)
            qnmd.geom := "x" winX " y" winY " w" winW " h" winH
            IniWrite(winX, QNMD_INI, "window", "x")
            IniWrite(winY, QNMD_INI, "window", "y")
            IniWrite(winW, QNMD_INI, "window", "w")
            IniWrite(winH, QNMD_INI, "window", "h")
        }
    } catch Any {
    }
}

QNMD_RestoreGeometry() {
    global qnmd, QNMD_INI, QNMD_MIN_W, QNMD_MIN_H
    qnmd.geom := ""
    try {
        winX := IniRead(QNMD_INI, "window", "x", "")
        winY := IniRead(QNMD_INI, "window", "y", "")
        winW := IniRead(QNMD_INI, "window", "w", "")
        winH := IniRead(QNMD_INI, "window", "h", "")
        if (winX != "" && winY != "" && winW != "" && winH != "") {
            winW := Max(winW + 0, QNMD_MIN_W), winH := Max(winH + 0, QNMD_MIN_H)
            winX := Min(Max(winX + 0, 0), A_ScreenWidth - 100)
            winY := Min(Max(winY + 0, 0), A_ScreenHeight - 100)
            qnmd.geom := "x" winX " y" winY " w" winW " h" winH
        }
    } catch Any {
    }
}

; ---- tray menu ------------------------------------------------------------------
QNMD_BuildMenu(parentMenu) {
    pluginMenu := Menu()
    pluginMenu.Add("Show / Hide", QNMD_Toggle)
    pluginMenu.Add("Theme Mode", QNMD_CreateThemeMenu())
    parentMenu.Add("QuickNote MD", pluginMenu)
}

QNMD_CreateThemeMenu() {
    global qnmd
    QNMD_DetectTheme()
    modeMenu := Menu()
    modeMenu.Add("Auto (Follow Windows)", (*) => QNMD_SetThemeMode("auto"), "Radio")
    modeMenu.Add("Light", (*) => QNMD_SetThemeMode("light"), "Radio")
    modeMenu.Add("Dark", (*) => QNMD_SetThemeMode("dark"), "Radio")
    qnmd.themeMenu := modeMenu
    QNMD_UpdateThemeMenu()
    return modeMenu
}

QNMD_UpdateThemeMenu() {
    global qnmd
    if (qnmd.themeMenu = "")
        return
    for mode, label in Map("auto", "Auto (Follow Windows)", "light", "Light", "dark", "Dark") {
        if (qnmd.themeMode = mode)
            qnmd.themeMenu.Check(label)
        else
            qnmd.themeMenu.Uncheck(label)
    }
}

if QNMD_IsStandalone {
    ThemeMenu := QNMD_CreateThemeMenu()

    A_TrayMenu.Delete()
    A_TrayMenu.Add("Show / Hide QuickNote MD`tWin+Alt+M", QNMD_Toggle)
    A_TrayMenu.Add("Toggle Light/Dark Theme", QNMD_ToggleTheme)
    A_TrayMenu.Add("Theme Mode", ThemeMenu)
    A_TrayMenu.Add("Open notes folder", (*) => Run(QNMD_DIR))
    A_TrayMenu.Add()
    A_TrayMenu.Add("Reload script", (*) => Reload())
    A_TrayMenu.Add("Exit", (*) => ExitApp())
    A_TrayMenu.Default := "Show / Hide QuickNote MD`tWin+Alt+M"
    if FileExist(QNMD_SELF_DIR "\assets\markdown.ico")
        TraySetIcon(QNMD_SELF_DIR "\assets\markdown.ico")
    else
        TraySetIcon("shell32.dll", 174)
    A_IconTip := "QuickNote MD (Win+Alt+M)"
}

QNMD_ApplyBackdrop(hwnd, isDark) {
    global qnmd
    if IsSet(IsExcludedWindow) && IsExcludedWindow(hwnd)
        return
    qnmd.backdrop := false
    try {
        ; DWMWA_USE_IMMERSIVE_DARK_MODE = 20
        darkVal := isDark ? 1 : 0
        DllCall("dwmapi\DwmSetWindowAttribute", "ptr", hwnd, "int", 20, "int*", darkVal, "uint", 4)

        if (qnmd.backdropMode = "normal" || !QNMD_CanUseBackdrop()) {
            ; DWMSBT_NONE = 1
            DllCall("dwmapi\DwmSetWindowAttribute", "ptr", hwnd, "int", 38, "int*", 1, "uint", 4)
            QNMD_PushBackdrop()
            return
        }

        ; DWMSBT_MAINWINDOW = 2: Mica. DWMSBT_TRANSIENTWINDOW = 3: Desktop Acrylic (Windows 11 22H2+).
        ; Extend glass through the client area; never layer/fade the whole window.
        margins := Buffer(16, 0)
        NumPut("int", -1, margins)
        frameResult := DllCall("dwmapi\DwmExtendFrameIntoClientArea", "ptr", hwnd, "ptr", margins, "int")
        backdropType := qnmd.backdropMode = "mica" ? 2 : 3
        backdropResult := DllCall("dwmapi\DwmSetWindowAttribute", "ptr", hwnd, "int", 38, "int*", backdropType, "uint", 4, "int")
        qnmd.backdrop := (frameResult = 0 && backdropResult = 0)
    }
    ; Unsupported systems keep the page's solid theme background.
    if (qnmd.wv != "")
        QNMD_PushBackdrop()
}

QNMD_CanUseBackdrop() {
    global qnmd
    for _, saving in qnmd.powerSaving {
        if saving
            return false
    }
    try {
        if !RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "EnableTransparency", 1)
            return false
    }
    highContrast := Buffer(A_PtrSize = 8 ? 16 : 12, 0)
    NumPut("uint", highContrast.Size, highContrast)
    if DllCall("SystemParametersInfo", "uint", 0x42, "uint", highContrast.Size, "ptr", highContrast, "uint", 0)
        && (NumGet(highContrast, 4, "uint") & 1)
        return false
    return true
}
