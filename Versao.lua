-- Goblin Nanny: avisa no chat quando existe versão mais nova.
-- Addon não acessa a internet: quem usa a Goblin Nanny na guilda ou no grupo conta a sua versão, e a gente compara.
local ADDON, ns = ...
local L, msg = ns.L, ns.ui.msg

local PREFIXO = "GoblinNanny"
local ESPERA = 60 -- no máximo um envio por canal a cada tantos segundos

local ler = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
local bruta = ler and ler(ADDON, "Version") or ""

-- "v1.4.0" -> 1004000, "1.4.0"
local function numero(t)
  local a, b, c = tostring(t):match("^v?(%d%d?)%.(%d%d?)%.?(%d?%d?)$")
  if not a then return end
  c = tonumber(c) or 0
  return a * 1000000 + b * 1000 + c, string.format("%d.%d.%d", a, b, c)
end

local minha, meuNome = numero(bruta)
-- versão de teste ("1.4.0-beta"): recebe avisos, mas não anuncia o que ainda não saiu
local publica = minha ~= nil
if not minha then minha, meuNome = numero(bruta:match("^v?[%d%.]+") or "") end
if not minha then return end

local avisou = false
local function conferir()
  local nova, nome = numero(GoblinNannyDB.versaoNova or "")
  if not nova or nova <= minha then GoblinNannyDB.versaoNova = nil; return end
  if avisou then return end
  avisou = true
  msg(string.format(L.NEW_VERSION, nome, meuNome))
end

local enviou = {}
local function enviar(canal)
  if not publica or GetTime() - (enviou[canal] or -1000) < ESPERA then return end
  enviou[canal] = GetTime()
  pcall(C_ChatInfo.SendAddonMessage, PREFIXO, meuNome, canal)
end
local function canalDoGrupo()
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  return IsInRaid() and "RAID" or IsInGroup() and "PARTY" or nil
end

local function recebeu(texto, canal)
  local v, nome = numero(texto)
  if not v then return end
  if v > minha then
    -- número absurdo é brincadeira de alguém
    if v >= minha + 2000000 then return end
    if v > (numero(GoblinNannyDB.versaoNova or "") or 0) then GoblinNannyDB.versaoNova = nome end
    C_Timer.After(2, conferir)
  elseif v < minha and (canal == "GUILD" or canal == canalDoGrupo()) then
    C_Timer.After(1 + math.random() * 4, function() enviar(canal) end) -- conta pra quem está atrasado
  elseif v == minha then
    enviou[canal] = GetTime() -- alguém já contou esta versão
  end
end

local grupo = 0
local ev = CreateFrame("Frame")
if not (C_ChatInfo and C_ChatInfo.SendAddonMessage and C_ChatInfo.RegisterAddonMessagePrefix) then return end
pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIXO)
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "CHAT_MSG_ADDON" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function(_, e, a, texto, canal)
  if e == "CHAT_MSG_ADDON" then
    -- o cliente pode esconder a mensagem (masmorra, luta): aí não dá pra ler
    pcall(function() if a == PREFIXO then recebeu(texto, canal) end end)
  elseif e == "PLAYER_ENTERING_WORLD" then
    if a then -- só ao entrar no jogo ou recarregar
      C_Timer.After(8, function()
        conferir()
        if IsInGuild() then enviar("GUILD") end
      end)
    end
  else
    local n = GetNumGroupMembers() or 0
    local canalG = n > grupo and canalDoGrupo()
    grupo = n
    if canalG then C_Timer.After(2, function() enviar(canalG) end) end
  end
end)
