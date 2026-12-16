// Isolated AC1 typed-log reader for detached exact 1.5.0.15 callbacks.
// It is NOT a native save reader and must never be passed to a live actor.
this.coop_tactical_callback_reader <- {
    function validId( _id )
    {
        if (typeof _id != "string" || _id.len() == 0 || _id.len() > 64)
            return false;
        for (local i = 0; i < _id.len(); i = ++i)
        {
            local c = _id[i] & 255;
            if (!((c >= 48 && c <= 57) || (c >= 65 && c <= 90) ||
                (c >= 97 && c <= 122) || c == 58 || c == 95 || c == 45))
                return false;
        }
        return true;
    },
    function splitChar( _text, _sep )
    {
        local parts = [];
        local start = 0;
        for (local i = 0; i < _text.len(); i = ++i)
            if (_text[i] == _sep)
            {
                parts.push(_text.slice(start, i));
                start = i + 1;
            }
        parts.push(_text.slice(start));
        return parts;
    },
    function number( _text, _min, _max )
    {
        if (typeof _text != "string" || _text.len() == 0 ||
            _text.len() > 11) return null;
        local negative = _text[0] == 45;
        local start = negative ? 1 : 0;
        if (start == _text.len() ||
            (_text.len() - start > 1 && _text[start] == 48)) return null;
        for (local i = start; i < _text.len(); i = ++i)
            if (_text[i] < 48 || _text[i] > 57) return null;
        local n;
        try { n = _text.tointeger(); }
        catch (e) { return null; }
        return "" + n == _text && n >= _min && n <= _max ? n : null;
    },
    function unhex( _text )
    {
        if (_text.len() > 4096 || (_text.len() & 1) != 0) return null;
        local digits = "0123456789ABCDEF";
        local out = "";
        for (local i = 0; i < _text.len(); i += 2)
        {
            local hi = digits.find(_text.slice(i, i + 1));
            local lo = digits.find(_text.slice(i + 1, i + 2));
            if (hi == null || lo == null) return null;
            out += format("%c", hi * 16 + lo);
        }
        return out;
    },
    function parse( _text )
    {
        if (typeof _text != "string" || _text.len() > 65536 ||
            _text.len() < 9 || _text[_text.len() - 1] != 10)
            return null;
        local lines = this.splitChar(_text, 10);
        if (lines[lines.len() - 1] != "") return null;
        local header = this.splitChar(lines[0], 124);
        if (header.len() != 3 || header[0] != "AC1" ||
            !this.validId(header[1]))
            return null;
        local count = this.number(header[2], 0, 4096);
        if (count == null || lines.len() != count + 2) return null;
        local calls = [];
        for (local i = 0; i < count; i = ++i)
        {
            local pair = this.splitChar(lines[i + 1], 124);
            if (pair.len() != 2) return null;
            local kind = pair[0];
            local raw = pair[1];
            local value = null;
            if (kind == "S") value = this.unhex(raw);
            else if (kind == "B")
            {
                if (raw != "0" && raw != "1") return null;
                value = raw == "1";
            }
            else if (kind == "F32")
            {
                if (raw.len() > 24) return null;
                try { value = raw.tofloat(); }
                catch (e) { return null; }
                if (!(value >= -3.4028234e38 && value <= 3.4028234e38) ||
                    format("%.9g", value) != raw) return null;
            }
            else if (kind == "U8") value = this.number(raw, 0, 255);
            else if (kind == "U16") value = this.number(raw, 0, 65535);
            else if (kind == "I8") value = this.number(raw, -128, 127);
            else if (kind == "I16") value = this.number(raw, -32768, 32767);
            else if (kind == "U32" || kind == "I32")
                value = this.number(raw, -2147483647 - 1, 2147483647);
            else return null;
            if (value == null) return null;
            calls.push({ kind = kind, value = value });
        }
        return {
            SourceId = header[1], Calls = calls, Cursor = 0,
            MetaData = { getVersion = function() { return 64; } },
            function getMetaData() { return this.MetaData; },
            function take( _kind )
            {
                if (this.Cursor >= this.Calls.len()) throw "AC1 exhausted";
                local c = this.Calls[this.Cursor++];
                if (c.kind != _kind) throw "AC1 type mismatch";
                return c.value;
            },
            function readU8()
            {
                if (this.Cursor < this.Calls.len() &&
                    this.Calls[this.Cursor].kind == "B")
                    return this.take("B") ? 1 : 0;
                return this.take("U8");
            },
            function readBool()
            {
                if (this.Cursor < this.Calls.len() &&
                    this.Calls[this.Cursor].kind == "U8")
                {
                    local n = this.take("U8");
                    if (n > 1) throw "AC1 bool byte out of range";
                    return n != 0;
                }
                return this.take("B");
            },
            function readU16() { return this.take("U16"); },
            function readU32() { return this.take("U32"); },
            function readI8() { return this.take("I8"); },
            function readI16() { return this.take("I16"); },
            function readI32() { return this.take("I32"); },
            function readF32() { return this.take("F32"); },
            function readString() { return this.take("S"); },
            function atEnd() { return this.Cursor == this.Calls.len(); }
        };
    }
};
