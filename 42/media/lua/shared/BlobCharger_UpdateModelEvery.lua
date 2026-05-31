-- BlobCharger_UpdateModelEvery.lua

if isClient() then return end

local function getChargerLocationModData()
    local globalData = ModData.getOrCreate("BlobChargerGlobalRegistry")
    if not globalData.locations then
        globalData.locations = {}
    end
    return globalData.locations
end

local function onChunkLoaded(chunk)
    local chargerLocations = getChargerLocationModData()
    local currentHour = getGameTime():getWorldAgeHours()
    local cell = getCell()

    for id, coords in pairs(chargerLocations) do repeat
        local square = cell:getGridSquare(coords.x, coords.y, coords.z)
        if not square then break end
        if square:getChunk() ~= chunk then 
            break end

        local wObj = nil
        local wObjs = square:getWorldObjects()
        for i = 0, wObjs:size() - 1 do
            local o = wObjs:get(i)
            if instanceof(o, "IsoWorldInventoryObject") and o:getItem() and tostring(o:getItem():getID()) == id then
                wObj = o
                break
            end
        end

        if not wObj then
            chargerLocations[id] = nil
            break
        end

        local item = wObj:getItem()
        local modData = item:getModData() --[[@as ChargerModData]]
        if not modData.activated then break end

        local lastHour = modData.lastUpdated or currentHour
        local timePassed = currentHour - lastHour
        if timePassed <= 0 then break end

        local chargerInstance = BlobBatteryCharger:newInstance(item)
        if not chargerInstance then break end

        chargerInstance:addCharge(timePassed, wObj)
        chargerInstance:updateModel(wObj)
        wObj:swapItem(item)
        wObj:transmitModData()

    until true end
end

local function updateModelSometimes()
    local currentHour = getGameTime():getWorldAgeHours()
    local cell = getCell()
    local locations = getChargerLocationModData()

    for id, coords in pairs(locations) do 
        repeat
            local square = cell:getGridSquare(coords.x, coords.y, coords.z)
            if not square then 
                break
            end

            local wObj = nil
            local wObjs = square:getWorldObjects()
            for i = 0, wObjs:size() - 1 do
                local o = wObjs:get(i)
                if instanceof(o, "IsoWorldInventoryObject") and o:getItem() and tostring(o:getItem():getID()) == id then
                    wObj = o
                    break
                end
            end

            if not wObj then
                locations[id] = nil
                break
            end

            local item = wObj:getItem()
            local modData = item:getModData() --[[@as ChargerModData]]
            if not modData.activated then break end

            local lastHour = modData.lastUpdated or currentHour
            local timePassed = currentHour - lastHour
            if timePassed <= 0 then break end

            local chargerInstance = BlobBatteryCharger:newInstance(item)
            if not chargerInstance then break end

            chargerInstance:addCharge(timePassed, wObj)
            chargerInstance:updateModel(wObj)
            wObj:swapItem(item)
            wObj:transmitModData()
        until true
    end
end

Events.LoadChunk.Add(onChunkLoaded)
Events.EveryOneMinute.Add(updateModelSometimes)
