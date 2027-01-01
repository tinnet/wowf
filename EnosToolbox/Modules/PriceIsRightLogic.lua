-- PriceIsRight's plain logic: reading Auctionator's price database keys and entries, and
-- matching item names. No game API here.
local _, ns = ...

local Logic = {}
ns.priceLogic = Logic

-- Auctionator's database key for an item: "12345" (item ID), "gr:12345:of the Bear" (gear
-- with a random suffix, Forever and Classic), "g:12345:60" (gear by item level, other
-- clients). Returns item ID, then the suffix or item level and "gr" or "g" (both nil for
-- plain items); nil for anything else (pets, "__dbversion", ...).
function Logic.parseKey(key)
    if type(key) ~= "string" then
        return nil
    end
    local id = key:match("^(%d+)$")
    if id then
        return tonumber(id)
    end
    local kind, extra
    kind, id, extra = key:match("^(gr?):(%d+):(.+)$")
    if id then
        return tonumber(id), extra, kind
    end
    return nil
end

-- The days in an entry, newest first, as { number, key }. Auctionator writes day keys as
-- strings ("2517"); the original key is kept for lookups either way.
local function days(entry)
    local list = {}
    for key in pairs(type(entry.h) == "table" and entry.h or {}) do
        local day = tonumber(key)
        if day then
            list[#list + 1] = { day, key }
        end
    end
    table.sort(list, function(a, b)
        return a[1] > b[1]
    end)
    return list
end

-- An entry's history, newest first: { day, low, high, available } per day seen. Auctionator
-- keeps "l" (lowest price that day) only when it differs from "h" (highest lowest price).
function Logic.history(entry)
    local rows = {}
    for _, d in ipairs(days(entry)) do
        local k = d[2]
        rows[#rows + 1] = {
            day = d[1],
            low = (type(entry.l) == "table" and entry.l[k]) or entry.h[k],
            high = entry.h[k],
            available = type(entry.a) == "table" and entry.a[k] or nil,
        }
    end
    return rows
end

-- Group variants by base ID so item info is requested once per ID.
function Logic.addKey(groups, byID, key, labels)
    local id, extra, kind = Logic.parseKey(key)
    if not id then
        return
    end
    local group = byID[id]
    if not group then
        group = { itemID = id, variants = {} }
        groups[#groups + 1] = group
        byID[id] = group
    end
    local suffix = ""
    if kind == "gr" then
        local code = tonumber(extra)
        suffix = " " .. (code and labels[code] or extra)
    elseif kind == "g" then
        suffix = " (item level " .. extra .. ")"
    end
    group.variants[#group.variants + 1] = { key = key, suffix = suffix }
end

function Logic.prepare(group, name)
    group.name = name
    group.lower = name:lower()
    for _, item in ipairs(group.variants) do
        item.group = group
        item.lower = item.suffix:lower()
    end
    table.sort(group.variants, function(a, b)
        if a.lower == b.lower then
            return a.key < b.key
        end
        return a.lower < b.lower
    end)
end

function Logic.byName(a, b)
    if a.lower == b.lower then
        return a.itemID < b.itemID
    end
    return a.lower < b.lower
end

-- Test each word against the base name once. Only missing words need to
-- match a suffix. Keep the sorted order as results stream in.
function Logic.query(text)
    local words = {}
    for word in text:lower():gmatch("%S+") do
        words[#words + 1] = word
    end
    return { words = words, id = tonumber(text:match("^%s*(%d+)%s*$")), missing = {} }
end

function Logic.appendMatches(results, group, query)
    local missing, count = query.missing, 0
    if query.id ~= group.itemID then
        for _, word in ipairs(query.words) do
            if not group.lower:find(word, 1, true) then
                count = count + 1
                missing[count] = word
            end
        end
    end
    for _, item in ipairs(group.variants) do
        local match = true
        for i = 1, count do
            if not item.lower:find(missing[i], 1, true) then
                match = false
                break
            end
        end
        if match then
            results[#results + 1] = item
        end
    end
end
