-- BlobCharger_PickupListener.lua
-- put the battery in the player inventory

if isServer() then return end

local function onObjectAboutToBeRemoved(isoObject)
    if not isoObject then return end
    
    local item = nil
    if instanceof(isoObject, "IsoWorldInventoryObject") then
        item = isoObject:getItem()
    end
    
    if item and BlobChargerMod.Registry[item:getFullType()] then
        local modData = item:getModData() --[[@as ChargerModData]]
        
        if modData and modData.batteryInserted then
            if isClient() then
                sendClientCommand("BlobCharger", "popBatteryOnPickup", {
                    chargerItemID = item:getID()
                })
            else
                local playerObj = getPlayer()
                local batteryType = modData.batteryType
                local batteryDelta = modData.batteryDelta
                
                if playerObj and batteryType then
                    local batteryItem = instanceItem(batteryType)
                    if batteryItem then
                        batteryItem:setCurrentUsesFloat(batteryDelta)
                        playerObj:getInventory():AddItem(batteryItem)
                    end
                end
                
                modData.batteryInserted = false
                modData.batteryType = nil
                modData.batteryDelta = 0.0
                modData.activated = false
                
                local chargerDef = BlobChargerMod.Registry[item:getFullType()]
                if chargerDef then
                    item:setWorldStaticModel(chargerDef.emptyModel)
                end
            end
        end
    end
end

Events.OnObjectAboutToBeRemoved.Add(onObjectAboutToBeRemoved)
