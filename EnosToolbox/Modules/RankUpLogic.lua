local _, ns = ...
local Logic = {}

-- One choice per spell name, regardless of rank. Keep account-wide exceptions
-- visible even when the current character doesn't know the spell.
function Logic.choices(best, ignore, query)
    local rows, seen = {}, {}
    query = query:lower():match("^%s*(.-)%s*$")
    local function add(name, id)
        local key = name:lower()
        if not seen[key] and key:find(query, 1, true) then
            seen[key] = true
            rows[#rows + 1] = { name = name, key = key, id = id }
        end
    end
    for name, id in pairs(best) do
        add(name, id)
    end
    for key in pairs(ignore) do
        add(key)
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
