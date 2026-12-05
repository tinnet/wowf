-- LibraryCard's grouping of Study casts by place (LibraryCard/Logic.lua). Plain data only.
local ns = {}
assert(loadfile("LibraryCard/Logic.lua"))("LibraryCard", ns)
local Logic = ns.Logic

describe("place names", function()
    it("joins zone and subzone, or uses the zone alone", function()
        assert.equal(
            "Stormwind City - Mage Quarter",
            Logic.placeName({ zone = "Stormwind City", sub = "Mage Quarter" })
        )
        assert.equal("Undercity", Logic.placeName({ zone = "Undercity", sub = "" }))
        assert.equal("Undercity", Logic.placeName({ zone = "Undercity", sub = "Undercity" }))
        assert.equal("?", Logic.placeName({ zone = "", sub = "" }))
    end)

    it("formats map coordinates as percent", function()
        assert.equal("49.0, 86.4", Logic.coords(0.49, 0.864))
        assert.equal("", Logic.coords(nil, 0.5))
    end)
end)

describe("grouping casts", function()
    local SW, MQ = "Stormwind City", "Mage Quarter"
    local casts = {
        {
            ok = false,
            map = 1453,
            zone = SW,
            sub = "Trade District",
            x = 0.6,
            y = 0.7,
            err = "You must be in a library",
        },
        {
            ok = false,
            map = 1453,
            zone = SW,
            sub = MQ,
            x = 0.40,
            y = 0.80,
            err = "You must be in a library",
        },
        { ok = true, map = 1453, zone = SW, sub = MQ, x = 0.49, y = 0.86 },
        {
            ok = false,
            map = 1453,
            zone = SW,
            sub = MQ,
            x = 0.49,
            y = 0.86,
            err = "Spell is not ready yet.",
        },
        { ok = false, map = 1453, zone = SW, sub = "Trade District", x = 0.61, y = 0.7 },
    }

    it("puts places where Study worked first, then by name", function()
        local places = Logic.places(casts)
        assert.equal(2, #places)
        assert.equal("Stormwind City - Mage Quarter", places[1].name)
        assert.equal(1, places[1].ok)
        assert.equal(2, places[1].fail)
        assert.equal("Stormwind City - Trade District", places[2].name)
        assert.equal(0, places[2].ok)
    end)

    it("counts each error and keeps a successful cast's position", function()
        local places = Logic.places(casts)
        assert.same(
            { ["You must be in a library"] = 1, ["Spell is not ready yet."] = 1 },
            places[1].errors
        )
        assert.equal(0.49, places[1].x)
        assert.same({ ["You must be in a library"] = 1, ["?"] = 1 }, places[2].errors)
        assert.equal(0.61, places[2].x)
    end)

    it("handles no casts", function()
        assert.same({}, Logic.places(nil))
    end)
end)
