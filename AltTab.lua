-- Goblin Nanny: som dos avisos, modo Alt+Tab (chama o jogador de volta) e escolha de modo
local ADDON, ns = ...
local L, ui = ns.L, ns.ui
local baba, janelas, paginas = ui.baba, ui.janelas, ui.paginas
local botao, texto, arte = ui.botao, ui.texto, ui.arte
local COR, TINTA, VINHO, AREIA = ui.COR, ui.TINTA, ui.VINHO, ui.AREIA

local function DB() return GoblinNannyDB end

---------------------------------------------------------------------------
-- Som: o da bandeira tomada (wowhead.com/sound=9378) no pull e quando estão batendo; raid warning no resto
---------------------------------------------------------------------------
-- O Forever não tem o número 9378 no PlaySound, então toca pelo arquivo
local SONS = {
  567466, -- sound/interface/pvpflagtakenmono.ogg, o do link
  569200, -- sound/spells/pvpflagtaken.ogg, o mesmo em estéreo (padrão do DBM)
}
local tocouEm = -1000

function ns.tocar(pull)
  if not DB().sonsOn then return end
  if not pull and GetTime() - tocouEm < 2 then return end -- avisos juntos tocam uma vez só
  tocouEm = GetTime()
  if pull then
    for _, arquivo in ipairs(SONS) do
      local ok, tocou = pcall(PlaySoundFile, arquivo, "Master")
      if ok and tocou then return end
    end
  end
  PlaySound(SOUNDKIT.RAID_WARNING or 8959, "Master")
end

---------------------------------------------------------------------------
-- Modo Alt+Tab
---------------------------------------------------------------------------
local at = {}
ns.at = at

-- chave da fala -> pose, ajuste que liga, toca som (nos chamados o próprio jogo já toca o dele), urgente (chama de novo uma vez)
local AVISOS = {
  VOO      = { "voo",       "atVoo",      true },
  FABRICA  = { "fabricou",  "atFabrica",  true },
  VIDA     = { "pausa",     "atVida",     true },
  GRUPO    = { "grupo",     "atGrupo",    false, true },
  CONVITE  = { "convite",   "atConvite",  false },
  SUSSURRO = { "sussurro",  "atSussurro", false },
  APANHA   = { "apanhando", "atApanha",   true, true },
  CAINDO   = { "inativo",   "atCaindo",   true, true },
}

local lista = {}         -- o que aconteceu desde que o jogador parou
local cartao             -- o recado que está na tela
local mexeu = GetTime()  -- última vez que o jogador se mexeu de verdade
local pousouEm = -1000
local chamou = {}        -- última vez de cada chamado
local agenda = {}        -- chamados esperando: chave -> { em, nome }
-- segundos sem reação até chamar. Se ele voltar ou responder antes, não chama
local DEPOIS = { VOO = 30, CONVITE = 10, SUSSURRO = 10, FABRICA = 10, GRUPO = 5 } -- ready check e fila vencem logo
local INTERVALO = { VIDA = 600, SUSSURRO = 180 } -- acontecem toda hora: segundos entre um chamado e outro
local PERGUNTA = { CONVITE = true, GRUPO = true } -- só somem quando respondidos, não por ele se mexer

local voando, cansado = false, false

local function ligado() return DB() and DB().modo == "alttab" end
local function parado() return ui.movendo() and 0 or GetTime() - mexeu end

local function piscar()
  if DB().atPiscar and FlashClientIcon then pcall(FlashClientIcon) end
end

-- Aviso comum (bolsa, reparo, quest...) dentro da lista do que aconteceu
local function porAviso(l, onde)
  local x = { chave = "AVISO_" .. l.chave, texto = l.t, fala = l.fala, pose = l.pose, em = GetTime() }
  for i, v in ipairs(lista) do if v.chave == x.chave then lista[i] = x; return end end
  table.insert(lista, onde or #lista + 1, x)
end

local function mostrar()
  if #lista == 0 then return end
  local a = baba.atual
  if a and a.linhas and not baba.saindo then -- havia um aviso comum na tela: entra no mesmo balão
    for i, l in ipairs(a.linhas) do porAviso(l, i) end
  end
  local ult = lista[#lista]
  local fala, pose = ult.fala, ult.pose or AVISOS[ult.chave][1]
  if #lista > 1 then
    local t = { L.AT_WHILE }
    for _, a in ipairs(lista) do
      local s = a.texto or L["S_" .. a.chave]
      -- sem nome (o jogo às vezes esconde quem mandou), usa o rótulo curto
      if not a.texto and s:find("%s", 1, true) then s = a.nome and s:gsub("%%s", function() return a.nome end) or L.C_SUSSURRO end
      table.insert(t, "- " .. s)
    end
    fala, pose = table.concat(t, "\n"), "juntas"
    if ult.chave == "APANHA" or ult.chave == "CAINDO" then pose = AVISOS[ult.chave][1] end
  end
  -- convite, summon, ready check: o jogo abre a pergunta no meio da tela. Já no canto, fica lá até sair
  local canto = cartao and cartao.canto or false
  for _, x in ipairs(lista) do if x.chave == "CONVITE" or x.chave == "GRUPO" then canto = true end end
  local it = { fala = fala, pose = pose, canto = canto, fixo = true, dur = not DB().atFicar and math.min(18, 6 + 2 * #lista) or nil }
  if baba.recado(it) then cartao = it end
end

-- Chegou um aviso comum com o recado na tela: soma nele em vez de esperar a vez
function at.juntar(it)
  if not ligado() or not cartao or baba.atual ~= cartao or baba.saindo then return false end
  porAviso(it.linhas[1])
  mostrar()
  ns.tocar()
  return true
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

local function chamarJa(chave, nome)
  local a = AVISOS[chave]
  chamou[chave] = GetTime()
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
  if a[3] then ns.tocar(chave == "APANHA") end
  baba.falou()
end

-- No voo ninguém fala nada: tudo espera a mensagem de que ele chegou (ou ele voltar a se mexer)
function at.noVoo() return voando or agenda.VOO ~= nil end

function at.chamar(chave, nome)
  if not ligado() or not DB()[AVISOS[chave][2]] then return end
  if INTERVALO[chave] and GetTime() - (chamou[chave] or -1000) < INTERVALO[chave] then return end
  if chave == "VIDA" and at.noVoo() then return end
  if (DEPOIS[chave] or 0) > 0 then
    if chave == "SUSSURRO" and agenda[chave] then agenda[chave].nome = nome; return end
    agenda[chave] = { em = GetTime(), nome = nome }
  else
    chamarJa(chave, nome)
  end
end

-- Está no jogo: o que esperava ele voltar não precisa mais chamar
local function presente()
  mexeu = GetTime()
  for chave in pairs(agenda) do if not PERGUNTA[chave] then agenda[chave] = nil end end
end

local function verAgenda()
  local agora, voo = GetTime(), agenda.VOO
  if voo and agora - voo.em >= DEPOIS.VOO then
    agenda.VOO = nil
    chamarJa("VOO")
  end
  local preso = at.noVoo()
  for chave, x in pairs(agenda) do
    local passou = agora - x.em
    if chave == "VOO" then -- já visto
    elseif PERGUNTA[chave] and passou > 90 then
      agenda[chave] = nil -- a pergunta já venceu
    -- pergunta com ele jogando: está vendo a janela, então espera ele parar
    elseif passou >= DEPOIS[chave] and (not PERGUNTA[chave] or parado() >= 5) then
      if not preso then
        agenda[chave] = nil
        chamarJa(chave, x.nome)
      elseif PERGUNTA[chave] and not x.piscou then
        x.piscou = true
        piscar() -- convite e fila vencem antes de chegar: só o ícone do WoW, sem mensagem nem som
      end
    end
  end
end

-- Em combate e sem agir (quem mede é o laço principal)
function at.apanhando() at.chamar("APANHA") end

-- Atacaram e ele não reagiu: 3 s. Se já agiu nesta luta está jogando, e só vale chamar se parar por mais tempo
local PARADO, SUMIU = 3, 10
local agiuEm, naLuta = -1000, false
function at.comecouLuta() naLuta = ui.movendo() or GetTime() - agiuEm < 5 end -- a skill que puxou o bicho vem antes do combate
function at.limite() return naLuta and SUMIU or PARADO end

-- Lançou, bateu ou andou: não está mais apanhando parado
function at.agiu()
  agiuEm = GetTime()
  if ui.emCombate() then naLuta = true end
  for _, x in ipairs(lista) do
    if x.chave == "APANHA" then tirar("APANHA"); return end
  end
end

-- Aceitou, recusou ou o pedido venceu: o recado não serve mais
local function resolveu(chave)
  agenda[chave] = nil
  for _, x in ipairs(lista) do
    if x.chave == chave then tirar(chave); return end
  end
end
for chave, nomes in pairs({
  CONVITE = { "AcceptGroup", "DeclineGroup", "AcceptResurrect", "DeclineResurrect", "AcceptDuel", "CancelDuel", "CloseTrade",
    "C_SummonInfo.ConfirmSummon", "C_SummonInfo.CancelSummon" },
  GRUPO = { "AcceptProposal", "RejectProposal", "AcceptBattlefieldPort", "C_LFGList.AcceptInvite", "C_LFGList.DeclineInvite" },
}) do
  for _, nome in ipairs(nomes) do
    local tab, fn = nome:match("^(.-)%.(.+)$")
    local onde = tab and _G[tab] or not tab and _G
    if onde and onde[fn or nome] then hooksecurefunc(onde, fn or nome, function() resolveu(chave) end) end
  end
end

-- "Testar alarme" neste modo: mostra um recado de verdade, some ao se mexer ou clicar
function at.exemplo()
  tirar()
  local c = ({ "VOO", "FABRICA", "GRUPO", "APANHA" })[math.random(4)]
  table.insert(lista, { chave = c, fala = baba.sortear(c, {}), em = GetTime(), exemplo = true })
  mostrar()
  piscar()
  if AVISOS[c][3] then ns.tocar(c == "APANHA") end
end

local function voltou()
  if UnitOnTaxi("player") or GetTime() - pousouEm < 1.5 then return end -- o voo e o pouso não contam
  presente()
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
    at.chamar("VOO")
  elseif v and not voando then -- decolou: ele estava aqui agora mesmo
    presente()
    if #lista > 0 then tirar() end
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
      elseif cansado and p >= 0.99 then cansado = false
        if parado() >= 20 then at.chamar("VIDA") end
      end
    end
  end

  -- inatividade: o jogo marca ausente aos 5 min e desconecta perto dos 30
  if afkDesde and not avisouAfk and agora - afkDesde >= 22 * 60 then
    avisouAfk = true
    at.chamar("CAINDO")
  end

  verAgenda()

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
      if AVISOS[x.chave][3] then ns.tocar(x.chave == "APANHA") end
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
  "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER_INFORM", "GLOBAL_MOUSE_DOWN",
  "PARTY_INVITE_CANCEL", "GROUP_JOINED", "CANCEL_SUMMON", "TRADE_CLOSED", "DUEL_FINISHED", "PLAYER_ALIVE", "PLAYER_UNGHOST",
  "READY_CHECK_CONFIRM", "READY_CHECK_FINISHED", "LFG_PROPOSAL_DONE", "LFG_PROPOSAL_FAILED", "LFG_PROPOSAL_SUCCEEDED",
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

local function curto(nome)
  if type(nome) ~= "string" or (issecretvalue and issecretvalue(nome)) or nome == "" then return end
  return Ambiguate and Ambiguate(nome, "short") or nome
end

-- Respondeu o sussurro: tira o recado da tela, a não ser que a resposta tenha sido pra outra pessoa
local function respondeu(_, quem)
  presente()
  quem = curto(quem)
  for _, x in ipairs(lista) do
    if x.chave == "SUSSURRO" and x.nome and quem and x.nome ~= quem then return end
  end
  resolveu("SUSSURRO")
end

local TRATA = {
  PLAYER_ENTERING_WORLD = function() mexeu = GetTime(); voando = UnitOnTaxi("player") and true or false end,
  PLAYER_STARTED_MOVING = voltou,
  PLAYER_REGEN_ENABLED = function() resolveu("APANHA") end,
  PLAYER_FLAGS_CHANGED = function(unidade)
    if unidade and unidade ~= "player" then return end
    local afk = ui.verdadeiro(UnitIsAFK, "player")
    if afk and not afkDesde then afkDesde, avisouAfk = GetTime(), false
    elseif not afk then afkDesde = nil end
  end,
  PLAYER_CAMPING = function() if afkDesde then at.chamar("CAINDO") end end, -- sair por vontade própria não conta
  READY_CHECK = function(quem) if not souEu(quem) then at.chamar("GRUPO") end end,
  LFG_PROPOSAL_SHOW = function() at.chamar("GRUPO") end,
  LFG_LIST_APPLICATION_STATUS_UPDATED = function(_, estado) if estado == "invited" then at.chamar("GRUPO") else resolveu("GRUPO") end end,
  UPDATE_BATTLEFIELD_STATUS = function()
    local pronta = false
    if GetBattlefieldStatus then
      for i = 1, (GetMaxBattlefieldID and GetMaxBattlefieldID()) or 3 do
        if GetBattlefieldStatus(i) == "confirm" then pronta = true end
      end
    end
    if pronta and not filaPronta then at.chamar("GRUPO") elseif filaPronta and not pronta then resolveu("GRUPO") end
    filaPronta = pronta
  end,
  PARTY_INVITE_REQUEST = function() at.chamar("CONVITE") end,
  CONFIRM_SUMMON = function() at.chamar("CONVITE") end,
  TRADE_SHOW = function() at.chamar("CONVITE") end,
  RESURRECT_REQUEST = function() at.chamar("CONVITE") end,
  DUEL_REQUESTED = function() at.chamar("CONVITE") end,
  CHAT_MSG_WHISPER = function(_, quem)
    at.chamar("SUSSURRO", curto(quem))
  end,
  -- clicou no jogo ou respondeu alguém: está aqui. O recado fica, porque o clique pode ser só pra voltar à janela
  GLOBAL_MOUSE_DOWN = presente,
  CHAT_MSG_WHISPER_INFORM = respondeu,
  CHAT_MSG_BN_WHISPER_INFORM = function() respondeu() end, -- nome da Battle.net não bate com o do personagem
  CHAT_MSG_BN_WHISPER = function() at.chamar("SUSSURRO") end,
  -- fabricar lança uma magia por peça, e isso não é o jogador voltando
  UNIT_SPELLCAST_SENT = function() if not ui.ativ.prof and not oficio.inicio then voltou() end end,
  UNIT_SPELLCAST_START = function()
    if ui.ativ.prof or oficio.inicio then
      oficio.inicio, oficio.lancando = oficio.inicio or GetTime(), true
      agenda.FABRICA = nil
    end
  end,
  UNIT_SPELLCAST_STOP = function() if oficio.inicio then oficio.lancando, oficio.fim = false, GetTime() end end,
  UNIT_SPELLCAST_SUCCEEDED = function() if oficio.inicio then oficio.lancando, oficio.fim = false, GetTime() end end,
  UNIT_SPELLCAST_INTERRUPTED = function() oficio = {} end,
}
TRATA.READY_CHECK_CONFIRM = function(unidade) if ui.verdadeiro(UnitIsUnit, unidade, "player") then resolveu("GRUPO") end end
for _, e in ipairs({ "PARTY_INVITE_CANCEL", "GROUP_JOINED", "CANCEL_SUMMON", "TRADE_CLOSED", "DUEL_FINISHED", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
  TRATA[e] = function() resolveu("CONVITE") end
end
for _, e in ipairs({ "READY_CHECK_FINISHED", "LFG_PROPOSAL_DONE", "LFG_PROPOSAL_FAILED", "LFG_PROPOSAL_SUCCEEDED" }) do
  TRATA[e] = function() resolveu("GRUPO") end
end
ev:SetScript("OnEvent", function(_, e, ...)
  local trata = DB() and TRATA[e]
  if trata and (ligado() or e == "PLAYER_FLAGS_CHANGED") then trata(...) end
end)
C_Timer.NewTicker(0.5, checar)
if FOCO_I18N_TEST then at.checarTeste, at.lista, at.depois, at.intervalo = checar, function() return lista end, DEPOIS, INTERVALO end

---------------------------------------------------------------------------
-- Troca de modo
---------------------------------------------------------------------------
function janelas.trocarModo(modo, avisar)
  local db = DB()
  baba.pararTutorial()
  db.modo = modo
  mexeu, cansado, oficio, agenda = GetTime(), false, {}, {}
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
  linha(26, -422, L.SND_ON);   liga(26, -422, "sonsOn")
  grupo(412, -292, L.GRP_FORGET)
  linha(412, -334, L.AT_QUESTS);  liga(412, -334, "atQuests")
  linha(412, -378, L.CFG_REPAIR); num(412, -378, "reparoPct", 5, 0, 100, false, "%")
  linha(412, -422, L.CFG_BAG);    num(412, -422, "bolsaMin", 1, 0, 40, false, "")
  linha(412, -466, L.SUG_ON);     liga(412, -466, "sugOn")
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
