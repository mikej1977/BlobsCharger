if isServer() then return end

BlobChargerClientCommands = BlobChargerClientCommands or {}

---@param args table
BlobChargerClientCommands.playChargeSound = function(args)
    -- in case we want a sound for the charget on MP
end

local function onServerCommand(module, command, args)
    if module == "BlobCharger" and BlobChargerClientCommands[command] then
        BlobChargerClientCommands[command](args)
    end
end

Events.OnServerCommand.Add(onServerCommand)
