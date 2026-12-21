-- Goblin Nanny: checklist da sessão, lembretes de lugar, anti-desvio, pausa e alarme de pull
local ADDON, ns = ...
local L = ns.L

local PADRAO = {
  pullAtivo   = true,
  pullSeg     = 3,       -- segundos parado em combate até o alarme
  pullOverlay = true,    -- tela vermelha por trás da mensagem
  tamanho     = 3,       -- goblin dos avisos importantes: 1 média, 2 grande, 3 gigante
  lado        = "L",     -- lado da tela em que ela aparece
  cidadeMin   = 5,       -- 0 desliga
  pausaMin    = 60,      -- 0 desliga
  reparoPct   = 90,      -- lembra de reparar se algum item estiver abaixo disso (%)
  bolsaMin    = 4,       -- avisa com esse número de espaços livres ou menos
  desvioMin   = 3,       -- minutos parado no mundo até perguntar; 0 desliga
  janelaMin   = 2,       -- vendedor, trainer, banco ou correio aberto sem mexer; 0 desliga
  leilaoMin   = 5,       -- leilão aberto sem mexer; 0 desliga
  profMin     = 1,       -- janela de profissão aberta sem fabricar; 0 desliga
  filaMin     = 10,      -- esperando grupo ou fila; 0 desliga
  questMin    = 30,      -- relembrar entregas longe a cada tantos minutos; 0 desliga
  questRaio   = 0.035,   -- distância (no mapa da zona) pra avisar de quest pronta
}

-- Mensagem padrão antiga (v3, só em português); usada apenas pra migrar, nunca exibida
local MSG_PULL_V3 = "BATE!\nPARA DE FICAR PARADO!"

local db, cdb
local function msg(t) print("|cffffd100Goblin Nanny:|r " .. t) end

---------------------------------------------------------------------------
-- Estilo (mesmo visual do design)
---------------------------------------------------------------------------
local FONTE   = STANDARD_TEXT_FONT
local BRANCO8 = "Interface\\Buttons\\WHITE8x8"
local COR = {
  ouro    = { 1, 0.82, 0 },
  branco  = { 1, 1, 1 },
  texto   = { 0.91, 0.89, 0.85 },
  corpo   = { 0.79, 0.76, 0.71 },
  suave   = { 0.66, 0.63, 0.59 },
  verde   = { 0.36, 0.88, 0.42 },
  riscado = { 0.60, 0.64, 0.61 },
}
local FUNDO_PAINEL = { 0.05, 0.05, 0.06, 0.90 }
local FUNDO_JANELA = { 0.08, 0.09, 0.11, 0.97 }
local FUNDO_CARTAO = { 0.11, 0.11, 0.14, 1 }
local FUNDO_FUNDO  = { 0.07, 0.07, 0.09, 1 }
local BORDA_BRONZE = { 0.35, 0.29, 0.17, 1 }
local BORDA_OURO   = { 0.54, 0.43, 0.18, 1 }
local BORDA_SUAVE  = { 0.20, 0.19, 0.16, 1 }
local BORDA_VERDE  = { 0.18, 0.42, 0.20, 1 }

local ICONE_OBJ    = "Interface\\Icons\\INV_Misc_Map_01"
local ICONE_FOCO   = "Interface\\AddOns\\GoblinNanny\\media\\logo"
local ICONE_CIDADE = "Interface\\Icons\\Trade_BlackSmithing"
local ICONE_PULL   = "Interface\\Icons\\Ability_Warrior_BattleShout"
local ICONE_PAUSA  = "Interface\\Icons\\INV_Misc_PocketWatch_01"

local function caixa(f, fundo, borda)
  f:SetBackdrop({ bgFile = BRANCO8, edgeFile = BRANCO8, edgeSize = 1 })
  f:SetBackdropColor(unpack(fundo))
  f:SetBackdropBorderColor(unpack(borda))
end

local function texto(pai, tam, cor, flags)
  local t = pai:CreateFontString(nil, "OVERLAY")
  t:SetFont(FONTE, tam, flags or "")
  t:SetTextColor(unpack(cor))
  t:SetJustifyH("LEFT")
  t:SetJustifyV("TOP")
  return t
end

local function icone(pai, caminho, tam)
  local i = pai:CreateTexture(nil, "ARTWORK")
  i:SetSize(tam, tam)
  i:SetTexture(caminho)
  i:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  return i
end

local ESTILOS = {
  primario   = { fundo = { 0.48, 0.11, 0.07, 1 }, borda = { 0.79, 0.64, 0.15, 1 }, cor = COR.ouro,  tam = 14 },
  secundario = { fundo = { 0.13, 0.14, 0.16, 1 }, borda = { 0.29, 0.24, 0.16, 1 }, cor = COR.texto, tam = 13 },
  chip       = { fundo = FUNDO_CARTAO,            borda = BORDA_SUAVE,             cor = COR.corpo, tam = 12 },
}

local function botao(pai, w, h, rotulo, estilo, aoClicar)
  local e = ESTILOS[estilo]
  local b = CreateFrame("Button", nil, pai, "BackdropTemplate")
  b:SetSize(w, h)
  caixa(b, e.fundo, e.borda)
  local t = texto(b, e.tam, e.cor)
  t:SetPoint("CENTER")
  t:SetJustifyH("CENTER")
  t:SetJustifyV("MIDDLE")
  t:SetText(rotulo)
  b.txt = t
  b:SetScript("OnEnter", function(s) s:SetBackdropBorderColor(1, 0.82, 0, 1) end)
  b:SetScript("OnLeave", function(s) s:SetBackdropBorderColor(unpack(e.borda)) end)
  b:SetScript("OnClick", aoClicar)
  return b
end

---------------------------------------------------------------------------
-- Som
---------------------------------------------------------------------------
local function tocarAlarme()
  PlaySound(SOUNDKIT.RAID_WARNING or 8959, "Master")
end

---------------------------------------------------------------------------
-- A babá: surge na tela e fala num balão ao lado da cabeça
---------------------------------------------------------------------------
local baba = { fila = {}, ultima = {}, combate = false }
if FOCO_I18N_TEST then ns.baba = baba end
do
  local MIDIA = "Interface\\AddOns\\GoblinNanny\\media\\"
  -- largura / altura de cada desenho (as texturas são quadradas)
  local POSES = {
    entrada = 0.6678, tutorial = 0.6649, pull = 0.815, cidade = 0.7487, bracos = 0.6499,
    bolsa = 0.6833, quest = 0.6671, pausa = 0.6611,
  }
  local TAMANHOS = { 0.62, 0.76, 0.90 } -- da altura da tela
  local PEQUENA, TUTORIAL = 0.28, 0.62

  local f = CreateFrame("Frame", "GoblinNannyBaba", UIParent)
  f:SetAllPoints(UIParent)
  f:SetFrameStrata("HIGH")
  f:Hide()
  local goblin = f:CreateTexture(nil, "ARTWORK")

  local balao = CreateFrame("Button", nil, f, "BackdropTemplate")
  balao:SetClampedToScreen(true)
  balao:SetBackdrop({
    bgFile = BRANCO8, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 20,
    insets = { left = 5, right = 5, top = 5, bottom = 5 },
  })
  -- o rabinho fica por cima da borda, pra emendar no balão
  local cima = CreateFrame("Frame", nil, balao)
  cima:SetAllPoints()
  local rabo = cima:CreateTexture(nil, "ARTWORK")
  rabo:SetTexture(MIDIA .. "rabo")
  local raboBorda = cima:CreateTexture(nil, "OVERLAY")
  raboBorda:SetTexture(MIDIA .. "rabo_borda")
  raboBorda:SetAllPoints(rabo)
  local fala = texto(cima, 20, { 0.16, 0.10, 0.06 })
  local dica = texto(cima, 13, { 1, 0.88, 0.85 })
  local bProx = botao(cima, 110, 28, L.BTN_NEXT, "primario", function() if baba.aoAvancar then baba.aoAvancar() end end)
  local bPular = botao(cima, 90, 28, L.BTN_SKIP, "secundario", function() if baba.aoPular then baba.aoPular() end end)
  local barra = cima:CreateTexture(nil, "ARTWORK")
  barra:SetColorTexture(0.78, 0.39, 0.12, 1)

  -- Sorteia uma frase: nunca a mesma duas vezes seguidas, e só as que têm os dados necessários
  local function sortear(chave, d)
    local lista = ns.FALAS[chave]
    local ok = {}
    for i, t in ipairs(lista) do
      local usaN, usaG = t:find("{n}", 1, true), t:find("{g}", 1, true)
      local usaL = t:find("{l}", 1, true)
      if not (usaG and not d.g) and not (usaL and not d.l) and not (usaN and (not d.n or (d.n == 1 and d.plural))) then
        table.insert(ok, i)
      end
    end
    if #ok == 0 then
      if chave ~= "SEMPLANO" and not d.g then return sortear("SEMPLANO", {}) end
      ok = { 1 }
    end
    if #ok > 1 then
      for k, i in ipairs(ok) do
        if i == baba.ultima[chave] then table.remove(ok, k); break end
      end
    end
    local i = ok[math.random(#ok)]
    baba.ultima[chave] = i
    return (lista[i]:gsub("{(%a)}", function(k) return d[k] and tostring(d[k]) or "" end))
  end
  baba.sortear = sortear

  local function montar(it)
    local W, H = UIParent:GetWidth(), UIParent:GetHeight()
    local k = H / 768
    local dir = db.lado == "R"
    local a = POSES[it.pose]
    local h = H * (it.tut and TUTORIAL or it.grande and (TAMANHOS[db.tamanho] or 0.90) or PEQUENA)
    local w = h * a
    local larg = (it.pull and 400 or it.tut and 330 or it.grande and 350 or 290) * k
    local vao = (it.grande and 30 or 24) * k -- espaço entre ela e o balão
    local cx
    if it.tut then
      dir = false
      cx = w / 2 + 12 * k
    elseif it.grande then
      cx = math.max(w / 2 + 8, W * 0.28)
    else
      cx = (W - w - vao - larg) / 2 + w / 2 -- ela e o balão juntos, no centro
    end
    if dir then cx = W - cx end
    baba.base = it.grande and -h * 0.03 or H * 0.60 -- as pequenas ficam na altura dos avisos do jogo
    baba.cx, baba.h = cx, h
    goblin:SetTexture(MIDIA .. it.pose)
    goblin:SetTexCoord(dir and 1 or 0, dir and 0 or 1, 0, 1)
    goblin:SetSize(w, h)

    local pull = it.pull
    if pull then
      balao:SetBackdropColor(0.70, 0.07, 0.05, 1)
      balao:SetBackdropBorderColor(1, 1, 1, 1)
      rabo:SetVertexColor(0.70, 0.07, 0.05)
      raboBorda:SetVertexColor(1, 1, 1)
      fala:SetTextColor(1, 1, 1)
    else
      balao:SetBackdropColor(0.965, 0.925, 0.823, 1)
      balao:SetBackdropBorderColor(0.42, 0.27, 0.15, 1)
      rabo:SetVertexColor(0.965, 0.925, 0.823)
      raboBorda:SetVertexColor(0.30, 0.19, 0.10)
      fala:SetTextColor(0.16, 0.10, 0.06)
    end
    local margem = (it.grande and 22 or 16) * k
    fala:SetFont(FONTE, (pull and 34 or it.tut and 17 or it.grande and 22 or 17) * k, "")
    fala:SetSpacing(3 * k)
    fala:ClearAllPoints()
    fala:SetPoint("TOPLEFT", margem, -margem)
    fala:SetWidth(larg - margem * 2)
    fala:SetText(it.fala)
    local alt = fala:GetStringHeight() + margem * 2
    if pull then
      dica:SetFont(FONTE, 14 * k, "")
      dica:ClearAllPoints()
      dica:SetPoint("TOPLEFT", fala, "BOTTOMLEFT", 0, -10 * k)
      dica:SetWidth(larg - margem * 2)
      dica:SetText(L.PULL_HINT)
      dica:Show()
      alt = alt + dica:GetStringHeight() + 10 * k
    else
      dica:Hide()
    end
    bProx:SetShown(it.tut and true or false)
    bPular:SetShown(it.tut and not it.fim or false)
    if it.tut then
      bProx.txt:SetText(it.fim and L.BTN_DONE or string.format("%s (%d/%d)", L.BTN_NEXT, it.passo, it.passos))
      bProx:SetWidth(math.max(110, math.ceil(bProx.txt:GetStringWidth() or 0) + 24))
      bPular:SetWidth(math.max(70, math.ceil(bPular.txt:GetStringWidth() or 0) + 24))
      bProx:ClearAllPoints(); bProx:SetPoint("BOTTOMRIGHT", balao, "BOTTOMRIGHT", -14, 14)
      bPular:ClearAllPoints(); bPular:SetPoint("BOTTOMLEFT", balao, "BOTTOMLEFT", 14, 14)
      alt = alt + 34
    end
    alt = math.max(alt, 70 * k)
    balao:SetSize(larg, alt)
    local y = it.grande and h * 0.70 or baba.base + h * 0.42
    y = math.max(20 * k, math.min(y, H - alt - 12 * k))
    local x = w / 2 + vao
    balao:ClearAllPoints()
    if dir then
      balao:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", cx - x, y)
    else
      balao:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", cx + x, y)
    end
    baba.balaoX, baba.balaoY = dir and (cx - x) or (cx + x), y
    rabo:SetSize(38 * k, 32 * k)
    rabo:ClearAllPoints()
    if dir then
      rabo:SetTexCoord(1, 0, 0, 1); raboBorda:SetTexCoord(1, 0, 0, 1)
      rabo:SetPoint("BOTTOMLEFT", balao, "BOTTOMRIGHT", -6, 14 * k)
    else
      rabo:SetTexCoord(0, 1, 0, 1); raboBorda:SetTexCoord(0, 1, 0, 1)
      rabo:SetPoint("BOTTOMRIGHT", balao, "BOTTOMLEFT", 6, 14 * k)
    end
    baba.barraL = larg - 24
    barra:ClearAllPoints()
    barra:SetPoint("BOTTOMLEFT", 12, 8)
    barra:SetSize(baba.barraL, 2)
    barra:SetShown(it.dur and true or false)
  end

  local function posicionar(y)
    goblin:ClearAllPoints()
    goblin:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", baba.cx, y)
  end

  local function comecar(it)
    baba.atual, baba.t, baba.saindo = it, 0, nil
    f:SetFrameStrata(it.pull and "FULLSCREEN_DIALOG" or "HIGH")
    montar(it)
    balao:EnableMouse(it.dur and true or false)
    f:SetAlpha(0)
    posicionar(baba.base)
    f:Show()
  end

  local function proximo()
    baba.atual = nil
    f:Hide()
    while #baba.fila > 0 do
      local it = table.remove(baba.fila, 1)
      if GetTime() - it.quando < 60 then comecar(it); return end
    end
  end

  function baba.sair()
    if baba.atual and not baba.saindo then baba.saindo = 0 end
  end

  f:SetScript("OnUpdate", function(_, passou)
    local it = baba.atual
    if not it then return end
    if baba.realce and baba.realce:IsShown() then baba.realce:SetAlpha(0.82 + 0.18 * math.sin(GetTime() * 5)) end
    if baba.saindo then
      baba.saindo = baba.saindo + passou
      local p = math.min(1, baba.saindo / (it.pull and 0.15 or 0.35))
      f:SetAlpha(1 - p)
      if p >= 1 then proximo() end
      return
    end
    baba.t = baba.t + passou
    f:SetAlpha(math.min(1, baba.t / (it.pull and 0.12 or 0.35)))
    if it.pull then posicionar(baba.base + math.sin(baba.t * 45) * baba.h * 0.006) end
    if it.dur then
      barra:SetWidth(math.max(1, baba.barraL * (1 - baba.t / it.dur)))
      if baba.t >= it.dur then baba.sair() end
    end
  end)
  balao:SetScript("OnClick", function() baba.sair() end)

  local function por(it)
    it.quando = GetTime()
    if baba.atual then
      if #baba.fila < 4 then table.insert(baba.fila, it) end
    else
      comecar(it)
    end
  end

  -- Aviso normal. O chat recebe a versão direta, com todos os dados.
  function baba.avisar(chave, pose, grande, d, chat)
    if chat then msg(chat) end
    if baba.combate then return end
    por({ fala = sortear(chave, d or {}), pose = pose, grande = grande, dur = grande and 7 or 6 })
    if grande then
      PlaySound(SOUNDKIT.RAID_WARNING or 8959, "Master")
    else
      PlaySound(SOUNDKIT.TELL_MESSAGE or 3081, "Master")
    end
  end

  -- Alarme de pull: passa na frente de tudo e só sai quando o jogador agir
  function baba.pull()
    baba.fila = {}
    local grito = db.msgPull or sortear("PULL", {}):gsub("([%?!]) +", "%1\n", 1) -- a ordem fica sozinha na linha
    comecar({ fala = grito, pose = "pull", grande = true, pull = true })
  end

  -- Pergunta os objetivos ao entrar; fica até o editor fechar
  function baba.login()
    comecar({ fala = sortear("LOGIN", {}), pose = "entrada", grande = true, login = true })
  end

  -- Um passo do tutorial; entre passos ela só troca a fala, sem piscar
  function baba.passo(fala, passo, passos)
    local it = { fala = fala, pose = "tutorial", grande = true, tut = true, passo = passo, passos = passos, fim = passo == passos }
    if baba.atual and baba.atual.tut and not baba.saindo then
      baba.atual = it
      montar(it)
      posicionar(baba.base)
    else
      baba.fila = {}
      comecar(it)
    end
  end

  function baba.limpar()
    baba.fila = {}
    baba.sair()
  end
end

---------------------------------------------------------------------------
-- Alarme de pull: tela vermelha pulsando atrás da babá
---------------------------------------------------------------------------
local alerta = CreateFrame("Frame", nil, UIParent)
alerta:SetAllPoints(UIParent)
alerta:SetFrameStrata("FULLSCREEN")
alerta:Hide()

local fundoAlerta = alerta:CreateTexture(nil, "BACKGROUND")
fundoAlerta:SetAllPoints()
fundoAlerta:SetColorTexture(1, 0, 0, 0.32)

local pulso = alerta:CreateAnimationGroup()
pulso:SetLooping("BOUNCE")
local a = pulso:CreateAnimation("Alpha")
a:SetFromAlpha(1)
a:SetToAlpha(0.35)
a:SetDuration(0.3)

local alertando = false
local testeAte = 0 -- /nanny teste: mantém o alarme na tela até esse momento
local function iniciarAlerta()
  if db.pullOverlay then alerta:Show(); pulso:Play() end
  baba.pull()
  alertando = true
end

local function pararAlerta()
  pulso:Stop()
  alerta:Hide()
  if baba.atual and baba.atual.pull then baba.sair() end
  alertando = false
end

---------------------------------------------------------------------------
-- Checklist da sessão (até 4 itens)
---------------------------------------------------------------------------
local MAX_ITENS = 4

local function pendentes()
  local lista = {}
  for _, it in ipairs(db.itens or {}) do
    if not it.ok then table.insert(lista, it.t) end
  end
  return lista
end

-- Corta no limite de caracteres (UTF-8), sem quebrar letra acentuada ou CJK
local function encurtar(t, max)
  local n, fim = 0, #t
  for pos in t:gmatch("()[%z\1-\127\194-\244][\128-\191]*") do
    n = n + 1
    if n > max then fim = pos - 1; break end
  end
  if fim < #t then return t:sub(1, fim) .. "..." end
  return t
end

local function textoObjetivo()
  local p = pendentes()
  if #p == 0 then return nil end
  return table.concat(p, " / ")
end

---------------------------------------------------------------------------
-- Painel do objetivo
---------------------------------------------------------------------------
local painel = CreateFrame("Frame", "GoblinNannyPanel", UIParent, "BackdropTemplate")
painel:SetSize(280, 80)
caixa(painel, FUNDO_PAINEL, BORDA_BRONZE)
painel:SetMovable(true)
painel:SetClampedToScreen(true)
painel:EnableMouse(true)
painel:RegisterForDrag("LeftButton")
painel:Hide()

local pIcone = icone(painel, ICONE_OBJ, 14)
pIcone:SetPoint("TOPLEFT", 12, -11)
local pRotulo = texto(painel, 10, COR.ouro)
pRotulo:SetPoint("LEFT", pIcone, "RIGHT", 7, 0)
local pContagem = texto(painel, 10, COR.suave)
pContagem:SetPoint("TOPRIGHT", -92, -13)
pContagem:SetJustifyH("RIGHT")

local pVazio = texto(painel, 13, COR.corpo)
pVazio:SetPoint("TOPLEFT", 12, -33)
pVazio:SetWidth(256)
pVazio:SetText(L.PANEL_EMPTY)

local atualizarPainel -- definida abaixo
local janelas = {}    -- abrirPlanos, abrirConfig (definidas mais abaixo)

-- Botõezinhos no topo do painel: planos, configurações e minimizar
local function botaoTopo(xOff, dica, aoClicar)
  local b = CreateFrame("Button", nil, painel, "BackdropTemplate")
  b:SetSize(16, 16)
  b:SetPoint("TOPRIGHT", xOff, -10)
  caixa(b, FUNDO_CARTAO, BORDA_SUAVE)
  b:SetScript("OnEnter", function(s)
    s:SetBackdropBorderColor(1, 0.82, 0, 1)
    GameTooltip:SetOwner(s, "ANCHOR_TOP")
    GameTooltip:AddLine(dica)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(s)
    s:SetBackdropBorderColor(unpack(BORDA_SUAVE))
    GameTooltip_Hide()
  end)
  b:SetScript("OnClick", aoClicar)
  return b
end
local bMin = botaoTopo(-10, L.TIP_MIN, function()
  db.minimizado = not db.minimizado
  atualizarPainel()
end)
-- sinal de menos / mais desenhado, pra não depender da fonte de cada idioma
local bMinH = bMin:CreateTexture(nil, "OVERLAY")
bMinH:SetColorTexture(1, 0.82, 0, 1)
bMinH:SetSize(8, 2)
bMinH:SetPoint("CENTER")
local bMinV = bMin:CreateTexture(nil, "OVERLAY")
bMinV:SetColorTexture(1, 0.82, 0, 1)
bMinV:SetSize(2, 8)
bMinV:SetPoint("CENTER")
icone(botaoTopo(-30, L.CFG_TITLE, function() janelas.abrirConfig() end), "Interface\\Icons\\INV_Misc_Gear_01", 14):SetPoint("CENTER")
icone(botaoTopo(-50, L.PLANS_TITLE, function() janelas.abrirPlanos() end), "Interface\\Icons\\INV_Misc_Note_01", 14):SetPoint("CENTER")
do
  local q = texto(botaoTopo(-70, L.TUT_TITLE, function() janelas.tutorial() end), 12, COR.ouro)
  q:SetPoint("CENTER")
  q:SetText("?")
end

local linhas = {}
for i = 1, MAX_ITENS do
  local b = CreateFrame("Button", nil, painel)
  b:SetSize(256, 16)
  b:RegisterForClicks("LeftButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function() painel:StartMoving() end)
  b:SetScript("OnDragStop", function() painel:GetScript("OnDragStop")(painel) end)

  local q = CreateFrame("Frame", nil, b, "BackdropTemplate")
  q:SetSize(12, 12)
  q:SetPoint("TOPLEFT", 0, -2)
  caixa(q, { 0.04, 0.05, 0.06, 1 }, BORDA_OURO)
  local marca = q:CreateTexture(nil, "OVERLAY")
  marca:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
  marca:SetPoint("CENTER", 1, 0)
  marca:SetSize(18, 18)

  local t = texto(b, 13, COR.branco)
  t:SetPoint("TOPLEFT", 20, 0)
  t:SetWidth(236)
  t:SetSpacing(2)

  b.quadro, b.marca, b.txt = q, marca, t
  b:SetScript("OnClick", function()
    local it = db.itens and db.itens[i]
    if not it then return end
    it.ok = not it.ok
    atualizarPainel()
    if it.ok then
      if #pendentes() == 0 then
        PlaySound(SOUNDKIT.IG_QUEST_LIST_COMPLETE or 878, "Master")
      else
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856, "Master")
      end
    end
  end)
  b:SetScript("OnMouseUp", function(_, botaoMouse)
    if botaoMouse == "RightButton" then painel:GetScript("OnMouseUp")(painel, "RightButton") end
  end)
  b:SetScript("OnEnter", function() painel:GetScript("OnEnter")(painel) end)
  b:SetScript("OnLeave", GameTooltip_Hide)
  b:Hide()
  linhas[i] = b
end

local pLinha = painel:CreateTexture(nil, "ARTWORK")
pLinha:SetColorTexture(0.17, 0.16, 0.15, 1)
pLinha:SetHeight(1)
local pTempo = texto(painel, 11, COR.suave)
pTempo:SetPoint("TOPLEFT", pLinha, "BOTTOMLEFT", 0, -7)
local pDica = texto(painel, 11, COR.ouro)
pDica:SetPoint("TOPRIGHT", pLinha, "BOTTOMRIGHT", 0, -7)
pDica:SetJustifyH("RIGHT")
pDica:SetPoint("LEFT", pTempo, "RIGHT", 8, 0)
if pDica.SetWordWrap then pDica:SetWordWrap(false) end

atualizarPainel = function()
  local seg = time() - (db.sessaoInicio or time())
  pTempo:SetText(string.format(L.PANEL_SESSION, math.floor(seg / 3600), math.floor(seg % 3600 / 60)))
  local itens = db.itens or {}
  bMinV:SetShown(db.minimizado and true or false)

  if #itens == 0 then
    painel:SetBackdropBorderColor(unpack(BORDA_BRONZE))
    pIcone:SetDesaturated(true)
    pRotulo:SetText(L.PANEL_NO_GOAL)
    pRotulo:SetTextColor(unpack(COR.suave))
    pContagem:Hide()
    for _, b in ipairs(linhas) do b:Hide() end
    pLinha:Hide(); pTempo:Hide(); pDica:Hide()
    if db.minimizado then
      pVazio:Hide()
      painel:SetHeight(36)
    else
      pVazio:Show()
      painel:SetHeight(33 + pVazio:GetStringHeight() + 12)
    end
    return
  end

  pVazio:Hide()
  pIcone:SetDesaturated(false)
  local feitos = 0
  local y = -33
  for i, b in ipairs(linhas) do
    local it = itens[i]
    if it then
      b.txt:SetText(it.t)
      if it.ok then
        feitos = feitos + 1
        b.txt:SetTextColor(unpack(COR.riscado))
        b.marca:Show()
        b.quadro:SetBackdropBorderColor(unpack(BORDA_VERDE))
      else
        b.txt:SetTextColor(unpack(COR.branco))
        b.marca:Hide()
        b.quadro:SetBackdropBorderColor(unpack(BORDA_OURO))
      end
      local h = math.max(16, b.txt:GetStringHeight())
      b:SetHeight(h)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", 12, y)
      y = y - h - 7
      b:Show()
    else
      b:Hide()
    end
  end

  local tudo = feitos == #itens
  if tudo then
    painel:SetBackdropBorderColor(unpack(BORDA_VERDE))
    pRotulo:SetText(L.PANEL_ALL_DONE)
    pRotulo:SetTextColor(unpack(COR.verde))
    pDica:SetText(L.PANEL_NEXT_HINT)
    pDica:Show()
  else
    painel:SetBackdropBorderColor(unpack(BORDA_BRONZE))
    pRotulo:SetText(#itens == 1 and L.PANEL_GOAL or L.PANEL_GOALS)
    pRotulo:SetTextColor(unpack(COR.ouro))
    pDica:Hide()
  end
  pContagem:SetText(feitos .. "/" .. #itens)
  pContagem:SetShown(#itens > 1 or db.minimizado)

  if db.minimizado then
    for _, b in ipairs(linhas) do b:Hide() end
    pLinha:Hide(); pTempo:Hide(); pDica:Hide()
    painel:SetHeight(36)
    return
  end

  pLinha:ClearAllPoints()
  pLinha:SetPoint("TOPLEFT", painel, "TOPLEFT", 12, y - 2)
  pLinha:SetPoint("RIGHT", painel, "RIGHT", -12, 0)
  pLinha:Show(); pTempo:Show()
  painel:SetHeight(-y + 2 + 1 + 7 + 12 + 11)
end

painel:SetScript("OnDragStart", painel.StartMoving)
painel:SetScript("OnDragStop", function(self)
  self:StopMovingOrSizing()
  if self.SetUserPlaced then self:SetUserPlaced(false) end
  -- ancora pelo topo: ao minimizar, o painel encolhe de baixo pra cima
  local esq, topo = self:GetLeft(), self:GetTop()
  if esq and topo then
    db.pos = { "TOPLEFT", "BOTTOMLEFT", esq, topo }
    self:ClearAllPoints()
    self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", esq, topo)
  end
end)
painel:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
  GameTooltip:AddLine("Goblin Nanny")
  GameTooltip:AddLine(L.TIP_CLICK, 1, 1, 1)
  GameTooltip:AddLine(L.TIP_RIGHT, 1, 1, 1)
  GameTooltip:AddLine(L.TIP_DRAG, 1, 1, 1)
  GameTooltip:Show()
end)
painel:SetScript("OnLeave", GameTooltip_Hide)

---------------------------------------------------------------------------
-- Janela "O que você veio fazer hoje?" (checklist)
---------------------------------------------------------------------------
local editor = CreateFrame("Frame", "GoblinNannyEditor", UIParent, "BackdropTemplate")
editor:SetSize(480, 340)
editor:SetPoint("CENTER", 0, 120)
editor:SetFrameStrata("DIALOG")
caixa(editor, FUNDO_JANELA, BORDA_OURO)
editor:EnableMouse(true)
editor:Hide()
tinsert(UISpecialFrames, "GoblinNannyEditor")
editor:SetScript("OnHide", function(self)
  if self:IsShown() then return end -- só a UI escondida (Alt+Z)
  if baba.atual and baba.atual.login then
    baba.sair()
    if not db.tutorialVisto then
      C_Timer.After(1, function() if not baba.emTutorial() then janelas.tutorial() end end)
    end
  end
  if db then atualizarPainel(); painel:Show() end
end)

local eTitulo = texto(editor, 18, COR.ouro)
eTitulo:SetPoint("TOP", 0, -20)
eTitulo:SetJustifyH("CENTER")
eTitulo:SetText(L.EDITOR_TITLE)

local eRotulo = texto(editor, 11, COR.suave)
eRotulo:SetPoint("TOPLEFT", 24, -54)
eRotulo:SetText(L.EDITOR_HINT)

local campos = {}
local salvarObjetivo, fecharEditor -- definidas abaixo

for i = 1, MAX_ITENS do
  local n = texto(editor, 13, COR.ouro)
  n:SetPoint("TOPLEFT", 26, -80 - (i - 1) * 40)
  n:SetText(i .. ".")

  local c = CreateFrame("EditBox", nil, editor, "BackdropTemplate")
  c:SetSize(408, 34)
  c:SetPoint("TOPLEFT", 48, -70 - (i - 1) * 40)
  caixa(c, { 0.04, 0.05, 0.06, 1 }, i == 1 and BORDA_OURO or BORDA_SUAVE)
  c:SetFont(FONTE, 14, "")
  c:SetTextColor(1, 1, 1)
  c:SetTextInsets(12, 12, 0, 0)
  c:SetAutoFocus(false)
  c:SetMaxLetters(100)
  c:SetScript("OnEditFocusGained", function(s) s:SetBackdropBorderColor(unpack(BORDA_OURO)) end)
  c:SetScript("OnEditFocusLost", function(s) s:SetBackdropBorderColor(unpack(BORDA_SUAVE)) end)
  c:SetScript("OnEnterPressed", function()
    if i < MAX_ITENS and strtrim(c:GetText() or "") ~= "" then campos[i + 1]:SetFocus() else salvarObjetivo() end
  end)
  c:SetScript("OnTabPressed", function() campos[i % MAX_ITENS + 1]:SetFocus() end)
  c:SetScript("OnEscapePressed", function() fecharEditor() end)
  campos[i] = c
end

salvarObjetivo = function()
  local antigos = {}
  for _, it in ipairs(db.itens or {}) do antigos[it.t] = it.ok end
  local novos = {}
  for _, c in ipairs(campos) do
    local t = strtrim(c:GetText() or "")
    if t ~= "" then table.insert(novos, { t = t, ok = antigos[t] or false }) end
  end
  db.itens = (#novos > 0) and novos or nil
  editor:Hide()
  atualizarPainel()
  painel:Show()
end

fecharEditor = function()
  editor:Hide()
  atualizarPainel()
  painel:Show()
end

local x = 24
for _, nome in ipairs({ L.CHIP_DUNGEON, L.CHIP_LEVEL, L.CHIP_FARM, L.CHIP_PROFESSION, L.CHIP_QUESTS }) do
  local chipB = botao(editor, 10, 28, nome, "chip", function()
    local alvo = campos[MAX_ITENS]
    for _, c in ipairs(campos) do
      if strtrim(c:GetText() or "") == "" then alvo = c; break end
    end
    alvo:SetText(nome .. ": ")
    alvo:SetFocus()
    alvo:SetCursorPosition(alvo:GetNumLetters())
  end)
  -- largura pelo texto renderizado (UTF-8/CJK), nunca menor que a estimativa antiga
  local nLetras = strlenutf8 and strlenutf8(nome) or #nome
  local largura = math.ceil(math.max(chipB.txt:GetStringWidth() or 0, nLetras * 7)) + 24
  chipB:SetWidth(largura)
  chipB:SetPoint("TOPLEFT", x, -236)
  x = x + largura + 8
end

local eBora = botao(editor, 120, 38, L.BTN_GO, "primario", function() salvarObjetivo() end)
eBora:SetPoint("BOTTOMRIGHT", -24, 20)
local eAgora = botao(editor, 120, 38, L.BTN_NOT_NOW, "secundario", function() fecharEditor() end)
eAgora:SetPoint("RIGHT", eBora, "LEFT", -10, 0)

local ePlanos = botao(editor, 130, 38, L.PLANS_TITLE, "secundario", function()
  salvarObjetivo()
  janelas.abrirPlanos()
end)
ePlanos:SetPoint("BOTTOMLEFT", 24, 20)
ePlanos:SetWidth(math.min(182, math.max(110, math.ceil(ePlanos.txt:GetStringWidth() or 0) + 24)))

local function abrirEditor(entrada)
  editor:ClearAllPoints()
  if entrada and not baba.combate then
    baba.login()
    local canto = db.lado == "R" and "TOPRIGHT" or "TOPLEFT"
    editor:SetClampedToScreen(true)
    editor:SetPoint(canto, UIParent, "BOTTOMLEFT", baba.balaoX, baba.balaoY - 10)
  else
    editor:SetPoint("CENTER", 0, 120)
  end
  for i, c in ipairs(campos) do
    local it = db.itens and db.itens[i]
    c:SetText(it and it.t or "")
  end
  editor:Show()
  local alvo = campos[1]
  for _, c in ipairs(campos) do
    if strtrim(c:GetText() or "") == "" then alvo = c; break end
  end
  alvo:SetFocus()
end

painel:SetScript("OnMouseUp", function(_, botaoMouse)
  if botaoMouse == "RightButton" then abrirEditor() end
end)

---------------------------------------------------------------------------
-- Planos de longo prazo (salvos por personagem)
---------------------------------------------------------------------------
do
  local MAX_PLANOS = 8
  local f = CreateFrame("Frame", "GoblinNannyPlans", UIParent, "BackdropTemplate")
  f:SetSize(520, 96 + MAX_PLANOS * 38 + 58)
  f:SetPoint("CENTER", 0, 40)
  f:SetFrameStrata("DIALOG")
  caixa(f, FUNDO_JANELA, BORDA_OURO)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:Hide()
  tinsert(UISpecialFrames, "GoblinNannyPlans")

  local t = texto(f, 18, COR.ouro)
  t:SetPoint("TOP", 0, -20)
  t:SetText(L.PLANS_TITLE)
  local d = texto(f, 11, COR.suave)
  d:SetPoint("TOPLEFT", 24, -50)
  d:SetWidth(472)
  d:SetText(L.PLANS_HINT)

  local linhasP = {}
  local function pintar(l)
    l.marca:SetShown(l.ok)
    l.quadro:SetBackdropBorderColor(unpack(l.ok and BORDA_VERDE or BORDA_OURO))
    l.campo:SetTextColor(unpack(l.ok and COR.riscado or COR.branco))
    local tx = strtrim(l.campo:GetText() or "")
    if l.exemplo then l.exemplo:SetShown(tx == "" and not l.campo:HasFocus()) end
    -- o botão diz se a meta já está na lista de hoje
    local naLista = false
    for _, it in ipairs(db and db.itens or {}) do if tx ~= "" and it.t == tx then naLista = true end end
    if l.hoje then
      l.hoje.txt:SetText(naLista and L.BTN_ADDED or L.BTN_TODAY)
      l.hoje.txt:SetTextColor(unpack(naLista and COR.verde or tx == "" and COR.suave or COR.ouro))
    end
  end
  local function salvar()
    local lista = {}
    for _, l in ipairs(linhasP) do
      local tx = strtrim(l.campo:GetText() or "")
      if tx ~= "" then table.insert(lista, { t = tx, ok = l.ok or false }) end
    end
    cdb.planos = lista
  end

  for i = 1, MAX_PLANOS do
    local l = { ok = false }
    local y = -84 - (i - 1) * 38
    l.quadro = CreateFrame("Button", nil, f, "BackdropTemplate")
    l.quadro:SetSize(18, 18)
    l.quadro:SetPoint("TOPLEFT", 24, y - 7)
    caixa(l.quadro, { 0.04, 0.05, 0.06, 1 }, BORDA_OURO)
    l.marca = l.quadro:CreateTexture(nil, "OVERLAY")
    l.marca:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    l.marca:SetPoint("CENTER", 1, 0)
    l.marca:SetSize(24, 24)
    l.quadro:SetScript("OnClick", function()
      if strtrim(l.campo:GetText() or "") == "" then return end
      l.ok = not l.ok
      pintar(l)
      salvar()
    end)

    local c = CreateFrame("EditBox", nil, f, "BackdropTemplate")
    c:SetSize(350, 32)
    c:SetPoint("TOPLEFT", 52, y)
    caixa(c, { 0.04, 0.05, 0.06, 1 }, BORDA_SUAVE)
    c:SetFont(FONTE, 13, "")
    c:SetTextInsets(10, 10, 0, 0)
    c:SetAutoFocus(false)
    c:SetMaxLetters(100)
    if i == 1 then
      l.exemplo = texto(c, 13, { 0.45, 0.43, 0.40 })
      l.exemplo:SetPoint("LEFT", 10, 0)
      l.exemplo:SetText(L.PLANS_EXAMPLE)
    end
    c:SetScript("OnTextChanged", function() pintar(l) end)
    c:SetScript("OnEditFocusGained", function(s) s:SetBackdropBorderColor(unpack(BORDA_OURO)); pintar(l) end)
    c:SetScript("OnEditFocusLost", function(s) s:SetBackdropBorderColor(unpack(BORDA_SUAVE)); salvar(); pintar(l) end)
    c:SetScript("OnEscapePressed", function() f:Hide() end)
    c:SetScript("OnEnterPressed", function() linhasP[i % MAX_PLANOS + 1].campo:SetFocus() end)
    c:SetScript("OnTabPressed", function() linhasP[i % MAX_PLANOS + 1].campo:SetFocus() end)
    l.campo = c

    local hoje = botao(f, 84, 32, L.BTN_TODAY, "chip", function()
      local tx = strtrim(c:GetText() or "")
      if tx == "" then return end
      db.itens = db.itens or {}
      for _, it in ipairs(db.itens) do
        if it.t == tx then return end
      end
      if #db.itens >= MAX_ITENS then msg(L.PLANS_FULL); return end
      table.insert(db.itens, { t = tx, ok = false })
      if not janelas.mudo then msg(string.format(L.PLANS_ADDED, tx)) end
      atualizarPainel()
      painel:Show()
      pintar(l)
    end)
    l.hoje = hoje
    hoje:SetPoint("TOPLEFT", 412, y)
    linhasP[i] = l
  end

  local ok = botao(f, 120, 38, L.BTN_CLOSE, "primario", function() f:Hide() end)
  ok:SetPoint("BOTTOMRIGHT", -24, 18)
  f:SetScript("OnHide", function(self)
    if self:IsShown() or not cdb then return end
    salvar()
  end)

  janelas.planos, janelas.hoje, janelas.linha1, janelas.pintar = f, linhasP[1].hoje, linhasP[1], pintar
  janelas.abrirPlanos = function()
    if f:IsShown() then f:Hide(); return end
    for i, l in ipairs(linhasP) do
      local it = cdb.planos and cdb.planos[i]
      l.ok = it and it.ok or false
      l.campo:SetText(it and it.t or "")
      l.campo:SetCursorPosition(0)
      pintar(l)
    end
    f:Show()
  end
end

---------------------------------------------------------------------------
-- Configurações
---------------------------------------------------------------------------
do
  -- chave, rótulo, passo, mínimo, máximo, aceita desligar, unidade
  local NUM = {
    { "pullSeg",   L.CFG_SEC,     1,  1,  30,  false, "s" },
    { "cidadeMin", L.CFG_CITY,    1,  1,  120, true,  "min" },
    { "janelaMin", L.CFG_WINDOW,  1,  1,  60,  true,  "min" },
    { "leilaoMin", L.CFG_AUCTION, 1,  1,  60,  true,  "min" },
    { "profMin",   L.CFG_CRAFT,   1,  1,  60,  true,  "min" },
    { "filaMin",   L.CFG_QUEUE,   1,  1,  120, true,  "min" },
    { "desvioMin", L.CFG_IDLE,    1,  1,  120, true,  "min" },
    { "pausaMin",  L.CFG_BREAK,   15, 15, 600, true,  "min" },
    { "questMin",  L.CFG_QUEST,   5,  5,  240, true,  "min" },
    { "reparoPct", L.CFG_REPAIR,  5,  0,  100, false, "%" },
    { "bolsaMin",  L.CFG_BAG,     1,  0,  40,  false, "" },
  }
  local f = CreateFrame("Frame", "GoblinNannyConfig", UIParent, "BackdropTemplate")
  f:SetSize(500, 62 + (#NUM + 4) * 34 + 70)
  f:SetPoint("CENTER", 0, 20)
  f:SetFrameStrata("DIALOG")
  caixa(f, FUNDO_JANELA, BORDA_OURO)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:Hide()
  tinsert(UISpecialFrames, "GoblinNannyConfig")

  local t = texto(f, 18, COR.ouro)
  t:SetPoint("TOP", 0, -20)
  t:SetText(L.CFG_TITLE)

  local atualizar = {}
  local y = -58
  local function linha(rotulo)
    local r = texto(f, 13, COR.texto)
    r:SetPoint("TOPLEFT", 24, y - 7)
    r:SetWidth(310)
    if r.SetWordWrap then r:SetWordWrap(false) end
    r:SetText(rotulo)
    local yy = y
    y = y - 34
    return yy
  end

  for _, op in ipairs({ { "pullAtivo", L.CFG_PULL }, { "pullOverlay", L.CFG_SCREEN } }) do
    local yy = linha(op[2])
    local c = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    c:SetSize(26, 26)
    c:SetPoint("TOPRIGHT", -67, yy)
    c:SetScript("OnClick", function(s) db[op[1]] = s:GetChecked() and true or false end)
    table.insert(atualizar, function() c:SetChecked(db[op[1]]) end)
  end

  for _, op in ipairs({
    { "tamanho", L.CFG_SIZE, { 1, 2, 3 }, { L.SIZE_1, L.SIZE_2, L.SIZE_3 } },
    { "lado",    L.CFG_SIDE, { "L", "R" }, { L.SIDE_L, L.SIDE_R } },
  }) do
    local yy = linha(op[2])
    local b
    local function mostrar()
      for i, v in ipairs(op[3]) do
        if db[op[1]] == v then b.txt:SetText(op[4][i]) end
      end
    end
    b = botao(f, 140, 26, "", "chip", function()
      for i, v in ipairs(op[3]) do
        if db[op[1]] == v then db[op[1]] = op[3][i % #op[3] + 1]; break end
      end
      mostrar()
    end)
    b:SetPoint("TOPRIGHT", -24, yy)
    janelas[op[1]] = b
    table.insert(atualizar, mostrar)
  end

  for _, op in ipairs(NUM) do
    local chave, rotulo, passo, minimo, maximo, desliga, un = unpack(op)
    local yy = linha(rotulo)
    local valor = texto(f, 13, COR.ouro)
    valor:SetPoint("TOPRIGHT", -56, yy - 7)
    valor:SetWidth(76)
    valor:SetJustifyH("CENTER")
    local function mostrar()
      local v = db[chave]
      valor:SetText((desliga and v == 0) and L.CFG_OFF or (v .. (un == "" and "" or (un == "%" and "%" or " " .. un))))
    end
    local function mudar(dir)
      local v = db[chave]
      if dir > 0 then
        v = (v < minimo) and minimo or math.min(maximo, v + passo)
      else
        v = v - passo
        if v < minimo then v = desliga and 0 or minimo end
      end
      db[chave] = v
      if chave == "pausaMin" then db.proxPausa = nil end
      mostrar()
    end
    botao(f, 28, 26, "-", "chip", function() mudar(-1) end):SetPoint("TOPRIGHT", -136, yy)
    botao(f, 28, 26, "+", "chip", function() mudar(1) end):SetPoint("TOPRIGHT", -24, yy)
    table.insert(atualizar, mostrar)
  end

  local ok = botao(f, 120, 38, L.BTN_CLOSE, "primario", function() f:Hide() end)
  ok:SetPoint("BOTTOMRIGHT", -24, 18)

  janelas.config = f
  janelas.abrirConfig = function()
    if f:IsShown() then f:Hide(); return end
    for _, fn in ipairs(atualizar) do fn() end
    f:Show()
  end
end

---------------------------------------------------------------------------
-- Tutorial: a babá explica e um cursor de mentira usa a interface de verdade.
-- Roda com dados de exemplo; a lista e os planos do jogador voltam no fim.
---------------------------------------------------------------------------
do
  local realce = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
  realce:SetFrameStrata("FULLSCREEN")
  realce:SetBackdrop({ edgeFile = BRANCO8, edgeSize = 3 })
  realce:SetBackdropBorderColor(1, 0.82, 0, 1)
  realce:EnableMouse(true) -- durante a demonstração, o clique do jogador não mexe no exemplo
  realce:Hide()
  baba.realce = realce

  local function contornar(alvo)
    realce:ClearAllPoints()
    realce:SetPoint("TOPLEFT", alvo, "TOPLEFT", -6, 6)
    realce:SetPoint("BOTTOMRIGHT", alvo, "BOTTOMRIGHT", 6, -6)
    realce:Show()
  end

  -- Cursor de demonstração
  local demo = CreateFrame("Frame", nil, UIParent)
  demo:SetAllPoints(UIParent)
  demo:SetFrameStrata("TOOLTIP")
  demo:Hide()
  local anel = demo:CreateTexture(nil, "ARTWORK")
  anel:SetTexture("Interface\\AddOns\\GoblinNanny\\media\\anel")
  anel:SetVertexColor(1, 0.82, 0)
  anel:Hide()
  local seta = demo:CreateTexture(nil, "OVERLAY")
  seta:SetTexture("Interface\\CURSOR\\Point")
  seta:SetSize(36, 36)
  local etiqueta = CreateFrame("Frame", nil, demo, "BackdropTemplate")
  caixa(etiqueta, { 0.48, 0.11, 0.07, 1 }, { 0.79, 0.64, 0.15, 1 })
  local etiquetaTxt = texto(etiqueta, 14, COR.ouro)
  etiquetaTxt:SetPoint("CENTER")
  etiqueta:Hide()
  local cx, cy = 0, 0

  local function porCursor(x, y)
    cx, cy = x, y
    seta:ClearAllPoints()
    seta:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    etiqueta:ClearAllPoints()
    etiqueta:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x + 28, y - 22)
  end

  -- Estas rodam dentro de uma corrotina: cada yield devolve o tempo do quadro
  local function espera(t)
    while t > 0 do t = t - coroutine.yield() end
  end
  local function animar(dur, fn)
    local t = 0
    while t < dur do
      t = t + coroutine.yield()
      local p = math.min(1, t / dur)
      fn(p * p * (3 - 2 * p))
    end
  end
  local function ir(alvo, fx, fy)
    local e, b = alvo:GetLeft(), alvo:GetBottom()
    if not (e and b) then return end
    local x0, y0 = cx, cy
    local x1, y1 = e + alvo:GetWidth() * (fx or 0.5), b + alvo:GetHeight() * (fy or 0.5)
    animar(0.8, function(p) porCursor(x0 + (x1 - x0) * p, y0 + (y1 - y0) * p) end)
    espera(0.25)
  end
  local function etiquetar(t)
    etiquetaTxt:SetText(t)
    etiqueta:SetSize(math.ceil(etiquetaTxt:GetStringWidth() or 40) + 18, 24)
    etiqueta:Show()
  end
  local function clicar(rotulo, fn)
    etiquetar(rotulo)
    espera(0.5)
    anel:Show()
    animar(0.25, function(p)
      anel:ClearAllPoints()
      anel:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx + 4, cy - 4)
      anel:SetSize(16 + 44 * p, 16 + 44 * p)
      anel:SetAlpha(1 - p * 0.8)
    end)
    anel:Hide()
    fn()
    espera(0.45)
    etiqueta:Hide()
  end
  local function digitar(campo, t)
    campo:SetText("")
    for pos in t:gmatch("[%z\1-\127\194-\244][\128-\191]*()") do
      campo:SetText(t:sub(1, pos - 1))
      espera(0.05)
    end
    espera(0.4)
  end

  local function aoLado(j, abrir)
    if not j:IsShown() then abrir() end
    j:ClearAllPoints()
    j:SetClampedToScreen(true)
    j:SetPoint("RIGHT", UIParent, "RIGHT", -24, 0)
  end
  local function posPainel()
    painel:ClearAllPoints()
    if db.pos then
      painel:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4])
    else
      painel:SetPoint("TOP", 0, -120)
    end
  end
  local function lista(...)
    db.itens = {}
    for _, t in ipairs({ ... }) do table.insert(db.itens, { t = t, ok = false }) end
    db.minimizado = false
    atualizarPainel()
    painel:Show()
  end

  -- Vitrine do passo 5: as poses dos avisos
  local vitrine = CreateFrame("Frame", nil, UIParent)
  vitrine:SetSize(520, 170)
  vitrine:SetPoint("RIGHT", -30, 60)
  vitrine:SetFrameStrata("HIGH")
  vitrine:Hide()
  local poses = {}
  for i, n in ipairs({ "cidade", "bolsa", "quest", "pausa", "pull" }) do
    local t = vitrine:CreateTexture(nil, "ARTWORK")
    t:SetTexture("Interface\\AddOns\\GoblinNanny\\media\\" .. n)
    t:SetSize(108, n == "pull" and 132 or 158)
    t:SetPoint("BOTTOMLEFT", (i - 1) * 104, 0)
    poses[i] = t
  end

  local ROTEIRO = {
    function() -- escrever a lista
      editor:Hide()
      lista()
      contornar(painel)
      espera(0.6)
      ir(painel, 0.45, 0.4)
      clicar(L.DEMO_RIGHT, function()
        for _, c in ipairs(campos) do c:SetText(""); c:ClearFocus() end
        editor:Show()
        aoLado(editor, function() end)
        contornar(editor)
      end)
      ir(campos[1], 0.6, 0.4)
      digitar(campos[1], L.DEMO_1)
      ir(campos[2], 0.6, 0.4)
      digitar(campos[2], L.DEMO_2)
      ir(eBora)
      clicar(L.DEMO_CLICK, function() salvarObjetivo() end)
      contornar(painel)
      espera(2.5)
    end,
    function() -- marcar, encolher e arrastar
      posPainel()
      lista(L.DEMO_1, L.DEMO_2)
      contornar(painel)
      espera(0.5)
      ir(linhas[1], 0.3, 0.5)
      clicar(L.DEMO_CLICK, function() db.itens[1].ok = true; atualizarPainel() end)
      ir(bMin)
      clicar(L.DEMO_CLICK, function() db.minimizado = true; atualizarPainel() end)
      espera(0.6)
      clicar(L.DEMO_CLICK, function() db.minimizado = false; atualizarPainel() end)
      ir(painel, 0.4, 0.12)
      etiquetar(L.DEMO_DRAG)
      local e, t = painel:GetLeft(), painel:GetTop()
      if e and t then
        local x, y = cx, cy
        for _, ida in ipairs({ true, false }) do
          animar(0.8, function(p)
            local q = ida and p or 1 - p
            painel:ClearAllPoints()
            painel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", e + 90 * q, t - 50 * q)
            porCursor(x + 90 * q, y - 50 * q)
          end)
          espera(0.3)
        end
      end
      etiqueta:Hide()
      posPainel()
      espera(1.8)
    end,
    function() -- escrever um plano
      aoLado(janelas.planos, janelas.abrirPlanos)
      contornar(janelas.planos)
      janelas.linha1.campo:SetText("")
      janelas.pintar(janelas.linha1)
      espera(0.8)
      ir(janelas.linha1.campo, 0.6, 0.4)
      digitar(janelas.linha1.campo, L.DEMO_3)
      janelas.pintar(janelas.linha1)
      espera(2.5)
    end,
    function() -- mandar o plano pra lista de hoje
      lista(L.DEMO_1, L.DEMO_2)
      aoLado(janelas.planos, janelas.abrirPlanos)
      janelas.linha1.campo:SetText(L.DEMO_3)
      janelas.pintar(janelas.linha1)
      contornar(janelas.hoje)
      espera(0.6)
      ir(janelas.hoje)
      clicar(L.DEMO_CLICK, function() janelas.hoje:GetScript("OnClick")(janelas.hoje) end)
      espera(0.6)
      contornar(painel) -- olha ele na lista do dia
      ir(linhas[3], 0.5, 0.3)
      espera(2.2)
    end,
    function() -- os avisos vêm sozinhos
      realce:Hide()
      seta:Hide()
      vitrine:Show()
      for _, t in ipairs(poses) do t:SetAlpha(0) end
      for _, t in ipairs(poses) do
        animar(0.35, function(p) t:SetAlpha(p) end)
        espera(0.25)
      end
      espera(4)
    end,
    function() -- configurações
      aoLado(janelas.config, janelas.abrirConfig)
      contornar(janelas.config)
      espera(0.8)
      ir(janelas.tamanho)
      for _ = 1, 3 do
        clicar(L.DEMO_CLICK, function() janelas.tamanho:GetScript("OnClick")(janelas.tamanho) end)
      end
      espera(2)
    end,
  }

  local passo, co = 0, nil

  local function guardar()
    if db.tutSalvo then return end
    db.tutSalvo = { itens = db.itens, min = db.minimizado, tamanho = db.tamanho }
    cdb.tutPlanos = cdb.planos or {}
    cdb.planos = {}
  end
  -- Também chamada ao carregar, caso o jogo tenha fechado no meio do tutorial
  baba.devolver = function()
    local g = db.tutSalvo
    if g then
      db.itens, db.minimizado, db.tamanho = g.itens, g.min, g.tamanho
      db.tutSalvo = nil
    end
    if cdb.tutPlanos then cdb.planos, cdb.tutPlanos = cdb.tutPlanos, nil end
  end

  local function limparCena()
    co = nil
    demo:Hide(); etiqueta:Hide(); anel:Hide(); realce:Hide(); vitrine:Hide()
    editor:Hide()
    for _, j in ipairs({ janelas.planos, janelas.config }) do
      j:Hide()
      j:ClearAllPoints()
      j:SetPoint("CENTER", 0, 30)
    end
    posPainel()
  end

  local function encerrar()
    passo = 0
    limparCena()
    janelas.mudo = nil
    baba.devolver()
    db.tutorialVisto = true
    atualizarPainel()
    painel:Show()
    if baba.atual and baba.atual.tut then baba.sair() end
  end

  local function mostrar(n)
    limparCena()
    passo = n
    if n ~= 5 then seta:Show() end
    if cx == 0 then porCursor(UIParent:GetWidth() * 0.5, UIParent:GetHeight() * 0.4) end
    demo:Show()
    co = coroutine.create(function()
      while true do ROTEIRO[n]() end
    end)
    baba.passo(ns.FALAS.TUT[n], n, #ns.FALAS.TUT)
  end

  demo:SetScript("OnUpdate", function(_, passou)
    if not co then return end
    local atual = co
    local ok, erro = coroutine.resume(co, passou)
    if not ok then
      -- a demonstração nunca pode prender os dados do jogador
      if co == atual then encerrar() end
      geterrorhandler()(erro)
    end
  end)

  baba.aoAvancar = function()
    if passo == 0 then return end
    if passo >= #ns.FALAS.TUT then encerrar() else mostrar(passo + 1) end
  end
  baba.aoPular = encerrar
  baba.emTutorial = function() return passo > 0 end
  baba.pararTutorial = function() if passo > 0 then encerrar() end end
  janelas.tutorial = function()
    if baba.combate then return end
    if passo > 0 then encerrar(); return end
    editor:Hide()
    guardar()
    janelas.mudo = true
    mostrar(1)
  end
end

---------------------------------------------------------------------------
-- Tela de boas-vindas
---------------------------------------------------------------------------
local boas = CreateFrame("Frame", "GoblinNannyWelcome", UIParent, "BackdropTemplate")
boas:SetSize(760, 600)
boas:SetPoint("CENTER")
boas:SetFrameStrata("DIALOG")
caixa(boas, FUNDO_JANELA, BORDA_BRONZE)
boas:EnableMouse(true)
boas:SetMovable(true)
boas:RegisterForDrag("LeftButton")
boas:SetScript("OnDragStart", boas.StartMoving)
boas:SetScript("OnDragStop", boas.StopMovingOrSizing)
boas:Hide()
tinsert(UISpecialFrames, "GoblinNannyWelcome")

local bIcone = icone(boas, ICONE_FOCO, 60)
bIcone:SetPoint("TOPLEFT", 32, -28)
local bMoldura = CreateFrame("Frame", nil, boas, "BackdropTemplate")
bMoldura:SetPoint("TOPLEFT", bIcone, -2, 2)
bMoldura:SetPoint("BOTTOMRIGHT", bIcone, 2, -2)
bMoldura:SetBackdrop({ edgeFile = BRANCO8, edgeSize = 2 })
bMoldura:SetBackdropBorderColor(unpack(BORDA_OURO))

local bOlho = texto(boas, 10, COR.suave)
bOlho:SetPoint("TOPLEFT", bIcone, "TOPRIGHT", 16, -4)
bOlho:SetText(L.WELCOME_EYEBROW .. "  ·  V1.2")
local bTitulo = texto(boas, 34, COR.ouro)
bTitulo:SetPoint("TOPLEFT", bOlho, "BOTTOMLEFT", 0, -4)
bTitulo:SetText("Goblin Nanny")

local bFechar = CreateFrame("Button", nil, boas, "UIPanelCloseButton")
bFechar:SetPoint("TOPRIGHT", -6, -6)

local bIntro = texto(boas, 14, { 0.84, 0.82, 0.78 })
bIntro:SetPoint("TOPLEFT", 32, -100)
bIntro:SetWidth(680)
bIntro:SetSpacing(3)
bIntro:SetText(L.WELCOME_INTRO)

local CARTOES = {
  { ICONE_OBJ,    L.CARD1_TITLE, L.CARD1_DESC },
  { ICONE_CIDADE, L.CARD2_TITLE, L.CARD2_DESC },
  { ICONE_PULL,   L.CARD3_TITLE, L.CARD3_DESC },
  { ICONE_PAUSA,  L.CARD4_TITLE, L.CARD4_DESC },
}
for i, c in ipairs(CARTOES) do
  local col, lin = (i - 1) % 2, math.floor((i - 1) / 2)
  local f = CreateFrame("Frame", nil, boas, "BackdropTemplate")
  f:SetSize(341, 118)
  f:SetPoint("TOPLEFT", 32 + col * 355, -152 - lin * 130)
  caixa(f, FUNDO_CARTAO, BORDA_SUAVE)
  local ic = icone(f, c[1], 26)
  ic:SetPoint("TOPLEFT", 14, -14)
  local t = texto(f, 14, COR.ouro)
  t:SetPoint("TOPLEFT", ic, "TOPRIGHT", 12, -1)
  t:SetText(c[2])
  local d = texto(f, 12, COR.corpo)
  d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -7)
  d:SetWidth(275)
  d:SetSpacing(2)
  d:SetText(c[3])
end

local function quadroDica(xOff, rotulo, corpo)
  local f = CreateFrame("Frame", nil, boas, "BackdropTemplate")
  f:SetSize(341, 88)
  f:SetPoint("TOPLEFT", 32 + xOff, -414)
  caixa(f, FUNDO_FUNDO, BORDA_SUAVE)
  local r = texto(f, 10, COR.suave)
  r:SetPoint("TOPLEFT", 14, -12)
  r:SetText(rotulo)
  local b = texto(f, 12, { 0.84, 0.82, 0.78 })
  b:SetPoint("TOPLEFT", r, "BOTTOMLEFT", 0, -8)
  b:SetWidth(313)
  b:SetSpacing(4)
  b:SetText(corpo)
end
quadroDica(0, L.TIPBOX_PANEL, L.TIPBOX_PANEL_BODY)
quadroDica(355, L.TIPBOX_CMDS, L.TIPBOX_CMDS_BODY)

local bLinha = boas:CreateTexture(nil, "ARTWORK")
bLinha:SetColorTexture(0.17, 0.16, 0.15, 1)
bLinha:SetHeight(1)
bLinha:SetPoint("TOPLEFT", 32, -520)
bLinha:SetPoint("TOPRIGHT", -32, -520)

local bCheck = CreateFrame("CheckButton", nil, boas, "UICheckButtonTemplate")
bCheck:SetSize(26, 26)
bCheck:SetPoint("BOTTOMLEFT", 28, 26)
local bCheckTxt = texto(boas, 13, COR.suave)
bCheckTxt:SetPoint("LEFT", bCheck, "RIGHT", 4, 0)
bCheckTxt:SetText(L.DONT_SHOW)

local abrirEditorDepois = false
local bDefinir = botao(boas, 180, 40, L.BTN_SET_GOALS, "primario", function()
  abrirEditorDepois = true
  boas:Hide()
end)
bDefinir:SetPoint("BOTTOMRIGHT", -32, 22)

boas:SetScript("OnHide", function(self)
  if self:IsShown() then return end -- só a UI escondida (Alt+Z)
  db.ocultarBoasVindas = bCheck:GetChecked() and true or false
  if abrirEditorDepois or not db.itens then
    abrirEditorDepois = false
    C_Timer.After(0.1, function() abrirEditor(true) end)
  end
end)

local function abrirBoasVindas()
  bCheck:SetChecked(db.ocultarBoasVindas)
  boas:Show()
end

---------------------------------------------------------------------------
-- Bolsa
---------------------------------------------------------------------------
local function espacosLivres()
  local livres = 0
  for bag = 0, 4 do
    local n, fam
    if C_Container and C_Container.GetContainerNumFreeSlots then
      n, fam = C_Container.GetContainerNumFreeSlots(bag)
    elseif GetContainerNumFreeSlots then
      n, fam = GetContainerNumFreeSlots(bag)
    end
    if n and (fam == nil or fam == 0) then livres = livres + n end
  end
  return livres
end

local function textoBolsa(l)
  if l == 0 then return L.BAG_FULL end
  return string.format(l == 1 and L.BAG_ALMOST_ONE or L.BAG_ALMOST_MANY, l)
end

local function avisarBolsa(l)
  baba.avisar(l > 1 and "BOLSA" or "CHEIA", "bolsa", false, { n = l }, textoBolsa(l))
end

---------------------------------------------------------------------------
-- Quests prontas perto de onde foram pegas
---------------------------------------------------------------------------
local function questsDoLog()
  local lista = {}
  local recolhido = false
  local n = 0
  if GetNumQuestLogEntries then
    n = GetNumQuestLogEntries()
  elseif C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
    n = C_QuestLog.GetNumQuestLogEntries()
  end
  for i = 1, n do
    if GetQuestLogTitle then
      local titulo, _, _, cabecalho, fechado, completa, _, id = GetQuestLogTitle(i)
      if cabecalho and fechado then recolhido = true end
      if titulo and not cabecalho then
        table.insert(lista, { id = id or titulo, titulo = titulo, completa = (completa == 1 or completa == true) })
      end
    elseif C_QuestLog and C_QuestLog.GetInfo then
      local info = C_QuestLog.GetInfo(i)
      if info and info.isHeader and info.isCollapsed then recolhido = true end
      if info and not info.isHeader and not info.isHidden then
        table.insert(lista, { id = info.questID, titulo = info.title, completa = C_QuestLog.IsComplete(info.questID) })
      end
    end
  end
  return lista, recolhido
end

local function posAtual()
  if not (C_Map and C_Map.GetBestMapForUnit) then return end
  local m = C_Map.GetBestMapForUnit("player")
  if not m then return end
  local p = C_Map.GetPlayerMapPosition(m, "player")
  if not p then return m end
  local x, y = p:GetXY()
  return m, x, y
end

local aceitouEm, logPronto = 0, false
local avisadoQ = {}      -- último aviso de "é aqui"
local avisadoLonge = {}  -- último aviso de "é lá em tal lugar"
local vezesPerto, vezesLonge = {}, {} -- quantas vezes já falou, pra não ser chata
local estavaPronta, recemProntas = {}, {}
local avisarRecemProntas -- definida abaixo

-- Guarda onde cada quest nova foi pega; esquece as que saíram do log
local function sincronizarQuests()
  local lista, recolhido = questsDoLog()
  local noLog = {}
  local recente = GetTime() - aceitouEm < 3
  for _, q in ipairs(lista) do
    noLog[q.id] = true
    if q.completa and estavaPronta[q.id] == false then table.insert(recemProntas, q) end
    estavaPronta[q.id] = q.completa and true or false
    if not cdb.quests[q.id] then
      if recente then
        local m, x, y = posAtual()
        cdb.quests[q.id] = { mapa = m, x = x, y = y, zona = GetRealZoneText(), sub = GetSubZoneText() }
      else
        cdb.quests[q.id] = { semLocal = true }
      end
    end
  end
  -- Com algum cabeçalho recolhido o log não mostra todas as quests: não apaga nada
  if logPronto and not recolhido then
    for id in pairs(cdb.quests) do
      if not noLog[id] then cdb.quests[id] = nil; estavaPronta[id] = nil end
    end
  end
  if #recemProntas > 0 then avisarRecemProntas() end
end

local syncAgendado = false
local function agendarSync()
  if syncAgendado then return end
  syncAgendado = true
  C_Timer.After(0.4, function() syncAgendado = false; sincronizarQuests() end)
end

local emCombate = false
local avisoLugarPendente = false

local function listar(nomes)
  if #nomes <= 3 then return table.concat(nomes, ", ") end
  return string.format(L.LIST_MORE, table.concat({ nomes[1], nomes[2], nomes[3] }, ", "), #nomes - 3)
end

-- Quando o cliente informa o ponto da quest no mapa atual, ele vale mais que o lugar onde ela foi pega
local function pontosNoMapa(m)
  local pontos = {}
  if m and C_QuestLog and C_QuestLog.GetQuestsOnMap then
    pcall(function()
      for _, i in ipairs(C_QuestLog.GetQuestsOnMap(m) or {}) do
        if i.questID and i.x and i.y then pontos[i.questID] = { x = i.x, y = i.y } end
      end
    end)
  end
  return pontos
end

-- "perto", "zona" (mesma zona, mas longe) ou "fora" (outra zona ou lugar desconhecido)
local function distancia(q, m, x, y, pontos)
  local rq = cdb.quests[q.id]
  local pt = pontos[q.id] or (rq and rq.mapa == m and rq.x and rq) or nil
  if pt and x then
    if math.sqrt((x - pt.x) ^ 2 + (y - pt.y) ^ 2) < db.questRaio then return "perto" end
    return "zona"
  end
  if not rq or rq.semLocal then return "fora" end
  local sub = GetSubZoneText()
  if sub and sub ~= "" and rq.sub == sub and rq.zona == GetRealZoneText() then return "perto" end
  return rq.zona == GetRealZoneText() and "zona" or "fora"
end

-- Nome do lugar de entrega: "Booty Bay" na mesma zona, "Booty Bay, Stranglethorn Vale" fora dela
local function lugar(q)
  local rq = cdb.quests[q.id]
  if not rq or rq.semLocal or not rq.zona then return nil end
  if not rq.sub or rq.sub == "" or rq.sub == rq.zona then return rq.zona end
  if rq.zona == GetRealZoneText() then return rq.sub end
  return rq.sub .. ", " .. rq.zona
end

local function nomesDe(lista)
  local nomes = {}
  for _, q in ipairs(lista) do table.insert(nomes, q.titulo) end
  return listar(nomes)
end

local function falarPerto(lista)
  if #lista == 0 then return end
  for _, q in ipairs(lista) do
    avisadoQ[q.id] = GetTime()
    vezesPerto[q.id] = (vezesPerto[q.id] or 0) + 1
  end
  local chat = string.format(L.QUEST_NEAR, nomesDe(lista))
  if #lista == 1 then
    baba.avisar("QUEST", "quest", false, { q = lista[1].titulo }, chat)
  else
    baba.avisar("QUESTS", "quest", false, { n = #lista }, chat)
  end
end

local function falarLonge(lista)
  if #lista == 0 then return end
  for _, q in ipairs(lista) do avisadoLonge[q.id] = GetTime() end
  if #lista == 1 then
    local q, l = lista[1], lugar(lista[1])
    baba.avisar("LONGE", "quest", false, { q = q.titulo, l = l },
      l and string.format(L.QUEST_ZONE_ONE, 1, l, q.titulo) or q.titulo)
    return
  end
  -- várias: o lugar só entra na fala se for o mesmo pra todas
  local l = lugar(lista[1])
  for _, q in ipairs(lista) do if lugar(q) ~= l then l = nil; break end end
  if not l then
    local z = cdb.quests[lista[1].id]; z = z and z.zona
    for _, q in ipairs(lista) do
      local rq = cdb.quests[q.id]
      if not rq or rq.zona ~= z then z = nil; break end
    end
    l = z
  end
  baba.avisar("LONGES", "quest", false, { n = #lista, l = l },
    l and string.format(L.QUEST_ZONE_MANY, #lista, l, nomesDe(lista)) or nomesDe(lista))
end

-- Entrega aqui do lado (a cada 2 s e ao mudar de subzona)
local function avisoPerto()
  if emCombate then avisoLugarPendente = true; return end
  local m, x, y = posAtual()
  local pontos, agora, lista = nil, GetTime(), {}
  for _, q in ipairs((questsDoLog())) do
    if q.completa then
      pontos = pontos or pontosNoMapa(m)
      local passou = agora - (avisadoQ[q.id] or -1000)
      if distancia(q, m, x, y, pontos) ~= "perto" then
        if passou > 600 then vezesPerto[q.id] = 0 end -- foi embora: numa próxima visita pode falar de novo
      elseif (vezesPerto[q.id] or 0) < 2 and passou >= 300 then
        table.insert(lista, q)
      end
    end
  end
  falarPerto(lista)
end

-- Chegou na zona: lembra das entregas daqui que ainda estão longe
local function avisoZona()
  if emCombate then avisoLugarPendente = true; return end
  local m, x, y = posAtual()
  local pontos, agora, lista = pontosNoMapa(m), GetTime(), {}
  for _, q in ipairs((questsDoLog())) do
    if q.completa and (avisadoLonge[q.id] or -1000) < agora - 900
        and distancia(q, m, x, y, pontos) == "zona" then
      table.insert(lista, q)
    end
  end
  falarLonge(lista)
end

-- De tempos em tempos relembra, numa fala só, tudo que ficou pra entregar longe (até 3 vezes por quest)
local function relembrarLonge()
  if emCombate or db.questMin <= 0 or IsInInstance() then return end
  local agora, vencida, lista, m, x, y, pontos = GetTime(), false, {}, nil, nil, nil, nil
  for _, q in ipairs((questsDoLog())) do
    if q.completa and (vezesLonge[q.id] or 0) < 3 then
      if not avisadoLonge[q.id] then
        avisadoLonge[q.id] = agora -- já estava pronta ao entrar: começa a contar daqui
      else
        if not pontos then m, x, y = posAtual(); pontos = pontosNoMapa(m) end
        if distancia(q, m, x, y, pontos) ~= "perto" then
          table.insert(lista, q)
          if agora - avisadoLonge[q.id] >= db.questMin * 60 then vencida = true end
        end
      end
    end
  end
  if not vencida then return end
  for _, q in ipairs(lista) do vezesLonge[q.id] = (vezesLonge[q.id] or 0) + 1 end
  falarLonge(lista)
end

-- Acabou de completar uma quest: se a entrega é longe, diz onde é
avisarRecemProntas = function()
  if emCombate then return end -- volta a ser chamada ao sair do combate
  local m, x, y = posAtual()
  local pontos, longe = pontosNoMapa(m), {}
  for _, q in ipairs(recemProntas) do
    if distancia(q, m, x, y, pontos) ~= "perto" then table.insert(longe, q) end
  end
  recemProntas = {}
  falarLonge(longe)
end

---------------------------------------------------------------------------
-- Estado e loop principal
---------------------------------------------------------------------------
local movendo, castando, atacando, autoRepetindo = false, false, false, false
local ultimaAcao, proxSom = 0, 0
local cidadeDesde, proxCidade = nil, 0
local paradoDesde, proxDesvio = GetTime(), 0

local function acao()
  ultimaAcao = GetTime()
  paradoDesde = ultimaAcao
  if alertando then pararAlerta() end
end

local function piorDurabilidade()
  local pior
  for slot = 1, 18 do
    local cur, max = GetInventoryItemDurability(slot)
    if cur and max and max > 0 then
      local pct = cur / max * 100
      if not pior or pct < pior then pior = pct end
    end
  end
  return pior
end

-- Chama uma função do jogo com segurança: em combate o cliente pode devolver valores protegidos
local function verdadeiro(fn, ...)
  if not fn then return false end
  local ok, r = pcall(fn, ...)
  if not ok then return false end
  if issecretvalue and issecretvalue(r) then
    return type(r) ~= "boolean" and type(r) ~= "nil"
  end
  return r and true or false
end

local isCurrentSpell = (C_Spell and C_Spell.IsCurrentSpell) or IsCurrentSpell
local function autoAtaqueAtivo()
  return atacando or autoRepetindo or verdadeiro(isCurrentSpell, 6603)
end

-- Atordoado, com medo, polimorfado etc.: não dá pra agir, então não é "parado"
local function semControle()
  if not HasFullControl then return false end
  local ok, r = pcall(HasFullControl)
  if not ok or (issecretvalue and issecretvalue(r)) then return false end
  return not r
end

local function lancandoAgora()
  local ok, r = pcall(function()
    if SpellIsTargeting and SpellIsTargeting() then return true end
    if UnitChannelInfo and UnitChannelInfo("player") then return true end
    if UnitCastingInfo and UnitCastingInfo("player") then return true end
    return false
  end)
  return ok and r
end

local bolsaAvisada = false
local ultimoLembreteCidade = -1000

-- Ao chegar na cidade: reparo, trainer (níveis pares) e bolsa
local function lembretesCidade(nivel)
  local pior = piorDurabilidade()
  if pior and pior < db.reparoPct then
    baba.avisar("REPARO", "cidade", false, { n = math.floor(pior) }, string.format(L.CITY_REPAIR, math.floor(pior)))
  end
  nivel = nivel or UnitLevel("player")
  local par = nivel - nivel % 2
  if par >= 2 and (cdb.treinou or 0) < par then
    baba.avisar("TRAINER", "cidade", false, { n = par }, string.format(L.CITY_TRAINER, par))
  end
  local l = espacosLivres()
  if l <= db.bolsaMin then
    avisarBolsa(l)
    bolsaAvisada = true
  end
end

local function checarBolsa()
  if IsResting() and not IsInInstance() then return end -- na cidade, o aviso de chegada cuida da bolsa
  local l = espacosLivres()
  if l > db.bolsaMin then
    bolsaAvisada = false
  elseif not bolsaAvisada and not emCombate then
    bolsaAvisada = true
    avisarBolsa(l)
  end
end

local bolsaAgendada = false
local function agendarBolsa()
  if bolsaAgendada then return end
  bolsaAgendada = true
  C_Timer.After(1, function() bolsaAgendada = false; checarBolsa() end)
end

local naCidade = false
local tQuest = 0

---------------------------------------------------------------------------
-- Atividades: janela de NPC parada, profissão parada e espera por grupo
---------------------------------------------------------------------------
local ativ = { ultimoCraft = -1000, tFila = 0 }

ativ.ABRE = {
  MERCHANT_SHOW = "W_VENDOR", TRAINER_SHOW = "W_TRAINER", BANKFRAME_OPENED = "W_BANK",
  MAIL_SHOW = "W_MAIL", AUCTION_HOUSE_SHOW = "W_AUCTION",
}
ativ.FECHA = {
  MERCHANT_CLOSED = "W_VENDOR", TRAINER_CLOSED = "W_TRAINER", BANKFRAME_CLOSED = "W_BANK",
  MAIL_CLOSED = "W_MAIL", AUCTION_HOUSE_CLOSED = "W_AUCTION",
}
ativ.TIPO = {} -- clientes novos avisam por tipo de interação
do
  local T = Enum and Enum.PlayerInteractionType
  if T then
    for nome, chave in pairs({ Merchant = "W_VENDOR", Trainer = "W_TRAINER", Banker = "W_BANK",
        MailInfo = "W_MAIL", Auctioneer = "W_AUCTION" }) do
      if T[nome] then ativ.TIPO[T[nome]] = chave end
    end
  end
end

function ativ.abrir(chave)
  if chave and ativ.janela ~= chave then
    ativ.janela, ativ.mexeu, ativ.proxJanela = chave, GetTime(), 0
  end
end
function ativ.fechar(chave)
  if chave and ativ.janela == chave then ativ.janela = nil end
end
function ativ.mexer() -- comprou, vendeu, guardou, pegou correio...
  ativ.mexeu, ativ.proxJanela = GetTime(), 0
end

function ativ.esperandoGrupo()
  if IsInInstance() then return false end
  local ok, r = pcall(function()
    if C_LFGList then
      if C_LFGList.HasActiveEntryInfo and C_LFGList.HasActiveEntryInfo() then return true end
      if C_LFGList.GetNumApplications then
        local _, ativas = C_LFGList.GetNumApplications()
        if (ativas or 0) > 0 then return true end
      end
    end
    if GetLFGMode then
      for c = 1, NUM_LE_LFG_CATEGORYS or 5 do
        local modo = GetLFGMode(c)
        if modo == "queued" or modo == "listed" then return true end
      end
    end
    if GetBattlefieldStatus then
      for i = 1, (GetMaxBattlefieldID and GetMaxBattlefieldID()) or 3 do
        if GetBattlefieldStatus(i) == "queued" then return true end
      end
    end
    return false
  end)
  return ok and r or false
end

function ativ.checar(agora, ocupado)
  local lancando = castando or ocupado
  local meta = pendentes()[1]
  meta = meta and encurtar(meta, 40)
  local proximo = meta or L.SET_GOALS_LOWER

  -- Espera por grupo ou fila (confere a cada 2 s)
  ativ.tFila = ativ.tFila + 0.25
  if ativ.tFila >= 2 then
    ativ.tFila = 0
    if ativ.esperandoGrupo() then
      ativ.filaDesde = ativ.filaDesde or agora
    else
      ativ.filaDesde, ativ.proxFila = nil, 0
    end
  end
  if emCombate then
    ativ.mexeu, ativ.profDesde = agora, agora
    return
  end
  if db.filaMin > 0 and ativ.filaDesde and agora - ativ.filaDesde >= db.filaMin * 60
      and agora >= (ativ.proxFila or 0) then
    ativ.proxFila = agora + db.filaMin * 60
    ativ.avisou = agora
    local min = math.floor((agora - ativ.filaDesde) / 60)
    baba.avisar("FILA", "bracos", true, { n = min, g = meta, plural = true }, string.format(L.QUEUE_WAIT, min, proximo))
    return
  end

  -- Janela de profissão aberta sem fabricar nada
  if ativ.prof then
    if lancando then
      ativ.profDesde, ativ.proxProf = agora, 0
      if castando then ativ.ultimoCraft = agora end
    elseif db.profMin > 0 and agora - ativ.profDesde >= db.profMin * 60 and agora >= (ativ.proxProf or 0) then
      ativ.proxProf = agora + db.profMin * 60
      ativ.avisou = agora
      baba.avisar("PROF", "bracos", true, { g = "" }, L.CRAFT_IDLE)
      return
    end
  end

  -- Vendedor, trainer, banco, correio e leilão
  if ativ.janela then
    local limite = ativ.janela == "W_AUCTION" and db.leilaoMin or db.janelaMin
    if limite > 0 and agora - ativ.mexeu >= limite * 60 and agora >= (ativ.proxJanela or 0) then
      ativ.proxJanela = agora + limite * 60
      ativ.avisou = agora
      local min = math.floor((agora - ativ.mexeu) / 60)
      baba.avisar(ativ.janela == "W_AUCTION" and "LEILAO" or "JANELA", "bracos", true, { n = min, g = "", plural = true },
        string.format(L.WINDOW_IDLE, L[ativ.janela], min, proximo))
    end
  end
end

local function checar()
  if not db then return end
  local agora = GetTime()
  local ocupado = movendo or castando or lancandoAgora()

  -- Pull: parado = sem andar, sem lançar, sem canalizar e sem causar dano
  if db.pullAtivo and emCombate and not UnitIsDeadOrGhost("player") and not UnitOnTaxi("player") then
    if ocupado or autoAtaqueAtivo() or semControle() then ultimaAcao = agora end
    if agora - ultimaAcao >= db.pullSeg then
      if not alertando then iniciarAlerta() end
      if agora >= proxSom then
        tocarAlarme()
        proxSom = agora + 2.5
      end
    end
  elseif alertando and GetTime() >= testeAte then
    pararAlerta()
  end

  local cidade = IsResting() and not IsInInstance()

  -- Cidade: lembretes ao chegar
  if cidade then
    if not naCidade then
      naCidade = true
      if agora - ultimoLembreteCidade > 300 then
        ultimoLembreteCidade = agora
        C_Timer.After(1.5, function() if naCidade then lembretesCidade() end end)
      end
    end
  else
    naCidade = false
  end

  ativ.checar(agora, ocupado)

  -- Cidade: tempo parado (não interrompe quem está fabricando nem repete outro aviso recente)
  if agora - ativ.ultimoCraft < 60 or agora - (ativ.avisou or -1000) < 30 then
    proxCidade = math.max(proxCidade, agora + 30)
  end
  if db.cidadeMin > 0 and cidade then
    cidadeDesde = cidadeDesde or agora
    if agora - cidadeDesde >= db.cidadeMin * 60 and agora >= proxCidade then
      local min = math.floor((agora - cidadeDesde) / 60)
      local p1 = pendentes()[1]
      baba.avisar("CIDADE", "bracos", true, { n = min, g = p1 and encurtar(p1, 40), plural = true },
        string.format(L.CITY_IDLE, min, textoObjetivo() or L.SET_GOALS_LOWER))
      proxCidade = agora + db.cidadeMin * 60
    end
  else
    cidadeDesde, proxCidade = nil, 0
  end

  -- Anti-desvio: parado fora de combate, fora da cidade e fora de instância
  local noMundo = not emCombate and not cidade and not IsInInstance()
    and not UnitOnTaxi("player") and not UnitIsDeadOrGhost("player")
    and not verdadeiro(UnitIsAFK, "player")
  if not noMundo or ocupado then
    paradoDesde, proxDesvio = agora, 0
  elseif db.desvioMin > 0 and agora - paradoDesde >= db.desvioMin * 60 and agora >= proxDesvio then
    local min = math.floor((agora - paradoDesde) / 60)
    baba.avisar("MUNDO", "bracos", true, { n = min, g = "", plural = true },
      string.format(L.IDLE_WORLD, min, (pendentes()[1]) or L.SET_GOALS_LOWER))
    proxDesvio = agora + db.desvioMin * 60
  end

  -- Quests prontas por perto (a cada 2 s)
  tQuest = tQuest + 0.25
  if tQuest >= 2 then
    tQuest = 0
    if not emCombate then avisoPerto(); relembrarLonge() end
  end

  -- Pausa
  if db.pausaMin > 0 and db.sessaoInicio then
    db.proxPausa = db.proxPausa or (db.sessaoInicio + db.pausaMin * 60)
    if time() >= db.proxPausa then
      db.proxPausa = time() + db.pausaMin * 60
      if not emCombate then
        local min = math.floor((time() - db.sessaoInicio) / 60)
        baba.avisar("PAUSA", "pausa", false, { n = min, g = "", plural = true }, string.format(L.BREAK_REMINDER, min))
      end
    end
  end
end

local tPainel = 0
local function ticker()
  checar()
  tPainel = tPainel + 0.25
  if tPainel >= 30 then
    tPainel = 0
    if painel:IsShown() then atualizarPainel() end
  end
end

---------------------------------------------------------------------------
-- Eventos
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, nome in ipairs({
  "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
  "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING", "TRAINER_SHOW", "PLAYER_LEVEL_UP",
  "BAG_UPDATE", "QUEST_ACCEPTED", "QUEST_LOG_UPDATE", "ZONE_CHANGED_NEW_AREA",
  "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "QUEST_TURNED_IN", "QUEST_REMOVED",
  "MERCHANT_SHOW", "MERCHANT_CLOSED", "TRAINER_CLOSED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
  "MAIL_SHOW", "MAIL_CLOSED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "PLAYER_MONEY",
  "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
  "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "CRAFT_SHOW", "CRAFT_CLOSE",
  "PLAYER_ENTER_COMBAT", "PLAYER_LEAVE_COMBAT", "START_AUTOREPEAT_SPELL", "STOP_AUTOREPEAT_SPELL",
}) do
  pcall(ev.RegisterEvent, ev, nome)
end
for _, nome in ipairs({
  "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED",
  "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
}) do
  pcall(ev.RegisterUnitEvent, ev, nome, "player")
end

-- Classic: auto-ataque, Auto Shot e dano em geral também contam como bater
-- (só onde o cliente libera o log de combate; no WoW Forever ele é bloqueado)
local meuGUID
local lerCombatLog = CombatLogGetCurrentEventInfo or (C_CombatLog and C_CombatLog.GetCurrentEventInfo)
if lerCombatLog and not (C_CombatLog and C_CombatLog.IsCombatLogRestricted
    and verdadeiro(C_CombatLog.IsCombatLogRestricted)) then
  pcall(ev.RegisterEvent, ev, "COMBAT_LOG_EVENT_UNFILTERED")
end

ev:SetScript("OnEvent", function(_, e, arg1)
  if e == "COMBAT_LOG_EVENT_UNFILTERED" then
    if not emCombate then return end
    local ok, _, subEv, _, origem = pcall(lerCombatLog)
    if not ok or type(subEv) ~= "string" or (issecretvalue and issecretvalue(origem)) then return end
    meuGUID = meuGUID or UnitGUID("player")
    if origem == meuGUID and (subEv:find("^SWING") or subEv:find("^RANGE") or subEv:find("^SPELL")) then
      acao()
    end
    return
  end

  if ativ.ABRE[e] then ativ.abrir(ativ.ABRE[e])
  elseif ativ.FECHA[e] then ativ.fechar(ativ.FECHA[e])
  elseif e == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then ativ.abrir(ativ.TIPO[arg1])
  elseif e == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then ativ.fechar(ativ.TIPO[arg1])
  elseif e == "TRADE_SKILL_SHOW" or e == "CRAFT_SHOW" then
    if not ativ.prof then ativ.prof, ativ.profDesde, ativ.proxProf = true, GetTime(), 0 end
  elseif e == "TRADE_SKILL_CLOSE" or e == "CRAFT_CLOSE" then ativ.prof = false
  elseif e == "PLAYER_MONEY" or e == "BAG_UPDATE" then ativ.mexer()
  elseif e == "PLAYER_ENTERING_WORLD" then ativ.janela, ativ.prof = nil, false end

  if e == "ADDON_LOADED" then
    if arg1 ~= ADDON then return end
    GoblinNannyDB = GoblinNannyDB or {}
    db = GoblinNannyDB
    GoblinNannyCharDB = GoblinNannyCharDB or {}
    cdb = GoblinNannyCharDB
    cdb.quests = cdb.quests or {}
    cdb.planos = cdb.planos or {}
    baba.devolver()
    for k, v in pairs(PADRAO) do if db[k] == nil then db[k] = v end end
    if (db.versao or 0) < 3 then db.pullSeg = 3 end
    -- v5: a mensagem padrão virou frases sorteadas; só fica a que o jogador escreveu
    if (db.versao or 0) < 5 and (db.msgPull == L.PULL_DEFAULT or db.msgPull == MSG_PULL_V3
        or db.msgPull == "HIT IT!\nSTOP STANDING STILL!") then
      db.msgPull = nil
    end
    db.versao = 5
    if db.objetivo and not db.itens then
      db.itens = { { t = db.objetivo, ok = db.feito or false } }
    end
    db.objetivo, db.feito = nil, nil
    painel:ClearAllPoints()
    if db.pos then
      painel:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4])
    else
      painel:SetPoint("TOP", 0, -120)
    end
    C_Timer.NewTicker(0.25, ticker)

  elseif e == "PLAYER_ENTERING_WORLD" then
    if arg1 or not db.sessaoInicio then
      db.sessaoInicio = time()
      db.proxPausa = nil
      db.itens = nil
      C_Timer.After(3, function()
        if db.ocultarBoasVindas then abrirEditor(true) else abrirBoasVindas() end
      end)
    end
    emCombate = verdadeiro(UnitAffectingCombat, "player")
    baba.combate = emCombate
    atacando, autoRepetindo = false, false
    atualizarPainel()
    if db.itens or not arg1 then painel:Show() end
    C_Timer.After(5, function() logPronto = true; sincronizarQuests() end)

  elseif e == "QUEST_ACCEPTED" then
    aceitouEm = GetTime()
    agendarSync()
  elseif e == "QUEST_LOG_UPDATE" then
    agendarSync()
  elseif e == "QUEST_TURNED_IN" or e == "QUEST_REMOVED" then
    if arg1 and cdb.quests[arg1] then cdb.quests[arg1] = nil end
  elseif e == "PLAYER_ENTER_COMBAT" then
    atacando = true; acao()
  elseif e == "PLAYER_LEAVE_COMBAT" then
    atacando = false; acao()
  elseif e == "START_AUTOREPEAT_SPELL" then
    autoRepetindo = true; acao()
  elseif e == "STOP_AUTOREPEAT_SPELL" then
    autoRepetindo = false; acao()
  elseif e == "ZONE_CHANGED_NEW_AREA" then
    C_Timer.After(2, function() avisoZona(); avisoPerto() end)
  elseif e == "ZONE_CHANGED" or e == "ZONE_CHANGED_INDOORS" then
    avisoPerto()

  elseif e == "BAG_UPDATE" then
    agendarBolsa()

  elseif e == "TRAINER_SHOW" then
    if verdadeiro(IsTradeskillTrainer) then return end -- trainer de profissão não conta
    local n = UnitLevel("player")
    cdb.treinou = n - n % 2
  elseif e == "PLAYER_LEVEL_UP" then
    if naCidade and arg1 % 2 == 0 then lembretesCidade(arg1) end

  elseif e == "PLAYER_REGEN_DISABLED" then
    emCombate = true
    baba.combate = true
    baba.pararTutorial()
    baba.limpar()
    ultimaAcao = GetTime()
    proxSom = 0
  elseif e == "PLAYER_REGEN_ENABLED" then
    emCombate = false
    baba.combate = false
    if #recemProntas > 0 then C_Timer.After(1, avisarRecemProntas) end
    pararAlerta()
    agendarBolsa()
    if avisoLugarPendente then
      avisoLugarPendente = false
      C_Timer.After(1, function() avisoZona(); avisoPerto() end)
    end

  elseif e == "PLAYER_STARTED_MOVING" then
    movendo = true; acao()
  elseif e == "PLAYER_STOPPED_MOVING" then
    movendo = false; acao()

  elseif e == "UNIT_SPELLCAST_START" or e == "UNIT_SPELLCAST_CHANNEL_START" then
    castando = true; acao()
  elseif e == "UNIT_SPELLCAST_STOP" or e == "UNIT_SPELLCAST_CHANNEL_STOP"
      or e == "UNIT_SPELLCAST_FAILED" or e == "UNIT_SPELLCAST_INTERRUPTED" then
    castando = false; acao()
  elseif e == "UNIT_SPELLCAST_SUCCEEDED" then
    acao()
  end
end)

---------------------------------------------------------------------------
-- Comandos: /foco
---------------------------------------------------------------------------
local function ajuda()
  msg(L.HELP_HEADER)
  print("  /nanny tutorial  - " .. L.TUT_TITLE)
  print("  /nanny  - " .. L.CFG_TITLE)
  print("  /nanny " .. L.CMD_PLANS .. "  - " .. L.PLANS_TITLE)
  print(L.HELP_OBJ)
  print(L.HELP_INFO)
  print(L.HELP_PULL)
  print(string.format(L.HELP_SEG, db.pullSeg))
  print(L.HELP_TELA)
  print(string.format(L.HELP_CIDADE, db.cidadeMin))
  print(string.format(L.HELP_REPARO, db.reparoPct))
  print(string.format(L.HELP_BOLSA, db.bolsaMin))
  print(string.format(L.HELP_DESVIO, db.desvioMin))
  print(string.format(L.HELP_PAUSA, db.pausaMin))
  print(L.HELP_SHOW)
end

-- chave, frase, mínimo, máximo, aceita 0 pra desligar
local NUMERICOS = {
  seg    = { "pullSeg",   L.SET_SEG,    1, 30,  false },
  cidade = { "cidadeMin", L.SET_CIDADE, 1, 120, true },
  reparo = { "reparoPct", L.SET_REPARO, 0, 100, false },
  bolsa  = { "bolsaMin",  L.SET_BOLSA,  0, 40,  false },
  desvio = { "desvioMin", L.SET_DESVIO, 1, 120, true },
  pausa  = { "pausaMin",  L.SET_PAUSA,  1, 600, true },
  quest  = { "questMin",  L.CFG_QUEST .. ": %s min",   5, 240, true },
  janela = { "janelaMin", L.CFG_WINDOW .. ": %s min",  1, 60,  true },
  leilao = { "leilaoMin", L.CFG_AUCTION .. ": %s min", 1, 60,  true },
  prof   = { "profMin",   L.CFG_CRAFT .. ": %s min",   1, 60,  true },
  fila   = { "filaMin",   L.CFG_QUEUE .. ": %s min",   1, 120, true },
}

-- Apelidos em inglês -> comando original em português (os dois funcionam)
local APELIDOS = {
  goal = "obj", test = "teste", sec = "seg", screen = "tela", city = "cidade",
  repair = "reparo", bag = "bolsa", idle = "desvio", ["break"] = "pausa",
  show = "mostrar", hide = "esconder", plans = "planos", settings = "config", options = "config",
  window = "janela", auction = "leilao", craft = "prof", queue = "fila",
}

local function ligaDesliga(v, atual)
  v = v and v:lower()
  if v == "on" then return true elseif v == "off" then return false end
  return not atual
end

SLASH_GOBLINNANNY1 = "/nanny"
SLASH_GOBLINNANNY2 = "/foco"
SlashCmdList.GOBLINNANNY = function(entrada)
  local cmd, resto = strsplit(" ", strtrim(entrada or ""), 2)
  cmd = (cmd or ""):lower()
  cmd = APELIDOS[cmd] or cmd
  if NUMERICOS[cmd] and tonumber(resto) then
    local chave, frase, minimo, maximo, zeroDesliga = unpack(NUMERICOS[cmd])
    local v = tonumber(resto)
    if not (zeroDesliga and v == 0) then v = math.max(minimo, math.min(maximo, v)) end
    db[chave] = v
    if chave == "pausaMin" then db.proxPausa = nil end
    msg(string.format(frase, v))
  elseif cmd == "obj" then
    abrirEditor()
  elseif cmd == "demo" then
    -- mostra um aviso de exemplo (1 a 13), pra ver o visual ou tirar print
    local meta = pendentes()[1] and encurtar(pendentes()[1], 40)
    local D = {
      { "LOGIN", "entrada", true }, { "REPARO", "cidade", false, 62 }, { "TRAINER", "cidade", false, UnitLevel("player") },
      { "CIDADE", "bracos", true, 5 }, { "JANELA", "bracos", true, 2 }, { "LEILAO", "bracos", true, 5 },
      { "PROF", "bracos", true }, { "FILA", "bracos", true, 10 }, { "MUNDO", "bracos", true, 3 },
      { "QUEST", "quest", false }, { "LONGE", "quest", false }, { "BOLSA", "bolsa", false, 2 }, { "PAUSA", "pausa", false, 60 },
    }
    local d = D[tonumber(resto) or math.random(#D)] or D[1]
    baba.limpar()
    baba.avisar(d[1], d[2], d[3], { n = d[4], g = meta, q = "Panther Mastery", l = "Booty Bay" })
  elseif cmd == "tutorial" then
    janelas.tutorial()
  elseif cmd == "planos" then
    janelas.abrirPlanos()
  elseif cmd == "config" or cmd == "" then -- /nanny sozinho abre as configurações
    janelas.abrirConfig()
  elseif cmd == "info" then
    abrirBoasVindas()
  elseif cmd == "teste" then
    testeAte = GetTime() + 3
    iniciarAlerta(); tocarAlarme()
    C_Timer.After(3, function() if not emCombate then pararAlerta() end end)
  elseif cmd == "pull" then
    db.pullAtivo = ligaDesliga(resto, db.pullAtivo); msg(db.pullAtivo and L.PULL_ON or L.PULL_OFF)
  elseif cmd == "tela" then
    db.pullOverlay = ligaDesliga(resto, db.pullOverlay); msg(db.pullOverlay and L.SCREEN_ON or L.SCREEN_OFF)
  elseif cmd == "msg" and not resto then
    db.msgPull = nil; msg(string.format(L.MSG_SET, "Goblin Nanny"))
  elseif cmd == "msg" then
    resto = resto:gsub("\\n", "\n")
    db.msgPull = resto; msg(string.format(L.MSG_SET, resto))
  elseif cmd == "mostrar" then
    atualizarPainel(); painel:Show()
  elseif cmd == "esconder" then
    painel:Hide()
  else
    ajuda()
  end
end
