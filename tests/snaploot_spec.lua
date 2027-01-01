local Logic = assert(loadfile("EnosToolbox/Conflicts.lua"))()
local function conflicts(...)
    return Logic.conflicts("loot", ...)
end

describe("SnapLoot conflicts", function()
    it("ignores absent addons and changed settings", function()
        assert.is_nil(conflicts(nil, nil, nil))
        assert.is_nil(conflicts({ QoL = 12 }, { FasterLooting = "Off" }, { v1 = true }))
        assert.is_nil(conflicts({}, {}, {}))
    end)

    it("checks live Polestar state and lists simultaneous conflicts", function()
        local enabled = true
        local addon = {
            QoL = {
                On = function(key)
                    return enabled and key == "fastLoot"
                end,
            },
        }
        local saved = { FasterLooting = "On" }
        assert.equal("Polestar, Leatrix Plus", conflicts(addon, saved))
        enabled = false
        assert.equal("Leatrix Plus", conflicts(addon, saved))
        saved.FasterLooting = "Off"
        assert.is_nil(conflicts(addon, saved))
    end)

    it("uses the Forever++ part when available, even when off", function()
        local api = {
            v1 = {
                IsModuleEnabled = function(name)
                    return name == "FastLoot"
                end,
            },
        }
        assert.equal("Forever++", conflicts(nil, nil, api))
        api.v1.IsPartEnabled = function()
            return false
        end
        assert.is_nil(conflicts(nil, nil, api))
        api.v1.IsPartEnabled = function(name, key)
            return name == "Loot" and key == "fastLoot"
        end
        assert.equal("Forever++", conflicts(nil, nil, api))
    end)

    it("isolates broken accessors and rejects unexpected return types", function()
        local bad = {
            QoL = {
                On = function()
                    error("changed API")
                end,
            },
        }
        local api = {
            v1 = {
                IsPartEnabled = function()
                    return "off"
                end,
            },
        }
        assert.is_nil(conflicts(bad, nil, api))
        assert.equal("Leatrix Plus", conflicts(bad, { FasterLooting = "On" }, api))
    end)
end)
