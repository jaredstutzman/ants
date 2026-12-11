if (type(math.getDistance) == "function") then
    error("attempt to redefine math.getDistance in main.lua")
end
math.getDistance = function(obj1, obj2)
    return math.sqrt((obj1.x - obj2.x) ^ 2 + (obj1.y - obj2.y) ^ 2)
end

local gridSystem = require("grid")
local antSystem = require("ants")
local controls = require("controls")
-- the back ground stuff
_G.backGroup = display.newGroup()

local background = display.newRect(_G.backGroup, 0, 0, display.actualContentWidth, display.actualContentHeight)
background.x = display.contentCenterX
background.y = display.contentCenterY

local home = display.newCircle(_G.backGroup, display.contentCenterX, display.contentCenterY, 20)
home:setFillColor(0.3, 0, 0.1)
home.type = "home"
gridSystem.addToGrid(home)
_G.home = home

_G.foodList = {}
for i = 1, 4 do
    local pileLocation = {}
    pileLocation.x = math.random(0, display.contentWidth)
    pileLocation.y = math.random(0, display.contentHeight)
    for pile = 1, 40 do
        local randomDistance = math.random(1, 40)
        local randomAngle = math.random(1, 360)
        local foodX = pileLocation.x + randomDistance * math.sin(math.rad(randomAngle))
        local foodY = pileLocation.y + randomDistance * math.cos(math.rad(randomAngle))
        _G.foodList[#_G.foodList + 1] = display.newCircle(_G.backGroup, foodX, foodY, 2)
        _G.foodList[#_G.foodList]:setFillColor(0.8, 0.7, 0.5)
        _G.foodList[#_G.foodList].type = "food"
        gridSystem.addToGrid(_G.foodList[#_G.foodList])
    end
end

for i = 1, antSystem.settings.antCount do
    antSystem.createAnt(home)
end

-- create the control panel
controls.create()

-- home food tracking
_G.homeFood = 50

-- health bar
_G.healthBar = display.newGroup()
_G.healthBarBg = display.newRoundedRect(_G.healthBar, display.screenOriginX + 2, display.screenOriginY + display.actualContentHeight - 10, display.actualContentWidth - 4, 8, 4)
_G.healthBarBg:setFillColor(0.2, 0.1, 0.1)
_G.healthBarFg = display.newRoundedRect(_G.healthBar, display.screenOriginX + 2, display.screenOriginY + display.actualContentHeight - 10, display.actualContentWidth - 4, 8, 4)
_G.healthBarFg:setFillColor(0.1, 0.3, 0.1)
_G.healthBarFg.anchorX = 0
_G.healthBarFg.x = display.screenOriginX + 2
_G.healthBarLabelBg = display.newRoundedRect(_G.healthBar, display.screenOriginX, display.screenOriginY + display.actualContentHeight - 24, 80, 14, 3)
_G.healthBarLabelBg:setFillColor(0, 0, 0, 0.6)
_G.healthBarLabel = display.newText(_G.healthBar, "0 / 50", display.screenOriginX + 3, display.screenOriginY + display.actualContentHeight - 18, nil, 8)
_G.healthBarLabel:setFillColor(0.9, 0.9, 0.3)
_G.healthBarLabel.anchorX = 0

local mouse = {
    x = 0,
    y = 0
}
local tickCount = 0
local update = function()
    local s = antSystem.settings
    tickCount = tickCount + 1
    controls.frame(tickCount)
    for i = 1, #antSystem.ants do
        -- if nothing else do random
        if (tickCount % 30 == 0) then
            local shouldWander = false
            local waitedOnImportant = tickCount > antSystem.ants[i].lastImportantDecisionTime + 100
            if (antSystem.ants[i].target.object) then
                local followingHomePheromone = antSystem.ants[i].target.object.type == "pheromone_finding_home"
                local followingFoodPheromone = antSystem.ants[i].target.object.type == "pheromone_finding_food"
                local followingPheromone = followingHomePheromone or followingFoodPheromone
                local goingHome = antSystem.ants[i].target.object.type == "home"
                local findingFood = antSystem.ants[i].target.object.type == "food"
                if (waitedOnImportant or followingPheromone or goingHome or findingFood) then
                    shouldWander = true
                end
            end
            if (waitedOnImportant or shouldWander) then
                local newTarget = antSystem.randomTarget(antSystem.ants[i])
                antSystem.ants[i].target.type = "rotation"
                antSystem.ants[i].target.rotation = newTarget
                antSystem.ants[i].target.object = nil
            end
        end
        -- does the ant have food
        if (antSystem.ants[i].carrying) then
            -- posibly go home
            if (antSystem.canSee(antSystem.ants[i], home)) then
                antSystem.ants[i].target.type = "location"
                antSystem.ants[i].target.object = home
                antSystem.ants[i].target.x = home.x
                antSystem.ants[i].target.y = home.y
                antSystem.ants[i].lastImportantDecisionTime = tickCount
            else
                -- else follow the trail home
                -- but first start to turn around
                local pheromone = antSystem.canSee(antSystem.ants[i], nil, "pheromone_finding_food", true)
                if (antSystem.ants[i].justPickUpFood) then
                    antSystem.ants[i].justPickUpFood = nil
                    antSystem.ants[i].target.type = "rotation"
                    antSystem.ants[i].target.object = nil
                    antSystem.ants[i].target.rotation = antSystem.ants[i].rotation + 180
                    antSystem.ants[i].lastImportantDecisionTime = tickCount
                elseif (pheromone and #pheromone > 0) then
                    local oldest = pheromone[1]
                    for f = 2, #pheromone do
                        if (pheromone[f].createTime < oldest.createTime) then
                            oldest = pheromone[f]
                        end
                    end
                    local targetDirection = (math.deg(math.atan2(oldest.y - antSystem.ants[i].y,
                        oldest.x - antSystem.ants[i].x)) + 90)
                    antSystem.ants[i].target.type = "rotation"
                    antSystem.ants[i].target.object = oldest
                    antSystem.ants[i].target.rotation = targetDirection
                    antSystem.ants[i].lastImportantDecisionTime = tickCount
                end
            end
        else
            local food = antSystem.canSee(antSystem.ants[i], nil, "food")
            local canSeeFood = false
            if (food and food.carrier == nil) then
                local distance = math.getDistance(home, food)
                if (distance >= home.path.radius) then
                    canSeeFood = true
                end
            end
            local pheromone = antSystem.canSee(antSystem.ants[i], nil, "pheromone_finding_home", true)
            local canSeePheromone = false
            local targetDirection
            local oldest
            if (pheromone and #pheromone > 0) then
                canSeePheromone = true
                oldest = pheromone[1]
                for f = 2, #pheromone do
                    if (pheromone[f].createTime < oldest.createTime) then
                        oldest = pheromone[f]
                    end
                end
                targetDirection =
                    (math.deg(math.atan2(oldest.y - antSystem.ants[i].y, oldest.x - antSystem.ants[i].x)) + 90)
            end
            if (canSeeFood) then
                antSystem.ants[i].target.type = "location"
                antSystem.ants[i].target.object = food
                antSystem.ants[i].target.x = food.x
                antSystem.ants[i].target.y = food.y
                antSystem.ants[i].lastImportantDecisionTime = tickCount
            elseif (canSeePheromone) then
                antSystem.ants[i].target.type = "rotation"
                antSystem.ants[i].target.object = oldest
                antSystem.ants[i].target.rotation = targetDirection
                antSystem.ants[i].lastImportantDecisionTime = tickCount
            end
        end
        antSystem.moveTowardTarget(antSystem.ants[i])
        -- if ant bumps into a wall, clamp and redirect target along wall
        local minX = display.contentCenterX - display.actualContentWidth / 2
        local maxX = display.contentCenterX + display.actualContentWidth / 2
        local minY = display.contentCenterY - display.actualContentHeight / 2
        local maxY = display.contentCenterY + display.actualContentHeight / 2
        local a = antSystem.ants[i]
        if (a.x < minX) then
            a.x = minX
            if (a.target and a.target.x) then a.target.x = minX end
        elseif (a.x > maxX) then
            a.x = maxX
            if (a.target and a.target.x) then a.target.x = maxX end
        end
        if (a.y < minY) then
            a.y = minY
            if (a.target and a.target.y) then a.target.y = minY end
        elseif (a.y > maxY) then
            a.y = maxY
            if (a.target and a.target.y) then a.target.y = maxY end
        end
        -- pick up food if close enough
        if (antSystem.ants[i].target and antSystem.ants[i].target.object and antSystem.ants[i].target.object.type ==
            "food" and antSystem.ants[i].target.object.carrier == nil) then
            local head = antSystem.getHead(antSystem.ants[i])
            local distance = math.getDistance(head, antSystem.ants[i].target.object)
            if (distance < 0.1) then
                antSystem.ants[i].carrying = antSystem.ants[i].target.object
                antSystem.ants[i].carrying.carrier = antSystem.ants[i]
                antSystem.ants[i].justPickUpFood = true
            end
        end
        -- carry food, check if home, drop pheromone (merged into one block)
        if (antSystem.ants[i].carrying) then
            local head = antSystem.getHead(antSystem.ants[i])
            antSystem.ants[i].carrying.x = head.x
            antSystem.ants[i].carrying.y = head.y
            gridSystem.updateInGrid(antSystem.ants[i].carrying)
            local distance = math.getDistance(home, head)
            if (distance <= home.path.radius) then
                antSystem.ants[i].carrying.carrier = nil
                antSystem.ants[i].carrying = nil
                _G.homeFood = _G.homeFood + 1
            end
            -- drop home-bound pheromone
            if (tickCount % 4 == 0) then
                antSystem.dropPheromone(antSystem.ants[i], "pheromone_finding_home", tickCount)
            end
        else
            -- drop food-seeking pheromone
            if (tickCount % 4 == 0) then
                antSystem.dropPheromone(antSystem.ants[i], "pheromone_finding_food", tickCount)
            end
        end
        -- sweep pheromone cleanup (sequential batch, fast swap removal)
        if (tickCount % 10 == 1 and #antSystem.pheromone > 0) then
            local pherList = antSystem.pheromone
            local count = #pherList
            local batchSize = math.max(1, math.ceil(count / 20))
            -- start from last sweep position, wrap around
            if (not _G.pheromoneSweepIdx or _G.pheromoneSweepIdx > count) then
                _G.pheromoneSweepIdx = 1
            end
            local idx = _G.pheromoneSweepIdx
            for n = 1, batchSize do
                if (idx > #pherList) then break end
                local p = pherList[idx]
                p.fadeDelay = p.fadeDelay - 1
                if (p.fadeDelay <= 0) then
                    p.alpha = p.alpha - 0.2
                    p.fadeDelay = math.floor(s.pheromoneFadeTime * 0.6)
                end
                if (p.alpha <= 0) then
                    gridSystem.removeFromGrid(p)
                    display.remove(p)
                    -- fast removal: swap with last and pop
                    local last = pherList[#pherList]
                    pherList[idx] = last
                    pherList[#pherList] = nil
                    -- don't advance idx since we swapped in a new entry
                else
                    -- optional pheromone spread (0 to disable)
                    if (s.pheromoneSpread > 0) then
                        local sp = s.pheromoneSpread
                        p.x = p.x + (idx % 3) * sp * 0.67 - sp * 0.67
                        p.y = p.y + ((idx + 1) % 3) * sp * 0.67 - sp * 0.67
                    end
                    idx = idx + 1
                end
            end
            _G.pheromoneSweepIdx = idx
        end
        -- hunger, death, and food (per ant)
        local a = antSystem.ants[i]
        if (a) then
            if (not a.carrying) then
                local distToHome = math.getDistance(a, home)
                if (distToHome > 30) then
                    a.hunger = math.min(100, a.hunger + 0.5)
                else
                    a.hunger = math.max(0, a.hunger - 0.3)
                end
            else
                a.hunger = math.max(0, a.hunger - 0.8)
            end
            -- death check
            if (a.hunger >= 100 and math.random() < 0.002) then
                display.remove(a)
                table.remove(antSystem.ants, i)
                if (_G.homeFood > 0) then
                    _G.homeFood = _G.homeFood - 1
                    antSystem.createAnt(home)
                end
            else
                if (not a.carrying) then
                    local head = antSystem.getHead(a)
                    local distToHome = math.getDistance(home, head)
                    if (distToHome <= home.path.radius and a.hunger > 20 and math.random() < 0.02) then
                        _G.homeFood = math.max(0, _G.homeFood - 1)
                    end
                end
            end
        end
    end

-- food replenishment
if (tickCount % 30 == 0) then
    for attempt = 1, 2 do
        if (#_G.foodList > 0) then
            local src = _G.foodList[math.random(1, #_G.foodList)]
            local fx = src.x + math.random(-30, 30)
            local fy = src.y + math.random(-30, 30)
            if (fx > 0 and fx < display.contentWidth and fy > 0 and fy < display.contentHeight) then
                _G.foodList[#_G.foodList + 1] = display.newCircle(_G.backGroup, fx, fy, 2)
                _G.foodList[#_G.foodList]:setFillColor(0.8, 0.7, 0.5)
                _G.foodList[#_G.foodList].type = "food"
                gridSystem.addToGrid(_G.foodList[#_G.foodList])
            end
        end
    end
    -- health bar update
    if (tickCount % 10 == 0) then
        local hungry = 0
        for j = 1, #antSystem.ants do
            if (antSystem.ants[j].hunger > 50) then hungry = hungry + 1 end
        end
        local total = hungry + _G.homeFood
        if (total > 0) then
            local ratio = _G.homeFood / total
            _G.healthBarFg:setFillColor(1 - ratio * 0.9, ratio * 0.6, 0.1)
            _G.healthBarFg.xScale = ratio
        end
        _G.healthBarLabel.text = tostring(hungry) .. " / " .. tostring(_G.homeFood)
    end
end
end

local mouse = function(event)
    mouse = event
    gridSystem.updateInGrid(home)
    antSystem.ants[1].target.x = event.x
    antSystem.ants[1].target.y = event.y
    antSystem.ants[1].target.object = nil
    antSystem.ants[1].target.type = "location"
end
Runtime:addEventListener("mouse", mouse)
Runtime:addEventListener("enterFrame", update)