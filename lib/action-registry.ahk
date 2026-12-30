#Requires AutoHotkey v2.0
; ╭════════════════════════════════════════════════════════════════════════════╮
; ║  ACTION-REGISTRY.AHK                                                       ║
; ║  Static Action Catalog + Dynamic Hotkey()/Hotstring() registration         ║
; ║  backed by settings.json. Supports live rebind/disable with zero reload.   ║
; ╰════════════════════════════════════════════════════════════════════════════╯

global MWS_ActionCatalog := Map()
global MWS_ActionOrder := []
global MWS_ActiveBindings := Map()      ; id -> { type, key }
global MWS_ActiveCustomHS := Map()      ; trigger -> fullSpec (e.g. ":*:;sig")

ActionRegistryRegister(id, label, category, defaultKey, handler, opts := "") {
    global MWS_ActionCatalog, MWS_ActionOrder
    actionType := (opts is Object && HasProp(opts, "type")) ? opts.type : "hotkey"
    editable := !(opts is Object && HasProp(opts, "editable")) || !!opts.editable
    suspendExempt := (opts is Object && HasProp(opts, "suspendExempt")) ? !!opts.suspendExempt : false
    hsOptions := (opts is Object && HasProp(opts, "hotstringOptions")) ? opts.hotstringOptions : "*"

    entry := {
        id: id,
        label: label,
        category: category,
        type: actionType,
        defaultKey: defaultKey,
        handler: handler,
        suspendExempt: suspendExempt,
        editable: editable,
        hotstringOptions: hsOptions
    }
    if !MWS_ActionCatalog.Has(id)
        MWS_ActionOrder.Push(id)
    MWS_ActionCatalog[id] := entry
}

ActionRegistryApplyAll() {
    global MWS_ActionCatalog, MWS_ActionOrder
    cfg := SettingsStoreLoad()

    for _, id in MWS_ActionOrder {
        entry := MWS_ActionCatalog[id]
        section := (entry.type = "hotstring") ? "hotstrings" : "hotkeys"
        key := entry.defaultKey
        enabled := true

        if (entry.editable && cfg.Has(section) && cfg[section] is Map && cfg[section].Has(id)) {
            saved := cfg[section][id]
            if (saved is Map) {
                key := saved.Has("key") ? String(saved["key"]) : key
                enabled := saved.Has("enabled") ? _ActionToBool(saved["enabled"]) : true
            } else {
                key := String(saved)
                enabled := (key != "")
            }
        }
        if (enabled && entry.type = "hotkey" && !_ActionCanUseHotkey(id, key)) {
            key := entry.defaultKey
            if !_ActionCanUseHotkey(id, key)
                continue
        }
        _ActionBind(entry, key, enabled)
    }

    ; Apply user-defined custom hotstrings (supports emojis, table chars, Nerd Font glyphs)
    if (cfg.Has("customHotstrings") && cfg["customHotstrings"] is Map) {
        for trigger, item in cfg["customHotstrings"] {
            if !(item is Map)
                continue
            replacement := item.Has("replacement") ? String(item["replacement"]) : ""
            options := item.Has("options") ? String(item["options"]) : "*"
            enabled := item.Has("enabled") ? _ActionToBool(item["enabled"]) : true
            _ActionBindCustomHotstring(trigger, replacement, options, enabled)
        }
    }
}

ActionRegistrySetBinding(id, newKey, enabled := true) {
    global MWS_ActionCatalog, MWS_ActiveBindings
    if !MWS_ActionCatalog.Has(id)
        return false

    entry := MWS_ActionCatalog[id]
    if !entry.editable
        return false
    section := (entry.type = "hotstring") ? "hotstrings" : "hotkeys"
    if (enabled && newKey = "")
        return false
    if (enabled && entry.type = "hotkey" && !_ActionCanUseHotkey(id, newKey))
        return false
    previous := MWS_ActiveBindings.Has(id) ? MWS_ActiveBindings[id] : ""
    _ActionUnbind(id)
    ok := _ActionBind(entry, newKey, enabled)
    if !ok {
        if IsObject(previous)
            _ActionBind(entry, previous.key, true)
        return false
    }

    record := Map()
    record["key"] := newKey
    record["enabled"] := JsonBool(enabled)
    if !SettingsStoreSet(section, id, record, true) {
        _ActionUnbind(id)
        if IsObject(previous)
            _ActionBind(entry, previous.key, true)
        SettingsStoreLoad(true)
        return false
    }
    return ok
}

_ActionCanUseHotkey(id, key) {
    global MWS_ActiveBindings, MWS_ActionCatalog
    candidate := _ActionCanonicalHotkey(key)
    if (candidate = "" || _ActionIsReservedHotkey(candidate))
        return false
    ; Fixed defaults take precedence even before their actions are bound at startup.
    for otherId, entry in MWS_ActionCatalog {
        if (otherId != id && entry.type = "hotkey" && !entry.editable && _ActionCanonicalHotkey(entry.defaultKey) = candidate)
            return false
    }
    for otherId, binding in MWS_ActiveBindings {
        if (otherId != id && binding.type = "hotkey" && _ActionCanonicalHotkey(binding.key) = candidate)
            return false
    }
    return true
}

_ActionCanonicalHotkey(key) {
    key := StrLower(Trim(key))
    if !RegExMatch(key, "^[\^!#+]*[a-z0-9,./;='\[\]\-]+$")
        return ""
    mods := ""
    for modifier in ["^", "!", "#", "+"] {
        if InStr(key, modifier)
            mods .= modifier
    }
    name := RegExReplace(key, "[\^!#+]", "")
    try vk := GetKeyVK(name)
    catch
        return ""
    return vk ? mods ":" vk : ""
}

; Static declarations are not managed by this registry. Reject their key combinations
; rather than replacing an existing AutoHotkey handler when a user rebinds an action.
_ActionIsReservedHotkey(candidate, root := A_ScriptDir) {
    global QNMD_HotkeyToggle, SWAP_Config
    for folder in [root "\lib", root "\plugins", root "\custom"] {
        if !DirExist(folder)
            continue
        Loop Files, folder "\*.ahk", "R" {
            if RegExMatch(A_LoopFileFullPath, "i)\\vendor\\")
                continue
            try content := FileRead(A_LoopFileFullPath, "UTF-8")
            catch
                continue
            pos := 1
            while pos := RegExMatch(content, "m)^\s*([~*$<>^!#+\w.,/;='\[\]-]+)::", &match, pos) {
                ; Wildcard hotkeys are separate AHK variants and can coexist
                ; with an exact shortcut, including the Office-key guards.
                if !InStr(match[1], "*") {
                    declared := RegExReplace(match[1], "^[~$<>]+", "")
                    if (_ActionCanonicalHotkey(declared) = candidate)
                        return true
                }
                pos += match.Len
            }
        }
    }
    if IsSet(QNMD_HotkeyToggle) && _ActionCanonicalHotkey(QNMD_HotkeyToggle) = candidate
        return true
    if IsSet(SWAP_Config) && SWAP_Config is Map {
        for name in ["HotkeyOutput", "HotkeyInput"] {
            if SWAP_Config.Has(name) && _ActionCanonicalHotkey(SWAP_Config[name]) = candidate
                return true
        }
    }
    return false
}

ActionRegistryResetBinding(id) {
    global MWS_ActionCatalog
    if !MWS_ActionCatalog.Has(id)
        return false
    entry := MWS_ActionCatalog[id]
    return ActionRegistrySetBinding(id, entry.defaultKey, true)
}

ActionRegistrySetCustomHotstring(trigger, replacement, options := "*", enabled := true) {
    _ActionUnbindCustomHotstring(trigger)
    ok := _ActionBindCustomHotstring(trigger, replacement, options, enabled)

    record := Map()
    record["replacement"] := replacement
    record["options"] := options
    record["enabled"] := JsonBool(enabled)
    SettingsStoreSet("customHotstrings", trigger, record, true)
    return ok
}

ActionRegistryDeleteCustomHotstring(trigger) {
    _ActionUnbindCustomHotstring(trigger)
    cfg := SettingsStoreLoad()
    if (cfg.Has("customHotstrings") && cfg["customHotstrings"] is Map && cfg["customHotstrings"].Has(trigger)) {
        cfg["customHotstrings"].Delete(trigger)
        SettingsStoreSave(cfg)
    }
    return true
}

ActionRegistryList() {
    global MWS_ActionCatalog, MWS_ActionOrder, MWS_ActiveBindings
    cfg := SettingsStoreLoad()
    list := []
    for _, id in MWS_ActionOrder {
        entry := MWS_ActionCatalog[id]
        active := MWS_ActiveBindings.Has(id) ? MWS_ActiveBindings[id] : ""
        item := Map()
        item["id"] := entry.id
        item["label"] := entry.label
        item["category"] := entry.category
        item["type"] := entry.type
        item["defaultKey"] := entry.defaultKey
        section := (entry.type = "hotstring") ? "hotstrings" : "hotkeys"
        savedKey := entry.defaultKey
        if (cfg.Has(section) && cfg[section] is Map && cfg[section].Has(id)) {
            saved := cfg[section][id]
            savedKey := saved is Map ? (saved.Has("key") ? String(saved["key"]) : savedKey) : String(saved)
        }
        item["currentKey"] := (active != "") ? active.key : savedKey
        item["enabled"] := JsonBool(active != "")
        item["suspendExempt"] := JsonBool(entry.suspendExempt)
        item["editable"] := JsonBool(entry.editable)
        list.Push(item)
    }
    return list
}

; Read-only listing of the hotstrings declared in a script such as custom\.mslrc.ahk.
HotstringFileList(path) {
    try return HotstringParse(FileRead(path, "UTF-8"))
    return []
}

HotstringParse(source) {
    source := StrReplace(source, "`r")
    source := RegExReplace(source, "ms)^\s*/\*.*?\*/")
    list := [], pos := 1
    while pos := RegExMatch(source, "m)^[ \t]*:[^:\n]*:((?:``.|[^``\n])+?)::[ \t]*(.*)$", &m, pos) {
        item := Map()
        item["trigger"] := _HotstringUnescape(m[1])
        item["replacement"] := _HotstringDescribe(Trim(m[2]), source)
        list.Push(item)
        pos += m.Len
    }
    return list
}

; Resolve PasteWith("text") / SendText(variable) to the text it types; other code is shown as is.
_HotstringDescribe(action, source) {
    if (action = "")
        return "(runs a script block)"
    if !RegExMatch(action, "i)^(?:PasteWith|SendText)\((.*)\)$", &call)
        return action
    arg := Trim(call[1])
    if RegExMatch(arg, "s)^([`"'])(.*)\1$", &literal)
        return _HotstringUnescape(literal[2])
    if RegExMatch(arg, "^\w+$") {
        ; Continuation section: name := ( "line 1 ... line n" )
        if RegExMatch(source, "ms)^[ \t]*\Q" arg "\E[ \t]*:=\s*\(\s*`"(.*?)`"\s*?\n\s*\)", &block)
            return _HotstringUnescape(RegExReplace(block[1], "m)^[ \t]+"))
        if RegExMatch(source, "m)^[ \t]*\Q" arg "\E[ \t]*:=[ \t]*`"(.*)`"[ \t]*$", &line)
            return _HotstringUnescape(line[1])
    }
    return action
}

_HotstringUnescape(text) {
    text := StrReplace(text, "``n", "`n")
    return RegExReplace(text, "``(.)", "$1")
}

_ActionUnbind(id) {
    global MWS_ActiveBindings
    if !MWS_ActiveBindings.Has(id)
        return
    prev := MWS_ActiveBindings[id]
    HotIf()
    if (prev.type = "hotstring") {
        try Hotstring(prev.key, , "Off")
    } else {
        try Hotkey(prev.key, "Off")
    }
    MWS_ActiveBindings.Delete(id)
}

_ActionBind(entry, key, enabled) {
    global MWS_ActiveBindings
    if (!enabled || key = "")
        return true

    HotIf()
    try {
        if (entry.type = "hotstring") {
            spec := (SubStr(key, 1, 1) = ":") ? key : (":" entry.hotstringOptions ":" key)
            Hotstring(spec, entry.handler, "On")
            MWS_ActiveBindings[entry.id] := { type: "hotstring", key: spec }
        } else {
            hkOpts := entry.suspendExempt ? "S On" : "On"
            Hotkey(key, entry.handler, hkOpts)
            MWS_ActiveBindings[entry.id] := { type: "hotkey", key: key }
        }
        return true
    } catch {
        return false
    }
}

_ActionUnbindCustomHotstring(trigger) {
    global MWS_ActiveCustomHS
    if !MWS_ActiveCustomHS.Has(trigger)
        return
    HotIf()
    try Hotstring(MWS_ActiveCustomHS[trigger], , "Off")
    MWS_ActiveCustomHS.Delete(trigger)
}

_ActionBindCustomHotstring(trigger, replacement, options, enabled) {
    global MWS_ActiveCustomHS
    if (!enabled || trigger = "")
        return true

    spec := ":" options ":" trigger
    HotIf()
    try {
        ; Use clipboard-safe PasteWith for multi-line or Unicode-rich text when available,
        ; otherwise fall back to SendText (which handles emojis & Nerd Font glyphs cleanly).
        cb := _ActionMakeTextExpander(replacement)
        Hotstring(spec, cb, "On")
        MWS_ActiveCustomHS[trigger] := spec
        return true
    } catch {
        return false
    }
}

_ActionMakeTextExpander(text) {
    return (*) => _ActionExpandUnicodeText(text)
}

_ActionExpandUnicodeText(text) {
    if (InStr(text, "`n") && IsSet(PasteWith)) {
        PasteWith(text)
    } else {
        SendText(text)
    }
}

_ActionToBool(val) {
    if (val is Object && HasProp(val, "__JsonType") && val.__JsonType = "bool")
        return !!val.value
    return !!val
}
