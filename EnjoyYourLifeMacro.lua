--[[
=====================================================================
  EYL 1.0.0  (Madium / PC)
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
local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do task.wait(0.1); LocalPlayer = Players.LocalPlayer end
local LOBBY_ID, MATCH_ID = 9503261072, 11739766412
local IN_LOBBY, IN_MATCH = game.PlaceId == LOBBY_ID, game.PlaceId == MATCH_ID
local UNLOADED = false
local CONNECTIONS, GUIS = {}, {}
local unload
local function track(c) CONNECTIONS[#CONNECTIONS + 1] = c; return c end
-- [FURTIVO] logs só aparecem com DEBUG = true (o jogo pode ler o console via LogService)
local DEBUG = true
local function log(...) if DEBUG then print("[EYL]", ...) end end
local function wlog(...) if DEBUG then warn("[EYL]", ...) end end
local function rand(a, b) return a + math.random() * (b - a) end
local function viewport()
  local cam = Workspace.CurrentCamera
  return (cam and cam.ViewportSize) or Vector2.new(1280, 720)
end
local function trim(s) return (tostring(s):gsub("^%s+", ""):gsub("%s+$", "")) end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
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
local function numFrom(text)
  local s = (tostring(text or ""):gsub(",", ""))
  return tonumber(s:match("(%d+)"))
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
-- espera um evento (BindableEvent) com tempo máximo. Acorda NO INSTANTE em que o evento dispara.
-- pred(...) opcional filtra o evento. Retorna true se o evento veio, false se estourou o tempo.
local function waitEvent(bind, maxT, pred)
  local gate = Instance.new("BindableEvent")
  local fired, hit, conn = false, false, nil
  local function wake(ok)
    if fired then return end
    fired, hit = true, ok
    if conn then conn:Disconnect() end
    gate:Fire()
  end
  conn = bind.Event:Connect(function(...)
    if not pred or pred(...) then wake(true) end
  end)
  task.delay(maxT, wake, false)
  if not fired then gate.Event:Wait() end
  gate:Destroy()
  return hit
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
    if ok and h then done = (pcall(function() sg.Parent = h end)) and sg.Parent ~= nil end
  end
  if not done then
    done = (pcall(function() sg.Parent = game:GetService("CoreGui") end)) and sg.Parent ~= nil
  end
  if not done then sg.Parent = LocalPlayer:WaitForChild("PlayerGui") end
  GUIS[#GUIS + 1] = sg -- o unload destrói todas, nunca sobra tela órfã
end
-- ============================================================
--  CONFIG / THEME
-- ============================================================
local CONFIG = {
  Version = "1.0.0",
  SaveFolder = "TDXMacros",
  ConfigFile = "TDXMacros/config.txt",
  ReplaceDelay = 3.5,
  ReplaceRetry = 0.5,
  ReviveWait = 25,
  RebuildWait = 45,
  ReviveTowers = {},
  RebuildTowers = {},
  PlaceConfirmWait = 4,
  UpgradeConfirmWait = 0.8,    -- confirmação do upgrade chega por evento; sem ela em 0.8s tenta de novo
  InvokeTimeout = 10,
  EventTimeout = 300,
  -- modo instantâneo: PLACE e UPGRADE executam assim que a wave chega e há dinheiro,
  -- sem esperar o segundo exato da gravação (os outros eventos seguem o tempo gravado)
  Instant = true,
  InstantTypes = { PLACE = true, UPGRADE = true },
  PlaceMaxWait = 240,          -- desiste de uma torre após tanto tempo sem conseguir
  UpgradeMaxWait = 240,
  CashRetryMin = 0.2,          -- mínimo entre tentativas (não floodar o servidor)
  CashRetryMax = 1.5,          -- máximo esperando o dinheiro subir (reserva do observador)
  ActGapMin = 0.12,            -- intervalo entre ações (aumente se o jogo flagar)
  ActGapJitter = 0.12,
  JitterMin = 0.03,            -- pausa aleatória antes de eventos NÃO instantâneos
  JitterMax = 0.12,
  GuiRefreshInterval = 1,
  SpeedEnforceInterval = 2,
  SpeedRetryDelay = 6,
  VipGamepassId = 655796534,
  MaxPlayHours = 6,            -- 0 = sem limite; passou disso, o replay para no lobby
  Offsets = {
    Enabled = true,
    Max = 0.02,                -- cada offset fica em [-Max, +Max]
    MinDiff = 0.01,            -- diferença mínima, no mesmo evento, vs as últimas partidas
    Keep = 3,                  -- partidas guardadas na memória
    Time = true,               -- offset de tempo (s)
    Position = true,           -- offset de posição (studs, X e Z) no PLACE
    File = "TDXMacros/offsets.txt",
  },
  IgnoredFiles = { "config.txt", "webhook.txt", "proxy.txt", "lang.txt", "offsets.txt" },
  SpeedOptions = { "0.5x", "OFF", "1.5x" },
  GuiW = 400,
  GuiH = 288,
  LButtonSize = 56,            -- tamanho (px) do botão "L" que reabre a janela minimizada
  -- Modo Leve: quantos objetos novos processa por frame (menor = mais suave, mais lento)
  FastBatch = 120,
  -- movimento aleatório durante o replay
  MoveHoldMin = 0.4,           -- segura cada direção entre MoveHoldMin e MoveHoldMax (s)
  MoveHoldMax = 1.5,
  MoveIdleMax = 0.25,          -- pausa máxima entre uma direção e a próxima (s)
  MoveRadius = 18,             -- se passar disso (studs) do ponto inicial, volta
  MoveInLobby = false,         -- true = também anda no lobby
  MoveMouse = true,            -- mexe o cursor do mouse junto
  MouseMargin = 60,            -- o cursor nunca chega a menos disso (px) da borda da janela
  MousePauseMax = 1.5,         -- pausa máxima entre um movimento do mouse e outro (s)
  -- ============================================================
  --  EMBED DO DISCORD (mude aqui; não precisa mexer no módulo Webhook)
  --  Os textos dos campos (ex.: "Nível da Conta Atual") ficam em STRINGS (chaves wh*)
  -- ============================================================
  Embed = {
    Username = "",             -- nome do bot ("" = o nome do webhook)
    AvatarUrl = "",            -- imagem do bot ("" = a do webhook)
    Content = "",              -- texto FORA do embed (ex.: "<@SEU_ID>" para te marcar)
    Title = "Auto Farm",       -- vira "Auto Farm — Vitória", "Auto Farm — Início da Partida"...
    ShowPlayer = true,         -- mostra seu nick abaixo do título
    Footer = "EYL {version}",  -- {version} vira o número da versão
    FooterIcon = "",
    ThumbnailUrl = "",         -- imagem pequena no canto
    ImageUrl = "",             -- imagem grande embaixo
    Timestamp = true,
    Colors = {                 -- 0xRRGGBB
      start = 0x5865F2,
      win = 0x00E682,
      lose = 0xFF3B3B,
      neutral = 0x5865F2,
    },
    Show = {                   -- false = esconde o campo
      overview = true,         -- Visão Geral (status, modo, mapa, níveis)
      rewards = true,          -- recompensas da partida
      session = true,          -- totais da sessão
      state = true,            -- estado atual
      result = true,           -- resultado
      time = true,             -- tempo da partida
    },
  },
}
local THEME = {
  bg         = Color3.fromRGB(0, 0, 0),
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
local Cfg, Lang, Store, Detector, Toast = {}, { code = "pt" }, {}, {}, {}
local Net, Wave, Match, Reg, Act = {}, { current = -1, startClock = os.clock(), lastWSC = 0 }, {}, {}, {}
local Fast, AutoSkip, Loadout, Vip = {}, {}, {}, {}
local Speed = { mode = "OFF", mult = 1, tries = 0, lastTry = 0 }
local AutoReplace, Webhook, Lobby, Recorder, Replayer, Human = {}, {}, {}, {}, {}, {}
local Levels, Session = {}, {}
local Cash = { lastScan = -math.huge, seq = 0, mark = 0 }
local Gui = { refs = {}, macros = {}, rows = {}, minimized = false, macrosOpen = false, userMoved = false, selected = nil }
Replayer.active, Replayer.stopFlag, Replayer.running, Replayer.token = false, false, false, 0
-- observadores (disparam no instante do evento)
Wave.bind = Instance.new("BindableEvent")   -- onda mudou
Cash.bind = Instance.new("BindableEvent")   -- dinheiro SUBIU
Net.upBind = Instance.new("BindableEvent")  -- servidor confirmou um upgrade (id da torre)
local function abort() return (not Replayer.active) or Replayer.stopFlag or UNLOADED end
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
function Cfg.set(k, v) Cfg.data = Cfg.data or {}; Cfg.data[k] = tostring(v); Cfg.save() end
-- ============================================================
--  LANG
-- ============================================================
local STRINGS = {
  pt = {
    title = "EYL " .. CONFIG.Version,
    statusIdle = "PARADO", statusRec = "GRAVANDO", statusReplay = "REPLAY",
    wave = "Wave", speedTitle = "VELOCIDADE",
    fastMode = "Modo Leve", autoReplace = "Auto Replace",
    webhookTitle = "WEBHOOK", save = "SALVAR",
    rec = "●  GRAVAR  (F7)", stop = "■  PARAR  (F8)",
    macrosTitle = "MACROS",
    footer = "F7 Gravar · F8 Parar · RightCtrl Esconder",
    play = "INICIAR", stopPlay = "PARAR",
    loaded = "EYL " .. CONFIG.Version .. " carregado",
    fastOn = "Modo Leve ON", fastOff = "Modo Leve OFF",
    minimized = "Minimizado — RightCtrl ou botão L para mostrar",
    noMacros = "Nenhum macro salvo",
    selectMacro = "Selecione um macro primeiro",
    needVip = "Você não pode usar essa estratégia: precisa do VIP (Auto Skip)",
    savedMacro = "Macro salvo", emptyRec = "Nada gravado — macro descartado",
    webSaved = "Webhook salvo",
    recStarted = "GRAVANDO — F8 para parar",
    needMatch = "Gravar só funciona dentro da partida",
    hookMissing = "Executor sem hook: não dá para gravar",
    legacy = "Macro antigo (v1) — grave de novo",
    badPlace = "Place desconhecido — replay cancelado",
    mapFail = "Mapa diferente do macro: ",
    noMap = "Macro sem mapa gravado — não consigo votar. Grave de novo",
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
    maxPlay = "Limite de %sh atingido — replay parado",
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
    whStart = "Início da Partida", whInMatch = "Em partida",
  },
  en = {
    title = "EYL " .. CONFIG.Version,
    statusIdle = "IDLE", statusRec = "RECORDING", statusReplay = "REPLAY",
    wave = "Wave", speedTitle = "SPEED",
    fastMode = "Fast Mode", autoReplace = "Auto Replace",
    webhookTitle = "WEBHOOK", save = "SAVE",
    rec = "●  RECORD  (F7)", stop = "■  STOP  (F8)",
    macrosTitle = "MACROS",
    footer = "F7 Record · F8 Stop · RightCtrl Hide",
    play = "PLAY", stopPlay = "STOP",
    loaded = "EYL " .. CONFIG.Version .. " loaded",
    fastOn = "Fast Mode ON", fastOff = "Fast Mode OFF",
    minimized = "Minimized — RightCtrl or the L button to show",
    noMacros = "No saved macros",
    selectMacro = "Select a macro first",
    needVip = "You can't use this strategy: it needs VIP (Auto Skip)",
    savedMacro = "Macro saved", emptyRec = "Nothing recorded — macro discarded",
    webSaved = "Webhook saved",
    recStarted = "RECORDING — F8 to stop",
    needMatch = "Recording only works inside a match",
    hookMissing = "Executor has no hook: cannot record",
    legacy = "Old macro (v1) — record again",
    badPlace = "Unknown place — replay cancelled",
    mapFail = "Map differs from macro: ",
    noMap = "Macro has no map saved — cannot vote. Record again",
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
    maxPlay = "%sh limit reached — replay stopped",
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
    whStart = "Match Start", whInMatch = "In match",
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
--  STORE (macros em arquivo)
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
      if not ignored then out[#out + 1] = name end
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
  lines[#lines + 1] = "# EYL " .. CONFIG.Version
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
--  DETECTOR (modos do jogo)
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
function Detector.serverName(canonical) return Detector.SERVER_NAMES[canonical] or canonical end
function Detector.resultFromText(t)
  local s = (tostring(t):gsub("\195\147", "\195\179")):lower()
  if s:find("victor", 1, true) or s:find("vit\195\179ria", 1, true) or s:find("vitoria", 1, true) then return "victory" end
  if s:find("defeat", 1, true) or s:find("derrota", 1, true) then return "defeat" end
  return nil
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
--  FAST MODE (só reduz gráficos)
--  Não mexe em PlayerGui, não esconde torres/mapa (nada de Material/Decal),
--  e processa em lotes pequenos para não travar o replay.
-- ============================================================
Fast.enabled, Fast.restoring, Fast.token = false, false, 0
Fast.originals = setmetatable({}, { __mode = "k" })
Fast.queue = {}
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
  Fast.queue = {}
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
  -- objetos novos entram na fila (nada é processado dentro do evento)
  Fast.connection = Workspace.DescendantAdded:Connect(function(d)
    if Fast.enabled and Fast.token == token then
      local q = Fast.queue
      q[#q + 1] = d
    end
  end)
  task.spawn(function()
    -- fila inicial: tudo que já existe
    for _, root in ipairs({ Lighting, Workspace }) do
      local list = root:GetDescendants()
      local q = Fast.queue
      for i = 1, #list do
        q[#q + 1] = list[i]
        if i % 5000 == 0 then task.wait() end
      end
    end
    -- worker: lotes pequenos por frame; cede a vez quando o macro está agindo
    local head = 1
    while Fast.enabled and Fast.token == token and not UNLOADED do
      local q = Fast.queue
      if head > #q then
        Fast.queue, head = {}, 1
        task.wait(0.25)
      else
        for _ = 1, CONFIG.FastBatch do
          if head > #q then break end
          applyFast(q[head])
          head += 1
        end
        task.wait()
        if Act.busy then task.wait(0.05) end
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
  Fast.queue = {}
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
Reg.learned = {}
function Reg.reset()
  Reg.byNum, Reg.byId, Reg.known, Reg.order, Reg.nextNum = {}, {}, {}, {}, 1
  Reg.gen = Reg.gen + 1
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
-- mutex das ações do replay (só libera à força se o dono morreu)
Act.busy, Act.last, Act.holder = false, 0, nil
local function freeIfDead()
  local h = Act.holder
  if Act.busy and (h == nil or (type(h) == "thread" and coroutine.status(h) == "dead")) then
    Act.busy, Act.holder = false, nil
  end
end
function Act.run(fn)
  local guard = 0
  while Act.busy and guard < 600 do
    freeIfDead()
    task.wait(0.05)
    guard += 1
  end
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
function Wave.set(n)
  if type(n) ~= "number" then return end
  n = math.floor(n)
  if n == Wave.current then return end
  Wave.current = n
  Wave.startClock = os.clock()
  log("wave " .. n)
  Wave.bind:Fire(n) -- acorda quem espera a wave
end
function Wave.poll()
  if not Match.live() then return end -- sem sinal real do servidor, o "1" da GUI engana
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
Match.ended, Match.endData, Match.assumed = false, nil, false
Match.watchToken = 0
-- a partida só conta como começada quando o servidor manda onda >= 1
-- (a onda 0 ao entrar fazia o script pular a votação)
function Match.live()
  return Match.assumed or ((Wave.lastWSC or 0) > 0 and Wave.current >= 1)
end
function Match.voting()
  local g = pgFind("Interface.MapVotingScreen")
  return g ~= nil and isVisible(g)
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
function Match.startEndWatch()
  Match.watchToken += 1
  local my = Match.watchToken
  task.spawn(function()
    local hits = 0
    while not UNLOADED and Match.watchToken == my and not Match.ended and not abort() do
      task.wait(1.5)
      local ok, r = pcall(Match.endedByGui)
      if ok and r then hits += 1 else hits = 0 end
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
-- eventos do servidor na partida
local function onSpawnTimers(a)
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
-- observador de upgrade: o servidor confirmou -> acorda quem espera
local function onUpgradeQueue(a)
  local e = type(a) == "table" and a[1]
  local id = type(e) == "table" and e.Hash
  if type(id) == "number" then
    Net.upAt[id] = os.clock()
    Net.upBind:Fire(id)
    Recorder.confirmUp(id)
  end
end
local function onAlive(d)
  if type(d) ~= "table" then return end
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
    log("estado do jogo:", tostring(st))
    if st == "EndScreen" then
      Match.ended, Match.endAt = true, os.clock()
      Match.endData = type(data) == "table" and data or nil
      if Match.endData then log("macro flag:", dump(Match.endData.PlayerNameToMacroFlaggedMap)) end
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
end
-- ============================================================
--  CASH (dinheiro da partida) — descobre sozinho onde está e OBSERVA a mudança.
--  Quando o valor sobe: Cash.seq += 1 e Cash.bind dispara; quem espera acorda na hora.
-- ============================================================
local CASH_WORDS = { "cash", "money", "coin", "dinheiro" }
local CASH_BAD = { "cost", "price", "shop", "upgrade", "gold", "crystal", "reward" }
local function hasWord(s, list)
  s = tostring(s):lower()
  for _, w in ipairs(list) do if s:find(w, 1, true) then return true end end
  return false
end
local function parseMoney(text)
  local s = tostring(text or ""):gsub(",", "")
  local num, suf = s:match("(%d+%.?%d*)%s*([KkMmBb]?)")
  num = tonumber(num)
  if not num then return nil end
  local mul = ({ k = 1e3, m = 1e6, b = 1e9 })[(suf or ""):lower()] or 1
  return num * mul
end
local function isOurGui(d)
  for _, g in ipairs(GUIS) do
    if d:IsDescendantOf(g) then return true end
  end
  return false
end
-- nomes do próprio texto e de até 4 ancestrais: tem "cash" e não tem "cost/price/..."
local function cashNamed(d)
  local hit, bad, cur, g = false, false, d, 0
  while cur and g < 5 do
    if hasWord(cur.Name, CASH_WORDS) then hit = true end
    if hasWord(cur.Name, CASH_BAD) then bad = true end
    cur = cur.Parent
    g += 1
  end
  return hit and not bad
end
-- retorna: rótulo, função que lê, sinal de mudança  (ou nil, nil, nil, lista de textos com $)
function Cash.find()
  local me = LocalPlayer
  for k, v in pairs(me:GetAttributes()) do
    if type(v) == "number" and hasWord(k, CASH_WORDS) then
      return "atributo do jogador: " .. k, function() return me:GetAttribute(k) end,
        me:GetAttributeChangedSignal(k)
    end
  end
  for _, d in ipairs(me:GetDescendants()) do
    if (d:IsA("IntValue") or d:IsA("NumberValue")) and hasWord(d.Name, CASH_WORDS) then
      return "valor: " .. d:GetFullName(), function()
        if not d.Parent then error("sumiu") end
        return d.Value
      end, d:GetPropertyChangedSignal("Value")
    end
  end
  local pg = me:FindFirstChildOfClass("PlayerGui")
  if not pg then return nil end
  local dollars = {}
  for _, d in ipairs(pg:GetDescendants()) do
    if d:IsA("TextLabel") and not isOurGui(d) and isVisible(d) then
      local t = d.Text
      if t:match("^%s*%$?%s*[%d,%.]+%s*[KkMmBb]?%s*$") and parseMoney(t) and cashNamed(d) then
        return "texto: " .. d:GetFullName(), function()
          if not d.Parent then error("sumiu") end
          return d.Text
        end, d:GetPropertyChangedSignal("Text")
      end
      if t:find("$", 1, true) and #dollars < 6 then dollars[#dollars + 1] = d:GetFullName() .. " = " .. t end
    end
  end
  return nil, nil, nil, dollars
end
local function cashValue(v)
  if type(v) == "number" then return v end
  return parseMoney(v)
end
-- chamado a cada mudança da fonte: se SUBIU, avisa quem espera
function Cash.onChange()
  if not Cash.getter then return end
  local ok, raw = pcall(Cash.getter)
  if not ok then
    Cash.getter = nil
    if Cash.conn then pcall(function() Cash.conn:Disconnect() end); Cash.conn = nil end
    return
  end
  local v = cashValue(raw)
  if not v then return end
  local prev = Cash.last
  Cash.last = v
  if prev and v > prev then
    Cash.seq += 1
    Cash.bind:Fire(v)
  end
end
-- scan é caro: só roda a cada 5s até achar
function Cash.read(noScan)
  if not IN_MATCH then return nil end
  if not Cash.getter then
    if noScan or os.clock() - Cash.lastScan < 5 then return nil end
    Cash.lastScan = os.clock()
    local label, fn, sig, dollars = Cash.find()
    if not fn then
      if not Cash.warned then
        Cash.warned = true
        log("dinheiro: não achei fonte — vou retentar por tempo (0.6s)")
        for _, s in ipairs(dollars or {}) do log("  texto com $: " .. s) end
      end
      return nil
    end
    Cash.getter, Cash.label, Cash.last = fn, label, nil
    log("dinheiro: fonte = " .. label)
    if sig then
      Cash.conn = track(sig:Connect(Cash.onChange))
      log("dinheiro: observador ligado")
    end
    Cash.onChange() -- guarda o valor inicial
  end
  local ok, v = pcall(Cash.getter)
  if not ok then
    Cash.getter = nil
    if Cash.conn then pcall(function() Cash.conn:Disconnect() end); Cash.conn = nil end
    return nil
  end
  return cashValue(v)
end
function Cash.peek() return Cash.read(true) end
-- espera o dinheiro SUBIR (por evento); sai por tempo se não subir
function Cash.waitRise(maxT)
  return waitEvent(Cash.bind, maxT)
end
-- pausa entre tentativas: mínimo curto, e sai NA HORA em que o dinheiro sobe.
-- Se já subiu desde o início da tentativa (Cash.mark), não espera mais nada.
function Cash.pause(maxT)
  Cash.read() -- procura/atualiza a fonte
  local mark = Cash.mark
  task.wait(CONFIG.CashRetryMin)
  if UNLOADED or Match.ended then return end
  if not Cash.getter then
    task.wait(math.max(0, math.min(maxT, 0.6) - CONFIG.CashRetryMin))
    return
  end
  if Cash.seq ~= mark then return end
  Cash.waitRise(math.max(0.05, maxT - CONFIG.CashRetryMin))
end
-- ============================================================
--  SPEED (remote) · AUTO SKIP · LOADOUT · VIP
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
--  NÍVEIS (conta e passe) — lidos do lobby e guardados no config
-- ============================================================
local function validLevel(n) return n and n >= 1 and n <= 500 and n or nil end
function Levels.readAccount()
  local o = pgFind("GUI.PlayHUD.XPBar.LevelBox.LevelStack.LevelValue")
  if not (o and o:IsA("TextLabel")) then return nil end
  return validLevel(tonumber(o.Text:match("^%s*(%d+)%s*$")))
end
-- só aceita leitura coerente: XP "a/b", "próximo" = atual + 1
function Levels.readPass()
  local base = pgFind("GUI.BattlePass.BattlePassDetails.LevelInfo")
  if not base then return nil end
  local function txt(name)
    local o = base:FindFirstChild(name)
    o = o and o:FindFirstChild("TextLabel")
    return (o and o:IsA("TextLabel")) and o.Text or nil
  end
  local cur, nxt, xp = txt("Current"), txt("Next"), txt("XP")
  if not cur then return nil end
  local lv = validLevel(tonumber(cur:match("^%s*(%d+)%s*$")))
  local xs = tostring(xp or ""):gsub(",", "")
  local a, b = xs:match("(%d+)%s*/%s*(%d+)")
  a, b = tonumber(a), tonumber(b)
  local nn = tonumber(tostring(nxt or ""):match("^%s*(%d+)%s*$"))
  local ok = lv and a and b and b > 0 and a <= b and (not nn or nn == lv + 1)
  local raw = tostring(cur) .. "|" .. tostring(nxt) .. "|" .. tostring(xp)
  if raw ~= Levels.lastRaw then
    Levels.lastRaw = raw
    log(string.format("passe lido: atual=%q próximo=%q xp=%q -> %s",
      tostring(cur), tostring(nxt), tostring(xp), ok and tostring(lv) or "recusado"))
  end
  return ok and lv or nil
end
function Levels.update()
  if IN_LOBBY then
    if not Levels.purged then
      Levels.purged = true
      Cfg.set("bp_level", "") -- descarta valor velho de versões anteriores
    end
    local acc, bp = Levels.readAccount(), Levels.readPass()
    if acc and tostring(acc) ~= Cfg.get("acc_level", "") then
      Cfg.set("acc_level", acc)
      log("nível de conta: " .. acc)
    end
    if bp then
      if Levels.cand ~= bp then
        Levels.cand, Levels.candAt = bp, os.clock()
      elseif os.clock() - Levels.candAt >= 3 then -- mesmo valor por 3s
        Levels.passReady = true
        if tostring(bp) ~= Cfg.get("bp_level", "") then
          Cfg.set("bp_level", bp)
          log("nível do passe: " .. bp)
        end
      end
    else
      Levels.cand = nil
    end
  end
  return validLevel(tonumber(Cfg.get("acc_level", ""))), validLevel(tonumber(Cfg.get("bp_level", "")))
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
--  WEBHOOK — o visual do embed se muda em CONFIG.Embed (topo do arquivo)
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
  local E = CONFIG.Embed
  local payload = { embeds = { embed } }
  if E.Username ~= "" then payload.username = E.Username end
  if E.AvatarUrl ~= "" then payload.avatar_url = E.AvatarUrl end
  if E.Content ~= "" then payload.content = E.Content end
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
-- monta o embed a partir de CONFIG.Embed
local function buildEmbed(title, color, fields)
  local E = CONFIG.Embed
  local e = {
    title = E.Title .. " — " .. title,
    color = color,
    fields = fields,
    footer = { text = (tostring(E.Footer):gsub("{version}", CONFIG.Version)) },
  }
  if E.ShowPlayer then e.description = LocalPlayer.Name end
  if E.FooterIcon ~= "" then e.footer.icon_url = E.FooterIcon end
  if E.ThumbnailUrl ~= "" then e.thumbnail = { url = E.ThumbnailUrl } end
  if E.ImageUrl ~= "" then e.image = { url = E.ImageUrl } end
  if E.Timestamp then e.timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ") end
  return e
end
local function addField(list, key, name, value)
  if CONFIG.Embed.Show[key] ~= false then
    list[#list + 1] = { name = name, value = value, inline = false }
  end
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
local function whValue(x)
  if x == nil or x == "" or x == "N/A" then return "N/A" end
  return tostring(x)
end
local function whOverview(macro, accLevel, bpLevel)
  local L, sep = Lang.t, "┃ "
  local statusTxt = Recorder.active and L("whStRec") or (Replayer.active and L("whStReplay") or L("whStIdle"))
  return table.concat({
    sep .. L("whStatus") .. ": " .. statusTxt,
    sep .. L("whMode") .. ": " .. whValue(Match.mode or macro.mode),
    sep .. L("whMap") .. ": " .. whValue(Match.map or macro.map),
    sep .. L("whAccLevel") .. ": " .. (accLevel and tostring(accLevel) or "N/A"),
    sep .. L("whBpLevel") .. ": " .. (bpLevel and tostring(bpLevel) or "N/A"),
  }, "\n")
end
function Webhook.begin(macro)
  Webhook.matchActive, Webhook.resultSent, Webhook.startedAt = true, false, os.clock()
  local L = Lang.t
  local okL, accLevel, bpLevel = pcall(Levels.update)
  if not okL then accLevel, bpLevel = nil, nil end
  local sGold, sCrystals = Session.get()
  local fields = {}
  addField(fields, "overview", L("whOverview"), whOverview(macro, accLevel, bpLevel))
  addField(fields, "session", L("whSession"), string.format("%s: %s | %s: %s",
    L("whGold"), fmtNum(sGold), L("whCrystals"), fmtNum(sCrystals)))
  addField(fields, "state", L("whState"), L("whInMatch"))
  Webhook.post(buildEmbed(L("whStart"), CONFIG.Embed.Colors.start, fields))
end
function Webhook.finish(macro, result, sure)
  if Webhook.resultSent then return end
  Webhook.resultSent = true
  if (Webhook.startedAt or 0) == 0 then Webhook.startedAt = os.clock() end
  Match.fillFromGui()
  local L, me, uid = Lang.t, LocalPlayer.Name, LocalPlayer.UserId
  local d = Match.endData
  if DEBUG then
    if type(d) == "table" then
      for k, v in pairs(d) do log("endData." .. tostring(k) .. " = " .. dump(v)) end
    else
      log("endData ausente (recompensas só pela GUI)")
    end
  end
  local function mine(m)
    if type(m) ~= "table" then return nil end
    local x = m[me]
    if x == nil then x = m[uid] end
    if x == nil then x = m[tostring(uid)] end
    return x
  end
  if type(d) == "table" then
    -- resultado confirmado pelo servidor
    if type(d.Victory) == "boolean" then
      result, sure = (d.Victory and "victory" or "defeat"), true
    end
    -- cristais com bônus
    if mine(d.PlayerNameToCrystalsMap) ~= nil then
      d.PlayerNameToBaseCrystalsMap = d.PlayerNameToCrystalsMap
    end
    -- na derrota, o que faltar vira 0 em vez de N/A
    if result == "defeat" then
      for _, p in ipairs({
        { "PlayerNameToGoldMap", "gold" }, { "PlayerNameToXPMap", "xp" }, { "PlayerNameToBaseCrystalsMap", "crystal" },
      }) do
        local m = d[p[1]]
        if m == nil then m = {}; d[p[1]] = m end
        if type(m) == "table" and mine(m) == nil and Webhook.guiReward(p[2]) == nil then m[me] = 0 end
      end
    end
  end
  local function pick(key) return tonumber(mine(d and d[key])) end
  local gold, xp, crystals = pick("PlayerNameToGoldMap"), pick("PlayerNameToXPMap"), pick("PlayerNameToBaseCrystalsMap")
  if gold == nil then gold = Webhook.guiReward("gold") end
  if xp == nil then xp = Webhook.guiReward("xp") end
  if crystals == nil then crystals = Webhook.guiReward("crystal") end
  Session.add(gold, crystals)
  local sGold, sCrystals = Session.get()
  local accLevel, bpLevel = Levels.update()
  local resultTxt = (result == "victory" and L("whWin")) or (result == "defeat" and L("whLose")) or L("whEnd")
  local resultLine = resultTxt .. (sure and "" or (" (" .. L("whUnsure") .. ")"))
  local secs = (d and type(d.TimeElapsed) == "number") and d.TimeElapsed or (os.clock() - Webhook.startedAt)
  secs = math.max(0, math.floor(secs))
  local timeTxt = string.format("%dm %ds", math.floor(secs / 60), secs % 60)
  local rewards = string.format("%s: %s | %s: %s | %s: %s",
    L("whGold"), fmtNum(gold), L("whCrystals"), fmtNum(crystals), L("whXP"), fmtNum(xp))
  local totals = string.format("%s: %s | %s: %s", L("whGold"), fmtNum(sGold), L("whCrystals"), fmtNum(sCrystals))
  local C = CONFIG.Embed.Colors
  local color = C.neutral
  if result == "victory" then color = C.win elseif result == "defeat" then color = C.lose end
  local fields = {}
  addField(fields, "overview", L("whOverview"), whOverview(macro, accLevel, bpLevel))
  addField(fields, "rewards", L("whRewards"), rewards)
  addField(fields, "session", L("whSession"), totals)
  addField(fields, "state", L("whState"), L("whReturning"))
  addField(fields, "result", L("whResult"), resultLine)
  addField(fields, "time", L("whTime"), timeTxt)
  Webhook.post(buildEmbed(resultTxt, color, fields))
  Webhook.matchActive = false
end
-- ============================================================
--  LOBBY
-- ============================================================
Lobby.party = nil
function Lobby.setup()
  Net.on("PartyDataUpdate", function(d) if type(d) == "table" then Lobby.party = d end end)
end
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
Recorder.handlers.PlaceTower = function(stamp, name, pos, rot)
  if type(name) ~= "string" or typeof(pos) ~= "Vector3" then return end
  if (Recorder.stampLogs or 0) < 3 then
    Recorder.stampLogs = (Recorder.stampLogs or 0) + 1
    -- sem ':' aqui: estamos dentro do hook de __namecall
    local okT, srv = pcall(function() return Workspace.GetServerTimeNow(Workspace) end)
    log(string.format("PlaceTower arg1 = %s (%s) | os.time=%d | os.clock=%.1f | servidor=%s",
      tostring(stamp), typeof(stamp), os.time(), os.clock(), okT and string.format("%.1f", srv) or "?"))
  end
  local n = Reg.nextNum
  Reg.nextNum = n + 1
  local ev = Recorder.add("PLACE", string.format("%d,%s,%.4f,%.4f,%.4f,%s,%s", n, name, pos.X, pos.Y, pos.Z, tostring(rot or 0), fmtMult()))
  ev.n, ev.tname = n, name
  Reg.add({ n = n, name = name, pos = pos, rot = rot or 0, ups = {}, alive = true })
  Net.pushPending(n)
end
-- upgrade: grava + mostra no console qual torre/caminho e se o servidor confirmou
Recorder.handlers.TowerUpgradeRequest = function(id, path, qty)
  local n = Reg.byId[id]
  if not n then
    Recorder.unknown += 1
    log("upgrade ignorado: torre desconhecida (id=" .. tostring(id) .. ") — não foi colocada durante a gravação")
    return
  end
  local p, q = tonumber(path) or 1, tonumber(qty) or 1
  local ev = Recorder.add("UPGRADE", string.format("%d,%d,%d,%s", n, p, q, fmtMult()))
  ev.up = { p, q }
  local queue = Recorder.upQ[id]
  if not queue then queue = {}; Recorder.upQ[id] = queue end
  queue[#queue + 1] = ev
  local tw = Reg.byNum[n]
  if tw then
    tw.upCount = tw.upCount or {}
    tw.upCount[p] = (tw.upCount[p] or 0) + q
    local cash = Cash.peek()
    log(string.format("UPGRADE gravado: torre %d (%s) | caminho %d | +%d | nível do caminho: %d%s",
      n, tostring(tw.name), p, q, tw.upCount[p], cash and (" | dinheiro: " .. fmtNum(cash)) or ""))
    task.delay(5, function()
      if Recorder.active and not ev.ok then
        tw.upCount[p] = math.max(0, (tw.upCount[p] or 0) - q)
        log(string.format("UPGRADE sem confirmação: torre %d (%s) caminho %d — provável falta de dinheiro",
          n, tostring(tw.name), p))
      end
    end)
  end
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
-- se você votar o mapa durante a gravação, o mapa é capturado
do
  local function guardaMapa(m)
    if type(m) == "string" and m ~= "" and not Match.map then
      Match.map = m
      log("mapa capturado pelo voto: " .. m)
    end
  end
  Recorder.handlers.MapVoteCast = guardaMapa
  Recorder.handlers.MapOverride = guardaMapa
end
function Recorder.spy(remote, ...)
  if not Recorder.active then return end
  local h = Recorder.handlers[remote.Name]
  if h then h(...) end
end
function Recorder.confirmUp(id)
  if not Recorder.active then return end
  local q = Recorder.upQ and Recorder.upQ[id]
  local ev = q and table.remove(q, 1)
  if ev then
    ev.ok = true
    Recorder.confirmed += 1
    local n = Reg.byId[id]
    local tw = n and Reg.byNum[n]
    if tw and ev.up then tw.ups[#tw.ups + 1] = ev.up end
    log(string.format("UPGRADE confirmado pelo servidor: torre %s (%s)", tostring(n), tw and tostring(tw.name) or "?"))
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
  Net.pendQ = {}
  Recorder.active = true
  G.TDX_SPY.active = true
  -- a gravação sempre começa com o AutoSkip desligado
  AutoSkip.set(false)
  Recorder.skipFirst = true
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
-- ============================================================
--  PLACE STAMP · LIMITE DE JOGO · OFFSETS
-- ============================================================
local function placeStamp() return os.time() end -- arg 1 do PlaceTower (hora do SO)

local function playLimitHit()
  local lim = (tonumber(CONFIG.MaxPlayHours) or 0) * 3600
  local since = tonumber(Cfg.get("play_since", ""))
  return lim > 0 and since ~= nil and (os.time() - since) >= lim
end

-- Offsets: um valor por evento e por partida, em [-Max, +Max], a >= MinDiff dos
-- valores do mesmo evento nas últimas partidas (mais recente primeiro).
-- Se não der para respeitar todas, abandona as mais antigas; a última é sempre respeitada.
-- O histórico fica em disco porque o script recarrega a cada teleporte.
local Offsets = { cur = nil }
local function round5(v) return math.floor(v * 1e5 + 0.5) / 1e5 end
local function pickOffset(prev, R, minDiff)
  for use = #prev, 0, -1 do
    local ex = {}
    for i = 1, use do ex[i] = { prev[i] - minDiff, prev[i] + minDiff } end
    table.sort(ex, function(a, b) return a[1] < b[1] end)
    local free, cur = {}, -R
    for _, iv in ipairs(ex) do
      if cur >= R then break end
      if iv[1] > cur then free[#free + 1] = { cur, math.min(iv[1], R) } end
      if iv[2] > cur then cur = iv[2] end
    end
    if cur < R then free[#free + 1] = { cur, R } end
    local total = 0
    for _, f in ipairs(free) do total = total + (f[2] - f[1]) end
    if total > 1e-4 then
      local r = math.random() * total
      for _, f in ipairs(free) do
        local w = f[2] - f[1]
        if r <= w then return f[1] + r end
        r = r - w
      end
      return free[#free][2]
    end
  end
  return rand(-R, R)
end
function Offsets.loadAll()
  local raw
  if HAS_FS then
    if isfile(CONFIG.Offsets.File) then
      local ok, c = pcall(readfile, CONFIG.Offsets.File)
      if ok then raw = c end
    end
  else
    raw = G.EYL_OFFSETS
  end
  if type(raw) ~= "string" or raw == "" then return {} end
  local ok, data = pcall(function() return HttpService:JSONDecode(raw) end)
  if ok and type(data) == "table" then return data end
  return {}
end
function Offsets.saveAll(all)
  local ok, raw = pcall(function() return HttpService:JSONEncode(all) end)
  if not ok then return end
  if HAS_FS then
    if not isfolder(CONFIG.SaveFolder) then pcall(makefolder, CONFIG.SaveFolder) end
    pcall(writefile, CONFIG.Offsets.File, raw)
  else
    G.EYL_OFFSETS = raw
  end
end
function Offsets.begin(macro)
  Offsets.cur = nil
  local O = CONFIG.Offsets
  if not O.Enabled then return end
  local events = macro.events or {}
  local n = #events
  local key = tostring(macro.name or "?")
  local all = Offsets.loadAll()
  local hist = type(all[key]) == "table" and all[key] or {}
  -- mesmo servidor (script recarregado no meio da partida): reaproveita os offsets
  local last = hist[1]
  if type(last) == "table" and game.JobId ~= "" and last.job == game.JobId
    and type(last.t) == "table" and #last.t == n then
    Offsets.cur = last
    log("offsets: reaproveitando os desta partida")
    return
  end
  local valid = {}
  for _, h in ipairs(hist) do
    if type(h) == "table" and type(h.t) == "table" and type(h.px) == "table" and type(h.pz) == "table"
      and #h.t == n and #h.px == n and #h.pz == n then
      valid[#valid + 1] = h
    end
  end
  local R, md = O.Max, O.MinDiff + 1e-4
  local function sample(field, i)
    local prev = {}
    for _, h in ipairs(valid) do prev[#prev + 1] = tonumber(h[field][i]) or 0 end
    return round5(pickOffset(prev, R, md))
  end
  local entry = { job = game.JobId, t = {}, px = {}, pz = {} }
  for i = 1, n do
    entry.t[i] = O.Time and sample("t", i) or 0
    if O.Position and events[i].type == "PLACE" then
      entry.px[i], entry.pz[i] = sample("px", i), sample("pz", i)
    else
      entry.px[i], entry.pz[i] = 0, 0
    end
  end
  table.insert(hist, 1, entry)
  while #hist > math.max(1, O.Keep) do table.remove(hist) end
  all[key] = hist
  Offsets.saveAll(all)
  Offsets.cur = entry
  log(string.format("offsets: partida registrada | histórico=%d comparadas=%d | ±%.3f, mín %.3f",
    #hist, #valid, R, O.MinDiff))
end
function Offsets.time(i)
  local c = Offsets.cur
  return c and tonumber(c.t[i]) or 0
end
function Offsets.pos(i)
  local c = Offsets.cur
  if not c then return 0, 0 end
  return tonumber(c.px[i]) or 0, tonumber(c.pz[i]) or 0
end
Replayer.warned, Replayer.skipOn = {}, false
local function warnOnce(key, msg, dur)
  if Replayer.warned[key] then return end
  Replayer.warned[key] = true
  Toast.show(msg, dur or 4)
end
local function retryDelay(n)
  return math.min(CONFIG.ReplaceRetry * 1.5 ^ (n - 1), 2) + rand(0, 0.25)
end
-- se o servidor responde nil mas a torre aparece, NÃO coloca de novo (evita duplicar)
function Replayer.placeOnce(tw)
  return Act.run(function()
    local startAt = os.clock()
    tw.idAt = 0
    Cash.mark = Cash.seq
    local entry = Net.pushPending(tw.n)
    local ok, res = Net.invoke("PlaceTower", placeStamp(), tw.name, tw.pos, tw.rot or 0)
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
function Replayer.waitId(tw)
  local t0 = os.clock()
  while not tw.id and not abort() and not Match.ended and os.clock() - t0 < 10 do task.wait(0.2) end
  return tw.id ~= nil
end
-- falhou (sem dinheiro?) -> espera o observador de dinheiro e retenta no instante em que sobe
function Replayer.place(tw, maxWait, halt)
  halt = halt or abort
  local spent, attempt, lastLog = 0, 0, 0
  while not halt() and not Match.ended do
    local a = os.clock()
    if Replayer.placeOnce(tw) then return true end
    attempt += 1
    if attempt == 1 or os.clock() - lastLog > 15 then
      lastLog = os.clock()
      log(string.format("colocar %s falhou (tentativa %d) [%s] — esperando dinheiro", tostring(tw.name), attempt, tostring(Replayer.lastPlaceErr or "?")))
    end
    Cash.pause(CONFIG.CashRetryMax)
    spent = spent + (os.clock() - a)
    if spent > maxWait then return false end
  end
  return false
end
-- o servidor confirma pelo TowerUpgradeQueueUpdated (observador Net.upBind).
-- Confirmação tardia conta como sucesso (não reenvia).
function Replayer.upgradeOnce(tw, path, qty)
  if not tw.id then task.wait(0.1); return false end
  if tw.upSentAt and (Net.upAt[tw.id] or 0) >= tw.upSentAt then
    tw.upSentAt = nil
    return true
  end
  local id = tw.id
  local ok = Act.run(function()
    local t0 = os.clock()
    tw.upSentAt = t0
    Cash.mark = Cash.seq
    Net.fire("TowerUpgradeRequest", id, path, qty)
    local hit = waitEvent(Net.upBind, CONFIG.UpgradeConfirmWait, function(eid) return eid == id end)
    if not hit and (Net.upAt[id] or 0) < t0 then return false end
    tw.upSentAt = nil
    return true
  end)
  if not ok then Cash.pause(CONFIG.CashRetryMax) end
  return ok
end
function Replayer.upgrade(tw, path, qty, maxWait, halt)
  halt = halt or abort
  tw.upSentAt = nil
  local spent, attempt, lastLog = 0, 0, 0
  while not halt() and not Match.ended do
    local a = os.clock()
    if Replayer.upgradeOnce(tw, path, qty) then return true end
    attempt += 1
    if attempt == 1 or os.clock() - lastLog > 15 then
      lastLog = os.clock()
      log(string.format("upgrade da torre %d sem confirmação (tentativa %d) — esperando dinheiro", tw.n, attempt))
    end
    spent = spent + (os.clock() - a)
    if spent > maxWait then return false end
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
    local dx, dz = Offsets.pos(ev.idx or 0)
    local tw = { n = n, name = f[2], pos = Vector3.new(x + dx, y, z + dz), rot = tonumber(f[6]) or 0, ups = {}, alive = false }
    Reg.add(tw)
    if Replayer.place(tw, CONFIG.PlaceMaxWait) then tw.alive = true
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
      if Replayer.upgrade(tw, path, qty, CONFIG.UpgradeMaxWait) then tw.ups[#tw.ups + 1] = { path, qty }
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
function Replayer.runEvents(macro)
  local total = #macro.events
  local O = CONFIG.Offsets
  for i, ev in ipairs(macro.events) do
    if abort() or Match.ended then return end
    -- a wave sempre é respeitada (observador: acorda no instante em que a wave chega)
    while Wave.current < ev.wave and not abort() and not Match.ended do
      Wave.sync()
      waitEvent(Wave.bind, 0.5)
    end
    local instant = CONFIG.Instant and CONFIG.InstantTypes[ev.type]
    local off = Offsets.time(i)
    if not instant then
      while not abort() and not Match.ended and Wave.current == ev.wave do
        local need = ev.t * (ev.mult or 1) / math.max(Speed.mult or 1, 0.1) + off
        if os.clock() - Wave.startClock >= need then break end
        task.wait(0.05)
      end
    end
    if abort() or Match.ended then return end
    if not instant then
      task.wait(rand(CONFIG.JitterMin, CONFIG.JitterMax))
    elseif O.Enabled and O.Time then
      task.wait(math.max(0, off + O.Max)) -- instantâneo não pode adiantar: desloca a faixa para >= 0
    end
    if abort() or Match.ended then return end
    log(string.format("evento %d/%d: %s (wave %d)%s", i, total, ev.type, ev.wave, instant and " [instantâneo]" or ""))
    ev.idx = i
    Replayer.runGuarded(ev)
  end
end
-- ============================================================
--  AUTO REPLACE
-- ============================================================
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
-- ============================================================
--  REPLAYER · partida / ciclo / play / stop
-- ============================================================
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
  local okO, errO = pcall(Offsets.begin, macro)
  if not okO then wlog("offsets: " .. tostring(errO)) end
  local mp = macro.map or "N/A"
  log(string.format("replay na partida | mapa do macro=%s | modo=%s | onda=%s | live=%s | votação visível=%s",
    tostring(mp), tostring(macro.mode), tostring(Wave.current), tostring(Match.live()), tostring(Match.voting())))
  if mp == "N/A" or mp == "" then Toast.show(Lang.t("noMap"), 6) end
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
      if abort() then
        log("replay interrompido (stop/descarregado) antes do fim dos eventos")
        return
      end
      log("todos os eventos executados, aguardando o fim da partida")
      while not abort() and not Match.ended do task.wait(0.5) end
    end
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
-- lobby: espera o passe ser confirmado (máx. 20s) antes de iniciar a partida
function Replayer.cycle(macro)
  if IN_LOBBY then
    if playLimitHit() then
      Toast.show(string.format(Lang.t("maxPlay"), CONFIG.MaxPlayHours), 8)
      Replayer.stop()
      return
    end
    Toast.show(Lang.t("lobbyStart"), 3)
    local t0 = os.clock()
    while not Levels.passReady and os.clock() - t0 < 20 and not abort() do
      pcall(Levels.update)
      task.wait(0.5)
    end
    if abort() then return end
    if not Levels.passReady then log("passe não confirmado em 20s — seguindo sem ele") end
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
  if not resumed or not tonumber(Cfg.get("play_since", "")) then Cfg.set("play_since", os.time()) end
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
  -- loga quem chamou (ajuda a descobrir o que parou o replay)
  local tb = (debug and debug.traceback and debug.traceback("", 2)) or ""
  log("Replayer.stop | keepResume=" .. tostring(keepResume) .. "\n" .. tb)
  Replayer.stopFlag = true
  Replayer.active = false
  if not keepResume then Cfg.set("replay_on", "off") end
  Gui.refresh(true)
  Gui.updateRows()
end
-- ============================================================
--  HUMANIZER — durante o replay: W/A/S/D quase contínuo + mouse passeando
--  DENTRO da janela do Roblox (nunca a menos de MouseMargin px da borda).
--  Só roda com o Roblox em foco, e para quando o macro está agindo (teclas).
-- ============================================================
Human.enabled = true
Human.held = {}
Human.focused = true
Human.DIRS = {
  W = { Enum.KeyCode.W, Vector3.new(0, 0, -1), "S" },
  S = { Enum.KeyCode.S, Vector3.new(0, 0, 1), "W" },
  A = { Enum.KeyCode.A, Vector3.new(-1, 0, 0), "D" },
  D = { Enum.KeyCode.D, Vector3.new(1, 0, 0), "A" },
}
Human.NAMES = { "W", "A", "S", "D" }
pcall(function() Human.vim = game:GetService("VirtualInputManager") end)
Human.canMouse = (mousemoverel ~= nil) or (Human.vim ~= nil)
function Human.key(kc, down)
  if Human.vim then
    local ok = pcall(function() Human.vim:SendKeyEvent(down, kc, false, game) end)
    if ok then return true end
  end
  local fn
  if down then fn = keypress else fn = keyrelease end
  if fn then return (pcall(fn, kc.Value)) end
  return false
end
function Human.releaseAll()
  for n in pairs(Human.held) do pcall(Human.key, Human.DIRS[n][1], false) end
  Human.held = {}
end
-- condições para mexer teclado/mouse
function Human.canRun()
  if UNLOADED or Recorder.active or not Replayer.active or Replayer.stopFlag or Match.ended then return false end
  if not IN_MATCH and not CONFIG.MoveInLobby then return false end
  if not Human.focused or UIS:GetFocusedTextBox() then return false end
  -- se o executor sabe se o Roblox é a janela ativa, respeita (não mexe o mouse em outro programa)
  local act = isrbxactive or iswindowactive
  if act then
    local ok, v = pcall(act)
    if ok and v == false then return false end
  end
  return true
end
-- segura as teclas por 'dur' segundos; sai antes se o macro precisar agir
function Human.hold(names, dur)
  local ch = LocalPlayer.Character
  local h = ch and ch:FindFirstChildOfClass("Humanoid")
  if not h or h.Health <= 0 then task.wait(0.5); return end
  local pressed, soft, vec = {}, false, Vector3.zero
  for _, n in ipairs(names) do
    if Human.key(Human.DIRS[n][1], true) then
      Human.held[n] = true
      pressed[#pressed + 1] = n
    else -- sem input virtual: move o Humanoid direto
      soft = true
      vec = vec + Human.DIRS[n][2]
    end
  end
  local t0 = os.clock()
  while os.clock() - t0 < dur and Human.canRun() and not Act.busy do
    if soft then pcall(function() h:Move(vec, true) end) end
    task.wait()
  end
  for _, n in ipairs(pressed) do
    Human.key(Human.DIRS[n][1], false)
    Human.held[n] = nil
  end
  if soft then pcall(function() h:Move(Vector3.zero, true) end) end
end
-- escolhe a próxima direção; se estiver longe do ponto inicial, volta pelo caminho contrário
function Human.pickStep(prev)
  local ch = LocalPlayer.Character
  local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
  if hrp then
    if not Human.home or Human.homeChar ~= ch then Human.home, Human.homeChar = hrp.Position, ch end
    if prev and (hrp.Position - Human.home).Magnitude > CONFIG.MoveRadius then
      local back = {}
      for i, n in ipairs(prev) do back[i] = Human.DIRS[n][3] end
      return back
    end
  end
  local a = Human.NAMES[math.random(1, 4)]
  if prev then
    if math.random() < 0.4 then
      a = Human.DIRS[prev[1]][3] -- volta
    elseif a == prev[1] then
      a = Human.NAMES[(table.find(Human.NAMES, a) % 4) + 1]
    end
  end
  local names = { a }
  if math.random() < 0.25 then -- às vezes duas teclas (diagonal)
    if a == "W" or a == "S" then names[2] = math.random() < 0.5 and "A" or "D"
    else names[2] = math.random() < 0.5 and "W" or "S" end
  end
  return names
end
function Human.walkLoop()
  local prev
  while not UNLOADED do
    if not Human.canRun() then
      Human.releaseAll()
      prev = nil
      task.wait(0.5)
    elseif Act.busy then
      task.wait(0.05) -- o macro está agindo: não segura tecla
    else
      local names = Human.pickStep(prev)
      prev = names
      local ok, err = pcall(Human.hold, names, rand(CONFIG.MoveHoldMin, CONFIG.MoveHoldMax))
      if not ok then wlog("movimento: " .. tostring(err)); Human.releaseAll(); task.wait(1) end
      task.wait(math.max(rand(0, CONFIG.MoveIdleMax), 0.03))
    end
  end
end
-- limites do cursor dentro da janela: minX, minY, maxX, maxY
-- (o Y começa 40px mais abaixo para fugir da barra superior do Roblox)
function Human.mouseBounds()
  local vp = viewport()
  local m = CONFIG.MouseMargin
  return m, m + 40, vp.X - m, vp.Y - m
end
local function trunc(x) return x >= 0 and math.floor(x) or math.ceil(x) end
function Human.moveCursor(dx, dy, cur)
  if mousemoverel then return (pcall(mousemoverel, dx, dy)) end
  if Human.vim then
    return (pcall(function() Human.vim:SendMouseMoveEvent(cur.X + dx, cur.Y + dy, game) end))
  end
  return false
end
-- anda até (tx, ty) lendo a posição REAL do cursor a cada frame;
-- cada passo é travado para o cursor nunca sair da caixa segura
function Human.mouseTo(tx, ty, maxT)
  local x0, y0, x1, y1 = Human.mouseBounds()
  tx, ty = clamp(tx, x0, x1), clamp(ty, y0, y1)
  local k = rand(0.05, 0.16) -- quanto menor, mais lento o deslizar
  local t0 = os.clock()
  while os.clock() - t0 < maxT and Human.canRun() do
    local cur = UIS:GetMouseLocation()
    local rx, ry = tx - cur.X, ty - cur.Y
    if math.abs(rx) < 3 and math.abs(ry) < 3 then return true end
    local dx = trunc(rx * k)
    local dy = trunc(ry * k)
    if dx == 0 and math.abs(rx) >= 3 then dx = rx > 0 and 2 or -2 end
    if dy == 0 and math.abs(ry) >= 3 then dy = ry > 0 and 2 or -2 end
    dx = dx + math.random(-1, 1) -- tremor leve
    dy = dy + math.random(-1, 1)
    dx = trunc(clamp(dx, x0 - cur.X, x1 - cur.X))
    dy = trunc(clamp(dy, y0 - cur.Y, y1 - cur.Y))
    if dx ~= 0 or dy ~= 0 then
      if not Human.moveCursor(dx, dy, cur) then return false end
    end
    task.wait()
  end
  return false
end
function Human.mouseWander()
  local x0, y0, x1, y1 = Human.mouseBounds()
  if x1 <= x0 or y1 <= y0 then task.wait(1); return end
  local cur = UIS:GetMouseLocation()
  local tx = clamp(cur.X + rand(-300, 300), x0, x1)
  local ty = clamp(cur.Y + rand(-200, 200), y0, y1)
  if math.random() < 0.2 then tx, ty = rand(x0, x1), rand(y0, y1) end -- às vezes cruza a tela toda
  Human.mouseTo(tx, ty, 3)
  task.wait(rand(0.1, CONFIG.MousePauseMax))
end
function Human.mouseLoop()
  if CONFIG.MoveMouse and not Human.canMouse then
    log("mouse: executor sem mousemoverel/VirtualInputManager — só as teclas vão mexer")
  end
  while not UNLOADED do
    if CONFIG.MoveMouse and Human.canMouse and Human.canRun() then
      local ok, err = pcall(Human.mouseWander)
      if not ok then wlog("mouse: " .. tostring(err)); task.wait(1) end
    else
      task.wait(0.5)
    end
  end
end
function Human.start()
  if not Human.enabled then return end
  track(UIS.WindowFocused:Connect(function() Human.focused = true end))
  track(UIS.WindowFocusReleased:Connect(function()
    Human.focused = false
    Human.releaseAll()
  end))
  task.spawn(function() task.wait(rand(3, 8)); Human.walkLoop() end)
  task.spawn(function() task.wait(rand(4, 9)); Human.mouseLoop() end)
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
-- arrastar: clampFn(x, y) -> x, y ; onEnd(moved) quando soltar
local function makeDraggable(handle, target, clampFn, onEnd)
  local dragging, dragStart, startPos, moved = false, nil, nil, false
  track(handle.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
      dragging, moved = true, false
      dragStart = Vector2.new(input.Position.X, input.Position.Y)
      startPos = Vector2.new(target.Position.X.Offset, target.Position.Y.Offset)
      local conn
      conn = input.Changed:Connect(function()
        if input.UserInputState == Enum.UserInputState.End then
          conn:Disconnect()
          dragging = false
          if onEnd then onEnd(moved) end
        end
      end)
    end
  end))
  track(UIS.InputChanged:Connect(function(input)
    if not dragging then return end
    if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
    local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStart
    if not moved and delta.Magnitude < 4 then return end -- tolerância: clique não vira arrasto
    moved = true
    local nx, ny = clampFn(startPos.X + delta.X, startPos.Y + delta.Y)
    target.Position = UDim2.new(0, nx, 0, ny)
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
  makeDraggable(drag, root, function(x, y)
    local vp = viewport()
    return clamp(x, -CONFIG.GuiW + 90, vp.X - 90), clamp(y, 0, vp.Y - 44)
  end, function(moved) if moved then Gui.userMoved = true end end)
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
  local tReplace = makeToggle(root, 12, Lang.t("autoReplace"))
  local tFast    = makeToggle(root, 136, Lang.t("fastMode"))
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
  -- botão "L": aparece só com a janela minimizada; arraste para mover, clique para reabrir
  -- o tamanho vem de CONFIG.LButtonSize
  local BTN = math.max(20, math.floor(CONFIG.LButtonSize))
  local function clampBtn(x, y)
    local vp = viewport()
    return clamp(x, 0, math.max(0, vp.X - BTN)), clamp(y, 0, math.max(0, vp.Y - BTN))
  end
  local bx, by = 6, viewport().Y / 2
  local sx, sy = tostring(Cfg.get("lbtn", "")):match("^(%-?%d+),(%-?%d+)$")
  if sx then bx, by = tonumber(sx), tonumber(sy) end
  bx, by = clampBtn(bx, by)
  local restore = mk("TextButton", {
    Name = "Restore", Position = UDim2.new(0, bx, 0, by), Size = UDim2.new(0, BTN, 0, BTN),
    BackgroundColor3 = THEME.bg, BackgroundTransparency = 0.1, BorderSizePixel = 0, AutoButtonColor = false,
    Font = Enum.Font.GothamBold, TextSize = math.floor(BTN * 0.5), TextColor3 = THEME.accent, Text = "L",
    Visible = false, ZIndex = 10,
  }, sg)
  corner(restore, math.floor(BTN * 0.25))
  mk("UIStroke", { Color = THEME.accent, Thickness = 2, Transparency = 0.4 }, restore)
  Gui.restoreBtn = restore
  makeDraggable(restore, restore, clampBtn, function(moved)
    if moved then
      Cfg.set("lbtn", math.floor(restore.Position.X.Offset) .. "," .. math.floor(restore.Position.Y.Offset))
    elseif Gui.minimized then
      Gui.toggleMinimize()
    end
  end)
  Gui.refs = {
    title = title, langBtn = langBtn, minBtn = minBtn, closeBtn = closeBtn,
    status = status, wave = waveLbl, recBtn = recBtn,
    toggles = { replace = tReplace, fast = tFast },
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
  -- clicar fora da lista de macros fecha ela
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
  if Gui.restoreBtn then Gui.restoreBtn.Visible = Gui.minimized end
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
--  HOTKEYS (F7 gravar · F8 parar · RightCtrl minimizar)
--  Registrados UMA vez; o anti-repique (0.3s) é compartilhado entre
--  ContextActionService e UserInputService.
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
  Recorder.active = false
  if G.TDX_SPY then G.TDX_SPY.fn = nil; G.TDX_SPY.active = false end
  pcall(function() Replayer.stopFlag, Replayer.active = true, false end)
  if clearResume then pcall(Cfg.set, "replay_on", "off") end
  pcall(function() Fast.disable(true, true, true) end)
  pcall(Human.releaseAll)
  for _, c in ipairs(CONNECTIONS) do pcall(function() c:Disconnect() end) end
  CONNECTIONS = {}
  pcall(function() CAS:UnbindAction(HK_NAME) end)
  for _, g in ipairs(GUIS) do pcall(function() g:Destroy() end) end -- toda tela criada, sem sobrar órfã
  GUIS = {}
  pcall(function() Wave.bind:Destroy() end)
  pcall(function() Cash.bind:Destroy() end)
  pcall(function() Net.upBind:Destroy() end)
  G.TDX_UNLOAD = nil
end
G.TDX_UNLOAD = function() unload(false) end
local booted = false
local function init()
  if booted then return end -- trava: nunca monta tudo duas vezes
  booted = true
  Cfg.load()
  Webhook.load()
  Lang.load()
  Reg.loadLearned()
  Toast.build()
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
  Speed.startEnforcer()
  Human.start()
  if IN_MATCH then
    task.spawn(function()
      while not UNLOADED do
        pcall(Wave.poll)
        task.wait(2)
      end
    end)
    -- procura de onde ler o dinheiro e liga o observador (log: "dinheiro: fonte = ...")
    task.spawn(function()
      task.wait(4)
      for _ = 1, 24 do
        if UNLOADED or Cash.getter then break end
        pcall(Cash.read)
        task.wait(5)
      end
    end)
  end
  if IN_LOBBY then
    task.spawn(function()
      task.wait(3)
      while not UNLOADED do
        pcall(Levels.update)
        task.wait(5)
      end
    end)
  end
  -- Modo Leve liga com atraso: não disputa processamento com a entrada na partida / votação
  if Cfg.get("fastmode", "off") == "on" then
    task.delay(6, function()
      if UNLOADED then return end
      Fast.enable(true)
      Gui.refresh(true)
    end)
  end
  local resumeName = (Cfg.get("replay_on", "off") == "on") and Cfg.get("replay_macro", "") or ""
  local resuming = resumeName ~= "" and Store.read(resumeName) ~= nil
  if resuming then Gui.selected = resumeName; Gui.updateRows() end
  task.spawn(function()
    task.wait(1.0)
    pcall(Gui.placeSafely)
    if Gui.root and not Gui.minimized then Gui.root.Visible = true end
    Gui.refresh(true)
  end)
  task.delay(3, function() pcall(Gui.placeSafely) end)
  task.delay(6, function() pcall(Gui.placeSafely) end)
  if resuming then
    task.delay(1, function() if not UNLOADED then Replayer.play(resumeName, true) end end)
  end
  task.spawn(function()
    while not UNLOADED do
      task.wait(CONFIG.GuiRefreshInterval)
      if UNLOADED then break end
      pcall(Gui.refresh)
    end
  end)
  Toast.show(Lang.t("loaded"), 4.5, true)
end
init() -- única chamada
