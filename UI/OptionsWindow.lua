local ADDON, ns = ...
local ipairs, pcall, rawget, setmetatable, tonumber, tostring, type =
    ipairs, pcall, rawget, setmetatable, tonumber, tostring, type

local SettingsDialog = ns.SettingsDialog or {}
ns.SettingsDialog = SettingsDialog
local L = setmetatable({}, { __index = function(_, k) return ns.L[k] end })

local ICON = "Interface\\AddOns\\" .. ADDON .. "\\Media\\icon"
local ACCENT = { 0.478, 0.855, 0.831 }
local REPORT_URL = "https://www.curseforge.com/wow/addons/bayzui-chat-translator/comments"

local settingsWin, canvasHandle

local function tr(ko, en)
    local tgt = ns.ResolveTargetLanguageCode and ns.ResolveTargetLanguageCode() or "ko"
    return (tgt == "ko" or tgt == "koKR") and ko or en
end

function ns.ShowDonate()
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) == "table" and type(lib.OpenDonate) == "function" then
        lib.OpenDonate({
            url = ns.DONATE_URL,
            icon = ICON,
            text = tr,
        })
    end
end

function ns.ShowReportCommentsPopup()
    local url = ns.COMMENTS_URL or REPORT_URL
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) == "table" and type(lib.OpenCopyPopup) == "function" then
        lib.OpenCopyPopup({
            url = url,
            icon = ICON,
            accent = ACCENT,
            text = tr,
            title = L.reportPopupTitle or "Report Missing Expressions",
            prompt = L.reportPopupPrompt or L.commentsCopyTitle or "Copy this URL (Ctrl+C).",
        })
    elseif ns.OpenCopyableChatDialog then
        ns.OpenCopyableChatDialog(url, L.commentsCopyTitle)
    end
end

local function syncAll()
    if settingsWin then settingsWin:Refresh() end
    if canvasHandle and canvasHandle.Refresh then canvasHandle.Refresh() end
    if ns.ChatInputBar and ns.ChatInputBar.UpdatePreview then ns.ChatInputBar.UpdatePreview() end
    if ns.RefreshCustomDictionaryUI then ns.RefreshCustomDictionaryUI() end
end
ns.RefreshOptionsUI = syncAll

function SettingsDialog.assignTarget(value)
    ns.db.target = value
    ns.SynchronizeTargetLanguage()
    syncAll()
end
ns.SetTarget = SettingsDialog.assignTarget

local function ensureWindow()
    if settingsWin then return settingsWin end
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) ~= "table" or type(lib.New) ~= "function" then return nil end

    local function targetName(value)
        if value == "auto" then return L.auto:format(ns.TARGET_NAME[ns.CLIENT_TARGET]) end
        return ns.TARGET_NAME[value] or value
    end

    local targetOptions = function()
        local out = {}
        for i, code in ipairs({ "auto", "ko", "en", "de", "fr", "es", "ru", "zhCN", "zhTW", "ja" }) do
            out[i] = { value = code, text = targetName(code) }
        end
        return out
    end

    local langMultiOptions = function()
        local same = ns.SAME_SOURCE[ns.ResolveTargetLanguageCode()]
        local out = {}
        for i, code in ipairs({ "ko", "zh", "ja", "ru", "en", "es", "de", "fr" }) do
            out[i] = {
                value = code,
                text = L.langName and L.langName[code] or code,
                enabled = function() return code ~= same end,
            }
        end
        return out
    end

    local channelMultiOptions = function()
        local out = {}
        for i, kind in ipairs({ "public", "say", "guild", "group", "whisper" }) do
            local key = "ch" .. kind:sub(1, 1):upper() .. kind:sub(2)
            out[i] = { value = kind, text = L[key] or kind }
        end
        return out
    end

    local clearHistoryArmed = false
    local function activeChannelCount()
        local ch = ns.db and ns.db.chat and ns.db.chat.channels or {}
        local n = 0
        for _, kind in ipairs({ "public", "say", "guild", "group", "whisper" }) do
            if ch[kind] ~= false then n = n + 1 end
        end
        return n
    end

    settingsWin = lib.New({
        name = "BayzUITranslatorOptions",
        title = "BayzUI - Translator",
        subtitle = function() return L.secChat end,
        icon = ICON,
        accent = ACCENT,
        text = tr,
        place = function() return ns.db and ns.db.optionsPoint end,
        onMove = function(p, rp, x, y)
            if ns.db then ns.db.optionsPoint = { p, rp, x, y } end
        end,
        onHide = function() clearHistoryArmed = false end,
        tabs = {
            {
                key = "chat",
                text = function() return L.tabChat end,
                sections = {
                    {
                        column = 1,
                        text = function() return L.secQuickActions end,
                        rows = {
                            { kind = "note", key = "kpiStrip", lines = 2,
                                tip = function() return L.kpiTip end,
                                text = function()
                                    local tgt = ns.ResolveTargetLanguageCode and ns.ResolveTargetLanguageCode() or "en"
                                    local tgtLabel = (ns.TARGET_NAME and ns.TARGET_NAME[tgt]) or tgt
                                    local outChip = "EN"
                                    if ns.ChatInputBar and type(ns.ChatInputBar.GetTargetLanguage) == "function" then
                                        local _, chip = ns.ChatInputBar.GetTargetLanguage()
                                        if chip then outChip = chip end
                                    end
                                    local on = ns.db and ns.db.chat and ns.db.chat.enabled and true or false
                                    local stateTxt = L[on and "stateOn" or "stateOff"] or (on and "ON" or "OFF")
                                    local customN = ns.CountCustomWords and ns.CountCustomWords() or 0
                                    local collN = ns.CountCollectedWords and ns.CountCollectedWords() or 0
                                    local unkN = ns.CountUnknownChat and ns.CountUnknownChat() or 0
                                    local histN = ns.CountChatHistory and ns.CountChatHistory() or 0
                                    local line1 = (L.kpiLine1 or "Target: %s (Input: %s) · Auto: %s"):format(tgtLabel, outChip, stateTxt)
                                    local line2 = (L.kpiLine2 or "Ch %d/5 · Dict %d (C:%d/Col:%d) · Unk %d · Hist %d/50"):format(
                                        activeChannelCount(), customN + collN, customN, collN, unkN, histN)
                                    return line1 .. "\n" .. line2
                                end },
                            { kind = "action", key = "btnToggleAuto",
                                tone = "green",
                                text = function()
                                    local on = ns.db and ns.db.chat and ns.db.chat.enabled and true or false
                                    return (L.btnToggleAutoState or "Auto-Translate: %s"):format(L[on and "stateOn" or "stateOff"] or (on and "ON" or "OFF"))
                                end,
                                tip = function() return L.btnToggleAutoTip end,
                                run = function(w)
                                    clearHistoryArmed = false
                                    local on = not (ns.db and ns.db.chat and ns.db.chat.enabled and true or false)
                                    if ns.OutgoingChatComposer and ns.OutgoingChatComposer.assignChatEnabled then
                                        ns.OutgoingChatComposer.assignChatEnabled(on)
                                    else
                                        ns.db.chat.enabled = on
                                    end
                                    if w then w:Notice(L[on and "toggleOn" or "toggleOff"]) end
                                end },
                            { kind = "action", key = "btnQuickPhrasebook",
                                text = function() return L.btnPhrasebook end,
                                tip = function() return L.btnPhrasebookTip end,
                                run = function()
                                    clearHistoryArmed = false
                                    if ns.TogglePhrasebook then ns.TogglePhrasebook() end
                                end },
                            { kind = "action", key = "btnQuickDict",
                                text = function() return L.btnCustomDict end,
                                tip = function() return L.btnCustomDictTip end,
                                run = function()
                                    clearHistoryArmed = false
                                    if ns.ShowCustomDictionary then ns.ShowCustomDictionary() end
                                end },
                            { kind = "action", key = "btnTestTranslate",
                                text = function() return L.btnTestTranslate end,
                                button = function() return L.btnTestTranslateBtn end,
                                tip = function() return L.btnTestTranslateTip end,
                                run = function(w)
                                    clearHistoryArmed = false
                                    if ns.TestChat then
                                        local res = ns.TestChat(L.testSampleText or "lfg wc need tank heal")
                                        if w and res then w:Notice(res) end
                                    end
                                end },
                            { kind = "action", key = "btnClearHistory", tone = "red",
                                text = function() return L.btnClearHistory end,
                                button = function() return clearHistoryArmed and (L.dictDelConfirm or "Sure?") or (L.btnClearHistoryBtn or "Clear") end,
                                tip = function() return L.btnClearHistoryTip end,
                                run = function(w)
                                    if not clearHistoryArmed then
                                        clearHistoryArmed = true
                                        if w then w:Notice(L.btnClearHistoryConfirm) end
                                        return
                                    end
                                    clearHistoryArmed = false
                                    local removed = ns.ClearChatHistory and ns.ClearChatHistory() or 0
                                    if w then w:Notice((L.historyCleared or "Cleared %d saved chat history lines."):format(removed)) end
                                end },
                        },
                    },
                    {
                        column = 1,
                        text = function() return L.secLangs end,
                        rows = {
                            { kind = "multi", key = "langs", columns = 2,
                                options = langMultiOptions,
                                get = function(code)
                                    local same = ns.SAME_SOURCE[ns.ResolveTargetLanguageCode()]
                                    if code == same then return false end
                                    return ns.db.chat.langs[code] and true or false
                                end,
                                set = function(code, on)
                                    local same = ns.SAME_SOURCE[ns.ResolveTargetLanguageCode()]
                                    if code ~= same then ns.db.chat.langs[code] = on and true or false end
                                end },
                        },
                    },
                    {
                        column = 1,
                        text = function() return L.secChannels end,
                        rows = {
                            { kind = "multi", key = "channels", columns = 2,
                                options = channelMultiOptions,
                                get = function(kind) return ns.db.chat.channels[kind] ~= false end,
                                set = function(kind, on) ns.db.chat.channels[kind] = on and true or false end },
                        },
                    },
                    {
                        column = 2,
                        text = function() return L.secChat end,
                        rows = {
                            { kind = "choice", key = "target", list = true, text = function() return L.secTarget end,
                                tip = function() return L.targetNote end,
                                options = targetOptions,
                                get = function() return ns.db.target or "auto" end,
                                set = function(v) SettingsDialog.assignTarget(v) end },
                            { kind = "toggle", key = "enabled", text = function() return L.optEnabled end,
                                get = function() return ns.db.chat.enabled and true or false end,
                                set = function(v) ns.db.chat.enabled = v end },
                            { kind = "toggle", key = "inline", text = function() return L.optInline end,
                                get = function() return ns.db.chat.inline and true or false end,
                                set = function(v) ns.db.chat.inline = v end },
                            { kind = "number", key = "minCover",
                                text = function() return L.optCoverLabel end,
                                tip = function() return L.chatNote end,
                                min = 0, max = 100, step = 10, bigStep = 20,
                                get = function() return ns.db.chat.minCover or 40 end,
                                format = function(v) return tostring(v) .. "%" end,
                                set = function(v) ns.db.chat.minCover = v end },
                            { kind = "toggle", key = "tag", text = function() return L.optTag end,
                                get = function() return ns.db.chat.tag and true or false end,
                                set = function(v) ns.db.chat.tag = v end },
                            { kind = "toggle", key = "hoverAll", text = function() return L.optHover end,
                                get = function() return ns.db.chat.hoverAll and true or false end,
                                set = function(v) ns.db.chat.hoverAll = v end },
                            { kind = "toggle", key = "skipSelf", text = function() return L.optSelf end,
                                get = function() return ns.db.chat.skipSelf and true or false end,
                                set = function(v) ns.db.chat.skipSelf = v end },
                            { kind = "toggle", key = "playerTip", text = function() return L.optPlayerTip end,
                                get = function() return ns.db.chat.playerTip ~= false end,
                                set = function(v) ns.db.chat.playerTip = v end },
                            { kind = "toggle", key = "saveHistory",
                                text = function() return L.optSaveHistory end,
                                tip = function() return L.optSaveHistoryTip end,
                                get = function() return ns.db.chat.saveHistory ~= false end,
                                set = function(v) ns.db.chat.saveHistory = v end },
                            { kind = "toggle", key = "inputBar",
                                text = function() return L.optInputBar end,
                                tip = function() return L.optInputBarTip end,
                                get = function() return ns.db.chat.inputBar ~= false end,
                                set = function(v)
                                    ns.db.chat.inputBar = v
                                    if ns.ChatInputBar and ns.ChatInputBar.SyncVisibility then
                                        ns.ChatInputBar.SyncVisibility()
                                    end
                                end },
                            { kind = "number", key = "inputBarAlpha",
                                text = function() return L.optInputBarAlpha end,
                                tip = function() return L.optInputBarAlphaTip end,
                                min = 30, max = 100, step = 5, bigStep = 10,
                                get = function()
                                    local a = ns.db and ns.db.chat and tonumber(ns.db.chat.inputBarAlpha) or 0.95
                                    return math.floor(a * 100 + 0.5)
                                end,
                                format = function(v) return tostring(v) .. "%" end,
                                set = function(v)
                                    ns.db.chat.inputBarAlpha = v / 100
                                    if ns.ChatInputBar and ns.ChatInputBar.ApplyOpacity then
                                        ns.ChatInputBar.ApplyOpacity()
                                    end
                                end },
                        },
                    },
                },
            },
            {
                key = "tools",
                text = function() return L.tabTools end,
                sections = {
                    {
                        column = 1,
                        text = function() return L.secMisc end,
                        rows = {
                            { kind = "toggle", key = "collect", text = function() return L.optCollect end,
                                get = function() return ns.db.tooltip.collect and true or false end,
                                set = function(v)
                                    ns.db.tooltip.collect = v
                                    if ns.RestartBackgroundLexiconScan then ns.RestartBackgroundLexiconScan() end
                                end },
                            { kind = "toggle", key = "minimap", text = function() return L.optMinimap end,
                                get = function() return ns.db.minimap.show ~= false end,
                                set = function(v)
                                    ns.db.minimap.show = v
                                    if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
                                end },
                            { kind = "action", key = "btnPhrasebook",
                                text = function() return L.btnPhrasebook end,
                                tip = function() return L.btnPhrasebookTip end,
                                run = function() if ns.TogglePhrasebook then ns.TogglePhrasebook() end end },
                            { kind = "action", key = "btnCustomDict",
                                text = function() return L.btnCustomDict end,
                                tip = function() return L.btnCustomDictTip end,
                                run = function() if ns.ShowCustomDictionary then ns.ShowCustomDictionary() end end },
                            { kind = "action", key = "btnUnknown", text = function() return L.btnUnknown end,
                                run = function() if ns.ShowUnknownChat then ns.ShowUnknownChat() end end },
                            { kind = "action", key = "btnCollected", text = function() return L.btnCollected end,
                                run = function() if ns.ShowCollected then ns.ShowCollected() end end },
                            { kind = "action", key = "btnStatus", text = function() return L.btnStatus end,
                                run = function() if ns.PrintStatus then ns.PrintStatus() end end },
                            { kind = "action", key = "btnHelp", text = function() return L.btnHelp end,
                                run = function() if ns.ShowHelp then ns.ShowHelp() end end },
                        },
                    },
                    {
                        column = 2,
                        text = function() return L.secReportReset end,
                        rows = {
                            { kind = "action", key = "reportUrl", tone = "green",
                                text = function() return L.btnReportUrl end,
                                tip = function() return L.btnReportUrlTip end,
                                run = function() ns.ShowReportCommentsPopup() end },
                            { kind = "action", key = "resetPos", tone = "steel",
                                text = function() return L.resetIconPos end,
                                run = function(w)
                                    ns.db.optionsPoint = nil
                                    if ns.ResetCustomDictionaryPosition then ns.ResetCustomDictionaryPosition() end
                                    if ns.ResetMinimapButton then ns.ResetMinimapButton() end
                                    if w then w:ResetPlace() end
                                end },
                            { kind = "donate", key = "donate", run = function() ns.ShowDonate() end },
                        },
                    },
                },
            },
        },
    })
    return settingsWin
end

function ns.ToggleOptions()
    if not ns.db then return end
    local w = ensureWindow()
    if w then w:Toggle() end
end

local LANG_ARG_MAP = {
    auto = "auto",
    ko = "ko", kr = "ko", kokr = "ko",
    en = "en", enus = "en", engb = "en",
    de = "de", dede = "de",
    fr = "fr", frfr = "fr",
    es = "es", eses = "es", esmx = "es",
    ru = "ru", ruru = "ru",
    zh = "zhCN", cn = "zhCN", zhcn = "zhCN",
    tw = "zhTW", zhtw = "zhTW",
    ja = "ja", jp = "ja", jajp = "ja",
}

SLASH_BAYZUITRANSLATOR1 = "/bztr"
SLASH_BAYZUITRANSLATOR2 = "/번역"
SLASH_BAYZUITRANSLATOR3 = "/외국어"
SlashCmdList.BAYZUITRANSLATOR = function(raw)
    raw = (raw or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local rawMessage = raw:lower()
    if rawMessage == "status" or rawMessage == "상태" or rawMessage == "debug" then
        if ns.PrintStatus then ns.PrintStatus() end
        return
    end
    if rawMessage == "donate" or rawMessage == "후원" then
        ns.ShowDonate()
        return
    end
    if rawMessage == "report" or rawMessage == "제보" then
        ns.ShowReportCommentsPopup()
        return
    end
    if rawMessage == "phrase" or rawMessage == "phrases" or rawMessage == "상용구" then
        if ns.TogglePhrasebook then ns.TogglePhrasebook() end
        return
    end
    local cmd, rest = rawMessage:match("^(%S+)%s*(.-)$")
    if (cmd == "미등록" or cmd == "unknown") and rest:match("^%d*$") then
        if ns.ShowUnknownChat then ns.ShowUnknownChat(tonumber(rest)) end
        return
    end
    if cmd == "lang" or cmd == "language" or cmd == "locale" or cmd == "언어" then
        local mapped = LANG_ARG_MAP[rest]
        if mapped and ns.db then
            SettingsDialog.assignTarget(mapped)
            local formatLocalizedLabel = mapped == "auto" and L.auto:format(ns.TARGET_NAME[ns.CLIENT_TARGET]) or (ns.TARGET_NAME[mapped] or mapped)
            DEFAULT_CHAT_FRAME:AddMessage("|cff7ADAD4[BayzUI - Translator]|r " .. L.secTarget .. ": " .. formatLocalizedLabel)
        else
            DEFAULT_CHAT_FRAME:AddMessage("|cff7ADAD4[BayzUI - Translator]|r /bztr lang <auto|ko|en|de|fr|es|ru|zhCN|zhTW|ja>")
        end
        return
    end
    if cmd == "test" or cmd == "테스트" then
        if ns.TestChat and rest ~= "" then ns.TestChat(raw:match("^%S+%s*(.-)$")) end
        return
    end
    if cmd == "collect" or cmd == "수집" then
        if rest == "" or rest == "clear" or rest == "초기화" or rest == "reset" then
            ns.HandleTooltipCollectCommand(rest)
            return
        end
    end

    if ns.HandleGlossarySlashCommand and raw ~= "" and ns.HandleGlossarySlashCommand(raw) then return end
    ns.ToggleOptions()
end

function SettingsDialog.registerPanel()
    if canvasHandle then return end
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) == "table" and type(lib.RegisterCanvas) == "function" then
        canvasHandle = lib.RegisterCanvas({
            name = "BayzUI - Translator",
            frameName = "BayzUITranslatorOptionsPanel",
            icon = ICON,
            accent = ACCENT,
            command = "/bztr",
            text = tr,
            desc = function() return L.panelDesc or "Translates foreign chat using a built-in WoW dictionary." end,
            openText = function() return L.panelBtn or ((SETTINGS or "Settings") .. " (/bztr)") end,
            mainText = function() return L.btnPhrasebookShort or "Quick Phrasebook" end,
            onOpen = function() ns.ToggleOptions() end,
            onMain = function() if ns.TogglePhrasebook then ns.TogglePhrasebook() end end,
            hint = function() return L.panelHint or "Type /bztr in chat to open settings." end,
        })
    end
end

local prevLogin = ns.OnLogin
ns.OnLogin = function()
    if prevLogin then prevLogin() end
    pcall(SettingsDialog.registerPanel)
end
