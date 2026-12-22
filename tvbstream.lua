local class = require("class")

TVBStream = class.class()

function TVBStream:_init(tvb)
    self.tvb = tvb
    self._pos = 0
end

function TVBStream:close()
    -- empty
end

function TVBStream:seek(whence, offset)
    local len = self.tvb:len()
    whence = whence or "cur"

    if whence == "set" then
        self._pos = offset or 0
    elseif whence == "cur" then
        self._pos = self._pos + (offset or 0)
    elseif whence == "end" then
        self._pos = len + (offset or 0)
    else
        error("bad argument #1 to 'seek' (invalid option '" .. tostring(whence) .. "')", 2)
    end

    if self._pos < 0 then
        self._pos = 0
    elseif self._pos > len then
        self._pos = len
    end

    return self._pos
end

function TVBStream:read(num)
    local len = self.tvb:len()

    if num == "*all" then
        if self._pos == len then
            return nil
        end

        local ret = self.tvb:raw(self._pos)
        self._pos = len

        return ret
    elseif num <= 0 then
        return ""
    end

    if self._pos + num > len then
        num = len - self._pos
    end
    local ret = self.tvb:raw(self._pos, num)

    if ret:len() == 0 then
        return nil
    end

    self._pos = self._pos + num
    if self._pos > len then
        self._pos = len
    end

    return ret
end

function TVBStream:pos()
    return self._pos
end

--
-- Helpers used by the generated Wireshark dissectors. `tvb` is a Tvb or
-- TvbRange, `offset` is relative to it.
--

-- Returns what a substream over `data` should be backed by. If `data` is found
-- unchanged at `offset` (terminator or padding only cut off the end), that is a
-- slice of the packet, so highlighting keeps working. Otherwise (`process:`),
-- the bytes get their own data source.
function TVBStream.substream_tvb(tvb, offset, data, name)
    local len = tvb:len()

    if #data == 0 then
        if offset < len then
            return tvb(offset, 0)
        end
    elseif offset + #data <= len and tvb:raw(offset, #data) == data then
        return tvb(offset, #data)
    end

    return ByteArray.new(data, true):tvb(name)
end

-- Adds a byte array field whose value is `data`, parsed from `size` bytes at
-- `offset`. Wireshark takes the length of an FT_BYTES value from the range, not
-- from the Lua string, so the range must be exactly #data bytes long (a longer
-- one makes it read past the end of the string). set_len() then extends the
-- highlighting over the terminator/padding without changing the value.
function TVBStream.add_bytes(tree, field, tvb, offset, size, data, name)
    if #data <= size and (#data > 0 or offset < tvb:len()) then
        local item = tree:add(field, tvb(offset, #data), data)
        item:set_len(size)
        return item
    end

    local source = ByteArray.new(data, true):tvb(name)
    return tree:add(field, source(0, #data), data)
end
