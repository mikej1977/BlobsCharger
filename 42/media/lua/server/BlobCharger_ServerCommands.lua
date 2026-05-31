-- BlobCharger_ServerCommands.lua

if isClient() then return end

BlobChargerServerCommands = BlobChargerServerCommands or {}

-- get the global table
local function getChargerLocationModData()
    local serverData = ModData.getOrCreate("BlobChargerGlobalRegistry")
    if not serverData.locations then
        serverData.locations = {}
    end
    return serverData.locations
end

---registers a charger's coords in global data when a battery is inserted
---@param playerObj IsoPlayer
---@param args table
BlobChargerServerCommands.insertBattery = function(playerObj, args)
    if args.itemID then
        local locations = getChargerLocationModData()
        locations[args.itemID] = {
            x = args.x,
            y = args.y,
            z = args.z
        }
    end
end

---removes a charger from global data when the battery is removed
---@param playerObj IsoPlayer
---@param args table
BlobChargerServerCommands.removeBattery = function(playerObj, args)
    if args.itemID then
        local locations = getChargerLocationModData()
        locations[args.itemID] = nil
    end
end

---client request to catch up a charger
---@param playerObj IsoPlayer
---@param args table
BlobChargerServerCommands.requestUpdate = function(playerObj, args)
    local x, y, z = args.x, args.y, args.z
    local itemID = args.itemID

    local square = getCell():getGridSquare(x, y, z)
    if not square then return end

    local wObjs = square:getWorldObjects()
    for i = 0, wObjs:size() - 1 do
        local wObj = wObjs:get(i)
        if instanceof(wObj, "IsoWorldInventoryObject") then
            local item = wObj:getItem()
            if item and item:getID() == itemID then
                local modData = item:getModData() --[[@as ChargerModData]]
                local currentHour = getGameTime():getWorldAgeHours()
                local lastHour = modData.lastUpdated or currentHour
                local timePassed = currentHour - lastHour

                if timePassed > 0 and modData.activated then
                    local chargerInstance = BlobBatteryCharger:newInstance(item)
                    if chargerInstance then
                        chargerInstance:addCharge(timePassed, wObj)
                        chargerInstance:updateModel(wObj)
                        wObj:transmitModData() 
                    end
                end
                
                break
            end
        end
    end
end

---pops a battery out of a charger and into the players shit
---@param playerObj IsoPlayer
---@param args table
BlobChargerServerCommands.popBatteryOnPickup = function(playerObj, args)
    local chargerItemID = args.chargerItemID
    if not playerObj or playerObj:isDead() then return end

    --local chargerItem = playerObj:getInventory():getItemById(chargerItemID)
    local chargerItem = playerObj:getInventory():getItemWithIDRecursiv(chargerItemID)
    if not chargerItem then return end 

    local chargerInstance = BlobBatteryCharger:newInstance(chargerItem)
    if chargerInstance and chargerInstance.modData.batteryInserted then
        local batteryType = chargerInstance.modData.batteryType 
        local batteryDelta = chargerInstance.modData.batteryDelta

        if batteryType then
            local batteryItem = instanceItem(batteryType)
            if batteryItem then
                batteryItem:setCurrentUsesFloat(batteryDelta)
                playerObj:getInventory():AddItem(batteryItem)
                sendAddItemToContainer(playerObj:getInventory(), batteryItem)
            end
        end

        chargerInstance:removeBattery()
        
        local chargerDef = BlobChargerMod.Registry[chargerItem:getFullType()]
        if chargerDef then
            chargerItem:setWorldStaticModel(chargerDef.emptyModel)
            chargerItem:setWorldZRotation(chargerItem:getWorldZRotation() + 360)
        end

        syncItemFields(playerObj, chargerItem) 
    end
end

local function onClientCommand(module, command, playerObj, args)
    if module == "BlobCharger" and BlobChargerServerCommands[command] then
        BlobChargerServerCommands[command](playerObj, args)
    end
end

Events.OnClientCommand.Add(onClientCommand)
