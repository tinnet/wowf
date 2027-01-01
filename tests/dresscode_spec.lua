-- DressCode's reading of BagBrother's saved data (EnosToolbox/Modules/DressCodeLogic.lua). Plain data only.
local ns = {}
assert(loadfile("EnosToolbox/Modules/DressCodeLogic.lua"))("EnosToolbox", ns)
local Logic = ns.dressCodeLogic

describe("BagBrother's saved items", function()
    it("turns IDs and link payloads into item strings", function()
        assert.equal("item:1769", Logic.link("1769"))
        assert.equal(
            "item:6537:66:::::::17:1482::1:1:12745:1:28:7000:::::",
            Logic.link("6537:66:::::::17:1482::1:1:12745:1:28:7000:::::")
        )
    end)

    it("drops a stack count and keeps other link types", function()
        assert.equal("item:213564", Logic.link("213564;5"))
        assert.equal("keystone:180653:1:2", Logic.link("keystone:180653:1:2"))
    end)

    it("has nothing for empty slots", function()
        assert.is_nil(Logic.link(nil))
        assert.is_nil(Logic.link(""))
        assert.is_nil(Logic.itemID(nil))
    end)

    it("finds the item ID", function()
        assert.equal(3342, Logic.itemID("3342::::::::17:1482::11:::::::"))
        assert.equal(1769, Logic.itemID("1769"))
    end)
end)

describe("characters", function()
    local db = {
        PvE = {
            ["Anni Eno"] = { class = "MAGE", level = 17, equip = { nil, nil, "1769" } },
            ["Bo Low"] = { class = "WARRIOR", level = 30, equip = {} },
            ["Cy Same"] = { class = "ROGUE", level = 17, equip = {} },
            ["No Gear"] = { class = "DRUID", level = 60 }, -- saved before BagBrother cached gear
        },
        forever = { ["House Dune*"] = { equip = {} } }, -- a guild bank
        account = { { items = {} } }, -- the warband bank
    }

    it("lists characters with gear, highest level first, then by name", function()
        local names = {}
        for _, c in ipairs(Logic.characters(db)) do
            names[#names + 1] = c.name
        end
        assert.same({ "Bo Low", "Anni Eno", "Cy Same" }, names)
    end)

    it("keeps realm, class, level and the gear table", function()
        local anni = Logic.characters(db)[2]
        assert.equal("PvE", anni.realm)
        assert.equal("MAGE", anni.class)
        assert.equal(17, anni.level)
        assert.equal("1769", anni.equip[3])
    end)

    it("copes with no data", function()
        assert.same({}, Logic.characters(nil))
        assert.same({}, Logic.characters({}))
    end)

    it("notices characters from more than one ruleset", function()
        assert.is_false(Logic.severalRealms(Logic.characters(db)))
        db.PvP = { ["Di Other"] = { level = 1, equip = {} } }
        assert.is_true(Logic.severalRealms(Logic.characters(db)))
        assert.is_false(Logic.severalRealms({}))
    end)
end)

describe("DressCode integrations", function()
    it("skips Syndicator ammo, preserves item variants and falls back to IDs", function()
        local data = Logic.syndicatorGear({
            {
                details = { character = "Anni Eno", realm = "PvE", className = "MAGE" },
                equipped = {
                    { itemID = 5 },
                    { itemLink = "|cnIQ3:|Hitem:10763:66::::|h[Hat]|h|r" },
                    {},
                    [20] = { itemID = 123 },
                },
            },
        })
        local c = Logic.characters(data)[1]
        assert.equal("MAGE", c.class)
        assert.same({ [1] = "item:10763:66::::", [19] = "123" }, c.equip)
    end)

    it("skips missing and hidden inventories", function()
        assert.same(
            {},
            Logic.syndicatorGear({
                {},
                {
                    details = { character = "Hidden", show = { inventory = false } },
                    equipped = {
                        {},
                    },
                },
            })
        )
    end)

    it("yields the all-items button only for enabled Leatrix dressup", function()
        assert.is_true(Logic.hasDressup({ EnhanceDressup = "On", DressupItemButtons = "Off" }))
        assert.is_false(Logic.hasDressup({ EnhanceDressup = "Off" }))
        assert.is_false(Logic.hasDressup(nil))
        assert.is_false(Logic.hasDressup("changed"))
    end)
end)
