local ADDON, ns = ...
local type, pairs, ipairs, tonumber, tostring, pcall, math, string, table =
    type, pairs, ipairs, tonumber, tostring, pcall, math, string, table

local ChatInputBar = ns.ChatInputBar or {}
ns.ChatInputBar = ChatInputBar

local L = setmetatable({}, { __index = function(_, k) return ns.L[k] end })

local CYCLE_LANGS = {
    { chip = "EN", target = "en",   locale = "enUS", name = "English" },
    { chip = "JA", target = "ja",   locale = "jaJP", name = "日本語" },
    { chip = "ZH", target = "zhCN", locale = "zhCN", name = "简体中文" },
    { chip = "TW", target = "zhTW", locale = "zhTW", name = "繁體中文" },
    { chip = "RU", target = "ru",   locale = "ruRU", name = "Русский" },
    { chip = "DE", target = "de",   locale = "deDE", name = "Deutsch" },
    { chip = "FR", target = "fr",   locale = "frFR", name = "Français" },
    { chip = "ES", target = "es",   locale = "esES", name = "Español" },
    { chip = "KO", target = "ko",   locale = "koKR", name = "한국어" },
}

local LOCALE_TO_TARGET = {
    ko = "ko", kr = "ko", kokr = "ko",
    en = "en", enus = "en", engb = "en",
    ja = "ja", jp = "ja", jajp = "ja",
    zh = "zhCN", cn = "zhCN", zhcn = "zhCN",
    tw = "zhTW", zhtw = "zhTW",
    ru = "ru", ruru = "ru",
    de = "de", dede = "de",
    fr = "fr", frfr = "fr",
    es = "es", eses = "es", esmx = "es",
}

local TARGET_TO_INDEX = {}
for i, item in ipairs(CYCLE_LANGS) do
    TARGET_TO_INDEX[item.target] = i
    TARGET_TO_INDEX[item.chip:lower()] = i
    if item.locale then TARGET_TO_INDEX[item.locale:lower()] = i end
end
TARGET_TO_INDEX.zh = TARGET_TO_INDEX.zhCN

function ChatInputBar.NormalizeTargetCode(code)
    if type(code) ~= "string" then return nil end
    if issecretvalue and issecretvalue(code) then return nil end
    local key = code:gsub("^%s+", ""):gsub("%s+$", ""):lower()
    return LOCALE_TO_TARGET[key] or nil
end

local PHRASE_CATEGORIES = {
    { key = "lfg",     labelKey = "phraseCatLfg",     fallback = "LFG & Layer" },
    { key = "dungeon", labelKey = "phraseCatDungeon", fallback = "Dungeon" },
    { key = "trade",   labelKey = "phraseCatTrade",   fallback = "Trade" },
    { key = "raid",    labelKey = "phraseCatRaid",    fallback = "Raid" },
}

local QUICK_PHRASES = {
    lfg = {
        {
            id = "need_tank_heal",
            ko = "탱/힐 구해요",
            en = "Need Tank/Healer",
            ja = "タンク/ヒーラー募集しています",
            zhCN = "求坦/奶",
            zhTW = "求坦/補",
            ru = "Ищу танка/хила",
            de = "Suche Tank/Heiler",
            fr = "Cherche Tank/Soigneur",
            es = "Busco Tanque/Sanador",
        },
        {
            id = "dps_lfg",
            ko = "딜러 지원합니다",
            en = "DPS LFG, can join!",
            ja = "DPS希望です、参加できます！",
            zhCN = "输出申请入队！",
            zhTW = "輸出申請入隊！",
            ru = "ДД ищу группу, готов идти!",
            de = "DD sucht Gruppe, bin dabei!",
            fr = "DPS dispo pour rejoindre !",
            es = "DPS disponible, ¡me apunto!",
        },
        {
            id = "inv_please",
            ko = "초대 부탁드립니다",
            en = "Invite please!",
            ja = "招待お願いします！",
            zhCN = "求组，请邀请！",
            zhTW = "求組，請邀請！",
            ru = "Пригласите, пожалуйста!",
            de = "Bitte einladen!",
            fr = "Invitation s'il vous plaît !",
            es = "¡Invítame por favor!",
        },
        {
            id = "layer_swap",
            ko = "위상 변경 초대 부탁드립니다",
            en = "Layer swap please?",
            ja = "レイヤー変更の招待お願いします",
            zhCN = "求换位面，请组一下谢谢！",
            zhTW = "求換位面，請組一下謝謝！",
            ru = "Можно приглашение на смену слоя?",
            de = "Bitte Einladung für Layer-Wechsel?",
            fr = "Invitation pour changer de layer s'il vous plaît ?",
            es = "¿Invitación para cambiar de capa por favor?",
        },
        {
            id = "quest_party",
            ko = "퀘스트 같이 하실 분?",
            en = "Anyone for this quest?",
            ja = "このクエスト一緒に行きませんか？",
            zhCN = "有人一起做这个任务吗？",
            zhTW = "有人一起解這個任務嗎？",
            ru = "Кто-нибудь на этот квест?",
            de = "Jemand für diese Quest?",
            fr = "Quelqu'un pour cette quête ?",
            es = "¿Alguien para esta misión?",
        },
    },
    dungeon = {
        {
            id = "wait_mana",
            ko = "마나 좀 채울게요",
            en = "Wait mana, drinking",
            ja = "マナ回復します、少々お待ちください",
            zhCN = "回下蓝，请稍等",
            zhTW = "回下法力，請稍等",
            ru = "Нет маны, пью, подождите",
            de = "Warte kurz, trinke Mana",
            fr = "Attendez, je bois pour la mana",
            es = "Espera maná, bebiendo",
        },
        {
            id = "pulling",
            ko = "풀링합니다!",
            en = "Pulling!",
            ja = "プルします！",
            zhCN = "开怪了！",
            zhTW = "開怪了！",
            ru = "Пуллю!",
            de = "Ich pulle!",
            fr = "Je pull !",
            es = "¡Puleando!",
        },
        {
            id = "ready_q",
            ko = "준비되셨나요?",
            en = "Ready?",
            ja = "準備はいいですか？",
            zhCN = "准备好了吗？",
            zhTW = "準備好了嗎？",
            ru = "Готовы?",
            de = "Bereit?",
            fr = "Prêts ?",
            es = "¿Listos?",
        },
        {
            id = "res_please",
            ko = "부활 부탁드립니다",
            en = "Res please!",
            ja = "蘇生お願いします！",
            zhCN = "请复活一下，谢谢！",
            zhTW = "請復活一下，謝謝！",
            ru = "Воскресите, пожалуйста!",
            de = "Bitte wiederbeleben!",
            fr = "Résurrection s'il vous plaît !",
            es = "¡Resurrección por favor!",
        },
        {
            id = "thanks_group",
            ko = "수고하셨습니다! 감사합니다!",
            en = "Thanks for group!",
            ja = "お疲れ様でした！ありがとう！",
            zhCN = "辛苦了，谢谢大家！",
            zhTW = "辛苦了，謝謝大家！",
            ru = "Спасибо за группу, удачи!",
            de = "Danke für die Gruppe, gg!",
            fr = "Merci pour le groupe, gg !",
            es = "¡Gracias por el grupo, gg!",
        },
    },
    trade = {
        {
            id = "wtb",
            ko = "구매합니다 (귓속말 주세요)",
            en = "WTB, whisper me price",
            ja = "買います、値段ささやきください",
            zhCN = "收，请密语报价",
            zhTW = "收，請密語報價",
            ru = "Куплю, напишите цену в шёпот",
            de = "Kaufe, bitte Preis flüstern",
            fr = "J'achète, chuchotez le prix",
            es = "Compro, susurra precio",
        },
        {
            id = "wts",
            ko = "판매합니다 (귓속말 주세요)",
            en = "WTS, whisper me",
            ja = "売ります、ささやきください",
            zhCN = "出售，有意请密",
            zhTW = "出售，有意請密",
            ru = "Продам, пишите в шёпот",
            de = "Verkaufe, bitte flüstern",
            fr = "À vendre, chuchotez-moi",
            es = "Vendo, susúrrame",
        },
        {
            id = "how_much",
            ko = "얼마인가요?",
            en = "How much?",
            ja = "いくらですか？",
            zhCN = "请问多少钱？",
            zhTW = "請問多少錢？",
            ru = "Сколько стоит?",
            de = "Wie viel kostet das?",
            fr = "C'est combien ?",
            es = "¿Cuánto cuesta?",
        },
        {
            id = "trade_please",
            ko = "거래 부탁드립니다",
            en = "Trade please, thank you!",
            ja = "取引お願いします、ありがとう！",
            zhCN = "请交易，谢谢！",
            zhTW = "請交易，謝謝！",
            ru = "Обмен пожалуйста, спасибо!",
            de = "Handel bitte, danke!",
            fr = "Échange s'il vous plaît, merci !",
            es = "Comercio por favor, ¡gracias!",
        },
        {
            id = "portal_water",
            ko = "차원문/물빵 부탁드립니다",
            en = "Portal / food & water please",
            ja = "ポータル/水パンお願いします",
            zhCN = "求开门/做点水面包，谢谢",
            zhTW = "求開門/做點水麵包，謝謝",
            ru = "Портал / еду и воду, пожалуйста",
            de = "Portal / Essen & Wasser bitte",
            fr = "Portail / eau et nourriture s'il vous plaît",
            es = "Portal / agua y comida por favor",
        },
    },
    raid = {
        {
            id = "raid_ready_q",
            ko = "준비되셨나요?",
            en = "Ready?",
            ja = "準備はいいですか？",
            zhCN = "准备好了吗？",
            zhTW = "準備好了嗎？",
            ru = "Все готовы?",
            de = "Alle bereit?",
            fr = "Tout le monde est prêt ?",
            es = "¿Todos listos?",
        },
        {
            id = "raid_ready",
            ko = "준비 완료!",
            en = "Ready!",
            ja = "準備完了！",
            zhCN = "准备好了！",
            zhTW = "準備好了！",
            ru = "Готов!",
            de = "Bereit!",
            fr = "Prêt !",
            es = "¡Listo!",
        },
        {
            id = "summon_123",
            ko = "소환 부탁드립니다 (123)",
            en = "123 summon please!",
            ja = "召喚お願いします！",
            zhCN = "123求拉！",
            zhTW = "123求拉！",
            ru = "Призовите, пожалуйста (123)!",
            de = "Bitte beschwören (123)!",
            fr = "TP s'il vous plaît (123) !",
            es = "¡Invocación por favor (123)!",
        },
        {
            id = "buffs_please",
            ko = "버프 부탁드립니다",
            en = "Buffs please!",
            ja = "バフお願いします！",
            zhCN = "求加buff，谢谢！",
            zhTW = "求加Buff，謝謝！",
            ru = "Бафы, пожалуйста!",
            de = "Buffs bitte!",
            fr = "Buffs s'il vous plaît !",
            es = "¡Beneficios por favor!",
        },
        {
            id = "hold_on",
            ko = "잠시 대기해 주세요",
            en = "Hold on a sec, wait please",
            ja = "少し待ってください",
            zhCN = "请稍等一下",
            zhTW = "請稍等一下",
            ru = "Подождите секунду, пожалуйста",
            de = "Bitte kurz warten",
            fr = "Attendez un instant s'il vous plaît",
            es = "Espera un segundo por favor",
        },
    },
}

ChatInputBar.CYCLE_LANGS = CYCLE_LANGS
ChatInputBar.PHRASE_CATEGORIES = PHRASE_CATEGORIES
ChatInputBar.QUICK_PHRASES = QUICK_PHRASES

local pill, drawer
local activeEditBox
local activeCategory = "lfg"
local hookedBoxes = setmetatable({}, { __mode = "k" })
local lastRawInput, lastTargetCode, lastResult

local function isEnabled()
    return not (ns.db and ns.db.chat and ns.db.chat.inputBar == false)
end

local function resolveUiTarget()
    return (ns.ResolveTargetLanguageCode and ns.ResolveTargetLanguageCode()) or "en"
end

local function trimStr(s)
    if type(s) ~= "string" then return "" end
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function safeEditText(editBox)
    if not editBox or type(editBox.GetText) ~= "function" then return nil end
    local ok, txt = pcall(editBox.GetText, editBox)
    if not ok then return nil end
    if ns.SafeString then
        return ns.SafeString(txt) and txt or nil
    end
    if type(txt) ~= "string" or (issecretvalue and issecretvalue(txt)) then return nil end
    return txt
end

local function getTargetEntry()
    local saved = ns.db and ns.db.chat and ns.db.chat.inputBarLang
    local idx = saved and (TARGET_TO_INDEX[saved] or (type(saved) == "string" and TARGET_TO_INDEX[saved:lower()])) or nil
    if not idx then
        idx = (ns.CLIENT_TARGET == "en") and TARGET_TO_INDEX.ko or TARGET_TO_INDEX.en
    end
    return CYCLE_LANGS[idx] or CYCLE_LANGS[1], idx or 1
end

function ChatInputBar.ResolvePhrase(itemOrText, targetLang)
    local normTarget = ChatInputBar.NormalizeTargetCode(targetLang)
    if not normTarget then
        local entry = getTargetEntry()
        normTarget = entry and entry.target or "en"
    end
    if type(itemOrText) == "string" then
        local trimmed = trimStr(itemOrText)
        if trimmed == "" then return nil, normTarget end
        if type(ns.TranslateOutgoing) == "function" then
            local ok, out = pcall(ns.TranslateOutgoing, trimmed, normTarget)
            if ok and type(out) == "string" and out ~= "" then
                return out, normTarget
            end
        end
        return trimmed, normTarget
    end
    if type(itemOrText) == "table" then
        local direct = itemOrText[normTarget]
        if type(direct) == "string" and direct ~= "" and not itemOrText.useEngine then
            return direct, normTarget
        end
        local src = itemOrText.en or itemOrText.ko
        if type(src) == "string" and src ~= "" and type(ns.TranslateOutgoing) == "function" then
            local ok, out = pcall(ns.TranslateOutgoing, src, normTarget)
            if ok and type(out) == "string" and out ~= "" then
                return out, normTarget
            end
        end
        return direct or itemOrText.en or itemOrText.ko or "", normTarget
    end
    return nil, normTarget
end

local function setTargetIndex(idx)
    local n = #CYCLE_LANGS
    idx = ((idx - 1) % n) + 1
    local entry = CYCLE_LANGS[idx]
    if ns.db and ns.db.chat then
        ns.db.chat.inputBarLang = entry.target
    end
    lastRawInput, lastTargetCode, lastResult = nil, nil, nil
    return entry
end

local function clampUtf8(text, limit)
    limit = limit or 255
    if #text <= limit then return text end
    local cut = limit
    while cut > 1 do
        local b = string.byte(text, cut + 1)
        if b and b >= 128 and b < 192 then
            cut = cut - 1
        else
            break
        end
    end
    local res = text:sub(1, cut)
    res = res:gsub("|c%x*$", ""):gsub("|$", "")
    return trimStr(res)
end

local function translatePreservingLinks(text, targetCode)
    local links = {}
    local masked = text:gsub("(|c%x%x%x%x%x%x%x%x|H.-|h.-|h|r)", function(lnk)
        links[#links + 1] = lnk
        return "BZLNK" .. #links .. "X"
    end)
    masked = masked:gsub("(|H.-|h.-|h)", function(lnk)
        links[#links + 1] = lnk
        return "BZLNK" .. #links .. "X"
    end)
    local out = ns.TranslateOutgoing and ns.TranslateOutgoing(masked, targetCode) or nil
    if not out or out == "" then return nil end
    if #links > 0 then
        out = out:gsub("BZLNK(%d+)X", function(idx)
            return links[tonumber(idx)] or ""
        end)
        out = out:gsub("bzlnk(%d+)x", function(idx)
            return links[tonumber(idx)] or ""
        end)
    end
    return clampUtf8(trimStr(out), 255)
end

local function isFastSameLanguage(text, targetCode)
    local hasNonAscii = text:find("[\128-\255]") ~= nil
    if not hasNonAscii then
        return targetCode == "en"
    end
    if targetCode == "ko" then
        local hasHangul = text:find("\234[\176-\191]") or text:find("\235") or text:find("\236") or text:find("\237[\128-\158]")
        if hasHangul and not text:find("%a") and not text:find("[\228-\233]") and not text:find("\227[\129-\131]") and not text:find("[\208\209]") then
            return true
        end
    elseif targetCode == "ru" then
        if (text:find("\208") or text:find("\209")) and not text:find("%a") and not text:find("[\227-\237]") then
            return true
        end
    elseif targetCode == "ja" then
        if text:find("\227[\129-\131]") and not text:find("%a") and not text:find("[\234-\237]") then
            return true
        end
    elseif targetCode == "zhCN" or targetCode == "zhTW" then
        if text:find("[\228-\233][\128-\191][\128-\191]") and not text:find("%a") and not text:find("\227[\129-\131]") and not text:find("[\234-\237]") then
            return true
        end
    end
    return false
end

function ChatInputBar.ComputePreview(rawText, targetCode)
    if type(rawText) ~= "string" then return nil, "empty" end
    local trimmed = trimStr(rawText)
    if trimmed == "" then return nil, "empty" end
    if trimmed:sub(1, 1) == "/" then return nil, "slash" end
    if #trimmed > 255 then trimmed = clampUtf8(trimmed, 255) end
    local entry = getTargetEntry()
    targetCode = targetCode or entry.target
    if isFastSameLanguage(trimmed, targetCode) then
        return nil, "same"
    end
    if trimmed == lastRawInput and targetCode == lastTargetCode then
        return lastResult, lastResult and "ok" or "none"
    end
    local ok, out = pcall(translatePreservingLinks, trimmed, targetCode)
    lastRawInput = trimmed
    lastTargetCode = targetCode
    lastResult = (ok and type(out) == "string" and out ~= "" and out ~= trimmed) and out or nil
    return lastResult, lastResult and "ok" or "none"
end

local function styleMiniButton(btn, tone)
    if btn.SetBackdrop then
        ns.UIKit:ApplyBackdrop(btn, 1, 1)
        btn:SetBackdropColor(0.114, 0.157, 0.192, 0.96)
        btn:SetBackdropBorderColor(0.204, 0.298, 0.357, 1.00)
    end
    if ns.Skin and ns.Skin.Button then
        ns.Skin.Button(btn, tone or "steel")
    end
end

local function restoreFocus(editBox)
    if editBox and editBox.IsShown and editBox:IsShown() and editBox.SetFocus then
        pcall(editBox.SetFocus, editBox)
    end
end

local function getBarAlpha()
    local a = ns.db and ns.db.chat and tonumber(ns.db.chat.inputBarAlpha)
    if not a or a ~= a then return 0.95 end
    if a < 0.30 then return 0.30 elseif a > 1.00 then return 1.00 end
    return a
end

local function applyBackdropOpacity(frame)
    if not frame then return end
    local a = getBarAlpha()
    frame:SetAlpha(1)
    if frame.__bzSkinWindow and ns.Skin and ns.Skin.WindowAlpha then
        ns.Skin.WindowAlpha(frame, a)
    elseif frame.__bzSkinCard and frame.__bzSkinCard.SetAlpha then
        frame.__bzSkinCard:SetAlpha(a)
    elseif frame.SetBackdropColor then
        frame:SetBackdropColor(0.071, 0.094, 0.122, a)
    end
end

function ChatInputBar.ApplyOpacity()
    applyBackdropOpacity(pill)
    applyBackdropOpacity(drawer)
end

local function refreshDrawer()
    if not drawer then return end
    applyBackdropOpacity(drawer)
    local entry = getTargetEntry()
    local uiLang = resolveUiTarget()
    local target = entry.target
    drawer.header:SetText((L.phraseHeader or "Quick Phrases · %s (%s)"):format(entry.chip, entry.name))
    if drawer.langChip and drawer.langChip.label then
        drawer.langChip.label:SetText(entry.chip)
    end

    for _, tabBtn in ipairs(drawer.tabs) do
        local isSel = tabBtn.catKey == activeCategory
        tabBtn.label:SetText((tabBtn.labelKey and L[tabBtn.labelKey]) or tabBtn.fallback or tabBtn.catKey)
        if ns.Skin and ns.Skin.Select then
            ns.Skin.Select(tabBtn, isSel)
        end
        if isSel then
            tabBtn.label:SetTextColor(0.478, 0.855, 0.831)
        else
            tabBtn.label:SetTextColor(0.75, 0.81, 0.85)
        end
    end

    local phrases = QUICK_PHRASES[activeCategory] or {}
    for i, row in ipairs(drawer.rows) do
        local item = phrases[i]
        if item then
            local dstText = ChatInputBar.ResolvePhrase(item, target) or ""
            local srcLabel = item[uiLang] or item.en or item.ko or ""
            row.phraseText = dstText
            row.srcLabel = srcLabel
            row.leftLabel:SetText(srcLabel or "")
            row.rightLabel:SetText(dstText)
            row:Show()
        else
            row.phraseText = nil
            row.srcLabel = nil
            row:Hide()
        end
    end
end

local function insertPhraseIntoEditBox(phrase)
    if type(phrase) == "table" then
        phrase = ChatInputBar.ResolvePhrase(phrase)
    end
    if type(phrase) ~= "string" or phrase == "" then return false end
    local editBox = activeEditBox
        or (type(ChatEdit_GetActiveWindow) == "function" and ChatEdit_GetActiveWindow())
        or (ChatFrameUtil and type(ChatFrameUtil.GetActiveWindow) == "function" and ChatFrameUtil.GetActiveWindow())
    if not editBox or not (editBox.IsShown and editBox:IsShown()) then
        if ns.GamePad and ns.GamePad.IsActive and ns.GamePad.IsActive() then
            if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
                DEFAULT_CHAT_FRAME:AddMessage("|cff7ADAD4[BayzUI - Translator]|r " .. phrase)
            end
            if drawer then drawer:Hide() end
            return true
        end
        if type(ChatFrame_OpenChat) == "function" then
            pcall(ChatFrame_OpenChat, clampUtf8(phrase, 255))
            if drawer then drawer:Hide() end
            return true
        elseif ChatFrameUtil and type(ChatFrameUtil.OpenChat) == "function" then
            pcall(ChatFrameUtil.OpenChat, clampUtf8(phrase, 255))
            if drawer then drawer:Hide() end
            return true
        end
        editBox = _G.ChatFrame1EditBox
    end
    if not editBox then return false end
    local cur = safeEditText(editBox) or ""
    if cur == "" then
        pcall(editBox.SetText, editBox, clampUtf8(phrase, 255))
        if editBox.SetCursorPosition then pcall(editBox.SetCursorPosition, editBox, #phrase) end
    else
        local sep = (cur:sub(-1) == " ") and "" or " "
        local combined = clampUtf8(cur .. sep .. phrase, 255)
        pcall(editBox.SetText, editBox, combined)
        if editBox.SetCursorPosition then pcall(editBox.SetCursorPosition, editBox, #combined) end
    end
    restoreFocus(editBox)
    if drawer then drawer:Hide() end
    ChatInputBar.UpdatePreview(editBox)
    return true
end
ChatInputBar.InsertPhrase = insertPhraseIntoEditBox

local function ensureDrawer()
    if drawer then return drawer end
    local f = CreateFrame("Frame", "BayzUITranslatorPhraseDrawer", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(456, 186)
    f:SetFrameStrata("DIALOG")
    f:SetFrameLevel(140)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    ns.UIKit:ApplyBackdrop(f, 1, 1)
    f:SetBackdropColor(0.071, 0.094, 0.122, 0.97)
    f:SetBackdropBorderColor(0.478, 0.855, 0.831, 0.95)
    if ns.Skin and ns.Skin.Window then
        ns.Skin.Window(f)
    elseif ns.Skin and ns.Skin.Card then
        ns.Skin.Card(f)
    end
    applyBackdropOpacity(f)

    if type(UISpecialFrames) == "table" then
        local found = false
        for i = 1, #UISpecialFrames do
            if UISpecialFrames[i] == "BayzUITranslatorPhraseDrawer" then found = true; break end
        end
        if not found then UISpecialFrames[#UISpecialFrames + 1] = "BayzUITranslatorPhraseDrawer" end
    end

    local headerBand = f:CreateTexture(nil, "BACKGROUND")
    headerBand:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    headerBand:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
    headerBand:SetHeight(26)
    headerBand:SetColorTexture(0.090, 0.129, 0.165, 0.98)

    local headerLine = f:CreateTexture(nil, "BORDER")
    headerLine:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -27)
    headerLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -27)
    headerLine:SetHeight(2)
    headerLine:SetColorTexture(0.478, 0.855, 0.831, 0.85)

    f.header = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.header:SetPoint("TOPLEFT", 10, -8)
    f.header:SetTextColor(0.478, 0.855, 0.831)
    f.title = f.header
    if ns.Skin and ns.Skin.Header then ns.Skin.Header(f, headerLine, headerBand) end

    local look = rawget(_G, "BayzUILook")

    local closeBtn = CreateFrame("Button", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    closeBtn:SetSize(18, 18)
    closeBtn:SetPoint("TOPRIGHT", -5, -5)
    closeBtn.label = closeBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    closeBtn.label:SetPoint("CENTER")
    closeBtn.label:SetText("X")
    closeBtn.label:SetTextColor(1, 1, 1)
    styleMiniButton(closeBtn, "red")
    if look and look.ControlIcon then look.ControlIcon(closeBtn, "close", 10, closeBtn.label, true) end
    closeBtn:SetScript("OnClick", function()
        f:Hide()
        restoreFocus(activeEditBox)
    end)

    local langChip = CreateFrame("Button", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    langChip:SetSize(40, 18)
    langChip:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
    langChip:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    langChip.label = langChip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    langChip.label:SetPoint("CENTER")
    langChip.label:SetTextColor(0.478, 0.855, 0.831)
    styleMiniButton(langChip, "blue")
    langChip:SetScript("OnClick", function(_, button)
        local _, idx = getTargetEntry()
        setTargetIndex(idx + ((button == "RightButton") and -1 or 1))
        refreshDrawer()
        if pill and pill:IsShown() then ChatInputBar.UpdatePreview(activeEditBox) end
        restoreFocus(activeEditBox)
    end)
    langChip:HookScript("OnEnter", function(self)
        local entry = getTargetEntry()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText((L.phraseLangTip1 or "Target language: %s (%s)"):format(entry.chip, entry.name), 0.478, 0.855, 0.831)
        GameTooltip:AddLine(L.phraseLangTip2 or "Click to cycle language (EN, JA, ZH, TW, KO...)", 0.78, 0.84, 0.88)
        GameTooltip:Show()
    end)
    langChip:HookScript("OnLeave", function() GameTooltip:Hide() end)
    f.langChip = langChip

    f.tabs = {}
    local tabW = 103
    for i, cat in ipairs(PHRASE_CATEGORIES) do
        local tabBtn = CreateFrame("Button", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
        tabBtn:SetSize(tabW, 20)
        tabBtn:SetPoint("TOPLEFT", 10 + (i - 1) * (tabW + 6), -34)
        tabBtn.catKey = cat.key
        tabBtn.labelKey = cat.labelKey
        tabBtn.fallback = cat.fallback
        tabBtn.label = tabBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tabBtn.label:SetPoint("CENTER")
        styleMiniButton(tabBtn, "steel")
        tabBtn:SetScript("OnClick", function(self)
            activeCategory = self.catKey
            refreshDrawer()
            restoreFocus(activeEditBox)
        end)
        f.tabs[i] = tabBtn
    end

    f.rows = {}
    for i = 1, 5 do
        local row = CreateFrame("Button", nil, f)
        row:SetHeight(23)
        row:SetPoint("TOPLEFT", 8, -60 - (i - 1) * 24)
        row:SetPoint("TOPRIGHT", -8, -60 - (i - 1) * 24)
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bg:SetColorTexture(0.114, 0.157, 0.192, i % 2 == 0 and 0.55 or 0.30)
        row.hl = row:CreateTexture(nil, "HIGHLIGHT")
        row.hl:SetAllPoints()
        row.hl:SetColorTexture(0.478, 0.855, 0.831, 0.18)

        row.leftLabel = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.leftLabel:SetPoint("LEFT", 8, 0)
        row.leftLabel:SetWidth(174)
        row.leftLabel:SetJustifyH("LEFT")
        if row.leftLabel.SetWordWrap then row.leftLabel:SetWordWrap(false) end
        row.leftLabel:SetTextColor(0.929, 0.957, 0.969)

        row.rightLabel = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.rightLabel:SetPoint("LEFT", row.leftLabel, "RIGHT", 8, 0)
        row.rightLabel:SetPoint("RIGHT", -8, 0)
        row.rightLabel:SetJustifyH("RIGHT")
        if row.rightLabel.SetWordWrap then row.rightLabel:SetWordWrap(false) end
        row.rightLabel:SetTextColor(0.56, 0.90, 0.65)

        row:SetScript("OnEnter", function(self)
            if not self.phraseText then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.srcLabel or "", 0.929, 0.957, 0.969)
            GameTooltip:AddLine("→ " .. self.phraseText, 0.56, 0.90, 0.65, true)
            GameTooltip:AddLine(L.phraseInsertTip or "Click: Insert into chat edit box", 0.655, 0.725, 0.773)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:SetScript("OnClick", function(self)
            if self.phraseText then
                insertPhraseIntoEditBox(self.phraseText)
            end
        end)
        f.rows[i] = row
    end

    f:Hide()
    drawer = f
    return f
end

function ChatInputBar.TogglePhrasebook(anchorFrame)
    local d = ensureDrawer()
    if d:IsShown() then
        d:Hide()
        return false
    end
    d:ClearAllPoints()
    if anchorFrame and anchorFrame.IsShown and anchorFrame:IsShown() then
        d:SetPoint("BOTTOMRIGHT", anchorFrame, "TOPRIGHT", 0, 4)
    elseif pill and pill:IsShown() then
        d:SetPoint("BOTTOMRIGHT", pill, "TOPRIGHT", 0, 4)
    else
        d:SetPoint("CENTER", UIParent, "CENTER", 0, -60)
    end
    refreshDrawer()
    d:Show()
    if d.Raise then d:Raise() end
    return true
end
ns.TogglePhrasebook = ChatInputBar.TogglePhrasebook

function ChatInputBar.ApplyConversion(editBox)
    editBox = editBox or activeEditBox
    if not editBox then return false end
    local raw = safeEditText(editBox)
    if not raw then return false end
    local out = ChatInputBar.ComputePreview(raw)
    if not out or out == "" then return false end
    pcall(editBox.SetText, editBox, out)
    if editBox.SetCursorPosition then pcall(editBox.SetCursorPosition, editBox, #out) end
    restoreFocus(editBox)
    ChatInputBar.UpdatePreview(editBox)
    return true
end

function ChatInputBar.UpdatePreview(editBox)
    if not pill then return end
    editBox = editBox or activeEditBox
    local entry = getTargetEntry()

    pill.langBtn.label:SetText(entry.chip)
    pill.convertBtn.label:SetText(L.inputBarConvert or "Convert")
    pill.phraseBtn.label:SetText(L.inputBarPhrases or "Phrases")
    if ns.UIKit and ns.UIKit.SizeButtonToText then
        ns.UIKit:SizeButtonToText(pill.convertBtn, pill.convertBtn.label, 52, 112, 14)
        ns.UIKit:SizeButtonToText(pill.phraseBtn, pill.phraseBtn.label, 56, 116, 14)
    end

    local raw = editBox and safeEditText(editBox) or ""
    local out, status = ChatInputBar.ComputePreview(raw, entry.target)
    pill.lastPreviewResult = out

    if out then
        local display = out:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
        pill.previewText:SetText("→ " .. display)
        pill.previewText:SetTextColor(0.56, 0.90, 0.65)
        pill.convertBtn:SetEnabled(true)
        pill.convertBtn.label:SetTextColor(0.95, 0.98, 0.98)
    else
        if status == "slash" then
            pill.previewText:SetText(L.barStatusSlash or "Slash command")
        elseif status == "same" then
            pill.previewText:SetText((L.barStatusSame or "→ %s (same lang)"):format(entry.chip))
        elseif status == "none" then
            pill.previewText:SetText(L.barStatusNone or "No matching terms")
        else
            pill.previewText:SetText((L.barStatusIdle or "→ %s live preview"):format(entry.chip))
        end
        pill.previewText:SetTextColor(0.55, 0.63, 0.68)
        pill.convertBtn:SetEnabled(false)
        pill.convertBtn.label:SetTextColor(0.45, 0.50, 0.54)
    end
end

local function ensurePill()
    if pill then return pill end
    local f = CreateFrame("Frame", "BayzUITranslatorInputBar", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(440, 26)
    f:SetFrameStrata("DIALOG")
    f:SetFrameLevel(130)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    ns.UIKit:ApplyBackdrop(f, 1, 1)
    f:SetBackdropColor(0.071, 0.094, 0.122, 0.95)
    f:SetBackdropBorderColor(0.478, 0.855, 0.831, 0.90)
    if ns.Skin and ns.Skin.Card then ns.Skin.Card(f) end
    applyBackdropOpacity(f)

    local langBtn = CreateFrame("Button", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    langBtn:SetSize(40, 20)
    langBtn:SetPoint("LEFT", f, "LEFT", 4, 0)
    langBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    langBtn.label = langBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    langBtn.label:SetPoint("CENTER")
    langBtn.label:SetTextColor(0.478, 0.855, 0.831)
    styleMiniButton(langBtn, "blue")
    langBtn:SetScript("OnClick", function(_, button)
        local _, idx = getTargetEntry()
        local step = (button == "RightButton") and -1 or 1
        setTargetIndex(idx + step)
        ChatInputBar.UpdatePreview(activeEditBox)
        if drawer and drawer:IsShown() then refreshDrawer() end
        restoreFocus(activeEditBox)
    end)
    langBtn:HookScript("OnEnter", function(self)
        local entry = getTargetEntry()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText((L.barLangTip1 or "Output language: %s (%s)"):format(entry.chip, entry.name), 0.478, 0.855, 0.831)
        GameTooltip:AddLine(L.barLangTip2 or "Left-click: next · Right-click: previous", 0.78, 0.84, 0.88)
        GameTooltip:Show()
    end)
    langBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)
    f.langBtn = langBtn

    local phraseBtn = CreateFrame("Button", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    phraseBtn:SetSize(58, 20)
    phraseBtn:SetPoint("RIGHT", f, "RIGHT", -4, 0)
    phraseBtn.label = phraseBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    phraseBtn.label:SetPoint("CENTER")
    styleMiniButton(phraseBtn, "steel")
    phraseBtn:SetScript("OnClick", function()
        ChatInputBar.TogglePhrasebook(f)
        restoreFocus(activeEditBox)
    end)
    phraseBtn:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.barPhraseTip1 or "Open Quick Multilingual Phrasebook", 0.478, 0.855, 0.831)
        GameTooltip:AddLine(L.barPhraseTip2 or "Insert raid, dungeon, trade & layer phrases in 1 click.", 0.78, 0.84, 0.88)
        GameTooltip:Show()
    end)
    phraseBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)
    f.phraseBtn = phraseBtn

    local convertBtn = CreateFrame("Button", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    convertBtn:SetSize(54, 20)
    convertBtn:SetPoint("RIGHT", phraseBtn, "LEFT", -4, 0)
    convertBtn.label = convertBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    convertBtn.label:SetPoint("CENTER")
    styleMiniButton(convertBtn, "green")
    convertBtn:SetScript("OnClick", function()
        ChatInputBar.ApplyConversion(activeEditBox)
    end)
    convertBtn:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.barConvertTip or "Replace edit box text with translation (press Enter to send)", 0.93, 0.96, 0.97, 1, true)
        GameTooltip:Show()
    end)
    convertBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)
    f.convertBtn = convertBtn

    local previewText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    previewText:SetPoint("LEFT", langBtn, "RIGHT", 8, 0)
    previewText:SetPoint("RIGHT", convertBtn, "LEFT", -6, 0)
    previewText:SetJustifyH("LEFT")
    if previewText.SetWordWrap then previewText:SetWordWrap(false) end
    f.previewText = previewText

    f:Hide()
    pill = f
    return f
end

local function anchorAndShow(editBox)
    if not isEnabled() or not editBox then return end
    activeEditBox = editBox
    local f = ensurePill()
    local w = (editBox.GetWidth and editBox:GetWidth()) or 440
    if type(w) ~= "number" or w < 380 then w = 440 elseif w > 620 then w = 620 end
    f:SetWidth(w)
    f:ClearAllPoints()
    f:SetPoint("BOTTOMLEFT", editBox, "TOPLEFT", 0, 3)
    ChatInputBar.UpdatePreview(editBox)
    f:Show()
end

local function findVisibleEditBox()
    local active = (type(ChatEdit_GetActiveWindow) == "function" and ChatEdit_GetActiveWindow())
        or (ChatFrameUtil and type(ChatFrameUtil.GetActiveWindow) == "function" and ChatFrameUtil.GetActiveWindow())
    if active and active.IsShown and active:IsShown() then return active end
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local eb = _G["ChatFrame" .. i .. "EditBox"]
        if eb and eb.IsShown and eb:IsShown() then return eb end
    end
    return nil
end

function ChatInputBar.HookEditBox(editBox)
    if not editBox or hookedBoxes[editBox] or type(editBox.HookScript) ~= "function" then return end
    hookedBoxes[editBox] = true
    editBox:HookScript("OnShow", function(self)
        anchorAndShow(self)
    end)
    editBox:HookScript("OnHide", function(self)
        if activeEditBox == self then
            local other = findVisibleEditBox()
            if other and other ~= self and isEnabled() then
                anchorAndShow(other)
            else
                activeEditBox = nil
                if drawer then drawer:Hide() end
                if pill then pill:Hide() end
            end
        end
    end)
    editBox:HookScript("OnTextChanged", function(self)
        if pill and pill:IsShown() and activeEditBox == self and isEnabled() then
            ChatInputBar.UpdatePreview(self)
        end
    end)
end

function ChatInputBar.SyncVisibility()
    if not isEnabled() then
        if drawer then drawer:Hide() end
        if pill then pill:Hide() end
        return
    end
    local vis = findVisibleEditBox()
    if vis then
        ChatInputBar.HookEditBox(vis)
        anchorAndShow(vis)
    end
end

function ChatInputBar.Init()
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        ChatInputBar.HookEditBox(_G["ChatFrame" .. i .. "EditBox"])
    end
    if type(hooksecurefunc) == "function" then
        if type(ChatEdit_ActivateChat) == "function" then
            pcall(hooksecurefunc, "ChatEdit_ActivateChat", function(eb)
                ChatInputBar.HookEditBox(eb)
                if eb and eb.IsShown and eb:IsShown() then anchorAndShow(eb) end
            end)
        end
        if type(ChatFrameUtil) == "table" and type(ChatFrameUtil.ActivateChat) == "function" then
            pcall(hooksecurefunc, ChatFrameUtil, "ActivateChat", function(eb)
                ChatInputBar.HookEditBox(eb)
                if eb and eb.IsShown and eb:IsShown() then anchorAndShow(eb) end
            end)
        end
    end
end

function ChatInputBar.GetFrames()
    return pill, drawer
end

function ChatInputBar.CycleLanguage(step)
    local _, idx = getTargetEntry()
    local entry = setTargetIndex(idx + (step or 1))
    if pill and pill:IsShown() then ChatInputBar.UpdatePreview(activeEditBox) end
    if drawer and drawer:IsShown() then refreshDrawer() end
    return entry
end

function ChatInputBar.GetTargetLanguage()
    local entry = getTargetEntry()
    return entry.target, entry.chip
end

local prevLogin = ns.OnLogin
ns.OnLogin = function()
    if prevLogin then pcall(prevLogin) end
    pcall(ChatInputBar.Init)
end
