-- blobsBob_BatteryCharger.lua
-- create a global battery charger object and registry
-- this code will work correctly at all times in the manner I expect

---@class BlobChargerMod
---@field Registry table<string, BlobBatteryCharger>
BlobChargerMod = BlobChargerMod or {}
BlobChargerMod.Registry = BlobChargerMod.Registry or {}

---@class ChargerModData
---@field isBatteryCharger boolean
---@field batteryInserted boolean
---@field batteryType string|nil
---@field addDeltaPerHour number
---@field activated boolean
---@field batteryDelta number|nil
---@field lastUpdated number|nil

---@class BlobBatteryCharger
---@field chargerItem string
---@field acceptBatteryItems table<string, table>
---@field emptyModel string
---@field chargingModel string
---@field fullModel string
---@field item InventoryItem
---@field modData ChargerModData
BlobBatteryCharger = {}
BlobBatteryCharger.__index = BlobBatteryCharger

-- hooked from the items oncreate function
---@param item InventoryItem
function BlobBatteryCharger.onCreateCharger(item)
    local md = item:getModData() --[[@as ChargerModData]]
    md.isBatteryCharger = true
    md.batteryInserted = false
    md.batteryType = nil
    md.addDeltaPerHour = 0.0
    md.activated = false 
end

---@class BatteryChargerParams
---@field chargerItem string
---@field acceptBatteryItems table
---@field emptyModel string
---@field chargingModel string
---@field fullModel string

---@param params BatteryChargerParams
---@return BlobBatteryCharger
function BlobBatteryCharger:newType(params)
    local o = {}
    setmetatable(o, self)
    self.__index = self
    o.chargerItem = params.chargerItem
    o.emptyModel = params.emptyModel
    o.chargingModel = params.chargingModel
    o.fullModel = params.fullModel
    o.acceptBatteryItems = params.acceptBatteryItems or {}
    
    return o
end

function BlobBatteryCharger:register()
    if self.chargerItem then
        BlobChargerMod.Registry[self.chargerItem] = self -- save object in the registry so we know about it ALL THE TIME
    end
end

-- create an item instance for charger
---@param item InventoryItem
---@return BlobBatteryCharger|nil
function BlobBatteryCharger:newInstance(item)
    local typeDef = BlobChargerMod.Registry[item:getFullType()]
    if not typeDef then return nil end
    local o = {}
    for k, v in pairs(typeDef) do o[k] = v end
    setmetatable(o, BlobBatteryCharger)
    o.item = item
    o.modData = item:getModData() --[[@as ChargerModData]]
    return o
end

-- is there a battery in this thing?
---@return boolean
function BlobBatteryCharger:hasBattery()
    return self.modData.batteryInserted == true
end

-- Can we insert this battery into this charger
---@param batteryItem InventoryItem
---@return boolean
function BlobBatteryCharger:isValidBatteryInsert(batteryItem)
    if self:hasBattery() then return false end
    local fullType = batteryItem:getFullType()
    return self.acceptBatteryItems[fullType] ~= nil
end

-- can we remove the battery from this charger
---@return boolean
function BlobBatteryCharger:isValidBatteryRemove()
    return self:hasBattery()
end

-- insert a battery, update charger mod data and activate it
---@param batteryItem InventoryItem
function BlobBatteryCharger:insertBattery(batteryItem)
    if not batteryItem then return end
    local md = self.modData
    md.batteryInserted = true
    md.batteryType = batteryItem:getFullType()
    md.batteryDelta = batteryItem:getCurrentUsesFloat()
    md.activated = true
    md.lastUpdated = getGameTime():getWorldAgeHours()

    local wObj = self.item:getWorldItem()
    if wObj then
        if not isClient() then
            local serverData = ModData.getOrCreate("BlobChargerGlobalRegistry")
            if serverData and serverData.locations then
                local itemID = tostring(self.item:getID())
                serverData.locations[itemID] = {
                    x = wObj:getX(),
                    y = wObj:getY(),
                    z = wObj:getZ()
                }
                -- print("[BlobCharger] battery added, adding item ID " .. itemID .. " to global data.")
            end
        else
            sendClientCommand("BlobCharger", "insertBattery", {
                x = wObj:getX(),
                y = wObj:getY(),
                z = wObj:getZ(),
                itemID = tostring(self.item:getID())
            })
        end
    end
end

-- reset the mod data, return battery info for new battery instance
---@return string|nil batteryType, number|nil batteryDelta
function BlobBatteryCharger:removeBattery()
    local md = self.modData
    local batteryType = md.batteryType
    local batteryDelta = md.batteryDelta
    md.batteryInserted = false
    md.batteryType = nil
    md.batteryDelta = 0.0
    md.activated = false

    if not isClient() then
        local chargerGlobalModData = ModData.getOrCreate("BlobChargerGlobalRegistry")
        if chargerGlobalModData and chargerGlobalModData.locations then
            local itemID = tostring(self.item:getID())
            chargerGlobalModData.locations[itemID] = nil 
            -- print("[BlobCharger] battery removed, removing item ID " .. itemID .. " from global data.")
        end
    else
        sendClientCommand("BlobCharger", "removeBattery", {
            itemID = tostring(self.item:getID())
        })
    end
        
    return batteryType, batteryDelta
end

-- runs when charging and checks if power is still on
---@param elapsedHours number
---@param worldObj IsoObject
function BlobBatteryCharger:addCharge(elapsedHours, worldObj)
    if not self.modData.activated or not self:hasBattery() then return end
    
    if worldObj then
        local square = worldObj:getSquare()
        if not (square and (square:haveElectricity() or square:hasGridPower())) then 
            return 
        end
    end

    local batteryType = self.modData.batteryType
    local batteryStats = self.acceptBatteryItems[batteryType]
    
    local activeChargeRate = batteryStats and batteryStats.chargeRate

    local newDelta = (self.modData.batteryDelta) + (activeChargeRate * elapsedHours)
    if newDelta >= 1.0 then
        newDelta = 1.0
        self.modData.activated = false -- charged, turn the charger off!
    end
    self.modData.batteryDelta = newDelta
    self.modData.lastUpdated = getGameTime():getWorldAgeHours()
end

-- update the model based on battery charge or charger state
---@param worldObj IsoObject
function BlobBatteryCharger:updateModel(worldObj)
    if not worldObj then return end
    
    local modelChanged = false
    local modelToUse = self.emptyModel
    if self:hasBattery() then
        if (self.modData.batteryDelta) >= 1.0 then
            modelToUse = self.fullModel
        else
            modelToUse = self.chargingModel
        end
    end
    
    if modelToUse then        
        local item = worldObj:getItem()
        if item then
            local oldModel = item:getWorldStaticModel()
            if modelToUse ~= oldModel then
                modelChanged = true
                item:setWorldStaticModel(modelToUse)
                item:setWorldZRotation(item:getWorldZRotation() + 360)
            end
        end
        
        if isServer() and modelChanged then
            ---@diagnostic disable-next-line: undefined-global
            worldObj:sendObjectChange(IsoObjectChange.SPRITE)
        end
        
        --[[ local square = worldObj:getSquare()
        if square then
            square:RecalcAllWithNeighbours(true)
        end ]]
    end
end
