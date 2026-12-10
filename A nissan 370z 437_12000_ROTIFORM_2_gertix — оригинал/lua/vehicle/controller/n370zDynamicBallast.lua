local M = {}

local enabled = false
local lastSwitch = false

local liftWhenActive = -6.0
local toggleElectrics = "horn"

local aeroID = "activeWing"

local function setLift(value)
  obj:setAerodynamicDragLiftCoef(aeroID, nil, value)
end

function M.init(jbeamData)
  liftWhenActive = tonumber(jbeamData.liftWhenActive) or -6.0
  toggleElectrics = jbeamData.toggleElectrics or "horn"

  -- по умолчанию выключено
  setLift(0.0)
end

function M.reset()
  enabled = false
  lastSwitch = false
  setLift(0.0)
end

function M.updateGFX(dt)
  local sw = (electrics.values[toggleElectrics] or 0) > 0.5

  if sw and not lastSwitch then
    enabled = not enabled

    if enabled then
      setLift(liftWhenActive)
    else
      setLift(0.0)
    end
  end

  lastSwitch = sw
end

return M