-- blobsBob_WorldObjectContextMenu.lua

BlobChargerMod = BlobChargerMod or {}
BlobChargerMod.Registry = BlobChargerMod.Registry or {}

local function insertBattery(playerObj, chargerObj, chargerItem, batteryItem)
    local square = chargerObj:getSquare()
    if square and luautils.walkAdj(playerObj, square) then
        local playerInv = playerObj:getInventory()
        if batteryItem:getContainer() ~= playerInv then
            ISTimedActionQueue.add(ISInventoryTransferAction:new(playerObj, batteryItem, batteryItem:getContainer(), playerInv))
        end
        ISTimedActionQueue.add(BlobInsertBatteryAction:new(playerObj, chargerObj, chargerItem, batteryItem))
    end
end

local function removeBattery(playerObj, chargerObj, chargerItem)
    local square = chargerObj:getSquare()
    if square and luautils.walkAdj(playerObj, square) then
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
            getBatteriesRecursive(item:getInventory(), acceptItems, results)
        end
    end
end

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

---@param playerNum integer
---@param context ISContextMenu
---@param wObjs IsoObject[]
---@param test any
local function blobsBob_wObjContextMenu(playerNum, context, wObjs, test)
    local playerObj = getSpecificPlayer(playerNum)
    if not wObjs or #wObjs == 0 then return end
    
    local clickedSquare = wObjs[1]:getSquare()
    if not clickedSquare then return end
    
    local chargersOnSquare = {}
    local cell = getCell()
    local cx, cy, cz = clickedSquare:getX(), clickedSquare:getY(), clickedSquare:getZ()
    
    for dx = -1, 1 do
        for dy = -1, 1 do
            local wSquare = cell:getGridSquare(cx + dx, cy + dy, cz)
            if wSquare then
                local objs = wSquare:getWorldObjects()
                for i = 0, objs:size() - 1 do
                    local obj = objs:get(i)
                    if instanceof(obj, "IsoWorldInventoryObject") then
                        local item = obj:getItem()
                        if item then
                            local chargerDef = BlobChargerMod.Registry[item:getFullType()]
                            if chargerDef then
                                table.insert(chargersOnSquare, {
                                    obj = obj,
                                    item = item,
                                    class = chargerDef
                                })
                            end
                        end
                    end
                end
            end
        end
    end

    if #chargersOnSquare == 0 then return end

    for index, chargerData in ipairs(chargersOnSquare) do
        local chargerObj = chargerData.obj
        local chargerItem = chargerData.item
        local chargerClass = chargerData.class
        local modData = chargerItem:getModData() --[[@as ChargerModData]]
        
        local menuLabelModifier = ""
        if #chargersOnSquare > 1 then
            menuLabelModifier = " (" .. getText("ContextMenu_BlobsCharger_Charger") .. " #" .. index .. ")"
        end

        local currentHour = getGameTime():getWorldAgeHours()
        local lastHour = modData.lastUpdated or currentHour
        local timePassed = currentHour - lastHour

        if timePassed > 0 and modData.activated and chargerObj then
            sendClientCommand("BlobCharger", "requestUpdate", {
                x = chargerObj:getX(),
                y = chargerObj:getY(),
                z = chargerObj:getZ(),
                itemID = chargerItem:getID()
            })
        end

        local playerInv = playerObj:getInventory()
        local predictedDelta = modData.batteryDelta or 0.0

        if timePassed > 0 and modData.activated and modData.batteryType then
            local batteryStats = chargerClass.acceptBatteryItems[modData.batteryType]
            local activeChargeRate = (batteryStats and batteryStats.chargeRate) or 0.0
            
            predictedDelta = math.min(1.0, predictedDelta + (activeChargeRate * timePassed))
        end

        if not modData.batteryInserted then
            ---@type InventoryItem[]
            local batteries = {}
            
            getBatteriesRecursive(playerInv, chargerClass.acceptBatteryItems, batteries)
            
            for _, wData in ipairs(getNearbyWorldItems(playerObj)) do
                if chargerClass.acceptBatteryItems[wData.item:getFullType()] then
                    table.insert(batteries, wData.item)
                end
            end

            if #batteries > 0 then
                local insertOpt
                local chargerSquare = chargerObj:getSquare()
                if chargerSquare and (chargerSquare:haveElectricity() or chargerSquare:hasGridPower()) then
                    insertOpt = context:addOption(getText("ContextMenu_BlobsCharger_InsertBattery") .. menuLabelModifier)
                else
                    insertOpt = context:addOption(getText("ContextMenu_BlobsCharger_InsertBattery") .. " " .. getText("ContextMenu_BlobsCharger_NoPower") .. menuLabelModifier)
                end
                
                insertOpt.iconTexture = chargerItem:getTexture()
                local subMenu = context:getNew(context)
                context:addSubMenu(insertOpt, subMenu)
                
                for _, battery in ipairs(batteries) do
                    local batteryName = battery:getName().." ("..math.floor(battery:getCurrentUsesFloat() * 100).."%)"
                    
                    local subOption = subMenu:addOption(batteryName, playerObj, insertBattery, chargerObj, chargerItem, battery)
                    subOption.iconTexture = battery:getTexture()
                end
            else
                local opt = context:addOption(getText("ContextMenu_BlobsCharger_NoBatteries") .. menuLabelModifier)
                opt.notAvailable = true
                opt.iconTexture = chargerItem:getTexture()
            end
        else
            local batteryCharge = math.floor(predictedDelta * 100)
            
            local removeOpt = context:addOption(getText("ContextMenu_BlobsCharger_RemoveBattery") .. " ("..batteryCharge.."%)" .. menuLabelModifier, playerObj, removeBattery, chargerObj, chargerItem)
            removeOpt.iconTexture = chargerItem:getTexture()

            local square = chargerObj:getSquare()
            if square and not (square:haveElectricity() or square:hasGridPower()) then
                local noPowerWarn = context:addOption(getText("ContextMenu_BlobsCharger_NoPowerNotCharging") .. menuLabelModifier)
                noPowerWarn.notAvailable = true
            end
        end
    end
    return
end

Events.OnFillWorldObjectContextMenu.Add(blobsBob_wObjContextMenu)
