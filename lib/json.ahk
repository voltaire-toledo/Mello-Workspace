#Requires AutoHotkey v2.0
; ╭════════════════════════════════════════════════════════════════════════════╮
; ║  JSON.AHK                                                                  ║
; ║  Zero-dependency, UTF-8-safe JSON parser & serializer for AutoHotkey v2.   ║
; ║  Preserves emojis, box-drawing/table chars, and Nerd Font Unicode glyphs.  ║
; ╰════════════════════════════════════════════════════════════════════════════╯

JsonParse(jsonStr) {
    pos := 1
    len := StrLen(jsonStr)
    _JsonSkipWs(jsonStr, &pos, len)
    if (pos > len)
        throw ValueError("Empty JSON input")
    val := _JsonParseValue(jsonStr, &pos, len)
    _JsonSkipWs(jsonStr, &pos, len)
    if (pos <= len)
        throw ValueError("Unexpected trailing characters at position " pos)
    return val
}

JsonStringify(val, indent := 2, level := 0) {
    if (val is Map) {
        if (val.Count = 0)
            return "{}"
        pad := indent > 0 ? _JsonRepeat(" ", (level + 1) * indent) : ""
        closePad := indent > 0 ? _JsonRepeat(" ", level * indent) : ""
        nl := indent > 0 ? "`n" : ""
        sep := indent > 0 ? ": " : ":"
        out := "{" nl
        first := true
        for k, v in val {
            if !first
                out .= "," nl
            first := false
            out .= pad _JsonEscapeString(String(k)) sep JsonStringify(v, indent, level + 1)
        }
        return out nl closePad "}"
    }
    if (val is Array) {
        if (val.Length = 0)
            return "[]"
        pad := indent > 0 ? _JsonRepeat(" ", (level + 1) * indent) : ""
        closePad := indent > 0 ? _JsonRepeat(" ", level * indent) : ""
        nl := indent > 0 ? "`n" : ""
        out := "[" nl
        for i, v in val {
            if (i > 1)
                out .= "," nl
            out .= pad JsonStringify(v, indent, level + 1)
        }
        return out nl closePad "]"
    }
    if (val is Object && HasProp(val, "__JsonType")) {
        if (val.__JsonType = "bool")
            return val.value ? "true" : "false"
        if (val.__JsonType = "null")
            return "null"
    }
    if (Type(val) = "Integer" || Type(val) = "Float")
        return String(val)
    return _JsonEscapeString(String(val))
}

JsonBool(b) {
    return { __JsonType: "bool", value: !!b }
}

JsonNull() {
    return { __JsonType: "null" }
}

_JsonSkipWs(str, &pos, len) {
    while (pos <= len) {
        ch := SubStr(str, pos, 1)
        if (ch = " " || ch = "`t" || ch = "`r" || ch = "`n")
            pos++
        else
            break
    }
}

_JsonParseValue(str, &pos, len) {
    _JsonSkipWs(str, &pos, len)
    if (pos > len)
        throw ValueError("Unexpected end of JSON at position " pos)
    ch := SubStr(str, pos, 1)
    if (ch = "{")
        return _JsonParseObject(str, &pos, len)
    if (ch = "[")
        return _JsonParseArray(str, &pos, len)
    if (ch = '"')
        return _JsonParseString(str, &pos, len)
    if (ch = "t" && SubStr(str, pos, 4) = "true") {
        pos += 4
        return true
    }
    if (ch = "f" && SubStr(str, pos, 5) = "false") {
        pos += 5
        return false
    }
    if (ch = "n" && SubStr(str, pos, 4) = "null") {
        pos += 4
        return ""
    }
    if (ch = "-" || (Ord(ch) >= 48 && Ord(ch) <= 57))
        return _JsonParseNumber(str, &pos, len)
    throw ValueError("Unexpected character '" ch "' at position " pos)
}

_JsonParseObject(str, &pos, len) {
    obj := Map()
    pos++ ; skip '{'
    _JsonSkipWs(str, &pos, len)
    if (pos <= len && SubStr(str, pos, 1) = "}") {
        pos++
        return obj
    }
    loop {
        _JsonSkipWs(str, &pos, len)
        if (pos > len || SubStr(str, pos, 1) != '"')
            throw ValueError("Expected string key at position " pos)
        key := _JsonParseString(str, &pos, len)
        _JsonSkipWs(str, &pos, len)
        if (pos > len || SubStr(str, pos, 1) != ":")
            throw ValueError("Expected ':' at position " pos)
        pos++
        obj[key] := _JsonParseValue(str, &pos, len)
        _JsonSkipWs(str, &pos, len)
        if (pos > len)
            throw ValueError("Unterminated object")
        ch := SubStr(str, pos, 1)
        if (ch = "}") {
            pos++
            return obj
        }
        if (ch != ",")
            throw ValueError("Expected ',' or '}' at position " pos)
        pos++
    }
}

_JsonParseArray(str, &pos, len) {
    arr := []
    pos++ ; skip '['
    _JsonSkipWs(str, &pos, len)
    if (pos <= len && SubStr(str, pos, 1) = "]") {
        pos++
        return arr
    }
    loop {
        arr.Push(_JsonParseValue(str, &pos, len))
        _JsonSkipWs(str, &pos, len)
        if (pos > len)
            throw ValueError("Unterminated array")
        ch := SubStr(str, pos, 1)
        if (ch = "]") {
            pos++
            return arr
        }
        if (ch != ",")
            throw ValueError("Expected ',' or ']' at position " pos)
        pos++
    }
}

_JsonParseString(str, &pos, len) {
    pos++ ; skip opening '"'
    out := ""
    while (pos <= len) {
        ch := SubStr(str, pos, 1)
        if (ch = '"') {
            pos++
            return out
        }
        if (ch = "\") {
            pos++
            if (pos > len)
                throw ValueError("Unterminated escape sequence")
            esc := SubStr(str, pos, 1)
            if (esc = '"' || esc = "\" || esc = "/")
                out .= esc
            else if (esc = "b")
                out .= "`b"
            else if (esc = "f")
                out .= "`f"
            else if (esc = "n")
                out .= "`n"
            else if (esc = "r")
                out .= "`r"
            else if (esc = "t")
                out .= "`t"
            else if (esc = "u") {
                hex := SubStr(str, pos + 1, 4)
                if (StrLen(hex) < 4)
                    throw ValueError("Invalid unicode escape at position " pos)
                code := Integer("0x" hex)
                pos += 4
                ; Handle UTF-16 surrogate pairs (e.g. emojis > U+FFFF)
                if (code >= 0xD800 && code <= 0xDBFF && SubStr(str, pos + 1, 2) = "\u") {
                    hex2 := SubStr(str, pos + 3, 4)
                    if (StrLen(hex2) = 4) {
                        low := Integer("0x" hex2)
                        if (low >= 0xDC00 && low <= 0xDFFF) {
                            code := 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00)
                            pos += 6
                        }
                    }
                }
                out .= Chr(code)
            } else {
                throw ValueError("Invalid escape '\" esc "' at position " pos)
            }
            pos++
        } else {
            out .= ch
            pos++
        }
    }
    throw ValueError("Unterminated string")
}

_JsonParseNumber(str, &pos, len) {
    start := pos
    if (SubStr(str, pos, 1) = "-")
        pos++
    isFloat := false
    while (pos <= len) {
        ch := SubStr(str, pos, 1)
        if (Ord(ch) >= 48 && Ord(ch) <= 57) {
            pos++
        } else if (ch = "." || ch = "e" || ch = "E" || ch = "+" || ch = "-") {
            if ((ch = "+" || ch = "-") && pos = start)
                break
            isFloat := true
            pos++
        } else {
            break
        }
    }
    numStr := SubStr(str, start, pos - start)
    return isFloat ? Float(numStr) : Integer(numStr)
}

_JsonEscapeString(str) {
    out := '"'
    len := StrLen(str)
    loop len {
        ch := SubStr(str, A_Index, 1)
        code := Ord(ch)
        if (ch = '"')
            out .= '\"'
        else if (ch = "\")
            out .= "\\"
        else if (ch = "`b")
            out .= "\b"
        else if (ch = "`f")
            out .= "\f"
        else if (ch = "`n")
            out .= "\n"
        else if (ch = "`r")
            out .= "\r"
        else if (ch = "`t")
            out .= "\t"
        else if (code < 0x20)
            out .= Format("\u{:04x}", code)
        else
            out .= ch
    }
    return out '"'
}

_JsonRepeat(str, count) {
    out := ""
    loop count
        out .= str
    return out
}
