-- LostAndFound's rules (LostAndFound/Logic.lua). Plain data only: no game API is faked here.
local ns = {}
assert(loadfile("LostAndFound/Logic.lua"))("LostAndFound", ns)
local Logic = ns.Logic

describe("NpcID", function()
    it("reads a creature's NPC ID", function()
        assert.equal(272260, Logic.NpcID("Creature-0-5250-0-1234567-272260-00004F1A2B"))
    end)

    it("ignores players, pets, objects and junk", function()
        assert.is_nil(Logic.NpcID("Player-5250-0ABC1234"))
        assert.is_nil(Logic.NpcID("Pet-0-5250-0-1234567-272260-0100AB12CD"))
        assert.is_nil(Logic.NpcID("GameObject-0-5250-0-1234567-272260-00004F1A2B"))
        assert.is_nil(Logic.NpcID(nil))
        assert.is_nil(Logic.NpcID(42))
        assert.is_nil(Logic.NpcID(""))
    end)

    it("knows each Lost mob's ID", function()
        for id in pairs(Logic.MOBS) do
            local guid = "Creature-0-1-0-2-" .. id .. "-0000ABCDEF"
            assert.equal(id, Logic.NpcID(guid))
        end
    end)
end)

describe("Done", function()
    it("is done with the item, the quest in the log, or the quest turned in", function()
        assert.is_true(Logic.Done({ count = 1 }))
        assert.is_true(Logic.Done({ count = 0, inLog = true }))
        assert.is_true(Logic.Done({ count = 0, inLog = false, completed = true }))
    end)

    it("is not done with none of those", function()
        assert.is_false(Logic.Done({ count = 0, inLog = false, completed = false }))
        assert.is_false(Logic.Done({}))
    end)
end)

describe("ShouldWatch", function()
    it("watches in Duskwood outside rest areas while something is missing", function()
        assert.is_true(Logic.ShouldWatch(1431, false, 2))
    end)

    it("stays quiet elsewhere, in towns, and when everything is found", function()
        assert.is_false(Logic.ShouldWatch(1453, false, 4)) -- Stormwind
        assert.is_false(Logic.ShouldWatch(nil, false, 4))
        assert.is_false(Logic.ShouldWatch(1431, true, 4))
        assert.is_false(Logic.ShouldWatch(1431, false, 0))
    end)

    it("says why it's idle, and nothing when it isn't", function()
        assert.is_nil(Logic.Idle(1431, false, 1))
        assert.matches("all four", Logic.Idle(1431, false, 0))
        assert.matches("Duskwood", Logic.Idle(1453, false, 1))
        assert.matches("rest", Logic.Idle(1431, true, 1))
    end)
end)

describe("Line", function()
    it("names the mob, its drop and where you are", function()
        assert.equal(
            "Lost Knight nearby (drops Grant's Shield), you're at 47.5, 65.6",
            Logic.Line("Lost Knight", "Grant's Shield", 0.475, 0.656)
        )
    end)

    it("leaves out the spot when there is none", function()
        assert.equal(
            "Lost Knight nearby (drops Grant's Shield)",
            Logic.Line("Lost Knight", "Grant's Shield")
        )
    end)
end)

describe("SPAWNS", function()
    it("has spawn areas for every mob, on the map in percent", function()
        for id in pairs(Logic.MOBS) do
            local spots = Logic.SPAWNS[id]
            assert.is_true(#spots > 0)
            for _, spot in ipairs(spots) do
                assert.is_true(spot[1] >= 0 and spot[1] <= 100 and spot[2] >= 0 and spot[2] <= 100)
                assert.is_true(spot[3] >= 0)
            end
        end
    end)
end)

describe("Place", function()
    it("puts a spot on Duskwood's own map", function()
        local x, y, size = Logic.Place({ 50, 25, 135 }, { 0, 0, 1, 1 }, 1000, 600, 2700)
        assert.near(500, x, 1e-9)
        assert.near(150, y, 1e-9)
        assert.near(100, size, 1e-9) -- 270 yd across of 2700 is a tenth of the width
    end)

    it("puts it inside Duskwood's rectangle on another map", function()
        local x, y, size = Logic.Place({ 50, 50, 135 }, { 0.2, 1.0, 0.4, 1.5 }, 1000, 600, 2700)
        assert.near(300, x, 1e-9)
        assert.near(750, y, 1e-9) -- below the map shown: OpenMap shows past it
        assert.near(20, size, 1e-9)
    end)

    it("keeps tiny areas visible", function()
        local _, _, size = Logic.Place({ 80.5, 20, 1 }, { 0, 0, 1, 1 }, 1000, 600, 2700, 6)
        assert.equal(6, size)
    end)
end)
