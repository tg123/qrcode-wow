local _, ADDONSELF = ...

local qrcode = ADDONSELF.qrcode

local DEFAULT_BLOCK_SIZE = 6
local MIN_BLOCK_SIZE = 2
local MAX_BLOCK_SIZE = 12
local QUIET_ZONE = 4 -- white border in modules required by the QR spec for reliable scanning
local PADDING = 20
local HEADER_HEIGHT = 96
local MIN_WIDTH = 360
local EC_LEVEL = 4 -- H (30% recovery)

local BACKDROP_TEMPLATE = BackdropTemplateMixin and "BackdropTemplate" or nil

local db
local frame

local function GetBlockSize()
    local v = tonumber(db.blockSize) or DEFAULT_BLOCK_SIZE
    return math.max(MIN_BLOCK_SIZE, math.min(MAX_BLOCK_SIZE, math.floor(v)))
end

local function Layout(f)
    local bs = GetBlockSize()
    local matrix = f.matrix
    local n = matrix and #matrix or 0

    local canvasSize = n > 0 and (n + 2 * QUIET_ZONE) * bs or 0
    f.canvas:SetSize(math.max(canvasSize, 1), math.max(canvasSize, 1))
    f.canvas:SetShown(n > 0)

    f:SetWidth(math.max(MIN_WIDTH, canvasSize + 2 * PADDING))
    f:SetHeight(HEADER_HEIGHT + (n > 0 and canvasSize or 24) + PADDING)

    local used = 0
    for x = 1, n do
        for y = 1, n do
            if matrix[x][y] > 0 then
                used = used + 1
                local t = f.modules[used]
                if not t then
                    t = f.canvas:CreateTexture(nil, "ARTWORK")
                    t:SetColorTexture(0, 0, 0)
                    f.modules[used] = t
                end
                t:ClearAllPoints()
                t:SetSize(bs, bs)
                t:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", (QUIET_ZONE + x - 1) * bs, -(QUIET_ZONE + y - 1) * bs)
                t:Show()
            end
        end
    end

    for i = used + 1, #f.modules do
        f.modules[i]:Hide()
    end
end

local function SetStatus(f, text)
    f.status:SetText(text or "")
    f.status:SetShown(text ~= nil)
end

local function Generate(f, text)
    text = text or f.input:GetText() or ""

    if text == "" then
        f.matrix = nil
        SetStatus(f, "Type some text and press Enter")
        Layout(f)
        return
    end

    local ok, okEncode, result = pcall(qrcode, text, EC_LEVEL)
    if ok and okEncode then
        f.matrix = result
        SetStatus(f, nil)
    else
        f.matrix = nil
        SetStatus(f, "|cffff2020" .. tostring(ok and result or "Text too long for a QR code") .. "|r")
    end

    Layout(f)
end

local function CreateSlider(f)
    local s = CreateFrame("Slider", nil, f, BACKDROP_TEMPLATE)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(180, 17)
    s:SetHitRectInsets(0, 0, -10, -10)
    s:SetBackdrop({
        bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
        edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true,
        tileSize = 8,
        edgeSize = 8,
        insets = { left = 3, right = 3, top = 6, bottom = 6 },
    })
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    s:SetMinMaxValues(MIN_BLOCK_SIZE, MAX_BLOCK_SIZE)
    s:SetValueStep(1)
    if s.SetObeyStepOnDrag then
        s:SetObeyStepOnDrag(true)
    end

    local label = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    label:SetPoint("RIGHT", s, "LEFT", -8, 0)

    local function UpdateLabel(value)
        label:SetText(string.format("Resolution: %d px", value))
    end
    UpdateLabel(GetBlockSize())

    s:SetScript("OnValueChanged", function(_, value)
        value = math.floor(value + 0.5)
        UpdateLabel(value)
        if value ~= db.blockSize then
            db.blockSize = value
            Layout(f)
        end
    end)

    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(self, delta)
        self:SetValue(self:GetValue() + delta)
    end)

    return s
end

local function CreateMainFrame()
    local f = CreateFrame("Frame", "QRCodeWowFrame", UIParent, BACKDROP_TEMPLATE)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetPoint("CENTER")
    f:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true,
        tileSize = 32,
        edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 },
    })
    tinsert(UISpecialFrames, "QRCodeWowFrame")

    local title = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOP", 0, -16)
    title:SetText("QRCode")

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)

    local button = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    button:SetSize(80, 22)
    button:SetPoint("TOPRIGHT", -PADDING, -38)
    button:SetText("Generate")
    button:SetScript("OnClick", function() Generate(f) end)

    local input = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    input:SetHeight(20)
    input:SetPoint("TOPLEFT", PADDING + 6, -39)
    input:SetPoint("RIGHT", button, "LEFT", -8, 0)
    input:SetAutoFocus(false)
    input:SetMaxLetters(2000)
    input:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        Generate(f)
    end)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    f.input = input

    local slider = CreateSlider(f)
    slider:SetPoint("TOPRIGHT", -PADDING, -70)
    f.slider = slider

    local canvas = CreateFrame("Frame", nil, f)
    canvas:SetPoint("TOP", 0, -HEADER_HEIGHT)
    local bg = canvas:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1)
    f.canvas = canvas
    f.modules = {}

    local status = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    status:SetPoint("TOP", 0, -HEADER_HEIGHT)
    status:SetPoint("LEFT", PADDING, 0)
    status:SetPoint("RIGHT", -PADDING, 0)
    f.status = status

    slider:SetValue(GetBlockSize())
    Generate(f, "")

    return f
end

local function Open(text)
    QRCodeWowDB = QRCodeWowDB or {}
    db = QRCodeWowDB

    if not frame then
        frame = CreateMainFrame()
    end

    frame:Show()

    if text and text ~= "" then
        frame.input:SetText(text)
        Generate(frame, text)
    else
        frame.input:SetFocus()
    end
end

SlashCmdList["QRCODE"] = function(msg)
    msg = strtrim(msg or "")
    if msg == "" and frame and frame:IsShown() then
        frame:Hide()
        return
    end
    Open(msg)
end
SLASH_QRCODE1 = "/qrcode"
