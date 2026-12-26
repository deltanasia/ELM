--[[
=====================================================================
  EYL 1.0.0  (PC)
  No .txt das gravações, a linha "# AutoSkip=" é editável na mão:
    # AutoSkip=NONE        -> sempre desligado
    # AutoSkip=ALL         -> sempre ligado
    # AutoSkip=1-5,9,12-20 -> ligado nessas waves, desligado nas outras
  Webhook: procure "EDITE O EMBED AQUI" (CONFIG.Embed e textos wh*)
  Moeda atual do embed: CONFIG.Currency (caminhos da GUI do lobby, já preenchidos)
  Nível máximo na última wave: CONFIG.MaxOut
  Aviso de torres coladas na gravação: CONFIG.Offsets.MinSpacing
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
  GUIS[#GUIS + 1] = sg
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
  UpgradeConfirmWait = 1.6,    -- confirmação do upgrade chega por evento; sem ela em 1.6s tenta de novo
  InvokeTimeout = 10,
  PlaceMaxWait = math.huge,    -- infinito: espera o dinheiro até a partida acabar
  UpgradeMaxWait = math.huge,  -- infinito
  PlaceRichCash = 5000,        -- custo ainda desconhecido: acima disso, recusa = "dinheiro de sobra"
  PlaceRefuseSkip = 5,         -- recusas do servidor COM dinheiro de sobra antes de pular o evento
  PlaceRetryLater = 15,        -- de quanto em quanto tempo tenta de novo, em segundo plano, a torre pulada
  CashRetryMin = 0.2,
  CashRetryMax = 1.5,
  ActGapMin = 0.12,
  ActGapJitter = 0.12,
  JitterMin = 0.03,
  JitterMax = 0.12,
  GuiRefreshInterval = 1,
  SpeedEnforceInterval = 2,
  SpeedRetryDelay = 6,
  VipGamepassId = 655796534,
  MaxPlayHours = 6,            -- 0 = sem limite; passou disso, o replay para no lobby
  PassMaxAge = 1800,
  MaxOut = {
    Enabled = true,            -- na última wave (# Waves= do macro) sobe todas as torres ao máximo
    FailsToMax = 3,            -- falhas seguidas sem confirmação = caminho considerado no máximo
    RecheckEvery = 20,         -- de quanto em quanto tempo testa de novo um caminho "no máximo"
  },
  Offsets = {
    Enabled = true,
    Max = 0.02,
    MinDiff = 0.01,
    Keep = 3,
    Time = true,
    Position = true,
    File = "TDXMacros/offsets.txt",
    -- na GRAVAÇÃO: torre colocada a menos que isso de outra = aviso (toast + console).
    -- 3.06 = distância mínima do jogo (~3.0) + folga dos offsets (2 x 1.41 x 0.02). É uma estimativa.
    -- 0 = desliga o aviso.
    MinSpacing = 3.06,
  },
  AutoClaim = {
    Rewards = true,
    Missions = true,
    PassId = "",               -- "" = detecta sozinho (ex.: "XMAS26" para forçar)
    StartDelay = 8,
    Interval = 20,
    Jitter = 5,
    OpenEvery = 90,            -- a cada quantos segundos o script ABRE o passe sozinho
  },
  -- Moeda atual do embed: caminhos dos textos de Gold e Crystals no LOBBY,
  -- relativos ao PlayerGui. Vazio = campo mostra N/A.
  Currency = {
    Gold = "GUI.XPLevel.QueueFrame.CurrencyDisplay.GoldDisplay.ValueText",
    Crystals = "GUI.XPLevel.QueueFrame.CurrencyDisplay.CrystalsDisplay.ValueText",
  },
  IgnoredFiles = { "config.txt", "webhook.txt", "proxy.txt", "lang.txt", "offsets.txt" },
  SpeedOptions = { "0.5x", "OFF", "1.5x" },
  GuiW = 400,
  GuiH = 288,
  EButtonSize = 56,
  FastBatch = 120,
  -- ==========================================================
  --  EDITE O EMBED AQUI  (webhook de Vitória / Derrota / Fim da partida)
  --  Título, rodapé, cores e quais campos aparecem ficam neste bloco.
  --  Os TEXTOS dos campos ficam em STRINGS (procure "EDITE O EMBED AQUI" lá).
  --  Language: "en" / "pt" fixa o idioma do embed; "" segue o botão de idioma da janela.
  -- ==========================================================
  Embed = {
    Username = "", AvatarUrl = "", Content = "",
    Language = "en",
    Title = "Auto Farm", ShowPlayer = true,
    Footer = "EYL {version}", FooterIcon = "",
    ThumbnailUrl = "", ImageUrl = "", Timestamp = true,
    Colors = { win = 0x00E682, lose = 0xFF3B3B, neutral = 0x5865F2 },
    Show = { overview = true, rewards = true, currency = true, state = true, result = true, time = true },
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
local AutoReplace, Webhook, Lobby, Recorder, Replayer, Claim = {}, {}, {}, {}, {}, {}
local Levels, Session, Currency = {}, {}, {}
local Cash = { last = nil, seq = 0, mark = 0 }
local Gui = { refs = {}, macros = {}, rows = {}, minimized = false, macrosOpen = false, userMoved = false, selected = nil }
Replayer.active, Replayer.stopFlag, Replayer.running, Replayer.token = false, false, false, 0
Wave.bind = Instance.new("BindableEvent")
Cash.bind = Instance.new("BindableEvent")
Net.upBind = Instance.new("BindableEvent")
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
    fastMode = "Modo Leve", autoReplace = "Auto Replace", autoClaim = "Auto Claim",
    webhookTitle = "WEBHOOK", save = "SALVAR",
    rec = "●  GRAVAR  (F7)", stop = "■  PARAR  (F8)",
    macrosTitle = "MACROS",
    footer = "F7 Gravar · F8 Parar · RightCtrl Esconder",
    play = "INICIAR", stopPlay = "PARAR",
    loaded = "EYL " .. CONFIG.Version .. " carregado",
    fastOn = "Modo Leve ON", fastOff = "Modo Leve OFF",
    minimized = "Minimizado — RightCtrl ou botão E para mostrar",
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
    placeSkip = "Servidor recusou (pulado, tentando depois): ",
    unknownTower = "Torres desconhecidas ignoradas: grave desde o início",
    tooClose = "Torre %d está a %.3f da torre %d — pode falhar no replay, regrave com mais espaço",
    overrideFail = "MapOverride recusado — usando re-roll",
    replayError = "Replay parou por erros repetidos (veja o console)",
    maxPlay = "Limite de %sh atingido — replay parado",
    claimOff = "Auto Claim: desligado",
    claimMatch = "Auto Claim: só no lobby",
    claimWait = "Auto Claim: aguardando...",
    claimNoGui = "Auto Claim: não consegui abrir o passe",
    claimNoTier = "Auto Claim: tier do passe não lido",
    claimNoPass = "Auto Claim: passe não identificado",
    claimOk = "Auto Claim: tier %s · %d recompensas · %d missões",
    claimHintQ = "abra a aba MISSÕES",
    -- ====== EDITE O EMBED AQUI (textos em português) ======
    whWin = "Vitória", whLose = "Derrota", whEnd = "Fim da partida",
    whOverview = "Visão Geral",
    whStatus = "Status", whMode = "Modo", whMap = "Mapa",
    whAccLevel = "Nível da Conta Atual", whBpLevel = "Nível do Passe de Batalha Atual",
    whRewards = "Recompensas da Partida",
    whGold = "Ouro", whCrystals = "Cristais", whXP = "XP",
    whCurrency = "Moeda Atual",
    whState = "Estado Atual", whResult = "Resultado da Partida", whTime = "Tempo da Partida",
    whUnsure = "não confirmado",
    whStIdle = "PARADO", whStRec = "GRAVANDO", whStReplay = "REPRODUZINDO",
    whReturning = "Retornando ao lobby",
  },
  en = {
    title = "EYL " .. CONFIG.Version,
    statusIdle = "IDLE", statusRec = "RECORDING", statusReplay = "REPLAY",
    wave = "Wave", speedTitle = "SPEED",
    fastMode = "Fast Mode", autoReplace = "Auto Replace", autoClaim = "Auto Claim",
    webhookTitle = "WEBHOOK", save = "SAVE",
    rec = "●  RECORD  (F7)", stop = "■  STOP  (F8)",
    macrosTitle = "MACROS",
    footer = "F7 Record · F8 Stop · RightCtrl Hide",
    play = "PLAY", stopPlay = "STOP",
    loaded = "EYL " .. CONFIG.Version .. " loaded",
    fastOn = "Fast Mode ON", fastOff = "Fast Mode OFF",
    minimized = "Minimized — RightCtrl or the E button to show",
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
    placeSkip = "Server refused (skipped, retrying later): ",
    unknownTower = "Unknown towers ignored: record from the start",
    tooClose = "Tower %d is %.3f from tower %d — may fail on replay, record again with more space",
    overrideFail = "MapOverride refused — using re-roll",
    replayError = "Replay stopped after repeated errors (see console)",
    maxPlay = "%sh limit reached — replay stopped",
    claimOff = "Auto Claim: off",
    claimMatch = "Auto Claim: lobby only",
    claimWait = "Auto Claim: waiting...",
    claimNoGui = "Auto Claim: could not open the pass",
    claimNoTier = "Auto Claim: pass tier not read",
    claimNoPass = "Auto Claim: pass not identified",
    claimOk = "Auto Claim: tier %s · %d rewards · %d missions",
    claimHintQ = "open the QUESTS tab",
    -- ====== EDITE O EMBED AQUI (texts in English) ======
    whWin = "Victory", whLose = "Defeat", whEnd = "Match End",
    whOverview = "Tower Overview",
    whStatus = "Status", whMode = "Mode", whMap = "Map",
    whAccLevel = "Current Account Level", whBpLevel = "Current Battlepass Level",
    whRewards = "Match Rewards",
    whGold = "Gold", whCrystals = "Crystals", whXP = "XP",
    whCurrency = "Current Currency",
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
-- idioma do webhook (CONFIG.Embed.Language); vazio = segue a janela
local function WL(key)
  local code = CONFIG.Embed.Language
  local pack = (type(code) == "string" and code ~= "") and STRINGS[code] or nil
  if pack and pack[key] then return pack[key] end
  return Lang.t(key)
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
-- monta a linha "# AutoSkip=" a partir dos toggles gravados e do estado inicial conhecido
function Store.autoStr(events, initOn, lastWave)
  local first
  for _, ev in ipairs(events) do
    if ev.type == "AUTOSKIP" then first = (tostring(ev.data):sub(1, 1) == "1"); break end
  end
  local cur = initOn
  if cur == nil then
    if first == nil then cur = false else cur = not first end -- primeiro toggle desligou => estava ligado antes
  end
  lastWave = math.max(1, lastWave or 1)
  local toggles = {}
  for _, ev in ipairs(events) do
    if ev.type == "AUTOSKIP" then
      toggles[#toggles + 1] = { w = ev.wave or 0, on = tostring(ev.data):sub(1, 1) == "1" }
    end
  end
  local on, ti = {}, 1
  for w = 1, lastWave do
    while toggles[ti] and (toggles[ti].w or 0) <= w do cur = toggles[ti].on; ti += 1 end
    if cur then on[w] = true end
  end
  local all = true
  for w = 1, lastWave do if not on[w] then all = false; break end end
  if all then return "ALL" end
  local parts, a = {}, nil
  for w = 1, lastWave do
    if on[w] then
      if not a then a = w end
    elseif a then
      parts[#parts + 1] = (a == w - 1) and tostring(a) or (a .. "-" .. (w - 1))
      a = nil
    end
  end
  if a then parts[#parts + 1] = (a == lastWave) and tostring(a) or (a .. "-" .. lastWave) end
  if #parts == 0 then return "NONE" end
  return table.concat(parts, ",")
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
  lines[#lines + 1] = "# AutoSkip=" .. tostring(macro.autoStr or "NONE")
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
        elseif lk == "autoskip" then m.autoStr = v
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
        local wv, tm = tonumber(wave) or 0, tonumber(time) or 0
        -- a wave 0 só dura ~15s: tempo maior que isso é erro de gravação antiga (contado desde que o script abriu)
        if wv == 0 and tm > 14 then
          tm = 13.5
          m.clamped = (m.clamped or 0) + 1
        end
        m.events[#m.events + 1] = {
          wave = wv, t = tm, type = typ, data = data,
          mult = tonumber(data:match(",([%d%.]+)$")) or 1,
        }
      end
    end
  end
  -- linha "# AutoSkip=" -> tabela de waves ligadas
  if m.autoStr then
    local v = trim(m.autoStr)
    if v:upper() == "ALL" then
      m.autoAll = true
    elseif v:upper() ~= "NONE" and v ~= "" then
      m.autoOn = {}
      for r in v:gmatch("[^,]+") do
        local rr = trim(r)
        local a, b = rr:match("^(%d+)%s*-%s*(%d+)$")
        if not a then a = rr:match("^(%d+)$"); b = a end
        if a then
          for w = tonumber(a), tonumber(b) do m.autoOn[w] = true end
        end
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
--  FAST MODE (só reduz gráficos; tudo é restaurado ao desligar)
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
  Fast.connection = Workspace.DescendantAdded:Connect(function(d)
    if Fast.enabled and Fast.token == token then
      local q = Fast.queue
      q[#q + 1] = d
    end
  end)
  task.spawn(function()
    for _, root in ipairs({ Lighting, Workspace }) do
      local list = root:GetDescendants()
      local q = Fast.queue
      for i = 1, #list do
        q[#q + 1] = list[i]
        if i % 5000 == 0 then task.wait() end
      end
    end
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
-- "at" = momento real em que a wave começou (ex.: quando o estado virou Running)
function Wave.set(n, at)
  if type(n) ~= "number" then return end
  n = math.floor(n)
  if n == Wave.current then return end
  Wave.current = n
  Wave.startClock = at or os.clock()
  local alive, total = 0, 0
  for _, tw in ipairs(Reg.order) do
    if not tw.sold then
      total += 1
      if tw.alive then alive += 1 end
    end
  end
  log(string.format("wave %d | dinheiro %s | vidas %s | torres vivas %d/%d",
    n, Cash.last and fmtNum(Cash.last) or "N/A", Match.lives ~= nil and tostring(Match.lives) or "N/A", alive, total))
  Wave.bind:Fire(n)
end
-- o texto da GUI só é confiável com sinal real do servidor: WSC visto OU estado "Running".
-- Sem nenhum WSC visto, só avança se a wave atual já durou ≥ 8s (a wave 0 dura ~15s).
function Wave.poll()
  if not (Match.live() or Match.state == "Running") then return end
  local lbl = pgFind("Interface.GameInfoBar.Default.Wave.WaveText")
  local n = lbl and tonumber(tostring(lbl.Text):match("(%d+)"))
  if not n then return end
  local never = (Wave.lastWSC or 0) <= 0
  if Wave.current < 0 then
    Wave.set(n)
  elseif never then
    if n > Wave.current and (os.clock() - Wave.startClock) >= 8 then Wave.set(n) end
  elseif n > Wave.current or (os.clock() - Wave.lastWSC) > 100 then
    Wave.set(n)
  end
end
function Wave.sync()
  if os.clock() - (Wave.lastSync or 0) < 4 then return end
  Wave.lastSync = os.clock()
  pcall(Wave.poll)
end
Match.state, Match.map, Match.mode, Match.lives, Match.vote = nil, nil, nil, nil, nil
Match.ended, Match.endData, Match.assumed = false, nil, false
Match.watchToken = 0
Match.runningAt = nil
function Match.live()
  return Match.assumed or ((Wave.lastWSC or 0) > 0 and Wave.current >= 1)
end
function Match.started()
  return Match.live() or Match.state == "Running"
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
        Match.ended = true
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
-- ============================================================
--  CASH (dinheiro da partida) — lido do remote UpdateCash(n)
-- ============================================================
function Cash.onUpdate(v)
  if type(v) ~= "number" then return end
  if not Cash.seen then
    Cash.seen = true
    log("dinheiro: UpdateCash recebido = " .. tostring(v))
  end
  local prev = Cash.last
  Cash.last = v
  if prev and v > prev then
    Cash.seq += 1
    Cash.bind:Fire(v)
  end
end
function Cash.peek() return Cash.last end
function Cash.waitRise(maxT)
  return waitEvent(Cash.bind, maxT)
end
function Cash.pause(maxT)
  local mark = Cash.mark
  task.wait(CONFIG.CashRetryMin)
  if UNLOADED or Match.ended then return end
  if Cash.last == nil then
    task.wait(math.max(0, math.min(maxT, 0.6) - CONFIG.CashRetryMin))
    return
  end
  if Cash.seq ~= mark then return end
  Cash.waitRise(math.max(0.05, maxT - CONFIG.CashRetryMin))
end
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
    tw.deaths = (tw.deaths or 0) + 1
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
    if st == "Running" then
      -- a contagem da wave 0 começa aqui; nem sempre o servidor manda o sinal da wave 0
      Match.runningAt = os.clock()
      if Wave.current < 0 then Wave.set(0, Match.runningAt) end
    end
    if st == "EndScreen" then
      Match.ended = true
      Match.endData = type(data) == "table" and data or nil
      if Match.endData then log("macro flag:", dump(Match.endData.PlayerNameToMacroFlaggedMap)) end
    end
  end)
  Net.on("GameMapChanged", function(info) if type(info) == "table" and info.MapName then Match.map = info.MapName end end)
  Net.on("DifficultyChanged", function(d) if type(d) == "string" then Match.mode = d end end)
  Net.on("LivesChanged", function(_, b) if type(b) == "number" then Match.lives = b end end)
  Net.on("SpeedMultiplierChanged", function(m) if type(m) == "number" then Speed.mult = m end end)
  Net.on("MapVoteStateUpdate", function(st) if type(st) == "table" then Match.vote = st end end)
  Net.on("UpdateCash", Cash.onUpdate)
  Net.on("TowerSpawnTimersChanged", onSpawnTimers)
  Net.on("TowerUpgradeQueueUpdated", onUpgradeQueue)
  Net.on("TowerAliveStateChanged", onAlive)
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
-- AUTO SKIP: o script NÃO liga nem desliga por conta própria na gravação.
-- Ele só LEMBRA o último estado visto (seu clique, ou comando do replay) em Cfg "autoskip".
-- Na replay, o estado vem da linha "# AutoSkip=" do macro (enforce por wave no Replayer).
AutoSkip.last = nil
function AutoSkip.remember(on)
  on = (on == true)
  if AutoSkip.last ~= on then
    log("AutoSkip (estado conhecido): " .. (on and "ligado" or "desligado"))
  end
  AutoSkip.last = on
  Cfg.set("autoskip", on and "on" or "off")
end
function AutoSkip.set(on)
  if not IN_MATCH then return false end
  on = (on == true)
  local ok = Net.fire("RequestUpdateSetting", "AutoSkip", on)
  if ok then AutoSkip.remember(on) end
  return ok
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
  if macro.autoAll then return true end
  if type(macro.autoOn) == "table" then
    for _ in pairs(macro.autoOn) do return true end
  end
  for _, ev in ipairs(macro.events or {}) do
    if ev.type == "AUTOSKIP" and tostring(ev.data):sub(1, 1) == "1" then return true end
  end
  return false
end
-- ============================================================
--  NÍVEIS (conta e passe) — o tier do passe SÓ é aceito com o passe aberto
--  (fechado, a GUI mostra valores velhos; seu teste: 4 fechado vs 2 aberto)
-- ============================================================
local function validLevel(n) return n and n >= 1 and n <= 500 and n or nil end
function Levels.readAccount()
  local o = pgFind("GUI.PlayHUD.XPBar.LevelBox.LevelStack.LevelValue")
  if not (o and o:IsA("TextLabel")) then return nil end
  return validLevel(tonumber(o.Text:match("^%s*(%d+)%s*$")))
end
function Levels.readPass()
  local bp = pgFind("GUI.BattlePass")
  if not (bp and isVisible(bp)) then return nil end -- fechado = leitura não confiável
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
    log(string.format("passe lido (aberto): atual=%q próximo=%q xp=%q -> %s",
      tostring(cur), tostring(nxt), tostring(xp), ok and tostring(lv) or "recusado"))
  end
  return ok and lv or nil
end
-- leitura estável: mesmo valor duas vezes seguidas (a GUI demora para atualizar ao abrir)
function Levels.readPassStable(maxT)
  local t0, lastV, lastAt = os.clock(), nil, nil
  while os.clock() - t0 < (maxT or 6) do
    local v = Levels.readPass()
    if v then
      if v == lastV and os.clock() - lastAt >= 0.5 then return v end
      if v ~= lastV then lastV, lastAt = v, os.clock() end
    end
    task.wait(0.25)
  end
  return nil
end
function Levels.update()
  if IN_LOBBY then
    local acc = Levels.readAccount()
    local bp = Levels.readPass() -- nil com o passe fechado (correto: não atualiza com valor velho)
    if acc and tostring(acc) ~= Cfg.get("acc_level", "") then
      Cfg.set("acc_level", acc)
      log("nível de conta: " .. acc)
    end
    if bp then
      if Levels.cand ~= bp then
        Levels.cand, Levels.candAt = bp, os.clock()
      elseif os.clock() - Levels.candAt >= 3 then
        Levels.passReady = true
        local changed = tostring(bp) ~= Cfg.get("bp_lv", "")
        if changed or os.clock() - (Levels.stampAt or -math.huge) > 120 then
          Levels.stampAt = os.clock()
          Cfg.set("bp_lv", bp)
          Cfg.set("bp_at", os.time())
          if changed then log("nível do passe: " .. bp) end
        end
      end
    else
      Levels.cand = nil
    end
  end
  local at = tonumber(Cfg.get("bp_at", ""))
  local fresh = at and (os.time() - at) <= CONFIG.PassMaxAge
  return validLevel(tonumber(Cfg.get("acc_level", ""))),
    fresh and validLevel(tonumber(Cfg.get("bp_lv", ""))) or nil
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
--  MOEDA ATUAL (Gold/Crystals da conta) — lida no LOBBY dos caminhos em CONFIG.Currency
--  e guardada no config. No embed: valor do lobby + o que a partida rendeu.
--  Caminhos vazios = N/A (o script não adivinha nomes da GUI).
-- ============================================================
function Currency.parse(text)
  local s = tostring(text or ""):gsub(",", "")
  local num, suf = s:match("([%d%.]+)%s*([KkMmBb]?)")
  local n = tonumber(num)
  if not n then return nil end
  suf = (suf or ""):upper()
  if suf == "K" then n = n * 1e3 elseif suf == "M" then n = n * 1e6 elseif suf == "B" then n = n * 1e9 end
  return math.floor(n + 0.5)
end
function Currency.read(path)
  if type(path) ~= "string" or path == "" then return nil end
  local o = pgFind(path)
  if not (o and (o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox"))) then return nil end
  return Currency.parse(o.Text)
end
function Currency.update()
  if not IN_LOBBY then return end
  local g, c = Currency.read(CONFIG.Currency.Gold), Currency.read(CONFIG.Currency.Crystals)
  if g and tostring(g) ~= Cfg.get("cur_gold", "") then Cfg.set("cur_gold", g) end
  if c and tostring(c) ~= Cfg.get("cur_crystals", "") then Cfg.set("cur_crystals", c) end
end
function Currency.total(gainGold, gainCrystals)
  local g, c = tonumber(Cfg.get("cur_gold", "")), tonumber(Cfg.get("cur_crystals", ""))
  return g and (g + (tonumber(gainGold) or 0)) or nil, c and (c + (tonumber(gainCrystals) or 0)) or nil
end
-- ============================================================
--  AUTO CLAIM — abre o passe e as missões sozinho, lê o tier e coleta
--  Recompensa: ClientRequestTierClaim:InvokeServer(idDoPasse, tier) -> true
--  Missão:     ClientClaimBattlePassQuestRequest:FireServer(idDaMissão)
-- ============================================================
local AC = CONFIG.AutoClaim
Claim.enabled, Claim.busy = false, false
Claim.rewards, Claim.missions = 0, 0
Claim.tierTry, Claim.questTry = {}, {}
Claim.status, Claim.hint = { "claimWait", n = 1 }, nil
Claim.scanAt, Claim.lastFull = -math.huge, -math.huge
local function claimGap() return 1.2 + math.random() end
local function claimHalt() return UNLOADED or not Claim.enabled end
local function digits(s) return tostring(s or ""):match("%d+") end
function Claim.setStatus(key, ...) Claim.status = table.pack(key, ...) end
function Claim.idleStatus()
  if not IN_LOBBY then Claim.setStatus("claimMatch")
  elseif not Claim.enabled then Claim.setStatus("claimOff")
  else Claim.setStatus("claimWait") end
end
function Claim.statusText()
  local s = Claim.status
  local txt = string.format(Lang.t(s[1]), table.unpack(s, 2, s.n))
  if Claim.hint and IN_LOBBY and Claim.enabled then txt = txt .. " · " .. Lang.t(Claim.hint) end
  return txt
end
-- clica um botão do JOGO via firesignal (MouseButton1Click; se não surtir efeito, Activated)
function Claim.click(path, expect)
  local btn = pgFind(path)
  if not btn then return false end
  if firesignal then
    pcall(firesignal, btn.MouseButton1Click)
    local t0 = os.clock()
    while os.clock() - t0 < 1.5 do
      if expect() then return true end
      task.wait(0.1)
    end
    pcall(firesignal, btn.Activated)
    t0 = os.clock()
    while os.clock() - t0 < 1.5 do
      if expect() then return true end
      task.wait(0.1)
    end
  end
  return false
end
function Claim.passVisible()
  local bp = pgFind("GUI.BattlePass")
  return bp ~= nil and isVisible(bp)
end
function Claim.openPass()
  if Claim.passVisible() then return true end
  local ok = Claim.click("GUI.V2ButtonHolder.BattlePassButton", Claim.passVisible)
  if not ok then log("claim: não consegui abrir o passe pelo botão") end
  return ok
end
function Claim.closePass()
  if not Claim.passVisible() then return true end
  return Claim.click("GUI.BattlePass.Close", function() return not Claim.passVisible() end)
end
function Claim.questsVisible()
  local q = pgFind("GUI.BattlePass.BattlePassDetails.Quests")
  return q ~= nil and isVisible(q)
end
function Claim.openQuests()
  if Claim.questsVisible() then return true end
  return Claim.click("GUI.BattlePass.BattlePassDetails.QuestsButton", Claim.questsVisible)
end
function Claim.closeQuests()
  if not Claim.questsVisible() then return true end
  return Claim.click("GUI.BattlePass.BattlePassDetails.Quests.Close", function() return not Claim.questsVisible() end)
end
function Claim.passTable()
  if Claim.passes then return Claim.passes end
  if not getgc or os.clock() - Claim.scanAt < 120 then return nil end
  Claim.scanAt = os.clock()
  local ok, res = pcall(function()
    local seen = 0
    for _, t in ipairs(getgc(true)) do
      seen += 1
      if seen % 5000 == 0 then task.wait(); if UNLOADED then return nil end end
      if type(t) == "table" then
        local n, hit = 0, 0
        for k, v in next, t do
          n += 1
          if n > 40 then break end
          if type(k) == "string" and type(v) == "table"
            and rawget(v, "Tiers") ~= nil and rawget(v, "EndUnix") ~= nil then
            hit += 1
          end
        end
        if hit >= 3 then return t end
      end
    end
  end)
  Claim.passes = ok and res or nil
  return Claim.passes
end
function Claim.detectPass(sf)
  if AC.PassId ~= "" then return AC.PassId end
  local passes = Claim.passTable()
  if not passes then return nil end
  local now = os.time()
  local best, bestScore, active, activeId = nil, 0, 0, nil
  for id, p in next, passes do
    if type(id) == "string" and type(p) == "table" and type(p.Tiers) == "table" then
      local score = 0
      for i = 1, 4 do
        local f = sf:FindFirstChild(tostring(i))
        local ic = f and f:FindFirstChild("Icon")
        local t = p.Tiers[i]
        local a = ic and digits(ic.Image)
        if a and type(t) == "table" and a == digits(t.Image) then score += 1 end
      end
      if score > bestScore then best, bestScore = id, score end
      if type(p.EndUnix) == "number" and p.EndUnix > now and (tonumber(p.StartUnix) or 0) <= now then
        active += 1
        activeId = id
      end
    end
  end
  if bestScore >= 3 then return best end
  if active == 1 then return activeId end
  return nil
end
-- tiers 1..cur-1: tenta coletar direto pelo remote (o "check" não existe mais na GUI);
-- cada tier é tentado no máximo 2 vezes por sessão (o servidor responde true só quando coleta)
function Claim.doRewards(cur, sf)
  local id = Claim.passId or Claim.detectPass(sf)
  if not id then Claim.setStatus("claimNoPass"); return false end
  Claim.passId = id
  for tier = 1, cur - 1 do
    if claimHalt() then return true end
    if (Claim.tierTry[tier] or 0) < 2 then
      Claim.tierTry[tier] = (Claim.tierTry[tier] or 0) + 1
      local ok, res = Net.invoke("ClientRequestTierClaim", id, tier)
      if ok and res == true then
        Claim.tierTry[tier] = 99
        Claim.rewards += 1
        log("claim recompensa", id, tier, "ok")
      end
      task.wait(claimGap())
    end
  end
  return true
end
function Claim.doMissions()
  local fr = pgFind("GUI.BattlePass.BattlePassDetails.Quests.Frame")
  local seen = 0
  if fr then
    for _, c in ipairs(fr:GetChildren()) do
      if claimHalt() then return end
      local btn = c:FindFirstChild("claim")
      local qid = btn and btn:GetAttribute("QuestId")
      if qid then
        seen += 1
        if btn.Visible then
          local t = Claim.questTry[qid]
          if not t or (t.n < 3 and os.clock() - t.at > 20) then
            Claim.questTry[qid] = { n = (t and t.n or 0) + 1, at = os.clock() }
            if Net.fire("ClientClaimBattlePassQuestRequest", qid) and not t then Claim.missions += 1 end
            log("claim missão", qid)
            task.wait(claimGap())
          end
        else
          Claim.questTry[qid] = nil
        end
      end
    end
  end
  Claim.hint = (seen == 0) and "claimHintQ" or nil
end
function Claim.scan()
  local openedByUs = false
  if not Claim.passVisible() then
    if not Claim.openPass() then Claim.setStatus("claimNoGui"); return end
    openedByUs = true
  end
  local cur = Levels.readPassStable(6)
  if cur then
    Levels.passReady = true
    if tostring(cur) ~= Cfg.get("bp_lv", "") then log("nível do passe: " .. cur) end
    Cfg.set("bp_lv", cur)
    Cfg.set("bp_at", os.time())
  end
  local sf = pgFind("GUI.BattlePass.BattlePassDetails.tiers.ScrollingFrame")
  if sf then
    for _ = 1, 16 do
      if sf:FindFirstChild("2") or sf:FindFirstChild("4") then break end
      task.wait(0.25) -- espera os tiers serem criados ao abrir
    end
  end
  if not (cur and sf) then
    Claim.setStatus("claimNoTier")
    if openedByUs then Claim.closePass() end
    return
  end
  Claim.setStatus("claimOk", cur, Claim.rewards, Claim.missions)
  if AC.Rewards then Claim.doRewards(cur, sf) end
  if AC.Missions then
    Claim.openQuests()
    Claim.doMissions()
    Claim.closeQuests()
  end
  Claim.setStatus("claimOk", cur, Claim.rewards, Claim.missions)
  if openedByUs then Claim.closePass() end
end
function Claim.tick()
  if not IN_LOBBY or Claim.busy then return end
  if not Claim.enabled then Claim.setStatus("claimOff"); return end
  -- com o passe fechado, abre sozinho no máximo a cada OpenEvery segundos
  if not Claim.passVisible() and os.clock() - Claim.lastFull < AC.OpenEvery then return end
  Claim.lastFull = os.clock()
  Claim.busy = true
  local ok, err = pcall(Claim.scan)
  Claim.busy = false
  if not ok then wlog("claim: " .. tostring(err)) end
end
-- ============================================================
--  WEBHOOK (Vitória / Derrota / Fim da partida — sem embed de início)
-- ============================================================
Webhook.resultSent, Webhook.startedAt = false, 0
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
-- EDITE O EMBED AQUI: linhas do campo "Visão Geral / Tower Overview" (ordem e conteúdo)
local function whOverview(macro, accLevel, bpLevel)
  local L, sep = WL, "┃ "
  local statusTxt = Recorder.active and L("whStRec") or (Replayer.active and L("whStReplay") or L("whStIdle"))
  return table.concat({
    sep .. L("whStatus") .. ": " .. statusTxt,
    sep .. L("whMode") .. ": " .. whValue(Match.mode or macro.mode),
    sep .. L("whMap") .. ": " .. whValue(Match.map or macro.map),
    sep .. L("whAccLevel") .. ": " .. (accLevel and tostring(accLevel) or "N/A"),
    sep .. L("whBpLevel") .. ": " .. (bpLevel and tostring(bpLevel) or "N/A"),
  }, "\n")
end
-- só marca o início da partida (o tempo do webhook final conta a partir daqui); NÃO envia nada
function Webhook.markStart()
  Webhook.resultSent, Webhook.startedAt = false, os.clock()
end
function Webhook.finish(macro, result, sure)
  if Webhook.resultSent then return end
  Webhook.resultSent = true
  if (Webhook.startedAt or 0) == 0 then Webhook.startedAt = os.clock() end
  Match.fillFromGui()
  local L, me, uid = WL, LocalPlayer.Name, LocalPlayer.UserId
  local d = Match.endData
  local function mine(m)
    if type(m) ~= "table" then return nil end
    local x = m[me]
    if x == nil then x = m[uid] end
    if x == nil then x = m[tostring(uid)] end
    return x
  end
  if type(d) == "table" then
    if type(d.Victory) == "boolean" then
      result, sure = (d.Victory and "victory" or "defeat"), true
    end
    if mine(d.PlayerNameToCrystalsMap) ~= nil then
      d.PlayerNameToBaseCrystalsMap = d.PlayerNameToCrystalsMap
    end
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
  local curGold, curCrystals = Currency.total(gold, crystals)
  local accLevel, bpLevel = Levels.update()
  local resultTxt = (result == "victory" and L("whWin")) or (result == "defeat" and L("whLose")) or L("whEnd")
  local resultLine = resultTxt .. (sure and "" or (" (" .. L("whUnsure") .. ")"))
  local secs = (d and type(d.TimeElapsed) == "number") and d.TimeElapsed or (os.clock() - Webhook.startedAt)
  secs = math.max(0, math.floor(secs))
  local timeTxt = string.format("%dm %ds", math.floor(secs / 60), secs % 60)
  local rewards = string.format("%s: %s | %s: %s | %s: %s",
    L("whGold"), fmtNum(gold), L("whCrystals"), fmtNum(crystals), L("whXP"), fmtNum(xp))
  local currency = string.format("%s: %s | %s: %s", L("whGold"), fmtNum(curGold), L("whCrystals"), fmtNum(curCrystals))
  local C = CONFIG.Embed.Colors
  local color = C.neutral
  if result == "victory" then color = C.win elseif result == "defeat" then color = C.lose end
  local fields = {}
  addField(fields, "overview", L("whOverview"), whOverview(macro, accLevel, bpLevel))
  addField(fields, "rewards", L("whRewards"), rewards)
  addField(fields, "currency", L("whCurrency"), currency)
  addField(fields, "state", L("whState"), L("whReturning"))
  addField(fields, "result", L("whResult"), resultLine)
  addField(fields, "time", L("whTime"), timeTxt)
  Webhook.post(buildEmbed(resultTxt, color, fields))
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
--  RECORDER (espiona remotes via __namecall; o espião fica SEMPRE ativo
--  para lembrar o estado do AutoSkip, mas só grava com F7)
-- ============================================================
Recorder.active, Recorder.events, Recorder.handlers = false, {}, {}
local function fmtMult() return string.format("%.2f", Speed.mult or 1) end
function Recorder.add(typ, data)
  local w = math.max(Wave.current, 0)
  -- antes de qualquer sinal de wave, a referência é o momento em que a partida virou Running
  local ref = Wave.startClock
  if Wave.current < 0 and Match.runningAt then ref = Match.runningAt end
  local t = os.clock() - ref
  if w == 0 and t > 14 then
    log(string.format("evento %s na wave 0 com t=%.1fs (além da contagem) — ajustado para 13.5s", typ, t))
    t = 13.5
  end
  local ev = { wave = w, t = t, type = typ, data = data or "" }
  Recorder.events[#Recorder.events + 1] = ev
  return ev
end
