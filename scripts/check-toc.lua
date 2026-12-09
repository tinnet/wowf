-- Checks each addon's .toc against the repo:
--   * the .toc is named after its folder (Name/Name.toc), as `just link` expects
--   * `## Interface:` is there once, with a single Forever number (160xx), the same in
--     every .toc: no comma lists or other games' numbers
--   * every file it lists exists
--   * every .lua/.xml in the folder is loaded: listed in the .toc, or pulled in by a
--     listed .xml (<Script file>/<Include file>). Bindings.xml loads on its own.
-- Usage: lua check-toc.lua <Name/Name.toc>...
assert(arg[1], "usage: check-toc.lua <toc files...>")

local problems = 0
local function report(file, n, msg)
    problems = problems + 1
    print(("%s:%d: %s"):format(file, n, msg))
end

local function exists(path)
    local fh = io.open(path)
    if fh then
        fh:close()
    end
    return fh ~= nil
end

-- "Dir\\Sub\\..\\x.lua" -> "Dir/x.lua"
local function normalize(path)
    local parts = {}
    for part in path:gsub("\\", "/"):gmatch("[^/]+") do
        if part == ".." then
            table.remove(parts)
        elseif part ~= "." then
            parts[#parts + 1] = part
        end
    end
    return table.concat(parts, "/")
end

-- marks a listed file, and for .xml whatever it pulls in, as loaded
local function load(path, loaded)
    if loaded[path] then
        return
    end
    loaded[path] = true
    if path:lower():match("%.xml$") and exists(path) then
        local fh = assert(io.open(path))
        local text = fh:read("*a")
        fh:close()
        local dir = path:match("^(.*)/") or "."
        for _, tag in ipairs({ "Script", "Include" }) do
            for ref in text:gmatch("<%s*" .. tag .. '%s[^>]-file%s*=%s*"([^"]+)"') do
                load(normalize(dir .. "/" .. ref), loaded)
            end
        end
    end
end

local interface, interfaceToc -- the first number seen, which every .toc must match

for i = 1, #arg do
    local toc = arg[i]
    local dir, name = toc:match("^([^/]+)/([^/]+)%.toc$")
    if not dir then
        report(toc, 1, "expected <Name>/<Name>.toc")
    else
        if name ~= dir then
            report(toc, 1, "named " .. name .. ".toc, but its folder is " .. dir)
        end

        local loaded, interfaces, n = {}, 0, 0
        for line in io.lines(toc) do
            n = n + 1
            line = line:gsub("\r$", ""):gsub("%s+$", "")
            local value = line:match("^##%s*Interface%s*:%s*(.-)$")
            if value then
                interfaces = interfaces + 1
                if not value:match("^160%d%d$") then
                    report(toc, n, "Interface " .. value .. " is not one Forever number (160xx)")
                elseif interface and value ~= interface then
                    report(
                        toc,
                        n,
                        "Interface " .. value .. ", but " .. interfaceToc .. " has " .. interface
                    )
                elseif not interface then
                    interface, interfaceToc = value, toc
                end
            elseif line ~= "" and not line:match("^#") then
                local path = normalize(dir .. "/" .. line)
                if not exists(path) then
                    report(toc, n, "lists " .. line .. ", which doesn't exist")
                end
                load(path, loaded)
            end
        end
        if interfaces ~= 1 then
            report(toc, 1, ("has %d ## Interface lines, expected 1"):format(interfaces))
        end

        local files =
            assert(io.popen('git ls-files --cached --others --exclude-standard -- "' .. dir .. '"'))
        for path in files:lines() do
            local lower = path:lower()
            if
                (lower:match("%.lua$") or lower:match("%.xml$"))
                and lower ~= (dir .. "/bindings.xml"):lower()
                and not loaded[path]
                and exists(path) -- skip deleted but still tracked
            then
                report(toc, 1, path .. " isn't listed, so the game never loads it")
            end
        end
        files:close()
    end
end

if problems > 0 then
    print(problems .. " .toc problem(s)")
    os.exit(1)
end
print(".toc files: ok")
