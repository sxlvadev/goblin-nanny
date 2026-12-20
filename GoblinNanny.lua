-- Goblin Nanny: checklist da sessão, lembretes de lugar, anti-desvio, pausa e alarme de pull
local ADDON, ns = ...
local L = ns.L

local PADRAO = {
  pullAtivo   = true,
  pullSeg     = 3,       -- segundos parado em combate até o alarme
  pullOverlay = true,    -- tela vermelha por trás da mensagem
  msgPull     = L.PULL_DEFAULT,
  cidadeMin   = 5,       -- 0 desliga
  pausaMin    = 60,      -- 0 desliga
  reparoPct   = 90,      -- lembra de reparar se algum item estiver abaixo disso (%)
  bolsaMin    = 4,       -- avisa com esse número de espaços livres ou menos
  desvioMin   = 3,       -- minutos parado no mundo até perguntar; 0 desliga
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
local IMG_BRAVA    = "Interface\\AddOns\\GoblinNanny\\media\\angry"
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
-- Alarme de pull: tela vermelha pulsando
---------------------------------------------------------------------------
local alerta = CreateFrame("Frame", nil, UIParent)
alerta:SetAllPoints(UIParent)
alerta:SetFrameStrata("FULLSCREEN_DIALOG")
alerta:Hide()

local fundoAlerta = alerta:CreateTexture(nil, "BACKGROUND")
fundoAlerta:SetAllPoints()
fundoAlerta:SetColorTexture(1, 0, 0, 0.26)

local chip = CreateFrame("Frame", nil, alerta, "BackdropTemplate")
caixa(chip, { 0, 0, 0, 0.72 }, { 1, 0.35, 0.35, 1 })
local chipTxt = texto(chip, 15, COR.branco)
chipTxt:SetPoint("CENTER")
chipTxt:SetJustifyH("CENTER")

local txtAlerta = alerta:CreateFontString(nil, "OVERLAY")
txtAlerta:SetFont(FONTE, 60, "THICKOUTLINE")
txtAlerta:SetTextColor(1, 0.12, 0.12)
txtAlerta:SetJustifyH("CENTER")
txtAlerta:SetSpacing(6)

local sub = CreateFrame("Frame", nil, alerta, "BackdropTemplate")
caixa(sub, { 0, 0, 0, 0.65 }, { 0, 0, 0, 0 })
local subTxt = texto(sub, 16, { 0.95, 0.93, 0.89 })
subTxt:SetPoint("CENTER")
subTxt:SetJustifyH("CENTER")
subTxt:SetText(L.PULL_HINT)
sub:SetSize(subTxt:GetStringWidth() + 32, 36)

-- A babá brava no meio da tela; texto em cima dela, dica embaixo
local brava = alerta:CreateTexture(nil, "ARTWORK")
brava:SetTexture(IMG_BRAVA)
brava:SetSize(240, 240)
brava:SetPoint("CENTER", UIParent, "CENTER", 0, -40)
txtAlerta:SetPoint("BOTTOM", brava, "TOP", 0, 18)
chip:SetPoint("BOTTOM", txtAlerta, "TOP", 0, 14)
sub:SetPoint("TOP", brava, "BOTTOM", 0, -18)
local bravaBorda = CreateFrame("Frame", nil, alerta, "BackdropTemplate")
bravaBorda:SetPoint("TOPLEFT", brava, -3, 3)
bravaBorda:SetPoint("BOTTOMRIGHT", brava, 3, -3)
bravaBorda:SetBackdrop({ edgeFile = BRANCO8, edgeSize = 3 })
bravaBorda:SetBackdropBorderColor(1, 0.25, 0.2, 1)

local pulso = alerta:CreateAnimationGroup()
pulso:SetLooping("BOUNCE")
local a = pulso:CreateAnimation("Alpha")
a:SetFromAlpha(1)
a:SetToAlpha(0.35)
a:SetDuration(0.3)

local alertando = false
local testeAte = 0 -- /nanny teste: mantém o alarme na tela até esse momento
local function iniciarAlerta()
  txtAlerta:SetWidth(UIParent:GetWidth() - 80)
  if txtAlerta.SetWordWrap then txtAlerta:SetWordWrap(true) end
  if txtAlerta.SetMaxLines then txtAlerta:SetMaxLines(3) end
  txtAlerta:SetText(db.msgPull)
  chipTxt:SetText(string.format(L.PULL_CHIP, db.pullSeg))
  chip:SetSize(chipTxt:GetStringWidth() + 36, 32)
  if db.pullOverlay then fundoAlerta:Show() else fundoAlerta:Hide() end
  alerta:Show()
  pulso:Play()
  alertando = true
end

local function pararAlerta()
  pulso:Stop()
  alerta:Hide()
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
pContagem:SetPoint("TOPRIGHT", -12, -13)
pContagem:SetJustifyH("RIGHT")

local pVazio = texto(painel, 13, COR.corpo)
pVazio:SetPoint("TOPLEFT", 12, -33)
pVazio:SetWidth(256)
pVazio:SetText(L.PANEL_EMPTY)

local atualizarPainel -- definida abaixo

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
        msg(L.ALL_DONE_CHAT)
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

  if #itens == 0 then
    painel:SetBackdropBorderColor(unpack(BORDA_BRONZE))
    pIcone:SetDesaturated(true)
    pRotulo:SetText(L.PANEL_NO_GOAL)
    pRotulo:SetTextColor(unpack(COR.suave))
    pContagem:Hide()
    for _, b in ipairs(linhas) do b:Hide() end
    pVazio:Show()
    pLinha:Hide(); pTempo:Hide(); pDica:Hide()
    painel:SetHeight(33 + pVazio:GetStringHeight() + 12)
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
  pContagem:SetShown(#itens > 1)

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
  local p, _, rp, x, y = self:GetPoint()
  db.pos = { p, rp, x, y }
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

local function abrirEditor()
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
bOlho:SetText(L.WELCOME_EYEBROW .. "  ·  V1.1")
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
    C_Timer.After(0.1, abrirEditor)
  end
end)

local function abrirBoasVindas()
  bCheck:SetChecked(db.ocultarBoasVindas)
  boas:Show()
end

---------------------------------------------------------------------------
-- Avisos
---------------------------------------------------------------------------
local COR_AVISO = {
  chegada = { r = 1,    g = 0.82, b = 0 },
  cidade  = { r = 1,    g = 0.70, b = 0.25 },
  pausa   = { r = 0.56, g = 0.83, b = 1 },
  quest   = { r = 0.45, g = 1,    b = 0.50 },
  bolsa   = { r = 1,    g = 0.55, b = 0.30 },
  desvio  = { r = 0.85, g = 0.70, b = 1 },
}

-- t vai pro meio da tela; tChat (opcional) é a versão completa pro chat
local function avisoCentro(t, cor, tChat)
  if RaidNotice_AddMessage and RaidWarningFrame then
    RaidNotice_AddMessage(RaidWarningFrame, t, cor or COR_AVISO.chegada)
  end
  msg(tChat or t)
  PlaySound(SOUNDKIT.RAID_WARNING or 8959, "Master")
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
local avisadoQ = {}

-- Guarda onde cada quest nova foi pega; esquece as que saíram do log
local function sincronizarQuests()
  local lista, recolhido = questsDoLog()
  local noLog = {}
  local recente = GetTime() - aceitouEm < 3
  for _, q in ipairs(lista) do
    noLog[q.id] = true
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
      if not noLog[id] then cdb.quests[id] = nil end
    end
  end
end

local syncAgendado = false
local function agendarSync()
  if syncAgendado then return end
  syncAgendado = true
  C_Timer.After(0.4, function() syncAgendado = false; sincronizarQuests() end)
end

local function prontasOnde(filtro)
  local nomes, ids = {}, {}
  for _, q in ipairs((questsDoLog())) do
    local r = q.completa and cdb.quests[q.id]
    if r and not r.semLocal and filtro(r, q) then
      table.insert(nomes, q.titulo)
      table.insert(ids, q.id)
    end
  end
  return nomes, ids
end

local emCombate = false
local avisoLugarPendente = false

local function listar(nomes)
  if #nomes <= 3 then return table.concat(nomes, ", ") end
  return string.format(L.LIST_MORE, table.concat({ nomes[1], nomes[2], nomes[3] }, ", "), #nomes - 3)
end

local function avisoZona()
  if emCombate then avisoLugarPendente = true; return end
  local zona = GetRealZoneText()
  local nomes, ids = prontasOnde(function(r) return r.zona == zona end)
  local agora = GetTime()
  for _, id in ipairs(ids) do avisadoQ[id] = agora end
  if #nomes > 0 then
    local completo = string.format(#nomes == 1 and L.QUEST_ZONE_ONE or L.QUEST_ZONE_MANY, #nomes, zona, listar(nomes))
    local curto = (#nomes == 1) and completo or string.format(L.QUEST_ZONE_SHORT, #nomes, zona)
    avisoCentro(curto, COR_AVISO.quest, completo)
  end
end

local ultimoSub = nil
local function avisoSubzona()
  if emCombate then avisoLugarPendente = true; return end
  local sub = GetSubZoneText()
  if sub == ultimoSub then return end
  ultimoSub = sub
  if not sub or sub == "" then return end
  local agora = GetTime()
  local nomes = {}
  for _, q in ipairs((questsDoLog())) do
    local r = q.completa and cdb.quests[q.id]
    if r and r.sub == sub and (avisadoQ[q.id] or 0) < agora - 180 then
      avisadoQ[q.id] = agora
      table.insert(nomes, q.titulo)
    end
  end
  if #nomes == 1 then
    avisoCentro(string.format(L.QUEST_SUBZONE, nomes[1]), COR_AVISO.quest)
  elseif #nomes > 1 then
    avisoCentro(string.format(L.QUEST_ZONE_SHORT, #nomes, sub), COR_AVISO.quest,
      string.format(L.QUEST_ZONE_MANY, #nomes, sub, listar(nomes)))
  end
end

local function avisoPerto()
  local m, x, y = posAtual()
  if not (m and x) then return end
  local agora = GetTime()
  for _, q in ipairs((questsDoLog())) do
    local r = q.completa and cdb.quests[q.id]
    if r and r.mapa == m and r.x then
      local d = math.sqrt((x - r.x) ^ 2 + (y - r.y) ^ 2)
      if d < db.questRaio and (avisadoQ[q.id] or 0) < agora - 180 then
        avisadoQ[q.id] = agora
        avisoCentro(string.format(L.QUEST_NEAR, q.titulo), COR_AVISO.quest)
      end
    end
  end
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
  local itens = {}
  local pior = piorDurabilidade()
  if pior and pior < db.reparoPct then
    table.insert(itens, string.format(L.CITY_REPAIR, math.floor(pior)))
  end
  nivel = nivel or UnitLevel("player")
  local par = nivel - nivel % 2
  if par >= 2 and (cdb.treinou or 0) < par then
    table.insert(itens, string.format(L.CITY_TRAINER, par))
  end
  local l = espacosLivres()
  if l <= db.bolsaMin then
    table.insert(itens, textoBolsa(l))
    bolsaAvisada = true
  end
  if #itens > 0 then avisoCentro(table.concat(itens, "  ·  "), COR_AVISO.chegada) end
end

local function checarBolsa()
  if IsResting() and not IsInInstance() then return end -- na cidade, o aviso de chegada cuida da bolsa
  local l = espacosLivres()
  if l > db.bolsaMin then
    bolsaAvisada = false
  elseif not bolsaAvisada and not emCombate then
    bolsaAvisada = true
    avisoCentro(textoBolsa(l), COR_AVISO.bolsa)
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

  -- Cidade: tempo parado
  if db.cidadeMin > 0 and cidade then
    cidadeDesde = cidadeDesde or agora
    if agora - cidadeDesde >= db.cidadeMin * 60 and agora >= proxCidade then
      local min = math.floor((agora - cidadeDesde) / 60)
      local p1 = pendentes()[1]
      avisoCentro(string.format(L.CITY_IDLE, min, p1 and encurtar(p1, 40) or L.SET_GOALS_LOWER), COR_AVISO.cidade,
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
    avisoCentro(string.format(L.IDLE_WORLD, min, (pendentes()[1]) or L.SET_GOALS_LOWER), COR_AVISO.desvio)
    proxDesvio = agora + db.desvioMin * 60
  end

  -- Quests prontas por perto (a cada 2 s)
  tQuest = tQuest + 0.25
  if tQuest >= 2 then
    tQuest = 0
    if not emCombate then avisoPerto() end
  end

  -- Pausa
  if db.pausaMin > 0 and db.sessaoInicio then
    db.proxPausa = db.proxPausa or (db.sessaoInicio + db.pausaMin * 60)
    if time() >= db.proxPausa then
      db.proxPausa = time() + db.pausaMin * 60
      if not emCombate then
        local min = math.floor((time() - db.sessaoInicio) / 60)
        avisoCentro(string.format(L.BREAK_REMINDER, min), COR_AVISO.pausa)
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

  if e == "ADDON_LOADED" then
    if arg1 ~= ADDON then return end
    GoblinNannyDB = GoblinNannyDB or {}
    db = GoblinNannyDB
    GoblinNannyCharDB = GoblinNannyCharDB or {}
    cdb = GoblinNannyCharDB
    cdb.quests = cdb.quests or {}
    for k, v in pairs(PADRAO) do if db[k] == nil then db[k] = v end end
    if (db.versao or 0) < 3 then
      db.pullSeg = 3
      db.msgPull = L.PULL_DEFAULT
    elseif db.versao < 4 and db.msgPull == MSG_PULL_V3 then
      -- v4: quem ainda usa a mensagem padrão antiga (pt) recebe a do seu idioma
      db.msgPull = L.PULL_DEFAULT
    end
    db.versao = 4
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
        if db.ocultarBoasVindas then abrirEditor() else abrirBoasVindas() end
      end)
    end
    emCombate = verdadeiro(UnitAffectingCombat, "player")
    atacando, autoRepetindo = false, false
    atualizarPainel()
    if db.itens then painel:Show() end
    C_Timer.After(5, function() logPronto = true; sincronizarQuests() end)
    ultimoSub = GetSubZoneText()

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
    C_Timer.After(2, function() avisoZona(); avisoSubzona() end)
  elseif e == "ZONE_CHANGED" or e == "ZONE_CHANGED_INDOORS" then
    avisoSubzona()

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
    ultimaAcao = GetTime()
    proxSom = 0
  elseif e == "PLAYER_REGEN_ENABLED" then
    emCombate = false
    pararAlerta()
    agendarBolsa()
    if avisoLugarPendente then
      avisoLugarPendente = false
      ultimoSub = nil
      C_Timer.After(1, function() avisoZona(); avisoSubzona() end)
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
}

-- Apelidos em inglês -> comando original em português (os dois funcionam)
local APELIDOS = {
  goal = "obj", test = "teste", sec = "seg", screen = "tela", city = "cidade",
  repair = "reparo", bag = "bolsa", idle = "desvio", ["break"] = "pausa",
  show = "mostrar", hide = "esconder",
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
  elseif cmd == "msg" and resto then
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
