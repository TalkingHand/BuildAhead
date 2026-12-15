-- Single-player in-game test, part 5 (test environment only; pzt installs it next to BuildAhead_Test.lua):
-- what changed with game build 42.23.0.
--   W1 a barricade recipe (BarricadePlanks, Tags WallLike) is wall-like for the stand choice
--   W2 a floor is not wall-like
--   G1 planning with blockBuild set: the floor grid asks isValidPerSquare with blockBuild cleared,
--      and blockBuild is set again afterwards; a site entity keeps vanilla (blockBuild stays on)
--   C1 a site entity's onActionComplete (also the onCancel of its build action) leaves blockBuild false,
--      so the scheduler's retry is not refused; the player's cursor keeps vanilla's value
-- Results: "[BuildAheadTest5]" lines; failures also as "[PZTest] FAIL".

require "BuildAhead"

local function log(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring(select(i, ...)) end
    print("[BuildAheadTest5] " .. table.concat(parts, " "))
end

local R = { pass = 0, fail = 0, done = false }

local function check(label, ok, extra)
    if ok then R.pass = R.pass + 1 else R.fail = R.fail + 1 end
    log(ok and "PASS" or "FAIL", label, extra or "")
    if not ok and PZTest and PZTest.active() then PZTest.fail("BuildAheadTest5 " .. label .. " " .. tostring(extra or "")) end
end

local function entity(name, site)
    local p = getSpecificPlayer(0)
    local e = BuildAhead.templateEntity(p, { id = "t5:" .. name, name = name, nSprite = 1 })
    if e and not site then
        -- a fresh cursor-like entity (not a scheduler site): plansSites is true for it
        local c = ISBuildIsoEntity:new(p, e.objectInfo, 1, ArrayList.new())
        c.player = p:getPlayerNum()
        return c
    end
    return e
end

local function scenarios()
    local p = getSpecificPlayer(0)
    -- W
    local bar = entity("BarricadePlanks", true)
    check("W0 BarricadePlanks entity", bar ~= nil)
    if bar then
        check("W0 recipe tag WallLike (42.23.0)", bar.craftRecipe ~= nil and bar.craftRecipe:isWallLike() == true)
        bar.buildAheadWallLike = nil
        check("W1 barricade is wall-like", BuildAhead.isWallLike(bar) == true)
    end
    local floor = entity("GravelFloor", true)
    if floor then
        floor.buildAheadWallLike = nil
        floor.isWallLike = false
        check("W2 floor is not wall-like", BuildAhead.isWallLike(floor) == false)
    else
        log("W2 skipped: no floor entity name found")
    end
    -- G
    local site = bar
    local cursor = entity("BarricadePlanks", false)
    check("G0 cursor entity", cursor ~= nil and not cursor.buildAheadSite and BuildAhead.plansSites(cursor))
    local seen = {}
    local orig = ISBuildIsoEntity.isValidPerSquare
    ISBuildIsoEntity.isValidPerSquare = function(self, ...)
        seen[#seen + 1] = self.blockBuild == true
        return orig(self, ...)
    end
    local sqr = p:getCurrentSquare()
    if cursor then
        cursor.blockBuild = true
        local ok, err = pcall(cursor.renderFloorGrid, cursor, sqr:getX() + 2, sqr:getY(), sqr:getZ())
        check("G1 render ran", ok, err)
        local anyBlocked = false
        for _, b in ipairs(seen) do if b then anyBlocked = true end end
        check("G1 grid asked without blockBuild while planning", #seen > 0 and not anyBlocked, "calls=" .. #seen)
        check("G1 blockBuild restored", cursor.blockBuild == true)
    end
    if site then
        seen = {}
        site.blockBuild = true
        pcall(site.renderFloorGrid, site, sqr:getX() + 2, sqr:getY(), sqr:getZ())
        local allBlocked = #seen > 0
        for _, b in ipairs(seen) do if not b then allBlocked = false end end
        check("G2 site entity keeps vanilla blockBuild in the grid", allBlocked, "calls=" .. #seen)
        site.blockBuild = false
    end
    ISBuildIsoEntity.isValidPerSquare = orig
    -- C
    if site and site.buildPanelLogic then
        site.blockBuild = true
        local ok, err = pcall(site.onActionComplete, site)
        check("C1 site onActionComplete ran", ok, err)
        check("C1 site blockBuild cleared", site.blockBuild == false)
    else
        check("C1 site has a build logic", false)
    end
    if cursor and cursor.buildPanelLogic then
        p:getInventory():clear()
        local cheat = p:isBuildCheat()
        p:setBuildCheat(false)
        pcall(cursor.onActionComplete, cursor)
        check("C2 cursor keeps vanilla: no materials -> blockBuild", cursor.blockBuild == true)
        p:setBuildCheat(cheat)
    end
end

BuildAheadTest5 = {}

function BuildAheadTest5.start()
    local ok, err = pcall(scenarios)
    if not ok then check("scenarios ran without a Lua error", false, err) end
    R.done = true
end

function BuildAheadTest5.poll()
    PZTest.log("BuildAheadTest5 pass " .. R.pass .. " fail " .. R.fail)
end
