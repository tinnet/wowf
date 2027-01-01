local _, ns = ...
local Logic = {}

-- Rank labels are localized. A number also identifies Rank 1 before the
-- character knows any higher ranks.
function Logic.hasRank(subtext)
    return type(subtext) == "string" and subtext:find("%d") ~= nil
end

function Logic.choices(best, ranked, ignore, query)
    local rows = {}
    query = query:lower():match("^%s*(.-)%s*$")
    for name, id in pairs(best) do
        local key = name:lower()
        if ranked[id] and key:find(query, 1, true) then
            rows[#rows + 1] = { name = name, key = key, id = id }
        end
    end
    table.sort(rows, function(a, b)
        if ignore[a.key] ~= ignore[b.key] then
            return ignore[a.key] == true
        end
        return a.key < b.key
    end)
    return rows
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
