--[[
=====================================================================
  LGM 1.0.0
=====================================================================
]]
local G = getgenv()
if G.TDX_UNLOAD then pcall(G.TDX_UNLOAD) end
if not game:IsLoaded() then game.Loaded:Wait() end
local Players            = game:GetService("Players")
local UIS                = game:GetService("UserInputService")
local CAS                = game:GetService("ContextActionService")
local TweenService       = game:GetService("TweenService")
local HttpService        = game:GetService("HttpService")
local Lighting           = game:GetService("Lighting")
local Workspace          = game:GetService("Workspace")
local ReplStorage        = game:GetService("ReplicatedStorage")
local VirtualUser        = game:GetService("VirtualUser")
local MarketplaceService = game:GetService("MarketplaceService")
local LocalPlayer  = Players.LocalPlayer
while not LocalPlayer do task.wait(0.1); LocalPlayer = Players.LocalPlayer end
local LOBBY_ID, MATCH_ID = 9503261072, 11739766412
local IN_LOBBY, IN_MATCH = game.PlaceId == LOBBY_ID, game.PlaceId == MATCH_ID
local UNLOADED = false
local CONNECTIONS = {}
local unload
local function track(c) CONNECTIONS[#CONNECTIONS + 1] = c; return c end
-- [FURTIVO] logs só aparecem com DEBUG = true (o jogo pode ler o console via LogService)
local DEBUG = true
local function log(...) if DEBUG then print("[LGM]", ...) end end
local function wlog(...) if DEBUG then warn("[LGM]", ...) end end
local function rand(a, b) return a + math.random() * (b - a) end
local function viewport()
  local cam = Workspace.CurrentCamera
  return (cam and cam.ViewportSize) or Vector2.new(1280, 720)
end
local function trim(s) return (tostring(s):gsub("^%s+", ""):gsub("%s+$", "")) end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function centerOf(inst)
  local p, s = inst.AbsolutePosition, inst.AbsoluteSize
  return Vector2.new(p.X + s.X / 2, p.Y + s.Y / 2)
end
local function containsWord(hay, needle)
  if not hay or not needle or needle == "" then return false end
  local i = 1
  while true do
    local s, e = hay:find(needle, i, true)
    if not s then return false end
    local before = s > 1 and hay:sub(s - 1, s - 1):match("[%w]") or nil
    local after = e < #hay and hay:sub(e + 1, e + 1):match("[%w]") or nil
    if not before and not after then return true end
    i = e + 1
  end
end
local function split(s)
  local t = {}
  for p in (tostring(s or "") .. ","):gmatch("([^,]*),") do t[#t + 1] = p end
  return t
end
local function pgFind(path)
  local cur = LocalPlayer:FindFirstChildOfClass("PlayerGui")
  for part in path:gmatch("[^%.]+") do
    if not cur then return nil end
    cur = cur:FindFirstChild(part)
  end
  return cur
end
local function shown(inst)
  if not inst then return false end
  local ok, v = pcall(function() return inst.Visible end)
  if ok then return v end
  ok, v = pcall(function() return inst.Enabled end)
  return ok and v or false
end
local function isVisible(inst)
  local cur, guard = inst, 0
  while cur and guard < 14 do
    if cur:IsA("GuiObject") and not cur.Visible then return false end
    if cur:IsA("ScreenGui") and not cur.Enabled then return false end
    cur = cur.Parent
    guard = guard + 1
  end
  return true
end
-- [FURTIVO] nome aleatório e parent escondido (gethui -> CoreGui -> PlayerGui)
local function randName()
  local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
  local t = {}
  for i = 1, math.random(10, 16) do
    local k = math.random(1, #chars)
    t[i] = chars:sub(k, k)
  end
  return table.concat(t)
end
local function mountGui(sg)
  local done = false
  if gethui then
    local ok, h = pcall(gethui)
    if ok and h then
      done = (pcall(function() sg.Parent = h end)) and sg.Parent ~= nil
    end
  end
  if not done then
    done = (pcall(function() sg.Parent = game:GetService("CoreGui") end)) and sg.Parent ~= nil
  end
  if not done then sg.Parent = LocalPlayer:WaitForChild("PlayerGui") end
end
-- ============================================================
--  CONFIG / THEME
-- ============================================================
local CONFIG = {
  Version = "1.0.0",
  SaveFolder = "TDXMacros",
  ConfigFile = "TDXMacros/config.txt",
  AutoClaimInterval = 40,
  ReplaceDelay = 3.5,
  ReplaceRetry = 0.5,
  ReviveWait = 25,
  RebuildWait = 45,
  ReviveTowers = {},
  RebuildTowers = {},
  PlaceConfirmWait = 4,
  UpgradeConfirmWait = 3,
  InvokeTimeout = 10,
  EventTimeout = 300,
  ActGapMin = 0.18,
  ActGapJitter = 0.22,
  JitterMin = 0.05,
  JitterMax = 0.30,
  ReadyMaxWait = 40,
  ReadySettleLobby = 5,
  ReadySettleMatch = 2,
  GuiRefreshInterval = 1,
  SpeedEnforceInterval = 2,
  SpeedRetryDelay = 6,
  VipGamepassId = 655796534,
  IgnoredFiles = { "config.txt", "webhook.txt", "proxy.txt", "lang.txt" },
  SpeedOptions = { "0.5x", "OFF", "1.5x" },
  GuiW = 400,
  GuiH = 288,
}
local THEME = {
  bg         = Color3.fromRGB(0, 0, 0),
  panel      = Color3.fromRGB(10, 10, 12),
  panel2     = Color3.fromRGB(20, 20, 24),
  panel3     = Color3.fromRGB(28, 28, 34),
  accent     = Color3.fromRGB(0, 230, 130),
  accentText = Color3.fromRGB(0, 12, 8),
  danger     = Color3.fromRGB(255, 59, 59),
  text       = Color3.fromRGB(240, 240, 245),
  sub        = Color3.fromRGB(125, 125, 140),
  off        = Color3.fromRGB(28, 28, 34),
  border     = Color3.fromRGB(32, 32, 40),
}
-- ============================================================
--  MODULES
-- ============================================================
local Cfg, Lang, Store, Detector, Input, Toast = {}, { code = "pt" }, {}, {}, {}, {}
local Net, Wave, Match, Reg, Act = {}, { current = -1, startClock = os.clock(), lastWSC = 0 }, {}, {}, {}
local Fast, AutoSkip, Loadout, Vip = {}, {}, {}, {}
local Speed = { mode = "OFF", mult = 1, tries = 0, lastTry = 0 }
local AutoClaim, AutoReplace, Webhook, Lobby, Recorder, Replayer = {}, {}, {}, {}, {}, {}
local Levels, Session = {}, {}
local Ready = { doneJob = nil }
local Gui = { refs = {}, macros = {}, rows = {}, minimized = false, macrosOpen = false, userMoved = false, selected = nil }
-- ============================================================
--  CFG
-- ============================================================
local HAS_FS = (isfile and isfolder and writefile and readfile and makefolder) and true or false
function Cfg.load()
  Cfg.data = {}
  if not HAS_FS then return end
  if isfile(CONFIG.ConfigFile) then
    local ok, content = pcall(readfile, CONFIG.ConfigFile)
    if ok and content then
      for line in content:gmatch("[^\r\n]+") do
        local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
        if k then Cfg.data[k] = v end
      end
    end
  end
  if isfolder(CONFIG.SaveFolder) then
    for _, item in ipairs({ { "TDXMacros/webhook.txt", "webhook" }, { "TDXMacros/lang.txt", "lang" } }) do
      if isfile(item[1]) then
        local ok, v = pcall(readfile, item[1])
        if ok and v and trim(v) ~= "" and not Cfg.data[item[2]] then Cfg.data[item[2]] = trim(v) end
        if delfile then pcall(delfile, item[1]) end
      end
    end
  end
  Cfg.save()
end
function Cfg.save()
  if not HAS_FS then return end
  if not isfolder(CONFIG.SaveFolder) then pcall(makefolder, CONFIG.SaveFolder) end
  local lines = {}
  for k, v in pairs(Cfg.data) do lines[#lines + 1] = k .. "=" .. tostring(v) end
  table.sort(lines)
  pcall(writefile, CONFIG.ConfigFile, table.concat(lines, "\n"))
end
function Cfg.get(k, d) local v = Cfg.data and Cfg.data[k]; if v == nil then return d end; return v end
function Cfg.set(k, v) Cfg.data[k] = tostring(v); Cfg.save() end
-- ============================================================
--  LANG
-- ============================================================
local STRINGS = {
  pt = {
    title = "LGM " .. CONFIG.Version,
    statusIdle = "PARADO", statusRec = "GRAVANDO", statusReplay = "REPLAY",
    wave = "Wave", speedTitle = "VELOCIDADE",
    fastMode = "Modo Leve", autoClaim = "Auto Claim", autoReplace = "Auto Replace",
    webhookTitle = "WEBHOOK", save = "SALVAR",
    rec = "●  GRAVAR  (F7)", stop = "■  PARAR  (F8)",
    macrosTitle = "MACROS",
    footer = "F7 Gravar · F8 Parar · RightCtrl Esconder",
    play = "INICIAR", stopPlay = "PARAR",
    loaded = "LGM " .. CONFIG.Version .. " carregado",
    fastOn = "Modo Leve ON", fastOff = "Modo Leve OFF",
    minimized = "Minimizado — RightCtrl para mostrar a janela",
    noMacros = "Nenhum macro salvo",
    selectMacro = "Selecione um macro primeiro",
    claimLocked = "Auto Claim indisponível por enquanto",
    needVip = "Você não pode usar essa estratégia: precisa do VIP (Auto Skip)",
    savedMacro = "Macro salvo", emptyRec = "Nada gravado — macro descartado",
    webSaved = "Webhook salvo",
    recStarted = "GRAVANDO — F8 para parar",
    needMatch = "Gravar só funciona dentro da partida",
    hookMissing = "Executor sem hook: não dá para gravar",
    legacy = "Macro antigo (v1) — grave de novo",
    badPlace = "Place desconhecido — replay cancelado",
    mapFail = "Mapa diferente do macro: ",
    idMissing = "ID da torre não chegou (TowerSpawnTimersChanged)",
    speedFail = "Servidor não aplicou a velocidade",
    replayStart = "Replay iniciado: ",
    lobbyStart = "Lobby: iniciando partida",
    teleportFail = "Não consegui voltar ao lobby",
    resumed = "Retomando replay: ",
    placeFail = "Falha ao colocar: ",
    unknownTower = "Torres desconhecidas ignoradas: grave desde o início",
    overrideFail = "MapOverride recusado — usando re-roll",
    replayError = "Replay parou por erros repetidos (veja o console)",
    waitLoad = "Aguardando o jogo carregar…",
    whWin = "Vitória", whLose = "Derrota", whEnd = "Fim da partida",
    whOverview = "Visão Geral",
    whStatus = "Status", whMode = "Modo", whMap = "Mapa",
    whAccLevel = "Nível da Conta Atual", whBpLevel = "Nível do Passe de Batalha Atual",
    whRewards = "Recompensas da Partida",
    whGold = "Ouro", whCrystals = "Cristais", whXP = "XP",
    whSession = "Totais da Sessão",
    whState = "Estado Atual", whResult = "Resultado da Partida", whTime = "Tempo da Partida",
    whUnsure = "não confirmado",
    whStIdle = "PARADO", whStRec = "GRAVANDO", whStReplay = "REPRODUZINDO",
    whReturning = "Retornando ao lobby",
  },
  en = {
    title = "LGM " .. CONFIG.Version,
    statusIdle = "IDLE", statusRec = "RECORDING", statusReplay = "REPLAY",
    wave = "Wave", speedTitle = "SPEED",
    fastMode = "Fast Mode", autoClaim = "Auto Claim", autoReplace = "Auto Replace",
    webhookTitle = "WEBHOOK", save = "SAVE",
    rec = "●  RECORD  (F7)", stop = "■  STOP  (F8)",
    macrosTitle = "MACROS",
    footer = "F7 Record · F8 Stop · RightCtrl Hide",
    play = "PLAY", stopPlay = "STOP",
    loaded = "LGM " .. CONFIG.Version .. " loaded",
    fastOn = "Fast Mode ON", fastOff = "Fast Mode OFF",
    minimized = "Minimized — RightCtrl to show the window",
    noMacros = "No saved macros",
    selectMacro = "Select a macro first",
    claimLocked = "Auto Claim is unavailable for now",
    needVip = "You can't use this strategy: it needs VIP (Auto Skip)",
    savedMacro = "Macro saved", emptyRec = "Nothing recorded — macro discarded",
    webSaved = "Webhook saved",
    recStarted = "RECORDING — F8 to stop",
    needMatch = "Recording only works inside a match",
    hookMissing = "Executor has no hook: cannot record",
    legacy = "Old macro (v1) — record again",
    badPlace = "Unknown place — replay cancelled",
    mapFail = "Map differs from macro: ",
    idMissing = "Tower ID did not arrive (TowerSpawnTimersChanged)",
    speedFail = "Server did not apply the speed",
    replayStart = "Replay started: ",
    lobbyStart = "Lobby: starting match",
    teleportFail = "Could not return to lobby",
    resumed = "Resuming replay: ",
    placeFail = "Failed to place: ",
    unknownTower = "Unknown towers ignored: record from the start",
    overrideFail = "MapOverride refused — using re-roll",
    replayError = "Replay stopped after repeated errors (see console)",
    waitLoad = "Waiting for the game to load…",
    whWin = "Victory", whLose = "Defeat", whEnd = "Match End",
    whOverview = "Tower Overview",
    whStatus = "Status", whMode = "Mode", whMap = "Map",
    whAccLevel = "Current Account Level", whBpLevel = "Current Battlepass Level",
    whRewards = "Match Rewards",
    whGold = "Gold", whCrystals = "Crystals", whXP = "XP",
    whSession = "Session Totals",
    whState = "Current State", whResult = "Match Result", whTime = "Match Time",
    whUnsure = "not confirmed",
    whStIdle = "IDLE", whStRec = "RECORDING", whStReplay = "REPLAYING",
    whReturning = "Returning to lobby",
  },
}
function Lang.load()
  Lang.code = Cfg.get("lang", "pt")
  if not STRINGS[Lang.code] then Lang.code = "pt" end
end
function Lang.set(code)
  if not STRINGS[code] then return end
  Lang.code = code
  Cfg.set("lang", code)
end
function Lang.t(key)
  local pack = STRINGS[Lang.code] or STRINGS.pt
  return pack[key] or STRINGS.pt[key] or key
end
-- ============================================================
--  STORE
-- ============================================================
function Store.list()
  local out = {}
  if not (HAS_FS and listfiles) or not isfolder(CONFIG.SaveFolder) then return out end
  local ok, files = pcall(listfiles, CONFIG.SaveFolder)
  if not ok then return out end
  for _, f in ipairs(files) do
    local name = f:match("([^/\\]+)$")
    if name and name:lower():sub(-4) == ".txt" then
      local ignored = false
      for _, ig in ipairs(CONFIG.IgnoredFiles) do
        if ig:lower() == name:lower() then ignored = true end
      end
      if not ignored and name:lower():sub(1, 6) ~= "probe2" then out[#out + 1] = name end
    end
  end
  table.sort(out, function(a, b) return a > b end)
  return out
end
function Store.read(name)
  if not HAS_FS or not name or name == "" then return nil end
  local path = CONFIG.SaveFolder .. "/" .. name
  if not isfile(path) then return nil end
  local ok, content = pcall(readfile, path)
  if ok then return content end
  return nil
end
function Store.serialize(macro)
  local lines = {}
  lines[#lines + 1] = "# LGM " .. CONFIG.Version
  lines[#lines + 1] = "# Engine=2"
  lines[#lines + 1] = "# Map=" .. (macro.map or "N/A")
  lines[#lines + 1] = "# Mode=" .. (macro.mode or "N/A")
  lines[#lines + 1] = "# Towers=" .. table.concat(macro.towers or {}, ",")
  lines[#lines + 1] = "# StartWave=" .. tostring(macro.startWave or 0)
  lines[#lines + 1] = "# Waves=" .. tostring(macro.waves or 0)
  lines[#lines + 1] = "# Events=" .. tostring(#(macro.events or {}))
  lines[#lines + 1] = "# Format: WAVE|T|TYPE|DATA"
  for _, ev in ipairs(macro.events or {}) do
    lines[#lines + 1] = string.format("%d|%.3f|%s|%s", ev.wave or 0, ev.t or 0, ev.type or "PLACE", ev.data or "")
  end
  return table.concat(lines, "\n")
end
local function nameLabel(s)
  s = trim(tostring(s or ""))
  if s == "" or s:lower() == "n/a" then return "Unknown" end
  s = s:gsub("%s+", "_"):gsub("[^%w_%-]", "")
  if s == "" then return "Unknown" end
  return s
end
function Store.saveMacro(macro)
  if not HAS_FS then return "?" end
  if not isfolder(CONFIG.SaveFolder) then pcall(makefolder, CONFIG.SaveFolder) end
  local base = nameLabel(macro.mode) .. "_" .. nameLabel(macro.map)
  local name = base .. ".txt"
  local path = CONFIG.SaveFolder .. "/" .. name
  local n = 1
  while isfile(path) do
    n = n + 1
    name = base .. "_" .. n .. ".txt"
    path = CONFIG.SaveFolder .. "/" .. name
  end
  pcall(writefile, path, Store.serialize(macro))
  return name
end
function Store.parse(content)
  local m = { events = {}, towers = {}, map = "N/A", mode = "N/A", waves = 0, startWave = 0, engine = 1 }
  for line in content:gmatch("[^\r\n]+") do
    if line:sub(1, 1) == "#" then
      local k, v = line:match("^#%s*([%w_]+)%s*=%s*(.-)%s*$")
      if k then
        local lk = k:lower()
        if lk == "map" then m.map = v
        elseif lk == "mode" then m.mode = v
        elseif lk == "engine" then m.engine = tonumber(v) or 1
        elseif lk == "startwave" then m.startWave = tonumber(v) or 0
        elseif lk == "waves" then m.waves = tonumber(v) or 0
        elseif lk == "towers" then
          for t in v:gmatch("[^,]+") do
            local nm = trim(t)
            if nm ~= "" then m.towers[#m.towers + 1] = nm end
          end
        end
      end
    else
      local wave, time, typ, data = line:match("^(%d+)|([%d%.]+)|([%w_]+)|?(.*)$")
      if typ then
        data = data or ""
        local d2 = data:match("^(.*)|%d+$")
        if d2 then data = d2 end
        m.events[#m.events + 1] = {
          wave = tonumber(wave) or 0, t = tonumber(time) or 0, type = typ, data = data,
          mult = tonumber(data:match(",([%d%.]+)$")) or 1,
        }
      end
    end
  end
  return m
end
-- ============================================================
--  DETECTOR (só os modos que existem no jogo)
-- ============================================================
Detector.DIFFICULTIES = { "Easy", "Intermediate", "Elite", "Expert", "Nightmare", "Endless" }
Detector.SERVER_NAMES = { Nightmare = "NightmareWithMapVoting" }
Detector.EVENTS = {
  "Christmas26", "Halloween2026", "TBPart2", "Christmas25Part2", "Christmas25Part1",
  "Tower Battles", "Christmas24Part2", "Easter26Part2", "Halloween Part 1", "Halloween Part 2",
  "Halloween Part 3", "Halloween Part 4", "Halloween2025", "Easter26Part1", "Christmas24Part1",
  "Slime Event",
}
Detector.LOOKUP, Detector.KEYS = {}, {}
local function addMode(key, canonical)
  key = key:lower()
  if not Detector.LOOKUP[key] then
    Detector.LOOKUP[key] = canonical
    Detector.KEYS[#Detector.KEYS + 1] = key
  end
end
for _, m in ipairs(Detector.DIFFICULTIES) do addMode(m, m) end
for _, m in ipairs(Detector.EVENTS) do addMode(m, m) end
addMode("NightmareWithMapVoting", "Nightmare")
table.sort(Detector.KEYS, function(a, b) return #a > #b end)
function Detector.normalizeMode(text)
  if not text then return nil end
  local s = trim(text):lower()
  s = s:gsub("^modo%s*:?%s*", ""):gsub("^mode%s*:?%s*", "")
  s = trim(s)
  if s == "" or s == "n/a" then return nil end
  if Detector.LOOKUP[s] then return Detector.LOOKUP[s] end
  for _, key in ipairs(Detector.KEYS) do
    if #key >= 3 and containsWord(s, key) then return Detector.LOOKUP[key] end
  end
  return nil
end
function Detector.serverName(canonical)
  return Detector.SERVER_NAMES[canonical] or canonical
end
function Detector.resultFromText(t)
  local s = (tostring(t):gsub("\195\147", "\195\179")):lower()
  if s:find("victor", 1, true) or s:find("vit\195\179ria", 1, true) or s:find("vitoria", 1, true) then return "victory" end
  if s:find("defeat", 1, true) or s:find("derrota", 1, true) then return "defeat" end
  return nil
end
-- ============================================================
--  INPUT (só fallback de GUI: usado pelo Auto Claim)
-- ============================================================
function Input.click(x, y)
  pcall(function()
    if mousemoveabs then mousemoveabs(x, y) end
    task.wait(0.04)
    if mouse1press and mouse1release then mouse1press(); task.wait(0.04); mouse1release()
    elseif mouse1click then mouse1click() end
  end)
end
function Input.fire(btn)
  if not btn then return false end
  local done = false
  if getconnections and firesignal then
    for _, sigName in ipairs({ "MouseButton1Click", "Activated" }) do
      local okS, sig = pcall(function() return btn[sigName] end)
      if okS and sig then
        local ok, conns = pcall(getconnections, sig)
        if ok and type(conns) == "table" and #conns > 0 then
          if pcall(firesignal, sig) then done = true end
        end
      end
    end
  end
  if not done then
    local c = centerOf(btn)
    Input.click(c.X, c.Y)
    done = true
  end
  return done
end
-- ============================================================
--  TOAST
-- ============================================================
Toast.token = 0
function Toast.build()
  local sg = Instance.new("ScreenGui")
  sg.Name = randName()
  sg.ResetOnSpawn = false
  sg.IgnoreGuiInset = true
  sg.DisplayOrder = 10000
  mountGui(sg)
  local lbl = Instance.new("TextLabel")
  lbl.Size = UDim2.new(0, 380, 0, 34)
  lbl.Position = UDim2.new(0.5, -190, 0, 14)
  lbl.BackgroundColor3 = THEME.panel2
  lbl.BackgroundTransparency = 0.15
  lbl.TextColor3 = THEME.text
  lbl.Font = Enum.Font.GothamMedium
  lbl.TextSize = 14
  lbl.TextWrapped = true
  lbl.Text = ""
  lbl.Visible = false
  lbl.Parent = sg
  local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = lbl
  Toast.gui, Toast.label = sg, lbl
end
function Toast.show(msg, duration, fade)
  log(msg)
  if not Toast.gui or not Toast.gui.Parent then Toast.build() end
  if not Toast.label then return end
  Toast.token += 1
  local token = Toast.token
  local lbl = Toast.label
  if Toast.tween then pcall(function() Toast.tween:Cancel() end); Toast.tween = nil end
  lbl.BackgroundTransparency = 0.15
  lbl.TextTransparency = 0
  lbl.Text = msg
  lbl.Visible = true
  duration = duration or 3
  if fade then
    local fadeTime = 0.5
    task.delay(math.max(duration - fadeTime, 0), function()
      if token ~= Toast.token or not lbl or not lbl.Parent then return end
      local tw = TweenService:Create(lbl,
        TweenInfo.new(fadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
        { BackgroundTransparency = 1, TextTransparency = 1 })
      Toast.tween = tw
      tw:Play()
      task.delay(fadeTime, function()
        if token ~= Toast.token or not lbl or not lbl.Parent then return end
        lbl.Visible = false
      end)
    end)
  else
    task.delay(duration, function()
      if token ~= Toast.token or not lbl or not lbl.Parent then return end
      lbl.Visible = false
    end)
  end
end
-- ============================================================
--  FAST MODE
-- ============================================================
Fast.enabled = false
Fast.restoring = false
Fast.token = 0
Fast.originals = setmetatable({}, { __mode = "k" })
local function noSeq() return NumberSequence.new(1) end
local function setProp(inst, prop, value, guarded)
  local okR, cur = pcall(function() return inst[prop] end)
  if not okR then return end
  local s = Fast.originals[inst]
  if not s then s = {}; Fast.originals[inst] = s end
  if s[prop] ~= nil then return end
  s[prop] = { cur, value, guarded == true }
  pcall(function() inst[prop] = value end)
end
local function applyFast(inst)
  pcall(function()
    if inst:IsA("ParticleEmitter") then
      setProp(inst, "Rate", 0)
      setProp(inst, "Transparency", noSeq())
    elseif inst:IsA("Trail") or inst:IsA("Beam") then
      setProp(inst, "Transparency", noSeq())
    elseif inst:IsA("Smoke") or inst:IsA("Fire") or inst:IsA("Sparkles") or inst:IsA("PostEffect") then
      setProp(inst, "Enabled", false, true)
    elseif inst:IsA("Light") then
      setProp(inst, "Brightness", 0)
    elseif inst:IsA("Atmosphere") then
      setProp(inst, "Density", 0)
      setProp(inst, "Haze", 0)
    elseif inst:IsA("Terrain") then
      return
    elseif inst:IsA("BasePart") then
      setProp(inst, "CastShadow", false)
      setProp(inst, "Material", Enum.Material.SmoothPlastic)
    elseif inst:IsA("Decal") or inst:IsA("Texture") then
      setProp(inst, "Transparency", 1)
    end
  end)
end
function Fast.enable(silent)
  local guard = 0
  while Fast.restoring and guard < 300 do task.wait(0.1); guard += 1 end
  if Fast.enabled or UNLOADED then return end
  Fast.enabled = true
  Fast.token += 1
  local token = Fast.token
  pcall(function()
    local r = settings().Rendering
    Fast.origQuality = r.QualityLevel
    r.QualityLevel = Enum.QualityLevel.Level01
  end)
  pcall(function() setProp(Lighting, "GlobalShadows", false) end)
  pcall(function()
    local t = Workspace:FindFirstChildOfClass("Terrain")
    if t then
      setProp(t, "Decoration", false)
      setProp(t, "WaterWaveSize", 0)
      setProp(t, "WaterWaveSpeed", 0)
    end
  end)
  Fast.connection = Workspace.DescendantAdded:Connect(function(d)
    task.defer(function()
      if Fast.enabled and Fast.token == token then applyFast(d) end
    end)
  end)
  task.spawn(function()
    local n = 0
    for _, root in ipairs({ Lighting, Workspace }) do
      for _, d in ipairs(root:GetDescendants()) do
        if not Fast.enabled or Fast.token ~= token then return end
        applyFast(d)
        n += 1
        if n % 300 == 0 then task.wait() end
      end
    end
  end)
  Cfg.set("fastmode", "on")
  if not silent then Toast.show(Lang.t("fastOn"), 2); Gui.refresh(true) end
end
function Fast.disable(silent, keepCfg, noYield)
  if not Fast.enabled then return end
  Fast.enabled = false
  Fast.restoring = true
  Fast.token += 1
  if Fast.connection then pcall(function() Fast.connection:Disconnect() end); Fast.connection = nil end
  local orig = Fast.originals
  Fast.originals = setmetatable({}, { __mode = "k" })
  pcall(function()
    if Fast.origQuality then settings().Rendering.QualityLevel = Fast.origQuality end
  end)
  Fast.origQuality = nil
  if not keepCfg then Cfg.set("fastmode", "off") end
  if not silent then Toast.show(Lang.t("fastOff"), 2); Gui.refresh(true) end
  local n = 0
  for inst, props in pairs(orig) do
    for prop, rec in pairs(props) do
      pcall(function()
        if rec[3] and inst[prop] ~= rec[2] then return end
        inst[prop] = rec[1]
      end)
    end
    n += 1
    if not noYield and n % 300 == 0 then task.wait() end
  end
  Fast.restoring = false
end
-- ============================================================
--  NET (remotes) · REG (torres) · ACT (mutex) · WAVE · MATCH
-- ============================================================
Net.cache, Net.pendQ, Net.upAt = {}, {}, {}
function Net.root()
  if Net._root and Net._root.Parent then return Net._root end
  Net._root = ReplStorage:WaitForChild(IN_LOBBY and "Network" or "Remotes", 20)
  return Net._root
end
function Net.get(name, timeout)
  local c = Net.cache[name]
  if c and c.Parent then return c end
  local r = Net.root()
  if not r then return nil end
  c = r:FindFirstChild(name) or r:WaitForChild(name, timeout or 5)
  Net.cache[name] = c
  return c
end
function Net.fire(name, ...)
  local r = Net.get(name, 3)
  if not r then log("remote ausente: " .. name); return false end
  local args = table.pack(...)
  return (pcall(function() r:FireServer(table.unpack(args, 1, args.n)) end))
end
function Net.invoke(name, ...)
  local r = Net.get(name, 3)
  if not r then log("remote ausente: " .. name); return false end
  local args = table.pack(...)
  local done, okI, res = false, false, nil
  local th = task.spawn(function()
    local o, v = pcall(function() return r:InvokeServer(table.unpack(args, 1, args.n)) end)
    okI, res, done = o, v, true
  end)
  local t0 = os.clock()
  while not done and os.clock() - t0 < CONFIG.InvokeTimeout do task.wait(0.05) end
  if not done then
    log("sem resposta do servidor (timeout): " .. name)
    pcall(task.cancel, th)
    return false
  end
  return okI, res
end
function Net.on(name, fn)
  task.spawn(function()
    local r = Net.get(name, 30)
    if not r or UNLOADED then return end
    local ok, ev = pcall(function() return r.OnClientEvent end)
    if ok and ev then
      track(ev:Connect(function(...)
        local ok2, e = pcall(fn, ...)
        if not ok2 then wlog(name .. ": " .. tostring(e)) end
      end))
    end
  end)
end
function Net.pushPending(n)
  local e = { n = n, at = os.clock() }
  Net.pendQ[#Net.pendQ + 1] = e
  return e
end
function Net.dropPending(e)
  for i, x in ipairs(Net.pendQ) do
    if x == e then table.remove(Net.pendQ, i); return end
  end
end
function Net.popPending()
  local now = os.clock()
  while #Net.pendQ > 0 and now - Net.pendQ[1].at >= 8 do table.remove(Net.pendQ, 1) end
  return table.remove(Net.pendQ, 1)
end
Reg.byNum, Reg.byId, Reg.known, Reg.order, Reg.nextNum = {}, {}, {}, {}, 1
Reg.gen = 0
Reg.watchUntil = 0
Reg.learned = {}
function Reg.reset()
  Reg.byNum, Reg.byId, Reg.known, Reg.order, Reg.nextNum = {}, {}, {}, {}, 1
  Reg.gen = Reg.gen + 1
  Reg.watchUntil = 0
  Net.pendQ = {}
end
function Reg.add(tw)
  Reg.byNum[tw.n] = tw
  Reg.order[#Reg.order + 1] = tw
end
function Reg.loadLearned()
  Reg.learned = {}
  for pair in tostring(Cfg.get("selfrecover", "")):gmatch("[^;]+") do
    local nm, kind = pair:match("^(.-)=(%a+)$")
    if nm and nm ~= "" and (kind == "revive" or kind == "rebuild" or kind == "auto") then
      Reg.learned[nm] = kind
    end
  end
end
function Reg.learn(name, kind)
  if not name or name == "" or Reg.learned[name] == kind then return end
  Reg.learned[name] = kind
  local out = {}
  for nm, k in pairs(Reg.learned) do out[#out + 1] = nm .. "=" .. k end
  table.sort(out)
  Cfg.set("selfrecover", table.concat(out, ";"))
end
function Reg.kindOf(name)
  if not name then return nil end
  for _, n in ipairs(CONFIG.ReviveTowers) do if n == name then return "revive" end end
  for _, n in ipairs(CONFIG.RebuildTowers) do if n == name then return "rebuild" end end
  return Reg.learned[name]
end
Act.busy, Act.last = false, 0
function Act.run(fn)
  local guard = 0
  while Act.busy and guard < 600 do task.wait(0.05); guard += 1 end
  Act.busy = true
  local gap = CONFIG.ActGapMin + math.random() * CONFIG.ActGapJitter - (os.clock() - Act.last)
  if gap > 0 then task.wait(gap) end
  local ok, res = pcall(fn)
  Act.last = os.clock()
  Act.busy = false
  if not ok then wlog(tostring(res)); return false end
  return res
end
function Wave.set(n)
  if type(n) ~= "number" then return end
  n = math.floor(n)
  if n == Wave.current then return end
  Wave.current = n
  Wave.startClock = os.clock()
  log("wave " .. n)
end
function Wave.poll()
  local lbl = pgFind("Interface.GameInfoBar.Default.Wave.WaveText")
  local n = lbl and tonumber(tostring(lbl.Text):match("(%d+)"))
  if not n then return end
  if Wave.current < 0 or n > Wave.current or (os.clock() - Wave.lastWSC) > 100 then Wave.set(n) end
end
function Wave.sync()
  if os.clock() - (Wave.lastSync or 0) < 4 then return end
  Wave.lastSync = os.clock()
  pcall(Wave.poll)
end
Match.state, Match.map, Match.mode, Match.lives, Match.vote = nil, nil, nil, nil, nil
Match.ended, Match.endData = false, nil
Match.watchToken = 0
function Match.voting()
  local g = pgFind("Interface.MapVotingScreen")
  if not g then return false end
  return isVisible(g)
end
function Match.endedByGui()
  local g = pgFind("Interface.GameOverScreen")
  if not g or not isVisible(g) then return false end
  for _, d in ipairs(g:GetDescendants()) do
    if d:IsA("TextLabel") and d.Text ~= "" and isVisible(d) and Detector.resultFromText(d.Text) then
      return true
    end
  end
  return false
end
function Match.optionNames(st)
  local out = {}
  local o = type(st) == "table" and st.Options
  if type(o) == "table" then
    for _, v in ipairs(o) do
      local nm = type(v) == "string" and v or (type(v) == "table" and (v.Name or v.MapName or v[1]) or nil)
      if type(nm) == "string" then out[#out + 1] = nm end
    end
  end
  return out
end
function Match.fillFromGui()
  local info = pgFind("Interface.GameOverScreen.Main.InfoFrame")
  if not info then return end
  local m, d = info:FindFirstChild("Map"), info:FindFirstChild("Mode")
  if not Match.map and m and m:IsA("TextLabel") and m.Text ~= "" then Match.map = m.Text end
  if not Match.mode and d and d:IsA("TextLabel") and d.Text ~= "" then Match.mode = d.Text end
end
function Match.result()
  local g = pgFind("Interface.GameOverScreen")
  if g then
    for _, d in ipairs(g:GetDescendants()) do
      if d:IsA("TextLabel") and d.Text ~= "" then
        local r = Detector.resultFromText(d.Text)
        if r then return r, true end
      end
    end
  end
  if Match.lives ~= nil then return (Match.lives <= 0) and "defeat" or "victory", false end
  return "unknown", false
end
local function watching() return os.clock() < (Reg.watchUntil or 0) end
local function dump(v, d)
  d = d or 0
  if type(v) == "table" then
    if d >= 2 then return "{...}" end
    local out, n = {}, 0
    for k, x in pairs(v) do
      n += 1
      if n > 8 then out[#out + 1] = "..."; break end
      out[#out + 1] = tostring(k) .. "=" .. dump(x, d + 1)
    end
    return "{" .. table.concat(out, ",") .. "}"
  end
  return tostring(v)
end
local function onSpawnTimers(a)
  if watching() then log("diag timers: " .. dump(a)) end
  local e = type(a) == "table" and a[1]
  local id = type(e) == "table" and (e[1] or e.Hash) or e
  if type(id) ~= "number" or Reg.known[id] then return end
  Reg.known[id] = true
  local p = Net.popPending()
  if p then
    local tw = Reg.byNum[p.n]
    if tw then
      if tw.id then Reg.byId[tw.id] = nil end
      tw.id, tw.idAt = id, os.clock()
      Reg.byId[id] = p.n
      log("torre " .. p.n .. " (" .. tostring(tw.name) .. ") id=" .. id)
    end
  end
end
local function onUpgradeQueue(a)
  local e = type(a) == "table" and a[1]
  local id = type(e) == "table" and e.Hash
  if type(id) == "number" then
    Net.upAt[id] = os.clock()
    Recorder.confirmUp(id)
  end
end
local function onAlive(d)
  if type(d) ~= "table" then return end
  if d.IsAlive == false then Reg.watchUntil = os.clock() + 60 end
  if watching() then log("diag vida: " .. dump(d)) end
  local n = Reg.byId[d.Hash]
  local tw = n and Reg.byNum[n]
  if not tw or tw.sold then return end
  if d.IsAlive == false then
    tw.alive, tw.dead, tw.deadAt, tw.deathId = false, true, os.clock(), d.Hash
    log("torre " .. n .. " morreu (" .. tostring(tw.name) .. ")")
    if Recorder.active or Replayer.active then AutoReplace.schedule(tw) end
  elseif d.IsAlive == true and tw.dead and d.Hash == tw.deathId then
    local secs = os.clock() - (tw.deadAt or os.clock())
    tw.dead, tw.alive = false, true
    log(string.format("torre %d voltou sozinha após %.1fs (%s)", n, secs, tostring(tw.name)))
    if not Reg.kindOf(tw.name) then Reg.learn(tw.name, "auto") end
  end
end
function Net.setupMatch()
  Net.on("WaveStateChanged", function(d)
    if type(d) == "table" then Wave.lastWSC = os.clock(); Wave.set(d.WaveNumber) end
  end)
  Net.on("GameStateChanged", function(st, data)
    Match.state = st
    if st == "EndScreen" then
      Match.ended, Match.endAt = true, os.clock()
      Match.endData = type(data) == "table" and data or nil
    end
  end)
  Net.on("GameMapChanged", function(info) if type(info) == "table" and info.MapName then Match.map = info.MapName end end)
  Net.on("DifficultyChanged", function(d) if type(d) == "string" then Match.mode = d end end)
  Net.on("LivesChanged", function(_, b) if type(b) == "number" then Match.lives = b end end)
  Net.on("SpeedMultiplierChanged", function(m) if type(m) == "number" then Speed.mult = m end end)
  Net.on("MapVoteStateUpdate", function(st) if type(st) == "table" then Match.vote = st end end)
  Net.on("TowerSpawnTimersChanged", onSpawnTimers)
  Net.on("TowerUpgradeQueueUpdated", onUpgradeQueue)
  Net.on("TowerAliveStateChanged", onAlive)
  Net.on("TowerFactoryQueueUpdated", function(...)
    if watching() then log("diag fábrica: " .. dump({ ... })) end
  end)
end
-- ============================================================
--  SPEED (remote)
-- ============================================================
Speed.TO_MULT = { ["0.5x"] = 0.5, OFF = 1, ["1.5x"] = 1.5 }
function Speed.sanitize(mode)
  local m = trim(tostring(mode or "OFF")):lower()
  if m == "0.5x" or m == "0.5" then return "0.5x" end
  if m == "1.5x" or m == "1.5" then return "1.5x" end
  return "OFF"
end
function Speed.send(mode)
  if mode == "OFF" then return Net.fire("SoloToggleSpeedControl", false) end
  return Net.fire("SoloToggleSpeedControl", true, mode == "1.5x")
end
function Speed.setMode(mode, keepTries)
  mode = Speed.sanitize(mode)
  Speed.mode = mode
  if not keepTries then Speed.tries, Speed.warned = 0, false end
  if not IN_MATCH or Speed.busy then return false end
  Speed.busy = true
  Speed.lastTry = os.clock()
  local want = Speed.TO_MULT[mode]
  local ok = math.abs((Speed.mult or 1) - want) < 0.01
  if not ok then
    Speed.send(mode)
    local t0 = os.clock()
    while os.clock() - t0 < 3 do
      if math.abs((Speed.mult or 1) - want) < 0.01 then ok = true; break end
      task.wait(0.1)
    end
  end
  Speed.applied = ok
  Speed.busy = false
  Gui.refresh(true)
  return ok
end
function Speed.startEnforcer()
  Speed.alive = true
  task.spawn(function()
    while Speed.alive and not UNLOADED do
      task.wait(CONFIG.SpeedEnforceInterval)
      if IN_MATCH and Speed.mode ~= "OFF" and not Recorder.active and not Speed.busy and not Match.ended
        and (Match.state == "Running" or Wave.current >= 0) then
        local want = Speed.TO_MULT[Speed.mode]
        if math.abs((Speed.mult or 1) - want) > 0.01 and (os.clock() - Speed.lastTry) > CONFIG.SpeedRetryDelay then
          if Speed.tries < 4 then
            Speed.tries += 1
            task.spawn(Speed.setMode, Speed.mode, true)
          elseif not Speed.warned then
            Speed.warned = true
            Toast.show(Lang.t("speedFail"), 4)
          end
        end
      end
    end
  end)
end
-- ============================================================
--  AUTO SKIP (VIP) / LOADOUT (remotes)
-- ============================================================
function AutoSkip.set(on)
  if not IN_MATCH then return false end
  return Net.fire("RequestUpdateSetting", "AutoSkip", on == true)
end
function Loadout.apply(macro)
  if not IN_LOBBY or not macro or not macro.towers or #macro.towers == 0 then return false end
  local t = {}
  for i = 1, 6 do t[i] = macro.towers[i] or "" end
  return Net.fire("UpdateLoadout", t)
end
-- ============================================================
--  VIP (gamepass do Auto Skip)
-- ============================================================
function Vip.owns()
  local ok, res = pcall(function()
    return MarketplaceService:UserOwnsGamePassAsync(LocalPlayer.UserId, CONFIG.VipGamepassId)
  end)
  if not ok then
    log("checagem do VIP falhou: " .. tostring(res))
    return true
  end
  return res == true
end
local function macroUsesSkip(macro)
  for _, ev in ipairs(macro.events or {}) do
    if ev.type == "AUTOSKIP" and tostring(ev.data):sub(1, 1) == "1" then return true end
  end
  return false
end
-- ============================================================
--  AUTO CLAIM (lobby) — TRAVADO por enquanto
--  Escopo: missões, tier do battlepass e missões do battlepass.
--  (Recompensa diária e conquistas NÃO fazem parte.)
--  Auto Claim para apenas para niveis do passe por agora!
-- ============================================================
AutoClaim.enabled, AutoClaim.running = false, false
function AutoClaim.once()
  if not IN_LOBBY then return end
end
function AutoClaim.start()
  AutoClaim.running = true
  task.spawn(function()
    while AutoClaim.running and not UNLOADED do
      task.wait(CONFIG.AutoClaimInterval)
      if AutoClaim.enabled and IN_LOBBY and not Recorder.active then pcall(AutoClaim.once) end
    end
  end)
end
-- ============================================================
--  [WEBHOOK] NÍVEIS e TOTAIS DA SESSÃO
-- ============================================================
local function numFrom(text)
  local s = (tostring(text or ""):gsub(",", ""))
  return tonumber(s:match("(%d+)"))
end
local ACC_NAMES = {
  level = true, leveltext = true, levellabel = true, playerlevel = true,
  accountlevel = true, userlevel = true, lvl = true, lvltext = true,
}
local function nameMatches(ln, bp)
  local isBp = ln:find("pass", 1, true) or ln:find("tier", 1, true)
  if bp then return isBp and true or false end
  return (not isBp) and ACC_NAMES[ln] == true
end
local function pathHas(inst, words)
  local cur = inst.Parent
  while cur and cur ~= game do
    local n = cur.Name:lower()
    for _, w in ipairs(words) do
      if n:find(w, 1, true) then return true end
    end
    cur = cur.Parent
  end
  return false
end
function Levels.fromEndData(bp)
  local d = Match.endData
  if type(d) ~= "table" then return nil end
  for k, v in pairs(d) do
    if type(k) == "string" then
      local lk = k:lower()
      local isBp = lk:find("pass", 1, true) or lk:find("tier", 1, true)
      local isAcc = lk:find("level", 1, true) and not isBp
      if (bp and isBp) or ((not bp) and isAcc) then
        local x = v
        if type(v) == "table" then
          x = v[LocalPlayer.Name] or v[LocalPlayer.UserId] or v[tostring(LocalPlayer.UserId)]
        end
        if type(x) == "number" then return math.floor(x), "endData." .. k end
      end
    end
  end
  return nil
end
function Levels.fromPlayer(bp)
  for k, v in pairs(LocalPlayer:GetAttributes()) do
    local n = tonumber(v)
    if n and nameMatches(tostring(k):lower(), bp) then return math.floor(n), "atributo " .. tostring(k) end
  end
  local function check(inst)
    if inst:IsA("ValueBase") then
      local ok, val = pcall(function() return inst.Value end)
      local n = ok and tonumber(val)
      if n and nameMatches(inst.Name:lower(), bp) then return math.floor(n), inst:GetFullName() end
    end
    return nil
  end
  for _, c in ipairs(LocalPlayer:GetChildren()) do
    if c.ClassName ~= "PlayerGui" and c.ClassName ~= "Backpack" and c.ClassName ~= "PlayerScripts" then
      local v, src = check(c)
      if v then return v, src end
      for _, d in ipairs(c:GetDescendants()) do
        v, src = check(d)
        if v then return v, src end
      end
    end
  end
  return nil
end
function Levels.fromGui(bp)
  local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
  if not pg then return nil end
  for _, d in ipairs(pg:GetDescendants()) do
    if d:IsA("TextLabel") then
      local n = numFrom(d.Text)
      if n then
        local ln = d.Name:lower()
        local okLbl
        if bp then
          okLbl = pathHas(d, { "pass" }) and (ln:find("level", 1, true) or ln:find("current", 1, true))
        else
          okLbl = ACC_NAMES[ln] and not pathHas(d, { "pass", "tier", "tower", "unit", "upgrade", "shop" })
        end
        if okLbl then return n, d:GetFullName() end
      end
    end
  end
  return nil
end
function Levels.read(bp)
  local v, src = Levels.fromEndData(bp)
  if not v then v, src = Levels.fromPlayer(bp) end
  if not v then v, src = Levels.fromGui(bp) end
  return v, src
end
function Levels.update()
  local acc, s1 = Levels.read(false)
  local bpl, s2 = Levels.read(true)
  if acc and tostring(acc) ~= Cfg.get("acc_level", "") then
    Cfg.set("acc_level", acc)
    log("nível da conta: " .. acc .. " (" .. tostring(s1) .. ")")
  end
  if bpl and tostring(bpl) ~= Cfg.get("bp_level", "") then
    Cfg.set("bp_level", bpl)
    log("nível do passe: " .. bpl .. " (" .. tostring(s2) .. ")")
  end
  return acc or tonumber(Cfg.get("acc_level", "")), bpl or tonumber(Cfg.get("bp_level", ""))
end
function Session.get()
  return tonumber(Cfg.get("sess_gold", "0")) or 0, tonumber(Cfg.get("sess_crystals", "0")) or 0
end
function Session.reset()
  Cfg.set("sess_gold", 0)
  Cfg.set("sess_crystals", 0)
end
function Session.add(gold, crystals)
  local g, c = Session.get()
  Cfg.set("sess_gold", g + (tonumber(gold) or 0))
  Cfg.set("sess_crystals", c + (tonumber(crystals) or 0))
end
-- ============================================================
--  WEBHOOK — EDITE O EMBED AQUI
--  Fim de partida = Webhook.finish (título, descrição, fields)
--  Início de partida = Webhook.begin / Webhook.base
--  Textos PT/EN = STRINGS.pt / STRINGS.en (chaves wh*)
-- ============================================================
Webhook.matchActive, Webhook.resultSent, Webhook.startedAt = false, false, 0
function Webhook.load() Webhook.url = trim(Cfg.get("webhook", "")) end
function Webhook.getUrl() return Webhook.url or "" end
function Webhook.setUrl(url) Webhook.url = trim(url or ""); Cfg.set("webhook", Webhook.url) end
function Webhook.post(embed)
  local url = Webhook.getUrl()
  local req = request or http_request
  if url == "" or not req then return end
  local payload = { embeds = { embed } }
  task.spawn(function()
    local ok, res = pcall(req, {
      Url = url, Method = "POST", Headers = { ["Content-Type"] = "application/json" },
      Body = HttpService:JSONEncode(payload),
    })
    if not ok or (type(res) == "table" and res.StatusCode and res.StatusCode >= 300) then
      wlog("webhook falhou: " .. tostring(ok and res and res.StatusCode or res))
    end
  end)
end
function Webhook.send(kind, color, fields)
  Webhook.post({
    title = "Auto Farm — " .. kind, color = color, fields = fields,
    footer = { text = "LGM " .. CONFIG.Version }, timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
  })
end
function Webhook.base(macro)
  local missing = {}
  local function v(x, label)
    if x == nil or x == "" or x == "N/A" then missing[#missing + 1] = label; return "N/A" end
    return tostring(x)
  end
  local fields = {
    { name = "Map", value = v(Match.map or macro.map, "Map"), inline = true },
    { name = "Mode", value = v(Match.mode or macro.mode, "Mode"), inline = true },
    { name = "Wave", value = Wave.current >= 0 and tostring(Wave.current) or v(nil, "Wave"), inline = true },
    { name = "Macro", value = tostring(macro.name or "?"), inline = true },
    { name = "Speed", value = Speed.mode, inline = true },
  }
  return fields, missing
end
function Webhook.begin(macro)
  Webhook.matchActive, Webhook.resultSent, Webhook.startedAt = true, false, os.clock()
  local fields, missing = Webhook.base(macro)
  if #missing > 0 then fields[#fields + 1] = { name = "⚠ Faltando", value = table.concat(missing, ", "), inline = false } end
  Webhook.send("Match Start", 0x5865F2, fields)
end
function Webhook.guiReward(key)
  local g = pgFind("Interface.GameOverScreen")
  if not g then return nil end
  for _, d in ipairs(g:GetDescendants()) do
    if d:IsA("TextLabel") and d.Name:lower():find(key, 1, true) then
      local n = numFrom(d.Text)
      if n then return n end
    end
  end
  return nil
end
local function fmtNum(n)
  if type(n) ~= "number" then return "N/A" end
  local s = tostring(math.floor(n + 0.5))
  local k
  repeat
    s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
  until k == 0
  return s
end
-- [WEBHOOK] embed de fim de partida — EDITE O LAYOUT AQUI
function Webhook.finish(macro, result, sure)
  if Webhook.resultSent or not Webhook.matchActive then return end
  Webhook.resultSent = true
  Match.fillFromGui()
  local L, me = Lang.t, LocalPlayer.Name
  local d = Match.endData
  if DEBUG then
    if type(d) == "table" then
      for k, v in pairs(d) do log("endData." .. tostring(k) .. " = " .. dump(v)) end
    else
      log("endData ausente (recompensas só pela GUI)")
    end
  end
  local function pick(key)
    local m = d and d[key]
    if type(m) ~= "table" then return nil end
    local v = m[me]
    if v == nil then v = m[LocalPlayer.UserId] end
    if v == nil then v = m[tostring(LocalPlayer.UserId)] end
    return tonumber(v)
  end
  local gold, xp, crystals = pick("PlayerNameToGoldMap"), pick("PlayerNameToXPMap"), pick("PlayerNameToBaseCrystalsMap")
  if gold == nil then gold = Webhook.guiReward("gold") end
  if xp == nil then xp = Webhook.guiReward("xp") end
  if crystals == nil then crystals = Webhook.guiReward("crystal") end
  Session.add(gold, crystals)
  local sGold, sCrystals = Session.get()
  local accLevel, bpLevel = Levels.update()
  local function v(x)
    if x == nil or x == "" or x == "N/A" then return "N/A" end
    return tostring(x)
  end
  local statusTxt = Recorder.active and L("whStRec") or (Replayer.active and L("whStReplay") or L("whStIdle"))
  local resultTxt = (result == "victory" and L("whWin")) or (result == "defeat" and L("whLose")) or L("whEnd")
  local resultLine = resultTxt .. (sure and "" or (" (" .. L("whUnsure") .. ")"))
  local secs = (d and type(d.TimeElapsed) == "number") and d.TimeElapsed or (os.clock() - Webhook.startedAt)
  secs = math.max(0, math.floor(secs))
  local timeTxt = string.format("%dm %ds", math.floor(secs / 60), secs % 60)
  local sep = "┃ "
  local overview = table.concat({
    sep .. L("whStatus") .. ": " .. statusTxt,
    sep .. L("whMode") .. ": " .. v(Match.mode or macro.mode),
    sep .. L("whMap") .. ": " .. v(Match.map or macro.map),
    sep .. L("whAccLevel") .. ": " .. (accLevel and tostring(accLevel) or "N/A"),
    sep .. L("whBpLevel") .. ": " .. (bpLevel and tostring(bpLevel) or "N/A"),
  }, "\n")
  local rewards = string.format("%s: %s | %s: %s | %s: %s",
    L("whGold"), fmtNum(gold), L("whCrystals"), fmtNum(crystals), L("whXP"), fmtNum(xp))
  local totals = string.format("%s: %s | %s: %s", L("whGold"), fmtNum(sGold), L("whCrystals"), fmtNum(sCrystals))
  local color = 0x5865F2
  if result == "victory" then color = 0x00E682 elseif result == "defeat" then color = 0xFF3B3B end
  Webhook.post({
    title = "Auto Farm — " .. resultTxt,
    description = me,
    color = color,
    fields = {
      { name = L("whOverview"), value = overview, inline = false },
      { name = L("whRewards"), value = rewards, inline = false },
      { name = L("whSession"), value = totals, inline = false },
      { name = L("whState"), value = L("whReturning"), inline = false },
      { name = L("whResult"), value = resultLine, inline = false },
      { name = L("whTime"), value = timeTxt, inline = false },
    },
    footer = { text = "LGM " .. CONFIG.Version },
    timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
  })
  Webhook.matchActive = false
end
-- ============================================================
--  LOBBY (remotes)
-- ============================================================
Lobby.party = nil
function Lobby.setup()
  Net.on("PartyDataUpdate", function(d) if type(d) == "table" then Lobby.party = d end end)
end
local function abort() return (not Replayer.active) or Replayer.stopFlag or UNLOADED end
-- ============================================================
--  [READY] DESATIVADO — estava atrasando lobby e votação.
--  Mantido no arquivo mas sem chamada em Replayer.cycle.
-- ============================================================
function Ready.wait()
  if Ready.doneJob == game.JobId then return true end
  local t0 = os.clock()
  local function left() return CONFIG.ReadyMaxWait - (os.clock() - t0) end
  Toast.show(Lang.t("waitLoad"), 3)
  while not game:IsLoaded() and left() > 0 and not abort() do task.wait(0.25) end
  if abort() then return false end
  local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", math.max(left(), 1))
  if not pg then log("ready: sem PlayerGui"); return not abort() end
  if IN_MATCH then
    pg:WaitForChild("Interface", clamp(left(), 1, 15))
  end
  if abort() then return false end
  if IN_LOBBY then
    local t = os.clock()
    while os.clock() - t < 15 and left() > 0 and not abort() do
      local ch = LocalPlayer.Character
      if ch and ch:FindFirstChild("HumanoidRootPart") then break end
      task.wait(0.25)
    end
  end
  local need = IN_LOBBY
    and { "ClientChangePartyTypeRequest", "ClientChangePartyMapRequest", "ClientStartGameRequest" }
    or { "MapOverride", "MapVoteCast", "MapVoteReady", "PlaceTower" }
  local root = Net.root()
  if root then
    local t = os.clock()
    for _, n in ipairs(need) do
      while not root:FindFirstChild(n) and os.clock() - t < 20 and left() > 0 and not abort() do task.wait(0.25) end
    end
  end
  if abort() then return false end
  local function loadingVisible()
    for _, g in ipairs(pg:GetChildren()) do
      if g:IsA("ScreenGui") and g.Enabled then
        local n = g.Name:lower()
        if n:find("loading", 1, true) or n:find("loadscreen", 1, true) then return true end
      end
    end
    return false
  end
  local tl = os.clock()
  while loadingVisible() and os.clock() - tl < 15 and left() > 0 and not abort() do task.wait(0.3) end
  local last, stable, ts = -1, 0, os.clock()
  while stable < 1.5 and os.clock() - ts < 6 and left() > 0 and not abort() do
    local c = #pg:GetDescendants()
    if c == last then stable = stable + 0.5 else stable = 0; last = c end
    task.wait(0.5)
  end
  if IN_LOBBY then
    local tp = os.clock()
    while not Lobby.party and os.clock() - tp < 8 and left() > 0 and not abort() do task.wait(0.25) end
    log("ready: party", Lobby.party and "ok" or "sem dados (seguindo)")
  end
  if abort() then return false end
  task.wait(IN_LOBBY and CONFIG.ReadySettleLobby or CONFIG.ReadySettleMatch)
  if abort() then return false end
  Ready.doneJob = game.JobId
  log(string.format("ready: pronto em %.1fs", os.clock() - t0))
  return true
end
-- [FIX-VOTO] lobby sem espera de loading: só garante remotes (máx 3s) e tenta na hora.
-- Se a party não responde, tenta de novo em 5s (antes era 40s parado).
function Lobby.start(macro)
  local raw = trim(macro.mode or "")
  local diff = Detector.normalizeMode(raw)
  local sendName
  if diff then
    sendName = Detector.serverName(diff)
  elseif raw ~= "" and raw:lower() ~= "n/a" then
    sendName = raw
  else
    sendName = "Intermediate"
  end
  log("modo enviado: " .. sendName)
  for _, n in ipairs({ "ClientChangePartyTypeRequest", "ClientChangePartyMapRequest", "ClientStartGameRequest" }) do
    local t = os.clock()
    while not (Net.root() and Net.root():FindFirstChild(n)) and os.clock() - t < 3 and not abort() do task.wait(0.2) end
  end
  for attempt = 1, 6 do
    if abort() then return false end
    log("lobby tentativa " .. attempt .. " | party: " .. dump(Lobby.party and Lobby.party.Matchmaking))
    Net.fire("ClientChangePartyTypeRequest", "Party"); task.wait(0.5)
    Net.fire("ClientChangePartyMapRequest", sendName); task.wait(0.5)
    Net.fire("ClientStartGameRequest")
    local t0, started = os.clock(), false
    while os.clock() - t0 < 15 and not abort() do
      local mm = Lobby.party and Lobby.party.Matchmaking
      if mm and mm.State and mm.State ~= "Inactive" then started = true; break end
      task.wait(0.3)
    end
    local w0 = os.clock()
    if not Lobby.party then
      log("lobby: sem dados da party, tentando de novo em 5s")
      while os.clock() - w0 < 5 and not abort() do task.wait(0.5) end
    elseif started then
      while os.clock() - w0 < 45 and not abort() do
        local mm = Lobby.party and Lobby.party.Matchmaking
        if mm and mm.State == "Inactive" then break end
        task.wait(0.5)
      end
    else
      log("lobby: servidor ignorou o start, tentando de novo")
      task.wait(1)
    end
  end
  return false
end
-- ============================================================
--  CODEC (argumentos de habilidades com mira)
-- ============================================================
local Codec = {}
local function esc(s)
  return (tostring(s):gsub("[^%w%.%-]", function(c) return string.format("%%%02X", c:byte()) end))
end
local function unesc(s)
  return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end
local function fnum(n) return string.format("%.5f", n) end
local function okNum(n) return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge end
local function colon(s)
  local t = {}
  for p in (s .. ":"):gmatch("([^:]*):") do t[#t + 1] = p end
  return t
end
function Codec.enc(v, nested)
  local t = typeof(v)
  if t == "nil" then return "z" end
  if t == "boolean" then return v and "b:1" or "b:0" end
  if t == "number" then
    if okNum(v) then return "n:" .. fnum(v) end
    return "z", true
  end
  if t == "string" then return "s:" .. esc(v) end
  if t == "Vector3" then return string.format("v3:%s:%s:%s", fnum(v.X), fnum(v.Y), fnum(v.Z)) end
  if t == "Vector2" then return string.format("v2:%s:%s", fnum(v.X), fnum(v.Y)) end
  if t == "CFrame" then
    local p, r, u = v.Position, v.RightVector, v.UpVector
    return string.format("cf:%s:%s:%s:%s:%s:%s:%s:%s:%s",
      fnum(p.X), fnum(p.Y), fnum(p.Z), fnum(r.X), fnum(r.Y), fnum(r.Z), fnum(u.X), fnum(u.Y), fnum(u.Z))
  end
  if t == "table" then
    if nested then return "z", true end
    local parts, bad = {}, false
    for k, x in pairs(v) do
      local kt = type(k)
      if kt == "string" or kt == "number" then
        local ek = Codec.enc(k, true)
        local ex, b = Codec.enc(x, true)
        if b then bad = true end
        parts[#parts + 1] = ek .. "=" .. ex
      else
        bad = true
      end
    end
    return "t:" .. table.concat(parts, "&"), bad
  end
  return "z", true
end
function Codec.dec(tok)
  if not tok or tok == "" or tok == "z" then return nil end
  local tag, rest = tok:match("^(%w+):(.*)$")
  if not tag then return nil end
  if tag == "b" then return rest == "1" end
  if tag == "n" then return tonumber(rest) end
  if tag == "s" then return unesc(rest) end
  if tag == "t" then
    local out = {}
    for entry in (rest .. "&"):gmatch("([^&]*)&") do
      if entry ~= "" then
        local k, v = entry:match("^([^=]*)=(.*)$")
        local dk = k and Codec.dec(k)
        if dk ~= nil then out[dk] = Codec.dec(v) end
      end
    end
    return out
  end
  local p = colon(rest)
  local nums = {}
  for i, x in ipairs(p) do
    nums[i] = tonumber(x)
    if nums[i] == nil then return nil end
  end
  if tag == "v3" and #nums == 3 then return Vector3.new(nums[1], nums[2], nums[3]) end
  if tag == "v2" and #nums == 2 then return Vector2.new(nums[1], nums[2]) end
  if tag == "cf" and #nums == 9 then
    local ok, cf = pcall(CFrame.fromMatrix,
      Vector3.new(nums[1], nums[2], nums[3]),
      Vector3.new(nums[4], nums[5], nums[6]),
      Vector3.new(nums[7], nums[8], nums[9]))
    if ok then return cf end
  end
  return nil
end
function Codec.decList(s)
  local toks = {}
  for tk in (tostring(s or "") .. "~"):gmatch("([^~]*)~") do toks[#toks + 1] = tk end
  local out = { n = #toks }
  for i, tk in ipairs(toks) do out[i] = Codec.dec(tk) end
  return out
end
-- ============================================================
--  RECORDER (espiona remotes via __namecall)
-- ============================================================
Recorder.active, Recorder.events, Recorder.handlers = false, {}, {}
local function fmtMult() return string.format("%.2f", Speed.mult or 1) end
function Recorder.add(typ, data)
  local ev = { wave = math.max(Wave.current, 0), t = os.clock() - Wave.startClock, type = typ, data = data or "" }
  Recorder.events[#Recorder.events + 1] = ev
  return ev
end
Recorder.handlers.PlaceTower = function(first, name, pos, rot)
  if type(name) ~= "string" or typeof(pos) ~= "Vector3" then return end
  local n = Reg.nextNum
  Reg.nextNum = n + 1
  local ev = Recorder.add("PLACE", string.format("%d,%s,%.4f,%.4f,%.4f,%s,%s", n, name, pos.X, pos.Y, pos.Z, tostring(rot or 0), fmtMult()))
  ev.n, ev.tname = n, name
  Reg.add({ n = n, name = name, pos = pos, rot = rot or 0, ups = {}, alive = true })
  Net.pushPending(n)
  if not Recorder.loggedArg1 then
    Recorder.loggedArg1 = true
    local a1, c1, t1 = first, os.clock(), tick()
    task.defer(function()
      local okS, st = pcall(function() return Workspace:GetServerTimeNow() end)
      log("PlaceTower arg1:", typeof(a1), tostring(a1), "| os.clock:", c1, "| tick:", t1, "| servidor:", okS and st or "?")
    end)
  end
end
Recorder.handlers.TowerUpgradeRequest = function(id, path, qty)
  local n = Reg.byId[id]
  if not n then Recorder.unknown += 1; return end
  local ev = Recorder.add("UPGRADE", string.format("%d,%d,%d,%s", n, tonumber(path) or 1, tonumber(qty) or 1, fmtMult()))
  ev.up = { tonumber(path) or 1, tonumber(qty) or 1 }
  local q = Recorder.upQ[id]
  if not q then q = {}; Recorder.upQ[id] = q end
  q[#q + 1] = ev
end
Recorder.handlers.SellTower = function(id)
  local n = Reg.byId[id]
  if not n then Recorder.unknown += 1; return end
  Recorder.add("SELL", string.format("%d,%s", n, fmtMult()))
  local tw = Reg.byNum[n]
  if tw then tw.sold = true end
end
Recorder.handlers.ChangeQueryType = function(id, idx)
  local n = Reg.byId[id]
  if not n then Recorder.unknown += 1; return end
  Recorder.add("TARGET", string.format("%d,%d,%s", n, tonumber(idx) or 0, fmtMult()))
  local tw = Reg.byNum[n]
  if tw then tw.target = tonumber(idx) or 0 end
end
Recorder.handlers.TowerUseAbilityRequest = function(id, idx, ...)
  local n = Reg.byId[id]
  if not n then Recorder.unknown += 1; return end
  local extra = table.pack(...)
  local last = 0
  for i = 1, extra.n do
    if extra[i] ~= nil then last = i end
  end
  local toks, badType = {}, nil
  for i = 1, last do
    local s, bad = Codec.enc(extra[i])
    toks[i] = s
    if bad then badType = typeof(extra[i]) end
  end
  local a = tonumber(idx) or 1
  if last == 0 then
    Recorder.add("ABILITY", string.format("%d,%d,%s", n, a, fmtMult()))
    log("habilidade gravada: torre " .. n)
  else
    local joined = table.concat(toks, "~")
    Recorder.add("ABILITY", string.format("%d,%d,%s,%s", n, a, joined, fmtMult()))
    log("habilidade com mira gravada: torre " .. n .. " args=" .. joined)
    if badType then log("AVISO: argumento de habilidade não suportado (" .. tostring(badType) .. ")") end
  end
end
Recorder.handlers.RequestUpdateSetting = function(key, val)
  if key ~= "AutoSkip" then return end
  local on = (val == true)
  if Recorder.skipFirst == nil then Recorder.skipFirst = on end
  Recorder.skipOn = on
  Recorder.add("AUTOSKIP", string.format("%d,%s", on and 1 or 0, fmtMult()))
  log(on and "AutoSkip ligado (gravado)" or "AutoSkip desligado (gravado)")
end
Recorder.handlers.SkipWaveVoteCast = function(v)
  if v ~= true then return end
  if Recorder.skipOn then return end
  local w = math.max(Wave.current, 0)
  if Recorder.skipWaves[w] then return end
  Recorder.skipWaves[w] = true
  Recorder.add("SKIP", string.format("1,%s", fmtMult()))
  log("skip manual gravado: wave " .. w)
end
function Recorder.spy(remote, ...)
  if not Recorder.active then return end
  local h = Recorder.handlers[remote.Name]
  if h then h(...) end
end
function Recorder.confirmUp(id)
  if not Recorder.active then return end
  local q = Recorder.upQ[id]
  local ev = q and table.remove(q, 1)
  if ev then
    ev.ok = true
    Recorder.confirmed += 1
    local n = Reg.byId[id]
    local tw = n and Reg.byNum[n]
    if tw and ev.up then tw.ups[#tw.ups + 1] = ev.up end
  end
end
local function installSpy()
  if not (hookmetamethod and getnamecallmethod and checkcaller and newcclosure) then return false end
  local S = G.TDX_SPY
  if not S then S = {}; G.TDX_SPY = S end
  if S.job ~= game.JobId or not S.installed then
    local ok = pcall(function()
      local old
      old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
        if S.active then
          local m = getnamecallmethod()
          if (m == "FireServer" or m == "InvokeServer") and not checkcaller() then
            local fn = S.fn
            if fn then pcall(fn, self, ...) end
          end
        end
        return old(self, ...)
      end))
    end)
    if not ok then return false end
    S.installed, S.job = true, game.JobId
  end
  S.fn = Recorder.spy
  return true
end
function Recorder.start()
  if Recorder.active then return end
  if not IN_MATCH then Toast.show(Lang.t("needMatch"), 3); return end
  if not installSpy() then Toast.show(Lang.t("hookMissing"), 4); return end
  if Replayer.active then Replayer.stop() end
  Reg.reset()
  Recorder.events, Recorder.upQ, Recorder.unknown, Recorder.confirmed = {}, {}, 0, 0
  Recorder.skipFirst, Recorder.skipOn, Recorder.skipWaves = nil, false, {}
  Recorder.startWave = math.max(Wave.current, 0)
  Recorder.loggedArg1 = false
  Net.pendQ = {}
  Recorder.active = true
  G.TDX_SPY.active = true
  Toast.show(Lang.t("recStarted"), 2.5)
  Gui.refresh(true)
end
function Recorder.stop()
  if not Recorder.active then return end
  Recorder.active = false
  if G.TDX_SPY then G.TDX_SPY.active = false end
  local firstAuto
  for i, ev in ipairs(Recorder.events) do
    if ev.type == "AUTOSKIP" then firstAuto = i; break end
  end
  local events, towers, seen = {}, {}, {}
  for i, ev in ipairs(Recorder.events) do
    local keep = true
    if ev.type == "PLACE" then
      local tw = Reg.byNum[ev.n]
      if not tw or not tw.id then keep = false end
    elseif ev.type == "UPGRADE" and Recorder.confirmed > 0 and not ev.ok then
      keep = false
    elseif ev.type == "SKIP" and Recorder.skipFirst == false and (not firstAuto or i < firstAuto) then
      keep = false
    end
    if keep then
      events[#events + 1] = ev
      if ev.type == "PLACE" and ev.tname and not seen[ev.tname] then
        seen[ev.tname] = true
        towers[#towers + 1] = ev.tname
      end
    end
  end
  if Recorder.unknown > 0 then Toast.show(Lang.t("unknownTower"), 4) end
  if #events == 0 then
    Toast.show(Lang.t("emptyRec"), 2.5)
    Gui.refresh(true)
    return
  end
  if Recorder.skipFirst == false then
    table.insert(events, 1, { wave = Recorder.startWave, t = 0, type = "AUTOSKIP", data = "1," .. fmtMult() })
  end
  Match.fillFromGui()
  local mode = Match.mode or "N/A"
  mode = Detector.normalizeMode(mode) or mode
  local macro = {
    map = Match.map or "N/A", mode = mode, towers = towers,
    startWave = Recorder.startWave, waves = math.max(Wave.current, 0), events = events,
  }
  local name = Store.saveMacro(macro)
  Toast.show(Lang.t("savedMacro") .. ": " .. name, 2.5)
  Gui.refresh(true)
  Gui.refreshMacros()
end
-- ============================================================
--  REPLAYER
-- ============================================================
Replayer.active, Replayer.stopFlag, Replayer.running, Replayer.token = false, false, false, 0
Replayer.warned = {}
Replayer.skipOn = false
local function warnOnce(key, msg, dur)
  if Replayer.warned[key] then return end
  Replayer.warned[key] = true
  Toast.show(msg, dur or 4)
end
local function retryDelay(n)
  return math.min(CONFIG.ReplaceRetry * 1.5 ^ (n - 1), 2) + rand(0, 0.25)
end
-- [FIX-VOTO] guarda o retorno do servidor para aparecer no log do place
function Replayer.placeOnce(tw)
  return Act.run(function()
    local startAt = os.clock()
    tw.idAt = 0
    local entry = Net.pushPending(tw.n)
    local ok, res = Net.invoke("PlaceTower", os.clock(), tw.name, tw.pos, tw.rot or 0)
    if not (ok and res == true) then
      Net.dropPending(entry)
      Replayer.lastPlaceErr = "ok=" .. tostring(ok) .. " res=" .. tostring(res)
      return false
    end
    while os.clock() - startAt < CONFIG.PlaceConfirmWait do
      if tw.idAt >= startAt then return true end
      task.wait(0.1)
    end
    warnOnce("id", Lang.t("idMissing"), 5)
    return true
  end)
end
function Replayer.waitId(tw)
  local t0 = os.clock()
  while not tw.id and not abort() and not Match.ended and os.clock() - t0 < 10 do task.wait(0.2) end
  return tw.id ~= nil
end
function Replayer.place(tw, maxWait, halt)
  halt = halt or abort
  local spent, attempt, lastLog = 0, 0, 0
  while not halt() and not Match.ended do
    local a = os.clock()
    if Replayer.placeOnce(tw) then return true end
    attempt += 1
    local d = retryDelay(attempt)
    spent = spent + (os.clock() - a) + d
    if attempt == 1 or os.clock() - lastLog > 15 then
      lastLog = os.clock()
      log(string.format("colocar %s falhou (tentativa %d) [%s] — aguardando", tostring(tw.name), attempt, tostring(Replayer.lastPlaceErr or "?")))
    end
    if spent > maxWait then return false end
    task.wait(d)
  end
  return false
end
function Replayer.upgradeOnce(tw, path, qty)
  return Act.run(function()
    local t0 = os.clock()
    Net.fire("TowerUpgradeRequest", tw.id, path, qty)
    while os.clock() - t0 < CONFIG.UpgradeConfirmWait do
      if (Net.upAt[tw.id] or 0) >= t0 then return true end
      task.wait(0.1)
    end
    return false
  end)
end
function Replayer.upgrade(tw, path, qty, maxWait, halt)
  halt = halt or abort
  local spent, attempt, lastLog = 0, 0, 0
  while not halt() and not Match.ended do
    local a = os.clock()
    if Replayer.upgradeOnce(tw, path, qty) then return true end
    attempt += 1
    local d = retryDelay(attempt)
    spent = spent + (os.clock() - a) + d
    if attempt == 1 or os.clock() - lastLog > 15 then
      lastLog = os.clock()
      log(string.format("upgrade da torre %d sem confirmação (tentativa %d)", tw.n, attempt))
    end
    if spent > maxWait then return false end
    task.wait(d)
  end
  return false
end
function Replayer.ability(tw, idx, args)
  args = args or { n = 4 }
  local cnt = math.max(args.n or 0, 4)
  for attempt = 1, 12 do
    if abort() or Match.ended then return false end
    local done = Act.run(function()
      local ok, res = Net.invoke("TowerUseAbilityRequest", tw.id, idx, table.unpack(args, 1, cnt))
      return ok and res == true
    end)
    if done then return true end
    task.wait(retryDelay(attempt))
  end
  return false
end
function Replayer.waitAlive(tw)
  local t0 = os.clock()
  while not abort() and os.clock() - t0 < 180 do
    if tw.sold then return false end
    if tw.alive then return true end
    if not tw.dead and not tw.replacing then return false end
    if not AutoReplace.enabled and not Reg.kindOf(tw.name) then return false end
    task.wait(0.3)
  end
  return false
end
function Replayer.exec(ev)
  local f = split(ev.data)
  local typ = ev.type
  if typ == "AUTOSKIP" then
    local on = (f[1] == "1")
    Replayer.skipOn = on
    Act.run(function() return AutoSkip.set(on) end)
    return
  end
  if typ == "SKIP" then
    if not Replayer.skipOn then Act.run(function() return Net.fire("SkipWaveVoteCast", true) end) end
    return
  end
  if typ == "PLACE" then
    local n, x, y, z = tonumber(f[1]), tonumber(f[3]), tonumber(f[4]), tonumber(f[5])
    if not (n and f[2] and x and y and z) then log("PLACE inválido no macro, ignorado"); return end
    local tw = { n = n, name = f[2], pos = Vector3.new(x, y, z), rot = tonumber(f[6]) or 0, ups = {}, alive = false }
    Reg.add(tw)
    if Replayer.place(tw, 90) then tw.alive = true
    elseif not abort() then Toast.show(Lang.t("placeFail") .. tw.name, 3) end
    return
  end
  local n = tonumber(f[1])
  local tw = n and Reg.byNum[n]
  if not tw then log("evento " .. typ .. " ignorado: torre " .. tostring(n) .. " não existe no replay"); return end
  if not Replayer.waitAlive(tw) then
    log("evento " .. typ .. " ignorado: torre " .. n .. " (" .. tostring(tw.name) .. ") não está viva")
    return
  end
  if not tw.id and not Replayer.waitId(tw) then
    log("evento " .. typ .. " ignorado: torre " .. n .. " sem ID")
    return
  end
  if typ == "UPGRADE" then
    local path, qty = tonumber(f[2]), tonumber(f[3])
    if path and qty then
      if Replayer.upgrade(tw, path, qty, 90) then tw.ups[#tw.ups + 1] = { path, qty }
      else log("upgrade da torre " .. n .. " desistido") end
    end
  elseif typ == "SELL" then
    Act.run(function() return Net.fire("SellTower", tw.id) end)
    tw.sold, tw.alive = true, false
  elseif typ == "TARGET" then
    local idx = tonumber(f[2])
    if idx then
      Act.run(function() return Net.fire("ChangeQueryType", tw.id, idx) end)
      tw.target = idx
    end
  elseif typ == "ABILITY" then
    local args
    if #f >= 4 and f[3] ~= "" then args = Codec.decList(f[3]) end
    Replayer.ability(tw, tonumber(f[2]) or 1, args)
  end
end
function Replayer.runGuarded(ev)
  local done = false
  local th = task.spawn(function()
    local ok, err = pcall(Replayer.exec, ev)
    if not ok then wlog("erro no evento " .. tostring(ev.type) .. ": " .. tostring(err)) end
    done = true
  end)
  local t0 = os.clock()
  while not done do
    if abort() or Match.ended then
      pcall(task.cancel, th)
      Act.busy = false
      return false
    end
    if os.clock() - t0 > CONFIG.EventTimeout then
      log("evento travado por " .. CONFIG.EventTimeout .. "s (" .. tostring(ev.type) .. ") — cancelado, seguindo")
      pcall(task.cancel, th)
      Act.busy = false
      return false
    end
    task.wait(0.1)
  end
  return true
end
function Replayer.runEvents(macro)
  local total = #macro.events
  for i, ev in ipairs(macro.events) do
    if abort() or Match.ended then return end
    while Wave.current < ev.wave and not abort() and not Match.ended do
      Wave.sync()
      task.wait(0.2)
    end
    while not abort() and not Match.ended and Wave.current == ev.wave do
      local need = ev.t * (ev.mult or 1) / math.max(Speed.mult or 1, 0.1)
      if os.clock() - Wave.startClock >= need then break end
      task.wait(0.05)
    end
    if abort() or Match.ended then return end
    task.wait(rand(CONFIG.JitterMin, CONFIG.JitterMax))
    if abort() or Match.ended then return end
    log(string.format("evento %d/%d: %s (wave %d)", i, total, ev.type, ev.wave))
    Replayer.runGuarded(ev)
  end
end
-- ============================================================
--  AUTO REPLACE
-- ============================================================
AutoReplace.running = false
function AutoReplace.waitFor(tw)
  local k = Reg.kindOf(tw.name)
  if k == "rebuild" then return CONFIG.RebuildWait end
  if k then return CONFIG.ReviveWait end
  return CONFIG.ReplaceDelay
end
function AutoReplace.job(tw, gen)
  local function halt()
    return UNLOADED or Match.ended or Reg.gen ~= gen or not tw.dead
      or not (Recorder.active or (Replayer.active and not Replayer.stopFlag))
  end
  if Replayer.place(tw, math.huge, halt) then
    for _, u in ipairs(tw.ups) do
      if halt() then break end
      Replayer.upgrade(tw, u[1], u[2], math.huge, halt)
    end
    if not halt() and tw.target and tw.id then
      Act.run(function() return Net.fire("ChangeQueryType", tw.id, tw.target) end)
    end
    tw.dead, tw.alive = false, true
    log("torre " .. tw.n .. " recolocada")
  end
  tw.replacing = false
end
function AutoReplace.schedule(tw)
  local mark = tw.deadAt
  if not mark or tw.sched == mark then return end
  tw.sched = mark
  local gen = Reg.gen
  local delay = math.max(0, AutoReplace.waitFor(tw) - (os.clock() - mark))
  task.delay(delay, function()
    tw.sched = nil
    if UNLOADED or Reg.gen ~= gen or Match.ended then return end
    if not tw.dead or tw.sold or tw.replacing or tw.deadAt ~= mark then return end
    if not AutoReplace.enabled or not (Recorder.active or (Replayer.active and not Replayer.stopFlag)) then return end
    tw.replacing = true
    task.spawn(AutoReplace.job, tw, gen)
  end)
end
function AutoReplace.rescan()
  for _, tw in ipairs(Reg.order) do
    if tw.dead and not tw.replacing and not tw.sold then AutoReplace.schedule(tw) end
  end
end
function Match.startEndWatch()
  Match.watchToken += 1
  local my = Match.watchToken
  task.spawn(function()
    local hits = 0
    while not UNLOADED and Match.watchToken == my and not Match.ended and not abort() do
      task.wait(1.5)
      if pcall(Match.endedByGui) and Match.endedByGui() then hits += 1 else hits = 0 end
      if hits >= 2 then
        Match.ended, Match.endAt = true, os.clock()
        log("fim de partida detectado pela GUI")
      end
    end
  end)
end
function Match.chooseMap(target)
  local function vf(name, ...)
    local ok = Net.fire(name, ...)
    if not ok then log("remote falhou: " .. name) end
    return ok
  end
  if not target or target == "" or target == "N/A" then
    vf("MapVoteReady")
    return
  end
  local me = LocalPlayer.Name
  for _, nm in ipairs(Match.optionNames(Match.vote)) do
    if nm:lower() == target:lower() then target = nm; break end
  end
  log("votando mapa: " .. target .. " | estado: " .. dump(Match.vote))
  local function overridden()
    local v = Match.vote
    return v and type(v.PlayerNameToHasOverridenMap) == "table" and v.PlayerNameToHasOverridenMap[me] == true
  end
  vf("MapOverride", target)
  local t0 = os.clock()
  while os.clock() - t0 < 4 and not abort() do
    if overridden() then break end
    task.wait(0.2)
  end
  if not overridden() and Match.vote then
    Toast.show(Lang.t("overrideFail"), 4)
    for _ = 1, 6 do
      if abort() then return end
      local has = false
      for _, nm in ipairs(Match.optionNames(Match.vote)) do if nm == target then has = true end end
      if has or (Match.vote.MapChangesRemaining or 0) <= 0 then break end
      local before = Match.vote
      vf("MapChangeVoteCast", true)
      local w = os.clock()
      while os.clock() - w < 3 and Match.vote == before and not abort() do task.wait(0.15) end
    end
  end
  vf("MapVoteCast", target)
  task.wait(0.6)
  vf("MapVoteReady")
end
function Replayer.matchRun(macro)
  Reg.reset()
  Replayer.warned = {}
  Match.startEndWatch()
  if not Match.ended then
    local function running() return Match.state == "Running" or Wave.current >= 1 end
    -- [FIX-VOTO] avisa quando a votação foi pulada porque a partida já começou
    if running() then
      log("votação pulada: partida já começou (wave " .. tostring(Wave.current) .. ", state " .. tostring(Match.state) .. ")")
    end
    local t0, blind = os.clock(), false
    while not abort() and not Match.ended and not running() and os.clock() - t0 < 45 do
      if Match.vote or Match.voting() then
        log("votação detectada")
        Match.chooseMap(macro.map)
        break
      end
      if not blind and os.clock() - t0 > 12 then
        blind = true
        log("sem sinal da votação, tentando às cegas")
        Match.chooseMap(macro.map)
      end
      task.wait(0.25)
    end
    if abort() then return end
    t0 = os.clock()
    while not abort() and not Match.ended and os.clock() - t0 < 180
      and not (Match.state == "Running" or Wave.current >= 0) do task.wait(0.3) end
    if abort() then return end
    if Match.map and macro.map ~= "N/A" and Match.map:lower() ~= macro.map:lower() then
      Toast.show(Lang.t("mapFail") .. tostring(Match.map), 5)
    end
    if Speed.mode ~= "OFF" then task.spawn(Speed.setMode, Speed.mode) end
    Replayer.skipOn = false
    AutoSkip.set(false)
    t0 = os.clock()
    while not abort() and Wave.current < 0 and os.clock() - t0 < 30 do Wave.sync(); task.wait(0.3) end
    if Wave.current < 0 then Wave.set(0) end
    while not abort() and not Match.ended and Wave.current < macro.startWave do Wave.sync(); task.wait(0.3) end
    if abort() then return end
    Webhook.begin(macro)
    Replayer.runEvents(macro)
    log("todos os eventos executados, aguardando o fim da partida")
    while not abort() and not Match.ended do task.wait(0.5) end
  end
  if abort() then return end
  Replayer.finishMatch(macro)
end
function Replayer.finishMatch(macro)
  task.wait(1.5)
  Match.fillFromGui()
  local res, sure = Match.result()
  Webhook.finish(macro, res, sure)
  task.wait(2)
  local attempt, nextToast = 0, os.clock() + 60
  while not abort() do
    attempt += 1
    Net.fire("RequestTeleportToLobby")
    local wait = math.min(6 + (attempt - 1) * 4, 30) + rand(0, 2)
    local t0 = os.clock()
    while os.clock() - t0 < wait do
      if abort() then return end
      task.wait(0.5)
    end
    if os.clock() >= nextToast then
      Toast.show(Lang.t("teleportFail"), 5)
      nextToast = os.clock() + 60
    end
  end
end
function Replayer.cycle(macro)
  -- [FIX-VOTO] sem Ready.wait: lobby não espera e votação começa na hora.
  -- if not Ready.wait() then return end
  if IN_LOBBY then
    Toast.show(Lang.t("lobbyStart"), 3)
    Loadout.apply(macro)
    task.wait(0.8)
    Lobby.start(macro)
  elseif IN_MATCH then
    Replayer.matchRun(macro)
  else
    Toast.show(Lang.t("badPlace"), 5)
    Replayer.stop()
  end
end
function Replayer.prepare(name)
  if Replayer.active then Replayer.stop(true) end
  local t0 = os.clock()
  while Replayer.running and os.clock() - t0 < 3 do task.wait(0.05) end
  local content = Store.read(name)
  if not content then Cfg.set("replay_on", "off"); return nil end
  local macro = Store.parse(content)
  macro.name = name
  if macro.engine ~= 2 then
    Toast.show(Lang.t("legacy"), 4)
    Cfg.set("replay_on", "off")
    return nil
  end
  if macroUsesSkip(macro) and not Vip.owns() then
    Toast.show(Lang.t("needVip"), 7)
    Cfg.set("replay_on", "off")
    Gui.refresh(true)
    return nil
  end
  return macro
end
function Replayer.play(name, resumed)
  if Replayer.starting then return end
  Replayer.starting = true
  local macro = Replayer.prepare(name)
  Replayer.starting = false
  if not macro then Gui.updateRows(); return end
  if not resumed then Session.reset() end
  Replayer.token += 1
  local my = Replayer.token
  Replayer.macro, Replayer.macroName = macro, name
  Replayer.active, Replayer.stopFlag, Replayer.running = true, false, true
  Match.ended, Match.endData = false, nil
  Cfg.set("replay_on", "on")
  Cfg.set("replay_macro", name)
  Toast.show((resumed and Lang.t("resumed") or Lang.t("replayStart")) .. name, 3)
  Gui.refresh(true)
  Gui.updateRows()
  task.spawn(function()
    local fails = 0
    while Replayer.active and not Replayer.stopFlag and not UNLOADED and Replayer.token == my do
      local ok, err = pcall(Replayer.cycle, macro)
      if ok then
        fails = 0
      else
        fails += 1
        wlog("replay: " .. tostring(err))
        log(string.format("erro no ciclo (%d/5)", fails))
        if fails >= 5 then
          Toast.show(Lang.t("replayError"), 6)
          Cfg.set("replay_on", "off")
          break
        end
        task.wait(3)
      end
      if abort() then break end
      task.wait(2)
    end
    Replayer.running = false
    if Replayer.token == my then Replayer.active, Replayer.stopFlag = false, false end
    Gui.refresh(true)
    Gui.updateRows()
  end)
end
function Replayer.stop(keepResume)
  Replayer.stopFlag = true
  Replayer.active = false
  if not keepResume then Cfg.set("replay_on", "off") end
  Gui.refresh(true)
  Gui.updateRows()
end
-- ============================================================
--  GUI
-- ============================================================
local FOOTER_Y = 264
local function mk(class, props, parent)
  local inst = Instance.new(class)
  for k, v in pairs(props) do inst[k] = v end
  if parent then inst.Parent = parent end
  return inst
end
local function corner(inst, r)
  local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = inst
  return c
end
local function setToggleUI(t, on)
  if not t then return end
  t.state = on
  TweenService:Create(t.pill, TweenInfo.new(0.15), { BackgroundColor3 = on and THEME.accent or THEME.off }):Play()
  TweenService:Create(t.knob, TweenInfo.new(0.15), {
    Position = on and UDim2.new(0, 18, 0, 2) or UDim2.new(0, 2, 0, 2),
    BackgroundColor3 = on and THEME.accentText or THEME.sub,
  }):Play()
  if t.label then t.label.TextColor3 = on and THEME.text or THEME.sub end
end
local function makeToggle(parent, x, text)
  local holder = mk("TextButton", {
    Position = UDim2.new(0, x, 0, 80), Size = UDim2.new(0, 120, 0, 26),
    BackgroundColor3 = THEME.panel2, BorderSizePixel = 0, AutoButtonColor = false, Text = "",
  }, parent)
  corner(holder, 6)
  local pill = mk("Frame", { Position = UDim2.new(0, 6, 0, 4), Size = UDim2.new(0, 34, 0, 18), BackgroundColor3 = THEME.off, BorderSizePixel = 0 }, holder)
  corner(pill, 9)
  local knob = mk("Frame", { Position = UDim2.new(0, 2, 0, 2), Size = UDim2.new(0, 14, 0, 14), BackgroundColor3 = THEME.sub, BorderSizePixel = 0 }, pill)
  corner(knob, 7)
  local lbl = mk("TextLabel", {
    Position = UDim2.new(0, 44, 0, 0), Size = UDim2.new(1, -48, 1, 0), BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = THEME.sub,
    TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = text,
  }, holder)
  return { holder = holder, pill = pill, knob = knob, label = lbl, state = false }
end
local function makeDraggable(handle)
  local dragging, dragStart, startPos, moved
  track(handle.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
      dragging, moved = true, false
      dragStart, startPos = input.Position, Gui.root.Position
      input.Changed:Connect(function()
        if input.UserInputState == Enum.UserInputState.End then
          dragging = false
          if moved then Gui.userMoved = true end
        end
      end)
    end
  end))
  track(UIS.InputChanged:Connect(function(input)
    if not dragging then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
      local delta = input.Position - dragStart
      if math.abs(delta.X) + math.abs(delta.Y) > 3 then moved = true end
      local vp = viewport()
      local nx = clamp(startPos.X.Offset + delta.X, -CONFIG.GuiW + 90, vp.X - 90)
      local ny = clamp(startPos.Y.Offset + delta.Y, 0, vp.Y - 44)
      Gui.root.Position = UDim2.new(0, nx, 0, ny)
    end
  end))
end
local function makeMacroRow(parent, index, name)
  local btn = mk("TextButton", {
    Name = "Row_" .. tostring(index), Size = UDim2.new(1, -6, 0, 30),
    BackgroundColor3 = THEME.panel3, BorderSizePixel = 0, AutoButtonColor = true, LayoutOrder = index,
    Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = THEME.text,
    TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    Text = "  " .. (name:gsub("%.txt$", "")),
  }, parent)
  corner(btn, 6)
  btn.MouseButton1Click:Connect(function() Gui.selectMacro(name) end)
  return { btn = btn }
end
function Gui.build()
  local sg = mk("ScreenGui", {
    Name = randName(), ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 9999,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
  })
  mountGui(sg)
  Gui.screen = sg
  local root = mk("Frame", {
    Name = "Root", Position = UDim2.new(0, 12, 0, 70), Size = UDim2.new(0, CONFIG.GuiW, 0, CONFIG.GuiH),
    BackgroundColor3 = THEME.bg, BorderSizePixel = 0, Visible = false,
  }, sg)
  Gui.root = root
  corner(root, 10)
  mk("UIStroke", { Color = THEME.border, Thickness = 1 }, root)
  local header = mk("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1 }, root)
  local drag = mk("Frame", { Name = "Drag", Size = UDim2.new(1, -104, 1, 0), BackgroundTransparency = 1, Active = true }, header)
  makeDraggable(drag)
  local title = mk("TextLabel", {
    Position = UDim2.new(0, 12, 0, 6), Size = UDim2.new(0, 240, 0, 22), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = THEME.text,
    TextXAlignment = Enum.TextXAlignment.Left, Text = Lang.t("title"),
  }, header)
  local function headerBtn(text, xOff, color)
    local b = mk("TextButton", {
      Position = UDim2.new(1, xOff, 0, 6), Size = UDim2.new(0, 26, 0, 22), BackgroundColor3 = THEME.panel3,
      BorderSizePixel = 0, AutoButtonColor = true, Font = Enum.Font.GothamBold, TextSize = 12,
      TextColor3 = color or THEME.text, Text = text,
    }, header)
    corner(b, 6)
    return b
  end
  local langBtn  = headerBtn(string.upper(Lang.code), -94)
  local minBtn   = headerBtn("—", -62)
  local closeBtn = headerBtn("X", -30, THEME.danger)
  local status = mk("TextLabel", {
    Position = UDim2.new(0, 12, 0, 44), Size = UDim2.new(0, 116, 0, 26), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = THEME.sub,
    TextXAlignment = Enum.TextXAlignment.Left, Text = "● " .. Lang.t("statusIdle"),
  }, root)
  local waveLbl = mk("TextLabel", {
    Position = UDim2.new(0, 132, 0, 44), Size = UDim2.new(0, 110, 0, 26), BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = THEME.text,
    TextXAlignment = Enum.TextXAlignment.Left, Text = Lang.t("wave") .. ": N/A",
  }, root)
  local recBtn = mk("TextButton", {
    Position = UDim2.new(0, 250, 0, 42), Size = UDim2.new(0, 138, 0, 30), BackgroundColor3 = THEME.accent,
    BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = THEME.accentText, Text = Lang.t("rec"),
  }, root)
  corner(recBtn, 7)
  local tClaim   = makeToggle(root, 12, Lang.t("autoClaim"))
  local tReplace = makeToggle(root, 136, Lang.t("autoReplace"))
  local tFast    = makeToggle(root, 260, Lang.t("fastMode"))
  tClaim.holder.BackgroundTransparency = 0.5
  tClaim.label.TextTransparency = 0.5
  tClaim.pill.BackgroundTransparency = 0.5
  local speedTitle = mk("TextLabel", {
    Position = UDim2.new(0, 12, 0, 112), Size = UDim2.new(0, 140, 0, 16), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = THEME.sub,
    TextXAlignment = Enum.TextXAlignment.Left, Text = Lang.t("speedTitle"),
  }, root)
  local speedCur = mk("TextLabel", {
    Position = UDim2.new(1, -132, 0, 112), Size = UDim2.new(0, 120, 0, 16), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = THEME.accent,
    TextXAlignment = Enum.TextXAlignment.Right, Text = "OFF",
  }, root)
  local speedBtns = {}
  for i, opt in ipairs(CONFIG.SpeedOptions) do
    local x = ({ 12, 140, 268 })[i]
    local b = mk("TextButton", {
      Position = UDim2.new(0, x, 0, 130), Size = UDim2.new(0, 120, 0, 28), BackgroundColor3 = THEME.panel2,
      BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = THEME.text, Text = opt,
    }, root)
    corner(b, 7)
    speedBtns[i] = b
    b.MouseButton1Click:Connect(function()
      Speed.mode = Speed.sanitize(opt)
      Cfg.set("speed", Speed.mode)
      Gui.refresh(true)
      task.spawn(Speed.setMode, opt)
    end)
  end
  local webLabel = mk("TextLabel", {
    Position = UDim2.new(0, 12, 0, 164), Size = UDim2.new(0, 140, 0, 14), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = THEME.sub,
    TextXAlignment = Enum.TextXAlignment.Left, Text = Lang.t("webhookTitle"),
  }, root)
  local webFrame = mk("Frame", {
    Position = UDim2.new(0, 12, 0, 182), Size = UDim2.new(0, 300, 0, 26),
    BackgroundColor3 = THEME.panel2, BorderSizePixel = 0, ClipsDescendants = true,
  }, root)
  corner(webFrame, 6)
  local webBox = mk("TextBox", {
    Position = UDim2.new(0, 8, 0, 0), Size = UDim2.new(1, -16, 1, 0), BackgroundTransparency = 1,
    Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = THEME.text, PlaceholderColor3 = THEME.sub,
    PlaceholderText = "https://discord.com/api/webhooks/...", Text = Webhook.getUrl(),
    ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
  }, webFrame)
  local saveBtn = mk("TextButton", {
    Position = UDim2.new(0, 320, 0, 182), Size = UDim2.new(0, 68, 0, 26), BackgroundColor3 = THEME.accent,
    BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = THEME.accentText, Text = Lang.t("save"),
  }, root)
  corner(saveBtn, 6)
  local macrosBtn = mk("TextButton", {
    Position = UDim2.new(0, 12, 0, 232), Size = UDim2.new(0, 300, 0, 24), BackgroundColor3 = THEME.panel2,
    BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = THEME.text,
    TextTruncate = Enum.TextTruncate.AtEnd, Text = Lang.t("macrosTitle") .. "   v",
  }, root)
  corner(macrosBtn, 6)
  local playBtn = mk("TextButton", {
    Position = UDim2.new(0, 318, 0, 232), Size = UDim2.new(0, 70, 0, 24), BackgroundColor3 = THEME.accent,
    BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = THEME.accentText, Text = Lang.t("play"),
  }, root)
  corner(playBtn, 6)
  local macroDrop = mk("Frame", {
    Name = "MacroDrop", Position = UDim2.new(0, 12, 0, 260), Size = UDim2.new(0, 376, 0, 0),
    BackgroundColor3 = THEME.panel2, BorderSizePixel = 0, Visible = false, ClipsDescendants = true,
  }, root)
  corner(macroDrop, 8)
  mk("UIStroke", { Color = THEME.border, Thickness = 1 }, macroDrop)
  local macroScroll = mk("ScrollingFrame", {
    Position = UDim2.new(0, 4, 0, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1,
    BorderSizePixel = 0, ScrollBarThickness = 2, ScrollBarImageColor3 = THEME.accent,
    CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollingDirection = Enum.ScrollingDirection.Y,
  }, macroDrop)
  mk("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, macroScroll)
  local footer = mk("TextLabel", {
    Position = UDim2.new(0, 12, 0, FOOTER_Y), Size = UDim2.new(0, 376, 0, 18), BackgroundTransparency = 1,
    Font = Enum.Font.Gotham, TextSize = 10, TextColor3 = THEME.sub,
    TextXAlignment = Enum.TextXAlignment.Center, Text = Lang.t("footer"),
  }, root)
  Gui.refs = {
    title = title, langBtn = langBtn, minBtn = minBtn, closeBtn = closeBtn,
    status = status, wave = waveLbl, recBtn = recBtn,
    toggles = { claim = tClaim, replace = tReplace, fast = tFast },
    speedTitle = speedTitle, speedCur = speedCur, speedBtns = speedBtns,
    webLabel = webLabel, webBox = webBox, saveBtn = saveBtn,
    macrosBtn = macrosBtn, playBtn = playBtn, macroDrop = macroDrop, macroScroll = macroScroll, footer = footer,
  }
  closeBtn.MouseButton1Click:Connect(function() pcall(unload, true) end)
  minBtn.MouseButton1Click:Connect(function() Gui.toggleMinimize() end)
  langBtn.MouseButton1Click:Connect(function()
    Lang.set(Lang.code == "pt" and "en" or "pt")
    Gui.applyLang()
  end)
  recBtn.MouseButton1Click:Connect(function()
    if Recorder.active then Recorder.stop() else Recorder.start() end
    Gui.refresh(true)
  end)
  tClaim.holder.MouseButton1Click:Connect(function()
    Toast.show(Lang.t("claimLocked"), 2)
  end)
  tReplace.holder.MouseButton1Click:Connect(function()
    AutoReplace.enabled = not AutoReplace.enabled
    Cfg.set("autoreplace", AutoReplace.enabled and "on" or "off")
    if AutoReplace.enabled then AutoReplace.rescan() end
    Gui.refresh(true)
  end)
  tFast.holder.MouseButton1Click:Connect(function()
    task.spawn(function()
      if Fast.enabled then Fast.disable() else Fast.enable() end
      Gui.refresh(true)
    end)
  end)
  saveBtn.MouseButton1Click:Connect(function()
    Webhook.setUrl(webBox.Text)
    Toast.show(Lang.t("webSaved"), 2)
  end)
  macrosBtn.MouseButton1Click:Connect(function() Gui.toggleMacros() end)
  playBtn.MouseButton1Click:Connect(function()
    if Replayer.active then
      Replayer.stop()
    else
      if Recorder.active then return end
      if not Gui.selected then Toast.show(Lang.t("selectMacro"), 2.5); return end
      Replayer.play(Gui.selected)
    end
    Gui.refresh(true)
  end)
  track(UIS.InputBegan:Connect(function(input)
    if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
    if not Gui.macrosOpen then return end
    local x, y = input.Position.X, input.Position.Y
    local function inside(inst)
      if not inst then return false end
      local p, s = inst.AbsolutePosition, inst.AbsoluteSize
      return x >= p.X and x <= p.X + s.X and y >= p.Y and y <= p.Y + s.Y
    end
    if inside(macroDrop) or inside(macrosBtn) then return end
    Gui.toggleMacros()
  end))
  Gui.placeSafely()
  Gui.refresh(true)
end
function Gui.placeSafely()
  if not Gui.root or Gui.userMoved then return end
  local vp = viewport()
  local w, h, m = CONFIG.GuiW, CONFIG.GuiH, 8
  local obs = {}
  local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
  if pg then
    for _, d in ipairs(pg:GetDescendants()) do
      if (d:IsA("ImageButton") or d:IsA("TextButton") or d:IsA("ImageLabel")) and isVisible(d)
        and not (Gui.screen and d:IsDescendantOf(Gui.screen)) and not (Toast.gui and d:IsDescendantOf(Toast.gui)) then
        local sz = d.AbsoluteSize
        if sz.X >= 18 and sz.Y >= 18 and sz.X <= 200 and sz.Y <= 200 then
          local p = d.AbsolutePosition
          obs[#obs + 1] = { x = p.X, y = p.Y, w = sz.X, h = sz.Y }
        end
      end
    end
  end
  local spots = { { vp.X - w - m, 56 }, { m, 56 }, { vp.X - w - m, vp.Y - h - m }, { m, vp.Y - h - m } }
  local function overlapArea(ax, ay, aw, ah, bx, by, bw, bh)
    local x1, y1 = math.max(ax, bx), math.max(ay, by)
    local x2, y2 = math.min(ax + aw, bx + bw), math.min(ay + ah, by + bh)
    if x2 <= x1 or y2 <= y1 then return 0 end
    return (x2 - x1) * (y2 - y1)
  end
  local best, bestScore = spots[1], math.huge
  for i, sp in ipairs(spots) do
    local score = i * 0.01
    for _, o in ipairs(obs) do score = score + overlapArea(sp[1], sp[2], w, h, o.x, o.y, o.w, o.h) end
    score = score + overlapArea(sp[1], sp[2], w, h, vp.X * 0.2, vp.Y - 140, vp.X * 0.6, 140) * 0.5
    if score < bestScore then bestScore, best = score, sp end
  end
  local nx = math.max(m, math.min(best[1], math.max(m, vp.X - w - m)))
  local ny = math.max(48, math.min(best[2], math.max(48, vp.Y - h - m)))
  Gui.root.Position = UDim2.new(0, nx, 0, ny)
end
function Gui.toggleMinimize()
  Gui.minimized = not Gui.minimized
  if Gui.minimized and Gui.macrosOpen then Gui.toggleMacros() end
  if Gui.root then Gui.root.Visible = not Gui.minimized end
  if Gui.minimized then Toast.show(Lang.t("minimized"), 2.5, true) end
end
function Gui.dropHeight()
  local n = math.max(#(Gui.macros or {}), 1)
  return clamp(n * 34 + 8, 46, 140)
end
function Gui.applyLayout(animate)
  local r = Gui.refs
  if not (Gui.root and r and r.macroDrop and r.footer) then return end
  local open = Gui.macrosOpen
  local dh = open and Gui.dropHeight() or 0
  local extra = open and (dh + 6) or 0
  local H = CONFIG.GuiH + extra
  local vp = viewport()
  local pos = Gui.root.Position
  local newY
  if open then
    local base = Gui.shiftFrom or pos.Y.Offset
    if base + H > vp.Y - 8 then
      Gui.shiftFrom = base
      newY = math.max(8, vp.Y - 8 - H)
      Gui.shiftTo = newY
    elseif Gui.shiftFrom then
      newY = Gui.shiftFrom
      Gui.shiftFrom, Gui.shiftTo = nil, nil
    end
  elseif Gui.shiftFrom then
    if math.abs(pos.Y.Offset - (Gui.shiftTo or pos.Y.Offset)) < 3 then newY = Gui.shiftFrom end
    Gui.shiftFrom, Gui.shiftTo = nil, nil
  end
  local info = TweenInfo.new(animate and 0.15 or 0, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
  local rootProps = { Size = UDim2.new(0, CONFIG.GuiW, 0, H) }
  if newY then rootProps.Position = UDim2.new(0, pos.X.Offset, 0, newY) end
  if open then r.macroDrop.Visible = true end
  pcall(function()
    TweenService:Create(Gui.root, info, rootProps):Play()
    TweenService:Create(r.footer, info, { Position = UDim2.new(0, 12, 0, FOOTER_Y + extra) }):Play()
    TweenService:Create(r.macroDrop, info, { Size = UDim2.new(0, 376, 0, dh) }):Play()
  end)
  if not open then
    local function hide()
      if not Gui.macrosOpen and r.macroDrop then r.macroDrop.Visible = false end
    end
    if animate then task.delay(0.17, hide) else hide() end
  end
end
function Gui.toggleMacros()
  Gui.macrosOpen = not Gui.macrosOpen
  if Gui.macrosOpen then Gui.refreshMacros() else Gui.applyLayout(true) end
  Gui.updateMacroBtn()
end
function Gui.selectMacro(name)
  Gui.selected = name
  Cfg.set("selected", name)
  if Gui.macrosOpen then Gui.toggleMacros() end
  Gui.updateRows()
end
function Gui.updateMacroBtn()
  local b = Gui.refs and Gui.refs.macrosBtn
  if not b then return end
  local label = Gui.selected and (Gui.selected:gsub("%.txt$", "")) or Lang.t("macrosTitle")
  b.Text = label .. "   " .. (Gui.macrosOpen and "^" or "v")
end
function Gui.refreshMacros()
  local scroll = Gui.refs.macroScroll
  if not scroll then return end
  for _, ch in ipairs(scroll:GetChildren()) do
    if ch:IsA("GuiObject") then ch:Destroy() end
  end
  Gui.macros = Store.list()
  Gui.rows = {}
  if Gui.selected then
    local found = false
    for _, n in ipairs(Gui.macros) do if n == Gui.selected then found = true end end
    if not found then Gui.selected = nil end
  end
  if #Gui.macros == 0 then
    mk("TextLabel", {
      Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium,
      TextSize = 12, TextColor3 = THEME.sub, Text = Lang.t("noMacros"), LayoutOrder = 1,
    }, scroll)
  else
    for i, name in ipairs(Gui.macros) do Gui.rows[name] = makeMacroRow(scroll, i, name) end
  end
  Gui.updateRows()
  if Gui.macrosOpen then Gui.applyLayout(true) end
end
function Gui.updateRows()
  for name, row in pairs(Gui.rows or {}) do
    if row.btn and row.btn.Parent then
      row.btn.TextColor3 = (Gui.selected == name) and THEME.accent or THEME.text
    end
  end
  local p = Gui.refs and Gui.refs.playBtn
  if p and p.Parent then
    local playing = Replayer.active and true or false
    p.Text = playing and Lang.t("stopPlay") or Lang.t("play")
    p.BackgroundColor3 = playing and THEME.danger or THEME.accent
    p.TextColor3 = playing and Color3.fromRGB(255, 255, 255) or THEME.accentText
  end
  Gui.updateMacroBtn()
end
function Gui.applyLang()
  local r = Gui.refs
  if not r or not r.title then return end
  r.title.Text = Lang.t("title")
  r.langBtn.Text = string.upper(Lang.code)
  r.webLabel.Text = Lang.t("webhookTitle")
  r.saveBtn.Text = Lang.t("save")
  r.footer.Text = Lang.t("footer")
  r.speedTitle.Text = Lang.t("speedTitle")
  r.toggles.claim.label.Text = Lang.t("autoClaim")
  r.toggles.replace.label.Text = Lang.t("autoReplace")
  r.toggles.fast.label.Text = Lang.t("fastMode")
  for i, opt in ipairs(CONFIG.SpeedOptions) do
    if r.speedBtns[i] then r.speedBtns[i].Text = opt end
  end
  Gui.refresh(true)
end
Gui.lastRefresh = 0
function Gui.refresh(force)
  if not Gui.root then return end
  local now = os.clock()
  if not force and (now - Gui.lastRefresh) < 0.5 then return end
  Gui.lastRefresh = now
  local r = Gui.refs
  local statusText, statusColor
  if Recorder.active then statusText, statusColor = "● " .. Lang.t("statusRec"), THEME.danger
  elseif Replayer.active then statusText, statusColor = "● " .. Lang.t("statusReplay"), THEME.accent
  else statusText, statusColor = "● " .. Lang.t("statusIdle"), THEME.sub end
  r.status.Text, r.status.TextColor3 = statusText, statusColor
  r.wave.Text = Lang.t("wave") .. ": " .. (Wave.current >= 0 and tostring(Wave.current) or "N/A")
  r.recBtn.Text = Recorder.active and Lang.t("stop") or Lang.t("rec")
  r.recBtn.BackgroundColor3 = Recorder.active and THEME.danger or THEME.accent
  r.recBtn.TextColor3 = Recorder.active and Color3.fromRGB(255, 255, 255) or THEME.accentText
  setToggleUI(r.toggles.claim, false)
  setToggleUI(r.toggles.replace, AutoReplace.enabled)
  setToggleUI(r.toggles.fast, Fast.enabled)
  for i, opt in ipairs(CONFIG.SpeedOptions) do
    local b = r.speedBtns[i]
    if b then
      local active = (Speed.mode == opt)
      b.BackgroundColor3 = active and THEME.accent or THEME.panel2
      b.TextColor3 = active and THEME.accentText or THEME.text
    end
  end
  r.speedCur.Text = Speed.mode
  Gui.updateRows()
end
-- ============================================================
--  HOTKEYS (F7 / F8 / RightCtrl)
-- ============================================================
local HK_NAME = randName()
local function bindHotkeys()
  local last = {}
  local function fire(name)
    local now = os.clock()
    if last[name] and (now - last[name]) < 0.3 then return end
    last[name] = now
    if name == "record" then
      if Recorder.active then Recorder.stop() else Recorder.start() end
      Gui.refresh(true)
    elseif name == "stop" then
      if Recorder.active then Recorder.stop() end
      Gui.refresh(true)
    elseif name == "min" then
      Gui.toggleMinimize()
    end
  end
  pcall(function()
    CAS:BindActionAtPriority(HK_NAME, function(_, state, input)
      if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
      local kc = input.KeyCode
      if kc == Enum.KeyCode.F7 then fire("record"); return Enum.ContextActionResult.Sink end
      if kc == Enum.KeyCode.F8 then fire("stop"); return Enum.ContextActionResult.Sink end
      if kc == Enum.KeyCode.RightControl then fire("min"); return Enum.ContextActionResult.Pass end
      return Enum.ContextActionResult.Pass
    end, false, Enum.ContextActionPriority.High.Value + 500, Enum.KeyCode.F7, Enum.KeyCode.F8, Enum.KeyCode.RightControl)
  end)
  track(UIS.InputBegan:Connect(function(input)
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
    local kc = input.KeyCode
    if kc == Enum.KeyCode.F7 then fire("record")
    elseif kc == Enum.KeyCode.F8 then fire("stop")
    elseif kc == Enum.KeyCode.RightControl then fire("min") end
  end))
end
-- ============================================================
--  UNLOAD / BOOT
-- ============================================================
unload = function(clearResume)
  if UNLOADED then return end
  UNLOADED = true
  Speed.alive = false
  AutoClaim.running = false
  AutoReplace.running = false
  Recorder.active = false
  if G.TDX_SPY then G.TDX_SPY.fn = nil; G.TDX_SPY.active = false end
  pcall(function() Replayer.stopFlag, Replayer.active = true, false end)
  if clearResume then pcall(Cfg.set, "replay_on", "off") end
  pcall(function() Fast.disable(true, true, true) end)
  for _, c in ipairs(CONNECTIONS) do pcall(function() c:Disconnect() end) end
  CONNECTIONS = {}
  pcall(function() CAS:UnbindAction(HK_NAME) end)
  if Gui.screen then pcall(function() Gui.screen:Destroy() end) end
  if Toast.gui then pcall(function() Toast.gui:Destroy() end) end
  G.TDX_UNLOAD = nil
end
G.TDX_UNLOAD = function() unload(false) end
local function init()
  Cfg.load()
  Webhook.load()
  Lang.load()
  Reg.loadLearned()
  Toast.build()
  AutoClaim.enabled = false
  AutoReplace.enabled = (Cfg.get("autoreplace", "on") == "on")
  Speed.mode = Speed.sanitize(Cfg.get("speed", "OFF"))
  local sel = Cfg.get("selected", "")
  if sel ~= "" and Store.read(sel) ~= nil then Gui.selected = sel end
  Gui.build()
  Gui.applyLang()
  bindHotkeys()
  track(LocalPlayer.Idled:Connect(function()
    pcall(function() VirtualUser:CaptureController(); VirtualUser:ClickButton2(Vector2.new()) end)
  end))
  if IN_MATCH then Net.setupMatch() elseif IN_LOBBY then Lobby.setup() end
  AutoClaim.start()
  Speed.startEnforcer()
  if IN_MATCH then
    task.spawn(function()
      while not UNLOADED do
        pcall(Wave.poll)
        task.wait(2)
      end
    end)
  end
  if IN_LOBBY then
    task.spawn(function()
      task.wait(8)
      while not UNLOADED do
        pcall(Levels.update)
        task.wait(20)
      end
    end)
  end
  if Cfg.get("fastmode", "off") == "on" then
    task.defer(function() Fast.enable(true); Gui.refresh(true) end)
  end
  local resumeName = (Cfg.get("replay_on", "off") == "on") and Cfg.get("replay_macro", "") or ""
  local resuming = resumeName ~= "" and Store.read(resumeName) ~= nil
  if resuming then Gui.selected = resumeName; Gui.updateRows() end
  task.spawn(function()
    task.wait(1.0)
    pcall(Gui.placeSafely)
    if resuming then
      Gui.minimized = true
      if Gui.root then Gui.root.Visible = false end
    elseif Gui.root and not Gui.minimized then
      Gui.root.Visible = true
    end
    Gui.refresh(true)
  end)
  task.delay(3, function() pcall(Gui.placeSafely) end)
  task.delay(6, function() pcall(Gui.placeSafely) end)
  if resuming then
    -- [FIX-VOTO] retoma em 1s (era 3s) para não perder a votação
    task.delay(1, function() if not UNLOADED then Replayer.play(resumeName, true) end end)
  end
  task.spawn(function()
    while not UNLOADED do
      task.wait(CONFIG.GuiRefreshInterval)
      if UNLOADED then break end
      pcall(Gui.refresh)
    end
  end)
  Toast.show(Lang.t("loaded"), 4.5)
end
-- ============================================================
--  [FIX3] movimento humano (WASD) · nível do passe · diagnósticos
-- ============================================================
do
  log("build: fix3")

  -- 1) MOVIMENTO: de vez em quando segura W/A/S/D por instantes durante o replay
  local HUMANIZE = true      -- false desliga
  local MOVE_MIN, MOVE_MAX = 25, 75   -- segundos entre movimentos (aleatório)
  local VIM
  pcall(function() VIM = game:GetService("VirtualInputManager") end)
  local DIRS = {
    W = { Enum.KeyCode.W, Vector3.new(0, 0, -1), "S" },
    S = { Enum.KeyCode.S, Vector3.new(0, 0, 1), "W" },
    A = { Enum.KeyCode.A, Vector3.new(-1, 0, 0), "D" },
    D = { Enum.KeyCode.D, Vector3.new(1, 0, 0), "A" },
  }
  local NAMES = { "W", "A", "S", "D" }
  local held = {}
  local function keyEvent(kc, down)
    if VIM then
      local ok = pcall(function() VIM:SendKeyEvent(down, kc, false, game) end)
      if ok then return true end
    end
    local fn = down and keypress or keyrelease
    if fn then return (pcall(fn, kc.Value)) end
    return false
  end
  local function humanoid()
    local ch = LocalPlayer.Character
    local h = ch and ch:FindFirstChildOfClass("Humanoid")
    if h and h.Health > 0 then return h end
    return nil
  end
  local function hold(names, dur)
    local h = humanoid()
    if not h then return end
    local viaKeys = true
    for _, n in ipairs(names) do
      if keyEvent(DIRS[n][1], true) then held[n] = true else viaKeys = false end
    end
    local t0 = os.clock()
    while os.clock() - t0 < dur and not UNLOADED do
      if not viaKeys then   -- sem input virtual: move o Humanoid direto
        local v = Vector3.zero
        for _, n in ipairs(names) do v = v + DIRS[n][2] end
        pcall(function() h:Move(v, true) end)
      end
      task.wait()
    end
    for _, n in ipairs(names) do
      if held[n] then keyEvent(DIRS[n][1], false); held[n] = nil end
    end
    if not viaKeys then pcall(function() h:Move(Vector3.zero, true) end) end
  end
  local function step()
    local a = NAMES[math.random(1, 4)]
    local names = { a }
    if math.random() < 0.25 then   -- às vezes duas teclas (diagonal)
      if a == "W" or a == "S" then names[2] = math.random() < 0.5 and "A" or "D"
      else names[2] = math.random() < 0.5 and "W" or "S" end
    end
    local dur = rand(0.15, 0.7)
    hold(names, dur)
    if math.random() < 0.6 then    -- na maioria das vezes volta perto do lugar
      task.wait(rand(0.2, 0.8))
      local back = {}
      for i, n in ipairs(names) do back[i] = DIRS[n][3] end
      hold(back, dur)
    end
  end
  if HUMANIZE then
    task.spawn(function()
      task.wait(rand(15, 30))
      while not UNLOADED do
        task.wait(rand(MOVE_MIN, MOVE_MAX))
        if UNLOADED then break end
        if Replayer.active and not Replayer.stopFlag and not Recorder.active
          and not UIS:GetFocusedTextBox() then
          local ok, err = pcall(step)
          if not ok then wlog("movimento: " .. tostring(err)) end
        end
      end
    end)
  end
  local unloadOld = unload
  unload = function(...)
    for n in pairs(held) do pcall(keyEvent, DIRS[n][1], false) end
    held = {}
    return unloadOld(...)
  end

  -- 2) NÍVEL: endData não traz nível ("LastPassedWave" estava sendo lido como passe)
  function Levels.fromEndData() return nil end
  function Levels.discover()
    local n = 0
    local function say(...) n += 1; if n <= 60 then log(...) end end
    for k, v in pairs(LocalPlayer:GetAttributes()) do say("atributo:", k, tostring(v)) end
    for _, d in ipairs(LocalPlayer:GetDescendants()) do
      if d:IsA("ValueBase") then
        pcall(function() say("valor:", d:GetFullName(), tostring(d.Value)) end)
      end
    end
    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if pg then
      for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("TextLabel") then
          local ln = d.Name:lower()
          if ln:find("level", 1, true) or ln:find("lvl", 1, true) or ln:find("tier", 1, true) then
            say("gui:", d:GetFullName(), "=", d.Text)
          end
        end
      end
    end
  end
  local updOld, cleaned, discovered = Levels.update, false, false
  function Levels.update()
    if not cleaned then
      cleaned = true
      if Cfg.get("fix_lvl1", "") ~= "1" then   -- apaga o "28" errado, uma vez só
        Cfg.set("bp_level", "")
        Cfg.set("fix_lvl1", "1")
      end
    end
    if DEBUG and IN_LOBBY and not discovered then
      discovered = true
      pcall(Levels.discover)
    end
    return updOld()
  end

  -- 3) DIAGNÓSTICO: flag de macro no fim da partida (vale para partida manual também)
  local setupOld = Net.setupMatch
  function Net.setupMatch()
    setupOld()
    Net.on("GameStateChanged", function(st, data)
      if st == "EndScreen" and type(data) == "table" then
        log("macro flag:", dump(data.PlayerNameToMacroFlaggedMap))
      end
    end)
  end

  -- 4) DIAGNÓSTICO: dinheiro e barra de informações (para o futuro "esperar dinheiro")
  function Match.cash()
    local bar = pgFind("Interface.GameInfoBar")
    if not bar then return nil end
    for _, d in ipairs(bar:GetDescendants()) do
      if d:IsA("TextLabel") and d.Name:lower():find("cash", 1, true) then
        local v = numFrom(d.Text)
        if v then return v end
      end
    end
    return nil
  end
  local dumped = false
  local function dumpBar()
    if dumped or not DEBUG then return end
    dumped = true
    local bar = pgFind("Interface.GameInfoBar")
    if not bar then log("GameInfoBar não encontrada"); return end
    local n = 0
    for _, d in ipairs(bar:GetDescendants()) do
      if d:IsA("TextLabel") and d.Text ~= "" and n < 40 then
        n += 1
        log("barra:", d:GetFullName(), "=", d.Text)
      end
    end
  end
  local upOld = Replayer.upgrade
  function Replayer.upgrade(tw, path, qty, maxWait, halt)
    dumpBar()
    local t0 = os.clock()
    local ok = upOld(tw, path, qty, maxWait, halt)
    local spent = os.clock() - t0
    if DEBUG and spent > 8 then
      log(string.format("upgrade torre %d demorou %.0fs (ok=%s) | dinheiro: %s",
        tw.n, spent, tostring(ok), tostring(Match.cash())))
    end
    return ok
  end
end
-- ============================================================
--  [FIX4] votação · webhook · replay
-- ============================================================
do
  log("build: fix4")

  STRINGS.pt.whStart, STRINGS.pt.whInMatch = "Início da Partida", "Em partida"
  STRINGS.en.whStart, STRINGS.en.whInMatch = "Match Start", "In match"
  CONFIG.UpgradeConfirmWait = 5

  -- 1) "partida começou de verdade": só vale sinal real do servidor.
  --    (o texto "1" da GUI durante a votação enganava o script e ele pulava a votação)
  Match.assumed = false
  function Match.live()
    if Match.assumed then return true end
    if (Wave.lastWSC or 0) > 0 then return true end
    return false
  end
  local pollOld = Wave.poll
  function Wave.poll()
    if not Match.live() then return end
    return pollOld()
  end
  local setupPrev = Net.setupMatch
  function Net.setupMatch()
    setupPrev()
    Net.on("GameStateChanged", function(st) log("estado do jogo:", tostring(st)) end)
  end

  -- 2) votação com tentativas e confirmação
  local function voteConfirmed(target)
    if not target or target == "" or target == "N/A" then return false end
    local v = Match.vote
    local m = v and v.PlayerNameToHasOverridenMap
    return type(m) == "table" and m[LocalPlayer.Name] == true
  end
  local function reVote(target)
    for _, nm in ipairs(Match.optionNames(Match.vote)) do
      if nm:lower() == target:lower() then target = nm; break end
    end
    Net.fire("MapVoteCast", target)
    task.wait(0.6)
    Net.fire("MapVoteReady")
  end

  function Replayer.matchRun(macro)
    Reg.reset()
    Replayer.warned = {}
    Match.assumed = false
    Match.startEndWatch()
    local tries = 0
    if not Match.ended then
      local target = macro.map
      local hasTarget = target and target ~= "" and target ~= "N/A"
      local maxTries = hasTarget and 4 or 1
      if Match.live() then
        log("votação pulada: partida já começou (wave " .. tostring(Wave.current) .. ")")
      else
        local t0, lastTry = os.clock(), 0
        while not abort() and not Match.ended and not Match.live() and os.clock() - t0 < 60 do
          local detected = (Match.vote ~= nil) or Match.voting()
          if tries < maxTries and (os.clock() - lastTry) >= 6 and not voteConfirmed(target) then
            if tries == 0 and (detected or os.clock() - t0 > 12) then
              tries = 1
              log("votação: tentativa 1 (" .. (detected and "detectada" or "às cegas") .. ")")
              Match.chooseMap(macro.map)
              lastTry = os.clock()
            elseif tries >= 1 and hasTarget and detected then
              tries += 1
              log("votação: tentativa " .. tries .. " (detectada)")
              reVote(target)
              lastTry = os.clock()
            end
          end
          task.wait(0.25)
        end
      end
      if abort() then return end
      local t1 = os.clock()
      while not abort() and not Match.ended and not Match.live() and os.clock() - t1 < 90 do task.wait(0.3) end
      if abort() then return end
      if not Match.ended and not Match.live() then
        Match.assumed = true
        log("partida assumida como iniciada (sem sinal do servidor)")
      end
      if not Match.ended then
        log("começando | estado: " .. tostring(Match.state) .. " | mapa: " .. tostring(Match.map) .. " | votos: " .. tries)
        if Match.map and macro.map ~= "N/A" and Match.map:lower() ~= macro.map:lower() then
          Toast.show(Lang.t("mapFail") .. tostring(Match.map), 5)
        end
        if Speed.mode ~= "OFF" then task.spawn(Speed.setMode, Speed.mode) end
        Replayer.skipOn = false
        AutoSkip.set(false)
        local t2 = os.clock()
        while not abort() and Wave.current < 0 and os.clock() - t2 < 30 do Wave.sync(); task.wait(0.3) end
        if Wave.current < 0 then Wave.set(0) end
        while not abort() and not Match.ended and Wave.current < macro.startWave do Wave.sync(); task.wait(0.3) end
        if abort() then return end
        Webhook.begin(macro)
        Replayer.runEvents(macro)
        log("todos os eventos executados, aguardando o fim da partida")
        while not abort() and not Match.ended do task.wait(0.5) end
      end
    end
    if abort() then return end
    Replayer.finishMatch(macro)
  end

  -- 3) mutex do replay: só libera à força se o dono morreu (antes liberava o de outra tarefa)
  local function freeIfDead()
    local h = Act.holder
    if Act.busy and (h == nil or (type(h) == "thread" and coroutine.status(h) == "dead")) then
      Act.busy, Act.holder = false, nil
    end
  end
  function Act.run(fn)
    local guard = 0
    while Act.busy and guard < 600 do task.wait(0.05); guard += 1 end
    local me = coroutine.running()
    Act.busy, Act.holder = true, me
    local gap = CONFIG.ActGapMin + math.random() * CONFIG.ActGapJitter - (os.clock() - Act.last)
    if gap > 0 then task.wait(gap) end
    local ok, res = pcall(fn)
    Act.last = os.clock()
    if Act.holder == me then Act.busy, Act.holder = false, nil end
    if not ok then wlog(tostring(res)); return false end
    return res
  end
  function Replayer.runGuarded(ev)
    local done = false
    local th = task.spawn(function()
      local ok, err = pcall(Replayer.exec, ev)
      if not ok then wlog("erro no evento " .. tostring(ev.type) .. ": " .. tostring(err)) end
      done = true
    end)
    local t0 = os.clock()
    while not done do
      if abort() or Match.ended then
        pcall(task.cancel, th); freeIfDead()
        return false
      end
      if os.clock() - t0 > CONFIG.EventTimeout then
        log("evento travado por " .. CONFIG.EventTimeout .. "s (" .. tostring(ev.type) .. ") — cancelado, seguindo")
        pcall(task.cancel, th); freeIfDead()
        return false
      end
      task.wait(0.1)
    end
    return true
  end

  -- 4) PLACE: se o servidor responde nil mas a torre aparece, NÃO coloca de novo (evita duplicar)
  function Replayer.placeOnce(tw)
    return Act.run(function()
      local startAt = os.clock()
      tw.idAt = 0
      local entry = Net.pushPending(tw.n)
      local ok, res = Net.invoke("PlaceTower", os.clock(), tw.name, tw.pos, tw.rot or 0)
      if res == nil then
        local t = os.clock()
        while os.clock() - t < 3.5 do
          if tw.idAt >= startAt then ok, res = true, true; break end
          task.wait(0.1)
        end
      end
      if not (ok and res == true) then
        Net.dropPending(entry)
        Replayer.lastPlaceErr = "ok=" .. tostring(ok) .. " res=" .. tostring(res)
        return false
      end
      while os.clock() - startAt < CONFIG.PlaceConfirmWait do
        if tw.idAt >= startAt then return true end
        task.wait(0.1)
      end
      warnOnce("id", Lang.t("idMissing"), 5)
      return true
    end)
  end

  -- 5) UPGRADE: confirmação tardia conta como sucesso (não reenvia) e espera mais entre falhas
  function Replayer.upgradeOnce(tw, path, qty)
    if tw.upSentAt and tw.id and (Net.upAt[tw.id] or 0) >= tw.upSentAt then
      tw.upSentAt = nil
      return true
    end
    local ok = Act.run(function()
      local t0 = os.clock()
      tw.upSentAt = t0
      Net.fire("TowerUpgradeRequest", tw.id, path, qty)
      while os.clock() - t0 < CONFIG.UpgradeConfirmWait do
        if (Net.upAt[tw.id] or 0) >= t0 then tw.upSentAt = nil; return true end
        task.wait(0.1)
      end
      return false
    end)
    if not ok and not abort() and not Match.ended then
      local t = os.clock()
      local lim = rand(1.5, 3)
      while os.clock() - t < lim and not abort() and not Match.ended do task.wait(0.25) end
    end
    return ok
  end
  local upPrev = Replayer.upgrade
  function Replayer.upgrade(tw, ...)
    tw.upSentAt = nil
    return upPrev(tw, ...)
  end

  -- 6) WEBHOOK: embed de início no mesmo layout do final
  function Webhook.begin(macro)
    Webhook.matchActive, Webhook.resultSent, Webhook.startedAt = true, false, os.clock()
    local L, me = Lang.t, LocalPlayer.Name
    local okL, accLevel, bpLevel = pcall(Levels.update)
    if not okL then accLevel, bpLevel = nil, nil end
    local function v(x)
      if x == nil or x == "" or x == "N/A" then return "N/A" end
      return tostring(x)
    end
    local sGold, sCrystals = Session.get()
    local sep = "┃ "
    local overview = table.concat({
      sep .. L("whStatus") .. ": " .. (Recorder.active and L("whStRec") or (Replayer.active and L("whStReplay") or L("whStIdle"))),
      sep .. L("whMode") .. ": " .. v(Match.mode or macro.mode),
      sep .. L("whMap") .. ": " .. v(Match.map or macro.map),
      sep .. L("whAccLevel") .. ": " .. (accLevel and tostring(accLevel) or "N/A"),
      sep .. L("whBpLevel") .. ": " .. (bpLevel and tostring(bpLevel) or "N/A"),
    }, "\n")
    Webhook.post({
      title = "Auto Farm — " .. L("whStart"),
      description = me,
      color = 0x5865F2,
      fields = {
        { name = L("whOverview"), value = overview, inline = false },
        { name = L("whSession"), value = string.format("%s: %s | %s: %s",
            L("whGold"), fmtNum(sGold), L("whCrystals"), fmtNum(sCrystals)), inline = false },
        { name = L("whState"), value = L("whInMatch"), inline = false },
      },
      footer = { text = "LGM " .. CONFIG.Version },
      timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
    })
  end

  -- 7) WEBHOOK fim: resultado confirmado por endData.Victory, cristais com bônus,
  --    0 em vez de N/A na derrota, e envia mesmo se o "início" não chegou a rodar
  local finOld = Webhook.finish
  function Webhook.finish(macro, result, sure)
    local d = Match.endData
    if type(d) == "table" then
      pcall(function()
        if type(d.Victory) == "boolean" then
          result, sure = (d.Victory and "victory" or "defeat"), true
        end
        local me, uid = LocalPlayer.Name, LocalPlayer.UserId
        local function mine(m)
          if type(m) ~= "table" then return nil end
          local x = m[me]
          if x == nil then x = m[uid] end
          if x == nil then x = m[tostring(uid)] end
          return x
        end
        if mine(d.PlayerNameToCrystalsMap) ~= nil then
          d.PlayerNameToBaseCrystalsMap = d.PlayerNameToCrystalsMap
        end
        if result == "defeat" then
          for _, p in ipairs({
            { "PlayerNameToGoldMap", "gold" },
            { "PlayerNameToXPMap", "xp" },
            { "PlayerNameToBaseCrystalsMap", "crystal" },
          }) do
            local m = d[p[1]]
            if m == nil then m = {}; d[p[1]] = m end
            if type(m) == "table" and mine(m) == nil and Webhook.guiReward(p[2]) == nil then m[me] = 0 end
          end
        end
      end)
    end
    if not Webhook.matchActive and not Webhook.resultSent then
      Webhook.matchActive = true
      if (Webhook.startedAt or 0) == 0 then Webhook.startedAt = os.clock() end
    end
    return finOld(macro, result, sure)
  end
end
-- [FIX6] janela não inicia minimizada (Madium/PC)
init()
task.delay(1.5, function()
    pcall(function()
        if Gui and Gui.minimized and Gui.toggleMinimize then
            Gui.toggleMinimize()
        end
    end)
end)
-- [FIX7] quem parou o replay + nível do passe + discover útil
do
  local stopOld = Replayer.stop
  function Replayer.stop(...)
    local tb = (debug and debug.traceback and debug.traceback("", 2)) or ""
    log("Replayer.stop chamado | keepResume=" .. tostring((...)) .. "\n" .. tb)
    return stopOld(...)
  end
  local evOld = Replayer.runEvents
  function Replayer.runEvents(macro)
    evOld(macro)
    log("runEvents terminou | abort=" .. tostring(abort()) .. " | ended=" .. tostring(Match.ended))
  end

  -- passe: não lê mais da GUI (pegava o popup de presente) e limpa o 2026 salvo
  local fromGuiOld = Levels.fromGui
  function Levels.fromGui(bp)
    if bp then return nil end
    return fromGuiOld(bp)
  end
  local updPrev = Levels.update
  function Levels.update()
    if Cfg.get("bp_level", "") == "2026" then Cfg.set("bp_level", "") end
    return updPrev()
  end

  -- discover: só labels visíveis com level/lvl/tier, fora das skins
  function Levels.discover()
    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if not pg then return end
    local n = 0
    for _, d in ipairs(pg:GetDescendants()) do
      if n >= 60 then break end
      if d:IsA("TextLabel") and d.Text ~= "" and isVisible(d) and not d:FindFirstAncestor("OnDemandResources") then
        local ln, tx = d.Name:lower(), d.Text:lower()
        if ln:find("level", 1, true) or ln:find("lvl", 1, true) or ln:find("tier", 1, true)
          or tx:find("lvl", 1, true) or tx:find("level", 1, true) then
          n += 1
          log("gui?:", d:GetFullName(), "=", d.Text)
        end
      end
    end
  end
  if IN_LOBBY then task.delay(30, function() pcall(Levels.discover) end) end -- 2ª passada: abra Perfil/Passe antes
end
-- [FIX8] detecção automática: nível de conta e nível do passe
do
  local BLOCK = { "ondemandresources", "gifting", "giftdropdown", "pvp", "assault", "friendlybar" }

  local function blocked(d)
    local p = d
    while p and p ~= game do
      local n = p.Name:lower()
      for _, b in ipairs(BLOCK) do
        if n:find(b, 1, true) then return true end
      end
      p = p.Parent
    end
    return false
  end

  local function inPass(d)
    local p = d
    while p and p ~= game do
      local n = p.Name:lower()
      if n:find("pass", 1, true) or n:find("battle", 1, true) then return true end
      p = p.Parent
    end
    return false
  end

  local function parseNum(d)
    local t = d.Text:lower()
    local n = t:match("^%s*lvl%.?%s*(%d+)%s*$")
      or t:match("^%s*lv%.?%s*(%d+)%s*$")
      or t:match("^%s*level%s*:?%s*(%d+)%s*$")
      or t:match("^%s*tier%s*:?%s*(%d+)%s*$")
    if not n then
      local ln = d.Name:lower()
      if ln:find("level", 1, true) or ln:find("lvl", 1, true) or ln:find("tier", 1, true) then
        n = t:match("^%s*(%d+)%s*$")
      end
    end
    n = n and tonumber(n)
    if n and n >= 1 and n <= 500 then return n end
  end

  function Levels.fromGui(bp)
    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if not pg then return nil end
    local best
    for _, d in ipairs(pg:GetDescendants()) do
      if d:IsA("TextLabel") and d.Text ~= "" and isVisible(d) and not blocked(d)
        and (inPass(d) == (bp and true or false)) then
        local n = parseNum(d)
        if n and (not best or n > best) then best = n end
      end
    end
    if best then
      Cfg.set(bp and "bp_level" or "acc_level", tostring(best))
      log((bp and "passe" or "conta") .. ": nível " .. best .. " (detectado)")
    end
    return best
  end

  -- relê a cada 15s no lobby (pega o nível quando Perfil/Passe estiverem visíveis)
  if IN_LOBBY then
    local tok = {}
    G.LGM_LV = tok
    task.spawn(function()
      while G.LGM_LV == tok do
        task.wait(15)
        pcall(Levels.update)
      end
    end)
  end
end
init()
-- [FIX9] toast preso + nível de conta + busca do passe
do
  local function sumirToast()
    local lugares = { game:GetService("CoreGui"), LocalPlayer:FindFirstChildOfClass("PlayerGui") }
    if gethui then table.insert(lugares, gethui()) end
    for _, raiz in ipairs(lugares) do
      pcall(function()
        for _, d in ipairs(raiz:GetDescendants()) do
          if d:IsA("TextLabel") and d.Text:find("LGM", 1, true)
            and (d.Text:find("loaded", 1, true) or d.Text:find("carregado", 1, true)) then
            local caixa = d.Parent
            if caixa:IsA("Frame") and #caixa:GetChildren() <= 5
              and not caixa:FindFirstChildOfClass("UIListLayout") then
              caixa.Visible = false
            else
              d.Visible = false
            end
          end
        end
      end)
    end
  end
  task.delay(4, sumirToast)
  task.delay(10, sumirToast)

  -- nível de conta: caminho exato, tirado do seu log
  local function nivelConta()
    local o = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    for _, nome in ipairs({ "GUI", "PlayHUD", "XPBar", "LevelBox", "LevelStack", "LevelValue" }) do
      o = o and o:FindFirstChild(nome)
    end
    return o and tonumber((o.Text:gsub("%D", "")))
  end

  local ultimo
  local function gravar(n)
    if not n or n < 1 then return end
    if Cfg.get("acc_level", "") ~= tostring(n) then Cfg.set("acc_level", tostring(n)) end
    if n ~= ultimo then
      ultimo = n
      log("nível de conta: " .. n)
    end
  end

  function Levels.fromGui(bp)
    if not bp and IN_LOBBY then return nivelConta() end
    return nil
  end

  local updAnt = Levels.update
  function Levels.update(...)
    local antes = tonumber(Cfg.get("acc_level", ""))
    local r = updAnt(...)
    gravar(IN_LOBBY and nivelConta() or antes)
    return r
  end

  -- passe: com a tela do Passe aberta, imprime os textos dela
  local vistos, total, amostra = {}, 0, 0
  local function verPasse()
    for _, d in ipairs(LocalPlayer:FindFirstChildOfClass("PlayerGui"):GetDescendants()) do
      if total >= 50 then return end
      if d:IsA("TextLabel") and not vistos[d] and d.Text:find("%d") and isVisible(d) then
        local c = d:GetFullName():lower()
        if (c:find("pass", 1, true) or c:find("season", 1, true))
          and not c:find("gift", 1, true) and not c:find("ondemand", 1, true) then
          local naLista = d:FindFirstAncestorOfClass("ScrollingFrame") ~= nil
          if not naLista or amostra < 8 then
            if naLista then amostra += 1 end
            vistos[d] = true
            total += 1
            log("passe?:", d:GetFullName(), "=", d.Text)
          end
        end
      end
    end
  end

  if IN_LOBBY then
    local tok = {}
    G.LGM_LV = tok -- encerra o loop do FIX8, se você colou
    task.spawn(function()
      while G.LGM_LV == tok do
        task.wait(5)
        pcall(function() gravar(nivelConta()) end)
        pcall(verPasse)
      end
    end)
  end
end
-- [FIX10] passe pelo caminho exato + toast "loaded" fora de vez
do
  local function pg() return LocalPlayer:FindFirstChildOfClass("PlayerGui") end

  -- nível do passe: GUI.BattlePass.BattlePassDetails.LevelInfo.Current.TextLabel
  local function passeNivel()
    local o = pg()
    for _, nome in ipairs({ "GUI", "BattlePass", "BattlePassDetails", "LevelInfo", "Current", "TextLabel" }) do
      o = o and o:FindFirstChild(nome)
    end
    if not (o and o:IsA("TextLabel")) then return nil end
    local n = tonumber(o.Text:match("^%s*(%d+)%s*$"))
    if not n or n < 1 or n > 500 then return nil end
    -- 1 pode ser o texto padrão: só confia se a tela estiver aberta
    if n == 1 and not isVisible(o) then return nil end
    return n
  end

  local ultimoBp
  local function gravarPasse()
    local n = passeNivel()
    if not n then return end
    if Cfg.get("bp_level", "") ~= tostring(n) then Cfg.set("bp_level", tostring(n)) end
    if n ~= ultimoBp then
      ultimoBp = n
      log("nível do passe: " .. n)
    end
  end

  local fromGuiAnt = Levels.fromGui
  function Levels.fromGui(bp)
    if bp then return IN_LOBBY and passeNivel() or nil end
    return fromGuiAnt(bp)
  end

  if IN_LOBBY then
    local tok = {}
    G.LGM_LV = tok -- encerra os loops do FIX8/FIX9 (inclusive o que imprimia "passe?:")
    task.spawn(function()
      while G.LGM_LV == tok do
        pcall(function()
          local n = tonumber((function()
            local o = pg()
            for _, nome in ipairs({ "GUI", "PlayHUD", "XPBar", "LevelBox", "LevelStack", "LevelValue" }) do
              o = o and o:FindFirstChild(nome)
            end
            return o and o.Text:gsub("%D", "")
          end)())
          if n and n >= 1 and Cfg.get("acc_level", "") ~= tostring(n) then
            Cfg.set("acc_level", tostring(n))
            log("nível de conta: " .. n)
          end
        end)
        pcall(gravarPasse)
        task.wait(3)
      end
    end)
  end

  -- toast "LGM ... loaded": esconde por 60s e mostra onde ele está
  local avisou = false
  local function limpar()
    local raizes = { game:GetService("CoreGui"), pg() }
    if gethui then table.insert(raizes, gethui()) end
    for _, raiz in ipairs(raizes) do
      pcall(function()
        for _, d in ipairs(raiz:GetDescendants()) do
          if (d:IsA("TextLabel") or d:IsA("TextButton")) then
            local t = d.Text:lower()
            if t:find("lgm", 1, true) and (t:find("loaded", 1, true) or t:find("carregad", 1, true)) then
              if not avisou then
                avisou = true
                log("toast encontrado:", d:GetFullName())
              end
              local caixa = d.Parent
              if caixa and caixa:IsA("Frame") and #caixa:GetChildren() <= 6 then
                caixa.Visible = false
              end
              d.Visible = false
            end
          end
        end
      end)
    end
  end
  task.spawn(function()
    for _ = 1, 120 do
      limpar()
      task.wait(0.5)
    end
  end)
end
-- [FIX11] RightCtrl que sempre volta + botão "L" arrastável
do
  local UIS = game:GetService("UserInputService")
  local RS = game:GetService("RunService")

  if type(toggleMinimize) ~= "function" or type(Gui) ~= "table" then
    log("FIX11: toggleMinimize/Gui fora de alcance — cole este bloco no fim do arquivo")
  else
    -- limpa o que uma execução anterior deixou
    local velho = G.LGM_RC
    if velho then
      for _, c in ipairs(velho.conns) do pcall(function() c:Disconnect() end) end
      if velho.gui then pcall(function() velho.gui:Destroy() end) end
    end
    local est = { conns = {} }
    G.LGM_RC = est

    -- conta quantas vezes o toggle é chamado por tecla (diagnóstico)
    local chamadas = 0
    local tmOrig = toggleMinimize
    toggleMinimize = function(...)
      chamadas += 1
      return tmOrig(...)
    end

    -- estado de minimizado no frame anterior (= antes dos handlers da tecla)
    local antes = Gui.minimized
    table.insert(est.conns, RS.Heartbeat:Connect(function() antes = Gui.minimized end))

    table.insert(est.conns, UIS.InputBegan:Connect(function(input)
      if input.KeyCode ~= Enum.KeyCode.RightControl then return end
      local ant = antes
      chamadas = 0
      task.delay(0.15, function()
        local n = chamadas
        if Gui.minimized ~= ant then
          log("RightCtrl: ok (handler original, " .. n .. " chamada)")
        else
          log("RightCtrl: handler original não resolveu (" .. n .. " chamada(s)) — forçando")
          toggleMinimize()
        end
      end)
    end))

    -- botão "L" arrastável
    local okp, pai = pcall(function() return (gethui and gethui()) or game:GetService("CoreGui") end)
    if not okp or not pai then pai = LocalPlayer:FindFirstChildOfClass("PlayerGui") end

    local sg = Instance.new("ScreenGui")
    sg.Name = tostring(math.random(100000000, 900000000))
    sg.ResetOnSpawn = false
    sg.IgnoreGuiInset = true
    sg.DisplayOrder = 999999

    local TAM = 26
    local function viewport()
      local cam = workspace.CurrentCamera
      return cam and cam.ViewportSize or Vector2.new(1280, 720)
    end
    local function limitar(x, y)
      local vp = viewport()
      return math.clamp(x, 0, math.max(0, vp.X - TAM)), math.clamp(y, 0, math.max(0, vp.Y - TAM))
    end

    -- posição salva ("x,y") ou meio da esquerda
    local px, py = 6, viewport().Y / 2
    local sx, sy = tostring(Cfg.get("lbtn", "")):match("^(%-?%d+),(%-?%d+)$")
    if sx then px, py = tonumber(sx), tonumber(sy) end
    px, py = limitar(px, py)

    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(TAM, TAM)
    b.Position = UDim2.fromOffset(px, py)
    b.BackgroundColor3 = Color3.new(0, 0, 0)
    b.BackgroundTransparency = 0.25
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 14
    b.Text = "L"
    b.AutoButtonColor = false
    b.Visible = false
    b.Parent = sg
    local uc = Instance.new("UICorner")
    uc.CornerRadius = UDim.new(0, 6)
    uc.Parent = b
    sg.Parent = pai
    est.gui = sg

    local arrastando, moveu = false, false
    local iniMouse, iniPos

    table.insert(est.conns, b.InputBegan:Connect(function(input)
      if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        arrastando, moveu = true, false
        iniMouse = Vector2.new(input.Position.X, input.Position.Y)
        iniPos = Vector2.new(b.Position.X.Offset, b.Position.Y.Offset)
      end
    end))

    table.insert(est.conns, UIS.InputChanged:Connect(function(input)
      if not arrastando then return end
      if input.UserInputType ~= Enum.UserInputType.MouseMovement
        and input.UserInputType ~= Enum.UserInputType.Touch then return end
      local d = Vector2.new(input.Position.X, input.Position.Y) - iniMouse
      if not moveu and d.Magnitude < 4 then return end -- tolerância: clique não vira arrasto
      moveu = true
      local x, y = limitar(iniPos.X + d.X, iniPos.Y + d.Y)
      b.Position = UDim2.fromOffset(x, y)
    end))

    table.insert(est.conns, UIS.InputEnded:Connect(function(input)
      if not arrastando then return end
      if input.UserInputType ~= Enum.UserInputType.MouseButton1
        and input.UserInputType ~= Enum.UserInputType.Touch then return end
      arrastando = false
      if moveu then
        Cfg.set("lbtn", math.floor(b.Position.X.Offset) .. "," .. math.floor(b.Position.Y.Offset))
      elseif Gui.minimized then
        toggleMinimize() -- clique sem mover: reabre a janela
      end
    end))

    task.spawn(function()
      while G.LGM_RC == est do
        b.Visible = (Gui.minimized or arrastando) and true or false
        task.wait(0.25)
      end
    end)
  end
end
