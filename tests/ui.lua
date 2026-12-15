local T = ...

local QUIET_ZONE = 4

local function open(text, db)
    local ns = T.load_addon(db)
    SlashCmdList.QRCODE(text or "")
    return QRCodeWowFrame, ns
end

-- Black module textures currently visible on the canvas.
local function shown_modules(f)
    local list = {}
    for _, t in ipairs(f.modules) do
        if t:IsShown() then
            list[#list + 1] = t
        end
    end
    return list
end

local function black_count(tab)
    local n = 0
    for x = 1, #tab do
        for y = 1, #tab do
            if tab[x][y] > 0 then
                n = n + 1
            end
        end
    end
    return n
end

local function find_child(f, pred)
    for _, c in ipairs(f._children) do
        if pred(c) then
            return c
        end
    end
end

-- Checks every visible module sits on a dark cell at the given block size.
local function check_render(f, tab, bs)
    local n = #tab
    T.ok(f.canvas:IsShown(), "canvas shown")
    T.eq(f.canvas:GetWidth(), (n + 2 * QUIET_ZONE) * bs, "canvas width includes quiet zone")
    T.eq(f.canvas:GetHeight(), (n + 2 * QUIET_ZONE) * bs, "canvas height includes quiet zone")

    local mods = shown_modules(f)
    T.eq(#mods, black_count(tab), "one texture per dark module")
    for _, t in ipairs(mods) do
        T.eq(t:GetWidth(), bs, "module width")
        T.eq(t:GetHeight(), bs, "module height")
        local point, rel, relPoint, ox, oy = t:GetPoint(1)
        T.eq(point, "TOPLEFT")
        T.eq(rel, f.canvas)
        T.eq(relPoint, "TOPLEFT")
        local x = ox / bs - QUIET_ZONE + 1
        local y = -oy / bs - QUIET_ZONE + 1
        T.ok(tab[x] and tab[x][y] and tab[x][y] > 0, string.format("texture at dark module %s,%s", x, y))
    end
end

T.test("ui: registers /qrcode", function()
    T.load_addon(nil)
    T.eq(SLASH_QRCODE1:lower(), "/qrcode")
    T.eq(type(SlashCmdList.QRCODE), "function")
end)

T.test("ui: /qrcode with no text opens an empty window with a hint", function()
    local f = open("")
    T.ok(f:IsShown(), "window shown")
    T.ok(f.input:HasFocus(), "input focused")
    T.ok(not f.canvas:IsShown(), "no QR yet")
    T.ok(f.status:IsShown(), "hint shown")
    T.ok(f.status:GetText():find("Enter"), "hint text")
    T.eq(UISpecialFrames[1], "QRCodeWowFrame", "Esc closes the window")
end)

T.test("ui: /qrcode <text> renders the QR code", function()
    local text = "https://github.com/tg123/qrcode-wow"
    local f, ns = open(text)
    local _, tab = ns.qrcode(text, 4)
    T.eq(f.input:GetText(), text)
    T.ok(not f.status:IsShown(), "no status while QR shown")
    check_render(f, tab, 6)
end)

T.test("ui: slash command trims surrounding whitespace", function()
    local f = open("   hello   ")
    T.eq(f.input:GetText(), "hello")
end)

T.test("ui: Enter and the Generate button encode the input", function()
    local f, ns = open("")
    f.input:SetText("from enter")
    f.input:Fire("OnEnterPressed")
    T.ok(not f.input:HasFocus(), "Enter clears focus")
    check_render(f, select(2, ns.qrcode("from enter", 4)), 6)

    local button = find_child(f, function(c) return c._template == "UIPanelButtonTemplate" end)
    T.ok(button, "Generate button exists")
    f.input:SetText("from button")
    button:Fire("OnClick")
    check_render(f, select(2, ns.qrcode("from button", 4)), 6)
end)

T.test("ui: resolution slider resizes modules and is saved", function()
    local f, ns = open("resize me")
    local _, tab = ns.qrcode("resize me", 4)
    local lo, hi = f.slider:GetMinMaxValues()
    T.eq(lo, 2)
    T.eq(hi, 12)

    local width6 = f:GetWidth()
    f.slider:SetValue(10)
    T.eq(QRCodeWowDB.blockSize, 10, "saved to SavedVariables")
    check_render(f, tab, 10)
    T.ok(f:GetWidth() > width6, "window grows with the QR code")

    f.slider:SetValue(2)
    check_render(f, tab, 2)
    T.eq(f:GetWidth(), 360, "window keeps a minimum width")

    f.slider:Fire("OnMouseWheel", 1)
    T.eq(QRCodeWowDB.blockSize, 3, "mouse wheel steps the slider")
end)

T.test("ui: saved resolution is restored and sanitized", function()
    local cases = {
        { 9, 9 },
        { 99, 12 },
        { -5, 2 },
        { 7.6, 7 },
        { "junk", 6 },
    }
    for _, c in ipairs(cases) do
        local f, ns = open("saved", { blockSize = c[1] })
        T.eq(f.slider:GetValue(), c[2], "slider for saved " .. tostring(c[1]))
        check_render(f, select(2, ns.qrcode("saved", 4)), c[2])
    end
end)

T.test("ui: text that does not fit shows an error instead of hanging", function()
    local f = open("ok first")
    f.input:SetText(string.rep("x", 1800))
    f.input:Fire("OnEnterPressed")
    T.ok(not f.canvas:IsShown(), "old QR hidden")
    T.eq(#shown_modules(f), 0)
    T.ok(f.status:IsShown())
    T.ok(f.status:GetText():find("Text too long for a QR code", 1, true), "error text")
end)

T.test("ui: clearing the input removes the QR code", function()
    local f = open("something")
    f.input:SetText("")
    f.input:Fire("OnEnterPressed")
    T.ok(not f.canvas:IsShown())
    T.eq(#shown_modules(f), 0)
    T.ok(f.status:GetText():find("Enter"))
end)

T.test("ui: textures are reused across codes", function()
    local f, ns = open(string.rep("big", 60))
    local pool = #f.modules
    f.input:SetText("small")
    f.input:Fire("OnEnterPressed")
    T.eq(#f.modules, pool, "no new textures for a smaller code")
    check_render(f, select(2, ns.qrcode("small", 4)), 6)

    for _ = 1, 5 do
        f.input:SetText(string.rep("big", 60))
        f.input:Fire("OnEnterPressed")
    end
    T.eq(#f.modules, pool, "pool does not grow on repeat")
end)

T.test("ui: /qrcode with no text toggles the window", function()
    local f = open("")
    SlashCmdList.QRCODE("")
    T.ok(not f:IsShown(), "second /qrcode hides")
    SlashCmdList.QRCODE("")
    T.ok(f:IsShown(), "third /qrcode shows")
    T.eq(QRCodeWowFrame, f, "window is reused")
end)

T.test("ui: uses BackdropTemplate only when the client has it", function()
    local f = open("")
    T.eq(f._template, "BackdropTemplate")

    T.load_addon(nil)
    BackdropTemplateMixin = nil
    -- core.lua reads the mixin at load time, so reload it without one
    local ns = {}
    for _, file in ipairs(T.toc_files()) do
        assert(loadfile(T.ROOT .. "/" .. file))("qrcode-wow", ns)
    end
    SlashCmdList.QRCODE("")
    T.eq(QRCodeWowFrame._template, nil)
end)
