#Requires AutoHotkey v2.0
; ╭════════════════════════════════════════════════════════════════════════════╮
; ║  DLG-ABOUT.AHK                                                             ║
; ║  WebView2 About Dialog for Mello-Workspace 0.6                             ║
; ╰════════════════════════════════════════════════════════════════════════════╯

global MWS_AboutDlg := { gui: "", host: "", wvc: "", wv: "", wmr: "", visible: false }

; Cache the small and large HICONs for the lifetime of both dialogs.
SetDialogWindowIcons(hwnd) {
    global app_ico
    static icons := Map()
    for sizeId, metric in [49, 11] { ; SM_CXSMICON, SM_CXICON
        if !icons.Has(sizeId) {
            size := SysGet(metric)
            icon := DllCall("user32\LoadImageW", "Ptr", 0, "Str", app_ico, "UInt", 1,
                "Int", size, "Int", size, "UInt", 0x0010, "Ptr") ; IMAGE_ICON, LR_LOADFROMFILE
            if !icon
                continue
            icons[sizeId] := icon
        }
        SendMessage(0x0080, sizeId - 1, icons[sizeId], hwnd) ; WM_SETICON, small then large
    }
}

ShowAboutDialog(*) {
    global MWS_AboutDlg
    if (MWS_AboutDlg.gui != "") {
        MWS_AboutDlg.visible := true
        try MWS_AboutDlg.wvc.IsVisible := true
        MWS_AboutDlg.gui.Show("w420 h580 Center")
        AboutDialogPushStats()
        SetTimer(AboutDialogPushStats, 1000)
        return
    }

    dlgW := 420, dlgH := 580
    g := Gui("-Caption +Border -Resize -MaximizeBox", "Mello Workspace · About")
    SetDialogWindowIcons(g.Hwnd)
    g.MarginX := 0, g.MarginY := 0
    g.BackColor := "202629"
    host := g.AddText("x0 y0 w" dlgW " h" dlgH)

    g.OnEvent("Close", AboutDialogClose)
    g.OnEvent("Escape", AboutDialogClose)

    ; Apply Windows 11 rounded corners when supported
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 33, "Int*", 2, "Int", 4)

    g.Show("w" dlgW " h" dlgH " Center")

    userDataDir := SettingsStoreDir() "\webview2-ui"
    loaderDll := A_ScriptDir "\vendor\WebView2\" (A_PtrSize = 8 ? "64bit" : "32bit") "\WebView2Loader.dll"

    try {
        wvc := WebView2.CreateControllerAsync(host.Hwnd, , userDataDir, , loaderDll).await2()
    } catch as e {
        g.Destroy()
        MsgBox("Unable to open About dialog (WebView2 error): " e.Message, "Mello-Workspace", "Icon!")
        return
    }

    wv := wvc.CoreWebView2
    ; Lets CSS "app-region: drag" move the window; WebView2 holds the mouse otherwise.
    try wv.Settings.IsNonClientRegionSupportEnabled := true
    wv.Settings.AreDefaultContextMenusEnabled := false
    wv.Settings.AreDevToolsEnabled := false

    MWS_AboutDlg.gui := g
    MWS_AboutDlg.host := host
    MWS_AboutDlg.wvc := wvc
    MWS_AboutDlg.wv := wv
    MWS_AboutDlg.visible := true
    MWS_AboutDlg.wmr := wv.WebMessageReceived(AboutDialogOnMessage)

    htmlPath := A_ScriptDir "\assets\ui\about.html"
    wv.Navigate("file:///" StrReplace(htmlPath, "\", "/"))
}

AboutDialogClose(*) {
    global MWS_AboutDlg
    SetTimer(AboutDialogPushStats, 0)
    MWS_AboutDlg.visible := false
    if (MWS_AboutDlg.gui != "") {
        try MWS_AboutDlg.wvc.IsVisible := false
        MWS_AboutDlg.gui.Hide()
    }
    return true
}

AboutDialogOnMessage(sender, args) {
    global MWS_AboutDlg
    raw := args.TryGetWebMessageAsString()
    if (raw = "")
        return
    msg := ""
    try msg := JsonParse(raw)
    if !(msg is Map) || !msg.Has("type")
        return

    msgType := msg["type"]
    if (msgType = "ready") {
        AboutDialogPushStats()
        SetTimer(AboutDialogPushStats, 1000)
    } else if (msgType = "drag") {
        try PostMessage(0x00A1, 2, 0, , MWS_AboutDlg.gui.Hwnd)
    } else if (msgType = "minimize") {
        try MWS_AboutDlg.gui.Minimize()
    } else if (msgType = "close") {
        AboutDialogClose()
    } else if (msgType = "showChangelog") {
        Run("https://github.com/voltaire-toledo/Mello-Workspace/blob/main/CHANGELOG.adoc")
    } else if (msgType = "openUrl" && msg.Has("url")) {
        url := String(msg["url"])
        if RegExMatch(url, "^https?://")
            try Run(url)
    }
}

AboutDialogPushStats() {
    global MWS_AboutDlg, thisapp_version, __StartTime
    if (!MWS_AboutDlg.visible || MWS_AboutDlg.wv = "")
        return

    payload := Map()
    payload["type"] := "stats"
    payload["version"] := thisapp_version
    payload["ram"] := AboutFormatWorkingSet()
    payload["license"] := "GPLv2 License"
    payload["uptime"] := AboutFormatUptime(A_TickCount - __StartTime)
    payload["ahkVersion"] := A_AhkVersion

    try MWS_AboutDlg.wv.PostWebMessageAsJson(JsonStringify(payload))
}

AboutFormatWorkingSet() {
    hProc := DllCall("GetCurrentProcess", "Ptr")
    pmc := Buffer(A_PtrSize = 8 ? 72 : 40, 0)
    NumPut("UInt", pmc.Size, pmc, 0)
    if DllCall("psapi\GetProcessMemoryInfo", "Ptr", hProc, "Ptr", pmc, "UInt", pmc.Size) {
        wsBytes := (A_PtrSize = 8) ? NumGet(pmc, 16, "UPtr") : NumGet(pmc, 12, "UInt")
        return Format("{:.1f} MB", wsBytes / (1024 * 1024))
    }
    return "N/A"
}

AboutFormatUptime(ms) {
    totalSec := Floor(ms / 1000)
    days := Floor(totalSec / 86400)
    hrs := Mod(Floor(totalSec / 3600), 24)
    mins := Mod(Floor(totalSec / 60), 60)
    secs := Mod(totalSec, 60)
    return days "d " hrs "h " mins "m " secs "s"
}
