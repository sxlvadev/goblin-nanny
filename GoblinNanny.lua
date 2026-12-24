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
  reparoPct   = 50,      -- lembra de reparar se algum item estiver abaixo disso (%)
  bolsaMin    = 4,       -- avisa com esse número de espaços livres ou menos
  desvioMin   = 3,       -- minutos parado no mundo até perguntar; 0 desliga
  janelaMin   = 2,       -- vendedor, trainer, banco ou correio aberto sem mexer; 0 desliga
  leilaoMin   = 5,       -- leilão aberto sem mexer; 0 desliga
  profMin     = 1,       -- janela de profissão aberta sem fabricar; 0 desliga
  filaMin     = 10,      -- esperando grupo ou fila; 0 desliga
  questMin    = 30,      -- relembrar entregas longe a cada tantos minutos; 0 desliga
  -- modo Alt+Tab (AltTab.lua): o que ela chama e como
  atVoo = true, atFabrica = true, atVida = true, atGrupo = true, atConvite = true, atSussurro = true, atApanha = true, atCaindo = true,
  atPiscar = true, atFicar = true, atQuests = true,
  sonsOn = true,
  sugOn = true,          -- sugestões do que fazer ao entrar
  questRaio   = 0.035,   -- distância (no mapa da zona) pra avisar de quest pronta
}

-- Mensagem padrão antiga (v3, só em português); usada apenas pra migrar, nunca exibida
local MSG_PULL_V3 = "BATE!\nPARA DE FICAR PARADO!"

local db, cdb
-- Nome de quest: vai marcado, e cada lugar pinta com a sua cor (clara no chat, escura no pergaminho)
function ns.destacar(t) return "\1" .. t .. "\2" end
ns.COR_QUEST = "b01a0c"
function ns.pintar(t, cor) return (t:gsub("\1", "|cff" .. cor):gsub("\2", "|r")) end
local function msg(t) print("|cffffd100Goblin Nanny:|r " .. ns.pintar(t, "ffff00")) end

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

-- Tinta e papel (textos em cima do pergaminho)
local TINTA       = { 0.16, 0.10, 0.06 }
local TINTA_SUAVE = { 0.40, 0.29, 0.16 }
local TINTA_FEITO = { 0.44, 0.35, 0.22 }
local VINHO       = { 0.48, 0.11, 0.07 }
local PAPEL       = { 0.985, 0.945, 0.84, 1 }
local BORDA_PAPEL = { 0.56, 0.41, 0.20, 1 }
local BORDA_TINTA = { 0.35, 0.23, 0.11, 1 }
local AREIA       = { 0.93, 0.86, 0.70 }

local ESTILOS = {
  primario   = { fundo = { 0.48, 0.11, 0.07, 1 }, borda = { 0.79, 0.64, 0.15, 1 }, cor = COR.ouro,  tam = 14 },
  secundario = { fundo = { 0.27, 0.165, 0.10, 1 }, borda = { 0.54, 0.37, 0.13, 1 }, cor = AREIA,     tam = 13 },
  chip       = { fundo = { 0.27, 0.165, 0.10, 1 }, borda = { 0.54, 0.37, 0.13, 1 }, cor = COR.ouro,  tam = 12, canto = 10 },
  aba        = { fundo = { 0.27, 0.165, 0.10, 1 }, borda = { 0.54, 0.37, 0.13, 1 }, cor = AREIA,     tam = 20, canto = 13 },
  latao      = { fundo = { 0.72, 0.51, 0.18, 1 },  borda = { 0.94, 0.81, 0.49, 1 }, cor = TINTA,     tam = 18, canto = 13 },
  papel      = { fundo = PAPEL,                    borda = BORDA_TINTA,             cor = TINTA,     tam = 16, canto = 10 },
}

local ARTE = "Interface\\AddOns\\GoblinNanny\\media\\"
local function arte(pai, nome, w, h, camada, sub)
  local t = pai:CreateTexture(nil, camada or "ARTWORK", nil, sub or 0)
  t:SetTexture(ARTE .. nome)
  t:SetSize(w, h)
  return t
end

-- Moldura de latão com couro por dentro e parafusos nos cantos; devolve pintar(r, g, b)
local function moldura(f, esp, paraf)
  local sombra = f:CreateTexture(nil, "BACKGROUND", nil, -8)
  sombra:SetPoint("TOPLEFT", -2, 2)
  sombra:SetPoint("BOTTOMRIGHT", 2, -2)
  sombra:SetColorTexture(0.09, 0.05, 0.03, 1)
  local couro = f:CreateTexture(nil, "BACKGROUND", nil, -7)
  couro:SetTexture(ARTE .. "couro")
  couro:SetPoint("TOPLEFT", esp, -esp)
  couro:SetPoint("BOTTOMRIGHT", -esp, esp)
  local tiras = {}
  for i, d in ipairs({
    { "latao_v", "TOPLEFT", "BOTTOMLEFT", { 0, 1, 0, 1 } }, { "latao_v", "TOPRIGHT", "BOTTOMRIGHT", { 1, 0, 0, 1 } },
    { "latao_h", "TOPLEFT", "TOPRIGHT", { 0, 1, 0, 1 } },   { "latao_h", "BOTTOMLEFT", "BOTTOMRIGHT", { 0, 1, 1, 0 } },
  }) do
    local t = f:CreateTexture(nil, "BORDER", nil, i)
    t:SetTexture(ARTE .. d[1])
    t:SetTexCoord(unpack(d[4]))
    t:SetPoint(d[2])
    t:SetPoint(d[3])
    if d[1] == "latao_v" then t:SetWidth(esp) else t:SetHeight(esp) end
    tiras[i] = t
  end
  if paraf then
    for _, c in ipairs({ { "TOPLEFT", 1, -1 }, { "TOPRIGHT", -1, -1 }, { "BOTTOMLEFT", 1, 1 }, { "BOTTOMRIGHT", -1, 1 } }) do
      local t = arte(f, "parafuso", paraf, paraf, "ARTWORK", 1)
      t:SetPoint(c[1], c[2] * (esp + 1), c[3] * (esp + 1))
    end
  end
  return function(vr, vg, vb)
    for _, t in ipairs(tiras) do t:SetVertexColor(vr, vg, vb) end
  end
end

-- Folha de pergaminho; o chamador posiciona
local function pergaminho(f)
  local borda = f:CreateTexture(nil, "BACKGROUND", nil, -6)
  local t = f:CreateTexture(nil, "BACKGROUND", nil, -5)
  t:SetTexture(ARTE .. "pergaminho")
  borda:SetColorTexture(0.09, 0.05, 0.03, 1)
  borda:SetPoint("TOPLEFT", t, -2, 2)
  borda:SetPoint("BOTTOMRIGHT", t, 2, -2)
  t.borda = borda
  return t
end

-- Caixa de cantos redondos montada em 9 pedaços; aceita as mesmas chamadas de cor do backdrop
local function fatias(f, nome, c, camada)
  local U = 20 / 64
  local t = {}
  for i = 1, 9 do
    local x = f:CreateTexture(nil, camada, nil, 1)
    x:SetTexture(ARTE .. nome)
    if x.SetSnapToPixelGrid then x:SetSnapToPixelGrid(false); x:SetTexelSnappingBias(0) end
    t[i] = x
  end
  local cantos = { { 1, "TOPLEFT", 0, U, 0, U }, { 3, "TOPRIGHT", 1 - U, 1, 0, U },
    { 7, "BOTTOMLEFT", 0, U, 1 - U, 1 }, { 9, "BOTTOMRIGHT", 1 - U, 1, 1 - U, 1 } }
  for _, k in ipairs(cantos) do
    t[k[1]]:SetSize(c, c)
    t[k[1]]:SetPoint(k[2])
    t[k[1]]:SetTexCoord(k[3], k[4], k[5], k[6])
  end
  local function entre(i, a, pa, b, pb, ...)
    t[i]:SetPoint("TOPLEFT", t[a], pa)
    t[i]:SetPoint("BOTTOMRIGHT", t[b], pb)
    t[i]:SetTexCoord(...)
  end
  entre(2, 1, "TOPRIGHT", 3, "BOTTOMLEFT", U, 1 - U, 0, U)
  entre(8, 7, "TOPRIGHT", 9, "BOTTOMLEFT", U, 1 - U, 1 - U, 1)
  entre(4, 1, "BOTTOMLEFT", 7, "TOPRIGHT", 0, U, U, 1 - U)
  entre(6, 3, "BOTTOMLEFT", 9, "TOPRIGHT", 1 - U, 1, U, 1 - U)
  entre(5, 1, "BOTTOMRIGHT", 9, "TOPLEFT", U, 1 - U, U, 1 - U)
  return t
end

local function pintavel(f, fundo, borda, corF, corB)
  f.SetBackdropColor = function(_, vr, vg, vb, va)
    for _, t in ipairs(fundo) do t:SetVertexColor(vr, vg, vb, va or 1) end
  end
  f.SetBackdropBorderColor = function(_, vr, vg, vb, va)
    for _, t in ipairs(borda) do t:SetVertexColor(vr, vg, vb, va or 1) end
  end
  f:SetBackdropColor(unpack(corF))
  f:SetBackdropBorderColor(unpack(corB))
end

local function caixaRedonda(f, fundo, borda, canto)
  pintavel(f, fatias(f, "bt_fundo", canto or 9, "BACKGROUND"), fatias(f, "bt_borda", canto or 9, "BORDER"), fundo, borda)
end

local function bola(f, fundo, borda)
  local a, b = arte(f, "bola_fundo", 10, 10, "BACKGROUND", 1), arte(f, "bola_borda", 10, 10, "BORDER", 1)
  a:SetAllPoints()
  b:SetAllPoints()
  pintavel(f, { a }, { b }, fundo, borda)
end

local function botao(pai, w, h, rotulo, estilo, aoClicar, redondo)
  local e = ESTILOS[estilo]
  local b = CreateFrame("Button", nil, pai)
  b:SetSize(w, h)
  if redondo then bola(b, e.fundo, e.borda) else caixaRedonda(b, e.fundo, e.borda, math.min(e.canto or 9, h / 2)) end
  local t = texto(b, e.tam, e.cor)
  t:SetPoint("CENTER")
  t:SetJustifyH("CENTER")
  t:SetJustifyV("MIDDLE")
  t:SetText(rotulo)
  b.txt = t
  b.bordaFixa = false
  b:SetScript("OnEnter", function(s) s:SetBackdropBorderColor(1, 0.82, 0, 1) end)
  b:SetScript("OnLeave", function(s) s:SetBackdropBorderColor(unpack(s.bordaFixa or e.borda)) end)
  b:SetScript("OnClick", aoClicar)
  return b
end

---------------------------------------------------------------------------
-- Som
---------------------------------------------------------------------------
local function tocarAlarme()
  ns.tocar(true)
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
    entrada = 0.6743, tutorial = 0.7070, pull = 0.815, cidade = 0.7487, bracos = 0.6499,
    bolsa = 0.6833, quest = 0.6653, pausa = 0.6611,
    voo = 0.6845, fabricou = 0.7023, grupo = 0.7088, convite = 0.6782, sussurro = 0.7298,
    apanhando = 0.6838, inativo = 0.7097, juntas = 0.6743,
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
      if not (t:find("{q}", 1, true) and not d.q) and not (usaG and not d.g) and not (usaL and not d.l) and not (usaN and (not d.n or (d.n == 1 and d.plural))) then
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
    local larg = (it.pull and 400 or it.tut and 330 or it.grande and 350 or (it.fixo or it.varios) and 330 or 290) * k
    local vao = (it.grande and 30 or 24) * k -- espaço entre ela e o balão
    -- com um convite, summon ou outra pergunta do jogo na tela, vai pro lado e mais embaixo, pra não cobrir os botões
    local canto = not it.grande and (it.canto or (StaticPopup1 and StaticPopup1:IsShown())) and true or false
    local cx
    if it.tut then
      dir = false
      cx = w / 2 + 12 * k
    elseif it.grande then
      cx = math.max(w / 2 + 8, W * 0.28)
    elseif canto then
      cx = w / 2 + 12 * k
    else
      cx = (W - w - vao - larg) / 2 + w / 2 -- ela e o balão juntos, no centro
    end
    if dir then cx = W - cx end
    baba.base = it.grande and -h * 0.03 or H * (canto and 0.30 or 0.60) -- as pequenas ficam na altura dos avisos do jogo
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
    fala:SetText(ns.pintar(it.fala, ns.COR_QUEST))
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
    if it.tut then y = math.min(h * 0.99, H - alt - 8 * k) end
    -- a lista abre embaixo do balão: ele sobe se ela não couber
    if it.login then y = math.max(y, math.min(GoblinNannyEditor:GetHeight() + 18, H - alt - 12 * k)) end
    balao:ClearAllPoints()
    if it.tut then
      balao:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 12 * k, y)
    elseif dir then
      balao:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", cx - x, y)
    else
      balao:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", cx + x, y)
    end
    baba.balaoX, baba.balaoY = dir and (cx - x) or (cx + x), y
    rabo:SetSize(38 * k, 32 * k)
    rabo:ClearAllPoints()
    if it.tut then -- aponta pra baixo
      rabo:SetSize(32 * k, 38 * k)
      rabo:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1); raboBorda:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)
      rabo:SetPoint("TOP", balao, "BOTTOM", 10 * k, 6)
    elseif dir then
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
    -- as pequenas passam por cima das janelas do addon; as grandes ficam atrás delas
    f:SetFrameStrata(it.pull and "FULLSCREEN_DIALOG" or it.grande and "HIGH" or "FULLSCREEN")
    montar(it)
    balao:EnableMouse((it.dur or it.fixo) and true or false)
    f:SetAlpha(0)
    posicionar(baba.base)
    f:Show()
    if it.som then ns.tocar() end -- na vez dela, não quando entra na fila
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
  balao:SetScript("OnClick", function()
    local fazer = baba.atual and not baba.saindo and baba.atual.aoClicar
    baba.sair()
    if fazer then fazer() end
  end)

  -- Troca o conteúdo do balão que já está na tela, sem sumir e voltar
  local function trocar(it)
    baba.atual, baba.t = it, math.min(baba.t, 0.35)
    f:SetFrameStrata("FULLSCREEN")
    montar(it)
    posicionar(baba.base)
    balao:EnableMouse(true)
  end

  -- Soma um aviso a outro que está na tela ou esperando: viram um balão só, em lista
  local function juntar(a, it)
    local nova, achou = it.linhas[1], false
    for i, l in ipairs(a.linhas) do
      if l.chave == nova.chave then a.linhas[i], achou = nova, true end
    end
    if not achou then table.insert(a.linhas, nova) end
    if #a.linhas == 1 then a.fala = it.fala; return end
    local t = { L.MANY }
    for _, l in ipairs(a.linhas) do table.insert(t, "- " .. l.t) end
    a.fala, a.pose, a.grande, a.varios = table.concat(t, "\n"), "juntas", false, true
    a.dur = math.min(18, 6 + 2 * #a.linhas)
  end

  local function por(it)
    it.quando = GetTime()
    local a = baba.atual
    if ns.at.juntar(it) then return end
    if not a then
      comecar(it)
    elseif a.linhas and not baba.saindo then
      juntar(a, it)
      trocar(a)
    elseif baba.fila[1] then
      juntar(baba.fila[1], it)
      baba.fila[1].quando = it.quando
    else
      baba.fila[1] = it
    end
  end

  -- Recado do modo Alt+Tab: fica na tela até o jogador se mexer. Não passa por cima do tutorial nem da entrada
  function baba.recado(it)
    local a = baba.atual
    if a and (a.login or a.tut or a.pull) then return false end
    if a and not baba.saindo and not a.grande then trocar(it) else comecar(it) end
    return true
  end

  -- Aviso normal. O chat recebe a versão direta, com todos os dados.
  -- Fala na hora, sem olhar a calma
  function baba.falar(chave, pose, grande, d, chat)
    if chat then msg(chat) end
    if baba.combate then return end
    local fala = sortear(chave, d or {})
    por({ fala = fala, pose = pose, grande = grande, dur = grande and 7 or 6, som = true,
      linhas = { { chave = chave, t = chat or fala, fala = fala, pose = pose } } })
  end

  -- Nos dois modos, um respiro entre um balão de lembrete e outro. O Foco cobra: repete, e bronca não espera.
  -- O Alt+Tab só lembra: o mesmo assunto demora a voltar.
  -- Os chamados (voo, convite...) e o alarme de pull não passam por aqui
  local RESPIRO = 60
  local MESMO = { QUESTS = "QUEST", LONGE = "QUEST", LONGES = "QUEST", CHEIA = "BOLSA" }
  local REPETE = { BOLSA = 900, QUEST = 300 } -- o mesmo assunto, só depois de tantos segundos
  local JA = { BOLSA = true, CHEIA = true }   -- não espera o respiro
  local falouEm, ultimaVez, espera = -100000, {}, {}

  local function podeFalar(chave)
    local agora, k = GetTime(), MESMO[chave] or chave
    if db.modo == "alttab" and agora - (ultimaVez[k] or -100000) < (REPETE[k] or 0) then return false end
    local passou = agora - falouEm
    return JA[chave] or passou < 6 or passou >= RESPIRO -- logo em seguida entra no mesmo balão
  end
  local function falarAgora(chave, ...)
    falouEm, ultimaVez[MESMO[chave] or chave] = GetTime(), GetTime()
    baba.falar(chave, ...)
  end
  function baba.falou() falouEm = GetTime() - 6 end -- um chamado também conta pro respiro

  -- vale(): o assunto ainda faz sentido? Com ela o lembrete espera a vez; sem ela, fora de hora ele se perde
  function baba.avisar(chave, pose, grande, d, chat, vale)
    local bronca = db.modo ~= "alttab" and not vale
    if not baba.combate and not ns.at.noVoo() and (bronca or podeFalar(chave)) then
      espera[chave] = nil
      falarAgora(chave, pose, grande, d, chat)
    elseif vale then
      espera[chave] = { pose, grande, d, chat, vale }
    end
  end
  function baba.soltar()
    if baba.combate or not next(espera) or ns.at.noVoo() then return end
    for chave, e in pairs(espera) do
      if not e[5]() then
        espera[chave] = nil
      elseif podeFalar(chave) then
        espera[chave] = nil
        falarAgora(chave, e[1], e[2], e[3], e[4])
      end
    end
  end
  function baba.acalmar() falouEm, ultimaVez, espera = -100000, {}, {} end

  -- Alarme de pull: passa na frente de tudo e só sai quando o jogador agir
  function baba.pull()
    baba.fila = {}
    local grito = db.msgPull or sortear("PULL", {}):gsub("([%?!]) +", "%1\n", 1) -- a ordem fica sozinha na linha
    comecar({ fala = grito, pose = "pull", grande = true, pull = true })
  end

  -- Pergunta os objetivos ao entrar; fica até o editor fechar
  function baba.login(comSugestao)
    comecar({ fala = sortear(comSugestao and "SUGERE" or "LOGIN", {}), pose = "entrada", grande = true, login = true })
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
    if not (baba.atual and baba.atual.fixo) then baba.sair() end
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
painel:SetSize(290, 80)
local pintarMoldura = moldura(painel, 5, 11)
painel:SetMovable(true)
painel:SetClampedToScreen(true)
painel:EnableMouse(true)
painel:RegisterForDrag("LeftButton")
painel:Hide()

local pFolha = pergaminho(painel)
local pRotulo = texto(painel, 14, COR.ouro)
pRotulo:SetPoint("TOPLEFT", 19, -12)
pRotulo:SetWidth(164)
if pRotulo.SetWordWrap then pRotulo:SetWordWrap(false) end

local pVazio = texto(painel, 13, TINTA)
pVazio:SetPoint("TOPLEFT", 22, -46)
pVazio:SetWidth(246)
pVazio:SetText(L.PANEL_EMPTY)

local atualizarPainel -- definida abaixo
local janelas = {}    -- abrirPlanos, abrirConfig (definidas mais abaixo)

-- Botõezinhos no topo do painel: planos, configurações e minimizar
local function botaoTopo(xOff, dica, aoClicar)
  local b = CreateFrame("Button", nil, painel)
  b:SetSize(20, 20)
  b:SetPoint("TOPRIGHT", xOff * 1.1 - 6, -9)
  bola(b, ESTILOS.chip.fundo, ESTILOS.chip.borda)
  b:SetScript("OnEnter", function(s)
    s:SetBackdropBorderColor(1, 0.82, 0, 1)
    GameTooltip:SetOwner(s, "ANCHOR_TOP")
    GameTooltip:AddLine(dica)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(s)
    s:SetBackdropBorderColor(unpack(ESTILOS.chip.borda))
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
for _, d in ipairs({
  { -30, L.CFG_TITLE, "ic_config", function() janelas.abrirConfig() end },
  { -50, L.PLANS_TITLE, "ic_planos", function() janelas.abrirPlanos() end },
}) do
  local t = arte(botaoTopo(d[1], d[2], d[4]), d[3], 12, 12)
  t:SetVertexColor(1, 0.82, 0)
  t:SetPoint("CENTER")
end
do
  local q = texto(botaoTopo(-70, L.TUT_TITLE, function() janelas.tutorial() end), 12, COR.ouro)
  q:SetPoint("CENTER")
  q:SetText("?")
end

-- /nanny hide vale até o /nanny show, mesmo com loading ou relogando
-- (no modo Alt+Tab ele só aparece se houver algo na lista)
local function mostrarPainel()
  painel:SetShown(not db.oculto and (db.modo ~= "alttab" or db.itens ~= nil))
end

local linhas = {}
for i = 1, MAX_ITENS do
  local b = CreateFrame("Button", nil, painel)
  b:SetSize(246, 16)
  b:RegisterForClicks("LeftButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function() painel:StartMoving() end)
  b:SetScript("OnDragStop", function() painel:GetScript("OnDragStop")(painel) end)

  local q = CreateFrame("Frame", nil, b, "BackdropTemplate")
  q:SetSize(14, 14)
  q:SetPoint("TOPLEFT", 0, -1)
  caixaRedonda(q, PAPEL, BORDA_TINTA, 4)
  local marca = arte(q, "visto", 19, 19, "OVERLAY")
  marca:SetVertexColor(0.18, 0.48, 0.20)
  marca:SetPoint("CENTER", 2, 2)

  local t = texto(b, 13, TINTA)
  t:SetPoint("TOPLEFT", 23, 0)
  t:SetWidth(223)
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

-- Rodapé: feitos, barra e tempo de sessão
local pFeitos = texto(painel, 11, AREIA)
pFeitos:SetPoint("BOTTOMLEFT", 20, 11)
local pTempo = texto(painel, 11, AREIA)
pTempo:SetPoint("BOTTOMRIGHT", -20, 11)
pTempo:SetJustifyH("RIGHT")
local pBarra = CreateFrame("Frame", nil, painel, "BackdropTemplate")
pBarra:SetHeight(9)
pBarra:SetPoint("LEFT", pFeitos, "RIGHT", 9, 0)
pBarra:SetPoint("RIGHT", pTempo, "LEFT", -9, 0)
caixa(pBarra, { 0.09, 0.05, 0.03, 1 }, { 0.54, 0.37, 0.13, 1 })
local pCheio = pBarra:CreateTexture(nil, "ARTWORK")
pCheio:SetPoint("TOPLEFT", 1, -1)
pCheio:SetPoint("BOTTOMLEFT", 1, 1)

atualizarPainel = function()
  local seg = time() - (db.sessaoInicio or time())
  pTempo:SetText(string.format(L.PANEL_SESSION, math.floor(seg / 3600), math.floor(seg % 3600 / 60)))
  local itens = db.itens or {}
  local vazio, mini = #itens == 0, db.minimizado and true or false
  bMinV:SetShown(mini)

  local feitos, y = 0, -46
  for i, b in ipairs(linhas) do
    local it = itens[i]
    if it and it.ok then feitos = feitos + 1 end
    if it and not mini then
      b.txt:SetText(it.t)
      b.txt:SetTextColor(unpack(it.ok and TINTA_FEITO or TINTA))
      b.marca:SetShown(it.ok and true or false)
      local h = math.max(16, b.txt:GetStringHeight())
      b:SetHeight(h)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", 22, y)
      y = y - h - 7
      b:Show()
    else
      b:Hide()
    end
  end

  local tudo = not vazio and feitos == #itens
  if tudo then pintarMoldura(0.55, 1.0, 0.55) else pintarMoldura(1, 1, 1) end
  pRotulo:SetTextColor(unpack(tudo and COR.verde or COR.ouro))
  local titulo = L.LIST_TITLE
  if tudo then
    titulo = L.PANEL_ALL_DONE
  elseif mini and not vazio then
    titulo = feitos .. "/" .. #itens .. "  " .. (pendentes()[1] or "") -- minimizado: só o próximo
  end
  pRotulo:SetText(titulo)

  pVazio:SetShown(vazio and not mini)
  if vazio then y = -46 - pVazio:GetStringHeight() - 7 end
  local rodape = not vazio and not mini
  for _, o in ipairs({ pFeitos, pTempo, pBarra }) do o:SetShown(rodape) end
  pFolha:SetShown(not mini)
  pFolha.borda:SetShown(not mini)
  if mini then painel:SetHeight(39); return end

  pFolha:ClearAllPoints()
  pFolha:SetPoint("TOPLEFT", 12, -36)
  pFolha:SetPoint("TOPRIGHT", -12, -36)
  pFolha:SetHeight(-y - 36 + 4)
  if rodape then
    pFeitos:SetText(feitos .. "/" .. #itens)
    pCheio:SetWidth(math.max(1, (pBarra:GetWidth() - 2) * feitos / #itens))
    pCheio:SetColorTexture(unpack(tudo and { 0.36, 0.75, 0.36, 1 } or { 0.89, 0.63, 0.18, 1 }))
    painel:SetHeight(-y + 4 + 30)
  else
    painel:SetHeight(-y + 4 + 13)
  end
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
moldura(editor, 6, 14)
do
  local folha = pergaminho(editor)
  folha:SetPoint("TOPLEFT", 14, -46)
  folha:SetPoint("BOTTOMRIGHT", -14, 66)
  local caneca = arte(editor, "caneca", 84, 100, "OVERLAY")
  caneca:SetPoint("BOTTOMRIGHT", editor, "TOPRIGHT", -34, -12)
end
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
  if db then atualizarPainel(); mostrarPainel() end
end)

local eTitulo = texto(editor, 18, COR.ouro)
eTitulo:SetPoint("TOP", 0, -18)
eTitulo:SetJustifyH("CENTER")
eTitulo:SetText(L.EDITOR_TITLE)

local eRotulo = texto(editor, 11, TINTA_SUAVE)
eRotulo:SetPoint("TOPLEFT", 24, -54)
eRotulo:SetText(L.EDITOR_HINT)

local campos = {}
local salvarObjetivo, fecharEditor -- definidas abaixo

for i = 1, MAX_ITENS do
  local n = texto(editor, 13, VINHO)
  n:SetPoint("TOPLEFT", 26, -80 - (i - 1) * 40)
  n:SetText(i .. ".")

  local c = CreateFrame("EditBox", nil, editor, "BackdropTemplate")
  c:SetSize(408, 34)
  c:SetPoint("TOPLEFT", 48, -70 - (i - 1) * 40)
  caixaRedonda(c, PAPEL, BORDA_PAPEL, 7)
  c:SetFont(FONTE, 14, "")
  c:SetTextColor(unpack(TINTA))
  c:SetTextInsets(12, 12, 0, 0)
  c:SetAutoFocus(false)
  c:SetMaxLetters(100)
  c:SetScript("OnEditFocusGained", function(s) s:SetBackdropBorderColor(unpack(VINHO)) end)
  c:SetScript("OnEditFocusLost", function(s) s:SetBackdropBorderColor(unpack(BORDA_PAPEL)) end)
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
  mostrarPainel()
end

fecharEditor = function()
  editor:Hide()
  atualizarPainel()
  mostrarPainel()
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
  for i, c in ipairs(campos) do
    local it = db.itens and db.itens[i]
    c:SetText(it and it.t or "")
  end
  local sugeriu = ns.sug.preparar(entrada) -- também acerta a altura da janela
  if entrada and not baba.combate then
    baba.login(sugeriu)
    local canto = db.lado == "R" and "TOPRIGHT" or "TOPLEFT"
    editor:SetClampedToScreen(true)
    editor:SetPoint(canto, UIParent, "BOTTOMLEFT", baba.balaoX, baba.balaoY - 10)
  else
    editor:SetPoint("CENTER", 0, 120)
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
-- Janela da babá: menu à esquerda, páginas de configurações e planos à direita.
-- Medidas iguais às do desenho; a escala ajusta pro tamanho da tela do jogo.
---------------------------------------------------------------------------
local janela = CreateFrame("Frame", "GoblinNannyWindow", UIParent)
-- com a babá em cima, ocupa uns 75% da altura da tela em qualquer resolução ou escala de interface
function janelas.escala()
  return UIParent:GetHeight() * 0.75 / 816
end
local paginas = {}
do
  local f = janela
  f:SetSize(1100, 724)
  f:SetPoint("CENTER", 0, -40)
  f:SetFrameStrata("DIALOG")
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:Hide()
  tinsert(UISpecialFrames, "GoblinNannyWindow")

  -- engrenagens atrás da moldura
  local fundo = CreateFrame("Frame", nil, f)
  fundo:SetAllPoints()
  fundo:SetFrameLevel(math.max(0, (f:GetFrameLevel() or 1) - 1))
  for _, e in ipairs({ { "eng1", 170, 935, 3 }, { "eng2", 112, 1048, -14 }, { "eng2", 92, 1064, -702 }, { "eng1", 72, 968, -704 } }) do
    arte(fundo, e[1], e[2], e[2], "BACKGROUND"):SetPoint("CENTER", f, "TOPLEFT", e[3], e[4])
  end
  moldura(f, 10, 22)
  local folha = pergaminho(f)
  folha:SetPoint("TOPLEFT", 290, -70)
  folha:SetPoint("BOTTOMRIGHT", -22, 22)

  local titulo = texto(f, 31, COR.ouro)
  titulo:SetPoint("TOPLEFT", 298, -24)
  local x = botao(f, 42, 42, "", "primario", function() f:Hide() end, true)
  x:SetPoint("TOPRIGHT", -24, -18)
  local xt = texto(x, 26, COR.ouro)
  xt:SetPoint("CENTER", 0, 1)
  xt:SetText("x")

  -- a babá fica na frente da moldura; o menu, na frente dela
  local frente = CreateFrame("Frame", nil, f)
  frente:SetAllPoints()
  frente:SetFrameLevel((f:GetFrameLevel() or 1) + 6)
  local boneca = arte(frente, "regulando", 278, 424)
  boneca:SetPoint("TOPLEFT", 10, 92)
  local enfeite = arte(frente, "almotolia", 120, 108)
  local menu = CreateFrame("Frame", nil, f)
  menu:SetFrameLevel((f:GetFrameLevel() or 1) + 8)
  menu:SetPoint("TOPLEFT", 11, -278)
  menu:SetSize(271, 410)
  local tapa = menu:CreateTexture(nil, "BACKGROUND")
  tapa:SetTexture(ARTE .. "couro")
  tapa:SetAllPoints()
  tapa:SetTexCoord(1 / 1080, 272 / 1080, 268 / 704, 678 / 704)

  local abas = {}
  local function aba(i, rotulo, aoClicar)
    local b = botao(menu, 222, 52, rotulo, "aba", aoClicar)
    b:SetPoint("TOPLEFT", 25, -18 - (i - 1) * 62)
    b.txt:SetWidth(210)
    if b.txt.SetWordWrap then b.txt:SetWordWrap(false) end
    abas[i] = b
  end
  aba(1, L.CFG_TITLE, function() janelas.mostrar("config") end)
  aba(2, L.PLANS_TITLE, function() janelas.mostrar("planos") end)
  aba(3, L.LIST_TITLE, function() f:Hide(); janelas.abrirLista() end)
  aba(4, L.TUT_TITLE, function() f:Hide(); janelas.tutorial() end)
  local bTeste = botao(menu, 222, 48, L.BTN_TEST, "latao", function() janelas.testar() end)
  bTeste:SetPoint("BOTTOMLEFT", 25, 14)

  -- chave Foco / Alt+Tab no topo das configurações
  local chave = CreateFrame("Frame", nil, f)
  chave:SetSize(312, 46)
  chave:SetPoint("TOPRIGHT", -80, -16)
  local modos = {}
  for i, m in ipairs({ { "foco", L.MODE_FOCUS }, { "alttab", L.MODE_ALT } }) do
    local b = botao(chave, 152, 42, m[2], "aba", function() janelas.trocarModo(m[1]) end)
    b:SetPoint("LEFT", (i - 1) * 158, 0)
    b.txt:SetFont(FONTE, 17, "")
    b.txt:SetWidth(142)
    if b.txt.SetWordWrap then b.txt:SetWordWrap(false) end
    modos[m[1]] = b
  end

  for n, nome in pairs({ config = "GoblinNannyConfig", planos = "GoblinNannyPlans", alttab = "GoblinNannyAltTab" }) do
    local pg = CreateFrame("Frame", nome, f)
    pg:SetPoint("TOPLEFT", folha)
    pg:SetPoint("BOTTOMRIGHT", folha)
    pg:SetFrameLevel((f:GetFrameLevel() or 1) + 2)
    pg:Hide()
    paginas[n] = pg
  end

  local PAGINA = {
    config = { L.CFG_TITLE, 1, "regulando", { "almotolia", 120, 108, "BOTTOMLEFT", "TOPLEFT", 720, -5 } },
    alttab = { L.CFG_TITLE, 1, "viajando", { "almotolia", 120, 108, "BOTTOMLEFT", "TOPLEFT", 620, -5 } },
    planos = { L.PLANS_TITLE, 2, "anotando", { "moedas", 128, 100, "BOTTOMRIGHT", "BOTTOMRIGHT", -34, 26 } },
  }
  -- cada modo tem a sua página de configurações; o tutorial sempre mostra a do Foco
  local function pagina(n)
    if n == "config" and db.modo == "alttab" and not (baba.emTutorial and baba.emTutorial()) then return "alttab" end
    return n
  end
  function janelas.mostrar(n)
    n = pagina(n)
    for k, pg in pairs(paginas) do if k ~= n then pg:Hide() end end
    local d = PAGINA[n]
    titulo:SetText(d[1])
    for i, b in ipairs(abas) do
      local ativa = i == d[2]
      b.bordaFixa = ativa and { 0.94, 0.81, 0.49, 1 } or false
      b:SetBackdropColor(unpack(ativa and ESTILOS.primario.fundo or ESTILOS.aba.fundo))
      b:SetBackdropBorderColor(unpack(b.bordaFixa or ESTILOS.aba.borda))
      b.txt:SetTextColor(unpack(ativa and COR.ouro or AREIA))
    end
    chave:SetShown(d[2] == 1)
    for m, b in pairs(modos) do
      local ativa = (n == "alttab") == (m == "alttab")
      b.bordaFixa = ativa and { 0.94, 0.81, 0.49, 1 } or false
      b:SetBackdropColor(unpack(ativa and ESTILOS.primario.fundo or { 0.10, 0.06, 0.035, 1 }))
      b:SetBackdropBorderColor(unpack(b.bordaFixa or ESTILOS.aba.borda))
      b.txt:SetTextColor(unpack(ativa and COR.ouro or AREIA))
    end
    boneca:SetTexture(ARTE .. d[3])
    local e = d[4]
    enfeite:SetTexture(ARTE .. e[1])
    enfeite:SetSize(e[2], e[3])
    enfeite:ClearAllPoints()
    enfeite:SetPoint(e[4], f, e[5], e[6], e[7])
    if not f:IsShown() and not (baba.emTutorial and baba.emTutorial()) then f:SetScale(janelas.escala()) end
    f:Show()
    if paginas[n].preparar then paginas[n].preparar() end
    paginas[n]:Show()
  end
  function janelas.alternar(n)
    if f:IsShown() and paginas[pagina(n)]:IsShown() then f:Hide() else janelas.mostrar(n) end
  end
  function janelas.centralizar()
    f:SetScale(janelas.escala())
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", 0, -40)
  end
  f:SetScript("OnHide", function(self)
    if self:IsShown() then return end -- só a UI escondida (Alt+Z)
    for _, pg in pairs(paginas) do pg:Hide() end
  end)
end
janelas.abrirConfig = function() janelas.alternar("config") end
janelas.abrirPlanos = function() janelas.alternar("planos") end
janelas.abrirLista = function() abrirEditor() end

---------------------------------------------------------------------------
-- Página: planos de longo prazo (salvos por personagem)
---------------------------------------------------------------------------
do
  local MAX_PLANOS = 8
  local f = paginas.planos
  local d = texto(f, 17, TINTA)
  d:SetPoint("TOPLEFT", 28, -22)
  d:SetWidth(732)
  d:SetSpacing(3)
  d:SetText((L.PLANS_HINT:gsub("%s+2%. ", "\n2. ")))

  local linhasP = {}
  local function pintar(l)
    l.marca:SetShown(l.ok and true or false)
    l.campo:SetTextColor(unpack(l.ok and TINTA_FEITO or TINTA))
    local tx = strtrim(l.campo:GetText() or "")
    if l.exemplo then l.exemplo:SetShown(tx == "" and not l.campo:HasFocus()) end
    -- o botão só aparece com texto, e diz se a meta já está na lista de hoje
    local naLista = false
    for _, it in ipairs(db and db.itens or {}) do if tx ~= "" and it.t == tx then naLista = true end end
    if l.hoje then
      l.hoje:SetShown(tx ~= "")
      l.hoje.txt:SetText(naLista and L.BTN_ADDED or "+ " .. L.BTN_TODAY)
      l.hoje.txt:SetTextColor(unpack(naLista and { 0.93, 1, 0.86 } or COR.ouro))
      l.hoje.txt:SetPoint("CENTER", naLista and 12 or 0, 0)
      l.hoje.visto:SetShown(naLista)
      l.hoje:SetBackdropColor(unpack(naLista and { 0.24, 0.46, 0.20, 1 } or ESTILOS.primario.fundo))
      l.hoje.bordaFixa = naLista and { 0.62, 0.82, 0.46, 1 } or false
      l.hoje:SetBackdropBorderColor(unpack(l.hoje.bordaFixa or ESTILOS.primario.borda))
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
    local y = -88 - (i - 1) * 59
    l.quadro = CreateFrame("Button", nil, f, "BackdropTemplate")
    l.quadro:SetSize(32, 32)
    l.quadro:SetPoint("TOPLEFT", 28, y - 6)
    caixaRedonda(l.quadro, PAPEL, BORDA_TINTA, 7)
    l.marca = arte(l.quadro, "visto", 38, 38, "OVERLAY")
    l.marca:SetVertexColor(0.18, 0.48, 0.20)
    l.marca:SetPoint("CENTER", 3, 3)
    l.quadro:SetScript("OnClick", function()
      if strtrim(l.campo:GetText() or "") == "" then return end
      l.ok = not l.ok
      pintar(l)
      salvar()
    end)

    local c = CreateFrame("EditBox", nil, f, "BackdropTemplate")
    c:SetSize(520, 44)
    c:SetPoint("TOPLEFT", 74, y)
    caixaRedonda(c, PAPEL, BORDA_PAPEL, 9)
    c:SetFont(FONTE, 18, "")
    c:SetTextInsets(14, 14, 0, 0)
    c:SetAutoFocus(false)
    c:SetMaxLetters(100)
    if i == 1 then
      l.exemplo = texto(c, 18, { 0.49, 0.41, 0.29 })
      l.exemplo:SetPoint("LEFT", 14, 0)
      l.exemplo:SetText(L.PLANS_EXAMPLE)
    end
    c:SetScript("OnTextChanged", function(s)
      if strtrim(s:GetText() or "") == "" then l.ok = false end -- apagou: o próximo plano começa desmarcado
      pintar(l)
    end)
    c:SetScript("OnEditFocusGained", function(s) s:SetBackdropBorderColor(unpack(VINHO)); pintar(l) end)
    c:SetScript("OnEditFocusLost", function(s) s:SetBackdropBorderColor(unpack(BORDA_PAPEL)); salvar(); pintar(l) end)
    c:SetScript("OnEscapePressed", function() janela:Hide() end)
    c:SetScript("OnEnterPressed", function() linhasP[i % MAX_PLANOS + 1].campo:SetFocus() end)
    c:SetScript("OnTabPressed", function() linhasP[i % MAX_PLANOS + 1].campo:SetFocus() end)
    l.campo = c

    local hoje = botao(f, 152, 44, "", "primario", function()
      local tx = strtrim(c:GetText() or "")
      if tx == "" then return end
      db.itens = db.itens or {}
      for k, it in ipairs(db.itens) do
        if it.t == tx then -- já está na lista: clicar de novo tira de hoje (o plano continua aqui)
          table.remove(db.itens, k)
          if #db.itens == 0 then db.itens = nil end
          atualizarPainel()
          pintar(l)
          return
        end
      end
      if #db.itens >= MAX_ITENS then msg(L.PLANS_FULL); return end
      table.insert(db.itens, { t = tx, ok = false })
      if not janelas.mudo then msg(string.format(L.PLANS_ADDED, tx)) end
      atualizarPainel()
      mostrarPainel()
      pintar(l)
    end)
    hoje.txt:SetFont(FONTE, 17, "")
    hoje.visto = arte(hoje, "visto", 20, 20)
    hoje.visto:SetPoint("RIGHT", hoje.txt, "LEFT", -6, 1)
    hoje.visto:SetVertexColor(0.93, 1, 0.86)
    hoje.visto:Hide()
    l.hoje = hoje
    hoje:SetPoint("TOPLEFT", 608, y)
    linhasP[i] = l
  end

  f:SetScript("OnHide", function(self)
    if self:IsShown() or not cdb then return end
    salvar()
  end)
  janelas.largarTeclado = function() for _, l in ipairs(linhasP) do l.campo:ClearFocus() end end
  janelas.planos, janelas.hoje, janelas.linha1, janelas.pintar = f, linhasP[1].hoje, linhasP[1], pintar
  f.preparar = function()
    for i, l in ipairs(linhasP) do
      local it = cdb.planos and cdb.planos[i]
      l.ok = it and it.ok or false
      l.campo:SetText(it and it.t or "")
      l.campo:SetCursorPosition(0)
      pintar(l)
    end
  end
end

---------------------------------------------------------------------------
-- Página: configurações
---------------------------------------------------------------------------
do
  local rab = arte(paginas.config, "rabisco", 291, 130, "BACKGROUND", 1)
  rab:SetPoint("BOTTOMRIGHT", -14, 24)
  rab:SetAlpha(0.5)
  -- peças de uma página de ajustes; o modo Alt+Tab monta a dele com as mesmas
  function janelas.montadores(f)
  local atualizar = {}

  local function linha(x, y, rotulo)
    local rt = texto(f, 16, TINTA)
    rt:SetPoint("LEFT", f, "TOPLEFT", x, y - 17)
    rt:SetWidth(206)
    rt:SetJustifyV("MIDDLE")
    rt:SetText(rotulo)
    if #rotulo > 26 and rt:GetStringHeight() > 34 then rt:SetFont(FONTE, 14, "") end
  end
  -- tipos: liga (chave) | num (passo, mínimo, máximo, aceita desligar, unidade) | op (valores, nomes)
  local function liga(x, y, chave)
    local c = CreateFrame("Button", nil, f)
    c:SetSize(68, 34)
    c:SetPoint("TOPRIGHT", f, "TOPLEFT", x + 350, y)
    local v = arte(c, "chave_on", 68, 34)
    v:SetPoint("CENTER")
    local function mostrar() v:SetTexture(ARTE .. (db[chave] and "chave_on" or "chave_off")) end
    c:SetScript("OnClick", function() db[chave] = not db[chave]; mostrar() end)
    table.insert(atualizar, mostrar)
  end
  local function num(x, y, chave, passo, minimo, maximo, desliga, un)
    local q = CreateFrame("Frame", nil, f, "BackdropTemplate")
    q:SetSize(134, 34)
    q:SetPoint("TOPRIGHT", f, "TOPLEFT", x + 350, y)
    caixaRedonda(q, PAPEL, BORDA_TINTA, 10)
    local valor = texto(q, 16, TINTA)
    valor:SetPoint("CENTER")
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
    local menos = botao(q, 32, 34, "-", "chip", function() mudar(-1) end)
    menos:SetPoint("LEFT")
    menos.txt:SetFont(FONTE, 20, "")
    local mais = botao(q, 32, 34, "+", "chip", function() mudar(1) end)
    mais:SetPoint("RIGHT")
    mais.txt:SetFont(FONTE, 20, "")
    table.insert(atualizar, mostrar)
  end
  local function op(x, y, chave, valores, nomes)
    local b
    local function mostrar()
      for i, v in ipairs(valores) do if db[chave] == v then b.txt:SetText(nomes[i]) end end
    end
    b = botao(f, 134, 34, "", "papel", function()
      for i, v in ipairs(valores) do
        if db[chave] == v then db[chave] = valores[i % #valores + 1]; break end
      end
      mostrar()
    end)
    b:SetPoint("TOPRIGHT", f, "TOPLEFT", x + 350, y)
    janelas[chave] = b
    table.insert(atualizar, mostrar)
  end

  local function grupo(x, y, nome, larg)
    local t = texto(f, 21, VINHO)
    t:SetPoint("TOPLEFT", x, y)
    t:SetText(nome)
    local risco = f:CreateTexture(nil, "ARTWORK")
    risco:SetColorTexture(0.56, 0.41, 0.20, 0.9)
    risco:SetSize(larg or 350, 2)
    risco:SetPoint("TOPLEFT", x, y - 29)
  end
  f.preparar = function() for _, fn in ipairs(atualizar) do fn() end end
  return linha, liga, num, op, grupo, atualizar
  end

  local f = paginas.config
  local linha, liga, num, op, grupo = janelas.montadores(f)
  local GRUPOS = {
    { 26, -22, L.GRP_COMBAT, {
      { L.CFG_PULL, liga, "pullAtivo" }, { L.CFG_SCREEN, liga, "pullOverlay" },
      { L.CFG_SEC, num, "pullSeg", 1, 1, 30, false, "s" } } },
    { 412, -22, L.GRP_NANNY, {
      { L.CFG_SIZE, op, "tamanho", { 1, 2, 3 }, { L.SIZE_1, L.SIZE_2, L.SIZE_3 } },
      { L.CFG_SIDE, op, "lado", { "L", "R" }, { L.SIDE_L, L.SIDE_R } },
      { L.SND_ON, liga, "sonsOn" } } },
    { 26, -216, L.GRP_IDLE, {
      { L.CFG_CITY, num, "cidadeMin", 1, 1, 120, true, "min" }, { L.CFG_WINDOW, num, "janelaMin", 1, 1, 60, true, "min" },
      { L.CFG_AUCTION, num, "leilaoMin", 1, 1, 60, true, "min" }, { L.CFG_CRAFT, num, "profMin", 1, 1, 60, true, "min" },
      { L.CFG_QUEUE, num, "filaMin", 1, 1, 120, true, "min" }, { L.CFG_IDLE, num, "desvioMin", 1, 1, 120, true, "min" } } },
    { 412, -216, L.GRP_FORGET, {
      { L.CFG_QUEST, num, "questMin", 5, 5, 240, true, "min" }, { L.CFG_REPAIR, num, "reparoPct", 5, 0, 100, false, "%" },
      { L.CFG_BAG, num, "bolsaMin", 1, 0, 40, false, "" }, { L.CFG_BREAK, num, "pausaMin", 15, 15, 600, true, "min" },
      { L.SUG_ON, liga, "sugOn" } } },
  }
  for _, g in ipairs(GRUPOS) do
    local x, y = g[1], g[2]
    grupo(x, y, g[3])
    for i, l in ipairs(g[4]) do
      local yy = y - 42 - (i - 1) * 44
      linha(x, yy, l[1])
      l[2](x, yy, unpack(l, 3))
    end
  end

  janelas.config = f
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
    local k = (alvo:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    e, b = e * k, b * k
    local x0, y0 = cx, cy
    local x1, y1 = e + alvo:GetWidth() * k * (fx or 0.5), b + alvo:GetHeight() * k * (fy or 0.5)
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

  local passo = 0
  local function aoLado(j)
    j:ClearAllPoints()
    j:SetClampedToScreen(true)
    j:SetPoint("RIGHT", UIParent, "RIGHT", -24, 0)
  end
  local function abrirPagina(n)
    janela:SetScale(janelas.escala() * 0.8)
    aoLado(janela)
    janelas.mostrar(n)
  end
  -- durante a demonstração o painel vai pro meio, longe da babá e do balão
  local function posPainel()
    painel:ClearAllPoints()
    if passo > 0 then
      local k = UIParent:GetHeight() / 768
      painel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 366 * k, 690 * k)
    elseif db.pos then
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
      posPainel()
      lista()
      contornar(painel)
      espera(0.6)
      ir(painel, 0.45, 0.4)
      clicar(L.DEMO_RIGHT, function()
        for _, c in ipairs(campos) do c:SetText(""); c:ClearFocus() end
        ns.sug.esconder()
        editor:Show()
        aoLado(editor)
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
      abrirPagina("planos")
      contornar(janela)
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
      abrirPagina("planos")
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
      abrirPagina("config")
      contornar(janela)
      espera(0.8)
      ir(janelas.tamanho)
      for _ = 1, 3 do
        clicar(L.DEMO_CLICK, function() janelas.tamanho:GetScript("OnClick")(janelas.tamanho) end)
      end
      espera(2)
    end,
  }

  local co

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
    janela:Hide()
    janelas.centralizar()
    posPainel()
  end

  local function encerrar()
    passo = 0
    limparCena()
    janelas.mudo = nil
    baba.devolver()
    db.tutorialVisto = true
    atualizarPainel()
    mostrarPainel()
    if baba.atual and baba.atual.tut then baba.sair() end
  end

  local function mostrar(n)
    passo = n
    limparCena()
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
    janela:Hide()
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
moldura(boas, 6, 16)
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
local versao = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata or function() end)(ADDON, "Version")
bOlho:SetText(L.WELCOME_EYEBROW .. (versao and "  ·  V" .. versao or ""))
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
  local tamanho = C_Container and C_Container.GetContainerNumSlots or GetContainerNumSlots
  if tamanho and (tamanho(0) or 0) == 0 then return 99 end -- bolsas ainda carregando: não é bolsa cheia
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
-- Quests prontas: onde entregar cada uma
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
      local titulo, nivel, grupo, cabecalho, fechado, completa, _, id = GetQuestLogTitle(i)
      if cabecalho and fechado then recolhido = true end
      if titulo and not cabecalho then
        table.insert(lista, { i = i, id = id or titulo, titulo = titulo, completa = (completa == 1 or completa == true), nivel = nivel, grupo = grupo })
      end
    elseif C_QuestLog and C_QuestLog.GetInfo then
      local info = C_QuestLog.GetInfo(i)
      if info and info.isHeader and info.isCollapsed then recolhido = true end
      if info and not info.isHeader and not info.isHidden then
        table.insert(lista, { i = i, id = info.questID, titulo = info.title, completa = C_QuestLog.IsComplete(info.questID),
          nivel = info.difficultyLevel or info.level, grupo = info.suggestedGroup })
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
local prontaDesde = {} -- quando a quest ficou pronta (as de só pegar e entregar já nascem prontas)
local pertoDesde = {}  -- desde quando está do lado de quem recebe
local entregas = {} -- onde cada quest é entregue (calculado uma vez)

-- A babá lembra, não apressa. Quest: só depois de um tempo pronta. No modo Alt+Tab, em tudo, ela ainda
-- espera um pouco no lugar e só fala se a pessoa continuar sem fazer
local ESPERA = { quest = 300, perto = 20, zona = 10, cidade = 120 }
local function madura(q)
  return q.completa and prontaDesde[q.id] and GetTime() - prontaDesde[q.id] >= ESPERA.quest
end

-- Guarda onde cada quest nova foi pega; esquece as que saíram do log
local function sincronizarQuests()
  local lista, recolhido = questsDoLog()
  local noLog = {}
  local recente = GetTime() - aceitouEm < 3
  for _, q in ipairs(lista) do
    noLog[q.id] = true
    prontaDesde[q.id] = q.completa and (prontaDesde[q.id] or GetTime()) or nil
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
  if logPronto and not recolhido and #lista > 0 then
    for id in pairs(cdb.quests) do
      if not noLog[id] then cdb.quests[id], prontaDesde[id], pertoDesde[id], entregas[id] = nil, nil, nil, nil end
    end
  end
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

-- Nomes de todos os lugares do jogo, no idioma do cliente. Lidos aos poucos depois de entrar no jogo
local areas, areasProntas = {}, false -- nome -> lista de ids
local function lerAreas()
  if next(areas) then return end -- só na primeira entrada; as telas de loading seguintes não repetem
  if not (C_Map and C_Map.GetAreaInfo) then areasProntas = true; return end
  local de = 1
  local function lote()
    for id = de, de + 999 do
      local nome = C_Map.GetAreaInfo(id)
      if type(nome) == "string" and #nome > 3 then
        areas[nome] = areas[nome] or {}
        table.insert(areas[nome], id)
      end
    end
    de = de + 1000
    if de < 19000 then C_Timer.After(0.05, lote) else areasProntas = true end
  end
  lote()
end

-- QuestieDB é opcional: quando o jogador tem, ele sabe o NPC e o ponto exato da entrega
local banco, idParaMapa, subParaZona
local function tabelaDoBanco(zdb, campo)
  local v = zdb and zdb.private and zdb.private[campo]
  if type(v) == "string" then local f = loadstring(v); v = f and f() end
  return type(v) == "table" and v or {}
end
local function abrirBanco()
  if banco ~= nil then return banco end
  banco = false
  pcall(function()
    local lib = GetLibQuestieDB and GetLibQuestieDB(6, "GoblinNanny", function() end)
    if not lib then return end
    local zdb = lib.Support and lib.Support.Get("ZoneDB")
    idParaMapa, subParaZona = tabelaDoBanco(zdb, "areaIdToUiMapId"), tabelaDoBanco(zdb, "subZoneToParentZone")
    banco = lib
  end)
  return banco
end

-- Pontos de entrega segundo o QuestieDB: { { area, zona, mapa, x, y, npc }, ... } ou nil
local function pontosDoBanco(id)
  local lib = abrirBanco()
  if not lib or type(id) ~= "number" then return nil end
  local pts = {}
  pcall(function()
    local fim = lib.Quest.finishedBy(id)
    if not fim then return end
    for tipo, ent in ipairs({ lib.Npc, lib.Object }) do
      for _, quem in pairs(fim[tipo] or {}) do
        for area, lugares in pairs(ent.spawns(quem) or {}) do
          local zona = C_Map.GetAreaInfo(area)
          for _, c in pairs(lugares) do
            if zona then
              local temXY = c[1] and c[1] >= 0
              table.insert(pts, { area = area, zona = zona, mapa = idParaMapa[area], npc = ent.name(quem),
                x = temXY and c[1] / 100 or nil, y = temXY and c[2] / 100 or nil })
            end
          end
        end
      end
    end
  end)
  return #pts > 0 and pts or nil
end

local function textoDaQuest(i)
  if not GetQuestLogQuestText then return nil end
  local _, texto
  if SelectQuestLogEntry and GetQuestLogSelection then
    local antes = GetQuestLogSelection()
    SelectQuestLogEntry(i)
    _, texto = GetQuestLogQuestText()
    SelectQuestLogEntry(antes)
  else
    _, texto = GetQuestLogQuestText(i)
  end
  return type(texto) == "string" and texto ~= "" and texto or nil
end

-- O último lugar citado na última frase do objetivo: é ali que as quests dizem pra quem voltar
local function lugarNoTexto(texto)
  texto = texto:gsub("%s+$", "")
  local ini = 1
  for p in texto:gmatch("[%.!%?]%s+()") do ini = p end
  for p in texto:gmatch("。%s*()") do if p <= #texto and p > ini then ini = p end end
  local frase = texto:sub(ini)
  local melhor, fimMelhor = nil, 0
  for nome in pairs(areas) do
    local de = 1
    while true do
      local a, b = frase:find(nome, de, true)
      if not a then break end
      -- não vale pedaço de palavra ("Farm" em "Farmer")
      if not frase:sub(a - 1, a - 1):find("%w") and not frase:sub(b + 1, b + 1):find("%w")
          and (b > fimMelhor or (b == fimMelhor and #nome > #melhor)) then
        melhor, fimMelhor = nome, b
      end
      de = b + 1
    end
  end
  return melhor
end

local function semObjetivos(q)
  if GetNumQuestLeaderBoards then return GetNumQuestLeaderBoards(q.i) == 0 end
  if C_QuestLog and C_QuestLog.GetNumQuestObjectives then return C_QuestLog.GetNumQuestObjectives(q.id) == 0 end
  return false
end

-- Onde a quest é entregue. Na ordem: QuestieDB, o lugar citado no texto dela, e por fim onde ela foi pega
local function entregaDe(q)
  local e = entregas[q.id]
  if e then return e end
  e = { pts = pontosDoBanco(q.id) }
  local texto = textoDaQuest(q.i)
  if areasProntas and texto then e.lugar = lugarNoTexto(texto) end
  local rq = cdb.quests[q.id]
  if not e.pts then
    if e.lugar then
      -- é o mesmo lugar onde foi pega: o ponto guardado serve
      e.pega = rq and not rq.semLocal and (rq.sub == e.lugar or rq.zona == e.lugar) or false
    else
      -- "leve isto a fulano" sem dizer onde: não chuta
      e.pega = rq and not rq.semLocal and not semObjetivos(q) or false
    end
  end
  if areasProntas and rq and (texto or e.pts) then entregas[q.id] = e end
  return e
end

-- "perto", "zona" (mesma zona, mas longe) ou "fora" (outra zona ou lugar desconhecido)
local function distancia(q, m, x, y, pontos)
  local e, rq = entregaDe(q), cdb.quests[q.id]
  local function pertoDe(pt) return x and pt.x and math.sqrt((x - pt.x) ^ 2 + (y - pt.y) ^ 2) < db.questRaio end
  local zona, sub = GetRealZoneText(), GetSubZoneText()
  if e.pts then
    local aqui = false
    for _, pt in ipairs(e.pts) do
      if (m and pt.mapa == m) or pt.zona == zona then
        if m and pt.mapa == m and pertoDe(pt) then return "perto" end
        aqui = true
      end
    end
    return aqui and "zona" or "fora"
  end
  local pt = pontos[q.id] or (e.pega and rq.mapa == m and rq.x and rq) or nil
  if pt and x then return pertoDe(pt) and "perto" or "zona" end
  if e.lugar and not e.pega then
    if sub == e.lugar then return "perto" end
    return zona == e.lugar and "zona" or "fora"
  end
  if not e.pega then return "fora" end
  if sub and sub ~= "" and rq.sub == sub and rq.zona == zona then return "perto" end
  return rq.zona == zona and "zona" or "fora"
end

-- Zona e subzona da entrega, e quem recebe quando se sabe
local function ondeEntrega(q)
  local e, rq = entregaDe(q), cdb.quests[q.id]
  if e.pts then
    -- vários NPCs recebem: prefere o da zona atual, depois o da zona onde foi pega
    local alvo, zona = e.pts[1], GetRealZoneText()
    for _, pt in ipairs(e.pts) do if rq and pt.zona == rq.zona then alvo = pt; break end end
    for _, pt in ipairs(e.pts) do if pt.zona == zona then alvo = pt; break end end
    for _, id in ipairs(e.lugar and areas[e.lugar] or {}) do
      if subParaZona[id] == alvo.area then return alvo.zona, e.lugar, alvo.npc end
    end
    return alvo.zona, nil, alvo.npc
  end
  if e.pega then return rq.zona, rq.sub end
  return e.lugar
end

-- Nome do lugar de entrega: "Booty Bay" na mesma zona, "Booty Bay, Stranglethorn Vale" fora dela
local function lugar(q)
  local zona, sub = ondeEntrega(q)
  if not zona or not sub or sub == "" or sub == zona then return zona end
  if zona == GetRealZoneText() then return sub end
  return sub .. ", " .. zona
end

local function nomesDe(lista)
  local nomes = {}
  for _, q in ipairs(lista) do
    local _, _, npc = ondeEntrega(q)
    table.insert(nomes, ns.destacar(q.titulo) .. (npc and " (" .. npc .. ")" or ""))
  end
  return listar(nomes)
end

-- Nenhuma foi entregue nesse meio tempo (e, se for o caso, ele continua do lado de quem recebe)
local function aindaVale(lista, perto)
  local zona = GetRealZoneText()
  return function()
    if GetRealZoneText() ~= zona then return false end
    for _, q in ipairs(lista) do
      if not prontaDesde[q.id] or (perto and not pertoDesde[q.id]) then return false end
    end
    return true
  end
end

local function falarPerto(lista)
  if #lista == 0 or (db.modo == "alttab" and not db.atQuests) then return end
  for _, q in ipairs(lista) do
    avisadoQ[q.id] = GetTime()
    vezesPerto[q.id] = (vezesPerto[q.id] or 0) + 1
  end
  local chat = string.format(L.QUEST_NEAR, nomesDe(lista))
  if #lista == 1 then
    baba.avisar("QUEST", "quest", false, { q = ns.destacar(lista[1].titulo) }, chat, aindaVale(lista, true))
  else
    baba.avisar("QUESTS", "quest", false, { n = #lista }, chat, aindaVale(lista, true))
  end
end

local function falarLonge(lista)
  if #lista == 0 or (db.modo == "alttab" and not db.atQuests) then return end
  for _, q in ipairs(lista) do avisadoLonge[q.id] = GetTime() end
  if #lista == 1 then
    local q, l = lista[1], lugar(lista[1])
    baba.avisar("LONGE", "quest", false, { q = ns.destacar(q.titulo), l = l },
      l and string.format(L.QUEST_ZONE_ONE, 1, l, nomesDe(lista)) or nomesDe(lista), aindaVale(lista))
    return
  end
  -- várias: o lugar só entra na fala se for o mesmo pra todas
  local l = lugar(lista[1])
  for _, q in ipairs(lista) do if lugar(q) ~= l then l = nil; break end end
  if not l then
    local z = ondeEntrega(lista[1])
    for _, q in ipairs(lista) do
      if ondeEntrega(q) ~= z then z = nil; break end
    end
    l = z
  end
  baba.avisar("LONGES", "quest", false, { n = #lista, l = l },
    l and string.format(L.QUEST_ZONE_MANY, #lista, l, nomesDe(lista)) or nomesDe(lista), aindaVale(lista))
end

-- Entrega aqui do lado (a cada 2 s e ao mudar de subzona)
local function avisoPerto()
  if emCombate then avisoLugarPendente = avisoLugarPendente or "perto"; return end
  if UnitOnTaxi("player") then return end
  local m, x, y = posAtual()
  local pontos, agora, lista = nil, GetTime(), {}
  for _, q in ipairs((questsDoLog())) do
    if madura(q) then
      pontos = pontos or pontosNoMapa(m)
      local passou = agora - (avisadoQ[q.id] or -1000)
      if distancia(q, m, x, y, pontos) ~= "perto" then
        pertoDesde[q.id] = nil
        if passou > 600 then vezesPerto[q.id] = 0 end -- foi embora: numa próxima visita pode falar de novo
      else
        pertoDesde[q.id] = pertoDesde[q.id] or agora
        local esperou = db.modo ~= "alttab" or agora - pertoDesde[q.id] >= ESPERA.perto
        if esperou and (vezesPerto[q.id] or 0) < (db.modo == "alttab" and 1 or 2) and passou >= 300 then table.insert(lista, q) end
      end
    end
  end
  falarPerto(lista)
end

-- Chegou na zona: lembra das entregas daqui que ainda estão longe
local avisoZona
function avisoZona()
  if emCombate then avisoLugarPendente = "zona"; return end
  if UnitOnTaxi("player") then -- as zonas do caminho não contam, só onde ele descer
    if not baba.zonaEspera then
      baba.zonaEspera = true
      C_Timer.After(5, function() baba.zonaEspera = nil; avisoZona() end)
    end
    return
  end
  local m, x, y = posAtual()
  local pontos, agora, lista = pontosNoMapa(m), GetTime(), {}
  for _, q in ipairs((questsDoLog())) do
    if madura(q) and (avisadoLonge[q.id] or -1000) < agora - 900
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
  if ns.at then ns.at.agiu() end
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

-- Ao chegar na cidade: bolsa, reparo e trainer (níveis pares)
local function lembreteBolsaCidade()
  local l = espacosLivres()
  if l <= db.bolsaMin then
    avisarBolsa(l)
    bolsaAvisada = true
  end
end
local function lembretesCidade(nivel)
  local pior = piorDurabilidade()
  if pior and pior < db.reparoPct then
    baba.avisar("REPARO", "cidade", false, { n = math.floor(pior) }, string.format(L.CITY_REPAIR, math.floor(pior)),
      function() return IsResting() and (piorDurabilidade() or 100) < db.reparoPct end)
  end
  nivel = nivel or UnitLevel("player")
  local par = nivel - nivel % 2
  if par >= 2 and (cdb.treinou or 0) < par then
    baba.avisar("TRAINER", "cidade", false, { n = par }, string.format(L.CITY_TRAINER, par),
      function() return IsResting() and (cdb.treinou or 0) < par end)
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
  local alttab = db.modo == "alttab"

  -- Pull: parado = sem andar, sem lançar, sem canalizar e sem causar dano
  if (alttab or db.pullAtivo) and emCombate and not UnitIsDeadOrGhost("player") and not UnitOnTaxi("player") then
    if ocupado or autoAtaqueAtivo() or semControle() then ultimaAcao = agora end
    if alttab then
      if agora - ultimaAcao >= ns.at.limite() then ns.at.apanhando() end
    elseif agora - ultimaAcao >= db.pullSeg then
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
        C_Timer.After(1.5, function() if naCidade then lembreteBolsaCidade() end end)
        C_Timer.After(alttab and ESPERA.cidade or 1.5, function() if naCidade then lembretesCidade() end end)
      end
    end
  else
    naCidade = false
  end

  if not alttab then ativ.checar(agora, ocupado) end

  -- Cidade: tempo parado (não interrompe quem está fabricando nem repete outro aviso recente)
  if agora - ativ.ultimoCraft < 60 or agora - (ativ.avisou or -1000) < 30 then
    proxCidade = math.max(proxCidade, agora + 30)
  end
  if db.cidadeMin > 0 and cidade and not alttab then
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
  local noMundo = not alttab and not emCombate and not cidade and not IsInInstance()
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

  baba.soltar()

  -- Quests prontas por perto (a cada 2 s)
  tQuest = tQuest + 0.25
  if tQuest >= 2 then
    tQuest = 0
    if not emCombate then avisoPerto(); if not alttab then relembrarLonge() end end
  end

  -- Pausa
  if db.pausaMin > 0 and db.sessaoInicio and not alttab then
    db.proxPausa = db.proxPausa or (db.sessaoInicio + db.pausaMin * 60)
    if time() >= db.proxPausa and not emCombate then -- em combate, espera a luta acabar
      db.proxPausa = time() + db.pausaMin * 60
      local min = math.floor((time() - db.sessaoInicio) / 60)
      baba.avisar("PAUSA", "pausa", false, { n = min, g = "", plural = true }, string.format(L.BREAK_REMINDER, min))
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
    db.sons, db.atSeg = nil, nil -- a 1.3 tinha um som por função; a 1.4, um tempo só pra todos os chamados
    if db.versao and not db.modo then db.modo = "foco" end -- quem já usava continua no modo de sempre
    if (db.versao or 0) < 3 then db.pullSeg = 3 end
    -- v5: a mensagem padrão virou frases sorteadas; só fica a que o jogador escreveu
    if (db.versao or 0) < 5 and (db.msgPull == L.PULL_DEFAULT or db.msgPull == MSG_PULL_V3
        or db.msgPull == "HIT IT!\nSTOP STANDING STILL!") then
      db.msgPull = nil
    end
    if (db.versao or 0) < 6 and db.reparoPct == 90 then db.reparoPct = 50 end -- v6: padrão novo
    db.versao = 7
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
      local function receber()
        if emCombate then C_Timer.After(5, receber); return end
        if not db.modo then janelas.escolherModo(); return end
        if db.modo == "alttab" then ns.sug.recado(); return end
        if db.ocultarBoasVindas then abrirEditor(true) else abrirBoasVindas() end
      end
      C_Timer.After(3, receber)
    end
    emCombate = verdadeiro(UnitAffectingCombat, "player")
    baba.combate = emCombate
    atacando, autoRepetindo, movendo, castando = false, false, false, false
    atualizarPainel()
    if db.itens or not arg1 then mostrarPainel() end
    lerAreas()
    C_Timer.After(5, function() logPronto = true; sincronizarQuests() end)

  elseif e == "QUEST_ACCEPTED" then
    aceitouEm = GetTime()
    agendarSync()
  elseif e == "QUEST_LOG_UPDATE" then
    agendarSync()
  elseif e == "QUEST_TURNED_IN" or e == "QUEST_REMOVED" then
    if arg1 then -- zera tudo dela: a mesma quest pode ser pega de novo (repetíveis)
      cdb.quests[arg1], entregas[arg1], prontaDesde[arg1], pertoDesde[arg1] = nil, nil, nil, nil
      avisadoQ[arg1], avisadoLonge[arg1], vezesPerto[arg1], vezesLonge[arg1] = nil, nil, nil, nil
    end
  elseif e == "PLAYER_ENTER_COMBAT" then
    atacando = true; acao()
  elseif e == "PLAYER_LEAVE_COMBAT" then
    atacando = false; acao()
  elseif e == "START_AUTOREPEAT_SPELL" then
    autoRepetindo = true; acao()
  elseif e == "STOP_AUTOREPEAT_SPELL" then
    autoRepetindo = false; acao()
  elseif e == "ZONE_CHANGED_NEW_AREA" then
    C_Timer.After(db.modo == "alttab" and ESPERA.zona or 2, function() avisoZona(); avisoPerto() end)
  elseif e == "ZONE_CHANGED" or e == "ZONE_CHANGED_INDOORS" then
    avisoPerto()

  elseif e == "BAG_UPDATE" then
    agendarBolsa()

  elseif e == "TRAINER_SHOW" then
    if verdadeiro(IsTradeskillTrainer) then return end -- trainer de profissão não conta
    local n = UnitLevel("player")
    cdb.treinou = n - n % 2
  elseif e == "PLAYER_LEVEL_UP" then
    if naCidade and arg1 % 2 == 0 then
      C_Timer.After(db.modo == "alttab" and ESPERA.cidade or 0, function() if naCidade then lembretesCidade(arg1) end end)
    end

  elseif e == "PLAYER_REGEN_DISABLED" then
    emCombate = true
    ns.at.comecouLuta()
    baba.combate = true
    baba.pararTutorial()
    baba.limpar()
    -- devolve o teclado pro jogador lutar; o que já foi digitado fica salvo
    if editor:IsShown() then salvarObjetivo() end
    janelas.largarTeclado()
    ultimaAcao = GetTime()
    proxSom = 0
  elseif e == "PLAYER_REGEN_ENABLED" then
    emCombate = false
    baba.combate = false
    pararAlerta()
    agendarBolsa()
    if avisoLugarPendente then
      local zona = avisoLugarPendente == "zona" -- mudar só de subzona na luta não é chegar na zona
      avisoLugarPendente = false
      C_Timer.After(1, function() if zona then avisoZona() end; avisoPerto() end)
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
  print("  /nanny mode  - " .. L.MODE_FOCUS .. " / " .. L.MODE_ALT)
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
  mode = "modo",
  window = "janela", auction = "leilao", craft = "prof", queue = "fila",
}

local function ligaDesliga(v, atual)
  v = v and v:lower()
  if v == "on" then return true elseif v == "off" then return false end
  return not atual
end

janelas.testar = function()
  baba.pararTutorial()
  if db.modo == "alttab" then ns.at.exemplo(); return end
  testeAte = GetTime() + 3
  iniciarAlerta(); tocarAlarme()
  C_Timer.After(3, function() if not emCombate then pararAlerta() end end)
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
  elseif cmd == "modo" then
    resto = (resto or ""):lower():gsub("[^%a]", "")
    if resto == "pick" or resto == "escolher" then janelas.escolherModo(); return end -- a tela da primeira vez
    janelas.trocarModo((resto == "foco" or resto == "focus") and "foco" or resto:find("^alt") and "alttab"
      or (db.modo == "alttab" and "foco" or "alttab"), true)
  elseif cmd == "alttab" then
    janelas.trocarModo("alttab", true)
  elseif cmd == "foto" then
    -- print do próprio jogo depois de N segundos, pra dar tempo de abrir a tela
    if Screenshot then C_Timer.After(tonumber(resto) or 3, function() Screenshot() end) end
  elseif cmd == "demo" then
    -- mostra um aviso de exemplo (1 a 13), pra ver o visual ou tirar print
    local meta = pendentes()[1] and encurtar(pendentes()[1], 40)
    local D = {
      { "LOGIN", "entrada", true }, { "REPARO", "cidade", false, 34 }, { "TRAINER", "cidade", false, UnitLevel("player") },
      { "CIDADE", "bracos", true, 5 }, { "JANELA", "bracos", true, 2 }, { "LEILAO", "bracos", true, 5 },
      { "PROF", "bracos", true }, { "FILA", "bracos", true, 10 }, { "MUNDO", "bracos", true, 3 },
      { "QUEST", "quest", false }, { "LONGE", "quest", false }, { "BOLSA", "bolsa", false, 2 }, { "PAUSA", "pausa", false, 60 },
    }
    if tonumber(resto) == 1 then abrirEditor(true); return end -- a tela de entrada completa
    local d = D[tonumber(resto) or math.random(#D)] or D[1]
    baba.pararTutorial()
    baba.limpar()
    baba.falar(d[1], d[2], d[3], { n = d[4], g = meta, q = "Panther Mastery", l = "Booty Bay" })
  elseif cmd == "tutorial" then
    janelas.tutorial()
  elseif cmd == "planos" then
    janelas.abrirPlanos()
  elseif cmd == "config" or cmd == "" then -- /nanny sozinho abre as configurações
    janelas.abrirConfig()
  elseif cmd == "info" then
    abrirBoasVindas()
  elseif cmd == "teste" then
    janelas.testar()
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
    db.oculto = nil; atualizarPainel(); painel:Show()
  elseif cmd == "esconder" then
    db.oculto = true; painel:Hide()
  else
    ajuda()
  end
end

-- O que os outros arquivos do addon usam daqui
ns.ui = {
  baba = baba, janelas = janelas, paginas = paginas, ativ = ativ, msg = msg, verdadeiro = verdadeiro,
  botao = botao, texto = texto, arte = arte, moldura = moldura, pergaminho = pergaminho,
  COR = COR, TINTA = TINTA, TINTA_SUAVE = TINTA_SUAVE, VINHO = VINHO, AREIA = AREIA, FONTE = FONTE,
  mostrarPainel = mostrarPainel, atualizarPainel = function() atualizarPainel() end,
  abrirBoasVindas = abrirBoasVindas,
  editor = editor, campos = campos, MAX_ITENS = MAX_ITENS,
  quests = questsDoLog, ondeEntrega = ondeEntrega, lugar = lugar,
  movendo = function() return movendo end,
  emCombate = function() return emCombate end,
}
