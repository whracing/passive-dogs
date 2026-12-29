--[[
  Passive Dogs: dogs can't be killed and never attack. Nothing else changes.

  Runs in ViceHook (ViceLua, Lua 5.4). How it works:
    - One timer looks at the peds near the player. No per-frame code.
    - Each ped is asked once whether it is a dog. The answer is kept.
    - A setting is changed on a dog only after its old value was read, so
      switching the mod off can put everything back.
    - A dog's record is kept until the game removes the dog.
    - The mod never saves, loads or changes a save.
]]

local VERSION = "0.1.2"

local WANDER_RADIUS = 15.0  -- metres around the dog's own spot
local STILL_METRES  = 2.0   -- moving less than this counts as staying put
local FAR_FROM_HOME = 30.0  -- past this, the dog's current place is its new home
local ROAM_TRIES    = 3     -- roam orders in a row for a dog that doesn't move

local FLAG_DISABLE_MELEE  = 25  -- PCF_DisableMelee in game build 1.0.2.1
local ATTR_ALWAYS_FIGHT   = 7   -- AlwaysFight in game build 1.0.2.1

-- ---------------------------------------------------------------------------
-- Log and native calls
-- ---------------------------------------------------------------------------
local logged = {}

local function log(text) vh.log(text) end

-- Logs the first failure of each function, by name.
local function log_error(name, err)
  if logged[name] then return end
  logged[name] = true
  log(("ERROR: %s failed: %s"):format(name, tostring(err)))
end

-- Returns true and the value, or false and nil when the call failed.
local function N(name, ...)
  local ok, res = pcall(vh.native, name, ...)
  if ok then return true, res end
  log_error(name, res)
  return false, nil
end

-- ---------------------------------------------------------------------------
-- Settings (config.ini)
-- ---------------------------------------------------------------------------
local function setting(key, default)
  local ok, v = pcall(vh.config.get, "mod", key, default)
  if not ok then log_error("vh.config.get", v) end
  if not ok or v == nil then return default end
  return v
end

local function clamp(v, low, high) return math.max(low, math.min(high, v)) end

local cfg = {
  enabled    = setting("enabled", true),
  radius     = clamp(setting("radius", 80), 10, 200),
  scan_ms    = math.floor(clamp(setting("scan_ms", 500), 100, 5000)),
  toggle_key = setting("toggle_key", "F12"),
  roam       = setting("roam", 1),  -- 0 off, 1 on but not for mission dogs, 2 all dogs
  debug      = setting("debug", false),
}

local function scans(ms) return math.max(1, math.floor(ms / cfg.scan_ms + 0.5)) end

local CALM_EVERY    = scans(2000)
local REAPPLY_EVERY = scans(5000)
local FORGET_AFTER  = scans(10000)
local PERF_EVERY    = scans(10000)
local ROAM_AFTER    = scans(20000)
local ROAM_AGAIN    = scans(60000)

-- ---------------------------------------------------------------------------
-- State
-- ---------------------------------------------------------------------------
local on   = cfg.enabled
local tick = 0
local peds = {}  -- [ped] = {dog, dead, seen, applied, old, calm, tasked, home, spot, spot_tick, roam_tick, tries}

-- ---------------------------------------------------------------------------
-- Change a dog, and change it back
-- ---------------------------------------------------------------------------
local function apply(ped, rec)
  local old, ok, v = {}, nil, nil
  ok, v = N("PED::GET_PED_CONFIG_FLAG", ped, FLAG_DISABLE_MELEE)
  if ok then old.melee = v end
  ok, v = N("PED::_GET_BLOCKING_OF_NON_TEMPORARY_EVENTS", ped)
  if ok then old.blocking = v end
  ok, v = N("PED::_GET_PED_COMBAT_ATTRIBUTE", ped, ATTR_ALWAYS_FIGHT)
  if ok then old.fight = v end
  rec.old, rec.applied = old, true
  if cfg.debug then log("new dog calmed: " .. tostring(ped)) end
end

-- Also run again every few seconds: the game or a mission may undo it.
local function enforce(ped, rec)
  N("ENTITY::SET_ENTITY_INVINCIBLE", ped, true)
  if rec.old.melee ~= nil then N("PED::SET_PED_CONFIG_FLAG", ped, FLAG_DISABLE_MELEE, true) end
  if rec.old.blocking ~= nil then N("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", ped, true) end
  if rec.old.fight ~= nil then N("PED::SET_PED_COMBAT_ATTRIBUTES", ped, ATTR_ALWAYS_FIGHT, false) end
end

local function restore(ped, rec)
  if not rec.applied then return end
  local ok, exists = N("ENTITY::DOES_ENTITY_EXIST", ped)
  if ok and exists then
    local old = rec.old
    N("ENTITY::SET_ENTITY_INVINCIBLE", ped, false)
    if old.melee ~= nil then N("PED::SET_PED_CONFIG_FLAG", ped, FLAG_DISABLE_MELEE, old.melee) end
    if old.blocking ~= nil then N("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", ped, old.blocking) end
    if old.fight ~= nil then N("PED::SET_PED_COMBAT_ATTRIBUTES", ped, ATTR_ALWAYS_FIGHT, old.fight) end
    -- Take back a walk the mod gave, so the dog returns to its own life
    if rec.tasked and not rec.dead then N("TASK::CLEAR_PED_TASKS", ped, true, false) end
  end
  rec.applied, rec.old, rec.tasked = false, nil, nil
  rec.home, rec.spot, rec.spot_tick, rec.roam_tick, rec.tries = nil, nil, nil, nil, nil
end

local function restore_all()
  for ped, rec in pairs(peds) do restore(ped, rec) end
end

-- ---------------------------------------------------------------------------
-- Calm and roam
-- ---------------------------------------------------------------------------

-- Cancels an attack. Returns true while the dog is in a fight.
local function calm(ped, rec)
  local _, combat = N("PED::IS_PED_IN_COMBAT", ped, nil)
  local _, melee  = N("PED::IS_PED_IN_MELEE_COMBAT", ped)
  if not (combat or melee) then return false end
  if not rec.calm or tick - rec.calm >= CALM_EVERY then
    rec.calm, rec.tasked = tick, true
    N("TASK::CLEAR_PED_TASKS", ped, true, false)
    N("TASK::TASK_WANDER_STANDARD", ped, 10.0, 10)
    if cfg.debug then log("attack cancelled: " .. tostring(ped)) end
  end
  return true
end

local function metres(a, b)
  local x, y, z = a.x - b.x, a.y - b.y, a.z - b.z
  return math.sqrt(x * x + y * y + z * z)
end

-- A dog that stays put gets a walk around its own spot.
local function roam(ped, rec)
  local ok, pos = N("ENTITY::GET_ENTITY_COORDS", ped, true)
  if not ok or not pos then return end
  rec.home = rec.home or pos
  if not rec.spot or metres(pos, rec.spot) > STILL_METRES then
    rec.spot, rec.spot_tick, rec.tries = pos, tick, 0
    return
  end
  if tick - rec.spot_tick < ROAM_AFTER or rec.tries >= ROAM_TRIES then return end
  if rec.roam_tick and tick - rec.roam_tick < ROAM_AGAIN then return end
  rec.roam_tick, rec.tries = tick, rec.tries + 1

  local okm, mission = N("ENTITY::IS_ENTITY_A_MISSION_ENTITY", ped)
  local okv, riding  = N("PED::IS_PED_IN_ANY_VEHICLE", ped, false, false, false)
  local skip = not okv or riding or (cfg.roam ~= 2 and (not okm or mission))
  if cfg.debug then
    local _, scene = N("TASK::PED_HAS_USE_SCENARIO_TASK", ped)
    log(("roam %s: %s (mission=%s, in vehicle=%s, scene=%s)"):format(skip and "skipped" or "order",
      tostring(ped), tostring(mission), tostring(riding), tostring(scene)))
  end
  if skip then return end
  if metres(pos, rec.home) > FAR_FROM_HOME then rec.home = pos end
  -- radius, shortest walk, pause between walks
  if N("TASK::TASK_WANDER_IN_AREA", ped, rec.home, WANDER_RADIUS, 2.0, 4.0, false) then rec.tasked = true end
end

-- ---------------------------------------------------------------------------
-- The scan
-- ---------------------------------------------------------------------------
local function forget_unseen(check_dogs)
  for ped, rec in pairs(peds) do
    if tick - rec.seen > FORGET_AFTER then
      if not rec.dog then
        peds[ped] = nil
      elseif check_dogs then
        local ok, exists = N("ENTITY::DOES_ENTITY_EXIST", ped)
        if ok and not exists then peds[ped] = nil end
      end
    end
  end
end

local function scan()
  if not on then return end
  tick = tick + 1

  local _, me = N("PLAYER::PLAYER_PED_ID")
  if not me then return end
  local _, at = N("ENTITY::GET_ENTITY_COORDS", me, true)
  if not at then return end
  local ok, list, why = pcall(vh.nearby, "ped", at, cfg.radius)
  if not ok or not list then return log_error("vh.nearby", ok and why or list) end

  local slow = tick % REAPPLY_EVERY == 0
  for _, ped in ipairs(list) do
    local rec = peds[ped]
    if not rec then
      rec = {}
      peds[ped] = rec
    end
    rec.seen = tick
    if rec.dog == nil then
      local okd, dog = N("ENTITY::VI_GET_IS_DOG", ped)
      if okd then rec.dog = dog end
    end
    if rec.dog and not rec.dead then
      local okd, dead = N("ENTITY::IS_ENTITY_DEAD", ped)
      if okd and dead then
        rec.dead = true
      elseif not rec.applied then
        apply(ped, rec)
        enforce(ped, rec)
      else
        if slow then enforce(ped, rec) end
        if not calm(ped, rec) and cfg.roam ~= 0 then roam(ped, rec) end
      end
    end
  end
  forget_unseen(slow)

  if cfg.debug and tick % PERF_EVERY == 0 then
    local avg, most = vh.perf()
    log(("perf: avg=%.3f ms, worst=%.3f ms"):format(avg, most))
  end
end

-- ---------------------------------------------------------------------------
-- Switch on and off
-- ---------------------------------------------------------------------------
local toast

-- The game's own small message. A new one replaces the last.
local function say(text)
  if toast then pcall(vh.hud.clear, toast, "toast") end
  local ok, id = pcall(vh.hud.toast, text, 2)
  toast = ok and id or nil
  if not ok then log_error("vh.hud.toast", id) end
  log(text)
end

local function toggle()
  on = not on
  if not on then restore_all() end
  say(on and "Passive Dogs on" or "Passive Dogs off")
end

local ok, err = pcall(vh.hotkey, cfg.toggle_key, toggle)
if not ok then log("ERROR: toggle_key in config.ini doesn't work: " .. tostring(err)) end

vh.on_unload(restore_all)
vh.every(cfg.scan_ms, scan)

log(("v%s ready (on=%s, radius=%s, scan=%d ms, key=%s, roam=%s)"):format(VERSION, tostring(on),
  tostring(cfg.radius), cfg.scan_ms, cfg.toggle_key, tostring(cfg.roam)))
