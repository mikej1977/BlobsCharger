-- blobsBob_InsertBatteryAction.lua
-- timed actions for inserting a battery
-- this code will work correctly at all times in the manner I expect

require "TimedActions/ISBaseTimedAction"
require "BlobCharger_BatteryCharger"

---@class BlobInsertBatteryAction : ISBaseTimedAction
BlobInsertBatteryAction = ISBaseTimedAction:derive("BlobInsertBatteryAction")

function BlobInsertBatteryAction:new(character, chargerObj, chargerItem, battery, chargerClass)
    local o = {}
    setmetatable(o, self)
    self.__index = self
    o.character = character
    o.chargerObj = chargerObj
    o.chargerItem = chargerItem
    o.battery = battery
    --o.chargerClass = chargerClass
    o.stopOnWalk = true
    o.stopOnRun = true
    o.maxTime = o:getDuration()
    return o
end

function BlobInsertBatteryAction:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    return 50
end

function BlobInsertBatteryAction:isValid()
    local chargerItem = (self.chargerObj and self.chargerObj:getItem()) or self.chargerItem
    if not chargerItem or chargerItem:getModData().batteryInserted then return false end

    if isClient() then
        if self.battery == nil then return false end
        return self.character:getInventory():containsID(self.battery:getID())
    else
        return self.character:getInventory():contains(self.battery)
    end
end

function BlobInsertBatteryAction:update()
    if self.chargerObj then self.character:faceThisObject(self.chargerObj) end
end

function BlobInsertBatteryAction:start()
    if isClient() and self.battery then
        self.battery = self.character:getInventory():getItemWithIDRecursiv(self.battery:getID())
        --self.battery = self.character:getInventory():getItemById(self.battery:getID())
    end
    self:setActionAnim("Loot")
    self.character:SetVariable("LootPosition", "Mid")
end

function BlobInsertBatteryAction:stop() 
    ISBaseTimedAction.stop(self) 
end

function BlobInsertBatteryAction:perform()
    ISBaseTimedAction.perform(self) 
end

function BlobInsertBatteryAction:complete()
    local targetChargerItem = (self.chargerObj and self.chargerObj:getItem()) or self.chargerItem
    if not targetChargerItem then return false end
    
    local chargerInstance = BlobBatteryCharger:newInstance(targetChargerItem)
    if chargerInstance then
        chargerInstance:insertBattery(self.battery)
        
        if self.chargerObj then
            chargerInstance:updateModel(self.chargerObj)
            self.chargerObj:swapItem(targetChargerItem)
        end
    end
    
    self.character:getInventory():Remove(self.battery)
    sendRemoveItemFromContainer(self.character:getInventory(), self.battery)
    
    triggerEvent("OnContainerUpdate")
    return true
end
