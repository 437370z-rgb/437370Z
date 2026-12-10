--[[
  Laser Camera System for BeamNG.drive
  Path: lua/ge/extensions/n370zLaserCamera.lua
]]

local M = {}

local CFG = {
  -- Beam
  laserSpeed = 100,
  laserLength = 2,
  laserColor = ColorF(140 / 255, 0, 255 / 255, 1),
  fireRate = 0.12,

  -- Explosion impulse
  impulseRadius = 5,
  -- Interpreted as velocity kick (m/s) at the blast center.
  impulseStrength = 140,

  -- Explosion visuals
  explosionDuration = 0.5,

  -- Limits
  maxRange = 50000,
  maxLifetime = 800,

  -- Camera
  cameraName = "V.S.E.M_P.I.Z.D.A",
}

local camActive = false
local firing = false
local beams = {}
local explosions = {}
local fireCooldown = 0
local toggleCooldown = 0
local cameraPoseWarned = false
local cameraSnapTries = 0
local runtimeCfg = {
  laserSpeed = CFG.laserSpeed,
  impulseRadius = CFG.impulseRadius,
  impulseStrength = CFG.impulseStrength,
}
local runtimeCfgRefreshTimer = 0

local function getDrawApi()
  return debugdraw or debugDrawer
end

local function hasDebugDraw()
  local api = getDrawApi()
  return api and type(api.drawLine) == "function" and type(api.drawSphere) == "function"
end

local function callDraw(method, ...)
  local api = getDrawApi()
  if not api then
    return false
  end

  local fn = api[method]
  if type(fn) ~= "function" then
    return false
  end

  local ok = pcall(fn, ...)
  if ok then
    return true
  end

  ok = pcall(fn, api, ...)
  return ok
end

local function getPlayerVehicleId()
  if be and type(be.getPlayerVehicleID) == "function" then
    local id = be:getPlayerVehicleID(0)
    if id and id > 0 then
      return id
    end
  end

  if be and type(be.getPlayerVehicle) == "function" then
    local veh = be:getPlayerVehicle(0)
    if veh and type(veh.getID) == "function" then
      local id = veh:getID()
      if id and id > 0 then
        return id
      end
    end
  end

  return nil
end

local function getPlayerVehicleObject()
  if be and type(be.getPlayerVehicle) == "function" then
    local veh = be:getPlayerVehicle(0)
    if veh then
      return veh
    end
  end

  if be and type(be.getObjectByID) == "function" then
    local vehId = getPlayerVehicleId()
    if vehId then
      return be:getObjectByID(vehId)
    end
  end

  return nil
end

local function getVehicleForwardVector(veh)
  if not veh then
    return vec3(0, 1, 0)
  end

  if type(veh.getDirectionVector) == "function" then
    local ok, v = pcall(veh.getDirectionVector, veh)
    if ok and v then
      local dir = vec3(v)
      if dir:length() > 0.0001 then
        return dir:normalized()
      end
    end
  end

  if type(veh.getDirection) == "function" then
    local ok, v = pcall(veh.getDirection, veh)
    if ok and v then
      local dir = vec3(v)
      if dir:length() > 0.0001 then
        return dir:normalized()
      end
    end
  end

  return vec3(0, 1, 0)
end

local function callCoreCameraSetter(functionName, value)
  if not core_camera then
    return false
  end

  local fn = core_camera[functionName]
  if type(fn) ~= "function" then
    return false
  end

  local ok = pcall(fn, 0, value)
  if ok then
    return true
  end

  ok = pcall(fn, value)
  return ok
end

local function callCameraObjectSetter(cam, functionName, value)
  if not cam then
    return false
  end

  local fn = cam[functionName]
  if type(fn) ~= "function" then
    return false
  end

  return pcall(fn, cam, value)
end

local function setFreeCameraPose(pos, dir)
  local setPosOK = callCoreCameraSetter("setPosition", pos) or callCoreCameraSetter("setPos", pos)
  local setDirOK = callCoreCameraSetter("setDirection", dir) or callCoreCameraSetter("setDir", dir)

  if not (setPosOK and setDirOK) and be and type(be.getPlayerCamera) == "function" then
    local cam = be:getPlayerCamera(0)
    setPosOK = setPosOK or callCameraObjectSetter(cam, "setPosition", pos) or callCameraObjectSetter(cam, "setPos", pos)
    setDirOK = setDirOK or callCameraObjectSetter(cam, "setDirection", dir) or callCameraObjectSetter(cam, "setDir", dir)
  end

  return setPosOK or setDirOK
end

local function snapCameraAboveVehicle()
  local veh = getPlayerVehicleObject()
  if not veh or type(veh.getPosition) ~= "function" then
    return false
  end

  local okPos, vehPos = pcall(veh.getPosition, veh)
  if not okPos or not vehPos then
    return false
  end

  local forward = getVehicleForwardVector(veh)
  local camPos = vec3(vehPos) + vec3(0, 0, 3.2)
  local camDir = (forward + vec3(0, 0, -0.15)):normalized()
  return setFreeCameraPose(camPos, camDir)
end

local function parsePositiveNumber(v)
  local n = tonumber(v)
  if n and n > 0 then
    return n
  end
  return nil
end

local function clamp(n, minVal, maxVal)
  if n < minVal then
    return minVal
  end
  if n > maxVal then
    return maxVal
  end
  return n
end

local function refreshRuntimeConfig()
  runtimeCfg.laserSpeed = CFG.laserSpeed
  runtimeCfg.impulseRadius = CFG.impulseRadius
  runtimeCfg.impulseStrength = CFG.impulseStrength

  if not extensions or not extensions.core_vehicle_manager then
    return
  end

  local vehId = getPlayerVehicleId()
  if not vehId then
    return
  end

  local vd = extensions.core_vehicle_manager.getVehicleData(vehId)
  local vars = vd and vd.config and vd.config.vars
  if not vars then
    return
  end

  local speed = parsePositiveNumber(vars.vsemLaserSpeed) or parsePositiveNumber(vars.vsem_laserSpeed) or parsePositiveNumber(vars.laserSpeed) or parsePositiveNumber(vars["$vsemLaserSpeed"]) or parsePositiveNumber(vars["$laserSpeed"])
  local strength = parsePositiveNumber(vars.vsemImpulseStrength) or parsePositiveNumber(vars.vsem_impulseStrength) or parsePositiveNumber(vars.impulseStrength) or parsePositiveNumber(vars["$vsemImpulseStrength"]) or parsePositiveNumber(vars["$impulseStrength"])
  local radius = parsePositiveNumber(vars.vsemImpulseRadius) or parsePositiveNumber(vars.vsem_impulseRadius) or parsePositiveNumber(vars.impulseRadius) or parsePositiveNumber(vars["$vsemImpulseRadius"]) or parsePositiveNumber(vars["$impulseRadius"])

  if speed then
    runtimeCfg.laserSpeed = clamp(speed, 5, 2000)
  end
  if strength then
    runtimeCfg.impulseStrength = clamp(strength, 1, 1000)
  end
  if radius then
    runtimeCfg.impulseRadius = clamp(radius, 0.5, 50)
  end
end

local function getCameraPose()
  if core_camera and type(core_camera.getPosition) == "function" and type(core_camera.getQuat) == "function" then
    local okPos, pos = pcall(core_camera.getPosition, 0)
    if not okPos or not pos then
      okPos, pos = pcall(core_camera.getPosition)
    end

    local okQuat, quat = pcall(core_camera.getQuat, 0)
    if not okQuat or not quat then
      okQuat, quat = pcall(core_camera.getQuat)
    end

    if okPos and okQuat and pos and quat then
      local dir = vec3(quat * vec3(0, 1, 0))
      if dir:length() > 0.0001 then
        return vec3(pos), dir:normalized()
      end
    end
  end

  if be and type(be.getPlayerCamera) == "function" then
    local cam = be:getPlayerCamera(0)
    if cam and type(cam.getPosition) == "function" and type(cam.getDirection) == "function" then
      local pos = vec3(cam:getPosition())
      local dir = vec3(cam:getDirection()):normalized()
      return pos, dir
    end
  end

  return nil, nil
end

-- Compatibility wrapper for camera mode switching across game versions.
local function setCameraMode(modeName)
  if core_camera and type(core_camera.setByName) == "function" then
    core_camera.setByName(0, modeName)
    return true
  end

  if core_camera and type(core_camera.setPlayerCameraMode) == "function" then
    core_camera.setPlayerCameraMode(0, modeName)
    return true
  end

  return false
end

local function enterCamera()
  if not setCameraMode("free") then
    log("E", CFG.cameraName, "Failed to switch camera mode: no supported core_camera function")
    guihooks.trigger("toastrMsg", {
      type = "error",
      title = CFG.cameraName,
      msg = "Could not enable free camera (camera API mismatch)",
    })
    return
  end

  camActive = true
  firing = false
  beams = {}
  explosions = {}
  cameraPoseWarned = false
  cameraSnapTries = 15
  snapCameraAboveVehicle()

  guihooks.trigger("toastrMsg", {
    type = "info",
    title = CFG.cameraName,
    msg = "Camera activated",
  })
end

local function exitCamera()
  camActive = false
  firing = false
  beams = {}
  explosions = {}
  cameraSnapTries = 0

  setCameraMode("orbit")

  guihooks.trigger("toastrMsg", {
    type = "info",
    title = CFG.cameraName,
    msg = "Camera deactivated",
  })
end

function M.toggleCamera()
  if toggleCooldown > 0 then
    return
  end

  toggleCooldown = 0.3
  if camActive then
    exitCamera()
  else
    enterCamera()
  end
end

function M.startFire()
  firing = true
end

function M.stopFire()
  firing = false
end

local function fireBeam()
  if fireCooldown > 0 then
    return
  end
  fireCooldown = CFG.fireRate

  local pos, dir = getCameraPose()
  if not pos or not dir then
    if not cameraPoseWarned then
      cameraPoseWarned = true
      guihooks.trigger("toastrMsg", {
        type = "warning",
        title = CFG.cameraName,
        msg = "Cannot get camera position/direction for laser",
      })
    end
    return
  end
  cameraPoseWarned = false

  beams[#beams + 1] = {
    pos = pos + dir * 1.5,
    dir = dir,
    origin = pos + dir * 1.5,
    t = 0,
  }
end

local function castRayWorld(from, to)
  local dir = to - from
  local dist = dir:length()
  if dist <= 0.0001 then
    return nil, nil
  end
  dir = dir:normalized()

  local hitDist = nil
  if be and type(be.castRay) == "function" then
    local ok, res = pcall(be.castRay, be, from, to)
    if ok and type(res) == "number" and res > 0 then
      hitDist = res
    else
      ok, res = pcall(be.castRay, be, from, dir, dist)
      if ok and type(res) == "number" and res > 0 then
        hitDist = res
      end
    end
  end

  if hitDist and hitDist > 0 and hitDist < dist then
    return hitDist, from + dir * hitDist
  end
  return nil, nil
end

local function castRayVehicles(from, to)
  local dir = to - from
  local dist = dir:length()
  if dist <= 0.0001 then
    return nil, nil, nil
  end
  dir = dir:normalized()

  local bestDist = dist + 1
  local bestPos = nil
  local bestVeh = nil

  local vehList = scenetree.findClassObjects("BeamNGVehicle")
  if not vehList then
    return nil, nil, nil
  end

  for _, name in ipairs(vehList) do
    local v = scenetree.findObject(name)
    if v and type(v.castRay) == "function" then
      local vd = nil

      local ok, res = pcall(v.castRay, v, from, to)
      if ok and type(res) == "number" and res > 0 then
        vd = res
      else
        ok, res = pcall(v.castRay, v, from, dir, dist)
        if ok and type(res) == "number" and res > 0 then
          vd = res
        end
      end

      if vd and vd > 0 and vd < bestDist then
        bestDist = vd
        bestPos = from + dir * vd
        bestVeh = v
      end
    end
  end

  if bestPos then
    return bestDist, bestPos, bestVeh
  end
  return nil, nil, nil
end

local function checkCollision(from, to)
  local wDist, wPos = castRayWorld(from, to)
  local vDist, vPos = castRayVehicles(from, to)

  if wDist and (not vDist or wDist <= vDist) then
    return wPos
  elseif vPos then
    return vPos
  end
  return nil
end

local function applyImpulse(hitPos, activeCfg)
  local classNames = {
    "BeamNGVehicle",
    "PropObject",
    "RigidShape",
    "PhysicsObject",
  }
  local seen = {}
  local affectedCount = 0
  local destroyedCount = 0

  for _, className in ipairs(classNames) do
    local objList = scenetree.findClassObjects(className)
    if objList then
      for _, name in ipairs(objList) do
        if not seen[name] then
          seen[name] = true

          local objRef = scenetree.findObject(name)
          if objRef and type(objRef.getPosition) == "function" then
            local op = vec3(objRef:getPosition())
            local diff = op - hitPos
            local d = diff:length()

            if d < activeCfg.impulseRadius and d > 0.01 then
              local pushDir = diff:normalized()
              local falloff = 1 - (d / activeCfg.impulseRadius)
              local velocityKick = activeCfg.impulseStrength * falloff
              local impulse = pushDir * velocityKick + vec3(0, 0, velocityKick * 0.15)

              local applied = false

              -- GE-side velocity kick (works for many movable sim objects).
              if type(objRef.getVelocity) == "function" and type(objRef.setVelocity) == "function" then
                local okVel, curVel = pcall(objRef.getVelocity, objRef)
                if okVel and curVel then
                  local okSet = pcall(objRef.setVelocity, objRef, vec3(curVel) + impulse)
                  applied = okSet or applied
                end
              end

              if type(objRef.queueLuaCommand) == "function" then
                objRef:queueLuaCommand(string.format([[
                  local impulseVec = vec3(%f, %f, %f)
                  local distanceToBlast = %f
                  local blastRadius = %f

                  if obj and obj.applyClusterVelocityChange then
                    obj:applyClusterVelocityChange(-1, impulseVec)
                  elseif obj and obj.setVelocity and obj.getVelocity then
                    obj:setVelocity(obj:getVelocity() + impulseVec)
                  elseif obj and obj.addAngularVelocity then
                    obj:addAngularVelocity(vec3(impulseVec.y * 0.02, impulseVec.x * 0.02, 0))
                  end

                  -- Close hits are destructive: break structure and try vehicle explosion.
                  if distanceToBlast <= (blastRadius * 0.65) then
                    if beamstate and beamstate.breakAllBreakgroups then
                      beamstate.breakAllBreakgroups()
                    end
                    if fire and fire.explodeVehicle then
                      fire.explodeVehicle()
                    end
                  end
                ]], impulse.x, impulse.y, impulse.z, d, activeCfg.impulseRadius))
                applied = true

                if d <= (activeCfg.impulseRadius * 0.65) then
                  destroyedCount = destroyedCount + 1
                end
              end

              if applied then
                affectedCount = affectedCount + 1
              end
            end
          end
        end
      end
    end
  end

  if affectedCount > 0 then
    log("I", CFG.cameraName, string.format("Blast affected %d object(s), destructive hits: %d", affectedCount, destroyedCount))
  end
end

local function createExplosion(pos, radius)
  explosions[#explosions + 1] = {
    pos = pos,
    radius = radius,
    t = 0,
  }
end

local function drawBeam(b)
  if not hasDebugDraw() then
    return
  end

  local tail = b.pos - b.dir * CFG.laserLength
  local c = CFG.laserColor

  callDraw("drawLine", tail, b.pos, c)
  callDraw("drawSphere", b.pos, 0.08, c)

  local c2 = ColorF(c.r, c.g, c.b, 0.3)
  callDraw("drawLine", tail, tail - b.dir * 0.3, c2)
end

local function drawExplosion(e)
  if not hasDebugDraw() then
    return
  end

  local progress = e.t / CFG.explosionDuration
  local alpha = 1.0 - progress
  local radius = e.radius * progress
  local c = CFG.laserColor
  local p = e.pos

  callDraw("drawSphere", p, radius, ColorF(c.r, c.g, c.b, alpha * 0.2))
  callDraw("drawSphere", p, radius * 0.15, ColorF(1, 1, 1, alpha * 0.9))

  for angle = 0, 330, 30 do
    local rad = math.rad(angle)
    for pitch = -45, 45, 45 do
      local prad = math.rad(pitch)
      local dx = math.cos(rad) * math.cos(prad)
      local dy = math.sin(prad)
      local dz = math.sin(rad) * math.cos(prad)
      local lineEnd = vec3(
        p.x + dx * radius,
        p.y + dy * radius,
        p.z + dz * radius
      )
      callDraw("drawLine", p, lineEnd, ColorF(c.r, c.g, c.b, alpha * 0.5))
    end
  end
end

local function updateBeams(dt, activeCfg)
  for i = #beams, 1, -1 do
    local b = beams[i]
    b.t = b.t + dt

    local prevPos = vec3(b.pos)
    b.pos = prevPos + b.dir * activeCfg.laserSpeed * dt

    local traveled = (b.pos - b.origin):length()
    if b.t > CFG.maxLifetime or traveled > CFG.maxRange then
      table.remove(beams, i)
      goto continueBeam
    end

    local hitPos = checkCollision(prevPos, b.pos)
    if hitPos then
      createExplosion(vec3(hitPos), activeCfg.impulseRadius)
      applyImpulse(vec3(hitPos), activeCfg)
      table.remove(beams, i)
      goto continueBeam
    end

    drawBeam(b)

    ::continueBeam::
  end
end

local function updateExplosions(dt)
  for i = #explosions, 1, -1 do
    local e = explosions[i]
    e.t = e.t + dt

    if e.t >= CFG.explosionDuration then
      table.remove(explosions, i)
      goto continueExplosion
    end

    drawExplosion(e)

    ::continueExplosion::
  end
end

function M.onExtensionLoaded()
  log("I", CFG.cameraName, "Laser Camera System loaded")
end

function M.onUpdate(dtReal, dtSim)
  if toggleCooldown > 0 then
    toggleCooldown = toggleCooldown - dtReal
  end
  if fireCooldown > 0 then
    fireCooldown = fireCooldown - dtReal
  end

  runtimeCfgRefreshTimer = runtimeCfgRefreshTimer - dtReal
  if runtimeCfgRefreshTimer <= 0 then
    refreshRuntimeConfig()
    runtimeCfgRefreshTimer = 0.25
  end
end

function M.onPreRender(dtReal, dtSim, dtRaw)
  if not camActive then
    return
  end

  if cameraSnapTries > 0 then
    if snapCameraAboveVehicle() then
      cameraSnapTries = 0
    else
      cameraSnapTries = cameraSnapTries - 1
    end
  end

  if firing then
    fireBeam()
  end

  updateBeams(dtReal, runtimeCfg)
  updateExplosions(dtReal)

  local drawApi = getDrawApi()
  if hasDebugDraw() and drawApi and type(drawApi.drawScreenText) == "function" then
    callDraw(
      "drawScreenText",
      0.5,
      0.03,
      CFG.cameraName,
      ColorF(140 / 255, 0, 1, 1),
      2.5
    )
    callDraw(
      "drawScreenText",
      0.5,
      0.065,
      "Hold FIRE button to shoot laser",
      ColorF(1, 1, 1, 0.6),
      1.5
    )
  end
end

function M.onClientPostStartMission()
  setCameraMode("orbit")
  camActive = false
  firing = false
  beams = {}
  explosions = {}
  cameraSnapTries = 0
end

function M.onClientEndMission()
  setCameraMode("orbit")
  camActive = false
  firing = false
  beams = {}
  explosions = {}
  cameraSnapTries = 0
end

return M