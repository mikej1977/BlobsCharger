require("BlobCharger_BatteryCharger")

BlobBatteryCharger:newType({
    chargerItem = "blobsBob.TestCharger",
    acceptBatteryItems = { 
        ["blobsBob.TestBattery"] = { chargeRate = 0.5 },
        ["blobsBob.FastBattery"] = { chargeRate = 1 },
        ["blobsBob.BigAssBattery"] = { chargeRate = 0.25 }
    },
    emptyModel = "blobsBob.blobTestCharger",
    chargingModel = "blobsBob.blobTestCharger_Charging",
    fullModel = "blobsBob.blobTestCharger_Full",
}):register()
