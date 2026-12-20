local ADDON, ns = ...
local type, pairs, ipairs, tonumber, tostring, select, pcall = type, pairs, ipairs, tonumber, tostring, select, pcall

local OutgoingChatComposer = ns.OutgoingChatComposer or {}
ns.OutgoingChatComposer = OutgoingChatComposer
local L = setmetatable({}, { __index = function(_, k) return ns.L[k] end })

function OutgoingChatComposer.printAddonChatMessage(s) DEFAULT_CHAT_FRAME:AddMessage("|cff7ADAD4[BayzUI - Translator]|r " .. s) end
function OutgoingChatComposer.trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

function OutgoingChatComposer.resolveScriptLang(text)
    if text:find("\234[\176-\191]") or text:find("\235") or text:find("\236") or text:find("\237[\128-\158]") or text:find("\227\132[\177-\191]") or text:find("\227\133") or text:find("\227\134[\128-\142]") then
        return "ko"
    end
    if text:find("\227\129") or text:find("\227\130") or text:find("\227\131") then return "ja" end
    if text:find("[\228-\233][\128-\191][\128-\191]") then return "zh" end
    if text:find("\208") or text:find("\209") then return "ru" end
    if text:find("%a") then return "en" end
end

local backup = {}
ns.customVersion = 0

function OutgoingChatComposer.resolveLangsFor(term)
    local langCode = OutgoingChatComposer.resolveScriptLang(term)
    if langCode == "en" then return { "en", "es" } end
    if langCode then return { langCode } end
    return {}
end

function OutgoingChatComposer.insertDictionaryTerm(langCode, key, len, term, meaning)
    local dict = ns.Dict[langCode]
    if not dict then dict = {}; ns.Dict[langCode] = dict end
    local entityID = langCode .. "\1" .. key
    if backup[entityID] == nil then backup[entityID] = dict[key] or false end
    dict[key] = { "", "", term, custom = meaning }
    if ns.DictMaxLen and (ns.DictMaxLen[langCode] or 1) < len then ns.DictMaxLen[langCode] = len end
end

function OutgoingChatComposer.removeDictionaryTerm(langCode, key)
    local dict = ns.Dict[langCode]
    local entityID = langCode .. "\1" .. key
    if dict then dict[key] = backup[entityID] or nil end
    backup[entityID] = nil
end

local syncCustomIndex

function ns.CompileCustomGlossaryIndex()
    local savedDB = ns.db
    if not savedDB or not ns.Dict or not ns.NormalizeGlossaryLookupKey then return end
    savedDB.custom = savedDB.custom or {}
    for langCode, words in pairs(savedDB.custom) do
        for key, boxWidth in pairs(words) do
            local _, len = ns.NormalizeGlossaryLookupKey(boxWidth[1])
            OutgoingChatComposer.insertDictionaryTerm(langCode, key, len, boxWidth[1], boxWidth[2])
        end
    end
    syncCustomIndex()
    ns.customVersion = (ns.customVersion or 0) + 1
end

syncCustomIndex = function()
    local entryList, prefixes, maxLen = {}, {}, 0
    for _, words in pairs(ns.db.custom or {}) do
        for key, boxWidth in pairs(words) do
            local _, len = ns.NormalizeGlossaryLookupKey(boxWidth[1])
            entryList[key] = { "", "", boxWidth[1], custom = boxWidth[2] }
            maxLen = math.max(maxLen, len)
            for index = 1, #key do prefixes[key:sub(1, index)] = true end
        end
    end
    ns.CustomEntries, ns.CustomPrefixes, ns.CustomMaxLen = entryList, prefixes, maxLen
end

function OutgoingChatComposer.addWord(arg)
    local term, meaning = arg:match("^(.-)%s*=%s*(.+)$")
    term = term and OutgoingChatComposer.trim(term)
    if not term or term == "" or not meaning or OutgoingChatComposer.trim(meaning) == "" then OutgoingChatComposer.printAddonChatMessage(L.addUsage) return end
    meaning = OutgoingChatComposer.trim(meaning)
    local key, len = ns.NormalizeGlossaryLookupKey(term)
    local langs = OutgoingChatComposer.resolveLangsFor(term)
    if key == "" or #langs == 0 then OutgoingChatComposer.printAddonChatMessage(L.addUsage) return end
    ns.db.custom = ns.db.custom or {}
    for _, langCode in ipairs(langs) do
        ns.db.custom[langCode] = ns.db.custom[langCode] or {}
        ns.db.custom[langCode][key] = { term, meaning }
        OutgoingChatComposer.insertDictionaryTerm(langCode, key, len, term, meaning)
    end
    syncCustomIndex()
    ns.customVersion = (ns.customVersion or 0) + 1
    OutgoingChatComposer.printAddonChatMessage(L.addDone:format(term, meaning))
end

function OutgoingChatComposer.delWord(arg)
    local term = OutgoingChatComposer.trim(arg or "")
    if term == "" then OutgoingChatComposer.printAddonChatMessage(L.addUsage) return end
    local key = ns.NormalizeGlossaryLookupKey(term)
    local found = false
    for langCode, words in pairs(ns.db.custom or {}) do
        if words[key] then
            words[key] = nil
            OutgoingChatComposer.removeDictionaryTerm(langCode, key)
            found = true
        end
    end
    syncCustomIndex()
    ns.customVersion = (ns.customVersion or 0) + 1
    OutgoingChatComposer.printAddonChatMessage((found and L.delDone or L.delNone):format(term))
end

function OutgoingChatComposer.listWords()
    local visitedMap, lineList = {}, {}
    for _, words in pairs(ns.db.custom or {}) do
        for key, boxWidth in pairs(words) do
            if not visitedMap[key] then
                visitedMap[key] = true
                lineList[#lineList + 1] = boxWidth[1] .. " = " .. boxWidth[2]
            end
        end
    end
    if #lineList == 0 then OutgoingChatComposer.printAddonChatMessage(L.listEmpty) return end
    table.sort(lineList)
    ns.OpenCopyableChatDialog(table.concat(lineList, "\n"), L.listTitle:format(#lineList))
end

-- ============================================================================
-- Custom Dictionary Manager UI (with Red Delete buttons per BayzUI design)
-- ============================================================================

local dictWin
local DICT_VISIBLE_ROWS = 8
local dictConfirmTimer

function ns.CountCustomWords()
    local seen, n = {}, 0
    for _, words in pairs((ns.db and ns.db.custom) or {}) do
        if type(words) == "table" then
            for key in pairs(words) do
                if not seen[key] then
                    seen[key] = true
                    n = n + 1
                end
            end
        end
    end
    return n
end

function ns.CountCollectedWords()
    local n = 0
    for _ in pairs((ns.db and ns.db.collected) or {}) do n = n + 1 end
    return n
end

local function collectCustomWordEntries(query)
    local q = OutgoingChatComposer.trim(tostring(query or "")):lower()
    local seen, list = {}, {}
    for _, words in pairs((ns.db and ns.db.custom) or {}) do
        if type(words) == "table" then
            for key, pair in pairs(words) do
                if type(pair) == "table" and not seen[key] then
                    seen[key] = true
                    local term = tostring(pair[1] or key)
                    local meaning = tostring(pair[2] or "")
                    if q == "" or term:lower():find(q, 1, true) or meaning:lower():find(q, 1, true) then
                        list[#list + 1] = { key = key, term = term, meaning = meaning }
                    end
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.term:lower() < b.term:lower() end)
    return list
end

local function clearDictConfirm()
    if dictConfirmTimer and dictConfirmTimer.Cancel then
        dictConfirmTimer:Cancel()
    end
    dictConfirmTimer = nil
    if dictWin then dictWin._confirmKey = nil end
end

local function refreshDictWindow()
    if not dictWin then return end
    local query = dictWin.searchBox and dictWin.searchBox:GetText() or ""
    local items = collectCustomWordEntries(query)
    local totalAll = ns.CountCustomWords()
    dictWin._items = items
    local maxOff = math.max(0, #items - DICT_VISIBLE_ROWS)
    local off = math.max(0, math.min(maxOff, dictWin._offset or 0))
    dictWin._offset = off

    dictWin.title:SetText((L.dictTitle or "Custom Dictionary (%d)"):format(totalAll))
    dictWin.termHint:SetText(L.dictTermHint or "Term")
    dictWin.meanHint:SetText(L.dictMeanHint or "Meaning")
    if dictWin.searchHint then dictWin.searchHint:SetText(L.dictSearchHint or "Search...") end
    dictWin.addBtn.label:SetText(L.dictAdd or "Add")
    if #items == 0 then
        dictWin.emptyText:SetText(query ~= "" and (L.dictEmptyFiltered or "No matching entries.") or (L.listEmpty or "You have not added any words."))
        dictWin.emptyText:Show()
    else
        dictWin.emptyText:Hide()
    end

    local showScroll = #items > DICT_VISIBLE_ROWS and dictWin.scrollTrack ~= nil
    if dictWin.scrollTrack then
        dictWin.scrollTrack:SetShown(showScroll)
        if showScroll then
            local trackH = dictWin.scrollTrack:GetHeight() or (DICT_VISIBLE_ROWS * 27 - 2)
            local thumbH = math.max(18, math.floor(trackH * DICT_VISIBLE_ROWS / #items))
            local maxTop = math.max(0, trackH - thumbH)
            local top = maxOff > 0 and math.floor(maxTop * off / maxOff) or 0
            dictWin.scrollThumb:ClearAllPoints()
            dictWin.scrollThumb:SetPoint("TOPLEFT", dictWin.scrollTrack, "TOPLEFT", 1, -top)
            dictWin.scrollThumb:SetSize(4, thumbH)
            dictWin.scrollThumb:Show()
        elseif dictWin.scrollThumb then
            dictWin.scrollThumb:Hide()
        end
    end

    local rightPad = showScroll and -14 or -6
    for i = 1, DICT_VISIBLE_ROWS do
        local row = dictWin.rows[i]
        row:SetPoint("TOPRIGHT", rightPad, -6 - (i - 1) * 27)
        local entry = items[off + i]
        if entry then
            row.termText:SetText(entry.term)
            row.meanText:SetText("→ " .. entry.meaning)
            row.delBtn.entryKey = entry.key
            row.delBtn.termValue = entry.term
            local armed = (dictWin._confirmKey == entry.key)
            row.delBtn.label:SetText(armed and (L.dictDelConfirm or "Sure?") or (L.dictDel or "Del"))
            if armed then
                row.delBtn.label:SetTextColor(1, 0.85, 0.35)
            else
                row.delBtn.label:SetTextColor(1, 0.95, 0.95)
            end
            row:Show()
        else
            row.delBtn.entryKey = nil
            row.delBtn.termValue = nil
            row:Hide()
        end
    end
end

local function ensureDictWindow()
    if dictWin then return dictWin end
    local f = CreateFrame("Frame", "BayzUITranslatorCustomDict", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(460, 356)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint(1)
        if ns.db and p then ns.db.dictPoint = { p, rp, x, y } end
    end)
    if f.SetBackdrop then
        ns.UIKit:ApplyBackdrop(f, 1, 1)
        f:SetBackdropColor(0.071, 0.094, 0.122, 0.97)
        f:SetBackdropBorderColor(0.478, 0.855, 0.831, 0.95)
        if ns.Skin and ns.Skin.Window then ns.Skin.Window(f) end
    end
    local look = rawget(_G, "BayzUILook")
    if look then
        if type(look.WindowRim) == "function" then
            pcall(look.WindowRim, f, { 0.478, 0.855, 0.831 })
        elseif type(look.Panel) == "function" then
            pcall(look.Panel, f)
        end
    end
    local pad = rawget(_G, "BayzUI_GamePad")
    if type(pad) == "table" and type(pad.RegisterWindow) == "function" then
        pcall(pad.RegisterWindow, f, { close = function() f:Hide() end })
        if type(pad.KeepOnScreen) == "function" then pcall(pad.KeepOnScreen, f) end
    end
    if type(UISpecialFrames) == "table" then
        local found = false
        for i = 1, #UISpecialFrames do
            if UISpecialFrames[i] == "BayzUITranslatorCustomDict" then found = true; break end
        end
        if not found then UISpecialFrames[#UISpecialFrames + 1] = "BayzUITranslatorCustomDict" end
    end

    local headerBand = f:CreateTexture(nil, "BACKGROUND")
    headerBand:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    headerBand:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
    headerBand:SetHeight(32)
    headerBand:SetColorTexture(0.090, 0.129, 0.165, 0.98)

    local headerLine = f:CreateTexture(nil, "BORDER")
    headerLine:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -33)
    headerLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -33)
    headerLine:SetHeight(2)
    headerLine:SetColorTexture(0.478, 0.855, 0.831, 0.85)

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 14, -10)
    f.title:SetTextColor(0.478, 0.855, 0.831)
    if ns.Skin and ns.Skin.Header then ns.Skin.Header(f, headerLine, headerBand) end

    local closeBtn = CreateFrame("Button", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    closeBtn:SetSize(22, 22)
    closeBtn:SetPoint("TOPRIGHT", -6, -6)
    closeBtn.label = closeBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    closeBtn.label:SetPoint("CENTER")
    closeBtn.label:SetText("X")
    closeBtn.label:SetTextColor(1, 1, 1)
    if closeBtn.SetBackdrop then ns.UIKit:ApplyBackdrop(closeBtn, 1, 1) end
    if ns.Skin and ns.Skin.Button then ns.Skin.Button(closeBtn, "red") end
    if look and look.ControlIcon then look.ControlIcon(closeBtn, "close", 12, closeBtn.label, true) end
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    local function makeInput(x, y, w)
        local eb = CreateFrame("EditBox", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
        eb:SetSize(w, 22)
        eb:SetPoint("TOPLEFT", x, y)
        eb:SetFontObject(ChatFontNormal or "GameFontHighlightSmall")
        eb:SetTextInsets(6, 6, 0, 0)
        eb:SetAutoFocus(false)
        if eb.SetBackdrop then
            ns.UIKit:ApplyBackdrop(eb, 1, 1)
            eb:SetBackdropColor(0.047, 0.067, 0.086, 0.96)
            eb:SetBackdropBorderColor(0.204, 0.298, 0.357, 1.00)
            if ns.Skin and ns.Skin.Input then ns.Skin.Input(eb) end
        end
        local hint = eb:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        hint:SetPoint("LEFT", 6, 0)
        eb:SetScript("OnTextChanged", function(self)
            hint:SetShown((self:GetText() or "") == "" and not self:HasFocus())
        end)
        eb:SetScript("OnEditFocusGained", function() hint:Hide() end)
        eb:SetScript("OnEditFocusLost", function(self) hint:SetShown((self:GetText() or "") == "") end)
        eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        return eb, hint
    end

    f.termBox, f.termHint = makeInput(12, -42, 154)
    f.meanBox, f.meanHint = makeInput(172, -42, 206)

    f.notice = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.notice:SetPoint("TOPLEFT", 14, -67)
    f.notice:SetPoint("TOPRIGHT", -14, -67)
    f.notice:SetJustifyH("LEFT")
    f.notice:SetTextColor(1, 0.48, 0.45)
    f.notice:SetText("")

    local function clearNotice()
        if f.notice then f.notice:SetText("") end
    end
    f.termBox:HookScript("OnTextChanged", clearNotice)
    f.meanBox:HookScript("OnTextChanged", clearNotice)

    local addBtn = CreateFrame("Button", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    addBtn:SetSize(64, 22)
    addBtn:SetPoint("LEFT", f.meanBox, "RIGHT", 6, 0)
    addBtn.label = addBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    addBtn.label:SetPoint("CENTER")
    if addBtn.SetBackdrop then ns.UIKit:ApplyBackdrop(addBtn, 1, 1) end
    if ns.Skin and ns.Skin.Button then ns.Skin.Button(addBtn, "green") end
    addBtn:SetScript("OnClick", function()
        clearDictConfirm()
        local term = OutgoingChatComposer.trim(f.termBox:GetText() or "")
        local mean = OutgoingChatComposer.trim(f.meanBox:GetText() or "")
        if term == "" or mean == "" then
            f.notice:SetTextColor(1, 0.48, 0.45)
            f.notice:SetText(L.dictErrEmpty or "Enter both a term and its meaning.")
            if term == "" then f.termBox:SetFocus() else f.meanBox:SetFocus() end
            return
        end
        clearNotice()
        OutgoingChatComposer.addWord(term .. "=" .. mean)
        f.termBox:SetText("")
        f.meanBox:SetText("")
        f.termBox:ClearFocus()
        f.meanBox:ClearFocus()
        f._offset = 0
        refreshDictWindow()
    end)
    f.termBox:SetScript("OnEnterPressed", function() f.meanBox:SetFocus() end)
    f.meanBox:SetScript("OnEnterPressed", function() addBtn:Click() end)
    f.addBtn = addBtn

    f.searchBox, f.searchHint = makeInput(12, -84, 436)
    f.searchBox:HookScript("OnTextChanged", function()
        clearDictConfirm()
        f._offset = 0
        refreshDictWindow()
    end)

    local listHost = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    listHost:SetPoint("TOPLEFT", 12, -112)
    listHost:SetPoint("BOTTOMRIGHT", -12, 12)
    listHost:EnableMouseWheel(true)
    listHost:SetScript("OnMouseWheel", function(_, delta)
        local total = #(f._items or {})
        local maxOff = math.max(0, total - DICT_VISIBLE_ROWS)
        f._offset = math.max(0, math.min(maxOff, (f._offset or 0) - delta * 2))
        refreshDictWindow()
    end)
    if listHost.SetBackdrop then
        ns.UIKit:ApplyBackdrop(listHost, 1, 1)
        listHost:SetBackdropColor(0.047, 0.067, 0.086, 0.90)
        listHost:SetBackdropBorderColor(0.204, 0.298, 0.357, 0.85)
        if ns.Skin and ns.Skin.Card then ns.Skin.Card(listHost) end
    end
    if look and type(look.Panel) == "function" then
        pcall(look.Panel, listHost)
    end

    local scrollTrack = CreateFrame("Frame", nil, listHost)
    scrollTrack:SetPoint("TOPRIGHT", -4, -6)
    scrollTrack:SetPoint("BOTTOMRIGHT", -4, 6)
    scrollTrack:SetWidth(6)
    scrollTrack:EnableMouse(true)
    local trackBg = scrollTrack:CreateTexture(nil, "BACKGROUND")
    trackBg:SetAllPoints()
    trackBg:SetColorTexture(0.04, 0.06, 0.08, 0.9)
    local scrollThumb = scrollTrack:CreateTexture(nil, "ARTWORK")
    scrollThumb:SetColorTexture(0.478, 0.855, 0.831, 0.85)
    scrollTrack:Hide()
    scrollThumb:Hide()
    local function jumpScroll()
        local total = #(f._items or {})
        local maxOff = math.max(0, total - DICT_VISIBLE_ROWS)
        if maxOff <= 0 or not GetCursorPosition then return end
        local top = scrollTrack:GetTop()
        local h = scrollTrack:GetHeight()
        local scale = scrollTrack:GetEffectiveScale() or 1
        if not (top and h and h > 1) then return end
        local _, cy = GetCursorPosition()
        local ratio = math.max(0, math.min(1, (top - cy / scale) / h))
        f._offset = math.floor(ratio * maxOff + 0.5)
        refreshDictWindow()
    end
    scrollTrack:SetScript("OnMouseDown", function(self)
        jumpScroll()
        self:SetScript("OnUpdate", jumpScroll)
    end)
    scrollTrack:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
    scrollTrack:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    f.scrollTrack = scrollTrack
    f.scrollThumb = scrollThumb

    f.emptyText = listHost:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.emptyText:SetPoint("CENTER")

    f.rows = {}
    for i = 1, DICT_VISIBLE_ROWS do
        local row = CreateFrame("Frame", nil, listHost)
        row:SetHeight(26)
        row:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 27)
        row:SetPoint("TOPRIGHT", -6, -6 - (i - 1) * 27)
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetAllPoints()
        row.bg:SetColorTexture(0.114, 0.157, 0.192, i % 2 == 0 and 0.50 or 0.25)

        local delBtn = CreateFrame("Button", nil, row, BackdropTemplateMixin and "BackdropTemplate" or nil)
        delBtn:SetSize(52, 20)
        delBtn:SetPoint("RIGHT", -4, 0)
        if delBtn.SetBackdrop then
            ns.UIKit:ApplyBackdrop(delBtn, 1, 1)
            delBtn:SetBackdropColor(0.227, 0.110, 0.118, 0.96)
            delBtn:SetBackdropBorderColor(0.878, 0.388, 0.361, 1.00)
        end
        if ns.Skin and ns.Skin.Button then ns.Skin.Button(delBtn, "red") end
        delBtn.label = delBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        delBtn.label:SetPoint("CENTER")
        delBtn.label:SetTextColor(1, 0.95, 0.95)
        delBtn:SetScript("OnClick", function(self)
            if not self.termValue or not self.entryKey then return end
            if dictWin._confirmKey == self.entryKey then
                clearDictConfirm()
                OutgoingChatComposer.delWord(self.termValue)
                refreshDictWindow()
                return
            end
            clearDictConfirm()
            dictWin._confirmKey = self.entryKey
            refreshDictWindow()
            if C_Timer and C_Timer.NewTimer then
                dictConfirmTimer = C_Timer.NewTimer(4, function()
                    clearDictConfirm()
                    if dictWin and dictWin:IsShown() then refreshDictWindow() end
                end)
            end
        end)
        row.delBtn = delBtn

        row.termText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.termText:SetPoint("LEFT", 6, 0)
        row.termText:SetWidth(142)
        row.termText:SetJustifyH("LEFT")
        if row.termText.SetWordWrap then row.termText:SetWordWrap(false) end
        row.termText:SetTextColor(0.929, 0.957, 0.969)

        row.meanText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.meanText:SetPoint("LEFT", row.termText, "RIGHT", 6, 0)
        row.meanText:SetPoint("RIGHT", delBtn, "LEFT", -6, 0)
        row.meanText:SetJustifyH("LEFT")
        if row.meanText.SetWordWrap then row.meanText:SetWordWrap(false) end
        row.meanText:SetTextColor(0.56, 0.90, 0.65)

        f.rows[i] = row
    end

    f:SetScript("OnHide", clearDictConfirm)
    f:Hide()
    dictWin = f
    return f
end

function ns.ShowCustomDictionary()
    local f = ensureDictWindow()
    local pt = ns.db and ns.db.dictPoint
    if type(pt) == "table" and pt[1] then
        f:ClearAllPoints()
        f:SetPoint(pt[1], UIParent, pt[2] or pt[1], pt[3] or 0, pt[4] or 0)
    end
    refreshDictWindow()
    f:Show()
    if f.Raise then f:Raise() end
    return f
end

function ns.RefreshCustomDictionaryUI()
    if dictWin and dictWin:IsShown() then refreshDictWindow() end
end

function ns.ResetCustomDictionaryPosition()
    if ns.db then ns.db.dictPoint = nil end
    if dictWin then
        dictWin:ClearAllPoints()
        dictWin:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
    end
end

local OUT_CODES = {
    en = "en", eng = "en", ["영어"] = "en",
    de = "de", ger = "de", ["독일어"] = "de",
    fr = "fr", fre = "fr", ["프랑스어"] = "fr",
    zh = "zhCN", cn = "zhCN", ["중국어"] = "zhCN",
    tw = "zhTW",
    ru = "ru", ["러시아어"] = "ru",
    ja = "ja", jp = "ja", ["일본어"] = "ja",
    es = "es", ["스페인어"] = "es",
    ko = "ko", kr = "ko", ["한국어"] = "ko",
}
ns.OUT_CODES = OUT_CODES

function OutgoingChatComposer.normalizeWhitespaceText(s, target)
    s = s:gsub("%s+", " ")
    if target == "zhCN" or target == "zhTW" or target == "ja" then
        local prev
        repeat
            prev = s
            s = s:gsub("([\227-\233][\128-\191][\128-\191]) ([\227-\233][\128-\191][\128-\191])", "%1%2")
        until s == prev
    end
    return OutgoingChatComposer.trim(s)
end

function ns.TranslateOutgoing(text, target)
    text = OutgoingChatComposer.trim(text or "")
    if text == "" then return nil end
    local sourceData = (ns.DetectDominantScriptLanguage and ns.DetectDominantScriptLanguage(text)) or OutgoingChatComposer.resolveScriptLang(text) or ns.SAME_SOURCE[ns.CLIENT_TARGET]
    local greenVal = ns.TranslateChatMessageLine(text, sourceData, target, { outgoing = true })
    if greenVal and greenVal.coverageTotal == 0 then return OutgoingChatComposer.normalizeWhitespaceText(greenVal.plain, target), 100, {} end
    if not greenVal or greenVal.found == 0 then return nil, 0, {} end
    return OutgoingChatComposer.normalizeWhitespaceText(greenVal.plain, target), greenVal.cover or 0, greenVal.unknown or {}
end

function OutgoingChatComposer.launchChatWith(text)
    local function goVal()
        if ChatFrame_OpenChat then
            ChatFrame_OpenChat(text)
        elseif ChatFrameUtil and ChatFrameUtil.OpenChat then
            ChatFrameUtil.OpenChat(text)
        else
            local inputBox = (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow())
                or (ChatFrameUtil and ChatFrameUtil.GetActiveWindow and ChatFrameUtil.GetActiveWindow())
            if inputBox and inputBox.Insert then
                inputBox:Insert(text)
            end
        end
    end

    if C_Timer and C_Timer.After then C_Timer.After(0, goVal) else goVal() end
end

function OutgoingChatComposer.translateOutgoingChatHook(target, text)
    if not text or OutgoingChatComposer.trim(text) == "" then OutgoingChatComposer.printAddonChatMessage(L.outUsage) return end
    local outputList, cover, unknown = ns.TranslateOutgoing(text, target)
    if not outputList then OutgoingChatComposer.printAddonChatMessage(L.outNone) return end

    if ns.GamePad and ns.GamePad.IsActive and ns.GamePad.IsActive() then
        OutgoingChatComposer.printAddonChatMessage(L.outPad:format(outputList))
        if unknown and #unknown > 0 then OutgoingChatComposer.printAddonChatMessage(L.outLeft:format(table.concat(unknown, ", "))) end
        return
    end
    OutgoingChatComposer.printAddonChatMessage(L.outDone:format(ns.TARGET_NAME[target] or target, cover))
    if unknown and #unknown > 0 then OutgoingChatComposer.printAddonChatMessage(L.outLeft:format(table.concat(unknown, ", "))) end
    OutgoingChatComposer.launchChatWith(outputList)
end

local SEARCH_LANG_ORDER = { "en", "ko", "zh", "ru", "ja", "es", "de", "fr" }

function ns.SearchDictionary(query)
    query = OutgoingChatComposer.trim(query or "")
    if query == "" or not ns.Dict or not ns.NormalizeGlossaryLookupKey then return {} end
    local qKey = ns.NormalizeGlossaryLookupKey(query)
    local qLow = query:lower()
    local target = (ns.ResolveTargetLanguageCode and ns.ResolveTargetLanguageCode()) or "ko"
    local translationMap = ns.TR and ns.TR[target]
    local exact, partial, visitedMap = {}, {}, {}

    local function addMatch(tag, term, meaning, isExact)
        local line = ("[%s] %s → %s"):format(tag, term, meaning)
        if visitedMap[line] then return end
        visitedMap[line] = true
        if isExact then
            exact[#exact + 1] = line
        else
            partial[#partial + 1] = line
        end
    end

    for _, langCode in ipairs(SEARCH_LANG_ORDER) do
        local dict = ns.Dict[langCode]
        if dict then
            local tag = (ns.L and ns.L.tag and ns.L.tag[langCode]) or langCode:upper()
            for key, entry in pairs(dict) do
                local term, koVal, enVal, customVal
                if type(entry) == "string" then
                    local e1 = entry:find("=", 1, true)
                    local e2 = e1 and entry:find("=", e1 + 1, true)
                    if e2 then
                        term = entry:sub(1, e1 - 1)
                        koVal = entry:sub(e1 + 1, e2 - 1)
                        enVal = entry:sub(e2 + 1)
                    else
                        term, koVal, enVal = key, "", ""
                    end
                else
                    term = entry[3] or key
                    koVal = entry[1] or ""
                    enVal = entry[2] or ""
                    customVal = entry.custom
                end
                local tMeaning = customVal or (target == "ko" and koVal) or (target == "en" and enVal)
                    or (translationMap and translationMap[enVal:lower()]) or enVal
                local display = tMeaning
                if not customVal and target ~= "ko" and koVal ~= "" and koVal ~= tMeaning then
                    display = display .. " (" .. koVal .. ")"
                elseif not customVal and target == "ko" and enVal ~= "" and enVal:lower() ~= term:lower() and enVal ~= koVal then
                    display = display .. " (" .. enVal .. ")"
                end
                if key == qKey or term:lower() == qLow or koVal:lower() == qLow or enVal:lower() == qLow or tMeaning:lower() == qLow then
                    addMatch(tag, term, display, true)
                elseif (qKey ~= "" and key:find(qKey, 1, true))
                    or term:lower():find(qLow, 1, true)
                    or koVal:lower():find(qLow, 1, true)
                    or enVal:lower():find(qLow, 1, true)
                    or tMeaning:lower():find(qLow, 1, true) then
                    addMatch(tag, term, display, false)
                end
            end
        end
    end
    table.sort(exact)
    table.sort(partial)
    local outputList = {}
    for index = 1, #exact do outputList[#outputList + 1] = exact[index] end
    for index = 1, #partial do outputList[#outputList + 1] = partial[index] end
    return outputList
end

function OutgoingChatComposer.searchWords(arg)
    local query = OutgoingChatComposer.trim(arg or "")
    if query == "" then
        OutgoingChatComposer.printAddonChatMessage(L.searchUsage or "Usage: /bztr search <word>")
        return
    end
    local results = ns.SearchDictionary(query)
    if #results == 0 then
        OutgoingChatComposer.printAddonChatMessage((L.searchNone or "No matching dictionary entries found: %s"):format(query))
        return
    end
    OutgoingChatComposer.printAddonChatMessage((L.searchTitle or "Dictionary search (%s): %d matches"):format(query, #results))
    for index = 1, math.min(#results, 15) do
        OutgoingChatComposer.printAddonChatMessage("  " .. results[index])
    end
end

function OutgoingChatComposer.assignChatEnabled(state)
    if not ns.db or not ns.db.chat then return end
    ns.db.chat.enabled = state and true or false
    if ns.RefreshOptionsUI then ns.RefreshOptionsUI() end
    OutgoingChatComposer.printAddonChatMessage(state and (L.toggleOn or "Chat translation: ON") or (L.toggleOff or "Chat translation: OFF"))
end

function ns.ShowCollected()
    local lineList = {}
    for _, entryValue in pairs((ns.db and ns.db.collected) or {}) do lineList[#lineList + 1] = entryValue end
    if #lineList == 0 then OutgoingChatComposer.printAddonChatMessage(L.collectedEmpty) return end
    table.sort(lineList)
    ns.OpenCopyableChatDialog(table.concat(lineList, "\n"), L.collectedTitle:format(#lineList))
end

function ns.ShowHelp()
    ns.OpenCopyableChatDialog(L.help, L.helpTitle)
end

function ns.HandleGlossarySlashCommand(raw)
    local cmd, rest = raw:match("^(%S+)%s*(.-)$")
    if not cmd then return false end
    local lcVal = cmd:lower()
    if lcVal == "on" or lcVal == "enable" or lcVal == "켜기" then OutgoingChatComposer.assignChatEnabled(true) return true end
    if lcVal == "off" or lcVal == "disable" or lcVal == "끄기" then OutgoingChatComposer.assignChatEnabled(false) return true end
    if lcVal == "search" or lcVal == "find" or lcVal == "검색" or lcVal == "찾기" then OutgoingChatComposer.searchWords(rest) return true end
    if lcVal == "add" or lcVal == "추가" then OutgoingChatComposer.addWord(rest) return true end
    if lcVal == "del" or lcVal == "delete" or lcVal == "삭제" then OutgoingChatComposer.delWord(rest) return true end
    if lcVal == "dict" or lcVal == "사전" then ns.ShowCustomDictionary() return true end
    if lcVal == "list" or lcVal == "목록" then OutgoingChatComposer.listWords() return true end
    if lcVal == "help" or lcVal == "도움말" or lcVal == "명령어" then ns.ShowHelp() return true end
    if lcVal == "collected" then ns.ShowCollected() return true end
    local target = OUT_CODES[lcVal]
    if target then OutgoingChatComposer.translateOutgoingChatHook(target, rest) return true end
    return false
end

local prevLogin = ns.OnLogin
ns.OnLogin = function()
    if prevLogin then prevLogin() end
    pcall(ns.CompileCustomGlossaryIndex)
end

OutgoingChatComposer.CompileCustomGlossaryIndex = ns.CompileCustomGlossaryIndex
OutgoingChatComposer.HandleGlossarySlashCommand = ns.HandleGlossarySlashCommand
