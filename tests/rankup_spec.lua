local Logic = assert(loadfile("EnosToolbox/Modules/RankUpLogic.lua"))()

describe("RankUp spell picker", function()
    local best = { ["Healing Touch"] = 1, Frostbolt = 2, Attack = 3, Rejuvenation = 4 }
    local ranked = { true, true, false, true }
    local ignore = { ["healing touch"] = true, smite = true }

    it("lists exceptions first without duplicating known spells", function()
        assert.same({
            { key = "healing touch", name = "Healing Touch", id = 1 },
            { key = "frostbolt", name = "Frostbolt", id = 2 },
            { key = "rejuvenation", name = "Rejuvenation", id = 4 },
        }, Logic.choices(best, ranked, ignore, ""))
    end)

    it("matches partial names case insensitively and treats punctuation literally", function()
        assert.equal("Healing Touch", Logic.choices(best, ranked, ignore, "  g ToU ")[1].name)
        assert.same({}, Logic.choices(best, ranked, ignore, "["))
    end)

    it("accepts localized ranks including rank one and skips empty or unranked labels", function()
        assert.is_true(Logic.hasRank("Rank 1"))
        assert.is_true(Logic.hasRank("Rang 12"))
        assert.is_false(Logic.hasRank("Passive"))
        assert.is_false(Logic.hasRank(""))
        assert.is_false(Logic.hasRank(nil))
    end)

    it("keeps hidden exceptions saved without adding them back to the picker", function()
        local saved = { attack = true, smite = true }
        assert.same({}, Logic.choices(best, ranked, saved, "attack"))
        assert.same({}, Logic.choices(best, ranked, saved, "smite"))
        assert.equal("attack, smite", Logic.formatIgnoreList(saved))
    end)

    it("keeps the slash command list sorted", function()
        assert.equal("healing touch, smite", Logic.formatIgnoreList(ignore))
    end)
end)
