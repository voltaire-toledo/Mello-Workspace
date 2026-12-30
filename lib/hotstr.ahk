#Requires AutoHotkey v2.0
; ╭════════════════════════════════════════════════════════════════════════════════════════════════════════════════─╮
; ║  HOTSTR.AHK                                                                                                     ║
; ║    Hotstrings that can be enabled or disabled without closing the utility.                                      ║
; ╠═════════════════════════════════════════════════════════════════════════════════════════════════════════════════╣
; ║  NOTE: Hotstrings are not working for certain apps like Windows 11 22H2 Notepad                                 ║
; ╰═════════════════════════════════════════════════════════════════════════════════════════════════════════════════╯

#Hotstring EndChars ()[]{}:;'"/\,.?!`n`s`t

; ╭════════════════════════════════════════════════════════════════════════════════════════════════════════════════─╮
; │ ** HELPER FUNCTIONS **                                                                                          │
; ╰═════════════════════════════════════════════════════════════════════════════════════════════════════════════════╯

StrRepeat(str, count) {
    ; ╭────────────────────────────────────────────────────────────────────────────────────╮
    ; │ StrRepeat (str, count): Returns a string of 'str' repeated 'count' number of times │
    ; ╰────────────────────────────────────────────────────────────────────────────────────╯
    result := ""
    loop count
        result .= str
    return result
}

PasteWith(strValaue) {
    ; ╭────────────────────────────────────────────────────────────────────────────────────╮
    ; │ ReplaceWith (string): Replaces the current selection with the provided string      │
    ; ╰────────────────────────────────────────────────────────────────────────────────────╯
    clpInit := ClipboardAll()  ; Save all clipboard content
    A_Clipboard := strValaue
    Send "^v"
    Sleep 500  ; Wait a bit for Ctrl+V to be processed
    A_Clipboard := clpInit  ; Restore previous clipboard content
}

; ╭─────────────────────────────────────────────────────────────────────────────────────────────────────────────────╮
; │ BOXES, TABLES and TREES                                                                                         │
; ├─────────────────────────────────────────────────────────────────────────────────────────────────────────────────┤
; │ NOTE: These AutoPhrases will use the current active font; they work best with monospace fonts.                  │
; ├─────────────────────────────────────────────────────────────────────────────────────────────────────────────────┤
; │ TIP: If you want the boxes to only work on specific apps, replace the #HotIf line with the following and        │
; │      customize the conditions to your liking. For example:                                                      │
; │      // #HotIf (WinActive("ahk_exe WindowsTerminal.exe") or WinActive("ahk_exe code.exe")                       │
; │      //    or WinActive("ahk_exe notepad.exe"))                                                                 │
; │      //    and (Aux_HotStringSupport = true)                                                                    │
; ╰─────────────────────────────────────────────────────────────────────────────────────────────────────────────────╯
#HotString SE K40
/* ------------------------------------
BASIC BOX (basicbox)
+--+
|  |
+--+
*/
HotstrBasicBox(*) {
    Sleep 100
    Send "{+}--{+}{ENTER}"
    Send "|  |{ENTER}"
    Send "{+}--{+}"
    Send "{Blind}{Shift up}"
}
ActionRegistryRegister("hotstr.sbox", "ASCII Basic Box (+--+)", "Hotstrings", "##sbox##", HotstrBasicBox, { type: "hotstring", hotstringOptions: "*" })

/*
BASIC TABLES ()
+--+--+
|  |  |
+--+--+
|  |  |
+--+--+
*/
HotstrBasicTable(*) {
    Sleep 100
    Send "{+}--{+}--{+}{ENTER}"
    Send "|  |  |{ENTER}"
    Send "{+}--{+}--{+}{ENTER}"
    Send "|  |  |{ENTER}"
    Send "{+}--{+}--{+}{ENTER}"
    Send "{Blind}{Shift up}"
}
:*:`{`{basictable:: {
    HotstrBasicTable()
}
ActionRegistryRegister("hotstr.stable", "ASCII Basic Table (+--+--+)", "Hotstrings", "##stable##", HotstrBasicTable, { type: "hotstring", hotstringOptions: "*" })

; ╭────────────────────╮
; │ ROUND-CORNERED BOX │
; ╰──╯

:*:`:rbox:: {
    ; Offset the 2nd line of a multi-line string by one character (for quote character)
    this :=
        (
            "╭──╮
            │  │
            ╰──╯"
        )
    PasteWith(this)
}

; Any Box - Split or Insert a row above the current line
:*:`:insert-row:: {
    A_Clipboard := ""  ; Clear the clipboard
    Send "{Up}{Home}+{End}"
    Send "^c"
    Sleep 100

    if (!ClipWait(2, 1) or StrLen(A_Clipboard) = 0) {
        Send "An attempt to measure the previous line's length failed. Please try again."
        return
    } else if (StrLen(A_Clipboard) > 256) {
        Send "An unusually high length of " StrLen(A_Clipboard) " characters was detected in the previous line. Please try again."
        return
    } else {
        ; MsgBox "Previous line is " StrLen(A_Clipboard) " characters long"
    }
    prevLine := A_Clipboard

    ; Determine the length between the left and right edge characters
    ; Find the first and last non-space character
    leftEdge := ""
    rightEdge := ""
    rowLen := 0
    if (StrLen(prevLine) >= 2) {
        leftEdge := SubStr(prevLine, 1, 1)
        if (leftEdge = "╔" or leftEdge = "║" or leftEdge = "╠") {
            newRowLeftEdge := "╠"
            newRowHLine := "═"
            newRowRightEdge := "╣"
        } else if (leftEdge = "┌" or leftEdge = "╭" or leftEdge = "│" or leftEdge = "├") {
            newRowLeftEdge := "├"
            newRowHLine := "─"
            newRowRightEdge := "┤"
        } else if (leftEdge = "+" or leftEdge = "|") {
            newRowLeftEdge := "{+}"
            newRowHLine := "-"
            newRowRightEdge := "{+}"
        } else {
            return
        }

        rightEdge := SubStr(prevLine, -0, 1)
        rowLen := StrLen(prevLine)
    }
    ; MsgBox "Left Edge: " newRowLeftEdge "`nRight Edge: " newRowRightEdge "`nRow Length: " rowLen

    ; Build the split row
    Send "{Down}{Home}"
    splitRow := newRowLeftEdge StrRepeat(newRowHLine, rowLen - 2) newRowRightEdge . "{ENTER}" . leftEdge StrRepeat(" ",
        rowLen - 2) leftEdge
    Send splitRow . "{ENTER}"
    Send "{Blind}{Shift up}"
}

; ROUND-CORNERED table
:*:`:rtable:: {
    Sleep 100
    Send "╭──┬──╮{Shift ENTER}"
    Send "│  │  │{Shift ENTER}"
    Send "├──┼──┤{Shift ENTER}"
    Send "│  │  │{Shift ENTER}"
    Send "╰──┴──╯{Shift ENTER}"
    Send "{Blind}{Shift up}"
}

/* ------------------------------------
Gen1 Box of ole' (tbox)
┌──┐
│  │
└──┘
*/
:*:`:box:: {
    Sleep 100
    Send "┌──┐{ENTER}"
    Send "│  │{ENTER}"
    Send "└──┘{ENTER}"
    Send "{Blind}{Shift up}"
}

/* ------------------------------------
Gen1 Box of ole' with THICK lines (tbox-thick)
╔══╗
║  ║
╚══╝
*/
:*:##tbox-thick##:: {
    Sleep 100
    Send "╔══╗{ENTER}"
    Send "║  ║{ENTER}"
    Send "╚══╝{ENTER}"
    Send "{Blind}{Shift up}"
}

; ╭─────────────────────────────────────────────────────────────────────────────────────────╮
; │AUXILLARY HOTSTRINGS                                                                     │
; ├─────────────────────────────────────────────────────────────────────────────────────────┤
; │ NOTE: Short length hotstrings better in UWP apps like the Win11 version of Notepad.     |
; │ :X: Will execute the function instead of replacing the string with the literal value.   |
; │ :*: Ending characters not required.                                                     |
; │ :c: Case semsotove.                                                     |
; ╰─────────────────────────────────────────────────────────────────────────────────────────╯
; #HotString SI K-1
; Common Emojis (trimmed)
:X:`:blackcircle:: PasteWith("⚫")
:X:`:bluecircle:: PasteWith("🔵")
:X:`:bug:: PasteWith("🕷")
:X:`:check:: PasteWith("✔")
:X:`:checkmark:: PasteWith("✅")
:X:`:clock:: PasteWith("⏰")
:X:`:crossmark:: PasteWith("❎")
:X:`:error:: PasteWith("❗")
:X:`:file:: PasteWith("📄")
:X:`:fire:: PasteWith("🔥")
:X:`:folder:: PasteWith("📁")
:X:`:folderopen:: PasteWith("📂")
:X:`:ghost:: PasteWith("👻")
:X:`:greencircle:: PasteWith("🟢")
:X:`:heart:: PasteWith("❤")
:X:`:home:: PasteWith("🏠")
:X:`:info:: PasteWith("ℹ")
:X:`:lightbulb:: PasteWith("💡")
:X:`:link:: PasteWith("🔗")
:X:`:lookup:: PasteWith("🔍")
:X:`:noob:: PasteWith("🔰")
:X:`:ok:: PasteWith("👌")
:X:`:purplecircle:: PasteWith("🟣")
:X:`:question:: PasteWith("❓")
:X:`:sarcsmile:: PasteWith("🙃")
:X:`:search:: PasteWith("🔎")
:X:`:smile:: PasteWith("😀")
:X:`:sprout:: PasteWith("🌱")
:X:`:star:: PasteWith("⭐")
:X:`:thumbsdown:: PasteWith("👎")
:X:`:thumbsup:: PasteWith("👍")
:X:`:wait:: PasteWith("⏳")
:X:`:warning:: PasteWith("⚠")
:X:`:x:: PasteWith("❌")
:X:`:yellowcircle:: PasteWith("🟡")
:X:`:zap:: PasteWith("⚡")

; ANSI/ASCII (Often monospaced when using the right font)
:X:`:arrowdown:: PasteWith("↓")
:X:`:arrowleft:: PasteWith("←")
:X:`:arrowright:: PasteWith("→")
:X:`:arrowup:: PasteWith("↑")
:X:`:bullet:: PasteWith("• ")
:X:`:copyright:: PasteWith("©")
:X:`:divide:: PasteWith("÷")
:X:`:fuckoff:: PasteWith("୧༼ಠ益ಠ╭∩╮༽")
:X:`:fuckyou:: PasteWith("┌П┐(ಠ_ಠ)")
:X:`:idk:: PasteWith("¯\(°_o)/¯")
:X:`:kbdhold:: PasteWith("⭳")
:X:`:kbdreleSE:: PasteWith("⭱")
:X:`:kbdtap:: PasteWith("⭿")
:X:`:keyalt:: PasteWith("⌥")
:X:`:keybackspace:: PasteWith("⌫")
:X:`:keycmd:: PasteWith("⌘")
:X:`:keyctrl:: PasteWith("∧")
:X:`:keycaps:: PasteWith("⇪")
:X:`:keydel:: PasteWith("⌦")
:X:`:keyenter:: PasteWith("↵")
:X:`:keyescape:: PasteWith("⎋")
:X:`:keyins:: PasteWith("⎀")
:X:`:keymeta:: PasteWith("✦")
:X:`:keyshift:: PasteWith("⇧")
:X:`:keytab:: PasteWith("⇥")
:X:`:keyspace:: PasteWith("␣")
:X:`:keytab:: PasteWith("⇥")
:X:`:keywin:: PasteWith("⊞")
:X:`:multiply:: PasteWith("×")
:X:`:ohshit:: PasteWith("( º﹃º )")
:X:`:registered:: PasteWith("®")
:X:`:shrug:: PasteWith("¯\_(ツ)_/¯")
:X:`:tableflip:: PasteWith("(ノಠ益ಠ)ノ彡┻━┻")
:X:`:trademark:: PasteWith("™")
:X:`:hdots:: PasteWith("⋯")
:X:`:vdots:: PasteWith("⋮")
:X:`:ddots:: PasteWith("⋱")
:X:`:udots:: PasteWith("⋰")

; Tree / Box Drawing  — prefix ":" + ASCII shape hint
; NOTE: Use the 128 Unicode characteers (U+2500 to U+257F or https://www.compart.com/en/unicode/block/U+2500)
:XC:`:|::   PasteWith("┃")          ; '|' = vertical line
:XC:`:-::   PasteWith("━")          ; '-' = horizontal line
:XC:`:|-::  PasteWith("┣")          ; '|' + '-' = branch right
:XC:`:|--:: PasteWith("┣━━")        ; '|' + '-' + '-' = extended branch
:XC:`:|_::  PasteWith("┗")          ; '|' + '_' = end corner
:XC:`:|__:: PasteWith("┗━━")        ; '|' + '_' + '_' = extended end corner
:XC:`:+::   PasteWith("╋")          ; cross
:XC:`:-v-:: PasteWith("┳")          ; T down
:XC:`:-^-:: PasteWith("┻")          ; T up
:XC:`:-|::  PasteWith("┫")          ; '_' + '|' = branch left
:XC:`:r::   PasteWith("┏")          ; corner: 'r' = top-left
:XC:`:7::   PasteWith("┓")          ; corner: '7' = top-right
:XC:`:L::   PasteWith("┗")          ; corner: 'L' = bottom-left
:XC:`:J::   PasteWith("┛")          ; corner: 'J' = bottom-right   
:XC:`:|-d:: PasteWith("┣━━📁")      ; branch dir
:XC:`:|-f:: PasteWith("┣━━📄")      ; branch file
:XC:`:Ld::  PasteWith("┗━━📁")      ; end dir
:XC:`:Lf::  PasteWith("┗━━📄")      ; end file

; Character Sets that have no homes
/*
  #### 1. All Light (Classic Single)                                                                       
                                                                                                           
  • Characters: Corners: ┌ ┐ └ ┘ | Tees: ┬ ┴ ├ ┤ | Cross: ┼ | Lines: ─ │                                   
                                                                                                           
    ┌─────┬─────┐                                                                                          
    │  A  │  B  │                                                                                          
    ├─────┼─────┤                                                                                          
    │  C  │  D  │                                                                                          
    └─────┴─────┘                                                                                          
                                                                                                           
  #### 2. All Heavy (Bold / Thick)                                                                         
                                                                                                           
  • Characters: Corners: ┏ ┓ ┗ ┛ | Tees: ┳ ┻ ┣ ┫ | Cross: ╋ | Lines: ━ ┃                                   
                                                                                                           
    ┏━━━━━┳━━━━━┓                                                                                          
    ┃  A  ┃  B  ┃                                                                                          
    ┣━━━━━╋━━━━━┫                                                                                          
    ┃  C  ┃  D  ┃                                                                                          
    ┗━━━━━┻━━━━━┛                                                                                          
                                                                                                           
  #### 3. All Double (Retro / Framed)                                                                      
                                                                                                           
  • Characters: Corners: ╔ ╗ ╚ ╝ | Tees: ╦ ╩ ╠ ╣ | Cross: ╬ | Lines: ═ ║                                   
                                                                                                           
    ╔═════╦═════╗                                                                                          
    ║  A  ║  B  ║                                                                                          
    ╠═════╬═════╣                                                                                          
    ║  C  ║  D  ║                                                                                          
    ╚═════╩═════╝                                                                                          
  ──────                                                                                                   
  ### Group 2: Accent Outer Borders (2 Tables)                                                             
                                                                                                           
  Thick or double outer border to frame the table, with subtle light inner dividers.                       
                                                                                                           
  #### 4. Heavy Outer / Light Inner                                                                        
                                                                                                           
  • Key Transitions: Top/Bot Tees: ┯ ┷ | Left/Right Tees: ┠ ┨ | Center Cross: ┼                            
                                                                                                           
    ┏━━━━━┯━━━━━┓                                                                                          
    ┃  A  │  B  ┃                                                                                          
    ┠─────┼─────┨                                                                                          
    ┃  C  │  D  ┃                                                                                          
    ┗━━━━━┷━━━━━┛                                                                                          
                                                                                                           
  #### 5. Double Outer / Light Inner                                                                       
                                                                                                           
  • Key Transitions: Top/Bot Tees: ╤ ╧ | Left/Right Tees: ╟ ╢ | Center Cross: ┼                            
                                                                                                           
    ╔═════╤═════╗                                                                                          
    ║  A  │  B  ║                                                                                          
    ╟─────┼─────╢                                                                                          
    ║  C  │  D  ║                                                                                          
    ╚═════╧═════╝                                                                                          
  ──────                                                                                                   
  ### Group 3: Accent Inner Dividers (2 Tables)                                                            
                                                                                                           
  Light perimeter with pronounced inner dividers to emphasize the grid matrix.                             
                                                                                                           
  #### 6. Light Outer / Heavy Inner                                                                        
                                                                                                           
  • Key Transitions: Top/Bot Tees: ┰ ┸ | Left/Right Tees: ┝ ┥ | Center Cross: ╋                            
                                                                                                           
    ┌─────┰─────┐                                                                                          
    │  A  ┃  B  │                                                                                          
    ┝━━━━━╋━━━━━┥                                                                                          
    │  C  ┃  D  │                                                                                          
    └─────┸─────┘                                                                                          
                                                                                                           
  #### 7. Light Outer / Double Inner                                                                       
                                                                                                           
  • Key Transitions: Top/Bot Tees: ╥ ╨ | Left/Right Tees: ╞ ╡ | Center Cross: ╬                            
                                                                                                           
    ┌─────╥─────┐                                                                                          
    │  A  ║  B  │                                                                                          
    ╞═════╬═════╡                                                                                          
    │  C  ║  D  │                                                                                          
    └─────╨─────┘                                                                                          
  ──────                                                                                                   
  ### Group 4: Rounded Outer Borders (3 Tables)                                                            
                                                                                                           
  Light outer perimeter using rounded arc corners (╭ ╮ ╰ ╯).                                               
                                                                                                           
  #### 8. Rounded Outer / Light Inner                                                                      
                                                                                                           
    ╭─────┬─────╮                                                                                          
    │  A  │  B  │                                                                                          
    ├─────┼─────┤                                                                                          
    │  C  │  D  │                                                                                          
    ╰─────┴─────╯                                                                                          
                                                                                                           
  #### 9. Rounded Outer / Heavy Inner                                                                      
                                                                                                           
    ╭─────┰─────╮                                                                                          
    │  A  ┃  B  │                                                                                          
    ┝━━━━━╋━━━━━┥                                                                                          
    │  C  ┃  D  │                                                                                          
    ╰─────┸─────╯                                                                                          
                                                                                                           
  #### 10. Rounded Outer / Double Inner                                                                    
                                                                                                           
    ╭─────╥─────╮                                                                                          
    │  A  ║  B  │                                                                                          
    ╞═════╬═════╡                                                                                          
    │  C  ║  D  │                                                                                          
    ╰─────╨─────╯                  

*/

; Now() 
:X:`:yyyy:: PasteWith(FormatTime(A_Now, "yyyy"))
:X:`:yy:: PasteWith(FormatTime(A_Now, "yy"))
:X:`:mm:: PasteWith(FormatTime(A_Now, "MM"))
:X:`:dd:: PasteWith(FormatTime(A_Now, "dd"))

; Dates (TASK-51). Helpers live in lib/datetime.ahk. SendText: plain ASCII, no clipboard churn.
:X:`:today:: SendText(FormatTime(A_Now, "yyyy-MM-dd"))
:X:`:tmrw:: SendText(FormatTime(DateAdd(A_Now, 1, "Days"), "yyyy-MM-dd"))
:X:`:tomorrow:: SendText(FormatTime(DateAdd(A_Now, 1, "Days"), "yyyy-MM-dd"))
:X:`:yest:: SendText(FormatTime(DateAdd(A_Now, -1, "Days"), "yyyy-MM-dd"))
:X:`:dlong:: SendText(FormatTime(A_Now, "dddd, MMMM d, yyyy"))
:X:`:dus:: SendText(FormatTime(A_Now, "MM/dd/yyyy"))
:X:`:dshort:: SendText(FormatTime(A_Now, "MMM d"))

; Weekdays: next occurrence (never today); l-prefix = previous occurrence
:X:`:sun:: SendText(FormatTime(NextWeekday(1), "yyyy-MM-dd"))
:X:`:mon:: SendText(FormatTime(NextWeekday(2), "yyyy-MM-dd"))
:X:`:tue:: SendText(FormatTime(NextWeekday(3), "yyyy-MM-dd"))
:X:`:wed:: SendText(FormatTime(NextWeekday(4), "yyyy-MM-dd"))
:X:`:thu:: SendText(FormatTime(NextWeekday(5), "yyyy-MM-dd"))
:X:`:fri:: SendText(FormatTime(NextWeekday(6), "yyyy-MM-dd"))
:X:`:sat:: SendText(FormatTime(NextWeekday(7), "yyyy-MM-dd"))
:X:`:lsun:: SendText(FormatTime(NextWeekday(1, , -1), "yyyy-MM-dd"))
:X:`:lmon:: SendText(FormatTime(NextWeekday(2, , -1), "yyyy-MM-dd"))
:X:`:ltue:: SendText(FormatTime(NextWeekday(3, , -1), "yyyy-MM-dd"))
:X:`:lwed:: SendText(FormatTime(NextWeekday(4, , -1), "yyyy-MM-dd"))
:X:`:lthu:: SendText(FormatTime(NextWeekday(5, , -1), "yyyy-MM-dd"))
:X:`:lfri:: SendText(FormatTime(NextWeekday(6, , -1), "yyyy-MM-dd"))
:X:`:lsat:: SendText(FormatTime(NextWeekday(7, , -1), "yyyy-MM-dd"))

; Times
:X:`:now:: SendText(FormatTime(A_Now, "HH:mm"))
:X:`:now12:: SendText(FormatTime(A_Now, "h:mm tt"))
:X:`:ts:: SendText(FormatTime(A_Now, "yyyy-MM-dd HH:mm"))
:X:`:tsz:: SendText(FormatTime(A_Now, "yyyy-MM-dd'T'HH:mm:ss") . UtcOffsetString())

; Time zones: US abbreviations follow the US DST rule; :tz is the local Windows zone
:X:`:ET:: SendText(UsZoneAbbrev("E"))
:X:`:CT:: SendText(UsZoneAbbrev("C"))
:X:`:MT:: SendText(UsZoneAbbrev("M"))
:X:`:PT:: SendText(UsZoneAbbrev("P"))
:X:`:tz:: SendText(LocalZoneAbbrev())


; Common AI Prompts. Prefix used is '[[''
::`[`[rnr::Review and revise the following text:
; }
; #HotIf

; {
; ╭─────────────────────────────────────────────────────────────────────────────────────╮
; │AUXILLARY HOTSTRINGS                                                                 │
; ├─────────────────────────────────────────────────────────────────────────────────────┤
; │ NOTE: Short length hotstrings better in UWP apps like the Win11 version of Notepad. │
; ╰─────────────────────────────────────────────────────────────────────────────────────╯
; #HotString SI K-1
; Common Emojis (trimmed)
::/ask-q::😀
; Common AI Prompts. Prefix used is '[[''
::/ask-rnr::Review and revise the following text:
; }
; #HotIf
