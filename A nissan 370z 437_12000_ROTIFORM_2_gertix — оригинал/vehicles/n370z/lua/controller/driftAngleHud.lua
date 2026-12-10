local M = {}

local DRIFT_START_ANGLE = 5
local COOLDOWN_SECONDS = 10
local POINT_SCALE = 100
local MIN_SPEED = 2
-- Higher update rate so HUD motion matches in-game FPS much better.
local SEND_RATE = 60

local angle = 0
local absAngle = 0
local avgAngle = 0
local avgSum = 0
local avgCount = 0
local rawPoints = 0
local activeTime = 0
local cooldown = 0
local baseMult = 1
local phase = 'idle'
local sendAccum = 0

local function rnd(x, n)
  if not x then return 0 end
  local p = 10 ^ (n or 0)
  return math.floor(x * p + 0.5) / p
end

local function timeForLevel(lvl)
  if lvl <= 1 then return 0 end
  if lvl <= 5 then return (lvl - 1) * 5 end
  if lvl <= 100 then return lvl * lvl - 4 * lvl + 15 end
  return 9615 + (lvl - 100) * 195
end

local function multForTime(t)
  if t <= 0 then return 1 end
  if t <= 20 then return math.min(math.floor(t / 5) + 1, 5) end
  if t <= 9615 then
    local m = math.floor(2 + math.sqrt(t - 11))
    return math.max(5, math.min(m, 100))
  end
  return 100 + math.floor((t - 9615) / 195)
end

local function effectiveMult(base)
  local bonus = math.floor((base - 1) / 5) * 0.05
  return base * (1 + bonus)
end

local function getAngle()
  local vel = obj:getVelocity()
  local speed = math.sqrt(vel.x * vel.x + vel.y * vel.y + vel.z * vel.z)
  if speed < MIN_SPEED then return 0 end

  local fwd = obj:getDirectionVector()
  local right = obj:getDirectionVectorRight()

  local fwdComp = vel.x * fwd.x + vel.y * fwd.y + vel.z * fwd.z
  local rightComp = vel.x * right.x + vel.y * right.y + vel.z * right.z

  return math.deg(math.atan2(rightComp, fwdComp))
end

local function resetCombo()
  rawPoints = 0
  activeTime = 0
  cooldown = 0
  baseMult = 1
  avgSum = 0
  avgCount = 0
  avgAngle = 0
  phase = 'idle'
end

local function send(data)
  local ok, str = pcall(serialize, data)
  if ok and str then
    -- Send directly to UI to avoid dependency on a GE extension load order.
    obj:queueGameEngineLua('guihooks.trigger("DriftAngleHud", ' .. str .. ')')
  end
end

function M.init()
  resetCombo()
end

function M.reset()
  resetCombo()
end

function M.update(dt)
  angle = getAngle()
  absAngle = math.abs(angle)
  local above = absAngle > DRIFT_START_ANGLE

  if above then
    if phase == 'idle' then
      rawPoints = 0
      activeTime = 0
      avgSum = 0
      avgCount = 0
    end

    cooldown = 0
    phase = 'drifting'

    activeTime = activeTime + dt
    rawPoints = rawPoints + absAngle * dt * POINT_SCALE
    avgSum = avgSum + angle
    avgCount = avgCount + 1
    avgAngle = avgSum / avgCount
    baseMult = multForTime(activeTime)
  elseif phase == 'drifting' then
    phase = 'cooldown'
    cooldown = 0
  end

  if phase == 'cooldown' then
    cooldown = cooldown + dt

    if absAngle > 0.5 then
      avgSum = avgSum + angle
      avgCount = avgCount + 1
      avgAngle = avgSum / avgCount
    end

    if cooldown >= COOLDOWN_SECONDS then
      local em = effectiveMult(baseMult)
      local bon = math.floor((baseMult - 1) / 5) * 5
      local fs = math.floor(rawPoints * em)

      send({
        type = 'final',
        angle = rnd(angle, 2),
        absAngle = rnd(absAngle, 2),
        finalRawPoints = rawPoints,
        finalBaseMult = baseMult,
        finalEffMult = rnd(em, 2),
        finalBonus = bon,
        finalScore = fs
      })

      resetCombo()
    end
  end

  sendAccum = sendAccum + dt
  local interval = (phase == 'idle') and 0.2 or (1 / SEND_RATE)
  if sendAccum >= interval then
    sendAccum = 0

    if phase ~= 'idle' then
      local em = effectiveMult(baseMult)
      local bon = math.floor((baseMult - 1) / 5) * 5
      local nxt = math.max(0, timeForLevel(baseMult + 1) - activeTime)
      local remaining = math.max(0, COOLDOWN_SECONDS - cooldown)

      send({
        type = 'update',
        angle = rnd(angle, 2),
        absAngle = rnd(absAngle, 2),
        avgAngle = rnd(avgAngle, 2),
        phase = phase,
        cooldownRemaining = rnd(remaining, 2),
        rawPoints = rawPoints,
        baseMult = baseMult,
        effMult = rnd(em, 2),
        bonus = bon,
        nextIn = rnd(nxt, 2),
        activeTime = rnd(activeTime, 2)
      })
    else
      send({
        type = 'idle',
        angle = rnd(angle, 2),
        absAngle = rnd(absAngle, 2)
      })
    end
  end
end

return M