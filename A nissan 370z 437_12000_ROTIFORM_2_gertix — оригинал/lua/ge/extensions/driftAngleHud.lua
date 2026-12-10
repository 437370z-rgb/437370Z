local M = {}

-- Receives data from vehicle Lua and forwards it to the UI app.
local function onDriftAngleData(data)
  if not data then
    log('W', 'driftAngleHud', 'Received nil data')
    return
  end

  guihooks.trigger('DriftAngleHud', data)
end

local function onExtensionLoaded()
  log('I', 'driftAngleHud', 'GE extension loaded, bridge active')
end

M.onDriftAngleData = onDriftAngleData
M.onExtensionLoaded = onExtensionLoaded

return M