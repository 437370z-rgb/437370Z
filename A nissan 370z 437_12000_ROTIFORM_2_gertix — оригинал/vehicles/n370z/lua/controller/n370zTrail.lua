local M = {}

local refNodeName = "rb2"
local refCid = nil

local offX, offY, offZ = 0.0, -2.4, 0.5
local centerX = 0.0
local step, life = 0.25, 4.0

local r, g, b = 0, 180, 255
local bright = 6.0

-- Ореол
local oreol = 1.0
local oreolRadiusMul = 2.5
local oreolAlphaMul  = 0.25

local acc = 0
local hz = 30

local function idL() return obj:getId() * 2 end
local function idR() return obj:getId() * 2 + 1 end

local function clamp255(x)
  x = tonumber(x) or 0
  if x < 0 then return 0 end
  if x > 255 then return 255 end
  return math.floor(x + 0.5)
end

local function clearTrails()
  obj:queueGameEngineLua(string.format("extensions.n370zTrail.clear(%d)", idL()))
  obj:queueGameEngineLua(string.format("extensions.n370zTrail.clear(%d)", idR()))
end

local function sendConfig()
  local rr, gg, bb = clamp255(r), clamp255(g), clamp255(b)

  local cmdL = string.format(
    "extensions.n370zTrail.configure(%d,{step=%g,life=%g,r=%d,g=%d,b=%d,bright=%g,oreol=%g,oreolRadiusMul=%g,oreolAlphaMul=%g})",
    idL(), step, life, rr, gg, bb, bright, oreol, oreolRadiusMul, oreolAlphaMul
  )
  local cmdR = string.format(
    "extensions.n370zTrail.configure(%d,{step=%g,life=%g,r=%d,g=%d,b=%d,bright=%g,oreol=%g,oreolRadiusMul=%g,oreolAlphaMul=%g})",
    idR(), step, life, rr, gg, bb, bright, oreol, oreolRadiusMul, oreolAlphaMul
  )

  obj:queueGameEngineLua(cmdL)
  obj:queueGameEngineLua(cmdR)
end

local function init(jbeamData)
  obj:queueGameEngineLua("extensions.load('n370zTrail')")

  if jbeamData then
    refNodeName = jbeamData.refNode or refNodeName
    offX = tonumber(jbeamData.offX) or offX
    offY = tonumber(jbeamData.offY) or offY
    offZ = tonumber(jbeamData.offZ) or offZ
    centerX = tonumber(jbeamData.centerX) or centerX
    step = tonumber(jbeamData.step) or step
    life = tonumber(jbeamData.life) or life
    r = tonumber(jbeamData.r) or r
    g = tonumber(jbeamData.g) or g
    b = tonumber(jbeamData.b) or b
    bright = tonumber(jbeamData.bright) or bright

    -- новое имя + фолбек на старое emissive
    oreol = tonumber(jbeamData.oreol or jbeamData.emissive) or oreol
    oreolRadiusMul = tonumber(jbeamData.oreolRadiusMul) or oreolRadiusMul
    oreolAlphaMul  = tonumber(jbeamData.oreolAlphaMul)  or oreolAlphaMul
  end

  local n = v.data.nodes[refNodeName]
  if n and n.cid then refCid = n.cid end

  clearTrails()
  sendConfig()
end

local function reset()
  clearTrails()
  sendConfig()
end

local function updateGFX(dt)
  acc = acc + dt
  if acc < (1 / hz) then return end
  acc = 0

  local base = obj:getPosition()
  if refCid then base = obj:getNodePosition(refCid) end

  local fwd = obj:getDirectionVector()
  local up  = obj:getDirectionVectorUp()
  local right = fwd:cross(up)
  right:normalize()

  local common = base + fwd * offY + up * offZ + right * centerX
  local pL = common + right * offX
  local pR = common - right * offX

  obj:queueGameEngineLua(string.format(
    "extensions.n370zTrail.pushPoint(%d,%.6f,%.6f,%.6f)",
    idL(), pL.x, pL.y, pL.z
  ))
  obj:queueGameEngineLua(string.format(
    "extensions.n370zTrail.pushPoint(%d,%.6f,%.6f,%.6f)",
    idR(), pR.x, pR.y, pR.z
  ))
end

M.init = init
M.reset = reset
M.updateGFX = updateGFX

return M