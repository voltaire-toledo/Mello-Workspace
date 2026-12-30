#Requires AutoHotkey v2.0
; ╭════════════════════════════════════════════════════════════════════════════╮
; ║  DLG-SETTINGS.AHK                                                          ║
; ║  WebView2 Settings Dialog for Mello-Workspace 0.6                          ║
; ╰════════════════════════════════════════════════════════════════════════════╯

global MWS_SettingsDlg := { gui: "", host: "", wvc: "", wv: "", wmr: "", visible: false }
global MWS_ShortcutRecording := ""

ShowSettingsDialog(*) {
    global MWS_SettingsDlg
    if (MWS_SettingsDlg.gui != "") {
        MWS_SettingsDlg.visible := true
        try MWS_SettingsDlg.wvc.IsVisible := true
        MWS_SettingsDlg.gui.Show() ; keeps the size the user chose
        SettingsDialogPushState(true)
        return
    }

    dlgW := 760, dlgH := 660
    g := Gui("-Caption +Border +Resize -MaximizeBox +MinSize520x420", "Mello Workspace · Settings")
    SetDialogWindowIcons(g.Hwnd)
    g.MarginX := 0, g.MarginY := 0
    g.BackColor := "202629"
    host := g.AddText("x0 y0 w" dlgW " h" dlgH)

    g.OnEvent("Close", SettingsDialogClose)
    g.OnEvent("Escape", SettingsDialogClose)
    g.OnEvent("Size", SettingsDialogOnSize)

    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 33, "Int*", 2, "Int", 4)

    g.Show("w" dlgW " h" dlgH " Center")

    userDataDir := SettingsStoreDir() "\webview2-ui"
    loaderDll := A_ScriptDir "\vendor\WebView2\" (A_PtrSize = 8 ? "64bit" : "32bit") "\WebView2Loader.dll"

    try {
        wvc := WebView2.CreateControllerAsync(host.Hwnd, , userDataDir, , loaderDll).await2()
    } catch as e {
        g.Destroy()
        MsgBox("Unable to open Settings dialog (WebView2 error): " e.Message, "Mello-Workspace", "Icon!")
        return
    }

    wv := wvc.CoreWebView2
    ; Lets CSS "app-region: drag" move the window; WebView2 holds the mouse otherwise.
    try wv.Settings.IsNonClientRegionSupportEnabled := true
    wv.Settings.AreDefaultContextMenusEnabled := false
    wv.Settings.AreDevToolsEnabled := false

    MWS_SettingsDlg.gui := g
    MWS_SettingsDlg.host := host
    MWS_SettingsDlg.wvc := wvc
    MWS_SettingsDlg.wv := wv
    MWS_SettingsDlg.visible := true
    MWS_SettingsDlg.wmr := wv.WebMessageReceived(SettingsDialogOnMessage)

    htmlPath := A_ScriptDir "\assets\ui\settings.html"
    wv.Navigate("file:///" StrReplace(htmlPath, "\", "/"))
}

SettingsDialogOnSize(thisGui, minMax, winW, winH) {
    global MWS_SettingsDlg
    if (minMax = -1 || MWS_SettingsDlg.gui = "")
        return
    try MWS_SettingsDlg.host.Move(0, 0, winW, winH)
    try MWS_SettingsDlg.wvc.Fill()
}

SettingsDialogClose(*) {
    global MWS_SettingsDlg
    SettingsDialogEndShortcutRecording()
    MWS_SettingsDlg.visible := false
    if (MWS_SettingsDlg.gui != "") {
        try MWS_SettingsDlg.wvc.IsVisible := false
        MWS_SettingsDlg.gui.Hide()
    }
    return true
}

SettingsDialogOnMessage(sender, args) {
    global MWS_SettingsDlg, StartupSound, IsStartupSoundDisabled, sound_file_startrun, sounds_path
    global IsOfficeKeyNeutralized, IsCopilotWinCDisabled, trayitem_disablestartupsound, trayitem_disablestartupsound_ico
    global traymenu_icon_checked, traymenu_icon_unchecked
    raw := args.TryGetWebMessageAsString()
    if (raw = "")
        return
    msg := ""
    try msg := JsonParse(raw)
    if !(msg is Map) || !msg.Has("type")
        return

    msgType := msg["type"]
    if (msgType = "ready") {
        SettingsDialogPushState(true)
    } else if (msgType = "drag") {
        try PostMessage(0x00A1, 2, 0, , MWS_SettingsDlg.gui.Hwnd)
    } else if (msgType = "minimize") {
        try MWS_SettingsDlg.gui.Minimize()
    } else if (msgType = "close") {
        SettingsDialogClose()
    } else if (msgType = "openUrl" && msg.Has("url")) {
        url := String(msg["url"])
        if RegExMatch(url, "^https?://")
            try Run(url)
    } else if (msgType = "openSettingsDir") {
        try Run("explorer.exe " SettingsStoreDir())
    } else if (msgType = "previewStartupSound" && msg.Has("sound")) {
        sound := String(msg["sound"])
        ; Only preview choices offered by the dialog, inside the bundled sounds directory.
        if (sound = "felt.wav" || sound = "marimba.wav" || sound = "sbowl.wav" || sound = "synth_swell.wav") {
            soundPath := sounds_path . sound
            if FileExist(soundPath)
                try SoundPlay(soundPath)
        }
    } else if (msgType = "saveGeneral") {
        launchStartup := _ActionToBool(msg.Has("launchAtStartup") ? msg["launchAtStartup"] : false)
        startSound := msg.Has("startupSound") ? String(msg["startupSound"]) : "synth_swell.wav"
        if (startSound = "")
            startSound := "none"
        neutOffice := _ActionToBool(msg.Has("neutralizeOfficeKey") ? msg["neutralizeOfficeKey"] : true)
        disCopilot := _ActionToBool(msg.Has("disableCopilotWinC") ? msg["disableCopilotWinC"] : false)
        StartupSound := startSound
        IsStartupSoundDisabled := (startSound = "none")
        sound_file_startrun := IsStartupSoundDisabled ? "" : (sounds_path . StartupSound)
        IsOfficeKeyNeutralized := neutOffice
        IsCopilotWinCDisabled := disCopilot
        try SetRunAtStartup(launchStartup)
        SettingsStoreSet("general", "startupSound", StartupSound, false)
        SettingsStoreSet("general", "disableStartupSound", JsonBool(IsStartupSoundDisabled), false)
        SettingsStoreSet("general", "neutralizeOfficeKey", JsonBool(neutOffice), false)
        SettingsStoreSet("general", "disableCopilotWinC", JsonBool(disCopilot), true)
        try RegWrite(StartupSound, "REG_SZ", "HKCU\Software\Mello-Workspace", "StartupSound")
        try RegWrite(IsStartupSoundDisabled ? 1 : 0, "REG_DWORD", "HKCU\Software\Mello-Workspace", "DisableStartupSound")
        try RegWrite(disCopilot ? 1 : 0, "REG_DWORD", "HKCU\Software\Mello-Workspace", "DisableCopilotWinC")
        trayitem_disablestartupsound_ico := IsStartupSoundDisabled ? traymenu_icon_checked : traymenu_icon_unchecked
        try SetMenuIcon(A_TrayMenu, trayitem_disablestartupsound, trayitem_disablestartupsound_ico)
        try ApplyOfficeKeyNeutralization(neutOffice)
        SettingsDialogToast("General settings saved")
        SettingsDialogPushState()
    } else if (msgType = "beginShortcutRecording") {
        ok := SettingsDialogBeginShortcutRecording()
        SettingsDialogSend(Map("type", "shortcutRecordingReady", "ok", JsonBool(ok), "token", msg.Has("token") ? msg["token"] : 0))
    } else if (msgType = "endShortcutRecording") {
        SettingsDialogEndShortcutRecording()
    } else if (msgType = "setRecordedBinding" && msg.Has("id")) {
        id := String(msg["id"])
        key := msg.Has("key") ? String(msg["key"]) : ""
        SettingsDialogEndShortcutRecording()
        ok := (id = "plugin.quickNoteMd") ? SettingsDialogSetQnmdHotkey(key) : ActionRegistrySetBinding(id, key, key != "")
        SettingsDialogSend(Map("type", "recordedBindingResult", "id", id, "ok", JsonBool(ok), "token", msg.Has("token") ? msg["token"] : 0))
        SettingsDialogPushState()
    } else if (msgType = "setBinding" && msg.Has("id")) {
        id := String(msg["id"])
        key := msg.Has("key") ? String(msg["key"]) : ""
        enabled := msg.Has("enabled") ? _ActionToBool(msg["enabled"]) : true
        ok := ActionRegistrySetBinding(id, key, enabled)
        SettingsDialogToast(ok ? "Binding updated live" : "Shortcut invalid or already assigned; previous binding kept")
        SettingsDialogPushState()
    } else if (msgType = "resetBinding" && msg.Has("id")) {
        id := String(msg["id"])
        ok := (id = "plugin.quickNoteMd") ? SettingsDialogSetQnmdHotkey("#!m") : ActionRegistryResetBinding(id)
        SettingsDialogToast(ok ? "Reset to default" : "Default shortcut conflicts; previous binding kept")
        SettingsDialogPushState()
    } else if (msgType = "setCustomHotstring" && msg.Has("trigger")) {
        trig := String(msg["trigger"])
        rep := msg.Has("replacement") ? String(msg["replacement"]) : ""
        opts := msg.Has("options") ? String(msg["options"]) : "*"
        en := msg.Has("enabled") ? _ActionToBool(msg["enabled"]) : true
        ActionRegistrySetCustomHotstring(trig, rep, opts, en)
        SettingsDialogToast("Custom hotstring added")
        SettingsDialogPushState()
    } else if (msgType = "deleteCustomHotstring" && msg.Has("trigger")) {
        ActionRegistryDeleteCustomHotstring(String(msg["trigger"]))
        SettingsDialogToast("Custom hotstring removed")
        SettingsDialogPushState()
    } else if (msgType = "savePluginQnmd") {
        en := msg.Has("enabled") ? _ActionToBool(msg["enabled"]) : true
        hk := IsSet(QNMD_HotkeyToggle) ? QNMD_HotkeyToggle : "#!m"
        themeMode := msg.Has("themeMode") ? String(msg["themeMode"]) : "auto"
        rec := Map()
        rec["enabled"] := JsonBool(en)
        rec["hotkey"] := hk
        rec["themeMode"] := themeMode
        SettingsStoreSet("plugins", "quickNoteMd", rec, true)
        if IsSet(QNMD_SetEnabled)
            try QNMD_SetEnabled(en)
        if IsSet(QNMD_SetThemeMode)
            try QNMD_SetThemeMode(themeMode)
        if IsSet(QNMD_SetBackdropMode)
            try QNMD_SetBackdropMode(msg.Has("backdropMode") ? String(msg["backdropMode"]) : "acrylic")
        SettingsDialogToast("QuickNoteMD updated")
        SettingsDialogPushState()
    } else if (msgType = "setQnmdTint" && msg.Has("color") && msg.Has("transparency")) {
        ; Sent while the slider moves: no toast or state push.
        if IsSet(QNMD_SetTint)
            try QNMD_SetTint(String(msg["color"]), msg["transparency"])
    } else if (msgType = "resetQnmdTint") {
        if IsSet(QNMD_ResetTint)
            try QNMD_ResetTint()
        SettingsDialogPushState()
    } else if (msgType = "resetQnmdAll") {
        SettingsDialogResetQnmd()
        SettingsDialogPushState()
    } else if (msgType = "openSoundSwapConfig") {
        if IsSet(SWAP_OpenConfigWindowFromTray)
            try SWAP_OpenConfigWindowFromTray()
    } else if (msgType = "savePluginSoundSwap") {
        en := msg.Has("enabled") ? _ActionToBool(msg["enabled"]) : true
        micHk := msg.Has("micHotkey") ? String(msg["micHotkey"]) : "#!F11"
        outHk := msg.Has("outHotkey") ? String(msg["outHotkey"]) : "#!F12"
        rec := Map()
        rec["enabled"] := JsonBool(en)
        rec["micHotkey"] := micHk
        rec["outHotkey"] := outHk
        SettingsStoreSet("plugins", "soundSwap", rec, true)
        SettingsDialogToast("SoundSwap settings saved")
        SettingsDialogPushState()
    }
}

; QuickNoteMD owns its hotkey (config.ini), so it is not a registry action.
; An empty key clears the hotkey.
SettingsDialogSetQnmdHotkey(key) {
    global QNMD_HotkeyToggle
    if !IsSet(QNMD_ReregisterHotkey)
        return false
    unchanged := key != "" && _ActionCanonicalHotkey(key) = _ActionCanonicalHotkey(QNMD_HotkeyToggle)
    if (key != "" && !unchanged && !_ActionCanUseHotkey("plugin.quickNoteMd", key))
        return false
    QNMD_ReregisterHotkey(key)
    return true
}

; Back to defaults: enabled, hotkey, theme, backdrop and both tints. Notes and window
; position are left alone.
SettingsDialogResetQnmd() {
    if !IsSet(QNMD_SetEnabled)
        return
    hotkeyOk := SettingsDialogSetQnmdHotkey("#!m")
    QNMD_SetEnabled(true)
    QNMD_SetThemeMode("auto")
    QNMD_SetBackdropMode("acrylic")
    QNMD_ResetAllTints()
    rec := Map()
    rec["enabled"] := JsonBool(true)
    rec["hotkey"] := QNMD_HotkeyToggle
    rec["themeMode"] := "auto"
    SettingsStoreSet("plugins", "quickNoteMd", rec, true)
    SettingsDialogToast(hotkeyOk ? "QuickNoteMD reset to defaults" : "Reset, but Win+Alt+M is taken; hotkey unchanged")
}

; Suspend normal hotkeys while the WebView captures a shortcut. Suspend-exempt
; registry bindings need to be disabled explicitly and restored on every exit.
SettingsDialogBeginShortcutRecording() {
    global MWS_ShortcutRecording, MWS_ActiveBindings, MWS_ActionCatalog
    if IsObject(MWS_ShortcutRecording)
        return true
    state := { wasSuspended: A_IsSuspended, disabled: [] }
    MWS_ShortcutRecording := state
    try {
        HotIf()
        for id, binding in MWS_ActiveBindings {
            if (binding.type = "hotkey" && MWS_ActionCatalog[id].suspendExempt) {
                Hotkey(binding.key, "Off")
                state.disabled.Push(binding.key)
            }
        }
        if !state.wasSuspended
            Suspend(true)
        return true
    } catch {
        SettingsDialogEndShortcutRecording()
        return false
    }
}

SettingsDialogEndShortcutRecording() {
    global MWS_ShortcutRecording
    if !IsObject(MWS_ShortcutRecording)
        return
    state := MWS_ShortcutRecording
    MWS_ShortcutRecording := ""
    HotIf()
    for key in state.disabled
        try Hotkey(key, "On")
    if (!state.wasSuspended && A_IsSuspended)
        Suspend(false)
}

SettingsDialogSend(payload) {
    global MWS_SettingsDlg
    if (MWS_SettingsDlg.visible && MWS_SettingsDlg.wv != "")
        try MWS_SettingsDlg.wv.PostWebMessageAsJson(JsonStringify(payload))
}

SettingsDialogPushState(opening := false) {
    global MWS_SettingsDlg, thisapp_version, StartupSound, IsStartupSoundDisabled, IsOfficeKeyNeutralized, IsCopilotWinCDisabled
    if (!MWS_SettingsDlg.visible || MWS_SettingsDlg.wv = "")
        return

    cfg := SettingsStoreLoad()

    general := Map()
    general["launchAtStartup"] := JsonBool(IsRunAtStartupEnabled())
    general["startupSound"] := StartupSound
    general["disableStartupSound"] := JsonBool(IsStartupSoundDisabled)
    general["neutralizeOfficeKey"] := JsonBool(IsOfficeKeyNeutralized)
    general["disableCopilotWinC"] := JsonBool(IsCopilotWinCDisabled)

    qnmdCfg := Map()
    qnmdCfg["enabled"] := JsonBool(IsSet(QNMD_Enabled) ? QNMD_Enabled : true)
    qnmdCfg["hotkey"] := IsSet(QNMD_HotkeyToggle) ? QNMD_HotkeyToggle : "#!m"
    qnmdCfg["themeMode"] := (IsSet(qnmd) && HasProp(qnmd, "themeMode")) ? qnmd.themeMode : "auto"

    qnmdCfg["backdropMode"] := (IsSet(qnmd) && HasProp(qnmd, "backdropMode")) ? qnmd.backdropMode : "acrylic"

    if (IsSet(qnmd) && HasProp(qnmd, "tint")) {
        theme := qnmd.dark ? "dark" : "light"
        qnmdCfg["tintTheme"] := theme
        qnmdCfg["tintColor"] := qnmd.tint[theme].color
        qnmdCfg["tintTransparency"] := qnmd.tint[theme].transparency
    }

    ssCfg := Map()
    ssCfg["enabled"] := JsonBool(true)
    ssCfg["micHotkey"] := "#!F11"
    ssCfg["outHotkey"] := "#!F12"
    if (cfg.Has("plugins") && cfg["plugins"] is Map && cfg["plugins"].Has("soundSwap") && cfg["plugins"]["soundSwap"] is Map) {
        savedSs := cfg["plugins"]["soundSwap"]
        if savedSs.Has("enabled")
            ssCfg["enabled"] := savedSs["enabled"]
        if savedSs.Has("micHotkey")
            ssCfg["micHotkey"] := savedSs["micHotkey"]
        if savedSs.Has("outHotkey")
            ssCfg["outHotkey"] := savedSs["outHotkey"]
    }

    plugins := Map()
    plugins["quickNoteMd"] := qnmdCfg
    plugins["soundSwap"] := ssCfg

    sysinfo := Map()
    sysinfo["version"] := thisapp_version
    sysinfo["ahkVersion"] := A_AhkVersion
    sysinfo["ram"] := IsSet(AboutFormatWorkingSet) ? AboutFormatWorkingSet() : "N/A"
    sysinfo["settingsPath"] := SettingsStorePath()

    payload := Map()
    payload["type"] := "state"
    if opening {
        try MWS_SettingsDlg.wvc.MoveFocus(0)
        payload["opening"] := JsonBool(true)
    }
    payload["general"] := general
    payload["plugins"] := plugins
    payload["actions"] := ActionRegistryList()
    payload["customHotstrings"] := (cfg.Has("customHotstrings") && cfg["customHotstrings"] is Map) ? cfg["customHotstrings"] : Map()
    payload["fileHotstrings"] := HotstringFileList(A_ScriptDir "\custom\.mslrc.ahk")
    payload["sysinfo"] := sysinfo

    try MWS_SettingsDlg.wv.PostWebMessageAsJson(JsonStringify(payload))
}

SettingsDialogToast(message) {
    global MWS_SettingsDlg
    if (MWS_SettingsDlg.wv = "")
        return
    payload := Map()
    payload["type"] := "toast"
    payload["message"] := message
    try MWS_SettingsDlg.wv.PostWebMessageAsJson(JsonStringify(payload))
}
