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
  Torres coladas: CONFIG.Offsets.MinSpacing (aviso na gravação E antes do replay)
  Snapper (gravação): CONFIG.Snapper (corrige/bloqueia torre colada antes de ir ao servidor)
  Torre recusada na gravação: CONFIG.RecordPlaceWait
  Upgrade travado no replay: CONFIG.UpgradeStuckSkip (0 = nunca pula)
  Regra dos caminhos do jogo (nível 3 num caminho limita o outro a 2): CONFIG.PathRule
  Botão LOG (cabeçalho da janela): copia o console do EYL para a área de transferência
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
-- buffer das últimas linhas do console do EYL (botão LOG copia isto)
local LOGBUF, LOGMAX = {}, 600
local function logPush(prefix, ...)
  local n = select("#", ...)
  local parts = {}
  for i = 1, n do parts[i] = tostring((select(i, ...))) end
  local line = os.date("%H:%M:%S") .. " " .. prefix .. table.concat(parts, " ")
  if #line > 500 then line = line:sub(1, 500) end
  LOGBUF[#LOGBUF + 1] = line
  if #LOGBUF > LOGMAX then table.remove(LOGBUF, 1) end
end
local function log(...)
  logPush("[EYL] ", ...)
  if DEBUG then print("[EYL]", ...) end
end
local function wlog(...)
  logPush("[EYL][aviso] ", ...)
  if DEBUG then warn("[EYL]", ...) end
end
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
  LogFile = "TDXMacros/log.txt",
  ReplaceDelay = 3.5,
  ReplaceRetry = 0.5,
  ReviveWait = 25,
  RebuildWait = 45,
  ReviveTowers = {},
  RebuildTowers = {},
  PlaceConfirmWait = 4,
  UpgradeConfirmWait = 1.6,    -- 1ª espera pela confirmação do upgrade (evento do servidor com os níveis)
  UpgradeConfirmMax = 6,       -- a espera cresce a cada tentativa sem resposta (1.6s, 2.4s, 3.6s...) até este teto
  InvokeTimeout = 10,
  PlaceMaxWait = math.huge,    -- infinito: espera o dinheiro até a partida acabar
  UpgradeMaxWait = math.huge,  -- infinito
  -- REGRA DO JOGO (informada pelo operador): com nível 3 (LockAt) num caminho, o caminho
  -- oposto só pode ir até o nível 2 (OtherMax). Passo do macro que viola isso é pulado com aviso.
  PathRule = { LockAt = 3, OtherMax = 2 },
  -- REPLAY: upgrade que não confirma. 0 = NUNCA pula (espera para sempre).
  -- Ex.: 90 = pula o nível depois de 90s sem confirmação COM dinheiro acima de PlaceRichCash
  -- (use só depois de confirmar que o upgrade foi recusado pelo jogo, ex.: caminho travado).
  UpgradeStuckSkip = 0,
  -- GRAVAÇÃO: torre sem ID do servidor depois disso (segundos) = servidor recusou; ela sai do macro
  RecordPlaceWait = 6,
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
    Max = 0.02,                -- tempo: ±0.02s. Posição: deslocamento TOTAL (X e Z juntos) de no máximo 0.02
    MinDiff = 0.01,
    Keep = 3,
    Time = true,
    Position = true,
    File = "TDXMacros/offsets.txt",
    -- torre colocada a menos que isso de outra = aviso (na GRAVAÇÃO e antes do REPLAY).
    -- 3.06 = distância mínima do jogo (~3.0) + folga dos offsets. É uma estimativa
    -- (o jogo já aceitou 3.015 numa gravação). 0 = desliga o aviso (e o Snapper).
    MinSpacing = 3.06,
  },
  -- SNAPPER (só na GRAVAÇÃO): quando você coloca uma torre perto demais de outra, o script corrige
  -- a posição ANTES de o pedido chegar ao servidor (a torre nasce no ponto válido mais próximo
  -- do clique e o macro grava esse ponto). Se não houver ponto válido a até MaxShift studs,
  -- o pedido é BLOQUEADO (não gasta dinheiro, não entra no macro) e aparece um aviso.
  Snapper = {
    Enabled = true,
    MaxShift = 1.5,            -- deslocamento máximo (studs) em relação ao ponto clicado
    Extra = 0.01,              -- folga somada a Offsets.MinSpacing (distância alvo = MinSpacing + Extra)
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
  IgnoredFiles = { "config.txt", "webhook.txt", "proxy.txt", "lang.txt", "offsets.txt", "log.txt" },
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
    snapBlocked = "Torre muito perto da torre %d — mova o mouse (pedido bloqueado)",
    spacingPairs = "%d par(es) de torres muito próximos neste macro — podem ser recusados (veja o console)",
    placeRefused = "Torre %d RECUSADA pelo servidor — não entra no macro",
    upUnconfirmed = "Upgrade ainda sem confirmação: torre %d caminho %d — pode ter sido recusado",
    upSkip = "Upgrade pulado (sem confirmação): torre %d caminho %d",
    ruleSkip = "Upgrade impossível (regra do jogo): torre %d caminho %d — pulado",
    logCopied = "Log copiado (%d linhas)",
    logSaved = "Sem área de transferência: log salvo em TDXMacros/log.txt",
    logFail = "Não consegui copiar nem salvar o log",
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
    snapBlocked = "Tower too close to tower %d — move the mouse (request blocked)",
    spacingPairs = "%d pair(s) of towers too close in this macro — may be refused (see console)",
    placeRefused = "Tower %d REFUSED by the server — not added to the macro",
    upUnconfirmed = "Upgrade still unconfirmed: tower %d path %d — it may have been refused",
    upSkip = "Upgrade skipped (not confirmed): tower %d path %d",
    ruleSkip = "Upgrade impossible (game rule): tower %d path %d — skipped",
    logCopied = "Log copied (%d lines)",
    logSaved = "No clipboard: log saved to TDXMacros/log.txt",
    logFail = "Could not copy or save the log",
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
--  Toast.show SÓ coloca na fila (e escreve no console). Quem desenha é uma thread do EYL
--  (Toast.start). Motivo: o espião de remotes roda dentro de uma thread do jogo, que NÃO pode
--  criar/alterar GUI ("lacking capability Plugin") — isso abortava o registro de torres.
-- ============================================================
Toast.token = 0
Toast.queue = {}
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
function Toast.draw(msg, duration, fade)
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
function Toast.show(msg, duration, fade)
  log(msg)
  local q = Toast.queue
  q[#q + 1] = { msg = msg, duration = duration, fade = fade }
  if #q > 8 then table.remove(q, 1) end
end
function Toast.start()
  if Toast.running then return end
  Toast.running = true
  task.spawn(function()
    while not UNLOADED do
      local q = Toast.queue
      if #q > 0 then
        local it = q[#q] -- só o mais novo aparece (todos já foram para o console)
        Toast.queue = {}
        local ok, err = pcall(Toast.draw, it.msg, it.duration, it.fade)
        if not ok then wlog("toast: " .. tostring(err)) end
      end
      task.wait(0.1)
    end
  end)
end
-- ============================================================
--  FAST MODE (só reduz gráficos; tudo é restaurado ao desligar)
--  Os ANÉIS das torres ficam sempre visíveis: os Beams do "Ring" da prévia de colocação
--  e tudo dentro de "RangeCircleParts" (círculo de alcance) NÃO são tocados.
--  Os valores originais ficam numa tabela FORTE (nunca perde o registro). A cada 20s os objetos
--  que já foram destruídos saem da tabela, para a memória não crescer.
-- ============================================================
Fast.enabled, Fast.restoring, Fast.token = false, false, 0
Fast.originals = {}
Fast.queue = {}
local function noSeq() return NumberSequence.new(1) end
local function isRing(inst)
  local p = inst.Parent
  if p and p.Name == "Ring" then return true end
  local cur, guard = p, 0
  while cur and guard < 6 do
    if cur.Name == "RangeCircleParts" then return true end
    cur = cur.Parent
    guard += 1
  end
  return false
end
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
    if isRing(inst) then return end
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
-- tira da tabela os objetos que já saíram do jogo (Parent = nil); nada a restaurar neles
local function sweepOriginals(token)
  local keys = {}
  for inst in pairs(Fast.originals) do keys[#keys + 1] = inst end
  local removed = 0
  for i = 1, #keys do
    if not (Fast.enabled and Fast.token == token) then return end
    local inst = keys[i]
    local okP, par = pcall(function() return inst.Parent end)
    if okP and par == nil then
      Fast.originals[inst] = nil
      removed += 1
    end
    if i % 2000 == 0 then task.wait() end
  end
  if removed > 0 then log("Modo Leve: " .. removed .. " objeto(s) destruídos saíram do registro") end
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
        if not (Fast.enabled and Fast.token == token) then return end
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
  task.spawn(function()
    while Fast.enabled and Fast.token == token and not UNLOADED do
      task.wait(20)
      if not (Fast.enabled and Fast.token == token) then return end
      sweepOriginals(token)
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
  Fast.originals = {}
  pcall(function()
    if Fast.origQuality then settings().Rendering.QualityLevel = Fast.origQuality end
  end)
  Fast.origQuality = nil
  if not keepCfg then Cfg.set("fastmode", "off") end
  if not silent then Toast.show(Lang.t("fastOff"), 2); Gui.refresh(true) end
  local function restore(inst, prop, rec)
    return (pcall(function()
      if rec[3] and inst[prop] ~= rec[2] then return end -- o jogo já mexeu nisso: não sobrescreve
      inst[prop] = rec[1]
    end))
  end
  local n, failed = 0, {}
  for inst, props in pairs(orig) do
    for prop, rec in pairs(props) do
      if not restore(inst, prop, rec) then failed[#failed + 1] = { inst, prop, rec } end
    end
    n += 1
    if not noYield and n % 300 == 0 then task.wait() end
  end
  -- segunda tentativa só nos que falharam
  local fail = 0
  if #failed > 0 then
    if not noYield then task.wait(0.3) end
    for _, f in ipairs(failed) do
      if not restore(f[1], f[2], f[3]) then fail += 1 end
    end
  end
  Fast.restoring = false
  log(string.format("Modo Leve desligado: %d objeto(s) restaurados, %d falha(s)", n, fail))
end
-- ============================================================
--  NET (remotes) · REG (torres) · ACT (mutex) · WAVE · MATCH
-- ============================================================
Net.cache, Net.pendQ = {}, {}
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
-- níveis REAIS da torre: vêm do servidor em TowerUpgradeQueueUpdated (LevelReplicationData).
-- Devolve quantos níveis subiram em cada caminho. Cada nível novo entra em tw.seq (a receita que o
-- Auto Replace refaz), exceto durante uma reconstrução (aí a torre nova só volta a subir de nível).
function Reg.setLevels(tw, l1, l2)
  tw.seq = tw.seq or {}
  local old = tw.lv or { 0, 0 }
  local new = { l1, l2 }
  local d = { new[1] - old[1], new[2] - old[2] }
  for p = 1, 2 do
    if d[p] > 0 and not tw.replacing then
      for _ = 1, d[p] do tw.seq[#tw.seq + 1] = p end
    end
  end
  tw.lv = new
  return math.max(d[1], 0), math.max(d[2], 0)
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
-- TowerSpawnTimersChanged: lista de entradas {id, {...}}. O 1º ID NOVO que aparece é da torre
-- que acabou de ser pedida (fila de pedidos pendentes). Percorre TODAS as entradas do evento.
local function onSpawnTimers(a)
  if type(a) ~= "table" then return end
  for _, e in ipairs(a) do
    local id = type(e) == "table" and (e[1] or e.Hash) or e
    if type(id) == "number" and not Reg.known[id] then
      Reg.known[id] = true
      local p = Net.popPending()
      if p then
        local tw = Reg.byNum[p.n]
        if tw then
          if tw.id then Reg.byId[tw.id] = nil end
          tw.id, tw.idAt = id, os.clock()
          tw.lv = { 0, 0 } -- torre nova (ou recolocada): níveis começam do zero
          Reg.byId[id] = p.n
          log("torre " .. p.n .. " (" .. tostring(tw.name) .. ") id=" .. id)
        end
      end
    end
  end
end
-- TowerUpgradeQueueUpdated: lista de entradas {Hash, LevelReplicationData={nível caminho 1, nível caminho 2}, TotalCost}.
-- Uma entrada por torre/atualização; um pedido com vários níveis (ex.: Ctrl+E) chega como UMA entrada com o
-- nível final. Os níveis vêm do servidor, então a contagem nunca se perde.
local function onUpgradeQueue(a)
  if type(a) ~= "table" then return end
  for _, e in ipairs(a) do
    local id = type(e) == "table" and e.Hash
    if type(id) == "number" then
      local lv = e.LevelReplicationData
      local l1 = type(lv) == "table" and tonumber(lv[1]) or nil
      local l2 = type(lv) == "table" and tonumber(lv[2]) or nil
      local n = Reg.byId[id]
      local tw = n and Reg.byNum[n]
      local d1, d2 = 0, 0
      if tw and l1 and l2 then d1, d2 = Reg.setLevels(tw, l1, l2) end
      if tw and (d1 > 0 or d2 > 0) then
        log(string.format("nível confirmado pelo servidor: torre %d (%s) | caminho 1 = %d, caminho 2 = %d",
          n, tostring(tw.name), l1, l2))
      end
      Net.upBind:Fire(id)
      if d1 > 0 then Recorder.confirmUp(id, 1, d1) end
      if d2 > 0 then Recorder.confirmUp(id, 2, d2) end
    end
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
      -- a contagem da wave 0 começa aqui (o sinal "wave 0" pode chegar ANTES, ainda na votação:
      -- nesse caso o relógio da wave 0 é corrigido para o momento em que virou Running)
      Match.runningAt = os.clock()
      if Wave.current < 0 then
        Wave.set(0, Match.runningAt)
      elseif Wave.current == 0 then
        Wave.startClock = Match.runningAt
      end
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
-- >>> FIM DA PARTE 1/2 — a PARTE 2/2 (Recorder, Replayer, Auto Replace, GUI, init) continua daqui, no mesmo arquivo <<<
-- >>> INÍCIO DA PARTE 2/3 (cole logo depois da PARTE 1, no mesmo arquivo)
-- ============================================================
--  RECORDER (espiona remotes via __namecall; o espião fica SEMPRE ativo
--  para lembrar o estado do AutoSkip, mas só grava com F7)
-- ============================================================
Recorder.active, Recorder.events, Recorder.handlers = false, {}, {}
local function fmtMult() return string.format("%.2f", Speed.mult or 1) end
-- níveis por caminho (tw.seq = lista de caminhos, um item por nível confirmado)
local function seqCountIn(list, p)
  local c = 0
  for _, x in ipairs(list or {}) do if x == p then c += 1 end end
  return c
end
-- níveis REAIS (vindos do servidor em tw.lv)
local function lvText(tw)
  local lv = tw.lv or { 0, 0 }
  return string.format("caminho 1 = %d, caminho 2 = %d", lv[1] or 0, lv[2] or 0)
end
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
-- ============================================================
--  RECORDER · handlers & Snapper
-- ============================================================
-- torre mais próxima (plano X/Z) entre as que estão no registro
function Recorder.nearest(pos)
  local bestD, bestN
  for _, o in ipairs(Reg.order) do
    if not o.sold and o.pos then
      local dx, dz = pos.X - o.pos.X, pos.Z - o.pos.Z
      local d = math.sqrt(dx * dx + dz * dz)
      if not bestD or d < bestD then bestD, bestN = d, o.n end
    end
  end
  return bestD, bestN
end
-- valores do Snapper: espaçamento mínimo, distância-alvo e deslocamento máximo
function Recorder.snapCfg()
  local SNP = CONFIG.Snapper or {}
  local minSp = tonumber(CONFIG.Offsets.MinSpacing) or 3.06
  local extra = tonumber(SNP.Extra) or 0.01
  return minSp, minSp + extra, tonumber(SNP.MaxShift) or 1.5
end
-- calcula (sem logar nada) a posição corrigida para respeitar o espaçamento mínimo.
-- devolve: estado ("free" | "moved" | "blocked"), posição nova, distância à vizinha, nº da vizinha, deslocamento
function Recorder.solve(pos)
  local minSp, targetD, maxShift = Recorder.snapCfg()
  local origX, origZ = pos.X, pos.Z
  local curX, curZ = origX, origZ
  local nearestD, nearestN
  for _, o in ipairs(Reg.order) do
    if not o.sold and o.pos then
      local dx, dz = curX - o.pos.X, curZ - o.pos.Z
      local d = math.sqrt(dx * dx + dz * dz)
      if not nearestD or d < nearestD then
        nearestD, nearestN = d, o.n
      end
    end
  end
  if not nearestN or not nearestD or nearestD >= targetD then
    return "free", pos, nearestD, nearestN, 0
  end
  -- relaxamento iterativo em relação às vizinhas
  for pass = 1, 8 do
    local worstD, worstO
    for _, o in ipairs(Reg.order) do
      if not o.sold and o.pos then
        local dx, dz = curX - o.pos.X, curZ - o.pos.Z
        local d = math.sqrt(dx * dx + dz * dz)
        if d < targetD and (not worstD or d < worstD) then
          worstD, worstO = d, o
        end
      end
    end
    if not worstO then break end
    local dx, dz = curX - worstO.pos.X, curZ - worstO.pos.Z
    local d = math.sqrt(dx * dx + dz * dz)
    local dirX, dirZ
    if d > 1e-4 then
      dirX, dirZ = dx / d, dz / d
    else
      dirX, dirZ = 1, 0
    end
    curX = worstO.pos.X + dirX * targetD
    curZ = worstO.pos.Z + dirZ * targetD
  end
  local shiftX, shiftZ = curX - origX, curZ - origZ
  local totalShift = math.sqrt(shiftX * shiftX + shiftZ * shiftZ)
  local stillTooClose = false
  for _, o in ipairs(Reg.order) do
    if not o.sold and o.pos then
      local dx, dz = curX - o.pos.X, curZ - o.pos.Z
      local d = math.sqrt(dx * dx + dz * dz)
      if d < minSp - 1e-3 then
        stillTooClose = true
        break
      end
    end
  end
  if totalShift > maxShift or stillTooClose then
    return "blocked", nil, nearestD, nearestN, totalShift
  end
  return "moved", Vector3.new(curX, pos.Y, curZ), nearestD, nearestN, totalShift
end
-- Snapper (camada do clique): ajusta a posição enviada ao servidor para respeitar o espaçamento mínimo.
-- Se o empurrão passar de MaxShift ou não resolver, bloqueia a colocação.
function Recorder.snap(pos)
  local _, targetD, maxShift = Recorder.snapCfg()
  local st, newPos, nearestD, nearestN, totalShift = Recorder.solve(pos)
  if st == "free" then
    return false, pos
  end
  if st == "blocked" then
    log(string.format("Snapper: torre muito perto da torre %s (distância %.3f < %.3f, deslocamento %.3f > máx %.3f) — colocação BLOQUEADA",
      tostring(nearestN), nearestD, targetD, totalShift, maxShift))
    Toast.show(string.format(Lang.t("snapBlocked"), tonumber(nearestN) or 0), 4)
    return true, nil
  end
  log(string.format("Snapper: posição ajustada em %.3f studs (afastada da torre %s de %.3f para %.3f)",
    totalShift, tostring(nearestN), nearestD, targetD))
  return false, newPos
end
-- ------------------------------------------------------------
--  Snapper de PREVIEW: enquanto você move o preview da torre, empurra o cursor
--  (mousemoverel) para o preview não entrar no espaçamento mínimo de outra torre.
--  O preview é lido de Workspace.Game.RaycastIgnore.<Torre>.Ring (visto na sua sonda).
-- ------------------------------------------------------------
function Recorder.newPull()
  return { stall = 0, pausedUntil = 0, last = 0, lastShift = nil, lastLog = 0, seen = false, warned = false }
end
Recorder.pullState = Recorder.newPull()
-- posição (mundo) e nome do preview de colocação; nil se não houver
function Recorder.findPreview()
  local g = workspace:FindFirstChild("Game")
  local ri = g and g:FindFirstChild("RaycastIgnore")
  if not ri then return nil end
  for _, ch in ipairs(ri:GetChildren()) do
    if ch.Name ~= "RangeCircleParts" then
      local ring = ch:FindFirstChild("Ring")
      if ring then
        local p
        if ring:IsA("BasePart") then
          p = ring.Position
        else
          local holder = ring:IsA("Model") and ring or ch
          local ok, cf = pcall(function() return holder:GetPivot() end)
          if ok and cf then p = cf.Position end
        end
        if p then return p, ch.Name end
      end
    end
  end
  return nil
end
function Recorder.pullStep()
  local P = Recorder.pullState
  if not Recorder.active then return end
  local SNP = CONFIG.Snapper
  if not (SNP and SNP.Enabled and SNP.Pull ~= false) then return end
  if (tonumber(CONFIG.Offsets.MinSpacing) or 0) <= 0 then return end
  if not mousemoverel then return end
  local now = os.clock()
  if now < P.pausedUntil or now - P.last < 0.05 then return end
  P.last = now
  local pos, pname = Recorder.findPreview()
  if not pos then P.stall, P.lastShift = 0, nil; return end
  P.seen = true
  -- não mexe no mouse quando o jogador está fazendo outra coisa
  if UIS.MouseBehavior ~= Enum.MouseBehavior.Default then return end
  if UIS:GetFocusedTextBox() then return end
  if UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) or UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then return end
  local st, np, nd, nn, shift = Recorder.solve(pos)
  if st ~= "moved" then P.stall, P.lastShift = 0, nil; return end
  local cam = workspace.CurrentCamera
  if not cam then return end
  local a, aOn = cam:WorldToViewportPoint(pos)
  local b = cam:WorldToViewportPoint(Vector3.new(np.X, pos.Y, np.Z))
  if not aOn or a.Z <= 0 then return end
  local dx, dy = b.X - a.X, b.Y - a.Y
  local len = math.sqrt(dx * dx + dy * dy)
  if len < 1 then return end -- menos de 1 pixel: quem corrige é a camada do clique
  -- o empurrão anterior não adiantou? (preview parado ou jogador empurrando de volta)
  if P.lastShift and shift >= P.lastShift - 0.002 then
    P.stall += 1
    if P.stall >= 14 then
      P.stall, P.lastShift = 0, nil
      P.pausedUntil = now + 1.5
      log(string.format("Snapper (mouse): o preview (%s) não reagiu ao movimento do cursor — pausado por 1.5s", tostring(pname)))
      return
    end
  else
    P.stall = 0
  end
  P.lastShift = shift
  local k = 0.8
  if len * k > 40 then k = 40 / len end
  local mx, my = dx * k, dy * k
  mx = mx >= 0 and math.floor(mx + 0.5) or -math.floor(-mx + 0.5)
  my = my >= 0 and math.floor(my + 0.5) or -math.floor(-my + 0.5)
  if mx == 0 and my == 0 then
    if math.abs(dx) >= math.abs(dy) then mx = dx >= 0 and 1 or -1 else my = dy >= 0 and 1 or -1 end
  end
  pcall(mousemoverel, mx, my)
  if now - P.lastLog > 2 then
    P.lastLog = now
    log(string.format("Snapper (mouse): preview a %.3f da torre %s — puxando o cursor %d,%d px (faltam %.3f studs)",
      nd or 0, tostring(nn), mx, my, shift))
  end
end
Recorder.handlers.PlaceTower = function(_, name, pos, rot)
  if type(name) ~= "string" or typeof(pos) ~= "Vector3" then return end
  local now = os.clock()
  -- mesma torre, mesma posição, menos de 1.5s: o servidor só aceitaria uma; não vira torre nova
  local lp = Recorder.lastPlace
  if lp and lp.name == name and (lp.pos - pos).Magnitude < 0.01 and now - lp.at < 1.5 then
    log(string.format("PlaceTower repetido na mesma posição (%.3f, %.3f) após %.2fs — ignorado, não é torre nova", pos.X, pos.Z, now - lp.at))
    return
  end
  Recorder.lastPlace = { name = name, pos = pos, at = now }
  local n = Reg.nextNum
  Reg.nextNum = n + 1
  local ev = Recorder.add("PLACE", string.format("%d,%s,%.4f,%.4f,%.4f,%s,%s", n, name, pos.X, pos.Y, pos.Z, tostring(rot or 0), fmtMult()))
  ev.n, ev.tname = n, name
  -- aviso de espaçamento: fallback para quando o Snapper estiver desligado
  local minSp = tonumber(CONFIG.Offsets.MinSpacing) or 0
  if minSp > 0 then
    local bestD, bestN = Recorder.nearest(pos)
    if bestD and bestD < minSp then
      log(string.format("torre %d está a %.3f da torre %s — pode falhar no replay, regrave com mais espaço", n, bestD, tostring(bestN)))
      Toast.show(string.format(Lang.t("tooClose"), n, bestD, tonumber(bestN) or 0), 5)
    end
  end
  local tw = { n = n, name = name, pos = pos, rot = rot or 0, seq = {}, lv = { 0, 0 }, alive = true, deaths = 0 }
  Reg.add(tw)
  local entry = Net.pushPending(n)
  -- o ID da torre chega por TowerSpawnTimersChanged; sem ele depois de RecordPlaceWait = recusada
  local gen = Reg.gen
  task.delay(tonumber(CONFIG.RecordPlaceWait) or 6, function()
    if UNLOADED or not Recorder.active or Reg.gen ~= gen or tw.id or tw.refused then return end
    tw.refused = true
    Net.dropPending(entry)
    for i, o in ipairs(Reg.order) do
      if o == tw then table.remove(Reg.order, i); break end
    end
    if Reg.byNum[n] == tw then Reg.byNum[n] = nil end
    local d, near = Recorder.nearest(pos)
    if Match.ended then
      -- a partida já tinha acabado: não é recusa do servidor
      log(string.format("torre %d (%s): a partida acabou antes do ID chegar — fora do macro (não foi recusa comprovada)", n, name))
      return
    end
    ev.refused = true
    log(string.format("torre %d (%s) RECUSADA pelo servidor: sem ID em %ss | posição %.3f, %.3f | vizinha mais próxima: %s a %s",
      n, name, tostring(CONFIG.RecordPlaceWait), pos.X, pos.Z,
      near and ("torre " .. near) or "nenhuma", d and string.format("%.3f", d) or "-"))
    Toast.show(string.format(Lang.t("placeRefused"), n), 5)
  end)
end
-- soma dos níveis PEDIDOS no caminho p da torre n, até o evento "upto" (inclusive)
function Recorder.requested(n, p, upto)
  local total = 0
  for _, o in ipairs(Recorder.events) do
    if o.type == "UPGRADE" and o.tn == n and o.up and o.up[1] == p and not o.stale then
      total += o.up[2] or 0
    end
    if o == upto then break end
  end
  return total
end
Recorder.handlers.TowerUpgradeRequest = function(id, path, qty)
  local n = Reg.byId[id]
  if not n then
    Recorder.unknown += 1
    log("upgrade ignorado: torre desconhecida (id=" .. tostring(id) .. ") — não foi colocada durante a gravação")
    return
  end
  local p, q = tonumber(path) or 1, tonumber(qty) or 1
  local ev = Recorder.add("UPGRADE", string.format("%d,%d,%d,%s", n, p, q, fmtMult()))
  ev.up, ev.tn, ev.reqAt = { p, q }, n, os.clock()
  local queue = Recorder.upQ[id]
  if not queue then queue = {}; Recorder.upQ[id] = queue end
  -- um pedido novo no mesmo caminho encerra pedidos anteriores já (parcialmente) atendidos
  for i = #queue, 1, -1 do
    local o = queue[i]
    if o.up and o.up[1] == p and (o.got or 0) > 0 then table.remove(queue, i) end
  end
  queue[#queue + 1] = ev
  local tw = Reg.byNum[n]
  if tw then
    local cash = Cash.peek()
    log(string.format("UPGRADE gravado: torre %d (%s) | caminho %d | +%d | níveis confirmados até agora: %s%s",
      n, tostring(tw.name), p, q, lvText(tw), cash and (" | dinheiro: " .. fmtNum(cash)) or ""))
    local gen = Reg.gen
    task.delay(5, function()
      if UNLOADED or not Recorder.active or Reg.gen ~= gen or (ev.got or 0) >= q then return end
      local want = Recorder.requested(n, p, ev)
      local have = tw.lv and tw.lv[p] or 0
      if have >= want then return end -- os níveis chegaram (confirmação creditada a outro pedido)
      local c = Cash.peek()
      log(string.format("UPGRADE sem confirmação: torre %d (%s) caminho %d | pedido até aqui: %d | nível confirmado: %d | %s | dinheiro %s — sai do macro se o servidor realmente recusou",
        n, tostring(tw.name), p, want, have, lvText(tw), c and fmtNum(c) or "N/A"))
      Toast.show(string.format(Lang.t("upUnconfirmed"), n, p), 5)
    end)
  end
end
Recorder.handlers.SellTower = function(id)
  local n = Reg.byId[id]
  if not n then
    Recorder.unknown += 1
    log("venda ignorada: torre desconhecida (id=" .. tostring(id) .. ") — não foi colocada durante a gravação")
    return
  end
  Recorder.add("SELL", string.format("%d,%s", n, fmtMult()))
  local tw = Reg.byNum[n]
  if tw then
    tw.sold = true
    log(string.format("VENDA gravada: torre %d (%s) | %s", n, tostring(tw.name), lvText(tw)))
  else
    log("VENDA gravada: torre " .. n)
  end
end
Recorder.handlers.ChangeQueryType = function(id, idx)
  local n = Reg.byId[id]
  if not n then
    Recorder.unknown += 1
    log("alvo ignorado: torre desconhecida (id=" .. tostring(id) .. ")")
    return
  end
  Recorder.add("TARGET", string.format("%d,%d,%s", n, tonumber(idx) or 0, fmtMult()))
  local tw = Reg.byNum[n]
  if tw then tw.target = tonumber(idx) or 0 end
  log(string.format("alvo gravado: torre %d -> %d", n, tonumber(idx) or 0))
end
Recorder.handlers.TowerUseAbilityRequest = function(id, idx, ...)
  local n = Reg.byId[id]
  if not n then
    Recorder.unknown += 1
    log("habilidade ignorada: torre desconhecida (id=" .. tostring(id) .. ")")
    return
  end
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
Recorder.handlers.SkipWaveVoteCast = function(v)
  if v ~= true then return end
  if Recorder.skipOn then return end
  local w = math.max(Wave.current, 0)
  if Recorder.skipWaves[w] then return end
  Recorder.skipWaves[w] = true
  Recorder.add("SKIP", string.format("1,%s", fmtMult()))
  log("skip manual gravado: wave " .. w)
end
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
-- o espião vê TODO FireServer/InvokeServer do jogo:
-- RequestUpdateSetting("AutoSkip") é lembrado SEMPRE (mesmo sem gravar);
-- o resto só é gravado durante a gravação.
function Recorder.spy(remote, ...)
  local name = remote and remote.Name
  if name == "RequestUpdateSetting" then
    local key, val = ...
    if key == "AutoSkip" then
      local on = (val == true)
      AutoSkip.remember(on)
      if Recorder.active then
        Recorder.skipOn = on
        Recorder.add("AUTOSKIP", string.format("%d,%s", on and 1 or 0, fmtMult()))
        log(on and "AutoSkip ligado (gravado)" or "AutoSkip desligado (gravado)")
      end
    end
    return
  end
  if not Recorder.active then return end
  local h = Recorder.handlers[name]
  if h then h(...) end
end
-- Interceptador pré-envio do __namecall para o Snapper (camada do clique)
function Recorder.preNamecall(remote, method, ...)
  if not Recorder.active then return false end
  local name = remote and remote.Name
  if name == "PlaceTower" and method == "InvokeServer" then
    local SNP = CONFIG.Snapper
    local minSp = tonumber(CONFIG.Offsets.MinSpacing) or 0
    if SNP and SNP.Enabled and minSp > 0 then
      -- diagnóstico: o preview de colocação nunca foi visto durante esta gravação
      local P = Recorder.pullState
      if SNP.Pull ~= false and P and not P.seen and not P.warned then
        P.warned = true
        log("Snapper: preview de colocação não encontrado em Workspace.Game.RaycastIgnore — o cursor não será puxado (só a correção do clique funciona)")
      end
      local stamp, tname, pos, rot = ...
      if type(tname) == "string" and typeof(pos) == "Vector3" then
        local blocked, newPos = Recorder.snap(pos)
        if blocked then
          return true
        end
        if newPos and (newPos - pos).Magnitude > 1e-4 then
          return false, { stamp, tname, newPos, rot or 0, n = 4 }
        end
      end
    end
  end
  return false
end
-- Recebe os níveis REAIS que o servidor aplicou (id, caminho, quantos níveis novos) e credita
-- aos pedidos DAQUELA torre e DAQUELE caminho (nunca em fila única entre caminhos).
-- (tw.seq já é preenchido por Reg.setLevels; aqui só se marca qual pedido foi atendido.)
function Recorder.confirmUp(id, path, count)
  if not Recorder.active then return end
  local n = Reg.byId[id]
  local tw = n and Reg.byNum[n]
  if not tw or tw.replacing then return end -- reconstrução do Auto Replace não é pedido gravado
  local q = Recorder.upQ and Recorder.upQ[id]
  local left = math.floor(tonumber(count) or 0)
  if not q or left <= 0 then return end
  local now = os.clock()
  local i = 1
  while left > 0 and i <= #q do
    local ev = q[i]
    local u = ev.up
    if u and u[1] == path then
      local later = false
      for j = i + 1, #q do
        if q[j].up and q[j].up[1] == path then later = true; break end
      end
      if (ev.got or 0) == 0 and later and now - (ev.reqAt or now) > 5 then
        -- pedido antigo sem resposta e já existe outro mais novo no mesmo caminho: foi recusado
        ev.stale = true
        table.remove(q, i)
        log(string.format("upgrade sem resposta do servidor (provável recusa): torre %d (%s) caminho %d", n, tostring(tw.name), path))
      else
        local take = math.min((u[2] or 1) - (ev.got or 0), left)
        if take <= 0 then
          table.remove(q, i)
        else
          ev.got = (ev.got or 0) + take
          ev.ok = true
          left -= take
          if ev.got >= (u[2] or 1) then table.remove(q, i) else i += 1 end
        end
      end
    else
      i += 1
    end
  end
end
function Recorder.installSpy()
  if not (hookmetamethod and getnamecallmethod and checkcaller and newcclosure) then return false end
  local S = G.TDX_SPY
  if not S then S = {}; G.TDX_SPY = S end
  if S.job ~= game.JobId or not S.installed or S.ver ~= 2 then
    local ok = pcall(function()
      local old
      old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
        if S.active and not checkcaller() then
          local m = getnamecallmethod()
          if m == "FireServer" or m == "InvokeServer" then
            local pre = S.pre
            if pre then
              local block, newArgs = pre(self, m, ...)
              if block then return false end
              if newArgs then
                local fn = S.fn
                if fn then pcall(fn, self, table.unpack(newArgs, 1, newArgs.n or #newArgs)) end
                return old(self, table.unpack(newArgs, 1, newArgs.n or #newArgs))
              end
            end
            local fn = S.fn
            if fn then pcall(fn, self, ...) end
          end
        end
        return old(self, ...)
      end))
    end)
    if not ok then return false end
    S.installed, S.job, S.ver = true, game.JobId, 2
  end
  S.fn, S.pre, S.active = Recorder.spy, Recorder.preNamecall, true
  return true
end
function Recorder.start()
  if Recorder.active then return end
  if not IN_MATCH then Toast.show(Lang.t("needMatch"), 3); return end
  if not (hookmetamethod and getnamecallmethod and checkcaller and newcclosure) then
    Toast.show(Lang.t("hookMissing"), 4); return
  end
  Recorder.installSpy()
  if Replayer.active then Replayer.stop() end
  Reg.reset()
  Recorder.events, Recorder.upQ, Recorder.unknown = {}, {}, 0
  Recorder.lastPlace = nil
  Recorder.pullState = Recorder.newPull()
  Recorder.skipOn, Recorder.skipWaves = (AutoSkip.last == true), {}
  Recorder.initSkip = AutoSkip.last -- estado lembrado (o script NÃO mexe no AutoSkip na gravação)
  Wave.sync() -- se o primeiro sinal de wave foi perdido, corrige pela GUI
  Recorder.startWave = math.max(Wave.current, 0)
  Net.pendQ = {}
  Recorder.active = true
  Toast.show(Lang.t("recStarted"), 2.5)
  Gui.refresh(true)
end
-- Ao parar: confere cada UPGRADE gravado com os níveis REAIS do servidor.
--  · pedido recusado (sem resposta / caminho travado pela regra / níveis já todos contados) -> removido
--  · pedido atendido só em parte (ex.: Ctrl+E/R sem dinheiro para tudo) -> quantidade corrigida
--  · sem prova de recusa -> mantido
function Recorder.reconcile(events)
  local PR = CONFIG.PathRule or { LockAt = 3, OtherMax = 2 }
  local now = os.clock()
  local credit, sim = {}, {}
  local function slot(t, k)
    local s = t[k]
    if not s then s = { 0, 0 }; t[k] = s end
    return s
  end
  for _, ev in ipairs(events) do
    local u = ev.type == "UPGRADE" and ev.up
    if u and ev.tn and (u[1] == 1 or u[1] == 2) then
      local c = slot(credit, ev.tn)
      c[u[1]] += ev.got or 0
    end
  end
  local removed, adjusted = 0, 0
  for _, ev in ipairs(events) do
    local u = ev.type == "UPGRADE" and ev.up
    if u and ev.tn and (u[1] == 1 or u[1] == 2) then
      local tn, p, q = ev.tn, u[1], u[2] or 1
      local tw = Reg.byNum[tn]
      local s = slot(sim, tn)
      local c = slot(credit, tn)
      local got = ev.got or 0
      local calm = tw ~= nil and (tw.deaths or 0) == 0 and tw.lv ~= nil
      local keep, newQ, why = true, nil, nil
      if got > 0 then
        if calm and got < q and c[p] == (tw.lv[p] or 0) then newQ = got end
      elseif ev.stale then
        keep, why = false, "sem resposta do servidor"
      elseif s[3 - p] >= PR.LockAt and s[p] >= PR.OtherMax then
        keep, why = false, "regra do jogo: o outro caminho já está no nível " .. PR.LockAt
      elseif calm and now - (ev.reqAt or now) > 3 and c[p] >= (tw.lv[p] or 0) then
        keep, why = false, "o servidor não aplicou nenhum nível"
      end
      if not keep then
        ev.drop = true
        removed += 1
        log(string.format("upgrade recusado removido do macro: torre %d caminho %d (%s)", tn, p, why))
      else
        if newQ then
          ev.up[2] = newQ
          ev.data = (ev.data:gsub("^(%d+,%d+,)%d+", "%1" .. newQ))
          adjusted += 1
          log(string.format("upgrade ajustado: torre %d caminho %d | pedido %d, aplicado %d", tn, p, q, newQ))
          s[p] += newQ
        elseif got > 0 then
          s[p] += got
        else
          s[p] += q
        end
      end
    end
  end
  return removed, adjusted
end
function Recorder.stop()
  if not Recorder.active then return end
  Recorder.active = false
  local events, towers, seen, unc = {}, {}, {}, 0
  local rmUp, adjUp = Recorder.reconcile(Recorder.events)
  -- 1º passo: quais torres entram no macro (PLACE com ID confirmado) e a numeração nova, sem buracos
  local map, mapTxt, nextNew, refused, noId = {}, {}, 1, 0, 0
  for _, ev in ipairs(Recorder.events) do
    if ev.type == "PLACE" then
      local tw = Reg.byNum[ev.n]
      if ev.refused then
        refused += 1
      elseif tw and tw.id then
        map[ev.n] = nextNew
        mapTxt[#mapTxt + 1] = ev.n .. "->" .. nextNew
        nextNew += 1
      else
        noId += 1
      end
    end
  end
  -- 2º passo: monta a lista final, reescrevendo o número da torre no início do DATA
  local byTower = { UPGRADE = true, SELL = true, TARGET = true, ABILITY = true }
  local renamed, lost = false, 0
  for _, ev in ipairs(Recorder.events) do
    local keep = true
    if ev.drop then
      keep = false
    elseif ev.type == "PLACE" then
      local new = map[ev.n]
      local rest = ev.data:match("^%d+(,.*)$")
      if new and rest then
        if new ~= ev.n then renamed = true end
        ev.data = tostring(new) .. rest
        ev.n = new
      else
        keep = false
      end
    elseif byTower[ev.type] then
      local head, rest = ev.data:match("^(%d+)(,.*)$")
      local new = head and map[tonumber(head)]
      if new then
        if tostring(new) ~= head then
          ev.data = tostring(new) .. rest
          renamed = true
        end
        if ev.type == "UPGRADE" and (ev.got or 0) == 0 then
          unc += 1 -- mantido: sem prova de recusa
        end
      else
        keep = false
        lost += 1
      end
    end
    if keep then
      events[#events + 1] = ev
      if ev.type == "PLACE" and ev.tname and not seen[ev.tname] then
        seen[ev.tname] = true
        towers[#towers + 1] = ev.tname
      end
    end
  end
  log(string.format("gravação encerrada: %d torre(s) no macro | %d recusada(s) pelo servidor | %d sem ID descartada(s)",
    nextNew - 1, refused, noId))
  -- resumo por tipo de evento (mostra, por exemplo, quantas vendas foram gravadas)
  do
    local cnt, parts = {}, {}
    for _, ev in ipairs(events) do cnt[ev.type] = (cnt[ev.type] or 0) + 1 end
    for _, k in ipairs({ "PLACE", "UPGRADE", "SELL", "TARGET", "ABILITY", "AUTOSKIP", "SKIP" }) do
      if cnt[k] then parts[#parts + 1] = k .. " " .. cnt[k] end
    end
    log("eventos no macro: " .. (#parts > 0 and table.concat(parts, " | ") or "nenhum"))
  end
  if renamed then log("numeração ajustada (torres recusadas saíram do macro): " .. table.concat(mapTxt, ", ")) end
  if lost > 0 then log(lost .. " evento(s) de torres descartadas foram removidos do macro") end
  if rmUp > 0 then log(rmUp .. " upgrade(s) recusado(s) removido(s) do macro") end
  if adjUp > 0 then log(adjUp .. " upgrade(s) com quantidade corrigida pelos níveis reais") end
  if unc > 0 then log(unc .. " upgrade(s) sem confirmação, sem prova de recusa — mantidos no macro") end
  if Recorder.unknown > 0 then Toast.show(Lang.t("unknownTower"), 4) end
  if #events == 0 then
    Toast.show(Lang.t("emptyRec"), 2.5)
    Gui.refresh(true)
    return
  end
  Match.fillFromGui()
  local mode = Match.mode or "N/A"
  mode = Detector.normalizeMode(mode) or mode
  local lastWave = math.max(Wave.current, 0)
  local macro = {
    map = Match.map or "N/A", mode = mode, towers = towers,
    startWave = Recorder.startWave, waves = lastWave, events = events,
    autoStr = Store.autoStr(events, Recorder.initSkip, lastWave),
  }
  log("AutoSkip do macro: " .. macro.autoStr)
  local name = Store.saveMacro(macro)
  Toast.show(Lang.t("savedMacro") .. ": " .. name, 2.5)
  Gui.refresh(true)
  Gui.refreshMacros()
end
-- ============================================================
--  PLACE STAMP · LIMITE DE JOGO · OFFSETS
-- ============================================================
-- O 1º argumento do PlaceTower é um tempo do cliente. Seus replays mostram
-- os.clock() aceito; depois do update do anticheat pode ser os.time().
-- O script alterna a cada tentativa que falha e grava no config qual funcionou.
local STAMP_FN = { clock = os.clock, time = os.time }
local function baseStamp()
  return Cfg.get("placestamp", "clock") == "time" and "time" or "clock"
end
local function stampPick(attempt)
  local base = baseStamp()
  if (attempt or 1) % 2 == 0 then return base == "clock" and "time" or "clock" end
  return base
end
local function placeStamp(attempt) return STAMP_FN[stampPick(attempt)]() end
local function playLimitHit()
  local lim = (tonumber(CONFIG.MaxPlayHours) or 0) * 3600
  local since = tonumber(Cfg.get("play_since", ""))
  return lim > 0 and since ~= nil and (os.time() - since) >= lim
end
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
-- deslocamento de posição: o TOTAL (distância) nunca passa de Offsets.Max
function Offsets.pos(i)
  local c = Offsets.cur
  if not c then return 0, 0 end
  local dx, dz = tonumber(c.px[i]) or 0, tonumber(c.pz[i]) or 0
  local R = tonumber(CONFIG.Offsets.Max) or 0.02
  local d = math.sqrt(dx * dx + dz * dz)
  if R > 0 and d > R then
    local k = R / d
    dx, dz = dx * k, dz * k
  end
  return dx, dz
end
-- ============================================================
--  REPLAYER
-- ============================================================
Replayer.warned, Replayer.skipOn = {}, false
Replayer.cost = {} -- custo aprendido de cada torre (dinheiro que some ao colocar)
local function warnOnce(key, msg, dur)
  if Replayer.warned[key] then return end
  Replayer.warned[key] = true
  Toast.show(msg, dur or 4)
end
local function retryDelay(n)
  return math.min(CONFIG.ReplaceRetry * 1.5 ^ (n - 1), 2) + rand(0, 0.25)
end
-- ---------- geometria: distância entre torres (plano X/Z) ----------
local CLOSE_RANGE = 6 -- só pares gravados a menos disso entre si importam
local function flat(a, b)
  local dx, dz = a.X - b.X, a.Z - b.Z
  return math.sqrt(dx * dx + dz * dz)
end
-- folga mínima de "pos" em relação às torres vizinhas: distância atual - distância GRAVADA.
-- negativa = a torre ficaria mais perto do vizinho do que na gravação (risco de recusa)
local function posMargin(tw, pos)
  local worst = math.huge
  for _, o in ipairs(Reg.order) do
    if o ~= tw and not o.sold and o.base and o.pos and tw.base then
      local rec = flat(tw.base, o.base)
      if rec < CLOSE_RANGE then
        local m = flat(pos, o.pos) - rec
        if m < worst then worst = m end
      end
    end
  end
  return worst
end
local function nearestInfo(tw)
  local best, bd, brec
  for _, o in ipairs(Reg.order) do
    if o ~= tw and not o.sold and o.pos and tw.pos then
      local d = flat(tw.pos, o.pos)
      if not bd or d < bd then
        best, bd = o, d
        brec = (o.base and tw.base) and flat(tw.base, o.base) or nil
      end
    end
  end
  return best, bd, brec
end
-- candidatas de posição (todas com deslocamento TOTAL ≤ Offsets.Max da posição gravada):
-- primeiro as que respeitam a distância gravada (o deslocamento sorteado vem primeiro),
-- depois as de maior folga
function Replayer.posCandidates(tw, dx, dz)
  local b = tw.base
  local R = CONFIG.Offsets.Max or 0.02
  local h = R / math.sqrt(2)
  local raw = { { dx, dz }, { dx / 2, dz / 2 }, { -dx, -dz }, { 0, 0 },
    { R, 0 }, { -R, 0 }, { 0, R }, { 0, -R }, { h, h }, { h, -h }, { -h, h }, { -h, -h } }
  local list = {}
  for i, c in ipairs(raw) do
    local p = Vector3.new(b.X + c[1], b.Y, b.Z + c[2])
    list[#list + 1] = { pos = p, m = posMargin(tw, p), i = i }
  end
  table.sort(list, function(x, y)
    local xo, yo = x.m >= 0, y.m >= 0
    if xo ~= yo then return xo end
    if xo then return x.i < y.i end
    if x.m ~= y.m then return x.m > y.m end
    return x.i < y.i
  end)
  return list
end
-- aviso ao dar PLAY: pares de torres do macro mais perto que MinSpacing
function Replayer.checkSpacing(macro)
  local minSp = tonumber(CONFIG.Offsets.MinSpacing) or 0
  if minSp <= 0 then return end
  local list = {}
  for _, ev in ipairs(macro.events or {}) do
    if ev.type == "PLACE" then
      local f = split(ev.data)
      local n, x, z = tonumber(f[1]), tonumber(f[3]), tonumber(f[5])
      if n and x and z then list[#list + 1] = { n = n, x = x, z = z } end
    end
  end
  local count = 0
  for i = 1, #list do
    for j = i + 1, #list do
      local dx, dz = list[i].x - list[j].x, list[i].z - list[j].z
      local d = math.sqrt(dx * dx + dz * dz)
      if d < minSp then
        count += 1
        log(string.format("torres %d e %d a %.3f do macro — pode ser recusado", list[i].n, list[j].n, d))
      end
    end
  end
  if count > 0 then Toast.show(string.format(Lang.t("spacingPairs"), count), 6) end
end
-- aprende quanto custa a torre: dinheiro antes - dinheiro logo depois de colocar (menor amostra)
local function learnCost(name, before)
  if not before then return end
  task.delay(0.8, function()
    local after = Cash.peek()
    if not after then return end
    local c = before - after
    if c > 0 then
      local old = Replayer.cost[name]
      if not old or c < old then Replayer.cost[name] = c end
    end
  end)
end
function Replayer.placeOnce(tw, attempt)
  return Act.run(function()
    local startAt = os.clock()
    tw.idAt = 0
    Cash.mark = Cash.seq
    local before = Cash.peek()
    local entry = Net.pushPending(tw.n)
    local ok, res = Net.invoke("PlaceTower", placeStamp(attempt), tw.name, tw.pos, tw.rot or 0)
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
    learnCost(tw.name, before)
    local used = stampPick(attempt)
    if Cfg.get("placestamp", "clock") ~= used then
      Cfg.set("placestamp", used)
      log("PlaceTower aceitou os." .. used .. "() — salvo no config")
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
-- coloca a torre. Falha de dois tipos (o log diz qual):
--   · sem dinheiro  -> espera o dinheiro subir (sem limite)
--   · servidor RECUSOU com dinheiro de sobra -> tenta outras posições (±0.02 no total); com canSkip,
--     depois de PlaceRefuseSkip recusas devolve (false, "refused") para o macro seguir
function Replayer.place(tw, maxWait, halt, canSkip)
  halt = halt or abort
  local spent, attempt, lastLog, refused = 0, 0, 0, 0
  while not halt() and not Match.ended do
    local att = attempt + 1
    local a = os.clock()
    if Replayer.placeOnce(tw, att) then return true end
    attempt = att
    local cash, cost = Cash.peek(), Replayer.cost[tw.name]
    local rich = cash ~= nil and ((cost ~= nil and cash >= cost * 1.5) or (cost == nil and cash >= CONFIG.PlaceRichCash))
    local realTry = (stampPick(att) == baseStamp()) -- tentativa com o selo que costuma valer
    if rich and realTry then
      refused += 1
      if canSkip or refused <= 3 or os.clock() - lastLog > 15 then
        lastLog = os.clock()
        local near, nd, nrec = nearestInfo(tw)
        local minSp = tonumber(CONFIG.Offsets.MinSpacing) or 0
        local cause = ""
        if minSp > 0 and ((nd and nd < minSp) or (nrec and nrec < minSp)) then
          cause = " | CAUSA PROVÁVEL: torre colada na vizinha (regrave com mais espaço)"
        end
        log(string.format("colocar %s: servidor RECUSOU com dinheiro de sobra (recusa %d, selo os.%s) [%s] | dinheiro %s | custo %s | posição %.3f, %.3f | vizinha mais próxima: %s a %s (gravado: %s)%s",
          tostring(tw.name), refused, stampPick(att), tostring(Replayer.lastPlaceErr or "?"),
          fmtNum(cash), cost and fmtNum(cost) or "desconhecido", tw.pos.X, tw.pos.Z,
          near and ("torre " .. near.n) or "nenhuma", nd and string.format("%.3f", nd) or "-",
          nrec and string.format("%.3f", nrec) or "-", cause))
      end
      if canSkip and refused >= CONFIG.PlaceRefuseSkip then return false, "refused" end
      if tw.cands and #tw.cands > 1 then tw.pos = tw.cands[refused % #tw.cands + 1].pos end
    elseif attempt == 1 or os.clock() - lastLog > 15 then
      lastLog = os.clock()
      log(string.format("colocar %s não aceito (tentativa %d, selo os.%s) [%s] | dinheiro %s | custo %s — esperando dinheiro",
        tostring(tw.name), attempt, stampPick(att), tostring(Replayer.lastPlaceErr or "?"),
        cash and fmtNum(cash) or "N/A", cost and fmtNum(cost) or "desconhecido"))
    end
    Cash.pause(CONFIG.CashRetryMax)
    spent = spent + (os.clock() - a)
    if spent > maxWait then return false end
  end
  return false
end
-- torre pulada pelo servidor: continua tentando em segundo plano (sem travar o macro).
-- Quando entra, refaz os upgrades/alvos que o macro já tinha passado enquanto ela estava fora (tw.missed).
function Replayer.retryLater(tw)
  if tw.bg then return end
  tw.bg = true
  local gen = Reg.gen
  task.spawn(function()
    local k = 0
    local entered = false
    while not abort() and not Match.ended and Reg.gen == gen and not tw.sold and not tw.alive do
      local t0 = os.clock()
      while os.clock() - t0 < CONFIG.PlaceRetryLater and not abort() and not Match.ended and not tw.sold do
        task.wait(0.5)
      end
      if abort() or Match.ended or tw.sold or Reg.gen ~= gen then break end
      k += 1
      if tw.cands and #tw.cands > 0 then tw.pos = tw.cands[k % #tw.cands + 1].pos end
      if Replayer.placeOnce(tw, 1) then
        tw.catching = (tw.missed ~= nil and #tw.missed > 0)
        tw.alive, tw.skipped = true, false
        entered = true
        log(string.format("torre %d (%s) colocada em segundo plano (tentativa %d)", tw.n, tostring(tw.name), k))
        break
      end
    end
    if entered and tw.catching then Replayer.catchUp(tw, gen) end
    tw.catching = false
    tw.bg = false
  end)
end
-- refaz, na ordem do macro, o que a torre perdeu enquanto estava pulada
function Replayer.catchUp(tw, gen)
  local list = tw.missed
  tw.missed = nil
  local function halt() return abort() or Match.ended or Reg.gen ~= gen or tw.sold end
  if not list or #list == 0 then return end
  log(string.format("torre %d (%s) recuperada: refazendo %d evento(s) que o macro já tinha passado", tw.n, tostring(tw.name), #list))
  local t0 = os.clock()
  while not tw.id and not halt() and os.clock() - t0 < 10 do task.wait(0.2) end
  for _, ev in ipairs(list) do
    if halt() then break end
    local f = split(ev.data)
    if ev.type == "UPGRADE" then
      local path, qty = tonumber(f[2]), tonumber(f[3])
      if path and qty then Replayer.upgrade(tw, path, qty, math.huge, halt) end
    elseif ev.type == "TARGET" then
      local idx = tonumber(f[2])
      if idx and tw.id then
        Act.run(function() return Net.fire("ChangeQueryType", tw.id, idx) end)
        tw.target = idx
      end
    end
  end
  log(string.format("torre %d (%s) recuperada: níveis agora — %s", tw.n, tostring(tw.name), lvText(tw)))
end
-- regra do jogo (CONFIG.PathRule): com um caminho no nível LockAt, o outro fica limitado a OtherMax
function Replayer.pathBlocked(tw, path)
  local PR = CONFIG.PathRule
  if not PR or (path ~= 1 and path ~= 2) then return false end
  local lv = tw.lv or { 0, 0 }
  return (lv[3 - path] or 0) >= PR.LockAt and (lv[path] or 0) >= PR.OtherMax
end
-- UM envio de upgrade + espera da confirmação (evento do servidor). Sucesso = o nível REAL
-- do caminho (tw.lv) chegou em "target". A espera cresce a cada tentativa sem resposta
-- (UpgradeConfirmWait -> UpgradeConfirmMax) para não reenviar enquanto o servidor ainda processa.
function Replayer.upgradeOnce(tw, path, attempt, target, halt)
  halt = halt or abort
  tw.lv = tw.lv or { 0, 0 }
  target = target or ((tw.lv[path] or 0) + 1)
  if (tw.lv[path] or 0) >= target then return true end
  if not tw.id then task.wait(0.1); return false end
  local id = tw.id
  local wait = math.min(CONFIG.UpgradeConfirmWait * 1.5 ^ ((attempt or 1) - 1), CONFIG.UpgradeConfirmMax)
  local sent = Act.run(function()
    Cash.mark = Cash.seq
    return Net.fire("TowerUpgradeRequest", id, path, 1)
  end)
  if not sent then return false end
  local deadline = os.clock() + wait
  while (tw.lv[path] or 0) < target and os.clock() < deadline and not halt() and not Match.ended do
    waitEvent(Net.upBind, math.max(0.05, deadline - os.clock()), function(eid) return eid == id end)
  end
  local ok = (tw.lv[path] or 0) >= target
  if not ok and not halt() and not Match.ended then Cash.pause(CONFIG.CashRetryMax) end
  return ok
end
-- qty > 1 é enviado NÍVEL POR NÍVEL. Progresso = tw.lv (níveis reais do servidor).
-- Se a torre morrer no meio, espera ela ser recolocada e continua.
-- rebuild=true: usado pelo Auto Replace (a receita tw.seq não é alterada: tw.replacing).
-- Devolve true, ou (false, "rule") se a regra do jogo impede o nível.
-- CONFIG.UpgradeStuckSkip > 0: nível sem confirmação por esse tempo, com dinheiro acima de
-- PlaceRichCash, é pulado (nunca no rebuild). 0 = espera para sempre.
function Replayer.upgrade(tw, path, qty, maxWait, halt, rebuild)
  halt = halt or abort
  qty = math.max(1, math.floor(tonumber(qty) or 1))
  tw.lv = tw.lv or { 0, 0 }
  local spent, lastLog = 0, 0
  local skipAfter = tonumber(CONFIG.UpgradeStuckSkip) or 0
  for lvl = 1, qty do
    local attempt, stuck = 0, 0
    local target = (tw.lv[path] or 0) + 1
    local done = false
    while not halt() and not Match.ended do
      if not rebuild and (tw.dead or tw.replacing) then
        if not Replayer.waitAlive(tw) then return false end
        target = (tw.lv[path] or 0) + 1 -- torre recolocada: níveis recomeçam do que foi refeito
      end
      if (tw.lv[path] or 0) >= target then done = true; break end
      if Replayer.pathBlocked(tw, path) then
        log(string.format("upgrade torre %d (%s) caminho %d PULADO pela regra do jogo (o outro caminho está no nível %d e este no %d) | níveis: %s",
          tw.n, tostring(tw.name), path, CONFIG.PathRule.LockAt, tw.lv[path] or 0, lvText(tw)))
        if not rebuild then Toast.show(string.format(Lang.t("ruleSkip"), tw.n, path), 4) end
        return false, "rule"
      end
      local a = os.clock()
      attempt += 1
      if Replayer.upgradeOnce(tw, path, attempt, target, halt) then done = true; break end
      local cash = Cash.peek()
      if attempt == 1 or os.clock() - lastLog > 15 then
        lastLog = os.clock()
        log(string.format("upgrade torre %d (%s) caminho %d nível %d/%d sem confirmação (tentativa %d) | níveis confirmados: %s | dinheiro %s — falta dinheiro ou o caminho está travado pelo jogo",
          tw.n, tostring(tw.name), path, lvl, qty, attempt, lvText(tw), cash and fmtNum(cash) or "N/A"))
      end
      local took = os.clock() - a
      spent = spent + took
      stuck = stuck + took
      if not rebuild and skipAfter > 0 and stuck >= skipAfter and cash and cash >= CONFIG.PlaceRichCash then
        log(string.format("upgrade torre %d (%s) caminho %d nível %d/%d PULADO: %ds sem confirmação com dinheiro %s | níveis confirmados: %s",
          tw.n, tostring(tw.name), path, lvl, qty, math.floor(stuck), fmtNum(cash), lvText(tw)))
        Toast.show(string.format(Lang.t("upSkip"), tw.n, path), 4)
        return false
      end
      if spent > maxWait then return false end
    end
    if not done then return false end
  end
  return true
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
-- espera a torre estar viva E sem reconstrução em andamento (sem limite de tempo)
function Replayer.waitAlive(tw)
  while not abort() and not Match.ended do
    if tw.sold then return false end
    if tw.alive and not tw.dead and not tw.replacing then return true end
    if not tw.dead and not tw.replacing and not tw.alive then return false end -- nunca foi colocada
    if tw.dead and not tw.replacing and not AutoReplace.enabled and not Reg.kindOf(tw.name) then return false end
    task.wait(0.3)
  end
  return false
end
function Replayer.exec(ev)
  local f = split(ev.data)
  local typ = ev.type
  if typ == "AUTOSKIP" then
    if Replayer.autoOn then
      if not Replayer.warned.asH then
        Replayer.warned.asH = true
        log("AutoSkip controlado pela linha # AutoSkip= do macro (eventos AUTOSKIP ignorados)")
      end
      return
    end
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
    local dx, dz = Offsets.pos(ev.idx or 0) -- deslocamento total já limitado a Offsets.Max
    local base = Vector3.new(x, y, z)
    local tw = { n = n, name = f[2], base = base, pos = Vector3.new(x + dx, y, z + dz), rot = tonumber(f[6]) or 0,
      seq = {}, lv = { 0, 0 }, alive = false, deaths = 0 }
    Reg.add(tw)
    -- escolhe o deslocamento que NÃO deixa a torre mais perto do vizinho do que na gravação
    tw.cands = Replayer.posCandidates(tw, dx, dz)
    local c1 = tw.cands[1]
    tw.pos = c1.pos
    if c1.i ~= 1 then
      log(string.format("torre %d: deslocamento ajustado para não ficar perto demais da vizinha (folga %s)",
        n, c1.m == math.huge and "-" or string.format("%.3f", c1.m)))
    end
    local okP, why = Replayer.place(tw, CONFIG.PlaceMaxWait, nil, true)
    if okP then
      tw.alive = true
    elseif not abort() and not Match.ended then
      if why == "refused" then
        tw.skipped = true
        Toast.show(Lang.t("placeSkip") .. tw.name, 4)
        log(string.format("torre %d (%s) PULADA: o servidor recusou %d vezes com dinheiro de sobra — o macro segue, tentarei de novo a cada %ds",
          n, tw.name, CONFIG.PlaceRefuseSkip, CONFIG.PlaceRetryLater))
        Replayer.retryLater(tw)
      else
        Toast.show(Lang.t("placeFail") .. tw.name, 3)
      end
    end
    return
  end
  local n = tonumber(f[1])
  local tw = n and Reg.byNum[n]
  if not tw then log("evento " .. typ .. " ignorado: torre " .. tostring(n) .. " não existe no replay"); return end
  -- torre pulada (servidor recusou a colocação): guarda upgrades/alvos para refazer se ela entrar depois
  if tw.skipped and not tw.alive then
    if typ == "SELL" then
      tw.sold = true
      log("evento SELL ignorado: torre " .. n .. " (" .. tostring(tw.name) .. ") foi pulada — servidor recusou a colocação")
    elseif typ == "UPGRADE" or typ == "TARGET" then
      tw.missed = tw.missed or {}
      tw.missed[#tw.missed + 1] = ev
      log("evento " .. typ .. " guardado: torre " .. n .. " (" .. tostring(tw.name) .. ") foi pulada — será refeito se ela entrar em segundo plano")
    else
      log("evento " .. typ .. " ignorado: torre " .. n .. " (" .. tostring(tw.name) .. ") foi pulada — servidor recusou a colocação")
    end
    return
  end
  -- vender uma torre que já morreu: não gasta dinheiro recolocando só para vender
  if typ == "SELL" and tw.dead and not tw.replacing and not tw.sold then
    tw.sold, tw.alive = true, false
    log("torre " .. n .. " já estava morta — venda dispensada, reconstrução cancelada")
    return
  end
  -- espera a recuperação em segundo plano terminar (mantém a ordem dos eventos da torre)
  while tw.catching and not abort() and not Match.ended do task.wait(0.2) end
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
      local ok, why = Replayer.upgrade(tw, path, qty, CONFIG.UpgradeMaxWait)
      if ok then
        log(string.format("torre %d (%s): níveis confirmados — %s", n, tostring(tw.name), lvText(tw)))
      elseif why == "rule" then
        log(string.format("torre %d (%s): upgrade do caminho %d não aplicado (regra do jogo) — %s", n, tostring(tw.name), path, lvText(tw)))
      else
        log("upgrade da torre " .. n .. " interrompido (" .. lvText(tw) .. ")")
      end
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
  while not done do
    if abort() or Match.ended then
      pcall(task.cancel, th); freeIfDead()
      return false
    end
    task.wait(0.1)
  end
  return true
end
-- devolve: terminou (bool), eventos processados, total, índice do evento em que parou (se não terminou)
function Replayer.runEvents(macro)
  local total = #macro.events
  local processed = 0
  for i, ev in ipairs(macro.events) do
    if abort() or Match.ended then return false, processed, total, i end
    while Wave.current < ev.wave and not abort() and not Match.ended do
      Wave.sync()
      waitEvent(Wave.bind, 0.5)
    end
    local off = Offsets.time(i)
    local need = 0
    while not abort() and not Match.ended and Wave.current == ev.wave do
      need = ev.t * (ev.mult or 1) / math.max(Speed.mult or 1, 0.1) + off
      if os.clock() - Wave.startClock >= need then break end
      task.wait(0.05)
    end
    if abort() or Match.ended then return false, processed, total, i end
    task.wait(rand(CONFIG.JitterMin, CONFIG.JitterMax))
    if abort() or Match.ended then return false, processed, total, i end
    if Wave.current == ev.wave then
      local late = (os.clock() - Wave.startClock) - need
      if late > 2 then
        log(string.format("ATRASO: evento %d/%d (%s) %.1fs depois do previsto na wave %d", i, total, ev.type, late, ev.wave))
      end
    elseif Wave.current > ev.wave then
      log(string.format("ATRASO: evento %d/%d (%s) é da wave %d mas já estamos na wave %d", i, total, ev.type, ev.wave, Wave.current))
    end
    log(string.format("evento %d/%d: %s (wave %d)", i, total, ev.type, ev.wave))
    ev.idx = i
    if not Replayer.runGuarded(ev) then return false, processed, total, i end
    processed += 1
  end
  return true, processed, total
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
-- Recoloca a torre e refaz CADA nível da receita (tw.seq, na ordem em que foram comprados),
-- um por vez, esperando o nível REAL (tw.lv) subir. Se a torre morrer de novo no meio,
-- para e reagenda; no fim loga o que conseguiu.
function AutoReplace.job(tw, gen)
  local function base()
    return UNLOADED or Match.ended or Reg.gen ~= gen or tw.sold
      or not (Recorder.active or (Replayer.active and not Replayer.stopFlag))
  end
  local d0 = tw.deaths or 0
  local function haltPlace() return base() or not tw.dead end
  local function haltUp() return base() or tw.dead or (tw.deaths or 0) ~= d0 end
  -- receita guardada ANTES da reconstrução (tw.replacing impede que ela seja alterada)
  local snap = {}
  for i, p in ipairs(tw.seq) do snap[i] = p end
  if Replayer.place(tw, math.huge, haltPlace) then
    if (tw.deaths or 0) == d0 then tw.dead, tw.alive = false, true end
    local t0 = os.clock()
    while (tw.idAt or 0) <= 0 and os.clock() - t0 < 5 and not haltUp() do task.wait(0.1) end
    log(string.format("reconstruindo torre %d (%s): caminho 1 = %d, caminho 2 = %d",
      tw.n, tostring(tw.name), seqCountIn(snap, 1), seqCountIn(snap, 2)))
    local stopped = false
    for _, p in ipairs(snap) do
      if haltUp() then stopped = true; break end
      local ok, why = Replayer.upgrade(tw, p, 1, math.huge, haltUp, true)
      if not ok and why ~= "rule" then
        stopped = true
        break
      end
    end
    if not haltUp() and tw.target and tw.id then
      Act.run(function() return Net.fire("ChangeQueryType", tw.id, tw.target) end)
    end
    local lv = tw.lv or { 0, 0 }
    log(string.format("torre %d (%s) recolocada: caminho 1 = %d/%d, caminho 2 = %d/%d%s",
      tw.n, tostring(tw.name), lv[1] or 0, seqCountIn(snap, 1), lv[2] or 0, seqCountIn(snap, 2),
      stopped and " (INTERROMPIDA — morreu de novo ou partida acabou)" or ""))
  end
  tw.replacing = false
  -- morreu de novo durante a reconstrução: agenda outra
  if tw.dead and not tw.sold and not base() then AutoReplace.schedule(tw) end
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
-- >>> FIM DA PARTE 2/3 — a PARTE 3/3 (Auto Max, Spam, partida/ciclo, GUI, init) continua daqui, no mesmo arquivo <<<
-- >>> INÍCIO DA PARTE 3/3 (cole logo depois da PARTE 2/3, no mesmo arquivo) <<<
-- ============================================================
--  CONFIG FALLBACK (não quebra se a PARTE 1 não tiver a chave)
-- ============================================================
CONFIG.MaxOut = CONFIG.MaxOut or {}
if CONFIG.MaxOut.Enabled == nil then CONFIG.MaxOut.Enabled = true end
CONFIG.Spam = CONFIG.Spam or {}
CONFIG.PathRule = CONFIG.PathRule or { LockAt = 3, OtherMax = 2 }
CONFIG.Offsets = CONFIG.Offsets or {}
if tonumber(CONFIG.Offsets.MinSpacing) == nil then CONFIG.Offsets.MinSpacing = 3.06 end

-- ============================================================
--  NÍVEL MÁXIMO NA ÚLTIMA WAVE (NOVO)
--  Round-robin: uma subida por vez, todas crescem juntas.
--  Torre morta/recolocando pula SÓ ela (com motivo no LOG).
--  Falta de dinheiro conta menos pra "maxed" e a espera cresce.
--  Caminho escolhido vai primeiro; se travar na regra do 3, o outro vai até o 2.
-- ============================================================
local MaxOut = {}
MaxOut.finished = false
MaxOut.allMaxOnce = false
function MaxOut.isOn()
  local v = tostring(Cfg.get("maxout_on", ""))
  if v == "on" then return true end
  if v == "off" then return false end
  if CONFIG.MaxOut.Enabled == false then return false end
  return true
end
function MaxOut.getPathMode()
  local v = tostring(Cfg.get("maxout_path", "auto")):lower()
  if v == "1" then return "1" end
  if v == "2" then return "2" end
  return "auto"
end
function MaxOut.orderFor(tw)
  local m = MaxOut.getPathMode()
  if m == "1" then return { 1, 2 } end
  if m == "2" then return { 2, 1 } end
  local l1 = (tw.lv and tw.lv[1]) or 0
  local l2 = (tw.lv and tw.lv[2]) or 0
  if l2 > l1 then return { 2, 1 } else return { 1, 2 } end
end
function MaxOut.getMO()
  return {
    FailsToMax = tonumber(CONFIG.MaxOut.FailsToMax) or 4,
    RecheckEvery = tonumber(CONFIG.MaxOut.RecheckEvery) or 12,
  }
end
function MaxOut.run(macro)
  MaxOut.finished = false
  MaxOut.allMaxOnce = false
  if not MaxOut.isOn() then
    log("nível máximo: desligado na aba Auto Max — pulando")
    MaxOut.finished = true
    return
  end
  local MO = MaxOut.getMO()
  local gen = Reg.gen
  local function halt() return abort() or Match.ended or Reg.gen ~= gen end
  local last = tonumber(macro.waves) or 0
  for _, ev in ipairs(macro.events or {}) do
    if ev.wave > last then last = ev.wave end
  end
  if last < 1 then MaxOut.finished = true; return end
  while not halt() and Wave.current < last do
    Wave.sync()
    waitEvent(Wave.bind, 1)
  end
  if halt() then return end
  local modeTxt = MaxOut.getPathMode()
  if modeTxt == "auto" then modeTxt = "automático" else modeTxt = "caminho " .. modeTxt end
  log("nível máximo: wave " .. last .. " alcançada — subindo as torres (" .. modeTxt .. ")")
  local state = {}
  local lastSkipLog = {}
  local summarized = false
  while not halt() do
    local progressed, anyAlive, allMax = false, false, true
    for _, tw in ipairs(Reg.order) do
      if halt() then break end
      if tw.sold then continue end
      if not tw.id or not tw.alive or tw.dead or tw.replacing then
        local reason
        if tw.dead then reason = "morta/recolocando"
        elseif tw.replacing then reason = "sendo recolocada"
        elseif not tw.id then reason = "sem id (não confirmada)"
        elseif not tw.alive then reason = "sem sinal de viva"
        else reason = "indisponível" end
        local cashTxt = "?"
        pcall(function() cashTxt = tostring(Cash.peek() or "?") end)
        local now = os.clock()
        if not lastSkipLog[tw] or now - lastSkipLog[tw] > 10 then
          lastSkipLog[tw] = now
          local lv = "?"
          pcall(function() lv = lvText(tw) end)
          log(string.format("nível máximo: pulando torre %d (%s) — %s | %s | dinheiro %s",
            tw.n or -1, tostring(tw.name or "?"), tostring(reason), tostring(lv), tostring(cashTxt)))
        end
        continue
      end
      anyAlive = true
      local st = state[tw]
      if not st then
        st = { { fails = 0, retryAt = 0, maxed = false }, { fails = 0, retryAt = 0, maxed = false } }
        state[tw] = st
      end
      local order = MaxOut.orderFor(tw)
      for _, p in ipairs(order) do
        local s = st[p]
        local now = os.clock()
        if s.maxed and now < s.retryAt then
          -- em espera, tenta o outro caminho
        else
          if s.maxed and now >= s.retryAt then s.maxed, s.fails = false, 0 end
          if Replayer.pathBlocked(tw, p) then
            if not s.maxed then
              local lv = "?"
              pcall(function() lv = lvText(tw) end)
              log(string.format("nível máximo: torre %d (%s) caminho %d travado pela regra do jogo (3 limita o outro ao 2) (%s)",
                tw.n or -1, tostring(tw.name or "?"), p, tostring(lv)))
            end
            s.maxed, s.retryAt, s.fails = true, os.clock() + MO.RecheckEvery, MO.FailsToMax - 1
          else
            local ok = false
            pcall(function() ok = Replayer.upgradeOnce(tw, p, 1, nil, halt) end)
            if ok then
              s.fails, s.maxed = 0, false
              progressed = true
              break -- só uma por rodada: todas crescem juntas
            else
              local cash = 0
              pcall(function() cash = Cash.peek() or 0 end)
              local lowCash = (tonumber(cash) or 0) < 2500
              if lowCash then s.fails = s.fails + 0.5 else s.fails = s.fails + 1 end
              local wait = 2 + (s.fails * 1.5)
              local cap = MO.RecheckEvery * 2
              if wait > cap then wait = cap end
              s.retryAt = os.clock() + wait
              if s.fails >= MO.FailsToMax then
                if not s.maxed then
                  local lv = "?"
                  pcall(function() lv = lvText(tw) end)
                  log(string.format("nível máximo: torre %d (%s) caminho %d sem mais upgrades (%s) | dinheiro %s",
                    tw.n or -1, tostring(tw.name or "?"), p, tostring(lv), tostring(cash)))
                end
                s.maxed, s.retryAt = true, os.clock() + MO.RecheckEvery
              end
            end
          end
        end
      end
      if not (st[1].maxed and st[2].maxed) then allMax = false end
    end
    if halt() then break end
    if not anyAlive then
      task.wait(1)
    else
      if allMax then
        if not summarized then
          summarized = true
          for _, tw in ipairs(Reg.order) do
            if not tw.sold and tw.alive and tw.id then
              local lv = "?"
              pcall(function() lv = lvText(tw) end)
              log(string.format("nível máximo: torre %d (%s) — %s", tw.n or -1, tostring(tw.name or "?"), tostring(lv)))
            end
          end
          log("nível máximo: todas as torres no máximo — liberando o spam final")
          MaxOut.allMaxOnce = true
          MaxOut.finished = true
          return
        end
      else
        summarized = false
      end
      if not progressed then task.wait(1) end
    end
  end
  MaxOut.finished = true
end

-- ============================================================
--  SPAM FINAL (última wave, depois do Auto Max)
--  Mix: uma perto das suas torres, uma perto do boss/inimigos.
--  Upa no caminho escolhido no Auto Max. Para quando a partida acaba.
--  BOSS_NAMES: coloque o nome do boss aqui quando descobrir (sonda 2).
--  Vazio = usa o grupo de inimigos (funciona sem saber o nome).
-- ============================================================
local Spam = {}
Spam.BOSS_NAMES = {}
Spam.placed = {}
function Spam.isOn()
  return tostring(Cfg.get("spam_on", "off")) == "on"
end
function Spam.macroTowers(macro)
  local out, seen = {}, {}
  if macro and macro.events then
    for _, ev in ipairs(macro.events) do
      if ev.type == "PLACE" and ev.name and not seen[ev.name] then
        seen[ev.name] = true
        out[#out + 1] = tostring(ev.name)
      end
    end
  end
  return out
end
function Spam.getTowerName(macro)
  local want = tostring(Cfg.get("spam_tower", ""))
  local avail = Spam.macroTowers(macro)
  if #avail == 0 then return nil end
  for _, nm in ipairs(avail) do if nm == want then return nm end end
  return avail[1]
end
function Spam.getEnemyPositions()
  local out = {}
  local children = nil
  pcall(function() children = game:GetService("Workspace").Game.Enemies:GetChildren() end)
  if not children then return out end
  for _, e in ipairs(children) do
    pcall(function()
      local nm = tostring(e.Name or "")
      if #Spam.BOSS_NAMES > 0 then
        local isBoss = false
        for _, bn in ipairs(Spam.BOSS_NAMES) do
          if nm:lower():find(tostring(bn):lower(), 1, true) then isBoss = true; break end
        end
        if not isBoss then return end
      end
      local pos = nil
      if e:IsA("BasePart") then pos = e.Position
      elseif e:IsA("Model") then
        if e.PrimaryPart then pos = e.PrimaryPart.Position
        else
          local hr = e:FindFirstChild("HumanoidRootPart")
          if hr and hr:IsA("BasePart") then pos = hr.Position end
        end
      end
      if pos then out[#out + 1] = pos end
    end)
  end
  return out
end
function Spam.getOwnPositions()
  local out = {}
  for _, tw in ipairs(Reg.order or {}) do
    if not tw.sold and tonumber(tw.x) and tonumber(tw.z) then
      out[#out + 1] = Vector3.new(tonumber(tw.x), tonumber(tw.y) or 0, tonumber(tw.z))
    end
  end
  if #out == 0 then
    pcall(function()
      for _, t in ipairs(game:GetService("Workspace").Game.Towers:GetChildren()) do
        if t:IsA("BasePart") then out[#out + 1] = t.Position end
      end
    end)
  end
  return out
end
function Spam.centroid(list)
  if #list == 0 then return nil end
  local sx, sy, sz = 0, 0, 0
  for _, v in ipairs(list) do sx += v.X; sy += v.Y; sz += v.Z end
  return Vector3.new(sx / #list, sy / #list, sz / #list)
end
function Spam.minSpacing()
  local v = tonumber(CONFIG.Offsets.MinSpacing) or 3.06
  if v < 3.06 then v = 3.06 end
  return v
end
function Spam.isTooClose(x, z)
  local m = Spam.minSpacing()
  for _, tw in ipairs(Reg.order or {}) do
    if not tw.sold and tonumber(tw.x) and tonumber(tw.z) then
      local dx = tonumber(tw.x) - x
      local dz = tonumber(tw.z) - z
      if (dx * dx + dz * dz) < (m * m) then return true end
    end
  end
  for _, p in ipairs(Spam.placed) do
    local dx = p.X - x
    local dz = p.Z - z
    if (dx * dx + dz * dz) < (m * m) then return true end
  end
  return false
end
function Spam.towerCount()
  local n = 0
  pcall(function() n = #(game:GetService("Workspace").Game.Towers:GetChildren()) end)
  if n == 0 then n = #(Reg.order or {}) end
  return n
end
function Spam.placeSynthetic(towerName, x, z)
  local n = nil
  pcall(function() n = Reg.nextNum() end)
  if not tonumber(n) then n = #(Reg.order or {}) + 1 end
  local ev = { type = "PLACE", wave = Wave.current or 0, n = n, name = towerName, x = x, y = 0, z = z, rot = 0, mult = 1 }
  if Replayer and type(Replayer.exec) == "function" then
    local okExec = nil
    pcall(function() okExec = Replayer.exec(ev) end)
    local t0 = os.clock()
    while os.clock() - t0 < 8 do
      if abort() or Match.ended then break end
      local tw = nil
      pcall(function() tw = Reg.byNum(n) end)
      if tw and tw.id then return true, tw end
      task.wait(0.3)
    end
    local tw = nil
    pcall(function() tw = Reg.byNum(n) end)
    if tw and tw.id then return true, tw end
    return false, nil
  end
  if Replayer and type(Replayer.placeOnce) == "function" then
    local ok = nil
    pcall(function() ok = Replayer.placeOnce(n, towerName, x, 0, z, 0) end)
    if ok then
      local tw = nil
      pcall(function() tw = Reg.byNum(n) end)
      if tw and tw.id then return true, tw end
    end
    return false, nil
  end
  return false, nil
end
function Spam.maxSingleTower(tw, haltFn)
  local order = MaxOut.orderFor(tw)
  for _, p in ipairs(order) do
    local fails = 0
    while not haltFn() and tw.alive and not tw.dead and not tw.replacing and tw.id do
      if Replayer.pathBlocked(tw, p) then
        local lv = "?"
        pcall(function() lv = lvText(tw) end)
        log(string.format("spam final: torre %d (%s) caminho %d travado pela regra (%s)",
          tw.n or -1, tostring(tw.name or "?"), p, tostring(lv)))
        break
      end
      local ok = false
      pcall(function() ok = Replayer.upgradeOnce(tw, p, 1, nil, haltFn) end)
      if ok then fails = 0
      else
        fails += 1
        local cash = 0
        pcall(function() cash = Cash.peek() or 0 end)
        if (tonumber(cash) or 0) < 2500 then
          task.wait(2)
          if fails > 6 then break end
        else
          if fails >= 3 then break end
          task.wait(1)
        end
      end
    end
    if haltFn() then break end
  end
end
function Spam.run(macro)
  Spam.placed = {}
  if not Spam.isOn() then return end
  local gen = Reg.gen
  local function halt() return abort() or Match.ended or Reg.gen ~= gen end
  if halt() then return end
  local towerName = Spam.getTowerName(macro)
  if not towerName or towerName == "" then
    log("spam final: nenhuma torre escolhida — escolha na aba Auto Max")
    return
  end
  log("spam final: iniciando com " .. tostring(towerName) .. " (para quando a partida acabar)")
  local nearOwn = true
  local fails = 0
  while not halt() do
    if Spam.towerCount() >= 140 then
      log("spam final: limite de 140 torres — parando")
      break
    end
    local cash = 0
    pcall(function() cash = Cash.peek() or 0 end)
    if (tonumber(cash) or 0) < 800 then
      task.wait(1.5)
    else
      local enemies = Spam.getEnemyPositions()
      local own = Spam.getOwnPositions()
      local target, mode = nil, "torres"
      if nearOwn and #own > 0 then
        target, mode = own[math.random(1, #own)], "torres"
      elseif #enemies > 0 then
        target = Spam.centroid(enemies)
        if not target then target = enemies[math.random(1, #enemies)] end
        mode = "boss"
      elseif #own > 0 then
        target, mode = own[math.random(1, #own)], "torres"
      else
        log("spam final: sem alvo (sem torres e sem inimigos) — aguardando")
        task.wait(2)
        nearOwn = not nearOwn
        continue
      end
      nearOwn = not nearOwn
      local placedOk = false
      local tried = 0
      for _, r in ipairs({ 3.15, 4.2, 5.5 }) do
        if placedOk or halt() then break end
        for _, a in ipairs({ 0, 45, 90, 135, 180, 225, 270, 315 }) do
          if halt() then break end
          local rad = math.rad(a + math.random(-8, 8))
          local x = target.X + math.cos(rad) * r
          local z = target.Z + math.sin(rad) * r
          if Spam.isTooClose(x, z) then
            log(string.format("spam final: ponto recusado (%.1f, %.1f) (%s) — muito perto de outra torre", x, z, mode))
            tried += 1
          else
            local ok, tw = Spam.placeSynthetic(towerName, x, z)
            if ok and tw then
              log(string.format("spam final: torre colocada %s em (%.1f, %.1f) (%s)", tostring(towerName), x, z, mode))
              Spam.placed[#Spam.placed + 1] = Vector3.new(x, 0, z)
              pcall(function() Spam.maxSingleTower(tw, halt) end)
              placedOk = true
              fails = 0
              break
            else
              log(string.format("spam final: servidor recusou %s em (%.1f, %.1f) (%s)", tostring(towerName), x, z, mode))
              tried += 1
            end
          end
          if tried >= 4 and not placedOk then task.wait(0.2) end
        end
      end
      if not placedOk then
        fails += 1
        log("spam final: nenhuma posição livre ao redor do alvo (" .. mode .. ") — tentativa " .. fails)
        if fails >= 5 then log("spam final: 5 rodadas sem colocar — aguardando 5s"); task.wait(5); fails = 0
        else task.wait(1.5) end
      else
        task.wait(0.8)
      end
    end
  end
  log("spam final: encerrado (partida acabou ou limite/dinheiro)")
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
local function startAutoSkipEnforcer(autoPlan)
  AutoSkip.enfWave = nil
  task.spawn(function()
    while not abort() and not Match.ended and Replayer.active do
      local w = Wave.current
      if w >= 0 then
        local want = autoPlan[w] == true
        if AutoSkip.enfWave ~= w or want ~= AutoSkip.last then
          if AutoSkip.enfWave == nil then
            log("AutoSkip (linha do macro): wave " .. w .. " -> " .. (want and "ligado" or "desligado"))
          end
          AutoSkip.set(want)
          Replayer.skipOn = want
          AutoSkip.enfWave = w
        end
      end
      task.wait(0.4)
    end
  end)
end
function Replayer.matchRun(macro)
  Reg.reset()
  Replayer.warned = {}
  Replayer.autoOn = nil
  if macro.autoStr then
    if macro.autoAll then
      Replayer.autoOn = setmetatable({}, { __index = function() return true end })
    else
      Replayer.autoOn = macro.autoOn or {}
    end
  end
  Match.assumed = false
  local okO, errO = pcall(Offsets.begin, macro)
  if not okO then wlog("offsets: " .. tostring(errO)) end
  local mp = macro.map or "N/A"
  log(string.format("replay na partida | mapa do macro=%s | modo=%s | onda=%s | iniciada=%s | votação visível=%s",
    tostring(mp), tostring(macro.mode), tostring(Wave.current), tostring(Match.started()), tostring(Match.voting())))
  if mp == "N/A" or mp == "" then Toast.show(Lang.t("noMap"), 6) end
  Match.startEndWatch()
  local tries = 0
  if not Match.ended then
    local target = macro.map
    local hasTarget = target and target ~= "" and target ~= "N/A"
    local maxTries = hasTarget and 4 or 1
    if Match.started() then
      log("votação pulada: partida já começou (estado " .. tostring(Match.state) .. ", wave " .. tostring(Wave.current) .. ")")
    else
      local t0, lastTry = os.clock(), 0
      while not abort() and not Match.ended and not Match.started() and os.clock() - t0 < 60 do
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
    while not abort() and not Match.ended and not Match.started() and os.clock() - t1 < 90 do task.wait(0.3) end
    if abort() then return end
    if not Match.ended and not Match.started() then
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
      if Wave.current < 0 then Wave.set(0, Match.runningAt) end
      if Replayer.autoOn then startAutoSkipEnforcer(Replayer.autoOn) end
      while not abort() and not Match.ended and Wave.current < macro.startWave do Wave.sync(); task.wait(0.3) end
      if abort() then return end
      Webhook.markStart()
      local finished, processed, total, stoppedAt = Replayer.runEvents(macro)
      if abort() then
        log(string.format("replay interrompido (stop/descarregado) | eventos processados %d/%d", processed, total))
        return
      end
      if finished then
        log(string.format("todos os eventos executados (%d/%d), aguardando o fim da partida", processed, total))
        task.spawn(function()
          pcall(MaxOut.run, macro)
          if abort() or Match.ended then return end
          pcall(Spam.run, macro)
        end)
      else
        local ev = stoppedAt and macro.events[stoppedAt]
        log(string.format("a partida acabou ANTES do fim do macro: %d/%d eventos processados | parou no evento %s (%s, wave %s) | wave atual %d",
          processed, total, tostring(stoppedAt), ev and ev.type or "?", ev and tostring(ev.wave) or "?", Wave.current))
      end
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
function Replayer.cycle(macro)
  if IN_LOBBY then
    if playLimitHit() then
      Toast.show(string.format(Lang.t("maxPlay"), CONFIG.MaxPlayHours), 8)
      Replayer.stop()
      return
    end
    Toast.show(Lang.t("lobbyStart"), 3)
    Claim.tick()
    if abort() then return end
    local t0 = os.clock()
    while not Levels.passReady and os.clock() - t0 < 10 and not abort() do
      pcall(Levels.update)
      task.wait(0.5)
    end
    if abort() then return end
    if not Levels.passReady then log("passe não confirmado — seguindo sem ele") end
    pcall(Currency.update)
    Loadout.apply(macro)
    task.wait(rand(1.5, 3.5))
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
  if macro.clamped then
    log(macro.clamped .. " evento(s) da wave 0 com tempo inválido no macro (gravação antiga) — ajustados para 13.5s")
  end
  if macroUsesSkip(macro) and not Vip.owns() then
    Toast.show(Lang.t("needVip"), 7)
    Cfg.set("replay_on", "off")
    Gui.refresh(true)
    return nil
  end
  Replayer.checkSpacing(macro)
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
      if ok then fails = 0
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
--  GUI (barra lateral: Description · Record & Replay · Auto Max · Miscellaneous · Credits)
-- ============================================================
local FOOTER_Y = 340
Gui.SIDE_W, Gui.PAGE_W = 132, 408
Gui.HEADER_H = 40
Gui.DROP_Y = 188
Gui.TAB_ON = Color3.fromRGB(12, 44, 32)
Gui.ICON_ID = "rbxassetid://110713840569608"
Gui.ICON_ZOOM = 2.3
Gui.ICON_CY = 0.481
CONFIG.GuiW, CONFIG.GuiH = Gui.SIDE_W + Gui.PAGE_W, FOOTER_Y + 28
Gui.TAB_ORDER = { "desc", "rec", "max", "misc", "cred" }
Gui.TX = {
  pt = {
    tab_desc = "Description", tab_rec = "Record & Replay", tab_max = "Auto Max", tab_misc = "Miscellaneous", tab_cred = "Credits",
    snapper = "Tower Snapper",
    maxTitle = "AUTO MAX + SPAM FINAL",
    maxOn = "Auto Max (upar tudo)",
    maxPathTitle = "Caminho para maximizar",
    maxAuto = "Automático", maxP1 = "Caminho 1", maxP2 = "Caminho 2",
    spamOn = "Spam final (última wave)",
    spamTowerTitle = "Torre do spam (clique p/ trocar)",
    spamNoMacro = "Escolha um macro primeiro",
    maxHelp = "Auto Max sobe tudo na última wave no caminho escolhido. Se um caminho chegar no 3, o outro vai só até o 2 (regra do jogo). O Spam começa depois do Auto Max, num mix perto das suas torres e perto do boss, upando no mesmo caminho. Para quando a partida acaba.",
    descTitle = "EYL — Enjoy Your Life",
    descBody = "Macro de gravação e replay para Tower Defense X. Role a lista para ver o que cada função faz.",
    desc = {
      { "Macro Record", "Grava o que você faz na partida: torres colocadas, upgrades, vendas, alvo (targeting), habilidades e skip de wave. F7 começa a gravar; F8 para e salva o macro com o nome Modo + Mapa (ex.: Easy_Oil_Rig). Torres que o servidor recusar ficam fora do macro." },
      { "Macro Replay", "Escolha o macro na lista e clique PLAY. No lobby o script escolhe o mapa e entra na partida; na partida refaz cada ação no tempo certo de cada wave e, no fim, volta ao lobby e repete. Só o botão STOP encerra o replay (o F8 não para o replay). Limite de 6 horas seguidas." },
      { "Velocidade", "Os botões de velocidade da aba Record & Replay definem a velocidade do jogo durante a partida. Ela fica na configuração do script e não é gravada dentro do macro." },
      { "Auto Replace", "Quando uma torre morre, o script recoloca no mesmo lugar e refaz todos os upgrades na ordem em que foram comprados, esperando o dinheiro se precisar. Funciona na gravação e no replay. Torres de revive/rebuild esperam o tempo certo para não serem recolocadas por engano." },
      { "Auto Claim", "No lobby, resgata sozinho as recompensas do Battle Pass e as missões do passe. A linha de status na aba Miscellaneous mostra o tier atual e quantas recompensas e missões já foram resgatadas." },
      { "Fast Mode", "Modo leve: reduz efeitos e iluminação para o jogo rodar mais leve. Os anéis das torres continuam visíveis e, ao desligar, tudo é restaurado." },
      { "Tower Snapper", "Na gravação, enquanto você move o preview da torre, o script empurra o cursor para o preview não entrar no espaçamento mínimo de outra torre. Ao clicar, a posição enviada ao servidor ainda é corrigida (até 1.5 studs); se não der para corrigir, a colocação é bloqueada e um aviso aparece." },
      { "Webhook", "Cole a URL de um webhook do Discord na aba Miscellaneous e clique SAVE. Ao fim de cada partida o script envia um resumo com resultado, recompensas, moedas e tempo." },
      { "Atalhos e LOG", "F7 grava · F8 para a gravação · RightCtrl minimiza (o botão E restaura a janela). O botão LOG copia o histórico para você enviar quando precisar de ajuda. O botão PT/EN troca o idioma." },
    },
    recHelpTitle = "COMO USAR",
    recHelpBody = "1. Entre em uma partida e aperte F7 (ou o botão de gravar).\n2. Aperte F8 (ou o mesmo botão) para parar e salvar o macro.\n3. Escolha o macro na lista acima e clique PLAY.\n4. Durante o replay o botão PLAY vira STOP: clique nele para encerrar.",
    webHelp = "Cole a URL do webhook do Discord e clique SAVE. O resumo de cada partida é enviado para lá.",
    roleOwner = "Dono", roleMain = "Programador principal", roleContrib = "Contribuidor",
  },
  en = {
    tab_desc = "Description", tab_rec = "Record & Replay", tab_max = "Auto Max", tab_misc = "Miscellaneous", tab_cred = "Credits",
    snapper = "Tower Snapper",
    maxTitle = "AUTO MAX + FINAL SPAM",
    maxOn = "Auto Max (max all)",
    maxPathTitle = "Path to maximize",
    maxAuto = "Automatic", maxP1 = "Path 1", maxP2 = "Path 2",
    spamOn = "Final spam (last wave)",
    spamTowerTitle = "Spam tower (click to change)",
    spamNoMacro = "Pick a macro first",
    maxHelp = "Auto Max maxes everything on the last wave on the chosen path. If one path hits 3, the other only goes to 2 (game rule). Spam starts after Auto Max, mixed near your towers and near the boss, upgrading on the same path. Stops when the match ends.",
    descTitle = "EYL — Enjoy Your Life",
    descBody = "Recording and replay macro for Tower Defense X. Scroll the list to see what each feature does.",
    desc = {
      { "Macro Record", "Records what you do in the match: placed towers, upgrades, sells, targeting, abilities and wave skips. F7 starts recording; F8 stops and saves the macro named Mode + Map (e.g. Easy_Oil_Rig). Towers the server refuses are left out of the macro." },
      { "Macro Replay", "Pick the macro in the list and click PLAY. In the lobby the script picks the map and joins the match; in the match it redoes every action at the right time of each wave and, at the end, returns to the lobby and repeats. Only the STOP button ends the replay (F8 does not stop the replay). 6 hour limit in a row." },
      { "Speed", "The speed buttons in the Record & Replay tab set the game speed during the match. It lives in the script configuration and is not saved inside the macro." },
      { "Auto Replace", "When a tower dies, the script places it again in the same spot and redoes all upgrades in the order they were bought, waiting for cash if needed. Works while recording and while replaying. Revive/rebuild towers wait the right time so they are not re-placed by mistake." },
      { "Auto Claim", "In the lobby, it claims Battle Pass rewards and pass missions by itself. The status line in the Miscellaneous tab shows the current tier and how many rewards and missions were claimed." },
      { "Fast Mode", "Light mode: reduces effects and lighting so the game runs lighter. Tower rings stay visible and, when turned off, everything is restored." },
      { "Tower Snapper", "While recording, as you move the tower preview, the script pushes the cursor so the preview never enters another tower's minimum spacing. When you click, the position sent to the server is still corrected (up to 1.5 studs); if it cannot be fixed, the placement is blocked and a warning appears." },
      { "Webhook", "Paste a Discord webhook URL in the Miscellaneous tab and click SAVE. At the end of each match the script sends a summary with result, rewards, currency and time." },
      { "Hotkeys & LOG", "F7 records · F8 stops recording · RightCtrl minimizes (the E button restores the window). The LOG button copies the history so you can send it when you need help. The PT/EN button changes the language." },
    },
    recHelpTitle = "HOW TO USE",
    recHelpBody = "1. Join a match and press F7 (or the record button).\n2. Press F8 (or the same button) to stop and save the macro.\n3. Pick the macro in the list above and click PLAY.\n4. While replaying, PLAY becomes STOP: click it to end the replay.",
    webHelp = "Paste the Discord webhook URL and click SAVE. The summary of each match is sent there.",
    roleOwner = "Owner", roleMain = "Main Programmer", roleContrib = "Contributor",
  },
}
function Gui.tx(k)
  local t = Gui.TX[Lang.code] or Gui.TX.pt
  return t[k] or Gui.TX.pt[k] or k
end
function Gui.descList()
  local t = Gui.TX[Lang.code] or Gui.TX.pt
  return t.desc or Gui.TX.pt.desc
end
Gui.CREDITS = {
  { "deltanasia", "roleOwner" },
  { "Claude", "roleMain" },
  { "RAXS0", "roleContrib" },
}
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
function Gui.addFx(btn, r)
  pcall(function() btn.AutoButtonColor = false end)
  local ov = mk("Frame", {
    Name = "Fx", Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1),
    BackgroundTransparency = 1, BorderSizePixel = 0, Active = false, ZIndex = (btn.ZIndex or 1) + 1,
  }, btn)
  corner(ov, r or 6)
  local info = TweenInfo.new(0.12)
  local function set(t)
    pcall(function() TweenService:Create(ov, info, { BackgroundTransparency = t }):Play() end)
  end
  btn.MouseEnter:Connect(function() set(0.9) end)
  btn.MouseLeave:Connect(function() set(1) end)
  btn.MouseButton1Down:Connect(function() set(0.78) end)
  btn.MouseButton1Up:Connect(function() set(0.9) end)
end
local function setToggleUI(t, on)
  if not t then return end
  t.state = on
  TweenService:Create(t.pill, TweenInfo.new(0.15), { BackgroundColor3 = on and THEME.accent or THEME.off }):Play()
  TweenService:Create(t.knob, TweenInfo.new(0.15), {
    Position = on and UDim2.new(0, 20, 0, 2) or UDim2.new(0, 2, 0, 2),
    BackgroundColor3 = on and THEME.accentText or THEME.sub,
  }):Play()
  if t.label then t.label.TextColor3 = on and THEME.text or THEME.sub end
end
local function makeToggle(parent, x, y, w, text, h)
  h = h or 34
  local holder = mk("TextButton", {
    Position = UDim2.new(0, x, 0, y), Size = UDim2.new(0, w, 0, h),
    BackgroundColor3 = THEME.panel2, BorderSizePixel = 0, AutoButtonColor = false, Text = "",
  }, parent)
  corner(holder, 8)
  mk("UIStroke", { Color = THEME.border, Thickness = 1 }, holder)
  local pill = mk("Frame", { Position = UDim2.new(0, 10, 0, math.floor((h - 22) / 2)), Size = UDim2.new(0, 40, 0, 22), BackgroundColor3 = THEME.off, BorderSizePixel = 0 }, holder)
  corner(pill, 11)
  local knob = mk("Frame", { Position = UDim2.new(0, 2, 0, 2), Size = UDim2.new(0, 18, 0, 18), BackgroundColor3 = THEME.sub, BorderSizePixel = 0 }, pill)
  corner(knob, 9)
  local lbl = mk("TextLabel", {
    Position = UDim2.new(0, 58, 0, 0), Size = UDim2.new(1, -64, 1, 0), BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = THEME.sub,
    TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = text,
  }, holder)
  Gui.addFx(holder, 8)
  return { holder = holder, pill = pill, knob = knob, label = lbl, state = false }
end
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
    if not moved and delta.Magnitude < 4 then return end
    moved = true
    local nx, ny = clampFn(startPos.X + delta.X, startPos.Y + delta.Y)
    target.Position = UDim2.new(0, nx, 0, ny)
  end))
end
local function makeMacroRow(parent, index, name)
  local btn = mk("TextButton", {
    Name = "Row_" .. tostring(index), Size = UDim2.new(1, -6, 0, 32),
    BackgroundColor3 = THEME.panel3, BorderSizePixel = 0, AutoButtonColor = true, LayoutOrder = index,
    Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = THEME.text,
    TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    Text = "  " .. (name:gsub("%.txt$", "")),
  }, parent)
  corner(btn, 7)
  btn.MouseButton1Click:Connect(function() Gui.selectMacro(name) end)
  return { btn = btn }
end
function Gui.copyLog()
  local text = table.concat(LOGBUF, "\n")
  local clip = setclipboard or toclipboard
  if clip then
    local ok = pcall(clip, text)
    if ok then Toast.show(string.format(Lang.t("logCopied"), #LOGBUF), 3); return end
  end
  if HAS_FS and writefile then
    if not isfolder(CONFIG.SaveFolder) then pcall(makefolder, CONFIG.SaveFolder) end
    local ok = pcall(writefile, CONFIG.LogFile, text)
    if ok then Toast.show(Lang.t("logSaved"), 4); return end
  end
  Toast.show(Lang.t("logFail"), 4)
end
function Gui.setTab(key)
  local r = Gui.refs
  if not (r and r.pages and r.pages[key]) then return end
  if key ~= "rec" and Gui.macrosOpen then Gui.toggleMacros() end
  Gui.tab = key
  for k, pg in pairs(r.pages) do pg.Visible = (k == key) end
  for k, b in pairs(r.tabBtns) do
    local on = (k == key)
    b.BackgroundColor3 = on and Gui.TAB_ON or THEME.panel2
    b.TextColor3 = on and THEME.accent or THEME.sub
    local bar = b:FindFirstChild("Bar")
    if bar then bar.Visible = on end
  end
  Cfg.set("tab", key)
end
function Gui.macroTowerNames()
  local out, seen = {}, {}
  local name = Gui.selected
  if not name then return out end
  local content = Store.read(name)
  if not content then return out end
  local ok, macro = pcall(Store.parse, content)
  if not ok or not macro or not macro.events then return out end
  for _, ev in ipairs(macro.events) do
    if ev.type == "PLACE" and ev.name and not seen[ev.name] then
      seen[ev.name] = true
      out[#out + 1] = tostring(ev.name)
    end
  end
  return out
end
function Gui.cycleSpamTower()
  local list = Gui.macroTowerNames()
  if #list == 0 then Toast.show(Gui.tx("spamNoMacro"), 2.5); return end
  local cur = tostring(Cfg.get("spam_tower", ""))
  local idx = 0
  for i, nm in ipairs(list) do if nm == cur then idx = i; break end end
  local nxt = list[(idx % #list) + 1]
  Cfg.set("spam_tower", nxt)
  log("spam final: torre escolhida — " .. tostring(nxt))
  Gui.refresh(true)
end
function Gui.build()
  local SIDE, PAGE, HH = Gui.SIDE_W, Gui.PAGE_W, Gui.HEADER_H
  local sg = mk("ScreenGui", {
    Name = randName(), ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 9999,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
  })
  mountGui(sg)
  Gui.screen = sg
  local root = mk("Frame", {
    Name = "Root", Position = UDim2.new(0, 12, 0, 70), Size = UDim2.new(0, CONFIG.GuiW, 0, CONFIG.GuiH),
    BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Visible = false, ZIndex = 1,
  }, sg)
  Gui.root = root
  corner(root, 12)
  mk("UIGradient", {
    Color = ColorSequence.new(Color3.fromRGB(20, 22, 26), Color3.fromRGB(3, 3, 5)), Rotation = 90,
  }, root)
  mk("UIStroke", { Color = THEME.accent, Thickness = 1, Transparency = 0.72 }, root)
  local header = mk("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, HH), BackgroundColor3 = THEME.panel2, BorderSizePixel = 0 }, root)
  corner(header, 12)
  mk("Frame", { Name = "HeaderFill", Position = UDim2.new(0, 0, 1, -12), Size = UDim2.new(1, 0, 0, 12), BackgroundColor3 = THEME.panel2, BorderSizePixel = 0 }, header)
  mk("Frame", {
    Name = "HeaderLine", Position = UDim2.new(0, 0, 0, HH), Size = UDim2.new(1, 0, 0, 1),
    BackgroundColor3 = THEME.accent, BackgroundTransparency = 0.8, BorderSizePixel = 0,
  }, root)
  local drag = mk("Frame", { Name = "Drag", Size = UDim2.new(1, -160, 1, 0), BackgroundTransparency = 1, Active = true }, header)
  makeDraggable(drag, root, function(x, y)
    local vp = viewport()
    return clamp(x, -CONFIG.GuiW + 90, vp.X - 90), clamp(y, 0, vp.Y - 44)
  end, function(moved) if moved then Gui.userMoved = true end end)
  local title = mk("TextLabel", {
    Position = UDim2.new(0, 16, 0, 9), Size = UDim2.new(0, 220, 0, 22), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = THEME.text,
    TextXAlignment = Enum.TextXAlignment.Left, Text = Lang.t("title"),
  }, header)
  local function headerBtn(text, xOff, w, color)
    local b = mk("TextButton", {
      Position = UDim2.new(1, xOff, 0, 7), Size = UDim2.new(0, w, 0, 26), BackgroundColor3 = THEME.panel3,
      BorderSizePixel = 0, AutoButtonColor = false, Font = Enum.Font.GothamBold, TextSize = 12,
      TextColor3 = color or THEME.text, Text = text,
    }, header)
    corner(b, 7)
    Gui.addFx(b, 7)
    return b
  end
  local logBtn = headerBtn("LOG", -148, 36)
  logBtn.TextSize = 10
  local langBtn = headerBtn(string.upper(Lang.code), -106, 28)
  local minBtn = headerBtn("—", -72, 28)
  local closeBtn = headerBtn("X", -38, 28, THEME.danger)
  local sidebar = mk("Frame", {
    Name = "Side", Position = UDim2.new(0, 0, 0, HH + 1), Size = UDim2.new(0, SIDE, 1, -(HH + 1)), BackgroundTransparency = 1,
  }, root)
  mk("Frame", {
    Name = "Divider", Position = UDim2.new(0, SIDE, 0, HH + 12), Size = UDim2.new(0, 1, 1, -(HH + 12 + 36)),
    BackgroundColor3 = THEME.border, BorderSizePixel = 0,
  }, root)
  local tabBtns = {}
  for i, key in ipairs(Gui.TAB_ORDER) do
    local b = mk("TextButton", {
      Name = "Tab_" .. key, Position = UDim2.new(0, 10, 0, 12 + (i - 1) * 46), Size = UDim2.new(0, SIDE - 20, 0, 38),
      BackgroundColor3 = THEME.panel2, BorderSizePixel = 0, AutoButtonColor = false,
      Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = THEME.sub,
      TextTruncate = Enum.TextTruncate.AtEnd, Text = Gui.tx("tab_" .. key),
    }, sidebar)
    corner(b, 9)
    local bar = mk("Frame", {
      Name = "Bar", Position = UDim2.new(0, 4, 0.5, -9), Size = UDim2.new(0, 3, 0, 18),
      BackgroundColor3 = THEME.accent, BorderSizePixel = 0, Visible = false,
    }, b)
    corner(bar, 2)
    Gui.addFx(b, 9)
    b.MouseButton1Click:Connect(function() Gui.setTab(key) end)
    tabBtns[key] = b
  end
  local pages = {}
  local function mkPage(key)
    local pg = mk("Frame", {
      Name = "Page_" .. key, Position = UDim2.new(0, SIDE, 0, HH + 1), Size = UDim2.new(0, PAGE, 1, -(HH + 1)),
      BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false,
    }, root)
    pages[key] = pg
    return pg
  end
  local pDesc, pRec, pMax, pMisc, pCred = mkPage("desc"), mkPage("rec"), mkPage("max"), mkPage("misc"), mkPage("cred")
  local descScroll = mk("ScrollingFrame", {
    Name = "DescScroll", Position = UDim2.new(0, 14, 0, 10), Size = UDim2.new(0, PAGE - 28, 0, FOOTER_Y - HH - 18),
    BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = THEME.accent,
    CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
  }, pDesc)
  descScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
  mk("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, descScroll)
  local function descCard(order, titleText, bodyText, titleSize, titleColor)
    local card = mk("Frame", {
      Size = UDim2.new(1, -10, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
      BackgroundColor3 = THEME.panel2, BorderSizePixel = 0, LayoutOrder = order,
    }, descScroll)
    corner(card, 9)
    mk("UIStroke", { Color = THEME.border, Thickness = 1 }, card)
    mk("UIPadding", {
      PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 10),
      PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
    }, card)
    mk("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, card)
    local t = mk("TextLabel", {
      Size = UDim2.new(1, 0, 0, (titleSize or 12) + 6), BackgroundTransparency = 1, LayoutOrder = 1,
      Font = Enum.Font.GothamBold, TextSize = titleSize or 12, TextColor3 = titleColor or THEME.accent,
      TextXAlignment = Enum.TextXAlignment.Left, Text = titleText,
    }, card)
    local b = mk("TextLabel", {
      Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2,
      Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = THEME.text, TextWrapped = true,
      TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Text = bodyText,
    }, card)
    return t, b
  end
  local descTitle, descBody = descCard(0, Gui.tx("descTitle"), Gui.tx("descBody"), 15, THEME.text)
  local descCards = {}
  for i, d in ipairs(Gui.descList()) do
    local t, b = descCard(i, d[1], d[2], 12)
    descCards[i] = { t = t, b = b }
  end
  local status = mk("TextLabel", {
    Position = UDim2.new(0, 14, 0, 12), Size = UDim2.new(0, 120, 0, 38), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = THEME.sub,
    TextXAlignment = Enum.TextXAlignment.Left, Text = "● " .. Lang.t("statusIdle"),
  }, pRec)
  local waveLbl = mk("TextLabel", {
    Position = UDim2.new(0, 138, 0, 12), Size = UDim2.new(0, 110, 0, 38), BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = THEME.text,
    TextXAlignment = Enum.TextXAlignment.Left, Text = Lang.t("wave") .. ": N/A",
  }, pRec)
  local recBtn = mk("TextButton", {
    Position = UDim2.new(0, 254, 0, 12), Size = UDim2.new(0, 140, 0, 38), BackgroundColor3 = THEME.accent,
    BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = THEME.accentText, Text = Lang.t("rec"),
  }, pRec)
  corner(recBtn, 9)
  Gui.addFx(recBtn, 9)
  local speedTitle = mk("TextLabel", {
    Position = UDim2.new(0, 14, 0, 64), Size = UDim2.new(0, 140, 0, 16), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = THEME.sub,
    TextXAlignment = Enum.TextXAlignment.Left, Text = Lang.t("speedTitle"),
  }, pRec)
  local speedCur = mk("TextLabel", {
    Position = UDim2.new(0, 274, 0, 64), Size = UDim2.new(0, 120, 0, 16), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = THEME.accent,
    TextXAlignment = Enum.TextXAlignment.Right, Text = "OFF",
  }, pRec)
  local speedBtns = {}
  for i, opt in ipairs(CONFIG.SpeedOptions) do
    local x = ({ 14, 144, 274 })[i]
    local b = mk("TextButton", {
      Position = UDim2.new(0, x, 0, 84), Size = UDim2.new(0, 120, 0, 38), BackgroundColor3 = THEME.panel2,
      BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = THEME.text, Text = opt,
    }, pRec)
    corner(b, 9)
    Gui.addFx(b, 9)
    speedBtns[i] = b
    b.MouseButton1Click:Connect(function()
      Speed.mode = Speed.sanitize(opt)
      Cfg.set("speed", Speed.mode)
      Gui.refresh(true)
      task.spawn(Speed.setMode, opt)
    end)
  end
  local macrosBtn = mk("TextButton", {
    Position = UDim2.new(0, 14, 0, 138), Size = UDim2.new(0, 296, 0, 36), BackgroundColor3 = THEME.panel2,
    BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = THEME.text,
    TextTruncate = Enum.TextTruncate.AtEnd, Text = Lang.t("macrosTitle") .. "   v",
  }, pRec)
  corner(macrosBtn, 9)
  mk("UIStroke", { Color = THEME.border, Thickness = 1 }, macrosBtn)
  Gui.addFx(macrosBtn, 9)
  local playBtn = mk("TextButton", {
    Position = UDim2.new(0, 318, 0, 138), Size = UDim2.new(0, 76, 0, 36), BackgroundColor3 = THEME.accent,
    BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = THEME.accentText, Text = Lang.t("play"),
  }, pRec)
  corner(playBtn, 9)
  Gui.addFx(playBtn, 9)
  local helpCard = mk("Frame", {
    Position = UDim2.new(0, 14, 0, Gui.DROP_Y), Size = UDim2.new(0, 380, 0, 104),
    BackgroundColor3 = THEME.panel2, BorderSizePixel = 0,
  }, pRec)
  corner(helpCard, 9)
  mk("UIStroke", { Color = THEME.border, Thickness = 1 }, helpCard)
  local recHelpTitle = mk("TextLabel", {
    Position = UDim2.new(0, 12, 0, 10), Size = UDim2.new(0, 356, 0, 16), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = THEME.accent,
    TextXAlignment = Enum.TextXAlignment.Left, Text = Gui.tx("recHelpTitle"),
  }, helpCard)
  local recHelpBody = mk("TextLabel", {
    Position = UDim2.new(0, 12, 0, 32), Size = UDim2.new(0, 356, 0, 64), BackgroundTransparency = 1,
    Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = THEME.sub, TextWrapped = true, LineHeight = 1.35,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    Text = Gui.tx("recHelpBody"),
  }, helpCard)
  local macroDrop = mk("Frame", {
    Name = "MacroDrop", Position = UDim2.new(0, 14, 0, Gui.DROP_Y), Size = UDim2.new(0, 380, 0, 0),
    BackgroundColor3 = THEME.panel2, BorderSizePixel = 0, Visible = false, ClipsDescendants = true,
  }, pRec)
  corner(macroDrop, 9)
  mk("UIStroke", { Color = THEME.accent, Thickness = 1, Transparency = 0.6 }, macroDrop)
  local macroScroll = mk("ScrollingFrame", {
    Position = UDim2.new(0, 4, 0, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1,
    BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = THEME.accent,
    CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
  }, macroDrop)
  macroScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
  mk("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, macroScroll)
  -- ===== aba Auto Max =====
  local maxTitle = mk("TextLabel", {
    Position = UDim2.new(0, 14, 0, 12), Size = UDim2.new(0, 380, 0, 16), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = THEME.accent,
    TextXAlignment = Enum.TextXAlignment.Left, Text = Gui.tx("maxTitle"),
  }, pMax)
  local tMax = makeToggle(pMax, 14, 36, 183, Gui.tx("maxOn"), 48)
  local tSpam = makeToggle(pMax, 211, 36, 183, Gui.tx("spamOn"), 48)
  local pathTitle = mk("TextLabel", {
    Position = UDim2.new(0, 14, 0, 94), Size = UDim2.new(0, 380, 0, 16), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = THEME.sub,
    TextXAlignment = Enum.TextXAlignment.Left, Text = Gui.tx("maxPathTitle"),
  }, pMax)
  local pathBtns = {}
  for i, mode in ipairs({ "auto", "1", "2" }) do
    local x = ({ 14, 144, 274 })[i]
    local txt = mode == "auto" and Gui.tx("maxAuto") or Gui.tx(mode == "1" and "maxP1" or "maxP2")
    local b = mk("TextButton", {
      Position = UDim2.new(0, x, 0, 114), Size = UDim2.new(0, 120, 0, 38), BackgroundColor3 = THEME.panel2,
      BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = THEME.text, Text = txt,
    }, pMax)
    corner(b, 9)
    Gui.addFx(b, 9)
    pathBtns[mode] = b
    b.MouseButton1Click:Connect(function()
      Cfg.set("maxout_path", mode)
      log("nível máximo: caminho escolhido — " .. (mode == "auto" and "automático" or ("caminho " .. mode)))
      Gui.refresh(true)
    end)
  end
  local spamTowerLbl = mk("TextLabel", {
    Position = UDim2.new(0, 14, 0, 162), Size = UDim2.new(0, 380, 0, 16), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = THEME.sub,
    TextXAlignment = Enum.TextXAlignment.Left, Text = Gui.tx("spamTowerTitle"),
  }, pMax)
  local spamTowerBtn = mk("TextButton", {
    Position = UDim2.new(0, 14, 0, 182), Size = UDim2.new(0, 380, 0, 36), BackgroundColor3 = THEME.panel2,
    BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = THEME.text,
    TextTruncate = Enum.TextTruncate.AtEnd, Text = "...",
  }, pMax)
  corner(spamTowerBtn, 9)
  mk("UIStroke", { Color = THEME.border, Thickness = 1 }, spamTowerBtn)
  Gui.addFx(spamTowerBtn, 9)
  spamTowerBtn.MouseButton1Click:Connect(function() Gui.cycleSpamTower() end)
  local maxHelp = mk("TextLabel", {
    Position = UDim2.new(0, 16, 0, 228), Size = UDim2.new(0, 376, 0, 60), BackgroundTransparency = 1,
    Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = THEME.sub, TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    Text = Gui.tx("maxHelp"),
  }, pMax)
  -- ===== aba Miscellaneous =====
  local tReplace = makeToggle(pMisc, 14, 14, 183, Lang.t("autoReplace"), 48)
  local tClaim = makeToggle(pMisc, 211, 14, 183, Lang.t("autoClaim"), 48)
  local tFast = makeToggle(pMisc, 14, 70, 183, Lang.t("fastMode"), 48)
  local tSnap = makeToggle(pMisc, 211, 70, 183, Gui.tx("snapper"), 48)
  local claimLbl = mk("TextLabel", {
    Position = UDim2.new(0, 16, 0, 132), Size = UDim2.new(0, 376, 0, 18), BackgroundTransparency = 1,
    Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = THEME.sub,
    TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "",
  }, pMisc)
  local webLabel = mk("TextLabel", {
    Position = UDim2.new(0, 14, 0, 170), Size = UDim2.new(0, 200, 0, 16), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = THEME.accent,
    TextXAlignment = Enum.TextXAlignment.Left, Text = Lang.t("webhookTitle"),
  }, pMisc)
  local webFrame = mk("Frame", {
    Position = UDim2.new(0, 14, 0, 194), Size = UDim2.new(0, 296, 0, 44),
    BackgroundColor3 = THEME.panel2, BorderSizePixel = 0, ClipsDescendants = true,
  }, pMisc)
  corner(webFrame, 8)
  mk("UIStroke", { Color = THEME.border, Thickness = 1 }, webFrame)
  local webBox = mk("TextBox", {
    Position = UDim2.new(0, 10, 0, 0), Size = UDim2.new(1, -20, 1, 0), BackgroundTransparency = 1,
    Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = THEME.text, PlaceholderColor3 = THEME.sub,
    PlaceholderText = "https://discord.com/api/webhooks/...", Text = Webhook.getUrl(),
    ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
  }, webFrame)
  local saveBtn = mk("TextButton", {
    Position = UDim2.new(0, 318, 0, 194), Size = UDim2.new(0, 76, 0, 44), BackgroundColor3 = THEME.accent,
    BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = THEME.accentText, Text = Lang.t("save"),
  }, pMisc)
  corner(saveBtn, 8)
  Gui.addFx(saveBtn, 8)
  local webHelp = mk("TextLabel", {
    Position = UDim2.new(0, 16, 0, 252), Size = UDim2.new(0, 376, 0, 34), BackgroundTransparency = 1,
    Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = THEME.sub, TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    Text = Gui.tx("webHelp"),
  }, pMisc)
  local credRows = {}
  for i, c in ipairs(Gui.CREDITS) do
    local y = 14 + (i - 1) * 96
    local card = mk("Frame", {
      Position = UDim2.new(0, 14, 0, y), Size = UDim2.new(0, 380, 0, 84),
      BackgroundColor3 = THEME.panel2, BorderSizePixel = 0,
    }, pCred)
    corner(card, 9)
    mk("UIStroke", { Color = THEME.border, Thickness = 1 }, card)
    mk("TextLabel", {
      Position = UDim2.new(0, 16, 0, 16), Size = UDim2.new(0, 348, 0, 28), BackgroundTransparency = 1,
      Font = Enum.Font.GothamBold, TextSize = 18, TextColor3 = THEME.accent,
      TextXAlignment = Enum.TextXAlignment.Left, Text = c[1],
    }, card)
    credRows[i] = mk("TextLabel", {
      Position = UDim2.new(0, 16, 0, 50), Size = UDim2.new(0, 348, 0, 18), BackgroundTransparency = 1,
      Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = THEME.sub,
      TextXAlignment = Enum.TextXAlignment.Left, Text = Gui.tx(c[2]),
    }, card)
  end
  local footer = mk("TextLabel", {
    Position = UDim2.new(0, SIDE + 14, 0, FOOTER_Y), Size = UDim2.new(0, 380, 0, 18), BackgroundTransparency = 1,
    Font = Enum.Font.Gotham, TextSize = 10, TextColor3 = THEME.sub,
    TextXAlignment = Enum.TextXAlignment.Center, Text = Lang.t("footer"),
  }, root)
  local BTN = math.max(20, math.floor(CONFIG.EButtonSize))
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
    Font = Enum.Font.GothamBold, TextSize = math.floor(BTN * 0.66), TextColor3 = THEME.accent, Text = "E",
    Visible = false, ZIndex = 10, ClipsDescendants = true,
  }, sg)
  corner(restore, 8)
  mk("UIStroke", { Color = THEME.accent, Thickness = 2, Transparency = 0.4 }, restore)
  local icon = mk("ImageLabel", {
    Name = "Icon", BackgroundTransparency = 1, BorderSizePixel = 0, Active = false,
    AnchorPoint = Vector2.new(0.5, Gui.ICON_CY), Position = UDim2.new(0.5, 0, 0.5, 0),
    Size = UDim2.new(Gui.ICON_ZOOM, 0, Gui.ICON_ZOOM, 0), Image = Gui.ICON_ID,
    ScaleType = Enum.ScaleType.Stretch, ZIndex = 11,
  }, restore)
  task.delay(6, function()
    if UNLOADED then return end
    local ok, loaded = pcall(function() return icon.IsLoaded end)
    if ok and loaded then log("ícone do botão E: carregado")
    else log("ícone do botão E: NÃO carregou — o botão mostra o E em texto (o ID pode ser de Decal; mande o ID da Image)") end
  end)
  Gui.restoreBtn = restore
  makeDraggable(restore, restore, clampBtn, function(moved)
    if moved then Cfg.set("lbtn", math.floor(restore.Position.X.Offset) .. "," .. math.floor(restore.Position.Y.Offset))
    elseif Gui.minimized then Gui.toggleMinimize() end
  end)
  Gui.refs = {
    title = title, logBtn = logBtn, langBtn = langBtn, minBtn = minBtn, closeBtn = closeBtn,
    status = status, wave = waveLbl, recBtn = recBtn,
    toggles = { replace = tReplace, fast = tFast, claim = tClaim, snap = tSnap },
    claim = claimLbl,
    speedTitle = speedTitle, speedCur = speedCur, speedBtns = speedBtns,
    maxTitle = maxTitle, tMax = tMax, tSpam = tSpam, pathTitle = pathTitle, pathBtns = pathBtns,
    spamTowerLbl = spamTowerLbl, spamTowerBtn = spamTowerBtn, maxHelp = maxHelp,
    webLabel = webLabel, webBox = webBox, saveBtn = saveBtn, webHelp = webHelp,
    macrosBtn = macrosBtn, playBtn = playBtn, macroDrop = macroDrop, macroScroll = macroScroll, footer = footer,
    pages = pages, tabBtns = tabBtns, descTitle = descTitle, descBody = descBody, descCards = descCards,
    credRows = credRows, recHelpTitle = recHelpTitle, recHelpBody = recHelpBody,
  }
  closeBtn.MouseButton1Click:Connect(function() pcall(unload, true) end)
  minBtn.MouseButton1Click:Connect(function() Gui.toggleMinimize() end)
  logBtn.MouseButton1Click:Connect(function() pcall(Gui.copyLog) end)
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
  tClaim.holder.MouseButton1Click:Connect(function()
    Claim.enabled = not Claim.enabled
    Cfg.set("autoclaim", Claim.enabled and "on" or "off")
    Claim.idleStatus()
    Gui.refresh(true)
  end)
  tSnap.holder.MouseButton1Click:Connect(function()
    CONFIG.Snapper = CONFIG.Snapper or {}
    CONFIG.Snapper.Enabled = not CONFIG.Snapper.Enabled
    Cfg.set("snapper", CONFIG.Snapper.Enabled and "on" or "off")
    log("Tower Snapper " .. (CONFIG.Snapper.Enabled and "ligado" or "desligado"))
    Gui.refresh(true)
  end)
  tMax.holder.MouseButton1Click:Connect(function()
    local on = not MaxOut.isOn()
    Cfg.set("maxout_on", on and "on" or "off")
    log("Auto Max " .. (on and "ligado" or "desligado"))
    Gui.refresh(true)
  end)
  tSpam.holder.MouseButton1Click:Connect(function()
    local on = not Spam.isOn()
    Cfg.set("spam_on", on and "on" or "off")
    log("Spam final " .. (on and "ligado" or "desligado"))
    Gui.refresh(true)
  end)
  saveBtn.MouseButton1Click:Connect(function()
    Webhook.setUrl(webBox.Text)
    Toast.show(Lang.t("webSaved"), 2)
  end)
  macrosBtn.MouseButton1Click:Connect(function() Gui.toggleMacros() end)
  playBtn.MouseButton1Click:Connect(function()
    if Replayer.active then Replayer.stop()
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
  local savedTab = tostring(Cfg.get("tab", "desc"))
  Gui.setTab(pages[savedTab] and savedTab or "desc")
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
  return clamp(n * 36 + 8, 46, 150)
end
function Gui.applyLayout(animate)
  local r = Gui.refs
  if not (Gui.root and r and r.macroDrop and r.footer) then return end
  local open = Gui.macrosOpen
  local dh = open and Gui.dropHeight() or 0
  local extra = 0
  if open then extra = math.max(0, Gui.HEADER_H + 1 + Gui.DROP_Y + dh + 8 - FOOTER_Y) end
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
    TweenService:Create(r.footer, info, { Position = UDim2.new(0, Gui.SIDE_W + 14, 0, FOOTER_Y + extra) }):Play()
    TweenService:Create(r.macroDrop, info, { Size = UDim2.new(0, 380, 0, dh) }):Play()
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
  r.webHelp.Text = Gui.tx("webHelp")
  r.saveBtn.Text = Lang.t("save")
  r.footer.Text = Lang.t("footer")
  r.speedTitle.Text = Lang.t("speedTitle")
  r.toggles.replace.label.Text = Lang.t("autoReplace")
  r.toggles.fast.label.Text = Lang.t("fastMode")
  r.toggles.claim.label.Text = Lang.t("autoClaim")
  r.toggles.snap.label.Text = Gui.tx("snapper")
  r.maxTitle.Text = Gui.tx("maxTitle")
  r.tMax.label.Text = Gui.tx("maxOn")
  r.tSpam.label.Text = Gui.tx("spamOn")
  r.pathTitle.Text = Gui.tx("maxPathTitle")
  if r.pathBtns.auto then r.pathBtns.auto.Text = Gui.tx("maxAuto") end
  if r.pathBtns["1"] then r.pathBtns["1"].Text = Gui.tx("maxP1") end
  if r.pathBtns["2"] then r.pathBtns["2"].Text = Gui.tx("maxP2") end
  r.spamTowerLbl.Text = Gui.tx("spamTowerTitle")
  r.maxHelp.Text = Gui.tx("maxHelp")
  for i, opt in ipairs(CONFIG.SpeedOptions) do
    if r.speedBtns[i] then r.speedBtns[i].Text = opt end
  end
  for k, b in pairs(r.tabBtns) do b.Text = Gui.tx("tab_" .. k) end
  r.descTitle.Text = Gui.tx("descTitle")
  r.descBody.Text = Gui.tx("descBody")
  local list = Gui.descList()
  for i, c in ipairs(r.descCards or {}) do
    local d = list[i]
    if d then c.t.Text, c.b.Text = d[1], d[2] end
  end
  r.recHelpTitle.Text = Gui.tx("recHelpTitle")
  r.recHelpBody.Text = Gui.tx("recHelpBody")
  for i, c in ipairs(Gui.CREDITS) do
    if r.credRows[i] then r.credRows[i].Text = Gui.tx(c[2]) end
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
  setToggleUI(r.toggles.claim, Claim.enabled)
  setToggleUI(r.toggles.snap, (CONFIG.Snapper and CONFIG.Snapper.Enabled) == true)
  r.claim.Text = Claim.statusText()
  for i, opt in ipairs(CONFIG.SpeedOptions) do
    local b = r.speedBtns[i]
    if b then
      local active = (Speed.mode == opt)
      b.BackgroundColor3 = active and THEME.accent or THEME.panel2
      b.TextColor3 = active and THEME.accentText or THEME.text
    end
  end
  r.speedCur.Text = Speed.mode
  if r.tMax then setToggleUI(r.tMax, MaxOut.isOn()) end
  if r.tSpam then setToggleUI(r.tSpam, Spam.isOn()) end
  if r.pathBtns then
    local cur = MaxOut.getPathMode()
    for mode, b in pairs(r.pathBtns) do
      local on = (mode == cur)
      b.BackgroundColor3 = on and THEME.accent or THEME.panel2
      b.TextColor3 = on and THEME.accentText or THEME.text
    end
  end
  if r.spamTowerBtn then
    local cur = tostring(Cfg.get("spam_tower", ""))
    if cur == "" then
      local list = Gui.macroTowerNames()
      if #list > 0 then cur = list[1] .. " (toque p/ trocar)"
      else cur = Gui.tx("spamNoMacro") end
    end
    r.spamTowerBtn.Text = cur
  end
  Gui.updateRows()
end

-- ============================================================
--  HOTKEYS (F7 gravar · F8 parar · RightCtrl minimizar)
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
  if G.TDX_SPY then
    G.TDX_SPY.fn = nil
    G.TDX_SPY.pre = nil
    G.TDX_SPY.active = false
  end
  pcall(function() Replayer.stopFlag, Replayer.active = true, false end)
  if clearResume then pcall(Cfg.set, "replay_on", "off") end
  pcall(function() Fast.disable(true, true, true) end)
  for _, c in ipairs(CONNECTIONS) do pcall(function() c:Disconnect() end) end
  CONNECTIONS = {}
  pcall(function() CAS:UnbindAction(HK_NAME) end)
  for _, g in ipairs(GUIS) do pcall(function() g:Destroy() end) end
  GUIS = {}
  pcall(function() Wave.bind:Destroy() end)
  pcall(function() Cash.bind:Destroy() end)
  pcall(function() Net.upBind:Destroy() end)
  G.TDX_UNLOAD = nil
end
G.TDX_UNLOAD = function() unload(false) end
local booted = false
local function init()
  if booted then return end
  booted = true
  Cfg.load()
  Webhook.load()
  Lang.load()
  Reg.loadLearned()
  Toast.build()
  Toast.start()
  AutoReplace.enabled = (Cfg.get("autoreplace", "on") == "on")
  Claim.enabled = (Cfg.get("autoclaim", "on") == "on")
  Claim.idleStatus()
  CONFIG.Snapper = CONFIG.Snapper or {}
  local sv = tostring(Cfg.get("snapper", ""))
  if sv == "on" then CONFIG.Snapper.Enabled = true elseif sv == "off" then CONFIG.Snapper.Enabled = false end
  Speed.mode = Speed.sanitize(Cfg.get("speed", "OFF"))
  local as = tostring(Cfg.get("autoskip", ""))
  if as == "on" then AutoSkip.last = true elseif as == "off" then AutoSkip.last = false end
  if tostring(Cfg.get("maxout_on", "")) == "" then
    local d = true
    if CONFIG.MaxOut.Enabled == false then d = false end
    Cfg.set("maxout_on", d and "on" or "off")
  end
  if tostring(Cfg.get("maxout_path", "")) == "" then Cfg.set("maxout_path", "auto") end
  if tostring(Cfg.get("spam_on", "")) == "" then Cfg.set("spam_on", "off") end
  Recorder.installSpy()
  track(game:GetService("RunService").Heartbeat:Connect(function()
    if Recorder.active then pcall(Recorder.pullStep) end
  end))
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
      task.wait(3)
      while not UNLOADED do
        pcall(Levels.update)
        pcall(Currency.update)
        task.wait(5)
      end
    end)
    task.spawn(function()
      task.wait(AC.StartDelay)
      while not UNLOADED do
        Claim.tick()
        task.wait(AC.Interval + math.random() * AC.Jitter)
      end
    end)
  end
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
init()
-- >>> FIM DA PARTE 3/3 <<<
