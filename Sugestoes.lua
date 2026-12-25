-- Goblin Nanny: sugestões do que fazer ao entrar. São regras sobre os dados do personagem, em ordem:
-- quests prontas, zona com mais quests, quests começadas do nível, planos, profissão atrasada e XP descansado.
local ADDON, ns = ...
local L, ui = ns.L, ns.ui
local editor, campos, baba = ui.editor, ui.campos, ui.baba

local sug = {}
ns.sug = sug

local MOSTRA = 3
local POR_TIPO = 4 -- no máximo tantas de cada tipo
-- couraria, ferraria, herbalismo, mineração, alfaiataria, engenharia, encantamento, esfola, alquimia, joalheria; depois as secundárias
local PRIMARIAS = { 165, 164, 182, 186, 197, 202, 333, 393, 171, 755 }
local SECUNDARIAS = { 185, 129, 356 }

---------------------------------------------------------------------------
-- Cada tipo devolve uma lista de { id, t = texto que vai pra lista, m = o mesmo com o nome da quest marcado, d = detalhe }
---------------------------------------------------------------------------
local function prontas(quests)
  local zonas, ordem = {}, {}
  for _, q in ipairs(quests) do
    if q.completa then
      local z = ui.ondeEntrega(q) or ""
      if not zonas[z] then zonas[z] = {}; table.insert(ordem, z) end
      table.insert(zonas[z], q)
    end
  end
  local aqui = GetRealZoneText()
  local function peso(z) return (z == aqui and 100 or 0) + (z ~= "" and 50 or 0) + #zonas[z] end
  table.sort(ordem, function(a, b)
    local pa, pb = peso(a), peso(b)
    if pa ~= pb then return pa > pb end
    return a < b
  end)
  local r = {}
  for _, z in ipairs(ordem) do
    local l = zonas[z]
    local onde = z ~= "" and ui.lugar(l[1]) or nil
    for _, q in ipairs(l) do if onde and ui.lugar(q) ~= onde then onde = z end end
    local t, m
    if #l == 1 then
      onde = onde and " (" .. onde .. ")" or ""
      t, m = string.format(L.SUG_ONE, l[1].titulo .. onde), string.format(L.SUG_ONE, ns.destacar(l[1].titulo) .. onde)
    elseif onde then t = string.format(L.SUG_MANY, #l, onde)
    else t = string.format(L.SUG_MANYX, #l) end
    table.insert(r, { id = "e:" .. z, t = t, m = m })
  end
  return r
end

-- Quanto falta: soma dos objetivos (feito, total, fração)
local function progresso(q)
  if type(q.id) ~= "number" or not (C_QuestLog and C_QuestLog.GetQuestObjectives) then return end
  local objs = C_QuestLog.GetQuestObjectives(q.id)
  if type(objs) ~= "table" or #objs == 0 then return end
  local feito, total, fracao = 0, 0, 0
  for _, o in ipairs(objs) do
    local n = math.max(1, o.numRequired or 1)
    local f = o.finished and n or math.min(n, o.numFulfilled or 0)
    feito, total, fracao = feito + f, total + n, fracao + f / n
  end
  return feito, total, fracao / #objs
end

-- Quest do nível dele que dá pra fazer sozinho: nem cinza (não dá mais XP), nem alta demais, nem de grupo
local function doNivel(q)
  local nivel = UnitLevel("player")
  local n = q.nivel or nivel
  return not q.completa and n > nivel - math.floor(nivel / 10) - 5 and n <= nivel + 2 and (tonumber(q.grupo) or 0) <= 1
end

-- Zonas com pelo menos duas quests por fazer; a zona vem do próprio log
local function zonas(quests)
  local quantas, r = {}, {}
  local classe = UnitClass("player")
  for _, q in ipairs(quests) do
    if q.onde and q.onde ~= classe and doNivel(q) then quantas[q.onde] = (quantas[q.onde] or 0) + 1 end
  end
  local aqui = GetRealZoneText()
  for z, n in pairs(quantas) do
    if n >= 2 then table.insert(r, { id = "z:" .. z, t = string.format(L.SUG_ZONE, z), d = tostring(n), p = n + (z == aqui and 0.5 or 0) }) end
  end
  table.sort(r, function(a, b)
    if a.p ~= b.p then return a.p > b.p end
    return a.id < b.id
  end)
  return r
end

local function comecadas(quests)
  local r = {}
  for _, q in ipairs(quests) do
    if doNivel(q) then
      local feito, total, p = progresso(q)
      if p and p > 0 then
        table.insert(r, { id = "q:" .. q.id, t = string.format(L.SUG_FIN, q.titulo), m = string.format(L.SUG_FIN, ns.destacar(q.titulo)), d = feito .. "/" .. total, p = p })
      end
    end
  end
  table.sort(r, function(a, b)
    if a.p ~= b.p then return a.p > b.p end
    return a.id < b.id
  end)
  return r
end

local function planos()
  local r = {}
  for _, p in ipairs(GoblinNannyCharDB.planos or {}) do
    if not p.ok then
      -- "montaria 100g": mostra quanto ouro já tem
      local d
      local falta = tonumber(p.t:match("(%d+)%s*[gG]%f[%A]") or p.t:lower():match("(%d+)%s*gold") or p.t:lower():match("(%d+)%s*ouro"))
      if falta and falta > 0 then d = math.min(falta, math.floor(GetMoney() / 10000)) .. "/" .. falta .. "g" end
      table.insert(r, { id = "p:" .. p.t, t = p.t, d = d })
    end
  end
  return r
end

local function profissoes()
  local nivel, r = UnitLevel("player"), {}
  if nivel < 10 then return r end
  local lidas = {}
  local function ler(nome, rank, max, primaria)
    -- só as faixas do jogo clássico: 75, 150, 225 e 300
    if not nome or lidas[nome] or type(rank) ~= "number" or type(max) ~= "number" or rank < 1 or max < 75 or max > 300 or max % 75 ~= 0 then return end
    lidas[nome] = true
    if rank >= 300 then return end
    local atraso = math.min(300, nivel * 5) - rank
    if rank >= max then -- no limite: não sobe mais sem o trainer
      if nivel >= (max == 75 and 10 or max == 150 and 20 or 35) then
        table.insert(r, { id = "f:" .. nome, t = string.format(L.SUG_TRAIN, nome), d = rank .. "/" .. max, p = atraso + 50 + (primaria and 1000 or 0) })
      end
    elseif atraso >= 25 then
      local alvo = math.min(max, (math.floor(rank / 25) + 1) * 25)
      table.insert(r, { id = "f:" .. nome, t = string.format(L.SUG_PROF, nome, alvo), d = tostring(rank), p = atraso + (primaria and 1000 or 0) })
    end
  end
  if C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID then
    for i, ids in ipairs({ PRIMARIAS, SECUNDARIAS }) do
      for _, id in ipairs(ids) do
        local ok, s = pcall(C_SkillInfo.GetSkillLineInfoByID, id)
        if ok and type(s) == "table" then ler(s.name, s.rank, s.maxRank, i == 1) end
      end
    end
  end
  if GetProfessions and GetProfessionInfo then
    local ps = { GetProfessions() }
    for i = 1, 6 do
      if ps[i] and i ~= 3 then
        local nome, _, rank, max = GetProfessionInfo(ps[i])
        ler(nome, rank, max, i <= 2)
      end
    end
  end
  table.sort(r, function(a, b)
    if a.p ~= b.p then return a.p > b.p end
    return a.id < b.id
  end)
  return r
end

local function descansado()
  local max, extra = UnitXPMax("player") or 0, GetXPExhaustion() or 0
  local topo = GetMaxPlayerLevel and GetMaxPlayerLevel() or 0
  if max <= 0 or extra / max < 0.5 or (topo > 0 and UnitLevel("player") >= topo) then return {} end
  return { { id = "x", t = L.SUG_REST, d = "+" .. math.floor(extra / max * 100) .. "%" } }
end

-- Todas, em rodadas: a melhor de cada tipo, depois a segunda de cada tipo...
local function montar()
  local cdb, db = GoblinNannyCharDB, GoblinNannyDB
  -- o que foi sugerido na sessão passada vai pro fim do seu tipo
  if cdb.sugSessao ~= db.sessaoInicio then
    cdb.sugSessao, cdb.sugAntes, cdb.sugAgora = db.sessaoInicio, cdb.sugAgora or {}, {}
  end
  local antes = cdb.sugAntes or {}
  local okQ, quests = pcall(ui.quests)
  if not okQ then quests = {} end
  local tipos, rodadas = {}, 0
  for _, fn in ipairs({ prontas, zonas, comecadas, planos, profissoes, descansado }) do
    local ok, l = pcall(fn, quests) -- um dado que o cliente não libere não derruba as outras
    local novas, velhas = {}, {}
    for _, s in ipairs(ok and l or {}) do table.insert(antes[s.id] and velhas or novas, s) end
    for _, s in ipairs(velhas) do table.insert(novas, s) end
    table.insert(tipos, novas)
    rodadas = math.max(rodadas, math.min(POR_TIPO, #novas))
  end
  local r = {}
  for i = 1, rodadas do
    for _, l in ipairs(tipos) do if l[i] then table.insert(r, l[i]) end end
  end
  return r
end

---------------------------------------------------------------------------
-- As sugestões embaixo dos campos, na janela dos objetivos
---------------------------------------------------------------------------
local ALTURA = editor:GetHeight()
local todas, de = {}, 0

local titulo = ui.texto(editor, 14, ui.VINHO)
titulo:SetPoint("TOPLEFT", 26, -277)
titulo:SetText(L.SUG_TITLE)

local function texto(c) return strtrim(c:GetText() or "") end
local function campoCom(t)
  for _, c in ipairs(campos) do if texto(c) == t then return c end end
end

local linhas, dadas = {}, {} -- botões e a sugestão que cada um mostra
local function pintar()
  for i, b in ipairs(linhas) do
    if dadas[i] then
      local dentro = campoCom(dadas[i].t) and true or false
      b.mais:SetShown(not dentro)
      b.visto:SetShown(dentro)
      b.txt:SetTextColor(unpack(dentro and ui.TINTA_SUAVE or ui.TINTA))
      local s = dadas[i]
      b.txt:SetText((dentro and s.t or ns.pintar(s.m or s.t, ns.COR_QUEST)) .. (s.d and "  |cff7a5a36" .. s.d .. "|r" or "")) -- na lista, tudo apagado
    end
  end
end

for i = 1, MOSTRA do
  local b = ui.botao(editor, 432, 28, "", "papel", function()
    local s = dadas[i]
    if not s then return end
    local c = campoCom(s.t)
    if c then c:SetText(""); pintar(); return end -- clicar de novo tira
    for _, v in ipairs(campos) do
      if texto(v) == "" then
        v:SetText(s.t)
        v:SetCursorPosition(0)
        pintar()
        return
      end
    end
    ui.msg(L.PLANS_FULL)
  end)
  b:SetPoint("TOPLEFT", 24, -300 - (i - 1) * 32)
  b.txt:SetFont(ui.FONTE, 13, "")
  b.txt:ClearAllPoints()
  b.txt:SetPoint("LEFT", 30, 0)
  b.txt:SetWidth(392)
  b.txt:SetJustifyH("LEFT")
  if b.txt.SetWordWrap then b.txt:SetWordWrap(false) end
  b.mais = ui.texto(b, 18, ui.VINHO)
  b.mais:SetPoint("LEFT", 12, 0)
  b.mais:SetText("+")
  b.visto = ui.arte(b, "visto", 20, 20)
  b.visto:SetPoint("LEFT", 7, 1)
  b.visto:SetVertexColor(0.18, 0.48, 0.20)
  linhas[i] = b
end

local function mostrar()
  local n = 0
  for i, b in ipairs(linhas) do
    local s = todas[de + i]
    dadas[i] = s
    b:SetShown(s ~= nil)
    if s then
      n = i
      GoblinNannyCharDB.sugAgora[s.id] = true
    end
  end
  pintar()
  return n
end

local outras = ui.botao(editor, 90, 24, L.SUG_MORE, "chip", function()
  de = de + MOSTRA
  if de >= #todas then de = 0 end
  mostrar()
end)
outras:SetPoint("TOPRIGHT", -24, -272)
outras:SetWidth(math.max(70, math.ceil(outras.txt:GetStringWidth() or 0) + 24))

local function abrir()
  local temMais = #todas > 0
  titulo:SetShown(temMais)
  outras:SetShown(#todas > MOSTRA)
  local n = mostrar()
  editor:SetHeight(temMais and 374 + n * 32 or ALTURA)
  return temMais
end

function sug.esconder()
  todas, de = {}, 0
  abrir()
end

for _, c in ipairs(campos) do c:SetScript("OnTextChanged", pintar) end

-- Tira o que já está escrito na lista
local function levantar()
  local r = {}
  for _, s in ipairs(montar()) do if not campoCom(s.t) then table.insert(r, s) end end
  return r
end

-- Chamada ao abrir a janela; devolve se há o que sugerir. Desligadas, só aparecem ao abrir a lista na mão
function sug.preparar(entrada)
  todas, de = {}, 0
  if not entrada or GoblinNannyDB.sugOn then todas = levantar() end
  return abrir()
end

-- Modo Alt+Tab não abre a lista ao entrar: ela sugere num balão pequeno, e clicar nele abre a lista
function sug.recado()
  if not GoblinNannyDB.sugOn or baba.combate then return end
  if ns.at.noVoo() then C_Timer.After(10, sug.recado); return end -- entrou no jogo voando
  for _, c in ipairs(campos) do c:SetText("") end
  todas, de = levantar(), 0
  if #todas == 0 then return end
  local t = { ns.FALAS.SUGERE[math.random(2)] }
  for i = 1, math.min(MOSTRA, #todas) do
    table.insert(t, "- " .. (todas[i].m or todas[i].t))
    GoblinNannyCharDB.sugAgora[todas[i].id] = true
  end
  baba.recado({ fala = table.concat(t, "\n"), pose = "juntas", dur = 20, aoClicar = ui.janelas.abrirLista })
end

if FOCO_I18N_TEST then
  sug.montar, sug.linhas, sug.outras = montar, linhas, outras
  sug.todas = function() return todas end
end
