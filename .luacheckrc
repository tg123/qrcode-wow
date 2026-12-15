std = "lua51"

unused_args = false
trailing_whitespace = false
max_line_length = false

globals = {
    "QRCodeWowDB",
    "SLASH_QRCODE1",
    "SlashCmdList",
}

read_globals = {
    "BackdropTemplateMixin",
    "CreateFrame",
    "UIParent",
    "UISpecialFrames",
    "strtrim",
    "bit",
    "tinsert",
}

files = {
    -- vendored from speedata/luaqrcode; keep close to upstream
    ["qrencode.lua"] = {
        read_globals = { "debugging", "testing" },
        ignore = { "211", "311", "412", "421", "431", "511", "542" },
    },
    -- offline test harness: installs and inspects fake WoW globals
    ["ci/**/*.lua"] = { allow_defined_top = true, globals = { "_G" } },
    ["tests/**/*.lua"] = {
        read_globals = { "QRCodeWowFrame" },
        globals = { "BackdropTemplateMixin", "QRCodeWowDB" },
    },
}
