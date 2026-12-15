-- Offline unit tests. Run from the repo root:
--   lua5.1 ci/run.lua [filter]
--   luajit ci/run.lua [filter]

local ADDON_NAME = "qrcode-wow"
local CI_DIR = arg[0]:match("(.-)[/\\][^/\\]+$") or "."
local ROOT = CI_DIR .. "/.."

local stubs = dofile(CI_DIR .. "/wow_stubs.lua")

local function read_lines(path)
    local f = assert(io.open(path, "r"))
    local lines = {}
    for line in f:lines() do
        lines[#lines + 1] = line
    end
    f:close()
    return lines
end

-- Lua files listed in the TOC, in load order.
local function toc_files()
    local files = {}
    for _, raw in ipairs(read_lines(ROOT .. "/" .. ADDON_NAME .. ".toc")) do
        local line = raw:gsub("\r$", ""):match("^%s*(.-)%s*$")
        if line ~= "" and not line:match("^#") then
            files[#files + 1] = (line:gsub("\\", "/"))
        end
    end
    return files
end

local T = {}

-- Load the addon into a fresh fake client. `db` simulates SavedVariables.
function T.load_addon(db)
    stubs.install()
    _G.QRCodeWowDB = db
    _G.QRCodeWowFrame = nil
    _G.SLASH_QRCODE1 = nil
    local ns = {}
    for _, file in ipairs(toc_files()) do
        local chunk = assert(loadfile(ROOT .. "/" .. file))
        chunk(ADDON_NAME, ns)
    end
    return ns
end

T.toc_files = toc_files
T.ROOT = ROOT

function T.eq(actual, expected, msg)
    if actual ~= expected then
        error(string.format("%sexpected %s, got %s", msg and (msg .. ": ") or "",
            tostring(expected), tostring(actual)), 2)
    end
end

function T.ok(v, msg)
    if not v then
        error(msg or "expected truthy value", 2)
    end
    return v
end

local cases = {}
function T.test(name, fn)
    cases[#cases + 1] = { name = name, fn = fn }
end

for _, file in ipairs({ "qrencode.lua", "ui.lua" }) do
    assert(loadfile(ROOT .. "/tests/" .. file))(T)
end

local filter = arg[1]
local passed, failed = 0, 0
for _, c in ipairs(cases) do
    if not filter or c.name:find(filter, 1, true) then
        local ok, err = xpcall(c.fn, debug.traceback)
        if ok then
            passed = passed + 1
            print("PASS " .. c.name)
        else
            failed = failed + 1
            print("FAIL " .. c.name .. "\n" .. tostring(err))
        end
    end
end

print(string.format("\n%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
