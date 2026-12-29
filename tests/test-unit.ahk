#Requires AutoHotkey v2.0
#SingleInstance Force
; Headless unit tests for Mello-Workspace 0.6 (JSON, SettingsStore, ActionRegistry)

#Include ..\lib\json.ahk
#Include ..\lib\settings-store.ahk
#Include ..\lib\action-registry.ahk
#Include ..\lib\datetime.ahk

global MWS_SettingsDirOverride := A_Temp "\Mello-Workspace-unit-tests-" A_TickCount
global Passed := 0
global Failed := 0
global LogLines := []

AssertEq(name, actual, expected) {
    global Passed, Failed, LogLines
    if (actual = expected) {
        Passed += 1
        LogLines.Push("[PASS] " name)
    } else {
        Failed += 1
        LogLines.Push("[FAIL] " name " | expected=" String(expected) " actual=" String(actual))
    }
}

outFile := (A_Args.Length >= 1) ? A_Args[1] : ""

try {
    ; 1. JSON UTF-8 + Unicode round-trip (emojis, box-drawing, Nerd Font PUA)
    sample := Map()
    sample["emoji"] := "🚀 Ready 🎧"
    sample["box"] := "╭──╮`n│ok│`n╰──╯"
    sample["table"] := "┌─┬─┐"
    sample["nerd"] := Chr(0xE0A0) " " Chr(0xF015)
    sample["flag"] := JsonBool(true)
    sample["count"] := 42

    encoded := JsonStringify(sample, 2)
    decoded := JsonParse(encoded)
    AssertEq("JSON emoji round-trip", decoded["emoji"], sample["emoji"])
    AssertEq("JSON box-drawing round-trip", decoded["box"], sample["box"])
    AssertEq("JSON table round-trip", decoded["table"], sample["table"])
    AssertEq("JSON Nerd Font PUA round-trip", decoded["nerd"], sample["nerd"])
    AssertEq("JSON bool round-trip", decoded["flag"], true)
    AssertEq("JSON number round-trip", decoded["count"], 42)

    ; 2. SettingsStore bootstrap + atomic save + reload
    cfg := SettingsStoreLoad(true)
    AssertEq("SettingsStore schemaVersion", cfg["schemaVersion"], 1)
    SettingsStoreSet("unitTest", "unicode", "🚀 ╭──╮ " Chr(0xE0A0), true)
    cfg2 := SettingsStoreLoad(true)
    AssertEq("SettingsStore UTF-8 persistence", cfg2["unitTest"]["unicode"], "🚀 ╭──╮ " Chr(0xE0A0))

    ; 3. ActionRegistry register + rebind + reset + custom hotstring
    ActionRegistryRegister("test.action", "Test Action", "Test", "^!+F10", (*) => 0)
    ActionRegistryApplyAll()
    AssertEq("ActionRegistry initial list count >= 1", ActionRegistryList().Length >= 1, true)
    AssertEq("ActionRegistry live rebind", ActionRegistrySetBinding("test.action", "^!+F11", true), true)
    AssertEq("ActionRegistry reset", ActionRegistryResetBinding("test.action"), true)
    ActionRegistryRegister("test.other", "Other Action", "Test", "^!+F9", (*) => 0)
    AssertEq("ActionRegistry register other binding", _ActionBind(MWS_ActionCatalog["test.other"], "^!+F9", true), true)
    AssertEq("ActionRegistry rejects duplicate modifiers in different order", ActionRegistrySetBinding("test.action", "+!^F9", true), false)
    AssertEq("ActionRegistry keeps previous binding after conflict", MWS_ActiveBindings["test.action"].key, "^!+F10")
    AssertEq("ActionRegistry disables custom binding", ActionRegistrySetBinding("test.action", "^!+F11", false), true)
    AssertEq("ActionRegistry displays saved disabled key", ActionRegistryList()[1]["currentKey"], "^!+F11")
    AssertEq("ActionRegistry re-enables saved binding", ActionRegistrySetBinding("test.action", "^!+F11", true), true)
    AssertEq("ActionRegistry reset after disabled", ActionRegistryResetBinding("test.action"), true)
    AssertEq("ActionRegistry custom UTF-8 hotstring add", ActionRegistrySetCustomHotstring(";mws_test", "🚀 OK", "*", true), true)
    AssertEq("ActionRegistry custom UTF-8 hotstring delete", ActionRegistryDeleteCustomHotstring(";mws_test"), true)

    AssertEq("Static scan protects window movement", _ActionIsReservedHotkey(_ActionCanonicalHotkey("^!#i"), A_ScriptDir "\.."), true)
    AssertEq("Office wildcard allows theme default", _ActionIsReservedHotkey(_ActionCanonicalHotkey("^!#t"), A_ScriptDir "\.."), false)
    AssertEq("Office wildcard allows desktop default", _ActionIsReservedHotkey(_ActionCanonicalHotkey("^!#d"), A_ScriptDir "\.."), false)
    AssertEq("Hotkey aliases are canonical", _ActionCanonicalHotkey("^Esc"), _ActionCanonicalHotkey("^Escape"))
    ActionRegistryRegister("test.fixed", "Fixed Action", "Test", "^!+F8", (*) => 0, {editable: false})
    SettingsStoreSet("hotkeys", "test.fixed", Map("key", "^!+F7", "enabled", JsonBool(true)), true)
    SettingsStoreSet("hotkeys", "test.action", Map("key", "^!+F8", "enabled", JsonBool(true)), true)
    ActionRegistryApplyAll()
    AssertEq("Fixed shortcut reserved before startup binding", MWS_ActiveBindings["test.action"].key, "^!+F10")
    AssertEq("Fixed action ignores stored override", MWS_ActiveBindings["test.fixed"].key, "^!+F8")
    AssertEq("Fixed action rejects rebinding", ActionRegistrySetBinding("test.fixed", "^!+F7", true), false)
    AssertEq("Fixed action rejects disabling", ActionRegistrySetBinding("test.fixed", "", false), false)
    ; 4. DateTime helpers (TASK-51). 2026: US DST Mar 8 -> Nov 1.
    AssertEq("NthSunday 2nd Sun Mar 2026", NthSunday(2026, 3, 2), "20260308000000")
    AssertEq("NthSunday 1st Sun Nov 2026", NthSunday(2026, 11, 1), "20261101000000")
    AssertEq("ET just before DST start", UsZoneAbbrev("E", "20260308065959"), "EST")
    AssertEq("ET at DST start (07:00Z)", UsZoneAbbrev("E", "20260308070000"), "EDT")
    AssertEq("ET just before DST end", UsZoneAbbrev("E", "20261101055959"), "EDT")
    AssertEq("ET at DST end (06:00Z)", UsZoneAbbrev("E", "20261101060000"), "EST")
    AssertEq("PT at 08:00Z on start day (still PST)", UsZoneAbbrev("P", "20260308080000"), "PST")
    AssertEq("PT at 10:00Z on start day", UsZoneAbbrev("P", "20260308100000"), "PDT")
    AssertEq("CT in July", UsZoneAbbrev("C", "20260715120000"), "CDT")
    AssertEq("MT in January", UsZoneAbbrev("M", "20260115120000"), "MST")
    AssertEq("Next Fri from Tue", SubStr(NextWeekday(6, "20261222120000"), 1, 8), "20261225")
    AssertEq("Next Tue from Tue is +7", SubStr(NextWeekday(3, "20261222120000"), 1, 8), "20261229")
    AssertEq("Last Fri from Tue", SubStr(NextWeekday(6, "20261222120000", -1), 1, 8), "20261218")
    AssertEq("Last Tue from Tue is -7", SubStr(NextWeekday(3, "20261222120000", -1), 1, 8), "20261215")
    AssertEq("UtcOffsetString format", UtcOffsetString() ~= "^[+-]\d{2}:\d{2}$", 1)
    AssertEq("FormatTime ISO literal T", FormatTime("20261222143000", "yyyy-MM-dd'T'HH:mm:ss"), "2026-12-22T14:30:00")
    AssertEq("LocalZoneAbbrev non-empty", StrLen(LocalZoneAbbrev()) >= 2, true)

    ; Read-only listing of script-declared hotstrings (custom\.mslrc.ahk).
    hsSource := '_sig :=`n(`n  "Ann``n``nLine two"`n)`n; :X:skipped:: PasteWith("no")`n:X:``:``@home:: PasteWith(_sig)`n::btw::by the way`n:*X:;m:: PasteWith("a@b.example")`n'
    hs := HotstringParse(hsSource)
    AssertEq("Hotstring parse count skips comments", hs.Length, 3)
    AssertEq("Hotstring trigger unescaped", hs[1]["trigger"], ":@home")
    AssertEq("Hotstring variable resolved", hs[1]["replacement"], "Ann`n`nLine two")
    AssertEq("Hotstring plain replacement", hs[2]["replacement"], "by the way")
    AssertEq("Hotstring literal argument", hs[3]["replacement"], "a@b.example")
    AssertEq("Hotstring missing file", HotstringFileList(A_Temp "\mws-no-such-file.ahk").Length, 0)
} catch as e {
    Failed += 1
    LogLines.Push("[ERROR] " e.Message " (line " e.Line " in " e.File ")")
}

out := ""
for _, line in LogLines
    out .= line "`n"
out .= "SUMMARY: Passed=" Passed " Failed=" Failed "`n"

if (outFile != "") {
    try FileDelete(outFile)
    FileAppend(out, outFile, "UTF-8")
}
ExitApp(Failed > 0 ? 1 : 0)
