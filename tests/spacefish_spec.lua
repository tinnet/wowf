-- SpaceFish's zone fishing levels and pole choice (SpaceFish/Logic.lua). Plain data only.
local ns = {}
assert(loadfile("SpaceFish/Logic.lua"))("SpaceFish", ns)
local Logic = ns.Logic

describe("fishing level here", function()
    it("uses the zone's map ID", function()
        assert.equal(75, Logic.needed({ mapID = 1436 })) -- Westfall
        assert.equal(25, Logic.needed({ mapID = 1429, instanceID = 0, subzone = "Goldshire" }))
    end)

    it("prefers a known subzone over its zone", function()
        assert.equal(425, Logic.needed({ mapID = 1447, subzone = "Bay of Storms" }))
        assert.equal(300, Logic.needed({ mapID = 1447, subzone = "Valormok" }))
    end)

    it("uses the dungeon when inside one", function()
        assert.equal(75, Logic.needed({ mapID = 291, instanceID = 36 })) -- Deadmines
    end)

    it("knows nothing about other places", function()
        assert.is_nil(Logic.needed({ mapID = 2521, instanceID = 0 })) -- Zephras Isle
        assert.is_nil(Logic.needed({}))
    end)
end)

describe("verdict", function()
    it("compares skill with the level", function()
        assert.equal("ok", Logic.verdict(75, 75))
        assert.equal("low", Logic.verdict(74, 75))
        assert.equal("unknown", Logic.verdict(nil, 75))
        assert.equal("unknown", Logic.verdict(100, nil))
    end)
end)

describe("best pole", function()
    it("takes the biggest known bonus, first on ties, unknown as +0", function()
        assert.equal(6367, Logic.bestPole({ { itemID = 6256 }, { itemID = 6367 } }).itemID)
        local a, b = { itemID = 999999 }, { itemID = 6256 }
        assert.equal(a, Logic.bestPole({ a, b }))
        assert.is_nil(Logic.bestPole({}))
    end)
end)
