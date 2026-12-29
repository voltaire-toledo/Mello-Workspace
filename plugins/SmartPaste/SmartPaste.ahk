#Requires AutoHotkey v2.0
#SingleInstance Force

; Initial standalone slice: inspect clipboard formats only when requested.
spGui := Gui(, "SmartPaste - Clipboard Inspector")
spGui.SetFont("s10", "Segoe UI")
spGui.AddText("w360", "Inspect the clipboard locally. No content is sent or saved.")
status := spGui.AddText("w360", "Clipboard has not been inspected.")
spGui.AddButton("w120", "Inspect").OnEvent("Click", (*) => SmartPasteInspect(status))
spGui.OnEvent("Close", (*) => ExitApp())
spGui.Show()

SmartPasteInspect(status) {
    ; CF_UNICODETEXT = 13, CF_DIB = 8, CF_DIBV5 = 17, CF_BITMAP = 2.
    hasText := DllCall("user32\IsClipboardFormatAvailable", "UInt", 13, "Int")
    hasImage := DllCall("user32\IsClipboardFormatAvailable", "UInt", 8, "Int")
        || DllCall("user32\IsClipboardFormatAvailable", "UInt", 17, "Int")
        || DllCall("user32\IsClipboardFormatAvailable", "UInt", 2, "Int")
    status.Text := "Text: " (hasText ? "available" : "not available")
        . "`nImage: " (hasImage ? "available" : "not available")
}
