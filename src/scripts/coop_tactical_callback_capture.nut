// Bounded, read-only capture of exact 1.5.0.15 player.onSerialize callbacks.
// AC1 is a typed call log, NOT the engine's binary save stream.
this.coop_tactical_callback_capture <- {
    MaxBytes = 65536,
    MaxCalls = 4096,
    MaxStringBytes = 2048,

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

    function makeWriter()
    {
        local owner = this;
        return {
            Calls = [],
            TextBytes = 0,
            Failed = false,
            function append( _kind, _value )
            {
                if (this.Failed) return;
                local line = _kind + "|" + _value + "\n";
                if (this.Calls.len() >= owner.MaxCalls ||
                    this.TextBytes + line.len() > owner.MaxBytes)
                {
                    this.Failed = true;
                    return;
                }
                this.Calls.push(line);
                this.TextBytes += line.len();
            },
            function integer( _kind, _value, _low, _high )
            {
                if (typeof _value != "integer" ||
                    _value < _low || _value > _high)
                {
                    this.Failed = true;
                    return;
                }
                this.append(_kind, "" + _value);
            },
            function writeU8( _value ) { this.integer("U8", _value, 0, 255); },
            function writeU16( _value ) { this.integer("U16", _value, 0, 65535); },
            // Squirrel 32-bit signed integer represents U32's raw bit pattern.
            function writeU32( _value ) {
                this.integer("U32", _value, -2147483647 - 1, 2147483647);
            },
            function writeI8( _value ) { this.integer("I8", _value, -128, 127); },
            function writeI16( _value ) { this.integer("I16", _value, -32768, 32767); },
            function writeI32( _value ) {
                this.integer("I32", _value, -2147483647 - 1, 2147483647);
            },
            function writeF32( _value )
            {
                if ((typeof _value != "float" && typeof _value != "integer") ||
                    !(_value >= -3.4028234e38 && _value <= 3.4028234e38))
                {
                    this.Failed = true;
                    return;
                }
                this.append("F32", format("%.9g", _value.tofloat()));
            },
            function writeBool( _value )
            {
                if (typeof _value != "bool" &&
                    !(typeof _value == "integer" &&
                    (_value == 0 || _value == 1))) this.Failed = true;
                else this.append("B", _value ? "1" : "0");
            },
            function writeString( _value )
            {
                if (typeof _value != "string" ||
                    _value.len() > owner.MaxStringBytes)
                {
                    this.Failed = true;
                    return;
                }
                local hex = "";
                local digits = "0123456789ABCDEF";
                for (local i = 0; i < _value.len(); i = ++i)
                {
                    local c = _value[i] & 255;
                    hex += digits.slice(c >> 4, (c >> 4) + 1);
                    hex += digits.slice(c & 15, (c & 15) + 1);
                }
                this.append("S", hex);
            }
        };
    },

    function captureActor( _actor, _sourceId )
    {
        if (_actor == null || !this.validId(_sourceId)) return null;
        local writer = this.makeWriter();
        try { _actor.onSerialize(writer); }
        catch (e) { return null; }
        if (writer.Failed) return null;
        local header = "AC1|" + _sourceId + "|" + writer.Calls.len() + "\n";
        if (header.len() + writer.TextBytes > this.MaxBytes) return null;
        local text = header;
        foreach (line in writer.Calls) text += line;
        return { version = 1, sourceId = _sourceId,
            callCount = writer.Calls.len(), bytes = text.len(), text = text };
    }
};
