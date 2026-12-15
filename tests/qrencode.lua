local T = ...

local EC_H = 4

-- Valid 15-bit format strings for EC level H, masks 0-7 (ISO/IEC 18004 Table C.1).
local FORMAT_H = {
    ["001011010001001"] = 0,
    ["001001110111110"] = 1,
    ["001110011100111"] = 2,
    ["001100111010000"] = 3,
    ["000011101100010"] = 4,
    ["000001001010101"] = 5,
    ["000110100001100"] = 6,
    ["000100000111011"] = 7,
}

local function encode(text)
    local ns = T.load_addon(nil)
    local ok, tab = ns.qrcode(text, EC_H)
    T.ok(ok, tab)
    return tab
end

-- 0-based (row, col); the matrix is indexed [col][row].
local function dark(tab, r, c)
    return tab[c + 1][r + 1] > 0
end

local function bits(tab, coords)
    local s = {}
    for i, rc in ipairs(coords) do
        s[i] = dark(tab, rc[1], rc[2]) and "1" or "0"
    end
    return table.concat(s)
end

local function format_copies(tab)
    local n = #tab
    local a = {}
    for c = 0, 5 do a[#a + 1] = { 8, c } end
    a[#a + 1] = { 8, 7 }
    a[#a + 1] = { 8, 8 }
    a[#a + 1] = { 7, 8 }
    for r = 5, 0, -1 do a[#a + 1] = { r, 8 } end

    local b = {}
    for r = n - 1, n - 7, -1 do b[#b + 1] = { r, 8 } end
    for c = n - 8, n - 1 do b[#b + 1] = { 8, c } end

    return bits(tab, a), bits(tab, b)
end

local function decode_format(s)
    return FORMAT_H[s] or FORMAT_H[s:reverse()]
end

local function check_finder(tab, top, left)
    for dr = 0, 6 do
        for dc = 0, 6 do
            local ring = math.max(math.abs(dr - 3), math.abs(dc - 3))
            T.eq(dark(tab, top + dr, left + dc), ring ~= 2,
                string.format("finder at (%d,%d) module (%d,%d)", top, left, dr, dc))
        end
    end
end

local function check_structure(tab)
    local n = #tab
    T.eq((n - 17) % 4, 0, "size is 17 + 4 * version")
    for x = 1, n do
        T.eq(#tab[x], n, "matrix is square")
        for y = 1, n do
            T.eq(type(tab[x][y]), "number", "module value")
        end
    end

    check_finder(tab, 0, 0)
    check_finder(tab, 0, n - 7)
    check_finder(tab, n - 7, 0)

    for i = 8, n - 9 do
        T.eq(dark(tab, 6, i), i % 2 == 0, "horizontal timing pattern at " .. i)
        T.eq(dark(tab, i, 6), i % 2 == 0, "vertical timing pattern at " .. i)
    end

    T.ok(dark(tab, n - 8, 8), "dark module")

    local f1, f2 = format_copies(tab)
    local m1, m2 = decode_format(f1), decode_format(f2)
    T.ok(m1, "format info copy 1 is a valid EC level H string: " .. f1)
    T.ok(m2, "format info copy 2 is a valid EC level H string: " .. f2)
    T.eq(m1, m2, "both format info copies name the same mask")
end

T.test("qrencode: short text gives a version 1 symbol", function()
    T.eq(#encode("HELLO"), 21)
end)

T.test("qrencode: structure is valid for numeric, alphanumeric and binary input", function()
    for _, text in ipairs({
        "0123456789",
        "HELLO WORLD",
        "https://github.com/tg123/qrcode-wow",
        "\228\189\160\229\165\189 world, mixed UTF-8 \226\156\147",
    }) do
        check_structure(encode(text))
    end
end)

T.test("qrencode: version grows with input and is capped at 40", function()
    local prev = 0
    for _, len in ipairs({ 1, 50, 200, 600, 1273 }) do
        local n = #encode(string.rep("x", len))
        T.ok(n >= prev, "size does not shrink as input grows")
        prev = n
    end
    T.eq(prev, 177, "max byte payload uses version 40")
end)

T.test("qrencode: large symbol has valid structure", function()
    check_structure(encode(string.rep("x", 1273)))
end)

T.test("qrencode: capacity limits at EC level H", function()
    local ns = T.load_addon(nil)
    for _, c in ipairs({ { "x", 1273 }, { "1", 3057 }, { "A", 1852 } }) do
        local ok = ns.qrcode(string.rep(c[1], c[2]), EC_H)
        T.ok(ok, string.format("%d x %q fits", c[2], c[1]))

        local ok2, err = ns.qrcode(string.rep(c[1], c[2] + 1), EC_H)
        T.eq(ok2, false, string.format("%d x %q is rejected", c[2] + 1, c[1]))
        T.eq(err, "Text too long for a QR code")
    end
end)

T.test("qrencode: output is deterministic", function()
    local a, b = encode("same input"), encode("same input")
    for x = 1, #a do
        for y = 1, #a do
            T.eq(a[x][y] > 0, b[x][y] > 0, "module " .. x .. "," .. y)
        end
    end
end)

T.test("addon: loading and using it leaks no globals", function()
    local before = {}
    for k in pairs(_G) do
        before[k] = true
    end
    local allowed = {
        -- stubs
        UIParent = true, UISpecialFrames = true, SlashCmdList = true, BackdropTemplateMixin = true,
        tinsert = true, strtrim = true, CreateFrame = true,
        -- the addon's own
        SLASH_QRCODE1 = true, QRCodeWowDB = true, QRCodeWowFrame = true,
    }

    local ns = T.load_addon(nil)
    ns.qrcode("leak check " .. string.rep("y", 300), EC_H)
    SlashCmdList.QRCODE("leak check")

    for k in pairs(_G) do
        if not before[k] then
            T.ok(allowed[k], "unexpected global: " .. tostring(k))
        end
    end
end)
