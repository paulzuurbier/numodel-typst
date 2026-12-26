-- Tests of the Typst packages numodel and numodel-plot.  From anywhere:
--   texlua run.lua [typst]      (or lua; default: typst on the PATH)
-- test.typ passes when it compiles; errors.typ has mistakes that must each
-- give their message.

local here = arg[0]:gsub("\\", "/"):match("^(.*)/[^/]*$") or "."
local root = here .. "/../.."
local typst = arg[1] or os.getenv("TYPST") or "typst"
-- cmd takes the outer quotes off a command; texlua sees to that itself.
local requote = package.config:sub(1, 1) == "\\" and not os.selfdir
local out = os.tmpname():gsub("\\", "/") .. ".pdf"

local function compile(file, input)
    local cmd = string.format('"%s" compile --root "%s" %s "%s" "%s" 2>&1',
        typst, root, input or "", file, out)
    if requote then cmd = '"' .. cmd .. '"' end
    local pipe = io.popen(cmd)
    local text = pipe:read("a")
    local ok = pipe:close()
    return ok, text
end

local passed, failed = 0, 0
local function report(good, name, text)
    if good then passed = passed + 1; return end
    failed = failed + 1
    print("FAILED: " .. name .. "\n" .. text)
end

for _, file in ipairs { "/../../numodel-plot/tests/test.typ", "/test.typ" } do
    local ok, text = compile(here .. file)
    report(ok, file, text)
end

local f = assert(io.open(here .. "/errors.typ", "rb"))
local case = 0
for line in f:lines() do
    local message = line:match('^  "(.*)": %(%) =>')
    if message then
        message = message:gsub("\\(.)", "%1")
        local ok, text = compile(here .. "/errors.typ", "--input case=" .. case)
        report(not ok and text:find(message, 1, true), 'error "' .. message .. '"', text)
        case = case + 1
    end
end
f:close()
os.remove(out)

print(passed .. " passed, " .. failed .. " failed")
os.exit(failed == 0)
