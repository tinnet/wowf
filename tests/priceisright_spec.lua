-- PriceIsRight's reading of Auctionator's database (EnosToolbox/Modules/PriceIsRightLogic.lua). Plain data only.
local ns = {}
assert(loadfile("EnosToolbox/Modules/PriceIsRightLogic.lua"))("EnosToolbox", ns)
local Logic = ns.priceLogic

describe("reading Auctionator's keys", function()
    it("takes item IDs, random suffixes and item levels", function()
        assert.same({ 2770 }, { Logic.parseKey("2770") })
        assert.same({ 9807, "of the Boar", "gr" }, { Logic.parseKey("gr:9807:of the Boar") })
        assert.same({ 1234, "60", "g" }, { Logic.parseKey("g:1234:60") })
    end)

    it("skips pets and bookkeeping keys", function()
        assert.is_nil(Logic.parseKey("p:39"))
        assert.is_nil(Logic.parseKey("__dbversion"))
        assert.is_nil(Logic.parseKey("version"))
        assert.is_nil(Logic.parseKey(8))
    end)
end)

describe("an entry's history", function()
    -- the layout Auctionator's DatabaseMixin:SetPrice writes
    local entry = {
        m = 120,
        h = { ["2515"] = 150, ["2517"] = 120 },
        l = { ["2515"] = 90 },
        a = { ["2517"] = 4 },
    }

    it("lists days newest first, low falling back to high", function()
        assert.same({
            { day = 2517, low = 120, high = 120, available = 4 },
            { day = 2515, low = 90, high = 150 },
        }, Logic.history(entry))
    end)

    it("copes with number day keys and missing fields", function()
        assert.same({ { day = 7, low = 5, high = 5 } }, Logic.history({ h = { [7] = 5 } }))
        assert.same({}, Logic.history({}))
    end)
end)

describe("searching the price index", function()
    local groups, byID = {}, {}
    local labels = { [7] = "of the Bear" }
    for _, key in ipairs({
        "2771",
        "2770",
        "2772",
        "gr:9807:7",
        "gr:9807:of the Owl",
        "9807",
        "__dbversion",
    }) do
        Logic.addKey(groups, byID, key, labels)
    end
    local names = {
        [2770] = "Copper Ore",
        [2771] = "Tin Ore",
        [2772] = "Iron Ore",
        [9807] = "Superior Shoulders",
    }
    for _, group in ipairs(groups) do
        Logic.prepare(group, names[group.itemID])
    end
    table.sort(groups, Logic.byName)

    local function search(text)
        local found, query = {}, Logic.query(text)
        for _, group in ipairs(groups) do
            Logic.appendMatches(found, group, query)
        end
        local result = {}
        for _, item in ipairs(found) do
            result[#result + 1] = item.group.name .. item.suffix
        end
        return result
    end

    it("matches all words literally in sorted order", function()
        assert.same({ "Copper Ore", "Iron Ore", "Tin Ore" }, search("ore"))
        assert.same({ "Copper Ore" }, search("ORE cop"))
        assert.same({}, search("["))
        assert.same({}, search("bar"))
    end)
    it("uses one base record for variants and decodes Forever suffixes", function()
        assert.equal(4, #groups)
        assert.same({ "Superior Shoulders of the Bear" }, search("BEAR sup"))
        assert.same({ "Superior Shoulders of the Owl" }, search("owl"))
        assert.same({}, search("owl bear"))
    end)
    it("lists all entries for an empty query and every variant by ID", function()
        assert.equal(6, #search(""))
        assert.same({ "Iron Ore" }, search(" 2772 "))
        assert.same({
            "Superior Shoulders",
            "Superior Shoulders of the Bear",
            "Superior Shoulders of the Owl",
        }, search("9807"))
    end)
end)
