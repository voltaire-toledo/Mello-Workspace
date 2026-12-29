#Requires AutoHotkey v2.0
; ╭════════════════════════════════════════════════════════════════════════════════════════════════════════════════─╮
; ║  MCURSOR.AHK                                                                                                    ║
; ║    - Manages the location and dimensions of the Active Window using performant DllCalls.                        ║
; ║    - Refactored for maximum readability, maintainability, and performance.                                      ║
; ╰═════════════════════════════════════════════════════════════════════════════════════════════════════════════════╯

SetCursorSize(newSize) {
  static sizeKey := "HKEY_CURRENT_USER\Control Panel\Cursors", valueName := "CursorBaseSize"
  static CURSOR_MIN := 32, CURSOR_STEP := 16
  ; Get Current cursor size
  currSize := RegRead(sizeKey, valueName, CURSOR_MIN)
  newSize := NextCursorSize(currSize, newSize)

  if !ApplyCursorBaseSize(newSize)
    return
  ToolTip "Cursor Size: " ((newSize - CURSOR_MIN) // CURSOR_STEP + 1)
  SetTimer () => ToolTip(, , , 1), -1000
}

ApplyCursorBaseSize(size) {
  static sizeKey := "HKEY_CURRENT_USER\Control Panel\Cursors", valueName := "CursorBaseSize"
  static SPI_SETCURSORS := 0x2029
  static CURSOR_MIN := 32, CURSOR_STEP := 16
  step := (size - CURSOR_MIN) // CURSOR_STEP + 1
  if !DllCall("user32\SystemParametersInfoW", "UInt", SPI_SETCURSORS, "UInt", 0, "Ptr", size, "UInt", 0) {
    ToolTip("Unable to change cursor size")
    SetTimer(() => ToolTip(), -1500)
    return false
  }
  RegWrite(size, "REG_DWORD", sizeKey, valueName)
  RegWrite(step, "REG_DWORD", "HKEY_CURRENT_USER\Software\Microsoft\Accessibility", "CursorSize")
  DllCall("user32\SendNotifyMessageW", "Ptr", 0xFFFF, "UInt", 0x001A, "Ptr", 0, "Ptr", 0)
  return true
}

IncreaseCursorSize(*) => SetCursorSize(1)
DecreaseCursorSize(*) => SetCursorSize(-1)

NextCursorSize(current, direction) {
  static CURSOR_MIN := 32, CURSOR_MAX := 144, CURSOR_STEP := 16
  if (current > CURSOR_MAX)
    return direction > 0 ? CURSOR_MIN : CURSOR_MAX
  current := Max(CURSOR_MIN, current)
  next := current + (direction * CURSOR_STEP)
  return next > CURSOR_MAX ? CURSOR_MIN : (next < CURSOR_MIN ? CURSOR_MAX : next)
}

^!#]:: {
  ; [Win]+[Open_Bracket] to increase mouse cursor size
  SetCursorSize(+1)
}

^!#[:: {
  ; [Win]+[Close_Bracket] to decrease mouse cursor size
  SetCursorSize(-1)
}

