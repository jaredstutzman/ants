-- Control panel for Ants simulation

local antSystem = require("ants")
local gridSystem = require("grid")

local M = {}
local panelOpen = false
local panelGroup
local controlsGroup
local toggleBtn

local function clearAll()
    -- remove all ants
    for i = #antSystem.ants, 1, -1 do
        display.remove(antSystem.ants[i])
        antSystem.ants[i] = nil
    end
    -- remove all pheromones
    for i = #antSystem.pheromone, 1, -1 do
        gridSystem.removeFromGrid(antSystem.pheromone[i])
        display.remove(antSystem.pheromone[i])
        antSystem.pheromone[i] = nil
    end
    -- remove all food
    if (_G.foodList) then
        for i = #_G.foodList, 1, -1 do
            display.remove(_G.foodList[i])
            _G.foodList[i] = nil
        end
    end
    -- reset grid
    gridSystem.grid = {}
end

local function respawn()
    clearAll()
    antSystem.invalidateSnapshot()
    local s = antSystem.settings
    -- respawn food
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
    -- respawn ants
    for i = 1, s.antCount do
        antSystem.createAnt(home)
    end
end

local function makeSlider(group, x, y, w, label, minVal, maxVal, defaultVal, formatter, onChange)
    local lineH = 22
    local labelText = display.newText(group, label .. ": " .. (formatter and formatter(defaultVal) or defaultVal), x - w/2, y, 160, lineH, nil, 12)
    labelText:setFillColor(0.9, 0.9, 0.9)
    labelText.anchorX = 0
    labelText.anchorY = 0.5

    local trackY = y + lineH + 4
    local track = display.newRoundedRect(group, x, trackY, w, 6, 3)
    track:setFillColor(0.3, 0.3, 0.3)
    track.anchorX = 0.5
    track.anchorY = 0.5

    local handleR = 7
    local frac = (defaultVal - minVal) / (maxVal - minVal)
    local hx = x - w/2 + frac * w
    local handle = display.newCircle(group, hx, trackY, handleR)
    handle:setFillColor(0.8, 0.8, 0.2)

    handle.value = defaultVal
    handle.isDragging = false

    local function updateDisplay(val)
        labelText.text = label .. ": " .. (formatter and formatter(val) or string.format("%.1f", val))
    end

    local function moveHandle(obj, px)
        local minX = x - w/2
        local maxX = x + w/2
        local cx = math.max(minX, math.min(maxX, px))
        obj.x = cx
        local frac = (cx - minX) / w
        local val = minVal + frac * (maxVal - minVal)
        obj.value = val
        updateDisplay(val)
        if (onChange) then onChange(val) end
    end

    function handle:touch(event)
        if (event.phase == "began") then
            display.getCurrentStage():setFocus(self)
            self.isDragging = true
            self:setFillColor(1, 1, 0.5)
        elseif (event.phase == "moved" and self.isDragging) then
            moveHandle(self, event.x)
        elseif (event.phase == "ended" or event.phase == "cancelled") then
            if (self.isDragging) then
                self.isDragging = false
                display.getCurrentStage():setFocus(nil)
                self:setFillColor(0.8, 0.8, 0.2)
            end
        end
        return true
    end
    handle:addEventListener("touch", handle)

    return { handle = handle, track = track, label = labelText, set = function(val)
        moveHandle(handle, x - w/2 + ((val - minVal) / (maxVal - minVal)) * w)
    end }
end

local function createToggleButton(g, cx, cy)
    local btn = display.newCircle(g, cx, cy, 14)
    btn:setFillColor(0.2, 0.2, 0.2, 0.6)
    local gear = display.newText(g, "⚙", cx, cy, nil, 16)
    gear:setFillColor(0.9, 0.9, 0.9)
    gear.anchorX, gear.anchorY = 0.5, 0.5
    function btn:touch(event)
        if (event.phase == "ended") then
            M.toggle()
        end
        return true
    end
    btn:addEventListener("touch", btn)
    return btn
end

function M.toggle()
    panelOpen = not panelOpen
    if (panelGroup) then
        panelGroup.isVisible = panelOpen
    end
end

function M.show()
    panelOpen = true
    if (panelGroup) then
        panelGroup.isVisible = true
    end
end

function M.hide()
    panelOpen = false
    if (panelGroup) then
        panelGroup.isVisible = false
    end
end

function M.create()
    controlsGroup = display.newGroup()
    _G.controlsGroup = controlsGroup

    -- toggle button (top-right corner)
    local cx = display.screenOriginX + display.actualContentWidth - 20
    local cy = display.screenOriginY + 20
    toggleBtn = createToggleButton(controlsGroup, cx, cy)
    toggleBtn.anchorX = 0.5
    toggleBtn.anchorY = 0.5

    -- panel (collapsible, left side)
    local panelW = 170
    local panelH = 290
    local panelX = display.screenOriginX + 10
    local panelY = display.screenOriginY + 10

    panelGroup = display.newGroup()
    controlsGroup:insert(panelGroup)

    local bg = display.newRoundedRect(panelGroup, panelX, panelY, panelW, panelH, 8)
    bg.anchorX, bg.anchorY = 0, 0
    bg:setFillColor(0.05, 0.05, 0.1, 0.85)
    bg.strokeWidth = 1
    bg:setStrokeColor(0.3, 0.3, 0.5)

    local title = display.newText(panelGroup, "Controls", panelX + panelW/2, panelY + 14, nil, 14)
    title:setFillColor(0.9, 0.9, 0.9)
    title.anchorX, title.anchorY = 0.5, 0.5

    local s = antSystem.settings
    local sliderX = panelX + panelW / 2
    local sliderW = panelW - 16
    local sliderStartY = panelY + 30

    makeSlider(panelGroup, sliderX, sliderStartY, sliderW, "Speed", 0.1, 5, s.antMaxSpeed, function(v) return string.format("%.1f", v) end, function(v) s.antMaxSpeed = v end)

    makeSlider(panelGroup, sliderX, sliderStartY + 48, sliderW, "Ants", 10, 800, s.antCount, function(v) return tostring(math.floor(v)) end, function(v) s.antCount = math.floor(v) end)

    makeSlider(panelGroup, sliderX, sliderStartY + 96, sliderW, "Trail", 0.001, 0.02, s.pheromoneFadeRate, function(v) return string.format("%.3f", v) end, function(v) s.pheromoneFadeRate = v end)

    makeSlider(panelGroup, sliderX, sliderStartY + 144, sliderW, "Sight", 5, 40, s.antSightRange, function(v) return tostring(math.floor(v)) end, function(v) s.antSightRange = v end)

    makeSlider(panelGroup, sliderX, sliderStartY + 192, sliderW, "Spread", 0, 0.5, s.pheromoneSpread, function(v) return string.format("%.2f", v) end, function(v) s.pheromoneSpread = v end)

    -- Restart button
    local btnY = panelY + panelH + 18
    local restartBtn = display.newRoundedRect(panelGroup, panelX + panelW/2, btnY, panelW - 16, 20, 4)
    restartBtn:setFillColor(0.4, 0.15, 0.15)
    local rLabel = display.newText(panelGroup, "Restart", panelX + panelW/2, btnY, nil, 11)
    rLabel:setFillColor(1, 0.8, 0.8)
    rLabel.anchorX, rLabel.anchorY = 0.5, 0.5
    function restartBtn:touch(event)
        if (event.phase == "ended") then
            respawn()
        end
        return true
    end
    restartBtn:addEventListener("touch", restartBtn)

    -- FPS counter (always visible, top-right corner below toggle)
    local fpsText = display.newText(controlsGroup, "FPS: --", cx, cy + 24, nil, 10)
    fpsText:setFillColor(0.6, 0.6, 0.6)
    fpsText.anchorX, fpsText.anchorY = 0.5, 0.5

    -- bring controls to front
    controlsGroup:toFront()

    panelGroup.isVisible = false
    panelOpen = false

    -- simulation speed tracking (ticks per second, not frames)
    local lastTickCount = 0
    local lastRealTime = 0
    M.frame = function(tickCount)
        local now = system.getTimer() / 1000
        if (now - lastRealTime >= 1) then
            local ticksPerSec = tickCount - lastTickCount
            fpsText.text = tostring(ticksPerSec) .. " t/s"
            print("TPS: " .. tostring(ticksPerSec))
            lastTickCount = tickCount
            lastRealTime = now
        end
    end

    return controlsGroup
end

return M