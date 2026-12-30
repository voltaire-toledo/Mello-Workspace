#Requires AutoHotkey v2.0
; ╭════════════════════════════════════════════════════════════════════════════╮
; ║  SETTINGS-STORE.AHK                                                        ║
; ║  UTF-8 JSON settings persistence at %AppData%\Mello-Workspace\settings.json║
; ║  Supports emojis, box-drawing/table chars, and Nerd Font Unicode glyphs.   ║
; ║  Structured for future lazy-loading of large secondary data blocks.        ║
; ╰════════════════════════════════════════════════════════════════════════════╯

global MWS_SettingsCache := ""
global MWS_SettingsDirOverride := ""

SettingsStoreDir() {
    global MWS_SettingsDirOverride
    if (MWS_SettingsDirOverride != "")
        return MWS_SettingsDirOverride
    return A_AppData "\Mello-Workspace"
}

SettingsStorePath() {
    return SettingsStoreDir() "\settings.json"
}

SettingsStoreDefaults() {
    cfg := Map()
    cfg["schemaVersion"] := 1

    general := Map()
    general["disableStartupSound"] := JsonBool(false)
    general["neutralizeOfficeKey"] := JsonBool(true)
    general["disableCopilotWinC"] := JsonBool(false)
    cfg["general"] := general

    cfg["hotkeys"] := Map()
    cfg["hotstrings"] := Map()
    return cfg
}

SettingsStoreLoad(forceReload := false) {
    global MWS_SettingsCache
    if (!forceReload && MWS_SettingsCache is Map)
        return MWS_SettingsCache

    cfg := SettingsStoreDefaults()
    path := SettingsStorePath()
    if !FileExist(path) {
        MWS_SettingsCache := cfg
        SettingsStoreSave(cfg)
        return cfg
    }

    try {
        raw := FileRead(path, "UTF-8")
        parsed := JsonParse(raw)
        if (parsed is Map) {
            _SettingsMergeInto(cfg, parsed)
        }
    } catch {
        ; Corrupt JSON -> preserve defaults, never crash startup
    }

    MWS_SettingsCache := cfg
    return cfg
}

SettingsStoreSave(cfg) {
    global MWS_SettingsCache
    dir := SettingsStoreDir()
    if !DirExist(dir)
        DirCreate(dir)

    path := SettingsStorePath()
    tmpPath := path ".tmp"
    jsonText := JsonStringify(cfg, 2)

    try {
        f := FileOpen(tmpPath, "w", "UTF-8-RAW")
        f.Write(jsonText)
        f.Close()
        FileMove(tmpPath, path, true)
        MWS_SettingsCache := cfg
        return true
    } catch {
        try FileDelete(tmpPath)
        return false
    }
}

SettingsStoreGet(section, key, defaultVal := "") {
    cfg := SettingsStoreLoad()
    if !cfg.Has(section) || !(cfg[section] is Map)
        return defaultVal
    sec := cfg[section]
    if !sec.Has(key)
        return defaultVal
    val := sec[key]
    if (val is Object && HasProp(val, "__JsonType") && val.__JsonType = "bool")
        return val.value
    return val
}

SettingsStoreSet(section, key, val, autoSave := true) {
    cfg := SettingsStoreLoad()
    if !cfg.Has(section) || !(cfg[section] is Map)
        cfg[section] := Map()
    cfg[section][key] := val
    if autoSave
        return SettingsStoreSave(cfg)
    return true
}

_SettingsMergeInto(target, source) {
    for k, v in source {
        if (v is Map && target.Has(k) && target[k] is Map) {
            _SettingsMergeInto(target[k], v)
        } else {
            target[k] := v
        }
    }
}
