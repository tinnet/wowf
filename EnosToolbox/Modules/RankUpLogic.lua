local _, ns = ...
local Logic = {}

function Logic.parseIgnoreList(text)
    local ignore = {}
    for entry in text:gmatch("[^,]+") do
        local name = entry:match("^%s*(.-)%s*$")
        if name ~= "" then
            ignore[name:lower()] = true
        end
    end
    return ignore
end

function Logic.formatIgnoreList(ignore)
    local names = {}
    for name in pairs(ignore) do
        names[#names + 1] = name
    end
    table.sort(names)
    return table.concat(names, ", ")
end

if ns then
    ns.rankUpLogic = Logic
end
return Logic
