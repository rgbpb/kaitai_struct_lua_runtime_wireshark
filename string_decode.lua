--
-- String decoder functions
--

local stringdecode = {}

-- From http://lua-users.org/wiki/LuaUnicode
local function utf8_to_32(utf8str)
    assert(type(utf8str) == "string")
    local res, seq, val = {}, 0, nil

    for i = 1, #utf8str do
        local c = string.byte(utf8str, i)
        if seq == 0 then
            table.insert(res, val)
            seq = c < 0x80 and 1 or c < 0xE0 and 2 or c < 0xF0 and 3 or
                  c < 0xF8 and 4 or --c < 0xFC and 5 or c < 0xFE and 6 or
                error("Invalid UTF-8 character sequence")
            val = c & (2^(8-seq) - 1)
        else
            val = (val << 6) | (c & 0x3F)
        end

        seq = seq - 1
    end

    table.insert(res, val)

    return res
end

-- Lazily loaded lookup tables, so dissectors that don't need them don't pay
-- for parsing them.
local sjis_rows, ibm437_high

local REPLACEMENT = 0xFFFD

local function decode_ibm437(str)
    if not ibm437_high then
        ibm437_high = require("string_decode_ibm437")
    end

    local out = {}
    for i = 1, #str do
        local b = str:byte(i)
        out[i] = utf8.char(b < 0x80 and b or ibm437_high[b - 0x7F])
    end

    return table.concat(out)
end

local function decode_sjis(str)
    if not sjis_rows then
        sjis_rows = require("string_decode_sjis")
    end

    local out, n, i, len = {}, 0, 1, #str
    while i <= len do
        local b = str:byte(i)
        local cp

        if b < 0x80 then
            cp = b
            i = i + 1
        elseif b >= 0xA1 and b <= 0xDF then
            -- half-width katakana
            cp = 0xFF61 + (b - 0xA1)
            i = i + 1
        else
            local row = sjis_rows[b]
            local trail = str:byte(i + 1)
            cp = REPLACEMENT
            if row and trail and trail >= 0x40 and trail <= 0xFC then
                local pos = (trail - 0x40) * 4 + 1
                local mapped = tonumber(row:sub(pos, pos + 3), 16)
                if mapped ~= 0 then
                    cp = mapped
                    i = i + 2
                else
                    i = i + 1
                end
            else
                i = i + 1
            end
        end

        n = n + 1
        out[n] = utf8.char(cp)
    end

    return table.concat(out)
end

function stringdecode.decode(str, encoding)
    local enc = encoding and encoding:lower() or "ascii"

    if enc == "ascii" then
        return str
    elseif enc == "utf-8" then
        local code_points = utf8_to_32(str)

        return utf8.char(table.unpack(code_points))
    elseif enc == "shift_jis" or enc == "shift-jis" or enc == "sjis" then
        return decode_sjis(str)
    elseif enc == "ibm437" or enc == "ibm-437" or enc == "cp437" then
        return decode_ibm437(str)
    else
        error("Encoding " .. encoding .. " not supported")
    end
end

return stringdecode
