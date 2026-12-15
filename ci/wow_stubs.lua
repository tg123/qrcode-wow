-- Minimal WoW API stubs for running the addon outside the game client.
-- Widgets record size, anchors, text, scripts and visibility so tests can
-- inspect what the UI code built.

local stubs = {}

local Widget = {}
Widget.__index = function(_, key)
    local m = Widget[key]
    if m ~= nil then
        return m
    end
    -- Any other API method (SetFrameStrata, SetBackdrop, ...) is a no-op.
    if type(key) == "string" and key:match("^%u") then
        return function() end
    end
    return nil
end

local function new(kind, parent, name, template)
    local w = setmetatable({
        _kind = kind,
        _parent = parent,
        _name = name,
        _template = template,
        _shown = true,
        _scripts = {},
        _points = {},
        _w = 0,
        _h = 0,
        _text = "",
        _value = 0,
        _min = 0,
        _max = 0,
        _children = {},
        _textures = {},
    }, Widget)
    if parent then
        table.insert(parent._children, w)
    end
    return w
end

function Widget:GetObjectType() return self._kind end
function Widget:GetName() return self._name end
function Widget:GetParent() return self._parent end

function Widget:SetScript(event, fn) self._scripts[event] = fn end
function Widget:GetScript(event) return self._scripts[event] end
function Widget:Fire(event, ...)
    local fn = self._scripts[event]
    if fn then
        return fn(self, ...)
    end
end

function Widget:SetSize(w, h) self._w, self._h = w, h end
function Widget:SetWidth(w) self._w = w end
function Widget:SetHeight(h) self._h = h end
function Widget:GetWidth() return self._w end
function Widget:GetHeight() return self._h end
function Widget:GetSize() return self._w, self._h end

function Widget:SetPoint(...) table.insert(self._points, { ... }) end
function Widget:ClearAllPoints() self._points = {} end
function Widget:GetPoint(i)
    local p = self._points[i or 1]
    if p then
        return unpack(p)
    end
end

function Widget:Show() self._shown = true end
function Widget:Hide() self._shown = false end
function Widget:SetShown(v) self._shown = not not v end
function Widget:IsShown() return self._shown end

function Widget:SetText(t) self._text = t end
function Widget:GetText() return self._text end
function Widget:SetFocus() self._focused = true end
function Widget:ClearFocus() self._focused = false end
function Widget:HasFocus() return self._focused == true end

function Widget:SetMinMaxValues(lo, hi) self._min, self._max = lo, hi end
function Widget:GetMinMaxValues() return self._min, self._max end
function Widget:GetValue() return self._value end
function Widget:SetValue(v)
    v = math.max(self._min, math.min(self._max, v))
    if v ~= self._value then
        self._value = v
        self:Fire("OnValueChanged", v)
    end
end

function Widget:SetColorTexture(r, g, b, a) self._color = { r, g, b, a or 1 } end

function Widget:CreateTexture(name, layer)
    local t = new("Texture", nil, name)
    t._parent = self
    t._layer = layer
    table.insert(self._textures, t)
    return t
end

function Widget:CreateFontString(name, layer, template)
    local fs = new("FontString", nil, name, template)
    fs._parent = self
    fs._layer = layer
    return fs
end

function Widget:StartMoving() end
function Widget:StopMovingOrSizing() end

-- Reset the fake client: fresh UIParent, slash table, etc.
function stubs.install()
    _G.UIParent = new("Frame", nil, "UIParent")
    _G.UISpecialFrames = {}
    _G.SlashCmdList = {}
    _G.BackdropTemplateMixin = {}
    _G.tinsert = table.insert
    _G.strtrim = function(s)
        return (s:gsub("^%s+", ""):gsub("%s+$", ""))
    end
    _G.CreateFrame = function(kind, name, parent, template)
        local f = new(kind, parent, name, template)
        if name then
            _G[name] = f
        end
        return f
    end
end

return stubs
