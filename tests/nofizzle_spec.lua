local Logic = assert(loadfile("EnosToolbox/Modules/NoFizzleLogic.lua"))()

describe("NoFizzle", function()
    local saved = { MuteGameSounds = "On", MuteFizzle = "On" }
    it("requires both Leatrix switches", function()
        assert.equal("other", Logic.owner(true, saved, 569772))
        assert.equal(
            "toolbox",
            Logic.owner(true, { MuteGameSounds = "Off", MuteFizzle = "On" }, 569772)
        )
        assert.equal(
            "toolbox",
            Logic.owner(true, { MuteGameSounds = "On", MuteFizzle = "Off" }, 569772)
        )
    end)
    it("honors individual custom files and tolerates missing or changed settings", function()
        local custom = { MuteGameSounds = "On", MuteCustomSoundList = { false, { id = "569774" } } }
        assert.equal("other", Logic.owner(true, custom, 569774))
        assert.equal("toolbox", Logic.owner(true, custom, 569773))
        assert.equal("toolbox", Logic.owner(true, nil, 569772))
        assert.equal("toolbox", Logic.owner(true, "changed", 569772))
    end)
    it("yields and resumes on external changes without unmuting another addon's sound", function()
        assert.equal("other", Logic.owner(true, nil, 569772, true))
        assert.equal("toolbox", Logic.owner(true, saved, 569772, false))
        assert.equal("other", Logic.owner(false, nil, 569772, true))
        assert.is_nil(Logic.owner(false, saved, 569772, false))
    end)
end)
