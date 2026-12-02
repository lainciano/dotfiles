-- >>> grootshell-overlay (Ajustes: Telas e Teclado)
-- What the user changes in Ajustes (grootshell) goes to two small JSON files
-- next to this config, monitors.json and input.json, written only when the
-- user keeps a change. They are merged ON TOP of machine.lua: monitors per
-- `output` (an entry replaces only the keys it has), input key by key.
--
-- Nothing here may stop Hyprland from loading: every read and decode is
-- guarded, an unreadable or invalid file is ignored with one log line, and
-- only known keys with values of the expected shape are taken (so nothing
-- from the files can reach a Lua string unchecked). Same rules, same test
-- vectors, as services/system/monitors.js in the grootshell repo.
--
-- A global, so `hyprctl eval` chunks (Ajustes' "Restaurar padrão") can reach
-- it and grootshell_base_input.
grootshell_overlay = (function()
    local M = {}
    local MAX_BYTES = 65536
    local MAX_DEPTH = 8
    local NULL = {}
    local ARRAYS = setmetatable({}, { __mode = "k" })

    local function log(msg)
        if print then print("grootshell overlay: " .. msg) end
    end
    M.log = log

    -- A small JSON decoder: objects, arrays, strings (with escapes), numbers,
    -- true/false/null. Errors with a message on anything else.
    local function decode(text)
        local pos = 1
        local depth = 0
        local len = #text

        local function fail(why)
            error({ json = why .. " at byte " .. pos }, 0)
        end
        local function ws()
            local _, e = string.find(text, "^[ \t\r\n]*", pos)
            pos = e + 1
        end
        local value

        local function utf8(cp)
            if cp < 0x80 then return string.char(cp) end
            if cp < 0x800 then
                return string.char(0xC0 + math.floor(cp / 0x40), 0x80 + cp % 0x40)
            end
            return string.char(0xE0 + math.floor(cp / 0x1000), 0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
        end

        local function str()
            pos = pos + 1 -- opening quote
            local out = {}
            while true do
                if pos > len then fail("unterminated string") end
                local c = string.sub(text, pos, pos)
                local b = string.byte(c)
                if c == '"' then
                    pos = pos + 1
                    return table.concat(out)
                elseif c == "\\" then
                    local e = string.sub(text, pos + 1, pos + 1)
                    local simple = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
                    if simple[e] then
                        out[#out + 1] = simple[e]
                        pos = pos + 2
                    elseif e == "u" then
                        local hex = string.sub(text, pos + 2, pos + 5)
                        if not string.find(hex, "^%x%x%x%x$") then fail("bad \\u escape") end
                        local cp = tonumber(hex, 16)
                        if cp >= 0xD800 and cp <= 0xDFFF then fail("surrogate escape") end
                        out[#out + 1] = utf8(cp)
                        pos = pos + 6
                    else
                        fail("bad escape")
                    end
                elseif b < 0x20 then
                    fail("control character in string")
                else
                    out[#out + 1] = c
                    pos = pos + 1
                end
            end
        end

        local function num()
            local s, e = string.find(text, "^-?%d+", pos)
            if not s then fail("bad number") end
            -- JSON has no leading zeros ("01"); neither does the JS side.
            if string.find(text, "^-?0%d", pos) then fail("leading zero") end
            local _, f = string.find(text, "^%.%d+", e + 1)
            if f then e = f end
            local _, x = string.find(text, "^[eE][+-]?%d+", e + 1)
            if x then e = x end
            local n = tonumber(string.sub(text, pos, e))
            if not n then fail("bad number") end
            pos = e + 1
            return n
        end

        local function container(open)
            depth = depth + 1
            if depth > MAX_DEPTH then fail("nested too deep") end
            pos = pos + 1
            local t = {}
            ws()
            if open == "[" then
                ARRAYS[t] = true
                if string.sub(text, pos, pos) == "]" then
                    pos = pos + 1
                    depth = depth - 1
                    return t
                end
                local i = 0
                while true do
                    i = i + 1
                    t[i] = value()
                    ws()
                    local c = string.sub(text, pos, pos)
                    pos = pos + 1
                    if c == "]" then break end
                    if c ~= "," then fail("expected , or ]") end
                end
            else
                if string.sub(text, pos, pos) == "}" then
                    pos = pos + 1
                    depth = depth - 1
                    return t
                end
                while true do
                    ws()
                    if string.sub(text, pos, pos) ~= '"' then fail("expected a key") end
                    local k = str()
                    ws()
                    if string.sub(text, pos, pos) ~= ":" then fail("expected :") end
                    pos = pos + 1
                    t[k] = value()
                    ws()
                    local c = string.sub(text, pos, pos)
                    pos = pos + 1
                    if c == "}" then break end
                    if c ~= "," then fail("expected , or }") end
                end
            end
            depth = depth - 1
            return t
        end

        value = function()
            ws()
            local c = string.sub(text, pos, pos)
            if c == "{" or c == "[" then return container(c) end
            if c == '"' then return str() end
            if c == "-" or string.find(c, "^%d$") then return num() end
            if string.sub(text, pos, pos + 3) == "true" then pos = pos + 4; return true end
            if string.sub(text, pos, pos + 4) == "false" then pos = pos + 5; return false end
            if string.sub(text, pos, pos + 3) == "null" then pos = pos + 4; return NULL end
            fail("unexpected character")
        end

        local v = value()
        ws()
        if pos <= len then fail("trailing characters") end
        return v
    end

    -- text -> the decoded value, or nil and why.
    function M.decode(text)
        if type(text) ~= "string" then return nil, "not text" end
        if #text > MAX_BYTES then return nil, "file too large" end
        local ok, v = pcall(decode, text)
        if ok then return v end
        if type(v) == "table" and v.json then return nil, v.json end
        return nil, tostring(v)
    end

    function M.is_array(t)
        return ARRAYS[t] == true
    end

    -- The file's text, or nil when there is none (a missing file is the
    -- normal case: nothing was ever saved).
    function M.read(path)
        local ok, text = pcall(function()
            local f = io.open(path, "rb")
            if not f then return nil end
            local data = f:read(MAX_BYTES + 1)
            f:close()
            return data
        end)
        if not ok then
            log("cannot read " .. path .. ": " .. tostring(text))
            return nil
        end
        return text
    end

    -- An overlay document: a JSON object. nil (and a log line) otherwise.
    local function doc_of(text, what)
        if text == nil then return nil end
        if not string.find(text, "%S") then return nil end
        local v, err = M.decode(text)
        if v == nil then
            log(what .. " ignored: " .. tostring(err))
            return nil
        end
        if type(v) ~= "table" or ARRAYS[v] then
            log(what .. " ignored: not an object")
            return nil
        end
        return v
    end

    -- A whole number, written "40" or "40.0" or "4e1" alike (the JS side
    -- cannot tell them apart). integer() hands it on as a Lua 5.4 integer,
    -- which is what Hyprland's integer options take.
    local function is_int(v)
        return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge and math.floor(v) == v
    end
    local function integer(v)
        if math.tointeger then return math.tointeger(v) or v end
        return v
    end
    local function nat(s)
        return s == "0" or string.find(s, "^[1-9]%d*$") ~= nil
    end

    local function valid_output(v)
        return type(v) == "string" and string.find(v, "^[%w%._%-]+$") ~= nil
    end

    local function valid_monitor_key(k, v)
        if k == "mode" then
            -- Never zero, never a leading 0: "0x0" is "no resolution" to Hyprland.
            return type(v) == "string" and (string.find(v, "^[1-9]%d*x[1-9]%d*$") ~= nil
                or string.find(v, "^[1-9]%d*x[1-9]%d*@[1-9]%d*$") ~= nil
                or string.find(v, "^[1-9]%d*x[1-9]%d*@[1-9]%d*%.%d+$") ~= nil)
        elseif k == "position" then
            if type(v) ~= "string" then return false end
            local x, y = string.match(v, "^%-?(%d+)x%-?(%d+)$")
            return x ~= nil and nat(x) and nat(y)
        elseif k == "scale" then
            return type(v) == "number" and v >= 0.25 and v <= 4
        end
        return false
    end
    local MONITOR_KEYS = { "mode", "position", "scale" }

    local function valid_input_key(k, v)
        if k == "kb_layout" then
            return type(v) == "string" and string.find(v, "^[%w_,%-]+$") ~= nil
        elseif k == "kb_variant" then
            return type(v) == "string" and string.find(v, "^[%w_,%-]*$") ~= nil
        elseif k == "kb_options" then
            return type(v) == "string" and string.find(v, "^[%w_,:%-]*$") ~= nil
        elseif k == "repeat_rate" then
            return is_int(v) and v >= 1 and v <= 200
        elseif k == "repeat_delay" then
            return is_int(v) and v >= 100 and v <= 2000
        end
        return false
    end
    local INPUT_KEYS = { "kb_layout", "kb_variant", "kb_options", "repeat_rate", "repeat_delay" }

    local function copy(t)
        local out = {}
        for k, v in pairs(t) do out[k] = v end
        return out
    end

    -- base: machine.lua's monitor list. text: monitors.json's text (or nil).
    -- Returns the merged list (a new one; base is not touched) and the
    -- overlay's primary output, or nil.
    function M.merge_monitors(base, text)
        local out = {}
        for i, e in ipairs(base or {}) do out[i] = copy(e) end
        local ok, primary = pcall(function()
            local doc = doc_of(text, "monitors.json")
            if not doc then return nil end
            local primary = valid_output(doc.primary) and doc.primary or nil
            local list = doc.monitors
            if list == nil then return primary end
            if type(list) ~= "table" or not ARRAYS[list] then
                log("monitors.json: 'monitors' is not a list")
                return primary
            end
            for _, e in ipairs(list) do
                if type(e) == "table" and not ARRAYS[e] and valid_output(e.output) then
                    local keys = {}
                    for _, k in ipairs(MONITOR_KEYS) do
                        if valid_monitor_key(k, e[k]) then keys[#keys + 1] = k end
                    end
                    if #keys > 0 then
                        local at
                        for i, b in ipairs(out) do
                            if b.output == e.output then at = i; break end
                        end
                        if not at then
                            local catch_all
                            for i, b in ipairs(out) do
                                if b.output == "" then catch_all = i; break end
                            end
                            at = catch_all or (#out + 1)
                            table.insert(out, at, { output = e.output })
                        end
                        for _, k in ipairs(keys) do out[at][k] = e[k] end
                    end
                end
            end
            return primary
        end)
        if not ok then
            log("monitors.json ignored: " .. tostring(primary))
            out = {}
            for i, e in ipairs(base or {}) do out[i] = copy(e) end
            return out, nil
        end
        return out, primary
    end

    -- base: the input table. text: input.json's text (or nil). A new table.
    -- New layouts without variants clear the variants: they were paired with
    -- the old layouts.
    function M.merge_input(base, text)
        local out = copy(base or {})
        local ok, err = pcall(function()
            local doc = doc_of(text, "input.json")
            if not doc then return end
            local layout_set, variant_set = false, false
            for _, k in ipairs(INPUT_KEYS) do
                if valid_input_key(k, doc[k]) then
                    out[k] = type(doc[k]) == "number" and integer(doc[k]) or doc[k]
                    if k == "kb_layout" then layout_set = true end
                    if k == "kb_variant" then variant_set = true end
                end
            end
            if layout_set and not variant_set then out.kb_variant = "" end
        end)
        if not ok then
            log("input.json ignored: " .. tostring(err))
            return copy(base or {})
        end
        return out
    end

    return M
end)()
-- <<< grootshell-overlay
