-- blobsBob_InventoryContextMenu.lua

BlobChargerMod = BlobChargerMod or {}
BlobChargerMod.Registry = BlobChargerMod.Registry or {}

local function insertBattery(playerObj, chargerObj, chargerItem, batteryItem)
    local chargerSquare = (chargerObj and chargerObj:getSquare()) or (chargerItem:getWorldItem() and chargerItem:getWorldItem():getSquare())
                   
    if not chargerSquare and chargerItem:getContainer() and chargerItem:getContainer():getParent() then
        chargerSquare = chargerItem:getContainer():getParent():getSquare()
    end
        
    if chargerSquare and luautils.walkAdj(playerObj, chargerSquare) then
        local playerInv = playerObj:getInventory()
        if batteryItem:getContainer() ~= playerInv then
            ISTimedActionQueue.add(ISInventoryTransferAction:new(playerObj, batteryItem, batteryItem:getContainer(), playerInv))
        end
        ISTimedActionQueue.add(BlobInsertBatteryAction:new(playerObj, chargerObj, chargerItem, batteryItem))
    end
end

local function removeBattery(playerObj, chargerObj, chargerItem)
    local chargerSquare = (chargerObj and chargerObj:getSquare()) or (chargerItem:getWorldItem() and chargerItem:getWorldItem():getSquare())
                   
    if not chargerSquare and chargerItem:getContainer() and chargerItem:getContainer():getParent() then
        chargerSquare = chargerItem:getContainer():getParent():getSquare()
    end
        
    if chargerSquare and luautils.walkAdj(playerObj, chargerSquare) then
        ISTimedActionQueue.add(BlobRemoveBatteryAction:new(playerObj, chargerObj, chargerItem))
    end
end

local function getBatteriesRecursive(container, acceptItems, results)
    if not container then return end
    local items = container:getItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if acceptItems[item:getFullType()] then
            table.insert(results, item)
        elseif instanceof(item, "InventoryContainer") and item:getInventory() then
            -- itza container, run it again
            getBatteriesRecursive(item:getInventory(), acceptItems, results)
        end
    end
end

-- get all world items around the player
local function getNearbyWorldItems(playerObj)
    local worldItems = {}
    local cell = getCell()
    local px, py, pz = math.floor(playerObj:getX()), math.floor(playerObj:getY()), math.floor(playerObj:getZ())
    
    for dx = -1, 1 do
        for dy = -1, 1 do
            local sq = cell:getGridSquare(px + dx, py + dy, pz)
            if sq then
                local wObjs = sq:getWorldObjects()
                for i = 0, wObjs:size() - 1 do
                    local wObj = wObjs:get(i)
                    if instanceof(wObj, "IsoWorldInventoryObject") and wObj:getItem() then
                        table.insert(worldItems, { obj = wObj, item = wObj:getItem() })
                    end
                end
            end
        end
    end
    return worldItems
end

local function blobsBob_invContextMenu(playerNum, context, items)
    local playerObj = getSpecificPlayer(playerNum)
    if not playerObj or playerObj:isDead() or not items or #items == 0 then return end

    local v = items[1]
    local item = not instanceof(v, "InventoryItem") and v.items[1] or v
    if not item then return end

    local fullType = item:getFullType()
    local container = item:getContainer()
    local inPlayerInv = container and container:isInCharacterInventory(playerObj)
    local isChargerDef = BlobChargerMod.Registry[fullType]
    local modData = item:getModData()

    -- clicked a charger in the world / loot window
    if isChargerDef and not inPlayerInv then
        
        if not modData.batteryInserted then
            local batteries = {}
            getBatteriesRecursive(playerObj:getInventory(), isChargerDef.acceptBatteryItems, batteries)

            for _, wData in ipairs(getNearbyWorldItems(playerObj)) do
                if isChargerDef.acceptBatteryItems[wData.item:getFullType()] then
                    table.insert(batteries, wData.item)
                end
            end

            if #batteries > 0 then
                local subMenu = context:getNew(context)
                
                context:addSubMenu(context:addOption(getText("ContextMenu_BlobsCharger_InsertBattery")), subMenu)
                local chargerWorldObj = item:getWorldItem()

                for _, bat in ipairs(batteries) do
                    local bName = bat:getName() .. " (" .. math.floor(bat:getCurrentUsesFloat() * 100) .. "%)"
                    subMenu:addOption(bName, playerObj, insertBattery, chargerWorldObj, item, bat).iconTexture = bat:getTexture()
                end
            end
            
        else
            local guessTheDelta = modData.batteryDelta or 0.0
            local currentHour = getGameTime():getWorldAgeHours()
            local lastHour = modData.lastUpdated or currentHour
            local timePassed = currentHour - lastHour

            if timePassed > 0 and modData.activated and modData.batteryType then
                local batteryStats = isChargerDef.acceptBatteryItems[modData.batteryType]
                local activeChargeRate = (batteryStats and batteryStats.chargeRate) or 0.0
                guessTheDelta = math.min(1.0, guessTheDelta + (activeChargeRate * timePassed))
            end

            local batteryCharge = math.floor(guessTheDelta * 100)
            local chargerWorldObj = item:getWorldItem()
            
            local removeText = getText("ContextMenu_BlobsCharger_RemoveBattery") .. " (" .. batteryCharge .. "%)"
            local removeOpt = context:addOption(removeText, playerObj, removeBattery, chargerWorldObj, item)
            removeOpt.iconTexture = item:getTexture()
        end
        return
    end

    local batteryChargerDef = nil
    for _, chargerDef in pairs(BlobChargerMod.Registry) do
        if chargerDef.acceptBatteryItems[fullType] then batteryChargerDef = chargerDef; break end
    end

    if batteryChargerDef then
        local validChargers = {}
        for _, worldItem in ipairs(getNearbyWorldItems(playerObj)) do
            local chargerDef = BlobChargerMod.Registry[worldItem.item:getFullType()]
            if chargerDef and chargerDef.acceptBatteryItems[fullType] and not worldItem.item:getModData().batteryInserted then
                table.insert(validChargers, { item = worldItem.item, obj = worldItem.obj, def = chargerDef })
            end
        end

        if #validChargers > 0 then
            local subMenu = context:getNew(context)
            
            context:addSubMenu(context:addOption(getText("ContextMenu_BlobsCharger_InsertBattery")), subMenu)

            for _, charger in ipairs(validChargers) do
                subMenu:addOption(charger.item:getName(), playerObj, insertBattery, charger.obj, charger.item, item).iconTexture = charger.item:getTexture()
            end
        end
    end
end

Events.OnFillInventoryObjectContextMenu.Add(blobsBob_invContextMenu)
