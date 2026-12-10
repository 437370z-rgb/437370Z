local M = {}

local trails = {}
local simT = 0

local function getTrail(vid)
  local t = trails[vid]
  if not t then
    t = {
      pts = {},
      maxPts = 2048,
      step = 0.25,
      life = 4.0,

      r = 0, g = 180, b = 255, -- 0..255
      bright = 6.0,

      -- Ореол (внешний слой)
      oreol = 1.0,            -- сила (яркость) ореола
      oreolRadiusMul = 2.5,   -- во сколько раз толще ядра
      oreolAlphaMul  = 0.25,  -- прозрачность ореола (от alpha)

      alpha = 0.95,
      radius = 0.10
    }
    trails[vid] = t
  end
  return t
end

function M.configure(vid, cfg)
  local t = getTrail(vid)

  if cfg.step then t.step = tonumber(cfg.step) or t.step end
  if cfg.life then t.life = tonumber(cfg.life) or t.life end
  if cfg.r then t.r = tonumber(cfg.r) or t.r end
  if cfg.g then t.g = tonumber(cfg.g) or t.g end
  if cfg.b then t.b = tonumber(cfg.b) or t.b end
  if cfg.bright then t.bright = tonumber(cfg.bright) or t.bright end

  -- новое имя
  if cfg.oreol then t.oreol = tonumber(cfg.oreol) or t.oreol end
  if cfg.oreolRadiusMul then t.oreolRadiusMul = tonumber(cfg.oreolRadiusMul) or t.oreolRadiusMul end
  if cfg.oreolAlphaMul  then t.oreolAlphaMul  = tonumber(cfg.oreolAlphaMul)  or t.oreolAlphaMul  end

  -- обратная совместимость со старым emissive
  if cfg.emissive and not cfg.oreol then
    t.oreol = tonumber(cfg.emissive) or t.oreol
  end
end

function M.pushPoint(vid, x, y, z)
  local t = getTrail(vid)
  local p = vec3(x, y, z)

  local pts = t.pts
  local n = #pts
  if n == 0 or pts[n].p:distance(p) >= t.step then
    pts[n+1] = {p = p, t = simT}
    if #pts > t.maxPts then table.remove(pts, 1) end
  end

  while #pts > 0 and (simT - pts[1].t) > t.life do
    table.remove(pts, 1)
  end
end

function M.clear(vid)
  trails[vid] = nil
end

function M.onPreRender(dtReal, dtSim, dtRaw)
  simT = simT + (dtSim or 0)

  for _, t in pairs(trails) do
    local a = t.alpha or 1.0
    local rad = t.radius or 0.10

    -- ядро
    local baseR = (t.r / 255) * (t.bright or 1.0)
    local baseG = (t.g / 255) * (t.bright or 1.0)
    local baseB = (t.b / 255) * (t.bright or 1.0)
    local coreCol = ColorF(baseR, baseG, baseB, a)

    -- ореол (отдельный слой)
    local o = t.oreol or 0.0
    local haloAlphaMul  = t.oreolAlphaMul  or 0.25
    local haloRadiusMul = t.oreolRadiusMul or 2.5

    local haloAlpha  = a * haloAlphaMul
    local haloRadius = rad * haloRadiusMul
    local haloCol = ColorF(baseR * o, baseG * o, baseB * o, haloAlpha)

    local pts = t.pts
    for i = 2, #pts do
      local p0, p1 = pts[i-1].p, pts[i].p

      if debugDrawer and debugDrawer.drawCylinder then
        if o > 0 and haloAlpha > 0 and haloRadius > 0 then
          debugDrawer:drawCylinder(p0, p1, haloRadius, haloCol)
        end
        debugDrawer:drawCylinder(p0, p1, rad, coreCol)
      else
        if o > 0 and haloAlpha > 0 then
          debugDrawer:drawLine(p0, p1, haloCol)
        end
        debugDrawer:drawLine(p0, p1, coreCol)
      end
    end
  end
end

return M