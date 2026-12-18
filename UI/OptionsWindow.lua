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
            title = { "미등록 표현 제보 링크", "Report Missing Expressions" },
            prompt = L.commentsCopyTitle or {
                "제보 페이지 주소입니다. 복사해서 댓글로 남겨 주세요! (Ctrl+C로 복사)",
                "Copy the comments page link to report missing phrases! (Ctrl+C to copy)",
            },
        })
    elseif ns.OpenCopyableChatDialog then
        ns.OpenCopyableChatDialog(url, L.commentsCopyTitle)
    end
end

local function syncAll()
    if settingsWin then settingsWin:Refresh() end
    if canvasHandle and canvasHandle.Refresh then canvasHandle.Refresh() end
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
        tabs = {
            {
                key = "chat",
                text = { "번역·채팅", "Translation & Chat" },
                sections = {
                    {
                        column = 1,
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
                                text = function()
                                    local raw = L.optCover and L.optCover:format(ns.db.chat.minCover or 40) or ""
                                    return raw:gsub("%s*:?%s*%d+%%.*$", "") ~= "" and raw:gsub("%s*:?%s*%d+%%.*$", "")
                                        or tr("최소 단어 일치율", "Minimum coverage")
                                end,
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
                                text = { "대화 기록 복원 (/reload)", "Restore Chat History (/reload)" },
                                tip = { "재접속·/reload 후에도 최근 채팅 기록(최대 50줄)을 복원해 표시합니다.", "Restores up to 50 recent non-whisper chat lines across /reload." },
                                get = function() return ns.db.chat.saveHistory ~= false end,
                                set = function(v) ns.db.chat.saveHistory = v end },
                        },
                    },
                    {
                        column = 2,
                        text = function() return L.secLangs .. " · " .. L.secChannels end,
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
                            { kind = "multi", key = "channels", columns = 2,
                                options = channelMultiOptions,
                                get = function(kind) return ns.db.chat.channels[kind] ~= false end,
                                set = function(kind, on) ns.db.chat.channels[kind] = on and true or false end },
                        },
                    },
                },
            },
            {
                key = "tools",
                text = { "사전·도구·제보", "Dictionary, Tools & Report" },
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
                        text = { "제보·초기화·후원", "Report, Reset & Support" },
                        rows = {
                            { kind = "action", key = "reportUrl", tone = "green",
                                text = { "미등록 표현 제보 페이지 링크 복사", "Copy CurseForge Report Page Link" },
                                tip = { "미등록 표현 제보용 댓글 페이지 주소를 복사 창으로 엽니다.", "Opens the comments page link for reporting untranslated expressions." },
                                run = function() ns.ShowReportCommentsPopup() end },
                            { kind = "action", key = "resetPos", tone = "steel",
                                text = function() return L.resetIconPos end,
                                run = function(w)
                                    ns.db.optionsPoint = nil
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
            mainText = function() return L.btnUnknown or tr("미등록 표현 보기", "Unknown Phrases") end,
            onOpen = function() ns.ToggleOptions() end,
            onMain = function() if ns.ShowUnknownChat then ns.ShowUnknownChat() end end,
            hint = function() return L.panelHint or "Type /bztr in chat to open settings." end,
        })
    end
end

local prevLogin = ns.OnLogin
ns.OnLogin = function()
    if prevLogin then prevLogin() end
    pcall(SettingsDialog.registerPanel)
end
