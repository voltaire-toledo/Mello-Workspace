#Requires AutoHotkey v2.0
; ╭─────────────────────────────────────────────────────────────────────────────╮
; │ DATETIME.AHK                                                                │
; │   Pure date/time helpers used by the date & time hotstrings in hotstr.ahk.  │
; │   No hotkeys or side effects, so tests/test-unit.ahk can include it.        │
; ╰─────────────────────────────────────────────────────────────────────────────╯

; Standard-time UTC offsets (hours) for US zones used by :ET :CT :MT :PT
global US_ZONES := Map(
    "E", -5,
    "C", -6,
    "M", -7,
    "P", -8
)

; Date (YYYYMMDD000000) of the nth Sunday of a month.
NthSunday(year, month, n) {
    first := Format("{:04}{:02}01000000", year, month)
    wday := Integer(FormatTime(first, "WDay"))   ; 1 = Sunday
    return DateAdd(first, Mod(8 - wday, 7) + 7 * (n - 1), "Days")
}

; True if US daylight time is in effect at utcTs for a zone with the given
; standard UTC offset. US rule (since 2007): from 02:00 local standard time on
; the 2nd Sunday of March to 02:00 local daylight time on the 1st Sunday of November.
IsUsDst(utcTs, stdOffsetHours) {
    year := Integer(SubStr(utcTs, 1, 4))
    startUtc := DateAdd(DateAdd(NthSunday(year, 3, 2), 2, "Hours"), -stdOffsetHours, "Hours")
    endUtc := DateAdd(DateAdd(NthSunday(year, 11, 1), 2, "Hours"), -(stdOffsetHours + 1), "Hours")
    return (DateDiff(utcTs, startUtc, "Seconds") >= 0) && (DateDiff(utcTs, endUtc, "Seconds") < 0)
}

; "EST"/"EDT", "CST"/"CDT", ... for zone letter E, C, M or P.
UsZoneAbbrev(zone, utcTs := A_NowUTC) {
    return zone . (IsUsDst(utcTs, US_ZONES[zone]) ? "DT" : "ST")
}

; Next (direction 1) or previous (direction -1) occurrence of a weekday,
; never the same day. targetWDay: 1 = Sunday ... 7 = Saturday.
NextWeekday(targetWDay, fromTs := A_Now, direction := 1) {
    wday := Integer(FormatTime(fromTs, "WDay"))
    diff := (direction > 0) ? Mod(targetWDay - wday + 7, 7) : Mod(wday - targetWDay + 7, 7)
    return DateAdd(fromTs, (diff = 0 ? 7 : diff) * direction, "Days")
}

; Local UTC offset as "+HH:MM" / "-HH:MM" (rounded to 15 minutes to absorb the
; tick between reading A_Now and A_NowUTC).
UtcOffsetString() {
    mins := Round(DateDiff(A_Now, A_NowUTC, "Seconds") / 900) * 15
    return Format("{}{:02}:{:02}", mins < 0 ? "-" : "+", Abs(mins) // 60, Mod(Abs(mins), 60))
}

; Local zone abbreviation from Windows, e.g. "Eastern Daylight Time" -> "EDT".
LocalZoneAbbrev() {
    tzi := Buffer(172, 0)   ; TIME_ZONE_INFORMATION: StandardName @4, DaylightName @88 (WCHAR[32] each)
    state := DllCall("kernel32\GetTimeZoneInformation", "Ptr", tzi, "UInt")
    if (state = 0xFFFFFFFF)
        throw OSError(A_LastError)
    name := StrGet(tzi.Ptr + (state = 2 ? 88 : 4), 32, "UTF-16")   ; 2 = daylight in effect
    abbrev := ""
    loop parse name, " "
        abbrev .= SubStr(A_LoopField, 1, 1)   ; initials: right for US zones, approximate elsewhere
    return abbrev
}
