-- Offline tests. They run in ViceHook's stand-in game, not in the real one. See README.md, "Tests".
local MOD = "scripts/passive-dogs"
local world

local function ped(dog, x)
  local e = fake.ped and fake.ped({pos = {x = x or 5, y = 0, z = 0}}) or nil
  if not e then
    e = setmetatable({id = 9000 + #fake.entities, kind = "ped", pos = {x = x or 5, y = 0, z = 0}}, getmetatable(fake.player))
  end
  e.kind = "ped"
  fake.entities[#fake.entities + 1] = e
  world[e] = {dog = dog, melee = false, blocking = false, fight = true, inv = false, walks = 0, cleared = 0}
  return e, world[e]
end

local function game()
  world = {}
  local n = fake.natives
  local function get(field) return function(e) return world[e] and world[e][field] or false end end
  local function set(field) return function(e, v) world[e][field] = v end end
  n["ENTITY::VI_GET_IS_DOG"] = get("dog")
  n["ENTITY::IS_ENTITY_DEAD"] = get("dead")
  n["ENTITY::IS_ENTITY_A_MISSION_ENTITY"] = get("mission")
  n["ENTITY::SET_ENTITY_INVINCIBLE"] = set("inv")
  n["PED::GET_PED_CONFIG_FLAG"] = get("melee")
  n["PED::SET_PED_CONFIG_FLAG"] = function(e, flag, v) eq(flag, 25) world[e].melee = v end
  n["PED::_GET_BLOCKING_OF_NON_TEMPORARY_EVENTS"] = get("blocking")
  n["PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS"] = set("blocking")
  n["PED::_GET_PED_COMBAT_ATTRIBUTE"] = get("fight")
  n["PED::SET_PED_COMBAT_ATTRIBUTES"] = function(e, attr, v) eq(attr, 7) world[e].fight = v end
  n["PED::IS_PED_IN_COMBAT"] = get("combat")
  n["PED::IS_PED_IN_MELEE_COMBAT"] = get("bite")
  n["PED::IS_PED_IN_ANY_VEHICLE"] = get("riding")
  n["TASK::PED_HAS_USE_SCENARIO_TASK"] = get("scene")
  n["TASK::TASK_WANDER_STANDARD"] = function(e) world[e].wander = true end
  n["TASK::CLEAR_PED_TASKS"] = function(e) world[e].cleared = world[e].cleared + 1 end
  n["TASK::TASK_WANDER_IN_AREA"] = function(e, home, radius)
    world[e].walks, world[e].home = world[e].walks + 1, home
    eq(radius, 15.0)
  end
end

local function seconds(s) fake.frame(math.ceil(s * 1000 / fake.frame_ms) + 1) end
local function start() fake.load(MOD) seconds(1.2) end
local function passive(w) return w.inv and w.melee and w.blocking and not w.fight end
local function normal(w) return not w.inv and not w.melee and not w.blocking and w.fight end
local function no_errors()
  for _, line in ipairs(fake.logs) do ok(not tostring(line):find("ERROR"), tostring(line)) end
end

test("a dog is made passive, a person is left alone", function()
  game()
  local _, dog = ped(true)
  local _, person = ped(false, 6)
  start()
  ok(passive(dog), "dog") ok(normal(person), "person") no_errors()
end)

test("the key puts a dog back, and makes it passive again", function()
  game()
  local _, dog = ped(true)
  start()
  fake.press("F12") seconds(1)
  ok(normal(dog), "off")
  fake.press("F12") seconds(1)
  ok(passive(dog), "on") no_errors()
end)

test("switching off reaches a dog that was out of range for a minute", function()
  game()
  local e, dog = ped(true)
  start()
  e.pos = {x = 900, y = 0, z = 0} seconds(60)
  fake.press("F12") seconds(1)
  ok(normal(dog)) no_errors()
end)

test("a dog that comes back still has its true old values", function()
  game()
  local e, dog = ped(true)
  start()
  e.pos = {x = 900, y = 0, z = 0} seconds(30)
  e.pos = {x = 5, y = 0, z = 0} seconds(2)
  fake.press("F12") seconds(1)
  ok(normal(dog)) no_errors()
end)

test("settings the game took back are set again", function()
  game()
  local _, dog = ped(true)
  start()
  dog.inv, dog.fight = false, true seconds(6)
  ok(passive(dog)) no_errors()
end)

test("an attack is cancelled, at most every 2 seconds", function()
  game()
  local _, dog = ped(true)
  start()
  dog.combat = true seconds(5)
  ok(dog.wander, "wander") ok(dog.cleared >= 2 and dog.cleared <= 3, "cancelled " .. dog.cleared .. " times")
  eq(dog.walks, 0, "roam orders in a fight") no_errors()
end)

test("a sitting dog gets a walk after 20 seconds, 3 at most", function()
  game()
  local _, dog = ped(true)
  start()
  seconds(15) eq(dog.walks, 0, "early")
  seconds(8) eq(dog.walks, 1, "first") eq(dog.home.x, 5, "home")
  seconds(400) eq(dog.walks, 3, "all")
  ok(passive(dog)) no_errors()
end)

test("a dog that moves by itself gets no walk", function()
  game()
  local e, dog = ped(true)
  start()
  for i = 1, 10 do e.pos = {x = 5 + (i % 2) * 5, y = 0, z = 0} seconds(10) end
  eq(dog.walks, 0) no_errors()
end)

test("mission dogs and dogs in cars don't roam", function()
  game()
  local _, a = ped(true) a.mission = true
  local _, b = ped(true, 8) b.riding = true
  start() seconds(200)
  eq(a.walks, 0, "mission") eq(b.walks, 0, "car") ok(passive(a) and passive(b)) no_errors()
end)

test("roam = 2 includes mission dogs, roam = 0 is off", function()
  game()
  fake.files["config.ini"] = "[mod]\nroam = 2\n"
  local _, a = ped(true) a.mission = true
  start() seconds(25) eq(a.walks, 1, "roam 2")
  fake.reset() game()
  fake.files["config.ini"] = "[mod]\nroam = 0\n"
  local _, b = ped(true)
  start() seconds(200) eq(b.walks, 0, "roam 0")
end)

test("switching off takes the walk back, a dog without one keeps its task", function()
  game()
  local _, a = ped(true)
  start() seconds(25)
  local _, b = ped(true, 8) seconds(2)
  fake.press("F12") seconds(1)
  eq(a.cleared, 1, "walked") eq(b.cleared, 0, "not walked") no_errors()
end)

test("a dead dog is left alone", function()
  game()
  local _, dog = ped(true) dog.dead = true
  start() seconds(30)
  ok(normal(dog)) eq(dog.walks, 0) no_errors()
end)

test("a check that fails is logged once and never counts as an attack", function()
  game()
  local _, dog = ped(true)
  fake.natives["PED::IS_PED_IN_COMBAT"] = function() error("broken") end
  start() seconds(10)
  eq(dog.cleared, 0, "cleared")
  local n = 0
  for _, line in ipairs(fake.logs) do if tostring(line):find("IS_PED_IN_COMBAT") then n = n + 1 end end
  eq(n, 1, "log lines")
end)

test("the message is the game's toast, one at a time, never vh.notify", function()
  game()
  start()
  local before = #fake.notes
  fake.press("F12") seconds(0.1) fake.press("F12") seconds(0.1)
  eq(#fake.notes, before, "notifications")
  local n, text = 0, nil
  for _, h in pairs(fake.hud) do if h.kind == "toast" then n, text = n + 1, h.text end end
  eq(n, 1, "toasts") eq(text, "Passive Dogs on")
end)

test("another key and bad numbers in config.ini", function()
  game()
  fake.files["config.ini"] = "[mod]\ntoggle_key = PAGEUP\nscan_ms = 0\nradius = 99999\n"
  local _, dog = ped(true)
  start() ok(passive(dog), "on")
  fake.press("PAGEUP") seconds(1) ok(normal(dog), "off") no_errors()
end)

test("a reload puts the dogs back first", function()
  game()
  local _, dog = ped(true)
  start()
  fake.reload()
  ok(normal(dog), "after the unload") seconds(1.2)
  ok(passive(dog), "after the start") no_errors()
end)
