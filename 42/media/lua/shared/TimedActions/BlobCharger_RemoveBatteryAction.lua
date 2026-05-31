-- blobsBob_RemoveBatteryAction.lua
-- timed actions for removing a battery
-- this code will work correctly at all times in the manner I expect

 
require "TimedActions/ISBaseTimedAction"
require "BlobCharger_BatteryCharger"

---@class BlobRemoveBatteryAction : ISBaseTimedAction
BlobRemoveBatteryAction = ISBaseTimedAction:derive("BlobRemoveBatteryAction")

function BlobRemoveBatteryAction:new(character, chargerObj, chargerItem, chargerClass)
    local o = {}
    setmetatable(o, self)
    self.__index = self
    o.character = character
    o.chargerObj = chargerObj
    o.chargerItem = chargerItem
    o.stopOnWalk = true
    o.stopOnRun = true
    
    local targetItem = (chargerObj and chargerObj:getItem()) or chargerItem
    if targetItem then
        local md = targetItem:getModData() --[[@as ChargerModData]]
        o.batteryType = md.batteryType
        o.batteryDelta = md.batteryDelta or 0.0
    end
    
    o.maxTime = o:getDuration()
    return o
end

function BlobRemoveBatteryAction:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    return 50
end

function BlobRemoveBatteryAction:isValid()
    local chargerItem = (self.chargerObj and self.chargerObj:getItem()) or self.chargerItem
    if not chargerItem then return false end
    return chargerItem:getModData().batteryInserted == true and not self.character:hasFullInventory()
end

function BlobRemoveBatteryAction:update()
    if self.chargerObj then self.character:faceThisObject(self.chargerObj) end
end

function BlobRemoveBatteryAction:start()
    self:setActionAnim("Loot")
    self.character:SetVariable("LootPosition", "Mid")
end

function BlobRemoveBatteryAction:stop()
    ISBaseTimedAction.stop(self)
end

function BlobRemoveBatteryAction:perform()
    ISBaseTimedAction.perform(self)
end

function BlobRemoveBatteryAction:complete()
    local targetChargerItem = (self.chargerObj and self.chargerObj:getItem()) or self.chargerItem
    if not targetChargerItem then return false end
    
    local chargerInstance = BlobBatteryCharger:newInstance(targetChargerItem)
    if chargerInstance then
        chargerInstance:removeBattery()
        
        if self.chargerObj then
            chargerInstance:updateModel(self.chargerObj)
            self.chargerObj:swapItem(targetChargerItem)
        end
    end
    
    if self.batteryType then
        local batteryItem = instanceItem(self.batteryType)
        if batteryItem then
            batteryItem:setCurrentUsesFloat(self.batteryDelta)
            self.character:getInventory():AddItem(batteryItem)
            sendAddItemToContainer(self.character:getInventory(), batteryItem)
        end
    end
    
    triggerEvent("OnContainerUpdate")
    return true
end
