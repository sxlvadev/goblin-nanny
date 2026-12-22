-- Goblin Nanny: modo Alt+Tab (chama o jogador de volta), sons por função e escolha de modo
local ADDON, ns = ...
local L, ui = ns.L, ns.ui
local baba, janelas, paginas = ui.baba, ui.janelas, ui.paginas
local botao, texto, arte = ui.botao, ui.texto, ui.arte
local COR, TINTA, VINHO, AREIA = ui.COR, ui.TINTA, ui.VINHO, ui.AREIA

local function DB() return GoblinNannyDB end

---------------------------------------------------------------------------
-- Sons: cada função tem o seu; 0 = nenhum
---------------------------------------------------------------------------
local SONS = {
  { 9378, "SN_FLAG" }, { 8959, "SN_RAID" }, { 12867, "SN_ALARM" }, { 12889, "SN_ALARM2" }, { 18871, "SN_CLOCK" }, { 7994, "SN_ANVIL" },
  { 862, "SN_BAG" }, { 878, "SN_QUEST" }, { 3175, "SN_PING" }, { 10590, "SN_JEWEL" }, { 18019, "SN_SOFT" }, { 0, "SN_NONE" },
}
local PADRAO = {
  pull = 9378, parado = 12867, pausa = 18871, reparo = 7994, bolsa = 862, quest = 878,
  voo = 3175, fabrica = 10590, vida = 18019, apanha = 9378, caindo = 12889,
  chamado = 0, -- grupo, convite e sussurro: o próprio jogo já toca o dele
}
local FORTES = { pull = true, parado = true, apanha = true, caindo = true }

local function somDe(funcao)
  local s = DB().sons
  return s and s[funcao] or PADRAO[funcao] or 0
end

function ns.tocar(funcao)
  local id = somDe(funcao)
  if not DB().sonsOn or id == 0 then return end
  local ok, tocou = pcall(PlaySound, id, "Master")
  if not (ok and tocou) then -- esse som não existe neste cliente: usa um que sempre existe
    PlaySound(FORTES[funcao] and (SOUNDKIT.RAID_WARNING or 8959) or SOUNDKIT.TELL_MESSAGE or 3081, "Master")
  end
end

-- /nanny sons 9378: ouvir qualquer som pelo número
function ns.ouvir(id)
  local ok, tocou = pcall(PlaySound, id, "Master")
  ui.msg(((ok and tocou) and "|cff5ce06b" or "|cffff5555") .. L.SND_TITLE .. " " .. id .. "|r" .. ((ok and tocou) and "" or " ?"))
end

---------------------------------------------------------------------------
-- Modo Alt+Tab
---------------------------------------------------------------------------
local at = {}
ns.at = at

-- chave da fala -> pose, ajuste que liga, som, urgente (chama de novo uma vez)
local AVISOS = {
  VOO      = { "voo",       "atVoo",      "voo" },
  FABRICA  = { "fabricou",  "atFabrica",  "fabrica" },
  VIDA     = { "pausa",     "atVida",     "vida" },
  GRUPO    = { "grupo",     "atGrupo",    "chamado", true },
  CONVITE  = { "convite",   "atConvite",  "chamado" },
  SUSSURRO = { "sussurro",  "atSussurro", "chamado" },
  APANHA   = { "apanhando", "atApanha",   "apanha", true },
  CAINDO   = { "inativo",   "atCaindo",   "caindo", true },
}

local lista = {}         -- o que aconteceu desde que o jogador parou
local cartao             -- o recado que está na tela
local mexeu = GetTime()  -- última vez que o jogador se mexeu de verdade
local pousouEm = -1000

local function ligado() return DB() and DB().modo == "alttab" end
local function parado() return ui.movendo() and 0 or GetTime() - mexeu end

local function piscar()
  if DB().atPiscar and FlashClientIcon then pcall(FlashClientIcon) end
end

local function mostrar()
  if #lista == 0 then return end
  local ult = lista[#lista]
  local fala, pose = ult.fala, AVISOS[ult.chave][1]
  if #lista > 1 then
    local t = { L.AT_WHILE }
    for _, a in ipairs(lista) do
      local s = L["S_" .. a.chave]
      -- sem nome (o jogo às vezes esconde quem mandou), usa o rótulo curto
      if s:find("%s", 1, true) then s = a.nome and s:gsub("%%s", function() return a.nome end) or L.C_SUSSURRO end
      table.insert(t, "- " .. s)
    end
    fala, pose = table.concat(t, "\n"), "juntas"
    if ult.chave == "APANHA" or ult.chave == "CAINDO" then pose = AVISOS[ult.chave][1] end
  end
  local it = { fala = fala, pose = pose, fixo = true, dur = not DB().atFicar and 8 or nil }
  if baba.recado(it) then cartao = it end
end

local function tirar(chave)
  for i = #lista, 1, -1 do
    if not chave or lista[i].chave == chave then table.remove(lista, i) end
  end
  if #lista == 0 then
    if cartao and baba.atual == cartao then baba.sair() end
    cartao = nil
  else
    mostrar()
  end
end

function at.chamar(chave, nome, jaParado)
  local a = AVISOS[chave]
  if not ligado() or not DB()[a[2]] then return end
  if not jaParado and parado() < DB().atSeg then return end
  for i, x in ipairs(lista) do
    if x.chave == chave then
      if chave ~= "SUSSURRO" then return end -- já avisou e ele ainda não voltou
      table.remove(lista, i)
      break
    end
  end
  table.insert(lista, { chave = chave, nome = nome, fala = baba.sortear(chave, { q = nome }), em = GetTime(), repetir = a[4] })
  mostrar()
  piscar()
  ns.tocar(a[3])
end

-- Em combate e sem agir (quem mede é o laço principal)
function at.apanhando() at.chamar("APANHA", nil, true) end

-- Lançou, bateu ou andou: não está mais apanhando parado
function at.agiu()
  for _, x in ipairs(lista) do
    if x.chave == "APANHA" then tirar("APANHA"); return end
  end
end

-- "Testar alarme" neste modo: mostra um recado de verdade, some ao se mexer ou clicar
function at.exemplo()
  tirar()
  local c = ({ "VOO", "FABRICA", "GRUPO", "APANHA" })[math.random(4)]
  table.insert(lista, { chave = c, fala = baba.sortear(c, {}), em = GetTime(), exemplo = true })
  mostrar()
  piscar()
  ns.tocar(AVISOS[c][3])
end

local function voltou()
  if UnitOnTaxi("player") or GetTime() - pousouEm < 1.5 then return end -- o voo e o pouso não contam
  mexeu = GetTime()
  if #lista > 0 then tirar() end
end

-- Vida e mana: porcentagem mais baixa das duas, ou nil se o cliente esconder o valor
local function menorBarra()
  local ok, r = pcall(function()
    local v, vm = UnitHealth("player"), UnitHealthMax("player")
    local m, mm = UnitPower("player", 0), UnitPowerMax("player", 0)
    if issecretvalue and (issecretvalue(v) or issecretvalue(vm) or issecretvalue(m) or issecretvalue(mm)) then return nil end
    if not vm or vm == 0 then return nil end
    local p = v / vm
    if mm and mm > 0 then p = math.min(p, m / mm) end
    return p
  end)
  return ok and r or nil
end

local voando, cansado = false, false
local oficio = {}            -- inicio e fim da fabricação em andamento
local afkDesde, avisouAfk
local filaPronta = false

local function checar()
  if not ligado() then return end
  local agora = GetTime()

  -- voo
  local v = UnitOnTaxi("player") and true or false
  if voando and not v then
    pousouEm = agora
    at.chamar("VOO", nil, true)
  end
  voando = v

  -- fabricação: acabou quando passa um tempinho sem começar outra peça
  if oficio.fim and not oficio.lancando and agora - oficio.fim > 1.5 then
    local durou = oficio.fim - oficio.inicio
    oficio = {}
    if durou >= 8 then at.chamar("FABRICA") end
  end

  -- descanso: só vale se estava baixo antes
  if not ui.emCombate() and not UnitIsDeadOrGhost("player") then
    local p = menorBarra()
    if p then
      if p < 0.7 then cansado = true
      elseif cansado and p >= 0.99 then cansado = false; at.chamar("VIDA") end
    end
  end

  -- inatividade: o jogo marca ausente aos 5 min e desconecta perto dos 30
  if afkDesde and not avisouAfk and agora - afkDesde >= 22 * 60 then
    avisouAfk = true
    at.chamar("CAINDO", nil, true)
  end

  -- fechou no clique, ou o tempo acabou: recado lido
  if cartao and baba.atual ~= cartao then
    cartao = nil
    lista = {}
  elseif #lista > 0 and not cartao then
    mostrar() -- estava esperando o tutorial ou a entrada saírem da frente
  end
  for _, x in ipairs(lista) do
    if x.repetir and agora - x.em >= 10 then
      x.repetir = nil
      piscar()
      ns.tocar(AVISOS[x.chave][3])
    end
  end
end

---------------------------------------------------------------------------
-- Eventos
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, nome in ipairs({
  "PLAYER_ENTERING_WORLD", "PLAYER_STARTED_MOVING", "PLAYER_REGEN_ENABLED", "PLAYER_FLAGS_CHANGED", "PLAYER_CAMPING",
  "READY_CHECK", "LFG_PROPOSAL_SHOW", "LFG_LIST_APPLICATION_STATUS_UPDATED", "UPDATE_BATTLEFIELD_STATUS",
  "PARTY_INVITE_REQUEST", "CONFIRM_SUMMON", "TRADE_SHOW", "RESURRECT_REQUEST", "DUEL_REQUESTED",
  "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER",
}) do
  pcall(ev.RegisterEvent, ev, nome)
end
for _, nome in ipairs({ "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_INTERRUPTED" }) do
  pcall(ev.RegisterUnitEvent, ev, nome, "player")
end

local function souEu(nome)
  local ok, r = pcall(function() return nome == UnitName("player") end)
  return ok and r
end

local TRATA = {
  PLAYER_ENTERING_WORLD = function() mexeu = GetTime(); voando = UnitOnTaxi("player") and true or false end,
  PLAYER_STARTED_MOVING = voltou,
  PLAYER_REGEN_ENABLED = at.agiu,
  PLAYER_FLAGS_CHANGED = function(unidade)
    if unidade and unidade ~= "player" then return end
    local afk = ui.verdadeiro(UnitIsAFK, "player")
    if afk and not afkDesde then afkDesde, avisouAfk = GetTime(), false
    elseif not afk then afkDesde = nil end
  end,
  PLAYER_CAMPING = function() if afkDesde then at.chamar("CAINDO", nil, true) end end, -- sair por vontade própria não conta
  READY_CHECK = function(quem) if not souEu(quem) then at.chamar("GRUPO") end end,
  LFG_PROPOSAL_SHOW = function() at.chamar("GRUPO") end,
  LFG_LIST_APPLICATION_STATUS_UPDATED = function(_, estado) if estado == "invited" then at.chamar("GRUPO") end end,
  UPDATE_BATTLEFIELD_STATUS = function()
    local pronta = false
    if GetBattlefieldStatus then
      for i = 1, (GetMaxBattlefieldID and GetMaxBattlefieldID()) or 3 do
        if GetBattlefieldStatus(i) == "confirm" then pronta = true end
      end
    end
    if pronta and not filaPronta then at.chamar("GRUPO") end
    filaPronta = pronta
  end,
  PARTY_INVITE_REQUEST = function() at.chamar("CONVITE") end,
  CONFIRM_SUMMON = function() at.chamar("CONVITE") end,
  TRADE_SHOW = function() at.chamar("CONVITE") end,
  RESURRECT_REQUEST = function() at.chamar("CONVITE") end,
  DUEL_REQUESTED = function() at.chamar("CONVITE") end,
  CHAT_MSG_WHISPER = function(_, quem)
    if type(quem) ~= "string" or (issecretvalue and issecretvalue(quem)) or quem == "" then quem = nil end
    if quem and Ambiguate then quem = Ambiguate(quem, "short") end
    at.chamar("SUSSURRO", quem)
  end,
  CHAT_MSG_BN_WHISPER = function() at.chamar("SUSSURRO") end,
  -- fabricar lança uma magia por peça, e isso não é o jogador voltando
  UNIT_SPELLCAST_SENT = function() if not ui.ativ.prof and not oficio.inicio then voltou() end end,
  UNIT_SPELLCAST_START = function()
    if ui.ativ.prof or oficio.inicio then
      oficio.inicio, oficio.lancando = oficio.inicio or GetTime(), true
    end
  end,
  UNIT_SPELLCAST_STOP = function() if oficio.inicio then oficio.lancando, oficio.fim = false, GetTime() end end,
  UNIT_SPELLCAST_SUCCEEDED = function() if oficio.inicio then oficio.lancando, oficio.fim = false, GetTime() end end,
  UNIT_SPELLCAST_INTERRUPTED = function() oficio = {} end,
}
ev:SetScript("OnEvent", function(_, e, ...)
  local trata = DB() and TRATA[e]
  if trata and (ligado() or e == "PLAYER_FLAGS_CHANGED") then trata(...) end
end)
C_Timer.NewTicker(0.5, checar)
if FOCO_I18N_TEST then at.checarTeste, at.lista = checar, function() return lista end end

---------------------------------------------------------------------------
-- Troca de modo
---------------------------------------------------------------------------
function janelas.trocarModo(modo, avisar)
  local db = DB()
  baba.pararTutorial()
  db.modo = modo
  mexeu, cansado, oficio = GetTime(), false, {}
  lista = {}
  if cartao and baba.atual == cartao then baba.sair() end
  cartao = nil
  ui.atualizarPainel()
  ui.mostrarPainel()
  if avisar then
    ui.msg(string.format(L.MODE_SET, modo == "alttab" and L.MODE_ALT or L.MODE_FOCUS))
  end
  if not avisar or GoblinNannyConfig:IsShown() or GoblinNannyAltTab:IsShown() then janelas.mostrar("config") end
end

---------------------------------------------------------------------------
-- Página: configurações do Alt+Tab
---------------------------------------------------------------------------
do
  local f = paginas.alttab
  local intro = texto(f, 17, TINTA)
  intro:SetPoint("TOPLEFT", 28, -20)
  intro:SetWidth(732)
  intro:SetText(L.AT_INTRO)
  local linha, liga, num, _, grupo = janelas.montadores(f)
  grupo(26, -58, L.AT_WHEN, 736)
  for i, c in ipairs({
    { "C_VOO", "atVoo" }, { "C_GRUPO", "atGrupo" }, { "C_FABRICA", "atFabrica" }, { "C_CONVITE", "atConvite" },
    { "C_VIDA", "atVida" }, { "C_SUSSURRO", "atSussurro" }, { "C_APANHA", "atApanha" }, { "C_CAINDO", "atCaindo" },
  }) do
    local x, y = i % 2 == 1 and 26 or 412, -100 - math.floor((i - 1) / 2) * 44
    linha(x, y, L[c[1]])
    liga(x, y, c[2])
  end
  grupo(26, -292, L.AT_HOW)
  linha(26, -334, L.AT_FLASH); liga(26, -334, "atPiscar")
  linha(26, -378, L.AT_STAY);  liga(26, -378, "atFicar")
  linha(26, -422, L.AT_IDLE);  num(26, -422, "atSeg", 1, 3, 60, false, "s")
  grupo(412, -292, L.GRP_FORGET)
  linha(412, -334, L.AT_QUESTS);  liga(412, -334, "atQuests")
  linha(412, -378, L.CFG_REPAIR); num(412, -378, "reparoPct", 5, 0, 100, false, "%")
  linha(412, -422, L.CFG_BAG);    num(412, -422, "bolsaMin", 1, 0, 40, false, "")
end

---------------------------------------------------------------------------
-- Página: sons
---------------------------------------------------------------------------
do
  local f = paginas.sons
  local linha, liga, _, _, grupo, atualizar = janelas.montadores(f)
  local function nomeDo(funcao)
    local id = somDe(funcao)
    if id == 0 and funcao ~= "chamado" then return L.CFG_OFF end
    for _, s in ipairs(SONS) do if s[1] == id then return L[s[2]] end end
    return tostring(id)
  end
  local function som(x, y, rotulo, funcao)
    local rt = texto(f, 15, TINTA)
    rt:SetPoint("LEFT", f, "TOPLEFT", x, y - 17)
    rt:SetWidth(140)
    rt:SetJustifyV("MIDDLE")
    rt:SetText(rotulo)
    local b
    local function mostrarNome() b.txt:SetText(nomeDo(funcao)) end
    local function ouvir()
      if somDe(funcao) == 0 then return end
      ns.tocar(funcao)
    end
    b = botao(f, 158, 34, "", "papel", function() -- cada clique passa pro próximo som, já tocando
      local id, k = somDe(funcao), 0
      for i, s in ipairs(SONS) do if s[1] == id then k = i end end
      DB().sons[funcao] = SONS[k % #SONS + 1][1]
      mostrarNome()
      ouvir()
    end)
    b:SetPoint("TOPLEFT", f, "TOPLEFT", x + 146, y)
    b.txt:SetFont(ui.FONTE, 14, "")
    b.txt:SetWidth(150)
    if b.txt.SetWordWrap then b.txt:SetWordWrap(false) end
    local p = botao(f, 40, 34, "", "chip", ouvir)
    p:SetPoint("TOPLEFT", f, "TOPLEFT", x + 310, y)
    local t = p:CreateTexture(nil, "OVERLAY")
    t:SetTexture("Interface\\AddOns\\GoblinNanny\\media\\ic_play")
    t:SetSize(16, 16)
    t:SetPoint("CENTER", 1, 0)
    t:SetVertexColor(1, 0.82, 0)
    table.insert(atualizar, mostrarNome)
    if FOCO_I18N_TEST then at["som_" .. funcao] = b end
  end
  for _, g in ipairs({
    { 26, -22, L.SG_SCOLD, { { L.F_PULL, "pull" }, { L.F_IDLE, "parado" }, { L.F_BREAK, "pausa" } } },
    { 412, -22, L.SG_REMIND, { { L.F_REPAIR, "reparo" }, { L.F_BAG, "bolsa" }, { L.F_QUEST, "quest" } } },
    { 26, -216, L.SG_DONE, { { L.C_VOO, "voo" }, { L.C_FABRICA, "fabrica" }, { L.C_VIDA, "vida" } } },
    { 412, -216, L.SG_RUN, { { L.C_APANHA, "apanha" }, { L.C_CAINDO, "caindo" }, { L.F_CALL, "chamado" } } },
  }) do
    grupo(g[1], g[2], g[3])
    for i, s in ipairs(g[4]) do som(g[1], g[2] - 42 - (i - 1) * 44, s[1], s[2]) end
  end
  linha(26, -420, L.SND_ON)
  liga(26, -420, "sonsOn")
  local volta = botao(f, 200, 38, L.SND_RESET, "secundario", function() DB().sons = {}; f.preparar() end)
  volta:SetPoint("TOPRIGHT", f, "TOPLEFT", 762, -418)
end

---------------------------------------------------------------------------
-- Primeira vez: escolha do modo
---------------------------------------------------------------------------
do
  local f = CreateFrame("Frame", "GoblinNannyChoice", UIParent)
  f:SetSize(1100, 648)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:EnableMouse(true)
  f:Hide()
  ui.moldura(f, 10, 22)
  local t = texto(f, 32, COR.ouro)
  t:SetPoint("TOP", 0, -26)
  t:SetJustifyH("CENTER")
  t:SetText(L.CH_TITLE)
  local s = texto(f, 18, AREIA)
  s:SetPoint("TOP", 0, -72)
  s:SetJustifyH("CENTER")
  s:SetText(L.CH_SUB)
  local r = texto(f, 16, AREIA)
  r:SetPoint("BOTTOM", 0, 24)
  r:SetJustifyH("CENTER")
  r:SetWidth(1040)
  r:SetText(L.CH_FOOT)

  local function escolher(modo)
    f:Hide()
    DB().modo = modo
    mexeu = GetTime()
    ui.atualizarPainel()
    ui.mostrarPainel()
    if modo == "foco" then ui.abrirBoasVindas() else ui.msg(string.format(L.MODE_SET, L.MODE_ALT)) end
  end
  for _, c in ipairs({
    { 28, "anotando", L.MODE_FOCUS, L.CH_F_SUB, L.CH_F_LIST, "foco" },
    { 560, "viajando", L.MODE_ALT, L.CH_A_SUB, L.CH_A_LIST, "alttab" },
  }) do
    local x = c[1]
    local folha = ui.pergaminho(f)
    folha:SetSize(512, 456)
    folha:SetPoint("TOPLEFT", x, -124)
    local g = arte(f, c[2], 216, 330)
    g:SetPoint("TOPLEFT", x + 16, -146)
    local n = texto(f, 34, VINHO)
    n:SetPoint("TOPLEFT", x + 250, -150)
    n:SetWidth(246)
    n:SetText(c[3])
    local d = texto(f, 18, TINTA)
    d:SetPoint("TOPLEFT", n, "BOTTOMLEFT", 0, -10)
    d:SetWidth(246)
    d:SetText(c[4])
    local l = texto(f, 16, ui.TINTA_SUAVE)
    l:SetPoint("TOPLEFT", d, "BOTTOMLEFT", 0, -14)
    l:SetWidth(246)
    l:SetSpacing(6)
    l:SetText("- " .. c[5]:gsub("\n", "\n- "))
    local b = botao(f, 468, 56, c[3], "primario", function() escolher(c[6]) end)
    b:SetPoint("TOPLEFT", x + 22, -500)
    b.txt:SetFont(ui.FONTE, 21, "")
    if FOCO_I18N_TEST then at["escolha_" .. c[6]] = b end
  end
  function janelas.escolherModo()
    f:SetScale(janelas.escala())
    f:Show()
  end
end
