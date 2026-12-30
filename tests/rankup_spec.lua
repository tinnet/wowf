local Logic = assert(loadfile("EnosToolbox/Modules/RankUpLogic.lua"))()

describe("RankUp ignore list", function()
    it("normalizes names, drops blanks and combines duplicates", function()
        assert.same(
            { ["healing touch"] = true, frostbolt = true },
            Logic.parseIgnoreList(" Frostbolt, , Healing Touch ,, frostbolt,")
        )
    end)

    it("displays names in order and preserves them through an edit", function()
        local ignore = { ["healing touch"] = true, frostbolt = true }
        local text = Logic.formatIgnoreList(ignore)
        assert.equal("frostbolt, healing touch", text)
        assert.same(ignore, Logic.parseIgnoreList(text))
    end)

    it("allows clearing the list", function()
        assert.same({}, Logic.parseIgnoreList(""))
        assert.equal("", Logic.formatIgnoreList({}))
    end)
end)
