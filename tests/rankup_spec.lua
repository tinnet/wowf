local Logic = assert(loadfile("EnosToolbox/Modules/RankUpLogic.lua"))()

describe("RankUp spell picker", function()
    local best = { ["Healing Touch"] = 1, Frostbolt = 2, Blink = 3 }
    local ignore = { ["healing touch"] = true, smite = true }

    it("lists exceptions first without duplicating known spells", function()
        assert.same({
            { key = "healing touch", name = "Healing Touch", id = 1 },
            { key = "smite", name = "smite" },
            { key = "blink", name = "Blink", id = 3 },
            { key = "frostbolt", name = "Frostbolt", id = 2 },
        }, Logic.choices(best, ignore, ""))
    end)

    it("matches partial names case insensitively and treats punctuation literally", function()
        assert.equal("Healing Touch", Logic.choices(best, ignore, "  g ToU ")[1].name)
        assert.same({}, Logic.choices(best, ignore, "["))
    end)

    it("keeps other characters' exceptions available for removal", function()
        assert.same({ { name = "smite", key = "smite" } }, Logic.choices({}, ignore, "mit"))
        assert.same({}, Logic.choices({}, {}, ""))
    end)

    it("keeps the slash command list sorted", function()
        assert.equal("healing touch, smite", Logic.formatIgnoreList(ignore))
    end)
end)
