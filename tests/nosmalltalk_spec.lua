local Logic = assert(loadfile("EnosToolbox/Conflicts.lua"))()
local function conflicts(...)
    return Logic.conflicts("gossip", ...)
end

describe("NoSmallTalk conflicts", function()
    it("ignores unrelated options, missing addons and malformed data", function()
        assert.is_nil(conflicts())
        assert.is_nil(conflicts({ QoL = true }, { FasterLooting = "On" }, { v1 = {} }))
        assert.is_nil(conflicts(
            {
                QoL = {
                    On = function(key)
                        return key == "fastLoot"
                    end,
                },
            },
            { AutomateGossip = "Off" }
        ))
    end)

    it("lists each active provider and responds to live changes", function()
        local polestar = {
            QoL = {
                On = function(key)
                    return key == "skipGossip"
                end,
            },
        }
        local saved = { AutomateGossip = "On" }
        local api = {
            v1 = {
                IsPartEnabled = function(module, part)
                    return module == "QuestGivers" and part == "autoGossip"
                end,
            },
        }
        assert.equal("Polestar, Leatrix Plus, Forever++", conflicts(polestar, saved, api))
        polestar.QoL.On = function()
            error("not ready")
        end
        api.v1.IsPartEnabled = function()
            return false
        end
        assert.equal("Leatrix Plus", conflicts(polestar, saved, api))
    end)

    it("supports the old Forever++ module without overriding an explicit off", function()
        local api = {
            v1 = {
                IsModuleEnabled = function(name)
                    return name == "AutoGossip"
                end,
            },
        }
        assert.equal("Forever++", conflicts(nil, nil, api))
        api.v1.IsPartEnabled = function()
            return false
        end
        assert.is_nil(conflicts(nil, nil, api))
    end)
end)
