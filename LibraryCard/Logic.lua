-- LibraryCard's plain logic: grouping recorded Study casts by place. No game API here.
local _, ns = ...

local Logic = {}
ns.Logic = Logic

-- "Stormwind City - Mage Quarter", or just the zone when there's no subzone.
function Logic.placeName(rec)
    local zone = rec.zone ~= "" and rec.zone or "?"
    if rec.sub and rec.sub ~= "" and rec.sub ~= zone then
        return zone .. " - " .. rec.sub
    end
    return zone
end

-- "49.0, 86.4", or "" without a position.
function Logic.coords(x, y)
    if type(x) ~= "number" or type(y) ~= "number" then
        return ""
    end
    return ("%.1f, %.1f"):format(x * 100, y * 100)
end

-- casts: list of { ok, map, x, y, zone, sub, err }. Returns one entry per place (map,
-- zone and subzone), { name, map, ok, fail, errors = { message -> count }, x, y } with
-- x, y the last successful cast's position there (else the last one's). Places where
-- Study worked come first, then by name.
function Logic.places(casts)
    local byKey, list = {}, {}
    for _, rec in ipairs(casts or {}) do
        local key = tostring(rec.map) .. "\0" .. tostring(rec.zone) .. "\0" .. tostring(rec.sub)
        local p = byKey[key]
        if not p then
            p = { name = Logic.placeName(rec), map = rec.map, ok = 0, fail = 0, errors = {} }
            byKey[key] = p
            list[#list + 1] = p
        end
        if rec.ok then
            p.ok = p.ok + 1
            p.x, p.y, p.hasOk = rec.x, rec.y, true
        else
            p.fail = p.fail + 1
            local err = rec.err or "?"
            p.errors[err] = (p.errors[err] or 0) + 1
            if not p.hasOk then
                p.x, p.y = rec.x, rec.y
            end
        end
    end
    table.sort(list, function(a, b)
        if (a.ok > 0) ~= (b.ok > 0) then
            return a.ok > 0
        end
        return a.name < b.name
    end)
    for _, p in ipairs(list) do
        p.hasOk = nil
    end
    return list
end
