local ADDON, ns = ...
local type, pairs, ipairs, tonumber, tostring, select, pcall = type, pairs, ipairs, tonumber, tostring, select, pcall

local ChatStreamFilter = ns.ChatStreamFilter or {}
ns.ChatStreamFilter = ChatStreamFilter

local L = setmetatable({}, { __index = function(_, k) return ns.L[k] end })
local hasSecret = ns.IsSecret
local safeString = ns.SafeString
local detectDominantScriptLang = ns.DetectDominantScriptLanguage
local translateTokenSequence = ns.TranslateChatMessageLine

local KEEP = 600
local entryList, nextId = {}, 0
local lineCache, lineOrder = {}, {}

local LINK_GLOSS = "gloss"

local LINK_UNKNOWN = "unknown"

local LINK_COMMENTS = "comments"
local ADDON_LINK_HEAD = "addon:BayzUI-Translator:"
local LEGACY_LINK_HEAD = "addon:BayzUI-ChatTranslator:"
local ADDON_LINK_PATTERN = "^addon:BayzUI%-Translator:(%a+):(%d+)"
local LEGACY_LINK_PATTERN = "^addon:BayzUI%-ChatTranslator:(%a+):(%d+)"
local useAddonLinks = type(EventRegistry) == "table" and type(EventRegistry.RegisterCallback) == "function"

function ChatStreamFilter.linkCode(action, id)
    if useAddonLinks then return ("|H%s%s:%d|h"):format(ADDON_LINK_HEAD, action, id) end
    return ("|Hwct:%d|h"):format(id)
end

function ns.UnknownListLink(text)
    if not useAddonLinks then return text end
    return ChatStreamFilter.linkCode(LINK_UNKNOWN, 0) .. text .. "|h"
end

function ns.CommentsPageLink(text)
    if not useAddonLinks then return text end
    return ChatStreamFilter.linkCode(LINK_COMMENTS, 0) .. text .. "|h"
end

function ChatStreamFilter.parseLink(link)
    if not safeString(link) then return nil end
    local action, id = link:match(ADDON_LINK_PATTERN)
    if action then return action, tonumber(id), false end
    action, id = link:match(LEGACY_LINK_PATTERN)
    if action then return action, tonumber(id), false end
    id = link:match("^wctcopy:(%d+)")
    if id then return "copy", tonumber(id), true end
    id = link:match("^wct:(%d+)")
    if id then return LINK_GLOSS, tonumber(id), true end
    return nil
end

function ChatStreamFilter.hasRetiredLink(msg)
    return msg:find("|Hwct:", 1, true) ~= nil or msg:find("|Hwctcopy:", 1, true) ~= nil
        or msg:find("|H" .. ADDON_LINK_HEAD .. "copy:", 1, true) ~= nil
        or msg:find("|H" .. LEGACY_LINK_HEAD .. "copy:", 1, true) ~= nil
end

function ChatStreamFilter.hasOwnLink(msg)
    return msg:find("|H" .. ADDON_LINK_HEAD, 1, true) ~= nil
        or msg:find("|H" .. LEGACY_LINK_HEAD, 1, true) ~= nil
        or ChatStreamFilter.hasRetiredLink(msg)
end

function ChatStreamFilter.findLinkId(text)
    return text:match("|Haddon:BayzUI%-Translator:%a+:(%d+)")
        or text:match("|Haddon:BayzUI%-ChatTranslator:%a+:(%d+)")
        or text:match("|Hwctcopy:(%d+)")
        or text:match("|Hwct:(%d+)")
end

local NAMED_COLOR = "|cn[%w_]+:"

function ChatStreamFilter.cleanCodes(msg)
    msg = msg:gsub(NAMED_COLOR, "")
    msg = msg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    msg = msg:gsub("|T.-|t", ""):gsub("|A.-|a", "")

    msg = msg:gsub("|K.-|k", " "):gsub("|n", " ")
    return msg
end

function ChatStreamFilter.plainTextEntry(msg)
    return (ChatStreamFilter.cleanCodes(msg):gsub("|H.-|h(.-)|h", "%1"):gsub("||", "|"))
end

function ChatStreamFilter.detectText(msg)

    return (ChatStreamFilter.cleanCodes(msg):gsub("|H.-|h.-|h", " "))
end

function ChatStreamFilter.newEntry(text, lang, author)
    nextId = nextId + 1
    entryList[nextId] = { text = text, lang = lang, author = author }
    entryList[nextId - KEEP] = nil
    return nextId
end

function ChatStreamFilter.cacheLine(lineID, value)
    if not lineID then return end
    if lineCache[lineID] == nil then
        lineOrder[#lineOrder + 1] = lineID
        if #lineOrder > KEEP then
            lineCache[table.remove(lineOrder, 1)] = nil
        end
    end
    lineCache[lineID] = value
end

function ChatStreamFilter.injectHoverLinks(msg, id)
    local outputList, index = {}, 1
    while index <= #msg do
        local rest = msg:sub(index)
        local code = rest:match("^|H.-|h.-|h") or rest:match("^|T.-|t")
            or rest:match("^|A.-|a") or rest:match("^" .. NAMED_COLOR)
            or rest:match("^|c%x%x%x%x%x%x%x%x") or rest:match("^|r")
            or rest:match("^|K.-|k") or rest:match("^|n")
        if code then
            outputList[#outputList + 1] = code
            index = index + #code
        else
            local start = index
            repeat
                if msg:sub(index, index + 1) == "||" then index = index + 2 else index = index + 1 end
            until index > #msg or (msg:sub(index, index) == "|" and msg:sub(index, index + 1) ~= "||")
            local text = msg:sub(start, index - 1)
            if text:find("%S") then
                outputList[#outputList + 1] = ChatStreamFilter.linkCode(LINK_GLOSS, id) .. text .. "|h"
            else
                outputList[#outputList + 1] = text
            end
        end
    end
    return table.concat(outputList)
end

local OWN_SCRIPT = {
    ko = "[\234-\237][\128-\191][\128-\191]",
    zh = "[\228-\233][\128-\191][\128-\191]",
    ja = "\227[\129-\131][\128-\191]",
    ru = "[\208\209][\128-\191]",
}

local TAG_COLOR = { es = "ffbb88", de = "e0c070", fr = "b0a0ff", ko = "a0e8a0", zh = "ffcc66", ja = "ff99cc", ru = "99ccff", en = "cccccc" }
local myGUID, myNames

local function isOwnSender(author, guid)
    if type(guid) == "string" and not hasSecret(guid) and guid ~= "" then
        if not myGUID then
            local ok, g = pcall(UnitGUID, "player")
            if ok and type(g) == "string" and not hasSecret(g) and g ~= "" then myGUID = g end
        end
        if myGUID then return guid == myGUID end
    end
    if not myNames then
        local ok, first, second = pcall(UnitName, "player")
        if not ok or type(first) ~= "string" or hasSecret(first) or first == "" then return false end
        local names = { [first] = true }
        if type(second) == "string" and not hasSecret(second) and second ~= "" and second ~= (GetRealmName and GetRealmName()) then
            names[first .. " " .. second] = true
        end
        myNames = names
    end
    return myNames[author:match("^[^%-]+")] == true
end

local NATIVE_LATIN_WORDS = {
    de = { und = true, ich = true, nicht = true, ist = true, der = true, das = true, ["für"] = true, auch = true, noch = true,
        danke = true, bitte = true, suche = true, gruppe = true, wer = true, kann = true, jemand = true, ihr = true, wir = true,
        ja = true, nein = true, bin = true, du = true, gleich = true, muss = true, kein = true, keine = true, bist = true,
        habe = true, hab = true, mal = true, nochmal = true, gute = true, guten = true, hallo = true, gerne = true, genau = true,
        komme = true, kommt = true, sind = true, schon = true, jetzt = true, mich = true, dich = true },
    fr = { je = true, pas = true, les = true, des = true, avec = true, pour = true, merci = true, qui = true, une = true,
        cherche = true, groupe = true, ["ça"] = true, ["très"] = true, vous = true, nous = true, quelqu = true,
        oui = true, salut = true, tu = true, viens = true, bon = true, va = true, veux = true, peux = true, veut = true,
        peut = true, suis = true, tout = true, mais = true, fait = true, bonjour = true, bonsoir = true },
    es = { que = true, pero = true, voy = true, vamos = true, bien = true, ahora = true, gracias = true, todo = true, alguien = true,
        tengo = true, estoy = true, eso = true, esta = true, ["está"] = true, aqui = true, ["aquí"] = true, nadie = true, hola = true,
        muy = true, nada = true, tambien = true, ["también"] = true, porque = true, quien = true, puedo = true, grupo = true,
        ["sí"] = true, ["qué"] = true, vale = true, dale = true, buenas = true, listo = true, eres = true, puedes = true,
        tienes = true, quieres = true, necesito = true, busco = true, claro = true, bueno = true, vemos = true, jaja = true, mi = true, uno = true },
}

local WEAK_LATIN_WORDS = { que = true }

local NATIVE_LATIN_MARK = "\195[\128-\150\152-\182\184-\191]"
local NATIVE_LATIN_SIGN = "\194[\161\171\187\191]"

ns.status = { method = "none", seen = 0, tagged = 0, lastError = nil, filterEvents = 0 }

local CHANNEL_KIND = {
    CHAT_MSG_CHANNEL = "public",
    CHAT_MSG_SAY = "say", CHAT_MSG_YELL = "say", CHAT_MSG_EMOTE = "say",
    CHAT_MSG_GUILD = "guild", CHAT_MSG_OFFICER = "guild",
    CHAT_MSG_PARTY = "group", CHAT_MSG_PARTY_LEADER = "group", CHAT_MSG_RAID = "group",
    CHAT_MSG_RAID_LEADER = "group", CHAT_MSG_RAID_WARNING = "group",
    CHAT_MSG_INSTANCE_CHAT = "group", CHAT_MSG_INSTANCE_CHAT_LEADER = "group",
    CHAT_MSG_WHISPER = "whisper", CHAT_MSG_BN_WHISPER = "whisper",
}
ns.CHANNEL_KIND = CHANNEL_KIND

function ChatStreamFilter.processIncomingEntry(msg, author, event, guid)
    local savedDB = ns.db
    if not savedDB or not savedDB.chat.enabled or type(msg) ~= "string" or msg == "" then return nil end
    if ChatStreamFilter.hasOwnLink(msg) then return nil end
    local kind = event and CHANNEL_KIND[event]
    if kind and savedDB.chat.channels and savedDB.chat.channels[kind] == false then return end
    ns.status.seen = ns.status.seen + 1
    if savedDB.chat.skipSelf and type(author) == "string" and author ~= "" then
        if isOwnSender(author, guid) then return end
    end
    local detectedText = ChatStreamFilter.detectText(msg)
    local lang = detectDominantScriptLang(detectedText)
    if not lang then return end
    local targetKey = ns.ResolveTargetLanguageCode()
    local own = NATIVE_LATIN_WORDS[ns.SAME_SOURCE[targetKey]] or NATIVE_LATIN_WORDS[ns.CLIENT_TARGET]

    local spanish = lang == "es" and own and own ~= NATIVE_LATIN_WORDS.es
    if own and (lang == "en" or spanish) then
        local text = detectedText
        if not spanish and (text:find(NATIVE_LATIN_MARK) or text:find(NATIVE_LATIN_SIGN)) then return end
        local hits, strong, words, esWords = 0, 0, 0, 0
        for word in text:lower():gmatch("[%a\192-\244][%a\128-\244]*") do
            words = words + 1
            if own[word] then
                hits = hits + 1
                if not WEAK_LATIN_WORDS[word] then strong = strong + 1 end
            end
            if spanish and NATIVE_LATIN_WORDS.es[word] and not WEAK_LATIN_WORDS[word] then esWords = esWords + 1 end
        end
        if esWords == 0 and (hits >= 2 or (strong >= 1 and words <= 3)) then return end
    end

    local clean = detectedText:gsub("||", "|")
    local greenVal = translateTokenSequence(clean, lang, targetKey)

    if own and lang == "en" and (greenVal.foreignFound == 0 or greenVal.cover < (savedDB.chat.minCover or 40)) then
        return
    end
    if greenVal.foreignFound == 0 and (ns.SAME_SOURCE[targetKey] == lang or not savedDB.chat.langs[lang]) then return end

    if ns.SAME_SOURCE[targetKey] == lang and (greenVal.foreignChars or 0) < 3 then return end

    if ns.SAME_SOURCE[targetKey] == lang then
        local ownPattern = OWN_SCRIPT[lang]
        if ownPattern then
            local _, own = clean:gsub(ownPattern, "")
            if own >= 2 * (greenVal.foreignChars or 0) then return end
        end
    end

    local function squash(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[%s%p]", ""):lower()) end
    local sameText = squash(greenVal.plain) == squash(clean)
    if sameText and ns.SAME_SOURCE[targetKey] == lang then return end
    if not savedDB.chat.langs[lang] or ns.SAME_SOURCE[targetKey] == lang then
        for _, sourceVal in ipairs({"en", "es", "de", "fr", "ru", "zh", "ja", "ko"}) do
            if greenVal.languages[sourceVal] and savedDB.chat.langs[sourceVal] and ns.SAME_SOURCE[targetKey] ~= sourceVal then lang = sourceVal; break end
        end
    end
    local plainText = ChatStreamFilter.plainTextEntry(msg)
    local id = ChatStreamFilter.newEntry(plainText, lang, author)
    entryList[id].gloss = greenVal
    entryList[id].glossTarget = targetKey
    entryList[id].glossText = clean
    if ns.RecordUnknownChat then ns.RecordUnknownChat(plainText, lang, greenVal) end
    local body = savedDB.chat.hoverAll and ChatStreamFilter.injectHoverLinks(msg, id) or msg
    local tag = ""
    if savedDB.chat.tag then
        tag = ("|cff%s%s[%s]|h|r "):format(TAG_COLOR[lang], ChatStreamFilter.linkCode(LINK_GLOSS, id), L.tag[lang])
    end
    local suffix, separate = "", nil
    if not sameText and savedDB.chat.inline and greenVal.found > 0 and greenVal.cover >= (savedDB.chat.minCover or 40) then

        local hanSource = (lang == "zh" or lang == "ja" or greenVal.languages.zh or greenVal.languages.ja)
        local conflict = (hanSource and targetKey == "ko") or (lang == "ko" and (targetKey == "zhCN" or targetKey == "zhTW"))
        if conflict then
            local meaning = (hanSource and greenVal.plainNoCJK or greenVal.plain):gsub("|", "||")
            separate = ("    |cff88dd88↳ %s|r"):format(meaning)
        else
            local meaning = greenVal.plain:gsub("|", "||")
            suffix = (" |cff88dd88(%s)|r"):format(meaning)
        end
    end
    ns.status.tagged = ns.status.tagged + 1
    return tag .. body .. suffix, separate
end

function ChatStreamFilter.noteError(err)
    ns.status.lastError = tostring(err)
end

local separatePendingByFrame = setmetatable({}, { __mode = "k" })
local legacySweepQueued = setmetatable({}, { __mode = "k" })
local hooked = setmetatable({}, { __mode = "k" })

local SEPARATE_SCAN = 40
local SEPARATE_MAX = 200

function ChatStreamFilter.frameShowsLink(frame, id, skipText, sourceText)
    if type(frame.GetNumMessages) ~= "function" or type(frame.GetMessageInfo) ~= "function" then return true end
    local count = frame:GetNumMessages()
    if type(count) ~= "number" or hasSecret(count) then return true end
    local last = count - SEPARATE_SCAN + 1
    if last < 1 then last = 1 end
    for index = count, last, -1 do
        local text = frame:GetMessageInfo(index)
        if safeString(text) and text ~= skipText then
            if id and ChatStreamFilter.findLinkId(text) == id then return true end
            if not id and text:find(sourceText, 1, true) then return true end
        end
    end
    return false
end

function ChatStreamFilter.flushSeparate(frame)
    local pending = separatePendingByFrame[frame]
    separatePendingByFrame[frame] = nil
    if not pending then return end
    for _, item in ipairs(pending.list) do
        local isCallOk, shown = pcall(ChatStreamFilter.frameShowsLink, frame, item.id, item.text, item.sourceText)
        if not isCallOk then ChatStreamFilter.noteError(shown) shown = false end
        if shown then
            local addOk, err = pcall(frame.AddMessage, frame, item.text)
            if not addOk then ChatStreamFilter.noteError(err) end
        end
    end
end

function ChatStreamFilter.queueSeparate(frame, outputList, separate)
    if not frame or type(frame.AddMessage) ~= "function" then return end
    if not (C_Timer and C_Timer.After) then return end
    local id = ChatStreamFilter.findLinkId(outputList)
    local sourceKey = id or outputList

    if not hooked[frame] then ChatStreamFilter.queueBindAll() end
    local pending = separatePendingByFrame[frame]
    if not pending then
        pending = { list = {}, ids = {} }
        separatePendingByFrame[frame] = pending
        C_Timer.After(0, function() ChatStreamFilter.flushSeparate(frame) end)
    end
    if pending.ids[sourceKey] or #pending.list >= SEPARATE_MAX then return end
    pending.ids[sourceKey] = true
    pending.list[#pending.list + 1] = { id = id, text = separate, sourceText = outputList }
end

function ChatStreamFilter.handleChatMessageEvent(self, event, msg, author, ...)

    if not safeString(msg) or hasSecret(author) or (author ~= nil and type(author) ~= "string") then return false end
    local activeCfg = ns.db and ns.db.chat
    if not activeCfg or not activeCfg.enabled then return false end
    local lineID = select(9, ...)
    local senderGUID = select(10, ...)

    if hasSecret(lineID) or type(lineID) ~= "number" or lineID <= 0 then lineID = nil end
    local outputList, separate
    local settings
    if lineID then
        settings = table.concat({tostring(ns.ResolveTargetLanguageCode()), tostring(activeCfg.enabled), tostring(activeCfg.inline),
            tostring(activeCfg.minCover), tostring(activeCfg.tag), tostring(activeCfg.hoverAll), tostring(activeCfg.skipSelf),
            tostring(activeCfg.langs.ko), tostring(activeCfg.langs.zh), tostring(activeCfg.langs.ja), tostring(activeCfg.langs.ru), tostring(activeCfg.langs.en), tostring(activeCfg.langs.es), tostring(activeCfg.langs.de), tostring(activeCfg.langs.fr),
            tostring(ns.customVersion or 0),
            tostring((activeCfg.channels or {}).public), tostring((activeCfg.channels or {}).say),
            tostring((activeCfg.channels or {}).guild), tostring((activeCfg.channels or {}).group),
            tostring((activeCfg.channels or {}).whisper)}, ":")
    end
    local cached = lineID and lineCache[lineID]
    if cached and cached.msg == msg and cached.author == author and cached.event == event and cached.settings == settings then
        outputList, separate = cached[1], cached[2]
    else
        local isCallOk, optionRef, sep = pcall(ChatStreamFilter.processIncomingEntry, msg, author, event, senderGUID)
        if not isCallOk then ChatStreamFilter.noteError(optionRef) optionRef, sep = nil, nil end
        outputList, separate = optionRef, sep
        if lineID then
            ChatStreamFilter.cacheLine(lineID, { outputList, separate, msg = msg, author = author, event = event, settings = settings })
        end
    end
    if not outputList then return false end
    if separate then ChatStreamFilter.queueSeparate(self, outputList, separate) end
    return false, outputList, author, ...
end

local EVENTS = {
    "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE",
    "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER",
}

function ChatStreamFilter.resolveAddFilter()
    if type(ChatFrame_AddMessageEventFilter) == "function" then
        return ChatFrame_AddMessageEventFilter
    end
    if type(ChatFrameUtil) == "table" and type(ChatFrameUtil.AddMessageEventFilter) == "function" then
        return function(ev, fn) return ChatFrameUtil.AddMessageEventFilter(ev, fn) end
    end
end

function ChatStreamFilter.registerFilters()
    if ns.status.method == "filter" then return true end
    local add = ChatStreamFilter.resolveAddFilter()
    if not add then return false end
    local totalCount = 0
    for _, ev in ipairs(EVENTS) do
        local isCallOk, err = pcall(add, ev, ChatStreamFilter.handleChatMessageEvent)
        if isCallOk then totalCount = totalCount + 1 else ChatStreamFilter.noteError(err) end
    end
    ns.status.filterEvents = totalCount
    if totalCount > 0 then ns.status.method = "filter" return true end
    return false
end

pcall(ChatStreamFilter.registerFilters)

function ChatStreamFilter.presentGloss(owner, id)
    local recordEntry = entryList[id]
    if not recordEntry then return end
    local targetKey = ns.ResolveTargetLanguageCode()
    if not recordEntry.gloss or recordEntry.glossTarget ~= targetKey then
        recordEntry.gloss = translateTokenSequence(recordEntry.glossText or recordEntry.text, recordEntry.lang, targetKey)
        recordEntry.glossTarget = targetKey
    end
    local greenVal = recordEntry.gloss
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
    GameTooltip:ClearLines()
    GameTooltip:AddLine(L.glossTitle:format(L.langName[recordEntry.lang]), 0.478, 0.855, 0.831)
    GameTooltip:AddLine(recordEntry.text, 0.929, 0.957, 0.969, true)
    if greenVal.found > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.rough, 1, 0.82, 0)
        GameTooltip:AddLine(greenVal.rough, 1, 1, 1, true)
        if #greenVal.terms > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L.terms, 1, 0.82, 0)
            for _, resolvedValue in ipairs(greenVal.terms) do
                GameTooltip:AddDoubleLine(resolvedValue[1], resolvedValue[2], 0.9, 0.9, 0.9, 0.6, 1, 0.6)
            end
        end
    else
        GameTooltip:AddLine(L.noTerms, 0.655, 0.725, 0.773)
    end
    if ns.ResolveTargetLanguageCode() == "ko" then
        local activeCfg = ns.db.chat
        local reason = not activeCfg.inline and "풀이 표시 꺼짐" or (greenVal.found == 0 and "인식한 표현 없음")
            or (greenVal.cover < (activeCfg.minCover or 40) and "인식률이 표시 기준보다 낮음") or "풀이 표시 조건 충족"
        GameTooltip:AddLine(("현재 설정: 인식률 %d%% / 기준 %d%% · %s"):format(greenVal.cover, activeCfg.minCover or 40, reason), 0.655, 0.725, 0.773, true)
    end
    GameTooltip:AddDoubleLine(" ", "BayzUI - Translator", 0, 0, 0, 0.5, 0.5, 0.5)
    GameTooltip:Show()
    if _G.BayzUITooltipTagSizer and _G.BayzUITooltipTagSizer.Refit then pcall(_G.BayzUITooltipTagSizer.Refit, GameTooltip) end
end

function ChatStreamFilter.stripLegacyLinks(text)
    return (text:gsub("|Hwctcopy:%d+|h(.-)|h", "%1"):gsub("|Hwct:%d+|h(.-)|h", "%1")
        :gsub("|Haddon:BayzUI%-ChatTranslator:copy:%d+|h(.-)|h", "%1"))
end

function ChatStreamFilter.hasLegacyHistory(frame)
    if type(frame.GetNumMessages) ~= "function" or type(frame.GetMessageInfo) ~= "function" then return false end
    local count = frame:GetNumMessages()
    if type(count) ~= "number" or hasSecret(count) then return false end
    for index = 1, count do
        local text = frame:GetMessageInfo(index)
        if safeString(text) and ChatStreamFilter.hasRetiredLink(text) then return true end
    end
    return false
end

function ChatStreamFilter.sweepLegacyLinks(frame)
    if not frame then return end
    legacySweepQueued[frame] = nil
    if type(frame.TransformMessages) ~= "function" then return end
    local scanOk, found = pcall(ChatStreamFilter.hasLegacyHistory, frame)
    if not scanOk then ChatStreamFilter.noteError(found) return end
    if not found then return end
    local isCallOk, err = pcall(frame.TransformMessages, frame, function(entry)
        local message = type(entry) == "table" and entry.message
        return safeString(message) and ChatStreamFilter.hasRetiredLink(message) or false
    end, function(entry)
        if type(entry) == "table" and safeString(entry.message) then
            entry.message = ChatStreamFilter.stripLegacyLinks(entry.message)
        end
        return entry
    end)
    if not isCallOk then ChatStreamFilter.noteError(err) end
end

function ChatStreamFilter.queueLegacySweep(frame)
    if not frame or legacySweepQueued[frame] then return end
    legacySweepQueued[frame] = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function() ChatStreamFilter.sweepLegacyLinks(frame) end)
    else
        ChatStreamFilter.sweepLegacyLinks(frame)
    end
end

function ChatStreamFilter.sweepAllLegacy()
    if not useAddonLinks then return end
    for frame in pairs(hooked) do
        if not frame.isTemporary then ChatStreamFilter.queueLegacySweep(frame) end
    end
end

function ChatStreamFilter.isFrameOpen(frame)
    if not frame then return false end
    if frame.isTemporary then return frame.inUse == true end
    local id = frame.GetID and frame:GetID()
    if type(id) == "number" and id > 0 and type(FCF_IsChatWindowIndexActive) == "function" then
        local isCallOk, active = pcall(FCF_IsChatWindowIndexActive, id)
        if isCallOk then return active and true or false end
    end
    return frame.IsShown and frame:IsShown() or false
end

function ChatStreamFilter.bindFrame(frame)
    if not frame or hooked[frame] then return end
    if not ChatStreamFilter.isFrameOpen(frame) then return end
    hooked[frame] = true
    frame:HookScript("OnHyperlinkEnter", function(self, link)
        if not safeString(link) then return end
        local action, id = ChatStreamFilter.parseLink(link)
        if action == LINK_GLOSS then
            if id then ChatStreamFilter.presentGloss(self, id) end
        elseif action == LINK_UNKNOWN or action == LINK_COMMENTS then
            return
        elseif ns.ShowPlayerTooltip and ns.db and ns.db.chat.playerTip ~= false then
            ns.ShowPlayerTooltip(self, link)
        end
    end)
    frame:HookScript("OnHyperlinkLeave", function(self)
        if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
        if ns.HidePlayerTooltip then ns.HidePlayerTooltip(self) end
    end)

    if useAddonLinks and not frame.isTemporary then ChatStreamFilter.queueLegacySweep(frame) end
end

function ChatStreamFilter.bindAllFrames()
    for index = 1, (NUM_CHAT_WINDOWS or 10) do ChatStreamFilter.bindFrame(_G["ChatFrame" .. index]) end
    if CHAT_FRAMES then
        for _, displayName in ipairs(CHAT_FRAMES) do ChatStreamFilter.bindFrame(_G[displayName]) end
    end
end

local bindQueued = false
function ChatStreamFilter.queueBindAll()
    if bindQueued then return end
    bindQueued = true
    local function run()
        bindQueued = false
        local isCallOk, err = pcall(ChatStreamFilter.bindAllFrames)
        if not isCallOk then ChatStreamFilter.noteError(err) end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, run) else run() end
end

local windowWatcher = CreateFrame("Frame")
for _, eventName in ipairs({ "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER",
        "CHAT_MSG_BN_WHISPER_INFORM", "UPDATE_CHAT_WINDOWS" }) do
    pcall(windowWatcher.RegisterEvent, windowWatcher, eventName)
end
windowWatcher:SetScript("OnEvent", function()
    if ChatStreamFilter.loggedIn then ChatStreamFilter.queueBindAll() end
end)

local copy

function ns.OpenCopyableChatDialog(text, title, hint, keepOpen)
    if not copy then
        copy = CreateFrame("Frame", "BayzUITranslatorCopy", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        copy:SetSize(540, 96)
        copy:SetPoint("CENTER", 0, 120)
        ns.UIKit:ElevateModal(copy, 260)
        if copy.SetBackdrop then
            ns.UIKit:ApplyBackdrop(copy, 1, 1)
            copy:SetBackdropColor(0.071, 0.094, 0.122, 0.97)
            copy:SetBackdropBorderColor(0.478, 0.855, 0.831, 1.00)
            if ns.Skin then ns.Skin.Window(copy) end
        end
        copy:EnableMouse(true)
        copy:SetMovable(true)
        copy:RegisterForDrag("LeftButton")
        copy:SetScript("OnDragStart", copy.StartMoving)
        copy:SetScript("OnDragStop", copy.StopMovingOrSizing)

        local headerBand = copy:CreateTexture(nil, "BACKGROUND")
        headerBand:SetPoint("TOPLEFT", copy, "TOPLEFT", 1, -1)
        headerBand:SetPoint("TOPRIGHT", copy, "TOPRIGHT", -1, -1)
        headerBand:SetHeight(34)
        headerBand:SetColorTexture(0.090, 0.129, 0.165, 0.98)

        local headerLine = copy:CreateTexture(nil, "BORDER")
        headerLine:SetPoint("TOPLEFT", copy, "TOPLEFT", 1, -35)
        headerLine:SetPoint("TOPRIGHT", copy, "TOPRIGHT", -1, -35)
        headerLine:SetHeight(2)
        headerLine:SetColorTexture(0.478, 0.855, 0.831, 0.85)

        copy.title = copy:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        copy.title:SetPoint("TOP", 0, -10)
        copy.title:SetTextColor(0.478, 0.855, 0.831)
        if ns.Skin and ns.Skin.Header then ns.Skin.Header(copy, headerLine, headerBand) end

        copy.hint = copy:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        copy.hint:SetPoint("TOP", copy, "TOP", 0, -40)
        copy.hint:SetWidth(500)
        copy.hint:SetTextColor(0.929, 0.957, 0.969)
        copy.hint:Hide()

        local box = CreateFrame("Frame", nil, copy, BackdropTemplateMixin and "BackdropTemplate" or nil)
        box:SetSize(480, 24)
        box:SetPoint("TOP", 0, -44)
        if box.SetBackdrop then
            ns.UIKit:ApplyBackdrop(box, 1, 1)
            box:SetBackdropColor(0.047, 0.067, 0.086, 0.96)
            box:SetBackdropBorderColor(0.204, 0.298, 0.357, 1.00)
            if ns.Skin then ns.Skin.Input(box) end
        end
        copy.box = box
        local scroll = CreateFrame("ScrollFrame", nil, box)
        scroll:SetPoint("TOPLEFT", 1, -1)
        scroll:SetPoint("BOTTOMRIGHT", -11, 1)
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(self, delta)
            local range = self:GetVerticalScrollRange() or 0
            local value = math.max(0, math.min(range, (self:GetVerticalScroll() or 0) - delta * 40))
            self:SetVerticalScroll(value)
        end)
        copy.scroll = scroll
        if ns.GamePad and ns.GamePad.AttachScrollFrameBar then
            copy.scrollBar = ns.GamePad.AttachScrollFrameBar(scroll, {
                parent = box, anchor = box, rightOffset = -2, topOffset = -3, bottomOffset = 3,
                color = { 0.478, 0.855, 0.831 },
            })
        end

        local inputBox = CreateFrame("EditBox", nil, scroll)
        inputBox:SetSize(466, 22)
        inputBox:SetFontObject(ChatFontNormal)
        inputBox:SetTextInsets(6, 6, 4, 4)
        inputBox:SetAutoFocus(false)
        inputBox:SetMaxLetters(0)
        scroll:SetScrollChild(inputBox)

        inputBox:SetScript("OnCursorChanged", function(self, _, y, _, h)
            local top = -(y or 0)
            local view = scroll:GetHeight() or 0
            local current = scroll:GetVerticalScroll() or 0
            if top < current then
                scroll:SetVerticalScroll(top)
            elseif top + (h or 0) > current + view then
                scroll:SetVerticalScroll(math.min(scroll:GetVerticalScrollRange() or 0, top + (h or 0) - view))
            end
        end)
        inputBox:SetScript("OnEditFocusGained", function()
            if box.SetBackdropBorderColor then
                box:SetBackdropBorderColor(0.478, 0.855, 0.831, 1.00)
            end
        end)
        inputBox:SetScript("OnEditFocusLost", function()
            if box.SetBackdropBorderColor then
                box:SetBackdropBorderColor(0.204, 0.298, 0.357, 1.00)
            end
        end)
        inputBox:SetScript("OnEscapePressed", function() copy:Hide() end)
        inputBox:SetScript("OnEnterPressed", function() copy:Hide() end)

        inputBox:SetScript("OnTextChanged", function(self, userInput)
            if userInput and self:GetText() ~= copy.text then
                self:SetText(copy.text)
                self:HighlightText()
            end
        end)

        inputBox:SetScript("OnKeyUp", function(self, lookupKey)
            if lookupKey == "C" and IsControlKeyDown() then
                copy.title:SetText(L.copiedDone or "Copied!")
                copy.title:SetTextColor(0.333, 1.0, 0.333)
                if not copy.keepOpen then
                    local shownText = copy.text
                    C_Timer.After(0.8, function()
                        if copy.text == shownText then copy:Hide() end
                    end)
                end
            end
        end)
        copy.eb = inputBox

        local close = CreateFrame("Button", nil, copy, BackdropTemplateMixin and "BackdropTemplate" or nil)
        close:SetSize(22, 22)
        close:SetPoint("TOPRIGHT", copy, "TOPRIGHT", -6, -6)
        local dismissTxt = close:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dismissTxt:SetPoint("CENTER")
        dismissTxt:SetText("X")
        dismissTxt:SetTextColor(1, 1, 1)
        close.label = dismissTxt
        if close.SetBackdrop then
            ns.UIKit:ApplyBackdrop(close, 1, 1)
            close:SetBackdropColor(0.114, 0.157, 0.192, 0.96)
            close:SetBackdropBorderColor(0.204, 0.298, 0.357, 1)
        end
        if ns.Skin and ns.Skin.Button then ns.Skin.Button(close, "red") end
        local look = rawget(_G, "BayzUILook")
        if look and look.ControlIcon then look.ControlIcon(close, "close", 12, dismissTxt, true) end
        close:HookScript("OnEnter", function(self)
            if not self.__bzSkinFace and self.SetBackdropColor then
                self:SetBackdropColor(0.17, 0.26, 0.30, 1)
                self:SetBackdropBorderColor(0.478, 0.855, 0.831, 1)
            end
        end)
        close:HookScript("OnLeave", function(self)
            if not self.__bzSkinFace and self.SetBackdropColor then
                self:SetBackdropColor(0.114, 0.157, 0.192, 0.96)
                self:SetBackdropBorderColor(0.204, 0.298, 0.357, 1)
            end
        end)
        close:SetScript("OnClick", function() copy:Hide() end)

        tinsert(UISpecialFrames, "BayzUITranslatorCopy")
    end
    local multiline = text:find("\n", 1, true) ~= nil
    local extra = 0
    if type(hint) == "string" and hint ~= "" then
        copy.hint:SetText(hint)
        copy.hint:Show()
        extra = 30
    else
        copy.hint:Hide()
    end
    copy:SetSize(540, (multiline and 360 or 96) + extra)
    copy.box:ClearAllPoints()
    copy.box:SetPoint("TOP", 0, -44 - extra)
    copy.box:SetSize(480, multiline and 280 or 24)
    copy.eb:SetMultiLine(multiline)

    copy.eb:SetSize(478, multiline and 278 or 22)
    copy.scroll:SetVerticalScroll(0)
    copy.text = text
    copy.keepOpen = keepOpen and true or false
    copy.title:SetText(title or "BayzUI - Translator")
    copy.title:SetTextColor(0.478, 0.855, 0.831)
    ns.UIKit:ElevateModal(copy, 260)
    copy.box:SetFrameLevel(copy:GetFrameLevel() + 4)
    copy.eb:SetFrameLevel(copy:GetFrameLevel() + 5)
    copy:Show()
    if copy.Raise then copy:Raise() end
    copy.eb:SetText(text)
    copy.eb:SetFocus()
    copy.eb:HighlightText()
    copy.eb:SetCursorPosition(0)
    copy.eb:HighlightText()
end

function ChatStreamFilter.activateLink(link)
    local action = ChatStreamFilter.parseLink(link)
    if action == LINK_UNKNOWN then
        if ns.ShowUnknownChat then ns.ShowUnknownChat() end
        return true
    end
    if action == LINK_COMMENTS then
        if ns.COMMENTS_URL then ns.OpenCopyableChatDialog(ns.COMMENTS_URL, L.commentsCopyTitle) end
        return true
    end
    return false
end

local lastHandledLink, lastHandledAt
local function clickTime() return GetTime and GetTime() or 0 end

function ChatStreamFilter.onRegistryItemRef(...)
    for index = 1, select("#", ...) do
        local value = select(index, ...)
        if safeString(value) and (value:find(ADDON_LINK_HEAD, 1, true) == 1
            or value:find(LEGACY_LINK_HEAD, 1, true) == 1) then
            if ChatStreamFilter.activateLink(value) then
                lastHandledLink, lastHandledAt = value, clickTime()
            end
            return
        end
    end
end

local function shiftClickModifier()
    if IsModifiedClick then
        local isCallOk, isDown = pcall(IsModifiedClick, "CHATLINK")
        if isCallOk then return isDown end
    end
    return IsShiftKeyDown and IsShiftKeyDown()
end

function ChatStreamFilter.afterItemRef(link, text, button, chatFrame)
    if not safeString(link) then return end
    local action, _, legacy = ChatStreamFilter.parseLink(link)
    if action then
        local handled = not legacy and lastHandledLink == link and lastHandledAt == clickTime()
        lastHandledLink, lastHandledAt = nil, nil
        if handled then return end
        if not legacy then ChatStreamFilter.activateLink(link) end
        if legacy and ItemRefTooltip and ItemRefTooltip.IsShown and ItemRefTooltip:IsShown() then
            pcall(ItemRefTooltip.Hide, ItemRefTooltip)
        end
        return
    end
    if button == "LeftButton" and link:find("player:", 1, true) == 1 and ns.NotePlayerLookupClick
        and ns.db and ns.db.chat.playerTip ~= false and shiftClickModifier()
        and not (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()) then
        ns.NotePlayerLookupClick(link)
    end
end

function ChatStreamFilter.bindItemRef()
    if ChatStreamFilter.itemRefBound then return end
    ChatStreamFilter.itemRefBound = true
    if useAddonLinks then

        ns.status.linkMode = "addon"
        local isCallOk, err = pcall(EventRegistry.RegisterCallback, EventRegistry, "SetItemRef", ChatStreamFilter.onRegistryItemRef, ChatStreamFilter)
        if not isCallOk then ChatStreamFilter.noteError(err) end
        if hooksecurefunc and type(SetItemRef) == "function" then
            hooksecurefunc("SetItemRef", function(...)
                local hookOk, hookErr = pcall(ChatStreamFilter.afterItemRef, ...)
                if not hookOk then ChatStreamFilter.noteError(hookErr) end
            end)
        end
        return
    end

    ns.status.linkMode = "none"
end

local HISTORY_MAX = 50
local HISTORY_TTL = 1800
local restoringHistory = false

function ChatStreamFilter.historyKey()
    local n = type(UnitName) == "function" and UnitName("player") or "?"
    local r = type(GetRealmName) == "function" and GetRealmName() or "?"
    return tostring(n) .. "-" .. tostring(r)
end

function ChatStreamFilter.recordHistoryLine(text, r, g, b)
    if restoringHistory then return end
    if not (ns.db and ns.db.chat and ns.db.chat.saveHistory ~= false) then return end
    if not safeString(text) or text == "" then return end

    if text:find("|K", 1, true) or text:find("--- ", 1, true) or #text > 600 then return end
    ns.db.chatHistory = type(ns.db.chatHistory) == "table" and ns.db.chatHistory or {}
    local key = ChatStreamFilter.historyKey()
    local list = ns.db.chatHistory[key]
    if type(list) ~= "table" then
        list = {}
        ns.db.chatHistory[key] = list
    end
    local now = (type(time) == "function" and time()) or 0
    list[#list + 1] = {
        t = now,
        m = text,
        r = tonumber(r) or 1,
        g = tonumber(g) or 1,
        b = tonumber(b) or 1,
    }
    while #list > HISTORY_MAX do table.remove(list, 1) end
end

function ns.CountChatHistory()
    local store = ns.db and ns.db.chatHistory
    if type(store) ~= "table" then return 0 end
    local list = store[ChatStreamFilter.historyKey()]
    return type(list) == "table" and #list or 0
end

function ns.ClearChatHistory()
    local removed = 0
    if ns.db and type(ns.db.chatHistory) == "table" then
        for _, list in pairs(ns.db.chatHistory) do
            if type(list) == "table" then removed = removed + #list end
        end
        ns.db.chatHistory = {}
    end
    local msgFmt = (ns.L and ns.L.historyCleared) or "Cleared %d saved chat history lines."
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cff7ADAD4[BayzUI - Translator]|r " .. msgFmt:format(removed))
    end
    return removed
end

function ChatStreamFilter.restoreHistory()
    if not (ns.db and ns.db.chat and ns.db.chat.saveHistory ~= false) then return 0 end
    local store = ns.db.chatHistory
    local list = type(store) == "table" and store[ChatStreamFilter.historyKey()] or nil
    if type(list) ~= "table" or #list == 0 then return 0 end
    local frame = _G.DEFAULT_CHAT_FRAME
    if not (frame and type(frame.AddMessage) == "function") then return 0 end
    local now = (type(time) == "function" and time()) or 0
    local valid = {}
    for i = 1, #list do
        local row = list[i]
        if type(row) == "table" and type(row.m) == "string" and row.m ~= ""
            and (now == 0 or not row.t or row.t == 0 or (now - row.t) <= HISTORY_TTL) then
            valid[#valid + 1] = row
        end
    end
    if #valid == 0 then return 0 end
    restoringHistory = true
    local header = "|cff7ADAD4" .. (L.historyRestoredHeader or "--- Restored Chat History ---") .. "|r"
    pcall(frame.AddMessage, frame, header, 0.55, 0.78, 0.78)
    for i = 1, #valid do
        local row = valid[i]
        pcall(frame.AddMessage, frame, row.m, (row.r or 1) * 0.78, (row.g or 1) * 0.78, (row.b or 1) * 0.78)
    end
    restoringHistory = false
    return #valid
end

local historyHooked = false
function ChatStreamFilter.bindHistoryRecorder()
    if historyHooked or not hooksecurefunc then return end
    local frame = _G.DEFAULT_CHAT_FRAME
    if not (frame and type(frame.AddMessage) == "function") then return end
    historyHooked = true
    pcall(hooksecurefunc, frame, "AddMessage", function(_, text, r, g, b)
        ChatStreamFilter.recordHistoryLine(text, r, g, b)
    end)
end

local prevLogin = ns.OnLogin
ns.OnLogin = function()
    if prevLogin then pcall(prevLogin) end

    ChatStreamFilter.registerFilters()
    local isCallOk, err = pcall(ChatStreamFilter.bindItemRef)
    if not isCallOk then ChatStreamFilter.noteError(err) end
    ChatStreamFilter.loggedIn = true
    ChatStreamFilter.bindAllFrames()
    pcall(ChatStreamFilter.restoreHistory)
    pcall(ChatStreamFilter.bindHistoryRecorder)

    if useAddonLinks and C_Timer and C_Timer.After then
        C_Timer.After(5, ChatStreamFilter.sweepAllLegacy)
        C_Timer.After(20, ChatStreamFilter.sweepAllLegacy)
    end
end

function ns.PrintStatus()
    local stateEntry = ns.status
    local lineList = {}
    local emit = function(s)
        lineList[#lineList + 1] = ChatStreamFilter.cleanCodes(s)
        DEFAULT_CHAT_FRAME:AddMessage("|cff7ADAD4[BayzUI - Translator]|r " .. s)
    end
    local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local okMeta, version = false, nil
    if type(getMetadata) == "function" then okMeta, version = pcall(getMetadata, ADDON or "BayzUI-Translator", "Version") end
    local tgt = ns.ResolveTargetLanguageCode and ns.ResolveTargetLanguageCode() or "?"
    local chCount = 0
    for _, kind in ipairs({ "public", "say", "guild", "group", "whisper" }) do
        if not (ns.db and ns.db.chat and ns.db.chat.channels and ns.db.chat.channels[kind] == false) then
            chCount = chCount + 1
        end
    end
    local customN = ns.CountCustomWords and ns.CountCustomWords() or 0
    local collN = ns.CountCollectedWords and ns.CountCollectedWords() or 0
    local unkN = ns.CountUnknownChat and ns.CountUnknownChat() or 0
    local histN = ns.CountChatHistory and ns.CountChatHistory() or 0
    local enabledStr = (ns.db and ns.db.chat and ns.db.chat.enabled) and "ON" or "OFF"

    emit(("=== Status v%s | %s | Target: %s (cfg=%s, client=%s) ==="):format(
        tostring(okMeta and version or "unknown"),
        enabledStr, tostring(tgt), tostring(ns.db and ns.db.target), tostring(GetLocale and GetLocale() or "?")))
    emit(("Channels: %d/5 | Custom: %d | Collected: %d | Unknown: %d | History: %d/50"):format(
        chCount, customN, collN, unkN, histN))
    emit(("Seen: %d | Tagged: %d | Method: %s | Events: %s | Links: %s"):format(
        stateEntry.seen or 0, stateEntry.tagged or 0, tostring(stateEntry.method),
        tostring(stateEntry.filterEvents), tostring(stateEntry.linkMode)))
    if GetBuildInfo then
        local cVer, build, _, interface = GetBuildInfo()
        emit(("Client: %s (build %s, interface %s)"):format(tostring(cVer), tostring(build), tostring(interface)))
    end
    emit("APIs: Filter=" .. type(ChatFrame_AddMessageEventFilter)
        .. " ChatFrameUtil=" .. type(ChatFrameUtil)
        .. " SetItemRef=" .. type(SetItemRef)
        .. " EventRegistry=" .. type(EventRegistry))
    local sample = "lfg RF Quest"
    emit("Probe: \"" .. sample .. "\" -> " .. tostring(detectDominantScriptLang(sample)))
    if ns.playerLookupStatus then
        local who = ns.playerLookupStatus
        emit(("Who: state=%s mode=%s src=%s clicks=%d events=%d results=%s"):format(
            tostring(who.state), tostring(who.mode), tostring(who.requestSource),
            tonumber(who.clicks) or 0, tonumber(who.events) or 0, tostring(who.resultCount)))
        if who.detail or who.readError then
            emit(("Who detail: %s | err=%s"):format(tostring(who.detail), tostring(who.readError)))
        end
        if who.firstResult then emit("Who first: " .. tostring(who.firstResult)) end
    end
    if stateEntry.lastError then emit("|cffff6666error:|r " .. stateEntry.lastError) end
    ns.OpenCopyableChatDialog(table.concat(lineList, "\n"), L.statusCopyTitle or "Copy all status information: Ctrl+C")
end

function ns.TestChat(text)
    local emit = function(s) DEFAULT_CHAT_FRAME:AddMessage("|cff7ADAD4[BayzUI - Translator]|r " .. tostring(s):gsub("|", "||")) end
    text = tostring(text or ""):gsub("||", "|")

    local isCallOk, output = pcall(ChatStreamFilter.processIncomingEntry, text, "Tester", "CHAT_MSG_SAY")
    emit("out=" .. tostring(isCallOk and output or ("error: " .. tostring(output))))
    if isCallOk and type(output) == "string" then
        DEFAULT_CHAT_FRAME:AddMessage("|cff7ADAD4[BayzUI - Translator]|r " .. output)
    end
    local lang = detectDominantScriptLang(ChatStreamFilter.detectText(text))
    if not lang then
        local msg = L.testNoLang or "Could not detect language."
        emit(msg)
        return msg
    end
    local target = ns.ResolveTargetLanguageCode()
    local greenVal = translateTokenSequence(ChatStreamFilter.detectText(text), lang, target)
    local activeCfg = ns.db.chat
    local reason = not activeCfg.enabled and (L.testOff or "Chat translation OFF")
        or not activeCfg.langs[lang] and (L.testLangExcluded or "Source language excluded")
        or ns.SAME_SOURCE[target] == lang and (L.testSameLang or "Same as target language")
        or not activeCfg.inline and (L.testInlineOff or "Inline gloss OFF")
        or greenVal.found == 0 and (L.testNoTerms or "No recognized terms")
        or greenVal.cover < (activeCfg.minCover or 40) and (L.testLowCover or "Below min coverage")
        or (L.testReady or "Ready to display")
    local summary = (L.testSummaryFmt or "lang=%s | cover=%d%% (min %d%%) | %s"):format(
        lang, greenVal.cover or 0, activeCfg.minCover or 40, reason)
    emit(summary)
    if greenVal.plain and greenVal.plain ~= "" then
        emit(greenVal.plain)
        return summary .. " -> " .. greenVal.plain
    end
    return summary
end

ChatStreamFilter.OpenCopyableChatDialog = ns.OpenCopyableChatDialog
