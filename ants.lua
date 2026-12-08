local gridSystem = require("grid")
local rtn = {}

-- configurable settings (modify at runtime via controls)
rtn.settings = {
    antMaxSpeed = 1,
    antFOV = 120,
    antSightRange = 15,
    antMaxTurnSpeed = 5,
    pheromoneFadeRate = 0.005,
    antCount = 400,
}

local ants = {}
rtn.ants = ants
local pheromone = {}
rtn.pheromone = pheromone

rtn.createAnt = function(home)
    ants[#ants + 1] = display.newRect(home.x, home.y, 2, 6)
    ants[#ants]:setFillColor(0, 0, 0)
    ants[#ants].type = "ant"
    ants[#ants].carrying = nil
    ants[#ants].currentSpeedVariant = 1
    ants[#ants].lastImportantDecisionTime = 1
    ants[#ants].lastTurn = 0
    ants[#ants].target = {
        x = home.x,
        y = home.y
    }
    local headDirection = math.rad(ants[#ants].rotation)
    local head = rtn.getHead(ants[#ants])
    ants[#ants].sightFeild = display.newImageRect(_G.backGroup, "pie.png", 30, 30)
    ants[#ants].sightFeild.alpha = 0
    ants[#ants].sightFeild.x = head.x
    ants[#ants].sightFeild.y = head.y
    ants[#ants].sightFeild.rotation = ants[#ants].rotation
    return ants[#ants]
end

rtn.getHead = function(object)
    local head = {}
    head.x = object.x + object.height / 2 * math.sin(math.rad(object.rotation))
    head.y = object.y - object.height / 2 * math.cos(math.rad(object.rotation))
    return head
end

rtn.dropPheromone = function(object, type, createTime)
    local tail = {}
    tail.x = object.x - object.height / 2 * math.sin(math.rad(object.rotation))
    tail.y = object.y + object.height / 2 * math.cos(math.rad(object.rotation))
    pheromone[#pheromone + 1] = display.newCircle(_G.backGroup, tail.x, tail.y, object.width * 0.4)
    pheromone[#pheromone]:setFillColor(0.5, 0.6, 1)
    if (type == "pheromone_finding_home") then
        pheromone[#pheromone]:setFillColor(0.8, 0.4, 0.3)
    end
    pheromone[#pheromone].createTime = createTime
    pheromone[#pheromone].type = type
    gridSystem.addToGrid(pheromone[#pheromone])
end

rtn.randomTarget = function(object)
    local randomAngleDif = math.ceil(math.random(0, 180) ^ 3 / 32400)
    local polarity = math.random(1, 2) * 2 - 3
    local angle = object.rotation + randomAngleDif * polarity
    return angle
end

rtn.moveTowardTarget = function(object)
    local s = rtn.settings
    if (object.target.type ~= nil) then
        local currentSpeed = s.antMaxSpeed
        if (object.target.type == "location") then
            object.target.rotation = (math.deg(math.atan2(object.target.y - object.y, object.target.x - object.x)) + 90)
            local head = rtn.getHead(object)
            local targetDistance = math.getDistance(head, object.target)
            currentSpeed = math.min(s.antMaxSpeed, targetDistance / 10)
        end
        object.rotation = object.rotation % 360
        local turnAmount = 0
        local targetAngle = object.target.rotation % 360
        turnAmount = math.abs(targetAngle - object.rotation)
        if (targetAngle - object.rotation > 180) then
            turnAmount = object.rotation + 360 - targetAngle
        elseif (targetAngle - object.rotation < -180) then
            turnAmount = targetAngle + 360 - object.rotation
        end
        if (math.abs(targetAngle - object.rotation) > s.antMaxTurnSpeed and math.abs(targetAngle - object.rotation) < 360 -
            s.antMaxTurnSpeed) then
            if ((targetAngle > object.rotation and targetAngle - object.rotation < 180) or object.rotation - targetAngle >
                180) then
                local turnAcceleration = object.lastTurn - s.antMaxTurnSpeed
                local turnAmount = s.antMaxTurnSpeed + turnAcceleration * 0
                object.rotation = object.rotation + turnAmount
                object.lastTurn = turnAmount
            else
                local turnAcceleration = object.lastTurn - s.antMaxTurnSpeed
                local turnAmount = s.antMaxTurnSpeed + turnAcceleration * 0
                object.rotation = object.rotation - turnAmount
                object.lastTurn = -s.antMaxTurnSpeed
            end
        else
            object.rotation = targetAngle
        end
        currentSpeed = math.min(180 / (turnAmount + 1) / 10, currentSpeed)
        local randomSpeed = math.random(0, 120)
        if (randomSpeed == math.random(0, 120)) then
            object.currentSpeedVariant = randomSpeed / 120 + 0.5
        end
        currentSpeed = currentSpeed * object.currentSpeedVariant
        if (object.target.type == "location" and math.getDistance(object, object.target) < object.height / 2 - 0.1) then
            currentSpeed = -currentSpeed
        end
        object.x = object.x + math.sin(math.rad(object.rotation)) * currentSpeed
        object.y = object.y - math.cos(math.rad(object.rotation)) * currentSpeed
        local head = rtn.getHead(object)
        object.sightFeild.x = head.x
        object.sightFeild.y = head.y
        object.sightFeild.rotation = object.rotation
    end
end

rtn.canSee = function(object, targetObj, type, returnAll)
    local s = rtn.settings
    local objectSeen = gridSystem.findInGrid("all", object.x, object.y, s.antSightRange * 2, s.antSightRange * 2, targetObj,
        type)
    if (objectSeen) then
        local allObject = {}
        for i = 1, #objectSeen do
            local head = rtn.getHead(object)
            local distance = math.getDistance(head, objectSeen[i])
            if (objectSeen[i].path.radius) then
                distance = distance - objectSeen[i].path.radius
            end
            if (distance <= s.antSightRange) then
                local targetAngle = (math.deg(math.atan2(objectSeen[i].y - object.y, objectSeen[i].x - object.x)) + 90)
                local angleDif = math.abs(targetAngle - object.rotation)
                if (angleDif > 180) then
                    angleDif = 360 - angleDif
                end
                if (angleDif < s.antFOV / 2) then
                    if (returnAll) then
                        allObject[#allObject + 1] = objectSeen[i]
                    else
                        return objectSeen[i]
                    end
                end
            end
        end
        if (returnAll) then
            return allObject
        end
    end
end

return rtn